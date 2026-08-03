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
    return {
        tutorialMode = ADS_Config.TUTORIAL.MODE,

        baseServiceWear = ADS_Config.WEAR.BASE_SERVICE_WEAR,
        baseSystemsWear = ADS_Config.WEAR.BASE_SYSTEMS_WEAR,
        downtimeMultiplier = ADS_Config.WEAR.DOWNTIME_MULTIPLIER,
        generalWearEnabled = ADS_Config.BREAKDOWNS.GENERAL_WEAR_ENABLED,
        enableWarningMessages = ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES,
        systemStressGlobalMultiplier = ADS_Config.WEAR.SYSTEM_STRESS_GLOBAL_MULTIPLIER,
        aiOverloadControl = ADS_Config.AI_WORKER.ENABLED,
        aiDisableOnCriticalOverload = ADS_Config.AI_WORKER.DISABLE_ON_CRITICAL_OVERLOAD,
        contractVehicleProtection = ADS_Config.AI_WORKER.CONTRACT_VEHICLE_PROTECTION,
        aiWorkerTargetStress = ADS_Config.AI_WORKER.PID.TARGET_STRESS,
        aiWorkerMinSpeed = ADS_Config.AI_WORKER.PID.MIN_SPEED,

        instantInspection = ADS_Config.MAINTENANCE.INSTANT_INSPECTION,
        parkVehicle = ADS_Config.MAINTENANCE.PARK_VEHICLE,
        warrantyEnabled = ADS_Config.MAINTENANCE.WARRANTY_ENABLED,
        globalPriceMultiplier = ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER,
        globalTimeMultiplier = ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER,

        dealerAlwaysAvailable = ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE,
        mobileAlwaysAvailable = ADS_Config.MAINTENANCE.WORKSHOP.MOBILE_ALWAYS_AVAILABLE,
        ownAlwaysAvailable = ADS_Config.MAINTENANCE.WORKSHOP.OWN_ALWAYS_AVAILABLE,
        mobileWorkshopRestrictionsEnabled = ADS_Config.MAINTENANCE.WORKSHOP.MOBILE_WORKSHOP_RESTRICTIONS_ENABLED,
        openHour = ADS_Config.MAINTENANCE.WORKSHOP.OPEN_HOUR,
        closeHour = ADS_Config.MAINTENANCE.WORKSHOP.CLOSE_HOUR,

        engineMaxHeat = ADS_Config.THERMAL.ENGINE.MAX_HEAT,
        transMaxHeat = ADS_Config.THERMAL.TRANSMISSION.CVT_MAX_HEAT,
        temperatureChangeSpeed = ADS_Config.THERMAL.TEMPERATURE_CHANGE_SPEED,
        maxDirtInfluence = ADS_Config.THERMAL.MAX_DIRT_INFLUENCE,
        warmingBoostPower = ADS_Config.THERMAL.WARMING_BOOST_POWER,
        coolingSlowdownPower = ADS_Config.THERMAL.COOLING_SLOWDOWN_POWER,

        batteryUsableCapacityFactor = ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR,
        alternatorMaxOutput = ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT,
        idleCurrentA = ADS_Config.ELECTRICAL.IDLE_CURRENT_A,

        cloggingSpeed = ADS_Config.CONSUMPTABLES.CLOGGING_SPEED,
        fieldInspectionDuration = ADS_Config.CONSUMPTABLES.VISUAL_INSPECTION_DURATION,
        lubricationReducePerDay = ADS_Config.CONSUMPTABLES.LUBRICATION_REDUCE_PER_DAY,

        debugMode = ADS_Config.DEBUG
    }
end

local function getPendingConfig()
    if M.pendingConfig == nil then
        M.pendingConfig = buildPendingConfigFromAdsConfig()
    end

    return M.pendingConfig
end

-- ----------------------------------------------------------
--                         GUI
-- ----------------------------------------------------------

local function getSettingsProfile(defaultProfileName)
    return g_gui:getProfile(defaultProfileName)
end

local function applyButtonBackgroundProfile(button)
    if button == nil or button.elements == nil then
        return
    end

    for _, child in pairs(button.elements) do
        if child ~= nil and child.applyProfile ~= nil and child.profile == "fs25_settingsButtonBg" then
            child:applyProfile("ads_settingsButtonBg")
            return
        end
    end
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

local function addDisabledLockToSettingsRow(rowElement, optionElement, tooltip)
    if rowElement == nil or optionElement == nil then
        return nil
    end

    local lockButton = ButtonElement.new()
    lockButton.name = "iconDisabled"
    lockButton:loadProfile(getSettingsProfile("fs25_settingsMultiTextOptionLocked"), true)
    lockButton.target = M
    lockButton:setCallback("onClickCallback", "onClickSettingsLockedIcon")
    lockButton:setCallback("onFocusCallback", "onFocusSettingsLockedIcon")

    local lockTooltip = TextElement.new()
    lockTooltip:loadProfile(getSettingsProfile("fs25_multiTextOptionTooltip"), true)
    lockTooltip:setText(tooltip)
    lockTooltip:setPosition(unpack(GuiUtils.getNormalizedScreenValues("940px 0px", lockTooltip.position)))
    lockButton:addElement(lockTooltip)

    rowElement:addElement(lockButton)
    lockButton:onGuiSetupFinished()
    lockTooltip:onGuiSetupFinished()
    lockButton:setDisabled(true)

    local oldSetDisabled = optionElement.setDisabled
    optionElement.setDisabled = function(element, disabled, ...)
        oldSetDisabled(element, disabled, ...)
        lockButton:setDisabled(not disabled)
    end

    optionElement.ads_disabledLockIcon = lockButton

    return lockButton
end

local function applySettingsRowColor(page, rowElement)
    if page == nil or not page.ads_useFleetMenuStyle or rowElement == nil or rowElement.setImageColor == nil then
        return
    end

    if InGameMenuSettingsFrame ~= nil and InGameMenuSettingsFrame.COLOR_ALTERNATING ~= nil then
        rowElement:setImageColor(nil, table.unpack(InGameMenuSettingsFrame.COLOR_ALTERNATING[page.ads_settingsRowIsEven]))
    end

    page.ads_settingsRowIsEven = not page.ads_settingsRowIsEven
end

local function getVanillaSettingsButtonTemplate()
    local settingsPage = g_inGameMenu ~= nil and g_inGameMenu.pageSettings or nil
    local scrollPanel = settingsPage ~= nil and settingsPage.gameSettingsLayout or nil

    if scrollPanel == nil or scrollPanel.elements == nil then
        return nil
    end

    for _, element in pairs(scrollPanel.elements) do
        if element.typeName == "Bitmap"
            and element.elements ~= nil
            and element.elements[1] ~= nil
            and element.elements[1].typeName == "Button" then
            return element
        end
    end

    return nil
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

local function canChangeADSSettings()
    return g_currentMission ~= nil
        and g_currentMission.getIsClient ~= nil
        and g_currentMission:getIsClient()
        and (not isCurrentMissionMultiplayer() or g_currentMission:getIsServer() or g_currentMission.isMasterUser)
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
        if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded() then
            local spec = vehicle.spec_AdvancedDamageSystem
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

function M.commitPendingConfig(current, pending)
    if pending == nil or current == nil then
        return
    end

    M.applyPendingConfigSideEffects(current, pending)

    local batteryFactorChanged = valuesDiffer(pending.batteryUsableCapacityFactor, current.batteryUsableCapacityFactor)
    local workshopChanged =
        valuesDiffer(pending.dealerAlwaysAvailable, current.dealerAlwaysAvailable) or
        valuesDiffer(pending.mobileAlwaysAvailable, current.mobileAlwaysAvailable) or
        valuesDiffer(pending.ownAlwaysAvailable, current.ownAlwaysAvailable) or
        valuesDiffer(pending.mobileWorkshopRestrictionsEnabled, current.mobileWorkshopRestrictionsEnabled) or
        valuesDiffer(pending.openHour, current.openHour) or
        valuesDiffer(pending.closeHour, current.closeHour)

    if isCurrentMissionMultiplayer() then
        pending.tutorialMode = false
    end

    ADS_Config.TUTORIAL.MODE = pending.tutorialMode

    ADS_Config.WEAR.BASE_SERVICE_WEAR = pending.baseServiceWear
    ADS_Config.WEAR.BASE_SYSTEMS_WEAR = pending.baseSystemsWear
    ADS_Config.WEAR.DOWNTIME_MULTIPLIER = pending.downtimeMultiplier
    ADS_Config.BREAKDOWNS.GENERAL_WEAR_ENABLED = pending.generalWearEnabled
    ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = pending.enableWarningMessages
    ADS_Config.WEAR.SYSTEM_STRESS_GLOBAL_MULTIPLIER = pending.systemStressGlobalMultiplier
    ADS_Config.AI_WORKER.ENABLED = pending.aiOverloadControl
    ADS_Config.AI_WORKER.DISABLE_ON_CRITICAL_OVERLOAD = pending.aiDisableOnCriticalOverload
    ADS_Config.AI_WORKER.CONTRACT_VEHICLE_PROTECTION = pending.contractVehicleProtection
    ADS_Config.AI_WORKER.PID.TARGET_STRESS = pending.aiWorkerTargetStress
    ADS_Config.AI_WORKER.PID.MIN_SPEED = pending.aiWorkerMinSpeed

    ADS_Config.MAINTENANCE.INSTANT_INSPECTION = pending.instantInspection
    ADS_Config.MAINTENANCE.PARK_VEHICLE = pending.parkVehicle
    ADS_Config.MAINTENANCE.WARRANTY_ENABLED = pending.warrantyEnabled
    ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = pending.globalPriceMultiplier
    ADS_Config.MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER = pending.globalTimeMultiplier

    ADS_Config.MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE = pending.dealerAlwaysAvailable
    ADS_Config.MAINTENANCE.WORKSHOP.MOBILE_ALWAYS_AVAILABLE = pending.mobileAlwaysAvailable
    ADS_Config.MAINTENANCE.WORKSHOP.OWN_ALWAYS_AVAILABLE = pending.ownAlwaysAvailable
    ADS_Config.MAINTENANCE.WORKSHOP.MOBILE_WORKSHOP_RESTRICTIONS_ENABLED = pending.mobileWorkshopRestrictionsEnabled
    ADS_Config.MAINTENANCE.WORKSHOP.OPEN_HOUR = pending.openHour
    ADS_Config.MAINTENANCE.WORKSHOP.CLOSE_HOUR = pending.closeHour

    ADS_Config.THERMAL.ENGINE.MAX_HEAT = pending.engineMaxHeat
    ADS_Config.THERMAL.TRANSMISSION.CVT_MAX_HEAT = pending.transMaxHeat
    ADS_Config.THERMAL.TEMPERATURE_CHANGE_SPEED = pending.temperatureChangeSpeed
    ADS_Config.THERMAL.MAX_DIRT_INFLUENCE = pending.maxDirtInfluence
    ADS_Config.THERMAL.WARMING_BOOST_POWER = pending.warmingBoostPower
    ADS_Config.THERMAL.COOLING_SLOWDOWN_POWER = pending.coolingSlowdownPower

    ADS_Config.ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR = pending.batteryUsableCapacityFactor
    ADS_Config.ELECTRICAL.ALT_MAX_OUTPUT = pending.alternatorMaxOutput
    ADS_Config.ELECTRICAL.IDLE_CURRENT_A = pending.idleCurrentA

    ADS_Config.CONSUMPTABLES.CLOGGING_SPEED = pending.cloggingSpeed
    ADS_Config.CONSUMPTABLES.VISUAL_INSPECTION_DURATION = pending.fieldInspectionDuration
    ADS_Config.CONSUMPTABLES.LUBRICATION_REDUCE_PER_DAY = pending.lubricationReducePerDay

    ADS_Config.DEBUG = pending.debugMode

    if batteryFactorChanged and ADS_Main ~= nil and ADS_Main.vehicles ~= nil then
        for _, vehicle in pairs(ADS_Main.vehicles) do
            if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded() then
                ADS_Electrical.rescaleBatteryChargeFromSoc(vehicle)
                ADS_Electrical.markDirty(vehicle)
            end
        end
    end

    if workshopChanged and ADS_Main ~= nil and ADS_Main.forceWorkshopUpdate ~= nil then
        ADS_Main:forceWorkshopUpdate(true)
    end

    if g_currentMission ~= nil then
        if g_currentMission:getIsServer() then
            ADS_Config.saveToXMLFile()
        end

        if g_currentMission:getIsServer() and g_server ~= nil then
            g_server:broadcastEvent(ADS_SettingsSyncEvent.new())
        elseif g_client ~= nil then
            ADS_SettingsSyncEvent.send()
        end
    end
end

function M.beginSettingsSession()
    M.pendingConfig = buildPendingConfigFromAdsConfig()
    M.ads_hasPendingSettingsChange = false

    if isCurrentMissionMultiplayer() then
        ADS_Config.TUTORIAL.MODE = false
        M.pendingConfig.tutorialMode = false
    end

end

function M:onFrameClose()
    if not M.ads_hasPendingSettingsChange then
        M.pendingConfig = nil
        return
    end

    local pending = M.pendingConfig
    local current = buildPendingConfigFromAdsConfig()

    M.pendingConfig = nil
    M.ads_hasPendingSettingsChange = false

    if pending == nil then
        return
    end

    local anyChanged = false
    for key, oldValue in pairs(current) do
        if valuesDiffer(pending[key], oldValue) then
            anyChanged = true
            break
        end
    end

    if not anyChanged then
        return
    end

    M.commitPendingConfig(current, pending)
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

function M:initializeSettingsPageControls(targetPage)
    local page = targetPage
    if page == nil or page.ads_initSettingsMenuDone then
        return
    end

    M:generateAllSteps()
    page.ads_settingsRowIsEven = false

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

    -- ----------------------------------------------------------
    --                         SERVICE AND WEAR
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_service_wear"))

    page.ads_serviceWear = M:addMultiTextOption(
        page, "onServiceWearChanged",
        M.steps.serviceWear.texts,
        g_i18n:getText("ads_serviceInterval_label"),
        g_i18n:getText("ads_serviceInterval_tooltip")
    )
    page.ads_conditionWear = M:addMultiTextOption(
        page, "onConditionWearChanged",
        M.steps.conditionWear.texts,
        g_i18n:getText("ads_vehicleLifespan_label"),
        g_i18n:getText("ads_vehicleLifespan_tooltip")
    )
    page.ads_systemStressRate = M:addMultiTextOption(
        page, "onSystemStressRateChanged",
        M.steps.systemStressRate.texts,
        g_i18n:getText("ads_systemStressRate_label"),
        g_i18n:getText("ads_systemStressRate_tooltip")
    )
    page.ads_downtimeWear = M:addMultiTextOption(
        page, "onDowntimeWearChanged",
        M.steps.downtimeWear.texts,
        g_i18n:getText("ads_downtimeWear_label"),
        g_i18n:getText("ads_downtimeWear_tooltip")
    )
    page.ads_generalWearEnabled = M:addBinaryOption(
        page,
        "onGeneralWearEnabledChanged",
        g_i18n:getText("ads_generalWearEnabled_label"),
        g_i18n:getText("ads_generalWearEnabled_tooltip")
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

    page.ads_warrantyEnabled = M:addBinaryOption(
        page,
        "onWarrantyEnabledChanged",
        g_i18n:getText("ads_warrantyEnabled_label"),
        g_i18n:getText("ads_warrantyEnabled_tooltip")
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

    page.ads_mobileWorkshopRestrictions = M:addBinaryOption(
        page,
        "onMobileWorkshopRestrictionsChanged",
        g_i18n:getText("ads_mobileWorkshopRestrictions_label"),
        g_i18n:getText("ads_mobileWorkshopRestrictions_tooltip")
    )

    page.ads_dealerWorkshopAvailable = M:addBinaryOption(
        page,
        "onDealerWorkshopAvailableChanged",
        g_i18n:getText("ads_dealerWorkshopAvailable_label"),
        g_i18n:getText("ads_dealerWorkshopAvailable_tooltip")
    )

    page.ads_mobileWorkshopAvailable = M:addBinaryOption(
        page,
        "onMobileWorkshopAvailableChanged",
        g_i18n:getText("ads_mobileWorkshopAvailable_label"),
        g_i18n:getText("ads_mobileWorkshopAvailable_tooltip")
    )

    page.ads_ownWorkshopAvailable = M:addBinaryOption(
        page,
        "onOwnWorkshopAvailableChanged",
        g_i18n:getText("ads_ownWorkshopAvailable_label"),
        g_i18n:getText("ads_ownWorkshopAvailable_tooltip")
    )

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
    page.ads_coolingSlowdownPower = M:addMultiTextOption(
        page,
        "onCoolingSlowdownPowerChanged",
        M.steps.thermalPower.texts,
        g_i18n:getText("ads_coolingSlowdownPower_label"),
        g_i18n:getText("ads_coolingSlowdownPower_tooltip")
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
    page.ads_idleCurrent = M:addMultiTextOption(
        page,
        "onIdleCurrentChanged",
        M.steps.idleCurrent.texts,
        g_i18n:getText("ads_idleCurrent_label"),
        g_i18n:getText("ads_idleCurrent_tooltip")
    )

    -- ----------------------------------------------------------
    --                         FIELD CARE
    -- ----------------------------------------------------------

    M:addSectionHeader(page, g_i18n:getText("ads_settings_section_preshift_maintenance"))

    page.ads_cloggingSpeed = M:addMultiTextOption(
        page,
        "onCloggingSpeedChanged",
        M.steps.cloggingSpeed.texts,
        g_i18n:getText("ads_cloggingSpeed_label"),
        g_i18n:getText("ads_cloggingSpeed_tooltip")
    )
    page.ads_fieldInspectionDuration = M:addMultiTextOption(
        page,
        "onFieldInspectionDurationChanged",
        M.steps.fieldInspectionDuration.texts,
        g_i18n:getText("ads_fieldInspectionDuration_label"),
        g_i18n:getText("ads_fieldInspectionDuration_tooltip")
    )
    page.ads_lubricationReducePerDay = M:addMultiTextOption(
        page,
        "onLubricationReducePerDayChanged",
        M.steps.lubricationReducePerDay.texts,
        g_i18n:getText("ads_lubricationReducePerDay_label"),
        g_i18n:getText("ads_lubricationReducePerDay_tooltip")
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
    page.ads_aiDisableOnCriticalOverload = M:addBinaryOption(
        page,
        "onAiDisableOnCriticalOverloadChanged",
        g_i18n:getText("ads_aiDisableOnCriticalOverload_label"),
        g_i18n:getText("ads_aiDisableOnCriticalOverload_tooltip")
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
    page.ads_useFleetMenuStyle = true

    if self.pendingConfig == nil then
        M.beginSettingsSession()
    end

    self:updateADSPageVisibility(page)

    if not canChangeADSSettings() then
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

    local canChangeSettings = canChangeADSSettings()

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
    local isMultiplayer = isCurrentMissionMultiplayer()
    local tutorialOption = currentPage.ads_tutorialMode
    local tutorialContainer = tutorialOption ~= nil and tutorialOption.parent or nil
    local tutorialResetButton = currentPage.ads_tutorialResetTips
    local tutorialResetContainer = tutorialResetButton ~= nil and tutorialResetButton.parent or nil

    if isMultiplayer then
        pending.tutorialMode = false
    end

    if tutorialContainer ~= nil then
        tutorialContainer:setVisible(not isMultiplayer)
    end
    if tutorialResetContainer ~= nil then
        tutorialResetContainer:setVisible(not isMultiplayer)
    end

    setIndex(currentPage.ads_systemStressRate, steps.systemStressRate.values, pending.systemStressGlobalMultiplier)
    setIndex(currentPage.ads_batteryCapacity, steps.batteryCapacity.values, pending.batteryUsableCapacityFactor)
    setIndex(currentPage.ads_alternatorMaxOutput, steps.alternatorMaxOutput.values, pending.alternatorMaxOutput)
    setIndex(currentPage.ads_idleCurrent, steps.idleCurrent.values, pending.idleCurrentA)
    setIndex(currentPage.ads_serviceWear, steps.serviceWear.values, pending.baseServiceWear)
    setIndex(currentPage.ads_conditionWear, steps.conditionWear.values, pending.baseSystemsWear)
    setIndex(currentPage.ads_downtimeWear, steps.downtimeWear.values, pending.downtimeMultiplier)
    setIndex(currentPage.ads_maintenancePrice, steps.maintPrice.values, pending.globalPriceMultiplier * 100)
    setIndex(currentPage.ads_maintenanceDuration, steps.maintDuration.values, pending.globalTimeMultiplier * 100)
    setIndex(currentPage.ads_thermalSensitivity, steps.thermalSensitivity.values, pending.engineMaxHeat)
    setIndex(currentPage.ads_temperatureChangeSpeed, steps.temperatureChangeSpeed.values, pending.temperatureChangeSpeed)
    setIndex(currentPage.ads_radiatorDirtInfluence, steps.radiatorDirtInfluence.values, pending.maxDirtInfluence)
    setIndex(currentPage.ads_warmingBoostPower, steps.thermalPower.values, pending.warmingBoostPower)
    setIndex(currentPage.ads_coolingSlowdownPower, steps.thermalPower.values, pending.coolingSlowdownPower)
    setIndex(currentPage.ads_cloggingSpeed, steps.cloggingSpeed.values, pending.cloggingSpeed)
    setIndex(currentPage.ads_fieldInspectionDuration, steps.fieldInspectionDuration.values, pending.fieldInspectionDuration)
    setIndex(currentPage.ads_lubricationReducePerDay, steps.lubricationReducePerDay.values, pending.lubricationReducePerDay)
    setIndex(currentPage.ads_aiWorkerTargetStress, steps.aiWorkerTargetStress.values, pending.aiWorkerTargetStress)
    setIndex(currentPage.ads_aiWorkerMinSpeed, steps.aiWorkerMinSpeed.values, pending.aiWorkerMinSpeed)
    if tutorialOption ~= nil then
        tutorialOption:setIsChecked(pending.tutorialMode, false, false)
    end
    currentPage.ads_instantInspection:setIsChecked(pending.instantInspection, false, false)
    currentPage.ads_parkVehicle:setIsChecked(pending.parkVehicle, false, false)
    currentPage.ads_warrantyEnabled:setIsChecked(pending.warrantyEnabled, false, false)
    currentPage.ads_generalWearEnabled:setIsChecked(pending.generalWearEnabled, false, false)
    currentPage.ads_warningMessages:setIsChecked(pending.enableWarningMessages, false, false)
    currentPage.ads_aiOverloadAndOverheatControl:setIsChecked(pending.aiOverloadControl, false, false)
    currentPage.ads_aiDisableOnCriticalOverload:setIsChecked(pending.aiDisableOnCriticalOverload, false, false)
    currentPage.ads_contractVehicleProtection:setIsChecked(pending.contractVehicleProtection, false, false)
    currentPage.ads_dealerWorkshopAvailable:setIsChecked(pending.dealerAlwaysAvailable, false, false)
    currentPage.ads_mobileWorkshopAvailable:setIsChecked(pending.mobileAlwaysAvailable, false, false)
    currentPage.ads_ownWorkshopAvailable:setIsChecked(pending.ownAlwaysAvailable, false, false)
    currentPage.ads_mobileWorkshopRestrictions:setIsChecked(pending.mobileWorkshopRestrictionsEnabled, false, false)
    currentPage.ads_debugMode:setIsChecked(pending.debugMode, false, false)
    setIndex(currentPage.ads_workshopOpenHour, steps.hours.values, pending.openHour)
    setIndex(currentPage.ads_workshopCloseHour, steps.hours.values, pending.closeHour)

    local areAllWorkshopAlwaysAvailableOptionsOff = not pending.dealerAlwaysAvailable
        and not pending.mobileAlwaysAvailable
        and not pending.ownAlwaysAvailable
    currentPage.ads_workshopOpenHour:setDisabled(areAllWorkshopAlwaysAvailableOptionsOff)
    currentPage.ads_workshopCloseHour:setDisabled(areAllWorkshopAlwaysAvailableOptionsOff)

    local canChangeSettings = canChangeADSSettings()
    local disableAll = not canChangeSettings

    if tutorialOption ~= nil then
        tutorialOption:setDisabled(disableAll or isMultiplayer)
    end
    if tutorialResetButton ~= nil then
        tutorialResetButton:setDisabled(disableAll or isMultiplayer)
    end
    currentPage.ads_serviceWear:setDisabled(disableAll)
    currentPage.ads_conditionWear:setDisabled(disableAll)
    currentPage.ads_downtimeWear:setDisabled(disableAll)
    currentPage.ads_generalWearEnabled:setDisabled(disableAll)
    currentPage.ads_reinitializeVehicles:setDisabled(disableAll)

    currentPage.ads_systemStressRate:setDisabled(disableAll)
    currentPage.ads_batteryCapacity:setDisabled(disableAll)
    currentPage.ads_alternatorMaxOutput:setDisabled(disableAll)
    currentPage.ads_idleCurrent:setDisabled(disableAll)
    currentPage.ads_instantInspection:setDisabled(disableAll)
    currentPage.ads_parkVehicle:setDisabled(disableAll)
    currentPage.ads_warrantyEnabled:setDisabled(disableAll)
    currentPage.ads_maintenancePrice:setDisabled(disableAll)
    currentPage.ads_maintenanceDuration:setDisabled(disableAll)
    currentPage.ads_dealerWorkshopAvailable:setDisabled(disableAll)
    currentPage.ads_mobileWorkshopAvailable:setDisabled(disableAll)
    currentPage.ads_ownWorkshopAvailable:setDisabled(disableAll)
    currentPage.ads_mobileWorkshopRestrictions:setDisabled(disableAll)
    currentPage.ads_thermalSensitivity:setDisabled(disableAll)
    currentPage.ads_cloggingSpeed:setDisabled(disableAll)
    currentPage.ads_fieldInspectionDuration:setDisabled(disableAll)
    currentPage.ads_lubricationReducePerDay:setDisabled(disableAll)
    currentPage.ads_aiOverloadAndOverheatControl:setDisabled(disableAll)
    currentPage.ads_aiDisableOnCriticalOverload:setDisabled(disableAll)
    currentPage.ads_contractVehicleProtection:setDisabled(disableAll)
    currentPage.ads_aiWorkerTargetStress:setDisabled(disableAll or not pending.aiOverloadControl)
    currentPage.ads_aiWorkerMinSpeed:setDisabled(disableAll or not pending.aiOverloadControl)
    currentPage.ads_warningMessages:setDisabled(disableAll)
    currentPage.ads_debugMode:setDisabled(disableAll)

    if disableAll or areAllWorkshopAlwaysAvailableOptionsOff then
        currentPage.ads_workshopOpenHour:setDisabled(true)
        currentPage.ads_workshopCloseHour:setDisabled(true)
    end

    if tutorialContainer ~= nil or tutorialResetContainer ~= nil then
        currentPage.settingsLayout:invalidateLayout()
    end
end

-- ==========================================================
--                         SETTINGS CALLBACKS
-- ==========================================================

-- ----------------------------------------------------------
--                         GENERAL AND WEAR
-- ----------------------------------------------------------

function M:onServiceWearChanged(state)
    setPendingValue("baseServiceWear", M.steps.serviceWear.values[state])
end

function M:onTutorialModeChanged(state, optionElement)
    local pending = getPendingConfig()
    local newValue = false

    if not isCurrentMissionMultiplayer() then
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
    end

    pending.tutorialMode = newValue
    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

function M:onResetTutorialTipsClicked()
    if isCurrentMissionMultiplayer() then
        return
    end

    YesNoDialog.show(function(shouldReset)
        if shouldReset then
            ADS_Config.resetTutorialMessages()
        end
    end, nil, g_i18n:getText("ads_tutorialResetConfirm_message"), g_i18n:getText("ads_tutorialResetConfirm_title"))
end

function M:onConditionWearChanged(state)
    setPendingValue("baseSystemsWear", M.steps.conditionWear.values[state])
end

function M:onDowntimeWearChanged(state)
    setPendingValue("downtimeMultiplier", M.steps.downtimeWear.values[state])
end

function M:onGeneralWearEnabledChanged(state)
    setPendingValue("generalWearEnabled", (state == BinaryOptionElement.STATE_RIGHT))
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

function M:onWarrantyEnabledChanged(state)
    setPendingValue("warrantyEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onMaintenancePriceChanged(state)
    setPendingValue("globalPriceMultiplier", M.steps.maintPrice.values[state] / 100)
end

function M:onMaintenanceDurationChanged(state)
    setPendingValue("globalTimeMultiplier", M.steps.maintDuration.values[state] / 100)
end

function M:onDealerWorkshopAvailableChanged(state)
    setPendingValue("dealerAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onMobileWorkshopAvailableChanged(state)
    setPendingValue("mobileAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onOwnWorkshopAvailableChanged(state)
    setPendingValue("ownAlwaysAvailable", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onMobileWorkshopRestrictionsChanged(state)
    setPendingValue("mobileWorkshopRestrictionsEnabled", (state == BinaryOptionElement.STATE_RIGHT))
end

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

function M:onIdleCurrentChanged(state)
    setPendingValue("idleCurrentA", M.steps.idleCurrent.values[state])
end

function M:onThermalSensitivityChanged(state)
    local val = M.steps.thermalSensitivity.values[state]
    local pending = getPendingConfig()
    pending.engineMaxHeat = val
    pending.transMaxHeat = val
    M.ads_hasPendingSettingsChange = true
    refreshCurrentSettingsPage()
end

function M:onTemperatureChangeSpeedChanged(state)
    setPendingValue("temperatureChangeSpeed", M.steps.temperatureChangeSpeed.values[state])
end

function M:onRadiatorDirtInfluenceChanged(state)
    setPendingValue("maxDirtInfluence", M.steps.radiatorDirtInfluence.values[state])
end

function M:onWarmingBoostPowerChanged(state)
    setPendingValue("warmingBoostPower", M.steps.thermalPower.values[state])
end

function M:onCoolingSlowdownPowerChanged(state)
    setPendingValue("coolingSlowdownPower", M.steps.thermalPower.values[state])
end

function M:onCloggingSpeedChanged(state)
    setPendingValue("cloggingSpeed", M.steps.cloggingSpeed.values[state])
end

function M:onFieldInspectionDurationChanged(state)
    setPendingValue("fieldInspectionDuration", M.steps.fieldInspectionDuration.values[state])
end

function M:onLubricationReducePerDayChanged(state)
    setPendingValue("lubricationReducePerDay", M.steps.lubricationReducePerDay.values[state])
end

-- ----------------------------------------------------------
--                         AI AND DIAGNOSTICS
-- ----------------------------------------------------------

function M:onAiOverloadAndOverheatControlChanged(state)
    setPendingValue("aiOverloadControl", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onAiDisableOnCriticalOverloadChanged(state)
    setPendingValue("aiDisableOnCriticalOverload", (state == BinaryOptionElement.STATE_RIGHT))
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

function M:onWarningMessagesChanged(state)
    setPendingValue("enableWarningMessages", (state == BinaryOptionElement.STATE_RIGHT))
end

function M:onDebugModeChanged(state)
    setPendingValue("debugMode", (state == BinaryOptionElement.STATE_RIGHT))
end

-- ==========================================================
--                         UI ELEMENT FACTORIES
-- ==========================================================

function M:addSectionHeader(inGameMenuSettingsFrame, titleText)
    local textElement = TextElement.new()
    local textElementProfile = getSettingsProfile("fs25_settingsSectionHeader")
    textElement.name = "sectionHeader"
    textElement:loadProfile(textElementProfile, true)
    textElement:setText(titleText)
    inGameMenuSettingsFrame.settingsLayout:addElement(textElement)
    textElement:onGuiSetupFinished()
end

function M:addMultiTextOption(inGameMenuSettingsFrame, onClickCallback, texts, title, tooltip)
    local bitMap = BitmapElement.new()
    local bitMapProfile = getSettingsProfile("fs25_multiTextOptionContainer")
    bitMap:loadProfile(bitMapProfile, true)
    applySettingsRowColor(inGameMenuSettingsFrame, bitMap)

    local multiTextOption = MultiTextOptionElement.new()
    local multiTextOptionProfile = getSettingsProfile("fs25_settingsMultiTextOption")
    multiTextOption:loadProfile(multiTextOptionProfile, true)
    multiTextOption.updateChildrenState = true
    multiTextOption.target = M
    multiTextOption:setCallback("onClickCallback", onClickCallback)
    multiTextOption:setTexts(texts)

    local multiTextOptionTitle = TextElement.new()
    local multiTextOptionTitleProfile = getSettingsProfile("fs25_settingsMultiTextOptionTitle")
    multiTextOptionTitle:loadProfile(multiTextOptionTitleProfile, true)
    multiTextOptionTitle:setText(title)

    local multiTextOptionTooltip = TextElement.new()
    local multiTextOptionTooltipProfile = getSettingsProfile("fs25_multiTextOptionTooltip")
    multiTextOptionTooltip.name = "ignore"
    multiTextOptionTooltip:loadProfile(multiTextOptionTooltipProfile, true)
    multiTextOptionTooltip:setText(tooltip)

    multiTextOption:addElement(multiTextOptionTooltip)
    bitMap:addElement(multiTextOption)
    addDisabledLockToSettingsRow(bitMap, multiTextOption, tooltip)
    bitMap:addElement(multiTextOptionTitle)

    multiTextOption:onGuiSetupFinished()
    applyMultiTextOptionBackgroundProfile(multiTextOption)
    multiTextOptionTitle:onGuiSetupFinished()
    multiTextOptionTooltip:onGuiSetupFinished()

    inGameMenuSettingsFrame.settingsLayout:addElement(bitMap)
    bitMap:onGuiSetupFinished()
    
    return multiTextOption
end

function M:addBinaryOption(inGameMenuSettingsFrame, onClickCallback, title, tooltip)
    local bitMap = BitmapElement.new()
    local bitMapProfile = getSettingsProfile("fs25_multiTextOptionContainer")
    bitMap:loadProfile(bitMapProfile, true)
    applySettingsRowColor(inGameMenuSettingsFrame, bitMap)

    local binaryOption = BinaryOptionElement.new()
    binaryOption.useYesNoTexts = true
    local binaryOptionProfile = getSettingsProfile("fs25_settingsBinaryOption")
    binaryOption:loadProfile(binaryOptionProfile, true)
    binaryOption.target = M
    binaryOption:setCallback("onClickCallback", onClickCallback)

    local binaryOptionTitle = TextElement.new()
    local binaryOptionTitleProfile = getSettingsProfile("fs25_settingsMultiTextOptionTitle")
    binaryOptionTitle:loadProfile(binaryOptionTitleProfile, true)
    binaryOptionTitle:setText(title)

    local binaryOptionTooltip = TextElement.new()
    local binaryOptionTooltipProfile = getSettingsProfile("fs25_multiTextOptionTooltip")
    binaryOptionTooltip.name = "ignore"
    binaryOptionTooltip:loadProfile(binaryOptionTooltipProfile, true)
    binaryOptionTooltip:setText(tooltip)

    binaryOption:addElement(binaryOptionTooltip)
    bitMap:addElement(binaryOption)
    addDisabledLockToSettingsRow(bitMap, binaryOption, tooltip)
    bitMap:addElement(binaryOptionTitle)

    binaryOption:onGuiSetupFinished()
    binaryOptionTitle:onGuiSetupFinished()
    binaryOptionTooltip:onGuiSetupFinished()

    inGameMenuSettingsFrame.settingsLayout:addElement(bitMap)
    bitMap:onGuiSetupFinished()
    
    return binaryOption
end

function M:addButtonOption(inGameMenuSettingsFrame, onClickCallback, title, text, tooltip)
    local template = getVanillaSettingsButtonTemplate()
    local bitMap
    local clonedTemplate = template ~= nil and template.clone ~= nil

    if clonedTemplate then
        bitMap = template:clone(inGameMenuSettingsFrame.settingsLayout)
        bitMap.id = nil
    else
        bitMap = BitmapElement.new()
        local bitMapProfile = getSettingsProfile("fs25_multiTextOptionContainer")
        bitMap:loadProfile(bitMapProfile, true)
        inGameMenuSettingsFrame.settingsLayout:addElement(bitMap)
    end

    applySettingsRowColor(inGameMenuSettingsFrame, bitMap)

    local button
    local buttonTitle

    for _, element in pairs(bitMap.elements) do
        if element.typeName == "Button" then
            button = element
        elseif element.typeName == "Text" and element.name ~= "ignore" then
            buttonTitle = element
        end
    end

    if button == nil then
        button = ButtonElement.new()
        bitMap:addElement(button)
    end

    button:applyProfile("ads_settingsButton")
    applyButtonBackgroundProfile(button)
    button.target = M
    button:setCallback("onClickCallback", onClickCallback)
    button:setText(text)
    button.id = nil
    button.isAlwaysFocusedOnOpen = false
    button.focused = false

    if buttonTitle == nil then
        buttonTitle = TextElement.new()
        local buttonTitleProfile = getSettingsProfile("fs25_settingsMultiTextOptionTitle")
        buttonTitle:loadProfile(buttonTitleProfile, true)
        bitMap:addElement(buttonTitle)
    elseif buttonTitle.applyProfile ~= nil then
        buttonTitle:applyProfile("fs25_settingsMultiTextOptionTitle")
    end

    buttonTitle:setText(title)
    buttonTitle.id = nil
    if buttonTitle.setDisabled ~= nil then
        buttonTitle:setDisabled(false)
    end

    local buttonTooltip = button:getDescendantByName("ignore")
    if buttonTooltip == nil then
        buttonTooltip = TextElement.new()
        local buttonTooltipProfile = getSettingsProfile("fs25_multiTextOptionTooltip")
        buttonTooltip.name = "ignore"
        buttonTooltip:loadProfile(buttonTooltipProfile, true)
        button:addElement(buttonTooltip)
    end

    buttonTooltip:setText(tooltip)
    buttonTooltip.id = nil

    button:onGuiSetupFinished()
    buttonTitle:onGuiSetupFinished()
    buttonTooltip:onGuiSetupFinished()

    bitMap:onGuiSetupFinished()

    return button
end

-- ==========================================================
--                         OPTION DATA GENERATION
-- ==========================================================

function M:generateAllSteps()
    if self.steps.generated then return end

    do
        local data = { values = {}, texts = {} }

        local function addHourRange(startHour, endHour, stepHour)
            local hours = startHour
            while hours <= endHour + 0.0001 do
                table.insert(data.values, 0.5 / hours)
                table.insert(data.texts, string.format("%.1f h", hours))
                hours = hours + stepHour
            end
        end

        addHourRange(1.0, 20.0, 1.0)
        addHourRange(22.0, 50.0, 2.0)
        addHourRange(55.0, 100.0, 5.0)
        addHourRange(200.0, 1000.0, 100.0)

        self.steps.serviceWear = data
    end

    do
        local data = { values = {}, texts = {} }

        local function addHourRange(startHour, endHour, stepHour)
            local hours = startHour
            while hours <= endHour + 0.0001 do
                table.insert(data.values, 1.0 / hours)
                table.insert(data.texts, string.format("%d h", hours))
                hours = hours + stepHour
            end
        end

        addHourRange(40, 200, 10)
        addHourRange(220, 500, 20)
        addHourRange(550, 1000, 50)
        addHourRange(2000, 10000, 1000)
        addHourRange(20000, 50000, 10000)

        self.steps.conditionWear = data
    end

    do
        local data = { values = {0.0}, texts = {g_i18n:getText("ads_option_off")} }
        for percent = 1, 10 do
            local value = percent / 100
            table.insert(data.values, value)
            table.insert(data.texts, string.format("%d%%", percent))
        end
        self.steps.downtimeWear = data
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

    do
        local data = { values = {0.0}, texts = {g_i18n:getText("ads_option_none")} }
        for tenths = 1, 20 do
            local value = tenths / 10
            table.insert(data.values, value)
            table.insert(data.texts, string.format("%.1f A", value))
        end
        self.steps.idleCurrent = data
    end

    self.steps.maintPrice = createSteps(10, 30, 10, function(v)
        return string.format("%.0f%%", v)
    end)

    self.steps.maintDuration = createSteps(10, 30, 10, function(v)
        return string.format("%.0f%%", v)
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

    do
        local data = { values = {0.0}, texts = {g_i18n:getText("ads_option_off")} }
        for percent = 10, 50, 10 do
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

    self.steps.fieldInspectionDuration = createSteps(1000, 30, 1000, function(v)
        return string.format("%d s", v / 1000)
    end)

    do
        local data = { values = {0.0}, texts = {g_i18n:getText("ads_option_off")} }
        for percent = 10, 100, 10 do
            table.insert(data.values, percent / 100)
            table.insert(data.texts, string.format("%d%%", percent))
        end
        self.steps.lubricationReducePerDay = data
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

    self.steps.generated = true
end

-- ==========================================================
--                         STATE RESET
-- ==========================================================

function M.reset()
    M.steps = {}
    M.pendingConfig = nil
    M.ads_hasPendingSettingsChange = false
    M.embeddedPage = nil
end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

initializeState()

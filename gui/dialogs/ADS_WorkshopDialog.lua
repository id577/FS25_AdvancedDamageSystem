ADS_WorkshopDialog = {}
ADS_WorkshopDialog.INSTANCE = nil

local ADS_WorkshopDialog_mt = Class(ADS_WorkshopDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local ORDER_ITEMS = {
    {id = "turbocharger_repair", name = "Turbocharger repair", price = 5800, hours = 2.4, icon = "components/turbocharger.dds"},
    {id = "turbocharger_replace", name = "Turbocharger replacement", price = 7600, hours = 2.8, icon = "components/turbocharger.dds"},
    {id = "motor_oil_top_up", name = "Motor oil top up", price = 120, hours = 0.1, icon = "consumables/motorOil.dds"},
    {id = "motor_oil_replace", name = "Motor oil replacement", price = 240, hours = 0.2, icon = "consumables/motorOil.dds"},
    {id = "air_filter_replace", name = "Air filter replacement", price = 340, hours = 0.3, icon = "consumables/airFilter.dds"},
    {id = "brake_mechanisms_repair", name = "Brake mechanisms repair", price = 2100, hours = 1.5, icon = "components/brakeMechanisms.dds"},
    {id = "brake_mechanisms_replace", name = "Brake mechanisms replacement", price = 720, hours = 0.8, icon = "components/brakeMechanisms.dds"},
    {id = "hydraulic_oil_top_up", name = "Hydraulic oil top up", price = 150, hours = 0.1, icon = "consumables/transmissionHydraulicOil.dds"},
    {id = "hydraulic_oil_replace", name = "Hydraulic oil replacement", price = 380, hours = 0.3, icon = "consumables/transmissionHydraulicOil.dds"},
    {id = "battery_replace", name = "Battery replacement", price = 460, hours = 0.4, icon = "consumables/battery.dds"},
    {id = "coolant_top_up", name = "Coolant top up", price = 90, hours = 0.1, icon = "consumables/coolant.dds"},
    {id = "coolant_replace", name = "Coolant replacement", price = 260, hours = 0.2, icon = "consumables/coolant.dds"},
    {id = "fuel_filter_replace", name = "Fuel filter replacement", price = 310, hours = 0.3, icon = "consumables/fuelFilter.dds"},
    {id = "oil_pump_repair", name = "Oil pump repair", price = 1450, hours = 1.2, icon = "components/engineOilPump.dds"},
    {id = "oil_pump_replace", name = "Oil pump replacement", price = 1900, hours = 1.5, icon = "components/engineOilPump.dds"},
    {id = "alternator_repair", name = "Alternator repair", price = 980, hours = 0.9, icon = "components/alternator.dds"},
    {id = "alternator_replace", name = "Alternator replacement", price = 1250, hours = 1.1, icon = "components/alternator.dds"},
    {id = "radiator_repair", name = "Radiator repair", price = 1100, hours = 1.0, icon = "components/radiator.dds"},
    {id = "radiator_replace", name = "Radiator replacement", price = 1650, hours = 1.3, icon = "components/radiator.dds"},
    {id = "starter_motor_repair", name = "Starter motor repair", price = 760, hours = 0.7, icon = "components/starterMotor.dds"},
    {id = "starter_motor_replace", name = "Starter motor replacement", price = 1080, hours = 0.9, icon = "components/starterMotor.dds"}
}

local SERVICE_ICON_DIRECTORY = modDirectory .. "images/gui/icons/service/"
local WORKSHOP_ICON_DIRECTORY = modDirectory .. "images/gui/icons/workshop/"

local EXCLUSIVE_ACTIONS = {
    turbocharger_repair = "turbocharger_replace",
    turbocharger_replace = "turbocharger_repair",
    motor_oil_top_up = "motor_oil_replace",
    motor_oil_replace = "motor_oil_top_up",
    brake_mechanisms_repair = "brake_mechanisms_replace",
    brake_mechanisms_replace = "brake_mechanisms_repair",
    hydraulic_oil_top_up = "hydraulic_oil_replace",
    hydraulic_oil_replace = "hydraulic_oil_top_up",
    coolant_top_up = "coolant_replace",
    coolant_replace = "coolant_top_up",
    oil_pump_repair = "oil_pump_replace",
    oil_pump_replace = "oil_pump_repair",
    alternator_repair = "alternator_replace",
    alternator_replace = "alternator_repair",
    radiator_repair = "radiator_replace",
    radiator_replace = "radiator_repair",
    starter_motor_repair = "starter_motor_replace",
    starter_motor_replace = "starter_motor_repair"
}

local INSPECTION_DURATION_MS = 3000
local MAX_SERVICE_PACKAGES = 3
local QUALITY_TYPE_CONSUMABLE = "consumable"
local QUALITY_TYPE_COMPONENT = "component"

local CONSUMABLE_QUALITY_OPTIONS = {
    {value = "LIZARD", textKey = "ads_ws_quality_lizard", fallback = "Lizard"},
    {value = "ORIGINAL", textKey = "ads_ws_quality_original", fallback = "Original"},
    {value = "PREMIUM", textKey = "ads_ws_quality_premium", fallback = "Premium"}
}

local CONSUMABLE_CATALOG = {
    {id = "motorOil", nameKey = "ads_ws_consumable_motor_oil", name = "Engine oil", fluid = true, sectionId = "fluids"},
    {id = "transmissionHydraulicOil", nameKey = "ads_ws_consumable_transmission_hydraulic_oil", name = "Transmission / hydraulic oil", fluid = true, sectionId = "fluids"},
    {id = "coolant", nameKey = "ads_ws_consumable_coolant", name = "Coolant", fluid = true, sectionId = "fluids"},
    {id = "oilFilter", nameKey = "ads_ws_consumable_oil_filter", name = "Engine oil filter", sectionId = "filters"},
    {id = "transmissionHydraulicOilFilter", nameKey = "ads_ws_consumable_transmission_hydraulic_filter", name = "Transmission / hydraulic oil filter", sectionId = "filters"},
    {id = "airFilter", nameKey = "ads_ws_consumable_air_filter", name = "Air filter", sectionId = "filters"},
    {id = "fuelFilter", nameKey = "ads_ws_consumable_fuel_filter", name = "Fuel filter", sectionId = "filters"},
    {id = "workUnitLubrication", nameKey = "ads_ws_consumable_work_unit_lubrication", name = "Work unit lubrication", fluid = true, sectionId = "lubrication"},
    {id = "chassisLubrication", nameKey = "ads_ws_consumable_chassis_lubrication", name = "Chassis lubrication", fluid = true, sectionId = "lubrication"},
    {id = "loaderLubrication", nameKey = "ads_ws_consumable_loader_lubrication", name = "Loader lubrication", fluid = true, sectionId = "lubrication"},
    {id = "hitchLubrication", nameKey = "ads_ws_consumable_hitch_lubrication", name = "Hitch lubrication", fluid = true, sectionId = "lubrication"},
    {id = "battery", nameKey = "ads_ws_consumable_battery", name = "Battery", sectionId = "other"}
}

local MAINTENANCE_SECTIONS = {
    {id = "fluids", titleKey = "ads_ws_section_fluids", fallback = "Technical fluids"},
    {id = "filters", titleKey = "ads_ws_section_filters", fallback = "Filters"},
    {id = "lubrication", titleKey = "ads_ws_section_lubrication", fallback = "Lubrication"},
    {id = "other", titleKey = "ads_ws_section_other", fallback = "Other"}
}

local ORDER_ITEM_BY_ID = {}
for _, item in ipairs(ORDER_ITEMS) do
    ORDER_ITEM_BY_ID[item.id] = item
end

local function registerOrderItem(item)
    local existing = ORDER_ITEM_BY_ID[item.id]
    if existing ~= nil then
        existing.name = item.name
        existing.price = item.price
        existing.hours = item.hours
        existing.icon = item.icon
        existing.qualityType = item.qualityType
        return existing
    end
    ORDER_ITEMS[#ORDER_ITEMS + 1] = item
    ORDER_ITEM_BY_ID[item.id] = item
    return item
end

local function getLocalizedText(key, fallback)
    local text = key ~= nil and g_i18n:getText(key) or nil
    if text == nil or text == "" or text == key then
        text = fallback or key or "-"
    end
    return text
end

local function formatOrderActionName(subject, actionKey, actionFallback)
    return string.format(
        "%s - %s",
        subject,
        getLocalizedText(actionKey, actionFallback)
    )
end

local function getComponentQualityOptions()
    local partTypes = AdvancedDamageSystem.PART_TYPES
    return {
        {value = partTypes.USED, textKey = partTypes.USED, fallback = "Used"},
        {value = partTypes.AFTERMARKET, textKey = partTypes.AFTERMARKET, fallback = "Aftermarket"},
        {value = partTypes.OEM, textKey = partTypes.OEM, fallback = "OEM"},
        {value = partTypes.PREMIUM, textKey = partTypes.PREMIUM, fallback = "Premium"}
    }
end

local function getQualityOptions(qualityType)
    if qualityType == QUALITY_TYPE_COMPONENT then
        return getComponentQualityOptions()
    elseif qualityType == QUALITY_TYPE_CONSUMABLE then
        return CONSUMABLE_QUALITY_OPTIONS
    end
    return {}
end

local function getQualityOptionIndex(qualityType, quality)
    for index, option in ipairs(getQualityOptions(qualityType)) do
        if option.value == quality then
            return index
        end
    end
    return 1
end

local function getLocalizedQualityTexts(qualityType)
    local texts = {}
    for _, option in ipairs(getQualityOptions(qualityType)) do
        texts[#texts + 1] = getLocalizedText(option.textKey, option.fallback)
    end
    return texts
end

local function getDefaultQualityForType(self, qualityType)
    if qualityType == QUALITY_TYPE_COMPONENT then
        return self.defaultComponentQuality or AdvancedDamageSystem.PART_TYPES.OEM
    elseif qualityType == QUALITY_TYPE_CONSUMABLE then
        return self.defaultConsumableQuality or "ORIGINAL"
    end
    return nil
end

local function getOrderItemQuality(self, item)
    if item == nil or item.qualityType == nil then
        return nil
    end
    return self.orderQualityById[item.id] or getDefaultQualityForType(self, item.qualityType)
end

local function getQualityPriceMultiplier(qualityType, quality)
    local maintenanceConfig = ADS_Config.MAINTENANCE
    if qualityType == QUALITY_TYPE_CONSUMABLE then
        local multipliers = maintenanceConfig.CONSUMABLE_QUALITY_PRICE_MULTIPLIERS or {}
        return tonumber(multipliers[quality]) or 1
    elseif qualityType == QUALITY_TYPE_COMPONENT then
        local multipliers = maintenanceConfig.PARTS_PRICE_MULTIPLIERS or {}
        local partTypes = AdvancedDamageSystem.PART_TYPES
        if quality == partTypes.USED then
            return tonumber(multipliers.USED) or 1
        elseif quality == partTypes.AFTERMARKET then
            return tonumber(multipliers.AFTERMARKET) or 1
        elseif quality == partTypes.PREMIUM then
            return tonumber(multipliers.PREMIUM) or 1
        end
        return tonumber(multipliers.OEM) or 1
    end
    return 1
end

local function getOrderItemPrice(self, item, qualityOverride)
    if item == nil then
        return 0
    end
    local quality = qualityOverride or getOrderItemQuality(self, item)
    local multiplier = getQualityPriceMultiplier(item.qualityType, quality)
    return math.floor((tonumber(item.price) or 0) * multiplier + 0.5)
end

local COMPONENT_CONDITION_DESCRIPTION = {
    ["ads_spec_state_excellent"] = {
        key = "ads_ws_detail_condition_excellent_description",
        fallback = "No significant wear detected. The component operates at full efficiency."
    },
    ["ads_spec_state_good"] = {
        key = "ads_ws_detail_condition_good_description",
        fallback = "Light wear is present. The component remains fully serviceable."
    },
    ["ads_spec_state_normal"] = {
        key = "ads_ws_detail_condition_normal_description",
        fallback = "Moderate wear. The component remains operational; continued use will increase wear and failure risk."
    },
    ["ads_spec_state_bad"] = {
        key = "ads_ws_detail_condition_bad_description",
        fallback = "Heavy wear. Efficiency and reliability may be reduced; service is recommended."
    },
    ["ads_spec_state_terrible"] = {
        key = "ads_ws_detail_condition_terrible_description",
        fallback = "Critical wear. Failure risk is high and continued operation is not recommended."
    }
}

local function getComponentConditionDescription(conditionState)
    local description = COMPONENT_CONDITION_DESCRIPTION[conditionState]
    if description == nil then
        return getLocalizedText(
            "ads_ws_detail_condition_unknown_description",
            "The component has not been inspected. Detailed condition data is unavailable."
        )
    end
    return getLocalizedText(description.key, description.fallback)
end

local function getRepairComplexityText(complexity)
    complexity = tonumber(complexity) or 0
    if complexity >= 0.875 then
        return getLocalizedText("ads_ws_detail_complexity_specialist", "Specialist")
    elseif complexity >= 0.625 then
        return getLocalizedText("ads_ws_detail_complexity_high", "High")
    elseif complexity >= 0.375 then
        return getLocalizedText("ads_ws_detail_complexity_medium", "Medium")
    end
    return getLocalizedText("ads_ws_detail_complexity_low", "Low")
end

local function getConditionStateForValue(value)
    value = tonumber(value)
    if value == nil then
        return AdvancedDamageSystem.STATES.UNKNOWN
    elseif value < 0.20 then
        return AdvancedDamageSystem.STATES.TERRIBLE
    elseif value < 0.40 then
        return AdvancedDamageSystem.STATES.BAD
    elseif value < 0.60 then
        return AdvancedDamageSystem.STATES.NORMAL
    elseif value < 0.80 then
        return AdvancedDamageSystem.STATES.GOOD
    end
    return AdvancedDamageSystem.STATES.EXCELLENT
end

local function formatPercent(value, inverse)
    local normalized = tonumber(value)
    if normalized == nil then
        return getLocalizedText(AdvancedDamageSystem.STATES.UNKNOWN, "Unknown")
    end
    normalized = math.clamp(normalized, 0, 1)
    if inverse then
        normalized = 1 - normalized
    end
    return string.format("%d%%", math.floor(normalized * 100 + 0.5))
end

local function cloneServiceRow(source, status)
    if source == nil then
        return nil
    end
    local row = {}
    for key, value in pairs(source) do
        if key == "detailMetrics" and type(value) == "table" then
            row.detailMetrics = {}
            for index, metric in ipairs(value) do
                row.detailMetrics[index] = {label = metric.label, value = metric.value}
            end
        else
            row[key] = value
        end
    end
    row.status = status or row.status
    return row
end

local function setCellAttributeText(cell, attributeName, value)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setText(value or "")
    end
end

local function setCellAttributeVisible(cell, attributeName, visible)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setVisible(visible)
    end
end

local function setCellAttributePositionPx(cell, attributeName, x, y)
    local element = cell ~= nil and cell:getAttribute(attributeName) or nil
    if element ~= nil then
        element:setPosition(unpack(GuiUtils.getNormalizedScreenValues(
            string.format("%dpx %dpx", x, y),
            element.position
        )))
    end
end

local function formatOrderItemHours(item)
    local unit = getLocalizedText("ads_ws_hours_unit", "h")
    return string.format("%.1f %s", tonumber(item ~= nil and item.hours) or 0, string.upper(unit))
end

local function formatClock(hourValue)
    local totalMinutes = math.floor(((tonumber(hourValue) or 0) % 24) * 60 + 0.5)
    return string.format("%02d:%02d", math.floor(totalMinutes / 60) % 24, totalMinutes % 60)
end

local function getOrderId(element)
    return element ~= nil and (element.adsOrderId or element.name) or nil
end

local function getServicePackageDefinitions()
    local workshopConfig = ADS_Config ~= nil
        and ADS_Config.MAINTENANCE ~= nil
        and ADS_Config.MAINTENANCE.WORKSHOP or nil
    return workshopConfig ~= nil and workshopConfig.SERVICE_PACKAGES or {}
end

local function getServicePackageDefinition(packageId)
    for _, definition in ipairs(getServicePackageDefinitions()) do
        if definition.id == packageId then
            return definition
        end
    end
    return nil
end

local function formatServicePackageInterval(multiplier)
    local maintenanceConfig = ADS_Config ~= nil and ADS_Config.MAINTENANCE or nil
    local baseInterval = tonumber(maintenanceConfig ~= nil and maintenanceConfig.INTERVAL)
        or tonumber(maintenanceConfig ~= nil and maintenanceConfig.DEFAULT_INTERVAL)
        or 5
    local interval = math.max(baseInterval * (tonumber(multiplier) or 1), 0)
    local roundedInterval = math.floor(interval * 10 + 0.5) / 10
    local value = math.abs(roundedInterval - math.floor(roundedInterval + 0.5)) < 0.001
        and string.format("%d", math.floor(roundedInterval + 0.5))
        or string.format("%.1f", roundedInterval)
    return string.format("%s %s", value, string.upper(getLocalizedText("ads_ws_hours_unit", "h")))
end

function ADS_WorkshopDialog.register()
    local dialog = ADS_WorkshopDialog.new()
    g_gui:loadGui(modDirectory .. "gui/dialogs/ADS_WorkshopDialog.xml", "ADS_WorkshopDialog", dialog)
    dialog:loadPrototypeIcons()
    dialog:loadWorkshopIcons()
    ADS_WorkshopDialog.INSTANCE = dialog
end

function ADS_WorkshopDialog.new(target, customMt)
    local dialog = MessageDialog.new(target, customMt or ADS_WorkshopDialog_mt)
    dialog.vehicle = nil
    dialog.isDialogOpen = false
    dialog.lastObservedStatus = nil
    dialog.activePage = "overview"
    dialog.orderSelection = {}
    dialog.orderQualityById = {}
    dialog.orderListItems = {}
    dialog.defaultConsumableQuality = "ORIGINAL"
    dialog.defaultComponentQuality = AdvancedDamageSystem.PART_TYPES.OEM
    dialog.inspectionComplete = false
    dialog.inspectionInProgress = false
    dialog.inspectionElapsed = 0
    dialog.maintenanceData = {}
    dialog.repairData = {}
    dialog.maintenanceSections = {}
    dialog.repairSections = {}
    dialog.overviewSections = {}
    dialog.expandedServiceRows = {}
    dialog.headerTimeElapsed = 0
    return dialog
end

function ADS_WorkshopDialog.show(vehicle)
    if ADS_WorkshopDialog.INSTANCE == nil then
        ADS_WorkshopDialog.register()
    end

    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return
    end

    local dialog = ADS_WorkshopDialog.INSTANCE
    dialog.vehicle = vehicle
    dialog.workshopType = AdvancedDamageSystem.WORKSHOP.DEALER
    dialog.lastObservedStatus = vehicle:getCurrentStatus()

    if g_workshopScreen ~= nil then
        if g_workshopScreen.isOwnWorkshop then
            dialog.workshopType = AdvancedDamageSystem.WORKSHOP.OWN
        elseif g_workshopScreen.isMobileWorkshop then
            dialog.workshopType = AdvancedDamageSystem.WORKSHOP.MOBILE
        end
    end

    dialog:updateScreen()
    g_gui:showDialog("ADS_WorkshopDialog")
end

function ADS_WorkshopDialog:updateScreen()
    if self.vehicle == nil then
        return
    end

    self.lastObservedStatus = self.vehicle:getCurrentStatus()
    self.vehicleImage:setImageFilename(self.vehicle:getImageFilename())
    self.vehicleNameValue:setText(self.vehicle:getFullName())
    self.operatingHoursValue:setText(string.format(
        "%s %s",
        self.vehicle:getFormattedOperatingTime(),
        g_i18n:getText("ads_ws_hours_unit")
    ))
    self.vehicleAgeElement:setText(string.format(
        "%d %s",
        math.floor(tonumber(self.vehicle.age) or 0),
        g_i18n:getText("ads_ws_age_unit")
    ))

    local sellPrice = self.vehicle.getSellPrice ~= nil and tonumber(self.vehicle:getSellPrice()) or 0
    local purchasePrice = self.vehicle.getPrice ~= nil and tonumber(self.vehicle:getPrice()) or sellPrice
    local currentValue = math.min(
        math.floor(sellPrice * EconomyManager.DIRECT_SELL_MULTIPLIER),
        purchasePrice
    )
    local currentValueText = g_i18n:formatMoney(currentValue, 0, true, false)
    local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(self.vehicle.configFileName) or nil
    local newPrice = nil
    if storeItem ~= nil then
        newPrice = StoreItemUtil.getDefaultPrice(storeItem, self.vehicle.configurations)
        if newPrice == nil or newPrice <= 0 then
            newPrice = storeItem.price
        end
    end
    if newPrice ~= nil and newPrice > 0 then
        self.vehicleValueElement:setText(string.format(
            "%s / %s",
            currentValueText,
            g_i18n:formatMoney(newPrice, 0, true, false)
        ))
    else
        self.vehicleValueElement:setText(currentValueText)
    end

    local inspectedService, isCompleteServiceInspection = self.vehicle:getLastInspectedService()
    local serviceIntervalRemaining = ADS_Utils.getServiceIntervalRemainingRatio(inspectedService)
    self.serviceValueElement:setText(ADS_Utils.formatService(inspectedService, isCompleteServiceInspection))
    self.serviceValueElement:setTextColor(ADS_Utils.getValueColor(
        serviceIntervalRemaining,
        0.9,
        0.5,
        0.2,
        0.001,
        isCompleteServiceInspection == true
    ))

    local condition, isCompleteConditionInspection = self.vehicle:getLastInspectedCondition()
    self.conditionValueElement:setText(ADS_Utils.formatCondition(condition, isCompleteConditionInspection))
    self.conditionValueElement:setTextColor(ADS_Utils.getValueColor(condition, 0.8, 0.6, 0.4, 0.2, false))
    self.lastMaintenanceElement:setText(ADS_Utils.formatTimeAgo(self.vehicle:getLastMaintenanceDate()))
    self.serviceIntervalValueElement:setText(ADS_Utils.formatOperatingHours(
        tonumber(self.vehicle:getHoursSinceLastMaintenance()) or 0,
        tonumber(self.vehicle:getMaintenanceInterval()) or 0
    ))

    local maintainability = self.vehicle.spec_AdvancedDamageSystem.maintainability or 1
    self.maintainabilityValueElement:setText(ADS_Utils.formatMaintainability(maintainability))
    self.maintainabilityValueElement:setTextColor(ADS_Utils.getValueColor(
        maintainability,
        1.2,
        1.1,
        1.0,
        0.9,
        false
    ))

    if g_currentMission ~= nil then
        local balanceText = g_i18n:formatMoney(math.floor(g_currentMission:getMoney()), 0, true, false)
        self.balanceElement:setText(balanceText)
        ADS_Utils.updateMoneyBoxLayout(
            self.balanceTitleElement,
            self.balanceElement,
            self.moneyBox,
            self.moneyBoxBg,
            g_i18n:getText("ui_balance"),
            balanceText
        )
    end

    self:updateServiceProgressText()
end

function ADS_WorkshopDialog:updateServiceProgressText()
    if self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystem == nil then
        return
    end
end

function ADS_WorkshopDialog:onCreate()
end

local function getVehicleBasePrice(vehicle)
    local storeItem = vehicle ~= nil and g_storeManager ~= nil
        and g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        or nil
    return math.max(tonumber(storeItem ~= nil and storeItem.price)
        or tonumber(vehicle ~= nil and vehicle.getPrice ~= nil and vehicle:getPrice())
        or 50000, 1)
end

local function getConsumableCondition(state)
    if state == nil then
        return nil
    end
    if state.health ~= nil then
        return math.clamp(tonumber(state.health) or 1, 0, 1)
    elseif state.clogging ~= nil then
        return math.clamp(1 - (tonumber(state.clogging) or 0), 0, 1)
    end
    return math.clamp(math.min(
        tonumber(state.level) or 1,
        tonumber(state.quality) or 1,
        1 - (tonumber(state.contamination) or 0)
    ), 0, 1)
end

function ADS_WorkshopDialog:buildServiceData()
    self.maintenanceData = {}
    self.repairData = {}
    self.maintenanceSections = {}
    self.repairSections = {}
    self.overviewSections = {}

    local maintenanceSectionById = {}
    local maintenanceRowById = {}
    local repairRowById = {}
    for _, definition in ipairs(MAINTENANCE_SECTIONS) do
        local section = {
            id = definition.id,
            title = getLocalizedText(definition.titleKey, definition.fallback),
            items = {}
        }
        self.maintenanceSections[#self.maintenanceSections + 1] = section
        maintenanceSectionById[definition.id] = section
    end

    local spec = self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem or nil
    local consumableStates = spec ~= nil and spec.consumables or {}
    for _, definition in ipairs(CONSUMABLE_CATALOG) do
        local displayName = getLocalizedText(definition.nameKey, definition.name)
        local consumableState = consumableStates[definition.id]
        local condition = getConsumableCondition(consumableState)
        local isLubrication = definition.sectionId == "lubrication"
        local replaceId = "consumable_" .. definition.id .. "_replace"
        local topUpId = definition.fluid and ("consumable_" .. definition.id .. "_top_up") or nil
        local priceScale = definition.fluid and 0.0028 or 0.0045
        local replaceItem = nil
        if not isLubrication then
            replaceItem = registerOrderItem({
                id = replaceId,
                name = formatOrderActionName(displayName, "ads_ws_detail_replace", "Replace"),
                price = math.floor(getVehicleBasePrice(self.vehicle) * priceScale + 0.5),
                hours = definition.fluid and 0.5 or 0.4,
                icon = "consumables/" .. definition.id .. ".dds",
                qualityType = QUALITY_TYPE_CONSUMABLE
            })
        end
        local topUpItem = nil
        if topUpId ~= nil and not isLubrication then
            topUpItem = registerOrderItem({
                id = topUpId,
                name = formatOrderActionName(displayName, "ads_ws_detail_top_up", "Top up"),
                price = math.floor(replaceItem.price * 0.45 + 0.5),
                hours = 0.2,
                icon = replaceItem.icon
            })
            EXCLUSIVE_ACTIONS[topUpId] = replaceId
            EXCLUSIVE_ACTIONS[replaceId] = topUpId
        end
        local lubricationId = "consumable_" .. definition.id .. "_lubricate"
        local lubricationItem = nil
        if isLubrication then
            lubricationItem = registerOrderItem({
                id = lubricationId,
                name = displayName,
                price = math.floor(getVehicleBasePrice(self.vehicle) * priceScale + 0.5),
                hours = 0.2,
                icon = "consumables/" .. definition.id .. ".dds"
            })
        end
        local detailKind = isLubrication and "lubrication"
            or (definition.fluid and "fluid"
                or (definition.id == "battery" and "battery" or "filter"))
        local detailMetrics = {}
        if detailKind == "fluid" then
            detailMetrics = {
                {label = getLocalizedText("ads_ws_detail_level", "Level"), value = formatPercent(consumableState ~= nil and consumableState.level)},
                {label = getLocalizedText("ads_ws_detail_quality", "Quality"), value = formatPercent(consumableState ~= nil and consumableState.quality)}
            }
            if consumableState ~= nil and consumableState.contamination ~= nil then
                detailMetrics[#detailMetrics + 1] = {
                    label = getLocalizedText("ads_ws_detail_contamination", "Contamination"),
                    value = formatPercent(consumableState.contamination)
                }
            end
        elseif detailKind == "filter" then
            detailMetrics = {
                {label = getLocalizedText("ads_ws_label_condition", "Condition"), value = formatPercent(condition)},
                {label = getLocalizedText("ads_ws_detail_clogging", "Clogging"), value = formatPercent(consumableState ~= nil and consumableState.clogging)}
            }
        elseif detailKind == "battery" then
            detailMetrics = {
                {label = getLocalizedText("ads_ws_label_condition", "Condition"), value = formatPercent(condition)}
            }
        else
            detailMetrics = {
                {label = getLocalizedText("ads_ws_detail_level", "Level"), value = formatPercent(consumableState ~= nil and consumableState.level)}
            }
        end

        local conditionState = getConditionStateForValue(condition)
        local descriptionKey = condition ~= nil and condition < 0.6
            and ("ads_ws_detail_" .. detailKind .. "_attention_description")
            or ("ads_ws_detail_" .. detailKind .. "_normal_description")
        local descriptionFallback = ({
            fluid = condition ~= nil and condition < 0.6
                and "Fluid condition requires attention. Top up restores the level; replacement restores level and quality."
                or "Fluid level and quality are within the normal operating range.",
            filter = condition ~= nil and condition < 0.6
                and "The filter is restricted by contamination. Replacement restores full flow and filtration efficiency."
                or "The filter remains serviceable and provides normal flow.",
            battery = condition ~= nil and condition < 0.6
                and "Battery health is reduced. Replacement restores starting and electrical reliability."
                or "Battery health and electrical reliability are normal.",
            lubrication = condition ~= nil and condition < 0.6
                and "Lubrication is insufficient. Servicing restores the lubrication level and reduces component wear."
                or "The lubrication point currently has a sufficient lubricant level."
        })[detailKind]

        local primaryId = nil
        local secondaryId = nil
        local primaryActionKind = nil
        local secondaryActionKind = nil
        if isLubrication then
            primaryId = lubricationItem.id
            primaryActionKind = "lubricate"
        elseif topUpItem ~= nil then
            primaryId = topUpItem.id
            primaryActionKind = "topUp"
            secondaryId = replaceItem.id
            secondaryActionKind = "replaceFluid"
        elseif replaceItem ~= nil then
            primaryId = replaceItem.id
            primaryActionKind = "replaceConsumable"
        end

        local row = {
            name = displayName,
            status = condition ~= nil and string.format("%d%%", math.floor(condition * 100 + 0.5)) or "Available",
            system = isLubrication and getLocalizedText("ads_ws_detail_lubrication", "Lubrication")
                or (definition.fluid and getLocalizedText("ads_ws_detail_fluid", "Fluid")
                    or getLocalizedText("ads_ws_detail_consumable", "Consumable")),
            icon = (replaceItem or lubricationItem).icon,
            lubrication = isLubrication,
            primaryId = primaryId,
            secondaryId = secondaryId,
            primaryActionKind = primaryActionKind,
            secondaryActionKind = secondaryActionKind,
            detailKind = detailKind,
            detailMetrics = detailMetrics,
            detailDescription = getLocalizedText(descriptionKey, descriptionFallback),
            detailFooterLabel = getLocalizedText("ads_ws_detail_service_type", "Service type"),
            detailFooterValue = isLubrication
                and getLocalizedText("ads_ws_detail_lubricate", "Lubricate")
                or (topUpItem ~= nil
                    and getLocalizedText("ads_ws_detail_top_up_and_replace", "Top up / Replace")
                    or getLocalizedText("ads_ws_detail_replace", "Replace")),
            conditionState = conditionState,
            condition = condition
        }
        self.maintenanceData[#self.maintenanceData + 1] = row
        maintenanceRowById[definition.id] = row
        local section = maintenanceSectionById[definition.sectionId]
        if section ~= nil then
            section.items[#section.items + 1] = row
        end
    end

    local applicableComponents = ADS_Components ~= nil and ADS_Components.getOrderedComponents ~= nil
        and ADS_Components.getOrderedComponents()
        or {}
    local vehiclePrice = getVehicleBasePrice(self.vehicle)
    for _, definition in ipairs(applicableComponents) do
        local state = ADS_Components.getComponentState(self.vehicle, definition.id)
        local condition = state ~= nil and math.clamp(
            tonumber(state.condition) or tonumber(state.resource) or 1, 0, 1
        ) or nil
        local repairId = "component_" .. definition.id .. "_repair"
        local replaceId = "component_" .. definition.id .. "_replace"
        local replacementPrice = math.max(math.floor(
            vehiclePrice * math.max(tonumber(definition.priceRatio) or 0.005, 0.001) + 0.5
        ), 50)
        registerOrderItem({
            id = repairId,
            name = formatOrderActionName(
                getLocalizedText(definition.name, definition.id),
                "ads_ws_detail_repair",
                "Repair"
            ),
            price = math.max(math.floor(replacementPrice * 0.55 + 0.5), 25),
            hours = math.max((tonumber(definition.laborHours) or 0.5) * 0.75, 0.1),
            icon = "components/" .. definition.id .. ".dds"
        })
        registerOrderItem({
            id = replaceId,
            name = formatOrderActionName(
                getLocalizedText(definition.name, definition.id),
                "ads_ws_detail_replace",
                "Replace"
            ),
            price = replacementPrice,
            hours = math.max(tonumber(definition.laborHours) or 0.5, 0.1),
            icon = "components/" .. definition.id .. ".dds",
            qualityType = QUALITY_TYPE_COMPONENT
        })
        EXCLUSIVE_ACTIONS[repairId] = replaceId
        EXCLUSIVE_ACTIONS[replaceId] = repairId

        local systemDefinition = ADS_Components.SYSTEMS_BY_ID ~= nil
            and ADS_Components.SYSTEMS_BY_ID[definition.systemId] or nil
        local systemTitle = getLocalizedText(
            systemDefinition ~= nil and systemDefinition.name,
            definition.systemId
        )
        local row = {
            name = getLocalizedText(definition.name, definition.id),
            status = condition ~= nil and string.format("%d%%", math.floor(condition * 100 + 0.5)) or "UNKNOWN",
            system = systemTitle,
            icon = "components/" .. definition.id .. ".dds",
            lubrication = false,
            primaryId = repairId,
            secondaryId = replaceId,
            primaryActionKind = "repair",
            secondaryActionKind = "replaceComponent",
            componentId = definition.id,
            resource = state ~= nil and math.clamp(tonumber(state.resource) or 1, 0, 1) or nil,
            condition = condition,
            efficiency = state ~= nil and math.clamp(tonumber(state.efficiency) or 1, 0, 1) or nil,
            conditionState = state ~= nil and ADS_Components.getComponentConditionState(
                self.vehicle,
                definition.id
            ) or AdvancedDamageSystem.STATES.UNKNOWN,
            repairComplexity = definition.repairComplexity,
            detailMetrics = {
                {label = getLocalizedText("ads_ws_detail_wear", "Wear"), value = formatPercent(state ~= nil and state.resource, true)},
                {
                    label = getLocalizedText("ads_ws_label_condition", "Condition"),
                    value = condition ~= nil and string.format(
                        "%d%% - %s",
                        math.floor(condition * 100 + 0.5),
                        getLocalizedText(state ~= nil and ADS_Components.getComponentConditionState(
                            self.vehicle,
                            definition.id
                        ) or AdvancedDamageSystem.STATES.UNKNOWN, "Unknown")
                    ) or getLocalizedText(AdvancedDamageSystem.STATES.UNKNOWN, "Unknown")
                },
                {label = getLocalizedText("ads_ws_detail_efficiency", "Efficiency"), value = formatPercent(state ~= nil and state.efficiency)}
            },
            detailDescription = getComponentConditionDescription(state ~= nil
                and ADS_Components.getComponentConditionState(self.vehicle, definition.id)
                or AdvancedDamageSystem.STATES.UNKNOWN),
            detailFooterLabel = getLocalizedText("ads_ws_detail_repair_complexity", "Repair complexity"),
            detailFooterValue = getRepairComplexityText(definition.repairComplexity)
        }
        self.repairData[#self.repairData + 1] = row
        repairRowById[definition.id] = row

        local section = self.repairSections[#self.repairSections]
        if section == nil or section.id ~= definition.systemId then
            section = {id = definition.systemId, title = systemTitle, items = {}}
            self.repairSections[#self.repairSections + 1] = section
        end
        section.items[#section.items + 1] = row
    end

    local criticalItems = {}
    local recommendedItems = {}
    local function addOverviewItem(target, source, status)
        local row = cloneServiceRow(source, status)
        if row ~= nil then
            target[#target + 1] = row
        end
    end
    addOverviewItem(criticalItems, repairRowById.turbocharger,
        getLocalizedText("ads_ws_overview_status_fault_confirmed", "Fault confirmed"))
    addOverviewItem(criticalItems, repairRowById.brakeMechanisms,
        getLocalizedText("ads_ws_overview_status_critical_wear", "Critical wear"))
    addOverviewItem(recommendedItems, maintenanceRowById.motorOil,
        getLocalizedText("ads_ws_overview_status_low_level", "Low level"))
    addOverviewItem(recommendedItems, maintenanceRowById.airFilter,
        getLocalizedText("ads_ws_overview_status_replacement_due", "Replacement due"))

    self.overviewSections = {
        {
            id = "critical",
            title = getLocalizedText("ads_ws_overview_critical", "Critical recommendations"),
            titleColor = {0.9, 0.16, 0.12, 1},
            statusColor = {0.9, 0.16, 0.12, 1},
            items = criticalItems
        },
        {
            id = "recommended",
            title = getLocalizedText("ads_ws_overview_recommended", "Recommended work"),
            titleColor = {0.95, 0.78, 0.02, 1},
            statusColor = {0.95, 0.78, 0.02, 1},
            items = recommendedItems
        }
    }
end

function ADS_WorkshopDialog:setupServiceLists()
    for _, list in ipairs({self.overviewList, self.maintenanceList, self.repairList}) do
        if list ~= nil then
            list:setDataSource(self)
            list:setDelegate(self)
            list:reloadData()
        end
    end
    if self.orderList ~= nil then
        self.orderList:setDataSource(self)
        self.orderList:setDelegate(self)
    end
end

local function getServiceListSections(self, list)
    if list == self.overviewList then
        return self.overviewSections
    elseif list == self.maintenanceList then
        return self.maintenanceSections
    elseif list == self.repairList then
        return self.repairSections
    end
    return nil
end

function ADS_WorkshopDialog:getNumberOfSections(list)
    if list == self.orderList then
        return 1
    end
    local sections = getServiceListSections(self, list)
    return sections ~= nil and #sections or 0
end

function ADS_WorkshopDialog:getTitleForSectionHeader(list, section)
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    return sectionData ~= nil and sectionData.title or nil
end

function ADS_WorkshopDialog:populateSectionHeader(list, section, cell)
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local title = cell ~= nil and cell:getAttribute("sectionTitle") or nil
    if sectionData == nil or title == nil then
        return
    end

    title:setText(sectionData.title or "")
    local color = sectionData.titleColor or {0.455, 0.565, 0.115, 1}
    title:setTextColor(color[1], color[2], color[3], color[4])
end

function ADS_WorkshopDialog:getNumberOfItemsInSection(list, section)
    if list == self.orderList then
        return #(self.orderListItems or {})
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    return sectionData ~= nil and #sectionData.items or 0
end

function ADS_WorkshopDialog:getCellTypeForItemInSection(list, section, index)
    if list == self.orderList then
        return "orderRowTemplate"
    end
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    local expanded = row ~= nil and self.expandedServiceRows[row] == true

    if list == self.maintenanceList then
        return expanded and "maintenanceExpandedRowTemplate" or "maintenanceRowTemplate"
    elseif list == self.overviewList then
        return expanded and "overviewExpandedRowTemplate" or "overviewRowTemplate"
    end
    return expanded and "repairExpandedRowTemplate" or "repairRowTemplate"
end

function ADS_WorkshopDialog:onClickServiceRow(list, section, index)
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if row == nil then
        return
    end

    self.expandedServiceRows[row] = not (self.expandedServiceRows[row] == true)
    list:reloadData(true)
end

function ADS_WorkshopDialog:onClickExpandServiceRow(button)
    local row = button ~= nil and button.adsServiceRow or nil
    local list = button ~= nil and button.adsServiceList or nil
    if row == nil or list == nil then
        return
    end

    self.expandedServiceRows[row] = not (self.expandedServiceRows[row] == true)
    list:reloadData(true)
end

local function configureDynamicAction(self, button, icon, surface, selectedSurface, actionId, iconFilename)
    if button == nil or icon == nil then
        return
    end
    local visible = actionId ~= nil
    button:setVisible(visible)
    if not visible then
        return
    end
    button.adsOrderId = actionId
    local selected = self.orderSelection[actionId] == true
    local exclusiveId = EXCLUSIVE_ACTIONS[actionId]
    local disabled = not selected and exclusiveId ~= nil and self.orderSelection[exclusiveId] == true
    button:setDisabled(disabled)
    button:setSelected(selected)
    if surface ~= nil and surface.setSelected ~= nil then
        surface:setSelected(selected)
    end
    if icon.setSelected ~= nil then
        icon:setSelected(selected)
    end
    if selectedSurface ~= nil then
        selectedSurface:setVisible(selected)
    end
    icon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. iconFilename)
    if surface ~= nil and surface.setImageColor ~= nil then
        if selected then
            surface:setImageColor(nil, 0.455, 0.565, 0.115, 1)
        else
            surface:setImageColor(nil, 0.075, 0.075, 0.07, 1)
        end
    end
end

local ACTION_PRESENTATIONS = {
    repair = {
        titleKey = "ads_ws_detail_repair",
        title = "Repair",
        descriptionKey = "ads_ws_detail_repair_description",
        description = "Restore serviceable condition",
        icon = "workshop_repair.dds"
    },
    replaceComponent = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_description",
        description = "Install a new component - 100% condition",
        icon = "workshop_part_replacement.dds"
    },
    topUp = {
        titleKey = "ads_ws_detail_top_up",
        title = "Top up",
        descriptionKey = "ads_ws_detail_top_up_description",
        description = "Restore the fluid level without changing its quality",
        icon = "workshop_fluid_top_up.dds"
    },
    replaceFluid = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_fluid_description",
        description = "Replace the fluid and restore level and quality",
        icon = "workshop_fluid_replacement.dds"
    },
    replaceConsumable = {
        titleKey = "ads_ws_detail_replace",
        title = "Replace",
        descriptionKey = "ads_ws_detail_replace_consumable_description",
        description = "Install a new consumable - 100% condition",
        icon = "workshop_part_replacement.dds"
    },
    lubricate = {
        titleKey = "ads_ws_detail_lubricate",
        title = "Lubricate",
        descriptionKey = "ads_ws_detail_lubricate_description",
        description = "Restore the lubrication level and reduce component wear",
        icon = "workshop_lubrication.dds"
    }
}

local function getActionPresentation(row, prefix)
    local kind = row ~= nil and row[prefix .. "ActionKind"] or nil
    return kind ~= nil and ACTION_PRESENTATIONS[kind] or nil
end

local function getActionIconFilename(row, prefix)
    local presentation = getActionPresentation(row, prefix)
    return presentation ~= nil and presentation.icon or "workshop_part_replacement.dds"
end

local function setActionCardVisible(cell, prefix, visible)
    for _, suffix in ipairs({
        "ActionSurface",
        "ActionIcon",
        "ActionTitle",
        "ActionDescription",
        "ActionDivider",
        "ActionPrice",
        "ActionDuration",
        "Action"
    }) do
        setCellAttributeVisible(cell, prefix .. suffix, visible)
    end
end

local function populateServiceDetails(self, cell, row)
    if cell:getAttribute("currentConditionTitle") == nil then
        return
    end

    setCellAttributeText(cell, "currentConditionTitle", getLocalizedText(
        "ads_ws_detail_current_condition",
        "Current condition"
    ))
    setCellAttributeText(cell, "availableActionsTitle", getLocalizedText(
        "ads_ws_detail_available_actions",
        "Available actions"
    ))

    local metricAttributes = {
        {label = "metricOneLabel", value = "metricOneValue"},
        {label = "metricTwoLabel", value = "metricTwoValue"},
        {label = "metricThreeLabel", value = "metricThreeValue"}
    }
    for index, attributes in ipairs(metricAttributes) do
        local metric = row.detailMetrics ~= nil and row.detailMetrics[index] or nil
        setCellAttributeText(cell, attributes.label, metric ~= nil and metric.label or "")
        setCellAttributeText(cell, attributes.value, metric ~= nil and metric.value or "")
        setCellAttributeVisible(cell, attributes.label, metric ~= nil)
        setCellAttributeVisible(cell, attributes.value, metric ~= nil)
    end
    local metricCount = math.min(row.detailMetrics ~= nil and #row.detailMetrics or 0, #metricAttributes)
    setCellAttributePositionPx(cell, "conditionDescription", 18, 37 + (3 - metricCount) * 22)
    setCellAttributeText(cell, "conditionDescription", row.detailDescription or "")
    setCellAttributeText(cell, "detailFooterLabel", row.detailFooterLabel or "")
    setCellAttributeText(cell, "detailFooterValue", row.detailFooterValue or "")

    local primaryItem = row.primaryId ~= nil and ORDER_ITEM_BY_ID[row.primaryId] or nil
    local secondaryItem = row.secondaryId ~= nil and ORDER_ITEM_BY_ID[row.secondaryId] or nil
    local actionCards = {
        {prefix = "primary", item = primaryItem, actionId = row.primaryId},
        {prefix = "secondary", item = secondaryItem, actionId = row.secondaryId}
    }

    for _, action in ipairs(actionCards) do
        local presentation = getActionPresentation(row, action.prefix)
        local visible = action.item ~= nil and presentation ~= nil
        setActionCardVisible(cell, action.prefix, visible)
        if visible then
            setCellAttributeText(cell, action.prefix .. "ActionTitle", getLocalizedText(
                presentation.titleKey,
                presentation.title
            ))
            setCellAttributeText(cell, action.prefix .. "ActionDescription", getLocalizedText(
                presentation.descriptionKey,
                presentation.description
            ))
            setCellAttributeText(cell, action.prefix .. "ActionPrice", g_i18n:formatMoney(
                getOrderItemPrice(self, action.item),
                0,
                true,
                false
            ))
            setCellAttributeText(cell, action.prefix .. "ActionDuration", formatOrderItemHours(action.item))
            setCellAttributeText(cell, action.prefix .. "Action", self.orderSelection[action.actionId]
                and getLocalizedText("ads_ws_detail_added", "Added")
                or getLocalizedText("ads_ws_detail_add", "Add"))
        end
    end
end

function ADS_WorkshopDialog:populateCellForItemInSection(list, section, index, cell)
    if list == self.orderList then
        local item = self.orderListItems ~= nil and self.orderListItems[index] or nil
        if item == nil then
            return
        end

        local icon = cell:getAttribute("orderIcon")
        local name = cell:getAttribute("orderName")
        local price = cell:getAttribute("orderPrice")
        local qualityOption = cell:getAttribute("orderQuality")
        local removeButton = cell:getAttribute("removeOrder")
        local removeIcon = cell:getAttribute("removeOrderIcon")

        if icon ~= nil then
            icon:setImageFilename(SERVICE_ICON_DIRECTORY .. item.icon)
        end
        if name ~= nil then
            name:setText(item.name)
        end
        if price ~= nil then
            price:setText(g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false))
        end
        if removeButton ~= nil then
            removeButton.adsOrderId = item.id
            removeButton.name = item.id
        end
        if removeIcon ~= nil then
            removeIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. "workshop_cart.dds")
        end

        local hasQuality = item.qualityType ~= nil
        if qualityOption ~= nil then
            qualityOption:setVisible(hasQuality)
            qualityOption.adsOrderId = hasQuality and item.id or nil
            qualityOption.adsQualityType = hasQuality and item.qualityType or nil
            if hasQuality then
                local quality = getOrderItemQuality(self, item)
                self.orderQualityById[item.id] = quality
                qualityOption:setTexts(getLocalizedQualityTexts(item.qualityType))
                qualityOption:setState(getQualityOptionIndex(item.qualityType, quality))
            end
        end
        return
    end

    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if row == nil then
        return
    end

    local icon = cell:getAttribute("partIcon")
    local name = cell:getAttribute("partName")
    local status = cell:getAttribute("partStatus")
    local expandButton = cell:getAttribute("expandButton")
    local expandIcon = cell:getAttribute("expandIcon")
    if icon ~= nil then icon:setImageFilename(SERVICE_ICON_DIRECTORY .. row.icon) end
    if name ~= nil then name:setText(row.name) end
    if status ~= nil then
        status:setText(row.status)
        local statusColor = sectionData.statusColor
        if statusColor ~= nil then
            status:setTextColor(statusColor[1], statusColor[2], statusColor[3], statusColor[4])
        end
    end
    if expandButton ~= nil then
        expandButton.adsServiceRow = row
        expandButton.adsServiceList = list
    end
    if expandIcon ~= nil then
        local expanded = self.expandedServiceRows[row] == true
        expandIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY
            .. (expanded and "workshop_collapse.dds" or "workshop_expand.dds"))
    end

    configureDynamicAction(
        self,
        cell:getAttribute("primaryAction"),
        cell:getAttribute("primaryActionIcon"),
        cell:getAttribute("primaryActionButtonSurface"),
        cell:getAttribute("primaryActionSelectedSurface"),
        row.primaryId,
        getActionIconFilename(row, "primary")
    )
    configureDynamicAction(
        self,
        cell:getAttribute("secondaryAction"),
        cell:getAttribute("secondaryActionIcon"),
        cell:getAttribute("secondaryActionButtonSurface"),
        cell:getAttribute("secondaryActionSelectedSurface"),
        row.secondaryId,
        getActionIconFilename(row, "secondary")
    )

    if self.expandedServiceRows[row] == true then
        populateServiceDetails(self, cell, row)
    end
end

function ADS_WorkshopDialog:updateHeaderTime()
    if g_currentMission == nil or g_currentMission.environment == nil then
        return
    end
    local currentHour = (tonumber(g_currentMission.environment.dayTime) or 0) / 3600000 % 24
    local openHour = tonumber(ADS_Config.MAINTENANCE.WORKSHOP.OPEN_HOUR) or 8
    local closeHour = tonumber(ADS_Config.MAINTENANCE.WORKSHOP.CLOSE_HOUR) or 18
    local isOpen = ADS_Main == nil or ADS_Main.isWorkshopTypeOpen == nil
        or ADS_Main:isWorkshopTypeOpen(self.workshopType)
    self.headerClockText:setText(formatClock(currentHour))
    self.headerStatusText:setText(isOpen
        and ("OPEN UNTIL " .. formatClock(closeHour))
        or ("CLOSED UNTIL " .. formatClock(openHour)))
    self.headerStatusText:setTextColor(isOpen and 0.455 or 0.8, isOpen and 0.565 or 0.18, isOpen and 0.115 or 0.12, 1)
    if self.headerStatusDot ~= nil and self.headerStatusDot.setImageColor ~= nil then
        self.headerStatusDot:setImageColor(nil, isOpen and 0.455 or 0.8, isOpen and 0.565 or 0.18, isOpen and 0.115 or 0.12, 1)
    end

    local totalHours = 0
    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] then
            totalHours = totalHours + item.hours
        end
    end
    self.headerFinishText:setText(totalHours > 0
        and ("WORK ENDS AT " .. formatClock(currentHour + totalHours))
        or "WORK ENDS AT --:--")
    self.orderFinishTimeText:setText(totalHours > 0 and formatClock(currentHour + totalHours) or "--:--")
end

function ADS_WorkshopDialog:onOpen()
    ADS_WorkshopDialog:superClass().onOpen(self)

    self.isDialogOpen = true
    self.activePage = "overview"
    self.orderSelection = {}
    self.orderQualityById = {}
    self.orderListItems = {}
    self.defaultConsumableQuality = "ORIGINAL"
    self.defaultComponentQuality = AdvancedDamageSystem.PART_TYPES.OEM
    self.expandedServiceRows = {}
    self.inspectionComplete = false
    self.inspectionInProgress = false
    self.inspectionElapsed = 0
    self.headerTimeElapsed = 0
    self:buildServiceData()
    self:setupServiceLists()
    self:setupQualityControls()
    self:setActivePage(self.activePage)
    self:updateInspectionState()
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:loadWorkshopIcons()
    if self.vehicleImageBg ~= nil and self.vehicleImageBg.setImageFilename ~= nil then
        self.vehicleImageBg:setImageFilename(modDirectory .. "images/gui/workshopVehicleBackground.dds")
    end

    local icons = {
        {self.overviewTitleIcon, "badge_recommendations.dds"},
        {self.maintenanceTitleIcon, "badge_maintenance.dds"},
        {self.repairTitleIcon, "badge_repair.dds"},
        {self.orderTitleIcon, "badge_work_order.dds"},
        {self.orderTotalIcon, "workshop_total_cost.dds"},
        {self.orderTimeIcon, "workshop_work_time.dds"},
        {self.orderFinishTimeIcon, "workshop_finish_time.dds"},
        {self.overviewInspectionIcon, "workshop_diagnostics.dds"},
        {self.footerInspectionIcon, "workshop_diagnostics.dds"},
        {self.clearOrderIcon, "workshop_cart.dds"},
        {self.overviewNavIcon, "workshop_overview.dds"},
        {self.maintenanceNavIcon, "workshop_maintenance.dds"},
        {self.repairNavIcon, "workshop_repair.dds"},
        {self.startWorkIcon, "workshop_start_work.dds"},
        {self.headerClockIcon, "workshop_work_time.dds"},
        {self.headerFinishIcon, "workshop_finish_time.dds"}
    }

    local servicePackages = getServicePackageDefinitions()
    for index = 1, MAX_SERVICE_PACKAGES do
        local definition = servicePackages[index]
        if definition ~= nil and definition.icon ~= nil then
            table.insert(icons, {self["servicePackageIcon" .. index], definition.icon})
        end
    end

    for _, entry in ipairs(icons) do
        if entry[1] ~= nil and entry[1].setImageFilename ~= nil then
            entry[1]:setImageFilename(WORKSHOP_ICON_DIRECTORY .. entry[2])
        end
    end

end

function ADS_WorkshopDialog:loadPrototypeIcons()
end

function ADS_WorkshopDialog:onClose()
    self.isDialogOpen = false
    self.lastObservedStatus = nil
    self.vehicle = nil
    self.inspectionInProgress = false
    self.inspectionElapsed = 0

    if g_messageCenter ~= nil then
        g_messageCenter:unsubscribeAll(self)
    end

    ADS_WorkshopDialog:superClass().onClose(self)
end

function ADS_WorkshopDialog:setActivePage(pageName)
    self.activePage = pageName

    self.overviewPage:setVisible(pageName == "overview")
    self.maintenancePage:setVisible(pageName == "maintenance")
    self.repairPage:setVisible(pageName == "repair")

    self.overviewNavSelection:setVisible(pageName == "overview")
    self.maintenanceNavSelection:setVisible(pageName == "maintenance")
    self.repairNavSelection:setVisible(pageName == "repair")

    local activeTextColor = {0.02, 0.02, 0.02, 1}
    local inactiveTextColor = {0.86, 0.86, 0.86, 1}
    local activeIconColor = {0.02, 0.02, 0.02, 1}
    local inactiveIconColor = {0.86, 0.86, 0.86, 1}
    local navigationButtons = {
        {self.overviewNavButton, self.overviewNavText, self.overviewNavIcon, "overview"},
        {self.maintenanceNavButton, self.maintenanceNavText, self.maintenanceNavIcon, "maintenance"},
        {self.repairNavButton, self.repairNavText, self.repairNavIcon, "repair"}
    }

    for _, entry in ipairs(navigationButtons) do
        local isActive = entry[4] == pageName
        local color = isActive and activeTextColor or inactiveTextColor
        local iconColor = isActive and activeIconColor or inactiveIconColor
        if entry[2] ~= nil and entry[2].setTextColor ~= nil then
            entry[2]:setTextColor(color[1], color[2], color[3], color[4])
        end
        if entry[3] ~= nil and entry[3].setImageColor ~= nil then
            entry[3]:setImageColor(nil, iconColor[1], iconColor[2], iconColor[3], iconColor[4])
        end
        if entry[1].setSelected ~= nil then
            entry[1]:setSelected(isActive)
        end
    end
end

function ADS_WorkshopDialog:updateInspectionState()
    local inspected = self.inspectionComplete == true
    local inProgress = self.inspectionInProgress == true
    if self.overviewList ~= nil then
        self.overviewList:setVisible(inspected and not inProgress)
        self.overviewList:reloadData()
    end
    if self.overviewEmptyText ~= nil then
        self.overviewEmptyText:setVisible(not inspected and not inProgress)
    end
    if self.overviewInspectionButton ~= nil then
        self.overviewInspectionButton:setVisible(not inspected and not inProgress)
        self.overviewInspectionButton:setDisabled(inProgress)
    end
    if self.inspectionButton ~= nil then
        self.inspectionButton:setDisabled(inProgress)
    end
    if self.inspectionProgressContainer ~= nil then
        self.inspectionProgressContainer:setVisible(inProgress)
    end
end

function ADS_WorkshopDialog:onClickInspection()
    if self.inspectionInProgress then
        return
    end

    self.inspectionComplete = false
    self.inspectionInProgress = true
    self.inspectionElapsed = 0
    self:setActivePage("overview")
    if self.inspectionProgressText ~= nil then
        self.inspectionProgressText:setText("0%")
    end
    self:updateInspectionState()
end

function ADS_WorkshopDialog:update(dt)
    ADS_WorkshopDialog:superClass().update(self, dt)

    self.headerTimeElapsed = (self.headerTimeElapsed or 0) + dt
    if self.headerTimeElapsed >= 250 then
        self.headerTimeElapsed = 0
        self:updateHeaderTime()
    end

    if not self.inspectionInProgress then
        return
    end

    self.inspectionElapsed = math.min(self.inspectionElapsed + dt, INSPECTION_DURATION_MS)
    local progress = self.inspectionElapsed / INSPECTION_DURATION_MS
    if self.inspectionProgressText ~= nil then
        self.inspectionProgressText:setText(string.format("%d%%", math.floor(progress * 100 + 0.5)))
    end

    if self.inspectionElapsed >= INSPECTION_DURATION_MS then
        self.inspectionInProgress = false
        self.inspectionComplete = true
        self:updateInspectionState()
    end
end

function ADS_WorkshopDialog:onClickNavigation(button)
    if not self.inspectionInProgress and button ~= nil and button.name ~= nil then
        self:setActivePage(button.name)
    end
end

function ADS_WorkshopDialog:getActionButtons()
    return {}
end

function ADS_WorkshopDialog:updateServicePackageControls()
    local definitions = getServicePackageDefinitions()
    for index = 1, MAX_SERVICE_PACKAGES do
        local definition = definitions[index]
        local button = self["servicePackageButton" .. index]
        local intervalText = self["servicePackageInterval" .. index]
        local titleText = self["servicePackageTitle" .. index]
        local descriptionText = self["servicePackageDescription" .. index]
        local priceText = self["servicePackagePrice" .. index]
        local durationText = self["servicePackageDuration" .. index]
        local actionText = self["servicePackageAction" .. index]

        if button ~= nil then
            button:setVisible(definition ~= nil)
            if definition ~= nil then
                button.adsServicePackageId = definition.id
                local availableActionCount = 0
                local totalPrice = 0
                local totalHours = 0
                for _, actionId in ipairs(definition.actionIds or {}) do
                    local item = ORDER_ITEM_BY_ID[actionId]
                    if item ~= nil then
                        availableActionCount = availableActionCount + 1
                        totalPrice = totalPrice + getOrderItemPrice(
                            self,
                            item,
                            getDefaultQualityForType(self, item.qualityType)
                        )
                        totalHours = totalHours + (tonumber(item.hours) or 0)
                    end
                end
                button:setSelected(false)
                button:setDisabled(availableActionCount == 0)

                if intervalText ~= nil then
                    intervalText:setText(formatServicePackageInterval(definition.intervalMultiplier))
                end
                if titleText ~= nil then
                    titleText:setText(getLocalizedText(definition.titleKey, definition.title))
                end
                if descriptionText ~= nil then
                    descriptionText:setText(getLocalizedText(
                        definition.descriptionKey,
                        definition.description
                    ))
                end
                if priceText ~= nil then
                    priceText:setText(g_i18n:formatMoney(totalPrice, 0, true, false))
                end
                if durationText ~= nil then
                    durationText:setText(formatOrderItemHours({hours = totalHours}))
                end
                if actionText ~= nil then
                    actionText:setText(getLocalizedText("ads_ws_package_add_set", "Add set"))
                end
            end
        end
    end
end

function ADS_WorkshopDialog:setupQualityControls()
    if self.globalConsumableQuality ~= nil then
        self.globalConsumableQuality:setTexts(getLocalizedQualityTexts(QUALITY_TYPE_CONSUMABLE))
        self.globalConsumableQuality:setState(getQualityOptionIndex(
            QUALITY_TYPE_CONSUMABLE,
            self.defaultConsumableQuality
        ))
    end
    if self.globalComponentQuality ~= nil then
        self.globalComponentQuality:setTexts(getLocalizedQualityTexts(QUALITY_TYPE_COMPONENT))
        self.globalComponentQuality:setState(getQualityOptionIndex(
            QUALITY_TYPE_COMPONENT,
            self.defaultComponentQuality
        ))
    end
end

function ADS_WorkshopDialog:syncOrderControls()
    self.orderListItems = {}

    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true then
            table.insert(self.orderListItems, item)
        end
    end

    if self.orderList ~= nil then
        self.orderList:reloadData(true)
    end

    for _, button in ipairs(self:getActionButtons()) do
        if button ~= nil and button.name ~= nil then
            local selected = self.orderSelection[button.name] == true
            local exclusiveId = EXCLUSIVE_ACTIONS[button.name]
            local disabled = not selected
                and exclusiveId ~= nil
                and self.orderSelection[exclusiveId] == true
            button:setSelected(selected)
            button:setDisabled(disabled)
        end
    end

    if self.orderEmptyText ~= nil then
        self.orderEmptyText:setVisible(#self.orderListItems == 0)
    end
    self:updateServicePackageControls()
end

function ADS_WorkshopDialog:refreshOrderSummary()
    local totalPrice = 0
    local totalHours = 0

    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] then
            totalPrice = totalPrice + getOrderItemPrice(self, item)
            totalHours = totalHours + item.hours
        end
    end

    self.orderTotalText:setText(g_i18n:formatMoney(totalPrice, 0, true, false))
    self.orderTimeText:setText(string.format("%.1f H", totalHours))
end

function ADS_WorkshopDialog:onClickOrderAction(button)
    local id = getOrderId(button)
    if id == nil or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end

    local selected = not self.orderSelection[id]
    local exclusiveId = EXCLUSIVE_ACTIONS[id]
    if selected and exclusiveId ~= nil then
        self.orderSelection[exclusiveId] = false
        self.orderQualityById[exclusiveId] = nil
    end
    self.orderSelection[id] = selected
    local item = ORDER_ITEM_BY_ID[id]
    if selected and item ~= nil and item.qualityType ~= nil then
        self.orderQualityById[id] = getDefaultQualityForType(self, item.qualityType)
    elseif not selected then
        self.orderQualityById[id] = nil
    end
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickServicePackage(button)
    local packageId = button ~= nil and (button.adsServicePackageId or button.name) or nil
    local definition = getServicePackageDefinition(packageId)
    if definition == nil or (button.getIsDisabled ~= nil and button:getIsDisabled()) then
        return
    end

    local addedAny = false
    for _, actionId in ipairs(definition.actionIds or {}) do
        if ORDER_ITEM_BY_ID[actionId] ~= nil then
            local exclusiveId = EXCLUSIVE_ACTIONS[actionId]
            if exclusiveId ~= nil then
                self.orderSelection[exclusiveId] = false
                self.orderQualityById[exclusiveId] = nil
            end
            self.orderSelection[actionId] = true
            local item = ORDER_ITEM_BY_ID[actionId]
            if item.qualityType ~= nil then
                self.orderQualityById[actionId] = getDefaultQualityForType(self, item.qualityType)
            end
            addedAny = true
        end
    end
    if not addedAny then
        return
    end

    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickRemoveOrder(button)
    local id = getOrderId(button)
    if id == nil then
        return
    end

    self.orderSelection[id] = false
    self.orderQualityById[id] = nil
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickClearOrder()
    self.orderSelection = {}
    self.orderQualityById = {}

    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickGlobalConsumableQuality(state)
    local option = self.globalConsumableQuality
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local definition = getQualityOptions(QUALITY_TYPE_CONSUMABLE)[index]
    if definition ~= nil then
        self.defaultConsumableQuality = definition.value
        self:updateServicePackageControls()
    end
end

function ADS_WorkshopDialog:onClickGlobalComponentQuality(state)
    local option = self.globalComponentQuality
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local definition = getQualityOptions(QUALITY_TYPE_COMPONENT)[index]
    if definition ~= nil then
        self.defaultComponentQuality = definition.value
        self:updateServicePackageControls()
    end
end

function ADS_WorkshopDialog:onClickApplyQuality()
    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true and item.qualityType ~= nil then
            self.orderQualityById[item.id] = getDefaultQualityForType(self, item.qualityType)
        end
    end
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
end

function ADS_WorkshopDialog:onClickOrderQuality(state, option)
    local actionId = option ~= nil and option.adsOrderId or nil
    local qualityType = option ~= nil and option.adsQualityType or nil
    local index = tonumber(state) or (option ~= nil and tonumber(option:getState())) or 1
    local definition = getQualityOptions(qualityType)[index]
    if actionId == nil or definition == nil then
        return
    end
    self.orderQualityById[actionId] = definition.value
    local item = ORDER_ITEM_BY_ID[actionId]
    local cell = option ~= nil and option.parent or nil
    local price = cell ~= nil and cell.getAttribute ~= nil and cell:getAttribute("orderPrice") or nil
    if price ~= nil and item ~= nil then
        price:setText(g_i18n:formatMoney(getOrderItemPrice(self, item), 0, true, false))
    end
    self:refreshOrderSummary()
    self:setupServiceLists()
end

function ADS_WorkshopDialog:onClickStartWork()
end

function ADS_WorkshopDialog:onClickPrototypeAction()
end

function ADS_WorkshopDialog:onClickShowLog()
    if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil then
        ADS_MaintenanceLogDialog.show(self.vehicle)
    end
end

function ADS_WorkshopDialog:onClickBack()
    self:close()
end

ADS_WorkshopDialog = {}
ADS_WorkshopDialog.INSTANCE = nil

local ADS_WorkshopDialog_mt = Class(ADS_WorkshopDialog, MessageDialog)
local modDirectory = g_currentModDirectory

local ORDER_ITEMS = {
    {id = "turbocharger_repair", name = "TURBOCHARGER REPAIR", price = 5800, hours = 2.4, icon = "components/turbocharger.dds"},
    {id = "turbocharger_replace", name = "TURBOCHARGER REPLACEMENT", price = 7600, hours = 2.8, icon = "components/turbocharger.dds"},
    {id = "motor_oil_top_up", name = "MOTOR OIL TOP UP", price = 120, hours = 0.1, icon = "consumables/motorOil.dds"},
    {id = "motor_oil_replace", name = "MOTOR OIL REPLACEMENT", price = 240, hours = 0.2, icon = "consumables/motorOil.dds"},
    {id = "air_filter_replace", name = "AIR FILTER REPLACEMENT", price = 340, hours = 0.3, icon = "consumables/airFilter.dds"},
    {id = "brake_mechanisms_repair", name = "BRAKE MECHANISMS REPAIR", price = 2100, hours = 1.5, icon = "components/brakeMechanisms.dds"},
    {id = "brake_mechanisms_replace", name = "BRAKE MECHANISMS REPLACEMENT", price = 720, hours = 0.8, icon = "components/brakeMechanisms.dds"},
    {id = "hydraulic_oil_top_up", name = "HYDRAULIC OIL TOP UP", price = 150, hours = 0.1, icon = "consumables/transmissionHydraulicOil.dds"},
    {id = "hydraulic_oil_replace", name = "HYDRAULIC OIL REPLACEMENT", price = 380, hours = 0.3, icon = "consumables/transmissionHydraulicOil.dds"},
    {id = "battery_replace", name = "BATTERY REPLACEMENT", price = 460, hours = 0.4, icon = "consumables/battery.dds"},
    {id = "coolant_top_up", name = "COOLANT TOP UP", price = 90, hours = 0.1, icon = "consumables/coolant.dds"},
    {id = "coolant_replace", name = "COOLANT REPLACEMENT", price = 260, hours = 0.2, icon = "consumables/coolant.dds"},
    {id = "fuel_filter_replace", name = "FUEL FILTER REPLACEMENT", price = 310, hours = 0.3, icon = "consumables/fuelFilter.dds"},
    {id = "oil_pump_repair", name = "OIL PUMP REPAIR", price = 1450, hours = 1.2, icon = "components/engineOilPump.dds"},
    {id = "oil_pump_replace", name = "OIL PUMP REPLACEMENT", price = 1900, hours = 1.5, icon = "components/engineOilPump.dds"},
    {id = "alternator_repair", name = "ALTERNATOR REPAIR", price = 980, hours = 0.9, icon = "components/alternator.dds"},
    {id = "alternator_replace", name = "ALTERNATOR REPLACEMENT", price = 1250, hours = 1.1, icon = "components/alternator.dds"},
    {id = "radiator_repair", name = "RADIATOR REPAIR", price = 1100, hours = 1.0, icon = "components/radiator.dds"},
    {id = "radiator_replace", name = "RADIATOR REPLACEMENT", price = 1650, hours = 1.3, icon = "components/radiator.dds"},
    {id = "starter_motor_repair", name = "STARTER MOTOR REPAIR", price = 760, hours = 0.7, icon = "components/starterMotor.dds"},
    {id = "starter_motor_replace", name = "STARTER MOTOR REPLACEMENT", price = 1080, hours = 0.9, icon = "components/starterMotor.dds"}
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

local function getLocalizedUpperText(key, fallback)
    return string.upper(getLocalizedText(key, fallback))
end

local function formatClock(hourValue)
    local totalMinutes = math.floor(((tonumber(hourValue) or 0) % 24) * 60 + 0.5)
    return string.format("%02d:%02d", math.floor(totalMinutes / 60) % 24, totalMinutes % 60)
end

local function getOrderId(element)
    return element ~= nil and (element.adsOrderId or element.name) or nil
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
        local condition = getConsumableCondition(consumableStates[definition.id])
        local isLubrication = definition.sectionId == "lubrication"
        local replaceId = "consumable_" .. definition.id .. "_replace"
        local topUpId = definition.fluid and ("consumable_" .. definition.id .. "_top_up") or nil
        local priceScale = definition.fluid and 0.0028 or 0.0045
        local replaceItem = nil
        if not isLubrication then
            replaceItem = registerOrderItem({
                id = replaceId,
                name = string.upper(displayName) .. " REPLACEMENT",
                price = math.floor(getVehicleBasePrice(self.vehicle) * priceScale + 0.5),
                hours = definition.fluid and 0.5 or 0.4,
                icon = "consumables/" .. definition.id .. ".dds"
            })
        end
        local topUpItem = nil
        if topUpId ~= nil and not isLubrication then
            topUpItem = registerOrderItem({
                id = topUpId,
                name = string.upper(displayName) .. " TOP UP",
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
                name = getLocalizedText("ads_ws_action_lubrication", "Lubrication"),
                price = math.floor(getVehicleBasePrice(self.vehicle) * priceScale + 0.5),
                hours = 0.2,
                icon = "consumables/" .. definition.id .. ".dds"
            })
        end
        local row = {
            name = displayName,
            status = condition ~= nil and string.format("%d%%", math.floor(condition * 100 + 0.5)) or "Available",
            system = definition.fluid and "Fluid" or "Consumable",
            icon = (replaceItem or lubricationItem).icon,
            lubrication = isLubrication,
            primaryId = isLubrication and nil or (topUpItem ~= nil and topUpItem.id or nil),
            secondaryId = isLubrication and lubricationItem.id or (replaceItem ~= nil and replaceItem.id or nil)
        }
        self.maintenanceData[#self.maintenanceData + 1] = row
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
            name = getLocalizedUpperText(definition.name, definition.id) .. " REPAIR",
            price = math.max(math.floor(replacementPrice * 0.55 + 0.5), 25),
            hours = math.max((tonumber(definition.laborHours) or 0.5) * 0.75, 0.1),
            icon = "components/" .. definition.id .. ".dds"
        })
        registerOrderItem({
            id = replaceId,
            name = getLocalizedUpperText(definition.name, definition.id) .. " REPLACEMENT",
            price = replacementPrice,
            hours = math.max(tonumber(definition.laborHours) or 0.5, 0.1),
            icon = "components/" .. definition.id .. ".dds"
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
            secondaryId = replaceId
        }
        self.repairData[#self.repairData + 1] = row

        local section = self.repairSections[#self.repairSections]
        if section == nil or section.id ~= definition.systemId then
            section = {id = definition.systemId, title = systemTitle, items = {}}
            self.repairSections[#self.repairSections + 1] = section
        end
        section.items[#section.items + 1] = row
    end

    self.overviewSections = {
        {
            id = "critical",
            title = getLocalizedText("ads_ws_overview_critical", "Critical recommendations"),
            titleColor = {0.9, 0.16, 0.12, 1},
            statusColor = {0.9, 0.16, 0.12, 1},
            items = {
                {
                    name = getLocalizedText("ads_component_turbocharger", "Turbocharger"),
                    status = getLocalizedText("ads_ws_overview_status_fault_confirmed", "Fault confirmed"),
                    system = getLocalizedText("ads_spec_system_engine", "Engine"),
                    icon = "components/turbocharger.dds",
                    primaryId = "turbocharger_repair",
                    secondaryId = "turbocharger_replace"
                },
                {
                    name = getLocalizedText("ads_component_brake_mechanisms", "Brake mechanisms"),
                    status = getLocalizedText("ads_ws_overview_status_critical_wear", "Critical wear"),
                    system = getLocalizedText("ads_spec_system_chassis", "Chassis"),
                    icon = "components/brakeMechanisms.dds",
                    primaryId = "brake_mechanisms_repair",
                    secondaryId = "brake_mechanisms_replace"
                }
            }
        },
        {
            id = "recommended",
            title = getLocalizedText("ads_ws_overview_recommended", "Recommended work"),
            titleColor = {0.95, 0.78, 0.02, 1},
            statusColor = {0.95, 0.78, 0.02, 1},
            items = {
                {
                    name = getLocalizedText("ads_ws_consumable_motor_oil", "Engine oil"),
                    status = getLocalizedText("ads_ws_overview_status_low_level", "Low level"),
                    system = getLocalizedText("ads_spec_system_engine", "Engine"),
                    icon = "consumables/motorOil.dds",
                    primaryId = "motor_oil_top_up",
                    secondaryId = "motor_oil_replace"
                },
                {
                    name = getLocalizedText("ads_ws_consumable_air_filter", "Air filter"),
                    status = getLocalizedText("ads_ws_overview_status_replacement_due", "Replacement due"),
                    system = getLocalizedText("ads_spec_system_engine", "Engine"),
                    icon = "consumables/airFilter.dds",
                    secondaryId = "air_filter_replace"
                }
            }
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
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    return sectionData ~= nil and #sectionData.items or 0
end

function ADS_WorkshopDialog:getCellTypeForItemInSection(list, section, index)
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
    list:reloadData()
end

function ADS_WorkshopDialog:onClickExpandServiceRow(button)
    local row = button ~= nil and button.adsServiceRow or nil
    local list = button ~= nil and button.adsServiceList or nil
    if row == nil or list == nil then
        return
    end

    self.expandedServiceRows[row] = not (self.expandedServiceRows[row] == true)
    list:reloadData()
end

local function configureDynamicAction(self, button, icon, actionId, iconFilename)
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
    button:setSelected(selected)
    button:setDisabled(not selected and exclusiveId ~= nil and self.orderSelection[exclusiveId] == true)
    icon:setImageFilename(WORKSHOP_ICON_DIRECTORY .. iconFilename)
end

function ADS_WorkshopDialog:populateCellForItemInSection(list, section, index, cell)
    local sections = getServiceListSections(self, list)
    local sectionData = sections ~= nil and sections[section] or nil
    local row = sectionData ~= nil and sectionData.items[index] or nil
    if row == nil then
        return
    end

    local icon = cell:getAttribute("partIcon")
    local name = cell:getAttribute("partName")
    local status = cell:getAttribute("partStatus")
    local system = cell:getAttribute("partSystem")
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
    if system ~= nil then system:setText(row.system) end
    if expandButton ~= nil then
        expandButton.adsServiceRow = row
        expandButton.adsServiceList = list
    end
    if expandIcon ~= nil then
        local expanded = self.expandedServiceRows[row] == true
        expandIcon:setImageFilename(WORKSHOP_ICON_DIRECTORY
            .. (expanded and "workshop_collapse.dds" or "workshop_expand.dds"))
    end

    local lubricationIcon = row.lubrication and "workshop_lubrication.dds" or nil
    configureDynamicAction(
        self,
        cell:getAttribute("primaryAction"),
        cell:getAttribute("primaryActionIcon"),
        row.primaryId,
        lubricationIcon or (list == self.maintenanceList and "workshop_fluid_top_up.dds" or "workshop_repair.dds")
    )
    configureDynamicAction(
        self,
        cell:getAttribute("secondaryAction"),
        cell:getAttribute("secondaryActionIcon"),
        row.secondaryId,
        lubricationIcon or (list == self.maintenanceList and (row.primaryId ~= nil
            and "workshop_fluid_replacement.dds" or "workshop_part_replacement.dds")
            or "workshop_part_replacement.dds")
    )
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
    self.expandedServiceRows = {}
    self.inspectionComplete = false
    self.inspectionInProgress = false
    self.inspectionElapsed = 0
    self.headerTimeElapsed = 0
    self:buildServiceData()
    self:setupServiceLists()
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

    for index = 1, 8 do
        table.insert(icons, {self["removeOrderIcon" .. index], "workshop_cart.dds"})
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

function ADS_WorkshopDialog:getOrderRows()
    return {
        self.orderRow1, self.orderRow2, self.orderRow3, self.orderRow4,
        self.orderRow5, self.orderRow6, self.orderRow7, self.orderRow8
    }
end

function ADS_WorkshopDialog:getActionButtons()
    return {}
end

function ADS_WorkshopDialog:syncOrderControls()
    local rows = self:getOrderRows()
    local selectedItems = {}
    local hasSelectedItems = false

    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] == true then
            table.insert(selectedItems, item)
            hasSelectedItems = true
        end
    end

    for index, row in ipairs(rows) do
        local item = selectedItems[index]
        row:setVisible(item ~= nil)
        if item ~= nil then
            row.name = item.id
            local nameElement = self["orderName" .. index]
            local priceElement = self["orderPrice" .. index]
            local iconElement = self["orderIcon" .. index]
            local removeButton = self["removeOrderButton" .. index]
            if nameElement ~= nil then nameElement:setText(item.name) end
            if priceElement ~= nil then priceElement:setText(g_i18n:formatMoney(item.price, 0, true, false)) end
            if iconElement ~= nil then iconElement:setImageFilename(SERVICE_ICON_DIRECTORY .. item.icon) end
            if removeButton ~= nil then removeButton.name = item.id end
        end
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
        self.orderEmptyText:setVisible(not hasSelectedItems)
    end
end

function ADS_WorkshopDialog:refreshOrderSummary()
    local totalPrice = 0
    local totalHours = 0

    for _, item in ipairs(ORDER_ITEMS) do
        if self.orderSelection[item.id] then
            totalPrice = totalPrice + item.price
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
    end
    self.orderSelection[id] = selected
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
    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
end

function ADS_WorkshopDialog:onClickClearOrder()
    self.orderSelection = {}

    self:syncOrderControls()
    self:refreshOrderSummary()
    self:setupServiceLists()
    self:updateHeaderTime()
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

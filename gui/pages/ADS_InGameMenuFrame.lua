-- The service footer explains the hovered or selected order's material shortage.
ADS_InGameMenuFrame = ADS_InGameMenuFrame or {}

local M = ADS_InGameMenuFrame

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.MOD_DIR = g_currentModDirectory
M.PAGE_NAME = "pageADSFleet"
M.REFRESH_INTERVAL_MS = 1000
M.SCREEN_EDGE_SLIDER_MARGIN_X = 0

M.SUB_CATEGORY = {
    ACTIVE = 1,
    SERVICE = 2,
    OTHER = 3,
    INVENTORY = 4,
    SETTINGS = 5,
}

M.SORT_COLUMN = {
    VEHICLE = "vehicle",
    VEHICLE_TYPE = "vehicleType",
    AGE = "age",
    WORKING_HOURS = "workingHours",
    SERVICE_INTERVAL = "serviceInterval",
    CONDITION = "condition",
    LAST_INSPECTION = "lastInspection",
    LAST_MAINTENANCE = "lastMaintenance",
    COST = "cost",
    LEASING_PRICE = "leasingPrice",
    PRICE = "price"
}

-- Condition chip inside a row: centered on the condition column (829px..959px),
-- 14px tall like the workshop chip and vertically centered in the 37px row.
local CONDITION_CHIP_CENTER_X = 894
local CONDITION_CHIP_Y = 11
local CONDITION_CHIP_HEIGHT = 14

local ROW_LOG_ICON = "images/icons/workshop/workshop_service_log_entry.dds"
local ROW_EXCLUDE_ICON = "images/icons/workshop/fleet_exclude.dds"
local ROW_INCLUDE_ICON = "images/icons/workshop/fleet_include.dds"

local M_mt = Class(M, TabbedMenuFrameElement)

-- ==========================================================
--                         HELPERS
-- ==========================================================

-- ----------------------------------------------------------
--                         GENERAL
-- ----------------------------------------------------------

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        local args = { ... }
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_INGAME_MENU] " .. table.concat(args, " "))
    end
end

local function getVehicleTotalCost(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local log = spec ~= nil and spec.maintenanceLog or nil
    local totalCost = 0

    if log == nil then
        return totalCost
    end

    for _, entry in ipairs(log) do
        totalCost = totalCost + (entry.price or 0)
    end

    return totalCost
end

local function getDateSortValue(date)
    if type(date) ~= "table" or date.year == nil or date.month == nil then
        return -1
    end

    return (date.year * 12) + date.month
end

local function safeLower(value)
    return string.lower(tostring(value or ""))
end

local function getLocalizedStoreCategoryTitle(vehicle)
    if vehicle == nil or g_storeManager == nil or g_storeManager.getItemByXMLFilename == nil then
        return ""
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil or storeItem.categoryName == nil then
        return ""
    end

    if g_storeManager.getCategoryByName ~= nil then
        local category = g_storeManager:getCategoryByName(storeItem.categoryName)
        if category ~= nil and category.title ~= nil then
            return tostring(category.title)
        end
    end

    return tostring(storeItem.categoryName or "")
end

local VEHICLE_TYPE_ICON_MAP = {
    TRACTORSS = "tractor_small.dds",
    TRACTORSM = "tractor_medium.dds",
    TRACTORSL = "tractor_large.dds",
    HARVESTERS = "harvester.dds",
    FORAGEHARVESTERS = "forage_harvester.dds",
    BEETVEHICLES = "root_harvester.dds",
    BEETHARVESTING = "root_harvester.dds",
    POTATOVEHICLES = "root_harvester.dds",
    POTATOHARVESTING = "root_harvester.dds",
    COTTONVEHICLES = "cotton_harvester.dds",
    COTTONHARVESTING = "cotton_harvester.dds",
    SUGARCANEVEHICLES = "root_harvester.dds",
    SUGARCANEHARVESTING = "root_harvester.dds",
    GRAPESVEHICLES = "grape_harvester.dds",
    GRAPEHARVESTING = "grape_harvester.dds",
    OLIVESVEHICLES = "grape_harvester.dds",
    OLIVEHARVESTING = "grape_harvester.dds",
    SPRAYERVEHICLES = "sprayer.dds",
    SPRAYERS = "sprayer.dds",
    MOWERVEHICLES = "mower.dds",
    MOWERS = "mower.dds",
    WHEELLOADERVEHICLES = "wheel_loader.dds",
    WHEELLOADERS = "wheel_loader.dds",
    TELELOADERVEHICLES = "telehandler.dds",
    TELELOADERS = "telehandler.dds",
    SKIDSTEERVEHICLES = "skid_steer.dds",
    SKIDSTEERS = "skid_steer.dds",
    FRONTLOADERVEHICLES = "wheel_loader.dds",
    FRONTLOADERS = "front_loader.dds",
    TRUCKS = "truck.dds",
    CARS = "car.dds",
    FORESTRYVEHICLES = "forestry.dds",
    TRAILERS = "trailer.dds",
    AUGERWAGONS = "trailer.dds",
    LOADERWAGONS = "trailer.dds",
    MANURESPREADERS = "trailer.dds",
    SLURRYTANKS = "trailer.dds",
    SLURRYVEHICLES = "sprayer.dds",
}

local DEFAULT_VEHICLE_ICON = "generic.dds"

local function resolveVehicleIconName(categoryName)
    if categoryName == nil or categoryName == "" then
        return DEFAULT_VEHICLE_ICON
    end

    local upper = string.upper(tostring(categoryName))
    if VEHICLE_TYPE_ICON_MAP[upper] ~= nil then
        return VEHICLE_TYPE_ICON_MAP[upper]
    end

    if string.find(upper, "TRACTOR") ~= nil then
        if string.find(upper, "SMALL") ~= nil or string.find(upper, "MINI") ~= nil then
            return "tractor_small.dds"
        elseif string.find(upper, "LARGE") ~= nil or string.find(upper, "HEAVY") ~= nil then
            return "tractor_large.dds"
        end
        return "tractor_medium.dds"
    elseif string.find(upper, "HARVESTER") ~= nil or string.find(upper, "COMBINE") ~= nil then
        return "harvester.dds"
    elseif string.find(upper, "TRUCK") ~= nil or string.find(upper, "LORRY") ~= nil then
        return "truck.dds"
    elseif string.find(upper, "CAR") ~= nil or string.find(upper, "PICKUP") ~= nil then
        return "car.dds"
    elseif string.find(upper, "LOADER") ~= nil then
        return "wheel_loader.dds"
    elseif string.find(upper, "TRAILER") ~= nil or string.find(upper, "WAGON") ~= nil then
        return "trailer.dds"
    end

    return DEFAULT_VEHICLE_ICON
end

-- Type tint of the row icons. Machines of one family share a light color so the
-- table reads by kind at a glance; the tints stay light because the icons sit on
-- the near black row cards. Seven families plus the neutral fallback of the
-- generic icon, plus the tillage family:
--   tractors, harvesters, field care (sprayers and mowers), loaders,
--   road transport, trailers and forestry.
local VEHICLE_ICON_TINT_DEFAULT = {0.78, 0.78, 0.78, 1}
local VEHICLE_ICON_TINTS = {
    -- tractors
    ["tractor_small.dds"] = {0.66, 0.88, 0.44, 1},
    ["tractor_medium.dds"] = {0.66, 0.88, 0.44, 1},
    ["tractor_large.dds"] = {0.66, 0.88, 0.44, 1},
    -- harvesters: combine, forage, root crop, cotton and grape harvesters
    ["harvester.dds"] = {0.99, 0.84, 0.40, 1},
    ["forage_harvester.dds"] = {0.99, 0.84, 0.40, 1},
    ["root_harvester.dds"] = {0.99, 0.84, 0.40, 1},
    ["cotton_harvester.dds"] = {0.99, 0.84, 0.40, 1},
    ["grape_harvester.dds"] = {0.99, 0.84, 0.40, 1},
    -- field care: self propelled sprayers and mowers
    ["sprayer.dds"] = {0.46, 0.86, 0.90, 1},
    ["mower.dds"] = {0.46, 0.86, 0.90, 1},
    -- material handling: wheel, tele and skid steer loaders
    ["wheel_loader.dds"] = {0.98, 0.62, 0.34, 1},
    ["front_loader.dds"] = {0.98, 0.62, 0.34, 1},
    ["telehandler.dds"] = {0.98, 0.62, 0.34, 1},
    ["skid_steer.dds"] = {0.98, 0.62, 0.34, 1},
    ["header.dds"] = {0.99, 0.84, 0.40, 1},
    ["seeder.dds"] = {0.64, 0.84, 0.46, 1},
    ["tillagePlow.dds"] = {0.86, 0.76, 0.58, 1},
    -- road transport
    ["truck.dds"] = {0.58, 0.74, 0.98, 1},
    ["car.dds"] = {0.58, 0.74, 0.98, 1},
    -- trailers
    ["trailer.dds"] = {0.80, 0.70, 0.98, 1},
    -- forestry
    ["forestry.dds"] = {0.86, 0.76, 0.58, 1}
}

local function getVehicleIconTint(iconFilename)
    local iconName = string.match(tostring(iconFilename or ""), "([^/\\]+)$")
    return (iconName ~= nil and VEHICLE_ICON_TINTS[iconName]) or VEHICLE_ICON_TINT_DEFAULT
end

local function getVehicleIconFilename(vehicle)
    if vehicle == nil then
        return ""
    end

    local categoryName = nil
    if g_storeManager ~= nil
        and g_storeManager.getItemByXMLFilename ~= nil
        and vehicle.configFileName ~= nil then
        local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        if storeItem ~= nil then
            categoryName = storeItem.categoryName
        end
    end

    if categoryName == nil and vehicle.categoryName ~= nil then
        categoryName = vehicle.categoryName
    end

    local iconName = resolveVehicleIconName(categoryName)
    if ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader ~= nil
        and ADS_ImplementState.isTractorFrontLoader(vehicle) then
        iconName = "front_loader.dds"
    elseif vehicle.spec_AdvancedDamageSystemImplement ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) ~= nil then
        local caps = vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities
        iconName = caps ~= nil and caps.header ~= nil and "header.dds"
            or caps ~= nil and caps.seeding ~= nil and "seeder.dds" or "tillagePlow.dds"
    end
    local modDir = M.MOD_DIR or g_currentModDirectory or ""
    return Utils.getFilename("images/icons/vehicles/" .. iconName, modDir)
end

local function getVehicleOperatingHoursValue(vehicle)
    if vehicle == nil then
        return 0
    end

    if vehicle.getFormattedOperatingTime ~= nil then
        return tonumber(vehicle:getFormattedOperatingTime()) or 0
    end

    local operatingTimeMs = tonumber(vehicle.getOperatingTime ~= nil and vehicle:getOperatingTime() or vehicle.operatingTime or 0) or 0
    local minutes = operatingTimeMs / (1000 * 60)
    local hours = math.floor(minutes / 60)
    local tenths = math.floor((minutes - hours * 60) / 6)

    return tonumber(string.format("%d.%02d", hours, tenths * 10)) or 0
end

local function formatVehicleOperatingHours(vehicle)
    return string.format("%s %s", getVehicleOperatingHoursValue(vehicle), g_i18n:getText("ads_ws_hours_unit"))
end

local function canDisplayOwnedVehicle(mission, vehicle, currentFarmId)
    if vehicle == nil
        or vehicle.getSellPrice == nil
        or vehicle.getPrice == nil
        or vehicle.price == nil
        or vehicle.getFullName == nil then
        return false
    end

    local hasAccess = mission ~= nil and mission.accessHandler ~= nil and mission.accessHandler:canPlayerAccess(vehicle)
    local ownerFarmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    local showInVehiclesOverview = false

    if vehicle.getShowInVehiclesOverview ~= nil then
        showInVehiclesOverview = vehicle:getShowInVehiclesOverview()
    else
        showInVehiclesOverview = vehicle.showInVehicleOverview == true
            and (vehicle.propertyState == VehiclePropertyState.OWNED or vehicle.propertyState == VehiclePropertyState.LEASED)
    end

    return hasAccess
        and ownerFarmId == currentFarmId
        and showInVehiclesOverview
end

-- ----------------------------------------------------------
--                         ROW BUILDERS
-- ----------------------------------------------------------

local function buildVehicleRow(vehicle)
    local conditionValue, isCompleteInspection = vehicle:getLastInspectedCondition()
    local totalCost = getVehicleTotalCost(vehicle)
    local currentValue = math.min(
        math.floor(vehicle:getSellPrice()),
        vehicle:getPrice()
    )
    local isLeased = (ADS_Leasing ~= nil and ADS_Leasing.isLeasedVehicle ~= nil and ADS_Leasing.isLeasedVehicle(vehicle))
        or vehicle.propertyState == 3
    local leasingPriceValue = 0
    local priceText = g_i18n:formatMoney(currentValue, 0, true)
    local priceValue = currentValue
    local lastInspectionDate = vehicle:getLastInspectionDate()
    local lastMaintenanceDate = vehicle:getLastMaintenanceDate()
    local operatingHours = getVehicleOperatingHoursValue(vehicle)
    local iconFilename = getVehicleIconFilename(vehicle)
    local hasServiceInterval = vehicle.spec_AdvancedDamageSystem ~= nil
    local elapsedHours = hasServiceInterval and (tonumber(vehicle:getServiceIntervalElapsedHours()) or 0) or 0
    local intervalHours = hasServiceInterval and (tonumber(vehicle:getServiceInterval()) or 0) or 0

    if isLeased then
        leasingPriceValue = (vehicle.price or vehicle:getPrice()) * (
            EconomyManager.DEFAULT_RUNNING_LEASING_FACTOR + EconomyManager.PER_DAY_LEASING_FACTOR
        )
        priceText = "-"
        priceValue = 0
    end

    return {
        vehicle = vehicle,
        vehicleName = vehicle:getFullName() or "",
        vehicleType = getLocalizedStoreCategoryTitle(vehicle),
        vehicleIconFilename = iconFilename,
        vehicleIconTint = getVehicleIconTint(iconFilename),
        age = string.format("%d %s", vehicle.age or 0, g_i18n:getText("ads_ws_age_unit")),
        ageValue = vehicle.age or 0,
        workingHours = formatVehicleOperatingHours(vehicle),
        workingHoursValue = operatingHours,
        serviceInterval = hasServiceInterval and ADS_Utils.formatServiceInterval(vehicle) or nil,
        serviceIntervalValue = intervalHours > 0 and elapsedHours / intervalHours or 0,
        serviceIntervalColor = hasServiceInterval and ADS_Utils.getServiceIntervalColor(elapsedHours, intervalHours) or nil,
        condition = ADS_Utils.formatCondition(conditionValue, isCompleteInspection),
        conditionValue = conditionValue or -1,
        conditionColor = conditionValue ~= nil
            and {ADS_Utils.getValueColor(conditionValue, 0.8, 0.6, 0.4, 0.2, false)}
            or {0.65, 0.65, 0.65, 1},
        conditionChipColor = conditionValue ~= nil
            and ADS_Utils.getValueBadgeColor(conditionValue, 0.8, 0.6, 0.4, 0.2)
            or {0.45, 0.45, 0.45, 1},
        lastInspection = ADS_Utils.formatTimeAgo(lastInspectionDate),
        lastInspectionValue = getDateSortValue(lastInspectionDate),
        lastMaintenance = ADS_Utils.formatTimeAgo(lastMaintenanceDate),
        lastMaintenanceValue = getDateSortValue(lastMaintenanceDate),
        cost = g_i18n:formatMoney(totalCost, 0, true),
        costValue = totalCost,
        leasingPrice = leasingPriceValue > 0 and g_i18n:formatMoney(leasingPriceValue, 0, true) or "-",
        leasingPriceValue = leasingPriceValue,
        price = priceText,
        priceValue = priceValue
    }
end

local function buildServiceRow(vehicle)
    local baseRow = buildVehicleRow(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local currentState = spec ~= nil and spec.currentState or nil
    local finishTime, daysToAdd = vehicle:getServiceFinishTime()
    local duration = vehicle:getServiceDuration()
    local pendingServicePrice = spec ~= nil and spec.pendingServicePrice or nil
    local optionOne = spec ~= nil and spec.serviceOptionOne or nil
    local optionTwo = spec ~= nil and spec.serviceOptionTwo or nil
    local optionThree = spec ~= nil and spec.serviceOptionThree or false
    local workOrder = spec ~= nil and spec.workOrder or nil

    -- Work orders don't fill serviceOption*; their price is already known.
    if (pendingServicePrice == nil or pendingServicePrice <= 0) and workOrder ~= nil then
        local paid = tonumber(workOrder.paidAmount) or 0
        pendingServicePrice = paid > 0 and paid or tonumber(workOrder.totalPrice)
    end

    if (pendingServicePrice == nil or pendingServicePrice <= 0)
        and workOrder == nil
        and currentState ~= nil
        and vehicle.getServicePrice ~= nil then
        pendingServicePrice = vehicle:getServicePrice(currentState, optionOne, optionTwo, optionThree)
    end

    baseRow.procedure = currentState ~= nil and g_i18n:getText(currentState) or ""
    baseRow.remainingTime = ADS_Utils.formatDuration(duration)
    if workOrder ~= nil and workOrder.hold ~= nil then
        baseRow.finishTime, baseRow.stockHint = ADS_Workshop.formatHoldStatus(workOrder.hold)
    else
        baseRow.finishTime = ADS_Utils.formatFinishTime(finishTime, daysToAdd)
    end
    -- Self-service work runs in real time only while the player works.
    local selfServiceSeconds = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getRemainingRealSeconds(vehicle) or nil
    if selfServiceSeconds ~= nil then
        baseRow.remainingTime = ADS_PlayerWorkshop.formatRealDuration(selfServiceSeconds)
        if workOrder.hold == nil then
            baseRow.finishTime = ADS_PlayerWorkshop.getRemainingWorkText(vehicle)
        end
    end
    baseRow.serviceCost = g_i18n:formatMoney(pendingServicePrice or 0, 0, true)
    baseRow.serviceCostValue = pendingServicePrice or 0

    return baseRow
end

local function buildOtherVehicleRow(vehicle)
    local currentValue = math.min(
        math.floor(vehicle:getSellPrice()),
        vehicle:getPrice()
    )
    local isLeased = (ADS_Leasing ~= nil and ADS_Leasing.isLeasedVehicle ~= nil and ADS_Leasing.isLeasedVehicle(vehicle))
        or vehicle.propertyState == 3
    local leasingPriceValue = 0
    local priceText = g_i18n:formatMoney(currentValue, 0, true)
    local priceValue = currentValue
    local operatingHours = getVehicleOperatingHoursValue(vehicle)
    local iconFilename = getVehicleIconFilename(vehicle)
    local damageAmount = tonumber(vehicle.getDamageAmount ~= nil and vehicle:getDamageAmount() or vehicle.damageAmount or 0) or 0
    local conditionValue = math.clamp(1 - damageAmount, 0, 1)

    if isLeased then
        leasingPriceValue = (vehicle.price or vehicle:getPrice()) * (
            EconomyManager.DEFAULT_RUNNING_LEASING_FACTOR + EconomyManager.PER_DAY_LEASING_FACTOR
        )
        priceText = "-"
        priceValue = 0
    end

    return {
        vehicle = vehicle,
        vehicleName = vehicle:getFullName() or "",
        vehicleType = getLocalizedStoreCategoryTitle(vehicle),
        vehicleIconFilename = iconFilename,
        vehicleIconTint = getVehicleIconTint(iconFilename),
        age = string.format("%d %s", vehicle.age or 0, g_i18n:getText("ads_ws_age_unit")),
        ageValue = vehicle.age or 0,
        workingHours = formatVehicleOperatingHours(vehicle),
        workingHoursValue = operatingHours,
        condition = string.format("%s%%", g_i18n:formatNumber(conditionValue * 100, 0)),
        conditionValue = conditionValue,
        conditionColor = {ADS_Utils.getValueColor(conditionValue, 0.8, 0.6, 0.4, 0.2, false)},
        conditionChipColor = ADS_Utils.getValueBadgeColor(conditionValue, 0.8, 0.6, 0.4, 0.2),
        lastInspection = "-",
        lastInspectionValue = -1,
        lastMaintenance = "-",
        lastMaintenanceValue = -1,
        cost = "-",
        costValue = -1,
        leasingPrice = leasingPriceValue > 0 and g_i18n:formatMoney(leasingPriceValue, 0, true) or "-",
        leasingPriceValue = leasingPriceValue,
        price = priceText,
        priceValue = priceValue
    }
end

-- ----------------------------------------------------------
--                         UI STATE
-- ----------------------------------------------------------

local function selectSubCategory(frame, subCategory)
    if frame.subCategoryPaging ~= nil then
        frame.subCategoryPaging:setState(subCategory, true)
    end

    frame:updateSubCategoryPages(subCategory)
end

local function selectSortColumnWithSound(frame, column)
    frame:playSample(GuiSoundPlayer.SOUND_SAMPLES.CLICK)
    frame:selectSortColumn(column)
end

local function restoreListSelection(list, rows, selectedVehicleId, currentIndex)
    if list == nil then
        return currentIndex or 1
    end

    list:reloadData()
    if #rows == 0 then
        return 1
    end

    local selectedIndex = 1
    if selectedVehicleId ~= nil then
        for index, row in ipairs(rows) do
            if row.vehicle ~= nil and row.vehicle.uniqueId == selectedVehicleId then
                selectedIndex = index
                break
            end
        end
    end

    list:setSelectedItem(1, selectedIndex, false, false)
    return selectedIndex
end

-- ==========================================================
--                         REGISTRATION AND CONSTRUCTION
-- ==========================================================

function M.register()
    local frame = M.new()
    local filename = M.MOD_DIR .. "gui/pages/ADS_InGameMenuFrame.xml"
    g_gui:loadGui(filename, "adsInGameMenuFleetFrame", frame, false)
    return frame
end

function M.new(target, customMt)
    local self = TabbedMenuFrameElement.new(target, customMt or M_mt)

    self.hasCustomMenuButtons = true
    self.rows = {}
    self.serviceRows = {}
    self.otherRows = {}
    self.refreshTimerMs = 0
    self.selectedVehicleId = nil
    self.selectedRowIndex = 1
    self.selectedServiceRowIndex = 1
    self.selectedOtherRowIndex = 1
    self.subCategoryState = M.SUB_CATEGORY.ACTIVE
    self.sortColumn = M.SORT_COLUMN.VEHICLE
    self.sortingAsc = true
    self.elementCache = {}

    return self
end

-- ==========================================================
--                         INITIALIZATION
-- ==========================================================

function M:setTemplates()
    if self.attributesLayout == nil then
        return
    end

    self.detailTemplate = self.attributesLayout:getDescendantByName("detailTemplate")
    self.valueTemplate = self.attributesLayout:getDescendantByName("valueTemplate")

    if self.detailTemplate ~= nil then
        self.detailTemplate:setVisible(false)
    end
    if self.valueTemplate ~= nil then
        self.valueTemplate:setVisible(false)
    end
end

function M:updateBalanceDisplay()
    if self.balanceElement == nil or self.balanceTitleElement == nil or self.moneyBox == nil or self.moneyBoxBg == nil then
        return
    end

    local money = 0
    if g_currentMission ~= nil then
        money = g_currentMission:getMoney()
    end
    local moneyProfile = money < 0 and ShopMenu.GUI_PROFILE.SHOP_MONEY_NEGATIVE or ShopMenu.GUI_PROFILE.SHOP_MONEY
    self.balanceElement:applyProfile(moneyProfile, nil, true)
    local balanceText = g_i18n:formatMoney(money, 0, true)

    ADS_Utils.updateMoneyBoxLayout(
        self.balanceTitleElement,
        self.balanceElement,
        self.moneyBox,
        self.moneyBoxBg,
        g_i18n:getText("ui_balance"),
        balanceText
    )
end

function M:initialize()
    M:superClass().initialize(self)

    self.backButtonInfo = {
        inputAction = InputAction.MENU_BACK
    }

    -- The page lives in the shop menu (ADS_Main.tryRegisterShopMenuPage):
    -- paging is done by that menu, the frame itself has no page methods.
    self.nextPageButtonInfo = {
        inputAction = InputAction.MENU_PAGE_NEXT,
        text = g_i18n:getText("ui_ingameMenuNext"),
        callback = function()
            if g_shopMenu ~= nil then
                g_shopMenu:onPageNext()
            end
        end
    }

    self.prevPageButtonInfo = {
        inputAction = InputAction.MENU_PAGE_PREV,
        text = g_i18n:getText("ui_ingameMenuPrev"),
        callback = function()
            if g_shopMenu ~= nil then
                g_shopMenu:onPagePrevious()
            end
        end
    }

    self.enterVehicleButtonInfo = {
        inputAction = InputAction.MENU_ACCEPT,
        text = g_i18n:getText("button_enterVehicle"),
        callback = function()
            self:onTryEnterVehicle()
        end
    }

    self.sellVehicleButtonInfo = {
        inputAction = InputAction.MENU_CANCEL,
        text = g_i18n:getText("ui_sellItem"),
        callback = function()
            self:onSellSelectedVehicle()
        end
    }

    -- Disabled while no other farm can be chosen (ADS_ServicePartnersDialog).
    self.servicePartnersButtonInfo = {
        inputAction = InputAction.MENU_ACTIVATE,
        text = g_i18n:getText("ads_service_partners_title"),
        callback = function()
            ADS_ServicePartnersDialog.show()
        end
    }

    self:setMenuButtonInfo({
        self.backButtonInfo,
        self.prevPageButtonInfo,
        self.nextPageButtonInfo,
        self.servicePartnersButtonInfo,
        self.enterVehicleButtonInfo,
        self.sellVehicleButtonInfo
    })

    if self.menuHeaderTitle ~= nil then
        self.menuHeaderTitle:setText(g_i18n:getText("ads_ingame_menu_title"))
    end

    if self.subCategoryTabs ~= nil then
        for i, tab in ipairs(self.subCategoryTabs) do
            local background = tab:getDescendantByName("background")
            if background ~= nil then
                background.getIsSelected = function()
                    return i == self:getCurrentSubCategory()
                end
            end

            function tab.getIsSelected()
                return i == self:getCurrentSubCategory()
            end
        end
    end

    if self.subCategoryPaging ~= nil then
        self.subCategoryPaging:setTexts({"1", "2", "3", "4", "5"})
        self.subCategoryPaging:setState(self.subCategoryState, false)
    end

    if self.subCategoryBox ~= nil then
        self.subCategoryBox:invalidateLayout()
    end

    if self.vehicleList ~= nil then
        self.vehicleList:setDataSource(self)
        self.vehicleList:setDelegate(self)
    end
    if self.serviceVehicleList ~= nil then
        self.serviceVehicleList:setDataSource(self)
        self.serviceVehicleList:setDelegate(self)
    end
    if self.otherVehicleList ~= nil then
        self.otherVehicleList:setDataSource(self)
        self.otherVehicleList:setDelegate(self)
    end
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.initialize(self)
    end

    self.sortIconMap = {
        [M.SORT_COLUMN.VEHICLE] = {asc = self.iconVehicleAscending, desc = self.iconVehicleDescending},
        [M.SORT_COLUMN.VEHICLE_TYPE] = {asc = self.iconTypeAscending, desc = self.iconTypeDescending},
        [M.SORT_COLUMN.AGE] = {asc = self.iconAgeAscending, desc = self.iconAgeDescending},
        [M.SORT_COLUMN.WORKING_HOURS] = {asc = self.iconHoursAscending, desc = self.iconHoursDescending},
        [M.SORT_COLUMN.CONDITION] = {asc = self.iconConditionAscending, desc = self.iconConditionDescending},
        [M.SORT_COLUMN.LAST_INSPECTION] = {asc = self.iconInspectionAscending, desc = self.iconInspectionDescending},
        [M.SORT_COLUMN.LAST_MAINTENANCE] = {asc = self.iconMaintenanceAscending, desc = self.iconMaintenanceDescending},
        [M.SORT_COLUMN.COST] = {asc = self.iconCostAscending, desc = self.iconCostDescending},
        [M.SORT_COLUMN.LEASING_PRICE] = {asc = self.iconLeasingAscending, desc = self.iconLeasingDescending},
        [M.SORT_COLUMN.PRICE] = {asc = self.iconPriceAscending, desc = self.iconPriceDescending}
    }

    self:setTemplates()
    self:updateBalanceDisplay()
    self:updateSortIcons()
    self:updateSubCategoryPages(self.subCategoryState)
    self:updateActionButtons()
    self:reloadRows()
end

-- ==========================================================
--                         SUBCATEGORY NAVIGATION
-- ==========================================================

function M:getCurrentSubCategory()
    if self.subCategoryPaging ~= nil and self.subCategoryPaging.getState ~= nil then
        return self.subCategoryPaging:getState()
    end

    return self.subCategoryState or M.SUB_CATEGORY.ACTIVE
end

function M:updateSubCategoryPages(subCategoryIndex)
    if subCategoryIndex ~= nil then
        self.subCategoryState = subCategoryIndex
    end

    local state = self:getCurrentSubCategory()

    if self.subCategoryPages ~= nil then
        for index, page in pairs(self.subCategoryPages) do
            page:setVisible(index == state)
        end
    end

    if state == M.SUB_CATEGORY.SETTINGS and ADS_SettingsPage ~= nil then
        ADS_SettingsPage:activateEmbeddedSettingsPage(self)
    elseif state == M.SUB_CATEGORY.INVENTORY and ADS_InventoryPage ~= nil then
        ADS_InventoryPage.reload(self)
    end

    self:updateEmptyStates()
    self:updateDetailsForCurrentSection()
    self:updateDetailBoxVisibility()
    self:updateActionButtons()
    self:setMenuButtonInfoDirty()
end

function M:updateDetailBoxVisibility()
    if self.detailBox ~= nil then
        local state = self:getCurrentSubCategory()
        if state == M.SUB_CATEGORY.SETTINGS then
            self.detailBox:setVisible(false)
        elseif state == M.SUB_CATEGORY.INVENTORY then
            self.detailBox:setVisible(ADS_InventoryPage ~= nil and ADS_InventoryPage.hasSelection(self))
        else
            self.detailBox:setVisible(self.selectedVehicleId ~= nil)
        end
    end
end

function M:updateScreenEdgeSliders()
    local sliderBoxes = {
        self.activeTableSliderBox,
        self.serviceTableSliderBox,
        self.otherTableSliderBox,
        self.settingsSliderBox
    }

    for _, sliderBox in ipairs(sliderBoxes) do
        if sliderBox ~= nil and sliderBox.absSize ~= nil and sliderBox.absSize[1] ~= nil and sliderBox.absSize[2] ~= nil then
            local x = 1 - sliderBox.absSize[1] - M.SCREEN_EDGE_SLIDER_MARGIN_X
            local y = 0.5 - sliderBox.absSize[2] * 0.5

            sliderBox:setAbsolutePosition(x, y)

            for _, child in ipairs(sliderBox.elements) do
                child:updateAbsolutePosition()
            end
        end
    end
end

-- ==========================================================
--                         FRAME LIFECYCLE
-- ==========================================================

function M:onFrameOpen()
    if self.subCategoryBox ~= nil and self.subCategoryPaging ~= nil and self.subCategoryTabs ~= nil then
        local texts = {}
        for index, tab in ipairs(self.subCategoryTabs) do
            tab:setVisible(true)
            table.insert(texts, tostring(index))
        end

        self.subCategoryBox:invalidateLayout()
        self.subCategoryPaging:setTexts(texts)
        self.subCategoryPaging:setSize(self.subCategoryBox.maxFlowSize + 140 * g_pixelSizeScaledX)
        self.subCategoryPaging:setState(self.subCategoryState, false)
    end

    self:updateSubCategoryPages(self:getCurrentSubCategory())
    self:updateScreenEdgeSliders()

    self:updateDetailBoxVisibility()
    if self.itemDetailsMap ~= nil and g_currentMission ~= nil and g_currentMission.hud ~= nil then
        self.itemDetailsMap:setIngameMap(g_currentMission.hud:getIngameMap())
    end

    M:superClass().onFrameOpen(self)
    self.refreshTimerMs = 0
    self:updateBalanceDisplay()
    self:reloadRows()
    self:updateScreenEdgeSliders()
end

function M:onFrameClose()
    if self.vehicleList ~= nil then
        self.vehicleList.selectedIndex = 1
    end
    if self.serviceVehicleList ~= nil then
        self.serviceVehicleList.selectedIndex = 1
    end
    if self.otherVehicleList ~= nil then
        self.otherVehicleList.selectedIndex = 1
    end
    self.selectedServiceRowIndex = 1
    self.selectedOtherRowIndex = 1
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onFrameClose(self)
    end
    if ADS_SettingsPage ~= nil then
        ADS_SettingsPage:onFrameClose()
        ADS_SettingsPage.embeddedPage = nil
    end
    M:superClass().onFrameClose(self)
end

-- SmoothList tracks the hovered cell independently of keyboard/controller
-- selection. Rows already contain the server snapshot from the last refresh.
function M:updateServiceStockHint()
    if self.serviceStockHint == nil or self.serviceVehicleList == nil then return end
    local cell = self.serviceVehicleList.inputOverElement
    local row = self.serviceRows[cell ~= nil and cell.indexInSection or self.selectedServiceRowIndex]
    local hint = row ~= nil and row.stockHint or nil
    if self.lastStockHint ~= hint then
        self.lastStockHint = hint
        self.serviceStockHint:setText(hint or "")
        self.serviceStockHint:setVisible(hint ~= nil)
    end
end

function M:update(dt)
    M:superClass().update(self, dt)
    self:updateScreenEdgeSliders()

    if self:getCurrentSubCategory() == M.SUB_CATEGORY.SETTINGS then
        return
    end

    self.refreshTimerMs = self.refreshTimerMs - dt
    if self.refreshTimerMs <= 0 then
        self.refreshTimerMs = M.REFRESH_INTERVAL_MS
        self:reloadRows()
    end
    if self:getCurrentSubCategory() == M.SUB_CATEGORY.SERVICE then
        self:updateServiceStockHint()
    end
end

-- ==========================================================
--                         SELECTION AND ACTION BUTTONS
-- ==========================================================

function M:getSelectedVehicle()
    local state = self:getCurrentSubCategory()
    if state == M.SUB_CATEGORY.SETTINGS or state == M.SUB_CATEGORY.INVENTORY then
        return nil
    end
    local row = nil

    if state == M.SUB_CATEGORY.SERVICE then
        row = self.serviceRows[self.selectedServiceRowIndex]
    elseif state == M.SUB_CATEGORY.OTHER then
        row = self.otherRows[self.selectedOtherRowIndex]
    else
        row = self.rows[self.selectedRowIndex]
    end

    return row ~= nil and row.vehicle or nil
end

function M:updateActionButtons()
    local currentSection = self:getCurrentSubCategory()
    self.servicePartnersButtonInfo.disabled = not ADS_ServicePartnersDialog.isAvailable()
    if currentSection == M.SUB_CATEGORY.SETTINGS or currentSection == M.SUB_CATEGORY.INVENTORY then
        self:setMenuButtonInfo({
            self.backButtonInfo,
            self.prevPageButtonInfo,
            self.nextPageButtonInfo,
            self.servicePartnersButtonInfo
        })
        self:setMenuButtonInfoDirty()
        return
    end

    local isVehicleSection = currentSection == M.SUB_CATEGORY.ACTIVE
        or currentSection == M.SUB_CATEGORY.OTHER
    local vehicle = self:getSelectedVehicle()
    local hasVehicle = isVehicleSection and vehicle ~= nil
    local isLeased = hasVehicle and vehicle.propertyState == 3
    local canEnterVehicle = hasVehicle and vehicle.getIsEnterableFromMenu ~= nil and vehicle:getIsEnterableFromMenu()

    if self.enterVehicleButtonInfo ~= nil then
        self.enterVehicleButtonInfo.disabled = not canEnterVehicle
    end

    if self.sellVehicleButtonInfo ~= nil then
        self.sellVehicleButtonInfo.disabled = not hasVehicle
        self.sellVehicleButtonInfo.text = g_i18n:getText(isLeased and "ui_returnThis" or "ui_sellItem")
    end

    -- The menu has six button slots; the partners button took the slot of
    -- the maintenance log, which stays in the workshop window (LOG).
    self:setMenuButtonInfo({
        self.backButtonInfo,
        self.prevPageButtonInfo,
        self.nextPageButtonInfo,
        self.servicePartnersButtonInfo,
        self.enterVehicleButtonInfo,
        self.sellVehicleButtonInfo
    })
    self:setMenuButtonInfoDirty()
end

-- ==========================================================
--                         DETAIL PANEL
-- ==========================================================

function M:clearDetailElements()
    for _, element in pairs(self.elementCache) do
        if element ~= nil then
            element:delete()
        end
    end

    self.elementCache = {}
end

function M:updateDetailsPanel(vehicle)
    self:clearDetailElements()

    if self.detailBox ~= nil then
        self.detailBox:setVisible(vehicle ~= nil)
    end

    self:updateDetailBoxVisibility()

    if vehicle == nil then
        return
    end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return
    end

    if self.itemDetailsImage ~= nil then
        self.itemDetailsImage:setVisible(true)
        self.itemDetailsImage:setImageFilename(storeItem.imageFilename or vehicle:getImageFilename())
        self.itemDetailsImage:setImageUVs(GuiOverlay.STATE_NORMAL, unpack(Overlay.DEFAULT_UVS))
    end
    if self.itemDetailsName ~= nil then
        self.itemDetailsName:setText(vehicle:getFullName())
    end
    if self.itemDetailsMap ~= nil and vehicle.rootNode ~= nil then
        local x, _, z = getTranslation(vehicle.rootNode)
        self.itemDetailsMap:setCenterToWorldPosition(x, z)
        self.itemDetailsMap:setMapZoom(7)
        self.itemDetailsMap:setMapAlpha(1)
    end

    if g_shopController == nil or self.attributesLayout == nil or self.detailTemplate == nil then
        return
    end

    local displayItem = g_shopController:makeDisplayItem(storeItem, vehicle, vehicle.configurations)
    if displayItem == nil or displayItem.attributeIconProfiles == nil then
        return
    end

    for index, profile in pairs(displayItem.attributeIconProfiles) do
        local element = self.detailTemplate:clone(self.attributesLayout)
        table.insert(self.elementCache, element)

        local iconElement = element:getDescendantByName("icon")
        local textElement = element:getDescendantByName("text")

        if iconElement ~= nil then
            iconElement:applyProfile(profile)
        end
        if textElement ~= nil then
            textElement:setText(displayItem.attributeValues[index] or "")
        end

        element:setVisible(true)
        if iconElement ~= nil and textElement ~= nil then
            element:setSize(textElement.size[1] + iconElement.size[1] + 0.0025, textElement.size[2])
        end
    end

    self.attributesLayout:invalidateLayout()
end

function M:updateDetailsForCurrentSection()
    local state = self:getCurrentSubCategory()
    if state == M.SUB_CATEGORY.SETTINGS then
        self.selectedVehicleId = nil
        self:updateDetailsPanel(nil)
        return
    elseif state == M.SUB_CATEGORY.INVENTORY then
        if ADS_InventoryPage ~= nil then
            ADS_InventoryPage.updateDetailsPanel(self)
        else
            self:updateDetailsPanel(nil)
        end
        self:updateDetailBoxVisibility()
        return
    end

    local row = nil

    if self:getCurrentSubCategory() == M.SUB_CATEGORY.SERVICE then
        row = self.serviceRows[self.selectedServiceRowIndex]
    elseif self:getCurrentSubCategory() == M.SUB_CATEGORY.OTHER then
        row = self.otherRows[self.selectedOtherRowIndex]
    else
        row = self.rows[self.selectedRowIndex]
    end

    if row ~= nil and row.vehicle ~= nil then
        self.selectedVehicleId = row.vehicle.uniqueId
        self:updateDetailsPanel(row.vehicle)
    else
        self.selectedVehicleId = nil
        self:updateDetailsPanel(nil)
    end
end

function M:updateEmptyStates()
    local activeHasItems = #self.rows > 0
    local serviceHasItems = #self.serviceRows > 0
    local otherHasItems = #self.otherRows > 0

    if self.activeTableHeader ~= nil then
        self.activeTableHeader:setVisible(activeHasItems)
    end
    if self.vehicleList ~= nil then
        self.vehicleList:setVisible(activeHasItems)
    end
    if self.activeTableSliderBox ~= nil then
        self.activeTableSliderBox:setVisible(activeHasItems)
    end
    if self.activeTableFooter ~= nil then
        self.activeTableFooter:setVisible(activeHasItems)
    end
    if self.activeEmptyTableText ~= nil then
        self.activeEmptyTableText:setVisible(not activeHasItems)
    end

    if self.serviceTableHeader ~= nil then
        self.serviceTableHeader:setVisible(serviceHasItems)
    end
    if self.serviceVehicleList ~= nil then
        self.serviceVehicleList:setVisible(serviceHasItems)
    end
    if self.serviceTableSliderBox ~= nil then
        self.serviceTableSliderBox:setVisible(serviceHasItems)
    end
    if self.serviceTableFooter ~= nil then
        self.serviceTableFooter:setVisible(serviceHasItems)
    end
    if self.serviceEmptyTableText ~= nil then
        self.serviceEmptyTableText:setVisible(not serviceHasItems)
    end

    if self.otherTableHeader ~= nil then
        self.otherTableHeader:setVisible(otherHasItems)
    end
    if self.otherVehicleList ~= nil then
        self.otherVehicleList:setVisible(otherHasItems)
    end
    if self.otherTableSliderBox ~= nil then
        self.otherTableSliderBox:setVisible(otherHasItems)
    end
    if self.otherTableFooter ~= nil then
        self.otherTableFooter:setVisible(otherHasItems)
    end
    if self.otherEmptyTableText ~= nil then
        self.otherEmptyTableText:setVisible(not otherHasItems)
    end
end

-- ==========================================================
--                         SORTING AND ROW DATA
-- ==========================================================

function M:getSortValue(row)
    if row == nil then
        return nil
    end

    local col = self.sortColumn
    if col == M.SORT_COLUMN.VEHICLE then
        return safeLower(row.vehicleName)
    elseif col == M.SORT_COLUMN.VEHICLE_TYPE then
        return safeLower(row.vehicleType)
    elseif col == M.SORT_COLUMN.AGE then
        return row.ageValue or 0
    elseif col == M.SORT_COLUMN.WORKING_HOURS then
        return row.workingHoursValue or 0
    elseif col == M.SORT_COLUMN.SERVICE_INTERVAL then
        return row.serviceIntervalValue or -1
    elseif col == M.SORT_COLUMN.CONDITION then
        return row.conditionValue or 0
    elseif col == M.SORT_COLUMN.LAST_INSPECTION then
        return row.lastInspectionValue or -1
    elseif col == M.SORT_COLUMN.LAST_MAINTENANCE then
        return row.lastMaintenanceValue or -1
    elseif col == M.SORT_COLUMN.COST then
        return row.costValue or 0
    elseif col == M.SORT_COLUMN.LEASING_PRICE then
        return row.leasingPriceValue or 0
    elseif col == M.SORT_COLUMN.PRICE then
        return row.priceValue or 0
    end

    return safeLower(row.vehicleName)
end

function M:sortRows()
    table.sort(self.rows, function(a, b)
        local va = self:getSortValue(a)
        local vb = self:getSortValue(b)

        if va == vb then
            return safeLower(a.vehicleName) < safeLower(b.vehicleName)
        end

        if self.sortingAsc then
            return va < vb
        end
        return va > vb
    end)
end

function M:updateSortIcons()
    if self.sortIconMap == nil then
        return
    end

    for column, iconSet in pairs(self.sortIconMap) do
        local isActive = column == self.sortColumn
        if iconSet.asc ~= nil then
            iconSet.asc:setVisible(isActive and self.sortingAsc)
        end
        if iconSet.desc ~= nil then
            iconSet.desc:setVisible(isActive and not self.sortingAsc)
        end
    end
end

function M:selectSortColumn(column)
    if self.sortColumn == column then
        self.sortingAsc = not self.sortingAsc
    else
        self.sortColumn = column
        self.sortingAsc = true
    end

    self:updateSortIcons()
    self:reloadRows()
end

function M:reloadRows()
    self.rows = {}
    self.serviceRows = {}
    self.otherRows = {}
    local mission = g_currentMission
    local currentFarmId = mission ~= nil and mission:getFarmId() or FarmManager.SPECTATOR_FARM_ID
    local serviceStates = {
        [AdvancedDamageSystem.STATUS.INSPECTION] = true,
        [AdvancedDamageSystem.STATUS.MAINTENANCE] = true,
        [AdvancedDamageSystem.STATUS.REPAIR] = true
    }

    self:updateBalanceDisplay()

    local function addFleetVehicle(vehicle, spec)
        table.insert(self.rows, buildVehicleRow(vehicle))
        if serviceStates[spec.currentState] then
            table.insert(self.serviceRows, buildServiceRow(vehicle))
        end
    end

    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec ~= nil and not vehicle:getIsADSExcluded()
            and canDisplayOwnedVehicle(mission, vehicle, currentFarmId) then
            addFleetVehicle(vehicle, spec)
        end
    end

    -- The implement simulation registry is server-only. Clients discover their
    -- implements through the mission's vehicle list and use the synced ADS state.
    local vehicleSystem = mission ~= nil and mission.vehicleSystem or nil
    for _, vehicle in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if canDisplayOwnedVehicle(mission, vehicle, currentFarmId) then
            local spec = ADS_Maintenance.getVehicleSpec(vehicle)
            if spec == nil or vehicle:getIsADSExcluded() then
                table.insert(self.otherRows, buildOtherVehicleRow(vehicle))
            elseif vehicle.spec_AdvancedDamageSystem == nil then
                addFleetVehicle(vehicle, spec)
            end
        end
    end

    self:sortRows()
    table.sort(self.otherRows, function(a, b)
        local va = self:getSortValue(a)
        local vb = self:getSortValue(b)

        if va == vb then
            return safeLower(a.vehicleName) < safeLower(b.vehicleName)
        end

        if self.sortingAsc then
            return va < vb
        end
        return va > vb
    end)

    self.selectedRowIndex = restoreListSelection(
        self.vehicleList,
        self.rows,
        self.selectedVehicleId,
        self.selectedRowIndex
    )
    self.selectedServiceRowIndex = restoreListSelection(
        self.serviceVehicleList,
        self.serviceRows,
        self.selectedVehicleId,
        self.selectedServiceRowIndex
    )
    self.selectedOtherRowIndex = restoreListSelection(
        self.otherVehicleList,
        self.otherRows,
        self.selectedVehicleId,
        self.selectedOtherRowIndex
    )
    if self:getCurrentSubCategory() == M.SUB_CATEGORY.INVENTORY and ADS_InventoryPage ~= nil then
        ADS_InventoryPage.reload(self)
    end
    self:updateEmptyStates()
    self:updateDetailsForCurrentSection()
    self:updateActionButtons()
end

-- ==========================================================
--                         LIST DATA SOURCE
-- ==========================================================

function M:getNumberOfSections(_list)
    return 1
end

function M:getTitleForSectionHeader(_list, _section)
    return ""
end

function M:getCellTypeForItemInSection(_list, _section, index)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.getCellTypeForItemInSection ~= nil then
        local invCellType = ADS_InventoryPage.getCellTypeForItemInSection(self, _list, index)
        if invCellType ~= nil then
            return invCellType
        end
    end
    if _list == self.serviceVehicleList then
        return "serviceVehicleTemplate"
    elseif _list == self.otherVehicleList then
        return "otherVehicleTemplate"
    end
    return "vehicleTemplate"
end

function M:getNumberOfItemsInSection(_list, _section)
    if ADS_InventoryPage ~= nil then
        local invCount = ADS_InventoryPage.getNumberOfItemsInSection(self, _list)
        if invCount ~= nil then
            return invCount
        end
    end
    if _list == self.serviceVehicleList then
        return #self.serviceRows
    elseif _list == self.otherVehicleList then
        return #self.otherRows
    end

    return #self.rows
end

function M:populateCellForItemInSection(_list, _section, index, cell)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.populateCellForItemInSection(self, _list, index, cell) then
        return
    end
    local row = nil
    if _list == self.serviceVehicleList then
        row = self.serviceRows[index]
    elseif _list == self.otherVehicleList then
        row = self.otherRows[index]
    else
        row = self.rows[index]
    end

    if row == nil then
        return
    end

    local vehicleIcon = cell:getAttribute("vehicleIcon")
    local vehicleNameText = cell:getAttribute("vehicleNameText")
    local vehicleTypeText = cell:getAttribute("vehicleTypeText")
    local ageText = cell:getAttribute("ageText")
    local workingHoursText = cell:getAttribute("workingHoursText")
    local serviceIntervalText = cell:getAttribute("serviceIntervalText")
    local serviceIntervalEditButton = cell:getAttribute("serviceIntervalEditButton")
    local serviceIntervalEditIcon = cell:getAttribute("serviceIntervalEditIcon")
    local conditionText = cell:getAttribute("conditionText")
    local conditionChip = cell:getAttribute("conditionChip")
    local conditionChipText = cell:getAttribute("conditionChipText")
    local lastInspectionText = cell:getAttribute("lastInspectionText")
    local lastMaintenanceText = cell:getAttribute("lastMaintenanceText")
    local costText = cell:getAttribute("costText")
    local leasingPriceText = cell:getAttribute("leasingPriceText")
    local priceText = cell:getAttribute("priceText")
    local procedureText = cell:getAttribute("procedureText")
    local remainingTimeText = cell:getAttribute("remainingTimeText")
    local finishTimeText = cell:getAttribute("finishTimeText")
    local serviceCostText = cell:getAttribute("serviceCostText")
    local logButton = cell:getAttribute("logButton")
    local logIcon = cell:getAttribute("logIcon")
    local exclusionButton = cell:getAttribute("exclusionButton")
    local exclusionIcon = cell:getAttribute("exclusionIcon")
    local conditionColor = row.conditionColor or {1, 1, 1, 1}
    if vehicleIcon ~= nil then
        local iconFilename = row.vehicleIconFilename or ""
        vehicleIcon:setVisible(iconFilename ~= "")
        if iconFilename ~= "" then
            vehicleIcon:setImageFilename(iconFilename)
        end

        -- The tint is the icon's base color, so it also holds on the selected
        -- and highlighted rows.
        local tint = row.vehicleIconTint
        if tint ~= nil then
            vehicleIcon:setImageColor(nil, tint[1], tint[2], tint[3], tint[4])
        end
    end
    if vehicleNameText ~= nil then
        vehicleNameText:setText(row.vehicleName or "")
        vehicleNameText:setTextColor(1, 1, 1, 1)
    end
    if vehicleTypeText ~= nil then
        vehicleTypeText:setText(row.vehicleType or "")
        vehicleTypeText:setTextColor(1, 1, 1, 1)
    end
    if ageText ~= nil then
        ageText:setText(row.age or "")
        ageText:setTextColor(1, 1, 1, 1)
    end
    if workingHoursText ~= nil then
        workingHoursText:setText(row.workingHours or "")
        workingHoursText:setTextColor(1, 1, 1, 1)
    end
    if serviceIntervalText ~= nil then
        local color = row.serviceIntervalColor or {1, 1, 1, 1}
        serviceIntervalText:setText(row.serviceInterval or "-")
        serviceIntervalText:setTextColor(color[1], color[2], color[3], color[4])
    end
    if serviceIntervalEditButton ~= nil then
        -- List cells are recycled: bind the vehicle again after every reload or sort.
        serviceIntervalEditButton.adsVehicle = row.vehicle
        serviceIntervalEditButton:setVisible(row.serviceInterval ~= nil)
        if serviceIntervalText ~= nil then
            -- Keep a 10px visual gap; the pencil is inset 6px inside its button.
            local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
            local textRight = serviceIntervalText.position[1]
                + (serviceIntervalText.size[1] + serviceIntervalText:getTextWidth(false)) * 0.5
            serviceIntervalEditButton:setPosition(
                math.min(textRight + 4 * pixel[1], 795 * pixel[1]),
                serviceIntervalEditButton.position[2]
            )
        end
    end
    if serviceIntervalEditIcon ~= nil then
        serviceIntervalEditIcon:setImageFilename(M.MOD_DIR .. "images/icons/workshop/workshop_edit_value.dds")
    end
    -- Row action buttons: the Active table excludes, the Other table includes.
    if logButton ~= nil then
        logButton.adsVehicle = row.vehicle
    end
    if logIcon ~= nil then
        logIcon:setImageFilename(M.MOD_DIR .. ROW_LOG_ICON)
    end
    if exclusionButton ~= nil then
        local isExcluded = _list ~= self.otherVehicleList
        exclusionButton.adsVehicle = row.vehicle
        exclusionButton.adsSetExcluded = isExcluded
        exclusionButton:setDisabled(not ADS_VehicleExclusionRequestEvent.canLocalPlayerSetExcluded(row.vehicle, isExcluded))
        if exclusionIcon ~= nil then
            exclusionIcon:setImageFilename(M.MOD_DIR .. (isExcluded and ROW_EXCLUDE_ICON or ROW_INCLUDE_ICON))
        end
    end
    if procedureText ~= nil then
        procedureText:setText(row.procedure or "")
        procedureText:setTextColor(1, 1, 1, 1)
    end
    if remainingTimeText ~= nil then
        remainingTimeText:setText(row.remainingTime or "")
        remainingTimeText:setTextColor(1, 1, 1, 1)
    end
    if finishTimeText ~= nil then
        finishTimeText:setText(row.finishTime or "")
        finishTimeText:setTextColor(1, 1, 1, 1)
    end
    if serviceCostText ~= nil then
        serviceCostText:setText(row.serviceCost or "")
        serviceCostText:setTextColor(1, 1, 1, 1)
    end
    if conditionText ~= nil then
        -- The chip carries the level, the plain cell stays as the fallback for
        -- a missing badge helper or an unreadable UI scale.
        local chipApplied = ADS_Utils.applyValueBadgeCentered ~= nil
            and ADS_Utils.applyValueBadgeCentered(
                conditionChip,
                conditionChipText,
                row.condition,
                row.conditionChipColor,
                CONDITION_CHIP_CENTER_X,
                CONDITION_CHIP_Y,
                CONDITION_CHIP_HEIGHT
            )
        conditionText:setVisible(not chipApplied)
        conditionText:setText(row.condition or "")
        conditionText:setTextColor(conditionColor[1], conditionColor[2], conditionColor[3], conditionColor[4])
    end
    if lastInspectionText ~= nil then
        lastInspectionText:setText(row.lastInspection or "")
        lastInspectionText:setTextColor(1, 1, 1, 1)
    end
    if lastMaintenanceText ~= nil then
        lastMaintenanceText:setText(row.lastMaintenance or "")
        lastMaintenanceText:setTextColor(1, 1, 1, 1)
    end
    if costText ~= nil then
        costText:setText(row.cost or "")
        costText:setTextColor(1, 1, 1, 1)
    end
    if leasingPriceText ~= nil then
        leasingPriceText:setText(row.leasingPrice or "")
        leasingPriceText:setTextColor(1, 1, 1, 1)
    end
    if priceText ~= nil then
        priceText:setText(row.price or "")
        priceText:setTextColor(1, 1, 1, 1)
    end
end

function M:onListSelectionChanged(_list, _section, index)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.onListSelectionChanged(self, _list, index) then
        return
    end
    local row = nil

    if _list == self.serviceVehicleList then
        self.selectedServiceRowIndex = index
        row = self.serviceRows[index]
    elseif _list == self.otherVehicleList then
        self.selectedOtherRowIndex = index
        row = self.otherRows[index]
    else
        self.selectedRowIndex = index
        row = self.rows[index]
    end

    if row ~= nil and row.vehicle ~= nil then
        self.selectedVehicleId = row.vehicle.uniqueId
        self:updateDetailsPanel(row.vehicle)
    else
        self.selectedVehicleId = nil
        self:updateDetailsPanel(nil)
    end

    self:updateActionButtons()
end

-- ==========================================================
--                         UI CALLBACKS
-- ==========================================================

-- ----------------------------------------------------------
--                         SUBCATEGORIES
-- ----------------------------------------------------------

function M:onClickActiveSection()
    selectSubCategory(self, M.SUB_CATEGORY.ACTIVE)
end

function M:onClickServiceSection()
    selectSubCategory(self, M.SUB_CATEGORY.SERVICE)
end

function M:onClickOtherSection()
    selectSubCategory(self, M.SUB_CATEGORY.OTHER)
end

function M:onClickInventorySection()
    selectSubCategory(self, M.SUB_CATEGORY.INVENTORY)
end

function M:onClickInventoryCategory(button)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickCategory(self, button)
    end
end

function M:onClickInventorySortHeader(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickSortHeader(self, element)
    end
end

function M:onClickInventoryExpandGroup(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickExpandGroup(self, element)
    end
end

function M:onClickInventoryConsumablesList(list, _section, index)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickConsumablesRow(self, list, index)
    end
end

function M:onClickSettingsSection()
    selectSubCategory(self, M.SUB_CATEGORY.SETTINGS)
end

function M:onClickInventoryTeleport(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickTeleport(self, element)
    end
end

function M:onClickInventorySell(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickSell(self, element)
    end
end

-- ----------------------------------------------------------
--                         SORTING
-- ----------------------------------------------------------

function M:onClickVehicleHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.VEHICLE)
end

function M:onClickTypeHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.VEHICLE_TYPE)
end

function M:onClickAgeHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.AGE)
end

function M:onClickWorkingHoursHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.WORKING_HOURS)
end

function M:onClickServiceIntervalHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.SERVICE_INTERVAL)
end

function M:onClickConditionHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.CONDITION)
end

function M:onClickLastInspectionHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.LAST_INSPECTION)
end

function M:onClickLastMaintenanceHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.LAST_MAINTENANCE)
end

function M:onClickCostHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.COST)
end

function M:onClickLeasingPriceHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.LEASING_PRICE)
end

function M:onClickPriceHeader(_element)
    selectSortColumnWithSound(self, M.SORT_COLUMN.PRICE)
end

-- ----------------------------------------------------------
--                         VEHICLE ACTIONS
-- ----------------------------------------------------------

function M:onClickServiceIntervalEdit(element)
    local vehicle = element ~= nil and element.adsVehicle or nil
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil or vehicle:getIsADSExcluded() then
        return
    end

    ADS_ServiceIntervalDialog.show(vehicle)
end

function M:onClickRowLog(element)
    local vehicle = element ~= nil and element.adsVehicle or nil
    if vehicle == nil or vehicle.isDeleted or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return
    end

    ADS_MaintenanceLogDialog.show(vehicle)
end

-- Excluding stops the simulation, so it asks first; including does not.
function M:onClickRowExclusion(element)
    local vehicle = element ~= nil and element.adsVehicle or nil
    local isExcluded = element ~= nil and element.adsSetExcluded == true
    if not ADS_VehicleExclusionRequestEvent.canLocalPlayerSetExcluded(vehicle, isExcluded) then
        return
    end

    if not isExcluded then
        self:requestVehicleExclusion(vehicle, false)
        return
    end

    self.pendingExclusionVehicle = vehicle
    YesNoDialog.show(
        self.onExclusionConfirmed,
        self,
        string.format(g_i18n:getText("ads_ingame_menu_exclude_confirm"), vehicle:getFullName()),
        g_i18n:getText("ads_ingame_menu_row_exclude")
    )
end

function M:onExclusionConfirmed(yes)
    local vehicle = self.pendingExclusionVehicle
    self.pendingExclusionVehicle = nil
    if yes and vehicle ~= nil and not vehicle.isDeleted then
        self:requestVehicleExclusion(vehicle, true)
    end
end

-- On a client the rows follow the server sync on the next refresh.
function M:requestVehicleExclusion(vehicle, isExcluded)
    if ADS_VehicleExclusionRequestEvent.send(vehicle, isExcluded) and g_server ~= nil then
        self:reloadRows()
    end
end

function M:onVehicleViewOnMap()
    local row = self.rows[self.selectedRowIndex]
    local vehicle = row ~= nil and row.vehicle or nil
    local hotspot = vehicle ~= nil and vehicle.getMapHotspot ~= nil and vehicle:getMapHotspot() or nil

    if hotspot ~= nil and g_inGameMenu ~= nil and g_inGameMenu.pageMapOverview ~= nil then
        g_gui:showGui("")
        g_inGameMenu:openMapOverview()
        g_inGameMenu.pageMapOverview:showMapHotspot(hotspot)
    end
end

function M:onTryEnterVehicle()
    local vehicle = self:getSelectedVehicle()
    if vehicle ~= nil and vehicle.getIsEnterableFromMenu ~= nil and vehicle:getIsEnterableFromMenu() then
        g_gui:showGui("")
        g_localPlayer:requestToEnterVehicle(vehicle)
    end
end

function M:onSellSelectedVehicle()
    local vehicle = self:getSelectedVehicle()
    if vehicle == nil then
        return
    end
    if ADS_Leasing.showVehicleSaleBlock(vehicle) then return end

    local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if storeItem == nil then
        return
    end

    local isLeased = (ADS_Leasing ~= nil and ADS_Leasing.isLeasedVehicle ~= nil and ADS_Leasing.isLeasedVehicle(vehicle))
        or vehicle.propertyState == 3
    local isSupportedReturn = isLeased and (
        (ADS_Leasing ~= nil and ADS_Leasing.isSupportedVehicle ~= nil and ADS_Leasing.isSupportedVehicle(vehicle))
        or (vehicle.spec_AdvancedDamageSystem ~= nil and (vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()))
    )

    if isSupportedReturn then
        ADS_SellItemDialog.show(vehicle, storeItem, self.onADSSellDialogCallback, self)
        return
    end

    g_shopController:sell(storeItem, vehicle)
end

function M:onADSSellDialogCallback(yes)
    if not yes then
        return
    end

    local vehicle = self:getSelectedVehicle()
    if vehicle == nil then
        return
    end
    if ADS_Leasing.showVehicleSaleBlock(vehicle) then return end

    g_client:getServerConnection():sendEvent(SellVehicleEvent.new(vehicle, 1, true))
end


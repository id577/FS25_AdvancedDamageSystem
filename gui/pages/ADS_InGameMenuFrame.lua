-- The vehicle table shows the whole fleet in groups: machines in service with
-- their order, the other ADS machines and all remaining owned vehicles.
-- Averages and totals cover every group.
-- Below the vehicle tables lies the fleet zone: the card of the selected machine
-- (its planned costs, weakest confirmed parts, the actions a look at the whole fleet
-- needs; all others are in its hub, ADS_VehicleHubDialog) and the work plan of the whole
-- fleet with dealer price estimates. Both read confirmed data only
-- (ADS_Maintenance.getServicePlan, getWeakSpots). Plans are recalculated in the
-- background, one vehicle per frame, so a big fleet never stalls the menu.
-- A button in the totals band hides the zone and gives its place to the table;
-- the choice is a preference of the local player (ADS_Config.HUD).
-- The inventory has a lower zone of its own (ADS_InventoryPage).
ADS_InGameMenuFrame = ADS_InGameMenuFrame or {}

local M = ADS_InGameMenuFrame

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.MOD_DIR = g_currentModDirectory
M.PAGE_NAME = "pageADSFleet"
M.REFRESH_INTERVAL_MS = 1000
M.SCREEN_EDGE_SLIDER_MARGIN_X = 0
M.PLAN_REFRESH_INTERVAL_MS = 5000
M.WEAK_SPOT_COUNT = 4
M.PLAN_VISIBLE_ROWS = 6
M.TABLE_VISIBLE_ROWS = 10 -- Rows above the totals band.
M.TABLE_EXTRA_ROWS = 7 -- More rows in the place of the hidden fleet zone.

M.SUB_CATEGORY = {
    ACTIVE = 1,
    INVENTORY = 2,
    SETTINGS = 3,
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

-- Width of the meters in the table and the room for the name and the state of a
-- weak spot, in reference pixels.
local ROW_METER_WIDTH, WEAK_TEXT_WIDTH = 100, 274

-- Heights of the table parts that grow without the zone below, and of a row with
-- its spacing, in reference pixels (guiProfiles.xml).
local TABLE_HEIGHTS = {activeTableContainer = 484, activeTableFrame = 486, activeTableSurface = 482, vehicleList = 399}
local INVENTORY_TABLE_HEIGHTS = {inventoryTableContainer = 484, invTableArea = 484, invTableFrame = 414,
    invTableSurface = 410, invToolsList = 317, invConsumablesList = 317, invPartsList = 317}
local TABLE_ROW_STEP = 40

-- Progress of the orders, as their heading (ads_menuFleetSectionTitleService).
local SERVICE_COLOR = {0.40, 0.58, 0.85, 1}

local TEXT_MAIN = {0.8513, 0.8513, 0.8513, 1}
local TEXT_MUTED = {0.527, 0.527, 0.497, 1}
local TEXT_EMPTY = {0.16, 0.16, 0.155, 1}
local HEADER_COLOR = {0.584, 0.584, 0.552, 1}
local VEHICLE_ICON_COLOR = {0.76, 0.76, 0.73, 1}

local FLEET_BUTTON_ICONS = {
    fleetSpecsIcon = "images/icons/service/radial/vehicle.dds",
    fleetPartsIcon = "images/icons/service/radial/parts.dds",
    fleetMapIcon = "images/icons/workshop/fleet_map.dds",
    fleetEvacuateIcon = "images/icons/service/radial/evacuation.dds",
    fleetNoProblemsIcon = "images/icons/workshop/fleet_no_problems.dds"
}

-- Small drawings of the works that fix a weak spot.
local WORK_ICON_DIR = "images/icons/workshop/summary/"
local WORK_ICONS = {
    repairComponent = "workshop_visit_repair.dds",
    replaceComponent = "workshop_work_replace.dds",
    replaceConsumable = "workshop_work_replace.dds",
    replaceFluid = "workshop_work_replace_fluid.dds",
    topUpFluid = "workshop_work_top_up.dds",
    lubricate = "workshop_work_lubricate.dds"
}

local HIDE_DETAILS_ICON = "images/icons/workshop/fleet_details_hide.dds"
local SHOW_DETAILS_ICON = "images/icons/workshop/fleet_details_show.dds"
local EXCLUDE_ICON = "images/icons/workshop/fleet_exclude.dds"
local INCLUDE_ICON = "images/icons/workshop/fleet_include.dds"

local M_mt = Class(M, TabbedMenuFrameElement)

-- The restrained condition colors of the maintenance log and the workshop.
local function getLevelColor(value)
    return {ADS_MaintenanceLogDialog.getBarColor(value, false)}
end

-- Red for now, orange for soon; what can wait stays plain.
local function getUrgencyColor(urgency)
    if urgency == ADS_Maintenance.PLAN_URGENCY.NOW then
        return getLevelColor(0)
    elseif urgency == ADS_Maintenance.PLAN_URGENCY.ATTENTION then
        return getLevelColor(0.3)
    end
    return TEXT_MAIN
end

local function setFill(element, color)
    local fill = {color[1], color[2], color[3], color[4] or 1}
    element.color, element.colorDisabled, element.colorFocused = fill, fill, fill
    element.colorHighlighted, element.colorSelected, element.colorPressed = fill, fill, fill
end

-- A rough reading fills whole fifths only, so the meter never tells more than
-- the word above it.
local function getMeterShare(value, isExact)
    value = math.clamp(value, 0, 1)
    return isExact and value or math.clamp(math.floor(value * 5) + 1, 1, 5) / 5
end

local function setMeter(fill, share, width, color)
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    fill:setVisible(share > 0)
    fill:setSize(math.max(width * share, 3) * pixel[1], nil)
    setFill(fill, color)
end

-- A value keeps its color on the selected list row as well.
local function setCellColor(element, color)
    element:setTextColor(unpack(color))
    element:setTextSelectedColor(unpack(color))
end

-- A value stands above its meter; without one it returns to the row center.
local function alignMeterText(element, hasMeter)
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    element:setPosition(element.position[1], (hasMeter and 13 or 8.5) * pixel[2])
end

local function setCell(element, text)
    if element == nil then return end
    element:setText(text or "")
    element:setTextColor(unpack(text == "-" and TEXT_EMPTY or TEXT_MAIN))
end

-- ==========================================================
--                         HELPERS
-- ==========================================================

-- ----------------------------------------------------------
--                         GENERAL
-- ----------------------------------------------------------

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

-- Green until the service comes near, then orange, red once it is overdue.
local function getIntervalColor(elapsedHours, intervalHours)
    if intervalHours <= 0 or elapsedHours / intervalHours < ADS_Config.MAINTENANCE.SERVICE_INTERVAL_WARNING_FRACTION then
        return getLevelColor(1)
    end
    return getLevelColor(elapsedHours > intervalHours and 0 or 0.3)
end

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
        age = string.format("%d %s", vehicle.age or 0, g_i18n:getText("ads_ws_age_unit")),
        ageValue = vehicle.age or 0,
        workingHours = formatVehicleOperatingHours(vehicle),
        workingHoursValue = operatingHours,
        serviceInterval = hasServiceInterval and ADS_Utils.formatServiceInterval(vehicle) or nil,
        serviceIntervalValue = intervalHours > 0 and elapsedHours / intervalHours or 0,
        serviceIntervalColor = hasServiceInterval and getIntervalColor(elapsedHours, intervalHours) or nil,
        condition = ADS_Utils.formatCondition(conditionValue, isCompleteInspection),
        conditionValue = conditionValue or -1,
        conditionShare = conditionValue ~= nil and getMeterShare(conditionValue, isCompleteInspection) or nil,
        isConditionExact = isCompleteInspection == true,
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

-- The fleet in one row, shaped like the rows it sums up: averages for the age,
-- the hours, the interval and the condition, totals for the money. A rough
-- inspection counts with the middle of its level, not with the hidden value.
local function buildTotalsRow(rows)
    local sums = {age = 0, hours = 0, elapsed = 0, interval = 0, intervals = 0, condition = 0,
        conditions = 0, measured = 0, cost = 0, leasing = 0, price = 0}
    for _, row in ipairs(rows) do
        sums.age = sums.age + row.ageValue
        sums.hours = sums.hours + row.workingHoursValue
        if row.serviceInterval ~= nil then
            local elapsedHours, intervalHours = ADS_Utils.getServiceIntervalDisplayHours(row.vehicle)
            sums.intervals = sums.intervals + 1
            sums.elapsed, sums.interval = sums.elapsed + elapsedHours, sums.interval + intervalHours
        end
        if row.conditionShare ~= nil then
            sums.conditions = sums.conditions + 1
            sums.condition = sums.condition + (row.isConditionExact and row.conditionValue or row.conditionShare - 0.1)
            if row.isConditionExact then sums.measured = sums.measured + 1 end
        end
        sums.cost = sums.cost + math.max(row.costValue, 0)
        sums.leasing = sums.leasing + row.leasingPriceValue
        sums.price = sums.price + row.priceValue
    end
    local count = math.max(#rows, 1)
    local condition = "-"
    if sums.conditions > 0 then
        condition = ADS_Utils.formatCondition(sums.condition / sums.conditions, sums.measured > 0)
        if sums.measured > 0 and sums.measured < sums.conditions then condition = "~" .. condition end
    end
    local function formatTotal(value) return value > 0 and g_i18n:formatMoney(value, 0, true) or "-" end
    return {
        age = string.format("%d %s", math.floor(sums.age / count + 0.5), g_i18n:getText("ads_ws_age_unit")),
        workingHours = string.format("%.1f %s", sums.hours / count, g_i18n:getText("ads_ws_hours_unit")),
        serviceInterval = sums.intervals > 0 and ADS_Utils.formatOperatingHours(
            sums.elapsed / sums.intervals, sums.interval / sums.intervals) or "-",
        condition = condition,
        cost = formatTotal(sums.cost),
        leasingPrice = formatTotal(sums.leasing),
        price = formatTotal(sums.price)
    }
end

-- A broken machine stands still but is not in a workshop yet.
local function isInService(vehicle)
    local spec, status = ADS_Maintenance.getVehicleSpec(vehicle), AdvancedDamageSystem.STATUS
    local state = spec ~= nil and spec.currentState or nil
    return state == status.INSPECTION or state == status.MAINTENANCE or state == status.REPAIR
end

local function buildServiceRow(vehicle)
    local baseRow = buildVehicleRow(vehicle)
    local spec = ADS_Maintenance.getVehicleSpec(vehicle)
    local currentState = spec ~= nil and spec.currentState or nil
    local finishTime, daysToAdd = vehicle:getServiceFinishTime()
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
    baseRow.remainingTime = ADS_Utils.formatDuration(ADS_Maintenance.getServiceRemainingHours(vehicle))
    if workOrder ~= nil and workOrder.hold ~= nil then
        baseRow.finishTime = ADS_Workshop.formatHoldStatus(workOrder.hold)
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
    local totalTime = spec ~= nil and tonumber(spec.pendingProgressTotalTime) or 0
    baseRow.progress = totalTime > 0
        and math.clamp((tonumber(spec.pendingProgressElapsedTime) or 0) / totalTime, 0, 1) or 0
    baseRow.isInService = true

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
        age = string.format("%d %s", vehicle.age or 0, g_i18n:getText("ads_ws_age_unit")),
        ageValue = vehicle.age or 0,
        workingHours = formatVehicleOperatingHours(vehicle),
        workingHoursValue = operatingHours,
        condition = string.format("%s%%", g_i18n:formatNumber(conditionValue * 100, 0)),
        conditionValue = conditionValue,
        conditionShare = conditionValue,
        isConditionExact = true,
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

local function restoreListSelection(list, groups, selectedVehicleId)
    if list == nil then
        return 1, 1
    end

    list:reloadData()
    if #groups == 0 then
        return 1, 1
    end

    local selectedSection, selectedIndex = 1, 1
    if selectedVehicleId ~= nil then
        for section, group in ipairs(groups) do
            for index, row in ipairs(group.rows) do
                if row.vehicle ~= nil and row.vehicle.uniqueId == selectedVehicleId then
                    selectedSection, selectedIndex = section, index
                    break
                end
            end
        end
    end

    list:setSelectedItem(selectedSection, selectedIndex, false, false)
    return selectedSection, selectedIndex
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
    self.otherRows = {}
    self.fleetGroups = {}
    self.refreshTimerMs = 0
    self.selectedVehicleId = nil
    self.selectedSection = 1
    self.selectedRowIndex = 1
    self.subCategoryState = M.SUB_CATEGORY.ACTIVE
    self.sortColumn = M.SORT_COLUMN.VEHICLE
    self.sortingAsc = true
    -- Confirmed plan, weak spots and facts per vehicle, see updateServicePlans.
    self.planByVehicle = setmetatable({}, {__mode = "k"})
    self.planQueue = {}
    self.planRows = {}
    self.planTimerMs = 0

    return self
end

-- ==========================================================
--                         INITIALIZATION
-- ==========================================================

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
        self.subCategoryPaging:setTexts({"1", "2", "3"})
        self.subCategoryPaging:setState(self.subCategoryState, false)
    end

    if self.subCategoryBox ~= nil then
        self.subCategoryBox:invalidateLayout()
    end

    if self.vehicleList ~= nil then
        self.vehicleList:setDataSource(self)
        self.vehicleList:setDelegate(self)
    end
    if self.fleetPlanList ~= nil then
        self.fleetPlanList:setDataSource(self)
        self.fleetPlanList:setDelegate(self)
    end
    for id, filename in pairs(FLEET_BUTTON_ICONS) do
        if self[id] ~= nil then self[id]:setImageFilename(M.MOD_DIR .. filename) end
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
        if self.isPageOpen then ADS_InventoryPage.updateElectricity(self) end
    end

    self:updateEmptyStates()
    self:updateDetailsForCurrentSection()
    self:updateDetailBoxVisibility()
    self:updateActionButtons()
    self:setMenuButtonInfoDirty()
end

function M:updateDetailBoxVisibility()
    if self.invZone ~= nil then
        self.invZone:setVisible(self:getCurrentSubCategory() == M.SUB_CATEGORY.INVENTORY
            and not ADS_Config.HUD.HIDE_INVENTORY_DETAILS
            and ADS_InventoryPage ~= nil and ADS_InventoryPage.hasItems(self))
    end
    if self.fleetZone ~= nil then
        local state = self:getCurrentSubCategory()
        self.fleetZone:setVisible(not ADS_Config.HUD.HIDE_FLEET_DETAILS
            and state ~= M.SUB_CATEGORY.SETTINGS and state ~= M.SUB_CATEGORY.INVENTORY
            and (#self.rows > 0 or self.selectedVehicleId ~= nil))
        if self.fleetVehiclePanel ~= nil then
            self.fleetVehiclePanel:setVisible(self.selectedVehicleId ~= nil)
            self.fleetCardEmptyText:setVisible(self.selectedVehicleId == nil)
        end
    end
end

-- Each table takes the place of its hidden zone.
function M:updateFleetDetailsLayout()
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    local function apply(heights, isHidden, text, icon)
        local extra = isHidden and M.TABLE_EXTRA_ROWS * TABLE_ROW_STEP or 0
        for id, height in pairs(heights) do
            self[id]:setSize(nil, (height + extra) * pixel[2])
        end
        text:setText(g_i18n:getText(isHidden and "ads_fleet_details_show" or "ads_fleet_details_hide"))
        icon:setImageFilename(M.MOD_DIR .. (isHidden and SHOW_DETAILS_ICON or HIDE_DETAILS_ICON))
    end
    if self.activeTableContainer ~= nil then
        apply(TABLE_HEIGHTS, ADS_Config.HUD.HIDE_FLEET_DETAILS, self.fleetDetailsText, self.fleetDetailsIcon)
    end
    if self.inventoryTableContainer ~= nil then
        apply(INVENTORY_TABLE_HEIGHTS, ADS_Config.HUD.HIDE_INVENTORY_DETAILS, self.invDetailsText, self.invDetailsIcon)
    end
end

function M:onClickFleetDetails(_element)
    ADS_Config.HUD.HIDE_FLEET_DETAILS = not ADS_Config.HUD.HIDE_FLEET_DETAILS
    ADS_Config.saveHudSettings()
    self:updateFleetDetailsLayout()
    -- The plan rested while it was hidden.
    self.planTimerMs = 0
    self:reloadRows()
    self:updateScreenEdgeSliders()
end

function M:updateScreenEdgeSliders()
    local sliderBoxes = {
        self.activeTableSliderBox,
        self.invToolsSliderBox,
        self.invConsumablesSliderBox,
        self.invPartsSliderBox,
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
    self:updateFleetDetailsLayout()
    self:updateScreenEdgeSliders()

    self:updateDetailBoxVisibility()
    if self.itemDetailsMap ~= nil and g_currentMission ~= nil and g_currentMission.hud ~= nil then
        self.itemDetailsMap:setIngameMap(g_currentMission.hud:getIngameMap())
    end

    M:superClass().onFrameOpen(self)
    self.isPageOpen = true
    self.refreshTimerMs = 0
    self.planQueue = {}
    self.planTimerMs = 0
    self:updateBalanceDisplay()
    self:reloadRows()
    self:updateScreenEdgeSliders()
end

function M:onFrameClose()
    self.isPageOpen = false
    if self.vehicleList ~= nil then
        self.vehicleList.selectedSectionIndex = 1
        self.vehicleList.selectedIndex = 1
    end
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onFrameClose(self)
    end
    if ADS_SettingsPage ~= nil then
        ADS_SettingsPage:onFrameClose()
        ADS_SettingsPage.embeddedPage = nil
    end
    M:superClass().onFrameClose(self)
end

function M:mouseEvent(x, y, isDown, isUp, button, eventUsed)
    if self.isPageOpen and not eventUsed and self:getCurrentSubCategory() == M.SUB_CATEGORY.SETTINGS then
        ADS_SettingsPage.settingsPointer(self, x, y)
    end
    return M:superClass().mouseEvent(self, x, y, isDown, isUp, button, eventUsed)
end

function M:update(dt)
    M:superClass().update(self, dt)
    self:updateScreenEdgeSliders()

    local state = self:getCurrentSubCategory()
    if state == M.SUB_CATEGORY.SETTINGS then
        ADS_SettingsPage.updateHelp(self, dt)
        return
    end

    self.refreshTimerMs = self.refreshTimerMs - dt
    if self.refreshTimerMs <= 0 then
        self.refreshTimerMs = M.REFRESH_INTERVAL_MS
        self:reloadRows()
        if self.isPageOpen and state == M.SUB_CATEGORY.INVENTORY and ADS_InventoryPage ~= nil then
            ADS_InventoryPage.updateElectricity(self)
        end
    end
    if state ~= M.SUB_CATEGORY.INVENTORY and not ADS_Config.HUD.HIDE_FLEET_DETAILS then
        self:updateServicePlans(dt)
    end
end

-- ==========================================================
--                         SELECTION AND ACTION BUTTONS
-- ==========================================================

-- Splits the rows into the groups of the table. Empty groups are left out. The
-- operating machines need a heading only below those in service.
function M:updateFleetGroups()
    local inService, operating = {}, {}
    for _, row in ipairs(self.rows) do
        table.insert(row.isInService and inService or operating, row)
    end
    self.fleetGroups = {}
    local function addGroup(rows, titleKey, isService)
        if #rows > 0 then
            table.insert(self.fleetGroups, {rows = rows, titleKey = titleKey, isService = isService})
        end
    end
    addGroup(inService, "ads_ingame_menu_section_service", true)
    addGroup(operating, #inService > 0 and "ads_ingame_menu_section_operating" or nil)
    addGroup(self.otherRows, "ads_ingame_menu_section_other")
end

function M:getFleetRow(section, index)
    local group = self.fleetGroups[section]
    return group ~= nil and group.rows[index] or nil
end

function M:getSelectedVehicle()
    if self:getCurrentSubCategory() ~= M.SUB_CATEGORY.ACTIVE then
        return nil
    end
    local row = self:getFleetRow(self.selectedSection, self.selectedRowIndex)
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

    local vehicle = self:getSelectedVehicle()
    local hasVehicle = vehicle ~= nil
    local isLeased = hasVehicle and vehicle.propertyState == 3
    local canEnterVehicle = hasVehicle and vehicle.getIsEnterableFromMenu ~= nil and vehicle:getIsEnterableFromMenu()

    if self.enterVehicleButtonInfo ~= nil then
        self.enterVehicleButtonInfo.disabled = not canEnterVehicle
    end

    if self.sellVehicleButtonInfo ~= nil then
        self.sellVehicleButtonInfo.disabled = not hasVehicle or isInService(vehicle)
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

function M:updateDetailsPanel(vehicle)
    self:updateDetailBoxVisibility()
    self:updatePlanSelection(vehicle)
    if vehicle ~= nil and not ADS_Config.HUD.HIDE_FLEET_DETAILS then
        self:updateFleetCard(vehicle)
    end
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

    local row = self:getFleetRow(self.selectedSection, self.selectedRowIndex)
    if row ~= nil and row.vehicle ~= nil then
        self.selectedVehicleId = row.vehicle.uniqueId
        self:updateDetailsPanel(row.vehicle)
    else
        self.selectedVehicleId = nil
        self:updateDetailsPanel(nil)
    end
end

-- The band below the rows sums up the whole table, every group of vehicles, not
-- only its visible part.
function M:updateFleetTotals()
    if self.activeTableFooter == nil then return end
    local allRows, headings = {}, 0
    for _, group in ipairs(self.fleetGroups) do
        if group.titleKey ~= nil then headings = headings + 1 end
        for _, row in ipairs(group.rows) do
            allRows[#allRows + 1] = row
        end
    end
    -- Rows that reach the band already separate it from the table. A heading
    -- takes the height of a row.
    local visibleRows = M.TABLE_VISIBLE_ROWS + (ADS_Config.HUD.HIDE_FLEET_DETAILS and M.TABLE_EXTRA_ROWS or 0)
    self.fleetTotalsDivider:setVisible(#allRows + headings < visibleRows)
    local totals = buildTotalsRow(allRows)
    self.fleetTotalsTitle:setText(string.format("%s: %d", g_i18n:getText("ads_fleet_totals"), #allRows))
    setCell(self.fleetTotalAge, totals.age)
    setCell(self.fleetTotalHours, totals.workingHours)
    setCell(self.fleetTotalInterval, totals.serviceInterval)
    setCell(self.fleetTotalCondition, totals.condition)
    setCell(self.fleetTotalCost, totals.cost)
    setCell(self.fleetTotalLeasing, totals.leasingPrice)
    setCell(self.fleetTotalPrice, totals.price)
end

function M:updateEmptyStates()
    local activeHasItems = #self.fleetGroups > 0

    -- An empty table is only its message: no frame around nothing.
    if self.activeTableFrame ~= nil then
        self.activeTableFrame:setVisible(activeHasItems)
    end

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
end

-- ==========================================================
--                         FLEET ZONE
-- ==========================================================

-- The procedures of a plan entry: several for a workshop visit, none for a reminder.
local function getEntryWorks(entry)
    return entry.works or entry.procedure ~= nil and {entry} or {}
end

-- Everything the zone shows about one vehicle, from confirmed data only.
local function buildVehiclePlan(vehicle, inventory)
    local report = ADS_Maintenance.getConfirmedData(vehicle)
    local entries = {}
    if not isInService(vehicle) then
        entries = ADS_Maintenance.getServicePlan(vehicle, report)
    end
    for _, entry in ipairs(entries) do
        for _, work in ipairs(getEntryWorks(entry)) do
            if ADS_PlayerWorkshop ~= nil then
                work.isSupplied = ADS_PlayerWorkshop.isProcedureSupplied(vehicle, work.procedure, inventory)
            end
        end
    end
    -- A spot that is already planned shows the planned work, so the card and the
    -- plan never name two prices for one part.
    local plannedWorks = {}
    for _, entry in ipairs(entries) do
        for _, work in ipairs(getEntryWorks(entry)) do
            if work.targetId ~= nil then plannedWorks[work.targetId] = work end
        end
    end
    local weakSpots = ADS_Maintenance.getWeakSpots(vehicle, report, M.WEAK_SPOT_COUNT)
    for _, spot in ipairs(weakSpots) do spot.plannedWork = plannedWorks[spot.targetId] end
    return {
        entries = entries,
        weakSpots = weakSpots,
        hasData = report.hasData
    }
end

local function getFarmInventory()
    local mission = g_currentMission
    if mission == nil or ADS_PlayerWorkshop == nil then
        return {boxes = {}, stock = {}}
    end
    return ADS_PlayerWorkshop.scanFarmParts(mission:getFarmId())
end

local function formatHours(hours)
    return string.format("%.1f", math.abs(hours) * ADS_Utils.getServiceIntervalDisplayScale())
end

-- The green warranty badge stands in the place of a price, up to its right edge.
local function setWarrantyBadge(badge, text, isCovered, rightX, y)
    if not isCovered then
        badge:setVisible(false)
        text:setVisible(false)
        return
    end
    local label, color = g_i18n:getText("ads_ws_badge_part_warranty"), ADS_Utils.VALUE_BADGE_COLORS.ideal
    local applied, width = ADS_Utils.applyValueBadge(badge, text, label, color, 0, y, 16)
    if applied then ADS_Utils.applyValueBadge(badge, text, label, color, rightX - width, y, 16) end
end

-- Estimates are rounded to tens: a repair price may still change with the damage.
local function formatEstimate(price)
    return "~" .. g_i18n:formatMoney(math.floor(price / 10 + 0.5) * 10, 0, true)
end

local PLAN_WHEN_KEYS = {"ads_fleet_when_planned", "ads_fleet_when_soon", "ads_fleet_when_now"}

local function getPlanWorkRow(vehicle, work)
    return ADS_MaintenanceLogDialog.buildWorkRow(vehicle,
        {procedureType = work.procedure.type, targetId = work.targetId})
end

-- "Engine oil, Filters: 2, Lubrication: 3": filters and greased points are
-- only counted when there are several of them.
local function getVisitText(vehicle, works)
    local names, counted = {}, {filter = {}, lubrication = {}}
    for _, work in ipairs(works) do
        local row = getPlanWorkRow(vehicle, work)
        local group = counted[ADS_Consumables.getConsumableKind(work.targetId)] or names
        group[#group + 1] = row ~= nil and row.name or work.targetId
    end
    for _, group in ipairs({{counted.filter, "ads_fleet_visit_filters"}, {counted.lubrication, "ads_fleet_visit_lubrication"}}) do
        local count = #group[1]
        if count > 0 then
            names[#names + 1] = count == 1 and group[1][1] or string.format(g_i18n:getText(group[2]), count)
        end
    end
    return table.concat(names, ", ")
end

local function buildPlanRow(vehicle, entry)
    local kinds = ADS_Maintenance.PLAN_KINDS
    local row = {
        vehicle = vehicle,
        vehicleName = vehicle:getFullName() or "",
        urgency = entry.urgency,
        action = "",
        when = g_i18n:getText(PLAN_WHEN_KEYS[entry.urgency]),
        priceValue = tonumber(entry.price),
        isCovered = entry.isCovered == true
    }
    if entry.kind == kinds.SERVICE then
        row.work = #entry.works > 0 and getVisitText(vehicle, entry.works) or g_i18n:getText("ads_fleet_work_service")
        row.action = g_i18n:getText("ads_log_type_maintenance")
        if entry.hours ~= nil then
            row.when = string.format(g_i18n:getText(entry.hours < 0 and "ads_fleet_when_overdue"
                or "ads_fleet_when_hours"), formatHours(entry.hours))
        end
    elseif entry.kind == kinds.INSPECTION then
        row.work = g_i18n:getText(entry.neverInspected and "ads_fleet_work_first_inspection"
            or "ads_fleet_work_inspection")
        row.action = g_i18n:getText("ads_log_type_inspection")
    elseif entry.kind == kinds.WARRANTY then
        row.work = g_i18n:getText("ads_fleet_work_warranty")
        row.when = string.format(g_i18n:getText("ads_fleet_when_warranty"),
            string.format("%.1f", entry.months), formatHours(entry.hours))
    else
        local work = getPlanWorkRow(vehicle, entry)
        row.work = work ~= nil and work.name or entry.targetId
        row.action = work ~= nil and work.workType or ""
    end
    if row.priceValue == nil then
        row.price = "-"
    else
        row.price = row.priceValue > 0 and formatEstimate(row.priceValue) or g_i18n:getText("ads_fleet_free")
    end
    local works, suppliedWorks = getEntryWorks(entry), 0
    for _, work in ipairs(works) do
        if work.isSupplied then suppliedWorks = suppliedWorks + 1 end
    end
    if #works > 0 and works[1].isSupplied ~= nil then
        row.isMissingParts = suppliedWorks < #works
        if #works > 1 and row.isMissingParts and suppliedWorks > 0 then
            row.parts = string.format("%d / %d", suppliedWorks, #works)
        else
            row.parts = g_i18n:getText(row.isMissingParts and "ads_fleet_parts_missing" or "ads_fleet_parts_in_stock")
        end
    end
    return row
end

--- Recalculates one vehicle per frame; the list changes once the whole fleet
--- is done, so its rows do not jump around in between.
function M:updateServicePlans(dt)
    if self.fleetPlanList == nil then return end
    if #self.planQueue == 0 then
        self.planTimerMs = self.planTimerMs - dt
        if self.planTimerMs > 0 then return end
        self.planTimerMs = M.PLAN_REFRESH_INTERVAL_MS
        self.planInventory = getFarmInventory()
        for _, row in ipairs(self.rows) do
            self.planQueue[#self.planQueue + 1] = row.vehicle
        end
    end
    local vehicle = table.remove(self.planQueue)
    if vehicle ~= nil and not vehicle.isDeleted then
        self.planByVehicle[vehicle] = buildVehiclePlan(vehicle, self.planInventory)
    end
    if #self.planQueue == 0 then
        self:rebuildPlanRows()
    end
end

function M:rebuildPlanRows()
    local rows, total = {}, 0
    for _, fleetRow in ipairs(self.rows) do
        local vehicle = fleetRow.vehicle
        if not vehicle.isDeleted then
            local plan = self.planByVehicle[vehicle]
            for _, entry in ipairs(plan ~= nil and plan.entries or {}) do
                local row = buildPlanRow(vehicle, entry)
                rows[#rows + 1] = row
                row.order = #rows
                total = total + (row.priceValue or 0)
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.urgency ~= b.urgency then return a.urgency > b.urgency end
        if a.vehicleName ~= b.vehicleName then return a.vehicleName < b.vehicleName end
        return a.order < b.order
    end)
    self.planRows = rows
    self.fleetPlanList:reloadData()
    self.fleetPlanList:setVisible(#rows > 0)
    self.fleetPlanSliderBox:setVisible(#rows > M.PLAN_VISIBLE_ROWS)
    self.fleetPlanEmptyText:setVisible(#rows == 0)
    -- The caption stands in front of the amount, however wide it is.
    local caption, amount = self.fleetPlanTotalLabel, self.fleetPlanTotal
    amount:setText(#rows > 0 and formatEstimate(total) or "")
    caption:setText(#rows > 0 and string.format(g_i18n:getText("ads_fleet_plan_total"), "") or "")
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    caption:setPosition(amount.position[1] + amount.size[1] - amount:getTextWidth()
        - caption.size[1] - 6 * pixel[1], caption.position[2])
end

-- Works of the selected machine stand out in the plan.
function M:updatePlanSelection(vehicle)
    if self.planSelectedVehicle == vehicle or self.fleetPlanList == nil then return end
    self.planSelectedVehicle = vehicle
    self.fleetPlanList:reloadData()
end

function M:populatePlanCell(row, cell)
    local isOwn = row.vehicle == self.planSelectedVehicle
    cell:getAttribute("ownSurface"):setVisible(isOwn)
    cell:getAttribute("planVehicleText"):setText(row.vehicleName)
    cell:getAttribute("planWorkText"):setText(row.work)
    cell:getAttribute("planActionText"):setText(row.action)
    local when = cell:getAttribute("planWhenText")
    when:setText(row.when)
    setCellColor(when, getUrgencyColor(row.urgency))
    local parts = cell:getAttribute("planPartsText")
    parts:setText(row.parts or "-")
    setCellColor(parts, row.parts == nil and TEXT_EMPTY or TEXT_MAIN)
    cell:getAttribute("planPriceText"):setText(row.isCovered and "" or row.price)
    setWarrantyBadge(cell:getAttribute("planWarranty"), cell:getAttribute("planWarrantyText"), row.isCovered, 852, 10)
end

function M:updateFleetCard(vehicle)
    if self.fleetVehiclePanel == nil then return end
    local isManaged = ADS_Maintenance.getVehicleSpec(vehicle) ~= nil and not vehicle:getIsADSExcluded()
    if isManaged and self.planByVehicle[vehicle] == nil then
        self.planByVehicle[vehicle] = buildVehiclePlan(vehicle, getFarmInventory())
    end
    local plan = isManaged and self.planByVehicle[vehicle] or nil

    if self.fleetPhotoVehicle ~= vehicle then
        self.fleetPhotoVehicle = vehicle
        local storeItem = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
        self.fleetPhoto:setImageFilename(storeItem ~= nil and storeItem.imageFilename or vehicle:getImageFilename())
        -- Shop pictures leave room above the machine, not below it. V counts from
        -- the bottom edge, and the cut-out has the proportions of the element.
        self.fleetPhoto:setImageUVs(GuiOverlay.STATE_NORMAL, 0.09, 0, 0.09, 0.79, 0.95, 0, 0.95, 0.79)
    end
    self.fleetName:setText(vehicle:getFullName() or "")
    self:updateFleetInvestment(vehicle, plan)
    self:updateWeakSpots(vehicle, plan)

    self.fleetSpecsButton:setDisabled(ADS_Maintenance.getVehicleSpec(vehicle) == nil)
    local actions = M.getVehicleActionStates(vehicle)
    self.fleetPartsButton:setDisabled(not actions.canOrderParts)
    self.fleetEvacuateButton:setDisabled(not actions.canEvacuate)
    self.fleetMapButton:setDisabled(not actions.canShowOnMap)
end

-- The dealer price of everything the plan holds for the machine. An order that
-- waits for materials says what is missing.
function M:updateFleetInvestment(vehicle, plan)
    local value, shortage = "-", nil
    if isInService(vehicle) then
        local spec = ADS_Maintenance.getVehicleSpec(vehicle)
        if spec ~= nil and spec.workOrder ~= nil and spec.workOrder.hold ~= nil then
            shortage = select(2, ADS_Workshop.formatHoldStatus(spec.workOrder.hold))
        end
    elseif plan ~= nil then
        local works, price = 0, 0
        for _, entry in ipairs(plan.entries) do
            if entry.kind ~= ADS_Maintenance.PLAN_KINDS.WARRANTY then
                works, price = works + 1, price + (tonumber(entry.price) or 0)
            end
        end
        value = works == 0 and g_i18n:getText("ads_fleet_fact_none")
            or price > 0 and formatEstimate(price) or g_i18n:getText("ads_fleet_free")
    end
    self.fleetInvestValue:setText(value)
    self.fleetInvestValue:setTextColor(unpack(value == "-" and TEXT_EMPTY or TEXT_MAIN))
    self.fleetHoldText:setText(shortage or "")
end

local function getWeakSpotText(spot)
    if spot.hasFault then
        return g_i18n:getText("ads_fleet_weak_fault")
    elseif spot.levelKey ~= nil then
        return g_i18n:getText(spot.levelKey)
    elseif spot.recommendation ~= nil then
        return g_i18n:getText(spot.recommendation == "critical" and "ads_spec_state_required"
            or "ads_fleet_weak_attention")
    elseif spot.isLoad and spot.isExact then
        return string.format(g_i18n:getText("ads_fleet_weak_load"), math.floor((1 - spot.value) * 100 + 0.5))
    end
    return ADS_Utils.formatCondition(spot.value, spot.isExact)
end

function M:updateWeakSpotPrice(index, spot)
    local planned = spot.plannedWork
    local offer = spot.offers ~= nil and spot.offers[1] or nil
    if planned ~= nil and planned.price ~= nil then
        offer = {procedureType = planned.procedure.type, price = planned.price, isCovered = planned.isCovered}
    end
    local isCovered = offer ~= nil and offer.isCovered == true
    local price, icon = self["fleetWeakPrice" .. index], self["fleetWeakWorkIcon" .. index]
    local iconFile = offer ~= nil and WORK_ICONS[offer.procedureType] or nil
    price:setVisible(not isCovered)
    icon:setVisible(not isCovered and iconFile ~= nil)
    setWarrantyBadge(self["fleetWeakWarranty" .. index], self["fleetWeakWarrantyText" .. index], isCovered, 428, 16)
    if isCovered then return end
    price:setText(offer == nil and "-" or offer.price > 0 and formatEstimate(offer.price)
        or g_i18n:getText("ads_fleet_free"))
    price:setTextColor(unpack(planned ~= nil and TEXT_MAIN or TEXT_MUTED))
    if iconFile ~= nil then icon:setImageFilename(M.MOD_DIR .. WORK_ICON_DIR .. iconFile) end
end

-- The drawings of the works form a column right in front of the widest price.
function M:alignWeakSpotWorkIcons(count)
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    local width = 0
    for index = 1, count do
        if self["fleetWeakWorkIcon" .. index].visible then
            width = math.max(width, self["fleetWeakPrice" .. index]:getTextWidth())
        end
    end
    local x = math.max(428 * pixel[1] - width - 23 * pixel[1], 330 * pixel[1])
    for index = 1, count do
        local icon = self["fleetWeakWorkIcon" .. index]
        icon:setPosition(x, icon.position[2])
    end
end

-- A line per spot: its state and the dealer price of one work with its drawing.
-- That is the work of the plan; a spot that can wait has a muted price, which is
-- not part of the investment: the repair or, when the part cannot be repaired,
-- the replacement.
function M:updateWeakSpots(vehicle, plan)
    local spots = plan ~= nil and plan.weakSpots or {}
    local pixel = GuiUtils.getNormalizedScreenValues("1px 1px")
    for index = 1, M.WEAK_SPOT_COUNT do
        local spot = spots[index]
        self["fleetWeakRow" .. index]:setVisible(spot ~= nil)
        if spot ~= nil then
            local work = ADS_MaintenanceLogDialog.buildWorkRow(vehicle, spot)
            local name, value = self["fleetWeakName" .. index], self["fleetWeakValue" .. index]
            value:setText(getWeakSpotText(spot))
            -- A broken part is red: there is no wear to measure.
            value:setTextColor(unpack(getLevelColor(spot.hasFault and 0 or spot.value)))
            -- The name takes the room that the state leaves.
            name:setSize(math.max(WEAK_TEXT_WIDTH * pixel[1] - value:getTextWidth() - 12 * pixel[1], 0), nil)
            name:setText(work ~= nil and work.name or spot.targetId)
            if work ~= nil then self["fleetWeakIcon" .. index]:setImageFilename(work.icon) end
            self:updateWeakSpotPrice(index, spot)
        end
    end
    self:alignWeakSpotWorkIcons(math.min(#spots, M.WEAK_SPOT_COUNT))
    -- Without spots a check mark or the reason stands in the middle of the block.
    local isHealthy = #spots == 0 and plan ~= nil and plan.hasData
    self.fleetWeakTitle:setVisible(#spots > 0)
    self.fleetNoProblemsBox:setVisible(isHealthy)
    self.fleetWeakEmptyText:setVisible(#spots == 0 and not isHealthy)
    self.fleetWeakEmptyText:setText(g_i18n:getText(plan == nil and "ads_fleet_weak_not_managed" or "ads_fleet_weak_unknown"))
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
    local function isBefore(a, b)
        local va = self:getSortValue(a)
        local vb = self:getSortValue(b)

        if va == vb then
            return safeLower(a.vehicleName) < safeLower(b.vehicleName)
        end

        if self.sortingAsc then
            return va < vb
        end
        return va > vb
    end
    table.sort(self.rows, isBefore)
    table.sort(self.otherRows, isBefore)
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
    for _, column in pairs(M.SORT_COLUMN) do
        local button = self.activeTableHeader:getDescendantByName("sort_" .. column)
        if button ~= nil then
            button:setTextColor(unpack(column == self.sortColumn
                and ADS_Utils.COLOR_WORKSHOP_POSITIVE or HEADER_COLOR))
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
    self.otherRows = {}
    local mission = g_currentMission
    local currentFarmId = mission ~= nil and mission:getFarmId() or FarmManager.SPECTATOR_FARM_ID

    self:updateBalanceDisplay()

    local function addFleetVehicle(vehicle)
        table.insert(self.rows, isInService(vehicle) and buildServiceRow(vehicle) or buildVehicleRow(vehicle))
    end

    for _, vehicle in pairs(ADS_Main ~= nil and ADS_Main.vehicles or {}) do
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec ~= nil and not vehicle:getIsADSExcluded()
            and canDisplayOwnedVehicle(mission, vehicle, currentFarmId) then
            addFleetVehicle(vehicle)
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
                addFleetVehicle(vehicle)
            end
        end
    end

    self:sortRows()
    self:updateFleetGroups()
    self:updateFleetTotals()

    self.selectedSection, self.selectedRowIndex = restoreListSelection(
        self.vehicleList,
        self.fleetGroups,
        self.selectedVehicleId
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

function M:onCreateVehicleList(list)
    ADS_Utils.trimHeaderlessListSections(list)
end

function M:getNumberOfSections(list)
    return list == self.vehicleList and math.max(#self.fleetGroups, 1) or 1
end

-- A section without a title gets no header row.
function M:getTitleForSectionHeader(list, section)
    if list ~= self.vehicleList then
        return ""
    end
    local group = self.fleetGroups[section]
    if group == nil or group.titleKey == nil then
        return nil
    end
    return string.format("%s: %d", g_i18n:getText(group.titleKey), #group.rows)
end

function M:populateSectionHeader(list, section, cell)
    if list ~= self.vehicleList then return end
    local group = self.fleetGroups[section]
    local isService = group ~= nil and group.isService == true
    for name, isShown in pairs({sectionTitle = not isService, serviceTitle = isService}) do
        local title = cell:getAttribute(name)
        title:setText(self:getTitleForSectionHeader(list, section) or "")
        title:setVisible(isShown)
    end
    -- Orders have their own columns in the middle of the table.
    for _, name in ipairs({"procedureTitle", "remainingTimeTitle", "finishTimeTitle", "serviceCostTitle"}) do
        cell:getAttribute(name):setVisible(isService)
    end
end

function M:getCellTypeForItemInSection(_list, _section, index)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.getCellTypeForItemInSection ~= nil then
        local invCellType = ADS_InventoryPage.getCellTypeForItemInSection(self, _list, index)
        if invCellType ~= nil then
            return invCellType
        end
    end
    if _list == self.fleetPlanList then
        return "fleetPlanTemplate"
    end
    local row = self:getFleetRow(_section, index)
    if row ~= nil and row.isInService then
        return "serviceVehicleTemplate"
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
    if _list == self.fleetPlanList then
        return #self.planRows
    end

    local group = self.fleetGroups[_section]
    return group ~= nil and #group.rows or 0
end

function M:populateCellForItemInSection(_list, _section, index, cell)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.populateCellForItemInSection(self, _list, index, cell) then
        return
    end
    if _list == self.fleetPlanList then
        if self.planRows[index] ~= nil then self:populatePlanCell(self.planRows[index], cell) end
        return
    end
    local row = self:getFleetRow(_section, index)

    if row == nil then
        return
    end

    local vehicleIcon = cell:getAttribute("vehicleIcon")
    local vehicleNameText = cell:getAttribute("vehicleNameText")
    local vehicleTypeText = cell:getAttribute("vehicleTypeText")
    local ageText = cell:getAttribute("ageText")
    local workingHoursText = cell:getAttribute("workingHoursText")
    local serviceIntervalText = cell:getAttribute("serviceIntervalText")
    local serviceIntervalButton = cell:getAttribute("serviceIntervalButton")
    local serviceIntervalBar = cell:getAttribute("serviceIntervalBar")
    local serviceIntervalBarFill = cell:getAttribute("serviceIntervalBarFill")
    local conditionText = cell:getAttribute("conditionText")
    local conditionBar = cell:getAttribute("conditionBar")
    local conditionBarFill = cell:getAttribute("conditionBarFill")
    local lastInspectionText = cell:getAttribute("lastInspectionText")
    local lastMaintenanceText = cell:getAttribute("lastMaintenanceText")
    local costText = cell:getAttribute("costText")
    local leasingPriceText = cell:getAttribute("leasingPriceText")
    local priceText = cell:getAttribute("priceText")
    local procedureText = cell:getAttribute("procedureText")
    local remainingTimeText = cell:getAttribute("remainingTimeText")
    local finishTimeText = cell:getAttribute("finishTimeText")
    local serviceCostText = cell:getAttribute("serviceCostText")
    if vehicleIcon ~= nil then
        local iconFilename = row.vehicleIconFilename or ""
        vehicleIcon:setVisible(iconFilename ~= "")
        if iconFilename ~= "" then
            vehicleIcon:setImageFilename(iconFilename)
        end

        vehicleIcon:setImageColor(nil, unpack(VEHICLE_ICON_COLOR))
    end
    if vehicleNameText ~= nil then
        vehicleNameText:setText(row.vehicleName or "")
        vehicleNameText:setTextColor(1, 1, 1, 1)
    end
    setCell(vehicleTypeText, row.vehicleType)
    setCell(ageText, row.age)
    setCell(workingHoursText, row.workingHours)
    if serviceIntervalText ~= nil then
        local hasInterval = row.serviceInterval ~= nil
        setCell(serviceIntervalText, row.serviceInterval or "-")
        alignMeterText(serviceIntervalText, hasInterval)
        serviceIntervalBar:setVisible(hasInterval)
        setMeter(serviceIntervalBarFill, hasInterval and math.clamp(row.serviceIntervalValue, 0, 1) or 0,
            ROW_METER_WIDTH, row.serviceIntervalColor or TEXT_EMPTY)
        -- The whole interval opens the hub with its setting. List cells are recycled:
        -- bind the vehicle again after every reload or sort.
        serviceIntervalButton.adsVehicle = row.vehicle
        serviceIntervalButton:setVisible(hasInterval)
    end
    if procedureText ~= nil then
        procedureText:setText(row.procedure or "")
        procedureText:setTextColor(unpack(TEXT_MAIN))
    end
    if remainingTimeText ~= nil then
        remainingTimeText:setText(row.remainingTime or "")
        remainingTimeText:setTextColor(unpack(TEXT_MAIN))
        setMeter(cell:getAttribute("progressBarFill"), row.progress or 0, ROW_METER_WIDTH, SERVICE_COLOR)
    end
    if finishTimeText ~= nil then
        finishTimeText:setText(row.finishTime or "")
        finishTimeText:setTextColor(unpack(TEXT_MAIN))
    end
    if serviceCostText ~= nil then
        serviceCostText:setText(row.serviceCost or "")
        serviceCostText:setTextColor(unpack(TEXT_MAIN))
    end
    if conditionText ~= nil then
        local hasCondition = row.conditionShare ~= nil
        setCell(conditionText, row.condition)
        alignMeterText(conditionText, hasCondition)
        conditionBar:setVisible(hasCondition)
        setMeter(conditionBarFill, row.conditionShare or 0, ROW_METER_WIDTH, getLevelColor(row.conditionValue))
    end
    setCell(lastInspectionText, row.lastInspection)
    setCell(lastMaintenanceText, row.lastMaintenance)
    setCell(costText, row.cost)
    setCell(leasingPriceText, row.leasingPrice)
    setCell(priceText, row.price)
end

function M:onListSelectionChanged(_list, _section, index)
    if ADS_InventoryPage ~= nil and ADS_InventoryPage.onListSelectionChanged(self, _list, index) then
        return
    end
    -- The plan picks a machine by click only; its own cursor means nothing.
    if _list == self.fleetPlanList then
        return
    end
    self.selectedSection, self.selectedRowIndex = _section, index
    local row = self:getFleetRow(_section, index)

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

function M:onClickInventorySection()
    selectSubCategory(self, M.SUB_CATEGORY.INVENTORY)
end

function M:onClickInventoryCategory(button)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickCategory(self, button)
    end
end

function M:onClickInventoryDetails(_element)
    ADS_Config.HUD.HIDE_INVENTORY_DETAILS = not ADS_Config.HUD.HIDE_INVENTORY_DETAILS
    ADS_Config.saveHudSettings()
    self:updateFleetDetailsLayout()
    self:reloadRows()
    self:updateScreenEdgeSliders()
end

function M:onClickInventorySortHeader(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickSortHeader(self, element)
    end
end

function M:onClickInventoryExpandGroup(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickExpandRow(self, element)
    end
end

function M:onClickInventoryList(list, _section, index)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickRow(self, list, index)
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

function M:onClickInventoryOnMap(element)
    if ADS_InventoryPage ~= nil then
        ADS_InventoryPage.onClickOnMap(self, element)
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
    ADS_VehicleHubDialog.show(element.adsVehicle)
end

-- The hub of the machine: its characteristics and all its windows and actions.
function M:onClickFleetSpecs(_element)
    ADS_VehicleHubDialog.show(self:getSelectedVehicle())
end

function M:onClickFleetParts(_element)
    self:orderVehicleParts(self:getSelectedVehicle())
end

function M:onClickFleetEvacuate(_element)
    self:evacuateVehicle(self:getSelectedVehicle())
end

function M:onSellSelectedVehicle()
    self:sellVehicle(self:getSelectedVehicle())
end

--- What the fleet card and the vehicle hub offer for a machine right now.
function M.getVehicleActionStates(vehicle)
    local isManaged = ADS_Maintenance.getVehicleSpec(vehicle) ~= nil and not vehicle:getIsADSExcluded()
    local isServiced, farmId = isInService(vehicle), g_currentMission:getFarmId()
    return {
        isManaged = isManaged,
        canOrderParts = ADS_PartsShop ~= nil and ADS_PartsShop.supportsVehicle(vehicle),
        -- A machine in the workshop stays there; only a pending order can still be cancelled.
        canEvacuate = ADS_Evacuation ~= nil and ADS_Evacuation.canOffer(vehicle, farmId)
            and (not isServiced or ADS_Evacuation.canCancel(vehicle, farmId)),
        canShowOnMap = vehicle.getMapHotspot ~= nil and vehicle:getMapHotspot() ~= nil,
        canEnter = vehicle:getOwnerFarmId() == farmId and vehicle.getIsEnterableFromMenu ~= nil
            and vehicle:getIsEnterableFromMenu(),
        -- The hub also shows machines of other farms: a customer's, or one for sale.
        canSell = not isServiced and vehicle:getOwnerFarmId() == farmId,
        sellTextKey = vehicle.propertyState == 3 and "ui_returnThis" or "ui_sellItem",
        canChangeExclusion = ADS_VehicleExclusionRequestEvent.canLocalPlayerSetExcluded(vehicle, isManaged),
        exclusionTextKey = isManaged and "ads_fleet_exclude" or "ads_fleet_include",
        exclusionIcon = isManaged and EXCLUDE_ICON or INCLUDE_ICON
    }
end

-- The order starts with the parts the plan of this machine is missing. The
-- stock is read again: it may have changed since the last background pass.
function M:orderVehicleParts(vehicle)
    if vehicle == nil or vehicle.isDeleted or ADS_PartsDialog == nil then return end
    local missing = {}
    if ADS_PlayerWorkshop ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) ~= nil then
        local inventory = getFarmInventory()
        local procedures = {}
        for _, entry in ipairs(buildVehiclePlan(vehicle, inventory).entries) do
            for _, work in ipairs(getEntryWorks(entry)) do
                if work.isSupplied == false then procedures[#procedures + 1] = work.procedure end
            end
        end
        missing = ADS_PlayerWorkshop.getMissingParts(vehicle, procedures, inventory)
    end
    ADS_PartsDialog.show(vehicle, #missing > 0 and missing or nil)
end

-- The evacuation rules stay with ADS_Evacuation; a refusal is explained. A
-- pending order can be cancelled here as well as at the machine.
function M:evacuateVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted or ADS_Evacuation == nil then return end
    if ADS_Evacuation.canCancel(vehicle, g_currentMission:getFarmId()) then
        YesNoDialog.show(function(_, yes)
            if yes and not vehicle.isDeleted then ADS_EvacuationEvent.send(vehicle) end
        end, self, g_i18n:getText("ads_evacuation_inProgress") .. "\n\n" .. g_i18n:getText("ads_evacuation_cancel") .. "?",
            g_i18n:getText("ads_ws_evacuation"))
        return
    end
    local reason = ADS_Evacuation.getBlockReason(vehicle, g_localPlayer, g_currentMission:getFarmId())
    if reason ~= nil then
        InfoDialog.show(g_i18n:getText("ads_evacuation_" .. reason))
        return
    end
    ADS_EvacuationDialog.show(vehicle)
end

-- A planned work leads to its machine in the fleet table.
function M:onClickFleetPlanList(_list, _section, index)
    local planRow = self.planRows[index]
    if planRow == nil or planRow.vehicle.isDeleted then return end
    if self:getCurrentSubCategory() ~= M.SUB_CATEGORY.ACTIVE then
        selectSubCategory(self, M.SUB_CATEGORY.ACTIVE)
    end
    for section, group in ipairs(self.fleetGroups) do
        for rowIndex, row in ipairs(group.rows) do
            if row.vehicle == planRow.vehicle then
                self.selectedSection, self.selectedRowIndex = section, rowIndex
                self.vehicleList:setSelectedItem(section, rowIndex, false, false)
                self:updateDetailsForCurrentSection()
                self:updateActionButtons()
                return
            end
        end
    end
end

-- Excluding stops the simulation, so it asks first; including does not.
function M:changeVehicleExclusion(vehicle)
    if vehicle == nil or vehicle.isDeleted or ADS_Maintenance.getVehicleSpec(vehicle) == nil then
        return
    end

    local isExcluded = not vehicle:getIsADSExcluded()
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

-- On a client the rows follow the server sync on the next refresh. A closed
-- page (the hub opened at the machine) reads them again when it opens.
function M:requestVehicleExclusion(vehicle, isExcluded)
    if ADS_VehicleExclusionRequestEvent.send(vehicle, isExcluded) and g_server ~= nil and self.isPageOpen then
        self:reloadRows()
    end
end

function M:onVehicleViewOnMap()
    self:showVehicleOnMap(self:getSelectedVehicle())
end

function M:showVehicleOnMap(vehicle)
    local hotspot = vehicle ~= nil and vehicle.getMapHotspot ~= nil and vehicle:getMapHotspot() or nil

    if hotspot ~= nil and g_inGameMenu ~= nil and g_inGameMenu.pageMapOverview ~= nil then
        g_gui:showGui("")
        g_inGameMenu:openMapOverview()
        g_inGameMenu.pageMapOverview:showMapHotspot(hotspot)
    end
end

function M:onTryEnterVehicle()
    self:enterVehicle(self:getSelectedVehicle())
end

function M:enterVehicle(vehicle)
    if vehicle ~= nil and vehicle.getIsEnterableFromMenu ~= nil and vehicle:getIsEnterableFromMenu() then
        g_gui:showGui("")
        g_localPlayer:requestToEnterVehicle(vehicle)
    end
end

function M:sellVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted then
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
        ADS_SellItemDialog.show(vehicle, storeItem, self.onADSSellDialogCallback, self, {vehicle})
        return
    end

    g_shopController:sell(storeItem, vehicle)
end

--- Sells the vehicle the dialog showed: the selection can move while it is open.
function M:onADSSellDialogCallback(yes, vehicle)
    if not yes or vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion then
        return
    end
    if ADS_Leasing.showVehicleSaleBlock(vehicle) then return end

    g_client:getServerConnection():sendEvent(SellVehicleEvent.new(vehicle, 1, true))
end


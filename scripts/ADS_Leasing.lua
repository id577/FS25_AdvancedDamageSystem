ADS_Leasing = ADS_Leasing or {}

local M = ADS_Leasing

-- Long-term leases: normal wear is included, faults and overdue service
-- are billed on return. Extended Leasing alone owns its deposit and wash
-- transactions; ADS displays them but adds only its own charges.
-- Service history uses the shared workshop save/network codec. One penalty
-- of the configured new-machine price is retained per period between actual
-- oil + filter workshop services.
local STATE_MODULE = "leasing"
local pendingReturns = setmetatable({}, {__mode = "k"})
local hooksInstalled = false
local stateRegistered = false
local elapsed = 0

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function getNumber(value, fallback)
    local numericValue = tonumber(value)
    if numericValue == nil or numericValue ~= numericValue
        or numericValue == math.huge or numericValue == -math.huge then
        return fallback or 0
    end

    return numericValue
end

local function getConfig()
    return ADS_Config.LEASING
end

local function getOperatingHours(vehicle)
    return math.max(getNumber(vehicle.getOperatingTime ~= nil
        and vehicle:getOperatingTime(), 0) / 3600000, 0)
end

local function getRecommendedInterval()
    return math.max(getNumber(ADS_Config.getConsumablesWearIntervalHours(), 5), 0.1)
end

local function getDealerQuote(vehicle, descriptor)
    return ADS_Maintenance.quoteProcedure(vehicle, descriptor, AdvancedDamageSystem.WORKSHOP.DEALER)
end

local function getServiceDescriptors(vehicle)
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local descriptors = {}
    if ADS_Consumables.isConsumableApplicable(vehicle, "motorOil") then
        descriptors[#descriptors + 1] = {type = types.REPLACE_FLUID, targetId = "motorOil"}
        if ADS_Consumables.isConsumableApplicable(vehicle, "oilFilter") then
            descriptors[#descriptors + 1] = {type = types.REPLACE_CONSUMABLE, targetId = "oilFilter"}
        end
    end
    return descriptors
end

-- ==========================================================
--                         VEHICLE CLASSIFICATION
-- ==========================================================

function M.hasExtendedLeasing()
    return g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ExtendedLeasing"] == true
end

function M.isADSVehicle(vehicle)
    return vehicle ~= nil
        and vehicle.spec_AdvancedDamageSystem ~= nil
        and not vehicle:getIsADSExcluded()
end

function M.isLeasedVehicle(vehicle)
    if vehicle == nil then
        return false
    end

    local leasedState = VehiclePropertyState ~= nil and VehiclePropertyState.LEASED
        or (Vehicle ~= nil and Vehicle.PROPERTY_STATE_LEASED) or 3
    return vehicle.propertyState == leasedState
end

function M.isSupportedVehicle(vehicle)
    return M.isADSVehicle(vehicle) and M.isLeasedVehicle(vehicle)
end

-- ==========================================================
--                      SERVICE HISTORY
-- ==========================================================

function M.getServiceRecord(vehicle)
    if vehicle == nil or vehicle.uniqueId == nil then
        return {}
    end
    return ADS_WorkshopState.get(STATE_MODULE, vehicle.uniqueId) or {}
end

local function isServiceOverdue(vehicle, record)
    return record.initialized == true and #getServiceDescriptors(vehicle) > 0
        and getOperatingHours(vehicle) - getNumber(record.lastServiceOpHours, 0)
            > getRecommendedInterval() * getConfig().SERVICE_OVERDUE_FACTOR
end

local function getNewServicePenalty(vehicle, record)
    if record.periodPenalized == true or not isServiceOverdue(vehicle, record) then
        return 0
    end
    local newVehiclePrice = math.max(getNumber(ADS_Components.getConfiguredVehiclePrice(vehicle), 0), 0)
    return MathUtil.round(newVehiclePrice * getConfig().SERVICE_VIOLATION_PRICE_SHARE, 0)
end

--- Called before return and before recording a late service, as well as by
--- the periodic server scan. Existing leases start at the first observation;
--- old saves do not acquire invented historical service violations.
function M.refreshService(vehicle)
    if not M.isSupportedVehicle(vehicle) or not vehicle.isServer
        or vehicle.uniqueId == nil then
        return
    end
    local record = M.getServiceRecord(vehicle)
    if record.initialized ~= true then
        ADS_WorkshopState.update(STATE_MODULE, vehicle.uniqueId, function(data)
            data.initialized = true
            data.lastServiceOpHours = getOperatingHours(vehicle)
            data.penaltyTotal = 0
            data.violationCount = 0
            data.periodPenalized = false
        end)
    elseif record.periodPenalized ~= true and isServiceOverdue(vehicle, record) then
        local penalty = getNewServicePenalty(vehicle, record)
        ADS_WorkshopState.update(STATE_MODULE, vehicle.uniqueId, function(data)
            data.penaltyTotal = getNumber(data.penaltyTotal, 0) + penalty
            data.violationCount = getNumber(data.violationCount, 0) + 1
            data.periodPenalized = true
        end)
    end
end

local function recordService(_ctx, vehicle, workOrder, status)
    if not M.isSupportedVehicle(vehicle) or not vehicle.isServer
        or vehicle.uniqueId == nil or workOrder == nil
        or status ~= ADS_Maintenance.WORK_ORDER_STATUS.COMPLETED
        or not ADS_Maintenance.isWorkshopService(vehicle, workOrder) then
        return
    end
    M.refreshService(vehicle)
    ADS_WorkshopState.update(STATE_MODULE, vehicle.uniqueId, function(data)
        data.lastServiceOpHours = getOperatingHours(vehicle)
        data.periodPenalized = false
    end)
end

function M:loadMap()
    elapsed = 0
end

function M:deleteMap()
    elapsed = 0
    pendingReturns = setmetatable({}, {__mode = "k"})
end

function M:update(dt)
    elapsed = elapsed + getNumber(dt, 0)
    if elapsed < getConfig().SCAN_INTERVAL_MS then
        return
    end
    elapsed = 0
    if g_currentMission == nil or not g_currentMission:getIsServer()
        or ADS_Main == nil or ADS_Main.vehicles == nil then
        return
    end
    for _, vehicle in pairs(ADS_Main.vehicles) do
        M.refreshService(vehicle)
    end
end

-- ==========================================================
--                         RETURN CALCULATION
-- ==========================================================

local function addRow(result, key, label, value, external, labelArgs)
    result.display[key] = value
    result.charge[key] = external == true and 0 or value
    result.display.total = result.display.total + value
    result.charge.total = result.charge.total + result.charge[key]
    result.rows[#result.rows + 1] = {label = label, labelArgs = labelArgs, key = key, value = value}
end

local function getRepairCosts(vehicle)
    local basePrice, warranty = 0, 0
    local seen = {}
    local types = ADS_Maintenance.PROCEDURE_TYPES
    for breakdownId, breakdown in pairs(vehicle:getActiveBreakdowns() or {}) do
        local componentId = type(breakdown) == "table" and breakdown.componentId or nil
        if componentId ~= nil and not seen[componentId]
            and ADS_VehiclePerformance.isComponentBreakdown(breakdownId) then
            seen[componentId] = true
            local descriptor = {type = types.REPAIR_COMPONENT, targetId = componentId}
            local quote = getDealerQuote(vehicle, descriptor)
            if quote.reason == "repairNotAllowed" then
                local _, _, coveredPartType = ADS_Warranty.getActiveCoverage(vehicle, componentId)
                descriptor.type = types.REPLACE_COMPONENT
                descriptor.partType = coveredPartType or AdvancedDamageSystem.PART_TYPES.OEM
                quote = getDealerQuote(vehicle, descriptor)
            end
            local covered = 0
            for _, line in ipairs(quote.lines or {}) do
                if line.id == ADS_Warranty.PRICE_LINE_ID then
                    covered = covered - getNumber(line.amount, 0)
                end
            end
            local price = math.max(getNumber(quote.price, 0), 0)
            basePrice = basePrice + price + covered
            warranty = warranty + covered
        end
    end
    return basePrice, warranty
end

local function getConsumableCosts(vehicle, serviceOverdue)
    local descriptors = {}
    local types = ADS_Maintenance.PROCEDURE_TYPES
    if serviceOverdue then
        for _, descriptor in ipairs(getServiceDescriptors(vehicle)) do
            descriptors[descriptor.targetId] = descriptor
        end
    end
    for key in pairs(ADS_Consumables.REPLACEABLE_KEYS) do
        if descriptors[key] == nil and ADS_Consumables.isConsumableApplicable(vehicle, key) then
            local state = ADS_Consumables.getConsumableState(vehicle, key)
            local kind = ADS_Consumables.getConsumableKind(key)
            local recommendation, operation = ADS_Maintenance.getConsumableRecommendation(state, kind, key)
            if state.installed == false or recommendation == "critical" then
                local procedureType = types.REPLACE_CONSUMABLE
                if kind == "lubrication" then
                    procedureType = types.LUBRICATE
                elseif kind == "fluid" then
                    procedureType = operation == "topUp" and types.TOP_UP_FLUID or types.REPLACE_FLUID
                end
                descriptors[key] = {type = procedureType, targetId = key}
            end
        end
    end
    local price = 0
    for _, descriptor in pairs(descriptors) do
        price = price + math.max(getNumber(getDealerQuote(vehicle, descriptor).price, 0), 0)
    end
    return price
end

function M.getReturnBreakdown(vehicle)
    local result = {
        vehicle = vehicle,
        hasExtendedLeasing = M.hasExtendedLeasing(),
        raw = {},
        display = {depositReturn = 0, total = 0},
        charge = {depositReturn = 0, total = 0},
        rows = {}
    }
    if not M.isSupportedVehicle(vehicle) then
        return result
    end
    M.refreshService(vehicle)
    ADS_Warranty.refresh(vehicle)
    local record = M.getServiceRecord(vehicle)
    local vehiclePrice = math.max(getNumber(vehicle.getPrice ~= nil and vehicle:getPrice(), 0), 0)
    local deposit = MathUtil.round(vehiclePrice * EconomyManager.DEFAULT_LEASING_DEPOSIT_FACTOR, 0)
    local dirt = math.max(math.min(getNumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount(), 0), 1), 0)
    local washing = deposit * getConfig().WASHING_DEPOSIT_SHARE * dirt
    local repairs, warranty = getRepairCosts(vehicle)
    local surcharge = MathUtil.round(repairs * getConfig().BREAKDOWN_RETURN_SURCHARGE, 0)
    local servicePenalty = getNumber(record.penaltyTotal, 0) + getNewServicePenalty(vehicle, record)
    local consumables = getConsumableCosts(vehicle, isServiceOverdue(vehicle, record))
    result.raw = {
        depositReturn = result.hasExtendedLeasing and deposit or 0,
        washing = washing, repairs = repairs, warranty = warranty,
        breakdownPenalty = surcharge, consumables = consumables, servicePenalty = servicePenalty
    }
    if result.hasExtendedLeasing then
        addRow(result, "depositReturn", "ads_sell_dialog_deposit_return", deposit, true)
    end
    addRow(result, "washing", "ads_sell_dialog_washing_penalty", -washing, result.hasExtendedLeasing)
    addRow(result, "repairs", "ads_sell_dialog_repairs", -repairs)
    if warranty > 0 then
        addRow(result, "warranty", "ads_sell_dialog_warranty", warranty)
    end
    addRow(result, "breakdownPenalty", "ads_sell_dialog_breakdown_penalty", -surcharge, false,
        {MathUtil.round(getConfig().BREAKDOWN_RETURN_SURCHARGE * 100, 0)})
    addRow(result, "consumables", "ads_sell_dialog_consumables", -consumables)
    addRow(result, "servicePenalty", "ads_sell_dialog_service_penalty", -servicePenalty)
    return result
end

-- ==========================================================
--                         SHOP INTEGRATION
-- ==========================================================

function M.onShopControllerSell(self, overwrittenFunc, storeItem, concreteItem)
    local vehicle = concreteItem
    local isConcreteVehicle = vehicle ~= nil and vehicle ~= ShopDisplayItem.NO_CONCRETE_ITEM

    if not isConcreteVehicle or not M.isSupportedVehicle(vehicle) then
        overwrittenFunc(self, storeItem, concreteItem)
        return
    end

    self.isSelling = true
    self.currentSellStoreItem = storeItem
    self.currentSellItem = concreteItem

    ADS_SellItemDialog.show(vehicle, storeItem, M.onShopControllerSellDialogCallback, self)
end

function M.onShopControllerSellDialogCallback(self, yes)
    if self == nil then
        return
    end

    self:onSellCallback(yes)
end

-- ==========================================================
--                         NETWORK CHARGES
-- ==========================================================

function M.onSellVehicleEventRun(self, overwrittenFunc, connection)
    if connection:getIsServer() then
        return overwrittenFunc(self, connection)
    end
    local vehicle = self.vehicle
    local ownerFarmId = vehicle ~= nil and vehicle:getOwnerFarmId() or FarmManager.SPECTATOR_FARM_ID
    local hasPermission = vehicle ~= nil
        and g_currentMission:getHasPlayerPermission(Farm.PERMISSION.SELL_VEHICLE, connection, ownerFarmId)
    local isVehicleInUse = vehicle ~= nil and vehicle:getIsInUse(connection)
    local shouldApplyCharges = M.isSupportedVehicle(vehicle)
        and hasPermission
        and not isVehicleInUse
        and vehicle.isDeleted ~= true
        and vehicle.markedForDeletion ~= true
        and vehicle._adsLeaseReturnSettled ~= true
        and pendingReturns[vehicle] == nil
    local farm = g_farmManager:getFarmById(ownerFarmId)
    if not shouldApplyCharges or ownerFarmId == nil
        or ownerFarmId == FarmManager.SPECTATOR_FARM_ID or farm == nil then
        return overwrittenFunc(self, connection)
    end

    -- Snapshot while components, warranty and service history still exist;
    -- other return hooks may repair or delete the vehicle afterwards.
    local breakdown = M.getReturnBreakdown(vehicle)
    pendingReturns[vehicle] = true
    overwrittenFunc(self, connection)
    pendingReturns[vehicle] = nil
    -- Vehicle:delete normally queues deletion for the end of the frame.
    -- The marker confirms acceptance without requiring onDelete to run yet.
    if vehicle.markedForDeletion ~= true and vehicle.isDeleted ~= true then
        return
    end
    vehicle._adsLeaseReturnSettled = true
    local value = getNumber(breakdown.charge.total, 0)
    if value ~= 0 then
        farm:changeBalance(value, MoneyType.VEHICLE_RUNNING_COSTS)
        g_currentMission:addMoneyChange(value, ownerFarmId, MoneyType.VEHICLE_RUNNING_COSTS, true)
    end
end

-- ==========================================================
--                         HOOK REGISTRATION
-- ==========================================================

function M.preLoad(_mission)
    if not stateRegistered then
        ADS_WorkshopState.registerModule(STATE_MODULE, {
            scope = ADS_WorkshopState.SCOPES.VEHICLE,
            version = 1,
            createDefault = function()
                return {initialized = false, lastServiceOpHours = 0,
                    penaltyTotal = 0, violationCount = 0, periodPenalized = false}
            end
        })
        ADS_Workshop.addListener(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, recordService)
        stateRegistered = true
    end
    if not hooksInstalled then
        SellVehicleEvent.run = Utils.overwrittenFunction(SellVehicleEvent.run, M.onSellVehicleEventRun)
        ShopController.sell = Utils.overwrittenFunction(ShopController.sell, M.onShopControllerSell)
        hooksInstalled = true
    end
end

function M.init()
    Mission00.load = Utils.prependedFunction(Mission00.load, M.preLoad)
end

-- ==========================================================
--                         BOOTSTRAP
-- ==========================================================

M.init()
addModEventListener(M)

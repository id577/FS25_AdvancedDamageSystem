ADS_Leasing = ADS_Leasing or {}

local M = ADS_Leasing

-- Long-term leases: normal wear is included, faults and poor maintenance
-- are billed on return. Extended Leasing alone owns its deposit and wash
-- transactions; ADS displays them but adds only its own charges.
-- Consumable recovery plus a return surcharge is billed from actual state.
-- Substantial maintenance or ignored-warning stress requires preventive recovery at the
-- ordinary dealer price, without a return surcharge. An existing failure of
-- that component is billed once through the shared failure estimate instead.
-- Proper repair/replacement closes the period; topping up or greasing alone
-- cannot erase past stress. Historical time-based penalties are retired.
-- Sale and return share the service lock before any lease charges are calculated.
local STATE_MODULE = "leasing"
local pendingReturns = setmetatable({}, {__mode = "k"})
local hooksInstalled = false
local stateRegistered = false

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

local function getDealerQuote(vehicle, descriptor)
    return ADS_Maintenance.quoteProcedure(vehicle, descriptor, AdvancedDamageSystem.WORKSHOP.DEALER)
end

-- ==========================================================
--                         VEHICLE CLASSIFICATION
-- ==========================================================

function M.hasExtendedLeasing()
    return g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ExtendedLeasing"] == true
end

function M.isADSVehicle(vehicle)
    if vehicle == nil or vehicle.isDeleted == true then
        return false
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.getIsADSExcluded == nil or not vehicle:getIsADSExcluded()
    end
    return ADS_ImplementState ~= nil
        and ADS_ImplementState.isSupportedImplement ~= nil
        and ADS_ImplementState.isSupportedImplement(vehicle)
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
--                    MAINTENANCE PENALTIES
-- ==========================================================

function M.getServiceRecord(vehicle)
    local key = ADS_WorkshopState.getVehicleKey(vehicle)
    if key == nil then
        return {}
    end
    return ADS_WorkshopState.get(STATE_MODULE, key) or {}
end

--- Keep the public name for other integrations. Quotes initialize the new
--- policy but never accrue exposure, fees or infer historical misuse.
function M.refreshService(vehicle)
    if not M.isSupportedVehicle(vehicle) or not vehicle.isServer
        or vehicle.uniqueId == nil then
        return
    end
    local record = M.getServiceRecord(vehicle)
    if record.stressPolicy ~= true or type(record.componentBaselines) ~= "table" then
        ADS_WorkshopState.update(STATE_MODULE, vehicle.uniqueId, function(data)
            data.initialized = true
            data.conditionPolicy = true
            data.stressPolicy = true
            -- Old time counters cannot establish damage to the current part.
            data.penaltyTotal = 0
            data.componentPenalties = {}
            data.componentBaselines = {}
            local spec = ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec ~= nil
                and ADS_Maintenance.getVehicleSpec(vehicle)
                or (vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement)
            for id, state in pairs(spec ~= nil and spec.components or {}) do
                data.componentBaselines[id] = {
                    totalStress = getNumber(state.totalStress, 0),
                    maintenanceStress = getNumber(state.maintenanceStress, 0),
                    operationStress = state.operationStress
                }
            end
        end)
    end
end

--- Compatibility entry point. Maintenance time no longer creates a debt;
--- current component assessments are priced only when returning the lease.
function M.recordMaintenanceExposure(vehicle, exposure)
end

--- Limit liability to this lease and the most recent proper component work.
function M.getComponentMaintenanceAssessment(vehicle, componentId)
    if not M.isSupportedVehicle(vehicle) then return {requiresRepair = false} end
    local baselines = M.getServiceRecord(vehicle).componentBaselines or {}
    return ADS_Components.getComponentMaintenanceAssessment(vehicle, componentId, false, baselines[componentId])
end

function M:deleteMap()
    pendingReturns = setmetatable({}, {__mode = "k"})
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

local function getConsumableCosts(vehicle)
    local descriptors = {}
    local types = ADS_Maintenance.PROCEDURE_TYPES
    for key in pairs(ADS_Consumables.REPLACEABLE_KEYS) do
        local condition = ADS_Consumables.getMaintenanceCondition(vehicle, key)
        if condition ~= nil then
            if condition.severity > 0 then
                local procedureType = types.REPLACE_CONSUMABLE
                if condition.kind == "lubrication" then
                    procedureType = types.LUBRICATE
                elseif condition.kind == "fluid" then
                    procedureType = condition.operation == "topUp" and types.TOP_UP_FLUID or types.REPLACE_FLUID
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

local function getPreventiveCosts(vehicle, repairEstimate)
    local failures = {}
    for _, row in ipairs(repairEstimate ~= nil and repairEstimate.components or {}) do
        failures[row.componentId] = true
    end
    local price, rows = 0, {}
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        local id = definition.id
        if not failures[id] and M.getComponentMaintenanceAssessment(vehicle, id).requiresRepair then
            local quote = ADS_Maintenance.getComponentRecoveryQuote(vehicle, id, AdvancedDamageSystem.WORKSHOP.DEALER)
            local cost = math.max(getNumber(quote.price, 0), 0)
            price = price + cost
            rows[#rows + 1] = {componentId = id, procedure = quote.procedure, price = cost}
        end
    end
    table.sort(rows, function(a, b) return a.componentId < b.componentId end)
    return price, rows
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
    local vehiclePrice = math.max(getNumber(vehicle.getPrice ~= nil and vehicle:getPrice(), 0), 0)
    local deposit = MathUtil.round(vehiclePrice * EconomyManager.DEFAULT_LEASING_DEPOSIT_FACTOR, 0)
    local dirt = math.max(math.min(getNumber(vehicle.getDirtAmount ~= nil and vehicle:getDirtAmount(), 0), 1), 0)
    local washing = deposit * getConfig().WASHING_DEPOSIT_SHARE * dirt
    local repairEstimate = ADS_Maintenance.getVehicleRepairEstimate(vehicle)
    local repairs = repairEstimate ~= nil and repairEstimate.basePrice or 0
    local warranty = repairEstimate ~= nil and repairEstimate.warrantyCoverage or 0
    local surcharge = MathUtil.round(repairs * getConfig().BREAKDOWN_RETURN_SURCHARGE, 0)
    local preventive, preventiveComponents = getPreventiveCosts(vehicle, repairEstimate)
    local consumables = getConsumableCosts(vehicle)
    local consumablePenalty = MathUtil.round(consumables * getConfig().CONSUMABLE_RETURN_SURCHARGE, 0)
    result.raw = {
        depositReturn = result.hasExtendedLeasing and deposit or 0,
        washing = washing, repairs = repairs, warranty = warranty,
        breakdownPenalty = surcharge, consumables = consumables,
        consumablePenalty = consumablePenalty, servicePenalty = preventive,
        preventiveRepairs = preventive, preventiveComponents = preventiveComponents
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
    addRow(result, "consumablePenalty", "ads_sell_dialog_consumable_penalty", -consumablePenalty, false,
        {MathUtil.round(getConfig().CONSUMABLE_RETURN_SURCHARGE * 100, 0)})
    addRow(result, "servicePenalty", "ads_sell_dialog_service_penalty", -preventive)
    return result
end

-- ==========================================================
--                         SHOP INTEGRATION
-- ==========================================================

function M.showVehicleSaleBlock(vehicle)
    if ADS_Maintenance == nil or not ADS_Maintenance.isVehicleSaleBlocked(vehicle) then return false end
    InfoDialog.show(g_i18n:getText("ads_work_order_vehicle_sale_blocked"))
    return true
end

function M.onWorkshopSell(screen, overwrittenFunc, ...)
    if M.showVehicleSaleBlock(screen.vehicle) then return end
    return overwrittenFunc(screen, ...)
end

function M.onShopControllerSell(self, overwrittenFunc, storeItem, concreteItem)
    local vehicle = concreteItem
    local isConcreteVehicle = vehicle ~= nil and vehicle ~= ShopDisplayItem.NO_CONCRETE_ITEM

    if isConcreteVehicle and M.showVehicleSaleBlock(vehicle) then return end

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

local function rejectSaleAsInUse(event, overwrittenFunc, connection)
    -- Let the native sale event send its own denial in the original protocol.
    -- Restore normal occupancy checks immediately after processing this request.
    local vehicle = event.vehicle
    local original = rawget(vehicle, "getIsInUse")
    vehicle.getIsInUse = function() return true end
    local ok, result = pcall(overwrittenFunc, event, connection)
    vehicle.getIsInUse = original
    if not ok then error(result, 0) end
    return result
end

function M.onSellVehicleEventRun(self, overwrittenFunc, connection)
    if connection:getIsServer() then
        return overwrittenFunc(self, connection)
    end
    local vehicle = self.vehicle
    if ADS_Maintenance ~= nil and ADS_Maintenance.isVehicleSaleBlocked(vehicle) then
        return rejectSaleAsInUse(self, overwrittenFunc, connection)
    end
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
    ADS_Consumables.registerMaintenanceState()
    if not stateRegistered then
        ADS_WorkshopState.registerModule(STATE_MODULE, {
            scope = ADS_WorkshopState.SCOPES.VEHICLE,
            version = 3,
            createDefault = function()
                return {initialized = true, conditionPolicy = true, stressPolicy = true,
                    penaltyTotal = 0, componentPenalties = {}}
            end,
            migrate = function(data)
                data.initialized = true
                data.conditionPolicy = true
                data.stressPolicy = true
                data.penaltyTotal = 0
                data.componentPenalties = {}
                return data
            end
        })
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

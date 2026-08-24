ADS_WorkshopPricing = ADS_WorkshopPricing or {}

local M = ADS_WorkshopPricing

local PROCEDURE_TOP_UP_FLUID = "topUpFluid"
local PROCEDURE_REPLACE_FLUID = "replaceFluid"
local PROCEDURE_REPLACE_CONSUMABLE = "replaceConsumable"
local PROCEDURE_LUBRICATE = "lubricate"

local function sanitizeNumber(value, fallback, minimum)
    value = tonumber(value)
    if value == nil or value ~= value or value == math.huge or value == -math.huge then
        value = tonumber(fallback) or 0
    end
    if minimum ~= nil then
        value = math.max(value, minimum)
    end
    return value
end

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(value, maximum))
end

local function getConfig()
    return ADS_Config.MAINTENANCE.CONSUMABLE_PRICING
end

local function getMaintainability(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return math.max(sanitizeNumber(spec ~= nil and spec.maintainability, 1), 0.001)
end

local function getWorkshopKey(workshopType)
    local workshops = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.WORKSHOP or nil
    if workshops ~= nil then
        if workshopType == workshops.MOBILE then
            return "MOBILE"
        elseif workshopType == workshops.OWN then
            return "OWN"
        end
    end
    return "DEALER"
end

function M.getVehiclePrice(vehicle)
    if ADS_Components ~= nil and ADS_Components.getConfiguredVehiclePrice ~= nil then
        local configuredPrice = ADS_Components.getConfiguredVehiclePrice(vehicle)
        if configuredPrice ~= nil and configuredPrice > 0 then
            return configuredPrice
        end
    end
    if vehicle ~= nil and vehicle.getPrice ~= nil then
        return math.max(sanitizeNumber(vehicle:getPrice(), 0), 0)
    end
    return 0
end

function M.normalizeQuality(quality)
    local config = getConfig()
    local normalized = string.upper(tostring(quality or config.DEFAULT_QUALITY or "ORIGINAL"))
    if config.QUALITY_MULTIPLIERS[normalized] == nil then
        return nil
    end
    return normalized
end

function M.getQualityMultiplier(quality)
    local config = getConfig()
    quality = M.normalizeQuality(quality) or config.DEFAULT_QUALITY or "ORIGINAL"
    return math.max(sanitizeNumber(config.QUALITY_MULTIPLIERS[quality], 1), 0)
end

function M.getLaborRate(workshopType)
    local rates = getConfig().LABOR_RATES_PER_HOUR or {}
    return math.max(sanitizeNumber(rates[getWorkshopKey(workshopType)], rates.DEALER or 0), 0)
end

local function getVehiclePriceScale(vehicle, definition)
    local config = getConfig()
    local referencePrice = math.max(sanitizeNumber(config.REFERENCE_VEHICLE_PRICE, 100000), 1)
    local vehiclePrice = math.max(M.getVehiclePrice(vehicle), 1)
    local exponent = sanitizeNumber(definition.VEHICLE_PRICE_EXPONENT, 0)
    local minimum = math.max(sanitizeNumber(definition.SCALE_MIN, 0), 0)
    local maximum = math.max(sanitizeNumber(definition.SCALE_MAX, minimum), minimum)
    return clamp((vehiclePrice / referencePrice) ^ exponent, minimum, maximum)
end

local function getFluidAmount(vehicle, targetId, procedureType)
    local capacity = ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getFluidCapacity ~= nil
        and ADS_VehicleProfile.getFluidCapacity(vehicle, targetId) or 0
    capacity = math.max(sanitizeNumber(capacity, 0), 0)
    if procedureType == PROCEDURE_REPLACE_FLUID then
        return capacity
    end

    local state = ADS_Consumables ~= nil and ADS_Consumables.getConsumableState ~= nil
        and ADS_Consumables.getConsumableState(vehicle, targetId) or nil
    local level = clamp(sanitizeNumber(state ~= nil and state.level, 1), 0, 1)
    return capacity * (1 - level)
end

local function getFluidQuote(vehicle, procedureType, targetId, quality, definition)
    if procedureType ~= PROCEDURE_TOP_UP_FLUID
        and procedureType ~= PROCEDURE_REPLACE_FLUID then
        return nil
    end
    local operationKey = procedureType == PROCEDURE_TOP_UP_FLUID and "TOP_UP" or "REPLACE"
    local liters = getFluidAmount(vehicle, targetId, procedureType)
    local pricePerLiter = math.max(sanitizeNumber(
        definition.PRICE_PER_LITER ~= nil and definition.PRICE_PER_LITER[quality],
        0
    ), 0)
    return liters * pricePerLiter,
        math.max(sanitizeNumber(
            definition.LABOR_HOURS ~= nil and definition.LABOR_HOURS[operationKey],
            0
        ), 0),
        liters,
        pricePerLiter
end

local function getFilterQuote(vehicle, procedureType, quality, definition)
    if procedureType ~= PROCEDURE_REPLACE_CONSUMABLE then
        return nil
    end
    local materialPrice = math.max(sanitizeNumber(definition.BASE_PRICE, 0), 0)
        * getVehiclePriceScale(vehicle, definition)
        * M.getQualityMultiplier(quality)
    return materialPrice,
        math.max(sanitizeNumber(definition.LABOR_HOURS, 0), 0),
        1,
        materialPrice
end

local function getBatteryQuote(vehicle, procedureType, quality, definition)
    if procedureType ~= PROCEDURE_REPLACE_CONSUMABLE then
        return nil
    end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capacityAh = math.max(sanitizeNumber(
        spec ~= nil and spec.batteryCapacityAh,
        ADS_Config.ELECTRICAL.BATTERY_NOMINAL_CAPACITY or 150
    ), 1)
    local materialPrice = (
        math.max(sanitizeNumber(definition.BASE_PRICE, 0), 0)
        + capacityAh * math.max(sanitizeNumber(definition.PRICE_PER_AH, 0), 0)
    ) * getVehiclePriceScale(vehicle, definition)
        * M.getQualityMultiplier(quality)
    return materialPrice,
        math.max(sanitizeNumber(definition.LABOR_HOURS, 0), 0),
        capacityAh,
        materialPrice / capacityAh
end

local function getLubricationQuote(procedureType, definition)
    if procedureType ~= PROCEDURE_LUBRICATE then
        return nil
    end
    local materialPrice = math.max(sanitizeNumber(definition.MATERIAL_PRICE, 0), 0)
    return materialPrice,
        math.max(sanitizeNumber(definition.LABOR_HOURS, 0), 0),
        1,
        materialPrice
end

function M.isPricedConsumable(targetId)
    local config = getConfig()
    return config.FLUIDS[targetId] ~= nil
        or config.FILTERS[targetId] ~= nil
        or config.LUBRICATION[targetId] ~= nil
        or targetId == "battery"
end

function M.calculateConsumableProcedure(vehicle, procedureType, targetId, quality, workshopType)
    local config = getConfig()
    quality = M.normalizeQuality(quality)
    if quality == nil then
        return nil, "invalidConsumableQuality"
    end

    local materialPrice, laborHours, quantity, unitPrice
    local definition = config.FLUIDS[targetId]
    if definition ~= nil then
        materialPrice, laborHours, quantity, unitPrice = getFluidQuote(
            vehicle,
            procedureType,
            targetId,
            quality,
            definition
        )
    else
        definition = config.FILTERS[targetId]
        if definition ~= nil then
            materialPrice, laborHours, quantity, unitPrice = getFilterQuote(
                vehicle,
                procedureType,
                quality,
                definition
            )
        elseif targetId == "battery" then
            definition = config.BATTERY
            materialPrice, laborHours, quantity, unitPrice = getBatteryQuote(
                vehicle,
                procedureType,
                quality,
                definition
            )
        else
            definition = config.LUBRICATION[targetId]
            if definition ~= nil then
                materialPrice, laborHours, quantity, unitPrice = getLubricationQuote(
                    procedureType,
                    definition
                )
            end
        end
    end
    if materialPrice == nil then
        return nil, "consumablePricingNotFound"
    end

    local maintainability = getMaintainability(vehicle)
    local adjustedLaborHours = laborHours / maintainability
    local laborPrice = adjustedLaborHours * M.getLaborRate(workshopType)
    local globalMultiplier = math.max(sanitizeNumber(
        ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER,
        1
    ), 0)
    materialPrice = materialPrice * globalMultiplier
    laborPrice = laborPrice * globalMultiplier

    return {
        quality = quality,
        materialPrice = materialPrice,
        laborPrice = laborPrice,
        totalPrice = materialPrice + laborPrice,
        baseLaborHours = laborHours,
        laborHours = adjustedLaborHours,
        duration = math.max(adjustedLaborHours * 3600000, 1000),
        quantity = quantity,
        unitPrice = unitPrice
    }
end

function M.calculateShopSupplies(materialTotal)
    materialTotal = math.max(sanitizeNumber(materialTotal, 0), 0)
    if materialTotal <= 0 then
        return 0
    end
    local definition = getConfig().SHOP_SUPPLIES or {}
    local rate = math.max(sanitizeNumber(definition.MATERIAL_RATE, 0), 0)
    local minimum = math.max(sanitizeNumber(definition.MINIMUM_PER_ORDER, 0), 0)
    return math.max(materialTotal * rate, minimum)
end

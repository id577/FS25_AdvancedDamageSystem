ADS_PartsShop = ADS_PartsShop or {}

local M = ADS_PartsShop

-- ==========================================================
--                        PARTS SHOP
-- ==========================================================
--
-- Retail sale of new spare parts for one vehicle model: one physical box
-- (ADS_SparePartsBox) per part. This module is the single source of the
-- parts catalog (which components of the vehicle are sold, in which tiers)
-- and of the order total, shared by the parts menu and the server purchase.
--
--   - the unit price is ADS_Maintenance.getPartPrice without a workshop
--     context (the list price) for the model in its base configuration
--     (M.createModelTarget), rounded to whole money units, so the menu, the
--     charge and the cost carried by the box agree. A box fits every vehicle
--     of the model, so its price does not depend on the options of one
--     vehicle (the workshop still prices a repair by the vehicle's options);
--   - only new parts are sold (OEM, aftermarket, premium): used parts stay a
--     workshop service;
--   - the filters the inspection cannot replace in place are sold boxed as
--     well (SPARE_PARTS_BOX.CONSUMABLE_PARTS): their box tier stands for a
--     consumable quality (OEM = Original, AFTERMARKET = Lizard, PREMIUM =
--     Premium, no used filters) and their price is the material price of the
--     workshop filter replacement (ADS_Maintenance.getFilterPrice);
--   - the fixed-size parts (SPARE_PARTS_BOX.GRADED_PARTS: battery, air
--     filter) are sold in the size grade the vehicle takes, with the same
--     qualities, at the shop price of that grade (ADS_Canisters
--     .getGradedPartPrice), and delivered as their own shop item
--     (ADS_ConsumablePack) rather than a parts box;
--   - the server re-quotes the order, refuses a drifted total, checks the
--     purchase permission and the balance, charges the farm once and delivers
--     one item per part to the shop delivery place.
--
-- Two ways in. From a vehicle (pre-shift inspection) the vehicle decides
-- which parts are listed and the size grades. From the vehicle shop there is
-- no vehicle yet: the shop's preview vehicle lists the parts on the client,
-- and the server, which has no preview, accepts any part of the registry for
-- the model: a part that does not fit costs the buyer only. Either way the
-- prices come from the model target, built from the store data alone, never
-- from the client.
--
-- Installing a bought part never bills it again: the box carries its
-- purchase cost (ADS_ServiceMaterial).

-- Tiers sold, in menu order; used parts are not sold.
M.TIERS = {"OEM", "AFTERMARKET", "PREMIUM"}

-- Order errors; the parts menu shows ads_parts_error_<code>.
M.ERRORS = {
    EMPTY = "emptyOrder",
    TOO_LARGE = "orderTooLarge",
    INVALID = "invalidOrder",
    PRICE_CHANGED = "priceChanged",
    NO_PERMISSION = "noPermission",
    INSUFFICIENT_FUNDS = "insufficientFunds",
    PAYMENT_FAILED = "paymentFailed",
    SERVER_ONLY = "serverOnly"
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getConfig()
    return ADS_Config.SPARE_PARTS_BOX
end

local function getFarmBalance(farm)
    if farm.getBalance ~= nil then
        return tonumber(farm:getBalance()) or 0
    end
    return tonumber(farm.money) or 0
end

local function roundMoney(value)
    return math.floor((tonumber(value) or 0) + 0.5)
end

local function hasADS(vehicle)
    return vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil
end

--- Maximum number of parts in one order.
function M.getMaxOrderUnits()
    return math.max(math.floor(tonumber(getConfig().MAX_ORDER_UNITS) or 20), 1)
end

-- ==========================================================
--                        MODEL TARGET
-- ==========================================================

--- Price target of a vehicle model: the store item in its base (default)
--- configuration, priced like a new vehicle of that model (configured new
--- price, brand maintainability). It also names the model of the boxes
--- bought in the vehicle shop. nil without a store item.
function M.createModelTarget(storeItem)
    if storeItem == nil or storeItem.xmlFilename == nil then
        return nil
    end
    local configurations = {}
    for name, index in pairs(storeItem.defaultConfigurationIds or {}) do
        configurations[name] = index
    end
    local target = {
        isShopTarget = true,
        storeItem = storeItem,
        configFileName = storeItem.xmlFilename,
        configurations = configurations,
        name = storeItem.name
    }
    target.vehiclePrice = ADS_Components.getConfiguredVehiclePrice(target)
    -- The brand profile of the model, as a vehicle gets it when it loads.
    local _, maintainability = ADS_VehicleProfile.getBrandReliability(nil, storeItem)
    target.maintainability = maintainability
    return target
end

--- Model target of a vehicle's store item, or nil.
function M.getModelTarget(vehicle)
    local filename = vehicle ~= nil and vehicle.configFileName or nil
    local storeItem = filename ~= nil and g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(filename) or nil
    return M.createModelTarget(storeItem)
end

--- Display name of a shop target: brand and model, as a vehicle's full name.
function M.getShopTargetName(target)
    local storeItem = target ~= nil and target.storeItem or nil
    if storeItem == nil then
        return "-"
    end
    local brand = g_brandManager ~= nil and g_brandManager:getBrandByIndex(storeItem.brandIndex) or nil
    if brand ~= nil and brand.title ~= nil and brand.title ~= "" then
        return brand.title .. " " .. tostring(storeItem.name)
    end
    return tostring(storeItem.name)
end

-- ==========================================================
--                          CATALOG
-- ==========================================================

--- Boxed consumable of an id ({id, nameKey}) or nil.
function M.getConsumablePart(partId)
    for _, part in ipairs(getConfig().CONSUMABLE_PARTS or {}) do
        if part.id == partId then
            return part
        end
    end
    return nil
end

--- Fixed-size part of an id ({id, nameKey}) or nil.
function M.getGradedPart(partId)
    for _, part in ipairs(getConfig().GRADED_PARTS or {}) do
        if part.id == partId then
            return part
        end
    end
    return nil
end

--- Size grade (S, M, L) of a fixed-size part the vehicle takes, or nil.
function M.getPartGrade(vehicle, partId)
    if M.getGradedPart(partId) == nil or ADS_VehicleProfile == nil or not hasADS(vehicle) then
        return nil
    end
    return ADS_VehicleProfile.getConsumableGrade(vehicle, partId)
end

--- Consumable quality (LIZARD, ORIGINAL, PREMIUM) a tier stands for.
function M.getConsumableQuality(tier)
    return (getConfig().CONSUMABLE_PART_QUALITIES or {})[tier]
end

--- Whether a tier of a component is sold (M.TIERS: new parts only).
function M.isTierAvailable(definition, tier)
    if definition == nil or type(tier) ~= "string" or AdvancedDamageSystem.PART_TYPES[tier] == nil then
        return false
    end
    for _, soldTier in ipairs(M.TIERS) do
        if soldTier == tier then
            return true
        end
    end
    return false
end

--- List price of one part (a component, a boxed consumable or a fixed-size
--- part of the given grade) for a price target (a vehicle or a shop
--- target), in whole money units; nil for a tier that is not sold.
function M.getUnitPrice(target, partId, tier, grade)
    if M.getGradedPart(partId) ~= nil then
        local quality = M.getConsumableQuality(tier)
        local price = quality ~= nil and grade ~= nil
            and ADS_Canisters.getGradedPartPrice(partId, grade, quality) or nil
        return price ~= nil and roundMoney(price) or nil
    end
    if M.getConsumablePart(partId) ~= nil then
        local quality = M.getConsumableQuality(tier)
        local price = quality ~= nil and ADS_Maintenance.getFilterPrice(target, partId, quality) or nil
        return price ~= nil and roundMoney(price) or nil
    end
    local partType = AdvancedDamageSystem.PART_TYPES[tier]
    if partType == nil then
        return nil
    end
    return roundMoney(ADS_Maintenance.getPartPrice(target, partId, partType))
end

local function isConsumableApplicable(vehicle, partId)
    if not hasADS(vehicle) then
        return true
    end
    return ADS_Consumables == nil or ADS_Consumables.isConsumableApplicable == nil
        or ADS_Consumables.isConsumableApplicable(vehicle, partId)
end

local function newConsumableEntry(target, part, grade, isGraded)
    local entry = {
        componentId = part.id,
        nameKey = part.nameKey,
        grade = grade,
        isGraded = isGraded,
        isConsumable = true,
        prices = {}
    }
    for _, tier in ipairs(M.TIERS) do
        entry.prices[tier] = M.getUnitPrice(target, part.id, tier, grade)
    end
    return entry
end

local function newComponentEntry(target, definition)
    local workshop = definition.workshop
    if workshop == nil or (tonumber(workshop.priceRatio) or 0) <= 0 then
        return nil
    end
    local entry = {componentId = definition.id, nameKey = definition.name, prices = {}}
    for _, tier in ipairs(M.TIERS) do
        if M.isTierAvailable(definition, tier) then
            entry.prices[tier] = M.getUnitPrice(target, definition.id, tier)
        end
    end
    return entry
end

--- The parts sold for a vehicle: the fixed-size parts and the boxed
--- consumables it uses, then its components in registry order.
--- {componentId, nameKey, grade (fixed-size parts), isGraded, isConsumable,
--- prices = {[tier] = price or nil}}; a tier that is not sold has no price.
--- Prices come from modelTarget (default: the model of the vehicle); the
--- vehicle only decides applicability and grades (it may be a shop preview).
function M.getCatalog(vehicle, modelTarget)
    local catalog = {}
    local target = hasADS(vehicle) and (modelTarget or M.getModelTarget(vehicle)) or nil
    if target == nil then
        return catalog
    end
    for _, part in ipairs(getConfig().GRADED_PARTS or {}) do
        local grade = M.getPartGrade(vehicle, part.id)
        if grade ~= nil and isConsumableApplicable(vehicle, part.id) then
            catalog[#catalog + 1] = newConsumableEntry(target, part, grade, true)
        end
    end
    for _, part in ipairs(getConfig().CONSUMABLE_PARTS or {}) do
        if isConsumableApplicable(vehicle, part.id) then
            catalog[#catalog + 1] = newConsumableEntry(target, part, nil, false)
        end
    end
    for _, definition in ipairs(ADS_Components.getApplicableComponents(vehicle)) do
        local entry = newComponentEntry(target, definition)
        if entry ~= nil then
            catalog[#catalog + 1] = entry
        end
    end
    return catalog
end

-- Catalog entry of one part for a shop target without a vehicle (server):
-- any part of the registry, a fixed-size part in the grade the order names.
local function getShopEntry(target, partId, grade)
    local graded = M.getGradedPart(partId)
    if graded ~= nil then
        grade = ADS_VehicleProfile.normalizeConsumableGrade(grade)
        return grade ~= nil and newConsumableEntry(target, graded, grade, true) or nil
    end
    local consumable = M.getConsumablePart(partId)
    if consumable ~= nil then
        return newConsumableEntry(target, consumable, nil, false)
    end
    local definition = ADS_Components.getComponentDefinition(partId)
    return definition ~= nil and newComponentEntry(target, definition) or nil
end

-- ==========================================================
--                          ORDER
-- ==========================================================

--- Validates and prices an order. items: {{componentId, tier, count,
--- grade}, ...} (grade: fixed-size parts bought from the shop); lines for
--- the same part, grade and tier are merged. vehicle: the vehicle the parts
--- are for, or nil with a modelTarget (any part of the registry; the vehicle
--- shop on the server). modelTarget defaults to the vehicle's model. Returns
--- the total, the merged lines {componentId, tier, grade, count, unitPrice}
--- and the number of parts, or nil and an error code.
function M.quoteOrder(vehicle, items, modelTarget)
    if type(items) ~= "table" or #items == 0 then
        return nil, M.ERRORS.EMPTY
    end
    local catalog = nil
    if hasADS(vehicle) then
        catalog = {}
        for _, entry in ipairs(M.getCatalog(vehicle, modelTarget)) do
            catalog[entry.componentId] = entry
        end
    elseif modelTarget == nil then
        return nil, M.ERRORS.INVALID
    end

    local lines, lineByKey, units, total = {}, {}, 0, 0
    for _, item in ipairs(items) do
        local count = math.floor(tonumber(item.count) or 0)
        local tier = type(item.tier) == "string" and string.upper(item.tier) or nil
        local partId = type(item.componentId) == "string" and item.componentId or nil
        local entry = nil
        if partId ~= nil and catalog ~= nil then
            entry = catalog[partId]
        elseif partId ~= nil then
            entry = getShopEntry(modelTarget, partId, item.grade)
        end
        local unitPrice = entry ~= nil and tier ~= nil and entry.prices[tier] or nil
        if count <= 0 or unitPrice == nil then
            return nil, M.ERRORS.INVALID
        end
        local key = partId .. "|" .. tostring(entry.grade or "") .. "|" .. tier
        local line = lineByKey[key]
        if line == nil then
            line = {componentId = partId, tier = tier, grade = entry.grade, count = 0, unitPrice = unitPrice}
            lineByKey[key] = line
            lines[#lines + 1] = line
        end
        line.count = line.count + count
        units = units + count
        total = total + unitPrice * count
    end
    if units > M.getMaxOrderUnits() then
        return nil, M.ERRORS.TOO_LARGE
    end
    return total, lines, units
end

-- Where a part goes when the shop delivery places are full: beside the
-- vehicle it is for, else on the first delivery place.
local function getFallbackPosition(vehicle)
    if vehicle ~= nil and vehicle.components ~= nil and vehicle.isDeleted ~= true then
        return {ADS_Utils.getDropPositionBesideVehicle(vehicle)}
    end
    local x, y, z = ADS_Utils.getStoreDeliveryFallbackPosition()
    return x ~= nil and {x, y, z} or nil
end

-- One bought part to the shop delivery place: a fixed-size part as its own
-- item in its grade, anything else in a parts box for the model (the
-- vehicle, or the model target without one).
local function deliverPart(vehicle, modelTarget, line, farmId, position)
    if M.getGradedPart(line.componentId) ~= nil then
        return ADS_ConsumablePack.spawnNewPartServer(line.componentId, line.grade,
            M.getConsumableQuality(line.tier), {
                cost = line.unitPrice,
                farmId = farmId,
                atStore = true,
                position = position
            })
    end
    return ADS_SparePartsBox.spawnBox(vehicle or modelTarget, line.componentId, line.tier, {
        cost = line.unitPrice,
        farmId = farmId,
        atStore = true,
        position = position
    })
end

--- Server only: charges the farm and delivers the parts to the shop.
--- expectedTotal is the total the buyer saw; a drifted price refuses the
--- order instead of charging a different sum. modelTarget: a purchase from
--- the vehicle shop (vehicle nil). Returns true and the number of parts, or
--- false and an error code.
function M.purchase(vehicle, items, farmId, expectedTotal, modelTarget)
    if g_server == nil then
        return false, M.ERRORS.SERVER_ONLY
    end
    local total, lines, units = M.quoteOrder(vehicle, items, modelTarget)
    if total == nil then
        return false, lines
    end
    if expectedTotal ~= nil and math.abs(total - expectedTotal) > 1 then
        return false, M.ERRORS.PRICE_CHANGED
    end
    local farm = g_farmManager ~= nil and g_farmManager:getFarmById(farmId) or nil
    if farm == nil then
        return false, M.ERRORS.PAYMENT_FAILED
    elseif getFarmBalance(farm) < total then
        return false, M.ERRORS.INSUFFICIENT_FUNDS
    end
    if not ADS_Workshop.changeFarmBalance(farmId, -total) then
        return false, M.ERRORS.PAYMENT_FAILED
    end

    local position = getFallbackPosition(vehicle)
    for _, line in ipairs(lines) do
        for _ = 1, line.count do
            deliverPart(vehicle, modelTarget, line, farmId, position)
        end
    end
    return true, units
end

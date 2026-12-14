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
--     one item per part to the shop or a free spot at the destination. Delivery
--     spots use nearby solid floors and precise obstacle geometry so empty
--     workshop interiors remain usable under a roof.
--
-- Two ways in. From a vehicle or tillage implement the equipment decides
-- which parts are listed and the size grades. From the vehicle shop there is
-- no vehicle yet: the shop's preview vehicle lists the parts on the client,
-- and the server, which has no preview, accepts any part of the registry for
-- the model: a part that does not fit costs the buyer only. Either way the
-- prices come from the model target, built from the store data alone, never
-- from the client.
--
-- Installing a bought part never bills it again: the box carries its
-- purchase cost (ADS_ServiceMaterial).
-- Canisters and canister pallets share this dealer valuation and handover;
-- their value follows remaining litres linearly rather than a part's wear curve.
-- Resale uses the current new list price of the original model/tier and a
-- resource curve; removed parts have value even with no unspent purchase cost.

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
    SERVER_ONLY = "serverOnly",
    DELIVERY_INVALID = "deliveryInvalid",
    DELIVERY_TOO_LARGE = "deliveryTooLarge",
    DELIVERY_NO_SPACE = "deliveryNoSpace"
}

-- Where the parts go: the shop delivery places (pickup), beside the vehicle
-- the parts are for, or into an own workshop of the farm. A delivery to the
-- vehicle or a workshop puts every item on its own free spot found on the
-- ground there, so it carries at most DELIVERY_MAX_UNITS items.
-- PACKAGED: picked up at the shop, packed in tri-wall pallets (flat fee per pallet).
M.DELIVERY = {STORE = 1, VEHICLE = 2, WORKSHOP = 3, PACKAGED = 4}
M.DELIVERY_MAX_UNITS = 6
-- Courier fee of a delivery to the vehicle or a workshop: a call-out charge,
-- the road distance from the shop (straight line x ROAD_FACTOR) and handling
-- per item, rounded to ROUND. Pickup at the shop is free.
M.DELIVERY_FEE = {BASE = 45, PER_KM = 35, ROAD_FACTOR = 1.3, PER_ITEM = 8, ROUND = 5}
-- Spot grid: spacing between items (the largest box is 0.8 m), free space
-- each spot needs (half extents) and how far the grid reaches.
local SLOT_SPACING = 1.4
local SLOT_HALF_EXTENTS = {0.55, 0.4, 0.55}
local SLOT_GRID_STEPS = 3
local SLOT_SIDE_ROWS = {0, 1, -1, 2, -2}
local SURFACE_PROBE_HEIGHT = 0.5
-- Packaged pickup with the shop delivery places full: tri-wall pallets go
-- on a grid around the first shop place, one pallet (1.2 x 1.0 m) per spot.
local PALLET_SPACING = 1.8
local PALLET_HALF_EXTENTS = {0.65, 0.6, 0.55}
local PALLET_GRID_STEPS = 3
local SURFACE_PROBE_DISTANCE = 6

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

function M.supportsVehicle(vehicle)
    return hasADS(vehicle) or (ADS_ImplementState ~= nil
        and (ADS_ImplementState.isSupportedTillageImplement(vehicle)
            or (ADS_ImplementState.isSupportedFrontLoader ~= nil
                and ADS_ImplementState.isSupportedFrontLoader(vehicle))))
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

-- ----------------------------------------------------------
--                       RESIDUAL VALUE
-- ----------------------------------------------------------

--- Shared by vanilla selling and dealer handover. Resource, not transient
--- stress or battery charge, determines residual value. Round once per item.
function M.getResidualValue(newPrice, resource, count)
    local ratio = math.clamp(tonumber(getConfig().SELL_PRICE_RATIO) or 0.8, 0, 1)
    local exponent = math.max(tonumber(getConfig().SELL_RESOURCE_EXPONENT) or 3, 1)
    resource = math.clamp(tonumber(resource) or 0, 0, 1)
    return roundMoney(math.max(tonumber(newPrice) or 0, 0) * ratio * resource ^ exponent
        * math.max(math.floor(tonumber(count) or 1), 0))
end

--- The catalog-based valuation shared by physical items and parts removed
--- directly into the storekeeper's sale, before a world object exists.
function M.getPartResaleInfo(target, componentId, tier, resource, grade, count)
    if tier == "USED" then tier = "OEM" end
    local price = M.getUnitPrice(target, componentId, tier, grade)
    if price == nil then return nil end
    resource = math.clamp(tonumber(resource) or 0, 0, 1)
    count = count or 1
    return {componentId = componentId, tier = tier, resource = resource,
        newPrice = price, count = count, value = M.getResidualValue(price, resource, count)}
end

--- Physical item valuation, independent of its unspent purchase cost. Old
--- boxes whose model is no longer installed fall back to that cost safely.
--- allowStored: also value a canister kept (parked) in a container.
function M.getResaleInfo(object, allowStored)
    if object == nil or object.isDeleted then return nil end
    local info
    local canister = ADS_Canisters ~= nil and ADS_Canisters.getCanisterSaleState ~= nil
        and ADS_Canisters.getCanisterSaleState(object, allowStored) or nil
    if canister ~= nil then
        info = canister
        info.tier = ADS_Utils.getNameByValue(getConfig().CONSUMABLE_PART_QUALITIES, info.quality)
        info.value = M.getResidualValue(info.newPrice * info.resource, 1, info.count)
    elseif ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object) then
        local state = ADS_SparePartsBox.getState(object)
        if state.isPreview or ADS_SparePartsBox.isReserved(object) then return nil end
        local filename = state.vehicleModel
        if NetworkUtil ~= nil and NetworkUtil.convertFromNetworkFilename ~= nil then
            filename = NetworkUtil.convertFromNetworkFilename(filename)
        end
        local storeItem = g_storeManager ~= nil and g_storeManager:getItemByXMLFilename(filename) or nil
        local target = M.createModelTarget(storeItem)
        local tier = state.tier == "USED" and "OEM" or state.tier
        info = target ~= nil and M.getPartResaleInfo(target, state.componentId, tier, state.resource) or nil
        local price = info ~= nil and info.newPrice or nil
        if price == nil and ADS_ServiceMaterial ~= nil then price = ADS_ServiceMaterial.getCost(object) end
        info = info or {componentId = state.componentId, tier = tier, resource = state.resource,
            newPrice = price or 0, count = 1}
    elseif ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(object) then
        if not ADS_ConsumablePack.isGrippable(object) and not ADS_ConsumablePack.isExtractablePallet(object) then return nil end
        local state = ADS_ConsumablePack.getPartState(object)
        if state == nil then return nil end
        local _, _, count = ADS_ConsumablePack.getSelection(object)
        local tier = ADS_Utils.getNameByValue(getConfig().CONSUMABLE_PART_QUALITIES, state.quality)
        info = tier ~= nil and M.getPartResaleInfo(nil, state.targetId, tier,
            state.health or (1 - (tonumber(state.clogging) or 0)), state.grade, count) or nil
    end
    if info ~= nil and info.value == nil then
        info.resource = math.clamp(tonumber(info.resource) or 0, 0, 1)
        info.value = M.getResidualValue(info.newPrice, info.resource, info.count)
    end
    return info
end

local function isConsumableApplicable(vehicle, partId)
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil and not hasADS(vehicle) then
        return false
    end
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
    local target = M.supportsVehicle(vehicle) and (modelTarget or M.getModelTarget(vehicle)) or nil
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
    if M.supportsVehicle(vehicle) then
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
local function deliverPart(vehicle, modelTarget, line, farmId, position, atStore, callback)
    if M.getGradedPart(line.componentId) ~= nil then
        return ADS_ConsumablePack.spawnNewPartServer(line.componentId, line.grade,
            M.getConsumableQuality(line.tier), {
                cost = line.unitPrice,
                farmId = farmId,
                atStore = atStore,
                position = position,
                callback = callback
            })
    end
    return ADS_SparePartsBox.spawnBox(vehicle or modelTarget, line.componentId, line.tier, {
        cost = line.unitPrice,
        farmId = farmId,
        atStore = atStore,
        position = position,
        callback = callback
    })
end

-- ==========================================================
--                          DELIVERY
-- ==========================================================

local function sumFlags(names)
    local mask = 0
    if CollisionFlag == nil then
        return nil
    end
    for _, name in ipairs(names) do
        if CollisionFlag[name] ~= nil then
            mask = mask + CollisionFlag[name]
        end
    end
    return mask > 0 and mask or nil
end

local slotProbe = {}

function slotProbe:onSurfaceRaycast(hitObjectId, x, y, z, distance, nx, ny, nz, subShapeIndex, shapeId)
    if hitObjectId == nil or hitObjectId == 0 then
        return true
    end
    if getHasTrigger ~= nil and (getHasTrigger(hitObjectId)
        or (shapeId ~= nil and shapeId ~= 0 and getHasTrigger(shapeId))) then
        return true
    end
    if y <= self.surfaceMaxY and (ny == nil or ny > 0) then
        self.surfaceY = math.max(self.surfaceY or -math.huge, y)
    end
    return true
end

function slotProbe:onSlotOverlap(hitObjectId)
    if getHasTrigger ~= nil and hitObjectId ~= nil and hitObjectId ~= 0 and getHasTrigger(hitObjectId) then
        return true
    end
    if hitObjectId ~= nil and hitObjectId ~= 0 and hitObjectId ~= g_terrainNode then
        self.blocked = true
        return false
    end
    return true
end

-- Start near the destination's level, below overhead roofs, while allowing a
-- raised workshop floor. Keep the highest solid upward-facing hit regardless
-- of callback order; trigger volumes and wall/ceiling faces are not support.
local function getSurfaceHeight(x, baseY, z)
    slotProbe.surfaceY = nil
    slotProbe.surfaceMaxY = baseY + SURFACE_PROBE_HEIGHT
    local mask = sumFlags({"TERRAIN", "STATIC_OBJECT", "BUILDING", "ROAD"})
    local cast = raycastAll or raycastClosest
    if cast ~= nil and mask ~= nil then
        cast(x, slotProbe.surfaceMaxY, z, 0, -1, 0, SURFACE_PROBE_DISTANCE,
            "onSurfaceRaycast", slotProbe, mask)
    end
    if slotProbe.surfaceY ~= nil then
        return slotProbe.surfaceY
    end
    return getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
end

-- Whether nothing (walls, objects, vehicles, other items) takes the space of
-- an item standing on the floor at this spot (halfExtents: SLOT_HALF_EXTENTS).
local function isSlotFree(x, y, z, rotY, halfExtents)
    halfExtents = halfExtents or SLOT_HALF_EXTENTS
    local mask = sumFlags({"STATIC_OBJECT", "BUILDING", "VEHICLE", "DYNAMIC_OBJECT", "TREE", "PLAYER"})
    if overlapBox == nil or mask == nil then
        return true
    end
    slotProbe.blocked = false
    -- A building's AABB also encloses its empty interior. Test actual geometry
    -- so only walls, low ceilings and other physical obstacles block a slot.
    overlapBox(x, y + halfExtents[2] + 0.1, z, 0, rotY, 0,
        halfExtents[1], halfExtents[2], halfExtents[3],
        "onSlotOverlap", slotProbe, mask, true, true, true, true)
    return not slotProbe.blocked
end

-- Candidate spots in the frame of a node: beside a vehicle (right side,
-- then left, two columns, rows along it), or a grid around the workshop
-- area center, nearest first.
local function getCandidateOffsets(kind, vehicle)
    local offsets = {}
    if kind == M.DELIVERY.VEHICLE then
        local size = vehicle.size or {}
        local halfWidth = (tonumber(size.width) or 3) * 0.5
        local lengthOffset = tonumber(size.lengthOffset) or 0
        for _, side in ipairs({1, -1}) do
            for column = 0, 1 do
                for _, row in ipairs(SLOT_SIDE_ROWS) do
                    offsets[#offsets + 1] = {side * (halfWidth + 1.2 + column * SLOT_SPACING),
                        lengthOffset + row * SLOT_SPACING}
                end
            end
        end
        return offsets
    end
    for ix = -SLOT_GRID_STEPS, SLOT_GRID_STEPS do
        for iz = -SLOT_GRID_STEPS, SLOT_GRID_STEPS do
            offsets[#offsets + 1] = {ix * SLOT_SPACING, iz * SLOT_SPACING, ix * ix + iz * iz}
        end
    end
    table.sort(offsets, function(a, b)
        if a[3] ~= b[3] then
            return a[3] < b[3]
        end
        return a[1] * 100 + a[2] < b[1] * 100 + b[2]
    end)
    return offsets
end

-- Node the parts are delivered to: the vehicle or the workshop area of the
-- chosen own workshop of the farm; nil when the choice is not valid.
local function getDeliveryNode(delivery, vehicle, farmId)
    local kind = delivery ~= nil and delivery.kind or M.DELIVERY.STORE
    if kind == M.DELIVERY.VEHICLE then
        return vehicle ~= nil and not vehicle.isShopTarget and vehicle.components ~= nil
            and vehicle.isDeleted ~= true and vehicle.components[1].node or nil
    elseif kind == M.DELIVERY.WORKSHOP then
        for _, workshop in ipairs(ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getFarmWorkshops(farmId) or {}) do
            if workshop.placeable == delivery.placeable then
                return workshop.point.sellTriggerNode
            end
        end
    end
    return nil
end

--- Courier fee of a delivery for units items (0 for pickup at the shop), or
--- nil when the delivery place is not valid. The distance runs from the
--- first shop delivery place to the vehicle or the workshop.
function M.getDeliveryFee(delivery, vehicle, farmId, units)
    if delivery == nil or delivery.kind == nil or delivery.kind == M.DELIVERY.STORE then
        return 0
    elseif delivery.kind == M.DELIVERY.PACKAGED then
        return M.getPackagedFee(units)
    end
    local node = getDeliveryNode(delivery, vehicle, farmId)
    if node == nil or node == 0 then
        return nil
    end
    local fee = M.DELIVERY_FEE
    local distance = 0
    local mission = g_currentMission
    local place = mission ~= nil and mission.storeSpawnPlaces ~= nil and mission.storeSpawnPlaces[1] or nil
    if place ~= nil and place.startX ~= nil and place.startZ ~= nil then
        local x, _, z = getWorldTranslation(node)
        local dx, dz = x - place.startX, z - place.startZ
        distance = math.sqrt(dx * dx + dz * dz) * fee.ROAD_FACTOR
    end
    local amount = fee.BASE + fee.PER_KM * distance / 1000 + fee.PER_ITEM * math.max(units or 0, 0)
    return math.max(math.floor(amount / fee.ROUND + 0.5) * fee.ROUND, fee.ROUND)
end

--- Parts a packed tri-wall pallet holds.
local function getPartsPerPallet()
    local pallet = ADS_TriWallPallet
    local count = pallet ~= nil and pallet.getStorageSlotCount ~= nil and pallet.getStorageSlotCount(nil) or nil
    return math.max(tonumber(count) or 24, 1)
end

--- Tri-wall pallets a packaged pickup of units parts needs.
local function getPalletCount(units)
    return math.max(math.ceil(math.max(units or 0, 1) / getPartsPerPallet()), 1)
end

--- Packaging fee of one tri-wall pallet (TRIWALL_PALLET.PACKAGED_FEE).
local function getFeePerPallet()
    local config = ADS_Config ~= nil and ADS_Config.TRIWALL_PALLET or nil
    return config ~= nil and tonumber(config.PACKAGED_FEE) or 50
end

--- Fee of a packaged pickup of units parts: PACKAGED_FEE per tri-wall
--- pallet (one pallet holds a full storage of parts).
function M.getPackagedFee(units)
    return getFeePerPallet() * getPalletCount(units)
end

--- Delivery options of an order: {kind, name, placeable}. Parts for a
--- vehicle (from the vehicle or a workshop) can also be picked up packed in
--- a tri-wall pallet or delivered to the vehicle, then every own workshop of
--- the farm.
function M.getDeliveryOptions(vehicle, farmId)
    local options = {{kind = M.DELIVERY.STORE}}
    if vehicle ~= nil and not vehicle.isShopTarget and vehicle.components ~= nil then
        if ADS_TriWallPallet ~= nil and ADS_TriWallPallet.deliverPartsServer ~= nil then
            options[#options + 1] = {kind = M.DELIVERY.PACKAGED}
        end
        options[#options + 1] = {kind = M.DELIVERY.VEHICLE}
    end
    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getFarmWorkshops ~= nil and farmId ~= nil then
        for _, workshop in ipairs(ADS_OwnWorkshop.getFarmWorkshops(farmId)) do
            options[#options + 1] = {kind = M.DELIVERY.WORKSHOP, name = workshop.name,
                placeable = workshop.placeable}
        end
    end
    return options
end

--- Server only: free spots for count items of a delivery {kind, placeable}
--- to the vehicle or a workshop of the farm: a list of {x, y, z, rotY}, or
--- nil and an error code. Spots are checked against walls, objects and each
--- other, so items never spawn into one another.
function M.findDeliverySpots(delivery, vehicle, farmId, count)
    local kind = delivery ~= nil and delivery.kind or M.DELIVERY.STORE
    local node = getDeliveryNode(delivery, vehicle, farmId)
    if node == nil or node == 0 then
        return nil, M.ERRORS.DELIVERY_INVALID
    end
    if count > M.DELIVERY_MAX_UNITS then
        return nil, M.ERRORS.DELIVERY_TOO_LARGE
    end
    local _, baseY = getWorldTranslation(node)
    local _, rotY = getWorldRotation(node)
    local spots = {}
    for _, offset in ipairs(getCandidateOffsets(kind, vehicle)) do
        if #spots >= count then
            break
        end
        local x, _, z = localToWorld(node, offset[1], 0, offset[2])
        local y = getSurfaceHeight(x, baseY, z)
        if math.abs(y - baseY) <= SURFACE_PROBE_DISTANCE and isSlotFree(x, y, z, rotY) then
            spots[#spots + 1] = {x, y + 0.15, z, rotY}
        end
    end
    if #spots < count then
        return nil, M.ERRORS.DELIVERY_NO_SPACE
    end
    return spots
end

--- Server only: spots {x, y, z} at the shop for count tri-wall pallets, used
--- when the shop delivery places are full: a grid around the first shop
--- place, nearest first, free spots before taken ones. Every pallet gets its
--- own spot; empty without shop delivery places.
function M.findShopPalletSpots(count)
    local baseX, baseY, baseZ = ADS_Utils.getStoreDeliveryFallbackPosition()
    if baseX == nil or count <= 0 then
        return {}
    end
    local candidates = {}
    for ix = -PALLET_GRID_STEPS, PALLET_GRID_STEPS do
        for iz = -PALLET_GRID_STEPS, PALLET_GRID_STEPS do
            candidates[#candidates + 1] = {ix * PALLET_SPACING, iz * PALLET_SPACING, ix * ix + iz * iz}
        end
    end
    table.sort(candidates, function(a, b)
        if a[3] ~= b[3] then
            return a[3] < b[3]
        end
        return a[1] * 100 + a[2] < b[1] * 100 + b[2]
    end)
    local free, taken = {}, {}
    for _, offset in ipairs(candidates) do
        local x, z = baseX + offset[1], baseZ + offset[2]
        local y = getSurfaceHeight(x, baseY, z)
        local spot = {x, y + 0.15, z}
        if isSlotFree(x, y, z, 0, PALLET_HALF_EXTENTS) then
            free[#free + 1] = spot
        else
            taken[#taken + 1] = spot
        end
    end
    local spots = {}
    for _, list in ipairs({free, taken}) do
        for _, spot in ipairs(list) do
            if #spots >= count then
                return spots
            end
            spots[#spots + 1] = spot
        end
    end
    return spots
end

--- Server only: charges the farm and delivers the parts to the shop.
--- expectedTotal is the total the buyer saw; a drifted price refuses the
--- order instead of charging a different sum. modelTarget: a purchase from
--- the vehicle shop (vehicle nil). delivery: {kind, placeable} (default:
--- the shop); the spots of a delivery to the vehicle or a workshop are found
--- before the farm is charged. Returns true and the number of parts, or
--- false and an error code. A packaged pickup returns true, the number of
--- parts and true, and reports once the pallets have loaded through
--- onPackaged(units, looseUnits, refund): parts of a pallet that could not be
--- made come loose at the shop and that pallet's fee is refunded.
function M.purchase(vehicle, items, farmId, expectedTotal, modelTarget, delivery, onPackaged)
    if g_server == nil then
        return false, M.ERRORS.SERVER_ONLY
    end
    local total, lines, units = M.quoteOrder(vehicle, items, modelTarget)
    if total == nil then
        return false, lines
    end
    local fee = M.getDeliveryFee(delivery, vehicle, farmId, units)
    if fee == nil then
        return false, M.ERRORS.DELIVERY_INVALID
    end
    total = total + fee
    if expectedTotal ~= nil and math.abs(total - expectedTotal) > 1 then
        return false, M.ERRORS.PRICE_CHANGED
    end
    local kind = delivery ~= nil and delivery.kind or M.DELIVERY.STORE
    local packaged = kind == M.DELIVERY.PACKAGED
    if packaged and (vehicle == nil or ADS_TriWallPallet == nil or ADS_TriWallPallet.deliverPartsServer == nil) then
        return false, M.ERRORS.DELIVERY_INVALID
    end
    local spots = nil
    if kind ~= M.DELIVERY.STORE and not packaged then
        local spotError
        spots, spotError = M.findDeliverySpots(delivery, vehicle, farmId, units)
        if spots == nil then
            return false, spotError
        end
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

    local position = spots == nil and getFallbackPosition(vehicle) or nil
    -- Packaged pickup: the parts arrive packed in tri-wall pallets at the
    -- shop (ADS_TriWallPallet.deliverPartsServer); with the shop places full
    -- each pallet gets its own spot beside them (findShopPalletSpots). The
    -- fee of every pallet that cannot be made is refunded and its parts come
    -- loose at the shop.
    if packaged then
        local palletSpots = M.findShopPalletSpots(getPalletCount(units))
        position = palletSpots[1] or position
        local parts = {}
        for _, line in ipairs(lines) do
            for _ = 1, line.count do
                parts[#parts + 1] = function(partPosition, atStore, callback)
                    return deliverPart(vehicle, modelTarget, line, farmId, partPosition or position, atStore, callback)
                end
            end
        end
        local function onDelivered(result)
            local refund = math.min(getFeePerPallet() * (result.loosePallets or 0), fee)
            if refund > 0 then
                ADS_Workshop.changeFarmBalance(farmId, refund)
            end
            if onPackaged ~= nil then
                onPackaged(units, math.min(result.looseUnits or 0, units), refund)
            end
        end
        if ADS_TriWallPallet.deliverPartsServer(farmId, parts, palletSpots, onDelivered) then
            return true, units, true
        end
        if fee > 0 then
            ADS_Workshop.changeFarmBalance(farmId, fee)
        end
        for index, spawn in ipairs(parts) do
            spawn(ADS_TriWallPallet.getLoosePartPosition ~= nil
                and ADS_TriWallPallet.getLoosePartPosition(position, index) or position, true, nil)
        end
        if onPackaged ~= nil then
            onPackaged(units, units, fee)
        end
        return true, units, true
    end
    local index = 0
    for _, line in ipairs(lines) do
        for _ = 1, line.count do
            index = index + 1
            if spots ~= nil then
                deliverPart(vehicle, modelTarget, line, farmId, spots[index], false)
            else
                deliverPart(vehicle, modelTarget, line, farmId, position, true)
            end
        end
    end
    return true, units
end

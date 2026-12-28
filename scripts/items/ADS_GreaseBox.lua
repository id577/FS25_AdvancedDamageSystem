-- ==========================================================
--  ADS_GreaseBox: open cardboard tray with up to 10 grease cartridges of one
--  quality (objects/greaseCartridge/greaseCartridgeBox.xml).
--
--  * The fill unit holds the grease of all cartridges in grams, the quality
--    tier is the fill type (fillUnit configuration 1 Lizard, 2 Original,
--    3 Premium). Each cartridge is gramsPerCartridge (400 g).
--  * Visible cartridges = ceil(fill level / gramsPerCartridge). Every quality
--    has its own group of tube shapes (one child per slot); only the group of
--    the current fill type is shown. The caps group has one child per slot.
--  * The gun is loaded straight from the box (ADS_HandTools:reloadGreaseServer
--    takes one cartridge); the empty box is removed there.
--  * With empty hands, the firm-grip action takes one loose cartridge. The
--    server deducts its grease when the grip is ready and removes an empty box.
--  * A local reload preview hides its slot and caps until the server consumes
--    it or the reload is cancelled. It never changes fill, price or saved state.
--  * Chain-oil boxes use the same fill-level, slot and extraction lifecycle.
--    Their fill is in ml. A successful grip transfers the bottle's share
--    of the box price, including the bulk discount.
-- ==========================================================

ADS_GreaseBox = {}

local SPEC = "spec_" .. g_currentModName .. ".adsGreaseBox"
local EPSILON = 0.01
local CARTRIDGE_XML = g_currentModDirectory .. "objects/greaseCartridge/greaseCartridge.xml"
local BOTTLE_XML = g_currentModDirectory .. "objects/chainService/chainOil.xml"

function ADS_GreaseBox.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function ADS_GreaseBox.initSpecialization()
    local schema = Vehicle.xmlSchema
    local key = "vehicle.adsGreaseBox"
    schema:setXMLSpecializationType("ADS_GreaseBox")
    schema:register(XMLValueType.FLOAT, key .. "#gramsPerCartridge", "Grease in one cartridge [g]", 400)
    schema:register(XMLValueType.STRING, key .. ".tubes(?)#tier", "Quality tier of this tube group (LIZARD, ORIGINAL, PREMIUM)")
    schema:register(XMLValueType.NODE_INDEX, key .. ".tubes(?)#node", "Parent of the tube shapes, one child per slot")
    schema:register(XMLValueType.NODE_INDEX, key .. "#caps", "Parent of the cap groups, one child per slot")
    schema:register(XMLValueType.NODE_INDEX, key .. "#bottleNode", "Parent of the chain-oil bottle shapes, one child per slot")
    schema:setXMLSpecializationType()
end

function ADS_GreaseBox.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_GreaseBox)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_GreaseBox)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", ADS_GreaseBox)
end

function ADS_GreaseBox.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", ADS_GreaseBox.showInfo)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", ADS_GreaseBox.getSellPrice)
end

local function getChildren(node)
    local children = {}
    if node ~= nil and node ~= 0 then
        for i = 0, getNumOfChildren(node) - 1 do
            children[#children + 1] = getChildAt(node, i)
        end
    end
    return children
end

function ADS_GreaseBox:onLoad(savegame)
    local spec = self[SPEC]
    local key = "vehicle.adsGreaseBox"
    local bottleNode = self.xmlFile:getValue(key .. "#bottleNode", nil, self.components, self.i3dMappings)
    if bottleNode ~= nil then
        spec.bottles = getChildren(bottleNode)
        spec.slotCount = #spec.bottles
        spec.mlPerBottle = ADS_Config.MAINTENANCE.CONSUMABLE_PRICING.CHAIN_OIL_BOTTLE_ML
        ADS_GreaseBox.updateCartridges(self)
        return
    end
    spec.gramsPerCartridge = math.max(self.xmlFile:getValue(key .. "#gramsPerCartridge", 400), 1)
    spec.reloadPreviewSlot = nil
    spec.groups = {}
    spec.slotCount = math.huge
    for _, groupKey in self.xmlFile:iterator(key .. ".tubes") do
        local node = self.xmlFile:getValue(groupKey .. "#node", nil, self.components, self.i3dMappings)
        if node ~= nil then
            local group = { tier = self.xmlFile:getValue(groupKey .. "#tier", "ORIGINAL"), node = node, slots = getChildren(node) }
            spec.slotCount = math.min(spec.slotCount, #group.slots)
            table.insert(spec.groups, group)
        end
    end
    spec.caps = getChildren(self.xmlFile:getValue(key .. "#caps", nil, self.components, self.i3dMappings))
    if spec.slotCount == math.huge then
        spec.slotCount = 0
    end

    ADS_GreaseBox.updateCartridges(self)
end

function ADS_GreaseBox:onLoadFinished(savegame)
    ADS_GreaseBox.updateCartridges(self)
end

function ADS_GreaseBox:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillTypeIndex, toolType, fillPositionData, appliedDelta)
    if fillUnitIndex == 1 then
        ADS_GreaseBox.updateCartridges(self)
    end
end

--- Grease in one cartridge of this box [g], or nil when it is no box.
function ADS_GreaseBox.getGramsPerCartridge(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.gramsPerCartridge or nil
end

function ADS_GreaseBox.isBottleBox(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.mlPerBottle ~= nil
end

local function getItemCount(vehicle, spec, unitAmount)
    if vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.slotCount
    end
    local level = vehicle.getFillUnitFillLevel ~= nil and vehicle:getFillUnitFillLevel(1) or 0
    return math.min(math.max(math.ceil((level - EPSILON) / unitAmount), 0), spec.slotCount)
end

--- Cartridges left in the box; a shop preview shows a full box.
function ADS_GreaseBox.getCartridgeCount(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.gramsPerCartridge ~= nil and getItemCount(vehicle, spec, spec.gramsPerCartridge) or 0
end

function ADS_GreaseBox.getBottleCount(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.mlPerBottle ~= nil and getItemCount(vehicle, spec, spec.mlPerBottle) or 0
end

local function hasStock(vehicle)
    return not vehicle.isDeleted and not vehicle.markedForDeletion
        and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0 and vehicle.propertyState ~= VehiclePropertyState.SHOP_CONFIG
        and (vehicle:getFillUnitFillLevel(1) or 0) > EPSILON
end

function ADS_GreaseBox.hasCartridge(vehicle)
    return ADS_GreaseBox.getGramsPerCartridge(vehicle) ~= nil and hasStock(vehicle)
end

function ADS_GreaseBox.hasBottle(vehicle)
    return ADS_GreaseBox.isBottleBox(vehicle) and vehicle[SPEC].slotCount > 0 and hasStock(vehicle)
end

local function onItemLoaded(_, vehicles, loadingState, arguments)
    local box, player, connection = arguments.box, arguments.player, arguments.connection
    local spec = box[SPEC]
    local function discard(item)
        spec.takePending = nil
        if item ~= nil and not item.isDeleted and not item.markedForDeletion then
            item:delete()
        end
    end

    local looseItem = vehicles ~= nil and vehicles[1] or nil
    if loadingState ~= VehicleLoadingState.OK or looseItem == nil or looseItem.isDeleted then
        discard(looseItem)
        ADS_Canisters.sendFeedback(player, connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end

    -- Keep the provisional vehicle out of the world and savegame until the
    -- player can receive its proxy, even if loading spans several frames.
    looseItem:removeFromPhysics()
    looseItem:setVisibility(false)
    local function commit(item)
        local fillType = arguments.fillType
        if not arguments.canTake(player, box)
            or box:getFillUnitFillType(1) ~= fillType or item:getFillUnitFillType(1) ~= fillType then
            return false
        end

        local boxLevel = box:getFillUnitFillLevel(1)
        local looseLevel = item:getFillUnitFillLevel(1)
        local amount = math.min(boxLevel, spec.gramsPerCartridge or spec.mlPerBottle, looseLevel)
        if amount <= EPSILON then return false end
        local excess = looseLevel - amount
        if excess > EPSILON and item:addFillUnitFillLevel(item:getOwnerFarmId(), 1, -excess, fillType,
            ToolType.UNDEFINED, nil) > -excess + EPSILON then
            return false
        end
        local removed = box:addFillUnitFillLevel(box:getOwnerFarmId(), 1, -amount, fillType, ToolType.UNDEFINED, nil)
        if removed > -amount + EPSILON then
            if removed < 0 then
                box:addFillUnitFillLevel(box:getOwnerFarmId(), 1, -removed, fillType, ToolType.UNDEFINED, nil)
            end
            return false
        end

        if spec.mlPerBottle ~= nil then
            -- The provisional bottle starts at retail price. Replace it with
            -- its share of the pack only once both volume changes succeed.
            ADS_ServiceMaterial.setCost(item, ADS_ServiceMaterial.consumeCost(box, -removed, boxLevel))
        end
        item.isVehicleSaved = true
        item:register()
        spec.takePending = nil
        if boxLevel + removed <= EPSILON then box:delete() end
        return true
    end

    if not arguments.canTake(player, box)
        or not ADS_Canisters.gripServer(player, looseItem, connection, { beforeGrip = commit, onFailed = discard }) then
        discard(looseItem)
    end
end

local function takeItemServer(box, player, connection, canTake)
    if g_server == nil or not canTake(player, box)
        or not ADS_Canisters.canTakeIntoHands(player) then
        return false
    end
    local spec = box[SPEC]
    if spec.takePending then return false end

    local fillType = box:getFillUnitFillType(1)
    local filename, fillUnitConfig
    if spec.mlPerBottle ~= nil then
        local bottleFillType = g_fillTypeManager:getFillTypeIndexByName("ADS_CHAIN_OIL")
        if bottleFillType == nil or bottleFillType == FillType.UNKNOWN or fillType ~= bottleFillType then
            return false
        end
        filename, fillUnitConfig = BOTTLE_XML, 1
    else
        local tier = ADS_Consumables.getGreaseTierByFillType(fillType)
        for id, configuredTier in ipairs(ADS_Consumables.GREASE_TYPES) do
            if configuredTier == tier then
                filename, fillUnitConfig = CARTRIDGE_XML, id
                break
            end
        end
    end
    if filename == nil then return false end

    local x, y, z = getWorldTranslation(box.rootNode)
    local data = VehicleLoadingData.new()
    data:setFilename(filename)
    data:setConfigurations({ fillUnit = fillUnitConfig })
    data:setPosition(x, y, z)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(box:getOwnerFarmId())
    data:setIsRegistered(false)
    data:setIsSaved(false)
    spec.takePending = true
    data:load(onItemLoaded, ADS_GreaseBox, {
        box = box, player = player, connection = connection, fillType = fillType, canTake = canTake
    })
    return true
end

function ADS_GreaseBox.takeCartridgeServer(box, player, connection)
    return takeItemServer(box, player, connection, ADS_Canisters.canTakeCartridgeFromBox)
end

function ADS_GreaseBox.takeBottleServer(box, player, connection)
    return takeItemServer(box, player, connection, ADS_Canisters.canTakeBottleFromBox)
end

local function getBoxTier(vehicle)
    local fillTypeIndex = vehicle:getFillUnitFillType(1)
    local tier = ADS_Consumables ~= nil and ADS_Consumables.getGreaseTierByFillType ~= nil
        and ADS_Consumables.getGreaseTierByFillType(fillTypeIndex) or nil
    if tier == nil then
        -- shop preview / empty box: the configured quality
        local fillUnit = vehicle.spec_fillUnit.fillUnits[1]
        fillTypeIndex = fillUnit.startFillTypeIndex or vehicle:getFillUnitFirstSupportedFillType(1)
        tier = ADS_Consumables ~= nil and ADS_Consumables.getGreaseTierByFillType ~= nil
            and ADS_Consumables.getGreaseTierByFillType(fillTypeIndex) or nil
    end
    return tier or "ORIGINAL"
end

--- Hide the cartridge being inserted, keeping its physical fill untouched.
function ADS_GreaseBox.setReloadPreview(vehicle, active)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil or spec.gramsPerCartridge == nil then return false end
    spec.reloadPreviewSlot = active and ADS_GreaseBox.getCartridgeCount(vehicle) or nil
    ADS_GreaseBox.updateCartridges(vehicle)
    return true
end

function ADS_GreaseBox.updateCartridges(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or vehicle.spec_fillUnit == nil or vehicle.spec_fillUnit.fillUnits == nil
        or vehicle.spec_fillUnit.fillUnits[1] == nil then
        return
    end

    if spec.bottles ~= nil then
        if ADS_Utils ~= nil and ADS_Utils.isHeadlessServer ~= nil and ADS_Utils.isHeadlessServer() then return end
        local count = ADS_GreaseBox.getBottleCount(vehicle)
        for i, node in ipairs(spec.bottles) do
            setVisibility(node, i <= count)
        end
        return
    end

    local count = ADS_GreaseBox.getCartridgeCount(vehicle)
    local tier = getBoxTier(vehicle)
    for _, group in ipairs(spec.groups) do
        setVisibility(group.node, group.tier == tier)
        for i, node in ipairs(group.slots) do
            setVisibility(node, i <= count and i ~= spec.reloadPreviewSlot)
        end
    end
    for i, node in ipairs(spec.caps) do
        setVisibility(node, i <= count and i ~= spec.reloadPreviewSlot)
    end
end

function ADS_GreaseBox.showInfo(self, superFunc, box)
    superFunc(self, box)
    local spec = self[SPEC]
    if spec ~= nil then
        local isBottleBox = spec.mlPerBottle ~= nil
        local key = isBottleBox and "ads_chain_oil_box_bottles" or "ads_grease_box_cartridges"
        local count = isBottleBox and ADS_GreaseBox.getBottleCount(self) or ADS_GreaseBox.getCartridgeCount(self)
        box:addLine(g_i18n:getText(key), string.format("%d / %d", count, spec.slotCount))
    end
end

--- A partly used box sells for its remaining items.
function ADS_GreaseBox.getSellPrice(self, superFunc)
    local price = superFunc(self)
    local spec = self[SPEC]
    if spec ~= nil and spec.slotCount > 0 then
        return price * (ADS_GreaseBox.getCartridgeCount(self) + ADS_GreaseBox.getBottleCount(self)) / spec.slotCount
    end
    return price
end

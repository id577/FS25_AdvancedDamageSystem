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
-- ==========================================================

ADS_GreaseBox = {}

local SPEC = "spec_" .. g_currentModName .. ".adsGreaseBox"
local EPSILON = 0.01
local CARTRIDGE_XML = g_currentModDirectory .. "objects/greaseCartridge/greaseCartridge.xml"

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

--- Cartridges left in the box; a shop preview shows a full box.
function ADS_GreaseBox.getCartridgeCount(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil then
        return 0
    end
    if vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.slotCount
    end
    local grams = vehicle.getFillUnitFillLevel ~= nil and vehicle:getFillUnitFillLevel(1) or 0
    return math.clamp(math.ceil((grams - EPSILON) / spec.gramsPerCartridge), 0, spec.slotCount)
end

function ADS_GreaseBox.hasCartridge(vehicle)
    return vehicle ~= nil and vehicle[SPEC] ~= nil and not vehicle.isDeleted and not vehicle.markedForDeletion
        and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0 and vehicle.propertyState ~= VehiclePropertyState.SHOP_CONFIG
        and (vehicle:getFillUnitFillLevel(1) or 0) > EPSILON
end

local function onCartridgeLoaded(_, vehicles, loadingState, arguments)
    local box, player, connection = arguments.box, arguments.player, arguments.connection
    local spec = box[SPEC]
    local function discard(cartridge)
        spec.takePending = nil
        if cartridge ~= nil and not cartridge.isDeleted and not cartridge.markedForDeletion then
            cartridge:delete()
        end
    end

    local cartridge = vehicles ~= nil and vehicles[1] or nil
    if loadingState ~= VehicleLoadingState.OK or cartridge == nil or cartridge.isDeleted then
        discard(cartridge)
        ADS_Canisters.sendFeedback(player, connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end

    -- Keep the provisional vehicle out of the world and savegame until the
    -- player can receive its proxy, even if loading spans several frames.
    cartridge:removeFromPhysics()
    cartridge:setVisibility(false)
    local function commit(item)
        local fillType = arguments.fillType
        if not ADS_Canisters.canTakeCartridgeFromBox(player, box)
            or box:getFillUnitFillType(1) ~= fillType or item:getFillUnitFillType(1) ~= fillType then
            return false
        end

        local grams = box:getFillUnitFillLevel(1)
        local cartridgeGrams = item:getFillUnitFillLevel(1)
        local amount = math.min(grams, spec.gramsPerCartridge, cartridgeGrams)
        if amount <= EPSILON then return false end
        local excess = cartridgeGrams - amount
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

        item.isVehicleSaved = true
        item:register()
        spec.takePending = nil
        if grams + removed <= EPSILON then box:delete() end
        return true
    end

    if not ADS_Canisters.canTakeCartridgeFromBox(player, box)
        or not ADS_Canisters.gripServer(player, cartridge, connection, { beforeGrip = commit, onFailed = discard }) then
        discard(cartridge)
    end
end

function ADS_GreaseBox.takeCartridgeServer(box, player, connection)
    if g_server == nil or not ADS_Canisters.canTakeCartridgeFromBox(player, box)
        or not ADS_Canisters.canTakeIntoHands(player) then
        return false
    end
    local spec = box[SPEC]
    if spec.takePending then return false end

    local fillType = box:getFillUnitFillType(1)
    local tier = ADS_Consumables.getGreaseTierByFillType(fillType)
    for id, configuredTier in ipairs(ADS_Consumables.GREASE_TYPES) do
        if configuredTier == tier then
            local x, y, z = getWorldTranslation(box.rootNode)
            local data = VehicleLoadingData.new()
            data:setFilename(CARTRIDGE_XML)
            data:setConfigurations({ fillUnit = id })
            data:setPosition(x, y, z)
            data:setPropertyState(VehiclePropertyState.OWNED)
            data:setOwnerFarmId(box:getOwnerFarmId())
            data:setIsRegistered(false)
            data:setIsSaved(false)
            spec.takePending = true
            data:load(onCartridgeLoaded, ADS_GreaseBox, { box = box, player = player, connection = connection, fillType = fillType })
            return true
        end
    end
    return false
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
    if spec == nil then return false end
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
        box:addLine(g_i18n:getText("ads_grease_box_cartridges"),
            string.format("%d / %d", ADS_GreaseBox.getCartridgeCount(self), spec.slotCount))
    end
end

--- A partly used box sells for its remaining cartridges.
function ADS_GreaseBox.getSellPrice(self, superFunc)
    local price = superFunc(self)
    local spec = self[SPEC]
    if spec ~= nil and spec.slotCount > 0 then
        return price * math.clamp(ADS_GreaseBox.getCartridgeCount(self) / spec.slotCount, 0, 1)
    end
    return price
end

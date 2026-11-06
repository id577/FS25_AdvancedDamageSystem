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
--  * A local reload preview hides its slot and caps until the server consumes
--    it or the reload is cancelled. It never changes fill, price or saved state.
-- ==========================================================

ADS_GreaseBox = {}

local SPEC = "spec_" .. g_currentModName .. ".adsGreaseBox"
local EPSILON = 0.01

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

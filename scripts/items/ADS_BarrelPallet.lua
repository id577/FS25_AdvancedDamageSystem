-- ==========================================================
--  ADS_BarrelPallet: pallet with 200 l drums of one ADS service fluid:
--  one euro pallet (<fluid>Small.xml, 1-2 drums) or a double pallet
--  (<fluid>.xml, 1-4 drums). Both are spawned by the shop entry buy_<fluid>.xml.
--
--  * Number of drums = "multipleItemPurchaseAmount" configuration.
--    onLoad sets the start fill level to drums x 200 l (a new pallet arrives
--    full, a saved one keeps its fill level) and the capacity to all places,
--    so drums can be put back from the trolley.
--  * Visible drums = ceil(fill level / 200). Hidden drums lose their collider.
--  * Label per drum follows the fill type (fluid + quality).
--  * The base uses the vanilla euro pallet visual(s), floor collisions and
--    fork trigger. Tension belts use separate CPU meshes for occupied drums.
--  * Drums are taken off / put on by ADS_OilBarrels (ADS_OilDispenser.lua). Every
--    pallet supports all ADS drum fluids: an empty pallet stays in the world, takes
--    any drum (fluids are never mixed) and can be removed by the player.
--  * The used fluids pallets (usedOil.xml, usedCoolant.xml, ADS_UsedFluids)
--    reuse this specialization: they start empty, accept only their waste
--    fill type and name themselves through infoTitleKey.
--  * Purchased waste drums are fixed cargo. Each has a separate native
--    fill unit and label, and all use the pallet's configured paint color.
--    Hand carrying also respects USED_FLUIDS.MAX_CARRY_MASS_KG for the whole
--    pallet, including drums and fluid; ordinary fluid pallets are unaffected.
-- ==========================================================

ADS_BarrelPallet = {}

local SPEC = "spec_" .. g_currentModName .. ".adsBarrelPallet"
local EPSILON = 0.01
local WASTE_DRUM_PAINT = "waste_paint"

function ADS_BarrelPallet.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function ADS_BarrelPallet.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_BarrelPallet")
    schema:register(XMLValueType.FLOAT, "vehicle.adsBarrelPallet#litersPerBarrel", "Litres per drum", 200)
    schema:register(XMLValueType.STRING, "vehicle.adsBarrelPallet#infoTitleKey", "l10n key of the info box title while drums are on the pallet")
    schema:register(XMLValueType.BOOL, "vehicle.adsBarrelPallet#independentWasteDrums", "Use one waste fill unit per drum", false)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#node", "Drum visual root")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#labels", "Parent of the drum label shapes")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#collision", "Drum collider")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#tensionBeltNode", "CPU mesh for drum tension belts")
    schema:setXMLSpecializationType()
end

function ADS_BarrelPallet.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", ADS_BarrelPallet)
end

function ADS_BarrelPallet.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", ADS_BarrelPallet.getMeshNodes)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", ADS_BarrelPallet.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeSold", ADS_BarrelPallet.getCanBeSold)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getFillUnitCapacity", ADS_BarrelPallet.getFillUnitCapacity)
end

--- The shop (MultipleItemPurchase) shows the summed capacity of its preview
--- cargo. A pallet has room for all drum places (2 or 4), so the shop showed
--- 400 l for 1 drum and 800 l for 3. The shop preview of a fresh pallet reports
--- the bought drums only; placed pallets keep the full capacity.
function ADS_BarrelPallet.getFillUnitCapacity(self, superFunc, fillUnitIndex)
    local spec = self[SPEC]
    if fillUnitIndex == 1 and spec ~= nil and spec.isPurchased and spec.count ~= nil
        and self.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.count * spec.litersPerBarrel
    end
    return superFunc(self, fillUnitIndex)
end

--- Keep vanilla access checks and apply the waste pallet's lower lifting limit.
function ADS_BarrelPallet.getCanBePickedUp(self, superFunc, byPlayer)
    if not superFunc(self, byPlayer) then
        return false
    end
    if ADS_UsedFluids.isPallet(self) then
        return self:getTotalMass() <= ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG / 1000
    end
    return true
end

function ADS_BarrelPallet.getCanBeSold(self, superFunc)
    if self[SPEC].independentWasteDrums then
        -- Filled drums must go through the dealer's waste rates.
        for index in ipairs(self:getFillUnits()) do
            if self:getFillUnitFillLevel(index) > 0 then return false end
        end
    end
    return superFunc(self)
end

function ADS_BarrelPallet:onLoad(savegame)
    local spec = self[SPEC]
    spec.litersPerBarrel = self.xmlFile:getValue("vehicle.adsBarrelPallet#litersPerBarrel", 200)
    spec.infoTitleKey = self.xmlFile:getValue("vehicle.adsBarrelPallet#infoTitleKey")
    spec.independentWasteDrums = self.xmlFile:getValue("vehicle.adsBarrelPallet#independentWasteDrums", false)
    spec.barrels = {}
    for _, key in self.xmlFile:iterator("vehicle.adsBarrelPallet.barrel") do
        local barrel = {
            node = self.xmlFile:getValue(key .. "#node", nil, self.components, self.i3dMappings),
            labels = self.xmlFile:getValue(key .. "#labels", nil, self.components, self.i3dMappings),
            collision = self.xmlFile:getValue(key .. "#collision", nil, self.components, self.i3dMappings),
            tensionBeltNode = self.xmlFile:getValue(key .. "#tensionBeltNode", nil, self.components, self.i3dMappings)
        }
        if barrel.node ~= nil then
            ADS_OilBarrels.initCollision(barrel)
            table.insert(spec.barrels, barrel)
            if spec.independentWasteDrums and self.isClient and barrel.labels ~= nil and barrel.labels ~= 0 then
                for i = 0, getNumOfChildren(barrel.labels) - 1 do
                    local child = getChildAt(barrel.labels, i)
                    if getName(child) == "barrel_drum_" .. WASTE_DRUM_PAINT then
                        setMaterialSlotName(child, 0, "adsWasteDrumPaint")
                        break
                    end
                end
            end
        end
    end

    if spec.independentWasteDrums then
        ADS_BarrelPallet.updateBarrels(self)
        return
    end

    -- the amount configuration names are "1".."4": the configuration id is the drum count
    local amount = self.configurations ~= nil and self.configurations["multipleItemPurchaseAmount"] or nil
    spec.count = math.clamp(amount or #spec.barrels, 1, math.max(#spec.barrels, 1))

    -- Every pallet has room for all its drum places, so a drum taken to the
    -- trolley can be put back even on a pallet bought with fewer drums.
    local fillUnit = self.spec_fillUnit ~= nil and self.spec_fillUnit.fillUnits[1] or nil
    if fillUnit ~= nil then
        fillUnit.capacity = math.max(#spec.barrels, 1) * spec.litersPerBarrel
        -- fresh fluid pallets arrive full; used fluid pallets start empty
        spec.isPurchased = fillUnit.startFillLevel ~= nil
        if spec.isPurchased then
            fillUnit.startFillLevel = spec.count * spec.litersPerBarrel
        end
    end

    ADS_BarrelPallet.updateBarrels(self)
end

function ADS_BarrelPallet:onLoadFinished(savegame)
    ADS_BarrelPallet.updateBarrels(self)
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
    end
end

function ADS_BarrelPallet:onDelete()
    ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
end

function ADS_BarrelPallet:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillTypeIndex, toolType, fillPositionData, appliedDelta)
    if fillUnitIndex == 1 or self[SPEC].independentWasteDrums then
        ADS_BarrelPallet.updateBarrels(self)
    end
end

--- Physical colliders do not retain CPU geometry; use the dedicated drum hulls.
function ADS_BarrelPallet.getMeshNodes(self, superFunc)
    local nodes = {}
    for _, node in ipairs(superFunc(self)) do
        table.insert(nodes, node)
    end
    local spec = self[SPEC]
    if spec ~= nil and spec.barrels ~= nil then
        for i = 1, ADS_BarrelPallet.getBarrelCount(self) do
            local node = spec.barrels[i].tensionBeltNode
            if node ~= nil and node ~= 0 then
                table.insert(nodes, node)
            end
        end
    end
    return nodes
end

--- Info box title (replaces the generic "Pallet", see ADS_Canisters). The
--- fluid is already named by the fill level line below it; a pallet with its
--- own infoTitleKey (used fluids) uses it while drums are on it.
function ADS_BarrelPallet.getInfoBoxTitle(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil then
        return nil
    end
    if ADS_BarrelPallet.getBarrelCount(vehicle) == 0 then
        return g_i18n:getText("ads_infohud_pallet_empty")
    end
    return g_i18n:getText(spec.infoTitleKey or "ads_infohud_pallet_barrels")
end

function ADS_BarrelPallet.getBarrelCount(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil then
        return 0
    end
    if spec.independentWasteDrums then return #vehicle:getFillUnits() end
    if vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.count
    end
    local liters = vehicle.getFillUnitFillLevel ~= nil and vehicle:getFillUnitFillLevel(1) or 0
    return math.clamp(math.ceil((liters - EPSILON) / spec.litersPerBarrel), 0, #spec.barrels)
end

function ADS_BarrelPallet.getWasteDrumCollider(vehicle, index)
    local spec = vehicle[SPEC]
    if spec == nil or not spec.independentWasteDrums or index > ADS_BarrelPallet.getBarrelCount(vehicle) then return nil end
    local barrel = spec.barrels[index]
    return barrel ~= nil and barrel.collision or nil
end

function ADS_BarrelPallet.updateBarrels(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or vehicle.spec_fillUnit == nil or vehicle.spec_fillUnit.fillUnits == nil
        or vehicle.spec_fillUnit.fillUnits[1] == nil then
        return
    end
    local count = ADS_BarrelPallet.getBarrelCount(vehicle)
    if spec.independentWasteDrums then
        for i, barrel in ipairs(spec.barrels) do
            local visible = i <= count
            local fillType = visible and vehicle:getFillUnitFillLevel(i) > 0 and vehicle:getFillUnitFillType(i) or nil
            setVisibility(barrel.node, visible)
            ADS_OilBarrels.setLabels(barrel.labels, ADS_OilBarrels.getLabelKey(fillType), visible, WASTE_DRUM_PAINT)
            ADS_OilBarrels.setCollisionEnabled(barrel, visible)
        end
        return
    end
    local fillTypeIndex = vehicle:getFillUnitFillType(1)
    if fillTypeIndex == nil or fillTypeIndex == FillType.UNKNOWN then
        -- shop preview / empty pallet: the configured fluid and quality
        local fillUnit = vehicle.spec_fillUnit.fillUnits[1]
        fillTypeIndex = fillUnit.startFillTypeIndex or vehicle:getFillUnitFirstSupportedFillType(1)
    end
    local labelKey = ADS_OilBarrels.getLabelKey(fillTypeIndex)
    for i, barrel in ipairs(spec.barrels) do
        local visible = i <= count
        setVisibility(barrel.node, visible)
        ADS_OilBarrels.setLabels(barrel.labels, labelKey, visible)
        ADS_OilBarrels.setCollisionEnabled(barrel, visible)
    end
end

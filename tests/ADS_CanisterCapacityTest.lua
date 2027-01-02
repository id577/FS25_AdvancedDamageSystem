-- Different canister sizes share fluid, grip and price rules without bulk discounts.
-- Run from the mod root: python tests/run_tests.py ADS_CanisterCapacityTest.lua
g_currentModName = "ADS"
g_currentModDirectory = "/mod/"
MathUtil = { round = function(value) return math.floor(value + 0.5) end }
StoreItemUtil = {}
ADS_Config = { MAINTENANCE = { CONSUMABLE_PRICING = { FLUID_CONTAINERS = {
    CANISTER_PRICE_STEP = 5, DRUM_PRICE_STEP = 10, DRUM_BULK_PRICE_MULTIPLIER = 0.8
} } } }
local prices = { LIZARD = 4.5, ORIGINAL = 7.5, PREMIUM = 10.5 }
local fluidPrices = {
    motorOil = prices,
    transmissionHydraulicOil = { LIZARD = 5, ORIGINAL = 8.5, PREMIUM = 12 },
    coolant = { LIZARD = 3.9, ORIGINAL = 6.5, PREMIUM = 9 }
}
ADS_Maintenance = { getFluidPricePerLiter = function(fluid, tier) return fluidPrices[fluid][tier] end }
FillType = { UNKNOWN = 0 }
local fillNames = { "ADS_MOTOR_OIL_ORIGINAL", "ADS_UTTO_OIL_ORIGINAL", "ADS_COOLANT_ORIGINAL" }
g_fillTypeManager = { getFillTypeNameByIndex = function(_, index)
    return fillNames[index]
end }
dofile("scripts/items/ADS_Canisters.lua")
local M = ADS_Canisters
local small = { xmlFilename = "/mod/objects/canister/items/motorOil.xml" }
local large = { xmlFilename = "/mod/objects/canister/items/motorOil30.xml" }
for tier, expected in ipairs({ 135, 225, 315 }) do
    assert(M.getShopPrice(large, { fillUnit = tier }) == expected, "30 l retail price follows quality")
    assert(M.getShopPrice(small, { fillUnit = tier }) == expected / 3, "10 l retail price is unchanged")
end
-- A purchase spawns one rigid carrier for 2+ items and charges for every canister.
for _, fluid in ipairs({
    {item = "motorOil", key = "motorOil"},
    {item = "uttoOil", key = "transmissionHydraulicOil"},
    {item = "coolant", key = "coolant"}
}) do
    for _, size in ipairs({10, 30}) do
        local amounts = {}
        for amount = 1, (size == 10 and 8 or 4) do amounts[amount] = {name = tostring(amount)} end
        local shop = {xmlFilename = "/mod/objects/canister/multipurchase/buy_" .. fluid.item .. (size == 30 and "30" or "") .. ".xml",
            configurations = {multipleItemPurchaseAmount = amounts}}
        local pallet = {xmlFilename = "/mod/objects/canister/pallets/" .. fluid.item .. size .. ".xml",
            configurations = {multipleItemPurchaseAmount = amounts}}
        for tier, quality in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
            local expectedUnit = math.floor(fluidPrices[fluid.key][quality] * size / 5 + 0.5) * 5
            for amount = 1, #amounts do
                local configurations = {fillUnit = tier, multipleItemPurchaseAmount = amount}
                assert(M.getShopPrice(shop, configurations) == expectedUnit * amount, "shop charges each canister")
                assert(M.getShopPrice(pallet, configurations) == expectedUnit * amount, "spawned pallet keeps the purchase price")
            end
        end
    end
end
assert(M.getShopPrice(nil, {}) == nil)
local vehicle = {
    customEnvironment = "ADS",
    configFileName = large.xmlFilename,
    getFillUnitFillType = function(self) return self.fillType or 1 end,
    getFillUnitFillLevel = function(self) return self.level end,
    getFillUnitCapacity = function() return 30 end,
    level = 30
}
assert(M.isGrippable(vehicle), "30 l canister uses the existing grip path")
assert(M.getHandToolFilenameFor(vehicle) == "/mod/objects/canister/canister30Hand.xml", "large body stays large in hand")
local index, level, capacity, info = M.getCanisterFluid(vehicle)
assert(index == 1 and level == 30 and capacity == 30 and info.consumableKey == "motorOil")
vehicle.level = 12.5
assert(select(2, M.getCanisterFluid(vehicle)) == 12.5, "partly used large canister retains its litres")
vehicle.configFileName = small.xmlFilename
assert(M.getHandToolFilenameFor(vehicle) == M.HAND_TOOL_FILENAME, "small canister keeps its existing proxy")
vehicle.configFileName = large.xmlFilename:gsub("/", "\\")
assert(M.getHandToolFilenameFor(vehicle) == "/mod/objects/canister/canister30Hand.xml", "native Windows filename resolves")
vehicle.customEnvironment = "AnotherMod"
assert(not M.isGrippable(vehicle), "foreign items cannot acquire ADS grip behavior")

-- Pour more than a small canister holds, conserving the actual source volume.
vehicle.customEnvironment, vehicle.level = "ADS", 30
vehicle.getOwnerFarmId = function() return 1 end
vehicle.addFillUnitFillLevel = function(self, _, _, delta)
    self.level = self.level + delta
    return delta
end
ToolType = { UNDEFINED = 0 }
ADS_Config.HAND_TOOLS = { CANISTER_POUR_LITERS_PER_SECOND = { motorOil = 1 } }
local target = { spec_AdvancedDamageSystem = {}, liters = 10,
    getDistanceToNode = function() return 1 end }
ADS_Consumables = {
    getFluidServiceKey = function(_, key) return key end,
    getFluidRoomLiters = function(v) return 40 - v.liters, 40, v.liters / 40 end,
    addFluidVolume = function(v, key, amount, tier)
        assert(key == "motorOil" and tier == "ORIGINAL")
        v.liters = v.liters + amount
        return amount
    end,
    raiseDirty = function() end
}
M.recordPourUse, M.syncPourLog = function() end, function() end
do
    g_i18n = {getText = function(_, key)
        if key == "ads_hint_top_up_motor_oil" then return "Top up oil in %s" end
        return key
    end}
    target.getFullName = function() return "Lintrac 130" end
    local hint, icon, notice, inputKey, title, name = M.getPourHintText("motorOil", target)
    assert(hint == "Top up oil in Lintrac 130" and icon:find("motorOil.dds", 1, true))
    assert(not notice and not inputKey and title == "ads_action_top_up_motor_oil" and name == "Lintrac 130")
    ADS_Consumables.hasSeparateHydraulicOil = function() return true end
    assert(select(5, M.getPourHintText("transmissionHydraulicOil", target)) == "ads_action_top_up_transmission_oil")
    ADS_Consumables.hasSeparateHydraulicOil = nil
    target.getFullName, g_i18n = nil, nil
end
ADS_ServicePoints = {isFluidAccessWithinReach = function() return true end}
ADS_Workshop = {canUseServiceTools = function() return true end}
local dirtyWrites = 0
local spec = { isPouring = true, vehicle = vehicle, pourVehicle = target,
    pourPlayer = { rootNode = 1 }, pourConsumableKey = "motorOil", pourTier = "ORIGINAL",
    capacity = 30, dirtyFlag = 1 }
local tool = { [M.HAND_TOOL_SPEC_NAME] = spec,
    getCarryingPlayer = function() return spec.pourPlayer end,
    raiseDirtyFlags = function() dirtyWrites = dirtyWrites + 1 end,
    raiseActive = function() end }
for _ = 1, 20 do M.updatePourServer(tool, 1000) end
assert(vehicle.level == 10 and target.liters == 30, "20 l transferred from the large canister")
assert(spec.fillLevel == 10 and spec.capacity == 30 and dirtyWrites == 20, "live litres retain 30 l capacity and synchronize")

-- New fluid containers retain their own price, proxy, material identity and transfer target.
for _, item in ipairs({
    { path = "uttoOil30", feature = "Utto", fluid = "transmissionHydraulicOil", fill = 2, prices = {150, 255, 360} },
    { path = "coolant30", feature = "Coolant", fluid = "coolant", fill = 3, prices = {115, 195, 270} }
}) do
    local storeItem = { xmlFilename = "/mod/objects/canister/items/" .. item.path .. ".xml" }
    for tier, price in ipairs(item.prices) do
        assert(M.getShopPrice(storeItem, {fillUnit = tier}) == price, item.path .. " price")
    end
    vehicle.configFileName, vehicle.fillType, vehicle.level = storeItem.xmlFilename, item.fill, 30
    assert(M.isGrippable(vehicle), item.path .. " grip")
    assert(M.getHandToolFilenameFor(vehicle) == "/mod/objects/canister/canister30" .. item.feature .. "Hand.xml")
    local _, _, capacity, fluid = M.getCanisterFluid(vehicle)
    assert(capacity == 30 and fluid.consumableKey == item.fluid, "correct fluid identity")
    target.liters, spec.pourConsumableKey, spec.isPouring = 10, item.fluid, true
    ADS_Config.HAND_TOOLS.CANISTER_POUR_LITERS_PER_SECOND[item.fluid] = 1
    ADS_Consumables.addFluidVolume = function(v, key, amount, tier)
        assert(key == item.fluid and tier == "ORIGINAL", "only the held container's fluid is added")
        v.liters = v.liters + amount
        return amount
    end
    for _ = 1, 20 do M.updatePourServer(tool, 1000) end
    assert(vehicle.level == 10 and target.liters == 30, item.path .. " transfers 20 of its 30 litres")
    assert(spec.fillLevel == 10 and spec.capacity == 30)
end

-- Emptying the canister stops pouring and leaves the held item available for manual disposal.
vehicle.getFillUnitFillType = function(self) return self.level > 0 and self.fillType or FillType.UNKNOWN end
vehicle.getFillUnitFirstSupportedFillType = function(self) return self.fillType end
vehicle.delete = function(self) self.isDeleted = true end
tool.delete = function(self) self.isDeleted = true end
for _ = 1, 10 do M.updatePourServer(tool, 1000) end
assert(vehicle.level == 0 and target.liters == 40, "the last litres reach the vehicle")
assert(not spec.isPouring and spec.fillLevel == 0, "pouring stops with a synchronized empty level")
assert(not spec.isReleased and not vehicle.isDeleted and not tool.isDeleted, "empty canister stays in hand")
assert(M.isGrippable(vehicle), "empty canister keeps its fluid identity")
g_server = {}
assert(M.destroyServer(nil, tool), "the held empty canister can still be destroyed manually")
assert(vehicle.isDeleted and tool.isDeleted and spec.isReleased, "manual disposal removes the canister and its proxy")
g_server = nil

-- Empty retail canisters use the native fill unit for every ADS grade. The
-- factory label comes from the original configuration even after a refill.
VehiclePropertyState = { SHOP_CONFIG = 1 }
g_i18n = { getText = function(_, key) return key end }
AdvancedDamageSystem = { sanitizeNumber = function(value, default) return tonumber(value) or default end }
streamWriteFloat32 = function(stream, value) stream[#stream + 1] = value end
streamWriteBool = streamWriteFloat32
streamReadFloat32 = function(stream) return table.remove(stream, 1) end
streamReadBool = streamReadFloat32
ADS_Utils = { isHeadlessServer = function() return false end }
g_i3DManager = { loadSharedI3DFile = function() return 1, 1 end }
getChildAt = function() return 2 end
getMaterial = function() return 1 end
setMaterialDiffuseMapFromFile = function(_, path) return path end
local nextTapeNode, tapeTextures = 10, {}
clone = function() nextTapeNode = nextTapeNode + 1; return nextTapeNode end
link = function() end
getParent = function() return 3 end
getRotation = function() return 0, 0, 0 end
getTranslation = getRotation
localToLocal = getRotation
getScale = function() return 1, 1, 1 end
setRotation = function() end
setTranslation = function() end
setScale = function() end
setShapeCastShadowmap = function() end
setVisibility = function() end
setMaterial = function(node, path) tapeTextures[node] = path end
I3DUtil = { indexToObject = function() return 4 end }
g_fillTypeManager.getFillTypeIndexByName = function(_, name)
    for index, fillName in ipairs(fillNames) do
        if fillName == name then return index end
    end
    return FillType.UNKNOWN
end
for name in pairs(M.FLUIDS) do
    if g_fillTypeManager:getFillTypeIndexByName(name) == FillType.UNKNOWN then
        fillNames[#fillNames + 1] = name
    end
end
ADS_Config.HAND_TOOLS = {POUR_STREAM = {GRAVITY = 9.81}}
ADS_Config.MAIN = {UPDATE_DELAY = 250}
dofile("scripts/items/ADS_CanisterHandTool.lua")
for _, size in ipairs({10, 30}) do
    local unit = { startFillTypeIndex = 3, supportedFillTypes = {[3] = true}, capacity = size }
    local canister = {
        typeName = "ADS.adsCanister", customEnvironment = "ADS", level = size, fillType = 3,
        isServer = true, isClient = true, dirtyWrites = 0, i3dMappings = { labelOriginal = true },
        spec_fillUnit = { fillUnits = {unit}, fillTypeChangeThreshold = 0.05 },
        ["spec_ADS.adsServiceMaterial"] = {},
        getFillUnitByIndex = function() return unit end,
        getFillUnitFillType = function(self) return self.fillType end,
        getFillUnitFillLevel = function(self) return self.level end,
        getFillUnitCapacity = function() return size end,
        getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = function(self) self.dirtyWrites = self.dirtyWrites + 1 end
    }
    ADS_ServiceMaterial.onLoad(canister)
    for index in ipairs(fillNames) do
        assert(unit.supportedFillTypes[index], "supports " .. fillNames[index])
    end
    assert(canister.spec_fillUnit.fillTypeChangeThreshold * size <= 0.001)
    local originalName = function() return "Coolant Canister (Original)" end
    assert(ADS_ServiceMaterial.getName(canister, originalName) == M.TITLE_KEY)
    canister.propertyState = VehiclePropertyState.SHOP_CONFIG
    assert(ADS_ServiceMaterial.getName(canister, originalName) == originalName())
    canister.propertyState = nil
    local material = canister["spec_ADS.adsServiceMaterial"]
    material.isNewMaterial = false
    ADS_ServiceMaterial.onLoadFinished(canister)
    assert(not material.hasCanisterTape and canister.dirtyWrites == 0, "factory canister has its original label")
    local handView = { capacity = size }
    M.bindHandTape(canister, handView, 5)
    assert(handView.tapeNode == nil, "the factory canister has no tape in hand")
    canister.fillType, canister.level = FillType.UNKNOWN, 0
    ADS_ServiceMaterial.onFillUnitFillLevelChanged(canister, 1)
    assert(material.hasCanisterTape and canister.dirtyWrites == 1, "emptying permanently marks the canister")
    local worldNode, handNode = material.tapeNode, handView.tapeNode
    local emptySuffix = size .. "_empty.dds"
    assert(tapeTextures[worldNode]:sub(-#emptySuffix) == emptySuffix and tapeTextures[worldNode] == tapeTextures[handNode],
        "empty canister shows EMPTY in the world and in hand")
    assert(ADS_ServiceMaterial.getName(canister, originalName) == M.TITLE_KEY)
    local _, emptyLevel, capacity, _, isEmpty = M.getCanisterFluid(canister)
    assert(isEmpty and emptyLevel == 0 and capacity == size)

    -- Simulate a refill or a non-original fill type restored by FillUnit.
    canister.fillType, canister.level = 1, 5
    ADS_ServiceMaterial.onFillUnitFillLevelChanged(canister, 1)
    assert(material.hasCanisterTape and canister.dirtyWrites == 1, "refilling preserves the tape without another flag change")
    local refillSuffix = size .. "_ads_motor_oil_original.dds"
    assert(tapeTextures[worldNode]:sub(-#refillSuffix) == refillSuffix and tapeTextures[worldNode] == tapeTextures[handNode],
        "refill replaces the marking with the current fluid and grade on the existing tape")
    assert(M.getFactoryFillType(canister) == 3, "the original coolant label stays on the canister")
    local fillType, level, _, info = M.getCanisterFluid(canister)
    assert(fillType == 1 and level == 5 and info.consumableKey == "motorOil")
    local held = { [M.HAND_TOOL_SPEC_NAME] = {
        canPour = true, vehicle = canister, fillTypeIndex = 3, fillLevel = 0
    } }
    local heldFillType, heldLevel = M.getHeldPourFluid(held)
    assert(heldFillType == 1 and heldLevel == 5, "a held canister reports the actual refill")

    local stored = {}
    local saveKey = "vehicles.vehicle(0)"
    local storedXml = { setValue = function(_, key, value) stored[key] = value end,
        getValue = function(_, key) return stored[key] end }
    ADS_ServiceMaterial.saveToXMLFile(canister, storedXml, saveKey .. ".ADS.adsServiceMaterial")
    local stream = {}
    ADS_ServiceMaterial.onWriteStream(canister, stream)
    material.hasCanisterTape = nil
    ADS_ServiceMaterial.onReadStream(canister, stream)
    assert(material.hasCanisterTape and #stream == 0, "a joining client receives the tape state")
    material.hasCanisterTape = nil
    ADS_ServiceMaterial.onLoad(canister, { key = saveKey, xmlFile = storedXml })
    assert(material.hasCanisterTape, "the tape remains after saving and loading a refilled canister")
    M.unbindHandTape(canister, handView)

    -- A joining player can resolve the object id before its factory unit
    -- exists. A 30 L coolant proxy has no motor oil body to fall back to.
    local visible = {}
    setVisibility = function(node, value) visible[node] = value end
    local ready = false
    canister.getIsSynchronized = function() return ready end
    canister.setVisibility = function() assert(ready) end
    canister.spec_fillUnit.fillUnits = nil
    local view = {canPour = true, visualNodes = {bodyCoolant = 71, labelCoolantOriginal = 72}}
    local proxy = {[M.HAND_TOOL_SPEC_NAME] = view, isClient = true,
        getCarryingPlayer = function() end, raiseActive = function() end}
    NetworkUtil = {getObject = function() return canister end, readNodeObjectId = function() return 13 end}
    FillTypeManager = {SEND_NUM_BITS = 5}
    streamReadUIntN = streamReadFloat32
    adsCanisterHandTool.onReadStream(proxy, {true, 1, 5, size, false}, {getIsServer = function() return true end})
    adsCanisterHandTool.onUpdate(proxy, 16)
    canister.components, canister.spec_fillUnit.fillUnits = {{}}, {unit}
    adsCanisterHandTool.onUpdate(proxy, 16)
    assert(view.vehicle == nil and not M.isParked(canister), "wait for native synchronization")
    if size == 30 then M.applyParkLocal(canister, false) end
    ready = true
    M.updatePendingParkStates(250)
    adsCanisterHandTool.onUpdate(proxy, 16)
    assert(M.isParked(canister) == (size == 10), "a newer release wins over a delayed snapshot")
    assert(view.vehicle == canister and visible[71] and visible[72], "factory body and label restored")
    assert(tapeTextures[view.tapeNode] == tapeTextures[worldNode], "held refill tape matches the world item")
    M.unbindHandTape(canister, view)
end

-- PlayerTargeter filters the physical actor. The pallet must be visible to
-- VEHICLE targeting before the existing extraction action can appear.
dofile("scripts/items/ADS_ConsumablePack.lua")
HandToolHands = {}
g_i18n = {getText = function(_, key) return key end}
local pallet = {customEnvironment = "ADS", rootNode = 99,
    ["spec_ADS.adsConsumablePack"] = {isPallet = true, remainingCount = 4,
        looseItemFilename = "/mod/objects/canister/items/motorOil30.xml"}}
-- A 200 l drum gets its own strip mesh once; later contents only swap the material.
do
    local meshes, shown = {}, nil
    local oldChild, oldClone, oldVisibility = getChildAt, clone, setVisibility
    getChildAt = function(_, index) return "mesh" .. index end
    clone = function(node) meshes[#meshes + 1] = node; return oldClone(node) end
    setVisibility = function(_, visible) shown = visible end
    setName = setName or function() end
    getMaterial = function() return 1 end
    for index, name in pairs({[M.DRUM_TAPE_PALLET] = "drumTapePallet", [M.DRUM_TAPE_TROLLEY] = "drumTapeTrolley"}) do
        local file = assert(io.open("objects/canister/drumTape.i3d", "rb"))
        local scene = file:read("*a"):match("<Scene>(.*)</Scene>")
        file:close()
        local position = 0
        for shape in scene:gmatch('<Shape name="([^"]+)"') do
            if position == index then assert(shape == name, "mesh index matches the i3d") end
            position = position + 1
        end
        local view = {}
        M.applyDrumTape(view, 50, false, nil, index)
        assert(view.tapeNode == nil, "a drum without tape creates nothing")
        meshes = {}
        M.applyDrumTape(view, 50, true, nil, index)
        assert(meshes[#meshes] == "mesh" .. index and shown == true)
        assert(tapeTextures[view.tapeNode]:find("/10_empty.dds", 1, true))
        local node, count = view.tapeNode, #meshes
        M.applyDrumTape(view, 50, true, 3, index)
        assert(view.tapeNode == node and view.tapeTexture ~= "10_empty")
        for i = count + 1, #meshes do assert(meshes[i] == "mesh0", "only the material holder is cloned") end
        M.applyDrumTape(view, 50, false, 3, index)
        assert(shown == false)
    end
    getChildAt, clone, setVisibility = oldChild, oldClone, oldVisibility
end

local actorGroup = 255
g_currentMission = {getNodeObject = function(_, node) return node == 99 and pallet or nil end}
local player = {targeter = {getClosestTargetedNodeFromType = function(_, targetType)
    assert(targetType == HandToolHands)
    return math.floor(actorGroup / 65536) % 2 == 1 and 99 or nil
end}}
assert(M.getTargetCanister(player) == nil, "default transform-group flags hide the pallet from hand targeting")
actorGroup = 0x10004
assert(M.getTargetCanister(player) == pallet, "correct actor flags enable extraction targeting")
assert(not M.isCanister(pallet) and not M.isGrippable(pallet), "extraction never grips or pours the whole carrier")
assert(M.getTakeInHandText(pallet) == "ads_canister_take_in_hand", "fluid pallet offers the canister action")
pallet.tensionMountObject = {}
assert(M.getTargetCanister(player) == nil, "strapped cargo cannot be extracted")
pallet.tensionMountObject = nil
pallet["spec_ADS.adsConsumablePack"].extractionPending = true
assert(M.getTargetCanister(player) == nil, "an extraction in flight cannot be repeated")
pallet["spec_ADS.adsConsumablePack"].extractionPending = false
pallet["spec_ADS.adsConsumablePack"].remainingCount = 0
assert(M.getTargetCanister(player) == nil, "empty pallets offer no canister")
print("ADS_CanisterCapacityTest: PASS")

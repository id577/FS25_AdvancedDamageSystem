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
vehicle.addFillUnitFillLevel = function(self, _, _, delta) self.level = self.level + delta end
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
-- PlayerTargeter filters the physical actor. The pallet must be visible to
-- VEHICLE targeting before the existing extraction action can appear.
dofile("scripts/items/ADS_ConsumablePack.lua")
HandToolHands = {}
g_i18n = {getText = function(_, key) return key end}
local pallet = {customEnvironment = "ADS", rootNode = 99,
    ["spec_ADS.adsConsumablePack"] = {isPallet = true, remainingCount = 4,
        looseItemFilename = "/mod/objects/canister/items/motorOil30.xml"}}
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

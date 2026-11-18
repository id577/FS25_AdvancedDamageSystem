-- Purchased drums stay independent in the pallet, its labels and the dealer quote.
g_currentModName, g_currentModDirectory = "ADS_TEST", "/mod/"
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 2}
FillType = {UNKNOWN = 0}
ToolType = {UNDEFINED = 1}
AdvancedDamageSystem = {WORKSHOP = {DEALER = "dealer"}}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x*x + z*z) end,
    vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, value) return tostring(value) end}

local oil, fluids = 1, 2
local names = {"ADS_USED_OIL", "ADS_USED_COOLANT"}
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) return names[index] end,
    getFillTypeIndexByName = function(_, name) return name == names[1] and oil or (name == names[2] and fluids or nil) end,
}
function getWorldTranslation(node) return node.x, 0, 0 end
function getNumOfChildren(node) return #node end
function getChildAt(node, index) return node[index + 1] end
function getName(node) return node.name end
function setVisibility(node, visible) node.visible = visible end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
local P, F, O = ADS_BarrelPallet, ADS_UsedFluids, ADS_OilBarrels

local function makeBarrel()
    return {node = {}, labels = {
        {name = "barrel_drum_waste_paint"}, {name = "barrel_drum_used_oil"},
        {name = "barrel_label_used_oil_waste"}, {name = "barrel_label_used_coolant_waste"},
    }}
end
local first, second = makeBarrel(), makeBarrel()
local units = {{fillLevel = 0, fillType = 0}}
local pallet = {
    uniqueId = "waste", rootNode = {x = 0}, customEnvironment = g_currentModName,
    propertyState = VehiclePropertyState.OWNED, spec_fillUnit = {fillUnits = units},
    [O.PALLET_SPEC] = {independentWasteDrums = true, barrels = {first, second}},
    getFillUnits = function() return units end,
    getFillUnitFillLevel = function(_, index) return units[index].fillLevel end,
    getFillUnitFillType = function(_, index) return units[index].fillType end,
    getOwnerFarmId = function() return 1 end,
    delete = function(self) self.isDeleted = true end,
}
function pallet:addFillUnitFillLevel(farm, index, delta, fillType, tool)
    assert(farm == 1 and tool == ToolType.UNDEFINED)
    if self.refuseRemoval == index and delta < 0 then return 0 end
    local unit = units[index]
    local previous = unit.fillLevel
    unit.fillLevel = math.max(0, previous + delta)
    unit.fillType = unit.fillLevel > 0 and fillType or FillType.UNKNOWN
    P.onFillUnitFillLevelChanged(self, index)
    return unit.fillLevel - previous
end
P.updateBarrels(pallet)
assert(first.node.visible and first.labels[1].visible and not second.node.visible, "one empty drum remains visible")
assert(not first.labels[2].visible and not first.labels[3].visible and not first.labels[4].visible)
assert(F.isPallet(pallet) and not F.isPallet(pallet, "oil"), "manual drums stay out of automatic collection")
assert(not O.isEmptyPallet(pallet), "the generic empty pallet action must not remove bought drums")
assert(F.getPalletAction(pallet) == nil, "empty drums have no waste handover")
assert(P.getCanBeSold(pallet, function() return true end), "empty bought drums can be sold normally")

units[2] = {fillLevel = 20, fillType = fluids}
P.onFillUnitFillLevelChanged(pallet, 2)
assert(second.node.visible and second.labels[1].visible and second.labels[4].visible,
    "the second drum can contain fluid while the first stays empty")
assert(not first.labels[3].visible and not first.labels[4].visible)
assert(not P.getCanBeSold(pallet, function() return true end), "filled drums use waste disposal")
units[1].fillLevel, units[1].fillType = 100, oil
P.onFillUnitFillLevelChanged(pallet, 1)
assert(first.labels[1].visible and first.labels[3].visible and not first.labels[4].visible,
    "the label follows the contents while the selected paint stays visible")
assert(second.labels[4].visible and not second.labels[3].visible)

O.pallets = {[pallet] = true}
local site = {spec_workshop = {sellingPoint = {sellTriggerNode = {x = 0}}}}
g_currentMission = {placeableSystem = {placeables = {site}}, connectionsToPlayer = {}}
g_localPlayer = {farmId = 1, getPosition = function() return 0, 0, 0 end}
g_server = {}
local balance, paymentAllowed = 0, true
ADS_Workshop = {
    getSiteType = function() return "dealer" end,
    isSiteAccessibleToFarm = function() return true end,
    changeFarmBalance = function(_, amount)
        if not paymentAllowed then return false end
        balance = balance + amount
        return true
    end,
}
O.validatePalletRequest = function() return true end
local quote = F.getDeliveryQuote(pallet, {pallet})
assert(#quote.pallets == 1 and quote.income == 10 and quote.expense == -6 and quote.total == 4,
    "the pallet is selected once, with oil income and other waste expenses shown separately")
local shown
ADS_DisposalDialog = {show = function(data) shown = data end}
F.showActionDialog(pallet)
assert(#shown.items == 1 and shown.items[1].object == pallet)
assert(shown.items[1].name:find("ads_filltype_used_oil", 1, true))
assert(shown.items[1].detail:find("ads_filltype_used_coolant", 1, true))

local signature = F.getQuoteSignature(quote)
units[1], units[2] = units[2], units[1]
assert(F.getQuoteSignature(F.getDeliveryQuote(pallet, {pallet})) ~= signature,
    "the quote covers the contents of each drum, even when the total stays the same")
assert(not F.deliverServer(pallet, nil, signature, {pallet}) and balance == 0 and not pallet.isDeleted)
units[1], units[2] = units[2], units[1]
pallet.refuseRemoval = 2
assert(not F.deliverServer(pallet, nil, signature, {pallet}) and balance == 0)
assert(units[1].fillLevel == 100 and units[1].fillType == oil and units[2].fillLevel == 20,
    "failed removal restores drums already emptied and does not settle the quote")
pallet.refuseRemoval = nil
paymentAllowed = false
assert(not F.deliverServer(pallet, nil, signature, {pallet}) and units[1].fillLevel == 100 and units[2].fillLevel == 20,
    "failed settlement restores both drums")
paymentAllowed = true
assert(F.deliverServer(pallet, nil, signature, {pallet}) and balance == 4 and not pallet.isDeleted)
assert(units[1].fillLevel == 0 and units[2].fillLevel == 0 and first.labels[1].visible and second.labels[1].visible)
assert(not first.labels[3].visible and not second.labels[4].visible, "manual mode leaves the empty drums and clears their labels")
assert(not F.deliverServer(pallet, nil, signature, {pallet}), "the same contents cannot be handed over twice")

pallet:addFillUnitFillLevel(1, 1, 100, oil, ToolType.UNDEFINED)
pallet:addFillUnitFillLevel(1, 2, 20, fluids, ToolType.UNDEFINED)
local manualQuote = F.getDeliveryQuote(pallet, {pallet})
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
assert(not F.deliverServer(pallet, nil, F.getQuoteSignature(manualQuote), {pallet}) and not pallet.isDeleted,
    "changing mode requires a new confirmation")
local simpleQuote = F.getDeliveryQuote(pallet, {pallet})
assert(F.deliverServer(pallet, nil, F.getQuoteSignature(simpleQuote), {pallet}) and balance == 8 and pallet.isDeleted,
    "simplified mode hands over the bought drums with their contents")


dofile("scripts/items/ADS_DrainPan.lua")
local pan = {
    ["spec_ADS_TEST.adsDrainPan"] = {},
    uniqueId = "pan", rootNode = {x = 0}, getOwnerFarmId = pallet.getOwnerFarmId,
    getFillUnits = pallet.getFillUnits, getFillUnitFillLevel = pallet.getFillUnitFillLevel,
    getFillUnitFillType = pallet.getFillUnitFillType, delete = pallet.delete,
}
function pan:addFillUnitFillLevel(farm, index, liters, fillType, tool)
    assert(farm == 1 and index == 1 and fillType == oil and tool == ToolType.UNDEFINED)
    units[index].fillLevel = units[index].fillLevel + liters
    return liters
end
O.pallets = {[pan] = true}
units[1], units[2] = {fillLevel = 20, fillType = oil}, nil
assert(F.isPallet(pan) and not F.isPallet(pan, "oil"), "the portable pan is not an automatic waste drum")
assert(F.getPalletAction(pan) == F.ACTION_DELIVER)
local panQuote = F.getDeliveryQuote(pan, {pan})
assert(panQuote.total == 2)
assert(F.deliverServer(pan, nil, F.getQuoteSignature(panQuote), {pan}))
assert(units[1].fillLevel == 0 and not pan.isDeleted and F.getPalletAction(pan) == nil,
    "the dealer empties the pan and leaves it for reuse in either drain mode")

print("ADS_WasteDrumsTest: PASS")

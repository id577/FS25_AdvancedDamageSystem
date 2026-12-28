-- Purchased drums stay independent in the pallet, its labels and the dealer quote.
dofile("scripts/ADS_Units.lua")
g_currentModName, g_currentModDirectory = "ADS_TEST", "/mod/"
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 2}
FillType = {UNKNOWN = 0}
ToolType = {UNDEFINED = 1}
AdvancedDamageSystem = {WORKSHOP = {DEALER = "dealer"}}
MathUtil = {vector2Length = function(x, z) return math.sqrt(x*x + z*z) end,
    vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, value) return tostring(value) end}

local oil, fluids, fresh = 1, 2, 3
local names = {"ADS_USED_OIL", "ADS_USED_COOLANT", "ADS_MOTOR_OIL_ORIGINAL"}
g_fillTypeManager = {
    getFillTypeNameByIndex = function(_, index) return names[index] end,
    getFillTypeIndexByName = function(_, name) return name == names[1] and oil or (name == names[2] and fluids or nil) end,
}
function getWorldTranslation(node) return node.x, 0, 0 end
function getNumOfChildren(node) return #node end
function getChildAt(node, index) return node[index + 1] end
function getName(node) return node.name end
function setVisibility(node, visible) node.visible = visible end
function getHasShaderParameter() return true end
function setShaderParameter(node, _, red) node.color = red end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/core/ADS_Inventory.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
local P, F, O = ADS_BarrelPallet, ADS_UsedFluids, ADS_OilBarrels
-- Records the handwritten text instead of cloning a label shape.
O.setTape = function(entry, _, visible, fillType) entry.tape = visible and (names[fillType] or "EMPTY") or nil end

local function makeBarrel()
    return {node = {}, labels = {
        {name = "barrel_drum_waste_paint"}, {name = "barrel_drum_used_oil"},
        {name = "barrel_label_motor_oil_original"},
    }}
end
local first, second = makeBarrel(), makeBarrel()
local units = {{fillLevel = 0, fillType = 0}}
local pallet = {
    uniqueId = "waste", rootNode = {x = 0}, configFileName = "objects/oilBarrel/wastePallet.xml", customEnvironment = g_currentModName,
    propertyState = VehiclePropertyState.OWNED, spec_fillUnit = {fillUnits = units},
    [O.PALLET_SPEC] = {paintedDrums = true, litersPerBarrel = 200, barrels = {first, second},
        paint = 1, drums = {{present = true, taped = true, cost = 0, paint = 1}}},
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
assert(first.tape == "EMPTY" and not first.labels[2].visible and not first.labels[3].visible, "tape instead of a printed label")
assert(F.isPallet(pallet) and not F.isPallet(pallet, "oil"), "manual drums stay out of automatic collection")
assert(not O.isEmptyPallet(pallet), "the generic empty pallet action must not remove bought drums")
assert(F.getPalletAction(pallet) == nil, "empty drums have no waste handover")
assert(P.getCanBeSold(pallet, function() return true end), "empty bought drums can be sold normally")

units[2] = {fillLevel = 20, fillType = fluids}
pallet[O.PALLET_SPEC].drums[2] = {present = true, taped = true, cost = 0, paint = 1}
P.onFillUnitFillLevelChanged(pallet, 2)
assert(second.node.visible and second.labels[1].visible and second.tape == "ADS_USED_COOLANT",
    "the second drum can contain fluid while the first stays empty")
assert(first.tape == "EMPTY")
assert(not P.getCanBeSold(pallet, function() return true end), "filled drums use waste disposal")
units[1].fillLevel, units[1].fillType = 100, oil
P.onFillUnitFillLevelChanged(pallet, 1)
assert(first.labels[1].visible and first.tape == "ADS_USED_OIL",
    "the tape follows the contents while the selected paint stays visible")
assert(second.tape == "ADS_USED_COOLANT")

O.pallets = {[pallet] = true}
local site = {spec_workshop = {sellingPoint = {sellTriggerNode = {x = 0}}}}
g_currentMission = {placeableSystem = {placeables = {site}}, connectionsToPlayer = {},
    showBlinkingWarning = function(self, text) self.warning = text end}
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
assert(shown.items[1].icon:find("images/icons/inventory/drumPallet.dds", 1, true), "different fluids share the inventory pallet icon")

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
-- FillUnit keeps back a last change below one network step, so the litres a
-- client confirms can be a few thousandths off. That must not block the sale.
local function confirm(oilLiters, wasteLiters)
    units[1].fillLevel, units[2].fillLevel = oilLiters, wasteLiters
    local confirmed = F.getQuoteSignature(F.getDeliveryQuote(pallet, {pallet}))
    units[1].fillLevel, units[2].fillLevel = 100, 20
    g_currentMission.warning = nil
    paymentAllowed = false
    local paid
    local change = ADS_Workshop.changeFarmBalance
    ADS_Workshop.changeFarmBalance = function(_, amount) paid = amount return false end
    F.deliverServer(pallet, nil, confirmed, {pallet})
    ADS_Workshop.changeFarmBalance, paymentAllowed = change, true
    return paid
end
assert(confirm(99.997, 20.003) == 4, "an unsent network step does not refuse the handover")
assert(g_currentMission.warning == nil)
assert(confirm(94.9999, 20) == nil and g_currentMission.warning == "ads_disposal_quote_changed",
    "really changed contents are refused with a message")
assert(confirm(99.99, 20) == nil, "a small real change still needs a new confirmation")
-- The same difference can move the rounded price by one: the server's price counts.
units[1].fillLevel = 94.998
assert(F.getDeliveryQuote(pallet, {pallet}).total == 3)
signature = F.getQuoteSignature(F.getDeliveryQuote(pallet, {pallet}))
units[1].fillLevel = 95.001
assert(F.getDeliveryQuote(pallet, {pallet}).total == 4)
assert(F.deliverServer(pallet, nil, signature, {pallet}) and balance == 4, "a rounding step passes")
balance = 0
pallet:addFillUnitFillLevel(1, 1, 100, oil, ToolType.UNDEFINED)
pallet:addFillUnitFillLevel(1, 2, 20, fluids, ToolType.UNDEFINED)
signature = F.getQuoteSignature(quote)
ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil = ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil * 1.1
assert(not F.deliverServer(pallet, nil, signature, {pallet}), "a changed price needs a new confirmation")
ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil = ADS_Config.USED_FLUIDS.PRICES.DELIVERY.oil / 1.1
assert(F.deliverServer(pallet, nil, signature, {pallet}) and balance == 4 and not pallet.isDeleted)
assert(units[1].fillLevel == 0 and units[2].fillLevel == 0 and first.labels[1].visible and second.labels[1].visible)
assert(first.tape == "EMPTY" and second.tape == "EMPTY", "manual mode leaves the empty drums with EMPTY on tape")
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

-- Fresh fluid beside the waste belongs to the player: only the waste is handed
-- over, and the pallet stays in either drain mode.
pallet.isDeleted = nil
for index = 1, 2 do units[index].fillLevel, units[index].fillType = 0, FillType.UNKNOWN end
pallet:addFillUnitFillLevel(1, 1, 100, oil, ToolType.UNDEFINED)
pallet:addFillUnitFillLevel(1, 2, 80, fresh, ToolType.UNDEFINED)
assert(first.tape == "ADS_USED_OIL" and second.tape == "ADS_MOTOR_OIL_ORIGINAL")
local mixedQuote = F.getDeliveryQuote(pallet, {pallet})
assert(mixedQuote.income == 10 and mixedQuote.expense == 0, "fresh fluid is not part of the quote")
assert(F.deliverServer(pallet, nil, F.getQuoteSignature(mixedQuote), {pallet}) and not pallet.isDeleted)
assert(units[1].fillLevel == 0 and units[2].fillLevel == 80 and units[2].fillType == fresh)
assert(F.getPalletAction(pallet) == nil, "a pallet with only fresh fluid has no waste handover")
units[2].fillLevel, units[2].fillType = 0, FillType.UNKNOWN
balance = 8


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

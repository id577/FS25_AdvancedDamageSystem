-- Used fluids in emptied factory drums: labels, saves, late join, carrying, handover and resale.
dofile("scripts/ADS_Units.lua")
local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
local B, F, O = ADS_BarrelPallet, ADS_UsedFluids, ADS_OilBarrels
local pallet, expect, near, ids = world.pallet, world.expect, world.near, world.ids
local OIL, USED_OIL, USED_FLUIDS = "ADS_MOTOR_OIL_ORIGINAL", "ADS_USED_OIL", "ADS_USED_COOLANT"
local function change(vehicle, index, liters, fluid)
    return vehicle:addFillUnitFillLevel(1, index, liters, ids[fluid or OIL])
end
function getHasShaderParameter() return false end
local function sellable() return true end
local function price() return 500 end

-- A pallet with waste in two factory drums and fresh oil in the third.
local function wastePallet(withFresh)
    local vehicle = pallet({count = withFresh and 3 or 2})
    for index = 1, 2 do change(vehicle, index, -200) end
    assert(change(vehicle, 1, 100, USED_OIL) == 100 and change(vehicle, 2, 20, USED_FLUIDS) == 20)
    function vehicle:getFillUnits() return self.spec_fillUnit.fillUnits end
    function vehicle:delete() self.isDeleted = true end
    return vehicle
end

-- ----------------------------------------------------------
--                LABELS, SAVES AND LATE JOIN
-- ----------------------------------------------------------

local server = wastePallet(true)
local shown = {"~ADS_USED_OIL 100", "~ADS_USED_COOLANT 20", OIL .. " 200", false}
expect(server, unpack(shown))
for index = 1, 2 do
    local drum = server[O.PALLET_SPEC].drums[index]
    assert(drum.origin == ids[OIL] and drum.paint == nil, "the drum stays a factory drum under the tape")
end
local restored = pallet({count = 3, savegame = world.savePallet(server)})
expect(restored, unpack(shown))
expect(pallet({count = 3, savegame = world.savePallet(restored)}), unpack(shown))

-- The litres arrive before the drum state, also on a place that is vacant by default.
B.setDrum(server, 4, {origin = ids[OIL], taped = true})
change(server, 4, 30, USED_OIL)
local client = pallet({count = 3, isServer = false})
for index, unit in ipairs(server.spec_fillUnit.fillUnits) do
    assert(change(client, index, unit.fillLevel, world.names[unit.fillType]) == unit.fillLevel, "a joining client keeps the litres")
end
local stream = {}
B.onWriteStream(server, stream, world.toClient)
B.onReadStream(client, stream, world.toServer)
assert(stream.cursor == #stream)
expect(client, shown[1], shown[2], shown[3], "~ADS_USED_OIL 30")

-- A save from before drums had their own state still loads, and its drums take waste.
local old = pallet({count = 4, savegame = {key = "vehicles.vehicle(0)", xmlFile = world.xml(), units = {{OIL, 400}}, cost = 800}})
expect(old, OIL .. " 200", OIL .. " 200", false, false)
change(old, 1, -200)
assert(change(old, 1, 10, USED_OIL) == 10 and change(old, 2, 10, USED_OIL) == 0)
expect(old, "~ADS_USED_OIL 10", OIL .. " 200", false, false)

-- ----------------------------------------------------------
--                         CARRYING
-- ----------------------------------------------------------

-- Emptied drums alone keep the vanilla limit; waste brings the limit of the other waste pallets.
local carried = pallet({places = 2, count = 1})
carried.getTotalMass = function() return 0.15 end
change(carried, 1, -200)
assert(B.getCanBePickedUp(carried, sellable, {}), "no new limit without waste")
change(carried, 1, 50, USED_OIL)
assert(not B.getCanBePickedUp(carried, sellable, {}))
carried.getTotalMass = function() return 0.09 end
assert(B.getCanBePickedUp(carried, sellable, {}))

-- ----------------------------------------------------------
--                    HANDOVER AND RESALE
-- ----------------------------------------------------------

function MathUtil.vector3Length(x, y, z) return math.sqrt(x * x + y * y + z * z) end
AdvancedDamageSystem.WORKSHOP = {DEALER = "dealer"}
local site = {spec_workshop = {sellingPoint = {sellTriggerNode = {x = 0}}}}
g_currentMission = {placeableSystem = {placeables = {site}}, showBlinkingWarning = function() end}
g_localPlayer = {farmId = 1, getPosition = function() return 0, 0, 0 end}
local balance = 0
ADS_Workshop = {
    getSiteType = function() return "dealer" end,
    isSiteAccessibleToFarm = function() return true end,
    changeFarmBalance = function(_, amount) balance = balance + amount return true end
}
O.validatePalletRequest = function() return true end

local function handOver(vehicle)
    O.pallets = {[vehicle] = true}
    assert(F.getPalletAction(vehicle) == F.ACTION_DELIVER)
    local quote = F.getDeliveryQuote(vehicle, {vehicle})
    assert(quote.income == 10 and quote.expense == -6, "used oil pays, used coolant costs, at the usual rates")
    assert(F.deliverServer(vehicle, nil, F.getQuoteSignature(quote), {vehicle}))
end

for _, isManual in ipairs({true, false}) do
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = isManual
    for _, withFresh in ipairs({true, false}) do
        balance = 0
        local vehicle = wastePallet(withFresh)
        assert(not B.getCanBeSold(vehicle, sellable), "waste is not sold with the pallet")
        assert(B.getSellPrice(vehicle, price) == (withFresh and 500 or 0), "waste gives used up drums no resale value")
        handOver(vehicle)
        assert(balance == 4 and not vehicle.isDeleted, "factory drums stay in both drain modes")
        expect(vehicle, "~EMPTY", "~EMPTY", withFresh and OIL .. " 200" or false, false)
        assert(F.getPalletAction(vehicle) == nil and not O.isEmptyPallet(vehicle))
        assert(B.getSellPrice(vehicle, price) == (withFresh and 500 or 0), "emptied drums bring no money")
        assert(change(vehicle, 1, 5, USED_FLUIDS) == 5, "and can be used again")
    end
end

-- Away from a dealer the collector empties them too.
g_currentMission.placeableSystem.placeables = {}
local vehicle = wastePallet(false)
O.pallets, balance = {[vehicle] = true}, 0
assert(F.getPalletAction(vehicle) == F.ACTION_PICKUP)
local quote = F.getPickupQuote(vehicle, {vehicle})
assert(F.pickupServer(vehicle, nil, F.getQuoteSignature(quote), {vehicle}) and balance == quote.total and not vehicle.isDeleted)
expect(vehicle, "~EMPTY", "~EMPTY", false, false)
g_currentMission.placeableSystem.placeables = {site}

-- A loose factory drum is handed over the same way.
local loose = pallet({places = 1, loose = true})
loose.getFillUnits, loose.delete = vehicle.getFillUnits, vehicle.delete
B.setDrum(loose, 1, {origin = ids[OIL], taped = true})
change(loose, 1, 100, USED_OIL)
O.pallets, balance = {[loose] = true}, 0
quote = F.getDeliveryQuote(loose, {loose})
assert(not B.getCanBeSold(loose, sellable))
assert(F.deliverServer(loose, nil, F.getQuoteSignature(quote), {loose}) and balance == 10 and not loose.isDeleted)
expect(loose, "~EMPTY")

-- In simplified mode a pallet bought with empty drums leaves with its waste, unless a factory drum stands on it.
for _, hasFactoryDrum in ipairs({false, true}) do
    local bought = pallet({places = 2, painted = true})
    bought.getFillUnits, bought.delete = vehicle.getFillUnits, vehicle.delete
    if hasFactoryDrum then B.setDrum(bought, 2, {origin = ids[OIL], taped = true}) end
    change(bought, 1, 100, USED_OIL)
    O.pallets = {[bought] = true}
    assert(F.deliverServer(bought, nil, F.getQuoteSignature(F.getDeliveryQuote(bought, {bought})), {bought}))
    assert((bought.isDeleted == true) == not hasFactoryDrum)
    if hasFactoryDrum then near(bought:getFillUnitFillLevel(1), 0) end
end

-- ==========================================================
--                    INVENTORY HANDOVER
-- ==========================================================

dofile("scripts/core/ADS_Inventory.lua")
local I = ADS_Inventory
local function inventoryDrums(v, file)
    v.configFileName = g_currentModDirectory .. "objects/oilBarrel/" .. file .. ".xml"
    v.getFillUnits, v.delete = vehicle.getFillUnits, vehicle.delete
    local basePrice = file == "looseDrum" and function() return 0 end or price
    function v:getSellPrice() return B.getSellPrice(self, basePrice) end
    function v:getIsInUse() return B.getIsInUse(self, function() return false end) end
    O.pallets, balance = {[v] = true}, 0
    return v
end
function g_currentMission:addMoney(amount) balance = balance + amount end
local function offerFor(item, signature)
    local sold, offer = I.sellItemServer(item, 1, nil, true, signature)
    assert(not sold and offer ~= nil and offer.signature ~= signature and not item.isDeleted)
    return offer
end
for _, atDealer in ipairs({false, true}) do
    g_currentMission.placeableSystem.placeables = atDealer and {site} or {}
    local mixed = inventoryDrums(wastePallet(true), "motorOil")
    local other = wastePallet(true)
    O.pallets[other] = true
    local getLevel, reads = other.getFillUnitFillLevel, 0
    function other:getFillUnitFillLevel(index)
        reads = reads + 1
        return getLevel(self, index)
    end
    local payout = atDealer and 4 or -4
    assert(I.getSellQuote(mixed).payout == payout)
    local offer = offerFor(mixed)
    assert(reads == 0 and not I.takesWasteContainer(offer), "Only the selected pallet contributes to an inventory quote")
    local getQuote = atDealer and F.getDeliveryQuote or F.getPickupQuote
    local full = getQuote(mixed)
    assert(reads > 0 and #full.pallets == 2 and full.total == 2 * payout, "The full catalog still includes both pallets")
    local selection = {mixed, other}
    local cart = getQuote(mixed, selection)
    local settle = atDealer and F.deliverServer or F.pickupServer
    local signature = F.getQuoteSignature(cart)
    other.markedForDeletion = true
    assert(not settle(mixed, nil, signature, selection) and balance == 0, "One unavailable item invalidates the entire cart")
    expect(mixed, unpack(shown))
    other.markedForDeletion = nil
    assert(offer.wasteOnly and offer.payout == payout and offer.drumLabel == "ads_infohud_pallet_barrels")
    near(offer.liters, 120)
    -- Removing fresh stock or adding waste can leave the rounded payout unchanged.
    assert(change(mixed, 3, -1) == -1)
    assert(offerFor(mixed, offer.signature).payout == payout)
    assert(change(mixed, 3, 1) == 1)
    assert(change(mixed, 1, 0.1, USED_OIL) > 0)
    assert(offerFor(mixed, offer.signature).payout == payout)
    change(mixed, 1, -0.1, USED_OIL)
    assert(balance == 0)
    expect(mixed, unpack(shown))
    assert(I.sellItemServer(mixed, 1, nil, true, offer.signature))
    assert(not mixed.isDeleted and balance == payout, "inventory settles only the selected waste")
    expect(mixed, "~EMPTY", "~EMPTY", OIL .. " 200", false)
    expect(other, unpack(shown))
    assert(not offerFor(mixed, offer.signature).wasteOnly, "a second handover cannot sell the fresh oil")
    assert(not mixed.isDeleted and balance == payout)
    local saved = world.savePallet(mixed)
    expect(pallet({count = 3, savegame = saved}), "~EMPTY", "~EMPTY", OIL .. " 200", false)

    local drum = inventoryDrums(pallet({places = 1, loose = true}), "looseDrum")
    B.setDrum(drum, 1, {origin = ids[OIL], taped = true})
    local free = offerFor(drum)
    assert(free.payout == 0 and not free.wasteOnly and free.drumLabel == "ads_waste_drum_name")
    change(drum, 1, 16.784239, USED_FLUIDS)
    local fee = atDealer and -5 or -8
    assert(I.getSellQuote(drum).payout == fee)
    local paid = offerFor(drum, free.signature)
    assert(paid.wasteOnly and paid.payout == fee and balance == 0)
    assert(paid.drumLabel == "ads_barrel_pallet_used_coolant")
    near(paid.liters, 16.784239)
    near(drum:getFillUnitFillLevel(1), 16.784239)
    assert(not I.sellItemServer(drum, 2, nil, true, paid.signature), "only the owning farm can hand over waste")
    assert(I.sellItemServer(drum, 1, nil, true, paid.signature) and balance == fee and not drum.isDeleted)
    expect(drum, "~EMPTY")
end

-- A change to simplified draining keeps the price but takes the second,
-- empty drum as well. A second manager may still see a synchronized pallet.
do
    g_currentMission.placeableSystem.placeables = {}
    local bought = inventoryDrums(pallet({places = 2, painted = true}), "wasteDrums")
    change(bought, 1, 20, USED_FLUIDS)
    function bought:delete() self.markedForDeletion = true end
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
    local retained = offerFor(bought)
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
    local taken = offerFor(bought, retained.signature)
    assert(not I.takesWasteContainer(retained) and I.takesWasteContainer(taken) and taken.payout == retained.payout)
    assert(retained.drumLabel == "ads_barrel_pallet_used_coolant" and taken.drumLabel == "ads_infohud_pallet_barrels")
    assert(taken.liters == 20 and retained.liters == taken.liters)
    local second = offerFor(bought)
    local oldQuote = F.getPickupQuote(bought, {bought})
    assert(I.sellItemServer(bought, 1, nil, true, taken.signature) and bought.markedForDeletion and balance < 0)
    assert(not I.sellItemServer(bought, 1, nil, true, second.signature))
    assert(not F.settleInventoryWasteServer(bought, oldQuote) and balance == taken.payout, "Charge only once")
end

-- One catalog entry represents a whole pallet. Only the displayed litres
-- are grouped by stream, while each drum keeps its own settlement rounding.
do
    local dialog
    ADS_DisposalDialog = {show = function(data) dialog = data end}
    function g_i18n:formatMoney(amount) return tostring(amount) end
    g_fillTypeManager.getFillTypeTitleByIndex = g_fillTypeManager.getFillTypeNameByIndex
    local four = inventoryDrums(wastePallet(true), "motorOil")
    change(four, 3, -200)
    change(four, 3, 155, USED_OIL)
    B.setDrum(four, 4, {origin = ids[OIL], taped = true})
    change(four, 4, 50, USED_FLUIDS)
    F.showActionDialog(four)
    assert(#dialog.items == 1)
    local row = dialog.items[1]
    assert(row.name == "ads_filltype_used_oil: 255.0 ads_ws_liters_unit", row.name)
    assert(row.detail == "ads_filltype_used_coolant: 70.0 ads_ws_liters_unit", row.detail)
    local cart = dialog.quoteSelection({four})
    assert(row.price == "-18" and cart.summary.total == row.price)
    assert(F.pickupServer(four, nil, cart.signature, {four}) and balance == -18 and not four.isDeleted)
    for i = 1, 4 do near(four:getFillUnitFillLevel(i), 0) end

    for _, atDealer in ipairs({true, false}) do
        g_currentMission.placeableSystem.placeables = atDealer and {site} or {}
        local bought = inventoryDrums(pallet({places = 2, painted = true}), "wasteDrums")
        change(bought, 1, 100, USED_OIL)
        ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
        F.showActionDialog(bought)
        local kept = dialog.items[1]
        local original = dialog.quoteSelection({bought})
        ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
        local taken = dialog.getItems()[1]
        assert(kept.price == taken.price and kept.name == taken.name)
        assert(not kept.detail:find("ads_disposal_take_pallet", 1, true))
        assert(taken.detail:find("ads_disposal_take_pallet", 1, true) and taken.detail:find(kept.detail, 1, true))
        assert(original.signature ~= dialog.quoteSelection({bought}).signature)
    end
end

local missing = inventoryDrums(wastePallet(true), "motorOil")
local pending = offerFor(missing)
O.pallets = {}
assert(I.getSellQuote(missing) == nil and not I.sellItemServer(missing, 1, nil, true, pending.signature),
    "a failed waste quote never falls back to selling the pallet")
assert(not missing.isDeleted and balance == 0)
expect(missing, unpack(shown))

print("ADS_FactoryDrumWasteTest: PASS")

-- Used fluids in emptied factory drums: labels, saves, late join, carrying, handover and resale.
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

print("ADS_FactoryDrumWasteTest: PASS")

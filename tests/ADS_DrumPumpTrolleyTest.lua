-- The trolley moves one physical drum with its contents, label and cost.
local world = dofile("tests/ADS_DrumFixture.lua")
local B, O, S = ADS_BarrelPallet, ADS_OilBarrels, ADS_ServiceMaterial
local pallet, trolley, expect, near, ids = world.pallet, world.trolley, world.expect, world.near, world.ids
local OIL, PREMIUM, COOLANT = "ADS_MOTOR_OIL_ORIGINAL", "ADS_MOTOR_OIL_PREMIUM", "ADS_COOLANT_ORIGINAL"
local function change(vehicle, index, liters, fluid)
    return vehicle:addFillUnitFillLevel(1, index, liters, ids[fluid or OIL])
end
local function drumOf(cart) return cart[O.DISPENSER_SPEC].drum end
local function load(source, cart) return O.transferBarrelServer(source, cart, false) end
local function unload(target, cart) return O.transferBarrelServer(target, cart, true) end

-- An opened, an empty and a full drum on four places.
local function openedPallet()
    local result = pallet({count = 3})
    change(result, 1, -80)
    change(result, 2, -200)
    S.setCost(result, 640) -- 240 for the first drum, 400 for the third
    return result
end

-- Loading: the last filled drum without a pump comes first, then the empty ones.
local source, cart = openedPallet(), trolley()
source.pumps[3] = {pallet = source}
assert(O.getTransferMode(source, cart) == O.MODE_LOAD and load(source, cart))
expect(source, false, "~EMPTY", OIL .. " 200", false)
assert(cart:getFillUnitFillLevel(1) == 120 and drumOf(cart).present and not drumOf(cart).taped and drumOf(cart).origin == ids[OIL])
near(S.getCost(cart), 240, "the drum takes its own cost along")
near(S.getCost(source), 400, "remaining cost of the pallet")
assert(source.pumps[3] ~= nil, "a drum with a pump stays on the pallet")
assert(not load(source, cart), "one drum at a time")

-- Unloading goes onto the first vacant place, whatever the other drums hold.
local mixed = pallet({places = 2, count = 1, fluid = COOLANT})
assert(O.getTransferMode(mixed, cart) == O.MODE_UNLOAD and unload(mixed, cart))
expect(mixed, COOLANT .. " 200", OIL .. " 120")
near(S.getCost(mixed, 2), 240, "cost arrives with the drum")
assert(not drumOf(cart).present and cart:getFillUnitFillLevel(1) == 0 and S.getCost(cart) == 0)
assert(not unload(mixed, cart) and O.getTransferMode(mixed, cart) == O.MODE_LOAD)

-- The player's choice wins over the automatic order; impossible choices are refused.
local chosen = openedPallet()
cart = trolley()
assert(O.transferBarrelServer(chosen, cart, false, nil, 2))
expect(chosen, OIL .. " 120", false, OIL .. " 200", false)
assert(drumOf(cart).taped and cart:getFillUnitFillLevel(1) == 0)
assert(not O.transferBarrelServer(chosen, cart, true, nil, 1), "the place is occupied")
assert(not O.transferBarrelServer(chosen, cart, true, nil, 7) and not O.transferBarrelServer(chosen, cart, false, nil, 7))
assert(O.transferBarrelServer(chosen, cart, true, nil, 4))
expect(chosen, OIL .. " 120", false, OIL .. " 200", "~EMPTY")
cart = trolley(nil, nil, {origin = COOLANT, taped = true})
assert(not O.transferBarrelServer(chosen, cart, false, nil, 4), "empty drums are not swapped")
assert(O.transferBarrelServer(chosen, cart, false, nil, 1), "a chosen filled drum is swapped although a place is vacant")
expect(chosen, "~EMPTY", false, OIL .. " 200", "~EMPTY")
chosen.pumps[3] = {pallet = chosen}
assert(not O.transferBarrelServer(chosen, trolley(), false, nil, 3), "a drum with a pump stays")

-- Purchased painted drums bring paint and waste along.
local bought, target = pallet({places = 2, painted = true}), pallet({places = 2, count = 1})
bought[O.PALLET_SPEC].drums[2].paint = 5
change(bought, 2, 50, "ADS_USED_OIL")
cart = trolley()
assert(O.getTransferMode(bought, cart) == O.MODE_LOAD and load(bought, cart))
assert(drumOf(cart).paint == 5 and drumOf(cart).taped and cart:getFillUnitFillLevel(1) == 50)
local painted, paintedStream = {key = "vehicles.vehicle(0)", xmlFile = world.xml()}, {}
ADS_OilDispenser.saveToXMLFile(cart, painted.xmlFile, painted.key .. world.trolleyKey)
local restored = trolley("ADS_USED_OIL", 50)
ADS_OilDispenser.onPostLoad(restored, painted)
assert(drumOf(restored).paint == 5 and drumOf(restored).origin == nil)
ADS_OilDispenser.onWriteStream(cart, paintedStream, world.toClient)
restored = trolley()
ADS_OilDispenser.onReadStream(restored, paintedStream, world.toServer)
assert(paintedStream.cursor == #paintedStream and drumOf(restored).paint == 5)
assert(unload(target, cart))
expect(target, OIL .. " 200", "~ADS_USED_OIL 50")
assert(target[O.PALLET_SPEC].drums[2].paint == 5 and B.getWasteDrumCollider(target, 2) ~= nil)
assert(B.getWasteDrumCollider(target, 1) ~= nil and change(target, 1, 10, "ADS_USED_OIL") == 0, "aimed at, but it holds fresh oil")
target = pallet({places = 2, savegame = world.savePallet(target)})
expect(target, OIL .. " 200", "~ADS_USED_OIL 50")
assert(target[O.PALLET_SPEC].drums[2].paint == 5 and target[O.PALLET_SPEC].drums[1].paint == nil)

-- A factory drum with waste does the same with its printed label, and stays reusable.
do
    local factory, vacant = pallet({places = 2, count = 2}), pallet({places = 2, count = 1})
    change(factory, 2, -200)
    assert(change(factory, 2, 60, "ADS_USED_COOLANT") == 60)
    local carrier = trolley()
    assert(O.transferBarrelServer(factory, carrier, false, nil, 2))
    expect(factory, OIL .. " 200", false)
    assert(B.getWasteDrumCollider(factory, 2) == nil, "a vacant place is no target")
    local save, stream = {key = "vehicles.vehicle(0)", xmlFile = world.xml()}, {}
    ADS_OilDispenser.saveToXMLFile(carrier, save.xmlFile, save.key .. world.trolleyKey)
    local loaded, joined = trolley("ADS_USED_COOLANT", 60), trolley("ADS_USED_COOLANT", 60)
    ADS_OilDispenser.onPostLoad(loaded, save)
    ADS_OilDispenser.onWriteStream(carrier, stream, world.toClient)
    ADS_OilDispenser.onReadStream(joined, stream, world.toServer)
    for _, cart in ipairs({carrier, loaded, joined}) do
        local drum = drumOf(cart)
        assert(drum.present and drum.taped and drum.origin == ids[OIL] and drum.paint == nil)
        assert(cart:getFillUnitFillType(1) == ids.ADS_USED_COOLANT and cart:getFillUnitFillLevel(1) == 60)
    end
    assert(unload(vacant, loaded))
    expect(vacant, OIL .. " 200", "~ADS_USED_COOLANT 60")
    -- On the trolley it is emptied and refilled like any other drum.
    change(carrier, 1, -60, "ADS_USED_COOLANT")
    assert(change(carrier, 1, 20, "ADS_USED_OIL") == 20 and drumOf(carrier).origin == ids[OIL])
end

-- Pushing the trolley: the nearest drum or place, without flickering between two.
g_localPlayer = {}
ADS_Workshop = {canUseServiceTools = function() return true end}
local near4 = pallet({count = 3})
for index, barrel in ipairs(near4[O.PALLET_SPEC].barrels) do barrel.node.x = index * 0.6 end
O.pallets = {[near4] = true}
cart = trolley()
cart.rootNode.x = 1.0
local _, mode, place = O.findDriverCandidate(cart)
assert(mode == O.MODE_LOAD and place == 2)
cart.rootNode.x = 1.55 -- 0.35 m to the second drum, 0.25 m to the third
assert(select(3, O.findDriverCandidate(cart)) == 3)
assert(select(3, O.findDriverCandidate(cart, near4, 2)) == 2, "a slightly nearer drum does not take over")
cart.rootNode.x = 1.7
assert(select(3, O.findDriverCandidate(cart, near4, 2)) == 3)
near4.pumps[3] = {pallet = near4}
assert(select(3, O.findDriverCandidate(cart, near4, 3)) == 2, "a drum with a pump is skipped")
cart.rootNode.x = 0.5
change(cart, 1, 100)
_, mode, place = O.findDriverCandidate(cart, near4, 2)
assert(mode == O.MODE_UNLOAD and place == 4, "a drum on the trolley goes to a vacant place")
cart.rootNode.x = 9
assert(O.findDriverCandidate(cart) == nil)
O.pallets = {}

-- An empty drum is taken when nothing else is left, and returned with its tape.
local empties = pallet({places = 2, count = 1})
change(empties, 1, -200)
cart = trolley()
assert(load(empties, cart))
expect(empties, false, false)
assert(O.isEmptyPallet(empties) and drumOf(cart).present and drumOf(cart).taped)
assert(unload(empties, cart))
expect(empties, "~EMPTY", false)

-- An empty drum is swapped for a filled one only without a vacant place.
local full = pallet({places = 2, count = 2, fluid = PREMIUM})
cart = trolley(nil, nil, {origin = OIL, taped = true})
assert(O.getTransferMode(full, cart) == O.MODE_LOAD and load(full, cart))
expect(full, PREMIUM .. " 200", "~EMPTY")
assert(full[O.PALLET_SPEC].drums[2].origin == ids[OIL], "the exchanged drum keeps its printed label")
assert(cart:getFillUnitFillLevel(1) == 200 and not drumOf(cart).taped and drumOf(cart).origin == ids[PREMIUM])
cart = trolley(nil, nil, {origin = OIL, taped = true})
assert(O.getTransferMode(pallet({places = 2, count = 1}), cart) == O.MODE_UNLOAD, "a vacant place takes the empty drum first")
local drained = pallet({places = 2, count = 2})
change(drained, 1, -200)
change(drained, 2, -200)
assert(O.getTransferMode(drained, cart) == nil, "empty drums are not swapped for each other")

-- A drum moves completely or not at all.
for _, failure in ipairs({"refuseDebit", "maxCredit"}) do
    source, cart = openedPallet(), trolley(nil, nil, {origin = COOLANT, taped = true})
    change(source, 2, 60, COOLANT)
    B.setDrum(source, 4, {origin = ids[OIL], taped = true})
    if failure == "refuseDebit" then source.refuseDebit = true else cart.maxCredit = 40 end
    assert(not load(source, cart))
    expect(source, OIL .. " 120", "~" .. COOLANT .. " 60", OIL .. " 200", "~EMPTY")
    assert(cart:getFillUnitFillLevel(1) == 0 and drumOf(cart).present and drumOf(cart).taped and drumOf(cart).origin == ids[COOLANT])
    near(S.getCost(source), 640, "cost stays with the refused drum")

    source, cart = openedPallet(), trolley(COOLANT, 70)
    S.setCost(cart, 35)
    if failure == "refuseDebit" then cart.refuseDebit = true else source.maxCredit = 40 end
    assert(not unload(source, cart))
    expect(source, OIL .. " 120", "~EMPTY", OIL .. " 200", false)
    assert(cart:getFillUnitFillLevel(1) == 70 and drumOf(cart).present and not drumOf(cart).taped)
    near(S.getCost(cart), 35, "cost stays on the trolley")
end

-- The dispensing gun empties the drum: it stays on the trolley with EMPTY on tape.
cart = trolley(OIL, 30)
change(cart, 1, -30)
assert(O.hasTrolleyDrum(cart) and drumOf(cart).taped)

-- Saving keeps an empty drum; older saves have a drum only with litres.
local file, saved = world.xml(), {key = "vehicles.vehicle(0)"}
ADS_OilDispenser.saveToXMLFile(cart, file, saved.key .. world.trolleyKey)
saved.xmlFile = file
local loaded = trolley()
ADS_OilDispenser.onPostLoad(loaded, saved)
ADS_OilDispenser.onLoadFinished(loaded, saved)
assert(drumOf(loaded).present and drumOf(loaded).taped and drumOf(loaded).origin == ids[OIL])
saved.xmlFile = world.xml()
for liters, present in pairs({[0] = false, [90] = true}) do
    loaded = trolley(liters > 0 and OIL or nil, liters)
    ADS_OilDispenser.onPostLoad(loaded, saved)
    ADS_OilDispenser.onLoadFinished(loaded, saved)
    assert(drumOf(loaded).present == present and not drumOf(loaded).taped)
end

-- Late join and live update of the trolley's drum.
local remote, stream = trolley(), {}
ADS_OilDispenser.onWriteStream(cart, stream, world.toClient)
ADS_OilDispenser.onReadStream(remote, stream, world.toServer)
assert(stream.cursor == #stream and drumOf(remote).present and drumOf(remote).taped and drumOf(remote).origin == ids[OIL])
cart.dirty = 0
assert(unload(pallet({places = 2, count = 1}), cart))
stream = {}
ADS_OilDispenser.onWriteUpdateStream(cart, stream, world.toClient, cart.dirty)
ADS_OilDispenser.onReadUpdateStream(remote, stream, 0, world.toServer)
assert(stream.cursor == #stream and not drumOf(remote).present and drumOf(remote).origin == nil)
stream = {}
ADS_OilDispenser.onWriteUpdateStream(cart, stream, world.toClient, 1)
ADS_OilDispenser.onReadUpdateStream(remote, stream, 0, world.toServer)
assert(#stream == 1, "an unrelated update has no drum payload")

-- On the ground: at the player's spot, and the drum brings everything along.
g_currentMission = {}
VehicleLoadingState = {OK = 1, FAILED = 2}
local spawn, blocked = nil, nil
function worldToLocal(_, x, y, z) return x, y, z end
VehicleLoadingData = {new = function()
    local data = {setPropertyState = function() end, setFilename = function(_, name) assert(name:find("looseDrum.xml", 1, true)) end,
        setOwnerFarmId = function(_, farmId) assert(farmId == 1) end}
    function data:setPosition(x, y, z) self.position = {x, y, z} end
    function data:load(callback, target, arguments)
        spawn = function(state)
            local loose = pallet({places = 1, loose = true})
            loose.delete = function(self) self.isDeleted = true end
            spawn = nil
            callback(target, {loose}, state or VehicleLoadingState.OK, arguments)
            return loose, self.position
        end
    end
    return data
end}
ADS_UsedFluids = ADS_UsedFluids or {}
ADS_UsedFluids.getFreeFloor = function(vehicle, _, _, extents)
    assert(vehicle == cart and extents[2] > 0.4)
    if blocked then return nil, blocked end
    return 0.02
end
local setDown = function(x, z, connection) return O.unloadToGroundServer(cart, x or 1.5, z or 0.4, connection) end
cart = trolley(OIL, 180)
S.setCost(cart, 360)
assert(setDown() and spawn ~= nil)
assert(not setDown(), "one request at a time")
assert(not unload(pallet({places = 2, count = 1}), cart), "the drum is already on its way")
change(cart, 1, -30) -- the gun still pours
local grounded, position = spawn()
assert(position[1] == 1.5 and position[2] == 0.02 and position[3] == 0.4, "where the player chose")
expect(grounded, OIL .. " 150")
assert(not drumOf(cart).present and cart:getFillUnitFillLevel(1) == 0)
near(S.getCost(grounded) + S.getCost(cart), 360, "cost arrives with the drum")
assert(not setDown(), "nothing left to set down")
assert(load(grounded, cart) and grounded.isDeleted and cart:getFillUnitFillLevel(1) == 150, "and back on the trolley")

-- A failed load, a refused transfer and a missing spot leave the drum on the trolley.
assert(setDown())
assert(spawn(VehicleLoadingState.FAILED).isDeleted and drumOf(cart).present and cart:getFillUnitFillLevel(1) == 150)
cart.refuseDebit = true
assert(setDown())
assert(spawn().isDeleted and drumOf(cart).present and cart:getFillUnitFillLevel(1) == 150)
cart.refuseDebit = nil
blocked = "object"
assert(not setDown() and spawn == nil)
blocked = nil
assert(not setDown(0.5, 0.3) and spawn == nil, "not into the trolley")
assert(not setDown(0, 2.1) and not setDown(0 / 0, 1) and spawn == nil, "not out of range")
assert(select(2, O.getGroundFloor(cart, 0, 2.1)) == "range" and select(2, O.getGroundFloor(cart, 0, 0.6)) == "trolley")
assert(O.getGroundFloor(cart, 0, 2.0) == 0.02 and O.getGroundFloor(cart, 0, 2.1, 1.5) == 0.02, "the server allows for lag")

-- Leased equipment taken back: the drum stays with the farm, the trolley goes only after it.
do
    local leased = trolley(OIL, 120)
    leased.delete = function(self) self.isDeleted = true end
    O.leaveDrumAndDeleteServer(leased)
    assert(not leased.isDeleted)
    spawn(VehicleLoadingState.FAILED)
    assert(not leased.isDeleted and drumOf(leased).present and leased:getFillUnitFillLevel(1) == 120)
    O.leaveDrumAndDeleteServer(leased)
    expect(spawn(), OIL .. " 120")
    assert(leased.isDeleted)
end

-- Only a standing trolley offers it, and its handle never does.
assert(O.canChooseGround(cart))
cart.getLastSpeed = function() return 2 end
assert(not O.canChooseGround(cart))
cart.getLastSpeed = function() return 0 end
g_inputBinding = {}
for _, name in ipairs({"setActionEventActive", "setActionEventTextVisibility", "setActionEventText"}) do g_inputBinding[name] = function() end end
local driver = cart[O.DISPENSER_SPEC]
O.pallets = {} -- the pallets above registered themselves
cart.getIsEntered, driver.barrelActionEventId = function() return true end, 1
ADS_OilDispenser.updateDriverAction(cart, driver, 1000)
assert(ADS_OilDispenser.getDriverChoice(cart) == nil, "no pallet, nothing on R")
local vacant = pallet({places = 2, count = 1})
O.pallets = {[vacant] = true}
ADS_OilDispenser.updateDriverAction(cart, driver, 1000)
local choice, choiceMode = ADS_OilDispenser.getDriverChoice(cart)
assert(choice == vacant and choiceMode == O.MODE_UNLOAD, "a pallet still takes the drum")
do
    dofile("scripts/ADS_Units.lua")
    dofile("scripts/ADS_Utils.lua")
    local card, formats = nil, 0
    InputAction = {ACTIVATE_OBJECT = "cart"}
    ADS_Hud = {showDriverActionContext = function(...) card = {...} end}
    g_fillTypeManager.getFillTypeTitleByIndex = function(_, index) return world.names[index] end
    g_i18n.formatVolume = function(_, amount, decimals)
        formats = formats + 1
        assert(decimals == 0)
        return amount .. " l"
    end
    ADS_OilDispenser.updateDriverAction(cart, driver, 16)
    assert(card[1] == OIL .. " · 150 l" and card[2] == "images/icons/service/drumPump/toPallet.dds")
    assert(card[3] == "cart" and card[4] == "ads_barrel_unload_action")
    card = nil
    ADS_OilDispenser.updateDriverAction(cart, driver, 16)
    assert(card and formats == 1, "resubmit the binding without reformatting unchanged contents")
    local from, emptyCart = openedPallet(), trolley()
    O.showDriverContext(from, emptyCart, O.MODE_LOAD, 1, O.getDriverActionText(O.MODE_LOAD))
    assert(card[1] == OIL .. " · 120 l" and card[2] == "images/icons/service/drumPump/toTrolley.dds")
    assert(card[3] == "cart" and card[4] == "ads_barrel_load_action")
    local units = ADS_Config.HUD.UNIT_SYSTEM
    ADS_Config.HUD.UNIT_SYSTEM = 2
    O.showDriverContext(from, emptyCart, O.MODE_LOAD, 1, O.getDriverActionText(O.MODE_LOAD))
    assert(card[1]:find("ads_unit_gal", 1, true), "changing units refreshes the same drum")
    ADS_Config.HUD.UNIT_SYSTEM = units
    O.showDriverContext(from, emptyCart, O.MODE_LOAD, 2, O.getDriverActionText(O.MODE_LOAD))
    assert(card[1] == "ads_waste_drum_name", "empty drums have no previous contents or quantity")
    assert(O.getDrumText(ids[OIL], 140) == OIL .. ", 140 l", "world labels retain their existing format")
    ADS_Hud, InputAction = nil, nil
end
O.pallets = {}
assert(setDown())
assert(not O.canChooseGround(cart), "already on its way")
expect(spawn(), OIL .. " 150")
assert(not O.canChooseGround(cart), "no drum left")
ADS_UsedFluids = nil

-- Native permission checks also apply through a pallet's carrier.
local mounted = pallet({places = 2, count = 1})
mounted.getDynamicMountObject = function() return {getActiveFarm = function() return 2 end} end
g_currentMission = {accessHandler = {canFarmAccess = function(_, farmId) return farmId == 1 end}}
assert(not load(mounted, trolley()))
assert(not unload(mounted, trolley(OIL, 200)))
expect(mounted, OIL .. " 200", false)

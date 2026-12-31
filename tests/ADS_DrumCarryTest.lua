-- A light drum is taken off a pallet by hand, set down or put on another pallet.
local world = dofile("tests/ADS_DrumFixture.lua")
local B, C, O, S = ADS_BarrelPallet, ADS_Canisters, ADS_OilBarrels, ADS_ServiceMaterial
local pallet, trolley, expect, ids = world.pallet, world.trolley, world.expect, world.ids
local OIL = "ADS_MOTOR_OIL_ORIGINAL"
local SPEC = O.PALLET_SPEC

VehicleLoadingState = {OK = 1, FAILED = 2}
ADS_Workshop = {canUseServiceTools = function() return true end}
local player = {rootNode = {x = 0}, farmId = 1, getIsInVehicle = function() return false end}
function player:getHeldHandTool() return self.held end

-- The loose drum is loaded later, like any vehicle in the game.
local loads = {}
VehicleLoadingData = {new = function()
    local data = {}
    for _, name in ipairs({"setPosition", "setPropertyState", "setOwnerFarmId"}) do data[name] = function() end end
    function data:setFilename(filename) self.filename = filename end
    function data:load(callback, target, arguments)
        assert(self.filename == "/mod/objects/oilBarrel/looseDrum.xml")
        loads[#loads + 1] = function(state)
            local vehicle = state == nil and world.pallet({places = 1, loose = true}) or nil
            if vehicle ~= nil then vehicle.delete = function(self) self.isDeleted = true end end
            callback(target, {vehicle}, state or VehicleLoadingState.OK, arguments)
            return vehicle
        end
    end
    return data
end}
local feedback = 0
C.sendFeedback = function() feedback = feedback + 1 end
C.gripServer = function(by, vehicle)
    assert(by == player and C.isGrippable(vehicle) and C.getHandToolFilenameFor(vehicle) == B.HAND_TOOL_FILENAME)
    player.held = {[C.HAND_TOOL_SPEC_NAME] = {}, getCanisterVehicle = function() return vehicle end}
    player.carriedHandTools = {player.held}
    return true
end
C.destroyServer = function(by, handTool)
    assert(by == player and handTool == player.held)
    handTool:getCanisterVehicle():delete()
    player.held, player.carriedHandTools = nil, nil
    return true
end

local source = pallet({places = 2, count = 2})
S.setCost(source, 800)
source:addFillUnitFillLevel(1, 2, -200, ids[OIL])
assert(not B.takeDrumServer(source, 1, player), "a filled drum is too heavy")
source.pumps[2] = {pallet = source}
assert(not B.takeDrumServer(source, 2, player), "a drum with a pump stays")
source.pumps[2] = nil
assert(feedback == 2)

-- The place stays occupied and reserved until the drum is in the hands.
assert(B.takeDrumServer(source, 2, player))
assert(not B.takeDrumServer(source, 2, player), "one request per drum")
assert(not O.transferBarrelServer(source, trolley(), false, nil, 2), "a drum being taken does not go on the trolley")
expect(source, OIL .. " 200", "~EMPTY")
table.remove(loads, 1)(VehicleLoadingState.FAILED)
expect(source, OIL .. " 200", "~EMPTY")
assert(B.takeDrumServer(source, 2, player))
local loose = table.remove(loads, 1)()
expect(source, OIL .. " 200", false)
expect(loose, "~EMPTY")
assert(loose[SPEC].drums[1].origin == ids[OIL] and S.getCost(source) == 400)
assert(B.getHeldDrum(player) == loose and not loose.isDeleted)

-- A second drum cannot be taken with full hands, also not one requested before.
local other = pallet({places = 2, painted = true})
other[SPEC].drums[2].paint = 9
assert(not B.takeDrumServer(other, 2, player))
expect(other, "~EMPTY", "~EMPTY")

-- Only a vacant place takes the drum; its loose vehicle and the grip end.
assert(not B.placeDrumServer(other, 1, player) and not B.placeDrumServer(other, 5, player))
B.setDrum(other, 1, nil)
other.getOwnerFarmId = function() return 2 end
assert(not B.placeDrumServer(other, 1, player), "another farm's pallet")
other.getOwnerFarmId = function() return 1 end
assert(B.placeDrumServer(other, 1, player) and loose.isDeleted and player.held == nil)
expect(other, "~EMPTY", "~EMPTY")
assert(other[SPEC].drums[1].paint == nil and other[SPEC].drums[1].origin == ids[OIL])
assert(not B.placeDrumServer(other, 1, player), "empty hands")

-- The hands may fill up while the drum loads: it then stays on the pallet.
assert(B.takeDrumServer(other, 2, player))
player.carriedHandTools = {{[C.HAND_TOOL_SPEC_NAME] = {}}}
loose = table.remove(loads, 1)()
player.carriedHandTools = nil
assert(loose.isDeleted)
expect(other, "~EMPTY", "~EMPTY")

-- A painted drum keeps its paint on the ground, in a save and on the trolley.
assert(B.takeDrumServer(other, 2, player))
loose = table.remove(loads, 1)()
player.held, player.carriedHandTools = nil, nil
assert(loose[SPEC].drums[1].paint == 9 and B.isCarryable(loose))
loose = pallet({places = 1, loose = true, savegame = world.savePallet(loose)})
assert(loose[SPEC].drums[1].paint == 9)
loose.delete = function(self) self.isDeleted = true end
assert(B.getSellPrice(loose, function() return 0 end) == 0)
assert(loose:addFillUnitFillLevel(1, 1, 46, ids.ADS_USED_OIL) == 46)
local function vanilla() return true end
assert(not B.isCarryable(loose) and not B.takeDrumServer(loose, 1, player), "61 kg stay on the ground")
assert(not B.getCanBePickedUp(loose, vanilla, player), "the native lift has the same limit")
loose:addFillUnitFillLevel(1, 1, -1, ids.ADS_USED_OIL)
assert(B.isCarryable(loose) and B.getCanBePickedUp(loose, vanilla, player), "59 kg can be moved")
loose.pumps[1] = {pallet = loose}
assert(not B.isCarryable(loose) and not B.getCanBePickedUp(loose, vanilla, player), "not with a pump")
loose.pumps[1] = nil
assert(not B.getCanBePickedUp(loose, function() return false end, player), "vanilla access denial")
loose:addFillUnitFillLevel(1, 1, -15, ids.ADS_USED_OIL)
assert(not B.getCanBeSold(loose, function() return true end))
local cart = trolley()
assert(O.transferBarrelServer(loose, cart, false) and loose.isDeleted, "the loose drum leaves the world")
assert(cart[O.DISPENSER_SPEC].drum.paint == 9 and cart:getFillUnitFillLevel(1) == 30)

-- A swap leaves the trolley's empty drum on the ground instead.
loose = pallet({places = 1, loose = true})
loose:addFillUnitFillLevel(1, 1, 80, ids[OIL])
cart = trolley(nil, nil, {origin = OIL, taped = true})
assert(O.transferBarrelServer(loose, cart, false) and not loose.isDeleted)
expect(loose, "~EMPTY")

-- Fluid, label, paint and cost travel with a light drum, both ways.
local used = pallet({places = 2, count = 2})
S.setCost(used, 800)
used:addFillUnitFillLevel(1, 1, -160, ids[OIL])
S.setCost(used, 80, 1)
assert(B.takeDrumServer(used, 1, player))
loose = table.remove(loads, 1)()
expect(used, false, OIL .. " 200")
expect(loose, OIL .. " 40")
world.near(S.getCost(loose), 80, "cost in the hands")
world.near(S.getCost(used), 400, "cost left on the pallet")
local target = pallet({places = 2, painted = true})
B.setDrum(target, 2, nil)
-- A refused transfer leaves the drum in the hands with everything in it.
target.maxCredit = 5
assert(not B.placeDrumServer(target, 2, player) and not loose.isDeleted)
expect(loose, OIL .. " 40")
expect(target, "~EMPTY", false)
target.maxCredit = nil
assert(B.placeDrumServer(target, 2, player) and loose.isDeleted and player.held == nil)
expect(target, "~EMPTY", OIL .. " 40")
world.near(S.getCost(target, 2), 80, "cost on the next pallet")

-- Waste keeps its painted drum; the drum stays put if its fluid cannot move.
target:addFillUnitFillLevel(1, 1, 30, ids.ADS_USED_COOLANT)
target.refuseDebit = true
assert(B.takeDrumServer(target, 1, player))
assert(table.remove(loads, 1)().isDeleted and player.held == nil)
expect(target, "~ADS_USED_COOLANT 30", OIL .. " 40")
target.refuseDebit = nil
assert(B.takeDrumServer(target, 1, player))
loose = table.remove(loads, 1)()
expect(loose, "~ADS_USED_COOLANT 30")
assert(loose[SPEC].drums[1].paint ~= nil)
player.held, player.carriedHandTools = nil, nil
local coolant = pallet({places = 1, loose = true})
B.setDrum(coolant, 1, {taped = true, paint = 1})
coolant:addFillUnitFillLevel(1, 1, 38, ids.ADS_USED_COOLANT)
assert(B.isCarryable(coolant))
coolant:addFillUnitFillLevel(1, 1, 1, ids.ADS_USED_COOLANT)
assert(not B.isCarryable(coolant), "coolant is heavier than oil")

-- Between the trolley and the hands without the ground in between.
do
    local cart = trolley(OIL, 40, {origin = OIL, taped = true})
    local spec = cart[O.DISPENSER_SPEC]
    spec.drum.paint = 7
    S.setCost(cart, 80)
    assert(B.takeDrumServer(cart, 1, player))
    assert(not B.takeDrumServer(cart, 1, player) and not O.canChooseGround(cart), "one request per drum")
    assert(spec.drum.present and spec.isUnloading, "the drum stays until its loose drum exists")
    table.remove(loads, 1)(VehicleLoadingState.FAILED)
    assert(spec.drum.present and not spec.isUnloading and cart:getFillUnitFillLevel(1) == 40)
    assert(B.takeDrumServer(cart, 1, player))
    local inHands = table.remove(loads, 1)()
    assert(B.getHeldDrum(player) == inHands and not spec.drum.present and cart:getFillUnitFillLevel(1) == 0)
    expect(inHands, "~" .. OIL .. " 40")
    assert(inHands[SPEC].drums[1].paint == 7)
    world.near(S.getCost(inHands), 80, "cost in the hands")
    assert(not B.takeDrumServer(cart, 1, player))

    -- Back on: a refused transfer keeps the drum in the hands.
    cart.maxCredit = 5
    assert(not B.placeDrumServer(cart, 1, player) and not spec.drum.present and not inHands.isDeleted)
    expect(inHands, "~" .. OIL .. " 40")
    cart.maxCredit = nil
    local far = player.rootNode.x
    player.rootNode.x = 9
    assert(not B.canPlaceDrum(cart, 1, player), "out of reach")
    player.rootNode.x = far
    cart.getOwnerFarmId = function() return 2 end
    assert(not B.placeDrumServer(cart, 1, player), "another farm's trolley")
    cart.getOwnerFarmId = function() return 1 end
    assert(B.placeDrumServer(cart, 1, player) and inHands.isDeleted and player.held == nil)
    assert(spec.drum.present and spec.drum.paint == 7 and spec.drum.taped and cart:getFillUnitFillLevel(1) == 40)
    world.near(S.getCost(cart), 80, "cost on the trolley")

    -- An empty drum moves too, a heavy one does not; an occupied trolley takes none.
    cart:addFillUnitFillLevel(1, 1, 10, ids[OIL])
    assert(not B.takeDrumServer(cart, 1, player), "50 l of oil are too heavy")
    cart:addFillUnitFillLevel(1, 1, -50, ids[OIL])
    assert(B.takeDrumServer(cart, 1, player))
    inHands = table.remove(loads, 1)()
    expect(inHands, "~EMPTY")
    assert(not B.canPlaceDrum(trolley(OIL, 40), 1, player), "a drum stands there")
    assert(B.placeDrumServer(cart, 1, player) and spec.drum.present and player.held == nil)

    -- The fluid can grow too heavy, or the player walk off, while the drum loads.
    assert(B.takeDrumServer(cart, 1, player))
    cart:addFillUnitFillLevel(1, 1, 60, ids[OIL])
    assert(table.remove(loads, 1)().isDeleted and spec.drum.present and player.held == nil)
end

-- With free hands a light drum standing beside a vacant place goes straight on it.
do
    local free = pallet({places = 2, painted = true})
    B.setDrum(free, 1, nil)
    local function standing(x, liters)
        local drum = pallet({places = 1, loose = true})
        drum:addFillUnitFillLevel(1, 1, liters, ids[OIL])
        drum[SPEC].pumpSockets[1].node.x = x
        drum.delete = function(self) self.isDeleted = true end
        return drum
    end
    local light, closer, heavy = standing(1.5, 20), standing(-1, 10), standing(0.2, 150)
    local registry = O.pallets
    O.pallets = {[free] = true, [light] = true, [closer] = true, [heavy] = true}
    assert(B.canPlaceDrum(free, 1, player) == closer, "the closest drum one person can move")
    assert(B.canPlaceDrum(free, 2, player) == nil, "an occupied place")
    closer.pumps[1] = {pallet = closer}
    assert(B.canPlaceDrum(free, 1, player) == light, "not with a pump")
    light.getOwnerFarmId = function() return 2 end
    assert(B.canPlaceDrum(free, 1, player) == nil, "not another farm's drum")
    light.getOwnerFarmId = function() return 1 end
    light[SPEC].pumpSockets[1].node.x = 2.1
    assert(B.canPlaceDrum(free, 1, player) == nil and not B.placeDrumServer(free, 1, player), "too far from the place")
    light[SPEC].pumpSockets[1].node.x = 1.9
    player.held = {[C.HAND_TOOL_SPEC_NAME] = {}, getCanisterVehicle = function() return target end}
    player.carriedHandTools = {player.held}
    assert(B.canPlaceDrum(free, 1, player) == nil, "not with something else in the hands")
    player.held, player.carriedHandTools = nil, nil
    assert(B.placeDrumServer(free, 1, player) and light.isDeleted and not closer.isDeleted)
    expect(free, "~" .. OIL .. " 20", "~EMPTY")
    O.pallets = registry
end

-- Purchased pallets are worth the painted drums that still stand on them.
local bought = pallet({places = 2, painted = true})
local function price() return 200 end
assert(B.getSellPrice(bought, price) == 200)
B.setDrum(bought, 1, nil)
assert(B.getSellPrice(bought, price) == 100)

-- Requests with their place, read in the order they were written.
InitEventClass = function() end
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(class) return {__index = class} end
NetworkUtil.writeNodeObject = function(stream, object) stream[#stream + 1] = {object, "object"} end
NetworkUtil.readNodeObject = function(stream)
    stream.cursor = (stream.cursor or 0) + 1
    assert(stream[stream.cursor][2] == "object")
    return stream[stream.cursor][1]
end
function streamWriteFloat32(stream, value) stream[#stream + 1] = value end
function streamReadFloat32(stream)
    stream.cursor = (stream.cursor or 0) + 1
    return stream[stream.cursor]
end
dofile("scripts/events/ADS_OilDispenserEvent.lua")
g_currentMission = {connectionsToPlayer = {[world.toClient] = player}}
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event)
        local stream = {}
        event:writeStream(stream, world.toServer)
        ADS_OilDispenserEvent.emptyNew():readStream(stream, world.toClient)
        assert(stream.cursor == #stream)
    end}
end}
local calls = {}
O.transferBarrelServer = function(...) calls[#calls + 1] = {...} end
O.unloadToGroundServer = function(...) calls[#calls + 1] = {"ground", ...} end
B.takeDrumServer = function(...) calls[#calls + 1] = {"take", ...} end
B.placeDrumServer = function(...) calls[#calls + 1] = {"place", ...} end
ADS_OilDispenserEvent.sendBarrelTransfer(bought, cart, true, 4)
ADS_OilDispenserEvent.sendBarrelTransfer(bought, cart, false)
ADS_OilDispenserEvent.sendDrumRequest(bought, 3, false)
ADS_OilDispenserEvent.sendDrumRequest(bought, 2, true)
ADS_OilDispenserEvent.sendGroundUnload(cart, -1204.25, 87.5)
assert(calls[1][1] == bought and calls[1][2] == cart and calls[1][3] == true and calls[1][5] == 4)
assert(calls[2][3] == false and calls[2][5] == nil)
assert(calls[3][1] == "take" and calls[3][3] == 3 and calls[3][4] == player)
assert(calls[4][1] == "place" and calls[4][3] == 2)
assert(calls[5][1] == "ground" and calls[5][2] == cart and calls[5][3] == -1204.25 and calls[5][4] == 87.5
    and calls[5][5] == world.toClient)
local gun = {[O.GUN_SPEC] = {}, getCarryingPlayer = function() return player end}
O.startGunPourServer = function(owner, tool, target, connection, index, step, requestId)
    assert(owner == player and tool == gun and target == bought and connection == world.toClient)
    assert(index == 2 and step == 10 and requestId == 7)
    local spec = tool[O.GUN_SPEC]
    spec.isPouring, spec.serverRequestId, spec.pourConnection, spec.pourPlayer = true, requestId, connection, owner
    calls.started = true
end
O.setGunFlowServer = function(owner, tool, step)
    assert(owner == player and tool == gun and step == 1)
    calls.adjusted = true
end
O.stopGunPourServer = function(tool) calls.stopped = tool == gun end
ADS_OilDispenserEvent.sendPourRequest(gun, bought, true, 2, 10, 7)
ADS_OilDispenserEvent.sendFlowStep(gun, 1)
ADS_OilDispenserEvent.sendPourRequest(gun, nil, false, nil, nil, 7)
assert(calls.started and calls.adjusted and calls.stopped)
print("ADS_DrumCarryTest: passed")

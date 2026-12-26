-- LP-200 transfers and pouring use the selected drum, native FillUnit and the material ledger.
local world = dofile("tests/ADS_DrumFixture.lua")
local B, C, S = ADS_BarrelPallet, ADS_Canisters, ADS_ServiceMaterial
local names, ids, close, expect = world.names, world.ids, world.near, world.expect
local specName = "spec_ADS_TEST.adsServiceMaterial"
local OIL, COOLANT = "ADS_MOTOR_OIL_ORIGINAL", "ADS_COOLANT_ORIGINAL"
local factoryFillType = ids[OIL]
local function change(vehicle, index, liters, fluid)
    return vehicle:addFillUnitFillLevel(1, index, liters, ids[fluid or OIL])
end

for fillType = 1, world.numFreshTypes do
    local pallet = world.pallet({count = 2, fluid = names[fillType]})
    S.setCost(pallet, 800)
    local canister = world.canister(10)
    assert(C.getPumpFillBlockKey(pallet, 2, canister) == nil)
    close(C.transferPumpLiters(pallet, 2, canister, 30), 10)
    expect(pallet, names[fillType] .. " 200", names[fillType] .. " 190", false, false)
    close(S.getCost(pallet), 780)
    close(S.getCost(pallet, 2), 380, "only the pumped drum pays")
    close(S.getCost(canister), 20)
    assert(canister:getFillUnitFillType(1) == fillType)
    assert(C.getPumpFillBlockKey(pallet, 2, canister) == "ads_drum_pump_full")
end

local pallet = world.pallet({count = 3})
change(pallet, 2, -198)
change(pallet, 3, -200)
S.setCost(pallet, 404)
local canister = world.canister(30, OIL, 8)
S.setCost(canister, 20)
close(C.transferPumpLiters(pallet, 2, canister, 5), 2)
expect(pallet, OIL .. " 200", "~EMPTY", "~EMPTY", false)
close(canister:getFillUnitFillLevel(1), 10)
close(S.getCost(pallet), 400)
close(S.getCost(canister), 24)
assert(C.getPumpFillBlockKey(pallet, 2, canister) == "ads_drum_pump_empty")
assert(C.getPumpFillBlockKey(pallet, 5, canister) == "ads_drum_pump_mismatch")
assert(C.getPumpFillBlockKey(pallet, 1, nil) == "ads_drum_pump_mismatch")
assert(C.getPumpFillBlockKey(pallet, 1, world.canister(20)) == "ads_drum_pump_mismatch")
for _, oldFill in ipairs({"ADS_MOTOR_OIL_PREMIUM", COOLANT}) do
    local wrong = world.canister(10, oldFill, 0.0011)
    assert(C.getPumpFillBlockKey(pallet, 1, wrong) == "ads_drum_pump_mismatch")
    close(C.transferPumpLiters(pallet, 1, wrong, 1), 0)
    close(wrong:getFillUnitFillLevel(1), 0.0011)
    assert(wrong:getFillUnitFillType(1) == ids[oldFill])
end

-- A canister marked EMPTY by the tape and pour controls must be reusable.
for _, size in ipairs({10, 30}) do
    for _, residue in ipairs({0.0005, 0.001}) do
        local donor = world.pallet({places = 2, count = 1})
        local receiver = world.canister(size, COOLANT, residue)
        assert(select(5, C.getCanisterFluid(receiver)))
        assert(C.getPumpFillBlockKey(donor, 1, receiver) == nil)
        donor.refuseDebit = true
        close(C.transferPumpLiters(donor, 1, receiver, 1), 0)
        close(receiver:getFillUnitFillLevel(1), residue)
        assert(receiver:getFillUnitFillType(1) == ids[COOLANT])
        donor.refuseDebit = nil
        close(C.transferPumpLiters(donor, 1, receiver, size), size)
        close(receiver:getFillUnitFillLevel(1), size)
        assert(receiver:getFillUnitFillType(1) == factoryFillType)
        close(B.getDrumLiters(donor, 1), 200 - size)
    end
end

-- A rejected source leaves both sides untouched; a limited target debits only
-- what it accepted.
pallet.refuseDebit = true
close(C.transferPumpLiters(pallet, 1, canister, 5), 0)
close(canister:getFillUnitFillLevel(1), 10)
expect(pallet, OIL .. " 200")
close(S.getCost(canister), 24)
pallet.refuseDebit, canister.maxCredit = nil, 1.5
close(C.transferPumpLiters(pallet, 1, canister, 5), 1.5)
close(canister:getFillUnitFillLevel(1), 11.5)
expect(pallet, OIL .. " 198.5")
close(S.getCost(canister), 27)
close(S.getCost(pallet), 397)
canister.maxCredit, canister.isServer = nil, false
close(C.transferPumpLiters(pallet, 1, canister, 5), 0)
expect(pallet, OIL .. " 198.5")
canister.isServer = true

-- Another mod's rack fills canisters from its own stock: same rules, cost by share.
do
    local can = world.canister(10, OIL, 8)
    S.setCost(can, 20)
    close(C.getCanisterRoom(can, ids[OIL]), 2)
    local liters, cost = C.fillCanister(can, ids[OIL], 5, 15)
    close(liters, 2)
    close(cost, 6, "only the accepted share is paid")
    close(can:getFillUnitFillLevel(1), 10)
    close(S.getCost(can), 26)
    local room, reason = C.getCanisterRoom(can, ids[OIL])
    assert(room == 0 and reason == "ads_drum_pump_full")
    close(C.fillCanister(can, ids[OIL], 1, 3), 0)

    -- An emptied canister takes another fluid, a filled one and a drum do not.
    local empty = world.canister(30, COOLANT, 0.0005)
    close(C.fillCanister(empty, ids[OIL], 40, 40), 30)
    assert(empty:getFillUnitFillType(1) == ids[OIL])
    close(S.getCost(empty), 30)
    room, reason = C.getCanisterRoom(empty, ids[COOLANT])
    assert(room == 0 and reason == "ads_drum_pump_mismatch")
    close(C.fillCanister(empty, ids[COOLANT], 1, 1), 0)
    close(C.fillCanister(world.pallet({count = 1}), ids[OIL], 1, 1), 0)
    close(C.fillCanister(nil, ids[OIL], 1, 1), 0)

    -- Free fluid, bad input and clients never change the balance.
    can = world.canister(10)
    for _, bad in ipairs({0, -1, math.huge, 0 / 0, "5"}) do close(C.fillCanister(can, ids[OIL], bad, 1), 0) end
    close(C.fillCanister(can, ids[OIL], 1), 1)
    close(S.getCost(can), 0)
    can.isServer = false
    close(C.fillCanister(can, ids[OIL], 1, 1), 0)
    close(C.getCanisterRoom(can, ids[OIL]), 9, "clients can show the free room")
end

-- Used fluids go from a drum into canisters and back, never mixed with another
-- fluid and never treated as something that refills a machine.
do
    local USED_OIL, USED_FLUIDS = "ADS_USED_OIL", "ADS_USED_COOLANT"
    local waste = world.pallet({places = 3, painted = true})
    change(waste, 1, 50, USED_OIL)
    change(waste, 2, 50, USED_FLUIDS)
    for _, size in ipairs({10, 30}) do
        local can = world.canister(size, nil, nil, COOLANT)
        close(C.transferPumpLiters(waste, 1, can, 4), 4)
        local fillType, liters, _, info, isEmpty = C.getCanisterFluid(can)
        assert(fillType == ids[USED_OIL] and liters == 4 and info.isWaste and info.tier == nil and not isEmpty)
        assert(C.isCanister(can) and C.isWasteCanister(can) and C.getFluidInfo(fillType) == nil)
        assert(C.getCanisterSaleState(can) == nil, "waste is not sold as fluid")
        assert(not S.getCanBeSold(can, function() return true end), "nor thrown in with the canister")
        assert(C.getPumpFillBlockKey(waste, 2, can) == "ads_drum_pump_mismatch", "used oil does not mix with used fluids")
        close(C.transferPumpLiters(waste, 2, can, 4), 0)
        assert(C.getPumpFillBlockKey(world.pallet({count = 1}), 1, can) == "ads_drum_pump_mismatch", "nor with fresh oil")
        assert(C.getPumpFillBlockKey(waste, 1, world.canister(size, OIL, 1)) == "ads_drum_pump_mismatch")
        assert(C.getHeldPourKey({[C.HAND_TOOL_SPEC_NAME] = {canPour = true, vehicle = can}}) == nil, "no vehicle takes it")
        assert(C.getHeldContentKey({[C.HAND_TOOL_SPEC_NAME] = {canPour = true, vehicle = can}}) == "usedOil")
        local reach = C.canReachPourTarget
        C.canReachPourTarget = function() return true end
        assert(C.getDrumPourBlockKey(ids[USED_OIL], waste, 1) == nil and C.getDrumPourBlockKey(ids[USED_OIL], waste, 3) == nil)
        assert(C.getDrumPourBlockKey(ids[USED_OIL], waste, 2) == "ads_drum_pump_mismatch")
        local printed = world.pallet({count = 1})
        change(printed, 1, -200)
        for _, isServer in ipairs({false, true}) do
            printed.isServer = isServer
            for _, name in ipairs({USED_OIL, USED_FLUIDS, OIL}) do
                assert(C.getDrumPourBlockKey(ids[name], printed, 1) == nil, "an emptied factory drum takes " .. name)
            end
        end
        -- Whatever fresh fluid is left keeps the waste out; the server names the reason to canister and gun.
        change(printed, 1, 1)
        printed.isServer = false
        assert(C.getDrumPourBlockKey(ids[USED_OIL], printed, 1) == "ads_drum_pump_mismatch", "no pour offered on a client")
        printed.isServer = true
        close(change(printed, 1, 5, USED_OIL), 0)
        expect(printed, "~" .. OIL .. " 1")
        assert(C.getDrumPourFeedback(ids[USED_OIL], printed, 1, nil, C.FEEDBACK) == C.FEEDBACK.POUR_DRUM_MISMATCH)
        assert(C.getDrumPourFeedback(ids[USED_OIL], printed, 1, nil, {DRUM_MISMATCH = 13, NO_VEHICLE = 3}) == 13)
        assert(C.getFeedbackText(C.FEEDBACK.POUR_DRUM_MISMATCH) == g_i18n:getText("ads_drum_pump_mismatch"))
        close(C.pourIntoDrum(can, 1, ids[USED_OIL], waste, 1, 4, 4), 4)
        close(B.getDrumLiters(waste, 1), 50)
        -- The same canister into a factory drum: contents on tape, no other waste on top.
        change(printed, 1, -200)
        change(can, 1, 4, USED_OIL)
        close(C.pourIntoDrum(can, 1, ids[USED_OIL], printed, 1, 4, 4), 4)
        expect(printed, "~" .. USED_OIL .. " 4")
        assert(C.getDrumPourBlockKey(ids[USED_FLUIDS], printed, 1) == "ads_drum_pump_mismatch")
        close(change(printed, 1, 5, USED_FLUIDS), 0)
        C.canReachPourTarget = reach
        assert(not C.isWasteCanister(can) and S.getCanBeSold(can, function() return true end))
        close(C.transferPumpLiters(waste, 2, can, 1), 1)
        assert(C.getCanisterFluid(can) == ids[USED_FLUIDS], "an emptied canister takes the other waste")
        change(waste, 2, 1, USED_FLUIDS)
    end
    -- A drain pan holds waste too but is no canister.
    local pan = world.canister(30, USED_OIL, 5)
    assert(C.getCanisterFluid(pan) == nil)
end

-- Hold/release through the real hand tool and the same request used in MP.
dofile("scripts/items/ADS_DrumPump.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
local P = ADS_DrumPump
local socket = {index = 1}
local pump = {customEnvironment = "ADS_TEST", configFileName = "/mod/objects/drumPump/drumPumpItem.xml"}
local grip = {canPour = true, vehicle = canister, dirtyFlag = 1}
local player = {farmId = 1}
local tool = {[C.HAND_TOOL_SPEC_NAME] = grip, getCarryingPlayer = function() return player end,
    raiseActive = function() end, raiseDirtyFlags = function() end}
local focus = {item = pallet, control = socket, tool = tool, kind = "pumpFill"}
local reachable, mounted = true, true
pallet.isClient = false -- the lever animation has its own test
player.getHeldHandTool = function() return tool end
C.getHeldByPlayer = function(item) if item == canister then return player end end
C.requestPourStart = function() error("fill marker must consume a blocked click") end
local canReachPump, hasPump = B.canReachPump, B.hasPump
local pumpSockets, toolBox = B.getPumpSockets, ADS_VehicleToolBox
ADS_BarrelPallet.getPumpSockets = function() return {socket} end
ADS_BarrelPallet.hasPump = function() return mounted end
ADS_BarrelPallet.canReachPump = function() return reachable end
ADS_VehicleToolBox = {
    getSlots = function() if mounted then return {pump} end return {} end,
    getStoredContainer = function() return pallet end
}
ADS_ServicePointHud = {getWorldControlFocus = function() return focus end}
g_server, g_localPlayer, g_gui = {}, player, {getIsGuiVisible = function() return false end}
NetworkUtil = {getObjectId = function(obj) return obj == tool and 15 or 16 end}
local primary = adsCanisterHandTool.onPourAction
focus.fillBlock = "ads_drum_pump_mismatch"
primary(tool, nil, 1)
assert(not grip.pumping)
focus.fillBlock = nil
primary(tool, nil, 1)
assert(grip.pumping and socket.operatorId == 15)
assert(P.getBlockKey(pallet, socket, {}) == "ads_drum_pump_busy")
assert(not P.requestServer({}, tool, nil, nil, false), "other player cannot stop an operator")
assert(not C.startPourServer(player, tool, pallet))
P.update(250)
primary(tool, nil, 0)
assert(not grip.pumping, "release during approach cancels without transferring liquid")
close(canister:getFillUnitFillLevel(1), 11.5)
close(pallet:getFillUnitFillLevel(1), 198.5)
primary(tool, nil, 1)
local cfg = ADS_Config.HAND_TOOLS.DRUM_PUMP
P.update(cfg.APPROACH_MS)
close(canister:getFillUnitFillLevel(1), 11.5)
P.update(50)
close(canister:getFillUnitFillLevel(1), 11.5)
P.update(cfg.CYCLE_MS - 50)
local item, source, kind, left, capacity = P.getLocalFillDisplay()
assert(item == canister and source == pallet and kind == factoryFillType and capacity == 200)
close(left, 198.5 - cfg.LITERS_PER_CYCLE)
close(grip.fillLevel, 11.5 + cfg.LITERS_PER_CYCLE)
primary(tool, nil, 0)
P.update(500)
assert(not grip.pumping and socket.operatorId == nil and not P.getLocalFillDisplay())
close(canister:getFillUnitFillLevel(1), grip.fillLevel)
primary(tool, nil, 1)
focus = nil
P.update(500)
assert(not grip.pumping, "looking away ends hold")
mounted = false
assert(not P.requestServer(player, tool, pallet, 1, true))
mounted = true
assert(P.requestServer(player, tool, pallet, 1, true))
reachable = false
P.update(500)
assert(not grip.pumping)
reachable = true
close(canister:getFillUnitFillLevel(1), grip.fillLevel)

-- The actual encoder and decoder must agree on both packet lengths.
Class = function(t) return {__index = t} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_CanisterEvent.lua")
local connection = {getIsServer = function() return false end}
g_currentMission = {connectionsToPlayer = {[connection] = player}, addUpdateable = function() end}
local function write(s, v, bits)
    s[#s+1] = {v,bits}
    return v
end
local function read(s, bits)
    local f = table.remove(s,1)
    assert(f[2] == bits)
    return f[1]
end
streamWriteUIntN, streamReadUIntN = write, read
streamWriteBool, streamReadBool = write, read
NetworkUtil.writeNodeObject, NetworkUtil.readNodeObject = write, read
function connection:sendEvent(event)
    local packet = {}
    event:writeStream(packet, self)
    assert(#packet == (event.isStart and 5 or 3))
    ADS_CanisterEvent.emptyNew():readStream(packet, self)
    assert(#packet == 0)
end
g_client = {getServerConnection = function() return connection end}
ADS_CanisterEvent.sendPumpRequest(tool, pallet, 1, true)
assert(grip.pumping)
ADS_CanisterEvent.sendPumpRequest(tool, nil, nil, false)
assert(not grip.pumping)
assert(P.requestServer(player, tool, pallet, 1, true))
P.update(30000)
close(canister:getFillUnitFillLevel(1), 30)
assert(not grip.pumping and not socket.operatorId, "full canister unlocks automatically")

-- ----------------------------------------------------------
--                    POURING INTO A DRUM
-- ----------------------------------------------------------

-- Server-owned pour with the real reach check; the bung is at x = 0.
B.canReachPump, B.hasPump = canReachPump, hasPump
B.getPumpSockets, ADS_VehicleToolBox = pumpSockets, toolBox
player.rootNode, player.getIsInVehicle = {x = 0}, function() return false end
C.getHeldByPlayer = function() return player end
local feedback
C.showFeedback = function(reason) feedback = reason end
local function pour(target, index)
    feedback = nil
    return C.startPourServer(player, tool, target, nil, index)
end
local function hold(item)
    canister, grip.vehicle, grip.isPouring = item, item, false
end

local target = world.pallet({count = 3, fluid = COOLANT})
S.setCost(target, 600)
change(target, 1, -200, COOLANT)
S.setCost(target, 0, 1)
hold(world.canister(10, OIL, 10))
S.setCost(canister, 50)
assert(not pour(target, 2) and not pour(target, 4) and feedback == C.FEEDBACK.POUR_NO_VEHICLE, "another fluid and a vacant place are refused")
player.rootNode.x = 30
assert(not pour(target, 1), "out of reach")
player.rootNode.x = 0
target.pumps[1] = {pallet = target}
assert(not pour(target, 1), "the pump blocks the bung")
target.pumps[1] = nil
assert(pour(target, 1), "an empty coolant drum takes oil")
C.updatePourServer(tool, 1000)
local moved = 10 - canister:getFillUnitFillLevel(1)
assert(moved > 0 and moved < 10)
expect(target, "~" .. OIL .. " " .. moved, COOLANT .. " 200", COOLANT .. " 200", false)
close(S.getCost(target, 1), 5 * moved)
close(S.getCost(canister), 50 - 5 * moved)
close(grip.pourLevel, moved / 200, "activity panel shows the drum")
C.updatePourServer(tool, 60000)
assert(not grip.isPouring, "an emptied canister ends the pour")
assert(feedback == C.FEEDBACK.POUR_CANISTER_EMPTIED)
expect(target, "~" .. OIL .. " 10", COOLANT .. " 200", COOLANT .. " 200", false)
close(S.getCost(target, 1), 50)
close(S.getCost(target), 450)
close(S.getCost(canister), 0)

-- The drum takes only what fits, and a refused canister keeps everything.
change(target, 1, 187)
S.setCost(target, 197, 1)
hold(world.canister(10, OIL, 10))
S.setCost(canister, 50)
canister.refuseDebit = true
assert(pour(target, 1))
C.updatePourServer(tool, 1000)
assert(not grip.isPouring)
expect(target, "~" .. OIL .. " 197")
close(canister:getFillUnitFillLevel(1), 10)
close(S.getCost(target, 1), 197)
canister.refuseDebit = nil
assert(pour(target, 1))
C.updatePourServer(tool, 60000)
assert(not grip.isPouring, "a full drum ends the pour")
expect(target, "~" .. OIL .. " 200")
close(canister:getFillUnitFillLevel(1), 7)
close(S.getCost(canister), 35)
assert(feedback == C.FEEDBACK.POUR_DRUM_FULL)
assert(not pour(target, 1) and feedback == C.FEEDBACK.POUR_DRUM_FULL, "a full drum cannot be poured into")

-- The drum index travels with the request and only with a drum target.
g_client.lastRequest = nil
change(target, 1, -50)
local start = C.startPourServer
C.startPourServer = function(_, _, vehicle, _, index)
    g_client.lastRequest = {vehicle, index}
    return true
end
ADS_CanisterEvent.sendPourRequest(tool, target, true, 3)
assert(g_client.lastRequest[1] == target and g_client.lastRequest[2] == 3)
ADS_CanisterEvent.sendPourRequest(tool, target, true)
assert(g_client.lastRequest[1] == target and g_client.lastRequest[2] == nil, "a machine has no drum index")
C.startPourServer = start

-- The dispensing gun empties the trolley's drum into another drum.
C.startPourServer = start
local O = ADS_OilBarrels
local supply = world.trolley(OIL, 60)
S.setCost(supply, 120)
local gunSpec = {dirtyFlag = 1}
local gun = {[O.GUN_SPEC] = gunSpec, spec_tethered = {attachedHolder = {parent = supply}},
    getCarryingPlayer = function() return player end, raiseActive = function() end, raiseDirtyFlags = function() end}
O.showGunFeedback = function(reason) feedback = reason end
target = world.pallet({count = 2, fluid = COOLANT})
S.setCost(target, 100)
assert(not O.startGunPourServer(player, gun, target, nil, 1) and feedback == O.GUN_FEEDBACK.DRUM_MISMATCH, "another fluid is refused")
change(target, 1, -200, COOLANT)
assert(O.startGunPourServer(player, gun, target, nil, 1))
O.updateGunPourServer(gun, 1000)
local pumped = 60 - supply:getFillUnitFillLevel(1)
assert(pumped > 0 and pumped < 60)
expect(target, "~" .. OIL .. " " .. pumped, COOLANT .. " 200", false, false)
player.rootNode.x = 30
O.updateGunPourServer(gun, 1000)
assert(not gunSpec.isPouring, "walking away stops the gun")
player.rootNode.x = 0
assert(O.startGunPourServer(player, gun, target, nil, 1))
O.updateGunPourServer(gun, 600000)
assert(not gunSpec.isPouring and feedback == O.GUN_FEEDBACK.BARREL_EMPTIED)
expect(target, "~" .. OIL .. " 60", COOLANT .. " 200", false, false)
close(S.getCost(supply), 0)
close(S.getCost(target, 1), 50 + 120)
assert(O.hasTrolleyDrum(supply) and supply[O.DISPENSER_SPEC].drum.taped, "the empty drum stays on the trolley")

-- ----------------------------------------------------------
--               POURING INTO A STANDING CANISTER
-- ----------------------------------------------------------

local up, parked, stored = 1, nil, nil
function localDirectionToWorld() return 0, up, 0 end
C.isParked = function(item) return item == parked end
C.getHeldByPlayer = function() return nil end
ADS_VehicleToolBox.getStoredContainer = function(item) return stored == item and {} or nil end
hold(world.canister(10, OIL, 6))
parked = canister
S.setCost(canister, 60)
local receiver = world.canister(10, OIL, 7)
S.setCost(receiver, 7)

assert(not pour(receiver, 2), "a canister has one neck")
assert(not pour(canister, 1), "not into itself")
for _, wrong in ipairs({"ADS_MOTOR_OIL_PREMIUM", COOLANT}) do
    local other = world.canister(30, wrong, 5)
    assert(C.getDrumPourBlockKey(ids[OIL], other, 1, player) == "ads_drum_pump_mismatch")
    assert(not pour(other, 1), "no mixing")
end
player.rootNode.x = 30
assert(not pour(receiver, 1), "out of reach")
player.rootNode.x = 0
player.farmId = 2
assert(not pour(receiver, 1), "another farm's canister")
player.farmId = 1
up = 0.2
assert(not pour(receiver, 1), "a canister lying down")
up, stored = 1, receiver
assert(not pour(receiver, 1), "a canister in a tool box")
stored = nil

assert(pour(receiver, 1))
C.updatePourServer(tool, 1000)
local part = receiver:getFillUnitFillLevel(1) - 7
assert(part > 0 and part < 3)
close(S.getCost(receiver), 7 + 10 * part, "the cost moves with the litres")
close(grip.pourLevel, (7 + part) / 10, "activity panel shows the canister")
feedback = nil
C.updatePourServer(tool, 60000)
assert(not grip.isPouring and feedback == nil, "a full canister ends the pour like the pump does")
close(receiver:getFillUnitFillLevel(1), 10)
close(canister:getFillUnitFillLevel(1), 3)
close(S.getCost(receiver) + S.getCost(canister), 67)
assert(C.getDrumPourBlockKey(ids[OIL], receiver, 1, player) == "ads_drum_pump_full")

-- An emptied canister takes any fluid; picking it up ends the pour.
receiver = world.canister(30, COOLANT, 0.0005)
assert(pour(receiver, 1))
C.updatePourServer(tool, 500)
assert(receiver:getFillUnitFillType(1) == ids[OIL])
local before = canister:getFillUnitFillLevel(1)
C.isParked = function(item) return item == parked or item == receiver end
C.updatePourServer(tool, 500)
assert(not grip.isPouring, "taken away")
close(canister:getFillUnitFillLevel(1), before)
C.isParked = function(item) return item == parked end

-- A tank of a service station: slot 3 is fill unit 4, as on the Daily.
do
    local station = world.pallet({places = 4, painted = true})
    change(station, 4, 190)
    station[specName].remainingCost = 1000
    local near, filler = true, {}
    ADS_FieldServiceSkid = {
        getSlotTank = function(vehicle, slot) return vehicle == station and slot == 3 and 4 or nil end,
        canReachSlot = function(_, _, who) return who == player and near end,
        getSlotRoom = function(_, _, fillType)
            local unit = station.spec_fillUnit.fillUnits[4]
            if unit.fillLevel > 0 and unit.fillType ~= fillType then return 0, true end
            return unit.capacity - unit.fillLevel, false
        end,
        getSlotFiller = function() return filler end
    }
    local getDrums = B.getDrums
    B.getDrums = function(vehicle) if vehicle ~= station then return getDrums(vehicle) end end
    hold(world.canister(30, COOLANT, 5))
    assert(C.getDrumPourBlockKey(ids[COOLANT], station, 3, player) == "ads_drum_pump_mismatch")
    assert(not pour(station, 3), "no mixing in the tank")
    hold(world.canister(30, OIL, 20))
    S.setCost(canister, 40)
    near = false
    assert(not pour(station, 3), "out of reach")
    near = true
    assert(pour(station, 3))
    assert(C.getPourSocket(station, 3).node == filler and C.getPourSocket(station, 3) == C.getPourSocket(station, 3))
    C.updatePourServer(tool, 1000)
    local part = station:getFillUnitFillLevel(4) - 190
    assert(part > 0 and part < 10)
    close(grip.pourLevel, (190 + part) / 200)
    close(S.getCost(station), 1000 + 2 * part, "one cost balance of the station")
    C.updatePourServer(tool, 60000)
    assert(not grip.isPouring and feedback == C.FEEDBACK.POUR_REACHED_MAX)
    close(station:getFillUnitFillLevel(4), 200)
    close(canister:getFillUnitFillLevel(1), 10)
    assert(not pour(station, 3) and feedback == C.FEEDBACK.POUR_ALREADY_MAX)
    B.getDrums, ADS_FieldServiceSkid = getDrums, nil
end

-- The gun fills it from the trolley's drum.
supply = world.trolley(OIL, 60)
S.setCost(supply, 120)
gun.spec_tethered.attachedHolder.parent = supply
receiver = world.canister(30)
assert(O.startGunPourServer(player, gun, receiver, nil, 1))
O.updateGunPourServer(gun, 600000)
assert(not gunSpec.isPouring)
close(receiver:getFillUnitFillLevel(1), 30)
close(supply:getFillUnitFillLevel(1), 30)
close(S.getCost(receiver), 60)
assert(not O.startGunPourServer(player, gun, receiver, nil, 1), "already full")

-- A used fluid goes from the trolley's drum into drums and canisters.
for name, key in pairs({ADS_USED_OIL = "motorOil", ADS_USED_COOLANT = "coolant"}) do
    supply = world.trolley(OIL, 0)
    change(supply, 1, 60, name)
    gun.spec_tethered.attachedHolder.parent = supply
    assert(C.getHeldPourKey(gun) == nil and C.getHeldContentKey(gun) == C.WASTE_FLUIDS[name].consumableKey)
    local waste = world.pallet({places = 2, painted = true})
    change(waste, 2, 50, name == "ADS_USED_OIL" and "ADS_USED_COOLANT" or "ADS_USED_OIL")
    assert(not O.startGunPourServer(player, gun, waste, nil, 2), "used fluids do not mix")
    assert(O.startGunPourServer(player, gun, waste, nil, 1))
    assert(gunSpec.pourConsumableKey == key, "the stream carries the visual key")
    O.updateGunPourServer(gun, 1000)
    assert(gunSpec.isPouring)
    local moved = waste:getFillUnitFillLevel(1)
    assert(moved > 0 and waste:getFillUnitFillType(1) == ids[name])
    close(supply:getFillUnitFillLevel(1), 60 - moved)
    O.stopGunPourServer(gun, nil)
    receiver = world.canister(30, nil, nil, COOLANT)
    assert(O.startGunPourServer(player, gun, receiver, nil, 1))
    O.updateGunPourServer(gun, 600000)
    assert(not gunSpec.isPouring)
    close(receiver:getFillUnitFillLevel(1), 30)
    local factory = world.pallet({count = 1})
    change(factory, 1, -199)
    assert(not O.startGunPourServer(player, gun, factory, nil, 1), "no waste onto fresh oil")
    change(factory, 1, -1)
    assert(O.startGunPourServer(player, gun, factory, nil, 1), "an emptied factory drum takes waste")
    O.updateGunPourServer(gun, 1000)
    assert(factory:getFillUnitFillType(1) == ids[name] and factory:getFillUnitFillLevel(1) > 0)
    O.stopGunPourServer(gun, nil)
end

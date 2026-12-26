-- Every drum of a pallet has its own litres, fluid and label: purchase, old saves,
-- emptying, refilling with another fluid, saving, late join and live updates.
local world = dofile("tests/ADS_DrumFixture.lua")
local B, O, S = ADS_BarrelPallet, ADS_OilBarrels, ADS_ServiceMaterial
local pallet, expect, near, ids = world.pallet, world.expect, world.near, world.ids
local OIL, COOLANT = "ADS_MOTOR_OIL_ORIGINAL", "ADS_COOLANT_ORIGINAL"
local oil, coolant = ids[OIL], ids[COOLANT]
local flag = function(vehicle) return vehicle[O.PALLET_SPEC].pumpFlag end
local function change(vehicle, index, liters, fluid)
    return vehicle:addFillUnitFillLevel(1, index, liters, ids[fluid or OIL])
end

-- Purchase: only the bought drums exist, all full and in their factory state.
expect(pallet({count = 3}), OIL .. " 200", OIL .. " 200", OIL .. " 200", false)
expect(pallet({places = 2, count = 1}), OIL .. " 200", false)

-- ----------------------------------------------------------
--                        OLD SAVES
-- ----------------------------------------------------------

local function oldSave(liters, split, cost)
    local savegame = {key = "vehicles.vehicle(0)", xmlFile = world.xml(), units = {[1] = {OIL, liters}}, cost = cost or 0}
    for index, amount in ipairs(split or {}) do
        savegame.xmlFile[savegame.key .. world.palletKey .. ".drum(" .. (index - 1) .. ")#liters"] = amount
    end
    return pallet({count = 4, savegame = savegame})
end
expect(oldSave(800), OIL .. " 200", OIL .. " 200", OIL .. " 200", OIL .. " 200")
local converted = oldSave(450, nil, 900)
expect(converted, OIL .. " 200", OIL .. " 200", OIL .. " 50", false)
assert(converted:getFillUnitCapacity(1) == 200, "the first unit is only widened while an old save is read")
near(S.getCost(converted), 900, "old cost total")
near(S.getCost(converted, 1), 400, "old cost is shared by litres")
near(S.getCost(converted, 3), 100, "old cost is shared by litres")
expect(oldSave(347.75, {0, 200, 147.75, 0}), false, OIL .. " 200", OIL .. " 147.75", false)
-- Independent float32 saves of 347.79 and 147.79 differ by 15 microlitres.
expect(oldSave(347.7900152587890625, {0, 200, 147.7899932861328125, 0}), false, OIL .. " 200", OIL .. " 147.79", false)
-- Storage of older versions had no snapshot: it only adds the total afterwards.
local stored = pallet({count = 4, spawnEmpty = true})
expect(stored, false, false, false, false)
change(stored, 1, 450)
expect(stored, OIL .. " 200", OIL .. " 200", OIL .. " 50", false)

-- ----------------------------------------------------------
--                 EMPTYING AND REFILLING
-- ----------------------------------------------------------

local server = pallet({count = 3})
S.setCost(server, 1200)
local pump = {pallet = server}
server.pumps[2] = pump
change(server, 1, -200)
change(server, 2, -52.25)
expect(server, "~EMPTY", OIL .. " 147.75", OIL .. " 200", false)
change(server, 1, 80, COOLANT)
change(server, 2, -147.75)
expect(server, "~" .. COOLANT .. " 80", "~EMPTY", OIL .. " 200", false)
assert(server.pumps[2] == pump, "an emptied drum keeps its mounted pump")
change(server, 1, -80, COOLANT)
change(server, 1, 200)
expect(server, "~" .. OIL .. " 200", "~EMPTY", OIL .. " 200", false)
change(server, 1, -199.995)
assert(B.getDrumFillType(server, 1) == nil and B.getDrumRoom(server, 1, coolant) > 199, "a trace counts as empty")
change(server, 1, 30, COOLANT)
expect(server, "~" .. COOLANT .. " 30", "~EMPTY", OIL .. " 200", false)
assert(change(server, 3, 10, COOLANT) == 0 and change(server, 1, 10) == 0, "different fluids never mix")
local room, isOther = B.getDrumRoom(server, 3, coolant)
assert(room == 0 and isOther, "a filled drum reports the other fluid")
room, isOther = B.getDrumRoom(server, 4, coolant)
assert(room == 0 and not isOther, "a vacant place takes nothing")
local _, total, isMixed = B.getContents(server)
assert(isMixed and total == 230 and B.getTotalLiters(server, oil) == 200)

-- ----------------------------------------------------------
--                         SAVING
-- ----------------------------------------------------------

server[O.PALLET_SPEC].drums[1].cost, server[O.PALLET_SPEC].drums[3].cost = 60, 400
local restored = pallet({count = 3, savegame = world.savePallet(server)})
expect(restored, "~" .. COOLANT .. " 30", "~EMPTY", OIL .. " 200", false)
near(S.getCost(restored, 1), 60, "each drum keeps its own cost")
near(S.getCost(restored, 3), 400, "each drum keeps its own cost")
assert(restored[O.PALLET_SPEC].drums[2].origin == oil, "the printed label survives under the tape")
expect(pallet({count = 3, savegame = world.savePallet(restored)}), "~" .. COOLANT .. " 30", "~EMPTY", OIL .. " 200", false)

-- Purchased drums start empty with tape and take fresh and used fluids side by side.
local bought = pallet({places = 2, painted = true})
expect(bought, "~EMPTY", "~EMPTY")
assert(change(bought, 1, 50, "ADS_USED_OIL") == 50 and change(bought, 2, 20, COOLANT) == 20)
expect(bought, "~ADS_USED_OIL 50", "~" .. COOLANT .. " 20")
expect(pallet({places = 2, painted = true, savegame = world.savePallet(bought)}), "~ADS_USED_OIL 50", "~" .. COOLANT .. " 20")
change(bought, 1, -50, "ADS_USED_OIL")
assert(change(bought, 1, 200, OIL) == 200, "a drum emptied of waste takes any liquid again")
assert(change(server, 2, 5, "ADS_USED_OIL") == 5 and change(server, 3, 5, "ADS_USED_OIL") == 0, "an emptied factory drum takes waste too")
change(server, 2, -5, "ADS_USED_OIL")
-- Saves from before the drum state only have the native litres of both drums.
expect(pallet({places = 2, painted = true, savegame = {key = "v", xmlFile = world.xml(), units = {[2] = {"ADS_USED_COOLANT", 70}}}}),
    "~EMPTY", "~ADS_USED_COOLANT 70")

-- ----------------------------------------------------------
--                        MULTIPLAYER
-- ----------------------------------------------------------

-- The native specialization sends litres and fluid of every unit.
local function syncUnits(from, to)
    for index, unit in ipairs(from.spec_fillUnit.fillUnits) do
        local own = to.spec_fillUnit.fillUnits[index]
        if own.fillLevel > 0 then to:addFillUnitFillLevel(1, index, -math.huge, own.fillType) end
        if unit.fillLevel > 0 then to:addFillUnitFillLevel(1, index, unit.fillLevel, unit.fillType) end
    end
end
local client = pallet({count = 3, isServer = false})
B.getPumpSockets(server)[3].operatorId = 32
local initial = {}
syncUnits(server, client)
B.onWriteStream(server, initial, world.toClient)
B.onReadStream(client, initial, world.toServer)
assert(initial.cursor == #initial, "client consumes the complete initial payload")
expect(client, "~" .. COOLANT .. " 30", "~EMPTY", OIL .. " 200", false)
assert(B.getPumpSockets(client)[3].operatorId == 32, "joining client sees an active operator")

local clean = {}
B.onWriteUpdateStream(server, clean, world.toClient, 1)
B.onReadUpdateStream(client, clean, 0, world.toServer)
assert(clean.cursor == 1 and #clean == 1, "an unrelated update has no drum payload")

for _, unitsFirst in ipairs({true, false}) do
    server.dirty = 0
    if unitsFirst then
        change(server, 3, -200)
        change(server, 1, 170, COOLANT)
        B.getPumpSockets(server)[3].operatorId = nil
    else
        B.setDrum(server, 4, {origin = coolant, taped = false})
        change(server, 4, 120, COOLANT)
        B.setDrum(server, 2, nil)
    end
    assert(bit32.btest(server.dirty, flag(server)), "a drum change is sent")
    local update = {}
    B.onWriteUpdateStream(server, update, world.toClient, server.dirty)
    if unitsFirst then syncUnits(server, client) end
    B.onReadUpdateStream(client, update, 0, world.toServer)
    if not unitsFirst then syncUnits(server, client) end
    assert(update.cursor == #update, "client consumes the complete update")
end
expect(client, "~" .. COOLANT .. " 200", false, "~EMPTY", COOLANT .. " 120")
assert(B.getPumpSockets(client)[3].operatorId == nil, "operator stop is synchronized")

-- Removing a drum releases the pump that still stands on it.
server.pumps[3] = {pallet = server}
B.setDrum(server, 3, nil)
assert(server.pumps[3] == nil)

-- A used up fresh pallet has no resale value; a filled one keeps the native price.
local price = function() return 500 end
local used = pallet({places = 2, count = 1})
assert(B.getSellPrice(used, price) == 500)
change(used, 1, -200)
assert(B.getSellPrice(used, price) == 0 and not O.isEmptyPallet(used), "empty drums stay")
B.setDrum(used, 1, nil)
assert(O.isEmptyPallet(used), "a pallet without drums can be removed")

-- ----------------------------------------------------------
--                       PUMP MOTION
-- ----------------------------------------------------------

-- The replicated operator can arrive before the mounted visual. Start once
-- the pivot exists, repeat once per recording and ease back after release.
dofile("scripts/items/ADS_DrumPump.lua")
ADS_Utils = {isHeadlessServer = function() return false end}
local plays, stops, releases, angle = 0, 0, 0, 0
ADS_Audio = {
    loadToolSamples = function(owner) assert(owner.toolKind == "mountedDrumPump") end,
    play = function(_, id) assert(id == "tool.drumPump.stroke") plays = plays + 1 end,
    stop = function() stops = stops + 1 end,
    releaseToolSamples = function() releases = releases + 1 end
}
getNumOfChildren = function() return 1 end
getChildAt = function() return 19 end
getName = function() return "leverPivot" end
getRotation = function() return 0, 0, 0 end
setRotation = function(node, x, y, z) assert(node == 19) angle = z end
entityExists = function() return true end
delete = function() end
client.isClient = true
NetworkUtil.getObject = function() return nil end -- remote hand tool still out of range
local socket = B.getPumpSockets(client)[3]
ADS_DrumPump.setOperator(client, socket, 15)
ADS_DrumPump.update(20)
assert(plays == 0)
socket.visual = 18
ADS_DrumPump.update(20)
assert(plays == 0, "lever must wait for the approach")
ADS_DrumPump.update(ADS_Config.HAND_TOOLS.DRUM_PUMP.APPROACH_MS - 40)
ADS_DrumPump.update(490)
assert(plays == 1 and math.abs(angle - math.rad(18)) < 0.001)
ADS_DrumPump.update(492)
assert(angle == 0)
ADS_DrumPump.update(600)
ADS_DrumPump.update(490)
assert(plays == 2 and angle > 0)
ADS_DrumPump.setOperator(client, socket, nil)
ADS_DrumPump.update(100)
assert(stops == 1 and angle > 0 and angle < math.rad(18))
ADS_DrumPump.update(100)
assert(angle == 0)
B.updatePumpVisuals(client)
assert(releases == 1 and socket.pumpMotion == nil)

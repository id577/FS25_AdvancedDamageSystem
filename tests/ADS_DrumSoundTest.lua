-- A drum moved by hand is heard once, where it was moved; loading a game is silent.
local world = dofile("tests/ADS_DrumFixture.lua")
local B, C, O = ADS_BarrelPallet, ADS_Canisters, ADS_OilBarrels
ADS_Utils = {isHeadlessServer = function() return false end}
g_time = 10000
function getRootNode() return {} end
function setWorldTranslation(node, x) node.x = x end
function delete() end
link = function(parent, node) parent[#parent + 1] = node end
g_currentMission = {isMissionStarted = true}
AudioGroup = {VEHICLE = 1, GUI = 2}
function loadXMLFile() return 1 end
function getXMLFloat() end
local plays, loaded, released = {}, 0, 0
dofile("scripts/core/ADS_Audio.lua")
g_soundManager = {
    loadSampleFromXML = function(_, _, _, name, _, root)
        assert(#root == 1, "the sample needs a child node")
        loaded = loaded + 1
        return {name = name, root = root}
    end,
    deleteSamples = function() released = released + 1 end,
    playSample = function(_, sample) plays[#plays + 1] = {id = sample.name, x = sample.root.x} end
}
ADS_Audio.releaseGlobalSamples()
local function heard(count, x)
    assert(#plays == count, #plays .. " sounds instead of " .. count)
    if x ~= nil then assert(plays[1].id == "oilDispenserBarrel" and plays[1].x == x) end
    plays = {}
end
local empty = {present = true, taped = false, cost = 0}

local pallet = world.pallet({places = 2, count = 1})
pallet[O.PALLET_SPEC].barrels[2].node.x = 7
B.setDrum(pallet, 2, empty)
heard(0) -- the state of a pallet that has just loaded
B.setDrum(pallet, 2, nil)
g_time = g_time + 5000
B.setDrum(pallet, 2, empty)
heard(1, 7)

-- A trolley reports the same move: one sound.
local playSample = ADS_Audio.play
ADS_Audio.play = function(owner, id)
    if id ~= "tool.oilDispenser.barrel" then return playSample(owner, id) end
    plays[#plays + 1] = {id = id}
end
local trolley = {[O.DISPENSER_SPEC] = {barrelSoundReadyTime = 0}}
ADS_OilDispenser.playBarrelSound(trolley, trolley[O.DISPENSER_SPEC])
heard(0)
g_time = g_time + 600
ADS_OilDispenser.playBarrelSound(trolley, trolley[O.DISPENSER_SPEC])
B.setDrum(pallet, 2, nil)
heard(1)

-- A drum created for the hands stays silent, setting it down does not.
g_time = g_time + 600
local loose = world.pallet({places = 1, loose = true})
loose.rootNode, loose.isAddedToPhysics = {x = 3}, true
for _, name in ipairs({"setVisibility", "addToPhysics", "removeFromPhysics", "setAbsolutePosition", "raiseActive"}) do
    loose[name] = function() end
end
loose.components = {}
C.applyParkLocal(loose, true)
heard(0)
C.applyParkLocal(loose, false, 3, 0, 0, 0)
heard(1, 3)
g_time = g_time + 5000
C.applyParkLocal(loose, true)
heard(1, 3)
C.applyParkLocal(loose, true)
heard(0)

-- Canisters and boxes have their own sounds; storage, savegames and joins are silent.
local isBattery = false
ADS_ConsumablePack = {isPack = function(item) return item.isPack end, isBattery = function(item) return item.isPack and isBattery end}
local function item(fields)
    fields.rootNode, fields.components, fields.isClient, fields.isAddedToPhysics = {x = 5}, {}, true, true
    for _, name in ipairs({"setVisibility", "addToPhysics", "removeFromPhysics", "setAbsolutePosition", "raiseActive"}) do
        fields[name] = function() end
    end
    return fields
end
local function moves(object, take, put)
    C.applyParkLocal(object, true)
    C.applyParkLocal(object, false, 5, 0, 0, 0)
    assert(#plays == 2 and plays[1].id == take and plays[2].id == put)
    plays = {}
end
local part = item({isPack = true})
moves(part, "itemBoxTake", "itemBoxPut")
isBattery = true
moves(part, "itemCanisterTake", "itemCanisterPut")
ADS_CanisterEvent = {broadcastParkState = function() end}
C.parkFromClientSnapshot(part)
C.parkStoredServer(part)
C.applyParkLocal(part, false, 5, 0, 0, 0, true)
heard(0)
isBattery = false
moves(item(world.canister(10)), "itemCanisterTake", "itemCanisterPut") -- an empty one
g_currentMission.isMissionStarted = false
C.applyParkLocal(part, true)
heard(0)

-- One node per sound, released with the mission. A repeat within the guard is silent.
g_currentMission.isMissionStarted = true
assert(ADS_Audio.playAt("world.drum.bungOpen", {x = 1}, 400) and not ADS_Audio.playAt("world.drum.bungOpen", {x = 1}, 400))
assert(loaded == 6)
ADS_Audio.releaseGlobalSamples()
assert(released == 6)
print("ADS_DrumSoundTest: passed")

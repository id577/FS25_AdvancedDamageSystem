-- Exercise actual stone recording, client bank lifetime and the transient MP event.
g_currentModDirectory = ""
math.clamp = function(v, lo, hi) return math.max(lo, math.min(hi, v)) end
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Audio.lua")
dofile("scripts/core/ADS_Factors.lua")
Class = function(t) return {__index = t} end
InitEventClass = function() end
Event = {new = function(mt) return setmetatable({}, mt) end}
dofile("scripts/events/ADS_OperationSoundEvent.lua")

local vehicle = {isClient = true, isServer = true, rootNode = 7, spec_AdvancedDamageSystemImplement = {}}
local loads, plays, releases, sends = 0, 0, 0, 0
local last, sent
local distance = 80
g_cameraManager = {getActiveCamera = function() return 1 end}
entityExists = function() return true end
getWorldTranslation = function(n) return n == 7 and distance or 0, 0, 0 end
AudioGroup = {VEHICLE = 5}
loadXMLFile = function() return 1 end
getXMLFloat = function() return nil end
g_soundManager = {
    loadSampleFromXML = function(_, xml, key, name, dir, root, loops, group)
        assert(root == 7 and loops == 1 and group == 5)
        loads = loads + 1
        return {name = name}
    end,
    setSampleVolumeScale = function(_, sample, gain) sample.volumeScale = gain end,
    playSample = function(_, sample) last = sample; plays = plays + 1 end,
    deleteSamples = function(_, samples)
        for _ in pairs(samples) do releases = releases + 1 end
    end
}
g_currentMission = {missionDynamicInfo = {isMultiplayer = false}}
g_server = {broadcastEvent = function(_, event, localRun, excluded, object)
    assert(localRun == false and excluded == nil and object == vehicle)
    sent = event
    sends = sends + 1
end}
local function hit(level, speed)
    assert(ADS_Factors.recordImplementStoneImpact(vehicle, level, speed, 123))
end
hit(1, 15)
distance = 4
hit(3, 0)
ADS_Config.HUD.OPERATION_SOUND_VOLUME = 0
hit(3, 15)
assert(loads == 0 and plays == 0 and sends == 0)
ADS_Config.HUD.OPERATION_SOUND_VOLUME = 0.5
hit(1, 15)
assert(last.name == "stoneImpactSmall" and last.volumeScale < 0.5)
hit(2, 15)
assert(last.name == "stoneImpactMedium")
hit(3, 15)
assert(last.name == "stoneImpactLarge" and last.volumeScale == 0.5)
assert(loads == 3 and plays == 3 and sends == 0)

g_currentMission.missionDynamicInfo.isMultiplayer = true
hit(3, 15)
assert(plays == 4 and sends == 1)
ADS_Audio.releaseOperationSamples(vehicle.spec_AdvancedDamageSystemImplement)
assert(releases == 3)
g_isDedicatedServer = true
hit(2, 12)
assert(loads == 3 and plays == 4 and sends == 2)
g_isDedicatedServer = false
vehicle.isServer = false
local stream = {}
NetworkUtil = {
    writeNodeObject = function(s, v) s.vehicle = v end,
    readNodeObject = function(s) return s.vehicle end
}
streamWriteUIntN = function(s, value, bits)
    assert(value >= 0 and value < 2^bits)
    table.insert(s, {value, bits})
end
streamReadUIntN = function(s, bits)
    local pair = table.remove(s, 1)
    assert(pair[2] == bits)
    return pair[1]
end
local received = ADS_OperationSoundEvent.emptyNew()
sent:writeStream(stream)
received:readStream(stream, {getIsServer = function() return true end})
assert(#stream == 0 and plays == 5 and last.name == "stoneImpactMedium")
assert(math.abs(received.strength / 255 - 0.48) < 0.002)
received:run({getIsServer = function() return false end})
assert(plays == 5 and sends == 2)
for i = 1, 30 do
    received:run({getIsServer = function() return true end})
end
assert(plays == 35 and loads == 6)
ADS_Audio.releaseOperationSamples(vehicle.spec_AdvancedDamageSystemImplement)
assert(releases == 6)

-- Server readings, startup scans, sleep extrema, saves and placeable streams.
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
local cfg = ADS_Config.ROOM_PROBE.THERMOMETER
local fahrenheit, unitListeners = false, {}
GameSettings = {SETTING = {USE_FAHRENHEIT = "useFahrenheit"}}
g_gameSettings = {getValue = function(_, name) assert(name == "useFahrenheit") return fahrenheit end}
MessageType = {SETTING_CHANGED = {useFahrenheit = 77}}
g_messageCenter = {
    subscribe = function(_, message, callback, target) assert(message == 77) unitListeners[target] = callback end,
    unsubscribe = function(_, message, target) assert(message == 77) unitListeners[target] = nil end
}
local outside, gameTime, lookups, transforms = 0, 0, 0, 0
local pendingHeaters, outdoorQueries = true, 0
local currentSite
g_server = {}
g_currentMission = {isMissionStarted = false}
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = "preview"}
ADS_Thermal = {getEnvironmentTemperature = function() outdoorQueries = outdoorQueries + 1 return outside end}
ADS_WallHeater = {hasPendingConnections = function() return pendingHeaters end, advanceSchedule = function() end}

ADS_RoomProbe = {
    gameTimeMs = function() return gameTime end,
    createSite = function(x, y, z, heat)
        local site = {x = x, y = y, z = z, heat = heat, status = "scanning", cache = {}, elapsed = 0}
        currentSite = site
        return site
    end,
    getBay = function(site, x, y, z)
        lookups = lookups + 1
        for _, bay in ipairs(site.cache) do
            if x > 0 and x < 10 and y >= bay.y and y <= bay.ceiling and z >= bay.oz and z < bay.oz + bay.h then return bay end
        end
    end,
    mayContainPendingBay = function(site, x, y, z)
        local origin = math.floor(site.z / 200) * 200
        return x > 0 and x < 10 and y < 9 and z >= origin and z < origin + 12
    end,
    flushHeat = function() end,
    refreshOverlay = function() end,
    updateSite = function() end,
    stop = function() end
}

function localToWorld(root, x, y, z)
    assert(x == 0 and y == 0 and z == cfg.FRONT_OFFSET_M, "instrument must probe local +Z at mounting height")
    transforms = transforms + 1
    return root.x + root.dir * z, root.y, root.z
end

dofile("scripts/core/ADS_RoomHeating.lua")
dofile("scripts/items/ADS_Thermometer.lua")
local M = ADS_Thermometer
local applyReading = M.applyReading
M.applyReading = function(self) self.draws = self.draws + 1 end

local function newMeter(analog, server, client, dir, y, z, property, saved)
    local self = {
        isServer = server, isClient = client, propertyState = property,
        rootNode = {x = 0, y = y, z = z, dir = dir}, flags = 0, draws = 0,
        getNextDirtyFlag = function() return 16 end,
        raiseDirtyFlags = function(self, flag) assert(flag == 16) self.flags = self.flags + 1 end
    }
    local nodes
    if analog then nodes = {column = 42} else nodes = {display = 40, reset = 41} end
    self.xmlFile = {getValue = function(_, key) return nodes[key:match("#(%a+)$")] end}
    M.onLoad(self)
    if saved then M.loadFromXMLFile(self, saved, "meter", false) end
    M.onFinalizePlacement(self)
    return self, self.adsThermometer
end

local function saveXml()
    return {
        setValue = function(self, key, value) self[key] = value end,
        getValue = function(self, key) return self[key] end
    }
end

local saved = saveXml()
saved["meter#minimum"], saved["meter#maximum"] = 8, 13
local savedMeter, savedState = newMeter(false, true, true, 1, 5, 1, nil, saved)
local outdoor, outdoorState = newMeter(false, true, false, -1, 5, 1)
local analog, analogState = newMeter(true, true, true, 1, 2, 8)
local preview = newMeter(true, true, true, 1, 2, 8, PlaceablePropertyState.CONSTRUCTION_PREVIEW)
assert(not M.instances[preview] and M.instances[analog] and analogState.column == 42)
assert(savedState.display == 40 and savedState.reset == 41)
assert(unitListeners[savedMeter] and not unitListeners[outdoor] and not unitListeners[analog],
    "only visible digital displays follow the unit setting")
do
    local draws, flags = savedMeter.draws, savedMeter.flags
    unitListeners[savedMeter](savedMeter)
    assert(savedMeter.draws == draws + 1 and savedMeter.flags == flags, "unit changes are local")
end
M.update(cfg.UPDATE_MS)
assert(outdoorQueries == 0 and savedState.current == nil and not M.reset(savedMeter), "wait for mission start")

g_currentMission.isMissionStarted = true
M.update(cfg.UPDATE_MS)
assert(savedState.current == nil and savedState.minimum == 8, "saved heater has not registered")
assert(ADS_RoomHeating.install(1, 0, 1, 30))
pendingHeaters = false
M.update(cfg.UPDATE_MS)
assert(savedState.current == nil and savedState.minimum == 8 and analogState.current == nil,
    "nearby room scan must finish before the first reading")
assert(outdoorState.current == 0 and outdoorState.minimum == 0, "outside face is independent of the pending bay")

local function addBay(oz, temperature)
    local zone = {temperature = temperature}
    local bay = {zone = zone, w = 10, h = 6, ox = 0, oz = oz, ux = 1, uz = 0, vx = 0, vz = 1, y = 0, ceiling = 9, jobs = true}
    table.insert(currentSite.cache, bay)
    table.insert(currentSite.heat.zones, zone)
    return zone
end

local first = addBay(0, 0)
addBay(6, 3)
currentSite.savedBays = {{x = 1, y = 0, z = 1, temperature = 11}}
currentSite.status, currentSite.jobs = "closed", true
ADS_RoomHeating.onScanned(currentSite)
M.update(cfg.UPDATE_MS)
assert(savedState.current == 11 and savedState.minimum == 8 and savedState.maximum == 13,
    "use the actual room at the mount height without replacing saved extrema")
assert(analogState.current == 3 and not analogState.minimum and not M.reset(analog), "separate bay and analog mode")
assert(outdoorState.current == 0 and transforms == 3, "opposite side of wall remains outside")

local initialLookups, initialFlags, initialDraws = lookups, savedMeter.flags, savedMeter.draws
first.temperature = 11.02
for _ = 1, 4 do M.update(cfg.UPDATE_MS) end
assert(lookups == initialLookups and transforms == 3, "fixed positions reuse their cached bay")
assert(savedMeter.flags == initialFlags and savedMeter.draws == initialDraws, "unchanged tenths do not replicate or redraw")

-- Fast game intervals between two real-time publications must still retain
-- the cold reading. RESET must discard that already-accumulated reading.
outside = -7.3
gameTime = gameTime + cfg.WEATHER_SAMPLE_GAME_MS
M.update(10)
outside = 2
gameTime = gameTime + cfg.WEATHER_SAMPLE_GAME_MS
M.update(cfg.UPDATE_MS - 10)
assert(outdoorState.current == 2 and outdoorState.minimum == -7.3 and outdoorState.maximum == 2)
local peer, peerState = newMeter(false, true, false, -1, 5, 1)
M.update(0)
outside = -9
gameTime = gameTime + cfg.WEATHER_SAMPLE_GAME_MS
M.update(10)
outside = 1
assert(M.reset(outdoor) and outdoorState.minimum == 1 and outdoorState.maximum == 1)
M.update(cfg.UPDATE_MS)
assert(outdoorState.minimum == 1 and peerState.minimum == -9, "reset only this meter, including pending samples")

local group = currentSite.heat.thermometerZones[first]
group.minimum, group.maximum = 4, 17
first.temperature = 12
M.update(cfg.UPDATE_MS)
assert(savedState.current == 12 and savedState.minimum == 4 and savedState.maximum == 17, "preserve intermediate solver extrema")
local xml = saveXml()
M.saveToXMLFile(savedMeter, xml, "meter")
M.saveToXMLFile(analog, xml, "analog")
assert(xml["meter#minimum"] == 4 and xml["meter#maximum"] == 17 and xml["analog#minimum"] == nil)

function streamWriteBool(stream, value) table.insert(stream, {value, 1}) return value end
function streamWriteUIntN(stream, value, bits) assert(value >= 0 and value < 2 ^ bits) table.insert(stream, {value, bits}) end
local function read(stream, bits)
    local field = table.remove(stream, 1)
    assert(field[2] == bits)
    return field[1]
end
function streamReadBool(stream) return read(stream, 1) end
function streamReadUIntN(stream, bits) return read(stream, bits) end
bit32 = {btest = function(mask, flag) return mask == flag end}
local fromServer = {getIsServer = function() return true end}
local fromClient = {getIsServer = function() return false end}
local remote, remoteState = newMeter(false, false, true, 1, 5, 1)
local remoteAnalog, remoteAnalogState = newMeter(true, false, true, 1, 2, 8)
local stream = {}
M.onWriteStream(savedMeter, stream)
M.onWriteStream(analog, stream)
M.onReadStream(remote, stream)
M.onReadStream(remoteAnalog, stream)
assert(#stream == 0 and remoteState.current == 12 and remoteState.minimum == 4 and remoteState.maximum == 17)
assert(remoteAnalogState.current == 3 and not remoteAnalogState.minimum and not M.reset(remote))
local flush = ADS_RoomProbe.flushHeat
ADS_RoomProbe.flushHeat = function(site)
    assert(site == currentSite)
    first.temperature = 13
    group.minimum, group.maximum = 10, 13
end
assert(M.reset(savedMeter) and savedState.minimum == 13 and savedState.maximum == 13,
    "reset must include elapsed room heat since the last publication")
ADS_RoomProbe.flushHeat = flush
M.onWriteUpdateStream(savedMeter, stream, fromClient, 16)
M.onReadUpdateStream(remote, stream, 0, fromServer)
assert(#stream == 0 and remoteState.minimum == 13 and remoteState.maximum == 13)
M.onWriteUpdateStream(savedMeter, stream, fromClient, 0)
M.onReadUpdateStream(remote, stream, 0, fromServer)
assert(#stream == 0 and remoteState.minimum == 13)

-- Dedicated hosts may still be clients according to the placeable.
g_isDedicatedServer = true
local dedicated, restored = newMeter(false, true, true, 1, 5, 1, nil, xml)
M.update(cfg.UPDATE_MS)
assert(dedicated.draws == 0 and restored.minimum == 4 and restored.maximum == 17)
M.onDelete(dedicated)
M.onDelete(savedMeter)
assert(not currentSite.heat.thermometerZones[first] and not M.instances[savedMeter])
assert(not unitListeners[savedMeter] and not unitListeners[dedicated])
currentSite.invalid = true
ADS_RoomHeating.update(cfg.UPDATE_MS, false)
M.update(cfg.UPDATE_MS)
assert(analogState.current == outside, "removing the room falls back to actual weather")
M.onDelete(analog)
assert(not currentSite.heat.thermometerZones, "drop room observers when the last meter is deleted")
M.clear()
ADS_RoomHeating.clear()

-- Rooms left warm after appliance removal are restored one site per frame.
-- The first site's pending footprint cannot mask an unrelated queued room.
do
    local data = {}
    for i, z in ipairs({1, 201}) do
        local key = string.format("roomHeat.site(%d).bay(0)", i - 1)
        data[key .. "#x"], data[key .. "#y"], data[key .. "#z"], data[key .. "#temperature"] = 1, 0, z, 20
    end
    g_currentMission.missionInfo = {savegameDirectory = "test"}
    function fileExists() return true end
    function loadXMLFile() return data end
    function hasXMLProperty(file, key) return file[key .. ".bay(0)#x"] ~= nil end
    function getXMLFloat(file, key) return file[key] end
    function delete() end

    outside = -6
    saved["meter#minimum"], saved["meter#maximum"] = 18, 21
    local _, queued = newMeter(false, true, false, 1, 5, 1, nil, saved)
    local _, scanning = newMeter(false, true, false, 1, 5, 201, nil, saved)
    local _, beyondBay = newMeter(false, true, false, 1, 5, 8)
    local _, distant = newMeter(false, true, false, 1, 5, 401)
    local revision = ADS_RoomHeating.thermometerRevision
    ADS_RoomHeating.loadResidual()
    local loadedRevision = ADS_RoomHeating.thermometerRevision
    ADS_RoomHeating.update(0, false)
    M.update(0)
    assert(currentSite.z == 201 and scanning.current == nil and queued.current == nil
        and queued.minimum == 18 and queued.maximum == 21, "queued restoration must not publish outdoor air")
    assert(loadedRevision ~= revision and beyondBay.current == nil and distant.current == -6)

    local function settle(oz)
        addBay(oz, 0)
        currentSite.status, currentSite.jobs = "closed", true
        ADS_RoomHeating.onScanned(currentSite)
        M.update(0)
    end
    settle(200)
    assert(scanning.current == 20 and scanning.minimum == 18 and scanning.maximum == 21 and queued.current == nil)
    ADS_RoomHeating.update(0, false)
    M.update(0)
    assert(currentSite.z == 1 and queued.current == nil and beyondBay.current == nil)
    settle(0)
    assert(queued.current == 20 and queued.minimum == 18 and queued.maximum == 21)
    assert(beyondBay.current == -6 and beyondBay.minimum == -6, "unconfirmed mounting positions fall back after the scan")
    M.clear()
    ADS_RoomHeating.clear()
end

-- Exercise the observer attachment in the actual room solver as well.
function addModEventListener() end
dofile("scripts/ADS_RoomProbe.lua")
local groupReadings = {}
local zone = {id = 1, temperature = 10, capacity = 1, loss = 1}
local heat = {live = true, elapsed = 0, speed = 1, seconds = 0, power = 0, outside = 0,
    links = {}, zones = {zone}, thermometerZones = {[zone] = groupReadings}, lastGameMs = 0}
local simulated = {status = "closed", jobs = true, elapsed = 0, heat = heat, animations = {}}
g_currentMission.environment = {currentDay = 0, dayTime = 3600000}
outside = -10
ADS_RoomProbe.flushHeat(simulated)
local cold = zone.temperature
assert(cold < 0 and groupReadings.minimum == cold)
outside = 20
g_currentMission.environment.dayTime = 7200000
ADS_RoomProbe.flushHeat(simulated)
assert(zone.temperature > 0 and groupReadings.minimum == cold and groupReadings.maximum == zone.temperature)

-- Check the actual I3D presentation contract separately from the sampling stubs.
local parameters, writes, visibility, scale = {}, 0, {}, nil
function setVisibility(node, enabled) visibility[node] = enabled end
function setScale(node, x, y, z)
    assert(node == 42 and x == 1 and z == 1)
    scale = y
end
function setShaderParameter(node, key, a, b, c, sign, shared)
    assert(node == 40 and shared == false)
    parameters[key] = table.concat({a, b, c, sign}, "/")
    writes = writes + 1
end
local face = {display = 40}
local instrument = {adsThermometer = face}
applyReading(instrument)
assert(visibility[40] == false and writes == 0)
face.current, face.minimum, face.maximum = -8.3, -17.6, 22
applyReading(instrument)
assert(visibility[40] and writes == 3)
assert(parameters.currentDigits == "0/127/79/1" and parameters.minimumDigits == "6/7/125/2")
assert(parameters.maximumDigits == "91/91/63/0")
face.current = -8.31
applyReading(instrument)
assert(writes == 3)
face.current = -0.02
applyReading(instrument)
assert(writes == 4 and parameters.currentDigits == "0/63/63/0")

-- The unit is local presentation: readings stay in Celsius.
local material, gloss, swaps = "celsius", "celsius", 0
local pendingDiffuse, pendingGloss
Utils = {getFilename = function(name, directory) return directory .. name end}
function getMaterial(node, index) assert(node == 43 and index == 0) return material end
function setMaterialDiffuseMapFromFile(old, name, wrap, srgb, shared)
    assert(old == material and wrap == false and srgb == true and shared == false)
    pendingDiffuse = name
    return "diffuseCopy"
end
function setMaterialGlossMapFromFile(old, name, wrap, srgb, shared)
    assert(old == "diffuseCopy" and wrap == false and srgb == false and shared == false)
    pendingGloss = name
    return "glossCopy"
end
function setMaterial(node, id, index)
    assert(node == 43 and id == "glossCopy" and index == 0, "apply the material holding both maps")
    material, gloss, swaps = pendingDiffuse, pendingGloss, swaps + 1
end
instrument.baseDirectory = "mod/"
face.label, face.unit, face.textures = 43, "C", {C = "c.dds", F = "f.dds"}
face.speculars = {C = "cs.dds", F = "fs.dds"}
applyReading(instrument)
assert(swaps == 0)
fahrenheit = true
face.current, face.minimum, face.maximum = 22.5, -25, 40
applyReading(instrument)
assert(material == "mod/f.dds" and gloss == "mod/fs.dds" and swaps == 1)
assert(face.current == 22.5 and face.maximum == 40)
assert(parameters.currentDigits == "7/91/109/0" and parameters.minimumDigits == "6/79/63/2")
assert(parameters.maximumDigits == "63/102/63/4", "104.0 needs the leading one and a zero in the tens")
face.current, face.minimum, face.maximum = 0, -18, 37.7
applyReading(instrument)
assert(parameters.currentDigits == "79/91/63/0" and parameters.minimumDigits == "0/63/102/1")
assert(parameters.maximumDigits == "111/111/111/0", "99.9 is the last reading without a leading one")
face.minimum, face.maximum = -80, 80
applyReading(instrument)
assert(parameters.minimumDigits == "111/111/111/2" and parameters.maximumDigits == "7/125/63/4")
fahrenheit = false
applyReading(instrument)
assert(material == "mod/c.dds" and gloss == "mod/cs.dds" and swaps == 2)
assert( parameters.maximumDigits == "127/63/63/0")
fahrenheit = true -- The analog scale is printed in Celsius.
face.column, face.display = 42, nil
face.visible, face.shownCurrent = nil, nil
for _, value in ipairs({-40, -20, -8.3, 0, 12.5, 50, 70}) do
    face.current = value
    applyReading(instrument)
    local top = -110 + scale * 111.25
    assert(math.abs(top - (-29 + math.min(50, math.max(-20, value)) * 2.42)) < 0.0001)
end

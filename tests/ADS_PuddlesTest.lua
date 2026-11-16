-- Persistent fluid stains: surface lifetime on game time (time scale and
-- skipped time count), the fade setting, merging, the limit, the savegame
-- round trip and the client hand-over of a stain grown under a live stream.
g_currentModName, g_time = "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
g_currentModDirectory = ""
dofile("scripts/core/ADS_Puddles.lua")

local config = ADS_Config.SERVICE_POINTS.FIELD_DRAIN
local function near(a, b, message) assert(math.abs(a - b) < 0.0001, message .. ": " .. tostring(a) .. " ~= " .. tostring(b)) end

-- Engine and mission stubs.
g_terrainNode = 100
local groundType, terrainDepth, heightType = nil, 1, 0
FieldDensityMap = {GROUND_TYPE = 1}
FieldGroundType = {NONE = 0, GRASS = 7, GRASS_CUT = 8, CULTIVATED = 2,
    getTypeByValue = function(value) return value end}
bit32 = bit32 or {band = function(a, mask) return a % (mask + 1) end, rshift = function(a, n) return math.floor(a / 2 ^ n) end}
getDensityAtWorldPos = function() return groundType or 0 end
getDensityMapHeightTypeAtWorldPos = function() return heightType end
g_densityMapHeightManager = {terrainDetailHeightUpdater = 1}
getTerrainAttributesAtWorldPos = function() return 0, 0, 0, terrainDepth, 0 end
g_currentMission = {
    environment = {currentDay = 10, dayTime = 0},
    fieldGroundSystem = {getDensityMapData = function() return 5, 0, 4 end},
    getIsServer = function() return true end,
    missionInfo = {savegameDirectory = "save"}
}
local function setGameHours(hours)
    g_currentMission.environment.currentDay = 10 + math.floor(hours / 24)
    g_currentMission.environment.dayTime = (hours % 24) * 3600000
end

-- Rendering is ADS_FieldDrain's; count the nodes it is asked for.
local created, deleted, sizes, alphas = 0, 0, {}, {}
local liveFlows = {}
ADS_FieldDrain = {
    getStainRadius = function(liters) return 0.07 + math.sqrt(liters) * 0.1 end,
    createStainNode = function() created = created + 1; return 1000 + created end,
    setStainSize = function(node, liters) sizes[node] = liters end,
    setStainAlpha = function(node, alpha) alphas[node] = alpha end,
    hasClientFlow = function(flowSerial) return liveFlows[flowSerial] == true end
}
function delete(node) deleted = deleted + 1 end

local sent = {}
g_server = {broadcastEvent = function(_, event) sent[#sent + 1] = event end}
ADS_PuddleEvent = {
    newUpsert = function(puddle, serial) return {type = "upsert", id = puddle.id, serial = serial} end,
    newRemove = function(id) return {type = "remove", id = id} end,
    newSync = function(list) return {type = "sync", count = #list} end
}
g_client = {}

-- Surfaces.
assert(ADS_Puddles.classifySurface(0, 0, 0, 55) == "HARD", "a static object is a hard surface")
terrainDepth = 0
assert(ADS_Puddles.classifySurface(0, 0, 0, g_terrainNode) == "HARD", "a painted terrain layer without depth is paved")
terrainDepth = 1
assert(ADS_Puddles.classifySurface(0, 0, 0, g_terrainNode) == "DIRT", "soft terrain off the field is dirt")
groundType = FieldGroundType.GRASS
assert(ADS_Puddles.classifySurface(0, 0, 0, g_terrainNode) == "GRASS", "grass field ground")
groundType = FieldGroundType.CULTIVATED
assert(ADS_Puddles.classifySurface(0, 0, 0, g_terrainNode) == "SOIL", "worked field ground")
heightType = 3
assert(ADS_Puddles.classifySurface(0, 0, 0, g_terrainNode) == "HEAP", "a heap on the terrain")
heightType, groundType = 0, nil

-- A stain on concrete lasts its HARD lifetime in game hours.
setGameHours(0)
local oil = ADS_Puddles.addServer("motorOil", 0, 0, 0, 0, 1, 0, 55, 2, 0)
assert(oil ~= nil and oil.surface == "HARD" and created == 1, "the host renders the new stain")
assert(ADS_Puddles.addServer("motorOil", 5, 0, 5, 0, 1, 0, 55, 0.001, 0) == nil, "a few drops leave no stain")
ADS_Puddles.updateServer(1000)
ADS_Puddles.updateClient(16)
local life = config.PUDDLE_LIFETIME_HOURS.HARD.OIL
setGameHours(life / 2)
ADS_Puddles.updateServer(1000)
near(oil.progress, 0.5, "half the game lifetime is half the progress")
ADS_Puddles.updateClient(16)
ADS_Puddles.updateClient(16)
setGameHours(life / 2 + 1)
ADS_Puddles.updateClient(16)
local alpha = alphas[1001]
assert(alpha ~= nil and alpha > 0 and alpha < 1, "the client fades the stain in the second part of its life")

-- Skipped time (sleeping) and the fade setting count the same game clock.
config.PUDDLE_FADE_SPEED = 2
setGameHours(life / 2 + life / 4)
ADS_Puddles.updateServer(1000)
assert(#ADS_Puddles.getServerPuddles() == 0, "x2 speed ends the stain earlier")
assert(sent[#sent].type == "remove", "clients are told the stain is gone")
config.PUDDLE_FADE_SPEED = 1

-- Coolant on soil soaks in within an hour; same spot merges.
groundType = FieldGroundType.CULTIVATED
local coolant = ADS_Puddles.addServer("coolant", 1, 0, 1, 0, 1, 0, g_terrainNode, 1, 0)
assert(coolant.surface == "SOIL", "coolant on a worked field")
coolant.progress = 0.5
local merged = ADS_Puddles.addServer("coolant", 1.1, 0, 1, 0, 1, 0, g_terrainNode, 1, 0)
assert(merged == coolant and #ADS_Puddles.getServerPuddles() == 1, "same fluid on the same spot grows one stain")
near(coolant.liters, 2, "merged volume")
near(coolant.progress, 0.25, "fresh fluid makes the stain younger")
groundType = nil

-- Almost instant: real seconds, regardless of the game clock.
config.PUDDLE_FADE_SPEED = 0
ADS_Puddles.updateServer(config.PUDDLE_INSTANT_MS)
assert(#ADS_Puddles.getServerPuddles() == 0, "instant setting clears stains in seconds")
config.PUDDLE_FADE_SPEED = 1

-- The limit drops the stain closest to its end.
for index = 1, config.PUDDLE_LIMIT + 1 do
    local puddle = ADS_Puddles.addServer("motorOil", index * 3, 0, 0, 0, 1, 0, 55, 1, 0)
    puddle.progress = index == 2 and 0.9 or 0.1
end
assert(#ADS_Puddles.getServerPuddles() == config.PUDDLE_LIMIT, "the limit holds")
for _, puddle in ipairs(ADS_Puddles.getServerPuddles()) do
    assert(puddle.x ~= 6, "the oldest stain made room")
end

-- Savegame round trip.
local files = {}
createXMLFile = function(_, name) files[name] = {}; return name end
loadXMLFile = function(_, name) return name end
fileExists = function(name) return files[name] ~= nil end
saveXMLFile = function() end
local function store(file, path, value) files[file][path] = value end
setXMLString, setXMLFloat = store, store
getXMLString = function(file, path) return files[file][path] end
getXMLFloat = function(file, path) return files[file][path] end
hasXMLProperty = function(file, path) return files[file][path .. "#fluid"] ~= nil end
local saved = ADS_Puddles.getServerPuddles()[1]
saved.progress = 0.3
assert(ADS_Puddles.saveToXMLFile(), "the server saves stains")
local count = #ADS_Puddles.getServerPuddles()
ADS_Puddles.reset()
ADS_Puddles.loadFromXMLFile()
local loaded = ADS_Puddles.getServerPuddles()
assert(#loaded == count, "every stain loads back")
near(loaded[1].progress, 0.3, "progress survives the save")
assert(loaded[1].surface == "HARD" and loaded[1].key == "motorOil", "surface and fluid survive the save")
ADS_Puddles.reset()

-- Client hand-over: the stain grown under a live stream is adopted, not doubled.
created, deleted = 0, 0
g_server, g_client = nil, {}
liveFlows[7] = true
ADS_Puddles.receiveUpsert({id = 1, key = "motorOil", x = 0, y = 0, z = 0, nx = 0, ny = 1, nz = 0,
    liters = 1, surface = "DIRT", progress = 0}, 7)
assert(created == 0, "the stream's own stain is awaited while it still falls")
liveFlows[7] = nil
ADS_Puddles.onFlowFinished(7, 555)
assert(ADS_Puddles.getClientPuddle(1).node == 555 and created == 0, "the finished stream hands its stain over")
-- The other order: the stream ends before the server stain arrives.
ADS_Puddles.onFlowFinished(8, 556)
ADS_Puddles.receiveUpsert({id = 2, key = "motorOil", x = 3, y = 0, z = 0, nx = 0, ny = 1, nz = 0,
    liters = 1, surface = "DIRT", progress = 0}, 8)
assert(ADS_Puddles.getClientPuddle(2).node == 556 and created == 0, "an orphan stain is adopted later")
-- A merge into an older stain drops the new node.
ADS_Puddles.onFlowFinished(9, 557)
ADS_Puddles.receiveUpsert({id = 2, key = "motorOil", x = 3, y = 0, z = 0, nx = 0, ny = 1, nz = 0,
    liters = 2, surface = "DIRT", progress = 0}, 9)
assert(ADS_Puddles.getClientPuddle(2).node == 556 and deleted == 1 and sizes[556] == 2,
    "a merged stain grows the older node and drops the new one")
-- An orphan without a server stain goes away.
ADS_Puddles.onFlowFinished(10, 558)
g_time = g_time + config.PUDDLE_ORPHAN_MS
ADS_Puddles.updateClient(16)
assert(deleted == 2, "an unclaimed stream stain is deleted")
-- A joining client gets the full list.
ADS_Puddles.receiveSync({{id = 5, key = "coolant", x = 0, y = 0, z = 0, nx = 0, ny = 1, nz = 0,
    liters = 1, surface = "GRASS", progress = 0.5}})
assert(ADS_Puddles.getClientPuddle(1) == nil and ADS_Puddles.getClientPuddle(5).node ~= nil,
    "sync replaces the client's stains")
ADS_Puddles.reset()

print("ADS_PuddlesTest: PASS")

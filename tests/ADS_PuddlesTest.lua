-- Persistent fluid stains: surface lifetime on game time (time scale and
-- skipped time count), the fade setting, merging, the limit, the savegame
-- round trip, pressure washing and the client hand-over of a live stain.
g_currentModName, g_time = "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
g_currentModDirectory = ""
dofile("scripts/core/ADS_Puddles.lua")
dofile("scripts/core/ADS_FieldDrain.lua")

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

-- Keep real stain placement while tracking the nodes and their transforms.
local created, deleted, sizes, alphas = 0, 0, {}, {}
local radii = {}
local liveFlows = {}
local positions, normals = {}, {}
function setTranslation(node, x, y, z) positions[node] = {x, y, z} end
function setDirection(node, _, _, _, nx, ny, nz) normals[node] = {nx, ny, nz} end
ADS_FieldDrain = {
    getStainRadius = function(liters) return 0.07 + math.sqrt(liters) * 0.1 end,
    createStainNode = function() created = created + 1; return 1000 + created end,
    setStainPlacement = ADS_FieldDrain.setStainPlacement,
    setStainSize = function(node, liters, radius) sizes[node], radii[node] = liters, radius end,
    setStainAlpha = function(node, alpha) alphas[node] = alpha end,
    hasClientFlow = function(flowSerial) return liveFlows[flowSerial] == true end
}
function delete(node) deleted = deleted + 1 end

local sent = {}
g_server = {broadcastEvent = function(_, event) sent[#sent + 1] = event end}
ADS_PuddleEvent = {
    newUpsert = function(puddle, serial) return {type = "upsert", id = puddle.id, serial = serial} end,
    newRemove = function(id) return {type = "remove", id = id} end,
    newWash = function(id, washedMs) return {type = "wash", id = id, washedMs = washedMs} end,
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
saved.washedMs = 1800
assert(ADS_Puddles.saveToXMLFile(), "the server saves stains")
files["save/ads_puddles.xml"]["adsPuddles.puddle(1)#washedMs"] = nil
local count = #ADS_Puddles.getServerPuddles()
ADS_Puddles.reset()
ADS_Puddles.loadFromXMLFile()
local loaded = ADS_Puddles.getServerPuddles()
assert(#loaded == count, "every stain loads back")
near(loaded[1].progress, 0.3, "progress survives the save")
near(loaded[1].washedMs, 1800, "partial washing survives the save")
near(loaded[2].washedMs, 0, "older saves default to an unwashed stain")
assert(loaded[1].surface == "HARD" and loaded[1].key == "motorOil", "surface and fluid survive the save")
ADS_Puddles.reset()

-- A month length change can move the calendar in either direction.
-- Age the restored server stain and its client snapshot by one second.
local env = g_currentMission.environment
for _, days in ipairs({{3, 4}, {3, 7}, {24, 13}}) do
    env.currentDay, env.currentMonotonicDay, env.dayTime = days[1], days[1], 86399000
    ADS_Puddles.loadFromXMLFile()
    local stain = ADS_Puddles.getServerPuddles()[1]
    ADS_Puddles.receiveSync({stain})
    ADS_Puddles.updateServer(1000)
    ADS_Puddles.updateClient(16)
    env.currentDay, env.currentMonotonicDay, env.dayTime = days[2], days[1] + 1, 0
    ADS_Puddles.updateServer(1000)
    ADS_Puddles.updateClient(16)
    near((stain.progress - 0.3) * life * 3600, 1, "server stain age after midnight")
    near((ADS_Puddles.getClientPuddle(stain.id).progress - 0.3) * life * 3600, 1, "client stain age after midnight")
    ADS_Puddles.reset()
end
env.currentMonotonicDay = nil

-- Client hand-over: the stain grown under a live stream is adopted, not doubled.
created, deleted = 0, 0
g_server, g_client = nil, {}
liveFlows[7] = true
ADS_Puddles.receiveUpsert({id = 1, key = "motorOil", x = 0, y = 0, z = 0, nx = 0, ny = 1, nz = 0,
    liters = 1, surface = "DIRT", progress = 0}, 7)
assert(created == 0, "the stream's own stain is awaited while it still falls")
liveFlows[7] = nil
positions[555] = {1, 0, 0}
ADS_Puddles.onFlowFinished(7, 555)
assert(ADS_Puddles.getClientPuddle(1).node == 555 and created == 0, "the finished stream hands its stain over")
near(positions[555][1], 0, "the visible stain moves to the server's wash target")
-- The other order: the stream ends before the server stain arrives.
positions[556] = {4, 0, 0}
ADS_Puddles.onFlowFinished(8, 556)
ADS_Puddles.receiveUpsert({id = 2, key = "motorOil", x = 3, y = 0.2, z = 1, nx = 0, ny = 0.8, nz = 0.6,
    liters = 1, surface = "DIRT", progress = 0}, 8)
assert(ADS_Puddles.getClientPuddle(2).node == 556 and created == 0, "an orphan stain is adopted later")
local offset = config.PUDDLE_SURFACE_OFFSET
for index, expected in ipairs({3, 0.2 + 0.8 * offset, 1 + 0.6 * offset}) do
    near(positions[556][index], expected, "the adopted stain sits just above the server's surface")
    near(normals[556][index], ({0, 0.8, 0.6})[index], "the adopted stain follows the server's slope")
end
-- A merge into an older stain drops the new node.
ADS_Puddles.onFlowFinished(9, 557)
ADS_Puddles.receiveUpsert({id = 2, key = "motorOil", x = 3, y = 0.2, z = 1, nx = 0, ny = 0.8, nz = 0.6,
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

-- The native lance cleans only when its ray hits the stain. Charging wash
-- time does not depend on the game clock or the type of fluid.
g_server = {broadcastEvent = function(_, event) sent[#sent + 1] = event end}
local lance = {isActivated = false, raycastNode = 123, washDistance = 5}
local tool = {spec_highPressureWasherLance = lance}
local player = {getHeldHandTool = function() return tool end, getPosition = function() return 0, 0, 0 end}
g_localPlayer = player
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16, DYNAMIC_OBJECT = 32}
RigidBodyType = {STATIC = 1, DYNAMIC = 2}
getRigidBodyType = function() return RigidBodyType.DYNAMIC end
getWorldTranslation = function() return 0, 1.5, 0 end
local dx, dy = 0, -1
localDirectionToWorld = function() return dx, dy, 0 end
local hitNode = g_terrainNode
local raycasts = 0
local interval = config.PUDDLE_WASH_UPDATE_MS
local duration = config.PUDDLE_WASH_DURATION_MS
local function washFor(ms, remoteRay)
    for _ = 1, ms / interval do
        g_time = g_time + interval
        if remoteRay ~= nil then ADS_Puddles.setRemoteSpray(player, remoteRay) end
        ADS_Puddles.updateServer(interval)
        ADS_Puddles.updateClient(interval)
    end
end
raycastClosest = function(x, y, z, dirX, dirY, dirZ, distance, callback, probe, mask)
    raycasts = raycasts + 1
    assert(mask == 63 and distance == lance.washDistance, "the wash ray uses native reach and checks obstacles")
    if dirY < 0 then
        local hitDistance = -y / dirY
        if hitDistance <= distance then
            probe[callback](probe, hitNode, x + dirX * hitDistance, 0, z + dirZ * hitDistance,
                hitDistance, 0, 1, 0)
        end
    end
end
oil = ADS_Puddles.addServer("motorOil", 0, 0, 0, 0, 1, 0, g_terrainNode, 1, 0)
coolant = ADS_Puddles.addServer("coolant", 2, 0, 0, 0, 1, 0, g_terrainNode, 1, 0)
local oilNode = ADS_Puddles.getClientPuddle(oil.id).node
washFor(interval)
assert(raycasts == 0, "an inactive lance does not probe the ground")
lance.isActivated = true
ADS_Puddles.updateServer(interval)
ADS_Puddles.updateClient(interval / 2)
near(alphas[oilNode], 1 - interval / 2 / duration, "the displayed fade interpolates even within the first wash update")
ADS_Puddles.updateClient(interval / 2)
washFor(duration / 2 - interval)
near(oil.washedMs, duration / 2, "three real seconds wash away half the oil stain")
near(alphas[oilNode], 0.5, "the displayed opacity follows washing progress")
near(coolant.washedMs, 0, "a nearby stain outside the jet stays untouched")
dx, dy = 1, 0
washFor(1000)
near(oil.washedMs, duration / 2, "aiming away keeps the partial wash")
dx, dy, hitNode = 0, -1, 777
washFor(interval)
near(oil.washedMs, duration / 2, "the first hit can block the jet")
hitNode = g_terrainNode
washFor(duration / 2 - interval)
assert(#ADS_Puddles.getServerPuddles() == 2, "the oil stain lasts until the full wash time")
washFor(interval)
assert(#ADS_Puddles.getServerPuddles() == 1 and ADS_Puddles.getClientPuddle(oil.id) == nil,
    "the stain disappears after six total seconds of contact")

-- A remote player's current lance must be active and the nozzle must be nearby.
g_localPlayer = nil
local ray = {0, 1.5, 0, 0.8, -0.6, 0}
lance.isActivated = false
washFor(interval, ray)
near(coolant.washedMs, 0, "a remote aim report needs the native activated lance state")
lance.isActivated = true
washFor(interval, {2, 3, 0, 0, -1, 0})
near(coolant.washedMs, 0, "a reported nozzle outside the player's reach cannot wash")
washFor(interval, ray)
near(coolant.washedMs, interval, "the dedicated server uses the remote player's aim")
g_time = g_time + config.PUDDLE_WASH_AIM_TIMEOUT_MS
washFor(interval)
near(coolant.washedMs, interval, "a stale aim report cannot continue washing")
washFor(duration - interval, ray)
assert(#ADS_Puddles.getServerPuddles() == 0, "the same wash duration applies to coolant")
ADS_Puddles.reset()

-- A remote player aims at the visible stain immediately after closing the hose.
-- The first drop on that client was a metre away from the server's first drop.
positions[559] = {1, 0, 0}
ADS_Puddles.onFlowFinished(11, 559)
oil = ADS_Puddles.addServer("motorOil", 0, 0, 0, 0, 1, 0, g_terrainNode, 1, 11)
local visible = positions[ADS_Puddles.getClientPuddle(oil.id).node]
washFor(duration, {visible[1], 1.5, visible[3], 0, -1, 0})
assert(#ADS_Puddles.getServerPuddles() == 0 and ADS_Puddles.getClientPuddle(oil.id) == nil,
    "washing the displayed spot clears the spill without a join snapshot")
ADS_Puddles.reset()

-- Parked leaks share the stain and wash protocol. Interpolate growth on the
-- host and via an upsert while preserving the authoritative size for joiners.
setGameHours(0)
ADS_Puddles.updateServer(1000)
ADS_Puddles.updateClient(16)
setGameHours(48)
local placement = {x = 0, y = 0, z = 0, nx = 0, ny = 1, nz = 0, object = 55}
local seep = ADS_Puddles.addLeakServer("coolant", placement, 0.025)
local seepNode = ADS_Puddles.getClientPuddle(seep.id).node
local growthMs = ADS_Config.SERVICE_POINTS.PARKED_LEAKS.GROWTH_MS
local radius = ADS_FieldDrain.getStainRadius(seep.liters)
near(radii[seepNode], 0, "a parked stain starts from a point")
ADS_Puddles.updateClient(growthMs / 2)
near(radii[seepNode], radius / 2, "a parked stain grows between snapshots")
ADS_Puddles.updateServer(1000)
ADS_Puddles.updateClient(growthMs / 2)
near(seep.progress, 0, "a new stain is not aged by the hours skipped before it formed")
near(radii[seepNode], radius, "the client settles at the server's size")
assert(ADS_Puddles.addLeakServer("coolant", placement, 0.005) == seep, "small drops can grow an existing stain")
near(radii[seepNode], radius, "an update starts at the current visible size")
ADS_Puddles.updateClient(growthMs)
near(radii[seepNode], ADS_FieldDrain.getStainRadius(0.030), "small drops are visible as a smooth increment")
ADS_Puddles.receiveSync({seep})
local entry = ADS_Puddles.getClientPuddle(seep.id)
assert(entry.growth == nil and sizes[entry.node] == seep.liters, "joining clients start at the saved size")
ADS_Puddles.reset()

print("ADS_PuddlesTest: PASS")

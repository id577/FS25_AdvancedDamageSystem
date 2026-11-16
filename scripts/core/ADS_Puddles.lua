-- ==========================================================
--                     PERSISTENT FLUID STAINS
-- ==========================================================
-- A stain left by a field drain or by fluid run over a filler neck. The server
-- owns every stain: it decides the surface under it, ages it with the game
-- clock (time scale and skipped time included), saves it with the savegame and
-- tells the clients. Each client keeps a copy, predicts the same ageing for a
-- smooth fade and renders the stain through ADS_FieldDrain's stain helpers.
-- The stain a client grew under a live stream is adopted by the matching
-- server stain (same flow serial), so a finished drain does not flicker.

ADS_Puddles = ADS_Puddles or {}
local M = ADS_Puddles

M.SURFACES = {"HARD", "DIRT", "GRASS", "SOIL", "HEAP"}
local SURFACE_INDEX = {}
for index, surface in ipairs(M.SURFACES) do SURFACE_INDEX[surface] = index end

local SAVE_FILE = "ads_puddles.xml"
local SAVE_ROOT = "adsPuddles"
local SERVER_UPDATE_MS = 1000

local serverPuddles = {}
local clientPuddles = {}
local orphans = {}
local awaiting = {}
local nextId = 0
local serverElapsed = 0
local lastServerHours, lastClientHours

local function getConfig()
    return ADS_Config.SERVICE_POINTS.FIELD_DRAIN
end

--- Monotone game time in hours (same clock as ADS_Workshop.getAbsoluteHours).
local function getAbsoluteHours()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil then return nil end
    return (tonumber(environment.currentDay) or 0) * 24 + (tonumber(environment.dayTime) or 0) / 3600000
end

local function getGameHoursDelta(lastHours)
    local hours = getAbsoluteHours()
    if hours == nil then return 0, lastHours end
    if lastHours == nil then return 0, hours end
    return math.max(hours - lastHours, 0), hours
end

-- ----------------------------------------------------------
--                    SURFACE AND LIFETIME
-- ----------------------------------------------------------

local function getFieldGroundType(x, y, z)
    local mission = g_currentMission
    if mission == nil or mission.fieldGroundSystem == nil or FieldDensityMap == nil or FieldGroundType == nil
        or getDensityAtWorldPos == nil then return nil end
    local mapId, firstChannel, numChannels = mission.fieldGroundSystem:getDensityMapData(FieldDensityMap.GROUND_TYPE)
    if mapId == nil or mapId == 0 then return nil end
    local bits = getDensityAtWorldPos(mapId, x, y, z)
    local value = bit32.band(bit32.rshift(bits, firstChannel), 2 ^ numChannels - 1)
    return FieldGroundType.getTypeByValue(value)
end

--- Server: what the stain soaks into. The same probes the game uses for wheel
--- contact: a static object (shed floor, road mesh, bridge) is a hard surface;
--- on the terrain a heap, field ground, grass, and a paint layer's depth tell
--- soft ground (depth > 0) from asphalt or concrete painted on the terrain.
function M.classifySurface(x, y, z, object)
    if object ~= nil and object ~= 0 and object ~= g_terrainNode then return "HARD" end
    if g_densityMapHeightManager ~= nil and getDensityMapHeightTypeAtWorldPos ~= nil
        and g_densityMapHeightManager.terrainDetailHeightUpdater ~= nil then
        local heightType = getDensityMapHeightTypeAtWorldPos(g_densityMapHeightManager.terrainDetailHeightUpdater, x, y, z, 0)
        if heightType ~= nil and heightType ~= 0 then return "HEAP" end
    end
    local groundType = getFieldGroundType(x, y, z)
    if groundType ~= nil and groundType ~= FieldGroundType.NONE then
        if groundType == FieldGroundType.GRASS or groundType == FieldGroundType.GRASS_CUT then return "GRASS" end
        return "SOIL"
    end
    if g_terrainNode ~= nil and getTerrainAttributesAtWorldPos ~= nil then
        local _, _, _, depth = getTerrainAttributesAtWorldPos(g_terrainNode, x, y, z, true, true, true, true, false)
        if depth ~= nil and depth <= 0 then return "HARD" end
    end
    return "DIRT"
end

function M.getLifetimeHours(key, surface)
    local lifetimes = getConfig().PUDDLE_LIFETIME_HOURS[surface] or getConfig().PUDDLE_LIFETIME_HOURS.DIRT
    return math.max(tonumber(key == "coolant" and lifetimes.COOLANT or lifetimes.OIL) or 1, 0.001)
end

--- Fade speed setting: x0.1..x10 of the surface lifetime; 0 = almost instant.
function M.getFadeSpeed()
    return math.max(tonumber(getConfig().PUDDLE_FADE_SPEED) or 1, 0)
end

local function advance(puddle, gameHours, realMs)
    local speed = M.getFadeSpeed()
    if speed <= 0 then
        puddle.progress = puddle.progress + realMs / math.max(getConfig().PUDDLE_INSTANT_MS, 1)
    else
        puddle.progress = puddle.progress + gameHours * speed / M.getLifetimeHours(puddle.key, puddle.surface)
    end
end

--- Opacity at a point of the stain's life: full while fresh, then a smooth fade.
function M.getAlpha(progress)
    local hold = getConfig().PUDDLE_FADE_HOLD
    local alpha = math.min(math.max((1 - progress) / math.max(1 - hold, 0.001), 0), 1)
    return alpha * alpha * (3 - 2 * alpha)
end

-- ----------------------------------------------------------
--                         SERVER
-- ----------------------------------------------------------

local function sendUpsert(puddle, flowSerial)
    if g_client ~= nil then M.receiveUpsert(puddle, flowSerial) end
    if g_server ~= nil and ADS_PuddleEvent ~= nil then
        g_server:broadcastEvent(ADS_PuddleEvent.newUpsert(puddle, flowSerial), false)
    end
end

local function sendRemove(id)
    if g_client ~= nil then M.receiveRemove(id) end
    if g_server ~= nil and ADS_PuddleEvent ~= nil then
        g_server:broadcastEvent(ADS_PuddleEvent.newRemove(id), false)
    end
end

local function removeServerPuddle(index)
    local puddle = table.remove(serverPuddles, index)
    if puddle ~= nil then sendRemove(puddle.id) end
end

--- Server: a finished drain or overflow left `liters` on the floor at x, y, z.
--- A stain of the same fluid on the same spot grows instead of stacking a new
--- one; the fresh fluid makes it younger in proportion to its share.
function M.addServer(key, x, y, z, nx, ny, nz, object, liters, flowSerial)
    local config = getConfig()
    liters = tonumber(liters) or 0
    if x == nil or y == nil or liters < config.PUDDLE_MIN_LITERS then return nil end
    for _, puddle in ipairs(serverPuddles) do
        local distance = math.sqrt((puddle.x - x) ^ 2 + (puddle.z - z) ^ 2)
        if puddle.key == key and math.abs(puddle.y - y) < 0.3
            and distance < math.max(config.PUDDLE_MERGE_METERS, 0.5 * ADS_FieldDrain.getStainRadius(puddle.liters)) then
            puddle.progress = puddle.progress * puddle.liters / (puddle.liters + liters)
            puddle.liters = puddle.liters + liters
            sendUpsert(puddle, flowSerial)
            return puddle
        end
    end
    while #serverPuddles >= config.PUDDLE_LIMIT do
        local oldest, oldestIndex = -1, 1
        for index, puddle in ipairs(serverPuddles) do
            if puddle.progress > oldest then oldest, oldestIndex = puddle.progress, index end
        end
        removeServerPuddle(oldestIndex)
    end
    nextId = nextId + 1
    local puddle = {id = nextId, key = key, x = x, y = y, z = z, nx = nx or 0, ny = ny or 1, nz = nz or 0,
        liters = liters, surface = M.classifySurface(x, y, z, object), progress = 0}
    serverPuddles[#serverPuddles + 1] = puddle
    sendUpsert(puddle, flowSerial)
    return puddle
end

function M.updateServer(dt)
    serverElapsed = serverElapsed + dt
    if serverElapsed < SERVER_UPDATE_MS then return end
    local realMs = serverElapsed
    serverElapsed = 0
    local gameHours
    gameHours, lastServerHours = getGameHoursDelta(lastServerHours)
    for index = #serverPuddles, 1, -1 do
        local puddle = serverPuddles[index]
        advance(puddle, gameHours, realMs)
        if puddle.progress >= 1 then removeServerPuddle(index) end
    end
end

function M.getServerPuddles()
    return serverPuddles
end

--- Server: a joining client receives every stain.
function M.synchronize(connection)
    if connection ~= nil and ADS_PuddleEvent ~= nil then
        connection:sendEvent(ADS_PuddleEvent.newSync(serverPuddles))
    end
end

-- ----------------------------------------------------------
--                        SAVEGAME
-- ----------------------------------------------------------

local function getSaveFilePath()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    if missionInfo == nil then return nil end
    local directory = missionInfo.savegameDirectory
    if directory == nil then
        local savegameIndex = tonumber(missionInfo.savegameIndex)
        if savegameIndex == nil then return nil end
        directory = string.format("%ssavegame%d", getUserProfileAppPath(), savegameIndex)
    end
    return directory .. "/" .. SAVE_FILE
end

function M.saveToXMLFile()
    if g_currentMission == nil or not g_currentMission:getIsServer() then return false end
    local fileName = getSaveFilePath()
    if fileName == nil then return false end
    local xmlFile = createXMLFile(SAVE_ROOT, fileName, SAVE_ROOT)
    if xmlFile == nil or xmlFile == 0 then return false end
    for index, puddle in ipairs(serverPuddles) do
        local key = string.format("%s.puddle(%d)", SAVE_ROOT, index - 1)
        setXMLString(xmlFile, key .. "#fluid", puddle.key)
        setXMLString(xmlFile, key .. "#surface", puddle.surface)
        setXMLString(xmlFile, key .. "#position", string.format("%.3f %.3f %.3f", puddle.x, puddle.y, puddle.z))
        setXMLString(xmlFile, key .. "#normal", string.format("%.4f %.4f %.4f", puddle.nx, puddle.ny, puddle.nz))
        setXMLFloat(xmlFile, key .. "#liters", puddle.liters)
        setXMLFloat(xmlFile, key .. "#progress", puddle.progress)
    end
    saveXMLFile(xmlFile)
    delete(xmlFile)
    return true
end

local function readVector(xmlFile, path)
    local text = getXMLString(xmlFile, path)
    if text == nil then return nil end
    local a, b, c = text:match("^%s*(%S+)%s+(%S+)%s+(%S+)%s*$")
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if a == nil or b == nil or c == nil then return nil end
    return a, b, c
end

function M.loadFromXMLFile()
    if g_currentMission == nil or not g_currentMission:getIsServer() then return end
    local fileName = getSaveFilePath()
    if fileName == nil or not fileExists(fileName) then return end
    local xmlFile = loadXMLFile(SAVE_ROOT, fileName)
    if xmlFile == nil or xmlFile == 0 then return end
    local index = 0
    while #serverPuddles < getConfig().PUDDLE_LIMIT do
        local key = string.format("%s.puddle(%d)", SAVE_ROOT, index)
        if not hasXMLProperty(xmlFile, key) then break end
        index = index + 1
        local fluid = getXMLString(xmlFile, key .. "#fluid")
        local x, y, z = readVector(xmlFile, key .. "#position")
        local nx, ny, nz = readVector(xmlFile, key .. "#normal")
        local surface = getXMLString(xmlFile, key .. "#surface")
        local liters = getXMLFloat(xmlFile, key .. "#liters")
        local progress = getXMLFloat(xmlFile, key .. "#progress") or 0
        if fluid ~= nil and x ~= nil and liters ~= nil and liters > 0 and progress < 1 then
            nextId = nextId + 1
            local puddle = {id = nextId, key = fluid, x = x, y = y, z = z, nx = nx or 0, ny = ny or 1, nz = nz or 0,
                liters = liters, surface = SURFACE_INDEX[surface] ~= nil and surface or "DIRT",
                progress = math.max(progress, 0)}
            serverPuddles[#serverPuddles + 1] = puddle
            if g_client ~= nil then M.receiveUpsert(puddle, 0) end
        end
    end
    delete(xmlFile)
end

-- ----------------------------------------------------------
--                         CLIENT
-- ----------------------------------------------------------

local function deleteNode(node)
    if node ~= nil and node ~= 0 then delete(node) end
end

local function placeNode(entry)
    if entry.node ~= nil then return end
    entry.node = ADS_FieldDrain.createStainNode(entry.key, entry.x, entry.y, entry.z, entry.nx, entry.ny, entry.nz)
    entry.alpha = nil
    if entry.node ~= nil then ADS_FieldDrain.setStainSize(entry.node, entry.liters) end
end

local function giveNode(entry, node)
    if entry.node == nil and node ~= nil then
        entry.node = node
        entry.alpha = nil
        ADS_FieldDrain.setStainSize(node, entry.liters)
    else
        -- The stain already shows (a merge into an older stain): drop the new one.
        deleteNode(node)
    end
end

local function copyFields(entry, data)
    entry.key, entry.surface, entry.liters, entry.progress = data.key, data.surface, data.liters, data.progress
    entry.x, entry.y, entry.z = data.x, data.y, data.z
    entry.nx, entry.ny, entry.nz = data.nx, data.ny, data.nz
end

--- Client: a stain was created or changed (grew by a merge).
function M.receiveUpsert(data, flowSerial)
    local entry = clientPuddles[data.id]
    if entry == nil then
        entry = {id = data.id}
        clientPuddles[data.id] = entry
    end
    copyFields(entry, data)
    if entry.node ~= nil then ADS_FieldDrain.setStainSize(entry.node, entry.liters) end
    flowSerial = tonumber(flowSerial) or 0
    if flowSerial > 0 then
        local orphan = orphans[flowSerial]
        if orphan ~= nil then
            orphans[flowSerial] = nil
            giveNode(entry, orphan.node)
        elseif ADS_FieldDrain.hasClientFlow(flowSerial) then
            -- The stream is still running down: the stain it grows is handed over when it ends.
            awaiting[flowSerial] = {id = data.id, expires = g_time + getConfig().PUDDLE_ORPHAN_MS}
            return
        end
    end
    placeNode(entry)
end

function M.receiveRemove(id)
    local entry = clientPuddles[id]
    if entry == nil then return end
    clientPuddles[id] = nil
    deleteNode(entry.node)
end

function M.receiveSync(list)
    for id in pairs(clientPuddles) do M.receiveRemove(id) end
    for _, data in ipairs(list) do M.receiveUpsert(data, 0) end
end

--- Client (ADS_FieldDrain): a live stream ended; `node` is the stain it grew
--- (nil if none). The server stain of the same flow takes it over, now or when
--- its message arrives; without one the stain goes away shortly.
function M.onFlowFinished(flowSerial, node)
    local wait = awaiting[flowSerial]
    if wait ~= nil then
        awaiting[flowSerial] = nil
        local entry = clientPuddles[wait.id]
        if entry ~= nil then
            if node ~= nil then giveNode(entry, node) else placeNode(entry) end
            return
        end
    end
    if node ~= nil then
        orphans[flowSerial] = {node = node, expires = g_time + getConfig().PUDDLE_ORPHAN_MS}
    end
end

function M.updateClient(dt)
    for flowSerial, orphan in pairs(orphans) do
        if g_time >= orphan.expires then
            orphans[flowSerial] = nil
            deleteNode(orphan.node)
        end
    end
    for flowSerial, wait in pairs(awaiting) do
        if g_time >= wait.expires then
            awaiting[flowSerial] = nil
            local entry = clientPuddles[wait.id]
            if entry ~= nil then placeNode(entry) end
        end
    end
    if next(clientPuddles) == nil then
        lastClientHours = nil
        return
    end
    local gameHours
    gameHours, lastClientHours = getGameHoursDelta(lastClientHours)
    for id, entry in pairs(clientPuddles) do
        advance(entry, gameHours, dt)
        if entry.progress >= 1 then
            M.receiveRemove(id)
        elseif entry.node ~= nil then
            local alpha = M.getAlpha(entry.progress)
            if entry.alpha == nil or math.abs(entry.alpha - alpha) > 0.002 then
                entry.alpha = alpha
                ADS_FieldDrain.setStainAlpha(entry.node, alpha)
            end
        end
    end
end

function M.getClientPuddle(id)
    return clientPuddles[id]
end

function M.reset()
    for _, entry in pairs(clientPuddles) do deleteNode(entry.node) end
    for _, orphan in pairs(orphans) do deleteNode(orphan.node) end
    serverPuddles, clientPuddles, orphans, awaiting = {}, {}, {}, {}
    nextId, serverElapsed, lastServerHours, lastClientHours = 0, 0, nil, nil
end

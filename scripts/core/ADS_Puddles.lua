-- ==========================================================
--                     PERSISTENT FLUID STAINS
-- ==========================================================
-- A stain left by a field drain or by fluid run over a filler neck. The server
-- owns every stain: it decides the surface under it, ages it with the monotonic
-- game clock (including sleep and month length changes), saves it and
-- tells the clients. Each client keeps a copy, predicts the same ageing for a
-- smooth fade and renders the stain through ADS_FieldDrain's stain helpers.
-- A pressure washer removes opacity in real time. The server checks where
-- the held lance hits and saves how much of the stain has been washed away.
-- Parked leaks add to the same stains in small increments. Clients interpolate
-- the new radius, and the ordinary save and join snapshots carry the final size.
-- The matching server stain adopts the live stream's node by flow serial
-- and aligns it with the server's wash target without recreating it.

ADS_Puddles = ADS_Puddles or {}
local M = ADS_Puddles

M.SURFACES = {"HARD", "DIRT", "GRASS", "SOIL", "HEAP"}
local SURFACE_INDEX = {}
for index, surface in ipairs(M.SURFACES) do SURFACE_INDEX[surface] = index end

local SAVE_FILE = "ads_puddles.xml"
local SAVE_ROOT = "adsPuddles"
local SERVER_UPDATE_MS = 1000
-- Upserts use positive serials for live drain streams and zero for snapshots.
local PARKED_LEAK_SERIAL = -1

local serverPuddles = {}
local clientPuddles = {}
local orphans = {}
local awaiting = {}
local nextId = 0
local serverElapsed = 0
local lastServerHours, lastClientHours
local remoteSprays = {}
local washElapsed, aimElapsed = 0, 0

local function getConfig()
    return ADS_Config.SERVICE_POINTS.FIELD_DRAIN
end

--- Monotone game time in hours (same clock as ADS_Workshop.getAbsoluteHours).
local function getAbsoluteHours()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil then return nil end
    local day = tonumber(environment.currentMonotonicDay or environment.currentDay) or 0
    return day * 24 + (tonumber(environment.dayTime) or 0) / 3600000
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

function M.findServerStain(key, x, y, z)
    local config = getConfig()
    for _, puddle in ipairs(serverPuddles) do
        if puddle.key == key and math.abs(puddle.y - y) < 0.3 then
            local radius = math.max(config.PUDDLE_MERGE_METERS, 0.5 * ADS_FieldDrain.getStainRadius(puddle.liters))
            if (puddle.x - x) ^ 2 + (puddle.z - z) ^ 2 < radius ^ 2 then return puddle end
        end
    end
end

--- Server: add spilled fluid to a stain on this spot. The fresh fluid makes
--- the stain younger in proportion to its share of the combined volume.
function M.addServer(key, x, y, z, nx, ny, nz, object, liters, flowSerial)
    local config = getConfig()
    liters = tonumber(liters) or 0
    local parkedLeak = flowSerial == PARKED_LEAK_SERIAL
    if x == nil or y == nil or liters <= 0 or (liters < config.PUDDLE_MIN_LITERS and not parkedLeak) then return nil end
    local puddle = M.findServerStain(key, x, y, z)
    if puddle ~= nil then
        local oldShare = puddle.liters / (puddle.liters + liters)
        puddle.progress = puddle.progress * oldShare
        puddle.washedMs = puddle.washedMs * oldShare
        puddle.liters = puddle.liters + liters
        if parkedLeak then puddle.leakUpdateHours = getAbsoluteHours() end
        sendUpsert(puddle, flowSerial)
        return puddle
    end
    if liters < config.PUDDLE_MIN_LITERS then return nil end
    while #serverPuddles >= config.PUDDLE_LIMIT do
        local oldest, oldestIndex = -1, 1
        for index, puddle in ipairs(serverPuddles) do
            if puddle.progress > oldest then oldest, oldestIndex = puddle.progress, index end
        end
        removeServerPuddle(oldestIndex)
    end
    nextId = nextId + 1
    puddle = {id = nextId, key = key, x = x, y = y, z = z, nx = nx or 0, ny = ny or 1, nz = nz or 0,
        liters = liters, surface = M.classifySurface(x, y, z, object), progress = 0, washedMs = 0}
    if parkedLeak then puddle.leakUpdateHours = getAbsoluteHours() end
    serverPuddles[#serverPuddles + 1] = puddle
    sendUpsert(puddle, flowSerial)
    return puddle
end

function M.addLeakServer(key, placement, liters)
    return M.addServer(key, placement.x, placement.y, placement.z, placement.nx, placement.ny, placement.nz,
        placement.object, liters, PARKED_LEAK_SERIAL)
end

-- ----------------------------------------------------------
--                     PRESSURE WASHER
-- ----------------------------------------------------------

local function getHeldLance(player)
    if player == nil or player.isDeleted then return nil end
    local tool = player:getHeldHandTool()
    if tool == nil then return nil end
    return tool.spec_highPressureWasherLance, tool
end

local function getLocalSpray(lance)
    local x, y, z = getWorldTranslation(lance.raycastNode)
    local dx, dy, dz = localDirectionToWorld(lance.raycastNode, 0, 0, 1)
    return {x, y, z, dx, dy, dz}
end

local function isSpraying(lance)
    return lance ~= nil and lance.isActivated and lance.raycastNode ~= nil and lance.raycastNode ~= 0
        and lance.washDistance > 0
end

--- Remote lances are attached to the player model on the server. Only their
--- owner has the nozzle pose used for aiming the native washer.
function M.setRemoteSpray(player, ray)
    local lance, tool = getHeldLance(player)
    if g_server == nil or #serverPuddles == 0 or lance == nil then return end
    local lengthSquared = ray[4] ^ 2 + ray[5] ^ 2 + ray[6] ^ 2
    if not (lengthSquared >= 0.9 and lengthSquared <= 1.1) then return end
    local length = math.sqrt(lengthSquared)
    ray[4], ray[5], ray[6] = ray[4] / length, ray[5] / length, ray[6] / length
    remoteSprays[player] = {tool = tool, ray = ray, receivedAt = g_time}
end

local washProbe = {}

function washProbe:hit(nodeId, x, y, z, distance, nx, ny, nz)
    if nodeId == 0 or ny <= 0.25 then return false end
    if nodeId ~= g_terrainNode and getRigidBodyType(nodeId) ~= RigidBodyType.STATIC then return false end
    local tolerance = getConfig().PUDDLE_WASH_SURFACE_TOLERANCE
    for _, puddle in ipairs(serverPuddles) do
        local dx, dy, dz = x - puddle.x, y - puddle.y, z - puddle.z
        local height = dx * puddle.nx + dy * puddle.ny + dz * puddle.nz
        if math.abs(height) <= tolerance and nx * puddle.nx + ny * puddle.ny + nz * puddle.nz > 0.9
            and dx ^ 2 + dy ^ 2 + dz ^ 2 - height ^ 2 <= ADS_FieldDrain.getStainRadius(puddle.liters) ^ 2 then
            self.hits[puddle] = true
        end
    end
    return false
end

local function findWashedStains(ray, distance, hits)
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.ROAD
        + CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT
    washProbe.hits = hits
    raycastClosest(ray[1], ray[2], ray[3], ray[4], ray[5], ray[6], distance, "hit", washProbe, mask)
    washProbe.hits = nil
end

local function updateWashing(dt, config)
    if #serverPuddles == 0 then
        washElapsed = 0
        return
    end
    washElapsed = washElapsed + dt
    if washElapsed < config.PUDDLE_WASH_UPDATE_MS then return end
    local elapsed = washElapsed
    washElapsed = 0

    local lance = getHeldLance(g_localPlayer)
    if not isSpraying(lance) and next(remoteSprays) == nil then return end
    local hits = {}
    if isSpraying(lance) then findWashedStains(getLocalSpray(lance), lance.washDistance, hits) end
    for player, spray in pairs(remoteSprays) do
        local remoteLance, tool = getHeldLance(player)
        if tool ~= spray.tool or g_time - spray.receivedAt >= config.PUDDLE_WASH_AIM_TIMEOUT_MS then
            remoteSprays[player] = nil
        elseif isSpraying(remoteLance) then
            local x, y, z = player:getPosition()
            local ray = spray.ray
            if (ray[1] - x) ^ 2 + (ray[2] - y) ^ 2 + (ray[3] - z) ^ 2 <= config.PUDDLE_WASH_MAX_NOZZLE_OFFSET ^ 2 then
                findWashedStains(ray, remoteLance.washDistance, hits)
            end
        end
    end

    if next(hits) == nil then return end
    local duration = config.PUDDLE_WASH_DURATION_MS
    for index = #serverPuddles, 1, -1 do
        local puddle = serverPuddles[index]
        if hits[puddle] then
            puddle.washedMs = math.min(puddle.washedMs + elapsed, duration)
            if g_client ~= nil then M.receiveWash(puddle.id, puddle.washedMs) end
            g_server:broadcastEvent(ADS_PuddleEvent.newWash(puddle.id, puddle.washedMs), false)
            if puddle.washedMs >= duration then table.remove(serverPuddles, index) end
        end
    end
end

local function sendLocalSpray(dt)
    if g_server ~= nil or g_client == nil then return end
    local lance = getHeldLance(g_localPlayer)
    local interval = getConfig().PUDDLE_WASH_UPDATE_MS
    if not isSpraying(lance) then
        aimElapsed = interval
        return
    end
    aimElapsed = aimElapsed + dt
    if aimElapsed < interval then return end
    aimElapsed = 0
    g_client:getServerConnection():sendEvent(ADS_PuddleEvent.newSpray(getLocalSpray(lance)))
end

function M.updateServer(dt)
    updateWashing(dt, getConfig())
    serverElapsed = serverElapsed + dt
    if serverElapsed < SERVER_UPDATE_MS then return end
    local realMs = serverElapsed
    serverElapsed = 0
    local gameHours
    gameHours, lastServerHours = getGameHoursDelta(lastServerHours)
    for index = #serverPuddles, 1, -1 do
        local puddle = serverPuddles[index]
        local elapsedHours = gameHours
        if puddle.leakUpdateHours ~= nil then
            -- Fresh fluid arriving just after sleeping was not on the ground during the skip.
            elapsedHours = math.min(gameHours, math.max(lastServerHours - puddle.leakUpdateHours, 0))
            puddle.leakUpdateHours = nil
        end
        advance(puddle, elapsedHours, realMs)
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
        setXMLFloat(xmlFile, key .. "#washedMs", puddle.washedMs)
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
        local washedMs = getXMLFloat(xmlFile, key .. "#washedMs") or 0
        if fluid ~= nil and x ~= nil and liters ~= nil and liters > 0 and progress < 1
            and washedMs < getConfig().PUDDLE_WASH_DURATION_MS then
            nextId = nextId + 1
            local puddle = {id = nextId, key = fluid, x = x, y = y, z = z, nx = nx or 0, ny = ny or 1, nz = nz or 0,
                liters = liters, surface = SURFACE_INDEX[surface] ~= nil and surface or "DIRT",
                progress = math.max(progress, 0), washedMs = math.max(washedMs, 0)}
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
    if entry.node ~= nil then ADS_FieldDrain.setStainSize(entry.node, entry.liters, entry.visualRadius) end
end

local function giveNode(entry, node)
    if entry.node == nil and node ~= nil then
        entry.node = node
        entry.alpha = nil
        -- The local hose pose at the first visible drop can differ from the server's.
        ADS_FieldDrain.setStainPlacement(node, entry.x, entry.y, entry.z, entry.nx, entry.ny, entry.nz)
        ADS_FieldDrain.setStainSize(node, entry.liters, entry.visualRadius)
    else
        -- The stain already shows (a merge into an older stain): drop the new one.
        deleteNode(node)
    end
end

local function copyFields(entry, data)
    entry.key, entry.surface, entry.liters, entry.progress = data.key, data.surface, data.liters, data.progress
    entry.x, entry.y, entry.z = data.x, data.y, data.z
    entry.nx, entry.ny, entry.nz = data.nx, data.ny, data.nz
    entry.washedMs = data.washedMs or 0
    entry.visibleWashedMs = entry.washedMs
end

--- Client: a stain was created or changed (grew by a merge).
function M.receiveUpsert(data, flowSerial)
    local entry = clientPuddles[data.id]
    flowSerial = tonumber(flowSerial) or 0
    local parkedLeak = flowSerial == PARKED_LEAK_SERIAL
    if entry == nil then
        entry = {id = data.id}
        clientPuddles[data.id] = entry
    end
    local visibleWashedMs = entry.visibleWashedMs
    if parkedLeak then
        local initialRadius = entry.visualRadius or (entry.liters ~= nil and ADS_FieldDrain.getStainRadius(entry.liters)) or 0
        entry.visualRadius = initialRadius
        entry.growth = {fromRadius = initialRadius, toRadius = ADS_FieldDrain.getStainRadius(data.liters), elapsed = 0}
        entry.leakSnapshotHours = getAbsoluteHours()
    else
        entry.visualRadius, entry.growth = nil, nil
    end
    copyFields(entry, data)
    if parkedLeak and visibleWashedMs ~= nil and visibleWashedMs < entry.washedMs then
        entry.visibleWashedMs = visibleWashedMs
        M.receiveWash(entry.id, entry.washedMs)
    end
    if entry.node ~= nil then ADS_FieldDrain.setStainSize(entry.node, entry.liters, entry.visualRadius) end
    if flowSerial > 0 then
        local orphan = orphans[flowSerial]
        if orphan ~= nil then
            orphans[flowSerial] = nil
            giveNode(entry, orphan.node)
        elseif ADS_FieldDrain.hasClientFlow(flowSerial) then
            -- The stream is still running down: the stain it grows is handed over when it ends.
            awaiting[flowSerial] = {id = data.id, expires = g_time + getConfig().PUDDLE_ORPHAN_MS}
            entry.awaitingFlow = true
            return
        end
    end
    if not entry.awaitingFlow then placeNode(entry) end
end

function M.receiveRemove(id)
    local entry = clientPuddles[id]
    if entry == nil then return end
    clientPuddles[id] = nil
    deleteNode(entry.node)
end

function M.receiveWash(id, washedMs)
    local entry = clientPuddles[id]
    if entry == nil then return end
    entry.washedMs = washedMs
    entry.washStep = math.max(1, (washedMs - entry.visibleWashedMs) / getConfig().PUDDLE_WASH_UPDATE_MS)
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
            entry.awaitingFlow = nil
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
            if entry ~= nil then
                entry.awaitingFlow = nil
                placeNode(entry)
            end
        end
    end
    if next(clientPuddles) == nil then
        lastClientHours = nil
        return
    end
    sendLocalSpray(dt)
    local gameHours
    gameHours, lastClientHours = getGameHoursDelta(lastClientHours)
    local washDuration = getConfig().PUDDLE_WASH_DURATION_MS
    local growthDuration = math.max(ADS_Config.SERVICE_POINTS.PARKED_LEAKS.GROWTH_MS, 1)
    for id, entry in pairs(clientPuddles) do
        local elapsedHours = gameHours
        if entry.leakSnapshotHours ~= nil then
            elapsedHours = math.min(gameHours, math.max(lastClientHours - entry.leakSnapshotHours, 0))
            entry.leakSnapshotHours = nil
        end
        advance(entry, elapsedHours, dt)
        if entry.visibleWashedMs < entry.washedMs then
            entry.visibleWashedMs = math.min(entry.visibleWashedMs + dt * entry.washStep, entry.washedMs)
        end
        if entry.progress >= 1 or entry.visibleWashedMs >= washDuration then
            M.receiveRemove(id)
        elseif entry.node ~= nil then
            local growth = entry.growth
            if growth ~= nil then
                growth.elapsed = growth.elapsed + dt
                local fraction = math.min(growth.elapsed / growthDuration, 1)
                entry.visualRadius = growth.fromRadius + (growth.toRadius - growth.fromRadius) * fraction
                ADS_FieldDrain.setStainSize(entry.node, entry.liters, entry.visualRadius)
                if fraction >= 1 then entry.growth = nil end
            end
            local alpha = M.getAlpha(entry.progress) * (1 - entry.visibleWashedMs / washDuration)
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
    remoteSprays, washElapsed, aimElapsed = {}, 0, 0
end

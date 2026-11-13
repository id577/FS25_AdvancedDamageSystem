-- ==========================================================
--                     FIELD FLUID DRAIN
-- ==========================================================
-- The server meters fluid through the plug and sends any fluid that reaches
-- a tray into its fill unit. Client snapshots drive the gravity stream and
-- floor stain. Consumable and cart levels use their existing sync and saving;
-- open drains and stains are transient. Each vehicle's points drain independently.

ADS_FieldDrain = ADS_FieldDrain or {}
local M = ADS_FieldDrain
local EFFECT_ID = "FIELD_DRAIN"
local PUDDLE_ASSET = "effects/fieldDrain/puddle.i3d"
local modDirectory = g_currentModDirectory
local serverFlows, pendingPlugs, clientFlows, puddles = {}, {}, {}, {}
local serial = 0
local puddleAsset, puddleRequest

local function getConfig()
    return ADS_Config.SERVICE_POINTS.FIELD_DRAIN
end

local floorProbe = {}

function floorProbe:hit(actorId, x, y, z, distance, nx, ny, nz)
    if distance > 0 and distance < self.distance and ny > 0.25 then
        self.distance, self.y, self.nx, self.ny, self.nz = distance, y, nx, ny, nz
    end
    return true
end

local function findFloor(x, y, z)
    local drop = getConfig().MAX_DROP_METERS
    floorProbe.distance = math.huge
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.ROAD
    raycastAll(x, y, z, 0, -1, 0, drop, "hit", floorProbe, mask, false, true)
    if floorProbe.distance < math.huge then
        return floorProbe.y, floorProbe.nx, floorProbe.ny, floorProbe.nz
    end
    local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, y, z)
    if y > terrainY and y - terrainY <= drop then return terrainY, 0, 1, 0 end
end

function M.isActive(vehicle, key)
    local flows, visuals = serverFlows[vehicle], clientFlows[vehicle]
    if key ~= nil then
        local visual = visuals ~= nil and visuals[key] or nil
        return (flows ~= nil and flows[key] ~= nil) or (visual ~= nil and visual.active) or false
    end
    if flows ~= nil then return true end
    if visuals ~= nil then
        for _, flow in pairs(visuals) do
            if flow.active then return true end
        end
    end
    return false
end

local function updateOutlet(vehicle, flow)
    flow.x, flow.y, flow.z = ADS_ServicePoints.getOffsetPosition(vehicle, flow.outlet)
    if flow.spout ~= nil then setTranslation(flow.spout, flow.x, flow.y, flow.z) end
end

-- ==========================================================
--                      SERVER FLOW
-- ==========================================================

--- Where the stream of this drain would go if the plug were opened now: "spill" (no drain
--- cart under the outlet), "noRoom" (the cart cannot hold what is left in the system) or
--- "cart". Also returns the liters to drain and the cart's free room. Nil when the system
--- is empty or the point has no outlet. Client-safe: it reads only synced levels.
function M.getCatchForecast(vehicle, key)
    if vehicle == nil or vehicle.isDeleted or ADS_ServicePoints.getDrainOutletOffset == nil then return nil end
    local outlet = ADS_ServicePoints.getDrainOutletOffset(vehicle, key)
    if outlet == nil then return nil end
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    local liters = (capacity or 0) * (level or 0)
    if liters < 0.05 then return nil end
    local x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, outlet)
    if x == nil then return nil end
    local cart = ADS_OilDrainCart ~= nil and ADS_OilDrainCart.findStreamReceiver(x, y, z, getConfig().MAX_DROP_METERS) or nil
    if cart == nil then return "spill", liters, 0 end
    local room = ADS_OilDrainCart.getStreamRoom(cart, key)
    if room + 0.05 < liters then return "noRoom", liters, room end
    return "cart", liters, room
end

local function syncFlow(vehicle, flow, active)
    local token = active and flow.serial or -flow.serial
    if g_client ~= nil then M.receive(vehicle, flow.key, flow.spilled, token, flow.cartDrop) end
    ADS_EffectSyncEvent.send(vehicle, EFFECT_ID, flow.key, flow.spilled, token, flow.cartDrop)
end

local function updateReceiver(flow)
    flow.cartDrop = 0
    if ADS_OilDrainCart == nil then return nil end
    local cart, drop = ADS_OilDrainCart.findStreamReceiver(flow.x, flow.y, flow.z, getConfig().MAX_DROP_METERS)
    if cart == nil then return nil end
    if flow.floorY == nil then flow.floorY = findFloor(flow.x, flow.y, flow.z) or -math.huge end
    if flow.y - drop <= flow.floorY then return nil end
    flow.cartDrop = drop
    return cart
end

local function startFlow(vehicle, key, player)
    if vehicle == nil or not vehicle.isServer or ADS_ServicePoints.getDrainBlockKey(vehicle, player, key) ~= nil then
        return false
    end
    local config = getConfig()
    local rate = config.LITERS_PER_SECOND[key]
    if rate == nil then return false end
    local x, y, z = ADS_ServicePoints.getDrainPosition(vehicle, key)
    if x == nil then return false end
    local outlet = ADS_ServicePoints.getDrainOutletOffset(vehicle, key)
    if outlet == nil then return false end

    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    local liters = capacity * level
    local duration = math.max(config.MIN_DURATION_MS, math.min(1000 * liters / rate, config.MAX_DURATION_MS))
    serial = serial + 1
    local flow = {key = key, serial = serial, outlet = outlet, startX = x, startY = y, startZ = z,
        rate = liters / duration, remaining = liters, spilled = 0, elapsed = 0, syncElapsed = 0}
    local flows = serverFlows[vehicle]
    if flows == nil then
        flows = {}
        serverFlows[vehicle] = flows
    end
    flows[key] = flow
    updateOutlet(vehicle, flow)
    updateReceiver(flow)
    syncFlow(vehicle, flow, true)
    return true
end

function M.beginPlugServer(vehicle, key, player)
    if vehicle == nil or not vehicle.isServer or getConfig().LITERS_PER_SECOND[key] == nil
        or ADS_ServicePoints.getDrainBlockKey(vehicle, player, key) ~= nil then return false end
    local config = ADS_Config.SERVICE_POINTS.RATCHET
    local readyAt = g_time + config.DURATION_MS
    pendingPlugs[player] = {vehicle = vehicle, key = key, tool = player:getHeldHandTool(),
        readyAt = readyAt, expiresAt = readyAt + config.FINISH_GRACE_MS, nextCheck = g_time}
    return true
end

local function isPlugWorkValid(player, pending)
    return g_time < pending.expiresAt and not player.isDeleted and player:getHeldHandTool() == pending.tool
        and ADS_ServicePoints.getDrainBlockKey(pending.vehicle, player, pending.key) == nil
end

function M.finishPlugServer(vehicle, key, player)
    local pending = player ~= nil and pendingPlugs[player] or nil
    if pending == nil or pending.vehicle ~= vehicle or pending.key ~= key then return false end
    if not isPlugWorkValid(player, pending) then
        pendingPlugs[player] = nil
        return false
    end
    if g_time < pending.readyAt then
        pending.confirmed = true
        return true
    end
    pendingPlugs[player] = nil
    return startFlow(vehicle, key, player)
end

local function finishFlow(vehicle, flow)
    local flows = serverFlows[vehicle]
    flows[flow.key] = nil
    if next(flows) == nil then serverFlows[vehicle] = nil end
    if not vehicle.isDeleted then
        syncFlow(vehicle, flow, false)
        ADS_ConsumableActionEvent.refreshDialogs(vehicle)
    end
end

local function stepFlow(vehicle, flow, config)
    if vehicle.isDeleted or ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, flow.key) ~= nil then return false end
    local x, y, z = ADS_ServicePoints.getDrainPosition(vehicle, flow.key)
    if x == nil or (x - flow.startX)^2 + (y - flow.startY)^2 + (z - flow.startZ)^2 > config.MAX_MOVEMENT_METERS^2 then
        return false
    end
    local liters = math.min(flow.remaining, flow.rate * flow.elapsed)
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, flow.key)
    local emptying = capacity * level <= liters + 0.000001
    local amount = liters
    if emptying then amount = nil end
    local changed, drained = ADS_Consumables.drainFluid(vehicle, flow.key, amount, false)
    if not changed or drained <= 0 then return false end
    updateOutlet(vehicle, flow)
    local cart = updateReceiver(flow)
    local captured = cart ~= nil and ADS_OilDrainCart.collectStreamServer(cart, flow.key, drained) or 0
    flow.spilled = flow.spilled + math.max(drained - captured, 0)
    flow.remaining = flow.remaining - drained
    return not emptying and flow.remaining > 0.000001
end

function M.updateServer(dt)
    if next(serverFlows) == nil and next(pendingPlugs) == nil then return end
    local config = getConfig()
    for vehicle, flows in pairs(serverFlows) do
        for _, flow in pairs(flows) do
            flow.elapsed = flow.elapsed + dt
            if flow.elapsed >= config.UPDATE_MS then
                if stepFlow(vehicle, flow, config) then
                    flow.syncElapsed = flow.syncElapsed + flow.elapsed
                    flow.elapsed = 0
                    if flow.syncElapsed >= config.SYNC_MS then
                        flow.syncElapsed = flow.syncElapsed % config.SYNC_MS
                        syncFlow(vehicle, flow, true)
                        ADS_ConsumableActionEvent.refreshDialogs(vehicle)
                    end
                else
                    finishFlow(vehicle, flow)
                end
            end
        end
    end
    for player, pending in pairs(pendingPlugs) do
        if pending.confirmed and g_time >= pending.readyAt then
            M.finishPlugServer(pending.vehicle, pending.key, player)
        elseif g_time >= pending.nextCheck then
            if isPlugWorkValid(player, pending) then
                pending.nextCheck = g_time + config.UPDATE_MS
            else
                pendingPlugs[player] = nil
            end
        end
    end
end

-- ==========================================================
--                     STREAM AND PUDDLE
-- ==========================================================

local function getPuddleTemplate(key)
    if g_i3DManager == nil then return nil end
    if puddleAsset == nil then
        puddleAsset, puddleRequest = g_i3DManager:loadSharedI3DFile(modDirectory .. PUDDLE_ASSET, false, false)
        puddleAsset = puddleAsset or 0
    end
    if puddleAsset == 0 or getNumOfChildren(puddleAsset) < 2 then return nil end
    return getChildAt(puddleAsset, key == "coolant" and 1 or 0)
end

local function addPuddle(flow)
    local x, z, floorY, nx, ny, nz = flow.x, flow.z, flow.floorY, flow.nx, flow.ny, flow.nz
    if flow.cartDrop > 0 and ADS_OilDrainCart ~= nil then
        local cart = ADS_OilDrainCart.findStreamReceiver(flow.x, flow.y, flow.z, getConfig().MAX_DROP_METERS)
        if cart ~= nil then
            local lipX, lipY, lipZ = ADS_OilDrainCart.getStreamOverflowPosition(cart, flow.x, flow.impactY, flow.z)
            local surfaceY, surfaceNX, surfaceNY, surfaceNZ = findFloor(lipX, lipY, lipZ)
            if surfaceY ~= nil then
                x, z, floorY, nx, ny, nz = lipX, lipZ, surfaceY, surfaceNX, surfaceNY, surfaceNZ
            end
        end
    end
    if floorY == nil then return end
    local template = getPuddleTemplate(flow.key)
    if template == nil or template == 0 then return end
    local node = clone(template, false, false, false)
    if node == nil or node == 0 then return end
    link(getRootNode(), node)
    local offset = getConfig().PUDDLE_SURFACE_OFFSET
    setTranslation(node, x + nx * offset, floorY + ny * offset, z + nz * offset)
    -- Local Y follows the surface normal; local Z lies along the surface.
    setDirection(node, -nx * nz, -ny * nz, 1 - nz * nz, nx, ny, nz)
    setVisibility(node, true)
    flow.puddle = node
end

local function sizePuddle(flow, config)
    if flow.puddle == nil then return end
    local radius = math.min(config.PUDDLE_MAX_RADIUS,
        config.PUDDLE_MIN_RADIUS + math.sqrt(flow.visibleLiters) * config.PUDDLE_RADIUS_PER_ROOT_LITER)
    setScale(flow.puddle, radius, 1, radius * 0.82)
end

local function finishVisual(vehicle, flow)
    if flow.stream ~= nil then adsCanisterHandTool.deletePourStream(flow.stream) end
    if flow.spout ~= nil then delete(flow.spout) end
    if flow.puddle ~= nil then
        local config = getConfig()
        flow.visibleLiters = flow.liters
        sizePuddle(flow, config)
        if #puddles >= config.PUDDLE_LIMIT then delete(table.remove(puddles, 1).node) end
        puddles[#puddles + 1] = {node = flow.puddle, expires = g_time + config.PUDDLE_LIFETIME_MS}
    end
    local flows = clientFlows[vehicle]
    flows[flow.key] = nil
    if next(flows) == nil then clientFlows[vehicle] = nil end
end

function M.receive(vehicle, key, liters, token, cartDrop)
    local active, sequence = token > 0, math.abs(token)
    local flows = clientFlows[vehicle]
    local flow = flows ~= nil and flows[key] or nil
    if flow ~= nil and flow.serial ~= sequence then
        finishVisual(vehicle, flow)
        flow = nil
    end
    if flow == nil then
        if not active and liters <= 0 then return end
        flow = {key = key, serial = sequence, visibleLiters = 0}
        if flows == nil then flows = {} end
        flows[key] = flow
        clientFlows[vehicle] = flows
    end
    flow.active, flow.liters, flow.lastSync, flow.cartDrop = active, liters, g_time, cartDrop or 0
    if flow.outlet == nil then
        flow.outlet = ADS_ServicePoints.getDrainOutletOffset(vehicle, key)
        if flow.outlet == nil then return end
        updateOutlet(vehicle, flow)
        flow.floorY, flow.nx, flow.ny, flow.nz = findFloor(flow.x, flow.y, flow.z)
    elseif active then
        updateOutlet(vehicle, flow)
    end
    flow.impactY = flow.cartDrop > 0 and flow.y - flow.cartDrop or flow.floorY
    if active and flow.impactY ~= nil and flow.spout == nil then
        flow.spout = createTransformGroup("adsFieldDrain")
        link(getRootNode(), flow.spout)
        setTranslation(flow.spout, flow.x, flow.y, flow.z)
        flow.stream = adsCanisterHandTool.createPourStream(flow.spout)
    elseif flow.impactY == nil and flow.stream ~= nil then
        adsCanisterHandTool.resetPourStream(flow.stream)
    end
end

function M.updateClient(dt)
    if next(clientFlows) == nil and #puddles == 0 then return end
    local config = getConfig()
    for vehicle, flows in pairs(clientFlows) do
        for _, flow in pairs(flows) do
            if vehicle.isDeleted or g_time - flow.lastSync > config.SYNC_TIMEOUT_MS then
                flow.active = false
            end
            if flow.active and flow.spout ~= nil then updateOutlet(vehicle, flow) end
            local drop = flow.impactY ~= nil and math.max(flow.y - flow.impactY, 0) or nil
            local flowing = drop ~= nil and flow.stream ~= nil and adsCanisterHandTool.updatePourStream(
                flow.stream, flow.active, flow.key, config.STREAM_RADIUS, 0, dt, false, drop)
            if flow.x ~= nil and flow.liters > 0.000001 and (not flowing or flow.stream.head >= drop) then
                if flow.puddle == nil then addPuddle(flow) end
                flow.visibleLiters = flow.visibleLiters + (flow.liters - flow.visibleLiters) * math.min(dt / config.SYNC_MS, 1)
                sizePuddle(flow, config)
            end
            if not flow.active and not flowing then finishVisual(vehicle, flow) end
        end
    end
    while puddles[1] ~= nil and g_time >= puddles[1].expires do
        delete(table.remove(puddles, 1).node)
    end
end

function M.reset()
    for vehicle, flows in pairs(clientFlows) do
        for _, flow in pairs(flows) do finishVisual(vehicle, flow) end
    end
    for _, puddle in ipairs(puddles) do delete(puddle.node) end
    if puddleAsset ~= nil and puddleAsset ~= 0 then delete(puddleAsset) end
    if puddleRequest ~= nil then g_i3DManager:releaseSharedI3DFile(puddleRequest) end
    serverFlows, pendingPlugs, clientFlows, puddles = {}, {}, {}, {}
    puddleAsset, puddleRequest, serial = nil, nil, 0
end

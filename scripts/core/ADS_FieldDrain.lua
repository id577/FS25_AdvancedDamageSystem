-- ==========================================================
--                     FIELD FLUID DRAIN
-- ==========================================================
-- The server meters fluid through the plug and sends any fluid that reaches
-- a tray into its fill unit. Client snapshots drive the gravity stream and
-- floor stain. Consumable and cart levels use their existing sync and saving;
-- open drains are transient. Each vehicle's points drain independently.
-- A header plug reserves its point during the turn and retains the original
-- mount and flow until confirmation, including early network confirmations.
-- Catalog-declared service hoses use ADS_DrainHose's moving held outlet and
-- can also intercept a purchased waste drum through ADS_OilDrainCart.
-- Their short pressure arc and the vertical catch column share the same
-- gravity, launch direction and flight time as the visible pour stream.
-- Each drain leaves one stain at the first spill, even if the hose moves
-- or a container catches the rest. The server fixes its position and slope.
-- Fluid spilled over a filler neck (manual refill past the overfill ceiling)
-- leaves the same stain on the floor below the filler. A finished stain becomes
-- a persistent ADS_Puddles stain (surface, game-time fade, savegame, MP sync).

ADS_FieldDrain = ADS_FieldDrain or {}
local M = ADS_FieldDrain
local EFFECT_ID = "FIELD_DRAIN"
local SPILL_EFFECT_ID = "OVERFILL_SPILL"
local SPILL_SLOT_PREFIX = "spill:"
local PUDDLE_ASSET = "effects/fieldDrain/puddle.i3d"
local SPILL_EPSILON = 0.000001
local STREAM_LOOP_ACTIVE, STREAM_LOOP_STOP = {active = true, loops = 0}, {active = false}
local modDirectory = g_currentModDirectory
local serverFlows, pendingPlugs, clientFlows = {}, {}, {}
local serverSpills = {}
local serial = 0
local puddleAsset, puddleRequest

local function getConfig()
    return ADS_Config.SERVICE_POINTS.FIELD_DRAIN
end

local floorProbe = {}

--- A stain stays where it was put, so only a surface that never moves can hold
--- it: the terrain or a static body. Kinematic parts (lift ramps and arms,
--- animated platforms) are skipped and the fluid lands on the floor below.
local function isFixedSurface(actorId)
    if actorId == nil or actorId == 0 or actorId == g_terrainNode then return true end
    if getRigidBodyType == nil or RigidBodyType == nil then return true end
    return getRigidBodyType(actorId) == RigidBodyType.STATIC
end

function floorProbe:hit(actorId, x, y, z, distance, nx, ny, nz)
    if distance > 0 and distance < self.distance and ny > 0.25 and isFixedSurface(actorId) then
        self.distance, self.y, self.nx, self.ny, self.nz, self.object = distance, y, nx, ny, nz, actorId
    end
    return true
end

--- Floor height and normal below a point, and the object hit (the terrain node
--- for the terrain): the surface ADS_Puddles classifies.
local function findFloor(x, y, z)
    local drop = getConfig().MAX_DROP_METERS
    floorProbe.distance, floorProbe.object = math.huge, nil
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.ROAD
    raycastAll(x, y, z, 0, -1, 0, drop, "hit", floorProbe, mask, false, true)
    if floorProbe.distance < math.huge then
        return floorProbe.y, floorProbe.nx, floorProbe.ny, floorProbe.nz, floorProbe.object
    end
    local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, y, z)
    if y > terrainY and y - terrainY <= drop then return terrainY, 0, 1, 0, g_terrainNode end
end

--- Where the stain of fluid falling from x, y, z lies: the floor below, or,
--- when a drain cart caught the stream (cartDrop > 0) and overflowed, the floor
--- below the cart's lip. Returns x, floorY, z, nx, ny, nz, hit object.
function M.getStainPlacement(x, y, z, cartDrop)
    if x == nil then return nil end
    local floorY, nx, ny, nz, object = findFloor(x, y, z)
    local stainX, stainZ = x, z
    if (cartDrop or 0) > 0 and ADS_OilDrainCart ~= nil then
        local cart = ADS_OilDrainCart.findStreamReceiver(x, y, z, getConfig().MAX_DROP_METERS)
        if cart ~= nil then
            local lipX, lipY, lipZ = ADS_OilDrainCart.getStreamOverflowPosition(cart, x, y - cartDrop, z)
            local surfaceY, surfaceNX, surfaceNY, surfaceNZ, surfaceObject = findFloor(lipX, lipY, lipZ)
            if surfaceY ~= nil then
                stainX, stainZ, floorY, nx, ny, nz, object = lipX, lipZ, surfaceY, surfaceNX, surfaceNY, surfaceNZ, surfaceObject
            end
        end
    end
    if floorY == nil then return nil end
    return stainX, floorY, stainZ, nx, ny, nz, object
end

local function isPlugPending(vehicle, key, exceptPlayer)
    for other, work in pairs(pendingPlugs) do
        if other ~= exceptPlayer and work.vehicle == vehicle and work.key == key
            and g_time < work.expiresAt then return true end
    end
    return false
end

function M.isActive(vehicle, key, includePending)
    local flows, visuals = serverFlows[vehicle], clientFlows[vehicle]
    if key ~= nil then
        if includePending and isPlugPending(vehicle, key) then return true end
        local visual = visuals ~= nil and visuals[key] or nil
        return (flows ~= nil and flows[key] ~= nil) or (visual ~= nil and visual.active) or false
    end
    if flows ~= nil then return true end
    if visuals ~= nil then
        for _, flow in pairs(visuals) do
            if flow.active and not flow.spill then return true end
        end
    end
    return false
end

local function updateOutlet(vehicle, flow)
    local x, y, z, dx, dy, dz
    if ADS_DrainHose ~= nil then x, y, z, dx, dy, dz = ADS_DrainHose.getOutletPosition(vehicle, flow.key) end
    if x == nil then x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, flow.outlet) end
    flow.x, flow.y, flow.z = x, y, z
    if flow.hose and dx ~= nil then
        local pose = ADS_Config.SERVICE_POINTS.DRAIN_HOSE
        local travel = pose.EXIT_SPEED * pose.ARC_TIME
        flow.x, flow.y, flow.z = x + dx * travel,
            y + dy * travel - 0.5 * ADS_Config.HAND_TOOLS.POUR_STREAM.GRAVITY * pose.ARC_TIME^2, z + dz * travel
    end
    if flow.spout ~= nil then
        setTranslation(flow.spout, x, y, z)
        if flow.hose and dx ~= nil then
            local ux, uy, uz = 0, 1, 0
            if math.abs(dy) > 0.99 then ux, uy = 1, 0 end
            setDirection(flow.spout, dx, dy, dz, ux, uy, uz)
        end
    end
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
    if flow.hose or flow.floorY == nil then flow.floorY = findFloor(flow.x, flow.y, flow.z) or -math.huge end
    if cart ~= nil and flow.y - drop <= flow.floorY then cart, drop = nil, 0 end
    flow.receiverIndex = nil
    if flow.hose and ADS_OilDrainCart.findWasteStreamReceiver ~= nil then
        local drum, drumDrop, index = ADS_OilDrainCart.findWasteStreamReceiver(flow.x, flow.y, flow.z,
            getConfig().MAX_DROP_METERS, flow.player)
        if drum ~= nil and (cart == nil or drumDrop < drop) then
            flow.cartDrop, flow.receiverIndex = drumDrop, index
            return drum
        end
    end
    flow.cartDrop = cart ~= nil and drop or 0
    return cart
end

local function startFlow(vehicle, key, player, hose)
    if vehicle == nil or not vehicle.isServer
        or (hose == nil and ADS_ServicePoints.getDrainBlockKey(vehicle, player, key) ~= nil) then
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
    local flow = {key = key, serial = serial, outlet = outlet, hose = hose, player = player, startX = x, startY = y, startZ = z,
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

function M.startHoseServer(vehicle, key, player)
    local tool = ADS_DrainHose.getTool(vehicle, key)
    if tool == nil or tool:getCarryingPlayer() ~= player or not ADS_DrainHose.isUsable(tool)
        or M.isActive(vehicle, key) then return false end
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, key)
    if (capacity or 0) * (level or 0) < 0.05 then return false end
    return startFlow(vehicle, key, player, tool)
end

function M.beginPlugServer(vehicle, key, player)
    if vehicle == nil or not vehicle.isServer or getConfig().LITERS_PER_SECOND[key] == nil
        or ADS_ServicePoints.getDrainBlockKey(vehicle, player, key) ~= nil then return false end
    local mount = ADS_ServicePoints.getWorkingUnitServiceMount ~= nil and ADS_ServicePoints.getWorkingUnitServiceMount(vehicle) or nil
    if mount ~= nil and isPlugPending(vehicle, key, player) then return false end
    local config = ADS_Config.SERVICE_POINTS.RATCHET
    -- An open plug is screwed back in (a short turn) instead of opened.
    local flow = serverFlows[vehicle] and serverFlows[vehicle][key]
    local closing = flow ~= nil
    local readyAt = g_time + (closing and ADS_Config.getRatchetCloseDurationMs() or config.DURATION_MS)
    pendingPlugs[player] = {vehicle = vehicle, key = key, tool = player:getHeldHandTool(), closing = closing,
        serviceMount = mount, expectedFlow = mount ~= nil and flow or nil,
        readyAt = readyAt, expiresAt = readyAt + config.FINISH_GRACE_MS, nextCheck = g_time}
    return true
end

local function isPlugWorkValid(player, pending)
    if pending.serviceMount ~= nil then
        local flows = serverFlows[pending.vehicle]
        if not ADS_ServicePoints.isWorkingUnitServiceMountCurrent(pending.vehicle, pending.serviceMount)
            or (flows and flows[pending.key]) ~= pending.expectedFlow then return false end
    end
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
    if pending.closing then return M.closeFlowServer(vehicle, key) end
    return startFlow(vehicle, key, player)
end

local function captureStainPlacement(flow, x, y, z, cartDrop)
    flow.stainX, flow.stainY, flow.stainZ, flow.stainNX, flow.stainNY, flow.stainNZ, flow.stainObject =
        M.getStainPlacement(x, y, z, cartDrop)
end

local function leaveStainServer(flow, x, y, z, cartDrop)
    if ADS_Puddles == nil or flow.spilled < getConfig().PUDDLE_MIN_LITERS then return end
    -- Filler overflow and drains with no valid initial floor still resolve at closure.
    if flow.stainX == nil then captureStainPlacement(flow, x, y, z, cartDrop) end
    if flow.stainX ~= nil then
        ADS_Puddles.addServer(flow.key, flow.stainX, flow.stainY, flow.stainZ, flow.stainNX, flow.stainNY,
            flow.stainNZ, flow.stainObject, flow.spilled, flow.serial)
    end
end

local function finishFlow(vehicle, flow)
    local flows = serverFlows[vehicle]
    flows[flow.key] = nil
    if next(flows) == nil then serverFlows[vehicle] = nil end
    if not vehicle.isDeleted then
        syncFlow(vehicle, flow, false)
        ADS_ConsumableActionEvent.refreshDialogs(vehicle)
    end
    leaveStainServer(flow, flow.x, flow.y, flow.z, flow.cartDrop)
end

--- Server: the plug was screwed back in - the drain stops with what has run
--- out so far (its stain stays, the rest of the fluid stays in the machine).
function M.closeFlowServer(vehicle, key)
    local flows = serverFlows[vehicle]
    local flow = flows ~= nil and flows[key] or nil
    if flow == nil then return false end
    finishFlow(vehicle, flow)
    return true
end

local function stepFlow(vehicle, flow, config)
    if vehicle.isDeleted or ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, flow.key) ~= nil then return false end
    if flow.hose ~= nil and not ADS_DrainHose.isUsable(flow.hose) then return false end
    local x, y, z = ADS_ServicePoints.getDrainPosition(vehicle, flow.key)
    if x == nil or (x - flow.startX)^2 + (y - flow.startY)^2 + (z - flow.startZ)^2 > config.MAX_MOVEMENT_METERS^2 then
        return false
    end
    if flow.hose ~= nil and not ADS_DrainHose.isPourPoseReady(vehicle, flow.key) then return true end
    local liters = math.min(flow.remaining, flow.rate * flow.elapsed)
    local _, capacity, level = ADS_Consumables.getFluidRoomLiters(vehicle, flow.key)
    local emptying = capacity * level <= liters + 0.000001
    local amount = liters
    if emptying then amount = nil end
    local changed, drained = ADS_Consumables.drainFluid(vehicle, flow.key, amount, false)
    if not changed or drained <= 0 then return false end
    updateOutlet(vehicle, flow)
    local cart = updateReceiver(flow)
    local captured = cart ~= nil and ADS_OilDrainCart.collectStreamServer(cart, flow.key, drained, flow.receiverIndex) or 0
    local previousSpill = flow.spilled
    flow.spilled = previousSpill + math.max(drained - captured, 0)
    if previousSpill <= SPILL_EPSILON and flow.spilled > SPILL_EPSILON and ADS_Puddles ~= nil then
        -- Ignore fill-unit rounding and resolve any overflowing lip before it moves.
        captureStainPlacement(flow, flow.x, flow.y, flow.z, flow.cartDrop)
    end
    flow.remaining = flow.remaining - drained
    return not emptying and flow.remaining > 0.000001
end

-- ==========================================================
--                   SERVER OVERFILL SPILL
-- ==========================================================

local function syncSpill(vehicle, spill, active)
    local token = active and spill.serial or -spill.serial
    if g_client ~= nil then M.receiveSpill(vehicle, spill.key, spill.spilled, token) end
    ADS_EffectSyncEvent.send(vehicle, SPILL_EFFECT_ID, spill.key, spill.spilled, token, 0)
end

--- Server: fluid ran over the filler neck of a vehicle (see
--- ADS_Canisters.pourIntoVehicle). One spill lasts while fluid keeps running
--- over; a pause longer than SPILL_IDLE_MS starts a new stain next time.
function M.addOverflowSpillServer(vehicle, key, liters)
    liters = tonumber(liters) or 0
    if vehicle == nil or vehicle.isDeleted or not vehicle.isServer or liters <= 0 then return end
    local spills = serverSpills[vehicle]
    if spills == nil then
        spills = {}
        serverSpills[vehicle] = spills
    end
    local spill = spills[key]
    local isNew = spill == nil
    if isNew then
        serial = serial + 1
        spill = {key = key, serial = serial, spilled = 0, idle = 0, syncElapsed = 0}
        spills[key] = spill
    end
    spill.spilled = spill.spilled + liters
    spill.idle = 0
    if isNew then syncSpill(vehicle, spill, true) end
end

local function updateServerSpills(dt, config)
    for vehicle, spills in pairs(serverSpills) do
        for key, spill in pairs(spills) do
            spill.idle = spill.idle + dt
            spill.syncElapsed = spill.syncElapsed + dt
            if vehicle.isDeleted or spill.idle >= config.SPILL_IDLE_MS then
                spills[key] = nil
                if not vehicle.isDeleted then
                    syncSpill(vehicle, spill, false)
                    local filler = ADS_ServicePoints.getFluidAccessOffset(vehicle, key)
                    if filler ~= nil then
                        local x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, filler)
                        leaveStainServer(spill, x, y, z, 0)
                    end
                end
            elseif spill.syncElapsed >= config.SYNC_MS then
                spill.syncElapsed = spill.syncElapsed % config.SYNC_MS
                syncSpill(vehicle, spill, true)
            end
        end
        if next(spills) == nil then serverSpills[vehicle] = nil end
    end
end

function M.updateServer(dt)
    if ADS_Puddles ~= nil then ADS_Puddles.updateServer(dt) end
    if next(serverSpills) ~= nil then updateServerSpills(dt, getConfig()) end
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

local function setPuddleAlpha(node, alpha)
    -- fadeAlpha is a per-instance parameter of effects/fieldDrain/adsPuddleShader.xml.
    if getHasShaderParameter == nil or getHasShaderParameter(node, "fadeAlpha") then
        setShaderParameter(node, "fadeAlpha", alpha, 0, 0, 0, false)
    end
end

--- Stain radius in meters for a volume of fluid.
function M.getStainRadius(liters)
    local config = getConfig()
    return math.min(config.PUDDLE_MAX_RADIUS,
        config.PUDDLE_MIN_RADIUS + math.sqrt(math.max(tonumber(liters) or 0, 0)) * config.PUDDLE_RADIUS_PER_ROOT_LITER)
end

--- Client: use the same surface offset and orientation for new and adopted stains.
function M.setStainPlacement(node, x, floorY, z, nx, ny, nz)
    local offset = getConfig().PUDDLE_SURFACE_OFFSET
    setTranslation(node, x + nx * offset, floorY + ny * offset, z + nz * offset)
    -- Local Y follows the surface normal; local Z lies along the surface.
    setDirection(node, -nx * nz, -ny * nz, 1 - nz * nz, nx, ny, nz)
end

--- Client: a stain node lying on the floor at x, floorY, z (surface normal nx, ny, nz).
function M.createStainNode(key, x, floorY, z, nx, ny, nz)
    local template = getPuddleTemplate(key)
    if template == nil or template == 0 then return nil end
    local node = clone(template, false, false, false)
    if node == nil or node == 0 then return nil end
    link(getRootNode(), node)
    M.setStainPlacement(node, x, floorY, z, nx, ny, nz)
    setVisibility(node, true)
    setPuddleAlpha(node, 1)
    return node
end

function M.setStainSize(node, liters, radius)
    if node == nil then return end
    radius = math.max(radius or M.getStainRadius(liters), 0.001)
    setScale(node, radius, 1, radius * 0.82)
end

function M.setStainAlpha(node, alpha)
    if node ~= nil then setPuddleAlpha(node, alpha) end
end

--- Client: whether a live stream or overflow of this serial still shows.
function M.hasClientFlow(flowSerial)
    for _, flows in pairs(clientFlows) do
        for _, flow in pairs(flows) do
            if flow.serial == flowSerial then return true end
        end
    end
    return false
end

local function addPuddle(flow)
    flow.puddleTried = true
    local x, floorY, z, nx, ny, nz = M.getStainPlacement(flow.x, flow.y, flow.z, flow.cartDrop)
    if x == nil then return end
    flow.puddle = M.createStainNode(flow.key, x, floorY, z, nx, ny, nz)
end

local function sizePuddle(flow, config)
    M.setStainSize(flow.puddle, flow.visibleLiters)
end

--- Client: loop of the running stream at the outlet. A held drain hose plays its own.
local function updateStreamSound(flow, isFlowing)
    if ADS_Audio == nil or (flow.sound == nil and not isFlowing) then return end
    if flow.sound == nil then
        flow.sound = {rootNode = flow.spout, isClient = true, toolKind = "canister"}
        ADS_Audio.loadToolSamples(flow.sound)
    end
    ADS_Audio.updateLoop(flow.sound, flow.key == "coolant" and "tool.canister.pourCoolant" or "tool.canister.pourOil",
        isFlowing and STREAM_LOOP_ACTIVE or STREAM_LOOP_STOP)
end

local function finishVisual(vehicle, flow)
    if flow.sound ~= nil then
        updateStreamSound(flow, false)
        ADS_Audio.releaseToolSamples(flow.sound)
        flow.sound = nil
    end
    if flow.stream ~= nil then adsCanisterHandTool.deletePourStream(flow.stream) end
    if flow.spout ~= nil then delete(flow.spout) end
    if flow.puddle ~= nil then
        flow.visibleLiters = flow.liters
        sizePuddle(flow, getConfig())
    end
    -- The persistent stain of this flow takes the node over (or it goes away).
    if ADS_Puddles ~= nil then
        ADS_Puddles.onFlowFinished(flow.serial, flow.puddle)
    elseif flow.puddle ~= nil then
        delete(flow.puddle)
    end
    flow.puddle = nil
    local flows = clientFlows[vehicle]
    flows[flow.slot or flow.key] = nil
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
    flow.hose = ADS_DrainHose ~= nil and ADS_DrainHose.hasHose(vehicle, key) or false
    flow.active, flow.liters, flow.lastSync, flow.cartDrop = active, liters, g_time, cartDrop or 0
    if flow.outlet == nil then
        flow.outlet = ADS_ServicePoints.getDrainOutletOffset(vehicle, key)
        if flow.outlet == nil then return end
        updateOutlet(vehicle, flow)
        flow.floorY, flow.nx, flow.ny, flow.nz = findFloor(flow.x, flow.y, flow.z)
    elseif active then
        updateOutlet(vehicle, flow)
        if flow.hose then
            flow.floorY, flow.nx, flow.ny, flow.nz = findFloor(flow.x, flow.y, flow.z)
        end
    end
    flow.impactY = flow.cartDrop > 0 and flow.y - flow.cartDrop or flow.floorY
    flow.receiver, flow.intoDepth = nil, 0
    if flow.cartDrop > 0 and ADS_OilDrainCart ~= nil then
        flow.receiver = ADS_OilDrainCart.findStreamReceiver(flow.x, flow.y, flow.z, getConfig().MAX_DROP_METERS)
    end
    if flow.hose and flow.cartDrop > 0 and flow.receiver == nil then
        local drum, drop = ADS_OilDrainCart.findWasteStreamReceiver(flow.x, flow.y, flow.z, getConfig().MAX_DROP_METERS)
        if drum ~= nil then
            flow.impactY = flow.y - drop
            -- The drawn stream runs on through the bung.
            flow.intoDepth = ADS_Config.HAND_TOOLS.DRUM_BUNG.STREAM_DEPTH
        end
    end
    if active and flow.impactY ~= nil and flow.spout == nil then
        flow.spout = createTransformGroup("adsFieldDrain")
        link(getRootNode(), flow.spout)
        -- The pour samples play at the first child of their owner's root.
        link(flow.spout, createTransformGroup("sound"))
        updateOutlet(vehicle, flow)
        flow.stream = adsCanisterHandTool.createPourStream(flow.spout)
    elseif flow.impactY == nil and flow.stream ~= nil then
        adsCanisterHandTool.resetPourStream(flow.stream)
    end
end

--- Client: snapshot of an overfill spill. The stain grows on the floor below
--- the filler; there is no visible stream, the fluid runs down the machine.
function M.receiveSpill(vehicle, key, liters, token)
    if vehicle == nil or vehicle.isDeleted then return end
    local active, sequence = token > 0, math.abs(token)
    local slot = SPILL_SLOT_PREFIX .. tostring(key)
    local flows = clientFlows[vehicle]
    local flow = flows ~= nil and flows[slot] or nil
    if flow ~= nil and flow.serial ~= sequence then
        finishVisual(vehicle, flow)
        flows, flow = clientFlows[vehicle], nil
    end
    if flow == nil then
        if not active and liters <= 0 then return end
        local filler = ADS_ServicePoints.getFluidAccessOffset(vehicle, key)
        if filler == nil then return end
        flow = {key = key, slot = slot, spill = true, serial = sequence, visibleLiters = 0, cartDrop = 0,
            outlet = filler}
        updateOutlet(vehicle, flow)
        flow.floorY, flow.nx, flow.ny, flow.nz = findFloor(flow.x, flow.y, flow.z)
        flow.impactY = flow.floorY
        if flows == nil then flows = {} end
        flows[slot] = flow
        clientFlows[vehicle] = flows
    end
    flow.active, flow.liters, flow.lastSync = active, liters, g_time
end

function M.updateClient(dt)
    if ADS_Puddles ~= nil then ADS_Puddles.updateClient(dt) end
    if next(clientFlows) == nil then return end
    local config = getConfig()
    for vehicle, flows in pairs(clientFlows) do
        for _, flow in pairs(flows) do
            if vehicle.isDeleted or g_time - flow.lastSync > config.SYNC_TIMEOUT_MS then
                flow.active = false
            end
            if flow.active and flow.spout ~= nil then updateOutlet(vehicle, flow) end
            local impactY = flow.impactY
            if flow.receiver ~= nil then
                -- The receiver is resolved on snapshots; its surface animates between them.
                impactY = ADS_OilDrainCart.getStreamSurfaceY(flow.receiver, flow.x, flow.y, flow.z) or impactY
            end
            local drop = impactY ~= nil and math.max(flow.y - impactY, 0) or nil
            local flowing = drop ~= nil and flow.stream ~= nil and adsCanisterHandTool.updatePourStream(
                flow.stream, flow.active and (not flow.hose or ADS_DrainHose.isPourPoseReady(vehicle, flow.key)),
                flow.key, config.STREAM_RADIUS,
                flow.hose and ADS_Config.SERVICE_POINTS.DRAIN_HOSE.EXIT_SPEED or 0, dt, false,
                drop ~= nil and drop + (flow.intoDepth or 0) or nil,
                flow.hose and ADS_Config.SERVICE_POINTS.DRAIN_HOSE.ARC_TIME or nil)
            if flow.spout ~= nil and not flow.hose then updateStreamSound(flow, flow.active and flowing) end
            if flow.x ~= nil and flow.liters > SPILL_EPSILON and (not flowing or flow.stream.head >= drop) then
                if flow.puddle == nil and not flow.puddleTried then addPuddle(flow) end
                flow.visibleLiters = flow.visibleLiters + (flow.liters - flow.visibleLiters) * math.min(dt / config.SYNC_MS, 1)
                sizePuddle(flow, config)
            end
            if not flow.active and not flowing then finishVisual(vehicle, flow) end
        end
    end
end

function M.reset()
    for vehicle, flows in pairs(clientFlows) do
        for _, flow in pairs(flows) do finishVisual(vehicle, flow) end
    end
    if ADS_Puddles ~= nil then ADS_Puddles.reset() end
    if puddleAsset ~= nil and puddleAsset ~= 0 then delete(puddleAsset) end
    if puddleRequest ~= nil then g_i3DManager:releaseSharedI3DFile(puddleRequest) end
    serverFlows, pendingPlugs, clientFlows = {}, {}, {}
    serverSpills = {}
    puddleAsset, puddleRequest, serial = nil, nil, 0
end

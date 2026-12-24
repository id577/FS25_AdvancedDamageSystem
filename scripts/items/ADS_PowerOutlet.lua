-- ==========================================================
--                       POWER OUTLET
-- A placed or truck-mounted outlet can hold one lead. The server validates
-- player requests and releases the lead when either end is
-- invalid. Only occupied outlets need periodic checks.
-- A connected outlet saves the vehicle's persistent ID. At mission
-- start the server restores power and synchronizes the new endpoints.
-- A lead still in the player's hand only lives in the current session.
-- Taking the plug plays the local tool pickup. The connection click
-- follows the free plug in 3D. Initial synchronization and reload are silent.
-- Both models use placeable.powerOutlet#plugMount for the interaction.
-- The vehicle end is selected by aiming at the body. Player reach uses
-- the vehicle bounds. Cable length uses the edited heater socket or
-- the nominal underbody center on vehicles without a custom position.
-- The wall version follows a vertical face under the cursor. In an overhead
-- view the player can also aim at the floor immediately beside the wall.
-- The post ignores the construction footprint and building shapes during
-- placement. Its physical collider remains active after purchase.
-- Optional visual nodes are mapped by NODE_PATHS below.
-- ==========================================================

ADS_PowerOutlet = ADS_PowerOutlet or {}
local M = ADS_PowerOutlet

local NODE_PATHS = {
    node = "plugMount",
    lid = "lid",
    plug = "plug",
    cableAttach = "cableAttach",
    endPlug = "endPlug",
    endCableAttach = "endCableAttach"
}

M.outlets = {}
M.activeOutlets = {}
local heldOutlets = {}
local connectedOutlets = {}
local elapsed = 0

local function isUsable(object)
    return object ~= nil and not object.isDeleted and not object.isDeleting
        and not object.markedForDeletion and object.rootNode ~= nil and object.rootNode ~= 0
end

local function isOnFoot(player)
    return isUsable(player) and not player:getIsInVehicle()
end

local function hasFreeHands(player)
    return player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
end

local function canAccess(object, player)
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return access ~= nil and access:canPlayerAccess(object, player)
end

local function inRange(node, limit, x, y, z)
    if node == nil or node == 0 or x == nil then return false end
    local nx, ny, nz = getWorldTranslation(node)
    local dx, dy, dz = x - nx, y - ny, z - nz
    return dx * dx + dy * dy + dz * dz <= limit * limit
end

local function isParked(vehicle)
    return not vehicle:getIsMotorStarted()
        and math.abs(vehicle:getLastSpeed()) <= ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
end

local function isSupported(vehicle)
    return isUsable(vehicle) and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded()
end

local function canReachVehicle(player, vehicle, reach)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, getWorldTranslation(player.rootNode))
    return distance ~= nil and distance <= reach
end

function M.getVehiclePosition(vehicle)
    if not isUsable(vehicle) then return end
    return ADS_ServicePoints.getOffsetPosition(vehicle, ADS_ServicePoints.getHeaterSocketOffset(vehicle))
end

function M.getHeldOutlet(player)
    return heldOutlets[player]
end

function M.getConnectedOutlet(vehicle)
    return connectedOutlets[vehicle]
end

local function refreshView(placeable)
    if placeable.isClient and not ADS_Utils.isHeadlessServer() and ADS_PowerOutletView ~= nil then
        ADS_PowerOutletView.refresh(placeable)
    end
end

local function setEnds(placeable, holder, vehicle, pendingId, pendingIsVehicle)
    local state = placeable.adsPowerOutlet
    if state.holder ~= nil and heldOutlets[state.holder] == placeable then heldOutlets[state.holder] = nil end
    if state.vehicle ~= nil and connectedOutlets[state.vehicle] == placeable then connectedOutlets[state.vehicle] = nil end
    state.holder, state.vehicle = holder, vehicle
    state.pendingObjectId, state.pendingIsVehicle = pendingId, pendingIsVehicle
    if holder ~= nil then heldOutlets[holder] = placeable end
    if vehicle ~= nil then connectedOutlets[vehicle] = placeable end
    if holder ~= nil or vehicle ~= nil or pendingId ~= nil then
        M.activeOutlets[placeable] = true
    else
        M.activeOutlets[placeable] = nil
    end
    if M.outlets[placeable] then refreshView(placeable) end
end

-- The truck carries its own service supply. Only the receiving engine must be off.
local function sourceReady(state)
    local truck = state.mobile
    return truck == nil or (truck:adsGetIsDailyServiceBayOpen(2)
        and math.abs(truck:getLastSpeed()) <= ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD)
end

local function canSupply(state, vehicle)
    if state.mobile == vehicle or not sourceReady(state) then return false end
    if not ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then return false, "ads_outlet_no_heater" end
    return isParked(vehicle)
        and inRange(state.node, ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M, M.getVehiclePosition(vehicle))
end

local function hasLiveConnection(placeable, vehicle)
    return isSupported(vehicle) and ADS_Thermal.getEngineBlockHeaterSource(vehicle) == placeable
        and canSupply(placeable.adsPowerOutlet, vehicle)
end

function M.canRequest(placeable, player, action, vehicle)
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    if not config.ENABLED or not M.outlets[placeable] or not isUsable(placeable)
        or not placeable:getIsSynchronized() or not isOnFoot(player) then return false end

    local state = placeable.adsPowerOutlet
    if state.pendingObjectId ~= nil or not sourceReady(state) or placeable == vehicle then return false end
    local reach = config.REACH_M
    if action == "connect" then
        if state.holder ~= player or not hasFreeHands(player) or not canAccess(placeable, player)
            or not isSupported(vehicle) or connectedOutlets[vehicle] ~= nil
            or not vehicle:getIsSynchronized() or not canAccess(vehicle, player)
            or not canReachVehicle(player, vehicle, reach)
            or not inRange(state.node, config.CABLE_LENGTH_M, getWorldTranslation(player.rootNode)) then return false end
        local allowed, warning = canSupply(state, vehicle)
        return allowed and not vehicle.spec_AdvancedDamageSystem.isCranking, warning
    end

    if action == "disconnect" and vehicle ~= nil then
        return state.vehicle == vehicle and isUsable(vehicle) and canAccess(vehicle, player)
            and canReachVehicle(player, vehicle, reach)
    end
    if not canAccess(placeable, player)
        or not inRange(state.node, reach, getWorldTranslation(player.rootNode)) then return false end
    -- The reach sphere extends through the body to the opposite shutter.
    if state.mobile ~= nil then
        local x = worldToLocal(state.mobile.rootNode, getWorldTranslation(player.rootNode))
        if x >= 0 then return false end
    end
    if action == "take" then
        return state.holder == nil and state.vehicle == nil and heldOutlets[player] == nil and hasFreeHands(player)
    elseif action == "return" then
        return state.holder == player
    end
    return action == "disconnect" and state.vehicle ~= nil
end

local function markChanged(placeable)
    if placeable.adsPowerOutlet.mobile ~= nil then placeable:raiseActive() end
    placeable:raiseDirtyFlags(placeable.adsPowerOutlet.dirtyFlag)
end

local function retract(placeable)
    local state = placeable.adsPowerOutlet
    if state.vehicle ~= nil then ADS_Thermal.disconnectEngineBlockHeater(state.vehicle, placeable) end
    setEnds(placeable, nil, nil)
    markChanged(placeable)
end

local function connectVehicle(placeable, vehicle)
    if not ADS_Thermal.connectEngineBlockHeater(vehicle, placeable) then return false end
    setEnds(placeable, nil, vehicle)
    markChanged(placeable)
    return true
end

-- Only confirmed actions on the host and live endpoint changes on clients
-- produce audio. A saved connection never passes through a player's hands.
local function playInteraction(placeable, previousHolder)
    if not placeable.isClient or ADS_Utils.isHeadlessServer() or ADS_Audio == nil then return end
    local state = placeable.adsPowerOutlet
    if state.holder ~= nil and state.holder == g_localPlayer and previousHolder ~= state.holder then
        ADS_Audio.play2D("ui.toolCase.take")
    elseif previousHolder ~= nil and state.vehicle ~= nil and state.endPlug ~= nil and state.endPlug ~= 0 then
        local owner = state.audioOwner or placeable
        if owner.adsAudio == nil then
            owner.adsAudioToolKind = "powerOutlet"
            ADS_Audio.loadToolSamples(owner)
        end
        ADS_Audio.play(owner, "tool.powerOutlet.connect")
    end
end

function M.requestServer(placeable, player, action, vehicle)
    if placeable == nil or not placeable.isServer or not M.canRequest(placeable, player, action, vehicle) then return false end
    local previousHolder = placeable.adsPowerOutlet.holder
    if action == "take" then
        setEnds(placeable, player, nil)
        markChanged(placeable)
    elseif action == "connect" then
        if not connectVehicle(placeable, vehicle) then return false end
    else
        retract(placeable)
        return true
    end
    playInteraction(placeable, previousHolder)
    return true
end

function M.request(placeable, action, vehicle)
    local allowed, warning = M.canRequest(placeable, g_localPlayer, action, vehicle)
    if not allowed then
        if warning ~= nil and not ADS_Utils.isHeadlessServer() then
            g_currentMission:showBlinkingWarning(g_i18n:getText(warning), 2000)
        end
        return false
    end
    if placeable.isServer then
        if not M.requestServer(placeable, g_localPlayer, action, vehicle) then return false end
    else
        ADS_PowerOutletEvent.sendRequest(placeable, action, vehicle)
    end
    -- The cable goes back to the outlet; taking and connecting sound on confirmation.
    if (action == "return" or action == "disconnect") and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.toolCase.return")
    end
    return true
end

local function canKeepHolding(placeable, state, config)
    local player = state.holder
    local players = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    return isOnFoot(player) and players ~= nil and players:getPlayerByRootNode(player.rootNode) == player
        and hasFreeHands(player) and canAccess(placeable, player)
        and inRange(state.node, config.CABLE_LENGTH_M, getWorldTranslation(player.rootNode))
end

local function resolveEndpoint(placeable, id, isVehicle)
    local object = NetworkUtil.getObject(id)
    if not isUsable(object) then return false end
    if isVehicle then setEnds(placeable, nil, object) else setEnds(placeable, object, nil) end
    return true
end

function M.update(dt)
    if next(M.activeOutlets) == nil then
        elapsed = 0
        return
    end
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    elapsed = elapsed + dt
    if elapsed < config.CHECK_INTERVAL_MS then return end
    elapsed = elapsed % config.CHECK_INTERVAL_MS

    for placeable in pairs(M.activeOutlets) do
        local state = placeable.adsPowerOutlet
        if placeable.isServer then
            local vehicle = state.vehicle
            if not config.ENABLED or not isUsable(placeable) or not sourceReady(state)
                or (state.holder ~= nil and not canKeepHolding(placeable, state, config))
                or (vehicle ~= nil and not hasLiveConnection(placeable, vehicle)) then
                retract(placeable)
            end
        elseif state.pendingObjectId ~= nil then
            resolveEndpoint(placeable, state.pendingObjectId, state.pendingIsVehicle)
        end
    end
end

-- ==========================================================
--                       POST PLACEMENT
-- ==========================================================

-- FS25 rejects blocked ground before querying any shapes. This includes
-- garage floors and the strip outside the walls, even where nothing is solid.
function M:getIsAreaBlocked(superFunc, ...)
    if self.adsPowerOutlet.wallHit == nil then return false end
    return superFunc(self, ...)
end

-- Keep the native box test for vehicles and other obstacles, as well as
-- the separate farmland, restricted zone and spawn area checks.
function M:getHasOverlap(superFunc, x, y, z, rotY, checkFunc)
    if self.adsPowerOutlet.wallHit ~= nil then
        return superFunc(self, x, y, z, rotY, checkFunc)
    end
    local function blocksPost(node)
        local object = g_currentMission:getNodeObject(node)
        if object == nil or object.adsPowerOutlet == nil then
            if (object ~= nil and object.spec_placement ~= nil)
                or bit32.btest(getCollisionFilterGroup(node), CollisionFlag.BUILDING) then
                return false
            end
        end
        if checkFunc ~= nil then return checkFunc(node) end
        return self:isValidOverlapNode(node)
    end
    return superFunc(self, x, y, z, rotY, blocksPost)
end

-- ==========================================================
--                       WALL PLACEMENT
-- ==========================================================

local WALL_CLEARANCE_M = 0.008
local WALL_PROBE_M = 0.04
local WALL_SNAP_M = 0.65
local WALL_HEIGHT_M = 1.15
local WALL_DIRECTIONS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local function onWallRayHit(hit, node, x, y, z, distance, nx, ny, nz)
    if node == 0 or distance >= hit.distance then return true end
    local ancestor = node
    while ancestor ~= nil and ancestor ~= 0 do
        if ancestor == hit.root then return true end
        ancestor = getParent(ancestor)
    end
    -- The closest surface blocks the ray even when it cannot hold an outlet.
    hit.distance, hit.node = distance, nil
    if node == g_terrainNode or ny == nil or math.abs(ny) > 0.12
        or getRigidBodyType(node) ~= RigidBodyType.STATIC then return true end
    local target = g_currentMission:getNodeObject(node)
    if target ~= nil and target.adsPowerOutlet ~= nil then return true end
    local horizontalLength = math.sqrt(nx * nx + nz * nz)
    if horizontalLength > 0 then
        hit.node, hit.x, hit.y, hit.z = node, x, y, z
        hit.nx, hit.nz = nx / horizontalLength, nz / horizontalLength
    end
    return true
end

local function castForWall(hit, x, y, z, dx, dy, dz, distance)
    hit.distance, hit.node = math.huge, nil
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
    raycastAll(x, y, z, dx, dy, dz, distance, "callback", hit, mask)
    return hit.node ~= nil
end

local function getWallPosition(hit)
    return hit.x + hit.nx * WALL_CLEARANCE_M, hit.y, hit.z + hit.nz * WALL_CLEARANCE_M
end

local function canMountToWall(hit, farmId)
    local mission = g_currentMission
    local target = mission:getNodeObject(hit.node)
    return target == nil or target.getOwnerFarmId == nil or mission.accessHandler:canFarmAccess(farmId, target)
end

-- A roof can obstruct the overhead camera even when the construction cursor
-- is inside the garage. Search only next to the cursor, on its side of the
-- nearest wall. No additional queries run outside this construction brush.
local function snapNearFloor(hit, x, y, z)
    local best = WALL_SNAP_M
    local node, px, pz, nx, nz
    for _, direction in ipairs(WALL_DIRECTIONS) do
        if castForWall(hit, x, y, z, direction[1], 0, direction[2], best)
            and hit.nx * direction[1] + hit.nz * direction[2] < -0.01 then
            best, node, px, pz, nx, nz = hit.distance, hit.node, hit.x, hit.z, hit.nx, hit.nz
        end
    end
    hit.node, hit.x, hit.y, hit.z, hit.nx, hit.nz = node, px, y, pz, nx, nz
end

function M:startPlacementCheck(superFunc, x, y, z, rotY)
    local hit = self.adsPowerOutlet.wallHit
    if hit == nil then return superFunc(self, x, y, z, rotY) end
    superFunc(self, x, y, z, rotY)
    hit.node = nil
    if x == nil then return end
    local camera = getCamera()
    if camera == nil or camera == 0 then return end
    local cx, cy, cz = getWorldTranslation(camera)
    local dx, dy, dz = x - cx, y - cy, z - cz
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    if distance > WALL_PROBE_M then
        -- Reuse the construction cursor's view ray, including gamepad aiming.
        if castForWall(hit, cx, cy, cz, dx / distance, dy / distance, dz / distance, distance + 1) then
            local ground = getTerrainHeightAtWorldPos(g_terrainNode, hit.x, hit.y, hit.z)
            local height = hit.y - ground
            -- Aiming at the eaves must not leave the plug out of reach.
            if height < 0.2 or height > ADS_Config.ENGINE_BLOCK_HEATER.REACH_M - 0.4 then
                castForWall(hit, hit.x + hit.nx * WALL_PROBE_M, ground + WALL_HEIGHT_M,
                    hit.z + hit.nz * WALL_PROBE_M, -hit.nx, 0, -hit.nz, 2 * WALL_PROBE_M)
            end
        else
            local ground = getTerrainHeightAtWorldPos(g_terrainNode, x, y, z)
            snapNearFloor(hit, x, ground + WALL_HEIGHT_M, z)
        end
    end
end

function M:getPlacementPosition(superFunc, x, y, z)
    local hit = self.adsPowerOutlet.wallHit
    if hit ~= nil and hit.node ~= nil then
        return getWallPosition(hit)
    end
    return superFunc(self, x, y, z)
end

function M:getPlacementRotation(superFunc, x, y, z)
    local hit = self.adsPowerOutlet.wallHit
    if hit ~= nil and hit.node ~= nil then
        return 0, MathUtil.getYRotationFromDirection(hit.nx, hit.nz), 0
    end
    return superFunc(self, x, y, z)
end

function M:getCanBePlacedAt(superFunc, x, y, z, farmId)
    local allowed, message = superFunc(self, x, y, z, farmId)
    local hit = self.adsPowerOutlet.wallHit
    if allowed and hit ~= nil and self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW then
        if hit.node == nil or not canMountToWall(hit, farmId) then
            return false, g_i18n:getText("ads_powerOutlet_wallPlacementRequired", self.customEnvironment)
        end
        local wx, wy, wz = getWallPosition(hit)
        if math.abs(x - wx) > WALL_PROBE_M or math.abs(y - wy) > WALL_PROBE_M or math.abs(z - wz) > WALL_PROBE_M then
            return false, g_i18n:getText("ads_powerOutlet_wallPlacementRequired", self.customEnvironment)
        end
    end
    return allowed, message
end

function M:onLoadFinished()
    local hit = self.adsPowerOutlet.wallHit
    -- The native purchase loads the submitted pose before this event. Check
    -- it on the server before the buy callback registers and charges for it.
    if hit == nil or not self.isServer or self.placeableLoadingData == nil
        or BuyPlaceableData == nil or BuyPlaceableData.onLoaded == nil
        or self.placeableLoadingData.callback ~= BuyPlaceableData.onLoaded then return end
    local x, y, z = getWorldTranslation(self.rootNode)
    local _, upY = localDirectionToWorld(self.rootNode, 0, 1, 0)
    local dx, _, dz = localDirectionToWorld(self.rootNode, 0, 0, 1)
    local horizontalLength = math.sqrt(dx * dx + dz * dz)
    if not (upY >= 0.99995 and horizontalLength > 0) then
        self:setLoadingState(PlaceableLoadingState.ERROR)
        return
    end
    dx, dz = dx / horizontalLength, dz / horizontalLength
    local farmId = self:getOwnerFarmId()
    local access = g_currentMission.accessHandler
    if not access:canFarmAccessLand(farmId, x, z, true)
        or not castForWall(hit, x + dx * WALL_PROBE_M, y, z + dz * WALL_PROBE_M, -dx, 0, -dz, 2 * WALL_PROBE_M)
        or dx * hit.nx + dz * hit.nz < 0.98
        or not access:canFarmAccessLand(farmId, hit.x, hit.z, true)
        or not canMountToWall(hit, farmId) then
        self:setLoadingState(PlaceableLoadingState.ERROR)
        return
    end
    local wx, wy, wz = getWallPosition(hit)
    self:setPose(wx, wy, wz, 0, MathUtil.getYRotationFromDirection(hit.nx, hit.nz), 0)
end

-- ==========================================================
--                     PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent()
    return true
end

function M.registerXMLPaths(schema, basePath)
    schema:register(XMLValueType.BOOL, basePath .. ".powerOutlet#wallMounted", "Mount onto a vertical wall", false)
    for _, key in pairs(NODE_PATHS) do
        schema:register(XMLValueType.NODE_INDEX, basePath .. ".powerOutlet#" .. key, "Power outlet " .. key)
    end
end

function M.registerSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.STRING, basePath .. "#vehicleUniqueId", "Vehicle connected to the block heater outlet")
end

function M:saveToXMLFile(xmlFile, key)
    local vehicle = self.adsPowerOutlet.vehicle
    if self.isServer and ADS_Config.ENGINE_BLOCK_HEATER.ENABLED and hasLiveConnection(self, vehicle) then
        local id = vehicle:getUniqueId()
        if id ~= nil and id ~= "" then xmlFile:setValue(key .. "#vehicleUniqueId", id) end
    end
end

function M:loadFromXMLFile(xmlFile, key, reset)
    if not self.isServer or reset then return end
    local id = xmlFile:getValue(key .. "#vehicleUniqueId")
    if id ~= nil and id ~= "" then self.adsPowerOutlet.savedVehicleId = id end
end

-- Placeables can load before the vehicle and its workshop equipment.
-- Resolve once after loading, never by proximity or a previous network ID.
local function restoreConnection(placeable)
    local state = placeable.adsPowerOutlet
    local id = state.savedVehicleId
    state.savedVehicleId = nil
    if id == nil or not M.outlets[placeable] or not isUsable(placeable)
        or not ADS_Config.ENGINE_BLOCK_HEATER.ENABLED or state.vehicle ~= nil or state.holder ~= nil then return end
    local vehicle = g_currentMission.vehicleSystem:getVehicleByUniqueId(id)
    return isSupported(vehicle) and connectedOutlets[vehicle] == nil and canSupply(state, vehicle)
        and connectVehicle(placeable, vehicle)
end

function M.registerOverwrittenFunctions(placeableType)
    for _, name in ipairs({"startPlacementCheck", "getPlacementPosition", "getPlacementRotation", "getCanBePlacedAt",
            "getIsAreaBlocked", "getHasOverlap"}) do
        SpecializationUtil.registerOverwrittenFunction(placeableType, name, M[name])
    end
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onFinalizePlacement", "onDelete", "onWriteStream", "onReadStream",
            "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
end

function M:onLoad()
    local state = {dirtyFlag = self:getNextDirtyFlag()}
    if self.xmlFile:getValue("placeable.powerOutlet#wallMounted", false) then
        state.wallHit = {callback = onWallRayHit, root = self.rootNode}
    end
    for field, key in pairs(NODE_PATHS) do
        state[field] = self.xmlFile:getValue("placeable.powerOutlet#" .. key, nil, self.components, self.i3dMappings)
    end
    self.adsPowerOutlet = state
end

function M.mountOnDaily(truck, anchor, directory)
    local state = {mobile = truck, node = getChildAt(anchor, 0), dirtyFlag = truck:getNextDirtyFlag()}
    truck.adsPowerOutlet = state
    if truck.isClient and not ADS_Utils.isHeadlessServer() then
        -- Keep plug sounds independent of the vehicle's workshop samples.
        state.audioOwner = {isClient = true, components = truck.components, i3dMappings = truck.i3dMappings}
        ADS_PowerOutletView.mountOnDaily(state, anchor, directory)
    end
end

function M:onFinalizePlacement()
    if self.adsPowerOutlet.node == nil or self.adsPowerOutlet.node == 0 then return end
    M.outlets[self] = true
    if self.adsPowerOutlet.savedVehicleId ~= nil then
        if g_currentMission.isMissionStarted then
            if restoreConnection(self) then return end
        else
            g_messageCenter:subscribeOneshot(MessageType.CURRENT_MISSION_START, restoreConnection, self)
        end
    end
    refreshView(self)
end

function M:onDelete()
    M.outlets[self] = nil
    local state = self.adsPowerOutlet
    if state ~= nil then
        if state.savedVehicleId ~= nil then
            g_messageCenter:unsubscribe(MessageType.CURRENT_MISSION_START, self)
            state.savedVehicleId = nil
        end
        if self.isServer and state.vehicle ~= nil then ADS_Thermal.disconnectEngineBlockHeater(state.vehicle, self) end
        setEnds(self, nil, nil)
    end
    if self.isClient and not ADS_Utils.isHeadlessServer() then
        local owner = state and state.audioOwner or self
        if owner.adsAudio ~= nil and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(owner) end
        if state ~= nil and state.requestId ~= nil then g_i3DManager:releaseSharedI3DFile(state.requestId) end
        if ADS_PowerOutletView ~= nil then ADS_PowerOutletView.release(self) end
    end
end

function M:onWriteStream(streamId)
    local state = self.adsPowerOutlet
    local endpoint = state.vehicle or state.holder
    if streamWriteBool(streamId, endpoint ~= nil) then
        streamWriteBool(streamId, state.vehicle ~= nil)
        NetworkUtil.writeNodeObject(streamId, endpoint)
    end
end

function M:onReadStream(streamId)
    if streamReadBool(streamId) then
        local isVehicle = streamReadBool(streamId)
        local id = NetworkUtil.readNodeObjectId(streamId)
        -- An outlet can be synchronized before its referenced player or vehicle.
        if not resolveEndpoint(self, id, isVehicle) then setEnds(self, nil, nil, id, isVehicle) end
    else
        setEnds(self, nil, nil)
    end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    if streamWriteBool(streamId, bit32.btest(dirtyMask, self.adsPowerOutlet.dirtyFlag)) then
        M.onWriteStream(self, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        local previousHolder = self.adsPowerOutlet.holder
        M.onReadStream(self, streamId)
        playInteraction(self, previousHolder)
    end
end

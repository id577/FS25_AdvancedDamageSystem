-- ==========================================================
--                       WALL MOUNT
-- Construction and hand placement align local +Z with a vertical static surface.
-- Aiming at the ground or below the assembly's minimum height snaps to
-- the authored height so that low-hanging parts stay above terrain.
-- The server validates new purchases against the wall and farm access.
-- On-foot delivery also checks the installer's sight line to the package
-- and the free volume in front of the supporting surface.
-- Server-side controls can reuse the same sight check at their own node.
-- Installation and cabinet controls use the player's replicated crouch pose.
-- Saves and multiplayer replicas use the native placeable pose.
-- Packing and unpacking transfer the housing color by its native save ID.
-- Paid cartons and finalized installations have wrench points. The server
-- reserves each until its matching carton is ready and rechecks access,
-- socket connections and floor clearance before publishing the replacement.
-- If the nearest spots are blocked, search outward on the operator's side
-- of the wall, including when a reserved spot is occupied during the job.
-- The tutorial can discover the same accessible controls before equipping a tool.
-- One timed job per player and per carton or mount. The server owns elapsed time, the
-- operator animates the wrench and HUD locally until the result arrives.
-- ==========================================================

ADS_WallMount = ADS_WallMount or {}
local M = ADS_WallMount
M.instances = {}
M.packages = {}
local jobs = {}
local localWork

local DEFAULT_CLEARANCE_M = 0.001
local WALL_PROBE_M = 0.04
local WALL_SNAP_M = 0.65
local DEFAULT_SNAP_HEIGHT_M = 2.2
local MIN_AIM_HEIGHT_M = 0.2
local WALL_DIRECTIONS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}}

local function getSpaceMask()
    return CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        + CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TREE
end

local function hasAncestor(node, ancestor)
    while node ~= nil and node ~= 0 do
        if node == ancestor then return true end
        node = getParent(node)
    end
    return false
end

local function onSightHit(check, node)
    if node == nil or node == 0 or getHasTrigger(node) or hasAncestor(node, check.root) then return true end
    check.blocked = true
    return false
end

-- A ray to the carton or control may hit its own selection hull.
-- Only other solid bodies obstruct access. This query is synchronous.
local sight = {callback = onSightHit}
local function canSeePoint(root, player, eyeHeight, px, py, pz)
    local x, y, z = localToWorld(player.rootNode, 0, eyeHeight, 0)
    local dx, dy, dz = px - x, py - y, pz - z
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    if distance <= 0.08 then return true end
    sight.root, sight.blocked = root, false
    raycastAll(x, y, z, dx / distance, dy / distance, dz / distance, distance,
        "callback", sight, getSpaceMask())
    return not sight.blocked
end

function M.canSeePackage(package, player, eyeHeight)
    return canSeePoint(package.rootNode, player, eyeHeight, localToWorld(package.rootNode, 0, package.size.height * 0.5, 0))
end

function M.getInstallationEyeHeight(player)
    local height = ADS_Config.INSTALLATION_BOX.PLAYER_EYE_HEIGHT_M
    -- FS25 replicates the mover's crouch flag, including to a dedicated host.
    -- The camera's transition progress is only available to its owner.
    if player.mover and player.mover.isCrouching and PlayerStateCrouch and PlayerStateCrouch.CROUCHED_CAMERA_OFFSET then
        return height - math.abs(PlayerStateCrouch.CROUCHED_CAMERA_OFFSET)
    end
    return height
end

function M.canSeeControl(item, player, node)
    return M.canSeePosition(item, player, getWorldTranslation(node))
end

function M.canSeePosition(item, player, x, y, z)
    return canSeePoint(item.rootNode, player, M.getInstallationEyeHeight(player), x, y, z)
end

local function onWallRayHit(hit, node, x, y, z, distance, nx, ny, nz)
    if node == 0 or distance >= hit.distance then return true end
    if hit.obstacleMask ~= nil and getHasTrigger(node) then return true end
    if hit.root ~= nil and hasAncestor(node, hit.root) then return true end
    -- The closest surface blocks the ray even when it cannot support a mount.
    hit.distance, hit.node = distance, nil
    if node == g_terrainNode or ny == nil or math.abs(ny) > 0.12
        or getRigidBodyType(node) ~= RigidBodyType.STATIC then return true end
    if hit.obstacleMask ~= nil and not bit32.btest(getCollisionFilterGroup(node), CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING) then
        return true
    end
    local target = g_currentMission:getNodeObject(node)
    if target ~= nil and (target.adsWallMount ~= nil or target.adsPowerOutlet ~= nil) then return true end
    local horizontalLength = math.sqrt(nx * nx + nz * nz)
    if horizontalLength > 0 then
        hit.node, hit.x, hit.y, hit.z = node, x, y, z
        hit.nx, hit.nz = nx / horizontalLength, nz / horizontalLength
    end
    return true
end

local function castForWall(hit, x, y, z, dx, dy, dz, distance)
    hit.distance, hit.node = math.huge, nil
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + (hit.obstacleMask or 0)
    raycastAll(x, y, z, dx, dy, dz, distance, "callback", hit, mask)
    return hit.node ~= nil
end

local function getWallPosition(hit)
    return hit.x + hit.nx * hit.clearance, hit.y, hit.z + hit.nz * hit.clearance
end

local function canMountToWall(hit, farmId)
    local mission = g_currentMission
    local target = mission:getNodeObject(hit.node)
    return target == nil or target.getOwnerFarmId == nil or mission.accessHandler:canFarmAccess(farmId, target)
end

-- Hand placement has no construction cursor. Keep the centre under the
-- crosshair and require support behind each corner, including at doorways.
-- Reuse the two ray records for the entire preview.
function M.aimHandMount(hit, farmId, x, y, z, dx, dy, dz, reach, halfWidth, halfHeight, clearance)
    hit.obstacleMask = CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TREE
    if not M.probeWall(hit, x, y, z, dx, dy, dz, reach) then return false end
    local nx, nz = hit.nx, hit.nz
    hit.clearance = clearance or DEFAULT_CLEARANCE_M
    hit.px, hit.py, hit.pz, hit.yaw = M.getWallPose(hit)
    if nx * dx + nz * dz >= -0.01 or not M.canUseWallPose(hit, farmId, hit.px, hit.py, hit.pz)
        or hit.y - halfHeight < getTerrainHeightAtWorldPos(g_terrainNode, hit.x, hit.y, hit.z) then return false end
    hit.corner = hit.corner or {callback = onWallRayHit, obstacleMask = hit.obstacleMask}
    local corner = hit.corner
    for i = -1, 1, 2 do
        local cx = hit.x + nx * WALL_PROBE_M + nz * i * halfWidth
        local cz = hit.z + nz * WALL_PROBE_M - nx * i * halfWidth
        for j = -1, 1, 2 do
            if not castForWall(corner, cx, hit.y + j * halfHeight, cz, -nx, 0, -nz, 2 * WALL_PROBE_M)
                or math.abs(corner.distance - WALL_PROBE_M) > 0.006
                or corner.nx * nx + corner.nz * nz < 0.98
                or not canMountToWall(corner, farmId) then return false end
        end
    end
    return true
end

function M.readSettings(xmlFile)
    return {
        clearance = DEFAULT_CLEARANCE_M,
        snapHeight = xmlFile:getValue("placeable.wallMount#snapHeight", DEFAULT_SNAP_HEIGHT_M),
        minHeight = xmlFile:getValue("placeable.wallMount#minHeight"),
        warningKey = "ads_wallMount_wallPlacementRequired"
    }
end

function M.probeWall(hit, x, y, z, dx, dy, dz, distance)
    hit.callback = onWallRayHit
    return castForWall(hit, x, y, z, dx, dy, dz, distance)
end

function M.getWallPose(hit)
    local x, y, z = getWallPosition(hit)
    return x, y, z, MathUtil.getYRotationFromDirection(hit.nx, hit.nz)
end

function M.canUseWallPose(hit, farmId, x, y, z)
    local access = g_currentMission.accessHandler
    return access:canFarmAccessLand(farmId, x, z, true)
        and (hit.minHeight == nil or y - getTerrainHeightAtWorldPos(g_terrainNode, x, y, z) >= hit.minHeight - 0.01)
        and access:canFarmAccessLand(farmId, hit.x, hit.z, true)
        and canMountToWall(hit, farmId)
end

function M.validatePose(hit, farmId, x, y, z, dx, dz)
    hit.callback = onWallRayHit
    return castForWall(hit, x + dx * WALL_PROBE_M, y, z + dz * WALL_PROBE_M, -dx, 0, -dz, 2 * WALL_PROBE_M)
        and dx * hit.nx + dz * hit.nz >= 0.98
        and M.canUseWallPose(hit, farmId, x, y, z)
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
    local hit = self.adsWallMount
    if hit == nil then return superFunc(self, x, y, z, rotY) end
    superFunc(self, x, y, z, rotY)
    hit.node = nil
    if x == nil then return end
    local camera = getCamera()
    if camera == nil or camera == 0 then return end
    local cx, cy, cz = getWorldTranslation(camera)
    local dx, dy, dz = x - cx, y - cy, z - cz
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    if distance <= WALL_PROBE_M then return end

    -- Reuse the construction cursor's view ray, including gamepad aiming.
    if not castForWall(hit, cx, cy, cz, dx / distance, dy / distance, dz / distance, distance + 1) then
        local ground = getTerrainHeightAtWorldPos(g_terrainNode, x, y, z)
        snapNearFloor(hit, x, ground + hit.snapHeight, z)
        return
    end

    local ground = getTerrainHeightAtWorldPos(g_terrainNode, hit.x, hit.y, hit.z)
    local height = hit.y - ground
    if height < (hit.minHeight or MIN_AIM_HEIGHT_M) or (hit.maxAimHeight ~= nil and height > hit.maxAimHeight) then
        castForWall(hit, hit.x + hit.nx * WALL_PROBE_M, ground + hit.snapHeight,
            hit.z + hit.nz * WALL_PROBE_M, -hit.nx, 0, -hit.nz, 2 * WALL_PROBE_M)
    end
end

function M:getPlacementPosition(superFunc, x, y, z)
    local hit = self.adsWallMount
    if hit ~= nil and hit.node ~= nil then
        return getWallPosition(hit)
    end
    return superFunc(self, x, y, z)
end

function M:getPlacementRotation(superFunc, x, y, z)
    local hit = self.adsWallMount
    if hit ~= nil and hit.node ~= nil then
        return 0, MathUtil.getYRotationFromDirection(hit.nx, hit.nz), 0
    end
    return superFunc(self, x, y, z)
end

function M:getCanBePlacedAt(superFunc, x, y, z, farmId)
    local allowed, message = superFunc(self, x, y, z, farmId)
    local hit = self.adsWallMount
    if allowed and hit ~= nil and self.propertyState == PlaceablePropertyState.CONSTRUCTION_PREVIEW then
        if hit.node == nil or not canMountToWall(hit, farmId) then
            return false, g_i18n:getText(hit.warningKey, self.customEnvironment)
        end
        local wx, wy, wz = getWallPosition(hit)
        if math.abs(x - wx) > WALL_PROBE_M or math.abs(y - wy) > WALL_PROBE_M or math.abs(z - wz) > WALL_PROBE_M then
            return false, g_i18n:getText(hit.warningKey, self.customEnvironment)
        end
    end
    return allowed, message
end

function M:onLoadFinished()
    local hit = self.adsWallMount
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
    if not M.validatePose(hit, self:getOwnerFarmId(), x, y, z, dx, dz) then
        self:setLoadingState(PlaceableLoadingState.ERROR)
        return
    end
    local wx, wy, wz, yaw = M.getWallPose(hit)
    self:setPose(wx, wy, wz, 0, yaw, 0)
end

-- ==========================================================
--                     PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(PlaceablePlacement, specializations)
end

function M.registerXMLPaths(schema, basePath)
    schema:register(XMLValueType.FLOAT, basePath .. ".wallMount#snapHeight",
        "Height above terrain when snapping to a nearby wall", DEFAULT_SNAP_HEIGHT_M)
    schema:register(XMLValueType.FLOAT, basePath .. ".wallMount#minHeight",
        "Required clearance below the mounting point, including attached controls")
    schema:register(XMLValueType.STRING, basePath .. ".wallMount#paintSlot",
        "Material slot that takes the selected color configuration")
end

function M.registerOverwrittenFunctions(placeableType)
    for _, name in ipairs({"startPlacementCheck", "getPlacementPosition", "getPlacementRotation", "getCanBePlacedAt"}) do
        SpecializationUtil.registerOverwrittenFunction(placeableType, name, M[name])
    end
end

function M.registerEventListeners(placeableType)
    SpecializationUtil.registerEventListener(placeableType, "onLoad", M)
    M.registerMountListeners(placeableType)
end

-- Outlets share placement validation and dismantling but load their own
-- wall settings. Power posts only use the dismantling part.
function M.registerMountListeners(placeableType)
    SpecializationUtil.registerEventListener(placeableType, "onLoadFinished", M)
    SpecializationUtil.registerEventListener(placeableType, "onFinalizePlacement", M)
    SpecializationUtil.registerEventListener(placeableType, "onDelete", M)
end

function M.initialize(placeable, mount)
    mount.callback = onWallRayHit
    mount.root = placeable.rootNode
    placeable.adsWallMount = mount
end

-- Paint only the masked housing. The rest of the material keeps its values
-- from the i3d file, exactly as on the packed and portable equipment.
function M.applyPaint(placeable, slotName)
    if slotName == nil then return end
    local item = ConfigurationUtil.getConfigItemByConfigId(placeable.configFileName, "color", placeable.configurations.color)
    if item == nil then return end
    local material = VehicleMaterial.new(placeable.baseDirectory)
    material:setColor((item:getColor(placeable)))
    material:apply(placeable.rootNode, slotName, true)
end

--- Match the source color before loading the replacement. Native vehicles
--- and placeables use different configuration names and may order colors differently.
function M.copyPaint(source, storeItem, data, from, to)
    if from == nil then
        from, to = "baseColor", "color"
        if source.adsWallMount then from, to = to, from end
    end
    local colors = storeItem.configurations and storeItem.configurations[to]
    local selected = source.configurations and source.configurations[from]
    if colors == nil or selected == nil then return end
    local saveId = ConfigurationUtil.getSaveIdByConfigId(source.configFileName, from, selected)
    for _, color in ipairs(colors) do
        if color.saveId == saveId then
            data:setConfigurations({[to] = color.index})
            data:setBoughtConfigurations({[to] = {[color.index] = true}})
            -- Only a custom color from another mod carries its own values.
            local custom = source.configurationData and source.configurationData[from]
            custom = custom and custom[selected]
            if custom ~= nil then
                data:setConfigurationData({[to] = {[color.index] = table.clone(custom, math.huge)}})
            end
            return true
        end
    end
end

function M:onLoad()
    M.initialize(self, M.readSettings(self.xmlFile))
    M.applyPaint(self, self.xmlFile:getValue("placeable.wallMount#paintSlot"))
end

function M:onFinalizePlacement()
    local path, node, heaterModel
    if self.adsWallHeater then
        path, node, heaterModel = ADS_HeaterDelivery.getPackingInfo(self)
    else
        path, node = ADS_InstallationBox.getPackingInfo(self)
    end
    if path and node and node ~= 0 then
        M.instances[self] = {path = path, node = node, heaterModel = heaterModel}
    end
end

function M:onDelete()
    local mount = M.instances[self]
    if mount and mount.pending then
        local job = mount.pending
        jobs[job.player] = nil
        ADS_DismantleEvent.notify(job.player, job.connection, ADS_DismantleEvent.CANCELLED)
    end
    M.instances[self] = nil
end

local function onObstacle(probe, node)
    if node == 0 or getHasTrigger(node) then return true end
    probe.blocked = true
    return false
end

-- Dimensions are half extents. Offsets are relative to the installation pivot.
function M.isSpaceFree(hit, width, height, depth, centerY, centerZ, centerX)
    hit.space = hit.space or {callback = onObstacle}
    hit.space.blocked = false
    local sinYaw, cosYaw = math.sin(hit.yaw), math.cos(hit.yaw)
    centerX = centerX or 0
    overlapBox(hit.px + sinYaw * centerZ + cosYaw * centerX, hit.py + centerY,
        hit.pz + cosYaw * centerZ - sinYaw * centerX, 0, hit.yaw, 0, width, height, depth,
        "callback", hit.space, getSpaceMask(), true, true, true, true)
    return not hit.space.blocked
end

-- ==========================================================
--                  IMPACT WRENCH WORK
-- ==========================================================

local function isLive(object)
    return object ~= nil and not object.isDeleted and not object.isDeleting and not object.markedForDeletion
        and object.rootNode ~= nil and object.rootNode ~= 0
end

function M.getAccessibleMountNode(item, player, reach, includePreview)
    local mount = M.instances[item]
    if not mount or not isLive(item) or not isLive(player) or not item:getIsSynchronized()
        or not player.farmId or player.farmId <= 0 or player.farmId ~= item:getOwnerFarmId()
        or item.propertyState ~= PlaceablePropertyState.OWNED
        or not ADS_PowerOutlet.isInReach(item, player, mount.node, reach) then return end
    if item.adsWallMount then
        local _, _, side = worldToLocal(item.rootNode, getWorldTranslation(player.rootNode))
        if side <= 0 then return nil, includePreview and mount.node or nil end
    end
    return mount.node
end

function M.getDismantleNode(item, player, includePreview)
    local node, preview = M.getAccessibleMountNode(item, player, ADS_Config.ROOM_PROBE.HEAT.REACH_M, includePreview)
    if not (node or preview) or not ADS_PlayerWorkshop.isImpactWrench(player:getHeldHandTool())
        or player:getAreHandsHoldingObject() or ADS_PowerOutlet.getHeldOutlet(player)
        or ADS_MainsCord.getHeld(player) then return end
    return node, nil, preview
end

local function stopLocalWork()
    if not localWork then return end
    if localWork.running then ADS_PlayerWorkshop.stopMountWork() end
    if localWork.preview then localWork.preview.cancel() end
    if localWork.title then ADS_Hud.clearHandActivity() end
    localWork = nil
end

function M.reset()
    stopLocalWork()
    M.instances, M.packages, jobs = {}, {}, {}
end

function M.getActiveDismantle()
    if localWork and not localWork.preview then return localWork.item, localWork.progress end
end

function M.getActiveInstallation()
    if localWork and localWork.preview then return localWork.item, localWork.progress end
end

-- Lock the chosen ghost immediately, including the round trip to the host.
-- Only the server's acknowledgement starts the tool and the progress bar.
function M.awaitInstallation(box, preview)
    if localWork then return false end
    localWork = {item = box, preview = preview, tool = g_localPlayer:getHeldHandTool(), progress = 0}
    return true
end

function M.stopInstallation(preview)
    if localWork and localWork.preview == preview then stopLocalWork() end
end

local function getPackingWarning(status)
    local event = ADS_DismantleEvent
    if status == event.NO_PERMISSION then return "ads_wallMount_noPermission" end
    if status == event.NO_SPACE then return "ads_wallMount_noSpace" end
    if status == event.NO_ACCESS then return "ads_wallMount_noAccess" end
    if status == event.CONNECTED then return "ads_wallMount_connected" end
    if status == event.BLOCKED then return "ads_wallMount_packBlocked" end
end

function M.onWorkStatus(status, item)
    if not g_currentMission or g_currentMission.isExitingGame or ADS_Utils.isHeadlessServer() or not g_localPlayer then return end
    local event = ADS_DismantleEvent
    if status == event.INSTALLING then
        if not localWork or not localWork.preview or localWork.item ~= item then return end
        if g_localPlayer:getHeldHandTool() ~= localWork.tool or not ADS_PlayerWorkshop.startMountWork(item) then
            stopLocalWork()
            return
        end
        localWork.title = g_i18n:getText("ads_wallMount_installing")
        localWork.elapsed, localWork.running = 0, true
        return
    end
    stopLocalWork()
    if status == event.STARTED then
        if not M.getDismantleNode(item, g_localPlayer) or not ADS_PlayerWorkshop.startMountWork(item) then return end
        localWork = {item = item, tool = g_localPlayer:getHeldHandTool(), elapsed = 0, progress = 0,
            title = g_i18n:getText("ads_wallMount_packing"), running = true}
    elseif status == event.DONE or status == event.INSTALLED then
        ADS_PlayerWorkshop.playMountCompleted(status == event.INSTALLED)
    else
        local key = getPackingWarning(status)
        if not key then return end
        g_currentMission:showBlinkingWarning(g_i18n:getText(key), 2500)
        ADS_ServicePointHud.playDenied()
    end
end

local function updateLocalWork(dt)
    if not g_localPlayer or g_localPlayer:getHeldHandTool() ~= localWork.tool or not isLive(localWork.item) then
        stopLocalWork()
        return
    end
    if not localWork.running then return end
    localWork.elapsed = localWork.elapsed + dt
    local cfg = ADS_Config.INSTALLATION_BOX
    localWork.progress = math.min(localWork.elapsed / (localWork.preview and cfg.INSTALL_MS or cfg.DISMANTLE_MS), 1)
    ADS_Hud.setHandActivity(localWork.title, localWork.progress, "workshop_repair.dds")
    if localWork.progress >= 1 then
        -- A slow native load may keep the full bar on screen, never the loop.
        localWork.running = false
        ADS_PlayerWorkshop.stopMountWork()
    end
end

-- Both package types reserve the carton until the native load completes.
-- Heaters also index pending wall poses to prevent simultaneous duplicates.
function M.startInstallation(order, data, canContinue, onLoaded, pendingHeaters)
    local player, box = order.player, order.box
    local state = box.adsInstallationBox or box.adsHeaterDelivery
    if jobs[player] or state.pending then return false end
    order.tool, order.data, order.elapsed, order.check = player:getHeldHandTool(), data, 0, 0
    order.canContinue, order.onLoaded, order.pendingHeaters = canContinue, onLoaded, pendingHeaters
    if pendingHeaters then pendingHeaters[box] = order end
    jobs[player], state.pending = order, order
    ADS_DismantleEvent.notify(player, order.connection, ADS_DismantleEvent.INSTALLING, box)
    return true
end

local function hasOperator(job)
    local player = job.player
    return isLive(player) and player.farmId == job.farmId and player:getHeldHandTool() == job.tool
        and (not job.connection or g_currentMission.playerSystem:getPlayerByConnection(job.connection) == player)
end

function M.canContinueInstallation(order)
    return hasOperator(order) and isLive(order.box) and order.canContinue(order)
end

function M.finishInstallation(order, status)
    if jobs[order.player] ~= order then return end
    local box = order.box
    local state = box.adsInstallationBox or box.adsHeaterDelivery
    if state then state.pending = nil end
    if order.pendingHeaters then order.pendingHeaters[box] = nil end
    jobs[order.player] = nil
    -- Placement-specific denial events already carry the reason for failure.
    if status then ADS_DismantleEvent.notify(order.player, order.connection, status) end
end

function M.unregisterPackage(box)
    M.packages[box] = nil
    local state = box.adsInstallationBox or box.adsHeaterDelivery
    if state and state.pending then M.finishInstallation(state.pending, ADS_DismantleEvent.CANCELLED) end
    if M.getActiveInstallation() == box then stopLocalWork() end
end

local function getPackingBlock(item, player, connection, expectedFarmId)
    local event = ADS_DismantleEvent
    if not isLive(item) or not item.isServer or not isLive(player) then return event.BLOCKED end
    if not player.farmId or player.farmId <= 0 or player.farmId ~= item:getOwnerFarmId()
        or (expectedFarmId and player.farmId ~= expectedFarmId) then
        return event.NO_PERMISSION
    end
    local node = M.getDismantleNode(item, player)
    if not node or not item:canBeSold()
        or item:getSellAction() ~= Placeable.SELL_AND_DELETE then return event.BLOCKED end
    local players = g_currentMission.playerSystem
    if players:getPlayerByRootNode(player.rootNode) ~= player
        or (connection and players:getPlayerByConnection(connection) ~= player) then return event.BLOCKED end
    if not g_currentMission:getHasPlayerPermission(Farm.PERMISSION.SELL_PLACEABLE or "sellPlaceable",
        connection, player.farmId) then return event.NO_PERMISSION end
    if not M.canSeeControl(item, player, node) then return event.NO_ACCESS end
    if item.adsWallHeater then
        if ADS_WallHeater.instances[item] ~= true or item.adsWallHeater.portable then return event.BLOCKED end
    elseif not ADS_InstallationBox.canPack(item) then
        return item.adsPowerOutlet and event.CONNECTED or event.BLOCKED
    end
end

local function onFloorHit(probe, node, _, y, _, _, _, ny)
    if node ~= 0 and not getHasTrigger(node) and ny and ny > 0.9 then
        probe.y = math.max(probe.y, y)
    end
    return true
end

local MAX_FLOOR_DELTA_M = 0.10
local function isCartonClear(request, x, y, z, height)
    local overlap = request.overlap
    overlap.blocked = false
    overlapBox(x, y + height * 0.5, z, 0, request.yaw, 0,
        request.size.width * 0.5 + 0.03, height * 0.5, request.size.length * 0.5 + 0.03, "callback", overlap,
        getSpaceMask() + (CollisionFlag.PLAYER or 0), true, true, true, true)
    return not overlap.blocked
end

-- Check the corners as well as the center over pits. Reuse the two callback
-- contexts throughout this synchronous search, including on crowded sites.
local floorSamples = {{0, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
local function tryBoxFloor(request, side, depth)
    local size, root = request.size, request.item.rootNode
    local halfX, halfZ = size.width * 0.5, size.length * 0.5
    local x, _, z = localToWorld(root, side, 0, depth)
    local radius = ADS_Config.INSTALLATION_BOX.PACK_SEARCH_RADIUS_M
    if side * side + depth * depth > radius * radius
        or (x - request.px)^2 + (z - request.pz)^2 > radius * radius then return false end
    local feet, probe = request.feet, request.floorProbe
    local low, high = math.huge, -math.huge
    for i, offset in ipairs(floorSamples) do
        local sx, _, sz = localToWorld(root, side + offset[1] * halfX, 0, depth + offset[2] * halfZ)
        probe.y = getTerrainHeightAtWorldPos(g_terrainNode, sx, 0, sz)
        raycastAll(sx, feet + 0.4, sz, 0, -1, 0, 0.8, "callback", probe,
            CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + (CollisionFlag.ROAD or 0))
        low, high = math.min(low, probe.y), math.max(high, probe.y)
        if math.abs(probe.y - feet) > 0.4 or high - low > MAX_FLOOR_DELTA_M then return false end
        -- Skip four corner rays for occupied spots. Only test the slice shared
        -- by all possible box heights until we know the highest corner.
        if i == 1 and size.height > MAX_FLOOR_DELTA_M
            and not isCartonClear(request, x, high + 0.03 + MAX_FLOOR_DELTA_M, z, size.height - MAX_FLOOR_DELTA_M) then
            return false
        end
    end
    local y = high + 0.03
    if not isCartonClear(request, x, y, z, size.height) then return false end
    -- A clear footprint behind a partition is not an accessible carton.
    if not canSeePoint(nil, request.player, request.eyeHeight, x, y + size.height * 0.5, z) then return false end
    request.side, request.depth = side, depth
    request.x, request.y, request.z = x, y, z
    return true
end

local function findBoxFloor(request)
    local player = request.player
    request.px, request.feet, request.pz = getWorldTranslation(player.rootNode)
    request.eyeHeight = M.getInstallationEyeHeight(player)
    if request.side and tryBoxFloor(request, request.side, request.depth) then return true end

    -- Keep the original three positions first. Expand in half-square rings
    -- in the mount's local frame, never wrapping around the mounting wall.
    local front = (request.size.length * 0.5 + 0.18) * request.front
    local adjacent = request.size.width + 0.15
    if tryBoxFloor(request, 0, front) or tryBoxFloor(request, adjacent, front)
        or tryBoxFloor(request, -adjacent, front) then return true end
    local cfg = ADS_Config.INSTALLATION_BOX
    local step = cfg.PACK_SEARCH_STEP_M
    for ring = 1, math.floor(cfg.PACK_SEARCH_RADIUS_M / step) do
        local edge = ring * step
        local depth = front + edge * request.front
        if tryBoxFloor(request, 0, depth) then return true end
        for i = 1, ring do
            local side = i * step
            if tryBoxFloor(request, side, depth) or tryBoxFloor(request, -side, depth) then return true end
        end
        for i = 0, ring - 1 do
            local row = front + i * step * request.front
            if tryBoxFloor(request, edge, row) or tryBoxFloor(request, -edge, row) then return true end
        end
    end
    return false
end

local function matchesPackage(mount, item, box)
    if not mount.heaterModel then return ADS_InstallationBox.matchesPackage(item, box) end
    return box.adsHeaterDelivery ~= nil and box.adsHeaterDelivery.model == mount.heaterModel
end

-- A player or another carton may have taken the original spot during
-- the wrench animation or the asynchronous vehicle load.
local function positionPackage(request, box)
    if not findBoxFloor(request) then return false end
    local x, y, z = getWorldTranslation(box.rootNode)
    if (x - request.x)^2 + (y - request.y)^2 + (z - request.z)^2 >= 0.01^2 then
        box:setAbsolutePosition(request.x, request.y, request.z, 0, request.yaw, 0)
    end
    return M.canSeePackage(box, request.player, request.eyeHeight)
end

local function onPackageLoaded(_, vehicles, loadingState, request)
    local item, player, connection = request.item, request.player, request.connection
    local box = vehicles and vehicles[1]
    local mount = M.instances[item]
    local valid = mount and mount.pending == request and g_currentMission and not g_currentMission.isExitingGame
    local event = ADS_DismantleEvent
    local reason = event.BLOCKED
    local cancelled = valid and (not isLive(player) or player:getHeldHandTool() ~= request.tool)
    if valid and not cancelled and loadingState == VehicleLoadingState.OK and isLive(box)
        and box:getOwnerFarmId() == request.farmId
        and matchesPackage(mount, item, box) then
        -- FS25 adds unregistered vehicles to physics. The staging carton must
        -- neither occupy its own drop spot nor hide a low wall control.
        if box.isAddedToPhysics then box:removeFromPhysics() end
        reason = getPackingBlock(item, player, connection, request.farmId)
        if not reason and not positionPackage(request, box) then reason = event.NO_SPACE end
        if not reason then
            box.price, box.age = item:getPrice(), item.age
            box.isVehicleSaved = true
            box:addToPhysics()
            box:register()
            -- Settle heat and electricity before the native delete event
            -- releases the timer, room source and blower.
            if mount.heaterModel and item.adsWallHeater.enabled then ADS_WallHeater.setEnabled(item, false) end
            mount.pending, jobs[player] = nil, nil
            item:delete(true)
            event.notify(player, connection, event.DONE)
            return
        end
    end
    if g_currentMission and box and not box.markedForDeletion and not box.isDeleted then box:delete() end
    if valid then
        mount.pending, jobs[player] = nil, nil
        event.notify(player, connection, cancelled and event.CANCELLED or reason)
    end
end

local function startPacking(item, player, connection, mount)
    local reason = getPackingBlock(item, player, connection)
    if reason then return false, reason end
    local storeItem = g_storeManager:getItemByXMLFilename(mount.path)
    if not storeItem then return false end
    local data = VehicleLoadingData.new()
    data:setStoreItem(storeItem)
    if mount.heaterModel then
        if not M.copyPaint(item, storeItem, data) then return false end
    elseif not ADS_InstallationBox.configurePackage(item, storeItem, data) then
        return false
    end

    -- Read dimensions after configuring the carton: wall outlet banks have
    -- different widths for one, three and five sockets.
    local size = StoreItemUtil.getSizeValues(storeItem.xmlFilename, "vehicle", 0, data.configurations)
    local dx, _, dz = localDirectionToWorld(item.rootNode, 0, 0, 1)
    local _, _, side = worldToLocal(item.rootNode, getWorldTranslation(player.rootNode))
    local request = {item = item, player = player, connection = connection, front = side < 0 and -1 or 1,
        farmId = player.farmId, size = size, yaw = MathUtil.getYRotationFromDirection(dx, dz),
        floorProbe = {callback = onFloorHit}, overlap = {callback = onObstacle}}
    if not findBoxFloor(request) then return false, ADS_DismantleEvent.NO_SPACE end
    data:setOwnerFarmId(request.farmId)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setPosition(request.x, request.y, request.z)
    data:setRotation(0, request.yaw, 0)
    data:setIgnoreShopOffset(true)
    data:setIsRegistered(false)
    data:setIsSaved(false)
    request.tool, request.data, request.elapsed, request.check = player:getHeldHandTool(), data, 0, 0
    mount.pending, jobs[player] = request, request
    ADS_DismantleEvent.notify(player, connection, ADS_DismantleEvent.STARTED, item)
    return true
end

function M.requestDismantle(item, player, connection)
    local mount = M.instances[item]
    if not mount or not g_currentMission or g_currentMission.isExitingGame then return false end
    if not g_server then
        if localWork or not M.getDismantleNode(item, player) then return false end
        ADS_DismantleEvent.sendRequest(item)
        return true
    end
    if jobs[player] then return false end
    if mount.pending then
        ADS_DismantleEvent.notify(player, connection, ADS_DismantleEvent.BLOCKED)
        return false
    end
    local accepted, reason = startPacking(item, player, connection, mount)
    if not accepted then
        ADS_DismantleEvent.notify(player, connection, reason or ADS_DismantleEvent.BLOCKED)
    end
    return accepted
end

local function advanceJob(job, dt)
    local cfg = ADS_Config.INSTALLATION_BOX
    job.elapsed, job.check = job.elapsed + dt, job.check + dt
    local finished = job.elapsed >= (job.box and cfg.INSTALL_MS or cfg.DISMANTLE_MS)
    if not finished and job.check < cfg.WORK_CHECK_MS then return end
    job.check = job.check % cfg.WORK_CHECK_MS
    local event = ADS_DismantleEvent
    if job.box then
        if not M.canContinueInstallation(job) then
            M.finishInstallation(job, event.CANCELLED)
        elseif finished then
            local data = job.data
            job.data = nil
            data:load(job.onLoaded, nil, job)
        end
        return
    end
    local item, player, connection = job.item, job.player, job.connection
    local status
    if not hasOperator(job) or not M.getDismantleNode(item, player) then
        status = event.CANCELLED
    elseif not finished then
        return
    else
        status = getPackingBlock(item, player, connection, job.farmId)
        if not status then
            -- Keep the reservation through the callback, including synchronous failures.
            local data = job.data
            job.data = nil
            data:load(onPackageLoaded, M, job)
            return
        end
    end
    jobs[player], M.instances[item].pending = nil, nil
    event.notify(player, connection, status)
end

-- Only active jobs tick. Progress is local and never sent frame by frame.
function M.update(dt)
    if localWork then updateLocalWork(dt) end
    if next(jobs) == nil or not g_currentMission or g_currentMission.isExitingGame then return end
    for _, job in pairs(jobs) do
        if job.data then advanceJob(job, dt) end
    end
end

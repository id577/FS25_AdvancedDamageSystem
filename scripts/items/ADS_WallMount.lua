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
-- ==========================================================

ADS_WallMount = ADS_WallMount or {}
local M = ADS_WallMount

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
    return canSeePoint(item.rootNode, player, M.getInstallationEyeHeight(player), getWorldTranslation(node))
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
    SpecializationUtil.registerEventListener(placeableType, "onLoadFinished", M)
end

function M.initialize(placeable, mount)
    mount.callback = onWallRayHit
    mount.root = placeable.rootNode
    placeable.adsWallMount = mount
end

-- Paint only the masked housing. The rest of the material keeps its values
-- from the i3d file, exactly as on the packed and portable equipment.
local function applyPaint(placeable)
    local slotName = placeable.xmlFile:getValue("placeable.wallMount#paintSlot")
    if slotName == nil then return end
    local item = ConfigurationUtil.getConfigItemByConfigId(placeable.configFileName, "color", placeable.configurations.color)
    if item == nil then return end
    local material = VehicleMaterial.new(placeable.baseDirectory)
    material:setColor((item:getColor(placeable)))
    material:apply(placeable.rootNode, slotName, true)
end

--- Match the source color before loading the replacement. Native vehicles
--- and placeables use different configuration names and may order colors differently.
function M.copyPaint(source, storeItem, data)
    local from, to = "baseColor", "color"
    if source.adsWallMount then from, to = to, from end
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
            return
        end
    end
end

function M:onLoad()
    M.initialize(self, M.readSettings(self.xmlFile))
    applyPaint(self)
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

-- ==========================================================
--                    WALL HEATER DELIVERY
-- The in-world mount point leaves the package free for pickup. The preview
-- uses the mounted model's footprint and wall rules. The server reserves
-- the package during the native placeable load, then rechecks and commits.
-- Both the package and the installed heater use the native save and stream.
-- Repacking reserves the wall unit until a new carton is ready on a clear
-- floor. Both directions preserve the housing color, farm, price and age.
-- ==========================================================

ADS_HeaterDelivery = ADS_HeaterDelivery or {}
local M = ADS_HeaterDelivery

local ASSET_DIR = g_currentModDirectory .. "objects/roomHeaters/"
local XML_MODEL = "vehicle.heaterDelivery#model"
local XML_MOUNT = "vehicle.heaterDelivery#mountPoint"
-- Bounds of the installed meshes in mount-local space, including the W60's
-- wall thermostat below and to the side of its body.
local BOUNDS = {
    w03 = {{-0.195, -0.151, 0.202, 0.210, 0.403}},
    w15 = {{-0.354, -0.272, 0.354, 0.270, 0.735}},
    w60 = {{-0.555, -0.303, 0.555, 0.303, 0.831}, {0.588, -1.520, 0.732, -1.384, 0.102}}
}
local WALL_GAP_M = 0.02
local PROBE_TOLERANCE_M = 0.08
local SAME_MOUNT_M = 0.15
local BLOCKED_KEY = "ads_heater_delivery_blocked"
M.INSTALL = "ads_heater_delivery_install"
M.ICON = "images/icons/service/radial/installComponent.dds"
M.ACTION = "ads_heater_delivery_confirm"
M.CANCEL = "ads_heater_delivery_cancel"

local settings = {}
local pending = {}
local packing = {}
local active, ghost, ghostRequest, ghostModel

local function isLive(object)
    return object ~= nil and not object.isDeleted and not object.isDeleting and not object.markedForDeletion
        and object.rootNode ~= nil and object.rootNode ~= 0
end

local function distanceSquared(ax, ay, az, bx, by, bz)
    return (ax - bx)^2 + (ay - by)^2 + (az - bz)^2
end

local function getPackageCenter(package)
    return localToWorld(package.rootNode, 0, package.size.height * 0.5, 0)
end

local function getPlayerEye(player)
    return localToWorld(player.rootNode, 0, ADS_Config.HEATER_DELIVERY.PLAYER_EYE_HEIGHT_M, 0)
end

local function canBuyPlaceable(player, connection)
    return g_currentMission:getHasPlayerPermission(Farm.PERMISSION.BUY_PLACEABLE or "buyPlaceable", connection, player.farmId)
end

local function canUsePackage(package, player)
    if not isLive(package) or package.adsHeaterDelivery == nil
        or not package.isAddedToPhysics or package.propertyState ~= VehiclePropertyState.OWNED
        or not package:getIsSynchronized() or package.dynamicMountObject ~= nil or package.tensionMountObject ~= nil
        or (package.dynamicMountType ~= nil and package.dynamicMountType ~= MountableObject.MOUNT_TYPE_NONE)
        or (package.getDynamicMountObject ~= nil and package:getDynamicMountObject() ~= nil)
        or math.abs(package:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
        or not isLive(player) or player.farmId == nil or player.farmId == 0
        or player.farmId ~= package:getOwnerFarmId() or player:getIsInVehicle()
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or (ADS_PowerOutlet ~= nil and ADS_PowerOutlet.getHeldOutlet(player) ~= nil)
        or (ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil) then return false end
    local x, y, z = localToWorld(player.rootNode, 0, 0.75, 0)
    local px, py, pz = getPackageCenter(package)
    return distanceSquared(x, y, z, px, py, pz) <= ADS_Config.HEATER_DELIVERY.PACKAGE_REACH_M^2
end

local function getObstacleMask()
    return CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TREE
end

local function getSpaceMask()
    return CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + getObstacleMask()
end

local function canSeePackage(package, player)
    return ADS_WallMount.canSeePackage(package, player, ADS_Config.HEATER_DELIVERY.PLAYER_EYE_HEIGHT_M)
end

local function loadWallSettings(model)
    if settings[model] == nil then
        local xml = XMLFile.load("adsHeaterDeliveryWall", ASSET_DIR .. model .. ".xml", Placeable.xmlSchema)
        if xml == nil then return end
        settings[model] = ADS_WallMount.readSettings(xml)
        xml:delete()
    end
    return settings[model]
end

local function getWallProbe(model)
    local mount = loadWallSettings(model)
    if mount == nil then return end
    return {clearance = mount.clearance, minHeight = mount.minHeight, obstacleMask = getObstacleMask()}
end

local function isInMountRange(package, player, x, y, z)
    local cfg = ADS_Config.HEATER_DELIVERY
    local px, py, pz = getPackageCenter(package)
    local ex, ey, ez = getPlayerEye(player)
    return distanceSquared(x, y, z, px, py, pz) <= cfg.WALL_REACH_FROM_PACKAGE_M^2
        and distanceSquared(x, y, z, ex, ey, ez) <= cfg.PLAYER_REACH_M^2
end

local wallSight = {}
local function canSeeWall(player, wx, wy, wz, yaw)
    local px, py, pz = getPlayerEye(player)
    local dx, dy, dz = wx - px, wy - py, wz - pz
    local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
    if distance <= PROBE_TOLERANCE_M then return false end
    wallSight.obstacleMask = getObstacleMask()
    return ADS_WallMount.probeWall(wallSight, px, py, pz, dx / distance, dy / distance, dz / distance,
        distance + PROBE_TOLERANCE_M)
        and distanceSquared(wx, wy, wz, wallSight.x, wallSight.y, wallSight.z) <= PROBE_TOLERANCE_M^2
        and math.sin(yaw) * wallSight.nx + math.cos(yaw) * wallSight.nz >= 0.98
end

local function onOverlapHit(check, node)
    if node == nil or node == 0 or getHasTrigger(node) then return true end
    check.blocked = true
    return false
end

local overlap = {callback = onOverlapHit}
local function isMountFree(model, x, y, z, yaw)
    local dx, dz = math.sin(yaw), math.cos(yaw)
    for _, bounds in ipairs(BOUNDS[model]) do
        local centerX, centerZ = (bounds[1] + bounds[3]) * 0.5, (WALL_GAP_M + bounds[5]) * 0.5
        overlap.blocked = false
        overlapBox(x + dz * centerX + dx * centerZ, y + (bounds[2] + bounds[4]) * 0.5,
            z - dx * centerX + dz * centerZ, 0, yaw, 0,
            (bounds[3] - bounds[1]) * 0.5, (bounds[4] - bounds[2]) * 0.5, (bounds[5] - WALL_GAP_M) * 0.5,
            "callback", overlap, getSpaceMask(), true, true, true, true)
        if overlap.blocked then return false end
    end
    return true
end

local function hasDuplicate(x, y, z, yaw, request)
    for _, other in pairs(pending) do
        if other ~= request and distanceSquared(x, y, z, other.x, other.y, other.z) <= SAME_MOUNT_M^2
            and math.cos(yaw - other.yaw) > 0.98 then return true end
    end
    -- An installation finished in this frame may not be visible to physics yet.
    for heater in pairs(ADS_WallHeater.instances) do
        if heater.adsWallMount ~= nil and isLive(heater) then
            local hx, hy, hz = getWorldTranslation(heater.rootNode)
            local dx, _, dz = localDirectionToWorld(heater.rootNode, 0, 0, 1)
            if distanceSquared(x, y, z, hx, hy, hz) <= SAME_MOUNT_M^2
                and dx * math.sin(yaw) + dz * math.cos(yaw) > 0.98 then return true end
        end
    end
    return false
end

-- ==========================================================
--                     SERVER INSTALLATION
-- ==========================================================

local function canInstallFromPackage(package, player, connection)
    if not canUsePackage(package, player) or not canBuyPlaceable(player, connection) then return false end
    local players = g_currentMission.playerSystem
    if players:getPlayerByRootNode(player.rootNode) ~= player
        or (connection ~= nil and players:getPlayerByConnection(connection) ~= player) then return false end
    -- The picker is not necessarily the player requesting installation.
    return ADS_Canisters.getHeldByPlayer(package) == nil and canSeePackage(package, player)
end

local function isFinite(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function validateMount(package, player, model, x, y, z, yaw, request)
    if not isFinite(x) or not isFinite(y) or not isFinite(z) or not isFinite(yaw) or math.abs(yaw) > 2 * math.pi + 0.01
        or not isInMountRange(package, player, x, y, z) then return end
    local hit = getWallProbe(model)
    if hit == nil or not ADS_WallMount.validatePose(hit, player.farmId, x, y, z, math.sin(yaw), math.cos(yaw)) then return end
    x, y, z, yaw = ADS_WallMount.getWallPose(hit)
    -- Trace from the authoritative player position to the front of the same
    -- wall. A client cannot submit a nearby spot on the other side of a wall.
    if not canSeeWall(player, hit.x, hit.y, hit.z, yaw) or hasDuplicate(x, y, z, yaw, request)
        or not isMountFree(model, x, y, z, yaw) then return end
    return x, y, z, yaw
end

function M.showDenied(pack)
    if g_currentMission == nil or g_localPlayer == nil or ADS_Utils.isHeadlessServer() then return end
    g_currentMission:showBlinkingWarning(g_i18n:getText(pack and "ads_roomHeater_packBlocked" or BLOCKED_KEY), 2000)
    ADS_ServicePointHud.playDenied()
end

local function onHeaterLoaded(_, placeable, loadingState, request)
    local package, player, connection = request.package, request.player, request.connection
    local valid = pending[package] == request and g_currentMission ~= nil and not g_currentMission.isExitingGame
    if valid and loadingState == PlaceableLoadingState.OK and isLive(placeable) and placeable.adsWallHeater ~= nil
        and placeable.adsWallMount ~= nil and placeable:getOwnerFarmId() == request.farmId
        and player.farmId == request.farmId and canInstallFromPackage(package, player, connection) then
        local px, py, pz = getPackageCenter(package)
        if distanceSquared(px, py, pz, request.px, request.py, request.pz) <= ADS_Config.HEATER_DELIVERY.PACKAGE_MOVE_M^2 then
            local x, y, z, yaw = validateMount(package, player, request.model, request.x, request.y, request.z, request.yaw, request)
            if x ~= nil then
                placeable:setPose(x, y, z, 0, yaw, 0)
                placeable.price = package:getPrice()
                placeable.age = package.age or placeable.age
                placeable:finalizePlacement()
                placeable:register()
                package.isVehicleSaved = false
                package:delete()
                pending[package] = nil
                return
            end
        end
    end
    if pending[package] == request then pending[package] = nil end
    if g_currentMission ~= nil and placeable ~= nil and not placeable.markedForDeletion and not placeable.isDeleted then
        placeable:delete()
    end
    if valid then
        if connection ~= nil then
            if g_currentMission.playerSystem:getPlayerByConnection(connection) == player then
                ADS_HeaterDeliveryEvent.sendDenied(connection)
            end
        elseif player == g_localPlayer then
            M.showDenied()
        end
    end
end

function M.installServer(package, player, x, y, z, yaw, connection)
    if g_server == nil or g_currentMission == nil or g_currentMission.isExitingGame
        or package == nil or not package.isServer or pending[package] ~= nil
        or not canInstallFromPackage(package, player, connection) then return false end
    local model = package.adsHeaterDelivery.model
    x, y, z, yaw = validateMount(package, player, model, x, y, z, yaw)
    if x == nil then return false end
    local item = g_storeManager:getItemByXMLFilename(ASSET_DIR .. model .. ".xml")
    if item == nil then return false end

    local px, py, pz = getPackageCenter(package)
    local request = {package = package, player = player, connection = connection, model = model,
        farmId = player.farmId, x = x, y = y, z = z, yaw = yaw, px = px, py = py, pz = pz}
    pending[package] = request
    -- Use the original store item and native persistence without purchasing
    -- a second time or replicating any placeable before it is committed.
    local data = PlaceableLoadingData.new()
    data:setStoreItem(item)
    ADS_WallMount.copyPaint(package, item, data)
    data:setOwnerFarmId(request.farmId)
    data:setPosition(x, y, z)
    data:setRotation(0, yaw, 0)
    data:setIsRegistered(false)
    data:load(onHeaterLoaded, M, request)
    return true
end

-- ==========================================================
--                     SERVER REPACKING
-- ==========================================================

local function canPack(heater, player, connection)
    if not isLive(heater) or not heater.isServer or not heater.adsWallMount
        or not heater.adsWallHeater or heater.adsWallHeater.portable
        or not isLive(player) or not player.farmId or player.farmId == 0
        or heater:getOwnerFarmId() ~= player.farmId or heater.propertyState ~= PlaceablePropertyState.OWNED
        or not heater:canBeSold() or heater:getSellAction() ~= Placeable.SELL_AND_DELETE then return false end
    local players = g_currentMission.playerSystem
    if players:getPlayerByRootNode(player.rootNode) ~= player
        or (connection and players:getPlayerByConnection(connection) ~= player)
        or not g_currentMission:getHasPlayerPermission(Farm.PERMISSION.SELL_PLACEABLE or "sellPlaceable",
            connection, player.farmId) then return false end
    local node = ADS_WallHeaterEvent.getAccessibleNode(heater, player)
    return node ~= nil and ADS_WallMount.canSeeControl(heater, player, node)
end

local function onFloorHit(probe, node, _, y, _, _, _, ny)
    if node ~= 0 and not getHasTrigger(node) and ny and ny > 0.9 then
        probe.y = math.max(probe.y, y)
    end
    return true
end

-- Try the floor below the appliance, then the two adjacent spots on the
-- same side of the wall. Check the corners as well as the center over pits.
local floorSamples = {{0, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
local function getBoxFloor(request, side)
    local size, root = request.size, request.heater.rootNode
    local halfX, halfZ = size.width * 0.5, size.length * 0.5
    local depth = halfZ + 0.18
    local _, feet = getWorldTranslation(request.player.rootNode)
    local low, high = math.huge, -math.huge
    local probe = {callback = onFloorHit}
    for _, offset in ipairs(floorSamples) do
        local x, _, z = localToWorld(root, side + offset[1] * halfX, 0, depth + offset[2] * halfZ)
        probe.y = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
        raycastAll(x, feet + 0.4, z, 0, -1, 0, 0.8, "callback", probe,
            CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + (CollisionFlag.ROAD or 0))
        low, high = math.min(low, probe.y), math.max(high, probe.y)
        if math.abs(probe.y - feet) > 0.4 or high - low > 0.10 then return end
    end
    local x, _, z = localToWorld(root, side, 0, depth)
    local y = high + 0.03
    overlap.blocked = false
    overlapBox(x, y + size.height * 0.5, z, 0, request.yaw, 0,
        halfX + 0.03, size.height * 0.5, halfZ + 0.03, "callback", overlap,
        getSpaceMask() + (CollisionFlag.PLAYER or 0), true, true, true, true)
    if not overlap.blocked then return x, y, z end
end

local function onPackageLoaded(_, vehicles, loadingState, request)
    local heater, player, connection = request.heater, request.player, request.connection
    local box = vehicles and vehicles[1]
    local valid = packing[heater] == request and g_currentMission ~= nil and not g_currentMission.isExitingGame
    -- FS25 adds even unregistered vehicles to physics. A staged carton must
    -- neither occupy its own drop spot nor hide a low wall thermostat.
    if valid and isLive(box) and box.isAddedToPhysics then box:removeFromPhysics() end
    if valid and loadingState == VehicleLoadingState.OK and isLive(box)
        and box.adsHeaterDelivery and box.adsHeaterDelivery.model == request.model
        and box:getOwnerFarmId() == request.farmId and player.farmId == request.farmId
        and canPack(heater, player, connection) and canSeePackage(box, player) then
        local x, y, z = getBoxFloor(request, request.side)
        if x and distanceSquared(x, y, z, request.x, request.y, request.z) < 0.01^2 then
            box.price, box.age = heater:getPrice(), heater.age
            box.isVehicleSaved = true
            box:addToPhysics()
            box:register()
            -- Settle the current heating interval before native deletion
            -- removes the timer, room source, blower and electrical load.
            if heater.adsWallHeater.enabled then ADS_WallHeater.setEnabled(heater, false) end
            heater:delete(true)
            packing[heater] = nil
            return
        end
    end
    if packing[heater] == request then packing[heater] = nil end
    if g_currentMission and box and not box.markedForDeletion and not box.isDeleted then box:delete() end
    if valid and isLive(heater) then
        if connection and g_currentMission.playerSystem:getPlayerByConnection(connection) == player then
            ADS_WallHeaterEvent.sendPackDenied(heater, connection)
        elseif connection == nil and player == g_localPlayer then
            M.showDenied(true)
        end
    end
end

function M.packServer(heater, player, connection)
    if not g_server or not g_currentMission or g_currentMission.isExitingGame
        or packing[heater] or not canPack(heater, player, connection) then return false end
    local path = heater.configFileName:lower():gsub("\\", "/")
    local model = path:match("([^/]+)%.xml$")
    if not BOUNDS[model] or path ~= (ASSET_DIR .. model .. ".xml"):lower():gsub("\\", "/") then return false end
    local item = g_storeManager:getItemByXMLFilename(ASSET_DIR .. model .. "_delivery.xml")
    if not item then return false end
    local size = StoreItemUtil.getSizeValues(item.xmlFilename, "vehicle", 0)
    local dx, _, dz = localDirectionToWorld(heater.rootNode, 0, 0, 1)
    local request = {heater = heater, player = player, connection = connection, model = model,
        farmId = player.farmId, size = size, yaw = MathUtil.getYRotationFromDirection(dx, dz)}
    for _, side in ipairs({0, size.width + 0.15, -size.width - 0.15}) do
        request.x, request.y, request.z = getBoxFloor(request, side)
        if request.x then
            request.side = side
            break
        end
    end
    if not request.x then return false end
    packing[heater] = request
    local data = VehicleLoadingData.new()
    data:setStoreItem(item)
    ADS_WallMount.copyPaint(heater, item, data)
    data:setOwnerFarmId(request.farmId)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setPosition(request.x, request.y, request.z)
    data:setRotation(0, request.yaw, 0)
    data:setIgnoreShopOffset(true)
    data:setIsRegistered(false)
    data:setIsSaved(false)
    data:load(onPackageLoaded, M, request)
    return true
end

-- ==========================================================
--                      ON-FOOT PREVIEW
-- ==========================================================

function M.getControlKey(package, player)
    if active == nil and pending[package] == nil and canUsePackage(package, player)
        and canBuyPlaceable(player) then return M.INSTALL end
end

local function deleteGhost()
    if ghost ~= nil then
        delete(ghost)
        g_i3DManager:releaseSharedI3DFile(ghostRequest)
        ghost, ghostRequest, ghostModel = nil, nil, nil
    end
end

local function showGhost()
    if ghostModel ~= active.model then
        deleteGhost()
        local root, request = g_i3DManager:loadSharedI3DFile(ASSET_DIR .. active.model .. "_ghost.i3d", false, false)
        if root == nil or root == 0 then return false end
        link(getRootNode(), root)
        ghost, ghostRequest, ghostModel = root, request, active.model
    end
    setWorldTranslation(ghost, active.x, active.y, active.z)
    setRotation(ghost, 0, active.yaw, 0)
    setVisibility(getChildAt(ghost, 0), active.allowed)
    setVisibility(getChildAt(ghost, 1), not active.allowed)
    setVisibility(ghost, true)
    return true
end

local function updateSpot(player)
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then return false end
    local hit = active.hit
    local reach = ADS_Config.HEATER_DELIVERY.PLAYER_REACH_M
    -- Third-person cameras can be behind the player. Aim from the camera but
    -- keep the same physical range and line of sight from the player's body.
    local px, py, pz = getPlayerEye(player)
    local cameraDistance = math.sqrt(distanceSquared(x, y, z, px, py, pz))
    if ADS_WallMount.probeWall(hit, x, y, z, dx, dy, dz, reach + cameraDistance) then
        x, y, z, active.yaw = ADS_WallMount.getWallPose(hit)
        active.x, active.y, active.z = x, y, z
        active.allowed = isInMountRange(active.package, player, x, y, z)
            and ADS_WallMount.canUseWallPose(hit, player.farmId, x, y, z)
            and canSeeWall(player, hit.x, hit.y, hit.z, active.yaw)
            and not hasDuplicate(x, y, z, active.yaw) and isMountFree(active.model, x, y, z, active.yaw)
    else
        local distance = math.min(hit.distance, reach + cameraDistance)
        active.x, active.y, active.z = x + dx * distance, y + dy * distance, z + dz * distance
        active.yaw = MathUtil.getYRotationFromDirection(-dx, -dz)
        active.allowed = false
    end
    return showGhost()
end

local function canContinue(player)
    if not canUsePackage(active.package, player) or g_gui:getIsGuiVisible() or player.targeter == nil then return false end
    local x, y, z = getPackageCenter(active.package)
    return distanceSquared(x, y, z, active.px, active.py, active.pz) <= ADS_Config.HEATER_DELIVERY.PACKAGE_MOVE_M^2
end

function M.isActive()
    return active ~= nil
end

function M.cancel()
    active = nil
    if ghost ~= nil then setVisibility(ghost, false) end
end

function M.start(package)
    local player = g_localPlayer
    if ADS_Utils.isHeadlessServer() or not M.getControlKey(package, player)
        or ADS_Canisters.getHeldByPlayer(package) ~= nil or not canSeePackage(package, player) then return false end
    local model = package.adsHeaterDelivery.model
    local hit = getWallProbe(model)
    if hit == nil then return false end
    local px, py, pz = getPackageCenter(package)
    active = {package = package, model = model, hit = hit, px = px, py = py, pz = pz, lastCheck = g_time}
    if not canContinue(player) or not updateSpot(player) then
        M.cancel()
        return false
    end
    return true
end

function M.update()
    if active == nil then return end
    local player = g_localPlayer
    if not canContinue(player) then
        M.cancel()
        return
    end
    if g_time - active.lastCheck >= ADS_Config.HEATER_DELIVERY.PREVIEW_INTERVAL_MS then
        active.lastCheck = g_time
        if not updateSpot(player) then
            M.cancel()
            return
        end
    end
    local text = active.allowed and active.package:getFullName() or g_i18n:getText(BLOCKED_KEY)
    ADS_Hud.showHandActionContext(text, M.ICON, InputAction.ACTIVATE_HANDTOOL,
        g_i18n:getText(M.ACTION))
end

function M.confirm()
    if active == nil then return false end
    local player = g_localPlayer
    if not canContinue(player) then
        M.cancel()
        return false
    end
    if not updateSpot(player) or not active.allowed then
        M.showDenied()
        return false
    end
    local package, x, y, z, yaw = active.package, active.x, active.y, active.z, active.yaw
    M.cancel()
    if g_server ~= nil then
        if not M.installServer(package, player, x, y, z, yaw) then
            M.showDenied()
            return false
        end
    else
        ADS_HeaterDeliveryEvent.sendRequest(package, x, y, z, yaw)
    end
    return true
end

function M.reset()
    M.cancel()
    deleteGhost()
    settings, pending, packing = {}, {}, {}
end

-- ==========================================================
--                     VEHICLE SPECIALIZATION
-- ==========================================================

function M.prerequisitesPresent()
    return true
end

function M.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_HeaterDelivery")
    schema:register(XMLValueType.STRING, XML_MODEL, "Wall heater model carried in this package")
    schema:register(XMLValueType.NODE_INDEX, XML_MOUNT, "Unpack and mount control")
    schema:setXMLSpecializationType()
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", M)
end

function M:onLoad()
    local model = self.xmlFile:getValue(XML_MODEL)
    local node = self.xmlFile:getValue(XML_MOUNT, nil, self.components, self.i3dMappings)
    if BOUNDS[model] ~= nil and node ~= nil and node ~= 0 then
        self.adsHeaterDelivery = {model = model, node = node}
    else
        Logging.xmlWarning(self.xmlFile, "Invalid wall heater model or mount point for '%s'", tostring(model))
    end
end

function M:onDelete()
    if active and active.package == self then M.cancel() end
    self.adsHeaterDelivery = nil
end

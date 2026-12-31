-- ==========================================================
--                  WASTE OIL GENERATOR DELIVERY
-- A pallet on the ground can be unpacked with an impact wrench. The preview
-- checks the same footprint and farm boundaries as the server. Both directions
-- reserve the original during the native load, repeat the access and site
-- checks, and transfer ownership, paint, value, age and fuel before registration.
-- Stored oil contributes to the packed vehicle's physical and reported mass.
-- ==========================================================

ADS_WasteOilDelivery = ADS_WasteOilDelivery or {}
local M = ADS_WasteOilDelivery

local ASSET_DIR = g_currentModDirectory .. "objects/wo8/"
local DELIVERY_FILE = ASSET_DIR .. "wo8_delivery.xml"
local STATION_FILE = ASSET_DIR .. "wo8.xml"
local GHOST_FILE = ASSET_DIR .. "wo8_ghost.i3d"
local XML_MOUNT = "vehicle.wasteOilDelivery#mountPoint"
local XML_PAINT = "vehicle.wasteOilDelivery#paintNode"
local SAVE_FUEL = "." .. g_currentModName .. ".adsWasteOilDelivery#liters"
local BLOCKED = "ads_wo8_delivery_blocked"
local STATION = {width = 2.26, length = 1.28, height = 1.96}
local PALLET = {width = 2.28, length = 1.22, height = 2.04}
local FLOOR_SAMPLES = {{0, 0}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}}
local FLOOR_SEARCH_M = 0.35
local FLOOR_GAP_M = 0.015
local PALLET_CONTACT_M = 0.13
local PALLET_DECK_M = 0.165
local REQUEST_ID_MAX = 65535

M.INSTALL = "ads_wo8_delivery_install"
M.ACTION = "ads_wo8_delivery_confirm"
M.CANCEL = "ads_wo8_delivery_cancel"
M.PACK = "ads_wo8_delivery_pack"
M.ICON = "images/icons/service/radial/installComponent.dds"
M.packages = {}

local pending = {}
local active, awaiting, ghost, ghostRequest
local nextRequestId = 0

local function config()
    return ADS_Config.WASTE_OIL_GENERATOR.DELIVERY
end

local function clampOil(liters)
    return math.max(0, math.min(ADS_Config.WASTE_OIL_GENERATOR.CAPACITY_L, liters))
end

local function setPackageOil(package, liters)
    package.adsWasteOilDelivery.liters = clampOil(liters)
    package:updateMass()

    -- Vehicle:updateMass only applies physics on the server for differences
    -- over 20 kg. Apply the computed mass before using the package on either peer.
    local component = package.components[1]
    if component.isDynamic and component.lastMass ~= component.mass then
        setMass(component.node, component.mass)
        component.lastMass = component.mass
    end
end

local function isLive(object)
    return object ~= nil and not object.isDeleted and not object.isDeleting and not object.markedForDeletion
        and object.rootNode ~= nil and object.rootNode ~= 0
end

local function isFinite(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function canOperate(player, item)
    return isLive(item) and item:getIsSynchronized() and isLive(player) and player.farmId ~= nil
        and player.farmId > 0 and item:getOwnerFarmId() == player.farmId and not player:getIsInVehicle()
        and not player:getAreHandsHoldingObject() and ADS_PlayerWorkshop.isImpactWrench(player:getHeldHandTool())
end

local function inReach(item, player, node)
    if node == nil or node == 0 then return false end
    local x, y, z = localToWorld(player.rootNode, 0, 0.75, 0)
    local nx, ny, nz = getWorldTranslation(node)
    return (x - nx)^2 + (y - ny)^2 + (z - nz)^2 <= config().REACH_M^2
end

local function canUsePackage(package, player, request)
    local state = package and package.adsWasteOilDelivery
    if not state or (pending[package] ~= nil and pending[package] ~= request) or not canOperate(player, package)
        or not package.isAddedToPhysics or package.propertyState ~= VehiclePropertyState.OWNED
        or not inReach(package, player, state.node) then return false end
    if package.tensionMountObject ~= nil then return false, "ads_wo8_unstrap" end
    if package.dynamicMountObject ~= nil
        or (package.dynamicMountType ~= nil and package.dynamicMountType ~= MountableObject.MOUNT_TYPE_NONE)
        or (package.getDynamicMountObject ~= nil and package:getDynamicMountObject() ~= nil)
        or math.abs(package:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD then
        return false, "ads_wo8_lower"
    end
    return true
end

local function hasPermission(player, connection, packing)
    local permission = packing and (Farm.PERMISSION.SELL_PLACEABLE or "sellPlaceable")
        or (Farm.PERMISSION.BUY_PLACEABLE or "buyPlaceable")
    return g_currentMission:getHasPlayerPermission(permission, connection, player.farmId)
end

local function isOperator(player, connection)
    if not isLive(player) then return false end
    local players = g_currentMission.playerSystem
    return players:getPlayerByRootNode(player.rootNode) == player
        and (connection == nil or players:getPlayerByConnection(connection) == player)
end

-- ==========================================================
--                     GROUND AND CLEARANCE
-- ==========================================================

local function isOwnNode(node, root)
    while node ~= nil and node ~= 0 do
        if node == root then return true end
        node = getParent(node)
    end
    return false
end

local function onFloorHit(probe, node, _, y, _, _, _, ny)
    if node ~= 0 and ny ~= nil and ny > 0.90 and not getHasTrigger(node) and not isOwnNode(node, probe.ignore) then
        probe.y = math.max(probe.y, y)
    end
    return true
end

local floor = {callback = onFloorHit}
local function getFloor(x, z, referenceY, source, checkLand, farmId, yaw, size)
    local lo, hi = math.huge, -math.huge
    local sin, cos = math.sin(yaw), math.cos(yaw)
    local halfX, halfZ = size.width * 0.5, size.length * 0.5
    floor.ignore = source.rootNode
    for _, sample in ipairs(FLOOR_SAMPLES) do
        local dx, dz = sample[1] * halfX, sample[2] * halfZ
        local sx, sz = x + dx * cos + dz * sin, z - dx * sin + dz * cos
        if checkLand and g_farmlandManager:getOwnerIdAtWorldPosition(sx, sz) ~= farmId then return end
        local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, sx, 0, sz)
        floor.y = math.abs(referenceY - terrainY) <= FLOOR_SEARCH_M and terrainY or -math.huge
        raycastAll(sx, referenceY + FLOOR_SEARCH_M, sz, 0, -1, 0, FLOOR_SEARCH_M * 2,
            "callback", floor, CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + (CollisionFlag.ROAD or 0))
        if floor.y == -math.huge then return end
        lo, hi = math.min(lo, floor.y), math.max(hi, floor.y)
        if hi - lo > config().MAX_FLOOR_DELTA_M then return end
    end
    return hi
end

local function onOverlapHit(check, node)
    if node == 0 or getHasTrigger(node) or isOwnNode(node, check.ignore) then return true end
    check.blocked = true
    return false
end

local overlap = {callback = onOverlapHit}
local function isClear(source, x, y, z, yaw, width, length, height, mask)
    overlap.ignore, overlap.blocked = source.rootNode, false
    overlapBox(x, y + height * 0.5, z, 0, yaw, 0, width * 0.5, height * 0.5, length * 0.5,
        "callback", overlap, mask, true, true, true, true)
    return not overlap.blocked
end

local function getYaw(item)
    local dx, _, dz = localDirectionToWorld(item.rootNode, 0, 0, 1)
    return MathUtil.getYRotationFromDirection(dx, dz)
end

local function isOnGround(package)
    local x, y, z = getWorldTranslation(package.rootNode)
    local _, up = localDirectionToWorld(package.rootNode, 0, 1, 0)
    if up < 0.995 then return false end
    local yaw = getYaw(package)
    local ground = getFloor(x, z, y, package, false, nil, yaw, PALLET)
    -- Forks under an otherwise level and motionless pallet can have no dynamic joint.
    return ground ~= nil and math.abs(ground - y) <= PALLET_CONTACT_M
        and isClear(package, x, y - PALLET_CONTACT_M, z, yaw, PALLET.width, PALLET.length, PALLET_CONTACT_M + PALLET_DECK_M,
            CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT)
end

local function overlapsOnAxes(dx, dz, yaw, size, otherYaw, otherSize)
    local sin, cos = math.sin(yaw), math.cos(yaw)
    local sinDiff, cosDiff = math.abs(math.sin(otherYaw - yaw)), math.abs(math.cos(otherYaw - yaw))
    return 2 * math.abs(dx * cos - dz * sin) < size.width + otherSize.width * cosDiff + otherSize.length * sinDiff
        and 2 * math.abs(dx * sin + dz * cos) < size.length + otherSize.width * sinDiff + otherSize.length * cosDiff
end

local function checkSpot(source, player, x, z, yaw, size, request)
    local sx, sy, sz = getWorldTranslation(source.rootNode)
    local px, py, pz = getWorldTranslation(player.rootNode)
    local cfg = config()
    if (x - sx)^2 + (z - sz)^2 > cfg.PACKAGE_RADIUS_M^2 then return end
    local floorY = getFloor(x, z, sy, source, true, player.farmId, yaw, size)
    if floorY == nil or (x - px)^2 + (floorY - py)^2 + (z - pz)^2 > cfg.PLACEMENT_REACH_M^2 then return end
    local y = floorY + FLOOR_GAP_M
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        + CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.TREE + (CollisionFlag.PLAYER or 0)
        + (CollisionFlag.ROAD or 0)
    if not isClear(source, x, y, z, yaw, size.width, size.length, size.height, mask)
        or not ADS_WallMount.canSeePosition(source, player, x, y + 0.5, z) then return end
    -- Pending loads have yet to add physics. Their short-lived reservation
    -- prevents two jobs from both using the same area, without blocking a
    -- neighbouring placement when both rotated footprints fit.
    for _, other in pairs(pending) do
        if other ~= request and y < other.y + other.size.height and other.y < y + size.height then
            local dx, dz = x - other.x, z - other.z
            if overlapsOnAxes(dx, dz, yaw, size, other.yaw, other.size)
                and overlapsOnAxes(dx, dz, other.yaw, other.size, yaw, size) then return end
        end
    end
    return y
end

-- ==========================================================
--                      SERVER TRANSACTION
-- ==========================================================

local function getPackNode(item, player, request, showBlocked)
    if not canOperate(player, item) or item.propertyState ~= PlaceablePropertyState.OWNED
        or (pending[item] ~= nil and pending[item] ~= request) then return end
    local state = ADS_WasteOilGenerator.getState(item)
    if not state or not inReach(item, player, state.mountNode) then return end
    local allowed, reason = ADS_WasteOilGenerator.canPack(item, request ~= nil)
    if allowed or (showBlocked and reason) then return state.mountNode, reason end
end

local function validate(request)
    local item, player, packing = request.source, request.player, request.packing
    if not isOperator(player, request.connection) or player.farmId ~= request.farmId
        or player:getHeldHandTool() ~= request.tool or not hasPermission(player, request.connection, packing) then return end
    local x, y, z = getWorldTranslation(item.rootNode)
    if (x - request.sx)^2 + (y - request.sy)^2 + (z - request.sz)^2 > ADS_Config.INSTALLATION_BOX.PACKAGE_MOVE_M^2
        or math.cos(getYaw(item) - request.sourceYaw) < 0.995 then return end
    local node
    if packing then
        node = getPackNode(item, player, request)
        if item:getSellAction() ~= Placeable.SELL_AND_DELETE then return end
    else
        if not canUsePackage(item, player, request) or not isOnGround(item) then return end
        node = item.adsWasteOilDelivery.node
    end
    if node == nil or not ADS_WallMount.canSeeControl(item, player, node) then return end
    local ground = checkSpot(item, player, request.x, request.z, request.yaw, request.size, request)
    if ground ~= nil and math.abs(ground - request.y) <= config().MAX_FLOOR_DELTA_M then return ground end
end

local function deleteStaged(object)
    if g_currentMission ~= nil and object ~= nil and not object.markedForDeletion and not object.isDeleted then
        object:delete()
    end
end

local function complete(request, succeeded)
    pending[request.source] = nil
    if request.sourceState ~= nil then
        request.sourceState.busy = nil
        -- Successful packing removes the station. Only a rollback needs an unlock update.
        if not succeeded and isLive(request.source) then request.source:raiseDirtyFlags(request.sourceState.flag) end
    end
    if g_currentMission == nil or g_currentMission.isExitingGame then return end
    if request.connection ~= nil then
        if g_currentMission.playerSystem:getPlayerByConnection(request.connection) == request.player then
            ADS_WasteOilDeliveryEvent.sendResult(request.connection, request.id, succeeded)
        end
    elseif request.player == g_localPlayer then
        M.onResult(request.id, succeeded)
    end
end

local function isCurrent(request)
    return pending[request.source] == request and g_currentMission == request.mission and not request.mission.isExitingGame
end

local function onStationLoaded(_, station, loadingState, request)
    local current = isCurrent(request)
    if current and loadingState == PlaceableLoadingState.OK and isLive(station) and isLive(request.source)
        and station:getOwnerFarmId() == request.farmId then
        local state = ADS_WasteOilGenerator.getState(station)
        local y = state ~= nil and validate(request)
        if y then
            local package = request.source
            station:setPose(request.x, y, request.z, 0, request.yaw, 0)
            station.price, station.age = package:getPrice(), package.age
            state.liters = package.adsWasteOilDelivery.liters
            -- Pallet installation bypasses the construction brush and its terrain deformation.
            -- ClearAreas also runs during finalization, so hide this station's footprint for that call.
            local clear = station.spec_clearAreas
            local areas = clear and clear.areas
            if clear then clear.areas = {} end
            station:finalizePlacement()
            if clear then clear.areas = areas end
            station:register()
            package.isVehicleSaved = false
            package:delete()
            complete(request, true)
            return
        end
    end
    deleteStaged(station)
    if current then complete(request, false) end
end

local function onPackageLoaded(_, vehicles, loadingState, request)
    local package = vehicles and vehicles[1]
    local current = isCurrent(request)
    if current and loadingState == VehicleLoadingState.OK and isLive(package) and isLive(request.source)
        and #vehicles == 1 and package.adsWasteOilDelivery ~= nil and package:getOwnerFarmId() == request.farmId then
        local y = validate(request)
        if y ~= nil then
            local station = request.source
            package:setAbsolutePosition(request.x, y, request.z, 0, request.yaw, 0)
            package.price, package.age = station:getPrice(), station.age
            setPackageOil(package, request.sourceState.liters)
            package.isVehicleSaved = true
            package:addToPhysics()
            package:register()
            station:delete(true)
            complete(request, true)
            return
        end
    end
    for _, vehicle in ipairs(vehicles or {}) do deleteStaged(vehicle) end
    if current then complete(request, false) end
end

function M.requestServer(source, player, connection, id, packing, x, y, z, yaw)
    if g_server == nil or g_currentMission == nil or g_currentMission.isExitingGame
        or not isLive(source) or not source.isServer or not isOperator(player, connection) then return false end
    local existing = pending[source]
    if existing ~= nil then
        return existing.player == player and existing.connection == connection and existing.id == id
    end
    for _, request in pairs(pending) do
        if request.player == player then return false end
    end
    if packing then
        if not getPackNode(source, player) or not source:canBeSold() then return false end
    elseif not canUsePackage(source, player) then
        return false
    end
    local sx, sy, sz = getWorldTranslation(source.rootNode)
    local sourceYaw = getYaw(source)
    if packing then
        x, y, z, yaw = sx, sy, sz, sourceYaw
    elseif not isFinite(x) or not isFinite(y) or not isFinite(z) or not isFinite(yaw) or math.abs(yaw) > 2 * math.pi then
        return false
    end
    local request = {mission = g_currentMission, source = source, player = player, connection = connection,
        id = id, packing = packing, farmId = player.farmId, tool = player:getHeldHandTool(),
        x = x, y = y, z = z, yaw = yaw, sx = sx, sy = sy, sz = sz, sourceYaw = sourceYaw,
        size = packing and PALLET or STATION}
    local ground = validate(request)
    if ground == nil then return false end
    request.y = ground
    local storeItem = g_storeManager:getItemByXMLFilename(packing and DELIVERY_FILE or STATION_FILE)
    if storeItem == nil then return false end
    local data = packing and VehicleLoadingData.new() or PlaceableLoadingData.new()
    data:setStoreItem(storeItem)
    local from, to = "baseColor", "color"
    if packing then from, to = to, from end
    if not ADS_WallMount.copyPaint(source, storeItem, data, from, to) then return false end
    data:setOwnerFarmId(request.farmId)
    data:setPosition(x, ground, z)
    data:setRotation(0, yaw, 0)
    data:setIsRegistered(false)
    if packing then
        data:setIgnoreShopOffset(true)
        -- During staging the pallet overlaps the still-installed station.
        data:setAddToPhysics(false)
        data:setIsSaved(false)
        request.sourceState = ADS_WasteOilGenerator.getState(source)
        request.sourceState.busy = true
        source:raiseDirtyFlags(request.sourceState.flag)
    end
    pending[source] = request
    data:load(packing and onPackageLoaded or onStationLoaded, nil, request)
    return true
end

-- ==========================================================
--                        GROUND PREVIEW
-- ==========================================================

function M.isActive()
    return active ~= nil
end

function M.isBusy()
    return awaiting ~= nil
end

function M.getControlKey(package, player, showBlocked)
    if active or awaiting then return end
    local allowed, reason = canUsePackage(package, player)
    if not (allowed or (showBlocked and reason)) or not hasPermission(player, nil, false) then return end
    return M.INSTALL, reason
end

-- Probe the floor only for a nearby HUD marker. Start and server validation always recheck live physics.
function M.getGroundBlock(package)
    local state = package.adsWasteOilDelivery
    if not state.nextGroundCheck or g_time >= state.nextGroundCheck then
        state.nextGroundCheck = g_time + config().PREVIEW_INTERVAL_MS
        state.onGround = isOnGround(package)
    end
    if not state.onGround then return "ads_wo8_lower" end
end

function M.getDismantleNode(item, player, showBlocked)
    if active == nil and awaiting == nil and isLive(player) and hasPermission(player, nil, true) then
        return getPackNode(item, player, nil, showBlocked)
    end
end

function M.cancel()
    active = nil
    if ghost ~= nil then setVisibility(ghost, false) end
end

local function showDenied()
    if g_currentMission == nil or g_localPlayer == nil or ADS_Utils.isHeadlessServer() then return end
    g_currentMission:showBlinkingWarning(g_i18n:getText(BLOCKED), 2000)
    ADS_ServicePointHud.playDenied()
end

function M.onResult(id, succeeded)
    if awaiting == nil or awaiting.id ~= id then return end
    awaiting = nil
    if not succeeded then showDenied() end
end

local function sendRequest(source, packing, x, y, z, yaw)
    nextRequestId = (nextRequestId + 1) % (REQUEST_ID_MAX + 1)
    awaiting = {id = nextRequestId}
    if g_server == nil then
        ADS_WasteOilDeliveryEvent.sendRequest(nextRequestId, packing, source, x, y, z, yaw)
    elseif not M.requestServer(source, g_localPlayer, nil, nextRequestId, packing, x, y, z, yaw) then
        M.onResult(nextRequestId, false)
        return false
    end
    return true
end

function M.requestDismantle(item, player)
    if player ~= g_localPlayer or not M.getDismantleNode(item, player) then return false end
    return sendRequest(item, true)
end

local function canContinue(player)
    local package = active.package
    if not canUsePackage(package, player) or not hasPermission(player, nil, false)
        or g_gui:getIsGuiVisible() or player.targeter == nil then return false end
    local x, y, z = getWorldTranslation(package.rootNode)
    return (x - active.px)^2 + (y - active.py)^2 + (z - active.pz)^2 <= ADS_Config.INSTALLATION_BOX.PACKAGE_MOVE_M^2
        and math.cos(getYaw(package) - active.packageYaw) >= 0.995
end

local function updateSpot(player)
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then return false end
    local reach = config().PLACEMENT_REACH_M
    local distance = reach
    if dy < -0.001 then distance = math.min(reach, math.max(0, (active.py - y) / dy)) end
    local sx, sz = x + dx * distance, z + dz * distance
    local yaw = MathUtil.getYRotationFromDirection(-dx, -dz)
    local floorY = checkSpot(active.package, player, sx, sz, yaw, STATION)
    active.x, active.y, active.z, active.yaw, active.allowed = sx, floorY or active.py, sz, yaw, floorY ~= nil
    if ghost == nil then
        local node, i3dRequest = g_i3DManager:loadSharedI3DFile(GHOST_FILE, false, false)
        if node == nil or node == 0 then return false end
        link(getRootNode(), node)
        ghost, ghostRequest = node, i3dRequest
    end
    setWorldTranslation(ghost, active.x, active.y, active.z)
    setRotation(ghost, 0, active.yaw, 0)
    setVisibility(getChildAt(ghost, 0), active.allowed)
    setVisibility(getChildAt(ghost, 1), not active.allowed)
    setVisibility(ghost, true)
    return true
end

function M.start(package)
    local player = g_localPlayer
    if ADS_Utils.isHeadlessServer() or not M.getControlKey(package, player) then return false end
    if not isOnGround(package) or not ADS_WallMount.canSeeControl(package, player, package.adsWasteOilDelivery.node) then
        showDenied()
        return false
    end
    local x, y, z = getWorldTranslation(package.rootNode)
    active = {package = package, px = x, py = y, pz = z, packageYaw = getYaw(package), lastCheck = g_time}
    if canContinue(player) and updateSpot(player) then return true end
    M.cancel()
    return false
end

function M.update()
    if active == nil then return end
    local player = g_localPlayer
    if not canContinue(player) then
        M.cancel()
        return
    end
    if g_time - active.lastCheck >= config().PREVIEW_INTERVAL_MS then
        active.lastCheck = g_time
        if not updateSpot(player) then
            M.cancel()
            return
        end
    end
    local text = active.allowed and active.package:getFullName() or g_i18n:getText(BLOCKED)
    ADS_Hud.showHandActionContext(text, M.ICON, InputAction.ACTIVATE_HANDTOOL, g_i18n:getText(M.ACTION))
end

function M.confirm()
    if active == nil then return false end
    if not canContinue(g_localPlayer) then
        M.cancel()
        return false
    end
    if not updateSpot(g_localPlayer) or not active.allowed then
        showDenied()
        return false
    end
    local placement = active
    M.cancel()
    return sendRequest(placement.package, false, placement.x, placement.y, placement.z, placement.yaw)
end

function M.reset()
    M.cancel()
    if ghost ~= nil then
        delete(ghost)
        g_i3DManager:releaseSharedI3DFile(ghostRequest)
        ghost, ghostRequest = nil, nil
    end
    for _, request in pairs(pending) do
        if request.sourceState ~= nil then request.sourceState.busy = nil end
    end
    pending, awaiting, M.packages = {}, nil, {}
end

-- ==========================================================
--                    VEHICLE SPECIALIZATION
-- ==========================================================

function M.prerequisitesPresent()
    return true
end

function M.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_WasteOilDelivery")
    schema:register(XMLValueType.NODE_INDEX, XML_MOUNT, "Unpack and mount control")
    schema:register(XMLValueType.NODE_INDEX, XML_PAINT, "Paintable WO-8 housing")
    schema:setXMLSpecializationType()
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, "vehicles.vehicle(?)" .. SAVE_FUEL, "Stored waste oil in litres")
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onDelete", "saveToXMLFile", "onWriteStream", "onReadStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsInUse", M.getIsInUse)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeSold", M.getCanBeSold)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAdditionalComponentMass", M.getAdditionalComponentMass)
end

function M:getIsInUse(superFunc, connection)
    return pending[self] ~= nil or superFunc(self, connection)
end

function M:getCanBeSold(superFunc)
    return pending[self] == nil and superFunc(self)
end

function M:getAdditionalComponentMass(superFunc, component)
    local mass = superFunc(self, component)
    local state = self.adsWasteOilDelivery
    if state == nil or state.liters <= 0 or component ~= self.components[1] then return mass end

    local fillType = g_fillTypeManager:getFillTypeByName("ADS_USED_OIL")
    -- Both the component mass and the fill type's massPerLiter use tonnes.
    return mass + (fillType ~= nil and state.liters * fillType.massPerLiter or 0)
end

function M:onLoad()
    -- The converter keeps the material name but leaves the vehicle paint slot empty.
    if self.isClient and not ADS_Utils.isHeadlessServer() then
        local body = self.xmlFile:getValue(XML_PAINT, nil, self.components, self.i3dMappings)
        if body and body ~= 0 then setMaterialSlotName(body, 0, "ads_wo8") end
    end
    local node = self.xmlFile:getValue(XML_MOUNT, nil, self.components, self.i3dMappings)
    if node == nil or node == 0 then
        Logging.xmlWarning(self.xmlFile, "Invalid WO-8 delivery mount point")
        return
    end
    self.adsWasteOilDelivery = {node = node, liters = 0}
    M.packages[self] = true
end

function M:onPostLoad(savegame)
    if self.adsWasteOilDelivery ~= nil and savegame ~= nil then
        setPackageOil(self, tonumber(savegame.xmlFile:getValue(savegame.key .. SAVE_FUEL, "0")) or 0)
    end
end

function M:saveToXMLFile(xmlFile, key)
    local state = self.adsWasteOilDelivery
    if state ~= nil then xmlFile:setValue(key .. "#liters", string.format("%.17g", state.liters)) end
end

function M:onWriteStream(streamId, connection)
    if not connection:getIsServer() then
        streamWriteFloat32(streamId, self.adsWasteOilDelivery and self.adsWasteOilDelivery.liters or 0)
    end
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then return end
    local liters = streamReadFloat32(streamId)
    if self.adsWasteOilDelivery ~= nil then setPackageOil(self, liters) end
end

function M:onDelete()
    if active ~= nil and active.package == self then M.cancel() end
    M.packages[self] = nil
    self.adsWasteOilDelivery = nil
end

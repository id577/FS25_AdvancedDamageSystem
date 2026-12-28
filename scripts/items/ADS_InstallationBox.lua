-- Instruments and outlets are native carryable purchases. The selected
-- configuration travels with the box through saves and replication.
-- Instruments keep their shop color when mounted.
-- The wrench reveals the preview control. Confirming fixes the ghost in
-- place while ADS_WallMount times the work and reserves the paid carton.
-- Installation exchanges it for the original placeable without a second
-- purchase. Clients submit a target, never a variant, price or farm.
-- Recheck access, carton visibility and placement at commit time too.
-- Repacking uses the same model mapping and requires every outlet socket
-- to be free. The native carton retains the installed design or paint.
ADS_InstallationBox = ADS_InstallationBox or {}
ADS_ThermometerBox = ADS_InstallationBox
local M = ADS_InstallationBox
local DIRECTORY = g_currentModDirectory .. "objects/"
local METERS = {
    t10 = {halfWidth = 0.036, halfHeight = 0.155, depth = 0.035, control = "column"},
    t20m = {halfWidth = 0.0925, halfHeight = 0.0875, depth = 0.034, control = "reset"},
    em100 = {
        halfWidth = 0.155, halfHeight = 0.225, depth = 0.161,
        folder = "electricityMeter", specialization = "adsElectricityMeter", l10nPrefix = "ads_em100",
        control = "resetButton",
        icon = "images/icons/service/portableEquipment/em100Mount.dds",
        -- The door swings 120 degrees about its left edge. Keep its swept
        -- volume clear, including the space to the left of the cabinet.
        door = {halfWidth = 0.2375, halfHeight = 0.20, halfDepth = 0.158, centerX = -0.0775, centerZ = 0.305}
    }
}
local WALL_GAP_M = 0.003
M.ICON = "images/icons/service/radial/installComponent.dds"
local SOCKET_COUNTS = {1, 3, 5}
local PRODUCTS_BY_MODEL, PRODUCTS_BY_FILE = {}, {}
local active

local function pathKey(filename)
    return (filename:lower():gsub("\\", "/"))
end

local function addProduct(path, boxPath, product)
    product.path, product.boxFilename = path, boxPath .. "Box.xml"
    PRODUCTS_BY_FILE[pathKey(path .. ".xml")] = product
    return product
end

for model, meter in pairs(METERS) do
    local path = DIRECTORY .. (meter.folder or "thermometers") .. "/" .. model
    PRODUCTS_BY_MODEL[model] = addProduct(path, path, {meter = meter})
end

for _, model in ipairs({"wallOutlet", "powerPost"}) do
    local products = {}
    local path = DIRECTORY .. "powerOutlets/" .. model
    for design, count in ipairs(SOCKET_COUNTS) do
        local productPath = path .. (count == 1 and "" or count)
        products[design] = addProduct(productPath, path, {design = design, count = count, post = model == "powerPost"})
    end
    PRODUCTS_BY_MODEL[model] = products
end

local function matchesProduct(product, item)
    if product.meter then return item[product.meter.specialization or "adsThermometer"] ~= nil end
    local outlet = item.adsPowerOutlet
    return outlet ~= nil and (item.adsWallMount == nil) == product.post
        and (outlet.sockets and #outlet.sockets or 1) == product.count
end

-- ==========================================================
--                       BOX LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_InstallationBox")
    schema:register(XMLValueType.STRING, "vehicle.installationBox#model", "Packed instrument or outlet family")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.installationBox#mountPoint", "Unpack and mount control")
    schema:setXMLSpecializationType()
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", M)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsInUse", M.getIsInUse)
end

function M:onLoad()
    local model = self.xmlFile:getValue("vehicle.installationBox#model")
    local node = self.xmlFile:getValue("vehicle.installationBox#mountPoint", nil, self.components, self.i3dMappings)
    if node == nil or node == 0 then return end
    local product = PRODUCTS_BY_MODEL[model]
    if product == nil then return end
    if product.meter == nil then
        product = product[self.configurations.design or 1]
        if product == nil then return end
    end
    local state = {node = node, product = product, path = product.path, meter = product.meter,
        design = product.design, count = product.count, post = product.post}
    if product.meter then
        local meter = product.meter
        local key = meter.l10nPrefix or "ads_thermometer"
        state.action, state.aim, state.cancel = key .. "_mount", key .. "_aim", key .. "_cancel"
        state.icon = meter.icon
    else
        state.action = state.post and "ads_outlet_mount_post" or "ads_outlet_mount_wall"
        state.aim = state.post and "ads_outlet_aim_post" or "ads_outlet_aim_wall"
        state.cancel = "ads_outlet_cancel"
    end
    self.adsInstallationBox = state
    ADS_WallMount.packages[self] = true
end

function M:getIsInUse(superFunc, connection)
    return (self.adsInstallationBox ~= nil and self.adsInstallationBox.pending ~= nil) or superFunc(self, connection)
end

function M:onDelete()
    ADS_WallMount.unregisterPackage(self)
    if active and active.box == self then M.cancel() end
    self.adsInstallationBox = nil
end

local function canUse(box, player, tutorial)
    local state = box and box.adsInstallationBox
    return state ~= nil and not box.isDeleted and not box.isDeleting and not box.markedForDeletion
        and box.isAddedToPhysics and box.propertyState == VehiclePropertyState.OWNED
        and (state.design == nil or state.design == (box.configurations.design or 1))
        and box.dynamicMountObject == nil and box.tensionMountObject == nil and box:getIsSynchronized()
        and (box.dynamicMountType == nil or box.dynamicMountType == MountableObject.MOUNT_TYPE_NONE)
        and (box.getDynamicMountObject == nil or box:getDynamicMountObject() == nil)
        and player ~= nil and player.farmId ~= nil and player.farmId ~= 0 and player.farmId == box:getOwnerFarmId()
        and ADS_PowerOutlet.isInReach(box, player, state.node, ADS_Config.INSTALLATION_BOX.REACH_M)
        and (tutorial or ADS_PlayerWorkshop.isImpactWrench(player:getHeldHandTool())) and not player:getAreHandsHoldingObject()
        and ADS_PowerOutlet.getHeldOutlet(player) == nil and ADS_MainsCord.getHeld(player) == nil
        and math.abs(box:getLastSpeed()) <= ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.MAX_SPEED_KMH
end

local function canBuild(player, connection)
    return g_currentMission:getHasPlayerPermission(Farm.PERMISSION.BUY_PLACEABLE or "buyPlaceable", connection, player.farmId)
end

function M.getControlKey(box, player)
    if not active and canUse(box, player) and not box.adsInstallationBox.pending and canBuild(player) then
        return box.adsInstallationBox.action
    end
end

function M.getTutorialControlNode(box, player)
    if not active and canUse(box, player, true) and not box.adsInstallationBox.pending and canBuild(player)
        and not ADS_Canisters.getHeldByPlayer(box)
        and ADS_WallMount.canSeePackage(box, player, ADS_WallMount.getInstallationEyeHeight(player)) then
        return box.adsInstallationBox.node
    end
end

function M.showDenied(noPermission)
    if not g_currentMission or g_currentMission.isExitingGame or ADS_Utils.isHeadlessServer() or not g_localPlayer then return end
    ADS_WallMount.stopInstallation(M)
    local key = noPermission and "ads_installation_box_permission" or "ads_installation_box_blocked"
    g_currentMission:showBlinkingWarning(g_i18n:getText(key), 2500)
    ADS_ServicePointHud.playDenied()
end

local function aim(hit, box, player, x, y, z, dx, dy, dz)
    local state = box.adsInstallationBox
    local reach = ADS_Config.INSTALLATION_BOX.REACH_M
    if state.meter then
        local meter = state.meter
        if not ADS_WallMount.aimHandMount(hit, box:getOwnerFarmId(), x, y, z, dx, dy, dz, reach,
            meter.halfWidth, meter.halfHeight) then return false end
        -- A narrow instrument can sit entirely between the five support rays.
        local halfDepth = (meter.depth - WALL_GAP_M) * 0.5
        if not ADS_WallMount.isSpaceFree(hit, meter.halfWidth, meter.halfHeight, halfDepth, 0,
            WALL_GAP_M + halfDepth) then return false end
        local door = meter.door
        if door ~= nil and not ADS_WallMount.isSpaceFree(hit, door.halfWidth, door.halfHeight, door.halfDepth, 0,
            door.centerZ, door.centerX) then return false end
    elseif not ADS_PowerOutlet.aimInstallation(hit, state, player, x, y, z, dx, dy, dz, reach) then
        return false
    end
    local bx, by, bz = getWorldTranslation(box.rootNode)
    return (hit.x - bx)^2 + (hit.y - by)^2 + (hit.z - bz)^2 <= reach^2
end

-- ==========================================================
--                    CLIENT PREVIEW
-- ==========================================================

function M.isActive()
    return active ~= nil and not active.confirmed
end

function M.cancel()
    if active == nil then return end
    delete(active.ghost)
    g_i3DManager:releaseSharedI3DFile(active.request)
    active = nil
    M.ACTION, M.CANCEL = nil, nil
end

local function updateAim(force)
    local player = g_localPlayer
    local box = active.box
    if not canUse(box, player) or box.adsInstallationBox.pending or g_gui:getIsGuiVisible() or player.targeter == nil then
        M.cancel()
        return false
    end
    -- Check the carton separately from the wall the player is looking at.
    -- A door can close behind the player after the initial HUD interaction.
    if force or g_time >= active.nextSight then
        local allowed = canBuild(player)
        if not allowed or not ADS_WallMount.canSeePackage(box, player, ADS_WallMount.getInstallationEyeHeight(player)) then
            M.cancel()
            M.showDenied(not allowed)
            return false
        end
        active.nextSight = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
    end
    -- Floor support and door clearance use several physics queries. Keep
    -- those previews on a short cadence and always recheck on click.
    if active.nextProbe ~= nil then
        if not force and g_time < active.nextProbe then return true end
        active.nextProbe = g_time + ADS_Config.INSTALLATION_BOX.PREVIEW_INTERVAL_MS
    end
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    local hit = active.hit
    hit.node = nil
    active.allowed = x ~= nil and aim(hit, active.box, player, x, y, z, dx, dy, dz)
    local ghost = active.ghost
    setVisibility(ghost, hit.node ~= nil)
    if hit.node then
        setWorldTranslation(ghost, hit.px, hit.py, hit.pz)
        setWorldRotation(ghost, 0, hit.yaw, 0)
        setVisibility(getChildAt(ghost, 0), active.allowed)
        setVisibility(getChildAt(ghost, 1), not active.allowed)
    end
    return true
end

function M.start(box)
    if active or ADS_Utils.isHeadlessServer() or not M.getControlKey(box, g_localPlayer)
        or ADS_Canisters.getHeldByPlayer(box) ~= nil then return false end
    local state = box.adsInstallationBox
    local path = state.path .. "Ghost.i3d"
    local root, request = g_i3DManager:loadSharedI3DFile(path, false, false)
    if root == nil or root == 0 then return false end
    link(getRootNode(), root)
    M.ACTION, M.CANCEL = state.action, state.cancel
    active = {box = box, ghost = root, request = request, hit = {}, hint = state.aim, nextSight = g_time}
    if state.count or (state.meter and state.meter.door) then active.nextProbe = g_time end
    return updateAim(true)
end

function M.updatePlacement()
    -- Only an active preview tracks the player's crosshair each frame.
    if not M.isActive() or not updateAim() then return end
    local text = active.allowed and active.box:getFullName() or g_i18n:getText(active.hint)
    ADS_Hud.showHandActionContext(text, active.box.adsInstallationBox.icon or M.ICON,
        InputAction.ACTIVATE_HANDTOOL, g_i18n:getText(M.ACTION))
end

function M.confirm()
    if not M.isActive() or not updateAim(true) then return false end
    if not active.allowed then
        ADS_ServicePointHud.playDenied()
        return false
    end
    local box, hit = active.box, active.hit
    if not ADS_WallMount.awaitInstallation(box, M) then return false end
    active.confirmed = true
    return ADS_InstallationBoxEvent.request(box, g_localPlayer, hit.x, hit.y, hit.z)
end

-- ==========================================================
--                  SERVER BOX EXCHANGE
-- ==========================================================

-- Only a point on the surface comes from the client. Reconstruct the sight
-- line from the player, rejecting non-finite, distant and occluded points.
local function validate(order)
    local box, player = order.box, order.player
    local mission = g_currentMission
    if mission == nil or mission.isExitingGame or not canUse(box, player) or box:getOwnerFarmId() ~= order.farmId
        or mission.playerSystem:getPlayerByRootNode(player.rootNode) ~= player
        or (order.connection and mission.playerSystem:getPlayerByConnection(order.connection) ~= player)
        or ADS_Canisters.getHeldByPlayer(box) ~= nil then
        return false
    end
    if not canBuild(player, order.connection) then return false, true end
    local eyeHeight = ADS_WallMount.getInstallationEyeHeight(player)
    if not ADS_WallMount.canSeePackage(box, player, eyeHeight) then return false end
    local x, y, z = localToWorld(player.rootNode, 0, eyeHeight, 0)
    local dx, dy, dz = order.x - x, order.y - y, order.z - z
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if not (length > 0.01 and length <= ADS_Config.INSTALLATION_BOX.REACH_M) then return false end
    return aim(order.hit, box, player, x, y, z, dx / length, dy / length, dz / length)
        and math.abs(order.hit.distance - length) < 0.015
end

local function canContinue(order)
    local box, player = order.box, order.player
    if not canUse(box, player) then return false end
    local bx, by, bz = getWorldTranslation(box.rootNode)
    if (bx - order.bx)^2 + (by - order.by)^2 + (bz - order.bz)^2 > ADS_Config.INSTALLATION_BOX.PACKAGE_MOVE_M^2 then return false end
    local x, y, z = localToWorld(player.rootNode, 0, ADS_WallMount.getInstallationEyeHeight(player), 0)
    return (order.x - x)^2 + (order.y - y)^2 + (order.z - z)^2 <= ADS_Config.INSTALLATION_BOX.REACH_M^2
end

local function onMounted(_, item, loadingState, order)
    local box = order.box
    local state = box.adsInstallationBox
    local reserved = state ~= nil and state.pending == order and g_currentMission ~= nil and not g_currentMission.isExitingGame
    local cancelled = reserved and not ADS_WallMount.canContinueInstallation(order)
    local valid, noPermission
    if reserved and not cancelled and loadingState == PlaceableLoadingState.OK and item ~= nil and matchesProduct(state.product, item)
        and item:getOwnerFarmId() == order.farmId then
        valid, noPermission = validate(order)
    end
    if not valid then
        if item ~= nil and not item.isDeleted and not item.markedForDeletion then item:delete() end
        if reserved then
            ADS_WallMount.finishInstallation(order, cancelled and ADS_DismantleEvent.CANCELLED or nil)
            if not cancelled then ADS_InstallationBoxEvent.deny(order.player, order.connection, noPermission) end
        end
        return
    end
    local hit = order.hit
    item:setPose(hit.px, hit.py, hit.pz, 0, hit.yaw, 0)
    item.price = box.getPrice ~= nil and box:getPrice() or order.price
    item.age = box.age or item.age
    item:finalizePlacement()
    item:register()
    -- Vehicle:delete() queues removal. A save in the meantime must only
    -- include the registered placeable, never the spent carton as well.
    box.isVehicleSaved = false
    ADS_WallMount.finishInstallation(order, ADS_DismantleEvent.INSTALLED)
    box:delete()
end

function M.mountServer(box, player, connection, x, y, z)
    if g_server == nil or box == nil or not box.isServer or not box.adsInstallationBox
        or box.adsInstallationBox.pending then return false end
    local state = box.adsInstallationBox
    local order = {box = box, player = player, connection = connection, farmId = box:getOwnerFarmId(),
        x = x, y = y, z = z, hit = {}}
    local valid, noPermission = validate(order)
    if not valid then return false, noPermission end
    local item = g_storeManager:getItemByXMLFilename(state.path .. ".xml")
    if item == nil then return false end
    -- The store charged for the box. Load the installed model directly
    -- and delay its network registration until the exchange succeeds.
    order.price = item.price
    order.bx, order.by, order.bz = getWorldTranslation(box.rootNode)
    local data = PlaceableLoadingData.new()
    data:setStoreItem(item)
    ADS_WallMount.copyPaint(box, item, data)
    data:setOwnerFarmId(order.farmId)
    data:setIsRegistered(false)
    local hit = order.hit
    -- Posts face the installer at confirmation. Stepping sideways during
    -- wrench work must not rotate the post or its final clearance checks.
    if state.post then hit.fixedYaw = hit.yaw end
    data:setPosition(hit.px, hit.py, hit.pz)
    data:setRotation(0, hit.yaw, 0)
    return ADS_WallMount.startInstallation(order, data, canContinue, onMounted)
end

-- ==========================================================
--                         REPACKING
-- ==========================================================

local function getInstalledProduct(item)
    local filename = item and item.configFileName
    local product = filename and PRODUCTS_BY_FILE[pathKey(filename)]
    if product ~= nil and matchesProduct(product, item) then return product end
end

local function isFilename(filename, expected)
    return filename ~= nil and pathKey(filename) == pathKey(expected)
end

local function getSocket(item, index)
    local sockets = item.adsPowerOutlet.sockets
    return sockets ~= nil and sockets[index] or item
end

function M.getPackingInfo(item)
    local product = getInstalledProduct(item)
    if product == nil then return end
    local node
    local meter = product.meter
    if meter ~= nil then
        node = item[meter.specialization or "adsThermometer"][meter.control]
    else
        node = getSocket(item, (product.count + 1) / 2).adsPowerOutlet.node
    end
    if node == nil or node == 0 then node = item.rootNode end
    return product.boxFilename, node
end

function M.canPack(item)
    local product = getInstalledProduct(item)
    if product == nil then return false end
    for index = 1, product.count or 0 do
        if not ADS_PowerOutlet.isFree(getSocket(item, index)) then return false end
    end
    return true
end

function M.configurePackage(item, storeItem, data)
    local product = getInstalledProduct(item)
    if product == nil or not isFilename(storeItem.xmlFilename, product.boxFilename) then return false end
    if product.meter ~= nil then return ADS_WallMount.copyPaint(item, storeItem, data) == true end
    local design = product.design
    data:setConfigurations({design = design})
    data:setBoughtConfigurations({design = {[design] = true}})
    return true
end

function M.matchesPackage(item, box)
    local product = getInstalledProduct(item)
    local state = box and box.adsInstallationBox
    if product == nil or state == nil or product ~= state.product or not isFilename(box.configFileName, product.boxFilename) then
        return false
    end
    if product.design ~= nil then return product.design == (box.configurations.design or 1) end
    local sourceColor = item.configurations.color
    local packedColor = box.configurations.baseColor
    if sourceColor == nil or packedColor == nil then return false end
    local saveId = ConfigurationUtil.getSaveIdByConfigId(item.configFileName, "color", sourceColor)
    return saveId ~= nil and saveId == ConfigurationUtil.getSaveIdByConfigId(box.configFileName, "baseColor", packedColor)
end

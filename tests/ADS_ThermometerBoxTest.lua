-- Paid cartons use the native vehicle and placeable lifecycles. Exercise
-- both placement paths, including a delayed load and a remote request.
g_currentModDirectory, g_currentModName = "", "ADS_TEST"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/items/ADS_InstallationBox.lua")
local M = ADS_InstallationBox
VehiclePropertyState, PlaceableLoadingState = {OWNED = 1}, {OK = 1, ERROR = 2}
Farm = {PERMISSION = {BUY_PLACEABLE = "buyPlaceable"}}
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, VEHICLE = 8, DYNAMIC_OBJECT = 16, TREE = 32}
RigidBodyType, g_terrainNode = {STATIC = 2}, 1
bit32 = {btest = function(group, mask) return group == 2 and mask == 6 end}
MathUtil = {getYRotationFromDirection = math.atan2}
function getParent() return 0 end
function getHasTrigger() return false end
function getCollisionFilterGroup() return 2 end
function getRigidBodyType() return RigidBodyType.STATIC end
function getTerrainHeightAtWorldPos() return 0 end
function getWorldTranslation(node) return unpack(node) end
function localToWorld(node, x, y, z) return node[1] + x, node[2] + y, node[3] + z end
local wallZ, aimX, wallHalf, rays = 0, 0, 1, 0
local sightBlocked, meterX, sightChecks = false, nil, 0
local obstacle
g_time = 100
local function packageRay(target, callback)
    if not target.root then return false end
    sightChecks = sightChecks + 1
    target[callback](target, target.root)
    if sightBlocked then target[callback](target, 36) end
    return true
end
function overlapBox(x, y, z, rx, ry, rz, w, h, depth, callback, target, mask)
    assert(mask == 63 and depth > 0 and z - depth > 0.001 and z + depth >= 0.034)
    if meterX and math.abs(meterX - x) < w + 0.036 then target[callback](target, 37) end
    if obstacle and math.abs(obstacle.x - x) < w and math.abs(obstacle.y - y) < h
        and math.abs(obstacle.z - z) < depth then target[callback](target, 38) end
end
function raycastAll(x, y, z, dx, dy, dz, length, callback, target, mask)
    assert(mask == 63)
    if packageRay(target, callback) then return end
    rays = rays + 1
    if not wallZ or dz >= 0 then return end
    local d = (wallZ - z) / dz
    if d >= 0 and d <= length and math.abs(x + dx * d) <= wallHalf then
        target[callback](target, 22, x + dx * d, y + dy * d, wallZ, d, 0, 0, 1)
    end
end

local player = {rootNode = {0, 0, 2}, farmId = 4, getHeldHandTool = function(self) return self.tool end,
    getAreHandsHoldingObject = function() return false end,
    targeter = {getLastLookRay = function() return aimX, 1.55, 2, 0, 0, -1 end}}
local land, permission, holder, denied, remote = true, true, nil, 0, player
local replies, warnings = {}, {}
local connection = {getIsServer = function() return false end,
    sendEvent = function(_, event) replies[#replies + 1] = event end}
local second = setmetatable({rootNode = {0, 0, 2}}, {__index = player})
local otherReplies = {}
local other = {getIsServer = function() return false end,
    sendEvent = function(_, event) otherReplies[#otherReplies + 1] = event end}
local server = {getIsServer = function() return true end}
g_server, g_localPlayer = {}, player
g_currentMission = {getNodeObject = function() end,
    showBlinkingWarning = function(_, text) warnings[#warnings + 1] = text end,
    accessHandler = {canFarmAccessLand = function() return land end},
    playerSystem = {getPlayerByRootNode = function(_, node) return node == second.rootNode and second or player end,
        getPlayerByConnection = function(_, c)
            if c == other then return second end
            assert(c == connection)
            return remote
        end},
    getHasPlayerPermission = function(_, key, c, farm)
        assert(key == "buyPlaceable" and farm == 4 and (c == nil or c == connection or c == other))
        return permission
    end}
ADS_PowerOutlet = {getHeldOutlet = function() end, isInReach = function() return true end}
ADS_MainsCord = {getHeld = function() end}
ADS_Canisters = {getHeldByPlayer = function() return holder end}
ADS_Utils = {isHeadlessServer = function() return false end}
ADS_ServicePointHud = {playDenied = function() denied = denied + 1 end}
g_gui = {getIsGuiVisible = function() return false end}
g_i18n, InputAction = {getText = function(_, k) return k end}, {ACTIVATE_HANDTOOL = 1}
local ghost, released, text, contextIcon
ADS_Hud = {showHandActionContext = function(t, icon) text, contextIcon = t, icon end}
g_i3DManager = {loadSharedI3DFile = function(_, path)
    ghost = {{}, {}, path = path}
    return ghost, 5
end, releaseSharedI3DFile = function(_, id) assert(id == 5); released = true end}
function getRootNode() return 1 end
function link() end
function getChildAt(n, i) return n[i + 1] end
function setVisibility(n, v) n.visible = v end
function setWorldTranslation(n, x, y, z) n.z = z end
function setWorldRotation(n, _, yaw) assert(math.abs(yaw) < 0.0001) end
function delete(n) assert(n == ghost); n.deleted = true end

local function carton(model, design)
    local box = {rootNode = {0, 0, 1}, isServer = true, isAddedToPhysics = true, propertyState = 1,
        size = {height = 0.12}, configurations = {design = design}, isVehicleSaved = true,
        getIsSynchronized = function() return true end, getOwnerFarmId = function() return 4 end,
        getLastSpeed = function() return 0 end, getFullName = function() return model end,
        delete = function(self)
            assert(not self.isVehicleSaved, "queued deletions must already be excluded from a save")
            self.isDeleted = true
            M.onDelete(self)
        end,
        xmlFile = {getValue = function(_, key)
            if key == "vehicle.installationBox#model" then return model end
            assert(key == "vehicle.installationBox#mountPoint")
            return {0, 0.06, 1}
        end}}
    M.onLoad(box)
    return box
end

local job, loads = nil, 0
g_storeManager = {getItemByXMLFilename = function(_, path)
    local prices = {["objects/thermometers/t10.xml"] = 10, ["objects/thermometers/t20m.xml"] = 35,
        ["objects/electricityMeter/em100.xml"] = 150}
    return {price = assert(prices[path]), xmlFilename = path,
        configurations = {color = {{saveId = "GRAPHITE", index = 1}, {saveId = "OXBLOOD", index = 2}}}}
end}
PlaceableLoadingData = {new = function()
    return {setStoreItem = function(self, item) self.item = item end,
        setOwnerFarmId = function(_, id) assert(id == 4) end,
        setIsRegistered = function(_, value) assert(not value) end,
        setConfigurations = function(self, value) self.configurations = value end,
        setBoughtConfigurations = function(self, value) self.boughtConfigurations = value end,
        setPosition = function(_, x, y, z) assert(x == 0 and y == 1.55 and z == 0.001) end,
        setRotation = function(_, _, yaw) assert(yaw == 0) end,
        load = function(self, callback, target, order)
            job, loads = self, loads + 1
            self.finish = function(state, specialization)
                local meter = {getOwnerFarmId = function() return 4 end,
                    setPose = function(p, x, y, z) p.z = z end,
                    finalizePlacement = function(p) assert(p.z == 0.001 and p.price == self.item.price); p.placed = true end,
                    register = function(p) assert(p.placed and not order.box.isDeleted); p.registered = true end,
                    delete = function(p) p.isDeleted = true end}
                local default = self.item.xmlFilename == "objects/electricityMeter/em100.xml" and "adsElectricityMeter" or "adsThermometer"
                meter[specialization or default] = {}
                callback(target, meter, state, order)
                return meter
            end
        end}
end}

function Class(t) return {__index = t} end
function InitEventClass() end
Event = {new = function(mt) return setmetatable({}, mt) end}
local sends = {}
g_client = {getServerConnection = function() return {sendEvent = function(_, e) sends[#sends + 1] = e end} end}
function streamWriteFloat32(s, f) s[#s + 1] = f end
function streamReadFloat32(s) return table.remove(s, 1) end
streamWriteBool, streamReadBool = streamWriteFloat32, streamReadFloat32
NetworkUtil = {writeNodeObject = streamWriteFloat32, readNodeObject = streamReadFloat32}
dofile("scripts/events/ADS_InstallationBoxEvent.lua")

local analog = carton("t10")
M.updatePlacement()
assert(rays == 0 and not M.start(carton("unknown")))
assert(M.start(analog) and ghost.path == "objects/thermometers/t10Ghost.i3d" and ghost[1].visible)
aimX = 0.98
M.updatePlacement()
assert(ghost[2].visible and text == "ads_thermometer_aim" and not M.confirm() and denied == 1)
wallZ = nil
M.updatePlacement()
assert(not ghost.visible and not M.confirm() and loads == 0)
M.cancel()
assert(released and ghost.deleted and not analog.isDeleted)
wallZ, aimX = 0, 0
assert(M.start(analog))
player.tool = {}
M.updatePlacement()
assert(not M.isActive())
player.tool = nil
local function mount(x) return M.mountServer(analog, player, nil, x or 0, 1.55, 0) end
assert(not mount(0/0) and not mount(math.huge) and not mount(10))
land = false
assert(not mount())
land, permission = true, false
assert(not mount())
permission, player.farmId = true, 5
assert(not mount())
player.farmId, holder = 4, {}
assert(not mount())
holder, wallZ = nil, 0.5
assert(not mount() and loads == 0, "wall between player and target")
wallZ = 0
assert(M.start(analog) and M.confirm() and loads == 1 and not analog.isDeleted)
assert(not mount() and M.getIsInUse(analog, function() return false end))
assert(job.finish(2).isDeleted and not analog.isDeleted)
assert(mount())
analog.tensionMountObject = {}
assert(job.finish(1).isDeleted and not analog.isDeleted)
analog.tensionMountObject = nil
assert(mount() and job.item.price == 10)
assert(job.finish(1).registered and analog.isDeleted and not mount())

-- A thermometer keeps the color chosen for its carton.
ConfigurationUtil = {getSaveIdByConfigId = function(_, name, id)
    assert(name == "baseColor")
    return ({"GRAPHITE", "OXBLOOD"})[id]
end}
local colored = carton("t10")
colored.configurations.baseColor = 2
assert(M.mountServer(colored, player, nil, 0, 1.55, 0))
assert(job.configurations.color == 2 and job.boughtConfigurations.color[2])
assert(job.finish(2).isDeleted and not colored.isDeleted)
loads = 2

-- Loading any placeable, bought, saved or streamed, paints only its housing.
local applied
VehicleMaterial = {new = function(directory)
    assert(directory == "mod/")
    return {setColor = function(self, color) self.color = color end,
        apply = function(self, node, slot, colorOnly) applied = {self.color, node, slot, colorOnly} end}
end}
ConfigurationUtil.getConfigItemByConfigId = function(path, name, id)
    assert(path == "t10.xml" and name == "color")
    return id == 2 and {getColor = function() return {0.3, 0.1, 0.1}, 0.71 end} or nil
end
local function loadPlaceable(slot, color)
    applied = nil
    ADS_WallMount.onLoad({rootNode = 7, baseDirectory = "mod/", configFileName = "t10.xml", configurations = {color = color},
        xmlFile = {getValue = function(_, key, default)
            if key == "placeable.wallMount#paintSlot" then return slot end
            return default
        end}})
    return applied
end
local result = loadPlaceable("ads_t10", 2)
assert(result[1][1] == 0.3 and result[2] == 7 and result[3] == "ads_t10" and result[4] == true)
assert(loadPlaceable(nil, 2) == nil and loadPlaceable("ads_t10", nil) == nil)

local digital = carton("t20m")
digital.isServer = false
permission = false
assert(not M.getControlKey(digital, player) and not M.start(digital), "no preview without construction rights")
permission = true
meterX = 0.046
assert(M.start(digital) and ghost[2].visible and not M.confirm(), "existing T10 between support rays")
meterX = 0.14
M.updatePlacement()
assert(ghost[1].visible, "adjacent T10 should not block")
meterX = nil
local before = sightChecks
sightBlocked = true
M.updatePlacement()
assert(before == sightChecks and M.isActive(), "do not recheck line of sight every frame")
assert(not M.confirm() and not M.isActive() and #sends == 0, "fresh carton ray at confirmation")
sightBlocked = false
assert(M.start(digital))
sightBlocked = true
g_time = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
M.updatePlacement()
assert(not M.isActive() and not digital.isDeleted, "door closed behind the player")
sightBlocked = false
assert(M.start(digital) and ghost.path == "objects/thermometers/t20mGhost.i3d")
M.updatePlacement()
assert(text == "t20m" and M.confirm() and #sends == 1)
digital.isServer = true
local function deliver(sender)
    local s = {}
    sends[1]:writeStream(s, server)
    assert(#s == 4 and s[1] == digital)
    ADS_InstallationBoxEvent.emptyNew():readStream(s, sender or connection)
    assert(#s == 0)
end
remote = nil
deliver()
assert(not digital.adsInstallationBox.pending and #replies == 0)
remote = player
local function checkDenial(key)
    assert(#replies == 1)
    local s, previous = {}, #warnings
    table.remove(replies, 1):writeStream(s, connection)
    assert(#s == 1 and type(s[1]) == "boolean")
    ADS_InstallationBoxEvent.emptyNew():readStream(s, server)
    assert(#s == 0 and #warnings == previous + 1 and warnings[#warnings] == key)
end
permission = false
deliver()
assert(not digital.adsInstallationBox.pending and not digital.isDeleted)
checkDenial("ads_installation_box_permission")
permission, sightBlocked = true, true
deliver()
assert(not digital.adsInstallationBox.pending and not digital.isDeleted)
checkDenial("ads_installation_box_blocked")
sightBlocked = false
deliver()
assert(job.item.price == 35 and digital.adsInstallationBox.pending)
remote = nil
assert(job.finish(1).isDeleted and not digital.isDeleted and #replies == 0)
remote = player
for _, failure in ipairs({"permission", "door", "occupied"}) do
    deliver()
    permission, sightBlocked = failure ~= "permission", failure == "door"
    meterX = failure == "occupied" and 0.046 or nil
    assert(job.finish(1).isDeleted and not digital.isDeleted and digital.isVehicleSaved and not digital.adsInstallationBox.pending)
    checkDenial(failure == "permission" and "ads_installation_box_permission" or "ads_installation_box_blocked")
    permission, sightBlocked, meterX = true, false, nil
end
local beforeLoads = loads
-- Two connections competing for the same box. The dedicated host has no
-- local player. Only the losing requester should receive a failure.
local warningCount = #warnings
g_localPlayer = nil
deliver()
deliver(other)
assert(#otherReplies == 1 and not otherReplies[1].noPermission and #replies == 0)
assert(digital.adsInstallationBox.pending.player == player and loads == beforeLoads + 1)
deliver()
assert(#replies == 0 and digital.isVehicleSaved and loads == beforeLoads + 1)
assert(job.finish(1).registered and digital.isDeleted and not digital.isVehicleSaved)
deliver()
assert(loads == beforeLoads + 1, "a consumed carton cannot create another instrument")
assert(#warnings == warningCount and #otherReplies == 1)
g_localPlayer = player
checkDenial("ads_installation_box_blocked")

-- EM-100 uses the carton exchange with separate room for its door swing.
local electricity = carton("em100")
electricity.configurations.baseColor = 2
local function mountElectricity() return M.mountServer(electricity, player, connection, 0, 1.55, 0) end
assert(M.getControlKey(electricity, player) == "ads_em100_mount")
assert(M.start(electricity) and ghost.path == "objects/electricityMeter/em100Ghost.i3d" and ghost[1].visible)
local beforeElectricityRays = rays
M.updatePlacement()
assert(rays == beforeElectricityRays and M.CANCEL == "ads_em100_cancel")
local mountIcon = "images/icons/service/portableEquipment/em100Mount.dds"
assert(electricity.adsInstallationBox.icon == mountIcon and contextIcon == mountIcon)
obstacle = {x = -0.28, y = 1.55, z = 0.4}
assert(not M.confirm() and ghost[2].visible and M.isActive(), "the cabinet fits, but its door hits an obstacle")
M.updatePlacement()
assert(text == "ads_em100_aim")
M.cancel()
assert(not mountElectricity())
obstacle.x = 0.28
permission = false
assert(not mountElectricity())
permission = true
assert(mountElectricity(), "the same obstruction on the right is out of the door's path")
assert(job.finish(1, "adsThermometer").isDeleted and not electricity.isDeleted)
checkDenial("ads_installation_box_blocked")
assert(mountElectricity() and job.item.price == 150)
assert(job.configurations.color == 2 and job.boughtConfigurations.color[2])
obstacle.x = -0.28
assert(job.finish(1).isDeleted and electricity.isVehicleSaved and not electricity.isDeleted)
checkDenial("ads_installation_box_blocked")
obstacle = nil
assert(mountElectricity() and not mountElectricity())
assert(job.finish(1).registered and electricity.isDeleted and not mountElectricity())

-- A remote player can see under a shelf when crouched. The server has the
-- mover's pose, but no camera. Recheck that pose when the carton load finishes.
do
    local originalRay = raycastAll
    local shelfY = 1.25
    function raycastAll(x, y, z, dx, dy, dz, length, callback, target, mask)
        if dz < 0 then
            local d = (1.85 - z) / dz
            local hitY = y + dy * d
            if d >= 0 and d <= length and hitY >= shelfY and hitY <= shelfY + 0.35 then
                target[callback](target, 36, x + dx * d, hitY, 1.85, d, 0, 1, 0)
                return
            end
        end
        return originalRay(x, y, z, dx, dy, dz, length, callback, target, mask)
    end
    g_localPlayer = nil
    PlayerStateCrouch = {CROUCHED_CAMERA_OFFSET = -0.65}
    player.mover = {isCrouching = false}
    local box = carton("em100")
    local control = {0, 0.8, 0.13}
    assert(not ADS_WallMount.canSeeControl(box, player, control))
    assert(not M.mountServer(box, player, connection, 0, 1.55, 0))
    player.mover.isCrouching = true
    assert(ADS_WallMount.canSeeControl(box, player, control))
    assert(M.mountServer(box, player, connection, 0, 1.55, 0))
    player.mover.isCrouching = false
    assert(job.finish(1).isDeleted and not box.isDeleted)
    assert(#replies == 1 and not table.remove(replies).noPermission)
    -- A raised sight line would see over this low obstruction. A crouched
    -- request must use its own ray for both the cabinet and wall target.
    player.mover.isCrouching, shelfY = true, 0.86
    assert(not ADS_WallMount.canSeeControl(box, player, control))
    assert(not M.mountServer(box, player, connection, 0, 1.55, 0))
    player.mover, g_localPlayer, raycastAll = nil, player, originalRay
end

-- Each native outlet design must select the matching ghost, installation
-- price and original placeable. No socket count is accepted from a client.
dofile("scripts/items/ADS_PowerOutlet.lua")
local wallRay = raycastAll
local flat, blocked, heightStep = true, false, 0
local postAim = false
g_time = 100
function player:getIsInVehicle() return false end
function g_currentMission.accessHandler:canPlayerAccess() return true end
function player.targeter:getLastLookRay()
    if not postAim then return 0, 1.55, 2, 0, 0, -1 end
    local d = math.sqrt(1.55^2 + 1)
    return 0, 1.55, 2, 0, -1.55 / d, -1 / d
end
function raycastAll(x, y, z, dx, dy, dz, length, callback, target, mask)
    if not postAim then return wallRay(x, y, z, dx, dy, dz, length, callback, target, mask) end
    if packageRay(target, callback) then return end
    assert(mask == 63)
    rays = rays + 1
    local floor = x > 0 and heightStep or 0
    local d = (floor - y) / dy
    target[callback](target, 1, x + dx * d, floor, z + dz * d, d, 0, flat and 1 or 0.6, 0)
end
function overlapBox(x, y, z, rx, ry, rz, w, h, depth, callback, target, mask)
    assert(mask == 63 and w > 0 and h > 0 and depth > 0)
    if blocked then target[callback](target, 35) end
end
local expected, count, price, wall, installed
function g_storeManager:getItemByXMLFilename(path)
    assert(path == expected .. ".xml", path)
    return {price = price, xmlFilename = path}
end
function PlaceableLoadingData.new()
    local data = {setStoreItem = function(self, item) self.item = item end,
        setOwnerFarmId = function(_, id) assert(id == 4) end,
        setIsRegistered = function(_, registered) assert(not registered) end,
        setPosition = function(_, x, y, z)
            assert(math.abs(z - (wall and 0.008 or 1)) < 0.0001)
            assert(math.abs(y - (wall and 1.55 or 0)) < 0.0001)
        end,
        setRotation = function(_, _, yaw) assert(yaw == 0) end}
    function data:load(callback, target, order)
        self.finish = function(sockets)
            local unit = {adsPowerOutlet = {}, adsWallMount = wall and {} or nil,
                getOwnerFarmId = function() return 4 end, setPose = self.setPosition,
                finalizePlacement = function(p) assert(p.price == price); p.placed = true end,
                register = function(p) assert(p.placed and not order.box.isDeleted); installed = p end,
                delete = function(p) p.isDeleted = true end}
            if sockets > 1 then
                unit.adsPowerOutlet.sockets = {}
                for i = 1, sockets do unit.adsPowerOutlet.sockets[i] = {} end
            end
            callback(target, unit, 1, order)
            return unit
        end
        job, loads = self, loads + 1
    end
    return data
end
for _, model in ipairs({"wallOutlet", "powerPost"}) do
    wall = model == "wallOutlet"
    postAim = not wall
    assert(not M.start(carton(model, 4)))
    for design, sockets in ipairs({1, 3, 5}) do
        count, price = sockets, (wall and 90 or 250) + 60 * (sockets - 1)
        expected = "objects/powerOutlets/" .. model .. (count == 1 and "" or count)
        local box = carton(model, design)
        box.rootNode = {0.6, 0, 1}
        assert(M.start(box) and ghost.path == expected .. "Ghost.i3d" and ghost[1].visible)
        assert(M.ACTION == (wall and "ads_outlet_mount_wall" or "ads_outlet_mount_post"))
        assert(M.CANCEL == "ads_outlet_cancel")
        local before = rays
        M.updatePlacement()
        assert(before == rays, "reuse the last probe between preview ticks")
        blocked = true
        assert(not M.confirm() and ghost[2].visible and M.isActive(), "fresh query on click")
        blocked = false
        if not wall then
            heightStep = 0.03
            assert(not M.confirm() and M.isActive())
            heightStep, flat = 0, false
            assert(not M.confirm() and M.isActive())
            flat = true
        end
        assert(M.confirm() and not M.isActive())
        assert(job.finish(count == 1 and 3 or 1).isDeleted and not box.isDeleted, "reject a mismatched load")
        assert(M.start(box) and M.confirm())
        box.configurations.design = 4
        assert(job.finish(count).isDeleted and not box.isDeleted, "design changed while loading")
        box.configurations.design = design
        assert(M.start(box) and M.confirm())
        local unit = job.finish(count)
        assert(unit == installed and box.isDeleted and unit.price == price)
    end
end

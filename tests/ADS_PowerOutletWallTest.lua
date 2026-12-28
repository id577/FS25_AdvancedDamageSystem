-- Run: python tests/run_tests.py ADS_PowerOutletWallTest.lua
dofile("scripts/ADS_Config.lua")
function getTerrainHeightAtWorldPos() return 0 end
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4}
RigidBodyType = {STATIC = 1}
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 1}
PlaceableLoadingState = {ERROR = 2}
BuyPlaceableData = {onLoaded = function() end}
MathUtil = {getYRotationFromDirection = math.atan2}
g_i18n = {getText = function(_, key) return key end}

local camera = {x = 5, y = 6, z = 2}
local surface = {node = 10, x = 1, y = 2, z = 2, nx = 1, ny = 0, nz = 0}
local allowedLand, allowedBuilding = true, true
local wall = {getOwnerFarmId = function() return 1 end}
local existingMount = {adsPowerOutlet = {}}
local ownShape, otherMountShape
g_terrainNode = 100
g_currentMission = {
    getNodeObject = function(_, node)
        if node == 10 then return wall end
        if node == 11 then return existingMount end
    end,
    accessHandler = {
        canFarmAccess = function(_, farmId, building)
            assert(farmId == 1 and building == wall)
            return allowedBuilding
        end,
        canFarmAccessLand = function(_, farmId)
            assert(farmId == 1)
            return allowedLand
        end
    }
}

local function close(actual, expected)
    assert(math.abs(actual - expected) < 0.00001, string.format("%.6f differs from %.6f", actual, expected))
end

local rays = 0
function getCamera() return camera end
function getWorldTranslation(node) return node.x, node.y, node.z end
function localDirectionToWorld(node, _, y)
    if y == 1 then return 0, 1, 0 end
    return math.sin(node.ry), 0, math.cos(node.ry)
end
function getRigidBodyType() return RigidBodyType.STATIC end
function getParent(node)
    if node == 12 then return ownShape end
    return 0
end
function raycastAll(x, y, z, dx, dy, dz, distance, callback, context, collisionMask)
    rays = rays + 1
    assert(collisionMask == 7)
    close(dx * dx + dy * dy + dz * dz, 1)
    if surface ~= nil then
        assert(distance > 0)
        context[callback](context, surface.node, surface.x, surface.y, surface.z, distance / 2, surface.nx, surface.ny, surface.nz)
    end
    -- Queries need to keep the nearest valid obstruction even when results
    -- arrive out of distance order. The preview's own shape never counts.
    if ownShape ~= nil then context[callback](context, 12, 1, 2, 2, distance / 4, 1, 0, 0) end
    if otherMountShape then context[callback](context, 11, 1, 2, 2, distance / 4, 1, 0, 0) end
end

SpecializationUtil = {
    registerOverwrittenFunction = function(placeableType, name, fn) placeableType.overrides[name] = fn end,
    registerEventListener = function(placeableType, name, spec) placeableType.events[name] = spec[name] end
}
dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
local outletType = {overrides = {}, events = {}}
local heaterType = {overrides = {}, events = {}}
ADS_PowerOutlet.registerOverwrittenFunctions(outletType)
ADS_PowerOutlet.registerEventListeners(outletType)
ADS_WallMount.registerOverwrittenFunctions(heaterType)
ADS_WallMount.registerEventListeners(heaterType)
local M = outletType.overrides
local H = heaterType.overrides

local function newPlaceable(placeableType, preview, xmlValues)
    local placeable = {
        isServer = not preview,
        propertyState = preview and PlaceablePropertyState.CONSTRUCTION_PREVIEW or 0,
        rootNode = {x = 1.008, y = 2, z = 2, rx = 0, ry = math.pi / 2, rz = 0},
        getNextDirtyFlag = function() return 1 end,
        getOwnerFarmId = function() return 1 end,
        setLoadingState = function(self, state) self.loadingState = state end,
        setPose = function(self, x, y, z, rx, ry, rz)
            self.pose = {x, y, z, rx, ry, rz}
        end,
        xmlFile = {iterate = function() end, getValue = function(_, key, defaultValue)
            local value = xmlValues[key]
            if value ~= nil then return value end
            return defaultValue
        end}
    }
    placeableType.events.onLoad(placeable)
    return placeable
end

local function outlet(isWall, preview)
    return newPlaceable(outletType, preview, {["placeable.powerOutlet#wallMounted"] = isWall})
end

local function heater(preview, snapHeight, minHeight)
    return newPlaceable(heaterType, preview, {
        ["placeable.wallMount#snapHeight"] = snapHeight or 2.2,
        ["placeable.wallMount#minHeight"] = minHeight
    })
end

local function passthrough(_, ...) return ... end
local function allow() return true end
local function deny() return false, "native denial" end
local preview = outlet(true, true)
ownShape = preview.rootNode
M.startPlacementCheck(preview, passthrough, 1, 2, 2, 0)
local rx, ry, rz = M.getPlacementRotation(preview, passthrough, 0.1, 0.2, 0.3)
close(rx, 0)
close(ry, math.pi / 2)
close(rz, 0)
local x, y, z = M.getPlacementPosition(preview, passthrough, 1, 2, 2)
close(x, 1.008)
close(y, 2)
close(z, 2)
assert(M.getCanBePlacedAt(preview, allow, x, y, z, 1))
assert(select(2, M.getCanBePlacedAt(preview, deny, x, y, z, 1)) == "native denial")
assert(not M.getCanBePlacedAt(preview, allow, x, y + 0.1, z, 1))
allowedBuilding = false
assert(not M.getCanBePlacedAt(preview, allow, x, y, z, 1))
allowedBuilding = true
otherMountShape = true
M.startPlacementCheck(preview, passthrough, 1, 2, 2, 0)
assert(not M.getCanBePlacedAt(preview, allow, x, y, z, 1))
otherMountShape = false
ownShape = nil

surface.ny = 1
M.startPlacementCheck(preview, passthrough, 1, 2, 2, 0)
assert(select(2, M.getCanBePlacedAt(preview, allow, x, y, z, 1)) == "ads_powerOutlet_wallPlacementRequired")
surface.ny = 0
surface.node = g_terrainNode
M.startPlacementCheck(preview, passthrough, 1, 2, 2, 0)
assert(not M.getCanBePlacedAt(preview, allow, x, y, z, 1))
surface.node = 10

-- With a roof in the way the cursor can still select the nearby inside wall.
local originalRay = raycastAll
raycastAll = function(x, y, z, dx, dy, dz, distance, callback, context)
    if dy ~= 0 then
        context[callback](context, 10, x, 4, z, 0.5, 0, 1, 0)
    elseif dx < 0 and x - 1 <= distance then
        context[callback](context, 10, 1, y, z, x - 1, 1, 0, 0)
    end
end
M.startPlacementCheck(preview, passthrough, 1.4, 0, 2, 0)
local fx, fy, fz = M.getPlacementPosition(preview, passthrough, 1.4, 0, 2)
close(fx, 1.008)
close(fy, 1.15)
assert(M.getCanBePlacedAt(preview, allow, fx, fy, fz, 1))
M.startPlacementCheck(preview, passthrough, 3.5, 0, 2, 0)
assert(not M.getCanBePlacedAt(preview, allow, 3.5, 0, 2, 1))

local heaterPreview = heater(true)
assert(heaterPreview.adsPowerOutlet == nil and heaterType.events.onFinalizePlacement == ADS_WallMount.onFinalizePlacement,
    "the wall heater registers for dismantling without outlet logic")
assert(outletType.events.onFinalizePlacement == ADS_WallMount.onFinalizePlacement
    and outletType.events.onDelete == ADS_WallMount.onDelete, "outlets also register the mount lifecycle")
assert(H.getIsAreaBlocked == nil and H.getHasOverlap == nil, "the heater keeps the native overlap functions")
H.startPlacementCheck(heaterPreview, passthrough, 1.4, 0, 2, 0)
local hx, hy, hz = H.getPlacementPosition(heaterPreview, passthrough, 1.4, 0, 2)
close(hx, 1.001)
close(hy, 2.2)
close(hz, 2)
assert(H.getCanBePlacedAt(heaterPreview, allow, hx, hy, hz, 1))
H.startPlacementCheck(heaterPreview, passthrough, 3.5, 0, 2, 0)
assert(select(2, H.getCanBePlacedAt(heaterPreview, allow, 3.5, 0, 2, 1)) == "ads_wallMount_wallPlacementRequired")
raycastAll = originalRay

surface.y = 3.2
H.startPlacementCheck(heaterPreview, passthrough, 1, 3.2, 2, 0)
hx, hy, hz = H.getPlacementPosition(heaterPreview, passthrough, 1, 3.2, 2)
close(hy, 3.2)
assert(H.getCanBePlacedAt(heaterPreview, allow, hx, hy, hz, 1))
close(select(2, H.getPlacementRotation(heaterPreview, passthrough, 0, 0, 0)), math.pi / 2)

raycastAll = function(x, y, z, dx, dy, dz, distance, callback, context, collisionMask)
    if dy == 0 then
        context[callback](context, 10, 1, y, z, x - 1, 1, 0, 0)
    else
        originalRay(x, y, z, dx, dy, dz, distance, callback, context, collisionMask)
    end
end
M.startPlacementCheck(preview, passthrough, 1, 3.2, 2, 0)
close(select(2, M.getPlacementPosition(preview, passthrough, 1, 3.2, 2)), 1.15)
surface.y = 0.1
H.startPlacementCheck(heaterPreview, passthrough, 1, 0.1, 2, 0)
close(select(2, H.getPlacementPosition(heaterPreview, passthrough, 1, 0.1, 2)), 2.2)
-- The larger assemblies extend below the mounting point. Low aiming
-- snaps to the model's height, while a clear wall allows manual positioning.
for _, dimensions in ipairs({{2.6, 0.28}, {3, 1.55}}) do
    local snap, minimum = unpack(dimensions)
    local unit = heater(true, snap, minimum)
    for _, height in ipairs({minimum - 0.04, minimum + 0.05}) do
        surface.y = height
        H.startPlacementCheck(unit, passthrough, 1, height, 2, 0)
        local px, py, pz = H.getPlacementPosition(unit, passthrough, 1, height, 2)
        close(py, height < minimum and snap or height)
        assert(H.getCanBePlacedAt(unit, allow, px, py, pz, 1))
        local placed = heater(false, snap, minimum)
        placed.placeableLoadingData = {callback = BuyPlaceableData.onLoaded}
        placed.rootNode.x, placed.rootNode.y, placed.rootNode.z = px, height, pz
        heaterType.events.onLoadFinished(placed)
        assert((placed.loadingState == PlaceableLoadingState.ERROR) == (height < minimum))
    end
end
surface.y = 3.2
raycastAll = originalRay

local heaterPurchase = heater(false)
heaterPurchase.rootNode.x, heaterPurchase.rootNode.y, heaterPurchase.rootNode.z = hx, hy, hz
heaterPurchase.placeableLoadingData = {callback = BuyPlaceableData.onLoaded}
heaterType.events.onLoadFinished(heaterPurchase)
assert(heaterPurchase.loadingState == nil)
close(heaterPurchase.pose[1], 1.001)
close(heaterPurchase.pose[2], 3.2)
allowedBuilding = false
heaterType.events.onLoadFinished(heaterPurchase)
assert(heaterPurchase.loadingState == PlaceableLoadingState.ERROR)
allowedBuilding = true
surface.y = 2

-- A purchased wall attachment is an obstruction for subsequent mounts.
existingMount, otherMountShape = heaterPurchase, true
H.startPlacementCheck(heaterPreview, passthrough, 1, 2, 2, 0)
assert(not H.getCanBePlacedAt(heaterPreview, allow, x, y, z, 1))
M.startPlacementCheck(preview, passthrough, 1, 2, 2, 0)
assert(not M.getCanBePlacedAt(preview, allow, x, y, z, 1))
existingMount, otherMountShape = {adsPowerOutlet = {}}, false

local purchase = outlet(true, false)
purchase.placeableLoadingData = {callback = BuyPlaceableData.onLoaded}
outletType.events.onLoadFinished(purchase)
assert(purchase.loadingState == nil)
close(purchase.pose[1], x)
close(purchase.pose[2], y)
close(purchase.pose[3], z)
close(purchase.pose[5], ry)

allowedLand = false
outletType.events.onLoadFinished(purchase)
assert(purchase.loadingState == PlaceableLoadingState.ERROR)
allowedLand = true
purchase.loadingState = nil
purchase.rootNode.ry = -math.pi / 2
outletType.events.onLoadFinished(purchase)
assert(purchase.loadingState == PlaceableLoadingState.ERROR)

local before = rays
local saved = outlet(true, false)
saved.placeableLoadingData = {savegameData = {}}
outletType.events.onLoadFinished(saved)
assert(saved.pose == nil and saved.loadingState == nil)
local pole = outlet(false, true)
M.startPlacementCheck(pole, passthrough, 1, 2, 2, 0)
assert(select(2, M.getPlacementRotation(pole, passthrough, 0, 0.2, 0)) == 0.2)
assert(M.getCanBePlacedAt(pole, allow, x, y, z, 1) and rays == before)
assert(not M.getCanBePlacedAt(pole, deny, x, y, z, 1), "native land restrictions still apply")

-- The native check can return true without a hit node before overlapBox
-- runs. The post must still reach the box test on blocked garage ground.
local groundBlocked = true
local function blockedGround(self, ...)
    assert(select("#", ...) == 6)
    return groundBlocked
end
assert(M.getIsAreaBlocked(preview, blockedGround, 0, 0, 1, 0, 0, 1), "wall keeps the native area check")
assert(not M.getIsAreaBlocked(outlet(false, false), blockedGround, 0, 0, 1, 0, 0, 1),
    "server and preview apply the same post placement rule")
local groups = {[10] = 0x1034, [11] = 0x1034, [12] = 0x1034, [13] = 0x10000, [14] = 0x10}
CollisionFlag.BUILDING = 0x1000
bit32 = {btest = function(value, flag) return math.floor(value / flag) % 2 == 1 end}
function getCollisionFilterGroup(node) return groups[node] end
local nodes = {}
local function checkOverlap(self, px, py, pz, yaw, check)
    assert(px == 1 and py == 2 and pz == 3 and yaw == 0.4)
    if M.getIsAreaBlocked(self, blockedGround, 0, 0, 1, 0, 0, 1) then return true, nil end
    for _, node in ipairs(nodes) do
        if check(node) then return true, node end
    end
    return false, nil
end
pole.isValidOverlapNode = function() return true end
local function overlap(custom)
    return M.getHasOverlap(pole, checkOverlap, 1, 2, 3, 0.4, custom)
end
assert(not overlap(), "clear floor inside a blocked footprint permits a post")
nodes = {10, 12}
assert(not overlap(), "registered garage and unregistered map wall allow a post")
nodes = {10, 13}
assert(select(2, overlap()) == 13, "vehicle in a garage still blocks")
assert(not overlap(function(node) assert(node == 13) return false end))
nodes = {10, 11}
assert(select(2, overlap()) == 11, "existing post still blocks")
wall.spec_placement, groups[10] = {}, 0x10
nodes = {10, 14}
assert(select(2, overlap()) == 14, "only the building's auxiliary blocker is ignored")
groundBlocked = false
assert(select(2, M.getHasOverlap(preview, checkOverlap, 1, 2, 3, 0.4, allow)) == 10,
    "wall outlet keeps its native checks")

print("ADS_PowerOutletWallTest passed")

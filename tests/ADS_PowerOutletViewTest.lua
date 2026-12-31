dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_PowerOutletView.lua")
local M = ADS_PowerOutletView

local function node(x, parent)
    return { x = x, y = 0, z = 0, rx = 0, ry = 0, rz = 0, parent = parent }
end
local function near(a, b)
    assert(math.abs(a - b) < 1e-8, string.format("expected %g, got %g", b, a))
end

entityExists = function(n) return not n.deleted end
setVisibility = function(n, visible) n.visible = visible end
getRotation = function(n) return n.rx, n.ry, n.rz end
setRotation = function(n, rx, ry, rz) n.rx, n.ry, n.rz = rx, ry, rz end
getWorldRotation, setWorldRotation = getRotation, setRotation
setTranslation = function(n, x, y, z) n.x, n.y, n.z = x, y, z end
getWorldTranslation = function(n)
    if n.parent == nil then return n.x, n.y, n.z end
    local x, y, z = getWorldTranslation(n.parent)
    return x + n.x, y + n.y, z + n.z
end
setWorldTranslation = function(n, x, y, z)
    local px, py, pz = 0, 0, 0
    if n.parent ~= nil then px, py, pz = getWorldTranslation(n.parent) end
    setTranslation(n, x - px, y - py, z - pz)
end
localToWorld = function(n, x, y, z) return n.x + x, n.y + y, n.z + z end
worldToLocal = function(n, x, y, z) return x - n.x, y - n.y, z - n.z end
localDirectionToWorld = function(_, x, y, z) return x, y, z end
localDirectionToLocal = function(_, _, x, y, z) return x, y, z end
getParent = function(n) return n.parent end
setDirection = function(n, x, y, z, ux, uy, uz)
    n.direction, n.up = {x, y, z}, {ux, uy, uz}
end
local camera = node(5)
getCamera = function() return camera end

local created, deleted = {}, {}
ADS_Cables = {
    getVehicleClipOffset = ADS_Cables.getVehicleClipOffset,
    getVehicleClipPoint = ADS_Cables.getVehicleClipPoint,
    KIND = { ROPE = "rope" },
    createCable = function(options)
        assert(options.getStart() ~= nil and options.getEnd() ~= nil)
        created[#created + 1] = options
        return options
    end,
    deleteCable = function(cable)
        assert(not deleted[cable], "release the cable only once")
        deleted[cable] = true
    end
}
local reads = 0
CollisionFlag = {VEHICLE = 8}
raycastAll = function(x, y, z, dx, dy, dz, length, callback, probe, mask)
    assert(dy == 1 and mask == CollisionFlag.VEHICLE)
    reads = reads + 1
    probe[callback](probe, probe.root, x, 0.55, z, 0.55 - y)
end
local spec = { node = node(2), lid = node(2), plug = node(2), cableAttach = node(2.1), endPlug = node(0) }
spec.endCableAttach = node(0.1, spec.endPlug)
spec.lid.ry = 0.25
local outlet = { adsPowerOutlet = spec, isClient = true }
local hand = node(4)
local player = { rootNode = node(3), graphicsComponent = { model = { thirdPersonRightHandNode = hand } } }
local vehicle = { rootNode = node(8), size = {widthOffset = 0.9} }
vehicle.rootNode.ry = 0.4

M.refresh(outlet)
M.update(16)
assert(not spec.plug.visible and not spec.endPlug.visible and spec.lid.rx == 0)
assert(#created == 0 and reads == 0)

spec.pendingObjectId = 12
M.refresh(outlet)
M.update(16)
assert(spec.plug.visible and not spec.endPlug.visible and #created == 0)
near(spec.lid.rx, math.rad(-105))
near(spec.lid.ry, 0.25)

spec.pendingObjectId, spec.holder = nil, player
M.refresh(outlet)
M.update(16)
local cable = created[1]
assert(cable.adaptive and cable.kind == "rope" and cable.length == ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M)
assert(spec.endPlug.visible and cable.getFloorIgnoreObjects() == outlet)
local _, ignoredEnd = cable.getFloorIgnoreObjects()
assert(ignoredEnd == player)
near(cable.getStart(), 2.1)
near(cable.getEnd(), 4.1)
near(select(3, cable.getStartDirection()), 1)
near(select(3, cable.getEndDirection()), 1)
hand.x = 4.5
M.update(16)
near(cable.getEnd(), 4.6)

g_localPlayer, player.camera = player, { isFirstPerson = true }
M.update(16)
near(cable.getEnd(), 5.3)
near(spec.endPlug.y, -0.17)

spec.holder, spec.vehicle = nil, vehicle
M.refresh(outlet)
M.update(16)
assert(#created == 1 and not deleted[cable], "attaching the free plug reuses the cable")
near(cable.getEnd(), 9)
near(spec.endPlug.y, 0.55 - 0.044)
near(spec.endPlug.direction[2], -1)
near(spec.endPlug.up[1], 1)
vehicle.rootNode.x = 9
M.update(16)
near(cable.getEnd(), 10)
assert(reads == 1, "one chassis probe per connection, even while the vehicle moves")

local socket = {-0.1, 1.2, 0.5}
local resolutions = 0
ADS_ServicePointOverrides = {
    pointId = function(family, key, role) return family .. "/" .. key .. "/" .. role end,
    resolve = function(_, id, base)
        assert(id == "electrical/blockHeater/socket")
        resolutions = resolutions + 1
        return socket or base
    end
}
ADS_ServicePoints.resetGeometryCache(vehicle)
for _ = 1, 60 do M.update(16) end
near(spec.endPlug.x, 9 - 0.1 - 0.044)
near(spec.endPlug.y, 1.2)
near(spec.endPlug.z, 0.5)
near(spec.endPlug.direction[1], -1)
near(spec.endPlug.up[2], 1)
assert(reads == 1 and resolutions == 1 and #created == 1, "reuse the cable and socket without probing")
socket = {0.9, 1, 2}
ADS_ServicePoints.resetGeometryCache(vehicle)
M.update(16)
near(spec.endPlug.z, 2 + 0.044)
near(spec.endPlug.direction[3], 1)
socket = nil
ADS_ServicePoints.resetGeometryCache(vehicle)
M.update(16)
near(spec.endPlug.y, 0.55 - 0.044)
near(spec.endPlug.direction[2], -1)
assert(reads == 2 and #created == 1, "restoring defaults reprobes the chassis once")

vehicle.rootNode.deleted = true
M.update(16)
assert(not spec.endPlug.visible and deleted[cable], "release the visual if the vehicle node disappears")
spec.vehicle = nil
M.refresh(outlet)
M.update(16)
assert(deleted[cable] and not spec.endPlug.visible and not spec.plug.visible and spec.lid.rx == 0)
assert(reads == 2, "idle outlets do not recheck vehicle positions")

-- An appliance's plug sits in the socket without a cable of the outlet.
spec.appliance = {}
M.refresh(outlet)
M.update(16)
assert(spec.lid.rx ~= 0 and spec.endPlug.visible and not spec.plug.visible and #created == 1)
near(spec.endPlug.x, spec.plug.x)
spec.appliance = nil
M.refresh(outlet)
assert(spec.lid.rx == 0 and not spec.endPlug.visible)

-- A socket marker can draw the cable even if the optional meshes are absent.
spec = { node = node(7), holder = player }
outlet.adsPowerOutlet = spec
M.refresh(outlet)
M.update(16)
assert(#created == 2 and created[2].getEndDirection == nil)
near(created[2].getStart(), 7)
near(created[2].getEnd(), 5.2)
M.release(outlet)
M.update(16)
assert(deleted[created[2]] and #created == 2)

g_dedicatedServer = {}
M.refresh(outlet)
M.update(16)
assert(#created == 2, "dedicated clients never allocate visual cables")
g_dedicatedServer = nil
M.refresh(outlet)
M.update(16)
M.clear()
M.update(16)
assert(deleted[created[3]] and #created == 3)

-- A generator uses the existing plug mesh on each socket, with the loose
-- plug and lead drawn only for a heater connection.
local plugLoads = 0
local function newPlug()
    local plug = node(0)
    plug.children = {node(0, plug)}
    return plug
end
g_i3DManager = {
    loadSharedI3DFile = function(_, path)
        assert(path == "mod/objects/powerOutlets/powerPlug.i3d")
        plugLoads = plugLoads + 1
        local root, plug = node(0), newPlug()
        root.children, plug.parent = {plug}, root
        return root, plugLoads
    end
}
getChildAt = function(n, i) return n.children[i + 1] end
clone = function() return newPlug() end
link = function(parent, child) child.parent = parent end
delete = function(n) n.deleted = true end

local generator = {rootNode = node(0)}
local first = {generator = generator, node = node(0, generator.rootNode), lid = node(0), directory = "mod/"}
local second = {generator = generator, node = node(0.1, generator.rootNode), lid = node(0.1), directory = "mod/"}
local a, b = {isClient = true, adsPowerOutlet = first}, {isClient = true, adsPowerOutlet = second}
M.refresh(a)
M.refresh(b)
assert(plugLoads == 0)
first.holder, second.appliance = player, {}
M.refresh(a)
M.refresh(b)
M.update(16)
assert(plugLoads == 2 and #created == 4)
assert(first.lid.rx == math.rad(-105) and second.lid.rx == first.lid.rx)
assert(first.plug.visible and first.endPlug.visible and not second.plug.visible and second.endPlug.visible)
assert(created[4].getFloorIgnoreObjects() == generator)
near(first.plug.z, 0.044)

-- Both cord types follow their own equipment and the same rolling generator.
g_currentModName, g_currentModDirectory = "ADS", "mod/"
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
ADS_PowerOutlet.outlets[b] = true
local appliance = {isClient = true, typeName = "ADS.adsPushableMobileCharger", rootNode = node(4), raiseActive = function() end}
appliance["spec_ADS.adsMainsCord"] = {cordOutlet = node(0.1, appliance.rootNode)}
ADS_MainsCord.setEnds(appliance, nil, b)
local heaterVehicle = {rootNode = node(7), size = {widthOffset = 0.9}}
first.holder, first.vehicle = nil, heaterVehicle
M.refresh(a)
M.update(16)
local heaterCord, mainsCord = created[4], created[5]
assert(mainsCord.sideOutlet and mainsCord.guide and mainsCord.guideRoot == appliance.rootNode)
local initialHeaterEnd = heaterCord.getEnd()
near(heaterCord.getStart(), 0)
near(mainsCord.getStart(), 4.1)
near(mainsCord.getEnd(), 0.1)
generator.rootNode.x = 2
heaterVehicle.rootNode.x = heaterVehicle.rootNode.x + 3
appliance.rootNode.x = 5
M.update(16)
assert(#created == 5)
near(heaterCord.getStart(), 2)
near(heaterCord.getEnd(), initialHeaterEnd + 3)
near(getWorldTranslation(first.endPlug), heaterCord.getEnd())
near(mainsCord.getStart(), 5.1)
near(mainsCord.getEnd(), 2.1)
near(getWorldTranslation(second.endPlug), mainsCord.getEnd())

first.vehicle = nil
M.refresh(a)
assert(deleted[heaterCord] and not first.plug.visible and second.endPlug.visible)
ADS_MainsCord.onDelete(appliance)
assert(deleted[mainsCord] and not second.endPlug.visible)
M.releaseGeneratorPlugs(first)
M.releaseGeneratorPlugs(second)
assert(first.plug == nil and second.endPlug == nil)

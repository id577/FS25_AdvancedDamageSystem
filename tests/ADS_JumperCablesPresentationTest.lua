-- Ordinary jump leads follow each connected chassis or free clamp, on
-- observers as well as the owner, without changing electrical/network state.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/items/ADS_HandTools.lua")
local M, key = adsHandTools, "spec_ADS_TEST.adsHandTools"
local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
local nodes, nextNode, visible = {}, 0, {}
local function node(name, parent, x, y, z)
    nextNode = nextNode + 1
    nodes[nextNode] = { name = name, children = {}, x = x or 0, y = y or 0, z = z or 0 }
    if parent ~= nil then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
getName = function(id) return nodes[id].name end
getNumOfChildren = function(id) return #nodes[id].children end
getChildAt = function(id, index) return nodes[id].children[index + 1] end
entityExists = function(id) return nodes[id] ~= nil end
localToWorld = function(id, x, y, z)
    local n = nodes[id]
    return n.x + x, n.y + y, n.z + z
end
worldToLocal = function(id, x, y, z)
    local n = nodes[id]
    return x - n.x, y - n.y, z - n.z
end
localDirectionToWorld = function(_, x, y, z) return x, y, z end
setVisibility = function(id, value) visible[id] = value end
local function near(a, b) assert(math.abs(a-b) < 1e-8, string.format("expected %g, got %g", b, a)) end
local root = node("jumperCables")
local left, right = node("leftPair", root), node("rightPair", root)
local clamps = {}
for _, data in ipairs({ {"aRedLeft", left}, {"aBlackLeft", left},
    {"aRedRight", right}, {"aBlackRight", right} }) do
    local clamp = node(data[1], data[2])
    clamps[data[1]] = node("cableEnd", clamp, nextNode, 1, 2)
end
local spec = { toolKind = "jumperCables", leftPairNode = left, rightPairNode = right }
local wakes = 0
local tool = { rootNode = root, isClient = true, [key] = spec,
    raiseActive = function() wakes = wakes + 1 end }
local created, deleted = {}, {}
ADS_Cables.createCable = function(options)
    assert(options.getStart() ~= nil and options.getEnd() ~= nil)
    created[#created + 1] = options
    return options
end
ADS_Cables.deleteCable = function(cable) deleted[cable] = true end
local function vehicle(x)
    local object = { rootNode = node("vehicle", nil, x, 0, 0), size = { height = 3 } }
    object.components = { {node = object.rootNode}, {node = node("chassis")} }
    return object
end
local a, b, c = vehicle(10), vehicle(20), vehicle(30)
local probes = 0
CollisionFlag = { VEHICLE = 65536 }
raycastAll = function(x, y, z, dx, dy, dz, length, callback, target, mask)
    probes = probes + 1
    assert(mask == CollisionFlag.VEHICLE and dy == 1)
    target[callback](target, root, x, 0.1, z, 0.1) -- unrelated collider
    target[callback](target, target.vehicle.components[2].node, x, 0.6, z, 1.1)
end
local function apply(first, second)
    M.applyJumperCablesState(tool, "jumperSelected", nil, first, second)
end
apply(nil, nil)
assert(#created == 0, "disconnected clamps do not create ropes")
g_currentModName = nil -- callbacks use the captured specialization key
apply(a, nil)
assert(#created == 2 and not visible[left] and visible[right])
local red, black = spec.jumperRopes.pos, spec.jumperRopes.neg
assert(red.adaptive and red.startLeadLength == cfg.CABLE_END_LEAD_LENGTH)
assert(red.endLeadLength == cfg.CABLE_END_LEAD_LENGTH)
assert(probes == 1, "both colours share one cached underbody probe")
local x, y, z = red.getStart()
near(x, 10 + cfg.CLIP_SPREAD); near(y, 0.6 - cfg.CLIP_CLEARANCE); near(z, 0)
local nx = black.getStart()
near(nx, 10 - cfg.CLIP_SPREAD)
x, y, z = red.getEnd()
near(x, nodes[clamps.aRedRight].x); near(y, 1); near(z, 2)
local dx, dy, dz = red.getStartDirection()
assert(dx == 0 and dy == -1 and dz == 0, "connected lead leaves the underbody downwards")
dx, dy, dz = red.getEndDirection()
near(dx, cfg.CLAMP_EXIT_DIRECTION[1]); near(dy, cfg.CLAMP_EXIT_DIRECTION[2])
nodes[clamps.aRedRight].x = 40
near(red.getEnd(), 40)
local ignoredA, ignoredB = red.getFloorIgnoreObjects()
assert(ignoredA == a and ignoredB == nil)
apply(a, b)
assert(#created == 2 and not visible[left] and not visible[right], "connecting reuses ropes")
x, y = red.getEnd()
near(x, 20 + cfg.CLIP_SPREAD); near(y, 0.6 - cfg.CLIP_CLEARANCE)
assert(probes == 2)
ignoredA, ignoredB = red.getFloorIgnoreObjects()
assert(ignoredA == a and ignoredB == b, "neither chassis may become the floor")
nodes[a.rootNode].x, nodes[b.rootNode].x = 12, 24
near(red.getStart(), 12 + cfg.CLIP_SPREAD); near(red.getEnd(), 24 + cfg.CLIP_SPREAD)
assert(probes == 2, "moving vehicles reuse vehicle-local anchors")
M.onUpdate(tool, 100) -- no local owner/isActive: dropped tool or observer
assert(wakes >= 3 and #created == 2 and not deleted[red])
apply(nil, b)
assert(visible[left] and not visible[right])
near(red.getStart(), nodes[clamps.aRedLeft].x)
near(red.getEnd(), 24 + cfg.CLIP_SPREAD)
apply(c, b)
near(red.getStart(), 30 + cfg.CLIP_SPREAD)
assert(probes == 3, "replacement vehicle gets a fresh anchor")
apply(nil, nil)
assert(spec.jumperRopes == nil and spec.jumperClipPoints == nil)
assert(deleted[red] and deleted[black] and visible[left] and visible[right])
apply(nil, b)
assert(#created == 4, "B alone also creates both leads")
red, black = spec.jumperRopes.pos, spec.jumperRopes.neg
M.onDelete(tool)
assert(deleted[red] and deleted[black], "deleting a connected tool cleans up both ropes")
local count = #created
tool.isClient = false
apply(a, b)
assert(#created == count, "dedicated server creates no visual nodes")
tool.isClient, spec.isMobileChargerCables = true, true
apply(a, nil)
assert(#created == count, "mobile charger keeps ownership of its own leads")
print("ADS_JumperCablesPresentationTest: PASS")

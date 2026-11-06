-- Exercise the shared rope simulation and shader control points, with and
-- without a rigid fitting exit, as the fitting moves and turns.
g_currentModDirectory = ""
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
dofile("scripts/ADS_Config.lua")
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end }
Utils = { getFilename = function(path) return path end }
local nodes, lastId, released = {}, 10, 0
nodes[1] = { name = "asset", children = {} }
for _, name in pairs(ADS_Config.CABLES.MESH_NODES) do
    local id = #nodes[1].children + 2
    nodes[id] = { name = name, children = {} }
    table.insert(nodes[1].children, id)
end
getName = function(id) return nodes[id].name end
getNumOfChildren = function(id) return #nodes[id].children end
getChildAt = function(id, index) return nodes[id].children[index + 1] end
getRootNode = function() return 0 end
g_i3DManager = {
    loadSharedI3DFile = function() return 1, 42 end,
    releaseSharedI3DFile = function() released = released + 1 end
}
clone = function()
    lastId = lastId + 1; nodes[lastId] = { shader = {} }; return lastId
end
link = function() end
entityExists = function(id) return nodes[id] ~= nil end
delete = function(id) nodes[id] = nil end
setTranslation = function(id, x, y, z) nodes[id].position = {x, y, z} end
setDirection = function() end
worldToLocal = function(id, x, y, z)
    local p = nodes[id].position
    return x-p[1], y-p[2], z-p[3]
end
setShaderParameter = function(id, name, x, y, z) nodes[id].shader[name] = {x, y, z} end
raycastAll = function() end
dofile("scripts/items/ADS_Cables.lua")
local M = ADS_Cables
local start, direction, finish = {0, 1, 0}, {0, 0, 1}, {1, 1, -2}
local function create(lead)
    return M.createCable({ kind = M.KIND.ROPE, length = 4, startLeadLength = lead,
        getStart = function() return unpack(start) end,
        getEnd = function() return unpack(finish) end,
        getStartDirection = function() return unpack(direction) end })
end
local function near(a, b) assert(math.abs(a-b) < 1e-8, string.format("expected %g, got %g", b, a)) end
local leadLength = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CABLE_START_LEAD_LENGTH
local plain, rigid = create(0), create(leadLength)
assert(plain and rigid and plain.startLeadNode == nil and rigid.startLeadNode ~= nil)
near(plain.segmentLength * (plain.numPoints-1), 4)
near(rigid.segmentLength * (rigid.numPoints-1) + rigid.startLeadLength, 4)
for phase = 1, 2 do
    if phase == 2 then start, direction = {2, 2, 3}, {2, 0, 0} end
    for _ = 1, 12 do M.update(16) end
    local norm = MathUtil.vector3Length(unpack(direction))
    local lead = nodes[rigid.startLeadNode]
    for axis = 1, 3 do
        local d = direction[axis] / norm
        near(lead.position[axis], start[axis])
        near(lead.shader.cv0[axis], -d*leadLength)
        near(lead.shader.cv3[axis], d*leadLength)
        near(lead.shader.cv4[axis], d*2*leadLength)
        near(({rigid.x[1],rigid.y[1],rigid.z[1]})[axis], start[axis] + d*leadLength)
        local first = nodes[rigid.nodes[1]].shader
        near((first.cv3[axis] - first.cv0[axis])/2, d*math.min(leadLength, rigid.segmentLength))
    end
    near(plain.x[1], start[1]); near(plain.y[1], start[2]); near(plain.z[1], start[3])
    near(rigid.x[rigid.numPoints], finish[1])
    near(rigid.y[rigid.numPoints], finish[2])
    near(rigid.z[rigid.numPoints], finish[3])
end
local leadNode = rigid.startLeadNode
M.deleteAll()
assert(nodes[leadNode] == nil and M.getNumCables() == 0 and released == 1, "deletion releases the lead and shared asset")
print("ADS_CableStartLeadTest: PASS")

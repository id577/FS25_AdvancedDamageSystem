-- Adaptive charger leads start settled, change visible length without a
-- spring simulation, and stay attached through movement and floor changes.
g_currentModDirectory = ""
math.clamp = function(v, a, b) return math.max(a, math.min(b, v)) end
dofile("scripts/ADS_Config.lua")
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end }
Utils = { getFilename = function(path) return path end }
local nodes, nextNode, loads, releases = {}, 10, 0, 0
nodes[1] = { name = "asset", children = {} }
for _, name in pairs(ADS_Config.CABLES.MESH_NODES) do
    local id = #nodes[1].children + 2
    nodes[id] = { name = name, children = {} }
    nodes[1].children[#nodes[1].children + 1] = id
end
getName = function(id) return nodes[id].name end
getNumOfChildren = function(id) return #nodes[id].children end
getChildAt = function(id, i) return nodes[id].children[i + 1] end
getParent = function() return 0 end
getRootNode = function() return 0 end
g_i3DManager = {
    loadSharedI3DFile = function() loads = loads + 1; return 1, 42 end,
    releaseSharedI3DFile = function() releases = releases + 1 end
}
clone = function()
    nextNode = nextNode + 1; nodes[nextNode] = { shader = {} }; return nextNode
end
link = function() end
entityExists = function(id) return nodes[id] ~= nil end
delete = function(id) nodes[id] = nil end
setTranslation = function(id, x, y, z) nodes[id].position = {x, y, z} end
setDirection = function(id, x, y, z, u, v, w)
    nodes[id].axis, nodes[id].up = {x,y,z}, {u,v,w}
end
setVisibility = function(id, visible) nodes[id].visible = visible end
worldToLocal = function(id, x, y, z)
    local p = nodes[id].position
    return x-p[1], y-p[2], z-p[3]
end
setShaderParameter = function(id, name, x, y, z, w) nodes[id].shader[name] = {x, y, z, w} end
local source, target = { rootNode = 100 }, { components = { { node = 101 } } }
local ground, probes = 0, 0
raycastAll = function(x, y, z, _, _, _, _, callback, object)
    probes = probes + 1
    -- Body collisions must not lift the floor to the charger or tractor.
    object[callback](object, 100, x, y-0.01, z, 0.01)
    object[callback](object, 101, x, y-0.02, z, 0.02)
    object[callback](object, 102, x, ground, z, y-ground)
end
dofile("scripts/items/ADS_Cables.lua")
local M = ADS_Cables
local start, finish, direction = {0, 0.8, 0}, {0.35, 1, 0.4}, {0, 0, 1}
local valid = true
local asset = nodes[1]
local function create()
    return M.createCable({ kind = M.KIND.ROPE, adaptive = true,
        startLeadLength = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CABLE_START_LEAD_LENGTH,
        getStart = function() if valid then return unpack(start) end end,
        getEnd = function() return unpack(finish) end,
        getStartDirection = function() return unpack(direction) end,
        getFloorIgnoreObjects = function() return source, target end })
end
local function near(a, b, label)
    assert(math.abs(a-b) < 1e-8, string.format("%s: expected %g, got %g", label or "value", b, a))
end
local function sample(span, t)
    local a, b = 2*t^3-3*t^2+1, -2*t^3+3*t^2
    local m, n = t^3-2*t^2+t, t^3-t^2
    return a*span.ax+b*span.bx+m*span.tx+n*span.ux,
        a*span.ay+b*span.by+m*span.ty+n*span.uy,
        a*span.az+b*span.bz+m*span.tz+n*span.uz
end
local function check(cable)
    assert(cable.x == nil and cable.ox == nil, "adaptive mode has no Verlet positions or velocity")
    assert(#cable.nodes == 4 and loads == 1, "reuse four curve meshes and one asset")
    near(cable.spans[1].ax, start[1]); near(cable.spans[1].ay, start[2]); near(cable.spans[1].az, start[3])
    near(cable.spans[4].bx, finish[1]); near(cable.spans[4].by, finish[2]); near(cable.spans[4].bz, finish[3])
    near(MathUtil.vector3Length(cable.spans[1].bx-start[1], cable.spans[1].by-start[2], cable.spans[1].bz-start[3]), 0.06)
    for i = 1, 3 do
        local a, b = cable.spans[i], cable.spans[i+1]
        near(a.bx, b.ax); near(a.by, b.ay); near(a.bz, b.az)
    end
    for i = 1, 4 do
        local s = cable.spans[i]
        for step = 0, 40 do
            local x, y, z = sample(s, step/40)
            assert(x == x and y == y and z == z and math.abs(x)+math.abs(y)+math.abs(z) < 100,
                "all curve samples remain finite")
            assert(y >= ground-1e-8, "curve does not sink through the supporting floor")
        end
    end
    assert(cable.length >= MathUtil.vector3Length(finish[1]-start[1], finish[2]-start[2], finish[3]-start[3]))
end
local cable = create()
assert(cable ~= nil)
check(cable)
near(cable.spans[3].by, ground+cable.radius+ADS_Config.CABLES.ADAPTIVE_ROPE.FLOOR_CLEARANCE)
local initial = cable.length
assert(initial < 4, "taking nearby clamps does not spawn the full four metres")
local created = nextNode
for _ = 1, 120 do M.update(16) end
near(cable.length, initial, "static cable starts settled and does not bounce")
assert(nextNode == created, "idle updates do not allocate meshes")
local oldProbes = probes
for _ = 1, 5 do M.update(1) end
assert(probes == oldProbes, "floor raycasts stay behind the existing probe timer")
finish = {4.5, 0.4, -1}
M.update(16)
check(cable)
assert(cable.length > initial and nextNode == created, "moving away extends the same curve immediately")
finish = {0.2, 0.3, 0.3}
M.update(16)
check(cable)
assert(cable.length < initial, "returning closer retracts the surplus without a pile")
start, finish, direction = {2, 1.1, 3}, {2.5, 0.5, 3.5}, {1, 0, 0}
ground = 0.2
M.update(200)
check(cable)
near(cable.spans[1].bx, start[1]+0.06, "outlet direction follows charger rotation")
ground = 0
local height = cable.floorHeight
M.update(200)
assert(cable.floorHeight < height and cable.floorHeight > ground+cable.radius,
    "lowering floor settles smoothly without overshoot")
-- A large connection jump, a vertical lead and a long frame still produce
-- a finite settled curve rather than feeding energy into a rope solver.
start, finish = {0, 0.8, 0}, {0, 0.3, 0.12}
M.update(1000)
check(cable)
-- The shared curve allocator/renderer must keep the oil gun's existing
-- six-span retractable hose and its rubber-atlas texture tiling intact.
local hose = M.createCable({ kind = M.KIND.HOSE, retractable = true, length = 3,
    getStart = function() if valid then return unpack(start) end end,
    getEnd = function() return unpack(finish) end })
assert(hose ~= nil and #hose.nodes == 6 and not hose.adaptive)
M.update(16)
for _, id in ipairs(hose.nodes) do assert(nodes[id].shader.uvScale ~= nil, "hose retains per-span UV tiling") end

local airHose = M.createCable({ kind = M.KIND.HOSE, adaptive = true, startLeadLength = 0.045, endLeadLength = 0.035,
    getStart = function() if valid then return unpack(start) end end,
    getEnd = function() return unpack(finish) end,
    getStartDirection = function() return 0, 0, 1 end,
    getEndDirection = function() return 0, -1, 0 end,
    getFloorIgnoreObjects = function() return source, target end })
assert(airHose ~= nil and #airHose.nodes == 6 and airHose.adaptive)
near(airHose.spans[3].by, ground+airHose.radius+ADS_Config.CABLES.ADAPTIVE_ROPE.FLOOR_CLEARANCE)
near(airHose.spans[6].by, finish[2])
for _, id in ipairs(airHose.nodes) do assert(nodes[id].shader.uvScale[1] > 0, "rubber tiles along the adaptive hose") end
local nearLength = airHose.length
finish = {3, 0.5, 0.7}
M.update(16)
assert(airHose.length > nearLength, "adaptive hose extends when the gun moves away")
near(airHose.spans[6].bx, finish[1])
-- Check the spring axis from the actual shader parameters, including the
-- joints with both flexible tails during take-up and retraction.
local gun = ADS_Config.HAND_TOOLS.AIR_GUN
start, finish = {0, 1.054, 0}, {0, 1.15, 0.4}
local coil = M.createCable({ kind = M.KIND.COIL, length = ADS_Config.CABLES.COIL_REST_LENGTH,
    startLeadLength = gun.COIL_START_LEAD, endLeadLength = gun.COIL_END_LEAD,
    getStart = function() if valid then return unpack(start) end end,
    getEnd = function() return unpack(finish) end,
    getStartDirection = function() return 0, 0, 1 end,
    getEndDirection = function() return 0, -1, 0 end,
    getFloorIgnoreObjects = function() return source, target end })
local spring, first, last = coil.node, coil.nodes[1], coil.nodes[2]
local allocated = nextNode
local function checkSpring()
    M.update(200)
    local mesh = nodes[spring]
    local length, h, radius, scale = unpack(mesh.shader.coilArc)
    assert(length > 1.049 and h > 0 and h <= math.pi + 1e-8)
    assert(radius > 0 and radius <= 0.022 and scale == 1)
    local axis, up = mesh.axis, mesh.up
    near(MathUtil.vector3Length(unpack(axis)), 1)
    near(MathUtil.vector3Length(unpack(up)), 1)
    near(axis[1]*up[1]+axis[2]*up[2]+axis[3]*up[3], 0)
    local a, b = coil.spans[1], coil.spans[2]
    for i, key in ipairs({"x", "y", "z"}) do
        near(a["a"..key], start[i])
        near(a["b"..key], mesh.position[i])
        near(mesh.position[i]+axis[i]*length*math.sin(h)/h, b["a"..key])
        near(b["b"..key], finish[i])
    end
    for i = 0, 100 do
        local angle = h*(i/50-1)
        local y = a.by + length/(2*h) * (axis[2]*(math.sin(angle)+math.sin(h))
            + up[2]*(math.cos(h)-math.cos(angle)))
        assert(y >= ground+radius+0.0045, "compressed spring clears the floor")
    end
    assert(nextNode == allocated)
    return length
end
local short = checkSpring()
for _, z in ipairs({0.14, 0.2, 0.85, 1.05, 2, 6, 8, 2, -1, -6, 0.4}) do
    finish[3] = z
    local length = checkSpring()
    if z == 2 then assert(coil.my > 0.87 and coil.my < 0.90, "about 10 cm of sag at two metres") end
    if z == 8 then assert(length > 7.8) end
    if z == 0.4 then near(length, short) end
end
start, finish = {0, 0.2, 0}, {0.55, 0.2, 0}
checkSpring()
valid = false
M.update(16)
assert(M.getNumCables() == 0 and releases == 2, "lost endpoints remove all curves and release both assets")
assert(not nodes[spring] and not nodes[first] and not nodes[last], "remove coil and both tails")
-- Sample the actual splines and spring arc around the two cart housings.
-- Rotate the cart a quarter turn so the guide must follow its local front.
local originalToLocal = worldToLocal
localToWorld = function(_, x, y, z) return 7+z, y, 4-x end
worldToLocal = function(id, x, y, z)
    if id == 100 then return 4-z, y, x-7 end
    return originalToLocal(id, x, y, z)
end
local charger = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
local function checkCart(isGun, outletX, mains)
    -- The mock loader reuses the same asset root on subsequent loads.
    nodes[1] = asset
    valid = true
    local held = true
    start = {localToWorld(100, outletX, isGun and 1.054 or 0.814, isGun and 0.257 or 0.228)}
    local compressor = isGun or mains and outletX < 0
    if mains then start = {localToWorld(100, outletX, compressor and 0.519 or 0.364, compressor and 0.09 or -0.09)} end
    finish = {localToWorld(100, 0, 1.1, 1)}
    local line = M.createCable({
        kind = isGun and M.KIND.COIL or M.KIND.ROPE, adaptive = not isGun,
        guideRoot = 100, guide = compressor and gun.CASE_GUIDE or charger.CASE_GUIDE, sideOutlet = mains,
        length = isGun and ADS_Config.CABLES.COIL_REST_LENGTH or nil,
        startLeadLength = mains and 0.03 or isGun and gun.COIL_START_LEAD or charger.CABLE_START_LEAD_LENGTH,
        endLeadLength = mains and 0.03 or isGun and gun.COIL_END_LEAD or charger.CABLE_END_LEAD_LENGTH,
        getStart = function() if valid then return unpack(start) end end,
        getEnd = function() return unpack(finish) end,
        getStartDirection = function() if mains then return 0, -1, 0 end return 1, 0, 0 end,
        getEndDirection = function() if held or mains then return 0, -1, 0 end end,
        getFloorIgnoreObjects = function() return source, target end })
    local allocatedAtStart = nextNode
    local function clear(span, wx, wy, wz)
        local x, y, z = worldToLocal(100, wx, wy, wz)
        local inside
        if mains and span <= 2 then
            -- The MC-60 gland is inside its coarse hull, just above the wheel.
            inside = not compressor and y < 0.27 and math.abs(x) < 0.34
        elseif compressor then
            inside = math.abs(x) < 0.24 and math.abs(z) < 0.24 and y < 1.17
        else
            -- The glands themselves are recessed in the sloped front face.
            inside = math.abs(x) < 0.25 and z > -0.27 and z < 0.305 and y < 0.96
                and not (span <= 2 and z >= 0.227 and y >= 0.80)
        end
        -- Wheel and caster envelopes from the carts' belt hulls.
        local ax = math.abs(x)
        if compressor then
            inside = inside or (ax > 0.22 and ax < 0.31 and z > -0.26 and z < -0.03 and y < 0.22)
                or (ax > 0.09 and ax < 0.285 and z > 0.185 and z < 0.38 and y < 0.20)
        else
            inside = inside or (ax > 0.21 and ax < 0.34 and z > -0.31 and z < -0.035 and y < 0.27)
                or (ax > 0.12 and ax < 0.23 and z > 0.28 and z < 0.387 and y < 0.15)
        end
        if inside then
            error(string.format("cart %s span %d intersects at %.3f %.3f %.3f, end %.3f %.3f %.3f",
                tostring(outletX), span, x, y, z, worldToLocal(100, unpack(finish))))
        end
    end
    for _, height in ipairs(isGun and {1.15, 0.85, 1.4} or {1.1, 0.23}) do
        held = height > 0.5
        for _, distance in ipairs({0.48, 0.52, 0.65, 1.05, 3.5, 8}) do
            for step = 0, 63 do
                local angle = step*math.pi/32
                finish = {localToWorld(100, distance*math.sin(angle), height, distance*math.cos(angle))}
                M.update(16)
                for i, span in ipairs(line.spans) do
                    if nodes[line.nodes[i]].visible ~= false then
                        for k = 0, 40 do clear(i, sample(span, k/40)) end
                    end
                end
                if isGun then
                    local mesh = nodes[line.node]
                    local length, h = unpack(mesh.shader.coilArc)
                    for k = 0, 80 do
                        local t = h*(k/40-1)
                        local a = length/(2*h)*(math.sin(t)+math.sin(h))
                        local b = length/(2*h)*(math.cos(h)-math.cos(t))
                        local function coord(i) return mesh.position[i]+mesh.axis[i]*a+mesh.up[i]*b end
                        clear(0, coord(1), coord(2), coord(3))
                    end
                end
            end
        end
    end
    assert(nextNode == allocatedAtStart, "walking around the cart reuses the same meshes")
    valid = false
    M.update(16)
    assert(not nodes[allocatedAtStart] and M.getNumCables() == 0)
end
checkCart(false, -0.128)
checkCart(false, 0.128)
checkCart(true, 0.141)
checkCart(false, 0.2235, true)
checkCart(false, -0.2595, true)
print("ADS_CableAdaptiveLengthTest: PASS")

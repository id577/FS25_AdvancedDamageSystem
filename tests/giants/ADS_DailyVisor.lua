-- Run in GIANTS Editor 10 with FS25 data loaded.
-- ADS_TEST_ROOT = "C:/path/to/FS25_AdvancedDamageSystem"
-- source(ADS_TEST_ROOT .. "/tests/giants/ADS_DailyVisor.lua")

local model = loadI3DFile(assert(ADS_TEST_ROOT) .. "/objects/ivecoDaily/daily.i3d", false, false, true)
assert(model ~= 0, "Failed to load the Daily")
link(getRootNode(), model)

local function check()
    local nodes = {}
    local function collect(node)
        nodes[getName(node)] = node
        for i = 0, getNumOfChildren(node) - 1 do
            collect(getChildAt(node, i))
        end
    end
    collect(model)
    setVisibility(nodes.dailySunVisor, true)

    -- Different sort centres let the wiper sectors draw over the tinted visor
    -- while the rest of the same windscreen is drawn behind it.
    local glass = {getShapeWorldBoundingSphere(nodes.CabExterior_glass)}
    for i = 1, 6 do
        local name = "wipeGlass" .. i
        local sector = {getShapeWorldBoundingSphere(nodes[name])}
        for j = 1, 4 do
            assert(math.abs(sector[j] - glass[j]) < 0.0001, name .. " sorts separately from the windscreen")
        end
    end

    local visor = nodes.visorAcrylic
    local _, _, front = getShapeWorldBoundingSphere(visor)
    assert(front > glass[3], "Visor sorts behind the windscreen from the front")
    local x, y, z, radius = getShapeBoundingSphere(visor)
    local count, vertices = getShapeVertexPositions(visor)
    assert(count > 0)
    for i = 1, count * 3, 3 do
        local dx, dy, dz = vertices[i] - x, vertices[i + 1] - y, vertices[i + 2] - z
        assert(dx * dx + dy * dy + dz * dz <= radius * radius, "Visor extends outside its culling sphere")
    end
end

local ok, message = pcall(check)
delete(model)
assert(ok, message)
print("PASS ADS_DailyVisor")

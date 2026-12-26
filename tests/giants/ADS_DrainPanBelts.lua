-- Run in GIANTS Editor 10 with FS25 data loaded. The engine builds the actual belt mesh.
-- ADS_TEST_ROOT = "C:/path/to/FS25_AdvancedDamageSystem"
-- source(ADS_TEST_ROOT .. "/tests/giants/ADS_DrainPanBelts.lua")

local path = assert(ADS_TEST_ROOT) .. "/objects/drainPan/drainPan"
local tray = createTransformGroup("dailyCargoSlideTest")
link(getRootNode(), tray)

local function check()
    local model = loadI3DFile(path .. ".i3d", false, false, true)
    assert(model ~= 0, "Failed to load DP-18")
    link(tray, model)
    local pan = getChildAt(model, 0)
    local hulls = getChildAt(getChildAt(pan, 3), 0)
    local startNode = createTransformGroup("start")
    local endNode = createTransformGroup("end")
    link(tray, startNode)
    link(startNode, endNode)
    setRotation(startNode, 0, -math.pi / 2, 0)
    setTranslation(endNode, 0, 0, 1.10)

    local function route(offset)
        setTranslation(startNode, 0.55, 0.018, offset)
        local belt = TensionBeltGeometryConstructor.new()
        belt:setWidth(0.045)
        belt:setMaxEdgeLength(0.1)
        belt:setMaterial(getMaterial(pan, 0))
        belt:setUVscale(1)
        belt:setFixedPoints(startNode, endNode)
        belt:setGeometryBias(0.01)
        belt:setLinkNode(tray)
        for i, name in ipairs({"beltBody", "beltTabFront", "beltTabBack"}) do
            local hull = getChildAt(hulls, i - 1)
            assert(getName(hull) == name and getShapeIsCPUMesh(hull), name)
            -- FS25 TensionBelts excludes negative UVs on ordinary cargo.
            belt:addShape(hull, 0, 10, 0, 10)
        end
        local shape, _, length = belt:finalize()
        assert(shape ~= 0, "No belt generated")
        delete(shape)
        return length
    end

    -- Tray-local reproduction. The old hulls gave a straight 1.10 m belt through the bowl.
    setTranslation(pan, 0.08134, 0.00024, 0.18616)
    setRotation(pan, 0, math.rad(129.17), 0)
    assert(route(0.25) > 1.13, "Belt passed through the DP-18 on the Daily slide")
    setTranslation(pan, 0, 0, 0)
    setRotation(pan, 0, 0, 0)
    assert(route(-0.30) > 1.11 and route(0.30) > 1.11, "Belt missed a handle")
    setRotation(pan, 0, math.rad(45), 0)
    assert(math.abs(route(0.36) - 1.10) < 0.001, "Belt caught an empty corner")
end

local ok, message = pcall(check)
delete(tray)
assert(ok, message)
print("PASS ADS_DrainPanBelts")

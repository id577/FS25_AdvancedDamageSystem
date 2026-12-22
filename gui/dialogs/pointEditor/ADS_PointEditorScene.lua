-- ==========================================================
--                    POINT EDITOR SCENE
-- ==========================================================
-- Load a shop preview so skinned meshes retain transforms across components.
-- Draw the preview with the active game camera, with GUI panels framing the view.
ADS_PointEditorScene = ADS_PointEditorScene or {}
local M = ADS_PointEditorScene

local FOV = math.rad(42)
local NEAR_CLIP = 0.035
local HALF_FOV_TAN = math.tan(FOV * 0.5)
local POLE_LIMIT = math.rad(87)
local SHOWROOM_FILENAME = "data/store/ui/shop.i3d"
local PREVIEW_Y = -100

local function findPreviewNode(source, frames)
    if frames[source] ~= nil then return frames[source] end
    local parent = getParent(source)
    if parent == 0 or parent == getRootNode() then return nil end
    local previewParent = findPreviewNode(parent, frames)
    if previewParent == nil then return nil end
    for i = 0, getNumOfChildren(parent) - 1 do
        if getChildAt(parent, i) == source and i < getNumOfChildren(previewParent) then
            local child = getChildAt(previewParent, i)
            if getName(source) == getName(child) then
                frames[source] = child
                return child
            end
            return nil
        end
    end
end

local function deletePreview(vehicle)
    if not vehicle.isDeleted and not vehicle.isDeleting and not vehicle.markedForDeletion then
        vehicle:delete(true)
    end
end

-- Missing shop nodes are displayed in root space. Freeze the inverse transform
-- at binding time so a moving source (steering, folding) cannot change an edit.
local function captureSaveTransform(root, node)
    local origin = {localToLocal(root, node, 0, 0, 0)}
    local function axis(x, y, z)
        local a, b, c = localToLocal(root, node, x, y, z)
        return {a - origin[1], b - origin[2], c - origin[3]}
    end
    return {origin, axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1)}
end

function M.getSavePosition(point)
    local x, y, z = unpack(point.xyz)
    if point.saveTransform == nil then return x, y, z end
    local origin, a, b, c = unpack(point.saveTransform)
    return origin[1] + x*a[1] + y*b[1] + z*c[1],
        origin[2] + x*a[2] + y*b[2] + z*c[2],
        origin[3] + x*a[3] + y*b[3] + z*c[3]
end

function M.bindPoints(scene, vehicle, points)
    for _, point in ipairs(points) do
        local source = point.sourceNode
        if entityExists(source) then
            point.node = findPreviewNode(source, scene.frames)
            if point.node == nil then
                point.node = scene.preview.rootNode
                point.original = {localToLocal(source, vehicle.rootNode, unpack(point.original))}
                point.saveTransform = captureSaveTransform(vehicle.rootNode, source)
            end
        else
            point.node, point.original = scene.preview.rootNode, point.rootPosition
            point.saveAnchor = nil
        end
        point.xyz = {unpack(point.original)}
        point.sourceNode, point.rootPosition = nil, nil
    end
end

local function finishLoading(_, vehicles, state, scene)
    if scene.mission ~= g_currentMission then return end
    local source, points = scene.source, scene.points
    scene.loading, scene.source, scene.points = false, nil, nil
    local preview = vehicles[1]
    if scene.closed or state ~= VehicleLoadingState.OK or preview == nil or source == nil
        or source.rootNode == nil or source.isDeleted then
        for _, vehicle in ipairs(vehicles) do deletePreview(vehicle) end
        return
    end
    for i = 2, #vehicles do deletePreview(vehicles[i]) end
    scene.preview = preview
    preview:removeFromPhysics()
    scene.root = createTransformGroup("adsPointEditorScene")
    link(getRootNode(), scene.root)
    setTranslation(scene.root, 0, PREVIEW_Y, 0)

    local frames, transforms = {[source.rootNode] = preview.rootNode}, {}
    for i, component in ipairs(preview.components) do
        local node = component.node
        local original = source.components[i]
        if original ~= nil then frames[original.node] = node end
        transforms[i] = {
            position = {localToLocal(node, preview.rootNode, 0, 0, 0)},
            rotation = {localRotationToLocal(node, preview.rootNode, 0, 0, 0)}
        }
    end
    -- Reparent the intact components after capturing all transforms. Their
    -- skin bindings still reference the nodes originally loaded by FS25.
    for i, component in ipairs(preview.components) do
        link(scene.root, component.node)
        setTranslation(component.node, unpack(transforms[i].position))
        setRotation(component.node, unpack(transforms[i].rotation))
    end
    preview:setVisibility(true)

    scene.frames = frames
    M.bindPoints(scene, source, points)

    local size = preview.size or source.size or {}
    scene.height = math.max(size.height or 2, 0.5)
    -- The root can be at the front axle, well away from the centre of the body.
    scene.centerX, scene.centerZ = size.widthOffset or 0, size.lengthOffset or 0
    scene.radius = math.max(size.width or 2, scene.height, size.length or 4) * 0.5
    scene.camera = createCamera("adsPointEditorCamera", FOV, NEAR_CLIP, math.max(80, scene.radius * 18))
    if scene.camera == nil or scene.camera == 0 then
        M.close(scene)
        return nil
    end
    link(scene.root, scene.camera)

    local showroom, request = g_i3DManager:loadSharedI3DFile(SHOWROOM_FILENAME, false, false)
    scene.showroomRequest = request ~= 0 and request or nil
    if showroom ~= nil and showroom ~= 0 then
        scene.showroom = showroom
        link(scene.root, showroom)
    end

    local lightDistance = math.max(scene.radius * 2, 4)
    for _, light in ipairs({{-1, 1, 1, 1.8}, {1, 0.4, -1, 1.1}, {0, -1, 0.6, 0.9}}) do
        local node = createLightSource("adsPointEditorLight", LightType.SPOT,
            light[4], light[4], light[4], lightDistance * 4)
        if node ~= nil and node ~= 0 then
            link(scene.root, node)
            setTranslation(node, light[1] * lightDistance, light[2] * lightDistance, light[3] * lightDistance)
            local dx, dy, dz = MathUtil.vector3Normalize(light[1], light[2], light[3])
            setDirection(node, dx, dy, dz, 0, 1, 0)
            setLightConeAngle(node, math.rad(110))
        end
    end
    M.resetView(scene)
end

function M.open(vehicle, points)
    local item = g_storeManager:getItemByXMLFilename(vehicle.configFileName)
    if item == nil then return nil end
    for _, point in ipairs(points) do
        point.rootPosition = {localToLocal(point.sourceNode, vehicle.rootNode, unpack(point.original))}
    end

    local data = VehicleLoadingData.new()
    data:setStoreItem(item)
    data:setConfigurations(vehicle.configurations)
    data:setConfigurationData(vehicle.configurationData)
    data:setPropertyState(VehiclePropertyState.SHOP_CONFIG)
    data:setIsRegistered(false)
    data:setIsSaved(false)
    data:setAddToPhysics(false)
    data:setIgnoreShopOffset(true)
    data:setPosition(0, PREVIEW_Y, 0)
    data:setRotation(0, 0, 0)
    data:setCustomParameter("adsPointEditorPreview", true)
    local scene = {mission = g_currentMission, source = vehicle, points = points, loading = true}
    data:load(finishLoading, nil, scene)
    return scene
end

function M.close(scene)
    if scene == nil then return end
    scene.closed, scene.source, scene.points, scene.frames = true, nil, nil, nil
    if scene.active then
        if g_cameraManager:getActiveCamera() == scene.camera and scene.previousCamera ~= nil then
            g_cameraManager:setActiveCamera(scene.previousCamera)
        end
        g_cameraManager:removeCamera(scene.camera)
        scene.active, scene.previousCamera = false, nil
    end
    if scene.preview ~= nil then deletePreview(scene.preview) end
    if scene.root ~= nil then delete(scene.root) end
    if scene.showroomRequest ~= nil then g_i3DManager:releaseSharedI3DFile(scene.showroomRequest) end
    scene.preview, scene.root, scene.camera, scene.showroom, scene.showroomRequest = nil, nil, nil, nil, nil
end

function M.setViewport(scene, pos, size)
    local x, y, w, h = pos[1], pos[2], size[1], size[2]
    if w <= 0 or h <= 0 then return end
    local aspect = g_pixelSizeY / g_pixelSizeX
    if x == scene.viewX and y == scene.viewY and w == scene.viewW and h == scene.viewH
        and aspect == scene.aspect then return end

    scene.viewX, scene.viewY, scene.viewW, scene.viewH = x, y, w, h
    scene.width, scene.heightPixels, scene.aspect = w / g_pixelSizeX, h / g_pixelSizeY, aspect
    if not scene.active then
        M.resetView(scene)
        scene.previousCamera = g_cameraManager:getActiveCamera()
        g_cameraManager:addCamera(scene.camera, nil, false)
        g_cameraManager:setActiveCamera(scene.camera)
        scene.active = true
    else
        M.updateCamera(scene)
    end
end

function M.updateCamera(scene)
    local horizontal = math.cos(scene.pitch)
    local bx = math.sin(scene.yaw) * horizontal
    local by = math.sin(scene.pitch)
    local bz = math.cos(scene.yaw) * horizontal
    local target = scene.target
    -- Move the camera across its view plane to frame the model in the area
    -- not occupied by the HUD. Both picking and projection use the full camera.
    setDirection(scene.camera, bx, by, bz, 0, 1, 0)
    local sx, sy, sz = 0, 0, 0
    if scene.viewW ~= nil then
        local scale = 2 * scene.distance * HALF_FOV_TAN
        sx, sy, sz = localDirectionToWorld(scene.camera,
            (0.5 - scene.viewX - scene.viewW * 0.5) * scale * scene.aspect,
            (0.5 - scene.viewY - scene.viewH * 0.5) * scale, 0)
    end
    local y = target[2] + by * scene.distance + sy
    setTranslation(scene.camera, target[1] + bx * scene.distance + sx, y,
        target[3] + bz * scene.distance + sz)
    if scene.showroom ~= nil then
        -- The showroom floor would otherwise block the view of low service points.
        local show = y > NEAR_CLIP
        if show ~= scene.showroomVisible then
            setVisibility(scene.showroom, show)
            scene.showroomVisible = show
        end
    end
end

function M.resetView(scene)
    scene.target = {scene.centerX or 0, scene.height * 0.48, scene.centerZ or 0}
    scene.yaw, scene.pitch = math.rad(34), math.rad(15)
    local framing = math.min((scene.viewW or 1) * (scene.aspect or 1), scene.viewH or 1)
    scene.distance = scene.radius * (1 + 1 / (HALF_FOV_TAN * framing))
    M.updateCamera(scene)
end

function M.moveCamera(scene, dx, dy, pan)
    if pan then
        local scale = scene.distance * HALF_FOV_TAN * 2
        local x, y, z = localDirectionToWorld(scene.camera,
            -dx * scene.viewW * scene.aspect * scale, -dy * scene.viewH * scale, 0)
        scene.target = {scene.target[1] + x, scene.target[2] + y, scene.target[3] + z}
    else
        scene.yaw = (scene.yaw - dx * 5) % (2 * math.pi)
        scene.pitch = math.clamp(scene.pitch + dy * 4, -POLE_LIMIT, POLE_LIMIT)
    end
    M.updateCamera(scene)
end

function M.zoom(scene, factor)
    scene.distance = math.clamp(scene.distance * factor, 0.16, scene.radius * 14)
    M.updateCamera(scene)
end

function M.worldPosition(point)
    return localToWorld(point.node, unpack(point.xyz))
end

function M.focus(scene, point)
    scene.target = {worldToLocal(scene.root, M.worldPosition(point))}
    scene.distance = math.max(0.65, scene.radius * 0.6)
    M.updateCamera(scene)
end

function M.project(scene, x, y, z)
    local _, _, cameraZ = worldToLocal(scene.camera, x, y, z)
    if cameraZ >= -NEAR_CLIP then return nil end
    local u, v = projectToCamera(scene.camera, scene.aspect, x, y, z)
    return (u - scene.viewX) / scene.viewW, (v - scene.viewY) / scene.viewH
end

local function getAxis(node, axis)
    local x, y, z = localToWorld(node, axis == 1 and 1 or 0, axis == 2 and 1 or 0, axis == 3 and 1 or 0)
    local ox, oy, oz = getWorldTranslation(node)
    return x - ox, y - oy, z - oz
end

local function intersectDragPlane(scene, drag, x, y)
    x, y = scene.viewX + x * scene.viewW, scene.viewY + y * scene.viewH
    local rx, ry, rz = localDirectionToWorld(scene.camera,
        (2 * x - 1) * scene.aspect * HALF_FOV_TAN, (2 * y - 1) * HALF_FOV_TAN, -1)
    local cx, cy, cz = getWorldTranslation(scene.camera)
    local nx, ny, nz = unpack(drag.normal)
    local denominator = nx * rx + ny * ry + nz * rz
    if denominator >= -0.02 then return nil end
    local px, py, pz = drag.x - cx, drag.y - cy, drag.z - cz
    local distance = (nx * px + ny * py + nz * pz) / denominator
    if distance <= 0 then return nil end
    return ((distance * rx - px) * drag.ax + (distance * ry - py) * drag.ay
        + (distance * rz - pz) * drag.az) / drag.axisScale
end

function M.beginDrag(scene, point, axis, mouseX, mouseY)
    local ax, ay, az = getAxis(point.node, axis)
    local axisScale = math.sqrt(ax * ax + ay * ay + az * az)
    if axisScale < 0.0001 then return nil end
    ax, ay, az = ax / axisScale, ay / axisScale, az / axisScale
    local x, y, z = M.worldPosition(point)
    local cx, cy, cz = getWorldTranslation(scene.camera)
    local nx, ny, nz = cx - x, cy - y, cz - z
    local dot = nx * ax + ny * ay + nz * az
    nx, ny, nz = nx - dot * ax, ny - dot * ay, nz - dot * az
    local length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length <= math.abs(dot) * 0.08 or length < 0.0001 then return nil end
    local drag = {point = point, axis = axis, original = point.xyz[axis], x = x, y = y, z = z,
        normal = {nx / length, ny / length, nz / length}, axisScale = axisScale, ax = ax, ay = ay, az = az}
    drag.start = intersectDragPlane(scene, drag, mouseX, mouseY)
    return drag.start ~= nil and drag or nil
end

function M.drag(scene, drag, x, y)
    local shifted = intersectDragPlane(scene, drag, x, y)
    if shifted ~= nil then
        drag.point.xyz[drag.axis] = drag.original + shifted - drag.start
    end
end

function M.axisEnd(scene, point, axis, worldLength)
    local dx, dy, dz = getAxis(point.node, axis)
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.0001 then return nil end
    local x, y, z = M.worldPosition(point)
    local scale = worldLength / length
    return M.project(scene, x + dx * scale, y + dy * scale, z + dz * scale)
end

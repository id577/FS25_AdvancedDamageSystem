-- ==========================================================
--                           CABLES
-- ==========================================================
-- Visual cables and hoses between two moving points (charger leads, gun hoses,
-- coiled air hoses). The meshes of objects/cables/cables.i3d are bent on the GPU
-- by the vehicleShader variation localCatmullRom, the same technique as the
-- base game connection hoses: the mesh z (0..1 m) is the curve parameter and the
-- curve runs cv1 -> (cv2) -> cv3 in the shape's local space, cv0 / cv4 steer the
-- end tangents. Lua only places the shape node and writes a few vectors.
--   ROPE - a chain of short segments driven by a small verlet simulation: it
--          sags, lies on the floor and is dragged along by its ends.
--   COIL - one coiled-hose mesh between the ends. A longer curve stretches the
--          coil, a short distance makes it hang in an arc.
--   HOSE - the same rope simulation with the base game's 20 mm rubber hose.
--          Retractable hoses instead use smooth curves with straight port exits,
--          adaptive length and limited sag; excess hose stays on the dispenser.
-- Visual only and client side: nothing is saved or synchronized.

ADS_Cables = ADS_Cables or {}

local M = ADS_Cables
local modDirectory = g_currentModDirectory

M.KIND = {
    ROPE = "rope",
    COIL = "coil",
    HOSE = "hose"
}

local assets = {}
local cables = {}
local floorProbe = { best = math.huge, ignore = nil }
local floorMask = nil

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function config()
    return ADS_Config.CABLES
end

local function findNodeByName(node, name)
    if getName(node) == name then
        return node
    end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findNodeByName(getChildAt(node, i), name)
        if found ~= nil then
            return found
        end
    end
    return nil
end

local function isNodeInside(node, ancestor)
    while node ~= nil and node ~= 0 do
        if node == ancestor then
            return true
        end
        node = getParent(node)
    end
    return false
end

-- ----------------------------------------------------------
--                       MESH ASSET
-- ----------------------------------------------------------

local function acquireAsset(kind)
    local cfg = config()
    local filename = Utils.getFilename(cfg.MESH_FILES[kind] or cfg.FILENAME, modDirectory)
    local asset = assets[filename]
    if asset ~= nil then
        return asset
    end

    local root, requestId = g_i3DManager:loadSharedI3DFile(filename, false, false)
    if root == nil or root == 0 then
        if requestId ~= nil then
            g_i3DManager:releaseSharedI3DFile(requestId)
        end
        Logging.warning("ADS_Cables: unable to load '%s'", filename)
        return nil
    end

    asset = { root = root, requestId = requestId, templates = {} }
    assets[filename] = asset
    for meshKind, nodeName in pairs(cfg.MESH_NODES) do
        if Utils.getFilename(cfg.MESH_FILES[meshKind] or cfg.FILENAME, modDirectory) == filename then
            asset.templates[meshKind] = findNodeByName(root, nodeName)
            if asset.templates[meshKind] == nil then
                Logging.warning("ADS_Cables: mesh '%s' not found in '%s'", nodeName, filename)
            end
        end
    end
    return asset
end

local function releaseAsset()
    for filename, asset in pairs(assets) do
        if asset.root ~= nil and entityExists(asset.root) then
            delete(asset.root)
        end
        if asset.requestId ~= nil then
            g_i3DManager:releaseSharedI3DFile(asset.requestId)
        end
        assets[filename] = nil
    end
end

local function createShape(kind, color, diameterScale, segmentLength)
    local loaded = acquireAsset(kind)
    local template = loaded ~= nil and loaded.templates[kind] or nil
    if template == nil then
        return nil
    end

    local node = clone(template, false, false, false)
    link(getRootNode(), node)
    setShaderParameter(node, "colorScale", color[1], color[2], color[3], 0, false)
    -- Mesh length is 1 m: the whole mesh is spread over the curve whatever its length.
    setShaderParameter(node, "lengthAndDiameter", 1, diameterScale, 0, 0, false)
    setShaderParameter(node, "cv1", 0, 0, 0, 0, false)
    setShaderParameter(node, "cv2", 0, 0, 0, 0, false)
    if kind == M.KIND.HOSE then
        -- Use the plain rubber strip of the vanilla atlas; repeat along the
        -- physical segment rather than stretching a metre of texture onto it.
        setShaderParameter(node, "uvScale", segmentLength, 0.125, 0, 0, false)
        setShaderParameter(node, "offsetUV", 0, 0, 0, 0, false)
    end
    return node
end

-- ----------------------------------------------------------
--                       CURVE SETUP
-- ----------------------------------------------------------

--- Places the shape at a with local +Z towards b. The axis is tilted a hair off
--- the chord: the shader's frame is undefined for a tangent exactly along +Z.
local function orientNode(node, ax, ay, az, bx, by, bz, tilt)
    setTranslation(node, ax, ay, az)
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local length = MathUtil.vector3Length(dx, dy, dz)
    if length < 0.0001 then
        dx, dy, dz, length = 0, 0, 1, 1
    end
    local ux, uy, uz = 0, 1, 0
    if math.abs(dy) > 0.98 * length then
        ux, uy, uz = 1, 0, 0
    end
    local t = tilt * length
    setDirection(node, dx + ux * t, dy + uy * t, dz + uz * t, ux, uy, uz)
end

local function setControlPoint(node, name, wx, wy, wz)
    local x, y, z = worldToLocal(node, wx, wy, wz)
    setShaderParameter(node, name, x, y, z, 0, false)
end

-- ----------------------------------------------------------
--                         FLOOR
-- ----------------------------------------------------------

local function getFloorMask()
    if floorMask ~= nil then
        return floorMask or nil
    end
    floorMask = false
    if CollisionFlag ~= nil and bitOR ~= nil then
        local mask = 0
        for _, name in ipairs({ "DEFAULT", "STATIC_OBJECT", "TERRAIN", "BUILDING", "ROAD", "DYNAMIC_OBJECT", "VEHICLE", "TREE" }) do
            if type(CollisionFlag[name]) == "number" then
                mask = bitOR(mask, CollisionFlag[name])
            end
        end
        if mask ~= 0 then
            floorMask = mask
        end
    end
    return floorMask or nil
end

function M.onFloorRaycast(_, hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    local ignore = floorProbe.ignore
    if ignore ~= nil and (isNodeInside(hitActorId, ignore) or isNodeInside(hitShapeId, ignore)) then
        return true
    end
    if distance < floorProbe.best then
        floorProbe.best = distance
    end
    return true
end

--- Height of the surface under a point: buildings, objects and the terrain.
local function probeFloor(x, y, z)
    local cfg = config()
    local startY = y + cfg.FLOOR_PROBE_UP
    floorProbe.best = math.huge
    floorProbe.ignore = g_localPlayer ~= nil and g_localPlayer.rootNode or nil
    raycastAll(x, startY, z, 0, -1, 0, cfg.FLOOR_PROBE_UP + cfg.FLOOR_PROBE_DOWN, "onFloorRaycast", M, getFloorMask(), false, true)
    floorProbe.ignore = nil

    local floorY = -math.huge
    if floorProbe.best ~= math.huge then
        floorY = startY - floorProbe.best
    end
    if g_terrainNode ~= nil and g_terrainNode ~= 0 then
        floorY = math.max(floorY, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z))
    end
    return floorY
end

-- ==========================================================
--                           ROPE
-- ==========================================================

local function createRope(cable, cfg)
    local length = math.max(cable.length, 0.2)
    local segments = math.max(math.ceil(length / cfg.SEGMENT_LENGTH), 2)
    cable.numPoints = segments + 1
    cable.segmentLength = length / segments
    cable.x, cable.y, cable.z = {}, {}, {}
    cable.ox, cable.oy, cable.oz = {}, {}, {}
    cable.floor = {}
    cable.nodes = {}

    -- Start on the straight line between the ends with a little sag; the
    -- simulation settles it within a few frames.
    local n = cable.numPoints
    for i = 1, n do
        local t = (i - 1) / (n - 1)
        local x = cable.ax + (cable.bx - cable.ax) * t
        local y = cable.ay + (cable.by - cable.ay) * t - math.sin(t * math.pi) * length * 0.15
        local z = cable.az + (cable.bz - cable.az) * t
        cable.x[i], cable.y[i], cable.z[i] = x, y, z
        cable.ox[i], cable.oy[i], cable.oz[i] = x, y, z
        cable.floor[i] = probeFloor(x, y, z)
    end

    for i = 1, segments do
        local node = createShape(cable.kind, cable.color, cable.diameterScale, cable.segmentLength)
        if node == nil then
            return false
        end
        cable.nodes[i] = node
    end
    return true
end

local function simulateRope(cable, dtS, cfg)
    local x, y, z = cable.x, cable.y, cable.z
    local ox, oy, oz = cable.ox, cable.oy, cable.oz
    local n = cable.numPoints
    local gravity = cfg.GRAVITY * dtS * dtS
    local damping = cfg.DAMPING

    for i = 2, n - 1 do
        local vx = (x[i] - ox[i]) * damping
        local vy = (y[i] - oy[i]) * damping
        local vz = (z[i] - oz[i]) * damping
        ox[i], oy[i], oz[i] = x[i], y[i], z[i]
        x[i], y[i], z[i] = x[i] + vx, y[i] + vy - gravity, z[i] + vz
    end
    x[1], y[1], z[1] = cable.ax, cable.ay, cable.az
    x[n], y[n], z[n] = cable.bx, cable.by, cable.bz

    local rest = cable.segmentLength
    local radius = cable.radius
    for _ = 1, cfg.ITERATIONS do
        for i = 1, n - 1 do
            local wa = (i == 1) and 0 or 1
            local wb = (i + 1 == n) and 0 or 1
            local total = wa + wb
            if total > 0 then
                local dx, dy, dz = x[i + 1] - x[i], y[i + 1] - y[i], z[i + 1] - z[i]
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                if d > 0.000001 then
                    local k = (d - rest) / d / total
                    x[i], y[i], z[i] = x[i] + dx * k * wa, y[i] + dy * k * wa, z[i] + dz * k * wa
                    x[i + 1], y[i + 1], z[i + 1] = x[i + 1] - dx * k * wb, y[i + 1] - dy * k * wb, z[i + 1] - dz * k * wb
                end
            end
        end
        for i = 2, n - 1 do
            local minY = cable.floor[i] + radius
            if y[i] < minY then
                y[i] = minY
            end
        end
    end

    -- Points lying on the floor lose most of their horizontal speed instead of sliding.
    local friction = cfg.FLOOR_FRICTION
    for i = 2, n - 1 do
        if y[i] <= cable.floor[i] + radius + 0.002 then
            ox[i] = ox[i] + (x[i] - ox[i]) * friction
            oz[i] = oz[i] + (z[i] - oz[i]) * friction
            oy[i] = y[i]
        end
    end
end

local function drawRope(cable, cfg)
    local x, y, z = cable.x, cable.y, cable.z
    local n = cable.numPoints
    for i = 1, n - 1 do
        local node = cable.nodes[i]
        orientNode(node, x[i], y[i], z[i], x[i + 1], y[i + 1], z[i + 1], cfg.AXIS_TILT)

        local px, py, pz
        if i > 1 then
            px, py, pz = x[i - 1], y[i - 1], z[i - 1]
        else
            px, py, pz = 2 * x[1] - x[2], 2 * y[1] - y[2], 2 * z[1] - z[2]
        end
        local qx, qy, qz
        if i + 2 <= n then
            qx, qy, qz = x[i + 2], y[i + 2], z[i + 2]
        else
            qx, qy, qz = 2 * x[n] - x[n - 1], 2 * y[n] - y[n - 1], 2 * z[n] - z[n - 1]
        end

        setControlPoint(node, "cv0", px, py, pz)
        setControlPoint(node, "cv3", x[i + 1], y[i + 1], z[i + 1])
        setControlPoint(node, "cv4", qx, qy, qz)
    end
end

local function probeRopeFloor(cable)
    for i = 2, cable.numPoints - 1 do
        cable.floor[i] = probeFloor(cable.x[i], cable.y[i], cable.z[i])
    end
end

-- ==========================================================
--                     RETRACTABLE HOSE
-- ==========================================================

local function createRetractableHose(cable)
    cable.nodes, cable.spans, cable.floor = {}, {}, {}
    for i = 1, 6 do
        cable.spans[i] = {}
        local node = createShape(M.KIND.HOSE, cable.color, cable.diameterScale, 1)
        if node == nil then
            return false
        end
        cable.nodes[i] = node
    end
    return true
end

local function hoseDirection(callback, dx, dy, dz)
    if callback ~= nil then
        local x, y, z = callback()
        if x ~= nil then
            local length = MathUtil.vector3Length(x, y, z)
            if length > 0.0001 then
                return x / length, y / length, z / length
            end
        end
    end
    return dx, dy, dz
end

local function setHoseSpan(span, ax, ay, az, bx, by, bz, tx, ty, tz, ux, uy, uz)
    span.ax, span.ay, span.az = ax, ay, az
    span.bx, span.by, span.bz = bx, by, bz
    span.tx, span.ty, span.tz = tx, ty, tz
    span.ux, span.uy, span.uz = ux, uy, uz
end

local function sampleHoseSpan(span, t)
    local t2, t3 = t * t, t * t * t
    local a, b = 2 * t3 - 3 * t2 + 1, -2 * t3 + 3 * t2
    local m, n = t3 - 2 * t2 + t, t3 - t2
    return a * span.ax + b * span.bx + m * span.tx + n * span.ux,
        a * span.ay + b * span.by + m * span.ty + n * span.uy,
        a * span.az + b * span.bz + m * span.tz + n * span.uz
end

local function drawHoseSpan(node, span)
    local dx, dy, dz = span.bx - span.ax, span.by - span.ay, span.bz - span.az
    local nx, ny, nz = dy * span.tz - dz * span.ty, dz * span.tx - dx * span.tz, dx * span.ty - dy * span.tx
    if MathUtil.vector3Length(nx, ny, nz) < 0.0001 then
        nx, ny, nz = dy * span.uz - dz * span.uy, dz * span.ux - dx * span.uz, dx * span.uy - dy * span.ux
    end
    if MathUtil.vector3Length(nx, ny, nz) < 0.0001 then
        nx, ny, nz = -dz, 0, dx
        if MathUtil.vector3Length(nx, ny, nz) < 0.0001 then nx, ny, nz = 1, 0, 0 end
    end
    local normalLength = MathUtil.vector3Length(nx, ny, nz)
    local upX, upY = 0, 1
    if math.abs(ny) > 0.98 * normalLength then upX, upY = 1, 0 end
    setTranslation(node, span.ax, span.ay, span.az)
    -- The shader rotates from local +Z to the tangent using a cross product.
    -- Keep +Z normal to the bend plane so it cannot meet that singular axis
    -- in the middle of an arc, even as the gun turns through a straight pose.
    setDirection(node, nx, ny, nz, upX, upY, 0)
    -- Convert Hermite endpoint tangents to the shader's single Catmull-Rom
    -- span (cv2 == 0). This preserves the direction at every mesh joint.
    setControlPoint(node, "cv0", span.bx - 2 * span.tx, span.by - 2 * span.ty, span.bz - 2 * span.tz)
    setControlPoint(node, "cv3", span.bx, span.by, span.bz)
    setControlPoint(node, "cv4", span.ax + 2 * span.ux, span.ay + 2 * span.uy, span.az + 2 * span.uz)

    local length = 0
    local px, py, pz = span.ax, span.ay, span.az
    for i = 1, 4 do
        local x, y, z = sampleHoseSpan(span, i / 4)
        length = length + MathUtil.vector3Length(x - px, y - py, z - pz)
        px, py, pz = x, y, z
    end
    setShaderParameter(node, "uvScale", length, 0.125, 0, 0, false)
    return length
end

local function drawRetractableHose(cable, dt, probe, cfg)
    local hoseConfig = cfg.RETRACTABLE_HOSE
    local ax, ay, az, bx, by, bz = cable.ax, cable.ay, cable.az, cable.bx, cable.by, cable.bz
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local chord = MathUtil.vector3Length(dx, dy, dz)
    for _, node in ipairs(cable.nodes) do setVisibility(node, chord > 0.0001) end
    if chord <= 0.0001 then
        cable.length = 0
        return
    end
    dx, dy, dz = dx / chord, dy / chord, dz / chord
    -- Both callbacks point OUT of their fitting, towards the hose.
    local sx, sy, sz = hoseDirection(cable.getStartDirection, dx, dy, dz)
    local ex, ey, ez = hoseDirection(cable.getEndDirection, -dx, -dy, -dz)
    local lead = math.min(hoseConfig.LEAD_LENGTH, chord * 0.1)
    local bend = math.min(hoseConfig.BEND_LENGTH, chord * 0.15)
    local handle = bend * 3
    local lx, ly, lz = ax + sx * lead, ay + sy * lead, az + sz * lead
    local rx, ry, rz = bx + ex * lead, by + ey * lead, bz + ez * lead
    -- Separate the short port bends from the long hanging span. Otherwise a
    -- long span would pull a backwards-facing fitting into a very tight U-turn.
    local startTurn = math.max(0, -(sx * dx + sy * dy + sz * dz))
    local endTurn = math.max(0, ex * dx + ey * dy + ez * dz)
    local sideX, sideZ = dz, -dx
    local sideLength = math.sqrt(sideX * sideX + sideZ * sideZ)
    if sideLength < 0.0001 then sideX, sideZ, sideLength = 1, 0, 1 end
    sideX, sideZ = sideX / sideLength, sideZ / sideLength
    local bow = math.min(hoseConfig.TURN_CLEARANCE, bend) * 2
    local px, py, pz = lx + (sx + dx) * bend + sideX * bow * startTurn,
        ly + (sy + dy) * bend, lz + (sz + dz) * bend + sideZ * bow * startTurn
    local qx, qy, qz = rx + (ex - dx) * bend + sideX * bow * endTurn,
        ry + (ey - dy) * bend, rz + (ez - dz) * bend + sideZ * bow * endTurn
    local mx, my, mz = (px + qx) / 2, (py + qy) / 2, (pz + qz) / 2
    local vx, vy, vz = (qx - px) / 2, (qy - py) / 2, (qz - pz) / 2
    local mainTangent = MathUtil.vector3Length(vx, vy, vz)
    local spans = cable.spans
    setHoseSpan(spans[1], ax, ay, az, lx, ly, lz, sx * lead, sy * lead, sz * lead, sx * lead, sy * lead, sz * lead)
    setHoseSpan(spans[2], lx, ly, lz, px, py, pz, sx * handle, sy * handle, sz * handle, dx * handle, dy * handle, dz * handle)
    setHoseSpan(spans[3], px, py, pz, mx, my, mz, dx * mainTangent, dy * mainTangent, dz * mainTangent, vx, vy, vz)
    setHoseSpan(spans[4], mx, my, mz, qx, qy, qz, vx, vy, vz, dx * mainTangent, dy * mainTangent, dz * mainTangent)
    setHoseSpan(spans[5], qx, qy, qz, rx, ry, rz, dx * handle, dy * handle, dz * handle, -ex * handle, -ey * handle, -ez * handle)
    setHoseSpan(spans[6], rx, ry, rz, bx, by, bz, -ex * lead, -ey * lead, -ez * lead, -ex * lead, -ey * lead, -ez * lead)

    local sag = math.min(hoseConfig.MAX_SAG, chord * hoseConfig.SAG_RATIO)
    local sampleIndex = 0
    for spanIndex = 3, 4 do
        for i = 1, 4 do
            local t = i / 4
            local weight = t * t * (3 - 2 * t)
            if spanIndex == 4 then weight = 1 - weight end
            if weight > 0 then
                sampleIndex = sampleIndex + 1
                local x, y, z = sampleHoseSpan(spans[spanIndex], t)
                if probe or cable.floor[sampleIndex] == nil then
                    cable.floor[sampleIndex] = probeFloor(x, y, z)
                end
                -- Sag changes these samples linearly. Limit the entire curve
                -- before drawing, rather than clamping points into sharp elbows.
                sag = math.min(sag, math.max(0,
                    (y - cable.floor[sampleIndex] - hoseConfig.FLOOR_CLEARANCE - cable.radius) / weight))
            end
        end
    end
    local blend = 1 - math.exp(-math.max(dt, 0) / hoseConfig.SAG_RESPONSE_MS)
    cable.sag = math.min(sag, (cable.sag or sag) + (sag - (cable.sag or sag)) * blend)
    spans[3].by = spans[3].by - cable.sag
    spans[4].ay = spans[4].ay - cable.sag
    cable.length = 0
    for i = 1, 6 do
        cable.length = cable.length + drawHoseSpan(cable.nodes[i], spans[i])
    end
end

-- ==========================================================
--                           COIL
-- ==========================================================

local function createCoil(cable)
    cable.node = createShape(M.KIND.COIL, cable.color, cable.diameterScale)
    cable.midFloor = -math.huge
    return cable.node ~= nil
end

--- A coiled hose is stiff enough to run almost straight when pulled and hangs in
--- an arc whose length is about the closed coil when the ends come closer.
local function drawCoil(cable, cfg)
    local ax, ay, az = cable.ax, cable.ay, cable.az
    local bx, by, bz = cable.bx, cable.by, cable.bz
    local chord = MathUtil.vector3Length(bx - ax, by - ay, bz - az)
    local rest = cable.length
    local sag = cfg.COIL_TAUT_SAG * chord
    if chord < rest then
        -- Parabolic arc length ~ chord + 8/3 * sag^2 / chord, solved for sag.
        sag = math.max(sag, math.sqrt(0.375 * chord * (rest - chord)))
    end

    local mx, my, mz = (ax + bx) * 0.5, (ay + by) * 0.5 - sag, (az + bz) * 0.5
    my = math.max(my, cable.midFloor + cable.radius)

    local node = cable.node
    orientNode(node, ax, ay, az, bx, by, bz, cfg.AXIS_TILT)
    setControlPoint(node, "cv0", 2 * ax - mx, 2 * ay - my, 2 * az - mz)
    setControlPoint(node, "cv2", mx, my, mz)
    setControlPoint(node, "cv3", bx, by, bz)
    setControlPoint(node, "cv4", 2 * bx - mx, 2 * by - my, 2 * bz - mz)
    cable.mx, cable.my, cable.mz = mx, my, mz
end

-- ==========================================================
--                          PUBLIC API
-- ==========================================================

--- Creates a cable. params:
---   kind          M.KIND.ROPE | M.KIND.COIL | M.KIND.HOSE
---   length        rope length / relaxed coil arc length (m)
---   color         { r, g, b } tint (HOSE uses the vanilla black rubber atlas)
---   diameterScale cross-section scale (rope 10 mm, hose 20 mm, coil as modelled)
---   getStart, getEnd  functions returning world x, y, z, or nil to remove the cable
---   retractable   HOSE only: adaptive length with restrained sag, no rope physics
---   getStartDirection, getEndDirection  optional world directions OUT of each fitting
function M.createCable(params)
    local cfg = config()
    local ax, ay, az = params.getStart()
    local bx, by, bz = params.getEnd()
    if ax == nil or bx == nil then
        return nil
    end

    local cable = {
        kind = params.kind or M.KIND.ROPE,
        length = params.length or cfg.DEFAULT_LENGTH,
        color = params.color or cfg.DEFAULT_COLOR,
        diameterScale = params.diameterScale or 1,
        getStart = params.getStart,
        getEnd = params.getEnd,
        retractable = params.retractable == true and params.kind == M.KIND.HOSE,
        getStartDirection = params.getStartDirection,
        getEndDirection = params.getEndDirection,
        ax = ax, ay = ay, az = az,
        bx = bx, by = by, bz = bz,
        probeElapsed = 0
    }
    cable.radius = cfg.MESH_RADIUS[cable.kind] * cable.diameterScale

    local ok
    if cable.retractable then
        ok = createRetractableHose(cable)
        if ok then drawRetractableHose(cable, 0, true, cfg) end
    elseif cable.kind == M.KIND.COIL then
        ok = createCoil(cable)
    else
        ok = createRope(cable, cfg)
    end
    cables[#cables + 1] = cable
    if not ok then
        M.deleteCable(cable)
        return nil
    end
    return cable
end

function M.deleteCable(cable)
    if cable == nil then
        return
    end
    for _, node in ipairs(cable.nodes or {}) do
        if entityExists(node) then
            delete(node)
        end
    end
    if cable.node ~= nil and entityExists(cable.node) then
        delete(cable.node)
    end
    cable.nodes, cable.node = nil, nil
    for i = #cables, 1, -1 do
        if cables[i] == cable then
            table.remove(cables, i)
        end
    end
    if #cables == 0 then
        releaseAsset()
    end
end

function M.getNumCables()
    return #cables
end

--- Called every frame from ADS_Main:update. Per-frame by necessity: the ends
--- follow hands and moving objects, and a curve written less often visibly
--- detaches from them. Costs nothing while no cable exists; floor raycasts run
--- on the CABLES.FLOOR_PROBE_INTERVAL timer only.
function M.update(dt)
    if #cables == 0 then
        return
    end

    local cfg = config()
    local dtS = math.min(dt / 1000, cfg.MAX_STEP)
    for i = #cables, 1, -1 do
        local cable = cables[i]
        local ax, ay, az = cable.getStart()
        local bx, by, bz = cable.getEnd()
        if ax == nil or bx == nil then
            M.deleteCable(cable)
        else
            cable.ax, cable.ay, cable.az = ax, ay, az
            cable.bx, cable.by, cable.bz = bx, by, bz

            cable.probeElapsed = cable.probeElapsed + dt
            local probe = cable.probeElapsed >= cfg.FLOOR_PROBE_INTERVAL
            if probe then
                cable.probeElapsed = cable.probeElapsed % cfg.FLOOR_PROBE_INTERVAL
            end

            if cable.retractable then
                drawRetractableHose(cable, dt, probe, cfg)
            elseif cable.kind == M.KIND.COIL then
                if probe and cable.mx ~= nil then
                    cable.midFloor = probeFloor(cable.mx, cable.my, cable.mz)
                end
                drawCoil(cable, cfg)
            else
                if probe then
                    probeRopeFloor(cable)
                end
                if dtS > 0 then
                    simulateRope(cable, dtS, cfg)
                end
                drawRope(cable, cfg)
            end
        end
    end
end

function M.deleteAll()
    for i = #cables, 1, -1 do
        M.deleteCable(cables[i])
    end
    releaseAsset()
end

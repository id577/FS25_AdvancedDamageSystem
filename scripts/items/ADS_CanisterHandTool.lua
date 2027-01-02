adsCanisterHandTool = adsCanisterHandTool or {}

local M = adsCanisterHandTool

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Visual proxy of a physical ADS canister held in a firm grip. The canister
-- vehicle itself stays alive (parked by ADS_Canisters); this tool only shows
-- it in the hand and carries its fill state. It is never saved: on save or
-- disconnect the canister simply returns to where it was taken.
-- On join, defer the factory body, label and tape until the parked vehicle
-- has synchronized. Its current fluid can differ from its factory label.
-- The HUD reads the local grip's live supply separately from contextual actions and part condition.
-- A diesel pour uses the nozzle's refuel prompt and the canister's normal tilt.
-- The initial stream includes the current pour and target so a player who
-- joins during refuelling sees the same open filler and tilted canister.
-- On clients the canister tilts smoothly around its grip while the server
-- reports a pour, then returns to rest. This pose is purely visual; it does
-- not move the parked vehicle or add saved/networked state.
-- The same proxy also carries single fixed-size parts (battery, air filter;
-- objects/<part>/<part>Hand.xml): they have no fill level and cannot pour,
-- their grade and label come from ADS_ConsumablePack.
-- A carry proxy (parts box, cartridge, bottle, oiler or drum) maps only carryGrip: the client
-- copies the held item's own visuals there (ADS_Canisters.applyCarryVisuals);
-- like a part it only carries, and can be put down, stored or destroyed.
-- Their primary action and progress belong to ADS_ServicePointHud, never the vehicle-wide context.
-- Pouring into a drum or a standing canister, the canister moves over the open
-- bung or neck (ADS_DrumBung).
-- An LP-200 hold moves only the visual pivot. The hand tool keeps its native
-- grip while the open neck follows the outlet, then returns on release.
-- The LP-200 proxy copies paint once the parked pump has synchronized.
-- It only registers the primary input for the drum socket under the
-- crosshair and never pours. An empty drum (drumGrip) uses the same
-- input for the vacant pallet place under the crosshair.
-- A tool item (grease gun; objects/greaseGun/greaseGunHand.xml) combines
-- this proxy with adsHandTools: this specialization only keeps the parked
-- item (put down, destroy), the tool's primary action, hint line and sounds
-- belong to adsHandTools.
-- Its body material is copied from the configured physical item, including
-- shop colors, after the vehicle reference resolves on each client.
-- While pouring, clients also take the cap off and show the liquid stream
-- from the spout (POUR EFFECT); like the pose this is visual only. The stream
-- itself (POUR STREAM) is shared with the oil dispenser gun.

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsCanisterHandTool"
local MOD_DIRECTORY = g_currentModDirectory

-- Target refresh interval of the primary action (install state and the bottom
-- hint line); every refresh costs a raycast.
local ACTION_TARGET_REFRESH_MS = 200

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getSpec(handTool)
    return handTool[SPEC_NAME]
end

local function resolveMappedNode(handTool, mappingKey)
    if handTool.components == nil or handTool.i3dMappings == nil then
        return nil
    end

    -- Shared specializations probe optional nodes; skip ids this tool's XML
    -- does not map so I3DUtil does not log "Index not found".
    if handTool.i3dMappings[mappingKey] == nil then
        return nil
    end

    return I3DUtil.indexToObject(handTool.components, mappingKey, handTool.i3dMappings)
end

-- Specialization names carry the mod prefix ("<modName>.adsHandTools").
-- The drain pan proxy pours through its own specialization (ADS_DrainPanHandTool).
local TOOL_FUNCTION_SPECS = { "adsHandTools", "adsDrainPanHandTool" }

local function hasToolFunction(handTool)
    for _, name in pairs(handTool.specializationNames or {}) do
        for _, toolSpec in ipairs(TOOL_FUNCTION_SPECS) do
            if name == toolSpec or string.sub(name, -(#toolSpec + 1)) == "." .. toolSpec then
                return true
            end
        end
    end
    return false
end

local function isLocalOwner(handTool)
    local player = handTool:getCarryingPlayer()
    return player ~= nil and g_localPlayer ~= nil and player == g_localPlayer
end

local function updateVisuals(handTool)
    local spec = getSpec(handTool)
    if spec.filterGripNode ~= nil then
        ADS_SparePartsBox.applyHandVisuals(spec.vehicle, handTool, spec.filterGripNode)
        return
    end
    if spec.carryGripNode ~= nil then
        ADS_Canisters.applyCarryVisuals(spec.vehicle, handTool, spec.carryGripNode)
        return
    end
    if spec.isToolProxy then
        local item = spec.vehicle
        spec.pendingPumpPaint = nil
        if handTool.isClient and item ~= nil then
            if spec.isDrumPump then
                if spec.isReleased or item.isDeleted or ADS_Utils.isHeadlessServer() then return end
                -- Keep the grip reference and park once, then wait for the item's native paint.
                if item.components == nil or item.i3dMappings == nil
                    or (item.getIsSynchronized ~= nil and not item:getIsSynchronized()) then
                    spec.pendingPumpPaint = true
                    handTool:raiseActive()
                    return
                end
            end
            ADS_Canisters.copyToolItemPaint(item, function(mapping)
                return resolveMappedNode(handTool, mapping)
            end)
        end
        return
    end

    if not spec.canPour then
        if spec.vehicle ~= nil and ADS_ConsumablePack ~= nil then
            ADS_ConsumablePack.applyHandVisuals(handTool, spec.vehicle)
        end
        return
    end

    -- The FC20 keeps its painted steel body whatever its current contents.
    if spec.dieselBodyNode ~= nil then
        if spec.vehicle ~= nil and handTool.isClient and not ADS_Utils.isHeadlessServer() then
            ADS_Canisters.copyToolItemPaint(spec.vehicle, function(mapping)
                return resolveMappedNode(handTool, mapping)
            end)
            ADS_Canisters.bindHandTape(spec.vehicle, spec, resolveMappedNode(handTool, "tapeLabel"))
        end
        return
    end

    for _, node in pairs(spec.visualNodes) do
        setVisibility(node, false)
    end

    local factoryFillType = spec.vehicle ~= nil and ADS_Canisters.getFactoryFillType(spec.vehicle) or spec.fillTypeIndex
    local info = ADS_Canisters.getFluidInfo(factoryFillType)
    if info == nil then
        return
    end

    local bodyNode = spec.visualNodes[info.bodyNode]
    if bodyNode ~= nil then
        setVisibility(bodyNode, true)
    end

    local labelNode = spec.visualNodes[info.labelNode]
    if labelNode ~= nil then
        setVisibility(labelNode, true)
        if spec.vehicle ~= nil and handTool.isClient and not ADS_Utils.isHeadlessServer() then
            ADS_Canisters.bindHandTape(spec.vehicle, spec, labelNode)
        end
    end
end

-- ----------------------------------------------------------
--                       POUR ANIMATION
-- ----------------------------------------------------------

local resetPourEffect

local function resetPourAnimation(handTool)
    resetPourEffect(handTool)

    local animation = getSpec(handTool).pourAnimation
    local pose = getSpec(handTool).fillPose
    if pose ~= nil then
        setTranslation(animation.node, pose.x, pose.y, pose.z)
        setRotation(animation.node, animation.rx, animation.ry, animation.rz)
        getSpec(handTool).fillPose = nil
    end
    if animation == nil or animation.progress == 0 then
        return
    end

    animation.progress = 0
    setRotation(animation.node, animation.rx, animation.ry, animation.rz)
    setTranslation(animation.node, animation.x, animation.y, animation.z)
    getSpec(handTool).bungPallet, getSpec(handTool).bungSocket = nil, nil
end

local function updatePourAnimation(handTool, dt)
    local spec = getSpec(handTool)
    local animation = spec.pourAnimation
    if animation == nil then
        return
    end

    if spec.isReleased or not handTool:getIsHeld() then
        resetPourAnimation(handTool)
        return
    end

    local target = spec.isPouring and 1 or 0
    local progress = animation.progress
    local socket = ADS_DrumBung ~= nil and ADS_DrumBung.updateTool(handTool, spec, progress) or nil
    -- Over a drum the pose also follows the player and the camera.
    if progress == target and (socket == nil or progress == 0) then
        return
    end

    local duration = spec.isPouring and animation.tiltDuration or animation.returnDuration
    local step = math.max(dt, 0) / duration
    if spec.isPouring then
        progress = math.min(progress + step, 1)
    else
        progress = math.max(progress - step, 0)
    end
    animation.progress = progress

    -- Only the smooth pose transition runs per frame. The pivot in the I3D
    -- keeps the grip fixed and carries every fluid body and label together.
    local blend = progress * progress * (3 - 2 * progress)
    if socket ~= nil and spec.pourEffect ~= nil then
        setRotation(animation.node, animation.rx, animation.ry, animation.rz)
        setTranslation(animation.node, animation.x, animation.y, animation.z)
        ADS_DrumBung.blendPose(handTool, socket, animation.node, spec.pourEffect.stream.spout,
            ADS_DrumBung.getPose(socket, "CANISTER"), progress)
    else
        setRotation(animation.node, animation.rx + animation.tiltAngle * blend, animation.ry, animation.rz)
        setTranslation(animation.node, animation.x, animation.y, animation.z)
    end
    if progress ~= target then
        -- Remote tools must keep updating through the return after the
        -- server stops pouring and the looped sound no longer keeps them active.
        handTool:raiseActive()
    end
end

-- ----------------------------------------------------------
--                    POUR STREAM (SHARED)
-- ----------------------------------------------------------

-- Liquid stream from a spout node, shared with the oil dispenser gun
-- (ADS_OilGunHandTool). Client-side and visual only: the owner drives it from
-- its streamed pour state, so it adds no saved or networked state.
-- The liquid leaves along the spout's local +Z at the caller's exit speed
-- (levelExit: along its horizontal part only, so a canister held by a
-- camera-pitched pose pours the same arc wherever the player looks), bends
-- down in a ballistic arc and then falls straight down to the first surface
-- below (probed on a timer). The path is a chain of cylinder segments: all
-- but the last follow the arc, the last is the fall. Arc points are spaced by
-- flight angle so every joint, including the one into the fall, turns by the
-- same small angle. The visible part reaches down and drains away at falling
-- speed and pulses slightly. Values: HAND_TOOLS.POUR_STREAM; radius, exit
-- speed and levelExit per caller.

local POUR_STREAM_NODES = {
    motorOil = "streamMotorOil",
    transmissionHydraulicOil = "streamUtto",
    hydraulicOil = "streamHydraulic",
    gearOil = "streamUtto",
    coolant = "streamCoolant",
    diesel = "streamDiesel"
}
local CAP_HIDDEN_MATERIAL_NODE = "capHidden"
local GRAVITY = ADS_Config.HAND_TOOLS.POUR_STREAM.GRAVITY

-- Hits this close to the ray start are the tool's own surroundings.
local STREAM_PROBE_MIN_DISTANCE = 0.02
local streamProbe = { distance = math.huge }

local function getStreamConfig()
    return ADS_Config.HAND_TOOLS.POUR_STREAM
end

local function getStreamProbeMask()
    -- The carrying player's capsule must not end the stream.
    if CollisionFlag ~= nil and CollisionFlag.PLAYER ~= nil and CollisionMask ~= nil and CollisionMask.ALL ~= nil then
        return bit32.band(CollisionMask.ALL, bit32.bnot(CollisionFlag.PLAYER))
    end
    return nil
end

function M.onPourStreamRaycast(_, hitActorId, x, y, z, distance)
    if distance > STREAM_PROBE_MIN_DISTANCE and distance < streamProbe.distance then
        streamProbe.distance = distance
    end
    return true
end

--- Distance to the first surface along the ray, or nil.
local function probeStream(x, y, z, dx, dy, dz, maxDistance)
    if maxDistance <= STREAM_PROBE_MIN_DISTANCE then
        return nil
    end
    streamProbe.distance = math.huge
    raycastAll(x, y, z, dx, dy, dz, maxDistance, "onPourStreamRaycast", M, getStreamProbeMask(), false, true)
    if streamProbe.distance == math.huge then
        return nil
    end
    return streamProbe.distance
end

local function setActiveStream(stream, key)
    if stream.activeKey == key then
        return
    end
    if stream.activeKey ~= nil then
        setVisibility(stream.groups[stream.activeKey], false)
    end
    stream.activeKey = key
    if key ~= nil then
        setVisibility(stream.groups[key], true)
    end
end

--- Client: loads a stream at spout (an unscaled node whose +Z is the outflow
--- direction). Returns nil when the asset is unavailable; every other
--- function accepts nil.
function M.createPourStream(spout)
    local config = getStreamConfig()
    if config == nil or g_i3DManager == nil or spout == nil or spout == 0 then
        return nil
    end

    local root, requestId = g_i3DManager:loadSharedI3DFile((MOD_DIRECTORY or "") .. config.FILENAME, false, false)
    if root == nil or root == 0 or getNumOfChildren(root) == 0 then
        if root ~= nil and root ~= 0 then
            delete(root)
        end
        if requestId ~= nil then
            g_i3DManager:releaseSharedI3DFile(requestId)
        end
        return nil
    end

    local node = getChildAt(root, 0)
    link(spout, node)
    delete(root)

    local stream = {
        node = node,
        spout = spout,
        requestId = requestId,
        groups = {},
        segments = {},
        activeKey = nil,
        radius = 0,
        exitSpeed = 0,
        head = 0,
        tail = 0,
        pathEnd = 0,
        fallLength = config.MAX_LENGTH,
        arcFraction = 1,
        probeTimer = 0,
        time = 0,
        points = {},
        lengths = {}
    }
    for key, name in pairs(POUR_STREAM_NODES) do
        local group = getChild(node, name)
        if group ~= nil and group ~= 0 and getNumOfChildren(group) >= 2 then
            stream.groups[key] = group
            local segments = {}
            for i = 0, getNumOfChildren(group) - 1 do
                segments[i + 1] = getChildAt(group, i)
            end
            stream.segments[key] = segments
        end
    end
    return stream
end

--- Node carrying the fully transparent material (hides material slots).
function M.getPourStreamHiddenMaterial(stream)
    if stream == nil then
        return nil
    end
    local holder = getChild(stream.node, CAP_HIDDEN_MATERIAL_NODE)
    if holder == nil or holder == 0 then
        return nil
    end
    return getMaterial(holder, 0)
end

function M.resetPourStream(stream)
    if stream == nil then
        return
    end
    setActiveStream(stream, nil)
    stream.head = 0
    stream.tail = 0
end

function M.deletePourStream(stream)
    if stream == nil then
        return
    end
    if entityExists(stream.node) then
        delete(stream.node)
    end
    if stream.requestId ~= nil and g_i3DManager ~= nil then
        g_i3DManager:releaseSharedI3DFile(stream.requestId)
    end
end

--- Builds the path in spout space: arcCount + 1 arc points, then the end of
--- the fall. Fills stream.points / stream.lengths (cumulative) and returns
--- the arc length.
local function buildStreamPath(stream, config, arcCount)
    local gx, gy, gz = worldDirectionToLocal(stream.spout, 0, -1, 0)
    local speed = stream.exitSpeed
    -- Exit along (0, 0, 1): split it into a falling and a sideways part.
    local hx, hy, hz = -gz * gx, -gz * gy, 1 - gz * gz
    local sideLength = math.sqrt(hx * hx + hy * hy + hz * hz)
    local fallSpeed, sideSpeed = speed * gz, speed * sideLength
    if stream.levelExit then
        -- Poured, not aimed: the tilt of the held pose does not matter.
        fallSpeed, sideSpeed = 0, speed
    end
    if sideLength > 1e-4 then
        hx, hy, hz = hx / sideLength, hy / sideLength, hz / sideLength
    else
        hx, hy, hz, sideSpeed = 0, 0, 0, 0
    end

    -- Flight angle below the horizontal runs from the exit angle to vertical
    -- in arcCount + 1 equal turns: arcCount along the arc, the last into the
    -- vertical fall. Each arc point sits where the flight reaches its angle.
    -- A fast or steep exit would need a long flight for that: the arc then
    -- ends after ARC_MAX_TIME and its turns are spread up to that angle.
    local startAngle = math.atan2(fallSpeed, sideSpeed)
    local endAngle = startAngle + (0.5 * math.pi - startAngle) * arcCount / (arcCount + 1)
    if sideSpeed > 1e-4 then
        local maxAngle = math.atan2(fallSpeed + GRAVITY * config.ARC_MAX_TIME, sideSpeed)
        endAngle = math.min(endAngle, maxAngle)
    end
    local turn = (endAngle - startAngle) / arcCount

    local points, lengths = stream.points, stream.lengths
    local length = 0
    local px, py, pz = 0, 0, 0
    for i = 0, arcCount do
        local t = 0
        if stream.drainArcTime ~= nil then
            t = stream.drainArcTime * i / arcCount
        elseif i > 0 and sideSpeed > 1e-4 then
            t = (sideSpeed * math.tan(startAngle + turn * i) - fallSpeed) / GRAVITY
            t = math.max(0, math.min(t, config.ARC_MAX_TIME))
        end
        local side, drop = sideSpeed * t, fallSpeed * t + 0.5 * GRAVITY * t * t
        local x, y, z = side * hx + drop * gx, side * hy + drop * gy, side * hz + drop * gz
        if i > 0 then
            length = length + MathUtil.vector3Length(x - px, y - py, z - pz)
        end
        local point = points[i + 1] or {}
        point[1], point[2], point[3] = x, y, z
        points[i + 1] = point
        lengths[i + 1] = length
        px, py, pz = x, y, z
    end

    local fall = stream.fallLength
    local last = points[arcCount + 2] or {}
    last[1], last[2], last[3] = px + gx * fall, py + gy * fall, pz + gz * fall
    points[arcCount + 2] = last
    lengths[arcCount + 2] = length + fall
    return length, gx, gy, gz
end

--- Timer probe: the arc chord may already hit the target (nozzle close to a
--- filler neck); otherwise the fall ends at the first surface below the arc.
local function probeStreamPath(stream, config, arcCount)
    local points = stream.points
    local ex, ey, ez = points[arcCount + 1][1], points[arcCount + 1][2], points[arcCount + 1][3]
    local sx, sy, sz = getWorldTranslation(stream.spout)
    local wx, wy, wz = localToWorld(stream.spout, ex, ey, ez)
    local chord = MathUtil.vector3Length(wx - sx, wy - sy, wz - sz)

    stream.arcFraction = 1
    if chord > STREAM_PROBE_MIN_DISTANCE then
        local hit = probeStream(sx, sy, sz, (wx - sx) / chord, (wy - sy) / chord, (wz - sz) / chord, chord)
        if hit ~= nil then
            stream.arcFraction = hit / chord
            stream.fallLength = config.INTO_SURFACE -- room behind a hit at the end of the arc
            return
        end
    end

    local hit = probeStream(wx, wy, wz, 0, -1, 0, config.MAX_LENGTH)
    stream.fallLength = math.max(hit ~= nil and hit + config.INTO_SURFACE or config.MAX_LENGTH, config.MIN_LENGTH)
end

local function placeSegment(segment, ax, ay, az, bx, by, bz, from, to, width)
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local length = MathUtil.vector3Length(dx, dy, dz)
    if length < 1e-6 then
        setVisibility(segment, false)
        return
    end
    dx, dy, dz = dx / length, dy / length, dz / length
    local ux, uy, uz = 1, 0, 0
    if math.abs(dx) > 0.9 then
        ux, uy = 0, 1
    end
    setVisibility(segment, true)
    setTranslation(segment, ax + dx * from, ay + dy * from, az + dz * from)
    setDirection(segment, dx, dy, dz, ux, uy, uz)
    setScale(segment, width, width, math.max(to - from, 0.001))
end

--- Advances the stream. isFlowing: liquid leaves the spout now; key: fluid
--- (consumableKey); radius: stream radius at the spout (m); exitSpeed: outflow
--- speed (m/s); levelExit: the liquid leaves horizontally whatever the spout
--- tilt (poured, not aimed). Returns true while the stream is visible, so the
--- owner keeps its update running.
--- floorDistance: a drain outlet supplies its drop and stays connected to that
--- surface immediately; held tools retain their progressive ballistic pour.
--- drainArcTime: a service hose uses a short pressure arc of this duration,
--- followed by the supplied floorDistance vertically below its end.
--- flowFactor: adjustable pump flow, applied while liquid leaves the spout.
function M.updatePourStream(stream, isFlowing, key, radius, exitSpeed, dt, levelExit, floorDistance, drainArcTime, flowFactor)
    if stream == nil then
        return false
    end
    if stream.activeKey == nil then
        if not isFlowing or key == nil or stream.groups[key] == nil then
            return false
        end
        setActiveStream(stream, key)
        stream.radius = radius or 0.01
        stream.exitSpeed = exitSpeed or 0
        stream.levelExit = levelExit == true
        stream.head = 0
        stream.tail = 0
        stream.probeTimer = 0
    end

    if isFlowing and flowFactor ~= nil then
        -- Both exit speed and cross-sectional area contribute to flow.
        local speedScale = math.sqrt(flowFactor)
        stream.radius = (radius or 0.01) * math.sqrt(speedScale)
        stream.exitSpeed = (exitSpeed or 0) * speedScale
    end

    stream.drainArcTime = drainArcTime
    local config = getStreamConfig()
    local segments = stream.segments[stream.activeKey]
    local arcCount = #segments - 1
    if floorDistance ~= nil then
        stream.fallLength = floorDistance
    end

    -- Per frame while visible: a held tool follows the camera every frame, so
    -- the arc and the vertical fall are rebuilt below the moving spout.
    local arcLength = buildStreamPath(stream, config, arcCount)
    if isFlowing and floorDistance == nil then
        stream.probeTimer = stream.probeTimer - (dt or 0)
        if stream.probeTimer <= 0 then
            stream.probeTimer = config.RAYCAST_INTERVAL_MS
            probeStreamPath(stream, config, arcCount)
            arcLength = buildStreamPath(stream, config, arcCount)
        end
    end
    local pathEnd = stream.arcFraction < 1 and arcLength * stream.arcFraction + config.INTO_SURFACE
        or stream.lengths[arcCount + 2]

    local step = config.FALL_SPEED * math.max(dt or 0, 0) / 1000
    if isFlowing then
        stream.tail = 0
        stream.head = floorDistance ~= nil and pathEnd or math.min(stream.head + step, pathEnd)
    else
        -- The flow stopped: the rest of the liquid falls away from the spout.
        local headStep = floorDistance ~= nil and step or 0
        stream.head = math.min(stream.head + headStep, pathEnd)
        stream.tail = stream.tail + step
        if stream.tail >= stream.head then
            M.resetPourStream(stream)
            return false
        end
    end

    stream.time = (stream.time + math.max(dt or 0, 0) / 1000) % 60
    local pulse = 1 + config.WOBBLE * math.sin(stream.time * config.WOBBLE_HZ * 2 * math.pi)
    local points, lengths = stream.points, stream.lengths
    for i, segment in ipairs(segments) do
        local s0, s1 = lengths[i], lengths[i + 1]
        local from = math.max(stream.tail, s0)
        local to = math.min(stream.head, s1)
        if to - from < 1e-4 then
            setVisibility(segment, false)
        else
            -- Accelerating liquid gets thinner: an arc segment takes the width
            -- at its middle. The long fall keeps the width where it starts, so
            -- it does not narrow in a step below the arc. An inner joint
            -- overlaps just enough to close the outer edge of its bend.
            local at = i == #segments and from or 0.5 * (from + to)
            local width = stream.radius * pulse
                * (1 - config.TAPER * math.min(at / config.TAPER_LENGTH, 1))
            local a, b = points[i], points[i + 1]
            local c = points[i + 2]
            if to < stream.head and c ~= nil then
                local ux, uy, uz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
                local vx, vy, vz = c[1] - b[1], c[2] - b[2], c[3] - b[3]
                local lu = MathUtil.vector3Length(ux, uy, uz)
                local lv = MathUtil.vector3Length(vx, vy, vz)
                if lu > 1e-6 and lv > 1e-6 then
                    local cosBend = math.max(-1, math.min(1, (ux * vx + uy * vy + uz * vz) / (lu * lv)))
                    to = to + width * math.tan(0.5 * math.min(math.acos(cosBend), 0.5 * math.pi))
                end
            end
            placeSegment(segment, a[1], a[2], a[3], b[1], b[2], b[3], from - s0, to - s0, width)
        end
    end
    return true
end

-- ----------------------------------------------------------
--                   POUR EFFECT: CAP AND STREAM
-- ----------------------------------------------------------

-- The cap comes off once the canister starts to tilt and is put back when it
-- is upright again; the stream runs from pourSpout while the server reports a
-- pour. 30 l canisters have the cap as a node named "cap"; on the 10 l mesh it
-- is material slot 1 of every body, hidden with the stream file's transparent
-- material. Values: HAND_TOOLS.CANISTER_POUR_EFFECT.

local CAP_NODE_NAME = "cap"
local CAP_MATERIAL_SLOT = 1

local function getEffectConfig()
    return ADS_Config.HAND_TOOLS.CANISTER_POUR_EFFECT
end

local function findChildByName(node, name)
    for i = 0, getNumOfChildren(node) - 1 do
        local child = getChildAt(node, i)
        if getName(child) == name then
            return child
        end
        local found = findChildByName(child, name)
        if found ~= nil then
            return found
        end
    end
    return nil
end

local function collectCapSlots(handTool, effect)
    local spec = getSpec(handTool)
    effect.capHiddenMaterial = M.getPourStreamHiddenMaterial(effect.stream)
    if effect.capHiddenMaterial == nil or effect.capHiddenMaterial == 0 then
        return
    end

    effect.capSlots = {}
    for _, info in pairs(ADS_Canisters.FLUIDS) do
        local body = spec.visualNodes[info.bodyNode]
        if body ~= nil and effect.capSlots[body] == nil then
            local material = getMaterial(body, CAP_MATERIAL_SLOT)
            if material ~= nil and material ~= 0 then
                effect.capSlots[body] = material
            end
        end
    end
end

local function loadHingedCap(tool, effect)
    local node = resolveMappedNode(tool, "capHinge")
    if node == nil or node == 0 then return end
    local character = getAnimCharacterSet(node)
    if character == nil or character == 0 then return end
    local clip = getAnimClipIndex(character, "open")
    if clip == nil or clip < 0 then return end
    assignAnimTrackClip(character, 0, clip)
    setAnimTrackLoopState(character, 0, false)
    effect.capCharacter = character
    effect.capDuration = getAnimClipDuration(character, clip)
end

local function setHingedCapProgress(effect, progress)
    local character = effect.capCharacter
    if character == nil or effect.capProgress == progress then return end
    effect.capProgress = progress
    -- Sample the clip against the pour pose so releases can reverse it in place.
    enableAnimTrack(character, 0)
    setAnimTrackTime(character, 0, effect.capDuration * progress, true)
    disableAnimTrack(character, 0)
end

local function updateHingedCap(effect, progress, config)
    if effect.capCharacter == nil then return end
    local opening = math.max(config.STREAM_START_PROGRESS - config.CAP_OFF_PROGRESS, 0.001)
    setHingedCapProgress(effect, math.clamp((progress - config.CAP_OFF_PROGRESS) / opening, 0, 1))
end

local function loadPourEffect(handTool)
    local spec = getSpec(handTool)
    if getEffectConfig() == nil or spec.pourAnimation == nil then
        return
    end

    local stream = M.createPourStream(resolveMappedNode(handTool, "pourSpout"))
    if stream == nil then
        return
    end

    local effect = { stream = stream, capOff = false }
    loadHingedCap(handTool, effect)
    if effect.capCharacter == nil then
        effect.capNode = findChildByName(spec.pourAnimation.node, CAP_NODE_NAME)
        if effect.capNode == nil then collectCapSlots(handTool, effect) end
    end
    spec.pourEffect = effect
end

local function deletePourEffect(handTool)
    local spec = getSpec(handTool)
    if spec.pourEffect ~= nil then
        M.deletePourStream(spec.pourEffect.stream)
        spec.pourEffect = nil
    end
end

local function setCapOff(effect, isOff)
    if effect.capOff == isOff then
        return
    end
    effect.capOff = isOff

    if effect.capNode ~= nil then
        setVisibility(effect.capNode, not isOff)
    elseif effect.capSlots ~= nil then
        for body, material in pairs(effect.capSlots) do
            setMaterial(body, isOff and effect.capHiddenMaterial or material, CAP_MATERIAL_SLOT)
        end
    end
end

-- A cap moved by the pour pose is heard; resets put it back silently.
local function moveCap(effect, isOff)
    if effect.capOff ~= isOff and ADS_Audio ~= nil then
        ADS_Audio.playAt(isOff and "world.canister.capOpen" or "world.canister.capClose", effect.stream.spout)
    end
    setCapOff(effect, isOff)
end

--- Client: takes the cap off a canister standing in the world while it is
--- filled (ADS_DrumBung). stream belongs to the pouring tool: its file has the
--- transparent material. Returns the state for putItemCap.
function M.takeItemCap(item, stream)
    local visual = item.i3dMappings ~= nil and item.i3dMappings.canisterVisual ~= nil
        and I3DUtil.indexToObject(item.components, "canisterVisual", item.i3dMappings) or nil
    if visual == nil or visual == 0 then return nil end
    local effect = {capOff = false, item = item}
    loadHingedCap(item, effect)
    if effect.capCharacter ~= nil then
        setHingedCapProgress(effect, 1)
        return effect
    end
    effect.capNode = findChildByName(visual, CAP_NODE_NAME)
    if effect.capNode == nil then
        effect.capHiddenMaterial = M.getPourStreamHiddenMaterial(stream)
        local bodies = findChildByName(visual, "visualLOD")
        if effect.capHiddenMaterial == nil or effect.capHiddenMaterial == 0 or bodies == nil then return nil end
        effect.capSlots = {}
        for i = 0, getNumOfChildren(bodies) - 1 do
            local body = getChildAt(bodies, i)
            effect.capSlots[body] = getMaterial(body, CAP_MATERIAL_SLOT)
        end
    end
    setCapOff(effect, true)
    return effect
end

--- Client: counterpart of takeItemCap. The nodes are gone with a deleted item.
function M.putItemCap(effect)
    if effect == nil or effect.item.isDeleted then return end
    if effect.capCharacter ~= nil then
        setHingedCapProgress(effect, 0)
    else
        setCapOff(effect, false)
    end
end

resetPourEffect = function(handTool)
    local spec = getSpec(handTool)
    local effect = spec ~= nil and spec.pourEffect or nil
    if effect == nil then
        return
    end

    M.resetPourStream(effect.stream)
    setCapOff(effect, false)
    setHingedCapProgress(effect, 0)
end

-- ----------------------------------------------------------
--                  LP-200 RECEIVING POSE
-- ----------------------------------------------------------

-- Stream, radius and sound of a fluid; used fluids borrow those of a fresh one.
local function getVisualKey(fillType)
    local info = ADS_Canisters.getContentInfo(fillType)
    return info ~= nil and (info.visualKey or info.consumableKey) or nil
end

function M.beginPumpFill(tool, socket, pallet)
    local spec = getSpec(tool)
    if spec == nil or spec.pourEffect == nil or spec.isReleased or spec.isPouring
        or not tool:getIsHeld() then return false end
    local outlet = getChild(socket.visual, "outlet")
    local key = getVisualKey(pallet:getFillUnitFillType(socket.index))
    if outlet == nil or outlet == 0 or key == nil then return false end

    local progress = spec.fillPose ~= nil and spec.fillPose.socket == socket and spec.fillPose.progress or 0
    resetPourAnimation(tool)
    local node = spec.pourAnimation.node
    local x, y, z = getTranslation(node)
    local qx, qy, qz, qw = getQuaternion(node)
    local mx, my, mz = localToLocal(spec.pourEffect.stream.spout, node, 0, 0, 0)
    spec.fillPose = {socket = socket, visual = socket.visual, outlet = outlet, key = key,
        startX = qx, startY = qy, startZ = qz, startW = qw,
        x = x, y = y, z = z, mx = mx, my = my, mz = mz, progress = progress}
    tool:raiseActive()
    return true
end

-- The neck is the origin of the existing pour effect, with +Z pointing
-- out of the opening. Use one short segment back into it, without a raycast.
local function showPumpStream(stream, key, gap, depth)
    local segments = stream.segments[key]
    if segments == nil or stream.activeKey == key then return end
    setActiveStream(stream, key)
    for i = 2, #segments do setVisibility(segments[i], false) end
    local radius = math.min(0.008, getEffectConfig().STREAM_RADIUS[key] or 0.008)
    placeSegment(segments[1], 0, 0, gap, 0, 0, -depth, 0, gap + depth, radius)
end

local function updatePumpFill(tool, dt)
    local spec = getSpec(tool)
    local pose = spec.fillPose
    if pose == nil then return false end
    if spec.isReleased or spec.isPouring or not tool:getIsHeld() then
        resetPourAnimation(tool)
        return false
    end

    local config = ADS_Config.HAND_TOOLS.DRUM_PUMP
    local socket = pose.socket
    local attached = socket.visual == pose.visual and socket.fillTool == tool
    if attached then
        pose.progress = math.max(pose.progress, socket.fillElapsed / config.APPROACH_MS)
    else
        pose.progress = math.max(0, pose.progress - dt / config.RETURN_MS)
        if pose.progress == 0 then
            moveCap(spec.pourEffect, false)
            resetPourAnimation(tool)
            return false
        end
    end

    local node = spec.pourAnimation.node
    local t = pose.progress * pose.progress * (3 - 2 * pose.progress)
    -- Face the neck toward the drum so the body extends outboard on either
    -- row. Measure the lip relative to the grip, including each model's offset.
    -- Recompute in hand space every frame as the player and camera can move.
    if socket.visual == pose.visual then
        local parent = getParent(node)
        local dx, dy, dz = localDirectionToLocal(pose.visual, parent, 0, 0, -1)
        local ux, uy, uz = localDirectionToLocal(pose.visual, parent, 0, 1, 0)
        setDirection(node, dx, dy, dz, ux, uy, uz)
        pose.qx, pose.qy, pose.qz, pose.qw = getQuaternion(node)
        local x, y, z = localToLocal(pose.outlet, parent, 0, 0, config.OUTLET_GAP)
        local mx, my, mz = localDirectionToLocal(node, parent, pose.mx, pose.my, pose.mz)
        pose.tx, pose.ty, pose.tz = x - mx, y - my, z - mz
        pose.ux, pose.uy, pose.uz = ux, uy, uz
    end
    if pose.tx == nil then
        resetPourAnimation(tool)
        return false
    end

    local dip = 4 * t * (1 - t) * config.APPROACH_DIP
    setTranslation(node, pose.x + (pose.tx - pose.x) * t - pose.ux * dip,
        pose.y + (pose.ty - pose.y) * t - pose.uy * dip, pose.z + (pose.tz - pose.z) * t - pose.uz * dip)
    if t < 1 then
        setQuaternion(node, MathUtil.slerpQuaternionShortestPath(pose.startX, pose.startY, pose.startZ, pose.startW,
            pose.qx, pose.qy, pose.qz, pose.qw, t))
    end

    local effect = spec.pourEffect
    local effectConfig = getEffectConfig()
    moveCap(effect, t >= effectConfig.CAP_OFF_PROGRESS)
    updateHingedCap(effect, t, effectConfig)
    pose.isFlowing = attached and socket.fillElapsed >= config.APPROACH_MS
    if pose.isFlowing then
        showPumpStream(effect.stream, pose.key, config.OUTLET_GAP, config.STREAM_DEPTH)
    else
        M.resetPourStream(effect.stream)
    end
    tool:raiseActive()
    return true
end

local function updatePourEffect(handTool, dt)
    local spec = getSpec(handTool)
    local effect = spec.pourEffect
    local animation = spec.pourAnimation
    if effect == nil or animation == nil then
        return
    end
    local config = getEffectConfig()

    -- The cap stays off from early in the tilt until the canister is upright.
    if animation.progress >= config.CAP_OFF_PROGRESS then
        moveCap(effect, true)
    elseif animation.progress <= 0 then
        moveCap(effect, false)
    end
    updateHingedCap(effect, animation.progress, config)

    local isFlowing = spec.isPouring and not spec.isReleased
        and animation.progress >= config.STREAM_START_PROGRESS
    local key = getVisualKey((ADS_Canisters.getHeldPourFluid(handTool)))
    local exitSpeed, depth = config.EXIT_SPEED, nil
    if spec.bungSocket ~= nil then
        -- Straight down through the open bung or neck.
        local bung = ADS_Config.HAND_TOOLS.DRUM_BUNG
        exitSpeed, depth = 0, ADS_DrumBung.getPose(spec.bungSocket, "CANISTER").HEIGHT + bung.STREAM_DEPTH
        isFlowing = isFlowing and animation.progress >= 1
    end
    if M.updatePourStream(effect.stream, isFlowing, key, config.STREAM_RADIUS[key or ""], exitSpeed, dt,
        config.LEVEL_EXIT, depth) then
        handTool:raiseActive()
    end
end

-- One looped pour sound per fluid family: both oils share the oil sample.
-- It plays only while the server reports an active pour and is cut off the
-- moment the pour stops or the proxy is deleted.
local POUR_SOUND_IDS = {
    motorOil = "tool.canister.pourOil",
    transmissionHydraulicOil = "tool.canister.pourOil",
    hydraulicOil = "tool.canister.pourOil",
    gearOil = "tool.canister.pourOil",
    coolant = "tool.canister.pourCoolant",
    diesel = "tool.canister.pourCoolant"
}

local POUR_LOOP_ACTIVE = { active = true, loops = 0 }
local POUR_LOOP_STOP = { active = false }

local function updatePourSound(handTool)
    local spec = getSpec(handTool)
    if spec == nil or ADS_Audio == nil or ADS_Audio.updateLoop == nil then
        return
    end

    local soundId = nil
    if spec.isPouring then
        soundId = POUR_SOUND_IDS[getVisualKey((ADS_Canisters.getHeldPourFluid(handTool))) or ""]
    elseif spec.fillPose ~= nil and spec.fillPose.isFlowing then
        -- The LP-200 fills this canister.
        soundId = POUR_SOUND_IDS[spec.fillPose.key]
    end

    if soundId == spec.pourSoundId then
        if soundId ~= nil then
            ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
        end
        return
    end

    if spec.pourSoundId ~= nil then
        ADS_Audio.updateLoop(handTool, spec.pourSoundId, POUR_LOOP_STOP)
    end
    spec.pourSoundId = soundId
    if soundId ~= nil then
        ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
    end
end

--- Pour hints use the filler selected by the point HUD.
local function updatePrimaryActionTarget(handTool, dt)
    local spec = getSpec(handTool)
    if spec.isReleased then
        spec.actionHintText = nil
        spec.actionNoticeText = nil
        return
    end
    if not spec.canPour then
        spec.actionHintText = nil
        spec.actionNoticeText = nil
        return
    end

    local point = ADS_DrumPump ~= nil and ADS_ServicePointHud.getWorldControlFocus(g_localPlayer) or nil
    local label = point ~= nil and point.kind == "pumpFill" and point.tool == handTool and point.label or nil
    if spec.pumpLabel ~= label then
        spec.pumpLabel, spec.actionTargetTimer = label, 0
        if spec.pourActionEventId ~= nil then
            g_inputBinding:setActionEventText(spec.pourActionEventId, g_i18n:getText(label or spec.pourActionKey or "ads_canister_pour"))
        end
    end
    if label ~= nil then
        spec.actionHintText, spec.actionHintIcon, spec.actionNoticeText = nil, nil, nil
        handTool:raiseActive()
        return
    end

    spec.actionTargetTimer = math.max((spec.actionTargetTimer or 0) - (dt or 0), 0)
    if spec.actionTargetTimer <= 0 then
        spec.actionTargetTimer = ACTION_TARGET_REFRESH_MS

        local actionKey
        spec.actionHintText, spec.actionHintIcon, spec.actionNoticeText, actionKey,
            spec.actionContextText, spec.actionTargetName = ADS_Canisters.getPourHint(handTool)
        if spec.pourActionKey ~= actionKey and spec.pourActionEventId ~= nil then
            spec.pourActionKey = actionKey
            g_inputBinding:setActionEventText(spec.pourActionEventId, g_i18n:getText(actionKey or "ads_canister_pour"))
        end
    end

    -- The refresh must keep running while the item is held.
    handTool:raiseActive()
end

-- ==========================================================
--                    LIFECYCLE CALLBACKS
-- ==========================================================

function M:onLoad(xmlFile, baseDirectory)
    local spec = self[SPEC_NAME] or {}
    self[SPEC_NAME] = spec

    spec.vehicle = nil
    spec.pendingVehicleId = nil
    spec.fillTypeIndex = nil
    spec.fillLevel = 0
    spec.capacity = 0
    spec.isReleased = false
    spec.releaseRequested = false
    spec.equipPending = false
    spec.deleteRequested = false
    spec.putDownActionEventId = nil
    spec.pourActionEventId = nil

    -- Owner client: primary action target refresh and its bottom hint.
    spec.actionTargetTimer = 0
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionHintIcon = nil

    -- Pour state: server-owned, streamed so the owner's HUD follows it.
    spec.isPouring = false
    spec.pourLevel = 0
    spec.pourCapacity = 0
    spec.pourSoundId = nil

    -- Owner-client request state while the pour button is held.
    spec.pourRequested = false
    spec.pourRequestVehicle = nil
    spec.pourAcknowledged = false

    spec.dirtyFlag = self:getNextDirtyFlag()

    spec.visualNodes = {}
    for _, info in pairs(ADS_Canisters.FLUIDS) do
        for _, mappingKey in ipairs({ info.bodyNode, info.labelNode }) do
            if spec.visualNodes[mappingKey] == nil then
                local node = resolveMappedNode(self, mappingKey)
                if node ~= nil and node ~= 0 then
                    spec.visualNodes[mappingKey] = node
                end
            end
        end
    end

    -- A tool proxy has its own function (adsHandTools on the same type).
    -- Case tools use their own actions, either through service points or
    -- through a specialization on the hand tool.
    spec.isDrumPump = self.i3dMappings ~= nil and self.i3dMappings.drumPumpVisual ~= nil
    spec.isDrumProxy = self.i3dMappings ~= nil and self.i3dMappings.drumGrip ~= nil
    spec.isToolProxy = spec.isDrumPump or hasToolFunction(self) or ADS_Canisters.isCaseToolHandTool(self)
    spec.filterGripNode = resolveMappedNode(self, "filterGrip")
    spec.carryGripNode = resolveMappedNode(self, "carryGrip")
    local dieselBody = resolveMappedNode(self, "bodyDiesel")
    spec.dieselBodyNode = dieselBody ~= 0 and dieselBody or nil

    -- Canister proxies have fluid variants or a single painted steel body.
    -- Part proxies (battery, air filter) just carry.
    spec.canPour = not spec.isToolProxy and (next(spec.visualNodes) ~= nil or spec.dieselBodyNode ~= nil)

    spec.pourAnimation = nil
    if self.isClient and spec.canPour and (spec.dieselBodyNode == nil or not ADS_Utils.isHeadlessServer()) then
        local node = resolveMappedNode(self, "pourPivot")
        if node ~= nil and node ~= 0 then
            local config = ADS_Config.HAND_TOOLS.CANISTER_POUR_ANIMATION
            local rx, ry, rz = getRotation(node)
            local x, y, z = getTranslation(node)
            spec.pourAnimation = {
                node = node,
                rx = rx, ry = ry, rz = rz,
                x = x, y = y, z = z,
                progress = 0,
                tiltAngle = math.rad(config.TILT_DEGREES),
                tiltDuration = math.max(config.TILT_DURATION_MS, 1),
                returnDuration = math.max(config.RETURN_DURATION_MS, 1)
            }
        end
    end

    spec.pourEffect = nil
    if self.isClient and spec.pourAnimation ~= nil then
        loadPourEffect(self)
    end

    updateVisuals(self)

    -- A tool proxy loads its own samples in adsHandTools.
    if not spec.isToolProxy and ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
        self.adsAudioToolKind = "canister"
        ADS_Audio.loadToolSamples(self)
    end
end

function M:onDelete()
    local spec = getSpec(self)
    if spec == nil then
        return
    end
    if spec.tapeLabel ~= nil then
        ADS_Canisters.unbindHandTape(spec.vehicle, spec)
    end
    if spec.filterGripNode ~= nil then
        ADS_SparePartsBox.clearHandVisuals(spec.vehicle, self)
    end
    if spec.carryGripNode ~= nil then
        ADS_Canisters.clearCarryVisuals(spec.vehicle, self)
    end

    if self.isServer then ADS_Canisters.stopPourServer(self, nil) end
    spec.isPouring = false
    resetPourAnimation(self)
    deletePourEffect(self)
    updatePourSound(self)
    ADS_Canisters.cancelInstall(self, false)
    if ADS_Audio ~= nil and ADS_Audio.releaseToolSamples ~= nil then
        ADS_Audio.releaseToolSamples(self)
    end

    -- Deleted without a regular release (sold, mission end, error path).
    if self.isServer then
        ADS_Canisters.onProxyLostServer(self)
    end
end

-- ==========================================================
--                     CANISTER STATE API
-- ==========================================================

function M:setCanisterVehicle(vehicle)
    local spec = getSpec(self)
    spec.vehicle = vehicle

    local fillTypeIndex, fillLevel, capacity = ADS_Canisters.getCanisterFluid(vehicle)
    spec.fillTypeIndex = fillTypeIndex
    spec.fillLevel = fillLevel or 0
    spec.capacity = capacity or 0

    updateVisuals(self)

    if self.isServer then
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function M:getCanisterVehicle()
    return getSpec(self).vehicle
end

-- ==========================================================
--                  NETWORK SYNCHRONIZATION
-- ==========================================================

local function writePourState(streamId, spec)
    if streamWriteBool(streamId, spec.isPouring == true) then
        streamWriteFloat32(streamId, spec.pourLevel or 0)
        streamWriteFloat32(streamId, spec.pourCapacity or 0)
        ADS_DrumBung.writeTarget(streamId, spec)
    end
end

local function readPourState(streamId, spec)
    spec.isPouring = streamReadBool(streamId)
    if spec.isPouring then
        spec.pourLevel = streamReadFloat32(streamId)
        spec.pourCapacity = streamReadFloat32(streamId)
        ADS_DrumBung.readTarget(streamId, spec)
    end
end

function M:onWriteStream(streamId, connection)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    NetworkUtil.writeNodeObject(streamId, spec.vehicle)
    if streamWriteBool(streamId, spec.fillTypeIndex ~= nil) then
        streamWriteUIntN(streamId, spec.fillTypeIndex, FillTypeManager.SEND_NUM_BITS)
    end
    streamWriteFloat32(streamId, spec.fillLevel or 0)
    streamWriteFloat32(streamId, spec.capacity or 0)
    writePourState(streamId, spec)
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    -- The canister may not be synchronized yet on a joining client, so the
    -- id is resolved in onUpdate.
    spec.pendingVehicleId = NetworkUtil.readNodeObjectId(streamId)
    if streamReadBool(streamId) then
        spec.fillTypeIndex = streamReadUIntN(streamId, FillTypeManager.SEND_NUM_BITS)
    end
    spec.fillLevel = streamReadFloat32(streamId)
    spec.capacity = streamReadFloat32(streamId)
    readPourState(streamId, spec)

    updateVisuals(self)
    self:raiseActive()
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        streamWriteFloat32(streamId, spec.fillLevel or 0)
        writePourState(streamId, spec)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end

    if streamReadBool(streamId) then
        local spec = getSpec(self)
        spec.fillLevel = streamReadFloat32(streamId)
        readPourState(streamId, spec)
    end

    -- Remote clients learn about the pour here, so the sound follows the
    -- streamed state even when this tool is not active on their machine.
    updatePourSound(self)
    local spec = getSpec(self)
    if spec.isPouring or (spec.pourAnimation ~= nil and spec.pourAnimation.progress > 0) then
        self:raiseActive()
    end
end

-- ==========================================================
--                      HOLDER AND HOLDING
-- ==========================================================

function M:onCarryingPlayerChanged(player, lastPlayer)
    local spec = getSpec(self)

    if player == nil then
        resetPourAnimation(self)
    end

    if player ~= nil and g_localPlayer ~= nil and player == g_localPlayer and not spec.isReleased then
        -- Equip on the next update: the holder change is still in progress.
        spec.equipPending = true
        self:raiseActive()
    end

    if self.isServer and player == nil and lastPlayer ~= nil and not spec.isReleased then
        ADS_Canisters.onProxyLostServer(self)
        spec.deleteRequested = true
        self:raiseActive()
    end
end

function M:onHeldEnd()
    local spec = getSpec(self)
    if ADS_DrumPump ~= nil then ADS_DrumPump.stopLocal(self) end
    spec.pumpLabel = nil
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionTargetTimer = 0
    resetPourAnimation(self)
    updatePourSound(self)

    if isLocalOwner(self) then
        ADS_Canisters.requestPourStop(self)
        ADS_Canisters.cancelInstall(self, true)
    end

    -- Switching to another tool, putting the canister away or entering a
    -- vehicle sets it down, since a firm grip is the only way this proxy may
    -- exist. The pose is taken now (still the on-foot view); the request runs
    -- on the next update because this callback fires inside the game's own
    -- hand tool loops.
    if isLocalOwner(self) and not spec.isReleased and not spec.releaseRequested
        and spec.deferredReleasePose == nil then
        local x, y, z, rotY = ADS_Canisters.getReleasePose(self:getCarryingPlayer(), spec.vehicle)
        spec.deferredReleasePose = { x, y, z, rotY }
        self:raiseActive()
    end
end

-- ==========================================================
--                       INPUT HANDLING
-- ==========================================================

function M:onRegisterActionEvents()
    local spec = getSpec(self)
    if not self:getIsActiveForInput(true) then
        return
    end

    local _, eventId = self:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL_SECONDARY,
        self,
        M.onPutDownAction,
        false,
        true,
        false,
        true,
        nil
    )

    spec.putDownActionEventId = eventId
    if eventId ~= nil then
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(eventId, ADS_Canisters.getPutDownText(self))
        g_inputBinding:setActionEventActive(eventId, true)
    end

    -- Any held item (canister or part) can be destroyed.
    local _, destroyEventId = self:addActionEvent(
        InputAction.ADS_ITEM_DESTROY,
        self,
        M.onDestroyAction,
        false,
        true,
        false,
        true,
        nil
    )
    if destroyEventId ~= nil then
        g_inputBinding:setActionEventTextPriority(destroyEventId, GS_PRIO_LOW)
        g_inputBinding:setActionEventText(destroyEventId, g_i18n:getText("ads_item_destroy"))
        g_inputBinding:setActionEventActive(destroyEventId, true)
    end

    if spec.isDrumPump or spec.isDrumProxy then
        -- ADS_PlayerInput routes press/release to the focused in-world control.
        -- Outside that control the pump or drum has no primary action.
        local _, id = self:addActionEvent(InputAction.ACTIVATE_HANDTOOL, self, function() end,
            true, true, false, true, nil)
        if id ~= nil then g_inputBinding:setActionEventTextVisibility(id, false) end
        return
    end

    -- Parts and loose filters use the service-point action registered by ADS_PlayerInput.
    if spec.isToolProxy or spec.filterGripNode ~= nil or not spec.canPour then
        return
    end


    local _, pourEventId = self:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL,
        self,
        M.onPourAction,
        true,
        true,
        false,
        true,
        nil
    )

    spec.pourActionEventId = pourEventId
    spec.pourActionKey = nil
    spec.pumpLabel = nil
    if pourEventId ~= nil then
        g_inputBinding:setActionEventTextPriority(pourEventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(pourEventId, g_i18n:getText("ads_canister_pour"))
        g_inputBinding:setActionEventActive(pourEventId, true)
    end
end

function M.setPutDownActionText(handTool, text)
    local spec = getSpec(handTool)
    if spec ~= nil and spec.putDownActionEventId ~= nil and text ~= nil
        and g_inputBinding ~= nil and g_inputBinding.setActionEventText ~= nil then
        g_inputBinding:setActionEventText(spec.putDownActionEventId, text)
    end
end

function M:onPutDownAction(actionName, inputValue)
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isImpactWrench ~= nil
        and ADS_PlayerWorkshop.isImpactWrench(self)
        and ADS_PlayerWorkshop.isMiniGameActive ~= nil and ADS_PlayerWorkshop.isMiniGameActive()
        and ADS_PlayerWorkshop.localSession ~= nil then
        ADS_PlayerWorkshop.requestSession(ADS_PlayerWorkshop.localSession.vehicle, false,
            ADS_PlayerWorkshop.STOP_REASONS.PLAYER)
        return
    end
    ADS_Canisters.requestPourStop(self)
    ADS_Canisters.requestRelease(self)
end

function M:onPourAction(actionName, inputValue)
    if inputValue > 0 then
        if ADS_DrumPump ~= nil then
            local point = ADS_ServicePointHud.getWorldControlFocus(g_localPlayer, true)
            if point ~= nil and point.kind == "pumpFill" and point.tool == self then
                ADS_DrumPump.startLocal(self, point)
                return
            end
        end
        ADS_Canisters.requestPourStart(self)
    elseif ADS_DrumPump == nil or not ADS_DrumPump.stopLocal(self) then
        ADS_Canisters.requestPourStop(self)
    end
end


function M:onDestroyAction(actionName, inputValue)
    ADS_Canisters.requestDestroy(self)
end

-- ==========================================================
--                     UPDATE AND DRAW
-- ==========================================================

function M:onUpdate(dt)
    local spec = getSpec(self)
    if spec.pendingPumpPaint then updateVisuals(self) end

    if spec.pendingVehicleId ~= nil then
        local vehicle = NetworkUtil.getObject(spec.pendingVehicleId)
        if vehicle ~= nil then
            spec.pendingVehicleId = nil
            if not spec.isReleased then
                ADS_Canisters.parkFromClientSnapshot(vehicle)
            end
            if spec.canPour or spec.carryGripNode ~= nil then
                spec.pendingVehicle = vehicle
            else
                spec.vehicle = vehicle
                updateVisuals(self)
            end
        else
            self:raiseActive()
        end
    end

    -- Park once above. A newer release event may already have restored the
    -- item by the time its visuals finish synchronizing.
    local pending = spec.pendingVehicle
    if pending ~= nil then
        local units = spec.canPour and pending.spec_fillUnit ~= nil and pending.spec_fillUnit.fillUnits or nil
        if spec.isReleased or pending.isDeleted then
            spec.pendingVehicle = nil
        elseif pending.components ~= nil and (not spec.canPour or (units ~= nil and units[ADS_Canisters.FILL_UNIT_INDEX] ~= nil))
            and (pending.getIsSynchronized == nil or pending:getIsSynchronized()) then
            spec.vehicle, spec.pendingVehicle = pending, nil
            updateVisuals(self)
        else
            self:raiseActive()
        end
    end

    -- A linked pair must keep supplying power when the player gets into
    -- the recipient. Keep the set-down pose until the link ends.
    if spec.deferredReleasePose ~= nil
        and (self.shouldDeferJumperRelease == nil or not self:shouldDeferJumperRelease()) then
        local pose = spec.deferredReleasePose
        spec.deferredReleasePose = nil
        if isLocalOwner(self) and not spec.isReleased and not self:getIsHeld() then
            ADS_Canisters.requestRelease(self, pose[1] ~= nil and pose or nil)
        end
    elseif spec.deferredReleasePose ~= nil and self:getIsHeld() then
        spec.deferredReleasePose = nil
    end

    if isLocalOwner(self) and not spec.isToolProxy and spec.filterGripNode == nil and spec.carryGripNode == nil then
        ADS_Canisters.updatePourClient(self)
        updatePrimaryActionTarget(self, dt)
        ADS_Canisters.updateInstallClient(self, dt)
    end

    updatePourSound(self)
    if spec.isPouring then
        -- Keep the looped pour sample maintained every frame while it runs.
        self:raiseActive()
    end

    if spec.equipPending then
        local player = self:getCarryingPlayer()
        if player == nil or player ~= g_localPlayer or spec.isReleased then
            spec.equipPending = false
        elseif self:getIsSynchronized() then
            spec.equipPending = false
            if player.currentHandTool ~= self then
                player:setCurrentHandTool(self)
            end
        else
            self:raiseActive()
        end
    end

    if self.isServer then
        ADS_Canisters.updatePourServer(self, dt)

        if spec.vehicle ~= nil and spec.vehicle.isDeleted and not spec.isReleased then
            -- The canister vanished (sold or removed): nothing to put back.
            spec.isReleased = true
            spec.deleteRequested = true
        end

        if spec.deleteRequested and not self.isDeleted then
            spec.deleteRequested = false
            ADS_Canisters.deleteProxyDeferred(self)
        end
    end

    if not updatePumpFill(self, dt) then
        updatePourAnimation(self, dt)
        updatePourEffect(self, dt)
    end
end

--- Kind, unconverted amount, capacity and optional fill type or grease tier.
--- Resolve the live item here so a new fluid or cartridge is visible without re-equipping.
function M.getHeldSupply(handTool)
    local spec = handTool ~= nil and not handTool.isDeleted and getSpec(handTool) or nil
    if spec == nil or spec.isReleased or spec.releaseRequested or not handTool:getIsHeld()
        or not isLocalOwner(handTool) then return end
    if spec.canPour then
        local fillType, liters = ADS_Canisters.getHeldPourFluid(handTool)
        return "canister", liters, spec.capacity, fillType
    elseif spec.isToolProxy then
        if ADS_DrainPanHandTool.getSpec(handTool) ~= nil then
            local pan = ADS_DrainPanHandTool.getPan(handTool)
            if pan == nil then return end
            local fillType, liters, capacity = ADS_OilDrainCart.getWasteFluid(pan)
            return "drainPan", liters < 0.01 and 0 or liters, capacity, fillType
        end
        return adsHandTools.getHeldSupply(handTool)
    elseif handTool.adsCarryMlTitle ~= nil then
        local item = spec.vehicle
        if item == nil or item.isDeleted then return end
        local kind = handTool.adsCarryMlTitle == "ads_lever_oiler_name" and "oiler" or "chainOil"
        return kind, item:getFillUnitFillLevel(1), item:getFillUnitCapacity(1)
    end
end

function M:onDraw()
    local spec = getSpec(self)
    if spec.isToolProxy or spec.filterGripNode ~= nil or not self:getIsHeld() or not isLocalOwner(self)
        or g_currentMission == nil then return end

    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon, ADS_Hud.COLOR_HINT_WARNING)
    end
    if spec.canPour and spec.pumpLabel == nil and ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            spec.actionContextText or g_i18n:getText(spec.pourActionKey or "ads_canister_pour"), nil, spec.actionTargetName)
    end

    -- Carried parts such as batteries and filters keep their native condition lines.
    if not spec.canPour and self.adsCarryMlTitle == nil and ADS_ConsumablePack ~= nil
        and g_currentMission.addExtraPrintText ~= nil then
        for _, line in ipairs(ADS_ConsumablePack.getInfoLines(spec.vehicle)) do
            g_currentMission:addExtraPrintText(string.format("%s: %s", line.title, line.value))
        end
    end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerFunctions(handToolType)
    SpecializationUtil.registerFunction(handToolType, "setCanisterVehicle", M.setCanisterVehicle)
    SpecializationUtil.registerFunction(handToolType, "getCanisterVehicle", M.getCanisterVehicle)
end

function M.registerEventListeners(handToolType)
    SpecializationUtil.registerEventListener(handToolType, "onLoad", M)
    SpecializationUtil.registerEventListener(handToolType, "onDelete", M)
    SpecializationUtil.registerEventListener(handToolType, "onUpdate", M)
    SpecializationUtil.registerEventListener(handToolType, "onDraw", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onCarryingPlayerChanged", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handToolType, "onRegisterActionEvents", M)
end

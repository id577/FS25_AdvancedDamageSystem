-- Shared incremental building scanner, room heat exchange and ads_room view.
-- ADS_RoomHeating owns live server sites. Only the selected view samples
-- labels or builds debug geometry. Closing it leaves live sites running.
-- Mounted thermometers can observe the live heat solver's extrema.
-- Measured exterior openings increase heat loss in proportion to area.
-- Thermostats keep supplying heat while a measured room is open.
-- Distinguish the per-building cap from an unmeasurable bay for appliances.
-- Live appliances sharing a target form a single thermostat stage. Split
-- game time at its switching points, including during sleep and fast time.
-- Attribute the live stage run time to each appliance at its selected power.
-- Cross-tariff metering uses those same segments and skipped cycles.
-- The shared loss percentage scales outdoor exchange only. Changing it
-- reuses measured surfaces and preserves heat transfer between bays.
-- The indoor mask includes open sheds.
-- Confirmed gate leaves invalidate the perimeter immediately. For other
-- animations, check unresolved openings and unassigned moving collisions
-- under the normal ray budget while keeping the last heat graph active.
-- Refine narrow seams in two passes and infer closed, non-colliding
-- pedestrian doors from their hinge and mesh inside an animated gate.
-- Paired swing gates can also confirm the extent of short colliders
-- from the two fixed hinges and a neighbouring physical hit.
-- Sample the roof first to keep both wall bands inside low garages.
-- Fit marked sides by consensus, then measure across the
-- actual bay where the painted area also covers neighbouring rooms. Follow
-- matching openings in the same building and test the connected bays together.
-- Optional sandbox heater mode uses the mission clock for exchange between rooms
-- and losses to virtual weather. In single player only, the air at each
-- nearby engine drives temporary ADS thermal changes on that same clock.
-- Plain scans and multiplayer sandbox sessions are observation only.
-- A remote plain scan requests readings only for the command position
-- while the view is open. Virtual heaters never request server data.
ADS_RoomProbe = ADS_RoomProbe or {}
local M = ADS_RoomProbe
local current
local queryId = 0

local WALL = {0.32, 0.94, 0.18}
local DOOR = {1, 0.69, 0.08}
local GAP = {1, 0.12, 0.08}
local ROOF = {0.1, 0.83, 1}
local WHITE = {1, 1, 1}

-- ==========================================================
--                  BUILDING AND FOOTPRINT
-- ==========================================================

local function valid(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

local function setAxes(room, ux, uz, vx, vz)
    room.ux, room.uz, room.vx, room.vz = ux, uz, vx, vz
end

local function selectArea(room, onlyBuilding, mountedHeight)
    local system = g_currentMission.placeableSystem
    local best
    local margin = mountedHeight and ADS_Config.ROOM_PROBE.EDGE_TOLERANCE or 0
    for _, building in pairs(onlyBuilding and {onlyBuilding} or system and system.placeables or {}) do
        if not building.isDeleted and not building.isDeleting and valid(building.rootNode) then
            if room.roots then room.roots[building.rootNode] = building end
            local spec = building.spec_indoorAreas
            if spec and spec.areas then
                for index, area in ipairs(spec.areas) do
                    if valid(area.start) and valid(area.width) and valid(area.height) then
                        local x, y, z = getWorldTranslation(area.start)
                        local wx, _, wz = getWorldTranslation(area.width)
                        local hx, _, hz = getWorldTranslation(area.height)
                        local ax, az, bx, bz = wx - x, wz - z, hx - x, hz - z
                        local w, h = math.sqrt(ax*ax + az*az), math.sqrt(bx*bx + bz*bz)
                        local dx, dz = room.x - x, room.z - z
                        local u, v = dx*ax + dz*az, dx*bx + dz*bz
                        -- Both edges are horizontal distances. Prefer the closest
                        -- floor, then the smaller bay if footprints overlap.
                        local height = room.y - y
                        local score = math.abs(height) * 10000 + w*h
                        local validHeight = math.abs(height) < 4
                        if mountedHeight then validHeight = height >= -0.25 and height <= 34 end
                        if w > 1 and h > 1 and math.abs(ax*bx + az*bz) < 0.01*w*h
                                and u >= -margin*w and u <= w*(w+margin) and v >= -margin*h and v <= h*(h+margin)
                                and validHeight and (not best or score < best) then
                            best = score
                            room.building, room.area = building, index
                            setAxes(room, ax/w, az/w, bx/h, bz/h)
                            room.bounds = {u/w, w - u/w, v/h, h - v/h}
                        end
                    end
                end
            end
        end
    end
end

-- AnimatedObject discards its frames after building the animation curve.
local function hingeTurn(curve)
    if not curve or not curve.get then return end
    local x, y, z, rx, ry, rz = curve:get(0)
    local bx, by, bz, brx, bry, brz = curve:get(1)
    if ry and bry and math.abs(bry-ry) > 0.5 and x == bx and y == by and z == bz
            and rx == brx and rz == brz then return bry-ry end
end

local function pairedHinges(parts)
    if not parts or #parts ~= 2 then return end
    local a, b = parts[1], parts[2]
    local left, right = hingeTurn(a.animCurve), hingeTurn(b.animCurve)
    if not left or not right or left*right >= 0 or not valid(a.node) or not valid(b.node) then return end
    local x, y, z = getWorldTranslation(a.node)
    local bx, by, bz = getWorldTranslation(b.node)
    local dx, dz = bx-x, bz-z
    local width = math.sqrt(dx*dx + dz*dz)
    if width < 1 or math.abs(y-by) > 0.2 then return end
    return {x = x, z = z, ux = dx/width, uz = dz/width, width = width}
end

-- Only consider independently hinged, visual-only shapes on another leaf.
local function findInsetDoors(room)
    room.insetDoors = nil
    if not ClassIds then return end
    for _, entry in ipairs(room.animations) do
        for _, part in pairs(entry.object.animation.parts or {}) do
            local curve, node = part.animCurve, part.node
            if curve and valid(node) then
                local parent = room.parts[getParent(node)]
                if parent and parent ~= entry and hingeTurn(curve)
                        and getHasClassId(node, ClassIds.SHAPE) and not getIsNonRenderable(node) then
                    local door = {node = node, part = entry, parent = parent}
                    if parent.pair then
                        -- Multiple independent doors need their own mesh bounds.
                        if parent.pair.door == nil then parent.pair.door = door else parent.pair.door = false end
                    end
                    if getShapeBoundingSphere and getRigidBodyType(node) == RigidBodyType.NONE
                            and getNumOfChildren(node) == 0 then
                        room.insetDoors = room.insetDoors or {}
                        table.insert(room.insetDoors, door)
                    end
                end
            end
        end
    end
end

local function trackBuilding(room, building)
    room.building = building
    room.root = building and building.rootNode
    -- For a baked map shell, still reject hits from registered neighbours.
    if building then room.roots = nil end
    room.mapOnly = not building
    room.animations, room.parts = {}, {}
    room.hasPairs = false
    local spec = building and building.spec_animatedObjects
    for _, object in ipairs(spec and spec.animatedObjects or {}) do
        local anim = object.animation
        if anim then
            local entry = {object = object, time = anim.time, pair = pairedHinges(anim.parts)}
            if entry.pair then room.hasPairs = true end
            table.insert(room.animations, entry)
            for _, part in pairs(anim.parts or {}) do
                if part.node then room.parts[part.node] = entry end
            end
            if anim.clipRootNode and anim.clipRootNode ~= room.root then
                room.parts[anim.clipRootNode] = entry
            end
        end
    end
    findInsetDoors(room)
end

-- ==========================================================
--                    PHYSICS SAMPLING
-- ==========================================================

-- Static walls and animated gates can use the same collision group. Walk
-- both the shape and the actor chain: compound bodies may report either.
local function owner(room, node)
    local part
    while node and node ~= 0 do
        if node == room.root then return room.building, part end
        if room.roots and room.roots[node] then return room.roots[node] end
        part = part or room.parts[node]
        node = getParent(node)
    end
end

local function onHit(room, actor, x, y, z, distance, nx, ny, nz, subShapeIndex, shape)
    if not valid(actor) or actor == g_terrainNode or getHasTrigger(actor)
            or (room.hit and room.hit.distance <= distance) then return true end
    local body = getRigidBodyType(actor)
    if body ~= RigidBodyType.STATIC and body ~= RigidBodyType.KINEMATIC then return true end
    local building, part
    if valid(shape) then
        if getHasTrigger(shape) then return true end
        building, part = owner(room, shape)
    end
    if not building then building, part = owner(room, actor) end
    if (room.root and building ~= room.building) or (room.mapOnly and building) then return true end
    room.hit = {x = x, y = y, z = z, distance = distance, nx = nx, nz = nz,
        building = building, part = part, moving = part ~= nil or body == RigidBodyType.KINEMATIC}
    return true
end

local function cast(room, x, y, z, dx, dy, dz, distance)
    room.hit = nil
    local probe = room.probe or room
    probe.rays = probe.rays + 1
    raycastAll(x, y, z, dx, dy, dz, distance, "onHit", room, room.mask, false, true)
    return room.hit
end

local function line(room, color, x, y, z, xx, yy, zz)
    if (room.probe or room) ~= current then return end
    room.lines[#room.lines + 1] = {color, x, y, z, xx, yy, zz}
end

-- Map objects without indoorAreas have no reliable extent. Try the roof
-- from both sides, then a wall, before giving up on building ownership.
local function prepare(room)
    local cfg = ADS_Config.ROOM_PROBE
    local x, y, z = room.x, room.y + cfg.WALL_HEIGHTS[1], room.z
    if not room.area then
        local top = cast(room, x, y, z, 0, 1, 0, 34) or cast(room, x, y + 34, z, 0, -1, 0, 34)
        room.top = top
        room.building = top and top.building
        if not room.building then
            local wall = cast(room, x, y, z, 1, 0, 0, cfg.MAX_DISTANCE)
                or cast(room, x, y, z, 0, 0, 1, cfg.MAX_DISTANCE)
            if wall then
                if not top then room.building = wall.building end
                local length = math.sqrt(wall.nx^2 + wall.nz^2)
                if length > 0.9 then setAxes(room, wall.nx/length, wall.nz/length, -wall.nz/length, wall.nx/length) end
            end
        end
        if room.building then
            local dx, _, dz = localDirectionToWorld(room.building.rootNode, 1, 0, 0)
            local length = math.sqrt(dx*dx + dz*dz)
            if length > 0.01 then setAxes(room, dx/length, dz/length, -dz/length, dx/length) end
        end
    end
    if not room.probe then trackBuilding(room, room.building) end
    room.leaves = {}
    room.directions = {{-room.ux, -room.uz}, {room.ux, room.uz}, {-room.vx, -room.vz}, {room.vx, room.vz}}
    room.measured = {}
end

-- Spread the probes across each side. The player and two symmetric rays
-- can all land on a row of posts or a short interior wall (mapUS garage01).
-- Use the median of the most frequently observed wall plane. Resolve ties
-- towards the painted edge and never let an isolated hit shrink a large bay.
-- The first pass favours the middle of the mask to avoid side stalls.
local SIDE_FRACTIONS = {0.20, 0.29, 0.39, 0.48, 0.61, 0.71, 0.80}
local function wallDistance(hits, expected)
    table.sort(hits)
    local first, best, support = 1, expected, 0
    for last, d in ipairs(hits) do
        while d - hits[first] > 0.45 do first = first + 1 end
        local count = last - first + 1
        local candidate = hits[math.floor((first + last) / 2)]
        if (count >= 3 or math.abs(candidate - expected) <= ADS_Config.ROOM_PROBE.EDGE_TOLERANCE)
                and (count > support or (count == support and math.abs(candidate - expected) < math.abs(best - expected))) then
            best, support = candidate, count
        end
    end
    return best
end

local function unmarkedDistance(room, x, y, z, dx, dz, reach)
    local hit = cast(room, x, y, z, dx, 0, dz, reach)
    if hit then return hit.distance end
    local back = cast(room, x + dx*reach, y, z + dz*reach, -dx, 0, -dz, reach)
    if back then return reach - back.distance end
end

local function measureSide(room, i)
    local cfg = ADS_Config.ROOM_PROBE
    local dx, dz = unpack(room.directions[i])
    local x, y, z = room.x, room.y + cfg.WALL_HEIGHTS[1], room.z
    local bounds = room.bounds
    local d
    if bounds then
        local axis = i <= 2 and 3 or 1
        local across = room.firstFit or bounds
        if room.firstFit and math.abs(across[axis] - bounds[axis]) <= cfg.EDGE_TOLERANCE
                and math.abs(across[axis+1] - bounds[axis+1]) <= cfg.EDGE_TOLERANCE then
            room.measured[i] = room.firstFit[i]
            return
        end
        local tx, tz = unpack(room.directions[axis + 1])
        local span = across[axis] + across[axis + 1]
        local lane = room.lane or 0
        local offset = lane == 0 and 0 or span*SIDE_FRACTIONS[lane] - across[axis]
        local hit = cast(room, x + tx*offset, y, z + tz*offset, dx, 0, dz, bounds[i] + cfg.EDGE_TOLERANCE)
        local hits = room.sideHits or {}
        if hit then hits[#hits + 1] = hit.distance end
        if lane < #SIDE_FRACTIONS then
            room.lane, room.sideHits = lane + 1, hits
            return
        end
        room.lane, room.sideHits = nil, nil
        d = wallDistance(hits, room.firstFit and room.firstFit[i] or bounds[i])
    else
        d = unmarkedDistance(room, x, y, z, dx, dz, cfg.MAX_DISTANCE)
    end
    room.measured[i] = d or false
    local length = d or 8
    line(room, d and WALL or GAP, x, y, z, x + dx*length, y, z + dz*length)
end

local function setFootprint(room)
    local cfg = ADS_Config.ROOM_PROBE
    local bounds = room.measured
    local sides = 0
    for i = 1, 4 do
        if bounds[i] then sides = sides + 1 end
    end
    if sides < 4 then
        if room.top then
            line(room, ROOF, room.x, room.y + 1, room.z, room.x, room.top.y, room.z)
        end
        return room.top and sides >= 2 and "open" or "unbounded"
    end
    room.w, room.h = bounds[1] + bounds[2], bounds[3] + bounds[4]
    room.ox = room.x - room.ux*bounds[1] - room.vx*bounds[3]
    room.oz = room.z - room.uz*bounds[1] - room.vz*bounds[3]
    if room.w <= 1 or room.h <= 1 or room.w > 2*cfg.MAX_DISTANCE or room.h > 2*cfg.MAX_DISTANCE then
        return "unbounded"
    end
end

local function makePlan(room)
    local cfg = ADS_Config.ROOM_PROBE
    local jobs = {}
    local function side(id, x, z, tx, tz, nx, nz, length, depth)
        local count = math.ceil(length / cfg.WALL_STEP)
        local step = length / count
        local inset = math.min(cfg.EDGE_TOLERANCE, depth * 0.45)
        for _, height in ipairs(cfg.WALL_HEIGHTS) do
            for i = 1, count do
                local offset = (i - 0.5) * step
                jobs[#jobs + 1] = {side = id, height = height,
                    x = x + tx*offset, y = room.y + height, z = z + tz*offset,
                    dx = nx, dz = nz, sx = tx*step*0.5, sz = tz*step*0.5, inset = inset}
            end
        end
    end
    local x, z, ux, uz, vx, vz = room.ox, room.oz, room.ux, room.uz, room.vx, room.vz
    local w, h = room.w, room.h
    for i = 1, 3 do
        for j = 1, 3 do
            local a, b = (i - 0.5)*w/3, (j - 0.5)*h/3
            jobs[#jobs + 1] = {x = x + ux*a + vx*b, y = room.y + 1, z = z + uz*a + vz*b}
        end
    end
    jobs[#jobs + 1] = {x = room.x, y = room.y + 1, z = room.z}
    room.roofCount = #jobs
    side(1, x, z, ux, uz, -vx, -vz, w, h)
    side(2, x + vx*h, z + vz*h, ux, uz, vx, vz, w, h)
    side(3, x, z, vx, vz, -ux, -uz, h, w)
    side(4, x + ux*w, z + uz*w, vx, vz, ux, uz, h, w)
    room.jobs, room.wallLimit = jobs, nil
end

local function fitWallHeight(room)
    -- Use the highest roof hit so a crossbeam cannot lower the entire scan.
    -- Keep the previous vehicle ceiling until the whole scan is complete.
    local ceiling
    for i = 1, room.roofCount do
        local hit = room.jobs[i].hit
        if hit then ceiling = math.max(ceiling or hit.y, hit.y) end
    end
    room.scannedCeiling = ceiling
    local cfg = ADS_Config.ROOM_PROBE
    local limit = ceiling and math.max(cfg.WALL_HEIGHTS[1], ceiling - room.y - cfg.WALL_CEILING_CLEARANCE)
    if limit and limit >= cfg.WALL_HEIGHTS[2] then limit = nil end
    if limit == room.wallLimit then return end
    room.wallLimit = limit
    -- Only move the physical ray. The nominal band still pairs opposite
    -- sides of a passage and determines its share of the opening area.
    for i = room.roofCount + 1, #room.jobs do
        local job = room.jobs[i]
        local y = room.y + math.min(job.height, limit or job.height)
        if job.y ~= y then job.y, job.hit = y, nil end
    end
end

-- The hinge-to-centre distance estimates half the width of a flat leaf.
-- Cache only the closed pose. An open leaf must never seal its own hole.
local function measureInsetDoor(door)
    local node = door.node
    local x, y, z, radius = getShapeBoundingSphere(node)
    if not radius or radius <= 0 then return end
    local hx, _, hz = getWorldTranslation(node)
    local cx, cy, cz = localToWorld(node, x, y, z)
    local dx, dz = cx-hx, cz-hz
    local half = math.sqrt(dx*dx + dz*dz)
    if half < 0.25 or half > 0.9 then return end
    local _, top = localToWorld(node, x, y + math.sqrt(math.max(0, radius*radius - x*x - z*z)), z)
    local height = math.abs(top-cy)
    if height < 0.75 or height > 1.6 then return end
    door.x, door.y, door.z = cx, cy, cz
    door.ux, door.uz, door.half, door.height = dx/half, dz/half, half, height
end

local function insetHit(room, job, x, y, z)
    local doors = (room.probe or room).insetDoors
    if not doors then return end
    for _, door in ipairs(doors) do
        if door.part.object.animation.time == 0 and door.parent.object.animation.time == 0 then
            if not door.measured then
                door.measured = true
                measureInsetDoor(door)
            end
            if door.x and math.abs(y-door.y) <= door.height
                    and math.abs(door.ux*job.dx + door.uz*job.dz) < 0.15 then
                local dx, dz = door.x-x, door.z-z
                local depth = dx*job.dx + dz*job.dz
                if math.abs(depth) <= job.inset and math.abs(dx*door.ux + dz*door.uz) <= door.half then
                    return {x = x + depth*job.dx, y = y, z = z + depth*job.dz,
                        moving = true, part = door.part, parent = door.parent}
                end
            end
        end
    end
end

-- A background check needs the same reverse and jamb tests as a scan,
-- but must not overwrite live hits or advance the scanner's cursor.
local function readSample(room, job, cursor)
    local x, y, z = job.x, job.y, job.z
    local hit
    -- Some collision meshes have only one face. The reverse query consumes
    -- another budget slot, even if the first ray was the last of this frame.
    if job.side then
        local sign = cursor.reverse and -1 or 1
        local dx, dz = job.dx*sign, job.dz*sign
        if cursor.jamb then
            x, z = x + job.dz*cursor.jamb, z - job.dx*cursor.jamb
        end
        hit = cast(room, x - dx*job.inset, y, z - dz*job.inset, dx, 0, dz, 2*job.inset)
    elseif cursor.reverse then
        hit = cast(room, x, y + 34, z, 0, -1, 0, 34)
    else
        hit = cast(room, x, y, z, 0, 1, 0, 34)
    end
    if not hit and not cursor.reverse then
        cursor.reverse = true
        return
    end
    cursor.reverse = false
    -- Probe each flank at half reach first, extending only the missing
    -- flank. A miss in a long open run needs no further seam checks.
    if job.side then
        hit = hit or insetHit(room, job, x, y, z)
        local previous = room.jobs[cursor.index - 1]
        local reach = ADS_Config.ROOM_PROBE.JAMB_REACH_M
        if not cursor.jamb and not hit and previous and previous.hit
                and previous.side == job.side and previous.height == job.height then
            cursor.jamb = -reach/2
            return
        elseif cursor.jamb and not hit and math.abs(cursor.jamb) < reach then
            cursor.jamb = cursor.jamb*2
            return
        elseif cursor.jamb and cursor.jamb < 0 and hit then
            cursor.flank, cursor.jamb = hit, reach/2
            return
        elseif cursor.jamb then
            local flank = cursor.flank
            if hit and flank and (flank.moving or hit.moving)
                    and math.abs((hit.x-flank.x)*job.dx + (hit.z-flank.z)*job.dz) < ADS_Config.ROOM_PROBE.JAMB_DEPTH_M then
                if flank.parent or (not hit.parent and flank.moving) then hit = flank end
            else
                hit = nil
            end
            cursor.jamb, cursor.flank = nil, nil
        end
    end
    return true, hit
end

local function queueCheck(room, job, index)
    local probe = room.probe or room
    job.bay, job.index = room, index
    probe.checks[#probe.checks + 1] = job
end

local function sample(room, job)
    local done, hit = readSample(room, job, room)
    if not done then return end
    job.hit = hit
    if hit and job.side and hit.part then
        room.leaves[hit.part] = true
        if hit.parent then
            room.leaves[hit.parent], hit.parent.active = true, true
        end
        -- A newly discovered leaf can move before the scan finishes.
        hit.part.active = true
    elseif (not hit and (not job.side or not (room.probe or room).hasPairs)) or (hit and hit.moving) then
        queueCheck(room, job, room.index)
    end
    room.index = room.index + 1
end

-- ==========================================================
--                    CONNECTED ROOMS
-- ==========================================================

-- A partly moved leaf may leave a slit narrower than the sample spacing.
-- Include its span in the search, even if all the rays still hit the leaf.
local function opening(job)
    if not job.hit then return true end
    local part = job.hit.part
    return part and part.time and part.time > 0 and part.time < 1
end

-- Without mesh bounds a hinge alone cannot tell which way the panel
-- extends. Prefer the closest lower opening and keep a separate hole on
-- the opposite side open, including its upper band.
local function oppositeOpening(room, index, job, pair, offset)
    local step = 2*(job.sx*pair.ux + job.sz*pair.uz)
    local delta = math.floor(offset/step + 0.5)
    if delta == 0 then return false end
    if job.height ~= ADS_Config.ROOM_PROBE.WALL_HEIGHTS[1] then
        local length = job.side <= 2 and room.w or room.h
        index = index - math.ceil(length/ADS_Config.ROOM_PROBE.WALL_STEP)
    end
    local near = room.jobs[index + delta]
    if not near or near.side ~= job.side or near.height ~= ADS_Config.ROOM_PROBE.WALL_HEIGHTS[1] then return false end
    local other = offset - delta*step
    return offset*other < 0 and math.abs(other) > 0.1 and (not near.hit or near.hit.inferred or near.hit.parent ~= nil)
end

-- Use the completed row so either scan direction works. Never extend an
-- inferred hit into another gap or bridge the space between unrelated gates.
local function pairedHit(room, index, job, adjacent)
    if not adjacent or adjacent.side ~= job.side or adjacent.height ~= job.height then return end
    local hit = adjacent.hit
    local gate = hit and hit.part
    local pair = gate and gate.pair
    if not pair or hit.inferred or gate.time ~= 0 then return end
    local dx, dz = job.x-pair.x, job.z-pair.z
    local along = dx*pair.ux + dz*pair.uz
    local depth = dx*pair.uz - dz*pair.ux
    if math.abs(pair.ux*job.dx + pair.uz*job.dz) > 0.05 or math.abs(depth) > job.inset
            or math.abs((hit.x-pair.x)*pair.uz - (hit.z-pair.z)*pair.ux) > 0.3 then return end
    local edge = math.min(along, pair.width-along)
    if edge < -0.10 then return end
    local part = gate
    -- Both leaves meet at the centre. A narrow joint here can miss both
    -- colliders just as the sample at an outer hinge can miss its jamb.
    if edge > 0.35 and math.abs(along-pair.width/2) > 0.10 then
        local door = pair.door
        if not door then return end
        if not door.hx then
            local x, _, z = getWorldTranslation(door.node)
            door.hx, door.hz = x, z
        end
        local offset = (door.hx-job.x)*pair.ux + (door.hz-job.z)*pair.uz
        if math.abs(offset) > 1.2 or oppositeOpening(room, index, job, pair, offset) then return end
        if job.height == ADS_Config.ROOM_PROBE.WALL_HEIGHTS[1] then
            -- An initially open visual door has no collider to change on
            -- closure. Track its animation as soon as the gap identifies it.
            room.leaves[door.part], door.part.active = true, true
            if door.part.time ~= 0 then return end
            part = door.part
        end
    end
    return {moving = true, inferred = true, part = part, x = job.x-depth*pair.uz,
        y = job.y, z = job.z+depth*pair.ux}
end

local function collectGaps(room)
    local gaps, sides = {}, {}
    local hasPairs = (room.probe or room).hasPairs
    local run
    for i = room.roofCount + 1, #room.jobs do
        local job = room.jobs[i]
        if hasPairs and not job.hit then
            job.hit = pairedHit(room, i, job, room.jobs[i-1]) or pairedHit(room, i, job, room.jobs[i+1])
            if job.hit then
                local part = job.hit.part
                room.leaves[part], part.active = true, true
            else
                queueCheck(room, job, i)
            end
        end
        if opening(job) then
            if not run or run.side ~= job.side or run.height ~= job.height then
                run = {room = room, side = job.side, height = job.height, first = job,
                    dx = job.dx, dz = job.dz, half = 0, width = 0}
                gaps[#gaps + 1] = run
            end
            run.x, run.z = (run.first.x + job.x)/2, (run.first.z + job.z)/2
            local half = math.sqrt(job.sx*job.sx + job.sz*job.sz)
            run.half = run.half + half
            -- A partly moved leaf contributes less than an unobstructed ray.
            run.width = run.width + 2*half*(job.hit and job.hit.part.time or 1)
        else
            sides[job.side] = true
            run = nil
        end
        job.gap = run
    end
    room.gaps, room.sides = gaps, sides
end

-- Only pair opposing apertures on the same wall. Their sample grids are
-- independent, so each end of the opening can differ by up to one step.
local function matches(a, b)
    if a.height ~= b.height or a.dx*b.dx + a.dz*b.dz > -0.99 then return false end
    local x, z = a.x - b.x, a.z - b.z
    local offset = math.abs(x*a.dz - z*a.dx)
    return math.abs(x*a.dx + z*a.dz) < 0.6 and offset < a.half + b.half
        and offset + math.abs(a.half - b.half) <= ADS_Config.ROOM_PROBE.WALL_STEP
end

local function findPassages(rooms, room)
    for _, other in ipairs(rooms) do
        for _, a in ipairs(other.gaps) do
            if not a.linked then
                for _, b in ipairs(room.gaps) do
                    if not b.peer and matches(a, b) then
                        b.peer = a
                        break
                    end
                end
            end
        end
    end
end

-- In a low garage the upper ray may pass under a lintel that the taller
-- neighbour hits at 3 m. Require the exact same span as a covered passage
-- below it, and only infer a connection if the other ray is above our roof.
local function passageBelow(gap)
    local room = gap.room
    local heights = ADS_Config.ROOM_PROBE.WALL_HEIGHTS
    if not room.wallLimit or gap.height ~= heights[2] then return end
    for _, lower in ipairs(room.gaps) do
        if lower.height == heights[1] and lower.side == gap.side and lower.x == gap.x
                and lower.z == gap.z and lower.half == gap.half then
            local other = lower.linked or (lower.covered and lower.peer and lower.peer.room)
            if other and other.y + (other.wallLimit or heights[2]) >= room.scannedCeiling then
                return lower
            end
        end
    end
end

local function connect(probe, room, limit)
    if not room.gaps then
        collectGaps(room)
        if room == probe then
            probe.rooms[1] = room
            return true
        end
        findPassages(probe.detached or probe.rooms, room)
    end
    local connected = false
    for _, gap in ipairs(room.gaps) do
        local peer = gap.peer
        if peer and not gap.covered then
            -- Facing doors can belong to separate wings across a strip of
            -- open sky. Check the threshold itself, within the shared budget.
            if probe.rays + 2 > limit then return false end
            local x, z = (gap.x + peer.x)/2, (gap.z + peer.z)/2
            local y = room.y + 1
            if cast(room, x, y, z, 0, 1, 0, 34) or cast(room, x, y + 34, z, 0, -1, 0, 34) then
                gap.covered = true
            else
                gap.peer = nil
            end
        end
        if gap.peer then
            connected = true
        elseif not room.sides[gap.side] and not room.seed and not room.zone and not passageBelow(gap) then
            -- A full-width gate is valid if the whole side leads back inside.
            -- A porch with an independent missing side remains an exit.
            return true
        end
    end
    if connected or (probe.detached and (room.zone or room.seed)) then
        for _, gap in ipairs(room.gaps) do
            if gap.peer then
                gap.linked, gap.peer.linked = gap.peer.room, room
                -- Split the wall thickness at the middle of the confirmed
                -- opening. An engine crossing it must not fall through to outside.
                local depth = ((gap.peer.x - gap.x)*gap.dx + (gap.peer.z - gap.z)*gap.dz)/2
                gap.threshold, gap.peer.threshold = depth, depth
                gap.width = (gap.width + gap.peer.width)/2
                gap.peer.width = gap.width
                gap.peer = nil
            end
        end
        local rooms = probe.detached or probe.rooms
        rooms[#rooms + 1] = room
    end
    return true
end

local function contains(room, x, z, margin)
    if not room.jobs then return false end
    margin = margin or 0
    local dx, dz = x - room.ox, z - room.oz
    local u, v = dx*room.ux + dz*room.uz, dx*room.vx + dz*room.vz
    return u >= -margin and u <= room.w + margin and v >= -margin and v <= room.h + margin
end

local function neighbour(probe, gap)
    local cfg = ADS_Config.ROOM_PROBE
    local x, z = gap.x + gap.dx*cfg.EDGE_TOLERANCE, gap.z + gap.dz*cfg.EDGE_TOLERANCE
    for _, room in ipairs(probe.cache) do
        if contains(room, x, z) or (room.x == x and room.z == z) then
            if not room.visited then return room end
            return nil
        end
    end
    local slot = #probe.cache + 1
    if slot > cfg.MAX_ROOMS then
        -- Reuse a disconnected slot before giving up on a new opening.
        for i, room in ipairs(probe.cache) do
            if not room.visited and not room.zone and not room.seed then slot = i break end
        end
        if slot > cfg.MAX_ROOMS then return nil end
    end
    local room = {probe = probe, x = x, y = probe.y, z = z, lines = {}, root = probe.root,
        parts = probe.parts, mask = probe.mask, onHit = onHit}
    selectArea(room, probe.building)
    if not room.area then return nil end
    probe.cache[slot] = room
    return room
end

local function nextRoom(probe)
    if not probe.area then return end
    for _, room in ipairs(probe.detached or probe.rooms) do
        for _, gap in ipairs(room.gaps) do
            if not gap.checked and not gap.linked then
                gap.checked = true
                local candidate = neighbour(probe, gap)
                if candidate then return candidate end
            end
        end
    end
    -- Check previously discovered, now isolated rooms last. Their own exterior
    -- doors and mutual passages still affect cooling, never the main enclosure.
    if probe.heat then
        for _, room in ipairs(probe.cache) do
            if (room.zone or room.seed) and not room.visited then
                probe.detached = probe.detached or {}
                return room
            end
        end
    end
end

-- Rebuild reachability from the command position after every door change.
-- Keep the measured geometry and static hits, including in disconnected bays.
local function restart(probe)
    probe.checks, probe.checkIndex, probe.checkAgain = {}, nil, nil
    probe.checkCursor = nil
    for i = #probe.cache, 1, -1 do
        local room = probe.cache[i]
        room.visited, room.index, room.reverse = false, 1, false
        room.jamb, room.flank, room.gaps = nil, nil, nil
        if i > 1 and not room.jobs and not room.seed then table.remove(probe.cache, i) end
    end
    probe.visited, probe.rooms, probe.pending, probe.detached = true, {}, probe, nil
    probe.status, probe.lines, probe.summary = "scanning", {}, nil
end

-- ==========================================================
--                    ROOM HEAT EXCHANGE
-- ==========================================================

-- Each site owns its zones. Their stable numbers and temperatures
-- survive changes in traversal order and splitting the connected enclosure.
local function measureZone(heat, bay, connected)
    local zone = bay.zone
    if not zone then
        zone = {id = #heat.zones + 1, temperature = heat.outside}
        heat.zones[zone.id], bay.zone = zone, zone
    end
    local height, covered = 0, 0
    for i = 1, bay.roofCount do
        local hit = bay.jobs[i].hit
        if hit then
            height, covered = height + hit.y - bay.y, covered + 1
        end
    end
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    zone.connected, zone.area = connected, bay.w*bay.h
    zone.x, zone.y, zone.z = bay.ox + (bay.w*bay.ux + bay.h*bay.vx)/2, bay.y,
        bay.oz + (bay.w*bay.uz + bay.h*bay.vz)/2
    zone.height = covered > 0 and math.max(2, height/covered) or 5
    zone.capacity = zone.area * zone.height * cfg.CAPACITY_KWH_PER_M3_K
    zone.exposed = zone.area * (bay.roofCount - covered)/bay.roofCount
end

local function updateLoss(zone)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    local loss = zone.capacity / cfg.COOLING_HOURS + zone.exposed * cfg.EXTERIOR_KW_PER_M2_K
    zone.loss = loss * (cfg.LOSS_PERCENT / 100)
end

local function measureOpenings(heat, bay)
    local zone = bay.zone
    local cfg = ADS_Config.ROOM_PROBE
    -- One sample represents a horizontal band. Combine the two faces of
    -- each passage once, even when the reverse traversal has a different grid.
    local band = 2*cfg.WALL_HEIGHTS[1]
    for _, gap in ipairs(bay.gaps) do
        local other = gap.linked and gap.linked.zone
        local area = gap.width * math.min(band, math.max(0, zone.height - gap.height + band/2))
        if not other then
            zone.exposed = zone.exposed + area
        elseif zone.id < other.id and not gap.underLintel then
            local key = zone.id * cfg.MAX_ROOMS + other.id
            local pair = heat.pairs[key]
            if not pair then
                pair = {a = zone, b = other, k = 0}
                heat.pairs[key] = pair
                heat.links[#heat.links + 1] = pair
            end
            pair.k = pair.k + area * cfg.HEAT.PASSAGE_KW_PER_M2_K
        end
    end
    updateLoss(zone)
end

-- A door can remove an entire side of an unmarked shell. Withhold the
-- old footprint and estimate losses through the missing side until refit.
local function invalidateFootprint(room)
    room.ceiling, room.vehicleGaps = nil, nil
    local zone = room.zone
    if not zone then return end
    zone.ventilated, zone.exposed = true, 0
    for side = 1, 4 do
        if not room.measured[side] then
            zone.exposed = zone.exposed + zone.height * (side <= 2 and room.h or room.w)
        end
    end
    updateLoss(zone)
end

function M.gameTimeMs()
    local env = g_currentMission and g_currentMission.environment
    if env and env.dayTime then return (env.currentMonotonicDay or env.currentDay or 0)*86400000 + env.dayTime end
end

local function refreshHeat(probe)
    local heat = probe.heat
    if heat.live then heat.outside = ADS_Thermal.getEnvironmentTemperature() end
    heat.pairs, heat.links = {}, {}
    for _, bay in ipairs(probe.rooms) do measureZone(heat, bay, true) end
    for _, bay in ipairs(probe.detached or {}) do measureZone(heat, bay, false) end
    for _, bay in ipairs(probe.rooms) do measureOpenings(heat, bay) end
    for _, bay in ipairs(probe.detached or {}) do measureOpenings(heat, bay) end
    heat.pairs = nil
    -- Propagate the open indicator for diagnostics only. The exterior loss
    -- belongs to the bay with the opening. Other bays exchange heat via links.
    for _, zone in ipairs(heat.zones) do
        zone.ventilated, zone.output = zone.exposed > 0, 0
    end
    for i = 1, #heat.zones do
        local changed = false
        for _, link in ipairs(heat.links) do
            if link.a.ventilated ~= link.b.ventilated then
                link.a.ventilated, link.b.ventilated, changed = true, true, true
            end
        end
        if not changed then break end
    end
    heat.lastGameMs = heat.lastGameMs or M.gameTimeMs()
    heat.output, heat.dirty, heat.forecastDirty = 0, true, true
end

local function available(heat, zone)
    return zone.power or (zone.id == 1 and heat.power or 0)
end

-- Steady-state estimate for the diagnostic panel only. With adjacent
-- temperatures fixed, apply each successively lower cutoff only if the
-- previous stages cannot reach it. A hotter neighbour can also supply
-- enough heat that no local stage runs. Exterior losses make the coupled
-- iteration contractive. Limit work for exceptionally wide passages.
local function equilibrium(heat)
    local zones = heat.zones
    local default = ADS_Config.ROOM_PROBE.HEAT.TARGET_C
    for _, zone in ipairs(zones) do
        zone.limit, zone.conductance = heat.outside, zone.loss
    end
    for _, link in ipairs(heat.links) do
        link.a.conductance = link.a.conductance + link.k
        link.b.conductance = link.b.conductance + link.k
    end
    for pass = 1, 512 do
        local delta = 0
        for _, zone in ipairs(zones) do
            local net = zone.loss * heat.outside
            for _, link in ipairs(heat.links) do
                if link.a == zone then net = net + link.k * link.b.limit
                elseif link.b == zone then net = net + link.k * link.a.limit end
            end
            local limit = net / zone.conductance
            if zone.stages then
                for _, stage in ipairs(zone.stages) do
                    if limit >= stage.target then break end
                    limit = math.min(stage.target, limit + stage.power / zone.conductance)
                end
            elseif limit < default then
                limit = math.min(default, limit + available(heat, zone) / zone.conductance)
            end
            delta = math.max(delta, math.abs(limit - zone.limit))
            zone.limit = limit
        end
        if delta < 1e-9 then break end
    end
    heat.forecastDirty = false
end

-- Exact two-room exchange in kWh. Moving the same energy out of one room
-- and into the other preserves heat and cannot overshoot the mixed temperature.
local function exchange(link, hours)
    local a, b = link.a, link.b
    local inverse = 1/a.capacity + 1/b.capacity
    local energy = (a.temperature - b.temperature) * (1 - math.exp(-link.k*inverse*hours)) / inverse
    a.temperature = a.temperature - energy/a.capacity
    b.temperature = b.temperature + energy/b.capacity
end

local function syncThermostats(zone)
    local power = 0
    for _, stage in ipairs(zone.stages) do
        stage.on = ADS_WallHeater.callsForHeat(zone.temperature, stage.target, stage.on)
        if stage.on then power = power + stage.power end
    end
    return power
end

local function recordAir(readings, value)
    readings.minimum = math.min(readings.minimum or value, value)
    readings.maximum = math.max(readings.maximum or value, value)
end

-- Skipped cycles start with the return half, then repeat the current half.
local function cycleActiveHours(elapsed, duration, returnDuration, on)
    if elapsed <= duration then return on and elapsed or 0 end
    local period = duration + returnDuration
    local cycles = math.floor((elapsed - duration) / period)
    local tail = (elapsed - duration) - cycles * period
    if on then return (cycles + 1) * duration + math.max(0, tail - returnDuration) end
    return cycles * returnDuration + math.min(tail, returnDuration)
end

-- A generator can offset only the portions when this thermostat was on.
-- Expand skipped cycles for grid consumers on generating farms only.
local function meterProfile(slices, sources, start, stage, active, duration, returnDuration, cycles, hit)
    local period = duration + returnDuration
    local count = stage == hit and cycles or 0
    if count > 0 then
        if not stage.on then
            start, active, count = start + duration, returnDuration, cycles - 1
        else
            active = duration
        end
    end
    for i = 0, count do
        local first = slices.origin + (start + i * period) * slices.msPerHour
        local last = math.min(slices.finish, first + active * slices.msPerHour)
        if last > first then
            for _, source in ipairs(sources) do
                ADS_Electricity.addEnergy(source.owner, source.power * active, first, last)
            end
        end
    end
end

local function meterStage(slices, firstSlice, start, stage, active, duration, returnDuration, cycles, hit)
    local sources = slices.profiles and slices.profiles[stage]
    if sources then meterProfile(slices, sources, start, stage, active, duration, returnDuration, cycles, hit) end
    local span = duration + cycles * (duration + returnDuration)
    for i = firstSlice, #slices do
        local slice = slices[i]
        local from, to = math.max(0, slice.startHour - start), math.min(span, slice.endHour - start)
        if from >= span then break end
        if to > from then
            local hours = active
            if from > 0 or to < span then
                hours = to - from
                if stage == hit and cycles > 0 then
                    hours = cycleActiveHours(to, duration, returnDuration, stage.on)
                        - cycleActiveHours(from, duration, returnDuration, stage.on)
                end
            end
            slice.activeHours[stage] = (slice.activeHours[stage] or 0) + hours
        end
    end
end

-- Each constant-power segment has an exact exponential solution. Once
-- heating and cooling alternate across the same 1-degree band, whole
-- cycles can be skipped without approximating the final temperature.
-- Each segment is monotone. Skipped cycles repeat endpoints already seen.
local function runStages(zone, outside, hours, steps, readings, slices, stepHour, firstSlice)
    local left, tau = hours, zone.capacity / zone.loss
    local last, previousDuration, crossings = nil, 0, 0
    local hysteresis = ADS_Config.ROOM_PROBE.HEAT.HYSTERESIS_C
    if readings then recordAir(readings, zone.temperature) end
    while left > 0 do
        local power = syncThermostats(zone)
        local limit = outside + power / zone.loss
        local start = zone.temperature
        local finish = start + (limit-start) * (1-math.exp(-left/tau))
        local hit
        for _, stage in ipairs(zone.stages) do
            if stage.on and finish >= stage.target then
                hit, finish = stage, stage.target
            elseif not stage.on and finish <= stage.target - hysteresis then
                hit, finish = stage, stage.target - hysteresis
            end
        end
        local duration = left
        if hit and finish ~= limit then
            duration = math.min(left, -tau * math.log((limit-finish)/(limit-start)))
        end
        local startHour
        if slices then
            startHour = stepHour + (hours - left)
            while firstSlice < #slices and slices[firstSlice].endHour <= startHour do firstSlice = firstSlice + 1 end
        end
        zone.temperature, left = finish, left - duration
        if readings then recordAir(readings, finish) end
        local cycles = 0
        if hit and hit == last and crossings >= 2 then
            local period = duration + previousDuration
            if period > 0 then
                cycles = math.floor(left/period)
                left = left % period
            end
        end
        for _, stage in ipairs(zone.stages) do
            local active = stage.on and duration * (1 + cycles) or 0
            -- Only the stage that crossed the threshold changes state
            -- during the return half of each skipped cycle.
            if (stage ~= hit and stage.on) or (stage == hit and not stage.on) then
                active = active + previousDuration * cycles
            end
            stage.output = stage.output + stage.power * active / (hours * steps)
            if slices and active > 0 then
                meterStage(slices, firstSlice, startHour, stage, active, duration, previousDuration, cycles, hit)
            end
        end
        crossings = hit == last and crossings + 1 or 1
        last, previousDuration = hit, duration
    end
end

local function integrateHeat(heat, seconds, settled, slices)
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    local thermometerZones = heat.thermometerZones
    -- Split long intervals for interactions between links and thermostat.
    -- The exponential steps stay bounded even after a lengthy frame stall.
    local steps = #heat.links == 0 and 1 or math.min(360, math.ceil(seconds/30))
    local hours = seconds / (steps*3600)
    for _, zone in ipairs(heat.zones) do
        zone.output = 0
        if zone.stages then
            for _, stage in ipairs(zone.stages) do stage.output = 0 end
        end
    end
    local output = 0
    local firstSlice = 1
    for step = 1, steps do
        local stepHour
        if slices then
            stepHour = (step - 1) * hours
            while firstSlice < #slices and slices[firstSlice].endHour <= stepHour do firstSlice = firstSlice + 1 end
        end
        for i = 1, #heat.links do exchange(heat.links[i], hours/2) end
        for _, zone in ipairs(heat.zones) do
            if settled and zone.stages then
                runStages(zone, heat.outside, hours, steps, thermometerZones and thermometerZones[zone],
                    slices, stepHour, firstSlice)
            else
                local factor = 1 - math.exp(-zone.loss*hours/zone.capacity)
                zone.temperature = zone.temperature + (heat.outside - zone.temperature)*factor
                local power = available(heat, zone)
                if settled and power > 0 and factor > 0 then
                    local used = math.min(power, math.max(0, cfg.TARGET_C - zone.temperature)*zone.loss/factor)
                    zone.temperature = zone.temperature + used*factor/zone.loss
                    zone.output = zone.output + used/steps
                end
            end
        end
        for i = #heat.links, 1, -1 do exchange(heat.links[i], hours/2) end
        -- Keep readings from intermediate simulated steps when time runs fast.
        if thermometerZones then
            for zone, readings in pairs(thermometerZones) do
                recordAir(readings, zone.temperature)
            end
        end
    end
    for _, zone in ipairs(heat.zones) do
        if zone.stages then
            for _, stage in ipairs(zone.stages) do
                -- Meter actual thermostat cycles, including in open rooms.
                -- While rescanning, keep metering the last switch state.
                local fraction = stage.on and 1 or 0
                if settled then fraction = stage.output / stage.power end
                local activeHours = fraction * seconds / 3600
                stage.runHours = (stage.runHours or 0) + activeHours
                stage.activeHours = activeHours
                zone.output = zone.output + stage.output
            end
            syncThermostats(zone)
        end
        output = output + zone.output
    end
    heat.output, heat.dirty = output, true
end

-- Project one game hour with the actual solver, using private scratch nodes.
-- Only a visible panel or an explicit info request needs this. Cache across
-- clock changes until a displayed temperature, gate or heat input changes.
local function forecastHour(heat)
    local preview = heat.preview
    local changed = not preview or heat.forecastDirty
    if not preview or #preview.zones ~= #heat.zones or #preview.links ~= #heat.links then
        preview = {zones = {}, links = {}}
        heat.preview = preview
        for i = 1, #heat.zones do preview.zones[i] = {} end
        for i = 1, #heat.links do preview.links[i] = {} end
        changed = true
    end
    for i, zone in ipairs(heat.zones) do
        if changed or math.abs(preview.zones[i].start - zone.temperature) >= 0.05 then
            changed = true
            break
        end
        if zone.stages then
            for j, stage in ipairs(zone.stages) do
                if preview.zones[i].stages[j].initial ~= stage.on then changed = true end
            end
        end
    end
    if not changed then return end
    preview.outside = heat.outside
    for i, zone in ipairs(heat.zones) do
        local copy = preview.zones[i]
        copy.start, copy.temperature = zone.temperature, zone.temperature
        copy.capacity, copy.loss, copy.power = zone.capacity, zone.loss, available(heat, zone)
        if zone.stages then
            copy.stages = copy.stages or {}
            for j, stage in ipairs(zone.stages) do
                local s = copy.stages[j] or {}
                s.target, s.power, s.on, s.initial = stage.target, stage.power, stage.on, stage.on
                copy.stages[j] = s
            end
            for j = #copy.stages, #zone.stages + 1, -1 do copy.stages[j] = nil end
        else
            copy.stages = nil
        end
    end
    for i, link in ipairs(heat.links) do
        local copy = preview.links[i]
        copy.a, copy.b, copy.k = preview.zones[link.a.id], preview.zones[link.b.id], link.k
    end
    integrateHeat(preview, 3600, true)
    for i, zone in ipairs(heat.zones) do zone.afterHour = preview.zones[i].temperature end
end

-- Instantaneous net kW / kWh per kelvin. A rate is not a linear prediction
-- for the next hour. Both readings are available before the clock moves.
local function forecast(heat)
    forecastHour(heat)
    if heat.forecastDirty then equilibrium(heat) end
    heat.demand = 0
    for _, zone in ipairs(heat.zones) do
        zone.net = zone.loss * (heat.outside - zone.temperature)
    end
    for _, link in ipairs(heat.links) do
        local flow = (link.a.temperature - link.b.temperature) * link.k
        link.a.net, link.b.net = link.a.net - flow, link.b.net + flow
    end
    local target = ADS_Config.ROOM_PROBE.HEAT.TARGET_C
    for _, zone in ipairs(heat.zones) do
        local power = available(heat, zone)
        if zone.stages then
            power = 0
            for _, stage in ipairs(zone.stages) do
                if stage.on then power = power + stage.power end
            end
        elseif zone.temperature > target + 0.0001 then power = 0
        elseif zone.temperature >= target - 0.0001 then power = math.min(power, math.max(0, -zone.net)) end
        zone.rate = (zone.net + power) / zone.capacity
        zone.demand = power
        heat.demand = heat.demand + power
    end
end

local function getMeterSlices(meter, startMs, endMs, speed)
    local boundary = meter.nextBoundary and meter.nextBoundary(startMs)
    if not boundary or boundary >= endMs then return end

    local slices = {}
    local first = startMs
    while true do
        local last = math.min(boundary, endMs)
        slices[#slices + 1] = {startMs = first, endMs = last, startHour = (first - startMs) * speed / 3600000,
            endHour = (last - startMs) * speed / 3600000, activeHours = {}}
        if last == endMs then return slices end
        first, boundary = last, meter.nextBoundary(last)
    end
end

-- dt only schedules reads. Sleep, midnight and changes in game speed are
-- already included in the clock. Never add real time or multiply by timeScale.
local function updateHeat(probe, dt, at)
    local heat = probe.heat
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    if dt then
        heat.elapsed = heat.elapsed + dt
        if heat.elapsed < cfg.UPDATE_MS then return end
        heat.elapsed = heat.elapsed % cfg.UPDATE_MS
    else
        -- An explicit flush already includes the partial interval.
        heat.elapsed = 0
    end
    local now = at or M.gameTimeMs()
    if heat.live and not at and ADS_WallHeater then ADS_WallHeater.advanceSchedule(now) end
    local previous = heat.lastGameMs
    heat.lastGameMs = now
    if heat.live then
        local outside = ADS_Thermal.getEnvironmentTemperature()
        if heat.outside ~= outside then heat.outside, heat.dirty, heat.forecastDirty = outside, true, true end
    end
    if not previous or not now or now <= previous then return end
    local seconds = (now - previous)*heat.speed / 1000
    heat.seconds = heat.seconds + seconds
    local settled = probe.status == "closed" or probe.status == "open"
    local meter = heat.live and ADS_Electricity
    local slices = meter and settled and #heat.sources > 0 and getMeterSlices(meter, previous, now, heat.speed)
    if meter and meter.needsProfile and settled and heat.speed > 0 then
        for _, source in ipairs(heat.sources) do
            if source.stage and meter.needsProfile(source.owner) then
                slices = slices or {{startMs = previous, endMs = now, startHour = 0, endHour = seconds / 3600, activeHours = {}}}
                slices.origin, slices.finish, slices.msPerHour = previous, now, 3600000 / heat.speed
                slices.profiles = slices.profiles or {}
                local list = slices.profiles[source.stage] or {}
                list[#list + 1] = source
                slices.profiles[source.stage] = list
            end
        end
    end
    integrateHeat(heat, seconds, settled, slices)
    -- Forecasts call the solver on a private copy and never pass through here.
    if meter then
        for _, source in ipairs(heat.sources) do
            local stage = source.stage
            if source.owner and stage and stage.activeHours > 0
                and not (slices and slices.profiles and meter.needsProfile(source.owner)) then
                if slices then
                    for _, slice in ipairs(slices) do
                        local hours = slice.activeHours[stage]
                        if hours and hours > 0 then
                            meter.addEnergy(source.owner, source.power * hours, slice.startMs, slice.endMs)
                        end
                    end
                else
                    meter.addEnergy(source.owner, source.power * stage.activeHours, previous, now)
                end
            end
        end
    end
end

function M.flushHeat(site, at)
    if site.heat.links then updateHeat(site, nil, at) end
end

function M.refreshHeatLoss(site)
    local heat = site.heat
    if not heat.links then return end -- Initial scan will use the new setting.
    -- The solver still has the old coefficients for the pending interval.
    M.flushHeat(site)
    for _, zone in ipairs(heat.zones) do updateLoss(zone) end
    heat.dirty, heat.forecastDirty = true, true
    if heat.live then heat.layoutChanged = true end -- Loss is part of the replicated layout.
end

local lastLossPercent = ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT
function M.onConfigChanged()
    local percent = ADS_Config.ROOM_PROBE.HEAT.LOSS_PERCENT
    if percent == lastLossPercent then return end
    lastLossPercent = percent
    if g_server and ADS_RoomHeating and ADS_RoomHeating.active then ADS_RoomHeating.refreshHeatLoss() end
    if current and current.heat and not current.heat.live then M.refreshHeatLoss(current) end
end

-- ==========================================================
--                 ENGINE LOCATION AND AIR
-- ==========================================================

-- Only accepted rooms get an ID. A candidate rejected as a porch may be
-- cached for subsequent door scans but cannot supply air to a machine.
local function indexBays(probe, bays)
    for _, bay in ipairs(bays) do
        if not bay.roomId then
            probe.lastRoomId = (probe.lastRoomId or 0) + 1
            bay.roomId = bay.zone and bay.zone.id or probe.lastRoomId
        end
        bay.ceiling = bay.scannedCeiling
        -- Keep the last complete passage set during the bounded door rescan.
        bay.vehicleGaps = bay.gaps
    end
end

function M.getBay(probe, x, y, z)
    for _, bay in ipairs(probe.cache) do
        if bay.roomId and bay.ceiling and y >= bay.y - 0.25 and y <= bay.ceiling then
            if contains(bay, x, z) then return bay end
            -- Extend the footprint only across a confirmed interior threshold,
            -- never past an exterior wall, post or the end of the opening.
            if bay.vehicleGaps then
                for _, gap in ipairs(bay.vehicleGaps) do
                    if gap.linked then
                        local dx, dz = x - gap.x, z - gap.z
                        local depth = dx*gap.dx + dz*gap.dz
                        if depth >= 0 and depth <= gap.threshold + 0.0001
                                and math.abs(dx*gap.dz - dz*gap.dx) <= gap.half then return bay end
                    end
                end
            end
        end
    end
end

-- Only used on layout changes to hold a reading while a possible room is
-- being reconstructed. The mask never supplies the temperature itself.
function M.mayContainPendingBay(site, x, y, z, savedCenter)
    if site.area and site.building then
        local candidate = {x = x, y = y, z = z}
        selectArea(candidate, site.building, true)
        return candidate.area ~= nil
    end
    local cfg = ADS_Config.ROOM_PROBE
    local span = cfg.MAX_DISTANCE
    -- A saved centre has no orientation. Allow for the diagonal of a
    -- rotated bay and any confirmed threshold beyond its wall.
    if savedCenter then span = span * math.sqrt(2) + cfg.OUTSIDE_MARGIN end
    return y >= site.y - 0.25 and y <= site.y + 34 and math.abs(x - site.x) <= span and math.abs(z - site.z) <= span
end

local function nearby(probe, x, y, z, padding)
    local margin = ADS_Config.ROOM_PROBE.OUTSIDE_MARGIN + padding
    for _, bay in ipairs(probe.cache) do
        if bay.roomId and math.abs(y - bay.y) <= margin + 5 and contains(bay, x, z, margin) then return true end
    end
    return false
end

-- A remote diagnostic scans local collision shapes only for the drawing.
-- Match authoritative room readings by interior position, never by scan
-- order, which depends on the observer's starting bay.
local function matchRemote(probe)
    for _, bay in ipairs(probe.cache) do bay.remoteZone = nil end
    if not probe.remoteHeat then return end
    for _, zone in ipairs(probe.remoteHeat.zones) do
        local bay = M.getBay(probe, zone.x, zone.y + 0.5, zone.z)
        if bay then bay.remoteZone = zone end
    end
end

local function queryRemote(probe, dt)
    local interval = ADS_Config.ROOM_PROBE.HEAT.SYNC_MS
    probe.queryMs = (probe.queryMs or interval) + dt
    if probe.queryMs < interval then return end
    probe.queryMs = probe.queryMs % interval
    probe.lastReply = probe.lastReply or queryId
    queryId = (queryId + 1) % 16777216
    ADS_RoomDiagnosticEvent.request(probe, queryId)
end

-- Accept a delayed reply even when the next query is in flight, but
-- never a duplicate or a reply from an old scan after off / restart.
function M.getRemoteView(id)
    if current and current.lastReply and not g_server
            and (queryId - id) % 16777216 < (queryId - current.lastReply) % 16777216 then
        return current
    end
end

function M.applyRemote(probe, id, heat)
    probe.lastReply = id
    if probe.remoteHeat == heat then return end
    probe.remoteHeat = heat
    matchRemote(probe)
end

local function isMachine(vehicle)
    return vehicle and vehicle.spec_AdvancedDamageSystem and vehicle.spec_motorized
        and not vehicle.isDeleted and not vehicle.isDeleting and valid(vehicle.rootNode)
        and not (vehicle.getIsADSExcluded and vehicle:getIsADSExcluded())
end

local function temperature(value, maximum)
    if type(value) == "number" and value >= -80 and value <= (maximum or 160) then
        return math.floor(value*10 + 0.5)/10
    end
end

local function detachMachine(vehicle)
    if vehicle.spec_AdvancedDamageSystem and vehicle.spec_AdvancedDamageSystem.roomProbe then
        ADS_Thermal.clearRoomExposure(vehicle)
    end
end

local function readMachine(probe, row)
    local vehicle = row.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local offset = ADS_ServicePoints.getEngineOffset(vehicle)
    local known = offset and valid(offset.node or vehicle.rootNode)
    local x, y, z
    if known then
        x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, offset)
    else
        -- Only position the "unknown" label here. Never use the chassis
        -- pivot to decide the ambient temperature of an unresolved engine.
        x, y, z = getWorldTranslation(vehicle.rootNode)
    end
    if not nearby(probe, x, y, z, 0) then return false end
    row.x, row.y, row.z = x, y, z
    local size = vehicle.size
    local _, top = localToWorld(vehicle.rootNode, 0, (size and size.heightOffset or 0) + (size and size.height or 3), 0)
    row.top = math.max(y + 0.4, top + 0.22)
    local bay = known and M.getBay(probe, x, y, z)
    local id = known and (bay and bay.roomId or 0) or nil
    local air = known and (bay and bay.zone and bay.zone.temperature or probe.outside) or nil
    if bay and bay.remoteZone then id, air = bay.remoteZone.id, bay.remoteZone.temperature end
    if probe.heat and probe.heat.live then
        if known and vehicle.isServer then air = ADS_Thermal.getEnvironmentTemperature(vehicle) end
    elseif air and probe.heat and probe.heat.affectsVehicles and vehicle.isServer then
        ADS_Thermal.updateRoomExposure(vehicle, air, probe.heat.seconds)
        -- An explicit Test Lab air override wins. Show the effective input.
        if spec.roomProbe then air = ADS_Thermal.getEnvironmentTemperature(vehicle) end
    else
        detachMachine(vehicle)
    end
    air = temperature(air)
    local engine = temperature(spec.rawEngineTemperature) or temperature(spec.engineTemperature)
    -- Battery temperature is not replicated to remote clients. Do not
    -- display a client default in place of a measured value.
    local battery
    if not ADS_Electrical or ADS_Electrical.hasBatteryTerminals(vehicle) then
        local override = ADS_Electrical and ADS_Electrical.getLabOverride(vehicle, "batteryTempC")
        battery = temperature(override or (vehicle.isServer and spec.batteryTempC))
    end
    if row.id ~= id or row.air ~= air or row.engine ~= engine or row.battery ~= battery then
        row.id, row.air, row.engine, row.battery = id, air, engine, battery
        row.title = nil
    end
    return true
end

local function forgetMachine(probe, i)
    local vehicle = probe.machines[i].vehicle
    detachMachine(vehicle)
    probe.byVehicle[vehicle] = nil
    table.remove(probe.machines, i)
end

-- A rolling mission-list pass discovers even sleeping vehicles. Only nearby
-- machines need an engine transform on the faster timer. Resolve at most one
-- new layout per frame and never keep a deleted vehicle past the next tick.
local function updateMachines(probe, dt, refresh)
    local system = g_currentMission.vehicleSystem
    local vehicles = system and system.vehicles
    if not vehicles or not ADS_ServicePoints then return end
    local cfg = ADS_Config.ROOM_PROBE
    local initial = not probe.machines
    if initial then
        probe.machines, probe.byVehicle = {}, {}
        probe.searchMs, probe.sampleMs, probe.pass = cfg.VEHICLE_SEARCH_MS, 0, 0
    end
    probe.sampleMs = probe.sampleMs + dt
    if refresh or probe.sampleMs >= cfg.VEHICLE_UPDATE_MS then
        probe.sampleMs = probe.sampleMs % cfg.VEHICLE_UPDATE_MS
        probe.outside = probe.heat and probe.heat.outside or (ADS_Thermal and ADS_Thermal.getEnvironmentTemperature())
        for i = #probe.machines, 1, -1 do
            local row = probe.machines[i]
            if not isMachine(row.vehicle) or not readMachine(probe, row) then forgetMachine(probe, i) end
        end
    end
    if refresh and not initial then return end
    probe.searchMs = probe.searchMs + dt
    if not probe.cursor then
        if probe.searchMs < cfg.VEHICLE_SEARCH_MS then return end
        probe.searchMs = probe.searchMs % cfg.VEHICLE_SEARCH_MS
        probe.cursor, probe.pass = 1, probe.pass + 1
    end
    for i = probe.cursor, math.min(#vehicles, probe.cursor + cfg.VEHICLES_PER_FRAME - 1) do
        probe.cursor = i + 1
        local vehicle = vehicles[i]
        local row = probe.byVehicle[vehicle]
        if row then
            row.pass = probe.pass
        elseif isMachine(vehicle) then
            local x, y, z = getWorldTranslation(vehicle.rootNode)
            if nearby(probe, x, y, z, vehicle.size and vehicle.size.length or 8) then
                row = {vehicle = vehicle, pass = probe.pass, name = vehicle.getFullName and vehicle:getFullName() or vehicle.typeName}
                if readMachine(probe, row) then
                    probe.machines[#probe.machines + 1], probe.byVehicle[vehicle] = row, row
                end
                break
            end
        end
    end
    if probe.cursor > #vehicles then
        probe.cursor = nil
        for i = #probe.machines, 1, -1 do
            if probe.machines[i].pass ~= probe.pass then forgetMachine(probe, i) end
        end
    end
end

-- ==========================================================
--                  SNAPSHOT AND DIAGNOSTICS
-- ==========================================================

local function label(key)
    return g_i18n:getText("ads_room_" .. key)
end

local function report(room)
    print(string.format("ADS room: %s | %s | area=%s | origin=(%.2f, %.2f, %.2f) | rays=%d",
        room.status, room.building and room.building.configFileName or "map",
        room.area or "estimated", room.x, room.y, room.z, room.rays))
    if room.summary then print("  " .. room.summary) end
    -- Map shells without an owner have no tracked animations. Drop the
    -- temporary index of neighbouring placeables after their last query.
    if room.status ~= "scanning" and room.status ~= "moving" then room.roots = nil end
end

-- Merge adjacent samples into straight runs. Drawing a long uninterrupted
-- wall takes one line per height, independent of the number of probes.
local function addWall(room, job, previous)
    local hit = job.hit
    local passage = job.gap and job.gap.linked
    local color = passage and DOOR or hit and (hit.moving and DOOR or WALL) or GAP
    local x, z = job.x, job.z
    if not passage then
        room.wallTotal = room.wallTotal + 1
        if hit then room.walls = room.walls + 1 end
    end
    if hit then
        x, z = hit.x - job.dx*0.08, hit.z - job.dz*0.08
    end
    local last = room.lines[#room.lines]
    if previous and previous.side == job.side and previous.height == job.height and last[1] == color
            and math.abs(last[5] - x + job.sx) < 0.18 and math.abs(last[7] - z + job.sz) < 0.18 then
        last[5], last[7] = x + job.sx, z + job.sz
    else
        line(room, color, x - job.sx, job.y, z - job.sz, x + job.sx, job.y, z + job.sz)
    end
end

local function drawPlan(probe, room)
    for i, job in ipairs(room.jobs) do
        if job.side then
            addWall(probe, job, room.jobs[i - 1])
        else
            local x, z = job.x, job.z
            local y = job.hit and job.hit.y - 0.12 or room.y + 3.5
            local color = job.hit and ROOF or GAP
            if job.hit then probe.roof = probe.roof + 1 end
            line(probe, color, x - 0.22, y, z - 0.22, x + 0.22, y, z + 0.22)
            line(probe, color, x - 0.22, y, z + 0.22, x + 0.22, y, z - 0.22)
        end
    end
end

-- A small wireframe fan heater marks the original command position even
-- after the player walks through the passage. Build it only on a new scan.
local function markHeater(room, source)
    local function edge(u, y, v, uu, yy, vv)
        line(room, DOOR, source.x + room.ux*u + room.vx*v, source.y + y, source.z + room.uz*u + room.vz*v,
            source.x + room.ux*uu + room.vx*vv, source.y + yy, source.z + room.uz*uu + room.vz*vv)
    end
    for sign = -1, 1, 2 do
        local u, v = 0.32*sign, 0.22*sign
        edge(u, 0.03, -0.22, u, 0.72, -0.22)
        edge(u, 0.03, 0.22, u, 0.72, 0.22)
        edge(u, 0.72, -0.22, u, 0.72, 0.22)
        edge(u, 0.12, -0.22, u, 0.12, 0.22)
        for i = 0, 5 do
            local y = 0.12 + i*0.12
            edge(-0.32, y, v, 0.32, y, v)
        end
    end
    edge(-0.12, 0.72, 0, -0.12, 0.82, 0)
    edge(-0.12, 0.82, 0, 0.12, 0.82, 0)
    edge(0.12, 0.82, 0, 0.12, 0.72, 0)
end

function M.refreshOverlay(probe)
    if current ~= probe or not probe.jobs or (probe.status ~= "closed" and probe.status ~= "open") then return end
    probe.lines, probe.walls, probe.roof = {}, 0, 0
    probe.wallTotal, probe.roofTotal = 0, 0
    local area = 0
    for _, room in ipairs(probe.rooms) do
        area = area + room.w*room.h
        probe.roofTotal = probe.roofTotal + room.roofCount
        drawPlan(probe, room)
    end
    local size = #probe.rooms == 1 and string.format("%.1f × %.1f m", probe.w, probe.h)
        or string.format("%s %d · %.0f m²", label("rooms"), #probe.rooms, area)
    probe.summary = string.format("%s   |   %s %d/%d   |   %s %d/%d",
        size, label("wall"), probe.walls, probe.wallTotal, label("roof"), probe.roof, probe.roofTotal)
    if probe.heat and probe.heat.live then
        for _, source in ipairs(probe.heat.sources) do
            if not source.owner then markHeater(probe, source) end
        end
    elseif probe.heat then
        markHeater(probe, probe)
    end
    updateMachines(probe, 0, true)
    -- Room count can change without a status change while the HUD is hidden.
    probe.captionStatus = nil
end

local function finish(probe)
    -- Settle the last fraction of the rescan on the previous heat graph.
    if probe.heat then M.flushHeat(probe) end
    local open = false
    for _, entry in ipairs(probe.animations) do entry.active = nil end
    for _, room in ipairs(probe.cache) do
        for entry in pairs(room.leaves) do entry.active = entry.active or room.visited end
        if room.visited and room.wallLimit and room.gaps then
            for _, gap in ipairs(room.gaps) do
                if not gap.linked then
                    local lower = passageBelow(gap)
                    if lower and lower.linked then
                        -- Count only the band confirmed on both sides for heat exchange.
                        gap.linked, gap.threshold, gap.underLintel = lower.linked, lower.threshold, true
                    end
                end
            end
        end
    end
    for _, room in ipairs(probe.rooms) do
        for _, gap in ipairs(room.gaps) do
            if not gap.linked then open = true end
        end
        for i = 1, room.roofCount do
            if not room.jobs[i].hit then open = true break end
        end
    end
    probe.status = open and "open" or "closed"
    if probe.heat then refreshHeat(probe) end
    indexBays(probe, probe.rooms)
    if probe.detached then indexBays(probe, probe.detached) end
    if probe.heat and probe.heat.live then ADS_RoomHeating.onScanned(probe) end
    if current == probe and probe.remoteHeat then matchRemote(probe) end
    M.refreshOverlay(probe)
    if current == probe then report(probe) else probe.roots = nil end
end

function M.info(site)
    local room = site or current
    if not room then
        print("ADS room: run ads_room on foot first.")
        return
    end
    report(room)
    for _, row in ipairs(room.machines or {}) do
        print(string.format("  Vehicle %s | room=%s | %s=(%.2f, %.2f, %.2f) | air=%s C | engine=%s C | battery=%s C",
            row.name or "?", row.id and (row.id == 0 and "outside" or "#" .. row.id) or "unknown",
            row.id and "engine" or "unresolved engine, chassis", row.x, row.y, row.z,
            row.air or "-", row.engine or "-", row.battery or "-"))
        local spec = row.vehicle.spec_AdvancedDamageSystem
        if spec and (spec.roomProbe or spec.heatedRoom) then
            print(string.format("    Transmission=%s C | separate hydraulic oil=%s C | fuel=%s C",
                temperature(spec.rawTransmissionTemperature, 180) or "-", temperature(spec.rawHydraulicOilTemperature, 180) or "-",
                temperature(spec.fuelState and spec.fuelState.temperature) or "-"))
        end
    end
    local heat = room.heat or room.remoteHeat
    if heat then
        local ready = room.jobs and (room.status == "open" or room.status == "closed")
        if ready then forecast(heat) end
        print(string.format("  Heater demand: %.2f / %g kW | outside=%g C | x%g | elapsed=%.1f s",
            ready and heat.demand or 0, heat.power, heat.outside, heat.speed, heat.seconds))
        for i, zone in ipairs(heat.zones) do
            if zone.stages then
                for _, stage in ipairs(zone.stages) do
                    print(string.format("    #%d target=%g C | %g kW | %s", i, stage.target, stage.power, stage.on and "on" or "idle"))
                end
            end
            if room.remoteHeat then
                print(string.format("  Heat #%d | T=%+.2f C | %.1f m2 | %g kW", i, zone.temperature, zone.area, zone.power))
            else
                print(string.format("  Heat #%d | T=%+.2f C | %.1f m2 | height=%.1f m | exposed=%.2f m2 | connected=%s | %.2f / %g kW",
                    i, zone.temperature, zone.area, zone.height, zone.exposed, tostring(zone.connected),
                    ready and zone.demand or 0, zone.power or (i == 1 and heat.power or 0)))
            end
            if ready then
                print(string.format("    Net %+.2f C/game h | after 1 game h %+.2f C | equilibrium %+.2f C",
                    zone.rate, zone.afterHour, zone.limit))
            end
        end
        for _, link in ipairs(heat.links or {}) do
            print(string.format("  Exchange #%d -> #%d | %+.2f kW", link.a.id, link.b.id,
                (link.a.temperature - link.b.temperature)*link.k))
        end
    end
    for _, entry in ipairs(room.animations) do
        print(string.format("  %s  t=%.3f  perimeter=%s", entry.object.saveId or "?", entry.time or 0,
            tostring(entry.active == true)))
        if entry.pair then
            local door = entry.pair.door
            print(string.format("    Hinge span=%.2f m | inset=%s | mesh bounds=%s", entry.pair.width,
                door and door.part.object.saveId or "-", tostring(door and door.x ~= nil or false)))
        end
    end
    if room.jobs and (room.status == "open" or room.status == "closed") then
        for i, bay in ipairs(room.rooms) do
            print(string.format("  Room %d: %.1f × %.1f m", bay.roomId or i, bay.w, bay.h))
            for _, gap in ipairs(bay.gaps) do
                print(string.format("  %s side %d at (%.2f, %.2f, %.2f)",
                    gap.linked and "Passage" or "Gap", gap.side, gap.x, gap.first.y, gap.z))
            end
            for j = 1, bay.roofCount do
                local job = bay.jobs[j]
                if not job.hit then
                    print(string.format("  Gap roof at (%.2f, %.2f, %.2f)", job.x, job.y, job.z))
                end
            end
        end
    end
end

function M.stop(site)
    if site and site ~= current then return end
    if current and current.machines then
        for _, row in ipairs(current.machines) do detachMachine(row.vehicle) end
        current.machines, current.byVehicle, current.cursor = nil, nil, nil
    end
    if current and current.heat and current.heat.live then current.lines = {} end
    current = nil
end

function M.show(site)
    if ADS_Utils.isHeadlessServer() then return end
    M.stop()
    current = site
    M.refreshOverlay(site)
end

function M.createSite(x, y, z, heat)
    local room = {x = x, y = y, z = z, lines = {}, parts = {}, roots = {}, animations = {},
        mask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING, onHit = onHit,
        rays = 0, elapsed = 0, heat = heat, zone = heat and heat.zones[1]}
    room.cache = {room}
    -- A door rescan of an unmarked building may replace its geometry. Retain
    -- the registered machines until the new footprint can classify them.
    if heat and current and current.heat == heat then
        room.machines, room.byVehicle = current.machines, current.byVehicle
        room.searchMs, room.sampleMs, room.pass = current.searchMs, current.sampleMs, current.pass
    end
    restart(room)
    setAxes(room, 1, 0, 0, 1)
    selectArea(room)
    return room
end

-- A source can be installed behind a closed interior gate. Seed that bay
-- explicitly and let the usual scanner link it when a passage later opens.
function M.addBay(site, x, y, z)
    if not site.area or not site.jobs then return false end
    if #site.cache >= ADS_Config.ROOM_PROBE.MAX_ROOMS then return false, true end
    local bay = {probe = site, x = x, y = y, z = z, lines = {}, root = site.root, seed = true,
        parts = site.parts, mask = site.mask, onHit = onHit}
    selectArea(bay, site.building)
    if not bay.area then return false end
    site.cache[#site.cache + 1] = bay
    restart(site)
    return true
end

function M.start(power, speed, outside)
    if ADS_Utils.isHeadlessServer() or not g_currentMission or not g_localPlayer
            or g_localPlayer:getIsInVehicle() then
        print("ADS room: stand on foot in the building.")
        return
    end
    local heat
    if power then
        local cfg = ADS_Config.ROOM_PROBE.HEAT
        local info = g_currentMission.missionDynamicInfo
        heat = {power = power, output = 0, speed = speed or cfg.DEFAULT_SPEED, outside = outside or cfg.OUTSIDE_C,
            elapsed = 0, seconds = 0, zones = {}, dirty = true, affectsVehicles = info and info.isMultiplayer == false}
        print(string.format("ADS room: virtual heater here, %g kW, game time x%g, outside %g C. ads_room power <kW> adjusts output.",
            power, heat.speed, heat.outside))
        if heat.affectsVehicles then
            print("ADS room: nearby vehicle temperatures follow the test. Leaving the area or stopping the test restores them.")
        else
            print("ADS room: vehicle temperatures are read-only outside single player.")
        end
    end
    local x, y, z = g_localPlayer:getPosition()
    if not heat and ADS_RoomHeating and ADS_RoomHeating.active then
        local site = ADS_RoomHeating.findSite(x, y, z)
        if site then return M.show(site) end
    end
    M.stop()
    current = M.createSite(x, y, z, heat)
    print("ADS room: scanning here. ads_room info for details, ads_room off to hide.")
end

function M.setPower(power)
    local heat = current and current.heat
    if heat and heat.live then
        print("ADS room: use ads_room power <kW> <id> for installed heaters. See ads_room list.")
        return
    end
    if not heat then
        print("ADS room: place a virtual heater with ads_room heater [kW] first.")
        return
    end
    if current.jobs and (current.status == "open" or current.status == "closed") then updateHeat(current) end
    heat.power, heat.output, heat.dirty, heat.forecastDirty = power, 0, true, true
    print(string.format("ADS room: virtual heater set to %g kW.", power))
end

local function changed(room, interval)
    local moved, verify = false, false
    for _, entry in ipairs(room.animations) do
        local anim = entry.object.animation
        if entry.active and entry.pendingCheck then
            -- The first rays missed an open leaf, then a later ray identified
            -- it after it moved. Discard the mixed scan before publishing it.
            entry.pendingCheck, moved = nil, true
        end
        if anim and entry.time ~= anim.time then
            entry.time = anim.time
            if entry.active then
                moved = true
            elseif entry.active == nil or room.status == "scanning" then
                -- A door already open on arrival has no hit to identify it.
                -- Wait for this animation alone, even if a lift keeps running.
                entry.pendingCheck = true
            end
        elseif interval and entry.pendingCheck and room.status ~= "scanning" then
            entry.pendingCheck = nil
            if entry.active == nil and room.status ~= "moving" then
                if not room.jobs then
                    -- A missing full side leaves no samples to verify.
                    moved = true
                elseif not room.area or #room.checks > 0 then
                    verify = true
                end
            end
        end
    end
    if verify and not moved then
        if room.checkIndex then room.checkAgain = true else room.checkIndex = 1 end
    end
    return moved
end

-- Do not publish a new layout, reset forecasts or suspend heat for a lift,
-- lamp or other animation which left the measured openings unchanged.
local function perimeterChanged(probe)
    local cursor = probe.checkCursor or {}
    probe.checkCursor = cursor
    local cfg = ADS_Config.ROOM_PROBE
    local limit = probe.rays + cfg.RAYS_PER_FRAME
    -- Without an indoor area, a gate that started open can split the
    -- measured space *inside* the perimeter. Recheck the four original spans.
    if not probe.area then
        local side = cursor.side or 1
        while side <= 4 do
            if probe.rays + 2 > limit then return false end
            local dx, dz = unpack(probe.directions[side])
            local distance = unmarkedDistance(probe, probe.x, probe.y + cfg.WALL_HEIGHTS[1], probe.z, dx, dz, cfg.MAX_DISTANCE)
            if not distance or math.abs(distance - probe.measured[side]) > 0.01 then return true end
            side = side + 1
            cursor.side = side
        end
    end
    while probe.rays < limit do
        local job = probe.checks[probe.checkIndex]
        if not job then
            cursor.side = nil
            probe.checkIndex, probe.checkAgain = probe.checkAgain and 1 or nil, nil
            return false
        end
        cursor.index = job.index
        local done, hit = readSample(job.bay, job, cursor)
        if done then
            local old = job.hit
            if (hit == nil) ~= (old == nil) or (hit and (hit.part ~= old.part
                    or (not job.side and math.abs(hit.y - old.y) > 0.01))) then
                return true
            end
            probe.checkIndex = probe.checkIndex + 1
        end
    end
    return false
end

-- Advance just one room per frame, sharing one physics budget across the scan.
local function advance(probe, room)
    local cfg = ADS_Config.ROOM_PROBE
    local limit = probe.rays + cfg.RAYS_PER_FRAME
    if not room.jobs then
        if not room.measured then prepare(room) end
        local cost = room.area and 1 or 2
        while #room.measured < 4 and probe.rays + cost <= limit do
            measureSide(room, #room.measured + 1)
        end
        if #room.measured < 4 then return end
        -- Rays launched in the main hall can see past a shorter bay's
        -- end wall into a covered porch. Refit only the affected axes
        -- from inside the bay, using the same snapshot for both axes.
        if room.area and not room.firstFit then
            room.firstFit, room.measured, room.lines = room.measured, {}, {}
            return
        end
        local incomplete = setFootprint(room)
        if incomplete then return incomplete end
        makePlan(room)
        room.lines = {}
        return
    end
    while room.index <= #room.jobs and probe.rays < limit do
        local job = room.jobs[room.index]
        if job.hit and not job.hit.moving then
            room.index = room.index + 1
        else
            sample(room, job)
        end
        if not job.side and room.index == room.roofCount + 1 then fitWallHeight(room) end
    end
    if room.index > #room.jobs and connect(probe, room, limit) then return "done" end
end

function M.updateSite(room, dt, allowScan)
    local cfg = ADS_Config.ROOM_PROBE
    local building = room.building
    if building and (building.isDeleted or building.isDeleting or not building.rootNode) then
        room.invalid = true
        M.stop(room)
        return
    end

    -- Watch just this building. Only confirmed leaves pause the scan while
    -- moving. Verification of other animations never owns the gate timer.
    if #room.animations == 0 and room.status ~= "scanning" and not room.jobs then return end
    room.elapsed = room.elapsed + dt
    if room.elapsed >= cfg.ANIMATION_INTERVAL_MS then
        room.elapsed = room.elapsed % cfg.ANIMATION_INTERVAL_MS
        if changed(room, true) then
            room.status, room.summary, room.lines = "moving", nil, {}
            room.checkIndex = nil
        elseif room.status == "moving" then
            if not room.area or not room.jobs then
                if not (room.heat and room.heat.live) then
                    current = M.createSite(room.x, room.y, room.z, room.heat)
                    return
                end
                -- Refit unmarked shells in place so heater handles stay valid.
                room.jobs, room.measured, room.firstFit, room.top = nil, nil, nil, nil
                room.roots = {}
                selectArea(room)
            end
            restart(room)
        end
    end
    -- Continue exchanging heat through the last confirmed openings while
    -- leaves move. Resume heating when the new geometry is known.
    if room.heat and room.heat.links then
        updateHeat(room, dt)
    end
    -- Interpolate only the displayed clock between server readings. At
    -- equilibrium no thermal packets are needed for minutes at a time.
    local remote = room.remoteHeat
    if remote then
        local now = M.gameTimeMs()
        if now and remote.lastGameMs and now > remote.lastGameMs then
            local seconds = remote.seconds + (now - remote.lastGameMs) / 1000
            if math.floor(seconds) ~= math.floor(remote.seconds) then remote.dirty = true end
            remote.seconds = seconds
        end
        remote.lastGameMs = now
    end
    if current == room and room.roomId then updateMachines(room, dt) end
    if allowScan and room.checkIndex and room.status ~= "moving" then
        if perimeterChanged(room) then
            room.status, room.summary, room.lines = "moving", nil, {}
            room.checkIndex = nil
        end
        return
    end
    if room.status ~= "scanning" or not allowScan then return end

    local pending = room.pending
    local result = advance(room, pending)
    if not result then return end
    if changed(room) then
        room.status = "moving"
        return
    end
    if result ~= "done" and pending == room then
        if room.heat and room.heat.live then
            M.flushHeat(room)
            invalidateFootprint(room)
            ADS_RoomHeating.onScanFailed(room)
        end
        room.status = result
        if room.machines then
            for i = #room.machines, 1, -1 do forgetMachine(room, i) end
        end
        if current == room then report(room) end
        return
    end
    room.pending = nextRoom(room)
    if room.pending then
        room.pending.visited, room.pending.index = true, 1
    else
        finish(room)
    end
end

function M:update(dt)
    if ADS_WallHeater then ADS_WallHeater.update(dt) end
    local localScan = current and not (current.heat and current.heat.live) and current
    local before = localScan and localScan.rays
    if localScan then M.updateSite(localScan, dt, true) end
    if current and not current.heat and not g_server and g_client
            and (current.status == "open" or current.status == "closed") then
        queryRemote(current, dt)
    end
    if ADS_RoomHeating and ADS_RoomHeating.active then
        ADS_RoomHeating.update(dt, not localScan or before == localScan.rays)
        if current and not current.heat and current.siteRevision ~= ADS_RoomHeating.revision then
            current.siteRevision = ADS_RoomHeating.revision
            local site = ADS_RoomHeating.findSite(current.x, current.y, current.z)
            if site then M.show(site) end
        end
    end
    if ADS_Thermometer then ADS_Thermometer.update(dt) end
end

function M:deleteMap()
    M.stop()
    if ADS_Thermometer then ADS_Thermometer.clear() end
    if ADS_RoomHeating then ADS_RoomHeating.clear() end
end

-- ==========================================================
--                     LOCAL VISUALIZATION
-- ==========================================================

local function caption(x, y, size, color, text)
    setTextColor(color[1], color[2], color[3], 1)
    renderText(x, y, size, text)
end

local function fitSize(text, size, width)
    return size * math.min(1, width / math.max(getTextWidth(size, text), 0.001))
end

local function updateCaptions(room, width)
    local building = room.building
    local name = building and building.getName and building:getName()
    room.title = "ADS   /   " .. label(room.status)
    if not room.area then room.title = room.title .. "   ·   " .. label("estimated") end
    room.detail = room.summary or name or "ads_room"
    setTextBold(true)
    room.titleSize = fitSize(room.title, 0.019, width * 0.95)
    setTextBold(false)
    room.detailSize = fitSize(room.detail, 0.016, width * 0.95)
    room.legend = {label("wall"), label("door"), label("gap"), label("roof")}
    room.legendSize = 0.014
    for _, text in ipairs(room.legend) do
        room.legendSize = fitSize(text, room.legendSize, width * 0.23)
    end
    room.captionStatus, room.captionWidth = room.status, width
end

local function updateHeatCaptions(heat, width)
    forecast(heat)
    local seconds = math.floor(heat.seconds)
    heat.header = string.format("%s %+.1f °C    |    %s ×%g    |    %02d:%02d:%02d",
        label("outside"), heat.outside, label("clock"), heat.speed, math.floor(seconds/3600), math.floor(seconds/60)%60, seconds%60)
    heat.headerSize = fitSize(heat.header, 0.014, width*0.95)
    heat.rowSize = 0.0145
    for i, zone in ipairs(heat.zones) do
        zone.name = string.format("#%d · %.0f m²", i, zone.area)
        zone.reading = string.format("%+.1f °C", zone.temperature)
        if zone.ventilated then
            zone.detail = label("open")
            if available(heat, zone) > 0 then
                zone.detail = string.format("%s · %.1f kW", zone.detail, zone.demand)
            end
        elseif (heat.live and zone.power > 0) or (not heat.live and i == 1) then
            local stages = zone.stages
            local target = stages and stages[1].target or ADS_Config.ROOM_PROBE.HEAT.TARGET_C
            local range = stages and #stages > 1 and string.format("%+d…", stages[#stages].target) or ""
            zone.detail = string.format("%.1f / %g kW · %s%+.0f °C", zone.demand, zone.power or heat.power, range, target)
        else
            zone.detail = label(zone.connected and "connected" or "isolated")
        end
        local rate = math.abs(zone.rate) < 0.05 and 0 or zone.rate
        zone.trendColor = rate > 0 and DOOR or rate < 0 and ROOF or WALL
        zone.trend = string.format("%s %+.1f %s", label(rate > 0 and "heating" or rate < 0 and "cooling" or "stable"),
            rate, label("rate"))
        zone.destination = string.format("%s %+.1f °C", label("limit"), zone.limit)
        zone.nextHour = string.format("%s  %+.1f °C", label("hour"), zone.afterHour)
        heat.rowSize = fitSize(zone.name, heat.rowSize, width*0.115)
        heat.rowSize = fitSize(zone.reading, heat.rowSize, width*0.085)
        heat.rowSize = fitSize(zone.detail, heat.rowSize, width*0.18)
        heat.rowSize = fitSize(zone.trend, heat.rowSize, width*0.215)
        heat.rowSize = fitSize(zone.nextHour, heat.rowSize, width*0.145)
        heat.rowSize = fitSize(zone.destination, heat.rowSize, width*0.17)
    end
    heat.width, heat.dirty = width, false
end

local function drawHeat(heat, left, bottom, width)
    if heat.dirty or heat.width ~= width then updateHeatCaptions(heat, width) end
    local height = 0.027*(1 + #heat.zones) + 0.009
    drawFilledRect(left, bottom - height, width, height, 0.012, 0.018, 0.026, 0.9)
    drawFilledRect(left + 0.015*width, bottom - 0.001, width*0.97, 0.001, 1, 1, 1, 0.25)
    caption(0.5, bottom - 0.023, heat.headerSize, WHITE, heat.header)
    for i, zone in ipairs(heat.zones) do
        local y = bottom - 0.023 - 0.027*i
        caption(left + width*0.07, y, heat.rowSize, WHITE, zone.name)
        caption(left + width*0.185, y, heat.rowSize, zone.temperature < 0 and ROOF or DOOR, zone.reading)
        caption(left + width*0.35, y, heat.rowSize, zone.trendColor, zone.trend)
        caption(left + width*0.545, y, heat.rowSize, WHITE, zone.nextHour)
        caption(left + width*0.715, y, heat.rowSize, WHITE, zone.destination)
        caption(left + width*0.903, y, heat.rowSize, WHITE, zone.detail)
    end
    return bottom - height
end

local function degrees(value)
    return value and string.format("%+.1f °C", value) or "—"
end

local function machineCaption(row)
    local location = row.id and (row.id == 0 and label("outside") or "#" .. row.id)
        or g_i18n:getText("ads_spec_state_unknown")
    row.title = string.format("%s   |   %s · %s %s", row.name or "ADS", location, label("air"), degrees(row.air))
    row.detail = string.format("%s %s   |   %s %s", g_i18n:getText("ads_spec_system_engine"), degrees(row.engine),
        g_i18n:getText("ads_inspection_section_battery"), degrees(row.battery))
    local width = math.min(0.34, 0.5*g_screenHeight/g_screenWidth)
    row.size = fitSize(row.title, 0.0145, width - 0.014)
    row.size = fitSize(row.detail, row.size, width - 0.014)
    row.half = 0.007 + math.max(getTextWidth(row.size, row.title), getTextWidth(row.size, row.detail))/2
    row.screenWidth, row.screenHeight = g_screenWidth, g_screenHeight
end

-- Only project the cached local readings at render rate, so camera motion
-- stays smooth. Stack overlapping tags clear of the main diagnostic panel.
local function drawMachines(probe, controlled, panelTop)
    local camera = g_cameraManager and g_cameraManager:getActiveCamera()
    for i, row in ipairs(probe.machines) do
        row.sx = nil
        local vehicle = row.vehicle
        if not vehicle.isDeleted and not vehicle.isDeleting then
            local x, y, depth
            if vehicle == controlled then
                -- Also visible in the cab where the engine itself can be behind the camera.
                x, y = 0.5, panelTop
            else
                local visible = true
                if camera then
                    local _, _, z = worldToLocal(camera, row.x, row.y, row.z)
                    visible = z < -getNearClip(camera)
                end
                if visible then
                    x, y, depth = project(row.x, row.top, row.z)
                    if y > 0.94 then x, y, depth = project(row.x, row.y, row.z) end
                end
            end
            if x and x > 0 and x < 1 and y > 0 and y < 1 and (not depth or depth >= 0 and depth <= 1) then
                if not row.title or row.screenWidth ~= g_screenWidth or row.screenHeight ~= g_screenHeight then
                    machineCaption(row)
                end
                local half = row.half
                x = math.max(half + 0.003, math.min(1 - half - 0.003, x))
                y = math.max(panelTop, math.min(0.94, y))
                local j = 1
                while j < i and y <= 0.94 do
                    local other = probe.machines[j]
                    if other.sx and math.abs(other.sx - x) < half + other.half + 0.004
                            and math.abs(other.sy - y) < 0.056 then
                        y, j = other.sy + 0.058, 1
                    else
                        j = j + 1
                    end
                end
                local color = not row.id and DOOR or row.id == 0 and ROOF or WALL
                if row.id then
                    drawDebugLine(row.x - 0.16, row.y, row.z, color[1], color[2], color[3],
                        row.x + 0.16, row.y, row.z, color[1], color[2], color[3], false)
                    drawDebugLine(row.x, row.y, row.z - 0.16, color[1], color[2], color[3],
                        row.x, row.y, row.z + 0.16, color[1], color[2], color[3], false)
                    drawDebugLine(row.x, row.y - 0.16, row.z, color[1], color[2], color[3],
                        row.x, row.top, row.z, color[1], color[2], color[3], false)
                end
                if y <= 0.94 then
                    row.sx, row.sy = x, y
                    drawFilledRect(x - half, y, half*2, 0.051, 0.012, 0.018, 0.026, 0.9)
                    drawFilledRect(x - half, y + 0.049, half*2, 0.002, color[1], color[2], color[3], 1)
                    caption(x, y + 0.028, row.size, color, row.title)
                    caption(x, y + 0.007, row.size, WHITE, row.detail)
                end
            end
        end
    end
end

function M:draw()
    local room = current
    if not room or ADS_Utils.isHeadlessServer() or not g_currentMission or not g_currentMission.hud or not g_currentMission.hud.isVisible
            or not g_localPlayer or (g_gui and g_gui:getIsGuiVisible()) then return end
    local controlled
    if g_localPlayer:getIsInVehicle() then
        controlled = g_localPlayer.getCurrentVehicle and g_localPlayer:getCurrentVehicle()
        if not controlled or not room.byVehicle or not room.byVehicle[controlled] then return end
    end
    for _, segment in ipairs(room.lines) do
        local c = segment[1]
        drawDebugLine(segment[2], segment[3], segment[4], c[1], c[2], c[3],
            segment[5], segment[6], segment[7], c[1], c[2], c[3], false)
    end
    local color = room.status == "closed" and WALL or room.status == "open" and GAP or DOOR
    local heat = room.heat or room.remoteHeat
    local showHeat = heat and room.jobs and #heat.zones > 0 and (room.status == "open" or room.status == "closed")
    local width = math.min(0.59, (heat and 0.94 or 0.65) * g_screenHeight / g_screenWidth)
    if room.captionStatus ~= room.status or room.captionWidth ~= width then updateCaptions(room, width) end
    local left, bottom = 0.5 - width/2, 0.032
    if showHeat then bottom = bottom + 0.027*(1 + #heat.zones) + 0.009 end
    drawFilledRect(left, bottom, width, 0.094, 0.012, 0.018, 0.026, 0.9)
    local pending = room.pending
    local progress = room.status == "scanning" and (pending.jobs and (pending.index - 1) / #pending.jobs or 0) or 1
    drawFilledRect(left, bottom + 0.091, width * progress, 0.003, color[1], color[2], color[3], 1)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(true)
    caption(0.5, bottom + 0.062, room.titleSize, color, room.title)
    setTextBold(false)
    caption(0.5, bottom + 0.035, room.detailSize, WHITE, room.detail)
    caption(left + width*0.125, bottom + 0.01, room.legendSize, WALL, room.legend[1])
    caption(left + width*0.375, bottom + 0.01, room.legendSize, DOOR, room.legend[2])
    caption(left + width*0.625, bottom + 0.01, room.legendSize, GAP, room.legend[3])
    caption(left + width*0.875, bottom + 0.01, room.legendSize, ROOF, room.legend[4])
    if showHeat then drawHeat(heat, left, bottom, width) end
    if room.machines and #room.machines > 0 then drawMachines(room, controlled, bottom + 0.102) end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
end

addModEventListener(M)

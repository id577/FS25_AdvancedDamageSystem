-- Local diagnostic and server room heating through their console and update entry points.
-- Rotated 50 x 26 m shed with a gate far from a player standing near one corner.
local commands, listener, lines, hud, reports = {}, nil, {}, {}, {}
local textY = {}
local function contains(values, text)
    for _, value in ipairs(values) do if value:find(text, 1, true) then return true end end
    return false
end

function addConsoleCommand(name, help, fn, target)
    commands[name] = function(...) target[fn](target, ...) end
end
function addModEventListener(object) listener = object end
local log = print
function print(message) reports[#reports + 1] = tostring(message) end
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/ADS_ConsoleCommands.lua")
dofile("scripts/ADS_RoomProbe.lua")

local cmd = assert(commands.ads_room)
local cfg = ADS_Config.ROOM_PROBE
local cos, sin = math.cos(0.63), math.sin(0.63)
local function world(u, y, v)
    return 125 + u*cos - v*sin, y + 10, 78 + u*sin + v*cos
end
local feetU, feetV = 3, 24
local overhang, alley = 0, nil
local anim = {time = 0, parts = {{node = 21}}}
local light = {time = 0, parts = {{node = 22}}}
local bayGate = {time = 0, parts = {{node = 27}}}
local porchGate = {time = 0, parts = {{node = 28}}}
local shed = {
    rootNode = 1, configFileName = "shed.xml", getName = function() return "Test shed" end,
    spec_indoorAreas = {areas = {{start = 11, width = 12, height = 13}}},
    spec_animatedObjects = {animatedObjects = {
        {animation = anim, saveId = "door"},
        {animation = light, saveId = "light"},
        {animation = bayGate, saveId = "bayGate"},
        {animation = porchGate, saveId = "porchGate"}
    }}
}
g_currentMission = {placeableSystem = {placeables = {shed, {rootNode = 2}}}, hud = {isVisible = true}}
g_localPlayer = {getIsInVehicle = function() return false end, getPosition = function() return world(feetU, 0, feetV) end}
g_i18n = {getText = function(_, k) return k end}
g_screenHeight, g_screenWidth = 1080, 1920
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, VERTICAL_ALIGN_BOTTOM = 0}
function setTextColor() end
function setTextBold() end
function setTextAlignment() end
function setTextVerticalAlignment() end
function getTextWidth(size, text) return #text * size * 0.3 end
function renderText(x, y, size, text) hud[#hud + 1] = text textY[text] = y end
function drawFilledRect() end
function drawDebugLine(x, y, z, r, g, b, xx, yy, zz)
    lines[#lines + 1] = r > 0.9 and (g > 0.5 and "gate" or "gap") or (b > 0.9 and "roof" or "wall")
end
function entityExists(node) return node ~= 0 and node ~= nil end
function getWorldTranslation(node)
    if node == 11 then return world(0, 0, -overhang) end
    if node == 12 then return world(50, 0, -overhang) end
    if node == 13 then return world(0, 0, alley and 13 or 26 + overhang) end
    if node == 14 then return world(0, 0, 13 + alley) end
    if node == 15 then return world(50, 0, 13 + alley) end
    if node == 16 then return world(0, 0, 26) end
    error("Unexpected translation")
end
function localDirectionToWorld() return cos, 0, sin end
local parents = {[20] = 1, [21] = 1, [23] = 21, [24] = 1, [25] = 1, [26] = 2, [27] = 1, [28] = 1}
function getParent(node) return parents[node] or 0 end
function getHasTrigger(node) return node == 24 end
RigidBodyType = {STATIC = 1, KINEMATIC = 2, DYNAMIC = 3}
CollisionFlag = {STATIC_OBJECT = 4, BUILDING = 32}
function getRigidBodyType(actor)
    if actor == 27 or actor == 28 or actor == 29 then return RigidBodyType.KINEMATIC end
    if actor == 25 then return RigidBodyType.DYNAMIC end
    return RigidBodyType.STATIC
end

local calls, gateMissing, roofHole, oneSided, foreign, openEnd = 0, false, false, false, false, false
local posts, seam, staticCrack, sideBay = false, 0, false, false
local wicket, hinge, recess = nil, 51.5*50/67 - 0.09, 0
local pairCenter, separateHole
local ceilingHeight, highestRay, bayCeiling = 7, 0, nil
function raycastAll(x, y, z, dx, dy, dz, range, callback, context, mask)
    calls = calls + 1
    assert(mask == 36)
    local u, v = (x - 125)*cos + (z - 78)*sin, -(x - 125)*sin + (z - 78)*cos
    local du, dv = dx*cos + dz*sin, -dx*sin + dz*cos
    local function hit(actor, shape, t)
        assert(context[callback](context, actor, x+dx*t, y+dy*t, z+dz*t, t, -dx, -dy, -dz, 0, shape))
    end
    if foreign then
        -- Nearest actors are a trigger, a dynamic item and another building.
        hit(20, 24, 0.05)
        hit(25, 25, 0.10)
        hit(26, 26, 0.15)
    end
    local roofHeight = bayCeiling and v < 6.2 and bayCeiling or ceilingHeight
    if dy ~= 0 then
        if alley and v > 13 and v < 13 + alley then return end
        if roofHole and sideBay and math.abs(u-12.1) < 1 and math.abs(v-3.1) < 1 then return end
        local t = (10 + roofHeight - y)/dy
        if t >= 0 and t <= range and (not oneSided or dy < 0)
                and not (roofHole and math.abs(u-25) < 1 and math.abs(v-13) < 1) then hit(20, 20, t) end
        return
    end
    highestRay = math.max(highestRay, y - 10)
    if y >= 10 + roofHeight then return end
    local function wall(pos, dir, plane, isFront)
        if math.abs(dir) < 0.0001 then return end
        if pairCenter and isFront and math.abs(u-pairCenter) < 3 then
            local across = u-pairCenter
            local t = (plane-recess-pos)/dir
            if t < 0 or t > range or anim.time ~= 0 then return end
            if separateHole then
                if math.abs(across) > 2.75 or (across > 1.55 and across < 2.20)
                        or (y < 12.4 and across > 0.6 and across < 1.3) then return end
            elseif math.abs(across) > 2.4 or (across > (y < 12.4 and 0.1 or 0.85) and across < 1.4) then
                return
            end
            hit(29, 23, t)
            return
        end
        if isFront and u > 48.5*50/67 and u < 41 then plane = plane - recess end
        local t = (plane-pos)/dir
        if t < 0 or t > range then return end
        if isFront and openEnd then return end
        -- Put a sample directly on the joint between a leaf and its jamb.
        local jamb = seam > 0 and 48.5 * 50/67 or 36
        if isFront and math.abs(u - jamb) < seam then return end
        if isFront and u > jamb and u < 41 then
            if wicket and ((y < 12.4 and u > hinge-1 and u < hinge+0.12)
                    or (y >= 12.4 and math.abs(u-50.5*50/67) < 0.12)) then return end
            if staticCrack then hit(20, 20, t)
            elseif not gateMissing and u >= jamb + (41-jamb)*anim.time then hit(29, 23, t) end
        elseif not oneSided or (plane == 0) == (dir > 0) then
            hit(20, 20, t)
        end
    end
    wall(u, du, 0, false)
    wall(u, du, 50, false)
    if sideBay then
        -- One roof over a full-length hall and a narrow side wing. Only
        -- the wing has a cross wall separating a garage from an open porch.
        if math.abs(dv) > 0.0001 then
            local t = (6.2-v)/dv
            if t >= 0 and t <= range then
                local across = u + du*t
                if across > 12 and across < 16 then
                    if bayCeiling and y >= 10 + bayCeiling then hit(20, 20, t)
                    elseif bayGate.time == 0 then hit(27, 27, t) end
                elseif across > 34 and across < 38 then
                    if porchGate.time == 0 then hit(28, 28, t) end
                else
                    hit(20, 20, t)
                end
            end
        end
        wall(v, dv, 26, false)
        if v < 6.2 then wall(u, du, 24.2, false) end
        if u < 24.2 then
            if u > 6 and u < 10 then
                if u >= 6 + 4*anim.time and math.abs(dv) > 0.0001 then
                    local t = -v/dv
                    if t >= 0 and t <= range then hit(29, 23, t) end
                end
            else
                wall(v, dv, 0, false)
            end
        end
        return
    end
    wall(v, dv, 0, true)
    wall(v, dv, 26, false)
    -- As in Riverbend garage01, a short internal structure and a post
    -- agree on a false boundary 3.6 m inside the exterior wall.
    if posts and ((u > 2 and u < 5) or math.abs(u-11.5) < 0.18) then
        wall(v, dv, 3.6, false)
    end
end

local clock = {currentDay = 3, dayTime = 5000}
g_currentMission.environment = clock
local function step(dt, gameMs)
    local before = calls
    clock.dayTime = clock.dayTime + (gameMs or dt or 16)
    clock.currentDay = clock.currentDay + math.floor(clock.dayTime/86400000)
    clock.dayTime = clock.dayTime % 86400000
    listener:update(dt or 16)
    assert(calls - before <= cfg.RAYS_PER_FRAME, "physics work exceeded frame budget")
end
local function draw()
    hud, lines = {}, {}
    listener:draw()
end
local function waitFor(status)
    for i = 1, 260 do
        step()
        draw()
        if hud[1] and hud[1]:find("ads_room_" .. status, 1, true) then return end
    end
    error("Expected " .. status .. ", got " .. table.concat(hud, " / ") .. " | " .. table.concat(reports, " / "))
end

step()
assert(calls == 0)
cmd()
waitFor("closed")
assert(contains(lines, "wall") and contains(lines, "gate") and contains(lines, "roof") and not contains(lines, "gap"))
assert(contains(hud, "408/408") and contains(hud, "10/10") and #lines < 45)
local baseline = calls
feetU, feetV = 100, 100
for i = 1, 100 do step(200) end
draw()
assert(calls == baseline and contains(hud, "ads_room_closed"), "idle or walking must not scan")
g_currentMission.hud.isVisible = false
draw()
assert(#hud == 0 and #lines == 0)
g_currentMission.hud.isVisible = true

foreign = true
for i = 1, 10 do anim.time = i/10; step(200) end
draw()
assert(contains(hud, "ads_room_moving") and calls == baseline)
waitFor("open")
assert(contains(lines, "gap") and calls - baseline < 50, "resample only moving or missing surfaces")
cmd("info")
assert(contains(reports, "Gap side") and contains(reports, "door") and contains(reports, "shed.xml"))
anim.time = 0.01
step(200)
waitFor("open")
assert(not contains(lines, "gap"), "sub-step slit must still be detected from animation")
anim.time = 0
waitFor("closed")
light.time = 0.4
local beforeLight = calls
step(200)
step(200)
draw()
assert(calls == beforeLight and contains(hud, "ads_room_closed"), "a lamp is not a gate")

-- A custom gate may have a kinematic collision body outside its animation
-- hierarchy. Verify that collision instead of discarding unknown animations.
feetU, feetV = 3, 24
local gateParts = anim.parts
anim.parts = {}
cmd()
waitFor("closed")
light.time = 0.8
beforeLight = calls
for i = 1, 10 do
    step(200)
    draw()
    assert(contains(hud, "ads_room_closed"), "checking unassigned bodies preserves the enclosure")
end
assert(calls > beforeLight and calls - beforeLight < 50)
anim.time = 1
waitFor("open")
anim.time = 0
waitFor("closed")
anim.parts = gateParts

-- A door closes between two rays of the very first scan. Earlier misses
-- must be revisited even though later hits identify the animation.
do
    anim.time = 1
    local site = ADS_RoomProbe.createSite(world(3, 0, 24))
    for i = 1, 200 do
        ADS_RoomProbe.updateSite(site, 16, true)
        if #site.checks > 0 then break end
    end
    assert(site.status == "scanning" and #site.checks > 0)
    anim.time = 0
    ADS_RoomProbe.updateSite(site, cfg.ANIMATION_INTERVAL_MS, false)
    for i = 1, 300 do ADS_RoomProbe.updateSite(site, 16, true) end
    assert(site.status == "closed", "first-scan door motion left a stale gap")
end

gateMissing, foreign = true, true
cmd()
waitFor("open")
assert(contains(lines, "gap"), "foreign geometry cannot close an opening")
gateMissing, roofHole, oneSided = false, true, true
cmd()
waitFor("open")
assert(contains(hud, "9/10") and contains(hud, "408/408"), "one-sided meshes and one roof hole")
roofHole, foreign, oneSided = false, false, false
anim.time = 1
cmd()
waitFor("open")
anim.time = 0
waitFor("closed")

-- Low flat ceilings must still leave two wall bands, including when
-- a one-sided roof needs reverse rays across a frame boundary.
for _, height in ipairs({2.2, 2.8, 3.1, 7}) do
    ceilingHeight, highestRay, oneSided = height, 0, height == 2.8
    cmd()
    waitFor("closed")
    assert(math.abs(highestRay - math.min(3, height - 0.3)) < 1e-6)
    assert(contains(hud, "408/408") and contains(hud, "10/10"))
    anim.time = 1
    waitFor("open")
    assert(contains(lines, "gap"))
    anim.time = 0
    waitFor("closed")
end

-- GarageBigStorageService has a painted area extending about 4.3 m
-- past the doors. Probe the actual envelope, including when a gate opens.
overhang = 4.3
cmd()
waitFor("closed")
assert(contains(hud, "50.0 × 26.0"))
anim.time = 1
waitFor("open")
anim.time = 0
waitFor("closed")

posts = true
cmd()
waitFor("closed")
assert(contains(hud, "50.0 × 26.0") and contains(hud, "408/408"), "posts shortened the room")
seam = 0.04
cmd()
waitFor("closed")
assert(contains(lines, "gate") and not contains(lines, "gap"), "closed door seam")
anim.time = 1
waitFor("open")
assert(contains(lines, "gap"))
anim.time = 0
waitFor("closed")
staticCrack = true
cmd()
waitFor("open")
assert(contains(lines, "gap"), "a gap between static surfaces is not a door seam")
staticCrack, seam = false, 0.18
cmd()
waitFor("open")
assert(contains(lines, "gap"), "a wider gap by a door must remain open")
posts, seam = false, 0

-- A recessed gate on a rotated building. Five rays miss the physics:
-- two at the jamb, one at the lintel joint and two through a visual leaf.
do
    local reads = 0
    local curve = {get = function(_, t) return 0,0,0, 0,t*math.pi/2,0, 1,1,1,1 end}
    wicket = {time = 0, parts = {{node = 31, animCurve = curve}}}
    local objects = shed.spec_animatedObjects.animatedObjects
    objects[#objects + 1] = {animation = wicket, saveId = "pedestrian"}
    local translation, body = getWorldTranslation, getRigidBodyType
    parents[31], ClassIds, RigidBodyType.NONE = 21, {SHAPE = 1}, 0
    function getRigidBodyType(node) if node == 31 then return 0 end return body(node) end
    function getHasClassId(node) return node == 31 end
    function getIsNonRenderable() return false end
    function getNumOfChildren() return 0 end
    function getWorldTranslation(node)
        if pairCenter and (node == 21 or node == 32) then
            return world(pairCenter + (node == 21 and 2.85 or -2.85), 0, -recess)
        end
        if node == 31 then return world(hinge, 0.4, -recess) end
        return translation(node)
    end
    function getShapeBoundingSphere(node)
        assert(node == 31 and wicket.time == 0 and anim.time == 0)
        reads = reads + 1
        return -0.5, 1, 0, math.sqrt(1.25)
    end
    function localToWorld(node, x, y, z) return world(hinge+x, 0.4+y, z-recess) end
    seam, recess = 0.12, 0.52
    cmd()
    waitFor("closed")
    assert(contains(hud, "408/408") and reads == 1)
    local idle = calls
    for i = 1, 40 do step() end
    assert(calls == idle and reads == 1)
    wicket.time = 1
    waitFor("open")
    assert(contains(hud, "406/408"), "only the pedestrian opening should leak")
    cmd()
    waitFor("open")
    wicket.time = 0
    waitFor("closed")
    anim.time = 1
    waitFor("open")
    assert(not contains(hud, "406/408"), "the open gate must expose its full span")
    anim.time = 0
    waitFor("closed")
    assert(reads == 2, "closed mesh geometry should be cached per site")
    recess = 1.2
    cmd()
    waitFor("open")
    assert(contains(hud, "406/408"), "a deep setback must not be bridged at the jamb")
    -- Short colliders at both hinges, a split header, no usable mesh bounds.
    -- Require a real neighbouring gate hit, including on the far jamb.
    local originalParts = anim.parts
    pairCenter, recess = 51*50/67, 0.52
    hinge = pairCenter+1.35
    parents[32] = 1
    local reverse = {get = function(_, t) return curve:get(-t) end}
    anim.parts = {{node = 21, animCurve = curve}, {node = 32, animCurve = reverse}}
    getShapeBoundingSphere = nil
    wicket.time = 1
    cmd()
    waitFor("open")
    assert(contains(hud, "406/408"))
    wicket.time = 0
    waitFor("closed")
    assert(contains(hud, "408/408"))
    idle = calls
    for i = 1, 60 do step() end
    assert(calls == idle)
    wicket.time = 1
    waitFor("open")
    assert(contains(hud, "406/408"))
    wicket.time = 0
    waitFor("closed")
    anim.time = 1
    waitFor("open")
    assert(contains(hud, "392/408"))
    anim.time = 0
    waitFor("closed")
    separateHole = true
    cmd()
    waitFor("open")
    assert(contains(hud, "406/408"), "a separate opening beyond the wicket hinge must stay open")
    separateHole = nil
    anim.parts, parents[32], pairCenter = originalParts, nil, nil
    objects[#objects], wicket, seam, recess = nil, nil, 0, 0
    getWorldTranslation, getRigidBodyType = translation, body
    parents[31], ClassIds, RigidBodyType.NONE = nil, nil, nil
    getShapeBoundingSphere, localToWorld, getHasClassId, getIsNonRenderable, getNumOfChildren = nil,nil,nil,nil,nil
end

sideBay, overhang = true, 0
feetU, feetV = 8, 2
cmd()
waitFor("closed")
assert(contains(hud, "24.2 × 6.2") and not contains(lines, "gap"), "enclosed bay must stop at cross wall")
anim.time = 1
waitFor("open")
assert(contains(hud, "24.2 × 6.2") and contains(lines, "gap"), "bay gate opened")
anim.time = 0
waitFor("closed")
feetU = 39
cmd()
waitFor("open")
assert(contains(hud, "25.8 × 6.2") and contains(lines, "gap"), "porch must remain outdoors")
feetV = 14
cmd()
waitFor("closed")
assert(contains(hud, "50.0 × 19.8"), "side partition must not split the main hall")

-- A fresh probe must resolve a connection even when the leaf is already absent.
do
    -- In an unmarked building, the open partition is inside the initial
    -- footprint. Closing it must shorten the hall even if no outer ray changes.
    local masks = shed.spec_indoorAreas
    shed.spec_indoorAreas, bayGate.time, feetU = nil, 1, 14
    cmd()
    waitFor("open")
    assert(contains(hud, "50.0 × 26.0"))
    bayGate.time = 0
    waitFor("closed")
    assert(contains(hud, "50.0 × 19.8"))
    shed.spec_indoorAreas, feetU = masks, 39
end
bayGate.time = 1
cmd()
waitFor("closed")
assert(not contains(lines, "gap"), "an internal doorway must not be drawn as an exterior gap")
assert(contains(hud, "ads_room_rooms 2") and contains(hud, "1140 m²") and contains(hud, "20/20"))
reports = {}
cmd("info")
assert(contains(reports, "Passage side") and not contains(reports, "Gap side"))
feetU, feetV = 14, 2
cmd()
waitFor("closed")
assert(not contains(lines, "gap"), "the open internal doorway must also resolve from the bay")

-- A tall hall sees the lintel above a low garage's internal doorway.
bayCeiling = 2.8
for _, startV in ipairs({2, 14}) do
    feetV = startV
    cmd()
    waitFor("closed")
    assert(contains(hud, "ads_room_rooms 2") and not contains(lines, "gap"))
    anim.time = 1
    waitFor("open")
    anim.time = 0
    waitFor("closed")
end
bayCeiling = nil

feetV = 14
roofHole = true
cmd()
waitFor("open")
assert(contains(hud, "19/20") and contains(lines, "gap"), "the connected bay needs a roof")
roofHole = false
-- Shut the passage while the neighbour is being measured. The next
-- snapshot must drop the stale connection and respect the changed exit.
cmd()
for i = 1, 60 do step() end
draw()
assert(contains(hud, "ads_room_scanning"))
bayGate.time, anim.time = 0, 1
step(200)
waitFor("closed")
assert(contains(hud, "50.0 × 19.8") and contains(hud, "10/10"))
bayGate.time = 1
waitFor("open")
anim.time = 0
waitFor("closed")

cmd()
waitFor("closed")
anim.time = 1
waitFor("open")
assert(contains(lines, "gap"), "the hall must see the exterior opening through the bay")
bayGate.time = 0
waitFor("closed")
anim.time = 0
local hallRays = calls
for i = 1, 10 do step(200) end
assert(calls == hallRays, "the hall must ignore the disconnected bay's gate")
bayGate.time = 1
step(200)
waitFor("closed")
assert(contains(hud, "ads_room_rooms 2"))
anim.time = 1
waitFor("open")
anim.time = 0
waitFor("closed")
hallRays = calls
for i = 1, 10 do step(200) end
assert(calls == hallRays, "connected rooms must stay cached while idle")

-- A closed-to-closed transition can happen entirely while the HUD is hidden.
g_currentMission.hud.isVisible = false
bayGate.time = 0
for i = 1, 30 do step(200) end
g_currentMission.hud.isVisible = true
draw()
assert(contains(hud, "50.0 × 19.8") and contains(hud, "10/10"), "stale connected area after hiding the HUD")
bayGate.time = 1
step(200)
waitFor("closed")
assert(contains(hud, "ads_room_rooms 2"))

porchGate.time = 1
waitFor("open")
assert(contains(lines, "gap"), "access to an open porch must leave the connected rooms open")
assert(contains(hud, "ads_room_rooms 2"), "the porch must not join the heated area")
porchGate.time = 0
waitFor("closed")
bayGate.time = 0

local function roomTemperature(id)
    reports = {}
    cmd("info")
    for _, line in ipairs(reports) do
        local value = line:match("Heat #" .. id .. "%s*|%s*T=([%+%-]?[%d%.]+) C")
        if value then return assert(tonumber(value)) end
    end
    error("Expected temperature for room #" .. id .. ", got " .. table.concat(reports, " / "))
end

feetU, feetV = 8, 2
cmd("heater", "30", "120", "-10")
waitFor("closed")
assert(textY[hud[1]] < 0.3 and contains(hud, "ads_room_heating") and contains(hud, "ads_room_limit +15.0"),
    "show a lower panel with the thermostat and rate before any game time elapses")
assert(math.abs(roomTemperature(1) + 10) < 0.1, "new room must start at the outdoor temperature")
local heaterIdleRays = calls
for i = 1, 50 do step(200) end
assert(roomTemperature(1) > -5, "running heater must warm the bay within ten seconds")
for i = 1, 100 do step(200) end
local heatedBay = roomTemperature(1)
assert(heatedBay == cfg.HEAT.TARGET_C, "the thermostat must limit heating")
assert(calls == heaterIdleRays, "room heating must not trigger raycasts")

-- A remote player position cannot move the virtual heater to another room.
feetV = 14
bayGate.time = 1
step(200)
waitFor("closed")
assert(contains(hud, "ads_room_rooms 2"))
local coldHall = roomTemperature(2)
for i = 1, 30 do step(200) end
local joinedBay, joinedHall = roomTemperature(1), roomTemperature(2)
assert(joinedBay < heatedBay - 0.2 and joinedHall > coldHall + 0.2, "the open passage must exchange heat")
assert(joinedBay > joinedHall, "connected rooms must retain separate temperatures")

bayGate.time = 0
step(200)
waitFor("closed")
assert(contains(hud, "#1") and contains(hud, "#2"), "both temperatures must remain visible after closing the passage")
for i = 1, 40 do step(200) end
local separatedBay, separatedHall = roomTemperature(1), roomTemperature(2)
assert(separatedBay > joinedBay + 0.2 and separatedHall < joinedHall, "closed passage must isolate the heated bay")
assert(separatedHall > -10, "the isolated hall must cool without resetting")

-- A door to the porch in the separated hall must still affect that hall.
porchGate.time = 1
step(200)
waitFor("closed")
assert(contains(hud, "ads_room_open") and contains(hud, "ads_room_closed"))
for i = 1, 40 do step(200) end
assert(roomTemperature(1) >= separatedBay, "an isolated exit must not disable the heater")
local ventilated = roomTemperature(2)
assert(separatedHall - ventilated > joinedHall - separatedHall,
    "an open exterior door in the isolated hall must accelerate its cooling")
porchGate.time = 0
step(200)
waitFor("closed")
separatedBay, separatedHall = roomTemperature(1), roomTemperature(2)

cmd("heater 60 0 -10")
cmd("power 1001")
assert(roomTemperature(1) == separatedBay and roomTemperature(2) == separatedHall,
    "invalid heat settings must preserve the ongoing diagnostic")
cmd("power 0")
for i = 1, 30 do step(200) end
local coolingBay = roomTemperature(1)
assert(coolingBay < separatedBay and coolingBay > -10, "switching off must cool the bay without resetting it")
cmd("power 45")
for i = 1, 15 do step(200) end
assert(roomTemperature(1) > coolingBay + 0.2, "changing power must resume heating in the same room")
local coolingHall = roomTemperature(2)
bayGate.time = 1
step(200)
waitFor("closed")
assert(math.abs(roomTemperature(2) - coolingHall) < 0.2, "reopening the passage must preserve the hall temperature")

local beforeMoving = roomTemperature(1)
for i = 1, 5 do
    anim.time = i/5
    step(200)
end
draw()
assert(contains(hud, "ads_room_moving"))
assert(roomTemperature(1) < beforeMoving, "losses continue without heater output while the gate is moving")
waitFor("open")
for i = 1, 30 do step(200) end
assert(roomTemperature(1) < beforeMoving - 0.2, "the open exterior gate must let the bay cool")
cmd("power 1000")
local exposed = roomTemperature(1)
step(200)
assert(roomTemperature(1) > exposed, "enough power can overcome the measured exterior losses")
cmd("off")
draw()
assert(#hud == 0 and #lines == 0, "off must clear the heater diagnostic")
anim.time, bayGate.time = 0, 0
feetU, feetV = 8, 2
cmd("heater 20 60 -15")
waitFor("closed")
assert(roomTemperature(1) == -15)
for i = 1, 10 do step(100); step(300) end
local normal = roomTemperature(1)
cmd("heater 20 120 -15")
waitFor("closed")
step(2000)
assert(math.abs(roomTemperature(1) - normal) < 0.02, "speed and elapsed time must agree across frame rates")
cmd("heater 40 120 -15")
waitFor("closed")
step(2000)
assert(roomTemperature(1) > normal, "more installed power must heat faster")
cmd("heater")
waitFor("closed")
assert(roomTemperature(1) == cfg.HEAT.OUTSIDE_C)
step(120000, 0)
assert(roomTemperature(1) == cfg.HEAT.OUTSIDE_C, "paused game clock must not heat the room")
clock.dayTime = 86300000
cmd("heater 20 1 -15")
waitFor("closed")
step(200, 240000)
assert(math.abs(roomTemperature(1) - normal) < 0.02, "a game-clock jump across midnight must count once")
cmd("power 0")
local beforeSleep = roomTemperature(1)
step(200, 8*3600000)
assert(math.abs(roomTemperature(1) - (-15 + (beforeSleep + 15)*math.exp(-8/cfg.HEAT.COOLING_HOURS))) < 0.02)
clock.currentDay = clock.currentDay - 1
local beforeJump = roomTemperature(1)
step(200, 0)
assert(roomTemperature(1) == beforeJump, "clock corrections cannot apply negative elapsed time")
cmd("heater 20")
waitFor("closed")
step(200, 240000)
assert(math.abs(roomTemperature(1) - (normal + 5)) < 0.02, "default heat follows game time at 1:1")
cmd("scan")
waitFor("closed")
assert(not contains(hud, "#1"), "plain scan must remove the virtual heater")
-- Track a forward and a rear engine across doorways. The calibrated engine
-- offsets themselves are covered by the service-point geometry tests.
do
    local originalTranslation = getWorldTranslation
    local roots, transforms, lookups, projected = {}, 0, 0, 0
    local function tractor(node, name, u, v, engineZ)
        roots[node] = {u = u, v = v}
        return {rootNode = node, typeName = name, spec_motorized = {}, isServer = true,
            spec_AdvancedDamageSystem = {rawEngineTemperature = 54.25, engineTemperature = 52, batteryTempC = 8.5},
            offset = {0, 1, engineZ}, size = {height = 3, length = 6}}
    end
    local forward = tractor(101, "Forward", 14, 5, 2)
    local rear = tractor(102, "Rear", 14, 7, -2)
    local parked = tractor(103, "Porch", 39, 3, 0)
    local unknown = tractor(104, "Unknown", 8, 2, 0)
    unknown.offset = nil
    local vehicles = {forward, rear, parked, unknown}
    for i = 1, 300 do vehicles[#vehicles + 1] = tractor(200 + i, "Distant", 1000, 1000, 0) end
    g_currentMission.vehicleSystem = {vehicles = vehicles}
    local function position(node, dx, dy, dz)
        local p = roots[node]
        return world(p.u + dx, dy, p.v + dz)
    end
    function getWorldTranslation(node)
        if not roots[node] then return originalTranslation(node) end
        transforms = transforms + 1
        return position(node, 0, 0, 0)
    end
    localToWorld = position
    ADS_Thermal = {getEnvironmentTemperature = function() return 23 end}
    ADS_ServicePoints = {
        getEngineOffset = function(v)
            lookups = lookups + 1
            assert(v.typeName ~= "Distant", "expensive geometry for a distant vehicle")
            return v.offset
        end,
        getOffsetPosition = function(v, offset) return position(offset.node or v.rootNode, unpack(offset)) end
    }
    function project()
        projected = projected + 1
        return 0.4, 0.6, 0.5
    end
    local function info()
        reports = {}
        cmd("info")
    end
    bayGate.time = 1
    g_currentMission.missionDynamicInfo = {isMultiplayer = true}
    cmd("heater 20")
    waitFor("closed")
    local steady = calls
    for i = 1, 40 do
        transforms = 0
        step(16)
        assert(transforms <= cfg.VEHICLES_PER_FRAME + 1, "fleet discovery must be distributed")
    end
    step(200, 600000)
    info()
    assert(contains(reports, "Forward | room=#2") and contains(reports, "Rear | room=#1"))
    assert(contains(reports, "Porch | room=outside") and contains(reports, "Unknown | room=unknown"))
    assert(not contains(reports, "Distant"))
    draw()
    assert(contains(hud, "Forward   |   #2") and contains(hud, "Rear   |   #1"))
    assert(contains(hud, "ads_spec_system_engine +54.3 °C") and contains(hud, "ads_inspection_section_battery +8.5 °C"))
    assert(contains(hud, "ads_room_outside · ads_room_air -10.0 °C"))
    assert(contains(hud, "ads_room_air " .. string.format("%+.1f °C", roomTemperature(1))))
    assert(forward.spec_AdvancedDamageSystem.rawEngineTemperature == 54.25 and forward.spec_AdvancedDamageSystem.batteryTempC == 8.5)
    local current = g_localPlayer.getIsInVehicle
    g_localPlayer.getIsInVehicle = function() return true end
    g_localPlayer.getCurrentVehicle = function() return forward end
    roots[101].v = 3
    step(100)
    draw()
    assert(contains(hud, "Forward   |   #1"), "driving across the gate must update the in-cab reading")
    g_localPlayer.getIsInVehicle, g_localPlayer.getCurrentVehicle = current, nil
    local reads = lookups
    draw()
    draw()
    assert(lookups == reads and projected > 0 and calls == steady, "drawing must not resolve geometry or cast rays")
    roots[101].v, forward.offset[3] = 1, -2
    roots[102].v, rear.offset[3] = -1, 2
    step(100)
    info()
    assert(contains(reports, "Forward | room=outside") and contains(reports, "Rear | room=#1"),
        "exterior membership must follow the engine even if the chassis is across the wall")
    roots[101].v, forward.offset[3] = 5, 2
    bayGate.time = 0
    step(200)
    info()
    assert(contains(reports, "Forward | room=#2"), "engine tracking continues during the door animation")
    waitFor("closed")
    info()
    assert(contains(reports, "Forward | room=#2"), "detached room ID must survive closing")
    forward.offset[2], rear.isServer = 9, false
    step(200)
    info()
    assert(contains(reports, "Forward | room=outside"), "reject a point above the roof")
    assert(contains(reports, "battery=- C"), "remote clients must not present a stale battery default")
    forward.isDeleted = true
    rear.getIsADSExcluded = function() return true end
    step(100)
    info()
    assert(not contains(reports, "Forward") and not contains(reports, "Rear"))
    rear.getIsADSExcluded = nil
    cmd("scan")
    waitFor("closed")
    draw()
    assert(contains(hud, "ads_room_air +23.0 °C"), "normal diagnostics use actual weather")
    cmd("off")
    local idle = lookups
    step(5000)
    draw()
    assert(idle == lookups and #hud == 0)

    -- Run the same command with the single-player thermal models attached.
    -- Reproduce Test Lab setting -73 C in summer after placing the heater.
    math.clamp = function(x, lo, hi) return math.min(hi, math.max(lo, x)) end
    AdvancedDamageSystem.getIsElectricVehicle = function() return false end
    AdvancedDamageSystem.hasCVTTransmission = function() return false end
    ADS_Consumables = {isConsumableApplicable = function() return true end,
        isConsumableInstalled = function() return true end}
    dofile("scripts/core/ADS_Thermal.lua")
    dofile("scripts/core/ADS_Electrical.lua")
    dofile("scripts/core/ADS_VehicleState.lua")
    dofile("scripts/core/ADS_VehiclePerformance.lua")
    ADS_Maintenance = {isVehicleSaleBlocked = function() return false end}
    dofile("scripts/core/ADS_TestLabTools.lua")
    clock.weather = {forecast = {getCurrentWeather = function() return {temperature = 28.3} end}}
    g_currentMission.missionDynamicInfo.isMultiplayer = false
    local function thermalTractor(node, u, v)
        local machine = tractor(node, "Climate", u, v, 0)
        machine.getIsMotorStarted = function() return false end
        local spec = machine.spec_AdvancedDamageSystem
        spec.rawEngineTemperature, spec.engineTemperature, spec.batteryTempC = 28.3, 28.3, 28.3
        spec.transmissionTemperature, spec.rawTransmissionTemperature = 28.3, 28.3
        spec.fuelState = {temperature = 28.3}
        spec.vehicleProfile = {featureValues = {["engine.fuelType"] = "diesel"}}
        spec.consumables = {battery = {installed = true, health = 1, tier = "ORIGINAL"}}
        return machine, spec
    end
    local inside, s = thermalTractor(111, 8, 2)
    local outside, o = thermalTractor(112, 8, -2)
    g_currentMission.vehicleSystem.vehicles = {inside, outside, unknown}
    cmd("heater 30 120 -10")
    waitFor("closed")
    for i = 1, 5 do step(16, 0) end
    assert(s.roomProbe and o.roomProbe and not unknown.spec_AdvancedDamageSystem.roomProbe)
    assert(s.rawEngineTemperature == 28.3 and ADS_Thermal.getEnvironmentTemperature() == 28.3)
    assert(ADS_TestLabTools.apply(inside, "vehicle", "rawEngineTemperature", "-73", "resume"))
    assert(s.rawEngineTemperature == -73 and s.engineTemperature == -73)
    local deficit = ADS_VehiclePerformance.getColdStartDeficit(inside)
    local initialRays = calls
    step(200, 1000)
    assert(s.roomProbe.seconds == 120 and o.roomProbe.seconds == 120, "machine clock must match the heater")
    assert(s.rawEngineTemperature > -73 and s.rawEngineTemperature < -10 and s.batteryTempC < 28.3)
    assert(ADS_VehiclePerformance.getColdStartDeficit(inside) < deficit, "cold start must read the warming engine")
    assert(ADS_Thermal.getEnvironmentTemperature(inside) > -10 and ADS_Thermal.getEnvironmentTemperature(outside) == -10)
    assert(o.rawEngineTemperature < 28.3 and o.rawEngineTemperature > -10)
    local before = s.rawEngineTemperature
    step(1000, 0)
    assert(s.rawEngineTemperature == before and calls == initialRays, "no game time or new physics on a paused clock")
    info()
    assert(contains(reports, "Transmission=") and contains(reports, "fuel="))
    bayGate.time = 1
    step(200, 0)
    waitFor("closed")
    roots[111].v = 8
    step(200, 1000)
    assert(math.abs(ADS_Thermal.getEnvironmentTemperature(inside) - roomTemperature(2)) < 0.01)
    assert(s.rawEngineTemperature > before and s.rawEngineTemperature < -10, "a passage cannot reset the machine")
    bayGate.time = 0
    step(200, 0)
    waitFor("closed")
    step(200, 1000)
    assert(math.abs(ADS_Thermal.getEnvironmentTemperature(inside) - roomTemperature(2)) < 0.01)
    roots[111].v = -1
    step(200, 1000)
    assert(ADS_Thermal.getEnvironmentTemperature(inside) == -10 and s.rawEngineTemperature < -10)
    assert(ADS_TestLabTools.apply(inside, "vehicle", "rawEngineTemperature", "-73", "freeze"))
    step(200, 30000)
    assert(s.rawEngineTemperature == -73, "explicit Test Lab freeze must win")
    roots[111].v = -50
    step(200, 1000)
    assert(not s.roomProbe and s.rawEngineTemperature == 28.3 and not s.testLabFrozenTemperatures,
        "leaving the test area must detach and remove the test freeze")
    cmd("off")
    assert(not o.roomProbe and o.rawEngineTemperature == 28.3 and o.batteryTempC == 28.3)
    cmd("heater 30")
    waitFor("closed")
    step(200, 120000)
    assert(o.roomProbe and o.rawEngineTemperature < 28.3)
    cmd("scan")
    assert(not o.roomProbe and o.rawEngineTemperature == 28.3, "a plain scan cancels exposure immediately")
    cmd("off")

    -- Installed sources use the actual mission clock and weather independently of the overlay.
    dofile("scripts/core/ADS_RoomHeating.lua")
    local heating = ADS_RoomHeating
    local temperature = -12
    clock.weather.forecast.getCurrentWeather = function() return {temperature = temperature} end
    g_server = {}
    feetU, feetV = 8, 2
    roots[111].v, inside.offset[3] = 7, -2
    local function waitForHeater(id)
        for i = 1, 260 do
            step(16, 0)
            local heater = heating.getHeater(id)
            if heater and heater.zone then return heater end
        end
        error("No bay found for installed heater #" .. id .. " | " .. table.concat(reports, " / "))
    end
    cmd("install 30")
    local bayHeater = waitForHeater(1)
    local bay = bayHeater.zone
    assert(bay.temperature == temperature and bay.power == 30)
    local liveRays = calls
    local seconds = bayHeater.site.heat.seconds
    cmd("off")
    step(1000, 0)
    draw()
    assert(#hud == 0 and #lines == 0 and bayHeater.site.heat.seconds == seconds)
    step(200, 240000)
    assert(bayHeater.site.heat.seconds == seconds + 240 and bay.temperature > temperature and bay.output > 0,
        "hiding the diagnostics must preserve live output at the real game-time rate")
    -- Settle the four outdoor minutes before checking the boundary itself.
    ADS_Thermal.flushParked(inside)
    local arrivalEngine, arrivalBattery, arrivalFuel = s.rawEngineTemperature, s.batteryTempC, s.fuelState.temperature
    heating.updateVehicle(inside)
    heating.updateVehicle(outside)
    assert(s.heatedRoom == bay and not o.heatedRoom and not s.roomProbe and not o.roomProbe)
    assert(ADS_Thermal.getEnvironmentTemperature(inside) == bay.temperature)
    assert(ADS_Thermal.getEnvironmentTemperature(outside) == temperature)
    assert(s.rawEngineTemperature == arrivalEngine and s.batteryTempC == arrivalBattery and s.fuelState.temperature == arrivalFuel,
        "entering a heated bay changes the air used by simulation and preserves existing vehicle temperatures")
    roots[111].v, inside.offset[3] = 1, -2
    heating.updateVehicle(inside)
    assert(not s.heatedRoom and ADS_Thermal.getEnvironmentTemperature(inside) == temperature)
    assert(s.rawEngineTemperature == arrivalEngine and s.batteryTempC == arrivalBattery and calls == liveRays,
        "leaving the bay preserves existing vehicle temperatures and does not raycast")
    roots[111].v, inside.offset[3] = 2, 0

    feetU, feetV = 100, 100
    cmd("show 1")
    draw()
    assert(contains(hud, "ads_room_closed"), "show must reuse the installed source from a remote player position")
    do
        local fleet, bayChecks = {}, 0
        local findBay, initialLookups = ADS_RoomProbe.getBay, lookups
        ADS_RoomProbe.getBay = function(...)
            bayChecks = bayChecks + 1
            return findBay(...)
        end
        for i = 1, 300 do
            fleet[i] = i <= 30 and thermalTractor(2000 + i, 8, 2) or tractor(2000 + i, "Distant", 1000, 1000, 0)
        end
        for pass = 1, 100 do
            for _, machine in ipairs(fleet) do heating.updateVehicle(machine) end
        end
        assert(bayChecks == 30 and lookups - initialLookups == 3000 and calls == liveRays,
            "only near engines need transforms and unchanged positions reuse their first bay lookup")
        for _, machine in ipairs(fleet) do heating.detach(machine) end
        ADS_RoomProbe.getBay = findBay
    end
    local beforePowerOff = bay.temperature
    cmd("power 0 1")
    step(200, 600000)
    assert(bay.power == 0 and bay.output == 0 and bay.temperature < beforePowerOff and bay.temperature > temperature)
    assert(calls == liveRays)
    heating.setPower(1, 30)
    temperature = 28.3
    step(200, 12 * 3600000)
    assert(bayHeater.site.heat.outside == temperature and bay.temperature > cfg.HEAT.TARGET_C and bay.output == 0,
        "warm weather above the thermostat must turn the heater off without cooling the bay to the target")

    -- Install a second bay's source on a dedicated host with no local player.
    cmd("off")
    local player = g_localPlayer
    g_isDedicatedServer, g_localPlayer = true, nil
    g_currentMission.missionDynamicInfo.isMultiplayer = true
    temperature = -12
    local x, y, z = world(8, 0, 14)
    local hallId = assert(heating.install(x, y, z, 45))
    local hallHeater = waitForHeater(hallId)
    local hall = hallHeater.zone
    assert(hall ~= bay and hall.power == 45 and hall.temperature == temperature)
    x, y, z = world(10, 0, 2)
    local extraId = assert(heating.install(x, y, z, 10))
    assert(waitForHeater(extraId).zone == bay and bay.power == 40)
    local hallStart = hall.temperature
    step(200, 240000)
    draw()
    assert(hall.temperature > hallStart and hall.output > 0 and #hud == 0 and #lines == 0,
        "the dedicated host must simulate a separately heated bay without a local overlay")
    roots[111].v = 14
    heating.updateVehicle(inside)
    assert(s.heatedRoom == hall and ADS_Thermal.getEnvironmentTemperature(inside) == hall.temperature)
    -- Only the bay with an exterior opening pays its direct loss. The
    -- adjacent bay exchanges heat through the passage when it opens.
    local function settleGate(gate, time)
        gate.time = time
        step(200, 0)
        for i = 1, 200 do
            step(16, 0)
            if hallHeater.site.status == "open" or hallHeater.site.status == "closed" then return end
        end
        error("server gate did not settle")
    end
    step(200, 3 * 3600000)
    local closedBayLoss, closedHallLoss = bay.loss, hall.loss
    settleGate(porchGate, 1)
    step(200, 100000)
    assert(hall.ventilated and hall.output > 0 and not bay.ventilated and bay.output > 0)
    assert(hall.loss > closedHallLoss and bay.loss == closedBayLoss)
    settleGate(bayGate, 1)
    step(200, 100000)
    assert(bay.ventilated and bay.output > 0 and hall.output > 0 and bay.loss == closedBayLoss,
        "an exterior opening in the adjacent bay must not cancel heat or double-count losses")
    settleGate(porchGate, 0)
    step(200, 100000)
    assert(not bay.ventilated and not hall.ventilated and bay.output > 0 and hall.output > 0)
    assert(hallHeater.zone == hall and bayHeater.zone == bay and #hallHeater.site.heat.zones == 2,
        "joining separately heated rooms must neither duplicate nor reset their thermal nodes")
    settleGate(bayGate, 0)
    heating.remove(extraId)
    assert(not heating.getHeater(extraId) and bay.power == 30 and hall.power == 45)
    g_isDedicatedServer, g_localPlayer = false, player
    g_currentMission.missionDynamicInfo.isMultiplayer = false
    cmd("remove 1")
    assert(not heating.getHeater(1) and bay.power == 0 and hall.power == 45)

    local residual = hall.temperature
    heating.remove(hallId)
    step(200, 60000)
    assert(heating.active and hall.temperature < residual and hall.temperature > temperature and s.heatedRoom == hall)
    step(200, 24 * 3600000)
    assert(not heating.active and not s.heatedRoom, "release the cooled building and any parked assignments")
    x, y, z = world(8, 0, 2)
    local lastId = assert(heating.install(x, y, z, 30))
    waitForHeater(lastId)
    roots[111].v = 2
    heating.updateVehicle(inside)
    assert(s.heatedRoom)
    listener:deleteMap()
    heating.updateVehicle(inside)
    assert(not heating.getHeater(lastId) and not s.heatedRoom)
    assert(ADS_Thermal.getEnvironmentTemperature(inside) == temperature)

    -- Actual placeable lifecycle feeding the same rotated shed and solver.
    do
        PlaceableSystem = {addPlaceable = function() end, removePlaceable = function() end}
        Utils = {appendedFunction = function(original, callback)
            return function(...) original(...) callback(...) end
        end}
        dofile("scripts/items/ADS_WallHeater.lua")
        local wall = ADS_WallHeater
        local oldTerrain = getTerrainHeightAtWorldPos
        getTerrainHeightAtWorldPos = function() return 10 end
        PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 4}
        g_currentMission.isMissionStarted = true
        local xml = {}
        function xml:setValue(k,v) self[k]=v end
        function xml:getValue(k,default) if self[k] ~= nil then return self[k] end return default end
        local function appliance(node, v, power, key, portable, farmId)
            roots[node] = {u=8, v=v}
            local p = {isServer=true, rootNode=node, xmlFile=xml, getNextDirtyFlag=function() return 1 end,
                raiseDirtyFlags=function() end, getOwnerFarmId=function() return farmId end}
            xml["placeable.roomHeater#powerKW"] = power
            if portable then wall.init(p, "placeable.roomHeater", true) else wall.onLoad(p) end
            if key then wall.loadFromXMLFile(p,xml,key,false) end
            wall.onFinalizePlacement(p)
            return p
        end
        local function settle(p)
            for i = 1, 420 do
                step(16, 0)
                local source = p.adsWallHeater.source
                if source and source.zone and source.site.status == "closed" and not source.site.savedBays then return source end
            end
            error("wall heater did not settle")
        end
        do
            -- A continuously moving lift must not block initial discovery,
            -- hide a door that started open, or pause a later heat interval.
            anim.time = 1
            local unit = appliance(138, 0, 15)
            wall.setEnabled(unit, true)
            local function tick(gameMs)
                light.time = (light.time + 0.07) % 1
                step(200, gameMs or 0)
                return unit.adsWallHeater.source.site
            end
            local function awaitGate(status)
                for i = 1, 260 do
                    local site = tick()
                    if site.status == status then return site end
                end
                error("lift blocked the gate scan: " .. status)
            end
            local site = awaitGate("open")
            local state = unit.adsWallHeater
            local zone = state.source.zone
            assert(zone.ventilated)
            local revision, rays = state.snapshot.revision, calls
            assert(heating.getStorageTemperature(zone.x, zone.y + 1, zone.z) == zone.temperature)
            assert(heating.getStorageTemperature(zone.x, zone.y + 50, zone.z) == nil)
            assert(heating.getStorageTemperature(zone.x + 500, zone.y + 1, zone.z) == nil)
            assert(calls == rays, "a battery lookup must not cast rays")
            for i = 1, 30 do step(200, 0) end
            assert(calls > rays and not site.checkIndex and site.status == "open")
            assert(state.snapshot.revision == revision, "checking unchanged gaps must not republish the layout")
            anim.time = 0
            awaitGate("closed")
            assert(not zone.ventilated and state.source.zone == zone)
            revision, rays = state.snapshot.revision, calls
            local start = zone.temperature
            for i = 1, 100 do
                tick(20000)
                assert(site.status == "closed" and zone.output > 0 and state.working)
            end
            assert(zone.temperature > start and calls == rays and state.snapshot.revision == revision,
                "unrelated motion must not interrupt heating or trigger periodic scans")
            anim.time = 0.5
            assert(tick().status == "moving", "a confirmed gate still invalidates the room immediately")
            anim.time = 1
            awaitGate("open")
            assert(zone.ventilated)
            anim.time = 0
            awaitGate("closed")
            wall.onDelete(unit)
            listener:deleteMap()
        end
        do
            -- Demolish the shed, leave the unit in the open, then rebuild.
            local unit = appliance(136, 0, 15)
            local state, cast = unit.adsWallHeater, raycastAll
            assert(wall.setEnabled(unit, true))
            settle(unit)
            roots[1], roots[2] = {u=0, v=0}, {u=500, v=0}
            shed.isDeleting = true
            PlaceableSystem:removePlaceable(shed)
            raycastAll = function() calls = calls + 1 end
            for i = 1, 60 do step(16, 0) end
            assert(state.enabled and state.working and state.roomIssue == "ads_roomHeater_noRoom")
            assert(not state.source and state.output == 0 and wall.getLoadKW(unit) == 15)
            local before = calls
            PlaceableSystem:addPlaceable({rootNode=2})
            PlaceableSystem:removePlaceable({rootNode=1, propertyState=PlaceablePropertyState.CONSTRUCTION_PREVIEW})
            for i = 1, 60 do step(1000, 1000) end
            assert(calls == before and not heating.active, "idle time and distant buildings must not cause scans")
            wall.setEnabled(unit, false)
            assert(not state.working and not state.roomIssue and wall.getLoadKW(unit) == 0)
            wall.setEnabled(unit, true)
            for i = 1, 60 do step(16, 0) end
            assert(calls > before and state.working and state.roomIssue)
            shed.isDeleting, raycastAll = nil, cast
            PlaceableSystem:addPlaceable(shed)
            assert(wall.hasPendingConnections() and not state.source, "placement only queues the search")
            local installed = settle(unit)
            step(1000, 60000)
            assert(not state.roomIssue and state.working and installed.zone.output > 0)
            -- Apply mid-interval. The pending half hour belongs to the old
            -- setting and the following half hour to the new one.
            local zone = installed.zone
            wall.setEnabled(unit, false)
            local start, loss, rays = zone.temperature, zone.loss, calls
            assert(start > temperature and loss == zone.capacity / cfg.HEAT.COOLING_HOURS)
            clock.dayTime = clock.dayTime + 1800000
            cfg.HEAT.LOSS_PERCENT = 200
            ADS_Config.notifyConfigValuesChanged()
            local middle = temperature + (start - temperature) * math.exp(-0.5 * loss / zone.capacity)
            assert(math.abs(zone.temperature - middle) < 1e-8 and zone.loss == 2 * loss)
            step(200, 1800000)
            local finish = temperature + (middle - temperature) * math.exp(-loss / zone.capacity)
            assert(math.abs(zone.temperature - finish) < 1e-8 and state.snapshot.zones[1].loss == 2 * loss)
            cfg.HEAT.LOSS_PERCENT = 100
            ADS_Config.notifyConfigValuesChanged()
            assert(zone.loss == loss and calls == rays, "changing loss reuses the measured room")
            wall.onDelete(unit)
            roots[1], roots[2] = nil, nil
            listener:deleteMap()
        end
        do
            -- The first heater already seeded a closed wing. A second
            -- heater in the measured hall joins while that scan is pending.
            local function saved(key, index, v, air)
                local path = string.format("%s.bay(%d)", key, index)
                xml[path.."#x"], xml[path.."#y"], xml[path.."#z"] = world(8, 0, v)
                xml[path.."#temperature"] = air
            end
            saved("wing", 0, 14, 7)
            saved("hall", 0, 2, 16)
            saved("hall", 1, 14.001, -4) -- rounded duplicate of the seeded wing
            local first = appliance(141, 0, 3, "wing")
            local site
            for i = 1, 200 do
                step(16, 0)
                local source = first.adsWallHeater.source
                site = source and source.site
                if site and site.savedBays and site.savedBays[1].seeded then break end
            end
            assert(site and site.savedBays and site.savedBays[1].seeded and site.status == "scanning")
            local seed = site.savedBays[1]
            local second = appliance(142, 0, 15, "hall")
            step(16, 0)
            assert(second.adsWallHeater.source.site == site)
            assert(#site.savedBays == 1 and site.savedBays[1] == seed and not second.adsWallHeater.savedBays)
            wall.saveToXMLFile(first, xml, "midScan")
            assert(xml["midScan.bay(0)#temperature"] == 16 and xml["midScan.bay(1)#temperature"] == 7
                and not xml["midScan.bay(2)#temperature"], "save one reading per room during restoration")
            local hall = settle(second).zone
            local _, wing = heating.findSite(world(8, 0, 14))
            assert(wing and wing.zone.temperature == 7, "second heater lost the pending wing temperature")
            assert(hall.temperature == 16 and hall.loadedAir == 16)
            wall.onDelete(first)
            wall.onDelete(second)
            listener:deleteMap()

            local reloaded = appliance(141, 0, 3, "midScan")
            local a = settle(reloaded)
            local _, b = heating.findSite(world(8, 0, 14))
            assert(a.zone.temperature == 16 and b.zone.temperature == 7)
            step(1000, 60000)
            local ta, tb = a.zone.temperature, b.zone.temperature
            assert(ta ~= 16 and tb ~= 7)
            saved("late", 0, 3, -2)
            saved("late", 1, 15, -3)
            local late = appliance(142, 0, 15, "late")
            settle(late)
            assert(a.zone.temperature == ta and b.zone.temperature == tb,
                "late records in the same measured rooms must not rewind the simulation")
            -- More distinct anchors than the building can hold. The two
            -- measured zones and all pending records share one save limit.
            for i = 0, cfg.MAX_ROOMS - 1 do saved("overflow", i, 40 + i, i) end
            local extra = appliance(143, 0, 3, "overflow")
            wall.update(16) -- inspect the merge before the scanner rejects the first out-of-bounds point
            assert(#a.site.savedBays == cfg.MAX_ROOMS - 2)
            wall.saveToXMLFile(reloaded, xml, "bounded")
            assert(xml["bounded.bay(" .. (cfg.MAX_ROOMS - 1) .. ")#temperature"] ~= nil
                and xml["bounded.bay(" .. cfg.MAX_ROOMS .. ")#temperature"] == nil)
            wall.onDelete(extra)
            wall.onDelete(late)
            wall.onDelete(reloaded)
            listener:deleteMap()
        end
        local small = appliance(131, 0, 3)
        assert(not heating.active and wall.setEnabled(small,true))
        local a = settle(small)
        feetU, feetV = 8, 2
        cmd()
        draw()
        assert(contains(hud, "ads_room_heating") and contains(hud, "ads_room_limit") and contains(hud, "ads_room_hour"))
        assert(math.abs(a.zone.afterHour - (temperature + (3/a.zone.loss)*(1-math.exp(-a.zone.loss/a.zone.capacity)))) < 1e-8)
        assert(math.abs(a.zone.rate - 3/a.zone.capacity) < 1e-8)
        assert(math.abs(a.zone.limit - (temperature + 3/a.zone.loss)) < 1e-8 and a.zone.limit < 15)
        assert(not heating.setPower(a.id, 100) and not heating.remove(a.id), "console cannot override a real switch")
        local large = appliance(132, 13, 60)
        local maxRooms = cfg.MAX_ROOMS
        cfg.MAX_ROOMS = 1
        wall.setEnabled(large, true)
        step(16, 0)
        assert(large.adsWallHeater.roomIssue == "ads_roomHeater_roomLimit" and large.adsWallHeater.working)
        assert(wall.getLoadKW(large) == 60 and not large.adsWallHeater.source and a.zone.power == 3)
        wall.setEnabled(large, false)
        cfg.MAX_ROOMS = maxRooms
        assert(wall.setEnabled(large,true))
        local b = settle(large)
        assert(not large.adsWallHeater.roomIssue)
        assert(a.site==b.site and a.zone~=b.zone)
        step(1000, 1800000)
        draw()
        assert(a.zone.limit < 15 and b.zone.limit == 15 and small.adsWallHeater.working)
        bayGate.time = 1
        step(200, 0)
        waitFor("closed")
        local link = assert(a.site.heat.links[1])
        do
            local ka, kb, passage, rays = a.zone.loss, b.zone.loss, link.k, calls
            local ta, tb = a.zone.temperature, b.zone.temperature
            cfg.HEAT.LOSS_PERCENT = 50
            ADS_Config.notifyConfigValuesChanged()
            step(16, 0)
            draw()
            assert(a.zone.loss == ka / 2 and b.zone.loss == kb / 2 and link.k == passage)
            assert(ta == a.zone.temperature and tb == b.zone.temperature and calls == rays)
            assert(small.adsWallHeater.snapshot.zones[1].loss == ka / 2)
            local revision = small.adsWallHeater.snapshot.revision
            ADS_Config.notifyConfigValuesChanged()
            step(16, 0)
            assert(small.adsWallHeater.snapshot.revision == revision, "unrelated settings keep the layout")
            cfg.HEAT.LOSS_PERCENT = 100
            ADS_Config.notifyConfigValuesChanged()
            step(16, 0)
            draw()
            assert(a.zone.loss == ka and b.zone.loss == kb and link.k == passage)
        end
        local expected = (temperature*a.zone.loss + 3 + link.k*15)/(a.zone.loss + link.k)
        assert(math.abs(a.zone.limit - expected) < 1e-7 and b.zone.limit == 15, "coupled steady state with one thermostat")
        local predicted = a.zone.rate
        local oldT = a.zone.temperature
        step(200, 1000)
        assert(math.abs((a.zone.temperature-oldT)*3600 - predicted) < 0.1, "instantaneous rate in game hours")
        -- Both machines are below setpoint. Opening the exterior gate in
        -- the second bay must not interrupt either fan during the rescan.
        local function checkFans()
            assert(small.adsWallHeater.working and large.adsWallHeater.working, "gate motion stopped a blower")
        end
        checkFans()
        porchGate.time = 1
        step(200, 0)
        assert(a.site.status == "moving")
        checkFans()
        waitFor("open")
        checkFans()
        local beforeOpen = a.zone.temperature * a.zone.capacity + b.zone.temperature * b.zone.capacity
        step(1000, 120000)
        checkFans()
        assert(a.zone.ventilated and b.zone.ventilated and a.zone.output > 0 and b.zone.output > 0)
        assert(not small.adsWallHeater.roomIssue and not large.adsWallHeater.roomIssue)
        assert(small.adsWallHeater.output == a.zone.output and large.adsWallHeater.output == b.zone.output)
        local gain = a.zone.temperature * a.zone.capacity + b.zone.temperature * b.zone.capacity - beforeOpen
        assert(gain > 0 and gain < (a.zone.output + b.zone.output) * 120 / 3600,
            "the cold rooms retain only part of the heat supplied through an open gate")
        porchGate.time = 0
        step(200, 0)
        checkFans()
        waitFor("closed")
        checkFans()
        step(1000, 1000)
        assert(a.zone.output > 0 and b.zone.output > 0 and not a.zone.ventilated and not b.zone.ventilated)
        bayGate.time = 0
        step(200, 0)
        waitFor("closed")
        assert(wall.setEnabled(large,false))
        step(1000, 120000)
        draw()
        assert(contains(hud, "ads_room_cooling") and math.abs(b.zone.limit - temperature) < 1e-8)
        local ta, tb = a.zone.temperature, b.zone.temperature
        wall.saveToXMLFile(small,xml,"w03")
        wall.saveToXMLFile(large,xml,"w60")
        assert(xml["w03.bay(1)#temperature"] and not xml["w60.bay(0)#temperature"])
        wall.onDelete(small)
        wall.onDelete(large)
        listener:deleteMap()
        -- Nearby meter, restored sockets and room scan can all start before
        -- the first distributed pass. Keep the vehicle clocks independent.
        do
            local unit = appliance(131, 0, 3, "w03")
            local oldTime = g_time
            g_time = 100
            dofile("scripts/core/ADS_Electricity.lua")
            dofile("scripts/items/ADS_PowerOutlet.lua")
            local grid = ADS_Electricity
            grid.startMission()
            unit.getOwnerFarmId = function() return 1 end
            assert(grid.connect(unit))
            ADS_VehicleProfile = {hasEngineBlockHeater = function() return true end}
            AdvancedDamageSystem.flushInactiveSimulation = function() end
            ADS_ServicePoints.getHeaterSocketOffset = ADS_ServicePoints.getEngineOffset
            local vehicles = {}
            g_currentMission.vehicleSystem.getVehicleByUniqueId = function(_, id) return vehicles[id] end
            local function plugged(node, u, farm)
                local vehicle, spec = thermalTractor(node, u, 2)
                vehicles[node] = vehicle
                vehicle.getIsADSExcluded = function() return false end
                vehicle.getLastSpeed = function() return 0 end
                spec.rawEngineTemperature, spec.engineTemperature = 40, 40
                ADS_Thermal.resetParkedClock(vehicle)
                local socket = {isServer = true, rootNode = node, getOwnerFarmId = function() return farm end,
                    raiseDirtyFlags = function() end, adsPowerOutlet = {node = node, savedVehicleId = node}}
                ADS_PowerOutlet.onFinalizePlacement(socket)
                assert(ADS_Thermal.getEngineBlockHeaterSource(vehicle) == socket)
                return vehicle, spec
            end
            local first, s1 = plugged(156, 8, 2)
            local second, s2 = plugged(157, 8, 2)
            local distant = plugged(158, 200, 3)
            heating.updateVehicle(second)
            s2.adsUpdateSchedule = {slow = false}
            assert(not s1.pendingRoomLoad and s2.pendingRoomLoad)
            local start = s1.parkedThermalMs
            clock.dayTime = clock.dayTime + 16
            local reading = grid.getFarmReading(2)
            assert(reading.kw == 0 and reading.kWh == 0 and s1.pendingRoomLoad and s2.pendingRoomLoad)
            assert(s1.parkedThermalMs == start and s2.parkedThermalMs == start)
            assert(grid.getFarmReading(3).kWh > 0, "an unrelated outdoor tractor must not wait")
            local zone = settle(unit).zone
            heating.updateVehicle(first)
            heating.updateVehicle(second)
            assert(s1.heatedRoom == zone and s2.heatedRoom == zone)
            local hold = ADS_Config.ENGINE_BLOCK_HEATER.HOLD_W_PER_DEGREE / 1000
            local expected = 2 * (40 - ta) * hold * 16 / 3600000
            assert(math.abs(grid.getReadings()[2].kWh - expected) < 1e-14, "catch up once in the saved air")

            -- Force an interleaved connection order independently of Lua's hash seed.
            local originalPairs = pairs
            local order = {first, unit, second, distant}
            pairs = function(t)
                if not (t[first] and t[unit] and t[second] and t[distant]) then return originalPairs(t) end
                local i = 0
                return function()
                    i = i + 1
                    local consumer = order[i]
                    return consumer, t[consumer]
                end
            end
            clock.dayTime = clock.dayTime + 16
            local sampled = grid.getReadings()[2]
            pairs = originalPairs
            assert(zone.temperature ~= ta and s1.parkedAir == zone.temperature and s2.parkedAir == zone.temperature)
            assert(s1.rawTransmissionTemperature == s2.rawTransmissionTemperature)
            expected = expected + 2 * (40 - (ta + zone.temperature) / 2) * hold * 16 / 3600000
            assert(math.abs(sampled.kWh - expected) < 1e-14)
            grid.prepareSave()
            assert(grid.getReadings()[2].kWh == sampled.kWh, "saving and rereading at the same time must not replay heat")
            wall.onDelete(unit)
            listener:deleteMap()
            g_currentMission.vehicleSystem.getVehicleByUniqueId = nil
            ADS_ServicePoints.getHeaterSocketOffset, AdvancedDamageSystem.flushInactiveSimulation = nil, nil
            ADS_PowerOutlet, ADS_VehicleProfile, ADS_Electricity, g_time = nil, nil, nil, oldTime
        end
        large = appliance(132,13,60,"w60")
        small = appliance(131,0,3,"w03")
        -- The original room air only becomes available after fitting the
        -- building. Use real parked steps while both saved bays are pending.
        do
            local oldTime = g_time
            g_time = 100
            local function parked(node, u, v)
                local vehicle, spec = thermalTractor(node, u, v)
                vehicle.getMotor = function() return vehicle.spec_motorized end
                vehicle.getMotorLoadPercentage = function() return 0 end
                vehicle.getMotorRpmPercentage = function() return 0 end
                vehicle.updateEngineThermalModel = function() end
                vehicle.updateTransmissionThermalModel = function() end
                ADS_Thermal.resetParkedClock(vehicle)
                heating.updateVehicle(vehicle)
                spec.adsUpdateSchedule = {slow = false}
                return vehicle, spec
            end
            local parkedA, sa = parked(151, 8, 2)
            local parkedB, sb = parked(152, 8, 14)
            local porch, sp = parked(153, 39, 2)
            local moved, sm = parked(154, 8, 2)
            local timedOut, st = parked(155, 8, 2)
            assert(sa.pendingRoomLoad and sb.pendingRoomLoad, "wait even before a saved appliance connects")
            st.pendingRoomLoad.deadline = g_time
            heating.updateVehicle(timedOut)
            assert(not st.pendingRoomLoad, "a stalled scan cannot suspend passive exchange indefinitely")
            step(16, 1800000)
            roots[154].v = -20
            for _, machine in ipairs({parkedA, parkedB, porch, moved}) do
                heating.updateVehicle(machine)
                ADS_Thermal.updateThermalSystems(machine, 2000, true)
            end
            assert(sa.rawEngineTemperature == 28.3 and sb.rawEngineTemperature == 28.3)
            ADS_Thermal.settleParkedFuel(parkedA, temperature)
            assert(sa.fuelState.temperature == 28.3, "pending fuel cannot cool in unconfirmed outdoor air")
            assert(not sm.pendingRoomLoad and sm.rawEngineTemperature < 28.3, "moving away releases the hold")
            step(16, 1800000)
            a = settle(small)
            local function verify(machine, spec, air)
                heating.updateVehicle(machine)
                ADS_Thermal.flushParked(machine)
                local expected = ADS_Thermal.exchangeParked(28.3, air, air, 3600, spec.parkedTimeConstants.engine)
                assert(not spec.pendingRoomLoad and math.abs(spec.rawEngineTemperature - expected) < 1e-6,
                    "the full wait belongs to the confirmed air once")
            end
            verify(parkedA, sa, ta)
            verify(parkedB, sb, tb)
            verify(porch, sp, temperature)
            verify(moved, sm, temperature)
            assert(sa.heatedRoom ~= sb.heatedRoom and not sp.heatedRoom and not sm.heatedRoom)
            g_time = oldTime
        end
        local hx,hy,hz = world(8,0,14)
        local _, restored = heating.findSite(hx,hy,hz)
        assert(a.zone.temperature == ta and restored.zone.temperature == tb and restored.zone.power == 0,
            "recover the separated unheated bay and its temperature even with no active source there")
        assert(wall.setEnabled(large,true))
        b = settle(large)
        assert(b.zone==restored.zone and b.zone.power==60 and #a.site.heat.zones==2)
        -- A remote scan begins in bay two. Delay the first response until
        -- the next poll. No more replies are needed for the local clock.
        local server = g_server
        g_server, g_client, heating.active, feetV = nil, {}, false, 14
        local remote = small.adsWallHeater.snapshot
        remote.seconds, remote.lastGameMs = 0, ADS_RoomProbe.gameTimeMs()
        local queries = {}
        ADS_RoomDiagnosticEvent = {request = function(probe, id)
            assert(ADS_RoomProbe.getRemoteView(id) == probe)
            queries[#queries + 1] = id
            if #queries == 1 then
                assert(not probe.remoteHeat and heating.findSite(probe.x, probe.y, probe.z) == a.site)
            elseif #queries == 2 then
                assert(ADS_RoomProbe.getRemoteView(queries[1]) == probe)
                ADS_RoomProbe.applyRemote(probe, queries[1], remote)
                assert(not ADS_RoomProbe.getRemoteView(queries[1]))
            end
        end}
        cmd()
        for i = 1, 200 do step(16, 0) end
        assert(#queries >= 2 and #queries <= 4)
        step(200, 5000)
        draw()
        assert(contains(hud, "00:00:05") and contains(hud, "#2") and contains(hud, "ads_room_limit"))
        info()
        assert(contains(reports, "Heater demand: 63.00 / 63 kW"))
        cmd("off")
        local count = #queries
        step(cfg.HEAT.SYNC_MS, 0)
        assert(#queries == count and not ADS_RoomProbe.getRemoteView(queries[count]))
        cmd("heater")
        for i = 1, 200 do step(16, 0) end
        assert(#queries == count, "virtual heat must not poll the server")
        cmd()
        for i = 1, 200 do step(16, 0) end
        assert(#queries > count and not ADS_RoomProbe.getRemoteView(queries[count]), "ignore replies for a previous scan")
        cmd("off")
        g_server, g_client, heating.active, ADS_RoomDiagnosticEvent = server, nil, true, nil
        wall.onDelete(large)
        wall.onDelete(small)
        listener:deleteMap()

        do
            -- The same heater can maintain its target through a narrow gap
            -- but reaches a lower equilibrium with the gate fully open.
            local unit = appliance(137, 0, 60)
            wall.setEnabled(unit, true)
            local source = settle(unit)
            local zone = source.zone
            local closedLoss = zone.loss
            feetU, feetV = 8, 2
            cmd()
            local function openGate(fraction)
                anim.time = fraction
                step(200, 0)
                for i = 1, 200 do
                    step(16, 0)
                    if source.site.status == "open" then break end
                end
                assert(source.site.status == "open" and zone.ventilated)
                draw()
                assert(contains(hud, "ads_room_open · ") and zone.demand == 60)
                assert(math.abs(zone.loss - closedLoss - zone.exposed * cfg.HEAT.EXTERIOR_KW_PER_M2_K) < 1e-8)
                local prediction = zone.afterHour
                step(1000, 3600000)
                assert(math.abs(zone.temperature - prediction) < 1e-7, "open-room forecast must match the next hour")
                local _, mean = wall.getLoadKW(unit, 1)
                assert(math.abs(mean - zone.output) < 1e-7 and math.abs(mean - unit.adsWallHeater.output) < 1e-7)
                return mean
            end
            local partial = openGate(0.15)
            local gapLoss = zone.loss
            assert(gapLoss > closedLoss and zone.limit == 15 and zone.temperature >= 14 and zone.temperature <= 15)
            assert(partial > 0 and partial < 60, "the thermostat must cycle through a narrow opening")
            anim.time = 0
            step(200, 0)
            settle(unit)
            assert(zone.loss == closedLoss and not zone.ventilated)
            local warm = zone.temperature
            assert(wall.setTarget(unit, 20))
            local full = openGate(1)
            local limit = temperature + 60 / zone.loss
            assert(zone.loss > gapLoss and full == 60 and math.abs(zone.limit - limit) < 1e-7)
            assert(zone.temperature < warm and zone.temperature > temperature)
            local owner, info = {}, {}
            assert(wall.setExternalControl(unit, owner, true, 18))
            assert(wall.getHeaterInfo(unit, info) == info and info.room == zone and info.external)
            assert(info.targetC == 18 and unit.adsWallHeater.source.stage.target == 18)
            local air, room, pending = wall.getRoomTemperature(zone.x, zone.y + 1, zone.z)
            assert(room == zone and air == zone.temperature and not pending)
            assert(wall.setExternalControl(unit, owner, true, 19))
            assert(unit.adsWallHeater.source.stage.target == 19, "retarget a live stage at constant power")
            assert(wall.releaseExternalControl(unit, owner))
            assert(not wall.getHeaterInfo(unit, info).external and info.targetC == 20 and not info.enabled)
            anim.time = 0
            cmd("off")
            wall.onDelete(unit)
            listener:deleteMap()
        end
        do
            local function measureCycle(hours, steps, observe)
                local start = ADS_RoomProbe.gameTimeMs()
                local stage = {target = 15, power = 15, output = 0, on = true}
                local zone = {id = 1, temperature = 14.5, loss = 0.5, capacity = 2, stages = {stage}}
                local readings = {}
                local heat = {outside = 0, speed = 1, seconds = 0, lastGameMs = start, zones = {zone}, links = {}}
                if observe then heat.thermometerZones = {[zone] = readings} end
                local site = {heat = heat, status = "closed"}
                for _ = 1, steps do
                    step(0, hours * 3600000 / steps)
                    ADS_RoomProbe.flushHeat(site)
                end
                return zone.temperature, stage.runHours, readings.minimum, readings.maximum
            end
            local partial, _, partialMin, partialMax = measureCycle(1 / 60, 1, true)
            assert(partialMin == 14.5 and partialMax == partial and partialMax < 15,
                "the thermometer only records cutoffs that the air reaches")
            for _, interval in ipairs({{1, 3600}, {24, 2880}}) do
                local hours, steps = interval[1], interval[2]
                local final, runHours, minimum, maximum = measureCycle(hours, 1, true)
                local fineFinal, fineRunHours, fineMin, fineMax = measureCycle(hours, steps, true)
                local plainFinal, plainRunHours = measureCycle(hours, 1, false)
                assert(minimum == 14 and maximum == 15 and fineMin == minimum and fineMax == maximum,
                    "retain exact thermostat limits through intermediate and skipped cycles")
                assert(math.abs(final - fineFinal) < 1e-8 and math.abs(runHours - fineRunHours) < 1e-8
                    and final == plainFinal and runHours == plainRunHours,
                    "observing the thermostat does not change room temperature or heater runtime")
            end
        end
        -- A wall unit and a portable in the same bay have separate dials.
        -- Compare one whole day of sleep to 30-second game-time steps.
        local function checkCycles()
            local fixed = appliance(133, 0, 3)
            assert(wall.setTarget(fixed, 5) and wall.setMode(fixed, 2) and wall.setEnabled(fixed, true))
            local base = settle(fixed)
            local mobile = appliance(134, 2, 60)
            local state = mobile.adsWallHeater
            state.portable, state.outlet, state.enabled = true, 134, true
            assert(wall.setTarget(mobile, 20))
            wall.setSupply(mobile, true, false)
            local unit = settle(mobile)
            local room = unit.zone
            assert(room == base.zone and room.power == 61.5 and #room.stages == 2)
            assert(heating.findSite(unit.x, unit.y, unit.z, room.height + 30) == nil,
                "a portable on the roof cannot heat the room below")
            feetV = 2
            cmd()
            draw()
            assert(room.limit == 20 and room.demand == 61.5 and room.afterHour <= 20)
            cmd("off")
            local start = room.temperature
            step(1000, 86400000)
            local slept = room.temperature
            assert(slept >= 19 and slept <= 20 and not fixed.adsWallHeater.working)
            local _, mean = wall.getLoadKW(mobile, 24)
            assert(mean > 0 and mean < 60 and math.abs(mean - unit.stage.output) < 1e-8)
            room.temperature = start
            for i = 1, 2880 do step(250, 30000) end
            local _, steppedMean = wall.getLoadKW(mobile, 24)
            assert(math.abs(slept - room.temperature) < 1e-7 and math.abs(mean - steppedMean) < 1e-7,
                "thermostat timing and electrical energy must be independent of clock speed")
            local published = fixed.adsWallHeater.snapshot
            assert(wall.setMode(mobile, 1) and state.working and room.power == 1.5)
            assert(#room.stages == 1 and #published.zones[1].stages == 2 and published.zones[1].power == 61.5,
                "changing a second appliance must not mutate the carrier's pending network layout")
            step(1000, 60000)
            assert(fixed.adsWallHeater.snapshot.revision ~= published.revision
                and #fixed.adsWallHeater.snapshot.zones[1].stages == 1)
            assert(room.temperature < slept and room.output == 0, "fan alone does not heat")
            wall.onDelete(fixed)
            wall.setSupply(mobile, false, true)
            wall.onDelete(mobile)
            local old = room.temperature
            local data
            g_currentMission.missionInfo = {savegameDirectory = "test"}
            function createXMLFile() data = {} return data end
            function setXMLFloat(file, key, value) file[key] = value end
            function saveXMLFile() end
            function delete() end
            function fileExists() return data ~= nil end
            function loadXMLFile() return data end
            function getXMLFloat(file, key) return file[key] end
            function hasXMLProperty(file, key) return file[key .. ".bay(0)#x"] ~= nil end
            heating.saveResidual()
            listener:deleteMap()
            heating.loadResidual()
            for i = 1, 150 do step(16, 0) end
            local _, previous = heating.findSite(unit.x, unit.y, unit.z)
            assert(previous and previous.zone.temperature == old and previous.zone.power == 0,
                "residual heat after moving survives a save without following the appliance")
            step(250, 24 * 3600000)
            heating.saveResidual()
            assert(not next(data), "cooled rooms leave no stale save records")
            listener:deleteMap()
        end
        checkCycles()
        do
            local energy, loads, fixedConnections = {}, {}, {}
            local ownerEnergy
            ADS_Electricity = {
                connect = function(unit, outlet)
                    assert(outlet == nil and not fixedConnections[unit])
                    fixedConnections[unit] = true
                end,
                disconnect = function(unit)
                    assert(fixedConnections[unit])
                    fixedConnections[unit] = nil
                end,
                setLoad = function(unit, kw) loads[unit] = kw end,
                addEnergy = function(unit, kWh)
                    assert(loads[unit] == 0, "staged and constant loads must not overlap")
                    energy[unit] = (energy[unit] or 0) + kWh
                end,
                ownerChanged = function(unit) ownerEnergy = energy[unit] end
            }
            local fixed = appliance(133, 0, 15)
            local mobile = appliance(134, 2, 60, nil, true)
            assert(fixedConnections[fixed] and not fixedConnections[mobile])
            wall.activate(fixed)
            assert(wall.setMode(fixed, 2) and wall.setEnabled(fixed, true))
            local base = settle(fixed)
            mobile.adsWallHeater.enabled = true
            wall.setSupply(mobile, true, false)
            assert(loads[mobile] == 60, "the portable uses outdoor air while awaiting a room")
            local unit = settle(mobile)
            assert(base.stage == unit.stage and loads[mobile] == 0)
            cmd("show " .. base.id)
            draw()
            assert(not next(energy), "the one-hour forecast must not bill any usage")
            step(1000, 86400000)
            local fixedEnergy, mobileEnergy = energy[fixed], energy[mobile]
            assert(fixedEnergy > 0 and fixedEnergy < 24 * 7.5 and math.abs(fixedEnergy * 8 - mobileEnergy) < 1e-8)
            assert(unit.meterHours == 0, "the energy ledger must not advance the generator cursor")
            local _, mean = wall.getLoadKW(mobile, 24)
            assert(math.abs(mean * 24 - mobileEnergy) < 1e-8 and energy[mobile] == mobileEnergy)
            assert(wall.setMode(mobile, 1) and loads[mobile] == cfg.HEAT.FAN_KW[60])
            step(1000, 1800000)
            assert(energy[mobile] == mobileEnergy, "fan operation only draws its constant load")
            assert(wall.setMode(mobile, 3) and loads[mobile] == 0)
            unit.zone.temperature = temperature
            clock.dayTime = clock.dayTime + 60000
            local beforeOwnerChange = energy[fixed]
            wall.onOwnerChanged(fixed)
            assert(ownerEnergy == energy[fixed] and ownerEnergy > beforeOwnerChange)
            assert(energy[mobile] > mobileEnergy and unit.meterHours == 0)
            wall.setSupply(mobile, false, false)
            mobileEnergy = energy[mobile]
            step(1000, 3600000)
            assert(energy[mobile] == mobileEnergy and loads[mobile] == 0)
            wall.onDelete(mobile)
            wall.onDelete(fixed)
            assert(not next(fixedConnections))
            listener:deleteMap()
            ADS_Electricity = nil
        end
        do
            dofile("scripts/core/ADS_FarmGeneration.lua")
            dofile("scripts/core/ADS_Electricity.lua")
            local grid = ADS_Electricity
            local function measureTariffs(intervals, generating)
                grid.reset()
                clock.dayTime = 16 * 3600000
                local stage = {target = 15, power = 15, output = 0, on = true}
                local zone = {id = 1, temperature = temperature, loss = 0.5, capacity = 1, stages = {stage}}
                local source = {stage = stage, power = stage.power, meterHours = 0}
                local owner = {
                    isServer = true, getOwnerFarmId = function() return 1 end,
                    adsWallHeater = {enabled = true, mode = 3, power = stage.power, source = source}
                }
                local heat = {live = true, outside = temperature, speed = 1, seconds = 0,
                    lastGameMs = ADS_RoomProbe.gameTimeMs(), zones = {zone}, links = {}, sources = {source}}
                source.owner, source.site = owner, {heat = heat, status = "closed"}
                assert(grid.connect(owner))
                local unit = {order = 1, liters = 400}
                if generating then
                    local item = {isServer = true, adsWasteOilGenerator = unit, getOwnerFarmId = function() return 1 end}
                    grid.connect(item)
                    grid.setGeneratorRunning(item, unit, true)
                end
                for _, hours in ipairs(intervals) do
                    step(0, hours * 3600000)
                    ADS_RoomProbe.flushHeat(source.site)
                end
                local reading = grid.getReadings()[1]
                assert(source.meterHours == 0 and math.abs(reading.kWh + reading.generatedKWh - stage.runHours * source.power) < 1e-8)
                if generating then
                    assert(math.abs(reading.generatedKWh - stage.runHours * 8) < 1e-8)
                    assert(math.abs(400 - unit.liters - 16 * 0.4 - stage.runHours * 3.2) < 1e-8)
                end
                return reading, zone.temperature
            end

            -- The cold room reaches its target before 21:00. Night usage is
            -- all cycling, including many cycles skipped by the solver.
            local slept, sleptTemperature = measureTariffs({16})
            local stepped, steppedTemperature = measureTariffs({5, 10, 1})
            assert(math.abs(slept.dayKWh - stepped.dayKWh) < 1e-8
                and math.abs(slept.nightKWh - stepped.nightKWh) < 1e-8
                and math.abs(sleptTemperature - steppedTemperature) < 1e-8,
                "the overnight thermostat cycles belong to the tariff in effect when the stage runs")
            assert(slept.dayKWh / 6 > slept.nightKWh / 10, "daytime includes the initial full-power warm-up")
            local own, ownTemp = measureTariffs({16}, true)
            local partial, partialTemp = measureTariffs({5, 10, 1}, true)
            assert(math.abs(own.cost - partial.cost) < 1e-8 and math.abs(own.savedCost - partial.savedCost) < 1e-8)
            assert(math.abs(own.cost + own.savedCost - slept.cost) < 1e-8)
            assert(math.abs(ownTemp - sleptTemperature) < 1e-8 and math.abs(partialTemp - sleptTemperature) < 1e-8)

            local function measureSchedule(intervals, skipUpdate)
                grid.reset()
                local hour = 3600000
                clock.dayTime = 4 * hour
                local fixed = appliance(133, 0, 15, nil, false, 1)
                assert(wall.setTimerEnabled(fixed, true) and wall.setEnabled(fixed, true))
                local source = settle(fixed)
                assert(source.power == 0 and not fixed.adsWallHeater.working, "arm and measure a room before its first start")

                local fan = appliance(134, 2, 60, nil, false, 2)
                assert(wall.setMode(fan, 1) and wall.setTimerEnabled(fan, true) and wall.setEnabled(fan, true))

                local mobile = appliance(135, 2, 15, nil, true)
                local previousCord, previousPortable = ADS_MainsCord, ADS_PortableHeater
                local outlet = {adsPowerOutlet = {generator = {}}}
                ADS_MainsCord = {getOutlet = function() return outlet end}
                ADS_PortableHeater = {refresh = function(unit) wall.setSupply(unit, true, false) end, update = function() end}
                assert(wall.setTimerEnabled(mobile, true) and wall.setEnabled(mobile, true))
                local mobileSource = settle(mobile)
                assert(mobileSource.zone == source.zone)

                for _, hours in ipairs(intervals) do
                    if skipUpdate then clock.dayTime = clock.dayTime + hours * hour
                    else step(1000, hours * hour) end
                end
                local readings = grid.getReadings()
                assert(source.power == 0 and not fixed.adsWallHeater.working and not fan.adsWallHeater.working)
                local heat = readings[1]
                assert(heat.kWh > 0 and heat.kWh <= 45 and heat.nightKWh > 0 and heat.dayKWh > 0)
                assert(math.abs(readings[2].kWh - 3 * cfg.HEAT.FAN_KW[60]) < 1e-8, "the blower runs only from 05:00 to 08:00")
                local demand, mean = wall.getLoadKW(mobile, 5)
                assert(demand == 0 and math.abs(mean * 5 - heat.kWh) < 1e-8,
                    "the generator retains its heater's metered demand after its thermostat stage disappears")
                local final = source.zone.temperature
                wall.onDelete(mobile)
                wall.onDelete(fan)
                wall.onDelete(fixed)
                ADS_MainsCord, ADS_PortableHeater = previousCord, previousPortable
                listener:deleteMap()
                return heat, final
            end

            local sleptHeating, sleptAir = measureSchedule({5}, true)
            local steppedHeating, steppedAir = measureSchedule({1, 2, 1, 1})
            assert(math.abs(sleptHeating.dayKWh - steppedHeating.dayKWh) < 1e-8
                and math.abs(sleptHeating.nightKWh - steppedHeating.nightKWh) < 1e-8
                and math.abs(sleptAir - steppedAir) < 1e-8, "a time jump preserves the timer's heat and power interval")
            ADS_Electricity = nil
        end
        getTerrainHeightAtWorldPos = oldTerrain
    end

    -- An estimated shell can lose an entire wall during a gate rescan.
    -- A parked vehicle must lose the stale room even without moving.
    local masks = shed.spec_indoorAreas
    shed.spec_indoorAreas, sideBay, oneSided = nil, false, true
    x, y, z = world(3, 0, 24)
    local estimatedId = assert(heating.install(x, y, z, 30))
    assert(not heating.install(x, y, z, 40), "do not create a duplicate pending shell")
    local estimated = waitForHeater(estimatedId)
    local zone = estimated.zone
    step(200, 300000)
    heating.updateVehicle(inside)
    assert(s.heatedRoom == zone and zone.output > 0)
    local previousTemp = zone.temperature
    openEnd, anim.time = true, 1
    for i = 1, 100 do step(16, 0) end
    step(200, 300000)
    assert(not estimated.zone and not s.heatedRoom and zone.output == 0 and zone.temperature < previousTemp)
    assert(not heating.install(x, y, z, 40), "an unresolved shell must not be duplicated while open")
    local waiting = {isServer=true, rootNode=135, adsWallHeater={power=3, mode=3, target=15, flag=1},
        raiseDirtyFlags=function() end}
    roots[135] = {u=3, v=23}
    local terrain = getTerrainHeightAtWorldPos
    getTerrainHeightAtWorldPos = function() return 10 end
    ADS_WallHeater.onFinalizePlacement(waiting)
    ADS_WallHeater.setEnabled(waiting,true)
    step(16,0)
    assert(waiting.adsWallHeater.waitingFor == estimated.site and not waiting.adsWallHeater.source)
    assert(waiting.adsWallHeater.working and waiting.adsWallHeater.roomIssue == "ads_roomHeater_noRoom")
    heating.updateVehicle(inside)
    assert(not s.heatedRoom and ADS_Thermal.getEnvironmentTemperature(inside) == temperature)
    openEnd, anim.time = false, 0
    assert(waitForHeater(estimatedId).zone == zone)
    step(16, 0) -- The newly resolved wall unit joins on its own frame.
    heating.updateVehicle(inside)
    step(200, 60000)
    assert(s.heatedRoom == zone and zone.output > 0, "closing the door restores the same heat node")
    assert(waiting.adsWallHeater.source.zone == zone and zone.power == 33, "automatically connect a waiting wall unit")
    assert(not waiting.adsWallHeater.roomIssue)
    openEnd, anim.time = true, 1
    for i = 1, 100 do step(16, 0) end
    local attached = waiting.adsWallHeater
    assert(attached.source and not attached.source.zone and attached.roomIssue == "ads_roomHeater_noRoom")
    assert(attached.working and attached.output == 0 and ADS_WallHeater.getLoadKW(waiting) == 3)
    ADS_WallHeater.setEnabled(waiting, false)
    ADS_WallHeater.setEnabled(waiting, true)
    local beforeRetry = calls
    for i = 1, 100 do step(16, 0) end
    assert(calls > beforeRetry and attached.working and attached.roomIssue)
    openEnd, anim.time = false, 0
    assert(waitForHeater(estimatedId).zone == zone and attached.source.zone == zone and not attached.roomIssue)
    ADS_WallHeater.onDelete(waiting)
    getTerrainHeightAtWorldPos = terrain
    listener:deleteMap()
    local originalCast = raycastAll
    raycastAll = function() end
    local rejectedId = assert(heating.install(x, y, z, 30))
    for i = 1, 20 do step(16, 0) end
    assert(not heating.active and not heating.getHeater(rejectedId), "no fleet polling for an empty field")
    raycastAll, shed.spec_indoorAreas, oneSided = originalCast, masks, false
    g_server = nil
    getWorldTranslation = originalTranslation
    g_currentMission.vehicleSystem, ADS_Thermal, ADS_ServicePoints, project, localToWorld = nil, nil, nil, nil, nil
end
sideBay, feetU, feetV = false, 3, 24

-- Two distinct indoor masks with a fully open shared side. A narrow
-- uncovered strip between identical facing openings is still outdoors.
shed.spec_indoorAreas.areas[2] = {start = 14, width = 15, height = 16}
alley = 0
cmd()
waitFor("closed")
assert(contains(hud, "ads_room_rooms 2") and not contains(lines, "gap"), "full-width passage")
alley = 0.5
cmd()
waitFor("open")
assert(not contains(hud, "ads_room_rooms") and contains(lines, "gap"), "uncovered passage")
alley = nil
shed.spec_indoorAreas = nil
oneSided = true
cmd()
waitFor("closed")
assert(contains(hud, "ads_room_estimated"))
anim.time = 1
waitFor("open")
anim.time = 0
waitFor("closed")
oneSided = false
openEnd = true
cmd()
waitFor("open")
assert(contains(lines, "gap") and contains(lines, "roof"))
openEnd = false
cmd()
step()
shed.isDeleted = true
step()
draw()
assert(#hud == 0 and #lines == 0)
shed.isDeleted = false
cmd()
step()
cmd("off")
local stopped = calls
step()
draw()
assert(#hud == 0 and calls == stopped)
cmd()
listener:deleteMap()
step()
assert(calls == stopped)
g_isDedicatedServer = true
g_localPlayer = nil
cmd()
step()
assert(calls == stopped)
log("ADS room diagnostic passed")

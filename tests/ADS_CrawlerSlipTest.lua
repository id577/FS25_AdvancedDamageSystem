-- Run: python tests/run_tests.py ADS_CrawlerSlipTest.lua
-- Exercise production slip sampling with rigid-body translation and yaw.
local checks = 0
local function near(actual, expected, message, tolerance)
    checks = checks + 1
    assert(math.abs(actual - expected) < (tolerance or 0.0001),
        message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleState.lua")
local sample
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
    if name == nil then break end
    if name == "updateWheelSlip" then sample = value break end
end
assert(sample, "production slip sampler must be part of the server snapshot")
g_currentMission = {time = 0}

-- World velocity at the wheel includes yaw about the component origin.
getVelocityAtLocalPos = function(node, x, y, z)
    if node.anchored then return nil end
    if node.partialVelocity and x > 0 then return 0, nil, 0 end
    local vx, vz = node.lateral + node.yaw * z, node.forward - node.yaw * x
    local c, s = math.cos(node.heading), math.sin(node.heading)
    return c * vx + s * vz, 0, -s * vx + c * vz
end
worldDirectionToLocal = function(node, x, y, z)
    assert(x ~= nil and y ~= nil and z ~= nil, "incomplete velocity passed to worldDirectionToLocal")
    if node.missingProjection then return nil end
    local c, s = math.cos(node.heading), math.sin(node.heading)
    return c * x - s * z, y, s * x + c * z
end
local function wheel(node, x)
    return {node = node, physics = {radius = 0.5, positionX = x, positionY = 0,
        positionZ = 2, driveMode = 1, hasGroundContact = true, steeringAngle = 0,
        netInfo = {slip = 1, xDriveSpeed = 0}}}
end
local function vehicle(mixed)
    local node = {forward = 0, lateral = 0, yaw = 0, heading = 0}
    local left, right = wheel(node, 1), wheel(node, -1)
    local v = {spec_AdvancedDamageSystem = {}, spec_wheels = {wheels = {left, right}},
        spec_crawlers = {crawlers = {{wheels = {{wheel = left}}}, {wheels = {{wheel = right}}}}}}
    if mixed then
        local tire = wheel(node, 0)
        tire.physics.netInfo.slip = 0.6
        table.insert(v.spec_wheels.wheels, tire)
    end
    return v, node, left, right
end
local function belt(w, speed) w.physics.netInfo.xDriveSpeed = speed / w.physics.radius end
local function tick(v, dt)
    g_currentMission.time = g_currentMission.time + (dt or 200)
    sample(v)
    return v.spec_AdvancedDamageSystem.wheelSlipIntensity
end
local function settle(v)
    for _ = 1, 30 do tick(v) end
    return v.spec_AdvancedDamageSystem.wheelSlipIntensity
end

local v, body, left, right = vehicle()
body.yaw = 1
belt(left, -1)
belt(right, 1)
near(settle(v), 0, "counter-rotating pivot ignores native 100% slip")
body.heading = 1.2
near(settle(v), 0, "world heading does not affect pivot protection")
body.forward, body.yaw, body.lateral = 3, 0.5, 4
belt(left, 2.5)
belt(right, 3.5)
near(settle(v), 0, "moving turn ignores lateral scrubbing")
body.forward, body.yaw = -3, -0.5
belt(left, -2.5)
belt(right, -3.5)
near(settle(v), 0, "reverse turning has the same protection")
body.forward, body.yaw = 1, 1
belt(left, 0)
belt(right, 2)
near(settle(v), 0, "turn about a stationary inner track is protected")
body.forward, body.yaw = 0, 0
belt(left, 2)
belt(right, 2)
near(settle(v), 1, "stationary chassis with spinning belts remains full slip")
body.yaw = 1
belt(left, -3)
belt(right, 3)
near(settle(v), 1, "genuine slip during pivot remains detectable")
body.forward, body.yaw = 4, 0
belt(left, 2)
belt(right, 2)
near(settle(v), 0, "slower belts under braking are not traction wheelspin")
body.forward = 1
belt(left, -1)
belt(right, -1)
near(settle(v), 1, "belts driving against body motion still slip")
body.forward = 2
belt(left, 2.05)
belt(right, 2.05)
near(settle(v), 0, "small speed discrepancy is tolerated")
belt(left, 3.1)
belt(right, 3.1)
near(settle(v), 0.5, "partial slip retains the native excess-over-ground-speed scale")
body.forward, body.lateral = 0, 2
left.physics.steeringAngle, right.physics.steeringAngle = math.pi / 2, math.pi / 2
belt(left, 2)
belt(right, 2)
near(settle(v), 0, "steered track modules project onto their own rolling direction")
left.physics.steeringAngle, right.physics.steeringAngle = 0, 0
body.lateral = 0
body.forward = 0
belt(left, 0)
belt(right, 0)
near(settle(v), 0, "rest does not divide by zero")

v, body, left, right = vehicle()
belt(left, 2)
belt(right, 2)
near(tick(v), 0, "new data establishes a baseline")
local first = tick(v)
assert(first > 0 and first < 1, "onset is smoothed")
checks = checks + 1
tick(v, 50)
local fast = tick(v, 150)
local other, _, ol, oright = vehicle()
belt(ol, 2)
belt(oright, 2)
tick(other)
tick(other)
near(tick(other), fast, "smoothing uses elapsed time rather than frame count")
left.physics.hasGroundContact, right.physics.hasGroundContact = false, false
near(tick(v), 0, "airborne tracks do not produce ground slip stress")
assert(next(v.spec_AdvancedDamageSystem.crawlerSlipStates) == nil, "airborne caches pruned")
checks = checks + 1
left.physics.hasGroundContact, right.physics.hasGroundContact = true, true
near(tick(v), 0, "landing starts a fresh baseline")
-- A working yarder can lock its chassis while all track wheels still report contact.
near(settle(v), 1, "slip present before anchoring")
body.anchored = true
near(tick(v), 0, "anchoring immediately clears slip")
near(tick(v), 0, "anchored tracks stay neutral despite native slip")
assert(next(v.spec_AdvancedDamageSystem.crawlerSlipStates) == nil, "anchoring prunes smoothing history")
checks = checks + 1
body.anchored = false
near(tick(v), 0, "unanchoring starts a fresh baseline")
near(tick(v), first, "slip resumes with normal smoothing")
body.partialVelocity = true
near(settle(v), 0.5, "only the track with incomplete velocity loses its sample")
body.partialVelocity = false
body.missingProjection = true
near(tick(v), 0, "unavailable local direction resets slip")
body.missingProjection = false
near(tick(v), 0, "valid directions establish a new baseline")

left.node, right.node = nil, nil
near(settle(v), 0, "missing physical data does not restore false vanilla slip")

v, body, left, right = vehicle(true)
near(settle(v), 0.3, "mixed running gear preserves normal tire slip in top-two average")
v.spec_crawlers.crawlers = {}
near(tick(v), 1, "ordinary wheels retain native slip after configuration change")
assert(next(v.spec_AdvancedDamageSystem.crawlerSlipStates) == nil, "removed crawler caches pruned")
checks = checks + 1
-- Differential-selected wheels must retain the existing selection rules.
v.spec_motorized = {differentials = {{diffIndex1IsWheel = true, diffIndex1 = 3,
    diffIndex2IsWheel = true, diffIndex2 = 3}}}
near(tick(v), 0.6, "non-driven supports excluded using existing wheel indices")
print("Crawler slip: " .. checks .. " checks passed")

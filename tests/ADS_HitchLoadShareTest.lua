-- Share of an implement's mass carried by its hitch: lever geometry, declared
-- data, fallback, and its use in the lift, holding and wear loads.

dofile("scripts/ADS_Utils.lua")
math.clamp = math.clamp or function(value, low, high) return math.max(low, math.min(high, value)) end
AdvancedDamageSystem = {ConsoleCommands = {},
    getVehicleCapability = function(_, name) return name == "hydraulicsEnabled" end}
ADS_Components = {hasComponent = function(_, id) return id == "mainHydraulicPump" end,
    getComponentResource = function() return 1 end}
ADS_Factors = {get = function() return 0 end}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3, JOINTTYPE_TRAILERCAR = 4}
function addConsoleCommand() end
source = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/core/ADS_Hydraulic.lua")
dofile("scripts/ADS_ConsoleCommands.lua")

local S, H, C = ADS_VehicleState, ADS_Hydraulic, ADS_Config.HYDRAULICS.HITCH_LOAD_SHARE

local function equal(actual, expected, label)
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, label)
    assert(math.abs(actual - expected) < 0.0001, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

-- One-dimensional world: a node is its z; the implement root sits at world z = 10.
localToLocal = function(node, root) return 0, 0, node.z - root.z end
worldToLocal = function(root, x, y, z) return x, y, z - root.z end

local function wheel(z, contact)
    return {driveNode = {z = z}, physics = {hasGroundContact = contact ~= false,
        getTireLoad = function() return 6 end}}
end
local function implement(massZ, couplingZ, wheels, mass)
    return {
        rootNode = {z = 10}, spec_wheels = {wheels = wheels},
        spec_attachable = {attacherJoint = {node = {z = couplingZ}}},
        getOverallCenterOfMass = function() return 0, 0, massZ end,
        getTotalMass = function() return mass or 17.5 end, getDefaultMass = function() return 11 end,
        getFullName = function() return "Planter" end
    }
end

-- Geometry: wheels at 8, centre of mass 1.5 m ahead, coupling 6 m ahead.
local planter = implement(9.5, 14, {wheel(7), wheel(9)})
local share, source, massLever, couplingLever = S.getHitchLoadShare(planter)
near(share, 0.25, "lever share")
equal(source, "geometry", "lever source")
near(massLever, 1.5, "mass lever")
near(couplingLever, 6, "coupling lever")
near(S.getHitchLoadShare(implement(6.5, 2, {wheel(8)})), 0.25, "front-mounted implement mirrors the lever")

-- Only wheels in contact support; the pivot moves back when the front ones lift.
planter.spec_wheels.wheels[2].physics.hasGroundContact = false
near(S.getHitchLoadShare(planter), 2.5 / 7, "lifted front wheels leave the rear pivot")
planter.spec_wheels.wheels[1].physics.hasGroundContact = false
share, source = S.getHitchLoadShare(planter)
equal(share, 1, "no contact puts everything on the hitch")
equal(source, "no wheel contact", "no contact source")

-- Limits, implausible data and missing data.
near(S.getHitchLoadShare(implement(8, 14, {wheel(8)})), C.LIMITS[1], "balanced implement keeps the minimum")
near(S.getHitchLoadShare(implement(7.5, 14, {wheel(8)})), C.LIMITS[1], "rear-heavy implement keeps the minimum")
for label, object in pairs({
    ["short lever"] = implement(8.1, 8.3, {wheel(8)}),
    ["mass far ahead of the coupling"] = implement(20, 14, {wheel(8)}),
    ["invalid centre of mass"] = implement(0 / 0, 14, {wheel(8)}),
    ["no geometry"] = {spec_wheels = {wheels = {wheel(8)}}}
}) do
    share, source = S.getHitchLoadShare(object)
    equal(share, C.FALLBACK, label .. " falls back")
    equal(source, "estimate", label .. " source")
end

-- Declared data wins over geometry but never over a missing ground contact.
planter = implement(9.5, 14, {wheel(8)})
equal(H.setOverride(planter, "hitchLoadShare", 1.2), false, "a share above one is rejected")
equal(H.setOverride(planter, "hitchLoadShare", 0.4), true, "a valid share is accepted")
share, source = S.getHitchLoadShare(planter)
equal(share, 0.4, "declared share")
equal(source, "console", "declared source")
planter.spec_wheels.wheels[1].physics.hasGroundContact = false
equal(S.getHitchLoadShare(planter), 1, "declared share needs wheel contact")
H.clearOverrides(planter)
planter.spec_wheels.wheels[1].physics.hasGroundContact = true

-- Vehicle setup value: also while detached or lifted, only for wheeled three-point implements.
local seeder = implement(9.5, 14, {wheel(8)})
seeder.spec_attachable = {inputAttacherJoints = {{jointType = 3, node = {z = 20}}, {jointType = 1, node = {z = 14}}}}
near(S.getSupportedHitchLoadShare(seeder), 0.25, "detached implement uses its three-point coupling")
seeder.spec_wheels.wheels[1].physics.hasGroundContact = false
near(S.getSupportedHitchLoadShare(seeder), 0.25, "lifted implement uses all wheels")
H.setOverride(seeder, "hitchLoadShare", 0.4)
near(S.getSupportedHitchLoadShare(seeder), 0.4, "declared value is shown while lifted")
seeder.spec_attachable.inputAttacherJoints[2] = nil
equal(S.getSupportedHitchLoadShare(seeder), nil, "drawbar implement has no value")
equal(S.getSupportedHitchLoadShare(implement(9.5, 14, {})), nil, "implement without wheels has no value")

-- Folding implements: a share per end position, blended while folding.
local folding = implement(8.48, 14, {wheel(8)})
folding.spec_attachable.attacherJoint.jointType = 1
folding.spec_foldable = {hasFoldingParts = true, turnOnFoldDirection = -1, foldAnimTime = 0}
near(S.getHitchLoadShare(folding), 0.08, "unfolded geometry")
share, source = S.getSupportedHitchLoadShare(folding, true)
equal(share, nil, "folded position is unknown before folding")
equal(source, "unmeasured", "unknown position source")
folding.spec_foldable.foldAnimTime = 1
folding.getOverallCenterOfMass = function() return 0, 0, 10.58 end
near(S.getHitchLoadShare(folding), 0.43, "folded geometry")
near(S.getSupportedHitchLoadShare(folding, true), 0.43, "folded value")
near(S.getSupportedHitchLoadShare(folding, false), 0.08, "unfolded value is remembered")
H.setOverride(folding, "hitchLoadShare", 0.1)
near(S.getHitchLoadShare(folding), 0.43, "unfolded value does not reach the folded position")
folding.spec_foldable.foldAnimTime = 0.5
near(S.getHitchLoadShare(folding), 0.265, "undeclared end follows the geometry")
equal(H.setOverride(folding, "hitchLoadShareFolded", 1.2), false, "folded share above one is rejected")
H.setOverride(folding, "hitchLoadShareFolded", 0.5)
near(S.getHitchLoadShare(folding), 0.3, "both values blend while folding")
folding.spec_foldable.foldAnimTime = 1
near(S.getHitchLoadShare(folding), 0.5, "folded value")
folding.spec_foldable.foldAnimTime = 0
near(S.getHitchLoadShare(folding), 0.1, "unfolded value")
folding.spec_foldable.foldMiddleAnimTime, folding.spec_foldable.foldAnimTime = 0.2, 0.2
near(S.getHitchLoadShare(folding), 0.1, "raised middle position is unfolded")
folding.spec_foldable = {hasFoldingParts = true, turnOnFoldDirection = 1, foldAnimTime = 0}
near(S.getHitchLoadShare(folding), 0.5, "opposite fold direction")
folding.spec_foldable = {hasFoldingParts = false, turnOnFoldDirection = -1, foldAnimTime = 1}
near(S.getHitchLoadShare(folding), 0.1, "without folding parts the main value counts")

-- Snapshot rows.
near(S.getRowHitchMass({mass = 8, supportWheelCount = 0, hitchLoadShare = 1}), 8, "carried row")
near(S.getRowHitchMass({mass = 8, supportWheelCount = 2, hitchLoadShare = 0.25}), 2, "supported row")
near(S.getRowHitchMass({mass = 8, supportWheelCount = 2}), 4, "row without a share keeps half")
local hitch, drawbar = {jointType = 1}, {jointType = 3}
equal(S.isRowHeldByHitch({supportWheelCount = 0}, drawbar), true, "no wheels: held")
equal(S.isRowHeldByHitch({supportWheelCount = 2, hitchLoadShare = 0.25, hitchLoadSource = "geometry"}, hitch), true,
    "known share is held")
equal(S.isRowHeldByHitch({supportWheelCount = 2, hitchLoadShare = 0.5, hitchLoadSource = "estimate"}, hitch), false,
    "unknown share carries itself")
equal(S.isRowHeldByHitch({supportWheelCount = 2, hitchLoadShare = 0.25, hitchLoadSource = "geometry"}, drawbar), false,
    "a drawbar holds nothing on the lift")

-- Issue #359: 17.5 t planter on a 6804 kg hitch at 200 bar.
local motor = {peakMotorPower = 360, maxRpm = 2100, getLastModulatedMotorRpm = function() return 2100 end}
local joint = {moveAlpha = 0.5, lowerAlpha = 1, upperAlpha = 0, moveDown = false, moveTime = 3000,
    jointTransform = {z = -2}, isMoving = true, jointType = 1}
local tractor = {
    configFileName = "data/vehicles/test/issue359.xml", isServer = true, rootNode = {z = 0}, motorStarted = true,
    getMotor = function() return motor end, getTotalMass = function() return 25 end,
    getIsMotorStarted = function() return true end, getFullName = function() return "Tractor" end
}
local function row(rowShare, rowSource)
    return {name = "Planter", mass = 17.5, supportWheelCount = 2, hitchLoadShare = rowShare,
        hitchLoadSource = rowSource, workSource = "hitch", isMoving = true, isLowered = false}
end
tractor.spec_AdvancedDamageSystem = {transmissionTemperature = 50,
    implements = {{name = "Tractor", mass = 25, isHead = true, supportWheelCount = 4}, row(0.25, "geometry")},
    implementObjects = {tractor, planter}, implementParents = {nil, tractor}, implementJointDescs = {nil, joint}}
H.setOverride(tractor, "rearLiftCapacityKg", 6804)
H.setOverride(tractor, "reliefPressureBar", 200)
local function lift()
    joint.moveAlpha = 0.5
    H.update(tractor, 200)
    joint.moveAlpha = 0.45
    H.update(tractor, 200)
    for _, consumer in ipairs(H.getState(tractor).consumers) do
        if consumer.functionId == H.FUNCTIONS.LIFT then return consumer end
    end
end
local consumer = lift()
near(consumer.loadKg, 4375, "hitch share is lifted")
near(consumer.required, 200 * 4375 / 6804, "pressure follows the share")
equal(consumer.isStalled == true, false, "the planter can be raised")
equal(consumer.isHolding, true, "its share is held")
local operating, lifted = H.getRearHitchWearLoad(tractor)
near(operating, 4.375, "operating wear mass")
near(lifted, 4.375, "held wear mass")

-- The command shows the same split and the native tyre loads.
local lines = {}
local commands = AdvancedDamageSystem.ConsoleCommands
g_currentMission = {getIsServer = function() return true end}
commands.getTargetVehicle = function() return tractor end
commands.reportLine = function(line) lines[#lines + 1] = line end
commands:hitchLoad()
local text = table.concat(lines, "\n")
for _, part in ipairs({"total 17500 kg | empty 11000 kg | load 6500 kg", "on the hitch: 4375 kg = 25% (geometry)",
    "wheels touching 1 of 1", "tyres carry 6000 kg", "load 4375 / 6804 kg", "129 of 200 bar"}) do
    assert(text:find(part, 1, true) ~= nil, "command output lacks '" .. part .. "':\n" .. text)
end

tractor.spec_AdvancedDamageSystem.implements[2] = row(nil, nil)
consumer = lift()
near(consumer.loadKg, 8750, "fallback keeps half of the mass")
equal(consumer.isStalled, true, "fallback reproduces the former overload")
equal(consumer.isHolding, false, "fallback keeps the former holding rule")

print("ADS_HitchLoadShareTest passed")

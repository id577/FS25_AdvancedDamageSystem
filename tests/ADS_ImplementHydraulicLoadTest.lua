-- Trailer chassis/payload must not become hydraulic lift or motion loads.
-- Exercise the real attachment sampler and wear factors with engine APIs mocked.
-- Steering/sound updates must not heat the oil; real tool changes still do.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
getTranslation = function(node) return unpack(node.translation) end
getRotation = function(node) return unpack(node.rotation) end
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
-- Nonstandard IDs catch hardcoded exclusions; 3 is a liftable loader coupling.
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 17,
    JOINTTYPE_TRAILER = 23,
    JOINTTYPE_TRAILERLOW = 29,
    JOINTTYPE_TRAILERCAR = 37,
    JOINTTYPE_WHEELLOADER = 3
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

-- Access the loaded closure without exposing a new production API for a test.
local sampleImplements
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
    if name == nil then break end
    if name == "updateImplementChainState" then
        sampleImplements = value
        break
    end
end
assert(sampleImplements ~= nil, "attachment sampler not found")

local function makeObject(mass, groundContact)
    return {
        mass = mass,
        lowered = false,
        spec_cylindered = {movingToolNeedsSound = false, movingTools = {{
            node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = false
        }}},
        spec_foldable = {foldMoveDirection = 0},
        spec_wheels = {wheels = {{physics = {hasGroundContact = groundContact}}}},
        getTotalMass = function(self) return self.mass end,
        getIsLowered = function(self) return self.lowered end
    }
end
local function makeVehicle(object, jointType)
    local vehicle = {
        isServer = true,
        spec_AdvancedDamageSystem = {},
        spec_attacherJoints = {
            attacherJoints = {{jointType = jointType, moveAlpha = 0.5}},
            attachedImplements = {{object = object, jointDescIndex = 1}}
        },
        getAttachedImplements = function(self) return self.spec_attacherJoints.attachedImplements end,
        getTotalMass = function() return 10 end,
        getIsMotorStarted = function() return true end,
        getIsADSExcluded = function() return false end,
        getLastSpeed = function() return 0 end
    }
    ADS_VehicleState.initializeState(vehicle)
    ADS_Factors.initializeState(vehicle)
    sampleImplements(vehicle)
    return vehicle
end
local function moveHydraulics(object)
    local node = object.spec_cylindered.movingTools[1].node
    node.rotation[1] = node.rotation[1] + 0.05
end
local function checkNoTrailerLoad(vehicle, label)
    sampleImplements(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    equal(spec.liftedMass, 0, label .. " lifted mass")
    equal(spec.operatingMass, 0, label .. " operating mass")
    equal(spec.isImplementLifted, false, label .. " lifted flag")
    local frame
    for _ = 1, 40 do frame = ADS_Factors.update(vehicle, 250) end
    equal(frame.values.hydraulicMotionLoad, 0, label .. " motion wear after 10 seconds")
    equal(frame.values.heavyLift, 0, label .. " holding wear")
    -- The tutorial reads this same cached mass, so neither load warning qualifies.
    equal(spec.operatingMass / 10 > ADS_Config.FACTORS.HYDRAULIC_MOTION_LOAD.MASS_RATIO_THRESHOLD,
        false, label .. " motion tutorial mass threshold")
    equal(spec.liftedMass / 10 > ADS_Config.FACTORS.HEAVY_LIFT.MASS_RATIO_THRESHOLD,
        false, label .. " lift tutorial mass threshold")
end

for _, jointType in ipairs({AttacherJoints.JOINTTYPE_TRAILER, AttacherJoints.JOINTTYPE_TRAILERLOW,
        AttacherJoints.JOINTTYPE_TRAILERCAR}) do
    for _, contact in ipairs({true, false}) do
        local trailer = makeObject(8.3, contact)
        local vehicle = makeVehicle(trailer, jointType)
        local label = "trailer " .. jointType .. " contact=" .. tostring(contact)
        checkNoTrailerLoad(vehicle, label .. " stationary")
        moveHydraulics(trailer)
        checkNoTrailerLoad(vehicle, label .. " cylinders")
        equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, true,
            "actual trailer hydraulics still signal activity")
        trailer.mass = 30
        moveHydraulics(trailer)
        checkNoTrailerLoad(vehicle, label .. " loaded cylinders")
        trailer.spec_foldable.foldMoveDirection = 1
        checkNoTrailerLoad(vehicle, label .. " folding")
        trailer.spec_foldable.foldMoveDirection = 0
        vehicle.spec_attacherJoints.attacherJoints[1].moveAlpha = 0.7
        checkNoTrailerLoad(vehicle, label .. " coupling motion")
        equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, false,
            "trailer coupling movement is not hydraulic tool activity")
        equal(vehicle.spec_AdvancedDamageSystem.implements[2].mass, 30,
            "trailer remains in the attachment snapshot with its full mass")
        trailer.getIsPowerTakeOffActive = function() return true end
        trailer.getInputPowerTakeOffs = function()
            return {{connectedOutput = {}, connectedVehicle = vehicle}}
        end
        sampleImplements(vehicle)
        equal(vehicle.spec_AdvancedDamageSystem.isPtoActive, true, "trailer PTO activity is retained")
    end
end

for _, jointType in ipairs({AttacherJoints.JOINTTYPE_IMPLEMENT, AttacherJoints.JOINTTYPE_WHEELLOADER}) do
    local implement = makeObject(8, false)
    local vehicle = makeVehicle(implement, jointType)
    moveHydraulics(implement)
    sampleImplements(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    equal(spec.liftedMass, 8, "liftable equipment mass retained")
    equal(spec.operatingMass, 8, "liftable equipment motion mass retained")
    equal(spec.isImplementLifted, true, "liftable equipment raised flag retained")
    local frame = ADS_Factors.update(vehicle, 10000)
    equal(frame.values.hydraulicMotionLoad > 0, true, "heavy equipment motion wear retained")
    equal(frame.values.heavyLift > 0, true, "heavy equipment holding wear retained")
    implement.lowered = true
    moveHydraulics(implement)
    sampleImplements(vehicle)
    equal(spec.liftedMass, 0, "lowered equipment is not held aloft")
    equal(spec.isImplementLowered, true, "lowered equipment flag retained")
    implement.spec_wheels.wheels[1].physics.hasGroundContact = true
    moveHydraulics(implement)
    sampleImplements(vehicle)
    equal(spec.operatingMass, 4, "ground-supported equipment motion load retained")
end

local trailer = makeObject(30, false)
local vehicle = makeVehicle(trailer, AttacherJoints.JOINTTYPE_TRAILERCAR)
local implement = makeObject(8, false)
vehicle.spec_attacherJoints.attacherJoints[2] = {jointType = AttacherJoints.JOINTTYPE_IMPLEMENT}
vehicle.spec_attacherJoints.attachedImplements[2] = {object = implement, jointDescIndex = 2}
sampleImplements(vehicle)
moveHydraulics(trailer)
moveHydraulics(implement)
sampleImplements(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.liftedMass, 8, "mixed chain only lifts actual equipment")
equal(vehicle.spec_AdvancedDamageSystem.operatingMass, 8, "mixed chain excludes trailer mass")
vehicle.spec_attacherJoints.attachedImplements = {}
sampleImplements(vehicle)
equal(vehicle.spec_AdvancedDamageSystem.liftedMass, 0, "detach clears lifted mass")
equal(vehicle.spec_AdvancedDamageSystem.operatingMass, 0, "detach clears operating mass")
equal(vehicle.spec_AdvancedDamageSystem.isImplementOperating, false, "detach clears hydraulic activity")
equal(next(vehicle.spec_AdvancedDamageSystem.hydraulicToolMotionCache), nil, "detach prunes tool samples")

-- Navigator-style steering can keep the native hydraulic sound flag true even
-- in straight travel. Neither that flag nor real drawbar rotation is arm work.
local sprayer = makeObject(8, true)
local drawbar = sprayer.spec_cylindered.movingTools[1]
drawbar.playSound = true
sprayer.spec_attachable = {steeringAxleTargetNode = drawbar.node, steeringAngleNodes = {}}
local arm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = false}
table.insert(sprayer.spec_cylindered.movingTools, arm)
local tractor = makeVehicle(sprayer, AttacherJoints.JOINTTYPE_TRAILER)
local spec = tractor.spec_AdvancedDamageSystem

local getHydraulicHeat
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_Thermal.updateTransmissionThermalModel, index)
    if name == nil then break end
    if name == "getHydraulicHeat" then getHydraulicHeat = value break end
end
assert(getHydraulicHeat ~= nil, "hydraulic heat calculation not found")
AdvancedDamageSystem.getVehicleCapability = function() return true end
ADS_Components.hasComponent = function() return true end
ADS_VehiclePerformance.resolveEffect = function() return nil end
local function checkMovement(expected, label)
    sampleImplements(tractor)
    equal(spec.isImplementOperating, expected, label .. " activity")
    equal(spec.implements[2].isCylinderedMoving, expected, label .. " cylinder snapshot")
    local _, _, _, heat = getHydraulicHeat(tractor, spec, true)
    equal(heat, expected and ADS_Config.THERMAL.HYDRAULIC.MOVEMENT_HEAT_MIN or 0,
        label .. " movement heat")
end
sprayer.spec_cylindered.movingToolNeedsSound = true
drawbar.isDirty = true
checkMovement(false, "straight driving with sound/dirty flags")
drawbar.node.rotation[2] = 0.2
checkMovement(false, "drawbar steering")
arm.node.rotation[1] = 0.1
checkMovement(true, "silent manually controlled arm")
checkMovement(false, "arm stopped while sound remains active")
arm.node.translation[2] = 0.1
checkMovement(true, "automatic arm height adjustment")
checkMovement(false, "automatic height adjustment stopped")
arm.move, arm.externalMove, arm.curTargetPosition = 1, 1, 1
checkMovement(false, "blocked command without actual movement")
arm.node.translation[2] = arm.node.translation[2]
    + ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.TRANSLATION_EPSILON * 0.5
checkMovement(false, "sub-threshold translation jitter")

local steering = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
local suspension = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
local bounce = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
local bounceChild = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
sprayer.spec_attachable.steeringAngleNodes = {steering}
sprayer.spec_suspensions = {suspensionNodes = {suspension}}
sprayer.spec_randomlyMovingParts = {nodes = {{node = bounce.node, nodes = {bounceChild}}}}
for _, tool in ipairs({steering, suspension, bounce, bounceChild}) do
    table.insert(sprayer.spec_cylindered.movingTools, tool)
end
checkMovement(false, "passive tool initialization")
for _, tool in ipairs({steering, suspension, bounce, bounceChild}) do
    tool.node.rotation[1] = 0.3
    tool.node.translation[1] = 0.3
end
checkMovement(false, "steering/suspension/bounce movement")

-- SM72/SM82 register physical side frames as movingTools for wheel updates.
-- Their root transforms move in world space even with all hydraulics idle.
local leftBody = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, wheels = {{}, {}}}
local rightBody = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, wheels = {{}, {}}}
local wheelCarrier = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, wheels = {{}, {}}}
sprayer.components = {{node = {}}, {node = leftBody.node}, {node = rightBody.node}}
for _, tool in ipairs({leftBody, rightBody, wheelCarrier}) do
    table.insert(sprayer.spec_cylindered.movingTools, tool)
end
checkMovement(false, "physical component baseline")
for index = 1, 3 do
    for _, body in ipairs({leftBody, rightBody}) do
        body.node.translation[1] = index * 10
        body.node.translation[2] = index * 0.1
        body.node.rotation[2] = index * 0.2
    end
    checkMovement(false, "physical frames move while towing in any implement position")
end
wheelCarrier.node.rotation[1] = 0.2
checkMovement(true, "local wheel carrier actuator is retained")
checkMovement(false, "wheel carrier actuator stopped")

-- Unfolded sprayer probes are adjusted to terrain (with native noise), then
-- dependent Cylindered parts align the arms. These passive parts may share
-- nodes with movingTools that play hydraulic sounds.
local probe = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
local alignedArm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = true}
local poweredArm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, rotSpeed = 0.001}
local reference = {node = {}, dependentPartData = {}}
local alignedPart = {node = alignedArm.node, dependentPartData = {{part = reference}}}
reference.dependentPartData = {{part = alignedPart}, {part = poweredArm}}
probe.dependentPartData = {{part = reference}}
sprayer.spec_cylindered.nodesToMovingTools = {
    [probe.node] = probe, [alignedArm.node] = alignedArm, [poweredArm.node] = poweredArm
}
sprayer.spec_groundAdjustedNodes = {groundAdjustedNodes = {{adjustNodes = {{node = probe.node}}}}}
for _, tool in ipairs({probe, alignedArm, poweredArm}) do
    table.insert(sprayer.spec_cylindered.movingTools, tool)
end
checkMovement(false, "unfolded terrain-alignment baseline")
for _ = 1, 3 do
    probe.node.translation[2] = probe.node.translation[2] + 0.1
    alignedArm.node.rotation[1] = alignedArm.node.rotation[1] + 0.1
    checkMovement(false, "unfolded terrain/noise adjustment with dependent arm rotation")
end
poweredArm.node.rotation[1] = 0.1
checkMovement(true, "directly driven actuator in the alignment chain still counts")
checkMovement(false, "directly driven actuator stopped")

-- Animation controls can drive children while the tool node itself stays still.
arm.animName, arm.curAnimTime = "arm", 0
checkMovement(false, "animation baseline")
arm.curAnimTime = 0.2
checkMovement(true, "animation-controlled hydraulics")
checkMovement(false, "animation stopped")
local animationTime = 0.2
sprayer.getAnimationTime = function() return animationTime end
animationTime = 0.3
checkMovement(true, "native animation time with unchanged cached tool time")
checkMovement(false, "native animation stopped")
arm.node.rotation[3] = math.pi
checkMovement(true, "rotation before angle wrap")
arm.node.rotation[3] = -math.pi
checkMovement(false, "equivalent wrapped angle")
sprayer.spec_plow = {rotationPart = {turnAnimation = "turn"}}
sprayer.getIsAnimationPlaying = function() return true end
sampleImplements(tractor)
equal(spec.isImplementOperating, true, "plow turn animation retained")
sprayer.spec_plow = nil
sprayer.spec_foldable.foldMoveDirection = 1
sampleImplements(tractor)
equal(spec.isImplementOperating, true, "folding activity retained")
local _, _, _, foldHeat = getHydraulicHeat(tractor, spec, true)
equal(foldHeat, ADS_Config.THERMAL.HYDRAULIC.MOVEMENT_HEAT_MIN, "folding heat retained")
sprayer.spec_foldable.foldMoveDirection = 0

local secondArm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
table.insert(sprayer.spec_cylindered.movingTools, secondArm)
checkMovement(false, "second tool baseline")
arm.node.rotation[1], secondArm.node.rotation[1] = 0.3, 0.3
checkMovement(true, "simultaneous tool movement")
checkMovement(false, "all tools are sampled even when the first tool moves")

tractor.spec_attacherJoints.attachedImplements = {}
sampleImplements(tractor)
arm.node.rotation[1] = 0.5
tractor.spec_attacherJoints.attachedImplements = {{object = sprayer, jointDescIndex = 1}}
checkMovement(false, "reattach establishes a fresh baseline")
arm.node.rotation[1] = 0.6
checkMovement(true, "arm motion after reattach")
ADS_VehicleState.finalizeLoadedState(tractor)
equal(next(spec.hydraulicToolMotionCache), nil, "load finalization clears tool samples")
checkMovement(false, "load establishes a fresh baseline")

local ownArm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
tractor.spec_cylindered = {movingTools = {ownArm}}
sampleImplements(tractor)
ownArm.node.translation[2] = 0.2
sampleImplements(tractor)
equal(spec.implements[1].isCylinderedMoving, true, "machine's own boom snapshot retained")

print("ADS_ImplementHydraulicLoadTest: " .. checks .. " checks passed")

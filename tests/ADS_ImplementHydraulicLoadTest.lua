-- Trailer chassis/payload must not become hydraulic lift or motion loads.
-- Exercise the real attachment sampler and wear factors with engine APIs mocked.
-- Mock engine setter/event contracts: passive transforms must not heat oil,
-- while short manual/automatic strokes and named animations still do.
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
setTranslation = function(node, x, y, z) node.translation = {x, y, z} end
setRotation = function(node, x, y, z) node.rotation = {x, y, z} end
g_time = 0
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, added)
        return function(...) original(...); added(...) end
    end
}
local hydraulicType = {eventListeners = {onMovingToolChanged = {}, onFoldTimeChanged = {}}}
SpecializationUtil = {
    registerEventListener = function(vehicleType, event, owner)
        assert(owner.className ~= nil and owner[event] ~= nil)
        local listeners = assert(vehicleType.eventListeners[event])
        for _, registered in ipairs(listeners) do assert(registered ~= owner, "duplicate event listener") end
        listeners[#listeners + 1] = owner
    end,
    raiseEvent = function(vehicle, event, ...)
        for _, owner in ipairs(vehicle.eventListeners[event] or {}) do owner[event](vehicle, ...) end
    end
}
-- The setters emit only on a completed position change, including absolute
-- positioning (nil speed, zero dt). Load/limit notifications use zero speed.
Cylindered = {registerEventListeners = function() end}
local function setToolPosition(vehicle, tool, channel, speed, dt, delta)
    local rotation = channel == "rot"
    local axis = rotation and tool.rotationAxis or tool.translationAxis
    local values = rotation and tool.node.rotation or tool.node.translation
    local previous = values[axis]
    local value = previous + (speed ~= nil and speed * dt or delta)
    value = math.clamp(value, tool[channel .. "Min"] or -math.huge, tool[channel .. "Max"] or math.huge)
    if math.abs(value - previous) <= 0.0001 then return false end
    values[axis] = value
    local cached = rotation and tool.curRot or tool.curTrans
    cached[axis] = value
    SpecializationUtil.raiseEvent(vehicle, "onMovingToolChanged", tool, speed, dt)
    return true
end
function Cylindered.setToolRotation(vehicle, tool, speed, dt, delta)
    return setToolPosition(vehicle, tool, "rot", speed, dt, delta)
end
function Cylindered.setToolTranslation(vehicle, tool, speed, dt, delta)
    return setToolPosition(vehicle, tool, "trans", speed, dt, delta)
end
function Cylindered.setAbsoluteToolRotation(vehicle, tool, value)
    return Cylindered.setToolRotation(vehicle, tool, nil, 0, value - tool.node.rotation[tool.rotationAxis])
end
function Cylindered.setAbsoluteToolTranslation(vehicle, tool, value)
    return Cylindered.setToolTranslation(vehicle, tool, nil, 0, value - tool.node.translation[tool.translationAxis])
end
function Cylindered.setToolAnimation(vehicle, tool, speed, dt)
    local previous = vehicle:getAnimationTime(tool.animName)
    local value = math.clamp(previous + speed * dt, tool.animMinTime or 0, tool.animMaxTime or 1)
    if math.abs(value - previous) <= 0.0001 then return false end
    tool.curAnimTime = value
    vehicle:setAnimationTime(tool.animName, value)
    SpecializationUtil.raiseEvent(vehicle, "onMovingToolChanged", tool, speed, dt)
    return true
end
Foldable = {registerEventListeners = function() end}
function Foldable.onUpdate(vehicle)
    local fold = vehicle.spec_foldable
    if fold.foldMoveDirection == 0 then return end
    local part = fold.foldingParts[1]
    local value = part.animCharSet ~= 0 and getAnimTrackTime(part.animCharSet, 0)
        or vehicle:getRealAnimationTime(part.animationName)
    if value ~= fold.foldAnimTime then
        fold.foldAnimTime = value
        SpecializationUtil.raiseEvent(vehicle, "onFoldTimeChanged", value)
    end
    if value == 0 or value == 1 then fold.foldMoveDirection = 0 end
end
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
ADS_VehicleState.installHydraulicMotionTracking()
Cylindered.registerEventListeners(hydraulicType)
Foldable.registerEventListeners(hydraulicType)
equal(#hydraulicType.eventListeners.onMovingToolChanged, 1, "tool tracking installed once")
equal(#hydraulicType.eventListeners.onFoldTimeChanged, 1, "fold tracking installed once")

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
local rawSampleImplements = sampleImplements
sampleImplements = function(vehicle)
    g_time = g_time + ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE
    rawSampleImplements(vehicle)
end

local function makeTool()
    return {
        node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = false,
        curRot = {0, 0, 0}, curTrans = {0, 0, 0}, rotationAxis = 1, translationAxis = 2,
        rotSpeed = 0.001, transSpeed = 0.001, dependentPartData = {}, networkInterpolators = {}
    }
end
local function makeObject(mass, groundContact)
    return {
        isServer = true,
        eventListeners = hydraulicType.eventListeners,
        mass = mass,
        lowered = false,
        spec_cylindered = {movingToolNeedsSound = false, movingTools = {makeTool()}},
        spec_foldable = {foldMoveDirection = 0, foldAnimTime = 0},
        spec_wheels = {wheels = {{physics = {hasGroundContact = groundContact}}}},
        animationTimes = {},
        getRootVehicle = function(self) return self.root or self end,
        getAnimationTime = function(self, name) return self.animationTimes[name] or 0 end,
        setAnimationTime = function(self, name, value) self.animationTimes[name] = value end,
        updateMovingToolSoundEvents = function() end,
        raiseDirtyFlags = function() end,
        getTotalMass = function(self) return self.mass end,
        getIsLowered = function(self) return self.lowered end
    }
end
local function makeVehicle(object, jointType)
    local vehicle = {
        isServer = true,
        eventListeners = hydraulicType.eventListeners,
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
    object.root = vehicle
    ADS_VehicleState.initializeState(vehicle)
    ADS_Factors.initializeState(vehicle)
    sampleImplements(vehicle)
    return vehicle
end
local function moveHydraulics(object)
    Cylindered.setToolRotation(object, object.spec_cylindered.movingTools[1], 0.0005, 100)
end
local function checkNoTrailerLoad(vehicle, label)
    sampleImplements(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    equal(spec.liftedMass, 0, label .. " lifted mass")
    equal(spec.operatingMass, 0, label .. " operating mass")
    equal(spec.isImplementLifted, false, label .. " lifted flag")
    local frame
    for _ = 1, 40 do frame = ADS_Factors.update(vehicle, 250) end
    equal(frame.values.heavyLift, 0, label .. " holding wear")
    -- The tutorial reads this same cached mass, so the load warning does not qualify.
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
implement.root = vehicle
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
local arm = makeTool()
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
    local heat = getHydraulicHeat(tractor, true, false, 0)
    equal(heat, 0, label .. " no estimated heat without the simulation")
end
sprayer.spec_cylindered.movingToolNeedsSound = true
drawbar.isDirty = true
checkMovement(false, "straight driving with sound/dirty flags")
drawbar.node.rotation[2] = 0.2
checkMovement(false, "drawbar steering")
Cylindered.setToolRotation(sprayer, arm, 0.001, 100)
checkMovement(true, "silent manually controlled arm")
checkMovement(false, "arm stopped while sound remains active")
Cylindered.setAbsoluteToolTranslation(sprayer, arm, 0.1)
checkMovement(true, "automatic arm height adjustment")
checkMovement(false, "automatic height adjustment stopped")
arm.move, arm.externalMove, arm.curTargetPosition = 1, 1, 1
checkMovement(false, "blocked command without actual movement")
Cylindered.setToolTranslation(sprayer, arm, 0.0000005, 100)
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
local wheelCarrier = makeTool()
wheelCarrier.wheels = {{}, {}}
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
Cylindered.setToolRotation(sprayer, wheelCarrier, 0.002, 100)
checkMovement(true, "local wheel carrier actuator is retained")
checkMovement(false, "wheel carrier actuator stopped")

-- Unfolded sprayer probes are adjusted to terrain (with native noise), then
-- dependent Cylindered parts align the arms. These passive parts may share
-- nodes with movingTools that play hydraulic sounds.
local probe = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}}
local alignedArm = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = true}
local poweredArm = makeTool()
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
Cylindered.setToolRotation(sprayer, poweredArm, 0.001, 100)
checkMovement(true, "directly driven actuator in the alignment chain still counts")
checkMovement(false, "directly driven actuator stopped")

-- Animation controls can drive children while the tool node itself stays still.
arm.animName, arm.curAnimTime = "arm", 0
checkMovement(false, "animation baseline")
Cylindered.setToolAnimation(sprayer, arm, 0.002, 100)
checkMovement(true, "animation-controlled hydraulics")
checkMovement(false, "animation stopped")
sprayer.animationTimes.arm = 0.3
checkMovement(true, "native animation time with unchanged cached tool time")
checkMovement(false, "native animation stopped")
arm.node.rotation[3] = math.pi
checkMovement(false, "uncontrolled rotation on an actuator node")
arm.node.rotation[3] = -math.pi
checkMovement(false, "equivalent wrapped angle")
sprayer.spec_plow = {rotationPart = {turnAnimation = "turn"}}
sprayer.getIsAnimationPlaying = function() return true end
sampleImplements(tractor)
equal(spec.isImplementOperating, false, "plow animation establishes a baseline")
sprayer.animationTimes.turn = 0.1
sampleImplements(tractor)
equal(spec.isImplementOperating, true, "plow turn animation retained")
sampleImplements(tractor)
equal(spec.isImplementOperating, false, "playing flag without plow animation progress is idle")
sprayer.spec_plow = nil
sprayer.spec_foldable.foldMoveDirection = 1
sampleImplements(tractor)
equal(spec.isImplementOperating, false, "fold direction alone is not movement")
sprayer.spec_foldable.foldAnimTime = 0.1
SpecializationUtil.raiseEvent(sprayer, "onFoldTimeChanged", 0.1)
sampleImplements(tractor)
equal(spec.isImplementOperating, true, "folding activity retained")
local foldHeat = getHydraulicHeat(tractor, true, false, 0)
equal(foldHeat, 0, "folding adds no estimated heat without the simulation")
sprayer.spec_foldable.foldMoveDirection = 0

local secondArm = makeTool()
table.insert(sprayer.spec_cylindered.movingTools, secondArm)
checkMovement(false, "second tool baseline")
Cylindered.setAbsoluteToolRotation(sprayer, arm, 0.3)
Cylindered.setAbsoluteToolRotation(sprayer, secondArm, 0.3)
checkMovement(true, "simultaneous tool movement")
checkMovement(false, "all tools are sampled even when the first tool moves")

tractor.spec_attacherJoints.attachedImplements = {}
sampleImplements(tractor)
arm.node.rotation[1] = 0.5
tractor.spec_attacherJoints.attachedImplements = {{object = sprayer, jointDescIndex = 1}}
checkMovement(false, "reattach establishes a fresh baseline")
Cylindered.setAbsoluteToolRotation(sprayer, arm, 0.6)
checkMovement(true, "arm motion after reattach")
ADS_VehicleState.finalizeLoadedState(tractor)
equal(next(spec.hydraulicToolMotionCache), nil, "load finalization clears tool samples")
checkMovement(false, "load establishes a fresh baseline")

local ownArm = makeTool()
tractor.spec_cylindered = {movingTools = {ownArm}}
tractor.updateMovingToolSoundEvents = function() end
sampleImplements(tractor)
Cylindered.setToolTranslation(tractor, ownArm, 0.002, 100)
sampleImplements(tractor)
equal(spec.implements[1].isCylinderedMoving, true, "machine's own boom snapshot retained")

-- Native short strokes can start and return between snapshots. A command or
-- zero-time correction by itself must not replace that confirmed stroke.
local pulse = makeObject(8, true)
local pulseTractor = makeVehicle(pulse, AttacherJoints.JOINTTYPE_TRAILERLOW)
local pulseSpec = pulseTractor.spec_AdvancedDamageSystem
local pulseTool = pulse.spec_cylindered.movingTools[1]
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 16)
Cylindered.setToolRotation(pulse, pulseTool, -0.001, 16)
equal(pulseTool.node.rotation[1], 0, "short stroke returns to original pose")
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "short stroke retained between snapshots")
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "stroke consumed once")
pulseTool.rotMax = 0
equal(Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100), false, "cylinder blocked at limit")
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "blocked command has no movement heat")
pulseTool.rotMax = nil
SpecializationUtil.raiseEvent(pulse, "onMovingToolChanged", pulseTool, 0, 0)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "load correction event ignored")

-- A physical/passive node never becomes a drive just because Cylindered or
-- another specialization marks it dirty. This is Abbey's steering/brake layout.
local passiveHub = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = true}
local passiveBrake = {node = {translation = {0, 0, 0}, rotation = {0, 0, 0}}, playSound = true}
pulse.spec_cylindered.movingTools = {passiveHub, passiveBrake, pulseTool}
pulse.spec_wheels.wheels[1].repr = passiveHub.node
sampleImplements(pulseTractor)
for _ = 1, 4 do
    passiveHub.node.rotation[2] = passiveHub.node.rotation[2] + 0.1
    passiveBrake.node.rotation[1] = passiveBrake.node.rotation[1] + 0.1
    passiveHub.isDirty, passiveBrake.isDirty = true, true
    SpecializationUtil.raiseEvent(pulse, "onMovingToolChanged", passiveHub, 1, 100)
    sampleImplements(pulseTractor)
    equal(pulseSpec.isImplementOperating, false, "Abbey passive geometry stays idle")
    local heat = getHydraulicHeat(pulseTractor, true, false, 0)
    equal(heat, 0, "Abbey towing generates no movement heat")
end
-- Even an authored actuator may be moved passively by terrain or chassis flex.
pulseTool.node.rotation[1] = 0.3
pulseTool.node.translation[2] = 0.3
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "actuator transforms alone are not proof of pump work")

pulse.spec_cylindered.adsPassiveToolMotion = true
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
pulse.spec_cylindered.adsPassiveToolMotion = nil
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "hold leakage is passive even through native setters")
Cylindered.setAbsoluteToolTranslation(pulse, pulseTool, 0.5)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "absolute automatic positioning retained")

pulse.isServer = false
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
pulse.isServer = true
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "client events cannot establish server activity")
pulseTractor.getIsADSExcluded = function() return true end
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
pulseTractor.getIsADSExcluded = function() return false end
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "excluded vehicle events ignored")

Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
g_time = g_time + ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.EVENT_WINDOW_MS
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "expired events cannot reheat a parked vehicle")
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
pulseTractor.spec_attacherJoints.attachedImplements = {}
sampleImplements(pulseTractor)
pulseTractor.spec_attacherJoints.attachedImplements = {{object = pulse, jointDescIndex = 1}}
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "detach discards pending strokes")
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
pulseTool.rotationAxis = 2
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "changed actuator configuration discards old strokes")
Cylindered.setToolRotation(pulse, pulseTool, 0.001, 100)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "new actuator configuration records fresh strokes")

-- Foldable emits before clearing direction at the end stop. Finished strokes
-- and clip-based folds must not depend on a still-active direction flag.
local fold = pulse.spec_foldable
fold.foldingParts = {{animationName = "fold", animCharSet = 0, animDuration = 1}}
fold.subFoldingStateVehicles = {}
fold.maxFoldAnimDuration = 1
pulse.getRealAnimationTime = pulse.getAnimationTime
sampleImplements(pulseTractor)
fold.foldMoveDirection = 1
Foldable.onUpdate(pulse, 16)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "fold cannot heat without animation progress")
pulse.animationTimes.fold = 1
Foldable.onUpdate(pulse, 16)
equal(fold.foldMoveDirection, 0, "fold clears direction at end stop")
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "completed folding stroke is retained")
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, false, "finished fold stops heating")
fold.foldMoveDirection = -1
pulse.animationTimes.fold = 0.5
Foldable.onUpdate(pulse, 16)
fold.foldMoveDirection = 1
pulse.animationTimes.fold = 1
Foldable.onUpdate(pulse, 16)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "fold reversal back to sampled time is retained")

-- Clip folding has no named AnimatedVehicle animation, but Foldable's time and
-- event still confirm the operation without sampling any world-space geometry.
fold.foldingParts = {{animCharSet = 7, animDuration = 1}}
local clipTime = 1
getAnimTrackTime = function() return clipTime end
sampleImplements(pulseTractor)
fold.foldMoveDirection = -1
clipTime = 0.9
Foldable.onUpdate(pulse, 16)
sampleImplements(pulseTractor)
equal(pulseSpec.isImplementOperating, true, "clip-based folding retained")

local hitchObject = makeObject(8, false)
local hitchTractor = makeVehicle(hitchObject, AttacherJoints.JOINTTYPE_IMPLEMENT)
local hitchSpec = hitchTractor.spec_AdvancedDamageSystem
local hitch = hitchTractor.spec_attacherJoints.attacherJoints[1]
-- Native ground following of lowered implements (heightNodes) moves the joint
-- alpha while driving without any lowering command.
hitch.moveAlpha = hitch.moveAlpha + 0.01
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, false, "uncommanded hitch alpha change is passive")
hitch.isMoving = true
hitch.moveAlpha = hitch.moveAlpha + 0.001
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, true, "slow commanded hitch stroke below former 0.05 threshold retained")
equal(hitchSpec.implements[2].workSource, "hitch", "hitch stroke source recorded")
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, false, "blocked hitch command without alpha progress is idle")
hitch.ads_holdDriftForced = true
hitch.moveAlpha = hitch.moveAlpha + 0.01
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, false, "hitch leakage is not powered work")
hitch.ads_holdDriftForced = nil
hitch.moveAlpha = hitch.moveAlpha - 0.01
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, true, "powered hitch movement resumes after drift")
-- Native strokes can finish and clear isMoving between snapshots; the native
-- lower command event bridges them. Ground following afterwards stays passive.
hitch.isMoving = false
ADS_VehicleState.onSetLowered(hitchObject, true)
hitch.moveAlpha = hitch.moveAlpha + 0.2
sampleImplements(hitchTractor)
equal(hitchSpec.isImplementOperating, true, "short lowering stroke between snapshots retained")
g_time = g_time + ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.EVENT_WINDOW_MS
for index = 1, 4 do
    hitch.moveAlpha = hitch.moveAlpha + (index % 2 == 0 and 0.02 or -0.02)
    sampleImplements(hitchTractor)
    equal(hitchSpec.isImplementOperating, false, "ground following after lowering is passive " .. index)
end
hitch.isMoving = true
hitchObject.isServer = false
ADS_VehicleState.onSetLowered(hitchObject, false)
hitchObject.isServer = true
equal(next(hitchSpec.hydraulicJointCommandCache), nil, "client lower events cannot establish server commands")
ADS_VehicleState.onSetLowered(hitchObject, true)
equal(hitchSpec.hydraulicJointCommandCache[hitchObject] ~= nil, true, "server lower event recorded")
hitchTractor.spec_attacherJoints.attachedImplements = {}
sampleImplements(hitchTractor)
equal(next(hitchSpec.hydraulicJointCommandCache), nil, "detach prunes lower commands")

-- Combine headers with AttacherJointControl damping move the cutter joint on
-- every bump while harvesting. Only manual or set-point commands are work.
local header = makeObject(2.224, false)
local combine = makeVehicle(header, AttacherJoints.JOINTTYPE_IMPLEMENT)
local combineSpec = combine.spec_AdvancedDamageSystem
local cutterJoint = combine.spec_attacherJoints.attacherJoints[1]
local headerControl = {jointDesc = cutterJoint, nextHeightDampingUpdateTime = 0, tiltController = {moveAlpha = 0.5}}
header.lowered = true
header.spec_attacherJointControl = headerControl
combine.getLastSpeed = function() return 6 end
sampleImplements(combine)
for index = 1, 6 do
    local sign = index % 2 == 0 and 1 or -1
    cutterJoint.moveAlpha = 0.5 + sign * 0.03
    headerControl.tiltController.moveAlpha = 0.5 + sign * 0.01
    -- Native damping also keeps the joint's isMoving flag untouched.
    cutterJoint.isMoving = true
    sampleImplements(combine)
    equal(combineSpec.isImplementOperating, false, "header damping while harvesting is passive " .. index)
    equal(combineSpec.operatingMass, 0, "header damping adds no motion mass " .. index)
end
local dampingHeat = getHydraulicHeat(combine, true, false, 0)
equal(dampingHeat, 0, "header damping generates no movement heat")
headerControl.nextHeightDampingUpdateTime = g_time + 100
cutterJoint.moveAlpha = cutterJoint.moveAlpha + 0.05
sampleImplements(combine)
equal(combineSpec.isImplementOperating, true, "manual header height command retained")
equal(combineSpec.implements[2].workSource, "jointControl", "header command source recorded")
equal(combineSpec.operatingMass, 2.224, "manual header stroke carries header mass")
headerControl.nextHeightDampingUpdateTime = g_time + 100
headerControl.tiltController.moveAlpha = 0.8
sampleImplements(combine)
equal(combineSpec.isImplementOperating, true, "manual header tilt retained")
headerControl.nextHeightDampingUpdateTime = g_time + 100
sampleImplements(combine)
equal(combineSpec.isImplementOperating, false, "header command without travel is idle")

-- Safety net for unknown passive sources: a stroke confirmed continuously
-- while driving is treated as passive until its signal drops once.
local guarded = makeObject(3, false)
local guardTractor = makeVehicle(guarded, AttacherJoints.JOINTTYPE_IMPLEMENT)
local guardSpec = guardTractor.spec_AdvancedDamageSystem
local guardJoint = guardTractor.spec_attacherJoints.attacherJoints[1]
local guardConfig = ADS_Config.VEHICLE_STATE.HYDRAULIC_STROKE_GUARD
local guardSamples = math.floor(guardConfig.MAX_CONTINUOUS_STROKE_MS / ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE)
local guardStep = 0
local function strokeGuardSample()
    guardStep = guardStep + 1
    guardJoint.moveAlpha = 0.5 + (guardStep % 2 == 0 and 0.01 or -0.01)
    sampleImplements(guardTractor)
end
local warnings = {}
local originalPrint = print
print = function(message)
    if tostring(message):find("Hydraulic stroke", 1, true) then warnings[#warnings + 1] = tostring(message) end
end
guardJoint.isMoving = true
for index = 1, guardSamples + 10 do
    strokeGuardSample()
    equal(guardSpec.isImplementOperating, true, "stationary long stroke is never suppressed " .. index)
end
guardTractor.getLastSpeed = function() return guardConfig.MIN_SPEED_KMH + 7 end
for index = 1, guardSamples do
    strokeGuardSample()
    equal(guardSpec.isImplementOperating, true, "stroke within the driving guard " .. index)
end
strokeGuardSample()
equal(guardSpec.isImplementOperating, false, "stroke beyond the driving guard is passive")
equal(guardSpec.operatingMass, 0, "suppressed stroke adds no motion mass")
equal(guardSpec.implements[2].isStrokeSuppressed, true, "suppression recorded in snapshot")
strokeGuardSample()
equal(guardSpec.isImplementOperating, false, "suppression holds while the signal persists")
print = originalPrint
equal(#warnings, 1, "suppressed stroke logged once")
guardJoint.isMoving = false
strokeGuardSample()
guardJoint.isMoving = true
strokeGuardSample()
equal(guardSpec.isImplementOperating, true, "a new stroke after the signal drops counts again")
ADS_Config.VEHICLE_STATE.HYDRAULIC_STROKE_GUARD = {MAX_CONTINUOUS_STROKE_MS = 0, MIN_SPEED_KMH = 0}
for index = 1, guardSamples + 2 do
    strokeGuardSample()
    equal(guardSpec.isImplementOperating, true, "disabled guard keeps strokes " .. index)
end
ADS_Config.VEHICLE_STATE.HYDRAULIC_STROKE_GUARD = guardConfig

-- JMZ moves a three-point hitch with isMoving=false. Exercise both clocks:
-- the pump must not depend on a recent attachment snapshot or vice versa.
do
    local modName = "FS25_ManualMachineHydraulicsControl"
    local settings = {linkageEnabled = true}
    g_modIsLoaded = {}
    FS25_ManualMachineHydraulicsControl = {ManualImplementFlowControlSettings = settings}
    dofile("scripts/compat/ADS_Compat.lua")
    dofile("scripts/compat/ADS_Compat_ManualMachineHydraulicsControl.lua")
    ADS_Compat.tryInstallAll()
    equal(ADS_Compat.sampleManualLinkage, nil, "JMZ not loaded: no observer")

    local tool = makeObject(2.2, false)
    tool.spec_wheels, tool.spec_cylindered, tool.spec_foldable = nil, nil, nil
    local carrier = makeVehicle(tool, AttacherJoints.JOINTTYPE_IMPLEMENT)
    local ads = carrier.spec_AdvancedDamageSystem
    local joint = carrier.spec_attacherJoints.attacherJoints[1]
    local held = {}
    carrier.spec_manualImplementFlowControl = {heldJoints = held}
    tool.getAttacherVehicle = function() return carrier end
    joint.index, joint.isMoving, joint.allowsLowering = 1, false, true
    joint.upperAlpha, joint.lowerAlpha, joint.moveTime = 0, 1, 3000
    joint.moveDown, joint.jointTransform = false, {z = -2}
    carrier.configFileName, carrier.rootNode = "data/vehicles/fendt/vario700/vario700.xml", {}
    local motor = {peakMotorPower = 174, maxRpm = 2200, getLastModulatedMotorRpm = function() return 2200 end}
    carrier.getMotor = function() return motor end
    carrier.setJointMoveDown = function() error("ADS must not lower a JMZ-controlled hitch") end
    ads.transmissionTemperature = 50
    localToLocal = function(node) return 0, 0, node.z or -1 end
    getWorldTranslation = function() return 0, 0, 0 end
    AdvancedDamageSystem.getVehicleCapability = function(_, name)
        return name == "hasWheels" or name == "hydraulicsEnabled"
    end
    ADS_Components.getComponentResource = function() return 1 end
    ADS_Consumables = nil
    local function pump(alpha, target, active, label, actualDt)
        joint.moveAlpha, held[1] = alpha, target
        ADS_Hydraulic.update(carrier, 200, actualDt)
        local state = ADS_Hydraulic.getState(carrier)
        equal(state.demandFlow > 0, active, label .. " demand")
        equal(state.consumers[1].isActive, active, label .. " lift")
        return state
    end
    local function snapshot(active, label)
        sampleImplements(carrier)
        equal(ads.isImplementOperating, active, label .. " activity")
        equal(ads.implements[2].workSource, active and "hitch" or nil, label .. " source")
    end
    pump(0.5, 0.5, false, "baseline")
    pump(0.4, 0.4, false, "similar fields without JMZ")
    snapshot(false, "similar fields without JMZ")
    g_modIsLoaded[modName] = true
    ADS_Compat = nil
    dofile("scripts/compat/ADS_Compat.lua")
    dofile("scripts/compat/ADS_Compat_ManualMachineHydraulicsControl.lua")
    ADS_Compat.tryInstallAll()
    equal(ADS_Compat.pendingCount, 0, "JMZ installed")
    pump(0.4, nil, false, "loaded attachment")
    snapshot(false, "loaded attachment")
    local up = pump(0.32, 0.32, true, "manual raise")
    equal(up.consumers[1].manualSource, "JMZ", "manual lift diagnostics")
    equal(up.consumers[1].direction, "up", "JMZ raises")
    equal(up.pumpFlow > 0, true, "pump supplies lift")
    pump(0.32, 0.32, false, "partial hold")
    snapshot(true, "short lift between snapshots")
    snapshot(false, "partial hold")
    local down = pump(0.4, 0.4, true, "manual lower")
    equal(down.consumers[1].direction, "down", "JMZ lowers despite moveDown=false")
    equal(down.demandFlow < up.demandFlow, true, "lowering uses normal return flow")
    snapshot(true, "manual lower")
    pump(0.9, 0.9, false, "position correction")
    snapshot(false, "correction has no operating mass")
    local slow = pump(0.85, 0.85, true, "resume after correction", 250)
    equal(math.abs(slow.demandFlow * 2 - up.demandFlow) < 0.001, true, "measured stroke per real second")
    carrier.spec_enterable = {controllerUserId = 32}
    pump(0.8, 0.8, false, "driver changed")
    snapshot(false, "new driver baseline")
    pump(0.75, 0.75, true, "new driver moves")
    pump(0.75, 0.75, false, "frozen position")
    ADS_Config.HYDRAULICS.SIMULATION.ENABLED = false
    ADS_Hydraulic.update(carrier, 200)
    ADS_Config.HYDRAULICS.SIMULATION.ENABLED = true
    pump(0.7, 0.7, false, "reset after simulation pause")
    pump(0.5, 0.5, false, "second correction")
    pump(0.6, 0.5, false, "passive displacement")
    pump(0.5, 0.5, false, "return to held height")
    held[2] = 0.7
    pump(0.7, nil, false, "another joint is controlled")
    snapshot(false, "ground following")
    joint.ads_holdDriftForced = true
    pump(0.8, 0.8, false, "leakage")
    snapshot(false, "leakage")
    joint.ads_holdDriftForced = nil
    tool.spec_attacherJointControl = {jointDesc = joint}
    pump(0.7, 0.7, false, "native height control owns this joint")
    snapshot(false, "native damping")
    tool.spec_attacherJointControl = nil
    settings.linkageEnabled = false
    pump(0.6, 0.6, false, "manual linkage disabled")
    snapshot(false, "manual linkage disabled")
    joint.isMoving = true
    pump(0.5, nil, true, "standard raise")
    snapshot(true, "standard raise")
    joint.isMoving = false
    settings.linkageEnabled = true
    joint.upperAlpha, joint.lowerAlpha = 1, 0
    pump(0.5, nil, false, "reversed baseline")
    equal(pump(0.6, 0.6, true, "reversed lift", 250).consumers[1].direction, "up", "reversed targets")
    ads.implements[2].mass = 100
    for i = 1, math.ceil(ADS_Config.HYDRAULICS.SIMULATION.PROTECTION.SECONDS * 5) + 2 do
        local alpha = 0.6 + i * 0.001
        local state = pump(alpha, alpha, true, "overload")
        equal(state.isOverloaded, true, "manual overload reaches relief")
        equal(state.isProtected, false, "no native cancellation")
    end
    pump(joint.moveAlpha, joint.moveAlpha, false, "overloaded hold")
    local replacement = makeObject(1.2, false)
    replacement.getAttacherVehicle = tool.getAttacherVehicle
    tool.getAttacherVehicle = function() return nil end
    carrier.spec_attacherJoints.attachedImplements[1].object = replacement
    pump(0.4, 0.4, false, "detached before attachment refresh")
    snapshot(false, "replacement baseline")
    pump(0.5, 0.5, false, "new implement cannot inherit previous target")
    equal(ads.hydraulicSimCache.jointAlpha[tool], nil, "old pump target pruned")
    equal(ads.hydraulicsMoveAlphaCache[tool], nil, "old attachment target pruned")
    pump(0.58, 0.58, true, "new implement moves")
    snapshot(true, "new implement moves")
    replacement.root = carrier
    local actuator = replacement.spec_cylindered.movingTools[1]
    actuator.move = 1
    moveHydraulics(replacement)
    joint.moveAlpha, held[1] = 0.62, 0.62
    sampleImplements(carrier)
    equal(ads.implements[2].workSource, "cylinders", "JMZ does not hide a second actuator")
    ADS_Hydraulic.update(carrier, 200)
    moveHydraulics(replacement)
    joint.moveAlpha, held[1] = 0.66, 0.66
    ADS_Hydraulic.update(carrier, 200)
    local lift, cylinder
    for _, consumer in ipairs(ads.hydraulicState.consumers) do
        if consumer.manualSource == "JMZ" then lift = consumer.demand end
        if consumer.functionId == "cylinders" then cylinder = consumer.demand end
    end
    equal(lift ~= nil and lift > 0 and cylinder ~= nil and cylinder > 0, true, "both consumers draw oil")
    equal(math.abs(ads.hydraulicState.demandFlow - lift - cylinder) < 0.001, true, "no double counting")

    -- Isolate the two real timers from unrelated physics and fuel samplers.
    local tick = ADS_VehicleState.updateVehicleStateSnapshot
    local pumpTimes, chainTimes = {}, {}
    for index = 1, 100 do
        local name = debug.getupvalue(tick, index)
        if name == nil then break end
        if name == "updateImplementChainState" then
            debug.setupvalue(tick, index, function(_, elapsed) table.insert(chainTimes, elapsed) end)
        elseif name:match("^update") then
            debug.setupvalue(tick, index, function() end)
        end
    end
    ADS_Hydraulic.update = function(_, dt, elapsed)
        equal(dt, 200, "native pump interval unchanged")
        table.insert(pumpTimes, elapsed)
    end
    ADS_VehicleState.updateFuelReadings = function() end
    carrier.isUnderRoof = function() return false end
    ads.updateVehicleStateTimerOne, ads.updateVehicleStateTimerTwo, ads.updateVehicleStateTimerThree = 0, 0, 0
    for _, dt in ipairs({100, 100, 150, 100, 150, 400, 200}) do tick(carrier, dt) end
    equal(table.concat(pumpTimes, ","), "200,250,150,400,200", "time between pump observations")
    equal(table.concat(chainTimes, ","), "600,400", "time between attachment observations")
end

print("ADS_ImplementHydraulicLoadTest: " .. checks .. " checks passed")

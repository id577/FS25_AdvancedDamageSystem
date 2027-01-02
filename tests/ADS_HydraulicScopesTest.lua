-- Local hydraulic effects, using vanilla Cylindered/AttacherJoints update loops.
-- Engine-only transforms, interpolation and registration are mocked.
-- Requires the local FS25 source reference under 1_other_data/fs25_decompile.
local checks = 0
local function equal(actual, expected, label)
    checks = checks + 1
    assert(actual == expected, label .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, label)
    checks = checks + 1
    assert(math.abs(actual - expected) < 0.000001, label .. ": " .. tostring(actual))
end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    getMovedLimitedValue = function(current, lower, upper, time, dt, raise)
        assert(time ~= 0, "native hitch interpolation would divide by zero")
        local delta = math.abs(lower - upper) * dt / time
        return math.clamp(current + (raise and -delta or delta), math.min(lower, upper), math.max(lower, upper))
    end
}
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_time = 0
Platform = {gameplay = {automaticAttach = false}}
SpecializationUtil = { raiseEvent = function() end }
getRotation = function(node) return unpack(node.rotation) end
setRotation = function(node, x, y, z) node.rotation = {x, y, z} end
getTranslation = function(node) return unpack(node.translation) end
setTranslation = function(node, x, y, z) node.translation = {x, y, z} end
setJointFrame = function() end
-- The engine dialect has `continue` elsewhere in these files. Load the actual
-- functions under test without parsing unrelated engine-specific functions.
local function loadNativeFunctions(filename, owner, names)
    local file = assert(io.open("1_other_data/fs25_decompile/scripts/vehicles/specializations/" .. filename, "r"))
    local content = file:read("*a"):gsub("\r\n", "\n")
    file:close()
    _G[owner] = {}
    for _, name in ipairs(names) do
        local chunk = assert(content:match("function " .. owner .. "[.:]" .. name .. "%b().-\nend"), name)
        assert(loadstring(chunk, owner .. "." .. name))()
    end
end
loadNativeFunctions("Cylindered.lua", "Cylindered", {
    "onUpdate", "getMovingToolMoveValue", "getMovingToolState", "setToolRotation", "setToolTranslation",
    "setToolAnimation", "setDirty", "updateAttacherJoints", "updateWheels", "updateRotationBasedLimits"
})
loadNativeFunctions("AttacherJoints.lua", "AttacherJoints", {"onUpdateTick", "setJointMoveDown"})
loadNativeFunctions("AttacherJointControl.lua", "AttacherJointControl", {"onPostAttach", "onPreDetach"})
AttacherJoints.updateActionEvents = function() end
AttacherJoints.JOINTTYPE_IMPLEMENT = 1
AttacherJoints.JOINTTYPE_TELEHANDLER = 9
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local M = ADS_VehiclePerformance
-- Independent behavior scenarios refresh the 100 ms sample explicitly.
-- Frequency regression cases below use raw native hooks between samples.
local function sampledCylinderedUpdate(v, dt)
    M.updateHydraulicHoldDriftStates(v)
    return Cylindered.onUpdate(v, dt)
end
local function sampledAttacherUpdate(v, dt)
    M.updateHydraulicHoldDriftStates(v)
    return AttacherJoints.onUpdateTick(v, dt)
end
local originalPrint, nativeErrors = print, 0
ADS_Config.DEBUG = true
print = function(...)
    local message = table.concat({...}, " ")
    if message:find("ERROR in original", 1, true) then nativeErrors = nativeErrors + 1 end
end

local function vehicle(hasEquipment)
    local v = {
        isServer = true, isClient = false,
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = {hasWorkEquipment = hasEquipment},
            adsDirtyFlag_breakdowns = 1
        },
        spec_cylindered = {
            movingTools = {}, nodesToMovingTools = {}, activeSamples = {},
            powerConsumingTimer = 0, cylinderedDirtyFlag = 2
        },
        spec_attacherJoints = {attacherJoints = {}, attachedImplements = {}},
        getRootVehicle = function(self) return self.root or self end,
        getIsADSExcluded = function() return false end,
        reconcileEffectLifecycle = function() end,
        getIsActive = function() return true end,
        getMovingToolMoveValue = Cylindered.getMovingToolMoveValue,
        updateEasyControl = function() end,
        updateDependentToolLimits = function() end,
        updateMovingToolSoundEvents = function() end,
        raiseDirtyFlags = function(self) self.dirty = (self.dirty or 0) + 1 end,
        updateAttacherJointRotationNodes = function() end,
        updateAttacherJointRotation = function() end,
        calculateAttacherJointMoveUpperLowerAlpha = function(self) return 0, self.lowerRange or 1 end,
        getAnimationTime = function(self) return self.animationTime or 0 end,
        setAnimationTime = function(self, _, value) self.animationTime = value end
    }
    M.initializeState(v)
    v.xmlValues = {}
    v.xmlFile = { getString = function(_, key, default)
        local value = v.xmlValues[key]
        if value == nil then return default end
        return value
    end, getValue = function() error("metadata must be read as authored strings") end }
    return v
end
local function tool(v, name, icon, channel, group)
    local t = {
        node = {rotation = {0, 0, 0}, translation = {0, 0, 0}},
        key = string.format("vehicle.cylindered.movingTools.movingTool(%d)", #v.spec_cylindered.movingTools),
        axisActionIcon = icon, controlGroupIndex = group or 0,
        move = 1, externalMove = 0, smoothedMove = 0,
        curRot = {0, 0, 0}, curTrans = {0, 0, 0}, rotationAxis = 1, translationAxis = 1,
        curAnimTime = 0, animName = "test", networkInterpolators = {},
        lastRotSpeed = 0, lastTransSpeed = 0, lastAnimSpeed = 0,
        dependentMovingTools = {}, dependentPartData = {}, dirtyFlag = 4
    }
    t[channel .. "Speed"] = 0.01
    table.insert(v.spec_cylindered.movingTools, t)
    v.spec_cylindered.nodesToMovingTools[t.node] = t
    v.xmlValues[t.key .. "#node"] = name
    v.xmlValues[t.key .. ".controls#iconName"] = icon
    return t
end
local function effect(v, name, value)
    equal(M.setDebugEffect(v, name, {value = value}), true, "debug effect applied: " .. name)
end
local function position(t, channel)
    return channel == "rot" and t.node.rotation[1] or t.node.translation[1]
end

local merlo = vehicle(true)
local boom = tool(merlo, "arm01Phys", "CRANE_ARM2_ROTATE_X", "rot")
local telescope = tool(merlo, "arm02Phys", "CRANE_ARM2_TRANSLATE", "trans")
local extension = tool(merlo, "arm03Phys", nil, "trans")
extension.move = 0
telescope.dependentMovingTools = {{movingTool = extension, speedScale = 1}}
local bucket = tool(merlo, "attacherPhys", "CRANE_ARM2_ROTATE_TOOL", "anim")
local cab = tool(merlo, "cabinFold", "GRABBER_ROTATE_Y", "rot")
local support = tool(merlo, "support", "IMPLEMENT_ATTACHER_TRANS", "trans")
local hitchShift = tool(merlo, "hitch", "CRANE_ARM1_ROTATE_X", "trans", 2)
merlo.xmlValues["vehicle.cylindered.movingTools.controlGroups.controlGroup(1)#name"] = "$l10n_controlGroup_blade"
merlo.spec_attacherJoints.attacherJoints = {
    {jointType = 1, bottomArm = {translationNode = hitchShift.node}},
    {jointType = 9, jointTransform = boom.node}
}
local roles = ADS_VehicleProfile.getHydraulicToolScopes(merlo)
equal(roles[boom], "workEquipment", "boom recognized despite loader coupling")
equal(roles[extension], "workEquipment", "dependent telescopic stage inherited")
equal(roles[cab], nil, "transport cab excluded")
equal(roles[support], nil, "support excluded")
equal(roles[hitchShift], "hitch", "real hitch node wins over crane icon")
equal(ADS_VehicleProfile.getHydraulicToolScopes(merlo), roles, "derived role cache reused")
local blade = tool(merlo, "blade", "CRANE_ARM1_ROTATE_X", "rot", 2)
local limitOnly = tool(merlo, "limitOnly", nil, "rot")
boom.dependentMovingTools = {{movingTool = limitOnly}}
roles = ADS_VehicleProfile.getHydraulicToolScopes(merlo)
equal(roles[blade], nil, "non-crane control group excludes reused crane icon")
equal(roles[limitOnly], nil, "limit-only dependency does not inherit boom role")

effect(merlo, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.5)
sampledCylinderedUpdate(merlo, 10)
near(position(boom, "rot"), 0.05, "boom half speed")
near(position(telescope, "trans"), 0.05, "telescope half speed")
near(position(extension, "trans"), 0.05, "unbound telescope half speed")
near(merlo.animationTime, 0.05, "work animation half speed")
near(position(cab, "rot"), 0.1, "cab unaffected")
near(position(support, "trans"), 0.1, "support unaffected")
near(position(hitchShift, "trans"), 0.1, "hitch shift unaffected by boom effect")
near(boom.rotSpeed, 0.01, "configured speed restored")
effect(merlo, "HYDRAULIC_SPEED_MODIFIER", -0.2)
sampledCylinderedUpdate(merlo, 10)
near(position(boom, "rot"), 0.09, "global and local multiply: 40 percent")
near(position(cab, "rot"), 0.18, "global still affects auxiliaries")
near(position(extension, "trans"), 0.09, "dependent stage scales once")

boom.rotAcceleration = 0.000001
boom.lastRotSpeed = 0.01
effect(merlo, "WORK_EQUIPMENT_SPEED_MODIFIER", -1)
local before = position(boom, "rot")
sampledCylinderedUpdate(merlo, 10)
near(position(boom, "rot"), before, "full stop clears residual accelerated velocity")
near(boom.lastRotSpeed, 0, "actual actuator velocity stopped")
near(boom.rotAcceleration, 0.000001, "acceleration restored")
near(position(extension, "trans"), 0.09, "dependent stage also stopped")
equal(M.removeDebugEffect(merlo, "WORK_EQUIPMENT_SPEED_MODIFIER"), true, "remove local effect")
equal(M.removeDebugEffect(merlo, "HYDRAULIC_SPEED_MODIFIER"), true, "remove global effect")
boom.rotAcceleration = nil
boom.rotSpeed = 0.02
sampledCylinderedUpdate(merlo, 10)
near(position(boom, "rot"), before + 0.2, "normal movement resumes with current speed")

-- Easy control has an independent end-point speed and bypasses tool speeds.
local easyVehicle = vehicle(true)
local target = tool(easyVehicle, "target", "CRANE_EC_TRANSLATE_Y", "trans")
easyVehicle.spec_cylindered.easyArmControl = {
    targetNodeY = target.node, targetNodeZ = target.node,
    moveSpeed = 0.02, moveAcceleration = 0.003,
    lastSpeedY = 0.02, lastSpeedZ = -0.02, state = true
}
effect(easyVehicle, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.5)
effect(easyVehicle, "HYDRAULIC_SPEED_MODIFIER", -0.2)
easyVehicle.updateEasyControl = function(self)
    local easy = self.spec_cylindered.easyArmControl
    near(easy.moveSpeed, 0.008, "easy control compound speed")
    near(easy.moveAcceleration, 0.0012, "easy control compound acceleration")
    near(easy.lastSpeedY, 0.008, "easy control previous speed limited")
end
sampledCylinderedUpdate(easyVehicle, 10)
near(easyVehicle.spec_cylindered.easyArmControl.moveSpeed, 0.02, "easy speed restored")
effect(easyVehicle, "WORK_EQUIPMENT_SPEED_MODIFIER", -1)
easyVehicle.updateEasyControl = function(self)
    equal(self.spec_cylindered.easyArmControl.state, false, "full stop bypasses easy solver")
    near(self.spec_cylindered.easyArmControl.lastSpeedZ, 0, "easy residual speed cleared")
end
sampledCylinderedUpdate(easyVehicle, 10)
equal(easyVehicle.spec_cylindered.easyArmControl.state, true, "easy mode restored")

local tractor = vehicle(false)
local mounted = tool(tractor, "loader", "CRANE_ARM2_ROTATE_X", "rot")
effect(tractor, "WORK_EQUIPMENT_SPEED_MODIFIER", -1)
sampledCylinderedUpdate(tractor, 10)
near(position(mounted, "rot"), 0.1, "outside component scope unaffected")
local attachment = vehicle(true)
attachment.root = merlo
local attachmentTool = tool(attachment, "grab", "GRABBER_ROTATE_Y", "rot")
effect(merlo, "WORK_EQUIPMENT_SPEED_MODIFIER", -1)
sampledCylinderedUpdate(attachment, 10)
near(position(attachmentTool, "rot"), 0.1, "root local effect does not spread to attachments")
local client = vehicle(true)
client.isServer = false
local clientTool = tool(client, "arm", "CRANE_ARM2_ROTATE_X", "rot")
local clientCalls = 0
M.applyHydraulicDamageToCylindered(client, function()
    clientCalls = clientCalls + 1
    near(clientTool.rotSpeed, 0.01, "client retains native interpolation speed")
end, 10)
equal(clientCalls, 1, "client interpolation delegated exactly once")

-- Native AttacherJoints uses both moveTime (raise) and moveDefaultTime (lower).
local lift = vehicle(true)
local function joint(jointType)
    return {jointType = jointType, moveDown = false, moveAlpha = 0.5,
        upperAlpha = 0, lowerAlpha = 1, moveTime = 1000, moveDefaultTime = 1000,
        allowsLowering = true, isMoving = true}
end
local hitch, loaderJoint = joint(1), joint(9)
do
    local original = Utils.getMovedLimitedValue
    for _, client in ipairs({false, true}) do
        local v, fixed, other = vehicle(true), joint(1), joint(9)
        if client then effect(v, "HYDRAULIC_SPEED_MODIFIER", -0.5) end
        v.isServer, v.isClient = not client, client
        v.spec_attacherJoints.samples = {}
        v.spec_attacherJoints.attacherJoints = {fixed, other}
        for i = 1, 2 do
            v.spec_attacherJoints.attachedImplements[i] = {
                jointDescIndex = i, object = {spec_attachable = {isHardAttached = false}}
            }
        end
        fixed.moveDown, v.lowerRange = true, 0
        sampledAttacherUpdate(v, 100)
        near(fixed.moveAlpha, 0, "collapsed travel settles at the only valid position")
        near(other.moveAlpha, client and 0.45 or 0.4, "second joint keeps its normal speed")
        fixed.moveDown = false
        sampledAttacherUpdate(v, 100)
        near(fixed.moveAlpha, 0, "raising with cached zero time is safe")
        fixed.moveDown, v.lowerRange = true, 1
        sampledAttacherUpdate(v, 100)
        near(fixed.moveAlpha, 0.1, "gravity lowering resumes when limits separate")
        equal(Utils.getMovedLimitedValue, original, "native interpolation restored")
        fixed.moveTime = 0
        local first, middle, last = M.applyHydraulicDamageToAttacher(v, function()
            local move = Utils.getMovedLimitedValue
            near(move(fixed.moveAlpha, 1, 0, 0, 100, false), fixed.moveAlpha, "zero duration holds position")
            equal(pcall(move, 0.75, 1, 0, 0, 100, false), false, "unrelated interpolation still reaches native")
            return 1, nil, 3
        end, 100)
        equal(first, 1, "guard keeps first result")
        equal(middle, nil, "guard keeps nil result")
        equal(last, 3, "guard keeps last result")
        local ok = pcall(M.applyHydraulicDamageToAttacher, v, function() error("unrelated") end, 100)
        equal(Utils.getMovedLimitedValue, original, "native interpolation restored after failure")
        if not client then equal(ok, false, "neutral hook propagates native errors") end
    end
    equal(nativeErrors, 1, "only deliberate modified hitch failure logged")
    nativeErrors = 0
end
lift.spec_attacherJoints.attacherJoints = {hitch, loaderJoint}
for i = 1, 2 do
    lift.spec_attacherJoints.attachedImplements[i] = {
        jointDescIndex = i, object = {spec_attachable = {isHardAttached = false}}
    }
end
effect(lift, "HITCH_SPEED_MODIFIER", -0.5)
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.45, "three-point raise half speed")
near(loaderJoint.moveAlpha, 0.4, "loader coupling unaffected")
near(hitch.moveTime, 1000, "raise time restored")
hitch.moveDown = true
lift.lowerRange = 0.8
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.55, "worn links do not slow the lowering")
near(hitch.moveTime, 800, "updated ground range retained at normal timing")
effect(lift, "HITCH_SPEED_MODIFIER", -1)
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.65, "failed links still lower the hitch")
equal(hitch.allowsLowering, true, "lowering capability restored")
hitch.moveDown = false
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.65, "three-point raising stops")
hitch.moveAlpha = 0.5
effect(lift, "HITCH_SPEED_MODIFIER", -0.5)
effect(lift, "HYDRAULIC_SPEED_MODIFIER", -0.2)
lift.lowerRange, hitch.lowerAlpha = nil, 1
hitch.moveTime = 1000
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.46, "global and hitch compound raise speed")
-- Pump flow alone slows the raise, and it compounds with the faults.
ADS_Hydraulic = {getFlowRatio = function(vehicle, id) return vehicle.flowRatios and vehicle.flowRatios[id] or 1 end}
effect(lift, "HITCH_SPEED_MODIFIER", 0)
effect(lift, "HYDRAULIC_SPEED_MODIFIER", 0)
lift.flowRatios = {lift = 0.5}
hitch.moveAlpha, hitch.moveTime = 0.5, 1000
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.45, "short pump flow halves the raise speed")
-- Smooth attachment completes inside onUpdateTick. The implement takes over
-- height control before the hydraulic wrapper restores temporary parameters.
for _, flow in ipairs({1, 0.5, 0}) do
    local v, j = vehicle(true), joint(1)
    local input = {isControllable = true}
    local plow = {
        spec_attachable = {attacherJoint = input, inputAttacherJoints = {input}},
        spec_attacherJointControl = {controls = {}},
        getInputAttacherJoints = function(self) return self.spec_attachable.inputAttacherJoints end,
        requestActionEventUpdate = function() end
    }
    local entry = {object = plow, jointDescIndex = 1, inputJointDescIndex = 1, attachingIsInProgress = true,
        attachingRotLimit = {0,0,0}, attachingTransLimit = {0,0,0},
        attachingRotLimitSpeed = {0,0,0}, attachingTransLimitSpeed = {0,0,0}}
    v.spec_attacherJoints = {attacherJoints = {j}, attachedImplements = {entry}}
    v.getAttacherJoints = function(self) return self.spec_attacherJoints.attacherJoints end
    v.getIsSmoothAttachUpdateAllowed = function() return true end
    v.postAttachImplement = function(self, implement)
        AttacherJointControl.onPostAttach(implement.object, self, 1, 1, false)
    end
    v.flowRatios = {lift = flow}
    sampledAttacherUpdate(v, 100)
    equal(j.allowsLowering, false, "plow controls height after attachment at flow " .. flow)
    j.moveAlpha, v.flowRatios.lift = 0.5, 0.5
    sampledAttacherUpdate(v, 100)
    near(j.moveAlpha, 0.5, "manual height retained")
    AttacherJointControl.onPreDetach(plow, v, entry)
    equal(j.allowsLowering, true, "detach restores native control")
    entry.object = {spec_attachable = {isHardAttached = false}}
    sampledAttacherUpdate(v, 100)
    near(j.moveAlpha, 0.45, "next ordinary implement still limited by pump flow")
end
effect(lift, "HYDRAULIC_SPEED_MODIFIER", -0.2)
hitch.moveAlpha, hitch.moveTime = 0.5, 1000
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.46, "flow ratio multiplies the fault performance")
lift.flowRatios = nil
ADS_Hydraulic = nil
effect(lift, "HITCH_SPEED_MODIFIER", -0.5)
hitch.moveAlpha, hitch.moveTime = 0.46, 1000
effect(lift, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.2)
lift.getTotalMass = function() return 8 end
lift.spec_attacherJoints.attachedImplements[1].object.getTotalMass = function() return 3 end
hitch.moveDown, hitch.ads_holdDriftForced = false, true
effect(lift, "HITCH_SPEED_MODIFIER", -1)
sampledAttacherUpdate(lift, 100)
near(hitch.moveAlpha, 0.46 + 0.1 * 0.15 * 0.2 * ((3.4 - 2.24) / 2.8),
    "command-speed fault does not block weight-dependent gravity drift")

-- Temporary parameters are restored on native failure; return tuples survive.
equal(nativeErrors, 0, "native update loops complete without errors")
local result, empty, last = M.applyHydraulicDamageToCylindered(merlo, function()
    return "result", nil, 3
end, 10)
equal(result, "result", "native first return")
equal(empty, nil, "native nil return")
equal(last, 3, "native final return")
M.applyHydraulicDamageToCylindered(merlo, function() error("test native error") end, 10)
near(boom.rotSpeed, 0.02, "speed restored on error")
M.applyHydraulicDamageToAttacher(lift, function() error("test native error") end, 10)
equal(hitch.allowsLowering, true, "hitch flags restored on error")
near(hitch.moveDefaultTime, 1000, "hitch timing restored on error")
equal(nativeErrors, 2, "only deliberately injected native failures logged")

-- Registry bounds, stable IDs, save and both stream paths use existing generic state.
equal(M.EffectRegistry.HYDRAULIC_SPEED_MODIFIER.registryId, 127, "old ID stable")
for _, name in ipairs({"WORK_EQUIPMENT_SPEED_MODIFIER", "HITCH_SPEED_MODIFIER"}) do
    equal(M.EffectRegistry[name].valueBounds.min, -1, "local minimum")
    equal(M.EffectRegistry[name].valueBounds.max, 0, "local maximum")
end
local saved = {}
local xml = {setValue = function(_, key, value) saved[key] = value end,
    getValue = function(_, key, default) return saved[key] or default end}
M.saveState(lift, xml, "ads")
local loaded = vehicle(true)
M.loadState(loaded, xml, "ads")
near(M.resolveEffect(loaded, "HITCH_SPEED_MODIFIER").value, -1, "local effect reloads")
effect(lift, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.3)
streamWriteString = function(stream, value) stream.value = value end
streamReadString = function(stream) return stream.value end
streamWriteBool = function(stream, value) stream.flag = value return value end
streamReadBool = function(stream) return stream.flag end
bitAND = function(a, b) return a == b and a or 0 end
local stream = {}
M.writeStream(lift, stream)
M.readStream(loaded, stream)
near(M.resolveEffect(loaded, "WORK_EQUIPMENT_SPEED_MODIFIER").value, -0.3, "initial stream local effect")
M.writeUpdateStream(lift, stream, 1)
M.readUpdateStream(loaded, stream)
near(M.resolveEffect(loaded, "HITCH_SPEED_MODIFIER").value, -1, "update stream local effect")
equal((lift.dirty or 0) > 0, true, "debug changes raise dirty flags")

-- Passive boom drift: native setters/network flags with a weight-only threshold.
getWorldTranslation = function(node) return unpack(node.worldPosition or {0, 0, 0}) end
localDirectionToWorld = function(node, x, y, z)
    local angle = node.rotation[1]
    return x, y * math.cos(angle) - z * math.sin(angle), y * math.sin(angle) + z * math.cos(angle)
end
localToWorld = function(node, x, y, z)
    local wx, wy, wz = getWorldTranslation(node)
    local dx, dy, dz = localDirectionToWorld(node, x, y, z)
    return wx + dx, wy + dy, wz + dz
end
local shapeMasses = {}
entityExists = function(node) return shapeMasses[node] ~= nil end
getMass = function(node) return shapeMasses[node] or 0 end
local drift = vehicle(true)
drift.getTotalMass = function() return 8 end
local arm = tool(drift, "mainArm", "CRANE_ARM2_ROTATE_X", "rot")
arm.move, arm.rotMin, arm.rotMax = 0, -2, 1
local mountPoint = {worldPosition = {0, 0, 4}}
local boomJoint = {jointType = 9, jointTransform = mountPoint}
local rearJoint = {jointType = 1}
arm.attacherJoints = {boomJoint}
drift.spec_attacherJoints.attacherJoints = {boomJoint, rearJoint}
local payload = {mass = 1.5, getTotalMass = function(self) return self.mass end}
local rearTool = {getTotalMass = function() return 20 end}
drift.spec_attacherJoints.attachedImplements = {
    {jointDescIndex = 1, object = payload}, {jointDescIndex = 2, object = rearTool}
}
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 1.5, "rear hitch excluded from payload")
local state = M.getWorkEquipmentHoldDriftState(drift, 0.2)
near(state.ownMassTons, 8, "native ton units")
near(state.loadMassTons, 1.9, "payload plus five percent own boom weight")
near(state.holdingMassTons, 2.24, "holding threshold decreases with severity")
near(state.speedRatio, 0, "light load still held")
effect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.2)
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), 0, "below-threshold boom stays still")
payload.mass = 2.5
state = M.getWorkEquipmentHoldDriftState(drift)
equal(state.speedRatio > 0, true, "loaded bucket crosses holding threshold")
local weakSpeed = state.speedRatio
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), weakSpeed, "native gravity creep at requested speed")
near(arm.lastRotSpeed, 0, "creep does not feed native control momentum")
equal(arm.networkPositionIsDirty, true, "passive position sent to clients")
equal(arm.networkDirtyNextFrame, true, "final pose sent on following frame")
local beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot") - beforeCreep, weakSpeed, "stable creep without double movement")
effect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.8)
state = M.getWorkEquipmentHoldDriftState(drift)
equal(state.speedRatio > weakSpeed, true, "same load drifts faster with stronger fault")
near(state.holdingMassTons, 0.56, "strong fault lowers balance point")
local strongSpeed = state.speedRatio
payload.mass = 10
equal(M.getWorkEquipmentHoldDriftState(drift).speedRatio > strongSpeed, true, "heavier payload increases creep")
near(M.getWorkEquipmentHoldDriftState(drift, 1).speedRatio, 0.15, "creep capped at fifteen percent")
near(M.getWorkEquipmentHoldDriftState(drift, 0).speedRatio, 0, "healthy boom never creeps")
payload.mass = 2.5

-- Control, folding and scripted positioning take priority over passive motion.
arm.move = -1
beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 10)
near(position(arm, "rot") - beforeCreep, -0.1, "commanded lifting has no added drift")
arm.move, arm.lastRotSpeed = 0, 0
arm.curTargetPosition, arm.curTargetDirection = 0.8, 1
beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 10)
near(position(arm, "rot") - beforeCreep, 0.1, "scripted movement not disturbed")
arm.curTargetPosition, arm.lastRotSpeed = nil, 0
drift.spec_foldable = {foldMoveDirection = 1}
beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), beforeCreep, "fold animation prevents creep")
drift.spec_foldable.foldMoveDirection = 0
drift.getFoldAnimTime = function() return 1 end
arm.foldMaxLimit = 0
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), beforeCreep, "transport fold range prevents creep")
drift.spec_foldable, drift.getFoldAnimTime = nil, nil
drift.getIsMovingToolActive = function() return false end
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), beforeCreep, "inactive configuration prevents creep")
drift.getIsMovingToolActive = nil
drift.getIsMotorStarted = function() return false end
sampledCylinderedUpdate(drift, 100)
equal(position(arm, "rot") > beforeCreep, true, "passive loss works with engine stopped")
arm.node.rotation[1], arm.curRot[1], arm.lastRotSpeed = 1, 1, 0
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), 1, "factory rotational limit respected")
mountPoint.worldPosition = {0, 0, -4}
arm.node.rotation[1], arm.curRot[1], arm.lastRotSpeed = 0, 0, 0
sampledCylinderedUpdate(drift, 100)
equal(position(arm, "rot") < 0, true, "reversed arm orientation still lowers")
equal(#ADS_VehicleProfile.getWorkEquipmentLiftTools(drift), 1, "only lifting axes creep")

-- Full commanded-speed failure does not prevent passive hydraulic leakage.
effect(drift, "WORK_EQUIPMENT_SPEED_MODIFIER", -1)
beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 100)
equal(position(arm, "rot") < beforeCreep, true, "passive drift independent of pump/control speed")
equal(M.removeDebugEffect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), true, "remove passive effect")
beforeCreep = position(arm, "rot")
sampledCylinderedUpdate(drift, 100)
near(position(arm, "rot"), beforeCreep, "effect removal stops leakage immediately")

-- Weak creep survives native per-frame precision and changes in frame rate.
effect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.2)
arm.rotSpeed = math.rad(15) / 1000
mountPoint.worldPosition = {0, 0, 4}
local expectedAngle = arm.rotSpeed * M.getWorkEquipmentHoldDriftState(drift).speedRatio * 1600
for _, step in ipairs({4, 8, 16}) do
    arm.node.rotation[1], arm.curRot[1], arm.lastRotSpeed = 0, 0, 0
    drift.spec_cylindered.adsHoldDriftRemainders = nil
    for frame = 1, 1600 / step do sampledCylinderedUpdate(drift, step) end
    equal(position(arm, "rot") > 0, true, "weak creep visible at " .. step .. "ms frame time")
    equal(math.abs(position(arm, "rot") - expectedAngle) <= 0.0001, true, "weak creep integrates full elapsed time")
end
arm.node.rotation[1], arm.curRot[1], arm.lastRotSpeed = 0, 0, 0
drift.spec_cylindered.adsHoldDriftRemainders = nil
sampledCylinderedUpdate(drift, 4)
equal(drift.spec_cylindered.adsHoldDriftRemainders[arm] > 0, true, "small unapplied delta retained")
payload.mass = 1
sampledCylinderedUpdate(drift, 4)
equal(drift.spec_cylindered.adsHoldDriftRemainders, nil, "balanced load clears integration residue")
payload.mass = 2.5
sampledCylinderedUpdate(drift, 4)
effect(drift, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.5)
arm.move = 1
sampledCylinderedUpdate(drift, 4)
equal(drift.spec_cylindered.adsHoldDriftRemainders, nil, "control input clears residue")
arm.move, arm.lastRotSpeed = 0, 0
sampledCylinderedUpdate(drift, 4)
equal(M.removeDebugEffect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT"), true, "remove weak drift")
sampledCylinderedUpdate(drift, 4)
equal(drift.spec_cylindered.adsHoldDriftRemainders, nil, "effect removal clears integration residue")

-- Dynamic objects include the vanilla transferred carrier mass exactly once.
local bale = {getMass = function() return 0.1 end, getDefaultMass = function() return 0.6 end,
    getAllowComponentMassReduction = function() return true end}
payload.spec_dynamicMountAttacher = {transferMass = true, dynamicMountAttacherTrigger = {},
    dynamicMountedObjects = {[bale] = bale}}
payload.mass = 1.5 -- 1t tool + transferred (0.6 - 0.1)t bale.
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 1.6, "transferred bale mass counted once")
payload.spec_dynamicMountAttacher.transferMass = false
bale.getMass = function() return 0.6 end
payload.mass = 1
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 1.6, "untransferred bale mass counted")
payload.spec_dynamicMountAttacher = nil
shapeMasses[100], shapeMasses[101] = 1.2, 0.8
drift.spec_logGrab = {grabs = {{dynamicMountedShapes = {[100] = {}, [101] = {}}}}}
drift.spec_woodHarvester = {attachedSplitShape = 100}
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 3, "held logs counted with duplicate shape removed")
shapeMasses[100] = nil
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 1.8, "deleted split shape ignored")
drift.spec_logGrab, drift.spec_woodHarvester = nil, nil
drift.spec_fellerBuncher = {mainGrab = {shapeId = 101}}
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 1.8, "feller buncher held tree counted")
payload.spec_wheels = {wheels = {{physics = {hasGroundContact = true}}}}
near(ADS_VehicleState.getWorkEquipmentLoadMass(drift), 0.8, "ground-supported implement excluded")
equal(M.getWorkEquipmentHoldDriftState(vehicle(false), 1), nil, "outside profile scope ignored")

-- New effect rides the same save, initial stream and update stream payload.
effect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.75)
M.saveState(drift, xml, "drift")
M.loadState(loaded, xml, "drift")
near(M.resolveEffect(loaded, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT").value, 0.75, "drift effect reloads")
M.writeStream(drift, stream)
M.readStream(loaded, stream)
near(M.resolveEffect(loaded, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT").value, 0.75, "drift initial stream")
effect(drift, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.9)
M.writeUpdateStream(drift, stream, 1)
M.readUpdateStream(loaded, stream)
near(M.resolveEffect(loaded, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT").value, 0.9, "drift update stream")
equal(nativeErrors, 2, "no unexpected native errors during passive drift tests")

-- Console diagnostics consume the same authoritative state getter.
dofile("scripts/ADS_ConsoleCommands.lua")
g_currentMission = {getIsServer = function() return true end}
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = drift
local previousPrint, diagnostic = print, ""
print = function(message) diagnostic = tostring(message) end
AdvancedDamageSystem.ConsoleCommands:workEquipmentDrift()
print = previousPrint
equal(diagnostic:find("payload=0.800t", 1, true) ~= nil, true, "console reports actual payload")
equal(diagnostic:find("holding threshold=", 1, true) ~= nil, true, "console reports balance point")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil

-- Ground stop uses tool/load body bounds, excludes chassis/rear hitch, and
-- budgets the final descent across every lift axis rather than jacking the root.
local groundVehicle = vehicle(true)
groundVehicle.getTotalMass = function() return 8 end
groundVehicle.rootNode = {worldPosition = {0, 5, 0}}
groundVehicle.components = {{node = groundVehicle.rootNode}}
local groundArm = tool(groundVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
groundArm.move, groundArm.rotMin, groundArm.rotMax = 0, -2, 2
local groundMount = {worldPosition = {0, 2, 4}}
local front = {jointType = 9, jointTransform = groundMount}
local rear = {jointType = 1}
groundArm.attacherJoints = {front}
groundVehicle.spec_attacherJoints.attacherJoints = {front, rear}
local bucketNode = {worldPosition = {0, 2, 3}}
local groundedRearNode = {worldPosition = {0, 0, -3}}
local bucketObject = {rootNode = bucketNode, components = {{node = bucketNode}},
    getTotalMass = function() return 3 end}
groundVehicle.spec_attacherJoints.attachedImplements = {
    {jointDescIndex = 1, object = bucketObject},
    {jointDescIndex = 2, object = {rootNode = groundedRearNode, getTotalMass = function() return 30 end}}
}
g_terrainNode = 900
local floorY, rayHitNode, terrainHeight = nil, 901, 0
local lastRayMask = nil
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, ROAD = 4}
getTerrainHeightAtWorldPos = function(_, x, _, z)
    if type(terrainHeight) == "function" then return terrainHeight(x, z) end
    return terrainHeight
end
raycastClosest = function(x, y, z, _, _, _, distance, name, context, mask)
    assert(mask == 7, "static terrain/road surface mask")
    lastRayMask = mask
    if floorY ~= nil and floorY <= y and floorY >= y - distance then
        context[name](context, rayHitNode, x, floorY, z, y - floorY, 0, 1, 0)
    end
end
local bottom, otherArm = 0.8, nil
local bodyBounds = {}
getRigidBodyAABB = function(node)
    if node == bucketNode then
        local y = bottom - 4 * (groundArm.node.rotation[1] + (otherArm ~= nil and otherArm.node.rotation[1] or 0))
        return -1, 1, y, y + 1, 2, 4
    end
    if bodyBounds[node] ~= nil then return unpack(bodyBounds[node]) end
    return nil
end
effect(groundVehicle, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.8)
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.8, "bottom of floating tool measured against terrain")
equal(state.isGroundSupported, false, "floating bucket not blocked by chassis or rear tool")
sampledCylinderedUpdate(groundVehicle, 10)
equal(position(groundArm, "rot") > 0, true, "floating bucket creeps normally")
groundArm.node.rotation[1], groundArm.curRot[1] = 0, 0
bottom = 0.015
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, true, "tool bottom touches ground while mount is two meters high")
near(state.speedRatio, 0, "ground support cancels passive speed")
groundVehicle.spec_cylindered.adsHoldDriftRemainders = {[groundArm] = 0.02}
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot"), 0, "grounded bucket cannot push vehicle upwards")
equal(groundVehicle.spec_cylindered.adsHoldDriftRemainders, nil, "contact clears pending creep")
near(groundVehicle.rootNode.worldPosition[2], 5, "vehicle chassis position untouched")

bottom = 0.12
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot"), (0.12 - 0.02) / 4, "large frame stops before ground penetration")
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.02, "final safe clearance maintained")
equal(state.isGroundSupported, true, "last safe step reaches ground-stop margin")
local stoppedPosition = position(groundArm, "rot")
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot"), stoppedPosition, "next frame stays stopped")
groundArm.move = -1
sampledCylinderedUpdate(groundVehicle, 10)
equal(position(groundArm, "rot") < stoppedPosition, true, "player can raise tool away from ground")
groundArm.move, groundArm.lastRotSpeed = 0, 0
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, false, "raising releases ground stop")

groundArm.node.rotation[1], groundArm.curRot[1] = 0, 0
otherArm = tool(groundVehicle, "secondArm", "CRANE_ARM1_ROTATE_X", "rot")
otherArm.move, otherArm.rotMin, otherArm.rotMax = 0, -2, 2
otherArm.attacherJoints = {front}
bottom = 0.12
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot") + position(otherArm, "rot"), (0.12 - 0.02) / 4,
    "multiple lift joints share the same remaining ground clearance")
groundArm.node.rotation[1], groundArm.curRot[1], otherArm.node.rotation[1], otherArm.curRot[1] = 0, 0, 0, 0

-- Raised concrete/road floors and uneven terrain are support surfaces too.
bottom, floorY = 1.015, 1
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, true, "raised static floor detected")
rayHitNode = bucketNode
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, false, "own bucket collision ignored")
rayHitNode, floorY = 901, nil
bottom = 0.09
terrainHeight = function(x, z) return x < 0 and z > 3 and 0.075 or 0 end
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, true, "corner on slope stops creep")
terrainHeight = 0

-- A grounded held load also stops the boom before its tool reaches the surface.
bottom = 1
local carriedNode = {worldPosition = {0, 1, 3}}
bodyBounds[carriedNode] = {-0.5, 0.5, 0.02, 0.8, 2, 3}
local carried = {nodeId = carriedNode, getMass = function() return 1 end}
bucketObject.spec_dynamicMountAttacher = {dynamicMountedObjects = {[carried] = carried}}
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, true, "grounded carried object stops floating fork")
bucketObject.spec_dynamicMountAttacher = nil
shapeMasses[200] = 1
bodyBounds[200] = {-1, 1, 0.02, 0.8, 2, 6}
groundVehicle.spec_logGrab = {grabs = {{dynamicMountedShapes = {[200] = {}}}}}
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, true, "grounded grabbed log stops crane")
groundVehicle.spec_logGrab = nil

-- Shovel pickup edges remain usable when physics does not return a body AABB.
local savedAABB = getRigidBodyAABB
getRigidBodyAABB = function() return nil end
bucketObject.spec_shovel = {shovelNodes = {{node = {worldPosition = {0, 0.02, 3}, rotation = {0, 0, 0}}, width = 2}}}
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isGroundSupported, true, "shovel edge fallback detects ground")
bucketObject.spec_shovel = nil
getRigidBodyAABB = savedAABB
bottom = 0.02
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = groundVehicle
previousPrint = print
print = function(message) diagnostic = tostring(message) end
AdvancedDamageSystem.ConsoleCommands:workEquipmentDrift()
print = previousPrint
equal(diagnostic:find("ground supported=true", 1, true) ~= nil, true, "console explains stopped drift")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil
equal(lastRayMask, 7, "surface probes exclude dynamic vehicles")
equal(nativeErrors, 2, "ground checks add no unexpected native errors")

-- A moving coupler belongs to the chassis compound on the Merlo. Its shared
-- body envelope must not stop a load that is still above the ground.
local coupler = tool(groundVehicle, "coupler", "CRANE_ARM2_ROTATE_TOOL", "rot")
coupler.move = 0
coupler.node.worldPosition = {0, 2, 4}
bodyBounds[coupler.node] = {-1, 1, 0, 2, -3, 4}
bottom = 0.4
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.4, "chassis compound envelope is excluded for coupler transforms")
equal(state.isGroundSupported, false, "grounded chassis cannot block elevated forks")

-- Ray origins above the underside used to accept obstructions up to 0.5m
-- higher as support beneath the load. A surface above it is not ground.
floorY = 0.7
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.4, "higher neighboring surface cannot become underside support")
floorY = nil

-- Refine a padded/rotated broad-phase envelope against actual collision
-- geometry, rejecting trigger shapes and unrelated bodies in the same ray.
local collider = {parent = bucketNode}
local sensor = {parent = bucketNode, isTrigger = true}
local unrelated = {parent = groundedRearNode}
getParent = function(node) return type(node) == "table" and node.parent or 0 end
getHasTrigger = function(node) return type(node) == "table" and node.isTrigger == true end
local function mockBodyRaycasts(callback)
    return function(x, y, z, dx, dy, dz, distance, name, context, mask)
        if name == "workEquipmentGroundRaycastCallback" then
            return raycastClosest(x, y, z, dx, dy, dz, distance, name, context, mask)
        end
        return callback(x, y, z, dx, dy, dz, distance, name, context, mask)
    end
end
local actualBottom, bodyRaycasts = 0.4, 0
raycastAll = mockBodyRaycasts(function(x, y, z, _, direction, _, length, name, context, mask)
    assert(direction == 1 and mask == nil, "underside query includes every body collision group")
    bodyRaycasts = bodyRaycasts + 1
    -- Native callbacks return true to continue reporting. Rejected terrain,
    -- sensors or neighboring actors can arrive before this body's underside.
    if not context[name](context, g_terrainNode, x, 0, z, 0, 0, 1, 0) then return end
    if not context[name](context, bucketNode, x, 0, z, 0, 0, -1, 0, 0, sensor) then return end
    if not context[name](context, groundedRearNode, x, 0, z, 0, 0, -1, 0, 0, unrelated) then return end
    local collisionBottom = actualBottom - 4 * (groundArm.node.rotation[1] + otherArm.node.rotation[1])
    assert(collisionBottom >= y and collisionBottom <= y + length, "ray spans the body")
    -- Compound-body hits need not arrive from bottom to top either.
    if not context[name](context, bucketNode, x, collisionBottom + 0.2, z,
        collisionBottom + 0.2 - y, 0, -1, 0, 0, collider) then return end
    context[name](context, bucketNode, x, collisionBottom, z, collisionBottom - y, 0, -1, 0, 0, collider)
end)
bottom = 0.015 -- Envelope sits 38.5cm below the actual collision underside.
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.4, "actual underside replaces misleading low body envelope")
equal(state.isGroundSupported, false, "load 40cm high does not stop at envelope contact")
equal(state.groundProbe.reference, "collision", "diagnostics identify refined collision probe")
equal(bodyRaycasts, 9, "near-ground refinement uses a bounded sampling grid")
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot") + position(otherArm, "rot"), (0.4 - 0.02) / 4,
    "refined final descent reaches actual underside margin across both lift axes")
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.02, "refined stop measures actual underside after descent")
local stoppedRotation = position(groundArm, "rot") + position(otherArm, "rot")
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot") + position(otherArm, "rot"), stoppedRotation,
    "refined ground support prevents further descent and vehicle lift")
groundArm.node.rotation[1], groundArm.curRot[1], otherArm.node.rotation[1], otherArm.curRot[1] = 0, 0, 0, 0
actualBottom = 0.015
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, true, "actual collision near ground still stops creep")
near(state.speedRatio, 0, "refined support preserves protection against jacking")
bodyRaycasts, bottom = 0, 1
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(bodyRaycasts, 0, "distant body avoids extra collision queries")
bottom, actualBottom = 0.015, 0.4
raycastAll = mockBodyRaycasts(function() end)
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, true, "missing underside hits retain conservative bounds fallback")
raycastAll = nil

-- Narrow forks use their native collision-node positions as extra samples.
local forkNode = {worldPosition = {0.37, 0.4, 3}}
bucketObject.spec_dynamicMountAttacher = {forks = {{node = forkNode}}}
raycastAll = mockBodyRaycasts(function(x, y, z, _, _, _, _, name, context)
    if math.abs(x - 0.37) < 0.000001 then
        context[name](context, bucketNode, x, 0.4, z, 0.4 - y, 0, -1, 0, 0, collider)
    end
end)
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
near(state.groundClearance, 0.4, "thin fork underside detected between envelope grid points")
equal(state.isGroundSupported, false, "thin fork correction releases false ground stop")
bucketObject.spec_dynamicMountAttacher, raycastAll = nil, nil

AdvancedDamageSystem.ConsoleCommands._overrideVehicle = groundVehicle
previousPrint = print
print = function(message) diagnostic = tostring(message) end
AdvancedDamageSystem.ConsoleCommands:workEquipmentDrift()
print = previousPrint
equal(diagnostic:find("limiting probe=", 1, true) ~= nil, true, "console identifies the limiting ground reference")
equal(diagnostic:find("joints at limit=", 1, true) ~= nil, true, "console distinguishes native rotation limits from ground support")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil

-- A tilted pallet corner can touch the ground while every sampled vertical
-- ray sees its underside 12.8cm higher. Exact overlap must find that corner.
local cornerHeight, cornerX, cornerZ, overlapQueries = 0.015, 0.7, 3.4, 0
local function collisionCornerY()
    return cornerHeight - 4 * (groundArm.node.rotation[1] + otherArm.node.rotation[1])
end
raycastAll = mockBodyRaycasts(function(x, y, z, _, _, _, _, name, context)
    local h = collisionCornerY() + 0.113
    context[name](context, bucketNode, x, h, z, h - y, 0, -1, 0, 0, collider)
end)
overlapBox = function(x, y, z, rx, ry, rz, ex, ey, ez, name, context, mask, dynamics, kinematics, statics, exact)
    assert(rx == 0 and ry == 0 and rz == 0 and mask == nil, "world-axis body envelope")
    assert(dynamics and kinematics and not statics and exact, "precise dynamic/kinematic shape geometry")
    overlapQueries = overlapQueries + 1
    if not context[name](context, sensor) then return end
    if not context[name](context, unrelated) then return end
    local h = collisionCornerY()
    if cornerX >= x - ex and cornerX <= x + ex and h >= y - ey and h <= y + ey
        and cornerZ >= z - ez and cornerZ <= z + ez then context[name](context, collider) end
end
bottom = -0.15
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, true, "tilted corner contact stops despite higher ray hits")
equal(state.groundProbe.reference, "collision corner", "contact diagnostics identify exact corner")
equal(state.groundClearance <= cornerHeight and state.groundClearance > cornerHeight - 0.002, true,
    "bottom query conservatively locates actual geometry within tolerance")
equal(math.abs(state.groundProbe.x - cornerX) <= 0.002 and math.abs(state.groundProbe.z - cornerZ) <= 0.002,
    true, "terrain check is localized under the supporting corner")
equal(overlapQueries <= 37, true, "body geometry search has a fixed query bound")
sampledCylinderedUpdate(groundVehicle, 1000)
near(position(groundArm, "rot") + position(otherArm, "rot"), 0, "corner contact cannot press boom below floor")

cornerHeight = 0.4
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, false, "actual elevated corner is not blocked by padded envelope")
equal(state.groundClearance > 0.398 and state.groundClearance <= 0.4, true,
    "elevated corner height comes from precise geometry")
cornerHeight = 0.12
sampledCylinderedUpdate(groundVehicle, 1000)
equal(collisionCornerY() >= 0.02 and collisionCornerY() <= 0.022, true,
    "large frame budgets descent to true corner instead of sampled underside")
local cornerStopPosition = position(groundArm, "rot") + position(otherArm, "rot")
sampledCylinderedUpdate(groundVehicle, 1000)
equal(collisionCornerY() >= 0.02, true, "successive corner queries cannot cross the support surface")
equal(position(groundArm, "rot") + position(otherArm, "rot") - cornerStopPosition < 0.0005,
    true, "corner-query tolerance cannot produce significant extra creep")
groundArm.node.rotation[1], groundArm.curRot[1], otherArm.node.rotation[1], otherArm.curRot[1] = 0, 0, 0, 0

-- Wheel unloading is an independent safety signal. Only the previous passive
-- step may be rolled back; player commands retain full native control.
groundVehicle.spec_wheels = {wheels = {}}
for _ = 1, 4 do
    table.insert(groundVehicle.spec_wheels.wheels, {physics = {hasGroundContact = true, wheelShapeCreated = true}})
end
cornerHeight = 0.4
sampledCylinderedUpdate(groundVehicle, 10)
equal(position(groundArm, "rot") + position(otherArm, "rot") > 0, true, "supported machine can still creep above floor")
equal(groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations ~= nil, true, "last passive poses retained transiently")
groundVehicle.spec_wheels.wheels[1].physics.hasGroundContact = false
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isWheelSupportLost, true, "wheel contact loss near tool ground stops passive descent")
near(state.speedRatio, 0, "wheel safety overrides erroneous positive ray clearance")
equal(state.missingSupportWheels, 1, "lost wheel count reported")
equal(state.knownSupportWheels, 4, "known physical wheel count reported")
sampledCylinderedUpdate(groundVehicle, 10)
near(position(groundArm, "rot") + position(otherArm, "rot"), 0, "wheel loss undoes only last passive step")
equal(groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations, nil, "rollback poses cleared after one use")
equal(groundVehicle.spec_cylindered.adsHoldDriftRemainders, nil, "wheel loss clears pending descent")
sampledCylinderedUpdate(groundVehicle, 10)
near(position(groundArm, "rot") + position(otherArm, "rot"), 0,
    "continuing wheel loss cannot repeat rollback or descent")
groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations = {[groundArm] = 0.5}
groundArm.move = -1
sampledCylinderedUpdate(groundVehicle, 10)
equal(position(groundArm, "rot") < 0, true, "player raises the tool while wheel safety is active")
equal(groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations, nil, "player command discards rollback history")
groundArm.move, groundArm.lastRotSpeed = 0, 0
groundArm.node.rotation[1], groundArm.curRot[1] = 0, 0
groundVehicle.spec_wheels.wheels[1].physics.hasGroundContact = true
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).speedRatio > 0, true, "restored wheel support releases safety stop")
groundVehicle.spec_wheels.wheels[1].physics.hasGroundContact = false
bottom, cornerHeight = 1, 1
equal(M.getWorkEquipmentHoldDriftState(groundVehicle).isWheelSupportLost, false,
    "wheel guard is restricted to equipment near a support surface")
bottom, cornerHeight = -0.15, 0.4
for _, wheel in ipairs(groundVehicle.spec_wheels.wheels) do wheel.physics.wheelShapeCreated = false end
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.knownSupportWheels, 0, "wheel shapes still being created are not treated as lost contacts")
equal(state.isWheelSupportLost, false, "startup wheel state cannot block normal drift")
for _, wheel in ipairs(groundVehicle.spec_wheels.wheels) do wheel.physics.wheelShapeCreated = true end
effect(groundVehicle, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0)
groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations = {[groundArm] = 0.5}
sampledCylinderedUpdate(groundVehicle, 10)
equal(groundVehicle.spec_cylindered.adsHoldDriftPreviousRotations, nil, "removing effect clears passive rollback state")
effect(groundVehicle, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.8)
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = groundVehicle
previousPrint = print
print = function(message) diagnostic = tostring(message) end
AdvancedDamageSystem.ConsoleCommands:workEquipmentDrift()
print = previousPrint
equal(diagnostic:find("wheel support lost=true", 1, true) ~= nil, true, "console explains wheel safety stop")
equal(diagnostic:find("wheels without contact=1/4", 1, true) ~= nil, true, "console lists missing wheel contacts")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil
equal(nativeErrors, 2, "corner queries and passive rollback cause no native errors")

-- Surface rays must continue after own geometry/trigger hits too, otherwise a
-- raised platform disappears beneath the load and the terrain becomes support.
local previousRaycastAll = raycastAll
raycastAll = function(x, y, z, dx, dy, dz, distance, name, context, mask)
    if name == "workEquipmentGroundRaycastCallback" then
        if not context[name](context, bucketNode, x, y - 0.001, z, 0.001, 0, 1, 0) then return end
        if not context[name](context, sensor, x, y - 0.002, z, 0.002, 0, 1, 0) then return end
        if y >= 1 and y - distance <= 1 then
            if not context[name](context, 901, x, 1, z, y - 1, 0, 1, 0) then return end
        end
        if y >= 0.8 and y - distance <= 0.8 then context[name](context, 902, x, 0.8, z, y - 0.8, 0, 1, 0) end
        return
    end
    return previousRaycastAll(x, y, z, dx, dy, dz, distance, name, context, mask)
end
bottom, cornerHeight = 1, 1.015
state = M.getWorkEquipmentHoldDriftState(groundVehicle)
equal(state.isGroundSupported, true, "own shapes cannot hide raised platform contact")
near(state.groundProbe.groundHeight, 1, "highest valid surface is used regardless of callback order")
equal(state.groundProbe.reference, "collision corner", "platform contact uses the actual supporting corner")

-- Rear hitch uses the same weight balance, but actual implement-wheel contact
-- halves the effective load. Native commands and serialization are exercised together.
g_terrainNode, g_currentMission, raycastAll, raycastClosest, overlapBox, getRigidBodyAABB = nil, nil, nil, nil, nil, nil
local nativeFile = assert(io.open("1_other_data/fs25_decompile/scripts/vehicles/specializations/AttacherJoints.lua", "r"))
local nativeSource = nativeFile:read("*a"):gsub("\r\n", "\n")
nativeFile:close()
local lowerEvents = 0
VehicleLowerImplementEvent = {sendEvent = function() lowerEvents = lowerEvents + 1 end}
local function rearVehicle()
    local v = vehicle(true)
    v.spec_attacherJoints.samples = {}
    v.getTotalMass = function() return 10 end
    v.setJointMoveDown = AttacherJoints.setJointMoveDown
    v.getImplementIndexByJointDescIndex = function(self, index)
        for i, entry in ipairs(self.spec_attacherJoints.attachedImplements) do
            if entry.jointDescIndex == index then return i end
        end
    end
    local j = joint(1)
    j.attacherJointDirection, j.moveAlpha, j.isMoving = -1, 0, false
    local object = {mass = 3, uniqueId = "rear-implement-a", id = 101,
        spec_attachable = {isHardAttached = false}, spec_wheels = {wheels = {
            {physics = {hasGroundContact = false, wheelShapeCreated = true}},
            {physics = {hasGroundContact = false, wheelShapeCreated = true}}}},
        getUniqueId = function(self) return self.uniqueId end,
        getTotalMass = function(self, ownOnly) assert(ownOnly) return self.mass end,
        getIsUnfolded = function(self) return not self.folded end,
        setLowered = function(self, lowered) self.lowered = lowered end}
    v.spec_attacherJoints.attacherJoints = {j}
    v.spec_attacherJoints.attachedImplements = {{jointDescIndex = 1, object = object}}
    return v, j, object
end
local hv, hj, hi = rearVehicle()
local holdHandler = M.EffectRegistry.HYDRAULIC_HOLD_DRIFT_EFFECT.handler
effect(hv, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.2)
holdHandler.apply(hv, {value = 0.2}, holdHandler)
state = M.getHitchHoldDriftState(hv, 1)
near(state.loadMassTons, 3.5, "hitch counts implement and approved own-linkage allowance")
near(state.holdingMassTons, 2.8, "hitch shares severity-dependent holding threshold")
near(state.speedRatio, 0.006, "hitch weight balance matches boom model")
equal(state.supportWheelCount, 0, "raised gauge wheels are not support")
M.updateActiveFunctions(hv, 100)
equal(hj.moveDown, false, "server starts passive descent while keeping the raised command")
equal(lowerEvents, 0, "passive descent does not send a native lower command")
effect(hv, "HITCH_SPEED_MODIFIER", -1)
sampledAttacherUpdate(hv, 100)
near(hj.moveAlpha, 0.0006, "native lowering follows weight ratio despite commanded-speed stop")
hi.spec_wheels.wheels[1].physics.hasGroundContact = true
state = M.getHitchHoldDriftState(hv, 1)
equal(state.supportWheelCount, 1, "only physically touching implement wheels counted")
near(state.loadMassTons, 1.75, "grounded gauge wheel halves the whole carried load")
near(state.speedRatio, 0, "halved light load is held at weak severity")
local heldAlpha = hj.moveAlpha
sampledAttacherUpdate(hv, 1000)
near(hj.moveAlpha, heldAlpha, "halved light load pauses the native stroke mid-travel")
equal(hj.allowsLowering, true, "native joint ability restored after paused passive tick")
hi.spec_wheels.wheels[1].physics.hasGroundContact = false
sampledAttacherUpdate(hv, 100)
equal(hj.moveAlpha > heldAlpha, true, "losing gauge-wheel contact resumes weight-dependent drift")
hi.mass = 0.5
heldAlpha = hj.moveAlpha
sampledAttacherUpdate(hv, 1000)
near(hj.moveAlpha, heldAlpha, "lighter load below holding threshold pauses mid-stroke")
hi.mass = 6
state = M.getHitchHoldDriftState(hv, 1)
near(state.speedRatio, 0.03, "heavier load increases drift up to severity-scaled cap")
hi.folded = true
sampledAttacherUpdate(hv, 1000)
near(hj.moveAlpha, heldAlpha, "folding pauses an already forced stroke instead of normal-speed lowering")
hi.folded = false
effect(hv, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
holdHandler.remove(hv, holdHandler)
holdHandler.apply(hv, {value = 0.9}, holdHandler)
sampledAttacherUpdate(hv, 100)
equal(hj.moveAlpha > heldAlpha and hj.ads_holdDriftForced, true, "severity refresh keeps forced motion and position")

local frontJoint = joint(1)
frontJoint.attacherJointDirection = 1
local loaderCoupling = joint(9)
local trailerCoupling = joint(2)
hv.spec_attacherJoints.attacherJoints[2], hv.spec_attacherJoints.attacherJoints[3], hv.spec_attacherJoints.attacherJoints[4] =
    frontJoint, loaderCoupling, trailerCoupling
for i = 2, 4 do
    table.insert(hv.spec_attacherJoints.attachedImplements, {jointDescIndex = i, object = {
        spec_attachable = {isHardAttached = false}, getTotalMass = function() return 100 end}})
end
equal(M.getHitchHoldDriftState(hv, 2), nil, "front hitch excluded from rear hold circuit")
equal(M.getHitchHoldDriftState(hv, 3), nil, "loader couplings excluded")
equal(M.getHitchHoldDriftState(hv, 4), nil, "trailer couplings excluded")
near(M.getHitchHoldDriftState(hv, 1).payloadMassTons, 6, "other coupling loads cannot affect rear holding mass")

-- Save and stream carry paused alpha, identity and authoritative speed through
-- the existing string envelope. Rear attachments may finish loading later.
hi.spec_wheels.wheels[1].physics.hasGroundContact = true
hi.folded = true
sampledAttacherUpdate(hv, 10)
hj.moveAlpha = 0.4
sampledAttacherUpdate(hv, 10)
M.saveState(hv, xml, "hitch")
local reload, reloadJoint, reloadImpl = rearVehicle()
M.loadState(reload, xml, "hitch")
reloadJoint.moveDown, reloadJoint.moveAlpha = false, 1
reloadImpl.spec_wheels.wheels[1].physics.hasGroundContact = true
reloadImpl.folded = true
sampledAttacherUpdate(reload, 10)
near(reloadJoint.moveAlpha, 0.4, "save restores supported mid-stroke pose after native attachment load")
equal(reloadJoint.ads_holdDriftForced, true, "save restores passive control ownership")
local client, clientJoint, clientImpl = rearVehicle()
client.isServer, client.isClient = false, true
clientImpl.uniqueId = "different-client-local-guid"
clientImpl.spec_wheels.wheels[1].physics.hasGroundContact = false
clientJoint.moveDown, clientJoint.moveAlpha = false, 1
M.writeStream(hv, stream)
M.readStream(client, stream)
sampledAttacherUpdate(client, 100)
near(clientJoint.moveAlpha, 0.4, "initial stream restores server pose using network object identity")
near(client.spec_AdvancedDamageSystem.hitchHoldDriftStates[1].speedRatio, 0,
    "client obeys supported server speed despite locally airborne wheel")
hi.spec_wheels.wheels[1].physics.hasGroundContact = false
hi.folded = false
hi.mass = 6
sampledAttacherUpdate(hv, 100)
M.writeUpdateStream(hv, stream, 1)
M.readUpdateStream(client, stream)
local serverAlpha = hj.moveAlpha
sampledAttacherUpdate(client, 100)
equal(clientJoint.moveAlpha > serverAlpha, true, "client extrapolates only server-approved passive speed")
M.loadState(reload, {getValue = function() return "v5h,999999999999999999999999,x,0,0.5,0.1,1,1;v5h,1,x,0,nan,0.1,1,1" end}, "bad")
equal(next(reload.spec_AdvancedDamageSystem.hitchHoldDriftStates), nil, "malformed pose records rejected safely")
M.loadState(reload, {getValue = function() return "" end}, "legacy")
equal(next(reload.spec_AdvancedDamageSystem.hitchHoldDriftStates), nil, "legacy saves default to native hitch poses")

local deferred, deferredJoint, deferredImpl = rearVehicle()
M.loadState(deferred, xml, "hitch")
deferred.spec_attacherJoints.attachedImplements = {}
sampledAttacherUpdate(deferred, 10)
equal(deferred.spec_AdvancedDamageSystem.hitchHoldRestorePending[1], true,
    "pending saved pose survives ticks before attachments finish restoring")
deferred.spec_attacherJoints.attachedImplements = {{jointDescIndex = 1, object = deferredImpl}}
deferredJoint.moveDown = false
deferredImpl.spec_wheels.wheels[1].physics.hasGroundContact = true
deferredImpl.folded = true
sampledAttacherUpdate(deferred, 10)
near(deferredJoint.moveAlpha, 0.4, "late attachment restoration applies its original saved pose")

local groundHitch, groundHitchJoint, groundHitchImpl = rearVehicle()
groundHitchImpl.mass = 6
groundHitchImpl.rootNode = {worldPosition = {0, 1, -3}}
groundHitchJoint.jointTransform = {worldPosition = {0, 1, -2}}
groundHitchJoint.upperRotationOffset, groundHitchJoint.lowerRotationOffset = 0, 0
groundHitchImpl.spec_attachable.attacherJoint = {upperRotationOffset = 0, lowerRotationOffset = 0}
local hitchBottom = 0.12
g_terrainNode = 900
getTerrainHeightAtWorldPos = function() return 0 end
getRigidBodyAABB = function(node)
    if node == groundHitchImpl.rootNode then
        local h = hitchBottom - groundHitchJoint.moveAlpha
        return -1, 1, h, h + 1, -4, -2
    end
end
effect(groundHitch, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
holdHandler.apply(groundHitch, {value = 0.9}, holdHandler)
M.updateActiveFunctions(groundHitch, 100)
sampledAttacherUpdate(groundHitch, 1000)
near(groundHitchJoint.moveAlpha, 0.1, "large hitch tick stops at remaining physical ground clearance")
sampledAttacherUpdate(groundHitch, 1000)
near(groundHitchJoint.moveAlpha, 0.1, "grounded hitch does not drive further into support")
groundHitch:setJointMoveDown(1, false, false)
sampledAttacherUpdate(groundHitch, 1000)
near(groundHitchJoint.moveAlpha, 0, "manual hitch raise releases physical ground stop")
groundHitch.spec_wheels = {wheels = {{physics = {hasGroundContact = true, wheelShapeCreated = true}}}}
M.updateActiveFunctions(groundHitch, 100)
sampledAttacherUpdate(groundHitch, 100)
equal(groundHitchJoint.moveAlpha > 0, true, "ground hitch continues when vehicle wheels are supported")
groundHitch.spec_wheels.wheels[1].physics.hasGroundContact = false
sampledAttacherUpdate(groundHitch, 100)
near(groundHitchJoint.moveAlpha, 0, "vehicle-wheel unloading rolls back last passive hitch step")
near(groundHitch.spec_AdvancedDamageSystem.hitchHoldDriftStates[1].speedRatio, 0,
    "wheel safety pause is published to clients")
groundHitchImpl.spec_wheels.wheels[1].physics.hasGroundContact = true
groundHitchImpl.spec_wheels.wheels[1].physics.wheelShapeCreated = false
equal(M.getHitchHoldDriftState(groundHitch, 1).supportWheelCount, 0,
    "uncreated implement wheel shapes cannot claim physical support")
g_terrainNode, getRigidBodyAABB = nil, nil

-- Native player raising takes precedence, and changing attachments invalidates
-- saved or cached poses even when they use the same joint index.
effect(hv, "HITCH_SPEED_MODIFIER", 0)
hv:setJointMoveDown(1, false, false)
heldAlpha = hj.moveAlpha
sampledAttacherUpdate(hv, 100)
equal(hj.moveAlpha < heldAlpha, true, "native manual raise overrides passive hold ownership")
equal(hj.ads_holdDriftForced, false, "manual raise clears forced mode")
hi.uniqueId = "replacement-implement"
M.loadState(hv, xml, "hitch")
effect(hv, "HITCH_SPEED_MODIFIER", 0)
hj.moveDown, hj.moveAlpha = true, 0.8
hi.spec_wheels.wheels[1].physics.hasGroundContact = false
sampledAttacherUpdate(hv, 10)
equal(hj.moveAlpha > 0.8, true, "saved alpha cannot be applied to a different attached implement")
effect(hv, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0)
sampledAttacherUpdate(hv, 10)
equal(next(hv.spec_AdvancedDamageSystem.hitchHoldDriftStates), nil, "inactive effect removes persistent control snapshots")
equal(hj.ads_holdDriftForced, nil, "inactive effect clears temporary forced state")

g_currentMission = {getIsServer = function() return true end}
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = client
client.isServer = true
previousPrint = print
print = function(message) diagnostic = tostring(message) end
AdvancedDamageSystem.ConsoleCommands:hitchHoldDrift()
print = previousPrint
equal(diagnostic:find("implement support wheels touching=0", 1, true) ~= nil, true,
    "hitch diagnostics expose actual gauge wheel contact count")
equal(diagnostic:find("holding threshold=", 1, true) ~= nil, true, "hitch diagnostics expose weight balance")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil
-- Native hooks integrate cached data without repeating mass or surface queries.
local sampled, sampledJoint, sampledImpl = rearVehicle()
sampledImpl.mass, sampledImpl.rootNode = 6, {worldPosition = {0, 2, -3}}
local sampledArm = tool(sampled, "mainArm", "CRANE_ARM2_ROTATE_X", "rot")
sampledArm.move, sampledArm.rotMin, sampledArm.rotMax = 0, -2, 2
sampledArm.rotSpeed = math.rad(15) / 1000
local frontLoad = {rootNode = {worldPosition = {0, 2, 3}}, mass = 4, spec_attachable = {isHardAttached = true}}
local frontJoint = {jointType = 9, jointTransform = {worldPosition = {0, 2, 3}}}
sampledArm.attacherJoints = {frontJoint}
sampled.spec_attacherJoints.attacherJoints[2] = frontJoint
sampled.spec_attacherJoints.attachedImplements[2] = {jointDescIndex = 2, object = frontLoad}
local massQueries, groundQueries = 0, 0
frontLoad.getTotalMass = function(self) massQueries = massQueries + 1 return self.mass end
sampledImpl.getTotalMass = frontLoad.getTotalMass
g_terrainNode = 900
getTerrainHeightAtWorldPos = function() return 0 end
getRigidBodyAABB = function(node)
    groundQueries = groundQueries + 1
    if node == frontLoad.rootNode then return -1, 1, 2, 3, 2, 4 end
    if node == sampledImpl.rootNode then return -1, 1, 2, 3, -4, -2 end
end
effect(sampled, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0.9)
effect(sampled, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
holdHandler.apply(sampled, {value = 0.9}, holdHandler)
Cylindered.onUpdate(sampled, 10)
AttacherJoints.onUpdateTick(sampled, 10)
equal(massQueries, 0, "hooks wait for ADS sampling instead of collecting mass on first frame")
equal(groundQueries, 0, "hooks do not bootstrap expensive ground queries")
M.updateActiveFunctions(sampled, 100)
equal(massQueries, 2, "one ADS update collects each circuit load once")
local initialGroundQueries = groundQueries
for frame = 1, 10 do
    Cylindered.onUpdate(sampled, 10)
    AttacherJoints.onUpdateTick(sampled, 10)
end
equal(massQueries, 2, "twenty native updates between samples do not recalculate mass")
equal(groundQueries, initialGroundQueries, "native hooks do not repeat surface queries")
equal(sampledArm.curRot[1] > 0 and sampledJoint.moveAlpha > 0, true, "both circuits move smoothly between samples")
M.updateActiveFunctions(sampled, 100)
equal(massQueries, 4, "next ADS update refreshes both load samples")
near(sampled.spec_AdvancedDamageSystem.hydraulicHoldDriftCache.hitches[1].loadMassTons, 6.5,
    "airborne gauge wheels retain full load")
sampledImpl.spec_wheels.wheels[1].physics.hasGroundContact = true
M.updateActiveFunctions(sampled, 100)
local wheelSample = sampled.spec_AdvancedDamageSystem.hydraulicHoldDriftCache.hitches[1]
near(wheelSample.loadMassTons, 3.25, "one touching gauge wheel halves the whole effective load")
equal(wheelSample.speedRatio > 0, true, "heavy implement can creep while its gauge wheel touches")
heldAlpha = sampledJoint.moveAlpha
AttacherJoints.onUpdateTick(sampled, 10)
equal(sampledJoint.moveAlpha > heldAlpha, true, "grounded gauge wheel does not lock the lowering stroke")
sampledImpl.spec_wheels.wheels[1].physics.hasGroundContact = false
M.updateActiveFunctions(sampled, 100)
near(sampled.spec_AdvancedDamageSystem.hydraulicHoldDriftCache.hitches[1].loadMassTons, 6.5,
    "loss of wheel contact restores full load at the next sample")

-- Exercise the native UI, not just direct setJointMoveDown calls. Vanilla
-- derives the raise button's availability from the temporary allowsLowering flag.
local pausedVehicle, pausedJoint, pausedImpl = rearVehicle()
pausedImpl.mass = 0.1
pausedJoint.moveDown, pausedJoint.ads_holdDriftForced, pausedJoint.moveAlpha = false, true, 0.4
effect(pausedVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.2)
pausedVehicle.isClient = true
pausedVehicle.spec_attacherJoints.actionEvents = {LOWER_IMPLEMENT = {actionEventId = 1}}
pausedVehicle.getSelectedImplement = function(self) return self.spec_attacherJoints.attachedImplements[1] end
pausedVehicle.getImplementByJointDescIndex = pausedVehicle.getSelectedImplement
pausedVehicle.getAttacherJoints = function(self) return self.spec_attacherJoints.attacherJoints end
pausedImpl.getAllowsLowering = function() return true end
pausedImpl.getAttacherVehicle = function() return pausedVehicle end
pausedVehicle.getAttacherJointDescFromObject = function() return pausedJoint end
pausedImpl.getActiveInputAttacherJoint = function() return {allowsLowering = true} end
pausedImpl.getIsLowered = function() return pausedJoint.moveDown end
pausedImpl.typeDesc, pausedImpl.spec_attachable.texts = "Test implement", {liftObject = "%s raise", lowerObject = "%s lower"}
local attachableFile = assert(io.open("1_other_data/fs25_decompile/scripts/vehicles/specializations/Attachable.lua", "r"))
local attachableSource = attachableFile:read("*a"):gsub("\r\n", "\n")
attachableFile:close()
Attachable = Attachable or {}
assert(loadstring(assert(attachableSource:match("function Attachable:getLoweringActionEventState%b().-\nend"))))()
pausedImpl.getLoweringActionEventState = Attachable.getLoweringActionEventState
local oldUpdateActions = AttacherJoints.updateActionEvents
assert(loadstring(assert(nativeSource:match("function AttacherJoints.updateActionEvents%b().-\nend"))))()
assert(loadstring(assert(nativeSource:match("function AttacherJoints:handleLowerImplementByAttacherJointIndex%b().-\nend"))))()
InputAction, GS_PRIO_NORMAL = {LOWER_IMPLEMENT = "LOWER_IMPLEMENT", ATTACH = "ATTACH"}, 1
local raiseButtonActive, raiseButtonText
g_inputBinding = {setActionEventActive = function(_, _, active) raiseButtonActive = active end,
    setActionEventText = function(_, _, text) raiseButtonText = text end,
    setActionEventTextPriority = function() end}
M.updateActiveFunctions(pausedVehicle, 100)
AttacherJoints.onUpdateTick(pausedVehicle, 10)
equal(raiseButtonActive, true, "native lower button remains active after paused drift")
equal(raiseButtonText:find("lower", 1, true) ~= nil, true, "passive intermediate pose advertises the lower action")
AttacherJoints.handleLowerImplementByAttacherJointIndex(pausedVehicle, 1)
equal(pausedJoint.moveDown, true, "native toggle accepts manual lower from a stopped passive stroke")
AttacherJoints.onUpdateTick(pausedVehicle, 100)
equal(pausedJoint.moveAlpha > 0.4, true, "manual lower moves immediately without waiting for an ADS sample")
equal(pausedJoint.ads_holdDriftForced, false, "manual lower cancels passive ownership")
heldAlpha = pausedJoint.moveAlpha
AttacherJoints.handleLowerImplementByAttacherJointIndex(pausedVehicle, 1)
equal(pausedJoint.moveDown, false, "next native toggle switches to manual raising")
AttacherJoints.onUpdateTick(pausedVehicle, 100)
equal(pausedJoint.moveAlpha < heldAlpha, true, "manual raise works after commanded lowering")
pausedImpl.mass = 6
pausedJoint.moveAlpha, pausedJoint.moveDown, pausedJoint.ads_holdDriftForced = 0.3, false, true
effect(pausedVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
M.updateActiveFunctions(pausedVehicle, 100)
AttacherJoints.onUpdateTick(pausedVehicle, 10)
equal(pausedJoint.moveAlpha > 0.3, true, "native physics still lowers a logically raised passive stroke")
equal(pausedJoint.moveDown, false, "moving passive stroke retains raised command after native physics")
equal(raiseButtonText:find("lower", 1, true) ~= nil, true, "moving passive stroke keeps native lower button text")
heldAlpha = pausedJoint.moveAlpha
AttacherJoints.handleLowerImplementByAttacherJointIndex(pausedVehicle, 1)
equal(pausedImpl.lowered, true, "manual lower immediately switches implement work state")
AttacherJoints.onUpdateTick(pausedVehicle, 100)
near(pausedJoint.moveAlpha - heldAlpha, 0.1, "manual lowering uses normal speed rather than leakage speed")
equal(pausedJoint.ads_holdDriftForced, false, "manual lowering cancels a moving passive stroke")
AttacherJoints.updateActionEvents = oldUpdateActions

-- Ground clearance is a budget shared by all native frames between samples.
local safeVehicle, safeJoint, safeImpl = rearVehicle()
safeImpl.mass, safeImpl.rootNode = 6, {worldPosition = {0, 1, -3}}
safeVehicle.spec_wheels = {wheels = {{physics = {hasGroundContact = true, wheelShapeCreated = true}}}}
getRigidBodyAABB = function(node)
    groundQueries = groundQueries + 1
    if node == safeImpl.rootNode then return -1, 1, 0.12 - safeJoint.moveAlpha, 1, -4, -2 end
    if node == frontLoad.rootNode then return -1, 1, 0.12 - 4 * sampledArm.curRot[1], 1, 2, 4 end
end
effect(safeVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
holdHandler.apply(safeVehicle, {value = 0.9}, holdHandler)
M.updateActiveFunctions(safeVehicle, 100)
initialGroundQueries = groundQueries
for frame = 1, 200 do AttacherJoints.onUpdateTick(safeVehicle, 10) end
near(safeJoint.moveAlpha, 0.1, "cached hitch clearance cannot be spent twice over repeated frames")
equal(groundQueries, initialGroundQueries, "hitch ground safety does not repeat surface queries")
equal(safeJoint.moveDown, false, "predicted ground contact stays raised until a periodic sample confirms it")
M.updateActiveFunctions(safeVehicle, 100)
AttacherJoints.onUpdateTick(safeVehicle, 10)
equal(safeJoint.moveDown, true, "body contact commits the native lowered status only at the end")
equal(safeImpl.lowered, true, "passive completion commits the implement work state")
M.saveState(safeVehicle, xml, "completedHitch")
local completedReload, completedJoint, completedImpl = rearVehicle()
M.loadState(completedReload, xml, "completedHitch")
completedJoint.moveDown, completedJoint.moveAlpha = true, 1
AttacherJoints.onUpdateTick(completedReload, 100)
near(completedJoint.moveAlpha, 0.1, "completed passive hold restores its exact floor pose")
equal(completedJoint.moveDown, true, "new completed save retains its lowered status")
sampledArm.curRot[1], sampledArm.node.rotation[1] = 0, 0
M.updateActiveFunctions(sampled, 100)
initialGroundQueries = groundQueries
for frame = 1, 200 do Cylindered.onUpdate(sampled, 10) end
near(sampledArm.curRot[1], 0.025, "cached boom clearance is shared across repeated frames")
equal(groundQueries, initialGroundQueries, "boom ground safety does not repeat surface queries")
safeVehicle:setJointMoveDown(1, false, false)
AttacherJoints.onUpdateTick(safeVehicle, 1000)
near(safeJoint.moveAlpha, 0, "cached ground stop cannot block commanded raising")
M.updateActiveFunctions(safeVehicle, 100)
AttacherJoints.onUpdateTick(safeVehicle, 10)
safeVehicle.spec_wheels.wheels[1].physics.hasGroundContact = false
initialGroundQueries = groundQueries
AttacherJoints.onUpdateTick(safeVehicle, 10)
near(safeJoint.moveAlpha, 0, "cheap chassis-wheel check rolls back the last step between samples")
equal(groundQueries, initialGroundQueries, "immediate wheel safety does not trigger heavy sampling")
effect(sampled, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0)
effect(sampled, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", 0)
massQueries, initialGroundQueries = 0, groundQueries
M.updateActiveFunctions(sampled, 100)
Cylindered.onUpdate(sampled, 10)
AttacherJoints.onUpdateTick(sampled, 10)
equal(massQueries, 0, "removed effects do not collect loads")
equal(groundQueries, initialGroundQueries, "removed effects do not inspect ground")
equal(sampled.spec_AdvancedDamageSystem.hydraulicHoldDriftCache, nil, "removed effects discard transient samples")

-- Legacy passive saves are migrated without losing the intermediate pose;
-- new raised passive poses survive initial/update streams and manual overrides.
g_terrainNode, getRigidBodyAABB = nil, nil
local legacyVehicle, legacyJoint = rearVehicle()
M.loadState(legacyVehicle, {getValue = function() return "v5h,1,rear-implement-a,0,0.4,0,1,1" end}, "oldHitch")
effect(legacyVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.2)
legacyJoint.moveDown, legacyJoint.moveAlpha = true, 1
AttacherJoints.onUpdateTick(legacyVehicle, 10)
near(legacyJoint.moveAlpha, 0.4, "legacy lower-command leakage restores its intermediate pose")
equal(legacyJoint.moveDown, false, "legacy passive save migrates to raised command status")
equal(legacyJoint.ads_holdDriftForced, true, "legacy passive save retains leakage ownership")
local legacyEvents = lowerEvents
legacyVehicle:setJointMoveDown(1, false, false)
equal(lowerEvents, legacyEvents + 1, "explicit raise cancellation is networked even with unchanged raised status")
AttacherJoints.onUpdateTick(legacyVehicle, 100)
equal(legacyJoint.moveAlpha < 0.4, true, "explicit raise can cancel a logically raised passive hold")

local endVehicle, endJoint, endImpl = rearVehicle()
endImpl.mass = 6
effect(endVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
holdHandler.apply(endVehicle, {value = 0.9}, holdHandler)
M.updateActiveFunctions(endVehicle, 100)
AttacherJoints.onUpdateTick(endVehicle, 10000)
near(endJoint.moveAlpha, 1, "passive stroke reaches the native lower limit without ground metadata")
equal(endJoint.moveDown, true, "native lower limit commits the lowered command")
equal(endImpl.lowered, true, "native lower limit also commits the implement work state")
endVehicle:setJointMoveDown(1, false, false)
AttacherJoints.onUpdateTick(endVehicle, 100)
equal(endJoint.moveAlpha < 1, true, "manual raise remains available after full passive completion")

local sourceVehicle, sourceJoint, sourceImpl = rearVehicle()
sourceJoint.moveAlpha, sourceJoint.moveDown, sourceJoint.ads_holdDriftForced = 0.4, false, true
sourceImpl.mass, sourceImpl.folded = 6, true
effect(sourceVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT", 0.9)
sampledAttacherUpdate(sourceVehicle, 10)
local replica, replicaJoint = rearVehicle()
replica.isServer, replica.isClient = false, true
M.writeStream(sourceVehicle, stream)
M.readStream(replica, stream)
AttacherJoints.onUpdateTick(replica, 10)
near(replicaJoint.moveAlpha, 0.4, "initial stream restores raised passive pose without automatic lifting")
equal(replicaJoint.moveDown, false, "initial stream keeps passive lowering separate from native command")
replica:setJointMoveDown(1, true, false)
AttacherJoints.onUpdateTick(replica, 100)
equal(replicaJoint.moveAlpha > 0.4, true, "client manual lowering takes effect before server acknowledgement")
equal(replicaJoint.ads_holdDriftForced, false, "client manual lower cancels passive ownership")
local overriddenAlpha = replicaJoint.moveAlpha
M.writeUpdateStream(sourceVehicle, stream, 1)
M.readUpdateStream(replica, stream)
AttacherJoints.onUpdateTick(replica, 10)
equal(replicaJoint.moveAlpha >= overriddenAlpha, true, "late raised passive packet cannot rewind manual lowering")
sourceVehicle:setJointMoveDown(1, true, false)
sampledAttacherUpdate(sourceVehicle, 10)
M.writeUpdateStream(sourceVehicle, stream, 1)
M.readUpdateStream(replica, stream)
AttacherJoints.onUpdateTick(replica, 10)
equal(replicaJoint.ads_holdDriftCommandPending, nil, "server command acknowledgement clears client override")

-- Backlash is an input reversal dead time, independent per work-equipment axis.
local backlashId = "WORK_EQUIPMENT_BACKLASH_EFFECT"
local function backlashTool(v, name, icon, channel)
    local t = tool(v, name, icon, channel)
    -- Boom joints have limits; unrestricted rotary controls wrap negative angles.
    if channel == "rot" then t.rotMin, t.rotMax = -2, 2 end
    return t
end
local function backlashPosition(v, t, channel)
    if channel == "anim" then return t.curAnimTime end
    return position(t, channel)
end
for _, channel in ipairs({"rot", "trans", "anim"}) do
    local v = vehicle(true)
    local t = backlashTool(v, "mainArm", "CRANE_ARM2_ROTATE_X", channel)
    t[channel .. "Speed"] = 0.001
    effect(v, backlashId, 300)
    Cylindered.onUpdate(v, 100)
    near(backlashPosition(v, t, channel), 0.1, channel .. " first command has no backlash delay")
    Cylindered.onUpdate(v, 100)
    near(backlashPosition(v, t, channel), 0.2, channel .. " sustained direction stays immediate")
    t.move = -1
    for frame = 1, 3 do Cylindered.onUpdate(v, 100) end
    near(backlashPosition(v, t, channel), 0.2, channel .. " reversal waits the full three hundred milliseconds")
    equal(t.move, -1, channel .. " requested input restored after dead-time filtering")
    Cylindered.onUpdate(v, 100)
    near(backlashPosition(v, t, channel), 0.1, channel .. " reversed command resumes at normal speed")
    t.move = 0
    Cylindered.onUpdate(v, 100)
    t.move = -1
    Cylindered.onUpdate(v, 100)
    near(backlashPosition(v, t, channel), 0, channel .. " releasing and resuming the same direction adds no delay")
    t.move = 1
    Cylindered.onUpdate(v, 100)
    t.move = -1
    Cylindered.onUpdate(v, 100)
    equal(backlashPosition(v, t, channel) < 0.000001, true, channel .. " returning to the engaged direction cancels pending reversal")
end

for _, step in ipairs({4, 16, 33, 100, 417}) do
    local v = vehicle(true)
    local t = backlashTool(v, "arm", "CRANE_ARM2_ROTATE_X", "rot")
    t.rotSpeed = 0.001
    effect(v, backlashId, 300)
    Cylindered.onUpdate(v, 100)
    t.move = -1
    local remaining = 500
    while remaining > 0 do
        local dt = math.min(step, remaining)
        Cylindered.onUpdate(v, dt)
        remaining = remaining - dt
    end
    near(position(t, "rot"), -0.1, "backlash displacement is frame-rate independent at " .. step .. " ms")
end

-- Mouse input contains neutral frames between repeated deltas. These must not
-- restart a reversal deadline forever and prevent the boom from being raised.
local pulseVehicle = vehicle(true)
local pulseArm = backlashTool(pulseVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
pulseArm.rotSpeed, pulseArm.move = 0.001, -1
effect(pulseVehicle, backlashId, 500)
Cylindered.onUpdate(pulseVehicle, 100)
for pulse = 1, 6 do
    pulseArm.move = 1
    Cylindered.onUpdate(pulseVehicle, 100)
    pulseArm.move = 0
    Cylindered.onUpdate(pulseVehicle, 100)
end
equal(position(pulseArm, "rot") > -0.1, true, "neutral input gaps cannot permanently block raising after reversal")

local idleVehicle = vehicle(true)
local idleArm = backlashTool(idleVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
local busyExtension = backlashTool(idleVehicle, "extension", "CRANE_ARM2_TRANSLATE", "trans")
idleArm.rotSpeed, busyExtension.transSpeed = 0.001, 0.0001
effect(idleVehicle, backlashId, 500)
Cylindered.onUpdate(idleVehicle, 100)
idleArm.move = 0
Cylindered.onUpdate(idleVehicle, 3000)
near(position(idleArm, "rot"), 0.1, "idle timeout itself never moves the boom")
equal(idleVehicle.spec_cylindered.adsWorkEquipmentInput.tools[idleArm].engagedDirection, 0,
    "three seconds of axis inactivity clear its direction history")
idleArm.move, busyExtension.move = -1, -1
local extensionBefore = position(busyExtension, "trans")
Cylindered.onUpdate(idleVehicle, 100)
near(position(idleArm, "rot"), 0, "first reverse command after resting starts immediately")
near(position(busyExtension, "trans"), extensionBefore, "other active axis retains its own reversal delay")

local boundaryVehicle = vehicle(true)
local boundaryArm = backlashTool(boundaryVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
boundaryArm.rotSpeed = 0.001
effect(boundaryVehicle, backlashId, 500)
Cylindered.onUpdate(boundaryVehicle, 100)
boundaryArm.move = 0
Cylindered.onUpdate(boundaryVehicle, 2999)
boundaryArm.move = -1
Cylindered.onUpdate(boundaryVehicle, 100)
near(position(boundaryArm, "rot"), 0.1, "direction history remains active just before idle timeout")

local inactiveVehicle = vehicle(true)
local inactiveArm = backlashTool(inactiveVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
inactiveArm.rotSpeed = 0.001
effect(inactiveVehicle, backlashId, 500)
Cylindered.onUpdate(inactiveVehicle, 100)
local previousTime = g_time
g_time = inactiveVehicle.spec_cylindered.adsWorkEquipmentInput.clock + 3100
inactiveArm.move = -1
Cylindered.onUpdate(inactiveVehicle, 100)
near(position(inactiveArm, "rot"), 0, "resting vehicle needs no intermediate update to expire input history")
g_time = previousTime

local shortGap = vehicle(true)
local shortGapArm = backlashTool(shortGap, "arm", "CRANE_ARM2_ROTATE_X", "rot")
shortGapArm.rotSpeed = 0.001
effect(shortGap, backlashId, 500)
Cylindered.onUpdate(shortGap, 100)
shortGapArm.move = -1
Cylindered.onUpdate(shortGap, 100)
shortGapArm.move = 0
Cylindered.onUpdate(shortGap, 100)
shortGapArm.move = -1
for frame = 1, 3 do Cylindered.onUpdate(shortGap, 100) end
near(position(shortGapArm, "rot"), 0.1, "brief neutral input cannot shorten the configured reversal dead time")
Cylindered.onUpdate(shortGap, 100)
near(position(shortGapArm, "rot"), 0, "repeated command resumes at the original deadline")

local slackVehicle = vehicle(true)
local slackArm = backlashTool(slackVehicle, "mainArm", "CRANE_ARM2_ROTATE_X", "rot")
slackArm.rotSpeed = 0.001
effect(slackVehicle, backlashId, 300)
Cylindered.onUpdate(slackVehicle, 100)
slackArm.move = -1
Cylindered.onUpdate(slackVehicle, 500)
near(position(slackArm, "rot"), -0.1, "large frame spends only its last two hundred milliseconds moving")
slackArm.move = 1
slackArm.rotAcceleration, slackArm.lastRotSpeed = 0.001, -0.001
local slackBefore = position(slackArm, "rot")
Cylindered.onUpdate(slackVehicle, 100)
near(position(slackArm, "rot"), slackBefore, "backlash pause clears native acceleration momentum")
near(slackArm.lastRotSpeed, 0, "old-direction inertia cannot leak through the delay")
slackArm.move = 0
Cylindered.onUpdate(slackVehicle, 400)
near(position(slackArm, "rot"), slackBefore, "released reversal never queues unsolicited movement")
slackArm.move = 1
Cylindered.onUpdate(slackVehicle, 100)
near(position(slackArm, "rot") - slackBefore, 0.1, "resuming a reversal after a short pause uses the elapsed deadline")
slackBefore = position(slackArm, "rot")
slackArm.move = -1
Cylindered.onUpdate(slackVehicle, 100)
effect(slackVehicle, backlashId, 150)
Cylindered.onUpdate(slackVehicle, 100)
near(slackBefore - position(slackArm, "rot"), 0.05, "changing effect strength preserves elapsed reversal time")
slackArm.move = 1
Cylindered.onUpdate(slackVehicle, 100)
equal(M.removeDebugEffect(slackVehicle, backlashId), true, "remove standalone backlash effect")
slackBefore = position(slackArm, "rot")
Cylindered.onUpdate(slackVehicle, 100)
equal(position(slackArm, "rot") > slackBefore, true, "effect removal releases a pending reversal immediately")
equal(slackVehicle.spec_cylindered.adsWorkEquipmentInput, nil, "effect removal clears transient lever history")

-- Independent axes, real hitch nodes and transport cab controls keep their roles.
local independent = vehicle(true)
local iArm = backlashTool(independent, "arm", "CRANE_ARM2_ROTATE_X", "rot")
local iExtension = backlashTool(independent, "extension", "CRANE_ARM2_TRANSLATE", "trans")
local iCab = backlashTool(independent, "cabinFold", "GRABBER_ROTATE_Y", "rot")
local iHitch = backlashTool(independent, "rearHitch", "CRANE_ARM1_ROTATE_X", "rot")
independent.spec_attacherJoints.attacherJoints = {{jointType = 1, rotationNode = iHitch.node}}
for _, t in ipairs({iArm, iCab, iHitch}) do t.rotSpeed = 0.001 end
iExtension.transSpeed = 0.001
effect(independent, backlashId, 300)
Cylindered.onUpdate(independent, 100)
iArm.move, iCab.move, iHitch.move = -1, -1, -1
Cylindered.onUpdate(independent, 100)
near(position(iArm, "rot"), 0.1, "reversing boom axis pauses independently")
near(position(iExtension, "trans"), 0.2, "other boom axis continues in the same direction")
near(position(iCab, "rot"), 0, "transport cab control is outside the backlash scope")
near(position(iHitch, "rot"), 0, "rear hitch control is outside the backlash scope")
effect(independent, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.5)
for frame = 1, 2 do Cylindered.onUpdate(independent, 100) end
Cylindered.onUpdate(independent, 100)
near(position(iArm, "rot"), 0.05, "backlash delay composes with local hydraulic speed loss")
iArm.move, iArm.curTargetPosition, iArm.curTargetDirection = 1, 0.8, 1
Cylindered.onUpdate(independent, 100)
equal(position(iArm, "rot") > 0.05, true, "absolute positioning scripts retain control over their targets")

-- Dependent telescope stages see only effective movement, even when they do
-- not require actual primary motion before propagating their input.
local linked = vehicle(true)
local primary = backlashTool(linked, "telescope", "CRANE_ARM2_TRANSLATE", "trans")
local follower = backlashTool(linked, "extension", nil, "trans")
primary.transSpeed, follower.transSpeed, follower.move = 0.001, 0.001, 0
primary.dependentMovingTools = {{movingTool = follower, speedScale = 1}}
effect(linked, backlashId, 300)
Cylindered.onUpdate(linked, 100)
primary.move = -1
local followerBefore = position(follower, "trans")
Cylindered.onUpdate(linked, 100)
near(position(follower, "trans"), followerBefore, "blocked primary input cannot move dependent stages")
equal(primary.move, -1, "dependent input filtering preserves the player's requested command")
for frame = 1, 2 do Cylindered.onUpdate(linked, 100) end
Cylindered.onUpdate(linked, 100)
near(position(primary, "trans"), 0, "primary stage resumes after the configured delay")
near(position(follower, "trans"), 0, "coupled stage resumes together without a second backlash delay")

-- Easy arm control reads the same getters before the individual tool loop.
local easySlack = vehicle(true)
local easyY = backlashTool(easySlack, "targetY", "CRANE_EC_TRANSLATE_Y", "trans")
local easyZ = backlashTool(easySlack, "targetZ", "CRANE_EC_TRANSLATE_Z", "trans")
easyY.transSpeed, easyZ.transSpeed = 0, 0
easySlack.spec_cylindered.easyArmControl = {state = true, targetNodeY = easyY.node,
    targetNodeZ = easyZ.node, lastSpeedY = 0, lastSpeedZ = 0}
local easyHeight, easyReach = 0, 0
easySlack.updateEasyControl = function(self, dt)
    local y, z = self:getMovingToolMoveValue(easyY), self:getMovingToolMoveValue(easyZ)
    easyHeight, easyReach = easyHeight + y * dt / 1000, easyReach + z * dt / 1000
end
effect(easySlack, backlashId, 300)
Cylindered.onUpdate(easySlack, 100)
easyY.move = -1
easySlack.spec_cylindered.easyArmControl.lastSpeedY = 1
Cylindered.onUpdate(easySlack, 100)
near(easyHeight, 0.1, "easy-control height reversal is delayed")
near(easyReach, 0.2, "easy-control reach remains independently responsive")
near(easySlack.spec_cylindered.easyArmControl.lastSpeedY, 0, "easy-control old-axis momentum is cleared")
for frame = 1, 2 do Cylindered.onUpdate(easySlack, 100) end
near(easyHeight, 0.1, "repeated getters do not consume dead time twice per frame")
Cylindered.onUpdate(easySlack, 100)
near(easyHeight, 0, "easy-control axis resumes after the same configured delay")
equal(easySlack.spec_cylindered.easyArmControl.state, true, "backlash keeps native easy-control mode enabled")

-- Client interpolation and child implements remain outside the server's local
-- input filter. The effect itself uses the existing debug save/stream envelope.
local slackClient = vehicle(true)
local clientAxis = backlashTool(slackClient, "arm", "CRANE_ARM2_ROTATE_X", "rot")
effect(slackClient, backlashId, 300)
slackClient.isServer = false
clientAxis.move = -1
M.applyHydraulicDamageToCylindered(slackClient, function(self)
    near(self:getMovingToolMoveValue(clientAxis), -1, "client does not filter authoritative control inputs")
end, 100)
equal(slackClient.spec_cylindered.adsWorkEquipmentInput, nil, "client creates no backlash phase state")
local child = vehicle(true)
child.root = independent
local childAxis = backlashTool(child, "arm", "CRANE_ARM2_ROTATE_X", "rot")
childAxis.move, childAxis.rotSpeed = -1, 0.001
Cylindered.onUpdate(child, 100)
near(position(childAxis, "rot"), -0.1, "attached equipment does not inherit root boom backlash")
equal(M.EffectRegistry[backlashId].registryId,
    M.EffectRegistry.WORK_EQUIPMENT_HOLD_DRIFT_EFFECT.registryId + 1, "backlash effect ID is appended without shifting existing IDs")
M.saveState(easySlack, xml, "backlash")
local slackReload = vehicle(true)
M.loadState(slackReload, xml, "backlash")
near(M.resolveEffect(slackReload, backlashId).value, 300, "backlash delay survives save/load")
equal(slackReload.spec_cylindered.adsWorkEquipmentInput, nil, "lever history is not restored from a save")
M.writeStream(easySlack, stream)
M.readStream(slackReload, stream)
near(M.resolveEffect(slackReload, backlashId).value, 300, "backlash delay survives initial stream")
effect(easySlack, backlashId, 500)
M.writeUpdateStream(easySlack, stream, 1)
M.readUpdateStream(slackReload, stream)
near(M.resolveEffect(slackReload, backlashId).value, 500, "backlash delay survives update stream")

-- Even a failing native update must not leave temporary command changes behind.
effect(linked, backlashId, 500)
primary.move = 1
M.applyHydraulicDamageToCylindered(linked, function(self)
    near(self:getMovingToolMoveValue(primary), 0, "injected failure occurs during a blocked reversal")
    error("test backlash native failure")
end, 100)
equal(primary.move, 1, "native failure restores filtered requested input")
equal(linked.spec_cylindered.adsWorkEquipmentInput.frame, nil, "native failure clears the transient input-filter frame")
near(linked:getMovingToolMoveValue(primary), 1, "external input readers receive raw commands outside the native update")

local consoleVehicle = vehicle(true)
consoleVehicle.getFullName = function() return "backlash console fixture" end
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = consoleVehicle
AdvancedDamageSystem.ConsoleCommands:addEffect(backlashId .. " 500")
near(M.resolveEffect(consoleVehicle, backlashId).value, 500, "published console command accepts backlash milliseconds")
AdvancedDamageSystem.ConsoleCommands:removeEffect(backlashId)
equal(M.resolveEffect(consoleVehicle, backlashId), nil, "published console command removes standalone backlash")
AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil

do
    local function testSticking()
        -- Sticking is selected by the 100 ms effect cycle, never by the frame hook.
        local stickingId = "WORK_EQUIPMENT_STICKING_EFFECT"
        local originalRandom = math.random
        local randomCalls = 0
        math.random = function()
            randomCalls = randomCalls + 1
            return randomCalls % 2 == 1 and 0 or 0.5 -- always trigger, 350 ms duration
        end
        for _, channel in ipairs({"rot", "trans", "anim"}) do
            randomCalls = 0
            local v = vehicle(true)
            local t = backlashTool(v, "arm", "CRANE_ARM2_ROTATE_X", channel)
            t[channel .. "Speed"] = 0.001
            effect(v, stickingId, 1)
            Cylindered.onUpdate(v, 100)
            near(backlashPosition(v, t, channel), 0.1, channel .. " sticking does not delay the first command")
            equal(randomCalls, 0, channel .. " native frame hook performs no random draws")
            M.updateActiveFunctions(v, 100)
            equal(randomCalls, 2, channel .. " periodic cycle draws occurrence and duration")
            t[channel .. "Acceleration"] = 0.001
            for frame = 1, 3 do
                Cylindered.onUpdate(v, 100)
                M.updateActiveFunctions(v, 100)
            end
            near(backlashPosition(v, t, channel), 0.1, channel .. " sticking still holds after three hundred milliseconds")
            equal(t.move, 1, channel .. " sticking preserves held requested input")
            equal(randomCalls, 2, channel .. " blocked actuator cannot retrigger its own jam")
            Cylindered.onUpdate(v, 100)
            near(backlashPosition(v, t, channel), 0.15, channel .. " held command resumes after the three hundred fifty millisecond jam")
            for frame = 1, 5 do
                M.updateActiveFunctions(v, 100)
                Cylindered.onUpdate(v, 100)
            end
            equal(randomCalls, 2, channel .. " recovery period guarantees responsive control")
            t.move = 0
            t[channel .. "Acceleration"] = nil
            Cylindered.onUpdate(v, 100)
            M.updateActiveFunctions(v, 100)
            local restingPosition = backlashPosition(v, t, channel)
            for frame = 1, 30 do
                Cylindered.onUpdate(v, 100)
                M.updateActiveFunctions(v, 100)
            end
            near(backlashPosition(v, t, channel), restingPosition, channel .. " resting actuator never moves by itself")
            equal(randomCalls, 2, channel .. " idle actuator does not roll random jams")
        end

        for _, step in ipairs({4, 16, 33, 100, 417}) do
            randomCalls = 0
            local v = vehicle(true)
            local t = backlashTool(v, "arm", "CRANE_ARM2_ROTATE_X", "rot")
            t.rotSpeed = 0.001
            effect(v, stickingId, 1)
            Cylindered.onUpdate(v, 100)
            M.updateActiveFunctions(v, 100)
            local remaining = 500
            while remaining > 0 do
                local dt = math.min(step, remaining)
                Cylindered.onUpdate(v, dt)
                remaining = remaining - dt
            end
            near(position(t, "rot"), 0.25, "sticking pause is frame-rate independent at " .. step .. " ms")
            equal(randomCalls, 2, "frame frequency never resamples random sticking")
        end

        -- Lower strength changes the frequency rather than permanently slowing
        -- the actuator. A deterministic draw falls between the two probabilities.
        math.random = function() return 0.035 end
        for _, strength in ipairs({0.5, 1}) do
            local v = vehicle(true)
            local t = backlashTool(v, "arm", "CRANE_ARM2_ROTATE_X", "rot")
            t.rotSpeed = 0.001
            effect(v, stickingId, strength)
            Cylindered.onUpdate(v, 100)
            M.updateActiveFunctions(v, 100)
            Cylindered.onUpdate(v, 100)
            near(position(t, "rot"), strength == 1 and 0.1 or 0.2,
                "sticking severity controls occurrence probability")
        end
        math.random = function()
            randomCalls = randomCalls + 1
            return randomCalls % 2 == 1 and 0 or 0.5
        end

        -- Scope and dependency behavior reuse the same native effective command.
        randomCalls = 0
        local jamVehicle = vehicle(true)
        local jamArm = backlashTool(jamVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
        local jamOther = backlashTool(jamVehicle, "extension", "CRANE_ARM2_TRANSLATE", "trans")
        local jamCab = backlashTool(jamVehicle, "cabinFold", "GRABBER_ROTATE_Y", "rot")
        local jamHitch = backlashTool(jamVehicle, "hitch", "CRANE_ARM1_ROTATE_X", "rot")
        for _, t in ipairs({jamArm, jamCab, jamHitch}) do t.rotSpeed = 0.001 end
        jamOther.transSpeed, jamOther.move = 0.001, 0
        jamVehicle.spec_attacherJoints.attacherJoints = {{jointType = 1, rotationNode = jamHitch.node}}
        effect(jamVehicle, stickingId, 1)
        Cylindered.onUpdate(jamVehicle, 100)
        M.updateActiveFunctions(jamVehicle, 100)
        equal(randomCalls, 2, "only the active work-equipment axis rolls sticking")
        jamOther.move = 1
        Cylindered.onUpdate(jamVehicle, 100)
        near(position(jamArm, "rot"), 0.1, "sampled boom axis sticks")
        near(position(jamOther, "trans"), 0.1, "another boom axis remains independent")
        near(position(jamCab, "rot"), 0.2, "cab controls remain outside sticking scope")
        near(position(jamHitch, "rot"), 0.2, "rear hitch remains outside sticking scope")
        jamArm.move = -1
        Cylindered.onUpdate(jamVehicle, 300)
        near(position(jamArm, "rot"), 0.05, "partial release frame follows the current requested direction")
        effect(jamVehicle, "WORK_EQUIPMENT_SPEED_MODIFIER", -0.5)
        Cylindered.onUpdate(jamVehicle, 100)
        near(position(jamArm, "rot"), 0, "sticking composes with hydraulic slowdown")

        randomCalls = 0
        effect(linked, backlashId, 0)
        effect(linked, stickingId, 1)
        primary.move = 1
        Cylindered.onUpdate(linked, 100)
        M.updateActiveFunctions(linked, 100)
        local linkedBefore = position(primary, "trans")
        followerBefore = position(follower, "trans")
        Cylindered.onUpdate(linked, 100)
        near(position(primary, "trans"), linkedBefore, "sticking freezes the primary telescope stage")
        near(position(follower, "trans"), followerBefore, "dependent stage consumes the blocked parent command")
        Cylindered.onUpdate(linked, 300)
        near(position(primary, "trans") - linkedBefore, 0.05, "primary stage releases for the final fifty milliseconds")
        near(position(follower, "trans") - followerBefore, 0.05, "dependent stage releases simultaneously")

        -- Easy arm control reads getters twice but accounts for input time only once.
        randomCalls = 0
        effect(easySlack, backlashId, 0)
        effect(easySlack, stickingId, 1)
        easyY.move, easyZ.move = 1, 0
        Cylindered.onUpdate(easySlack, 100)
        near(easySlack.spec_cylindered.adsWorkEquipmentInput.stickingTools[easyY].activeMs, 100,
            "easy-control repeated getters count each frame once")
        M.updateActiveFunctions(easySlack, 100)
        local jamHeight = easyHeight
        easySlack.spec_cylindered.easyArmControl.lastSpeedY = 1
        Cylindered.onUpdate(easySlack, 100)
        near(easyHeight, jamHeight, "easy-control target holds position while jammed")
        near(easySlack.spec_cylindered.easyArmControl.lastSpeedY, 0, "sticking clears easy-control momentum")
        Cylindered.onUpdate(easySlack, 300)
        near(easyHeight - jamHeight, 0.05, "easy-control target resumes after a partial jam frame")

        -- The overlap of two pauses is consumed once rather than multiplying losses.
        randomCalls = 0
        local overlap = vehicle(true)
        local overlapArm = backlashTool(overlap, "arm", "CRANE_ARM2_ROTATE_X", "rot")
        overlapArm.rotSpeed = 0.001
        effect(overlap, backlashId, 300)
        effect(overlap, stickingId, 1)
        Cylindered.onUpdate(overlap, 100)
        M.updateActiveFunctions(overlap, 100)
        overlapArm.move = -1
        Cylindered.onUpdate(overlap, 400)
        near(position(overlapArm, "rot"), 0.05, "overlapping sticking and backlash release at the later deadline")

        -- Client rendering cannot sample server-authoritative randomness.
        local drawsBeforeClient = randomCalls
        jamVehicle.isServer = false
        M.updateWorkEquipmentStickingStates(jamVehicle)
        equal(randomCalls, drawsBeforeClient, "clients never roll sticking incidents")
        jamVehicle.isServer = true

        -- Severity is saved/synchronized; short-lived pauses and input history are not.
        equal(M.EffectRegistry[stickingId].registryId, M.EffectRegistry[backlashId].registryId + 1,
            "sticking appends its ID without shifting old effect IDs")
        M.saveState(jamVehicle, xml, "sticking")
        local jamReload = vehicle(true)
        M.loadState(jamReload, xml, "sticking")
        near(M.resolveEffect(jamReload, stickingId).value, 1, "sticking severity survives save/load")
        equal(jamReload.spec_cylindered.adsWorkEquipmentInput, nil, "save/load never restores a frozen actuator")
        M.writeStream(jamVehicle, stream)
        M.readStream(jamReload, stream)
        near(M.resolveEffect(jamReload, stickingId).value, 1, "sticking severity survives initial stream")
        effect(jamVehicle, stickingId, 0.5)
        M.writeUpdateStream(jamVehicle, stream, 1)
        M.readUpdateStream(jamReload, stream)
        near(M.resolveEffect(jamReload, stickingId).value, 0.5, "sticking severity survives update stream")

        randomCalls = 0
        local removable = vehicle(true)
        local removableArm = backlashTool(removable, "arm", "CRANE_ARM2_ROTATE_X", "rot")
        removableArm.rotSpeed = 0.001
        effect(removable, stickingId, 1)
        Cylindered.onUpdate(removable, 100)
        M.updateActiveFunctions(removable, 100)
        equal(M.removeDebugEffect(removable, stickingId), true, "remove sticking during an active jam")
        Cylindered.onUpdate(removable, 100)
        near(position(removableArm, "rot"), 0.2, "effect removal immediately restores control")
        equal(removable.spec_cylindered.adsWorkEquipmentInput, nil, "effect removal clears short-lived jam history")

        AdvancedDamageSystem.ConsoleCommands._overrideVehicle = consoleVehicle
        AdvancedDamageSystem.ConsoleCommands:addEffect(stickingId .. " 1")
        near(M.resolveEffect(consoleVehicle, stickingId).value, 1, "console adds standalone sticking effect")
        AdvancedDamageSystem.ConsoleCommands:removeEffect(stickingId)
        equal(M.resolveEffect(consoleVehicle, stickingId), nil, "console removes standalone sticking effect")
        AdvancedDamageSystem.ConsoleCommands._overrideVehicle = nil

        -- Each incident plays once on the host and is sent once to clients;
        -- frame updates and state loading cannot replay this transient sound.
        local previousAudio, previousSoundEvent = ADS_Audio, ADS_EffectSyncEvent
        local localPlays, soundPackets = 0, 0
        local soundVehicle = vehicle(true)
        local soundArm = backlashTool(soundVehicle, "arm", "CRANE_ARM2_ROTATE_X", "rot")
        soundArm.rotSpeed = 0.001
        ADS_Audio = {play = function(v, id)
            equal(v, soundVehicle, "jam sound belongs to the affected vehicle")
            equal(id, "vehicle.boomPivot", "jam plays the registered boom pivot sound")
            localPlays = localPlays + 1
        end}
        ADS_EffectSyncEvent = {send = function(v, eventId, soundId)
            equal(v, soundVehicle, "jam sound packet targets the affected vehicle")
            equal(eventId, "BREAKDOWN_SOUND", "jam reuses the existing transient audio event")
            equal(soundId, "vehicle.boomPivot", "jam sound packet carries its logical audio id")
            soundPackets = soundPackets + 1
        end}
        randomCalls = 0
        effect(soundVehicle, stickingId, 1)
        Cylindered.onUpdate(soundVehicle, 100)
        soundVehicle.isClient = true
        M.updateActiveFunctions(soundVehicle, 100)
        equal(localPlays, 1, "host hears one sound at jam onset")
        equal(soundPackets, 1, "host sends one sound event at jam onset")
        soundVehicle.isClient = false
        for frame = 1, 3 do
            Cylindered.onUpdate(soundVehicle, 100)
            M.updateActiveFunctions(soundVehicle, 100)
        end
        equal(localPlays, 1, "paused native frames never repeat the jam sound")
        equal(soundPackets, 1, "paused effect ticks never repeat the sound event")
        Cylindered.onUpdate(soundVehicle, 1100)
        M.updateActiveFunctions(soundVehicle, 100)
        equal(localPlays, 1, "dedicated server sends audio without local playback")
        equal(soundPackets, 2, "the next distinct jam sends a new audio event")
        ADS_Audio, ADS_EffectSyncEvent = previousAudio, previousSoundEvent
        math.random = originalRandom

    end
    testSticking()
end

equal(nativeErrors, 3, "hydraulic native loops log only deliberately injected failures")
print = originalPrint
print(string.format("ADS_HydraulicScopesTest: %d checks passed", checks))

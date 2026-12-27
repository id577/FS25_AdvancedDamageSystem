-- ==========================================================
--       MANUAL MACHINE HYDRAULICS CONTROL (JMZ)
-- ==========================================================
-- JMZ writes the hitch position directly and clears isMoving. Observe its
-- target without touching input, joint speed or the native lowering command.
-- Each sampler tracks position and target independently. Rebase on changes
-- of driver, linkage or implement and on travel faster than JMZ permits.

ADS_Compat_ManualMachineHydraulicsControl = ADS_Compat_ManualMachineHydraulicsControl or {}
local M = ADS_Compat_ManualMachineHydraulicsControl

M.modName = "FS25_ManualMachineHydraulicsControl"

local function sampleManualLinkage(vehicle, implement, joint, previous, samples, dt)
    if M.settings.linkageEnabled ~= true or implement == nil or implement.getAttacherVehicle == nil
        or joint.allowsLowering ~= true or joint.jointType ~= AttacherJoints.JOINTTYPE_IMPLEMENT then
        return false
    end
    local carrier = implement:getAttacherVehicle()
    local control = carrier ~= nil and carrier.spec_manualImplementFlowControl or nil
    local joints = carrier ~= nil and carrier.spec_attacherJoints or nil
    if control == nil or type(control.heldJoints) ~= "table" or joints == nil or joints.attacherJoints == nil
        or joints.attacherJoints[joint.index] ~= joint
        or (carrier.getRootVehicle ~= nil and carrier:getRootVehicle() ~= vehicle) then return false end
    -- The chain samples the same joint for the tractor and implement rows.
    if samples[implement] ~= nil then return samples[implement].moving end
    if carrier.getImplementByJointDescIndex ~= nil then
        local attached = carrier:getImplementByJointDescIndex(joint.index)
        if attached == nil or attached.object ~= implement then return false end
    end

    local sample = previous ~= nil and previous[implement] or {}
    local driver = vehicle.spec_enterable and vehicle.spec_enterable.controllerUserId
    local target = control.heldJoints[joint.index]
    local alpha, lower, upper = joint.moveAlpha, joint.lowerAlpha, joint.upperAlpha
    local native = implement.spec_attacherJointControl
    local moving = sample.joint == joint and sample.driver == driver and sample.alpha ~= nil
        and target ~= nil and target ~= sample.target and target == alpha and joint.isMoving ~= true
        and lower ~= nil and upper ~= nil and lower ~= upper and dt ~= nil and dt > 0
        and math.min(alpha, sample.alpha) >= math.min(lower, upper)
        and math.max(alpha, sample.alpha) <= math.max(lower, upper)
        and math.abs(alpha - sample.alpha) <= M.linkSpeed * dt + ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.JOINT_ALPHA_EPSILON
        and joint.ads_holdDriftForced ~= true and (native == nil or native.jointDesc ~= joint)
    sample.joint, sample.driver, sample.alpha, sample.target = joint, driver, alpha, target
    sample.moving = moving
    samples[implement] = sample
    return moving
end

function M.install(env)
    if type(env.ManualImplementFlowControlSettings) ~= "table" then return false end
    M.settings = env.ManualImplementFlowControlSettings
    -- JMZ 1.0.0.1 uses raw joint alpha per ms, independent of the lift range.
    M.linkSpeed = tonumber(env.ManualImplementFlowControl and env.ManualImplementFlowControl.LINK_SPEED) or 0.00048
    ADS_Compat.sampleManualLinkage = sampleManualLinkage
    return true
end

ADS_Compat.register(M)

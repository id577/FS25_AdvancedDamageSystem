-- ==========================================================
--          VARIABLE TIP CONTROL (FS25_VariableTipControl)
-- ==========================================================
-- VTC sets the bed position directly, leaving the native animation speed
-- unchanged. Observe travel towards its target without driving the trailer.

ADS_Compat_VariableTipControl = ADS_Compat_VariableTipControl or {}
local M = ADS_Compat_VariableTipControl

M.modName = "FS25_VariableTipControl"
local SPEC_NAME = "spec_" .. M.modName .. ".variableTipControl"

local function sampleManualTip(vehicle, object, cache, dt)
    local control = object[SPEC_NAME]
    if control == nil or control.enabled ~= true or control.active ~= true
        or dt == nil or cache.nextToolPose == nil
        or object.getVTCTipSide == nil or object.getAnimationTime == nil
        or (object.getRootVehicle ~= nil and object:getRootVehicle() ~= vehicle) then return end

    -- Opening and closing belong to Trailer. VTC can adjust the angle both
    -- before unloading (closed) and while material is flowing (open).
    local state = object.spec_trailer.tipState
    if state ~= Trailer.TIPSTATE_CLOSED and state ~= Trailer.TIPSTATE_OPEN then return end
    local side = object:getVTCTipSide()
    local name = side ~= nil and side.animation ~= nil and side.animation.name or nil
    if name == nil then return end

    -- The pump replaces its pose cache every sample. Changing sides, stopping
    -- manual control or playing a native tip animation drops the old baseline.
    local position = object:getAnimationTime(name)
    local sample = cache.toolPose ~= nil and cache.toolPose[side] or {}
    local driver = vehicle.spec_enterable and vehicle.spec_enterable.controllerUserId
    local parent = object.getAttacherVehicle and object:getAttacherVehicle()
    local last = sample.driver == driver and sample.parent == parent and sample.position or nil
    sample.driver, sample.parent, sample.position = driver, parent, position
    cache.nextToolPose[side] = sample
    local fullTime, target = control.tiltFullTime, control.tipTarget
    if dt <= 0 or last == nil or position == nil or target == nil or fullTime == nil or fullTime <= 0 then return end

    -- Clients send targets in steps. The server may still be moving towards
    -- the last target with no local axis input.
    local delta = position - last
    local epsilon = ADS_Config.HYDRAULICS.SIMULATION.TOOL_MOTION_EPSILON
    if last < 0 or last > 1 or position < 0 or position > 1
        or math.abs(delta) > dt / fullTime + epsilon
        or math.abs(delta) <= epsilon or (delta > 0 and position > target + epsilon)
        or (delta < 0 and position < target - epsilon) then return end
    return name, math.clamp(delta * fullTime / dt, -1, 1), fullTime / 1000
end

function M.install(env)
    ADS_Compat.sampleManualTip = sampleManualTip
    return true
end

ADS_Compat.register(M)

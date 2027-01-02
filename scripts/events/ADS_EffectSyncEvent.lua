-- Effect packets keep their wire layout; runtime fields share one application
-- path, while per-effect handlers perform only the related vehicle actions.
-- Physical diesel attempts use the server's admission checks. A stale
-- prediction cannot start a second crank while the server owns the shaft.
-- Observers never submit a release or a start.
-- Reject an unpowered prediction before publishing a starter loop or wear.
-- The driver also receives the authoritative pitch. Pitch corrections never
-- write runtime status, countdowns or the simulated electrical supply.
-- Physical starts pack recent combustion pulses into RPM updates. A join
-- snapshot carries continuous state only, so spent pulses are never replayed.
-- Negative STARTER_PITCH rpm means the starter has disengaged. The absolute
-- speed and subsequent pulses describe combustion until PASSED or IDLE.
-- DIESEL_PHASE suspends the legacy idle wave. END carries the return
-- interval, so listeners can fade locally without per-frame events.
-- DIESEL_MISS conveys one short RPM dip and its unburned dose after ON.
-- AFTER_START only warns the driver. Native OFF already stops the motor.
-- Like starter strokes, it is not replayed for newly connected listeners.
-- STARTER_SOOT RELEASE carries the final fueled cranking time on live
-- disengagement. A direct retry only updates the pending native burst.
-- Only the current cab driver may send starter requests, including contractors
-- from a different farm. The host checks its local driver at the input binding.
-- Hard-start and engagement attempts share the held-key and motor admission checks.

ADS_EffectSyncEvent = {}
local ADS_EffectSyncEvent_mt = Class(ADS_EffectSyncEvent, Event)

InitEventClass(ADS_EffectSyncEvent, "ADS_EffectSyncEvent")


local STREAM_FIELDS = {
    { "effectId", streamWriteString, streamReadString },
    { "status", streamWriteString, streamReadString },
    { "timer", streamWriteFloat32, streamReadFloat32 },
    { "extraInt", streamWriteInt32, streamReadInt32 },
    { "extraFloat", streamWriteFloat32, streamReadFloat32 }
}

local DRIVER_EFFECTS = {
    ENGINE_HARD_START_MODIFIER = true,
    ENGINE_FAILURE = true,
    STARTER_ENGAGEMENT_FAILURE_EFFECT = true
}

local EFFECT_HANDLERS = {}


local STATUS_FIELDS = { { "status" } }
local TIMED_FIELDS = { { "status" }, { "timer" } }
local RUNTIME_FIELDS = {
    -- PASSED extraInt includes retained cranking ms for the exhaust only.
    ENGINE_HARD_START_MODIFIER = { { "status" }, { "timer" },
        { "currentCount", "extraInt", function(event) return event.status ~= "PASSED" end } },
    ENGINE_FAILURE = STATUS_FIELDS,
    PTO_AUTO_DISENGAGE_CHANCE = STATUS_FIELDS,
    GEAR_SHIFT_FAILURE_CHANCE = TIMED_FIELDS,
    GEAR_REJECTION_CHANCE = TIMED_FIELDS,
    LIGHTS_FLICKER_CHANCE = {
        { "status" }, { "timer" },
        { "maskBackup", "extraInt", function(event) return event.extraInt > 0 end }
    },
    ENGINE_HESITATION_CHANCE = TIMED_FIELDS,
    DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = TIMED_FIELDS,
    FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = TIMED_FIELDS
}

local function updateRuntime(event, runtime)
    local fields = RUNTIME_FIELDS[event.effectId]
    if runtime == nil or fields == nil then
        return false
    end
    for _, field in ipairs(fields) do
        if field[3] == nil or field[3](event) then
            runtime[field[1]] = event[field[2] or field[1]]
        end
    end
    return true
end

local function broadcastEffect(event, excludedConnection)
    if g_server ~= nil then
        g_server:broadcastEvent(event, nil, excludedConnection, event.vehicle)
    end
end


EFFECT_HANDLERS.ENGINE_STALLS_CHANCE = function(event, vehicle)
    if event.status == "AFTER_START" then
        ADS_VehiclePerformance.notifyAfterStartStall(vehicle)
        return
    end
    if vehicle.stopMotor ~= nil then
        vehicle:stopMotor()
    end
    if AdvancedDamageSystem.getWarningMessagesEnabled("fault") and vehicle:getIsActiveForInput(true) then
        ADS_Utils.showWarningKey("ads_breakdowns_engine_stalled_message", 5000)
    end
end


local function receiveStarterRequest(event, vehicle, spec)
    -- Releases arrive through StartButtonEvent. Ignore a late crank after release.
    if not spec.startButtonHeld or spec.starterStalled or spec.physicalStarterReleased then return end
    local hard = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    local failed = spec.effectRuntime and spec.effectRuntime.ENGINE_FAILURE
    if (hard and hard.status ~= "IDLE") or (failed and failed.status == "CRANKING") then return end
    if event.status == "ATTEMPT" then
        if event.effectId == "ENGINE_FAILURE" or spec.starterAttemptInProgress then return end
        local state = vehicle.getMotorState and vehicle:getMotorState()
        if state and MotorState and (state == MotorState.STARTING or state == MotorState.ON) then return end
        if not state and vehicle.getIsMotorStarted and vehicle:getIsMotorStarted() then return end
        -- The server knows current heat, fuel supply and terminal faults.
        if vehicle.getCanMotorRun ~= nil and vehicle:getCanMotorRun() then vehicle:startMotor(false) end
        return
    end
    if event.status ~= "CRANKING" or event.effectId == "STARTER_ENGAGEMENT_FAILURE_EFFECT" then return end
    local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, event.effectId)
    if runtime == nil or runtime.status ~= "IDLE" then return end
    if spec.batterySoc ~= nil and ADS_VehiclePerformance.rejectUnpoweredStarterRequest(vehicle, event.effectId) then return end
    runtime.status = "CRANKING"
    if event.effectId == "ENGINE_HARD_START_MODIFIER"
        and ADS_VehiclePerformance.beginStarterAttempt(vehicle, true) then
        ADS_Factors.recordEvent(vehicle, "starterAttempt", 1)
    end

    ADS_VehiclePerformance.syncStarterPitch(vehicle, event.effectId, runtime, true)
end

EFFECT_HANDLERS.BREAKDOWN_SOUND = function(event, vehicle)
    -- The breakdown definition owns the logical audio id; the event only
    -- carries it so one-shot breakdown sounds need no dedicated event class.
    if event.status ~= "" and ADS_Audio ~= nil then
        ADS_Audio.play(vehicle, event.status)
    end
end

-- Server-only presentation packets reuse this event's existing wire layout.
-- Periodic snapshots also catch clients that began observing mid-cycle.
EFFECT_HANDLERS.COLD_CRANK_SOUND = function(event, vehicle)
    if not vehicle.isServer then
        ADS_VehiclePerformance.receiveColdCrankSound(vehicle, event.timer, event.extraInt, event.extraFloat,
            event.status, event.effectId == "STARTER_FAULT_SOUND")
    end
end
EFFECT_HANDLERS.STARTER_FAULT_SOUND = EFFECT_HANDLERS.COLD_CRANK_SOUND

EFFECT_HANDLERS.STARTER_PROGRESS = function(event, vehicle)
    if not vehicle.isServer then
        ADS_VehiclePerformance.receiveCrankProgress(vehicle, event.extraInt, event.timer, event.extraFloat)
    end
end

EFFECT_HANDLERS.STARTER_PITCH = function(event, vehicle)
    if vehicle.isServer then return end
    local mist = event.extraInt % 32
    ADS_VehiclePerformance.receiveStarterSound(vehicle, event.status, "PITCH", false, event.extraFloat,
        nil, event.timer ~= 0 and event.timer or nil, mist > 0 and mist or nil)
    if event.extraInt >= 32 then ADS_VehiclePerformance.receiveStarterPulses(vehicle, math.floor(event.extraInt / 32)) end
end

EFFECT_HANDLERS.DIESEL_PHASE = function(event, vehicle, spec)
    if vehicle.isServer then return end
    if event.status == "BEGIN" then
        spec.remoteDieselStart, spec.dieselIdleBlendMs = true, nil
    elseif event.status == "END" and spec.remoteDieselStart then
        spec.remoteDieselStart = nil
        ADS_DieselStart.beginHandoff(vehicle, event.timer)
    end
end

EFFECT_HANDLERS.DIESEL_MISS = function(event, vehicle)
    if not vehicle.isServer then ADS_DieselStart.receiveMiss(vehicle, event.timer, event.extraInt, event.extraFloat) end
end

EFFECT_HANDLERS.STARTER_SOOT = function(event, vehicle)
    if not vehicle.isServer then
        ADS_ExhaustPuffs.receiveStarterSoot(vehicle, event.extraInt, event.status == "RELEASE")
    end
end

EFFECT_HANDLERS.RADIATOR_FAN_DUST = function(event, vehicle)
    ADS_Consumables.receiveRadiatorFanPresentation(vehicle, event.status, event.timer, event.extraInt, event.extraFloat)
end

EFFECT_HANDLERS.FIELD_DRAIN = function(event, vehicle)
    ADS_FieldDrain.receive(vehicle, event.status, event.timer, event.extraInt, event.extraFloat)
end

EFFECT_HANDLERS.OVERFILL_SPILL = function(event, vehicle)
    ADS_FieldDrain.receiveSpill(vehicle, event.status, event.timer, event.extraInt)
end


EFFECT_HANDLERS.PTO_FAILED = function(event, vehicle)
    if AdvancedDamageSystem.getWarningMessagesEnabled("fault") and vehicle:getIsActiveForInput(true) then
        ADS_Utils.showWarningKey("ads_breakdowns_pto_auto_disengage_message", 4000)
    end
end


EFFECT_HANDLERS.GEAR_SHIFT_FAILURE_CHANCE = function(event, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    if not runtimeUpdated then
        return
    end

    local motor = vehicle:getMotor()
    if motor ~= nil and event.extraFloat > 0 then
        motor.gearChangeTimer = event.extraFloat
        motor.autoGearChangeTimer = event.extraFloat
    end
    if event.status == "FAILED" and ADS_Audio ~= nil then
        ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
    end
end


EFFECT_HANDLERS.GEAR_REJECTION_CHANCE = function(event, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    if not runtimeUpdated then
        return
    end

    local motor = vehicle:getMotor()
    if motor ~= nil and motor.setGear ~= nil then
        motor:setGear(0, false)
    end
    if ADS_Audio ~= nil then
        ADS_Audio.play(vehicle, "vehicle.gearDisengage1")
    end
    if AdvancedDamageSystem.getWarningMessagesEnabled("fault") and vehicle:getIsActiveForInput(true) then
        ADS_Utils.showWarningKey("ads_breakdowns_gear_disengage_message", 3000)
    end
end


EFFECT_HANDLERS.ENGINE_HESITATION_CHANCE = function(event, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    if not runtimeUpdated or event.status ~= "CHOKING" then
        return
    end

    -- Only a filtered start-phase winner needs its own interruption profile.
    runtime.duration = event.extraInt > 0 and event.extraInt or nil
    runtime.amplitude = runtime.duration and event.extraFloat or nil
    local cruiseState = vehicle:getCruiseControlState()
    if cruiseState ~= 0 then
        runtime.cruiseState = cruiseState
        vehicle:setCruiseControlState(0, true)
    end
end


EFFECT_HANDLERS.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = function(event, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    if not runtimeUpdated then
        return
    end
    runtime.amplitude = math.clamp(tonumber(event.extraFloat) or 0, 0, 1)
    runtime.active = runtime.status == "INTERRUPTING" and runtime.timer > 0
end
EFFECT_HANDLERS.FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = EFFECT_HANDLERS.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT


function ADS_EffectSyncEvent.emptyNew()
    return Event.new(ADS_EffectSyncEvent_mt)
end


function ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat)
    local self = ADS_EffectSyncEvent.emptyNew()
    self.vehicle = vehicle
    self.effectId = effectId or ""
    self.status = status or ""
    self.timer = timer or 0
    self.extraInt = extraInt or 0
    self.extraFloat = extraFloat or 0
    return self
end


function ADS_EffectSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    for _, field in ipairs(STREAM_FIELDS) do
        field[2](streamId, self[field[1]])
    end
end


function ADS_EffectSyncEvent:readStream(streamId, connection)
    self.vehicle = NetworkUtil.readNodeObject(streamId)
    for _, field in ipairs(STREAM_FIELDS) do
        self[field[1]] = field[3](streamId)
    end
    self:run(connection)
end


function ADS_EffectSyncEvent:run(connection)
    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
        or (ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(vehicle) or nil)
    if spec == nil or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return
    end

    local isFromClient = connection ~= nil and not connection:getIsServer()
    if isFromClient then
        if DRIVER_EFFECTS[self.effectId] and ADS_Utils.connectionDrivesVehicle(connection, vehicle) then
            receiveStarterRequest(self, vehicle, spec)
        end
        return
    end

    local handler = EFFECT_HANDLERS[self.effectId]
    if handler == nil and RUNTIME_FIELDS[self.effectId] == nil then
        return
    end

    local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, self.effectId)
    if self.effectId == "ENGINE_HARD_START_MODIFIER" or self.effectId == "ENGINE_FAILURE" then
        if self.status == "ATTEMPT" or vehicle.isServer then
            return
        elseif ADS_VehiclePerformance.receiveStarterSound(vehicle, self.effectId, self.status, false, self.extraFloat, self.extraInt) then
            return
        end
    end
    local runtimeUpdated = updateRuntime(self, runtime)
    if handler ~= nil then
        handler(self, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    end
end


function ADS_EffectSyncEvent.send(vehicle, effectId, status, timer, extraInt, extraFloat, excludedConnection)
    local event = ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat)
    if g_server ~= nil then
        broadcastEffect(event, excludedConnection)
    elseif g_client ~= nil and DRIVER_EFFECTS[effectId] then
        g_client:getServerConnection():sendEvent(event)
    end
end

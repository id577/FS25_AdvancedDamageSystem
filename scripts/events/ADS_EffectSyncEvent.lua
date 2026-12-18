-- Effect packets keep their wire layout; runtime fields share one application
-- path, while per-effect handlers perform only the related vehicle actions.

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

local CLIENT_EFFECTS = {
    ENGINE_HARD_START_MODIFIER = true,
    ENGINE_FAILURE = true,
    STARTER_ENGAGEMENT_FAILURE_EFFECT = true
}

local EFFECT_HANDLERS = {}


local STATUS_FIELDS = { { "status" } }
local TIMED_FIELDS = { { "status" }, { "timer" } }
local RUNTIME_FIELDS = {
    ENGINE_HARD_START_MODIFIER = { { "status" }, { "timer" }, { "currentCount", "extraInt" } },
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


local function canReceiveFromClient(connection, vehicle, effectId)
    if connection == nil or connection:getIsServer() or not CLIENT_EFFECTS[effectId] then
        return false
    end

    return ADS_Utils.connectionOwnsVehicle(connection, vehicle)
end


EFFECT_HANDLERS.ENGINE_STALLS_CHANCE = function(event, vehicle)
    if vehicle.stopMotor ~= nil then
        vehicle:stopMotor()
    end
    if AdvancedDamageSystem.getWarningMessagesEnabled() and vehicle:getIsActiveForInput(true) then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_engine_stalled_message"), 5000)
    end
end


EFFECT_HANDLERS.ENGINE_HARD_START_MODIFIER = function(event, vehicle, spec, runtime, isFromClient, connection)
    if isFromClient and vehicle.isServer and event.status == "CRANKING"
        and ADS_VehiclePerformance.beginStarterAttempt(
            vehicle,
            spec.startButtonHeld == true or spec.startButtonDown == true
        ) then
        ADS_Factors.recordEvent(vehicle, "starterAttempt", 1)
    end

    if isFromClient and g_server ~= nil then
        broadcastEffect(
            ADS_EffectSyncEvent.new(vehicle, event.effectId, event.status, event.timer, event.extraInt, event.extraFloat),
            connection
        )
    end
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
EFFECT_HANDLERS.RADIATOR_FAN_DUST = function(event, vehicle)
    ADS_Consumables.receiveRadiatorFanPresentation(vehicle, event.status, event.timer, event.extraInt, event.extraFloat)
end

EFFECT_HANDLERS.FIELD_DRAIN = function(event, vehicle)
    ADS_FieldDrain.receive(vehicle, event.status, event.timer, event.extraInt, event.extraFloat)
end

EFFECT_HANDLERS.OVERFILL_SPILL = function(event, vehicle)
    ADS_FieldDrain.receiveSpill(vehicle, event.status, event.timer, event.extraInt)
end


EFFECT_HANDLERS.STARTER_ENGAGEMENT_FAILURE_EFFECT = function(event, vehicle, spec, runtime, isFromClient)
    if isFromClient and vehicle.isServer and event.status == "ATTEMPT" then
        vehicle:startMotor(false)
    end
end


EFFECT_HANDLERS.PTO_FAILED = function(event, vehicle)
    if AdvancedDamageSystem.getWarningMessagesEnabled() and vehicle:getIsActiveForInput(true) then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_pto_auto_disengage_message"), 4000)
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
    if AdvancedDamageSystem.getWarningMessagesEnabled() and vehicle:getIsActiveForInput(true) then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_gear_disengage_message"), 3000)
    end
end


EFFECT_HANDLERS.ENGINE_HESITATION_CHANCE = function(event, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    if not runtimeUpdated or event.status ~= "CHOKING" then
        return
    end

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
    if isFromClient and not canReceiveFromClient(connection, vehicle, self.effectId) then
        return
    end

    -- A cold-only attempt asks the server to resolve the heat before any
    -- client starts the cranking loop. ATTEMPT is never a runtime status.
    if self.effectId == "ENGINE_HARD_START_MODIFIER" and self.status == "ATTEMPT" then
        local cab = vehicle.spec_enterable
        if isFromClient and vehicle.isServer and spec.startButtonHeld and cab ~= nil
            and cab.controllerUserId ~= nil and cab.controllerUserId == g_currentMission.userManager:getUserIdByConnection(connection)
            and vehicle:getCanMotorRun() then
            vehicle:startMotor(false)
        end
        return
    end

    local handler = EFFECT_HANDLERS[self.effectId]
    if handler == nil and RUNTIME_FIELDS[self.effectId] == nil then
        return
    end

    local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, self.effectId)
    local runtimeUpdated = updateRuntime(self, runtime)
    if handler ~= nil then
        handler(self, vehicle, spec, runtime, isFromClient, connection, runtimeUpdated)
    end
end


function ADS_EffectSyncEvent.send(vehicle, effectId, status, timer, extraInt, extraFloat)
    local event = ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat)
    if g_server ~= nil then
        broadcastEffect(event)
    elseif g_client ~= nil and CLIENT_EFFECTS[effectId] then
        g_client:getServerConnection():sendEvent(event)
    end
end

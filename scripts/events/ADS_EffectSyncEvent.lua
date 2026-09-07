ADS_EffectSyncEvent = {}
local ADS_EffectSyncEvent_mt = Class(ADS_EffectSyncEvent, Event)

InitEventClass(ADS_EffectSyncEvent, "ADS_EffectSyncEvent")


function ADS_EffectSyncEvent.emptyNew()
    return Event.new(ADS_EffectSyncEvent_mt)
end


function ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat)
    local self = ADS_EffectSyncEvent.emptyNew()
    self.vehicle    = vehicle
    self.effectId   = effectId   or ""
    self.status     = status     or ""
    self.timer      = timer      or 0
    self.extraInt   = extraInt   or 0
    self.extraFloat = extraFloat or 0
    return self
end


function ADS_EffectSyncEvent:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.vehicle)
    streamWriteString(streamId,  self.effectId)
    streamWriteString(streamId,  self.status)
    streamWriteFloat32(streamId, self.timer)
    streamWriteInt32(streamId,   self.extraInt)
    streamWriteFloat32(streamId, self.extraFloat)
end


function ADS_EffectSyncEvent:readStream(streamId, connection)
    self.vehicle    = NetworkUtil.readNodeObject(streamId)
    self.effectId   = streamReadString(streamId)
    self.status     = streamReadString(streamId)
    self.timer      = streamReadFloat32(streamId)
    self.extraInt   = streamReadInt32(streamId)
    self.extraFloat = streamReadFloat32(streamId)
    self:run(connection)
end


function ADS_EffectSyncEvent:run(connection)
    local isFromClient = connection ~= nil and not connection:getIsServer()


    local vehicle = self.vehicle
    if vehicle == nil or not vehicle:getIsSynchronized() then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle:getIsADSExcluded() then
        return
    end

    local runtime = ADS_VehiclePerformance.getEffectRuntime(vehicle, self.effectId)

    if self.effectId == "ENGINE_STALLS_CHANCE" then
        if vehicle.stopMotor then
            vehicle:stopMotor()
        end
        if vehicle:getIsActiveForInput(true) then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_engine_stalled_message"), 5000)
        end

    elseif self.effectId == "ENGINE_HARD_START_MODIFIER" then
        if runtime ~= nil then
            runtime.status = self.status
            runtime.timer = self.timer
            runtime.currentCount = self.extraInt
        end

        if isFromClient and vehicle.isServer and self.status == "CRANKING"
                and ADS_VehiclePerformance.beginStarterAttempt(
                    vehicle,
                    spec.startButtonHeld == true or spec.startButtonDown == true
                ) then
            ADS_Factors.recordEvent(vehicle, "starterAttempt", 1)
        end

        if isFromClient and g_server ~= nil then
            g_server:broadcastEvent(ADS_EffectSyncEvent.new(vehicle, self.effectId, self.status, self.timer, self.extraInt, self.extraFloat), connection, nil, vehicle)
        end

    elseif self.effectId == "ENGINE_FAILURE" then
        if runtime ~= nil then
            runtime.status = self.status
        end

    elseif self.effectId == "STARTER_ENGAGEMENT_FAILURE_EFFECT" then
        if isFromClient and vehicle.isServer and self.status == "ATTEMPT" then
            vehicle:startMotor(false)
        end

    elseif self.effectId == "PTO_AUTO_DISENGAGE_CHANCE" then
        if runtime ~= nil then
            runtime.status = self.status
        end

    elseif self.effectId == "PTO_FAILED" then
        if vehicle:getIsActiveForInput(true) then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_pto_auto_disengage_message"), 4000)
        end

    elseif self.effectId == "GEAR_SHIFT_FAILURE_CHANCE" then
        if runtime ~= nil then
            runtime.status = self.status
            runtime.timer  = self.timer
            local motor = vehicle:getMotor()
            if motor and self.extraFloat > 0 then
                motor.gearChangeTimer    = self.extraFloat
                motor.autoGearChangeTimer = self.extraFloat
            end
            if vehicle.spec_AdvancedDamageSystem and self.status == "FAILED" then
                if ADS_Audio ~= nil then
                    ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
                end
            end
        end

    elseif self.effectId == "GEAR_REJECTION_CHANCE" then
        if runtime ~= nil then
            runtime.status = self.status
            runtime.timer  = self.timer
            local motor = vehicle:getMotor()
            if motor and motor.setGear then
                motor:setGear(0, false)
            end
            if ADS_Audio ~= nil then
                ADS_Audio.play(vehicle, "vehicle.gearDisengage1")
            end
            if vehicle:getIsActiveForInput(true) then
                g_currentMission:showBlinkingWarning(g_i18n:getText("ads_breakdowns_gear_disengage_message"), 3000)
            end
        end

    elseif self.effectId == "LIGHTS_FLICKER_CHANCE" then
        if runtime ~= nil then
            runtime.maskBackup = self.extraInt > 0 and self.extraInt or runtime.maskBackup
            runtime.status = self.status
            runtime.timer  = self.timer
        end

    elseif self.effectId == "ENGINE_HESITATION_CHANCE" then
        if runtime ~= nil then
            runtime.status = self.status
            runtime.timer  = self.timer
            if self.status == "CHOKING" then
                local cruiseState = vehicle:getCruiseControlState()
                if cruiseState ~= 0 then
                    runtime.cruiseState = cruiseState
                    vehicle:setCruiseControlState(0, true)
                end
            end
        end
    end
end


function ADS_EffectSyncEvent.send(vehicle, effectId, status, timer, extraInt, extraFloat)

    if g_server ~= nil then
        g_server:broadcastEvent(ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat), nil, nil, vehicle)
    elseif g_client ~= nil and (effectId == "ENGINE_HARD_START_MODIFIER"
            or effectId == "ENGINE_FAILURE"
            or effectId == "STARTER_ENGAGEMENT_FAILURE_EFFECT") then
        g_client:getServerConnection():sendEvent(ADS_EffectSyncEvent.new(vehicle, effectId, status, timer, extraInt, extraFloat))
    end
end


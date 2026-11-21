-- ==========================================================
--  ADS_PushCart: shared movement support for workshop carts.
--  These are vanilla pushHandTool vehicles, so they have a motor.
--
--  Motor: pushing a cart must not need a manual engine start. With the
--  game's automatic motor start enabled the vanilla code already starts and
--  stops it, so nothing is done. With it disabled the cart starts its motor
--  when a player takes it (onStateChange ENTER, on every machine like the
--  vanilla automatic start), stops it when the player lets go (LEAVE), and
--  the start / ignition inputs are removed so no "start motor" hint shows.
--
--  Rolling sound: vehicle.adsPushCart#soundId names one looped ADS_Audio sound (scope
--  "tool", toolKind = the same id, sample in sounds/ads_sounds.xml). It
--  plays while the cart rolls: volume and pitch follow the speed between
--  #minSpeed (silent, lowest pitch) and #maxSpeed (full volume, highest
--  pitch), smoothed over SMOOTH_TIME. Below minSpeed it fades out and stops.
--  Client only; the speed comes from the cart's own movement, so every
--  player near it hears it, pushed or rolling free. Nothing is saved or
--  synced.
--  Carts with a carry-only oil gun supply the pump outlet and parked hose
--  nodes. The hand tool owns the visual change when it leaves its holder.
-- ==========================================================

ADS_PushCart = {}

local SPEC = "spec_" .. g_currentModName .. ".adsPushCart"
local SMOOTH_TIME = 250 -- ms to follow a speed change
local SILENT = 0.01     -- volume factor below which the loop stops
-- Motorized inputs that are pointless on a cart with automatic start.
local MOTOR_ACTIONS = { "TOGGLE_MOTOR_STATE", "MOTOR_STATE_IGNITION", "MOTOR_STATE_ON", "MOTOR_STATE_OFF" }

--- True when the vanilla automatic motor start setting is off, so the cart
--- has to start and stop its motor itself.
local function getIsManualMotorStart()
    local mission = g_currentMission
    return mission ~= nil and mission.missionInfo ~= nil and not mission.missionInfo.automaticMotorStartEnabled
end

function ADS_PushCart.prerequisitesPresent(specializations)
    return true
end

function ADS_PushCart.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_PushCart")
    schema:register(XMLValueType.STRING, "vehicle.adsPushCart#soundId", "ADS_Audio id of the rolling loop")
    schema:register(XMLValueType.FLOAT, "vehicle.adsPushCart#minSpeed", "Speed (km/h) where the sound starts", 0.3)
    schema:register(XMLValueType.FLOAT, "vehicle.adsPushCart#maxSpeed", "Speed (km/h) of full volume and pitch", 5)
    schema:register(XMLValueType.FLOAT, "vehicle.adsPushCart#minPitch", "Pitch offset at minSpeed", -0.15)
    schema:register(XMLValueType.FLOAT, "vehicle.adsPushCart#maxPitch", "Pitch offset at maxSpeed", 0.05)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsPushCart#gunHoseStart", "Pump outlet for a carry-only oil gun")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsPushCart#gunStowedHose", "Visible hose when the oil gun is docked")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsPushCart#gunStowedHoseUpper", "Docked hose section that folds with the handle")
    schema:setXMLSpecializationType()
end

function ADS_PushCart.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onStateChange", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", ADS_PushCart)
end

function ADS_PushCart:onLoad(savegame)
    local spec = self[SPEC]
    local key = "vehicle.adsPushCart"
    spec.soundId = self.xmlFile:getValue(key .. "#soundId")
    spec.minSpeed = self.xmlFile:getValue(key .. "#minSpeed", 0.3)
    spec.maxSpeed = math.max(self.xmlFile:getValue(key .. "#maxSpeed", 5), spec.minSpeed + 0.1)
    spec.minPitch = self.xmlFile:getValue(key .. "#minPitch", -0.15)
    spec.maxPitch = self.xmlFile:getValue(key .. "#maxPitch", 0.05)
    spec.factor = 0
    spec.isPlaying = false
    spec.gunHoseStart = self.xmlFile:getValue(key .. "#gunHoseStart", nil, self.components, self.i3dMappings)
    spec.gunStowedHose = self.xmlFile:getValue(key .. "#gunStowedHose", nil, self.components, self.i3dMappings)
    spec.gunStowedHoseUpper = self.xmlFile:getValue(key .. "#gunStowedHoseUpper", nil, self.components, self.i3dMappings)

    if not self.isClient or spec.soundId == nil or ADS_Audio == nil then
        spec.soundId = nil
        SpecializationUtil.removeEventListener(self, "onUpdate", ADS_PushCart)
        return
    end
    -- ADS_Audio loads the "tool" sounds whose toolKind matches this id.
    self.adsAudioToolKind = spec.soundId
    ADS_Audio.loadToolSamples(self)
end

-- Sync saved cruise-control presets to the cart's current XML max speeds so
-- existing saves pick up updated forward/reverse limits instead of keeping
-- stale lower values (e.g. old 3/4 km/h reverse presets).
function ADS_PushCart:onPostLoad(savegame)
    if not self.isServer then
        return
    end
    local drivable = self.spec_drivable
    local cruiseControl = drivable ~= nil and drivable.cruiseControl or nil
    if cruiseControl == nil or self.setCruiseControlMaxSpeed == nil then
        return
    end
    local motor = self.getMotor ~= nil and self:getMotor() or nil
    local maxForward = cruiseControl.maxSpeed
        or (motor ~= nil and motor.getMaximumForwardSpeed ~= nil and math.floor(motor:getMaximumForwardSpeed() * 3.6 + 0.5) or nil)
    local maxReverse = cruiseControl.maxSpeedReverse
        or (motor ~= nil and motor.getMaximumBackwardSpeed ~= nil and math.floor(motor:getMaximumBackwardSpeed() * 3.6 + 0.5) or nil)
    if maxForward ~= nil and maxReverse ~= nil
        and (cruiseControl.speed ~= maxForward or cruiseControl.speedReverse ~= maxReverse) then
        self:setCruiseControlMaxSpeed(maxForward, maxReverse)
        cruiseControl.speedSent = cruiseControl.speed
        cruiseControl.speedReverseSent = cruiseControl.speedReverse
    end
end

function ADS_PushCart:onDelete()
    local spec = self[SPEC]
    if spec ~= nil and spec.soundId ~= nil and ADS_Audio ~= nil then
        ADS_Audio.releaseToolSamples(self)
    end
end

function ADS_PushCart.getGunCarrier(handTool)
    local tethered = handTool.spec_tethered
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    local cart = holder ~= nil and holder.parent or nil
    local spec = cart ~= nil and cart[SPEC] or nil
    if spec ~= nil and spec.gunHoseStart ~= nil and spec.gunHoseStart ~= 0 then
        return cart, spec.gunHoseStart, spec.gunStowedHose, spec.gunStowedHoseUpper
    end
    return nil
end

-- ----------------------------------------------------------
--  MOTOR
-- ----------------------------------------------------------

function ADS_PushCart:onStateChange(state, vehicle, isControlling)
    if self.getMotorState == nil or not getIsManualMotorStart() then
        return
    end
    if state == VehicleStateChange.ENTER_VEHICLE then
        if self:getCanMotorRun() then
            self:startMotor(true)
        end
    elseif state == VehicleStateChange.LEAVE_VEHICLE then
        self:stopMotor(true)
    end
end

-- Runs after Motorized:onRegisterActionEvents (motorized comes first in the
-- type). Removing the entries also keeps Motorized.updateActionEvents from
-- showing them again on every tick.
function ADS_PushCart:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    local motorized = self.spec_motorized
    if not self.isClient or motorized == nil or motorized.actionEvents == nil or not getIsManualMotorStart() then
        return
    end
    for _, name in ipairs(MOTOR_ACTIONS) do
        local action = InputAction[name]
        local actionEvent = action ~= nil and motorized.actionEvents[action] or nil
        if actionEvent ~= nil then
            g_inputBinding:removeActionEvent(actionEvent.actionEventId)
            motorized.actionEvents[action] = nil
        end
    end
end

-- ----------------------------------------------------------
--  ROLLING SOUND
-- ----------------------------------------------------------

-- Runs every frame while the cart is active: the loop volume has to follow
-- the speed smoothly, and the work is a few multiplications.
function ADS_PushCart:onUpdate(dt)
    local spec = self[SPEC]
    local speed = self:getLastSpeed()
    local target = math.clamp((speed - spec.minSpeed) / (spec.maxSpeed - spec.minSpeed), 0, 1)
    spec.factor = spec.factor + (target - spec.factor) * math.min(dt / SMOOTH_TIME, 1)

    if spec.factor > SILENT then
        ADS_Audio.updateLoop(self, spec.soundId, {
            volumeScale = spec.factor,
            pitch = spec.minPitch + (spec.maxPitch - spec.minPitch) * spec.factor
        })
        spec.isPlaying = true
        -- keep updating until the loop has faded out
        self:raiseActive()
    elseif spec.isPlaying then
        ADS_Audio.resetLoop(self, spec.soundId)
        spec.isPlaying = false
        spec.factor = 0
    end
end

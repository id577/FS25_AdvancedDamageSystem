-- ==========================================================
--  ADS_PushCart: rolling sound of the ADS push carts (oil dispenser
--  trolley, mobile charger). Both are vanilla pushHandTool vehicles.
--
--  vehicle.adsPushCart#soundId names one looped ADS_Audio sound (scope
--  "tool", toolKind = the same id, sample in sounds/ads_sounds.xml). It
--  plays while the cart rolls: volume and pitch follow the speed between
--  #minSpeed (silent, lowest pitch) and #maxSpeed (full volume, highest
--  pitch), smoothed over SMOOTH_TIME. Below minSpeed it fades out and stops.
--  Client only; the speed comes from the cart's own movement, so every
--  player near it hears it, pushed or rolling free. Nothing is saved or
--  synced.
-- ==========================================================

ADS_PushCart = {}

local SPEC = "spec_" .. g_currentModName .. ".adsPushCart"
local SMOOTH_TIME = 250 -- ms to follow a speed change
local SILENT = 0.01     -- volume factor below which the loop stops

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
    schema:setXMLSpecializationType()
end

function ADS_PushCart.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_PushCart)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_PushCart)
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

    if not self.isClient or spec.soundId == nil or ADS_Audio == nil then
        spec.soundId = nil
        SpecializationUtil.removeEventListener(self, "onUpdate", ADS_PushCart)
        return
    end
    -- ADS_Audio loads the "tool" sounds whose toolKind matches this id.
    self.adsAudioToolKind = spec.soundId
    ADS_Audio.loadToolSamples(self)
end

function ADS_PushCart:onDelete()
    local spec = self[SPEC]
    if spec ~= nil and spec.soundId ~= nil and ADS_Audio ~= nil then
        ADS_Audio.releaseToolSamples(self)
    end
end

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

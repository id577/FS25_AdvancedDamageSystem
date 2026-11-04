ADS_OilGunHandTool = ADS_OilGunHandTool or {}

local M = ADS_OilGunHandTool

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Dispensing gun of the oil dispenser trolley. The vanilla "tethered" and
-- "storable" specializations keep it on the trolley's hose; this one adds
-- pouring the drum's fluid into ADS vehicles (hold the trigger). The rules and
-- the server transfer live in ADS_OilBarrels (ADS_OilDispenser.lua).
-- Clients smoothly lower the nozzle into a pour pose and add a small pump
-- pulse while the server reports a pour. The pose is visual only: the trolley,
-- fluid transfer, saved state and network protocol are unchanged.
-- Once the nozzle is lowered, liquid leaves pourSpout along the nozzle in a
-- short arc and falls down: the stream shared with the canisters
-- (adsCanisterHandTool, POUR STREAM).
-- While held, a client-only rubber hose follows the pump outlet and the
-- animated gun inlet through ADS_Cables. Returning the gun removes the hose.
-- Automatic take-up keeps a shallow arc; the fitting nodes define its exits.
-- The prototype is currently disabled by HAND_TOOLS.OIL_GUN_HOSE.ENABLED.

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsOilGunHandTool"

-- One looped pour sound per fluid family, shared with the canisters.
local POUR_SOUND_IDS = {
    motorOil = "tool.canister.pourOil",
    transmissionHydraulicOil = "tool.canister.pourOil",
    hydraulicOil = "tool.canister.pourOil",
    coolant = "tool.canister.pourCoolant"
}

-- Dispenser pump loop of the trolley, played under the fluid sound while the
-- gun pours (canisters pour by hand and have no pump).
local PUMP_SOUND_ID = "tool.oilDispenser.pump"

local POUR_LOOP_ACTIVE = { active = true, loops = 0 }
local POUR_LOOP_STOP = { active = false }

-- Refresh interval of the bottom hint line; every refresh costs a raycast.
local ACTION_HINT_REFRESH_MS = 200

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getSpec(handTool)
    return handTool[SPEC_NAME]
end

local function isLocalOwner(handTool)
    local player = handTool:getCarryingPlayer()
    return player ~= nil and g_localPlayer ~= nil and player == g_localPlayer
end

-- ----------------------------------------------------------
--                       DELIVERY HOSE
-- ----------------------------------------------------------

local function deleteHose(handTool)
    local spec = getSpec(handTool)
    if spec.hose ~= nil then
        ADS_Cables.deleteCable(spec.hose)
        spec.hose = nil
    end
end

local function updateHose(handTool)
    local spec = getSpec(handTool)
    if ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED ~= true then
        deleteHose(handTool)
        return
    end
    if not handTool.isClient or spec.hoseEndNode == nil then
        return
    end
    if not handTool:getIsHeld() then
        deleteHose(handTool)
        return
    end
    -- Remote idle guns also need an update until the replicated holder is
    -- available. The cable system itself follows both ends every frame.
    handTool:raiseActive()
    if spec.hoseAttempted then
        return
    end

    local trolley = ADS_OilBarrels.getGunTrolley(handTool)
    local dispenser = trolley ~= nil and trolley[ADS_OilBarrels.DISPENSER_SPEC] or nil
    local startNode = dispenser ~= nil and dispenser.hoseNode or nil
    if startNode == nil or startNode == 0 or not entityExists(startNode) then
        return
    end

    local endNode = spec.hoseEndNode
    local config = ADS_Config.HAND_TOOLS.OIL_GUN_HOSE
    spec.hoseAttempted = true -- a failed asset load must not be retried every frame
    spec.hose = ADS_Cables.createCable({
        kind = ADS_Cables.KIND.HOSE,
        retractable = true,
        diameterScale = config.DIAMETER_SCALE,
        color = config.COLOR,
        getStartDirection = function()
            return localDirectionToWorld(startNode, 0, 0, 1)
        end,
        getEndDirection = function()
            return localDirectionToWorld(endNode, 0, 0, 1)
        end,
        getStart = function()
            if trolley.isDeleted or not entityExists(startNode) then
                return nil
            end
            return getWorldTranslation(startNode)
        end,
        getEnd = function()
            if handTool.isDeleted or not handTool:getIsHeld() or not entityExists(endNode) then
                return nil
            end
            return getWorldTranslation(endNode)
        end
    })
end

-- ----------------------------------------------------------
--                       POUR ANIMATION
-- ----------------------------------------------------------

local function resetPourAnimation(handTool)
    local spec = getSpec(handTool)
    if spec.pourStream ~= nil then
        adsCanisterHandTool.resetPourStream(spec.pourStream)
    end

    local animation = spec.pourAnimation
    if animation == nil or animation.progress == 0 then
        return
    end

    animation.progress = 0
    animation.pulsePhase = 0
    setRotation(animation.node, animation.rx, animation.ry, animation.rz)
    setTranslation(animation.node, animation.x, animation.y, animation.z)
end

local function updatePourAnimation(handTool, dt)
    local spec = getSpec(handTool)
    local animation = spec.pourAnimation
    if animation == nil then
        return
    end
    if not handTool:getIsHeld() then
        resetPourAnimation(handTool)
        return
    end
    if not spec.isPouring and animation.progress == 0 then
        return
    end

    local elapsed = math.max(dt or 0, 0)
    local duration = spec.isPouring and animation.raiseDuration or animation.returnDuration
    local step = elapsed / duration
    if spec.isPouring then
        animation.progress = math.min(animation.progress + step, 1)
        animation.pulsePhase = (animation.pulsePhase + elapsed * 0.001 * animation.frequency * 2 * math.pi)
            % (2 * math.pi)
    elseif step >= animation.progress then
        resetPourAnimation(handTool)
        return
    else
        animation.progress = animation.progress - step
    end

    -- Per-frame work is limited to this smooth pose and pump pulse. On stop,
    -- freeze the pulse phase and fade its last offset with the return pose so
    -- stopping or restarting mid-transition cannot snap the nozzle.
    local progress = animation.progress
    local blend = progress * progress * (3 - 2 * progress)
    local pulse = math.sin(animation.pulsePhase) * animation.pulse * blend
    local player = handTool:getCarryingPlayer()
    local firstPerson = player == g_localPlayer and player ~= nil
        and player.camera ~= nil and player.camera.isFirstPerson
    -- Camera-held tools can lift/reach; in third person keep the grip on the
    -- character's hand, with only the millimetre-scale pump movement.
    local lift = firstPerson and animation.lift * blend or 0
    local reach = firstPerson and animation.reach * blend or 0
    setRotation(animation.node, animation.rx + animation.workTilt * blend,
        animation.ry + animation.workYaw * blend, animation.rz)
    setTranslation(animation.node, animation.x, animation.y + lift, animation.z + reach + pulse)
    if not spec.isPouring then
        -- A remote gun must finish returning even after its sound loop stops.
        handTool:raiseActive()
    end
end

-- Liquid leaves the nozzle once the pour pose is mostly reached and drains
-- away after the pour stops.
local function updatePourStream(handTool, dt)
    local spec = getSpec(handTool)
    if spec.pourStream == nil or spec.pourAnimation == nil then
        return
    end

    local config = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_EFFECT
    local key = spec.pourConsumableKey or spec.pourStream.activeKey
    local isFlowing = spec.isPouring and handTool:getIsHeld()
        and spec.pourAnimation.progress >= config.STREAM_START_PROGRESS
    if adsCanisterHandTool.updatePourStream(spec.pourStream, isFlowing, key, config.STREAM_RADIUS[key or ""],
        config.EXIT_SPEED, dt) then
        handTool:raiseActive()
    end
end

-- Keeps one looped sample in sync with the streamed pour state.
local function syncPourLoop(handTool, spec, field, soundId)
    if soundId == spec[field] then
        if soundId ~= nil then
            ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
        end
        return
    end

    if spec[field] ~= nil then
        ADS_Audio.updateLoop(handTool, spec[field], POUR_LOOP_STOP)
    end
    spec[field] = soundId
    if soundId ~= nil then
        ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
    end
end

local function updatePourSound(handTool)
    local spec = getSpec(handTool)
    if spec == nil or ADS_Audio == nil or ADS_Audio.updateLoop == nil then
        return
    end

    -- The pump loop and the fluid loop are independent samples and play
    -- on top of each other for the whole pour.
    syncPourLoop(handTool, spec, "pumpSoundId", spec.isPouring and PUMP_SOUND_ID or nil)
    syncPourLoop(handTool, spec, "pourSoundId", spec.isPouring and POUR_SOUND_IDS[spec.pourConsumableKey or ""] or nil)
end

-- Throttled refresh of the hint text while the gun is in the owner's hands;
-- keeps the update running like the canister proxy does.
local function updateActionHint(handTool, dt)
    local spec = getSpec(handTool)
    if not handTool:getIsHeld() then
        spec.actionHintText = nil
        spec.actionNoticeText = nil
        return
    end

    spec.actionHintTimer = math.max((spec.actionHintTimer or 0) - (dt or 0), 0)
    if spec.actionHintTimer <= 0 then
        spec.actionHintTimer = ACTION_HINT_REFRESH_MS
        spec.actionHintText, spec.actionHintIcon, spec.actionNoticeText = ADS_OilBarrels.getGunPourHint(handTool)
    end

    handTool:raiseActive()
end

-- ==========================================================
--                    LIFECYCLE CALLBACKS
-- ==========================================================

function M:onLoad(xmlFile, baseDirectory)
    local spec = self[SPEC_NAME] or {}
    self[SPEC_NAME] = spec

    -- Pour state: server-owned, streamed so the owner's HUD and every client's
    -- sound follow it. pourConsumableKey is streamed for the sound choice.
    spec.isPouring = false
    spec.pourLevel = 0
    spec.pourCapacity = 0
    spec.pourConsumableKey = nil
    spec.pourSoundId = nil
    spec.pumpSoundId = nil

    -- Owner-client request state while the trigger is held.
    spec.pourRequested = false
    spec.pourRequestVehicle = nil
    spec.pourAcknowledged = false
    spec.pourActionEventId = nil

    -- Owner client: bottom hint line naming the pour that can start.
    spec.actionHintTimer = 0
    spec.actionHintText = nil
    spec.actionHintIcon = nil

    spec.hose = nil
    spec.hoseAttempted = false
    spec.hoseEndNode = nil
    if self.isClient and self.components ~= nil and self.i3dMappings ~= nil
        and self.i3dMappings.hoseEnd ~= nil then
        local node = I3DUtil.indexToObject(self.components, "hoseEnd", self.i3dMappings)
        if node ~= nil and node ~= 0 then
            spec.hoseEndNode = node
        end
    end

    spec.dirtyFlag = self:getNextDirtyFlag()

    spec.pourAnimation = nil
    if self.isClient and self.components ~= nil and self.i3dMappings ~= nil
        and self.i3dMappings.pourPivot ~= nil then
        local node = I3DUtil.indexToObject(self.components, "pourPivot", self.i3dMappings)
        if node ~= nil and node ~= 0 then
            local config = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_ANIMATION
            local rx, ry, rz = getRotation(node)
            local x, y, z = getTranslation(node)
            spec.pourAnimation = {
                node = node, rx = rx, ry = ry, rz = rz,
                x = x, y = y, z = z,
                progress = 0, pulsePhase = 0,
                raiseDuration = math.max(config.RAISE_DURATION_MS, 1),
                returnDuration = math.max(config.RETURN_DURATION_MS, 1),
                workTilt = math.rad(config.WORK_TILT_DEGREES),
                workYaw = math.rad(config.WORK_YAW_DEGREES),
                lift = config.LIFT_METERS, reach = config.REACH_METERS,
                frequency = config.PULSE_FREQUENCY_HZ, pulse = config.PULSE_METERS
            }
        end
    end

    spec.pourStream = nil
    if spec.pourAnimation ~= nil and self.i3dMappings.pourSpout ~= nil and adsCanisterHandTool ~= nil
        and adsCanisterHandTool.createPourStream ~= nil then
        spec.pourStream = adsCanisterHandTool.createPourStream(
            I3DUtil.indexToObject(self.components, "pourSpout", self.i3dMappings))
    end

    if ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
        -- The gun pours like a canister (same fluid sounds) but also runs the
        -- dispenser pump loop, so it loads both tool kinds.
        self.adsAudioToolKind = {canister = true, oilGun = true}
        ADS_Audio.loadToolSamples(self)
    end
end

function M:onDelete()
    local spec = getSpec(self)
    if spec == nil then
        return
    end

    deleteHose(self)
    -- Flush the final material use before dropping the pour state.
    if self.isServer then ADS_OilBarrels.stopGunPourServer(self, nil) end
    spec.isPouring = false
    resetPourAnimation(self)
    if spec.pourStream ~= nil then
        adsCanisterHandTool.deletePourStream(spec.pourStream)
        spec.pourStream = nil
    end
    updatePourSound(self)
    if ADS_Audio ~= nil and ADS_Audio.releaseToolSamples ~= nil then
        ADS_Audio.releaseToolSamples(self)
    end
end

function M:onHeldStart()
    getSpec(self).hoseAttempted = false
    if self.isClient then
        self:raiseActive()
    end
    -- Starts the owner's hint refresh loop (updateActionHint keeps it alive).
    if isLocalOwner(self) then
        getSpec(self).actionHintTimer = 0
        self:raiseActive()
    end
end

function M:onHeldEnd()
    -- Hung back on the trolley, snapped back by the hose, or the player entered a vehicle.
    getSpec(self).actionHintText = nil
    deleteHose(self)
    resetPourAnimation(self)
    if isLocalOwner(self) then
        ADS_OilBarrels.requestGunPourStop(self)
    end
    if self.isServer then
        ADS_OilBarrels.stopGunPourServer(self, nil)
    end
end

-- ==========================================================
--                  NETWORK SYNCHRONIZATION
-- ==========================================================

-- Append-only: the index travels in the update stream.
local CONSUMABLE_KEYS = { "motorOil", "transmissionHydraulicOil", "coolant", "hydraulicOil" }
local CONSUMABLE_KEY_BITS = 3

local function getConsumableKeyIndex(key)
    for i, k in ipairs(CONSUMABLE_KEYS) do
        if k == key then
            return i
        end
    end
    return 0
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        if streamWriteBool(streamId, spec.isPouring == true) then
            streamWriteUIntN(streamId, getConsumableKeyIndex(spec.pourConsumableKey), CONSUMABLE_KEY_BITS)
            streamWriteFloat32(streamId, spec.pourLevel or 0)
            streamWriteFloat32(streamId, spec.pourCapacity or 0)
        end
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    if streamReadBool(streamId) then
        spec.isPouring = streamReadBool(streamId)
        if spec.isPouring then
            spec.pourConsumableKey = CONSUMABLE_KEYS[streamReadUIntN(streamId, CONSUMABLE_KEY_BITS)]
            spec.pourLevel = streamReadFloat32(streamId)
            spec.pourCapacity = streamReadFloat32(streamId)
        else
            spec.pourConsumableKey = nil
        end
    end

    updatePourSound(self)
    if spec.isPouring or (spec.pourAnimation ~= nil and spec.pourAnimation.progress > 0) then
        self:raiseActive()
    end
end

-- ==========================================================
--                       INPUT HANDLING
-- ==========================================================

function M:onRegisterActionEvents()
    local spec = getSpec(self)
    if not self:getIsActiveForInput(true) then
        return
    end

    local _, pourEventId = self:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL,
        self,
        M.onPourAction,
        true,
        true,
        false,
        true,
        nil
    )

    spec.pourActionEventId = pourEventId
    if pourEventId ~= nil then
        g_inputBinding:setActionEventTextPriority(pourEventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(pourEventId, g_i18n:getText("ads_canister_pour"))
        g_inputBinding:setActionEventActive(pourEventId, true)
    end
end

function M:onPourAction(actionName, inputValue)
    if inputValue > 0 then
        ADS_OilBarrels.requestGunPourStart(self)
    else
        ADS_OilBarrels.requestGunPourStop(self)
    end
end

-- ==========================================================
--                     UPDATE AND DRAW
-- ==========================================================

function M:onUpdate(dt)
    local spec = getSpec(self)

    if isLocalOwner(self) then
        ADS_OilBarrels.updateGunPourClient(self)
        updateActionHint(self, dt)
    end

    if self.isServer then
        ADS_OilBarrels.updateGunPourServer(self, dt)
    end

    updatePourSound(self)
    updatePourAnimation(self, dt)
    updatePourStream(self, dt)
    updateHose(self)
    if spec.isPouring then
        -- Keep the looped pour sample maintained every frame while it runs.
        self:raiseActive()
    end
end

function M:onDraw()
    if not self:getIsHeld() or not isLocalOwner(self) or g_currentMission == nil
        or g_currentMission.addExtraPrintText == nil then
        return
    end

    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        local spec = getSpec(self)
        ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon, ADS_Hud.COLOR_HINT_WARNING)
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        local spec = getSpec(self)
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            g_i18n:getText("ads_canister_pour"))
    end

    local fillTypeIndex, liters = ADS_OilBarrels.getTrolleyFluid(ADS_OilBarrels.getGunTrolley(self))
    if liters < 0.01 then
        g_currentMission:addExtraPrintText(g_i18n:getText("ads_oil_gun_no_barrel"))
        return
    end

    local fillType = fillTypeIndex ~= nil and g_fillTypeManager:getFillTypeByIndex(fillTypeIndex) or nil
    local title = fillType ~= nil and fillType.title or "?"
    g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_canister_hud_level"), title,
        liters, ADS_OilBarrels.LITERS_PER_BARREL))
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerEventListeners(handToolType)
    SpecializationUtil.registerEventListener(handToolType, "onLoad", M)
    SpecializationUtil.registerEventListener(handToolType, "onDelete", M)
    SpecializationUtil.registerEventListener(handToolType, "onUpdate", M)
    SpecializationUtil.registerEventListener(handToolType, "onDraw", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldStart", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handToolType, "onRegisterActionEvents", M)
end

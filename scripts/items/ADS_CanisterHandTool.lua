adsCanisterHandTool = adsCanisterHandTool or {}

local M = adsCanisterHandTool

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Visual proxy of a physical ADS canister held in a firm grip. The canister
-- vehicle itself stays alive (parked by ADS_Canisters); this tool only shows
-- it in the hand and carries its fill state. It is never saved: on save or
-- disconnect the canister simply returns to where it was taken.
-- On clients the canister tilts smoothly around its grip while the server
-- reports a pour, then returns to rest. This pose is purely visual; it does
-- not move the parked vehicle or add saved/networked state.
-- The same proxy also carries single fixed-size parts (battery, air filter;
-- objects/<part>/<part>Hand.xml): they have no fill level and cannot pour,
-- their grade and label come from ADS_ConsumablePack.
-- A tool item (grease gun; objects/greaseGun/greaseGunHand.xml) combines
-- this proxy with adsHandTools: this specialization only keeps the parked
-- item (put down, destroy), the tool's primary action, hint line and sounds
-- belong to adsHandTools.
-- Its body material is copied from the configured physical item, including
-- shop colors, after the vehicle reference resolves on each client.

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsCanisterHandTool"

-- Target refresh interval of the primary action (install state and the bottom
-- hint line); every refresh costs a raycast.
local ACTION_TARGET_REFRESH_MS = 200

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getSpec(handTool)
    return handTool[SPEC_NAME]
end

local function resolveMappedNode(handTool, mappingKey)
    if handTool.components == nil or handTool.i3dMappings == nil then
        return nil
    end

    -- Shared specializations probe optional nodes; skip ids this tool's XML
    -- does not map so I3DUtil does not log "Index not found".
    if handTool.i3dMappings[mappingKey] == nil then
        return nil
    end

    return I3DUtil.indexToObject(handTool.components, mappingKey, handTool.i3dMappings)
end

-- Specialization names carry the mod prefix ("<modName>.adsHandTools").
local TOOL_FUNCTION_SPEC = "adsHandTools"

local function hasToolFunction(handTool)
    for _, name in pairs(handTool.specializationNames or {}) do
        if name == TOOL_FUNCTION_SPEC or string.sub(name, -(#TOOL_FUNCTION_SPEC + 1)) == "." .. TOOL_FUNCTION_SPEC then
            return true
        end
    end
    return false
end

local function isLocalOwner(handTool)
    local player = handTool:getCarryingPlayer()
    return player ~= nil and g_localPlayer ~= nil and player == g_localPlayer
end

local function updateVisuals(handTool)
    local spec = getSpec(handTool)
    if spec.isToolProxy then
        local vehicle = spec.vehicle
        if handTool.isClient and vehicle ~= nil and not vehicle.isDeleted
            and vehicle.components ~= nil and vehicle.i3dMappings ~= nil
            and vehicle.i3dMappings.body ~= nil then
            local body = resolveMappedNode(handTool, "body")
            local itemBody = I3DUtil.indexToObject(vehicle.components, "body", vehicle.i3dMappings)
            if body ~= nil and itemBody ~= nil then
                -- Share this item's configured material, never edit the shared
                -- i3d default (other guns may have a different shop color).
                setMaterial(body, getMaterial(itemBody, 0), 0)
            end
        end
        return
    end

    if not spec.canPour then
        if spec.vehicle ~= nil and ADS_ConsumablePack ~= nil then
            ADS_ConsumablePack.applyHandVisuals(handTool, spec.vehicle)
        end
        return
    end

    for _, node in pairs(spec.visualNodes) do
        setVisibility(node, false)
    end

    local info = ADS_Canisters.getFluidInfo(spec.fillTypeIndex)
    if info == nil then
        return
    end

    local bodyNode = spec.visualNodes[info.bodyNode]
    if bodyNode ~= nil then
        setVisibility(bodyNode, true)
    end

    local labelNode = spec.visualNodes[info.labelNode]
    if labelNode ~= nil then
        setVisibility(labelNode, true)
    end
end

-- ----------------------------------------------------------
--                       POUR ANIMATION
-- ----------------------------------------------------------

local function resetPourAnimation(handTool)
    local animation = getSpec(handTool).pourAnimation
    if animation == nil or animation.progress == 0 then
        return
    end

    animation.progress = 0
    setRotation(animation.node, animation.rx, animation.ry, animation.rz)
end

local function updatePourAnimation(handTool, dt)
    local spec = getSpec(handTool)
    local animation = spec.pourAnimation
    if animation == nil then
        return
    end

    if spec.isReleased or not handTool:getIsHeld() then
        resetPourAnimation(handTool)
        return
    end

    local target = spec.isPouring and 1 or 0
    local progress = animation.progress
    if progress == target then
        return
    end

    local duration = spec.isPouring and animation.tiltDuration or animation.returnDuration
    local step = math.max(dt, 0) / duration
    if spec.isPouring then
        progress = math.min(progress + step, 1)
    else
        progress = math.max(progress - step, 0)
    end
    animation.progress = progress

    -- Only the smooth pose transition runs per frame. The pivot in the I3D
    -- keeps the grip fixed and carries every fluid body and label together.
    local blend = progress * progress * (3 - 2 * progress)
    setRotation(animation.node, animation.rx + animation.tiltAngle * blend, animation.ry, animation.rz)
    if progress ~= target then
        -- Remote tools must keep updating through the return after the
        -- server stops pouring and the looped sound no longer keeps them active.
        handTool:raiseActive()
    end
end

-- One looped pour sound per fluid family: both oils share the oil sample.
-- It plays only while the server reports an active pour and is cut off the
-- moment the pour stops or the proxy is deleted.
local POUR_SOUND_IDS = {
    motorOil = "tool.canister.pourOil",
    transmissionHydraulicOil = "tool.canister.pourOil",
    hydraulicOil = "tool.canister.pourOil",
    coolant = "tool.canister.pourCoolant"
}

local POUR_LOOP_ACTIVE = { active = true, loops = 0 }
local POUR_LOOP_STOP = { active = false }

local function updatePourSound(handTool)
    local spec = getSpec(handTool)
    if spec == nil or ADS_Audio == nil or ADS_Audio.updateLoop == nil then
        return
    end

    local soundId = nil
    if spec.isPouring then
        local info = ADS_Canisters.getFluidInfo(spec.fillTypeIndex)
        soundId = info ~= nil and POUR_SOUND_IDS[info.consumableKey] or nil
    end

    if soundId == spec.pourSoundId then
        if soundId ~= nil then
            ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
        end
        return
    end

    if spec.pourSoundId ~= nil then
        ADS_Audio.updateLoop(handTool, spec.pourSoundId, POUR_LOOP_STOP)
    end
    spec.pourSoundId = soundId
    if soundId ~= nil then
        ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
    end
end

--- Refreshes what the primary action can do to the vehicle under the
--- crosshair: the install action stays enabled while the carried part applies
--- to it, and the bottom hint line names the pour or install that can start.
--- Throttled: each refresh costs a raycast.
local function updatePrimaryActionTarget(handTool, dt)
    local spec = getSpec(handTool)
    if spec.isReleased then
        spec.actionHintText = nil
        spec.actionNoticeText = nil
        return
    end

    spec.actionTargetTimer = math.max((spec.actionTargetTimer or 0) - (dt or 0), 0)
    if spec.actionTargetTimer <= 0 then
        spec.actionTargetTimer = ACTION_TARGET_REFRESH_MS

        if spec.canPour then
            spec.actionHintText, spec.actionHintIcon, spec.actionNoticeText = ADS_Canisters.getPourHint(handTool)
        else
            local vehicle = ADS_Canisters.findInstallTarget(handTool)
            if spec.installActionEventId ~= nil then
                g_inputBinding:setActionEventActive(spec.installActionEventId, vehicle ~= nil)
            end
            spec.actionHintText, spec.actionHintIcon, spec.actionNoticeText = ADS_Canisters.getInstallHint(handTool, vehicle)
        end
    end

    -- The refresh must keep running while the item is held.
    handTool:raiseActive()
end

-- ==========================================================
--                    LIFECYCLE CALLBACKS
-- ==========================================================

function M:onLoad(xmlFile, baseDirectory)
    local spec = self[SPEC_NAME] or {}
    self[SPEC_NAME] = spec

    spec.vehicle = nil
    spec.pendingVehicleId = nil
    spec.fillTypeIndex = nil
    spec.fillLevel = 0
    spec.capacity = 0
    spec.isReleased = false
    spec.releaseRequested = false
    spec.equipPending = false
    spec.deleteRequested = false
    spec.putDownActionEventId = nil
    spec.pourActionEventId = nil
    spec.installActionEventId = nil

    -- Owner client: primary action target refresh and its bottom hint.
    spec.actionTargetTimer = 0
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionHintIcon = nil

    -- Pour state: server-owned, streamed so the owner's HUD follows it.
    spec.isPouring = false
    spec.pourLevel = 0
    spec.pourCapacity = 0
    spec.pourSoundId = nil

    -- Owner-client request state while the pour button is held.
    spec.pourRequested = false
    spec.pourRequestVehicle = nil
    spec.pourAcknowledged = false

    spec.dirtyFlag = self:getNextDirtyFlag()

    spec.visualNodes = {}
    for _, info in pairs(ADS_Canisters.FLUIDS) do
        for _, mappingKey in ipairs({ info.bodyNode, info.labelNode }) do
            if spec.visualNodes[mappingKey] == nil then
                local node = resolveMappedNode(self, mappingKey)
                if node ~= nil and node ~= 0 then
                    spec.visualNodes[mappingKey] = node
                end
            end
        end
    end

    -- A tool proxy has its own function (adsHandTools on the same type).
    spec.isToolProxy = hasToolFunction(self)

    -- Only the canister proxy (it has the fluid bodies and labels) pours;
    -- part proxies (battery, air filter) just carry.
    spec.canPour = not spec.isToolProxy and next(spec.visualNodes) ~= nil

    spec.pourAnimation = nil
    if self.isClient and spec.canPour then
        local node = resolveMappedNode(self, "pourPivot")
        if node ~= nil and node ~= 0 then
            local config = ADS_Config.HAND_TOOLS.CANISTER_POUR_ANIMATION
            local rx, ry, rz = getRotation(node)
            spec.pourAnimation = {
                node = node,
                rx = rx, ry = ry, rz = rz,
                progress = 0,
                tiltAngle = math.rad(config.TILT_DEGREES),
                tiltDuration = math.max(config.TILT_DURATION_MS, 1),
                returnDuration = math.max(config.RETURN_DURATION_MS, 1)
            }
        end
    end

    updateVisuals(self)

    -- A tool proxy loads its own samples in adsHandTools.
    if not spec.isToolProxy and ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
        self.adsAudioToolKind = "canister"
        ADS_Audio.loadToolSamples(self)
    end
end

function M:onDelete()
    local spec = getSpec(self)
    if spec == nil then
        return
    end

    if self.isServer then ADS_Canisters.stopPourServer(self, nil) end
    spec.isPouring = false
    resetPourAnimation(self)
    updatePourSound(self)
    ADS_Canisters.cancelInstall(self, false)
    if ADS_Audio ~= nil and ADS_Audio.releaseToolSamples ~= nil then
        ADS_Audio.releaseToolSamples(self)
    end

    -- Deleted without a regular release (sold, mission end, error path).
    if self.isServer then
        ADS_Canisters.onProxyLostServer(self)
    end
end

-- ==========================================================
--                     CANISTER STATE API
-- ==========================================================

function M:setCanisterVehicle(vehicle)
    local spec = getSpec(self)
    spec.vehicle = vehicle

    local fillTypeIndex, fillLevel, capacity = ADS_Canisters.getCanisterFluid(vehicle)
    spec.fillTypeIndex = fillTypeIndex
    spec.fillLevel = fillLevel or 0
    spec.capacity = capacity or 0

    updateVisuals(self)

    if self.isServer then
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
end

function M:getCanisterVehicle()
    return getSpec(self).vehicle
end

-- ==========================================================
--                  NETWORK SYNCHRONIZATION
-- ==========================================================

function M:onWriteStream(streamId, connection)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    NetworkUtil.writeNodeObject(streamId, spec.vehicle)
    if streamWriteBool(streamId, spec.fillTypeIndex ~= nil) then
        streamWriteUIntN(streamId, spec.fillTypeIndex, FillTypeManager.SEND_NUM_BITS)
    end
    streamWriteFloat32(streamId, spec.fillLevel or 0)
    streamWriteFloat32(streamId, spec.capacity or 0)
end

function M:onReadStream(streamId, connection)
    if not connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    -- The canister may not be synchronized yet on a joining client, so the
    -- id is resolved in onUpdate.
    spec.pendingVehicleId = NetworkUtil.readNodeObjectId(streamId)
    if streamReadBool(streamId) then
        spec.fillTypeIndex = streamReadUIntN(streamId, FillTypeManager.SEND_NUM_BITS)
    end
    spec.fillLevel = streamReadFloat32(streamId)
    spec.capacity = streamReadFloat32(streamId)

    updateVisuals(self)
    self:raiseActive()
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        streamWriteFloat32(streamId, spec.fillLevel or 0)
        if streamWriteBool(streamId, spec.isPouring == true) then
            streamWriteFloat32(streamId, spec.pourLevel or 0)
            streamWriteFloat32(streamId, spec.pourCapacity or 0)
        end
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end

    if streamReadBool(streamId) then
        local spec = getSpec(self)
        spec.fillLevel = streamReadFloat32(streamId)
        spec.isPouring = streamReadBool(streamId)
        if spec.isPouring then
            spec.pourLevel = streamReadFloat32(streamId)
            spec.pourCapacity = streamReadFloat32(streamId)
        end
    end

    -- Remote clients learn about the pour here, so the sound follows the
    -- streamed state even when this tool is not active on their machine.
    updatePourSound(self)
    local spec = getSpec(self)
    if spec.isPouring or (spec.pourAnimation ~= nil and spec.pourAnimation.progress > 0) then
        self:raiseActive()
    end
end

-- ==========================================================
--                      HOLDER AND HOLDING
-- ==========================================================

function M:onCarryingPlayerChanged(player, lastPlayer)
    local spec = getSpec(self)

    if player == nil then
        resetPourAnimation(self)
    end

    if player ~= nil and g_localPlayer ~= nil and player == g_localPlayer and not spec.isReleased then
        -- Equip on the next update: the holder change is still in progress.
        spec.equipPending = true
        self:raiseActive()
    end

    if self.isServer and player == nil and lastPlayer ~= nil and not spec.isReleased then
        ADS_Canisters.onProxyLostServer(self)
        spec.deleteRequested = true
        self:raiseActive()
    end
end

function M:onHeldEnd()
    local spec = getSpec(self)
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionTargetTimer = 0
    resetPourAnimation(self)

    if isLocalOwner(self) then
        ADS_Canisters.requestPourStop(self)
        ADS_Canisters.cancelInstall(self, true)
    end

    -- Switching to another tool, putting the canister away or entering a
    -- vehicle sets it down, since a firm grip is the only way this proxy may
    -- exist. The pose is taken now (still the on-foot view); the request runs
    -- on the next update because this callback fires inside the game's own
    -- hand tool loops.
    if isLocalOwner(self) and not spec.isReleased and not spec.releaseRequested
        and spec.deferredReleasePose == nil then
        local x, y, z, rotY = ADS_Canisters.getReleasePose(self:getCarryingPlayer(), spec.vehicle)
        spec.deferredReleasePose = { x, y, z, rotY }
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

    local _, eventId = self:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL_SECONDARY,
        self,
        M.onPutDownAction,
        false,
        true,
        false,
        true,
        nil
    )

    spec.putDownActionEventId = eventId
    if eventId ~= nil then
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(eventId, ADS_Canisters.getPutDownText(self))
        g_inputBinding:setActionEventActive(eventId, true)
    end

    -- Any held item (canister or part) can be destroyed.
    local _, destroyEventId = self:addActionEvent(
        InputAction.ADS_ITEM_DESTROY,
        self,
        M.onDestroyAction,
        false,
        true,
        false,
        true,
        nil
    )
    if destroyEventId ~= nil then
        g_inputBinding:setActionEventTextPriority(destroyEventId, GS_PRIO_LOW)
        g_inputBinding:setActionEventText(destroyEventId, g_i18n:getText("ads_item_destroy"))
        g_inputBinding:setActionEventActive(destroyEventId, true)
    end

    -- A tool proxy's primary action is registered by adsHandTools.
    if spec.isToolProxy then
        return
    end

    if not spec.canPour then
        -- A carried part (battery, air filter) installs into the vehicle under
        -- the crosshair with the primary action.
        local _, installEventId = self:addActionEvent(
            InputAction.ACTIVATE_HANDTOOL,
            self,
            M.onInstallAction,
            false,
            true,
            false,
            false,
            nil
        )

        spec.installActionEventId = installEventId
        if installEventId ~= nil then
            g_inputBinding:setActionEventTextPriority(installEventId, GS_PRIO_VERY_HIGH)
            g_inputBinding:setActionEventText(installEventId, g_i18n:getText("ads_part_install_action"))
            g_inputBinding:setActionEventActive(installEventId, false)
        end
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

function M:onPutDownAction(actionName, inputValue)
    ADS_Canisters.requestPourStop(self)
    ADS_Canisters.requestRelease(self)
end

function M:onPourAction(actionName, inputValue)
    if inputValue > 0 then
        ADS_Canisters.requestPourStart(self)
    else
        ADS_Canisters.requestPourStop(self)
    end
end

function M:onInstallAction(actionName, inputValue)
    if inputValue > 0 then
        ADS_Canisters.requestInstall(self)
    end
end

function M:onDestroyAction(actionName, inputValue)
    ADS_Canisters.requestDestroy(self)
end

-- ==========================================================
--                     UPDATE AND DRAW
-- ==========================================================

function M:onUpdate(dt)
    local spec = getSpec(self)

    if spec.pendingVehicleId ~= nil then
        local vehicle = NetworkUtil.getObject(spec.pendingVehicleId)
        if vehicle ~= nil then
            spec.vehicle = vehicle
            spec.pendingVehicleId = nil
            if not spec.isReleased then
                ADS_Canisters.applyParkLocal(vehicle, true)
            end
            updateVisuals(self)
        else
            self:raiseActive()
        end
    end

    if spec.deferredReleasePose ~= nil then
        local pose = spec.deferredReleasePose
        spec.deferredReleasePose = nil
        if isLocalOwner(self) and not spec.isReleased then
            ADS_Canisters.requestRelease(self, pose[1] ~= nil and pose or nil)
        end
    end

    if isLocalOwner(self) and not spec.isToolProxy then
        ADS_Canisters.updatePourClient(self)
        updatePrimaryActionTarget(self, dt)
        ADS_Canisters.updateInstallClient(self, dt)
    end

    updatePourSound(self)
    if spec.isPouring then
        -- Keep the looped pour sample maintained every frame while it runs.
        self:raiseActive()
    end

    if spec.equipPending then
        local player = self:getCarryingPlayer()
        if player == nil or player ~= g_localPlayer or spec.isReleased then
            spec.equipPending = false
        elseif self:getIsSynchronized() then
            spec.equipPending = false
            if player.currentHandTool ~= self then
                player:setCurrentHandTool(self)
            end
        else
            self:raiseActive()
        end
    end

    if self.isServer then
        ADS_Canisters.updatePourServer(self, dt)

        if spec.vehicle ~= nil and spec.vehicle.isDeleted and not spec.isReleased then
            -- The canister vanished (sold or removed): nothing to put back.
            spec.isReleased = true
            spec.deleteRequested = true
        end

        if spec.deleteRequested and not self.isDeleted then
            spec.deleteRequested = false
            ADS_Canisters.deleteProxyDeferred(self)
        end
    end

    updatePourAnimation(self, dt)
end

function M:onDraw()
    local spec = getSpec(self)
    -- A tool proxy's hint line is drawn by adsHandTools.
    if spec.isToolProxy or not self:getIsHeld() or not isLocalOwner(self) or g_currentMission == nil
        or g_currentMission.addExtraPrintText == nil then
        return
    end

    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon, ADS_Hud.COLOR_HINT_WARNING)
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            g_i18n:getText(spec.canPour and "ads_canister_pour" or "ads_part_install_action"))
    end

    if not spec.canPour then
        -- A carried part (battery, air filter): the state of the parked part.
        if ADS_ConsumablePack ~= nil then
            for _, line in ipairs(ADS_ConsumablePack.getInfoLines(spec.vehicle)) do
                g_currentMission:addExtraPrintText(string.format("%s: %s", line.title, line.value))
            end
        end
        return
    end

    local fillType = spec.fillTypeIndex ~= nil and g_fillTypeManager:getFillTypeByIndex(spec.fillTypeIndex) or nil
    local title = fillType ~= nil and fillType.title or "?"
    g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_canister_hud_level"), title, spec.fillLevel or 0, spec.capacity or 0))
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerFunctions(handToolType)
    SpecializationUtil.registerFunction(handToolType, "setCanisterVehicle", M.setCanisterVehicle)
    SpecializationUtil.registerFunction(handToolType, "getCanisterVehicle", M.getCanisterVehicle)
end

function M.registerEventListeners(handToolType)
    SpecializationUtil.registerEventListener(handToolType, "onLoad", M)
    SpecializationUtil.registerEventListener(handToolType, "onDelete", M)
    SpecializationUtil.registerEventListener(handToolType, "onUpdate", M)
    SpecializationUtil.registerEventListener(handToolType, "onDraw", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onCarryingPlayerChanged", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handToolType, "onRegisterActionEvents", M)
end

-- ==========================================================
--  ADS_DrainPanHandTool: the portable drain pan in a firm grip.
--  Taken and put down like a canister (adsCanisterHandTool parks the pan
--  vehicle and keeps its fill); this specialization pours the collected
--  waste into an empty or waste drum. The transfer, its rules (oil drum,
--  mixed fluids) and the request protocol are the drain cart gun's
--  (ADS_OilDrainCart, WASTE TRANSFER): the server owns the pour, the owner
--  client only holds the button while aiming at a drum.
--  Client visuals: the held pan's own body (with its label and stream
--  outlet) and fluid surface are copied under panGrip; the fluid copy
--  follows the parked pan's fill animation and colour on a timer. While the
--  server reports a pour the pan rises, tilts around its handle, then pours
--  straight down from the spout (shared POUR STREAM of adsCanisterHandTool).
--  Pose, tilt and stream values: ADS_Config HAND_TOOLS.DRAIN_PAN. The spout
--  stands above the drum's open bung (ADS_DrumBung).
--  Nothing here is saved; only the transient pour state is streamed.
-- ==========================================================

ADS_DrainPanHandTool = ADS_DrainPanHandTool or {}
local M = ADS_DrainPanHandTool

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsDrainPanHandTool"
local CANISTER_SPEC_NAME = "spec_" .. g_currentModName .. ".adsCanisterHandTool"
local STREAM_OUTLET_NAME = "drainPan_streamOutlet"
local POUR_SOUND_IDS = { motorOil = "tool.canister.pourOil", coolant = "tool.canister.pourCoolant" }
local POUR_LOOP_ACTIVE = { active = true, loops = 0 }
local POUR_LOOP_STOP = { active = false }

local function config()
    return ADS_Config.HAND_TOOLS.DRAIN_PAN
end

--- The pour state of a drain pan proxy, or nil for any other hand tool.
function M.getSpec(handTool)
    return handTool ~= nil and not handTool.isDeleted and handTool[SPEC_NAME] or nil
end

--- The parked pan vehicle behind the proxy.
function M.getPan(handTool)
    local spec = handTool ~= nil and handTool[CANISTER_SPEC_NAME] or nil
    local pan = spec ~= nil and spec.vehicle or nil
    if pan == nil or pan.isDeleted or not ADS_DrainPan.isPan(pan) then return nil end
    return pan
end

local function isLocalOwner(handTool)
    local player = handTool:getCarryingPlayer()
    return player ~= nil and g_localPlayer ~= nil and player == g_localPlayer
end

-- Stream colour by the pan's contents: used oil pours like oil, mixed fluids like coolant.
local function getContentKey(pan)
    if pan == nil then return nil end
    local fillType = ADS_OilDrainCart.getWasteFluid(pan)
    return ADS_OilDrainCart.getWasteVisualKey(fillType)
end

-- ----------------------------------------------------------
--                     HELD VISUALS (CLIENT)
-- ----------------------------------------------------------

local function deleteVisuals(spec)
    if spec.stream ~= nil then
        adsCanisterHandTool.deletePourStream(spec.stream)
        spec.stream = nil
    end
    if spec.visualRoot ~= nil and entityExists(spec.visualRoot) then
        delete(spec.visualRoot)
    end
    spec.visualRoot, spec.fluidSource, spec.fluidCopy = nil, nil, nil
end

local function copyFluidState(spec)
    local source, copy = spec.fluidSource, spec.fluidCopy
    if source == nil or copy == nil or not entityExists(source) then return end
    setTranslation(copy, getTranslation(source))
    setScale(copy, getScale(source))
    setVisibility(copy, getVisibility(source))
    local material = getMaterial(source, 0)
    if getMaterial(copy, 0) ~= material then setMaterial(copy, material, 0) end
end

local function buildVisuals(self, spec)
    local pan = M.getPan(self)
    if spec.visualRoot ~= nil or pan == nil or spec.gripNode == nil or pan.i3dMappings == nil
        or pan.i3dMappings.visual == nil then
        return
    end
    local body = I3DUtil.indexToObject(pan.components, "visual", pan.i3dMappings)
    if body == nil or body == 0 then return end

    local pose = config()
    local root = createTransformGroup("heldDrainPan")
    link(spec.gripNode, root)
    setTranslation(root, pose.OFFSET[1], pose.OFFSET[2], pose.OFFSET[3])
    setRotation(root, math.rad(pose.ROTATION[1]), math.rad(pose.ROTATION[2]), math.rad(pose.ROTATION[3]))

    local bodyCopy = clone(body, false, false, false)
    link(root, bodyCopy)
    setTranslation(bodyCopy, 0, 0, 0)
    setRotation(bodyCopy, 0, 0, 0)
    setVisibility(bodyCopy, true)
    if getHasShaderParameter ~= nil and getHasShaderParameter(body, "colorScale", 0)
        and getHasShaderParameter(bodyCopy, "colorScale", 0) then
        local r, g, b, a = getShaderParameter(body, "colorScale", 0)
        setShaderParameter(bodyCopy, "colorScale", r, g, b, a, false, 0)
    end

    local fluid = pan.i3dMappings.fluidSurface ~= nil
        and I3DUtil.indexToObject(pan.components, "fluidSurface", pan.i3dMappings) or nil
    if fluid ~= nil and fluid ~= 0 then
        local fluidCopy = clone(fluid, false, false, false)
        link(root, fluidCopy)
        spec.fluidSource, spec.fluidCopy = fluid, fluidCopy
        copyFluidState(spec)
    end

    spec.visualRoot = root
    local spout = getChild(bodyCopy, STREAM_OUTLET_NAME)
    if spout ~= nil and spout ~= 0 then
        spec.stream = adsCanisterHandTool.createPourStream(spout)
    end
end

-- ----------------------------------------------------------
--                    TILT, STREAM AND SOUND
-- ----------------------------------------------------------

local function applyPourPose(spec, pose, progress)
    local lift = math.min(progress / pose.LIFT_PHASE, 1)
    local tilt = math.max((progress - pose.LIFT_PHASE) / (1 - pose.LIFT_PHASE), 0)
    lift = lift * lift * (3 - 2 * lift)
    tilt = tilt * tilt * (3 - 2 * tilt)
    local offset = pose.LIFT_OFFSET
    setTranslation(spec.pivotNode, spec.pivotX + offset[1] * lift, spec.pivotY + offset[2] * lift,
        spec.pivotZ + offset[3] * lift)
    setRotation(spec.pivotNode, spec.pivotRx + math.rad(pose.TILT_DEGREES) * tilt, spec.pivotRy, spec.pivotRz)
end

local function resetPourPose(spec)
    spec.poseProgress = 0
    spec.bungPallet, spec.bungSocket = nil, nil
    if spec.pivotNode ~= nil then applyPourPose(spec, config(), 0) end
    adsCanisterHandTool.resetPourStream(spec.stream)
end

-- Per frame only while the pose changes or the stream is visible.
local function updatePourPose(self, spec, dt)
    if spec.pivotNode == nil then return end
    local pose, bung = config(), ADS_Config.HAND_TOOLS.DRUM_BUNG
    local target = (spec.isPouring and self:getIsHeld()) and 1 or 0
    local progress = spec.poseProgress
    local socket = spec.stream ~= nil and ADS_DrumBung ~= nil and ADS_DrumBung.updateTool(self, spec, progress) or nil
    -- Over a drum the pose also follows the player and the camera.
    if progress ~= target or (socket ~= nil and progress > 0) then
        local duration = target > progress and pose.POUR_POSE_DURATION_MS or pose.RETURN_DURATION_MS
        local step = math.max(dt, 0) / math.max(duration, 1)
        progress = target > progress and math.min(progress + step, 1) or math.max(progress - step, 0)
        spec.poseProgress = progress
        applyPourPose(spec, pose, socket == nil and progress or 0)
        if socket ~= nil then
            ADS_DrumBung.blendPose(self, socket, spec.pivotNode, spec.stream.spout, bung.PAN, progress)
        end
        self:raiseActive()
    end

    local isFlowing = target == 1 and progress >= pose.STREAM_START_PROGRESS
    local key = spec.pourConsumableKey or getContentKey(M.getPan(self))
    -- With no horizontal launch speed the shared stream falls straight from the lip.
    local depth = socket ~= nil and bung.PAN.HEIGHT + bung.STREAM_DEPTH or nil
    if adsCanisterHandTool.updatePourStream(spec.stream, isFlowing and (socket == nil or progress >= 1), key,
        pose.STREAM_RADIUS, 0, dt, nil, depth) then
        self:raiseActive()
    end
end

local function updatePourSound(self, spec)
    if ADS_Audio == nil or ADS_Audio.updateLoop == nil then return end
    local soundId = spec.isPouring and POUR_SOUND_IDS[spec.pourConsumableKey or ""] or nil
    if soundId == spec.pourSoundId then
        if soundId ~= nil then ADS_Audio.updateLoop(self, soundId, POUR_LOOP_ACTIVE) end
        return
    end
    if spec.pourSoundId ~= nil then ADS_Audio.updateLoop(self, spec.pourSoundId, POUR_LOOP_STOP) end
    spec.pourSoundId = soundId
    if soundId ~= nil then ADS_Audio.updateLoop(self, soundId, POUR_LOOP_ACTIVE) end
end

-- ==========================================================
--                    LIFECYCLE CALLBACKS
-- ==========================================================

function M:onLoad()
    local spec = self[SPEC_NAME]
    spec.dirtyFlag = self:getNextDirtyFlag()
    -- Server-owned transfer state, streamed to every client (ADS_OilDrainCart).
    spec.isPouring = false
    spec.pourConsumableKey = nil
    spec.pourLevel, spec.pourCapacity = 0, 0
    spec.wastePump = nil
    -- Owner-client request state while the pour button is held.
    spec.wastePumpRequest, spec.pourRequested, spec.wasteAimAt = nil, false, 0
    spec.actionHintText, spec.actionNoticeText = nil, nil
    spec.poseProgress = 0
    spec.fluidTimer = 0
    spec.pourSoundId = nil

    if not self.isClient then return end
    spec.pivotNode = I3DUtil.indexToObject(self.components, "panPivot", self.i3dMappings)
    spec.gripNode = I3DUtil.indexToObject(self.components, "panGrip", self.i3dMappings)
    if spec.pivotNode ~= nil then
        spec.pivotX, spec.pivotY, spec.pivotZ = getTranslation(spec.pivotNode)
        spec.pivotRx, spec.pivotRy, spec.pivotRz = getRotation(spec.pivotNode)
    end
    if ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
        self.adsAudioToolKind = "canister"
        ADS_Audio.loadToolSamples(self)
    end
end

function M:onDelete()
    local spec = self[SPEC_NAME]
    if spec == nil then return end
    if self.isServer and spec.wastePump ~= nil then ADS_OilDrainCart.stopPumpServer(self) end
    spec.isPouring = false
    if self.isClient then
        updatePourSound(self, spec)
        deleteVisuals(spec)
        if ADS_Audio ~= nil and ADS_Audio.releaseToolSamples ~= nil then ADS_Audio.releaseToolSamples(self) end
    end
end

function M:onHeldStart()
    local spec = self[SPEC_NAME]
    spec.wasteAimAt = 0
    self:raiseActive()
end

function M:onHeldEnd()
    local spec = self[SPEC_NAME]
    spec.actionHintText, spec.actionNoticeText = nil, nil
    if spec.wastePumpRequest ~= nil then ADS_OilDrainCart.requestPumpStop(self) end
    if self.isServer and spec.wastePump ~= nil then ADS_OilDrainCart.stopPumpServer(self) end
    if self.isClient then resetPourPose(spec) end
end

-- ==========================================================
--                  NETWORK SYNCHRONIZATION
-- ==========================================================

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC_NAME]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        if streamWriteBool(streamId, spec.isPouring == true) then
            streamWriteBool(streamId, spec.pourConsumableKey == "coolant")
            streamWriteFloat32(streamId, spec.pourLevel or 0)
            streamWriteFloat32(streamId, spec.pourCapacity or 0)
            ADS_DrumBung.writeTarget(streamId, spec)
        end
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    local spec = self[SPEC_NAME]
    if streamReadBool(streamId) then
        spec.isPouring = streamReadBool(streamId)
        if spec.isPouring then
            spec.pourConsumableKey = streamReadBool(streamId) and "coolant" or "motorOil"
            spec.pourLevel = streamReadFloat32(streamId)
            spec.pourCapacity = streamReadFloat32(streamId)
            ADS_DrumBung.readTarget(streamId, spec)
        else
            spec.pourConsumableKey = nil
        end
        -- Remote clients follow the tilt, stream and sound from the streamed state.
        self:raiseActive()
    end
end

-- ==========================================================
--                       INPUT HANDLING
-- ==========================================================

function M:onRegisterActionEvents()
    if not self:getIsActiveForInput(true) then return end
    local _, eventId = self:addActionEvent(InputAction.ACTIVATE_HANDTOOL, self, M.onPourAction,
        true, true, false, true, nil)
    if eventId ~= nil then
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(eventId, g_i18n:getText("ads_drain_pan_pour"))
        g_inputBinding:setActionEventActive(eventId, true)
    end
end

function M:onPourAction(actionName, inputValue)
    local pan = M.getPan(self)
    if inputValue > 0 and pan ~= nil then
        ADS_OilDrainCart.requestPumpStart(self, pan)
    else
        ADS_OilDrainCart.requestPumpStop(self)
    end
end

-- ==========================================================
--                     UPDATE AND DRAW
-- ==========================================================

function M:onUpdate(dt)
    local spec = self[SPEC_NAME]
    local pan = M.getPan(self)

    if self.isServer and spec.wastePump ~= nil then
        ADS_OilDrainCart.updatePumpServer(self, dt)
    end
    if pan ~= nil and isLocalOwner(self) and self:getIsHeld() then
        -- Aim refresh and request renewal run on the cart gun's timers.
        ADS_OilDrainCart.updatePumpClient(self, pan)
    end

    if self.isClient then
        if spec.visualRoot == nil then
            buildVisuals(self, spec)
            if spec.visualRoot == nil then self:raiseActive() end
        end
        spec.fluidTimer = spec.fluidTimer - dt
        if spec.fluidTimer <= 0 then
            spec.fluidTimer = config().FLUID_REFRESH_MS
            copyFluidState(spec)
        end
        updatePourPose(self, spec, dt)
        updatePourSound(self, spec)
    end
    if spec.isPouring then
        -- Keep the looped pour sample and the fluid copy updating while it runs.
        self:raiseActive()
    end
end

function M:onDraw()
    if not self:getIsHeld() or not isLocalOwner(self) or g_currentMission == nil then return end
    local spec = self[SPEC_NAME]
    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionNoticeText, nil, ADS_Hud.COLOR_HINT_WARNING)
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionHintText, nil, InputAction.ACTIVATE_HANDTOOL,
            g_i18n:getText("ads_drain_pan_pour"), true)
    end

    local pan = M.getPan(self)
    if pan == nil or g_currentMission.addExtraPrintText == nil then return end
    local fillTypeIndex, liters, capacity = ADS_OilDrainCart.getWasteFluid(pan)
    if liters < 0.01 then
        g_currentMission:addExtraPrintText(g_i18n:getText("ads_waste_pump_empty"))
        return
    end
    local fillType = g_fillTypeManager:getFillTypeByIndex(fillTypeIndex)
    g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_canister_hud_level"),
        fillType ~= nil and fillType.title or "?", ADS_Units.number(liters, "l", 1), ADS_Units.number(capacity, "l", 0),
        ADS_Units.label("l", g_i18n:getText("unit_literShort"))))
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent()
    return true
end

function M.registerEventListeners(handToolType)
    for _, name in ipairs({ "onLoad", "onDelete", "onHeldStart", "onHeldEnd", "onUpdate", "onDraw",
        "onRegisterActionEvents", "onWriteUpdateStream", "onReadUpdateStream" }) do
        SpecializationUtil.registerEventListener(handToolType, name, M)
    end
end

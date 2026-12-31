ADS_OilGunHandTool = ADS_OilGunHandTool or {}

local M = ADS_OilGunHandTool

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

-- Dispensing gun of the oil dispenser trolley. The vanilla "tethered" and
-- "storable" specializations keep it on the trolley's hose; this one adds
-- pouring the drum's fluid into ADS vehicles (hold to pour, secondary click to latch,
-- primary click to stop). Only the operator hears the latch click.
-- Flow is replicated for observers. The rules and
-- the server transfer live in ADS_OilBarrels (ADS_OilDispenser.lua).
-- An active vehicle pour refreshes its update stream on join, even at
-- a constant level during overflow.
-- Clients smoothly lower the nozzle into a pour pose and add a small pump
-- pulse while the server reports a pour. The pose is visual only: the trolley,
-- fluid transfer, saved state and network protocol are unchanged.
-- Once the nozzle is lowered, liquid leaves pourSpout along the nozzle in a
-- short arc and falls down: the stream shared with the canisters
-- (adsCanisterHandTool, POUR STREAM).
-- Pouring into a drum, the nozzle reaches into its open bung instead and no
-- stream is visible (ADS_DrumBung). The waste wand does the same.
-- While held, a client-only rubber hose follows the pump outlet and the
-- animated gun inlet through ADS_Cables. Carts with a stowed hose mesh show
-- that mesh again when the gun is returned; the oil dispenser has none, so
-- its hose keeps linking the pump to the docked gun (OIL_GUN_HOSE.SHOW_DOCKED).
-- Automatic take-up keeps a shallow arc; the fitting nodes define its exits.
-- Daily reels match the parked hose's color and pay out over the top of the drum.
-- Configurable stations can set the short straight lead at their hose guides.
-- The LCD on the gun counts the litres poured while the gun is held (the
-- trolley's pump box display shows the drum's remaining litres, ADS_OilBarrels
-- LITRE METER); the trigger, stream and sound follow the selected flow. In
-- first person the gun is turned so its LCD faces the camera (OIL_METER.HOLD_*).
-- The dispenser's held hose is gated by HAND_TOOLS.OIL_GUN_HOSE.ENABLED.
-- The drain cart uses the same tool and effects. Its pump moves waste into
-- individual drums (ADS_OilDrainCart).
-- The WO-8 wand shares the waste tool effects and follows its station outlet.
-- Unequipped tethered guns return automatically to their holder on the server
-- after HAND_TOOLS.OIL_GUN_RETURN_UNHELD_MS and cannot be dropped.

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsOilGunHandTool"
local WO8_WAND_TYPE = g_currentModName .. ".adsWasteOilGeneratorWand"

-- One looped pour sound per fluid family, shared with the canisters.
local POUR_SOUND_IDS = {
    motorOil = "tool.canister.pourOil",
    transmissionHydraulicOil = "tool.canister.pourOil",
    hydraulicOil = "tool.canister.pourOil",
    gearOil = "tool.canister.pourOil",
    coolant = "tool.canister.pourCoolant",
    diesel = "tool.canister.pourCoolant"
}

-- Dispenser pump loop of the trolley, played under the fluid sound while the
-- gun pours (canisters pour by hand and have no pump).
local PUMP_SOUND_ID = "tool.oilDispenser.pump"
local PUMP_PITCH_PER_FLOW = 0.2
local PUMP_GAIN_PER_FLOW = 0.3
local FLUID_PITCH_PER_FLOW = 0.12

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

local function getCarryCart(handTool)
    if ADS_PushCart ~= nil then
        return ADS_PushCart.getGunCarrier(handTool)
    end
    return nil
end

local function isLocalOwner(handTool)
    local player = handTool:getCarryingPlayer()
    return player ~= nil and g_localPlayer ~= nil and player == g_localPlayer
end

function M.deferUnheldReturn(handTool, delayMs)
    local spec = handTool ~= nil and getSpec(handTool) or nil
    if spec == nil then
        return
    end
    spec.tetheredReturnMs = -(delayMs or 0)
    if handTool.raiseActive ~= nil then
        handTool:raiseActive()
    end
end

local function updateUnheldReturnServer(handTool, spec, dt)
    if not handTool.isServer or handTool.isDeleted then
        return
    end
    local tethered = handTool.spec_tethered
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    if holder ~= nil and holder:getHandTool() == nil
        and handTool.getIsHeld ~= nil and not handTool:getIsHeld()
        and handTool.setHolder ~= nil
        and (holder.getCanPickupHandTool == nil or holder:getCanPickupHandTool(handTool)) then
        spec.tetheredReturnMs = (spec.tetheredReturnMs or 0) + (dt or 0)
        local delay = ADS_Config ~= nil and ADS_Config.HAND_TOOLS ~= nil
            and ADS_Config.HAND_TOOLS.OIL_GUN_RETURN_UNHELD_MS or 300
        if spec.tetheredReturnMs >= delay then
            spec.tetheredReturnMs = 0
            handTool:setHolder(holder)
        else
            handTool:raiseActive()
        end
    else
        spec.tetheredReturnMs = 0
    end
end

-- ----------------------------------------------------------
--                       DELIVERY HOSE
-- ----------------------------------------------------------

-- Linear RGB from the Daily's finishes atlas. The hose material shares the
-- parked reel's clear detail texture, so colorScale matches its base color.
local DAILY_REEL_COLORS = {
    ADSSKIDGUN_MOTOROIL = { 0.02122, 0.02624, 0.02519 },
    ADSSKIDGUN_UTTO = { 0.34670, 0.02416, 0.01681 },
    ADSSKIDGUN_HYDRAULIC = { 0.43966, 0.46778, 0.50289 },
    ADSSKIDGUN_COOLANT = { 0.03190, 0.19462, 0.43966 },
    ADSSKIDGUN_DIESEL = { 0.05286, 0.25016, 0.07227 }
}

local function setHoseVisibility(node, visible)
    if node ~= nil and node ~= 0 and entityExists(node) then
        setVisibility(node, visible)
    end
end

local function deleteHose(handTool)
    local spec = getSpec(handTool)
    if spec.hose ~= nil then
        ADS_Cables.deleteCable(spec.hose)
        spec.hose = nil
    end
    setHoseVisibility(spec.stowedHose, true)
    setHoseVisibility(spec.stowedHoseUpper, true)
    spec.stowedHose, spec.stowedHoseUpper = nil, nil
end

local function updateHose(handTool, trolley, startNode, stowedHose, stowedHoseUpper)
    local spec = getSpec(handTool)
    local isCart = trolley ~= nil
    if not isCart and not spec.isGeneratorWand and ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.ENABLED ~= true then
        deleteHose(handTool)
        return
    end
    if not handTool.isClient or spec.hoseEndNode == nil or ADS_Utils.isHeadlessServer() then
        return
    end

    local isSkid, skidDiesel = false, false
    local hoseLeadLength
    if spec.isGeneratorWand and ADS_WasteOilRefill ~= nil then
        local state
        trolley, state = ADS_WasteOilRefill.getWandSupply(handTool)
        startNode = state ~= nil and state.hoseNode or nil
    elseif not isCart then
        trolley = ADS_OilBarrels.getGunTrolley(handTool)
        local dispenser = trolley ~= nil and trolley[ADS_OilBarrels.DISPENSER_SPEC] or nil
        startNode = dispenser ~= nil and dispenser.hoseNode or nil
        if trolley == nil and ADS_FieldServiceSkid ~= nil then
            local _
            trolley, startNode, _, skidDiesel, _, _, hoseLeadLength = ADS_FieldServiceSkid.getToolSupply(handTool)
            isSkid = trolley ~= nil
        end
    end
    local isHeld = handTool:getIsHeld()
    -- Dispenser gun hanging in its boot: no stowed mesh, so the hose stays.
    local isDocked = not isHeld and not isCart and not isSkid and not spec.isGeneratorWand and trolley ~= nil
        and ADS_Config.HAND_TOOLS.OIL_GUN_HOSE.SHOW_DOCKED == true
        and handTool:getCarryingPlayer() == nil
    if not isHeld and not isDocked then
        deleteHose(handTool)
        spec.hoseDocked = nil
        return
    end
    if spec.hoseDocked ~= isDocked then
        -- held <-> docked: rebuild, the take-up length differs
        deleteHose(handTool)
        spec.hoseDocked = isDocked
        spec.hoseAttempted = false
    end
    if isHeld then
        -- Remote idle guns also need an update until the replicated holder is
        -- available. The cable system itself follows both ends every frame.
        handTool:raiseActive()
    end
    if spec.hoseAttempted then
        return
    end
    if startNode == nil or startNode == 0 or not entityExists(startNode) then
        -- the holder / trolley may not be replicated yet: try again next frame
        handTool:raiseActive()
        return
    end
    setHoseVisibility(stowedHose, false)
    setHoseVisibility(stowedHoseUpper, false)
    spec.stowedHose, spec.stowedHoseUpper = stowedHose, stowedHoseUpper

    local endNode = spec.hoseEndNode
    local config = ADS_Config.HAND_TOOLS.OIL_GUN_HOSE
    local diameterScale, startLeadLength = config.DIAMETER_SCALE, nil
    local dailyColor
    if isSkid then
        if ADS_FieldServiceSkid.isDailyServiceStation ~= nil and ADS_FieldServiceSkid.isDailyServiceStation(trolley) then
            local holder = handTool.spec_tethered.attachedHolder
            dailyColor = DAILY_REEL_COLORS[holder.holderType]
        end
        local limits = ADS_Config.FIELD_SERVICE_SKID
        if dailyColor ~= nil then
            -- Only the first 11 cm at the reel are constrained to the tangent.
            diameterScale, startLeadLength = 1, 0.11
        elseif skidDiesel then
            diameterScale = diameterScale * limits.HOSE_DIAMETER_MULTIPLIER
            startLeadLength = hoseLeadLength
        else
            diameterScale = limits.ROLLER_HOSE_DIAMETER_SCALE
            startLeadLength = hoseLeadLength or limits.ROLLER_HOSE_START_LEAD
        end
    end
    spec.hoseAttempted = true -- a failed asset load must not be retried every frame
    spec.hose = ADS_Cables.createCable({
        kind = ADS_Cables.KIND.HOSE,
        retractable = true,
        startLeadLength = startLeadLength,
        diameterScale = diameterScale,
        color = dailyColor or config.COLOR,
        materialFilename = dailyColor ~= nil and "objects/cables/serviceHoseMaterial.i3d" or nil,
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
            if handTool.isDeleted or not (handTool:getIsHeld() or spec.hoseDocked) or not entityExists(endNode) then
                return nil
            end
            return getWorldTranslation(endNode)
        end
    })
end

-- ----------------------------------------------------------
--                    LITRE METER, TRIGGER
-- ----------------------------------------------------------

--- The gun is turned about its grip to show the LCD in first person.
--- The waste wand uses its authored aim pose.
local function getHoldPose(handTool)
    if getSpec(handTool).isWastePickup then return 0, 0, 0, 0, 0 end
    local player = handTool:getCarryingPlayer()
    local config = ADS_Config.HAND_TOOLS.OIL_METER
    if not handTool:getIsHeld() or player == nil or player ~= g_localPlayer
        or player.camera == nil or not player.camera.isFirstPerson then
        return 0, 0, 0, 0, 0
    end
    return math.rad(config.HOLD_PITCH_DEGREES), math.rad(config.HOLD_YAW_DEGREES), math.rad(config.HOLD_ROLL_DEGREES),
        -(config.HOLD_DROP_METERS or 0), -(config.HOLD_BACK_METERS or 0)
end

local function applyHoldPose(handTool)
    local animation = getSpec(handTool).pourAnimation
    if animation == nil or animation.progress > 0 or animation.suctionProgress > 0 then
        return -- the active animation already includes the hold pose
    end
    local px, py, pz, dy, dz = getHoldPose(handTool)
    if animation.holdX ~= px or animation.holdY ~= py or animation.holdZ ~= pz or animation.holdDy ~= dy then
        animation.holdX, animation.holdY, animation.holdZ, animation.holdDy = px, py, pz, dy
        setRotation(animation.node, animation.rx + px, animation.ry + py, animation.rz + pz)
        setTranslation(animation.node, animation.x, animation.y + dy, animation.z + dz)
    end
end

local function updateMeter(handTool, dt, cart)
    local spec = getSpec(handTool)
    if not handTool.isClient or ADS_Utils.isHeadlessServer() then
        return
    end
    local trolley = cart == nil and ADS_OilBarrels.getGunTrolley(handTool) or nil
    local _, drumLiters
    if cart ~= nil then
        _, drumLiters = ADS_OilDrainCart.getWasteFluid(cart)
    else
        _, drumLiters = ADS_OilBarrels.getGunFluid(handTool)
    end
    drumLiters = drumLiters or 0
    -- count from the drum level at the start of the pour; keep the last count
    if spec.isPouring then
        if not spec.meterPouring then
            spec.meterPouring = true
            spec.meterStart = drumLiters
        end
        spec.meterLiters = math.max((spec.meterStart or drumLiters) - drumLiters, 0)
    else
        spec.meterPouring = false
    end

    local held = handTool:getIsHeld()
    ADS_OilBarrels.showMeter(spec.meter, held and spec.meterLiters or nil)
    local dispenser = trolley ~= nil and trolley[ADS_OilBarrels.DISPENSER_SPEC] or nil
    if dispenser ~= nil and (held or spec.isPouring or dispenser.pumpOn) then
        dispenser.pumpOn = spec.isPouring == true
        ADS_OilBarrels.wakeDispenserDisplay(trolley)
    end

    local trigger = spec.trigger
    if trigger ~= nil then
        local config = ADS_Config.HAND_TOOLS.OIL_METER
        local pulled = spec.isPouring or (spec.pourRequested and isLocalOwner(handTool))
        local target = pulled and 1 or 0
        if pulled and cart == nil and not spec.isWastePickup then
            target = ADS_OilBarrels.getGunFlowFactor(handTool) / ADS_OilBarrels.getGunMaxFlowFactor()
        end
        local step = dt / math.max(config.TRIGGER_MS, 1)
        local progress = trigger.progress + math.clamp(target - trigger.progress, -step, step)
        if progress ~= trigger.progress then
            trigger.progress = progress
            setRotation(trigger.node, trigger.rx + math.rad(config.TRIGGER_DEGREES) * progress, trigger.ry, trigger.rz)
        end
    end
    applyHoldPose(handTool)
    if held or (trigger ~= nil and trigger.progress > 0) then
        handTool:raiseActive()
    end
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
    if animation == nil or (animation.progress == 0 and animation.suctionProgress == 0) then
        return
    end

    spec.bungPallet, spec.bungSocket = nil, nil
    animation.progress, animation.suctionProgress = 0, 0
    animation.pulsePhase = 0
    animation.holdX, animation.holdY, animation.holdZ, animation.holdDy = nil, nil, nil, nil -- applyHoldPose re-applies
    setRotation(animation.node, animation.rx, animation.ry, animation.rz)
    setTranslation(animation.node, animation.x, animation.y, animation.z)
end

local function stepPose(progress, active, step)
    if active then return math.min(progress + step, 1) end
    return math.max(progress - step, 0)
end

local function smoothPose(progress)
    return progress * progress * (3 - 2 * progress)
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
    if not spec.isPouring and animation.progress == 0 and animation.suctionProgress == 0 then
        return
    end

    local elapsed = math.max(dt or 0, 0)
    local taking = spec.isPouring and spec.wasteTaking == true
    local pouring = spec.isPouring and not taking
    if spec.isPouring then animation.suctionSocket = taking end
    local socketProgress = animation.suctionSocket and animation.suctionProgress or animation.progress
    local socket = ADS_DrumBung ~= nil and ADS_DrumBung.updateTool(handTool, spec, socketProgress) or nil
    local raiseDuration = socket ~= nil and ADS_Config.HAND_TOOLS.DRUM_BUNG.GUN_APPROACH_MS or animation.raiseDuration
    local pour = stepPose(animation.progress, pouring, elapsed / (pouring and raiseDuration or animation.returnDuration))
    local suction = stepPose(animation.suctionProgress, taking, elapsed / (taking and animation.raiseDuration or animation.returnDuration))
    if not spec.isPouring and pour == 0 and suction == 0 then
        resetPourAnimation(handTool)
        return
    end
    animation.progress, animation.suctionProgress = pour, suction
    if spec.isPouring then
        animation.pulsePhase = (animation.pulsePhase + elapsed * 0.001 * animation.frequency * 2 * math.pi)
            % (2 * math.pi)
    end

    -- Keep the returning pose after the server clears the direction bit.
    -- Freeze the pump pulse on stop and fade it with the pose.
    local blend, suctionBlend = smoothPose(pour), smoothPose(suction)
    local pulse = math.sin(animation.pulsePhase) * animation.pulse * math.max(blend, suctionBlend)
    local player = handTool:getCarryingPlayer()
    local firstPerson = player == g_localPlayer and player ~= nil
        and player.camera ~= nil and player.camera.isFirstPerson
    -- Camera-held tools can lift/reach; in third person keep the grip on the
    -- character's hand, with only the millimetre-scale pump movement.
    local lift = firstPerson and animation.lift * blend or 0
    local reach = firstPerson and (animation.reach * blend + animation.suctionReach * suctionBlend) or 0
    local holdX, holdY, holdZ, holdDy, holdDz = getHoldPose(handTool)
    animation.holdX, animation.holdY, animation.holdZ, animation.holdDy = nil, nil, nil, nil
    setRotation(animation.node, animation.rx + holdX + animation.workTilt * blend,
        animation.ry + holdY + animation.workYaw * blend, animation.rz + holdZ)
    setTranslation(animation.node, animation.x, animation.y + holdDy + lift, animation.z + holdDz + reach + pulse)
    if socket ~= nil and spec.pourStream ~= nil then
        ADS_DrumBung.blendPose(handTool, socket, animation.node, spec.pourStream.spout,
            ADS_DrumBung.getPose(socket, "GUN"), animation.suctionSocket and suction or pour)
    end
    if not spec.isPouring then
        -- A remote gun must finish returning even after its sound loop stops.
        handTool:raiseActive()
    end
end

-- Liquid leaves the nozzle once the pour pose is mostly reached and drains
-- away after the pour stops.
local function updatePourStream(handTool, dt)
    local spec = getSpec(handTool)
    if spec.pourStream == nil or spec.pourAnimation == nil then return end

    local config = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_EFFECT
    local key = spec.pourConsumableKey or spec.pourStream.activeKey
    local isFlowing = spec.isPouring and handTool:getIsHeld() and not spec.wasteTaking and spec.bungSocket == nil
        and spec.pourAnimation.progress >= config.STREAM_START_PROGRESS
    local flowFactor = isFlowing and ADS_OilBarrels.getGunFlowFactor(handTool) or nil
    if adsCanisterHandTool.updatePourStream(spec.pourStream, isFlowing, key, config.STREAM_RADIUS[key or ""],
        config.EXIT_SPEED, dt, nil, nil, nil, flowFactor) then
        handTool:raiseActive()
    end
end

-- Keeps one looped sample in sync with the streamed pour state.
local function syncPourLoop(handTool, spec, field, soundId, flowFactor, isPump)
    local previousId = spec[field]
    if previousId ~= nil and previousId ~= soundId then
        ADS_Audio.updateLoop(handTool, previousId, POUR_LOOP_STOP)
    end
    spec[field] = soundId
    if soundId == nil then
        return
    end
    if soundId == previousId and flowFactor == spec.pourSoundFlowFactor then
        ADS_Audio.updateLoop(handTool, soundId, POUR_LOOP_ACTIVE)
        return
    end

    local delta = flowFactor - 1
    ADS_Audio.updateLoop(handTool, soundId, {
        active = true,
        loops = 0,
        pitch = delta * (isPump and PUMP_PITCH_PER_FLOW or FLUID_PITCH_PER_FLOW),
        volumeScale = isPump and (1 + delta * PUMP_GAIN_PER_FLOW) or math.sqrt(flowFactor)
    })
end

local function updatePourSound(handTool)
    local spec = getSpec(handTool)
    if spec == nil or not handTool.isClient or ADS_Utils.isHeadlessServer()
        or ADS_Audio == nil or ADS_Audio.updateLoop == nil then
        return
    end

    -- The pump loop and the fluid loop are independent samples and play
    -- on top of each other for the whole pour.
    local flowFactor = spec.isPouring and ADS_OilBarrels.getGunFlowFactor(handTool) or 1
    syncPourLoop(handTool, spec, "pumpSoundId", spec.isPouring and PUMP_SOUND_ID or nil, flowFactor, true)
    syncPourLoop(handTool, spec, "pourSoundId",
        spec.isPouring and not spec.wasteTaking and POUR_SOUND_IDS[spec.pourConsumableKey or ""] or nil, flowFactor, false)
    spec.pourSoundFlowFactor = flowFactor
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
    local hasPresentation = self.isClient and not ADS_Utils.isHeadlessServer()
    spec.isWastePickup = self.i3dMappings ~= nil and self.i3dMappings.wasteWand ~= nil
    spec.isGeneratorWand = self.typeName == WO8_WAND_TYPE
    if spec.isWastePickup and hasPresentation then
        spec.wasteVisual = I3DUtil.indexToObject(self.components, "wasteWand", self.i3dMappings)
        setHoseVisibility(spec.wasteVisual, self:getIsHeld())
    end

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
    spec.tetheredReturnMs = 0

    spec.hose = nil
    spec.hoseAttempted = false
    spec.hoseEndNode = nil
    if hasPresentation and self.components ~= nil and self.i3dMappings ~= nil
        and self.i3dMappings.hoseEnd ~= nil then
        local node = I3DUtil.indexToObject(self.components, "hoseEnd", self.i3dMappings)
        if node ~= nil and node ~= 0 then
            spec.hoseEndNode = node
            -- a gun spawned in its boot builds the docked hose on its first update
            if self.raiseActive ~= nil then
                self:raiseActive()
            end
        end
    end
    spec.hoseDocked = nil

    spec.dirtyFlag = self:getNextDirtyFlag()

    -- LCD (shapes below "gunDisplay") and the trigger lever, clients only
    spec.meter, spec.trigger = nil, nil
    spec.meterLiters, spec.meterPouring, spec.meterStart = 0, false, nil
    if hasPresentation and self.components ~= nil and self.i3dMappings ~= nil then
        if self.i3dMappings.gunDisplay ~= nil then
            spec.meter = ADS_OilBarrels.collectMeter(I3DUtil.indexToObject(self.components, "gunDisplay", self.i3dMappings))
        end
        if self.i3dMappings.trigger ~= nil then
            local node = I3DUtil.indexToObject(self.components, "trigger", self.i3dMappings)
            if node ~= nil and node ~= 0 then
                local rx, ry, rz = getRotation(node)
                spec.trigger = { node = node, rx = rx, ry = ry, rz = rz, progress = 0 }
            end
        end
    end

    spec.pourAnimation = nil
    if hasPresentation and self.components ~= nil and self.i3dMappings ~= nil
        and self.i3dMappings.pourPivot ~= nil then
        local node = I3DUtil.indexToObject(self.components, "pourPivot", self.i3dMappings)
        if node ~= nil and node ~= 0 then
            local config = ADS_Config.HAND_TOOLS.OIL_GUN_POUR_ANIMATION
            local rx, ry, rz = getRotation(node)
            local x, y, z = getTranslation(node)
            spec.pourAnimation = {
                node = node, rx = rx, ry = ry, rz = rz,
                x = x, y = y, z = z,
                progress = 0, suctionProgress = 0, pulsePhase = 0,
                raiseDuration = math.max(config.RAISE_DURATION_MS, 1),
                returnDuration = math.max(config.RETURN_DURATION_MS, 1),
                workTilt = math.rad(config.WORK_TILT_DEGREES),
                workYaw = math.rad(config.WORK_YAW_DEGREES),
                lift = config.LIFT_METERS, reach = config.REACH_METERS,
                suctionReach = spec.isWastePickup and config.WASTE_SUCTION_REACH_METERS or 0,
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

    if hasPresentation and ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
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
    if self.isServer then
        if spec.wastePump ~= nil then ADS_OilDrainCart.stopPumpServer(self)
        elseif not spec.isWastePickup then ADS_OilBarrels.stopGunPourServer(self, nil) end
    end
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
    local spec = getSpec(self)
    spec.hoseAttempted = false
    spec.tetheredReturnMs = 0
    if self.isClient then
        setHoseVisibility(spec.wasteVisual, true)
        if getCarryCart(self) == nil and not spec.isWastePickup then
            updateMeter(self, 0)
        end
        self:raiseActive()
    end
    -- Starts the owner's hint refresh loop (updateActionHint keeps it alive).
    if isLocalOwner(self) then
        spec.actionHintTimer, spec.wasteAimAt = 0, 0
        self:raiseActive()
    end
end

function M:onHeldEnd()
    -- Hung back on the trolley, snapped back by the hose, or the player entered a vehicle.
    local spec = getSpec(self)
    spec.actionHintText, spec.actionNoticeText = nil, nil
    spec.triggerLocked, spec.flowDisplayMs, spec.flowKey = false, nil, nil
    spec.tetheredReturnMs = 0
    setHoseVisibility(spec.wasteVisual, false)
    deleteHose(self)
    if self.isClient or self.isServer then
        -- LCD off on client; server ticks the auto-return timer if unheld in pocket.
        self:raiseActive()
    end
    resetPourAnimation(self)
    if spec.isWastePickup or getCarryCart(self) ~= nil or spec.wastePump ~= nil or spec.wastePumpRequest ~= nil then
        if spec.wastePumpRequest ~= nil then ADS_OilDrainCart.requestPumpStop(self) end
        if self.isServer then ADS_OilDrainCart.stopPumpServer(self) end
        return
    end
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
local CONSUMABLE_KEYS = { "motorOil", "transmissionHydraulicOil", "coolant", "hydraulicOil", "diesel", "gearOil" }
local CONSUMABLE_KEY_BITS = 3

local function getConsumableKeyIndex(key)
    for i, k in ipairs(CONSUMABLE_KEYS) do
        if k == key then
            return i
        end
    end
    return 0
end

-- HandTool:postWriteStream runs when a peer has loaded the tool. Keep the
-- initial stream unchanged and include the pour in the next regular update.
function M:onWriteStream(streamId, connection)
    local spec = getSpec(self)
    if spec.isPouring and spec.pourVehicle ~= nil and not connection:getIsServer() then
        spec.pourDisplayPending = true
    end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = getSpec(self)
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        if streamWriteBool(streamId, spec.isPouring == true) then
            if spec.isWastePickup then streamWriteBool(streamId, spec.wasteTaking == true) end
            streamWriteUIntN(streamId, getConsumableKeyIndex(spec.pourConsumableKey), CONSUMABLE_KEY_BITS)
            if not spec.isWastePickup then streamWriteUIntN(streamId, spec.flowStep or 0, 4) end
            streamWriteFloat32(streamId, spec.pourLevel or 0)
            streamWriteFloat32(streamId, spec.pourCapacity or 0)
            ADS_DrumBung.writeTarget(streamId, spec)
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
            spec.wasteTaking = spec.isWastePickup and streamReadBool(streamId) or nil
            spec.pourConsumableKey = CONSUMABLE_KEYS[streamReadUIntN(streamId, CONSUMABLE_KEY_BITS)]
            if not spec.isWastePickup then spec.flowStep = streamReadUIntN(streamId, 4) end
            spec.pourLevel = streamReadFloat32(streamId)
            spec.pourCapacity = streamReadFloat32(streamId)
            ADS_DrumBung.readTarget(streamId, spec)
        else
            spec.pourConsumableKey, spec.wasteTaking = nil, nil
        end
    end

    updatePourSound(self)
    local animation = spec.pourAnimation
    if spec.isPouring or (animation ~= nil and (animation.progress > 0 or animation.suctionProgress > 0)) then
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

    if InputAction.ADS_GUN_LOCK ~= nil and not spec.isWastePickup and getCarryCart(self) == nil then
        local _, lockId = self:addActionEvent(InputAction.ADS_GUN_LOCK, self, M.onLockAction, false, true, false, true)
        if lockId ~= nil then g_inputBinding:setActionEventTextVisibility(lockId, false) end
    end
    spec.pourActionEventId = pourEventId
    if pourEventId ~= nil then
        g_inputBinding:setActionEventTextPriority(pourEventId, GS_PRIO_VERY_HIGH)
        local key = (spec.isWastePickup or getCarryCart(self) ~= nil) and "ads_waste_pump_action" or "ads_canister_pour"
        if spec.isWastePickup then
            g_inputBinding:setActionEventTextVisibility(pourEventId, false)
            spec.wasteActionKey, spec.wasteActionVisible = nil, nil
        end
        g_inputBinding:setActionEventText(pourEventId, g_i18n:getText(key))
        g_inputBinding:setActionEventActive(pourEventId, true)
    end
end

function M:onLockAction(actionName, inputValue)
    local spec = getSpec(self)
    if inputValue > 0 and spec.pourRequested and not spec.triggerLocked then
        spec.triggerLocked = true
        if self.isClient and not ADS_Utils.isHeadlessServer() and isLocalOwner(self) then
            ADS_Audio.play(self, "tool.oilDispenser.triggerLock")
        end
    end
end

function M:onPourAction(actionName, inputValue)
    local cart = getCarryCart(self)
    if cart ~= nil or getSpec(self).isWastePickup then
        if inputValue > 0 then ADS_OilDrainCart.requestPumpStart(self, cart)
        else ADS_OilDrainCart.requestPumpStop(self) end
    elseif getSpec(self).triggerLocked then
        if inputValue > 0 then ADS_OilBarrels.requestGunPourStop(self) end
    elseif inputValue > 0 then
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
    local cart, startNode, stowedHose, stowedHoseUpper = getCarryCart(self)
    if isLocalOwner(self) then
        if cart ~= nil or spec.isWastePickup then
            ADS_OilDrainCart.updatePumpClient(self, cart)
            if spec.isWastePickup and spec.pourActionEventId ~= nil then
                local key = ADS_OilDrainCart.getPumpActionKey(self)
                local available = spec.actionHintText ~= nil
                if key ~= spec.wasteActionKey or available ~= spec.wasteActionVisible then
                    g_inputBinding:setActionEventText(spec.pourActionEventId, g_i18n:getText(key))
                    g_inputBinding:setActionEventTextVisibility(spec.pourActionEventId, available)
                    spec.wasteActionKey, spec.wasteActionVisible = key, available
                end
            end
        else
            ADS_OilBarrels.updateGunPourClient(self, dt)
            updateActionHint(self, dt)
        end
    end

    if self.isServer then
        if cart ~= nil or spec.isWastePickup or spec.wastePump ~= nil then ADS_OilDrainCart.updatePumpServer(self, dt)
        else ADS_OilBarrels.updateGunPourServer(self, dt) end
        updateUnheldReturnServer(self, spec, dt)
    end

    updatePourSound(self)
    updatePourAnimation(self, dt)
    updatePourStream(self, dt)
    updateHose(self, cart, startNode, stowedHose, stowedHoseUpper)
    updateMeter(self, dt, cart)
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

    local cart = getCarryCart(self)
    local spec = getSpec(self)
    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon, ADS_Hud.COLOR_HINT_WARNING)
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        local diesel
        if ADS_FieldServiceSkid ~= nil then
            local _, _, _, isDiesel = ADS_FieldServiceSkid.getToolSupply(self)
            diesel = isDiesel
        end
        local waste = cart ~= nil or spec.isWastePickup
        local key = waste and ADS_OilDrainCart.getPumpActionKey(self) or (diesel and "ads_skid_gun_refuel" or "ads_canister_pour")
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            g_i18n:getText(key), waste)
    end

    local fillTypeIndex, liters, capacity, source
    if spec.isWastePickup then
        local station, amount, maxAmount
        if spec.isGeneratorWand and ADS_WasteOilRefill ~= nil then
            station = ADS_WasteOilRefill.getWandSupply(self)
            if station ~= nil then amount, maxAmount = ADS_WasteOilRefill.getLiters(station), ADS_WasteOilRefill.getCapacity() end
        else
            local tank, _
            station, _, tank = ADS_FieldServiceSkid.getWasteToolSupply(self)
            if station ~= nil then _, amount, maxAmount = ADS_OilDrainCart.getWasteFluid(station, tank) end
        end
        if station ~= nil then
            g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_canister_hud_level"),
                self.typeDesc, ADS_Units.number(amount, "l", 1), ADS_Units.number(maxAmount, "l", 0),
                ADS_Units.label("l", g_i18n:getText("unit_literShort"))))
        end
        return
    elseif cart ~= nil then
        fillTypeIndex, liters, capacity = ADS_OilDrainCart.getWasteFluid(cart)
    else
        local _
        fillTypeIndex, liters, _, source, _, capacity = ADS_OilBarrels.getGunFluid(self)
    end
    if liters < 0.01 then
        if cart == nil then
            local isSkid = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isFluidStation(source)
            g_currentMission:addExtraPrintText(g_i18n:getText(isSkid and "ads_skid_gun_tank_empty" or "ads_oil_gun_no_barrel"))
        end
        return
    end

    local fillType = fillTypeIndex ~= nil and g_fillTypeManager:getFillTypeByIndex(fillTypeIndex) or nil
    local title = fillType ~= nil and fillType.title or "?"
    g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_canister_hud_level"), title,
        ADS_Units.number(liters, "l", 1), ADS_Units.number(capacity, "l", 0),
        ADS_Units.label("l", g_i18n:getText("unit_literShort"))))
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M:getCanBeDropped(superFunc)
    return false
end

function M:setHolder(superFunc, holder, noEventSend)
    -- The tethered drain gun belongs to its own dock when it is not carried.
    local spec = getSpec(self)
    if holder ~= nil and (getCarryCart(self) ~= nil or (spec ~= nil and spec.isWastePickup))
        and holder ~= self.spec_tethered.attachedHolder
        and holder.getHeldHandTool == nil then
        return
    end
    local result = adsHandTools.setTetheredToolHolder(self, superFunc, holder, noEventSend)
    local dock = self.spec_tethered ~= nil and self.spec_tethered.attachedHolder or nil
    if dock ~= nil and dock.getHandTool ~= nil then
        local dockedTool = dock:getHandTool()
        if self.isClient and dockedTool == self and self.raiseActive ~= nil then
            self:raiseActive()
        end
        if self.isServer and dockedTool == nil
            and self.getIsHeld ~= nil and not self:getIsHeld() and self.raiseActive ~= nil then
            self:raiseActive()
        end
        if self.isClient and ADS_FieldServiceSkid ~= nil then
            local _, _, _, _, stowedHose = ADS_FieldServiceSkid.getToolSupply(self)
            if stowedHose ~= nil then
                setHoseVisibility(stowedHose, dockedTool == self)
            end
        end
        if spec ~= nil and spec.isGeneratorWand and ADS_WasteOilRefill ~= nil then
            ADS_WasteOilRefill.updatePresentation(dock.parent)
        end
    end
    return result
end

function M.registerOverwrittenFunctions(handToolType)
    SpecializationUtil.registerOverwrittenFunction(handToolType, "getCanBeDropped", M.getCanBeDropped)
    SpecializationUtil.registerOverwrittenFunction(handToolType, "setHolder", M.setHolder)
end

function M.registerEventListeners(handToolType)
    SpecializationUtil.registerEventListener(handToolType, "onLoad", M)
    SpecializationUtil.registerEventListener(handToolType, "onDelete", M)
    SpecializationUtil.registerEventListener(handToolType, "onUpdate", M)
    SpecializationUtil.registerEventListener(handToolType, "onDraw", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onReadUpdateStream", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldStart", M)
    SpecializationUtil.registerEventListener(handToolType, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handToolType, "onRegisterActionEvents", M)
end

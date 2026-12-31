-- ==========================================================
--                        TRACTOR JACK
-- ==========================================================
-- Native hands move the lowered jack. The server anchors the chassis before
-- pumping and releases it once the jack is fully lowered.
-- The chassis carries world points for the anchor, pump and saddle adapter.
-- The pump stays visible while the handle returns and at full height, with a reason for each lockout.
-- An optional saddle adapter is fitted before anchoring and follows the saddle.
-- Both jacks share paint slot names but use different meshes and material indices.
-- Every client hears a pump stroke and the pressure release when a motion starts.

ADS_TractorJack = ADS_TractorJack or {}
local M = ADS_TractorJack
local SPEC = "spec_" .. g_currentModName .. ".adsTractorJack"
local SAVE_KEY = g_currentModName .. ".adsTractorJack"
local jackCount = 0

M.ACTION = {ANCHOR_OR_LOWER = 0, PUMP = 1, TOGGLE_ADAPTER = 2}

local function config()
    return ADS_Config.TRACTOR_JACK
end

local function getMappedNode(self, name)
    if self.i3dMappings[name] == nil then return nil end
    return I3DUtil.indexToObject(self.components, name, self.i3dMappings)
end

local function setLiftCollision(spec, active)
    for _, body in ipairs(spec.liftBodies) do
        local enabled = active and (body.node ~= spec.adapterNode or spec.adapterInstalled)
        if body.enabled ~= enabled then
            setCollisionFilter(body.node, enabled and body.group or 0, enabled and body.mask or 0)
            body.enabled = enabled
        end
    end
end

local function setAnchored(self, anchored)
    if not self.isServer then return end
    local spec = self[SPEC]
    if not anchored then setLiftCollision(spec, false) end
    local component = self.components[1]
    local inPhysics = self.isAddedToPhysics
    if inPhysics then self:removeFromPhysics() end
    setRigidBodyType(component.node, anchored and RigidBodyType.KINEMATIC or RigidBodyType.DYNAMIC)
    component.isKinematic = anchored
    component.isDynamic = not anchored
    if inPhysics then self:addToPhysics() end
    if anchored then setLiftCollision(spec, true) end
end

local function alignAdapter(spec)
    if spec.adapterInstalled then
        setTranslation(spec.adapterNode, getTranslation(spec.saddleNode))
    end
end

local function setAdapterInstalled(self, spec, installed)
    if spec.adapterNode == nil or spec.adapterInstalled == installed then return end
    spec.adapterInstalled = installed
    alignAdapter(spec)
    if spec.adapterVisual ~= nil and spec.adapterVisual ~= 0 and self.isClient and not ADS_Utils.isHeadlessServer() then
        setVisibility(spec.adapterVisual, installed)
    end
end

local function updatePose(self, spec, extension, handle)
    if spec.extension ~= extension then
        self:setAnimationTime("jackLift", extension, true)
        spec.extension = extension
        alignAdapter(spec)
    end
    if spec.handle ~= handle then
        self:setAnimationTime("jackPump", handle, true)
        spec.handle = handle
    end
end

-- A late joiner reading a motion already under way does not replay its sound.
local MOTION_SOUND_LATE_MS = 300

local function startMotion(self, spec, elapsed)
    local starting = elapsed ~= nil and spec.elapsed == nil
    spec.elapsed = elapsed
    if elapsed ~= nil then self:raiseActive() end
    if starting and self.isClient and elapsed < MOTION_SOUND_LATE_MS and ADS_Audio ~= nil then
        ADS_Audio.play(self, spec.lowering and "tool.tractorJack.release" or "tool.tractorJack.pump")
    end
end

local function canUse(jack, player)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or player:getIsHoldingHandTool() or player:getAreHandsHoldingObject()
        or jack == nil or jack.isDeleted or jack[SPEC] == nil or not jack[SPEC].inWorld
        or jack.dynamicMountObject ~= nil or jack.tensionMountObject ~= nil then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(jack.rootNode, x, y, z)
    return dx * dx + dy * dy + dz * dz <= config().USE_DISTANCE ^ 2
        and g_currentMission.accessHandler:canPlayerAccess(jack, player)
end

local function isHeld(jack)
    local players = g_currentMission.playerSystem
    for i = 1, players:getPlayerCount() do
        local player = players:getPlayerByIndex(i)
        local hands = player.hands
        if hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode == jack.rootNode then
            return true
        end
    end
    return false
end

local function hitJack(probe, actor, x, y, z, distance)
    if distance < probe.distance then
        local object = g_currentMission:getNodeObject(actor)
        if object ~= probe.player and actor ~= probe.player.rootNode then
            probe.distance = distance
            probe.target = object
        end
    end
    return true
end

function M.getTarget(player)
    if jackCount == 0 or player == nil or not player.isControlled or player:getIsInVehicle()
        or player:getIsHoldingHandTool() or player:getAreHandsHoldingObject() or player.targeter == nil then
        return nil
    end
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil or dx == nil then return nil end
    local probe = {player = player, distance = math.huge, hitJack = hitJack}
    raycastAll(x, y, z, dx, dy, dz, config().AIM_DISTANCE, "hitJack", probe, nil, false, true)
    if canUse(probe.target, player) then return probe.target end
end

function M.getActionKey(jack, action)
    local spec = jack ~= nil and not jack.isDeleted and jack[SPEC] or nil
    if spec == nil or spec.lowering then return nil end
    if action == M.ACTION.PUMP and spec.anchored then
        if spec.elapsed == nil and spec.stroke < config().PUMP_STROKES then
            return "ads_tractor_jack_pump"
        end
        -- The last stroke still has to finish before the jack is fully raised.
        return nil, "ads_tractor_jack_pump", spec.elapsed ~= nil and "ads_tractor_jack_wait" or "ads_tractor_jack_max_height"
    elseif action == M.ACTION.ANCHOR_OR_LOWER then
        return spec.anchored and "ads_tractor_jack_lower" or "ads_tractor_jack_anchor"
    elseif action == M.ACTION.TOGGLE_ADAPTER and spec.adapterNode ~= nil
        and not spec.anchored and spec.stroke == 0 and spec.elapsed == nil then
        return spec.adapterInstalled and "ads_tractor_jack_remove_adapter" or "ads_tractor_jack_fit_adapter"
    end
end

function M.getControlPoints(jack, player)
    if jack ~= nil and jack[SPEC] ~= nil and canUse(jack, player) then
        return jack[SPEC].controlPoints
    end
end

function M.request(player, jack, action)
    if g_server ~= nil then
        M.requestServer(jack, player, action)
    else
        ADS_TractorJackEvent.sendRequest(jack, action)
    end
end

function M.requestServer(jack, player, action)
    if not canUse(jack, player) or not jack.isServer or M.getActionKey(jack, action) == nil then return end
    local spec = jack[SPEC]
    if action == M.ACTION.TOGGLE_ADAPTER then
        if isHeld(jack) then return end
        setAdapterInstalled(jack, spec, not spec.adapterInstalled)
    elseif action == M.ACTION.PUMP then
        spec.stroke = spec.stroke + 1
        startMotion(jack, spec, 0)
    elseif spec.anchored then
        spec.lowering = true
        spec.lowerStart = spec.extension
        startMotion(jack, spec, 0)
    else
        if isHeld(jack) then return end
        setAnchored(jack, true)
        spec.anchored = true
    end
    jack:raiseDirtyFlags(spec.dirtyFlag)
end

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#anchored", "Jack anchored")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT, key .. "#stroke", "Jack extension in pump strokes")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#adapterInstalled", "Saddle adapter installed")
end

function M.registerEventListeners(vehicleType)
    for _, name in ipairs({"onLoad", "onLoadFinished", "onDelete", "onUpdate", "saveToXMLFile",
        "onReadStream", "onWriteStream", "onReadUpdateStream", "onWriteUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, name, M)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
end

function M:getCanBePickedUp(superFunc, player)
    return not self[SPEC].anchored and superFunc(self, player)
end

function M:onLoad(savegame)
    local spec = self[SPEC]
    spec.dirtyFlag = self:getNextDirtyFlag()
    spec.anchored, spec.lowering, spec.stroke = false, false, 0
    spec.lowerStart = 0
    spec.controlPoints = {}
    local anchorPoint = getMappedNode(self, "jackAnchorPoint")
    local adapterPoint = getMappedNode(self, "jackAdapterPoint")
    local pumpPoint = getMappedNode(self, "jackPumpPoint")
    if anchorPoint ~= nil and anchorPoint ~= 0 then
        table.insert(spec.controlPoints, {node = anchorPoint, action = M.ACTION.ANCHOR_OR_LOWER})
    end
    if adapterPoint ~= nil and adapterPoint ~= 0 then
        table.insert(spec.controlPoints, {node = adapterPoint, action = M.ACTION.TOGGLE_ADAPTER})
    end
    if pumpPoint ~= nil and pumpPoint ~= 0 then
        table.insert(spec.controlPoints, {node = pumpPoint, action = M.ACTION.PUMP})
    end

    -- FS-30: powder-coated frame and painted extension sleeve.
    local frame = getMappedNode(self, "frameMesh")
    local ram = getMappedNode(self, "ramMesh")
    if frame ~= nil and frame ~= 0 then
        setMaterialSlotName(frame, 7, "adsJackFrame")
    end
    if ram ~= nil and ram ~= 0 then
        setMaterialSlotName(ram, 5, "adsJackLiftArm")
    end

    -- AJ-10 HC
    local chassis = getMappedNode(self, "chassisMesh")
    local arm = getMappedNode(self, "liftArmMesh")
    local handle = getMappedNode(self, "pumpHandleMesh")
    if chassis ~= nil and chassis ~= 0 then
        setMaterialSlotName(chassis, 9, "adsJackFrame") -- material 11
        setMaterialSlotName(chassis, 13, "adsJackLiftArm") -- material 20
    end
    if arm ~= nil and arm ~= 0 then
        setMaterialSlotName(arm, 6, "adsJackLiftArm")
    end
    if handle ~= nil and handle ~= 0 then
        setMaterialSlotName(handle, 11, "adsJackFrame")
    end

    -- Separate kinematic bodies share the animation pivots. While carrying
    -- the jack, the chassis remains the sole collision and pickup target.
    spec.liftBodies = {}
    for _, name in ipairs({"liftArm", "saddle"}) do
        local node = getMappedNode(self, name)
        if node ~= nil and node ~= 0 then
            table.insert(spec.liftBodies, {node = node, group = getCollisionFilterGroup(node),
                mask = getCollisionFilterMask(node)})
            if name == "saddle" then
                spec.saddleNode = node
            end
        end
    end
    local adapterNode = getMappedNode(self, "saddleAdapter")
    if adapterNode ~= nil and adapterNode ~= 0 and spec.saddleNode ~= nil then
        spec.adapterNode = adapterNode
        -- The optional body ships with a disabled mask until a jack is anchored.
        table.insert(spec.liftBodies, {node = adapterNode, group = getCollisionFilterGroup(spec.saddleNode),
            mask = getCollisionFilterMask(spec.saddleNode)})
    end
    spec.adapterVisual = getMappedNode(self, "saddleAdapterVisual")
    spec.adapterInstalled = false
    setLiftCollision(spec, false)
    if self.isClient and ADS_Audio ~= nil then
        self.adsAudioToolKind = "tractorJack"
        ADS_Audio.loadToolSamples(self)
    end
    if self.isServer and savegame ~= nil and not savegame.resetVehicles then
        local key = savegame.key .. "." .. SAVE_KEY
        spec.anchored = savegame.xmlFile:getValue(key .. "#anchored", false)
        if spec.anchored then
            spec.stroke = math.max(0, math.min(config().PUMP_STROKES, savegame.xmlFile:getValue(key .. "#stroke", 0)))
        end
        if savegame.xmlFile:getValue(key .. "#adapterInstalled", false) then
            setAdapterInstalled(self, spec, true)
        end
    end
end

function M:onLoadFinished()
    if self.propertyState == VehiclePropertyState.SHOP_CONFIG then return end
    local spec = self[SPEC]
    spec.inWorld = true
    jackCount = jackCount + 1
    for _, body in ipairs(spec.liftBodies) do
        g_currentMission:addNodeObject(body.node, self)
    end
    if spec.extension == nil then updatePose(self, spec, spec.stroke / config().PUMP_STROKES, 0) end
    if spec.anchored then setAnchored(self, true) end
end

function M:onDelete()
    if self.isClient and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    local spec = self[SPEC]
    if spec ~= nil and spec.inWorld then
        jackCount = jackCount - 1
        spec.inWorld = false
        if g_currentMission ~= nil then
            for _, body in ipairs(spec.liftBodies) do
                g_currentMission:removeNodeObject(body.node)
            end
        end
    end
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if spec.elapsed == nil then return end
    local duration = spec.lowering and config().LOWER_MS or config().PUMP_MS
    spec.elapsed = math.min(spec.elapsed + dt, duration)
    local progress = spec.elapsed / duration
    if spec.lowering then
        updatePose(self, spec, spec.lowerStart * (1 - progress), 0)
    else
        -- Lift on the downstroke, then let the handle return without losing height.
        local lift = math.min(progress / 0.45, 1)
        updatePose(self, spec, (spec.stroke - 1 + lift) / config().PUMP_STROKES, progress)
    end
    if progress < 1 then
        self:raiseActive()
    else
        spec.elapsed = nil
        if spec.lowering and self.isServer then
            spec.anchored, spec.lowering, spec.stroke = false, false, 0
            setAnchored(self, false)
            self:raiseDirtyFlags(spec.dirtyFlag)
        end
    end
end

function M:saveToXMLFile(xmlFile, key)
    local spec = self[SPEC]
    local anchored = spec.anchored and not spec.lowering
    xmlFile:setValue(key .. "#anchored", anchored)
    xmlFile:setValue(key .. "#stroke", anchored and spec.stroke or 0)
    xmlFile:setValue(key .. "#adapterInstalled", spec.adapterInstalled)
end

local function writeState(self, streamId)
    local spec = self[SPEC]
    streamWriteBool(streamId, spec.anchored)
    streamWriteBool(streamId, spec.lowering)
    streamWriteUInt8(streamId, spec.stroke)
    streamWriteBool(streamId, spec.adapterInstalled)
    streamWriteFloat32(streamId, spec.lowerStart)
    if streamWriteBool(streamId, spec.elapsed ~= nil) then
        streamWriteUInt16(streamId, math.floor(spec.elapsed))
    end
end

local function readState(self, streamId)
    local spec = self[SPEC]
    spec.anchored = streamReadBool(streamId)
    spec.lowering = streamReadBool(streamId)
    spec.stroke = streamReadUInt8(streamId)
    local adapterInstalled = streamReadBool(streamId)
    spec.lowerStart = streamReadFloat32(streamId)
    if streamReadBool(streamId) then
        startMotion(self, spec, streamReadUInt16(streamId))
        M.onUpdate(self, 0)
    else
        startMotion(self, spec, nil)
        updatePose(self, spec, spec.lowering and 0 or spec.stroke / config().PUMP_STROKES, 0)
    end
    setAdapterInstalled(self, spec, adapterInstalled)
    setLiftCollision(spec, spec.anchored)
end

function M:onWriteStream(streamId, connection)
    writeState(self, streamId)
end

function M:onReadStream(streamId, connection)
    readState(self, streamId)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if not connection:getIsServer() then
        if streamWriteBool(streamId, bit32.btest(dirtyMask, self[SPEC].dirtyFlag)) then
            writeState(self, streamId)
        end
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        readState(self, streamId)
    end
end

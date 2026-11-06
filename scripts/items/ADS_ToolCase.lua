-- ==========================================================
--  ADS_ToolCase: the impact wrench case (objects/toolBox/toolBox.xml).
--
--  * The wrench lies in a foam pocket under the lid; the hand tool holder
--    (wrenchNode) takes and stores it as before.
--  * Taking the wrench opens the latches and lid before the normal holder
--    action transfers it to the player. Returning it closes the case.
--  * The pending local interaction is cancelled on leaving the case. The
--    transfer uses the game's holder validation and synchronisation; the
--    lid pose and pending interaction are neither saved nor streamed.
-- ==========================================================

ADS_ToolCase = ADS_ToolCase or {}

local M = ADS_ToolCase

local SPEC = "spec_" .. g_currentModName .. ".adsToolCase"

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerEventListeners(vehicleType)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_ToolCase)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_ToolCase)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_ToolCase)
end

local function resolve(vehicle, mappingKey)
    if vehicle.i3dMappings == nil or vehicle.i3dMappings[mappingKey] == nil then
        return nil
    end
    local node = I3DUtil.indexToObject(vehicle.components, mappingKey, vehicle.i3dMappings)
    if node == nil or node == 0 then
        return nil
    end
    local rx, ry, rz = getRotation(node)
    return { node = node, rx = rx, ry = ry, rz = rz }
end

function M:onLoad(savegame)
    local spec = self[SPEC]
    spec.lid = resolve(self, "lidPivot")
    spec.latches = {}
    for _, key in ipairs({ "latchPivotL", "latchPivotR" }) do
        local latch = resolve(self, key)
        if latch ~= nil then
            table.insert(spec.latches, latch)
        end
    end
    spec.progress = 0
    spec.pendingTake = nil
end

function M:onLoadFinished(savegame)
    -- The spawned wrench may already be out (loading a save while held).
    self:raiseActive()
end

--- The case opens only for a requested take or while its wrench is out.
local function isOpenWanted(vehicle)
    if vehicle[SPEC].pendingTake ~= nil then
        return true
    end
    local holders = vehicle.spec_handToolHolders ~= nil and vehicle.spec_handToolHolders.handToolHolders or nil
    for _, holder in ipairs(holders or {}) do
        if holder:getSpawnsHandTool() and holder:getSpawnedHandTool() ~= nil and holder:getHandTool() == nil then
            return true
        end
    end
    return false
end

local function isTakeValid(pending)
    local holder = pending.activatable.handToolHolder
    return g_localPlayer == pending.player
        and holder.parent ~= nil and not holder.parent.isDeleted
        and (holder.activationTrigger == nil or holder.isPlayerInRange)
        and holder:getHandTool() == pending.handTool
        and pending.player:getHeldHandTool() == nil
        and (pending.player.getIsInVehicle == nil or not pending.player:getIsInVehicle())
        and pending.activatable:getIsActivatable()
end

--- Defer only this case's take action; returns and other holders stay native.
function M.runHolderAction(activatable, superFunc)
    local holder = activatable.handToolHolder
    local vehicle = holder.parent
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil or not vehicle.isClient or spec.lid == nil then
        return superFunc(activatable)
    end
    if spec.pendingTake ~= nil then
        return
    end
    local handTool = holder:getHandTool()
    local player = g_localPlayer
    if handTool == nil or player == nil or player:getHeldHandTool() ~= nil then
        return superFunc(activatable)
    end
    local pending = { activatable = activatable, run = superFunc, player = player, handTool = handTool }
    if isTakeValid(pending) then
        spec.pendingTake = pending
        vehicle:raiseActive()
    end
end

local function applyPose(spec)
    local config = ADS_Config.HAND_TOOLS.TOOL_CASE
    local p = spec.progress
    local share = config.LATCH_SHARE
    -- Latches over the first part of the travel, then the lid.
    local latch = math.min(p / share, 1)
    local lid = math.max((p - share * 0.6) / (1 - share * 0.6), 0)
    latch = latch * latch * (3 - 2 * latch)
    lid = lid * lid * (3 - 2 * lid)
    if spec.lid ~= nil then
        local l = spec.lid
        setRotation(l.node, l.rx - math.rad(config.OPEN_DEGREES) * lid, l.ry, l.rz)
    end
    for _, l in ipairs(spec.latches) do
        setRotation(l.node, l.rx + math.rad(config.LATCH_DEGREES) * latch, l.ry, l.rz)
    end
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if not self.isClient or spec.lid == nil then
        return
    end
    if spec.pendingTake ~= nil and not isTakeValid(spec.pendingTake) then
        spec.pendingTake = nil
    end
    local config = ADS_Config.HAND_TOOLS.TOOL_CASE
    local target = isOpenWanted(self) and 1 or 0
    if spec.progress == target and spec.pendingTake == nil then
        return
    end
    -- A short presentation transition after a holder change; the case sleeps
    -- again once the lid has settled.
    local duration = target > spec.progress and config.OPEN_MS or config.CLOSE_MS
    local step = math.max(dt or 0, 0) / math.max(duration, 1)
    if spec.progress ~= target then
        if target > spec.progress then
            spec.progress = math.min(spec.progress + step, 1)
        else
            spec.progress = math.max(spec.progress - step, 0)
        end
        applyPose(spec)
    end
    if spec.progress == 1 and spec.pendingTake ~= nil then
        local pending = spec.pendingTake
        spec.pendingTake = nil
        -- Re-enter the stock action once: ownership changes still use its
        -- normal setHolder request/event, never a local-only transfer.
        pending.run(pending.activatable)
    end
    self:raiseActive()
end

--- Wake the case after range changes (to cancel a take) or tool transfers.
function M.onHolderChanged(holder)
    local vehicle = holder ~= nil and holder.parent or nil
    if vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil and vehicle.raiseActive ~= nil then
        vehicle:raiseActive()
    end
end

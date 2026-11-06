-- ==========================================================
--  ADS_ToolCase: the impact wrench case (objects/toolBox/toolBox.xml).
--
--  * The wrench lies in a foam pocket under the lid; the hand tool holder
--    (wrenchNode) takes and stores it as before.
--  * The lid opens while the local player stands at the case (the holder's
--    player trigger) or while the wrench is out of the case, and closes
--    otherwise. The two front latches flip down first and close last.
--  * Presentation only: every client derives the pose from the holder
--    state the game already synchronises; nothing is saved or streamed.
-- ==========================================================

ADS_ToolCase = {}

local SPEC = "spec_" .. g_currentModName .. ".adsToolCase"

function ADS_ToolCase.prerequisitesPresent(specializations)
    return true
end

function ADS_ToolCase.registerEventListeners(vehicleType)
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

function ADS_ToolCase:onLoad(savegame)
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
end

function ADS_ToolCase:onLoadFinished(savegame)
    -- The spawned wrench may already be out (loading a save while held).
    self:raiseActive()
end

--- Whether the lid should be open: the local player is at the case, or its
--- wrench has been taken out.
local function isOpenWanted(vehicle)
    local holders = vehicle.spec_handToolHolders ~= nil and vehicle.spec_handToolHolders.handToolHolders or nil
    for _, holder in ipairs(holders or {}) do
        if holder.isPlayerInRange then
            return true
        end
        if holder:getSpawnsHandTool() and holder:getSpawnedHandTool() ~= nil and holder:getHandTool() == nil then
            return true
        end
    end
    return false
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

function ADS_ToolCase:onUpdate(dt)
    local spec = self[SPEC]
    if not self.isClient or spec.lid == nil then
        return
    end
    local config = ADS_Config.HAND_TOOLS.TOOL_CASE
    local target = isOpenWanted(self) and 1 or 0
    if spec.progress == target then
        return
    end
    -- A short presentation transition after a holder change; the case sleeps
    -- again once the lid has settled.
    local duration = target > spec.progress and config.OPEN_MS or config.CLOSE_MS
    local step = math.max(dt or 0, 0) / math.max(duration, 1)
    if target > spec.progress then
        spec.progress = math.min(spec.progress + step, 1)
    else
        spec.progress = math.max(spec.progress - step, 0)
    end
    applyPose(spec)
    self:raiseActive()
end

--- Hand tool holder hook: a player entered/left the trigger or the wrench was
--- taken/stored; wake the case so its lid follows.
function ADS_ToolCase.onHolderChanged(holder)
    local vehicle = holder ~= nil and holder.parent or nil
    if vehicle ~= nil and not vehicle.isDeleted and vehicle[SPEC] ~= nil and vehicle.raiseActive ~= nil then
        vehicle:raiseActive()
    end
end

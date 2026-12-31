-- ==========================================================
--                       ADS DRUM BUNG
-- ==========================================================
--  Clients: whatever pours into a 200 l drum goes through its large bung.
--  While a tool pours into a drum, the plug comes out and lies on the lid next
--  to the open neck, and the held tool moves to that opening: a canister and
--  the drain pan stand above it, a dispensing gun or waste wand reaches into it
--  (blendPose). A vehicle's drain hose aims its stream at the same point
--  (ADS_DrainHose). The plug goes back when the pour ends.
--  The opening is the origin of the drum's pump socket (ADS_BarrelPallet), so
--  a drum with a mounted LP-200 has no open bung and keeps the old pose.
--  A canister standing in the world is filled the same way: its cap comes off
--  and the tool moves to its neck (ADS_Canisters.getPourNeck). At a service
--  station a canister moves over the filler and a hose nozzle seats in it.
--  Visual only: the server moves the fluid as before. The poured drum travels
--  with the tool's streamed pour state (writeTarget / readTarget), so remote
--  players see the same.
-- ==========================================================

ADS_DrumBung = ADS_DrumBung or {}
local M = ADS_DrumBung

local FILENAME = g_currentModDirectory .. "objects/oilBarrel/drumBung.i3d"
-- Same width as a drum place in ADS_OilDispenserEvent.
local PLACE_NUM_BITS = 3
-- The plug: raised share of the motion, height and turn while it is unscrewed.
local LIFT_SHARE, LIFT_HEIGHT, LIFT_TURN = 0.45, 0.045, 1.5 * math.pi

-- socket -> {pallet, progress, heldUntil, node, plug, cap} of drums and canisters
-- that are not closed.
local open = {}
local template, templateRequest = nil, nil

local function getConfig()
    return ADS_Config.HAND_TOOLS.DRUM_BUNG
end

local function smooth(t)
    return t * t * (3 - 2 * t)
end

-- ----------------------------------------------------------
--                      THE POURED DRUM
-- ----------------------------------------------------------

--- Server: pallet and drum the tool pours into, from its own pour state.
local function getServerTarget(spec)
    local waste = spec.wastePump
    if waste ~= nil then
        if spec.wasteTaking and not waste.generator then return nil end
        return waste.pallet, waste.index
    end
    return spec.pourDrumIndex ~= nil and spec.pourVehicle or nil, spec.pourDrumIndex
end

--- Server: part of the streamed pour state; call only while the tool pours.
function M.writeTarget(streamId, spec)
    local pallet, index = getServerTarget(spec)
    if pallet ~= nil and pallet.isDeleted then pallet = nil end
    if streamWriteBool(streamId, pallet ~= nil) then
        NetworkUtil.writeNodeObjectId(streamId, NetworkUtil.getObjectId(pallet))
        streamWriteUIntN(streamId, index, PLACE_NUM_BITS)
    end
end

--- Client: counterpart of writeTarget.
function M.readTarget(streamId, spec)
    spec.bungPalletId, spec.bungIndex = nil, nil
    if streamReadBool(streamId) then
        spec.bungPalletId = NetworkUtil.readNodeObjectId(streamId)
        spec.bungIndex = streamReadUIntN(streamId, PLACE_NUM_BITS)
    end
end

--- Final pose of a tool ("CANISTER", "GUN") over this drum, canister or tank.
function M.getPose(socket, kind)
    local config = getConfig()
    return (config[socket.pose] or config)[kind]
end

--- Socket of a drum whose bung can be used now, of a standing canister or of a
--- station's tank, or nil.
function M.getSocket(pallet, index)
    local other = ADS_Canisters ~= nil and ADS_Canisters.getPourSocket ~= nil
        and ADS_Canisters.getPourSocket(pallet, index) or nil
    if other ~= nil then return other end
    if pallet == nil or index == nil or pallet.isDeleted or not ADS_BarrelPallet.isDrumPresent(pallet, index)
        or ADS_BarrelPallet.hasPump(pallet, index) then return nil end
    local sockets = ADS_BarrelPallet.getPumpSockets(pallet)
    local socket = sockets ~= nil and sockets[index] or nil
    return socket ~= nil and entityExists(socket.node) and socket or nil
end

--- Client, per frame of a pouring or returning tool: the socket its pose
--- follows, or nil. The last one stays until the tool is back in the hand.
function M.updateTool(tool, spec, progress)
    if spec.isPouring then
        local pallet, index = nil, nil
        if tool.isServer then
            pallet, index = getServerTarget(spec)
        elseif spec.bungPalletId ~= nil then
            pallet, index = NetworkUtil.getObject(spec.bungPalletId), spec.bungIndex
        end
        spec.bungPallet, spec.bungSocket = pallet, M.getSocket(pallet, index)
    elseif progress <= 0 or (spec.bungSocket ~= nil and M.getSocket(spec.bungPallet, spec.bungSocket.index) == nil) then
        spec.bungPallet, spec.bungSocket = nil, nil
    end
    local socket = spec.bungSocket
    -- The plug returns once the tool is out of the way.
    if socket ~= nil and (spec.isPouring or progress > getConfig().CLOSE_PROGRESS) then
        M.hold(spec.bungPallet, socket, spec.pourStream or spec.pourEffect ~= nil and spec.pourEffect.stream or nil)
    end
    return socket
end

-- ----------------------------------------------------------
--                       POSE OF THE TOOL
-- ----------------------------------------------------------

--- Turns the level direction from the player to the drum (length 1) so that a
--- tool pointing along it stands side degrees to the player's right.
function M.turnToSide(dx, dz, side)
    local c, s = math.cos(math.rad(side)), math.sin(math.rad(side))
    return dx * c + dz * s, dz * c - dx * s
end

--- Moves the visual pivot of a held tool from its current pose towards the
--- opening. Pivots look along +Z with +Y up. pose (DRUM_BUNG in the config):
--- SPOUT_PITCH is the final angle of the outflow (the spout's +Z) against the
--- horizon in degrees, negative is down, or PIVOT_PITCH that of the pivot; the
--- tool comes from the player's right (SIDE), so that the opening stays in view.
--- The spout ends HEIGHT m above the opening, or that far inside it along the
--- spout when negative. progress 0..1 is eased here.
function M.blendPose(tool, socket, node, spout, pose, progress)
    if progress <= 0 then return end
    local t = smooth(math.min(progress, 1))
    local parent = getParent(node)
    local sx, sy, sz = getTranslation(node)
    local qx, qy, qz, qw = getQuaternion(node)
    local bx, by, bz = localToWorld(socket.node, 0, socket.pose ~= nil and 0 or getConfig().RIM_HEIGHT, 0)

    -- Level direction from the player to the drum; along the view from right above it.
    local player = tool:getCarryingPlayer()
    local dx, dz = 0, 0
    if player ~= nil and player.rootNode ~= nil then
        local px, _, pz = getWorldTranslation(player.rootNode)
        dx, dz = bx - px, bz - pz
    end
    local length = math.sqrt(dx * dx + dz * dz)
    if length < 0.1 then
        local wx, _, wz = localDirectionToWorld(parent, 0, 0, 1)
        dx, dz = wx, wz
        length = math.max(math.sqrt(dx * dx + dz * dz), 0.001)
    end
    dx, dz = M.turnToSide(dx / length, dz / length, pose.SIDE)

    local mx, my, mz = localToLocal(spout, node, 0, 0, 0)
    local pitch = math.rad(pose.PIVOT_PITCH or pose.SPOUT_PITCH)
    if pose.PIVOT_PITCH == nil then
        local _, vy, vz = localDirectionToLocal(spout, node, 0, 0, 1)
        pitch = pitch - math.atan2(vy, vz)
    end
    local height = pose.HEIGHT
    local c, s = math.cos(pitch), math.sin(pitch)
    local fx, fy, fz = worldDirectionToLocal(parent, dx * c, s, dz * c)
    local ux, uy, uz = worldDirectionToLocal(parent, -dx * s, c, -dz * s)
    setDirection(node, fx, fy, fz, ux, uy, uz)
    if height >= 0 then
        by = by + height
    else
        local nx, ny, nz = localDirectionToWorld(spout, 0, 0, 1)
        bx, by, bz = bx - nx * height, by - ny * height, bz - nz * height
    end
    local x, y, z = worldToLocal(parent, bx, by, bz)
    mx, my, mz = localDirectionToLocal(node, parent, mx, my, mz)
    x, y, z = x - mx, y - my, z - mz
    if t >= 1 then
        setTranslation(node, x, y, z)
        return
    end

    -- Swing over the edge of the drum instead of through it.
    local lift = 4 * t * (1 - t) * getConfig().APPROACH_LIFT
    local lx, ly, lz = worldDirectionToLocal(parent, 0, lift, 0)
    setTranslation(node, sx + (x - sx) * t + lx, sy + (y - sy) * t + ly, sz + (z - sz) * t + lz)
    local tx, ty, tz, tw = getQuaternion(node)
    setQuaternion(node, MathUtil.slerpQuaternionShortestPath(qx, qy, qz, qw, tx, ty, tz, tw, t))
end

-- ----------------------------------------------------------
--                       PLUG AND OPENING
-- ----------------------------------------------------------

-- Aiming that wavers at the opening is one action.
local SOUND_GUARD_MS = 400

local function playSound(socket, isOpening)
    if ADS_Audio == nil then return end
    local kind = (socket.hasCap or socket.fixedCap ~= nil) and "world.canister.cap" or "world.drum.bung"
    ADS_Audio.playAt(kind .. (isOpening and "Open" or "Close"), socket.node, SOUND_GUARD_MS)
end

--- Client: keeps the bung of this drum or the neck of this canister open for
--- the next moment. stream: pour stream of the tool, see takeItemCap.
function M.hold(pallet, socket, stream)
    if g_client == nil or ADS_Utils.isHeadlessServer() then return end
    local state = open[socket]
    if state == nil then
        state = {pallet = pallet, progress = 0}
        open[socket] = state
        playSound(socket, true)
        if socket.fixedCap ~= nil and entityExists(socket.fixedCap) then setVisibility(socket.fixedCap, false) end
    end
    state.heldUntil = g_time + getConfig().HOLD_MS
    if socket.hasCap and state.cap == nil then state.cap = adsCanisterHandTool.takeItemCap(pallet, stream) end
end

local function close(socket, state)
    if state.node ~= nil and entityExists(state.node) then delete(state.node) end
    if state.cap ~= nil then adsCanisterHandTool.putItemCap(state.cap) end
    if socket.fixedCap ~= nil and entityExists(socket.fixedCap) then setVisibility(socket.fixedCap, true) end
    open[socket] = nil
end

local function show(socket, state)
    if socket.fixedCap ~= nil then return end
    if template == nil then
        local root, request = g_i3DManager:loadSharedI3DFile(FILENAME, false, false)
        if root == nil or root == 0 then return end
        template, templateRequest = root, request
    end
    state.node = clone(getChildAt(template, 0), false, false, false)
    link(socket.node, state.node)
    state.plug = getChildAt(state.node, 1)
end

local function posePlug(plug, progress)
    local config = getConfig()
    local lift = smooth(math.min(progress / LIFT_SHARE, 1))
    local side = smooth(math.max((progress - LIFT_SHARE) / (1 - LIFT_SHARE), 0))
    setTranslation(plug, config.PLUG_OFFSET[1] * side, config.PLUG_START + (LIFT_HEIGHT - config.PLUG_START) * lift
        + (config.PLUG_OFFSET[2] - LIFT_HEIGHT) * side, config.PLUG_OFFSET[3] * side)
    setRotation(plug, 0, LIFT_TURN * lift, 0)
end

--- Client, every frame, from ADS_Main. Only drums in use are in the list.
function M.update(dt)
    for socket, state in pairs(open) do
        if M.getSocket(state.pallet, socket.index) ~= socket then
            close(socket, state)
        else
            local isHeld = g_time <= state.heldUntil
            if state.wasHeld and not isHeld then playSound(socket, false) end
            state.wasHeld = isHeld
            local step = dt / getConfig().OPEN_MS
            state.progress = math.clamp(state.progress + (isHeld and step or -step), 0, 1)
            if state.progress <= 0 and not isHeld then
                close(socket, state)
            else
                if state.node == nil and socket.pose == nil then show(socket, state) end
                if state.plug ~= nil and state.shown ~= state.progress then
                    state.shown = state.progress
                    posePlug(state.plug, state.progress)
                end
            end
        end
    end
end

function M.reset()
    for socket, state in pairs(open) do close(socket, state) end
    if template ~= nil then
        delete(template)
        g_i3DManager:releaseSharedI3DFile(templateRequest)
        template, templateRequest = nil, nil
    end
end

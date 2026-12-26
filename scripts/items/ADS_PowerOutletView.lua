-- Client presentation for an occupied block-heater outlet: lid, plug models
-- and the adaptive cable. Each wall/post socket supplies its plugs in the I3D.
-- A generator socket gets the same plugs when a lead is first used.
-- Cable attachment nodes point out along local +Z; endCableAttach, when used,
-- is a child of endPlug. Nothing here changes the connection state.
-- A custom socket fixes the plug face at the edited coordinates. Otherwise
-- the automatic socket follows the same chassis probe as jumper leads.

ADS_PowerOutletView = ADS_PowerOutletView or {}
local M = ADS_PowerOutletView

local OPEN_ANGLE = math.rad(-105)
local CABLE_COLOR = { 0.03, 0.03, 0.03 }
local FITTING_LEAD_M = 0.03
-- Distance from the exported grip origin to plugFace along local -Z.
local GRIP_TO_FACE_M = 0.044
local active = {}

local function hasNode(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

-- Position and rotation node of a plug in the player's hand; also of an appliance's.
function M.getHandPose(player)
    if player.isDeleted then return nil end

    -- In first person the native hand-tool model also follows the camera.
    local localPlayer = player == g_localPlayer
    local firstPerson = localPlayer and player.camera ~= nil and player.camera.isFirstPerson
    local graphics = player.graphicsComponent
    local hand = graphics ~= nil and graphics.model ~= nil and graphics.model.thirdPersonRightHandNode or nil
    if not firstPerson and hasNode(hand) then
        local x, y, z = getWorldTranslation(hand)
        return x, y, z, hand
    end
    if localPlayer then
        local camera = getCamera()
        if hasNode(camera) then
            local x, y, z = localToWorld(camera, 0.2, -0.17, -0.55)
            return x, y, z, camera
        end
    end
    if hasNode(player.rootNode) then
        local x, y, z = localToWorld(player.rootNode, 0.35, 0.85, 0)
        return x, y, z, player.rootNode
    end
end

-- The editor shows the same contact surface as the connected plug, including
-- the clearance used by the shared chassis probe. Never probe an edited socket.
function M.getSocketFace(vehicle, offset, automatic)
    if automatic then
        local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
        local point = ADS_Cables.getVehicleClipPoint(vehicle, nil, cfg)
        if point ~= nil then return point.x, point.y + cfg.CLIP_CLEARANCE, point.z end
    end
    return offset[1], offset[2], offset[3]
end

-- The editor stores position only. Choose the outward face of the vehicle
-- bounds for a side/end socket, keeping the bent cable tail pointed down.
local function setSocketOrientation(vehicle, visual, state, x, y, z, automatic)
    if not automatic then
        local size = vehicle.size or {}
        local sx = (x - (size.widthOffset or 0)) / math.max((size.width or 2) * 0.5, 0.01)
        local sz = (z - (size.lengthOffset or 0)) / math.max((size.length or 4) * 0.5, 0.01)
        local sy = (y - (size.heightOffset or 0)) / math.max((size.height or 3) * 0.5, 0.01) - 1
        if math.max(math.abs(sx), math.abs(sz)) > math.abs(sy) then
            if math.abs(sx) >= math.abs(sz) then
                visual.dx, visual.dy, visual.dz = sx < 0 and -1 or 1, 0, 0
            else
                visual.dx, visual.dy, visual.dz = 0, 0, sz < 0 and -1 or 1
            end
            visual.upX, visual.upY, visual.upZ = 0, 1, 0
            return
        end
        visual.dy = sy > 0 and 1 or -1
    else
        visual.dy = -1
    end
    -- Vertical sockets turn the tail towards the outlet.
    local ox, _, oz = worldToLocal(vehicle.rootNode, getWorldTranslation(state.node))
    local dx, dz = x - ox, z - oz
    local distance = math.sqrt(dx * dx + dz * dz)
    if distance < 0.001 then dx, dz, distance = 0, 1, 1 end
    visual.dx, visual.dz = 0, 0
    visual.upX, visual.upY, visual.upZ = dx / distance, 0, dz / distance
end

local function getVehiclePose(vehicle, visual, state)
    if not hasNode(vehicle.rootNode) then return end
    local socket, automatic = ADS_ServicePoints.getHeaterSocketOffset(vehicle)
    if visual.socket ~= socket then
        local x, y, z = M.getSocketFace(vehicle, socket, automatic)
        setSocketOrientation(vehicle, visual, state, x, y, z, automatic)
        visual.socket = socket
        visual.x = x + visual.dx * GRIP_TO_FACE_M
        visual.y = y + visual.dy * GRIP_TO_FACE_M
        visual.z = z + visual.dz * GRIP_TO_FACE_M
    end
    return localToWorld(vehicle.rootNode, visual.x, visual.y, visual.z)
end

local function alignVehiclePlug(plug, root, visual)
    -- The moving mesh remains parented to the arbitrarily rotated outlet.
    local parent = getParent(plug)
    local dx, dy, dz = localDirectionToLocal(root, parent, visual.dx, visual.dy, visual.dz)
    local ux, uy, uz = localDirectionToLocal(root, parent, visual.upX, visual.upY, visual.upZ)
    setDirection(plug, dx, dy, dz, ux, uy, uz)
end

local function createCable(placeable, visual)
    local state = placeable.adsPowerOutlet
    return ADS_Cables.createCable({
        kind = ADS_Cables.KIND.ROPE,
        adaptive = true,
        length = ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M,
        color = CABLE_COLOR,
        startLeadLength = FITTING_LEAD_M,
        endLeadLength = FITTING_LEAD_M,
        getStart = function() return visual.ax, visual.ay, visual.az end,
        getEnd = function() return visual.bx, visual.by, visual.bz end,
        getStartDirection = function()
            if hasNode(state.cableAttach) then
                return localDirectionToWorld(state.cableAttach, 0, 0, 1)
            end
        end,
        getEndDirection = hasNode(state.endPlug) and hasNode(state.endCableAttach) and function()
            if hasNode(state.endCableAttach) then
                return localDirectionToWorld(state.endCableAttach, 0, 0, 1)
            end
        end or nil,
        getFloorIgnoreObjects = function() return state.generator or state.bank or placeable, state.vehicle or state.holder end
    })
end

local function removeCable(visual)
    if visual.cable ~= nil then
        ADS_Cables.deleteCable(visual.cable)
        visual.cable = nil
    end
end

-- Mount only the two visual branches. The placeable selection collider
-- would otherwise interfere with the truck and the shutter interaction.
function M.mountOnDaily(state, anchor, directory)
    local root, requestId = g_i3DManager:loadSharedI3DFile(directory .. "objects/powerOutlets/wallOutletPlaceable.i3d", false, false)
    state.requestId = requestId
    if root == nil or root == 0 then return end
    local group = getChildAt(root, 0)
    local mount, loosePlug = getChildAt(group, 0), getChildAt(group, 1)
    state.lid = getChildAt(mount, 2)
    state.plug = getChildAt(getChildAt(mount, 3), 0)
    state.cableAttach = getChildAt(state.plug, 0)
    state.endPlug = getChildAt(anchor, 1)
    state.endCableAttach = getChildAt(loosePlug, 0)
    link(anchor, mount)
    link(state.endPlug, loosePlug)
    setVisibility(loosePlug, true)
    delete(root)
end

local function mountGeneratorPlugs(state)
    if state.attemptedPlugs or not hasNode(state.node) then return end
    state.attemptedPlugs = true
    local root, requestId = g_i3DManager:loadSharedI3DFile(state.directory .. "objects/powerOutlets/powerPlug.i3d", false, false)
    state.requestId = requestId
    if root == nil or root == 0 then return end
    local plug = getChildAt(root, 0)
    local loosePlug = clone(plug, false, false, false)
    link(state.node, plug)
    link(state.node, loosePlug)
    -- Move the grip out far enough for plugFace to sit at plugMount.
    setTranslation(plug, 0, 0, GRIP_TO_FACE_M)
    setVisibility(loosePlug, false)
    state.plug, state.endPlug = plug, loosePlug
    state.cableAttach, state.endCableAttach = getChildAt(plug, 0), getChildAt(loosePlug, 0)
    delete(root)
end

function M.releaseGeneratorPlugs(state)
    if hasNode(state.plug) then delete(state.plug) end
    if hasNode(state.endPlug) then delete(state.endPlug) end
    state.plug, state.endPlug, state.cableAttach, state.endCableAttach = nil, nil, nil, nil
end

function M.release(placeable)
    local visual = active[placeable]
    if visual ~= nil then
        removeCable(visual)
        active[placeable] = nil
    end
end

function M.clear()
    for placeable in pairs(active) do M.release(placeable) end
end

function M.refresh(placeable)
    if not placeable.isClient or ADS_Utils.isHeadlessServer() then return end
    local state = placeable.adsPowerOutlet
    local connected = state.holder ~= nil or state.vehicle ~= nil
    -- An appliance's plug sits in the socket too; its cord belongs to ADS_MainsCord.
    local occupied = connected or state.pendingObjectId ~= nil or state.appliance ~= nil
    if occupied and state.generator ~= nil then mountGeneratorPlugs(state) end
    if hasNode(state.lid) then
        local _, ry, rz = getRotation(state.lid)
        setRotation(state.lid, occupied and OPEN_ANGLE or 0, ry, rz)
    end
    if hasNode(state.plug) then setVisibility(state.plug, occupied) end
    if connected then
        local visual = active[placeable]
        if visual == nil then
            active[placeable] = {}
            if hasNode(state.endPlug) then setVisibility(state.endPlug, false) end
        else
            visual.attemptedCable = visual.cable ~= nil
        end
    else
        M.release(placeable)
        -- The appliance's plug is the free one: the connection click is linked to it.
        local isAppliance = state.appliance ~= nil and hasNode(state.plug)
        if hasNode(state.endPlug) then
            if isAppliance then
                setWorldTranslation(state.endPlug, getWorldTranslation(state.plug))
                setWorldRotation(state.endPlug, getWorldRotation(state.plug))
                setVisibility(state.plug, false)
            end
            setVisibility(state.endPlug, isAppliance)
        end
    end
end

-- Only connected outlets are updated per frame so the visual endpoints
-- stay attached to the animated hand and moving vehicle.
function M.update()
    for placeable, visual in pairs(active) do
        local state = placeable.adsPowerOutlet
        local vehicle, holder = state.vehicle, state.holder
        local x, y, z, rotationNode
        if vehicle ~= nil and not vehicle.isDeleted then
            x, y, z = getVehiclePose(vehicle, visual, state)
        elseif holder ~= nil then
            visual.socket = nil
            x, y, z, rotationNode = M.getHandPose(holder)
        end

        if hasNode(state.endPlug) then
            local visible = x ~= nil
            if visible then
                setWorldTranslation(state.endPlug, x, y, z)
                if vehicle ~= nil then
                    alignVehiclePlug(state.endPlug, vehicle.rootNode, visual)
                elseif hasNode(rotationNode) then
                    setWorldRotation(state.endPlug, getWorldRotation(rotationNode))
                end
                if hasNode(state.endCableAttach) then x, y, z = getWorldTranslation(state.endCableAttach) end
            end
            if visible ~= visual.endVisible then
                setVisibility(state.endPlug, visible)
                visual.endVisible = visible
            end
        end

        local startNode = hasNode(state.cableAttach) and state.cableAttach or state.node
        if x ~= nil and hasNode(startNode) then
            visual.ax, visual.ay, visual.az = getWorldTranslation(startNode)
            visual.bx, visual.by, visual.bz = x, y, z
            if not visual.attemptedCable then
                visual.attemptedCable = true
                visual.cable = createCable(placeable, visual)
            end
        else
            removeCable(visual)
            visual.attemptedCable = false
        end
    end
end

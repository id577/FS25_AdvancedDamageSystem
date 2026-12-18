-- Client presentation for an occupied block-heater outlet: lid, plug models
-- and the adaptive cable. The placeable supplies optional visual I3D nodes.
-- Cable attachment nodes point out along local +Z; endCableAttach, when used,
-- is a child of endPlug. Nothing here changes the connection state.
-- Clicking anywhere on the vehicle seats the fitting under its center,
-- using the same chassis probe as jumper leads.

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

local function getHandPose(player)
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

local function getUnderbodyPose(vehicle, visual, state)
    local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
    local point = ADS_Cables.getVehicleClipPoint(vehicle, visual.clipPoint, cfg)
    if point == nil then return end
    if visual.clipPoint ~= point then
        visual.clipPoint = point
        -- Point the bent tail towards the outlet. Both endpoints are stationary
        -- until the lead is released, so retain the roll in vehicle space.
        local x, _, z = worldToLocal(vehicle.rootNode, getWorldTranslation(state.node))
        local dx, dz = point.x - x, point.z - z
        local distance = math.sqrt(dx * dx + dz * dz)
        if distance < 0.001 then dx, dz, distance = 0, 1, 1 end
        visual.upX, visual.upZ = dx / distance, dz / distance
    end
    local y = point.y + cfg.CLIP_CLEARANCE - GRIP_TO_FACE_M
    return localToWorld(vehicle.rootNode, point.x, y, point.z)
end

local function alignUnderbodyPlug(plug, root, visual)
    -- The pins face up into the chassis, with +Z pointing down. The moving
    -- mesh remains parented to the outlet, whose rotation can be arbitrary.
    local parent = getParent(plug)
    local dx, dy, dz = localDirectionToLocal(root, parent, 0, -1, 0)
    local ux, uy, uz = localDirectionToLocal(root, parent, visual.upX, 0, visual.upZ)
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
        getFloorIgnoreObjects = function() return placeable, state.vehicle or state.holder end
    })
end

local function removeCable(visual)
    if visual.cable ~= nil then
        ADS_Cables.deleteCable(visual.cable)
        visual.cable = nil
    end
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
    local occupied = connected or state.pendingObjectId ~= nil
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
        if hasNode(state.endPlug) then setVisibility(state.endPlug, false) end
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
            x, y, z = getUnderbodyPose(vehicle, visual, state)
        elseif holder ~= nil then
            visual.clipPoint = nil
            x, y, z, rotationNode = getHandPose(holder)
        end

        if hasNode(state.endPlug) then
            local visible = x ~= nil
            if visible then
                setWorldTranslation(state.endPlug, x, y, z)
                if vehicle ~= nil then
                    alignUnderbodyPlug(state.endPlug, vehicle.rootNode, visual)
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

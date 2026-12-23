-- ==========================================================
--                     ADS DRUM PLACEMENT
-- ==========================================================
--  Client: the player chooses where the oil trolley's drum goes on the ground.
--  A click on the drum's in-world point (ADS_ServicePointHud, drumGround) starts
--  it: a drum silhouette follows the crosshair within DRUM_TROLLEY.GROUND_RANGE
--  of the trolley, green on free ground and red elsewhere. The next click
--  (ADS_PlayerInput) sets the drum down there, R cancels. It also ends when the
--  player walks away, takes something or enters a vehicle, and when the trolley
--  moves or loses its drum. The server checks the chosen spot again
--  (ADS_OilBarrels.unloadToGroundServer).
-- ==========================================================

ADS_DrumPlacement = ADS_DrumPlacement or {}
local M = ADS_DrumPlacement

local GHOST_FILENAME = g_currentModDirectory .. "objects/oilBarrel/drumGhost.i3d"
local ICON = "images/icons/service/drumPump/put.dds"

-- {trolley, x, y, z, reason}; reason is nil on free ground.
local active = nil
local ghost, ghostRequest = nil, nil

local function getConfig()
    return ADS_Config.HAND_TOOLS.DRUM_TROLLEY
end

-- Scene nodes of the asset: the silhouette on free ground, then the blocked one.
local function showGhost()
    if ghost == nil then
        local root, request = g_i3DManager:loadSharedI3DFile(GHOST_FILENAME, false, false)
        if root == nil or root == 0 then return end
        link(getRootNode(), root)
        ghost, ghostRequest = root, request
    end
    setWorldTranslation(ghost, active.x, active.y, active.z)
    setVisibility(getChildAt(ghost, 0), active.reason == nil)
    setVisibility(getChildAt(ghost, 1), active.reason ~= nil)
    setVisibility(ghost, true)
end

function M.isActive()
    return active ~= nil
end

function M.cancel()
    active = nil
    if ghost ~= nil then setVisibility(ghost, false) end
end

function M.reset()
    M.cancel()
    if ghost ~= nil then
        delete(ghost)
        g_i3DManager:releaseSharedI3DFile(ghostRequest)
        ghost, ghostRequest = nil, nil
    end
end

-- The crosshair on the trolley's floor, pulled back into the range around the
-- trolley. A look at or above the horizon means the farthest point.
local function getAimedSpot(trolley, player)
    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then return nil end
    local tx, ty, tz = getWorldTranslation(trolley.rootNode)
    local range = getConfig().GROUND_RANGE
    local reach = 4 * range
    if dy < -0.001 then reach = math.min(reach, math.max((ty - y) / dy, 0)) end
    local ox, oz = x + dx * reach - tx, z + dz * reach - tz
    local distance = math.sqrt(ox * ox + oz * oz)
    if distance > range then ox, oz = ox * range / distance, oz * range / distance end
    return tx + ox, ty, tz + oz
end

local function canContinue(player)
    local trolley = active.trolley
    if player == nil or player:getIsInVehicle() or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or g_gui:getIsGuiVisible() or not ADS_OilBarrels.canChooseGround(trolley) then return false end
    local x, _, z = getWorldTranslation(player.rootNode)
    local tx, _, tz = getWorldTranslation(trolley.rootNode)
    return MathUtil.vector2Length(x - tx, z - tz) <= getConfig().GROUND_PLAYER_RANGE
end

local function updateSpot(player)
    local x, y, z = getAimedSpot(active.trolley, player)
    if x == nil then return false end
    local floorY, reason = ADS_OilBarrels.getGroundFloor(active.trolley, x, z)
    active.x, active.y, active.z, active.reason = x, floorY or y, z, reason
    return true
end

function M.start(trolley)
    active = {trolley = trolley}
    local player = g_localPlayer
    if not canContinue(player) or not updateSpot(player) then
        M.cancel()
        return false
    end
    showGhost()
    return true
end

--- Every frame, from ADS_Main.
function M.update()
    if active == nil then return end
    local player = g_localPlayer
    if not canContinue(player) or not updateSpot(player) then
        M.cancel()
        return
    end
    showGhost()
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        local text = active.reason ~= nil and g_i18n:getText("ads_drum_place_blocked")
            or ADS_OilBarrels.getDrumText(ADS_OilBarrels.getTransferContents(nil, active.trolley, ADS_OilBarrels.MODE_GROUND))
        ADS_Hud.showHandActionContext(text, ICON, InputAction.ACTIVATE_HANDTOOL, g_i18n:getText("ads_barrel_ground_action"))
    end
end

--- The click: sets the drum down, or refuses a blocked spot and goes on.
function M.confirm()
    if active == nil then return false end
    if not updateSpot(g_localPlayer) or active.reason ~= nil then
        print(string.format("ADS: oil dispenser - no place for the drum here (%s)", tostring(active.reason)))
        ADS_ServicePointHud.playDenied()
        return false
    end
    local trolley, x, z = active.trolley, active.x, active.z
    M.cancel()
    ADS_OilBarrels.requestGroundUnload(trolley, x, z)
    return true
end

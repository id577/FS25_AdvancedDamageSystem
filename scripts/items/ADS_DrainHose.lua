-- ==========================================================
--                  VEHICLE SERVICE DRAIN HOSE
-- ==========================================================
-- Large self-propelled harvesters and mowers use captive service hoses.
-- Catalog declarations select per-fluid exceptions to the class default.
-- Native hand-tool loading/possession owns the grip. The server reserves one
-- hose per fluid, validates the carrier and meters it through ADS_FieldDrain.
-- Switching tools, leaving range, starting the machine or returning the hose
-- closes it. Connections are transient; fluid and waste keep their normal
-- save/network lifecycle. The look-aligned grip lifts while the cap opens.
-- Remote operators send changed look rays only during a pour. The server
-- validates the ray, repeats the surface test and relays the ray to observers.
-- Clients animate the hose, cap and keeper
-- and play the canister pour loop for the active fluid. R returns the tool
-- through player input; a primary click on its HUD pickup point also returns it.
-- The local action card names the fluid and follows the synchronized valve state.
-- A focused return marker owns the click and replaces the card.
-- Model setup waits for both detached hoses and in-progress pickups to clear.

ADS_DrainHose = ADS_DrainHose or {}
local M = ADS_DrainHose
local SPEC = "spec_" .. g_currentModName .. ".adsDrainHose"
local FILENAME = g_currentModDirectory .. "objects/drainHose/drainHose.xml"
local tools, reservations = {}, {}
local POUR_LOOP_ACTIVE, POUR_LOOP_STOP = {active = true, loops = 0}, {active = false}

local function config()
    return ADS_Config.SERVICE_POINTS.DRAIN_HOSE
end

function M.getSpec(tool)
    return tool ~= nil and not tool.isDeleted and tool[SPEC] or nil
end

function M.getReturnBlockKey(tool, player)
    local spec = M.getSpec(tool)
    if spec == nil or player == nil or tool:getCarryingPlayer() ~= player
        or player:getHeldHandTool() ~= tool or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() then return "ads_service_point_unavailable" end
    local _, offset = M.getOffset(spec.vehicle, spec.key)
    if offset == nil or not ADS_ServicePoints.canAccess(spec.vehicle, player) then return "ads_service_point_unavailable" end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not ADS_ServicePoints.isDrainWithinReach(spec.vehicle, offset, px, py, pz) then
        return "ads_service_point_unavailable"
    end
end

function M.handleReturnInput(player, value)
    local tool = player ~= nil and player:getHeldHandTool() or nil
    local spec = M.getSpec(tool)
    if spec == nil then return false end
    if value > 0 and not spec.returnRequested then
        spec.returnRequested = true
        ADS_DrainHoseEvent.send(spec.vehicle, spec.key, "return")
    end
    return true
end

local function updatePourSound(tool, spec, active)
    if ADS_Audio == nil or ADS_Audio.updateLoop == nil then return end
    local soundId = active and (spec.key == "coolant" and "tool.canister.pourCoolant" or "tool.canister.pourOil") or nil
    if soundId ~= spec.pourSoundId then
        if spec.pourSoundId ~= nil then ADS_Audio.updateLoop(tool, spec.pourSoundId, POUR_LOOP_STOP) end
        spec.pourSoundId = soundId
    end
    if soundId ~= nil then ADS_Audio.updateLoop(tool, soundId, POUR_LOOP_ACTIVE) end
end

function M.hasHose(vehicle, key)
    return vehicle ~= nil and not vehicle.isDeleted and ADS_VehicleProfile.getHasDrainHose(vehicle, key) == true
        and ADS_Consumables.isConsumableApplicable(vehicle, key)
end

function M.hasHoses(vehicle)
    if vehicle == nil then return false end
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil
    local mower = ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) ~= nil
    local implement = header or mower and vehicle.spec_AdvancedDamageSystemImplement ~= nil
    local keys = implement and ADS_ServicePoints.HEADER_FLUID_KEYS or ADS_ServicePoints.DRAIN_KEYS
    for _, key in ipairs(keys) do
        if M.hasHose(vehicle, key) then return true end
    end
    return mower and not implement and M.hasHose(vehicle, "gearOil")
end

function M.getOffset(vehicle, key)
    if not M.hasHose(vehicle, key) then return nil end
    return ADS_ServicePoints.getDrainInteractionOffset(vehicle, key)
end

function M.getTool(vehicle, key)
    for tool in pairs(tools) do
        local spec = tool[SPEC]
        if not tool.isDeleted and spec.vehicle == vehicle and spec.key == key then return tool end
    end
end

function M.isDetachedOrPending(vehicle, key)
    local slots = reservations[vehicle]
    return (slots ~= nil and slots[key] ~= nil) or M.getTool(vehicle, key) ~= nil
end

function M.isPourPoseReady(vehicle, key)
    local tool = M.getTool(vehicle, key)
    return tool ~= nil and tool[SPEC].capProgress >= 1
end

function M.getTakeBlockKey(vehicle, player, key)
    local _, offset = M.getOffset(vehicle, key)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or player:getIsHoldingHandTool() or player:getAreHandsHoldingObject()
        or offset == nil or not ADS_ServicePoints.canAccess(vehicle, player) then
        return "ads_service_point_unavailable"
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not ADS_ServicePoints.isDrainWithinReach(vehicle, offset, px, py, pz)
        or M.isDetachedOrPending(vehicle, key) then
        return "ads_service_point_unavailable"
    end
    return ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, key)
end

function M.isUsable(tool)
    local spec = tool ~= nil and tool[SPEC] or nil
    local player = tool ~= nil and tool:getCarryingPlayer() or nil
    local vehicle = spec ~= nil and spec.vehicle or nil
    if tool.isDeleted or vehicle == nil or vehicle.isDeleted or player == nil or player.isDeleted
        or player.rootNode == nil or player.rootNode == 0 or player:getIsInVehicle()
        or player:getHeldHandTool() ~= tool or not ADS_ServicePoints.canAccess(vehicle, player)
        or ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, spec.key) ~= nil then return false end
    local offset = M.getOffset(vehicle, spec.key)
    if offset == nil then return false end
    local x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, offset)
    local px, py, pz = getWorldTranslation(player.rootNode)
    local ray = spec.remoteRay
    if tool.isServer and ray ~= nil and (ray[1]-px)^2 + (ray[2]-py)^2 + (ray[3]-pz)^2 > config().AIM_ORIGIN_RANGE^2 then
        return false
    end
    return (x-px)^2 + (y-py)^2 + (z-pz)^2 <= config().LENGTH_METERS^2
end

local aimProbe = {distance = math.huge}
function aimProbe:hit(actor, x, y, z, distance, nx, ny, nz, subShapeIndex, shape)
    if distance > 0 and distance < self.distance then
        self.distance, self.x, self.y, self.z = distance, x, y, z
        self.actor, self.shape = actor, shape
    end
    return true
end

-- Keep world coordinates at engine precision. A 16-bit direction component
-- contributes less than 0.1 mm of error at maximum aiming distance.
function M.writeRay(streamId, ray)
    if not streamWriteBool(streamId, ray ~= nil) then return end
    for i = 1, 3 do streamWriteFloat32(streamId, ray[i]) end
    for i = 4, 6 do
        streamWriteUInt16(streamId, math.floor(math.max(-1, math.min(1, ray[i])) * 32767 + 32767.5))
    end
end

function M.readRay(streamId)
    if not streamReadBool(streamId) then return nil end
    local ray = {}
    for i = 1, 3 do ray[i] = streamReadFloat32(streamId) end
    for i = 4, 6 do ray[i] = streamReadUInt16(streamId) / 32767 - 1 end
    return ray
end

local function validRay(player, ray)
    if ray == nil or player.rootNode == nil or player.rootNode == 0 then return false end
    local x, y, z = getWorldTranslation(player.rootNode)
    return (ray[1]-x)^2 + (ray[2]-y)^2 + (ray[3]-z)^2 <= config().AIM_ORIGIN_RANGE^2
        and math.abs(ray[4]^2 + ray[5]^2 + ray[6]^2 - 1) < 0.001
end

local function changedRay(ray, x, y, z, dx, dy, dz)
    if ray == nil then return true end
    local limit = config().AIM_CHANGE_METERS^2
    return (ray[1]-x)^2 + (ray[2]-y)^2 + (ray[3]-z)^2 >= limit
        or ((ray[4]-dx)^2 + (ray[5]-dy)^2 + (ray[6]-dz)^2) * config().AIM_MAX_DISTANCE^2 >= limit
end

local function getRay(player, spec)
    if spec.remoteRay ~= nil then return unpack(spec.remoteRay) end
    return player:getLookRay()
end

local function resolveAim(spec, x, y, z, dx, dy, dz)
    aimProbe.distance = math.huge
    local mask = CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        + CollisionFlag.ROAD + CollisionFlag.VEHICLE + CollisionFlag.DYNAMIC_OBJECT
    raycastAll(x, y, z, dx, dy, dz, config().AIM_MAX_DISTANCE, "hit", aimProbe, mask, false, true)
    spec.aimPoint, spec.bungPallet, spec.bungSocket = nil, nil, nil
    if aimProbe.distance < math.huge then
        spec.aimPoint = {aimProbe.x, aimProbe.y, aimProbe.z}
        -- A drum takes the stream through its large bung, wherever on it the player looks.
        -- The server does the same, so the intake test sees this stream too.
        local pallet, index = ADS_OilDrainCart.getWasteDrumAt(aimProbe.actor, aimProbe.shape, aimProbe.x, aimProbe.y, aimProbe.z)
        spec.bungPallet, spec.bungSocket = pallet, ADS_DrumBung.getSocket(pallet, index)
        if spec.bungSocket ~= nil then spec.aimPoint = {getWorldTranslation(spec.bungSocket.node)} end
    end
end

function M.setAimServer(tool, player, ray)
    local spec = M.getSpec(tool)
    if spec == nil or player == nil or player.isDeleted or player:getHeldHandTool() ~= tool
        or tool:getCarryingPlayer() ~= player or not ADS_FieldDrain.isActive(spec.vehicle, spec.key)
        or not validRay(player, ray) then return false end
    -- Coalesce inputs. Only the normal aim tick performs physics queries.
    spec.remoteRay = ray
    return true
end

local function updateAimPoint(tool, spec, player, dt, active)
    spec.aimElapsed = spec.aimElapsed + dt
    spec.sendElapsed = spec.sendElapsed + dt
    if spec.aimElapsed < config().AIM_UPDATE_MS then return end
    spec.aimElapsed = spec.aimElapsed % config().AIM_UPDATE_MS
    local x, y, z, dx, dy, dz = getRay(player, spec)
    if x == nil then return end
    resolveAim(spec, x, y, z, dx, dy, dz)
    if not active or spec.sendElapsed < config().AIM_SEND_MS
        or not (tool.isServer or player == g_localPlayer)
        or not changedRay(spec.sentRay, x, y, z, dx, dy, dz) then return end
    spec.sendElapsed = 0
    spec.sentRay = {x, y, z, dx, dy, dz}
    if tool.isServer then
        tool:raiseDirtyFlags(spec.aimDirtyFlag)
    else
        ADS_DrainHoseEvent.send(spec.vehicle, spec.key, "aim", spec.sentRay, tool)
    end
end

--- Shared pose for the visible model and the server's intake test. The
--- idle end (+Z) looks toward the player's look ray. During a pour, the
--- grip rises and the short pressure arc ends above the aimed surface.
local function getHeldPose(tool, spec)
    local player = tool:getCarryingPlayer()
    if player == nil then return nil end
    local x, y, z, dx, dy, dz = getRay(player, spec)
    if x == nil then return nil end
    local pose = config()
    local horizontal = math.sqrt(dx * dx + dz * dz)
    local rx, rz = 1, 0
    if horizontal > 0.0001 then rx, rz = -dz / horizontal, dx / horizontal end
    local ux, uy, uz = -rz * dy, rz * dx - rx * dz, rx * dy
    local progress = spec.capProgress * spec.capProgress * (3 - 2 * spec.capProgress)
    local drop = pose.GRIP_DROP - pose.POUR_LIFT_METERS * progress
    local gx = x + dx * pose.GRIP_FORWARD + rx * pose.GRIP_SIDE * (1 - progress) - ux * drop
    local gy = y + dy * pose.GRIP_FORWARD - uy * drop
    local gz = z + dz * pose.GRIP_FORWARD + rz * pose.GRIP_SIDE * (1 - progress) - uz * drop
    local fx, fy, fz = x + dx * pose.AIM_DISTANCE - gx, y + dy * pose.AIM_DISTANCE - gy,
        z + dz * pose.AIM_DISTANCE - gz
    local length = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / length, fy / length, fz / length
    -- Over a drum the end comes from the right, like the other tools (ADS_DrumBung).
    local tx, ty, tz = dx, dy, dz
    if spec.bungSocket ~= nil and horizontal > 0.0001 then
        local bung = ADS_Config.HAND_TOOLS.DRUM_BUNG.HOSE
        local level = math.cos(math.rad(bung.SPOUT_PITCH))
        tx, tz = ADS_DrumBung.turnToSide(dx / horizontal, dz / horizontal, bung.SIDE)
        tx, ty, tz = tx * level, math.sin(math.rad(bung.SPOUT_PITCH)), tz * level
    end
    fx, fy, fz = fx + (tx - fx) * progress, fy + (ty - fy) * progress, fz + (tz - fz) * progress
    length = math.sqrt(fx * fx + fy * fy + fz * fz)
    fx, fy, fz = fx / length, fy / length, fz / length
    -- Orthonormal model axes match setDirection's +Z forward, +Y up.
    local sx, sy, sz = uy * fz - uz * fy, uz * fx - ux * fz, ux * fy - uy * fx
    length = math.sqrt(sx * sx + sy * sy + sz * sz)
    sx, sy, sz = sx / length, sy / length, sz / length
    ux, uy, uz = fy * sz - fz * sy, fz * sx - fx * sz, fx * sy - fy * sx
    if spec.aimPoint ~= nil then
        -- Put the end of the short pressure arc above the aimed surface.
        -- The remaining fall goes straight into that point, including a pan.
        local travel = pose.EXIT_SPEED * pose.ARC_TIME
        local gravity = ADS_Config.HAND_TOOLS.POUR_STREAM.GRAVITY
        local ax = spec.aimPoint[1] - fx * travel - sx * spec.outletX - ux * spec.outletY - fx * spec.outletZ
        local ay = spec.aimPoint[2] + pose.POUR_CLEARANCE_METERS + 0.5 * gravity * pose.ARC_TIME^2
            - fy * travel - sy * spec.outletX - uy * spec.outletY - fy * spec.outletZ
        local az = spec.aimPoint[3] - fz * travel - sz * spec.outletX - uz * spec.outletY - fz * spec.outletZ
        gx, gy, gz = gx + (ax - gx) * progress, gy + (ay - gy) * progress, gz + (az - gz) * progress
    end
    return gx, gy, gz, fx, fy, fz, ux, uy, uz, sx, sy, sz
end

function M.getOutletPosition(vehicle, key)
    local tool = M.getTool(vehicle, key)
    if tool == nil then return nil end
    local spec = tool[SPEC]
    if tool.isServer then
        local x, y, z, fx, fy, fz, ux, uy, uz, sx, sy, sz = getHeldPose(tool, spec)
        if x == nil then return nil end
        return x + sx * spec.outletX + ux * spec.outletY + fx * spec.outletZ,
            y + sy * spec.outletX + uy * spec.outletY + fy * spec.outletZ,
            z + sz * spec.outletX + uz * spec.outletY + fz * spec.outletZ, fx, fy, fz
    end
    local x, y, z = getWorldTranslation(spec.outlet)
    local dx, dy, dz = localDirectionToWorld(spec.outlet, 0, 0, 1)
    return x, y, z, dx, dy, dz
end

local function onLoaded(_, tool, state, args)
    local slots = reservations[args.vehicle]
    local valid = slots ~= nil and slots[args.key] == args
    if valid then
        slots[args.key] = nil
        if next(slots) == nil then reservations[args.vehicle] = nil end
    end
    if state ~= HandToolLoadingState.OK or tool == nil or not valid
        or M.getTakeBlockKey(args.vehicle, args.player, args.key) ~= nil
        or not args.player:getCanPickupHandTool(tool) then
        if tool ~= nil then tool:delete() end
        return
    end
    local spec = tool[SPEC]
    spec.vehicle, spec.key = args.vehicle, args.key
    tool:setHolder(args.player, true)
    tool:register()
    tool:raiseActive()
    if args.player == g_localPlayer then
        spec.equipPending = false
        args.player:setCurrentHandTool(tool)
    end
end

function M.handleRequestServer(vehicle, key, action, player, ray)
    if g_server == nil or player == nil or vehicle == nil or not M.hasHose(vehicle, key) then return false end
    if action == "take" then
        if M.getTakeBlockKey(vehicle, player, key) ~= nil then return false end
        local args = {vehicle = vehicle, key = key, player = player}
        reservations[vehicle] = reservations[vehicle] or {}
        reservations[vehicle][key] = args
        local data = HandToolLoadingData.new()
        data:setFilename(FILENAME)
        data:setOwnerFarmId(player.farmId)
        data:setIsSaved(false)
        data:setCanBeDropped(false)
        data:setIsRegistered(false)
        data:load(onLoaded, M, args)
        return true
    end
    local tool = M.getTool(vehicle, key)
    if tool == nil or tool:getCarryingPlayer() ~= player or player:getHeldHandTool() ~= tool then return false end
    if action == "return" then tool:delete(); return true end
    if action ~= "toggle" then return false end
    if ADS_FieldDrain.isActive(vehicle, key) then return ADS_FieldDrain.closeFlowServer(vehicle, key) end
    if not M.isUsable(tool) then return false end
    local spec = tool[SPEC]
    if player ~= g_localPlayer then
        if not validRay(player, ray) then return false end
        spec.remoteRay = ray
        resolveAim(spec, unpack(ray))
    end
    if ADS_FieldDrain.startHoseServer(vehicle, key, player) then return true end
    spec.remoteRay = nil
    return false
end

-- ==========================================================
--                     HAND TOOL LIFECYCLE
-- ==========================================================

function M:onLoad()
    local function node(name) return I3DUtil.indexToObject(self.components, name, self.i3dMappings) end
    self[SPEC] = {key = "", outlet = node("drainOutlet"), attach = node("hoseAttach"),
        cap = node("capPivot"), tether = node("capTether"), timer = 0, capProgress = 0, equipPending = true, aimElapsed = config().AIM_UPDATE_MS}
    local spec = self[SPEC]
    spec.aimDirtyFlag = self:getNextDirtyFlag()
    spec.sendElapsed = config().AIM_SEND_MS
    spec.body = node("drainHoseEnd")
    spec.outletX, spec.outletY, spec.outletZ = getTranslation(spec.outlet)
    tools[self] = true
    spec.showVisuals = self.isClient and not ADS_Utils.isHeadlessServer()
    if spec.showVisuals and ADS_Audio ~= nil then
        self.adsAudioToolKind = "canister"
        ADS_Audio.loadToolSamples(self)
    end
end

function M:onDelete()
    local spec = self[SPEC]
    if self.isServer and spec.vehicle ~= nil then ADS_FieldDrain.closeFlowServer(spec.vehicle, spec.key) end
    if spec.showVisuals then
        updatePourSound(self, spec, false)
        if ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    end
    if spec.cable ~= nil then ADS_Cables.deleteCable(spec.cable) end
    tools[self] = nil
end

function M:onHeldStart()
    self[SPEC].wasHeld = true
    self:raiseActive()
end

function M:onHeldEnd()
    local spec = self[SPEC]
    spec.toggleEventId = nil
    if spec.showVisuals then updatePourSound(self, spec, false) end
    if self.isServer and spec.vehicle ~= nil then ADS_FieldDrain.closeFlowServer(spec.vehicle, spec.key) end
    self:raiseActive()
end

function M:onWriteStream(streamId, connection)
    local spec = self[SPEC]
    NetworkUtil.writeNodeObject(streamId, spec.vehicle)
    streamWriteString(streamId, spec.key)
    M.writeRay(streamId, spec.sentRay)
end

function M:onReadStream(streamId, connection)
    local spec = self[SPEC]
    spec.vehicleId = NetworkUtil.readNodeObjectId(streamId)
    spec.key = streamReadString(streamId)
    spec.observerRay = M.readRay(streamId)
    self:raiseActive()
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.aimDirtyFlag)
        and g_currentMission.connectionsToPlayer[connection] ~= self:getCarryingPlayer()) then
        M.writeRay(streamId, spec.sentRay)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() and streamReadBool(streamId) then
        self[SPEC].observerRay = M.readRay(streamId)
    end
end

local function updateHosePrompt(tool, spec, active)
    if not spec.toggleEventId or not spec.vehicle or spec.vehicle.isDeleted or not tool:getIsActiveForInput(true) then return end
    local returning = ADS_ServicePointHud and ADS_ServicePointHud.isDrainHoseReturnFocused(tool)
    local key = returning and "ads_drain_hose_return" or active and "ads_drain_hose_close" or "ads_drain_hose_open"
    if spec.promptKey ~= key then
        spec.promptKey, spec.promptTitle = key, g_i18n:getText(key)
        g_inputBinding:setActionEventText(spec.toggleEventId, spec.promptTitle)
    end
    if returning or not ADS_Hud or not ADS_Hud.showHandActionContext then return end
    if not spec.fluidName then
        local nameKey = ADS_PlayerWorkshop.STOCK_NAME_KEYS[spec.key]
        if not nameKey then return end
        spec.fluidName = g_i18n:getText(ADS_Consumables.getConsumableNameKey(spec.vehicle, spec.key, nameKey))
    end
    ADS_Hud.showHandActionContext(spec.fluidName, "images/icons/service/radial/oilDrainHose.dds",
        InputAction.ACTIVATE_HANDTOOL, spec.promptTitle)
end

function M:onRegisterActionEvents()
    self[SPEC].toggleEventId = nil
    if not self:getIsActiveForInput(true) then return end
    -- Press and release: a nearby door or gate holds the press-only setup, and the
    -- input refuses a second one. Without it the hose could not be opened there.
    local _, id = self:addActionEvent(InputAction.ACTIVATE_HANDTOOL, self, M.onToggle,
        true, true, false, true, nil)
    if id ~= nil then
        self[SPEC].toggleEventId, self[SPEC].promptKey = id, nil
        g_inputBinding:setActionEventText(id, g_i18n:getText("ads_drain_hose_toggle"))
        g_inputBinding:setActionEventTextPriority(id, GS_PRIO_VERY_HIGH)
    end
end

function M:onToggle(_, value)
    local spec = self[SPEC]
    if value <= 0 or spec.vehicle == nil then return end
    if ADS_ServicePointHud ~= nil and ADS_ServicePointHud.handleDrainHoseClick(self) then return end
    local ray
    if not self.isServer and not ADS_FieldDrain.isActive(spec.vehicle, spec.key) then
        ray = {g_localPlayer:getLookRay()}
        if ray[1] == nil then return end
        spec.sentRay, spec.sendElapsed = ray, 0
    end
    ADS_DrainHoseEvent.send(spec.vehicle, spec.key, "toggle", ray)
end

local function capPhase(progress, first, last)
    local t = math.min(1, math.max(0, (progress - first) / (last - first)))
    return t * t * (3 - 2 * t)
end

local function updateCap(spec)
    local progress = spec.capProgress
    if spec.lastCapPose == progress then return end
    spec.lastCapPose = progress

    -- Pull clear of the 8 mm thread before swinging the cap beside the outlet.
    local pose = config().OPEN_CAP_OFFSET
    local pull = capPhase(progress, 0, 0.26)
    local slide = capPhase(progress, 0.26, 0.66)
    local swing = capPhase(progress, 0.66, 1)
    local dx = pose[1] * slide
    local dz = 0.010 * (pull - swing) + pose[3] * swing
    setTranslation(spec.cap, 0.001 + dx, pose[2] * slide, 0.083 + dz)
    setRotation(spec.cap, 0, config().OPEN_CAP_ANGLE * swing, 0)

    -- The keeper starts at the collar, 14 mm behind the cap stud. Flatten
    -- the arch as the stud moves away and keep both ends on their anchors.
    local span = math.sqrt(dx * dx + (0.014 + dz) ^ 2)
    local rise = math.sqrt(math.max(0.10, 1 - (span * span - 0.014 ^ 2) / 0.038 ^ 2))
    setRotation(spec.tether, 0, math.atan2(dx, 0.014 + dz), 0)
    setScale(spec.tether, 1, rise, span / 0.014)
end

local function updateVisuals(tool, spec, active)
    -- Per-frame pose is necessary: the held end must track the camera and
    -- the smooth lift, including the gravity stream's moving origin.
    local x, y, z, fx, fy, fz, ux, uy, uz = getHeldPose(tool, spec)
    if x ~= nil then
        local parent = getParent(spec.body)
        setTranslation(spec.body, worldToLocal(parent, x, y, z))
        fx, fy, fz = worldDirectionToLocal(parent, fx, fy, fz)
        ux, uy, uz = worldDirectionToLocal(parent, ux, uy, uz)
        setDirection(spec.body, fx, fy, fz, ux, uy, uz)
    end
    if spec.cable == nil and spec.vehicle ~= nil and not spec.vehicle.isDeleted then
        spec.cable = ADS_Cables.createCable({kind = ADS_Cables.KIND.HOSE, length = config().LENGTH_METERS,
            adaptive = true, getStart = function()
                local offset = M.getOffset(spec.vehicle, spec.key)
                if offset ~= nil then return ADS_ServicePoints.getOffsetPosition(spec.vehicle, offset) end
            end,
            getEnd = function() return getWorldTranslation(spec.attach) end,
            getEndDirection = function() return localDirectionToWorld(spec.attach, 0, 0, 1) end,
            getFloorIgnoreObjects = function() return spec.vehicle, tool end})
    end
    if active and spec.bungSocket ~= nil and tool:getIsHeld() then ADS_DrumBung.hold(spec.bungPallet, spec.bungSocket) end
    updatePourSound(tool, spec, active and spec.capProgress >= 1 and tool:getIsHeld())
    updateCap(spec)
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if spec.vehicleId ~= nil then
        spec.vehicle = NetworkUtil.getObject(spec.vehicleId)
        if spec.vehicle ~= nil then spec.vehicleId = nil end
    end
    local player = self:getCarryingPlayer()
    if spec.equipPending and player ~= nil and player == g_localPlayer and self:getIsSynchronized() then
        spec.equipPending = false
        player:setCurrentHandTool(self)
    end
    local active = spec.vehicle ~= nil and ADS_FieldDrain.isActive(spec.vehicle, spec.key)
    if spec.showVisuals and player ~= nil and player == g_localPlayer and player:getHeldHandTool() == self then
        updateHosePrompt(self, spec, active)
    end
    if not self.isServer then
        spec.remoteRay = player ~= g_localPlayer and spec.observerRay or nil
    end
    if not active and self.isServer then
        spec.remoteRay = nil
        if spec.sentRay ~= nil then
            spec.sentRay = nil
            self:raiseDirtyFlags(spec.aimDirtyFlag)
        end
    end
    if player ~= nil and self:getIsHeld() and (spec.showVisuals or active or player == g_localPlayer) then
        updateAimPoint(self, spec, player, dt, active)
    end
    spec.timer = spec.timer + dt
    if self.isServer and spec.timer >= config().CHECK_MS then
        spec.timer = spec.timer % config().CHECK_MS
        if spec.wasHeld and not M.isUsable(self) then self:delete(); return end
        if player == nil or player.isDeleted or (spec.vehicle ~= nil and spec.vehicle.isDeleted) then
            self:delete()
            return
        end
    end
    local target = active and 1 or 0
    local step = dt / config().CAP_DURATION_MS
    spec.capProgress = target > spec.capProgress and math.min(target, spec.capProgress + step)
        or math.max(target, spec.capProgress - step)
    if spec.showVisuals and spec.vehicle ~= nil then updateVisuals(self, spec, active) end
    -- A captive tool must notice switching and disconnection even while unheld.
    self:raiseActive()
end

function M.prerequisitesPresent()
    return true
end

function M.registerEventListeners(handToolType)
    for _, name in ipairs({"onLoad", "onDelete", "onHeldStart", "onHeldEnd", "onUpdate",
        "onRegisterActionEvents", "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(handToolType, name, M)
    end
end

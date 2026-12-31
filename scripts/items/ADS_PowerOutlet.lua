-- ==========================================================
--                       POWER OUTLET
-- Each wall, post, truck or generator socket can hold one lead. The server validates
-- player requests and releases the lead when either end is
-- invalid. Only occupied outlets need periodic checks.
-- A connected outlet saves the vehicle's persistent ID. At mission
-- start the server restores the connection and synchronizes the endpoints.
-- Retry unresolved vehicle IDs and equipment briefly on the existing socket timer.
-- A lead still in the player's hand only lives in the current session.
-- Outlets play the tool pickup and connection click in
-- live interactions. A single wall or post uses placeable.powerOutlet#plugMount.
-- Multi-outlet models use one powerOutlet.socket per position, left to right.
-- Each socket owns its lead, visuals and dirty flag. The placeable owns
-- access and network identity. Each placeable has one wrench point and
-- can only be packed when every socket is free.
-- The vehicle end is selected by aiming at the body. Player reach uses
-- the vehicle bounds. Cable length uses the edited heater socket or
-- the nominal underbody center on vehicles without a custom position.
-- Either end can disconnect the lead from the expected vehicle if the
-- player has access to that end and can reach it.
-- The HUD can preview an exposed truck socket from the opposite side.
-- Installation boxes select a wall block or a floor post with 1, 3 or 5 sockets.
-- Wall outlets use ADS_WallMount with a snap height within plug reach.
-- The post ignores the construction footprint and building shapes during
-- placement. Its physical collider remains active after purchase.
-- Optional visual nodes are mapped by NODE_PATHS below.
-- Workshop appliances bring their own cords. ADS_MainsCord owns those
-- connections. All leads stay attached as the equipment moves or the
-- supply switches off. Settle MC-60 recharge and clamp output under the old
-- supply before switching. The vehicle heater only runs while parked and powered.
-- getLoadKW reads the live demand of one socket on the server.
-- A generator can also request demand over the elapsed fuel interval.
-- Register the vehicle lead for grid metering separately from appliance
-- cords. Thermal settles the last heated interval before releasing it.
-- ==========================================================

ADS_PowerOutlet = ADS_PowerOutlet or {}
local M = ADS_PowerOutlet
local MAX_SOCKETS = 5
local SOCKET_BITS = 3
local WALL_CLEARANCE_M = 0.008

local NODE_PATHS = {
    node = "plugMount",
    lid = "lid",
    plug = "plug",
    cableAttach = "cableAttach",
    endPlug = "endPlug",
    endCableAttach = "endCableAttach"
}

M.outlets = {}
M.activeOutlets = {}
local heldOutlets = {}
local connectedOutlets = {}
local generatorOutlets = {}
local elapsed = 0

-- Multi-outlet placeables and generators share their owner's permissions,
-- lifetime and network identity without sharing the state of their sockets.
function M.getSocketOwner(outlet)
    local state = outlet ~= nil and outlet.adsPowerOutlet
    return state and (state.generator or state.bank) or outlet
end

function M.getSocketSlot(outlet)
    local state = outlet.adsPowerOutlet
    return state.generatorSlot or state.bankSlot
end

function M.isGeneratorSocket(outlet)
    return outlet.adsPowerOutlet.generator ~= nil
end

function M.getGeneratorOutlet(generator, slot)
    local sockets = generatorOutlets[generator]
    return sockets ~= nil and sockets[slot] or nil
end

-- Keep both existing formats: a single object ID, or zero + generator ID
-- + one bit. A second zero identifies a bank even before its owner arrives.
function M.writeSocketReference(streamId, outlet)
    local state = outlet.adsPowerOutlet
    if state.bank ~= nil then
        NetworkUtil.writeNodeObjectId(streamId, 0)
        NetworkUtil.writeNodeObjectId(streamId, 0)
        NetworkUtil.writeNodeObject(streamId, state.bank)
        streamWriteUIntN(streamId, state.bankSlot - 1, SOCKET_BITS)
    elseif state.generator ~= nil then
        NetworkUtil.writeNodeObjectId(streamId, 0)
        NetworkUtil.writeNodeObject(streamId, state.generator)
        streamWriteBool(streamId, state.generatorSlot == 2)
    else
        NetworkUtil.writeNodeObject(streamId, outlet)
    end
end

function M.readSocketReferenceId(streamId)
    local id = NetworkUtil.readNodeObjectId(streamId)
    if id ~= 0 then return id end
    id = NetworkUtil.readNodeObjectId(streamId)
    if id ~= 0 then return id, streamReadBool(streamId) and 2 or 1 end
    id = NetworkUtil.readNodeObjectId(streamId)
    return id, streamReadUIntN(streamId, SOCKET_BITS) + 1, true
end

function M.resolveSocketReference(id, slot, isBank)
    local object = NetworkUtil.getObject(id)
    if object == nil then return end
    local state = object.adsPowerOutlet
    if isBank then
        local sockets = state ~= nil and state.sockets
        return sockets and sockets[slot] or nil
    end
    if slot ~= nil then return M.getGeneratorOutlet(object, slot) end
    if state ~= nil and state.sockets == nil then return object end
end

function M.readSocketReference(streamId)
    return M.resolveSocketReference(M.readSocketReferenceId(streamId))
end

local function isUsable(object)
    return object ~= nil and not object.isDeleted and not object.isDeleting
        and not object.markedForDeletion and object.rootNode ~= nil and object.rootNode ~= 0
end

local function hasNode(node)
    return node ~= nil and node ~= 0 and entityExists(node)
end

local function isOnFoot(player)
    return isUsable(player) and not player:getIsInVehicle()
end

local function hasFreeHands(player)
    return player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
end

local function canAccess(object, player)
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    return access ~= nil and access:canPlayerAccess(object, player)
end

local function inRange(node, limit, x, y, z)
    if node == nil or node == 0 or x == nil then return false end
    local nx, ny, nz = getWorldTranslation(node)
    local dx, dy, dz = x - nx, y - ny, z - nz
    return dx * dx + dy * dy + dz * dz <= limit * limit
end

local function isParked(vehicle)
    return not vehicle:getIsMotorStarted()
        and math.abs(vehicle:getLastSpeed()) <= ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
end

local function isSupported(vehicle)
    return isUsable(vehicle) and vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle:getIsADSExcluded()
end

local function canReachVehicle(player, vehicle, reach)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, getWorldTranslation(player.rootNode))
    return distance ~= nil and distance <= reach
end

function M.getVehiclePosition(vehicle)
    if not isUsable(vehicle) then return end
    return ADS_ServicePoints.getOffsetPosition(vehicle, ADS_ServicePoints.getHeaterSocketOffset(vehicle))
end

function M.getHeldOutlet(player)
    return heldOutlets[player]
end

function M.getConnectedOutlet(vehicle)
    return connectedOutlets[vehicle]
end

local function refreshView(placeable)
    if placeable.isClient and not ADS_Utils.isHeadlessServer() and ADS_PowerOutletView ~= nil then
        ADS_PowerOutletView.refresh(placeable)
    end
end

local function setEnds(placeable, holder, vehicle, pendingId, pendingIsVehicle)
    local state = placeable.adsPowerOutlet
    if state.holder ~= nil and heldOutlets[state.holder] == placeable then heldOutlets[state.holder] = nil end
    if state.vehicle ~= nil and connectedOutlets[state.vehicle] == placeable then
        if placeable.isServer and ADS_Electricity ~= nil then ADS_Electricity.disconnect(state.vehicle) end
        connectedOutlets[state.vehicle] = nil
    end
    state.holder, state.vehicle = holder, vehicle
    state.pendingObjectId, state.pendingIsVehicle = pendingId, pendingIsVehicle
    if holder ~= nil then heldOutlets[holder] = placeable end
    if vehicle ~= nil then
        connectedOutlets[vehicle] = placeable
        if placeable.isServer and ADS_Electricity ~= nil then ADS_Electricity.connect(vehicle, placeable) end
    end
    if holder ~= nil or vehicle ~= nil or pendingId ~= nil then
        M.activeOutlets[placeable] = true
    else
        M.activeOutlets[placeable] = nil
    end
    if M.outlets[placeable] then refreshView(placeable) end
end

function M.canHoldLead(player)
    local players = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    return isOnFoot(player) and players ~= nil and players:getPlayerByRootNode(player.rootNode) == player
        and hasFreeHands(player)
end

function M.isInReach(object, player, node, reach)
    return isOnFoot(player) and canAccess(M.getSocketOwner(object), player)
        and inRange(node, reach or ADS_Config.ENGINE_BLOCK_HEATER.REACH_M, getWorldTranslation(player.rootNode))
end

function M.isSocketExposed(state)
    return state.mobile == nil or state.exterior or state.mobile:adsGetIsDailyServiceBayOpen(2)
end

function M.isSocketBackFacing(state, player)
    -- The SU-400 socket faces out from the left panel. The Daily's recessed
    -- mount faces along the vehicle, so use the right bay's side instead.
    if state.exterior then
        local _, _, z = worldToLocal(state.node, getWorldTranslation(player.rootNode))
        return z <= 0
    elseif state.mobile ~= nil then
        local x = worldToLocal(state.mobile.rootNode, getWorldTranslation(player.rootNode))
        return x >= 0
    end
    return false
end

local function canApproachSocket(placeable, player, preview)
    local state = placeable.adsPowerOutlet
    if not M.outlets[placeable] or (state.generator ~= nil and not hasNode(state.node))
        or not M.isInReach(placeable, player, state.node) then return false end
    if preview and not M.isSocketExposed(state) then return false end
    return M.isSocketBackFacing(state, player) == preview
end

function M.canUseSocket(placeable, player)
    return canApproachSocket(placeable, player, false)
end

-- HUD query for sockets whose body hides the interaction on the wrong side.
function M.canPreviewSocket(placeable, player)
    return canApproachSocket(placeable, player, true)
end

-- The truck carries its own service supply. A parked generator accepts a
-- lead whether its diesel engine is running or switched off.
local function sourceReady(state)
    local generator = state.generator
    if generator ~= nil then
        return hasNode(state.node) and math.abs(generator:getLastSpeed()) <= ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
    end
    local truck = state.mobile
    -- A mounted service body must also stop supplying when its carrier moves.
    return truck == nil or (M.isSocketExposed(state)
        and math.abs(truck:getLastSpeed(true)) <= ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD)
end

local function heaterInRange(state, vehicle)
    return inRange(state.node, ADS_Config.ENGINE_BLOCK_HEATER.CABLE_LENGTH_M, M.getVehiclePosition(vehicle))
end

local function canSupply(state, vehicle)
    if state.mobile == vehicle or state.generator == vehicle or not sourceReady(state) then return false end
    if not ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then return false, "ads_outlet_no_heater" end
    return isParked(vehicle) and heaterInRange(state, vehicle)
end

local function hasValidConnection(outlet, vehicle)
    local state = outlet.adsPowerOutlet
    return isSupported(vehicle) and state.mobile ~= vehicle and state.generator ~= vehicle
        and (state.generator == nil or (hasNode(state.node) and hasNode(vehicle.rootNode)))
        and ADS_VehicleProfile.hasEngineBlockHeater(vehicle) and heaterInRange(state, vehicle)
end

function M.getIsPowered(outlet)
    if not M.outlets[outlet] or not isUsable(M.getSocketOwner(outlet)) then return false end
    local state = outlet.adsPowerOutlet
    if state.generator ~= nil then return state.powered end
    return sourceReady(state)
end

local function canRequest(placeable, player, action, vehicle, atOutlet, preview)
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    local owner = M.getSocketOwner(placeable)
    if not config.ENABLED or not M.outlets[placeable] or not isUsable(owner)
        or not owner:getIsSynchronized() or not isOnFoot(player) then return false end

    local state = placeable.adsPowerOutlet
    if state.appliance ~= nil or state.pendingObjectId ~= nil or state.savedVehicleId ~= nil
        or owner == vehicle then return false end
    if action ~= "disconnect" and action ~= "return" and not sourceReady(state) then return false end
    local reach = config.REACH_M
    if action == "connect" then
        if state.holder ~= player or not hasFreeHands(player) or not canAccess(owner, player)
            or not isSupported(vehicle) or connectedOutlets[vehicle] ~= nil
            or not vehicle:getIsSynchronized() or not canAccess(vehicle, player)
            or not canReachVehicle(player, vehicle, reach)
            or not inRange(state.node, config.CABLE_LENGTH_M, getWorldTranslation(player.rootNode)) then return false end
        local allowed, warning = canSupply(state, vehicle)
        return allowed and not vehicle.spec_AdvancedDamageSystem.isCranking, warning
    end

    if action == "disconnect" then
        if vehicle == nil or state.vehicle ~= vehicle then return false end
        if atOutlet ~= true and isUsable(vehicle) and canAccess(vehicle, player)
            and canReachVehicle(player, vehicle, reach) then return true end
        return atOutlet ~= false and canApproachSocket(placeable, player, preview == true)
    end
    if not canApproachSocket(placeable, player, preview == true) then return false end
    if action == "take" then
        return state.holder == nil and state.vehicle == nil and heldOutlets[player] == nil and hasFreeHands(player)
            and (ADS_MainsCord == nil or ADS_MainsCord.getHeld(player) == nil)
    elseif action == "return" then
        return state.holder == player
    end
    return false
end

function M.canRequest(placeable, player, action, vehicle, atOutlet)
    return canRequest(placeable, player, action, vehicle, atOutlet == true)
end

function M.canPreviewRequest(placeable, player, action, vehicle)
    local state = placeable and placeable.adsPowerOutlet
    return state ~= nil and (state.exterior or state.mobile ~= nil) and action ~= "connect"
        and canRequest(placeable, player, action, vehicle, true, true)
end

local function markChanged(placeable)
    local state = placeable.adsPowerOutlet
    local owner = M.getSocketOwner(placeable)
    if state.mobile ~= nil or state.generator ~= nil then owner:raiseActive() end
    owner:raiseDirtyFlags(state.dirtyFlag)
end

local function retract(placeable)
    local state = placeable.adsPowerOutlet
    if state.vehicle ~= nil then ADS_Thermal.disconnectEngineBlockHeater(state.vehicle, placeable) end
    setEnds(placeable, nil, nil)
    markChanged(placeable)
end

local function canHeat(vehicle)
    return not vehicle.spec_AdvancedDamageSystem.isCranking and isParked(vehicle)
end

local function updateHeater(outlet, vehicle)
    local source = ADS_Thermal.getEngineBlockHeaterSource(vehicle)
    if canHeat(vehicle) and M.getIsPowered(outlet) then
        if source == nil then ADS_Thermal.connectEngineBlockHeater(vehicle, outlet) end
    elseif source == outlet then
        ADS_Thermal.disconnectEngineBlockHeater(vehicle, outlet)
    end
end

local function connectVehicle(placeable, vehicle, restoring)
    if restoring or placeable.adsPowerOutlet.generator ~= nil then
        if ADS_Thermal.getEngineBlockHeaterSource(vehicle) ~= nil then return false end
        updateHeater(placeable, vehicle)
    elseif not ADS_Thermal.connectEngineBlockHeater(vehicle, placeable) then
        return false
    end
    setEnds(placeable, nil, vehicle)
    markChanged(placeable)
    return true
end

--- The generator drives the power state independently of the physical lead.
function M.setPowered(outlet, powered)
    local state = outlet.adsPowerOutlet
    if state.generator == nil or state.powered == powered then return end
    local appliance = isUsable(state.appliance) and state.appliance or nil
    if outlet.isServer and appliance ~= nil then ADS_MainsCord.flushCharge(appliance) end
    state.powered = powered
    local vehicle = state.vehicle
    if outlet.isServer and vehicle ~= nil then
        if not powered then
            -- Settle heat through the switch-off instant before clearing the supply.
            ADS_Thermal.disconnectEngineBlockHeater(vehicle, outlet)
        elseif ADS_Config.ENGINE_BLOCK_HEATER.ENABLED and hasValidConnection(outlet, vehicle) then
            updateHeater(outlet, vehicle)
        end
    end
    if appliance ~= nil then
        if outlet.isServer then ADS_MainsCord.refreshChargeIndicator(appliance) end
        if outlet.isServer and powered then ADS_MainsCord.onSupplyRestored(appliance) end
        appliance:raiseActive()
    end
end

local function playConnectSound(placeable)
    local state = placeable.adsPowerOutlet
    if state.generator ~= nil or state.bank ~= nil then
        -- Multi-outlet owners have no single endPlug mapping. Play at this
        -- lead's free end, or at the generator socket for a mobile supply.
        ADS_Audio.playAt("world.generator.connect", state.bank ~= nil and state.endPlug or state.node)
        return
    end
    local owner = state.audioOwner or placeable
    if owner.adsAudio == nil then
        owner.adsAudioToolKind = "powerOutlet"
        ADS_Audio.loadToolSamples(owner)
    end
    ADS_Audio.play(owner, "tool.powerOutlet.connect")
end

-- Only confirmed actions on the host and live endpoint changes on clients
-- produce audio. A saved connection never passes through a player's hands.
local function playInteraction(placeable, previousHolder)
    if not placeable.isClient or ADS_Utils.isHeadlessServer() or ADS_Audio == nil then return end
    local state = placeable.adsPowerOutlet
    if state.holder ~= nil and state.holder == g_localPlayer and previousHolder ~= state.holder then
        ADS_Audio.play2D("ui.toolCase.take")
    elseif previousHolder ~= nil and state.vehicle ~= nil and state.endPlug ~= nil and state.endPlug ~= 0 then
        playConnectSound(placeable)
    end
end

-- ==========================================================
--                       APPLIANCE CORD
-- ==========================================================

function M.isFree(placeable)
    local state = placeable.adsPowerOutlet
    return state.appliance == nil and state.holder == nil and state.vehicle == nil
        and state.pendingObjectId == nil and state.savedVehicleId == nil
end

local function canConnectAppliance(placeable, player, preview)
    return placeable ~= nil and M.outlets[placeable] == true and M.getSocketOwner(placeable):getIsSynchronized()
        and M.isFree(placeable) and canApproachSocket(placeable, player, preview)
end

function M.canConnectAppliance(placeable, player)
    return canConnectAppliance(placeable, player, false)
end

function M.canPreviewApplianceConnection(placeable, player)
    return canConnectAppliance(placeable, player, true)
end

--- Check the physical reach before plugging in or retaining a connected cord.
--- Only a stretched generator lead can still have an elapsed charging interval.
function M.canFeedAppliance(placeable, appliance, node, length, connected)
    local owner = M.getSocketOwner(placeable)
    if not M.outlets[placeable] or not isUsable(owner) or not isUsable(appliance) or appliance == owner then return false end
    local state = placeable.adsPowerOutlet
    if state.generator ~= nil and not hasNode(state.node) then return false end
    if not connected and not sourceReady(state) then return false end
    local reachable = inRange(state.node, length, getWorldTranslation(node))
    if connected and state.generator ~= nil and not reachable then return false, true end
    return reachable
end

--- A held plug, a pending restore and an idle appliance all draw zero.
--- Query only the socket in use. No load polling or extra network state.
function M.getLoadKW(outlet, hours, previous)
    if outlet == nil or not outlet.isServer or not M.getIsPowered(outlet) then return 0 end
    local state = outlet.adsPowerOutlet
    if state.appliance ~= nil then
        return ADS_MainsCord.getLoadKW(state.appliance, outlet, hours, previous)
    end
    local vehicle = state.vehicle
    if vehicle ~= nil and ADS_Config.ENGINE_BLOCK_HEATER.ENABLED and hasValidConnection(outlet, vehicle)
        and canHeat(vehicle) and ADS_Thermal.getEngineBlockHeaterSource(vehicle) == outlet then
        return ADS_Thermal.getEngineBlockHeaterLoadKW(vehicle, hours, previous)
    end
    return 0
end

--- Every peer; previous guards against releasing a socket someone else took.
function M.setAppliance(placeable, appliance, previous)
    local state = placeable.adsPowerOutlet
    if state == nil or (appliance == nil and state.appliance ~= previous) then return end
    state.appliance = appliance
    if M.outlets[placeable] then refreshView(placeable) end
end

function M.getPlugCableNode(placeable)
    local state = placeable.adsPowerOutlet
    if state == nil then return end
    return state.cableAttach ~= nil and state.cableAttach ~= 0 and state.cableAttach or state.node
end

--- The view has already put the free plug, which carries the click, into the socket.
function M.playPlugSound(placeable)
    local state = placeable.adsPowerOutlet
    if state.endPlug ~= nil and state.endPlug ~= 0 then playConnectSound(placeable) end
end

function M.requestServer(placeable, player, action, vehicle)
    -- The request identifies the vehicle. Check permissions and reach at
    -- either end on the server, where the player's position may have changed.
    if placeable == nil or not placeable.isServer or not canRequest(placeable, player, action, vehicle) then return false end
    local previousHolder = placeable.adsPowerOutlet.holder
    if action == "take" then
        setEnds(placeable, player, nil)
        markChanged(placeable)
    elseif action == "connect" then
        if not connectVehicle(placeable, vehicle) then return false end
    else
        retract(placeable)
        return true
    end
    playInteraction(placeable, previousHolder)
    return true
end

function M.request(placeable, action, vehicle, atOutlet)
    local allowed, warning = M.canRequest(placeable, g_localPlayer, action, vehicle, atOutlet)
    if not allowed then
        if warning ~= nil and not ADS_Utils.isHeadlessServer() then
            g_currentMission:showBlinkingWarning(g_i18n:getText(warning), 2000)
        end
        return false
    end
    if placeable.isServer then
        if not M.requestServer(placeable, g_localPlayer, action, vehicle) then return false end
    else
        ADS_PowerOutletEvent.sendRequest(placeable, action, vehicle)
    end
    -- The cable goes back to the outlet; taking and connecting sound on confirmation.
    if (action == "return" or action == "disconnect") and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.toolCase.return")
    end
    return true
end

local function canKeepHolding(placeable, state, config)
    return M.canHoldLead(state.holder) and M.isInReach(placeable, state.holder, state.node, config.CABLE_LENGTH_M)
end

local function resolveEndpoint(placeable, id, isVehicle)
    local object = NetworkUtil.getObject(id)
    if not isUsable(object) then return false end
    -- Across two sources the new lead may arrive before the previous release.
    -- Keep the reference pending without overwriting the reverse lookup.
    local current = (isVehicle and connectedOutlets or heldOutlets)[object]
    if current ~= nil and current ~= placeable then return false end
    if isVehicle then setEnds(placeable, nil, object) else setEnds(placeable, object, nil) end
    return true
end

-- Placeables can load before the vehicle or its workshop equipment. Reserve
-- the socket only for the saved ID, never a nearby vehicle or a network ID.
local function restoreConnection(placeable)
    local state = placeable.adsPowerOutlet
    local id = state.savedVehicleId
    if id == nil then return end
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    if M.outlets[placeable] and isUsable(M.getSocketOwner(placeable)) and config.ENABLED
        and state.vehicle == nil and state.holder == nil and state.appliance == nil then
        local vehicle = g_currentMission.vehicleSystem:getVehicleByUniqueId(id)
        if not isUsable(vehicle) or vehicle.spec_AdvancedDamageSystem == nil
            or vehicle.spec_AdvancedDamageSystem.adsLoadDeferred or vehicle.getIsADSExcluded == nil
            or not ADS_VehicleProfile.hasEngineBlockHeater(vehicle) then
            if (state.restoreRetries or 0) < config.RESTORE_RETRIES then
                state.restoreRetries = (state.restoreRetries or 0) + 1
                M.activeOutlets[placeable] = true
                return
            end
        elseif connectedOutlets[vehicle] == nil and hasValidConnection(placeable, vehicle) then
            state.savedVehicleId, state.restoreRetries = nil, nil
            if connectVehicle(placeable, vehicle, true) then return true end
        end
    end
    state.savedVehicleId, state.restoreRetries = nil, nil
    if state.vehicle == nil and state.holder == nil then M.activeOutlets[placeable] = nil end
end

function M.update(dt)
    if next(M.activeOutlets) == nil then
        elapsed = 0
        return
    end
    local config = ADS_Config.ENGINE_BLOCK_HEATER
    elapsed = elapsed + dt
    if elapsed < config.CHECK_INTERVAL_MS then return end
    elapsed = elapsed % config.CHECK_INTERVAL_MS

    for placeable in pairs(M.activeOutlets) do
        local state = placeable.adsPowerOutlet
        if placeable.isServer then
            local vehicle = state.vehicle
            if state.savedVehicleId ~= nil then
                restoreConnection(placeable)
            elseif not config.ENABLED or not isUsable(M.getSocketOwner(placeable))
                or (state.holder ~= nil and not canKeepHolding(placeable, state, config))
                or (vehicle ~= nil and not hasValidConnection(placeable, vehicle)) then
                retract(placeable)
            elseif vehicle ~= nil then
                updateHeater(placeable, vehicle)
            end
        elseif state.pendingObjectId ~= nil then
            resolveEndpoint(placeable, state.pendingObjectId, state.pendingIsVehicle)
        end
    end
end

-- ==========================================================
--                    BOX INSTALLATION
-- ==========================================================

-- A common 174 x 144 mm foot supports all three posts. The wider head
-- needs room for the cover and plug even when the foot fits.
local function getInstallationMask()
    return CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        + CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.VEHICLE + CollisionFlag.TREE
end

local function onFloorHit(hit, node, x, y, z, distance, nx, ny)
    if node == 0 or distance >= hit.distance or getHasTrigger(node) then return true end
    hit.node, hit.distance, hit.x, hit.y, hit.z = node, distance, x, y, z
    hit.support = ny ~= nil and ny > 0.99 and (node == g_terrainNode or
        (getRigidBodyType(node) == RigidBodyType.STATIC
            and bit32.btest(getCollisionFilterGroup(node), CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING)))
    return true
end

local function probeFloor(hit, farmId, x, y, z, dx, dy, dz, reach)
    hit.callback, hit.node, hit.distance = onFloorHit, nil, math.huge
    raycastAll(x, y, z, dx, dy, dz, reach, "callback", hit, getInstallationMask())
    if hit.node == nil or not hit.support then return false end
    local access = g_currentMission.accessHandler
    local owner = g_currentMission:getNodeObject(hit.node)
    return access:canFarmAccessLand(farmId, hit.x, hit.z, true)
        and (owner == nil or (owner.adsPowerOutlet == nil and owner.adsWallMount == nil
            and (owner.getOwnerFarmId == nil or access:canFarmAccess(farmId, owner))))
end

-- Share the same pivot, footprint and clearance checks between preview
-- and commit. The post faces the person installing it, including on a server.
function M.aimInstallation(hit, state, player, x, y, z, dx, dy, dz, reach)
    local farmId = player.farmId
    local px, py, pz = getWorldTranslation(player.rootNode)
    if not state.post then
        local width = 0.0425 + (state.count - 1) * 0.038
        if not ADS_WallMount.aimHandMount(hit, farmId, x, y, z, dx, dy, dz, reach,
            width, 0.0625, WALL_CLEARANCE_M) then return false end
        return hit.y - py <= ADS_Config.ENGINE_BLOCK_HEATER.REACH_M - 0.4
            and ADS_WallMount.isSpaceFree(hit, width, 0.053, 0.035, -0.01, 0.04)
    end
    local supported = probeFloor(hit, farmId, x, y, z, dx, dy, dz, reach)
    if hit.node == nil then return false end
    hit.px, hit.py, hit.pz = hit.x, hit.y, hit.z
    local vx, vz = px - hit.x, pz - hit.z
    hit.yaw = hit.fixedYaw or MathUtil.getYRotationFromDirection(vx, vz)
    if not supported or dy >= 0 or vx * vx + vz * vz < 0.25 or math.abs(py - hit.y) > 0.5 then return false end
    local sn, cs = math.sin(hit.yaw), math.cos(hit.yaw)
    local low, high = hit.y, hit.y
    hit.corner = hit.corner or {}
    for i = -1, 1, 2 do
        for j = -1, 1, 2 do
            local fx = hit.x + i * cs * 0.087 + j * sn * 0.072
            local fz = hit.z - i * sn * 0.087 + j * cs * 0.072
            if not probeFloor(hit.corner, farmId, fx, hit.y + 0.05, fz, 0, -1, 0, 0.1) then return false end
            low, high = math.min(low, hit.corner.y), math.max(high, hit.corner.y)
        end
    end
    if high - low > ADS_Config.INSTALLATION_BOX.POST_STEP_M then return false end
    local width = 0.11 + (state.count - 1) * 0.038
    return ADS_WallMount.isSpaceFree(hit, 0.09, 0.38, 0.075, 0.40, 0)
        and ADS_WallMount.isSpaceFree(hit, width, 0.14, 0.135, 0.90, 0.045)
end

-- ==========================================================
--                       POST PLACEMENT
-- ==========================================================

-- FS25 rejects blocked ground before querying any shapes. This includes
-- garage floors and the strip outside the walls, even where nothing is solid.
function M:getIsAreaBlocked(superFunc, ...)
    if self.adsWallMount == nil then return false end
    return superFunc(self, ...)
end

-- Keep the native box test for vehicles and other obstacles, as well as
-- the separate farmland, restricted zone and spawn area checks.
function M:getHasOverlap(superFunc, x, y, z, rotY, checkFunc)
    if self.adsWallMount ~= nil then
        return superFunc(self, x, y, z, rotY, checkFunc)
    end
    local function blocksPost(node)
        local object = g_currentMission:getNodeObject(node)
        if object == nil or object.adsPowerOutlet == nil then
            if (object ~= nil and object.spec_placement ~= nil)
                or bit32.btest(getCollisionFilterGroup(node), CollisionFlag.BUILDING) then
                return false
            end
        end
        if checkFunc ~= nil then return checkFunc(node) end
        return self:isValidOverlapNode(node)
    end
    return superFunc(self, x, y, z, rotY, blocksPost)
end

-- ==========================================================
--                     PLACEABLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent()
    return true
end

function M.registerXMLPaths(schema, basePath)
    schema:register(XMLValueType.BOOL, basePath .. ".powerOutlet#wallMounted", "Mount onto a vertical wall", false)
    for _, key in pairs(NODE_PATHS) do
        schema:register(XMLValueType.NODE_INDEX, basePath .. ".powerOutlet#" .. key, "Power outlet " .. key)
        schema:register(XMLValueType.NODE_INDEX, basePath .. ".powerOutlet.socket(?)#" .. key, "Socket " .. key)
    end
end

function M.registerSocketSavegameXMLPaths(schema, basePath)
    schema:register(XMLValueType.STRING, basePath .. "#vehicleUniqueId", "Vehicle connected to the block heater outlet")
end

function M.registerSavegameXMLPaths(schema, basePath)
    M.registerSocketSavegameXMLPaths(schema, basePath)
    for i = 1, MAX_SOCKETS do
        M.registerSocketSavegameXMLPaths(schema, basePath .. ".socket" .. i)
    end
end

-- Single outlets (including the Daily and individual generator sockets)
-- keep their existing lifecycle. Banks dispatch in stable XML order.
local function forEachSocket(owner, callback, ...)
    local sockets = owner.adsPowerOutlet and owner.adsPowerOutlet.sockets
    if sockets == nil then return callback(owner, ...) end
    for i = 1, #sockets do callback(sockets[i], ...) end
end

local function saveSocket(self, xmlFile, key)
    local state = self.adsPowerOutlet
    local id = state.savedVehicleId
    if hasValidConnection(self, state.vehicle) then id = state.vehicle:getUniqueId() end
    if state.bankSlot ~= nil then key = key .. ".socket" .. state.bankSlot end
    if id ~= nil and id ~= "" then xmlFile:setValue(key .. "#vehicleUniqueId", id) end
end

function M:saveToXMLFile(xmlFile, key)
    if not self.isServer or not ADS_Config.ENGINE_BLOCK_HEATER.ENABLED then return end
    forEachSocket(self, saveSocket, xmlFile, key)
end

local function loadSocket(self, xmlFile, key)
    local state = self.adsPowerOutlet
    if state.bankSlot ~= nil then key = key .. ".socket" .. state.bankSlot end
    local id = xmlFile:getValue(key .. "#vehicleUniqueId")
    if id ~= nil and id ~= "" then state.savedVehicleId = id end
end

function M:loadFromXMLFile(xmlFile, key, reset)
    if not self.isServer or reset then return end
    forEachSocket(self, loadSocket, xmlFile, key)
end

function M.registerOverwrittenFunctions(placeableType)
    ADS_WallMount.registerOverwrittenFunctions(placeableType)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "getIsAreaBlocked", M.getIsAreaBlocked)
    SpecializationUtil.registerOverwrittenFunction(placeableType, "getHasOverlap", M.getHasOverlap)
end

function M.registerEventListeners(placeableType)
    for _, name in ipairs({"onLoad", "onFinalizePlacement", "onOwnerChanged", "onDelete", "onWriteStream", "onReadStream",
            "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(placeableType, name, M)
    end
    ADS_WallMount.registerMountListeners(placeableType)
end

local function loadSocketNodes(owner, key)
    local state = {dirtyFlag = owner:getNextDirtyFlag()}
    for field, attr in pairs(NODE_PATHS) do
        state[field] = owner.xmlFile:getValue(key .. "#" .. attr, nil, owner.components, owner.i3dMappings)
    end
    return state
end

function M:onLoad()
    if self.xmlFile:getValue("placeable.powerOutlet#wallMounted", false) then
        -- Keep the plug within reach when aimed near the ground or at the eaves.
        ADS_WallMount.initialize(self, {
            clearance = WALL_CLEARANCE_M,
            snapHeight = 1.15,
            warningKey = "ads_powerOutlet_wallPlacementRequired",
            maxAimHeight = ADS_Config.ENGINE_BLOCK_HEATER.REACH_M - 0.4
        })
    end
    local sockets
    self.xmlFile:iterate("placeable.powerOutlet.socket", function(_, key)
        sockets = sockets or {}
        if #sockets >= MAX_SOCKETS then return end
        local state = loadSocketNodes(self, key)
        state.bank, state.bankSlot = self, #sockets + 1
        sockets[state.bankSlot] = {isClient = self.isClient, isServer = self.isServer, adsPowerOutlet = state}
    end)
    self.adsPowerOutlet = sockets ~= nil and {sockets = sockets} or loadSocketNodes(self, "placeable.powerOutlet")
end

-- Both service vehicles use the same two anchor children and client mesh.
function M.mountOnDaily(truck, anchor, directory, exterior)
    local state = {mobile = truck, exterior = exterior, node = getChildAt(anchor, 0), dirtyFlag = truck:getNextDirtyFlag()}
    truck.adsPowerOutlet = state
    if truck.isClient and not ADS_Utils.isHeadlessServer() then
        -- Keep plug sounds independent of the vehicle's workshop samples.
        state.audioOwner = {isClient = true, components = truck.components, i3dMappings = truck.i3dMappings}
        ADS_PowerOutletView.mountOnDaily(state, anchor, directory)
    end
end

function M.mountOnGenerator(generator, slot, plugMount, lid, directory)
    local sockets = generatorOutlets[generator]
    if sockets == nil then
        sockets = {}
        generatorOutlets[generator] = sockets
    end
    local outlet = {
        isClient = generator.isClient,
        isServer = generator.isServer,
        adsPowerOutlet = {
            generator = generator,
            generatorSlot = slot,
            directory = directory,
            node = plugMount,
            lid = lid,
            powered = false,
            dirtyFlag = generator:getNextDirtyFlag()
        }
    }
    sockets[slot] = outlet
    return outlet
end

local function finalizeSocket(self)
    if self.adsPowerOutlet.node == nil or self.adsPowerOutlet.node == 0 then return end
    M.outlets[self] = true
    if self.adsPowerOutlet.savedVehicleId ~= nil then
        if g_currentMission.isMissionStarted then
            if restoreConnection(self) then return end
        else
            g_messageCenter:subscribeOneshot(MessageType.CURRENT_MISSION_START, restoreConnection, self)
        end
    end
    refreshView(self)
end

function M:onFinalizePlacement()
    forEachSocket(self, finalizeSocket)
end

function M:onOwnerChanged()
    if ADS_Electricity ~= nil then ADS_Electricity.ownerChanged(self) end
end

local function deleteSocket(self)
    M.outlets[self] = nil
    local state = self.adsPowerOutlet
    if state ~= nil then
        if state.appliance ~= nil then ADS_MainsCord.onOutletRemoved(state.appliance, self) end
        if state.savedVehicleId ~= nil then
            g_messageCenter:unsubscribe(MessageType.CURRENT_MISSION_START, self)
            state.savedVehicleId, state.restoreRetries = nil, nil
        end
        if self.isServer and state.vehicle ~= nil then ADS_Thermal.disconnectEngineBlockHeater(state.vehicle, self) end
        setEnds(self, nil, nil)
        if state.bank ~= nil then self.isDeleted = true end
        local generator = state.generator
        if generator ~= nil then
            local sockets = generatorOutlets[generator]
            if sockets ~= nil then
                sockets[state.generatorSlot] = nil
                if next(sockets) == nil then generatorOutlets[generator] = nil end
            end
        end
    end
    if self.isClient and not ADS_Utils.isHeadlessServer() then
        local owner = state and state.audioOwner or self
        if owner.adsAudio ~= nil and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(owner) end
        if ADS_PowerOutletView ~= nil then
            ADS_PowerOutletView.release(self)
            if state ~= nil and state.generator ~= nil then ADS_PowerOutletView.releaseGeneratorPlugs(state) end
        end
        if state ~= nil and state.requestId ~= nil then g_i3DManager:releaseSharedI3DFile(state.requestId) end
    end
end

function M:onDelete()
    forEachSocket(self, deleteSocket)
end

local function writeSocket(self, streamId, dirtyMask)
    local state = self.adsPowerOutlet
    if dirtyMask ~= nil and not streamWriteBool(streamId, bit32.btest(dirtyMask, state.dirtyFlag)) then return end
    local endpoint = state.vehicle or state.holder
    if streamWriteBool(streamId, endpoint ~= nil) then
        streamWriteBool(streamId, state.vehicle ~= nil)
        NetworkUtil.writeNodeObject(streamId, endpoint)
    end
end

local function readSocket(self, streamId, update)
    if update and not streamReadBool(streamId) then return end
    local previousHolder = self.adsPowerOutlet.holder
    if streamReadBool(streamId) then
        local isVehicle = streamReadBool(streamId)
        local id = NetworkUtil.readNodeObjectId(streamId)
        -- An outlet can be synchronized before its referenced player or vehicle.
        if not resolveEndpoint(self, id, isVehicle) then setEnds(self, nil, nil, id, isVehicle) end
    else
        setEnds(self, nil, nil)
    end
    if update then playInteraction(self, previousHolder) end
end

function M:onWriteStream(streamId)
    forEachSocket(self, writeSocket, streamId)
end

function M:onReadStream(streamId)
    forEachSocket(self, readSocket, streamId)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    forEachSocket(self, writeSocket, streamId, dirtyMask)
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if connection:getIsServer() then forEachSocket(self, readSocket, streamId, true) end
end

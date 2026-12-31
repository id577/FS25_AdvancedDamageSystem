-- ==========================================================
--  WO-8 refill endpoints and server reservations. The installed station
--  owns its tank, the drain cart module owns held pump requests, and the
--  canister module owns gravity pours. Each transfer reserves the station
--  and exactly the source fill unit until the operator stops or loses access.
--  The station's own pump is the only method that draws its electrical load.
--  A held wand can be returned to its original dock after access is lost.
--  The wand dock can be previewed from outside its interaction side.
-- ==========================================================

ADS_WasteOilRefill = ADS_WasteOilRefill or {}
local M = ADS_WasteOilRefill

M.HOLDER_TYPE = "ADSWO8_WASTE_OIL"

local FILL_SLOT = 1
local activeStations = {}
local activeTools = {}

local function getState(placeable)
    return placeable ~= nil and ADS_WasteOilGenerator ~= nil and ADS_WasteOilGenerator.getState(placeable) or nil
end

local function config()
    return ADS_Config.WASTE_OIL_GENERATOR
end

local function getHolder(placeable)
    local spec = placeable.spec_handToolHolders
    return spec ~= nil and spec.handToolHolders ~= nil and spec.handToolHolders[1] or nil
end

local function isAvailable(placeable, state)
    return state ~= nil and state.hatchOpen and not state.busy
        and not placeable.isDeleted and not placeable.isDeleting and not placeable.markedForDeletion
end

local function isOnFoot(player)
    return player ~= nil and not player.isDeleted and not player.isDeleting and not player.markedForDeletion and player.rootNode ~= nil
        and player.rootNode ~= 0 and not player:getIsInVehicle()
end

local function canUse(placeable, state, player)
    if not isAvailable(placeable, state) or not isOnFoot(player) then
        return false, state ~= nil and state.busy and "ads_waste_pump_busy" or "ads_waste_pump_unavailable"
    end
    local access = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    local farmId = player.farmId or player:getFarmId()
    if farmId == nil or farmId <= 0 or farmId == FarmManager.SPECTATOR_FARM_ID
        or farmId ~= placeable:getOwnerFarmId() or access == nil or not access:canPlayerAccess(placeable, player) then
        return false, "ads_waste_pump_accessDenied"
    end
    return true
end

local function canApproach(placeable, node, player, tolerance, preview)
    if node == nil or node == 0 then return false end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local x, y, z = getWorldTranslation(node)
    local reach = config().REFILL_REACH + (tolerance or 0)
    if (px - x)^2 + (py - y)^2 + (pz - z)^2 > reach^2 then return false end
    -- Both sockets are inside the front cubby. A player behind the cabinet
    -- cannot use them even when their straight-line distance is short.
    local _, _, playerZ = worldToLocal(placeable.rootNode, px, py, pz)
    local _, _, nodeZ = worldToLocal(placeable.rootNode, x, y, z)
    return (playerZ < nodeZ) == (preview == true)
end

function M.isFiller(placeable, index)
    return index == FILL_SLOT and getState(placeable) ~= nil
end

function M.canReachFiller(placeable, player, tolerance)
    local state = getState(placeable)
    local allowed, reason = canUse(placeable, state, player)
    if not allowed then return false, reason end
    if not canApproach(placeable, state.fillingNode, player, tolerance)
        or not ADS_WallMount.canSeeControl(placeable, player, state.fillingNode) then
        return false, "ads_waste_pump_outOfReach"
    end
    return true
end

function M.getFillerSocket(placeable)
    local state = getState(placeable)
    if not isAvailable(placeable, state) or state.fillingNode == nil or state.fillingNode == 0 then return nil end
    if state.refillSocket == nil then
        state.refillSocket = {node = state.fillingNode, index = FILL_SLOT, pose = "FILLER", fixedCap = state.fillCapNode}
    end
    return state.refillSocket
end

function M.findFillerTarget(player, selected)
    local generator = ADS_WasteOilGenerator
    if generator == nil or next(generator.instances) == nil or player == nil or player.targeter == nil then return nil end
    local ox, oy, oz, dx, dy, dz = player.targeter:getLastLookRay()
    if ox == nil or dx == nil then return nil end
    local function getAim(placeable, state)
        if not canUse(placeable, state, player) or not canApproach(placeable, state.fillingNode, player) then return nil end
        local x, y, z = getWorldTranslation(state.fillingNode)
        local vx, vy, vz = x - ox, y - oy, z - oz
        local along = vx * dx + vy * dy + vz * dz
        if along <= 0 then return nil end
        local offset = (vx - along * dx)^2 + (vy - along * dy)^2 + (vz - along * dz)^2
        return offset <= config().REFILL_AIM_RADIUS^2 and along or nil
    end
    if selected ~= nil then
        local state = getState(selected)
        -- During a canister pour, aim is checked each client frame. The
        -- transfer step separately rechecks line of sight on the server.
        if getAim(selected, state) ~= nil then return selected, FILL_SLOT end
        return nil
    end
    local target, closest
    for placeable, state in pairs(generator.instances) do
        local distance = getAim(placeable, state)
        if distance ~= nil and (closest == nil or distance < closest)
            and ADS_WallMount.canSeeControl(placeable, player, state.fillingNode) then
            target, closest = placeable, distance
        end
    end
    if target ~= nil then return target, FILL_SLOT end
end

function M.getCapacity()
    return config().CAPACITY_L
end

function M.getLiters(placeable)
    local state = getState(placeable)
    return state ~= nil and state.liters or 0
end

function M.isOil(fillType)
    return fillType ~= nil and fillType == ADS_UsedFluids.getFillTypeIndex("oil")
end

function M.getRoom(placeable, fillType)
    if not M.isOil(fillType) then return 0, true end
    if not isAvailable(placeable, getState(placeable)) then return 0, false end
    return math.max(M.getCapacity() - M.getLiters(placeable), 0), false
end

function M.isTransferBusy(placeable, tool)
    local transfer = activeStations[placeable]
    return transfer ~= nil and transfer.tool ~= tool
end

function M.isCanisterTransferBusy(placeable, tool)
    if placeable.isServer then return M.isTransferBusy(placeable, tool) end
    local state = getState(placeable)
    if state == nil or not state.refillActive then return false end
    -- A remote tool already streams the target of its active pour. A pending
    -- request alone does not establish that this player owns the reservation.
    local pour = ADS_Canisters.isCanisterHandTool(tool) and tool[ADS_Canisters.HAND_TOOL_SPEC_NAME] or nil
    return state.pumping or pour == nil or not pour.isPouring or pour.bungIndex ~= FILL_SLOT
        or pour.bungPalletId == nil or NetworkUtil.getObject(pour.bungPalletId) ~= placeable
end

-- ----------------------------------------------------------
--                      NATIVE WAND HOLDER
-- ----------------------------------------------------------

function M.getWandSupply(tool)
    local tether = tool ~= nil and tool.spec_tethered or nil
    local holder = tether ~= nil and tether.attachedHolder or nil
    if holder == nil or holder.holderType ~= M.HOLDER_TYPE then return nil end
    local placeable = holder.parent
    local state = getState(placeable)
    if state ~= nil and getHolder(placeable) == holder then return placeable, state, holder end
end

function M.canUseWand(placeable, player)
    return canUse(placeable, getState(placeable), player)
end

local function getWandAction(placeable, player, preview)
    local state = getState(placeable)
    if not isAvailable(placeable, state) or not isOnFoot(player)
        or not canApproach(placeable, state.wandNode, player, nil, preview)
        or player:getAreHandsHoldingObject() then return nil end
    local holder = getHolder(placeable)
    local tool = holder ~= nil and holder:getSpawnedHandTool() or nil
    if tool == nil or tool.isDeleted or tool.isDeleting then return nil end
    local held = player:getHeldHandTool()
    if held == nil and canUse(placeable, state, player) and holder:getHandTool() == tool and player:getCanPickupHandTool(tool)
        and not state.refillActive and not M.isTransferBusy(placeable, tool) then
        return tool, false
    elseif held == tool and tool:getCarryingPlayer() == player and M.getWandSupply(tool) == placeable
        and holder:getCanPickupHandTool(tool) then
        return tool, true
    end
end

function M.getWandAction(placeable, player)
    return getWandAction(placeable, player, false)
end

function M.getWandPreviewNode(placeable, player)
    if getWandAction(placeable, player, true) ~= nil then
        return getState(placeable).wandNode
    end
end

function M.requestWandServer(placeable, player, returning, connection)
    if not placeable.isServer then return false end
    local tool, isReturn = M.getWandAction(placeable, player)
    if tool == nil or isReturn ~= returning
        or not ADS_WallMount.canSeeControl(placeable, player, getState(placeable).wandNode) then return false end
    if returning then
        ADS_OilDrainCart.stopPumpServer(tool, player)
        tool:setHolder(getHolder(placeable))
        return true
    end
    if player ~= g_localPlayer and connection ~= nil then
        ADS_OilGunHandTool.deferUnheldReturn(tool, ADS_Config.OIL_DRAIN_CART.GUN_EQUIP_TIMEOUT_MS)
    end
    tool:setHolder(player)
    if tool:getCarryingPlayer() ~= player then return false end
    if player == g_localPlayer then
        player:setCurrentHandTool(tool)
    elseif connection ~= nil then
        ADS_OilDrainCartGunEvent.sendEquip(connection, tool)
    end
    return true
end

function M.requestWand(placeable, player, returning)
    if placeable.isServer then return M.requestWandServer(placeable, player, returning) end
    ADS_OilDrainCartGunEvent.sendRequest(placeable, returning)
    return true
end

function M.updatePresentation(placeable)
    local state = getState(placeable)
    if state == nil or not placeable.isClient or ADS_Utils.isHeadlessServer() then return end
    local holder = getHolder(placeable)
    local tool = holder ~= nil and holder:getSpawnedHandTool() or nil
    if state.fillCapNode and entityExists(state.fillCapNode) then
        setVisibility(state.fillCapNode, not state.hatchOpen or state.pumping or not state.refillActive)
    end
    if state.wandNode ~= nil and state.wandNode ~= 0 and entityExists(state.wandNode) then
        setVisibility(state.wandNode, state.hatchOpen and (tool == nil or holder:getHandTool() == tool))
    end
end

function M.isBusy(placeable)
    if activeStations[placeable] ~= nil then return true end
    local state = getState(placeable)
    if state ~= nil and state.refillActive then return true end
    local holder = getHolder(placeable)
    local tool = holder ~= nil and holder:getSpawnedHandTool() or nil
    return tool ~= nil and not tool.isDeleted and holder:getHandTool() ~= tool
end

-- ----------------------------------------------------------
--                      SERVER TRANSFERS
-- ----------------------------------------------------------

function M.begin(placeable, tool, source, index, ownPump)
    local state = getState(placeable)
    if not placeable.isServer or not isAvailable(placeable, state) or activeStations[placeable] ~= nil
        or activeTools[tool] ~= nil or not ADS_UsedFluids.reserveSource(source, index, tool) then return false end
    local transfer = {placeable = placeable, tool = tool, source = source, index = index, ownPump = ownPump}
    activeStations[placeable], activeTools[tool] = transfer, transfer
    state.refillActive = true
    placeable:raiseDirtyFlags(state.flag)
    if ownPump then ADS_WasteOilGenerator.setPumpServer(placeable, true) end
    return true
end

function M.finish(tool)
    local transfer = activeTools[tool]
    if transfer == nil then return end
    activeStations[transfer.placeable], activeTools[tool] = nil, nil
    ADS_UsedFluids.releaseSource(transfer.source, transfer.index, tool)
    local state = getState(transfer.placeable)
    if state ~= nil then
        state.refillActive = false
        if not transfer.placeable.isDeleted and not transfer.placeable.isDeleting then
            transfer.placeable:raiseDirtyFlags(state.flag)
        end
    end
    if transfer.ownPump then ADS_WasteOilGenerator.setPumpServer(transfer.placeable, false) end
end

function M.transfer(placeable, source, index, fillType, liters, tool)
    local transfer = activeStations[placeable]
    if transfer == nil or transfer.tool ~= tool or transfer.source ~= source or transfer.index ~= index
        or source.isDeleted or source.isDeleting or source.markedForDeletion
        or source:getFillUnitFillType(index) ~= fillType then return 0 end
    local amount = math.min(liters, (M.getRoom(placeable, fillType)), source:getFillUnitFillLevel(index))
    if amount <= 0 then return 0 end
    -- The receiver settles its elapsed fuel use before accepting the oil.
    -- Put back any portion it cannot take, including an addition it refused.
    local farmId = source:getOwnerFarmId()
    local taken = -(source:addFillUnitFillLevel(farmId, index, -amount, fillType, ToolType.UNDEFINED, nil) or 0)
    if taken <= 0 then return 0 end
    local added = ADS_WasteOilGenerator.addOilServer(placeable, taken)
    if added < taken then source:addFillUnitFillLevel(farmId, index, taken - added, fillType, ToolType.UNDEFINED, nil) end
    return added
end

function M.release(placeable)
    if not placeable.isServer then return end
    local transfer = activeStations[placeable]
    if transfer ~= nil then
        local tool = transfer.tool
        if ADS_Canisters.isCanisterHandTool(tool) then ADS_Canisters.stopPourServer(tool, nil) end
        ADS_OilDrainCart.stopPumpServer(tool)
        M.finish(tool)
    end
    local holder = getHolder(placeable)
    local tool = holder ~= nil and holder:getSpawnedHandTool() or nil
    if tool ~= nil and not tool.isDeleted and not tool.isDeleting and holder:getHandTool() ~= tool then
        tool:setHolder(holder)
    end
end

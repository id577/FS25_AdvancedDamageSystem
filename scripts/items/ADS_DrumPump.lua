-- LP-200: hold the primary action on a mounted pump to fill a held canister.
-- Only the server moves liquid. A socket's replicated operator drives the
-- lever and sound independently of the local player's tool or camera.
-- Both sides reserve the first part of the hold for positioning the canister.
ADS_DrumPump = ADS_DrumPump or {}
local M = ADS_DrumPump

local sessions, moving = {}, {}
local held, display

function M.setOperator(pallet, socket, id)
    if socket.operatorId == id then return end
    socket.operatorId = id
    if pallet.isServer and not pallet.isDeleted then
        pallet:raiseDirtyFlags(pallet[ADS_OilBarrels.PALLET_SPEC].pumpFlag)
        pallet:raiseActive()
    end
    if pallet.isClient and not ADS_Utils.isHeadlessServer() then
        socket.fillElapsed, socket.fillTool = 0, nil
        moving[socket] = pallet
    end
end

function M.getBlockKey(pallet, socket, tool)
    if socket.operatorId ~= nil and socket.operatorId ~= NetworkUtil.getObjectId(tool) then
        return "ads_drum_pump_busy"
    end
    return ADS_Canisters.getPumpFillBlockKey(pallet, socket.index, tool[ADS_Canisters.HAND_TOOL_SPEC_NAME].vehicle)
end

local function finish(tool, session)
    sessions[tool] = nil
    session.grip.pumping = nil
    M.setOperator(session.pallet, session.socket, nil)
end

local function valid(session, tool)
    local player, grip, item = session.player, session.grip, session.item
    return not tool.isDeleted and not player.isDeleted and grip.canPour and not grip.isReleased
        and not grip.releaseRequested and not grip.isPouring and grip.vehicle == item
        and player:getHeldHandTool() == tool and tool:getCarryingPlayer() == player
        and item ~= nil and ADS_Canisters.getHeldByPlayer(item) == player and item:getOwnerFarmId() == player.farmId
        and ADS_BarrelPallet.canReachPump(session.pallet, session.socket.index, player, ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE)
        and ADS_VehicleToolBox.getStoredContainer(session.pump) == session.pallet
        and ADS_BarrelPallet.hasPump(session.pallet, session.socket.index)
end

function M.requestServer(player, tool, pallet, index, start)
    if g_server == nil or player == nil or tool == nil then return false end
    local current = sessions[tool]
    if not start then
        if current == nil or current.player ~= player then return false end
        finish(tool, current)
        return true
    end
    if current ~= nil or not ADS_Canisters.isCanisterHandTool(tool) then return false end
    local sockets = ADS_BarrelPallet.getPumpSockets(pallet)
    local socket = sockets ~= nil and sockets[index] or nil
    if socket == nil or socket.operatorId ~= nil then return false end
    local grip = tool[ADS_Canisters.HAND_TOOL_SPEC_NAME]
    local pump = ADS_VehicleToolBox.getSlots(pallet)[index]
    if not ADS_Canisters.isDrumPump(pump) then return false end
    local session = {player = player, pallet = pallet, socket = socket, pump = pump,
        item = grip.vehicle, grip = grip, elapsed = 0, approach = ADS_Config.HAND_TOOLS.DRUM_PUMP.APPROACH_MS}
    local id = NetworkUtil.getObjectId(tool)
    if id == nil or not valid(session, tool) or M.getBlockKey(pallet, socket, tool) ~= nil then return false end
    sessions[tool], grip.pumping = session, true
    M.setOperator(pallet, socket, id)
    return true
end

local function transfer(tool, session, dt)
    local cfg = ADS_Config.HAND_TOOLS.DRUM_PUMP
    session.elapsed = session.elapsed + dt
    if session.elapsed < cfg.TRANSFER_INTERVAL_MS then return end
    if not valid(session, tool) then return finish(tool, session) end
    if session.approach > 0 then
        local positioning = math.min(session.elapsed, session.approach)
        session.approach = session.approach - positioning
        session.elapsed = session.elapsed - positioning
        if session.elapsed < cfg.TRANSFER_INTERVAL_MS then return end
    end
    local amount = session.elapsed * cfg.LITERS_PER_CYCLE / cfg.CYCLE_MS
    session.elapsed = 0
    local item, pallet, index = session.item, session.pallet, session.socket.index
    if ADS_Canisters.transferPumpLiters(pallet, index, item, amount) <= 0 then return finish(tool, session) end
    local grip = session.grip
    grip.fillLevel, grip.fillTypeIndex = item:getFillUnitFillLevel(1), item:getFillUnitFillType(1)
    tool:raiseDirtyFlags(grip.dirtyFlag)
    tool:raiseActive()
    if ADS_Canisters.getPumpFillBlockKey(pallet, index, item) ~= nil then finish(tool, session) end
end

-- ==========================================================
--                  LOCAL HOLD AND PRESENTATION
-- ==========================================================

function M.stopLocal(tool)
    if held == nil or held.tool ~= tool then return false end
    if g_server ~= nil then
        M.requestServer(held.player, tool, nil, nil, false)
    else
        ADS_CanisterEvent.sendPumpRequest(tool, nil, nil, false)
    end
    held = nil
    return true
end

function M.startLocal(tool, point)
    if held ~= nil or point.fillBlock ~= nil then return end
    local pallet, socket = point.item, point.control
    if g_server ~= nil then
        if not M.requestServer(g_localPlayer, tool, pallet, socket.index, true) then return end
    else
        ADS_CanisterEvent.sendPumpRequest(tool, pallet, socket.index, true)
    end
    held = {player = g_localPlayer, tool = tool, pallet = pallet, socket = socket,
        item = tool[ADS_Canisters.HAND_TOOL_SPEC_NAME].vehicle, fillType = pallet:getFillUnitFillType(socket.index)}
end

function M.getLocalFillDisplay()
    if display == nil or display.item.isDeleted or display.pallet.isDeleted then return end
    local pallet = display.pallet
    return display.item, pallet, display.fillType, ADS_BarrelPallet.getDrumLiters(pallet, display.socket.index),
        pallet[ADS_OilBarrels.PALLET_SPEC].litersPerBarrel
end

function M.update(dt)
    -- Only active sockets need frame timing, including the lever's return.
    if display ~= nil and display ~= held then
        display.tail = display.tail - dt
        if display.tail <= 0 then display = nil end
    end
    if held ~= nil then
        local point = g_localPlayer == held.player and ADS_ServicePointHud.getWorldControlFocus(held.player) or nil
        local id = held.socket.operatorId
        if id ~= nil and id == NetworkUtil.getObjectId(held.tool) then
            display, held.tail = held, 200
        end
        if point == nil or point.control ~= held.socket or point.tool ~= held.tool or point.fillBlock ~= nil
            or g_gui:getIsGuiVisible() or (display == held and id == nil) then
            M.stopLocal(held.tool)
        end
    end
    for tool, session in pairs(sessions) do transfer(tool, session, dt) end
    for socket, pallet in pairs(moving) do
        local active = socket.operatorId ~= nil
        if active then
            local duration = ADS_Config.HAND_TOOLS.DRUM_PUMP.APPROACH_MS
            socket.fillElapsed = math.min(socket.fillElapsed + dt, duration)
            -- A joining client can receive the socket before either model.
            if socket.fillTool == nil and socket.visual ~= nil then
                local tool = NetworkUtil.getObject(socket.operatorId)
                if tool ~= nil and adsCanisterHandTool.beginPumpFill(tool, socket, pallet) then
                    socket.fillTool = tool
                end
            end
            active = socket.fillElapsed >= duration
        end
        if not ADS_BarrelPallet.updatePumpMotion(socket, active, dt) and socket.operatorId == nil then
            moving[socket] = nil
        end
    end
end

function M.forgetPallet(pallet)
    for tool, session in pairs(sessions) do
        if session.pallet == pallet then finish(tool, session) end
    end
    if held ~= nil and held.pallet == pallet then held = nil end
    if display ~= nil and display.pallet == pallet then display = nil end
    local sockets = ADS_BarrelPallet.getPumpSockets(pallet)
    if sockets ~= nil then
        for _, socket in ipairs(sockets) do
            moving[socket], socket.fillTool, socket.operatorId = nil, nil, nil
        end
    end
end

function M.reset()
    for tool, session in pairs(sessions) do finish(tool, session) end
    moving, held, display = {}, nil, nil
end

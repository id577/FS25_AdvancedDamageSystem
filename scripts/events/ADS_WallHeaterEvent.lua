-- Heater controls send the action and the setting observed when the player
-- pressed it. The server validates both and applies one step in the requested
-- direction. The unit's usual synchronization carries the settings to all clients.
-- Only wall units offer repacking. The server replies only on refusal.
ADS_WallHeaterEvent = ADS_WallHeaterEvent or {}
local M = ADS_WallHeaterEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_WallHeaterEvent")

M.ACTION = {POWER = 1, MODE = 2, TARGET = 3, TIMER = 4, START = 5, STOP = 6, PACK = 7}
local ACTION = M.ACTION
-- The observed setting occupies at most five bits. Keep the existing
-- eight-bit field and leave forward requests unchanged on the wire.
local REVERSE_BIT = 128

function M.canStepBack(action)
    return action == ACTION.MODE or action == ACTION.TARGET or action == ACTION.START or action == ACTION.STOP
end

function M.getControlNode(unit)
    if ADS_WallHeater == nil or unit == nil or not ADS_WallHeater.instances[unit]
        or unit.isDeleted or unit.isDeleting or unit.markedForDeletion
        or unit.rootNode == nil or unit.rootNode == 0 or unit.adsWallHeater == nil then return end
    local state = unit.adsWallHeater
    return state.switch ~= nil and state.switch ~= 0 and state.switch or unit.rootNode
end

function M.getAccessibleNode(unit, player)
    local node = M.getControlNode(unit)
    local heat = ADS_Config.ROOM_PROBE.HEAT
    if node == nil or not unit:getIsSynchronized()
        or not ADS_PowerOutlet.isInReach(unit, player, node, heat.REACH_M)
        or player:getHeldHandTool() ~= nil or player:getAreHandsHoldingObject()
        or ADS_PowerOutlet.getHeldOutlet(player) ~= nil
        or (ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil) then return end
    local state = unit.adsWallHeater
    if not state.portable then
        -- Wall-mounted controls are only on the local +Z side of the wall.
        local _, _, side = worldToLocal(unit.rootNode, getWorldTranslation(player.rootNode))
        if side <= 0 then return end
    end
    return node
end

function M.getControlKey(unit, player, action)
    local node = M.getAccessibleNode(unit, player)
    if node == nil then return end
    local label, expected = M.getSetting(unit.adsWallHeater, action)
    if label ~= nil then return label, node, expected end
end

function M.getSetting(state, action)
    if action == ACTION.POWER then
        if state.enabled then return "ads_roomHeater_turnOff", 1 end
        return "ads_roomHeater_turnOn", 0
    elseif action == ACTION.MODE then
        return "ads_roomHeater_changeMode", state.mode
    elseif action == ACTION.TARGET then
        return "ads_roomHeater_changeTarget", state.target
    elseif action == ACTION.TIMER then
        return state.timerEnabled and "ads_roomHeater_disableTimer" or "ads_roomHeater_enableTimer",
            state.timerEnabled and 1 or 0
    elseif action == ACTION.START then
        return "ads_roomHeater_startHour", state.startHour
    elseif action == ACTION.STOP then
        return "ads_roomHeater_stopHour", state.stopHour
    elseif action == ACTION.PACK and not state.portable then
        return "ads_roomHeater_pack", state.enabled and 1 or 0
    end
end

local function requestServer(unit, player, action, expected, reverse, connection)
    if unit == nil or not unit.isServer or player == nil then return false end
    if reverse and not M.canStepBack(action) then return false end
    local label, _, current = M.getControlKey(unit, player, action)
    if label == nil or current ~= expected then return false end
    local step = reverse and -1 or 1
    if action == ACTION.POWER then
        return ADS_WallHeater.setEnabled(unit, current == 0)
    elseif action == ACTION.MODE then
        return ADS_WallHeater.setMode(unit, (current - 1 + step) % 3 + 1)
    elseif action == ACTION.TIMER then
        return ADS_WallHeater.setTimerEnabled(unit, current == 0)
    elseif action == ACTION.START then
        return ADS_WallHeater.setStartHour(unit, (current + step) % 24)
    elseif action == ACTION.STOP then
        return ADS_WallHeater.setStopHour(unit, (current + step) % 24)
    elseif action == ACTION.PACK then
        return ADS_HeaterDelivery.packServer(unit, player, connection)
    end
    local heat = ADS_Config.ROOM_PROBE.HEAT
    local nextTarget = current + step * heat.TARGET_STEP_C
    if nextTarget > heat.TARGET_MAX_C then nextTarget = heat.TARGET_MIN_C end
    if nextTarget < heat.TARGET_MIN_C then nextTarget = heat.TARGET_MAX_C end
    return ADS_WallHeater.setTarget(unit, nextTarget)
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M.sendPackDenied(unit, connection)
    local event = M.emptyNew()
    event.unit, event.action, event.expected = unit, ACTION.PACK, 0
    connection:sendEvent(event)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.unit)
    streamWriteUIntN(streamId, self.action, 3)
    streamWriteUIntN(streamId, self.expected + (self.reverse and REVERSE_BIT or 0), 8)
end

function M:readStream(streamId, connection)
    local unit = NetworkUtil.readNodeObject(streamId)
    local action = streamReadUIntN(streamId, 3)
    local expected = streamReadUIntN(streamId, 8)
    if g_currentMission == nil then return end
    if connection:getIsServer() then
        if action == ACTION.PACK then ADS_HeaterDelivery.showDenied(true) end
        return
    end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    local ok = requestServer(unit, player, action, expected % REVERSE_BIT, expected >= REVERSE_BIT, connection)
    if not ok and action == ACTION.PACK and player ~= nil and M.getControlNode(unit) and not unit.adsWallHeater.portable then
        M.sendPackDenied(unit, connection)
    end
end

function M.request(unit, player, action, expected, reverse)
    if unit == nil or expected == nil then return false end
    if unit.isServer then return requestServer(unit, player, action, expected, reverse) end
    if reverse and not M.canStepBack(action) then return false end
    local label, _, current = M.getControlKey(unit, player, action)
    if label == nil or current ~= expected then return false end
    local event = M.emptyNew()
    event.unit, event.action, event.expected = unit, action, expected
    event.reverse = reverse
    g_client:getServerConnection():sendEvent(event)
    return true
end

-- Heater controls send the action and the setting observed when the player
-- pressed it. The server validates both and applies one step. The unit's
-- usual synchronization carries the confirmed settings to all clients.
-- Reserved action zero only requests a fresh room layout after a missed update.
ADS_WallHeaterEvent = ADS_WallHeaterEvent or {}
local M = ADS_WallHeaterEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_WallHeaterEvent")

M.ACTION = {POWER = 1, MODE = 2, TARGET = 3}
local ACTION = M.ACTION
local REQUEST_LAYOUT = 0

function M.getControlNode(unit, action)
    if ADS_WallHeater == nil or unit == nil or not ADS_WallHeater.instances[unit]
        or unit.isDeleted or unit.isDeleting or unit.markedForDeletion
        or unit.rootNode == nil or unit.rootNode == 0 or unit.adsWallHeater == nil then return end
    local state = unit.adsWallHeater
    if action == ACTION.TARGET and state.thermostat ~= nil and state.thermostat ~= 0 then return state.thermostat end
    return state.switch ~= nil and state.switch ~= 0 and state.switch or unit.rootNode
end

function M.getControlKey(unit, player, action)
    if action ~= ACTION.POWER and action ~= ACTION.MODE and action ~= ACTION.TARGET then return end
    local node = M.getControlNode(unit, action)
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
    if action == ACTION.POWER then
        if state.enabled then return "ads_roomHeater_turnOff", node, 1 end
        return "ads_roomHeater_turnOn", node, 0
    elseif action == ACTION.MODE then
        return "ads_roomHeater_changeMode", node, state.mode
    elseif action == ACTION.TARGET then
        return "ads_roomHeater_changeTarget", node, state.target
    end
end

local function requestServer(unit, player, action, expected)
    if unit == nil or not unit.isServer then return false end
    local label, _, current = M.getControlKey(unit, player, action)
    if label == nil or current ~= expected then return false end
    if action == ACTION.POWER then
        return ADS_WallHeater.setEnabled(unit, current == 0)
    elseif action == ACTION.MODE then
        return ADS_WallHeater.setMode(unit, current % 3 + 1)
    end
    local heat = ADS_Config.ROOM_PROBE.HEAT
    local nextTarget = current + heat.TARGET_STEP_C
    return ADS_WallHeater.setTarget(unit, nextTarget <= heat.TARGET_MAX_C and nextTarget or heat.TARGET_MIN_C)
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    NetworkUtil.writeNodeObject(streamId, self.unit)
    streamWriteUIntN(streamId, self.action, 2)
    streamWriteUIntN(streamId, self.expected, 8)
end

function M:readStream(streamId, connection)
    local unit = NetworkUtil.readNodeObject(streamId)
    local action = streamReadUIntN(streamId, 2)
    local expected = streamReadUIntN(streamId, 8)
    if connection:getIsServer() or g_currentMission == nil then return end
    local players = g_currentMission.playerSystem
    local player = players ~= nil and players:getPlayerByConnection(connection) or nil
    if action == REQUEST_LAYOUT then
        -- Layouts are public to all replicas, even outside interaction range.
        if player and expected == 0 and M.getControlNode(unit) and unit:getIsSynchronized() then
            ADS_WallHeater.resendLayout(unit)
        end
        return
    end
    requestServer(unit, player, action, expected)
end

function M.requestLayout(unit)
    local connection = g_client:getServerConnection()
    if not connection or not unit:getIsSynchronized() then return end
    local event = M.emptyNew()
    event.unit, event.action, event.expected = unit, REQUEST_LAYOUT, 0
    connection:sendEvent(event)
end

function M.request(unit, player, action, expected)
    if unit == nil or expected == nil then return false end
    if unit.isServer then return requestServer(unit, player, action, expected) end
    local label, _, current = M.getControlKey(unit, player, action)
    if label == nil or current ~= expected then return false end
    local event = M.emptyNew()
    event.unit, event.action, event.expected = unit, action, expected
    g_client:getServerConnection():sendEvent(event)
    return true
end

local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_WallHeaterEvent.lua")
local switch = ADS_WallHeaterEvent
local action = switch.ACTION
local heat = ADS_Config.ROOM_PROBE.HEAT

local player = {
    farmId = 1, rootNode = {x = 0, y = 0, z = 1},
    getHeldHandTool = function(self) return self.held end,
    getIsInVehicle = function(self) return self.inVehicle end,
    getAreHandsHoldingObject = function(self) return self.carrying end
}
local heater = {
    farmId = 1, rootNode = {x = 0, y = 3, z = 0}, isServer = true,
    getIsSynchronized = function(self) return not self.loading end,
    adsWallHeater = {enabled = false, switch = {x = 0, y = 3, z = 0.3},
        thermostat = {x = 1, y = 3, z = 0.3}, mode = 3, target = heat.TARGET_C}
}
local replica = {farmId = 1, rootNode = heater.rootNode, getIsSynchronized = heater.getIsSynchronized,
    adsWallHeater = {enabled = false, switch = heater.adsWallHeater.switch,
        thermostat = heater.adsWallHeater.thermostat, mode = 3, target = heat.TARGET_C}}

function getWorldTranslation(node) return node.x, node.y, node.z end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
g_currentMission = {
    accessHandler = {canPlayerAccess = function(_, placeable, p) return placeable.farmId == p.farmId end},
    playerSystem = {getPlayerByConnection = function(_, connection)
        if connection == world.toClient then return player end
    end}
}
local switches, modeChanges, targetChanges = 0, 0, 0
ADS_WallHeater = {
    instances = {[heater] = true, [replica] = true},
    setEnabled = function(placeable, enabled)
        assert(placeable == heater, "only the server applies the requested state")
        placeable.adsWallHeater.enabled = enabled
        switches = switches + 1
        return true
    end,
    setMode = function(unit, mode)
        assert(unit == heater)
        unit.adsWallHeater.mode = mode
        modeChanges = modeChanges + 1
        return true
    end,
    setTarget = function(unit, target)
        assert(unit == heater)
        unit.adsWallHeater.target = target
        targetChanges = targetChanges + 1
        return true
    end
}
function NetworkUtil.writeNodeObject(stream, placeable)
    assert(placeable == replica or placeable == heater)
    NetworkUtil.writeNodeObjectId(stream, 21)
end
function NetworkUtil.readNodeObject(stream)
    if NetworkUtil.readNodeObjectId(stream) == 21 then return heater end
end
local request
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event) request = event end}
end}

assert(switch.getControlNode(heater, action.POWER) == heater.adsWallHeater.switch)
assert(switch.getControlNode(heater, action.TARGET) == heater.adsWallHeater.switch)
assert(switch.request(replica, player, action.POWER, 0))
assert(not replica.adsWallHeater.enabled and switches == 0, "client waits for authoritative state")
g_localPlayer = nil -- headless receiving side uses the player from the connection
local function receive(connection, requestedAction, expected)
    local stream = {}
    local event = switch.emptyNew()
    event.unit, event.action, event.expected = request.unit, requestedAction or request.action, expected or request.expected
    event.reverse = request.reverse
    event:writeStream(stream, world.toServer)
    switch.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream)
end

receive(world.toServer)
receive({getIsServer = world.toClient.getIsServer})
player.farmId = 2
receive(world.toClient)
player.farmId, player.rootNode.z = 1, ADS_Config.ROOM_PROBE.HEAT.REACH_M
receive(world.toClient)
player.rootNode.z = -1
receive(world.toClient)
player.rootNode.z, player.inVehicle = 1, true
receive(world.toClient)
player.inVehicle, player.carrying = false, true
receive(world.toClient)
player.carrying, player.held = false, {}
receive(world.toClient)
player.held, heater.loading = nil, true
receive(world.toClient)
heater.loading, ADS_WallHeater.instances[heater] = false, nil
receive(world.toClient)
ADS_WallHeater.instances[heater] = true
heater.markedForDeletion = true
receive(world.toClient)
heater.markedForDeletion = false
local heldLead = {}
ADS_MainsCord = {getHeld = function() return heldLead end}
receive(world.toClient)
heldLead = nil
receive(world.toClient, 0, 1)
receive(world.toClient, action.POWER, 255)
assert(switches == 0, "server rejects requests without an eligible player and live, reachable heater")

receive(world.toClient)
receive(world.toClient)
assert(heater.adsWallHeater.enabled and switches == 1, "duplicate requests do not toggle the switch twice")

assert(switch.request(replica, player, action.MODE, 3))
receive(world.toClient, action.MODE, 4)
receive(world.toClient)
receive(world.toClient)
assert(heater.adsWallHeater.mode == 1 and modeChanges == 1, "full cycles to fan once")
assert(replica.adsWallHeater.mode == 3, "client does not predict the new mode")

assert(switch.request(replica, player, action.TARGET, heat.TARGET_C))
heater.adsWallHeater.switch = {x = 8, y = 3, z = 0.3}
receive(world.toClient)
assert(targetChanges == 0, "all wheel actions require reach to the shared control")
heater.adsWallHeater.switch = replica.adsWallHeater.switch
heater.adsWallHeater.thermostat = nil
assert(switch.getControlNode(heater, action.TARGET) == heater.adsWallHeater.switch)
receive(world.toClient, action.TARGET, heat.TARGET_C + 1)
receive(world.toClient)
receive(world.toClient)
assert(heater.adsWallHeater.target == heat.TARGET_C + heat.TARGET_STEP_C and targetChanges == 1)
assert(replica.adsWallHeater.target == heat.TARGET_C, "client does not predict the target")

-- The same event can identify a portable vehicle. Its controls are accessible
-- from the rear, but reach, empty hands, and farm access still apply.
heater.adsWallHeater.portable, replica.adsWallHeater.portable = true, true
player.rootNode.z = -1
assert(switch.request(replica, player, action.MODE, 3))
receive(world.toClient)
assert(modeChanges == 1, "an old mode selection does not change the new one")
replica.adsWallHeater.mode = 1
assert(switch.request(replica, player, action.MODE, 1))
player.farmId = 2
receive(world.toClient)
assert(heater.adsWallHeater.mode == 1)
player.farmId = 1
receive(world.toClient)
assert(heater.adsWallHeater.mode == 2 and modeChanges == 2)

-- A remote player edits the daily schedule on a portable unit. Switching
-- pages is local. Each actual change carries only the observed setting.
for _, data in ipairs({
    {action.TIMER, "timerEnabled", "setTimerEnabled", false, 0, true},
    {action.START, "startHour", "setStartHour", 23, 23, 0},
    {action.STOP, "stopHour", "setStopHour", 7, 7, 8}
}) do
    local id, key, setter, initial, observed, result = unpack(data)
    heater.adsWallHeater[key], replica.adsWallHeater[key] = initial, initial
    local changes = 0
    ADS_WallHeater[setter] = function(unit, value)
        assert(unit == heater and value == result)
        unit.adsWallHeater[key] = value
        changes = changes + 1
        return true
    end
    assert(switch.request(replica, player, id, observed))
    player.farmId = 2
    receive(world.toClient)
    player.farmId = 1
    receive(world.toClient, id, 255)
    receive(world.toClient, 7, observed)
    assert(changes == 0)
    receive(world.toClient)
    receive(world.toClient)
    assert(changes == 1 and heater.adsWallHeater[key] == result and replica.adsWallHeater[key] == initial)
    if id ~= action.TIMER then
        replica.adsWallHeater[key], result = result, initial
        assert(switch.request(replica, player, id, heater.adsWallHeater[key], true))
        receive(world.toClient)
        receive(world.toClient)
        assert(changes == 2 and heater.adsWallHeater[key] == initial, "a remote reverse click is applied once")
    end
end
assert(not switch.request(heater, player, action.TIMER, 1, true))
assert(not switch.request(heater, player, action.POWER, 1, true))
receive(world.toClient, action.POWER, 1)
assert(switches == 1, "the server rejects a reverse flag on a switch")

heater.adsWallHeater.switch = 0
assert(switch.getControlNode(heater, action.POWER) == heater.rootNode)
assert(switch.request(heater, player, action.POWER, 1))
assert(not heater.adsWallHeater.enabled and switches == 2 and heater.adsWallHeater.mode == 2)
assert(switch.request(heater, player, action.MODE, 2))
assert(heater.adsWallHeater.mode == 3, "mode can be set while off")
for temperature = heater.adsWallHeater.target, heat.TARGET_MAX_C, heat.TARGET_STEP_C do
    assert(switch.request(heater, player, action.TARGET, temperature))
    local nextTarget = temperature + heat.TARGET_STEP_C
    assert(heater.adsWallHeater.target == (nextTarget <= heat.TARGET_MAX_C and nextTarget or heat.TARGET_MIN_C))
end
assert(heater.adsWallHeater.target == heat.TARGET_MIN_C, "the highest target cycles to the lowest")
assert(switch.request(heater, player, action.TARGET, heat.TARGET_MIN_C, true))
assert(heater.adsWallHeater.target == heat.TARGET_MAX_C)
assert(switch.request(heater, player, action.TARGET, heat.TARGET_MAX_C))
-- The old retry action can no longer trigger a broadcast through a heater.
receive(world.toClient, 0, 0)
assert(switches == 2 and heater.adsWallHeater.target == heat.TARGET_MIN_C)

local packs, denied, reply = 0, 0, nil
ADS_HeaterDelivery = {
    packServer = function(unit, who, connection)
        assert(unit == heater and who == player and connection == world.toClient)
        packs = packs + 1
        return packs == 1
    end,
    showDenied = function(pack) assert(pack); denied = denied + 1 end
}
world.toClient.sendEvent = function(_, event) reply = event end
assert(not switch.request(replica, player, action.PACK, 0), "portable heaters cannot be repacked")
heater.adsWallHeater.portable, replica.adsWallHeater.portable = false, false
player.rootNode.z = 1
replica.adsWallHeater.enabled = false
assert(not switch.request(replica, player, action.PACK, 0, true))
assert(switch.request(replica, player, action.PACK, 0))
assert(packs == 0)
receive(world.toClient, action.PACK, 128)
receive(world.toClient, action.PACK, 1)
assert(packs == 0, "reverse and stale requests never reach the loader")
reply = nil
receive(world.toClient)
assert(packs == 1 and not reply)
receive(world.toClient)
assert(packs == 2 and reply and reply.action == action.PACK)
local response = {}
reply:writeStream(response, world.toClient)
switch.emptyNew():readStream(response, world.toServer)
assert(denied == 1 and packs == 2, "server refusal only gives feedback")
print("ADS_WallHeaterEventTest: PASS")

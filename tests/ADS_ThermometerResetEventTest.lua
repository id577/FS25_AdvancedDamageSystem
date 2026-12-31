local world = dofile("tests/ADS_DrumFixture.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_ThermometerResetEvent.lua")
local reset = ADS_ThermometerResetEvent

local player = {
    farmId = 1, rootNode = {x = 0, y = 0, z = 1},
    getHeldHandTool = function(self) return self.held end,
    getIsInVehicle = function(self) return self.inVehicle end,
    getAreHandsHoldingObject = function(self) return self.carrying end
}
local function newThermometer(isServer, hasButton)
    return {
        farmId = 1, rootNode = {x = 0, y = 2, z = 0}, isServer = isServer, isClient = true,
        getIsSynchronized = function(self) return not self.loading end,
        adsThermometer = {
            reset = hasButton and {x = 0, y = 2, z = 0.1} or nil,
            current = 10, minimum = 5, maximum = 15
        }
    }
end
local thermometer, replica, t10 = newThermometer(true, true), newThermometer(false, true), newThermometer(true, false)

function getWorldTranslation(node) return node.x, node.y, node.z end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
g_currentMission = {
    missionDynamicInfo = {isMultiplayer = true},
    accessHandler = {canPlayerAccess = function(_, item, p) return item.farmId == p.farmId end},
    playerSystem = {getPlayerByConnection = function(_, connection)
        if connection == world.toClient then return player end
    end}
}
local resets = 0
ADS_Thermometer = {
    instances = {[thermometer] = true, [replica] = true, [t10] = true},
    reset = function(placeable)
        assert(placeable == thermometer, "only the authoritative T20M resets")
        local state = placeable.adsThermometer
        state.minimum, state.maximum = state.current, state.current
        resets = resets + 1
        return true
    end
}
local incoming = thermometer
function NetworkUtil.writeNodeObject(stream, placeable)
    assert(placeable == replica or placeable == thermometer)
    NetworkUtil.writeNodeObjectId(stream, 21)
end
function NetworkUtil.readNodeObject(stream)
    if NetworkUtil.readNodeObjectId(stream) == 21 then return incoming end
end
local request
g_client = {getServerConnection = function()
    return {sendEvent = function(_, event) request = event end}
end}
local confirmations, clicks = {}, {}
function g_server:broadcastEvent(event, sendLocal, excluded, relevant)
    assert(event.placeable == thermometer and sendLocal == false and excluded == nil and relevant == thermometer)
    confirmations[#confirmations + 1] = event
end
ADS_Audio = {playAt = function(id, node, guardMs)
    assert(id == "world.button.press" and guardMs == nil)
    clicks[#clicks + 1] = node
end}

thermometer.adsThermometer.current = nil
assert(not reset.getControlKey(thermometer, player) and not reset.request(thermometer, player))
thermometer.adsThermometer.current = 10
local key, node = reset.getControlKey(replica, player)
assert(key == "ads_thermometer_reset" and node == replica.adsThermometer.reset)
assert(reset.getControlKey(t10, player) == nil and not reset.request(t10, player))
assert(reset.request(replica, player))
assert(replica.adsThermometer.minimum == 5 and replica.adsThermometer.maximum == 15 and resets == 0 and #clicks == 0,
    "the replica waits for server state and the click confirmation")
g_client, g_isDedicatedServer = nil, true
local function receive(connection, event)
    local stream = {}
    (event or request):writeStream(stream, connection == world.toServer and world.toClient or world.toServer)
    assert(#stream == 1, "the only payload is the placeable reference")
    reset.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream)
end

receive(world.toServer)
receive({getIsServer = world.toClient.getIsServer})
incoming = t10
receive(world.toClient)
incoming = nil
receive(world.toClient)
incoming = thermometer
player.farmId = 2
receive(world.toClient)
player.farmId, player.rootNode.z = 1, ADS_Config.ROOM_PROBE.HEAT.REACH_M + 1
receive(world.toClient)
player.rootNode.z = -1
local denied, locator = reset.getControlKey(thermometer, player, true)
assert(not denied and locator == thermometer.adsThermometer.reset)
receive(world.toClient)
player.rootNode.z, player.inVehicle = 1, true
receive(world.toClient)
player.inVehicle, player.carrying = false, true
receive(world.toClient)
player.carrying, player.held = false, {}
receive(world.toClient)
player.held, thermometer.loading = nil, true
receive(world.toClient)
thermometer.loading, thermometer.markedForDeletion = false, true
receive(world.toClient)
thermometer.markedForDeletion, ADS_Thermometer.instances[thermometer] = false, nil
receive(world.toClient)
ADS_Thermometer.instances[thermometer] = true
ADS_MainsCord = {getHeld = function() return {} end}
receive(world.toClient)
ADS_MainsCord = nil
local getHeldOutlet = ADS_PowerOutlet.getHeldOutlet
ADS_PowerOutlet.getHeldOutlet = function() return {} end
receive(world.toClient)
ADS_PowerOutlet.getHeldOutlet = getHeldOutlet
assert(resets == 0 and #clicks == 0 and #confirmations == 0,
    "server rejects requests without an eligible player and live, reachable reset button")

local state = thermometer.adsThermometer
state.current = 12
receive(world.toClient)
assert(resets == 1 and state.current == 12 and state.minimum == 12 and state.maximum == 12,
    "the server resets both extrema to its current reading")
assert(#confirmations == 1 and #clicks == 0, "the dedicated server sends the confirmation without playing it")
receive(world.toClient)
assert(resets == 2 and #confirmations == 2 and #clicks == 0,
    "a second press at the same reading confirms a separate click")

g_isDedicatedServer = false
incoming = replica
replica.loading = true
receive(world.toServer, confirmations[1])
replica.loading, replica.markedForDeletion = false, true
receive(world.toServer, confirmations[1])
replica.markedForDeletion = false
assert(#clicks == 0, "an unavailable replica cannot play a confirmation")
receive(world.toServer, confirmations[1])
receive(world.toServer, confirmations[2])
assert(#clicks == 2 and clicks[1] == replica.adsThermometer.reset and clicks[2] == clicks[1],
    "each confirmation plays at the replica's reset button")
assert(replica.adsThermometer.minimum == 5 and replica.adsThermometer.maximum == 15,
    "the audio event leaves reading updates to the usual stream")

incoming = thermometer
state.current = 13
assert(reset.request(thermometer, player) and resets == 3 and state.minimum == 13 and state.maximum == 13,
    "a host request uses the same server checks")
assert(#clicks == 3 and clicks[3] == state.reset and #confirmations == 3,
    "the listen host plays once and broadcasts to other clients")
receive(world.toServer, confirmations[3])
assert(#clicks == 3, "a confirmation cannot replay on the authoritative placeable")

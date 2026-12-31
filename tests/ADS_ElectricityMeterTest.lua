-- Use the real grid and server request path, with scene nodes and the
-- placeable stream supplied by this test in place of GIANTS Engine.
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 0
local confirmations = {}
g_server = {broadcastEvent = function(_, event, sendLocal, excluded, object)
    assert(not sendLocal and not excluded and object == event.item and object.isServer)
    confirmations[#confirmations + 1] = event
end}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
FarmManager = {SPECTATOR_FARM_ID = 0}
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 1}
local hour = 3600000
local env = {dayTime = 7 * hour}
local player = {rootNode = {x = 0, y = 0, z = 1}, farmId = 1,
    getHeldHandTool = function(self) return self.tool end,
    getAreHandsHoldingObject = function(self) return self.carrying end,
    getIsInVehicle = function(self) return self.driving end}
g_localPlayer = player
local sender = {getIsServer = function() return false end}
local teammate = setmetatable({rootNode = {x = 0.1, y = 0, z = 1}}, {__index = player})
local secondSender = {getIsServer = sender.getIsServer}
local server = {getIsServer = function() return true end}
g_currentMission = {environment = env, getFarmId = function() return player.farmId end,
    playerSystem = {getPlayerByConnection = function(_, who)
        if who == sender then return player end
        if who == secondSender then return teammate end
    end},
    accessHandler = {canPlayerAccess = function() return not player.denied end}}
local currency = "$"
g_i18n = {getCurrencySymbol = function() return currency end}
local writes, samples = 0, 0
function getWorldTranslation(n) return n.x, n.y, n.z end
getTranslation = getWorldTranslation
function worldToLocal(n, x, y, z) return x - n.x, y - n.y, z - n.z end
function localToWorld(n, x, y, z) return x + n.x, y + n.y, z + n.z end
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, VEHICLE = 8, DYNAMIC_OBJECT = 16, TREE = 32}
function getHasTrigger() return false end
function getParent(node) return node.parent end
local sightChecks = 0
function raycastAll(x, y, z, dx, dy, dz, length, callback, probe)
    sightChecks = sightChecks + 1
    assert(probe[callback](probe, {parent = probe.root}), "the cabinet's own selection hull must not obstruct the control")
    if player.blocked then probe[callback](probe, {}) end
end
function setTranslation(n, x, y, z) assert(not g_dedicatedServer); n.x, n.y, n.z = x, y, z end
function setRotation(n, x, y, z) n.ry, n.rz = y, z end
function setVisibility(n, value) assert(not g_dedicatedServer); n.visible = value end
function setShaderParameter(n, name, a, b, c, d)
    assert(not g_dedicatedServer)
    n[name], writes = {a, b, c, d}, writes + 1
end
ADS_RoomProbe = {gameTimeMs = function() return env.dayTime end}
ADS_WallHeater = {getLoadKW = function() return 0.04 end,
    flushElectricity = function() samples = samples + 1 end}
ADS_MainsCord = {getHeld = function(p) return p.cord end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Audio.lua")
local sounds = {}
function ADS_Audio.playAt(id, node)
    assert(not g_dedicatedServer, "the dedicated server never plays cabinet sounds")
    local cue = assert(ADS_Audio.getDefinition(id))
    assert(cue.scope == "world")
    sounds[#sounds + 1] = {name = cue.xmlKey, node = node}
end
local function heard(name, node)
    local cue = table.remove(sounds, 1)
    assert(cue and cue.name == name and cue.node == node, "expected " .. name .. " at the active control")
end
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_WallMount.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_ElectricityMeter.lua")
dofile("scripts/events/ADS_ElectricityMeterEvent.lua")
local grid, meter, event = ADS_Electricity, ADS_ElectricityMeter, ADS_ElectricityMeterEvent
local config = ADS_Config.ELECTRICITY
local cfg = config.METER
local function tick(dt)
    g_time = g_time + dt
    meter.update(dt)
end
local function unit(serverSide, owner, x, preview)
    local nodes = {}
    for _, key in ipairs({"doorPivot", "latchPivot", "menuButton", "resetButton", "display"}) do
        nodes["placeable.electricityMeter#" .. key] = {x = x or 0, y = 1.5, z = 0.1315}
    end
    local item = {isClient = true, isServer = serverSide, owner = owner or 1, propertyState = preview,
        rootNode = {x = x or 0, y = 1.55, z = 0},
        xmlFile = {getValue = function(_, name) return assert(nodes[name]) end},
        getOwnerFarmId = function(self) return self.owner end,
        getIsSynchronized = function(self) return not self.pending end}
    meter.onLoad(item)
    meter.onFinalizePlacement(item)
    return item, item.adsElectricityMeter
end
local function digits(lcd, prefix)
    local masks = {[0] = "", [63] = 0, [6] = 1, [91] = 2, [79] = 3, [102] = 4,
        [109] = 5, [125] = 6, [7] = 7, [127] = 8, [111] = 9}
    local str = ""
    for _, suffix in ipairs({"DigitsA", "DigitsB"}) do
        for _, v in ipairs(lcd[prefix .. suffix]) do str = str .. masks[v] end
    end
    local count = lcd.lcdState[prefix == "upper" and 3 or 4]
    return count == 0 and str or str:sub(1, -count - 1) .. "." .. str:sub(-count)
end
local function check(lcd, page, top, bottom)
    assert(lcd.visible and lcd.lcdState[1] == page)
    assert(digits(lcd, "upper") == top, digits(lcd, "upper") .. " vs " .. top)
    assert(digits(lcd, "lower") == bottom, digits(lcd, "lower") .. " vs " .. bottom)
end
local heater = {isServer = true, adsWallHeater = {}, getOwnerFarmId = function() return 1 end}
assert(grid.connect(heater))
grid.addEnergy(heater, 12.5, 7 * hour, 8 * hour)
grid.addEnergy(heater, 3.5, 21 * hour, 22 * hour)
local preview = unit(true, 1, 0, PlaceablePropertyState.CONSTRUCTION_PREVIEW)
assert(not meter.instances[preview])
local other, otherState = unit(true, 2)
local distant = unit(true, 1, 14)
tick(1000)
assert(samples == 0 and writes == 0 and not otherState.display.visible)
local item, state = unit(true)
local second, secondState = unit(true)
local lcd = state.display
assert(not lcd.visible, "do not show the factory test digits")
tick(1)
check(lcd, 0, "16.0", "16.0")
check(secondState.display, 0, "16.0", "16.0")
assert(lcd.lcdState[2] == 1 and samples == 1)
local lastWrites = writes
for _ = 1, 100 do tick(10) end
assert(samples == 2 and writes == lastWrites and #confirmations == 0, "no redundant shader or stream work")
assert(not event.request(item, player, "menu", 0))
assert(not event.request(other, player, "door", 0))
assert(not event.request(distant, player, "door", 0))
for _, key in ipairs({"cord", "tool", "driving", "carrying", "denied"}) do
    player[key] = true
    assert(not event.request(item, player, "door", 0))
    player[key] = nil
end
player.rootNode.z = -1
local denied, locator = ADS_ElectricityMeter.getControlKey(item, player, "door", true)
assert(not denied and locator)
assert(not event.request(item, player, "door", 0))
player.rootNode.z = 1
assert(not event.request(item, player, "door", 1) and not event.request(item, player, "bad", 0))
assert(sightChecks == 0, "reject invalid requests before raycasting")
player.blocked = true
assert(not event.request(item, player, "door", 0) and sightChecks == 1)
player.blocked = false
assert(#sounds == 0, "placement and rejected actions are silent")
assert(event.request(item, player, "door", 0))
heard("em100DoorOpen", state.doorPivot)
tick(cfg.LATCH_MS)
assert(state.latchPivot.rz == math.rad(-90) and state.doorPivot.ry == 0)
assert(not event.request(item, player, "menu", 0))
tick(cfg.DOOR_MS)
assert(state.doorPivot.ry == math.rad(-120) and #confirmations == 1)
assert(event.request(item, player, "menu", 0))
heard("instrumentButton", state.menuButton)
tick(cfg.BUTTON_MS / 2)
assert(math.abs(state.menuButton.z - 0.13005) < 1e-8)
check(lcd, 1, "12.5", "3.5")
tick(cfg.BUTTON_MS / 2)
assert(state.menuButton.z == 0.1315 and not event.request(item, player, "menu", 0))
assert(event.request(item, player, "menu", 1))
heard("instrumentButton", state.menuButton)
tick(cfg.BUTTON_MS)
check(lcd, 2, "0.04", "2.85")
assert(lcd.showEuro[1] == 0)
currency, env.dayTime = "€", 21 * hour
tick(1000)
assert(lcd.showEuro[1] == 1 and lcd.lcdState[2] == 2)
config.DUAL_RATE = false
tick(1000)
assert(lcd.lcdState[2] == 1)
config.ENABLED = false
tick(1000)
assert(lcd.lcdState[2] == 0 and digits(lcd, "lower") == "2.85")
config.ENABLED, config.DUAL_RATE = true, true

local data = {}
local xml = {setValue = function(_, key, value) data[key] = value end,
    getValue = function(_, key, fallback) if data[key] ~= nil then return data[key] end return fallback end}
meter.saveToXMLFile(item, xml, "p")
assert(data["p#open"] and data["p#page"] == 2)
local loaded, restored = unit(true)
meter.loadFromXMLFile(loaded, xml, "p", false)
tick(1)
check(restored.display, 2, "0.04", "2.85")
assert(restored.open and restored.doorPivot.ry == math.rad(-120))
meter.onDelete(loaded)

-- A remote player requests a page change. Only the authoritative response
-- changes the displayed page. Joining an open cabinet skips the animation.
function streamWriteBool(s, v) assert(type(v) == "boolean"); s[#s + 1] = v; return v end
function streamReadBool(s) local v = table.remove(s, 1); assert(type(v) == "boolean"); return v end
function streamWriteUIntN(s, v, n) assert(n == 2 and v >= 0 and v < 4); s[#s + 1] = v end
function streamReadUIntN(s, n) assert(n == 2); return table.remove(s, 1) end
NetworkUtil = {writeNodeObject = function(s, obj) s.object = obj end, readNodeObject = function(s) return s.object end}
local replica, copy = unit(false)
local wire = {}
meter.onWriteStream(item, wire)
meter.onReadStream(replica, wire)
assert(#wire == 0 and copy.page == 2 and copy.doorPivot.ry == math.rad(-120))
assert(#confirmations == 3, "the initial stream never replays previous actions")
assert(#sounds == 0, "animation updates, loading and joining an open meter are silent")
confirmations = {}
local function replicate()
    local response = table.remove(confirmations, 1)
    response:writeStream(wire, sender)
    assert(wire.object == item)
    wire.object = replica
    event.emptyNew():readStream(wire, server)
    assert(#wire == 0)
end
function server:sendEvent(request)
    request:writeStream(wire, self)
    assert(wire.object == replica)
    wire.object = item
end
g_client = {getServerConnection = function() return server end}
local function requestReset(who, denied)
    assert(event.request(replica, player, "reset", 2))
    assert(copy.page == 2 and state.page == 2)
    player.farmId = denied and 2 or 1
    event.emptyNew():readStream(wire, who)
    player.farmId = 1
    assert(#wire == 0)
end
requestReset({getIsServer = function() return false end})
requestReset(sender, true)
assert(#sounds == 0, "a client request cannot play a speculative click")
local unknownAction = {object = item, 3, 2}
event.emptyNew():readStream(unknownAction, sender)
assert(#unknownAction == 0)
assert(#confirmations == 0 and copy.page == 2 and state.page == 2)
-- Two members read page 2. A late MENU must not turn the page after the
-- first member pressed RESET, even once the button is free again.
assert(event.request(replica, teammate, "menu", 2))
local lateMenu = wire
wire = {}
requestReset(sender)
assert(#confirmations == 1 and copy.page == 2 and state.page == 0)
heard("instrumentButton", state.resetButton)
assert(#sounds == 0)
replicate()
heard("instrumentButton", copy.resetButton)
tick(cfg.BUTTON_MS / 2)
assert(math.abs(copy.resetButton.z - 0.13059) < 1e-8)
tick(cfg.BUTTON_MS / 2)
check(lcd, 0, "16.0", "16.0")
check(copy.display, 0, "16.0", "16.0")
event.emptyNew():readStream(lateMenu, secondSender)
assert(#lateMenu == 0 and #confirmations == 0 and state.page == 0)
assert(#sounds == 0, "a stale MENU press is silent")
assert(event.request(item, player, "reset", 0))
replicate()
heard("instrumentButton", state.resetButton)
heard("instrumentButton", copy.resetButton)
tick(cfg.BUTTON_MS / 2)
assert(copy.resetButton.z < 0.1315, "a second RESET still animates")
tick(cfg.BUTTON_MS / 2)
assert(event.request(item, player, "door", 1))
replicate()
heard("em100DoorClose", state.doorPivot)
heard("em100DoorClose", copy.doorPivot)
tick(cfg.DOOR_MS)
assert(copy.doorPivot.ry == 0 and copy.latchPivot.rz == math.rad(-90))
tick(cfg.LATCH_MS)
assert(copy.latchPivot.rz == 0 and not copy.open and not secondState.open)
-- Delay confirmations for a complete open/close cycle, then deliver
-- both to the same client frame. The closed door must stay closed.
assert(event.request(item, player, "door", 0))
tick(cfg.DOOR_MS + cfg.LATCH_MS)
assert(event.request(item, player, "door", 1))
assert(#confirmations == 2)
replicate()
assert(copy.open)
replicate()
heard("em100DoorOpen", state.doorPivot)
heard("em100DoorClose", state.doorPivot)
heard("em100DoorOpen", copy.doorPivot)
heard("em100DoorClose", copy.doorPivot)
assert(#sounds == 0, "each confirmed action plays once per peer")
tick(1)
assert(not copy.open and copy.doorPivot.ry == 0 and copy.latchPivot.rz == 0)
tick(cfg.DOOR_MS + cfg.LATCH_MS)
assert(#confirmations == 0)
assert(grid.getFarmReading(1).lifetimeKWh == 16 and grid.getFarmReading(1).cost == 2.85)
player.farmId = 2
tick(1000)
assert(not lcd.visible and not copy.display.visible)
check(otherState.display, 0, "0.00", "0.00")
player.farmId = 1
local original = grid.getFarmReading
grid.getFarmReading = function() return {kWh = 9999999.99, lifetimeKWh = 1000000000} end
tick(1000)
check(lcd, 0, "10000000", "99999999")
grid.getFarmReading = function() return nil end
tick(1000)
assert(not lcd.visible)
grid.getFarmReading = original
meter.clear()
assert(not next(meter.instances) and grid.getFarmReading(1).kWh == 16)

g_dedicatedServer, g_localPlayer = {}, nil
local host, headless = unit(true)
local before = samples
assert(event.request(host, player, "door", 0))
tick(1000)
assert(headless.doorPivot.ry == math.rad(-120) and samples == before)
assert(event.request(host, player, "menu", 0))
tick(1000)
assert(#confirmations == 2 and headless.page == 1 and samples == before)
meter.onDelete(host)
assert(not event.request(host, player, "menu", 1))

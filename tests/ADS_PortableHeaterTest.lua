-- Vehicle lifecycle, mains power and anchor changes of a portable heater.
-- Uses the real heater and cord with a synthetic room and world geometry.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
source = dofile
VehiclePropertyState = {SHOP_CONFIG = 1, OWNED = 2}
local SPEC = "spec_ADS_TEST.adsPortableHeater"
local CORD_SPEC = "spec_ADS_TEST.adsMainsCord"
local SAVE_KEY = "vehicles.vehicle(0).ADS_TEST.adsPortableHeater"
local RATING_KW = 15
local player = {hands = {spec_hands = {}}}
local handsChecks = 0
g_currentMission = {
    isMissionStarted = false,
    playerSystem = {
        getPlayerCount = function() return 1 end,
        getPlayerByIndex = function() handsChecks = handsChecks + 1 return player end
    }
}

local translations = 0
function getWorldTranslation(node)
    translations = translations + 1
    return node.x, node.y or 0, node.z or 0
end
function entityExists(node) return node ~= nil end
function getTerrainHeightAtWorldPos() return 0 end

local function schema()
    return {register = function(self, kind, path) self[path] = kind end}
end
XMLValueType = {FLOAT = 1, INT = 2, BOOL = 3, NODE_INDEX = 4, STRING = 5}
Vehicle = {xmlSchema = schema(), xmlSchemaSavegame = schema()}
SpecializationUtil = {
    registerEventListener = function(vehicleType, event, specialization)
        assert(type(specialization[event]) == "function")
        vehicleType[event] = specialization[event]
    end
}

ADS_Thermal = {getEnvironmentTemperature = function() return 5 end}
local hour = 22
ADS_RoomProbe = {refreshRemote = function() end, flushHeat = function() end,
    gameTimeMs = function() return hour * 3600000 end}
ADS_RoomHeating = {}
function ADS_RoomHeating.install(x, y, z, power, owner)
    local state = owner.adsWallHeater
    assert(state.source == nil and x == owner.discharge.x and y == 0 and z == 0)
    state.source = {
        id = 1, power = state.supplied and power or 0,
        site = {heat = {carrier = owner, zones = {}}, savedBays = state.savedBays}
    }
    state.savedBays = nil
    return 1
end
function ADS_RoomHeating.setPower(id, power, owner)
    assert(id == owner.adsWallHeater.source.id)
    owner.adsWallHeater.source.power = power
end
function ADS_RoomHeating.remove(id, owner)
    assert(id == owner.adsWallHeater.source.id)
    owner.adsWallHeater.source = nil
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_PortableHeater.lua")

local Portable, Cord, Outlet, Shared = ADS_PortableHeater, ADS_MainsCord, ADS_PowerOutlet, ADS_WallHeater
local setSupply = Shared.setSupply
function Shared.setSupply(vehicle, supplied, moved)
    assert(vehicle.isServer and Shared.instances[vehicle] and not (supplied and moved))
    vehicle.supplyChecks = vehicle.supplyChecks + 1
    vehicle.moved = moved
    setSupply(vehicle, supplied, moved)
end

local STEP = ADS_Config.ROOM_PROBE.HEAT.PORTABLE_UPDATE_MS
local MOVE = ADS_Config.ROOM_PROBE.HEAT.PORTABLE_MOVE_M
Portable.initSpecialization()
assert(Vehicle.xmlSchema["vehicle.roomHeater#outlet"] == XMLValueType.NODE_INDEX)
assert(Vehicle.xmlSchemaSavegame["vehicles.vehicle(?).ADS_TEST.adsPortableHeater#enabled"] == XMLValueType.BOOL)
assert(Vehicle.xmlSchemaSavegame["vehicles.vehicle(?).ADS_TEST.adsPortableHeater#timerEnabled"] == XMLValueType.BOOL)
local events = {}
Portable.registerEventListeners(events)

local function xml(values)
    local file = values or {}
    function file:getValue(path, default)
        local value = self[path]
        if value == nil then return default end
        return value
    end
    function file:setValue(path, value) self[path] = value end
    return file
end

local function newHeater(isClient, propertyState)
    local heater = {
        isServer = not isClient, propertyState = propertyState or VehiclePropertyState.OWNED,
        rootNode = {x = 0}, discharge = {x = 0.2}, supplyChecks = 0,
        getIsControlled = function(self) return self.pushed end,
        getLastSpeed = function(self) return self.speed or 0 end,
        raiseActive = function() end,
        raiseDirtyFlags = function(self, flag) self.dirty = flag end,
        nextFlag = 1,
        getNextDirtyFlag = function(self)
            local flag = self.nextFlag
            self.nextFlag = flag * 2
            return flag
        end,
        [SPEC] = {}
    }
    heater.xmlFile = xml({["vehicle.roomHeater#powerKW"] = RATING_KW, ["vehicle.roomHeater#outlet"] = heater.discharge})
    heater[CORD_SPEC] = {storedCord = 0, plugPoint = heater.rootNode, cordOutlet = heater.rootNode}
    events.onLoad(heater)
    return heater
end

local preview, heater = newHeater(false, VehiclePropertyState.SHOP_CONFIG), newHeater()
preview.adsWallHeater.enabled = true
events.onRegistered(preview)
assert(not Shared.instances[preview] and not Shared.setEnabled(preview, false))

local restored = newHeater()
local bayKey = SAVE_KEY .. ".bay(0)#"
local savedBays = xml({[bayKey .. "x"] = 0, [bayKey .. "y"] = 0, [bayKey .. "z"] = 0, [bayKey .. "temperature"] = 10})
events.onPostLoad(restored, {key = "vehicles.vehicle(0)", xmlFile = savedBays, resetVehicles = true})
assert(restored.adsWallHeater.savedBays == nil)
events.onPostLoad(restored, {key = "vehicles.vehicle(0)", xmlFile = savedBays})
local saved = xml()
events.saveToXMLFile(restored, saved, SAVE_KEY)
assert(saved[bayKey .. "temperature"] == 10 and saved[SAVE_KEY .. "#enabled"] == false)
events.onRegistered(restored)
events.onRegistered(heater)
Portable.update(STEP * 10)
assert(translations == 0 and handsChecks == 0, "do not sample vehicle physics before mission start")
g_currentMission.isMissionStarted = true
Portable.update(STEP - 1)
assert(translations == 0)
Portable.update(1)
assert(translations == 1 and restored.supplyChecks == 1 and not restored.adsWallHeater.supplied and not restored.moved)
Shared.update(0)
assert(restored.adsWallHeater.source.power == 0 and restored.adsWallHeater.savedBays == nil)
assert(restored.adsWallHeater.source.site.savedBays[1].temperature == 10)
Portable.update(STEP)
local before = translations
Portable.update(STEP * 10)
assert(translations == before and heater.supplyChecks == 0, "disabled heaters are dormant after restoration")

local remote = {getIsServer = function() return false end}
local server = {getIsServer = function() return true end}
local client, stream = newHeater(true), {}
events.onRegistered(client)
assert(Shared.instances[client])
function streamWriteBool(data, value)
    assert(type(value) == "boolean")
    data[#data + 1] = value
    return value
end
function streamReadBool(data)
    data.cursor = (data.cursor or 0) + 1
    assert(type(data[data.cursor]) == "boolean")
    return data[data.cursor]
end
function streamWriteUIntN(data, value, bits)
    assert(value >= 0 and value < 2 ^ bits)
    data[#data + 1] = value
end
function streamReadUIntN(data, bits)
    data.cursor = (data.cursor or 0) + 1
    assert(type(data[data.cursor]) == "number" and data[data.cursor] < 2 ^ bits)
    return data[data.cursor]
end
bit32 = {btest = function(mask, flag) return math.floor(mask / flag) % 2 == 1 end}
events.onWriteStream(heater, stream, server)
events.onReadStream(client, stream, remote)
assert(#stream == 0 and stream.cursor == nil)
assert(Shared.setStartHour(heater, 22) and Shared.setStopHour(heater, 2) and Shared.setTimerEnabled(heater, true))
events.onWriteStream(heater, stream, remote)
events.onReadStream(client, stream, server)
assert(stream.cursor == #stream and client.adsWallHeater.enabled == heater.adsWallHeater.enabled)
assert(client.adsWallHeater.timerEnabled and client.adsWallHeater.startHour == 22 and client.adsWallHeater.stopHour == 2)
assert(Shared.setMode(heater, 2))
heater.dirty = nil
assert(Shared.setStopHour(heater, 3) and heater.dirty == heater.adsWallHeater.flag)
local update = {}
events.onWriteUpdateStream(heater, update, remote, heater.dirty)
events.onReadUpdateStream(client, update, 100, server)
assert(update.cursor == #update and client.adsWallHeater.mode == 2 and client.adsWallHeater.stopHour == 3)
assert(Shared.setMode(heater, 3))
events.onDelete(client)

local generator = {rootNode = {x = 0}, getLastSpeed = function() return 0 end}
local socket = {isServer = true, adsPowerOutlet = {node = generator.rootNode, generator = generator, powered = true}}
Outlet.outlets[socket] = true
local state = heater.adsWallHeater
assert(Shared.setEnabled(heater, true))
assert(not state.supplied and not heater.moved)
Cord.setEnds(heater, nil, socket)
local install = ADS_RoomHeating.install
ADS_RoomHeating.install = function() return nil, "No room" end
Portable.update(STEP)
Shared.update(0)
assert(state.supplied and state.working and state.roomIssue == "ads_roomHeater_noRoom")
assert(not state.source and state.output == 0 and Outlet.getLoadKW(socket) == RATING_KW)
hour = 27
Shared.update(0)
assert(state.enabled and state.supplied and not state.working and Outlet.getLoadKW(socket) == 0,
    "the portable heater stops at the overnight boundary without unplugging")
assert(Shared.setTimerEnabled(heater, false) and state.working and Outlet.getLoadKW(socket) == RATING_KW)
assert(Shared.setMode(heater, 2) and Outlet.getLoadKW(socket) == RATING_KW / 2)
assert(Shared.setTarget(heater, 5) and not state.working and Outlet.getLoadKW(socket) == 0)
assert(Shared.setTarget(heater, 15) and state.working and not Shared.hasPendingConnections())
assert(Shared.setMode(heater, 3))
Outlet.setPowered(socket, false)
Portable.update(STEP)
assert(not state.working and not state.roomIssue and Outlet.getLoadKW(socket) == 0)
ADS_RoomHeating.install = install
Outlet.setPowered(socket, true)
Portable.update(STEP)
Shared.update(0)
assert(state.supplied and state.source.power == RATING_KW and Outlet.getLoadKW(socket) == RATING_KW)
assert(Shared.setMode(heater, 2) and Outlet.getLoadKW(socket) == RATING_KW / 2)
assert(Shared.setMode(heater, 1) and Outlet.getLoadKW(socket) == ADS_Config.ROOM_PROBE.HEAT.FAN_KW[RATING_KW])
assert(Shared.setMode(heater, 3) and Outlet.getLoadKW(socket) == RATING_KW)
assert(Shared.setTarget(heater, 5) and Outlet.getLoadKW(socket) == 0)
assert(Shared.setTarget(heater, 15) and Outlet.getLoadKW(socket) == RATING_KW)
Outlet.setPowered(socket, false)
Portable.update(STEP)
assert(not state.supplied and state.source.power == 0 and Cord.getOutlet(heater) == socket and Outlet.getLoadKW(socket) == 0,
    "a stopped or tripped generator keeps the cord attached and cuts the load")
Outlet.setPowered(socket, true)
Portable.update(STEP)
assert(state.supplied and Outlet.getLoadKW(socket) == RATING_KW)

local function checkMove(field, value)
    heater[field] = value
    Portable.update(STEP)
    assert(not state.supplied and heater.moved and not state.source and Outlet.getLoadKW(socket) == 0)
    local checks = heater.supplyChecks
    Portable.update(STEP * 2)
    assert(heater.supplyChecks == checks, "do not invalidate the same source twice")
    heater[field] = nil
    Portable.update(STEP)
    Shared.update(0)
    assert(state.supplied and not heater.moved and state.source.power == RATING_KW)
end
checkMove("pushed", true)
checkMove("speed", ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD * 2)
checkMove("tensionMountObject", {})
checkMove("dynamicMountObject", {})
checkMove("getDynamicMountObject", function() return {} end)

player.hands.spec_hands.heldItemNode = heater.rootNode
Portable.update(STEP)
assert(not state.supplied and heater.moved, "a handheld unit cannot heat even before its world position changes")
player.hands.spec_hands.heldItemNode = nil
Portable.update(STEP)
assert(state.supplied)

heater.discharge.y = MOVE * 2
Portable.update(STEP)
assert(not state.supplied and heater.moved, "moving the outlet invalidates its heat source")
Portable.refresh(heater)
assert(not state.supplied, "a switch refresh does not count as a stationary sample")
Portable.update(STEP)
assert(state.supplied)

Shared.update(0)
assert(Shared.setEnabled(heater, false))
assert(not state.supplied and state.source.power == 0 and Outlet.getLoadKW(socket) == 0)
heater.discharge.x = heater.discharge.x + MOVE * 2
assert(Shared.setEnabled(heater, true))
assert(not state.supplied and heater.moved and not state.source,
    "the position is rechecked at switch-on after moving while off")
Portable.update(STEP)
assert(state.supplied)

ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
Cord.setEnds(heater, nil, nil)
Portable.update(STEP)
assert(state.supplied and Outlet.getLoadKW(socket) == 0)
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
Portable.update(STEP)
assert(not state.supplied)

local thermostat = {}
assert(Shared.setExternalControl(heater, thermostat, true, 18))
assert(not state.supplied and not state.working and Outlet.getLoadKW(socket) == 0)
Cord.setEnds(heater, nil, socket)
Portable.update(STEP)
Shared.update(0)
assert(state.supplied and state.target == 18 and Outlet.getLoadKW(socket) == RATING_KW)
assert(Shared.releaseExternalControl(heater, thermostat))
assert(not state.enabled and not state.supplied and Outlet.getLoadKW(socket) == 0)
events.onDelete(heater)
events.onDelete(restored)
before = translations
Portable.update(STEP)
assert(not Shared.instances[heater] and translations == before, "a removed heater leaves the update set")
print("Portable heater lifecycle, movement and powered cord demand passed")

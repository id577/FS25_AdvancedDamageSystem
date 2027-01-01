-- Wall placeables on a dedicated host. Geometry and thermodynamics are
-- exercised separately from the lifecycle of the appliance.
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_WallHeater.lua")
local M = ADS_WallHeater
local key = "placeables.placeable(0).ADS_TEST.adsWallHeater"
local subscriptions, sources = {}, {}
local installs, removals, flushes = 0, 0, 0
local floorHeight = 61

g_isDedicatedServer = true
g_currentMission = {isMissionStarted = true}
g_terrainNode = 1
MessageType = {CURRENT_MISSION_START = 1}
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 1}
g_messageCenter = {}
function g_messageCenter:subscribeOneshot(message, callback, target)
    assert(message == MessageType.CURRENT_MISSION_START and not subscriptions[target])
    subscriptions[target] = callback
end
function g_messageCenter:unsubscribe(message, target)
    assert(message == MessageType.CURRENT_MISSION_START)
    subscriptions[target] = nil
end

local function startMission()
    g_currentMission.isMissionStarted = true
    for target, callback in pairs(subscriptions) do
        subscriptions[target] = nil
        callback(target)
    end
end

-- A wall rotated 90 degrees: its local +Z faces world +X.
function localToWorld(node, x, y, z)
    return node.x + z, node.y + y, node.z - x
end
function getTerrainHeightAtWorldPos(terrain, x, y, z)
    assert(terrain == g_terrainNode and y > floorHeight)
    return floorHeight
end
ADS_Audio = {playAt = function() error("dedicated host requested audio") end}
ADS_RoomProbe = {flushHeat = function() flushes = flushes + 1 end}
ADS_RoomHeating = {}
function ADS_RoomHeating.install(x, y, z, power, owner)
    local state, node = owner.adsWallHeater, owner.rootNode
    assert(x == node.x + ADS_Config.ROOM_PROBE.HEAT.FRONT_OFFSET_M and y == floorHeight and z == node.z,
        "the heater seeds the floor on the discharge side, regardless of wall height or rotation")
    assert(power == state.power and state.source == nil and owner.isServer)
    installs = installs + 1
    local source = {
        id = installs,
        owner = owner,
        power = state.enabled and power or 0,
        site = {heat = {carrier = owner, zones = {}}, savedBays = state.savedBays}
    }
    state.source, state.savedBays, sources[source.id] = source, nil, source
    return source.id
end
function ADS_RoomHeating.setPower(id, power, owner)
    assert(sources[id].owner == owner)
    sources[id].power = power
    return true
end
function ADS_RoomHeating.remove(id, owner)
    assert(sources[id].owner == owner)
    sources[id], owner.adsWallHeater.source = nil, nil
    removals = removals + 1
    return true
end

local function xml(values)
    local document = values or {}
    function document:getValue(path, default)
        if self[path] ~= nil then return self[path] end
        return default
    end
    function document:setValue(path, value) self[path] = value end
    return document
end

local function newHeater(power, isServer, soundId)
    local root = {x = 20, y = floorHeight + 4, z = -30}
    local heater = {
        xmlFile = xml({
            ["placeable.roomHeater#powerKW"] = power,
            ["placeable.roomHeater#soundId"] = soundId,
            ["placeable.roomHeater#control"] = root
        }),
        rootNode = root,
        isServer = isServer ~= false,
        isClient = true,
        nextFlag = 1,
        dirtyFlags = {}
    }
    function heater:getNextDirtyFlag()
        local flag = self.nextFlag
        self.nextFlag = flag * 2
        return flag
    end
    function heater:raiseDirtyFlags(flag)
        self.dirtyFlags[flag] = true
    end
    M.onLoad(heater)
    return heater, heater.adsWallHeater
end

local function getRatedPower(model)
    local file = assert(io.open("objects/roomHeaters/" .. model .. ".xml"))
    local content = file:read("*a")
    file:close()
    return tonumber(content:match('<roomHeater%s+powerKW="([%d%.]+)"'))
end

local preview = newHeater(3)
preview.propertyState = PlaceablePropertyState.CONSTRUCTION_PREVIEW
M.onFinalizePlacement(preview)
assert(not M.instances[preview] and not M.setEnabled(preview, true))
M.onDelete(preview)
M.update(0)
assert(installs == 0, "construction previews never install or accept controls")

local heaters = {}
local models = {"w03", "w15", "w60"}
local ratings = {3, 15, 60}
for index, model in ipairs(models) do
    local power = getRatedPower(model)
    assert(power == ratings[index], "incorrect power in " .. model .. ".xml")
    local heater, state = newHeater(power)
    if model == "w03" then M.loadFromXMLFile(heater, xml(), key, false) end
    M.onFinalizePlacement(heater)
    M.update(0)
    assert(M.instances[heater] and not state.enabled and not state.source and installs == 0,
        "new and legacy appliances start switched off")
    heaters[index] = heater
end

for index, heater in ipairs(heaters) do
    local state = heater.adsWallHeater
    assert(M.setEnabled(heater, true) and heater.dirtyFlags[state.flag])
    assert(state.enabled and not state.source, "first activation schedules the building search")
    M.update(0)
    assert(state.source.power == state.power and installs == index)
    heater.dirtyFlags = {}
    assert(not M.setEnabled(heater, true) and not next(heater.dirtyFlags),
        "duplicate requests neither reinstall nor mark a change")
end

local first, firstState = heaters[1], heaters[1].adsWallHeater
assert(M.setEnabled(first, false) and first.dirtyFlags[firstState.flag] and firstState.source.power == 0)
assert(heaters[2].adsWallHeater.source.power == 15 and heaters[3].adsWallHeater.source.power == 60,
    "switching one appliance off leaves the other appliances powered")
assert(M.setEnabled(first, true) and firstState.source.power == 3)
M.update(0)
assert(installs == #heaters, "toggle reuses the established source")

local function assertBay(record, x, y, z, temperature)
    assert(record.x == x and record.y == y and record.z == z and record.temperature == temperature)
end

local restored = {}
for index, enabled in ipairs({true, false}) do
    M.setEnabled(first, enabled)
    local site = firstState.source.site
    site.heat.zones = {{x = 23.5, y = 61, z = -38, temperature = 14.5}}
    site.savedBays = {{x = 23.5, y = 61, z = -44, temperature = 8.25}}
    local saved = xml()
    M.saveToXMLFile(first, saved, key)
    assert(saved[key .. "#enabled"] == enabled and flushes == index)

    local copy, state = newHeater(3)
    M.loadFromXMLFile(copy, saved, key, false)
    assert(state.enabled == enabled and #state.savedBays == 2)
    assertBay(state.savedBays[1], 23.5, 61, -38, 14.5)
    assertBay(state.savedBays[2], 23.5, 61, -44, 8.25)
    g_currentMission.isMissionStarted = false
    M.onFinalizePlacement(copy)
    M.update(0)
    assert(subscriptions[copy] and not state.source, "wait for the building collision geometry at mission start")
    startMission()
    M.update(0)
    assert(not subscriptions[copy] and state.source and not state.savedBays)
    assert(state.source.power == (enabled and 3 or 0),
        "loaded residual heat survives an off switch without producing new heat")
    assertBay(state.source.site.savedBays[1], 23.5, 61, -38, 14.5)
    assertBay(state.source.site.savedBays[2], 23.5, 61, -44, 8.25)
    restored[index] = copy
end

local deleted = newHeater(3)
M.loadFromXMLFile(deleted, xml({[key .. "#enabled"] = true}), key, false)
g_currentMission.isMissionStarted = false
M.onFinalizePlacement(deleted)
assert(subscriptions[deleted])
M.onDelete(deleted)
assert(not subscriptions[deleted] and not M.instances[deleted])
startMission()
local queued = newHeater(3)
M.onFinalizePlacement(queued)
assert(M.setEnabled(queued, true))
M.onDelete(queued)
M.update(0)
assert(installs == #heaters + #restored, "deletion cancels both mission-start callbacks and queued searches")

-- A typed stream checks read/write order and the quantized payload bounds.
local function write(stream, value, kind)
    stream[#stream + 1] = {value = value, kind = kind}
    return value
end
local function read(stream, kind)
    stream.cursor = (stream.cursor or 0) + 1
    local entry = stream[stream.cursor]
    assert(entry and entry.kind == kind, "stream reader and writer disagree at field " .. stream.cursor)
    return entry.value
end
function streamWriteBool(stream, value)
    assert(type(value) == "boolean")
    return write(stream, value, "bool")
end
function streamReadBool(stream) return read(stream, "bool") end
function streamWriteFloat32(stream, value) return write(stream, ADS_Utils.toFloat32(value), "float32") end
function streamReadFloat32(stream) return read(stream, "float32") end
function streamWriteUIntN(stream, value, bits)
    assert(value >= 0 and value % 1 == 0 and value < 2 ^ bits)
    return write(stream, value, bits)
end
function streamReadUIntN(stream, bits) return read(stream, bits) end
bit32 = {btest = function(mask, flag) return math.floor(mask / flag) % 2 == 1 end}

local hourMs, clockMs = 3600000, 3600000
function ADS_RoomProbe.gameTimeMs() return clockMs end
local toClient = {getIsServer = function() return false end}
local toServer = {getIsServer = function() return true end}
-- External control uses the normal heater streams, including both warnings.
do
    local unit, state = newHeater(3)
    local remote, replica = newHeater(3, false)
    local owner, other = {}, {}
    assert(not M.setExternalControl(unit, owner, true, 18))
    M.onFinalizePlacement(unit)
    M.onFinalizePlacement(remote)
    assert(not M.setExternalControl(remote, owner, true, 18))
    assert(M.setTarget(unit, 25) and M.setStartHour(unit, 22) and M.setTimerEnabled(unit, true))
    for _, bad in ipairs({4, 31, 17.5, 0/0, "20"}) do
        assert(not M.setExternalControl(unit, owner, true, bad))
    end
    assert(not M.setExternalControl(unit, nil, true, 18))
    assert(not M.setExternalControl(unit, owner, 1, 18))
    assert(M.setExternalControl(unit, owner, true, 18))
    assert(state.enabled and not state.timerEnabled and state.scheduleOpen and state.target == 18)
    assert(not M.setExternalControl(unit, other, false, 20) and not M.releaseExternalControl(unit, other))
    assert(not M.setEnabled(unit, false) and not M.setTarget(unit, 15) and not M.setTimerEnabled(unit, true))
    assert(M.setMode(unit, 2))
    unit.dirtyFlags = {}
    for i = 1, 300 do assert(M.setExternalControl(unit, owner, true, 18)) end
    assert(not next(unit.dirtyFlags))
    local settings = xml()
    M.saveToXMLFile(unit, settings, key)
    local restoredUnit, manual = newHeater(3)
    M.loadFromXMLFile(restoredUnit, settings, key, false)
    assert(not manual.enabled and not manual.external and manual.target == 25 and manual.timerEnabled and manual.startHour == 22)
    for target = 5, 30 do
        assert(M.setExternalControl(unit, owner, true, target))
        for _, issue in ipairs({false, "ads_roomHeater_noRoom", "ads_roomHeater_roomLimit"}) do
            state.roomIssue = issue or nil
            local packet = {}
            M.onWriteStream(unit, packet, toClient)
            M.onReadStream(remote, packet, toServer)
            assert(packet.cursor == 8 and #packet == 8 and replica.target == target and replica.external)
            assert(replica.roomIssue == state.roomIssue and not replica.timerEnabled)
        end
        state.roomIssue = nil
    end
    local function sync()
        local packet = {}
        M.onWriteUpdateStream(unit, packet, toClient, state.flag)
        M.onReadUpdateStream(remote, packet, 0, toServer)
        assert(packet.cursor == #packet)
    end
    assert(M.setExternalControl(unit, owner, false, 17))
    sync()
    assert(replica.external and not replica.enabled and replica.target == 17 and not replica.roomIssue)
    assert(M.releaseExternalControl(unit, owner))
    sync()
    assert(not replica.external and not replica.enabled and replica.target == 25 and replica.timerEnabled and replica.startHour == 22)
    assert(not M.setTarget(unit, 18) and M.setTarget(unit, 20))
    function owner:addDeleteListener(listener) assert(not self.listener) self.listener = listener end
    function owner:removeDeleteListener(listener) assert(self.listener == listener) self.listener = nil end
    assert(M.setExternalControl(unit, owner, true, 19))
    owner.listener:onDeleteObject(owner)
    assert(not state.external and not state.enabled and state.target == 20)
    owner.listener = nil
    assert(M.setExternalControl(unit, owner, false, 19))
    M.onDelete(unit)
    M.onDelete(remote)
    assert(not owner.listener and not M.setExternalControl(unit, owner, true, 17))
end

do
    local zone = {x=0, y=0, z=0, area=1, capacity=1, loss=1, power=26, temperature=19,
        connected=true, ventilated=false, stages={}}
    local heat = {zones={zone}, links={}, seconds=1, outside=10}
    for target = 5, 30 do zone.stages[#zone.stages+1] = {target=target, on=true, power=1} end
    local copy
    for _, layout in ipairs({true, false}) do
        local packet = {}
        zone.stages[26].on = layout
        M.writeSnapshot(packet, heat, layout)
        copy = M.readSnapshot(packet, copy, layout, 123)
        assert(packet.cursor == #packet and copy.zones[1].stages[26].on == layout)
    end
end

local source = firstState.source
local site = source.site
local main = {id = 1, x = 20, y = floorHeight, z = -36, area = 96, capacity = 0.25, loss = 0.5,
    power = 3, output = 2, connected = true, ventilated = false, temperature = 14.54}
local wing = {id = 2, x = 20, y = floorHeight, z = -50, area = 48, capacity = 0.125, loss = 0.25,
    power = 0, output = 0, connected = false, ventilated = true, temperature = -3.76}
source.zone = main
site.jobs, site.status = {}, "closed"
local heat = site.heat
heat.zones, heat.links, heat.sources = {main, wing}, {{a = main, b = wing, k = 0.5}}, {source}
heat.outside, heat.seconds = -7.25, 30
assert(M.setEnabled(first, true))
assert(firstState.working and first.dirtyFlags[firstState.flag], "known cold room starts immediately")
first.dirtyFlags = {}
M.publish(site, 0)
assert(firstState.working and not next(first.dirtyFlags), "a new layout must not dirty the carrier")

local replica, replicaState = newHeater(3, false)
M.onFinalizePlacement(replica)
local stream = {}
M.onWriteStream(first, stream, toClient)
local fullSize = #stream
M.onReadStream(replica, stream, toServer)
assert(stream.cursor == fullSize and replicaState.enabled and replicaState.working)
assert(fullSize == 8 and not stream[fullSize].value and not replicaState.snapshot, "no room data on join")
assert(not replicaState.source and not next(replica.dirtyFlags), "replica owns neither a heat source nor dirty flags")

-- A dedicated server and two client connections. Exercise the event in
-- both directions including packet loss and unchanged readings.
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_RoomDiagnosticEvent.lua")
local diagnostic = ADS_RoomDiagnosticEvent
local observer = {x = 20, y = floorHeight, z = -36}
local other = {getIsServer = toClient.getIsServer}
local requests, lookups, replies = 0, 0, 0
local packet, recipient
g_time, g_server = 0, {}
g_currentMission.playerSystem = {getPlayerByConnection = function(_, connection)
    if connection == toClient or connection == other then return {} end
end}
function ADS_RoomHeating.findSite(x, y, z)
    lookups = lookups + 1
    if x == 20 and y == floorHeight and z == -36 then return site end
end
function ADS_RoomProbe.getRemoteView(id)
    if id == requests then return observer end
end
function ADS_RoomProbe.applyRemote(probe, id, result)
    assert(probe == observer and id == requests)
    observer.remoteHeat = result
end
function toClient:sendEvent(event)
    assert(self == recipient)
    replies = replies + 1
    packet = {}
    event:writeStream(packet, self)
end
other.sendEvent = toClient.sendEvent
function toServer:sendEvent(event)
    local data = {}
    event:writeStream(data, self)
    diagnostic.emptyNew():readStream(data, recipient)
    assert(data.cursor == #data)
end
g_client = {getServerConnection = function() return toServer end}
local syncMs = ADS_Config.ROOM_PROBE.HEAT.SYNC_MS
local function query(drop, connection, elapsed)
    g_time, requests = g_time + (elapsed or syncMs), requests + 1
    recipient, packet = connection or toClient, nil
    diagnostic.request(observer, requests)
    if not packet then return 0 end
    if drop then return #packet end
    local size = #packet
    streamWriteUIntN(packet, 173, 8)
    diagnostic.emptyNew():readStream(packet, toServer)
    assert(streamReadUIntN(packet, 8) == 173 and packet.cursor == #packet)
    return size
end
assert(query(false, {getIsServer = toClient.getIsServer}) == 0 and lookups == 0)
local layoutSize = query()
local snapshot = observer.remoteHeat
assert(layoutSize > 0 and replies == 1 and not next(first.dirtyFlags))
assert(query(false, nil, 0) == 0 and lookups == 1, "throttle repeated requests per connection")
assert(query(false, nil) == 0 and replies == 1, "no reply at equilibrium")
assert(snapshot.seconds == 30 and #snapshot.zones == 2 and #snapshot.links == 1)
assert(snapshot.zones[1].power == 3 and snapshot.zones[1].connected and snapshot.zones[2].ventilated)
assert(snapshot.links[1].a == snapshot.zones[1] and snapshot.links[1].b == snapshot.zones[2])
local function assertClose(actual, expected)
    assert(math.abs(actual - expected) < 0.00001)
end
assertClose(snapshot.outside, -7.2)
assertClose(snapshot.zones[1].temperature, 14.5)
assertClose(snapshot.zones[2].temperature, -3.8)

first.dirtyFlags = {}
main.temperature = 14.53
M.publish(site, syncMs)
assert(not next(first.dirtyFlags) and query() == 0, "sub-tenth changes in the same quantized step stay local")
main.temperature = 14.56
M.publish(site, syncMs - 1)
assert(not next(first.dirtyFlags) and query() == 0, "live temperatures use the configured synchronization interval")
M.publish(site, 1)
assert(not next(first.dirtyFlags), "temperature alone must not trigger an appliance update")

local function readUpdate(mask)
    local update = {}
    M.onWriteUpdateStream(first, update, toClient, mask)
    local size = #update
    streamWriteUIntN(update, 173, 8) -- next object in the same stream
    M.onReadUpdateStream(replica, update, 0, toServer)
    assert(streamReadUIntN(update, 8) == 173 and update.cursor == #update)
    return size
end
assert(readUpdate(0) == 1 and not replicaState.snapshot)
-- The original wire format included two presence bits. A delayed inline
-- layout or compact reading must not shift the following object's fields.
for _, layout in ipairs({true, false}) do
    local legacy = {}
    M.onWriteUpdateStream(first, legacy, toClient, firstState.flag)
    legacy[2].value, legacy[#legacy].value = layout, true
    streamWriteUIntN(legacy, 42, 16)
    M.writeSnapshot(legacy, firstState.snapshot, layout)
    streamWriteUIntN(legacy, 173, 8)
    M.onReadUpdateStream(replica, legacy, 0, toServer)
    assert(streamReadUIntN(legacy, 8) == 173 and legacy.cursor == #legacy and not replicaState.snapshot)
end
-- The two room warnings share the existing thermostat field. No setting
-- changes or extra bits, including the lowest and highest targets.
do
    local originalTarget = firstState.target
    for target = 5, 30, 5 do
        firstState.target = target
        for _, issue in ipairs({"ads_roomHeater_noRoom", "ads_roomHeater_roomLimit", false}) do
            firstState.roomIssue = issue or nil
            local join, fresh = {}, newHeater(3, false)
            M.onWriteStream(first, join, toClient)
            M.onReadStream(fresh, join, toServer)
            assert(join.cursor == fullSize and #join == fullSize and fresh.adsWallHeater.target == target)
            assert(fresh.adsWallHeater.roomIssue == firstState.roomIssue)
            readUpdate(firstState.flag)
            assert(replicaState.target == target and replicaState.roomIssue == firstState.roomIssue)
        end
    end
    firstState.target = originalTarget
end
assert(readUpdate(firstState.flag) == fullSize + 2 and not replicaState.snapshot)
local short = query()
assert(short > 0 and short < layoutSize and observer.remoteHeat == snapshot, "only the observer receives compact changes")
assertClose(snapshot.zones[1].temperature, 14.6)

assert(M.setMode(first, 2) and M.setTarget(first, 25))
assert(not M.setMode(first, 4) and not M.setTarget(first, 12) and not M.setTarget(first, 35))
assert(source.power == 1.5)
local settings = xml()
M.saveToXMLFile(first, settings, key)
local copy = newHeater(3)
M.loadFromXMLFile(copy, settings, key, false)
assert(copy.adsWallHeater.mode == 2 and copy.adsWallHeater.target == 25)
main.stages = {{power=1.5, target=25, on=true}, {power=1.5, target=10, on=false}}
-- A control event rebuilt the shared stages but publish hasn't run yet.
-- Even a previously queued carrier update must use the old layout.
readUpdate(firstState.flag)
assert(replicaState.target == 25 and snapshot.zones[1].stages == nil and query() == 0)
heat.layoutChanged = true
M.publish(site, 0)
assert(query() > short)
snapshot = observer.remoteHeat
assert(replicaState.mode == 2 and replicaState.target == 25 and snapshot.zones[1].stages[1].on)
assert(snapshot.zones[1].stages[2].target == 10 and not snapshot.zones[1].stages[2].on)
main.stages[1].on = false
M.publish(site, syncMs)
assert(query() == short + 2)
assert(not snapshot.zones[1].stages[1].on)
assert(M.setMode(first, 3) and M.setTarget(first, 15))

-- A zero useful output is independent of the switch and thermostat.
-- Leave the unit off in its dead band, then cross the restart threshold
-- within the same network temperature bin.
site.status, main.ventilated, main.output = "open", true, 0
main.temperature = ADS_Config.ROOM_PROBE.HEAT.TARGET_C
M.publish(site, syncMs)
readUpdate(firstState.flag)
assert(replicaState.enabled and not replicaState.working and firstState.output == 0)
first.dirtyFlags = {}
main.temperature = main.temperature - ADS_Config.ROOM_PROBE.HEAT.HYSTERESIS_C + 0.01
M.publish(site, syncMs)
readUpdate(firstState.flag)
assert(not replicaState.working)
first.dirtyFlags = {}
main.temperature = main.temperature - 0.01
M.publish(site, syncMs)
assert(first.dirtyFlags[firstState.flag], "thermostat change must reach the client despite rounding")
readUpdate(firstState.flag)
assert(replicaState.working and firstState.output == 0)
first.dirtyFlags = {}
M.publish(site, syncMs)
assert(not next(first.dirtyFlags), "a running fan at an open gate needs no repeated updates")

first.dirtyFlags = {}
assert(M.setEnabled(first, false) and first.dirtyFlags[firstState.flag])
readUpdate(firstState.flag)
assert(not replicaState.enabled and not replicaState.working and observer.remoteHeat == snapshot,
    "the switch updates immediately and the room retains its heat readings")
first.dirtyFlags = {}
site.status = "scanning"
M.publish(site, 0)
assert(not next(first.dirtyFlags) and query() == 2 and not observer.remoteHeat,
    "invalidated layout clears only the diagnostic view")

-- Drop two replies. Even if the temperature never changes again the
-- next request still uses the last accepted version, not the lost one.
do
    site.status = "closed"
    local function loseLayout(target, removeStage)
        first.dirtyFlags = {}
        main.stages[1].target = target
        if removeStage then main.stages[2] = nil end
        heat.layoutChanged = true
        M.publish(site, 0)
        local before, previous = replies, observer.remoteHeat
        assert(query(true) > short)
        main.temperature = main.temperature + 1
        M.publish(site, syncMs)
        assert(query(true) > short and observer.remoteHeat == previous)
        if previous then assert(previous.zones[1].stages[1].target ~= target) end
        assert(query() > short and replies == before + 3 and not next(first.dirtyFlags))
        local restored = observer.remoteHeat.zones[1]
        assert(restored.stages[1].target == target and restored.stages[1].on == main.stages[1].on)
        assert(#restored.stages == #main.stages and math.abs(restored.temperature - main.temperature) < 0.051)
        assert(query() == 0, "stop resending after recovery")
    end
    loseLayout(25, false)
    loseLayout(20, false)
    loseLayout(15, true)
    main.temperature = main.temperature + 1
    M.publish(site, syncMs)
    assert(query(true) > 0)
    local delayed = packet
    main.temperature = main.temperature + 1
    M.publish(site, syncMs)
    assert(query() > 0)
    diagnostic.emptyNew():readStream(delayed, toServer)
    assert(delayed.cursor == #delayed and math.abs(observer.remoteHeat.zones[1].temperature - main.temperature) < 0.051)
    -- Same frame, different client without a cached layout.
    local previous = observer
    observer = {x = 20, y = floorHeight, z = -36}
    assert(query(false, other, 0) > short and observer.remoteHeat ~= previous.remoteHeat)
    observer = previous
    assert(query() == 0)
    -- A replacement carrier at the same coordinates has the same bay
    -- count. It must still supply a complete layout for this observer.
    local oldCarrier = heat.carrier
    heat.carrier, heat.layoutChanged = newHeater(15), true
    local previousRevision = observer.remoteHeat.revision
    M.publish(site, 0)
    assert(query() > short and observer.remoteHeat.revision ~= previousRevision)
    heat.carrier = oldCarrier
    observer.x = 50
    assert(query() == 2 and not observer.remoteHeat and query() == 0)
    g_time, g_client, g_server = nil, nil, nil
end
M.onDelete(replica)

for _, group in ipairs({heaters, restored}) do
    for _, heater in ipairs(group) do M.onDelete(heater) end
end
assert(removals == installs and not next(sources) and not next(M.instances),
    "deletion unregisters each live source")
local fan = newHeater(15)
clockMs = 6 * hourMs
M.loadFromXMLFile(fan, xml({[key.."#enabled"]=true, [key.."#mode"]=1, [key.."#timerEnabled"]=true}), key, false)
M.onFinalizePlacement(fan)
M.update(0)
assert(fan.adsWallHeater.working and not fan.adsWallHeater.source, "restored timed ventilation needs no room scan")
M.onDelete(fan)

-- The schedule arms independently of the switch and preserves both dials
-- across saving and joining. Blower demand uses the portion of a time jump
-- that actually falls inside its operating window.
do
    clockMs = 4 * hourMs
    local timer, state = newHeater(15)
    local remote, remoteState = newHeater(15, false)
    M.loadFromXMLFile(timer, xml({[key .. "#startHour"] = -1, [key .. "#stopHour"] = 24}), key, false)
    assert(not state.timerEnabled and state.startHour == 5 and state.stopHour == 8)
    assert(not M.setTimerEnabled(timer, true), "previews cannot change the timer")
    M.onFinalizePlacement(timer)
    assert(M.setMode(timer, 1) and M.setTimerEnabled(timer, true) and not state.enabled)
    assert(not M.setStartHour(timer, 5) and not M.setStartHour(timer, 1.5) and not M.setStopHour(timer, 24))
    assert(M.setEnabled(timer, true) and not state.working and not M.isInSchedule(state))
    assert(M.getLoadKW(timer) == 0)
    clockMs = 5 * hourMs
    M.update(0)
    assert(state.working and M.isInSchedule(state) and M.getLoadKW(timer) == 0.12)
    timer.dirtyFlags = {}
    clockMs = 8 * hourMs
    M.update(0)
    assert(state.enabled and not state.working and not M.isInSchedule(state) and timer.dirtyFlags[state.flag])
    local load, average = M.getLoadKW(timer, 4)
    assert(load == 0)
    assertClose(average, 0.09)
    local initial = {}
    M.onWriteStream(timer, initial, toClient)
    M.onReadStream(remote, initial, toServer)
    assert(remoteState.enabled and remoteState.timerEnabled and remoteState.startHour == 5 and remoteState.stopHour == 8)
    assert(not M.setStartHour(remote, 23), "clients cannot change their replica")
    assert(M.setStartHour(timer, 23) and M.setStopHour(timer, 2))
    local update = {}
    M.onWriteUpdateStream(timer, update, toClient, state.flag)
    M.onReadUpdateStream(remote, update, 0, toServer)
    assert(update.cursor == #update and remoteState.timerEnabled and remoteState.startHour == 23 and remoteState.stopHour == 2)
    local settings = xml()
    M.saveToXMLFile(timer, settings, key)
    local restoredTimer, restoredState = newHeater(15)
    M.loadFromXMLFile(restoredTimer, settings, key, false)
    assert(restoredState.enabled and restoredState.timerEnabled and restoredState.startHour == 23 and restoredState.stopHour == 2)
    clockMs = 23.5 * hourMs
    M.update(0)
    assert(state.working)
    clockMs = 25 * hourMs
    M.update(0)
    assert(state.working, "overnight hours stay active through midnight")
    clockMs = 26 * hourMs
    M.update(0)
    assert(not state.working)
    assert(M.setStartHour(timer, 2) and state.working, "equal start and stop hours run all day")
    assert(M.setEnabled(timer, false) and not state.working and state.timerEnabled, "the master switch always takes precedence")
    assert(M.setTimerEnabled(timer, false) and not state.enabled)
    M.onDelete(timer)
end

-- A remote player joins with two identical blowers and two other sizes.
-- Exercise the real audio registry with only the engine handles stubbed.
g_isDedicatedServer = false
g_currentModDirectory = "./"
AudioGroup = {VEHICLE = 1}
dofile("scripts/core/ADS_Audio.lua")
local camera = {x = 200, y = floorHeight, z = -30}
g_cameraManager = {getActiveCamera = function() return camera end}
function getWorldTranslation(node) return node.x, node.y, node.z end
function loadXMLFile(_, path) return path end
local loads, starts, stops, releases = 0, 0, 0, 0
g_soundManager = {}
function g_soundManager:loadSampleFromXML(_, _, name, _, node, loops)
    assert(loops == 0 and not node.sample)
    loads = loads + 1
    node.sample = {name = name}
    return node.sample
end
function g_soundManager:playSample(sample)
    assert(not sample.active)
    sample.active, starts = true, starts + 1
end
function g_soundManager:stopSample(sample)
    assert(sample.active)
    sample.active, stops = false, stops + 1
end
function g_soundManager:deleteSample(sample)
    assert(not sample.active and not sample.deleted)
    sample.deleted, releases = true, releases + 1
end
local function receive(unit, working)
    local data = {}
    M.onWriteStream({adsWallHeater = {enabled = true, working = working}}, data)
    M.onReadStream(unit, data)
end
local units = {}
for i, size in ipairs({"Small", "Medium", "Large", "Small"}) do
    local unit = newHeater(({3, 15, 60, 3})[i], false, "tool.roomHeater." .. size:lower())
    receive(unit, true)
    M.onFinalizePlacement(unit)
    units[i] = unit
end
M.update(16)
assert(loads == 0, "distant heaters should not load any samples")
camera.x = 20
for i = 1, 1200 do M.update(16) end
assert(loads == 4 and starts == 4 and stops == 0, "each fan starts once and loops in the engine")
for i, size in ipairs({"Small", "Medium", "Large", "Small"}) do
    assert(units[i].rootNode.sample.name == "roomHeater" .. size .. "Blower")
end
receive(units[1], false)
assert(stops == 1 and units[4].rootNode.sample.active, "the thermostat only stops its own blower")
receive(units[1], true)
M.update(16)
assert(starts == 5 and loads == 4)
camera.x = 200
M.update(16)
assert(stops == 5)
camera.x = 20
M.update(16)
for _, unit in ipairs(units) do M.onDelete(unit) end
M.update(16)
assert(loads == 4 and starts == 9 and stops == 9 and releases == 4)
print("ADS_WallHeaterTest: PASS")

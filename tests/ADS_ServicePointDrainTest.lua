-- A network request from the ratchet must pass the same checks as a local
-- confirmation before it can enter the existing drain and sync paths.
g_currentModName, g_time = "ADS_TEST", 0
dofile("scripts/ADS_Config.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
-- Load the real category helpers without loading unrelated gameplay modules.
g_currentModDirectory = ""
source = function() end
ADS_Consumables = {registerMaintenanceState = function() end}
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/events/ADS_ConsumableActionEvent.lua")

local key = ADS_ServicePoints.MOTOR_OIL
local operation = ADS_ConsumableActionRequestEvent.FIELD_DRAIN
local position = {[1] = {0, 0, 0}, [2] = {0, 0, 1}}
getWorldTranslation = function(node) return unpack(position[node]) end
localToWorld = function(node, x, y, z)
    local origin = position[node]
    return origin[1] + x, origin[2] + y, origin[3] + z
end
worldToLocal = function(node, x, y, z)
    local origin = position[node]
    return x - origin[1], y - origin[2], z - origin[3]
end
CollisionFlag = {TERRAIN = 1, STATIC_OBJECT = 2, BUILDING = 4, ROAD = 8, VEHICLE = 16}
function raycastAll() end
function getTerrainHeightAtWorldPos() return 0 end

local level, applied, sync = 1, 0, nil
local coolantEnabled, separateHydraulics, lastFluid, collect = false, false, nil, nil
local vehicle = {
    rootNode = 1, spec_AdvancedDamageSystem = {}, owner = 1, speed = 0,
    getOwnerFarmId = function(self) return self.owner end,
    getIsSynchronized = function() return true end,
    getLastSpeed = function(self) return self.speed end,
    getIsMotorStarted = function(self) return self.running end
}
local ratchet = {typeName = "ADS_TEST.adsRatchet"}
local wrench = {typeName = "ADS_TEST.adsImpactWrench"}
local player = {
    farmId = 1, rootNode = 2, held = ratchet,
    getIsInVehicle = function(self) return self.inVehicle end,
    getHeldHandTool = function(self) return self.held end,
    getIsHoldingHandTool = function(self) return self.held ~= nil end
}
local connection = {getIsServer = function() return false end}
g_localPlayer = player
g_currentMission = {
    connectionsToPlayer = {[connection] = player},
    userManager = {getUserIdByConnection = function() return 12 end}
}
g_farmManager = {getFarmByUserId = function() return {farmId = player.farmId} end}
g_server = {broadcastEvent = function(_, event) sync = event end}
local motorMarker
ADS_VehicleProfile = {getCatalogValue = function(target, path)
    if target ~= vehicle then return nil end
    if path == "servicePoints.motorOilDrain" then return {0, 0.6, 1} end
    if path == "servicePoints.motorOilMarker" then return motorMarker end
end, getFluidCapacityFamily = function(target) return target.family or "tractor" end,
    getFrontCoolingPosition = function() end}
local function wheel(x, z)
    return {node = 1, physics = {positionX = x, positionY = 0.9, positionZ = z, radius = 0.7}}
end
vehicle.spec_wheels = {wheels = {wheel(-1, 1.4), wheel(1, 1.4), wheel(-1, -1.4), wheel(1, -1.4)}}
localToLocal = function(_, _, x, y, z) return x, y, z end
ADS_Workshop = {hasServicePartner = function(_, farmId) return farmId == 2 end}
ADS_PlayerWorkshop = {
    hasActiveWork = function(target) return target.busy end
}
ADS_Consumables = {
    isConsumableApplicable = function(_, consumableKey)
        return consumableKey == key or consumableKey == "transmissionHydraulicOil"
            or (consumableKey == "coolant" and coolantEnabled)
            or (consumableKey == "hydraulicOil" and separateHydraulics)
    end,
    getFluidRoomLiters = function() return 20 * (1 - level), 20, level end,
    drainFluid = function(target, consumableKey, liters, collectWaste)
        assert(target == vehicle)
        lastFluid, collect = consumableKey, collectWaste
        applied = applied + 1
        local before = level
        level = liters == nil and 0 or math.max(level - liters / 20, 0)
        return true, (before - level) * 20
    end,
    getConsumableState = function() return {level = level} end
}

do
    local function customVehicle(category, articulated)
        return {
            rootNode = 1, family = "agricultural", type = {name = "Mod.Case1455xl"},
            spec_AdvancedDamageSystem = {adsVehicleCapabilities = {storeCategories = {category}}},
            spec_wheels = vehicle.spec_wheels,
            spec_articulatedAxis = articulated and {componentJoint = {}} or nil,
            getOwnerFarmId = vehicle.getOwnerFarmId, owner = 1,
            getLastSpeed = vehicle.getLastSpeed, speed = 0,
            getIsMotorStarted = vehicle.getIsMotorStarted
        }
    end
    local custom = customVehicle("tractorsS")
    for _, fluid in ipairs({"motorOil", "transmissionHydraulicOil"}) do
        local x, y, z = ADS_ServicePoints.getDrainPosition(custom, fluid)
        assert(x ~= nil, "a custom tractor type in tractorsS has a physical " .. fluid .. " drain")
        position[2] = {x, y, z}
        assert(ADS_ServicePoints.getDrainBlockKey(custom, player, fluid) == nil,
            "the ratchet can use the custom tractor's " .. fluid .. " drain")
    end
    assert(ADS_ServicePoints.getDrainOffset(customVehicle("harvesters"), key) == nil,
        "non-tractor categories do not gain automatic tractor drains")
    assert(ADS_ServicePoints.getDrainOffset(customVehicle("tractorsS", true), key) == nil,
        "incomplete articulated construction data cannot produce automatic drain points")
    position[2] = {0, 0, 1}
end

local function request(amount, consumableKey, requestOperation)
    ADS_ConsumableActionRequestEvent.new(vehicle, consumableKey or key, requestOperation or operation, amount):run(connection)
end

assert(ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED, "manual drainage defaults on")
request(5)
request(5, key, "drain")
assert(applied == 0 and not ADS_ConsumableActionRequestEvent.send(vehicle, key, "drain", 5),
    "advanced mode blocks both immediate drain requests on the server and host")

local notice
InfoDialog = {show = function(text) notice = text end}
g_i18n = {getText = function(_, text) return text end}
dofile("gui/dialogs/ADS_DrainFluidDialog.lua")
ADS_DrainFluidDialog.show(vehicle, key, "Oil")
assert(notice == nil, "manual mode does not open the drain dialog or an instructions popup")
ADS_DrainFluidDialog.onClickDrain({vehicle = vehicle, consumableKey = key, selectedLiters = 5, close = function() end})
assert(notice == nil and applied == 0, "a stale open dialog closes without showing a popup or draining")

ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
request(5)
assert(applied == 1 and level == 0.75 and sync.operation == "drain" and sync.value == level)

vehicle.running = true
request(5)
assert(not ADS_ConsumableActionRequestEvent.send(vehicle, key, operation, 5))
vehicle.running = false
vehicle.speed = -2
request(5)
vehicle.speed = 0
vehicle.busy = true
request(5)
vehicle.busy = false
player.inVehicle = true
request(5)
player.inVehicle = false
player.held = wrench
request(5)
player.held = ratchet
position[2][3] = 6
request(5)
position[2][3] = 1
player.farmId = 3
request(5)
player.farmId = 2
request(5, "coolant")
request(math.huge)
request(-2)
assert(applied == 1, "rejected requests must leave the oil untouched")

request(-1)
assert(applied == 2 and level == 0, "service partner may drain all")
request(-1)
assert(applied == 2, "empty drain cannot run again")

level = 1
player.held = nil
request(5, key, "drain")
assert(applied == 3 and level == 0.75, "inspection drain preserves its original rules")

player.held, coolantEnabled = ratchet, true
local _, _, coolantZ = ADS_ServicePoints.getDrainPosition(vehicle, "coolant")
local _, _, gearboxZ = ADS_ServicePoints.getDrainPosition(vehicle, "transmissionHydraulicOil")
assert(coolantZ > 1.4 and gearboxZ < 0, "coolant and gearbox points are at opposite ends")
assert(ADS_ServicePoints.getDrainPosition(vehicle, "hydraulicOil") == nil, "shared circuit has no separate point")
position[2][3] = gearboxZ
request(1, "hydraulicOil")
assert(applied == 3, "shared circuit refuses a separate hydraulic drain")
request(1, "transmissionHydraulicOil")
assert(applied == 4 and lastFluid == "transmissionHydraulicOil" and sync.consumableKey == lastFluid)

separateHydraulics = true
local hydraulicX, _, hydraulicZ = ADS_ServicePoints.getDrainPosition(vehicle, "hydraulicOil")
assert(hydraulicX ~= 0 and hydraulicZ ~= gearboxZ, "separate hydraulic tank has a side access point")
position[2] = {hydraulicX, 0, hydraulicZ}
request(1, "hydraulicOil")
assert(applied == 5 and lastFluid == "hydraulicOil" and sync.consumableKey == lastFluid)

position[2] = {0, 0, coolantZ}
request(1, "transmissionHydraulicOil")
assert(applied == 5, "a nearby coolant point cannot authorize a distant gearbox drain")
vehicle.spec_AdvancedDamageSystem.engineTemperature = 80
request(1, "coolant")
assert(applied == 6 and lastFluid == "coolant" and sync.consumableKey == lastFluid,
    "hot coolant drains without waiting for the engine to cool")
vehicle.spec_AdvancedDamageSystem.engineTemperature = 30

motorMarker = {0, 1.4, 1}
local marker, drain = ADS_ServicePoints.getMarkerOffset(vehicle, key)
assert(marker == motorMarker and drain[2] == 0.6, "catalog marker can override display without moving the drain")
position[2] = {0, drain[2] + ADS_Config.SERVICE_POINTS.USE_DISTANCE + 0.1, 1}
assert(ADS_ServicePoints.isDrainWithinReach(vehicle, marker, unpack(position[2])))
request(1, key)
assert(applied == 6, "proximity to the marker alone does not authorize a drain")

local snapshots = {}
ADS_EffectSyncEvent = {send = function(target, id, fluid, liters, token, cartDrop)
    assert(target == vehicle and id == "FIELD_DRAIN")
    snapshots[#snapshots + 1] = {fluid, liters, token, cartDrop}
end}
dofile("scripts/core/ADS_FieldDrain.lua")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
local config = ADS_Config.SERVICE_POINTS.FIELD_DRAIN
local duration = ADS_Config.SERVICE_POINTS.RATCHET.DURATION_MS
local begin = ADS_ConsumableActionRequestEvent.BEGIN_SPILL_DRAIN
local spill = ADS_ConsumableActionRequestEvent.SPILL_DRAIN
local function openPlug()
    request(-1, key, begin)
    g_time = g_time + duration
    request(-1, key, spill)
end
vehicle.isServer = true
position[2], level = {0, 0, 1}, 1
player.farmId = 3
openPlug()
assert(#snapshots == 0, "another farm cannot open the plug")
player.farmId = 2
request(-1, key, spill)
assert(#snapshots == 0, "completion requires the matching start request")
request(-1, key, begin)
player.held = wrench
g_time = g_time + config.UPDATE_MS
ADS_FieldDrain.updateServer(config.UPDATE_MS)
player.held = ratchet
request(-1, key, spill)
assert(#snapshots == 0, "switching tools during loosening cancels the server request")
request(-1, key, begin)
request(-1, "coolant", spill)
request(-1, key, spill)
g_time = g_time + duration - 1
ADS_FieldDrain.updateServer(duration - 1)
assert(#snapshots == 0, "an early confirmation cannot open the plug before the server timer")
g_time = g_time + 1
ADS_FieldDrain.updateServer(1)
assert(#snapshots == 1 and snapshots[1][2] == 0 and snapshots[1][3] > 0 and level == 1,
    "start announces one flow and leaves the starting volume intact")
ADS_FieldDrain.updateServer(config.UPDATE_MS - 1)
assert(level == 1, "no fluid leaves before the server step")
ADS_FieldDrain.updateServer(1)
assert(level < 1 and level > 0 and collect == false, "spill lowers the level without using collectors")
ADS_FieldDrain.updateServer(200)
assert(#snapshots == 2 and snapshots[2][2] > 0 and snapshots[2][3] == snapshots[1][3],
    "progress snapshot reuses the stream token")
local partial = level
position[1][1] = 0.5
ADS_FieldDrain.updateServer(config.UPDATE_MS)
assert(level == partial and snapshots[3][3] == -snapshots[1][3], "vehicle movement stops the flow")
position[1][1] = 0
openPlug()
ADS_FieldDrain.updateServer(config.MAX_DURATION_MS)
assert(level == 0 and not ADS_FieldDrain.isActive(vehicle), "uninterrupted flow drains the circuit completely")
assert(snapshots[#snapshots][3] < 0 and math.abs(snapshots[#snapshots][2] - partial * 20) < 0.000001)

-- The ratchet screws an open plug back in with a short turn: the drain stops part-way.
level = 1
openPlug()
ADS_FieldDrain.updateServer(config.UPDATE_MS * 3)
assert(level < 1 and ADS_FieldDrain.isActive(vehicle, key), "the plug drains")
assert(ADS_ServicePoints.getDrainBlockKey(vehicle, player, key) == nil, "the ratchet can reach an open plug")
local closeDuration = ADS_Config.getRatchetCloseDurationMs()
request(-1, key, begin)
g_time = g_time + closeDuration - 1
request(-1, key, spill)
assert(ADS_FieldDrain.isActive(vehicle, key), "the plug is not closed before the short turn ends")
g_time = g_time + 1
ADS_FieldDrain.updateServer(1)
local closedLevel = level
assert(closedLevel > 0 and closedLevel < 1 and not ADS_FieldDrain.isActive(vehicle, key),
    "screwing the plug back in stops the drain with fluid left")
ADS_FieldDrain.updateServer(config.MAX_DURATION_MS)
assert(level == closedLevel, "a closed plug keeps the rest")

local cart, hasReceiver, room = {}, true, 3
ADS_OilDrainCart = {
    findStreamReceiver = function(x, y, z)
        local expected = ADS_ServicePoints.getMarkerOffset(vehicle, key)
        local ex, ey, ez = ADS_ServicePoints.getOffsetPosition(vehicle, expected)
        assert(x == ex and y == ey and z == ez, "collection stays directly below the displayed drain point")
        if hasReceiver then return cart, 0.4 end
    end,
    collectStreamServer = function(receiver, fluid, liters)
        assert(receiver == cart and fluid == key)
        local added = math.min(room, liters)
        room = room - added
        return added
    end
}
level = 1
openPlug()
assert(snapshots[#snapshots][4] == 0.4, "clients receive the tray impact distance")
ADS_FieldDrain.updateServer(config.SYNC_MS)
assert(room < 3 and room > 0 and snapshots[#snapshots][2] == 0, "collected oil creates no puddle")
ADS_FieldDrain.updateServer(5700)
assert(room == 0 and math.abs(snapshots[#snapshots][2] - 3) < 0.000001, "only overflow reaches the ground")
hasReceiver = false
ADS_FieldDrain.updateServer(config.MAX_DURATION_MS)
assert(level == 0 and math.abs(snapshots[#snapshots][2] - 17) < 0.000001 and snapshots[#snapshots][4] == 0,
    "moving the cart away sends all subsequent oil to the floor")

-- The ratchet plaque's forecast: ground, a cart that is too small, or a cart that takes it all.
ADS_OilDrainCart.getStreamRoom = function(receiver, fluid)
    assert(receiver == cart and fluid == key)
    return room
end
assert(ADS_FieldDrain.getCatchForecast(vehicle, key) == nil, "an empty circuit forecasts nothing")
level = 1
local forecast, forecastLiters = ADS_FieldDrain.getCatchForecast(vehicle, key)
assert(forecast == "spill" and math.abs(forecastLiters - 20) < 0.000001, "no cart under the outlet: spill")
hasReceiver, room = true, 5
local forecastRoom
forecast, forecastLiters, forecastRoom = ADS_FieldDrain.getCatchForecast(vehicle, key)
assert(forecast == "noRoom" and forecastRoom == 5, "a cart with 5 l free cannot take 20 l")
room = 20
assert(ADS_FieldDrain.getCatchForecast(vehicle, key) == "cart", "a cart with room takes everything")
hasReceiver = false

ADS_OilDrainCart = nil
position[1][2], level = 0.5, 1
local outlet = ADS_ServicePoints.getDrainOutletOffset(vehicle, key)
local expectedHeight = motorMarker[2] + 0.5
assert(math.abs(outlet[2] + 0.5 - expectedHeight) < 0.000001,
    "a lifted vehicle emits exactly from its body point")
openPlug()
ADS_FieldDrain.updateServer(4000)
assert(math.abs(level - 0.8) < 0.000001 and ADS_FieldDrain.isActive(vehicle),
    "a 20 liter motor oil drain is still running after its former four-second duration")
ADS_FieldDrain.updateServer(16000)
assert(level == 0 and not ADS_FieldDrain.isActive(vehicle), "20 liters now drain in 20 seconds")

local outletY, drop
function createTransformGroup() return 12 end
function getRootNode() return 13 end
function link() end
function setTranslation(node, x, y, z) assert(node == 12); outletY = y end
function delete() end
adsCanisterHandTool = {
    createPourStream = function() return {} end,
    updatePourStream = function(stream, active, fluid, radius, speed, dt, levelExit, floorDistance)
        drop = floorDistance
        return active
    end,
    deletePourStream = function() end
}
g_time = 0
ADS_FieldDrain.receive(vehicle, key, 0, 99, 0)
assert(math.abs(outletY - expectedHeight) < 0.000001, "the stream starts at the lifted body point")
position[1][2], g_time = 0.6, 16
ADS_FieldDrain.updateClient(16)
assert(math.abs(outletY - expectedHeight - 0.1) < 0.000001 and drop == outletY,
    "the stream follows a changing chassis height while its end stays on the floor")
ADS_FieldDrain.reset()

do
    local getRoom, drain = ADS_Consumables.getFluidRoomLiters, ADS_Consumables.drainFluid
    local levels = {motorOil = 1, coolant = 0.5, transmissionHydraulicOil = 1, hydraulicOil = 1}
    ADS_Consumables.getFluidRoomLiters = function(_, fluid)
        return 20 * (1 - levels[fluid]), 20, levels[fluid]
    end
    ADS_Consumables.drainFluid = function(_, fluid, liters)
        local before = levels[fluid]
        levels[fluid] = liters == nil and 0 or math.max(before - liters / 20, 0)
        return true, (before - levels[fluid]) * 20
    end
    position[1] = {0, 0, 0}
    vehicle.spec_AdvancedDamageSystem.engineTemperature = 95
    local tokens = {}
    for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        position[2] = {ADS_ServicePoints.getDrainPosition(vehicle, fluid)}
        request(-1, fluid, begin)
        g_time = g_time + duration
        request(-1, fluid, spill)
        assert(ADS_FieldDrain.isActive(vehicle, fluid), "each point can open while other points drain")
        tokens[fluid] = snapshots[#snapshots][3]
        local count = #snapshots
        request(-1, fluid, begin)
        g_time = g_time + duration
        request(-1, fluid, spill)
        assert(#snapshots == count, "an already open point cannot restart or replace its flow")
    end
    ADS_FieldDrain.updateServer(1000)
    for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        assert(levels[fluid] < (fluid == "coolant" and 0.5 or 1) and levels[fluid] > 0,
            "all four circuits lose fluid during the same server step")
    end
    ADS_FieldDrain.updateServer(6000)
    assert(levels.coolant == 0 and not ADS_FieldDrain.isActive(vehicle, "coolant"),
        "hot coolant finishes independently")
    assert(levels.motorOil > 0 and ADS_FieldDrain.isActive(vehicle, "motorOil"),
        "finishing coolant leaves motor oil draining")
    assert(levels.hydraulicOil > 0 and levels.transmissionHydraulicOil > 0,
        "finishing coolant leaves both oil circuits draining")
    ADS_FieldDrain.updateServer(config.MAX_DURATION_MS)
    local ended = {}
    for _, snapshot in ipairs(snapshots) do
        if snapshot[3] == -tokens[snapshot[1]] then ended[snapshot[1]] = snapshot[2] end
    end
    for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        assert(levels[fluid] == 0 and math.abs(ended[fluid] - (fluid == "coolant" and 10 or 20)) < 0.000001,
            "each circuit sends its own final token and spilled volume")
    end
    assert(not ADS_FieldDrain.isActive(vehicle), "vehicle stops draining after its final point finishes")
    ADS_Consumables.getFluidRoomLiters, ADS_Consumables.drainFluid = getRoom, drain

    local rendered, deleted, created = {}, 0, 0
    adsCanisterHandTool.createPourStream = function()
        created = created + 1
        return {}
    end
    adsCanisterHandTool.updatePourStream = function(_, active, fluid)
        if active then rendered[fluid] = (rendered[fluid] or 0) + 1 end
        return active
    end
    adsCanisterHandTool.deletePourStream = function() deleted = deleted + 1 end
    -- Every stream has its own loop, which ends with the stream.
    local savedAudio, playing, loaded, released = ADS_Audio, {}, 0, 0
    ADS_Audio = {
        loadToolSamples = function(owner)
            assert(owner.toolKind == "canister" and owner.isClient and owner.rootNode ~= nil)
            loaded = loaded + 1
        end,
        releaseToolSamples = function() released = released + 1 end,
        updateLoop = function(owner, id, options) playing[owner] = options.active and id or nil end
    }
    local function countLoops(id)
        local count = 0
        for _, sound in pairs(playing) do if sound == id then count = count + 1 end end
        return count
    end
    for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        ADS_FieldDrain.receive(vehicle, fluid, 0, tokens[fluid], 0)
    end
    ADS_FieldDrain.updateClient(16)
    assert(countLoops("tool.canister.pourCoolant") == 1
        and countLoops("tool.canister.pourOil") == #ADS_ServicePoints.DRAIN_KEYS - 1)
    for _, fluid in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        assert(rendered[fluid] == 1, "the client renders every concurrent stream")
    end
    ADS_FieldDrain.receive(vehicle, "coolant", 0, -tokens.coolant, 0)
    ADS_FieldDrain.updateClient(16)
    assert(deleted == 1 and rendered.coolant == 1 and rendered.motorOil == 2,
        "stopping coolant deletes only its stream and leaves oil rendering")
    assert(countLoops("tool.canister.pourCoolant") == 0 and released == 1, "the coolant loop ends with its stream")
    ADS_FieldDrain.receive(vehicle, "motorOil", 0, tokens.motorOil + 100, 0)
    ADS_FieldDrain.updateClient(16)
    assert(deleted == 2 and rendered.motorOil == 3 and rendered.hydraulicOil == 3,
        "replacing one point's stream preserves other points")
    ADS_FieldDrain.reset()
    assert(deleted == created and not ADS_FieldDrain.isActive(vehicle),
        "reset releases every concurrent stream")
    assert(next(playing) == nil and released == loaded, "reset stops and releases every loop")
    ADS_Audio = savedAudio
end

-- Fluid run over a filler neck leaves a stain below the filler: one spill per
-- uninterrupted run, synced with growing volume and closed after a pause.
do
    local sends = {}
    local oldSend, oldClient = ADS_EffectSyncEvent.send, g_client
    ADS_EffectSyncEvent.send = function(target, id, fluid, liters, token)
        sends[#sends + 1] = {id = id, fluid = fluid, liters = liters, token = token}
    end
    g_client = nil
    ADS_FieldDrain.addOverflowSpillServer(vehicle, "motorOil", 0.2)
    ADS_FieldDrain.addOverflowSpillServer(vehicle, "motorOil", 0.3)
    assert(#sends == 1 and sends[1].id == "OVERFILL_SPILL" and sends[1].token > 0,
        "a new overfill spill is announced once")
    ADS_FieldDrain.updateServer(config.SYNC_MS)
    assert(#sends == 2 and math.abs(sends[2].liters - 0.5) < 0.000001, "the spill syncs its growing volume")
    ADS_FieldDrain.updateServer(config.SPILL_IDLE_MS)
    local last = sends[#sends]
    assert(last.token == -sends[1].token and math.abs(last.liters - 0.5) < 0.000001,
        "a pause in the pour closes the spill with its total volume")
    ADS_FieldDrain.addOverflowSpillServer(vehicle, "motorOil", 0.1)
    assert(sends[#sends].token > sends[1].token, "the next run over the neck starts a new stain")
    ADS_FieldDrain.updateServer(config.SPILL_IDLE_MS)

    local oldFiller = ADS_ServicePoints.getFluidAccessOffset
    ADS_ServicePoints.getFluidAccessOffset = function() return {0, 1.2, 1} end
    ADS_FieldDrain.receiveSpill(vehicle, "motorOil", 0.4, 500)
    assert(not ADS_FieldDrain.isActive(vehicle) and not ADS_FieldDrain.isActive(vehicle, "motorOil"),
        "a filler spill never reads as an open drain")
    ADS_FieldDrain.receiveSpill(vehicle, "motorOil", 0.4, -500)
    ADS_FieldDrain.updateClient(16)
    ADS_FieldDrain.reset()
    ADS_ServicePoints.getFluidAccessOffset = oldFiller
    ADS_EffectSyncEvent.send, g_client = oldSend, oldClient
end

ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
level = 1
assert(ADS_ConsumableActionRequestEvent.send(vehicle, key, "drain", 5))
assert(level == 0.75 and collect == nil, "simplified menu drain uses the existing automatic waste path")

print("ADS_ServicePointDrainTest: PASS")

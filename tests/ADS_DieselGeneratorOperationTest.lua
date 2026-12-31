dofile("scripts/ADS_Units.lua")
-- FC20 -> DG7500, including native tank volume, the host, a late joiner
-- and a dedicated server. Use the actual canister and outlet specializations.
local world = dofile("tests/ADS_DrumFixture.lua")
local fuel = #world.names + 1
world.names[fuel], world.ids.DIESEL, FillType.DIESEL = "DIESEL", fuel, fuel
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_DieselGenerator.lua")
ADS_VehiclePerformance = {EffectRegistry = {EXHAUST_SMOKE_EFFECT = {}}}
dofile("scripts/core/ADS_ExhaustPuffs.lua")
function getParent() return 0 end
function localDirectionToWorld() return 1, 0, 0 end
-- Keep real emission timing and trajectory, omit the native renderer here.
function ADS_ExhaustPuffs.emitPuff(state, puff)
    state.lastPuff = puff
    return true
end
local DG, C, O = ADS_DieselGenerator, ADS_Canisters, ADS_PowerOutlet
local key, specName = ".ADS_TEST.adsDieselGenerator", "spec_ADS_TEST.adsDieselGenerator"
local config = ADS_Config.DIESEL_GENERATOR
local clock = {currentDay = 7, dayTime = 86399000}
local player = {
    farmId = 1, rootNode = {x = 0},
    getHeldHandTool = function(self) return self.held end,
    getIsInVehicle = function(self) return self.inVehicle end,
    getAreHandsHoldingObject = function() return false end
}
g_currentMission = {environment = clock, isMissionStarted = true,
    accessHandler = {canPlayerAccess = function(_, target, user) return target:getOwnerFarmId() == user.farmId end},
    playerSystem = {getPlayerByConnection = function(_, connection) if connection == world.toClient then return player end end}}
g_localPlayer = player
function AdvancedDamageSystem.getWarningMessagesEnabled()
    return ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES
end
local warnings, prefix = 0, "tool.dieselGenerator."
local overloads = 0
FSBaseMission = {INGAME_NOTIFICATION_CRITICAL = 3}
function g_currentMission:addIngameNotification(kind, label)
    assert(kind == FSBaseMission.INGAME_NOTIFICATION_CRITICAL and label == "ads_generator_overload")
    assert(not ADS_Utils.isHeadlessServer())
    overloads = overloads + 1
end
function g_currentMission:showBlinkingWarning(label, ms)
    assert(label == "ads_generator_empty" and ms > 0 and not ADS_Utils.isHeadlessServer())
    warnings = warnings + 1
end
I3DUtil = {indexToObject = function(_, name, mappings) return mappings[name] end}
function getRotation() return 0, 0, 0.7 end
function setRotation(node, _, _, z) node.zAngle = z end
dofile("scripts/core/ADS_Audio.lua")
g_soundManager = {
    playSample = function(_, sample)
        assert(not ADS_Utils.isHeadlessServer())
        local owner, id = sample.owner, sample.id
        owner.played[#owner.played + 1] = id
        owner.playing[id] = true
    end,
    stopSample = function(_, sample) sample.owner.playing[sample.id] = nil end,
    getIsSamplePlaying = function(_, sample) return sample.owner.playing[sample.id] end,
    setSamplePitchOffset = function(_, sample, value)
        assert(not ADS_Utils.isHeadlessServer())
        sample.pitch, sample.writes = value, sample.writes + 1
    end
}

local function machine(server, liters, xml)
    local v = world.canister(18)
    v["spec_ADS_TEST.adsServiceMaterial"] = nil
    v.typeName, v.isServer, v.isClient = "ADS_TEST.adsPushableDieselGenerator", server, true
    v[specName], v.played, v.playing = {}, {}, {}
    v.adsAudio = {samples = {}}
    for _, part in ipairs({"switchOn", "switchOff", "start", "run", "stop"}) do
        local id = prefix .. part
        local sample = {owner = v, id = id, volumeScale = 1, writes = 0}
        v.adsAudio.samples[ADS_Audio.getDefinition(id).xmlKey] = sample
        if part == "run" then v.loop = sample end
    end
    v.getIsSynchronized = function() return true end
    v.i3dMappings = {fuelCap = {x = 0}, starterKey = {x = 0}, exhaustOutlet = {x = 0.2485},
        plugMount = {x = 0}, plugMount_2 = {x = 0.096}, outletLid = {}, outletLid_2 = {}}
    v:getFillUnitByIndex(1).supportedFillTypes = {[fuel] = true}
    v:addFillUnitFillLevel(1, 1, liters, fuel)
    DG.onLoad(v)
    DG.onPostLoad(v, xml and {xmlFile = xml, key = "vehicle"})
    DG.onRegistered(v)
    assert(O.getGeneratorOutlet(v, 1) ~= O.getGeneratorOutlet(v, 2))
    return v
end

local function powered(v, yes)
    for i = 1, 2 do assert(O.getIsPowered(O.getGeneratorOutlet(v, i)) == yes) end
end
local function sync(host, client, initial)
    local stream = {}
    if initial then
        DG.onWriteStream(host, stream, world.toClient)
        DG.onReadStream(client, stream, world.toServer)
    else
        DG.onWriteUpdateStream(host, stream, world.toClient, host.dirty)
        DG.onReadUpdateStream(client, stream, 0, world.toServer)
    end
    assert(stream.cursor == #stream)
    host.dirty = 0
end

-- Exercise the specialization hook used by the native bottom-right panel.
local panelType, formats = {}, 0
SpecializationUtil = {registerOverwrittenFunction = function(t, name, fn) t[name] = fn end}
DG.registerOverwrittenFunctions(panelType)
local units = {ads_unit_kilowatt = "kW", ads_hud_fuel_unit_hour = "l/h", unit_literShort = "l",
    ads_ws_hours_unit = "h", ads_ws_minutes_unit = "min", ads_hud_fuel_unavailable = "—",
    ads_unit_gal = "gal", ads_unit_gal_hour = "gal/h"}
g_i18n.decimalSeparator = ","
function g_i18n:getText(id) return units[id] or id end
function g_i18n:formatNumber(number, precision)
    formats = formats + 1
    assert(precision == 2)
    return (string.format("%.2f", number):gsub("%.", ","))
end
local formatNumber = ADS_Units.number
function ADS_Units.number(number, kind, precision)
    formats = formats + 1
    assert(precision == 2)
    return formatNumber(number, kind, precision)
end
local getFillType = g_fillTypeManager.getFillTypeByIndex
function g_fillTypeManager:getFillTypeByIndex(index)
    local result = getFillType(self, index)
    if index == fuel then result.title = "Diesel" end
    return result
end
local function panel(v, load, rate, runtime, volume)
    local box = {addLine = function(self, label, value) self[#self + 1] = {label, value} end}
    panelType.showInfo(v, function(_, target) target:addLine("Owner", "Farm") end, box)
    assert(box[1][1] == "Owner", "retain the native vehicle information")
    if load == nil then assert(#box == 1) return end
    if v:getFillUnitFillLevel(1) > 0 then
        local row = table.remove(box, 2)
        assert(row[1] == "Diesel" and (volume == nil or row[2] == volume), row[2])
    end
    assert(#box == 4)
    assert(box[2][1] == "ads_generator_load" and box[2][2] == load, box[2][2])
    assert(box[3][1] == "ads_report_system_condition_consumption" and box[3][2] == rate, box[3][2])
    assert(box[4][1] == "ads_generator_runtime" and box[4][2] == runtime, box[4][2])
end

function Class(t) return {__index = t} end
function InitEventClass() end
Event = {new = function(mt) return setmetatable({}, mt) end}
NetworkUtil.writeNodeObject, NetworkUtil.readNodeObject = NetworkUtil.writeNodeObjectId, NetworkUtil.readNodeObjectId
dofile("scripts/events/ADS_CanisterEvent.lua")
local host, client = machine(true, 0, world.xml()), machine(false, 0)
panel(host, "0,00 / 7,00 kW", "0,00 l/h", "—")
assert(DG.getControlKey(host, player) == "ads_generator_empty")
DG.requestServer(host, player, true)
assert(#host.played == 0)
DG.request(client, player, DG.getControlKey(client, player))
assert(warnings == 1 and #client.played == 1 and client.played[1] == prefix .. "switchOn")
assert(DG.getControlKey(client, player) == "ads_generator_empty")
client.played = {}
g_localPlayer = nil -- remote player pours, with separate canister feedback
local can = world.canister(20, nil, nil, "DIESEL")
can.configFileName = "/mod/objects/dieselCan20/dieselCan20.xml"
can:getFillUnitByIndex(1).supportedFillTypes[fuel] = true
ADS_ServiceMaterial.onLoad(can)
can:addFillUnitFillLevel(1, 1, 20, fuel)
local grip = {vehicle = can, canPour = true, dirtyFlag = 1, fillTypeIndex = fuel, capacity = 20, fillLevel = 20}
local tool = {[C.HAND_TOOL_SPEC_NAME] = grip, getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end, raiseActive = function() end}
player.held = tool
assert(C.getPourSocket(host, 1).node == host.i3dMappings.fuelCap)
local function pourRequest(connection, start)
    local event, stream = ADS_CanisterEvent.new(ADS_CanisterEvent.ACTION.POUR_REQUEST), {}
    event.vehicle, event.handTool, event.index, event.isStart = host, tool, 1, start
    event:writeStream(stream, world.toServer)
    ADS_CanisterEvent.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream)
end
local stranger = {getIsServer = function() return false end}
pourRequest(stranger, true)
assert(not grip.isPouring)
pourRequest(world.toClient, true)
assert(grip.isPouring and grip.pourGenerator, "the connected player must be able to refuel the DG7500")
pourRequest(stranger, false)
assert(grip.isPouring)
sync(host, client, true)
assert(not getVisibility(client.i3dMappings.fuelCap))
do
    dofile("scripts/items/ADS_DrumBung.lua")
    dofile("scripts/items/ADS_CanisterHandTool.lua")
    function streamWriteFloat32(stream, value)
        stream[#stream + 1] = {ADS_Utils.toFloat32(value), "float"}
    end
    function streamReadFloat32(stream)
        stream.cursor = stream.cursor + 1
        assert(stream[stream.cursor][2] == "float")
        return stream[stream.cursor][1]
    end
    NetworkUtil.getObjectId = function(object) assert(object == host) return 42 end
    local remoteGrip = {canPour = true, dieselBodyNode = {}}
    local remoteTool = {[C.HAND_TOOL_SPEC_NAME] = remoteGrip, raiseActive = function() end}
    C.updatePourServer(tool, 500)
    local initial, stop = {}, {}
    adsCanisterHandTool.onWriteStream(tool, initial, world.toClient)
    adsCanisterHandTool.onReadStream(remoteTool, initial, world.toServer)
    assert(initial.cursor == #initial and remoteGrip.pendingVehicleId == can)
    assert(remoteGrip.isPouring and remoteGrip.bungPalletId == 42 and remoteGrip.bungIndex == 1)
    assert(remoteGrip.pourCapacity == 18 and remoteGrip.pourLevel > 0 and remoteGrip.fillLevel == grip.fillLevel)
    pourRequest(world.toClient, false)
    adsCanisterHandTool.onWriteUpdateStream(tool, stop, world.toClient, grip.dirtyFlag)
    adsCanisterHandTool.onReadUpdateStream(remoteTool, stop, 0, world.toServer)
    assert(stop.cursor == #stop and not remoteGrip.isPouring)
end
sync(host, client, false)
assert(not grip.isPouring and getVisibility(client.i3dMappings.fuelCap))
function world.toClient:sendEvent(event)
    assert(event.action == ADS_CanisterEvent.ACTION.FEEDBACK)
end
pourRequest(world.toClient, true)
DG.setFuelCapOpenServer(host, true)
C.updatePourServer(tool, 9500)
world.near(can:getFillUnitFillLevel(1), 2)
world.near(host:getFillUnitFillLevel(1), 18)
player.held = nil
g_localPlayer = player
assert(not grip.isPouring and DG.getControlKey(host, player) == nil)
DG.setFuelCapOpenServer(host, false)
sync(host, client, false)
assert(getVisibility(client.i3dMappings.fuelCap))
player.farmId = 2
DG.requestServer(host, player, true)
assert(not DG.canReachFuelFiller(host, player) and #host.played == 0)
player.farmId, player.rootNode.x = 1, 3
DG.requestServer(host, player, true)
assert(#host.played == 0)
player.rootNode.x = 0
assert(DG.getControlKey(host, player) == "ads_generator_start")
panel(host, "0,00 / 7,00 kW", "0,00 l/h", "—")

-- Only the player's connection can request a change. Replayed start is harmless.
dofile("scripts/events/ADS_DieselGeneratorEvent.lua")
local function click(connection, start)
    local event, stream = ADS_DieselGeneratorEvent.emptyNew(), {}
    event.vehicle, event.start = host, start
    event:writeStream(stream, world.toServer)
    ADS_DieselGeneratorEvent.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream)
end
click(stranger, true)
assert(#host.played == 0)
g_time = 1000
click(world.toClient, true)
click(world.toClient, true)
sync(host, client, false)
local function checkTransition(item, expected, progress)
    local action, phase, fraction = DG.getControlKey(item, player)
    assert(action == nil and phase == expected and fraction == progress, "moving starter must only show progress")
end
checkTransition(host, "ads_generator_starting", 0)
g_time = g_time + config.START_MS / 2
checkTransition(client, "ads_generator_starting", 0.5)
assert(#host.played == 2 and host.played[1] == prefix .. "switchOn")
panel(host, "0,00 / 7,00 kW", "0,50 l/h", "~ 36 h")
assert(client.played[1] == prefix .. "switchOn" and client.played[2] == prefix .. "start")
local midStart = machine(false, 18)
sync(host, midStart, true)
checkTransition(midStart, "ads_generator_starting", false)
DG.updateClient(config.EXHAUST.FIRE_DELAY_MS - 1)
assert(host[specName].smoke == nil, "no exhaust while the starter turns")
DG.updateClient(80)
local startup = host[specName].smoke.lastPuff
assert(startup and startup.jetX > 0 and startup.originX > 0.2485)
assert(#midStart.played == 0 and midStart[specName].smoke == nil, "no ignition replay on join")
DG.onDelete(midStart)
for _ = 1, 15 do DG.updateClient(100) end
local idle = client[specName].smoke.lastPuff
assert(idle.red > startup.red and idle.opacity < startup.opacity, "brief puff settles to idle")
assert(not DG.canReachFuelFiller(host, player))
DG.updateServer(config.START_MS - 1)
checkTransition(host, "ads_generator_starting", (config.START_MS - 1) / config.START_MS)
powered(host, false)
clock.currentDay, clock.dayTime = 8, 2300
DG.updateServer(1)
sync(host, client, false)
powered(client, true)
powered(host, true)
assert(DG.getControlKey(client, player) == "ads_generator_stop" and select(2, DG.getControlKey(client, player)) == nil)
assert(client.played[3] == prefix .. "run" and host.played[3] == prefix .. "run")
assert(client.loop.pitch == 0 and client.loop.volumeScale == 1)
for _ = 1, 60 do DG.updateClient(16) end
assert(client.loop.writes == 1, "idle sound does not require continuous updates")
local afterStart = 18 - 0.5 * 3300 / 3600000
world.near(host:getFillUnitFillLevel(1), afterStart)
local joiner = machine(false, afterStart)
sync(host, joiner, true)
assert(#joiner.played == 1 and joiner.played[1] == prefix .. "run")
powered(joiner, true)
panel(joiner, "0,00 / 7,00 kW", "0,50 l/h", "~ 36 h")
local previousFormats = formats
panel(joiner, "0,00 / 7,00 kW", "0,50 l/h", "~ 36 h")
assert(formats == previousFormats, "no numeric reformatting on an unchanged frame")
ADS_Config.HUD.UNIT_SYSTEM = 2
panel(joiner, "0,00 / 7,00 kW", "0,13 gal/h", "~ 36 h", "4,76 gal")
ADS_Config.HUD.UNIT_SYSTEM = 3
panel(joiner, "0,00 / 7,00 kW", "0,11 gal/h", "~ 36 h", "3,96 gal")
ADS_Config.HUD.UNIT_SYSTEM = 1
panel(joiner, "0,00 / 7,00 kW", "0,50 l/h", "~ 36 h", "18,00 l")

-- Sleep advances game time independently of frame dt. The consumption timer
-- keeps its remainder; no generator state is sent for ordinary fuel changes.
clock.dayTime = clock.dayTime + 3600000
DG.updateServer(config.FUEL_INTERVAL_MS + 35)
world.near(host:getFillUnitFillLevel(1), afterStart - 0.5)
panel(host, "0,00 / 7,00 kW", "0,50 l/h", "~ 35 h")
assert(host.dirty == 0)
local getLoad = O.getLoadKW
O.getLoadKW = function(socket) return O.getSocketSlot(socket) == 1 and 0.4 or 0 end
DG.updateServer(config.FUEL_INTERVAL_MS)
assert(host.dirty > 0)
sync(host, client, false)
DG.updateClient(170)
local partial = client[specName].smoke.lastPuff
assert(partial.red < idle.red and partial.red > startup.red, "small pump changes the plume")
panel(host, "0,40 / 7,00 kW", "0,60 l/h", "~ 29 h 10 min")
local dip = client.loop.pitch
assert(dip < 0 and client.loop.volumeScale > 1 and host.loop.pitch == dip)
for _ = 1, 24 do DG.updateClient(100) end
local pumpPitch, pumpGain = client.loop.pitch, client.loop.volumeScale
assert(dip < pumpPitch and pumpPitch < 0 and pumpGain > 1, "the governor recovers after a small pump starts")
local writes = client.loop.writes
DG.updateClient(100)
assert(writes == client.loop.writes, "steady load stops writing audio settings")
DG.updateServer(config.FUEL_INTERVAL_MS)
assert(host.dirty == 0, "steady demand must not resend generator state")
O.getLoadKW = function(socket) return O.getSocketSlot(socket) == 1 and 4 or 3 end
clock.dayTime = clock.dayTime + 3600000
DG.updateServer(config.FUEL_INTERVAL_MS - 35)
world.near(host:getFillUnitFillLevel(1), afterStart - 2.75)
sync(host, client, false)
DG.onDelete(joiner)
joiner = machine(false, host:getFillUnitFillLevel(1))
sync(host, joiner, true)
panel(joiner, "7,00 / 7,00 kW", "2,25 l/h", "~ 6 h 47 min")
assert(joiner.loop.pitch < pumpPitch and joiner.loop.volumeScale > pumpGain)
assert(joiner.loop.pitch == -config.SOUND.PITCH_DROP and joiner.loop.volumeScale == 1 + config.SOUND.VOLUME_GAIN)
DG.updateClient(160)
local loaded = client[specName].smoke.lastPuff
assert(loaded.red < partial.red and joiner[specName].smoke.lastPuff.red == loaded.red)
assert(#client.played == 3 and #joiner.played == 1, "load packets never restart audio")
assert(client.loop.pitch < joiner.loop.pitch and joiner.loop.writes == 1, "no artificial dip on late join")
-- Networked watts can change without crossing an audio/smoke step. The game
-- replicates tank contents independently of generator packets.
local demand = 8
O.getLoadKW = function(socket) return O.getSocketSlot(socket) == 1 and demand or 0 end
client:getFillUnitByIndex(1).fillLevel = 18
local function changeLoad(kw)
    demand = kw
    DG.updateServer(config.FUEL_INTERVAL_MS)
    assert(host.dirty > 0)
    sync(host, client, false)
end
changeLoad(3)
panel(client, "3,00 / 7,00 kW", "1,25 l/h", "~ 14 h 24 min", "18,00 l")
changeLoad(8)
panel(client, "8,00 / 7,00 kW", "2,25 l/h", "~ 8 h")
changeLoad(1.50)
panel(client, "1,50 / 7,00 kW", "0,88 l/h", "~ 20 h 34 min")
local step = client[specName].loadStep
changeLoad(1.51)
assert(client[specName].loadStep == step)
panel(client, "1,51 / 7,00 kW", "0,88 l/h", "~ 20 h 31 min")
demand = 1.5101
DG.updateServer(config.FUEL_INTERVAL_MS)
assert(host.dirty == 0, "sub-watt jitter does not resend a reading")
client:getFillUnitByIndex(1).fillLevel = 0.01
panel(client, "1,51 / 7,00 kW", "0,88 l/h", "< 1 min")
client:getFillUnitByIndex(1).fillLevel = 0.1755
panel(client, "1,51 / 7,00 kW", "0,88 l/h", "~ 12 min")
O.getLoadKW = getLoad
assert(host.dirty == 0)
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED = false
DG.updateServer(config.FUEL_INTERVAL_MS)
sync(host, client, false)
for _ = 1, 25 do DG.updateClient(100) end
assert(client.loop.pitch == 0 and client.loop.volumeScale == 1 and #client.played == 3,
    "removing load returns to idle even with smoke disabled")
ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED = true
local xml = world.xml()
DG.saveToXMLFile(host, xml, "vehicle" .. key)
assert(xml["vehicle" .. key .. "#running"])
click(world.toClient, false)
powered(host, false)
sync(host, client, false)
assert(client.played[4] == prefix .. "switchOff" and client.played[5] == prefix .. "stop")
assert(not client.playing[prefix .. "run"] and warnings == 1)
panel(client, "0,00 / 7,00 kW", "0,00 l/h", "—")
DG.updateClient(120)
assert(client[specName].smoke == nil)
DG.updateServer(config.STOP_MS / 2)
g_time = g_time + config.STOP_MS / 2
checkTransition(host, "ads_generator_stopping", 0.5)
checkTransition(client, "ads_generator_stopping", 0.5)
DG.updateServer(config.STOP_MS / 2)
assert(DG.getControlKey(host, player) == "ads_generator_start")
sync(host, joiner, false)
assert(not joiner.playing[prefix .. "run"], "a coalesced stop must silence the loop")
assert(joiner.loop.pitch == 0 and joiner.loop.volumeScale == 1, "shutdown clears pitch and gain")
assert(DG.canReachFuelFiller(host, player))
DG.onDelete(host)
DG.onDelete(client)
DG.onDelete(joiner)

-- Native FillUnit may withhold up to one 14-bit step of fuel. Smaller
-- changes still have to reach clients when a visible threshold is crossed.
do
    g_currentMission.missionDynamicInfo = {isMultiplayer = true}
    local tank = machine(true, 18, xml)
    local unit = tank:getFillUnitByIndex(1)
    tank.spec_fillUnit.dirtyFlag = 1
    local function fuelChange(previous, current, expected)
        tank.dirty, unit.fillLevelSent, unit.fillLevel = 0, previous, current
        DG.onFillUnitFillLevelChanged(tank, 1)
        assert(tank.dirty == (expected and 1 or 0))
        assert(unit.fillLevelSent == (expected and current or previous))
    end
    fuelChange(0.0126, 0.01255, false) -- same hundredth and minute
    fuelChange(0.0126, 0.0124, true)  -- 2 min -> 1 min at idle
    fuelChange(0.0151, 0.0149, true)  -- 0.02 L -> 0.01 L
    fuelChange(0, 0.0004, true)       -- can be started
    fuelChange(0.0004, 0, true)
    unit.fillLevel = 17.865000000003
    panel(tank, "0,00 / 7,00 kW", "0,50 l/h", "~ 35 h 44 min", "17,86 l")
    local copy = machine(false, ADS_Utils.toFloat32(unit.fillLevel))
    sync(tank, copy, true)
    panel(copy, "0,00 / 7,00 kW", "0,50 l/h", "~ 35 h 44 min", "17,86 l")
    DG.onDelete(copy)
    DG.onDelete(tank)
    g_currentMission.missionDynamicInfo = nil
end

-- A charger helping a large starter plus a block heater on the second
-- outlet. The server samples both on the fuel timer, even at high time scale.
do
    local chargerKW, heaterKW = 5.5, 1.5
    O.getLoadKW = function(socket) return O.getSocketSlot(socket) == 1 and chargerKW or heaterKW end
    local generator, remote = machine(true, 18, xml), machine(false, 18)
    local tick, delay = config.FUEL_INTERVAL_MS, config.OVERLOAD_DELAY_MS
    assert(delay == 2000 and overloads == 0)
    sync(generator, remote, true)
    DG.updateServer(delay + tick)
    powered(generator, true) -- exactly 7 kW
    chargerKW, heaterKW = 60, 60
    DG.updateServer(tick)
    sync(generator, remote, false)
    assert(remote[specName].loadWatts == 120000, "show both M60 loads before the breaker trips")
    chargerKW, heaterKW = 5.5, 1.5
    DG.updateServer(tick)
    chargerKW = 5.985
    DG.updateServer(tick)
    clock.dayTime = clock.dayTime + 3600000
    DG.updateServer(delay - tick)
    powered(generator, true)
    chargerKW = 5.5
    DG.updateServer(tick) -- returning to rating cancels the previous peak
    chargerKW = 5.5125
    DG.updateServer(tick)
    sync(generator, remote, false)
    DG.updateServer(delay - 1)
    powered(generator, true)
    assert(generator.dirty == 0 and overloads == 0)

    local sent
    g_currentMission.missionDynamicInfo = {isMultiplayer = true}
    function g_server:broadcastEvent(event, localEcho, excluded, object)
        assert(not localEcho and excluded == nil and object == generator and sent == nil)
        sent = event
    end
    player.rootNode.x = 40 -- driver in a cab on the owning farm
    DG.updateServer(1)
    powered(generator, false)
    assert(overloads == 1 and warnings == 1 and sent.vehicle == generator)
    assert(generator:getFillUnitFillLevel(1) > 0 and not generator.playing[prefix .. "run"])
    sync(generator, remote, false)
    powered(remote, false)
    local joining = machine(false, 18)
    sync(generator, joining, true)
    assert(overloads == 1 and #joining.played == 0, "shutdown state never replays the warning")
    local function receive()
        local stream = {}
        sent:writeStream(stream, world.toClient)
        stream[1][1] = remote -- resolve the generator ID on the client
        ADS_DieselGeneratorEvent.emptyNew():readStream(stream, world.toServer)
        assert(stream.cursor == #stream)
    end
    receive()
    assert(overloads == 2, "one notification per listening peer")
    player.rootNode.x, player.farmId = 0, 2
    receive()
    player.farmId, ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = 1, false
    receive()
    ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = true
    assert(overloads == 2, "unrelated farms and muted warnings stay quiet")
    local saved = world.xml()
    DG.saveToXMLFile(generator, saved, "vehicle" .. key)
    assert(saved["vehicle" .. key .. "#running"] == false)
    DG.updateServer(config.STOP_MS)
    powered(generator, false)
    assert(DG.getControlKey(generator, player) == "ads_generator_start")
    heaterKW = 0
    DG.requestServer(generator, player, true)
    DG.updateServer(config.START_MS)
    DG.updateServer(delay + tick)
    powered(generator, true)
    assert(overloads == 2)
    DG.onDelete(generator)
    DG.onDelete(remote)
    DG.onDelete(joining)

    -- A dedicated host restores an already overloaded pair. Broadcast each
    -- new trip once without touching a HUD, even when the host isClient.
    g_dedicatedServer, heaterKW, sent = {}, 1.5, nil
    generator = machine(true, 18, xml)
    DG.updateServer(delay)
    powered(generator, false)
    assert(sent.vehicle == generator and overloads == 2 and #generator.played == 0)
    DG.onDelete(generator)
    g_dedicatedServer, sent = nil, nil
    config.OVERLOAD_DELAY_MS = 0
    generator = machine(true, 18, xml)
    DG.updateServer(delay + tick)
    powered(generator, true)
    assert(sent == nil)
    DG.onDelete(generator)
    config.OVERLOAD_DELAY_MS = delay
    g_currentMission.missionDynamicInfo, g_server.broadcastEvent = nil, nil
    O.getLoadKW = getLoad
end

-- Dedicated hosts may report isClient. Restoring a saved running generator
-- must power both outlets and shut them off on fuel exhaustion.
g_dedicatedServer = {}
local restored = machine(true, 0.25, xml)
powered(restored, true)
panel(restored)
DG.updateClient(100)
assert(restored[specName].smoke == nil and restored[specName].runSound == nil and restored.loop.writes == 0)
g_dedicatedServer = nil
local nearby, far, late = machine(false, 0.25), machine(false, 0.25), machine(false, 0)
local muted = machine(false, 0.25)
sync(restored, nearby, true)
sync(restored, far, true)
sync(restored, muted, true)
g_dedicatedServer = {}
clock.dayTime = clock.dayTime + 3600000
DG.updateServer(config.FUEL_INTERVAL_MS)
powered(restored, false)
world.near(restored:getFillUnitFillLevel(1), 0)
assert(#restored.played == 0)
g_dedicatedServer = nil
local stopMask = restored.dirty
sync(restored, nearby, false)
panel(nearby, "0,00 / 7,00 kW", "0,00 l/h", "—")
assert(warnings == 2 and #nearby.played == 2 and nearby.played[2] == prefix .. "stop")
restored.dirty, player.rootNode.x = stopMask, config.EMPTY_WARNING_DISTANCE_M + 1
sync(restored, far, false)
player.rootNode.x = 0
sync(restored, late, true)
ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES = false
restored.dirty = stopMask
sync(restored, muted, false)
assert(warnings == 2 and #late.played == 0, "no distant, muted or late-join warnings")
DG.onDelete(muted)
DG.onDelete(nearby)
DG.onDelete(far)
DG.onDelete(late)
DG.onDelete(restored)

-- Resume one second before midnight. The calendar can skip ahead or go
-- backwards on a month length change while the diesel keeps running.
for _, days in ipairs({{3, 4}, {3, 7}, {24, 13}}) do
    clock.currentDay, clock.currentMonotonicDay, clock.dayTime = days[1], days[1], 86399000
    local generator = machine(true, 18, xml)
    DG.updateServer(config.FUEL_INTERVAL_MS)
    world.near(generator:getFillUnitFillLevel(1), 18, "loading does not consume fuel")
    clock.currentDay, clock.currentMonotonicDay, clock.dayTime = days[2], days[1] + 1, 0
    DG.updateServer(config.FUEL_INTERVAL_MS)
    powered(generator, true)
    world.near(generator:getFillUnitFillLevel(1), 18 - 0.5 / 3600, "one second of idle fuel across midnight")
    DG.onDelete(generator)
end
assert(next(O.outlets) == nil)
DG.updateServer(config.STOP_MS)
assert(overloads == 2, "fuel exhaustion must not report overload")

-- A consumer can tick before the generator, including in the last partial
-- interval at x360. Both sockets must stop delivering at the same instant.
do
    g_dedicatedServer = {}
    function addModEventListener() end
    function entityExists(node) return node ~= nil end
    dofile("scripts/ADS_RoomProbe.lua")
    dofile("scripts/items/ADS_MobileCharger.lua")
    dofile("scripts/core/ADS_Thermal.lua")
    ADS_VehicleProfile = {hasEngineBlockHeater = function() return true end}
    ADS_ServicePoints = {getOffsetPosition = function() return 1, 0, 0 end, getHeaterSocketOffset = function() return {} end}
    AdvancedDamageSystem.getIsElectricVehicle = function() return false end
    AdvancedDamageSystem.hasCVTTransmission = function() return false end
    AdvancedDamageSystem.flushInactiveSimulation = function() end
    ADS_Thermal.markDirty = function() end
    local cord, battery = "spec_ADS_TEST.adsMainsCord", "spec_ADS_TEST.adsMobileCharger"
    local function consumers()
        local charger = {isServer = true, rootNode = {x = 1}, [battery] = {chargeAh = 0, dirtyFlag = 1},
            [cord] = {cordOutlet = {x = 1}, plugPoint = {x = 1}}, raiseActive = function() end, raiseDirtyFlags = function() end}
        local spec = {testLabThermalOverrides = {ambient = -10}, rawEngineTemperature = -10, engineTemperature = -10}
        local tractor = {isServer = true, rootNode = {x = 1}, spec_AdvancedDamageSystem = spec,
            getIsADSExcluded = function() return false end, getIsMotorStarted = function() return false end,
            getLastSpeed = function() return 0 end}
        return charger, tractor, spec
    end
    local function runDry(first, combined)
        clock.dayTime = 0
        local generator = machine(true, 0.2)
        local a, b = O.getGeneratorOutlet(generator, 1), O.getGeneratorOutlet(generator, 2)
        local charger, tractor, spec = consumers()
        ADS_MainsCord.setEnds(charger, nil, a)
        if combined then
            b.adsPowerOutlet.vehicle = tractor
            ADS_Thermal.resetParkedClock(tractor)
        end
        DG.requestServer(generator, player, true)
        clock.dayTime = config.START_MS * 360
        DG.updateServer(config.START_MS)
        powered(generator, true)
        world.near(generator:getFillUnitFillLevel(1), 0.035)
        world.near(charger[battery].chargeAh, 0, "no power during startup")
        local hours = 0.035 / DG.getFuelRateLph(true, 0.4725 + (combined and 1.5 or 0))
        local expectedAh = hours * ADS_Config.ELECTRICAL.MOBILE_CHARGER_MAINS_CURRENT_A
        clock.dayTime = clock.dayTime + 250000
        if first == "heater" then ADS_Thermal.flushParked(tractor) end
        if first ~= "generator" then
            ADS_MainsCord.update(1000)
            world.near(charger[battery].chargeAh, expectedAh, "early cord poll respects the same fuel limit")
        end
        clock.dayTime = clock.dayTime + 20000
        DG.updateServer(config.FUEL_INTERVAL_MS)
        powered(generator, false)
        world.near(generator:getFillUnitFillLevel(1), 0)
        world.near(charger[battery].chargeAh, expectedAh, "shutdown delivers only the remaining powered time")
        if combined then
            local heated = -10 + hours * 60 * ADS_Config.ENGINE_BLOCK_HEATER.DEGREES_PER_GAME_MINUTE
            local cooled = ADS_Thermal.exchangeParked(heated, -10, -10, 270 - hours * 3600, ADS_Config.THERMAL.PARKED_TAU_H.ENGINE)
            world.near(spec.rawEngineTemperature, cooled, "only the unpowered remainder cools passively")
        end
        assert(ADS_MainsCord.getOutlet(charger) == a)
        DG.onDelete(generator)
    end
    runDry("generator", false)
    runDry("charger", false)
    runDry("generator", true)
    runDry("charger", true)
    runDry("heater", true)

    -- Both sockets share a tank. An early poll must not move the instant
    -- the second load drops or the end of the supply.
    g_currentMission.missionInfo = {timeScale = 360}
    local function sharedPower(scenario, earlyPoll)
        clock.dayTime = 0
        local retract, heater = scenario == "retract", scenario == "heater"
        local generator = machine(true, retract and 0.179 or heater and 0.185 or 0.181)
        local a, b = O.getGeneratorOutlet(generator, 1), O.getGeneratorOutlet(generator, 2)
        local first, tractor, spec = consumers()
        local second = consumers()
        ADS_MainsCord.setEnds(first, nil, a)
        if not heater then
            second[battery].chargeAh = retract and 0 or 99.99
            second[cord].cordOutlet.x = b.adsPowerOutlet.node.x + 7.99
            ADS_MainsCord.setEnds(second, nil, b)
        end
        DG.requestServer(generator, player, true)
        clock.dayTime = config.START_MS * 360
        DG.updateServer(config.START_MS)
        if heater then
            spec.engineTemperature, spec.rawEngineTemperature = 39.9, 39.9
            b.adsPowerOutlet.vehicle = tractor
            ADS_Thermal.resetParkedClock(tractor)
            assert(ADS_Thermal.connectEngineBlockHeater(tractor, b))
        end
        if earlyPoll then
            clock.dayTime = clock.dayTime + 20 * 360
            DG.updateServer(20)
            if heater then ADS_Thermal.flushParked(tractor) else ADS_MainsCord.flushCharge(second) end
        end
        if retract then
            clock.dayTime = clock.dayTime + 200 * 360
            DG.updateServer(200)
            second[cord].cordOutlet.x = b.adsPowerOutlet.node.x + 8.01
            world.near(O.getLoadKW(b), 0, "no live load beyond the reach of the cord")
            ADS_MainsCord.update(250)
            assert(ADS_MainsCord.getOutlet(second) == nil and b.adsPowerOutlet.appliance == nil)
        end
        clock.dayTime = (config.START_MS + 260) * 360
        DG.updateServer(retract and 60 or (earlyPoll and 240 or 260))
        if heater then
            clock.dayTime = clock.dayTime + 250 * 360
            DG.updateServer(250)
        end
        -- At -10 C the block warms for six game seconds, then draws 375 W.
        local before = DG.getFuelRateLph(true, 0.4725 + (heater and 1.5 or 0.4725))
        local after = DG.getFuelRateLph(true, 0.4725 + (heater and 0.375 or 0))
        local elapsed = heater and 6 / 3600 or 0.01 / 30
        local hours = retract and 0.014 / before or elapsed + ((heater and 0.020 or 0.016) - elapsed * before) / after
        world.near(first[battery].chargeAh, 30 * hours, scenario)
        if not heater then world.near(second[battery].chargeAh, retract and 30 * hours or 100, "second battery") end
        powered(generator, false)
        DG.onDelete(generator)
    end
    sharedPower("retract", false)
    sharedPower("full", false)
    sharedPower("full", true)
    sharedPower("heater", false)
    sharedPower("heater", true)

    -- Plugging in late must not charge the preceding idle time at the new
    -- load. The first fuel reading falls 40 ms after the connection.
    local function plugLate(fuel, heater)
        clock.dayTime = 0
        local generator = machine(true, fuel)
        local outlet = O.getGeneratorOutlet(generator, 1)
        DG.requestServer(generator, player, true)
        clock.dayTime = config.START_MS * 360
        DG.updateServer(config.START_MS)
        clock.dayTime = clock.dayTime + 220 * 360
        DG.updateServer(220)
        local idleFuel = generator:getFillUnitFillLevel(1) - DG.getFuelUseLiters(true, 0, 0.022)
        local rate = DG.getFuelRateLph(true, heater and 1.5 or 0.4725)
        local hours = math.min(0.004, idleFuel / rate)
        local charger, tractor, spec = consumers()
        if heater then
            ADS_Thermal.resetParkedClock(tractor)
            outlet.adsPowerOutlet.vehicle = tractor
            assert(ADS_Thermal.connectEngineBlockHeater(tractor, outlet))
        else
            ADS_MainsCord.setEnds(charger, nil, outlet)
        end
        clock.dayTime = clock.dayTime + 40 * 360
        DG.updateServer(40)
        if heater then
            ADS_Thermal.flushParked(tractor)
            local heated = -10 + hours * 60 * ADS_Config.ENGINE_BLOCK_HEATER.DEGREES_PER_GAME_MINUTE
            world.near(spec.rawEngineTemperature, ADS_Thermal.exchangeParked(heated, -10, -10,
                (0.004 - hours) * 3600, ADS_Config.THERMAL.PARKED_TAU_H.ENGINE), "late heater connection")
        else
            ADS_MainsCord.flushCharge(charger)
            world.near(charger[battery].chargeAh, hours * ADS_Config.ELECTRICAL.MOBILE_CHARGER_MAINS_CURRENT_A,
                "late charger connection")
        end
        world.near(generator:getFillUnitFillLevel(1), math.max(idleFuel - 0.004 * rate, 0), "idle before connection")
        DG.onDelete(generator)
    end
    plugLate(0.180, false)
    plugLate(0.177, false)
    plugLate(0.180, true)
    plugLate(0.177, true)

    -- Native FillUnit snapshots the tank when the generator is serialized.
    -- Saving the tractor later must not spend any of that saved diesel.
    dofile("scripts/core/ADS_Electricity.lua")
    ADS_Electricity.startMission()
    -- Save the generator first, even if engine heaters are disabled. The
    -- DC dispenser must get only the powered part of the last interval.
    for _, liters in ipairs({0.2, 18}) do
        clock.dayTime = 0
        local generator = machine(true, liters)
        local cart = world.trolley()
        local dispenser = cart[ADS_OilBarrels.DISPENSER_SPEC]
        dispenser.chargeAh, dispenser.chargePercent, dispenser.batteryFlag = 8.8, 0, 4
        cart[cord] = {cordOutlet = {x = 1}, plugPoint = {x = 1}, dirtyFlag = 8}
        ADS_MainsCord.setEnds(cart, nil, O.getGeneratorOutlet(generator, 1))
        DG.requestServer(generator, player, true)
        clock.dayTime = config.START_MS * 360
        DG.updateServer(config.START_MS)
        local before = generator:getFillUnitFillLevel(1)
        local rate = DG.getFuelRateLph(true, 0.0352)
        clock.dayTime = clock.dayTime + 3600000
        local enabled = ADS_Config.ENGINE_BLOCK_HEATER.ENABLED
        ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = false
        ADS_Electricity.prepareSave()
        ADS_Config.ENGINE_BLOCK_HEATER.ENABLED = enabled
        local savedFuel = generator:getFillUnitFillLevel(1)
        world.near(savedFuel, math.max(0, before - rate), "FD-200 demand before generator save")
        ADS_OilDispenser.saveToXMLFile(cart, world.xml(), "vehicle" .. world.trolleyKey)
        world.near(dispenser.chargeAh, 8.8 + math.min(1, before / rate) * 35.2 / 15)
        world.near(generator:getFillUnitFillLevel(1), savedFuel, "no fuel debit after snapshot")
        ADS_MainsCord.setEnds(cart, nil, nil)
        DG.onDelete(generator)
    end
    local function saveHeating(liters, generatorFirst, expectedFuel)
        clock.dayTime = 0
        local generator = machine(true, liters)
        local _, tractor, spec = consumers()
        function tractor:getUniqueId() return "tractor" end
        O.getGeneratorOutlet(generator, 2).adsPowerOutlet.vehicle = tractor
        ADS_Thermal.resetParkedClock(tractor)
        DG.requestServer(generator, player, true)
        clock.dayTime = config.START_MS * 360
        DG.updateServer(config.START_MS)
        clock.dayTime = clock.dayTime + 200 * 360
        DG.updateServer(200)
        -- Saving while the initial room scan is pending defers parked heat.
        spec.pendingRoomLoad = {}
        local before = generator:getFillUnitFillLevel(1)
        ADS_Electricity.prepareSave()
        world.near(generator:getFillUnitFillLevel(1), before, "unresolved room keeps its pending interval")
        spec.pendingRoomLoad = nil
        ADS_Electricity.prepareSave()
        ADS_Electricity.prepareSave()
        local xml = world.xml()
        if not generatorFirst then ADS_Thermal.flushParked(tractor) end
        local savedFuel = generator:getFillUnitFillLevel(1)
        DG.saveToXMLFile(generator, xml, "vehicle" .. key)
        if generatorFirst then ADS_Thermal.flushParked(tractor) end
        world.near(savedFuel, expectedFuel, "saved tank before the next fuel tick")
        world.near(generator:getFillUnitFillLevel(1), savedFuel, "no additional debit while saving the tractor")
        local temperature = spec.rawEngineTemperature
        DG.onDelete(generator)

        g_currentMission.vehicleSystem = {getVehicleByUniqueId = function(_, id)
            assert(id == "tractor")
            return tractor
        end}
        local copy = machine(true, savedFuel, xml)
        local socket = O.getGeneratorOutlet(copy, 2)
        powered(copy, expectedFuel > 0)
        assert(socket.adsPowerOutlet.vehicle == tractor)
        assert((ADS_Thermal.getEngineBlockHeaterSource(tractor) == socket) == (expectedFuel > 0))
        DG.onDelete(copy)
        return temperature
    end
    for _, case in ipairs({{0.180, 0}, {0.200, 0.0175}, {18, 17.835}}) do
        local first = saveHeating(case[1], true, case[2])
        world.near(first, saveHeating(case[1], false, case[2]), "same heat in both save orders")
    end
end
print("DG7500 fuel, overload, socket power, engine sounds, save, join and cleanup passed")

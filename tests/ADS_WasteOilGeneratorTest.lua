-- Exercise actual WO-8 lifecycle, scheduler, grid, controls and join/update payloads.
g_currentModDirectory, g_currentModName = "", "ADS"
g_server, g_dedicatedServer, g_time = {}, {}, 1
local now, hour = 0, 3600000
function addModEventListener() end
FarmManager = {SPECTATOR_FARM_ID = 0}
PlaceablePropertyState = {CONSTRUCTION_PREVIEW = 5}
ADS_RoomProbe = {gameTimeMs = function() return now end}
ADS_Utils = {isHeadlessServer = function() return true end}
ADS_PowerOutlet = {getHeldOutlet = function() end, isInReach = function(_, p) return not p.distant end}
ADS_MainsCord = {getHeld = function() end}
ADS_WallMount = {applyPaint = function() end, canSeeControl = function(_, p) return not p.blocked end}
ADS_WallHeater = {getLoadKW = function() return 5 end, flushElectricity = function() end}
function getWorldTranslation() return 0, 0, 1 end
function worldToLocal(_, x, y, z) return x, y, z end
bit32 = {btest = function(a,b) return a == b end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_FarmGeneration.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_WasteOilView.lua")
dofile("scripts/items/ADS_WasteOilGenerator.lua")
dofile("scripts/items/ADS_WasteOilRefill.lua")

local M, grid = ADS_WasteOilGenerator, ADS_Electricity
local function near(a, b)
    assert(math.abs(a - b) < 1e-8, tostring(a) .. " expected " .. b)
end
local function create(server)
    local obj = {isServer = server, isClient = true, farm = 1, dirty = 0, rootNode = 1,
        xmlFile = {getValue = function() return 42 end}, getNextDirtyFlag = function() return 2 end,
        getOwnerFarmId = function(self) return self.farm end, getIsSynchronized = function() return true end,
        raiseDirtyFlags = function(self, flag) assert(flag == 2) self.dirty = self.dirty + 1 end}
    M.onLoad(obj)
    return obj, M.getState(obj)
end
local player = {farmId = 1, getHeldHandTool = function() end, getAreHandsHoldingObject = function() return false end}
local function save(item)
    local store = {getValue = function(self, k, v) if self[k] ~= nil then return self[k] end return v end,
        setValue = function(self, k, v) self[k] = v end}
    M.saveToXMLFile(item, store, "test")
    return store
end
local station, state = create(true)
M.onFinalizePlacement(station)
M.startMission()
assert(M.canPack(station))
assert(not M.requestServer(station, player, "switch", false))
assert(M.addOilServer(station, 1) == 0)
assert(M.requestServer(station, player, "hatch", false))
assert(not M.canPack(station))
assert(M.addOilServer(station, 405) == 400)
assert(M.addOilServer(station, 0/0) == 0 and M.addOilServer(station, -5) == 0)
assert(M.requestServer(station, player, "hatch", true))
player.blocked = true
assert(not M.requestServer(station, player, "switch", false))
player.blocked, player.farmId = false, 2
assert(not M.requestServer(station, player, "switch", false))
player.farmId = 1
assert(M.requestServer(station, player, "switch", false))
assert(not M.requestServer(station, player, "switch", false))
assert(state.running and not M.canPack(station))
now = 8 * hour
M.update(1000)
near(state.liters, 396.8)
assert(state.running and state.outputKW == 0)
local dirty = station.dirty
for i = 1, 200 do M.update(25) end
assert(dirty == station.dirty)
local saved = save(station)
local order = state.order
M.onDelete(station)
M.clear()
grid.reset()
station, state = create(true)
M.loadFromXMLFile(station, saved, "test", false)
M.onFinalizePlacement(station)
M.startMission()
assert(state.running and state.order == order)
near(state.liters, 396.8)
local load = {isServer = true, adsWallHeater = {}, getOwnerFarmId = function() return 1 end}
grid.connect(load)
grid.setLoad(load, 5)
now = 9 * hour
M.update(1000)
near(state.liters, 394.1)
near(state.outputKW, 5)
near(grid.getReadings()[1].generatedKWh, 5)
local function push(s, value) s[#s + 1] = value return value end
local function pull(s) assert(#s > 0) return table.remove(s, 1) end
streamWriteFloat32, streamWriteBool, streamReadBool, streamReadFloat32 = push, push, pull, pull
function streamWriteUIntN(s, v, n) assert(n == 13 and v < 2^n) push(s, v) end
function streamReadUIntN(s, n) assert(n == 13) return pull(s) end
local host = {getIsServer = function() return true end}
local peer = {getIsServer = function() return false end}
local remote, snapshot = create(false)
local stream = {}
state.refillActive, state.pumping, state.hatchOpen = true, true, true
M.onWriteStream(station, stream, peer)
M.onReadStream(remote, stream, host)
assert(#stream == 0 and snapshot.hatchOpen and snapshot.refillActive and snapshot.pumping and snapshot.running)
near(snapshot.liters, state.liters)
near(snapshot.outputKW, 5)
assert(ADS_WasteOilRefill.isBusy(remote))
state.refillActive, state.pumping, state.hatchOpen = false, false, false
M.onWriteUpdateStream(station, stream, peer, 0)
assert(#stream == 1)
M.onReadUpdateStream(remote, stream, 1, host)
assert(snapshot.refillActive)
now = 10 * hour
station.farm = 2
M.onOwnerChanged(station)
assert(not state.running)
near(state.liters, 391.4)
M.onWriteUpdateStream(station, stream, peer, state.flag)
M.onReadUpdateStream(remote, stream, 2, host)
assert(#stream == 0 and not snapshot.refillActive and not snapshot.pumping and not snapshot.running)
-- The fourth combination of the two transfer bits carries the temporary packing lock.
state.busy = true
M.onWriteStream(station, stream, peer)
assert(#stream == 6 and stream[3] == false and stream[4] == true)
M.onReadStream(remote, stream, host)
assert(snapshot.busy and not snapshot.refillActive and not snapshot.pumping)
state.busy = nil
M.onWriteUpdateStream(station, stream, peer, state.flag)
M.onReadUpdateStream(remote, stream, 3, host)
assert(not snapshot.busy and not snapshot.refillActive and not snapshot.pumping)
state.refillActive = true
M.onWriteUpdateStream(station, stream, peer, state.flag)
M.onReadUpdateStream(remote, stream, 4, host)
assert(not snapshot.busy and snapshot.refillActive and not snapshot.pumping and #stream == 0)
state.refillActive = false
now = 11 * hour
local row = grid.getReadings()[1]
near(row.kWh, 5)
near(row.generatedKWh, 10)
player.farmId = 2
state.liters = 0.1
assert(M.requestServer(station, player, "switch", false))
now = 12 * hour
M.update(1000)
assert(not state.running and state.liters == 0)
assert(M.requestServer(station, player, "hatch", false))
near(M.addOilServer(station, 10), 10)
assert(not state.running)
M.onDelete(station)
assert(not next(M.instances))

-- A construction preview must already have the slot when the selected tint is applied.
local slot, painted
ADS_Utils.isHeadlessServer = function() return false end
function setVisibility() end
function setMaterialSlotName(node, index, name)
    assert(node == 42 and index == 0)
    slot = name
end
ADS_WallMount.applyPaint = function(item, name)
    assert(name == "ads_wo8" and slot == name)
    painted = item
end
local preview = create(false)
assert(painted == preview)
M.onDelete(preview)

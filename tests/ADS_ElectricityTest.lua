-- Grid meter through the actual sockets, trigger edges and host command.
g_currentModName, g_currentModDirectory, g_time = "ADS", "", 0
g_server, g_dedicatedServer, AdvancedDamageSystem = {}, {}, {}
local env = {currentMonotonicDay = 1, dayTime = 23 * 3600000}
g_currentMission = {environment = env, isMissionStarted = true, getIsServer = function() return true end}
function addModEventListener() end
function getWorldTranslation(n) return n.x, 0, 0 end
function entityExists(n) return n ~= nil end
local command
function addConsoleCommand(name, _, handler)
    if name == "ads_electricity" then command = handler end
end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/ADS_RoomProbe.lua")
dofile("scripts/core/ADS_Electricity.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_PushCart.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_OilDrainCart.lua")
dofile("scripts/items/ADS_WallHeater.lua")
dofile("scripts/items/ADS_PowerOutlet.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
dofile("scripts/items/ADS_PortableHeater.lua")
dofile("scripts/ADS_ConsoleCommands.lua")
local grid, outlet, cord = ADS_Electricity, ADS_PowerOutlet, ADS_MainsCord
local hour = 3600000
local function advance(ms, real)
    g_time = g_time + (real or 100)
    local clock = env.dayTime + ms
    env.currentMonotonicDay = env.currentMonotonicDay + math.floor(clock / (24 * hour))
    env.dayTime = clock % (24 * hour)
end
local function reading(farm, kw, kWh)
    local row = assert(grid.getReadings()[farm])
    assert(math.abs(row.kw - kw) < 1e-8, row.kw .. " kW expected " .. kw)
    assert(math.abs(row.kWh - kWh) < 1e-8, row.kWh .. " kWh expected " .. kWh)
end
local function rates(farm, day, night, dayCost, nightCost)
    local row = assert(grid.getReadings()[farm])
    for key, value in pairs({dayKWh = day, nightKWh = night, kWh = day + night,
            dayCost = dayCost, nightCost = nightCost, cost = dayCost + nightCost}) do
        assert(math.abs(row[key] - value) < 1e-8, key .. ": " .. row[key] .. " expected " .. value)
    end
end
local function owner(id)
    return {rootNode = {x = 0}, isServer = true, farm = id,
        getOwnerFarmId = function(self) return self.farm end, raiseDirtyFlags = function() end}
end
local function socket(bank)
    local socket = {isServer = true, adsPowerOutlet = {bank = bank, node = bank.rootNode}}
    outlet.onFinalizePlacement(socket)
    return socket
end
local function appliance(socket)
    local cart = owner(9)
    local tool = {isServer = true, getIsHeld = function() return true end,
        raiseDirtyFlags = function() end, raiseActive = function() end}
    local holder = {parent = cart, getSpawnedHandTool = function() return tool end}
    tool.spec_tethered = {attachedHolder = holder}
    cart.spec_handToolHolders = {handToolHolders = {holder}}
    cart["spec_ADS.adsMainsCord"] = {cordOutlet = cart.rootNode, plugPoint = cart.rootNode}
    cart.raiseActive = function() end
    cord.setEnds(cart, nil, socket)
    return cart, tool
end

local bank = owner(1)
local a, b = socket(bank), socket(bank)
local compressor, gun = appliance(a)
gun["spec_ADS.adsHandTools"] = {toolKind = "airBlower"}
local dispenser, nozzle = appliance(b)
local oil = ADS_OilBarrels
dispenser[oil.DISPENSER_SPEC] = {fillUnitIndex = 1}
dispenser.getFillUnitFillLevel = function() return 20 end
dispenser.getFillUnitFillType = function() return 1 end
nozzle[oil.GUN_SPEC] = {}
local player = {}
nozzle.getCarryingPlayer = function() return player end
ADS_Canisters = {
    getContentInfo = function() return {consumableKey = "engineOil"} end,
    getFluidInfo = function() end, getDrumPourFeedback = function() end, refreshDrumPourDisplay = function() end
}
assert(next(outlet.activeOutlets) == nil, "both tools use appliance cords")
advance(hour * 2)
reading(1, 0, 0)
assert(adsHandTools.setAirBlowerActiveServer(gun, true))
advance(60000)
assert(oil.startGunPourServer(player, nozzle, {}, nil, 1))
reading(1, 2.05, 0.025)
advance(60000)
oil.stopGunPourServer(nozzle)
assert(adsHandTools.setAirBlowerActiveServer(gun, false))
local refill = ADS_Config.HAND_TOOLS.AIR_GUN.MOTOR_RUN_ON_MS
local expected = (1.5 * 2 + 0.55) / 60
reading(1, 1.5, expected)
advance(120000, refill * 2)
cord.update(refill * 2)
expected = expected + 1.5 / 60
reading(1, 0, expected)
assert(grid.getReadings()[9] == nil, "bill the supply, not the equipment")
cord.setEnds(dispenser, nil, nil)

-- A renewed request keeps running, but no later than its last deadline.
local drain, waste = appliance(b)
drain["spec_ADS.adsPushCart"] = {gunHoseStart = 1}
local lease = ADS_Config.OIL_DRAIN_CART.PUMP_REQUEST_TIMEOUT_MS
waste[oil.GUN_SPEC] = {isPouring = true, wastePump = {expiresAt = g_time + lease, player = player}}
ADS_OilDrainCart.renewPumpServer(waste, player)
advance(10000, lease / 2)
ADS_OilDrainCart.renewPumpServer(waste, player)
advance(40000, lease * 2)
ADS_OilDrainCart.stopPumpServer(waste)
expected = expected + 0.37 * 30000 / hour
reading(1, 0, expected)
outlet.onDelete(b)
assert(cord.getOutlet(drain) == nil)

-- Settle under the previous owner even when the new farm owns the bank already.
assert(adsHandTools.setAirBlowerActiveServer(gun, true))
advance(hour)
bank.farm = 2
outlet.onOwnerChanged(bank)
expected = expected + 1.5
advance(hour / 2)
reading(1, 0, expected)
reading(2, 1.5, 0.75)
advance(hour / 2)
outlet.onDelete(a)
reading(2, 0, 1.5)

-- Neither autonomous supply registers a grid consumer, even at full load.
for _, kind in ipairs({"generator", "mobile"}) do
    local source = owner(3)
    source.getLastSpeed = function() return 0 end
    local other = {isServer = true, rootNode = source.rootNode,
        adsPowerOutlet = {node = source.rootNode, [kind] = source, powered = true, exterior = true}}
    outlet.onFinalizePlacement(other)
    cord.setEnds(compressor, nil, other)
    assert(outlet.getLoadKW(other) == 1.5)
    advance(8 * hour)
    grid.addEnergy(compressor, 10)
    cord.setEnds(compressor, nil, nil)
    assert(grid.getReadings()[3] == nil)
end
reading(2, 0, 1.5)

-- A hard-wired fan has no cord. Reads flush a partial interval only once.
env.dayTime = 21 * hour
local fixed = owner(2)
fixed.adsWallHeater = {mode = 1, power = 15, enabled = false}
ADS_WallHeater.activate(fixed)
assert(ADS_WallHeater.setEnabled(fixed, true))
advance(8 * hour)
reading(2, 0.12, 2.46)
reading(2, 0.12, 2.46)
local original, lines = print, {}
print = function(line) lines[#lines + 1] = line end
local commands = AdvancedDamageSystem.ConsoleCommands
commands[command](commands)
print = original
assert(#lines == 2 and lines[2]:find("Farm 2 | Grid 0.1200 kW | Month 2.460000 kWh", 1, true))
assert(lines[2]:find("Lifetime 2.460000 kWh", 1, true))
assert(lines[2]:find("cost 0.2460 | Day/flat 0.000000 kWh, cost 0.0000 | Night 2.460000 kWh, cost 0.2460", 1, true))
ADS_WallHeater.onDelete(fixed)
advance(hour)
reading(2, 0, 2.46)
grid.onFarmDeleted(nil, 2)
assert(not grid.getReadings()[2])

-- A portable M15 left in fan mode overnight should use 960 Wh. Neither
-- disconnecting between checks nor switching to the generator bills more.
local wall = owner(5)
wall.adsPowerOutlet = {node = wall.rootNode}
outlet.onFinalizePlacement(wall)
local fan = appliance(nil)
fan["spec_ADS.adsPortableHeater"] = {}
fan.adsWallHeater = {portable = true, supplied = false, power = 15, mode = 1, enabled = true}
fan.getLastSpeed = function() return 0 end
ADS_Thermal = {getEnvironmentTemperature = function() return 10 end}
ADS_WallHeater.activate(fan)
env.dayTime = 23 * hour
cord.setEnds(fan, nil, wall)
reading(5, 0.12, 0)
advance(8 * hour)
cord.setEnds(fan, nil, nil)
reading(5, 0, 0.96)
rates(5, 0, 0.96, 0, 0.096)
local dg = {isServer = true, adsPowerOutlet = {node = wall.rootNode, generator = owner(6), powered = true}}
outlet.onFinalizePlacement(dg)
cord.setEnds(fan, nil, dg)
assert(outlet.getLoadKW(dg) == 0.12)
advance(8 * hour)
cord.setEnds(fan, nil, nil)
reading(5, 0, 0.96)
assert(not grid.getReadings()[6])
ADS_PortableHeater.onDelete(fan)

-- A fixed M15 fan runs across both cut points, midnight and two full days.
-- Reading at an exact boundary must never charge that instant twice.
local day = 24 * hour
assert(grid.nextBoundary(7 * hour - 1) == 7 * hour)
assert(grid.nextBoundary(7 * hour) == 21 * hour)
assert(grid.nextBoundary(21 * hour) == day + 7 * hour)
env.dayTime = 20.5 * hour
local meter = owner(10)
meter.adsWallHeater = {mode = 1, power = 15, enabled = false}
ADS_WallHeater.activate(meter)
assert(ADS_WallHeater.setEnabled(meter, true))
advance(2 * day + 11 * hour)
rates(10, 29 * 0.12, 30 * 0.12, 29 * 0.024, 30 * 0.012)
grid.getReadings()[10].dayCost = 0
rates(10, 29 * 0.12, 30 * 0.12, 29 * 0.024, 30 * 0.012)
ADS_WallHeater.onDelete(meter)

-- A real-time cutoff halfway through a long update ends exactly at 21:00.
-- The second half of the update cannot move part of the load into the night.
local timed = owner(11)
local timedOutlet = socket(timed)
local air = appliance(timedOutlet)
env.dayTime = 21 * hour - 30000
grid.setLoad(air, 1.5, g_time + 1000)
advance(60000, 2000)
rates(11, 0.0125, 0, 0.0025, 0)
cord.setEnds(air, nil, nil)

-- Use the server's real settings path. No reading is taken while the price,
-- billing mode and payment switch change under a running appliance.
function Class(t) return {__index = t} end
function InitEventClass() end
math.clamp = function(v, lo, hi) return math.min(hi, math.max(lo, v)) end
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
local apply = ADS_SettingsSyncEvent.applyConfigValues
local live = owner(12)
live.adsWallHeater = {mode = 1, power = 15, enabled = false}
env.dayTime = 20 * hour
ADS_WallHeater.activate(live)
assert(ADS_WallHeater.setEnabled(live, true))
advance(2 * hour) -- 20:00–22:00 at 0.20 and 0.10
assert(apply({electricityDayPrice = 0.50, electricityNightPrice = 0.30}))
advance(hour) -- night at 0.30
assert(apply({electricityDualRate = false}))
advance(hour) -- flat at 0.50
assert(apply({electricityEnabled = false, electricityDualRate = true}))
advance(8 * hour) -- seven night hours, one day hour, both free
assert(apply({electricityEnabled = true, electricityDayPrice = 0}))
advance(hour) -- zero is also a valid price
rates(12, 4 * 0.12, 9 * 0.12, 0.12 * (0.20 + 0.50), 0.12 * (0.10 + 0.30))
ADS_WallHeater.onDelete(live)

-- A dedicated server has no local gun carrier or audio. A remote pickup
-- starts the same short receiver fill, including when another player
-- connects the compressor after the gun is already in hand.
local pumpSocket = socket(owner(13))
local pump, blower = appliance(pumpSocket)
blower["spec_ADS.adsHandTools"] = {toolKind = "airBlower"}
assert(not g_localPlayer and g_dedicatedServer)
adsHandTools.onHeldStart(blower)
reading(13, 1.5, 0)
advance(refill * 2, refill * 2)
local refillKWh = 1.5 * refill / hour
reading(13, 0, refillKWh)
cord.setEnds(pump, nil, nil)
adsHandTools.onHeldStart(blower)
advance(hour, refill * 2)
reading(13, 0, refillKWh)
cord.setEnds(pump, nil, pumpSocket)
reading(13, 1.5, refillKWh)
advance(refill / 2, refill / 2)
cord.setEnds(pump, nil, nil)
advance(hour, refill * 2)
reading(13, 0, refillKWh * 1.5)

-- No operations on other farms' inventories, empty sockets or client copies.
local remote = owner(7)
remote.isServer = false
remote.adsWallHeater = {portable = false}
grid.connect(remote, nil)
grid.addEnergy(remote, 42)
for _ = 1, 300 do socket(owner(8)) end
local rows = grid.getReadings()
assert(not rows[7] and not rows[8])
grid.reset()
assert(not next(grid.getReadings()), "totals do not survive a map change")

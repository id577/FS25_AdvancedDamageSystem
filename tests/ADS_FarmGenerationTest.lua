-- Simultaneous use, station priority, time boundaries and empty tanks.
g_currentModDirectory, g_currentModName = "", "ADS"
g_server, g_time = {}, 0
function addModEventListener() end
local hour = 3600000
local now
ADS_RoomProbe = {gameTimeMs = function() return now end}
ADS_WallHeater = {flushElectricity = function() end, getLoadKW = function(item) return item.kw or 0 end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_FarmGeneration.lua")
dofile("scripts/core/ADS_Electricity.lua")
local grid, gen = ADS_Electricity, ADS_FarmGeneration
local function near(a, b)
    assert(math.abs(a - b) < 1e-7, tostring(a) .. " expected " .. b)
end
local function appliance(id, kw)
    local item = {isServer = true, adsWallHeater = {}, kw = kw, getOwnerFarmId = function() return id end}
    assert(grid.connect(item))
    if kw then grid.setLoad(item, kw) end
    return item
end
local function station(order, liters, id)
    local state = {order = order, liters = liters}
    local item = {isServer = true, adsWasteOilGenerator = state, getOwnerFarmId = function() return id or 1 end}
    assert(grid.connect(item))
    grid.setGeneratorRunning(item, state, true)
    return state, item
end

now = 20 * hour
local a, item = station(2, 20)
local b = station(1, 3.6)
local load, other = appliance(1, 10), appliance(2, 7)
local snap = grid.getReadings()
near(snap[1].kw, 0)
near(a.outputKW, 2)
near(b.outputKW, 8)
near(snap[2].kw, 7)
now = 22 * hour
snap = grid.getReadings()
assert(not b.running)
near(b.liters, 0)
near(a.liters, 20 - 1.8 - 3.6)
near(snap[1].generatedKWh, 18)
near(snap[1].savedCost, 2.8)
near(snap[1].kWh, 2)
near(snap[1].cost, 0.2)
near(snap[2].kWh, 14)
near(snap[1].kw, 2)
near(grid.getReadings()[1].lifetimeKWh, 2)
grid.setLoad(load, 0)
load.kw = 0
now = now + 8 * hour
grid.flushAll()
near(a.liters, 20 - 1.8 - 3.6 - 3.2)
assert(a.running)
grid.setGeneratorRunning(item, a, false)
grid.setLoad(load, 1)
now = now + hour
near(grid.getReadings()[1].kWh, 3)
near(a.liters, 11.4)

-- Same overall kWh, different overlap. Reports can arrive in either order.
for _, reverse in ipairs({true, false}) do
    grid.reset()
    now = 0
    local s = station(1, 100)
    local x, y = appliance(1), appliance(1)
    if reverse then grid.addEnergy(y, 4, hour / 2, hour) end
    grid.addEnergy(x, 6, 0, hour)
    if not reverse then grid.addEnergy(y, 4, hour / 2, hour) end
    now = hour
    local row = grid.getReadings()[1]
    near(row.generatedKWh, 7)
    near(row.kWh, 3)
    near(s.liters, 96.7)
end

grid.reset()
now = 0
local s = station(1, 1.8)
local x = appliance(1)
grid.addEnergy(x, 4, 0, hour / 2)
grid.addEnergy(x, 1, hour / 2, hour)
now = hour
near(grid.getReadings()[1].kWh, 1)
assert(not s.running and not gen.active(1))

-- Linear 0..12 kW in one hour. Dispatch changes at 2 and 8 kW.
grid.reset()
now = 0
local u = station(1, 50)
local profile = appliance(1)
grid.addRamp(profile, 0, hour, 0, 12)
now = hour
near(grid.getReadings()[1].kWh, 2/3)
near(u.liters, 50 - (1.1/6 + 2.7/2 + 3.6/3))
grid.reset()
now = 0
local starved = station(1, 1.1/6 + 2.7/2)
profile = appliance(1)
grid.addRamp(profile, 0, hour, 0, 12)
now = hour
near(grid.getReadings()[1].generatedKWh, 8/3)
assert(not starved.running)
grid.reset()
now = 0
local dry = station(1, 0.2)
now = hour
grid.flushAll()
assert(not dry.running and dry.liters == 0)

-- A stationary suction hose is its own grid consumer. The general
-- tethered-tool notification must not replace its demand with zero.
grid.reset()
now, g_time = 0, 0
local stopped, pump = station(1, 0)
ADS_OilBarrels = {GUN_SPEC = "gun"}
local gun = {spec_tethered = {attachedHolder = {parent = pump}}, gun = {wastePump = {expiresAt = 500}}}
stopped.pumping = true
grid.setLoad(pump, 0.55)
grid.toolChanged(gun)
near(grid.getReadings()[1].kw, 0.55)
now, g_time = hour * 0.25, 250
gun.gun.wastePump.expiresAt = 750
grid.toolChanged(gun)
now, g_time = hour, 1000
near(grid.getReadings()[1].kWh, 0.55 * 0.75)
near(grid.getReadings()[1].kw, 0)

-- While the building is being restored, retain coincident loads until
-- the block heater can report the same interval. Other farms keep running.
grid.reset()
now = 0
local restored = station(1, 100)
local independent = station(1, 100, 2)
local fan = appliance(1, 1)
local tractor = {isServer = true, spec_AdvancedDamageSystem = {pendingRoomLoad = true, adsUpdateSchedule = true}}
local socket = {getOwnerFarmId = function() return 1 end, adsPowerOutlet = {vehicle = tractor}}
ADS_PowerOutlet = {getSocketOwner = function(o) return o end, getLoadKW = function() return 4 end}
local since = 0
ADS_Thermal = {
    getEngineBlockHeaterSource = function() return socket end,
    flushParked = function(vehicle)
        if now > since then
            grid.addRamp(vehicle, since, now, 4, 4)
            since = now
        end
    end
}
grid.connect(tractor, socket)
now = hour
grid.updateGeneration()
near(restored.liters, 100)
near(independent.liters, 99.6)
now = 2 * hour
tractor.spec_AdvancedDamageSystem.pendingRoomLoad = nil
grid.updateGeneration()
near(restored.liters, 94.6)
near(grid.getReadings()[1].generatedKWh, 10)
near(grid.getReadings()[1].kWh, 0)
near(independent.liters, 99.2)
grid.reset()

-- Drivable owns the saved kilometres. Simulate its accumulating reading,
-- then exercise the complete ADS join, update and retry paths.
local F = dofile("tests/ADS_NetworkCostFixture.lua")
dofile("scripts/ADS_Units.lua")
local V = ADS_VehicleState
local server, state = F.tractor(true)
server.spec_drivable = {odometerMilage = 0, cruiseControl = {isActive = false}}
V.finalizeLoadedState(server)
local peers = {}
for i = 1, 8 do
    local client = F.tractor(false)
    client.spec_drivable = {odometerMilage = 999, cruiseControl = {isActive = false}}
    local connection = F.connection()
    F.transfer(server, connection, client)
    assert(V.getOdometerMeters(client) == 0, "server zero overrides any local estimate")
    assert(V.getOdometerMeters(client, true) == 0, "never use absolute client kilometres for the drum")
    peers[i] = {client = client, connection = connection}
end
local function move(km, changed)
    server.mask, server.raises = 0, 0
    server.spec_drivable.odometerMilage = km
    assert(V.markDirty(server) == changed, "unexpected change at " .. km)
    assert(server.raises == (changed and 1 or 0))
    assert(not V.markDirty(server), "unchanged reading raised twice")
    return server.mask
end

ADS_Config.HUD.SHOW_ODOMETER = false
for m = 1, 99 do move(m * 0.001, false) end
local mask = move(0.1001, true)
assert(mask == state.adsDirtyFlag_vehicleState)
for _, peer in ipairs(peers) do
    local s = F.transfer(server, peer.connection, peer.client, mask)
    assert(s.bits == 9 + 32, "only presence bits and distance, no powertrain payload")
    assert(V.getOdometerMeters(peer.client) == 100)
    assert(F.transfer(server, peer.connection, peer.client, mask).bits == 9)
end
local first, second = peers[1], peers[2]
assert(math.abs(V.getOdometerMeters(server, true) - 100.1) < 1e-7 and V.getOdometerMeters(server) == 100)
first.client.spec_drivable.odometerMilage = 999.0255
assert(math.abs(V.getOdometerMeters(first.client, true) - 125.5) < 1e-7)
assert(V.getOdometerMeters(first.client) == 100, "partial rotation never changes the confirmed reading")
move(0.1608, false)
mask = move(0.1611, true)
F.transfer(server, first.connection, nil, mask)
F.transfer(server, second.connection, second.client, mask)
assert(V.getOdometerMeters(first.client) == 100 and V.getOdometerMeters(second.client) == 161)
g_time = g_time + 1500
server.mask = 0
ADS_Utils.raiseDueRepeats(server, state)
assert(server.mask == mask)
F.transfer(server, first.connection, first.client, server.mask)
assert(V.getOdometerMeters(first.client) == 161, "recover a lost imperial boundary")
assert(V.getOdometerMeters(first.client, true) == 161, "re-anchor local travel on a retry")
first.client.spec_drivable.odometerMilage = 999.03
assert(math.abs(V.getOdometerMeters(first.client, true) - 165.5) < 1e-7)
first.client.spec_drivable.odometerMilage = 1001
assert(V.getOdometerMeters(first.client, true) == 200, "bound movement while awaiting the next server sample")

-- A simultaneous vehicle-state change must not consume the mileage change.
server.spec_drivable.odometerMilage = 319.420258
state.realOperatingTime = state.realOperatingTime + 20000
assert(V.markDirty(server))
F.transfer(server, first.connection, first.client, server.mask)
assert(V.getOdometerMeters(first.client) == 319420)
assert(first.client.spec_AdvancedDamageSystem.realOperatingTime == state.realOperatingTime)
server.spec_drivable.odometerMilage = 319.425
F.transfer(server, second.connection, second.client)
assert(V.getOdometerMeters(second.client) == 319425, "late join gets current metres")
assert(second.client.spec_drivable.odometerMilage == 999, "leave native client fields untouched")
ADS_Config.HUD.SHOW_ODOMETER = true
for system = 1, 3 do
    ADS_Config.HUD.UNIT_SYSTEM = system
    assert(ADS_Units.getDistanceTenths(319425, ADS_Units.isMetric()) == (system == 1 and 3194 or 1984))
    assert(not V.markDirty(server), "local settings do not dirty simulation state")
end
mask = move(0, true)
F.transfer(server, second.connection, second.client, mask)
assert(V.getOdometerMeters(second.client) == 0)
mask = move(0 / 0, true)
F.transfer(server, second.connection, second.client, mask)
assert(V.getOdometerMeters(second.client) == nil)
assert(V.getOdometerMeters(second.client, true) == nil)

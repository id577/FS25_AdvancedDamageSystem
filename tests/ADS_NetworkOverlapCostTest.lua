-- #375: one write callback per recipient, even when only another
-- specialization requested it. A collision can also come from flag exhaustion.
local F = dofile("tests/ADS_NetworkCostFixture.lua")
local all, snapshot = 4294967295, string.rep("x", 46000)

local function unchanged(label, limit, mask)
    local host, spec = F.tractor(true, limit)
    local client, received = F.tractor(false, limit)
    local conn = F.connection()
    spec.lastInspectionSnapshot = snapshot
    ADS_Maintenance.initializeSyncState(host)
    F.transfer(host, conn, client)
    assert(received.lastInspectionSnapshot == snapshot)
    local bits, copies = 0, 0
    for i = 1, 30 do
        g_time = g_time + 33
        local s = F.transfer(host, conn, client, mask)
        bits = bits + s.bits
        for _, field in ipairs(s) do
            if field[2] == snapshot then copies = copies + 1 end
        end
    end
    F.report(label .. " / " .. copies .. " snapshot copies", bits, 30)
    assert(bits == 30 * 8 and copies == 0, "#375 " .. label .. " resent unchanged groups")

    -- Real, simultaneous changes sharing a bit must both survive any filter.
    spec.nextWorkOrderId, spec.rawEngineTemperature = 23, 96
    ADS_Maintenance.markDirty(host)
    ADS_Thermal.markDirty(host)
    assert(host.mask ~= 0)
    local changed = F.transfer(host, conn, client, host.mask)
    assert(changed.bits < 46500 * 8, "unrelated groups included in a real update")
    assert(received.nextWorkOrderId == 23 and received.rawEngineTemperature == 96)
    assert(F.transfer(host, conn, client, mask).bits == 8, "same change written twice before retry")
end
unchanged("Foreign bit", nil, 128)
unchanged("Full mask", nil, all)
unchanged("Last 3 flags shared", 16, 16)
unchanged("All flags shared", 1, 1)

-- Dropping an update means writing it but never calling the receiving reader.
-- The middle client loses one update, the last loses the first two payloads.
-- Only the server's own scheduler offers recovery. No foreign mask helps it.
local host, spec = F.tractor(true)
F.isolateSimulation(host)
local peers = {}
for i = 1, 3 do
    local client, received = F.tractor(false)
    local peer = {conn = F.connection(), client = client, spec = received, drops = i - 1}
    peers[i] = peer
    F.transfer(host, peer.conn, client)
end
spec.nextWorkOrderId = 42
host:adsUpdate(250)
assert(host.mask == spec.adsDirtyFlag_maintenance)
local function deliver(peer, mask)
    local s = F.transfer(host, peer.conn, nil, mask)
    if s.bits > 8 and peer.drops > 0 then
        peer.drops = peer.drops - 1
    else
        peer.client:onReadUpdateStream(s, 0, F.server)
        assert(s.index == #s)
    end
    return s.bits
end
deliver(peers[1], host.mask)
assert(peers[1].spec.nextWorkOrderId == 42)
local late, lateSpec = F.tractor(false)
local lateConn = F.connection()
F.transfer(host, lateConn, late)
assert(lateSpec.nextWorkOrderId == 42)
for i = 2, 3 do
    assert(deliver(peers[i], host.mask) > 8, "late join suppressed another client's pending change")
    assert(peers[i].spec.nextWorkOrderId ~= 42)
end
local retryBits, retries, restoredAt = 0, 0, nil
for step = 1, 60 do
    g_time = g_time + 1000
    host.mask = 0
    host:adsUpdate(1000)
    if host.mask ~= 0 then
        for _, peer in ipairs(peers) do
            retryBits = retryBits + deliver(peer, host.mask)
            retries = retries + 1
        end
        assert(F.transfer(host, lateConn, late, host.mask).bits == 8, "late join repeated a pre-join change")
        if not restoredAt and peers[3].spec.nextWorkOrderId == 42 then restoredAt = step end
    end
end
F.report("Scheduled retries / 3 original clients / 60s", retryBits, retries)
assert(peers[2].spec.nextWorkOrderId == 42, "no recovery after one dropped update")
assert(restoredAt, "no recovery after two dropped updates in 60s")
print(("Client recovered after two losses at %d s"):format(restoredAt))
assert(retries <= 9 and retryBits <= 9 * 110 * 8, "retry budget exceeded")
spec.nextWorkOrderId = 43
host.mask = 0
host:adsUpdate(250)
assert(host.mask ~= 0)
for _, peer in ipairs(peers) do
    deliver(peer, host.mask)
    assert(peer.spec.nextWorkOrderId == 43, "new change lost after retries")
end

dofile("scripts/core/ADS_ImplementSpecialization.lua")
ADS_Audio = {TURN_IN_SOIL_CREAK = 1, HARD_SURFACE_SCRAPE = 2}
local function drill(server, shared)
    local s = {
        implementCapabilities = {seeding = {}}, dirtyFlag = 1, adsDirtyFlag_consumables = 2,
        adsDirtyFlag_components = 4, adsDirtyFlag_effects = 8, adsDirtyFlag_operationSound = 16,
        adsDirtyFlag_maintenance = shared and 16 or 32, consumables = {}, activeBreakdowns = {},
        maintenanceLog = {}, components = {}
    }
    local implement = setmetatable({
        isServer = server, uniqueId = "drill", spec_AdvancedDamageSystemImplement = s,
        getOperatingTime = function() return 0 end, raiseDirtyFlags = function() end
    }, {__index = AdvancedDamageSystemImplement})
    ADS_Maintenance.initializeState(implement)
    return implement, s
end

local function sound(shared)
    local source, state = drill(true, shared)
    local target, received = drill(false, shared)
    local conn = F.connection()
    state.lastInspectionSnapshot = snapshot
    F.transfer(source, conn, target)
    state.operationSoundLevel = 2
    local s = F.transfer(source, conn, target, state.adsDirtyFlag_operationSound)
    assert(received.operationSoundLevel == 2 and received.lastInspectionSnapshot == snapshot)
    F.report(shared and "Seeder sound / shared flag" or "Seeder sound / separate flag", s.bits, 1)
    return s.bits
end
local separate, shared = sound(false), sound(true)
assert(separate <= 16 and shared <= 46500 * 8)
F.target(shared <= separate, "seeder operation sound resent maintenance on a shared bit")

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
-- Drive the real sound setter with a deterministic contact sample.
local contact = 0
local function noop() end
ADS_Factors.updateImplement = function() return {values = {implementTurnInSoil = contact}} end
ADS_Consumables.updateImplementLubricationPoints, ADS_Consumables.updateHeaderFluids = noop, noop
ADS_Consumables.updateImplementFasteners, ADS_Components.update = noop, noop
ADS_Maintenance.processWorkOrder = noop
ADS_VehiclePerformance.syncDisableAiWorkersForImplement = noop
local function drill(server, shared)
    local s = {
        implementCapabilities = {seeding = {}}, dirtyFlag = 1, adsDirtyFlag_consumables = 2,
        adsDirtyFlag_components = 4, adsDirtyFlag_effects = 8, adsDirtyFlag_operationSound = 16,
        adsDirtyFlag_maintenance = shared and 16 or 32, consumables = {}, activeBreakdowns = {},
        maintenanceLog = {}, components = {}
    }
    local implement = setmetatable({
        isServer = server, uniqueId = "drill", spec_AdvancedDamageSystemImplement = s,
        getOperatingTime = function() return 0 end, mask = 0,
        raiseDirtyFlags = function(self, flag)
            if bitAND(self.mask, flag) == 0 then self.mask = self.mask + flag end
        end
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
    contact = 1
    source:adsImplementUpdate(250, false)
    assert(source.mask == state.adsDirtyFlag_operationSound)
    local s = F.transfer(source, conn, target, source.mask)
    assert(received.operationSoundLevel == 15 and received.lastInspectionSnapshot == snapshot)
    F.report(shared and "Seeder sound / shared flag" or "Seeder sound / separate flag", s.bits, 1)
    if shared then
        local bits = 0
        for i = 1, 30 do
            g_time = g_time + 33
            bits = bits + F.transfer(source, conn, target, all).bits
        end
        F.report("Seeder / 30 idle full masks", bits, 30)
        assert(bits == 30 * 6, "foreign updates must write only the six implement presence bits")
    end
    return s.bits
end
local separate, shared = sound(false), sound(true)
assert(separate == 11 and shared == separate, "a sound update also sent unrelated implement data")

-- A genuine service change still needs loss recovery. Its retries must not
-- carry a previous inspection just because the implement shares a flag.
do
    local hostTool, spec = drill(true, true)
    local remote, received = drill(false, true)
    local connection = F.connection()
    spec.lastInspectionSnapshot = snapshot
    ADS_Maintenance.initializeSyncState(hostTool)
    F.transfer(hostTool, connection, remote)
    spec.nextWorkOrderId = 12
    assert(ADS_Maintenance.markDirty(hostTool))
    local lostOrder = F.transfer(hostTool, connection, nil, hostTool.mask)
    F.report("Seeder service / shared flag", lostOrder.bits, 1)
    assert(lostOrder.bits <= 110 * 8 and received.nextWorkOrderId ~= 12)
    local bits, count = 0, 0
    for step = 1, 240 do
        hostTool.mask = 0
        g_time = g_time + 250
        ADS_Utils.raiseDueRepeats(hostTool, spec)
        if hostTool.mask ~= 0 then
            local packet = F.transfer(hostTool, connection, remote, hostTool.mask)
            assert(F.inspectionBytes(packet, spec) == 0)
            bits, count = bits + packet.bits, count + 1
        end
    end
    F.report("Seeder service / retries over 60s", bits, count)
    assert(count <= 3 and bits <= count * 110 * 8)
    assert(received.nextWorkOrderId == 12 and received.lastInspectionSnapshot == snapshot)
end

-- Exhaust every flag. Real changes must still reach each client independently.
local tool, state = drill(true, true)
local first, a = drill(false, true)
local second, b = drill(false, true)
local c1, c2 = F.connection(), F.connection()
for key in pairs(state) do
    if key:match("^adsDirtyFlag_") then state[key] = state.dirtyFlag end
end
state.lastInspectionSnapshot = snapshot
ADS_Maintenance.initializeSyncState(tool)
state.components.harrowDiscs = {resource = 0.9, partType = "OEM"}
F.transfer(tool, c1, first)
F.transfer(tool, c2, second)
local function both()
    assert(tool.mask == 1)
    local sent = F.transfer(tool, c1, first, tool.mask)
    assert(F.transfer(tool, c1, first, all).bits == 6, "unscheduled duplicate")
    assert(F.transfer(tool, c2, second, tool.mask).bits == sent.bits)
    tool.mask = 0
    return sent
end

state.consumables.implementJointLubrication.level = 0.25
assert(ADS_Consumables.raiseDirty(tool))
assert(both().bits < 1024)
assert(a.consumables.implementJointLubrication.level == 0.25 and b.consumables.implementJointLubrication.level == 0.25)
state.components.harrowDiscs.resource = 0.5
assert(ADS_Components.raiseDirty(tool))
assert(both().bits < 4096)
assert(a.components.harrowDiscs.resource == 0.5 and b.components.harrowDiscs.resource == 0.5)
local effect = "IMPLEMENT_DRAFT_FORCE_MODIFIER"
assert(ADS_VehiclePerformance.setDebugEffect(tool, effect, {value = 0.75}))
assert(both().bits < 1024)
assert(ADS_VehiclePerformance.resolveEffect(first, effect).value == 0.75)
assert(ADS_VehiclePerformance.resolveEffect(second, effect).value == 0.75)
state.nextWorkOrderId = 32
ADS_Maintenance.raiseDirty(tool)
contact = 1
tool:adsImplementUpdate(250, false)
local simultaneous = both()
assert(F.inspectionBytes(simultaneous, state) == 0 and simultaneous.bits <= 110 * 8)
assert(a.nextWorkOrderId == 32 and b.nextWorkOrderId == 32 and a.operationSoundLevel == 15 and b.operationSoundLevel == 15)
state.lastInspectionSnapshot = snapshot .. "2"
assert(ADS_Maintenance.markDirty(tool))
assert(F.inspectionBytes(both(), state) == #state.lastInspectionSnapshot)
assert(a.lastInspectionSnapshot == state.lastInspectionSnapshot and b.lastInspectionSnapshot == state.lastInspectionSnapshot)
state.lastInspectionSnapshot = nil
assert(ADS_Maintenance.markDirty(tool))
both()
assert(a.lastInspectionSnapshot == nil and b.lastInspectionSnapshot == nil)

-- Start with clean join baselines. Lose exclusion and the sound stop twice
-- for one client. A later join must neither inherit nor cancel its retries.
F.transfer(tool, c1, first)
F.transfer(tool, c2, second)
assert(tool:setADSImplementPlayerExcluded(true))
local lost = F.transfer(tool, c1, nil, tool.mask)
assert(lost.bits == 12)
F.transfer(tool, c2, second, tool.mask)
assert(b.isExcludedByPlayer and b.operationSoundLevel == 0)
local newcomer, joinedTool = drill(false, true)
local c3 = F.connection()
F.transfer(tool, c3, newcomer)
assert(joinedTool.isExcludedByPlayer and (joinedTool.operationSoundLevel or 0) == 0)
for _, delay in ipairs({1500, 5000}) do
    tool.mask = 0
    g_time = g_time + delay
    ADS_Utils.raiseDueRepeats(tool, state)
    assert(tool.mask == 1)
    assert(F.transfer(tool, c3, newcomer, tool.mask).bits == 6)
    assert(F.transfer(tool, c2, second, tool.mask).bits == 12)
    assert(a.operationSoundLevel == 15 and not a.isExcludedByPlayer)
    assert(F.transfer(tool, c1, delay == 5000 and first or nil, tool.mask).bits == 12)
end
assert(a.isExcludedByPlayer and a.operationSoundLevel == 0)
assert(tool:setADSImplementPlayerExcluded(false))
assert(both().bits == 7 and not a.isExcludedByPlayer and not b.isExcludedByPlayer)

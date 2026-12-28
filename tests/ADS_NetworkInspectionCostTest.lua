-- Service and inspection share a wake-up bit, but their delivery schedules
-- must remain independent even if a repair keeps changing every second.
local F = dofile("tests/ADS_NetworkCostFixture.lua")
local M = ADS_Maintenance
local host, p = F.tractor(true, 1)
local client, q = F.tractor(false)
local conn = F.connection()
F.populate(p)
ADS_Components.initializeSyncState(host)
F.isolateSimulation(host)
F.transfer(host, conn, client)
assert(q.lastInspectionSnapshot == nil)

F.inspect(host)
assert(host.mask == 1)
local dropped = F.transfer(host, conn, nil, host.mask)
local diagnosticBytes = #p.lastInspectionSnapshot + #p.inspectionKnowledgePayload
assert(F.inspectionBytes(dropped, p) == diagnosticBytes and diagnosticBytes > 0)
F.report("Completed inspection / first delivery", dropped.bits, 1)

local late, joined = F.tractor(false)
local lateConn = F.connection()
F.transfer(host, lateConn, late)
assert(joined.lastInspectionSnapshot == p.lastInspectionSnapshot)
assert(joined.inspectionKnowledgePayload == p.inspectionKnowledgePayload)

local function serviceStep()
    host.mask = 0
    g_time = g_time + 1000
    p.maintenanceTimer = (p.maintenanceTimer or 0) + 1000
    assert(M.markDirty(host, 1000))
    local packet = F.transfer(host, conn, client, host.mask)
    assert(F.inspectionBytes(packet, p) == 0 and q.maintenanceTimer == p.maintenanceTimer)
    local other = F.transfer(host, lateConn, late, host.mask)
    assert(F.inspectionBytes(other, p) == 0 and joined.maintenanceTimer == p.maintenanceTimer)
end

local function retry(target)
    host.mask = 0
    g_time = g_time + 500
    host:adsUpdate(500)
    assert(host.mask == 1, "inspection retry was postponed by the service timer")
    local packet = F.transfer(host, conn, target, host.mask)
    assert(packet.bits == diagnosticBytes * 8 + 10, "inspection retry included unrelated service data")
    assert(F.transfer(host, lateConn, late, host.mask).bits == 8, "retry leaked to a late joiner")
    return packet.bits
end

serviceStep()
local first = retry(nil)
-- Keep the next service repeat beyond the inspection retry due at 6.5 s.
for step = 1, 4 do serviceStep() end
assert(q.lastInspectionSnapshot == nil)
g_time = g_time + 500
local second = retry(client)
F.report("Inspection only / two scheduled retries", first + second, 2)
assert(q.lastInspectionSnapshot == p.lastInspectionSnapshot)
assert(q.inspectionKnowledgePayload == p.inspectionKnowledgePayload and next(q.inspectionKnowledge))
assert(q.maintenanceTimer == p.maintenanceTimer)

-- A partial zone, a snapshot replacement, or a new observation can each
-- change independently. Sending an empty block must explicitly clear data.
local function syncChange()
    assert(M.markDirty(host))
    F.transfer(host, conn, client, host.mask)
    assert(q.pendingZoneInspection == p.pendingZoneInspection)
    assert(q.lastInspectionSnapshot == p.lastInspectionSnapshot)
    assert(q.inspectionKnowledgePayload == p.inspectionKnowledgePayload)
    assert(not M.markDirty(host))
end
p.pendingZoneInspection = "zone/" .. p.lastInspectionSnapshot
syncChange()
p.lastInspectionSnapshot = nil
syncChange()
M.resetLog(host)
syncChange()
assert(next(q.inspectionKnowledge) == nil and q.pendingZoneInspection == "")
ADS_ServicePoints = {
    getInspectionFluidOffset = function(_, id) return id == "motorOil" and {} or nil end,
    getVisualFluidReading = function() return nil, nil, nil, true end
}
assert(M.recordPreShiftInspection(host, "motorOil"))
F.transfer(host, conn, client, host.mask)
assert(M.getRecordedPointSource(client, "motorOil") ~= nil)
M.resetLog(host)
syncChange()
assert(M.getRecordedPointSource(client, "motorOil") == nil, "knowledge-only reset was lost")

F.inspect(host)
F.transfer(host, conn, client, host.mask)
assert(host:setADSPlayerExcluded(true, true))
local excluded, state = F.tractor(false)
local excludedConn = F.connection()
F.transfer(host, excludedConn, excluded)
assert(state.lastInspectionSnapshot == nil)
assert(host:setADSPlayerExcluded(false, true))
for connection, recipient in pairs({[conn] = client, [excludedConn] = excluded}) do
    local packet = F.transfer(host, connection, recipient, host.mask)
    assert(F.inspectionBytes(packet, p) == #p.lastInspectionSnapshot + #p.inspectionKnowledgePayload)
    assert(recipient.spec_AdvancedDamageSystem.lastInspectionSnapshot == p.lastInspectionSnapshot)
end

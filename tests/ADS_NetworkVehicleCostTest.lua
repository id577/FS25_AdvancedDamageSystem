-- Per-connection cost of the real vehicle streams, including their presence bits.
local F = dofile("tests/ADS_NetworkCostFixture.lua")
local M, C = ADS_Maintenance, ADS_Components
local v, p = F.tractor(true)
local client, q = F.tractor(false)
local conn = F.connection()
F.populate(p)
C.initializeSyncState(v)
F.inspect(v)
local initial = F.transfer(v, conn, client)
assert(q.components.starterMotor.resource == 0.9 and #q.maintenanceLog == 1)
assert(q.lastInspectionSnapshot == p.lastInspectionSnapshot and #q.lastInspectionSnapshot > 0)
assert(q.inspectionKnowledgePayload == p.inspectionKnowledgePayload and #q.inspectionKnowledgePayload > 0)
assert(initial.bits < 56000 * 8, "one inspected tractor exceeds the join budget")
F.report("Inspected tractor join, 1 record", initial.bits, 1)

-- Each budget includes the flags of all seven groups. Check an actual change
-- on the receiving side so a missing group cannot look like a cost saving.
local function send(group, module, budget)
    v.mask = 0
    module.raiseDirty(v)
    assert(v.mask == p["adsDirtyFlag_" .. group], group)
    local s = F.transfer(v, conn, client, v.mask)
    F.report("Tractor / " .. group, s.bits, 1)
    assert(s.bits <= budget * 8, group .. " update over budget")
    return s.bits
end

p.realOperatingTime = 3700000
send("vehicleState", ADS_VehicleState, 30)
assert(q.realOperatingTime == p.realOperatingTime)
p.rawEngineTemperature = 88
send("thermal", ADS_Thermal, 21)
assert(q.rawEngineTemperature == 88)
p.systemVoltageV = 11.5
send("electrical", ADS_Electrical, 20)
assert(q.systemVoltageV == 11.5)
p.radiatorClogging = 0.25
send("consumables", ADS_Consumables, 225)
assert(q.radiatorClogging == 0.25)
p.components.starterMotor.resource = 0.89
send("components", C, 4600)
assert(q.components.starterMotor.resource == 0.89)
p.activeBreakdowns.OVERHEAT_PROTECTION = {breakdownProgress = 0.5}
send("breakdowns", ADS_VehiclePerformance, 48)
assert(q.activeBreakdowns.OVERHEAT_PROTECTION.breakdownProgress == 0.5)
p.nextWorkOrderId = 3
local maintenance = send("maintenance", M, 37500)
assert(q.nextWorkOrderId == 3)

-- A long detailed inspection history belongs in the join, never in progress.
for i = 2, 100 do
    local entry = ADS_Utils.shallowCopy(p.maintenanceLog[1])
    entry.id, entry.workOrderId = i, i
    p.maintenanceLog[i] = entry
end
p.nextWorkOrderId = 101
local long = F.transfer(v, conn, client)
F.report("Inspected tractor join, 100 records", long.bits, 1)
assert(#q.maintenanceLog == 100 and q.maintenanceLog[100].id == 100)
assert(long.bits < 1500000 * 8, "history join over budget")
p.nextWorkOrderId = 102
assert(send("maintenance", M, 37500) <= maintenance + 32, "update cost grew with history")
assert(q.nextWorkOrderId == 102 and #q.maintenanceLog == 100)

local function progress(interval)
    p.maintenanceTimer, p.pendingProgressElapsedTime = 50000, 0
    p.workOrder = {id = 101, workshopType = AdvancedDamageSystem.WORKSHOP.DEALER, procedures = {{
        id = 1, type = M.PROCEDURE_TYPES.REPAIR_COMPONENT, targetId = "starterMotor",
        duration = 50000, remainingTime = 50000, price = 125
    }}}
    M.initializeSyncState(v)
    F.transfer(v, conn, client)
    local bits, changes, diagnosticBytes = 0, 0, 0
    for step = 1, 40 do
        g_time = g_time + 250
        p.maintenanceTimer, p.pendingProgressElapsedTime = 50000 - step * 250, step * 250
        p.workOrder.procedures[1].remainingTime = p.maintenanceTimer
        v.mask = 0
        M.markDirty(v, interval)
        -- Other specializations can also trigger a write between progress ticks.
        local s = F.transfer(v, conn, client, v.mask + 128)
        bits = bits + s.bits
        if v.mask ~= 0 then
            changes = changes + 1
            assert(q.maintenanceTimer == p.maintenanceTimer)
        end
        diagnosticBytes = diagnosticBytes + F.inspectionBytes(s, p)
    end
    assert(changes == 10000 / interval and q.maintenanceTimer == 40000)
    assert(q.workOrder.procedures[1].remainingTime == 40000)
    assert(q.lastInspectionSnapshot == p.lastInspectionSnapshot and #q.maintenanceLog == 100)
    F.report(("10s progress / %d ms / %d changes"):format(interval, changes), bits, 40)
    -- At 5 s cadence one scheduled retry fits between the two changes.
    local budgetedUpdates = changes + (interval == 5000 and 1 or 0)
    assert(bits <= (budgetedUpdates * 38000 + 40) * 8, "progress traffic over budget")
    F.target(diagnosticBytes == 0, ("%d ms progress resent %d B of unchanged diagnostics"):format(interval, diagnosticBytes))
end
progress(1000)
progress(5000)

-- A re-enabled vehicle needs the full log. Two subsequent inspections with
-- identical findings still represent separate visits, each sent only once.
client.getIsSynchronized = function() return true end
NetworkUtil.readNodeObject = function(s)
    assert(streamReadNode(s) == v)
    return client
end
local sent = 0
g_server = {broadcastEvent = function(_, event, _, excluded, scope)
    assert(excluded == nil and scope == v)
    local s = F.stream()
    event:writeStream(s, conn)
    assert(s.ids == 1)
    sent = sent + 1
    if sent == 1 then
        assert(s.bits == 1, "disabling ADS sent history")
    elseif sent == 2 then
        F.report("Re-enable / 100 records / +1 node ID", s.bits, 1)
        assert(s.bits < long.bits)
    else
        F.report("New inspection / +1 node ID", s.bits, 1)
        assert(s.bits < 14000 * 8, "one visit sent more than one log record")
    end
    event.emptyNew():readStream(s, F.server)
    assert(s.index == #s)
end}
ADS_VehicleExclusionEvent.sendToClients(v, true)
assert(client:getIsADSExcluded())
q.maintenanceLog = {}
ADS_VehicleExclusionEvent.sendToClients(v, false)
assert(not client:getIsADSExcluded() and #q.maintenanceLog == 100)
for i = 101, 102 do
    local entry = ADS_Utils.shallowCopy(p.maintenanceLog[1])
    entry.id, entry.workOrderId = i, i
    ADS_LogEntrySyncEvent.sendToClients(v, entry)
    assert(#q.maintenanceLog == i and q.lastLogEntry.id == i)
end
assert(sent == 4)

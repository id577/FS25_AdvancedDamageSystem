-- Synthetic dedicated host, all vehicles in scope for every connection.
-- This measures writes made under the specified schedule, not FS25 bandwidth.
local F = dofile("tests/ADS_NetworkCostFixture.lua")
local M = ADS_Maintenance
local modules = {ADS_VehicleState, ADS_Thermal, ADS_Electrical, ADS_Consumables,
    ADS_Components, ADS_VehiclePerformance, M}
local connections, fleet, receivers = {}, {}, {}
for i = 1, 8 do connections[i] = F.connection() end
local function controlled(v) return v.player end
local function helper(v) return v.helper end
local function running(v) return v.running end
local template, data = F.tractor(true)
F.populate(data)
F.inspect(template)
F.transfer(template, F.connection()) -- build the cached inspection payload
assert(#data.inspectionKnowledgePayload > 0)

-- Model an inspected fleet with one detailed log entry per machine. Share
-- read-only inspection data, keep each vehicle's mutable component map private.
local joinBits = 0
for i = 1, 300 do
    local v, s = F.tractor(true)
    fleet[i] = v
    v.uniqueId = ("fleet%03d"):format(i)
    v.player, v.helper, v.running = i <= 8, i >= 11 and i <= 30, i <= 30
    v.getIsControlled, v.getIsAIActive, v.getIsMotorStarted = controlled, helper, running
    s.realOperatingTime = v.clock
    if v.running then s.dynamicMotorLoad, s.rawEngineTemperature = 0.6, 85 end
    F.populate(s)
    s.lastInspectionSnapshot, s.inspectionKnowledgePayload = data.lastInspectionSnapshot, data.inspectionKnowledgePayload
    s.maintenanceLog, s.nextWorkOrderId = data.maintenanceLog, data.nextWorkOrderId
    for _, module in ipairs(modules) do module.initializeSyncState(v) end
    F.isolateSimulation(v)
    if i == 1 or i == 11 or i == 300 then receivers[i] = F.tractor(false) end
    for j, conn in ipairs(connections) do
        local stream = F.transfer(v, conn, j == 1 and receivers[i] or nil)
        assert(stream.bits <= 56000 * 8 and stream.bits > 0)
        joinBits = joinBits + stream.bits
    end
end
F.report("300 inspected tractors / 8 joins", joinBits, #connections * #fleet)
for i, client in pairs(receivers) do
    local q = client.spec_AdvancedDamageSystem
    assert(q.serverUniqueId == fleet[i].uniqueId and #q.maintenanceLog == 1)
end

local function flush(i, totals)
    local v = fleet[i]
    if v.mask ~= 0 then
        for j, conn in ipairs(connections) do
            local s = F.transfer(v, conn, j == 1 and receivers[i] or nil, v.mask)
            totals.bits, totals.writes = totals.bits + s.bits, totals.writes + 1
            totals.diagnostics = totals.diagnostics + F.inspectionBytes(s, v.spec_AdvancedDamageSystem)
        end
    end
    totals.raises = totals.raises + v.raises
    v.mask, v.raises = 0, 0
end
local function counters() return {bits = 0, writes = 0, raises = 0, diagnostics = 0} end
local players, helpers, engines, parked = counters(), counters(), counters(), counters()
local inactive = {inactive = true}
for step = 1, 80 do
    g_time = g_time + 250
    for i, v in ipairs(fleet) do
        if v.running then
            local s = v.spec_AdvancedDamageSystem
            v.clock = v.clock + 250
            s.realOperatingTime = v.clock
            s.rawEngineTemperature = 85 + math.sin(step / 32 + i) * 1.3
            s.dynamicMotorLoad = 0.6 + math.sin(step / 4 + i) * 0.18
            s.components.starterMotor.resource = s.components.starterMotor.resource - 0.000001
            v:adsUpdate(250)
            flush(i, v.player and players or v.helper and helpers or engines)
        elseif step % 8 == 0 then
            v:adsUpdate(2000, inactive)
            flush(i, parked)
        end
    end
end
local function report(label, totals)
    F.report(("%s / %d raises"):format(label, totals.raises), totals.bits, totals.writes)
end
report("20s / 8 players", players)
report("20s / 20 helpers", helpers)
report("20s / 2 other running", engines)
report("20s / 270 parked", parked)
assert(parked.raises == 0 and parked.bits == 0, "unchanged parked vehicles raised updates")
assert(players.bits > 0 and helpers.bits > 0 and engines.bits > 0)
-- Allow ~10% headroom above the measured 20-second workload per cohort.
assert(players.bits <= 146000 * 8 and helpers.bits <= 103000 * 8 and engines.bits <= 9400 * 8,
    "active fleet exceeded the payload budget")
print(("Active fleet / mean per connection / %.3f B/s"):format(
    (players.bits + helpers.bits + engines.bits) / 8 / #connections / 20))
for _, i in ipairs({1, 11}) do
    local q = receivers[i].spec_AdvancedDamageSystem
    assert(q.realOperatingTime >= 3615000 and q.rawEngineTemperature ~= 85, "active client state did not advance")
end

-- Force a single global change and measure its fan-out independently of
-- previous active traffic. Fresh snapshots reset per-connection baselines.
ADS_Main = {vehicles = fleet}
local multiplier = ADS_Config.MAINTENANCE.DEFAULT_INTERVAL / ADS_Config.getConsumablesWearIntervalHours()
for i, v in ipairs(fleet) do
    local s = v.spec_AdvancedDamageSystem
    s.serviceIntervalWearMultiplier = multiplier * 2
    for _, module in ipairs(modules) do module.initializeSyncState(v) end
    for j, conn in ipairs(connections) do F.transfer(v, conn, j == 1 and receivers[i] or nil) end
    v.mask, v.raises = 0, 0
end
local previous = receivers[1].spec_AdvancedDamageSystem.serviceIntervalHours
local changes, repeats = counters(), counters()
assert(M.rescaleServiceIntervals() == #fleet)
for i, v in ipairs(fleet) do
    assert(v.mask == v.spec_AdvancedDamageSystem.adsDirtyFlag_maintenance)
    flush(i, changes)
    if receivers[i] then
        assert(receivers[i].spec_AdvancedDamageSystem.serviceIntervalHours == v.spec_AdvancedDamageSystem.serviceIntervalHours)
    end
end
assert(M.rescaleServiceIntervals() == 0)
assert(receivers[1].spec_AdvancedDamageSystem.serviceIntervalHours ~= previous)
for step = 1, 2 do
    g_time = g_time + 2000
    for i, v in ipairs(fleet) do
        v:adsUpdate(2000, inactive)
        flush(i, repeats)
    end
end
report("Service interval / fleet", changes)
report("Next 4s / unchanged", repeats)
assert(changes.raises == #fleet and changes.writes == #fleet * #connections)
assert(changes.bits <= changes.writes * 110 * 8, "service interval update over budget")
assert(changes.diagnostics == 0 and repeats.diagnostics == 0, "interval update or retry resent diagnostics")
-- One scheduled retry fits the first four seconds. Do not equate one raise
-- per connection with a separate broadcast to the entire fleet.
assert(repeats.writes <= changes.writes and repeats.bits <= changes.bits, "first retry multiplied the payload")

-- Follow a single parked machine through the long tail without extrapolating
-- its cost to vehicles that might leave scope, change again or disconnect.
local tail = counters()
for step = 3, 1800 do
    g_time = g_time + 2000
    fleet[300]:adsUpdate(2000, inactive)
    flush(300, tail)
end
report("One parked tractor / 4s to 1h / 8 clients", tail)
assert(tail.writes <= 15 * #connections and tail.bits <= tail.writes * 110 * 8 and tail.diagnostics == 0,
    "long-term retry cost exceeded the backoff budget")

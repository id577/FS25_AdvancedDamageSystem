-- Initial and incremental vehicle streams share the transport with other
-- specializations. Each read must stop at the following marker.
-- Re-enabling a vehicle restores the history and pedal limit omitted on join.
local function noop() end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
source, addModEventListener, addConsoleCommand = dofile, noop, noop
g_currentModDirectory, g_currentModName, g_time = "", "ADS", 0
g_modsDirectory, g_baseDirectory = "C:/Mods/", "C:/Game/"
g_currentMission = {
    environment = {currentDay = 1, dayTime = 1, currentMonotonicDay = 1, daysPerPeriod = 1},
    getIsServer = function() return true end
}
g_modIsLoaded = {FS25_UsedEquipmentYards = true}
FS25_UsedEquipmentYards = {UsedEquipmentYards = {findItemForVehicle = function(v) return v.listing end}}
g_brandManager = {getBrandByIndex = function() return {name = "LIZARD"} end}
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3}
FillType = {ELECTRICCHARGE = 1, DIESEL = 2}
Event, Class, InitEventClass = {}, function(t) return {__index = t} end, noop
Logging = {warning = noop}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
dofile("scripts/events/ADS_VehicleExclusionEvent.lua")
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
dofile("scripts/events/ADS_AcceleratorPedalLimitEvent.lua")
dofile("scripts/input/ADS_ThrottleControl.lua")
dofile("scripts/events/ADS_UEYItemSyncEvent.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
ADS_UsedVehicles.installCompatibilityAliases()
local A = AdvancedDamageSystem

local function vehicle(server, fuel, name, savegame)
    local flag = 0.5
    local v = setmetatable({
        isServer = server, isClient = not server, uniqueId = server and "server" or "local",
        type = {name = "tractor"}, configFileName = "sample.xml",
        spec_AdvancedDamageSystem = {}, spec_motorized = {consumers = {{fillType = fuel}}},
        getNextDirtyFlag = function() flag = flag * 2 return flag end, raiseDirtyFlags = noop,
        getOperatingTime = function() return 3600000 end, setOperatingTime = noop,
        getTotalMass = function() return 6 end, getName = function() return "Loader" end,
        getBrand = function() return 1 end, getPrice = function() return 50000 end,
        getFullName = function() return name or "Loader" end,
        getIsMotorStarted = function() return false end, isUnderRoof = function() return false end,
        reconcileEffectLifecycle = noop
    }, {__index = A})
    v:onLoad(savegame)
    v:onPostLoad(savegame)
    return v, v.spec_AdvancedDamageSystem
end

local toClient = {getIsServer = function() return false end}
local fromServer = {getIsServer = function() return true end}
function bitAND(mask, flag) return mask % (2 * flag) >= flag and flag or 0 end
for _, kind in ipairs({"Bool", "String", "Float32", "UIntN", "UInt8", "UInt16", "Int32"}) do
    _G["streamWrite" .. kind] = function(stream, value, bits)
        stream[#stream + 1] = {kind, value, bits}
        return value
    end
    _G["streamRead" .. kind] = function(stream, bits)
        stream.index = stream.index + 1
        local token = assert(stream[stream.index], "read past the end")
        assert(token[1] == kind and token[3] == bits, "unexpected field " .. stream.index)
        return token[2]
    end
end

local function transfer(server, client, mask)
    local stream = {index = 0}
    if mask == nil then
        server:onWriteStream(stream, toClient)
    else
        -- Raise the requested groups as their modules do.
        local spec = server.spec_AdvancedDamageSystem
        for _, group in ipairs({"vehicleState", "thermal", "electrical", "consumables", "components", "breakdowns", "maintenance"}) do
            if bitAND(mask, spec["adsDirtyFlag_" .. group]) ~= 0 then
                local key = "adsSyncRevision_" .. group
                spec[key] = (spec[key] or 0) + 1
            end
        end
        server:onWriteUpdateStream(stream, toClient, mask)
    end
    local count = #stream
    streamWriteString(stream, "next specialization")
    if mask == nil then
        client:onReadStream(stream, fromServer)
    else
        client:onReadUpdateStream(stream, 0, fromServer)
    end
    assert(streamReadString(stream) == "next specialization" and stream.index == #stream)
    return count
end

-- Join while manually excluded. The initial packet has only the header, and
-- normal dirty groups carry neither old receipts nor the driver's pedal limit.
do
    local host, hs = vehicle(true, FillType.DIESEL)
    local guest, gs = vehicle(false, FillType.DIESEL)
    local early, es = vehicle(false, FillType.DIESEL)
    early.getIsSynchronized = function() return true end
    guest.getIsSynchronized = function() return true end
    local events, refreshes, encoded = {}, 0, 0
    local serialize = ADS_Utils.serializeMaintenanceLogEntry
    ADS_Utils.serializeMaintenanceLogEntry = function(entry)
        encoded = encoded + 1
        return serialize(entry)
    end
    Event.new = function(mt) return setmetatable({}, mt) end
    g_server = {broadcastEvent = function(_, event, _, _, target)
        assert(target == host)
        events[#events + 1] = event
    end}
    local recipient
    NetworkUtil = {
        writeNodeObject = function(s, v) assert(v == host); streamWriteUInt16(s, 42) end,
        readNodeObject = function(s) assert(streamReadUInt16(s) == 42); return recipient end
    }
    local function deliver(event, target, sender)
        recipient = target
        local stream = {index = 0}
        event:writeStream(stream, toClient)
        local count = #stream
        streamWriteString(stream, "next event")
        ADS_VehicleExclusionEvent.emptyNew():readStream(stream, sender or fromServer)
        assert(streamReadString(stream) == "next event" and stream.index == #stream)
        return count
    end
    hs.maintenanceLog = {{id = 1}, {id = 2}, {id = 3, price = 125, isManualService = true}}
    hs.acceleratorPedalLimit = 0.4
    transfer(host, early)
    assert(#es.maintenanceLog == 3 and es.lastLogEntry == es.maintenanceLog[3])
    encoded = 0
    assert(host:setADSPlayerExcluded(true) and #events == 1)
    assert(deliver(events[1], early) == 2, "exclusion sends only the vehicle and flag")
    assert(transfer(host, guest) == 4 and guest:getIsADSExcluded())
    assert(#gs.maintenanceLog == 0 and gs.acceleratorPedalLimit == 1 and encoded == 0)
    ADS_MaintenanceLogDialog = {INSTANCE = {vehicle = guest, isDialogOpen = true,
        updateScreen = function() refreshes = refreshes + 1 end}}
    assert(host:setADSPlayerExcluded(false) and #events == 2)
    assert(not host:setADSPlayerExcluded(false) and #events == 2, "unchanged switch sends nothing")
    -- A later receipt and throttle change have their own events.
    hs.maintenanceLog[4], hs.acceleratorPedalLimit = {id = 4, price = 12}, 0.65
    deliver(events[2], nil)
    deliver(events[2], guest, toClient)
    assert(guest:getIsADSExcluded() and #gs.maintenanceLog == 0 and refreshes == 0)
    transfer(host, guest, 127)
    assert(guest:getIsADSExcluded(), "updates may arrive before the switch")
    deliver(events[2], guest)
    assert(not guest:getIsADSExcluded() and #gs.maintenanceLog == 3 and gs.acceleratorPedalLimit == 0.4,
        "late joiner recovers the original history and limit")
    assert(gs.lastLogEntry == gs.maintenanceLog[3] and gs.lastLogEntry.price == 125 and refreshes == 1)
    assert(#events == 2, "applying a snapshot does not echo it")
    assert(transfer(host, guest, 0) == 8, "idle streams have no extra fields")
    deliver(events[2], early)
    transfer(host, early, 127)
    assert(#es.maintenanceLog == 3 and es.acceleratorPedalLimit == 0.4 and encoded == 3,
        "one frozen snapshot across recipients, no duplicate receipts")
    ADS_LogEntrySyncEvent.new(guest, serialize(hs.maintenanceLog[4])):run(fromServer)
    ADS_AcceleratorPedalLimitEvent.new(guest, hs.acceleratorPedalLimit):run(fromServer)
    deliver(events[2], guest)
    assert(#gs.maintenanceLog == 4 and gs.lastLogEntry.id == 4 and gs.acceleratorPedalLimit == 0.65,
        "a repeated switch cannot undo later events")

    assert(host:setADSPlayerExcluded(true))
    deliver(events[3], guest)
    hs.maintenanceLog, hs.acceleratorPedalLimit = {}, 0
    assert(host:setADSPlayerExcluded(false))
    deliver(events[4], guest)
    assert(#gs.maintenanceLog == 0 and gs.lastLogEntry == nil and gs.acceleratorPedalLimit == 0)
    assert(#events == 4 and refreshes == 3, "one dialog refresh per accepted history change")
    ADS_Utils.serializeMaintenanceLogEntry = serialize
    ADS_MaintenanceLogDialog, NetworkUtil, g_server = nil, nil, nil
end

-- The oil reader runs before the component and breakdown readers. A joining
-- client must see pump wear even when there are no breakdowns to invalidate effects.
do
    local host, sourceSpec = vehicle(true, FillType.DIESEL)
    local client, received = vehicle(false, FillType.DIESEL)
    local perf = ADS_VehiclePerformance
    client.getMotorRpmReal = function() return 0 end
    client.getActiveBreakdowns = perf.getActiveBreakdowns
    client.recalculateAndApplyIndicators = perf.recalculateAndApplyIndicators
    client.reconcileEffectLifecycle = perf.reconcileEffectLifecycle
    sourceSpec.components.engineOilPump = {resource = 0.1, partType = "OEM"}
    sourceSpec.consumables.motorOil.level, sourceSpec.consumables.motorOil.quality = 0.6, 0.91
    local fluids, parts, faults = sourceSpec.adsDirtyFlag_consumables,
        sourceSpec.adsDirtyFlag_components, sourceSpec.adsDirtyFlag_breakdowns
    local calls, calculate = 0, ADS_Consumables.calculateOilLubrication
    ADS_Consumables.calculateOilLubrication = function(v, key, ...)
        if v == client and key == "motorOil" then calls = calls + 1 end
        return calculate(v, key, ...)
    end
    local function sync(mask, expectedCalls)
        g_time = g_time + 1
        perf.invalidateResolvedEffects(host)
        ADS_Consumables.refreshDerivedOilState(host)
        calls = 0
        transfer(host, client, mask)
        assert(calls == expectedCalls, "unexpected oil calculations for mask " .. tostring(mask))
        assert(received.engineLubricationLevel == sourceSpec.engineLubricationLevel,
            "client lubrication differs from the server for mask " .. tostring(mask))
    end
    sync(nil, 2)
    assert(received.activeIndicators.oil ~= nil, "joining sees the low oil level")
    local worn = received.engineLubricationLevel
    assert(worn < calculate(client, "motorOil", received.consumables.motorOil, 0))
    sourceSpec.consumables.motorOil.level = 0.9
    sync(fluids, 1)
    assert(received.activeIndicators.oil == nil, "a refill clears the lamp without a breakdown packet")
    assert(received.engineLubricationLevel > worn)
    sync(fluids + sourceSpec.adsDirtyFlag_maintenance, 1)
    sync(sourceSpec.adsDirtyFlag_maintenance, 0)
    sourceSpec.components.engineOilPump.resource = 0.2
    sync(fluids + parts, 2)
    sourceSpec.activeBreakdowns.ENGINE_OIL_PUMP_FAILURE = {
        componentId = "engineOilPump", breakdownProgress = 0.5, isVisible = true
    }
    sync(fluids + faults, 2)
    assert(received.activeIndicators.engine == nil, "a pump fault has no independent engine warning")
    assert(ADS_Consumables.getEngineOilModifiers(client) == 0.6625, "replica uses the failed pump delivery")
    sourceSpec.activeBreakdowns = {}
    sourceSpec.components.engineOilPump.resource = 1
    sync(parts + faults, 1)
    assert(ADS_Consumables.getEngineOilModifiers(client) == 1, "repair restores delivery on the replica")
    ADS_Consumables.calculateOilLubrication = calculate
end

local diesel, ds = vehicle(true, FillType.DIESEL)
local remote, rs = vehicle(false, FillType.DIESEL)
ds.UEYItem = true
ds.rawEngineTemperature = 55
assert(transfer(diesel, remote) > 4)
assert(rs.serverUniqueId == "server" and rs.UEYItem and not remote:getIsADSExcluded())
assert(rs.rawEngineTemperature == 55)
assert(transfer(diesel, remote, 0) == 8)
transfer(diesel, remote, 127)

-- A manual exclusion event and a vehicle update may arrive in either order.
rs.isExcludedByPlayer = true
A.refreshVehicleExclusionCapabilities(remote)
ds.rawEngineTemperature = 70
transfer(diesel, remote, ds.adsDirtyFlag_thermal)
assert(rs.rawEngineTemperature == 70 and remote:getIsADSExcluded())
ds.isExcludedByPlayer, rs.isExcludedByPlayer = true, false
A.refreshVehicleExclusionCapabilities(diesel)
A.refreshVehicleExclusionCapabilities(remote)
assert(transfer(diesel, remote, 127) == 1 and not remote:getIsADSExcluded())
assert(transfer(diesel, remote) == 4 and remote:getIsADSExcluded() and rs.UEYItem)
assert(not A.getIsExclusionLockedByDefault(remote))
local reverse = {index = 0}
remote:onWriteUpdateStream(reverse, fromServer, 127)
diesel:onReadUpdateStream(reverse, 0, toClient)
assert(#reverse == 0 and reverse.index == 0)

-- The translated name and the listing may disagree until the host's data arrives.
local bikeName = "Lizard Old Bike"
local bike, bs = vehicle(false, FillType.DIESEL, bikeName)
assert(bs.adsLoadDeferred and bike:getIsADSExcluded())
ds.isExcludedByPlayer = false
A.refreshVehicleExclusionCapabilities(diesel)
transfer(diesel, bike)
assert(not bs.adsLoadDeferred and not bike:getIsADSExcluded() and bs.UEYItem)
local named = vehicle(true, FillType.DIESEL, bikeName)
assert(transfer(named, remote) == 4 and remote:getIsADSExcluded())
assert(A.getIsExclusionLockedByDefault(remote) and not rs.isExcludedByPlayer)
ADS_UEYItemSyncEvent.run({vehicle = remote, age = 6}, fromServer)
assert(rs.UEYItem and not remote:getIsADSExcluded() and remote.age == 6)

-- A freshly spawned listing may deliver its first dirty state before its event.
local unlisted, us = vehicle(false, FillType.DIESEL, bikeName)
assert(transfer(named, unlisted) == 4 and unlisted:getIsADSExcluded())
transfer(diesel, unlisted, 127)
assert(us.rawEngineTemperature == 70 and not us.adsLoadDeferred)
ADS_UEYItemSyncEvent.run({vehicle = unlisted, age = 6}, fromServer)
assert(us.rawEngineTemperature == 70 and us.UEYItem and not unlisted:getIsADSExcluded())

-- A legacy purchase may still have UEYItem and ADS state in XML.
-- The locker survives independently. No simulation or appraisal may resume.
g_server = {}
local key = "vehicle.AdvancedDamageSystem"
local slot = key .. ".toolBox.item(0)"
local values = {
    [key .. "#UEYItem"] = true, [key .. "#acceleratorPedalLimit"] = 0.3,
    [slot .. "#slot"] = 1, [slot .. "#uniqueId"] = "case"
}
local xml = {
    hasProperty = function(_, k) return k == key or k == slot end,
    getValue = function(_, k, fallback) return values[k] or fallback end,
    setValue = function(_, k, value) values[k] = value end
}
local ev, es = vehicle(true, FillType.ELECTRICCHARGE, nil, {xmlFile = xml, key = "vehicle"})
local guest, gs = vehicle(false, FillType.ELECTRICCHARGE)
assert(ev:getIsADSExcluded() and not es.UEYItem and not es.adsLoadDeferred and es.acceleratorPedalLimit == 1)
assert(A.getIsExclusionLockedByDefault(ev))
assert(transfer(ev, guest) == 4 and guest:getIsADSExcluded())
ADS_UEYItemSyncEvent.run({vehicle = guest, age = 6}, fromServer)
assert(not gs.UEYItem and guest.age == nil and guest:getIsADSExcluded())
guest:onRegisterActionEvents(true, true)
guest:onUpdate(100)
guest:onPostUpdate(100)
local function native(v, ...)
    assert(v == ev)
    return ...
end
assert(ADS_VehiclePerformance.startMotor(ev, native, true) == true)
local axis, side, brake, dt = ADS_VehiclePerformance.updateVehiclePhysics(ev, native, 0, 0.5, false, 25)
assert(axis == 0 and side == 0.5 and brake == false and dt == 25)
local controls = {ADS_VehiclePerformance.controlVehicleOverwrite(ev, native, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10)}
for i = 1, 10 do assert(controls[i] == i) end
ev.listing = {price = 60000, minPrice = 54000, age = 10}
for _, origin in ipairs({false, true}) do
    es.UEYItem = origin
    assert(not ADS_UsedVehicles.initializeUEYItem(ev, ev.listing))
    assert(ev:getIsADSExcluded() and ev.listing.price == 60000)
    assert(not ev:setADSPlayerExcluded(true) and not ev:setADSPlayerExcluded(false))
    assert(not ADS_VehicleExclusionRequestEvent.canSetExcluded(ev, true))
    assert(transfer(ev, guest) == 4 and transfer(ev, guest, 127) == 1)
    assert(gs.UEYItem == origin and guest:getIsADSExcluded())
end
ev.listing = nil
A.refreshVehicleExclusionCapabilities(ev)
assert(transfer(ev, guest) == 4 and guest:getIsADSExcluded())
assert(A.getIsExclusionLockedByDefault(guest))
values = {}
ev:saveToXMLFile(xml, key)
assert(values[slot .. "#uniqueId"] == "case" and values[key .. "#UEYItem"] == nil)
assert(values[key .. "#componentsState"] == nil and values[key .. "#acceleratorPedalLimit"] == nil)
print("Vehicle exclusion and stream alignment passed")

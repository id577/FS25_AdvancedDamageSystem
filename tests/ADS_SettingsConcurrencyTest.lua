-- Independent Lua 5.1 environments stand in for the host and two admins.
-- Only the serialized events carry settings between them.
local function noop() end
local function write(kind)
    return function(stream, value)
        stream[#stream + 1] = {kind, value}
        stream.bits = stream.bits + (kind == "bool" and 1 or 32)
        return value
    end
end
local function read(kind)
    return function(stream)
        stream.cursor = stream.cursor + 1
        local token = assert(stream[stream.cursor], "read past end of settings")
        assert(token[1] == kind, "wrong setting type at " .. stream.cursor)
        return token[2]
    end
end

local function machine(server)
    local e = setmetatable({saves = 0, broadcasts = 0, sends = 0, rescales = 0, flushes = 0}, {__index = _G})
    e._G = e
    e.math = setmetatable({clamp = function(n, lo, hi) return math.max(lo, math.min(hi, n)) end}, {__index = math})
    e.Class = function(t) return {__index = t} end
    e.Event, e.InitEventClass = {new = function(mt) return setmetatable({}, mt) end}, noop
    e.streamWriteBool, e.streamWriteFloat32 = write("bool"), write("float")
    e.streamReadBool, e.streamReadFloat32 = read("bool"), read("float")
    e.BinaryOptionElement = {STATE_RIGHT = 2}
    e.g_i18n = {getText = function(_, k) return k end}
    e.g_currentMission = {
        isMasterUser = true, missionDynamicInfo = {isMultiplayer = true},
        getIsClient = function() return true end, getIsServer = function() return server end,
        userManager = {
            getUserIdByConnection = function(_, connection) return connection.user end,
            getUserByUserId = function(_, user) return {getIsMasterUser = function() return user > 0 end} end
        }
    }
    for _, file in ipairs({"scripts/ADS_Config.lua", "scripts/ADS_Utils.lua",
        "scripts/events/ADS_SettingsSyncEvent.lua", "gui/pages/ADS_SettingsPage.lua"}) do
        setfenv(assert(loadfile(file)), e)()
    end
    e.sync, e.page = e.ADS_SettingsSyncEvent, e.ADS_SettingsPage
    e.page.steps = {lubricationDryingSpeed = {values = {1, 2, 3}}, batteryCapacity = {values = {0.25}},
        storageDischarge = {values = {0}}}
    e.ADS_Config.saveToXMLFile = function()
        assert(server, "client wrote shared settings")
        e.saves = e.saves + 1
        e.saved = e.sync.captureConfig()
    end
    e.ADS_Main = {vehicles = {{spec_AdvancedDamageSystem = {}, getIsADSExcluded = function() return false end}}}
    e.ADS_Electrical = {
        rescaleBatteryChargeFromSoc = function() e.rescales = e.rescales + 1 end,
        markDirty = noop,
        flushStorageDischarge = function()
            assert(server and e.ADS_Config.ELECTRICAL.STORAGE_DISCHARGE_FACTOR ~= 0)
            e.flushes = e.flushes + 1
        end
    }
    if server then
        e.g_server = {broadcastEvent = function(_, event, _, excluded)
            assert(excluded == nil, "the sender also needs the merged snapshot")
            e.broadcasts = e.broadcasts + 1
            e.snapshot = event
        end}
    else
        e.g_client = {getServerConnection = function() return {sendEvent = function(_, event)
            e.sends = e.sends + 1
            e.request = event
        end} end}
    end
    return e
end

local function transfer(event, class, connection)
    local stream = {cursor = 0, bits = 0}
    event:writeStream(stream, nil)
    class.emptyNew():readStream(stream, connection)
    assert(stream.cursor == #stream, "unread settings fields")
    return stream.bits
end

local host, first, second = machine(true), machine(false), machine(false)
local function admin(id)
    return {getIsServer = function() return false end, user = id,
        sendEvent = function(self, event) self.reply = event end}
end
local a, b = admin(1), admin(2)
local fromServer = {getIsServer = function() return true end}
local function deliver(request, connection)
    return transfer(request, host.ADS_SettingsChangeEvent, connection)
end
local function receive(client, snapshot)
    return transfer(snapshot or host.snapshot, client.sync, fromServer)
end

-- Both requests are in flight before either client hears the other's changes.
first.page.beginSettingsSession()
second.page.beginSettingsSession()
first.page:onExhaustSmokeChanged(1)
second.page:onLubricationDryingSpeedChanged(2)
first.page:onFrameClose()
second.page:onFrameClose()
assert(first.request.changes.exhaustSmokeEnabled == false and first.request.changes.lubricationDryingSpeed == nil)
assert(second.request.changes.exhaustSmokeEnabled == nil and second.request.changes.lubricationDryingSpeed == 2)
assert(first.sync.captureConfig().exhaustSmokeEnabled and second.sync.captureConfig().lubricationDryingSpeed == 1)
local boolBits = deliver(first.request, a)
local floatBits = deliver(second.request, b)
assert(host.saved.exhaustSmokeEnabled == false and host.saved.lubricationDryingSpeed == 2)
local fullBits = receive(first)
receive(second)
assert(boolBits < floatBits and floatBits < fullBits)
assert(first.sync.captureConfig().lubricationDryingSpeed == 2 and not second.sync.captureConfig().exhaustSmokeEnabled)

-- Host and client keep their settings pages open across a competing write.
host.page.beginSettingsSession()
host.page:onLubricationDryingSpeedChanged(3)
first.page.beginSettingsSession()
first.page:onExhaustSmokeChanged(2)
first.page:onFrameClose()
deliver(first.request, a)
assert(host.page.pendingConfig.exhaustSmokeEnabled and host.page.pendingConfig.lubricationDryingSpeed == 3)
host.page:onFrameClose()
assert(host.saved.exhaustSmokeEnabled and host.saved.lubricationDryingSpeed == 3)
second.page.beginSettingsSession()
second.page:onLubricationDryingSpeedChanged(1)
receive(second)
assert(second.page.pendingConfig.exhaustSmokeEnabled and second.page.pendingConfig.lubricationDryingSpeed == 1)
second.page:onFrameClose()
assert(second.request.changes.exhaustSmokeEnabled == nil)
deliver(second.request, b)
assert(host.saved.lubricationDryingSpeed == 1 and host.saved.exhaustSmokeEnabled)

-- Same control, opposite delivery order. The server processes each edit once.
receive(first)
receive(second)
first.page.beginSettingsSession()
first.page:onLubricationDryingSpeedChanged(2)
first.page:onFrameClose()
second.page.beginSettingsSession()
second.page:onLubricationDryingSpeedChanged(3)
second.page:onFrameClose()
deliver(second.request, b)
deliver(first.request, a)
assert(host.saved.lubricationDryingSpeed == 2)
receive(first)
receive(second)
local saves = host.saves
deliver(first.request, a)
assert(host.saves == saves and host.broadcasts == saves and a.reply.lubricationDryingSpeed == 2)

-- Edits reverted in the menu make no request. Zero is a valid explicit value.
local sends = first.sends
first.page.beginSettingsSession()
first.page:onExhaustSmokeChanged(1)
first.page:onExhaustSmokeChanged(2)
first.page:onFrameClose()
assert(first.sends == sends)
first.page.beginSettingsSession()
first.page:onBatteryCapacityChanged(1)
first.page:onStorageDischargeChanged(1)
first.page:onFrameClose()
assert(first.rescales == 0 and first.request.changes.storageDischargeFactor == 0)
deliver(first.request, admin(0))
assert(host.saves == saves and host.rescales == 0 and host.flushes == 0)
deliver(first.request, a)
assert(host.saved.storageDischargeFactor == 0 and host.flushes == 1 and host.rescales == 1)
receive(first)
receive(first)
receive(second)
assert(first.rescales == 1 and second.rescales == 1 and first.saves == 0 and second.saves == 0)

-- A late join still gets a full snapshot through the original event.
local late, joining = machine(false), admin(3)
host.sync.synchronize(joining)
assert(receive(late, joining.reply) == fullBits)
local joined = late.sync.captureConfig()
for key, value in pairs(host.saved) do assert(joined[key] == value, key) end
print("Settings merge passed. Payload bits for bool, float, full snapshot", boolBits, floatBits, fullBits)

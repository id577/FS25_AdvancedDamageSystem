-- Dedicated admin handoff, real event round trips and per-save XML lifecycle.
local function noop() end
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = noop
math.clamp = function(n, low, high) return math.max(low, math.min(n, high)) end
g_isDedicatedServer = true
AdvancedDamageSystem = {isFiniteNumber = function(v) return type(v) == "number" and math.abs(v) < math.huge end}
local files, callbacks = {}, {}
getUserProfileAppPath = function() return "profile/" end
createFolder, delete = noop, noop
fileExists = function(path) return files[path] ~= nil end
createXMLFile = function(_, path) return {path = path} end
loadXMLFile = function(_, path) return files[path] end
saveXMLFile = function(doc) files[doc.path] = doc end
setXMLFloat = function(doc, path, value) doc[path] = value end
setXMLBool = setXMLFloat
getXMLFloat = function(doc, path) return doc[path] end
getXMLBool = getXMLFloat
MessageType = {MASTERUSER_ADDED = 5}
g_messageCenter = {
    subscribe = function(_, key, callback, target)
        callbacks[key] = function(user) callback(target, user) end
    end,
    unsubscribe = function(_, key) callbacks[key] = nil end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/ADS_UsedVehicles.lua")
dofile("scripts/events/ADS_SettingsSyncEvent.lua")
dofile("scripts/events/ADS_InitialSetupEvent.lua")
local event = ADS_InitialSetupEvent
local syncCount = 0
ADS_SettingsSyncEvent.synchronize = function() syncCount = syncCount + 1 end
ADS_SettingsPage = {onSharedConfigChanged = noop}
local function newMission(path)
    return {
        getIsServer = function() return true end, getIsClient = function() return false end,
        missionInfo = {savegameDirectory = path, automaticMotorStartEnabled = true},
        missionDynamicInfo = {isMultiplayer = true},
        setAutomaticMotorStartEnabled = function(self, value) self.missionInfo.automaticMotorStartEnabled = value end,
        userManager = {
            getUserIdByConnection = function(_, connection) return connection.user end,
            getUserByUserId = function(_, user) return user end
        }
    }
end
local saveFile = "save/" .. ADS_Config.savegameFile
local sharedFile = ADS_Config.getSharedSettingsFilePath()
local marker = "advancedDamageSystem.initialSetupPending"
local function load(path)
    g_currentMission = newMission(path or "save")
    ADS_Config._loaded = nil
    ADS_Config.loadFromXMLFile()
    ADS_UsedVehicles.beginInitialSetup()
    return g_currentMission
end
local server = load()
assert(server.adsInitialSetup and server.adsInitialSetup.dedicated)
assert(ADS_Config.saveToXMLFile(true))
assert(files[saveFile][marker] and not files[sharedFile][marker], "pending flag belongs only to the world")
server = load()
local setup = assert(server.adsInitialSetup, "autosave must not complete setup")
assert(setup.dedicated and not setup.owner)
local function newClient(admin)
    local connection = {
        getIsServer = function() return false end,
        sendEvent = function(self, message) table.insert(self, message) end,
        user = {admin = admin, getIsMasterUser = function(self) return self.admin == true end}
    }
    event.onClientReady(connection)
    return connection
end
local function login(connection)
    connection.user.admin = true
    callbacks[5](connection.user)
end
local function tick()
    event.updateServer(setup, ADS_Config.WELCOME.ADMIN_CHECK_INTERVAL)
end
local client = {getIsServer = function() return false end}
local fromServer = {getIsServer = function() return true end}
for _, kind in ipairs({"UIntN", "Int32", "Bool", "Float32"}) do
    _G["streamWrite" .. kind] = function(stream, value, bits)
        if kind == "Float32" then value = ADS_Utils.toFloat32(value) end
        table.insert(stream, {kind, value, bits})
    end
    _G["streamRead" .. kind] = function(stream, bits)
        local item = table.remove(stream, 1)
        assert(item[1] == kind and item[3] == bits, "read/write type mismatch")
        return item[2]
    end
end
local function deliver(message, sender)
    local stream = {}
    message:writeStream(stream, sender)
    local remote = sender == fromServer
    if remote then g_currentMission, g_isDedicatedServer = client, nil end
    event.emptyNew():readStream(stream, sender)
    assert(#stream == 0, "trailing data")
    g_currentMission, g_isDedicatedServer = server, true
end
local function reply(values)
    local message
    g_currentMission, g_isDedicatedServer = client, nil
    g_client = {getServerConnection = function() return {sendEvent = function(_, e) message = e end} end}
    event.confirm(assert(client.adsWelcomeOffer), values)
    assert(client.adsWelcomeOffer == nil)
    g_currentMission, g_isDedicatedServer, g_client = server, true, nil
    return assert(message)
end

local player, second, first = newClient(), newClient(), newClient()
tick()
assert(#first + #second + #player == 0, "no full dialog for ordinary clients")
login(first)
login(second)
tick()
for _ = 1, 10 do tick() end
assert(#first == 1 and #second == 0 and #player == 0, "single offer in login order")
deliver(first[1], fromServer)
assert(client.adsWelcomeOffer.offerManualStart)
local edits = {vehicleLifespan = 220, consumablesWearMultiplier = 0.005,
    systemStressGlobalMultiplier = 0.1, disableAutostart = true}
local old = reply(edits)
deliver(old, player)
deliver(old, second)
assert(server.adsInitialSetup == setup and syncCount == 0, "only the recipient can confirm")
first.user.admin = false
deliver(old, first)
assert(server.adsInitialSetup == setup and syncCount == 0, "server rechecks rights at submission")
tick()
assert(#first == 2 and #second == 1, "revoked owner replaced")
deliver(first[1], fromServer)
deliver(first[2], fromServer)
assert(client.adsWelcomeOffer == nil, "revocation removes old offer")
login(first)
second.user = nil
tick()
assert(#first == 3, "disconnect transfers assignment")
deliver(old, first)
assert(server.adsInitialSetup == setup and syncCount == 0, "former grant invalid on same connection")
deliver(first[3], fromServer)
deliver(reply({vehicleLifespan = 1, consumablesWearMultiplier = 1, disableAutostart = true}), first)
assert(server.adsInitialSetup == setup and server.missionInfo.automaticMotorStartEnabled and syncCount == 0)
tick()
deliver(first[4], fromServer)
local confirmed = reply(edits)
deliver(confirmed, first)
deliver(confirmed, first)
assert(server.adsInitialSetup == nil and not callbacks[5] and syncCount == 1)
assert(ADS_Config.COMPONENTS.VEHICLE_LIFESPAN == 220 and ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER == 0.005)
assert(ADS_Config.COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER == 0.1 and not server.missionInfo.automaticMotorStartEnabled)
assert(files[saveFile][marker], "a settings-only change cannot finish the old world snapshot")
server = load()
setup = assert(server.adsInitialSetup)
assert(server.adsSetupReplayRequired, "old fleet still needs replay even if settings already match")
local early = newClient(true)
local later = newClient(true)
tick()
assert(#early == 1 and #later == 0, "pre-authorized users get setup in join order")
deliver(early[1], fromServer)
deliver(reply({vehicleLifespan = 220, consumablesWearMultiplier = 0.005,
    systemStressGlobalMultiplier = client.adsWelcomeOffer.systemStressGlobalMultiplier, disableAutostart = true}), early)
assert(not server.adsInitialSetup and syncCount == 1, "unchanged choices complete without a second broadcast")
assert(ADS_Config.saveToXMLFile(true))
assert(not files[saveFile][marker] and not files[sharedFile][marker])
assert(load().adsInitialSetup == nil, "completed save stays closed")
assert(load("newMap").adsInitialSetup ~= nil, "a different map gets its own setup")
print("Dedicated setup authorization, stream and persistence passed")

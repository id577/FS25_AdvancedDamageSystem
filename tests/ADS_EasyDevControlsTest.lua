-- Run with a Lua 5.1+ host: dofile("tests/ADS_EasyDevControlsTest.lua")
-- Covers scoped server writes, client requests, guard restoration and the
-- existing ADS initial/update streams, including resetting positive hours to zero.
-- Reinitialization covers button insertion, selection, permissions, confirmation
-- and delegation to the existing server initializer or admin network request.

local function equal(actual, expected, message)
    assert(actual == expected, string.format("%s: expected %s, got %s",
        message, tostring(expected), tostring(actual)))
end

AdvancedDamageSystem = {
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local number = tonumber(value)
        if number == nil or number ~= number or number == math.huge or number == -math.huge then
            number = fallback or 0
        end
        if minimum ~= nil then number = math.max(number, minimum) end
        if maximum ~= nil then number = math.min(number, maximum) end
        return number
    end
}
MotorState = {ON = 1}
Utils = {
    appendedFunction = function(original, callback)
        return function(...)
            original(...)
            callback(...)
        end
    end,
    overwrittenFunction = function(original, replacement)
        return function(self, ...)
            return replacement(self, original, ...)
        end
    end
}

dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehicleState.lua")
dofile("scripts/compat/ADS_Compat.lua")
dofile("scripts/compat/ADS_Compat_EasyDevControls.lua")

local state = ADS_VehicleState
local compat = ADS_Compat_EasyDevControls
local hour = 3600000
local success, failed = 1, 2
local calls = 0
local controls = {
    setVehicleOperatingTime = function(self, vehicle, hours)
        calls = calls + 1
        if vehicle == nil or self.reject then return "rejected", failed end
        if not self.isServer then
            self.request = {vehicle = vehicle, hours = hours}
            return "requested", success
        end
        vehicle:setOperatingTime(math.abs(hours or 0) * hour)
        if self.failAfterWrite then error("command failed") end
        return vehicle:getOperatingTime(), success
    end
}
local frameClass = {onUpdateCommands = function() end}
local env = {
    EasyDevControls = controls,
    EasyDevControlsErrorCodes = {SUCCESS = success, FAILED = failed},
    EasyDevControlsUtils = {getText = function(key) return key end},
    EasyDevControlsVehiclesFrame = frameClass
}
equal(compat.install({}), false, "wait for Easy Dev to load")
g_modIsLoaded = {[compat.modName] = true}
_G[compat.modName] = env
ADS_Compat.tryInstallAll()
equal(compat.state, "installed", "registry installs integration")
equal(ADS_Compat.pendingCount, 0, "no per-frame installation work remains")
local installed = controls.setVehicleOperatingTime
equal(compat.install(env), true, "reinstallation succeeds")
equal(controls.setVehicleOperatingTime, installed, "hook installed once")

local function vehicle(isServer, excluded, hasAds)
    local v = {
        isServer = isServer,
        operatingTime = 10 * hour,
        dirtyCount = 0,
        nativeWrites = 0,
        spec_AdvancedDamageSystem = hasAds ~= false and {
            realOperatingTime = 2 * hour,
            _allowAdsOperatingTimeWrite = false,
            adsDirtyFlag_vehicleState = 8
        } or nil
    }
    function v:getIsADSExcluded() return excluded == true end
    function v:getOperatingTime() return self.operatingTime end
    function v:getMotorState() return MotorState.ON end
    function v:raiseDirtyFlags(flag)
        equal(flag, 8, "existing vehicle-state dirty flag")
        self.dirtyCount = self.dirtyCount + 1
    end
    function v:setOperatingTime(time, isLoading)
        return state.setOperatingTime(self, function(object, value)
            object.nativeWrites = object.nativeWrites + 1
            object.operatingTime = value
        end, time, isLoading)
    end
    return v
end

local server = setmetatable({isServer = true}, {__index = controls})
local client = setmetatable({isServer = false}, {__index = controls})
local v = vehicle(true)
v:setOperatingTime(50 * hour)
equal(v.operatingTime, 10 * hour, "ordinary writes remain blocked")
local before = calls
local message, code = server:setVehicleOperatingTime(v, 12.5)
equal(calls, before + 1, "original command called once")
equal(message, 12.5 * hour, "original reply sees updated hours")
equal(code, success, "original success result")
equal(v.nativeWrites, 1, "native setter called once")
equal(v.spec_AdvancedDamageSystem.realOperatingTime, 12.5 * hour, "real hours updated")
equal(v.dirtyCount, 1, "change synchronized immediately")
equal(v.spec_AdvancedDamageSystem._allowAdsOperatingTimeWrite, false, "guard restored")
server:setVehicleOperatingTime(v, -3.25)
equal(v.operatingTime, 3.25 * hour, "native input normalization and decrease")
equal(v.spec_AdvancedDamageSystem.realOperatingTime, 3.25 * hour, "real hours decreased")
server:setVehicleOperatingTime(v, 0)
equal(v.operatingTime, 0, "displayed hours reset")
equal(v.spec_AdvancedDamageSystem.realOperatingTime, 0, "real hours reset")
v:setOperatingTime(hour)
equal(v.operatingTime, 0, "guard stays active after command")

local remote = vehicle(false)
client:setVehicleOperatingTime(remote, 15)
equal(client.request.hours, 15, "client retains native request flow")
equal(remote.operatingTime, 10 * hour, "client request cannot set local hours")
equal(remote.spec_AdvancedDamageSystem.realOperatingTime, 2 * hour, "client real hours stay authoritative")
server:setVehicleOperatingTime(remote, 15)
equal(remote.operatingTime, 10 * hour, "non-server vehicle cannot bypass guard")

local excluded = vehicle(true, true)
server:setVehicleOperatingTime(excluded, 15)
equal(excluded.operatingTime, 15 * hour, "excluded vehicle retains native setter")
equal(excluded.spec_AdvancedDamageSystem.realOperatingTime, 2 * hour, "excluded ADS state untouched")
equal(excluded.dirtyCount, 0, "excluded vehicle has no ADS sync")
local vanilla = vehicle(true, false, false)
server:setVehicleOperatingTime(vanilla, 15)
equal(vanilla.operatingTime, 15 * hour, "vehicle without ADS retains native setter")

local rejected = vehicle(true)
server.reject = true
message, code = server:setVehicleOperatingTime(rejected, 25)
equal(message, "rejected", "native validation reply preserved")
equal(code, failed, "native failure code preserved")
equal(rejected.spec_AdvancedDamageSystem.realOperatingTime, 2 * hour, "failed command preserves real hours")
equal(rejected.dirtyCount, 0, "failed command does not synchronize")
server.reject = false
for _, permission in ipairs({false, true}) do
    rejected.spec_AdvancedDamageSystem._allowAdsOperatingTimeWrite = permission
    server.failAfterWrite = true
    local ok, err = pcall(server.setVehicleOperatingTime, server, rejected, 20)
    equal(ok, false, "original error propagated")
    assert(string.find(err, "command failed", 1, true))
    equal(rejected.spec_AdvancedDamageSystem._allowAdsOperatingTimeWrite, permission,
        "previous permission restored after error")
end
server.failAfterWrite = false

-- ADS keeps scaled displayed hours and real hours separate during normal use.
g_modIsLoaded.FS25_ingameTimeOperatingHours = true
g_currentMission = {missionInfo = {timeScale = 5}}
state.updateOperatingTime(v, 100)
equal(v.operatingTime, 500, "displayed runtime remains scaled")
equal(v.spec_AdvancedDamageSystem.realOperatingTime, 100, "real runtime remains unscaled")

-- Both existing stream paths must consume the entire payload symmetrically.
streamWriteFloat32 = function(stream, value) table.insert(stream, value) end
streamReadFloat32 = function(stream) return table.remove(stream, 1) end
streamWriteBool = function(stream, value) table.insert(stream, value); return value end
streamReadBool = streamReadFloat32
bitAND = function(a, b) return a == b and a or 0 end
for _, update in ipairs({false, true}) do
    for _, hours in ipairs({5, 0}) do
        server:setVehicleOperatingTime(v, hours)
        local stream = {}
        if update then
            state.writeUpdateStream(v, stream, 8)
        else
            state.writeStream(v, stream)
        end
        local receiver = vehicle(false)
        if update then
            state.readUpdateStream(receiver, stream)
        else
            state.readStream(receiver, stream)
        end
        equal(receiver.operatingTime, hours * hour, "streamed displayed hours")
        equal(receiver.spec_AdvancedDamageSystem.realOperatingTime, hours * hour, "streamed real hours")
        equal(#stream, 0, "stream payload consumed")
    end
end

local saved = {}
local xml = {
    setValue = function(_, key, value) saved[key] = value end,
    hasProperty = function(_, key) return saved[key] ~= nil end,
    getValue = function(_, key) return saved[key] end
}
for _, hours in ipairs({5, 0}) do
    server:setVehicleOperatingTime(v, hours)
    state.saveState(v, xml, "vehicle.ads")
    local loaded = vehicle(true)
    loaded:setOperatingTime(v.operatingTime, true)
    state.loadState(loaded, xml, "vehicle.ads")
    equal(loaded.spec_AdvancedDamageSystem.realOperatingTime, hours * hour, "saved real hours restored")
end

-- A small GUI host with the same cloning and flow inputs as the Easy Dev page.
local labels = {
    ads_reinitializeVehicle_label = "Reinitialize ADS Vehicle",
    ads_reinitializeVehicleConfirm_message = "Reinitialize %s?",
    ads_reinitializeVehicles_result = "Reinitialized: %d, busy: %d, skipped: %d"
}
g_i18n = {getText = function(_, key) return labels[key] or key end}
g_currentMission = {
    missionDynamicInfo = {isMultiplayer = false},
    isMasterUser = true,
    getIsServer = function() return true end
}
local function button()
    local b = {margin = {44, 24, 44, 348}, size = {316, 36}, elements = {
        {name = "ignore", setText = function(self, text) self.text = text end}
    }}
    function b:clone(parent)
        local copy = button()
        copy.parent = parent
        table.insert(parent.elements, copy)
        return copy
    end
    function b:applyProfile(profile)
        equal(profile, "edc_button", "native button profile")
        self.margin = {44, 24, 44, 24}
    end
    function b:setText(text) self.text = text end
    function b:setDisabled(disabled) self.disabled = disabled end
    function b:onGuiSetupFinished() end
    return b
end
local remove = button()
local nextColumn = {}
local layout = {elements = {remove, nextColumn}, invalidateLayout = function() end}
remove.parent = layout
local selected = vehicle(true)
function selected:getFullName() return "Selected implement" end
local frame = setmetatable({currentVehicle = selected, buttonConfirmRemoveAllVehicles = remove}, {__index = frameClass})
function frame:getCanShowDialogs() return self.isOpen == true end
function frame:setInfoText(text, errorCode) self.infoText, self.errorCode = text, errorCode end
frame:onUpdateCommands(false)
local added = frame.adsReinitializeVehicleButton
equal(layout.elements[2], added, "button directly below Remove Vehicles")
equal(layout.elements[3], nextColumn, "next column retains its order")
equal(added.elements[1].text, labels.ads_reinitializeVehicle_label, "localized heading")
equal(added.onClickCallback, compat.onClickReinitializeVehicle, "click invokes reinitialization")
equal(added.target, frame, "callback uses current frame")
equal(added.disabled, false, "button available during page opening before isOpen is set")
equal(remove.size[2] + remove.margin[2] + remove.margin[4]
    + added.size[2] + added.margin[2] + added.margin[4], 36 + 24 + 348,
    "total column height preserved")
frame:onUpdateCommands(false)
equal(#layout.elements, 3, "repeated updates do not duplicate button")
frame.currentVehicle = nil
frame:onUpdateCommands(false)
equal(added.disabled, true, "no current vehicle disables button")
frame.currentVehicle = excluded
frame:onUpdateCommands(false)
equal(added.disabled, true, "excluded vehicle disables button")
frame.currentVehicle = vanilla
frame:onUpdateCommands(false)
equal(added.disabled, true, "non-ADS vehicle disables button")
frame.currentVehicle = selected
g_currentMission.missionDynamicInfo.isMultiplayer = true
g_currentMission.isMasterUser = false
frame:onUpdateCommands(false)
equal(added.disabled, true, "non-admin multiplayer player cannot reinitialize")
local confirmations, pending = 0, nil
YesNoDialog = {show = function(callback, _, text)
    confirmations = confirmations + 1
    pending = callback
    equal(text, "Reinitialize Selected implement?", "confirmation names exact target")
end}
frame.isOpen = true
compat.onClickReinitializeVehicle(frame)
equal(confirmations, 0, "non-admin click rejected")
g_currentMission.isMasterUser = true
local initialized, initializedVehicle = 0, nil
AdvancedDamageSystem.reinitializeVehicle = function(target)
    initialized, initializedVehicle = initialized + 1, target
    return true
end
compat.onClickReinitializeVehicle(frame)
pending(false)
equal(initialized, 0, "cancel does not reinitialize")
compat.onClickReinitializeVehicle(frame)
frame.currentVehicle = vanilla
pending(true)
equal(initialized, 1, "server invokes initializer once")
equal(initializedVehicle, selected, "confirmation preserves selected target")
equal(frame.errorCode, success, "server success reported")
equal(frame.infoText, "Reinitialized: 1, busy: 0, skipped: 0", "successful result shown")
frame.currentVehicle = selected
AdvancedDamageSystem.reinitializeVehicle = function() return false, nil, "BUSY" end
compat.onClickReinitializeVehicle(frame)
pending(true)
equal(frame.errorCode, failed, "busy result is a failure")
equal(frame.infoText, "Reinitialized: 0, busy: 1, skipped: 0", "busy vehicle reported")
compat.onClickReinitializeVehicle(frame)
g_currentMission.isMasterUser = false
pending(true)
equal(initialized, 1, "permission rechecked after confirmation")
g_currentMission.isMasterUser = true
g_currentMission.getIsServer = function() return false end
local request
ADS_ConsoleCommandEvent = {sendToServer = function(command, first, second, target)
    request = {command = command, first = first, second = second, target = target}
end}
compat.onClickReinitializeVehicle(frame)
pending(true)
equal(request.command, "reinitializeVehicle", "existing approved command used")
equal(request.target, selected, "client requests exact selected vehicle")
equal(initialized, 1, "client never initializes locally")
equal(frame.infoText, "easyDevControls_serverRequestMessage", "client request reported without claiming success")

print("ADS Easy Dev Controls tests passed")

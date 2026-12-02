local function equal(actual, expected, message)
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

Event = { new = function(meta) return setmetatable({}, meta) end }
function Class(class) return { __index = class } end
function InitEventClass() end
function addConsoleCommand() end

local selectedVehicle = { spec_AdvancedDamageSystem = {} }
local requests = {}
local isServer = false
local users = {}
g_currentMission = {
    isMasterUser = true,
    getIsServer = function() return isServer end,
    userManager = {
        getUserIdByConnection = function(_, connection) return connection end,
        getUserByUserId = function(_, userId) return users[userId] end
    }
}
g_localPlayer = { getCurrentVehicle = function() return selectedVehicle end }
local serverConnection = {
    getIsServer = function() return true end,
    sendEvent = function(_, event) requests[#requests + 1] = event end
}
g_client = { getServerConnection = function() return serverConnection end }
g_farmManager = {
    getFarmByUserId = function(_, userId)
        return { userIdToPlayer = { [userId] = { isFarmManager = userId.manager == true } } }
    end
}
Logging = { error = function() end }
local settingsSends = 0
ADS_SettingsSyncEvent = { synchronize = function() settingsSends = settingsSends + 1 end }
local dirtyCalls = 0
AdvancedDamageSystem = {
    raiseAllADSDirtyFlags = function(vehicle)
        equal(vehicle, selectedVehicle, "dirty target")
        dirtyCalls = dirtyCalls + 1
    end
}
ADS_Config = { DEBUG = false, TEST_VALUE = 1 }
dofile("scripts/ADS_Utils.lua")
dofile("scripts/events/ADS_ConsoleCommandEvent.lua")
dofile("scripts/ADS_ConsoleCommands.lua")

local globalCommands = { setConfigVar = true, debug = true }
local noArguments = {
    debug = true, randomizeComponents = true, randomizeConsumables = true,
    resetVehicle = true, finishMaintance = true
}
local emptyArguments = { workEquipmentDrift = true, hitchHoldDrift = true }
local twoArguments = {
    setConfigVar = true, setSpecVar = true, setComponentResource = true,
    setComponentStress = true, setComponentDefect = true, addBreakdown = true,
    setBreakdownProgress = true, startMaintance = true, reinitializeVehicle = true
}
local commands = AdvancedDamageSystem.ConsoleCommands
local routedCount = 0
for name in pairs(ADS_ConsoleCommandEvent.ALLOWED_COMMANDS) do
    routedCount = routedCount + 1
    for _, hasVehicle in ipairs({ true, false }) do
        for _, isAdmin in ipairs({ true, false }) do
            selectedVehicle = hasVehicle and { spec_AdvancedDamageSystem = {} } or nil
            g_currentMission.isMasterUser = isAdmin
            requests = {}
            commands[name](commands, "alpha beta", "second")
            local shouldSend = isAdmin and (hasVehicle or globalCommands[name])
            equal(#requests, shouldSend and 1 or 0, name .. " routing")
            if shouldSend then
                local event = requests[1]
                equal(event.commandName, name, name .. " request name")
                local expectedVehicle = selectedVehicle
                if globalCommands[name] then expectedVehicle = nil end
                equal(event.vehicle, expectedVehicle, name .. " vehicle")
                local firstArgument = not noArguments[name] and "alpha beta" or nil
                if emptyArguments[name] then firstArgument = "" end
                if name == "addEffect" or name == "implAddEffect" or name == "implRemoveEffect"
                    or name == "implSetComponentResource" or name == "implAddBreakdown"
                    or name == "implRemoveBreakdown" or name == "implSetBreakdownProgress"
                    or name == "contract" then
                    firstArgument = "alpha beta second"
                end
                equal(event.argsOne, firstArgument, name .. " first argument")
                equal(event.argsTwo, twoArguments[name] and "second" or nil, name .. " second argument")
            end
        end
    end
end
equal(routedCount, 36, "remote command count")

isServer = true
requests = {}
commands:debug()
equal(ADS_Config.DEBUG, true, "server executes locally")
commands:setConfigVar("TEST_VALUE", "42")
equal(ADS_Config.TEST_VALUE, 42, "server config command")
equal(#requests, 0, "server never forwards")

local function client(master, manager)
    local connection = { manager = manager, getIsServer = function() return false end }
    users[connection] = { getIsMasterUser = function() return master end }
    return connection
end
local admin = client(true, false)
local manager = client(false, true)
local ordinary = client(false, false)
local missing = { getIsServer = function() return false end }
selectedVehicle = { spec_AdvancedDamageSystem = {} }
local executions = 0
commands.setCondition = function(self, value)
    equal(self:getTargetVehicle(), selectedVehicle, "request vehicle context")
    equal(value, "0.5", "request argument")
    executions = executions + 1
end
for _, connection in ipairs({ ordinary, missing, serverConnection }) do
    ADS_ConsoleCommandEvent.new("setCondition", "0.5", nil, selectedVehicle):run(connection)
end
equal(executions, 0, "unauthorized requests rejected")
ADS_ConsoleCommandEvent.new("notAllowed", nil, nil, selectedVehicle):run(admin)
equal(executions, 0, "unknown command rejected")
for _, connection in ipairs({ admin, manager }) do
    ADS_ConsoleCommandEvent.new("setCondition", "0.5", nil, selectedVehicle):run(connection)
    equal(commands._overrideVehicle, nil, "context cleared")
end
equal(executions, 2, "admin and farm manager policy")
equal(dirtyCalls, 2, "successful requests mark dirty")
commands.setCondition = function() error("expected command failure") end
ADS_ConsoleCommandEvent.new("setCondition", nil, nil, selectedVehicle):run(admin)
equal(commands._overrideVehicle, nil, "failure clears context")
equal(dirtyCalls, 2, "failed request does not mark dirty")
ADS_ConsoleCommandEvent.new("debug"):run(admin)
equal(settingsSends, 1, "settings use common synchronization")
print("ADS console routing tests passed")

-- ADS_ConsoleCommandEvent
-- Executes an approved console command on the authoritative server.

ADS_ConsoleCommandEvent = {}
local ADS_ConsoleCommandEvent_mt = Class(ADS_ConsoleCommandEvent, Event)

InitEventClass(ADS_ConsoleCommandEvent, "ADS_ConsoleCommandEvent")


local COMMAND_RULES = {
    setCondition = {},
    setComponentResource = {},
    setComponentStress = {},
    setComponentDefect = {},
    randomizeComponents = {},
    randomizeConsumables = {},
    resetVehicle = {},
    addBreakdown = {},
    addEffect = {},
    removeEffect = {},
    removeBreakdown = {},
    setBreakdownProgress = {},
    startMaintance = {},
    finishMaintance = {},
    setDirtAmount = {},
    setFuelLevel = {},
    setHorsePower = {},
    setOperatingTime = {},
    setPlowMaxForce = {},
    reinitializeVehicle = {},
    printSpecVar = {},
    setSpecVar = {},
    setConfigVar = { syncSettings = true },
    setExcluded = {},
    debug = { syncSettings = true }
}

ADS_ConsoleCommandEvent.ALLOWED_COMMANDS = {}
for commandName in pairs(COMMAND_RULES) do
    ADS_ConsoleCommandEvent.ALLOWED_COMMANDS[commandName] = true
end


local function isAuthorized(connection)
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    local user = g_currentMission.userManager:getUserByUserId(userId)
    if user == nil then
        return false
    end
    if user:getIsMasterUser() then
        return true
    end

    local success, isFarmManager = pcall(function()
        local farm = g_farmManager:getFarmByUserId(userId)
        local player = farm ~= nil and farm.userIdToPlayer ~= nil and farm.userIdToPlayer[userId] or nil
        return player ~= nil and player.isFarmManager == true
    end)
    return success and isFarmManager == true
end


local function executeCommand(event, command)
    local commands = AdvancedDamageSystem.ConsoleCommands
    commands._overrideVehicle = event.vehicle
    local success, errorMessage = pcall(command, commands, event.argsOne, event.argsTwo)
    commands._overrideVehicle = nil

    if not success then
        Logging.error("ADS: Server console command '%s' failed: %s", tostring(event.commandName), tostring(errorMessage))
        return false
    end
    return true
end


function ADS_ConsoleCommandEvent.emptyNew()
    return Event.new(ADS_ConsoleCommandEvent_mt)
end


function ADS_ConsoleCommandEvent.new(commandName, argsOne, argsTwo, vehicle)
    local self = ADS_ConsoleCommandEvent.emptyNew()
    self.commandName = commandName
    self.argsOne = argsOne
    self.argsTwo = argsTwo
    self.vehicle = vehicle
    return self
end


function ADS_ConsoleCommandEvent:writeStream(streamId, connection)
    streamWriteString(streamId, self.commandName or "")
    streamWriteString(streamId, self.argsOne or "")
    streamWriteString(streamId, self.argsTwo or "")

    local hasVehicle = self.vehicle ~= nil
    streamWriteBool(streamId, hasVehicle)
    if hasVehicle then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
    end
end


function ADS_ConsoleCommandEvent:readStream(streamId, connection)
    self.commandName = streamReadString(streamId)
    self.argsOne = streamReadString(streamId)
    self.argsTwo = streamReadString(streamId)

    if streamReadBool(streamId) then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
    end

    self.argsOne = self.argsOne ~= "" and self.argsOne or nil
    self.argsTwo = self.argsTwo ~= "" and self.argsTwo or nil
    self:run(connection)
end


function ADS_ConsoleCommandEvent:run(connection)
    if connection:getIsServer() or not isAuthorized(connection) then
        return
    end

    local rule = COMMAND_RULES[self.commandName]
    local commands = AdvancedDamageSystem.ConsoleCommands
    local command = rule ~= nil and commands[self.commandName] or nil
    if command == nil or not executeCommand(self, command) then
        return
    end

    if self.vehicle ~= nil and self.vehicle.spec_AdvancedDamageSystem ~= nil then
        AdvancedDamageSystem.raiseAllADSDirtyFlags(self.vehicle)
    end
    if rule.syncSettings then
        g_server:broadcastEvent(ADS_SettingsSyncEvent.new())
    end
end


function ADS_ConsoleCommandEvent.sendToServer(commandName, argsOne, argsTwo, vehicle)
    if g_client == nil then
        return
    end
    if not g_currentMission.isMasterUser then
        print("ADS: Admin access required.")
        return
    end

    g_client:getServerConnection():sendEvent(ADS_ConsoleCommandEvent.new(commandName, argsOne, argsTwo, vehicle))
end

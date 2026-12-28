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
    implAddEffect = { syncImplements = true },
    implRemoveEffect = { syncImplements = true },
    implSetComponentResource = { syncImplements = true },
    implAddBreakdown = { syncImplements = true },
    implRemoveBreakdown = { syncImplements = true },
    implSetBreakdownProgress = { syncImplements = true },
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
    fillServiceLog = {},
    printSpecVar = {},
    workEquipmentDrift = {},
    hitchHoldDrift = {},
    hitchLoad = {},
    aiWorker = {},
    contract = {},
    reverseFan = {},
    setSpecVar = {},
    setConfigVar = { syncSettings = true },
    setExcluded = { syncImplements = true },
    debug = { syncSettings = true }
}

ADS_ConsoleCommandEvent.ALLOWED_COMMANDS = {}
for commandName in pairs(COMMAND_RULES) do
    ADS_ConsoleCommandEvent.ALLOWED_COMMANDS[commandName] = true
end


local REQUEST_TEXT_FIELDS = { "commandName", "argsOne", "argsTwo" }

local function isAuthorized(connection)
    local user, userId = ADS_Utils.getConnectionUser(connection)
    if user == nil then
        return false
    elseif user:getIsMasterUser() then
        return true
    end

    if g_farmManager == nil or g_farmManager.getFarmByUserId == nil then
        return false
    end
    local success, farm = pcall(g_farmManager.getFarmByUserId, g_farmManager, userId)
    if not success or farm == nil or type(farm.userIdToPlayer) ~= "table" then
        return false
    end
    local player = farm.userIdToPlayer[userId]
    return player ~= nil and player.isFarmManager == true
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
    local textValues = { commandName, argsOne, argsTwo }
    for index, field in ipairs(REQUEST_TEXT_FIELDS) do
        self[field] = textValues[index]
    end
    self.vehicle = vehicle
    return self
end


function ADS_ConsoleCommandEvent:writeStream(streamId, connection)
    for _, field in ipairs(REQUEST_TEXT_FIELDS) do
        streamWriteString(streamId, self[field] or "")
    end

    local hasVehicle = self.vehicle ~= nil
    streamWriteBool(streamId, hasVehicle)
    if hasVehicle then
        NetworkUtil.writeNodeObject(streamId, self.vehicle)
    end
end


function ADS_ConsoleCommandEvent:readStream(streamId, connection)
    for index, field in ipairs(REQUEST_TEXT_FIELDS) do
        local value = streamReadString(streamId)
        if index > 1 and value == "" then
            value = nil
        end
        self[field] = value
    end

    if streamReadBool(streamId) then
        self.vehicle = NetworkUtil.readNodeObject(streamId)
    end

    self:run(connection)
end


local function raiseImplementDirtyFlags(implement)
    local spec = implement ~= nil and implement.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or implement.raiseDirtyFlags == nil then
        return
    end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplementProfile ~= nil
        and not ADS_ImplementState.isSupportedImplementProfile(spec.implementCapabilities) then
        return
    end
    for _, group in ipairs({"exclusion", "consumables", "components", "effects", "maintenance"}) do
        local flag = group == "exclusion" and spec.dirtyFlag or spec["adsDirtyFlag_" .. group]
        if flag ~= nil then
            local revision = "adsSyncRevision_" .. group
            spec[revision] = (spec[revision] or 0) + 1
            if group == "maintenance" then
                spec.adsSyncRevision_inspection = (spec.adsSyncRevision_inspection or 0) + 1
            end
            implement:raiseDirtyFlags(flag)
        end
    end
end

local function raiseAttachedImplementDirtyFlags(rootVehicle)
    local visited = {}
    local function visit(nodeVehicle)
        if nodeVehicle == nil or visited[nodeVehicle] then
            return
        end
        visited[nodeVehicle] = true
        if nodeVehicle ~= rootVehicle and nodeVehicle.spec_AdvancedDamageSystemImplement ~= nil then
            raiseImplementDirtyFlags(nodeVehicle)
        end
        local attached = nil
        if nodeVehicle.getAttachedImplements ~= nil then
            attached = nodeVehicle:getAttachedImplements()
        elseif nodeVehicle.spec_attacherJoints ~= nil then
            attached = nodeVehicle.spec_attacherJoints.attachedImplements
        end
        for _, entry in pairs(attached or {}) do
            if entry ~= nil and entry.object ~= nil then
                visit(entry.object)
            end
        end
    end
    visit(rootVehicle)
end

function ADS_ConsoleCommandEvent:run(connection)
    if connection == nil or connection:getIsServer() then
        return
    end
    if not isAuthorized(connection) then
        return
    end

    local rule = COMMAND_RULES[self.commandName]
    local commands = AdvancedDamageSystem.ConsoleCommands
    local command = rule ~= nil and commands[self.commandName] or nil
    if command == nil or not executeCommand(self, command) then
        return
    end

    if self.vehicle ~= nil then
        if self.vehicle.spec_AdvancedDamageSystem ~= nil then
            AdvancedDamageSystem.raiseAllADSDirtyFlags(self.vehicle)
            if rule.syncImplements then
                raiseAttachedImplementDirtyFlags(self.vehicle)
            end
        elseif self.vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            raiseImplementDirtyFlags(self.vehicle)
        end
    end
    if rule.syncSettings then
        ADS_SettingsSyncEvent.synchronize()
    end
end


local function getRequestConnection()
    if g_client == nil then
        return nil
    end
    if g_currentMission.isMasterUser then
        return g_client:getServerConnection()
    end
    print("ADS: Admin access required.")
    return nil
end

function ADS_ConsoleCommandEvent.sendToServer(commandName, argsOne, argsTwo, vehicle)
    local connection = getRequestConnection()
    if connection == nil then
        return
    end
    local request = ADS_ConsoleCommandEvent.new(commandName, argsOne, argsTwo, vehicle)
    connection:sendEvent(request)
end

-- ==========================================================
--                       ADS TEST LAB
-- ==========================================================
-- Single-player and multiplayer use the same authoritative actions. Remote
-- requests carry the selected object, and the server verifies the sender and
-- target again before applying a change. Results travel only to the requester.
-- Component edits can combine resource, stress, defect and one stress-triggered breakdown in
-- the same request, with untouched fields omitted.

ADS_TestLabEvent = {}
local M = ADS_TestLabEvent
local eventMt = Class(M, Event)
InitEventClass(M, "ADS_TestLabEvent")

local ON_FOOT_DISTANCE = 15
local REQUEST_FIELDS = {"action", "id", "value", "extra"}
local REQUEST_LIMITS = {action = 32, id = 128, value = 128, extra = 512}
local lastRequestId = 0

function M.canUse()
    return not ADS_Utils.isHeadlessServer() and g_localPlayer ~= nil and ADS_VehicleSetup.isLocalAdmin()
end

local function getSupportedSpec(vehicle)
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        if vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() then
            return nil
        end
        return vehicle.spec_AdvancedDamageSystem
    end
    if ADS_ImplementState.isSupportedImplement(vehicle) or ADS_ImplementState.isSupportedFrontLoader(vehicle) then
        return vehicle.spec_AdvancedDamageSystemImplement
    end
    return nil
end

function M.isTargetAllowed(vehicle, player)
    if vehicle == nil or player == nil or vehicle.isDeleted or player.isDeleted
        or vehicle.rootNode == nil or vehicle.rootNode == 0
        or vehicle.getIsSynchronized == nil or not vehicle:getIsSynchronized()
        or getSupportedSpec(vehicle) == nil then
        return false
    end

    local current = player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    if current ~= nil then
        if player.userId ~= nil and current.getPassengerSeatIndexByPlayer ~= nil
            and current:getPassengerSeatIndexByPlayer(player.userId) ~= nil then
            return false
        end
        if current == vehicle or (vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() == current) then
            return true
        end
        -- The occupied vehicle may itself be attached, in which case the
        -- ultimate root cannot identify its children.
        local ancestor, visited = vehicle, {}
        while ancestor ~= nil and not visited[ancestor] do
            if ancestor == current then return true end
            visited[ancestor] = true
            ancestor = ancestor.getAttacherVehicle ~= nil and ancestor:getAttacherVehicle() or nil
        end
        return false
    end
    if player.getIsInVehicle ~= nil and player:getIsInVehicle() then
        return false
    end
    local px, py, pz
    if player.getPosition ~= nil then
        px, py, pz = player:getPosition()
    elseif player.rootNode ~= nil and player.rootNode ~= 0 then
        px, py, pz = getWorldTranslation(player.rootNode)
    end
    if px == nil or py == nil or pz == nil then return false end
    local x, y, z = getWorldTranslation(vehicle.rootNode)
    return (x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2 <= ON_FOOT_DISTANCE ^ 2
end

local function getConnectionPlayer(connection)
    local mission = g_currentMission
    local players = mission.connectionsToPlayer
    local player = players ~= nil and players[connection] or nil
    if player == nil and mission.playerSystem ~= nil and mission.playerSystem.getPlayerByConnection ~= nil then
        player = mission.playerSystem:getPlayerByConnection(connection)
    end
    return player
end

local function finiteNumber(rawValue, minimum, maximum)
    local value = tonumber(rawValue)
    if value == nil or value ~= value or math.abs(value) == math.huge
        or (minimum ~= nil and value < minimum) or (maximum ~= nil and value > maximum) then
        return nil
    end
    return value
end

local function updateResources(vehicle)
    ADS_Components.recalculateSystemResources(vehicle)
    ADS_Components.raiseDirty(vehicle)
    ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    if vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
end

local function applyCondition(vehicle, value)
    local resource = finiteNumber(value, 0, 1)
    if resource == nil then return false, "Condition must be between 0 and 1." end
    local found, changed = false, false
    for _, state in pairs(getSupportedSpec(vehicle).components or {}) do
        if state.installed ~= false then
            found = true
            if state.resource ~= resource then
                state.resource = resource
                changed = true
            end
        end
    end
    if changed then updateResources(vehicle) end
    if not found then return false, "No installed components." end
    return true
end

local function applyBreakdown(vehicle, action, id, value, expectedOwner, keepStress)
    local performance = ADS_VehiclePerformance
    local breakdownId, definition = performance.getConditionDefinitionByNameOrId(id)
    if definition == nil then return false, "Unknown breakdown or state." end
    local active = performance.getActiveBreakdowns(vehicle)[breakdownId]
    local owner = active ~= nil and active.componentId or definition.componentId
    if expectedOwner ~= nil then
        local component = ADS_Components.getComponentDefinition(expectedOwner, vehicle)
        local allowed = false
        if component ~= nil and owner == expectedOwner then
            for _, mode in ipairs(ADS_Components.getStressFailureModes(vehicle, component, true)) do
                if mode == breakdownId then allowed = true break end
            end
        end
        if not allowed then return false, "This component cannot develop the selected breakdown from stress." end
    end
    if action == "removeBreakdown" then
        if active == nil then return false, "The selected breakdown or state is inactive." end
        performance.removeBreakdown(vehicle, breakdownId)
        -- Simulation holds stress at the failure threshold while a component
        -- has a breakdown. Clear current stress to prevent an immediate reroll.
        if not keepStress and owner ~= nil then
            local component = ADS_Components.getComponentState(vehicle, owner)
            if component ~= nil and (component.stress or 0) > 0 then
                component.stress = 0
                ADS_Components.raiseDirty(vehicle)
            end
        end
        return true
    end

    local progress = finiteNumber(value, 0, 1)
    if progress == nil then return false, "Progress must be between 0 and 1." end
    local componentId = expectedOwner or definition.componentId
    if componentId ~= nil and not ADS_Components.isComponentInstalled(vehicle, componentId) then
        return false, "The component for this breakdown is not installed."
    end
    if active ~= nil then
        performance.setBreakdownProgress(vehicle, breakdownId, progress, true)
    elseif not performance.addBreakdown(vehicle, breakdownId, {breakdownProgress = progress, componentId = expectedOwner}) then
        return false, "The breakdown or state is unavailable for this target, or the breakdown limit was reached."
    end
    return true
end

local COMPONENT_EDIT_PARAMETERS = {stress = true, defect = true, failure = true, progress = true}

local function parseComponentEdit(action, value, extra)
    if action ~= "component" then return {[action] = value} end

    local fields = {resource = value ~= "" and value or nil}
    for assignment in string.gmatch(extra, "%S+") do
        local key, fieldValue = assignment:match("^(%a+)=([^=]+)$")
        if key == nil or not COMPONENT_EDIT_PARAMETERS[key] or fields[key] ~= nil then
            return nil, "Use each of stress, defect, failure and progress at most once in key=value form."
        end
        fields[key] = fieldValue
    end
    if (fields.failure == nil) ~= (fields.progress == nil) then
        return nil, "Specify the breakdown and its progress or removal together."
    end
    return fields
end

local function applyComponent(vehicle, action, id, value, extra)
    local state = ADS_Components.getComponentState(vehicle, id)
    if state == nil or state.installed == false then
        return false, "The selected component is not installed."
    end
    local fields, message = parseComponentEdit(action, value, extra)
    if fields == nil then return false, message end

    local spec = getSupportedSpec(vehicle)
    local isTyre = spec.tyres ~= nil and spec.tyres.byId[id] ~= nil
    if isTyre and (fields.stress ~= nil or fields.defect ~= nil or fields.failure ~= nil) then
        return false, "Tyres only support resource changes."
    end

    local resource, stress, defect
    if fields.resource ~= nil then
        resource = finiteNumber(fields.resource, 0, 1)
        if resource == nil then return false, "Resource must be between 0 and 1." end
    end
    if fields.stress ~= nil then
        stress = finiteNumber(fields.stress, 0)
        if stress == nil then return false, "Stress must be zero or greater." end
    end
    if fields.defect ~= nil then
        if fields.defect ~= "true" and fields.defect ~= "false" then
            return false, "Defect must be true or false."
        end
        defect = fields.defect == "true"
    end

    -- The core can still reject a breakdown addition for applicability or its
    -- concurrency limit. Resolve it before committing the other validated edits.
    if fields.failure ~= nil then
        local breakdownAction = fields.progress == "remove" and "removeBreakdown" or "breakdown"
        local ok, reason = applyBreakdown(vehicle, breakdownAction, fields.failure, fields.progress, id, stress ~= nil)
        if not ok then return false, reason end
    end

    local resourceChanged = resource ~= nil and state.resource ~= resource
    local stressChanged = stress ~= nil and state.stress ~= stress
    if stressChanged then state.stress = stress end
    if resourceChanged then state.resource = resource end
    if defect ~= nil and not ADS_Components.setComponentDefect(vehicle, id, defect) then
        return false, "The selected component could not be updated."
    end
    if resourceChanged then
        updateResources(vehicle)
    elseif stressChanged and defect == nil then
        ADS_Components.raiseDirty(vehicle)
    end
    return true
end

local function parseEffectParameters(name, value, extra)
    local amount = finiteNumber(value)
    if amount == nil then return nil, "Effect value must be numeric." end
    local parameters = {value = amount}
    local schema = ADS_VehiclePerformance.getEffectParameterSchema(name)
    for assignment in string.gmatch(extra, "%S+") do
        local rawKey, rawValue = assignment:match("^([%a_][%w_]*)=([^=]+)$")
        local key = rawKey ~= nil and schema.canonicalByLowerName[rawKey:lower()] or nil
        if key == nil then return nil, "Use known effect parameters in key=value form." end
        if parameters[key] ~= nil then return nil, "Repeated effect parameter " .. key end
        local parameterValue
        if name == "EXHAUST_SMOKE_EFFECT" and key == "profile" then
            local profile, profileId = ADS_ExhaustPuffs.getProfile(rawValue)
            if profile == nil then return nil, "Unknown exhaust smoke profile." end
            parameterValue = profileId
        else
            parameterValue = finiteNumber(rawValue)
            if parameterValue == nil then return nil, "Invalid numeric value for effect parameter " .. key end
        end
        parameters[key] = parameterValue
    end
    for _, key in ipairs(schema.positional) do
        if parameters[key] == nil and not schema.optional[key] then
            return nil, "Missing effect parameter " .. key
        end
    end
    return parameters
end

function M.isEffectAllowed(vehicle, id, definition)
    if ADS_ImplementState.isSupportedFrontLoader(vehicle) then
        return ADS_VehiclePerformance.FRONT_LOADER_EFFECTS[id] == true
    end
    local domain = vehicle.spec_AdvancedDamageSystem ~= nil and "motorized" or "implement"
    return (definition.domain or "motorized") == domain
end

local function applyEffect(vehicle, action, id, value, extra)
    local performance = ADS_VehiclePerformance
    if action == "clearEffects" then
        performance.clearDebugEffects(vehicle)
        return true
    end
    local name, definition = performance.getEffectDefinition(id)
    if definition == nil then return false, "Unknown effect." end
    if action == "removeEffect" then
        if performance.removeDebugEffect(vehicle, name) then return true end
        return false, "The selected test effect is inactive."
    end
    if not M.isEffectAllowed(vehicle, name, definition) then
        return false, "The selected effect is unavailable for this target."
    end
    local parameters, message = parseEffectParameters(name, value, extra)
    if parameters == nil then return false, message end
    local changed, reason = performance.setDebugEffect(vehicle, name, parameters)
    if changed or reason == "unchanged" then return true end
    return false, reason
end

local function applyAction(vehicle, action, id, value, extra)
    if action == "component" or action == "resource" or action == "stress" or action == "defect" then
        return applyComponent(vehicle, action, id, value, extra)
    elseif action == "condition" then
        return applyCondition(vehicle, value)
    elseif action == "breakdown" or action == "removeBreakdown" then
        return applyBreakdown(vehicle, action, id, value)
    elseif action == "effect" or action == "removeEffect" or action == "clearEffects" then
        return applyEffect(vehicle, action, id, value, extra)
    elseif ADS_TestLabTools ~= nil and ADS_TestLabTools.apply ~= nil then
        return ADS_TestLabTools.apply(vehicle, action, id, value, extra)
    end
    return false, "Unknown test action."
end

local function validateRequest(request)
    for _, field in ipairs(REQUEST_FIELDS) do
        if type(request[field]) ~= "string" or #request[field] > REQUEST_LIMITS[field] then
            return false
        end
    end
    return request.action:match("^[%a][%w_]*$") ~= nil
end

local function handleRequest(request, player)
    if not validateRequest(request) then return false, "Invalid test request." end
    local vehicle = request.vehicle
    if vehicle == nil or not vehicle.isServer or not M.isTargetAllowed(vehicle, player) then
        return false, "The selected target is no longer available."
    end
    local success, ok, message = pcall(applyAction, vehicle, request.action, request.id, request.value, request.extra)
    if not success then
        Logging.error("ADS: Test Lab action '%s' failed: %s", request.action, tostring(ok))
        return false, "Test action failed. Check the game log."
    end
    return ok == true, message
end

function M.emptyNew()
    return Event.new(eventMt)
end

function M:writeStream(streamId, connection)
    streamWriteBool(streamId, self.isResult == true)
    streamWriteInt32(streamId, self.requestId)
    streamWriteBool(streamId, self.vehicle ~= nil)
    if self.vehicle ~= nil then NetworkUtil.writeNodeObject(streamId, self.vehicle) end
    if self.isResult then
        streamWriteBool(streamId, self.ok == true)
        streamWriteString(streamId, self.message or "")
    else
        for _, field in ipairs(REQUEST_FIELDS) do streamWriteString(streamId, self[field]) end
    end
end

function M:readStream(streamId, connection)
    self.isResult = streamReadBool(streamId)
    self.requestId = streamReadInt32(streamId)
    if streamReadBool(streamId) then self.vehicle = NetworkUtil.readNodeObject(streamId) end
    if self.isResult then
        self.ok = streamReadBool(streamId)
        local message = streamReadString(streamId)
        self.message = message ~= "" and message or nil
    else
        for _, field in ipairs(REQUEST_FIELDS) do self[field] = streamReadString(streamId) end
    end
    self:run(connection)
end

function M:run(connection)
    if connection == nil then return end
    if self.isResult then
        if connection:getIsServer() and ADS_TestLabDialog ~= nil then
            ADS_TestLabDialog.onResult(self.vehicle, self.ok, self.message, self.requestId)
        end
        return
    end
    if connection:getIsServer() or g_server == nil or g_currentMission == nil then return end

    local user = ADS_Utils.getConnectionUser(connection)
    local result = M.emptyNew()
    result.isResult, result.vehicle, result.requestId = true, self.vehicle, self.requestId
    if user ~= nil and user:getIsMasterUser() == true then
        result.ok, result.message = handleRequest(self, getConnectionPlayer(connection))
    else
        result.ok, result.message = false, "Administrator access required."
    end
    connection:sendEvent(result)
end

function M.execute(vehicle, action, id, value, extra)
    if not M.canUse() then return false, "Administrator access required." end
    local request = M.emptyNew()
    request.vehicle, request.action = vehicle, action
    request.id, request.value, request.extra = id or "", value or "", extra or ""
    if g_server ~= nil then return handleRequest(request, g_localPlayer) end
    if not validateRequest(request) then return false, "Invalid test request." end
    if not M.isTargetAllowed(vehicle, g_localPlayer) then return false, "The selected target is no longer available." end
    local connection = g_client ~= nil and g_client:getServerConnection() or nil
    if connection == nil then return false, "Server connection is unavailable." end
    lastRequestId = lastRequestId % 2147483647 + 1
    request.requestId = lastRequestId
    connection:sendEvent(request)
    return true, "pending", request.requestId
end

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(("%s: expected %s, got %s"):format(message, tostring(expected), tostring(actual)), 2)
    end
end

function Class(members) return {__index = members} end
Event = {new = function(mt) return setmetatable({}, mt) end}
function InitEventClass() end

local tokens, cursor = {}, 1
local function write(_, value) tokens[#tokens + 1] = value end
local function read()
    local value = tokens[cursor]
    cursor = cursor + 1
    return value
end
streamWriteBool, streamReadBool = write, read
streamWriteString, streamReadString = write, read
streamWriteInt32, streamReadInt32 = write, read
NetworkUtil = {writeNodeObject = write, readNodeObject = read}

function getWorldTranslation(node) return node.x or 0, node.y or 0, node.z or 0 end
local function synchronized() return true end
local function createVehicle(components, position)
    return {
        getIsSynchronized = synchronized,
        rootNode = position or {},
        isServer = true,
        spec_AdvancedDamageSystem = {components = components or {}, activeBreakdowns = {}, debugEffects = {}}
    }
end
local tractor = createVehicle({
    engine = {resource = 1, stress = 0},
    clutch = {resource = 1, stress = 0, installed = false}
})
local implement = createVehicle({bearing = {resource = 1, stress = 0}})
implement.spec_AdvancedDamageSystemImplement = implement.spec_AdvancedDamageSystem
implement.spec_AdvancedDamageSystem = nil
implement.getRootVehicle = function() return tractor end
local unrelated = createVehicle({})
local far = createVehicle({engine = {resource = 1}}, {x = 16})
local engine = tractor.spec_AdvancedDamageSystem.components.engine
local clutch = tractor.spec_AdvancedDamageSystem.components.clutch
local bearing = implement.spec_AdvancedDamageSystemImplement.components.bearing
local tyre = {resource = 1}
tractor.spec_AdvancedDamageSystem.tyres = {byId = {tyre = {state = tyre}}}

local function getSpec(vehicle)
    return vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
end
local player = {
    getCurrentVehicle = function(self) return self.currentVehicle end,
    getPosition = function() return 0, 0, 0 end
}
local clientRequests, serverResults, receivedResults = {}, {}, {}
local serverConnection = {
    getIsServer = function() return true end,
    sendEvent = function(_, event) clientRequests[#clientRequests + 1] = event end
}
local clientConnection = {
    getIsServer = function() return false end,
    sendEvent = function(_, event) serverResults[#serverResults + 1] = event end
}
local authorized, headless = true, false
ADS_Utils = {
    isHeadlessServer = function() return headless end,
    getConnectionUser = function(connection)
        assertEqual(connection, clientConnection, "remote requester")
        return {getIsMasterUser = function() return authorized end}
    end
}
ADS_VehicleSetup = {
    isLocalAdmin = function() return g_server ~= nil or g_currentMission.isMasterUser == true end
}
ADS_ImplementState = {
    isSupportedImplement = function(vehicle) return vehicle == implement end,
    isSupportedFrontLoader = function() return false end
}
local resourceUpdates, componentDirty, effectInvalidations = 0, 0, 0
ADS_Components = {
    getComponentDefinition = function(id) return {id = id} end,
    getStressFailureModes = function(_, component, includeActive)
        assert(includeActive)
        if component.id == "engine" then return {"ENGINE_FAILURE", "UNAVAILABLE_FAILURE"} end
        if component.id == "bearing" then return {"BREAKDOWN"} end
        return {}
    end,
    getComponentState = function(vehicle, id)
        local spec = getSpec(vehicle)
        local mountedTyre = spec.tyres ~= nil and spec.tyres.byId[id] or nil
        return mountedTyre ~= nil and mountedTyre.state or spec.components[id]
    end,
    isComponentInstalled = function(vehicle, id)
        local state = getSpec(vehicle).components[id]
        return state ~= nil and state.installed ~= false
    end,
    recalculateSystemResources = function() resourceUpdates = resourceUpdates + 1 end,
    raiseDirty = function() componentDirty = componentDirty + 1 end,
    setComponentDefect = function(vehicle, id, defective)
        getSpec(vehicle).components[id].defect = defective
        ADS_Components.raiseDirty(vehicle)
        return true
    end
}
local effectSchema = {
    canonicalByLowerName = {value = "value", duration = "duration", optionalamount = "optionalAmount"},
    positional = {"value", "duration", "optionalAmount"},
    optional = {optionalAmount = true}
}
ADS_VehiclePerformance = {
    invalidateResolvedEffects = function() effectInvalidations = effectInvalidations + 1 end,
    getConditionDefinitionByNameOrId = function(id)
        if id == "BREAKDOWN" then return id, {componentId = "bearing"} end
        if id == "ENGINE_FAILURE" or id == "UNAVAILABLE_FAILURE" or id == "ENGINE_STATE" or id == "ENGINE_SEIZURE" then
            return id, {componentId = "engine"}
        end
    end,
    getActiveBreakdowns = function(vehicle) return getSpec(vehicle).activeBreakdowns end,
    addBreakdown = function(vehicle, id, options)
        if id == "UNAVAILABLE_FAILURE" then return false end
        getSpec(vehicle).activeBreakdowns[id] = options
        return true
    end,
    removeBreakdown = function(vehicle, id) getSpec(vehicle).activeBreakdowns[id] = nil end,
    setBreakdownProgress = function(vehicle, id, progress, immediate)
        assertEqual(immediate, true, "breakdown lifecycle updated immediately")
        getSpec(vehicle).activeBreakdowns[id].breakdownProgress = progress
        return true
    end,
    getEffectDefinition = function(id)
        if id == "EFFECT" then return id, {domain = "implement"} end
    end,
    getEffectParameterSchema = function() return effectSchema end,
    setDebugEffect = function(vehicle, id, parameters)
        getSpec(vehicle).debugEffects[id] = parameters
        return true
    end,
    clearDebugEffects = function(vehicle) getSpec(vehicle).debugEffects = {} end,
    removeDebugEffect = function(vehicle, id)
        local effects = getSpec(vehicle).debugEffects
        local removed = effects[id] ~= nil
        effects[id] = nil
        return removed
    end
}
ADS_TestLabTools = {
    apply = function(vehicle, action, id, value, extra)
        if action ~= "testExtension" then return false, "Unknown test action." end
        assertEqual(vehicle, tractor, "extension receives authoritative target")
        return true, table.concat({id, value, extra}, "|")
    end
}
ADS_TestLabDialog = {
    onResult = function(vehicle, ok, reason, requestId)
        receivedResults[#receivedResults + 1] = {vehicle = vehicle, ok = ok, reason = reason, requestId = requestId}
    end
}
g_currentMission = {missionDynamicInfo = {isMultiplayer = false}, connectionsToPlayer = {[clientConnection] = player}}
g_localPlayer = player
g_server = {}

dofile("scripts/events/ADS_TestLabEvent.lua")
local lab = ADS_TestLabEvent

local function deliver(event, sender)
    tokens, cursor = {}, 1
    event:writeStream(1)
    lab.emptyNew():readStream(1, sender)
    assertEqual(cursor, #tokens + 1, "packet reader and writer agree")
end

assert(lab.canUse(), "single-player access")
headless = true
assert(not lab.canUse(), "no dedicated server UI")
headless = false
assert(lab.isTargetAllowed(tractor, player), "nearby when on foot")
assert(not lab.isTargetAllowed(far, player), "outside the range on foot")
far.rootNode = {x = 12, y = 9}
assert(lab.isTargetAllowed(far, player), "15 metre boundary is inclusive")
far.rootNode = {x = 12, y = 10}
assert(not lab.isTargetAllowed(far, player), "height counts toward distance")
player.currentVehicle = tractor
assert(lab.isTargetAllowed(implement, player), "attached implement while seated")
assert(not lab.isTargetAllowed(unrelated, player), "unrelated nearby vehicle while seated")
player.userId = 3
tractor.getPassengerSeatIndexByPlayer = function(_, userId)
    if userId == 3 then return 1 end
end
assert(not lab.isTargetAllowed(tractor, player), "passenger does not control the vehicle")
tractor.getPassengerSeatIndexByPlayer = nil
assert(lab.execute(tractor, "resource", "engine", "0.5"))
assertEqual(engine.resource, 0.5, "resource changed")
assertEqual(resourceUpdates, 1, "system condition recalculated")
assertEqual(effectInvalidations, 1, "wear effects invalidated")
assert(lab.execute(tractor, "resource", "engine", "0.5"))
assertEqual(resourceUpdates, 1, "unchanged resource skips recalculation")
assert(not lab.execute(tractor, "resource", "engine", "1e999"), "non-finite resource rejected")
assert(not lab.execute(tractor, "resource", "clutch", "0.2"), "dismantled component cannot be edited")
assert(lab.execute(tractor, "condition", nil, "0.6"))
assertEqual(engine.resource, 0.6, "condition applies to installed parts")
assertEqual(clutch.resource, 1, "dismantled component preserved")
assert(lab.execute(implement, "stress", "bearing", "0.2"))
assertEqual(bearing.stress, 0.2, "implement stress changed")
assert(lab.execute(implement, "defect", "bearing", "true"))
assertEqual(bearing.defect, true, "implement defect changed")
assertEqual(componentDirty, 4, "component changes marked dirty")
assert(not lab.execute(implement, "defect", "bearing", "yes"))
assert(not lab.execute(tractor, "breakdown", "BREAKDOWN", "0.2"), "failure owner must be installed")
assert(lab.execute(implement, "breakdown", "BREAKDOWN", "0.2"))
assert(lab.execute(implement, "breakdown", "BREAKDOWN", "0.9"))
assertEqual(getSpec(implement).activeBreakdowns.BREAKDOWN.breakdownProgress, 0.9, "breakdown updated")
assert(lab.execute(implement, "removeBreakdown", "BREAKDOWN"))
assertEqual(getSpec(implement).activeBreakdowns.BREAKDOWN, nil, "breakdown removed")
assertEqual(bearing.stress, 0, "removal resets stress so the failure cannot immediately recur")
assertEqual(componentDirty, 5, "stress reset marked dirty")

local activeBreakdowns = getSpec(tractor).activeBreakdowns
local resourcesBeforeBatch = resourceUpdates
assert(lab.execute(tractor, "component", "engine", "0.4", "stress=0.11 defect=true failure=ENGINE_FAILURE progress=0"))
assertEqual(engine.resource, 0.4, "resource committed with the batch")
assertEqual(engine.stress, 0.11, "stress committed with the batch")
assertEqual(engine.defect, true, "defect committed with the batch")
assertEqual(activeBreakdowns.ENGINE_FAILURE.breakdownProgress, 0, "breakdown can be added at zero progress")
assertEqual(resourceUpdates, resourcesBeforeBatch + 1, "batch recalculates resources once")

local dirtyBeforeRejections = componentDirty
local function assertRejectedEdit(id, value, extra, message)
    assert(not lab.execute(tractor, "component", id, value, extra), message)
    assertEqual(engine.resource, 0.4, "rejected batch preserves resource")
    assertEqual(engine.stress, 0.11, "rejected batch preserves stress")
    assertEqual(engine.defect, true, "rejected batch preserves defect")
    assertEqual(activeBreakdowns.ENGINE_FAILURE.breakdownProgress, 0, "rejected batch preserves breakdown")
    assertEqual(componentDirty, dirtyBeforeRejections, "rejected batch leaves no dirty flag")
end
assertRejectedEdit("engine", "1.1", "failure=ENGINE_FAILURE progress=0.5", "out-of-range resource rejects the batch")
assertRejectedEdit("engine", "0.2", "stress=1e999 defect=false", "non-finite stress rejects the batch")
assertRejectedEdit("engine", "0.2", "stress=0 defect=no", "invalid boolean rejects the batch")
assertRejectedEdit("engine", "0.2", "stress=0 stress=1", "duplicate assignment rejects the batch")
assertRejectedEdit("engine", "0.2", "unsupported=1", "unknown field rejects the batch")
assertRejectedEdit("engine", "0.2", "failure=ENGINE_FAILURE", "a failure edit requires progress")
assertRejectedEdit("engine", "0.2", "progress=0.5", "a progress edit requires a failure")
assertRejectedEdit("engine", "0.2", "defect=false failure=ENGINE_FAILURE progress=-1", "invalid progress rejects the batch")
assertRejectedEdit("engine", "0.2", "defect=false failure=BREAKDOWN progress=0.5", "failure must match the selected part")
assertRejectedEdit("engine", "0.2", "defect=false failure=ENGINE_STATE progress=0.5", "runtime states do not belong in part edits")
assertRejectedEdit("engine", "0.2", "defect=false failure=ENGINE_SEIZURE progress=0.5", "condition-triggered faults cannot be added via stress controls")
assertRejectedEdit("engine", "0.2", "defect=false failure=UNAVAILABLE_FAILURE progress=0.5", "core refusal rejects the batch")
assertRejectedEdit("engine", "0.2", "failure=UNAVAILABLE_FAILURE progress=remove", "inactive failure removal rejects the batch")
assertRejectedEdit("clutch", "0.2", "stress=0", "dismantled part cannot be edited")
activeBreakdowns.ENGINE_FAILURE.componentId = "clutch"
assertRejectedEdit("engine", "0.2", "failure=ENGINE_FAILURE progress=0.5", "actual breakdown owner overrides registry fallback")
assertRejectedEdit("engine", "0.2", "failure=ENGINE_FAILURE progress=remove", "cannot remove another part's breakdown")
activeBreakdowns.ENGINE_FAILURE.componentId = "engine"

assert(lab.execute(tractor, "component", "engine", "", "defect=false failure=ENGINE_FAILURE progress=0.8"))
assertEqual(engine.resource, 0.4, "omitted resource is preserved")
assertEqual(engine.stress, 0.11, "omitted stress is preserved when editing progress")
assertEqual(engine.defect, false, "explicit false clears a defect")
assertEqual(activeBreakdowns.ENGINE_FAILURE.breakdownProgress, 0.8, "existing failure progress changed")
assert(lab.execute(tractor, "component", "engine", "", "failure=ENGINE_FAILURE progress=remove stress=0.03"))
assertEqual(engine.stress, 0.03, "explicit stress survives removal")
assertEqual(activeBreakdowns.ENGINE_FAILURE, nil, "selected failure removed")
assert(lab.execute(tractor, "component", "engine", "", "failure=ENGINE_FAILURE progress=0.5"))
assert(lab.execute(tractor, "component", "engine", "", "failure=ENGINE_FAILURE progress=remove"))
assertEqual(engine.stress, 0, "omitted stress cleared on removal")
assert(lab.execute(tractor, "component", "tyre", "0.6"))
assertEqual(tyre.resource, 0.6, "tyre batch changes resource")
assert(not lab.execute(tractor, "component", "tyre", "0.1", "defect=false"), "unsupported tyre edit rejected")
assertEqual(tyre.resource, 0.6, "rejected tyre batch preserves resource")

assert(not lab.execute(tractor, "effect", "EFFECT", "1", "duration=500"), "wrong effect domain rejected")
assert(not lab.execute(implement, "effect", "EFFECT", "1"), "required effect parameter enforced")
assert(not lab.execute(implement, "effect", "EFFECT", "1", "duration=1e999"), "non-finite parameter rejected")
assert(not lab.execute(implement, "effect", "EFFECT", "1", "duration=500 value=0"), "duplicate value rejected")
assert(not lab.execute(implement, "effect", "EFFECT", "1", "duration=500 other=1"), "unknown parameter rejected")
assert(lab.execute(implement, "effect", "EFFECT", "1", "Duration=500 optionalAmount=2"))
assertEqual(getSpec(implement).debugEffects.EFFECT.duration, 500, "canonical parameter validated")
assertEqual(getSpec(implement).debugEffects.EFFECT.optionalAmount, 2, "optional parameter validated")
assert(lab.execute(implement, "removeEffect", "EFFECT"))
assert(lab.execute(implement, "effect", "EFFECT", "0.4", "duration=100"))
assert(lab.execute(implement, "clearEffects"))
assertEqual(next(getSpec(implement).debugEffects), nil, "temporary effects cleared")
assert(lab.execute(implement, "clearEffects"), "clearing effects twice succeeds")
local extensionOk, extensionResult = lab.execute(tractor, "testExtension", "a", "b", "c")
assert(extensionOk)
assertEqual(extensionResult, "a|b|c", "extension arguments and result forwarded")

-- A remote client sends the selected implement. Switching/detaching it
-- before server receipt invalidates the target even though the client sent it.
g_currentMission.missionDynamicInfo.isMultiplayer = true
g_currentMission.isMasterUser = true
g_client = {getServerConnection = function() return serverConnection end}
g_server = nil
local sent, pending, requestId = lab.execute(implement, "component", "bearing", "0.7",
    "stress=0.04 defect=false failure=BREAKDOWN progress=0.1")
assert(sent)
assertEqual(pending, "pending", "remote action stays pending")
assert(type(requestId) == "number", "remote request has a correlation ID")
assertEqual(bearing.resource, 1, "client does not mutate target")
assertEqual(bearing.stress, 0, "client does not mutate stress")
assertEqual(bearing.defect, true, "client does not mutate defect")
assertEqual(#clientRequests, 1, "one request sent")
assert(not lab.execute(implement, "resource", "bearing", string.rep("a", 129)))
assertEqual(#clientRequests, 1, "oversized value is never sent")

g_server = {}
authorized = false
deliver(clientRequests[1], clientConnection)
assertEqual(bearing.resource, 1, "non-admin request rejected")
assertEqual(serverResults[1].ok, false, "non-admin receives rejection")
authorized = true
implement.getRootVehicle = function() return implement end
deliver(clientRequests[1], clientConnection)
assertEqual(bearing.resource, 1, "detached target rechecked")
assertEqual(serverResults[2].ok, false, "stale target receives rejection")
implement.getRootVehicle = function() return tractor end
deliver(clientRequests[1], serverConnection)
assertEqual(#serverResults, 2, "wrong request direction ignored")
deliver(clientRequests[1], clientConnection)
assertEqual(bearing.resource, 0.7, "admin mutation applied to explicit target")
assertEqual(bearing.stress, 0.04, "combined stress applied on the server")
assertEqual(bearing.defect, false, "combined defect applied on the server")
assertEqual(getSpec(implement).activeBreakdowns.BREAKDOWN.breakdownProgress, 0.1, "combined breakdown applied on the server")
assertEqual(serverResults[3].ok, true, "successful request receives acknowledgement")
deliver(serverResults[3], clientConnection)
assertEqual(#receivedResults, 0, "client cannot forge an acknowledgement")
g_server = nil
deliver(serverResults[3], serverConnection)
assertEqual(receivedResults[1].vehicle, implement, "acknowledgement identifies target")
assertEqual(receivedResults[1].ok, true, "client receives success")
assertEqual(receivedResults[1].reason, nil, "empty success message restored as nil")
assertEqual(receivedResults[1].requestId, requestId, "acknowledgement echoes correlation ID")
local _, _, nextRequestId = lab.execute(implement, "resource", "bearing", "0.8")
assert(nextRequestId ~= requestId, "subsequent requests have a different correlation ID")

-- An empty primary value must not drop the grouped consumable changes.
local payload = "level=1.25 quality=0.305 tier=LIZARD"
local received
ADS_TestLabTools.apply = function(target, action, id, value, extra)
    assert(target == tractor and action == "consumables" and id == "motorOil" and value == "")
    received = extra
    return true
end
local accepted, _, editId = lab.execute(tractor, "consumables", "motorOil", "", payload)
assert(accepted and received == nil)
g_server = {}
deliver(clientRequests[#clientRequests], clientConnection)
assertEqual(received, payload, "all edited fields arrive in the same request")
assertEqual(serverResults[#serverResults].requestId, editId, "grouped edit acknowledged")

print("ADS_TestLabEventTest passed")

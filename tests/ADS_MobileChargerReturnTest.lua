-- R returns a connected tool through the native holder transfer: stop power
-- on the server, restore both clamps, and remove extended leads on clients.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
local M, key = adsHandTools, "spec_ADS_TEST.adsHandTools"
local visible, deleted, clears, broadcasts = {}, {}, {}, {}
setVisibility = function(node, value) visible[node] = value end
Utils = {
    prependedFunction = function(original, before)
        return function(...) before(...); return original(...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end,
    overwrittenFunction = function(original, replacement)
        return function(self, ...) return replacement(self, original, ...) end
    end
}
VehicleConfigurationDataMaterial = { onLoadFinished = function() end }
HandToolHolderActivatable = { run = function() end }
HandToolHolder = {
    onSpawnedHandToolLoaded = function() end,
    onFinishedLoading = function() end,
    setPlayerInRange = function(holder, value) holder.isPlayerInRange = value end,
    onDropHandTool = function(holder) local tool = holder.tool; holder.tool = nil; return tool end,
    onPickupHandTool = function(holder, tool)
        if holder.reject then return false end
        holder.tool = tool
        return true
    end,
    getHandTool = function(holder) return holder.tool end,
    getSpawnsHandTool = function(holder) return holder.spawnedTool ~= nil end,
    getSpawnedHandTool = function(holder) return holder.spawnedTool end
}
M.installToolBoxColorHooks()
ADS_Cables = { deleteCable = function(cable) deleted[cable] = true end }
ADS_Electrical = { clearMobileChargerConnection = function(vehicle, source)
    clears[#clears + 1] = {vehicle, source}
    assert(vehicle.spec_AdvancedDamageSystem.externalPowerConnection.object == source)
    vehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil
end }
ADS_JumperCablesEvent = { broadcastState = function(tool, state, _, a, b)
    broadcasts[#broadcasts + 1] = { tool = tool, state = state, a = a, b = b }
end }
g_server = {}
local function newCharger(server, client, firstNode)
    local vehicle = { spec_AdvancedDamageSystem = {} }
    local spec = { shown = {}, storedLeads = firstNode, clipPoint = {} }
    local charger = { isServer = server, isClient = client,
        ["spec_ADS_TEST.adsMobileCharger"] = spec,
        raiseActive = function(self) self.wakes = (self.wakes or 0) + 1 end }
    local holder = setmetatable({ parent = charger }, { __index = HandToolHolder })
    local toolSpec = { toolKind = "jumperCables", isMobileChargerCables = true,
        connectedVehicleA = vehicle, leftPairNode = firstNode+1, rightPairNode = firstNode+2 }
    local tool = { isServer = server, isClient = client, [key] = toolSpec,
        spec_tethered = { attachedHolder = holder },
        applyJumperCablesState = M.applyJumperCablesState }
    vehicle.spec_AdvancedDamageSystem.externalPowerConnection = { kind = "mobileCharger", object = charger }
    holder.spawnedTool = tool
    local pos, neg = {}, {}
    spec.cables = { tool = tool, ropes = { pos = pos, neg = neg } }
    return holder, tool, vehicle, spec, pos, neg
end

-- A rejected store and a foreign holder must not affect the connection.
local holder, tool, vehicle, spec, pos, neg = newCharger(true, true, 10)
holder.reject = true
assert(holder:onPickupHandTool(tool) == false)
assert(#clears == 0 and #broadcasts == 0 and tool[key].connectedVehicleA == vehicle)
assert(spec.cables ~= nil and not deleted[pos], "failed storage leaves live cables intact")
local foreign = setmetatable({ parent = {} }, { __index = HandToolHolder })
assert(foreign:onPickupHandTool(tool))
assert(#clears == 0 and tool[key].connectedVehicleA == vehicle, "only the tethered holder ends charging")

holder.reject = false
assert(holder:onPickupHandTool(tool) == true, "preserve native successful return")
assert(#clears == 1 and clears[1][1] == vehicle and clears[1][2] == holder.parent)
assert(vehicle.spec_AdvancedDamageSystem.externalPowerConnection == nil, "return stops electrical support")
assert(tool[key].connectedVehicleA == nil and tool[key].connectedVehicleB == nil)
assert(#broadcasts == 1 and broadcasts[1].state == "jumperStored" and broadcasts[1].a == nil and broadcasts[1].b == nil,
    "server broadcasts the cleared state")
assert(visible[11] and visible[12] and visible[10], "both clamps and stored leads are visible")
assert(spec.cables == nil and spec.clipPoint == nil and deleted[pos] and deleted[neg], "both extended leads are removed")
assert(holder:onPickupHandTool(tool) and #clears == 1 and #broadcasts == 1, "repeated notifications are idempotent")

-- Connected client: native storage restores presentation, but only the server
-- can end the electrical connection and publish the synchronized tool state.
g_server = nil
local clientHolder, clientTool, clientVehicle, clientSpec, cp, cn = newCharger(false, true, 20)
assert(clientHolder:onPickupHandTool(clientTool))
assert(#clears == 1 and #broadcasts == 1 and clientTool[key].connectedVehicleA == clientVehicle)
assert(not visible[21] and not visible[22] and not visible[20] and not deleted[cp] and not deleted[cn],
    "client retains connected presentation until the server acknowledges a manual return")
M.applyJumperCablesState(clientTool, "jumperStored", nil, nil, nil)
ADS_MobileCharger.onHolderChanged(clientHolder)
assert(clientTool[key].connectedVehicleA == nil and visible[21] and visible[22], "server acknowledgement restores clamps")
assert(visible[20] and deleted[cp] and deleted[cn], "acknowledged return removes extended leads")

-- Dedicated server has no meshes to update; the same holder hook still
-- disconnects power and synchronizes the result for connected clients.
g_server = {}
local dedicatedHolder, dedicatedTool, dedicatedVehicle = newCharger(true, false, 30)
assert(dedicatedHolder:onPickupHandTool(dedicatedTool))
assert(#clears == 2 and #broadcasts == 2 and dedicatedTool[key].connectedVehicleA == nil)
assert(dedicatedVehicle.spec_AdvancedDamageSystem.externalPowerConnection == nil)

-- Other hand tools retain their normal holder results and state.
local ordinary = { [key] = { toolKind = "jumperCables", connectedVehicleA = vehicle } }
assert(foreign:onPickupHandTool(ordinary))
assert(ordinary[key].connectedVehicleA == vehicle and #clears == 2)
-- Successful connection frees the player through a native holder transfer.
-- The synchronous store callback must preserve power and extended leads.
local parkedHolder, parkedTool, parkedVehicle, parkedSpec, pp, pn = newCharger(true, true, 40)
parkedVehicle.rootNode, parkedHolder.parent.rootNode = 100, 101
parkedVehicle.getDistanceToNode = function() return 1 end
local player = { rootNode = 102, currentHandTool = parkedTool, carriedHandTools = {parkedTool} }
parkedTool.carryingPlayer = player
parkedTool.getCarryingPlayer = function(self) return self.carryingPlayer end
parkedTool.raiseActive = function() end
parkedTool[key].isActive = true
parkedTool[key].activateActionEventId = 7
local registered = true
g_inputBinding = { setActionEventText = function() end }
local transfers = 0
parkedTool.setHolder = function(self, destination)
    transfers = transfers + 1
    assert(destination == parkedHolder)
    player.currentHandTool, player.carriedHandTools = nil, {}
    M.onHeldEnd(self)
    self.carryingPlayer, registered = nil, false
    assert(destination:onPickupHandTool(self))
end
entityExists = function() return true end
getWorldTranslation = function() return 0, 0, 0 end
MathUtil = { vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end }
ADS_Electrical.isValidMobileChargerTarget = function() return true end
ADS_Electrical.establishMobileChargerConnection = function(target, charger)
    target.spec_AdvancedDamageSystem.externalPowerConnection = { kind = "mobileCharger", object = charger }
    return true
end
parkedTool[key].connectedVehicleA = nil
parkedVehicle.spec_AdvancedDamageSystem.externalPowerConnection = nil
local beforeClears, beforeBroadcasts = #clears, #broadcasts
assert(M.handleJumperCablesActionServer(parkedTool, "jumperInteract", parkedVehicle))
assert(transfers == 1 and player.currentHandTool == nil and #player.carriedHandTools == 0)
assert(not registered and not parkedTool[key].isActive, "native transfer removes connect input and held state")
assert(parkedTool[key].connectedVehicleA == parkedVehicle and #clears == beforeClears)
assert(parkedVehicle.spec_AdvancedDamageSystem.externalPowerConnection.object == parkedHolder.parent)
assert(parkedTool[key].parkingChargerCables == nil, "temporary callback guard is never retained")
assert(not visible[41] and not visible[42] and not visible[40])
assert(parkedSpec.cables ~= nil and not deleted[pp] and not deleted[pn])
assert(#broadcasts == beforeBroadcasts + 1 and broadcasts[#broadcasts].state == "jumperConnected")

-- No carrier remains for the stock tether's position checks or vehicle-entry
-- callbacks; the engine must still be checked in game after a script reload.
assert(parkedTool:getCarryingPlayer() == nil, "no carrier remains to trigger entered-vehicle callbacks")

-- Taking them again from the charger ends power on the server and retains
-- the native drop return value for the normal pickup flow.
assert(parkedHolder:onDropHandTool(parkedTool) == parkedTool)
assert(#clears == beforeClears + 1 and parkedTool[key].connectedVehicleA == nil)
assert(parkedVehicle.spec_AdvancedDamageSystem.externalPowerConnection == nil)
assert(broadcasts[#broadcasts].state == "jumperDisconnected")
assert(visible[41] and visible[42], "taking clamps restores their hand meshes")

-- An observer's native holder callback must never disconnect server power.
local observerHolder, observerTool, observerVehicle = newCharger(false, true, 50)
observerHolder.tool = observerTool
local clearsBeforeObserver = #clears
assert(observerHolder:onDropHandTool(observerTool) == observerTool)
assert(#clears == clearsBeforeObserver and observerTool[key].connectedVehicleA == observerVehicle)
-- The same successful connection parks possession on a dedicated server,
-- without relying on the owner's apply-state callback or any client meshes.
local serverHolder, serverTool, serverVehicle = newCharger(true, false, 60)
serverHolder.parent.rootNode, serverVehicle.rootNode = 110, 111
serverVehicle.getDistanceToNode = function() return 1 end
serverTool.getCarryingPlayer = function() return {rootNode = 112} end
serverTool.raiseActive = function() end
local serverTransfers = 0
serverTool.setHolder = function(self, destination)
    serverTransfers = serverTransfers + 1
    assert(destination == serverHolder and destination:onPickupHandTool(self))
end
serverTool[key].connectedVehicleA = nil
local clearsBeforeServer = #clears
assert(M.handleJumperCablesActionServer(serverTool, "jumperInteract", serverVehicle))
assert(serverTransfers == 1 and serverHolder:getHandTool() == serverTool)
assert(serverTool[key].connectedVehicleA == serverVehicle and #clears == clearsBeforeServer)

-- The native holder stores the spawned tool during load, including the shop
-- preview. BS 140 displays its integrated clamps until that tool is taken.
local portableHolder, portableTool = newCharger(true, true, 70)
portableHolder.parent.typeName = "ADS_TEST.adsPortableCharger"
portableTool[key].connectedVehicleA = nil
assert(portableHolder:onPickupHandTool(portableTool))
assert(visible[70] and visible[71] == false and visible[72] == false, "only the integrated clamps show at rest")
assert(portableHolder:onDropHandTool(portableTool) == portableTool)
assert(visible[70] == false and visible[71] and visible[72], "taking the tool swaps the clamp meshes immediately")
assert(portableHolder:onPickupHandTool(portableTool))
assert(visible[70] and visible[71] == false and visible[72] == false, "return restores the integrated clamps")

local headlessHolder, headlessTool = newCharger(true, true, 80)
headlessHolder.parent.typeName = "ADS_TEST.adsPortableCharger"
headlessTool[key].connectedVehicleA = nil
g_dedicatedServer = {}
assert(headlessHolder:onPickupHandTool(headlessTool) and headlessHolder:onDropHandTool(headlessTool) == headlessTool)
assert(visible[80] == nil and visible[81] == nil and visible[82] == nil, "dedicated hosts skip clamp presentation")
g_dedicatedServer = nil
print("ADS_MobileChargerReturnTest: PASS")

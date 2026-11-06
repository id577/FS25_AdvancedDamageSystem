-- R returns a connected tool through the native holder transfer: stop power
-- on the server, restore both clamps, and remove extended leads on clients.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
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
assert(visible[21] and visible[22] and visible[20] and deleted[cp] and deleted[cn])
M.applyJumperCablesState(clientTool, "jumperStored", nil, nil, nil)
assert(clientTool[key].connectedVehicleA == nil and visible[21] and visible[22], "server acknowledgement retains the restored clamps")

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
print("ADS_MobileChargerReturnTest: PASS")

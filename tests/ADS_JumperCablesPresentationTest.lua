-- Ordinary jump leads follow each connected chassis or free clamp, on
-- observers as well as the owner, without changing electrical/network state.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_Cables.lua")
dofile("scripts/items/ADS_HandTools.lua")
dofile("scripts/items/ADS_CanisterHandTool.lua")
local M, key = adsHandTools, "spec_ADS_TEST.adsHandTools"
local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
local nodes, nextNode, visible = {}, 0, {}
local function node(name, parent, x, y, z)
    nextNode = nextNode + 1
    nodes[nextNode] = { name = name, children = {}, x = x or 0, y = y or 0, z = z or 0 }
    if parent ~= nil then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
getName = function(id) return nodes[id].name end
getNumOfChildren = function(id) return #nodes[id].children end
getChildAt = function(id, index) return nodes[id].children[index + 1] end
entityExists = function(id) return nodes[id] ~= nil end
localToWorld = function(id, x, y, z)
    local n = nodes[id]
    return n.x + x, n.y + y, n.z + z
end
worldToLocal = function(id, x, y, z)
    local n = nodes[id]
    return x - n.x, y - n.y, z - n.z
end
localDirectionToWorld = function(_, x, y, z) return x, y, z end
setVisibility = function(id, value) visible[id] = value end
local function near(a, b) assert(math.abs(a-b) < 1e-8, string.format("expected %g, got %g", b, a)) end
local root = node("jumperCables")
local left, right = node("leftPair", root), node("rightPair", root)
local stowed = node("stowedLeads", root)
local clamps = {}
for _, data in ipairs({ {"aRedLeft", left}, {"aBlackLeft", left},
    {"aRedRight", right}, {"aBlackRight", right} }) do
    local clamp = node(data[1], data[2])
    clamps[data[1]] = node("cableEnd", clamp, nextNode, 1, 2)
end
local spec = { toolKind = "jumperCables", leftPairNode = left, rightPairNode = right }
local wakes = 0
local tool = { rootNode = root, isClient = true, [key] = spec,
    raiseActive = function() wakes = wakes + 1 end }
tool.configFileName = "objects/jumperCables/jumperCablesHand.xml"
M.onPostLoad(tool)
assert(spec.stowedLeads == stowed and visible[stowed], "free leads are visible on pickup")
spec.leftPairNode, spec.rightPairNode = left, right
local created, deleted = {}, {}
ADS_Cables.createCable = function(options)
    assert(options.getStart() ~= nil and options.getEnd() ~= nil)
    created[#created + 1] = options
    return options
end
ADS_Cables.deleteCable = function(cable) deleted[cable] = true end
local function vehicle(x)
    local object = { rootNode = node("vehicle", nil, x, 0, 0), size = { height = 3 } }
    object.components = { {node = object.rootNode}, {node = node("chassis")} }
    return object
end
local a, b, c = vehicle(10), vehicle(20), vehicle(30)
local probes = 0
CollisionFlag = { VEHICLE = 65536 }
raycastAll = function(x, y, z, dx, dy, dz, length, callback, target, mask)
    probes = probes + 1
    assert(mask == CollisionFlag.VEHICLE and dy == 1)
    target[callback](target, root, x, 0.1, z, 0.1) -- unrelated collider
    target[callback](target, target.vehicle.components[2].node, x, 0.6, z, 1.1)
end
local function apply(first, second)
    M.applyJumperCablesState(tool, "jumperSelected", nil, first, second)
    if not spec.isMobileChargerCables then
        assert(visible[stowed] == (first == nil and second == nil), "only show loose leads with both ends free")
    end
end
apply(nil, nil)
assert(#created == 0, "disconnected clamps do not create ropes")
g_currentModName = nil -- callbacks use the captured specialization key
apply(a, nil)
assert(#created == 2 and not visible[left] and visible[right])
local red, black = spec.jumperRopes.pos, spec.jumperRopes.neg
assert(red.adaptive and red.startLeadLength == cfg.CABLE_END_LEAD_LENGTH)
assert(red.endLeadLength == cfg.CABLE_END_LEAD_LENGTH)
assert(probes == 1, "both colours share one cached underbody probe")
local x, y, z = red.getStart()
near(x, 10 + cfg.CLIP_SPREAD); near(y, 0.6 - cfg.CLIP_CLEARANCE); near(z, 0)
local nx = black.getStart()
near(nx, 10 - cfg.CLIP_SPREAD)
x, y, z = red.getEnd()
near(x, nodes[clamps.aRedRight].x); near(y, 1); near(z, 2)
local dx, dy, dz = red.getStartDirection()
assert(dx == 0 and dy == -1 and dz == 0, "connected lead leaves the underbody downwards")
dx, dy, dz = red.getEndDirection()
near(dx, cfg.CLAMP_EXIT_DIRECTION[1]); near(dy, cfg.CLAMP_EXIT_DIRECTION[2])
nodes[clamps.aRedRight].x = 40
near(red.getEnd(), 40)
local ignoredA, ignoredB = red.getFloorIgnoreObjects()
assert(ignoredA == a and ignoredB == nil)
apply(a, b)
assert(#created == 2 and not visible[left] and not visible[right], "connecting reuses ropes")
x, y = red.getEnd()
near(x, 20 + cfg.CLIP_SPREAD); near(y, 0.6 - cfg.CLIP_CLEARANCE)
assert(probes == 2)
ignoredA, ignoredB = red.getFloorIgnoreObjects()
assert(ignoredA == a and ignoredB == b, "neither chassis may become the floor")
nodes[a.rootNode].x, nodes[b.rootNode].x = 12, 24
near(red.getStart(), 12 + cfg.CLIP_SPREAD); near(red.getEnd(), 24 + cfg.CLIP_SPREAD)
assert(probes == 2, "moving vehicles reuse vehicle-local anchors")
M.onUpdate(tool, 100) -- no local owner/isActive: dropped tool or observer
assert(wakes >= 3 and #created == 2 and not deleted[red])
apply(nil, b)
assert(visible[left] and not visible[right])
near(red.getStart(), nodes[clamps.aRedLeft].x)
near(red.getEnd(), 24 + cfg.CLIP_SPREAD)
apply(c, b)
near(red.getStart(), 30 + cfg.CLIP_SPREAD)
assert(probes == 3, "replacement vehicle gets a fresh anchor")
apply(nil, nil)
assert(spec.jumperRopes == nil and spec.jumperClipPoints == nil)
assert(deleted[red] and deleted[black] and visible[left] and visible[right])
apply(nil, b)
assert(#created == 4, "B alone also creates both leads")
red, black = spec.jumperRopes.pos, spec.jumperRopes.neg
M.onDelete(tool)
assert(deleted[red] and deleted[black], "deleting a connected tool cleans up both ropes")
local count = #created
tool.isClient = false
apply(a, b)
assert(#created == count, "dedicated server creates no visual nodes")
tool.isClient, spec.isMobileChargerCables = true, true
apply(a, nil)
assert(#created == count, "mobile charger keeps ownership of its own leads")

-- Joining observers resolve both ends even when a vehicle has yet to stream in.
spec.isMobileChargerCables, spec.isPhysicalJumperCables = false, true
apply(a, b)
local data, objects = {}, {[11] = a}
streamWriteBool = function(_, value) data[#data + 1] = value; return value end
streamReadBool = function() return table.remove(data, 1) end
NetworkUtil = {
    writeNodeObject = function(_, object) data[#data + 1] = object == a and 11 or 12 end,
    readNodeObjectId = function() return table.remove(data, 1) end,
    getObject = function(id) return objects[id] end
}
M.onWriteStream(tool, 0)
apply(nil, nil)
M.onReadStream(tool, 0)
M.onUpdate(tool, 16)
assert(#data == 0 and spec.connectedVehicleA == nil)
objects[12] = b
M.onUpdate(tool, 16)
assert(M.shouldDeferJumperRelease(tool) and spec.connectedVehicleA == a and spec.connectedVehicleB == b)

local releases = 0
g_localPlayer = {}
ADS_Canisters = {
    requestRelease = function(_, pose) assert(pose[1] == 1); releases = releases + 1 end,
    requestPourStop = function() end, cancelInstall = function() end,
    getReleasePose = function() return 1, 2, 3, 0 end
}
tool.getCarryingPlayer = function() return g_localPlayer end
tool.getIsHeld = function() return false end
tool.shouldDeferJumperRelease = M.shouldDeferJumperRelease
tool["spec_ADS_TEST.adsCanisterHandTool"] = {isToolProxy = true}
apply(a, nil)
spec.pendingJumperRequests = 1
adsCanisterHandTool.onHeldEnd(tool)
adsCanisterHandTool.onUpdate(tool, 16)
assert(releases == 0, "putting away the cables waits for the server's connection result")
apply(a, b)
adsCanisterHandTool.onUpdate(tool, 16)
assert(releases == 0, "entering the cab with both ends attached keeps the jump-start connection")
apply(nil, nil)
adsCanisterHandTool.onUpdate(tool, 16)
assert(releases == 1, "the tool goes back to the ground after the pair disconnects")

-- Convert a saved inventory tool only after its holder and physical replacement are available.
local migrationCallback, migrations, retired = nil, 0, 0
local oldTool = {
    configFileName = "objects/jumperCables/jumperCables.xml", isServer = true, canBeSaved = true,
    getCarryingPlayer = function() return g_localPlayer end, getHolder = function() return g_localPlayer end,
    getOwnerFarmId = function() return 4 end, raiseActive = function() end,
    pendingHolderUniqueId = "oldHolder"
}
g_localPlayer.rootNode = root
VehiclePropertyState, VehicleLoadingState = {OWNED = 1}, {OK = 1}
VehicleLoadingData = {new = function()
    return {
        setFilename = function(_, path) assert(path == "objects/jumperCables/jumperCablesItem.xml") end,
        setOwnerFarmId = function(_, farm) assert(farm == 4) end,
        setPropertyState = function(_, state) assert(state == VehiclePropertyState.OWNED) end,
        setPosition = function(_, x, y, z) near(x, 0.6); near(y, 0.3); near(z, 0.8) end,
        load = function(_, callback, target)
            migrations = migrations + 1
            migrationCallback = function(vehicles, state) callback(target, vehicles, state) end
        end
    }
end}
ADS_Canisters.deleteProxyDeferred = function(handTool) assert(handTool == oldTool); retired = retired + 1 end
M.onPostLoad(oldTool, {})
M.onUpdate(oldTool, 16)
assert(migrations == 0 and oldTool.canBeSaved)
oldTool.pendingHolderUniqueId = nil
M.onUpdate(oldTool, 16)
M.onUpdate(oldTool, 16)
assert(migrations == 1 and oldTool.canBeSaved)
migrationCallback({{}}, VehicleLoadingState.OK)
assert(not oldTool.canBeSaved and retired == 1)

-- Exclusion releases selected clamps as well as complete power connections.
local updates, pairClears, chargerClears = {}, 0, 0
g_server = {}
ADS_JumperCablesEvent = {
    broadcastState = function(handTool, state, _, first, second)
        updates[#updates + 1] = {tool = handTool, state = state, first = first, second = second}
    end
}
a.isServer, b.isServer = true, true
a.spec_AdvancedDamageSystem, b.spec_AdvancedDamageSystem = {}, {}
a.getIsADSExcluded = function(self) return self.excluded == true end
a.establishExternalPowerConnection = function(self, other)
    self.spec_AdvancedDamageSystem.externalPowerConnection = other
    other.spec_AdvancedDamageSystem.externalPowerConnection = self
    return true
end
ADS_Electrical = {
    isValidPowerPair = function() return true end,
    clearExternalPowerConnection = function(first, second)
        pairClears = pairClears + 1
        first.spec_AdvancedDamageSystem.externalPowerConnection = nil
        second.spec_AdvancedDamageSystem.externalPowerConnection = nil
    end,
    isValidMobileChargerTarget = function() return true end,
    establishMobileChargerConnection = function(target, source)
        target.chargerSource = source
        return true
    end,
    clearMobileChargerConnection = function(target, source)
        assert(target.chargerSource == source)
        target.chargerSource = nil
        chargerClears = chargerClears + 1
    end
}
local leads = {isServer = true, [key] = {toolKind = "jumperCables"}, raiseActive = function() end}
assert(M.handleJumperCablesActionServer(leads, "jumperInteract", a))
M.disconnectVehiclePower(a)
assert(pairClears == 0 and leads[key].connectedVehicleA == nil)
assert(updates[#updates].state == "jumperSync" and updates[#updates].first == nil)
a.excluded = true
assert(not M.handleJumperCablesActionServer(leads, "jumperInteract", a))
assert(leads[key].connectedVehicleA == nil, "first clamp cannot select an excluded vehicle")
a.excluded = false
assert(M.handleJumperCablesActionServer(leads, "jumperInteract", a))
assert(M.handleJumperCablesActionServer(leads, "jumperInteract", b))
M.disconnectVehiclePower(b)
assert(pairClears == 1 and leads[key].connectedVehicleA == nil and leads[key].connectedVehicleB == nil)
assert(a.spec_AdvancedDamageSystem.externalPowerConnection == nil and b.spec_AdvancedDamageSystem.externalPowerConnection == nil)

-- A range release from the electrical solve clears both clamp visuals on every peer.
assert(M.handleJumperCablesActionServer(leads, "jumperInteract", a))
assert(M.handleJumperCablesActionServer(leads, "jumperInteract", b))
ADS_Electrical.clearExternalPowerConnection(b, a)
local beforeRangeRelease = #updates
M.onJumperPairOutOfRange(b, a)
assert(leads[key].connectedVehicleA == nil and leads[key].connectedVehicleB == nil)
assert(#updates == beforeRangeRelease + 1 and updates[#updates].state == "jumperAutoDisconnected")
M.onJumperPairOutOfRange(a, b)
assert(#updates == beforeRangeRelease + 1, "an already released tool sends no duplicate cable state")

getWorldTranslation = function(id) return localToWorld(id, 0, 0, 0) end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x*x + y*y + z*z) end}
local charger = vehicle(12)
charger.isServer = true
local chargerLeads = {
    isServer = true, [key] = {toolKind = "jumperCables", isMobileChargerCables = true},
    spec_tethered = {attachedHolder = {parent = charger, getHandTool = function() return nil end}},
    getCarryingPlayer = function() return {rootNode = charger.rootNode} end,
    raiseActive = function() end
}
a.getDistanceToNode = function() return 0 end
assert(M.handleJumperCablesActionServer(chargerLeads, "jumperInteract", a))
M.disconnectVehiclePower(a)
assert(chargerClears == 1 and a.chargerSource == nil and chargerLeads[key].connectedVehicleA == nil)
assert(updates[#updates].tool == chargerLeads and updates[#updates].state == "jumperSync")
local count = #updates
M.disconnectVehiclePower(a)
assert(#updates == count, "excluding the same vehicle again sends no duplicate cable state")
a.excluded = true
assert(not M.handleJumperCablesActionServer(chargerLeads, "jumperInteract", a))

local battery = vehicle(12)
battery.getIsADSExcluded = function() return true end
charger.getIsADSExcluded = function() return true end
ADS_ConsumablePack = {isPack = function(vehicle) return vehicle == battery end}
assert(M.handleJumperCablesActionServer(chargerLeads, "jumperInteract", battery))
M.disconnectVehiclePower(a)
assert(chargerLeads[key].connectedVehicleA == battery, "an unrelated loose battery continues charging")
M.disconnectVehiclePower(charger)
assert(chargerClears == 2 and battery.chargerSource == nil and chargerLeads[key].connectedVehicleA == nil)

print("ADS_JumperCablesPresentationTest: PASS")

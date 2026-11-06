-- g_currentModName exists during script loading, but is nil (or names a
-- different mod) when the charger updates and cable endpoints are evaluated.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
math.clamp = function(v, minimum, maximum) return math.min(math.max(v, minimum), maximum) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_MobileCharger.lua")
dofile("scripts/items/ADS_Cables.lua")

local nodes, nextNode, visible = {}, 0, {}
local function node(name, parent, x, y, z)
    nextNode = nextNode + 1
    nodes[nextNode] = { name = name, children = {}, x = x or 0, y = y or 0, z = z or 0 }
    if parent ~= nil then table.insert(nodes[parent].children, nextNode) end
    return nextNode
end
getName = function(id) return nodes[id].name end
getNumOfChildren = function(id) return #nodes[id].children end
getChildAt = function(id, i) return nodes[id].children[i + 1] end
entityExists = function(id) return nodes[id] ~= nil end
getWorldTranslation = function(id) return nodes[id].x, nodes[id].y, nodes[id].z end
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
local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-9, string.format("expected %.9f, got %.9f", expected, actual))
end

local root = node("mobileCharger")
local stored = node("chargerLeads", root)
node("cableOutletPos", root)
node("cableOutletNeg", root)
local unitA, unitV = node("unitA", root), node("unitV", root)
local toolRoot = node("jumperCables")
local red = node("aRedRight", toolRoot, 1, 2, 3)
node("aBlackRight", toolRoot, 4, 5, 6)
local toolSpec = {}
local tool = { rootNode = toolRoot, ["spec_ADS_TEST.adsHandTools"] = toolSpec }
local holder = {
    handTool = tool,
    isPlayerInRange = true,
    getHandTool = function(self) return self.handTool end,
    getSpawnedHandTool = function() return tool end,
    getSpawnsHandTool = function() return true end
}
local spec = {}
local charger = {
    isClient = true, components = { { node = root } },
    ["spec_ADS_TEST.adsMobileCharger"] = spec,
    spec_handToolHolders = { handToolHolders = { holder } },
    raiseActive = function() end
}
local created, deleted = {}, {}
ADS_Cables = {
    getVehicleClipPoint = ADS_Cables.getVehicleClipPoint,
    KIND = { ROPE = "rope" },
    createCable = function(options) created[#created + 1] = options; return options end,
    deleteCable = function(cable) deleted[cable] = true end
}
local connected = { rootNode = node("vehicle", nil, 10, 20, 30),
    size = { widthOffset = 0.1, heightOffset = 0.05, lengthOffset = -0.2, height = 3 } }
local chassis = node("chassis")
connected.components = { { node = connected.rootNode }, { node = chassis } }
CollisionFlag = { VEHICLE = 65536 }
local probes, miss = 0, false
raycastAll = function(x, y, z, dx, dy, dz, length, callback, target, mask)
    probes = probes + 1
    assert(mask == CollisionFlag.VEHICLE and dx == 0 and dy == 1 and dz == 0,
        "probe up through the vehicle centre")
    near(x, nodes[connected.rootNode].x + connected.size.widthOffset)
    near(y, nodes[connected.rootNode].y + connected.size.heightOffset - ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CLIP_PROBE_BELOW)
    near(z, nodes[connected.rootNode].z + connected.size.lengthOffset)
    local hitY = nodes[connected.rootNode].y + 0.45
    -- An unrelated object below the chassis must not supply the clip point.
    target[callback](target, toolRoot, x, y + 0.1, z, 0.1)
    if not miss then
        target[callback](target, chassis, x, hitY + 0.5, z, hitY - y + 0.5)
        target[callback](target, chassis, x, hitY, z, hitY - y)
    end
end
local readoutVehicle
ADS_Electrical = { getMobileChargerReadout = function(vehicle)
    readoutVehicle = vehicle
    return { soc = 0.5, currentA = 12 }
end }

ADS_MobileCharger.onLoad(charger)
g_currentModName = nil
ADS_MobileCharger.onUpdate(charger, 100)
assert(visible[stored] == true and visible[unitV] == true, "stored leads show idle voltage")
holder.handTool = nil
ADS_MobileCharger.onUpdate(charger, 100)
assert(#created == 2 and visible[stored] == false, "taking clamps creates both leads and hides the stored mesh")
local positive = spec.cables.ropes.pos
assert(positive.adaptive == true and positive.length == nil, "charger uses only the needed visible cable length")
local ignoreSource, ignoreTarget = positive.getFloorIgnoreObjects()
assert(ignoreSource == charger and ignoreTarget == nil, "held leads ignore the charger's collision during floor probes")
assert(positive.startLeadLength == ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CABLE_START_LEAD_LENGTH,
    "charger requests the configured straight fitting exit")
local dx, dy, dz = positive.getStartDirection()
assert(dx == 0 and dy == 0 and dz == 1, "straight exit follows the gland's outward axis")
local x, y, z = positive.getEnd()
local offset = ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CLAMP_OFFSET
near(x, nodes[red].x + offset[1]); near(y, nodes[red].y + offset[2]); near(z, nodes[red].z + offset[3])

-- Endpoint closures must also use the captured specialization key later.
g_currentModName = "OTHER_MOD"
tool["spec_OTHER_MOD.adsHandTools"] = { connectedVehicleA = { rootNode = node("wrongVehicle") } }
toolSpec.connectedVehicleA = connected
ignoreSource, ignoreTarget = positive.getFloorIgnoreObjects()
assert(ignoreSource == charger and ignoreTarget == connected, "connected chassis must not become the floor")
toolSpec.raycastVehicle = connected
toolSpec.raycastHitX, toolSpec.raycastHitY, toolSpec.raycastHitZ = 11, 22, 33
ADS_MobileCharger.onUpdate(charger, 100)
assert(readoutVehicle == connected and visible[unitA] == true and visible[unitV] == false,
    "display reads the original mod's connected vehicle")
x, y, z = positive.getEnd()
local cfg = ADS_Config.HAND_TOOLS.MOBILE_CHARGER
near(x, 10.1 + cfg.CLIP_SPREAD); near(y, 20.45 - cfg.CLIP_CLEARANCE); near(z, 29.8)
local nx, ny, nz = spec.cables.ropes.neg.getEnd()
near(nx, 10.1 - cfg.CLIP_SPREAD); near(ny, y); near(nz, z)
assert(#created == 2, "updates reuse existing leads")
assert(probes == 1, "one probe per connection")
-- A successful connection parks native possession at the charger while the
-- leads remain deployed. Holder notifications must preserve this presentation.
holder.handTool = tool
ADS_MobileCharger.onHolderChanged(holder)
ADS_MobileCharger.onUpdate(charger, 100)
assert(spec.cables ~= nil and #created == 2 and not visible[stored])
x, y, z = positive.getEnd()
near(x, 10.1 + cfg.CLIP_SPREAD); near(y, 20.45 - cfg.CLIP_CLEARANCE); near(z, 29.8)
holder.handTool = nil
-- An observer without the owner's aiming data gets the same underbody point.
spec.clipPoint = nil
toolSpec.raycastHitX, toolSpec.raycastVehicle = nil, nil
ADS_MobileCharger.onUpdate(charger, 100)
local ox, oy, oz = positive.getEnd()
near(ox, x); near(oy, y); near(oz, z)
nodes[connected.rootNode].x = 15
ADS_MobileCharger.onUpdate(charger, 100)
x = positive.getEnd()
near(x, 15.1 + cfg.CLIP_SPREAD)
assert(probes == 2, "movement uses the cached vehicle-local point")
spec.clipPoint, miss = nil, true
ADS_MobileCharger.onUpdate(charger, 100)
x, y, z = positive.getEnd()
near(x, 15.1 + cfg.CLIP_SPREAD); near(y, 20.05 + cfg.FALLBACK_CLIP_HEIGHT); near(z, 29.8)
-- A new connection can be observed by the rope before the charger's update.
spec.clipPoint = nil
x, y, z = positive.getEnd()
near(x, 15.1 + cfg.CLIP_SPREAD); near(y, 20.05 + cfg.FALLBACK_CLIP_HEIGHT); near(z, 29.8)
tool.isDeleted = true
assert(positive.getEnd() == nil, "deleted tools remove their cables safely")
tool.isDeleted = false

g_currentModName = nil
toolSpec.connectedVehicleA = nil
ADS_MobileCharger.onUpdate(charger, 100)
assert(spec.clipPoint == nil and visible[unitV] == true, "disconnect restores idle presentation")
x = positive.getEnd()
near(x, nodes[red].x + offset[1])
holder.handTool, holder.isPlayerInRange = tool, false
ADS_MobileCharger.onUpdate(charger, 100)
assert(spec.cables == nil and deleted[created[1]] and deleted[created[2]], "return deletes both leads")
assert(visible[stored] == true and not spec.isAwake and visible[unitV] == false, "unused charger sleeps")
ADS_MobileCharger.onDelete(charger)
print("ADS_MobileChargerPresentationTest: PASS")

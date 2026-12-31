-- g_currentModName exists during script loading, but is nil (or names a
-- different mod) when the charger updates and cable endpoints are evaluated.
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
math.clamp = function(v, minimum, maximum) return math.min(math.max(v, minimum), maximum) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_PumpBattery.lua")
dofile("scripts/items/ADS_MainsCord.lua")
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
local unitA, unitV, unitPercent = node("unitA", root), node("unitV", root), node("unitPercent", root)
local led = {}
for _, name in ipairs({"ledPwr", "ledChg", "ledFull"}) do led[name] = node(name, root) end
local bars = {}
for i = 1, 5 do bars[i] = node("bar" .. i, root) end
local storedCord, plugPoint, cordOutlet = node("mainsCordStored", root), node("mainsPlugPoint", root), node("mainsCableOutlet", root, 0.2, 0.4, -0.1)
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
    ["spec_ADS_TEST.adsMobileCharger"] = spec, ["spec_ADS_TEST.adsMainsCord"] = {},
    spec_handToolHolders = { handToolHolders = { holder } },
    raiseActive = function() end,
    getNextDirtyFlag = function() return 1 end, raiseDirtyFlags = function() end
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
local readoutVehicle, readoutSource
ADS_Electrical = { getMobileChargerReadout = function(vehicle, source)
    readoutVehicle, readoutSource = vehicle, source
    return { soc = 0.5, currentA = 12 }
end }

ADS_MainsCord.onLoad(charger)
ADS_MobileCharger.onLoad(charger)
g_currentModName = nil
ADS_MobileCharger.onUpdate(charger, 100)
assert(visible[stored] == true and visible[unitPercent] == true and visible[led.ledPwr] and visible[bars[5]]
    and not visible[led.ledFull], "stored leads show the built-in battery")
spec.chargeAh = 0
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
ADS_MobileCharger.onUpdate(charger, 100)
assert(visible[unitPercent] == true and visible[bars[5]] and visible[led.ledPwr], "always full while equipment needs no power")
ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
ADS_MobileCharger.onUpdate(charger, 100)
assert(not visible[bars[1]], "the stored charge is shown again")
spec.chargeAh = 100
holder.handTool = nil
ADS_MobileCharger.onUpdate(charger, 100)
assert(#created == 2 and visible[stored] == false, "taking clamps creates both leads and hides the stored mesh")
local positive = spec.cables.ropes.pos
assert(positive.adaptive == true and positive.length == nil, "charger uses only the needed visible cable length")
assert(positive.guide == ADS_Config.HAND_TOOLS.MOBILE_CHARGER.CASE_GUIDE and positive.guideRoot == charger.components[1].node)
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
assert(readoutVehicle == connected and readoutSource == charger and visible[unitA] == true and visible[unitV] == false,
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
assert(spec.clipPoint == nil and visible[unitPercent] == true, "disconnect restores idle presentation")
x = positive.getEnd()
near(x, nodes[red].x + offset[1])
holder.handTool, holder.isPlayerInRange = tool, false
ADS_MobileCharger.onUpdate(charger, 100)
assert(spec.cables == nil and deleted[created[1]] and deleted[created[2]], "return deletes both leads")
assert(visible[stored] == true and not spec.isAwake and visible[unitV] == false, "unused charger sleeps")
ADS_MobileCharger.onDelete(charger)
-- BS 140 has just the moving needle. No MC 60 material slots or digital segments.
do
    local portableRoot = node("bs140")
    node("body", portableRoot)
    local leads = node("chargerLeads", portableRoot)
    local needle = node("ammeterNeedle", portableRoot)
    node("cableOutletPos", portableRoot, 0.1, 0, 0.2)
    node("cableOutletNeg", portableRoot, -0.1, 0, 0.2)
    local bs = {typeName = "ADS_TEST.adsPortableCharger", isClient = true,
        components = {{node = portableRoot}}, spec_handToolHolders = charger.spec_handToolHolders,
        ["spec_ADS_TEST.adsMobileCharger"] = {}, ["spec_ADS_TEST.adsMainsCord"] = {},
        getNextDirtyFlag = charger.getNextDirtyFlag,
        raiseActive = function() end}
    local oldRotation, oldReadout = setRotation, ADS_Electrical.getMobileChargerReadout
    local angle, amps, writes = nil, 15, 0
    setRotation = function(id, rx, ry, rz)
        assert(id == needle and rx == 0 and ry == 0)
        angle, writes = rz, writes + 1
    end
    ADS_Electrical.getMobileChargerReadout = function(target, source)
        assert(source == bs and target == connected)
        return {currentA = amps}
    end
    ADS_MobileCharger.onLoad(bs)
    toolSpec.connectedVehicleA = connected
    ADS_MobileCharger.onUpdate(bs, 100)
    assert(angle == 0 and not visible[leads])
    assert(bs["spec_ADS_TEST.adsMobileCharger"].cables.ropes.pos.guide == nil, "BS 140 has no cart cover")
    ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = false
    ADS_MobileCharger.onUpdate(bs, cfg.REFRESH_MS)
    near(angle, -math.rad(53))
    ADS_MobileCharger.onUpdate(bs, cfg.REFRESH_MS)
    assert(writes == 2, "unchanged readings do not rotate the needle again")
    amps = 120
    ADS_MobileCharger.onUpdate(bs, cfg.REFRESH_MS)
    near(angle, -math.rad(106))
    toolSpec.connectedVehicleA = nil
    ADS_MobileCharger.onUpdate(bs, 1)
    assert(angle == 0 and visible[leads])

    holder.parent, holder.handTool = bs, nil
    ADS_MobileCharger.onHolderChanged(holder)
    assert(visible[leads] == false, "pickup hides the integrated clamps before the next update")
    ADS_MobileCharger.onUpdate(bs, 1)
    local ropes = bs["spec_ADS_TEST.adsMobileCharger"].cables.ropes
    near(select(1, ropes.pos.getStart()), 0.1)
    near(select(1, ropes.neg.getStart()), -0.1)
    near(select(1, ropes.pos.getEnd()), nodes[red].x + offset[1])
    holder.handTool = tool
    ADS_MobileCharger.onHolderChanged(holder)
    assert(visible[leads] and deleted[ropes.pos] and deleted[ropes.neg], "return replaces both ropes with the integrated clamps")
    holder.parent = nil
    ADS_MobileCharger.onDelete(bs)
    ADS_Config.ELECTRICAL.EQUIPMENT_NEEDS_POWER = true
    setRotation, ADS_Electrical.getMobileChargerReadout = oldRotation, oldReadout
end
-- The SU-400 has a single parked pair of clamps in its compressor bay.
-- Returning possession to the holder must not duplicate a live connection.
do
    local bed = {isClient = true}
    local dock = {storedLeads = node("skidParkedCharger", root), shown = {}, outlets = spec.outlets}
    ADS_FieldServiceSkid = {getChargerMount = function(station)
        assert(station == bed)
        return holder, dock
    end}
    ADS_MobileCharger.updateStationCables(bed)
    assert(visible[dock.storedLeads] and dock.cables == nil)
    holder.handTool = nil
    ADS_MobileCharger.updateStationCables(bed)
    local cables = dock.cables
    assert(not visible[dock.storedLeads] and cables.ropes.pos and cables.ropes.neg)
    holder.handTool, toolSpec.connectedVehicleA = tool, connected
    ADS_MobileCharger.updateStationCables(bed)
    assert(not visible[dock.storedLeads] and dock.cables == cables)
    toolSpec.connectedVehicleA = nil
    ADS_MobileCharger.updateStationCables(bed)
    assert(visible[dock.storedLeads] and dock.cables == nil)
    assert(deleted[cables.ropes.pos] and deleted[cables.ropes.neg])
    ADS_FieldServiceSkid = nil
end
print("ADS_MobileChargerPresentationTest: PASS")

-- Mains cord: the coil disappears with the plug, which follows the hand and
-- then belongs to the outlet; the cord starts at the gland all the time.
do
    toolSpec.connectedVehicleA, holder.handTool, holder.isPlayerInRange = nil, tool, false
    spec.cables = nil
    dofile("scripts/items/ADS_PowerOutlet.lua")
    getParent, getRootNode = function() return root end, function() return 1 end
    link, delete = function() end, function() end
    setWorldTranslation = function(id, x, y, z) nodes[id].x, nodes[id].y, nodes[id].z = x, y, z end
    setWorldRotation, getWorldRotation = function() end, function() return 0, 0, 0 end
    local file = node("root")
    local plug = node("powerPlug", file)
    local tail = node("cableAttach", plug, 7, 1, 2)
    local loads, releases = 0, 0
    g_i3DManager = {loadSharedI3DFile = function(_, path)
        assert(path == "objects/powerOutlets/powerPlug.i3d")
        loads = loads + 1
        return file, 5
    end, releaseSharedI3DFile = function(_, id) assert(id == 5) releases = releases + 1 end}
    local hand = node("hand")
    ADS_PowerOutletView = {getHandPose = function(player) return player.x, 1, 0, hand end, refresh = function() end}
    local person = {x = 3}
    created, deleted = {}, {}
    ADS_MainsCord.setEnds(charger, person, nil)
    assert(loads == 1 and visible[storedCord] == false and visible[plug] == true and #created == 1)
    local cord = created[1]
    assert(cord.length == 8 and select(1, cord.getStart()) == 0.2 and select(1, cord.getEnd()) == 7)
    person.x = 4
    ADS_MainsCord.update(1)
    ADS_MobileCharger.onUpdate(charger, 100)
    assert(nodes[plug].x == 4 and visible[unitPercent], "the plug follows the hand and the display is awake")
    local socket = node("socket", nil, 9, 1, 0)
    local outlet = {adsPowerOutlet = {node = socket}}
    ADS_MainsCord.setEnds(charger, nil, outlet)
    assert(deleted[cord] and visible[plug] == false and not visible[storedCord] and outlet.adsPowerOutlet.appliance == charger)
    assert(#created == 2 and select(1, created[2].getEnd()) == 9 and loads == 1)
    holder.isPlayerInRange, spec.chargeAh, spec.timer = true, 50, 0
    ADS_MobileCharger.onUpdate(charger, 100)
    assert(visible[led.ledChg] and visible[led.ledPwr], "charging from the mains")
    spec.chargeAh = 99.999
    ADS_MobileCharger.onUpdate(charger, 1)
    assert(not visible[led.ledFull] and visible[led.ledChg], "the last fraction still counts as charging")
    spec.chargeAh = 100
    ADS_MobileCharger.onUpdate(charger, 100)
    assert(visible[led.ledFull] and not visible[led.ledChg])
    ADS_MainsCord.setEnds(charger, nil, nil)
    assert(deleted[created[2]] and visible[storedCord] and outlet.adsPowerOutlet.appliance == nil)
    spec.chargeAh, spec.timer = 0, 0
    ADS_MobileCharger.onUpdate(charger, cfg.BLINK_MS / 2)
    assert(not visible[led.ledPwr] and not visible[bars[1]], "an empty charger blinks its power lamp")
    ADS_MainsCord.onDelete(charger)
    ADS_MobileCharger.onDelete(charger)
    assert(releases == 1)
end

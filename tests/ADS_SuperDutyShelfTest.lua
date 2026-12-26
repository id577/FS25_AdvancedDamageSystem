-- Drive the visible tool shelf through the real toolbox's host and remote
-- refreshes, with native scene graph operations replaced by a small fixture.
local function noop() end
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
g_client = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")

local S, B = ADS_FieldServiceSkid, ADS_VehicleToolBox
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local networkObjects, nodes = {}, {}
local cloneAttempts, failNextClone = 0, false
I3DUtil = {indexToObject = function(_, key, mappings) return mappings[key] end}
NetworkUtil = {
    getObjectId = function(object) return object.id end,
    getObject = function(id) return networkObjects[id] end,
}
dofile("scripts/items/ADS_ToolCase.lua")
local pockets = {impactWrenchItem = 1, ratchetItem = 2, filterPliersItem = 3, batteryTesterItem = 4}
local loaded, released, paint, failPocket = 0, 0, {}, false
g_i3DManager = {
    loadSharedI3DFile = function(_, file)
        loaded = loaded + 1
        if failPocket then failPocket = false; return 0, loaded end
        local group, root = "group" .. loaded, "visual" .. loaded
        nodes[group] = {child = root, group = true}
        nodes[root] = {source = file, child = "holder"}
        return group, loaded
    end,
    releaseSharedI3DFile = function() released = released + 1 end,
}
HandToolUtil = {linkAndTransformRelativeToParent = function(root, holder, parent)
    assert(holder == "holder")
    link(parent, root)
end}
ADS_MobileCharger = {removeCables = noop}
ADS_Canisters = {
    CASE_TOOL_ITEMS = {"impactWrenchItem", "ratchetItem", "filterPliersItem"},
    getCaseToolSlot = function(item) return pockets[getName(item.rootNode)] end,
    copyToolItemPaint = function(item) paint[item] = (paint[item] or 0) + 1 end,
    isParked = function(item) return item.parked end,
    isStored = function(item) return item.parked end,
    enforceParkedLocal = noop,
    parkFromClientSnapshot = function(item) item.parked = true end,
    parkStoredServer = function(item) item.parked = true end,
}
ClassIds = {SHAPE = 1, AUDIO_SOURCE = 15}
RigidBodyType = {NONE = 0}
function entityExists(node) return nodes[node] ~= nil end
function getName(node) return nodes[node].name end
function getWorldTranslation() return 0, 0, 0 end
function getWorldRotation() return 0, 0, 0 end
function getNumOfChildren(node)
    local children = nodes[node].children
    return children ~= nil and #children or nodes[node].child ~= nil and 1 or 0
end
function getChildAt(node, index)
    local children = nodes[node].children
    if children ~= nil then return children[index + 1] end
    return nodes[node].child
end
function getHasClassId(node, id)
    return id == ClassIds.SHAPE and nodes[node].shape == true or id == ClassIds.AUDIO_SOURCE and nodes[node].audio == true
end
function getRigidBodyType(node) return nodes[node].physics end
function setRigidBodyType(node, kind) nodes[node].physics = kind end
function setVisibility(node, visible) nodes[node].visible = visible end
function setScale(node, x, y, z)
    assert(x == y and y == z)
    nodes[node].scale = x
end
function setRotation(node, _, angle, roll) nodes[node].yaw, nodes[node].roll = angle, roll end
function setTranslation(node, x, y, z) nodes[node].x, nodes[node].y, nodes[node].z = x, y, z end
function link(parent, node) nodes[node].parent = parent end
function clone(node)
    cloneAttempts = cloneAttempts + 1
    if failNextClone then
        failNextClone = false
        return 0
    end
    local copy = "copy" .. cloneAttempts
    local child = copy .. "_trigger"
    nodes[copy] = {source = node, physics = 1, child = child}
    nodes[child] = {shape = true, physics = 2}
    -- Another mod can link looping sounds to an item: two in a row at the root, one deeper.
    nodes[copy].children = {copy .. "_loop1", copy .. "_loop2", child}
    nodes[child].children = {copy .. "_loop3"}
    for index = 1, 3 do
        nodes[copy .. "_loop" .. index] = {audio = true, parent = index < 3 and copy or child}
    end
    return copy
end
function delete(node)
    if nodes[node].group then nodes[node] = nil; return end
    if nodes[node].audio then
        local siblings = nodes[nodes[node].parent].children
        for index = #siblings, 1, -1 do
            if siblings[index] == node then table.remove(siblings, index) end
        end
        nodes[node] = nil
        return
    end
    assert(nodes[node].source ~= nil, "shelf only deletes its copies")
    nodes[nodes[node].child], nodes[node] = nil, nil
end

local function loadBody(id, anchor)
    local body = {
        [specKey] = {}, typeName = "ADS_TEST.adsSuperDutyWorkshop", rootNode = "body" .. id,
        id = id, isClient = true, isServer = g_server ~= nil,
        xmlFile = {getValue = noop}, i3dMappings = {workshopToolShelf = anchor,
            wrenchNode = "p1", ratchetNode = "p2", filterPliersNode = "p3"},
        getNextDirtyFlag = function() return 16 end,
        adsUpdateDailyShelves = function() error("the SU-400 uses its own storage display") end,
    }
    networkObjects[id] = body
    S.onLoad(body)
    return body
end

local function loadTool(id, name)
    local tool = {id = id, rootNode = "tool" .. id, components = {}}
    nodes[tool.rootNode] = {name = name, physics = 1, visible = false}
    networkObjects[id] = tool
    return tool
end

-- Source-local bounds of the models used in the multi-item snapshot below.
local bounds = {
    batteryTesterItem = {-0.063, -0.0315, 0.242, 0.255},
    airGunItem = {-0.0105, -0.016, 0.289, 0.314},
    greaseCartridge = {0, 0.0005, 0.238, 0.057},
    engineOilFilter = {0, 0, 0.135, 0.135},
}

local function checkPositions(shelf)
    local placed = {}
    for _, copy in pairs(shelf.copies) do
        local model = nodes[copy.node]
        local bound = bounds[nodes[model.source].name]
        local c, s = math.cos(model.yaw), math.sin(model.yaw)
        local x = model.x + c * bound[1] + s * bound[2]
        local z = model.z - s * bound[1] + c * bound[2]
        local halfWidth = (math.abs(c) * bound[3] + math.abs(s) * bound[4]) / 2
        local halfDepth = (math.abs(s) * bound[3] + math.abs(c) * bound[4]) / 2
        assert(model.y == 0 and model.roll == 0)
        assert(math.abs(x) + halfWidth <= 0.31 and math.abs(z) + halfDepth <= 0.18,
            "the original tool model rests within the cubby")
        for _, other in ipairs(placed) do
            assert(math.abs(other.x - x) >= other.halfWidth + halfWidth
                or math.abs(other.z - z) >= other.halfDepth + halfDepth, "display models do not intersect")
        end
        placed[#placed + 1] = {x = x, z = z, halfWidth = halfWidth, halfDepth = halfDepth}
    end
end

local body = loadBody(1, "cubby")
local shelf = assert(body[specKey].toolShelf)
assert(B.getSlotCount(body) == 8)
B.applyNetworkState(body.id, 8, {})
B.update(250)
assert(cloneAttempts == 0 and next(shelf.copies) == nil, "empty storage leaves the cubby empty")

local tester = loadTool(2, "batteryTesterItem")
loadTool(5, "unrecognizedItem")
B.applyNetworkState(body.id, 8, {[1] = 2, [4] = 5, [6] = 6, [7] = 7})
B.update(250)
local firstCopy = assert(shelf.copies[1]).node
assert(next(shelf.copies, 1) == nil and nodes[firstCopy].source == tester.rootNode,
    "an unrecognized item and unresolved network IDs get no copies")
assert(nodes[firstCopy].visible and nodes[firstCopy].parent == "cubby" and nodes[firstCopy].physics == 0
    and nodes[nodes[firstCopy].child].physics == 0, "visuals follow the body without physics or triggers")
for name, node in pairs(nodes) do assert(not node.audio, "a copy must not keep the sound " .. name) end
assert(entityExists(nodes[firstCopy].child) and #nodes[firstCopy].children == 1, "only the sounds leave the copy")
assert(tester.parked and not nodes[tester.rootNode].visible and nodes[tester.rootNode].physics == 1,
    "the real item stays parked and the shelf does not change it")

local extra = loadTool(6, "greaseCartridge")
local cartridge = loadTool(7, "greaseCartridge")
local synchronized = false
cartridge.getIsSynchronized = function() return synchronized end
failNextClone = true
B.update(250)
assert(shelf.copies[6] == nil and shelf.copies[7] == nil)
synchronized = true
B.update(250)
assert(nodes[shelf.copies[6].node].source == extra.rootNode
    and nodes[shelf.copies[7].node].source == cartridge.rootNode,
    "late-joining objects and transient failed clones resolve from the unchanged snapshot")
assert(shelf.copies[1].node == firstCopy)
checkPositions(shelf)

local attempts = cloneAttempts
for _ = 1, 20 do B.update(250) end
assert(cloneAttempts == attempts and shelf.copies[1].node == firstCopy, "idle refreshes reuse existing clones")

local removedCopy = shelf.copies[7].node
cartridge.isDeleting = true
B.applyNetworkState(body.id, 8, {[6] = 6, [7] = 7})
B.update(250)
assert(not entityExists(firstCopy) and not entityExists(removedCopy), "removal and deletion both clear the matching copy")
local lastCopy = shelf.copies[6].node
local kit = {loadTool(21, "impactWrenchItem"), loadTool(22, "ratchetItem"), loadTool(23, "filterPliersItem")}
local box = loadTool(24, "sparePartsBox")
box.size = {width = .45, height = .35, length = .30}
failPocket = true
B.applyNetworkState(body.id, 8, {[8] = 21, [4] = 23, [3] = 22, [5] = 24})
B.update(250)
assert(shelf.incomplete and released == 1)
B.update(250)
assert(not shelf.incomplete and loaded == 4 and shelf.copies[5] ~= nil)
for slot, item in ipairs(kit) do
    local visual = shelf.pockets[slot]
    assert(visual.item == item and nodes[visual.node].parent == "p" .. slot and paint[item] == 1)
end
for slot in pairs(shelf.copies) do assert(slot == 5, "the case tools must never also appear on the shelf") end
for _ = 1, 20 do B.update(250) end
assert(loaded == 4 and released == 1, "an unchanged kit never reloads its models")
local big = loadTool(25, "sparePartsBox")
big.size = {width = .8, height = .6, length = .5}
B.applyNetworkState(body.id, 8, {[8] = 21, [4] = 23, [5] = 25})
B.update(250)
assert(shelf.pockets[2] == nil and released == 2, "taking a ratchet clears only its pocket")
local largeCopy = nodes[shelf.copies[5].node]
assert(largeCopy.scale * .5 <= .31 and largeCopy.scale * .6 <= .375 and nodes[big.rootNode].scale == nil)
S.onDelete(body)
assert(released == 4 and next(shelf.pockets) == nil)
assert(not entityExists(lastCopy) and body[specKey].toolShelf == nil, "deleting the service body clears the shelf")

g_dedicatedServer = {}
local headless = loadBody(8, "serverCubby")
assert(headless[specKey].toolShelf == nil, "a dedicated host does not initialize shelf visuals")
g_dedicatedServer = nil
local unmapped = loadBody(9, nil)
assert(unmapped[specKey].toolShelf == nil)

g_server = {}
local host = loadBody(10, "hostCubby")
local localTool = loadTool(11, "engineOilFilter")
local localGun = loadTool(12, "airGunItem")
assert(B.storeItemServer(host, 8, localTool))
assert(B.storeItemServer(host, 7, localGun))
B.update(250)
local hostShelf = host[specKey].toolShelf
assert(nodes[hostShelf.copies[8].node].source == localTool.rootNode, "a host shows its real server slots")
assert(nodes[hostShelf.copies[7].node].source == localGun.rootNode)
checkPositions(hostShelf)
assert(B.removeStoredItemServer(localGun, true))
assert(B.removeStoredItemServer(localTool, true))
B.update(250)
assert(next(hostShelf.copies) == nil, "taking the last item leaves an empty cubby")

for slot = 1, 8 do assert(B.storeItemServer(host, slot, loadTool(12 + slot, "greaseCartridge"))) end
B.update(250)
local shown = 0
for _ in pairs(hostShelf.copies) do shown = shown + 1 end
assert(shown == 4 and B.getSlots(host)[8] ~= nil, "the shelf caps its copies while all eight slots remain available")
checkPositions(hostShelf)

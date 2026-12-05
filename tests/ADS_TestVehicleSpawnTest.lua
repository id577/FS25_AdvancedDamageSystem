-- Exercise the registered command with asynchronous native loads and real debug marker drawing.
local logs, drawCalls, registrations = {}, {}, {}
function print(message) table.insert(logs, message) end
function addConsoleCommand(name, _, method, target)
    registrations[name] = function(...) target[method](target, ...) end
end

AdvancedDamageSystem = {}
ADS_VehicleProfile = {getCatalogValue = function() return nil end}
dofile("scripts/ADS_ConsoleCommands.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_ImplementState.lua")
local spawn = assert(registrations.ads_spawn)

local function storeItem(name, filename, categories)
    return {
        name = name, xmlFilename = filename, categoryNames = categories,
        showInStore = true, size = {width = 6, height = 3, length = 8}
    }
end

local first = storeItem("Alpha", "data/alpha.xml", {"CULTIVATORS"})
local broken = storeItem("Broken", "data/broken.xml", {"CULTIVATORS"})
local last = storeItem("Zulu 800", "mods/zulu.xml", {"MISC", "CULTIVATORS"})
local plow = storeItem("Zulu 800 Plus", "data/plow.xml", {"PLOWS"})
local hidden = storeItem("Hidden", "data/hidden.xml", {"CULTIVATORS"})
local locked = storeItem("Locked", "data/locked.xml", {"CULTIVATORS"})
hidden.showInStore, locked.locked = false, true
g_storeManager = {
    getItems = function() return {last, hidden, first, plow, locked, broken} end,
    getIsItemUnlocked = function(_, item) return not item.locked end
}
StoreItemUtil = {getIsVehicle = function() return true end}
g_brandManager = {getBrandByIndex = function() return {title = "Brand"} end}

local owned, nodes, hits = {}, {}, {}
local nextNode = 10
local function newVehicle(item)
    local node = nextNode
    nextNode = nextNode + 4
    local vehicle = {
        rootNode = node, size = item.size,
        spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "cultivator"}},
        i3dMappings = {
            adsGreaseFrameJoints = {nodeId = node + 1}, adsGreaseToolBearings = {nodeId = node + 2}
        },
        getAttacherVehicle = function(self) return self.attachedTo end,
        getAttachedImplements = function() return {} end,
        getIsInUse = function() return false end,
        removeFromPhysics = function(self) self.removedFromPhysics = true end,
        delete = function(self)
            assert(self.removedFromPhysics, "replacement must remove the old physics immediately")
            self.markedForDeletion = true
        end
    }
    nodes[node] = vehicle
    return vehicle
end

local isHost, playerX = true, 10
g_localPlayer = {
    farmId = 1, getPosition = function() return playerX, 4, 20 end,
    getCurrentFacingDirection = function() return 0, 1 end,
    getIsInVehicle = function() return false end
}
g_currentMission = {
    getIsServer = function() return isHost end,
    getNodeObject = function(_, node) return nodes[node] end
}
MathUtil = {getYRotationFromDirection = function(dx, dz) assert(dx == 0 and dz == -1) return math.pi end}
bit32 = {bor = function() return 1 end}
CollisionFlag = {}
function getHasTrigger() return false end
function getParent(node) return nodes[node - 3] ~= nil and node - 3 or 0 end
function getTerrainHeightAtWorldPos() return 4 end
function overlapBox(_, _, _, _, _, _, _, _, _, method, probe)
    for _, node in ipairs(hits) do
        if not probe[method](probe, node) then return end
    end
end
local movingOffset = 0
function localToWorld(node, x, y, z) return node + x + movingOffset, y, z end
DebugUtil = {
    drawDebugGizmoAtWorldPos = function(x, _, _, _, _, _, _, _, _, label) drawCalls[label] = x end
}

local pending
VehicleLoadingState = {OK = 0, ERROR = 1}
VehicleLoadingData = {new = function()
    return {
        setStoreItem = function(self, item) self.item = item end,
        setOwnerFarmId = function(_, farm) assert(farm == 1) end,
        setIsSaved = function(_, saved) assert(saved == false) end,
        setIgnoreShopOffset = function(_, ignore) assert(ignore == true) end,
        setPosition = function(self, x, y, z)
            assert(y == nil, "spawn position uses ground height")
            self.x, self.z = x, z
        end,
        setRotation = function(_, _, yaw) assert(yaw == math.pi) end,
        load = function(self, callback)
            assert(pending == nil, "concurrent vehicle loads")
            self.callback, pending = callback, self
        end
    }
end}

local function finishLoad(loadingState, includeVehicle)
    local request = assert(pending)
    local vehicle = includeVehicle and newVehicle(request.item) or nil
    pending = nil
    request.callback(nil, {vehicle}, loadingState)
    return vehicle
end

spawn("list", "cultivators")
assert(#logs == 4 and logs[2]:find("Alpha", 1, true) and logs[3]:find("Broken", 1, true)
    and logs[4]:find("Zulu 800", 1, true), "list all eligible models in order, including secondary categories")
isHost = false
spawn("cultivators")
assert(pending == nil and g_currentMission.adsTestVehicleSpawn == nil, "remote client cannot spawn")
isHost = true

owned = newVehicle(plow)
hits = {owned.rootNode + 3}
spawn("cultivators")
assert(pending == nil, "an unrelated vehicle blocks the spawn spot")
hits = {}
spawn("CULTIVATORS")
assert(pending.item == first and pending.x == 10 and pending.z == 32)
spawn("next")
spawn("clear")
assert(pending.item == first, "pending load remains active")
local alpha = finishLoad(VehicleLoadingState.OK, true)
ADS_ServicePoints.drawDebugPoints()
assert(drawCalls.implementJointLubrication == alpha.rootNode + 1)
assert(drawCalls.implementBearingLubrication == alpha.rootNode + 2)
movingOffset = 4
ADS_ServicePoints.drawDebugPoints()
assert(drawCalls.implementBearingLubrication == alpha.rootNode + 6, "marker follows the component")

alpha.attachedTo = owned
spawn("next")
assert(pending == nil and not alpha.markedForDeletion, "attached implement is protected")
alpha.attachedTo = nil
playerX = 50
hits = {alpha.rootNode + 3}
spawn("next")
assert(pending.item == broken and pending.x == 10 and pending.z == 32, "reuse the original spawn position")
local partial = finishLoad(VehicleLoadingState.ERROR, true)
assert(not alpha.markedForDeletion and partial.markedForDeletion, "failed load keeps the previous model")

spawn("next")
assert(pending.item == last, "continue after a broken model")
alpha.attachedTo = owned
local canceled = finishLoad(VehicleLoadingState.OK, true)
assert(canceled.markedForDeletion and not alpha.markedForDeletion, "protect an implement attached during loading")
alpha.attachedTo = nil
spawn("next")
assert(pending.item == last, "retry the model after releasing the attachment")
local zulu = finishLoad(VehicleLoadingState.OK, true)
assert(alpha.markedForDeletion and not zulu.markedForDeletion)
drawCalls = {}
ADS_ServicePoints.drawDebugPoints()
assert(drawCalls.implementJointLubrication == zulu.rootNode + 5, "markers switch to the new vehicle")
spawn("next")
assert(pending == nil and not zulu.markedForDeletion, "finish the pass with the last model available")

hits = {}
spawn("Zulu")
assert(pending == nil, "ambiguous model search cannot spawn")
spawn('"Zulu', '800"')
assert(pending.item == last and pending.x == 50, "exact name and quoted arguments")
local standalone = finishLoad(VehicleLoadingState.OK, true)
standalone.attachedTo = owned
spawn("clear")
assert(zulu.markedForDeletion and not standalone.markedForDeletion and not owned.markedForDeletion)
standalone.attachedTo = nil
spawn("clear")
assert(standalone.markedForDeletion and not owned.markedForDeletion, "clear removes only test vehicles")
drawCalls = {}
ADS_ServicePoints.drawDebugPoints()
assert(next(drawCalls) == nil, "cleared vehicles no longer draw markers")

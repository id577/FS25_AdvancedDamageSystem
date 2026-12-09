-- Focused tests for dismantling an installed part into the player's hands
-- (ADS_ConsumablePack.dismantleToHandServer and its rules).
-- Run with a Lua 5.1+ host from the mod root: texlua tests/ADS_PartDismantleTest.lua

local function assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

g_currentModName = "FS25_AdvancedDamageSystem"
g_currentModDirectory = "mods/ADS/"
Vehicle = { xmlSchema = {}, xmlSchemaSavegame = {} }
SpecializationUtil = {}
XMLValueType = {}
VehiclePropertyState = { OWNED = 1 }
VehicleLoadingState = { OK = 1, ERROR = 2 }
Utils = { getFilename = function(filename, directory) return (directory or "") .. filename end }
ADS_Electrical = { DEFAULTS = { BATTERY_SOC = 0.9 } }
dofile("scripts/ADS_Config.lua")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
ADS_ServiceMaterial = { setCost = function() end }
function localToWorld(_, x, y, z) return x, y, z end

local REASONS = { NOT_APPLICABLE = 1, WRONG_GRADE = 2, ENGINE_RUNNING = 3, IGNITION_ON = 4, NO_PERMISSION = 5 }
local feedbacks, grips, broadcasts, refreshes = {}, {}, {}, 0
local handsFree = true
ADS_Canisters = {
    QUALITY_BY_FILL_UNIT_CONFIG = { "LIZARD", "ORIGINAL", "PREMIUM" },
    GRADE_BY_DESIGN_CONFIG = { "S", "M", "L" },
    FEEDBACK = { UNAVAILABLE = 1, PART_UNAVAILABLE = 12, PART_HANDS_FULL = 13, INSTALL_BLOCK_BASE = 20 },
    sendFeedback = function(player, connection, feedback) feedbacks[#feedbacks + 1] = feedback end,
    canTakeIntoHands = function() return handsFree end,
    gripServer = function(player, part, connection) grips[#grips + 1] = part end
}
ADS_ConsumableActionEvent = {
    broadcastRemoval = function(vehicle, key) broadcasts[#broadcasts + 1] = key end,
    refreshDialogs = function() refreshes = refreshes + 1 end
}

-- Installed parts of the test vehicle; the rules are ADS_Consumables' own.
local blockReason, installed
dofile("scripts/core/ADS_Consumables.lua")
local normalizeAirFilterState = ADS_Consumables.normalizeAirFilterState
ADS_Consumables = {
    getRemovedPartFarmId = ADS_Consumables.getRemovedPartFarmId,
    normalizeAirFilterState = normalizeAirFilterState,
    FIELD_FILTER_KEYS = ADS_Consumables.FIELD_FILTER_KEYS,
    isFieldFilter = ADS_Consumables.isFieldFilter,
    PART_BLOCK_REASONS = REASONS,
    getPartRemoveBlockReason = function(vehicle, key, player)
        assert(player ~= nil, "the rules get the acting player")
        if not installed[key] then return REASONS.NOT_APPLICABLE end
        return blockReason
    end,
    extractPartState = function(vehicle, key)
        if not installed[key] then return nil end
        if key == "battery" then
            return { grade = "m", quality = "PREMIUM", health = 0.6, soc = 0.4 }
        end
        return { grade = "L", quality = "LIZARD", clogging = 0.3 }
    end,
    removePartToState = function(vehicle, key, player)
        if blockReason ~= nil then return nil, blockReason end
        local state = ADS_Consumables.extractPartState(vehicle, key)
        installed[key] = false
        return state
    end
}

local storeItem = { configurations = { multipleItemPurchaseAmount = {
    [1] = { name = "1" }, [2] = { name = "2" }, [3] = { name = "4" } } } }
g_storeManager = { getItemByXMLFilename = function() return storeItem end }
g_server = {}

local loads = {}
VehicleLoadingData = {
    new = function()
        local data = {}
        function data:setFilename(value) self.filename = value end
        function data:setConfigurations(value) self.configurations = value end
        function data:setPosition(x, y, z) self.position = { x, y, z } end
        function data:setPropertyState(value) self.propertyState = value end
        function data:setOwnerFarmId(value) self.ownerFarmId = value end
        function data:load(callback, target, arguments)
            self.callback, self.target, self.arguments = callback, target, arguments
            loads[#loads + 1] = self
        end
        return data
    end
}

dofile("scripts/items/ADS_ConsumablePack.lua")

local SPEC = "spec_FS25_AdvancedDamageSystem.adsConsumablePack"
local player = { rootNode = 11 }
local distance = 2
local function newVehicle()
    return {
        getDistanceToNode = function() return distance end,
        getOwnerFarmId = function() return 3 end
    }
end
local function newPart(targetId)
    local part = { isServer = true, raiseDirtyFlags = function(self) self.dirty = true end }
    part[SPEC] = { targetId = targetId, dirtyFlag = 4,
        state = targetId == "battery" and { health = 1, soc = 0.9 } or { clogging = 0 } }
    part.delete = function(self) self.isDeleted = true end
    return part
end
local function finishLoad(part, state)
    local data = loads[#loads]
    data.callback(data.target, part ~= nil and { part } or nil, state or VehicleLoadingState.OK, data.arguments)
end

-- Battery: the item is spawned with the vehicle's grade and quality, the part
-- only leaves the vehicle once the item exists, then goes into the grip.
installed = { battery = true, airFilter = true }
local vehicle = newVehicle()
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), true, "battery request accepted")
local data = loads[1]
assertEqual(data.filename, "mods/ADS/objects/battery/battery.xml", "battery item file")
assertEqual(data.configurations.design, 2, "grade M -> design 2 (case-insensitive)")
assertEqual(data.configurations.design2, 3, "PREMIUM -> design2 3")
assertEqual(data.configurations.multipleItemPurchaseAmount, 1, "single amount configuration")
assertEqual(data.ownerFarmId, 3, "item belongs to the vehicle farm")
assertEqual(installed.battery, true, "part stays installed until the item loaded")
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), false, "second request while loading refused")
assertEqual(feedbacks[#feedbacks], 12, "pending removal -> part unavailable")
local battery = newPart("battery")
finishLoad(battery)
assertEqual(installed.battery, false, "battery removed from the vehicle")
assertEqual(battery[SPEC].state.health, 0.6, "state health travels with the part")
assertEqual(battery[SPEC].state.soc, 0.4, "state soc travels with the part")
assertEqual(battery.dirty, true, "part state is synchronized")
assertEqual(grips[1], battery, "part goes into the grip")
assertEqual(broadcasts[1], "battery", "removal broadcast to clients")

-- Air filter: its own item and state.
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "airFilter", nil), true, "filter request accepted")
assertEqual(loads[2].filename, "mods/ADS/objects/airFilter/airFilter.xml", "removed filter is the bare element")
assertEqual(loads[2].configurations.design, 3, "grade L -> design 3")
assertEqual(loads[2].configurations.design2, 1, "LIZARD -> design2 1")
local filter = newPart("airFilter")
finishLoad(filter)
assertEqual(filter[SPEC].state.clogging, 0.3, "clogging travels with the part")
assertEqual(installed.airFilter, false, "filter removed")

-- Refusals before loading: nothing spawns, the reason reaches the player.
local loadCount = #loads
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), false, "not installed")
assertEqual(feedbacks[#feedbacks], 20 + REASONS.NOT_APPLICABLE, "not installed -> not applicable")
installed.battery = true
blockReason = REASONS.ENGINE_RUNNING
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), false, "engine running")
assertEqual(feedbacks[#feedbacks], 20 + REASONS.ENGINE_RUNNING, "engine reason")
blockReason = nil
handsFree = false
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), false, "hands full")
assertEqual(feedbacks[#feedbacks], 13, "hands full feedback")
handsFree = true
distance = 9
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), false, "too far")
distance = 2
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "motorOil", nil), false, "not a part")
assertEqual(#loads, loadCount, "no item spawned for a refusal")
assertEqual(ADS_ConsumablePack.getDismantleBlockFeedback(player, vehicle, "battery"), nil, "client pre-check passes")

-- The rules changed while the item loaded: the item goes, the part stays.
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), true, "request accepted")
blockReason = REASONS.IGNITION_ON
local spare = newPart("battery")
finishLoad(spare)
assertEqual(spare.isDeleted, true, "item deleted when the removal is refused late")
assertEqual(installed.battery, true, "part stays in the vehicle")
assertEqual(feedbacks[#feedbacks], 20 + REASONS.IGNITION_ON, "late refusal reason")
blockReason = nil

-- A failed item load keeps the part installed and allows a retry.
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), true, "request accepted")
finishLoad(nil, VehicleLoadingState.ERROR)
assertEqual(installed.battery, true, "failed load keeps the part")
assertEqual(feedbacks[#feedbacks], 12, "failed load feedback")
assertEqual(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil), true, "retry after a failed load")
local retryLoad = loads[#loads]

-- A replaced part (state taken before the new one went in) is spawned with
-- that state and goes into the grip; the vehicle is not touched again.
local gripsBefore = #grips
installed.battery = true
local replacedState = { grade = "S", quality = "ORIGINAL", health = 0.3, soc = 0.2 }
assertEqual(ADS_ConsumablePack.spawnPartIntoHandsServer(player, vehicle, "battery", replacedState, nil), true, "replaced part spawn accepted")
assertEqual(loads[#loads].configurations.design, 1, "replaced part keeps its grade")
assertEqual(loads[#loads].configurations.design2, 2, "replaced part keeps its quality")
local replaced = newPart("battery")
finishLoad(replaced)
assertEqual(installed.battery, true, "replacement does not remove the new part")
assertEqual(replaced[SPEC].state.health, 0.3, "replaced part health")
assertEqual(replaced[SPEC].state.soc, 0.2, "replaced part charge")
assertEqual(grips[#grips], replaced, "replaced part goes into the grip")
assertEqual(#grips, gripsBefore + 1, "one grip for the replaced part")

-- The player left while the item loaded: a dismantle keeps the part in the
-- vehicle, a replaced part stays on the ground with its state.
retryLoad.callback(retryLoad.target, nil, VehicleLoadingState.ERROR, retryLoad.arguments) -- settle the retry above
installed.battery = true
local leaver = { rootNode = 12 }
assertEqual(ADS_ConsumablePack.dismantleToHandServer(leaver, vehicle, "battery", nil), true, "request accepted")
leaver.isDeleted = true
local feedbackCount = #feedbacks
local orphan = newPart("battery")
finishLoad(orphan)
assertEqual(orphan.isDeleted, true, "dismantle item removed when the player left")
assertEqual(installed.battery, true, "part stays in the vehicle")
assertEqual(#feedbacks, feedbackCount, "no feedback to a gone player")
local leaver2 = { rootNode = 13 }
assertEqual(ADS_ConsumablePack.spawnPartIntoHandsServer(leaver2, vehicle, "battery", replacedState, nil), true, "replacement spawn accepted")
leaver2.isDeleted = true
local gripCount = #grips
local dropped = newPart("battery")
finishLoad(dropped)
assertEqual(dropped.isDeleted, nil, "replaced part stays in the world")
assertEqual(dropped[SPEC].state.health, 0.3, "replaced part keeps its state")
assertEqual(#grips, gripCount, "no grip for a gone player")

-- Point removal uses the part anchor, not the cab/body distance, and rechecks after loading.
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
local pointReach = false
player.getIsInVehicle = function() return false end
getWorldTranslation = function() return 0, 0, 0 end
ADS_ServicePoints = {canAccess = function() return true end,
    getInspectionPointOffset = function() return {0, 1, 0}, {0, 1, 0} end,
    isDrainWithinReach = function() return pointReach end}
distance = math.huge
installed.battery = true
assert(not ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil, true),
    "server rejects a point outside reach")
pointReach = true
assert(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil, true),
    "reachable battery works even when the cab distance is infinite")
pointReach = false
local abandoned = newPart("battery")
finishLoad(abandoned)
assert(abandoned.isDeleted and installed.battery, "walking away during item loading keeps the installed part")
pointReach = true
assert(ADS_ConsumablePack.dismantleToHandServer(player, vehicle, "battery", nil, true))
local removedAtPoint = newPart("battery")
finishLoad(removedAtPoint)
assert(not installed.battery and grips[#grips] == removedAtPoint and removedAtPoint[SPEC].state.soc == 0.4,
    "point removal hands over the battery with its original charge")
distance = 2

-- Staff returns an already replaced stock part without a player or grip.
vehicle.isServer = true
gripCount = #grips
assertEqual(ADS_ConsumablePack.spawnRemovedPartServer(vehicle, "battery", replacedState, {7, 8, 9}), true,
    "workshop battery return accepted")
assertEqual(loads[#loads].position[1], 7, "workshop part uses the stock position")
assertEqual(loads[#loads].position[2], 8, "stock shelf height preserved")
local returned = newPart("battery")
finishLoad(returned)
assertEqual(returned[SPEC].state.health, 0.3, "returned battery condition preserved")
assertEqual(returned[SPEC].state.soc, 0.2, "returned battery charge preserved")
assertEqual(#grips, gripCount, "workshop return requires no player grip")
local oldFilter = {grade = "M", quality = "PREMIUM", clogging = 0.7, permanentClogging = 0.4}
assertEqual(ADS_ConsumablePack.spawnRemovedPartServer(vehicle, "airFilter", oldFilter, {1, 2, 3}), true,
    "workshop filter return accepted")
assertEqual(loads[#loads].filename, "mods/ADS/objects/airFilter/airFilter.xml", "returned filter has no packaging")
local returnedFilter = newPart("airFilter")
finishLoad(returnedFilter)
assertEqual(returnedFilter[SPEC].state.clogging, 0.7, "returned filter clogging preserved")
assertEqual(returnedFilter[SPEC].state.permanentClogging, 0.4, "returned filter permanent clogging preserved")
vehicle.isServer = false
assertEqual(ADS_ConsumablePack.spawnRemovedPartServer(vehicle, "battery", replacedState, {1, 2, 3}), false,
    "client cannot return a stock part")

-- An inspection request from a connected player uses the same physical part
-- and removal sync as the pliers for every liquid filter.
dofile("scripts/core/ADS_FieldFilters.lua")
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
dofile("scripts/events/ADS_CanisterEvent.lua")
local connection = {getIsServer = function() return false end}
g_currentMission = {connectionsToPlayer = {[connection] = player}}
local function requestRemoval(key)
    local event = ADS_CanisterEvent.new(ADS_CanisterEvent.ACTION.DISMANTLE_REQUEST)
    event.vehicle, event.consumableKey = vehicle, key
    event:run(connection)
end
local finishFilterLoad
ADS_SparePartsBox = {spawnBox = function(target, key, tier, options)
    assert(target == vehicle and finishFilterLoad == nil)
    assert(tier == "AFTERMARKET" and options.isUsed and options.partState.resource == 0.7)
    finishFilterLoad = function()
        local filter = newPart(key)
        finishFilterLoad = nil
        options.callback(filter)
        return filter
    end
    return true
end}
ADS_ServicePoints.getFilterOffset = function() end
vehicle.isServer = true
for _, key in ipairs(ADS_Consumables.FIELD_FILTER_KEYS) do
    installed[key] = true
    requestRemoval(key)
    assert(finishFilterLoad == nil and installed[key], "manual mode rejects the inspection request")
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
    requestRemoval(key)
    assert(finishFilterLoad ~= nil and installed[key], "the part stays installed until loading completes")
    requestRemoval(key)
    local filter = finishFilterLoad()
    assert(not installed[key] and grips[#grips] == filter and broadcasts[#broadcasts] == key,
        "the inspection hands over the removed filter and synchronizes its slot")
    ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
end

installed.oilFilter = true
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = false
requestRemoval("oilFilter")
ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED = true
assert(finishFilterLoad().isDeleted and installed.oilFilter, "a mode change cancels a pending inspection removal")

print("ADS_PartDismantleTest: PASS")

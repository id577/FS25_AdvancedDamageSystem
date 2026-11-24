-- A joining client can receive PARK_STATE before the world item is ready.
g_currentModName, g_currentModDirectory = "ADS", ""
ADS_Config = { MAIN = { UPDATE_DELAY = 250 } }

Event = { new = function(mt) return setmetatable({}, mt) end }
Class = function(class) return { __index = class } end
InitEventClass = function() end
NetworkUtil = { readNodeObject = function(stream) return stream.vehicle end }

local function read(stream)
    stream.index = stream.index + 1
    return stream[stream.index]
end

streamReadUIntN, streamReadBool, streamReadFloat32 = read, read, read

dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/events/ADS_CanisterEvent.lua")

local connection = { getIsServer = function() return true end }
local function receiveParkState(vehicle, isParked, x, y, z, rotY)
    local stream = {
        ADS_CanisterEvent.ACTION.PARK_STATE, isParked, x ~= nil, x, y, z, rotY,
        vehicle = vehicle,
        index = 0
    }
    ADS_CanisterEvent.emptyNew():readStream(stream, connection)
end

local Vehicle = {}

function Vehicle:getIsSynchronized()
    return self.isSynchronized
end

function Vehicle:setVisibility(visible)
    -- Vehicle:setVisibility iterates components, which are nil before loading.
    for _, component in pairs(self.components) do
        component.visible = visible
    end
    assert(self.isSynchronized, "engine can overwrite visibility during postReadStream")
end

function Vehicle:removeFromPhysics()
    assert(self.isSynchronized)
    self.isAddedToPhysics = false
end

function Vehicle:addToPhysics()
    assert(self.isSynchronized)
    self.isAddedToPhysics = true
end

function Vehicle:setAbsolutePosition(x, y, z, _, rotY)
    assert(self.isSynchronized)
    self.pose = { x, y, z, rotY }
end

local function newVehicle()
    return setmetatable({}, { __index = Vehicle })
end

local function completeSync(vehicle)
    vehicle.components = { { visible = true } }
    vehicle.isAddedToPhysics = true
    vehicle.isSynchronized = true
end

local M = ADS_Canisters
local item, releasedItem, deletedItem = newVehicle(), newVehicle(), newVehicle()
receiveParkState(item, true)
assert(not M.isParked(item), "the park flag must wait for the visibility change")
item.components = { { visible = true } }
M.updatePendingParkStates(250)
assert(item.components[1].visible and not M.isParked(item), "wait for stock network setup")

receiveParkState(releasedItem, true)
receiveParkState(releasedItem, false, 1, 2, 3, 0.5)
receiveParkState(releasedItem, false, 10, 20, 30, 1.5)
M.parkFromClientSnapshot(releasedItem)
receiveParkState(deletedItem, true)
deletedItem.isDeleted = true

completeSync(item)
completeSync(releasedItem)
M.updatePendingParkStates(250)
assert(not item.components[1].visible and not item.isAddedToPhysics and M.isParked(item),
    "a deferred park hides the item and removes it from physics after postReadStream")
assert(releasedItem.components[1].visible and releasedItem.isAddedToPhysics and not M.isParked(releasedItem),
    "release before synchronization supersedes the deferred park")
local pose = releasedItem.pose
assert(pose[1] == 10 and pose[2] == 20 and pose[3] == 30 and pose[4] == 1.5,
    "keep the latest server pose")
assert(not M.isParked(deletedItem), "discard pending state for deleted items")

receiveParkState(item, false, 5, 6, 7, 0)
assert(item.components[1].visible and item.isAddedToPhysics and not M.isParked(item)
    and item.pose[1] == 5, "an already synchronized item is released immediately")

local snapshotItem = newVehicle()
M.parkFromClientSnapshot(snapshotItem)
completeSync(snapshotItem)
M.updatePendingParkStates(250)
assert(M.isParked(snapshotItem), "a joining client can also park an item from a snapshot alone")

local oldMissionItem = newVehicle()
receiveParkState(oldMissionItem, true)
M.resetPendingParkStates()
completeSync(oldMissionItem)
M.updatePendingParkStates(250)
assert(not M.isParked(oldMissionItem) and oldMissionItem.components[1].visible,
    "mission unload clears pending states")

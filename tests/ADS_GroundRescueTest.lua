-- Fall-through rescue: a loose grippable object that tunnelled below the
-- terrain returns to its last position above ground; held, stored, mounted,
-- shallow (service pit) and non-grippable objects are left alone.
-- Run from the mod root: python tests/run_tests.py ADS_GroundRescueTest.lua

unpack = unpack or table.unpack
g_currentModName = "ADS"
g_currentModDirectory = "mods/ADS/"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_Canisters.lua")
local M = ADS_Canisters
local config = ADS_Config.HAND_TOOLS

g_terrainNode = 1
local terrainHeight = 10
function getTerrainHeightAtWorldPos() return terrainHeight end
local positions, velocities = {}, {}
function getWorldTranslation(node) return unpack(positions[node]) end
function getWorldRotation() return 0.3, 1.2, 0.1 end

local grippable = {}
M.isGrippable = function(vehicle) return grippable[vehicle] == true end

local function newObject(node, isGrippable)
    local object = {rootNode = node, isAddedToPhysics = true, components = {{node = node}}}
    function object:setAbsolutePosition(x, y, z, rx, ry, rz)
        assert(not self.isAddedToPhysics, "the body leaves physics before it is moved")
        positions[node] = {x, y, z}
        self.placedRotation = {rx, ry, rz}
    end
    function object:removeFromPhysics() self.isAddedToPhysics = false end
    function object:addToPhysics()
        self.isAddedToPhysics = true
        velocities[node] = {0, 0, 0}
    end
    positions[node] = {0, terrainHeight, 0}
    grippable[object] = isGrippable ~= false
    return object
end

local pliers = newObject(11)
local pitTool = newObject(12)
local stored = newObject(13)
local tractor = newObject(14, false)
g_currentMission = {vehicleSystem = {vehicles = {pliers, pitTool, stored, tractor}}}

local function tick()
    M.updateGroundRescueServer(config.GROUND_RESCUE_CHECK_MS)
end

-- First pass registers the objects and records their safe positions.
positions[11] = {1, 10.02, 2}
tick()

positions[11] = {1.5, terrainHeight - config.GROUND_RESCUE_DEPTH - 0.5, 2.5}
velocities[11] = {0, -9, 0}
positions[12] = {5, terrainHeight - 1.5, 5}       -- resting in a service pit
stored.isAddedToPhysics = false
positions[13] = {7, -50, 7}
positions[14] = {9, -50, 9}
tick()

local x, y, z = unpack(positions[11])
assert(x == 1 and z == 2 and math.abs(y - (10.02 + config.GROUND_RESCUE_LIFT)) < 1e-9,
    "a tunnelled object is dropped again above its last place on the surface")
assert(velocities[11][2] == 0 and pliers.isAddedToPhysics, "the object is back in physics and at rest")
assert(pliers.placedRotation[1] == 0 and pliers.placedRotation[2] == 1.2 and pliers.placedRotation[3] == 0,
    "the object is laid flat and keeps its heading")
assert(positions[12][2] == terrainHeight - 1.5, "an object in a service pit is not moved")
assert(positions[13][2] == -50, "an object outside physics (stored or held) is not moved")
assert(positions[14][2] == -50, "only grippable objects are watched")

-- A sinking object (already a little into the ground) is not a safe place.
positions[11] = {6, terrainHeight - 0.3, 6}
tick()
positions[11] = {6, terrainHeight - config.GROUND_RESCUE_DEPTH - 1, 6}
tick()
x, y, z = unpack(positions[11])
assert(x == 1 and z == 2, "a place already inside the ground is never used as a return point")

-- Without a recorded safe place the object goes onto the terrain where it is.
local fresh = newObject(15)
table.insert(g_currentMission.vehicleSystem.vehicles, fresh)
positions[15] = {3, -40, 4}
-- Registered by this scan but never seen above ground: it is rescued in place.
M.updateGroundRescueServer(config.GROUND_RESCUE_SCAN_MS)
x, y, z = unpack(positions[15])
assert(x == 3 and z == 4 and math.abs(y - (terrainHeight + config.GROUND_RESCUE_LIFT)) < 1e-9,
    "an object never seen above ground is put onto the terrain at its position")

print("ADS ground rescue passed")

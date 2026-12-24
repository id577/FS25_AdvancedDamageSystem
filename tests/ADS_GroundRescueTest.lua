-- Fall-through rescue returns a loose ratchet or filter pliers to the surface.
-- Other items, shop previews and tools in storage or in a service pit are left alone.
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

local function newObject(node, itemPath)
    local object = {
        rootNode = node,
        isAddedToPhysics = true,
        components = {{node = node}},
        customEnvironment = itemPath ~= nil and g_currentModName or nil,
        configFileName = itemPath ~= nil and g_currentModDirectory .. itemPath or nil
    }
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
    return object
end

local pliers = newObject(11, "objects/toolBox/filterPliersItem.xml")
local pitTool = newObject(12, "objects/toolBox/ratchetItem.xml")
local stored = newObject(13, "objects/toolBox/filterPliersItem.xml")
local tractor = newObject(14)
local wrench = newObject(16, "objects/toolBox/impactWrenchItem.xml")
local cartridge = newObject(17, "objects/greaseCartridge/greaseCartridge.xml")
assert(M.isGrippable(wrench) and M.isGrippable(cartridge), "excluded objects are still grippable")
-- The shop hall lies far below the terrain: its preview items are not fallen tools.
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 4}
local previews = {}
for i, path in ipairs({"objects/drumPump/drumPumpItem.xml", "objects/toolBox/ratchetItem.xml",
    "objects/toolBox/filterPliersItem.xml"}) do
    previews[i] = newObject(20 + i, path)
    previews[i].propertyState = VehiclePropertyState.SHOP_CONFIG
    positions[20 + i] = {20 + i, -100, 20}
end
local ownedPump = newObject(24, "objects/drumPump/drumPumpItem.xml")
ownedPump.propertyState = VehiclePropertyState.OWNED
positions[24] = {24, -100, 24}
g_currentMission = {vehicleSystem = {vehicles = {pliers, pitTool, stored, tractor, wrench, cartridge,
    previews[1], previews[2], previews[3], ownedPump}}}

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
positions[16] = {10, -50, 10}
positions[17] = {11, -50, 11}
tick()

local x, y, z = unpack(positions[11])
assert(x == 1 and z == 2 and math.abs(y - (10.02 + config.GROUND_RESCUE_LIFT)) < 1e-9,
    "a tunnelled object is dropped again above its last place on the surface")
assert(velocities[11][2] == 0 and pliers.isAddedToPhysics, "the object is back in physics and at rest")
assert(pliers.placedRotation[1] == 0 and pliers.placedRotation[2] == 1.2 and pliers.placedRotation[3] == 0,
    "the object is laid flat and keeps its heading")
assert(positions[12][2] == terrainHeight - 1.5, "an object in a service pit is not moved")
assert(positions[13][2] == -50, "an object outside physics (stored or held) is not moved")
assert(positions[14][2] == -50, "the tractor is not rescued")
assert(positions[16][2] == -50, "the impact wrench is not rescued")
assert(positions[17][2] == -50, "the grease cartridge is not rescued")
for i, preview in ipairs(previews) do
    assert(positions[20 + i][2] == -100 and preview.placedRotation == nil, "a shop preview stays in the shop hall")
end
assert(positions[24][2] == terrainHeight + config.GROUND_RESCUE_LIFT, "an owned pump is still rescued")

-- A sinking object (already a little into the ground) is not a safe place.
positions[11] = {6, terrainHeight - 0.3, 6}
tick()
positions[11] = {6, terrainHeight - config.GROUND_RESCUE_DEPTH - 1, 6}
tick()
x, y, z = unpack(positions[11])
assert(x == 1 and z == 2, "a place already inside the ground is never used as a return point")

-- Without a recorded safe place the object goes onto the terrain where it is.
local fresh = newObject(15, "objects/toolBox/ratchetItem.xml")
table.insert(g_currentMission.vehicleSystem.vehicles, fresh)
positions[15] = {3, -40, 4}
-- Registered by this scan but never seen above ground: it is rescued in place.
M.updateGroundRescueServer(config.GROUND_RESCUE_SCAN_MS)
x, y, z = unpack(positions[15])
assert(x == 3 and z == 4 and math.abs(y - (terrainHeight + config.GROUND_RESCUE_LIFT)) < 1e-9,
    "an object never seen above ground is put onto the terrain at its position")

print("ADS ground rescue passed")

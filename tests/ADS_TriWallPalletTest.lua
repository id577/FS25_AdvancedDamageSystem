dofile("scripts/ADS_Units.lua")
-- Tri-wall parts pallet: two separate compartments in one ADS_VehicleToolBox
-- storage, the wheel of the player's side, saving beyond one wheel of slots.
g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_TriWallPallet.lua")
dofile("scripts/items/ADS_ToolCase.lua")
g_currentModName, g_currentModDirectory = nil, nil

local Box, Pallet = ADS_VehicleToolBox, ADS_TriWallPallet
local cfg = ADS_Config.TRIWALL_PALLET
local perSide = cfg.SLOTS_PER_SIDE
local function noop() end

-- Positions: compartment 1 faces +x, compartment 2 faces -x.
local position = {pallet = {0, 0, 0}, triWallCompartment1 = {0.6, 0.9, 0}, triWallCompartment2 = {-0.6, 0.9, 0},
    player = {1.5, 0, 0}}
function getWorldTranslation(node) return unpack(position[node]) end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x - nx, y - ny, z - nz
end
function localToWorld(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return x + nx, y + ny, z + nz
end
function getWorldRotation() return 0, 0, 0 end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
I3DUtil = {indexToObject = function(_, name) return name end}
Logging = {warning = noop, info = noop}
NetworkUtil = {getObjectId = function(object) return object.id end}

VehiclePropertyState = {SHOP_CONFIG = 3}

local access, speed = true, 0
g_server = {}
g_currentMission = {accessHandler = {canPlayerAccess = function() return access end}, vehicleSystem = {vehicles = {}}}
g_i18n = {getText = function(_, key)
    local texts = {ads_triwall_pallet_store = "Put into this side (%d/%d)", ads_canister_title = "Canister", ads_vehicle_toolbox_take = "Take: %s",
        ads_vehicle_toolbox_empty_slot = "Empty slot %d of %d", ads_vehicle_toolbox_canister = "%s (%s / %s)"}
    return texts[key] or key
end}
g_i18n.formatVolume = function(_, liters) return tostring(liters) .. " l" end
g_fillTypeManager = {getFillTypeByIndex = function() return {title = "Engine oil"} end}
ADS_Utils = {getDropPositionBesideVehicle = function() return 0, 0, 0 end}

-- Parked items: stored = hidden in a container, held = in the player's hands.
local held
ADS_Canisters = {
    TITLE_KEY = "ads_canister_title",
    CANISTER_CAPACITY_LITERS = 10,
    getCanisterFluid = function(item) return item.fluid, 10, 10 end,
    isGreaseCartridgeItem = function() return false end,
    isToolItem = function() return false end,
    isCanisterHandTool = function(tool) return tool.canister ~= nil end,
    isParked = function(item) return item.stored == true end,
    isStored = function(item) return item.stored == true end,
    parkStoredServer = function(item) item.stored = true end,
    unparkStoredServer = function(item) item.stored = false; return true end,
    storeHeldServer = function(_, _, item) held = nil; item.stored = true; return true end,
    canTakeIntoHands = function() return true end,
    isGrippable = function() return true end,
    gripStoredServer = function(_, item) item.stored = false; held = {canister = item}; return true end,
    getCaseToolSlot = function() return nil end,
    CASE_TOOL_ITEMS = {},
    getToolItemIcon = function() return nil end,
}
local nextId = 100
local function newCanister()
    nextId = nextId + 1
    return {id = nextId, uniqueId = "item" .. nextId, fluid = 7, getOwnerFarmId = function() return 1 end}
end
local function hold(item)
    held = {canister = item, getCanisterVehicle = function(tool) return tool.canister end}
end
local player = {
    rootNode = "player", farmId = 1,
    getIsInVehicle = function() return false end,
    getHeldHandTool = function() return held end,
    getAreHandsHoldingObject = function() return false end,
}

local pallet = {
    id = 1, components = {}, i3dMappings = {}, isServer = true, isClient = true, rootNode = "pallet",
    getLastSpeed = function() return speed end,
    getOwnerFarmId = function() return 1 end,
    getFullName = function() return "Tri-wall pallet" end,
    raiseActive = noop,
}
pallet["spec_ADS_TEST.adsTriWallPallet"] = {}
Pallet.onLoad(pallet)
assert(pallet["spec_ADS_TEST.adsTriWallPallet"].loadEnabled, "the server watches the loading zone")
assert(Pallet.isPallet(pallet) and Box.isLocker(pallet) and Box.isContainer(pallet))
assert(Box.getSlotCount(pallet) == 2 * perSide, "both compartments are stored in one container")
assert(Box.getLockerStoreTextKey(pallet) == "ads_triwall_pallet_store")

-- Compartment on the player's side.
local first, count = Box.getSlotRange(pallet, player)
assert(first == 1 and count == perSide, "standing at +x opens compartment 1")
assert(Box.getLockerMarker(pallet, player) == "triWallCompartment1")
assert(Box.getNearLocker(player) == pallet)
position.player = {-1.5, 0, 0}
first, count = Box.getSlotRange(pallet, player)
assert(first == perSide + 1 and count == perSide, "standing at -x opens compartment 2")
assert(Box.getLockerMarker(pallet, player) == "triWallCompartment2")
assert(Pallet.getStorageDisplayMarker(pallet, player) == "triWallCompartment2")

-- Out of reach: no compartment and no access, but the nearer marker is drawn.
do
    position.player = {0, 0.9, 1}
    local marker, _, previewOnly = Box.getLockerDisplayMarker(pallet, player, true)
    assert(marker and previewOnly and not Box.getLockerMarker(pallet, player))
    local margin = ADS_Config.SERVICE_POINTS.CONE_PREVIEW_MARGIN
    for _, delta in ipairs({-0.01, 0.01}) do
        position.player = {-0.6 - cfg.LOCKER_REACH - margin - delta, 0.9, 0}
        local marker, gap = Box.getLockerDisplayMarker(pallet, player)
        assert(marker == "triWallCompartment2" and (gap <= margin) == (delta < 0))
        assert(Box.getLockerMarker(pallet, player) == nil and select(2, Box.getSlotRange(pallet, player)) == 0,
            "previewing a compartment does not grant access to its slots")
    end
end
position.player = {-4, 0, 0}
assert(Box.getSlotRange(pallet, player) == 1 and select(2, Box.getSlotRange(pallet, player)) == 0)
assert(Box.getAccessBlock(pallet, player, 0) == Box.FEEDBACK.UNAVAILABLE)
assert(Pallet.getStorageDisplayMarker(pallet, player) == "triWallCompartment2")
assert(Box.getNearLocker(player) == nil)
-- The server's latency tolerance still reaches the compartment.
assert(Box.getAccessBlock(pallet, player, 2.0) == nil)
assert(Box.getSlotRange(pallet, player, 2.0) == perSide + 1)
-- Moving or without farm access: closed.
position.player = {1.5, 0, 0}
speed = 1
assert(Box.getAccessBlock(pallet, player, 0) ~= nil and Pallet.getStorageDisplayMarker(pallet, player) == nil)
speed, access = 0, false
assert(Box.getAccessBlock(pallet, player, 0) ~= nil)
access = true

-- Store into compartment 1, then compartment 2: each side fills its own slots.
local a, b = newCanister(), newCanister()
hold(a)
assert(Box.requestServer(pallet, player, Box.ACTION_STORE))
assert(Box.getSlots(pallet)[1] == a and Box.getStoredContainer(a) == pallet)
position.player = {-1.5, 0, 0}
hold(b)
local action, text = ADS_ToolCase.getReturnChoice(pallet, player)
assert(action == Box.ACTION_STORE and text == "Put into this side (1/" .. perSide .. ")",
    "the store button counts the slots of this side only")
assert(Box.requestServer(pallet, player, Box.ACTION_STORE))
assert(Box.getSlots(pallet)[perSide + 1] == b, "the other side starts at its own first slot")
assert(select(1, Box.getUsedCount(pallet)) == 2 and select(2, Box.getUsedCount(pallet)) == 2 * perSide)
local used, total = Box.getUsedCount(pallet, player)
assert(used == 1 and total == perSide)

-- The wheel shows this side: entry 1 is b, the others are empty.
held = nil
local options = Box.getMenuOptions(pallet, player)
assert(#options == perSide and options[1].text == "Take: Canister — Engine oil (10 l / 10 l)" and options[2].empty)
-- Taking wheel entry 1 here takes slot perSide + 1, never compartment 1's item.
assert(options[1].item == b and Box.requestServer(pallet, player, 1, nil, options[1].item))
assert(held ~= nil and held.canister == b and Box.getSlots(pallet)[perSide + 1] == nil and Box.getSlots(pallet)[1] == a)
assert(ADS_ToolCase.hasTakenItem(pallet, player, 1), "the wheel entry maps to this side's slot")
held = nil
assert(not Box.requestServer(pallet, player, perSide + 1, nil, a), "entries beyond one side are refused")

-- A full side refuses more items while the other side still has room.
for slot = perSide + 1, 2 * perSide do
    assert(Box.storeItemServer(pallet, slot, newCanister()))
end
hold(newCanister())
assert(ADS_ToolCase.getReturnChoice(pallet, player) == nil, "no store button at a full side")
assert(not Box.requestServer(pallet, player, Box.ACTION_STORE))
position.player = {1.5, 0, 0}
assert(Box.requestServer(pallet, player, Box.ACTION_STORE), "the other side is still open")

-- Loading zone: an item let go of on top is stored in the first free slot
-- of either compartment, once it has rested there for the delay.
position.triWallLoadTrigger = {0, 1.35, 0}
local zoneItems = {}
g_currentMission.vehicleSystem.vehicles = zoneItems
local function putItem(item, name, x, y, z)
    item.rootNode = name
    position[name] = {x, y, z}
    zoneItems[#zoneItems + 1] = item
end
local scan = cfg.LOAD_SCAN_INTERVAL_MS
local function tick(ms)
    for _ = 1, math.ceil(ms / scan) do Pallet.onUpdate(pallet, scan) end
end
local spec = pallet["spec_ADS_TEST.adsTriWallPallet"]
local dropped = newCanister()
local expectedSlot = Box.getFirstEmptySlot(pallet)
assert(expectedSlot == 3, "slots 1 and 2 of compartment 1 are taken")
putItem(dropped, "droppedRoot", 0.2, 1.22, -0.1) -- root on the lid
local handNode = "droppedRoot" -- still in someone's hands
g_currentMission.playerSystem = {getPlayerCount = function() return 1 end, getPlayerByIndex = function()
    return {hands = {spec_hands = {heldItemNode = handNode}}}
end}
local delay = cfg.LOAD_TRIGGER_DELAY_MS
tick(delay * 3)
assert(Box.getStoredContainer(dropped) == nil, "an item still in the hands is not stored")
handNode = nil -- let go
tick(delay - scan)
assert(Box.getStoredContainer(dropped) == nil, "not before it rests for the delay")
tick(2 * scan)
assert(Box.getStoredContainer(dropped) == pallet, "stored after the delay")
assert(Box.getSlots(pallet)[expectedSlot] == dropped, "first free slot of either compartment")
assert(next(spec.loading) == nil)

-- Outside the 0.7 x 0.7 m zone, below the lid or high above: not loaded.
local beside = newCanister()
putItem(beside, "besideRoot", 0.5, 1.22, 0)
local under = newCanister()
putItem(under, "underRoot", 0, 0.9, 0)
local above = newCanister()
putItem(above, "aboveRoot", 0, 2.2, 0)
tick(delay * 2)
assert(Box.getStoredContainer(beside) == nil and Box.getStoredContainer(under) == nil
    and Box.getStoredContainer(above) == nil, "only the zone on the lid loads")

-- Another farm's item and an incompatible item stay where they are.
local foreign = newCanister()
foreign.getOwnerFarmId = function() return 2 end
local bulky = newCanister()
bulky.fluid = nil
putItem(foreign, "foreignRoot", -0.2, 1.25, 0.2)
putItem(bulky, "bulkyRoot", 0, 1.3, 0)
tick(delay * 2)
assert(Box.getStoredContainer(foreign) == nil and Box.getStoredContainer(bulky) == nil)
assert(spec.loading[foreign] ~= nil and spec.loading[foreign].refused == Box.FEEDBACK.NOT_ALLOWED,
    "the refusal is remembered (logged once)")
-- Leaving the zone forgets the item.
position.foreignRoot, position.bulkyRoot = {5, 0, 0}, {5, 0, 0}
tick(scan)
assert(next(spec.loading) == nil, "items that leave are forgotten")
-- The pallet itself never counts as a dropped item.
position.pallet = {0, 1.3, 0}
zoneItems[#zoneItems + 1] = pallet
tick(delay * 2)
assert(next(spec.loading) == nil)
position.pallet = {0, 0, 0}
g_currentMission.playerSystem = nil
g_currentMission.vehicleSystem.vehicles = {}

-- Idle cost: only items near the zone are checked every scan; one shared
-- pass over all vehicles finds them again every LOAD_NEAR_REFRESH_MS.
do
    local reads = {}
    local baseTranslation = getWorldTranslation
    getWorldTranslation = function(node)
        reads[node] = (reads[node] or 0) + 1
        return baseTranslation(node)
    end
    local vehicles = {}
    g_currentMission.vehicleSystem.vehicles = vehicles
    local far = {}
    for index = 1, 50 do
        far[index] = newCanister()
        putItem(far[index], "far" .. index, 30 + index, 0, 0)
        vehicles[#vehicles + 1] = far[index]
    end
    local near = newCanister()
    putItem(near, "nearRoot", 3, 0.2, 0)
    vehicles[#vehicles + 1] = near
    local refresh = cfg.LOAD_NEAR_REFRESH_MS
    assert(refresh > 3 * scan and cfg.LOAD_NEAR_RADIUS >= 3, "the test needs scans between passes")
    tick(scan) -- new vehicles: a pass at once
    reads = {}
    tick(3 * scan)
    assert(reads.far1 == nil and reads.far50 == nil, "far items are not read between passes")
    assert(reads.nearRoot == 3, "a near item is checked every scan")
    tick(scan)
    assert(reads.far1 == 1 and reads.far50 == 1, "one pass after LOAD_NEAR_REFRESH_MS")

    -- A near item carried onto the lid and let go of: stored after the same delay as before.
    local handNode = "nearRoot"
    g_currentMission.playerSystem = {getPlayerCount = function() return 1 end, getPlayerByIndex = function()
        return {hands = {spec_hands = {heldItemNode = handNode}}}
    end}
    position.nearRoot = {0.1, 1.22, 0}
    tick(delay * 2)
    assert(Box.getStoredContainer(near) == nil, "still in the hands")
    handNode = nil
    tick(delay - scan)
    assert(Box.getStoredContainer(near) == nil, "not before the delay")
    tick(2 * scan)
    assert(Box.getStoredContainer(near) == pallet, "a carried item loads as before")

    -- A new item (a delivery part) spawned on the lid starts a pass at once.
    local spawned = newCanister()
    putItem(spawned, "spawnedRoot", -0.1, 1.22, 0.1)
    vehicles[#vehicles + 1] = spawned
    tick(delay - scan)
    assert(Box.getStoredContainer(spawned) == nil)
    tick(2 * scan)
    assert(Box.getStoredContainer(spawned) == pallet, "a spawned item loads after the delay as before")

    -- A far item that reaches the lid between passes is found by the next pass.
    position.far2 = {0, 1.22, 0}
    tick(refresh + delay + scan)
    assert(Box.getStoredContainer(far[2]) == pallet, "found by the next pass")

    -- The pallet moved (on a trailer, on forks): a pass at once at its new place.
    position.far5 = {35, 1.22, 0}
    position.triWallLoadTrigger = {35, 1.35, 0}
    tick(scan)
    assert(spec.loading[far[5]] ~= nil, "a moved pallet finds the items at its new place at once")
    tick(delay)
    assert(Box.getStoredContainer(far[5]) == pallet)
    position.triWallLoadTrigger = {0, 1.35, 0}

    -- Two pallets share one pass over all vehicles.
    local other = {
        id = 3, components = {}, i3dMappings = {}, isServer = true, isClient = true, rootNode = "pallet",
        getLastSpeed = function() return 0 end, getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Tri-wall pallet" end, raiseActive = noop,
    }
    other["spec_ADS_TEST.adsTriWallPallet"] = {}
    Pallet.onLoad(other)
    tick(refresh) -- both pallets in sync
    Pallet.onUpdate(other, refresh)
    reads = {}
    for _ = 1, math.ceil(refresh / scan) do
        Pallet.onUpdate(pallet, scan)
        Pallet.onUpdate(other, scan)
    end
    assert(reads.far50 == 1, "one pass for all pallets")
    assert(#other["spec_ADS_TEST.adsTriWallPallet"].nearItems == #spec.nearItems)
    Box.onVehicleDelete(other)
    Pallet.onDelete(other)
    other.isDeleted = true

    getWorldTranslation = baseTranslation
    g_currentMission.playerSystem = nil
    g_currentMission.vehicleSystem.vehicles = {}
end

-- Auto loading setting: off for everyone (admin).
do
    local vehicles = {}
    g_currentMission.vehicleSystem.vehicles = vehicles

    -- Admin setting off: nothing is scanned or stored.
    cfg.AUTO_LOAD_ENABLED = false
    local resting = newCanister()
    putItem(resting, "restingRoot", -0.1, 1.22, 0)
    vehicles[#vehicles + 1] = resting
    local reads = 0
    local baseTranslation = getWorldTranslation
    getWorldTranslation = function(node) reads = reads + 1; return baseTranslation(node) end
    local wakes = 0
    pallet.raiseActive = function() wakes = wakes + 1 end
    tick(delay * 4)
    getWorldTranslation = baseTranslation
    assert(reads == 0, "no scan while auto loading is off for everyone")
    assert(wakes == 0, "the pallet may sleep while auto loading is off")
    assert(Box.getStoredContainer(resting) == nil, "nothing loads while it is off")
    Pallet.onConfigChanged()
    assert(wakes == 0, "a settings change with auto loading still off wakes nothing")
    cfg.AUTO_LOAD_ENABLED = true
    Pallet.onConfigChanged()
    assert(wakes == 1, "turning auto loading on wakes the pallet")
    pallet.raiseActive = noop
    tick(scan)
    assert(Box.getStoredContainer(resting) == nil)
    tick(delay + scan)
    assert(Box.getStoredContainer(resting) == pallet, "on again: loads after the usual delay")
    g_currentMission.vehicleSystem.vehicles = {}
end

-- Compartment 1 full: drops go to compartment 2; both full: refused.
for slot = 1, perSide do
    if Box.getSlots(pallet)[slot] == nil then assert(Box.storeItemServer(pallet, slot, newCanister())) end
end
local spill = newCanister()
assert(Box.storeDroppedServer(pallet, spill) == false and select(2, Box.storeDroppedServer(pallet, spill)) == Box.FEEDBACK.FULL,
    "a drop onto a full pallet is refused")
assert(Box.getStoredContainer(spill) == nil)

-- Saving and loading keep slots beyond one wheel.
local saved = {}
local xml = {
    setValue = function(_, key, value) saved[key] = value end,
    getValue = function(_, key) return saved[key] end,
    hasProperty = function(_, key) return saved[key .. "#slot"] ~= nil end,
}
Box.saveState(pallet, xml, "pallet")
local savedSlots = {}
for index = 0, 2 * perSide do
    local slot = saved[string.format("pallet.toolBox.item(%d)#slot", index)]
    if slot ~= nil then savedSlots[slot] = saved[string.format("pallet.toolBox.item(%d)#uniqueId", index)] end
end
assert(savedSlots[2 * perSide] ~= nil and savedSlots[1] == a.uniqueId, "every slot of both sides is saved")

local copy = {
    id = 2, components = {}, i3dMappings = {}, isServer = true, isClient = true, rootNode = "pallet",
    getLastSpeed = function() return 0 end,
    getOwnerFarmId = function() return 1 end,
    getFullName = function() return "Tri-wall pallet" end,
}
copy["spec_ADS_TEST.adsTriWallPallet"] = {}
Pallet.onLoad(copy)
Box.onVehicleDelete(pallet)
Pallet.onDelete(pallet)
pallet.isDeleted = true
-- The items stay in the world (stored) and are found again by uniqueId.
local all = {}
for slot, uniqueId in pairs(savedSlots) do
    local item = {id = 500 + slot, uniqueId = uniqueId, fluid = 7, stored = true, getOwnerFarmId = function() return 1 end}
    all[#all + 1] = item
end
g_currentMission.vehicleSystem.vehicles = all
Box.loadState(copy, xml, "pallet")
Box.update(16)
local restored = Box.getSlots(copy)
assert(restored[2 * perSide] ~= nil and restored[2 * perSide].uniqueId == savedSlots[2 * perSide])
assert(restored[1] ~= nil and restored[1].uniqueId == a.uniqueId)
local netCount, ids = Box.getNetworkState(copy)
assert(netCount == 2 * perSide and ids[2 * perSide] ~= 0, "clients receive both compartments")

-- Supply: work on a vehicle within SUPPLY_RADIUS takes items out of the
-- pallet and puts them down beside that vehicle.
local tractor = {rootNode = "tractor", distance = cfg.SUPPLY_RADIUS - 1}
position.tractor = {10, 0, 0}
ADS_Utils.getDistanceToVehicleBounds = function(vehicle) return vehicle.distance end
local dropOffsets = {}
ADS_Utils.getDropPositionBesideVehicle = function(_, offset)
    dropOffsets[#dropOffsets + 1] = offset
    return 11, 0, offset
end
local unparkedAt
ADS_Canisters.unparkStoredServer = function(item, x, y, z) item.stored = false; unparkedAt = {x, y, z}; return true end
local suppliedItem = restored[1]
assert(Pallet.getSupplyPallet(suppliedItem, tractor) == copy, "a pallet within the radius supplies its items")
tractor.distance = cfg.SUPPLY_RADIUS + 0.5
assert(Pallet.getSupplyPallet(suppliedItem, tractor) == nil, "too far to supply")
assert(not Pallet.pullToVehicleServer(suppliedItem, tractor), "nothing is taken out from too far")
assert(Box.getSlots(copy)[1] == suppliedItem)
tractor.distance = 3
assert(Pallet.pullToVehicleServer(suppliedItem, tractor), "taken out for the vehicle")
assert(Box.getSlots(copy)[1] == nil and Box.getStoredContainer(suppliedItem) == nil, "its slot is free again")
assert(unparkedAt[1] == 11, "put down beside the vehicle")
assert(Pallet.getSupplyPallet(suppliedItem, tractor) == nil, "a loose item is no longer supplied")
assert(Pallet.pullToVehicleServer(restored[2 * perSide], tractor))
assert(dropOffsets[1] ~= dropOffsets[2], "items taken out one after another do not land on one spot")
assert(Pallet.getSupplyPallet(newCanister(), tractor) == nil, "items outside a pallet are not supplied")

-- Parts of every size: the pallet takes medium and large parts boxes that
-- tool boxes, cases and the station locker refuse.
ADS_SparePartsBox = {
    isBox = function(item) return item.box ~= nil end,
    isReserved = function(item) return item.box.reserved == true end,
    isLooseFilter = function() return false end,
    getState = function(item) return item.box end,
}
local sizes = ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES
local smallBox = {box = sizes.S}
local largeBox = {box = sizes.L}
local mediumBox = {box = sizes.M}
local toolBox = {}
assert(Box.getItemKind(smallBox) == Box.KIND.PARTS_BOX, "small boxes fit everywhere")
assert(Box.getItemKind(largeBox) == nil and Box.getItemKind(largeBox, toolBox) == nil, "large boxes: not in a tool box")
assert(Box.getItemKind(largeBox, copy) == Box.KIND.PARTS_BOX, "large boxes fit the pallet")
assert(Box.getItemKind(mediumBox, copy) == Box.KIND.PARTS_BOX, "medium boxes fit the pallet")
assert(select(2, Box.getItemKind({box = {width = 0.8, height = 0.6, length = 0.5, reserved = true}}, copy))
    == Box.FEEDBACK.RESERVED, "a reserved box stays with its order")
ADS_SparePartsBox = nil

-- Parts only: tools and grease cartridges stay out of the pallet.
do
    local tool = {configFileName = "objects/impactWrench/impactWrench.xml"}
    ADS_Canisters.isToolItem = function(item) return item == tool end
    assert(Box.getItemKind(tool) == Box.KIND.TOOL, "a tool is a tool")
    assert(Box.getItemKind(tool, toolBox) == Box.KIND.TOOL, "tool boxes take tools")
    assert(Box.getItemKind(tool, copy) == nil
        and select(2, Box.getItemKind(tool, copy)) == Box.FEEDBACK.NOT_ALLOWED, "the pallet refuses tools")
    ADS_Canisters.isToolItem = function() return false end
    local cartridge = {}
    ADS_Canisters.isGreaseCartridgeItem = function(item) return item == cartridge end
    assert(Box.getItemKind(cartridge) == Box.KIND.CARTRIDGE)
    assert(Box.getItemKind(cartridge, copy) == nil, "the pallet refuses grease cartridges")
    ADS_Canisters.isGreaseCartridgeItem = function() return false end
    assert(Box.getItemKind(newCanister(), copy) == Box.KIND.CANISTER, "canisters still fit")
end

-- Packaged parts orders arrive packed in pallets of 24 slots, a single part too.
do
    local loads = {}
    VehicleLoadingState = {OK = 1, ERROR = 2}
    Utils = {getFilename = function(name, dir) return (dir or "") .. name end}
    VehicleLoadingData = {new = function()
        local data = {}
        function data:setFilename(name) self.filename = name end
        function data:setPosition(x, y, z) self.position = {x, y, z} end
        function data:setPropertyState(state) self.propertyState = state end
        function data:setOwnerFarmId(farmId) self.farmId = farmId end
        function data:load(callback, target, arguments)
            loads[#loads + 1] = {data = self, callback = callback, target = target, arguments = arguments}
        end
        return data
    end}
    VehiclePropertyState.OWNED = 1
    -- Pallets reserve one shop place each, like the shop pickup of parts.
    local reserved
    ADS_Utils.reserveStoreDeliveryPlaces = function(specs, deferCommit)
        reserved = {specs = specs, deferCommit = deferCommit}
        local spots = {}
        for i = 1, #specs do spots[i] = {10 * i, 0, 5, 0.25} end
        return spots, function() end
    end
    local spots = Pallet.reserveDeliveryPlaces(2)
    assert(#spots == 2 and #reserved.specs == 2 and reserved.deferCommit == true, "one deferred place per pallet")
    assert(reserved.specs[1].filename:find("objects/triWallPallet/triWallPallet.xml", 1, true) ~= nil)
    ADS_Utils.reserveStoreDeliveryPlaces = nil
    local spawnedParts, unpacked = {}, {}
    local function newPart(index)
        local part = {}
        function part.spawn(partPosition, onStored)
            local item = newCanister()
            spawnedParts[#spawnedParts + 1] = {index = index, position = partPosition, part = item}
            if onStored ~= nil then onStored(item) end
        end
        function part.unpack() unpacked[#unpacked + 1] = index end
        return part
    end
    local results = {}
    local function onPallet(loaded) results[#results + 1] = loaded end
    assert(not Pallet.deliverPartsServer(1, {}, {{0, 0, 0}}, onPallet), "no parts, no pallet")
    assert(#loads == 0)
    assert(Pallet.deliverPartsServer(1, {newPart(1)}, {{0, 0, 0}}, onPallet), "a single part is packed")
    assert(#loads == 1)
    table.remove(loads, 1)
    local parts = {}
    for index = 1, 2 * perSide + 2 do parts[index] = newPart(index) end
    assert(Pallet.deliverPartsServer(1, parts, {{4, 0, 5, 0.5}, {7, 0, 5, 0.5}}, onPallet),
        "an order of 26 parts is packed")
    assert(#loads == 2, "one pallet per 24 parts")
    assert(loads[1].data.filename:find("objects/triWallPallet/triWallPallet.xml", 1, true) ~= nil)
    assert(loads[1].data.farmId == 1, "the buyer's pallet")
    assert(loads[1].data.position[1] == 4 and loads[2].data.position[1] == 7, "each pallet on its reserved place")
    assert(#loads[1].arguments.parts == 2 * perSide and #loads[2].arguments.parts == 2)
    -- The first pallet loads: its parts go into slots 1..24.
    local delivered = {
        id = 7, components = {}, i3dMappings = {}, isServer = true, isClient = true, rootNode = "pallet",
        getLastSpeed = function() return 0 end, getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Tri-wall pallet" end, raiseActive = noop,
    }
    delivered["spec_ADS_TEST.adsTriWallPallet"] = {}
    Pallet.onLoad(delivered)
    loads[1].callback(loads[1].target, {delivered}, VehicleLoadingState.OK, loads[1].arguments)
    local slots = Box.getSlots(delivered)
    assert(#spawnedParts == 2 * perSide)
    assert(slots[1] == spawnedParts[1].part and slots[2 * perSide] == spawnedParts[2 * perSide].part,
        "every part in its own slot, over both compartments")
    assert(spawnedParts[1].position[2] > 0, "parts load above the pallet")
    assert(delivered["spec_ADS_TEST.adsTriWallPallet"].deliveredWithOrder == true, "an order pallet is marked free")
    assert(#results == 1 and results[1] == true, "the loaded pallet is reported")
    -- The second pallet fails: its parts are unpacked and it is reported.
    loads[2].callback(loads[2].target, {}, VehicleLoadingState.ERROR, loads[2].arguments)
    assert(#unpacked == 2 and unpacked[1] == 2 * perSide + 1, "the failed pallet's parts are unpacked")
    assert(#results == 2 and results[2] == false, "the failed pallet is reported for its refund")
    -- No spot for a pallet: its parts are unpacked right away.
    loads, results, unpacked = {}, {}, {}
    assert(Pallet.deliverPartsServer(1, parts, {{5, 0, 5}}, onPallet))
    assert(#loads == 1 and #unpacked == 2 and results[1] == false, "the second pallet has no place")
    Box.onVehicleDelete(delivered)
    Pallet.onDelete(delivered)
end

-- Selling: an empty pallet sells for its full price, a filled one is in use,
-- one that came free with an order is worth nothing.
do
    local sale = {
        id = 9, components = {}, i3dMappings = {}, isServer = true, isClient = true, rootNode = "pallet",
        getLastSpeed = function() return 0 end, getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Tri-wall pallet" end, raiseActive = noop,
        getPrice = function() return 100 end,
    }
    sale["spec_ADS_TEST.adsTriWallPallet"] = {}
    Pallet.onLoad(sale)
    local depreciated = function() return 37 end
    local notInUse = function() return false end
    assert(Pallet.getSellPrice(sale, depreciated) == 100, "full price, no depreciation")
    assert(Pallet.getIsInUse(sale, notInUse) == false, "an empty pallet can be sold")
    assert(Box.storeItemServer(sale, 5, newCanister()))
    assert(Pallet.getIsInUse(sale, notInUse) == true, "a pallet holding parts cannot be sold")
    Pallet.setDeliveredWithOrder(sale)
    assert(Pallet.getSellPrice(sale, depreciated) == cfg.PACKAGED_FEE, "an order pallet sells for its packaging fee")
    local written = {}
    streamWriteBool = function(_, value) written[#written + 1] = value end
    Pallet.onWriteStream(sale, 1)
    local copySale = {["spec_ADS_TEST.adsTriWallPallet"] = {}}
    streamReadBool = function() return table.remove(written, 1) end
    Pallet.onReadStream(copySale, 1)
    assert(copySale["spec_ADS_TEST.adsTriWallPallet"].deliveredWithOrder == true, "clients know it")
    local saved = {}
    Pallet.saveToXMLFile(sale, {setValue = function(_, key, value) saved[key] = value end}, "p")
    assert(saved["p#deliveredWithOrder"] == true, "saved")
    Box.onVehicleDelete(sale)
    Pallet.onDelete(sale)
end

print("Tri-wall parts pallet compartments passed")

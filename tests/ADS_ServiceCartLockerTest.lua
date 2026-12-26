-- Service cart: tools in the drawer only while it is open, the
-- rest in one storage reached from any side, and which stored items the shelf
-- display zones and tension belt geometry show.
g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
local function noop() end
Utils = {
    overwrittenFunction = function(original, wrapper)
        return function(self, ...) return wrapper(self, original, ...) end
    end,
    appendedFunction = function(original, after)
        return function(...) original(...); return after(...) end
    end
}
LoadTrigger = {loadTriggerCallback = noop}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/items/ADS_VehicleToolBox.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_ToolCase.lua")
g_currentModName, g_currentModDirectory = nil, nil

local Box = ADS_VehicleToolBox
local cfg = ADS_Config.FIELD_SERVICE_SKID
local toolSlots, storageSlots, partSlots = cfg.CART_TOOL_SLOTS, cfg.CART_STORAGE_SLOTS, cfg.CART_PARTS_SLOTS

-- i3d positions of the service cart's markers (objects/serviceCart/serviceCart.i3d):
-- the drawer front faces +x.
local position = {cart = {0, 0, 0}, cartDrawerLocker = {0, 0.802, 0}, cartStorageLocker = {0, 0.53, 0},
    cartDrawerHandle = {0.254, 0.856, 0}, skidLockerInteractionLeft = {-0.5, 0.5, 0},
    skidLockerInteractionRight = {0.5, 0.5, 0}, player = {1.0, 0, 0}}
-- The drawer marker is turned -90 deg about Y: its local -z is world +x.
local turned = {cartDrawerLocker = true}
function getWorldTranslation(node) return unpack(position[node]) end
function worldToLocal(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    local dx, dy, dz = x - nx, y - ny, z - nz
    if turned[node] then return dz, dy, -dx end
    return dx, dy, dz
end
function localToWorld(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    if turned[node] then return nx - z, ny + y, nz + x end
    return x + nx, y + ny, z + nz
end
function getTranslation() return 0, 0.8, 0 end
function setTranslation() end
function getWorldRotation() return 0, 0, 0 end
function setVisibility() end
MathUtil = {vector3Length = function(x, y, z) return math.sqrt(x * x + y * y + z * z) end}
I3DUtil = {indexToObject = function(_, name) return name end}
Logging = {warning = noop, info = noop}
NetworkUtil = {getObjectId = function(object) return object.id end}
FillType = {UNKNOWN = 0}
VehiclePropertyState = {SHOP_CONFIG = 3}

g_server = {}
g_currentMission = {accessHandler = {canPlayerAccess = function() return true end}, vehicleSystem = {vehicles = {}}}
g_i18n = {getText = function(_, key)
    local texts = {ads_fluid_service_cart_toolbox_store = "Tool box (%d/%d)",
        ads_fluid_service_cart_partsbox_store = "Parts box (%d/%d)",
        ads_service_cart_canister_store = "Canister (%d/%d)"}
    return texts[key] or key
end}

local held
ADS_Canisters = {
    CANISTER_CAPACITY_LITERS = 10,
    getCanisterFluid = function(item) return item.fluid, item.capacity, item.capacity end,
    isGreaseCartridgeItem = function() return false end,
    isToolItem = function(item) return item.tool == true end,
    isCanisterHandTool = function(tool) return tool.canister ~= nil end,
    isParked = function(item) return item.stored == true end,
    isStored = function(item) return item.stored == true end,
    parkStoredServer = function(item) item.stored = true end,
    storeHeldServer = function(_, _, item) held = nil; item.stored = true; return true end,
}
ADS_SparePartsBox = {
    isBox = function(item) return item.filter == true or item.box ~= nil end,
    isReserved = function() return false end,
    isLooseFilter = function(item) return item.filter == true end,
    getState = function(item) return item.box end,
    getSizeName = function(state) return state.size end,
}
ADS_Config.SPARE_PARTS_BOX = ADS_Config.SPARE_PARTS_BOX or {}
local sizes = ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES
local nextId = 100
local function newItem(fields)
    nextId = nextId + 1
    local item = {id = nextId, uniqueId = "item" .. nextId, getOwnerFarmId = function() return 1 end}
    for key, value in pairs(fields) do item[key] = value end
    return item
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
local function at(x, y, z) position.player = {x, y, z} end

local function newStation(mappings)
    local station = {
        id = 1, components = {}, i3dMappings = mappings, isServer = true, isClient = false, rootNode = "cart",
        getLastSpeed = function() return 0 end,
        getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Cart" end,
        getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = function(self) self.dirty = true end,
        raiseActive = noop,
        getFillUnits = function() return {} end,
    }
    station["spec_ADS_TEST.adsFieldServiceSkid"] = {}
    ADS_FieldServiceSkid.onLoad(station)
    return station
end


local function box(size)
    local s = sizes[size]
    return newItem({box = {size = size, width = s.width, height = s.height, length = s.length}})
end

local cart = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4", cartDrawer = "0>2", cartDrawerHandle = "0>2|0"})
assert(Box.getSlotCount(cart) == toolSlots + storageSlots and toolSlots + storageSlots <= Box.MAX_STORED_SLOTS)
local spec = cart["spec_ADS_TEST.adsFieldServiceSkid"]
local wrench = newItem({tool = true})
local can10 = newItem({fluid = 7, capacity = 10})
local can30 = newItem({fluid = 7, capacity = 30})
local filter = newItem({filter = true})

-- At the drawer front with the drawer shut: the cart storage, which every side reaches.
at(1.0, 0, 0)
local first, count = Box.getSlotRange(cart, player)
assert(first == toolSlots + 1 and count == storageSlots, "a shut drawer leaves the cart storage")
assert(Box.getLockerStoreTextKey(cart, player) == "ads_service_cart_storage_store")
assert(Box.getItemKind(wrench, cart, player) == nil, "tools only go into the drawer")
for _, item in ipairs({can10, filter, box("S"), box("M"), box("L")}) do
    assert(Box.getItemKind(item, cart, player) ~= nil, "the cart storage takes parts of every size")
end
assert(Box.getItemKind(can30, cart, player) == nil, "30 l canisters stay out")
for _, where in ipairs({{-1.0, 0, 0}, {0, 0, 1.0}, {0, 0, -1.0}}) do
    at(where[1], where[2], where[3])
    assert(select(1, Box.getSlotRange(cart, player)) == toolSlots + 1, "every side reaches the cart storage")
end

-- Open the drawer at its pull: the drawer front now reaches the tools.
at(1.0, 0, 0)
assert(ADS_FieldServiceSkid.setDrawerOpenServer(cart, player, true) and spec.drawerOpen and cart.dirty)
first, count = Box.getSlotRange(cart, player)
assert(first == 1 and count == toolSlots, "the open drawer holds the tools")
assert(Box.getLockerStoreTextKey(cart, player) == "ads_service_cart_drawer_store")
assert(Box.getItemKind(wrench, cart, player) == Box.KIND.TOOL)
hold(wrench)
assert(Box.requestServer(cart, player, Box.ACTION_STORE))
assert(Box.getSlots(cart)[1] == wrench)
-- PR 353 review: 2.1 m in front of the open drawer the storage is in reach and
-- the drawer is not. The server's latency tolerance would reach the drawer
-- too; it must still pick the storage the client chose, not the drawer first.
at(2.1, 0, 0)
first = Box.getSlotRange(cart, player)
assert(first == toolSlots + 1, "client: the storage at 2.1 m")
first = Box.getSlotRange(cart, player, ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE)
assert(first == toolSlots + 1, "server: the same storage, not the drawer within its tolerance")
-- Beyond normal reach of both, the tolerance still finds a compartment.
at(2.5, 0, 0)
assert(select(2, Box.getSlotRange(cart, player)) == 0, "client: nothing in reach")
assert(select(2, Box.getSlotRange(cart, player, ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE)) > 0,
    "server: the tolerance covers a late position")
-- The cursor picks the compartment at the open drawer: on the drawer the
-- drawer, its wheel on the drawer itself; anywhere else on the cart the storage.
position.cartDrawer = {0, 0.801, 0}
worldDirectionToLocal = function(_, x, y, z) return x, y, z end
local lookRay
player.targeter = {getLastLookRay = function() return unpack(lookRay) end}
local localPlayer = g_localPlayer
g_localPlayer = player
at(1.0, 0, 0)
lookRay = {1.0, 1.6, 0, -0.8, -0.6, 0} -- from the eyes down onto the open drawer
assert(ADS_FieldServiceSkid.isAimedAtDrawer(cart, player), "the ray hits the drawer box")
assert(select(1, Box.getSlotRange(cart, player)) == 1, "cursor on the drawer: the drawer")
assert(ADS_FieldServiceSkid.getStorageMarker(cart, player) == "cartDrawer", "the drawer's wheel sits on the drawer")
assert(ADS_FieldServiceSkid.getCompartmentIndex(cart, player) == 1)
lookRay = {1.0, 1.6, 0, -0.6, -0.8, 0} -- down past the drawer onto the shelves
assert(not ADS_FieldServiceSkid.isAimedAtDrawer(cart, player))
assert(select(1, Box.getSlotRange(cart, player)) == toolSlots + 1, "cursor elsewhere: the storage")
assert(ADS_FieldServiceSkid.getCompartmentIndex(cart, player) == 2)
-- The same at 2.1 m (the review's case), where both are in the server's reach.
at(2.1, 0, 0)
lookRay = {2.1, 1.6, 0, -1, 0, 0} -- level, above the drawer
assert(select(1, Box.getSlotRange(cart, player)) == toolSlots + 1)
-- While the wheel is open, its choice holds: its sectors are picked by aim.
local hud = ADS_ServicePointHud
ADS_ServicePointHud = {isCaseWheelOpenOn = function(target) return target == cart end}
lookRay = {1.0, 1.6, 0, -0.8, -0.6, 0}
assert(select(1, Box.getSlotRange(cart, player)) == toolSlots + 1, "the open wheel keeps the storage")
ADS_ServicePointHud = hud
g_localPlayer, player.targeter = localPlayer, nil
-- Server: a request serves the compartment its client chose, never another
-- one in reach by distance or tolerance.
local tolerance = ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE
at(1.0, 0, 0)
ADS_FieldServiceSkid.setRequestCompartment(cart, player, 2)
assert(select(1, Box.getSlotRange(cart, player, tolerance)) == toolSlots + 1, "requested storage")
ADS_FieldServiceSkid.setRequestCompartment(cart, player, 1)
assert(select(1, Box.getSlotRange(cart, player, tolerance)) == 1, "requested drawer")
at(5, 0, 0)
assert(select(2, Box.getSlotRange(cart, player, tolerance)) == 0, "a requested compartment out of reach is refused")
ADS_FieldServiceSkid.setRequestCompartment(cart, player, nil)
-- From the back the storage stays in reach while the drawer is open.
at(-1.0, 0, 0)
assert(select(1, Box.getSlotRange(cart, player)) == toolSlots + 1)
-- The open action shows near the pull, also with a tool in the hands to put away.
assert(ADS_FieldServiceSkid.getDrawerTextKey(cart, player) == "ads_service_cart_drawer_close")
player.getAreHandsHoldingObject = function() return true end
assert(ADS_FieldServiceSkid.getDrawerTextKey(cart, player) ~= nil)
player.getAreHandsHoldingObject = function() return false end
at(5, 0, 0)
assert(ADS_FieldServiceSkid.getDrawerTextKey(cart, player) == nil)
-- Out of reach of the pull, the drawer does not move.
at(5, 0, 0)
assert(not ADS_FieldServiceSkid.setDrawerOpenServer(cart, player, false) and spec.drawerOpen)
at(1.0, 0, 0)
assert(ADS_FieldServiceSkid.setDrawerOpenServer(cart, player, false) and not spec.drawerOpen)

-- The skid and Daily accept larger supplies without changing the portable case.
local skid = newStation({skidLockerInteractionLeft = "0>0", skidLockerInteractionRight = "0>1"})
do
    local daily = newStation({skidLockerInteractionLeft = "0>0", skidLockerInteractionRight = "0>1"})
    daily["spec_ADS_TEST.adsFieldServiceSkid"].isDaily = true
    for _, station in ipairs({skid, daily}) do
        for _, size in ipairs({"S", "M", "L"}) do
            assert(Box.getItemKind(box(size), station) == Box.KIND.PARTS_BOX)
        end
        assert(Box.getItemKind(can10, station) == Box.KIND.CANISTER)
        assert(Box.getItemKind(can30, station) == Box.KIND.CANISTER)
        assert(Box.getItemKind(newItem({fluid = 7, capacity = 60}), station) == nil)
    end
    local case = {["spec_ADS_TEST.adsToolCase"] = {}}
    assert(Box.getItemKind(can10, case) and Box.getItemKind(box("S"), case))
    assert(Box.getItemKind(can30, case) == nil)
    assert(Box.getItemKind(box("M"), case) == nil and Box.getItemKind(box("L"), case) == nil)
end

-- Display groups: medium boxes on the lower shelf, small boxes and the small
-- and medium air filters in the middle, a battery and four loose filters on
-- top; large boxes, the large air filter and canisters are only stored.
local group = ADS_FieldServiceSkid.getDisplayGroup
assert(group(box("M"), Box.KIND.PARTS_BOX) == "lower")
assert(group(box("S"), Box.KIND.PARTS_BOX) == "middle")
assert(group(box("L"), Box.KIND.PARTS_BOX) == nil)
assert(group(filter, Box.KIND.FILTER) == "top", "loose filters stand on the top shelf")
assert(group(newItem({}), Box.KIND.FILTER) == "middle", "the air filter lies on the middle shelf")
local savedPack = ADS_ConsumablePack
ADS_ConsumablePack = {getSelection = function(item) return item.grade end}
local airFilterL, airFilterM = newItem({}), newItem({})
airFilterL.grade, airFilterM.grade = 3, 2
assert(group(airFilterL, Box.KIND.FILTER) == nil, "the large air filter does not fit the middle shelf")
assert(group(airFilterM, Box.KIND.FILTER) == "middle")
assert(ADS_FieldServiceSkid.getGradeName(airFilterL) == "L")
ADS_ConsumablePack = savedPack
assert(group(newItem({}), Box.KIND.BATTERY) == "battery")
assert(group(can10, Box.KIND.CANISTER) == nil)
assert(group(newItem({}), Box.KIND.GREASE_GUN) == "greaseGun", "a drawer grease gun lies on the top")

-- The highest slots of a group win and fill its zones in slot order.
local assign = ADS_FieldServiceSkid.getDisplayAssignment
local zones = {lower = 2, middle = 4, battery = 1, top = 4}
local shown = assign({{slot = 9, group = "lower"}, {slot = 12, group = "lower"}, {slot = 10, group = "lower"},
    {slot = 11, group = "middle"}, {slot = 13, group = nil}, {slot = 14, group = "battery"}, {slot = 15, group = "battery"}}, zones)
assert(shown.lower[1] == 10 and shown.lower[2] == 12 and shown.lower[3] == nil, "highest lower slots win")
assert(shown.middle[1] == 11 and shown.middle[2] == nil)
assert(shown.battery[1] == 15 and shown.battery[2] == nil, "the newest battery shows")
assert(next(assign({{slot = 9, group = "lower"}}, {lower = 0})) == nil, "no zones, nothing shown")

-- Paint: the cart body and the drawer both take the base color.
local slots = {}
function getNumOfMaterials(node) return node == "cartFramePaint" and 2 or 1 end
function setMaterialSlotName(node, index, name) slots[node .. index] = name end
local painted = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4",
    cartFramePaint = "0>0", cartDrawerPaint = "0>1"})
assert(slots.cartFramePaint0 == "adsServiceCartPaint" and slots.cartFramePaint1 == "adsServiceCartPaint")
assert(slots.cartDrawerPaint0 == "adsServiceCartPaint" and slots.cartDrawerPaint1 == nil)

-- Contents: bought with tools, the case tool set spawns into the drawer in the
-- cart's color; loading a save or an empty purchase spawns nothing.
local Skid = ADS_FieldServiceSkid
local stored = nil
ADS_ObjectStorage = {getSavegame = function(_, savegame) return stored or savegame end}
ConfigurationUtil = {getConfigItemByConfigId = function(_, name, id)
    assert(name == "design2")
    return ({{saveId = "EMPTY"}, {saveId = "WITH_TOOLS"}})[id]
end}
local spawned = {}
ADS_ToolCase.spawnToolSet = function(vehicle, extra) spawned[#spawned + 1] = vehicle; assert(extra == nil) end
ADS_MobileCharger = ADS_MobileCharger or {updateStationCables = noop}
local function register(vehicle)
    vehicle.spec_handToolHolders = {handToolHolders = {}}
    vehicle["spec_ADS_TEST.adsFieldServiceSkid"].toolHolders = {}
    Skid.onRegistered(vehicle)
end
painted.configurations = {design2 = 2}
Skid.onPostLoad(painted, nil)
register(painted)
assert(#spawned == 1 and spawned[1] == painted)
register(painted)
assert(#spawned == 1, "once only")
local empty = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4"})
empty.configurations = {design2 = 1}
Skid.onPostLoad(empty, nil)
register(empty)
local restored = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4"})
restored.configurations = {design2 = 2}
stored = {xmlFile = {}, key = "vehicle"} -- taken out of an object storage
Skid.onPostLoad(restored, nil)
register(restored)
assert(#spawned == 1)

-- Idle refresh: the displays are only rebuilt when the contents change.
local pocketCalls = 0
ADS_ToolCase.updatePocketVisuals = function() pocketCalls = pocketCalls + 1 end
spec.display = {tools = {}, copies = {}, zones = {lower = {}, middle = {}, battery = {}, top = {}, greaseGun = {}},
    shown = {}, collisions = {}}
cart.isClient = true
local isHeadless = ADS_Utils.isHeadlessServer
ADS_Utils.isHeadlessServer = function() return false end
Skid.updateCartVisuals(cart)
assert(pocketCalls == 1, "first refresh builds the displays")
Skid.updateCartVisuals(cart)
Skid.updateCartVisuals(cart)
assert(pocketCalls == 1, "unchanged contents: nothing rebuilt")
local slots = Box.getSlots(cart)
local getSlots = Box.getSlots
Box.getSlots = function() return slots end
local freeSlot
for slot = 1, Box.getSlotCount(cart) do if slots[slot] == nil then freeSlot = slot; break end end
slots[freeSlot] = newItem({tool = true})
Skid.updateCartVisuals(cart)
assert(pocketCalls == 2, "a stored item rebuilds the displays")
slots[freeSlot].isDeleted = true
Skid.updateCartVisuals(cart)
assert(pocketCalls == 3, "a deleted item rebuilds the displays")
slots[freeSlot] = nil
Skid.updateCartVisuals(cart)
Skid.updateCartVisuals(cart)
assert(pocketCalls == 3, "an emptied slot that was already shown as empty changes nothing")
Box.getSlots = getSlots
ADS_Utils.isHeadlessServer = isHeadless
cart.isClient = false
spec.display = nil

-- The cart stores tools and parts but is no mobile workshop.
assert(Skid.isCart(painted) and Skid.getWorkshopStations()[painted] == nil)

-- A client loads the cart without touching the skid's crane (no crane nodes).
do
    local rotate, isHeadless = setRotation, ADS_Utils.isHeadlessServer
    setRotation = function(node, ...)
        assert(node ~= nil, "crane pose on a cart")
        if rotate ~= nil then return rotate(node, ...) end
    end
    ADS_Utils.isHeadlessServer = function() return false end
    local barrels = ADS_OilBarrels
    ADS_OilBarrels = {initCollision = function() return {} end, setCollisionEnabled = noop, collectMeter = noop}
    local station = {id = 2, components = {}, i3dMappings = {cartDrawerLocker = "0>3", cartStorageLocker = "0>4"},
        isServer = false, isClient = true, rootNode = "cart", getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = noop, raiseActive = noop, getFillUnits = function() return {} end}
    station["spec_ADS_TEST.adsFieldServiceSkid"] = {}
    local lookup = I3DUtil.indexToObject
    -- Only the cart's own mappings resolve, as in the game.
    I3DUtil.indexToObject = function(_, name, mappings) return mappings ~= nil and mappings[name] ~= nil and name or nil end
    ADS_FieldServiceSkid.onLoad(station)
    I3DUtil.indexToObject = lookup
    assert(station["spec_ADS_TEST.adsFieldServiceSkid"].craneNodes == nil)
    setRotation, ADS_Utils.isHeadlessServer = rotate, isHeadless
    ADS_OilBarrels = barrels
    ADS_FieldServiceSkid.clearCartVisuals(station)
end

-- Cart load: anything in the storage (not the drawer) puts 150 kg on the
-- wheels and keeps the cart on the ground; emptying it restores both.
do
    local station = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4"})
    local wheels = {}
    for i = 1, 4 do wheels[i] = {physics = {mass = 0.01, baseMass = 0.01}} end
    station.spec_wheels = {wheels = wheels}
    local slots = {}
    local getSlots = Box.getSlots
    Box.getSlots = function() return slots end
    local charger = ADS_MobileCharger
    ADS_MobileCharger = {getCanBePickedUp = function(self, superFunc, player) return superFunc(self, player) end}
    local function superPick() return true end
    assert(Skid.getCanBePickedUp(station, superPick, {}) == true, "empty cart lifts")
    slots[1] = newItem({tool = true}) -- drawer
    Skid.onStorageChanged(station)
    assert(wheels[1].physics.mass == 0.01 and not Skid.blocksPickup(station), "drawer tools don't count")
    slots[toolSlots + 1] = newItem({filter = true})
    Skid.onStorageChanged(station)
    for _, wheel in ipairs(wheels) do
        assert(math.abs(wheel.physics.mass - 0.0475) < 1e-9 and wheel.physics.isPositionDirty, "loaded wheel mass")
    end
    assert(Skid.blocksPickup(station) and Skid.getCanBePickedUp(station, superPick, {}) == false, "loaded cart is pushed")
    slots[toolSlots + 1] = nil
    Skid.onStorageChanged(station)
    assert(wheels[1].physics.mass == 0.01 and Skid.getCanBePickedUp(station, superPick, {}) == true, "emptied cart lifts")
    assert(not Skid.blocksPickup(painted) or Skid.hasStoredParts(painted))
    Box.getSlots = getSlots
    ADS_MobileCharger = charger
end

-- Drawer interlock and interior: the shut drawer hides its interior and rails;
-- an open (or still closing) drawer can't be pushed or lifted, and nobody can
-- open it while the cart is pushed.
do
    local shown = {}
    local visibility = setVisibility
    setVisibility = function(node, visible) shown[node] = visible end
    local station = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4", cartDrawer = "0>2",
        cartDrawerHandle = "0>2|0", cartDrawerInterior = "0>2|1", cartDrawerSlide = "0>5"})
    local s = station["spec_ADS_TEST.adsFieldServiceSkid"]
    assert(shown.cartDrawerInterior == false and shown.cartDrawerSlide == false, "shut drawer hides its interior")
    local charger = ADS_MobileCharger
    ADS_MobileCharger = {getCanBePickedUp = function(self, superFunc, player) return superFunc(self, player) end}
    local function superTrue() return true end
    local flag = 7
    Vehicle = {INTERACTION_FLAG_ENTERABLE = flag}
    station.interactionFlag = flag
    local controlled = false
    station.getIsControlled = function() return controlled end
    at(1.0, 0.8, 0)
    controlled = true
    assert(Skid.getDrawerTextKey(station, player) == nil and not Skid.setDrawerOpenServer(station, player, true),
        "no drawer while pushed")
    controlled = false
    assert(Skid.setDrawerOpenServer(station, player, true))
    Skid.onUpdate(station, 10000)
    assert(shown.cartDrawerInterior == true and shown.cartDrawerSlide == true, "opening drawer shows its interior")
    assert(Skid.isDrawerOpen(station) and Skid.blocksPickup(station))
    assert(Skid.getCanBePickedUp(station, superTrue, {}) == false, "open drawer: no lifting")
    assert(Skid.getIsEnterableFromMenu(station, superTrue) == false, "open drawer: not from the menu")
    assert(Skid.getInteractionHelp(station, function() return "push" end) == "ads_service_cart_drawer_interlock")
    local entered = false
    Skid.interact(station, function() entered = true end, player)
    assert(not entered, "open drawer: no pushing")
    assert(Skid.setDrawerOpenServer(station, player, false))
    Skid.onUpdate(station, 100)
    assert(Skid.isDrawerOpen(station) and shown.cartDrawerInterior == true, "still closing")
    Skid.onUpdate(station, 10000)
    assert(not Skid.isDrawerOpen(station) and shown.cartDrawerInterior == false, "shut again")
    Skid.interact(station, function() entered = true end, player)
    assert(entered and Skid.getCanBePickedUp(station, superTrue, {}) == true, "shut drawer: push and lift")
    -- A registered cart is found for its storage although it is no fluid station.
    local toolCase = ADS_ToolCase
    ADS_ToolCase = {addLookClient = noop, removeLookClient = noop}
    painted.isDeleted, empty.isDeleted, restored.isDeleted = true, true, true -- the carts registered above
    Skid.onRegistered(station)
    at(1.0, 0.8, 0)
    assert(Skid.getNearStorage(player) == station, "registered cart offers its storage")
    ADS_MobileCharger.removeCables = noop
    Skid.onDelete(station)
    assert(Skid.getNearStorage(player) == nil, "deleted cart is forgotten")
    ADS_ToolCase = toolCase
    painted.isDeleted, empty.isDeleted, restored.isDeleted = nil, nil, nil
    setVisibility, ADS_MobileCharger, Vehicle = visibility, charger, nil
end

-- PR 353 review: the worktop display collisions follow the stored contents on
-- a dedicated server as well (no display there), from the shared assignment.
do
    local barrels, getSlots, getKind = ADS_OilBarrels, Box.getSlots, Box.getItemKind
    local enabled = {}
    ADS_OilBarrels = {initCollision = noop, collectMeter = noop,
        setCollisionEnabled = function(entry, on) enabled[entry.collision] = on end}
    local server = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4",
        displayGreaseGunCollision = "0>9", displayTop1Collision = "0>10"})
    assert(server.isServer and not server.isClient and server["spec_ADS_TEST.adsFieldServiceSkid"].display == nil)
    assert(enabled.displayGreaseGunCollision == false, "collisions start disabled")
    local gun = newItem({})
    Box.getSlots = function() return {[1] = gun}, toolSlots + storageSlots end
    Box.getItemKind = function(item) return item == gun and Box.KIND.GREASE_GUN or nil end
    ADS_FieldServiceSkid.onStorageChanged(server)
    assert(enabled.displayGreaseGunCollision == true, "server: the stored grease gun's spot collides")
    assert(enabled.displayTop1Collision == false, "server: empty spots stay open")
    Box.getSlots = function() return {}, toolSlots + storageSlots end
    ADS_FieldServiceSkid.onStorageChanged(server)
    assert(enabled.displayGreaseGunCollision == false, "server: the spot opens when the gun is taken")
    ADS_OilBarrels, Box.getSlots, Box.getItemKind = barrels, getSlots, getKind
end

-- Belt geometry reads the synchronized slots without cart visuals, including
-- before the next visual refresh on the receiving client.
do
    local pack, server, getObject = ADS_ConsumablePack, g_server, NetworkUtil.getObject
    ADS_ConsumablePack = {
        isGrippable = function(item) return item.part ~= nil end,
        getPartState = function(item) return {targetId = item.part} end,
        getSelection = function(item) return item.grade end,
    }
    local station = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4",
        beltBatteryS = "0>6", beltBatteryM = "0>7", beltBatteryL = "0>8", beltGreaseGun = "0>9",
        beltTop1 = "0>10", beltTop2 = "0>11", beltTop3 = "0>12", beltTop4 = "0>13",
        beltJumperCables = "0>14"})
    station.id = 2
    local baseNodes = {"beltFrame", "beltWorktop"}
    local function getBaseNodes() return baseNodes end
    local function check(expected)
        local nodes = Skid.getMeshNodes(station, getBaseNodes)
        assert(table.concat(nodes, " ") == "beltFrame beltWorktop" .. expected)
        assert(#baseNodes == 2, "native node list stays unchanged")
    end
    check("")
    local gun = newItem({tool = true, configFileName = "objects/greaseGun/greaseGunItem.xml"})
    local cables = newItem({tool = true, configFileName = "mods\\ADS_TEST\\objects\\JumperCables\\jumperCablesItem.xml"})
    local batteryS, batteryM, batteryL = newItem({part = "battery", grade = 1}),
        newItem({part = "battery", grade = 2}), newItem({part = "battery", grade = 3})
    local firstStorage = toolSlots + 1
    assert(station.isServer and not station.isClient)
    assert(Box.storeItemServer(station, 1, gun))
    assert(Box.storeItemServer(station, firstStorage, batteryM))
    check(" beltBatteryM beltGreaseGun")

    -- Simulate resolved item objects and the slot state actually received on a client.
    g_server = nil
    station.isServer, station.isClient = false, true
    local function receive(items)
        local ids, objects = {}, {}
        for slot, item in pairs(items) do
            ids[slot], objects[item.id] = item.id, item
        end
        NetworkUtil.getObject = function(id) return objects[id] end
        Box.applyNetworkState(station.id, toolSlots + storageSlots, ids)
    end
    receive({[1] = wrench, [firstStorage] = can10, [firstStorage + 1] = box("M")})
    check("")
    receive({[2] = cables, [firstStorage + 2] = filter})
    check(" beltTop1 beltJumperCables")
    receive({[firstStorage] = batteryS})
    check(" beltBatteryS")
    receive({[firstStorage] = batteryS, [firstStorage + 1] = batteryM})
    check(" beltBatteryM")
    local full = {[1] = gun, [3] = cables, [firstStorage] = batteryM, [firstStorage + 7] = batteryL}
    for slot = firstStorage + 1, firstStorage + 5 do full[slot] = newItem({filter = true}) end
    receive(full)
    check(" beltBatteryL beltTop1 beltTop2 beltTop3 beltTop4 beltGreaseGun beltJumperCables")
    receive({})
    check("")
    ADS_ConsumablePack, g_server, NetworkUtil.getObject = pack, server, getObject

    local skid = newStation({skidLockerInteractionLeft = "0>1", skidLockerInteractionRight = "0>2"})
    assert(Skid.getMeshNodes(skid, getBaseNodes) == baseNodes, "the skid keeps its native geometry")
end

-- PR 353 review, scenario 1 for every kind each compartment takes: one item
-- in the drawer's first slot, one in the storage's first slot, the drawer
-- open, the player 2.1 m in front of the cart. Taking the storage's entry 1
-- hands over the storage item, never the drawer's; aimed at the drawer
-- (within its reach) the drawer item.
do
    local canisters, pack = ADS_Canisters, ADS_ConsumablePack
    local taken
    local function stubs()
        ADS_Canisters = setmetatable({
            isGreaseCartridgeItem = function(item) return item.cartridge == true end,
            canTakeIntoHands = function() return true end,
            isGrippable = function() return true end,
            gripStoredServer = function(_, item) taken = item; return true end,
        }, {__index = canisters})
        ADS_ConsumablePack = {
            isGrippable = function(item) return item.part ~= nil end,
            getPartState = function(item) return {targetId = item.part} end,
            getSelection = function(item) return item.grade end,
        }
    end
    stubs()
    local drawerKinds = {
        {"tool", function() return newItem({tool = true}) end, Box.KIND.TOOL},
        {"grease gun", function() return newItem({tool = true, configFileName = "objects/greaseGun/greaseGunItem.xml"}) end,
            Box.KIND.GREASE_GUN},
        {"grease cartridge", function() return newItem({cartridge = true}) end, Box.KIND.CARTRIDGE},
    }
    local storageKinds = {
        {"10 l canister", function() return newItem({fluid = 7, capacity = 10}) end, Box.KIND.CANISTER},
        {"small parts box", function() return box("S") end, Box.KIND.PARTS_BOX},
        {"medium parts box", function() return box("M") end, Box.KIND.PARTS_BOX},
        {"large parts box", function() return box("L") end, Box.KIND.PARTS_BOX},
        {"loose filter", function() return newItem({filter = true}) end, Box.KIND.FILTER},
        {"air filter", function() return newItem({part = "airFilter", grade = 2}) end, Box.KIND.FILTER},
        {"battery", function() return newItem({part = "battery", grade = 3}) end, Box.KIND.BATTERY},
    }
    local tolerance = ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE
    local cases = 0
    for _, d in ipairs(drawerKinds) do
        for _, p in ipairs(storageKinds) do
            local label = d[1] .. " + " .. p[1]
            local c = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4", cartDrawer = "0>2",
                cartDrawerHandle = "0>2|0"})
            local tool, part = d[2](), p[2]()
            at(1.0, 0, 0)
            assert(ADS_FieldServiceSkid.setDrawerOpenServer(c, player, true), label .. ": drawer opens")
            assert(Box.getItemKind(tool, c, player) == d[3], label .. ": the drawer takes the " .. d[1])
            hold(tool)
            assert(Box.requestServer(c, player, Box.ACTION_STORE, nil, nil, 1), label .. ": stored in the drawer")
            at(-1.0, 0, 0) -- the storage from the back, as id577 stored it
            hold(part)
            assert(Box.requestServer(c, player, Box.ACTION_STORE, nil, nil, 2), label .. ": stored in the storage")
            local items = Box.getSlots(c)
            assert(items[1] == tool and items[toolSlots + 1] == part, label .. ": first slot of each compartment")
            -- id577's request: no compartment sent, the server's distance rules.
            at(2.1, 0, 0)
            taken = nil
            assert(Box.requestServer(c, player, 1, nil, part, 0) and taken == part,
                label .. ": distance rules hand over the storage item")
            at(-1.0, 0, 0)
            hold(part)
            assert(Box.requestServer(c, player, Box.ACTION_STORE, nil, nil, 2), label .. ": stored again")
            at(2.1, 0, 0)
            -- The client's choice: cursor on the shelves, entry 1 of the storage.
            taken = nil
            assert(Box.requestServer(c, player, 1, nil, part, 2) and taken == part,
                label .. ": the chosen storage hands over its item")
            -- Cursor on the drawer (in its reach): entry 1 of the drawer.
            at(1.0, 0, 0)
            taken = nil
            assert(Box.requestServer(c, player, 1, nil, tool, 1) and taken == tool,
                label .. ": the chosen drawer hands over its item")
            cases = cases + 1
        end
    end
    assert(cases == #drawerKinds * #storageKinds)
    -- Both players selected the canister on the shelf. The first takes it
    -- and stores a parts box in that slot before the second request arrives.
    local c = newStation({cartDrawerLocker = "0>3", cartStorageLocker = "0>4", cartDrawer = "0>2",
        cartDrawerHandle = "0>2|0"})
    at(-1, 0, 0)
    local canister, replacement = storageKinds[1][2](), storageKinds[2][2]()
    hold(canister)
    assert(Box.requestServer(c, player, Box.ACTION_STORE, nil, nil, 2))
    assert(Box.requestServer(c, player, 1, nil, canister, 2) and taken == canister)
    hold(replacement)
    assert(Box.requestServer(c, player, Box.ACTION_STORE, nil, nil, 2))
    taken = nil
    assert(not Box.requestServer(c, player, 1, nil, canister, 2))
    assert(taken == nil and Box.getSlotItem(c, toolSlots + 1) == replacement and replacement.stored)
    assert(Box.requestServer(c, player, 1, nil, replacement, 2) and taken == replacement)
    ADS_Canisters, ADS_ConsumablePack = canisters, pack
end

-- A drawer transition must invalidate the displayed choice before the next
-- HUD refresh, even if the same sector is occupied in both compartments.
do
    g_currentModName, g_currentModDirectory = "ADS_TEST", "mods/ADS_TEST/"
    HandToolHands = {onDraw = noop}
    dofile("gui/hud/ADS_ServicePointHud.lua")
    local hud, skid = ADS_ServicePointHud, ADS_FieldServiceSkid
    local function openWheel(target)
        for i = 1, 32 do
            local name, wheel = debug.getupvalue(hud.getOpenCase, i)
            if name == "caseWheel" then
                wheel.target, wheel.player, wheel.expanded, wheel.choice = target, player, true, 1
                wheel.options = {{enabled = true, text = "wrench"}}
                return
            end
        end
        error("case wheel missing")
    end
    ADS_Utils.isHeadlessServer = function() return false end
    local mappings = {cartDrawerLocker = "0>3", cartStorageLocker = "0>4", cartDrawer = "0>2", cartDrawerHandle = "0>2|0"}
    local c, other = newStation(mappings), newStation(mappings)
    c.isClient = true
    at(1, 0, 0)
    openWheel(other)
    assert(skid.setDrawerOpenServer(c, player, true))
    assert(hud.isCaseWheelOpenOn(other, player), "another cart keeps its wheel")
    openWheel(c)
    assert(skid.setDrawerOpenServer(c, player, false))
    assert(not hud.isCaseWheelOpenOn(c, player), "host must discard drawer choices on close")
    c.isServer = false
    local connection = {getIsServer = function() return true end}
    local function receive(open)
        local bits = {true, false, open, false}
        streamReadBool = function() return table.remove(bits, 1) end
        skid.onReadUpdateStream(c, 0, 0, connection)
        assert(#bits == 0)
    end
    openWheel(c)
    receive(true)
    assert(not hud.isCaseWheelOpenOn(c, player), "remote opening discards shelf choices")
    openWheel(c)
    receive(true)
    assert(hud.isCaseWheelOpenOn(c, player), "unchanged state keeps the selection")
    receive(false)
    assert(not hud.isCaseWheelOpenOn(c, player), "remote closing discards drawer choices")
end

-- On a ray miss only stations and lockers need bounds checks. Aim can move
-- between a cart, a pallet and an external tank without a new body hit.
do
    dofile("scripts/items/ADS_TriWallPallet.lua")
    local hud, config = ADS_ServicePointHud, ADS_Config.SERVICE_POINTS
    local pallet = {rootNode = "pallet", getLastSpeed = cart.getLastSpeed,
        ["spec_ADS_TEST.adsTriWallPallet"] = {sides = {{node = "pallet", outward = 1}}}}
    local tank = {rootNode = "tank", getLastSpeed = cart.getLastSpeed,
        ["spec_ADS_TEST.adsServiceFluids"] = {configured = true}}
    local fleet = {cart, pallet, tank}
    for i = 4, 300 do fleet[i] = {rootNode = "ordinary"} end
    g_currentMission.vehicleSystem.vehicles = fleet
    position.ordinary, position.pallet, position.tank = {10, 0, 0}, {-1, 0, 0}, {2, 0, 0}
    position.camera = {1, 1, 2}
    at(1, 0, 0)
    g_cameraManager = {getActiveCamera = function() return "camera" end}
    g_screenAspectRatio, g_time = 16/9, 0
    getNearClip = function() return 0.1 end
    local aimedX, direct = 0, nil
    project = function(x) return x == aimedX and 0.5 or 0.8, 0.5, 0.5 end
    CollisionFlag = {STATIC_OBJECT = 1, BUILDING = 2, TERRAIN = 4, TREE = 8, VEHICLE = 16}
    player.getLookRay = function() return 1, 1, 2, 0, 0, -1 end
    RaycastUtil = {raycastClosest = function() return direct end}
    g_currentMission.getNodeObject = function(_, node) if node == pallet.rootNode then return pallet end end
    raycastAll = noop
    -- Supply one holder on the tank and expose the HUD's selected object.
    ADS_FieldServiceSkid.getHolderPoints = function(_, target)
        return target == tank and {{x = 2, y = 1, z = 0}} or nil, target
    end
    local distance, checks = ADS_Utils.getDistanceToVehicleBounds, 0
    ADS_Utils.getDistanceToVehicleBounds = function(...)
        checks = checks + 1
        return distance(...)
    end
    for _, expected in ipairs({cart, pallet, tank, tank, cart}) do
        aimedX = position[expected.rootNode][1]
        g_time = g_time + config.NEARBY_LOOK_INTERVAL_MS
        local _, selected = hud.getSkidHolderPoints(player)
        assert(selected == expected, "the aimed locker or holder must win")
    end
    assert(checks == 15, "expected 15 bounds checks for three eligible objects over five scans, got " .. checks)
    direct, g_time = pallet.rootNode, g_time + config.LOOK_INTERVAL_MS
    local _, selected = hud.getSkidHolderPoints(player)
    assert(selected == pallet and checks == 15, "a direct hit wins without a fleet scan")
    g_currentMission.accessHandler.canPlayerAccess = function() return false end
    direct, g_time = nil, g_time + config.LOOK_INTERVAL_MS
    _, selected = hud.getSkidHolderPoints(player)
    assert(selected == nil, "losing access must clear the retained target before the next fleet scan")
end

print("ADS_ServiceCartLockerTest passed")

-- ==========================================================
--                     VEHICLE TOOL BOX
-- ==========================================================
-- Every self-propelled ADS vehicle carries a tool box. It is opened from the
-- third sector of the bare-hand inspection wheel and filled from the
-- vehicle toolbox storage marker shown while something is held.
-- Storage and cartridge reload captions share the same grease codes and tier colours.
--
-- Standard tool boxes and cases take: a 10 L canister or the 20 L FC20,
-- any filter (loose oil, fuel and hydraulic filters, the air filter),
-- a battery, a small (S) spare parts
-- box, a single grease cartridge or chain-oil bottle, a grease gun, a lever
-- oiler, jumper cables and the case tools (impact wrench, ratchet, filter pliers
-- and battery tester). Capacity follows the
-- vehicle's consumable size grade (VEHICLE_TOOL_BOX.SLOTS_BY_GRADE); every
-- slot holds one item.
--
-- The same storage keeps the tools of the field service case
-- (ADS_ToolCase) and the lockers of the field service station
-- (ADS_FieldServiceSkid) and the tri-wall parts pallet (ADS_TriWallPallet):
-- a container is a vehicle tool box, a case or a locker; the case and the
-- lockers have their own capacity and access rule.
-- Boxed parts and loose filters show the make and model recorded on the part,
-- independent of the vehicle or locker in which it is stored. Storage wheels
-- and focused ground captions share the logo, supply tags and quantity units.
-- Storage tags identify grease, fluid quantity or part size before selection.
-- The gun paint swatch belongs to the tool, independently of its contents.
-- A locker opens at a marker on the player's side. It may be split into
-- compartments, one per side (the pallet): its slots are numbered across
-- all compartments for saving and the network, while the wheel and the
-- requests use the slots of the compartment on the player's side
-- (getSlotRange): wheel entry n is slot first + n - 1.
--
-- Each LP-200 socket on a service fluid pallet uses the drum index as
-- its slot. Only the matching in-world action can store or take a pump.
-- A stored item stays the same world object, parked by ADS_Canisters
-- (hidden, out of physics, skipped by every parked-aware scan), so its whole
-- state (fill, tier, condition, cost, reservation) is kept without a copy.
-- The server keeps the slots; the vehicle saves the items' uniqueIds and
-- resolves them again after loading. Pending IDs block pallet storage until
-- the item is parked or the slot is discarded. While stored, an item is moved beside
-- its vehicle from time to time: that is where it lands if the vehicle is
-- sold or removed, and where it would appear if this logic were missing.
--
-- Storing from the bare hands: the owning client lets go of the item first
-- and names it in the request, since only that client can end its hand joint.
-- Taking identifies the item shown in the wheel as well as its slot. A stale
-- choice refreshes only that player's view, leaving the replacement in place.
-- Grippable items (parts boxes and cartridges included) go straight
-- into the firm grip; anything else is put in front of the player and picked
-- up with the bare hands.
-- Clients receive the slots as object ids (ADS_VehicleToolBoxEvent STATE)
-- and park those items locally, which also covers players joining later.
-- Map reset clears all slots even if traffic vehicles are deleted after disconnect.

ADS_VehicleToolBox = ADS_VehicleToolBox or {}
local M = ADS_VehicleToolBox

M.ACTION_STORE = 0
M.MAX_SLOTS = 16 -- the radial menu draws at most 16 sectors
-- A container with compartments may hold more slots than one wheel shows.
M.MAX_STORED_SLOTS = 32

M.KIND = {
    CANISTER = "canister",
    FILTER = "filter",
    BATTERY = "battery",
    PARTS_BOX = "partsBox",
    CARTRIDGE = "cartridge",
    CHAIN_OIL = "chainOil",
    GREASE_GUN = "greaseGun",
    TOOL = "tool"
}

M.FEEDBACK = {
    UNAVAILABLE = 1,
    MOVING = 2,
    FULL = 3,
    NOT_ALLOWED = 4,
    HANDS_FULL = 5,
    RESERVED = 6,
    TOO_FAR = 7,
    EMPTY_SLOT = 8
}

local FEEDBACK_TEXT_KEYS = {
    [M.FEEDBACK.UNAVAILABLE] = "ads_vehicle_toolbox_unavailable",
    [M.FEEDBACK.MOVING] = "ads_vehicle_toolbox_moving",
    [M.FEEDBACK.FULL] = "ads_vehicle_toolbox_full",
    [M.FEEDBACK.NOT_ALLOWED] = "ads_vehicle_toolbox_not_allowed",
    [M.FEEDBACK.HANDS_FULL] = "ads_vehicle_toolbox_hands_full",
    [M.FEEDBACK.RESERVED] = "ads_vehicle_toolbox_reserved",
    [M.FEEDBACK.TOO_FAR] = "ads_vehicle_toolbox_too_far",
    [M.FEEDBACK.EMPTY_SLOT] = "ads_vehicle_toolbox_unavailable"
}

--- l10n key of a FEEDBACK code.
function M.getFeedbackTextKey(code)
    return FEEDBACK_TEXT_KEYS[code] or FEEDBACK_TEXT_KEYS[M.FEEDBACK.UNAVAILABLE]
end

local GREASE_GUN_XML = "objects/greaseGun/greaseGunItem.xml"
local CARTRIDGE_ICON = "images/icons/service/radial/greaseCartridge.dds"
local ICON_CONSUMABLES = "images/icons/service/consumables/"
local CHAIN_OIL_ICON = ICON_CONSUMABLES .. "chainOil.dds"
local ICON_PART_FALLBACK = "images/icons/workshop/workshop_part_replacement.dds"
M.BATTERY_TESTER_ICON = "images/icons/workshop/workshop_performance_battery_charge.dds"
local MOD_DIRECTORY = g_currentModDirectory
local SAVE_ITEM_KEY = ".toolBox.item(%d)"

-- Server: [vehicle] = {slots = {[i] = item}, pending = {{slot, uniqueId}}, pendingMs, fallbackX, fallbackZ}
local serverStates = {}
-- A reset can briefly leave two containers claiming the same saved item.
local pendingClaims = {}
-- Server: [item] = vehicle
local storedBy = setmetatable({}, { __mode = "k" })
-- Server: items of deleted vehicles, put beside the old position next frame
local orphans = {}
-- Client: [vehicleObjectId] = {count, ids = {[i] = itemObjectId or 0}}
local clientStates = {}
local fallbackElapsed, clientElapsed = 0, 0
local iconExists = {}

local function config()
    return ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX
end

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        print("[ADS VehicleToolBox] " .. table.concat({ ... }, " "))
    end
end

-- ==========================================================
--                        ELIGIBILITY
-- ==========================================================

-- Drum sockets share the parked-item lifecycle but never open the tool box menu.
local function hasPumpSockets(vehicle)
    return ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getPumpSockets ~= nil
        and ADS_BarrelPallet.getPumpSockets(vehicle) ~= nil
end

local function isCase(vehicle)
    return ADS_ToolCase ~= nil and ADS_ToolCase.isCase(vehicle)
end

-- ----------------------------------------------------------
--                          LOCKERS
-- ----------------------------------------------------------
-- A locker owner module provides getStorageSlotCount(locker),
-- getStorageBlock(locker, player, tolerance), getStorageMarker(locker, player),
-- getStorageDisplayMarker(locker, player), getNearStorage(player),
-- STORE_TEXT_KEY and, for compartments, getCompartment(locker, player).
-- Optional: getStoreTextKey(locker, player) for a store button per
-- compartment, acceptsKind(locker, kind, player) for compartments that
-- take different items (player nil: any compartment of the locker),
-- acceptsLargeCanister(locker, capacity) for additional canister sizes,
-- and acceptsAllPartSizes(locker) for lockers that also take medium and
-- large parts boxes (like ACCEPTS_ALL_PART_SIZES, but per locker).

local function getLockerOwner(object)
    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isStation(object) then return ADS_FieldServiceSkid end
    if ADS_TriWallPallet ~= nil and ADS_TriWallPallet.isPallet(object) then return ADS_TriWallPallet end
    return nil
end

local function isLocker(object)
    return getLockerOwner(object) ~= nil
end

--- A field service station or a tri-wall parts pallet.
function M.isLocker(object)
    return isLocker(object)
end

--- Reachable marker of the locker on the player's side, or nil.
function M.getLockerMarker(locker, player)
    local owner = getLockerOwner(locker)
    return owner ~= nil and owner.getStorageMarker(locker, player) or nil
end

--- Display marker and optional distance remaining to the locker interaction range.
function M.getLockerDisplayMarker(locker, player, includePreviews)
    local owner = getLockerOwner(locker)
    if owner ~= nil then return owner.getStorageDisplayMarker(locker, player, includePreviews) end
    return nil
end

--- A locker the player can open, found by distance.
function M.getNearLocker(player)
    local locker = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.getNearStorage(player) or nil
    if locker == nil and ADS_TriWallPallet ~= nil then
        locker = ADS_TriWallPallet.getNearStorage(player)
    end
    return locker
end

--- l10n key of the locker's store button ("... (%d/%d)").
function M.getLockerStoreTextKey(locker, player)
    local owner = getLockerOwner(locker)
    if owner == nil then return nil end
    if owner.getStoreTextKey ~= nil then
        local key = owner.getStoreTextKey(locker, player)
        if key ~= nil then return key end
    end
    return owner.STORE_TEXT_KEY
end

--- Self-propelled ADS vehicles have a tool box.
function M.isEligible(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and vehicle.spec_AdvancedDamageSystem ~= nil
        and vehicle.spec_motorized ~= nil and vehicle.rootNode ~= nil
        and vehicle.getIsADSExcluded ~= nil and not vehicle:getIsADSExcluded()
end

--- A vehicle tool box, a field service case or a locker.
function M.isContainer(vehicle)
    return isCase(vehicle) or isLocker(vehicle) or M.isEligible(vehicle)
end

--- All slots of the container, over every compartment.
function M.getSlotCount(vehicle)
    if hasPumpSockets(vehicle) then return #ADS_BarrelPallet.getPumpSockets(vehicle) end
    if isCase(vehicle) then return ADS_ToolCase.getSlotCount() end
    local owner = getLockerOwner(vehicle)
    if owner ~= nil then
        return math.max(1, math.min(owner.getStorageSlotCount(vehicle), M.MAX_STORED_SLOTS))
    end
    local cfg = config()
    local grade
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getConsumableGrade ~= nil then
        grade = ADS_VehicleProfile.getConsumableGrade(vehicle, "battery")
            or ADS_VehicleProfile.getConsumableGrade(vehicle, "airFilter")
    end
    local count = (grade ~= nil and cfg.SLOTS_BY_GRADE[grade]) or cfg.DEFAULT_SLOTS
    count = math.floor(tonumber(count) or 4)
    -- Items already inside are never cut off by a smaller capacity.
    local state = serverStates[vehicle]
    if state ~= nil then
        for slot in pairs(state.slots) do count = math.max(count, slot) end
    end
    return math.max(1, math.min(count, M.MAX_SLOTS))
end

--- Access, distance and standstill. Returns a FEEDBACK code when refused.
function M.getAccessBlock(vehicle, player, tolerance)
    if isCase(vehicle) then
        return ADS_ToolCase.getStorageBlock(vehicle, player)
    end
    local owner = getLockerOwner(vehicle)
    if owner ~= nil then
        return owner.getStorageBlock(vehicle, player, tolerance)
    end
    if not M.isEligible(vehicle) or player == nil or player.isDeleted == true or player.rootNode == nil
        or player:getIsInVehicle() then
        return M.FEEDBACK.UNAVAILABLE
    end
    local farmId = player.farmId
    if farmId == nil or farmId == 0 or vehicle:getOwnerFarmId() ~= farmId
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)) then
        return M.FEEDBACK.UNAVAILABLE
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
    if distance == nil or distance > ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE + (tolerance or 0) then
        return M.FEEDBACK.TOO_FAR
    end
    if vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() > config().MAX_SPEED_KMH then
        return M.FEEDBACK.MOVING
    end
    return nil
end

local function isSmallBox(state)
    local small = ADS_Config.SPARE_PARTS_BOX ~= nil and ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES ~= nil
        and ADS_Config.SPARE_PARTS_BOX.PREVIEW_SIZES.S or nil
    if small == nil or state == nil then return false end
    local margin = 0.005
    return (tonumber(state.width) or math.huge) <= small.width + margin
        and (tonumber(state.height) or math.huge) <= small.height + margin
        and (tonumber(state.length) or math.huge) <= small.length + margin
end

local function isCartridge(item)
    return ADS_Canisters.isGreaseCartridgeItem ~= nil and ADS_Canisters.isGreaseCartridgeItem(item)
end

local function isChainOilBottle(item)
    return ADS_Canisters.isChainOilBottle ~= nil and ADS_Canisters.isChainOilBottle(item)
end

local function isGreaseGun(item)
    local filename = item.configFileName
    return ADS_Canisters.isToolItem(item) and filename ~= nil
        and filename:gsub("\\", "/"):lower():sub(-#GREASE_GUN_XML) == GREASE_GUN_XML:lower()
end

local function classifyItem(item, container)
    if item == nil or item.isDeleted then
        return nil, M.FEEDBACK.NOT_ALLOWED
    end
    local fillType, _, capacity = ADS_Canisters.getCanisterFluid(item)
    if fillType ~= nil then
        if (capacity or math.huge) <= ADS_Canisters.CANISTER_CAPACITY_LITERS + 0.5
            or (capacity == 20 and ADS_Canisters.isDieselCanister(item)) then
            return M.KIND.CANISTER
        end
        local owner = container ~= nil and getLockerOwner(container) or nil
        if owner ~= nil and owner.acceptsLargeCanister ~= nil and owner.acceptsLargeCanister(container, capacity) then
            return M.KIND.CANISTER
        end
        return nil, M.FEEDBACK.NOT_ALLOWED
    end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        if ADS_SparePartsBox.isReserved(item) then
            return nil, M.FEEDBACK.RESERVED
        end
        if ADS_SparePartsBox.isLooseFilter(item) then
            return M.KIND.FILTER
        end
        if isSmallBox(ADS_SparePartsBox.getState(item)) then
            return M.KIND.PARTS_BOX
        end
        local owner = container ~= nil and getLockerOwner(container) or nil
        if owner ~= nil and (owner.ACCEPTS_ALL_PART_SIZES
            or (owner.acceptsAllPartSizes ~= nil and owner.acceptsAllPartSizes(container))) then
            return M.KIND.PARTS_BOX
        end
        return nil, M.FEEDBACK.NOT_ALLOWED
    end
    if isCartridge(item) then
        return M.KIND.CARTRIDGE
    end
    if isChainOilBottle(item) then
        return M.KIND.CHAIN_OIL
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isGrippable(item) then
        local partState = ADS_ConsumablePack.getPartState(item)
        if partState ~= nil and partState.targetId == "airFilter" then
            return M.KIND.FILTER
        elseif partState ~= nil and partState.targetId == "battery" then
            return M.KIND.BATTERY
        end
        return nil, M.FEEDBACK.NOT_ALLOWED
    end
    if isGreaseGun(item) then
        return M.KIND.GREASE_GUN
    end
    if ADS_Canisters.isToolItem(item) then
        return M.KIND.TOOL
    end
    return nil, M.FEEDBACK.NOT_ALLOWED
end

-- Kinds a parts-only locker (owner sets PARTS_ONLY) takes: the sellable parts.
local PART_KINDS = {canister = true, chainOil = true, partsBox = true, filter = true, battery = true}

--- What kind of tool box item this is, or nil and a FEEDBACK code.
--- container: where it would go; a locker whose owner sets ACCEPTS_ALL_PART_SIZES
--- (tri-wall pallet) also takes medium and large parts boxes.
--- player: whose compartment it would go to, for lockers whose compartments
--- take different items (owner acceptsKind); nil checks the whole locker.
function M.getItemKind(item, container, player)
    if hasPumpSockets(container) and not ADS_Canisters.isDrumPump(item) then
        return nil, M.FEEDBACK.NOT_ALLOWED
    end
    local kind, reason = classifyItem(item, container)
    if kind ~= nil then
        local owner = container ~= nil and getLockerOwner(container) or nil
        if owner ~= nil and owner.PARTS_ONLY and not PART_KINDS[kind] then
            return nil, M.FEEDBACK.NOT_ALLOWED
        end
        if owner ~= nil and owner.acceptsKind ~= nil and not owner.acceptsKind(container, kind, player) then
            return nil, M.FEEDBACK.NOT_ALLOWED
        end
    end
    return kind, reason
end

--- What the player holds: item, proxy hand tool, mode ("proxy", "hands",
--- "tool" for any other hand tool) or nil when the hands are empty.
function M.getHeldItem(player)
    if player == nil or player.isDeleted == true then return nil end
    local tool = player:getHeldHandTool()
    if tool ~= nil then
        if ADS_Canisters.isCanisterHandTool(tool) then
            return tool:getCanisterVehicle(), tool, "proxy"
        end
        return nil, tool, "tool"
    end
    local hands = player.hands
    local node = hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode or nil
    if node ~= nil and g_currentMission ~= nil then
        return g_currentMission:getNodeObject(node), nil, "hands"
    end
    return nil
end

local function hasFreeHands(player)
    return player ~= nil and player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
end

-- ==========================================================
--                   SLOTS (SERVER AND CLIENT)
-- ==========================================================

local function getServerState(vehicle, create)
    local state = serverStates[vehicle]
    if state == nil and create then
        state = { slots = {}, pending = nil, pendingMs = 0 }
        serverStates[vehicle] = state
    end
    return state
end

--- Container holding a stored item (vehicle tool box, case, or skid), or nil.
function M.getStoredContainer(item)
    if item == nil or item.isDeleted then
        return nil
    end
    if g_server ~= nil then
        local container = storedBy[item]
        if container ~= nil and not container.isDeleted then
            return container
        end
        return nil
    end
    local itemId = NetworkUtil ~= nil and NetworkUtil.getObjectId ~= nil and NetworkUtil.getObjectId(item) or nil
    if itemId == nil then
        return nil
    end
    for vehicleId, state in pairs(clientStates) do
        for _, id in pairs(state.ids or {}) do
            if id == itemId then
                local container = NetworkUtil.getObject(vehicleId)
                if container ~= nil and not container.isDeleted then
                    return container
                end
            end
        end
    end
    return nil
end

--- Slots of a vehicle as items ({[i] = item}) and the slot count.
function M.getSlots(vehicle)
    local count = M.getSlotCount(vehicle)
    local items = {}
    if g_server ~= nil then
        local state = serverStates[vehicle]
        if state ~= nil then
            for slot, item in pairs(state.slots) do
                if not item.isDeleted then items[slot] = item end
            end
        end
        return items, count
    end
    local state = clientStates[NetworkUtil.getObjectId(vehicle)]
    if state ~= nil then
        count = math.max(count, state.count)
        for slot, id in pairs(state.ids) do
            local item = id ~= 0 and NetworkUtil.getObject(id) or nil
            if item ~= nil and not item.isDeleted then items[slot] = item end
        end
    end
    return items, math.min(count, M.MAX_STORED_SLOTS)
end

--- Resolved item at a single slot, without copying the whole slot table.
function M.getSlotItem(vehicle, slot)
    if g_server ~= nil then
        local state = serverStates[vehicle]
        local item = state ~= nil and state.slots[slot] or nil
        return item ~= nil and not item.isDeleted and item or nil
    end
    local state = clientStates[NetworkUtil.getObjectId(vehicle)]
    local id = state ~= nil and state.ids[slot] or nil
    local item = id ~= nil and id ~= 0 and NetworkUtil.getObject(id) or nil
    return item ~= nil and not item.isDeleted and item or nil
end

--- First slot and slot count of the compartment the player uses: the
--- compartment on the player's side of a locker that has them, otherwise
--- the whole container. A compartment locker out of reach has no slots.
--- tolerance: extra reach (m), as for getAccessBlock.
function M.getSlotRange(vehicle, player, tolerance)
    local owner = getLockerOwner(vehicle)
    if owner ~= nil and owner.getCompartment ~= nil then
        local first, count = owner.getCompartment(vehicle, player, tolerance)
        if first == nil then return 1, 0 end
        return first, count
    end
    local _, count = M.getSlots(vehicle)
    return 1, math.min(count, M.MAX_SLOTS)
end

--- A slot is taken by a stored item or by a saved item still being resolved
--- after loading (its object may not exist yet).
local function isSlotTaken(vehicle, items, slot)
    if items[slot] ~= nil or (isCase(vehicle) and ADS_ToolCase.hasLegacyGun(vehicle, slot)) then return true end
    local state = serverStates[vehicle]
    for _, entry in ipairs(state ~= nil and state.pending or {}) do
        if entry.slot == slot then return true end
    end
    return false
end

--- A barrel may be reserved while its saved pump is still loading.
function M.isSlotOccupied(vehicle, slot)
    if g_server ~= nil then
        local state = serverStates[vehicle]
        return state ~= nil and isSlotTaken(vehicle, state.slots, slot)
    end
    local state = clientStates[NetworkUtil.getObjectId(vehicle)]
    return state ~= nil and (state.ids[slot] or 0) ~= 0
end

--- First slot holding an item that passes filter(item), or nil.
function M.findItemSlot(vehicle, filter)
    local items, count = M.getSlots(vehicle)
    for slot = 1, count do
        local item = items[slot]
        if item ~= nil and filter(item) then return slot, item end
    end
    return nil
end

--- First free slot; with a player, only in the player's compartment.
function M.getFirstEmptySlot(vehicle, player, tolerance)
    local items, count = M.getSlots(vehicle)
    local first = 1
    if player ~= nil then first, count = M.getSlotRange(vehicle, player, tolerance) end
    for slot = first, first + count - 1 do
        if not isSlotTaken(vehicle, items, slot) then return slot end
    end
end

--- Used and total slots; with a player, of the player's compartment.
function M.getUsedCount(vehicle, player)
    local items, count = M.getSlots(vehicle)
    local first = 1
    if player ~= nil then first, count = M.getSlotRange(vehicle, player) end
    local used = 0
    for slot = first, first + count - 1 do
        if items[slot] ~= nil then used = used + 1 end
    end
    return used, count
end

-- ==========================================================
--                       ITEM PRESENTATION
-- ==========================================================

local function iconIfExists(path)
    if iconExists[path] == nil then
        iconExists[path] = fileExists(MOD_DIRECTORY .. path) == true
    end
    return iconExists[path] and path or nil
end

local function getText(key)
    return g_i18n:getText(key)
end

local CANISTER_NAME_KEYS = {
    motorOil = "ads_ws_consumable_motor_oil",
    transmissionHydraulicOil = "ads_ws_consumable_transmission_hydraulic_oil",
    hydraulicOil = "ads_ws_consumable_hydraulic_oil",
    gearOil = "ads_ws_consumable_gear_oil",
    diesel = "ads_vs_value_diesel",
    usedOil = "ads_filltype_used_oil",
    usedFluids = "ads_filltype_used_coolant",
    coolant = "ads_ws_consumable_coolant"
}

local function getLocalizedCanisterName(consumableKey)
    local key = consumableKey ~= nil and CANISTER_NAME_KEYS[consumableKey] or nil
    if key == nil then return nil end
    if g_i18n.hasText ~= nil and not g_i18n:hasText(key) then return nil end
    local text = getText(key)
    return text ~= nil and text ~= "" and text ~= key and text or nil
end

local function getGreaseTier(item)
    local grams = item.getFillUnitFillLevel ~= nil and item:getFillUnitFillLevel(1) or 0
    if grams <= 0 or ADS_Consumables == nil or item.getFillUnitFillType == nil then
        return nil, grams
    end
    return ADS_Consumables.getGreaseTierByFillType(item:getFillUnitFillType(1)), grams
end

local function tierBadges(kind, tier)
    local badge = tier and ADS_Utils.getTierBadge and ADS_Utils.getTierBadge(kind, tier)
    if badge then return {badge}, badge.color end
end

local function getPartBadges(item)
    if ADS_Utils == nil then return nil end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        local state = ADS_SparePartsBox.getState(item)
        if state == nil or state.tier == nil or ADS_Utils.getTierBadge == nil then return nil end
        local badge
        if ADS_SparePartsBox.isLooseFilter(item) then
            local qualities = ADS_Config ~= nil and ADS_Config.SPARE_PARTS_BOX ~= nil
                and ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES or nil
            local quality = qualities ~= nil and qualities[state.tier] or nil
            badge = quality ~= nil and ADS_Utils.getTierBadge("consumable", quality)
                or ADS_Utils.getTierBadge("component", state.tier)
        else
            badge = ADS_Utils.getTierBadge("component", state.tier)
        end
        return badge ~= nil and { badge } or nil
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(item) then
        local partState = ADS_ConsumablePack.getPartState(item)
        if partState == nil then return nil end
        local badges = {}
        local sizeBadge = ADS_Utils.getSizeBadge ~= nil and ADS_Utils.getSizeBadge(partState.grade) or nil
        if sizeBadge ~= nil then badges[#badges + 1] = sizeBadge end
        local tierBadge = ADS_Utils.getTierBadge ~= nil
            and ADS_Utils.getTierBadge("consumable", partState.quality) or nil
        if tierBadge ~= nil then badges[#badges + 1] = tierBadge end
        return #badges > 0 and badges or nil, sizeBadge, partState
    end
    return nil
end

--- Name of an item for prompts and radial menus. Shop names of tools start with
--- "ADS <model>"; their typeDesc holds the plain name, which fits these labels.
local function getPlainName(item)
    if (isGreaseGun(item) or ADS_Canisters.getToolItemIcon(item) ~= nil or ADS_Canisters.getCaseToolSlot(item) ~= nil)
        and item.typeDesc ~= nil and item.typeDesc ~= "" then
        return item.typeDesc
    end
    return item:getFullName()
end

local function getGunPaint(item, colorId)
    if not g_storeManager or not g_storeManager.getItemByXMLFilename or ADS_Utils.isHeadlessServer() then return nil end
    local filename = item and item.configFileName or MOD_DIRECTORY .. GREASE_GUN_XML
    local store = g_storeManager:getItemByXMLFilename(filename)
    local palette = store and store.configurations and store.configurations.baseColor
    if not palette then return nil end
    local id = colorId or (item and item.configurations and item.configurations.baseColor)
        or (store.defaultConfigurationIds and store.defaultConfigurationIds.baseColor) or 1
    local config = palette[id]
    if not config then return nil end
    if item and item.configurationData and config.getColorAndMaterialFromVehicle then
        return (config:getColorAndMaterialFromVehicle(item))
    end
    return config.color
end

-- Short identifiers are the same in every language. Only the caption uses
-- the local grease name. A cartridge has neither paint nor a level gauge.
local GREASE_CODES = {LIZARD = "UNI", ORIGINAL = "HD", PREMIUM = "BRG"}

function M.setGreaseTag(option, tier)
    option.badges, option.tagColor = tierBadges("grease", tier)
    option.tagText = GREASE_CODES[tier] or "—"
end

local function setGroundGauge(option, level, capacity)
    if option.ground and capacity and capacity > 0 then
        option.gauge, option.level = true, math.clamp(level / capacity, 0, 1)
    end
end

local function formatGrease(name, tier, grams, option, capacity, paint)
    local amount = string.format(getText("ads_activity_source_grams"),
        ADS_Units.isMetric() and tostring(math.floor(grams + 0.5)) or ADS_Units.number(grams, "g", 0),
        ADS_Units.label("g", getText("ads_unit_gram_short")))
    if option then
        M.setGreaseTag(option, tier)
        option.paintColor = paint
        option.tagLevel = tier and capacity and capacity > 0 and math.min(grams / capacity, 1) or nil
        option.amount = amount
        option.detail = tier and getText("ads_grease_type_" .. string.lower(tier)) or getText("ads_storage_no_grease")
        option.wheelText = string.format(getText("ads_vehicle_toolbox_take"), name)
        if option.ground then
            if option.badges then option.badges[1].text = option.tagText end
            option.detail, option.amount = option.detail .. " · " .. amount, nil
            setGroundGauge(option, grams, capacity)
        end
    end
    local contents = tier and getText("ads_grease_type_short_" .. string.lower(tier)) .. ", " .. amount or amount
    return string.format("%s (%s)", name, contents)
end

-- Legacy case slots have no physical object until the player takes the gun.
function M.getLegacyGunOption(gun, index, enabled)
    local option = {caseTile = 4, enabled = enabled}
    local tier = gun.grams > 0 and ADS_Consumables.GREASE_FILL_TYPES[gun.fillType] or nil
    local name = string.format(getText("ads_tool_case_gun_slot"), index)
    local label = formatGrease(name, tier, gun.grams, option,
        ADS_Config.MAINTENANCE.CONSUMABLE_PRICING.GREASE_CARTRIDGE_GRAMS, getGunPaint(nil, gun.color))
    option.text = string.format(getText("ads_vehicle_toolbox_take"), label)
    return option
end

local function setVolumeTag(option, unit, level, capacity, contents)
    local decimals = unit == "l" and (level > 0 and level < 0.1 and 2 or 1) or 0
    local amount, label = ADS_Units.number(level, unit, decimals, true), ADS_Units.label(unit)
    option.tagText = amount .. " " .. label
    local detail = capacity > 0 and string.format(getText("ads_activity_amount_liters"),
        amount, ADS_Units.number(capacity, unit, 0, true), label) or option.tagText
    option.detail = contents and contents .. " · " .. detail or detail
    setGroundGauge(option, level, capacity)
end

-- Build the wheel and the full help text from the same contents snapshot.
local function formatItemLabel(item, option, fillType, level, capacity, info, isEmpty)
    if item == nil or item.isDeleted then return "" end
    if fillType ~= nil then
        local title = getText(ADS_Canisters.TITLE_KEY)
        local fluid = not isEmpty and g_fillTypeManager:getFillTypeByIndex(fillType) or nil
        local contents = fluid and fluid.title
        if option then
            option.badges, option.tagColor = tierBadges("consumable", not isEmpty and info and info.tier)
            local short = not isEmpty and info and getLocalizedCanisterName(info.consumableKey)
            local fluidName = short or contents
            local detail = option.ground and (fluidName and title or getText("ads_ingame_menu_inv_detail_empty")) or fluidName
            option.wheelText = string.format(getText("ads_vehicle_toolbox_take"), option.ground and fluidName or title)
            setVolumeTag(option, "l", level or 0, capacity or 0, detail)
            if option.ground then return title end
        end
        if contents ~= nil then title = title .. " — " .. contents end
        return string.format(getText("ads_vehicle_toolbox_canister"), title,
            ADS_Units.volume(level or 0, 1), ADS_Units.volume(capacity or 0, 0))
    end
    local gun = isGreaseGun(item)
    if gun or isCartridge(item) then
        local tier, grams = getGreaseTier(item)
        local capacity = option and gun and item.getFillUnitCapacity and item:getFillUnitCapacity(1) or nil
        local paint = option and gun and getGunPaint(item) or nil
        local name = gun and getPlainName(item) or getText("ads_storage_grease_cartridge")
        return formatGrease(name, tier, grams, option, capacity, paint)
    end
    if option then
        local bottle = isChainOilBottle(item)
        if bottle or (ADS_Canisters.isLeverOilerItem and ADS_Canisters.isLeverOilerItem(item)) then
            local name = bottle and getText("ads_storage_chain_oil_bottle") or getPlainName(item)
            if item.getFillUnitFillLevel and item.getFillUnitCapacity then
                option.wheelText = string.format(getText("ads_vehicle_toolbox_take"), name)
                setVolumeTag(option, "ml", item:getFillUnitFillLevel(1) or 0, item:getFillUnitCapacity(1) or 0)
            end
        end
        local badges, size, pack = getPartBadges(item)
        option.badges = badges
        if size then option.tagText, option.tagColor = size.text, size.color end
        if option.ground and pack then
            local name = getText(pack.targetId == "battery" and "ads_ws_consumable_battery" or "ads_ws_consumable_air_filter")
            option.wheelText = string.format(getText("ads_vehicle_toolbox_take"), name)
            if pack.isUsed then
                option.detail = getText("ads_wrench_part_used") .. " · "
                    .. getText(ADS_Consumables.getVisualConditionKey(pack.targetId, pack))
            end
            return name
        end
    end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        local state = ADS_SparePartsBox.getState(item)
        local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(state.componentId) or nil
        local name = definition ~= nil and definition.name ~= nil and getText(definition.name) or item:getFullName()
        if state.vehicleName ~= nil and state.vehicleName ~= "" and state.vehicleName ~= "-" then
            if option and option.ground then option.detail = state.vehicleName end
            return string.format("%s (%s)", name, state.vehicleName), name, state
        end
        if option and option.ground then return name, name, state end
        return name
    end
    return (getPlainName(item))
end

--- Display name of a stored or held item.
function M.getItemLabel(item)
    if item == nil or item.isDeleted then return "" end
    return (formatItemLabel(item, nil, ADS_Canisters.getCanisterFluid(item)))
end

--- Size and quality chips for callers outside the storage wheel.
function M.getItemBadges(item)
    if item == nil or item.isDeleted or ADS_Utils == nil then return nil end
    local fillType, _, _, info, isEmpty = ADS_Canisters.getCanisterFluid(item)
    if fillType ~= nil then return (tierBadges("consumable", not isEmpty and info and info.tier)) end
    if isGreaseGun(item) or isCartridge(item) then return (tierBadges("grease", getGreaseTier(item))) end
    return (getPartBadges(item))
end

-- BrandManager resolves both base-game and mod paths. Cache texture probes
-- across slots and menu refreshes, including missing PNG aliases of DDS files.
local function getPartBrand(state)
    local key = state.brandName
    if not key or key == "" or key == "NONE" or state.isPreview or not g_brandManager
        or ADS_Utils.isHeadlessServer() then return nil end
    local brand = g_brandManager:getBrandByName(key)
    local path = brand and brand.image
    if not path or path == "" then return nil end
    if iconExists[path] == nil then
        iconExists[path] = textureFileExists(path) == true
    end
    if not iconExists[path] then return nil end

    -- Strip only a complete leading display name (including multi-word makes).
    -- LIZARD is also the default when no real brand was recorded on the box.
    local model, title = state.vehicleName, brand.title
    if title and title ~= "" and string.upper(model:sub(1, #title)) == string.upper(title) then
        local suffix = model:sub(#title + 1)
        if not suffix:find("%S") then return nil end
        if suffix:match("^%s") then return path, suffix:match("^%s+(.+)$") end
    end
    if key == "LIZARD" then return nil end
    return path, model
end

--- Resolve only the item under the reticle. Never expose a hidden defect,
--- exact remaining life, battery charge or other diagnostic readings here.
function M.getGroundCaption(item)
    local option = {ground = true}
    local label, name, part = formatItemLabel(item, option, ADS_Canisters.getCanisterFluid(item))
    if part then
        if option.detail then
            local logo, model = getPartBrand(part)
            option.brandIcon, option.detail = logo, model or option.detail
        end
        if ADS_SparePartsBox.isUsed(item) or part.defectRevealed then
            option.badges = tierBadges("component", "USED")
            local resource = tonumber(part.resource)
            local condition = part.defectRevealed and getText("ads_ws_component_status_defect")
                or ADS_Utils.formatCondition(resource and resource >= 0 and resource or nil, false)
            option.detail = option.detail and option.detail .. " · " .. condition or condition
        end
    end
    option.title = option.wheelText or string.format(getText("ads_vehicle_toolbox_take"), name or label)
    return option
end

local function getItemIcon(item, info)
    if item == nil or item.isDeleted then return {} end
    if info ~= nil and info.icon ~= nil then return { icon = iconIfExists(info.icon) or ICON_PART_FALLBACK } end
    if info ~= nil then
        return { icon = iconIfExists(ICON_CONSUMABLES .. info.consumableKey .. ".dds") or ICON_PART_FALLBACK }
    end
    if isGreaseGun(item) then
        return { caseTile = 4 }
    end
    if isCartridge(item) then
        return { icon = iconIfExists(CARTRIDGE_ICON) or ICON_PART_FALLBACK }
    end
    if isChainOilBottle(item) then
        return { icon = iconIfExists(CHAIN_OIL_ICON) or ICON_PART_FALLBACK }
    end
    local caseSlot = ADS_Canisters.getCaseToolSlot(item)
    if caseSlot ~= nil and caseSlot <= #ADS_Canisters.CASE_TOOL_ITEMS then
        return {caseTile = caseSlot}
    end
    local toolIcon = ADS_Canisters.getToolItemIcon(item)
    if toolIcon ~= nil then
        return {icon = toolIcon}
    end
    if ADS_Canisters.isToolItem(item) then
        return {icon = M.BATTERY_TESTER_ICON}
    end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(item) then
        local componentId = ADS_SparePartsBox.getState(item).componentId or ""
        return { icon = iconIfExists(ICON_CONSUMABLES .. componentId .. ".dds")
            or iconIfExists(ADS_Components.getComponentIconPath(componentId)) or ICON_PART_FALLBACK }
    end
    if ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(item) then
        local targetId = ADS_ConsumablePack.getPartTargetId(item) or "airFilter"
        return { icon = iconIfExists(ICON_CONSUMABLES .. targetId .. ".dds") or ICON_PART_FALLBACK }
    end
    return { icon = ICON_PART_FALLBACK }
end

--- Icon of an item: {icon = path} or {caseTile = n} (tool case atlas).
function M.getItemIcon(item)
    if item == nil or item.isDeleted then return {} end
    local _, _, _, info = ADS_Canisters.getCanisterFluid(item)
    return getItemIcon(item, info)
end

--- Only a refill can change an existing loose item's icon. Keep the same
--- marker between scans and resolve its descriptive text on demand.
function M.getGroundMarker(item, previous)
    local _, _, _, info = ADS_Canisters.getCanisterFluid(item)
    if previous and previous.kind == "ground" and previous.fluid == info then
        previous.caption = nil
        return previous
    end
    if not info and not (ADS_SparePartsBox and ADS_SparePartsBox.isBox(item))
        and not (ADS_ConsumablePack and ADS_ConsumablePack.isPack(item))
        and not isGreaseGun(item) and not isCartridge(item) and not isChainOilBottle(item)
        and not ADS_Canisters.isLeverOilerItem(item) then return nil end
    local marker = getItemIcon(item, info)
    marker.item, marker.kind, marker.fluid = item, "ground", info
    return marker
end

--- Radial menu entries of the vehicle's tool box (of the player's compartment).
function M.getMenuOptions(vehicle, player)
    local items = M.getSlots(vehicle)
    local first, count = M.getSlotRange(vehicle, player)
    local free = hasFreeHands(player)
    local options = {}
    local takeFormat = getText("ads_vehicle_toolbox_take")
    for slot = 1, count do
        local item = items[first + slot - 1]
        if item ~= nil then
            local fillType, level, capacity, info, isEmpty = ADS_Canisters.getCanisterFluid(item)
            local option = getItemIcon(item, info)
            local label, partName, part = formatItemLabel(item, option, fillType, level, capacity, info, isEmpty)
            if part then
                option.brandIcon, option.modelName = getPartBrand(part)
                if option.brandIcon then option.wheelText = string.format(takeFormat, partName) end
            end
            option.item, option.enabled, option.label = item, free, label
            option.text = string.format(takeFormat, label)
            options[slot] = option
        else
            options[slot] = {
                enabled = false, empty = true,
                text = string.format(getText("ads_vehicle_toolbox_empty_slot"), slot, count)
            }
        end
    end
    return options
end

--- The vehicle toolbox storage marker: enabled, label text and optional warning. A nil text hides
--- the marker: anything excluded by this container's size or ownership
--- rules, including a reserved box or another farm's item,
--- gets no marker at all, as if the hands were empty. Only an item that fits
--- shows it, with a reason when it cannot go in right now (full, moving, far).
function M.getStoreChoice(vehicle, player)
    local item, _, mode = M.getHeldItem(player)
    if mode == nil or mode == "tool" or item == nil then return false, nil end
    if M.getItemKind(item, vehicle, player) == nil or item:getOwnerFarmId() ~= vehicle:getOwnerFarmId() then
        return false, nil
    end
    local block = M.getAccessBlock(vehicle, player, 0)
    if block == M.FEEDBACK.UNAVAILABLE then return false, nil end
    local used, count = M.getUsedCount(vehicle, player)
    -- Short on purpose: the HUD shows it as a button; the item is the one in the hands.
    local label = string.format(getText("ads_vehicle_toolbox_store"), math.min(used + 1, count), count)
    if used >= count then
        return false, label, getText("ads_vehicle_toolbox_full")
    end
    if block ~= nil then
        return false, label, getText(FEEDBACK_TEXT_KEYS[block])
    end
    return true, label
end

-- ==========================================================
--                       CLIENT REQUESTS
-- ==========================================================

--- Owning client: let go of an item carried in the bare hands before asking
--- the server to store it, and return that item. The hand joint lives on the
--- owning client; the server only releases its own copy, so a kept client
--- joint would hold the hidden item as a frozen "ghost" only this client sees.
--- Same order as ADS_Canisters.requestGrip.
function M.releaseHandsForStore(player)
    local item, _, mode = M.getHeldItem(player)
    if mode ~= "hands" or item == nil then return nil end
    local hands = player.hands
    if hands ~= nil and hands.dropHeldItem ~= nil then
        hands:dropHeldItem()
    end
    return item
end

--- A take carries the displayed object. A store can instead carry a released bare-hand item.
function M.request(vehicle, action, selectedItem)
    -- Resolve the bank before releasing a held item or dispatching the
    -- request. The server validates that same bank against its own reach.
    local owner = getLockerOwner(vehicle)
    local compartment = 0
    if owner ~= nil and owner.getCompartmentIndex ~= nil then
        compartment = owner.getCompartmentIndex(vehicle, g_localPlayer)
        if compartment == nil then return false end
    end
    if action == M.ACTION_STORE then
        selectedItem = g_server == nil and M.releaseHandsForStore(g_localPlayer) or nil
    elseif selectedItem == nil or selectedItem.isDeleted then
        M.onSlotChanged(vehicle)
        return false
    end
    if g_server ~= nil then
        return M.requestServer(vehicle, g_localPlayer, action, nil, selectedItem, compartment)
    end
    ADS_VehicleToolBoxEvent.sendRequest(vehicle, action, selectedItem, compartment)
    return true
end

function M.onSlotChanged(vehicle)
    if ADS_Utils.isHeadlessServer() then return end
    if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.onToolBoxSlotChanged(vehicle) end
    if g_currentMission ~= nil then
        ADS_Utils.showWarning(getText("ads_vehicle_toolbox_slot_changed"), 2000)
    end
end

function M.showFeedback(code)
    local key = FEEDBACK_TEXT_KEYS[code]
    if key ~= nil and g_currentMission ~= nil then
        ADS_Utils.showWarning(getText(key), 2000)
    end
end

local function sendFeedback(player, connection, code)
    if connection ~= nil then
        ADS_VehicleToolBoxEvent.sendFeedback(connection, code)
    elseif player ~= nil and player == g_localPlayer then
        M.showFeedback(code)
    end
end

--- Owning client: take the box the server put in front of the player.
function M.pickUpLocal(item)
    local player = g_localPlayer
    local hands = player ~= nil and player.hands or nil
    if item == nil or item.isDeleted or hands == nil or hands.pickUpTarget == nil
        or item.rootNode == nil or player:getAreHandsHoldingObject() then
        return
    end
    -- The native targeter result carries the hold distance from the camera.
    local ix, iy, iz = getWorldTranslation(item.rootNode)
    local x, y, z = player:getLookRay()
    local distance = 1
    if x ~= nil then
        distance = math.sqrt((ix - x) ^ 2 + (iy - y) ^ 2 + (iz - z) ^ 2)
    end
    local maxDistance = HandToolHands ~= nil and HandToolHands.PICKUP_DISTANCE or 2
    distance = math.max(0.6, math.min(distance, maxDistance))
    hands:pickUpTarget({ node = item.rootNode, distance = distance, x = ix, y = iy, z = iz })
end

-- ==========================================================
--                       SERVER ACTIONS
-- ==========================================================

local function getFallbackPose(vehicle, slot, count)
    local offset = ((slot or 1) - ((count or 1) + 1) * 0.5) * 0.45
    local x, y, z = ADS_Utils.getDropPositionBesideVehicle(vehicle, offset)
    local _, rotY = getWorldRotation(vehicle.rootNode)
    return x, y, z, rotY or 0
end

local function placeAtFallback(vehicle, item, slot, count)
    if item == nil or item.isDeleted or item.setAbsolutePosition == nil then return end
    local x, y, z, rotY = getFallbackPose(vehicle, slot, count)
    item:setAbsolutePosition(x, y, z, 0, rotY, 0)
end

local function setSlot(vehicle, slot, item)
    local state = getServerState(vehicle, true)
    local previous = state.slots[slot]
    if previous ~= nil then storedBy[previous] = nil end
    state.slots[slot] = item
    if item ~= nil then storedBy[item] = vehicle end
end

local function broadcastState(vehicle)
    if g_server ~= nil and ADS_VehicleToolBoxEvent ~= nil then
        ADS_VehicleToolBoxEvent.broadcastState(vehicle)
    end
    -- The service cart weighs more and can't be lifted while loaded.
    if g_server ~= nil and ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.onStorageChanged ~= nil then
        ADS_FieldServiceSkid.onStorageChanged(vehicle)
    end
end

--- Put a stored item back into slot or, failing that, beside the vehicle.
local function restoreItem(vehicle, slot, item)
    if item == nil or item.isDeleted then return end
    if not ADS_Canisters.isStored(item) then
        ADS_Canisters.parkStoredServer(item)
    end
    -- The drum or its entire pallet can disappear during the asynchronous grip.
    local live = vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting
        and not vehicle.markedForDeletion and vehicle.rootNode ~= nil and vehicle.rootNode ~= 0
    local valid = live and (M.isContainer(vehicle) or (hasPumpSockets(vehicle)
        and ADS_BarrelPallet.isDrumPresent(vehicle, slot)))
    local state = valid and getServerState(vehicle, true) or nil
    if state ~= nil and state.slots[slot] == nil then
        setSlot(vehicle, slot, item)
        placeAtFallback(vehicle, item, slot, M.getSlotCount(vehicle))
        broadcastState(vehicle)
        return
    end
    local x, y, z, rotY
    if live then
        x, y, z, rotY = getFallbackPose(vehicle, slot, M.getSlotCount(vehicle))
    end
    ADS_Canisters.unparkStoredServer(item, x, y, z, rotY)
end

local function isHeldByAnyPlayer(item)
    local players = g_currentMission ~= nil and g_currentMission.playerSystem or nil
    if players == nil or item.rootNode == nil then return false end
    for i = 1, players:getPlayerCount() do
        local hands = players:getPlayerByIndex(i).hands
        if hands ~= nil and hands.spec_hands ~= nil and hands.spec_hands.heldItemNode == item.rootNode then
            return true
        end
    end
    return false
end

--- A client lets go of a bare-hand item before its store request arrives
--- (releaseHandsForStore), so the server may already see empty hands. Accept
--- that item only while it is a free world item right beside the player.
local function isReleasedFromHands(player, item)
    if item == nil or item.isDeleted or item.rootNode == nil or player.rootNode == nil
        or ADS_Canisters.isParked(item) or storedBy[item] ~= nil or isHeldByAnyPlayer(item) then
        return false
    end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local ix, iy, iz = getWorldTranslation(item.rootNode)
    local reach = config().RELEASED_ITEM_REACH
    return (ix - px) ^ 2 + (iy - py) ^ 2 + (iz - pz) ^ 2 <= reach * reach
end

local function storeServer(vehicle, player, connection, releasedItem)
    local item, tool, mode = M.getHeldItem(player)
    if mode == nil and isReleasedFromHands(player, releasedItem) then
        item, mode = releasedItem, "hands"
    end
    if mode == nil then
        return sendFeedback(player, connection, M.FEEDBACK.UNAVAILABLE)
    end
    if mode == "tool" or item == nil then
        return sendFeedback(player, connection, M.FEEDBACK.NOT_ALLOWED)
    end
    local kind, reason = M.getItemKind(item, vehicle, player)
    if kind == nil then
        return sendFeedback(player, connection, reason)
    end
    if item:getOwnerFarmId() ~= vehicle:getOwnerFarmId() then
        return sendFeedback(player, connection, M.FEEDBACK.NOT_ALLOWED)
    end
    local slot = M.getFirstEmptySlot(vehicle, player, config().SERVER_DISTANCE_TOLERANCE)
    if slot == nil then
        return sendFeedback(player, connection, M.FEEDBACK.FULL)
    end

    if mode == "proxy" then
        if not ADS_Canisters.storeHeldServer(player, tool, item) then
            return sendFeedback(player, connection, M.FEEDBACK.UNAVAILABLE)
        end
    else
        if ADS_Canisters.isParked(item) then
            return sendFeedback(player, connection, M.FEEDBACK.UNAVAILABLE)
        end
        local hands = player.hands
        if hands ~= nil and hands.dropHeldItem ~= nil and hands.spec_hands ~= nil
            and hands.spec_hands.heldItemNode == item.rootNode then
            hands:dropHeldItem()
        end
        ADS_Canisters.parkStoredServer(item)
    end

    setSlot(vehicle, slot, item)
    placeAtFallback(vehicle, item, slot, M.getSlotCount(vehicle))
    broadcastState(vehicle)
    log_dbg("Stored", tostring(item.uniqueId), "in slot", tostring(slot), "of", vehicle:getFullName())
    return true
end

local function takeServer(vehicle, player, slot, connection, expectedItem)
    if not hasFreeHands(player) or not ADS_Canisters.canTakeIntoHands(player) then
        return sendFeedback(player, connection, M.FEEDBACK.HANDS_FULL)
    end
    local state = serverStates[vehicle]
    local item = state ~= nil and state.slots[slot] or nil
    -- The request's network object must still occupy this exact slot. Missing
    -- or unresolved references never authorize taking its current occupant.
    if item == nil or item.isDeleted or item ~= expectedItem then
        if item ~= nil and item.isDeleted then
            setSlot(vehicle, slot, nil)
            broadcastState(vehicle)
        end
        if connection ~= nil then
            ADS_VehicleToolBoxEvent.sendSlotChanged(connection, vehicle)
        elseif player == g_localPlayer then
            M.onSlotChanged(vehicle)
        end
        return false
    end
    if not ADS_Canisters.isStored(item) then
        ADS_Canisters.parkStoredServer(item)
    end

    -- Clients learn that the slot is empty before the item changes state.
    setSlot(vehicle, slot, nil)
    broadcastState(vehicle)

    if ADS_Canisters.isGrippable(item) then
        local started = ADS_Canisters.gripStoredServer(player, item, connection, function(failedItem)
            restoreItem(vehicle, slot, failedItem)
        end)
        if not started then
            restoreItem(vehicle, slot, item)
            return sendFeedback(player, connection, M.FEEDBACK.UNAVAILABLE)
        end
        return true
    end

    -- Parts box: in front of the player, then into the bare hands.
    local x, y, z = localToWorld(player.rootNode, 0, 0.9, 0.55)
    local _, rotY = getWorldRotation(player.rootNode)
    if g_terrainNode ~= nil then
        y = math.max(y, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + 0.05)
    end
    ADS_Canisters.unparkStoredServer(item, x, y, z, rotY)
    if player == g_localPlayer then
        M.pickUpLocal(item)
    elseif connection ~= nil then
        ADS_VehicleToolBoxEvent.sendPickUp(connection, item)
    end
    return true
end

--- Server: put a world item (just spawned, e.g. a case set) into a slot.
function M.storeItemServer(vehicle, slot, item)
    if g_server == nil or not M.isContainer(vehicle) or item == nil or item.isDeleted
        or slot == nil or slot < 1 or slot > M.getSlotCount(vehicle) then
        return false
    end
    local state = getServerState(vehicle, true)
    if isSlotTaken(vehicle, state.slots, slot) or storedBy[item] ~= nil or ADS_Canisters.isParked(item) then
        return false
    end
    ADS_Canisters.parkStoredServer(item)
    setSlot(vehicle, slot, item)
    placeAtFallback(vehicle, item, slot, M.getSlotCount(vehicle))
    broadcastState(vehicle)
    return true
end

--- A free world item: not stored, parked or in anyone's hands.
function M.isLooseItem(item)
    return item ~= nil and not item.isDeleted and storedBy[item] == nil
        and not ADS_Canisters.isParked(item) and not isHeldByAnyPlayer(item)
end

--- Server: store a loose item dropped into a locker's loading trigger, in the
--- first free slot of any compartment. Returns true, or false and a FEEDBACK
--- code.
function M.storeDroppedServer(vehicle, item)
    if g_server == nil or not M.isContainer(vehicle) or item == vehicle or not M.isLooseItem(item) then
        return false, M.FEEDBACK.UNAVAILABLE
    end
    local kind, reason = M.getItemKind(item, vehicle)
    if kind == nil then
        return false, reason
    end
    if item.getOwnerFarmId == nil or item:getOwnerFarmId() ~= vehicle:getOwnerFarmId() then
        return false, M.FEEDBACK.NOT_ALLOWED
    end
    local slot = M.getFirstEmptySlot(vehicle)
    if slot == nil then
        return false, M.FEEDBACK.FULL
    end
    if not M.storeItemServer(vehicle, slot, item) then
        return false, M.FEEDBACK.UNAVAILABLE
    end
    log_dbg("Loaded", tostring(item.uniqueId), "into slot", tostring(slot), "of", vehicle:getFullName())
    return true
end

--- Server: remove a stored item from its container (e.g. before remote sale or drop).
--- pose {x, y, z, rotY}: where to put it down; beside the container without one.
function M.removeStoredItemServer(item, skipUnpark, pose)
    if g_server == nil or item == nil then
        return false, nil
    end
    local container = storedBy[item]
    if container == nil then
        return false, nil
    end
    local state = serverStates[container]
    if state == nil then
        storedBy[item] = nil
        return false, nil
    end
    local foundSlot = nil
    for slot, slotItem in pairs(state.slots) do
        if slotItem == item then
            foundSlot = slot
            break
        end
    end
    if foundSlot == nil then
        storedBy[item] = nil
        return false, nil
    end
    setSlot(container, foundSlot, nil)
    if skipUnpark then
        if ADS_Canisters ~= nil and ADS_Canisters.clearStoredServer ~= nil then
            ADS_Canisters.clearStoredServer(item)
        end
    elseif not item.isDeleted and ADS_Canisters ~= nil and ADS_Canisters.isStored ~= nil and ADS_Canisters.isStored(item) then
        local x, y, z, rotY
        if pose ~= nil then
            x, y, z, rotY = pose[1], pose[2], pose[3], pose[4]
        elseif not container.isDeleted then
            x, y, z, rotY = getFallbackPose(container, foundSlot, M.getSlotCount(container))
        end
        ADS_Canisters.unparkStoredServer(item, x, y, z, rotY)
    end
    broadcastState(container)
    return true, container
end

--- action: ACTION_STORE, or n to take wheel entry n (slot n of the player's
--- compartment). requestItem is the selected item on take or the item
--- released from the bare hands on store.
local function requestServerScoped(vehicle, player, action, connection, requestItem)
    local block = M.getAccessBlock(vehicle, player, config().SERVER_DISTANCE_TOLERANCE)
    if block ~= nil then
        sendFeedback(player, connection, block)
        return false
    end
    if action == M.ACTION_STORE then
        return storeServer(vehicle, player, connection, requestItem) == true
    end
    if action >= 1 and action <= M.MAX_SLOTS then
        local first, count = M.getSlotRange(vehicle, player, config().SERVER_DISTANCE_TOLERANCE)
        if action > count then
            sendFeedback(player, connection, M.FEEDBACK.EMPTY_SLOT)
            return false
        end
        return takeServer(vehicle, player, first + action - 1, connection, requestItem) == true
    end
    return false
end

-- For a drum pallet the compartment is the physical drum index. Never
-- substitute another empty slot when two players select the same socket.
local function requestPumpServer(vehicle, player, action, connection, slot, requestItem)
    if not ADS_BarrelPallet.canReachPump(vehicle, slot, player, config().SERVER_DISTANCE_TOLERANCE) then
        return false
    end
    if ADS_BarrelPallet.getPumpSockets(vehicle)[slot].operatorId ~= nil then return false end
    if action == slot then
        return takeServer(vehicle, player, slot, connection, requestItem) == true
    end
    if action ~= M.ACTION_STORE or M.isSlotOccupied(vehicle, slot) then return false end
    local item, tool, mode = M.getHeldItem(player)
    if mode ~= "proxy" or not ADS_Canisters.isDrumPump(item)
        or item:getOwnerFarmId() ~= vehicle:getOwnerFarmId()
        or not ADS_Canisters.storeHeldServer(player, tool, item) then return false end
    setSlot(vehicle, slot, item)
    placeAtFallback(vehicle, item, slot, M.getSlotCount(vehicle))
    broadcastState(vehicle)
    return true
end

--- compartment: the bank or compartment index the requesting client chose.
--- The locker owner handles a missing selection.
function M.requestServer(vehicle, player, action, connection, requestItem, compartment)
    if g_server == nil then return false end
    if hasPumpSockets(vehicle) then
        return requestPumpServer(vehicle, player, action, connection, compartment, requestItem)
    end
    local owner = getLockerOwner(vehicle)
    if owner == nil or owner.setRequestCompartment == nil then
        return requestServerScoped(vehicle, player, action, connection, requestItem)
    end
    owner.setRequestCompartment(vehicle, player, compartment)
    local ok, result = pcall(requestServerScoped, vehicle, player, action, connection, requestItem)
    owner.setRequestCompartment(vehicle, player, nil)
    if not ok then error(result, 0) end
    return result
end

-- ==========================================================
--                     SAVE, LOAD, DELETE
-- ==========================================================

function M.registerSavegameSchema(schema, baseKey)
    local itemKey = baseKey .. ".toolBox.item(?)"
    schema:register(XMLValueType.INT, itemKey .. "#slot", "Vehicle tool box slot")
    schema:register(XMLValueType.STRING, itemKey .. "#uniqueId", "uniqueId of the item kept in the slot")
end

function M.saveState(vehicle, xmlFile, key)
    local state = serverStates[vehicle]
    if state == nil then return end
    local index = 0
    for slot = 1, M.MAX_STORED_SLOTS do
        local item = state.slots[slot]
        if item ~= nil and not item.isDeleted and item.uniqueId ~= nil then
            local itemKey = key .. string.format(SAVE_ITEM_KEY, index)
            xmlFile:setValue(itemKey .. "#slot", slot)
            xmlFile:setValue(itemKey .. "#uniqueId", tostring(item.uniqueId))
            index = index + 1
        end
    end
    -- Items not yet resolved after loading are kept, not lost on an early save.
    for _, entry in ipairs(state.pending or {}) do
        local itemKey = key .. string.format(SAVE_ITEM_KEY, index)
        xmlFile:setValue(itemKey .. "#slot", entry.slot)
        xmlFile:setValue(itemKey .. "#uniqueId", entry.uniqueId)
        index = index + 1
    end
end

-- Keep both banks independent when a truck's locker layout changes. Reserve
-- surviving slots first, then use holes on the same side. The existing load
-- resolver places genuine overflow beside the vehicle instead of deleting it.
local function resizeLockers(pending, savedWidth, count)
    local width = count / 2
    if savedWidth == width then return end
    local used, overflow = {}, count
    for _, entry in ipairs(pending) do
        local right = entry.slot > savedWidth
        local position = entry.slot - (right and savedWidth or 0)
        if position <= width then
            entry.slot = position + (right and width or 0)
            used[entry.slot] = true
        else
            entry.slot = nil
            entry.first = right and width + 1 or 1
        end
    end
    for _, entry in ipairs(pending) do
        if entry.slot == nil then
            for slot = entry.first, entry.first + width - 1 do
                if not used[slot] then
                    entry.slot, used[slot] = slot, true
                    break
                end
            end
            if entry.slot == nil then
                overflow = overflow + 1
                entry.slot = overflow
            end
            entry.first = nil
        end
    end
end

local function setPending(state, entries)
    if state.pending ~= nil then
        for _, entry in ipairs(state.pending) do
            local count = pendingClaims[entry.uniqueId] - 1
            pendingClaims[entry.uniqueId] = count > 0 and count or nil
        end
    end
    state.pending = entries
    if entries ~= nil then
        for _, entry in ipairs(entries) do
            pendingClaims[entry.uniqueId] = (pendingClaims[entry.uniqueId] or 0) + 1
        end
    end
end

function M.isPendingItem(item)
    return item.uniqueId ~= nil and pendingClaims[tostring(item.uniqueId)] ~= nil
end

function M.loadState(vehicle, xmlFile, key, savedWidth)
    if g_server == nil or xmlFile == nil then return end
    local pending = {}
    local index = 0
    while true do
        local itemKey = key .. string.format(SAVE_ITEM_KEY, index)
        if not xmlFile:hasProperty(itemKey) then break end
        local slot = xmlFile:getValue(itemKey .. "#slot")
        local uniqueId = xmlFile:getValue(itemKey .. "#uniqueId")
        if slot ~= nil and slot >= 1 and slot <= M.MAX_STORED_SLOTS and uniqueId ~= nil and uniqueId ~= "" then
            table.insert(pending, { slot = slot, uniqueId = uniqueId })
        end
        index = index + 1
    end
    if #pending > 0 then
        if savedWidth ~= nil then resizeLockers(pending, savedWidth, M.getSlotCount(vehicle)) end
        local state = getServerState(vehicle, true)
        setPending(state, pending)
        state.pendingMs = 0
    end
end

--- Vehicle removed (sold, reset, mission end): its items go beside it on the
--- next frame unless another tool box (a reset copy) claims them first.
function M.onVehicleDelete(vehicle)
    local state = serverStates[vehicle]
    serverStates[vehicle] = nil
    if g_server == nil and g_client ~= nil and vehicle ~= nil then
        clientStates[NetworkUtil.getObjectId(vehicle) or -1] = nil
    end
    if state == nil then return end
    setPending(state, nil)
    local count = 0
    for slot in pairs(state.slots) do count = math.max(count, slot) end
    for slot, item in pairs(state.slots) do
        storedBy[item] = nil
        if not item.isDeleted then
            local ok, x, y, z, rotY = pcall(getFallbackPose, vehicle, slot, count)
            table.insert(orphans, { item = item, x = ok and x or nil, y = y, z = z, rotY = rotY, delayMs = 500 })
        end
    end
end

-- ==========================================================
--                           UPDATE
-- ==========================================================

local function resolvePending(dt)
    local byUniqueId
    for vehicle, state in pairs(serverStates) do
        if state.pending ~= nil then
            if vehicle.isDeleted then
                setPending(state, nil)
            else
                if byUniqueId == nil then
                    byUniqueId = {}
                    local vehicleSystem = g_currentMission ~= nil and g_currentMission.vehicleSystem or nil
                    for _, object in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
                        if object.uniqueId ~= nil and not object.isDeleted then
                            byUniqueId[tostring(object.uniqueId)] = object
                        end
                    end
                end
                state.pendingMs = state.pendingMs + dt
                local remaining = {}
                local changed = false
                local count = M.getSlotCount(vehicle)
                local isLockerStorage = isLocker(vehicle)
                for _, entry in ipairs(state.pending) do
                    local item = byUniqueId[entry.uniqueId]
                    if item ~= nil and storedBy[item] == nil and state.slots[entry.slot] == nil
                        and (not hasPumpSockets(vehicle) or (ADS_BarrelPallet.isDrumPresent(vehicle, entry.slot)
                            and item:getOwnerFarmId() == vehicle:getOwnerFarmId()))
                        and M.getItemKind(item, vehicle) ~= nil
                        and (ADS_Canisters.isStored(item) or not ADS_Canisters.isParked(item)) then
                        for i = #orphans, 1, -1 do
                            if orphans[i].item == item then table.remove(orphans, i) end
                        end
                        if not ADS_Canisters.isStored(item) then
                            ADS_Canisters.parkStoredServer(item)
                        end
                        if isLockerStorage and entry.slot > count then
                            -- Center the overflow beside the truck, even for old IDs 25-32.
                            local x, y, z, rotY
                            if count > M.MAX_SLOTS then
                                x, y, z, rotY = getFallbackPose(vehicle, entry.slot - count, M.MAX_STORED_SLOTS - count)
                            else
                                x, y, z, rotY = getFallbackPose(vehicle, entry.slot, M.MAX_SLOTS)
                            end
                            ADS_Canisters.unparkStoredServer(item, x, y, z, rotY)
                        else
                            setSlot(vehicle, entry.slot, item)
                            placeAtFallback(vehicle, item, entry.slot, count)
                            changed = true
                        end
                    elseif (item == nil or storedBy[item] ~= nil) and state.pendingMs < config().RESOLVE_TIMEOUT_MS then
                        -- Not loaded yet, or still held by the vehicle this one replaces (reset).
                        table.insert(remaining, entry)
                    else
                        Logging.warning("[ADS] Tool box of %s: saved item %s is missing or unusable",
                            vehicle:getFullName(), entry.uniqueId)
                    end
                end
                if #remaining < #state.pending then
                    setPending(state, #remaining > 0 and remaining or nil)
                end
                if changed then broadcastState(vehicle) end
            end
        end
    end
end

local function updateOrphans(dt)
    for i = #orphans, 1, -1 do
        local orphan = orphans[i]
        orphan.delayMs = orphan.delayMs - dt
        if orphan.item.isDeleted or storedBy[orphan.item] ~= nil or not ADS_Canisters.isStored(orphan.item) then
            table.remove(orphans, i)
        elseif orphan.delayMs <= 0 then
            table.remove(orphans, i)
            ADS_Canisters.unparkStoredServer(orphan.item, orphan.x, orphan.y, orphan.z, orphan.rotY)
        end
    end
end

local function updateFallbacks(dt)
    fallbackElapsed = fallbackElapsed + dt
    if fallbackElapsed < config().FALLBACK_SYNC_MS then return end
    fallbackElapsed = 0
    local moveSq = config().FALLBACK_MOVE_DISTANCE ^ 2
    for vehicle, state in pairs(serverStates) do
        if not vehicle.isDeleted and vehicle.rootNode ~= nil then
            local changed = false
            for slot, item in pairs(state.slots) do
                if item.isDeleted or not ADS_Canisters.isStored(item) then
                    -- Deleted or consumed elsewhere (sold from a list, destroyed).
                    state.slots[slot] = nil
                    storedBy[item] = nil
                    changed = true
                end
            end
            local x, _, z = getWorldTranslation(vehicle.rootNode)
            if next(state.slots) ~= nil and (state.fallbackX == nil
                or (x - state.fallbackX) ^ 2 + (z - state.fallbackZ) ^ 2 > moveSq) then
                state.fallbackX, state.fallbackZ = x, z
                local count = M.getSlotCount(vehicle)
                for slot, item in pairs(state.slots) do
                    placeAtFallback(vehicle, item, slot, count)
                end
            end
            if changed then broadcastState(vehicle) end
        end
    end
end

--- Clients hide the items listed in tool boxes (joining players included).
local function updateClient(dt)
    clientElapsed = clientElapsed + dt
    if clientElapsed < 250 then return end
    clientElapsed = 0
    for _, state in pairs(clientStates) do
        for _, id in pairs(state.ids) do
            if id ~= 0 then
                local item = NetworkUtil.getObject(id)
                -- A joining client can resolve the object before its components load.
                if item ~= nil and not item.isDeleted and item.components ~= nil then
                    if not ADS_Canisters.isParked(item) then
                        ADS_Canisters.parkFromClientSnapshot(item)
                    else
                        -- The game can show a stored item again; keep it parked.
                        ADS_Canisters.enforceParkedLocal(item)
                    end
                end
            end
        end
    end
end

-- Cases show their foam pockets, carts and service trucks their stocked shelves.
-- Reuse the host's slots or the remote client's IDs without building a new
-- slot table for each shelf refresh.
local function updateStoredVisuals(vehicle, state)
    if vehicle == nil or vehicle.isDeleted then return end
    if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.updateServiceBodyShelf ~= nil
        and ADS_FieldServiceSkid.isServiceBody(vehicle) then
        ADS_FieldServiceSkid.updateServiceBodyShelf(vehicle, state.slots, state.ids)
        return
    end
    if vehicle.adsUpdateDailyShelves ~= nil then
        vehicle:adsUpdateDailyShelves(state.slots, state.ids)
        return
    end
    if hasPumpSockets(vehicle) then
        ADS_BarrelPallet.updatePumpVisuals(vehicle)
        return
    end
    if isCase(vehicle) then
        ADS_ToolCase.updateToolVisuals(vehicle)
    elseif ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isCart(vehicle) then
        ADS_FieldServiceSkid.updateCartVisuals(vehicle)
    end
end

local caseVisualElapsed = 0
local function updateCaseVisuals(dt)
    caseVisualElapsed = caseVisualElapsed + dt
    if ADS_ToolCase == nil or caseVisualElapsed < 250 then return end
    caseVisualElapsed = 0
    if g_server ~= nil then
        for vehicle, state in pairs(serverStates) do updateStoredVisuals(vehicle, state) end
    else
        for vehicleId, state in pairs(clientStates) do updateStoredVisuals(NetworkUtil.getObject(vehicleId), state) end
    end
end

function M.update(dt)
    if g_server ~= nil then
        resolvePending(dt)
        updateOrphans(dt)
        updateFallbacks(dt)
    elseif g_client ~= nil then
        updateClient(dt)
    end
    if g_client ~= nil then
        updateCaseVisuals(dt)
    end
end

function M.reset()
    serverStates, clientStates, orphans = {}, {}, {}
    iconExists = {}
    pendingClaims = {}
    storedBy = setmetatable({}, { __mode = "k" })
    fallbackElapsed, clientElapsed = 0, 0
end

-- ==========================================================
--                       NETWORK STATE
-- ==========================================================

--- Server: slot ids of a vehicle for the STATE event.
function M.getNetworkState(vehicle)
    local count = M.getSlotCount(vehicle)
    local ids = {}
    local state = serverStates[vehicle]
    for slot = 1, count do
        local item = state ~= nil and state.slots[slot] or nil
        ids[slot] = item ~= nil and not item.isDeleted and NetworkUtil.getObjectId(item) or 0
    end
    return count, ids
end

--- Server: vehicles whose tool box holds something, for a joining client.
function M.getStoredVehicles()
    local list = {}
    for vehicle, state in pairs(serverStates) do
        if not vehicle.isDeleted and next(state.slots) ~= nil then
            table.insert(list, vehicle)
        end
    end
    return list
end

function M.synchronize(connection)
    local vehicles = M.getStoredVehicles()
    if #vehicles > 0 then
        ADS_VehicleToolBoxEvent.sendStates(connection, vehicles)
    end
end

--- Client: slot ids received from the server.
function M.applyNetworkState(vehicleId, count, ids)
    if vehicleId == nil then return end
    clientStates[vehicleId] = { count = count, ids = ids }
    clientElapsed = math.huge
end

-- ==========================================================
--                         DIAGNOSTICS
-- ==========================================================

--- Server: put every stored item beside the vehicle (console recovery).
function M.dropAllServer(vehicle)
    local state = g_server ~= nil and serverStates[vehicle] or nil
    if state == nil then return 0 end
    local count, dropped = M.getSlotCount(vehicle), 0
    for slot, item in pairs(state.slots) do
        setSlot(vehicle, slot, nil)
        if not item.isDeleted then
            local x, y, z, rotY = getFallbackPose(vehicle, slot, count)
            if ADS_Canisters.unparkStoredServer(item, x, y, z, rotY) then dropped = dropped + 1 end
        end
    end
    broadcastState(vehicle)
    return dropped
end

function M.getDebugLines(vehicle)
    local lines = {}
    local items, count = M.getSlots(vehicle)
    table.insert(lines, string.format("Tool box of %s: %d slots (grade %s), eligible %s", vehicle:getFullName(), count,
        tostring(ADS_VehicleProfile.getConsumableGrade(vehicle, "battery")), tostring(M.isEligible(vehicle))))
    for slot = 1, count do
        local item = items[slot]
        if item ~= nil then
            table.insert(lines, string.format("  %2d: %s [%s] uniqueId=%s stored=%s", slot, M.getItemLabel(item),
                tostring(M.getItemKind(item)), tostring(item.uniqueId),
                tostring(g_server ~= nil and ADS_Canisters.isStored(item) or ADS_Canisters.isParked(item))))
        else
            table.insert(lines, string.format("  %2d: -", slot))
        end
    end
    local state = serverStates[vehicle]
    if state ~= nil and state.pending ~= nil then
        for _, entry in ipairs(state.pending) do
            table.insert(lines, string.format("  pending slot %d: %s", entry.slot, entry.uniqueId))
        end
    end
    return lines
end

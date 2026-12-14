-- ==========================================================
--                    TRI-WALL PARTS PALLET
-- ==========================================================
-- A carton on a block pallet that keeps small service items in two
-- separate compartments, one on each side (ADS_VehicleToolBox slots, shown
-- with the tool case wheel at the marker on the player's side, the same way
-- as the field service station locker). Compartment 1 holds slots
-- 1..SLOTS_PER_SIDE, compartment 2 the next SLOTS_PER_SIDE slots; the wheel
-- and the requests use the compartment the player stands at
-- (getCompartment). Access: within LOCKER_REACH of that side's marker, on
-- foot, while the pallet stands still; it follows the pallet, including on
-- a trailer under tension belts. Stored items are put beside the pallet
-- when it is sold or removed.
-- Loading zone on top (server, triWallLoadTrigger box): a compatible item
-- let go of there is stored, after LOAD_TRIGGER_DELAY_MS, in the first free slot of either
-- compartment (ADS_VehicleToolBox.storeDroppedServer). An item that does not
-- fit, or finds the pallet full, stays where it was dropped.
-- Auto loading can be turned off for everyone (admin setting
-- TRIWALL_PALLET.AUTO_LOAD_ENABLED).
-- Supply: work orders on a vehicle within SUPPLY_RADIUS count the parts and
-- materials in both compartments as at hand (ADS_PlayerWorkshop.scanParts);
-- the server takes one out and puts it down beside the vehicle when the
-- order reserves or uses it (pullToVehicleServer).

ADS_TriWallPallet = ADS_TriWallPallet or {}
local M = ADS_TriWallPallet
-- g_currentModName is only set while the mod's files load, not in later callbacks.
local MOD_NAME = g_currentModName
local MOD_DIRECTORY = g_currentModDirectory
local PALLET_XML = "objects/triWallPallet/triWallPallet.xml"
local SPEC = "spec_" .. MOD_NAME .. ".adsTriWallPallet"
-- Marker nodes of the compartments; the player stands on the outward side
-- (sign of the marker's local x).
local COMPARTMENT_SIDES = {
    {node = "triWallCompartment1", outward = 1},
    {node = "triWallCompartment2", outward = -1},
}
-- Loading trigger node on top of the carton.
local LOAD_TRIGGER_NODE = "triWallLoadTrigger"
local pallets = {}
-- Server: pallets that watch their loading zone.
local loaders = {}

-- Store button of the tool case wheel at a compartment ("... (%d/%d)").
M.STORE_TEXT_KEY = "ads_triwall_pallet_store"
-- Parts boxes of every size fit (tool boxes, cases and the station locker
-- take small ones only).
M.ACCEPTS_ALL_PART_SIZES = true
-- Parts only: canisters, parts boxes, filters and batteries; no tools,
-- grease guns or cartridges (everything inside can be sold with G).
M.PARTS_ONLY = true

local function config()
    return ADS_Config.TRIWALL_PALLET
end

function M.isPallet(pallet)
    return pallet ~= nil and pallet[SPEC] ~= nil and not pallet.isDeleted and not pallet.isDeleting
end

-- ==========================================================
--                     AUTO LOADING SETTINGS
-- ==========================================================

--- Admin setting: auto loading for all players.
function M.isAutoLoadEnabled()
    return config().AUTO_LOAD_ENABLED ~= false
end

-- ==========================================================
--                       COMPARTMENTS
-- ==========================================================

local function canUse(pallet, player, index, tolerance)
    local side = pallet[SPEC].sides[index]
    if side == nil or side.node == nil or player == nil or player.rootNode == nil
        or player:getIsInVehicle() then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(side.node, x, y, z)
    local reach = config().LOCKER_REACH + (tolerance or 0)
    return dx * side.outward > 0 and dx * dx + dy * dy + dz * dz <= reach * reach
        and math.abs(pallet:getLastSpeed()) <= config().LOCKER_MAX_SPEED_KMH
        and g_currentMission.accessHandler:canPlayerAccess(pallet, player)
end

--- Index of the compartment the player can open, or nil.
local function getSideIndex(pallet, player, tolerance)
    if not M.isPallet(pallet) then return nil end
    for index in ipairs(pallet[SPEC].sides) do
        if canUse(pallet, player, index, tolerance) then return index end
    end
end

function M.getSlotsPerSide()
    return math.min(config().SLOTS_PER_SIDE, ADS_VehicleToolBox.MAX_SLOTS)
end

--- All slots of the pallet, over both compartments.
function M.getStorageSlotCount(pallet)
    local sides = M.isPallet(pallet) and #pallet[SPEC].sides or #COMPARTMENT_SIDES
    return M.getSlotsPerSide() * math.max(sides, 1)
end

--- First slot and slot count of the compartment on the player's side, or nil.
function M.getCompartment(pallet, player, tolerance)
    local index = getSideIndex(pallet, player, tolerance)
    if index == nil then return nil end
    local count = M.getSlotsPerSide()
    return (index - 1) * count + 1, count
end

--- ADS_VehicleToolBox access rule: nil when allowed, otherwise a FEEDBACK code.
function M.getStorageBlock(pallet, player, tolerance)
    if getSideIndex(pallet, player, tolerance) == nil then
        return ADS_VehicleToolBox.FEEDBACK.UNAVAILABLE
    end
    return nil
end

--- Node of the wheel marker on the player's side.
function M.getStorageMarker(pallet, player)
    local index = getSideIndex(pallet, player)
    return index ~= nil and pallet[SPEC].sides[index].node or nil
end

--- A pallet whose compartment the player can open, found by distance: the
--- wheel does not depend on the player's targeter hitting the pallet.
function M.getNearStorage(player)
    for pallet in pairs(pallets) do
        if getSideIndex(pallet, player) ~= nil then return pallet end
    end
end

-- Show one marker, using the accessible side first and the nearer side
-- while the player is still approaching.
function M.getStorageDisplayMarker(pallet, player)
    if not M.isPallet(pallet) or player == nil or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle()
        or math.abs(pallet:getLastSpeed()) > config().LOCKER_MAX_SPEED_KMH
        or not g_currentMission.accessHandler:canPlayerAccess(pallet, player) then
        return nil
    end
    local marker = M.getStorageMarker(pallet, player)
    if marker ~= nil then return marker end
    local px, py, pz = getWorldTranslation(player.rootNode)
    local closest
    for _, side in ipairs(pallet[SPEC].sides) do
        if side.node ~= nil then
            local x, y, z = getWorldTranslation(side.node)
            local distance = MathUtil.vector3Length(px - x, py - y, pz - z)
            if closest == nil or distance < closest then
                marker, closest = side.node, distance
            end
        end
    end
    return marker
end

-- ==========================================================
--                         SUPPLY
-- ==========================================================

--- The pallet keeping a stored item when it stands within SUPPLY_RADIUS of
--- the vehicle body, otherwise nil (both sides).
function M.getSupplyPallet(item, vehicle)
    if item == nil or vehicle == nil or vehicle.isDeleted or ADS_VehicleToolBox == nil then return nil end
    local pallet = ADS_VehicleToolBox.getStoredContainer(item)
    if not M.isPallet(pallet) or pallet.rootNode == nil or pallet.rootNode == 0 then return nil end
    local x, y, z = getWorldTranslation(pallet.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z)
    if distance ~= nil and distance <= config().SUPPLY_RADIUS then return pallet end
    return nil
end

-- Spread items taken out for the same vehicle along its side.
local pullCount = 0

--- Server: take a stored item out of a supplying pallet and put it down
--- beside the vehicle. Returns true when it was taken out.
function M.pullToVehicleServer(item, vehicle)
    if g_server == nil or M.getSupplyPallet(item, vehicle) == nil then return false end
    local offset = (pullCount % 5 - 2) * 0.45
    pullCount = pullCount + 1
    local x, y, z = ADS_Utils.getDropPositionBesideVehicle(vehicle, offset)
    local _, rotY = getWorldRotation(vehicle.rootNode)
    return ADS_VehicleToolBox.removeStoredItemServer(item, false, {x, y, z, rotY or 0}) == true
end

-- ==========================================================
--                     ORDER DELIVERY
-- ==========================================================
-- A parts order picked up at the shop packaged (ADS_PartsShop.DELIVERY
-- .PACKAGED, PACKAGED_FEE per pallet) arrives packed in tri-wall pallets
-- (one per full storage) on the shop delivery places; with those full, each
-- pallet goes to its own spot the caller found at the shop. The parts of a
-- pallet that cannot be made come loose at the shop, and the caller learns
-- how many pallets failed so it can refund their fee.

-- Loose parts around a base point: a grid of LOOSE_COLUMNS columns,
-- LOOSE_SPACING apart, so parts never spawn into each other.
local LOOSE_SPACING = 0.6
local LOOSE_COLUMNS = 4

--- Position of the index-th loose part around base {x, y, z} (nil: nil).
function M.getLoosePartPosition(base, index)
    if base == nil then return nil end
    local column = (index - 1) % LOOSE_COLUMNS
    local row = math.floor((index - 1) / LOOSE_COLUMNS)
    return {base[1] + (column - (LOOSE_COLUMNS - 1) * 0.5) * LOOSE_SPACING, base[2],
        base[3] + row * LOOSE_SPACING}
end

-- One pallet of an order is done: packed or loose. The order reports once
-- every pallet is done.
local function finishDeliveryPallet(order, partCount, packed)
    if packed then
        order.packedUnits = order.packedUnits + partCount
    else
        order.looseUnits = order.looseUnits + partCount
        order.loosePallets = order.loosePallets + 1
    end
    order.pending = order.pending - 1
    if order.pending == 0 and order.onDone ~= nil then
        order.onDone({packedUnits = order.packedUnits, looseUnits = order.looseUnits,
            loosePallets = order.loosePallets})
    end
end

local function deliverLoose(parts, base)
    for index, spawn in ipairs(parts) do
        spawn(M.getLoosePartPosition(base, index), true, nil)
    end
end

local function onDeliveryPalletLoaded(_, vehicles, loadingState, arguments)
    local pallet = vehicles ~= nil and vehicles[1] or nil
    if loadingState ~= VehicleLoadingState.OK or not M.isPallet(pallet) then
        Logging.warning("ADS: Could not load the tri-wall pallet of a parts order, parts delivered loose")
        for _, vehicle in ipairs(vehicles or {}) do
            if not vehicle.isDeleted then vehicle:delete() end
        end
        deliverLoose(arguments.parts, arguments.spot)
        finishDeliveryPallet(arguments.order, #arguments.parts, false)
        return
    end
    M.setDeliveredWithOrder(pallet)
    local x, y, z = getWorldTranslation(pallet.rootNode)
    -- Each part loads above the pallet and goes straight into its slot; one
    -- that cannot be stored falls onto the lid, and the loading zone takes it.
    for slot, spawn in ipairs(arguments.parts) do
        spawn({x, y + 2.5, z}, false, function(item)
            if item ~= nil and not item.isDeleted and M.isPallet(pallet) then
                ADS_VehicleToolBox.storeItemServer(pallet, slot, item)
            end
        end)
    end
    finishDeliveryPallet(arguments.order, #arguments.parts, true)
end

--- Server: deliver the parts of an order packed in tri-wall pallets. parts:
--- a list of spawn(position, atStore, callback(item or nil)) functions, one
--- per part. fallbackSpots: list of {x, y, z} at the shop, one per pallet,
--- used when the shop delivery places are full (a pallet without one comes
--- loose). onDone({packedUnits, looseUnits, loosePallets}) runs once every
--- pallet has loaded or failed. Returns false (nothing done) when there are
--- no parts or the pallets cannot be made; the caller then delivers loose.
function M.deliverPartsServer(farmId, parts, fallbackSpots, onDone)
    if g_server == nil or #parts == 0 or VehicleLoadingData == nil then
        return false
    end
    fallbackSpots = fallbackSpots or {}
    local perPallet = M.getStorageSlotCount(nil)
    local order = {pending = math.ceil(#parts / perPallet), packedUnits = 0, looseUnits = 0,
        loosePallets = 0, onDone = onDone}
    local palletIndex = 0
    for first = 1, #parts, perPallet do
        palletIndex = palletIndex + 1
        local chunk = {}
        for index = first, math.min(first + perPallet - 1, #parts) do
            chunk[#chunk + 1] = parts[index]
        end
        local spot = fallbackSpots[palletIndex]
        local data = VehicleLoadingData.new()
        data:setFilename(Utils.getFilename(PALLET_XML, MOD_DIRECTORY))
        local placed = ADS_Utils.setStoreDeliveryPlace(data)
        if not placed and spot ~= nil then
            data:setPosition(spot[1], spot[2], spot[3])
            placed = true
        end
        if placed then
            data:setPropertyState(VehiclePropertyState.OWNED)
            data:setOwnerFarmId(farmId)
            data:load(onDeliveryPalletLoaded, M, {parts = chunk, spot = spot or fallbackSpots[1], order = order})
        else
            deliverLoose(chunk, nil)
            finishDeliveryPallet(order, #chunk, false)
        end
    end
    return true
end

-- ==========================================================
--                      SPECIALIZATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. MOD_NAME .. ".adsTriWallPallet"
    ADS_VehicleToolBox.registerSavegameSchema(Vehicle.xmlSchemaSavegame, key)
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#deliveredWithOrder",
        "Came with a packaged parts order (sells for the packaging fee)")
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", M.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsInUse", M.getIsInUse)
end

--- An empty pallet sells for its full price; one that came with a packaged
--- parts order sells for the packaging fee paid for it.
function M:getSellPrice(superFunc)
    if self[SPEC] ~= nil and self[SPEC].deliveredWithOrder then
        return tonumber(config().PACKAGED_FEE) or 0
    end
    return self.getPrice ~= nil and self:getPrice() or superFunc(self)
end

--- A pallet holding parts cannot be sold: empty it first (or sell the parts with G).
function M:getIsInUse(superFunc, connection)
    if ADS_VehicleToolBox ~= nil and select(1, ADS_VehicleToolBox.getUsedCount(self)) > 0 then
        return true
    end
    return superFunc(self, connection)
end

--- Server: mark a pallet that came free with a parts order.
function M.setDeliveredWithOrder(pallet)
    if M.isPallet(pallet) then pallet[SPEC].deliveredWithOrder = true end
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onUpdate", "onDelete", "saveToXMLFile",
        "onReadStream", "onWriteStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    spec.sides = {}
    for index, definition in ipairs(COMPARTMENT_SIDES) do
        spec.sides[index] = {
            node = I3DUtil.indexToObject(self.components, definition.node, self.i3dMappings),
            outward = definition.outward,
        }
    end
    pallets[self] = true
    -- The G prompt (sell the parts inside) is found by the pallet scan.
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG and ADS_OilBarrels ~= nil
        and ADS_OilBarrels.register ~= nil then
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
        self[SPEC].handoverRegistered = true
    end

    -- Items lying in the loading zone: {[item] = {looseMs, refused}}. The
    -- zone is the triWallLoadTrigger box; the server looks for items in it
    -- every LOAD_SCAN_INTERVAL_MS (no physics callback: it does not depend
    -- on collision flags of other mods' items), among the items within
    -- LOAD_NEAR_RADIUS, which one shared pass over all vehicles finds about
    -- once a second.
    spec.loading = {}
    spec.loadScanMs = 0
    spec.loadZone = I3DUtil.indexToObject(self.components, LOAD_TRIGGER_NODE, self.i3dMappings)
    if spec.loadZone == 0 then spec.loadZone = nil end
    spec.loadEnabled = self.isServer and spec.loadZone ~= nil
        and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG
    -- Near items (refreshNearItems): only these are checked against the zone.
    spec.nearItems, spec.nearMs = nil, 0
    if spec.loadEnabled then loaders[self] = true end
    if spec.loadZone == nil and self.isServer then
        Logging.warning("ADS: %s has no %s node; drop loading is off.", tostring(self.configFileName), LOAD_TRIGGER_NODE)
    end
end

--- Whether a world point lies in the loading zone on top of the pallet.
local function isInLoadZone(zone, x, y, z)
    local lx, ly, lz = worldToLocal(zone, x, y, z)
    local half, cfg = config().LOAD_ZONE_HALF_SIZE, config()
    return math.abs(lx) <= half and math.abs(lz) <= half
        and ly >= cfg.LOAD_ZONE_MIN_Y and ly <= cfg.LOAD_ZONE_MAX_Y
end

-- Vehicle list and its length at the last near-item pass: a new item (a
-- spawned delivery part, a bought item) starts a new pass at once.
local nearVehicles, nearVehicleCount

local function getMissionVehicles()
    return g_currentMission.vehicleSystem ~= nil and g_currentMission.vehicleSystem.vehicles or {}
end

-- Server: one pass over all vehicles for all loading pallets together. Each
-- pallet keeps the vehicles whose root lies within LOAD_NEAR_RADIUS of its
-- zone (in hands or not: a held item may be let go of on the lid later), and
-- only those are checked every LOAD_SCAN_INTERVAL_MS.
local function refreshNearItems()
    local radius = config().LOAD_NEAR_RADIUS
    local zones = {}
    for pallet in pairs(loaders) do
        local spec = pallet[SPEC]
        if M.isPallet(pallet) then
            local x, y, z = getWorldTranslation(spec.loadZone)
            spec.nearItems, spec.nearMs = {}, 0
            spec.nearX, spec.nearY, spec.nearZ = x, y, z
            zones[#zones + 1] = {pallet = pallet, items = spec.nearItems, x = x, y = y, z = z}
        end
    end
    local vehicles = getMissionVehicles()
    nearVehicles, nearVehicleCount = vehicles, #vehicles
    if #zones == 0 then return end
    for _, item in pairs(vehicles) do
        if not item.isDeleted and item.rootNode ~= nil and item.rootNode ~= 0 then
            local x, y, z = getWorldTranslation(item.rootNode)
            for _, zone in ipairs(zones) do
                if item ~= zone.pallet and math.abs(x - zone.x) <= radius and math.abs(z - zone.z) <= radius
                    and math.abs(y - zone.y) <= radius then
                    zone.items[#zone.items + 1] = item
                end
            end
        end
    end
end

-- Whether the pallet's near items are out of date: none yet, LOAD_NEAR_REFRESH_MS
-- passed, the pallet moved LOAD_NEAR_MOVE_M (on a trailer, forks) or a
-- vehicle was added or removed.
local function needsNearRefresh(spec)
    if spec.nearItems == nil or spec.nearMs >= config().LOAD_NEAR_REFRESH_MS then return true end
    local vehicles = getMissionVehicles()
    if vehicles ~= nearVehicles or #vehicles ~= nearVehicleCount then return true end
    local x, y, z = getWorldTranslation(spec.loadZone)
    local move = config().LOAD_NEAR_MOVE_M
    local dx, dy, dz = x - spec.nearX, y - spec.nearY, z - spec.nearZ
    return dx * dx + dy * dy + dz * dz > move * move
end

-- Server: the loose items whose root lies in the zone now, among the near items.
local function scanLoadZone(pallet)
    local spec = pallet[SPEC]
    local zone = spec.loadZone
    local zx, zy, zz = getWorldTranslation(zone)
    local found = {}
    for _, item in ipairs(spec.nearItems) do
        -- Items in hands or stored anywhere do not count (a release restarts the delay).
        if not item.isDeleted and item.rootNode ~= nil and item.rootNode ~= 0 then
            local x, y, z = getWorldTranslation(item.rootNode)
            if math.abs(x - zx) <= 1.5 and math.abs(z - zz) <= 1.5 and math.abs(y - zy) <= 1.5
                and isInLoadZone(zone, x, y, z) and ADS_VehicleToolBox.isLooseItem(item) then
                found[item] = true
            end
        end
    end
    return found
end

-- Store items that have rested in the zone, out of anyone's hands.
local function updateLoading(pallet, dt)
    local spec = pallet[SPEC]
    if not spec.loadEnabled then return end
    -- Stay active: the zone is checked even while the pallet itself rests.
    pallet:raiseActive()
    if not M.isAutoLoadEnabled() then
        -- Off for everyone (admin setting): no scans; start fresh when it is on again.
        if next(spec.loading) ~= nil then spec.loading = {} end
        spec.loadScanMs, spec.nearItems = 0, nil
        return
    end
    spec.loadScanMs = spec.loadScanMs + dt
    spec.nearMs = spec.nearMs + dt
    local interval = config().LOAD_SCAN_INTERVAL_MS
    if spec.loadScanMs < interval then return end
    local elapsed = spec.loadScanMs
    spec.loadScanMs = 0

    if needsNearRefresh(spec) then refreshNearItems() end
    local loading = spec.loading
    local inZone = scanLoadZone(pallet)
    for item in pairs(loading) do
        if not inZone[item] then loading[item] = nil end
    end
    local delay = config().LOAD_TRIGGER_DELAY_MS
    for item in pairs(inZone) do
        local entry = loading[item]
        if entry == nil then
            loading[item] = {looseMs = 0}
        else
            entry.looseMs = entry.looseMs + elapsed
            if entry.looseMs >= delay then
                local stored, reason = ADS_VehicleToolBox.storeDroppedServer(pallet, item)
                if stored then
                    loading[item] = nil
                else
                    -- Not compatible or full: try again after another delay
                    -- (a slot may free up, a reserved box may be released).
                    entry.looseMs = 0
                    if entry.refused ~= reason then
                        entry.refused = reason
                        Logging.info("ADS: tri-wall pallet did not load %s (feedback %s)",
                            tostring(item.configFileName), tostring(reason))
                    end
                end
            end
        end
    end
end

function M:onPostLoad(savegame)
    if savegame ~= nil and self.isServer and not savegame.resetVehicles then
        local key = savegame.key .. "." .. MOD_NAME .. ".adsTriWallPallet"
        ADS_VehicleToolBox.loadState(self, savegame.xmlFile, key)
        self[SPEC].deliveredWithOrder = savegame.xmlFile:getValue(key .. "#deliveredWithOrder", false)
    end
end

function M:onUpdate(dt)
    if self.isServer then updateLoading(self, dt) end
    if not self.isClient then return end
    -- Finish smoothing the client's speed after the final position interpolation.
    -- Otherwise a stationary pallet can keep a speed that blocks the compartments.
    if not self.isServer and self.synchronizePosition and self.networkTimeInterpolator ~= nil
        and math.abs(self:getLastSpeed()) > config().LOCKER_MAX_SPEED_KMH
        and not self.networkTimeInterpolator:isInterpolating() then
        self:raiseActive()
    end
end

function M:onDelete()
    pallets[self] = nil
    loaders[self] = nil
    if self[SPEC] ~= nil and self[SPEC].handoverRegistered and ADS_OilBarrels ~= nil then
        ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
    end

    -- Stored items are put beside the pallet (sold, reset or removed).
    if ADS_VehicleToolBox ~= nil then ADS_VehicleToolBox.onVehicleDelete(self) end
end

-- Clients show the same sell price as the server.
function M:onWriteStream(streamId)
    streamWriteBool(streamId, self[SPEC].deliveredWithOrder == true)
end

function M:onReadStream(streamId)
    self[SPEC].deliveredWithOrder = streamReadBool(streamId)
end

function M:saveToXMLFile(xml, key)
    ADS_VehicleToolBox.saveState(self, xml, key)
    if self[SPEC].deliveredWithOrder then xml:setValue(key .. "#deliveredWithOrder", true) end
end

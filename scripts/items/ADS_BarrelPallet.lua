-- ==========================================================
--  ADS_BarrelPallet: pallet with 200 l drums: one euro pallet
--  (<fluid>Small.xml, 1-2 drums) or a double pallet (<fluid>.xml, 1-4 drums).
--  Both are spawned by the shop entry buy_<fluid>.xml.
--
--  * Every drum place has its own native 200 l fill unit (independentDrums),
--    so one pallet can hold different fluids, opened and empty drums at once.
--    Litres and fluid belong to the fill unit; spec.drums[i] keeps the rest:
--    present (a drum stands there), taped (handwritten contents label), origin
--    (fill type of the factory paint and label), paint (color of a purchased
--    empty drum, nil for a factory drum) and cost (server, unspent purchase
--    cost of this drum, summed up in ADS_ServiceMaterial).
--  * Number of bought drums = "multipleItemPurchaseAmount" configuration. The
--    other places are vacant and take drums from the trolley or the hands.
--  * An emptied drum stays in place with EMPTY on masking tape and accepts any
--    ADS fluid; the tape then names the contents. Tape stays after a refill,
--    as on canisters. A vacant place loses its collider, belt hull and socket.
--  * The purchased empty drums (wasteDrums.xml, paintedDrums) come without
--    factory label in the pallet's configured paint. The paint moves with the
--    drum to other pallets and the trolley, and only painted drums accept used
--    fluids. Hand carrying respects USED_FLUIDS.MAX_CARRY_MASS_KG for a whole
--    pallet with such drums, including the fluid; other pallets are unaffected.
--  * A drum without a pump and up to HAND_TOOLS.DRUM_HAND.MAX_MASS_KG with its
--    fluid can be taken off in the hands. It is then a looseDrum.xml (looseDrum): the same specialization with one place and no
--    pallet, gripped through ADS_Canisters. It stands on the ground or goes on a
--    vacant place, and disappears as a vehicle when the drum leaves it.
--  * Drums are taken off / put on by ADS_OilBarrels (ADS_OilDispenser.lua). A
--    pallet without drums stays in the world and can be removed by the player.
--  * Each drum has one LP-200 socket. The real pump stays parked
--    in the corresponding tool box slot while its painted visual follows the bung.
--    Removal requests identify the pump as well as the drum.
--  * Older saves kept the litres of all drums in fill unit 1, optionally with
--    a split per place (.drum(i)#liters). finishDrumLoad moves them into the
--    drums' own units; fill unit 1 is widened until then.
--  * The base uses the vanilla euro pallet visual(s), floor collisions and
--    fork trigger. Tension belts use separate CPU meshes for occupied drums.
--  * The used fluids pallets (usedOil.xml, usedCoolant.xml, ADS_UsedFluids)
--    keep one shared fill unit: they start empty, show another drum per 200 l,
--    accept only their waste fill type and name themselves through infoTitleKey.
-- ==========================================================

ADS_BarrelPallet = {}

local SPEC = "spec_" .. g_currentModName .. ".adsBarrelPallet"
local SAVE_KEY = "." .. g_currentModName .. ".adsBarrelPallet"
local PUMP_MODEL = g_currentModDirectory .. "objects/drumPump/drumPump.i3d"
local EPSILON = 0.000001
-- Saved floats are rounded; smaller differences are not another amount.
local LOAD_ROUNDING_LITERS = 0.0001
-- A drum with no more than this is empty, like a canister.
ADS_BarrelPallet.EMPTY_LITERS = 0.01
local EMPTY_LITERS = ADS_BarrelPallet.EMPTY_LITERS
local WASTE_DRUM_PAINT = "waste_paint"
local LOOSE_DRUM_FILENAME = g_currentModDirectory .. "objects/oilBarrel/looseDrum.xml"
ADS_BarrelPallet.HAND_TOOL_FILENAME = g_currentModDirectory .. "objects/oilBarrel/drumHand.xml"

-- Paints of the purchased drums: the baseColor saveIds of wasteDrums.xml with
-- their colors. The position is saved as the id and sent over the network, so
-- new paints are only appended.
ADS_BarrelPallet.PAINTS = {
    {id = "GRAPHITE", color = {0.0725, 0.0886, 0.1128}},
    {id = "NAVY", color = {0.017, 0.043, 0.119}},
    {id = "OLIVE", color = {0.073, 0.084, 0.030}},
    {id = "SLATE_BLUE", color = {0.070, 0.135, 0.200}},
    {id = "OXBLOOD", color = {0.178, 0.059, 0.061}},
    {id = "WARM_SAND", color = {0.290, 0.236, 0.172}},
    {id = "BLACK", color = {0.024, 0.027, 0.032}},
    {id = "SILVER", color = {0.360, 0.390, 0.420}},
    {id = "PETROL", color = {0.026, 0.165, 0.157}},
    {id = "MOSS", color = {0.123, 0.178, 0.101}},
    {id = "COPPER", color = {0.315, 0.137, 0.084}},
    {id = "PLUM", color = {0.168, 0.098, 0.172}},
    {id = "OCHRE", color = {0.360, 0.237, 0.066}},
    {id = "IVORY", color = {0.590, 0.553, 0.470}}
}
local DEFAULT_PAINT = 1
local PAINT_NUM_BITS = 5

function ADS_BarrelPallet.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function ADS_BarrelPallet.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_BarrelPallet")
    schema:register(XMLValueType.FLOAT, "vehicle.adsBarrelPallet#litersPerBarrel", "Litres per drum", 200)
    schema:register(XMLValueType.STRING, "vehicle.adsBarrelPallet#infoTitleKey", "l10n key of the info box title while drums are on the pallet")
    schema:register(XMLValueType.BOOL, "vehicle.adsBarrelPallet#independentDrums", "One fill unit per drum place", false)
    schema:register(XMLValueType.BOOL, "vehicle.adsBarrelPallet#paintedDrums", "Purchased empty drums in the configured paint", false)
    schema:register(XMLValueType.BOOL, "vehicle.adsBarrelPallet#looseDrum", "A single drum without a pallet", false)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#node", "Drum visual root")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#labels", "Parent of the drum label shapes")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#collision", "Drum collider")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsBarrelPallet.barrel(?)#tensionBeltNode", "CPU mesh for drum tension belts")
    schema:setXMLSpecializationType()
    Vehicle.xmlSchemaSavegame:register(XMLValueType.FLOAT,
        "vehicles.vehicle(?)" .. SAVE_KEY .. ".drum(?)#liters", "Fluid left in this drum")
    for _, entry in ipairs({{"BOOL", "present", "A drum stands on this place"}, {"BOOL", "taped", "Drum has a handwritten contents label"},
        {"STRING", "fillType", "Fluid in this drum"}, {"STRING", "origin", "Fluid of the factory label"},
        {"STRING", "paint", "Paint of a purchased drum"},
        {"FLOAT", "cost", "Unallocated purchase cost of this drum"}}) do
        Vehicle.xmlSchemaSavegame:register(XMLValueType[entry[1]],
            "vehicles.vehicle(?)" .. SAVE_KEY .. ".drum(?)#" .. entry[2], entry[3])
    end
    ADS_VehicleToolBox.registerSavegameSchema(Vehicle.xmlSchemaSavegame, "vehicles.vehicle(?)" .. SAVE_KEY)
end

function ADS_BarrelPallet.registerEventListeners(vehicleType)
    for _, event in ipairs({"onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, ADS_BarrelPallet)
    end
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "saveToXMLFile", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_BarrelPallet)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", ADS_BarrelPallet)
end

function ADS_BarrelPallet.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsInUse", ADS_BarrelPallet.getIsInUse)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", ADS_BarrelPallet.getMeshNodes)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", ADS_BarrelPallet.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeSold", ADS_BarrelPallet.getCanBeSold)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSellPrice", ADS_BarrelPallet.getSellPrice)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getFillUnitCapacity", ADS_BarrelPallet.getFillUnitCapacity)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getFillUnitSupportsFillType", ADS_BarrelPallet.getFillUnitSupportsFillType)
end

--- The shop (MultipleItemPurchase) asks its preview cargo for the capacity of
--- fill unit 1 only. The shop preview of a fresh pallet reports all bought
--- drums there; placed pallets keep the drum's own capacity.
function ADS_BarrelPallet.getFillUnitCapacity(self, superFunc, fillUnitIndex)
    local spec = self[SPEC]
    if fillUnitIndex == 1 and spec ~= nil and spec.isPurchased and spec.count ~= nil
        and self.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.count * spec.litersPerBarrel
    end
    return superFunc(self, fillUnitIndex)
end

local function isUsedFluid(fillType)
    return fillType ~= nil and (fillType == g_fillTypeManager:getFillTypeIndexByName("ADS_USED_OIL")
        or fillType == g_fillTypeManager:getFillTypeIndexByName("ADS_USED_COOLANT"))
end

-- A factory drum is for fresh fluid only, however empty it is.
local function isFreshOnlyDrum(drum)
    return drum ~= nil and drum.present and drum.paint == nil
end

--- Used fluids go into the purchased painted drums only; every place can hold one.
--- The server decides: on a joining client the litres arrive before the drum state.
function ADS_BarrelPallet.getFillUnitSupportsFillType(self, superFunc, fillUnitIndex, fillType)
    local spec = self[SPEC]
    local drum = spec ~= nil and spec.drums ~= nil and spec.drums[fillUnitIndex] or nil
    if self.isServer and isFreshOnlyDrum(drum) and isUsedFluid(fillType) then return false end
    return superFunc(self, fillUnitIndex, fillType)
end

--- Client and server: the drum on this place refuses this used fluid. The client asks here
--- before it offers a pour, the fill unit above must keep accepting the synced litres.
function ADS_BarrelPallet.refusesUsedFluid(vehicle, index, fillType)
    local spec = vehicle[SPEC]
    return spec ~= nil and spec.drums ~= nil and isFreshOnlyDrum(spec.drums[index]) and isUsedFluid(fillType)
end

--- Client and server: a unit that takes whole drums also takes the used fluids in them.
function ADS_BarrelPallet.allowUsedFluids(fillUnit)
    if fillUnit == nil or fillUnit.supportedFillTypes == nil then return end
    for _, name in ipairs({"ADS_USED_OIL", "ADS_USED_COOLANT"}) do
        local fillType = g_fillTypeManager:getFillTypeIndexByName(name)
        if fillType ~= nil then fillUnit.supportedFillTypes[fillType] = true end
    end
end

local function hasMountedPump(vehicle)
    local sockets = ADS_BarrelPallet.getPumpSockets(vehicle)
    if sockets == nil then return false end
    for index = 1, #sockets do
        if ADS_VehicleToolBox.isSlotOccupied(vehicle, index) then return true end
    end
    return false
end

--- Keep vanilla access checks and apply the waste pallet's lower lifting limit.
function ADS_BarrelPallet.getCanBePickedUp(self, superFunc, byPlayer)
    if not superFunc(self, byPlayer) or hasMountedPump(self) then
        return false
    end
    -- One limit for a single drum, however the player lifts it.
    if self[SPEC].isLoose then return ADS_BarrelPallet.isCarryable(self) end
    if ADS_UsedFluids.isPallet(self) then
        return self:getTotalMass() <= ADS_Config.USED_FLUIDS.MAX_CARRY_MASS_KG / 1000
    end
    return true
end

-- Object storage and ADS inventory respect the same use lock as the shop.
function ADS_BarrelPallet.getIsInUse(self, superFunc, connection)
    return hasMountedPump(self) or superFunc(self, connection)
end

function ADS_BarrelPallet.getCanBeSold(self, superFunc)
    if hasMountedPump(self) then return false end
    -- Only the drums themselves are sold: waste goes through the dealer's
    -- waste rates and fresh fluid is not part of the purchase price.
    local spec = self[SPEC]
    if (spec.paintedDrums or spec.isLoose) and ADS_BarrelPallet.getTotalLiters(self) > 0 then return false end
    for index in ipairs(spec.drums or {}) do
        if isUsedFluid(ADS_BarrelPallet.getDrumFillType(self, index)) then return false end
    end
    return superFunc(self)
end

--- The price of a fresh pallet is its fluid: used up drums have no resale value.
--- Purchased drums keep theirs as long as they stand on their pallet.
function ADS_BarrelPallet.getSellPrice(self, superFunc)
    local spec = self[SPEC]
    if spec.paintedDrums and spec.drums ~= nil and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        local count = 0
        for _, drum in ipairs(spec.drums) do
            if drum.present and drum.paint ~= nil then count = count + 1 end
        end
        return superFunc(self) * math.min(count / math.max(spec.count, 1), 1)
    end
    if spec.isPurchased and spec.drums ~= nil and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG
        and ADS_BarrelPallet.getTotalLiters(self) <= EMPTY_LITERS then return 0 end
    return superFunc(self)
end

-- ==========================================================
--                     PORTABLE DRUM PUMP
-- ==========================================================

function ADS_BarrelPallet.getPumpSockets(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.pumpSockets or nil
end

function ADS_BarrelPallet.hasPump(vehicle, index)
    return ADS_BarrelPallet.getPumpSockets(vehicle) ~= nil and ADS_VehicleToolBox.isSlotOccupied(vehicle, index)
end

local function createSockets(spec)
    spec.pumpSockets = {}
    for index, barrel in ipairs(spec.barrels) do
        -- The large bung is on local -Z in oilBarrelDrum.i3d. Turn only
        -- the round steel shell, keeping the printed label facing out.
        for i = 0, getNumOfChildren(barrel.labels) - 1 do
            local shape = getChildAt(barrel.labels, i)
            if string.sub(getName(shape), 1, 12) == "barrel_drum_" then
                setRotation(shape, 0, math.pi, 0)
            end
        end
        local node = createTransformGroup("adsPumpSocket")
        link(barrel.node, node)
        setTranslation(node, -0.00065, 0.91934, 0.19730)
        -- In-world points of the same place for the trolley and for the hands.
        spec.pumpSockets[index] = {node = node, placeNode = barrel.node, index = index,
            trolleyPoint = {index = index}, handPoint = {index = index}}
    end
end

--- The player on foot stands at this point of the standing vehicle and may use it.
function ADS_BarrelPallet.canReachPoint(vehicle, bx, by, bz, player, tolerance)
    if vehicle.isDeleted or vehicle.isDeleting or vehicle.markedForDeletion or player == nil or player.isDeleted
        or player.rootNode == nil or player:getIsInVehicle() or player.farmId == nil or player.farmId == 0
        or player.farmId ~= vehicle:getOwnerFarmId()
        or vehicle:getLastSpeed() > ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.MAX_SPEED_KMH then return false end
    local x, y, z = localToWorld(player.rootNode, 0, 1, 0)
    local reach = ADS_Config.HAND_TOOLS.GRIP_MARKER_DISTANCE + (tolerance or 0)
    return (x-bx)^2 + (y-by)^2 + (z-bz)^2 <= reach^2
end

--- The player stands at this drum place, occupied or not, and may use it.
function ADS_BarrelPallet.canReachPlace(vehicle, index, player, tolerance)
    local sockets = ADS_BarrelPallet.getPumpSockets(vehicle)
    local socket = sockets ~= nil and sockets[index] or nil
    if socket == nil then return false end
    local x, y, z = getWorldTranslation(socket.node)
    return ADS_BarrelPallet.canReachPoint(vehicle, x, y, z, player, tolerance)
end

function ADS_BarrelPallet.canReachPump(vehicle, index, player, tolerance)
    return ADS_BarrelPallet.isDrumPresent(vehicle, index)
        and ADS_BarrelPallet.canReachPlace(vehicle, index, player, tolerance)
end

function ADS_BarrelPallet.requestPump(vehicle, index, player, mounting)
    local action = mounting and ADS_VehicleToolBox.ACTION_STORE or index
    local pump = not mounting and ADS_VehicleToolBox.getSlotItem(vehicle, index) or nil
    if not mounting and pump == nil then return end
    if g_server ~= nil then
        ADS_VehicleToolBox.requestServer(vehicle, player, action, nil, pump, index)
    else
        ADS_VehicleToolBoxEvent.sendRequest(vehicle, action, pump, index)
    end
end

local function clearVisual(socket)
    socket.paintedItem = nil
    if socket.pumpMotion ~= nil then
        if ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(socket.pumpMotion) end
        socket.pumpMotion = nil
    end
    if socket.visual ~= nil then
        if entityExists(socket.visual) then delete(socket.visual) end
        socket.visual = nil
    end
    if socket.requestId ~= nil then
        g_i3DManager:releaseSharedI3DFile(socket.requestId)
        socket.requestId = nil
    end
end

-- State applied while loading or joining a game is not handling and stays silent.
local HANDLING_SOUND_DELAY_MS = 3000

local function isJustLoaded(vehicle)
    return (g_time or 0) - (vehicle[SPEC].loadedTime or -math.huge) < HANDLING_SOUND_DELAY_MS
end

local function playPumpSound(vehicle, socket, id)
    if ADS_Audio ~= nil and not isJustLoaded(vehicle) then ADS_Audio.playAt(id, socket.node) end
end

local function updatePumpPaint(vehicle, index, socket)
    local item = ADS_VehicleToolBox.getSlotItem(vehicle, index)
    -- On a joining client the occupied slot can arrive before the item.
    if item == nil or item == socket.paintedItem or item.components == nil or item.i3dMappings == nil
        or (item.getIsSynchronized ~= nil and not item:getIsSynchronized()) then return end

    ADS_Canisters.copyToolItemPaint(item, function(mapping)
        if mapping == "pumpBody" then return getChildAt(socket.visual, 0) end
        if mapping == "leverVisual" then return getChildAt(getChildAt(socket.visual, 1), 0) end
    end)
    socket.paintedItem = item
end

function ADS_BarrelPallet.updatePumpVisuals(vehicle)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end
    for index, socket in ipairs(vehicle[SPEC].pumpSockets) do
        local mounted = ADS_BarrelPallet.hasPump(vehicle, index)
        if mounted and socket.visual == nil then
            local scene, id = g_i3DManager:loadSharedI3DFile(PUMP_MODEL, false, false)
            socket.requestId = id
            if scene ~= nil and scene ~= 0 then
                socket.visual = getChildAt(scene, 0)
                link(socket.node, socket.visual)
                delete(scene)
                playPumpSound(vehicle, socket, "world.drum.pumpMount")
            else
                clearVisual(socket)
            end
        elseif not mounted and socket.visual ~= nil then
            clearVisual(socket)
            playPumpSound(vehicle, socket, "world.drum.pumpUnmount")
        end
        if mounted and socket.visual ~= nil then updatePumpPaint(vehicle, index, socket) end
    end
end

-- ==========================================================
--                     DRUMS AND THEIR CONTENTS
-- ==========================================================

--- The drum places of a pallet with one fill unit per drum, or nil.
function ADS_BarrelPallet.getDrums(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    return spec ~= nil and spec.drums or nil
end

function ADS_BarrelPallet.isDrumPresent(vehicle, index)
    local drums = ADS_BarrelPallet.getDrums(vehicle)
    return drums ~= nil and drums[index] ~= nil and drums[index].present == true
end

--- Litres in the drum on this place (0: empty or vacant), nil without such a place.
function ADS_BarrelPallet.getDrumLiters(vehicle, index)
    local drums = ADS_BarrelPallet.getDrums(vehicle)
    if drums == nil or drums[index] == nil then return nil end
    return drums[index].present and vehicle:getFillUnitFillLevel(index) or 0
end

--- Fluid in the drum, or nil for an empty drum and a vacant place.
function ADS_BarrelPallet.getDrumFillType(vehicle, index)
    if (ADS_BarrelPallet.getDrumLiters(vehicle, index) or 0) <= EMPTY_LITERS then return nil end
    return vehicle:getFillUnitFillType(index)
end

function ADS_BarrelPallet.getDrumCapacity(vehicle)
    return vehicle[SPEC].litersPerBarrel
end

--- Litres of this fluid the drum can still take, and whether it holds or is meant for another fluid.
function ADS_BarrelPallet.getDrumRoom(vehicle, index, fillType)
    if not ADS_BarrelPallet.isDrumPresent(vehicle, index) or fillType == nil then return 0, false end
    if ADS_BarrelPallet.refusesUsedFluid(vehicle, index, fillType) then return 0, true end
    if not vehicle:getFillUnitSupportsFillType(index, fillType) then return 0, false end
    local contents = ADS_BarrelPallet.getDrumFillType(vehicle, index)
    if contents ~= nil and contents ~= fillType then return 0, true end
    return math.max(vehicle[SPEC].litersPerBarrel - vehicle:getFillUnitFillLevel(index), 0), false
end

--- Litres in all drums; with a fill type only of that fluid.
function ADS_BarrelPallet.getTotalLiters(vehicle, fillType)
    local total = 0
    for index in ipairs(ADS_BarrelPallet.getDrums(vehicle) or {vehicle}) do
        if fillType == nil or vehicle:getFillUnitFillType(index) == fillType then
            total = total + (vehicle:getFillUnitFillLevel(index) or 0)
        end
    end
    return total
end

--- Fluid shared by all filled drums and the total litres; the third result is
--- true when the drums hold different fluids.
function ADS_BarrelPallet.getContents(vehicle)
    local fillType, isMixed = nil, false
    for index in ipairs(ADS_BarrelPallet.getDrums(vehicle) or {}) do
        local contents = ADS_BarrelPallet.getDrumFillType(vehicle, index)
        if contents ~= nil then
            isMixed = isMixed or (fillType ~= nil and fillType ~= contents)
            fillType = fillType or contents
        end
    end
    return fillType, ADS_BarrelPallet.getTotalLiters(vehicle), isMixed
end

--- First place without a drum, or nil.
function ADS_BarrelPallet.getVacantPlace(vehicle)
    for index, drum in ipairs(ADS_BarrelPallet.getDrums(vehicle) or {}) do
        if not drum.present then return index end
    end
end

--- What moves with a drum besides its fluid and cost, or nil without a drum.
function ADS_BarrelPallet.copyDrum(drum)
    return drum.present and {taped = drum.taped, origin = drum.origin, paint = drum.paint} or nil
end

--- Put a copied drum on a drum place, or vacate it with nil. Also used by the trolley.
function ADS_BarrelPallet.assignDrum(drum, source)
    drum.present, drum.taped = source ~= nil, source ~= nil and source.taped == true
    drum.origin, drum.paint = source ~= nil and source.origin or nil, source ~= nil and source.paint or nil
end

--- Server: put a drum on a place, or vacate it with nil. The litres are moved
--- separately through the native fill unit.
function ADS_BarrelPallet.setDrum(vehicle, index, source)
    local spec = vehicle[SPEC]
    ADS_BarrelPallet.assignDrum(spec.drums[index], source)
    vehicle:raiseDirtyFlags(spec.pumpFlag)
    ADS_BarrelPallet.updateBarrels(vehicle)
end

--- Server: share a pallet-wide purchase cost among the drums by litres.
function ADS_BarrelPallet.distributeCost(vehicle, cost)
    local total = ADS_BarrelPallet.getTotalLiters(vehicle)
    for index, drum in ipairs(vehicle[SPEC].drums) do
        drum.cost = total > 0 and cost * vehicle:getFillUnitFillLevel(index) / total or 0
    end
end

--- Server: a drum emptied or refilled with something else than its printed label
--- gets masking tape once and keeps it. Liquid can only be in a drum: a level set
--- by foreign code or an old save puts one there. Also used for the drum on the
--- trolley. Returns true when the drum changed.
function ADS_BarrelPallet.refreshDrum(drum, level, fillType, defaultPaint)
    local present, taped, origin, paint = drum.present, drum.taped, drum.origin, drum.paint
    if level > EMPTY_LITERS and not present then
        present, paint = true, defaultPaint or isUsedFluid(fillType) and DEFAULT_PAINT or nil
        origin = paint == nil and fillType or nil
    end
    taped = present and (taped or paint ~= nil or level <= EMPTY_LITERS or fillType ~= origin)
    if present == drum.present and taped == drum.taped and origin == drum.origin and paint == drum.paint then return false end
    drum.present, drum.taped, drum.origin, drum.paint = present, taped, origin, paint
    return true
end

local function refreshDrumState(vehicle, spec, index)
    if ADS_BarrelPallet.refreshDrum(spec.drums[index], vehicle:getFillUnitFillLevel(index),
        vehicle:getFillUnitFillType(index), spec.paint) then
        vehicle:raiseDirtyFlags(spec.pumpFlag)
    end
end

--- Identity of one drum (not its litres), shared by the pallet and trolley streams.
function ADS_BarrelPallet.writeDrum(stream, drum)
    if streamWriteBool(stream, drum.present) then
        streamWriteBool(stream, drum.taped)
        if streamWriteBool(stream, drum.paint ~= nil) then
            streamWriteUIntN(stream, drum.paint, PAINT_NUM_BITS)
        elseif streamWriteBool(stream, drum.origin ~= nil) then
            streamWriteUIntN(stream, drum.origin, FillTypeManager.SEND_NUM_BITS)
        end
    end
end

function ADS_BarrelPallet.readDrum(stream, drum)
    drum.taped, drum.origin, drum.paint = false, nil, nil
    drum.present = streamReadBool(stream)
    if not drum.present then return end
    drum.taped = streamReadBool(stream)
    if streamReadBool(stream) then
        drum.paint = streamReadUIntN(stream, PAINT_NUM_BITS)
    elseif streamReadBool(stream) then
        drum.origin = streamReadUIntN(stream, FillTypeManager.SEND_NUM_BITS)
    end
end

-- Litres and fluid use the native fill unit stream. Factory drums in their
-- printed state take four bits and their fill type; only running sockets carry
-- the operator's tool id.
local function writeDrums(spec, stream)
    if not streamWriteBool(stream, spec.pumpSockets ~= nil) then return end
    for index, socket in ipairs(spec.pumpSockets) do
        ADS_BarrelPallet.writeDrum(stream, spec.drums[index])
        if streamWriteBool(stream, socket.operatorId ~= nil) then
            NetworkUtil.writeNodeObjectId(stream, socket.operatorId)
        end
    end
end

local function readDrums(vehicle, stream)
    if not streamReadBool(stream) then return end
    local spec = vehicle[SPEC]
    for index, socket in ipairs(spec.pumpSockets) do
        ADS_BarrelPallet.readDrum(stream, spec.drums[index])
        local id = streamReadBool(stream) and NetworkUtil.readNodeObjectId(stream) or nil
        ADS_DrumPump.setOperator(vehicle, socket, id)
    end
    ADS_BarrelPallet.updateBarrels(vehicle)
end

function ADS_BarrelPallet:onWriteStream(stream, connection)
    if not connection:getIsServer() then writeDrums(self[SPEC], stream) end
end

function ADS_BarrelPallet:onReadStream(stream, connection)
    if connection:getIsServer() then readDrums(self, stream) end
end

function ADS_BarrelPallet:onWriteUpdateStream(stream, connection, dirtyMask)
    local spec = self[SPEC]
    if not connection:getIsServer() and streamWriteBool(stream, spec.pumpFlag ~= nil and bit32.btest(dirtyMask, spec.pumpFlag)) then
        writeDrums(spec, stream)
    end
end

function ADS_BarrelPallet:onReadUpdateStream(stream, timestamp, connection)
    if connection:getIsServer() and streamReadBool(stream) then readDrums(self, stream) end
end

-- ==========================================================
--                     SAVING AND LOADING
-- ==========================================================

local function getFillTypeByName(name)
    local fillType = name ~= nil and g_fillTypeManager:getFillTypeIndexByName(name) or nil
    return fillType ~= FillType.UNKNOWN and fillType or nil
end

--- Save id of a paint, and the paint of a save id (nil: none or unknown).
function ADS_BarrelPallet.getPaintId(paint)
    local entry = ADS_BarrelPallet.PAINTS[paint or 0]
    return entry ~= nil and entry.id or nil
end

function ADS_BarrelPallet.getPaintById(id)
    for paint, entry in ipairs(ADS_BarrelPallet.PAINTS) do
        if entry.id == id then return paint end
    end
end

-- Paint chosen in the shop for the drums of this pallet.
local function getConfiguredPaint(vehicle)
    local configId = vehicle.configurations ~= nil and vehicle.configurations.baseColor or 1
    local item = ConfigurationUtil ~= nil
        and ConfigurationUtil.getConfigItemByConfigId(vehicle.configFileName, "baseColor", configId) or nil
    return item ~= nil and ADS_BarrelPallet.getPaintById(item.saveId) or DEFAULT_PAINT
end

-- The saved drums as {present, taped, origin, paint, fillType, liters, cost}. Older
-- saves only have the litres per place, or nothing; their fluid and total come
-- from fill unit 1 (legacy).
local function readSavedDrums(spec, savegame)
    local saved = {legacy = true}
    for index in ipairs(spec.drums) do
        local key = string.format("%s%s.drum(%d)", savegame.key, SAVE_KEY, index - 1)
        local xmlFile = savegame.xmlFile
        local drum = {liters = xmlFile:getValue(key .. "#liters")}
        local present = xmlFile:getValue(key .. "#present")
        if present ~= nil then
            saved.legacy = false
            drum.present = present
            drum.taped = xmlFile:getValue(key .. "#taped", false)
            drum.origin = getFillTypeByName(xmlFile:getValue(key .. "#origin"))
            drum.paint = ADS_BarrelPallet.getPaintById(xmlFile:getValue(key .. "#paint"))
            -- Saves from before the paint belonged to the drum: always the pallet's.
            if present and drum.paint == nil and drum.origin == nil then drum.paint = spec.paint end
            drum.fillType = getFillTypeByName(xmlFile:getValue(key .. "#fillType"))
            drum.cost = xmlFile:getValue(key .. "#cost", 0)
        end
        saved[index] = drum
    end
    return saved
end

local function setDrumContents(vehicle, index, fillType, liters)
    local level, contents = vehicle:getFillUnitFillLevel(index), vehicle:getFillUnitFillType(index)
    if math.abs(level - liters) <= LOAD_ROUNDING_LITERS and (contents == fillType or liters <= 0) then return end
    local farmId = vehicle:getOwnerFarmId()
    if level > 0 then vehicle:addFillUnitFillLevel(farmId, index, -math.huge, contents, ToolType.UNDEFINED, nil) end
    if liters > 0 then vehicle:addFillUnitFillLevel(farmId, index, liters, fillType, ToolType.UNDEFINED, nil) end
end

-- Older pallets kept up to 800 l of one fluid in fill unit 1, packed from the
-- first place on unless a pump had opened a drum. An empty place had lost its drum.
local function convertLegacyDrums(vehicle, spec, saved)
    local remaining, fillType = vehicle:getFillUnitFillLevel(1), vehicle:getFillUnitFillType(1)
    local isSplit = saved[1].liters ~= nil
    for _, drum in ipairs(saved) do
        local liters = math.clamp(isSplit and (drum.liters or 0) or remaining, 0, spec.litersPerBarrel)
        remaining = remaining - liters
        drum.liters, drum.fillType = liters, fillType
        drum.present = liters > EPSILON
        drum.taped, drum.origin = false, drum.present and fillType or nil
    end
end

function ADS_BarrelPallet:onPostLoad(savegame)
    local spec = self[SPEC]
    if spec.drums == nil then return end
    if ADS_ObjectStorage ~= nil then savegame = ADS_ObjectStorage.getSavegame(self, savegame) end
    if savegame == nil then return end
    if self.isServer and self.adsObjectStorageSavegame == nil and not savegame.resetVehicles then
        ADS_VehicleToolBox.loadState(self, savegame.xmlFile, savegame.key .. SAVE_KEY)
    end
    -- Native fill units keep their contents when a vehicle is reset, so the drums do too.
    local saved = readSavedDrums(spec, savegame)
    if not (saved.legacy and spec.paintedDrums) then spec.savedDrums = saved end
end

function ADS_BarrelPallet:saveToXMLFile(xmlFile, key)
    local spec = self[SPEC]
    if spec.drums == nil then return end
    for index, drum in ipairs(spec.drums) do
        local drumKey = string.format("%s.drum(%d)", key, index - 1)
        xmlFile:setValue(drumKey .. "#present", drum.present)
        if drum.present then
            local contents = ADS_BarrelPallet.getDrumFillType(self, index)
            xmlFile:setValue(drumKey .. "#taped", drum.taped)
            xmlFile:setValue(drumKey .. "#liters", contents ~= nil and self:getFillUnitFillLevel(index) or 0)
            xmlFile:setValue(drumKey .. "#cost", drum.cost)
            if contents ~= nil then
                xmlFile:setValue(drumKey .. "#fillType", g_fillTypeManager:getFillTypeNameByIndex(contents))
            end
            if drum.paint ~= nil then xmlFile:setValue(drumKey .. "#paint", ADS_BarrelPallet.getPaintId(drum.paint)) end
            if drum.origin ~= nil then
                xmlFile:setValue(drumKey .. "#origin", g_fillTypeManager:getFillTypeNameByIndex(drum.origin))
            end
        end
    end
    if spec.pumpSockets ~= nil then ADS_VehicleToolBox.saveState(self, xmlFile, key) end
end

function ADS_BarrelPallet:onLoad(savegame)
    local spec = self[SPEC]
    spec.litersPerBarrel = self.xmlFile:getValue("vehicle.adsBarrelPallet#litersPerBarrel", 200)
    spec.infoTitleKey = self.xmlFile:getValue("vehicle.adsBarrelPallet#infoTitleKey")
    spec.paintedDrums = self.xmlFile:getValue("vehicle.adsBarrelPallet#paintedDrums", false)
    spec.paint = spec.paintedDrums and getConfiguredPaint(self) or nil
    spec.isLoose = self.xmlFile:getValue("vehicle.adsBarrelPallet#looseDrum", false)
    spec.loadedTime = g_time or 0
    spec.barrels = {}
    for _, key in self.xmlFile:iterator("vehicle.adsBarrelPallet.barrel") do
        local barrel = {
            node = self.xmlFile:getValue(key .. "#node", nil, self.components, self.i3dMappings),
            labels = self.xmlFile:getValue(key .. "#labels", nil, self.components, self.i3dMappings),
            collision = self.xmlFile:getValue(key .. "#collision", nil, self.components, self.i3dMappings),
            tensionBeltNode = self.xmlFile:getValue(key .. "#tensionBeltNode", nil, self.components, self.i3dMappings)
        }
        if barrel.node ~= nil then
            ADS_OilBarrels.initCollision(barrel)
            table.insert(spec.barrels, barrel)
            if spec.paintedDrums and self.isClient and barrel.labels ~= nil and barrel.labels ~= 0 then
                for i = 0, getNumOfChildren(barrel.labels) - 1 do
                    local child = getChildAt(barrel.labels, i)
                    if getName(child) == "barrel_drum_" .. WASTE_DRUM_PAINT then
                        setMaterialSlotName(child, 0, "adsWasteDrumPaint")
                        break
                    end
                end
            end
        end
    end

    local fillUnits = self.spec_fillUnit ~= nil and self.spec_fillUnit.fillUnits or {}
    local places = math.max(#spec.barrels, 1)
    -- the amount configuration names are "1".."4": the configuration id is the drum count
    local amount = self.configurations ~= nil and self.configurations["multipleItemPurchaseAmount"] or nil
    -- purchased empty drums: the fill unit configuration is the drum count, both places exist
    if spec.paintedDrums then amount = self.configurations ~= nil and self.configurations.fillUnit or #fillUnits end
    spec.count = math.clamp(amount or places, 1, places)

    if self.xmlFile:getValue("vehicle.adsBarrelPallet#independentDrums", false) then
        -- fresh fluid pallets arrive with the bought drums full; painted drums start empty
        spec.isPurchased = not spec.paintedDrums and not spec.isLoose
        spec.drums = {}
        -- The native default can replace up to 5% of a different liquid.
        self.spec_fillUnit.fillTypeChangeThreshold = EMPTY_LITERS / spec.litersPerBarrel
        if ADS_ObjectStorage ~= nil then savegame = ADS_ObjectStorage.getSavegame(self, savegame) end
        -- Stored before item snapshots existed: storage adds the total litres later.
        local isStored = spec.isPurchased and savegame == nil and self.vehicleLoadingData ~= nil
            and self.vehicleLoadingData:getCustomParameter("spawnEmpty") == true
        for index, fillUnit in ipairs(fillUnits) do
            local present = index <= spec.count and not isStored
            fillUnit.capacity = spec.litersPerBarrel
            if not present then fillUnit.startFillLevel = nil end
            ADS_BarrelPallet.allowUsedFluids(fillUnit)
            spec.drums[index] = {present = present, taped = present and spec.paint ~= nil,
                origin = present and fillUnit.startFillTypeIndex or nil, paint = present and spec.paint or nil, cost = 0}
        end
        if spec.isPurchased and fillUnits[1] ~= nil and (savegame ~= nil or isStored) then
            fillUnits[1].capacity = places * spec.litersPerBarrel
            spec.awaitsStoredTotal = isStored
        end
        if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
            createSockets(spec)
            spec.pumpFlag = self:getNextDirtyFlag()
        end
    elseif fillUnits[1] ~= nil then
        fillUnits[1].capacity = places * spec.litersPerBarrel
        spec.isPurchased = fillUnits[1].startFillLevel ~= nil
        if spec.isPurchased then
            fillUnits[1].startFillLevel = spec.count * spec.litersPerBarrel
            -- Percentage updates round (e.g. 400/800 L becomes 400.006 L).
            -- The pallet would then expose an extra collider.
            fillUnits[1].synchronizeFullFillLevel = true
        end
    end

    ADS_BarrelPallet.updateBarrels(self)
end

-- Native storage assigns one fill level in its completion callback, after
-- onLoadFinished. The saved drums replace it once that callback ended.
function ADS_BarrelPallet.finishDrumLoad(self)
    local spec = self[SPEC]
    local saved = spec.savedDrums
    if saved ~= nil then
        spec.savedDrums = nil
        spec.isRestoring = true
        if saved.legacy then convertLegacyDrums(self, spec, saved) end
        for index, drum in ipairs(spec.drums) do
            local source = saved[index]
            ADS_BarrelPallet.assignDrum(drum, source.present and source or nil)
            setDrumContents(self, index, source.fillType, source.present and source.fillType ~= nil and source.liters or 0)
            drum.cost = source.cost or 0
        end
        spec.isRestoring = nil
        self.spec_fillUnit.fillUnits[1].capacity = spec.litersPerBarrel
        if saved.legacy and self.isServer then ADS_BarrelPallet.distributeCost(self, ADS_ServiceMaterial.getCost(self)) end
    end
    if spec.drums ~= nil and self.isServer and spec.pumpFlag ~= nil and not spec.awaitsStoredTotal then
        for index in ipairs(spec.drums) do refreshDrumState(self, spec, index) end
    end
    ADS_BarrelPallet.updateBarrels(self)
end

function ADS_BarrelPallet:onLoadFinished(savegame)
    if self.adsObjectStorageSavegame == nil then ADS_BarrelPallet.finishDrumLoad(self) end
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG and not self.adsObjectStorageDisplay then
        ADS_OilBarrels.register(ADS_OilBarrels.pallets, self)
    end
end

function ADS_BarrelPallet:onDelete()
    if ADS_DrumPump ~= nil then ADS_DrumPump.forgetPallet(self) end
    local sockets = self[SPEC].pumpSockets
    if sockets ~= nil then
        for _, socket in ipairs(sockets) do clearVisual(socket) end
        ADS_VehicleToolBox.onVehicleDelete(self)
    end
    ADS_OilBarrels.unregister(ADS_OilBarrels.pallets, self)
end

function ADS_BarrelPallet:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillTypeIndex, toolType, fillPositionData, appliedDelta)
    local spec = self[SPEC]
    -- Saved contents arrive in several steps; finishDrumLoad evaluates the result.
    if spec.isRestoring or spec.savedDrums ~= nil then return end
    if spec.awaitsStoredTotal then
        if fillUnitIndex ~= 1 or self:getFillUnitFillLevel(1) <= 0 then return end
        spec.awaitsStoredTotal = nil
        local saved = {legacy = true}
        for index in ipairs(spec.drums) do saved[index] = {} end
        spec.savedDrums = saved
        ADS_BarrelPallet.finishDrumLoad(self)
        return
    end
    if spec.drums == nil then
        if fillUnitIndex == 1 then ADS_BarrelPallet.updateBarrels(self) end
        return
    end
    if self.isServer and spec.pumpFlag ~= nil and spec.drums[fillUnitIndex] ~= nil then
        refreshDrumState(self, spec, fillUnitIndex)
    end
    ADS_BarrelPallet.updateBarrels(self)
end

--- Physical colliders do not retain CPU geometry; use the dedicated drum hulls.
function ADS_BarrelPallet.getMeshNodes(self, superFunc)
    local nodes = {}
    for _, node in ipairs(superFunc(self)) do
        table.insert(nodes, node)
    end
    local spec = self[SPEC]
    if spec ~= nil and spec.barrels ~= nil then
        local count = ADS_BarrelPallet.getBarrelCount(self)
        for i, barrel in ipairs(spec.barrels) do
            local node = barrel.tensionBeltNode
            local visible = spec.drums == nil and i <= count or ADS_BarrelPallet.isDrumPresent(self, i)
            if visible and node ~= nil and node ~= 0 then
                table.insert(nodes, node)
            end
        end
    end
    return nodes
end

--- Info box title (replaces the generic "Pallet", see ADS_Canisters). The
--- fluid is already named by the fill level line below it; a pallet with its
--- own infoTitleKey (used fluids) uses it while drums are on it.
function ADS_BarrelPallet.getInfoBoxTitle(vehicle)
    local spec = vehicle ~= nil and vehicle[SPEC] or nil
    if spec == nil then
        return nil
    end
    if spec.isLoose then return g_i18n:getText("ads_infohud_drum") end
    if ADS_BarrelPallet.getBarrelCount(vehicle) == 0 then
        return g_i18n:getText("ads_infohud_pallet_empty")
    end
    return g_i18n:getText(spec.infoTitleKey or "ads_infohud_pallet_barrels")
end

--- Drums standing on the pallet, empty ones included.
function ADS_BarrelPallet.getBarrelCount(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil then
        return 0
    end
    if spec.drums ~= nil then
        local count = 0
        for _, drum in ipairs(spec.drums) do
            if drum.present then count = count + 1 end
        end
        return count
    end
    if vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG then
        return spec.count
    end
    local liters = vehicle.getFillUnitFillLevel ~= nil and vehicle:getFillUnitFillLevel(1) or 0
    return math.clamp(math.ceil((liters - EPSILON) / spec.litersPerBarrel), 0, #spec.barrels)
end

function ADS_BarrelPallet.getWasteDrumCollider(vehicle, index)
    local drums = ADS_BarrelPallet.getDrums(vehicle)
    if drums == nil or drums[index] == nil or not drums[index].present or drums[index].paint == nil then return nil end
    local barrel = vehicle[SPEC].barrels[index]
    return barrel ~= nil and barrel.collision or nil
end

--- A painted drum stands on this pallet: it can hold waste.
function ADS_BarrelPallet.hasPaintedDrum(vehicle)
    for _, drum in ipairs(ADS_BarrelPallet.getDrums(vehicle) or {}) do
        if drum.present and drum.paint ~= nil then return true end
    end
    return false
end

--- Factory paint and label of a drum, or its purchased paint. Also used by the trolley.
--- The shop preview keeps the color its own configuration applies.
function ADS_BarrelPallet.showDrum(labels, drum, visible, applyColor)
    local paint = drum ~= nil and drum.paint or nil
    ADS_OilBarrels.setLabels(labels, ADS_OilBarrels.getLabelKey(drum ~= nil and drum.origin or nil), visible,
        paint ~= nil and WASTE_DRUM_PAINT or nil)
    if visible and applyColor and paint ~= nil then ADS_BarrelPallet.applyPaint(labels, paint) end
end

function ADS_BarrelPallet.applyPaint(labels, paint)
    local entry = ADS_BarrelPallet.PAINTS[paint] or ADS_BarrelPallet.PAINTS[DEFAULT_PAINT]
    if labels == nil or labels == 0 or ADS_Utils == nil or ADS_Utils.isHeadlessServer() then return end
    for i = 0, getNumOfChildren(labels) - 1 do
        local shape = getChildAt(labels, i)
        if string.sub(getName(shape), -#WASTE_DRUM_PAINT) == WASTE_DRUM_PAINT
            and getHasShaderParameter(shape, "colorScale", 0) then
            setShaderParameter(shape, "colorScale", entry.color[1], entry.color[2], entry.color[3], nil, false, 0)
        end
    end
end

-- The copy in the hands follows a drum state that arrives after the grip.
local function refreshCarryVisual(vehicle)
    local carry = vehicle[SPEC].carry
    if carry == nil or carry.handTool.isDeleted then return end
    ADS_Canisters.clearCarryVisuals(vehicle, carry.handTool)
    ADS_BarrelPallet.applyCarryVisuals(vehicle, carry.handTool, carry.gripNode)
end

-- ----------------------------------------------------------
--                    DRUM HANDLING SOUND
-- ----------------------------------------------------------
-- Every client plays it from the synced state: a drum appears on or leaves a
-- pallet place, or a loose drum is taken from or set on the ground.

-- Both ends of one move, a trolley included, report it: only the first one sounds.
local DRUM_SOUND_GUARD_MS = 500
local drumSoundTime

--- Client: whether this drum move may sound now. Shared with the trolleys.
function ADS_BarrelPallet.claimDrumSound()
    local now = g_time or 0
    -- g_time starts again with the next game.
    if drumSoundTime ~= nil and now >= drumSoundTime and now - drumSoundTime < DRUM_SOUND_GUARD_MS then return false end
    drumSoundTime = now
    return true
end

local function playDrumSound(vehicle, node)
    if ADS_Audio == nil or not vehicle.isClient or ADS_Utils.isHeadlessServer()
        or vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG or not ADS_BarrelPallet.claimDrumSound() then return end
    ADS_Audio.playAt("world.drum.move", node)
end

--- Client: a loose drum went into the hands or was set on the ground. One created
--- for the hands was already heard leaving its place.
function ADS_BarrelPallet.onDrumParked(vehicle, isParked)
    if ADS_BarrelPallet.isLooseDrum(vehicle) and not (isParked and isJustLoaded(vehicle)) then
        playDrumSound(vehicle, vehicle.rootNode)
    end
end

local function updateDrumVisual(vehicle, spec, index, barrel)
    local drum = spec.drums[index]
    local visible = drum ~= nil and drum.present
    if not visible and barrel.wasVisible and vehicle.isServer and ADS_BarrelPallet.hasPump(vehicle, index) then
        local pump = ADS_VehicleToolBox.getSlots(vehicle)[index]
        if pump ~= nil then ADS_VehicleToolBox.removeStoredItemServer(pump) end
    end
    if barrel.wasVisible ~= nil and barrel.wasVisible ~= visible and not spec.isLoose and not isJustLoaded(vehicle) then
        playDrumSound(vehicle, barrel.node)
    end
    barrel.wasVisible = visible
    setVisibility(barrel.node, visible)
    ADS_BarrelPallet.showDrum(barrel.labels, drum, visible, vehicle.propertyState ~= VehiclePropertyState.SHOP_CONFIG)
    ADS_OilBarrels.setTape(barrel, barrel.labels, visible and drum.taped, barrel.shownType)
    ADS_OilBarrels.setCollisionEnabled(barrel, visible)
    refreshCarryVisual(vehicle)
end

function ADS_BarrelPallet.updateBarrels(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or vehicle.spec_fillUnit == nil or vehicle.spec_fillUnit.fillUnits == nil
        or vehicle.spec_fillUnit.fillUnits[1] == nil then
        return
    end
    if spec.drums ~= nil then
        -- A level can change many times during a stroke without changing any
        -- label or collider: rebuild only a drum whose appearance changed.
        for index, barrel in ipairs(spec.barrels) do
            local drum = spec.drums[index]
            local contents = ADS_BarrelPallet.getDrumFillType(vehicle, index)
            local present, taped, origin = drum ~= nil and drum.present, drum ~= nil and drum.taped, drum ~= nil and drum.origin
            local paint = drum ~= nil and drum.paint
            if barrel.shownPresent ~= present or barrel.shownTaped ~= taped or barrel.shownOrigin ~= origin
                or barrel.shownPaint ~= paint or barrel.shownType ~= contents then
                barrel.shownPresent, barrel.shownTaped, barrel.shownOrigin, barrel.shownType = present, taped, origin, contents
                barrel.shownPaint = paint
                updateDrumVisual(vehicle, spec, index, barrel)
            end
        end
        return
    end
    local count = ADS_BarrelPallet.getBarrelCount(vehicle)
    local fillTypeIndex = vehicle:getFillUnitFillType(1)
    if fillTypeIndex == nil or fillTypeIndex == FillType.UNKNOWN then
        -- shop preview / empty pallet: the configured fluid and quality
        local fillUnit = vehicle.spec_fillUnit.fillUnits[1]
        fillTypeIndex = fillUnit.startFillTypeIndex or vehicle:getFillUnitFirstSupportedFillType(1)
    end
    local labelKey = ADS_OilBarrels.getLabelKey(fillTypeIndex)
    for i, barrel in ipairs(spec.barrels) do
        setVisibility(barrel.node, i <= count)
        ADS_OilBarrels.setLabels(barrel.labels, labelKey, i <= count)
        ADS_OilBarrels.setCollisionEnabled(barrel, i <= count)
    end
end

-- ==========================================================
--                     A DRUM IN THE HANDS
-- ==========================================================

--- A single drum without a pallet (looseDrum.xml).
function ADS_BarrelPallet.isLooseDrum(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.markedForDeletion
        and vehicle[SPEC] ~= nil and vehicle[SPEC].isLoose == true and vehicle[SPEC].drums ~= nil
end

--- One person can move a drum with this much fluid in it.
function ADS_BarrelPallet.isLightLoad(fillType, liters)
    if fillType == nil or liters <= EMPTY_LITERS then return true end
    local config = ADS_Config.HAND_TOOLS.DRUM_HAND
    -- The fill type manager keeps tonnes per litre.
    local fluidMass = liters * g_fillTypeManager:getFillTypeByIndex(fillType).massPerLiter * 1000
    return config.EMPTY_MASS_KG + fluidMass <= config.MAX_MASS_KG
end

-- Light enough for the hands and without a pump.
local function isDrumLight(vehicle, index)
    if not ADS_BarrelPallet.isDrumPresent(vehicle, index) or ADS_BarrelPallet.hasPump(vehicle, index) then return false end
    return ADS_BarrelPallet.isLightLoad(ADS_BarrelPallet.getDrumFillType(vehicle, index),
        ADS_BarrelPallet.getDrumLiters(vehicle, index))
end

--- A loose drum light enough for the hands and without a pump.
function ADS_BarrelPallet.isCarryable(vehicle)
    return ADS_BarrelPallet.isLooseDrum(vehicle) and isDrumLight(vehicle, 1)
end

--- The drum in the player's firm grip, or nil.
function ADS_BarrelPallet.getHeldDrum(player)
    local handTool = player ~= nil and player:getHeldHandTool() or nil
    if handTool == nil or handTool.isDeleted or handTool.getCanisterVehicle == nil then return nil end
    local spec = handTool[ADS_Canisters.HAND_TOOL_SPEC_NAME]
    local item = handTool:getCanisterVehicle()
    if spec == nil or spec.isReleased or spec.releaseRequested or not ADS_BarrelPallet.isLooseDrum(item) then return nil end
    return item, handTool
end

-- The four functions below also serve the drum on a trolley: the trolley is then
-- the vehicle and the place is 1 (ADS_OilDispenser.lua, TROLLEY AND HANDS).

--- The player can take the drum on this place into free hands.
function ADS_BarrelPallet.canTakeDrum(vehicle, index, player, tolerance)
    if ADS_OilBarrels.isTrolley(vehicle) then return ADS_OilBarrels.canTakeTrolleyDrum(vehicle, player, tolerance) end
    local drums = ADS_BarrelPallet.getDrums(vehicle)
    return drums ~= nil and drums[index] ~= nil and not drums[index].isBeingTaken and isDrumLight(vehicle, index)
        and ADS_BarrelPallet.canReachPlace(vehicle, index, player, tolerance)
        and not ADS_Canisters.isParked(vehicle) and ADS_Canisters.canTakeIntoHands(player)
end

-- With free hands: the closest light drum standing beside this place. The range
-- counts from the place, so the client and the server choose the same drum.
local function findStandingDrum(vehicle, index, player, tolerance)
    if not ADS_Canisters.canTakeIntoHands(player) then return nil end
    local px, py, pz = getWorldTranslation(ADS_BarrelPallet.getPumpSockets(vehicle)[index].node)
    local range = ADS_Config.HAND_TOOLS.DRUM_HAND.NEARBY_PLACE_RANGE
    local best, bestDistance = nil, range * range
    for drum in pairs(ADS_OilBarrels.pallets) do
        if ADS_BarrelPallet.isLooseDrum(drum) and drum ~= vehicle and drum:getOwnerFarmId() == vehicle:getOwnerFarmId() then
            local x, y, z = getWorldTranslation(drum[SPEC].pumpSockets[1].node)
            local distance = (x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2
            -- The player stands at the place, the drum may be on its other side.
            if distance <= bestDistance and ADS_BarrelPallet.canTakeDrum(drum, 1, player, range + (tolerance or 0)) then
                best, bestDistance = drum, distance
            end
        end
    end
    return best
end

--- The drum the player can put on this vacant place: the held one with its hand
--- tool, or with free hands one standing beside the place. Nil without one.
function ADS_BarrelPallet.canPlaceDrum(vehicle, index, player, tolerance)
    if ADS_OilBarrels.isTrolley(vehicle) then return ADS_OilBarrels.canPlaceOnTrolley(vehicle, player, tolerance) end
    local drums = ADS_BarrelPallet.getDrums(vehicle)
    if drums == nil or drums[index] == nil or drums[index].present
        or not ADS_BarrelPallet.canReachPlace(vehicle, index, player, tolerance) then return nil end
    local drum, handTool = ADS_BarrelPallet.getHeldDrum(player)
    if drum ~= nil then return drum, handTool end
    return findStandingDrum(vehicle, index, player, tolerance)
end

local function getServerTolerance()
    return ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE
end

-- Moves a drum with its fluid, labels and cost onto a vacant place, or nothing.
-- The target drum is placed first, so the arriving fluid keeps its labels.
local function moveDrum(source, sourceIndex, target, targetIndex)
    local drum = ADS_BarrelPallet.copyDrum(source[SPEC].drums[sourceIndex])
    ADS_BarrelPallet.setDrum(target, targetIndex, drum)
    if not ADS_OilBarrels.transferBarrelLiters(source, sourceIndex, target, targetIndex, source:getOwnerFarmId(),
        source:getFillUnitFillType(sourceIndex), source:getFillUnitFillLevel(sourceIndex), sourceIndex, targetIndex) then
        ADS_BarrelPallet.setDrum(target, targetIndex, nil)
        ADS_BarrelPallet.setDrum(source, sourceIndex, drum)
        return false
    end
    ADS_BarrelPallet.setDrum(source, sourceIndex, nil)
    -- A trace too small to move must not stay on the vacant place.
    setDrumContents(source, sourceIndex, nil, 0)
    ADS_ServiceMaterial.setCost(source, 0, sourceIndex)
    return true
end

-- The place stays occupied until the loose drum exists, so a failed load or a
-- player who left keeps the drum on the pallet.
local function onLooseDrumLoaded(_, vehicles, loadingState, arguments)
    local pallet, index, player = arguments.pallet, arguments.index, arguments.player
    local place = not pallet.isDeleted and pallet[SPEC].drums[index] or nil
    if place ~= nil then place.isBeingTaken = nil end
    local loose = vehicles ~= nil and vehicles[1] or nil
    if loadingState ~= VehicleLoadingState.OK or loose == nil or loose.isDeleted or place == nil or player.isDeleted
        or not ADS_BarrelPallet.canTakeDrum(pallet, index, player, getServerTolerance())
        or not moveDrum(pallet, index, loose, 1) then
        if loose ~= nil and not loose.isDeleted then loose:delete() end
        ADS_Canisters.sendFeedback(player, arguments.connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return
    end
    -- If the grip fails, the drum stands next to the player and can be taken again.
    ADS_Canisters.gripServer(player, loose, arguments.connection)
end

--- Server: load an empty place for one drum; the callback puts the drum in it.
function ADS_BarrelPallet.loadLooseDrum(x, y, z, farmId, callback, arguments)
    local data = VehicleLoadingData.new()
    data:setFilename(LOOSE_DRUM_FILENAME)
    data:setPosition(x, y, z)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(farmId)
    data:load(callback, ADS_BarrelPallet, arguments)
end

--- Server: where a drum appears before the player grips it.
function ADS_BarrelPallet.getSpotBeside(player)
    return localToWorld(player.rootNode, 0.8, 0.1, 0.6)
end

--- Server: take the drum on this place into the hands.
function ADS_BarrelPallet.takeDrumServer(vehicle, index, player, connection)
    if g_server == nil or player == nil or not ADS_BarrelPallet.canTakeDrum(vehicle, index, player, getServerTolerance()) then
        ADS_Canisters.sendFeedback(player, connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return false
    end
    if ADS_OilBarrels.isTrolley(vehicle) then return ADS_OilBarrels.takeTrolleyDrumServer(vehicle, player, connection) end
    if ADS_BarrelPallet.isLooseDrum(vehicle) then return ADS_Canisters.gripServer(player, vehicle, connection) end
    vehicle[SPEC].drums[index].isBeingTaken = true
    local x, y, z = ADS_BarrelPallet.getSpotBeside(player)
    ADS_BarrelPallet.loadLooseDrum(x, y, z, vehicle:getOwnerFarmId(), onLooseDrumLoaded,
        {pallet = vehicle, index = index, player = player, connection = connection})
    return true
end

--- Server: put the held or nearby drum on this vacant place; its loose vehicle
--- and a proxy end.
function ADS_BarrelPallet.placeDrumServer(vehicle, index, player, connection)
    local loose, handTool
    if g_server ~= nil and player ~= nil then
        loose, handTool = ADS_BarrelPallet.canPlaceDrum(vehicle, index, player, getServerTolerance())
    end
    if loose == nil then
        ADS_Canisters.sendFeedback(player, connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
        return false
    end
    if loose:getOwnerFarmId() ~= vehicle:getOwnerFarmId() then return false end
    local isMoved
    if ADS_OilBarrels.isTrolley(vehicle) then
        isMoved = ADS_OilBarrels.putOnTrolley(vehicle, loose)
    else
        isMoved = moveDrum(loose, 1, vehicle, index)
    end
    if not isMoved then return false end
    if handTool ~= nil then
        ADS_Canisters.destroyServer(player, handTool)
    else
        loose:delete()
    end
    return true
end

--- Client: click on the hand point of a place, with free hands or a held drum.
function ADS_BarrelPallet.requestDrum(vehicle, index, player, isPlacing)
    if g_server == nil then
        ADS_OilDispenserEvent.sendDrumRequest(vehicle, index, isPlacing)
    elseif isPlacing then
        ADS_BarrelPallet.placeDrumServer(vehicle, index, player, nil)
    else
        ADS_BarrelPallet.takeDrumServer(vehicle, index, player, nil)
    end
end

--- Client: a copy of the drum with its current label under the hand proxy's grip node.
function ADS_BarrelPallet.applyCarryVisuals(vehicle, handTool, gripNode)
    if handTool.adsCarryVisual ~= nil or not ADS_BarrelPallet.isLooseDrum(vehicle) or ADS_Utils.isHeadlessServer() then return end
    local barrel, drum = vehicle[SPEC].barrels[1], vehicle[SPEC].drums[1]
    local pose = ADS_Config.HAND_TOOLS.DRUM_HAND
    local root = createTransformGroup("heldDrum")
    link(gripNode, root)
    setTranslation(root, pose.OFFSET[1], pose.OFFSET[2], pose.OFFSET[3])
    setRotation(root, math.rad(pose.ROTATION[1]), math.rad(pose.ROTATION[2]), math.rad(pose.ROTATION[3]))
    local copy = clone(barrel.labels, false, false, false)
    if copy ~= nil and copy ~= 0 then
        link(root, copy)
        setTranslation(copy, 0, 0, 0)
        setVisibility(copy, true)
        if drum.paint ~= nil then ADS_BarrelPallet.applyPaint(copy, drum.paint) end
    end
    handTool.adsCarryVisual = root
    vehicle[SPEC].carry = {handTool = handTool, gripNode = gripNode}
end

-- ==========================================================
--                     DRUM PUMP PRESENTATION
-- ==========================================================

local PUMP_SOUND = "tool.drumPump.stroke"
local PUMP_STROKE_ANGLE = math.rad(18)
local PUMP_RETURN_MS = 200

local function getPumpMotion(socket)
    for index = 0, getNumOfChildren(socket.visual) - 1 do
        local node = getChildAt(socket.visual, index)
        if getName(node) == "leverPivot" then
            local x, y, z = getRotation(node)
            local motion = {rootNode = socket.visual, isClient = true, toolKind = "mountedDrumPump",
                pivot = node, restX = x, restY = y, restZ = z, angle = 0}
            if ADS_Audio ~= nil then ADS_Audio.loadToolSamples(motion) end
            socket.pumpMotion = motion
            return motion
        end
    end
end

local function setPumpLeverAngle(motion, angle)
    motion.angle = angle
    setRotation(motion.pivot, motion.restX, motion.restY, motion.restZ + angle)
end

local function smoothStep(t)
    return t * t * (3 - 2 * t)
end

--- Client presentation for a mounted LP-200. Returns whether to keep updating.
function ADS_BarrelPallet.updatePumpMotion(socket, active, dt)
    if socket.visual == nil or ADS_Utils.isHeadlessServer() then return false end
    local motion = socket.pumpMotion
    if motion == nil then
        if not active then return false end
        motion = getPumpMotion(socket)
        if motion == nil then return false end
    end

    if not active and motion.phase ~= nil then
        if ADS_Audio ~= nil then ADS_Audio.stop(motion, PUMP_SOUND) end
        motion.phase = nil
        if motion.angle ~= 0 then
            motion.returnAngle = motion.angle
            motion.returnElapsed = 0
        end
    end
    if motion.returnAngle ~= nil then
        motion.returnElapsed = motion.returnElapsed + dt
        local progress = math.min(motion.returnElapsed / PUMP_RETURN_MS, 1)
        setPumpLeverAngle(motion, motion.returnAngle * (1 - smoothStep(progress)))
        if progress < 1 then return true end
        motion.returnAngle = nil
        return active
    end
    if not active then return false end

    local cycle = ADS_Config.HAND_TOOLS.DRUM_PUMP.CYCLE_MS
    local phase = motion.phase ~= nil and motion.phase + dt or 0
    -- Trigger the recording on each visual cycle so the sound cannot drift
    -- relative to the lever after a long fill or a frame hitch.
    if motion.phase == nil or phase >= cycle then
        if ADS_Audio ~= nil then ADS_Audio.play(motion, PUMP_SOUND) end
        phase = 0
    end
    motion.phase = phase
    -- The recording's two strongest impacts are at 0.49 s and 0.98 s.
    -- Match the lower and upper stops to those beats, then hold at rest.
    local normalized = motion.phase / cycle
    local stroke = math.max(0, 1 - math.abs(normalized / 0.31 - 1))
    local angle = PUMP_STROKE_ANGLE * smoothStep(stroke)
    if angle ~= motion.angle then setPumpLeverAngle(motion, angle) end
    return true
end

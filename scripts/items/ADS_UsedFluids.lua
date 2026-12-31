-- ==========================================================
--  ADS_UsedFluids: drained service fluids go into waste drums instead of
--  disappearing. Two waste streams: used oil for re-refining and used
--  fluids for disposal. Drained coolant goes into the used fluids stream.
--
--  * Streams (M.STREAMS): "oil" = motor oil + UTTO oil in yellow drums
--    (ADS_USED_OIL, objects/oilBarrel/usedOil.xml); used fluids in green drums
--    (ADS_USED_COOLANT, objects/oilBarrel/usedCoolant.xml). The fill types live
--    in objects/canister/ads_fillTypes.xml and are not consumables: the oil
--    dispenser trolley, canisters and fresh fluid pallets never accept them.
--  * Each pallet is an ADS_BarrelPallet on one euro pallet with 2 x 200 l
--    drums. It starts empty; the second drum appears once the first is full.
--  * Collection (server, ADS_Consumables.drainFluid), per stream: the drained
--    litres go
--    1. into pallets of that stream and the vehicle's farm near the vehicle,
--       the fullest first;
--    2. into pallets of that stream and farm still loading near it;
--    3. into a new pallet on the nearest free spot around the vehicle
--       (ADS_Config.USED_FLUIDS.SPAWN_DISTANCE). Without a free spot the rest
--       is lost.
--    Pallets loading asynchronously are kept as pending entries, so several
--    drains in a row fill one new pallet instead of spawning one each.
--  * Before a drain the dialog asks whether to drain anyway when canCollect
--    finds no room (client-side check with the same rules; the server still
--    decides when the fluid arrives).
--  * Gameplay setting ADS_Config.USED_FLUIDS.ENABLED (synchronized like every
--    ADS setting): off = drained fluid disappears, no drums, no question.
--  * Fill level, saving and multiplayer sync are the vanilla fill unit's; a
--    spawned pallet is a regular synchronized vehicle. No own events or state.
--    Waste fill units send full float32 levels: compressed percentages can
--    disagree with the confirmed disposal quote after a second drain. A last
--    change below one network step is never sent, so the server compares the
--    confirmed quote with a small tolerance (isQuoteConfirmed) and settles
--    its own litres. A refused handover tells the player.
--  * The purchased empty drums (objects/oilBarrel/wasteDrums.xml) and the
--    drums of fresh fluid pallets use one native fill unit per drum and take
--    fresh service fluids as well as waste. Waste goes into empty drums and
--    drums with waste, never onto a fresh fluid. Handover selects the pallet
--    once and prices the waste of each drum by its own contents; fresh fluid
--    stays in its drum. With manual draining enabled, or fresh fluid on the
--    pallet, the dealer empties and leaves the drums purchased empty. Factory
--    drums always stay.
--    Inventory handover uses the same settlement for one selected container.
--
--  * Disposal (section DISPOSAL): dealer pickup at the pallet, delivery to a
--    dealer workshop, and the own workshop storekeeper for its own service.
--    Dealer delivery includes physical parts in the same zone and dialog;
--    outside the dealer, nearby parts and fluid pallets share one selection.
--    Service canisters and their fixed-cargo pallets join the same catalog;
--    they are priced as fresh fluid stock, separately from waste streams.
--    Diesel has no quality grade to display beside the canister name.
--    Collection pays less and charges more than dealer delivery by one
--    configured percentage, without a call-out fee. The quote compares the
--    same selected items at dealer prices to show the forgone money.
--    The waste tanks of a service station (ADS_FieldServiceSkid) are emptied
--    at a dealer from its restocking menu, at the delivery prices.
--    One physical-item catalog and cart serve both locations; the opening
--    object alone starts selected. The server re-quotes only the explicit
--    cart, so unselected objects and later arrivals remain in the world.
--    Each pallet row shows the combined litres of each waste stream and
--    flags whole-pallet removal. Prices are still rounded per drum.
--    Items awaiting deferred deletion are already unavailable for trade.
--    A fill unit supplying a WO-8 is reserved until the refill ends.
-- ==========================================================

ADS_UsedFluids = ADS_UsedFluids or {}
local M = ADS_UsedFluids

local MOD_NAME = g_currentModName
local MOD_DIRECTORY = g_currentModDirectory
local PALLET_SPEC = "spec_" .. g_currentModName .. ".adsBarrelPallet"
local EPSILON = 0.01
local reservedSources = setmetatable({}, {__mode = "k"})

M.STREAMS = {
    oil = { fillTypeName = "ADS_USED_OIL", palletFilename = "objects/oilBarrel/usedOil.xml" },
    -- Keep the original fill type and pallet path for existing saves.
    coolant = { fillTypeName = "ADS_USED_COOLANT", palletFilename = "objects/oilBarrel/usedCoolant.xml" }
}
M.STREAM_ORDER = {"oil", "coolant"}

-- Drained consumable -> stream.
M.STREAM_BY_CONSUMABLE = {
    motorOil = "oil",
    transmissionHydraulicOil = "oil",
    hydraulicOil = "oil",
    gearOil = "oil",
    coolant = "coolant"
}

-- Spot search around the vehicle (metres). A spot whose floor differs from the
-- vehicle's floor by more than this is a pit, a ramp or the top of an object.
local MAX_FLOOR_STEP = 0.4
-- Candidate spots along one side of a ring are this far apart.
local SPOT_SPACING = 1.2
-- Pallets (loading or loaded) keep this distance from new candidate spots.
local PENDING_CLEARANCE = 1.8
-- Height of the line-of-sight ray from the vehicle to a spot above the floor.
local SIGHT_HEIGHT = 0.6
-- Downward probes start this high above the vehicle's floor: above a pallet,
-- below the beams and lofts of a shed.
local PROBE_TOP_HEIGHT = 2.0
-- Inside the footprint a surface this much above the floor is an obstacle,
-- and floor heights may differ by at most MAX_FOOTPRINT_SLOPE.
local OBSTACLE_HEIGHT = 0.15
local MAX_FOOTPRINT_SLOPE = 0.25
-- Heights above the floor of the horizontal footprint rays (walls, posts).
local EDGE_RAY_HEIGHTS = {0.3, 0.9}

-- Pallets requested but not loaded yet: { stream, farmId, x, y, z, liters }.
M.pendingSpawns = M.pendingSpawns or {}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function isValidVehicle(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting and not vehicle.markedForDeletion
end

function M.isSourceReserved(vehicle, index, tool)
    local reservations = reservedSources[vehicle]
    if reservations == nil then return false end
    if index == nil then return next(reservations) ~= nil end
    return reservations[index] ~= nil and reservations[index] ~= tool
end

function M.reserveSource(vehicle, index, tool)
    if not isValidVehicle(vehicle) or index == nil or tool == nil or M.isSourceReserved(vehicle, index, tool) then
        return false
    end
    local reservations = reservedSources[vehicle] or {}
    reservations[index], reservedSources[vehicle] = tool, reservations
    return true
end

function M.releaseSource(vehicle, index, tool)
    local reservations = reservedSources[vehicle]
    if reservations == nil or reservations[index] ~= tool then return end
    reservations[index] = nil
    if next(reservations) == nil then reservedSources[vehicle] = nil end
end

local function getSetting(name, default)
    local settings = ADS_Config ~= nil and ADS_Config.USED_FLUIDS or nil
    local value = nil
    if settings ~= nil then
        value = settings[name] -- may be false (ENABLED)
    end
    if value == nil then
        return default
    end
    return value
end

--- Gameplay setting: waste drums on (default) or drained fluid disappears.
function M.isEnabled()
    return getSetting("ENABLED", true) ~= false
end

--- Fill type index of a stream, or nil when it is unknown or was not
--- registered (fill type limit reached): the fluid then disappears as before.
function M.getFillTypeIndex(stream)
    local definition = M.STREAMS[stream]
    if definition == nil or g_fillTypeManager == nil then
        return nil
    end
    local index = g_fillTypeManager:getFillTypeIndexByName(definition.fillTypeName)
    if index == nil or index == FillType.UNKNOWN then
        return nil
    end
    return index
end

function M.getStreamForConsumable(consumableKey)
    return M.STREAM_BY_CONSUMABLE[consumableKey]
end

--- A pallet with purchased drums (or a loose drum), bought full or empty: one
--- fill unit per drum, and each can hold waste. The automatic pallets are not.
function M.isPurchasedPallet(vehicle)
    local spec = isValidVehicle(vehicle) and vehicle[PALLET_SPEC] or nil
    return spec ~= nil and spec.drums ~= nil and vehicle.customEnvironment == MOD_NAME
end

--- Stream of an automatically spawned used fluids pallet.
function M.getPalletStream(vehicle)
    if not isValidVehicle(vehicle) or vehicle[PALLET_SPEC] == nil
        or vehicle.customEnvironment ~= MOD_NAME or vehicle[PALLET_SPEC].drums ~= nil then
        return nil
    end
    for _, stream in ipairs(M.STREAM_ORDER) do
        local fillTypeIndex = M.getFillTypeIndex(stream)
        if fillTypeIndex ~= nil and vehicle:getFillUnitSupportsFillType(1, fillTypeIndex) then
            return stream
        end
    end
    return nil
end

local function isDrainPan(vehicle)
    return ADS_DrainPan ~= nil and ADS_DrainPan.isPan(vehicle)
end

-- Containers of the player that are emptied at a handover and stay with them.
local function isWasteVessel(vehicle)
    return isDrainPan(vehicle) or (ADS_Canisters ~= nil and ADS_Canisters.isWasteCanister ~= nil
        and ADS_Canisters.isWasteCanister(vehicle))
end

--- A waste container for handover, or an automatic drum of the requested stream.
function M.isPallet(vehicle, stream)
    if M.isPurchasedPallet(vehicle) or isWasteVessel(vehicle) then return stream == nil end
    local palletStream = M.getPalletStream(vehicle)
    return palletStream ~= nil and (stream == nil or palletStream == stream)
end

function M.getFreeLiters(pallet)
    if M.getPalletStream(pallet) == nil then
        return 0
    end
    return math.max(pallet:getFillUnitCapacity(1) - (pallet:getFillUnitFillLevel(1) or 0), 0)
end

local function getVehicleRoot(vehicle)
    local root = vehicle.rootNode
    if (root == nil or root == 0) and vehicle.components ~= nil and vehicle.components[1] ~= nil then
        root = vehicle.components[1].node
    end
    if root == nil or root == 0 then
        return nil
    end
    return root
end

local function getDistanceToVehicle(vehicle, x, y, z)
    return ADS_Utils.getDistanceToVehicleBounds(vehicle, x, y, z) or math.huge
end

-- ==========================================================
--                     SERVER: FILL AND SPAWN
-- ==========================================================

--- Adds waste to a fill unit that can hold either waste type. Any accepted
--- used fluids turn the entire contents into used fluids.
function M.addWasteToFillUnitServer(container, fillUnitIndex, fillType, liters)
    if not isValidVehicle(container) or not container.isServer or fillType == nil or not (liters > 0) then
        return 0
    end

    local oil = M.getFillTypeIndex("oil")
    local fluids = M.getFillTypeIndex("coolant")
    if fillType ~= oil and fillType ~= fluids then return 0 end

    local previousType = container:getFillUnitFillType(fillUnitIndex)
    if previousType == nil then return 0 end
    -- A trace of another fluid is an empty drum; FillUnit replaces it.
    if (container:getFillUnitFillLevel(fillUnitIndex) or 0) <= EPSILON then previousType = FillType.UNKNOWN end
    if previousType == fluids then fillType = fluids end
    local mix = previousType == oil and fillType == fluids
    if previousType ~= FillType.UNKNOWN and previousType ~= fillType and not mix then return 0 end
    if not container:getFillUnitSupportsToolTypeAndFillType(fillUnitIndex, ToolType.UNDEFINED, fillType)
        or (container:getFillUnitFreeCapacity(fillUnitIndex, fillType) or 0) <= 0 then
        return 0
    end

    -- Adding a different fill type directly can reject it or discard the
    -- existing volume. Change the type first, then let FillUnit add and sync.
    if mix then container:setFillUnitFillType(fillUnitIndex, fillType) end
    local added = container:addFillUnitFillLevel(container:getOwnerFarmId(), fillUnitIndex,
        liters, fillType, ToolType.UNDEFINED, nil) or 0
    if mix and added <= 0 then container:setFillUnitFillType(fillUnitIndex, previousType) end
    return added
end

--- Adds up to liters of the pallet's own stream; returns the litres added.
function M.addToPalletServer(pallet, liters)
    local fillTypeIndex = M.getFillTypeIndex(M.getPalletStream(pallet))
    liters = math.min(tonumber(liters) or 0, M.getFreeLiters(pallet))
    if g_server == nil or fillTypeIndex == nil or liters < EPSILON then
        return 0
    end
    local added = pallet:addFillUnitFillLevel(pallet:getOwnerFarmId(), 1, liters, fillTypeIndex, ToolType.UNDEFINED, nil)
    return added or 0
end

local function removePending(entry)
    for i, pending in ipairs(M.pendingSpawns) do
        if pending == entry then
            table.remove(M.pendingSpawns, i)
            return
        end
    end
end

local function onPalletLoaded(_, vehicles, loadingState, arguments)
    local pallet = vehicles ~= nil and vehicles[1] or nil
    local liters = arguments.liters
    if arguments.pending ~= nil then
        -- Drains made while the pallet loaded were added to the entry.
        liters = arguments.pending.liters
        removePending(arguments.pending)
    end
    if loadingState ~= VehicleLoadingState.OK or pallet == nil then
        Logging.warning("ADS: Failed to spawn a used fluids pallet, %.1f l lost", liters or 0)
        if arguments.callback ~= nil then
            arguments.callback(arguments.target, nil, 0)
        end
        return
    end
    local added = M.addToPalletServer(pallet, liters)
    if arguments.callback ~= nil then
        arguments.callback(arguments.target, pallet, added)
    end
end

local function loadPallet(stream, farmId, x, y, z, arguments)
    local data = VehicleLoadingData.new()
    data:setFilename(Utils.getFilename(M.STREAMS[stream].palletFilename, MOD_DIRECTORY))
    data:setPosition(x, y, z)
    data:setPropertyState(VehiclePropertyState.OWNED)
    data:setOwnerFarmId(farmId)
    data:load(onPalletLoaded, M, arguments)
end

--- Server: loads an empty used fluids pallet of the stream owned by farmId at
--- the world position and fills it with liters (at most its capacity).
--- Loading is asynchronous: callback(target, pallet or nil, addedLiters) runs
--- when done. Returns false when the pallet cannot be loaded at all.
function M.spawnPalletServer(stream, farmId, x, y, z, liters, callback, target)
    if g_server == nil or M.getFillTypeIndex(stream) == nil or x == nil then
        return false
    end
    loadPallet(stream, farmId, x, y, z, {
        liters = liters or 0,
        callback = callback,
        target = target
    })
    return true
end

-- ==========================================================
--                         FREE SPOT
-- ==========================================================
-- Shared by the server (placing a pallet) and the client (asking before a
-- drain); vehicle positions and pallet fill levels are synchronized.
-- Raycasts only (the same probe as the canister release). Trigger volumes are
-- skipped: they fill whole sheds, and the fill trigger of a 30 l canister alone
-- reaches a metre around it. The drained vehicle and everything
-- attached to it (front weight, implements) are ignored.

local probe = { ignore = nil, closest = math.huge, node = nil }

--- The vehicle, its root vehicle and all vehicles attached to that root.
local function getVehicleFamily(vehicle)
    local family = { [vehicle] = true }
    local root = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle
    if root ~= nil then
        family[root] = true
        if root.getChildVehicles ~= nil then
            for key, value in pairs(root:getChildVehicles() or {}) do
                family[type(value) == "table" and value or key] = true
            end
        end
    end
    return family
end

local function isNodeOfFamily(node, family)
    if family == nil or node == nil or node == 0 then
        return false
    end
    while node ~= nil and node ~= 0 do
        for member in pairs(family) do
            if type(member) == "table" and member.components ~= nil then
                for _, component in ipairs(member.components) do
                    if component.node == node then
                        return true
                    end
                end
            end
        end
        node = getParent(node)
    end
    return false
end

function M.onProbeRaycast(_, hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    local hitNode = hitShapeId ~= nil and hitShapeId ~= 0 and hitShapeId or hitActorId
    if getHasTrigger(hitNode) then return true end
    if isNodeOfFamily(hitActorId, probe.ignore) or isNodeOfFamily(hitShapeId, probe.ignore) then
        return true
    end
    if distance < probe.closest then
        probe.closest, probe.node = distance, hitNode
    end
    return true
end

--- Distance to the closest solid hit along the ray (the family ignored), or nil.
local function castRay(x, y, z, dx, dy, dz, maxDistance, family)
    probe.closest, probe.node = math.huge, nil
    probe.ignore = family
    raycastAll(x, y, z, dx, dy, dz, maxDistance, "onProbeRaycast", M, nil, false, true)
    probe.ignore = nil
    if probe.closest == math.huge then
        return nil
    end
    return probe.closest
end

local function castSegment(ax, ay, az, bx, by, bz, family)
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < EPSILON then
        return false
    end
    return castRay(ax, ay, az, dx / length, dy / length, dz / length, length, family) ~= nil
end

--- Height of the top surface (terrain, concrete slab, workshop floor or
--- whatever stands there) at x, z, searching down from startY.
local function getSurfaceHeight(x, z, startY, family)
    local terrainY = getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z)
    local distance = castRay(x, startY, z, 0, -1, 0, math.max(startY - terrainY + 1.0, 1.0), family)
    if distance == nil then
        return terrainY
    end
    return startY - distance
end

--- Why the pallet footprint around x, z on floorY is unusable, or nil:
--- "obstacle" something stands on the floor, "slope" the floor is uneven,
--- "wall" a wall or post crosses the footprint. extents.isRound: a drum, whose
--- corners do not need to be free.
local function checkFootprint(x, floorY, z, probeTop, family, extents)
    extents = extents or getSetting("PALLET_HALF_EXTENTS", {0.7, 0.5, 0.5})
    local ex, ez = extents[1], extents[3]

    local corner = extents.isRound and math.sqrt(0.5) or 1
    local lowest, highest = floorY, floorY
    for _, fx in ipairs({-1, 0, 1}) do
        for _, fz in ipairs({-1, 0, 1}) do
            local scale = fx ~= 0 and fz ~= 0 and corner or 1
            local y = getSurfaceHeight(x + fx * ex * scale, z + fz * ez * scale, probeTop, family)
            if y > floorY + OBSTACLE_HEIGHT then
                return "obstacle"
            end
            lowest = math.min(lowest, y)
            highest = math.max(highest, y)
        end
    end
    if highest - lowest > MAX_FOOTPRINT_SLOPE then
        return "slope"
    end

    -- Edges and diagonals at two heights find walls and posts that the
    -- downward rays miss (a ray starting inside a shape does not hit it).
    local corners = {{x - ex, z - ez}, {x + ex, z - ez}, {x + ex, z + ez}, {x - ex, z + ez}}
    local segments = {{1, 2}, {2, 3}, {3, 4}, {4, 1}, {1, 3}, {2, 4}}
    if extents.isRound then
        -- An octagon with its diameters.
        local cx, cz = ex * corner, ez * corner
        corners = {{x, z - ez}, {x + cx, z - cz}, {x + ex, z}, {x + cx, z + cz},
            {x, z + ez}, {x - cx, z + cz}, {x - ex, z}, {x - cx, z - cz}}
        segments = {{1, 2}, {2, 3}, {3, 4}, {4, 5}, {5, 6}, {6, 7}, {7, 8}, {8, 1}, {1, 5}, {2, 6}, {3, 7}, {4, 8}}
    end
    for _, height in ipairs(EDGE_RAY_HEIGHTS) do
        local y = floorY + height
        for _, segment in ipairs(segments) do
            local a, b = corners[segment[1]], corners[segment[2]]
            if castSegment(a[1], y, a[2], b[1], y, b[2], family)
                or castSegment(b[1], y, b[2], a[1], y, a[2], family) then
                return "wall"
            end
        end
    end
    return nil
end

--- For the log: the reason with the name of the node that was hit last.
local function describeBlock(reason)
    local node = probe.node
    if reason == "slope" or node == nil or node == 0 or not entityExists(node) then return reason end
    return string.format("%s: %s", reason, tostring(getName(node)))
end

--- Floor height at x, z when an item of these half extents can stand there next
--- to the vehicle: free, fairly level, on the vehicle's floor, no wall between.
--- Otherwise nil and the reason.
function M.getFreeFloor(vehicle, x, z, extents)
    local root = getVehicleRoot(vehicle)
    if root == nil or g_terrainNode == nil then return nil, "noVehicle" end
    local family = getVehicleFamily(vehicle)
    local rootX, rootY, rootZ = getWorldTranslation(root)
    local vehicleFloor = getSurfaceHeight(rootX, rootZ, rootY + 0.5, family)
    -- Not from a trailer or a ramp down to the ground.
    if math.abs(rootY - vehicleFloor) > MAX_FLOOR_STEP then return nil, "vehicle" end
    local probeTop = vehicleFloor + PROBE_TOP_HEIGHT
    local floorY = getSurfaceHeight(x, z, probeTop, family)
    if math.abs(floorY - vehicleFloor) > MAX_FLOOR_STEP then return nil, "floor" end
    if castSegment(rootX, vehicleFloor + SIGHT_HEIGHT, rootZ, x, floorY + SIGHT_HEIGHT, z, family) then return nil, describeBlock("sight") end
    local reason = checkFootprint(x, floorY, z, probeTop, family, extents)
    if reason ~= nil then return nil, describeBlock(reason) end
    return floorY
end

--- A spot next to a pallet still loading or an existing ADS drum pallet is
--- taken, even before the physics would show it.
local function isNearPallet(x, z)
    for _, pending in ipairs(M.pendingSpawns) do
        if MathUtil.vector2Length(pending.x - x, pending.z - z) < PENDING_CLEARANCE then
            return true
        end
    end
    local registry = ADS_OilBarrels ~= nil and ADS_OilBarrels.pallets or {}
    for pallet in pairs(registry) do
        local root = isValidVehicle(pallet) and getVehicleRoot(pallet) or nil
        if root ~= nil then
            local px, _, pz = getWorldTranslation(root)
            if MathUtil.vector2Length(px - x, pz - z) < PENDING_CLEARANCE then
                return true
            end
        end
    end
    return false
end

--- Candidate spots in the vehicle's local frame: rings around its outline,
--- nearest ring first; on each ring the sides first (where a mechanic stands),
--- from the middle out, then rear and front.
local function getCandidateSpots(vehicle)
    local size = vehicle.size or {}
    local halfWidth = (tonumber(size.width) or 3) * 0.5
    local halfLength = (tonumber(size.length) or 5) * 0.5
    local offsetX = tonumber(size.widthOffset) or 0
    local offsetZ = tonumber(size.lengthOffset) or 0
    local step = math.max(getSetting("SPAWN_STEP", 1.0), 0.5)
    local maxDistance = getSetting("SPAWN_DISTANCE", 5.0)

    local spots = {}
    local function addLine(fixed, alongHalf, isSide, sign)
        local count = math.floor(alongHalf / SPOT_SPACING)
        for i = 0, count do
            for _, side in ipairs(i == 0 and {1} or {1, -1}) do
                local along = i * SPOT_SPACING * side
                if isSide then
                    table.insert(spots, {offsetX + fixed * sign, offsetZ + along})
                else
                    table.insert(spots, {offsetX + along, offsetZ + fixed * sign})
                end
            end
        end
    end

    local distance = step
    while distance <= maxDistance + EPSILON do
        addLine(halfWidth + distance, halfLength + distance, true, 1)
        addLine(halfWidth + distance, halfLength + distance, true, -1)
        addLine(halfLength + distance, halfWidth, false, -1)
        addLine(halfLength + distance, halfWidth, false, 1)
        distance = distance + step
    end
    return spots
end

--- Nearest free spot for a new pallet around the vehicle, as world
--- x, y, z (y = floor), or nil and a table of rejection counts per reason
--- (for the log and ads_usedFluids probe).
function M.findSpawnSpot(vehicle)
    local reasons = {}
    local function reject(reason)
        reasons[reason] = (reasons[reason] or 0) + 1
    end
    local root = getVehicleRoot(vehicle)
    if root == nil or g_terrainNode == nil then
        reject("noVehicle")
        return nil, nil, nil, reasons
    end
    local family = getVehicleFamily(vehicle)
    local rootX, rootY, rootZ = getWorldTranslation(root)
    local vehicleFloor = getSurfaceHeight(rootX, rootZ, rootY + 0.5, family)
    local probeTop = vehicleFloor + PROBE_TOP_HEIGHT
    local maxDistance = getSetting("SPAWN_DISTANCE", 5.0)

    for _, spot in ipairs(getCandidateSpots(vehicle)) do
        local x, _, z = localToWorld(root, spot[1], 0, spot[2])
        if getDistanceToVehicle(vehicle, x, vehicleFloor, z) > maxDistance + EPSILON then
            reject("distance")
        elseif isNearPallet(x, z) then
            reject("pallet")
        else
            local floorY = getSurfaceHeight(x, z, probeTop, family)
            if math.abs(floorY - vehicleFloor) > MAX_FLOOR_STEP then
                reject("floor")
            elseif castSegment(rootX, vehicleFloor + SIGHT_HEIGHT, rootZ, x, floorY + SIGHT_HEIGHT, z, family) then
                -- A wall between the vehicle and the spot: a pallet outside
                -- the shed the vehicle stands in is no use.
                reject("sight")
            else
                local reason = checkFootprint(x, floorY, z, probeTop, family)
                if reason == nil then
                    return x, floorY, z, reasons
                end
                reject(reason)
            end
        end
    end
    return nil, nil, nil, reasons
end

--- "floor=3, wall=12" for the log.
function M.formatReasons(reasons)
    local parts = {}
    for reason, count in pairs(reasons or {}) do
        table.insert(parts, string.format("%s=%d", reason, count))
    end
    table.sort(parts)
    return table.concat(parts, ", ")
end

-- ==========================================================
--                     SERVER: COLLECTION
-- ==========================================================

--- Pallets of the stream and farm near the vehicle with free room, the
--- fullest first (a started pallet is finished before another one).
local function getNearbyPallets(vehicle, farmId, stream)
    local pallets = {}
    local maxDistance = getSetting("SEARCH_DISTANCE", 6.0)
    local registry = ADS_OilBarrels ~= nil and ADS_OilBarrels.pallets or {}
    for pallet in pairs(registry) do
        if M.isPallet(pallet, stream) and pallet:getOwnerFarmId() == farmId and M.getFreeLiters(pallet) >= EPSILON then
            local root = getVehicleRoot(pallet)
            if root ~= nil then
                local x, y, z = getWorldTranslation(root)
                local distance = getDistanceToVehicle(vehicle, x, y, z)
                if distance <= maxDistance then
                    table.insert(pallets, { pallet = pallet, level = pallet:getFillUnitFillLevel(1) or 0, distance = distance })
                end
            end
        end
    end
    table.sort(pallets, function(a, b)
        if math.abs(a.level - b.level) > EPSILON then
            return a.level > b.level
        end
        return a.distance < b.distance
    end)
    return pallets
end

local function addToPending(vehicle, farmId, stream, liters)
    local capacity = getSetting("PALLET_CAPACITY_LITERS", 400)
    local maxDistance = getSetting("SEARCH_DISTANCE", 6.0)
    for _, pending in ipairs(M.pendingSpawns) do
        if liters < EPSILON then
            break
        end
        if pending.stream == stream and pending.farmId == farmId
            and getDistanceToVehicle(vehicle, pending.x, pending.y, pending.z) <= maxDistance then
            local added = math.min(liters, math.max(capacity - pending.liters, 0))
            pending.liters = pending.liters + added
            liters = liters - added
        end
    end
    return liters
end

--- The stream that collects a drained consumable, or nil when nothing is
--- collected (setting off, unknown consumable, fill type missing).
local function getActiveStream(consumableKey)
    local stream = M.getStreamForConsumable(consumableKey)
    if not M.isEnabled() or stream == nil or M.getFillTypeIndex(stream) == nil then
        return nil
    end
    return stream
end

--- Whether litres of a consumable drained from the vehicle would find a drum:
--- room in the pallets of its stream nearby or a free spot for a new pallet.
--- True when nothing is collected anyway (the fluid then simply disappears).
function M.canCollect(vehicle, consumableKey, liters)
    local stream = getActiveStream(consumableKey)
    if not isValidVehicle(vehicle) or stream == nil then
        return true
    end
    local room = 0
    for _, entry in ipairs(getNearbyPallets(vehicle, vehicle:getOwnerFarmId(), stream)) do
        room = room + M.getFreeLiters(entry.pallet)
    end
    if room >= (tonumber(liters) or 0) - EPSILON then
        return true
    end
    return M.findSpawnSpot(vehicle) ~= nil
end

--- Server: puts drained litres of a consumable into the waste drums of its
--- stream near the vehicle. Returns the litres placed (including pallets
--- still loading); the rest is lost when there is no free spot.
function M.collectServer(vehicle, consumableKey, liters)
    liters = tonumber(liters) or 0
    local stream = getActiveStream(consumableKey)
    if g_server == nil or not isValidVehicle(vehicle) or liters < EPSILON or stream == nil then
        return 0
    end
    local farmId = vehicle:getOwnerFarmId()
    local remaining = liters

    for _, entry in ipairs(getNearbyPallets(vehicle, farmId, stream)) do
        if remaining < EPSILON then
            break
        end
        remaining = remaining - M.addToPalletServer(entry.pallet, remaining)
    end

    if remaining >= EPSILON then
        remaining = addToPending(vehicle, farmId, stream, remaining)
    end

    local capacity = getSetting("PALLET_CAPACITY_LITERS", 400)
    while remaining >= EPSILON do
        local x, y, z, reasons = M.findSpawnSpot(vehicle)
        if x == nil then
            Logging.info("ADS: No free spot for a used fluids pallet near %s, %.1f l of %s lost (rejected: %s)",
                vehicle:getFullName(), remaining, tostring(consumableKey), M.formatReasons(reasons))
            break
        end
        local pending = { stream = stream, farmId = farmId, x = x, y = y, z = z, liters = math.min(remaining, capacity) }
        table.insert(M.pendingSpawns, pending)
        remaining = remaining - pending.liters
        loadPallet(stream, farmId, x, y + 0.15, z, { pending = pending })
    end

    return liters - math.max(remaining, 0)
end

-- ==========================================================
--                         DISPOSAL
-- ==========================================================
-- Three ways out, priced from ADS_Config.USED_FLUIDS.PRICES (fluid rates in
-- money per litre; positive is paid to the farm, negative charged):
--  * pickup: nearby fluid pallets and parts outside a dealer zone share one
--    handover: lower income and higher expenses, without a call-out fee;
--  * delivery: eligible parts and fluid pallets of the farm in the trigger
--    of a dealer workshop are handed over together (action at any of them);
--  * storekeeper: the own workshop's service needs no drums; levels 1..3
--    dispose of the fluid at better rates.
-- One quote function serves the confirmation dialog and the server, which
-- recomputes it before settling the contents and paying the farm.

M.ACTION_PICKUP = "pickup"
M.ACTION_DELIVER = "deliver"
M.ACTION_DISPOSE = "dispose"

local FALLBACK_ICON = MOD_DIRECTORY .. "images/icons/workshop/workshop_consumables.dds"
local STREAM_NAME_KEYS = {
    oil = "ads_filltype_used_oil",
    coolant = "ads_filltype_used_coolant"
}

local function getPrices()
    return getSetting("PRICES", {}) or {}
end

local function getPickupPricePenalty()
    return math.clamp(tonumber(getPrices().PICKUP_PRICE_PENALTY) or 0.5, 0, 1)
end

local function getHandoverPrice(dealerPrice, isDelivery)
    if isDelivery then return dealerPrice end
    local penalty = getPickupPricePenalty()
    return dealerPrice * (dealerPrice >= 0 and (1 - penalty) or (1 + penalty))
end

--- Money is settled in whole units; the sign is kept.
local function roundMoney(amount)
    if amount >= 0 then
        return math.floor(amount + 0.5)
    end
    return -math.floor(-amount + 0.5)
end

local function getPalletLiters(pallet, fillUnitIndex)
    local liters = pallet ~= nil and pallet.getFillUnitFillLevel ~= nil
        and (pallet:getFillUnitFillLevel(fillUnitIndex or 1) or 0) or 0
    if liters <= 0 then return 0 end
    return ADS_Utils.toFloat32(liters)
end

local function getWasteContents(pallet)
    local drums, filled = {}, 0
    for index in ipairs(pallet:getFillUnits()) do
        local liters = getPalletLiters(pallet, index)
        if liters > 0 then
            filled = filled + 1
            local fillType = pallet:getFillUnitFillType(index)
            for _, stream in ipairs(M.STREAM_ORDER) do
                if fillType ~= nil and fillType == M.getFillTypeIndex(stream) then
                    drums[#drums + 1] = {index = index, stream = stream, liters = liters}
                    break
                end
            end
        end
    end
    return drums, filled > #drums
end

-- ----------------------------------------------------------
--                       DEALER ZONE
-- ----------------------------------------------------------

local function isInSellingPoint(point, vehicle)
    if ADS_Workshop ~= nil and ADS_Workshop.isVehicleInSellingPoint ~= nil
        and ADS_Workshop.isVehicleInSellingPoint(point, vehicle) then
        return true
    end
    -- Pallets may not be reported by every workshop trigger; a pallet right
    -- next to the trigger node counts too.
    local root = getVehicleRoot(vehicle)
    if root == nil or point.sellTriggerNode == nil or point.sellTriggerNode == 0 then
        return false
    end
    local x, _, z = getWorldTranslation(root)
    local tx, _, tz = getWorldTranslation(point.sellTriggerNode)
    return MathUtil.vector2Length(x - tx, z - tz) <= getSetting("DEALER_ZONE_RADIUS", 12.0)
end

--- The dealer workshop (placeable, selling point) whose zone the vehicle
--- stands in, or nil. Own and mobile workshops do not buy waste.
function M.getDealerSite(vehicle)
    if not isValidVehicle(vehicle) or ADS_Workshop == nil or g_currentMission == nil
        or g_currentMission.placeableSystem == nil then
        return nil
    end
    local dealerType = AdvancedDamageSystem.WORKSHOP.DEALER
    for _, placeable in pairs(g_currentMission.placeableSystem.placeables or {}) do
        local spec = placeable.spec_workshop
        local point = spec ~= nil and spec.sellingPoint or nil
        if point ~= nil and not placeable.isDeleted and point.isEnabled ~= false
            and ADS_Workshop.getSiteType(placeable, point) == dealerType
            and ADS_Workshop.isSiteAccessibleToFarm(placeable, vehicle:getOwnerFarmId())
            and isInSellingPoint(point, vehicle) then
            return placeable, point
        end
    end
    return nil
end

-- ----------------------------------------------------------
--                         QUOTES
-- ----------------------------------------------------------

--- quote = { pallets = {...}, lines = {{stream, liters, pallets, rate, amount}},
--- income, expense, total, dealerTotal, pickupLoss }. Amounts are rounded money;
--- pickupLoss is informational and never charged again.
local function newQuote()
    return { pallets = {}, parts = {}, lines = {}, income = 0, expense = 0, total = 0, dealerTotal = 0, pickupLoss = 0,
        keepPurchasedDrums = ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED == true }
end

--- Parts and service canisters eligible for dealer delivery or collection. Reserved,
--- preview, held and currently extracted parts never enter either action.
--- allowStored: also an item kept in a container (the tri-wall pallet sells
--- its contents).
function M.isPart(object, allowStored)
    if not isValidVehicle(object) then return false end
    if not allowStored and ADS_Canisters ~= nil and ADS_Canisters.isParked ~= nil
        and ADS_Canisters.isParked(object) then return false end
    if ADS_Canisters ~= nil and ADS_Canisters.isCanister ~= nil and ADS_Canisters.isCanister(object) then
        -- Waste is handed over at its own rate and the canister stays.
        return allowStored == true or not isWasteVessel(object)
    end
    if ADS_SparePartsBox ~= nil and ADS_SparePartsBox.isBox(object) then
        return not ADS_SparePartsBox.getState(object).isPreview and not ADS_SparePartsBox.isReserved(object)
    end
    return ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isPack(object)
        and (ADS_ConsumablePack.isGrippable(object) or ADS_ConsumablePack.isExtractablePallet(object))
end

-- ----------------------------------------------------------
--                 TRI-WALL PALLET CONTENTS
-- ----------------------------------------------------------
-- G at a tri-wall parts pallet sells the parts stored in it (both
-- compartments): delivery prices in a dealer zone, collection prices
-- elsewhere, the same as for loose parts. The pallet itself is sold with
-- them at its own sell price (full price, or the packaging fee of an order
-- pallet) when nothing else is inside; an empty pallet sells on its own.
-- Stored canisters are valued like loose ones. A stored part without a resale
-- value (no price known for it) is still listed, at 0, so the pallet sale,
-- which needs every part inside, can never be blocked by an item the cart
-- cannot show.

local function isPartsPallet(object)
    return ADS_TriWallPallet ~= nil and ADS_TriWallPallet.isPallet(object)
end

--- The sellable parts stored in a tri-wall pallet (both sides).
function M.getStoredParts(pallet)
    local parts = {}
    if not isPartsPallet(pallet) or ADS_VehicleToolBox == nil then return parts end
    local items, count = ADS_VehicleToolBox.getSlots(pallet)
    for slot = 1, count do
        local item = items[slot]
        if item ~= nil and M.isPart(item, true) then parts[#parts + 1] = item end
    end
    return parts
end

--- A tri-wall pallet sells along with its contents when everything in it is
--- a sellable part of the pallet's farm and the farm owns the pallet (not
--- leased or a mission object).
local function canSellPartsPallet(pallet)
    if not isPartsPallet(pallet) or ADS_VehicleToolBox == nil or pallet.getSellPrice == nil then return false end
    if VehiclePropertyState ~= nil and pallet.propertyState ~= nil
        and pallet.propertyState ~= VehiclePropertyState.OWNED then return false end
    local storedParts = M.getStoredParts(pallet)
    local farmId = pallet:getOwnerFarmId()
    for _, part in ipairs(storedParts) do
        if part:getOwnerFarmId() ~= farmId then return false end
    end
    return select(1, ADS_VehicleToolBox.getUsedCount(pallet)) == #storedParts
end

function M.getPartAction(object)
    if isPartsPallet(object) then
        if #M.getStoredParts(object) == 0 and not canSellPartsPallet(object) then return nil end
    elseif not M.isPart(object) then
        return nil
    end
    return M.getDealerSite(object) ~= nil and M.ACTION_DELIVER or M.ACTION_PICKUP
end

local function addQuoteLine(quote, stream, liters, palletCount, dealerRate, items, isDelivery)
    local rate = getHandoverPrice(dealerRate, isDelivery)
    local amount = roundMoney(liters * rate)
    table.insert(quote.lines, {stream = stream, liters = liters, pallets = palletCount, rate = rate, amount = amount,
        dealerAmount = roundMoney(liters * dealerRate), items = items})
end

local function isServiceStation(vehicle)
    return ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isFluidStation(vehicle)
end

local function keepsPurchasedDrums(quote, vehicle, hasOtherContents)
    if quote.keepPurchasedDrums or not vehicle[PALLET_SPEC].paintedDrums or ADS_BarrelPallet.hasFactoryDrum(vehicle) then
        return true
    end
    -- The catalog already inspected these drums. Settlement always checks live contents.
    if hasOtherContents == nil then
        local _, otherContents = getWasteContents(vehicle)
        return otherContents
    end
    return hasOtherContents
end

-- Emptied and left with the player instead of being taken along. Fresh fluid in
-- another drum of the pallet is never handed over with the waste, and only a
-- pallet of drums purchased empty leaves together with them. A factory drum
-- put on it keeps it here.
function M.keepsWasteContainer(quote, vehicle)
    -- Asked again after emptying, when a canister holds no waste any more.
    return isServiceStation(vehicle) or isWasteVessel(vehicle) or ADS_Canisters ~= nil and ADS_Canisters.isCanister ~= nil and ADS_Canisters.isCanister(vehicle)
        or (M.isPurchasedPallet(vehicle) and keepsPurchasedDrums(quote, vehicle))
end

local function addReusableContainerLine(quote, pallet, drums, rates, isDelivery, hasOtherContents)
    local line = {wastePallet = pallet, drums = drums, hasOtherContents = hasOtherContents,
        amount = 0, dealerAmount = 0, income = 0, expense = 0}
    for _, drum in ipairs(drums) do
        local dealerRate = tonumber(rates[drum.stream]) or 0
        drum.rate = getHandoverPrice(dealerRate, isDelivery)
        local amount = roundMoney(drum.liters * drum.rate)
        line.amount = line.amount + amount
        line.dealerAmount = line.dealerAmount + roundMoney(drum.liters * dealerRate)
        line.income = line.income + math.max(amount, 0)
        line.expense = line.expense + math.min(amount, 0)
    end
    table.insert(quote.lines, line)
end

local function finishQuote(quote)
    local income, expense, dealerTotal = 0, 0, 0
    for _, line in ipairs(quote.lines) do
        dealerTotal = dealerTotal + line.dealerAmount
        income = income + (line.income or math.max(line.amount, 0))
        expense = expense + (line.expense or math.min(line.amount, 0))
    end
    quote.income = income
    quote.expense = expense
    quote.total = income + expense
    quote.dealerTotal = dealerTotal
    quote.pickupLoss = math.max(dealerTotal - quote.total, 0)
    return quote
end

-- Both handovers share selection validation and stream aggregation. Only
-- their collection area and prices differ.
local function getHandoverQuote(pallet, selection, isDelivery)
    if not isValidVehicle(pallet) then return nil end
    local isContents = isPartsPallet(pallet)
    if not M.isPallet(pallet) and not M.isPart(pallet) and not isContents then
        return nil
    end
    local site = M.getDealerSite(pallet)
    if isDelivery ~= (site ~= nil) then
        return nil
    end
    local root = getVehicleRoot(pallet)
    if root == nil then return nil end
    local x, y, z = getWorldTranslation(root)
    local function isInCollectionArea(candidate)
        if isDelivery then return M.getDealerSite(candidate) == site end
        if M.getDealerSite(candidate) ~= nil then return false end
        local candidateRoot = getVehicleRoot(candidate)
        if candidateRoot == nil then return false end
        local cx, cy, cz = getWorldTranslation(candidateRoot)
        return MathUtil.vector3Length(cx - x, cy - y, cz - z) <= getSetting("PICKUP_RADIUS", 12.0)
    end
    local farmId = pallet:getOwnerFarmId()
    local wanted, requestedCount, matchedCount = nil, 0, 0
    if selection ~= nil then
        if type(selection) ~= "table" then return nil end
        wanted = {}
        for _, object in ipairs(selection) do
            if wanted[object] or not isValidVehicle(object) then return nil end
            wanted[object] = true
            requestedCount = requestedCount + 1
        end
    end
    local litersByStream, itemsByStream = {}, {}
    local quote = newQuote()
    local rates = getPrices().DELIVERY or {}
    local registry = ADS_OilBarrels ~= nil and ADS_OilBarrels.pallets or {}
    if isContents then
        -- Only what the pallet holds, and the pallet itself (at its sell
        -- price, only together with everything inside); it stands where it
        -- stands, so no area check.
        registry = {}
        local storedParts = M.getStoredParts(pallet)
        if canSellPartsPallet(pallet) and (wanted == nil or wanted[pallet] == true) then
            for _, part in ipairs(storedParts) do
                if wanted ~= nil and not wanted[part] then return nil end
            end
            local price = roundMoney(math.max(tonumber(pallet:getSellPrice()) or 0, 0))
            quote.triWall = pallet
            matchedCount = matchedCount + 1
            table.insert(quote.lines, {triWall = pallet, amount = price, dealerAmount = price})
        end
        for _, part in ipairs(storedParts) do
            local selected = wanted == nil or wanted[part] == true
            if selected and part:getOwnerFarmId() == farmId then
                local info = ADS_PartsShop.getResaleInfo(part, true)
                table.insert(quote.parts, part)
                matchedCount = matchedCount + 1
                if info ~= nil then
                    table.insert(quote.lines, {part = part, info = info,
                        amount = roundMoney(getHandoverPrice(info.value, isDelivery)), dealerAmount = info.value})
                else
                    -- No resale value: handed over with the rest at 0, waste in a canister at its rate.
                    local amount, dealerAmount = 0, 0
                    local drums = isWasteVessel(part) and getWasteContents(part) or {}
                    for _, drum in ipairs(drums) do
                        local dealerRate = tonumber(rates[drum.stream]) or 0
                        amount = amount + roundMoney(drum.liters * getHandoverPrice(dealerRate, isDelivery))
                        dealerAmount = dealerAmount + roundMoney(drum.liters * dealerRate)
                    end
                    table.insert(quote.lines, {part = part, drums = drums, info = {isUnpriced = true, count = 1, resource = 0},
                        amount = amount, dealerAmount = dealerAmount})
                end
            end
        end
    elseif requestedCount == 1 then
        -- Inventory quotes one registered object per row. Larger carts keep
        -- registry order for aggregation and settlement.
        if registry[selection[1]] == nil then return nil end
        registry = wanted
    end
    for candidate in pairs(registry) do
        if (wanted == nil or wanted[candidate]) and isValidVehicle(candidate) then
            local stream = M.getPalletStream(candidate)
            local liters = stream ~= nil and getPalletLiters(candidate) or 0
            local drums, hasOtherContents
            if M.isPurchasedPallet(candidate) or isWasteVessel(candidate) then
                drums, hasOtherContents = getWasteContents(candidate)
            end
            -- A drain pan in a player's grip is not standing at the collection point.
            local isHeld = ADS_Canisters ~= nil and ADS_Canisters.isParked(candidate)
            if not isHeld and ((stream ~= nil and liters >= EPSILON) or (drums ~= nil and #drums > 0))
                and candidate:getOwnerFarmId() == farmId
                and isInCollectionArea(candidate) then
                table.insert(quote.pallets, candidate)
                matchedCount = matchedCount + 1
                if drums ~= nil then
                    addReusableContainerLine(quote, candidate, drums, rates, isDelivery, hasOtherContents)
                else
                    litersByStream[stream] = (litersByStream[stream] or 0) + liters
                    itemsByStream[stream] = itemsByStream[stream] or {}
                    table.insert(itemsByStream[stream], candidate)
                end
            elseif M.isPart(candidate) and candidate:getOwnerFarmId() == farmId and isInCollectionArea(candidate) then
                local info = ADS_PartsShop.getResaleInfo(candidate)
                if info ~= nil then
                    table.insert(quote.parts, candidate)
                    matchedCount = matchedCount + 1
                    table.insert(quote.lines, {part = candidate, info = info,
                        amount = roundMoney(getHandoverPrice(info.value, isDelivery)), dealerAmount = info.value})
                end
            end
        end
    end
    if wanted ~= nil and matchedCount ~= requestedCount then return nil end
    if wanted == nil and #quote.pallets == 0 and #quote.parts == 0 and quote.triWall == nil then
        return nil
    end
    for _, stream in ipairs(M.STREAM_ORDER) do
        if litersByStream[stream] ~= nil then
            addQuoteLine(quote, stream, litersByStream[stream], #itemsByStream[stream], tonumber(rates[stream]) or 0,
                itemsByStream[stream], isDelivery)
        end
    end
    return finishQuote(quote)
end

--- Nearby eligible parts and filled fluid pallets of the farm outside dealer
--- zones, at less favorable prices without a call-out fee.
function M.getPickupQuote(pallet, selection)
    return getHandoverQuote(pallet, selection, false)
end

--- All eligible parts and filled fluid pallets of the farm in the anchor's
--- dealer zone, one line per part/stream (nil outside a dealer zone).
function M.getDeliveryQuote(pallet, selection)
    return getHandoverQuote(pallet, selection, true)
end

--- The used fluid in one waste tank of a service station at dealer prices,
--- nil when the tank is empty. ADS_FieldServiceSkid checks the dealer zone.
function M.getStationQuote(station, fillUnitIndex)
    if not isValidVehicle(station) or not isServiceStation(station) then return nil end
    for _, tank in ipairs(getWasteContents(station)) do
        if tank.index == fillUnitIndex then
            local quote = newQuote()
            addReusableContainerLine(quote, station, {tank}, getPrices().DELIVERY or {}, true)
            return finishQuote(quote)
        end
    end
end

--- Compare the confirmed contents with the authoritative quote before
--- settling: another delivery/removal must not silently change the sale.
function M.getQuoteSignature(quote)
    local fields = {tostring(quote.total), "dealer:" .. tostring(quote.dealerTotal)}
    local function objectKey(object)
        return tostring(NetworkUtil ~= nil and NetworkUtil.getObjectId ~= nil and NetworkUtil.getObjectId(object)
            or object.uniqueId or object)
    end
    for _, pallet in ipairs(quote.pallets) do
        if not M.isPurchasedPallet(pallet) and not isWasteVessel(pallet) then
            fields[#fields + 1] = "fluid:" .. objectKey(pallet) .. ":" .. string.format("%.3f", getPalletLiters(pallet))
        end
    end
    for _, line in ipairs(quote.lines) do
        if line.triWall ~= nil then
            fields[#fields + 1] = "triwall:" .. objectKey(line.triWall) .. ":" .. tostring(line.amount)
        elseif line.part ~= nil then
            fields[#fields + 1] = table.concat({"part", objectKey(line.part), tostring(line.amount),
                tostring(line.info.tier), tostring(line.info.count), string.format("%.6f", line.info.resource)}, ":")
            for _, drum in ipairs(line.drums or {}) do
                fields[#fields + 1] = table.concat({"stored", objectKey(line.part), tostring(drum.index),
                    drum.stream, string.format("%.3f", drum.liters)}, ":")
            end
        elseif line.wastePallet ~= nil then
            for _, drum in ipairs(line.drums) do
                fields[#fields + 1] = table.concat({"drum", objectKey(line.wastePallet), tostring(drum.index),
                    drum.stream, string.format("%.3f", drum.liters), M.keepsWasteContainer(quote, line.wastePallet) and "keep" or "take"}, ":")
            end
        end
    end
    table.sort(fields)
    return table.concat(fields, "|")
end

-- Differences a client can keep after the last fill level packet: FillUnit does
-- not send a change below capacity / 65535 (0.003 l of a 200 l drum).
local LITERS_TOLERANCE = 0.005
local RESOURCE_TOLERANCE = 0.0001
-- Position of the numbers in the signature fields, by the first word.
local CONTENT_VALUES = {
    fluid = {[3] = LITERS_TOLERANCE}, drum = {[5] = LITERS_TOLERANCE}, stored = {[5] = LITERS_TOLERANCE},
    part = {[6] = RESOURCE_TOLERANCE}
}
local MONEY_VALUES = {dealer = 2, part = 3, triwall = 3}

local function splitText(text, separator)
    local parts = {}
    for part in string.gmatch(text .. separator, "(.-)" .. separator) do parts[#parts + 1] = part end
    return parts
end

--- Server: the player confirmed these contents and prices. Tiny sync
--- differences pass; each of them may move a rounded price by 1.
local function isQuoteConfirmed(quote, expected)
    local signature = M.getQuoteSignature(quote)
    if expected == signature then return true end
    if type(expected) ~= "string" then return false end
    local fields, expectedFields = splitText(signature, "|"), splitText(expected, "|")
    if #fields ~= #expectedFields then return false end
    local driftCount, moneyDifference = 0, 0
    for index, field in ipairs(fields) do
        if field ~= expectedFields[index] then
            local values, others = splitText(field, ":"), splitText(expectedFields[index], ":")
            if #values ~= #others then return false end
            local tolerances = CONTENT_VALUES[values[1]] or {}
            local moneyIndex = #values == 1 and 1 or MONEY_VALUES[values[1]]
            for position, value in ipairs(values) do
                if value ~= others[position] then
                    local a, b = tonumber(value), tonumber(others[position])
                    if a == nil or b == nil then return false end
                    local difference = math.abs(a - b)
                    if position == moneyIndex then
                        moneyDifference = math.max(moneyDifference, difference)
                    elseif tolerances[position] ~= nil and difference <= tolerances[position] then
                        driftCount = driftCount + 1
                    else
                        return false
                    end
                end
            end
        end
    end
    return moneyDifference <= driftCount
end

--- What the waste container offers to the player standing at it: delivery inside a
--- dealer zone, pickup elsewhere, nil for an empty or other pallet.
function M.getPalletAction(pallet)
    if M.isPurchasedPallet(pallet) or isWasteVessel(pallet) then
        if #getWasteContents(pallet) == 0 then return nil end
    elseif M.getPalletStream(pallet) == nil or getPalletLiters(pallet) < EPSILON then return nil end
    return M.getDealerSite(pallet) ~= nil and M.ACTION_DELIVER or M.ACTION_PICKUP
end

-- ----------------------------------------------------------
--                    SERVER: SETTLEMENT
-- ----------------------------------------------------------

local function changeBalance(farmId, amount)
    if amount == 0 then
        return true
    elseif ADS_Workshop == nil then
        return false
    end
    -- Income from the collector is booked as other income, disposal as a
    -- running cost of the vehicles.
    local moneyType = nil
    if amount > 0 and MoneyType ~= nil then
        moneyType = MoneyType.OTHER
    end
    return ADS_Workshop.changeFarmBalance(farmId, amount, moneyType)
end

local function emptyRetainedContainers(quote, farmId, drained)
    for _, line in ipairs(quote.lines) do
        local pallet = line.wastePallet
        if pallet ~= nil and M.keepsWasteContainer(quote, pallet) then
            if not isValidVehicle(pallet) then return false end
            for _, drum in ipairs(line.drums) do
                local index = drum.index
                local liters, fillType = pallet:getFillUnitFillLevel(index), pallet:getFillUnitFillType(index)
                local removed = -(pallet:addFillUnitFillLevel(farmId, index, -liters, fillType, ToolType.UNDEFINED, nil) or 0)
                if removed > 0 then
                    drained[#drained + 1] = {pallet = pallet, index = index, liters = removed, fillType = fillType}
                end
                if pallet:getFillUnitFillLevel(index) > 0 then return false end
            end
        end
    end
    return true
end

local function settleQuote(quote, farmId)
    -- Vehicle:delete() can leave a synchronized object in the registry.
    -- Reject the whole cart before draining anything or moving money.
    if quote.triWall ~= nil and not isValidVehicle(quote.triWall) then return false end
    for _, pallet in ipairs(quote.pallets) do
        if not isValidVehicle(pallet) or M.isSourceReserved(pallet) then return false end
    end
    for _, part in ipairs(quote.parts) do
        if not isValidVehicle(part) or M.isSourceReserved(part) then return false end
    end
    for _, line in ipairs(quote.lines) do
        for _, drum in ipairs(line.drums or {}) do
            if line.wastePallet ~= nil and M.isSourceReserved(line.wastePallet, drum.index) then return false end
        end
    end
    local drained = {}
    -- Empty first so a fill unit that refuses removal cannot still pay out.
    if not emptyRetainedContainers(quote, farmId, drained)
        or not changeBalance(farmId, quote.total) then
        for _, drum in ipairs(drained) do
            drum.pallet:addFillUnitFillLevel(farmId, drum.index, drum.liters, drum.fillType, ToolType.UNDEFINED, nil)
        end
        return false
    end
    for _, pallet in ipairs(quote.pallets) do
        if isValidVehicle(pallet) and not M.keepsWasteContainer(quote, pallet) then
            pallet:delete()
        end
    end
    for _, part in ipairs(quote.parts) do
        if isValidVehicle(part) then
            -- A part sold out of a tri-wall pallet leaves its slot first.
            if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getStoredContainer(part) ~= nil then
                ADS_VehicleToolBox.removeStoredItemServer(part, true)
            end
            part:delete()
        end
    end
    -- The tri-wall pallet goes last, once it is empty.
    local triWall = quote.triWall
    if triWall ~= nil and isValidVehicle(triWall) and ADS_VehicleToolBox ~= nil
        and select(1, ADS_VehicleToolBox.getUsedCount(triWall)) == 0 then
        triWall:delete()
    end
    return true
end

--- The inventory has checked farm permissions and computed this single-object
--- quote on the server. Remote handover never includes nearby items or parts.
function M.settleInventoryWasteServer(pallet, quote)
    if g_server == nil or not isValidVehicle(pallet) or quote == nil
        or #quote.pallets ~= 1 or quote.pallets[1] ~= pallet or #quote.parts > 0 or quote.triWall ~= nil then
        return false
    end
    return settleQuote(quote, pallet:getOwnerFarmId())
end

local function validateItemRequest(part, connection)
    if not isValidVehicle(part) then return false end
    if (not M.isPart(part) and not M.isPallet(part) and not isPartsPallet(part)) or ADS_OilBarrels == nil
        or not ADS_OilBarrels.validatePalletRequest(part, connection) then return false end
    local mission = g_currentMission
    local player = connection ~= nil and mission ~= nil and mission.connectionsToPlayer ~= nil
        and mission.connectionsToPlayer[connection] or (connection == nil and g_localPlayer or nil)
    if player == nil then return false end
    local farmId = player.farmId or (player.getFarmId ~= nil and player:getFarmId() or nil)
    if farmId ~= part:getOwnerFarmId() then return false end
    if mission.accessHandler ~= nil and not mission.accessHandler:canPlayerAccess(part, player) then return false end
    local px, py, pz
    if player.getPosition ~= nil then px, py, pz = player:getPosition()
    elseif player.rootNode ~= nil then px, py, pz = getWorldTranslation(player.rootNode) end
    local root = getVehicleRoot(part)
    if px == nil or root == nil then return false end
    local x, y, z = getWorldTranslation(root)
    return MathUtil.vector3Length(px - x, py - y, pz - z)
        <= ADS_OilBarrels.PLAYER_RANGE + ADS_OilBarrels.SERVER_RANGE_MARGIN
end

-- The contents changed after the confirmation: say so instead of doing nothing.
local function refuseHandover(connection)
    if ADS_OilBarrels.sendGunFeedback ~= nil then
        ADS_OilBarrels.sendGunFeedback(g_localPlayer, connection, ADS_OilBarrels.GUN_FEEDBACK.HANDOVER_CHANGED)
    end
    return false
end

--- Server: settle the confirmed nearby fluids and discounted part buy-back.
function M.pickupServer(pallet, connection, expectedQuote, selection)
    if g_server == nil or not validateItemRequest(pallet, connection) then
        return false
    end
    local action = M.getPartAction(pallet) or M.getPalletAction(pallet)
    if action ~= M.ACTION_PICKUP and action ~= M.ACTION_DISPOSE then
        return refuseHandover(connection)
    end
    local quote = M.getPickupQuote(pallet, selection)
    if quote == nil or (#quote.parts == 0 and #quote.pallets == 0 and quote.triWall == nil)
        or not isQuoteConfirmed(quote, expectedQuote) then
        return refuseHandover(connection)
    end
    return settleQuote(quote, pallet:getOwnerFarmId())
end

--- Server: settle the confirmed parts and fluid pallets in this dealer zone.
function M.deliverServer(pallet, connection, expectedQuote, selection)
    if g_server == nil or not validateItemRequest(pallet, connection) then
        return false
    end
    if (M.getPartAction(pallet) or M.getPalletAction(pallet)) ~= M.ACTION_DELIVER then
        return refuseHandover(connection)
    end
    local quote = M.getDeliveryQuote(pallet, selection)
    if quote == nil or (#quote.parts == 0 and #quote.pallets == 0 and quote.triWall == nil)
        or not isQuoteConfirmed(quote, expectedQuote) then
        return refuseHandover(connection)
    end
    return settleQuote(quote, pallet:getOwnerFarmId())
end

--- Server: empty one waste tank of the station at the price the player confirmed.
--- Returns success and the settled amount (positive is paid to the farm).
function M.deliverStationServer(station, fillUnitIndex, expectedQuote)
    if g_server == nil then return false, 0 end
    local quote = M.getStationQuote(station, fillUnitIndex)
    if quote == nil or expectedQuote ~= M.getQuoteSignature(quote)
        or not settleQuote(quote, station:getOwnerFarmId()) then
        return false, 0
    end
    return true, quote.total
end

--- Legacy unsigned destruction requests cannot bypass the confirmed buy-back:
--- eligible parts now offer ACTION_PICKUP instead of ACTION_DISPOSE.
function M.disposePartServer(part, connection)
    if g_server == nil or not validateItemRequest(part, connection)
        or M.getPartAction(part) ~= M.ACTION_DISPOSE then return false end
    part:delete()
    return true
end

--- Server: old fluid replaced by a work order. Own workshop with a
--- storekeeper: settled at his rates, no drums. Own workshop without one and
--- player self-service: waste drums next to the vehicle. Dealer and mobile
--- workshop: they keep it. Returns the money settled (0 for drums).
function M.disposeServiceFluidServer(vehicle, consumableKey, liters, ctx)
    local stream = getActiveStream(consumableKey)
    liters = tonumber(liters) or 0
    if g_server == nil or not isValidVehicle(vehicle) or stream == nil or liters < EPSILON then
        return 0
    end
    local types = AdvancedDamageSystem.WORKSHOP
    local workshopType = ctx ~= nil and ctx.type or nil
    if workshopType == types.DEALER or workshopType == types.MOBILE then
        return 0
    end
    local level = 0
    if workshopType == types.OWN and ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.getStorekeeperLevel ~= nil then
        level = ADS_OwnWorkshop.getStorekeeperLevel(ctx)
    end
    if level <= 0 then
        M.collectServer(vehicle, consumableKey, liters)
        return 0
    end
    local rates = (getPrices().STOREKEEPER or {})[stream] or {}
    local rate = tonumber(rates[math.min(level, #rates)]) or 0
    local amount = roundMoney(liters * rate)
    changeBalance(vehicle:getOwnerFarmId(), amount)
    return amount
end

-- ----------------------------------------------------------
--                    CLIENT: CONFIRMATION
-- ----------------------------------------------------------

local function formatSignedMoney(amount, decimals)
    local text = g_i18n:formatMoney(math.abs(amount), decimals or 0, true, false)
    if amount > 0 then
        return "+" .. text
    elseif amount < 0 then
        return "-" .. text
    end
    return text
end

local function formatRate(rate)
    local amount = ADS_Units.convert(math.abs(rate), "price/l")
    local text = g_i18n:formatMoney(amount, 2, true, false)
        .. "/" .. ADS_Units.label("l", g_i18n:getText("ads_ws_liters_unit"))
    if rate > 0 then
        return "+" .. text
    elseif rate < 0 then
        return "-" .. text
    end
    return text
end

local function formatWasteVolume(stream, liters, nameKeys)
    return string.format("%s: %s", g_i18n:getText((nameKeys or STREAM_NAME_KEYS)[stream]),
        ADS_Units.format(liters, "l", g_i18n:getText("ads_ws_liters_unit"), 1))
end

-- The tank rows name coolant: "used fluids" would not tell it from oil.
local STATION_NAME_KEYS = {oil = STREAM_NAME_KEYS.oil, coolant = "ads_station_waste_coolant"}

--- Name, rate and settlement of a station quote as shown in its tank row.
function M.getStationQuoteLabels(quote)
    local tank = quote.lines[1].drums[1]
    return g_i18n:getText(STATION_NAME_KEYS[tank.stream]), formatRate(tank.rate), formatSignedMoney(quote.total)
end

function M.getStationQuoteText(quote)
    local tank = quote.lines[1].drums[1]
    return string.format(g_i18n:getText("ads_station_waste_confirm"),
        formatWasteVolume(tank.stream, tank.liters, STATION_NAME_KEYS),
        formatSignedMoney(quote.total))
end

function M.getStationResultText(success, total)
    if not success then return g_i18n:getText("ads_station_waste_failed") end
    return string.format(g_i18n:getText("ads_station_waste_done"), formatSignedMoney(total))
end

-- Physical pallets stay separate in the catalog so opening one never
-- selects other drums. Rates and part values come from the shared quote;
-- fractional pallet prices remain visible before whole-money settlement.
local function getItemIcon(object)
    return ADS_Inventory.getItemIcon(object) or FALLBACK_ICON
end

-- There are two waste streams. Keep the first drum's stream on the first
-- line even when several drums hold the same fluid.
local function formatWastePallet(quote, line)
    local first = line.drums[1]
    local liters, otherStream, otherLiters = first.liters, nil, 0
    for i = 2, #line.drums do
        local drum = line.drums[i]
        if drum.stream == first.stream then
            liters = liters + drum.liters
        else
            otherStream, otherLiters = drum.stream, otherLiters + drum.liters
        end
    end
    local detail = otherStream and formatWasteVolume(otherStream, otherLiters) or formatRate(first.rate)
    if M.isPurchasedPallet(line.wastePallet) and not keepsPurchasedDrums(quote, line.wastePallet, line.hasOtherContents) then
        detail = g_i18n:getText("ads_disposal_take_pallet") .. " · " .. detail
    end
    return formatWasteVolume(first.stream, liters), detail
end

local function buildCatalogRows(quote)
    local rows = {}
    for _, line in ipairs(quote.lines) do
        if line.triWall ~= nil then
            local pallet = line.triWall
            table.insert(rows, {object = pallet, kind = "parts", icon = getItemIcon(pallet),
                name = pallet.getFullName ~= nil and pallet:getFullName() or pallet:getName(),
                detail = "", price = formatSignedMoney(line.amount)})
        elseif line.part ~= nil and line.info.isUnpriced then
            local part = line.part
            table.insert(rows, {object = part, kind = "parts", icon = getItemIcon(part),
                name = part:getName(), detail = "", price = formatSignedMoney(line.amount)})
        elseif line.part ~= nil then
            local part, info = line.part, line.info
            local name = part:getName()
            local qualityKey
            if info.isCanister then
                if info.quality ~= nil and info.resource > 0 then
                    qualityKey = "ads_ws_quality_" .. string.lower(info.quality)
                end
            elseif info.tier ~= nil then
                qualityKey = "ads_spec_part_types_" .. string.lower(info.tier)
            end
            if qualityKey ~= nil then
                local suffix = " (" .. g_i18n:getText(qualityKey) .. ")"
                -- Older canisters include quality in their configured vehicle name.
                if string.sub(name, -#suffix) ~= suffix then name = name .. suffix end
            end
            if (info.count or 1) > 1 then name = name .. " x" .. tostring(info.count) end
            local detail = info.isCanister and string.format("%s / %s", ADS_Units.number(info.liters, "l", 1),
                ADS_Units.format(info.capacity, "l", g_i18n:getText("ads_ws_liters_unit"), 1)) or ""
            table.insert(rows, {object = part, kind = "parts", icon = getItemIcon(part),
                name = name, detail = detail, price = formatSignedMoney(line.amount)})
        elseif line.wastePallet ~= nil then
            local name, detail = formatWastePallet(quote, line)
            table.insert(rows, {object = line.wastePallet, kind = "fluids", icon = getItemIcon(line.wastePallet),
                name = name, detail = detail, price = formatSignedMoney(line.amount)})
        else
            for _, pallet in ipairs(line.items) do
                local liters = getPalletLiters(pallet)
                local amount = liters * line.rate
                table.insert(rows, {object = pallet, kind = "fluids", icon = getItemIcon(pallet),
                    name = formatWasteVolume(line.stream, liters),
                    detail = formatRate(line.rate), price = formatSignedMoney(amount, amount ~= math.floor(amount) and 2 or 0)})
            end
        end
    end
    table.sort(rows, function(a, b)
        if a.kind ~= b.kind then return a.kind < b.kind end
        if a.name ~= b.name then return a.name < b.name end
        return tostring(a.object.uniqueId or a.object) < tostring(b.object.uniqueId or b.object)
    end)
    return rows
end

local function sendRequest(pallet, action, expectedQuote, selection)
    if g_server ~= nil then
        if action == M.ACTION_PICKUP or action == M.ACTION_DISPOSE then
            M.pickupServer(pallet, nil, expectedQuote, selection)
        else
            M.deliverServer(pallet, nil, expectedQuote, selection)
        end
    elseif ADS_OilDispenserEvent ~= nil then
        ADS_OilDispenserEvent.sendUsedFluidsRequest(pallet, action == M.ACTION_DELIVER, expectedQuote, selection)
    end
end

--- Client: one item catalog/cart for dealer delivery and collection.
--- Only the opening object starts selected; the server validates the final
--- explicit selection against the quote last shown in the cart.
function M.showActionDialog(pallet)
    local action = M.getPartAction(pallet) or M.getPalletAction(pallet)
    if action == nil or ADS_DisposalDialog == nil then return end
    local isPickup = action ~= M.ACTION_DELIVER
    local getQuote = isPickup and M.getPickupQuote or M.getDeliveryQuote
    local quote = getQuote(pallet)
    if quote == nil then return end
    ADS_DisposalDialog.show({
        anchor = pallet,
        -- At a tri-wall pallet every part inside starts in the cart.
        selectAll = isPartsPallet(pallet),
        isPickup = isPickup,
        items = buildCatalogRows(quote),
        getItems = function()
            local currentQuote = getQuote(pallet)
            return currentQuote ~= nil and buildCatalogRows(currentQuote) or {}
        end,
        title = g_i18n:getText(isPickup and "ads_used_fluids_pickup_title" or "ads_used_fluids_deliver_title"),
        context = isPickup and string.format(g_i18n:getText("ads_used_fluids_pickup_question"), getPickupPricePenalty() * 100)
            or g_i18n:getText("ads_used_fluids_deliver_question"),
        quoteSelection = function(selection)
            local selectedQuote = getQuote(pallet, selection)
            if selectedQuote == nil then return nil end
            return {signature = M.getQuoteSignature(selectedQuote), pickupLoss = selectedQuote.pickupLoss,
                summary = {total = formatSignedMoney(selectedQuote.total), income = formatSignedMoney(selectedQuote.income),
                    expense = formatSignedMoney(selectedQuote.expense),
                    loss = formatSignedMoney(-selectedQuote.pickupLoss)}}
        end,
        callback = function(selection, expectedQuote)
            if isValidVehicle(pallet) then sendRequest(pallet, action, expectedQuote, selection) end
        end
    })
end

--- Mission teardown: loads in flight end with the mission.
function M.reset()
    M.pendingSpawns = {}
end

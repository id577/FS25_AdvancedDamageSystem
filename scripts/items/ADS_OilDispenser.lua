-- ==========================================================
--  ADS oil dispenser trolley + barrel pallets + dispensing gun
--
--  ADS_OilBarrels        shared logic: labels, colliders, pairing a barrel
--                        pallet with a trolley ("put drum on trolley" /
--                        "put drum on pallet" activatable on R),
--                        the server actions, and pouring from
--                        the gun into vehicles and other stations' supply tanks.
--                        Flow presets belong to the local player per fluid.
--                        Only the server applies the requested step to a pour.
--                        Remote presses are ordered per gun and connection.
--                        Losing the owner connection stops flow before debit.
--                        The standard FD-200 meters AC pump runs. Its optional
--                        DC pump draws only for actual throughput, including
--                        spills. Only the automatic charger draws from the cord.
--                        Overflow keeps drawing fluid and cost while the
--                        gun display only streams changes and join updates.
--                        The same transfer is offered to the player pushing
--                        the trolley (entered): ACTIVATE_OBJECT (R, as on
--                        foot). The driver card shows the destination icon
--                        and the contents of the selected drum.
--  ADS_OilDispenser      vehicle specialization of the trolleys: the oil dispenser
--                        and the plain drum trolley DT-200 (objects/drumTrolley),
--                        which has no pump, hose or gun. Carries one
--                        drum (spec.drum, as on a pallet: present, taped,
--                        origin, paint) with its fluid in the 200 l fill unit.
--                        An emptied drum stays on it, marked EMPTY. The pump box
--                        display shows the litres left (LITRE METER).
--                        The DC option stores Ah independently of the drum.
--                        The server retains the restart lock after depletion until
--                        enough usable charge returns. The LED gauge and info box
--                        share one replicated state, including on parked carts.
--  (ADS_BarrelPallet lives in ADS_BarrelPallet.lua, the gun hand tool in
--   ADS_OilGunHandTool.lua, the network event in events/ADS_OilDispenserEvent.lua.)
--
--  Every drum is moved whole and on its own, so fluids can be mixed freely on
--  a pallet; drums with a mounted LP-200 stay. The player chooses the drum and
--  the place:
--   * on foot by a click on its in-world point (getPointTransfer, drawn by
--     ADS_ServicePointHud); a filled drum can also be swapped with the empty
--     one on the trolley. R without aiming takes the last filled drum, or the
--     last empty one, and puts a drum on the first vacant place.
--   * while pushing, R moves the drum or uses the place nearest to the trolley.
--     DRUM_TROLLEY.SWITCH_MARGIN keeps the choice from flickering.
--   * on foot, a click on the point of the trolley's own drum lets the player
--     choose a spot on the ground (ADS_DrumPlacement). The drum becomes a loose
--     drum there.
--  An empty drum on the trolley is swapped with a filled one by R when the
--  pallet has no vacant place. The purchased painted drums move like any other
--  and bring their paint, also with used fluids in them. A loose drum without
--  a pallet is loaded the same way. The on-foot transfer yields R while the
--  player carries or targets an item for the hands, a pump included.
--  The drum's fluid and quality are the fill type (ADS_<FLUID>_<TIER>), so the
--  vanilla fill unit handles saving and multiplayer sync. Pouring rules
--  (applicability, MAX level, engine off) are shared with the canisters via
--  ADS_Canisters.getPourBlockReason. HVLP hydraulic oil serves only separate work
--  hydraulics; at a shared circuit the gun refuses it with its own message
--  (GUN_FEEDBACK.SHARED_HYDRAULIC) and the hint line names the oil to use.
--  A used fluid in the trolley's drum goes into drums and canisters only,
--  never into a vehicle. Its pour streams the visual key (motorOil / coolant).
--  ADS_ServiceMaterial transfers unspent drum cost with the fluid; manual
--  pouring uses the canister history path and the same daily grouping.
--  The same periodic activatable scan includes parts: dealer handover with
--  used fluids, or discounted collection (ADS_UsedFluids). Handover actions
--  require the item under the player's crosshair, using vanilla targeting.
--  ADS_PlayerInput owns G for sales, waste collection and empty-base disposal;
--  these actions never enter the vanilla R activatable list, leaving part
--  extraction and grip available on the same target.
--  The automatic used fluids pallets (ADS_UsedFluids) are barrel pallets too,
--  but have no separate drums and never pair with a trolley.
-- ==========================================================

ADS_OilBarrels = ADS_OilBarrels or {}
local M = ADS_OilBarrels

M.MOD_NAME = g_currentModName
M.DISPENSER_SPEC = "spec_" .. g_currentModName .. ".adsOilDispenser"
M.PALLET_SPEC = "spec_" .. g_currentModName .. ".adsBarrelPallet"
M.GUN_SPEC = "spec_" .. g_currentModName .. ".adsOilGunHandTool"

M.LITERS_PER_BARREL = 200
M.PLAYER_RANGE = 3.0        -- player -> pallet root, metres
M.LOAD_RANGE = 3.0          -- pallet root -> trolley root (horizontal), metres
M.SERVER_RANGE_MARGIN = 1.5 -- extra tolerance for the server check
M.UPDATE_INTERVAL = 250     -- ms between client pairing scans
local EPSILON = 0.01
M.MIN_DISPENSABLE_LITERS = EPSILON -- shared with the station holder's empty-tank warning

-- Pairing modes of the activatable
M.MODE_LOAD = 1   -- pallet -> trolley without a drum, or in exchange for its empty drum
M.MODE_UNLOAD = 2 -- trolley -> pallet with a vacant place
M.MODE_REMOVE = 3 -- empty part pallet, or pallet without drums and no trolley nearby, is removed
M.MODE_USED_FLUIDS = 4 -- filled used fluids pallet: dealer pickup or delivery (ADS_UsedFluids)
M.MODE_PART = 5 -- part: dealer delivery or discounted collection
M.MODE_GROUND = 6 -- trolley -> ground

-- fill type prefix -> label key prefix (label nodes are named "..._label_<key>")
-- Waste drums have no quality tier: the key carries "_waste" as one, so
-- ADS_USED_OIL gives label "..._label_used_oil_waste" and paint "..._drum_used_oil".
M.LABEL_PREFIXES = {
    { prefix = "ADS_MOTOR_OIL_", key = "motor_oil_" },
    { prefix = "ADS_UTTO_OIL_", key = "transmission_oil_" },
    { prefix = "ADS_HYDRAULIC_OIL_", key = "hydraulic_oil_" },
    { prefix = "ADS_GEAR_OIL_", key = "gear_oil_" },
    { prefix = "ADS_COOLANT_", key = "coolant_" },
    { prefix = "ADS_USED_OIL", key = "used_oil_waste" },
    { prefix = "ADS_USED_COOLANT", key = "used_coolant_waste" }
}

-- Server feedback for the gun, shown to the pouring player.
M.GUN_FEEDBACK = {
    BATTERY_EMPTY = 0,
    NO_BARREL = 1,
    BARREL_EMPTIED = 2,
    NO_VEHICLE = 3,
    NOT_APPLICABLE = 4,
    ALREADY_MAX = 5,
    REACHED_MAX = 6,
    ENGINE_RUNNING = 7,
    CONTRACT_LOCKED = 8,
    SHARED_HYDRAULIC = 9,
    OVERFLOW = 10,
    SKID_TANK_EMPTY = 11,
    DRUM_FULL = 12,
    DRUM_MISMATCH = 13,
    HANDOVER_CHANGED = 14, -- dealer handover refused, see ADS_UsedFluids
    NO_POWER = 15 -- the trolley's pump is not plugged in, see ADS_MainsCord
}

local GUN_FEEDBACK_TEXT_KEYS = {
    [M.GUN_FEEDBACK.BATTERY_EMPTY] = "ads_pump_batteryEmpty",
    [M.GUN_FEEDBACK.NO_BARREL] = "ads_oil_gun_no_barrel",
    [M.GUN_FEEDBACK.BARREL_EMPTIED] = "ads_oil_gun_barrel_emptied",
    [M.GUN_FEEDBACK.NO_VEHICLE] = "ads_canister_pour_no_vehicle",
    [M.GUN_FEEDBACK.NOT_APPLICABLE] = "ads_canister_pour_not_applicable",
    [M.GUN_FEEDBACK.ALREADY_MAX] = "ads_canister_pour_already_max",
    [M.GUN_FEEDBACK.REACHED_MAX] = "ads_canister_pour_reached_max",
    [M.GUN_FEEDBACK.ENGINE_RUNNING] = "ads_canister_pour_engine_running",
    [M.GUN_FEEDBACK.CONTRACT_LOCKED] = "ads_ws_error_contractNotAuthorized",
    [M.GUN_FEEDBACK.SHARED_HYDRAULIC] = "ads_canister_pour_shared_hydraulic",
    [M.GUN_FEEDBACK.OVERFLOW] = "ads_canister_pour_overflow",
    [M.GUN_FEEDBACK.SKID_TANK_EMPTY] = "ads_skid_gun_tank_empty",
    [M.GUN_FEEDBACK.DRUM_FULL] = "ads_waste_pump_full",
    [M.GUN_FEEDBACK.DRUM_MISMATCH] = "ads_drum_pump_mismatch",
    [M.GUN_FEEDBACK.HANDOVER_CHANGED] = "ads_disposal_quote_changed",
    [M.GUN_FEEDBACK.NO_POWER] = "ads_pump_noPower"
}

local DEFAULT_GUN_POUR_LITERS_PER_SECOND = 1.5

M.pallets = M.pallets or {}
M.dispensers = M.dispensers or {}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function isValidVehicle(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting and not vehicle.markedForDeletion
end

local function getHandToolSetting(name, default)
    local handTools = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    local value = handTools ~= nil and handTools[name] or nil
    if value == nil then
        return default
    end
    return value
end

function M.getLabelKey(fillTypeIndex)
    if fillTypeIndex == nil or g_fillTypeManager == nil then
        return nil
    end
    local name = g_fillTypeManager:getFillTypeNameByIndex(fillTypeIndex)
    if name == nil then
        return nil
    end
    for _, entry in ipairs(M.LABEL_PREFIXES) do
        if string.sub(name, 1, #entry.prefix) == entry.prefix then
            return entry.key .. string.lower(string.sub(name, #entry.prefix + 1))
        end
    end
    return nil
end

local function endsWith(name, suffix)
    return suffix ~= nil and string.sub(name, -#suffix) == suffix
end

--- Among the children of labelsNode shows the label "..._label_<fluid>_<tier>" and the
--- drum paint variant "..._drum_<fluid>" of the given key; hides everything else.
function M.setLabels(labelsNode, key, visible, paint)
    if labelsNode == nil or labelsNode == 0 then
        return
    end
    local labelSuffix = nil
    if key ~= nil then
        labelSuffix = "_label_" .. key
        paint = paint or string.gsub(key, "_[a-z]+$", "")   -- strip the quality tier
    end
    local drumSuffix = paint ~= nil and "_drum_" .. paint or nil
    for i = 0, getNumOfChildren(labelsNode) - 1 do
        local child = getChildAt(labelsNode, i)
        local name = getName(child)
        setVisibility(child, visible and (endsWith(name, labelSuffix) or endsWith(name, drumSuffix)))
    end
end

--- Handwritten contents label of a drum (EMPTY without a fill type). isTrolley
--- selects the strip shaped for the oil dispenser drum.
function M.setTape(entry, labelsNode, visible, fillType, isTrolley)
    if ADS_Canisters == nil or ADS_Canisters.applyDrumTape == nil or ADS_Utils == nil or ADS_Utils.isHeadlessServer() then
        return
    end
    ADS_Canisters.applyDrumTape(entry, labelsNode, visible == true, fillType,
        isTrolley and ADS_Canisters.DRUM_TAPE_TROLLEY or ADS_Canisters.DRUM_TAPE_PALLET)
end

--- entry = { collision = node, colGroup, colMask, colEnabled }
function M.initCollision(entry)
    if entry.collision ~= nil and entry.collision ~= 0 then
        entry.colGroup = getCollisionFilterGroup ~= nil and getCollisionFilterGroup(entry.collision) or nil
        entry.colMask = getCollisionFilterMask(entry.collision)
        entry.colEnabled = true
    end
end

function M.setCollisionEnabled(entry, enabled)
    if entry.collision == nil or entry.collision == 0 or entry.colEnabled == enabled then
        return
    end
    entry.colEnabled = enabled
    if enabled then
        if entry.colGroup ~= nil and setCollisionFilterGroup ~= nil then
            setCollisionFilterGroup(entry.collision, entry.colGroup)
        end
        setCollisionFilterMask(entry.collision, entry.colMask)
    else
        if setCollisionFilterGroup ~= nil then
            setCollisionFilterGroup(entry.collision, 0)
        end
        setCollisionFilterMask(entry.collision, 0)
    end
end

local function getRootPosition(vehicle)
    local node = vehicle.rootNode or (vehicle.components ~= nil and vehicle.components[1] ~= nil and vehicle.components[1].node)
    if node == nil or node == 0 then
        return nil
    end
    return getWorldTranslation(node)
end

local function horizontalDistance(ax, az, bx, bz)
    return MathUtil.vector2Length(ax - bx, az - bz)
end

local function getPlayerPosition(player)
    if player == nil then
        return nil
    end
    if player.getPosition ~= nil then
        local x, y, z = player:getPosition()
        if x ~= nil then
            return x, y, z
        end
    end
    if player.rootNode ~= nil and player.rootNode ~= 0 then
        return getWorldTranslation(player.rootNode)
    end
    return nil
end

function M.getPalletLiters(pallet)
    return ADS_BarrelPallet.getTotalLiters(pallet)
end

--- Shared eligibility for the removal prompt and the server request.
function M.isEmptyPallet(pallet)
    if not isValidVehicle(pallet) then
        return false
    end
    if pallet[M.PALLET_SPEC] ~= nil then
        -- Empty drums are reusable: only a pallet without any drum is removed.
        if ADS_BarrelPallet.getDrums(pallet) ~= nil then return ADS_BarrelPallet.getBarrelCount(pallet) == 0 end
        return M.getPalletLiters(pallet) < EPSILON
    end
    return ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isEmptyPallet(pallet)
end

function M.getDispenserLiters(trolley)
    local spec = trolley[M.DISPENSER_SPEC]
    return trolley:getFillUnitFillLevel(spec ~= nil and spec.fillUnitIndex or 1) or 0
end

--- Fill type, litres and ADS fluid info of the drum on the trolley.
function M.getTrolleyFluid(trolley)
    if not isValidVehicle(trolley) or trolley[M.DISPENSER_SPEC] == nil then
        return nil, 0, nil
    end
    local fillUnitIndex = trolley[M.DISPENSER_SPEC].fillUnitIndex
    local liters = trolley:getFillUnitFillLevel(fillUnitIndex) or 0
    local fillTypeIndex = trolley:getFillUnitFillType(fillUnitIndex)
    local info = ADS_Canisters ~= nil and ADS_Canisters.getFluidInfo(fillTypeIndex) or nil
    return fillTypeIndex, liters, info
end

--- True while a drum stands on the trolley, an empty one included.
function M.hasTrolleyDrum(trolley)
    local spec = isValidVehicle(trolley) and trolley[M.DISPENSER_SPEC] or nil
    return spec ~= nil and spec.drum ~= nil and spec.drum.present
end

-- This drum can go on the trolley: no pump on it, a fluid the trolley accepts.
local function canTakeBarrel(pallet, trolley, index)
    local drum = ADS_BarrelPallet.getDrums(pallet)[index]
    if drum == nil or not drum.present or drum.isBeingTaken or ADS_BarrelPallet.hasPump(pallet, index) then return false end
    local fillType = ADS_BarrelPallet.getDrumFillType(pallet, index)
    return fillType == nil or trolley:getFillUnitSupportsFillType(trolley[M.DISPENSER_SPEC].fillUnitIndex, fillType)
end

-- Place of the drum the trolley takes without a choice of the player: the last
-- filled drum, otherwise the last empty one (unless only filled drums are asked for).
local function getNextBarrel(pallet, trolley, onlyFilled)
    local emptyIndex = nil
    for index = #ADS_BarrelPallet.getDrums(pallet), 1, -1 do
        if canTakeBarrel(pallet, trolley, index) then
            if ADS_BarrelPallet.getDrumFillType(pallet, index) ~= nil then return index end
            emptyIndex = emptyIndex or index
        end
    end
    return not onlyFilled and emptyIndex or nil
end

-- A drum pallet (or loose drum) in the world, not one carried in the hands.
local function hasDrumPlaces(pallet)
    return isValidVehicle(pallet) and pallet[M.PALLET_SPEC] ~= nil and ADS_BarrelPallet.getDrums(pallet) ~= nil
        and not ADS_Canisters.isParked(pallet)
end

local function canAccess(vehicle)
    local accessHandler = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if accessHandler ~= nil and accessHandler.canPlayerAccess ~= nil then
        return ADS_Workshop.canUseServiceTools(vehicle, g_localPlayer)
    end
    return true
end

-- ==========================================================
--                     TRANSFER RULES
-- ==========================================================

--- The trolley's drum goes on any vacant place, whatever the other drums hold:
--- the given one, or the first. Returns the place as the second result.
function M.canUnloadToPallet(pallet, trolley, place)
    if not M.hasTrolleyDrum(trolley) or not hasDrumPlaces(pallet) then return false end
    local index = place or ADS_BarrelPallet.getVacantPlace(pallet)
    local drum = index ~= nil and ADS_BarrelPallet.getDrums(pallet)[index] or nil
    if drum == nil or drum.present then return false end
    local fillTypeIndex, liters = M.getTrolleyFluid(trolley)
    if liters >= EPSILON and not pallet:getFillUnitSupportsFillType(index, fillTypeIndex) then return false end
    return true, index
end

--- A trolley without a drum takes any drum. An empty drum on the trolley is only
--- swapped for a filled one; without a chosen place only when the pallet has no
--- place to put it first. Returns the drum's place as the second result.
function M.canLoadFromPallet(pallet, trolley, place)
    if not hasDrumPlaces(pallet) or M.getDispenserLiters(trolley) >= EPSILON then return false end
    local isSwap = M.hasTrolleyDrum(trolley)
    if place ~= nil then
        if not canTakeBarrel(pallet, trolley, place)
            or isSwap and ADS_BarrelPallet.getDrumFillType(pallet, place) == nil then return false end
        return true, place
    end
    if isSwap and ADS_BarrelPallet.getVacantPlace(pallet) ~= nil then return false end
    local index = getNextBarrel(pallet, trolley, isSwap)
    return index ~= nil, index
end

-- ----------------------------------------------------------
--                    TROLLEY AND HANDS
-- ----------------------------------------------------------
-- A light drum goes between the trolley and the hands without standing on the
-- ground first. Requests come through ADS_BarrelPallet.requestDrum.

-- Height of the drum's lid above its base [m]: what the hands reach for.
local DRUM_GRIP_HEIGHT = 0.9

function M.isTrolley(vehicle)
    return isValidVehicle(vehicle) and vehicle[M.DISPENSER_SPEC] ~= nil
end

local function canReachTrolleyDrum(trolley, player, tolerance)
    local spec = trolley[M.DISPENSER_SPEC]
    if spec.barrelNode == nil or spec.isUnloading or ADS_Canisters.isParked(trolley) then return false end
    local x, y, z = localToWorld(spec.barrelNode, 0, DRUM_GRIP_HEIGHT, 0)
    return ADS_BarrelPallet.canReachPoint(trolley, x, y, z, player, tolerance)
end

--- The player can take the trolley's light drum into free hands.
function M.canTakeTrolleyDrum(trolley, player, tolerance)
    if not M.hasTrolleyDrum(trolley) then return false end
    local fillType, liters = M.getTrolleyFluid(trolley)
    return ADS_BarrelPallet.isLightLoad(fillType, liters) and canReachTrolleyDrum(trolley, player, tolerance)
        and ADS_Canisters.canTakeIntoHands(player)
end

--- The held drum and its hand tool when it fits on this empty trolley, or nil.
function M.canPlaceOnTrolley(trolley, player, tolerance)
    if M.hasTrolleyDrum(trolley) or not canReachTrolleyDrum(trolley, player, tolerance) then return nil end
    local drum, handTool = ADS_BarrelPallet.getHeldDrum(player)
    if drum == nil then return nil end
    local fillType = ADS_BarrelPallet.getDrumFillType(drum, 1)
    if fillType ~= nil and not trolley:getFillUnitSupportsFillType(trolley[M.DISPENSER_SPEC].fillUnitIndex, fillType) then return nil end
    return drum, handTool
end

--- The trolley holds a drum that can be set on the ground now.
function M.canChooseGround(trolley)
    return M.hasTrolleyDrum(trolley) and not trolley[M.DISPENSER_SPEC].isUnloading and not ADS_Canisters.isParked(trolley)
        and canAccess(trolley) and trolley:getLastSpeed() <= ADS_Config.HAND_TOOLS.DRUM_TROLLEY.GROUND_MAX_SPEED
end

--- Floor height where the trolley's drum can stand at x, z, or nil and the reason.
--- tolerance: extra range for the server, whose trolley may stand a little elsewhere.
function M.getGroundFloor(trolley, x, z, tolerance)
    local config = ADS_Config.HAND_TOOLS.DRUM_TROLLEY
    local tx, ty, tz = getWorldTranslation(trolley.rootNode)
    if not (horizontalDistance(x, z, tx, tz) <= config.GROUND_RANGE + 0.01 + (tolerance or 0)) then return nil, "range" end
    local lx, _, lz = worldToLocal(trolley.rootNode, x, ty, z)
    local drum, size = config.DRUM_HALF_EXTENTS, config.TROLLEY_HALF_SIZE
    if math.abs(lx) < size[1] + drum[1] and math.abs(lz) < size[2] + drum[3] then return nil, "trolley" end
    return ADS_UsedFluids.getFreeFloor(trolley, x, z, drum)
end

--- MODE_LOAD / MODE_UNLOAD for this pallet and trolley, or nil.
function M.getTransferMode(pallet, trolley)
    if M.canUnloadToPallet(pallet, trolley) then return M.MODE_UNLOAD end
    return M.canLoadFromPallet(pallet, trolley) and M.MODE_LOAD or nil
end

--- What the nearest trolley can do at this place of the pallet: its mode and the
--- trolley, or nil without a trolley in loading range.
function M.getPointTransfer(pallet, place)
    if not hasDrumPlaces(pallet) then return nil end
    local x, _, z = getRootPosition(pallet)
    local bestMode, bestTrolley, bestDistance = nil, nil, M.LOAD_RANGE
    for trolley in pairs(M.dispensers) do
        local tx, _, tz = nil, nil, nil
        if isValidVehicle(trolley) then tx, _, tz = getRootPosition(trolley) end
        local distance = tx ~= nil and horizontalDistance(x, z, tx, tz) or math.huge
        if distance <= bestDistance and canAccess(trolley) and canAccess(pallet) then
            local mode = M.canUnloadToPallet(pallet, trolley, place) and M.MODE_UNLOAD
                or M.canLoadFromPallet(pallet, trolley, place) and M.MODE_LOAD or nil
            if mode ~= nil then bestMode, bestTrolley, bestDistance = mode, trolley, distance end
        end
    end
    return bestMode, bestTrolley
end

--- Fill type and litres the transfer at this place moves.
function M.getTransferContents(pallet, trolley, mode, place)
    if mode == M.MODE_UNLOAD or mode == M.MODE_GROUND then
        local fillType, liters = M.getTrolleyFluid(trolley)
        return liters >= EPSILON and fillType or nil, liters
    end
    return ADS_BarrelPallet.getDrumFillType(pallet, place), ADS_BarrelPallet.getDrumLiters(pallet, place)
end

--- "Motor oil Original, 140 l", or the name of an empty drum.
function M.getDrumText(fillType, liters, separator)
    if fillType == nil then return g_i18n:getText("ads_waste_drum_name") end
    local title = g_fillTypeManager:getFillTypeTitleByIndex(fillType) or ""
    local isMetric = ADS_Units.isMetric()
    -- Preserve the whole-litre label for a nearly empty drum in metric mode.
    local amount = isMetric and math.max(math.floor(liters + 0.5), 1) or liters
    return title .. (separator or ", ") .. ADS_Units.volume(amount, isMetric and 0 or 1)
end

-- ==========================================================
--                    REGISTRY + CLIENT PAIRING
-- ==========================================================

function M.register(list, vehicle)
    list[vehicle] = true
    if g_currentMission ~= nil and not M.updateableAdded and g_client ~= nil then
        g_currentMission:addUpdateable(M)
        M.updateableAdded = true
    end
end

function M.unregister(list, vehicle)
    list[vehicle] = nil
    if M.candidatePallet == vehicle or M.candidateTrolley == vehicle then
        M.setCandidate(nil, nil, nil)
    end
    if next(M.pallets) == nil and next(M.dispensers) == nil and M.updateableAdded then
        M.setCandidate(nil, nil, nil)
        if g_currentMission ~= nil then
            g_currentMission:removeUpdateable(M)
        end
        M.updateableAdded = false
    end
end

local function hasFreeHands(player)
    return not (player.getAreHandsHoldingObject ~= nil and player:getAreHandsHoldingObject())
        and not (player.getIsHoldingHandTool ~= nil and player:getIsHoldingHandTool())
end

-- Reuse the game's cached look target for small parts and heavy waste drums
-- alike; unlike hand pickup targeting, this does not depend on item weight.
local function getLookTarget(player)
    if player == nil or player.targeter == nil or PlayerInputComponent == nil or g_currentMission == nil then
        return nil
    end
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    if node == nil or node == 0 then return nil end
    return g_currentMission:getNodeObject(node)
end

--- Finds a nearby pallet action: drum transfer, or removal of an empty base.
--- Trolleys only affect barrel pallets; empty part pallets can always be removed.
function M.findCandidate()
    local player = g_localPlayer
    if player == nil then
        return nil, nil, nil
    end
    if player.getIsInVehicle ~= nil and player:getIsInVehicle() then
        return nil, nil, nil
    end
    local px, py, pz = getPlayerPosition(player)
    if px == nil then
        return nil, nil, nil
    end

    local bestPallet, bestTrolley, bestMode, bestDistance = nil, nil, nil, math.huge
    local lookTarget = getLookTarget(player)
    for pallet in pairs(M.pallets) do
        if isValidVehicle(pallet) and canAccess(pallet) then
            local x, y, z = getRootPosition(pallet)
            if x ~= nil then
                local distance = MathUtil.vector3Length(px - x, py - y, pz - z)
                if distance <= M.PLAYER_RANGE and distance < bestDistance then
                    local trolley, mode, trolleyDistance = nil, nil, math.huge
                    if ADS_Canisters.isParked(pallet) then
                        mode = nil -- carried in the hands or stored
                    elseif pallet[M.PALLET_SPEC] ~= nil then
                        local hasTrolleyNearby = false
                        for candidate in pairs(M.dispensers) do
                            if isValidVehicle(candidate) then
                                local tx, _, tz = getRootPosition(candidate)
                                if tx ~= nil then
                                    local d = horizontalDistance(x, z, tx, tz)
                                    if d <= M.LOAD_RANGE then
                                        hasTrolleyNearby = true
                                        if d < trolleyDistance and canAccess(candidate) then
                                            local candidateMode = M.getTransferMode(pallet, candidate)
                                            if candidateMode ~= nil then
                                                trolley, mode, trolleyDistance = candidate, candidateMode, d
                                            end
                                        end
                                    end
                                end
                            end
                        end
                        if trolley == nil then
                            -- Automatic waste pallets never pair with a trolley,
                            -- so a trolley nearby does not hide their action.
                            if ADS_UsedFluids ~= nil and ADS_UsedFluids.getPalletAction(pallet) ~= nil then
                                if pallet == lookTarget then mode = M.MODE_USED_FLUIDS end
                            elseif not hasTrolleyNearby and M.isEmptyPallet(pallet) then
                                mode = M.MODE_REMOVE
                            end
                        end
                    elseif ADS_DrainPan ~= nil and ADS_DrainPan.isPan(pallet)
                        or ADS_Canisters.isWasteCanister(pallet) then
                        if pallet == lookTarget and hasFreeHands(player) and ADS_UsedFluids ~= nil
                            and ADS_UsedFluids.getPalletAction(pallet) ~= nil then
                            mode = M.MODE_USED_FLUIDS
                        end
                    elseif pallet == lookTarget and hasFreeHands(player)
                        and ADS_UsedFluids ~= nil and ADS_UsedFluids.getPartAction(pallet) ~= nil then
                        mode = M.MODE_PART
                    elseif M.isEmptyPallet(pallet) then
                        mode = M.MODE_REMOVE
                    end
                    if mode ~= nil then
                        bestPallet, bestTrolley, bestMode, bestDistance = pallet, trolley, mode, distance
                    end
                end
            end
        end
    end
    return bestPallet, bestTrolley, bestMode
end

function M.setCandidate(pallet, trolley, mode)
    M.candidatePallet = pallet
    M.candidateTrolley = trolley
    M.candidateMode = mode
    M.candidateUsedFluidsAction = nil -- belongs to the previous pallet; the scan sets it again
    local system = g_currentMission ~= nil and g_currentMission.activatableObjectsSystem or nil
    if system == nil then
        return
    end
    if pallet ~= nil and (mode == M.MODE_LOAD or mode == M.MODE_UNLOAD) then
        if not M.activatableAdded then
            system:addActivatable(M.activatable)
            M.activatableAdded = true
        end
    elseif M.activatableAdded then
        system:removeActivatable(M.activatable)
        M.activatableAdded = false
    end
end

function M:update(dt)
    M.scanTimer = (M.scanTimer or 0) - dt
    if M.scanTimer > 0 then
        return
    end
    M.scanTimer = M.UPDATE_INTERVAL
    local pallet, trolley, mode = M.findCandidate()
    if pallet ~= M.candidatePallet or trolley ~= M.candidateTrolley or mode ~= M.candidateMode then
        M.setCandidate(pallet, trolley, mode)
    end
    -- The prompt text of a used fluids pallet reads this every frame; the
    -- dealer zone lookup behind it runs only with the scan.
    -- Drums with waste go on the trolley (R) and to the dealer (G).
    local isDrumTransfer = mode == M.MODE_LOAD or mode == M.MODE_UNLOAD
    M.candidateUsedFluidsAction = (mode == M.MODE_USED_FLUIDS or isDrumTransfer and ADS_UsedFluids ~= nil)
        and ADS_UsedFluids.getPalletAction(pallet) or nil
    M.candidatePartAction = mode == M.MODE_PART and ADS_UsedFluids.getPartAction(pallet) or nil
end

-- activatable shown by the vanilla activatable system ("press R to ...")
M.activatable = M.activatable or {}
M.activatable.activateText = "Put drum on trolley"

local ACTIVATE_TEXT_KEYS = {
    [M.MODE_LOAD] = "ads_barrel_load_action",
    [M.MODE_UNLOAD] = "ads_barrel_unload_action"
}

local HANDOVER_TEXT_KEYS = {
    pickup = "ads_used_fluids_pickup_action",
    deliver = "ads_used_fluids_deliver_action"
}

local function isTrolleyFreeMode(mode)
    return mode == M.MODE_REMOVE or mode == M.MODE_USED_FLUIDS or mode == M.MODE_PART
end

-- Mode of the G action: a waste pallet paired with a trolley keeps its handover.
local function getHandoverMode()
    if (M.candidateMode == M.MODE_LOAD or M.candidateMode == M.MODE_UNLOAD) and M.candidateUsedFluidsAction ~= nil
        and getLookTarget(g_localPlayer) == M.candidatePallet then return M.MODE_USED_FLUIDS end
    return M.candidateMode
end

local function isCandidateValid()
    local mode = M.candidateMode
    if mode == nil or not isValidVehicle(M.candidatePallet) then
        return false
    end
    -- Looking away hides the prompt and rejects an outdated activation even
    -- before the next pairing scan. Reading the vanilla target is cheap.
    if (mode == M.MODE_USED_FLUIDS or mode == M.MODE_PART)
        and getLookTarget(g_localPlayer) ~= M.candidatePallet then return false end
    return isTrolleyFreeMode(mode) or isValidVehicle(M.candidateTrolley)
end

function M.activatable:getIsActivatable()
    if ADS_PlayerInput ~= nil and ADS_PlayerInput.ownsGripInput() then return false end
    local key = ACTIVATE_TEXT_KEYS[M.candidateMode]
    if key == nil or not isCandidateValid() then return false end
    self.activateText = g_i18n:getText(key)
    return true
end

function M.activatable:getDistance(x, y, z)
    if isValidVehicle(M.candidatePallet) then
        local px, py, pz = getRootPosition(M.candidatePallet)
        if px ~= nil then
            return MathUtil.vector3Length(x - px, y - py, z - pz)
        end
    end
    return math.huge
end

function M.activatable:run()
    if not self:getIsActivatable() then return end
    M.requestTransfer(M.candidatePallet, M.candidateTrolley, M.candidateMode, nil)
end

--- Client: move a drum on foot, at the chosen place or (nil) without a choice.
function M.requestTransfer(pallet, trolley, mode, place)
    local isUnload = mode == M.MODE_UNLOAD
    if g_server ~= nil then
        M.transferBarrelServer(pallet, trolley, isUnload, nil, place)
    else
        ADS_OilDispenserEvent.sendBarrelTransfer(pallet, trolley, isUnload, place)
    end
    M.scanTimer = 0
end

--- Client: set the trolley's drum on the ground at x, z.
function M.requestGroundUnload(trolley, x, z)
    if g_server ~= nil then
        M.unloadToGroundServer(trolley, x, z, nil)
    else
        ADS_OilDispenserEvent.sendGroundUnload(trolley, x, z)
    end
    M.scanTimer = 0
end

-- ==========================================================
--                DRIVER MODE (player pushes the trolley)
-- ==========================================================

--- The drum or the vacant place nearest to the trolley within loading range:
--- pallet, mode (MODE_LOAD / MODE_UNLOAD) and place. The current choice stays
--- until another one is nearer by DRUM_TROLLEY.SWITCH_MARGIN.
function M.findDriverCandidate(trolley, currentPallet, currentPlace)
    if not isValidVehicle(trolley) or trolley[M.DISPENSER_SPEC] == nil or not canAccess(trolley) then
        return nil, nil, nil
    end
    local tx, _, tz = getRootPosition(trolley)
    if tx == nil then
        return nil, nil, nil
    end
    local bestPallet, bestMode, bestPlace, bestDistance = nil, nil, nil, math.huge
    for pallet in pairs(M.pallets) do
        if hasDrumPlaces(pallet) and canAccess(pallet) then
            local x, _, z = getRootPosition(pallet)
            local mode = horizontalDistance(x, z, tx, tz) <= M.LOAD_RANGE and M.getTransferMode(pallet, trolley) or nil
            if mode ~= nil then
                local isPossible = mode == M.MODE_UNLOAD and M.canUnloadToPallet or M.canLoadFromPallet
                for place, socket in ipairs(ADS_BarrelPallet.getPumpSockets(pallet) or {}) do
                    if isPossible(pallet, trolley, place) then
                        local px, _, pz = getWorldTranslation(socket.placeNode)
                        local distance = horizontalDistance(px, pz, tx, tz)
                        if pallet == currentPallet and place == currentPlace then
                            distance = distance - ADS_Config.HAND_TOOLS.DRUM_TROLLEY.SWITCH_MARGIN
                        end
                        if distance < bestDistance then
                            bestPallet, bestMode, bestPlace, bestDistance = pallet, mode, place, distance
                        end
                    end
                end
            end
        end
    end
    return bestPallet, bestMode, bestPlace
end

function M.getDriverActionText(mode)
    local key = ACTIVATE_TEXT_KEYS[mode]
    return key ~= nil and g_i18n:getText(key) or nil
end

--- Submit the active binding each frame. Only rebuild the localized detail
--- when the selected contents or the player's display units change.
function M.showDriverContext(pallet, trolley, mode, place, actionText)
    if ADS_Hud == nil or ADS_Hud.showDriverActionContext == nil or ADS_Utils.isHeadlessServer() then return end
    local spec = trolley[M.DISPENSER_SPEC]
    local fillType, liters = M.getTransferContents(pallet, trolley, mode, place)
    local units = ADS_Units.getSystem()
    if spec.driverDetails == nil or spec.driverFillType ~= fillType or spec.driverLiters ~= liters or spec.driverUnits ~= units then
        spec.driverFillType, spec.driverLiters, spec.driverUnits = fillType, liters, units
        spec.driverDetails = M.getDrumText(fillType, liters, " · ")
    end
    local icon = mode == M.MODE_UNLOAD and "images/icons/service/drumPump/toPallet.dds" or "images/icons/service/drumPump/toTrolley.dds"
    ADS_Hud.showDriverActionContext(spec.driverDetails, icon, InputAction.ACTIVATE_OBJECT, actionText)
end

--- Client: the driver presses ACTIVATE_OBJECT. The pairing is checked again first, so
--- a stale scan result never sends a request.
function M.requestDriverTransfer(trolley, pallet, mode, place)
    if not isValidVehicle(trolley) or not isValidVehicle(pallet) or mode == nil then
        print("ADS: oil dispenser - drum transfer: no pallet paired with the trolley")
        return false
    end
    local isPossible = mode == M.MODE_UNLOAD and M.canUnloadToPallet or M.canLoadFromPallet
    if not isPossible(pallet, trolley, place) then
        print("ADS: oil dispenser - drum transfer: the chosen drum or place changed")
        return false
    end
    local isUnload = mode == M.MODE_UNLOAD
    if g_server ~= nil then
        local ok = M.transferBarrelServer(pallet, trolley, isUnload, nil, place)
        print(string.format("ADS: oil dispenser - drum transfer from the handle (%s): %s",
            isUnload and "unload" or "load", ok and "done" or "rejected by the server check"))
    else
        ADS_OilDispenserEvent.sendBarrelTransfer(pallet, trolley, isUnload, place)
    end
    return true
end

--- Cached G prompt: no fleet scan or dealer-zone lookup in player input.
function M.getHandoverActionText(player)
    local mode = getHandoverMode()
    if player == nil or not hasFreeHands(player) or not isTrolleyFreeMode(mode)
        or not isCandidateValid() then return nil end
    local x, y, z = getPlayerPosition(player)
    if x == nil or M.activatable:getDistance(x, y, z) > M.PLAYER_RANGE then return nil end
    local key
    if mode == M.MODE_REMOVE then
        key = "ads_barrel_pallet_remove_action"
    else
        local action = mode == M.MODE_PART and M.candidatePartAction or M.candidateUsedFluidsAction
        key = HANDOVER_TEXT_KEYS[action]
    end
    return key ~= nil and g_i18n:getText(key) or nil
end

function M.requestHandover(player)
    if M.getHandoverActionText(player) == nil or not canAccess(M.candidatePallet) then return end
    local mode = getHandoverMode()
    if mode == M.MODE_USED_FLUIDS or mode == M.MODE_PART then
        ADS_UsedFluids.showActionDialog(M.candidatePallet)
    elseif mode == M.MODE_REMOVE then
        if g_server ~= nil then
            M.removePalletServer(M.candidatePallet, nil)
        else
            ADS_OilDispenserEvent.sendPalletRemove(M.candidatePallet)
        end
    end
    M.scanTimer = 0
end

-- ==========================================================
--                     SERVER TRANSFER
-- ==========================================================

--- The requesting client's farm owns the vehicle (always true for the host).
local function isConnectionOwner(connection, vehicle)
    if connection == nil or g_currentMission.userManager == nil or g_farmManager == nil then
        return true
    end
    local user = g_currentMission.userManager:getUserByConnection(connection)
    local farm = user ~= nil and g_farmManager:getFarmByUserId(user:getId()) or nil
    return farm == nil or farm.farmId == vehicle:getOwnerFarmId()
end

-- FillUnit checks withdrawal permissions even when undoing an addition.
local function canDebitContainer(vehicle, farmId)
    local accessHandler = g_currentMission ~= nil and g_currentMission.accessHandler or nil
    if accessHandler == nil or accessHandler.canFarmAccess == nil then return true end
    if not accessHandler:canFarmAccess(farmId, vehicle, true)
        and (g_guidedTourManager == nil or not g_guidedTourManager:getIsTourRunning()) then
        return false
    end
    local mounter = vehicle.getDynamicMountObject ~= nil and vehicle:getDynamicMountObject() or nil
    return mounter == nil or accessHandler:canFarmAccess(mounter:getActiveFarm(), vehicle, true)
end

-- Moves all litres of a drum, or nothing. Withdrawing what was just added is
-- exempt from the native capacity and weight limits, so it can be undone.
function M.transferBarrelLiters(source, sourceUnit, target, targetUnit, farmId, fillTypeIndex, liters, sourceDrumIndex, targetDrumIndex)
    if liters < EPSILON then return true end
    if not canDebitContainer(source, farmId) or not canDebitContainer(target, farmId) then
        return false
    end

    local added = target:addFillUnitFillLevel(farmId, targetUnit, liters, fillTypeIndex, ToolType.UNDEFINED, nil) or 0
    local debited = 0
    if added >= liters - EPSILON then
        debited = -(source:addFillUnitFillLevel(farmId, sourceUnit, -liters, fillTypeIndex, ToolType.UNDEFINED, nil) or 0)
        if debited >= liters - EPSILON then
            ADS_ServiceMaterial.transferCost(source, target, liters, liters, sourceDrumIndex, targetDrumIndex)
            return true
        end
    end
    if debited > 0 then source:addFillUnitFillLevel(farmId, sourceUnit, debited, fillTypeIndex, ToolType.UNDEFINED, nil) end
    if added > 0 then target:addFillUnitFillLevel(farmId, targetUnit, -added, fillTypeIndex, ToolType.UNDEFINED, nil) end
    return false
end

-- Distance the server allows beyond the client's reach (latency).
local function getHandTolerance()
    return ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE
end

-- Server: put a drum on the trolley, or take it off with nil.
local function setTrolleyDrum(trolley, source)
    local spec = trolley[M.DISPENSER_SPEC]
    ADS_BarrelPallet.assignDrum(spec.drum, source)
    trolley:raiseDirtyFlags(spec.dirtyFlag)
    ADS_OilDispenser.updateBarrel(trolley)
end

--- Moves one drum with its contents and labels between the pallet and the trolley.
--- Load: see canLoadFromPallet; the place then takes the trolley's empty drum, if any.
--- Unload: the trolley's drum goes onto a vacant place. place is the player's
--- choice, or nil for the automatic one.
--- A pallet without drums stays in the world, a loose drum leaves it.
function M.transferBarrelServer(pallet, trolley, isUnload, connection, place)
    if not isValidVehicle(pallet) or not isValidVehicle(trolley)
        or pallet[M.PALLET_SPEC] == nil or trolley[M.DISPENSER_SPEC] == nil then
        return false
    end
    local farmId = trolley:getOwnerFarmId()
    if pallet:getOwnerFarmId() ~= farmId or not isConnectionOwner(connection, trolley)
        or trolley[M.DISPENSER_SPEC].isUnloading then
        return false
    end

    local x, _, z = getRootPosition(pallet)
    local tx, _, tz = getRootPosition(trolley)
    if x == nil or tx == nil or horizontalDistance(x, z, tx, tz) > M.LOAD_RANGE + M.SERVER_RANGE_MARGIN then
        return false
    end

    local dispenserFillUnit = trolley[M.DISPENSER_SPEC].fillUnitIndex
    local carried = ADS_BarrelPallet.copyDrum(trolley[M.DISPENSER_SPEC].drum)

    -- The target drum is placed first, so the arriving fluid keeps its labels.
    if isUnload then
        local canUnload, index = M.canUnloadToPallet(pallet, trolley, place)
        if not canUnload then return false end
        local fillTypeIndex, liters = M.getTrolleyFluid(trolley)
        ADS_BarrelPallet.setDrum(pallet, index, carried)
        if not M.transferBarrelLiters(trolley, dispenserFillUnit, pallet, index, farmId, fillTypeIndex, liters, nil, index) then
            ADS_BarrelPallet.setDrum(pallet, index, nil)
            setTrolleyDrum(trolley, carried)
            return false
        end
        setTrolleyDrum(trolley, nil)
        return true
    end

    local canLoad, index = M.canLoadFromPallet(pallet, trolley, place)
    if not canLoad then return false end
    local taken = ADS_BarrelPallet.copyDrum(ADS_BarrelPallet.getDrums(pallet)[index])
    local fillTypeIndex = pallet:getFillUnitFillType(index)
    setTrolleyDrum(trolley, taken)
    if not M.transferBarrelLiters(pallet, index, trolley, dispenserFillUnit, farmId, fillTypeIndex,
        ADS_BarrelPallet.getDrumLiters(pallet, index), index, nil) then
        ADS_BarrelPallet.setDrum(pallet, index, taken)
        setTrolleyDrum(trolley, carried)
        return false
    end
    if carried == nil and ADS_BarrelPallet.isLooseDrum(pallet) then
        pallet:delete()
    else
        ADS_BarrelPallet.setDrum(pallet, index, carried)
    end
    return true
end

-- The trolley's drum leaves it as a loose drum, for the ground or (with a player
-- in the arguments) for that player's hands.
local function onTrolleyDrumLoaded(_, vehicles, loadingState, arguments)
    local trolley, player = arguments.trolley, arguments.player
    local loose = vehicles ~= nil and vehicles[1] or nil
    local spec = isValidVehicle(trolley) and trolley[M.DISPENSER_SPEC] or nil
    if spec ~= nil then spec.isUnloading = nil end
    local isMoved = false
    if loadingState == VehicleLoadingState.OK and loose ~= nil and not loose.isDeleted and spec ~= nil and M.hasTrolleyDrum(trolley)
        and (player == nil or M.canTakeTrolleyDrum(trolley, player, getHandTolerance())) then
        -- The gun may have poured meanwhile: move what is in the drum now.
        local fillTypeIndex, liters = M.getTrolleyFluid(trolley)
        ADS_BarrelPallet.setDrum(loose, 1, ADS_BarrelPallet.copyDrum(spec.drum))
        isMoved = M.transferBarrelLiters(trolley, spec.fillUnitIndex, loose, 1, trolley:getOwnerFarmId(), fillTypeIndex, liters, nil, 1)
    end
    if isMoved then
        setTrolleyDrum(trolley, nil)
    elseif loose ~= nil and not loose.isDeleted then
        loose:delete()
    end
    if arguments.deleteTrolley and isMoved then trolley:delete() end
    if player == nil then return end
    if isMoved then
        -- If the grip fails, the drum stands next to the player and can be taken again.
        ADS_Canisters.gripServer(player, loose, arguments.connection)
    else
        ADS_Canisters.sendFeedback(player, arguments.connection, ADS_Canisters.FEEDBACK.PART_UNAVAILABLE)
    end
end

--- Server: set the trolley's drum on the ground at the player's spot. The drum
--- stays on the trolley until its loose drum exists.
function M.unloadToGroundServer(trolley, x, z, connection)
    if g_server == nil or not isValidVehicle(trolley) or trolley[M.DISPENSER_SPEC] == nil
        or not isConnectionOwner(connection, trolley) or not M.hasTrolleyDrum(trolley)
        or trolley[M.DISPENSER_SPEC].isUnloading or ADS_Canisters.isParked(trolley) then return false end
    local y, reason = M.getGroundFloor(trolley, x, z, connection ~= nil and M.SERVER_RANGE_MARGIN or nil)
    if y == nil then
        print(string.format("ADS: oil dispenser - drum not set on the ground (%s)", tostring(reason)))
        return false
    end
    trolley[M.DISPENSER_SPEC].isUnloading = true
    ADS_BarrelPallet.loadLooseDrum(x, y, z, trolley:getOwnerFarmId(), onTrolleyDrumLoaded, {trolley = trolley})
    return true
end

--- Server: remove the trolley and leave its drum where it stood. If the drum
--- cannot be created, the trolley keeps it and stays.
function M.leaveDrumAndDeleteServer(trolley)
    trolley[M.DISPENSER_SPEC].isUnloading = true
    local x, y, z = getWorldTranslation(trolley.rootNode)
    ADS_BarrelPallet.loadLooseDrum(x, y + 0.1, z, trolley:getOwnerFarmId(), onTrolleyDrumLoaded,
        {trolley = trolley, deleteTrolley = true})
end

--- Server: take the trolley's drum into the hands, checked by ADS_BarrelPallet.takeDrumServer.
function M.takeTrolleyDrumServer(trolley, player, connection)
    trolley[M.DISPENSER_SPEC].isUnloading = true
    local x, y, z = ADS_BarrelPallet.getSpotBeside(player)
    ADS_BarrelPallet.loadLooseDrum(x, y, z, trolley:getOwnerFarmId(), onTrolleyDrumLoaded,
        {trolley = trolley, player = player, connection = connection})
    return true
end

--- Server: move a loose drum with its contents, labels and cost onto the empty trolley, or nothing.
function M.putOnTrolley(trolley, loose)
    setTrolleyDrum(trolley, ADS_BarrelPallet.copyDrum(ADS_BarrelPallet.getDrums(loose)[1]))
    if M.transferBarrelLiters(loose, 1, trolley, trolley[M.DISPENSER_SPEC].fillUnitIndex, trolley:getOwnerFarmId(),
        loose:getFillUnitFillType(1), ADS_BarrelPallet.getDrumLiters(loose, 1), 1, nil) then return true end
    setTrolleyDrum(trolley, nil)
    return false
end

--- Server: a player request about a pallet is valid: the requesting farm
--- owns it and, for a client, the player may access it and stands at it.
function M.validatePalletRequest(pallet, connection)
    if not isValidVehicle(pallet) or not isConnectionOwner(connection, pallet) then
        return false
    end
    if connection ~= nil then
        local player = g_currentMission.connectionsToPlayer ~= nil and g_currentMission.connectionsToPlayer[connection] or nil
        if player == nil or (g_currentMission.accessHandler ~= nil
            and not g_currentMission.accessHandler:canPlayerAccess(pallet, player)) then
            return false
        end
        local px, py, pz = getPlayerPosition(player)
        local x, y, z = getRootPosition(pallet)
        if px == nil or x == nil
            or MathUtil.vector3Length(px - x, py - y, pz - z) > M.PLAYER_RANGE + M.SERVER_RANGE_MARGIN then
            return false
        end
    end
    return true
end

--- Removes an ADS pallet without parts or drums on request (no refund: the base itself is free).
function M.removePalletServer(pallet, connection)
    if not M.isEmptyPallet(pallet) or not M.validatePalletRequest(pallet, connection) then
        return false
    end
    pallet:delete()
    return true
end

-- ==========================================================
--                     GUN: POURING
-- ==========================================================

function M.isGun(handTool)
    return handTool ~= nil and not handTool.isDeleted and handTool[M.GUN_SPEC] ~= nil
        and not handTool[M.GUN_SPEC].isWastePickup
        and (ADS_PushCart == nil or ADS_PushCart.getGunCarrier(handTool) == nil)
end

--- The trolley the gun hangs on (its tethered hand tool holder's vehicle).
function M.getGunTrolley(gun)
    local tethered = gun ~= nil and gun.spec_tethered or nil
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    local trolley = holder ~= nil and holder.parent or nil
    if isValidVehicle(trolley) and trolley[M.DISPENSER_SPEC] ~= nil then
        return trolley
    end
    return nil
end

--- Fill type, litres, fluid info (used fluids of the trolley included: isWaste),
--- source, fill-unit index and capacity.
function M.getGunFluid(gun)
    local station, _, tank, diesel
    if ADS_FieldServiceSkid ~= nil then station, _, tank, diesel = ADS_FieldServiceSkid.getToolSupply(gun) end
    if station ~= nil then
        if tank == nil then return nil, 0, nil, station end
        local fillType = station:getFillUnitFillType(tank)
        local info = not diesel and ADS_Canisters.getFluidInfo(fillType) or nil
        return fillType, station:getFillUnitFillLevel(tank), info, station, tank, station:getFillUnitCapacity(tank), diesel
    end
    local trolley = M.getGunTrolley(gun)
    local fillType, liters = M.getTrolleyFluid(trolley)
    local info = ADS_Canisters.getContentInfo(fillType)
    local index = trolley ~= nil and trolley[M.DISPENSER_SPEC].fillUnitIndex or nil
    return fillType, liters, info, trolley, index, M.LITERS_PER_BARREL
end

-- Pump rate per fluid (l/s); thin fluids flow faster than engine oil.
local function getGunPourRate(consumableKey)
    if consumableKey == "diesel" then return ADS_Config.FIELD_SERVICE_SKID.DIESEL_POUR_LITERS_PER_SECOND end
    local rates = getHandToolSetting("OIL_GUN_POUR_LITERS_PER_SECOND", nil)
    if type(rates) == "table" then
        return tonumber(rates[consumableKey]) or DEFAULT_GUN_POUR_LITERS_PER_SECOND
    end
    return tonumber(rates) or DEFAULT_GUN_POUR_LITERS_PER_SECOND
end

-- Key of a drum pour for the stream, the sounds and the rate.
local function getDrumPourKey(info)
    return info.visualKey or info.consumableKey
end

-- Step zero is nominal for callers that do not supply a preset.
-- Specializations can be sourced before ADS_Main loads the configuration.
local fallbackSteps = {100}
local function getFlowSteps()
    return getHandToolSetting("OIL_GUN_FLOW_STEPS", fallbackSteps)
end

local function getNominalStep()
    for index, percent in ipairs(getFlowSteps()) do
        if percent == 100 then return index end
    end
    return 1
end

local selectedFlow = {}

function M.getGunMaxFlowFactor()
    local flowSteps = getFlowSteps()
    return flowSteps[#flowSteps] * 0.01
end

function M.getGunFlowFactor(gun)
    local spec = gun[M.GUN_SPEC]
    return (getFlowSteps()[spec.flowStep] or 100) * 0.01
end

function M.setGunFlowServer(player, gun, step)
    if g_server == nil or player == nil or not M.isGun(gun) or getFlowSteps()[step] == nil then return end
    local spec = gun[M.GUN_SPEC]
    if spec.isPouring and spec.pourPlayer == player and gun:getCarryingPlayer() == player and spec.flowStep ~= step then
        spec.flowStep = step
        gun:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function getFlowKey(info, diesel)
    return diesel and "diesel" or info ~= nil and getDrumPourKey(info) or nil
end

function M.getGunFlowHud(gun)
    if not M.isGun(gun) then return nil end
    local spec = gun[M.GUN_SPEC]
    local key = spec.flowKey
    if key == nil then return nil end
    local percent = getFlowSteps()[selectedFlow[key]] or 100
    return percent, getGunPourRate(key) * percent * 0.01, spec.triggerLocked == true, (spec.flowDisplayMs or 0) > 0
end

function M.ownsGunWheel(gun)
    return M.isGun(gun) and (gun[M.GUN_SPEC].pourRequested or Input.isKeyPressed(Input.KEY_lalt))
        and (g_gui == nil or not g_gui:getIsGuiVisible())
        and g_inputBinding:getContextName() == PlayerInputComponent.INPUT_CONTEXT_NAME
end

local function updateGunWheel(gun, spec, dt)
    if spec.flowDisplayMs ~= nil then
        spec.flowDisplayMs = math.max(0, spec.flowDisplayMs - dt)
        if spec.flowDisplayMs == 0 then
            spec.flowDisplayMs = nil
            if not spec.pourRequested then spec.flowKey = nil end
        end
    end
    if not M.ownsGunWheel(gun) then return end
    local delta = Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_UP) and 1
        or Input.isMouseButtonPressed(Input.MOUSE_BUTTON_WHEEL_DOWN) and -1 or 0
    if delta == 0 then return end
    local _, _, info, _, _, _, diesel = M.getGunFluid(gun)
    local key = getFlowKey(info, diesel)
    if key == nil then return end
    spec.flowKey, spec.flowDisplayMs = key, ADS_Config.HAND_TOOLS.OIL_GUN_FLOW_DISPLAY_MS
    local flowSteps = getFlowSteps()
    local current = selectedFlow[key] or getNominalStep()
    local step = math.max(1, math.min(#flowSteps, current + delta))
    if step == current then return end
    selectedFlow[key] = step
    if spec.pourRequested then
        if g_server ~= nil then M.setGunFlowServer(gun:getCarryingPlayer(), gun, step)
        else ADS_OilDispenserEvent.sendFlowStep(gun, step) end
    end
end

local function getGunFeedback(reason)
    local canisterFeedback = ADS_Canisters.FEEDBACK
    if reason == nil then
        return nil
    elseif reason == canisterFeedback.POUR_CANISTER_EMPTY then
        return M.GUN_FEEDBACK.NO_BARREL
    elseif reason == canisterFeedback.POUR_NO_VEHICLE then
        return M.GUN_FEEDBACK.NO_VEHICLE
    elseif reason == canisterFeedback.POUR_ALREADY_MAX then
        return M.GUN_FEEDBACK.ALREADY_MAX
    elseif reason == canisterFeedback.POUR_ENGINE_RUNNING then
        return M.GUN_FEEDBACK.ENGINE_RUNNING
    elseif reason == canisterFeedback.CONTRACT_LOCKED then
        return M.GUN_FEEDBACK.CONTRACT_LOCKED
    elseif reason == canisterFeedback.POUR_SHARED_HYDRAULIC then
        return M.GUN_FEEDBACK.SHARED_HYDRAULIC
    end
    return M.GUN_FEEDBACK.NOT_APPLICABLE
end

-- ----------------------------------------------------------
--                    FD-200 DC PUMP
-- ----------------------------------------------------------

local function batteryConfig()
    return ADS_Config.ELECTRICAL.DISPENSER_BATTERY
end

local function pumpBlock(source, recheckCharge)
    local spec = source and source[M.DISPENSER_SPEC]
    if spec and spec.chargeAh ~= nil then
        if spec.restartBlocked and ADS_MainsCord.isPowerRequired() then
            -- A press can precede the first cord tick after sleep. The
            -- server settles the interval before authorizing any draw.
            if recheckCharge and spec.charging then return end
            return M.GUN_FEEDBACK.BATTERY_EMPTY
        end
    elseif ADS_MainsCord and not ADS_MainsCord.getIsPowered(source) then
        return M.GUN_FEEDBACK.NO_POWER
    end
end

-- A restricted nozzle reduces useful output faster than electrical demand.
-- Integrate equivalent pump hours from litres, independent of the game's
-- accelerated flow and of mission time. Used fluids share their visual key.
local function limitPumpVolume(source, fluid, factor, liters)
    local spec = source[M.DISPENSER_SPEC]
    if spec == nil or spec.chargeAh == nil or not ADS_MainsCord.isPowerRequired() then return liters end
    local cfg = batteryConfig()
    local watts = (cfg.SHAFT_W[getDrumPourKey(fluid)] or cfg.SHAFT_W.motorOil) / cfg.MOTOR_EFFICIENCY
    local input = cfg.FIXED_INPUT_W + (watts - cfg.FIXED_INPUT_W) * factor
    local amps = math.min(input / cfg.VOLTAGE_V, cfg.MAX_CURRENT_A)
    local ahPerLiter = amps / (cfg.NOMINAL_LPM * factor * 60)
    return ADS_PumpBattery.limitVolume(spec, cfg, liters, ahPerLiter, spec.hasChargeSupply and source)
end

local function debitPump(gun, source, liters, ahPerLiter)
    if ahPerLiter and ADS_PumpBattery.debit(source, liters, ahPerLiter) then
        M.stopGunPourServer(gun, pumpBlock(source))
        return true
    end
end

local function getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, verifyReach, recheckCharge)
    local skid = ADS_FieldServiceSkid
    local isSkidSource = skid ~= nil and skid.isFluidStation(source)
    if liters < EPSILON then return nil, isSkidSource and M.GUN_FEEDBACK.SKID_TANK_EMPTY or M.GUN_FEEDBACK.NO_BARREL end
    local powerBlock = pumpBlock(source, recheckCharge)
    if powerBlock ~= nil then return nil, powerBlock end
    if isSkidSource and not skid.canUseToolSupply(gun, player) then return nil, M.GUN_FEEDBACK.NOT_APPLICABLE end
    if diesel then return skid.getDieselFillInfo(vehicle, player, fillType) end
    if skid ~= nil and skid.isFluidStation(vehicle) then
        local tank, reason = skid.getGunFillInfo(vehicle, player, source, fillType)
        if (skid.isStation(vehicle) and not skid.isDailyServiceStation(vehicle))
            or (not isSkidSource and reason ~= M.GUN_FEEDBACK.NO_VEHICLE) then
            return tank, reason
        end
    end
    if verifyReach then
        return nil, getGunFeedback(ADS_Canisters.getPourPointBlockReason(fillType, liters, vehicle, player))
    end
    if vehicle == nil then return nil, getGunFeedback(ADS_Canisters.getMissingPourTargetReason(gun)) end
    return nil, getGunFeedback(ADS_Canisters.getPourBlockReason(fillType, liters, vehicle))
end

local function isRecovering(reason, source)
    local spec = reason == M.GUN_FEEDBACK.BATTERY_EMPTY and source and source[M.DISPENSER_SPEC]
    return spec and spec.charging == true
end

local function feedbackKey(reason, recovering)
    if reason == M.GUN_FEEDBACK.BATTERY_EMPTY and recovering then return "ads_pump_batteryRecovering" end
    return GUN_FEEDBACK_TEXT_KEYS[reason] or GUN_FEEDBACK_TEXT_KEYS[M.GUN_FEEDBACK.NOT_APPLICABLE]
end

function M.showGunFeedback(feedback, recovering)
    if g_currentMission ~= nil then
        ADS_Utils.showWarning(g_i18n:getText(feedbackKey(feedback, recovering)), 2000)
    end
end

function M.sendGunFeedback(player, connection, feedback, recovering)
    if connection ~= nil then
        ADS_OilDispenserEvent.sendFeedback(connection, feedback, recovering)
    elseif player ~= nil and player == g_localPlayer then
        M.showGunFeedback(feedback, recovering)
    end
end
local sendGunFeedback = M.sendGunFeedback

local function sendGunOverflowFeedback(spec)
    sendGunFeedback(spec.pourPlayer, spec.pourConnection, M.GUN_FEEDBACK.OVERFLOW)
end

-- ----------------------------------------------------------
--                       SERVER: POURING
-- ----------------------------------------------------------

--- Server: reason why the gun cannot fill this drum, or nil.
function M.getGunDrumBlock(gun, player, fillType, liters, source, pallet, index)
    if source == pallet then return M.GUN_FEEDBACK.NOT_APPLICABLE end
    -- Only a held canister opens the generator cap. The station diesel
    -- nozzle can replenish a standing FC20 through the regular neck.
    if ADS_DieselGenerator ~= nil and ADS_DieselGenerator.getFuelFiller(pallet) ~= nil then
        return M.GUN_FEEDBACK.NOT_APPLICABLE
    end
    local skid = ADS_FieldServiceSkid
    local isSkidSource = skid ~= nil and skid.isFluidStation(source)
    if liters < EPSILON then return isSkidSource and M.GUN_FEEDBACK.SKID_TANK_EMPTY or M.GUN_FEEDBACK.NO_BARREL end
    local powerBlock = pumpBlock(source)
    if powerBlock ~= nil then return powerBlock end
    if isSkidSource and not skid.canUseToolSupply(gun, player) then return M.GUN_FEEDBACK.NOT_APPLICABLE end
    return ADS_Canisters.getDrumPourFeedback(fillType, pallet, index, player, M.GUN_FEEDBACK)
end

local function refreshGunPourDisplay(spec)
    if spec.pourDrumIndex ~= nil then
        ADS_Canisters.refreshDrumPourDisplay(spec)
    elseif spec.pourSkidTank ~= nil or spec.pourDieselTank ~= nil then
        local tank = spec.pourSkidTank or spec.pourDieselTank
        spec.pourCapacity = spec.pourVehicle:getFillUnitCapacity(tank)
        spec.pourLevel = spec.pourVehicle:getFillUnitFillLevelPercentage(tank)
    elseif spec.pourVehicle ~= nil and spec.pourConsumableKey ~= nil then
        local _, capacity, level = ADS_Consumables.getFluidRoomLiters(spec.pourVehicle, spec.pourConsumableKey)
        spec.pourLevel = level
        spec.pourCapacity = capacity
    end
end

local function clearGunRequest(spec)
    spec.pourRequested, spec.triggerLocked = false, false
    spec.pourRequestVehicle, spec.pourRequestDrumIndex = nil, nil
    spec.pourRequestId = nil
    if spec.flowDisplayMs == nil then spec.flowKey = nil end
end

-- An automatic stop can precede the first positive update. Only a terminal
-- reply for this exact press releases the local latch. Overflow is a notice.
function M.finishGunRequest(gun, requestId, feedback, recovering)
    if not M.isGun(gun) then return end
    local spec = gun[M.GUN_SPEC]
    if spec.pourRequestId ~= requestId or not spec.pourRequested then return end
    clearGunRequest(spec)
    if feedback ~= nil then M.showGunFeedback(feedback, recovering) end
end

--- drumIndex: the vehicle is a drum pallet and the fluid goes into this drum,
--- a standing canister (index 1), or a station supply slot (1..5).
function M.startGunPourServer(player, gun, vehicle, connection, drumIndex, flowStep, requestId)
    if g_server == nil or not M.isGun(gun) then
        return false
    end

    local spec = gun[M.GUN_SPEC]
    if spec.isPouring then
        return false
    end
    if player ~= nil and gun:getCarryingPlayer() ~= player then
        return false
    end
    player = player or gun:getCarryingPlayer()

    if player == nil or (gun.getIsHeld and not gun:getIsHeld()) then return false end
    local fillType, liters, info, source, _, _, diesel = M.getGunFluid(gun)
    -- Settle a pending time skip before checking the cutoff or starting a
    -- new discharge. A full battery cannot bank unused time on the socket.
    local dispenser = source and source[M.DISPENSER_SPEC]
    if dispenser and dispenser.hasChargeSupply then ADS_MainsCord.flushCharge(source) end
    local tank, reason
    if drumIndex ~= nil then
        reason = M.getGunDrumBlock(gun, player, fillType, liters, source, vehicle, drumIndex)
    else
        tank, reason = getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, true)
    end
    if reason == nil and not diesel and info == nil then reason = M.GUN_FEEDBACK.NOT_APPLICABLE end

    if reason ~= nil then
        local recovering = isRecovering(reason, source)
        if requestId == nil then sendGunFeedback(player, connection, reason, recovering) end
        return false, reason, recovering
    end

    spec.flowStep = getFlowSteps()[flowStep] and flowStep or getNominalStep()
    spec.isPouring = true
    spec.pourVehicle = vehicle
    spec.pourPlayer = player
    spec.pourConnection = connection
    spec.serverRequestId = requestId
    spec.pourStationSource = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isFluidStation(source)
    if ADS_Electricity then ADS_Electricity.toolChanged(gun) end
    spec.pourStepMs, spec.flowRemainderMs = 0, 0
    spec.pourSkidTank = not diesel and tank or nil
    spec.pourDieselTank = diesel and tank or nil
    spec.pourDrumIndex = drumIndex
    spec.pourConsumableKey = diesel and "diesel" or (drumIndex ~= nil and getDrumPourKey(info) or tank ~= nil and info.consumableKey
        or ADS_Consumables.getFluidServiceKey(vehicle, info.consumableKey))
    spec.pourTier = info ~= nil and info.tier or nil
    local state = tank == nil and drumIndex == nil and ADS_Consumables.getConsumableState(vehicle, spec.pourConsumableKey) or nil
    spec.pourIsReplacement = state ~= nil and state.manualReplacementPending == true
    spec.pourLogEntry = nil
    spec.pourSyncTimer = 0
    spec.pourOverflowNotified = false
    spec.sendOverflowFeedback = sendGunOverflowFeedback
    refreshGunPourDisplay(spec)

    gun:raiseDirtyFlags(spec.dirtyFlag)
    gun:raiseActive()
    return true
end

function M.stopGunPourServer(gun, feedback, released)
    local spec = gun ~= nil and gun[M.GUN_SPEC] or nil
    if spec == nil or not spec.isPouring then
        return
    end

    if spec.pourSkidTank == nil and spec.pourDieselTank == nil and spec.pourDrumIndex == nil then
        ADS_Canisters.syncPourLog(spec)
        local vehicle = spec.pourVehicle
        if vehicle ~= nil and not vehicle.isDeleted then
            ADS_Consumables.raiseDirty(vehicle)
        end
    end

    local recovering = feedback == M.GUN_FEEDBACK.BATTERY_EMPTY and isRecovering(feedback, M.getGunTrolley(gun))
    if spec.serverRequestId ~= nil then
        local connection = spec.pourConnection
        if not released and not gun.isDeleted and not gun.isDeleting and g_currentMission.connectionsToPlayer
            and g_currentMission.connectionsToPlayer[connection] == spec.pourPlayer then
            ADS_OilDispenserEvent.sendFeedback(connection, feedback, recovering, gun, spec.serverRequestId)
        end
        spec.serverRequestId = nil
    else
        if spec.pourRequested then clearGunRequest(spec) end
        if feedback ~= nil then sendGunFeedback(spec.pourPlayer, spec.pourConnection, feedback, recovering) end
    end

    spec.isPouring = false
    if ADS_Electricity then ADS_Electricity.toolChanged(gun) end
    spec.pourVehicle = nil
    spec.pourPlayer = nil
    spec.pourConnection = nil
    spec.pourSkidTank, spec.pourDieselTank, spec.pourDrumIndex = nil, nil, nil
    spec.pourStationSource, spec.pourStepMs = nil, nil
    spec.pourConsumableKey = nil
    spec.pourTier = nil
    spec.pourIsReplacement = nil
    spec.pourConsumablesPending, spec.pourDisplayPending = nil, nil

    if not gun.isDeleted then
        gun:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function updateSkidPour(gun, spec, trolley, dt, factor)
    local fillType, available, fluid = M.getTrolleyFluid(trolley)
    if available < EPSILON then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.BARREL_EMPTIED)
        return
    end
    if fluid == nil or fluid.consumableKey ~= spec.pourConsumableKey or fluid.tier ~= spec.pourTier then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    local target = spec.pourVehicle
    local index, reason = ADS_FieldServiceSkid.getGunFillInfo(target, spec.pourPlayer, trolley, fillType)
    if index ~= spec.pourSkidTank or reason ~= nil then
        M.stopGunPourServer(gun, reason or M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    local liters, ahPerLiter = limitPumpVolume(trolley, fluid, factor, getGunPourRate(spec.pourConsumableKey) * dt * 0.001)
    local added = ADS_FieldServiceSkid.fillFromGun(target, index, trolley, trolley[M.DISPENSER_SPEC].fillUnitIndex,
        fillType, liters, available)
    refreshGunPourDisplay(spec)
    gun:raiseDirtyFlags(spec.dirtyFlag)
    if debitPump(gun, trolley, added, ahPerLiter) then return end
    if target:getFillUnitFreeCapacity(index, fillType) < EPSILON then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.REACHED_MAX)
    elseif M.getDispenserLiters(trolley) < EPSILON then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.BARREL_EMPTIED)
    elseif added <= 0 and liters > 0 then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
    else
        gun:raiseActive()
    end
end

local function updateDrumPour(gun, spec, source, sourceIndex, fillType, available, fluid, emptyFeedback, dt, factor)
    local pallet, index = spec.pourVehicle, spec.pourDrumIndex
    local reason = M.getGunDrumBlock(gun, spec.pourPlayer, fillType, available, source, pallet, index)
    local diesel = spec.pourStationSource and spec.pourConsumableKey == "diesel"
    if diesel then fluid = ADS_Canisters.getPourContentInfo(fillType, pallet, index) end
    if reason == nil and (fluid == nil or getDrumPourKey(fluid) ~= spec.pourConsumableKey or fluid.tier ~= spec.pourTier) then
        reason = M.GUN_FEEDBACK.NOT_APPLICABLE
    end
    if reason ~= nil then
        M.stopGunPourServer(gun, reason)
        return
    end
    local moved, liters, ahPerLiter
    if diesel then
        -- Native fuel is separate from the station's shared service-fluid cost.
        liters = math.min(ADS_Config.FIELD_SERVICE_SKID.DIESEL_POUR_LITERS_PER_SECOND * dt * 0.001,
            available, (ADS_Canisters.getPourRoom(pallet, index, fillType)))
        local targetTank = ADS_Canisters.getPourUnit(pallet, index)
        moved = ADS_FieldServiceSkid.pourDiesel(source, sourceIndex, pallet, targetTank, liters)
    else
        liters = math.min(getGunPourRate(spec.pourConsumableKey) * dt * 0.001, available)
        liters, ahPerLiter = limitPumpVolume(source, fluid, factor, liters)
        local materialLiters = spec.pourStationSource and ADS_FieldServiceSkid.getMaterialLiters(source) or available
        moved = ADS_Canisters.pourIntoDrum(source, sourceIndex, fillType, pallet, index, liters, materialLiters)
    end
    refreshGunPourDisplay(spec)
    gun:raiseDirtyFlags(spec.dirtyFlag)
    if debitPump(gun, source, moved, ahPerLiter) then return end
    if ADS_Canisters.getPourRoom(pallet, index, fillType) < EPSILON then
        M.stopGunPourServer(gun, ADS_Canisters.getPourFullFeedback(pallet, M.GUN_FEEDBACK, index))
    elseif source:getFillUnitFillLevel(sourceIndex) < EPSILON then
        M.stopGunPourServer(gun, emptyFeedback)
    elseif moved <= 0 and liters > 0 then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
    else
        gun:raiseActive()
    end
end

local function updateDieselPour(gun, spec, station, tank, fillType, available, dt)
    local target = spec.pourVehicle
    local index, reason = ADS_FieldServiceSkid.getDieselFillInfo(target, spec.pourPlayer, fillType)
    if index ~= spec.pourDieselTank then
        M.stopGunPourServer(gun, reason or M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    local room = target:getFillUnitFreeCapacity(index, fillType)
    local limits = ADS_Config.FIELD_SERVICE_SKID
    local amount = math.min(room, available, limits.DIESEL_POUR_LITERS_PER_SECOND * dt * 0.001)
    if amount > 0 and ADS_FieldServiceSkid.pourDiesel(station, tank, target, index, amount) <= 0 then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    refreshGunPourDisplay(spec)
    gun:raiseDirtyFlags(spec.dirtyFlag)
    if target:getFillUnitFreeCapacity(index, fillType) < EPSILON then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.REACHED_MAX)
    elseif station:getFillUnitFillLevel(tank) < EPSILON then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.SKID_TANK_EMPTY)
    else
        gun:raiseActive()
    end
end

--- Server, while the gun is pouring: pumps fluid from the trolley's
--- drum into the vehicle (above MAX up to the overfill ceiling, then the rest
--- spills) and ends the pour when the drum runs dry.
function M.updateGunPourServer(gun, dt)
    local spec = gun[M.GUN_SPEC]
    if not spec.isPouring then
        return
    end

    -- Native tool detachment may trail removal of the connection by a tick.
    if spec.serverRequestId ~= nil then
        local players = g_currentMission and g_currentMission.connectionsToPlayer
        if not players or players[spec.pourConnection] ~= spec.pourPlayer or spec.pourPlayer.isDeleted then
            M.stopGunPourServer(gun, nil, true)
            return
        end
    end

    -- Integrate the selected rate across changes inside a station tick.
    -- The service log and synchronization timers still use real elapsed time.
    local factor = M.getGunFlowFactor(gun)
    local flowMs = dt * factor
    if spec.pourStationSource then
        local elapsed = spec.pourStepMs + dt
        local step = ADS_Config.FIELD_SERVICE_SKID.POUR_INTERVAL_MS
        spec.pourStepMs = elapsed % step
        local remainder = spec.pourStepMs * factor
        if elapsed < step then remainder = spec.flowRemainderMs + flowMs end
        flowMs = spec.flowRemainderMs + flowMs - remainder
        spec.flowRemainderMs = remainder
        dt = elapsed - spec.pourStepMs
        if dt == 0 then return end
    end
    local fillTypeIndex, available, fluid, source, sourceIndex = M.getGunFluid(gun)
    local target = spec.pourVehicle
    local player = spec.pourPlayer
    if sourceIndex == nil or target == nil or target.isDeleted
        or (spec.pourSkidTank == nil and spec.pourDieselTank == nil and spec.pourDrumIndex == nil and target.spec_AdvancedDamageSystem == nil) then
        M.stopGunPourServer(gun, nil)
        return
    end

    if gun:getCarryingPlayer() ~= player or (gun.getIsHeld and not gun:getIsHeld()) then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NO_VEHICLE)
        return
    end

    local powerBlock = pumpBlock(source)
    if powerBlock ~= nil then
        M.stopGunPourServer(gun, powerBlock)
        return
    end

    local skid = ADS_FieldServiceSkid
    local isSkidSource = skid ~= nil and skid.isFluidStation(source)
    if isSkidSource and not skid.canUseToolSupply(gun, player) then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    local emptyFeedback = isSkidSource and M.GUN_FEEDBACK.SKID_TANK_EMPTY or M.GUN_FEEDBACK.BARREL_EMPTIED
    if available < EPSILON then
        M.stopGunPourServer(gun, emptyFeedback)
        return
    end
    if spec.pourDieselTank ~= nil then
        updateDieselPour(gun, spec, source, sourceIndex, fillTypeIndex, available, flowMs)
        return
    end
    if spec.pourSkidTank ~= nil then
        updateSkidPour(gun, spec, source, flowMs, factor)
        return
    end
    if spec.pourDrumIndex ~= nil then
        updateDrumPour(gun, spec, source, sourceIndex, fillTypeIndex, available, fluid, emptyFeedback, flowMs, factor)
        return
    end
    local block = ADS_Canisters.getPourAccessBlockReason(target, spec.pourConsumableKey, player)
    if block ~= nil then
        M.stopGunPourServer(gun, getGunFeedback(block))
        return
    end

    if ADS_Canisters.isPourTargetEngineRunning(target) then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.ENGINE_RUNNING)
        return
    end

    if fluid == nil or ADS_Consumables.getFluidServiceKey(target, fluid.consumableKey) ~= spec.pourConsumableKey or fluid.tier ~= spec.pourTier then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
        return
    end
    local liters = math.min(getGunPourRate(spec.pourConsumableKey) * flowMs * 0.001, available)
    local ahPerLiter
    liters, ahPerLiter = limitPumpVolume(source, fluid, factor, liters)

    local drained = 0
    if liters > 0 then
        local materialLiters = isSkidSource and skid.getMaterialLiters(source) or available
        local added
        added, drained = ADS_Canisters.pourIntoVehicle(spec, source, sourceIndex, fillTypeIndex, target, liters, materialLiters)
        if drained <= 0 then
            M.stopGunPourServer(gun, M.GUN_FEEDBACK.NOT_APPLICABLE)
            return
        end
        if added ~= nil and added > 0 then spec.pourConsumablesPending = true end
    end

    -- For a vehicle pour the key is fixed and only these two values vary.
    local oldLevel, oldCapacity = spec.pourLevel, spec.pourCapacity
    refreshGunPourDisplay(spec)
    if spec.pourDisplayPending or oldLevel ~= spec.pourLevel or oldCapacity ~= spec.pourCapacity then
        spec.pourDisplayPending = nil
        gun:raiseDirtyFlags(spec.dirtyFlag)
    end
    gun:raiseActive()

    -- Flush even a small final addition if the rest of the batch spilled.
    -- During pure overflow still check unrelated changes against the last sync.
    spec.pourSyncTimer = (spec.pourSyncTimer or 0) + dt
    if spec.pourSyncTimer >= 1000 then
        spec.pourSyncTimer = 0
        ADS_Canisters.syncPourLog(spec)
        if spec.pourConsumablesPending then
            spec.pourConsumablesPending = nil
            ADS_Consumables.raiseDirty(target)
        else
            ADS_Consumables.markDirty(target)
        end
    end

    local remaining = source:getFillUnitFillLevel(sourceIndex)
    -- The liquid that overflowed the filler also passed through the pump.
    if debitPump(gun, source, drained, ahPerLiter) then return end
    if remaining < EPSILON then
        M.stopGunPourServer(gun, emptyFeedback)
    end
end

-- ----------------------------------------------------------
--                      CLIENT: REQUESTS
-- ----------------------------------------------------------

-- Match the server's per-gun sequence even when a client re-creates the
-- tool. Keep only numeric network IDs for this mission, never tool references.
local pressIdsByMission = setmetatable({}, {__mode = "k"})

local function nextGunPressId(gun)
    local id = NetworkUtil.getObjectId(gun)
    if id == nil or id == 0 then return nil end
    local ids = pressIdsByMission[g_currentMission]
    if ids == nil then
        ids = {}
        pressIdsByMission[g_currentMission] = ids
    end
    ids[id] = ((ids[id] or 0) % 65535) + 1
    return ids[id]
end

function M.requestGunPourStart(gun)
    if not M.isGun(gun) then
        return
    end

    local spec = gun[M.GUN_SPEC]
    if spec.pourRequested then
        return
    end

    local player = gun:getCarryingPlayer()
    local vehicle, drumIndex = ADS_Canisters.findPourTarget(gun)
    local fillType, liters, info, source, _, _, diesel = M.getGunFluid(gun)
    if ADS_Tutorial and ADS_Tutorial.onDispenserBatteryInteraction and source and source[M.DISPENSER_SPEC] then
        ADS_Tutorial:onDispenserBatteryInteraction(source)
    end
    local tank, reason
    if drumIndex ~= nil then
        local powerBlock = liters >= EPSILON and pumpBlock(source, true) or nil
        if powerBlock ~= nil then
            M.showGunFeedback(powerBlock, isRecovering(powerBlock, source))
            return
        end
        if ADS_Canisters.showDrumPourBlock(fillType, vehicle, drumIndex, player) then return end
    else
        tank, reason = getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, false, vehicle ~= nil)
    end
    if reason ~= nil then
        M.showGunFeedback(reason, isRecovering(reason, source))
        return
    end

    if g_server == nil then
        spec.pourRequestId = nextGunPressId(gun)
        if spec.pourRequestId == nil then return end
    end
    spec.flowKey = getFlowKey(info, diesel)
    local step = selectedFlow[spec.flowKey] or getNominalStep()
    spec.triggerLocked = false
    spec.pourRequested = true
    spec.pourRequestVehicle, spec.pourRequestDrumIndex = vehicle, drumIndex
    -- Keep the local HUD style through the last server update after release.
    spec.pourHudTargetIsTank = (tank ~= nil and not diesel) or drumIndex ~= nil
    spec.pourHudKey = drumIndex ~= nil and ADS_Canisters.getHeldContentKey(gun) or nil
    spec.pourAcknowledged = false
    spec.pourWaitMs = 0
    gun:raiseActive()

    if g_server ~= nil then
        if not M.startGunPourServer(player, gun, vehicle, nil, drumIndex, step) then
            clearGunRequest(spec)
        end
    else
        ADS_OilDispenserEvent.sendPourRequest(gun, vehicle, true, drumIndex, step, spec.pourRequestId)
    end
end

function M.requestGunPourStop(gun)
    if not M.isGun(gun) then
        return
    end

    local spec = gun[M.GUN_SPEC]
    if not spec.pourRequested then
        return
    end

    local requestId = spec.pourRequestId
    clearGunRequest(spec)

    if g_server ~= nil then
        M.stopGunPourServer(gun, nil)
    else
        ADS_OilDispenserEvent.sendPourRequest(gun, nil, false, nil, nil, requestId)
    end
end

--- Client, every frame while the trigger is held: stop when the player looks
--- away, and forget the request once the server ended the pour.
function M.updateGunPourClient(gun, dt)
    local spec = gun[M.GUN_SPEC]
    if dt ~= nil and gun:getIsHeld() then
        if spec.pourRequested and (not gun:getIsActiveForInput(true) or g_gui ~= nil and g_gui:getIsGuiVisible()
            or g_inputBinding:getContextName() ~= PlayerInputComponent.INPUT_CONTEXT_NAME) then
            M.requestGunPourStop(gun)
            return
        end
        updateGunWheel(gun, spec, dt)
    end
    if not spec.pourRequested then
        return
    end

    -- Replicated activity can still describe a previous press. Remote
    -- requests end on a matching reply, with a timeout for a missing peer.
    if spec.isPouring then
        spec.pourWaitMs = 0
    elseif dt ~= nil then
        spec.pourWaitMs = spec.pourWaitMs + dt
        if spec.pourWaitMs >= ADS_Config.HAND_TOOLS.OIL_GUN_REQUEST_TIMEOUT_MS then
            M.requestGunPourStop(gun)
            return
        end
    end
    if spec.isPouring and not spec.pourAcknowledged then
        spec.pourAcknowledged = true
        if ADS_ServicePointHud ~= nil and spec.pourRequestDrumIndex == nil then
            ADS_ServicePointHud.invalidateFluidInspection(spec.pourRequestVehicle, spec.pourConsumableKey)
        end
    elseif not spec.isPouring and spec.pourAcknowledged and spec.pourRequestId == nil then
        clearGunRequest(spec)
        return
    end

    local target, drumIndex = ADS_Canisters.findPourTarget(gun)
    if target ~= spec.pourRequestVehicle or drumIndex ~= spec.pourRequestDrumIndex then
        M.requestGunPourStop(gun)
        return
    end

    gun:raiseActive()
end

--- Client: bottom hint line of the held gun ("Top up ... in <vehicle>") and
--- its icon, or nil when the pour cannot start at the vehicle under the
--- crosshair; a wrong oil or a pump without power comes back as the third result.
function M.getGunPourHint(gun)
    if not M.isGun(gun) then
        return nil
    end

    local vehicle, drumIndex = ADS_Canisters.findPourTarget(gun)
    local fillType, liters, info, source, _, _, diesel = M.getGunFluid(gun)
    local powerBlock = vehicle ~= nil and liters >= EPSILON and pumpBlock(source) or nil
    if powerBlock ~= nil then
        return nil, nil, g_i18n:getText(feedbackKey(powerBlock, isRecovering(powerBlock, source)))
    end
    if drumIndex ~= nil then
        return ADS_Canisters.getDrumPourHint(fillType, vehicle, drumIndex, gun:getCarryingPlayer())
    end
    local tank, reason = getGunTargetTank(gun, vehicle, gun:getCarryingPlayer(), fillType, liters, source, diesel, false)
    if reason == M.GUN_FEEDBACK.SHARED_HYDRAULIC then
        local notice, icon = ADS_Canisters.getPourBlockNotice(ADS_Canisters.FEEDBACK.POUR_SHARED_HYDRAULIC)
        return nil, icon, notice
    elseif reason ~= nil then
        return nil
    end
    if diesel then
        local title = g_i18n:getText("ads_skid_gun_refuel")
        return title, "images/icons/hud/hud_fuel_level.dds", nil, nil, title, vehicle.getFullName and vehicle:getFullName()
    end
    if tank ~= nil then
        local title = g_i18n:getText("ads_ws_detail_top_up")
        return title, "images/icons/workshop/workshop_fluid_top_up.dds", nil, nil, title, vehicle.getFullName and vehicle:getFullName()
    end
    return ADS_Canisters.getPourHintText(info ~= nil and info.consumableKey or nil, vehicle)
end

--- Client HUD data for the local player's active gun pour, or nil
--- (same shape as ADS_Canisters.getLocalPourDisplay).
function M.getLocalPourDisplay()
    local player = g_localPlayer
    if player == nil then
        return nil
    end

    local handTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    if not M.isGun(handTool) then
        return nil
    end

    local spec = handTool[M.GUN_SPEC]
    if not spec.isPouring or (spec.pourCapacity or 0) <= 0 then
        return nil
    end

    local _, sourceLiters, _, source, _, sourceCapacity = M.getGunFluid(handTool)
    local isSkid = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isFluidStation(source)
    return {
        consumableKey = spec.pourHudKey or spec.pourConsumableKey,
        level = spec.pourLevel or 0,
        capacity = spec.pourCapacity,
        liters = (spec.pourLevel or 0) * spec.pourCapacity,
        targetIsTank = spec.pourSkidTank ~= nil or spec.pourHudTargetIsTank or spec.pourConsumableKey == "diesel",
        sourceKind = isSkid and "fieldServiceSkid" or "dispenser",
        sourceLiters = sourceLiters or 0,
        sourceCapacity = sourceCapacity
    }
end

-- ==========================================================
--                     LITRE METER DISPLAYS
-- ==========================================================
-- The pump box on the trolley shows the litres left in the drum, the gun LCD
-- the litres of the current (or last) pour: "12.5", from 100 l on "125". The
-- trolley display also shows the drum level (5 segments), PUMP while pouring and LOW below
-- HAND_TOOLS.OIL_METER.LOW_LITERS. Every lit segment is its own hidden shape,
-- switched with setVisibility. Clients only; nothing is saved or synchronized
-- (the count follows the drum level, which the fill unit already syncs).

local function findChild(node, name)
    if node == nil or node == 0 then
        return nil
    end
    if getName(node) == name then
        return node
    end
    for i = 0, getNumOfChildren(node) - 1 do
        local found = findChild(getChildAt(node, i), name)
        if found ~= nil then
            return found
        end
    end
    return nil
end
M.findChild = findChild

--- Segment shapes below a display node (digit<i>_<v>, decimalPoint, unitL,
--- bar1..5, ledPump, ledLow; missing ones are skipped).
function M.collectMeter(root, wholeLiters)
    if root == nil or root == 0 then
        return nil
    end
    local meter = { digits = {}, bars = {}, shown = {}, wholeLiters = wholeLiters }
    for i = 1, 3 do
        meter.digits[i] = {}
        for v = 0, 9 do
            meter.digits[i][v] = findChild(root, string.format("digit%d_%d", i, v))
        end
    end
    for i = 1, 5 do
        meter.bars[i] = findChild(root, "bar" .. i)
    end
    meter.decimalPoint = findChild(root, "decimalPoint")
    meter.unitL = findChild(root, "unitL")
    meter.ledPump = findChild(root, "ledPump")
    meter.ledLow = findChild(root, "ledLow")
    return meter
end

local function setShown(meter, node, visible)
    if node ~= nil and meter.shown[node] ~= visible then
        meter.shown[node] = visible
        setVisibility(node, visible)
    end
end
M.setDisplayNode = setShown

local function showMeterDigit(meter, digits, value)
    for v = 0, 9 do
        setShown(meter, digits[v], value == v)
    end
end

--- liters nil switches the display off; drumShare (0..1) drives the bar.
function M.showMeter(meter, liters, drumShare, pumpOn, low)
    if meter == nil then
        return
    end
    local on = liters ~= nil
    local left, middle, right
    local point = false
    if on then
        local value = math.max(liters, 0)
        if not meter.wholeLiters and value < 99.95 then
            local tenths = math.floor(value * 10 + 0.5)
            local tens = math.floor(tenths / 100)
            left, middle, right = tens > 0 and tens or nil, math.floor(tenths / 10) % 10, tenths % 10
            point = true
        else
            local whole = math.min(math.floor(value + 0.5), 999)
            local hundreds, tens = math.floor(whole / 100), math.floor(whole / 10) % 10
            left, middle, right = whole >= 100 and hundreds or nil, whole >= 10 and tens or nil, whole % 10
        end
    end
    showMeterDigit(meter, meter.digits[1], left)
    showMeterDigit(meter, meter.digits[2], middle)
    showMeterDigit(meter, meter.digits[3], right)
    setShown(meter, meter.decimalPoint, point)
    setShown(meter, meter.unitL, on)
    local segments = 0
    if on and drumShare ~= nil then
        segments = math.ceil(math.clamp(drumShare, 0, 1) * 5 - 0.001)
    end
    for i = 1, 5 do
        setShown(meter, meter.bars[i], i <= segments)
    end
    setShown(meter, meter.ledPump, on and pumpOn == true)
    setShown(meter, meter.ledLow, on and low == true)
end

--- Keeps the trolley display lit for OIL_METER.AWAKE_MS from now.
function M.wakeDispenserDisplay(trolley)
    local spec = trolley ~= nil and trolley[M.DISPENSER_SPEC] or nil
    if spec == nil or spec.meter == nil then
        return
    end
    spec.meterTimer = ADS_Config.HAND_TOOLS.OIL_METER.AWAKE_MS
    trolley:raiseActive()
end

-- ==========================================================
--               SPECIALIZATION: TROLLEY
-- ==========================================================

ADS_OilDispenser = ADS_OilDispenser or {}
local SPEC = M.DISPENSER_SPEC
local SAVE_KEY = "." .. M.MOD_NAME .. ".adsOilDispenser"
local DRUM_SAVE_KEY = SAVE_KEY .. ".drum"

-- ----------------------------------------------------------
--                    BATTERY AND CHARGER
-- ----------------------------------------------------------

function ADS_OilDispenser.onConfigChanged()
    for vehicle in pairs(M.dispensers) do
        if vehicle[SPEC].batteryFlag then ADS_PumpBattery.refreshPanel(vehicle) end
    end
end

function ADS_OilDispenser:showInfo(superFunc, box)
    superFunc(self, box)
    if self[SPEC].batteryFlag then ADS_PumpBattery.showInfo(self, box) end
end

-- Keep the existing FD-200 entry points for integrations.
function ADS_OilDispenser.setChargeAh(...) return ADS_PumpBattery.setChargeAh(...) end
function ADS_OilDispenser.setChargeSupply(...) return ADS_PumpBattery.setChargeSupply(...) end
function ADS_OilDispenser.getMainsLoadKW(...) return ADS_PumpBattery.getMainsLoadKW(...) end
function ADS_OilDispenser.rechargeServer(...) return ADS_PumpBattery.rechargeServer(...) end

-- ----------------------------------------------------------
--                    LOADING AND REPLICATION
-- ----------------------------------------------------------

function ADS_OilDispenser.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function ADS_OilDispenser.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_OilDispenser")
    schema:register(XMLValueType.INT, "vehicle.adsOilDispenser#fillUnitIndex", "Fill unit of the drum", 1)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#barrelNode", "Drum + hose + labels, visible while a drum is on the trolley")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#labels", "Parent of the label shapes (..._label_<fluid>_<tier>)")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#collision", "Drum collider, disabled without a drum")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#beltDrumHull", "Drum outline for tension belts, used while the drum is shown")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#hoseNode", "Delivery hose connection at the pump outlet; without it the trolley has no pump and the drum shows no suction hose")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#drumPointNode", "Place of the drum's action point; without it above the root node (ADS_ServicePointHud)")
    schema:setXMLSpecializationType()
    ADS_PumpBattery.registerSavegame("vehicles.vehicle(?)" .. SAVE_KEY)
    local key = "vehicles.vehicle(?)" .. DRUM_SAVE_KEY
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#present", "A drum stands on the trolley")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#taped", "Drum has a handwritten contents label")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, key .. "#origin", "Fluid of the factory label")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.STRING, key .. "#paint", "Paint of a purchased drum")
end

function ADS_OilDispenser.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "showInfo", ADS_OilDispenser.showInfo)
    if vehicleType.functions ~= nil and vehicleType.functions.getMeshNodes ~= nil then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", ADS_OilDispenser.getMeshNodes)
    end
end

function ADS_OilDispenser.registerEventListeners(vehicleType)
    for _, event in ipairs({"onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream", "onPostLoad", "saveToXMLFile"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, ADS_OilDispenser)
    end
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", ADS_OilDispenser)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadFinished", ADS_OilDispenser)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", ADS_OilDispenser)
    SpecializationUtil.registerEventListener(vehicleType, "onFillUnitFillLevelChanged", ADS_OilDispenser)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", ADS_OilDispenser)
    SpecializationUtil.registerEventListener(vehicleType, "onRegisterActionEvents", ADS_OilDispenser)
end

function ADS_OilDispenser:onLoad(savegame)
    local spec = self[SPEC]
    local key = "vehicle.adsOilDispenser"
    spec.fillUnitIndex = self.xmlFile:getValue(key .. "#fillUnitIndex", 1)
    spec.barrelNode = self.xmlFile:getValue(key .. "#barrelNode", nil, self.components, self.i3dMappings)
    spec.labelsNode = self.xmlFile:getValue(key .. "#labels", nil, self.components, self.i3dMappings)
    spec.collisionEntry = { collision = self.xmlFile:getValue(key .. "#collision", nil, self.components, self.i3dMappings) }
    spec.beltDrumHull = self.xmlFile:getValue(key .. "#beltDrumHull", nil, self.components, self.i3dMappings)
    spec.hoseNode = self.xmlFile:getValue(key .. "#hoseNode", nil, self.components, self.i3dMappings)
    spec.drumPointNode = self.xmlFile:getValue(key .. "#drumPointNode", nil, self.components, self.i3dMappings)
    -- Both trolleys share one drum model; its suction hose belongs to the pump.
    local suctionHose = spec.hoseNode == nil and spec.barrelNode ~= nil and findChild(spec.barrelNode, "hose") or nil
    if suctionHose ~= nil then setVisibility(suctionHose, false) end
    M.initCollision(spec.collisionEntry)
    -- litre meter in the pump box (shapes below "pumpDisplay")
    spec.presentation = self.isClient and not ADS_Utils.isHeadlessServer()
    spec.meter = spec.presentation and M.collectMeter(findChild(self.rootNode, "pumpDisplay")) or nil
    spec.meterTimer = 0
    spec.pumpOn = false
    -- driver mode: drum transfer from the handle (ACTIVATE_OBJECT, R)
    spec.vehicle = self
    spec.actionEvents = {}
    spec.barrelActionEventId = nil
    spec.driverPallet = nil
    spec.driverMode = nil
    spec.driverPlace = nil
    spec.driverScanTimer = 0
    spec.driverLastRequest = nil
    spec.driverKeyWasDown = true -- a held key never fires on the first frame
    spec.barrelSoundReadyTime = nil
    spec.drum = {present = false, taped = false, origin = nil, paint = nil}
    spec.handPoint = {index = 1} -- in-world point for the hands, as on a pallet's place
    ADS_BarrelPallet.allowUsedFluids(self.spec_fillUnit ~= nil and self.spec_fillUnit.fillUnits[spec.fillUnitIndex] or nil)
    spec.dirtyFlag = self:getNextDirtyFlag()
    -- Native design configurations are loaded and replicated before the
    -- specialization. The DT-200 and old/default FD-200 have no battery.
    if spec.hoseNode ~= nil and self.configurations and self.configurations.design == 2 then
        ADS_PumpBattery.load(self, spec, "fdBattery")
    end
    ADS_OilDispenser.updateBarrel(self)
end

--- FillUnit has restored the litres. Older saves have no drum state: a filled
--- drum then keeps its printed label, an emptied one was no longer there.
function ADS_OilDispenser:onPostLoad(savegame)
    if savegame == nil then return end
    if self[SPEC].hoseNode ~= nil then ADS_PumpBattery.restore(self, savegame.xmlFile, savegame.key .. SAVE_KEY) end
    local key = savegame.key .. DRUM_SAVE_KEY
    local present = savegame.xmlFile:getValue(key .. "#present")
    if present == nil then return end
    local drum = self[SPEC].drum
    local origin = savegame.xmlFile:getValue(key .. "#origin")
    drum.present = present
    drum.taped = savegame.xmlFile:getValue(key .. "#taped", false)
    drum.origin = origin ~= nil and g_fillTypeManager:getFillTypeIndexByName(origin) or nil
    drum.paint = ADS_BarrelPallet.getPaintById(savegame.xmlFile:getValue(key .. "#paint"))
end

function ADS_OilDispenser:saveToXMLFile(xmlFile, key)
    if self[SPEC].hoseNode ~= nil then ADS_PumpBattery.save(self, xmlFile, key) end
    local drum = self[SPEC].drum
    xmlFile:setValue(key .. ".drum#present", drum.present)
    if not drum.present then return end
    xmlFile:setValue(key .. ".drum#taped", drum.taped)
    if drum.paint ~= nil then xmlFile:setValue(key .. ".drum#paint", ADS_BarrelPallet.getPaintId(drum.paint)) end
    if drum.origin ~= nil then
        xmlFile:setValue(key .. ".drum#origin", g_fillTypeManager:getFillTypeNameByIndex(drum.origin))
    end
end

function ADS_OilDispenser:onWriteStream(stream, connection)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    ADS_BarrelPallet.writeDrum(stream, spec.drum)
    if spec.batteryFlag then ADS_PumpBattery.writeStream(stream, spec) end
end

function ADS_OilDispenser:onReadStream(stream, connection)
    if connection:getIsServer() then
        ADS_BarrelPallet.readDrum(stream, self[SPEC].drum)
        ADS_OilDispenser.updateBarrel(self)
        if self[SPEC].batteryFlag then ADS_PumpBattery.readStream(stream, self) end
    end
end

function ADS_OilDispenser:onWriteUpdateStream(stream, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    if streamWriteBool(stream, bit32.btest(dirtyMask, spec.dirtyFlag)) then
        ADS_BarrelPallet.writeDrum(stream, spec.drum)
    end
    if spec.batteryFlag then ADS_PumpBattery.writeStream(stream, spec, dirtyMask) end
end

function ADS_OilDispenser:onReadUpdateStream(stream, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(stream) then
        ADS_BarrelPallet.readDrum(stream, self[SPEC].drum)
        ADS_OilDispenser.updateBarrel(self)
    end
    if self[SPEC].batteryFlag then ADS_PumpBattery.readStream(stream, self, true) end
end

-- Drum handling sound: a drum appears or leaves, or an empty one is swapped for a
-- filled one (a fill change of at least this many litres starting at empty).
-- The gun pours in small steps, so emptying the drum with it stays silent.
local BARREL_SOUND_MIN_LITERS = 5
-- State applied while loading or joining a game is not drum handling.
local BARREL_SOUND_DELAY_MS = 3000
-- The drum and its litres arrive as separate changes of one transfer.
local BARREL_SOUND_GUARD_MS = 500

-- Minimum time between two drum requests from the handle (event + direct key read).
local DRIVER_REQUEST_GUARD_MS = 400

--- Shared by the input event and the direct key read; never sends twice per press.
local function requestDriverTransferOnce(self, spec, source)
    local now = g_time or 0
    if spec.driverLastRequest ~= nil and now - spec.driverLastRequest < DRIVER_REQUEST_GUARD_MS then
        return
    end
    spec.driverLastRequest = now
    print(string.format("ADS: oil dispenser - R from the handle via %s (input context %s)", source,
        tostring(g_inputBinding ~= nil and g_inputBinding.getContextName ~= nil and g_inputBinding:getContextName() or nil)))
    M.requestDriverTransfer(self, spec.driverPallet, spec.driverMode, spec.driverPlace)
    spec.driverScanTimer = 0
end

--- R while pushing the trolley. Same registration pattern as the other ADS
--- vehicle actions (target = the vehicle).
function ADS_OilDispenser:onRegisterActionEvents(isActiveForInput, isActiveForInputIgnoreSelection)
    local spec = self[SPEC]
    if not self.isClient or spec == nil or spec.actionEvents == nil then
        return
    end
    self:clearActionEventsTable(spec.actionEvents)
    spec.barrelActionEventId = nil
    spec.driverPallet, spec.driverMode, spec.driverPlace = nil, nil, nil
    spec.driverDetails = nil
    spec.driverScanTimer = 0
    if not isActiveForInputIgnoreSelection or InputAction.ACTIVATE_OBJECT == nil then
        return
    end
    local _, actionEventId = self:addActionEvent(spec.actionEvents, InputAction.ACTIVATE_OBJECT, self,
        ADS_OilDispenser.actionEventBarrelTransfer, false, true, false, true, nil)
    if actionEventId ~= nil then
        spec.barrelActionEventId = actionEventId
        g_inputBinding:setActionEventTextPriority(actionEventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventActive(actionEventId, false)
        g_inputBinding:setActionEventTextVisibility(actionEventId, false)
        print(string.format("ADS: oil dispenser - drum action (R) registered, input context %s",
            tostring(g_inputBinding.getContextName ~= nil and g_inputBinding:getContextName() or nil)))
    else
        print("ADS: oil dispenser - could not register the drum action (R) for the trolley handle")
    end
end

function ADS_OilDispenser.actionEventBarrelTransfer(self, actionName, inputValue, callbackState, isAnalog)
    local spec = self ~= nil and self[SPEC] or nil
    if spec == nil then
        return
    end
    requestDriverTransferOnce(self, spec, "input event")
end

--- Client: pallet, mode and place the pushed trolley uses on R, or nil.
function ADS_OilDispenser.getDriverChoice(trolley)
    local spec = trolley ~= nil and trolley[SPEC] or nil
    if spec == nil or not hasDrumPlaces(spec.driverPallet) or spec.driverPlace == nil then return nil end
    return spec.driverPallet, spec.driverMode, spec.driverPlace
end

--- Client, while the local player pushes this trolley: pairs it with the
--- nearest drum or place and keeps the R prompt + context hint current.
function ADS_OilDispenser.updateDriverAction(self, spec, dt)
    local actionEventId = spec.barrelActionEventId
    if actionEventId == nil then
        return
    end
    if not (self.getIsEntered ~= nil and self:getIsEntered()) then
        spec.driverPallet, spec.driverMode, spec.driverPlace = nil, nil, nil
        return
    end

    spec.driverScanTimer = spec.driverScanTimer - dt
    if spec.driverScanTimer <= 0 then
        spec.driverScanTimer = M.UPDATE_INTERVAL
        spec.driverPallet, spec.driverMode, spec.driverPlace =
            M.findDriverCandidate(self, spec.driverPallet, spec.driverPlace)
    end

    local pallet, mode = spec.driverPallet, spec.driverMode
    local actionText = isValidVehicle(pallet) and M.getDriverActionText(mode) or nil
    local available = actionText ~= nil
    g_inputBinding:setActionEventActive(actionEventId, available)
    g_inputBinding:setActionEventTextVisibility(actionEventId, available)
    if available then
        g_inputBinding:setActionEventText(actionEventId, actionText)
        M.showDriverContext(pallet, self, mode, spec.driverPlace, actionText)
    end

    -- Fallback: while the trolley is pushed the vehicle input event for R is
    -- not always delivered, so the key is also read directly (press edge only,
    -- not while a menu is open). The shared guard prevents a double request.
    local keyDown = Input ~= nil and Input.isKeyPressed ~= nil and Input.KEY_r ~= nil and Input.isKeyPressed(Input.KEY_r)
    if available and keyDown and not spec.driverKeyWasDown
        and not (g_gui ~= nil and g_gui.getIsGuiVisible ~= nil and g_gui:getIsGuiVisible()) then
        requestDriverTransferOnce(self, spec, "direct key read")
    end
    spec.driverKeyWasDown = keyDown == true
    -- keep scanning while the trolley is pushed, even when standing still
    self:raiseActive()
end

function ADS_OilDispenser:onLoadFinished(savegame)
    self[SPEC].barrelSoundReadyTime = (g_time or 0) + BARREL_SOUND_DELAY_MS
    ADS_OilDispenser.refreshDrum(self)
    ADS_OilDispenser.updateBarrel(self)
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        M.register(M.dispensers, self)
        if self[SPEC].batteryFlag then ADS_PumpBattery.applyMass(self) end
    end
end

function ADS_OilDispenser:onDelete()
    M.unregister(M.dispensers, self)
end

function ADS_OilDispenser:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillTypeIndex, toolType, fillPositionData, appliedDelta)
    local spec = self[SPEC]
    if spec ~= nil and spec.drum ~= nil and fillUnitIndex == spec.fillUnitIndex then
        ADS_OilDispenser.refreshDrum(self)
        ADS_OilDispenser.updateBarrel(self)
        if spec.presentation and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
            M.wakeDispenserDisplay(self)
            local liters = self:getFillUnitFillLevel(fillUnitIndex) or 0
            if fillLevelDelta ~= nil and fillLevelDelta >= BARREL_SOUND_MIN_LITERS and liters - fillLevelDelta < EPSILON then
                ADS_OilDispenser.playBarrelSound(self, spec)
            end
        end
    end
end

--- Client, every machine nearby: the drum was put on or taken off. Runs on
--- the synced drum and fill changes, so the server needs no extra event.
function ADS_OilDispenser.playBarrelSound(self, spec)
    local now = g_time or 0
    if ADS_Audio == nil or spec.barrelSoundReadyTime == nil or now < spec.barrelSoundReadyTime
        or not ADS_BarrelPallet.claimDrumSound() then return end
    spec.barrelSoundReadyTime = now + BARREL_SOUND_GUARD_MS
    ADS_Audio.play(self, "tool.oilDispenser.barrel")
end

--- Server: tape and presence follow the litres (ADS_BarrelPallet.refreshDrum).
function ADS_OilDispenser.refreshDrum(self)
    local spec = self[SPEC]
    if not self.isServer or self.propertyState == VehiclePropertyState.SHOP_CONFIG then return end
    if ADS_BarrelPallet.refreshDrum(spec.drum, self:getFillUnitFillLevel(spec.fillUnitIndex) or 0,
        self:getFillUnitFillType(spec.fillUnitIndex)) then
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
end

--- Client: the pump box display, while woken by the gun or a fill change.
function ADS_OilDispenser:onUpdate(dt)
    local spec = self[SPEC]
    if spec == nil then
        return
    end
    if spec.presentation then
        ADS_OilDispenser.updateDriverAction(self, spec, dt)
    end
    if spec.meter == nil or spec.meterTimer <= 0 then
        return
    end
    spec.meterTimer = spec.meterTimer - dt
    if spec.meterTimer <= 0 then
        spec.pumpOn = false
        M.showMeter(spec.meter, nil)
        return
    end
    local liters = self:getFillUnitFillLevel(spec.fillUnitIndex) or 0
    M.showMeter(spec.meter, liters, liters / M.LITERS_PER_BARREL, spec.pumpOn,
        liters < ADS_Config.HAND_TOOLS.OIL_METER.LOW_LITERS)
    self:raiseActive()
end

--- Frame outlines come from tensionBeltObject; the drum outline only while
--- a drum is on the trolley.
function ADS_OilDispenser.getMeshNodes(self, superFunc)
    local nodes = {}
    for _, node in ipairs(superFunc(self) or {}) do
        table.insert(nodes, node)
    end
    local spec = self[SPEC]
    if spec ~= nil and spec.beltDrumHull ~= nil and spec.beltDrumHull ~= 0
        and spec.barrelNode ~= nil and getVisibility(spec.barrelNode) then
        table.insert(nodes, spec.beltDrumHull)
    end
    return nodes
end

function ADS_OilDispenser.updateBarrel(vehicle)
    local spec = vehicle[SPEC]
    if spec == nil or vehicle.getFillUnitFillLevel == nil or vehicle.spec_fillUnit == nil
        or vehicle.spec_fillUnit.fillUnits == nil or vehicle.spec_fillUnit.fillUnits[spec.fillUnitIndex] == nil then
        return
    end
    local drum = spec.drum
    local liters = vehicle:getFillUnitFillLevel(spec.fillUnitIndex) or 0
    local contents = liters >= EPSILON and vehicle:getFillUnitFillType(spec.fillUnitIndex) or nil
    -- Pouring changes the level many times without changing the drum's look.
    if spec.shownPresent == drum.present and spec.shownTaped == drum.taped
        and spec.shownOrigin == drum.origin and spec.shownPaint == drum.paint and spec.shownType == contents then
        return
    end
    local hasBarrel = drum.present
    if spec.presentation and spec.shownPresent ~= nil and spec.shownPresent ~= hasBarrel then
        ADS_OilDispenser.playBarrelSound(vehicle, spec)
    end
    spec.shownPresent, spec.shownTaped, spec.shownOrigin, spec.shownType = drum.present, drum.taped, drum.origin, contents
    spec.shownPaint = drum.paint
    if spec.barrelNode ~= nil then
        setVisibility(spec.barrelNode, hasBarrel)
    end
    ADS_BarrelPallet.showDrum(spec.labelsNode, drum, hasBarrel, true)
    M.setTape(spec.collisionEntry, spec.labelsNode, hasBarrel and drum.taped, contents, true)
    M.setCollisionEnabled(spec.collisionEntry, hasBarrel)
end

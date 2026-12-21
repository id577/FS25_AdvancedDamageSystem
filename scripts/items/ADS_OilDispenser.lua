-- ==========================================================
--  ADS oil dispenser trolley + barrel pallets + dispensing gun
--
--  ADS_OilBarrels        shared logic: labels, colliders, pairing a barrel
--                        pallet with a trolley ("put drum on trolley" /
--                        "put drum on pallet" activatable on R),
--                        the server actions, and pouring from
--                        the gun into vehicles.
--                        The same transfer is offered to the player pushing
--                        the trolley (entered): ACTIVATE_OBJECT (R, as on
--                        foot) with the native context hint at the bottom of
--                        the screen, like attaching an implement.
--  ADS_OilDispenser      vehicle specialization of the trolley: shows the
--                        drum / hose / label while its 200 l fill unit holds
--                        fluid. An empty drum simply disappears. The pump box
--                        display shows the litres left (LITRE METER).
--  (ADS_BarrelPallet lives in ADS_BarrelPallet.lua, the gun hand tool in
--   ADS_OilGunHandTool.lua, the network event in events/ADS_OilDispenserEvent.lua.)
--
--  The drum's fluid and quality are the fill type (ADS_<FLUID>_<TIER>), so the
--  vanilla fill unit handles saving and multiplayer sync. Pouring rules
--  (applicability, MAX level, engine off) are shared with the canisters via
--  ADS_Canisters.getPourBlockReason. HVLP hydraulic oil serves only separate work
--  hydraulics; at a shared circuit the gun refuses it with its own message
--  (GUN_FEEDBACK.SHARED_HYDRAULIC) and the hint line names the oil to use.
--  ADS_ServiceMaterial transfers unspent drum cost with the fluid; manual
--  pouring uses the canister history path and the same daily grouping.
--  The same periodic activatable scan includes parts: dealer handover with
--  used fluids, or discounted collection (ADS_UsedFluids). Handover actions
--  require the item under the player's crosshair, using vanilla targeting.
--  ADS_PlayerInput owns G for sales, waste collection and empty-base disposal;
--  these actions never enter the vanilla R activatable list, leaving part
--  extraction and grip available on the same target.
--  Used fluids pallets (ADS_UsedFluids) are barrel pallets too, but never pair
--  with a trolley: the trolley's fill unit does not accept ADS_USED_OIL or
--  ADS_USED_COOLANT, and the used fluids pallets accept nothing else.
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
M.WHOLE_BARREL_TOLERANCE = 0.5 -- litres: a drum within this of 200 l counts as unopened
local EPSILON = 0.01

-- Pairing modes of the activatable
M.MODE_LOAD = 1   -- pallet -> empty trolley
M.MODE_UNLOAD = 2 -- trolley -> empty pallet, or one with the same fluid and a free place
M.MODE_REMOVE = 3 -- empty part pallet, or drum pallet with no trolley nearby, is removed
M.MODE_USED_FLUIDS = 4 -- filled used fluids pallet: dealer pickup or delivery (ADS_UsedFluids)
M.MODE_PART = 5 -- part: dealer delivery or discounted collection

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
    SKID_TANK_EMPTY = 11
}

local GUN_FEEDBACK_TEXT_KEYS = {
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
    [M.GUN_FEEDBACK.SKID_TANK_EMPTY] = "ads_skid_gun_tank_empty"
}

local DEFAULT_GUN_POUR_LITERS_PER_SECOND = 1.5

M.pallets = M.pallets or {}
M.dispensers = M.dispensers or {}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function isValidVehicle(vehicle)
    return vehicle ~= nil and not vehicle.isDeleted and not vehicle.isDeleting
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
    return pallet:getFillUnitFillLevel(1) or 0
end

--- Shared eligibility for the removal prompt and the server request.
function M.isEmptyPallet(pallet)
    if not isValidVehicle(pallet) then
        return false
    end
    if pallet[M.PALLET_SPEC] ~= nil then
        return not pallet[M.PALLET_SPEC].independentWasteDrums and M.getPalletLiters(pallet) < EPSILON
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

--- True when the litres are whole drums only (no opened drum).
local function isWholeBarrels(liters)
    local drums = math.floor(liters / M.LITERS_PER_BARREL + 0.5)
    return math.abs(liters - drums * M.LITERS_PER_BARREL) <= M.WHOLE_BARREL_TOLERANCE
end

--- Litres of the drum taken off the pallet next: an opened drum goes first,
--- so a pallet never holds more than one opened drum.
local function getNextBarrelLiters(palletLiters)
    if palletLiters < 1 then
        return 0
    end
    local drums = math.ceil((palletLiters - M.WHOLE_BARREL_TOLERANCE) / M.LITERS_PER_BARREL)
    return math.min(palletLiters, palletLiters - (drums - 1) * M.LITERS_PER_BARREL)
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

--- The drum on the trolley can go onto this pallet: an empty pallet takes any
--- drum; otherwise the fluid and quality must match (drums are not mixed), there
--- must be a free place, and at most one opened drum may be on the pallet.
function M.canUnloadToPallet(pallet, trolley)
    local fillTypeIndex, liters = M.getTrolleyFluid(trolley)
    if liters < EPSILON or pallet[M.PALLET_SPEC] == nil then
        return false
    end
    local palletLiters = M.getPalletLiters(pallet)
    if palletLiters < EPSILON then
        return pallet:getFillUnitSupportsFillType(1, fillTypeIndex)
    end
    if fillTypeIndex ~= pallet:getFillUnitFillType(1) then
        return false
    end
    if palletLiters + liters > pallet:getFillUnitCapacity(1) + M.WHOLE_BARREL_TOLERANCE then
        return false
    end
    return isWholeBarrels(liters) or isWholeBarrels(palletLiters)
end

function M.canLoadFromPallet(pallet, trolley)
    return M.getDispenserLiters(trolley) < EPSILON and M.getPalletLiters(pallet) >= 1
        and trolley:getFillUnitSupportsFillType(trolley[M.DISPENSER_SPEC].fillUnitIndex, pallet:getFillUnitFillType(1))
end

--- MODE_LOAD / MODE_UNLOAD for this pallet and trolley, or nil.
function M.getTransferMode(pallet, trolley)
    if M.getDispenserLiters(trolley) < EPSILON then
        return M.canLoadFromPallet(pallet, trolley) and M.MODE_LOAD or nil
    end
    return M.canUnloadToPallet(pallet, trolley) and M.MODE_UNLOAD or nil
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

--- Cached part handover availability, independent of R interactions. Zone
--- detection stays in the periodic scan, not the player's per-frame input.
function M.hasPartAction(player, object)
    return player ~= nil and hasFreeHands(player) and M.candidateMode == M.MODE_PART
        and M.candidatePartAction ~= nil and isValidVehicle(M.candidatePallet)
        and getLookTarget(player) == M.candidatePallet
        and (object == nil or object == M.candidatePallet)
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
                    if pallet[M.PALLET_SPEC] ~= nil then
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
                            -- Used fluids drums never go on a trolley, so a
                            -- trolley nearby does not hide their action.
                            if ADS_UsedFluids ~= nil and ADS_UsedFluids.getPalletAction(pallet) ~= nil then
                                if pallet == lookTarget then mode = M.MODE_USED_FLUIDS end
                            elseif not hasTrolleyNearby and M.isEmptyPallet(pallet) then
                                mode = M.MODE_REMOVE
                            end
                        end
                    elseif ADS_DrainPan ~= nil and ADS_DrainPan.isPan(pallet) then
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
    M.candidateUsedFluidsAction = mode == M.MODE_USED_FLUIDS and ADS_UsedFluids.getPalletAction(pallet) or nil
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
    local isUnload = M.candidateMode == M.MODE_UNLOAD
    if g_server ~= nil then
        M.transferBarrelServer(M.candidatePallet, M.candidateTrolley, isUnload, nil)
    else
        ADS_OilDispenserEvent.sendBarrelTransfer(M.candidatePallet, M.candidateTrolley, isUnload)
    end
    M.scanTimer = 0
end

-- ==========================================================
--                DRIVER MODE (player pushes the trolley)
-- ==========================================================

--- Nearest drum pallet within loading range of the trolley that allows a
--- transfer in its current state, and the mode (MODE_LOAD / MODE_UNLOAD).
function M.findDriverCandidate(trolley)
    if not isValidVehicle(trolley) or trolley[M.DISPENSER_SPEC] == nil or not canAccess(trolley) then
        return nil, nil
    end
    local tx, _, tz = getRootPosition(trolley)
    if tx == nil then
        return nil, nil
    end
    local bestPallet, bestMode, bestDistance = nil, nil, math.huge
    for pallet in pairs(M.pallets) do
        if isValidVehicle(pallet) and pallet[M.PALLET_SPEC] ~= nil and canAccess(pallet) then
            local x, _, z = getRootPosition(pallet)
            if x ~= nil then
                local d = horizontalDistance(x, z, tx, tz)
                if d <= M.LOAD_RANGE and d < bestDistance then
                    local mode = M.getTransferMode(pallet, trolley)
                    if mode ~= nil then
                        bestPallet, bestMode, bestDistance = pallet, mode, d
                    end
                end
            end
        end
    end
    return bestPallet, bestMode
end

--- Litres the transfer would move: the next drum of the pallet, or the trolley's drum.
function M.getDriverTransferLiters(pallet, trolley, mode)
    if mode == M.MODE_UNLOAD then
        local _, liters = M.getTrolleyFluid(trolley)
        return liters
    end
    return getNextBarrelLiters(M.getPalletLiters(pallet))
end

function M.getDriverActionText(mode)
    local key = ACTIVATE_TEXT_KEYS[mode]
    return key ~= nil and g_i18n:getText(key) or nil
end

--- Native bottom-centre context hint (icon + key + text), as for attaching
--- an implement. Must be set every frame while the action is available.
function M.showDriverContext(pallet, trolley, mode, actionText)
    local missionHud = g_currentMission ~= nil and g_currentMission.hud or nil
    local display = missionHud ~= nil and missionHud.contextActionDisplay or nil
    if display == nil or ContextActionDisplay == nil or HUD == nil or HUD.CONTEXT_PRIORITY == nil then
        return
    end
    local text = pallet.getFullName ~= nil and pallet:getFullName() or ""
    local liters = M.getDriverTransferLiters(pallet, trolley, mode)
    if liters ~= nil and liters >= 1 then
        local volume = g_i18n.formatVolume ~= nil and g_i18n:formatVolume(liters, 0)
            or string.format("%d l", math.floor(liters + 0.5))
        text = text ~= "" and (text .. " (" .. volume .. ")") or volume
    end
    local priority = HUD.CONTEXT_PRIORITY.MEDIUM or HUD.CONTEXT_PRIORITY.LOW
    display:setContext(InputAction.ACTIVATE_OBJECT, ContextActionDisplay.CONTEXT_ICON.ATTACH, text, priority, actionText)
end

--- Client: the driver presses ACTIVATE_OBJECT. The pairing is checked again first, so
--- a stale scan result never sends a request.
function M.requestDriverTransfer(trolley, pallet, mode)
    if not isValidVehicle(trolley) or not isValidVehicle(pallet) or mode == nil then
        print("ADS: oil dispenser - drum transfer: no pallet paired with the trolley")
        return false
    end
    local currentMode = M.getTransferMode(pallet, trolley)
    if currentMode ~= mode then
        print(string.format("ADS: oil dispenser - drum transfer: pairing changed (mode %s -> %s)",
            tostring(mode), tostring(currentMode)))
        return false
    end
    local isUnload = mode == M.MODE_UNLOAD
    if g_server ~= nil then
        local ok = M.transferBarrelServer(pallet, trolley, isUnload, nil)
        print(string.format("ADS: oil dispenser - drum transfer from the handle (%s): %s",
            isUnload and "unload" or "load", ok and "done" or "rejected by the server check"))
    else
        ADS_OilDispenserEvent.sendBarrelTransfer(pallet, trolley, isUnload)
    end
    return true
end

--- Cached G prompt: no fleet scan or dealer-zone lookup in player input.
function M.getHandoverActionText(player)
    if player == nil or not hasFreeHands(player) or not isTrolleyFreeMode(M.candidateMode)
        or not isCandidateValid() then return nil end
    local x, y, z = getPlayerPosition(player)
    if x == nil or M.activatable:getDistance(x, y, z) > M.PLAYER_RANGE then return nil end
    local key
    if M.candidateMode == M.MODE_REMOVE then
        key = "ads_barrel_pallet_remove_action"
    else
        local action = M.candidateMode == M.MODE_PART and M.candidatePartAction or M.candidateUsedFluidsAction
        key = HANDOVER_TEXT_KEYS[action]
    end
    return key ~= nil and g_i18n:getText(key) or nil
end

function M.requestHandover(player)
    if M.getHandoverActionText(player) == nil or not canAccess(M.candidatePallet) then return end
    if M.candidateMode == M.MODE_USED_FLUIDS or M.candidateMode == M.MODE_PART then
        ADS_UsedFluids.showActionDialog(M.candidatePallet)
    elseif M.candidateMode == M.MODE_REMOVE then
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

--- Moves one drum between the pallet and the trolley.
--- Load: the next drum (an opened one first) goes onto the empty trolley; an
--- emptied pallet stays in the world.
--- Unload: the trolley's drum goes onto an empty pallet or one of the same fill type.
function M.transferBarrelServer(pallet, trolley, isUnload, connection)
    if not isValidVehicle(pallet) or not isValidVehicle(trolley)
        or pallet[M.PALLET_SPEC] == nil or trolley[M.DISPENSER_SPEC] == nil then
        return false
    end
    if pallet:getOwnerFarmId() ~= trolley:getOwnerFarmId() or not isConnectionOwner(connection, trolley) then
        return false
    end

    local x, _, z = getRootPosition(pallet)
    local tx, _, tz = getRootPosition(trolley)
    if x == nil or tx == nil or horizontalDistance(x, z, tx, tz) > M.LOAD_RANGE + M.SERVER_RANGE_MARGIN then
        return false
    end

    local dispenserFillUnit = trolley[M.DISPENSER_SPEC].fillUnitIndex

    if isUnload then
        if not M.canUnloadToPallet(pallet, trolley) then
            return false
        end
        local fillTypeIndex, liters = M.getTrolleyFluid(trolley)
        local added = pallet:addFillUnitFillLevel(pallet:getOwnerFarmId(), 1, liters, fillTypeIndex, ToolType.UNDEFINED, nil)
        if added ~= nil and added > 0 then
            ADS_ServiceMaterial.transferCost(trolley, pallet, added, liters)
            trolley:addFillUnitFillLevel(trolley:getOwnerFarmId(), dispenserFillUnit, -added, fillTypeIndex, ToolType.UNDEFINED, nil)
            return true
        end
        return false
    end

    if not M.canLoadFromPallet(pallet, trolley) then
        return false
    end
    local fillTypeIndex = pallet:getFillUnitFillType(1)
    local sourceLiters = M.getPalletLiters(pallet)
    local liters = getNextBarrelLiters(M.getPalletLiters(pallet))
    local added = trolley:addFillUnitFillLevel(trolley:getOwnerFarmId(), dispenserFillUnit, liters, fillTypeIndex, ToolType.UNDEFINED, nil)
    if added ~= nil and added > 0 then
        ADS_ServiceMaterial.transferCost(pallet, trolley, added, sourceLiters)
        pallet:addFillUnitFillLevel(pallet:getOwnerFarmId(), 1, -added, fillTypeIndex, ToolType.UNDEFINED, nil)
        return true
    end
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

--- Removes an empty ADS pallet on request (no refund: the base itself is free).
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

--- Fill type, litres, fluid info, source, fill-unit index and capacity.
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
    local fillType, liters, info = M.getTrolleyFluid(trolley)
    local index = trolley ~= nil and trolley[M.DISPENSER_SPEC].fillUnitIndex or nil
    return fillType, liters, info, trolley, index, M.LITERS_PER_BARREL
end

-- Pump rate per fluid (l/s); thin fluids flow faster than engine oil.
local function getGunPourRate(consumableKey)
    local rates = getHandToolSetting("OIL_GUN_POUR_LITERS_PER_SECOND", nil)
    if type(rates) == "table" then
        return tonumber(rates[consumableKey]) or DEFAULT_GUN_POUR_LITERS_PER_SECOND
    end
    return tonumber(rates) or DEFAULT_GUN_POUR_LITERS_PER_SECOND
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

local function getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, verifyReach)
    local skid = ADS_FieldServiceSkid
    local isSkidSource = skid ~= nil and skid.isFluidStation(source)
    if liters < EPSILON then return nil, isSkidSource and M.GUN_FEEDBACK.SKID_TANK_EMPTY or M.GUN_FEEDBACK.NO_BARREL end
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

function M.getGunPourBlockReason(gun, vehicle)
    local fillType, liters, _, source, _, _, diesel = M.getGunFluid(gun)
    local _, reason = getGunTargetTank(gun, vehicle, gun:getCarryingPlayer(), fillType, liters, source, diesel, false)
    return reason
end

function M.showGunFeedback(feedback)
    local textKey = GUN_FEEDBACK_TEXT_KEYS[feedback] or GUN_FEEDBACK_TEXT_KEYS[M.GUN_FEEDBACK.NOT_APPLICABLE]
    if g_currentMission ~= nil then
        g_currentMission:showBlinkingWarning(g_i18n:getText(textKey), 2000)
    end
end

local function sendGunFeedback(player, connection, feedback)
    if connection ~= nil then
        ADS_OilDispenserEvent.sendFeedback(connection, feedback)
    elseif player ~= nil and player == g_localPlayer then
        M.showGunFeedback(feedback)
    end
end

local function sendGunOverflowFeedback(spec)
    sendGunFeedback(spec.pourPlayer, spec.pourConnection, M.GUN_FEEDBACK.OVERFLOW)
end

-- ----------------------------------------------------------
--                       SERVER: POURING
-- ----------------------------------------------------------

local function refreshGunPourDisplay(spec)
    if spec.pourSkidTank ~= nil or spec.pourDieselTank ~= nil then
        local tank = spec.pourSkidTank or spec.pourDieselTank
        spec.pourCapacity = spec.pourVehicle:getFillUnitCapacity(tank)
        spec.pourLevel = spec.pourVehicle:getFillUnitFillLevelPercentage(tank)
    elseif spec.pourVehicle ~= nil and spec.pourConsumableKey ~= nil then
        local _, capacity, level = ADS_Consumables.getFluidRoomLiters(spec.pourVehicle, spec.pourConsumableKey)
        spec.pourLevel = level
        spec.pourCapacity = capacity
    end
end

function M.startGunPourServer(player, gun, vehicle, connection)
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

    if player == nil then return false end
    local fillType, liters, info, source, _, _, diesel = M.getGunFluid(gun)
    local tank, reason = getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, true)
    if reason == nil and not diesel and info == nil then reason = M.GUN_FEEDBACK.NOT_APPLICABLE end

    if reason ~= nil then
        sendGunFeedback(player, connection, reason)
        return false
    end

    spec.isPouring = true
    spec.pourVehicle = vehicle
    spec.pourPlayer = player
    spec.pourConnection = connection
    spec.pourStationSource = ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isFluidStation(source)
    spec.pourStepMs = 0
    spec.pourSkidTank = not diesel and tank or nil
    spec.pourDieselTank = diesel and tank or nil
    spec.pourConsumableKey = diesel and "diesel" or (tank ~= nil and info.consumableKey
        or ADS_Consumables.getFluidServiceKey(vehicle, info.consumableKey))
    spec.pourTier = info ~= nil and info.tier or nil
    local state = tank == nil and ADS_Consumables.getConsumableState(vehicle, spec.pourConsumableKey) or nil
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

function M.stopGunPourServer(gun, feedback)
    local spec = gun ~= nil and gun[M.GUN_SPEC] or nil
    if spec == nil or not spec.isPouring then
        return
    end

    if spec.pourSkidTank == nil and spec.pourDieselTank == nil then
        ADS_Canisters.syncPourLog(spec)
        local vehicle = spec.pourVehicle
        if vehicle ~= nil and not vehicle.isDeleted then
            ADS_Consumables.raiseDirty(vehicle)
        end
    end

    if feedback ~= nil then
        sendGunFeedback(spec.pourPlayer, spec.pourConnection, feedback)
    end

    spec.isPouring = false
    spec.pourVehicle = nil
    spec.pourPlayer = nil
    spec.pourConnection = nil
    spec.pourSkidTank, spec.pourDieselTank = nil, nil
    spec.pourStationSource, spec.pourStepMs = nil, nil
    spec.pourConsumableKey = nil
    spec.pourTier = nil
    spec.pourIsReplacement = nil

    if not gun.isDeleted then
        gun:raiseDirtyFlags(spec.dirtyFlag)
    end
end

local function updateSkidPour(gun, spec, trolley, dt)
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
    local liters = getGunPourRate(spec.pourConsumableKey) * dt * 0.001
    local added = ADS_FieldServiceSkid.fillFromGun(target, index, trolley, trolley[M.DISPENSER_SPEC].fillUnitIndex,
        fillType, liters, available)
    refreshGunPourDisplay(spec)
    gun:raiseDirtyFlags(spec.dirtyFlag)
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
--- spills) and ends the pour when the drum runs dry (the empty drum then
--- disappears from the trolley).
function M.updateGunPourServer(gun, dt)
    local spec = gun[M.GUN_SPEC]
    if not spec.isPouring then
        return
    end

    if spec.pourStationSource then
        local elapsed = spec.pourStepMs + dt
        local step = ADS_Config.FIELD_SERVICE_SKID.POUR_INTERVAL_MS
        spec.pourStepMs = elapsed % step
        dt = elapsed - spec.pourStepMs
        if dt == 0 then return end
    end
    local fillTypeIndex, available, fluid, source, sourceIndex = M.getGunFluid(gun)
    local target = spec.pourVehicle
    local player = spec.pourPlayer
    if sourceIndex == nil or target == nil or target.isDeleted
        or (spec.pourSkidTank == nil and spec.pourDieselTank == nil and target.spec_AdvancedDamageSystem == nil) then
        M.stopGunPourServer(gun, nil)
        return
    end

    if gun:getCarryingPlayer() ~= player then
        M.stopGunPourServer(gun, M.GUN_FEEDBACK.NO_VEHICLE)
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
        updateDieselPour(gun, spec, source, sourceIndex, fillTypeIndex, available, dt)
        return
    end
    if spec.pourSkidTank ~= nil then
        updateSkidPour(gun, spec, source, dt)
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
    local liters = math.min(getGunPourRate(spec.pourConsumableKey) * dt * 0.001, available)

    if liters > 0 then
        local materialLiters = isSkidSource and skid.getMaterialLiters(source) or available
        ADS_Canisters.pourIntoVehicle(spec, source, sourceIndex, fillTypeIndex, target, liters, materialLiters)
    end

    refreshGunPourDisplay(spec)
    gun:raiseDirtyFlags(spec.dirtyFlag)
    gun:raiseActive()

    -- The full consumables block is batched; the gun streams the live values.
    spec.pourSyncTimer = (spec.pourSyncTimer or 0) + dt
    if spec.pourSyncTimer >= 1000 then
        spec.pourSyncTimer = 0
        ADS_Canisters.syncPourLog(spec)
        ADS_Consumables.raiseDirty(target)
    end

    if source:getFillUnitFillLevel(sourceIndex) < EPSILON then
        M.stopGunPourServer(gun, emptyFeedback)
    end
end

-- ----------------------------------------------------------
--                      CLIENT: REQUESTS
-- ----------------------------------------------------------

function M.requestGunPourStart(gun)
    if not M.isGun(gun) then
        return
    end

    local spec = gun[M.GUN_SPEC]
    if spec.pourRequested then
        return
    end

    local player = gun:getCarryingPlayer()
    local vehicle = ADS_Canisters.findPourTarget(gun)
    local fillType, liters, _, source, _, _, diesel = M.getGunFluid(gun)
    local tank, reason = getGunTargetTank(gun, vehicle, player, fillType, liters, source, diesel, false)
    if reason ~= nil then
        M.showGunFeedback(reason)
        return
    end

    spec.pourRequested = true
    spec.pourRequestVehicle = vehicle
    -- Keep the local HUD style through the last server update after release.
    spec.pourHudTargetIsSkid = tank ~= nil and not diesel
    spec.pourAcknowledged = false
    gun:raiseActive()

    if g_server ~= nil then
        M.startGunPourServer(player, gun, vehicle, nil)
    else
        ADS_OilDispenserEvent.sendPourRequest(gun, vehicle, true)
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

    spec.pourRequested = false
    spec.pourRequestVehicle = nil

    if g_server ~= nil then
        M.stopGunPourServer(gun, nil)
    else
        ADS_OilDispenserEvent.sendPourRequest(gun, nil, false)
    end
end

--- Client, every frame while the trigger is held: stop when the player looks
--- away, and forget the request once the server ended the pour.
function M.updateGunPourClient(gun)
    local spec = gun[M.GUN_SPEC]
    if not spec.pourRequested then
        return
    end

    if spec.isPouring and not spec.pourAcknowledged then
        spec.pourAcknowledged = true
        if ADS_ServicePointHud ~= nil then
            ADS_ServicePointHud.invalidateFluidInspection(spec.pourRequestVehicle, spec.pourConsumableKey)
        end
    elseif not spec.isPouring and spec.pourAcknowledged then
        spec.pourRequested = false
        spec.pourRequestVehicle = nil
        return
    end

    local target = ADS_Canisters.findPourTarget(gun)
    if target ~= spec.pourRequestVehicle then
        M.requestGunPourStop(gun)
        return
    end

    gun:raiseActive()
end

--- Client: bottom hint line of the held gun ("Top up ... in <vehicle>") and
--- its icon, or nil when the pour cannot start at the vehicle under the
--- crosshair; a wrong-oil refusal comes back as the third result.
function M.getGunPourHint(gun)
    if not M.isGun(gun) then
        return nil
    end

    local vehicle = ADS_Canisters.findPourTarget(gun)
    local fillType, liters, info, source, _, _, diesel = M.getGunFluid(gun)
    local tank, reason = getGunTargetTank(gun, vehicle, gun:getCarryingPlayer(), fillType, liters, source, diesel, false)
    if reason == M.GUN_FEEDBACK.SHARED_HYDRAULIC then
        local notice, icon = ADS_Canisters.getPourBlockNotice(ADS_Canisters.FEEDBACK.POUR_SHARED_HYDRAULIC)
        return nil, icon, notice
    elseif reason ~= nil then
        return nil
    end
    if diesel then
        return g_i18n:getText("ads_skid_gun_refuel"), "images/icons/hud/hud_fuel_level.dds"
    end
    if tank ~= nil then
        return g_i18n:getText("ads_ws_detail_top_up"), "images/icons/workshop/workshop_fluid_top_up.dds"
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
        consumableKey = spec.pourConsumableKey,
        level = spec.pourLevel or 0,
        capacity = spec.pourCapacity,
        liters = (spec.pourLevel or 0) * spec.pourCapacity,
        targetIsTank = spec.pourSkidTank ~= nil or spec.pourHudTargetIsSkid or spec.pourConsumableKey == "diesel",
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

--- liters nil switches the display off; drumShare (0..1) drives the bar.
function M.showMeter(meter, liters, drumShare, pumpOn, low)
    if meter == nil then
        return
    end
    local on = liters ~= nil
    local values, point = {}, false
    if on then
        local value = math.max(liters, 0)
        if not meter.wholeLiters and value < 99.95 then
            local tenths = math.floor(value * 10 + 0.5)
            local tens = math.floor(tenths / 100)
            values = { tens > 0 and tens or nil, math.floor(tenths / 10) % 10, tenths % 10 }
            point = true
        else
            local whole = math.min(math.floor(value + 0.5), 999)
            local hundreds, tens = math.floor(whole / 100), math.floor(whole / 10) % 10
            values = { whole >= 100 and hundreds or nil, whole >= 10 and tens or nil, whole % 10 }
        end
    end
    for i = 1, 3 do
        for v = 0, 9 do
            setShown(meter, meter.digits[i][v], values[i] == v)
        end
    end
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

ADS_OilDispenser = {}
local SPEC = M.DISPENSER_SPEC

function ADS_OilDispenser.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function ADS_OilDispenser.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_OilDispenser")
    schema:register(XMLValueType.INT, "vehicle.adsOilDispenser#fillUnitIndex", "Fill unit of the drum", 1)
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#barrelNode", "Drum + hose + labels, visible while filled")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#labels", "Parent of the label shapes (..._label_<fluid>_<tier>)")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#collision", "Drum collider, disabled while empty")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#beltDrumHull", "Drum outline for tension belts, used while the drum is shown")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsOilDispenser#hoseNode", "Delivery hose connection at the pump outlet")
    schema:setXMLSpecializationType()
end

function ADS_OilDispenser.registerOverwrittenFunctions(vehicleType)
    if vehicleType.functions ~= nil and vehicleType.functions.getMeshNodes ~= nil then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", ADS_OilDispenser.getMeshNodes)
    end
end

function ADS_OilDispenser.registerEventListeners(vehicleType)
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
    M.initCollision(spec.collisionEntry)
    -- litre meter in the pump box (shapes below "pumpDisplay")
    spec.meter = self.isClient and M.collectMeter(findChild(self.rootNode, "pumpDisplay")) or nil
    spec.meterLiters = 0
    spec.meterTimer = 0
    spec.pumpOn = false
    -- driver mode: drum transfer from the handle (ACTIVATE_OBJECT, R)
    spec.vehicle = self
    spec.actionEvents = {}
    spec.barrelActionEventId = nil
    spec.driverPallet = nil
    spec.driverMode = nil
    spec.driverScanTimer = 0
    spec.driverLastRequest = nil
    spec.driverKeyWasDown = true -- a held key never fires on the first frame
    spec.barrelSoundReadyTime = nil
    ADS_OilDispenser.updateBarrel(self)
end

-- Drum handling sound: a fill change of at least this many litres that
-- starts or ends at an empty trolley is a drum put on / taken off. The gun
-- pours in small steps, so emptying the drum with it stays silent.
local BARREL_SOUND_MIN_LITERS = 5
-- Fill levels applied while loading or joining a game are not drum handling.
local BARREL_SOUND_DELAY_MS = 3000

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
    M.requestDriverTransfer(self, spec.driverPallet, spec.driverMode)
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
    spec.driverPallet, spec.driverMode = nil, nil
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

--- Client, while the local player pushes this trolley: pairs it with the
--- nearest drum pallet and keeps the R prompt + context hint current.
function ADS_OilDispenser.updateDriverAction(self, spec, dt)
    local actionEventId = spec.barrelActionEventId
    if actionEventId == nil then
        return
    end
    if not (self.getIsEntered ~= nil and self:getIsEntered()) then
        spec.driverPallet, spec.driverMode = nil, nil
        return
    end

    spec.driverScanTimer = spec.driverScanTimer - dt
    if spec.driverScanTimer <= 0 then
        spec.driverScanTimer = M.UPDATE_INTERVAL
        spec.driverPallet, spec.driverMode = M.findDriverCandidate(self)
    end

    local pallet, mode = spec.driverPallet, spec.driverMode
    local actionText = isValidVehicle(pallet) and M.getDriverActionText(mode) or nil
    local available = actionText ~= nil
    g_inputBinding:setActionEventActive(actionEventId, available)
    g_inputBinding:setActionEventTextVisibility(actionEventId, available)
    if available then
        g_inputBinding:setActionEventText(actionEventId, actionText)
        M.showDriverContext(pallet, self, mode, actionText)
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
    ADS_OilDispenser.updateBarrel(self)
    if self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
        M.register(M.dispensers, self)
    end
end

function ADS_OilDispenser:onDelete()
    M.unregister(M.dispensers, self)
end

function ADS_OilDispenser:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillTypeIndex, toolType, fillPositionData, appliedDelta)
    local spec = self[SPEC]
    if spec ~= nil and fillUnitIndex == spec.fillUnitIndex then
        ADS_OilDispenser.updateBarrel(self)
        if self.isClient and self.propertyState ~= VehiclePropertyState.SHOP_CONFIG then
            M.wakeDispenserDisplay(self)
            ADS_OilDispenser.playBarrelSound(self, spec, fillLevelDelta)
        end
    end
end

--- Client, every machine nearby: the drum was put on or taken off. Runs on
--- the synced fill change, so the server needs no extra event.
function ADS_OilDispenser.playBarrelSound(self, spec, fillLevelDelta)
    if ADS_Audio == nil or fillLevelDelta == nil or math.abs(fillLevelDelta) < BARREL_SOUND_MIN_LITERS
        or spec.barrelSoundReadyTime == nil or (g_time or 0) < spec.barrelSoundReadyTime then
        return
    end
    local liters = self:getFillUnitFillLevel(spec.fillUnitIndex) or 0
    local before = liters - fillLevelDelta
    if liters < EPSILON or before < EPSILON then
        ADS_Audio.play(self, "tool.oilDispenser.barrel")
    end
end

--- Client: the pump box display, while woken by the gun or a fill change.
function ADS_OilDispenser:onUpdate(dt)
    local spec = self[SPEC]
    if spec == nil then
        return
    end
    if self.isClient then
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
--- the drum is on the trolley (an empty drum disappears).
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
    local liters = vehicle:getFillUnitFillLevel(spec.fillUnitIndex) or 0
    local hasBarrel = liters >= EPSILON
    if spec.barrelNode ~= nil then
        setVisibility(spec.barrelNode, hasBarrel)
    end
    M.setLabels(spec.labelsNode, M.getLabelKey(vehicle:getFillUnitFillType(spec.fillUnitIndex)), hasBarrel)
    M.setCollisionEnabled(spec.collisionEntry, hasBarrel)
end

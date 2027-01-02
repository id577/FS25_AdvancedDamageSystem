-- ==========================================================
--                    FIELD SERVICE STATION
-- ==========================================================
-- adsMobileServiceWorkshop registers a parked service area independently
-- of adsServiceFluids, which binds native fill units and tethered holders.
-- Configurable stations can set the hose outlet and stowed mesh, a litre
-- display, and an access plane at the shutter for each protected supply.
-- Holder, switch and filler records carry the world reach used to preview
-- their icons. The HUD can request wrong-side dots without granting access.
-- Only reachable controls participate in selection.
-- Refill prompts reuse the shop scan for both input contexts. A compatible
-- barrel still takes priority over opening the shop from the driver's seat.
-- Crane switch progress follows the live boom pose toward the current target, including reversals.
-- adsFieldServiceSkid owns built-in equipment. The WB-600 shares the
-- configured tank layout with external stations and the Daily's holder input.
-- Its drawer and cubby share one locker that accepts the Daily's item sizes.
-- The animated drawer and crane stay on the body's own shutter timeline.
-- On the WB-600, the hoist feeds rigid chain sections with the hook stroke.
-- Both hand chains follow the same stroke, including reversals and pose restores.
-- The SU-400 uses one native bigBag connection for its four-leg sling.
-- Native attachment state selects the meshes and excludes carrier belts and service use.
-- Its roof rack has three native cargo belts. The separate crane option
-- retains the previous crane by default and leaves the other tools available.
-- When strapped down, the SU-400 locks the carrier's native belt joint in place.
-- Carrier belts leave roof cargo to the skid, including during save/stream replay.
-- On foot the sight line selects the upper row without changing the cab action.
-- New bodies and empty bodies saved before #toolSetInitialized receive
-- the three case tools once, painted to match the upper body.
-- The drawer shows those tools in their fitted pockets. Other items go on
-- the shelf above, with oversized display copies scaled to fit.
-- The locker is one shared storage reached from either side of the skid
-- (ADS_VehicleToolBox slots, shown with the tool case wheel at the marker on
-- the player's side); it follows the skid, including under tension belts.
-- Both the skid and Daily take all parts box sizes and 30 l canisters.
-- The Daily keeps both banks behind its right shutter. Saved bank width
-- preserves the legacy order when restoring items from older layouts.
-- Its exterior switches remain accessible with the shutters closed. It keeps its
-- engine fuel ahead of the service fill units. Only engine refueling tops
-- up DEF, even when the station carries ordinary diesel. The shutters guard access to
-- their tools and fillers, and parked meshes mirror native holder transfers.
-- The driver card shows the amount that fits from a nearby pallet.
-- Stationary workshops also sell bulk refills to the driver or to a player
-- beside the station. The oil gun feeds the
-- matching filler using the same native fill units. The diesel tank uses the
-- native fuel station flow from the cab or on foot. Each tank accepts one
-- diesel type at a time, including RED_DIESEL when registered. A held FC20
-- can top up the separate supply tank through its diesel filler. Station
-- guns use those same slots to replenish another station. The FC20
-- and the nozzle share vehicle fuel points, tank checks and diesel transfer.
-- The FC20 also shares the on-foot fuel dialog.
-- Fixed workshops sell the five outgoing fluids directly to the station. The
-- server rechecks the quote and charges for the volume accepted by the tanks.
-- High or buried vehicle fillers get a reachable aim point from ADS_ServicePoints.
-- Native spawned holders own all tethered tools. ADS supplies the aim points
-- and validates transfers before invoking the native possession methods.
-- The HUD selects a nearby station or fuel recipient. Marker geometry is available
-- for display outside action reach; the point's aim and server checks still require reach.
-- The side switch toggles the session's work lights through a server request.
-- On the Daily the switch and cab share native light type 1, including its
-- network event, dashboard indication and the three workshop spotlights.
-- A stopped skid provides mobile workshop service. The server unlocks the
-- fitted crane only after deployment (including the Daily's stabilizers)
-- and folds it on movement or loss of support. The heavy unit also handles light work.
-- Restores base vehicle map hotspot, Vehicles overview visibility, and reset
-- support over the inherited pallet specialization.
-- The service cart (adsPushableServiceCart) is a pushable station with
-- storage only: every mount, filler, display or switch the vehicle XML does
-- not map is simply absent. Instead of the two-sided locker it has two
-- compartments (CART_COMPARTMENTS): tools in its drawer, reached from the
-- drawer front while the drawer is open (cartDrawer, opened and closed near
-- its pull with the 620's open action), and everything else in one storage
-- the whole cart reaches from any side, which also takes medium and large
-- parts boxes. Its stored items are shown on the cart (CART DISPLAYS): the
-- case tools in the drawer's foam pockets, jumper cables coiled on the hook,
-- and parts, filters and batteries in the shelf display zones they fit. The
-- tension belts follow the worktop loads actually shown and the stored cables.
-- The whole cart, drawer included, takes the base color; bought with tools, the
-- case tool set spawns into the drawer (ADS_ToolCase.spawnToolSet).
-- A drawer transition cancels the cart wheel before its slots can change.
-- An empty cart (100 kg) can be carried. Anything in its storage makes it
-- 250 kg and push only (CART LOAD); tools in the drawer don't count. An open
-- drawer holds the cart in place (DRAWER INTERLOCK). The cart model has
-- distance levels of detail (lodDistance groups of its heavy meshes), and
-- the drawer interior and rails are hidden while the drawer is shut.

-- FS25 sources this file once per specialization. Share one registry and
-- one set of trigger hooks across all three registrations.
if ADS_MobileServiceWorkshop ~= nil and ADS_ServiceFluids ~= nil then return end
ADS_MobileServiceWorkshop = ADS_MobileServiceWorkshop or {}
local W = ADS_MobileServiceWorkshop
ADS_ServiceFluids = ADS_ServiceFluids or {}
local F = ADS_ServiceFluids
ADS_FieldServiceSkid = ADS_FieldServiceSkid or {}
local M = ADS_FieldServiceSkid
-- Daily and SU-400 design9 keep the original light crane at index 1 for older saves.
local CRANE_STANDARD, CRANE_NONE, DAILY_HEAVY = 1, 2, 3
local DAILY_WORK_MASK = 2 ^ 1 -- daily.xml light type 1
-- g_currentModName is only set while the mod's files load, not in later callbacks.
local MOD_NAME = g_currentModName
local BED_TYPE = MOD_NAME .. ".adsSuperDutyWorkshop"
local SKID_TYPE = MOD_NAME .. ".adsFieldServiceSkid"
local SPEC = "spec_" .. MOD_NAME .. ".adsFieldServiceSkid"
local WORKSHOP = "spec_" .. MOD_NAME .. ".adsMobileServiceWorkshop"
local FLUIDS = "spec_" .. MOD_NAME .. ".adsServiceFluids"
local HAND_TOOL_SPEC = "spec_" .. MOD_NAME .. ".adsHandTools"
-- Match the authored shutter order in the Daily vehicle's script.
local AIR_BAY, CHARGER_BAY, TOOLS_BAY, WELDER_BAY, REAR_BAY = 1, 2, 3, 4, 5
local BED_DRAWER = 7 -- storage alias for the tool shutter in ADS_DailyShutters
local LOCKER_SIDES = {
    {node = "skidLockerInteractionLeft", dailyMarker = "dailyLockerMarkerA", outward = -1},
    {node = "skidLockerInteractionRight", dailyMarker = "dailyLockerMarkerB", outward = 1},
}
-- Service cart: one compartment per storage, each for its own items
-- (ADS_VehicleToolBox.KIND values); slots follow in this order. Tools go in
-- the drawer, only while it is open (drawer): the player stands on the
-- marker's outward side along its local z. The rest goes in one storage
-- reached from any side (anySide) that takes parts boxes of every size
-- (allPartSizes). With the drawer open, the cursor on the drawer picks the
-- drawer (its wheel centered on the drawer), anywhere else the storage.
-- With the drawer open, the cursor picks the compartment: on the open drawer
-- (CART_DRAWER_AIM_BOX, cartDrawer space: the pan, its tools and the pull)
-- the drawer, anywhere else the storage. The client sends its choice with the
-- request (getCompartmentIndex), so the server never guesses by distance.
local CART_DRAWER_AIM_BOX = {-0.36, -0.03, -0.27, 0.36, 0.20, 0.30}
local CART_DRAWER_AIM_RANGE = 4.0
local CART_COMPARTMENTS = {
    {node = "cartDrawerLocker", axis = 3, outward = -1, slots = "CART_TOOL_SLOTS", textKey = "ads_service_cart_drawer_store",
        kinds = {tool = true, greaseGun = true, cartridge = true}, drawer = true},
    {node = "cartStorageLocker", anySide = true, slots = "CART_STORAGE_SLOTS", textKey = "ads_service_cart_storage_store",
        kinds = {canister = true, chainOil = true, partsBox = true, filter = true, battery = true}, allPartSizes = true},
}
-- Service cart displays: zone nodes per shelf group, in order of use.
-- The parts of a group shown are its highest stored slots, one per zone,
-- in slot order across the zones (M.getDisplayAssignment).
local CART_DISPLAY_ZONES = {
    lower = {"cartDisplayLower1", "cartDisplayLower2"},
    -- Middle shelf: four 190 mm spots; their nodes turn items long side front to back.
    middle = {"cartDisplayMiddle1", "cartDisplayMiddle2", "cartDisplayMiddle3", "cartDisplayMiddle4"},
    -- Top shelf: the battery at the handle end, a 2 x 2 group of filters beside it.
    battery = {"cartDisplayBattery"},
    top = {"cartDisplayTop1", "cartDisplayTop2", "cartDisplayTop3", "cartDisplayTop4"},
    -- The nose end of the top: a grease gun from the drawer, lying across the cart.
    greaseGun = {"cartDisplayGreaseGun"},
}
local CART_DISPLAY_GROUPS = {"lower", "middle", "battery", "top", "greaseGun"}
-- Collision of the items shown above the worktop (the shelves lie inside the
-- body's collision): one box per battery grade, one per filter spot.
local CART_DISPLAY_COLLISIONS = {
    battery = {{S = "displayBatterySCollision", M = "displayBatteryMCollision", L = "displayBatteryLCollision"}},
    top = {"displayTop1Collision", "displayTop2Collision", "displayTop3Collision", "displayTop4Collision"},
    greaseGun = {"displayGreaseGunCollision"},
}
local BATTERY_GRADES = {"S", "M", "L"}
local JUMPER_CABLES_XML = "objects/jumperCables/jumperCablesItem.xml"
-- Service cart paint: the cart body and the drawer follow the base color.
-- The i3d shapes carry no slot names; they are bound before the color
-- configurations apply.
local CART_PAINT_SLOTS = {
    {node = "cartFramePaint", slot = "adsServiceCartPaint"},
    {node = "cartDrawerPaint", slot = "adsServiceCartPaint"},
    {node = "cartDrawerInteriorPaint", slot = "adsServiceCartPaint"},
}
local FILLERS = {"skidFillMotorOil", "skidFillUtto", "skidFillHydraulic", "skidFillCoolant", "skidFillDiesel"}
local SERVICE_TANK_COUNT = 4
local REFILL_TANK_COUNT = SERVICE_TANK_COUNT + 1 -- includes the separate diesel supply
local TANK_DISPLAYS = {"skidDisplayMotorOil", "skidDisplayUtto", "skidDisplayHydraulic", "skidDisplayCoolant"}
local MIN_TRANSFER = 0.001
local stations = {}
local portableFuelNodes = {}
local workshops = {}
-- Service carts: storage only, so neither a fluid station nor a workshop.
local carts = {}
local driver = {}
local onFoot = {}
local toolMounts = {
    {type = "ADSSKIDGUN_MOTOROIL", outlet = "skidHoseMotorOil", stowedHose = "skidStowedHoseMotorOil", tank = 1,
        icon = "images/icons/service/fieldServiceSkid/motorOilGun.dds"},
    {type = "ADSSKIDGUN_UTTO", outlet = "skidHoseUtto", stowedHose = "skidStowedHoseUtto", tank = 2,
        icon = "images/icons/service/fieldServiceSkid/uttoGun.dds"},
    {type = "ADSSKIDGUN_HYDRAULIC", outlet = "skidHoseHydraulic", stowedHose = "skidStowedHoseHydraulic", tank = 3,
        icon = "images/icons/service/fieldServiceSkid/hydraulicOilGun.dds"},
    {type = "ADSSKIDGUN_COOLANT", outlet = "skidHoseCoolant", stowedHose = "skidStowedHoseCoolant", tank = 4,
        icon = "images/icons/service/fieldServiceSkid/coolantGun.dds"},
    {type = "ADSSKIDGUN_DIESEL", outlet = "skidHoseDiesel", stowedHose = "skidStowedHoseDiesel", diesel = true,
        icon = "images/icons/service/fieldServiceSkid/dieselGun.dds"},
    {type = "ADSAIRGUN", outlet = "skidHoseAirGun", bay = AIR_BAY, icon = "images/icons/service/radial/airBlower.dds"},
    {type = "ADSCHARGERCABLES", outlet = "skidCablesStart", bay = CHARGER_BAY, icon = "images/icons/service/jumperCables.dds"},
    {type = "ADSSKIDWASTE_OIL", outlet = "skidWasteOilPort", tank = 6, waste = true,
        icon = "images/icons/service/radial/oilDrainHose.dds"},
    {type = "ADSSKIDWASTE_COOLANT", outlet = "skidWasteCoolantPort", tank = 7, waste = true,
        icon = "images/icons/service/radial/oilDrainHose.dds"},
}
-- The two waste tanks of a station, lower and upper as their hoses are named.
local WASTE_MOUNTS = {"ADSSKIDWASTE_OIL", "ADSSKIDWASTE_COOLANT"}
local mountsByType = {}
for index, mount in ipairs(toolMounts) do
    mountsByType[mount.type] = index
end
local pendingEquip

function M.isDailyServiceStation(station)
    local spec = station ~= nil and station[SPEC] or nil
    return spec ~= nil and spec.isDaily == true
end

local isDaily = M.isDailyServiceStation

function M.isServiceBody(station)
    local spec = station ~= nil and station[SPEC] or nil
    return spec ~= nil and spec.isBed == true
end

local isBed = M.isServiceBody

-- Built-in stations keep their authored layouts and locker save keys.
-- Configurable tanks never imply a locker, crane, switches or pallet overrides.
local function fluidSpec(station)
    return station[SPEC] or station[FLUIDS]
end

local function getToolBay(station, slot)
    if isDaily(station) then return toolMounts[slot].bay or REAR_BAY end
    local spec = fluidSpec(station)
    return spec ~= nil and spec.toolBays ~= nil and spec.toolBays[slot] or nil
end

local function isBayOpen(station, bay)
    return bay == nil
        or (station.adsGetIsDailyServiceBayOpen ~= nil and station:adsGetIsDailyServiceBayOpen(bay))
end

local function isHolderBayOpen(holder)
    local slot = mountsByType[holder.holderType]
    return slot ~= nil and isBayOpen(holder.parent, getToolBay(holder.parent, slot))
end

local function isOnServiceBaySide(station, player, bay)
    if isBed(station) then
        -- The upper guns, external diesel nozzle and drain ports all face
        -- rearward. The compressor, jump pack and moving drawer face left.
        if player == nil or player.rootNode == nil or player.rootNode == 0 then return false end
        if bay == AIR_BAY or bay == BED_DRAWER then
            local x = worldToLocal(station.rootNode, getWorldTranslation(player.rootNode))
            return x > 1
        end
    elseif bay == nil then
        return true
    end
    if not isDaily(station) then
        local spec = fluidSpec(station)
        local plane = spec ~= nil and spec.accessPlane or nil
        if plane == nil then return true end
        if player.rootNode == nil or player.rootNode == 0 then return false end
        local _, _, z = worldToLocal(plane, getWorldTranslation(player.rootNode))
        return z < 0
    end
    if player.rootNode == nil or player.rootNode == 0 then return false end
    local node = station.rootNode
    if bay == REAR_BAY then node = station[SPEC].dailyRearPlane end
    if node == nil or node == 0 then return false end
    local x, _, z = worldToLocal(node, getWorldTranslation(player.rootNode))
    if bay == REAR_BAY then return z < 0 end
    if bay == AIR_BAY or bay == TOOLS_BAY then return x > 0 end
    return x < 0
end

local function getTankOffset(station)
    return isDaily(station) and 1 or 0
end

local function isSuspended(station)
    return station.typeName == SKID_TYPE and station:getAttacherVehicle() ~= nil
end

local function isStopped(station)
    if isSuspended(station) then return false end
    local limit = ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
    if math.abs(station:getLastSpeed()) > limit
        or (station.adsGetIsServiceCraneReady ~= nil and math.abs(station:getLastSpeed(true)) > limit)
        or math.abs(station.lastSpeedReal or 0) * 3600 > limit then
        return false
    end
    -- Secured cargo can report zero speed while its carrier is moving. The
    -- native mount lookup covers belts and forks; true follows attached trailers.
    local carrier = station.getDynamicMountObject ~= nil and station:getDynamicMountObject() or nil
    return carrier == nil or carrier.getLastSpeed == nil or math.abs(carrier:getLastSpeed(true)) <= limit
end

local function getDistanceSquaredToMarker(node, x, y, z)
    local nx, ny, nz = getWorldTranslation(node)
    return (x - nx) ^ 2 + (y - ny) ^ 2 + (z - nz) ^ 2
end

local function isOnLockerSide(side, x, z)
    local along = side.axis == 3 and z or x
    return side.anySide or along * side.outward > 0
end

local function canUse(station, player, index, tolerance)
    local spec = station[SPEC]
    local side = spec ~= nil and spec.lockers[index]
    if not side or side.node == nil or side.node == 0 or station.isDeleted
        or player == nil or player.rootNode == nil or player.rootNode == 0 or player:getIsInVehicle()
        or not isBayOpen(station, side.bay) or not isOnServiceBaySide(station, player, side.bay) then
        return false
    end
    if side.drawer and not spec.drawerOpen then return false end
    if spec.isBed and not isStopped(station) then return false end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(side.node, x, y, z)
    local limits = ADS_Config.FIELD_SERVICE_SKID
    local reach = limits.LOCKER_REACH + (tolerance or 0)
    local distanceSquared = dx * dx + dy * dy + dz * dz
    if side.shelfNode ~= nil then
        distanceSquared = math.min(distanceSquared, getDistanceSquaredToMarker(side.shelfNode, x, y, z))
    end
    return isOnLockerSide(side, dx, dz) and distanceSquared <= reach * reach
        and math.abs(station:getLastSpeed()) <= limits.LOCKER_MAX_SPEED_KMH
        and g_currentMission.accessHandler:canPlayerAccess(station, player), distanceSquared
end

function M.isStation(station)
    return station ~= nil and station[SPEC] ~= nil and not station.isDeleted and not station.isDeleting
end

function M.isFluidStation(station)
    return station ~= nil and not station.isDeleted and not station.isDeleting
        and (station[SPEC] ~= nil or (station[FLUIDS] ~= nil and station[FLUIDS].configured == true))
end

function M.getWorkshopStations()
    return workshops
end

local function invalidateWorkshopSites()
    if ADS_Workshop ~= nil and ADS_Workshop.invalidateFieldServiceSkidSites ~= nil then
        ADS_Workshop.invalidateFieldServiceSkidSites()
    end
end

function M.isWorkshopActive(station)
    return station ~= nil and not station.isDeleted and not station.isDeleting
        and (station[WORKSHOP] ~= nil or station[SPEC] ~= nil) and isStopped(station)
end

function M.isWorkshopCraneReady(station)
    if not M.isWorkshopActive(station) then return false end
    local spec = station[SPEC]
    if spec ~= nil and not spec.isBed then return spec.craneType ~= CRANE_NONE and spec.craneReady == true end
    if station.adsGetIsServiceCraneReady ~= nil then return station:adsGetIsServiceCraneReady() end
    return station[WORKSHOP] ~= nil and station[WORKSHOP].lightCrane == true
end

function M.isWorkshopHeavyCraneReady(station)
    local spec = station and station[SPEC]
    return spec ~= nil and spec.isDaily == true and spec.craneType == DAILY_HEAVY
        and M.isWorkshopCraneReady(station)
end

function W.prerequisitesPresent(specializations)
    return true
end

function W.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_MobileServiceWorkshop")
    schema:register(XMLValueType.NODE_INDEX, "vehicle.adsMobileServiceWorkshop#node", "Service area center")
    schema:register(XMLValueType.FLOAT, "vehicle.adsMobileServiceWorkshop#radius", "Service radius in metres")
    schema:register(XMLValueType.BOOL, "vehicle.adsMobileServiceWorkshop#lightCrane", "Fixed light crane", false)
    schema:setXMLSpecializationType()
end

function W.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onRegistered", "onDelete"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, W)
    end
end

function W:onLoad()
    local spec, xml = self[WORKSHOP], self.xmlFile
    local key = "vehicle.adsMobileServiceWorkshop"
    spec.node = xml:getValue(key .. "#node", nil, self.components, self.i3dMappings)
    spec.radius = xml:getValue(key .. "#radius", ADS_Config.FIELD_SERVICE_SKID.WORKSHOP_RADIUS)
    spec.lightCrane = xml:getValue(key .. "#lightCrane", false)
end

function W:onRegistered()
    workshops[self] = true
    invalidateWorkshopSites()
end

function W:onDelete()
    if workshops[self] then
        workshops[self] = nil
        invalidateWorkshopSites()
    end
end

function M.getWorkshopArea(station)
    local spec = station[WORKSHOP]
    if spec == nil then return station.rootNode, ADS_Config.FIELD_SERVICE_SKID.WORKSHOP_RADIUS end
    if spec.node == 0 or spec.radius <= 0 then return nil end
    return spec.node or station.rootNode, spec.radius
end

-- ==========================================================
--                      LOCKER STORAGE
-- ==========================================================
-- ADS_VehicleToolBox keeps the slots, items and saving; ADS_ToolCase draws
-- the wheel. Access: the marker on the player's side of the skid, within
-- LOCKER_REACH, while the skid stands still. Both Daily banks sit behind
-- ShutterWeld and use separate markers. The cart's open drawer and the Daily
-- banks use cursor selection; storage requests carry the selected index.

local function getPinnedDailyLocker(station, player)
    if player ~= nil and player == g_localPlayer and ADS_ServicePointHud ~= nil
        and ADS_ServicePointHud.isCaseWheelOpenOn ~= nil
        and ADS_ServicePointHud.isCaseWheelOpenOn(station, player, true) then
        return station[SPEC].aimedLocker
    end
end

local function getLockerAimScore(node, distanceSquared, ox, oy, oz, dx, dy, dz)
    if ox ~= nil and dx ~= nil then
        local x, y, z = getWorldTranslation(node)
        x, y, z = x - ox, y - oy, z - oz
        local along = x * dx + y * dy + z * dz
        -- Compare the markers' angle to the ray, independent of their depth.
        if along > 0 then return along * along / (x * x + y * y + z * z) end
    end
    return -distanceSquared
end

local function getLocalLockerAim(player)
    if player ~= nil and player == g_localPlayer and player.targeter ~= nil and player.targeter.getLastLookRay ~= nil then
        return player.targeter:getLastLookRay()
    end
end

local function getDailyLockerSide(station, player, tolerance)
    local spec = station[SPEC]
    local pinned = getPinnedDailyLocker(station, player)
    if pinned ~= nil then
        if canUse(station, player, pinned, tolerance) then return spec.lockers[pinned], pinned end
        return nil
    end

    local ox, oy, oz, dx, dy, dz = getLocalLockerAim(player)
    local bestIndex, bestScore, bestInReach
    local reach = ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH
    for index, side in ipairs(spec.lockers) do
        local usable, distanceSquared = canUse(station, player, index, tolerance)
        if usable then
            local score = getLockerAimScore(side.markerNode or side.node, distanceSquared, ox, oy, oz, dx, dy, dz)
            local inReach = distanceSquared <= reach * reach
            if bestIndex == nil or (inReach and not bestInReach) or (inReach == bestInReach and score > bestScore) then
                bestIndex, bestScore, bestInReach = index, score, inReach
            end
        end
    end
    if player ~= nil and player == g_localPlayer then spec.aimedLocker = bestIndex end
    if bestIndex ~= nil then return spec.lockers[bestIndex], bestIndex end
end

--- The locker side, bank or compartment the player can use. During a
--- request, honor the selected index. Local aim selects a Daily bank or
--- an open cart drawer. Search normal reach before applying tolerance.
local function getLockerSide(station, player, tolerance)
    if not M.isStation(station) then return nil end
    local spec = station[SPEC]
    local lockers = spec.lockers
    -- Server, during a client's request: the compartment that client chose.
    local request = spec.requestCompartment
    if request ~= nil and request.player == player then
        local side = lockers[request.index]
        if side ~= nil and canUse(station, player, request.index, tolerance) then return side, request.index end
        return nil
    end
    if spec.isDaily then return getDailyLockerSide(station, player, tolerance) end
    -- The local player at an open cart drawer: the cursor decides. While the
    -- wheel is open its choice holds, as its sectors are picked by aim too.
    local aimed = nil
    if spec.drawer ~= nil and spec.drawerOpen and player ~= nil and player == g_localPlayer then
        local wheelOpen = ADS_ServicePointHud ~= nil and ADS_ServicePointHud.isCaseWheelOpenOn ~= nil
            and ADS_ServicePointHud.isCaseWheelOpenOn(station, player)
        if not wheelOpen or spec.aimedDrawer == nil then
            spec.aimedDrawer = M.isAimedAtDrawer(station, player)
        end
        aimed = spec.aimedDrawer
    end
    for index, side in ipairs(lockers) do
        if (aimed == nil or side.drawer == aimed) and canUse(station, player, index) then return side, index end
    end
    if tolerance == nil or tolerance <= 0 then return nil end
    for index, side in ipairs(lockers) do
        if (aimed == nil or side.drawer == aimed) and canUse(station, player, index, tolerance) then
            return side, index
        end
    end
end

--- Whether the local player's cursor (the targeter's look ray) is on the
--- cart's open drawer: a ray test against the drawer's box, which moves with it.
function M.isAimedAtDrawer(station, player)
    local spec = station[SPEC]
    if spec.drawer == nil or player == nil or player.targeter == nil
        or player.targeter.getLastLookRay == nil then return false end
    local ox, oy, oz, dx, dy, dz = player.targeter:getLastLookRay()
    if ox == nil or dx == nil then return false end
    ox, oy, oz = worldToLocal(spec.drawer, ox, oy, oz)
    dx, dy, dz = worldDirectionToLocal(spec.drawer, dx, dy, dz)
    local box = CART_DRAWER_AIM_BOX
    local near, far = 0, CART_DRAWER_AIM_RANGE
    local origin, direction = {ox, oy, oz}, {dx, dy, dz}
    for axis = 1, 3 do
        local o, d, lo, hi = origin[axis], direction[axis], box[axis], box[axis + 3]
        if math.abs(d) < 1e-6 then
            if o < lo or o > hi then return false end
        else
            local t1, t2 = (lo - o) / d, (hi - o) / d
            if t1 > t2 then t1, t2 = t2, t1 end
            near, far = math.max(near, t1), math.min(far, t2)
            if near > far then return false end
        end
    end
    return true
end

--- Client: the compartment index the local player uses (sent with a storage
--- request), 0 for a locker without compartments; nil blocks a Daily request
--- when no bank is available.
function M.getCompartmentIndex(station, player)
    if isDaily(station) then
        local _, index = getLockerSide(station, player)
        return index
    end
    if not M.isCart(station) then return 0 end
    local _, index = getLockerSide(station, player)
    return index or 0
end

--- Server: scope the locker checks of one request to the compartment the
--- requesting client chose (nil index: back to the distance rules).
function M.setRequestCompartment(station, player, index)
    if not M.isStation(station) then return end
    local lockers = station[SPEC].lockers
    station[SPEC].requestCompartment = index ~= nil and (isDaily(station) or lockers[index] ~= nil)
        and {player = player, index = index} or nil
end

local function hasCompartments(station)
    return M.isStation(station) and station[SPEC].compartments == true
end

-- Store button of the tool case wheel at the locker ("... (%d/%d)").
M.STORE_TEXT_KEY = "ads_field_service_skid_locker_store"

function M.getStorageSlotCount(station)
    local config = ADS_Config.FIELD_SERVICE_SKID
    if isBed(station) then return math.min(config.CART_TOOL_SLOTS, ADS_VehicleToolBox.MAX_SLOTS) end
    if hasCompartments(station) then
        local count = 0
        for _, side in ipairs(station[SPEC].lockers) do count = count + side.count end
        return count
    end
    if isDaily(station) then
        return math.min(config.TRUCK_STORAGE_SLOTS or config.STORAGE_SLOTS, ADS_VehicleToolBox.MAX_STORED_SLOTS)
    end
    return math.min(config.STORAGE_SLOTS, ADS_VehicleToolBox.MAX_SLOTS)
end

--- First slot and slot count the player uses: the whole skid or SU-400 locker,
--- the selected Daily bank, or the cart compartment within reach.
function M.getCompartment(station, player, tolerance)
    if hasCompartments(station) then
        local side = getLockerSide(station, player, tolerance)
        if side == nil then return nil end
        return side.first, side.count
    end
    local count = M.getStorageSlotCount(station)
    if not isDaily(station) then return 1, count end
    local _, index = getLockerSide(station, player, tolerance)
    if index == nil then return nil end
    local firstBankCount = math.ceil(count / 2)
    if index == 1 then return 1, firstBankCount end
    return firstBankCount + 1, count - firstBankCount
end

--- Whether the compartment the player uses takes this ADS_VehicleToolBox kind.
--- Without a player, or out of reach, any compartment of the cart counts.
function M.acceptsKind(station, kind, player)
    if not hasCompartments(station) then return true end
    local side = player ~= nil and getLockerSide(station, player,
        ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX.SERVER_DISTANCE_TOLERANCE) or nil
    if side ~= nil then return side.kinds[kind] == true end
    for _, compartment in ipairs(station[SPEC].lockers) do
        if compartment.kinds[kind] then return true end
    end
    return false
end

function M.acceptsLargeCanister(station, capacity)
    return not hasCompartments(station) and capacity ~= nil
        and math.abs(capacity - ADS_Config.FIELD_SERVICE_SKID.LOCKER_LARGE_CANISTER_LITERS) <= 0.5
end

function M.acceptsAllPartSizes(station)
    if not hasCompartments(station) then return true end
    for _, compartment in ipairs(station[SPEC].lockers) do
        if compartment.allPartSizes then return true end
    end
    return false
end

--- Store button of the shared TOOLS locker or the cart compartment within reach.
function M.getStoreTextKey(station, player)
    if isBed(station) then return "ads_sd_tools_store" end
    if not hasCompartments(station) or player == nil then return nil end
    local side = getLockerSide(station, player)
    return side ~= nil and side.textKey or nil
end

--- ADS_VehicleToolBox access rule: nil when allowed, otherwise a FEEDBACK code.
function M.getStorageBlock(station, player, tolerance)
    if getLockerSide(station, player, tolerance) == nil then
        return ADS_VehicleToolBox.FEEDBACK.UNAVAILABLE
    end
    return nil
end

-- The drawer and shelf are two markers for the same slots. Keep the chosen
-- marker fixed while the player aims at the wheel's sectors.
local function getBedStorageMarker(station, player, side, reachable, previewOnly)
    local drawer, shelf = side.node, side.shelfNode
    if shelf == nil then
        if reachable then return drawer end
        local x, y, z = getWorldTranslation(player.rootNode)
        return drawer, math.sqrt(getDistanceSquaredToMarker(drawer, x, y, z)) - ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH
    end

    local x, y, z = getWorldTranslation(player.rootNode)
    local drawerDistance = getDistanceSquaredToMarker(drawer, x, y, z)
    local shelfDistance = getDistanceSquaredToMarker(shelf, x, y, z)
    local reach = ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH
    local spec = station[SPEC]
    local marker = not previewOnly and player == g_localPlayer and spec.bedStorageMarker or nil
    if reachable and drawerDistance > reach * reach then
        marker = shelf
    elseif reachable and shelfDistance > reach * reach then
        marker = drawer
    elseif marker == nil or not (ADS_ServicePointHud ~= nil and ADS_ServicePointHud.isCaseWheelOpenOn ~= nil
        and ADS_ServicePointHud.isCaseWheelOpenOn(station, player)) then
        local ox, oy, oz, dx, dy, dz = getLocalLockerAim(player)
        local drawerScore = getLockerAimScore(drawer, drawerDistance, ox, oy, oz, dx, dy, dz)
        local shelfScore = getLockerAimScore(shelf, shelfDistance, ox, oy, oz, dx, dy, dz)
        marker = shelfScore > drawerScore and shelf or drawer
    end
    if not previewOnly and player == g_localPlayer then spec.bedStorageMarker = marker end
    if not reachable then return marker, math.sqrt(math.min(drawerDistance, shelfDistance)) - reach end
    return marker
end

--- Node of the storage wheel marker the player can use.
function M.getStorageMarker(station, player)
    local side = getLockerSide(station, player)
    if side == nil then return nil end
    if isBed(station) then return getBedStorageMarker(station, player, side, true) end
    return side.markerNode or side.node
end

--- A station whose locker the player can use, found by distance: the wheel
--- does not depend on the player's targeter hitting the skid.
function M.getNearStorage(player)
    for station in pairs(stations) do
        if getLockerSide(station, player) ~= nil then return station end
    end
    for cart in pairs(carts) do
        if getLockerSide(cart, player) ~= nil then return cart end
    end
end

local function canFill(station, player)
    if not M.isFluidStation(station) or player == nil then return false end
    if station[SPEC] == nil or isBed(station) then
        if not isStopped(station) then return false end
    elseif math.abs(station:getLastSpeed()) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH then
        return false
    end
    return g_currentMission.accessHandler:canPlayerAccess(station, player)
end

-- ==========================================================
--                      CART DISPLAYS
-- ==========================================================
-- Client: the service cart shows what it stores. Case tools in the
-- drawer sit in their foam pockets in their own colors (ADS_ToolCase pocket
-- visuals); jumper cables in the drawer show as the coil on the hook. Of the
-- cart storage, medium parts boxes go to the lower shelf, small boxes and the
-- small and medium air filters to the middle shelf, a battery to the top
-- shelf's handle end and the loose oil, fuel and hydraulic filters to the four
-- spots beside it; a grease gun stored in the drawer lies on the nose end of
-- the top. Large boxes, the large air filter and canisters fit no zone and are
-- only stored. Each zone shows a copy of the stored object itself at
-- 90 % size, so its model, labels and color are the item's. The battery,
-- filter and grease gun spots on the worktop collide only while they hold an
-- item, on every machine alike, dedicated server included (updateDisplayCollisions).
-- Refreshed with the other storage visuals (ADS_VehicleToolBox, 250 ms);
-- a zone only changes when its item does.

--- Display group of a stored item ("lower", "middle", "battery", "top",
--- "greaseGun") or nil.
function M.getDisplayGroup(item, kind)
    if kind == ADS_VehicleToolBox.KIND.BATTERY then return "battery" end
    if kind == ADS_VehicleToolBox.KIND.GREASE_GUN then return "greaseGun" end
    if kind == ADS_VehicleToolBox.KIND.FILTER then
        -- Loose oil, fuel and hydraulic filters (at most 134 x 134 x 226 mm) stand
        -- on top; the longer air filter lies on the middle shelf, except the
        -- large one, which does not fit a spot there.
        if ADS_SparePartsBox.isLooseFilter(item) then return "top" end
        return M.getGradeName(item) ~= "L" and "middle" or nil
    end
    if kind == ADS_VehicleToolBox.KIND.PARTS_BOX then
        local size = ADS_SparePartsBox.getSizeName(ADS_SparePartsBox.getState(item))
        if size == "S" then return "middle" end
        if size == "M" then return "lower" end
    end
    return nil
end

--- Size grade (S, M or L) of a stored air filter or battery.
function M.getGradeName(item)
    local gradeIndex = ADS_ConsumablePack ~= nil and ADS_ConsumablePack.getSelection(item) or nil
    return BATTERY_GRADES[gradeIndex or 1] or "S"
end

--- Which stored item each zone shows. entries: {slot, group} in any order;
--- zoneCounts: zones per group. Returns {[group] = {[zone] = slot}}: the
--- highest slots of a group win, shown in slot order across its zones.
function M.getDisplayAssignment(entries, zoneCounts)
    local byGroup = {}
    for _, entry in ipairs(entries) do
        if entry.group ~= nil and (zoneCounts[entry.group] or 0) > 0 then
            byGroup[entry.group] = byGroup[entry.group] or {}
            table.insert(byGroup[entry.group], entry.slot)
        end
    end
    local result = {}
    for group, slots in pairs(byGroup) do
        table.sort(slots)
        local zones = zoneCounts[group]
        local skip = math.max(0, #slots - zones)
        result[group] = {}
        for index = skip + 1, #slots do
            result[group][index - skip] = slots[index]
        end
    end
    return result
end

--- The service cart: its compartments replace the skid's locker sides. Known
--- on every machine (the display exists on clients only).
function M.isCart(vehicle)
    return M.isStation(vehicle) and vehicle[SPEC].compartments == true
end

local function getCompartmentWith(station, flag)
    for _, compartment in ipairs(station[SPEC].lockers) do
        if compartment[flag] then return compartment end
    end
end

local function hasStoredJumperCables(items, drawer)
    if drawer == nil then return false end
    for slot = drawer.first, drawer.first + drawer.count - 1 do
        local item = items[slot]
        local filename = item ~= nil and not item.isDeleted and item.configFileName or nil
        if filename ~= nil and filename:gsub("\\", "/"):lower():sub(-#JUMPER_CABLES_XML) == JUMPER_CABLES_XML:lower() then
            return true
        end
    end
    return false
end

local function deleteCopy(copies, key)
    local copy = copies[key]
    if copy ~= nil and entityExists(copy.node) then delete(copy.node) end
    copies[key] = nil
end

local function cloneStoredItem(item)
    local source = item.rootNode
    if source == nil or source == 0 or not entityExists(source) then return nil end
    local copy = clone(source, false, false, false)
    if copy == nil or copy == 0 then return nil end
    ADS_Utils.removeClonedAudio(copy)
    setRigidBodyType(copy, RigidBodyType.NONE)
    setVisibility(copy, true)
    return copy
end

--- The cart scales each stored copy about its base, which rests on the zone.
local function createCopy(item, parent)
    local copy = cloneStoredItem(item)
    if copy == nil then return nil end
    link(parent, copy)
    setTranslation(copy, 0, 0, 0)
    setRotation(copy, 0, 0, 0)
    local scale = ADS_Config.FIELD_SERVICE_SKID.CART_DISPLAY_SCALE
    setScale(copy, scale, scale, scale)
    return copy
end

--- Enables the collision of a zone for its shown item (the box of the
--- battery's grade), disables it while the zone is empty.
local function setZoneCollision(collisions, group, zone, item)
    local boxes = collisions[group] ~= nil and collisions[group][zone] or nil
    if boxes == nil then return end
    local grade = item ~= nil and group == "battery" and M.getGradeName(item) or nil
    for name, entry in pairs(boxes) do
        ADS_OilBarrels.setCollisionEnabled(entry, item ~= nil and (grade == nil or grade == name))
    end
end

--- Whether any slot of the cart holds another item (or its item was deleted)
--- since the last refresh; remembers the current contents. Allocation free:
--- the idle refresh of an unchanged cart ends here.
local function contentsChanged(station, display, items)
    local changed = false
    for _, compartment in ipairs(station[SPEC].lockers) do
        for slot = compartment.first, compartment.first + compartment.count - 1 do
            local item = items[slot]
            local current = item ~= nil and not item.isDeleted and item or false
            if display.shown[slot] ~= current then
                display.shown[slot] = current
                changed = true
            end
        end
    end
    return changed
end

--- Which slot each display zone shows ({[group] = {[zone] = slot}}), from the
--- synchronized slots: the same on the server and every client.
local function getCartAssignment(station, items)
    local drawer = getCompartmentWith(station, "drawer")
    local storage = getCompartmentWith(station, "anySide")
    if storage == nil then return {} end
    local entries, zoneCounts = {}, {}
    for _, group in ipairs(CART_DISPLAY_GROUPS) do zoneCounts[group] = #CART_DISPLAY_ZONES[group] end
    -- Both compartments: the drawer's grease gun shows on the top as well.
    for _, compartment in ipairs(drawer ~= nil and {drawer, storage} or {storage}) do
        for slot = compartment.first, compartment.first + compartment.count - 1 do
            local item = items[slot]
            if item ~= nil and not item.isDeleted then
                local kind = ADS_VehicleToolBox.getItemKind(item, station)
                table.insert(entries, {slot = slot, group = M.getDisplayGroup(item, kind)})
            end
        end
    end
    return M.getDisplayAssignment(entries, zoneCounts)
end

--- Native belt geometry queries the current assignment on every machine.
--- Copy the native list before adding cargo so it stays valid for an empty cart.
function M:getMeshNodes(superFunc)
    local baseNodes = superFunc(self)
    local cargo = M.isCart(self) and self[SPEC].beltCargoNodes or nil
    if cargo == nil then return baseNodes end

    local items = ADS_VehicleToolBox.getSlots(self)
    local assignment = getCartAssignment(self, items)
    local nodes = {}
    for _, node in ipairs(baseNodes) do
        nodes[#nodes + 1] = node
    end
    if assignment.battery ~= nil then
        local battery = items[assignment.battery[1]]
        nodes[#nodes + 1] = cargo.battery[M.getGradeName(battery)]
    end
    if assignment.top ~= nil then
        for zone in ipairs(assignment.top) do
            nodes[#nodes + 1] = cargo.top[zone]
        end
    end
    if assignment.greaseGun ~= nil then
        nodes[#nodes + 1] = cargo.greaseGun
    end
    if cargo.jumperCables ~= nil and hasStoredJumperCables(items, getCompartmentWith(self, "drawer")) then
        nodes[#nodes + 1] = cargo.jumperCables
    end
    return nodes
end

--- Every machine, dedicated server included: a worktop spot collides while
--- the shared assignment gives it an item (the box of the battery's grade).
--- The server calls it after each change of contents (onStorageChanged),
--- clients with their display refresh.
function M.updateDisplayCollisions(station, items, assignment)
    local collisions = M.isCart(station) and station[SPEC].displayCollisions or nil
    if collisions == nil then return end
    items = items or ADS_VehicleToolBox.getSlots(station)
    assignment = assignment or getCartAssignment(station, items)
    for group, zones in pairs(collisions) do
        for zone in pairs(zones) do
            local slot = assignment[group] ~= nil and assignment[group][zone] or nil
            setZoneCollision(collisions, group, zone, slot ~= nil and items[slot] or nil)
        end
    end
end

function M.updateCartVisuals(station)
    if not M.isCart(station) or not station.isClient or ADS_Utils.isHeadlessServer() then return end
    local display = station[SPEC].display
    if display == nil then return end
    local items = ADS_VehicleToolBox.getSlots(station)
    -- Refreshed every 250 ms with the other storage visuals: only a change of
    -- contents, or a copy that could not be made yet, rebuilds the displays.
    if not contentsChanged(station, display, items) and not display.incomplete then return end
    display.incomplete = false
    local drawer = getCompartmentWith(station, "drawer")
    if drawer ~= nil then
        ADS_ToolCase.updatePocketVisuals(station, display.tools, drawer.first, drawer.count)
        if display.jumperCoil ~= nil then
            setVisibility(display.jumperCoil, hasStoredJumperCables(items, drawer))
        end
    end
    if getCompartmentWith(station, "anySide") == nil then return end
    local assignment = getCartAssignment(station, items)
    M.updateDisplayCollisions(station, items, assignment)
    for _, group in ipairs(CART_DISPLAY_GROUPS) do
        for zone, node in ipairs(display.zones[group]) do
            local key = group .. zone
            local slot = assignment[group] ~= nil and assignment[group][zone] or nil
            local item = slot ~= nil and items[slot] or nil
            local copy = display.copies[key]
            if copy ~= nil and copy.item ~= item then
                deleteCopy(display.copies, key)
                copy = nil
            end
            if item ~= nil and copy == nil then
                local node2 = createCopy(item, node)
                if node2 ~= nil then
                    display.copies[key] = {node = node2, item = item}
                else
                    display.incomplete = true
                end
            end
        end
    end
end

function M.clearCartVisuals(station)
    local display = station[SPEC] ~= nil and station[SPEC].display or nil
    if display == nil then return end
    ADS_ToolCase.clearPocketVisuals(display.tools)
    for key in pairs(display.copies) do deleteCopy(display.copies, key) end
    display.shown, display.incomplete = {}, false
    local collisions = station[SPEC].displayCollisions or {}
    for group, zones in pairs(collisions) do
        for zone in pairs(zones) do setZoneCollision(collisions, group, zone, nil) end
    end
end

-- ==========================================================
--                  SERVICE BODY TOOL SHELF
-- ==========================================================

-- The mapped anchor is centered on the rubber floor, +Z toward the lip.
-- Reserve clearance to the walls, shutter, ceiling and neighboring objects.
local BED_SHELF_WIDTH, BED_SHELF_DEPTH, BED_SHELF_HEIGHT = 0.62, 0.36, 0.375
local BED_SHELF_EDGE, BED_SHELF_GAP, BED_SHELF_LIMIT = 0.025, 0.018, 4
local USABLE_WIDTH = BED_SHELF_WIDTH - 2 * BED_SHELF_EDGE
local USABLE_DEPTH = BED_SHELF_DEPTH - 2 * BED_SHELF_EDGE
-- Footprints in the tool's first floor pose, from the parked item models.
-- Offsets give the root relative to the center of the footprint. A second
-- pose swaps width and depth and turns the whole footprint a quarter turn.
local BED_SHELF_POSES = {
    batteryTesterItem = {width = 0.255, depth = 0.242, x = 0.0315, z = -0.063, yaw = math.pi * 0.5},
    jumperCablesItem =  {width = 0.434, depth = 0.289, x = 0, z = -0.0185, yaw = math.pi},
    airGunItem =        {width = 0.314, depth = 0.289, x = 0.016, z = -0.0105, yaw = math.pi * 0.5},
    greaseGunItem =     {width = 0.449, depth = 0.262, x = -0.0135, z = 0.012, yaw = math.pi * 1.5},
    greaseCartridge =   {width = 0.238, depth = 0.057, x = 0, z = 0.0005, yaw = math.pi},
}

local function getBedShelfPose(item)
    local name = getName(item.rootNode)
    local pose = BED_SHELF_POSES[name]
    if pose ~= nil then return pose end
    -- Leave the three case tools to the drawer, regardless of inventory slot.
    -- Parts boxes, batteries and air filters take their configured grade size.
    local width, depth, height, yaw
    if name == "canister" then
        width, depth, height, yaw = 0.345, 0.168, 0.477, -math.pi * 0.5
    elseif name == "canister30" then
        width, depth, height, yaw = 0.427, 0.342, 0.594, math.pi * 0.5
    elseif name == "engineOilFilter" or name == "hydraulicOilFilter" or name == "fuelFilter" then
        width, depth, height = 0.135, 0.135, 0.23
    elseif name == "battery" or name == "airFilter" or name == "sparePartsBox" or name == "drumPumpItem" then
        local size = item.size
        if size == nil then return nil end
        width, depth, height = size.width, size.length, size.height
        if width == nil or depth == nil or height == nil or width <= 0 or depth <= 0 or height <= 0 then return nil end
        if depth > width then width, depth, yaw = depth, width, math.pi * 0.5 end
    else
        return nil
    end
    local scale = math.min(1, USABLE_WIDTH / width, USABLE_DEPTH / depth, BED_SHELF_HEIGHT / height)
    return {width = math.min(width * scale, USABLE_WIDTH), depth = math.min(depth * scale, USABLE_DEPTH),
        x = 0, z = 0, yaw = yaw or 0, scale = scale}
end

local function fitToolOnShelf(placed, pose, slot)
    local usableWidth, usableDepth = USABLE_WIDTH, USABLE_DEPTH
    -- Place along the opening first, then try the back behind shallow tools.
    for row = 1, 2 do
        for orientation = 1, 2 do
            local turned = orientation == 2
            local width = turned and pose.depth or pose.width
            local depth = turned and pose.width or pose.depth
            if depth <= usableDepth then
                local front = row == 1 and 0 or usableDepth - depth
                local x = 0
                for _, other in ipairs(placed) do
                    if front < other.back + BED_SHELF_GAP and front + depth + BED_SHELF_GAP > other.front then
                        if x + width + BED_SHELF_GAP <= other.x then break end
                        x = math.max(x, other.right + BED_SHELF_GAP)
                    end
                end
                if x + width <= usableWidth then
                    -- Pull the rear row forward as far as the tools in front allow.
                    if row == 2 then
                        front = 0
                        for _, other in ipairs(placed) do
                            if x < other.right + BED_SHELF_GAP and x + width + BED_SHELF_GAP > other.x then
                                front = math.max(front, other.back + BED_SHELF_GAP)
                            end
                        end
                    end
                    local index = #placed + 1
                    while index > 1 and placed[index - 1].x > x do index = index - 1 end
                    table.insert(placed, index, {
                        slot = slot, x = x, right = x + width, front = front, back = front + depth,
                        rootX = x + width * 0.5 + (turned and pose.z or pose.x),
                        rootZ = BED_SHELF_DEPTH * 0.5 - BED_SHELF_EDGE - front - depth * 0.5
                            + (turned and -pose.x or pose.z),
                        yaw = pose.yaw + (turned and math.pi * 0.5 or 0), scale = pose.scale,
                    })
                    return
                end
            end
        end
    end
end

local function stripShelfChildPhysics(node)
    for index = 0, getNumOfChildren(node) - 1 do
        local child = getChildAt(node, index)
        if getHasClassId(child, ClassIds.SHAPE) and getRigidBodyType(child) ~= RigidBodyType.NONE then
            setRigidBodyType(child, RigidBodyType.NONE)
        end
        stripShelfChildPhysics(child)
    end
end

local function arrangeToolShelf(shelf, count)
    local placed = {}
    for slot = 1, count do
        local item = shelf.items[slot]
        local pose = item ~= nil and getBedShelfPose(item) or nil
        if pose ~= nil then fitToolOnShelf(placed, pose, slot) end
        if #placed == BED_SHELF_LIMIT then break end
    end

    local width = 0
    local shown = {}
    for _, placement in ipairs(placed) do width = math.max(width, placement.right) end
    shelf.incomplete = false
    for _, placement in ipairs(placed) do
        local slot = placement.slot
        local copy = shelf.copies[slot]
        if copy == nil then
            local node = cloneStoredItem(shelf.items[slot])
            if node ~= nil then
                stripShelfChildPhysics(node)
                link(shelf.node, node)
                local scale = placement.scale
                if scale ~= nil and scale < 1 then setScale(node, scale, scale, scale) end
                copy = {node = node}
                shelf.copies[slot] = copy
            else
                shelf.incomplete = true
            end
        end
        if copy ~= nil then
            shown[slot] = true
            setRotation(copy.node, 0, placement.yaw, 0)
            setTranslation(copy.node, placement.rootX - width * 0.5, 0, placement.rootZ)
        end
    end
    for slot in pairs(shelf.copies) do
        if not shown[slot] then deleteCopy(shelf.copies, slot) end
    end
end

--- Read the same slot snapshot as the storage wheel. Objects in a joining
--- client's snapshot may still need to load; pick them up on the next refresh.
function M.updateServiceBodyShelf(station, slots, ids)
    local spec = station[SPEC]
    local shelf = spec ~= nil and spec.toolShelf or nil
    if shelf == nil then return end

    local count = M.getStorageSlotCount(station)
    local changed = false
    for slot = 1, count do
        local current = shelf.items[slot]
        local item = slots ~= nil and slots[slot] or nil
        local id = ids ~= nil and ids[slot] or nil
        if id ~= nil and id ~= 0 then item = NetworkUtil.getObject(id) end
        if item ~= nil and (item.isDeleted or item.isDeleting or item.rootNode == nil or item.rootNode == 0) then
            item = nil
        end
        if item ~= nil and item ~= current and ids ~= nil
            and (item.components == nil or (item.getIsSynchronized ~= nil and not item:getIsSynchronized())) then
            item = nil
        end
        if current ~= item then
            deleteCopy(shelf.copies, slot)
            shelf.items[slot] = item
            changed = true
        end
    end
    if changed or shelf.incomplete then
        arrangeToolShelf(shelf, count)
        local ready = ADS_ToolCase.updatePocketVisuals(station, shelf.pockets, 1, count, shelf.items,
            #ADS_Canisters.CASE_TOOL_ITEMS)
        if not ready then shelf.incomplete = true end
    end
end

-- ==========================================================
--                     TETHERED TOOL HOLDERS
-- ==========================================================

function M.canUseSupply(station, player)
    return canFill(station, player) and not player:getIsInVehicle()
end

function M.canUseToolSupply(tool, player)
    local tether = tool ~= nil and tool.spec_tethered or nil
    local holder = tether ~= nil and tether.attachedHolder or nil
    return holder ~= nil and M.canUseSupply(holder.parent, player) and isHolderBayOpen(holder)
end

-- The optional second result identifies the existing return marker for the HUD.
function M.canCloseServiceBay(station, bay)
    local spec = fluidSpec(station)
    if spec == nil then return true end
    local outlet = station.adsPowerOutlet
    if isDaily(station) and bay == CHARGER_BAY and outlet ~= nil
        and (outlet.holder ~= nil or outlet.vehicle ~= nil or outlet.appliance ~= nil
        or outlet.pendingObjectId ~= nil or outlet.savedVehicleId ~= nil) then return false, station end
    for index, holder in pairs(spec.toolHolders) do
        if getToolBay(station, index) == bay then
            local tool = holder:getSpawnedHandTool()
            local handSpec = tool ~= nil and tool[HAND_TOOL_SPEC] or nil
            if tool ~= nil and (holder:getHandTool() ~= tool
                or (handSpec ~= nil and handSpec.connectedVehicleA ~= nil)) then
                return false, holder
            end
        end
    end
    return true
end

-- Holder slots include the air gun and cables before the two waste hoses.
-- Only configured stations map slots directly to arbitrary fill units.
local function getTank(station, slot)
    local spec = fluidSpec(station)
    if spec.tanks ~= nil then return spec.tanks[slot] end
    local mount = toolMounts[slot]
    if not mount then return nil end
    if mount.diesel then return spec.fuelFillUnitIndex end
    return mount.tank and mount.tank + getTankOffset(station) or nil
end

function M.getToolSupply(tool)
    local tether = tool ~= nil and tool.spec_tethered or nil
    local holder = tether ~= nil and tether.attachedHolder or nil
    local station = holder ~= nil and holder.parent or nil
    if not M.isFluidStation(station) then return nil end
    local index = mountsByType[holder.holderType]
    if index == nil then return nil end
    local spec = fluidSpec(station)
    if spec.toolOutlets == nil then return nil end -- the native holder can finish during vehicle load
    local mount = toolMounts[index]
    if spec.tanks ~= nil and spec.toolHolders[index] ~= holder then return nil end
    local tank = getTank(station, index)
    local hoseLeadLength = spec.hoseLeadLengths ~= nil and spec.hoseLeadLengths[index] or nil
    return station, spec.toolOutlets[index], tank, mount.diesel, spec.stowedHoses[index], mount.waste, hoseLeadLength
end

--- The bound cassette and hose outlet, resolved from the native holder.
function M.getWasteToolSupply(tool)
    local station, outlet, index, _, _, waste = M.getToolSupply(tool)
    if waste then return station, outlet, index end
end

function M.getMaterialLiters(station)
    -- The station carries one cost balance for all four service liquids.
    -- Diesel is bought by the vanilla fuel trigger outside that balance.
    local liters = 0
    for slot = 1, SERVICE_TANK_COUNT do
        local index = getTank(station, slot)
        if index ~= nil then liters = liters + station:getFillUnitFillLevel(index) end
    end
    return liters
end

local function getDistanceToNode(player, node)
    if player == nil or player.rootNode == nil or player.rootNode == 0 or node == nil or node == 0 then return nil end
    local x, y, z = getWorldTranslation(node)
    local px, py, pz = getWorldTranslation(player.rootNode)
    return MathUtil.vector3Length(px - x, py - y, pz - z), x, y, z
end

-- Show one locker anchor, using the accessible side first and the nearer
-- side while the player is still approaching. Return the remaining distance
-- to that access point without changing the selected compartment for input.
function M.getStorageDisplayMarker(station, player, includePreviews)
    if not M.isStation(station) or not M.canUseSupply(station, player) then return nil end
    local marker = M.getStorageMarker(station, player)
    if marker ~= nil then return marker end
    local spec = station[SPEC]
    if spec.isBed then
        local side = spec.lockers[1]
        if side.node ~= nil and side.node ~= 0 and player.rootNode ~= nil and player.rootNode ~= 0
            and isBayOpen(station, side.bay) then
            local previewOnly = not isOnServiceBaySide(station, player, side.bay)
            if not previewOnly or includePreviews then
                local node, gap = getBedStorageMarker(station, player, side, false, previewOnly)
                return node, gap, previewOnly or nil
            end
        end
        return nil
    end
    local closest, markerPreviewOnly
    local pinned = spec.isDaily and getPinnedDailyLocker(station, player) or nil
    for index, side in ipairs(spec.lockers) do
        if (pinned == nil or index == pinned) and isBayOpen(station, side.bay) then
            local previewOnly = not isOnServiceBaySide(station, player, side.bay)
            if not previewOnly or includePreviews then
                local distance = getDistanceToNode(player, side.node)
                if distance ~= nil then
                    if includePreviews and not previewOnly and not spec.compartments and not side.anySide then
                        local x, _, z = worldToLocal(side.node, getWorldTranslation(player.rootNode))
                        previewOnly = not isOnLockerSide(side, x, z)
                    end
                    if closest == nil or (markerPreviewOnly and not previewOnly)
                        or (markerPreviewOnly == previewOnly and distance < closest) then
                        marker = (spec.isDaily and side.markerNode) or side.node
                        closest, markerPreviewOnly = distance, previewOnly
                    end
                end
            end
        end
    end
    return marker, closest and closest - ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH, markerPreviewOnly or nil
end

local function getAimOffset(player, x, y, z)
    if player.targeter == nil then return math.huge end
    local ox, oy, oz, dx, dy, dz = player.targeter:getLastLookRay()
    if ox == nil or dx == nil then return math.huge end
    local vx, vy, vz = x - ox, y - oy, z - oz
    local along = vx * dx + vy * dy + vz * dz
    if along < 0 then return math.huge end
    return MathUtil.vector3Length(vx - along * dx, vy - along * dy, vz - along * dz)
end

local function getHolderAction(holder, player, forDisplay, includePreviews)
    local station = holder.parent
    local slot = mountsByType[holder.holderType]
    local bay = slot ~= nil and getToolBay(station, slot) or nil
    if not M.canUseSupply(station, player) or slot == nil or not isBayOpen(station, bay)
        or player:getAreHandsHoldingObject() then return nil end
    local previewOnly = not isOnServiceBaySide(station, player, bay)
    if previewOnly and not includePreviews then return nil end
    local distance, x, y, z = getDistanceToNode(player, holder.holderNode)
    if distance == nil or (not forDisplay and distance > ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH) then return nil end
    local tool = holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted then return nil end
    local held = player:getHeldHandTool()
    if held == nil and holder:getHandTool() == tool and player:getCanPickupHandTool(tool) then
        local spec = tool[HAND_TOOL_SPEC]
        return tool, true, distance, x, y, z, spec ~= nil and spec.connectedVehicleA or nil, previewOnly
    elseif held == tool and holder:getCanPickupHandTool(tool) then
        return tool, false, distance, x, y, z, nil, previewOnly
    end
end

function M.transferHolderTool(station, player, index, take)
    if not M.isFluidStation(station) or not station.isServer then return false end
    local holder = fluidSpec(station).toolHolders[index]
    if holder == nil then return false end
    local tool, canTake, _, _, _, _, connected = getHolderAction(holder, player)
    if tool == nil or take ~= canTake or connected ~= nil then return false end
    if take then
        local handSpec = tool[HAND_TOOL_SPEC]
        if handSpec ~= nil and player ~= g_localPlayer then
            handSpec.tetheredReturnMs = -ADS_Config.FIELD_SERVICE_SKID.HOLDER_EQUIP_TIMEOUT_MS
        end
        if player ~= g_localPlayer
            and ADS_OilGunHandTool ~= nil and ADS_OilGunHandTool.deferUnheldReturn ~= nil then
            ADS_OilGunHandTool.deferUnheldReturn(tool, ADS_Config.FIELD_SERVICE_SKID.HOLDER_EQUIP_TIMEOUT_MS)
        end
        tool:setHolder(player)
        if tool:getCarryingPlayer() == player and player == g_localPlayer then
            player:setCurrentHandTool(tool)
        end
    else
        tool:setHolder(holder)
    end
    return true
end

local function getHolderPoint(holder, player, includePreviews)
    local tool, take, distance, x, y, z, connected, previewOnly = getHolderAction(holder, player, true, includePreviews)
    if tool == nil then return nil end
    local activatable = holder.activatable
    local title = string.format(take and activatable.takeText or activatable.storeText, tool.typeDesc)
    if connected ~= nil then
        local name = connected.getFullName ~= nil and connected:getFullName() or ""
        title = string.format(g_i18n:getText("ads_hint_jumper_disconnect"), name)
    end
    return {
        holder = holder, take = take, connected = connected,
        distance = distance, x = x, y = y, z = z,
        reach = ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH,
        reachable = not previewOnly and distance <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH,
        previewOnly = previewOnly or nil,
        title = title,
    }
end

local function getSwitchPosition(station, player, switch, forDisplay, reach, includePreviews)
    if not M.canUseSupply(station, player) or player:getAreHandsHoldingObject() then return nil end
    local previewOnly = not isOnServiceBaySide(station, player, isBed(station) and REAR_BAY or TOOLS_BAY)
    if previewOnly and not includePreviews then return nil end
    local distance, x, y, z = getDistanceToNode(player, station[SPEC][switch])
    if distance == nil or (not forDisplay and distance > (reach or ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH)) then
        return nil
    end
    return distance, x, y, z, previewOnly
end

local function playControlSwitch(station, on)
    if station.isClient and not ADS_Utils.isHeadlessServer() and ADS_Audio ~= nil then
        ADS_Audio.play(station, on and "tool.fieldServiceSkid.switchOn" or "tool.fieldServiceSkid.switchOff")
    end
end

local function applyWorkLights(station, on, playSwitch)
    local spec = station[SPEC]
    local changed = spec.workLightsOn ~= on
    spec.workLightsOn = on
    if not station.isClient or ADS_Utils.isHeadlessServer() then return end
    if spec.workLights ~= nil and spec.workLights ~= 0 then setVisibility(spec.workLights, on) end
    if spec.rearLightOff ~= nil and spec.rearLightOff ~= 0 then setVisibility(spec.rearLightOff, not on) end
    if spec.sideLightsOff ~= nil and spec.sideLightsOff ~= 0 then setVisibility(spec.sideLightsOff, not on) end
    if playSwitch and changed then playControlSwitch(station, on) end
end

function M:onLightsTypesMaskChanged(mask)
    local spec = self[SPEC]
    if spec.workLightsOn == nil then return end -- before the station has loaded
    local on = bit32.band(mask, DAILY_WORK_MASK) ~= 0
    if spec.workLightsOn ~= on then applyWorkLights(self, on, false) end
end

function M.setWorkLightsServer(station, player, on)
    if not M.isStation(station) or not station.isServer or getSwitchPosition(station, player, "lightSwitch") == nil then
        return false
    end
    local spec = station[SPEC]
    if spec.workLightsOn ~= on then
        if spec.isDaily and station.setLightsTypesMask ~= nil then
            -- Preserve all other lights. Native Lights plays the click and
            -- sends the mask to every peer, including late joiners.
            local mask = station:getLightsTypesMask()
            station:setLightsTypesMask(on and bit32.bor(mask, DAILY_WORK_MASK)
                or bit32.band(mask, bit32.bnot(DAILY_WORK_MASK)))
            return true
        end
        applyWorkLights(station, on, true)
        station:raiseDirtyFlags(spec.workLightsDirtyFlag)
        station:raiseActive()
    end
    return true
end

local function getCraneSwitchPosition(station, player, forDisplay, includePreviews)
    if station[SPEC].craneSwitch == nil then return nil end
    local distance, x, y, z, previewOnly = getSwitchPosition(station, player, "craneSwitch", forDisplay,
        ADS_Config.FIELD_SERVICE_SKID.CRANE_REACH, includePreviews)
    if distance == nil or player:getHeldHandTool() ~= nil or not isStopped(station) then return nil end
    if not isDaily(station) then
        -- The switch is on the outside of the skid's compressor cabinet.
        local localX = worldToLocal(station[SPEC].craneSwitch, getWorldTranslation(player.rootNode))
        previewOnly = previewOnly or localX >= 0
        if previewOnly and not includePreviews then return nil end
    end
    return distance, x, y, z, previewOnly
end

-- The boom nests alongside the mast and must clear the tray before swinging out.
-- Local Z is the hinge axis. The brace connects pins 340 and 455 mm from the elbow.
local BOOM_ELEVATION = 0.31
local BRACE_SWING = math.pi - math.atan(0.455 * math.cos(BOOM_ELEVATION)
    / (0.34 + 0.455 * math.sin(BOOM_ELEVATION)))

-- Stroke in metres before each six-link run leaves the casing, top to bottom.
-- The final run is bound to the hook itself in fieldServiceSkidCrane.i3d.
local CHAIN_FEED_START = {0.406, 0.292, 0.178, 0.064}
local RAISED_HOOK_Y = -0.272

-- The hand wheel faces local -Z. Positive travel pays out the hook and
-- pulls down the left strand. Absolute travel also works when seeking a pose.
local function setHandChainTravel(hoist, stroke)
    g_animationManager:setPrevShaderParameter(hoist, "handChainTravel", stroke * 1.25, 0, 0, 0, false, "prevHandChainTravel")
end

-- AnimatedVehicle also reports direct keyframe seeks here, e.g. on joining.
function M:onAnimationPartChanged(node)
    local spec = self[SPEC]
    if node ~= spec.winchHook or spec.winchHoist == nil then return end
    local _, y = getTranslation(node)
    setHandChainTravel(spec.winchHoist, RAISED_HOOK_Y - y)
end

local function cranePhase(progress, first, last)
    if progress <= first then return 0 end
    if progress >= last then return 1 end
    local t = (progress - first) / (last - first)
    return t * t * (3 - 2 * t)
end

local function applyCranePose(nodes, progress)
    setRotation(nodes.Mast, 0, 0, math.pi * 0.5 * cranePhase(progress, 0, 0.4))
    setRotation(nodes.Boom, 0, 0, -(math.pi * 0.5 + BOOM_ELEVATION) * cranePhase(progress, 0.4, 0.7))
    setRotation(nodes.Brace, 0, 0, -BRACE_SWING * cranePhase(progress, 0.55, 0.7))
    setTranslation(nodes.Tip, -0.89 - 0.49 * cranePhase(progress, 0.7, 0.9), 0, 0)
    -- The removable hoist hangs vertically after the extension locks.
    setVisibility(nodes.Hoist, progress >= 0.9)
    if progress >= 0.9 then
        local stroke = 0.512 * cranePhase(progress, 0.9, 1)
        for i = 1, #CHAIN_FEED_START do
            setTranslation(nodes.feed[i], 0, math.min(0, CHAIN_FEED_START[i] - stroke), 0)
        end
        setTranslation(nodes.Hook, 0, RAISED_HOOK_Y - stroke, 0)
        setHandChainTravel(nodes.Hoist, stroke)
    end
end

-- Derive the drive loop from movement, including reversals and replicated end stops.
local function syncCraneDrive(station, spec, progress)
    local direction = progress > 0 and progress < 1 and (spec.craneDeployed and 1 or -1) or nil
    if spec.driveDirection == direction or not station.isClient or ADS_Utils.isHeadlessServer() then return end
    if direction == nil then
        ADS_Audio.updateLoop(station, "tool.fieldServiceSkid.crane", {active = false})
    else
        ADS_Audio.updateLoop(station, "tool.fieldServiceSkid.crane", {loops = 0, pitch = direction == 1 and 1 or 0.84})
    end
    spec.driveDirection = direction
end

local function setCraneProgress(station, progress)
    local spec = station[SPEC]
    if ADS_Audio ~= nil then syncCraneDrive(station, spec, progress) end
    if spec.craneProgress == progress then return end
    spec.craneProgress = progress
    if spec.craneNodes ~= nil then
        applyCranePose(spec.craneNodes, progress)
    elseif spec.isDaily and spec.craneType ~= CRANE_NONE and station.isClient and not ADS_Utils.isHeadlessServer()
        and station.adsApplyDailyServiceCraneProgress ~= nil then
        station:adsApplyDailyServiceCraneProgress(progress, spec.craneType == DAILY_HEAVY)
    end
end

local function setCraneReady(spec, ready)
    if spec.craneReady == ready then return end
    spec.craneReady = ready
    -- Tool changes refresh open quotes. The station's service area is unchanged.
    if ADS_Workshop ~= nil then ADS_Workshop.invalidateContexts() end
end

local function setCraneTarget(station, deploy, operatorId)
    local spec = station[SPEC]
    if spec.craneDeployed == deploy then return end
    spec.craneDeployed = deploy
    spec.craneOperatorId = deploy and operatorId or nil
    spec.supportCheckElapsed = 0
    setCraneReady(spec, deploy and spec.craneProgress == 1)
    station:raiseDirtyFlags(spec.craneDirtyFlag)
    station:raiseActive()
end

local function canSetSupports(station)
    return station.adsCanSetDailySupports == nil
        or station:adsCanSetDailySupports(station[SPEC].craneType == DAILY_HEAVY)
end

function M.setCraneServer(station, player, deploy)
    if type(deploy) ~= "boolean" or not M.isStation(station) or not station.isServer
        or getCraneSwitchPosition(station, player) == nil then
        return false
    end
    if deploy and not canSetSupports(station) then
        ADS_FieldServiceSkidCraneEvent.notifyUnsupported(station, player.userId)
        return false
    end
    if station[SPEC].craneDeployed ~= deploy then playControlSwitch(station, deploy) end
    setCraneTarget(station, deploy, player.userId)
    return true
end

local function getSwitchPoint(station, reach, distance, x, y, z, previewOnly)
    if distance == nil then return nil end
    return {
        station = station, distance = distance, x = x, y = y, z = z,
        reach = reach, reachable = not previewOnly and distance <= reach, previewOnly = previewOnly or nil,
    }
end

local function getLightSwitchPoint(station, player, includePreviews)
    local point = getSwitchPoint(station, ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH,
        getSwitchPosition(station, player, "lightSwitch", true, nil, includePreviews))
    if point ~= nil then
        point.lightOn = station[SPEC].workLightsOn
        point.icon = "images/icons/service/fieldServiceSkid/workLights.dds"
        point.title = g_i18n:getText(point.lightOn and "ads_skid_lights_off" or "ads_skid_lights_on")
    end
    return point
end

local function getCraneSwitchPoint(station, player, includePreviews)
    local point = getSwitchPoint(station, ADS_Config.FIELD_SERVICE_SKID.CRANE_REACH,
        getCraneSwitchPosition(station, player, true, includePreviews))
    if point ~= nil then
        local spec = station[SPEC]
        point.craneDeployed = spec.craneDeployed
        point.icon = spec.craneType == DAILY_HEAVY
            and "images/icons/workshop/workshop_symbol_heavy_crane.dds"
            or "images/icons/workshop/workshop_symbol_light_crane.dds"
        if point.previewOnly then return point end
        local progress = spec.craneDeployed and spec.craneProgress or 1 - spec.craneProgress
        if progress < 1 then
            point.motion = progress
            point.title = g_i18n:getText(spec.craneDeployed and "ads_sd_crane_deploying" or "ads_sd_crane_folding")
        else
            point.title = g_i18n:getText(spec.craneDeployed and "ads_skid_crane_fold" or "ads_skid_crane_deploy")
        end
    end
    return point
end

-- ----------------------------------------------------------
--                       CART DRAWER
-- ----------------------------------------------------------
-- The service cart's drawer slides out of the drawer front, its slide rails
-- (cartDrawerSlide) half as far. The server owns the open state (not saved:
-- a loaded cart starts closed); the pose follows it on every machine
-- (onUpdate). Opened and closed with the cursor on the cart (as the 620's
-- lid, ADS_ToolCase look action) within reach of its pull, also with a tool
-- in the hands to put away, but not while the cart is pushed. Its interior
-- (cartDrawerInterior: pan, foam, fixed tools and the pockets) and the rails
-- are hidden whenever it is fully shut.

local function getDrawerPosition(station, player)
    local spec = station[SPEC]
    if spec.drawerHandle == nil or not M.canUseSupply(station, player) then return nil end
    -- Interlock: not while someone pushes the cart.
    if station.getIsControlled ~= nil and station:getIsControlled() then return nil end
    local distance = getDistanceToNode(player, spec.drawerHandle)
    if distance == nil or distance > ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH then return nil end
    return distance
end

-- Behind the shut drawer front nothing shows: the interior (pan, foam, fixed
-- tools and the pocket tools) and the slide rails are hidden until it opens.
local function setDrawerInteriorVisible(spec, visible)
    if spec.drawerInteriorVisible == visible then return end
    spec.drawerInteriorVisible = visible
    if spec.drawerInterior ~= nil then setVisibility(spec.drawerInterior, visible) end
    if spec.drawerSlide ~= nil then setVisibility(spec.drawerSlide, visible) end
end

local function applyDrawerPose(station)
    local spec = station[SPEC]
    if spec.drawer == nil then return end
    local t = math.max(0, math.min(spec.drawerProgress, 1))
    setDrawerInteriorVisible(spec, t > 0)
    t = t * t * (3 - 2 * t)
    local travel = ADS_Config.FIELD_SERVICE_SKID.CART_DRAWER_TRAVEL * t
    setTranslation(spec.drawer, spec.drawerX + travel, spec.drawerY, spec.drawerZ)
    if spec.drawerSlide ~= nil then
        setTranslation(spec.drawerSlide, spec.drawerSlideX + travel * 0.5, spec.drawerSlideY, spec.drawerSlideZ)
    end
end

-- Both compartments use the same sector numbers. Drop the old selection
-- immediately, before input can confirm it against the other compartment.
local function applyDrawerOpen(station, open)
    local spec = station[SPEC]
    if spec.drawerOpen == open then return false end
    spec.drawerOpen, spec.aimedDrawer = open, nil
    if station.isClient and not ADS_Utils.isHeadlessServer() and ADS_ServicePointHud ~= nil then
        ADS_ServicePointHud.clearCase(station)
    end
    return true
end

function M.setDrawerOpenServer(station, player, open)
    if not M.isStation(station) or not station.isServer or getDrawerPosition(station, player) == nil then
        return false
    end
    local spec = station[SPEC]
    if applyDrawerOpen(station, open) then
        station:raiseDirtyFlags(spec.workLightsDirtyFlag)
        station:raiseActive()
    end
    return true
end

--- l10n key of the drawer action ("Open drawer"/"Close drawer") for a player
--- within reach of the cart's drawer pull, else nil. Shown like the 620's
--- open action, as a plain action prompt (ADS_ToolCase look action).
function M.getDrawerTextKey(station, player)
    if not M.isStation(station) or getDrawerPosition(station, player) == nil then return nil end
    return station[SPEC].drawerOpen and "ads_service_cart_drawer_close" or "ads_service_cart_drawer_open"
end

-- ----------------------------------------------------------
--                       CART LOAD
-- ----------------------------------------------------------
-- While its storage holds anything, the cart's wheels carry
-- CART_LOADED_EXTRA_MASS (stable, low weight) and it can't be lifted, super
-- strength included: it has to be pushed. The server sets the wheel masses
-- after every change of contents (ADS_VehicleToolBox broadcasts it);
-- pickup is checked on every machine from the synchronized slots.

--- Whether the cart's storage (not its drawer) holds any item.
function M.hasStoredParts(station)
    if not M.isCart(station) then return false end
    local storage = getCompartmentWith(station, "anySide")
    if storage == nil then return false end
    local items = ADS_VehicleToolBox.getSlots(station)
    for slot = storage.first, storage.first + storage.count - 1 do
        local item = items[slot]
        if item ~= nil and not item.isDeleted then return true end
    end
    return false
end

--- Server, after a change of the cart's contents: the wheels take the extra
--- mass while it is loaded. WheelPhysics re-creates a wheel shape with its
--- mass (Wheel:getMass) when the wheel position is dirty.
function M.onStorageChanged(station)
    if not M.isCart(station) or not station.isServer then return end
    M.updateDisplayCollisions(station)
    local spec = station[SPEC]
    local loaded = M.hasStoredParts(station)
    if spec.cartLoaded == loaded then return end
    spec.cartLoaded = loaded
    local wheels = station.spec_wheels ~= nil and station.spec_wheels.wheels or nil
    if wheels == nil or #wheels == 0 then return end
    local extra = loaded and ADS_Config.FIELD_SERVICE_SKID.CART_LOADED_EXTRA_MASS / #wheels or 0
    for _, wheel in ipairs(wheels) do
        local physics = wheel.physics
        if physics ~= nil and physics.baseMass ~= nil then
            physics.mass = physics.baseMass + extra
            physics.isPositionDirty = true
        end
    end
    station:raiseActive()
end

--- A loaded cart stays on the ground (also checked by ADS_HandTools for super
--- strength), and so does a cart with its drawer open (DRAWER INTERLOCK).
function M.blocksPickup(object)
    return M.isStation(object) and (M.hasStoredParts(object) or M.isDrawerOpen(object))
end

function M.getCanBePickedUp(self, superFunc, player)
    if isSuspended(self) or M.blocksPickup(self) then return false end
    return ADS_MobileCharger.getCanBePickedUp(self, superFunc, player)
end

-- ----------------------------------------------------------
--                    DRAWER INTERLOCK
-- ----------------------------------------------------------
-- An open drawer holds the cart: it can't be taken at the push handle (the
-- enter prompt says to close the drawer) or lifted, and the drawer can't be
-- opened while someone pushes. The open state is synchronized, so every
-- machine checks it locally; the server also refuses a push-handle entry
-- request that crossed the drawer opening (ADS_FieldServiceSkidEvent).

--- Whether the cart's drawer is open or still closing.
function M.isDrawerOpen(station)
    local spec = M.isStation(station) and station[SPEC] or nil
    return spec ~= nil and spec.drawer ~= nil and (spec.drawerOpen or spec.drawerProgress > 0)
end

local function isPushEntry(self)
    return self.interactionFlag == Vehicle.INTERACTION_FLAG_ENTERABLE and M.isDrawerOpen(self)
end

function M:getIsEnterableFromMenu(superFunc)
    return not M.isDrawerOpen(self) and superFunc(self)
end

function M:getInteractionHelp(superFunc)
    if isPushEntry(self) then return g_i18n:getText("ads_service_cart_drawer_interlock") end
    return superFunc(self)
end

function M:interact(superFunc, player)
    if isPushEntry(self) then return end
    return superFunc(self, player)
end

--- Client: open a shut drawer, close an open one.
function M.toggleDrawer(station, player)
    if M.getDrawerTextKey(station, player) == nil then return end
    local open = not station[SPEC].drawerOpen
    if station.isServer then
        M.setDrawerOpenServer(station, player, open)
    else
        ADS_FieldServiceSkidDrawerEvent.sendRequest(station, open)
    end
end

function M.activateHolderPoint(player, point)
    if point.previewOnly then return end
    if point.station ~= nil then
        local station = point.station
        if point.craneDeployed ~= nil then
            if getCraneSwitchPosition(station, player) == nil then return end
            local deploy = not point.craneDeployed
            if station.isServer then
                M.setCraneServer(station, player, deploy)
            else
                ADS_FieldServiceSkidCraneEvent.sendRequest(station, deploy)
            end
        else
            if getSwitchPosition(station, player, "lightSwitch") == nil then return end
            local on = not point.lightOn
            if station.isServer then
                M.setWorkLightsServer(station, player, on)
            else
                ADS_FieldServiceSkidLightsEvent.sendRequest(station, on)
            end
        end
        return
    end
    local holder = point.holder
    local station = holder.parent
    local tool, take, _, _, _, _, connected = getHolderAction(holder, player)
    if tool == nil or take ~= point.take or connected ~= point.connected then return end
    if connected ~= nil then
        adsHandTools.requestParkedChargerAction(tool, "jumperStore", connected)
        return
    end
    local index = mountsByType[holder.holderType]
    if station.isServer then
        M.transferHolderTool(station, player, index, take)
    else
        if take then
            pendingEquip = {player = player, tool = tool, expires = g_time + ADS_Config.FIELD_SERVICE_SKID.HOLDER_EQUIP_TIMEOUT_MS}
        end
        ADS_FieldServiceSkidHolderEvent.sendRequest(station, index, take)
    end
end

function M.updateHolderEquip()
    if pendingEquip == nil then return end
    local player, tool = pendingEquip.player, pendingEquip.tool
    if player ~= g_localPlayer or player:getIsInVehicle() or tool.isDeleted or g_time >= pendingEquip.expires then
        pendingEquip = nil
    elseif tool:getCarryingPlayer() == player then
        pendingEquip = nil
        if player:getHeldHandTool() == nil then player:setCurrentHandTool(tool) end
    end
end

function M.getHolderPoints(player, station, positionsOnly, includePreviews)
    if not M.canUseSupply(station, player) or player:getAreHandsHoldingObject() then return nil end
    local points = {}
    for _, holder in pairs(fluidSpec(station).toolHolders) do
        local point = getHolderPoint(holder, player, includePreviews)
        if point ~= nil then
            point.icon = toolMounts[mountsByType[holder.holderType]].icon
            points[#points + 1] = point
        end
    end
    if station[SPEC] ~= nil then
        local light = getLightSwitchPoint(station, player, includePreviews)
        if light ~= nil then points[#points + 1] = light end
        local crane = getCraneSwitchPoint(station, player, includePreviews)
        if crane ~= nil then points[#points + 1] = crane end
    end
    -- The periodic station search projects candidates itself, including occlusion.
    if positionsOnly or #points == 0 or ADS_ServicePointHud == nil
        or ADS_Utils.isHeadlessServer() or player ~= g_localPlayer then return points end
    local best = ADS_ServicePointHud.selectStationMarker(points)
    if best and best.holder then
        local slot = mountsByType[best.holder.holderType]
        local mount = toolMounts[slot]
        if mount.tank or mount.diesel then
            best.tank, best.waste, best.diesel = getTank(station, slot), mount.waste, mount.diesel
        end
    end
    return points, best
end

function M.canDisconnectChargerAtHolder(holder, player)
    if not M.canUseSupply(holder.parent, player) or not isHolderBayOpen(holder) or player:getAreHandsHoldingObject()
        or not isOnServiceBaySide(holder.parent, player, getToolBay(holder.parent, mountsByType.ADSCHARGERCABLES))
        or player:getHeldHandTool() ~= nil then return false end
    local distance = getDistanceToNode(player, holder.holderNode)
    return distance ~= nil and distance <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH
end

function M.getChargerMount(station)
    if not M.isStation(station) then return nil end
    local spec = station[SPEC]
    if spec.toolHolders == nil then return nil end
    return spec.toolHolders[mountsByType.ADSCHARGERCABLES], spec.chargerLeads
end

-- ==========================================================
--                       SERVICE FLUIDS
-- ==========================================================

--- Fill unit and logical slot (1..4) of the tank for this fluid, or nil.
local function getServiceTank(station, fillType)
    if fillType == nil or fillType == FillType.UNKNOWN then return nil end
    for slot = 1, SERVICE_TANK_COUNT do
        local index = getTank(station, slot)
        if index ~= nil and station:getFillUnitSupportsFillType(index, fillType) then return index, slot end
    end
end

local function getRoom(station, index, fillType)
    if station:getFillUnitFillLevel(index) > 0 and station:getFillUnitFillType(index) ~= fillType then
        return 0 -- FillUnit can overwrite small residues. Do not mix grades.
    end
    return station:getFillUnitFreeCapacity(index, fillType) or 0
end

-- sourceDrumIndex: the source is this drum of a pallet with its own cost share.
local function transfer(target, index, source, sourceIndex, fillType, liters, available, sourceDrumIndex)
    local farmId = target:getOwnerFarmId()
    local taken = -(source:addFillUnitFillLevel(farmId, sourceIndex, -liters, fillType, ToolType.UNDEFINED, nil) or 0)
    if taken <= 0 then return 0 end
    local added = target:addFillUnitFillLevel(farmId, index, taken, fillType, ToolType.UNDEFINED, nil) or 0
    if added < taken then
        source:addFillUnitFillLevel(farmId, sourceIndex, taken - added, fillType, ToolType.UNDEFINED, nil)
    end
    if available ~= nil and added > 0 then
        ADS_ServiceMaterial.transferCost(source, target, added, available, sourceDrumIndex)
    end
    return added
end

-- ==========================================================
--                        DRIVER REFILL
-- ==========================================================

local function getCarrier(player)
    local vehicle = player ~= nil and player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting
        or (vehicle.getHasObjectMounted == nil and not M.isFluidStation(vehicle)) then return nil end
    if vehicle.getPassengerSeatIndexByPlayer ~= nil and player.userId ~= nil
        and vehicle:getPassengerSeatIndexByPlayer(player.userId) ~= nil then
        return nil
    end
    return vehicle
end

local function carriesStation(carrier, station)
    local attached = station[SPEC] == nil or isBed(station)
    return (carrier == station and (isDaily(station) or attached))
        or (attached and station.rootVehicle == carrier)
        or (carrier.getHasObjectMounted ~= nil and carrier:getHasObjectMounted(station))
end

local function canRefillFromCab(station, player, carrier)
    return carrier ~= nil and canFill(station, player)
        and math.abs(carrier:getLastSpeed()) <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
        and carriesStation(carrier, station)
end

--- Distance from a player on foot to the station's bounds, nil out of reach.
local function getFootDistance(station, player)
    if player:getIsInVehicle() or player.rootNode == nil or player.rootNode == 0 then return nil end
    local x, y, z = getWorldTranslation(player.rootNode)
    local distance = ADS_Utils.getDistanceToVehicleBounds(station, x, y, z, true)
    if distance == nil or distance > ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH then return nil end
    return distance
end

local function getShopVehicle(station, player, carrier)
    if carrier ~= nil then
        if carriesStation(carrier, station) and isStopped(carrier) then return carrier, 0 end
        return nil
    end
    local distance = getFootDistance(station, player)
    if distance == nil then return nil end
    local mount = station.getDynamicMountObject ~= nil and station:getDynamicMountObject() or nil
    if mount ~= nil and not mount.isDeleted and not mount.isDeleting then
        return mount.rootVehicle or mount, distance
    end
    return station, distance
end

local function getShopRefillDistance(station, player, carrier, dealerOnly)
    if not M.isFluidStation(station) or station.rootNode == nil or station.rootNode == 0
        or player == nil or ADS_Workshop == nil then return nil end
    if station[SPEC] == nil and not station[FLUIDS].hasSupply then return nil end
    local farmId = player.farmId or (player.getFarmId ~= nil and player:getFarmId() or nil)
    if farmId == nil or farmId <= 0 or station:getOwnerFarmId() ~= farmId
        or (FarmManager ~= nil and farmId == FarmManager.SPECTATOR_FARM_ID) then
        return nil
    end
    local vehicle, distance = getShopVehicle(station, player, carrier)
    if vehicle == nil or not isStopped(station)
        or not g_currentMission.accessHandler:canPlayerAccess(station, player) then return nil end
    local types = AdvancedDamageSystem.WORKSHOP
    for _, site in ipairs(ADS_Workshop.getSites(true)) do
        local workshopType = ADS_Workshop.getSiteType(site.owner, site.point)
        if not site.owner.isDeleting and (workshopType == types.DEALER or (workshopType == types.OWN and not dealerOnly))
            and ADS_Workshop.isSiteAccessibleToFarm(site.owner, farmId)
            and (ADS_Workshop.isVehicleInSellingPoint(site.point, station)
                or (vehicle ~= station and ADS_Workshop.isVehicleInSellingPoint(site.point, vehicle))) then
            return distance, workshopType
        end
    end
end

--- Checked both before showing the refill dialog and before applying a purchase.
function M.canShopRefill(station, player)
    return getShopRefillDistance(station, player, getCarrier(player)) ~= nil
end

--- Fill unit of the lower (1) or upper (2) waste tank, nil for a station without it.
local function getWasteTank(station, tank)
    if not M.isFluidStation(station) then return nil end
    local index = mountsByType[WASTE_MOUNTS[tank] or ""]
    if index == nil then return nil end
    return getTank(station, index)
end

--- Contents and quotes of both waste tanks for a dealer's menu, nil outside a
--- dealer's service area and for a station without waste tanks.
function M.getWasteRows(station, player)
    if getShopRefillDistance(station, player, getCarrier(player), true) == nil then return nil end
    local rows, hasTank = {}, false
    for tank = 1, #WASTE_MOUNTS do
        local index = getWasteTank(station, tank)
        hasTank = hasTank or index ~= nil
        rows[tank] = {level = index and station:getFillUnitFillLevel(index) or 0,
            capacity = index and station:getFillUnitCapacity(index) or 0,
            quote = index and ADS_UsedFluids.getStationQuote(station, index) or nil}
    end
    return hasTank and rows or nil
end

--- The dealer's quote for one waste tank: only in a dealer's service area,
--- nil elsewhere and for an empty tank.
function M.getWasteQuote(station, player, tank)
    local index = getWasteTank(station, tank)
    if index == nil or getShopRefillDistance(station, player, getCarrier(player), true) == nil then return nil end
    return ADS_UsedFluids.getStationQuote(station, index)
end

function M.emptyWasteTank(station, player, tank, expectedQuote)
    if not M.isFluidStation(station) or not station.isServer or M.getWasteQuote(station, player, tank) == nil then return false, 0 end
    return ADS_UsedFluids.deliverStationServer(station, getWasteTank(station, tank), expectedQuote)
end

-- Tank with room for a fluid on the pallet: its drums can hold different ones.
local function findBarrelFluid(station, pallet)
    local drums = ADS_BarrelPallet.getDrums(pallet)
    for unit in ipairs(drums or {pallet}) do
        local fillType = pallet:getFillUnitFillType(unit)
        if drums ~= nil then fillType = ADS_BarrelPallet.getDrumFillType(pallet, unit) end
        local index = getServiceTank(station, fillType)
        if index ~= nil then
            local available = ADS_BarrelPallet.getTotalLiters(pallet, fillType)
            local liters = math.min(available, getRoom(station, index, fillType))
            if liters >= MIN_TRANSFER then return index, liters, fillType end
        end
    end
end

--- Tank, litres, fill type and distance of the refill this pallet offers, or nil.
local function getBarrelTransfer(station, player, pallet, x, z)
    local spec = pallet ~= nil and pallet[ADS_OilBarrels.PALLET_SPEC] or nil
    if spec == nil or pallet.isDeleted or pallet.isDeleting
        or pallet.rootNode == nil or pallet.rootNode == 0 or pallet:getOwnerFarmId() ~= station:getOwnerFarmId()
        or not g_currentMission.accessHandler:canPlayerAccess(pallet, player) then
        return nil
    end

    local index, liters, fillType = findBarrelFluid(station, pallet)
    if index == nil then return nil end
    if isDaily(station) or isBed(station) or station[SPEC] == nil then
        local filler = fluidSpec(station).fillers[index]
        if filler ~= nil and filler ~= 0 then
            local fx, _, fz = getWorldTranslation(filler)
            x, z = fx, fz
        end
    end
    local sx, _, sz = getWorldTranslation(pallet.rootNode)
    local distance = MathUtil.vector2Length(sx - x, sz - z)
    if distance > ADS_Config.FIELD_SERVICE_SKID.BARREL_REACH then return nil end
    return index, liters, fillType, distance
end

function M.fillFromBarrel(station, player, index, pallet)
    if not M.isFluidStation(station) or not station.isServer
        or not canRefillFromCab(station, player, getCarrier(player)) then return 0 end
    local x, _, z = getWorldTranslation(station.rootNode)
    local tank, liters, fillType = getBarrelTransfer(station, player, pallet, x, z)
    -- External fill-unit indices can exceed the three-bit request field.
    -- Only the logical slot crosses the network. Resolve it on the server.
    local tanks = fluidSpec(station).tanks
    if tanks ~= nil then index = tanks[index] end
    if tank == nil or tank ~= index then return 0 end
    if ADS_BarrelPallet.getDrums(pallet) == nil then
        return transfer(station, index, pallet, 1, fillType, liters, ADS_BarrelPallet.getTotalLiters(pallet))
    end
    -- One press empties the drums of this fluid in turn until the tank is full.
    local moved = 0
    for drumIndex in ipairs(ADS_BarrelPallet.getDrums(pallet)) do
        if ADS_BarrelPallet.getDrumFillType(pallet, drumIndex) == fillType then
            local available = ADS_BarrelPallet.getDrumLiters(pallet, drumIndex)
            local amount = math.min(available, getRoom(station, index, fillType))
            if amount > 0 then
                moved = moved + transfer(station, index, pallet, drumIndex, fillType, amount, available, drumIndex)
            end
        end
    end
    return moved
end

local function scanDriver(player, carrier)
    local nearest = math.huge
    local station, pallet, tank
    for candidate in pairs(stations) do
        if canRefillFromCab(candidate, player, carrier) then
            local x, _, z = getWorldTranslation(candidate.rootNode)
            for source in pairs(ADS_OilBarrels.pallets) do
                local index, _, _, distance = getBarrelTransfer(candidate, player, source, x, z)
                if index ~= nil and distance < nearest then
                    local slots = fluidSpec(candidate).slots
                    local requestIndex = slots ~= nil and slots[index] or index
                    station, pallet, tank, nearest = candidate, source, requestIndex, distance
                end
            end
        end
    end
    return station, pallet, tank
end

local function findShopStation(player, carrier)
    if ADS_StationRefillDialog == nil then return nil end
    if carrier ~= nil then
        local distance, siteType = getShopRefillDistance(carrier, player, carrier)
        if distance ~= nil then return carrier, siteType end
    end
    local closest, nearestDistance, nearestType = nil, math.huge, nil
    for station in pairs(stations) do
        if station ~= carrier then
            local distance, siteType = getShopRefillDistance(station, player, carrier)
            if distance ~= nil and distance < nearestDistance then
                closest, nearestDistance, nearestType = station, distance, siteType
                if distance == 0 then break end
            end
        end
    end
    return closest, nearestType
end

local function shopRefillDetails(station, siteType)
    if not station then return nil end
    local site = g_i18n:getText(siteType == AdvancedDamageSystem.WORKSHOP.DEALER
        and "ads_spec_workshop_dealer" or "ads_ws_header_title")
    local name = station.getFullName and station:getFullName()
    return name and name ~= "" and (name .. " · " .. site) or site
end

local function onDriverRefill(inputComponent)
    local player = inputComponent.player
    local carrier = getCarrier(player)
    if carrier == nil or g_gui:getIsGuiVisible() then return end
    local station, pallet, index = scanDriver(player, carrier)
    if station == nil then
        local shopStation = findShopStation(player, carrier)
        if shopStation ~= nil then ADS_StationRefillDialog.show(shopStation) end
    elseif station.isServer then
        M.fillFromBarrel(station, player, index, pallet)
    else
        ADS_FieldServiceSkidFillEvent.sendRequest(station, index, pallet)
    end
    driver.nextScan = 0
end

local function onFootRefill(inputComponent)
    local player = inputComponent.player
    if player:getIsInVehicle() or g_gui:getIsGuiVisible() then return end
    local station = findShopStation(player)
    if station ~= nil then ADS_StationRefillDialog.show(station) end
    onFoot.nextScan = 0
end

-- The vehicle context belongs to the driver, even when the station is
-- belted to an implement rather than mounted directly on the root vehicle.
function M.registerDriverAction(inputComponent, contextName)
    if PlayerInputComponent ~= nil and contextName == PlayerInputComponent.INPUT_CONTEXT_NAME then
        if onFoot.inputComponent == inputComponent and onFoot.eventId ~= nil then
            g_inputBinding:removeActionEvent(onFoot.eventId)
        end
        onFoot = {}
        local action = InputAction.ADS_STATION_REFILL
        if action == nil then return end
        local registered, eventId = g_inputBinding:registerActionEvent(action, inputComponent,
            onFootRefill, false, true, false, false, nil)
        if not registered or eventId == nil then return end
        onFoot = {inputComponent = inputComponent, eventId = eventId, nextScan = 0, active = false}
        onFoot.title = g_i18n:getText("ads_station_refill_title")
        g_inputBinding:setActionEventText(eventId, onFoot.title)
        g_inputBinding:setActionEventTextVisibility(eventId, false)
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_HIGH)
        return
    end
    if contextName ~= Vehicle.INPUT_CONTEXT_NAME then return end
    if driver.inputComponent == inputComponent and driver.eventId ~= nil then
        g_inputBinding:removeActionEvent(driver.eventId)
    end
    driver = {}
    local action = InputAction.ADS_SKID_REFILL_FROM_BARREL
    if action == nil then return end
    local registered, eventId = g_inputBinding:registerActionEvent(action, inputComponent,
        onDriverRefill, false, true, false, false, nil)
    if not registered or eventId == nil then return end
    driver = {inputComponent = inputComponent, eventId = eventId, nextScan = 0}
    g_inputBinding:setActionEventTextVisibility(eventId, false)
    g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_HIGH)
end

local function updateOnFootAction()
    if onFoot.eventId == nil then return end
    local player = g_localPlayer
    if player and player == onFoot.inputComponent.player and g_inputBinding:getContextName() == PlayerInputComponent.INPUT_CONTEXT_NAME
        and not player:getIsInVehicle() and not g_gui:getIsGuiVisible() then
        if g_time >= onFoot.nextScan then
            onFoot.nextScan = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
            onFoot.details = shopRefillDetails(findShopStation(player))
        end
    else
        onFoot.nextScan, onFoot.details = 0, nil
    end
    local active = onFoot.details ~= nil
    if active ~= onFoot.active then
        g_inputBinding:setActionEventActive(onFoot.eventId, active)
        g_inputBinding:setActionEventTextVisibility(onFoot.eventId, active)
        onFoot.active = active
    end
    if active and ADS_Hud and ADS_Hud.showHandActionContext then
        -- The held hose owns its own prompt, including when aiming at its keeper.
        if ADS_DrainHose and ADS_DrainHose.getSpec(player:getHeldHandTool()) then return end
        ADS_Hud.showHandActionContext(onFoot.details, "images/icons/hud/hud_fuel_level.dds",
            InputAction.ADS_STATION_REFILL, onFoot.title)
    end
end

function M.updateDriverAction()
    if ADS_Utils.isHeadlessServer() then return end
    updateOnFootAction()
    if driver.eventId == nil then return end
    local player = g_localPlayer
    local carrier
    if player and player == driver.inputComponent.player and g_inputBinding:getContextName() == Vehicle.INPUT_CONTEXT_NAME
        and not g_gui:getIsGuiVisible() then
        carrier = getCarrier(player)
    end
    if carrier ~= driver.carrier then
        driver.carrier, driver.nextScan, driver.details, driver.shopRefill = carrier, 0, nil, nil
    end
    if carrier ~= nil and g_time >= driver.nextScan then
        driver.nextScan = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
        local station, pallet = scanDriver(player, carrier)
        driver.details = nil
        driver.shopRefill = nil
        if station ~= nil then
            local x, _, z = getWorldTranslation(station.rootNode)
            local _, liters, fillType = getBarrelTransfer(station, player, pallet, x, z)
            if liters ~= nil then
                driver.details = g_fillTypeManager:getFillTypeTitleByIndex(fillType) .. " · " .. ADS_Units.volume(liters, 1)
                driver.cardTitle = g_i18n:getText("ads_action_station_from_barrel")
            end
        else
            driver.shopRefill = shopRefillDetails(findShopStation(player, carrier))
            if driver.shopRefill then driver.cardTitle = g_i18n:getText("ads_station_refill_title") end
        end
    end
    local text
    if driver.details ~= nil then
        text = g_i18n:getText("input_ADS_SKID_REFILL_FROM_BARREL")
    elseif driver.shopRefill then
        text = driver.cardTitle
    end
    if driver.text ~= text then
        g_inputBinding:setActionEventActive(driver.eventId, text ~= nil)
        g_inputBinding:setActionEventTextVisibility(driver.eventId, text ~= nil)
        if text ~= nil then g_inputBinding:setActionEventText(driver.eventId, text) end
        driver.text = text
    end
    if text and ADS_Hud ~= nil and ADS_Hud.showDriverActionContext ~= nil then
        ADS_Hud.showDriverActionContext(driver.details or driver.shopRefill, "images/icons/hud/hud_fuel_level.dds",
            InputAction.ADS_SKID_REFILL_FROM_BARREL, driver.cardTitle)
    end
end

-- ==========================================================
--                       FUEL STATION
-- ==========================================================
-- The diesel fill unit has an exact fill root node, so a fuel station's load
-- trigger lists the skid like any vehicle tank and shows its own prompt and
-- filling flow. Vanilla only lets the driver of the tank's vehicle start it,
-- so the skid allows the driver of any stopped vehicle next to it, and a
-- player on foot beside it.
-- Belted cargo is kinematic and a static trigger may not report it; a skid
-- mounted on a vehicle the trigger detects is listed together with that
-- vehicle until the vehicle leaves. The SU-400 and WB-600 can enter through
-- their own compound child or the carrier's filler. Keep one entry until both leave.
-- Coupling or securing a pallet inside a pump may not produce a new trigger event.
-- Keep weak keys only, and use the pump's live contacts on attachment.
local fuelPumps = setmetatable({}, {__mode = "k"})

local function getFuelFillUnit(station)
    local spec = fluidSpec(station)
    return spec ~= nil and spec.fuelFillUnitIndex or nil, spec ~= nil and spec.fuelFillRootNode or nil
end

function M:getAllowLoadTriggerActivation(superFunc, rootVehicle)
    local allowed = superFunc(self, rootVehicle)
    local mount = self.getDynamicMountObject ~= nil and self:getDynamicMountObject() or nil
    if allowed and mount == nil then return true end
    local player = g_localPlayer
    if not canFill(self, player) then return false end
    -- Secured cargo can report zero speed while its carrier is moving.
    if mount ~= nil and mount.getLastSpeed ~= nil
        and math.abs(mount:getLastSpeed(true)) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH then return false end
    if allowed then return true end
    if not player:getIsInVehicle() then return getFootDistance(self, player) ~= nil end
    if isBed(self) or isDaily(self) then return false end -- Other cabs cannot operate these tanks.
    local carrier = getCarrier(player)
    if carrier == nil or carrier.rootNode == nil
        or math.abs(carrier:getLastSpeed()) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH then
        return false
    end
    local x, y, z = getWorldTranslation(self.rootNode)
    local cx, cy, cz = getWorldTranslation(carrier.rootNode)
    return MathUtil.vector3Length(x - cx, y - cy, z - cz) <= ADS_Config.FIELD_SERVICE_SKID.FUEL_STATION_REACH
end

function M:getFillUnitAllowsFillType(superFunc, index, fillType)
    local spec = fluidSpec(self)
    local mapped = spec ~= nil and spec.slots ~= nil and spec.slots[index] ~= nil
    if index ~= nil and (mapped or index == getFuelFillUnit(self))
        and self:getFillUnitFillLevel(index) > 0 and self:getFillUnitFillType(index) ~= fillType then
        return false -- Keep existing fluid even below the native overwrite threshold.
    end
    return superFunc(self, index, fillType)
end

local function canLoadFuel(trigger, fillTypes, station, index)
    for fillType in pairs(station:getFillUnitSupportedFillTypes(index)) do
        if fillTypes[fillType] and (trigger.fillTypes == nil or trigger.fillTypes[fillType])
            and station:getFillUnitAllowsFillType(index, fillType) then
            return true
        end
    end
    return false
end

local function addCarriedTank(trigger, station, index, node, otherId)
    trigger.adsSkidEntries = trigger.adsSkidEntries or {}
    local entry = trigger.adsSkidEntries[node]
    if entry == nil then
        entry = {station = station, sources = {}}
        trigger.adsSkidEntries[node] = entry
        local spec = station[SPEC]
        spec.fuelTriggers = spec.fuelTriggers or setmetatable({}, {__mode = "k"})
        spec.fuelTriggers[trigger] = true
        if trigger.fillableObjects[node] == nil then
            trigger.fillableObjects[node] = {object = station, fillUnitIndex = index}
            station:addDeleteListener(trigger)
            entry.added = true
        end
    end
    entry.sources[otherId] = true
end

local function addCarriedSkids(trigger, object, otherId)
    local carrier = object.rootVehicle or object
    local source = trigger.source
    if carrier.getHasObjectMounted == nil or source == nil or source.getSupportedFillTypes == nil then return end
    local fillTypes = source:getSupportedFillTypes()
    if fillTypes == nil or not (fillTypes[FillType.DIESEL] or fillTypes[FillType.RED_DIESEL]) then return end
    if not trigger.automaticFilling then fuelPumps[trigger] = true end
    for station in pairs(stations) do
        local index, node = getFuelFillUnit(station)
        local body = isBed(station)
        if node ~= nil and station ~= object and M.isStation(station) and not isDaily(station)
            and (not body or (object == carrier and station.rootVehicle == carrier and not trigger.automaticFilling))
            and carriesStation(carrier, station) and canLoadFuel(trigger, fillTypes, station, index) then
            addCarriedTank(trigger, station, index, node, otherId)
        end
    end
end

local function removeCarriedSkids(trigger, otherId, detached)
    for node, entry in pairs(trigger.adsSkidEntries or {}) do
        if otherId ~= nil then entry.sources[otherId] = nil end
        if entry.station == detached or next(entry.sources) == nil then
            trigger.adsSkidEntries[node] = nil
            local station = entry.station
            local spec = station[SPEC]
            if spec ~= nil and spec.fuelTriggers ~= nil then spec.fuelTriggers[trigger] = nil end
            local data = trigger.fillableObjects[node]
            if entry.added and data ~= nil and data.object == station then
                trigger.fillableObjects[node] = nil
                if not station.isDeleted then station:removeDeleteListener(trigger) end
                if trigger.isLoading and trigger.currentFillableObject == station then trigger:setIsLoading(false) end
                if trigger.validFillableObject == station then
                    trigger.validFillableObject, trigger.validFillableFillUnitIndex = nil, nil
                end
            end
        end
    end
end

local function refreshFuelPrompt(trigger)
    if not trigger.automaticFilling and trigger.activatable ~= nil then
        if next(trigger.fillableObjects) ~= nil then
            g_currentMission.activatableObjectsSystem:addActivatable(trigger.activatable)
        else
            g_currentMission.activatableObjectsSystem:removeActivatable(trigger.activatable)
        end
    end
end

local function releaseCarrierContacts(station)
    local triggers = station[SPEC].fuelTriggers
    if triggers == nil then return end
    for trigger in pairs(triggers) do
        removeCarriedSkids(trigger, nil, station)
        refreshFuelPrompt(trigger)
    end
end

local function registerCarrierContacts(self, rootVehicle)
    if rootVehicle == nil or rootVehicle == self or not stations[self] then return end
    local index, inlet = getFuelFillUnit(self)
    if inlet == nil then return end
    for trigger in pairs(fuelPumps) do
        local sources
        for node, data in pairs(trigger.fillableObjects) do
            local vehicle = data.object
            if vehicle ~= self and (vehicle == rootVehicle or (not isBed(self)
                and vehicle.rootVehicle == rootVehicle and not M.isStation(vehicle))) then
                sources = sources or {}
                sources[node] = true
            end
        end
        if sources ~= nil then
            local types = trigger.source:getSupportedFillTypes()
            if types ~= nil and canLoadFuel(trigger, types, self, index) then
                for node in pairs(sources) do addCarriedTank(trigger, self, index, inlet, node) end
                refreshFuelPrompt(trigger)
            end
        end
    end
end

function M:onPreDetach()
    releaseCarrierContacts(self)
end

function M:onRootVehicleChanged(rootVehicle)
    registerCarrierContacts(self, rootVehicle)
end

-- ----------------------------------------------------------
--              SKID AND CARRIER TENSION BELTS
-- ----------------------------------------------------------
-- Indexed only while the option is installed. The deck origin is the centre
-- of the collision top. Its two front corners taper towards the work light.
local rackDecks, nearbyRacks = {}, {}

local function onRack(deck, node)
    local x, y, z = localToLocal(node, deck, 0, 0, 0)
    -- Allow for settling, a base pivot on the floor and slight overhang.
    return y >= -0.05 and y <= 1.30 and math.abs(x) <= 0.74 and math.abs(z) <= 0.755
        and z + (math.abs(x) - 0.31) * (0.28 / 0.38) <= 0.78
end

local function getBeltCargo(self, superFunc, belt)
    local objects, count = superFunc(self, belt)
    if count == 0 or next(rackDecks) == nil then return objects, count end

    -- Native overlapBox can extend four metres above a pickup. Filter the
    -- same map used by preview, joint creation and last-belt retention.
    -- The station itself need not intersect this particular belt.
    local ownDeck = rackDecks[self]
    for id, data in pairs(objects) do
        local keep = true
        if ownDeck ~= nil then
            keep = onRack(ownDeck, data.physics)
        else
            for skid, deck in pairs(rackDecks) do
                if data.object ~= skid and (skid.spec_tensionBelts.objectsToJoint[id] ~= nil
                    or onRack(deck, data.physics)) then
                    keep = false
                    break
                end
            end
        end
        if not keep then
            objects[id] = nil
            count = count - 1
        end
    end
    self.spec_tensionBelts.numObjectsIntensionBeltRange = count
    return objects, count
end

local function rackTrigger(self, superFunc, ...)
    superFunc(self, ...)
    if rackDecks[self] ~= nil and self.isClient and not ADS_Utils.isHeadlessServer() then
        nearbyRacks[self] = self.spec_tensionBelts.isPlayerInTrigger or nil
    end
end

local function clipRackRay(t0, t1, origin, direction, low, high)
    if math.abs(direction) < 0.00001 then
        if origin < low or origin > high then return 1, 0 end
        return t0, t1
    end
    local a, b = (low - origin) / direction, (high - origin) / direction
    return math.max(t0, math.min(a, b)), math.min(t1, math.max(a, b))
end

-- Native belt selection discards height and gives every preview zero
-- activation distance. Only the aimed owner should offer the native action.
local function aimedRack(player)
    local x, y, z, dx, dy, dz = player:getLookRay()
    if x == nil then return end
    local nearest, owner, hitZ = 4
    for skid in pairs(nearbyRacks) do
        local deck = rackDecks[skid]
        local px, py, pz = worldToLocal(deck, x, y, z)
        local ux, uy, uz = worldDirectionToLocal(deck, dx, dy, dz)
        local a, b = clipRackRay(0, nearest, px, ux, -0.71, 0.71)
        a, b = clipRackRay(a, b, py, uy, -0.09, 1.26)
        a, b = clipRackRay(a, b, pz, uz, -0.72, 0.72)
        if a <= b then nearest, owner, hitZ = a, skid, pz + a * uz end
    end
    return owner, hitZ
end

local function getBeltRange(self, superFunc)
    local allowed, belt = superFunc(self)
    if not allowed or next(nearbyRacks) == nil or ADS_Utils.isHeadlessServer()
        or g_localPlayer == nil or g_localPlayer:getIsInVehicle() then
        return allowed, belt
    end
    local owner, hitZ = aimedRack(g_localPlayer)
    if owner == self then
        local row, best = belt, math.huge
        for _, candidate in ipairs(self.spec_tensionBelts.sortedBelts) do
            local _, _, beltZ = getTranslation(candidate.startNode)
            local distance = math.abs(hitZ - beltZ)
            if distance < best then row, best = candidate, distance end
        end
        return true, row
    end
    if nearbyRacks[self] then return false, nil end
    -- If the player aims too far up to reach the rack, never silently
    -- redirect that click to a lower strap holding the whole station.
    if owner ~= nil and (owner.tensionMountObject == nil or owner.tensionMountObject == self) then
        return false, nil
    end
    return allowed, belt
end

-- Register on belt-equipped carriers too, including third-party pickups
-- with no ADS vehicle simulation. Keep the native events and server joints.
if TensionBelts ~= nil and TensionBelts.registerOverwrittenFunctions ~= nil and not M.rackBeltsHooked then
    TensionBelts.registerOverwrittenFunctions = Utils.appendedFunction(TensionBelts.registerOverwrittenFunctions,
        function(vehicleType)
            SpecializationUtil.registerOverwrittenFunction(vehicleType, "getObjectToMount", getBeltCargo)
            SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsPlayerInTensionBeltsRange", getBeltRange)
            if vehicleType.name == SKID_TYPE then
                SpecializationUtil.registerOverwrittenFunction(vehicleType, "tensionBeltActivationTriggerCallback", rackTrigger)
            end
        end)
    M.rackBeltsHooked = true
end

local function lockSkidBeltJoint(station, belts)
    local joint = belts.objectsToJoint and belts.objectsToJoint[station:getTensionBeltNodeId()]
    if joint == nil or joint.object ~= station or joint.jointIndex == nil then return end

    -- Keep the original frame, collisions and last-belt release. Zero spring
    -- and damping make the zero travel and rotation limits rigid under load.
    for axis = 0, 2 do
        setJointTranslationLimitSpring(joint.jointIndex, axis, 0, 0)
        setJointRotationLimitSpring(joint.jointIndex, axis, 0, 0)
        setJointTranslationLimit(joint.jointIndex, axis, true, 0, 0)
        setJointRotationLimit(joint.jointIndex, axis, true, 0, 0)
    end
end

function M:onDynamicMountTypeChanged(_, mountObject)
    -- TensionBelts raises this before adding the pallet to objectsToJoint.
    -- Resolve the joint once on the next update. Detaching cancels pending work.
    if self.isServer and self.typeName == SKID_TYPE then
        local spec = self[SPEC]
        spec.pendingSkidBelts = mountObject and mountObject.spec_tensionBelts
        if spec.pendingSkidBelts ~= nil then self:raiseActive() end
    end
    -- The event supplies the carrier even when getHasObjectMounted still says false.
    releaseCarrierContacts(self)
    if mountObject ~= nil then
        registerCarrierContacts(self, mountObject.rootVehicle or mountObject)
    end
end

local function getIsFillableObjectAvailable(trigger, superFunc)
    local available = superFunc(trigger)
    if available or trigger.isLoading or not fuelPumps[trigger] then return available end
    local first = next(trigger.fillableObjects)
    if first == nil or next(trigger.fillableObjects, first) == nil then return available end
    -- FS25 skips the last tank filled when another tank is present, even
    -- if that tank is full or inaccessible on foot. Retry only for the
    -- service stations, including the Daily's separate engine tank.
    for node, data in pairs(trigger.fillableObjects) do
        if data.lastWasFilled and (portableFuelNodes[node] == data.object or isDaily(data.object)) then
            data.lastWasFilled = false
            available = superFunc(trigger)
            data.lastWasFilled = true
            return available
        end
    end
    return available
end

local function onLoadTriggerCallback(trigger, superFunc, triggerId, otherId, onEnter, onLeave, onStay, otherShapeId)
    -- LoadTrigger looks up the tank by actor ID. A compound body can instead
    -- report the registered exact fill node in the shape argument.
    local node = portableFuelNodes[otherShapeId] and otherShapeId or portableFuelNodes[otherId] and otherId
    if node ~= nil then
        if onEnter and not trigger.automaticFilling then fuelPumps[trigger] = true end
        local entry = trigger.adsSkidEntries and trigger.adsSkidEntries[node]
        if entry ~= nil and (onEnter or onLeave) then
            -- Transfer ownership of the existing entry without restarting filling.
            entry.added = onLeave
            return
        end
        return superFunc(trigger, triggerId, node, onEnter, onLeave, onStay, otherShapeId)
    end
    superFunc(trigger, triggerId, otherId, onEnter, onLeave, onStay, otherShapeId)
    if trigger.fillableObjects == nil or (onEnter and next(stations) == nil) then return end
    if onEnter then
        local object = entityExists(otherId) and g_currentMission:getNodeObject(otherId) or nil
        if object == nil or (object[SPEC] ~= nil and not isDaily(object)) or object.getRootVehicle == nil
            or not CollisionFlag.getHasGroupFlagSet(otherId, CollisionFlag.FILLABLE) then
            return
        end
        addCarriedSkids(trigger, object, otherId)
    elseif onLeave and trigger.adsSkidEntries ~= nil then
        removeCarriedSkids(trigger, otherId)
    else
        return
    end
    refreshFuelPrompt(trigger)
end

--- The native fuel dialog reads the driven vehicle without a nil check, so a
--- player on foot beside the skid or FC20 gets the same dialog from here.
local function toggleLoading(trigger, superFunc)
    if trigger.isLoading or trigger.autoStart or ADS_Utils.isHeadlessServer() then
        return superFunc(trigger)
    end
    local station, player = trigger.validFillableObject, g_localPlayer
    if player == nil or player:getCurrentVehicle() ~= nil then
        return superFunc(trigger)
    end
    local skid = M.isStation(station)
    if not skid and not ADS_Canisters.isDieselCanister(station) then return superFunc(trigger) end
    local fillLevels = {}
    for fillType, level in pairs(trigger.source:getAllFillLevels(g_currentMission:getFarmId())) do
        if (skid or fillType == FillType.DIESEL)
            and (trigger.fillTypes == nil or trigger.fillTypes[fillType])
            and station:getFillUnitAllowsFillType(trigger.validFillableFillUnitIndex, fillType) then
            fillLevels[fillType] = level
        end
    end
    if next(fillLevels) == nil then return end
    SiloDialog.show(trigger.onFillTypeSelection, trigger, tostring(trigger.source:getName()), fillLevels,
        trigger.hasInfiniteCapacity)
end

if LoadTrigger ~= nil and LoadTrigger.loadTriggerCallback ~= nil and not M.loadTriggerHooked then
    LoadTrigger.loadTriggerCallback = Utils.overwrittenFunction(LoadTrigger.loadTriggerCallback, onLoadTriggerCallback)
    if LoadTrigger.getIsFillableObjectAvailable ~= nil then
        LoadTrigger.getIsFillableObjectAvailable = Utils.overwrittenFunction(LoadTrigger.getIsFillableObjectAvailable,
            getIsFillableObjectAvailable)
    end
    LoadTrigger.toggleLoading = Utils.overwrittenFunction(LoadTrigger.toggleLoading, toggleLoading)
    M.loadTriggerHooked = true
end

-- ==========================================================
--                         OIL GUN
-- ==========================================================

local function getGunPosition(station, index, player, forDisplay, includePreviews)
    if not M.canUseSupply(station, player) then return nil end
    local spec = fluidSpec(station)
    local bay = isDaily(station) and REAR_BAY or getToolBay(station, spec.slots ~= nil and spec.slots[index] or nil)
    if not isBayOpen(station, bay) then return nil end
    local previewOnly = not isOnServiceBaySide(station, player, bay)
    if previewOnly and not includePreviews then return nil end
    local distance, x, y, z = getDistanceToNode(player, spec.fillers[index])
    if distance ~= nil and (forDisplay or distance <= ADS_Config.FIELD_SERVICE_SKID.FILL_REACH) then
        return x, y, z, distance, previewOnly
    end
end

--- Station guns and canisters address the service slot explicitly so a
--- Daily's engine and supply tank remain distinct even within arm's reach.
function M.getGunPoint(gun, station, includePreviews)
    if not M.isFluidStation(station) then return nil end
    local isCanister = ADS_Canisters.isCanisterHandTool ~= nil and ADS_Canisters.isCanisterHandTool(gun)
    local fillType, liters, fluid, fromStation, diesel
    if isCanister then
        fillType, liters = ADS_Canisters.getHeldPourFluid(gun)
        fluid = ADS_Canisters.getContentInfo(fillType)
    elseif ADS_OilBarrels.isGun(gun) then
        local source, tank, capacity
        fillType, liters, fluid, source, tank, capacity, diesel = ADS_OilBarrels.getGunFluid(gun)
        fromStation = M.isFluidStation(source)
        if source == station or tank == nil or (fromStation and not M.canUseToolSupply(gun, gun:getCarryingPlayer())) then return nil end
    end
    if (not diesel and fluid == nil) or liters < MIN_TRANSFER then return nil end
    local player = gun:getCarryingPlayer()
    local index, slot
    if diesel or (isCanister and fluid.isFuel) then
        slot = REFILL_TANK_COUNT
        index = M.getSlotTank(station, slot)
    else
        index, slot = getServiceTank(station, fillType)
    end
    if index == nil then return nil end
    local x, y, z, distance, previewOnly = getGunPosition(station, index, player, true, includePreviews)
    if x == nil then return nil end
    local limits = ADS_Config.FIELD_SERVICE_SKID
    local reachable = not previewOnly and distance <= limits.FILL_REACH
    local aimed = reachable and getAimOffset(player, x, y, z) <= limits.FILL_AIM_RADIUS
    return {station = station, x = x, y = y, z = z, aimed = aimed, fillType = fillType,
        distance = distance, reach = limits.FILL_REACH, reachable = reachable, previewOnly = previewOnly or nil,
        slot = (isCanister or fromStation) and slot or nil}
end

-- ----------------------------------------------------------
--                         TANK SLOTS
-- ----------------------------------------------------------
-- A held canister or station gun pours into a service tank through the drum code of
-- ADS_Canisters: the station is the target and the logical slot its index.

--- Fill unit behind a slot of a station, or nil for anything else.
function M.getSlotTank(station, slot)
    if not M.isFluidStation(station) or slot == nil or slot < 1 or slot > REFILL_TANK_COUNT then return nil end
    local index = getTank(station, slot)
    if slot == REFILL_TANK_COUNT then
        -- Never target the carrier's own fuel tank or an unmapped filler.
        local fillers = fluidSpec(station).fillers
        local node = fillers ~= nil and fillers[index] or nil
        if not node or node == 0 then return nil end
    end
    return index
end

--- Client and server: the player stands at the open filler of this slot.
function M.canReachSlot(station, slot, player)
    local index = M.getSlotTank(station, slot)
    return index ~= nil and player.farmId == station:getOwnerFarmId() and getGunPosition(station, index, player) ~= nil
end

--- Litres of this fluid the tank still takes, and whether another grade is in it.
function M.getSlotRoom(station, slot, fillType)
    local index = M.getSlotTank(station, slot)
    if index == nil or not station:getFillUnitSupportsFillType(index, fillType) then return 0, false end
    if station:getFillUnitFillLevel(index) > 0 and station:getFillUnitFillType(index) ~= fillType then return 0, true end
    return getRoom(station, index, fillType), false
end

--- Client: node a canister pours over (ADS_DrumBung), or nil without a filler.
function M.getSlotFiller(station, slot)
    local index = M.getSlotTank(station, slot)
    local node = index ~= nil and fluidSpec(station).fillers[index] or nil
    return node ~= nil and node ~= 0 and node or nil
end

function M.getDieselTank(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or (M.isStation(vehicle) and not isDaily(vehicle))
        or vehicle.getConsumerFillUnitIndex == nil then return nil end
    local redDiesel = FillType.RED_DIESEL
    local index = redDiesel ~= nil and vehicle:getConsumerFillUnitIndex(redDiesel) or nil
    local fillType = redDiesel
    if index == nil then
        fillType = FillType.DIESEL
        index = vehicle:getConsumerFillUnitIndex(fillType)
    end
    if index == nil then return nil end
    local node = vehicle:getFillUnitExactFillRootNode(index)
    if node ~= nil and node ~= 0 then return index, node, fillType end
end

-- Both the client and server validate the same aim point, independent of the tank node.
local function getDieselPosition(vehicle, player, offset)
    if offset == nil or player == nil or player.rootNode == nil or player.rootNode == 0 then return end
    local x, y, z = ADS_ServicePoints.getOffsetPosition(vehicle, offset)
    local px, py, pz = getWorldTranslation(player.rootNode)
    local reachable = offset.exteriorSide ~= nil
        and ADS_ServicePoints.isExteriorWithinReach(vehicle, offset, px, py, pz)
    -- A saved position has no side restriction, see ADS_ServicePoints.isDrainWithinReach.
    if not reachable and (offset.exteriorSide == nil or offset.edited) then
        local distance = MathUtil.vector3Length(px - x, py - y, pz - z)
        reachable = distance <= ADS_Config.FIELD_SERVICE_SKID.DIESEL_FILL_REACH
    end
    return x, y, z, reachable
end

function M.getDieselPoint(gun, vehicle)
    if vehicle == nil or vehicle.getConsumerFillUnitIndex == nil then return nil end
    local player = gun:getCarryingPlayer()
    if player == nil or player:getIsInVehicle() then return nil end
    local canister = ADS_Canisters.isCanisterHandTool ~= nil and ADS_Canisters.isCanisterHandTool(gun)
    local fillType
    if canister then
        local fuel, liters = ADS_Canisters.getHeldPourFluid(gun)
        if fuel ~= FillType.DIESEL or (liters or 0) < MIN_TRANSFER then return nil end
        fillType = fuel
    else
        local station, _, tank, diesel = M.getToolSupply(gun)
        if not diesel or tank == nil then return nil end
        fillType = station:getFillUnitFillType(tank)
        if isDaily(station) and not M.canUseToolSupply(gun, player) then return nil end
    end
    local _, node, requiredFuel = M.getDieselTank(vehicle)
    if node == nil or (canister and fillType ~= requiredFuel)
        or not g_currentMission.accessHandler:canPlayerAccess(vehicle, player) then return nil end
    local offset = ADS_ServicePoints.getFuelInteractionOffset(vehicle, node)
    local x, y, z, reachable = getDieselPosition(vehicle, player, offset)
    if x == nil then return nil end
    local aimed = reachable and getAimOffset(player, x, y, z) <= ADS_Config.FIELD_SERVICE_SKID.DIESEL_FILL_AIM_RADIUS
    return {vehicle = vehicle, x = x, y = y, z = z, aimed = aimed,
        fillType = fillType, exterior = offset.exteriorSide ~= nil, offset = offset, reachable = reachable}
end

function M.getDieselFillInfo(vehicle, player, fillType, feedback)
    feedback = feedback or ADS_OilBarrels.GUN_FEEDBACK
    local index, node, requiredFuel = M.getDieselTank(vehicle)
    local offset = node ~= nil and ADS_ServicePoints.getFuelInteractionOffset(vehicle, node) or nil
    local _, _, _, reachable = getDieselPosition(vehicle, player, offset)
    if not reachable or player:getIsInVehicle() then
        return nil, feedback.NO_VEHICLE
    end
    if not g_currentMission.accessHandler:canPlayerAccess(vehicle, player)
        or (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or math.abs(vehicle:getLastSpeed()) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH then
        return nil, feedback.NOT_APPLICABLE
    end
    if ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle) then
        return nil, feedback.CONTRACT_LOCKED
    end
    if fillType ~= requiredFuel or not vehicle:getFillUnitAllowsFillType(index, fillType) then
        return nil, feedback.NOT_APPLICABLE
    end
    if vehicle:getIsMotorStarted() then return nil, feedback.ENGINE_RUNNING end
    if vehicle:getFillUnitFreeCapacity(index, fillType) < MIN_TRANSFER then
        return nil, feedback.ALREADY_MAX
    end
    return index
end

function M.pourDiesel(station, tank, vehicle, targetTank, liters)
    return transfer(vehicle, targetTank, station, tank, station:getFillUnitFillType(tank), liters)
end

function M.getGunFillInfo(station, player, trolley, fillType)
    -- This unindexed path is for trolleys only. Station guns send a slot.
    if M.isFluidStation(trolley) then return nil, ADS_OilBarrels.GUN_FEEDBACK.NOT_APPLICABLE end
    local index = M.isFluidStation(station) and getServiceTank(station, fillType) or nil
    if index == nil or getGunPosition(station, index, player) == nil then
        return nil, ADS_OilBarrels.GUN_FEEDBACK.NO_VEHICLE
    end
    if trolley == nil or trolley:getOwnerFarmId() ~= station:getOwnerFarmId()
        or not g_currentMission.accessHandler:canPlayerAccess(trolley, player) then
        return nil, ADS_OilBarrels.GUN_FEEDBACK.NOT_APPLICABLE
    end
    if station:getFillUnitFillLevel(index) > 0 and station:getFillUnitFillType(index) ~= fillType then
        return nil, ADS_OilBarrels.GUN_FEEDBACK.NOT_APPLICABLE
    end
    if getRoom(station, index, fillType) < MIN_TRANSFER then return index, ADS_OilBarrels.GUN_FEEDBACK.ALREADY_MAX end
    return index
end

function M.fillFromGun(station, index, trolley, sourceIndex, fillType, liters, available)
    if not station.isServer then return 0 end
    local amount = math.min(liters, available, getRoom(station, index, fillType))
    if amount <= 0 then return 0 end
    return transfer(station, index, trolley, sourceIndex, fillType, amount, available)
end

-- ==========================================================
--                      WORKSHOP REFILL
-- ==========================================================

local REFILL_FLUIDS = {
    {prefix = "ADS_MOTOR_OIL_", shopItem = "buy_motorOil.xml"},
    {prefix = "ADS_UTTO_OIL_", shopItem = "buy_uttoOil.xml"},
    {prefix = "ADS_HYDRAULIC_OIL_", shopItem = "buy_hydraulicOil.xml"},
    {prefix = "ADS_COOLANT_", shopItem = "buy_coolant.xml"},
}
local REFILL_QUOTE_TOLERANCE = 0.01
local REFILL_SHOP_DIRECTORY = (g_currentModDirectory or "") .. "objects/oilBarrel/"

local function canRefillWith(station, row, fillType)
    return fillType ~= nil and fillType ~= FillType.UNKNOWN
        and (row.level <= 0 or station:getFillUnitFillType(row.index) == fillType)
        and station:getFillUnitSupportsFillType(row.index, fillType)
end

local function addRefillOption(row, fillType, price, multiplier, grade)
    if price ~= nil and price > 0 then
        row.options[#row.options + 1] = {fillType = fillType, price = price * multiplier, grade = grade}
    end
end

local function addDrumRefillOptions(station, row, definition, multiplier)
    local storeItem = g_storeManager:getItemByXMLFilename(REFILL_SHOP_DIRECTORY .. definition.shopItem)
    if storeItem == nil then return end
    for configId, tier in ipairs(ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG) do
        local fillType = g_fillTypeManager:getFillTypeIndexByName(definition.prefix .. tier)
        if canRefillWith(station, row, fillType) then
            local drumPrice = ADS_Canisters.getShopPrice(storeItem, {fillUnit = configId, multipleItemPurchaseAmount = 1})
            if drumPrice ~= nil then
                addRefillOption(row, fillType, drumPrice / ADS_OilBarrels.LITERS_PER_BARREL, multiplier, string.lower(tier))
            end
        end
    end
end

local function addDieselRefillOption(station, row, fillType, multiplier)
    if canRefillWith(station, row, fillType) then
        local price = g_currentMission.economyManager:getCostPerLiter(fillType)
        addRefillOption(row, fillType, price, multiplier)
    end
end

--- Display order is motor oil, UTTO, hydraulic oil, coolant, and service diesel.
--- row.index is the native fill unit; the order uses the display position.
function M.getRefillRows(station)
    if not M.isFluidStation(station) then return nil end
    local rows = {}
    local multiplier = 1 + ADS_Config.FIELD_SERVICE_SKID.REFILL_MARKUP
    for slot = 1, REFILL_TANK_COUNT do
        local index = getTank(station, slot)
        local row = {index = index, level = index and station:getFillUnitFillLevel(index) or 0,
            capacity = index and station:getFillUnitCapacity(index) or 0, options = {}}
        rows[slot] = row
        -- Keep the five wire slots stable. Missing tanks have no purchasable options.
        if index ~= nil and slot <= SERVICE_TANK_COUNT then
            addDrumRefillOptions(station, row, REFILL_FLUIDS[slot], multiplier)
        elseif index ~= nil then
            addDieselRefillOption(station, row, FillType.DIESEL, multiplier)
            addDieselRefillOption(station, row, FillType.RED_DIESEL, multiplier)
        end
    end
    return rows
end

local function getRefillPrice(row, fillType)
    for _, option in ipairs(row.options) do
        if option.fillType == fillType then return option.price end
    end
end

function M.purchaseRefill(station, player, order, quotedTotal)
    if not M.isFluidStation(station) or not station.isServer or player == nil
        or (g_currentMission.getIsServer ~= nil and not g_currentMission:getIsServer())
        or type(order) ~= "table" or #order ~= REFILL_TANK_COUNT
        or type(quotedTotal) ~= "number" or not (quotedTotal > 0 and quotedTotal < math.huge)
        or not M.canShopRefill(station, player) then
        return false, 0
    end
    local farmId = player.farmId or (player.getFarmId ~= nil and player:getFarmId() or nil)
    if farmId == nil or farmId ~= station:getOwnerFarmId() then return false, 0 end
    local farm = g_farmManager:getFarmById(farmId)
    if farm == nil then return false, 0 end
    local rows = M.getRefillRows(station)
    if rows == nil then return false, 0 end

    local total = 0
    for slot, row in ipairs(rows) do
        local line = order[slot]
        local liters = type(line) == "table" and line.liters or nil
        if type(liters) ~= "number" or not (liters >= 0 and liters < math.huge) then return false, 0 end
        if liters > 0 then
            local price = getRefillPrice(row, line.fillType)
            if price == nil then return false, 0 end
            local room = getRoom(station, row.index, line.fillType)
            -- The UI uses whole litres. A request for the final litre can cover
            -- fractional free space, which is quoted and billed at actual volume.
            if room <= 0 or liters > math.ceil(room) then return false, 0 end
            row.liters = math.min(liters, room)
            row.price = price
            total = total + row.liters * price
        end
    end
    local balance = farm.getBalance ~= nil and farm:getBalance() or farm.money
    if total <= 0 or math.abs(total - quotedTotal) > REFILL_QUOTE_TOLERANCE or (tonumber(balance) or 0) < total then
        return false, 0
    end

    local actualCost, materialCost = 0, 0
    for slot, row in ipairs(rows) do
        if row.liters ~= nil then
            local added = station:addFillUnitFillLevel(farmId, row.index, row.liters, order[slot].fillType,
                ToolType.UNDEFINED, nil) or 0
            local cost = math.max(0, added) * row.price
            actualCost = actualCost + cost
            if slot <= SERVICE_TANK_COUNT then materialCost = materialCost + cost end
        end
    end
    if actualCost <= 0 then return false, 0 end
    ADS_Workshop.changeFarmBalance(farmId, -actualCost)
    if materialCost > 0 then
        ADS_ServiceMaterial.setCost(station, ADS_ServiceMaterial.getCost(station) + materialCost)
    end
    return true, actualCost
end

-- ==========================================================
--              CONFIGURABLE SERVICE FLUIDS
-- ==========================================================

-- Slots match the existing holder event. Six and seven are air and charger.
local TANK_KEYS = {
    "motorOil", "utto", "hydraulicOil", "coolant", "diesel",
    [8] = "usedOil", [9] = "usedCoolant"
}
local FLUID_KEY = "vehicle.adsServiceFluids"

local function updateTankDisplay(station, index)
    local displays = fluidSpec(station).tankDisplays
    local display = displays ~= nil and displays[index] or nil
    if display ~= nil then
        ADS_OilBarrels.showMeter(display, station:getFillUnitFillLevel(index))
    end
end

function F.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(FillUnit, specializations)
        and SpecializationUtil.hasSpecialization(HandToolHolders, specializations)
        and SpecializationUtil.hasSpecialization(ADS_ServiceMaterial, specializations)
end

function F.initSpecialization()
    local schema = Vehicle.xmlSchema
    schema:setXMLSpecializationType("ADS_ServiceFluids")
    schema:register(XMLValueType.NODE_INDEX, FLUID_KEY .. "#accessPlane", "Stand on the negative Z side to use shuttered tanks")
    for _, name in pairs(TANK_KEYS) do
        local key = FLUID_KEY .. "." .. name
        schema:register(XMLValueType.INT, key .. "#fillUnitIndex", "Delivery tank, separate from engine consumers")
        schema:register(XMLValueType.NODE_INDEX, key .. "#outlet", "Start of the dispensing hose")
        schema:register(XMLValueType.NODE_INDEX, key .. "#filler", "Refill point for service drums")
        schema:register(XMLValueType.INT, key .. "#bayIndex", "Shutter that must be open to use this tank's gun and filler")
        schema:register(XMLValueType.FLOAT, key .. "#hoseLeadLength", "Length of the hose constrained to the outlet's positive Z axis")
        schema:register(XMLValueType.NODE_INDEX, key .. "#stowedHose", "Hose shown while the gun is in its holder")
        schema:register(XMLValueType.NODE_INDEX, key .. "#display", "Root of the station's whole-litre display digits")
    end
    schema:setXMLSpecializationType()
end

function F.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onRegistered", "onDelete", "onFillUnitFillLevelChanged"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, F)
    end
end

function F.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "onHandToolHolderFinished", M.onHandToolHolderFinished)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getFillUnitAllowsFillType", M.getFillUnitAllowsFillType)
end

local function supportsTank(vehicle, slot, index)
    if vehicle:getFillUnits()[index] == nil then return false end
    if toolMounts[slot].waste then
        local fillType = ADS_UsedFluids.getFillTypeIndex(slot == 8 and "oil" or "coolant")
        return fillType ~= nil and vehicle:getFillUnitSupportsFillType(index, fillType)
    end
    if slot == 5 then
        return vehicle:getFillUnitSupportsFillType(index, FillType.DIESEL)
            and (vehicle.getConsumerFillUnitIndex == nil or (vehicle:getConsumerFillUnitIndex(FillType.DIESEL) ~= index
                and (FillType.RED_DIESEL == nil or vehicle:getConsumerFillUnitIndex(FillType.RED_DIESEL) ~= index)))
    end
    for _, tier in ipairs(ADS_Canisters.QUALITY_BY_FILL_UNIT_CONFIG) do
        local fillType = g_fillTypeManager:getFillTypeIndexByName(REFILL_FLUIDS[slot].prefix .. tier)
        if fillType ~= nil and fillType ~= FillType.UNKNOWN and vehicle:getFillUnitSupportsFillType(index, fillType) then
            return true
        end
    end
    return false
end

local function loadConfiguredTanks(self, spec)
    local xml = self.xmlFile
    local showPresentation = self.isClient and not ADS_Utils.isHeadlessServer()
    spec.tanks, spec.slots, spec.fillers = {}, {}, {}
    spec.toolHolders, spec.toolOutlets, spec.stowedHoses = {}, {}, {}
    spec.toolBays, spec.hoseLeadLengths = {}, {}
    spec.tankDisplays = showPresentation and {} or nil
    local accessPlane = xml:getValue(FLUID_KEY .. "#accessPlane", nil, self.components, self.i3dMappings)
    if accessPlane ~= 0 then spec.accessPlane = accessPlane end
    for slot = 1, #toolMounts do
        local name = TANK_KEYS[slot]
        local key = name and FLUID_KEY .. "." .. name
        local index = key and xml:getValue(key .. "#fillUnitIndex")
        if index ~= nil then
            if spec.slots[index] ~= nil or not supportsTank(self, slot, index) then
                Logging.xmlWarning(xml, "Invalid or duplicate service tank at %s", key)
            else
                spec.configured = true
                if slot <= REFILL_TANK_COUNT then spec.hasSupply = true end
                spec.tanks[slot], spec.slots[index] = index, slot
                local outlet = xml:getValue(key .. "#outlet", nil, self.components, self.i3dMappings)
                if outlet ~= 0 then spec.toolOutlets[slot] = outlet end
                spec.fillers[index] = xml:getValue(key .. "#filler", nil, self.components, self.i3dMappings)
                spec.toolBays[slot] = xml:getValue(key .. "#bayIndex")
                if showPresentation then
                    spec.hoseLeadLengths[slot] = xml:getValue(key .. "#hoseLeadLength")
                    local parked = xml:getValue(key .. "#stowedHose", nil, self.components, self.i3dMappings)
                    if parked ~= 0 then spec.stowedHoses[slot] = parked end
                    local display = xml:getValue(key .. "#display", nil, self.components, self.i3dMappings)
                    if display ~= nil and display ~= 0 then
                        spec.tankDisplays[index] = ADS_OilBarrels.collectMeter(display, true)
                    end
                end
                if slot == 5 then
                    spec.fuelFillUnitIndex = index
                    spec.fuelFillRootNode = self:getFillUnitExactFillRootNode(index)
                    if self.spec_motorized ~= nil then
                        SpecializationUtil.removeEventListener(self, "onFillUnitFillLevelChanged", Motorized)
                        spec.forwardMotorized = true
                    end
                end
            end
        end
    end
end

function F:onLoad()
    if self[SPEC] == nil then loadConfiguredTanks(self, self[FLUIDS]) end
end

function F:onFillUnitFillLevelChanged(index, ...)
    if self[SPEC] ~= nil then return end
    local spec = self[FLUIDS]
    if spec.forwardMotorized and index ~= spec.fuelFillUnitIndex then
        Motorized.onFillUnitFillLevelChanged(self, index, ...)
    end
    updateTankDisplay(self, index)
end

-- ==========================================================
--                BUILT-IN STATION EQUIPMENT
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(HandToolHolders, specializations)
        and SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
        and SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. MOD_NAME .. ".adsFieldServiceSkid"
    ADS_VehicleToolBox.registerSavegameSchema(Vehicle.xmlSchemaSavegame, key)
    Vehicle.xmlSchemaSavegame:register(XMLValueType.BOOL, key .. "#toolSetInitialized", "SU-400 case tools are physical items")
    Vehicle.xmlSchemaSavegame:register(XMLValueType.INT, key .. "#lockerSlotsPerSide", "Saved width of each truck locker")
end

-- The same check runs again when a remote hook request reaches the server.
-- A folding boom still crosses the path of the rear sling legs.
function M:canLiftSkid()
    local spec = self[SPEC]
    return spec ~= nil and not spec.craneDeployed and spec.craneProgress == 0
        and self.dynamicMountType == MountableObject.MOUNT_TYPE_NONE
end

function M:isSkidLiftAllowed(superFunc, farmId, attacherVehicle)
    local allowed, warning = superFunc(self, farmId, attacherVehicle)
    if allowed and not self:adsCanLiftSkid() then
        return false, g_i18n:getText("ads_skid_lift_blocked")
    end
    return allowed, warning
end

function M:getSkidSupportsTensionBelts(superFunc)
    return not isSuspended(self) and superFunc(self)
end

function M.registerFunctions(vehicleType)
    if vehicleType.name == SKID_TYPE then
        SpecializationUtil.registerFunction(vehicleType, "adsCanLiftSkid", M.canLiftSkid)
    end
    SpecializationUtil.registerFunction(vehicleType, "adsCanCloseDailyServiceBay", M.canCloseServiceBay)
end

function M:onHandToolHolderFinished(superFunc, holder, args)
    local xmlIndex = tonumber(args.key:match("%((%d+)%)$"))
    if xmlIndex == nil then return superFunc(self, holder, args) end
    local spec = fluidSpec(self)
    local pending = spec.pendingToolHolders or {}
    spec.pendingToolHolders = pending
    pending[xmlIndex] = {holder = holder, args = args}

    -- Native save and stream code pairs holders by array position. Keep that
    -- order identical even when shared I3D loads finish in a different order.
    local index = spec.nextToolHolderIndex or 0
    while pending[index] ~= nil do
        local completed = pending[index]
        pending[index] = nil
        index = index + 1
        spec.nextToolHolderIndex = index
        superFunc(self, completed.holder, completed.args)
    end
end

function M:getIsMapHotspotVisible(superFunc)
    if isDaily(self) then return superFunc(self) end
    if Vehicle ~= nil and Vehicle.getIsMapHotspotVisible ~= nil then
        return Vehicle.getIsMapHotspotVisible(self)
    end
    return true
end

function M:getShowInVehiclesOverview(superFunc)
    if isDaily(self) then return superFunc(self) end
    if Vehicle ~= nil and Vehicle.getShowInVehiclesOverview ~= nil then
        return Vehicle.getShowInVehiclesOverview(self)
    end
    return self.showInVehicleOverview ~= false
end

function M:getCanBeReset(superFunc)
    if isDaily(self) then return superFunc(self) end
    if Vehicle ~= nil and Vehicle.getCanBeReset ~= nil then
        return Vehicle.getCanBeReset(self)
    end
    return self.canBeReset ~= false
end

function M.registerOverwrittenFunctions(vehicleType)
    if vehicleType.name == SKID_TYPE then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "isAttachAllowed", M.isSkidLiftAllowed)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSupportsTensionBelts", M.getSkidSupportsTensionBelts)
    end
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAllowLoadTriggerActivation",
        M.getAllowLoadTriggerActivation)
    -- Keep native pickup and map behaviour. Holder and fill overrides belong to F.
    if vehicleType.name == BED_TYPE then return end
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", M.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsMapHotspotVisible", M.getIsMapHotspotVisible)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getShowInVehiclesOverview", M.getShowInVehiclesOverview)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeReset", M.getCanBeReset)
    if vehicleType.functions ~= nil and vehicleType.functions.getMeshNodes ~= nil then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMeshNodes", M.getMeshNodes)
    end
    -- The pushed service cart: its drawer interlock.
    if PushHandTool ~= nil and SpecializationUtil.hasSpecialization(PushHandTool, vehicleType.specializations) then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsEnterableFromMenu", M.getIsEnterableFromMenu)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getInteractionHelp", M.getInteractionHelp)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "interact", M.interact)
    end
end

function M:onFillUnitFillLevelChanged(fillUnitIndex, fillLevelDelta, fillType, ...)
    if isDaily(self) and fillType == FillType.DIESEL and fillLevelDelta > 0
        and fillUnitIndex == self:getConsumerFillUnitIndex(FillType.DIESEL) then
        Motorized.onFillUnitFillLevelChanged(self, fillUnitIndex, fillLevelDelta, fillType, ...)
    end
    updateTankDisplay(self, fillUnitIndex)
end

function M.registerEventListeners(vehicleType)
    if vehicleType.name == MOD_NAME .. ".adsDailyService" then
        SpecializationUtil.registerEventListener(vehicleType, "onLightsTypesMaskChanged", M)
    elseif vehicleType.name == BED_TYPE then
        SpecializationUtil.registerEventListener(vehicleType, "onAnimationPartChanged", M)
        SpecializationUtil.registerEventListener(vehicleType, "onPreDetach", M)
        SpecializationUtil.registerEventListener(vehicleType, "onRootVehicleChanged", M)
    elseif vehicleType.name == MOD_NAME .. ".adsFieldServiceSkid" then
        SpecializationUtil.registerEventListener(vehicleType, "onDynamicMountTypeChanged", M)
    end
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onUpdate", "onDelete", "saveToXMLFile",
        "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream",
        "onFillUnitFillLevelChanged"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

--- Node of an i3d mapping id, or nil when the vehicle XML does not map it
--- (the service cart leaves out the skid's diesel, lights and mounts;
--- I3DUtil.indexToObject would log every missing id as an error).
local function getMappedNode(vehicle, id)
    -- The Daily resolves its station nodes as the skid always did (it has
    -- none of the cart's).
    local spec = vehicle[SPEC]
    if spec ~= nil and spec.isDaily and string.sub(id, 1, 4) ~= "cart" then
        return I3DUtil.indexToObject(vehicle.components, id, vehicle.i3dMappings)
    end
    if vehicle.i3dMappings == nil or vehicle.i3dMappings[id] == nil then return nil end
    return I3DUtil.indexToObject(vehicle.components, id, vehicle.i3dMappings)
end

function M:onLoad()
    local spec = self[SPEC]
    if self.typeName == SKID_TYPE and self.spec_tensionBelts ~= nil and self.spec_tensionBelts.hasTensionBelts then
        rackDecks[self] = self.spec_tensionBelts.linkNode
    end
    for _, paint in ipairs(CART_PAINT_SLOTS) do
        local node = getMappedNode(self, paint.node)
        if node ~= nil then
            -- Every material of a paint shape is the one paint (the frame has two subsets).
            for index = 0, getNumOfMaterials(node) - 1 do
                setMaterialSlotName(node, index, paint.slot)
            end
        end
    end
    spec.isBed = self.typeName == BED_TYPE
    if spec.isBed and self.isClient and not ADS_Utils.isHeadlessServer() then
        spec.winchHoist = getMappedNode(self, "workshopAnimSkidcranehoist")
        spec.winchHook = getMappedNode(self, "workshopAnimSkidcranehook")
    end
    spec.isDaily = self.i3dMappings ~= nil and self.i3dMappings.dailyServiceStation ~= nil
    if spec.isDaily then
        -- Motorized otherwise sets the DEF level from ANY diesel tank, even
        -- lowering it when the first few litres go into the delivery reel's tank.
        SpecializationUtil.removeEventListener(self, "onFillUnitFillLevelChanged", Motorized)
        spec.dailyRearPlane = I3DUtil.indexToObject(self.components, "dailyRearPlane", self.i3dMappings)
    end
    local tankOffset = getTankOffset(self)
    spec.lockers = {}
    local first = 1
    for _, definition in ipairs(CART_COMPARTMENTS) do
        if getMappedNode(self, definition.node) ~= nil then
            local count = math.min(ADS_Config.FIELD_SERVICE_SKID[definition.slots], ADS_VehicleToolBox.MAX_SLOTS)
            table.insert(spec.lockers, {
                node = getMappedNode(self, definition.node),
                axis = definition.axis,
                outward = definition.outward,
                kinds = definition.kinds,
                drawer = definition.drawer == true,
                anySide = definition.anySide == true,
                allPartSizes = definition.allPartSizes == true,
                textKey = definition.textKey,
                first = first,
                count = count,
            })
            first = first + count
        end
    end
    spec.compartments = #spec.lockers > 0
    if spec.compartments then
        spec.beltCargoNodes = {
            battery = {},
            top = {},
            greaseGun = getMappedNode(self, "beltGreaseGun"),
            jumperCables = getMappedNode(self, "beltJumperCables"),
        }
        for _, grade in ipairs(BATTERY_GRADES) do
            spec.beltCargoNodes.battery[grade] = getMappedNode(self, "beltBattery" .. grade)
        end
        for zone in ipairs(CART_DISPLAY_ZONES.top) do
            spec.beltCargoNodes.top[zone] = getMappedNode(self, "beltTop" .. zone)
        end
    elseif spec.isBed then
        -- Both anchors lead to the same locker once the drawer extends.
        spec.lockers[1] = {node = getMappedNode(self, "workshopDrawerLocker"),
            shelfNode = getMappedNode(self, "workshopShelfLocker"), bay = BED_DRAWER, anySide = true}
    else
        -- Keep the original iteration order: bank one retains the legacy
        -- first half of the save slots after both move into ShutterWeld.
        for index, definition in ipairs(LOCKER_SIDES) do
            spec.lockers[index] = {
                node = getMappedNode(self, definition.node),
                -- Aim at the raised A/B plates while retaining the original reach from the player's feet.
                markerNode = spec.isDaily and getMappedNode(self, definition.dailyMarker) or nil,
                outward = spec.isDaily and -1 or definition.outward,
                bay = spec.isDaily and WELDER_BAY or nil,
            }
        end
    end
    spec.drawer = getMappedNode(self, "cartDrawer")
    for _, side in ipairs(spec.lockers) do
        if side.drawer then side.markerNode = spec.drawer end
    end
    spec.drawerHandle = getMappedNode(self, "cartDrawerHandle")
    spec.drawerOpen, spec.drawerProgress = false, 0
    -- An empty cart has its XML wheel masses (CART LOAD).
    spec.cartLoaded = false
    spec.drawerSlide = getMappedNode(self, "cartDrawerSlide")
    spec.drawerInterior = getMappedNode(self, "cartDrawerInterior")
    if spec.drawer ~= nil then setDrawerInteriorVisible(spec, false) end
    if spec.drawer ~= nil then
        spec.drawerX, spec.drawerY, spec.drawerZ = getTranslation(spec.drawer)
    end
    if spec.drawerSlide ~= nil then
        spec.drawerSlideX, spec.drawerSlideY, spec.drawerSlideZ = getTranslation(spec.drawerSlide)
    end
    -- The worktop display collisions start disabled on every machine; each
    -- machine enables a spot's box while it holds an item (updateDisplayCollisions).
    local displayCollisions = {}
    for group, zones in pairs(spec.compartments and CART_DISPLAY_COLLISIONS or {}) do
        displayCollisions[group] = {}
        for zone, names in ipairs(zones) do
            local boxes = {}
            for name, mapping in pairs(type(names) == "table" and names or {names}) do
                local entry = {collision = getMappedNode(self, mapping)}
                if entry.collision ~= nil then
                    ADS_OilBarrels.initCollision(entry)
                    ADS_OilBarrels.setCollisionEnabled(entry, false)
                    boxes[name] = entry
                end
            end
            displayCollisions[group][zone] = boxes
        end
    end
    spec.displayCollisions = displayCollisions
    if self.isClient and spec.compartments and not ADS_Utils.isHeadlessServer() then
        spec.display = {tools = {}, copies = {}, zones = {}, shown = {},
            jumperCoil = getMappedNode(self, "cartJumperCables")}
        for group, names in pairs(CART_DISPLAY_ZONES) do
            spec.display.zones[group] = {}
            for _, name in ipairs(names) do
                local node = getMappedNode(self, name)
                if node ~= nil then table.insert(spec.display.zones[group], node) end
            end
        end
        if spec.display.jumperCoil ~= nil then setVisibility(spec.display.jumperCoil, false) end
    elseif self.isClient and spec.isBed and not ADS_Utils.isHeadlessServer() then
        local anchor = getMappedNode(self, "workshopToolShelf")
        if anchor ~= nil and anchor ~= 0 then spec.toolShelf = {node = anchor, items = {}, copies = {}, pockets = {}} end
    end
    spec.lightSwitch = getMappedNode(self, "skidLightSwitch")
    spec.workLights = getMappedNode(self, "skidWorkLights")
    spec.rearLightOff = getMappedNode(self, "skidRearLightOff")
    spec.sideLightsOff = getMappedNode(self, "skidSideLightsOff")
    spec.workLightsDirtyFlag = self:getNextDirtyFlag()
    applyWorkLights(self, false)
    if spec.isDaily or self.typeName == SKID_TYPE then
        spec.craneType = (self.configurations and self.configurations.design9) or CRANE_STANDARD
    end
    if spec.craneType ~= CRANE_NONE then
        spec.craneSwitch = getMappedNode(self, "skidCraneSwitch")
    end
    -- The body already synchronizes its crane with the shutter animations.
    if not spec.isBed then spec.craneDirtyFlag = self:getNextDirtyFlag() end
    spec.craneDeployed, spec.craneReady = false, false
    -- The service cart shares this specialization but has no crane; the Daily has its own.
    if spec.craneSwitch ~= nil and not spec.isDaily and self.isClient and not ADS_Utils.isHeadlessServer() then
        local nodes = {feed = {}}
        for _, name in ipairs({"Mast", "Boom", "Brace", "Tip", "Hoist", "Hook"}) do
            nodes[name] = I3DUtil.indexToObject(self.components, "skidCrane" .. name, self.i3dMappings)
        end
        for i = 1, #CHAIN_FEED_START do
            nodes.feed[i] = I3DUtil.indexToObject(self.components, "skidCraneFeed" .. i, self.i3dMappings)
        end
        spec.craneNodes = nodes
        setRotation(nodes.Hoist, 0, 0, BOOM_ELEVATION)
    end
    setCraneProgress(self, 0)
    if spec.isBed then
        loadConfiguredTanks(self, spec)
        if spec.fuelFillUnitIndex ~= nil and FillType.RED_DIESEL ~= nil then
            self:getFillUnitSupportedFillTypes(spec.fuelFillUnitIndex)[FillType.RED_DIESEL] = true
        end
        -- Only these two native holders have no tank. Both are in bay one.
        for _, slot in ipairs({mountsByType.ADSAIRGUN, mountsByType.ADSCHARGERCABLES}) do
            spec.toolOutlets[slot] = getMappedNode(self, toolMounts[slot].outlet)
            spec.toolBays[slot] = AIR_BAY
        end
    else
        spec.toolHolders, spec.toolOutlets, spec.stowedHoses = {}, {}, {}
        for index, mount in ipairs(toolMounts) do
            spec.toolOutlets[index] = getMappedNode(self, mount.outlet)
            if not spec.isDaily and mount.stowedHose ~= nil then
                spec.stowedHoses[index] = getMappedNode(self, mount.stowedHose)
            end
        end
    end
    spec.chargerLeads = {outlets = {
        pos = spec.toolOutlets[mountsByType.ADSCHARGERCABLES],
        neg = getMappedNode(self, "skidCablesStartNegative")
    }}
    if self.isClient and ADS_Audio ~= nil and not ADS_Utils.isHeadlessServer() then
        -- The skid's air gun and light switch sounds; the service cart has
        -- neither and keeps the rolling loop ADS_PushCart loaded.
        if spec.lightSwitch ~= nil or spec.toolOutlets[mountsByType.ADSAIRGUN] ~= nil then
            local kinds = {["tool.pushCart.airCompressor"] = true, fieldServiceSkid = true}
            -- The drive sample links to skidCraneSwitch. The SU-400 has its own animated crane.
            if spec.craneSwitch ~= nil and spec.craneSwitch ~= 0 then
                kinds.fieldServiceSkidCrane = true
            end
            if type(self.adsAudioToolKind) == "string" then
                kinds[self.adsAudioToolKind] = true
                ADS_Audio.releaseToolSamples(self)
            end
            self.adsAudioToolKind = kinds
            ADS_Audio.loadToolSamples(self)
        end
    end
    if spec.isBed then return end -- Tank indices, fillers and displays already came from XML.
    spec.fillers = {}
    for index, mapping in ipairs(FILLERS) do
        spec.fillers[index + tankOffset] = getMappedNode(self, mapping)
    end
    if FillType.DIESEL ~= nil then
        for index = SERVICE_TANK_COUNT + 1 + tankOffset, #self:getFillUnits() do
            local node = self:getFillUnitExactFillRootNode(index)
            if node ~= nil and node ~= 0 and self:getFillUnitSupportsFillType(index, FillType.DIESEL) then
                spec.fuelFillUnitIndex, spec.fuelFillRootNode = index, node
                local redDiesel = FillType.RED_DIESEL
                if redDiesel ~= nil then
                    self:getFillUnitSupportedFillTypes(index)[redDiesel] = true
                end
                break
            end
        end
    end
    if self.isClient and not spec.isDaily and not ADS_Utils.isHeadlessServer() then
        spec.tankDisplays = {}
        for index, mapping in ipairs(TANK_DISPLAYS) do
            spec.tankDisplays[index] = ADS_OilBarrels.collectMeter(
                getMappedNode(self, mapping), true)
        end
        if spec.fuelFillUnitIndex ~= nil then
            spec.tankDisplays[spec.fuelFillUnitIndex] = ADS_OilBarrels.collectMeter(
                getMappedNode(self, "skidDisplayDiesel"), true)
        end
    end
end

function M:onPostLoad(savegame)
    if not self.isServer then return end
    local spec = self[SPEC]
    if savegame == nil then
        if ADS_ObjectStorage ~= nil and ADS_ObjectStorage.getSavegame(self, nil) ~= nil then return end
        if spec.isBed then
            local loadingData = self.vehicleLoadingData
            spec.spawnToolSet = loadingData == nil or loadingData.saleItem == nil
            return
        end
        -- The contents choice is only applied on purchase (not when taken out of storage).
        local selection = self.configurations ~= nil and self.configurations.design2 or nil
        local option = selection ~= nil and ConfigurationUtil.getConfigItemByConfigId(
            self.configFileName, "design2", selection) or nil
        spec.spawnToolSet = option ~= nil and option.saveId == "WITH_TOOLS"
    elseif not savegame.resetVehicles then
        local key = savegame.key .. "." .. MOD_NAME .. ".adsFieldServiceSkid"
        -- The original Daily saved two banks of 16 without a layout attribute.
        local savedWidth = isDaily(self) and savegame.xmlFile:getValue(key .. "#lockerSlotsPerSide", 16) or nil
        ADS_VehicleToolBox.loadState(self, savegame.xmlFile, key, savedWidth)
        -- The old drawer had decorative tools. Upgrade only an empty locker.
        -- Pending saved IDs count as occupied even before the items load.
        if spec.isBed and not savegame.xmlFile:getValue(key .. "#toolSetInitialized", false) then
            for slot = 1, M.getStorageSlotCount(self) do
                if ADS_VehicleToolBox.isSlotOccupied(self, slot) then return end
            end
            spec.spawnToolSet = true
        end
    end
end

local function bindParkedTool(holder, parked)
    -- Native storage links the spawned tool under this transform. Its visual
    -- automatically returns when the tool is reparented to a player.
    setVisibility(holder.holderNode, false)
    if parked == nil or parked == 0 then return end
    local spawned = holder:getSpawnedHandTool()
    setVisibility(parked, spawned ~= nil and holder:getHandTool() == spawned)
    local storeCallback, pickupCallback = holder.storeCallback, holder.pickupCallback
    holder:setStoreCallback(function(tool)
        if storeCallback ~= nil then storeCallback(tool) end
        if tool == spawned then setVisibility(parked, true) end
    end)
    holder:setPickupCallback(function(tool)
        if pickupCallback ~= nil then pickupCallback(tool) end
        if tool == spawned then setVisibility(parked, false) end
    end)
end

function F:onRegistered()
    if not M.isFluidStation(self) then return end
    local spec = fluidSpec(self)
    for index in pairs(spec.tankDisplays or {}) do
        updateTankDisplay(self, index)
    end
    spec.pendingToolHolders, spec.nextToolHolderIndex = nil, nil
    for _, holder in ipairs(self.spec_handToolHolders.handToolHolders) do
        local index = mountsByType[holder.holderType]
        if index ~= nil and (spec.tanks == nil or (spec.toolOutlets[index] ~= nil
            and spec.toolHolders[index] == nil)) then
            spec.toolHolders[index] = holder
            -- The holder still owns and synchronizes the tool. Its native
            -- object action shares R with straps, so the ADS point owns input.
            holder.activatable.getIsActivatable = function() return false end
            if index == mountsByType.ADSCHARGERCABLES and (spec.isDaily or spec.isBed) then
                if self.isClient and not ADS_Utils.isHeadlessServer() then
                    local mapping = spec.isDaily and ("dailyParked" .. index) or "skidParkedCharger"
                    local parked = getMappedNode(self, mapping)
                    spec.chargerLeads.storedLeads = parked ~= 0 and parked or nil
                    spec.chargerLeads.shown = {}
                    bindParkedTool(holder)
                    ADS_MobileCharger.updateStationCables(self)
                end
            elseif spec.isDaily and self.isClient and not ADS_Utils.isHeadlessServer() then
                bindParkedTool(holder, getMappedNode(self, "dailyParked" .. index))
            elseif spec.isBed and index > REFILL_TANK_COUNT then
                if self.isClient and not ADS_Utils.isHeadlessServer() then
                    -- The two external waste sockets remain on the body.
                    bindParkedTool(holder, index == mountsByType.ADSAIRGUN and getMappedNode(self, "skidParkedAirGun") or nil)
                end
            elseif spec.tanks ~= nil and spec.stowedHoses[index] ~= nil then
                local tool = holder:getSpawnedHandTool()
                setVisibility(spec.stowedHoses[index], tool ~= nil and holder:getHandTool() == tool)
            end
        end
    end
    stations[self] = true
    if self[SPEC] ~= nil and not spec.isDaily and spec.fuelFillRootNode ~= nil then
        portableFuelNodes[spec.fuelFillRootNode] = self
    end
end

-- Registration runs after FS25 restores the property state from the save.
function M:onRegistered()
    local spec = self[SPEC]
    if M.isCart(self) then carts[self] = true end
    if spec.spawnToolSet then
        spec.spawnToolSet = false
        if not spec.isBed or self.propertyState == VehiclePropertyState.OWNED then
            ADS_ToolCase.spawnToolSet(self, spec.isBed and "designColor" or nil)
        end
    end
    if spec.drawer ~= nil then ADS_ToolCase.addLookClient(self) end
end

local function checkCraneSupports(station, spec)
    if canSetSupports(station) then return true end
    local operatorId = spec.craneOperatorId
    setCraneTarget(station, false)
    ADS_FieldServiceSkidCraneEvent.notifyUnsupported(station, operatorId)
    return false
end

local function updateCrane(station, dt)
    local spec = station[SPEC]
    if not spec.craneDeployed and spec.craneProgress == 0 then return end
    if station.isServer and spec.craneDeployed and not isStopped(station) then
        setCraneTarget(station, false)
    elseif station.isServer and spec.isDaily and spec.craneReady then
        -- Terrain can change under a parked truck. Only the deployed server
        -- instance probes the ground, at most once per interval.
        local interval = ADS_Config.FIELD_SERVICE_SKID.DAILY_SUPPORT_CHECK_MS
        spec.supportCheckElapsed = (spec.supportCheckElapsed or 0) + dt
        if spec.supportCheckElapsed >= interval then
            spec.supportCheckElapsed = spec.supportCheckElapsed % interval
            checkCraneSupports(station, spec)
        end
    end
    local target = spec.craneDeployed and 1 or 0
    if spec.craneProgress ~= target then
        local config = ADS_Config.FIELD_SERVICE_SKID
        local step = dt / (spec.isDaily and config.DAILY_CRANE_DURATION_MS or config.CRANE_DURATION_MS)
        local progress = spec.craneDeployed and math.min(target, spec.craneProgress + step)
            or math.max(target, spec.craneProgress - step)
        setCraneProgress(station, progress)
        if station.isServer and progress == target then
            -- Recheck after the suspension settles. A foot beyond its stroke
            -- must not unlock repairs, even for one frame.
            if spec.craneDeployed and not checkCraneSupports(station, spec) then return end
            setCraneReady(spec, spec.craneDeployed)
            station:raiseDirtyFlags(spec.craneDirtyFlag)
        end
    end
    -- Deployed skids keep checking motion on the server even when the pallet
    -- itself sleeps on a carrier. Folded skids and finished client poses can idle.
    if spec.craneProgress ~= target or (station.isServer and spec.craneDeployed) then station:raiseActive() end
end

function M:onUpdate(dt)
    local spec = self[SPEC]
    if spec.pendingSkidBelts ~= nil then
        lockSkidBeltJoint(self, spec.pendingSkidBelts)
        spec.pendingSkidBelts = nil
    end
    if not spec.isBed then updateCrane(self, dt) end
    local target = spec.drawerOpen and 1 or 0
    if spec.drawer ~= nil and spec.drawerProgress ~= target then
        local step = math.max(dt or 0, 0) / ADS_Config.FIELD_SERVICE_SKID.CART_DRAWER_MOVE_MS
        spec.drawerProgress = spec.drawerOpen and math.min(1, spec.drawerProgress + step)
            or math.max(0, spec.drawerProgress - step)
        applyDrawerPose(self)
        self:raiseActive()
    end
    if not self.isClient or ADS_Utils.isHeadlessServer() then return end
    ADS_MobileCharger.updateStationCables(self)

    -- Finish smoothing the client's speed after the final position interpolation.
    -- Otherwise a stationary skid can keep a speed that blocks all interactions.
    if not self.isServer and self.synchronizePosition and self.networkTimeInterpolator ~= nil
        and math.abs(self:getLastSpeed()) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
        and not self.networkTimeInterpolator:isInterpolating() then
        self:raiseActive()
    end
end

function F:onDelete()
    local spec = fluidSpec(self)
    if spec ~= nil and spec.fuelFillRootNode ~= nil and portableFuelNodes[spec.fuelFillRootNode] == self then
        portableFuelNodes[spec.fuelFillRootNode] = nil
        releaseCarrierContacts(self)
    end
    stations[self] = nil
end

function M:onDelete()
    rackDecks[self], nearbyRacks[self] = nil, nil
    carts[self] = nil
    M.clearCartVisuals(self)
    local shelf = self[SPEC].toolShelf
    if shelf ~= nil then
        for slot in pairs(shelf.copies) do deleteCopy(shelf.copies, slot) end
        ADS_ToolCase.clearPocketVisuals(shelf.pockets)
        self[SPEC].toolShelf = nil
    end
    if ADS_ToolCase ~= nil then ADS_ToolCase.removeLookClient(self) end
    ADS_MobileCharger.removeCables(self, self[SPEC].chargerLeads)
    if self.isClient and ADS_Audio ~= nil and not ADS_Utils.isHeadlessServer() then ADS_Audio.releaseToolSamples(self) end
    -- Stored items are put beside the skid (sold, reset or removed).
    if ADS_VehicleToolBox ~= nil and self.spec_AdvancedDamageSystem == nil then
        ADS_VehicleToolBox.onVehicleDelete(self)
    end
end

function M:saveToXMLFile(xml, key)
    if isDaily(self) then xml:setValue(key .. "#lockerSlotsPerSide", M.getStorageSlotCount(self) / 2) end
    -- Keep this marker even after the player removes the last item.
    if isBed(self) then xml:setValue(key .. "#toolSetInitialized", true) end
    ADS_VehicleToolBox.saveState(self, xml, key)
end

local function writeCraneState(spec, streamId)
    streamWriteBool(streamId, spec.craneDeployed)
    streamWriteBool(streamId, spec.craneReady)
    streamWriteFloat32(streamId, spec.craneProgress)
end

local function readCraneState(station, streamId, playSwitch)
    local spec = station[SPEC]
    local deployed = streamReadBool(streamId)
    local ready = streamReadBool(streamId)
    local progress = streamReadFloat32(streamId)
    -- Initial sync, end stops and automatic stowing in motion have no button click.
    if playSwitch and deployed ~= spec.craneDeployed and isStopped(station) then
        playControlSwitch(station, deployed)
    end
    spec.craneDeployed = deployed
    setCraneProgress(station, progress)
    setCraneReady(spec, ready)
    if progress ~= (deployed and 1 or 0) then station:raiseActive() end
end

-- A cart with a drawer (the same XML on every machine) adds its open state.
local function readDrawerState(station, streamId, initial)
    local spec = station[SPEC]
    if spec.drawer == nil then return end
    applyDrawerOpen(station, streamReadBool(streamId))
    if initial then
        spec.drawerProgress = spec.drawerOpen and 1 or 0
        applyDrawerPose(station)
    else
        station:raiseActive()
    end
end

-- Controls are session state. A loaded station starts dark and folded, a
-- cart's drawer shut.
function M:onWriteStream(streamId, connection)
    local spec = self[SPEC]
    streamWriteBool(streamId, spec.workLightsOn)
    if not spec.isBed then writeCraneState(spec, streamId) end
    if spec.drawer ~= nil then streamWriteBool(streamId, spec.drawerOpen) end
end

function M:onReadStream(streamId, connection)
    applyWorkLights(self, streamReadBool(streamId))
    if not self[SPEC].isBed then readCraneState(self, streamId) end
    readDrawerState(self, streamId, true)
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then return end
    local spec = self[SPEC]
    -- The drawer shares the lights' flag.
    if streamWriteBool(streamId, bit32.btest(dirtyMask, spec.workLightsDirtyFlag)) then
        streamWriteBool(streamId, spec.workLightsOn)
        if spec.drawer ~= nil then streamWriteBool(streamId, spec.drawerOpen) end
    end
    if not spec.isBed and streamWriteBool(streamId, bit32.btest(dirtyMask, spec.craneDirtyFlag)) then
        writeCraneState(spec, streamId)
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then return end
    if streamReadBool(streamId) then
        applyWorkLights(self, streamReadBool(streamId), true)
        readDrawerState(self, streamId, false)
    end
    if not self[SPEC].isBed and streamReadBool(streamId) then readCraneState(self, streamId, true) end
end

-- ==========================================================
--                    FIELD SERVICE STATION
-- ==========================================================
-- The locker is one shared storage reached from either side of the skid
-- (ADS_VehicleToolBox slots, shown with the tool case wheel at the marker on
-- the player's side); it follows the skid, including under tension belts.
-- The driver fills from a nearby pallet. On foot, the oil gun feeds the
-- matching filler using the same native fill units. The diesel tank is filled
-- at a vanilla fuel station with the station's own prompt.
-- Native spawned holders own all tethered tools. ADS supplies the aim points
-- and validates transfers before invoking the native possession methods.

ADS_FieldServiceSkid = ADS_FieldServiceSkid or {}
local M = ADS_FieldServiceSkid
-- g_currentModName is only set while the mod's files load, not in later callbacks.
local MOD_NAME = g_currentModName
local SPEC = "spec_" .. MOD_NAME .. ".adsFieldServiceSkid"
local HAND_TOOL_SPEC = "spec_" .. MOD_NAME .. ".adsHandTools"
local LOCKER_SIDES = {
    {node = "skidLockerInteractionLeft", outward = -1},
    {node = "skidLockerInteractionRight", outward = 1},
}
local FILLERS = {"skidFillMotorOil", "skidFillUtto", "skidFillHydraulic", "skidFillCoolant", "skidFillDiesel"}
local SERVICE_TANK_COUNT = 4
local MIN_TRANSFER = 0.001
local stations = {}
local gunCandidates = {stations = {}}
local driver = {}
local toolMounts = {
    {type = "ADSSKIDGUN_MOTOROIL", outlet = "skidHoseMotorOil", tank = 1},
    {type = "ADSSKIDGUN_UTTO", outlet = "skidHoseUtto", tank = 2},
    {type = "ADSSKIDGUN_HYDRAULIC", outlet = "skidHoseHydraulic", tank = 3},
    {type = "ADSSKIDGUN_COOLANT", outlet = "skidHoseCoolant", tank = 4},
    {type = "ADSSKIDGUN_DIESEL", outlet = "skidHoseDiesel", diesel = true},
    {type = "ADSAIRGUN", outlet = "skidHoseAirGun", icon = "images/icons/service/radial/airBlower.dds"},
    {type = "ADSCHARGERCABLES", outlet = "skidCablesStart", icon = "images/icons/service/jumperCables.dds"},
}
local mountsByType = {}
for index, mount in ipairs(toolMounts) do
    mountsByType[mount.type] = index
end
local holderCandidates = {}
local nextHolderScan = 0
local pendingEquip
local dieselCandidates = {vehicles = {}}

local function canUse(station, player, index, tolerance)
    local spec = station[SPEC]
    local side = spec ~= nil and spec.lockers[index]
    if not side or side.node == nil or station.isDeleted or player == nil or player.rootNode == nil
        or player:getIsInVehicle() then
        return false
    end
    local x, y, z = getWorldTranslation(player.rootNode)
    local dx, dy, dz = worldToLocal(side.node, x, y, z)
    local limits = ADS_Config.FIELD_SERVICE_SKID
    local reach = limits.LOCKER_REACH + (tolerance or 0)
    return dx * side.outward > 0 and dx * dx + dy * dy + dz * dz <= reach * reach
        and math.abs(station:getLastSpeed()) <= limits.LOCKER_MAX_SPEED_KMH
        and g_currentMission.accessHandler:canPlayerAccess(station, player)
end

function M.isStation(station)
    return station ~= nil and station[SPEC] ~= nil and not station.isDeleted and not station.isDeleting
end

-- ==========================================================
--                      LOCKER STORAGE
-- ==========================================================
-- ADS_VehicleToolBox keeps the slots, items and saving; ADS_ToolCase draws
-- the wheel. Access: the marker on the player's side of the skid, within
-- LOCKER_REACH, while the skid stands still.

local function getLockerSide(station, player, tolerance)
    if not M.isStation(station) then return nil end
    for index, side in ipairs(station[SPEC].lockers) do
        if canUse(station, player, index, tolerance) then return side end
    end
end

function M.getStorageSlotCount()
    return math.min(ADS_Config.FIELD_SERVICE_SKID.STORAGE_SLOTS, ADS_VehicleToolBox.MAX_SLOTS)
end

--- ADS_VehicleToolBox access rule: nil when allowed, otherwise a FEEDBACK code.
function M.getStorageBlock(station, player, tolerance)
    if getLockerSide(station, player, tolerance) == nil then
        return ADS_VehicleToolBox.FEEDBACK.UNAVAILABLE
    end
    return nil
end

--- Node of the storage wheel marker on the player's side.
function M.getStorageMarker(station, player)
    local side = getLockerSide(station, player)
    return side ~= nil and side.node or nil
end

--- A station whose locker the player can use, found by distance: the wheel
--- does not depend on the player's targeter hitting the skid.
function M.getNearStorage(player)
    for station in pairs(stations) do
        if getLockerSide(station, player) ~= nil then return station end
    end
end

local function canFill(station, player)
    return M.isStation(station) and player ~= nil
        and math.abs(station:getLastSpeed()) <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
        and g_currentMission.accessHandler:canPlayerAccess(station, player)
end

-- ==========================================================
--                     TETHERED TOOL HOLDERS
-- ==========================================================

function M.canUseSupply(station, player)
    return canFill(station, player) and not player:getIsInVehicle()
end

function M.getToolSupply(tool)
    local tether = tool ~= nil and tool.spec_tethered or nil
    local holder = tether ~= nil and tether.attachedHolder or nil
    local station = holder ~= nil and holder.parent or nil
    if not M.isStation(station) then return nil end
    local index = mountsByType[holder.holderType]
    if index == nil then return nil end
    local spec = station[SPEC]
    local mount = toolMounts[index]
    local tank = mount.diesel and spec.fuelFillUnitIndex or mount.tank
    return station, spec.toolOutlets[index], tank, mount.diesel
end

function M.getMaterialLiters(station)
    -- The station carries one cost balance for all four service liquids.
    -- Diesel is bought by the vanilla fuel trigger outside that balance.
    local liters = 0
    for index = 1, SERVICE_TANK_COUNT do
        liters = liters + station:getFillUnitFillLevel(index)
    end
    return liters
end

local function getDistanceToNode(player, node)
    if player == nil or player.rootNode == nil or player.rootNode == 0 or node == nil or node == 0 then return nil end
    local x, y, z = getWorldTranslation(node)
    local px, py, pz = getWorldTranslation(player.rootNode)
    return MathUtil.vector3Length(px - x, py - y, pz - z), x, y, z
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

local function getHolderAction(holder, player)
    if not M.canUseSupply(holder.parent, player) or player:getAreHandsHoldingObject() then return nil end
    local distance, x, y, z = getDistanceToNode(player, holder.holderNode)
    if distance == nil or distance > ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH then return nil end
    local tool = holder:getSpawnedHandTool()
    if tool == nil or tool.isDeleted then return nil end
    local held = player:getHeldHandTool()
    if held == nil and holder:getHandTool() == tool and player:getCanPickupHandTool(tool) then
        local spec = tool[HAND_TOOL_SPEC]
        return tool, true, distance, x, y, z, spec ~= nil and spec.connectedVehicleA or nil
    elseif held == tool and holder:getCanPickupHandTool(tool) then
        return tool, false, distance, x, y, z
    end
end

function M.transferHolderTool(station, player, index, take)
    if not M.isStation(station) or not station.isServer then return false end
    local holder = station[SPEC].toolHolders[index]
    if holder == nil then return false end
    local tool, canTake, _, _, _, _, connected = getHolderAction(holder, player)
    if tool == nil or take ~= canTake or connected ~= nil then return false end
    if take then
        local handSpec = tool[HAND_TOOL_SPEC]
        if handSpec ~= nil and player ~= g_localPlayer then
            handSpec.tetheredReturnMs = -ADS_Config.FIELD_SERVICE_SKID.HOLDER_EQUIP_TIMEOUT_MS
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

local function getHolderPoint(holder, player)
    local tool, take, distance, x, y, z, connected = getHolderAction(holder, player)
    if tool == nil then return nil end
    local activatable = holder.activatable
    local offset = getAimOffset(player, x, y, z)
    local title = string.format(take and activatable.takeText or activatable.storeText, tool.typeDesc)
    if connected ~= nil then
        local name = connected.getFullName ~= nil and connected:getFullName() or ""
        title = string.format(g_i18n:getText("ads_hint_jumper_disconnect"), name)
    end
    return {
        holder = holder, take = take, connected = connected,
        distance = distance, x = x, y = y, z = z,
        aimOffset = offset, aimed = offset <= ADS_Config.FIELD_SERVICE_SKID.HOLDER_AIM_RADIUS,
        title = title,
    }
end

function M.activateHolderPoint(player, point)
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

function M.getHolderPoints(player)
    if player == nil or player.rootNode == nil or player:getIsInVehicle() or player:getAreHandsHoldingObject() then return nil end
    local limits = ADS_Config.FIELD_SERVICE_SKID
    if g_time >= nextHolderScan then
        nextHolderScan = g_time + limits.BARREL_SCAN_MS
        holderCandidates = {}
        for station in pairs(stations) do
            if M.canUseSupply(station, player) then
                for _, holder in pairs(station[SPEC].toolHolders) do
                    local distance = getDistanceToNode(player, holder.holderNode)
                    if distance ~= nil and distance <= limits.LOCKER_REACH then
                        holderCandidates[#holderCandidates + 1] = holder
                    end
                end
            end
        end
    end
    local points, best = {}, nil
    for _, holder in ipairs(holderCandidates) do
        local point = getHolderPoint(holder, player)
        if point ~= nil then
            point.icon = toolMounts[mountsByType[holder.holderType]].icon
            if point.aimed and (best == nil or point.aimOffset < best.aimOffset) then best = point end
            points[#points + 1] = point
        end
    end
    return points, best
end

function M.canDisconnectChargerAtHolder(holder, player)
    if not M.canUseSupply(holder.parent, player) or player:getAreHandsHoldingObject()
        or player:getHeldHandTool() ~= nil then return false end
    local distance = getDistanceToNode(player, holder.holderNode)
    return distance ~= nil and distance <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_REACH
end

function M.getChargerMount(station)
    if not M.isStation(station) then return nil end
    local spec = station[SPEC]
    return spec.toolHolders[mountsByType.ADSCHARGERCABLES], spec.chargerLeads
end

-- ==========================================================
--                       SERVICE FLUIDS
-- ==========================================================

local function getServiceTank(station, fillType)
    if fillType == nil or fillType == FillType.UNKNOWN then return nil end
    for index = 1, SERVICE_TANK_COUNT do
        if station:getFillUnitSupportsFillType(index, fillType) then return index end
    end
end

local function getRoom(station, index, fillType)
    if station:getFillUnitFillLevel(index) > 0 and station:getFillUnitFillType(index) ~= fillType then
        return 0 -- FillUnit can overwrite small residues. Do not mix grades.
    end
    return station:getFillUnitFreeCapacity(index, fillType) or 0
end

local function transfer(target, index, source, sourceIndex, fillType, liters, available)
    local farmId = target:getOwnerFarmId()
    local taken = -(source:addFillUnitFillLevel(farmId, sourceIndex, -liters, fillType, ToolType.UNDEFINED, nil) or 0)
    if taken <= 0 then return 0 end
    local added = target:addFillUnitFillLevel(farmId, index, taken, fillType, ToolType.UNDEFINED, nil) or 0
    if added < taken then
        source:addFillUnitFillLevel(farmId, sourceIndex, taken - added, fillType, ToolType.UNDEFINED, nil)
    end
    if available ~= nil and added > 0 then
        ADS_ServiceMaterial.transferCost(source, target, added, available)
    end
    return added
end

-- ==========================================================
--                        DRIVER REFILL
-- ==========================================================

local function getCarrier(player)
    local vehicle = player ~= nil and player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or vehicle.getHasObjectMounted == nil then return nil end
    if vehicle.getPassengerSeatIndexByPlayer ~= nil and player.userId ~= nil
        and vehicle:getPassengerSeatIndexByPlayer(player.userId) ~= nil then
        return nil
    end
    return vehicle
end

local function canRefillFromCab(station, player, carrier)
    return carrier ~= nil and canFill(station, player)
        and math.abs(carrier:getLastSpeed()) <= ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH
        and carrier:getHasObjectMounted(station)
end

local function getBarrelTransfer(station, player, pallet, x, z)
    local spec = pallet ~= nil and pallet[ADS_OilBarrels.PALLET_SPEC] or nil
    if spec == nil or spec.independentWasteDrums or pallet.isDeleted or pallet.isDeleting
        or pallet.rootNode == nil or pallet.rootNode == 0 or pallet:getOwnerFarmId() ~= station:getOwnerFarmId()
        or not g_currentMission.accessHandler:canPlayerAccess(pallet, player) then
        return nil
    end

    local sx, _, sz = getWorldTranslation(pallet.rootNode)
    local distance = MathUtil.vector2Length(sx - x, sz - z)
    if distance > ADS_Config.FIELD_SERVICE_SKID.BARREL_REACH then return nil end
    local available = ADS_OilBarrels.getPalletLiters(pallet)
    if available < MIN_TRANSFER then return nil end
    local fillType = pallet:getFillUnitFillType(1)
    local index = getServiceTank(station, fillType)
    if index == nil then return nil end
    local liters = math.min(available, getRoom(station, index, fillType))
    if liters >= MIN_TRANSFER then return index, liters, fillType, distance, available end
end

function M.fillFromBarrel(station, player, index, pallet)
    if not M.isStation(station) or not station.isServer
        or not canRefillFromCab(station, player, getCarrier(player)) then return 0 end
    local x, _, z = getWorldTranslation(station.rootNode)
    local tank, liters, fillType, _, available = getBarrelTransfer(station, player, pallet, x, z)
    if tank == nil or tank ~= index then return 0 end
    return transfer(station, index, pallet, 1, fillType, liters, available)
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
                    station, pallet, tank, nearest = candidate, source, index, distance
                end
            end
        end
    end
    return station, pallet, tank
end

local function onDriverRefill(vehicle)
    local player = g_localPlayer
    if getCarrier(player) ~= vehicle or g_gui:getIsGuiVisible() then return end
    local station, pallet, index = scanDriver(player, vehicle)
    if station == nil then return end
    if station.isServer then
        M.fillFromBarrel(station, player, index, pallet)
    else
        ADS_FieldServiceSkidFillEvent.sendRequest(station, index, pallet)
    end
    driver.nextScan = 0
end

function M.registerDriverAction(vehicle, active)
    if (vehicle.rootVehicle ~= nil and vehicle.rootVehicle ~= vehicle) or vehicle.spec_tensionBelts == nil
        or not vehicle.spec_tensionBelts.hasTensionBelts then return end
    vehicle.adsSkidDriverActionEvents = vehicle.adsSkidDriverActionEvents or {}
    vehicle:clearActionEventsTable(vehicle.adsSkidDriverActionEvents)
    if driver.vehicle == vehicle then driver = {} end
    if not active or InputAction.ACTIVATE_OBJECT == nil then return end
    local _, eventId = vehicle:addActionEvent(vehicle.adsSkidDriverActionEvents, InputAction.ACTIVATE_OBJECT, vehicle,
        onDriverRefill, false, true, false, true, nil)
    if eventId == nil or eventId == "" then return end
    driver = {vehicle = vehicle, eventId = eventId, nextScan = 0}
    g_inputBinding:setActionEventActive(eventId, false)
    g_inputBinding:setActionEventTextVisibility(eventId, false)
    g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_HIGH)
end

function M.updateDriverAction()
    if driver.eventId == nil then return end
    if driver.vehicle.isDeleted or (g_inputBinding.events ~= nil and g_inputBinding.events[driver.eventId] == nil) then
        driver = {}
        return
    end
    local player = g_localPlayer
    local active = getCarrier(player) == driver.vehicle and not g_gui:getIsGuiVisible()
    if active and g_time >= driver.nextScan then
        driver.nextScan = g_time + ADS_Config.FIELD_SERVICE_SKID.BARREL_SCAN_MS
        driver.station, driver.pallet = scanDriver(player, driver.vehicle)
    end
    local station, pallet = driver.station, driver.pallet
    local text, details
    if active and station ~= nil and canRefillFromCab(station, player, driver.vehicle) then
        local x, _, z = getWorldTranslation(station.rootNode)
        local index, liters, fluid = getBarrelTransfer(station, player, pallet, x, z)
        if index ~= nil then
            text = g_i18n:getText("ads_ws_detail_top_up")
            details = g_fillTypeManager:getFillTypeTitleByIndex(fluid) .. " (" .. g_i18n:formatVolume(liters, 1) .. ")"
        end
    end
    if driver.text ~= text then
        g_inputBinding:setActionEventActive(driver.eventId, text ~= nil)
        g_inputBinding:setActionEventTextVisibility(driver.eventId, text ~= nil)
        if text ~= nil then g_inputBinding:setActionEventText(driver.eventId, text) end
        driver.text = text
    end
    local hud = g_currentMission.hud
    if details ~= nil and hud ~= nil and hud.contextActionDisplay ~= nil then
        hud.contextActionDisplay:setContext(InputAction.ACTIVATE_OBJECT, ContextActionDisplay.CONTEXT_ICON.ATTACH,
            details, HUD.CONTEXT_PRIORITY.MEDIUM, text)
    end
end

-- ==========================================================
--                       FUEL STATION
-- ==========================================================
-- The diesel fill unit has an exact fill root node, so a fuel station's load
-- trigger lists the skid like any vehicle tank and shows its own prompt and
-- filling flow. Vanilla only lets the driver of the tank's vehicle start it,
-- so the skid allows the driver of any stopped vehicle next to it.
-- Belted cargo is kinematic and a static trigger may not report it; a skid
-- mounted on a vehicle the trigger detects is listed together with that
-- vehicle until the vehicle leaves. Event driven: no per-frame work.

local function getFuelFillUnit(station)
    local spec = station[SPEC]
    return spec ~= nil and spec.fuelFillUnitIndex or nil, spec ~= nil and spec.fuelFillRootNode or nil
end

function M:getAllowLoadTriggerActivation(superFunc, rootVehicle)
    if superFunc(self, rootVehicle) then return true end
    local player = g_localPlayer
    local carrier = getCarrier(player)
    if carrier == nil or carrier.rootNode == nil or not canFill(self, player)
        or math.abs(carrier:getLastSpeed()) > ADS_Config.FIELD_SERVICE_SKID.LOCKER_MAX_SPEED_KMH then
        return false
    end
    local x, y, z = getWorldTranslation(self.rootNode)
    local cx, cy, cz = getWorldTranslation(carrier.rootNode)
    return MathUtil.vector3Length(x - cx, y - cy, z - cz) <= ADS_Config.FIELD_SERVICE_SKID.FUEL_STATION_REACH
end

local function getTriggerSupportsDiesel(trigger)
    local source = trigger.source
    if FillType.DIESEL == nil or source == nil or source.getSupportedFillTypes == nil
        or (trigger.fillTypes ~= nil and not trigger.fillTypes[FillType.DIESEL]) then
        return false
    end
    local fillTypes = source:getSupportedFillTypes()
    return fillTypes ~= nil and fillTypes[FillType.DIESEL] == true
end

local function addCarriedSkids(trigger, object, otherId)
    local carrier = object.rootVehicle or object
    if carrier.getHasObjectMounted == nil or not getTriggerSupportsDiesel(trigger) then return end
    for station in pairs(stations) do
        local index, node = getFuelFillUnit(station)
        if node ~= nil and station ~= object and M.isStation(station) and carrier:getHasObjectMounted(station) then
            trigger.adsSkidEntries = trigger.adsSkidEntries or {}
            local entry = trigger.adsSkidEntries[node]
            if entry == nil then
                entry = {station = station, sources = {}}
                trigger.adsSkidEntries[node] = entry
                if trigger.fillableObjects[node] == nil then
                    trigger.fillableObjects[node] = {object = station, fillUnitIndex = index}
                    station:addDeleteListener(trigger)
                    entry.added = true
                end
            end
            entry.sources[otherId] = true
        end
    end
end

local function removeCarriedSkids(trigger, otherId)
    for node, entry in pairs(trigger.adsSkidEntries or {}) do
        entry.sources[otherId] = nil
        if next(entry.sources) == nil then
            trigger.adsSkidEntries[node] = nil
            local station = entry.station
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

local function onLoadTriggerCallback(trigger, _, otherId, onEnter, onLeave)
    if trigger.fillableObjects == nil or (onEnter and next(stations) == nil) then return end
    if onEnter then
        local object = entityExists(otherId) and g_currentMission:getNodeObject(otherId) or nil
        if object == nil or object[SPEC] ~= nil or object.getRootVehicle == nil
            or not CollisionFlag.getHasGroupFlagSet(otherId, CollisionFlag.FILLABLE) then
            return
        end
        addCarriedSkids(trigger, object, otherId)
    elseif onLeave and trigger.adsSkidEntries ~= nil then
        removeCarriedSkids(trigger, otherId)
    else
        return
    end
    if not trigger.automaticFilling and trigger.activatable ~= nil then
        if next(trigger.fillableObjects) ~= nil then
            g_currentMission.activatableObjectsSystem:addActivatable(trigger.activatable)
        else
            g_currentMission.activatableObjectsSystem:removeActivatable(trigger.activatable)
        end
    end
end

if LoadTrigger ~= nil and LoadTrigger.loadTriggerCallback ~= nil and not M.loadTriggerHooked then
    LoadTrigger.loadTriggerCallback = Utils.appendedFunction(LoadTrigger.loadTriggerCallback, onLoadTriggerCallback)
    M.loadTriggerHooked = true
end

-- ==========================================================
--                         OIL GUN
-- ==========================================================

local function getGunPosition(station, index, player)
    if not canFill(station, player) or player:getIsInVehicle() then return nil end
    local node = station[SPEC].fillers[index]
    if node == nil or node == 0 or player.rootNode == nil or player.rootNode == 0 then return nil end
    local x, y, z = getWorldTranslation(node)
    local px, py, pz = getWorldTranslation(player.rootNode)
    local distance = MathUtil.vector3Length(px - x, py - y, pz - z)
    if distance <= ADS_Config.FIELD_SERVICE_SKID.FILL_REACH then return x, y, z, distance end
end

function M.getGunPoint(gun, aimOnly)
    if not ADS_OilBarrels.isGun(gun) or M.getToolSupply(gun) ~= nil then return nil end
    local player = gun:getCarryingPlayer()
    if player == nil or player.targeter == nil or player:getIsInVehicle() then return nil end
    local trolley = ADS_OilBarrels.getGunTrolley(gun)
    local fillType, liters, fluid = ADS_OilBarrels.getTrolleyFluid(trolley)
    if fluid == nil or liters < MIN_TRANSFER then return nil end
    local ox, oy, oz, dx, dy, dz = player.targeter:getLastLookRay()
    if ox == nil or dx == nil then return nil end

    local cache = gunCandidates
    local limits = ADS_Config.FIELD_SERVICE_SKID
    if cache.gun ~= gun or cache.fillType ~= fillType or g_time >= (cache.nextScan or 0) then
        cache.gun, cache.fillType, cache.nextScan = gun, fillType, g_time + limits.BARREL_SCAN_MS
        cache.stations = {}
        for station in pairs(stations) do
            if M.isStation(station) then
                local index = getServiceTank(station, fillType)
                if index ~= nil and getGunPosition(station, index, player) ~= nil then
                    cache.stations[station] = index
                end
            end
        end
    end
    local best, bestScore
    for station, index in pairs(cache.stations) do
        local x, y, z, distance = getGunPosition(station, index, player)
        if x ~= nil then
            local vx, vy, vz = x - ox, y - oy, z - oz
            local along = vx * dx + vy * dy + vz * dz
            local offset = MathUtil.vector3Length(vx - along * dx, vy - along * dy, vz - along * dz)
            local aimed = along >= 0 and offset <= limits.FILL_AIM_RADIUS
            local score = aimed and offset or (limits.FILL_REACH + distance)
            if (aimed or not aimOnly) and (bestScore == nil or score < bestScore) then
                best, bestScore = {station = station, x = x, y = y, z = z, distance = distance, aimed = aimed,
                    fillType = fillType}, score
            end
        end
    end
    return best
end

function M.getDieselTank(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting or M.isStation(vehicle)
        or vehicle.getConsumerFillUnitIndex == nil then return nil end
    local index = vehicle:getConsumerFillUnitIndex(FillType.DIESEL)
    if index == nil then return nil end
    local node = vehicle:getFillUnitExactFillRootNode(index)
    if node ~= nil and node ~= 0 then return index, node end
end

function M.getDieselPoint(gun, aimOnly)
    local _, _, tank, diesel = M.getToolSupply(gun)
    if not diesel or tank == nil then return nil end
    local player = gun:getCarryingPlayer()
    if player == nil or player.targeter == nil or player:getIsInVehicle() then return nil end
    local limits = ADS_Config.FIELD_SERVICE_SKID
    local cache = dieselCandidates
    if cache.gun ~= gun or g_time >= (cache.nextScan or 0) then
        cache.gun, cache.nextScan = gun, g_time + limits.BARREL_SCAN_MS
        cache.vehicles = {}
        for _, vehicle in pairs(g_currentMission.vehicleSystem.vehicles) do
            local _, node = M.getDieselTank(vehicle)
            local distance = getDistanceToNode(player, node)
            if distance ~= nil and distance <= limits.DIESEL_FILL_REACH
                and g_currentMission.accessHandler:canPlayerAccess(vehicle, player) then
                cache.vehicles[vehicle] = node
            end
        end
    end
    local best, bestScore
    for vehicle, node in pairs(cache.vehicles) do
        if not vehicle.isDeleted and not vehicle.isDeleting then
            local distance, x, y, z = getDistanceToNode(player, node)
            if distance ~= nil and distance <= limits.DIESEL_FILL_REACH then
                local offset = getAimOffset(player, x, y, z)
                local aimed = offset <= limits.DIESEL_FILL_AIM_RADIUS
                local score = aimed and offset or limits.DIESEL_FILL_REACH + distance
                if (aimed or not aimOnly) and (bestScore == nil or score < bestScore) then
                    best, bestScore = {vehicle = vehicle, x = x, y = y, z = z, distance = distance,
                        aimed = aimed, fillType = FillType.DIESEL}, score
                end
            end
        end
    end
    return best
end

function M.getDieselFillInfo(vehicle, player)
    local feedback = ADS_OilBarrels.GUN_FEEDBACK
    local index, node = M.getDieselTank(vehicle)
    local distance = getDistanceToNode(player, node)
    if distance == nil or distance > ADS_Config.FIELD_SERVICE_SKID.DIESEL_FILL_REACH or player:getIsInVehicle() then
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
    if vehicle:getIsMotorStarted() then return nil, feedback.ENGINE_RUNNING end
    if vehicle:getFillUnitFreeCapacity(index, FillType.DIESEL) < MIN_TRANSFER then
        return nil, feedback.ALREADY_MAX
    end
    return index
end

function M.pourDiesel(station, tank, vehicle, targetTank, liters)
    return transfer(vehicle, targetTank, station, tank, FillType.DIESEL, liters)
end

function M.getGunFillInfo(station, player, trolley, fillType)
    if M.isStation(trolley) then return nil, ADS_OilBarrels.GUN_FEEDBACK.NOT_APPLICABLE end
    local index = M.isStation(station) and getServiceTank(station, fillType) or nil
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

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(HandToolHolders, specializations)
        and SpecializationUtil.hasSpecialization(AnimatedVehicle, specializations)
        and SpecializationUtil.hasSpecialization(FillUnit, specializations)
end

function M.initSpecialization()
    local key = "vehicles.vehicle(?)." .. MOD_NAME .. ".adsFieldServiceSkid"
    ADS_VehicleToolBox.registerSavegameSchema(Vehicle.xmlSchemaSavegame, key)
end

function M:onHandToolHolderFinished(superFunc, holder, args)
    local xmlIndex = tonumber(args.key:match("%((%d+)%)$"))
    if xmlIndex == nil then return superFunc(self, holder, args) end
    local spec = self[SPEC]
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

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "onHandToolHolderFinished", M.onHandToolHolderFinished)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBePickedUp", ADS_MobileCharger.getCanBePickedUp)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAllowLoadTriggerActivation",
        M.getAllowLoadTriggerActivation)
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onUpdate", "onDelete", "saveToXMLFile"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad()
    local spec = self[SPEC]
    spec.lockers = {}
    for index, definition in ipairs(LOCKER_SIDES) do
        spec.lockers[index] = {
            node = I3DUtil.indexToObject(self.components, definition.node, self.i3dMappings),
            outward = definition.outward,
        }
    end
    spec.toolHolders, spec.toolOutlets = {}, {}
    for index, mount in ipairs(toolMounts) do
        spec.toolOutlets[index] = I3DUtil.indexToObject(self.components, mount.outlet, self.i3dMappings)
    end
    local cablesStart = spec.toolOutlets[mountsByType.ADSCHARGERCABLES]
    spec.chargerLeads = {outlets = {pos = cablesStart, neg = cablesStart}}
    if self.isClient and ADS_Audio ~= nil then
        self.adsAudioToolKind = "tool.pushCart.airCompressor"
        ADS_Audio.loadToolSamples(self)
    end
    spec.fillers = {}
    for index, mapping in ipairs(FILLERS) do
        spec.fillers[index] = I3DUtil.indexToObject(self.components, mapping, self.i3dMappings)
    end
    if FillType.DIESEL ~= nil then
        for index = SERVICE_TANK_COUNT + 1, #self:getFillUnits() do
            local node = self:getFillUnitExactFillRootNode(index)
            if node ~= nil and self:getFillUnitSupportsFillType(index, FillType.DIESEL) then
                spec.fuelFillUnitIndex, spec.fuelFillRootNode = index, node
                break
            end
        end
    end
end

function M:onPostLoad(savegame)
    if savegame ~= nil and self.isServer and not savegame.resetVehicles then
        local key = savegame.key .. "." .. MOD_NAME .. ".adsFieldServiceSkid"
        ADS_VehicleToolBox.loadState(self, savegame.xmlFile, key)
    end
end

function M:onRegistered()
    local spec = self[SPEC]
    spec.pendingToolHolders, spec.nextToolHolderIndex = nil, nil
    for _, holder in ipairs(self.spec_handToolHolders.handToolHolders) do
        local index = mountsByType[holder.holderType]
        if index ~= nil then
            spec.toolHolders[index] = holder
            -- The holder still owns and synchronizes the tool. Its native
            -- object action shares R with straps, so the ADS point owns input.
            holder.activatable.getIsActivatable = function() return false end
        end
    end
    stations[self] = true
    gunCandidates.nextScan, nextHolderScan = 0, 0
end

function M:onUpdate()
    if self.isClient then ADS_MobileCharger.updateStationCables(self) end
end

function M:onDelete()
    stations[self] = nil
    gunCandidates.stations[self] = nil
    holderCandidates, nextHolderScan = {}, 0
    ADS_MobileCharger.removeCables(self, self[SPEC].chargerLeads)
    if self.isClient and ADS_Audio ~= nil then ADS_Audio.releaseToolSamples(self) end
    -- Stored items are put beside the skid (sold, reset or removed).
    if ADS_VehicleToolBox ~= nil then ADS_VehicleToolBox.onVehicleDelete(self) end
end

function M:saveToXMLFile(xml, key)
    ADS_VehicleToolBox.saveState(self, xml, key)
end

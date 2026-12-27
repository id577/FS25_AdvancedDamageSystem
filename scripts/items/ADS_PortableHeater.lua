-- Portable M-series heaters share switch, temperature and replication state
-- with ADS_WallHeater. The server checks mains power and parks their heat
-- source at the air outlet only while the unit is stationary. Moving a unit
-- invalidates that source. A settled unit can then heat its new bay.
if ADS_WallHeater == nil then source(g_currentModDirectory .. "scripts/items/ADS_WallHeater.lua") end

ADS_PortableHeater = ADS_PortableHeater or {}
local M = ADS_PortableHeater

local SAVE_KEY = "." .. g_currentModName .. ".adsPortableHeater"
local SPEC = "spec_" .. g_currentModName .. ".adsPortableHeater"
local XML_KEY = "vehicle.roomHeater"
local active, heldNodes = {}, {}
local elapsedMs = 0

-- ==========================================================
--                     SUPPLY AND MOVEMENT
-- ==========================================================

local function collectHeldNodes(mission)
    for node in pairs(heldNodes) do heldNodes[node] = nil end
    local players = mission.playerSystem
    if players == nil then return end
    -- One player pass for all heaters in the periodic check. The hands state
    -- exists on the server as soon as the pickup is accepted, before the joint.
    for i = 1, players:getPlayerCount() do
        local player = players:getPlayerByIndex(i)
        local hands = player and player.hands and player.hands.spec_hands
        local node = hands and hands.heldItemNode
        if node ~= nil then heldNodes[node] = true end
    end
end

local function isInMotion(vehicle)
    return heldNodes[vehicle.rootNode] == true or vehicle.dynamicMountObject ~= nil or vehicle.tensionMountObject ~= nil
        or (vehicle.getDynamicMountObject ~= nil and vehicle:getDynamicMountObject() ~= nil)
        or (vehicle.getIsControlled ~= nil and vehicle:getIsControlled())
        or math.abs(vehicle:getLastSpeed()) > ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD
end

local function checkSupply(vehicle, spec, cfg, canSettle, force)
    local heater = vehicle.adsWallHeater
    local x, y, z = getWorldTranslation(heater.outlet or vehicle.rootNode)
    local displaced = spec.x ~= nil
        and (x - spec.x)^2 + (y - spec.y)^2 + (z - spec.z)^2 > cfg.PORTABLE_MOVE_M^2
    if spec.x == nil then spec.x, spec.y, spec.z = x, y, z end

    if displaced or isInMotion(vehicle) then
        spec.x, spec.y, spec.z = x, y, z
        if not spec.moving then
            spec.moving, spec.supplied = true, false
            ADS_WallHeater.setSupply(vehicle, false, true)
        end
        return
    end
    if spec.moving and not canSettle then return end
    local settled = spec.moving
    spec.moving = false
    local supplied = heater.enabled and ADS_MainsCord.getIsPowered(vehicle)
    if force or settled or spec.supplied ~= supplied then
        spec.supplied = supplied
        ADS_WallHeater.setSupply(vehicle, supplied, false)
    end
end

local function needsUpdate(vehicle)
    local heater = vehicle.adsWallHeater
    return not vehicle.isDeleting and not vehicle.isDeleted and not vehicle.markedForDeletion
        and (heater.enabled or heater.savedBays ~= nil)
end

--- The switch changes on the server. Keep the last anchor even while off so
--- a move with the switch off also invalidates the old source on reactivation.
function M.refresh(vehicle)
    local spec = vehicle[SPEC]
    if not vehicle.isServer or spec == nil or not ADS_WallHeater.instances[vehicle] then return end
    active[vehicle] = needsUpdate(vehicle) and spec or nil
    local mission = g_currentMission
    if mission == nil or not mission.isMissionStarted then return end
    collectHeldNodes(mission)
    checkSupply(vehicle, spec, ADS_Config.ROOM_PROBE.HEAT, false, true)
    -- A new plug can change the supply without changing the heater's state.
    ADS_WallHeater.syncElectricLoad(vehicle)
end

function M.update(dt)
    local mission = g_currentMission
    if next(active) == nil or mission == nil or not mission.isMissionStarted then
        elapsedMs = 0
        return
    end
    elapsedMs = elapsedMs + dt
    local cfg = ADS_Config.ROOM_PROBE.HEAT
    if elapsedMs < cfg.PORTABLE_UPDATE_MS then return end
    elapsedMs = elapsedMs % cfg.PORTABLE_UPDATE_MS

    collectHeldNodes(mission)
    for vehicle, spec in pairs(active) do
        if needsUpdate(vehicle) then
            checkSupply(vehicle, spec, cfg, true, false)
        else
            active[vehicle] = nil
        end
    end
end

-- ==========================================================
--                     VEHICLE LIFECYCLE
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(ADS_MainsCord, specializations)
end

function M.initSpecialization()
    ADS_WallHeater.registerHeaterXML(Vehicle.xmlSchema, XML_KEY)
    ADS_WallHeater.registerSavegameXMLPaths(Vehicle.xmlSchemaSavegame, "vehicles.vehicle(?)" .. SAVE_KEY)
end

function M.registerEventListeners(vehicleType)
    for _, event in ipairs({"onLoad", "onPostLoad", "onRegistered", "onDelete", "saveToXMLFile",
            "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"}) do
        SpecializationUtil.registerEventListener(vehicleType, event, M)
    end
end

function M:onLoad()
    ADS_WallHeater.init(self, XML_KEY, true)
end

function M:onPostLoad(savegame)
    if self.isServer and savegame ~= nil then
        ADS_WallHeater.loadFromXMLFile(self, savegame.xmlFile, savegame.key .. SAVE_KEY, savegame.resetVehicles)
    end
end

function M:onRegistered()
    if self.propertyState == VehiclePropertyState.SHOP_CONFIG or self.adsWallHeater.power <= 0 then return end
    ADS_WallHeater.activate(self)
    if self.isServer and needsUpdate(self) then active[self] = self[SPEC] end
end

function M:saveToXMLFile(xmlFile, key)
    ADS_WallHeater.saveToXMLFile(self, xmlFile, key)
end

function M:onDelete()
    active[self] = nil
    ADS_WallHeater.onDelete(self)
end

function M:onWriteStream(streamId, connection)
    if not connection:getIsServer() then ADS_WallHeater.onWriteStream(self, streamId) end
end

function M:onReadStream(streamId, connection)
    if connection:getIsServer() then ADS_WallHeater.onReadStream(self, streamId) end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    ADS_WallHeater.onWriteUpdateStream(self, streamId, connection, dirtyMask)
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    ADS_WallHeater.onReadUpdateStream(self, streamId, timestamp, connection)
end

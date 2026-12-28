-- Server-owned heating for wall and portable appliances and optional console sources.
-- Group equal thermostat settings in each bay. The solver handles at most
-- six cutoffs per room regardless of the number of plugged-in appliances.
-- Sites stay active independently of the diagnostic panel.
-- One shared scan per building, one thermal node per accepted bay. A coarse
-- spatial index rejects distant vehicles before resolving engine geometry.
-- Loose batteries use the same measured bays without creating a site.
-- Fixed thermometers resolve their air source when this layout changes.
-- A room still cooling after its last appliance moved has no owner to
-- save it. Only these residual temperatures go in the mission save file.
-- Thermometers near those anchors wait for a measured bay during loading.
-- On load, parked vehicles near saved bays keep their original clock until
-- a scan confirms the engine's room. Never infer indoor air from distance.
-- Heaters joining the same building share a bounded restoration queue.
-- Keep seeded scans and apply only the first saved reading for each bay.
-- Rejected appliances can still draw power outside the room simulation.
-- A source entering the room solver closes its constant electrical load.
-- Keep rooms assigned to armed timers between daily heating periods.
-- Changes to outdoor heat loss also apply to residual rooms without a heater.
-- Unknown animation checks share the building scanner's round-robin budget.
ADS_RoomHeating = ADS_RoomHeating or {}
local M = ADS_RoomHeating
local scanner = ADS_RoomProbe
local sites, sources, cells = {}, {}, {}
local residual = {}
local tracked = setmetatable({}, {__mode = "k"})
local lastId, revision, cursor = 0, 0, 0
M.active, M.thermometerRevision = false, 0
M.ROOM_LIMIT = "Room limit reached"

-- ==========================================================
--                    SITE AND SOURCE LIFETIME
-- ==========================================================

local function markThermometerLayout()
    M.thermometerRevision = M.thermometerRevision + 1
end

local function rebuildIndex()
    local span = ADS_Config.ROOM_PROBE.MAX_DISTANCE
    cells, revision = {}, revision + 1
    M.revision = revision
    markThermometerLayout()
    for _, site in ipairs(sites) do
        for _, bay in ipairs(site.cache) do
            if bay.zone and bay.ceiling and bay.jobs then
                -- A conservative square around the rotated footprint, padded
                -- for the distance from the vehicle pivot to the engine.
                local x = bay.ox + (bay.w*bay.ux + bay.h*bay.vx)/2
                local z = bay.oz + (bay.w*bay.uz + bay.h*bay.vz)/2
                local radius = math.sqrt(bay.w^2 + bay.h^2)/2 + ADS_Config.ROOM_PROBE.OUTSIDE_MARGIN
                for i = math.floor((x-radius)/span), math.floor((x+radius)/span) do
                    local column = cells[i] or {}
                    cells[i] = column
                    for j = math.floor((z-radius)/span), math.floor((z+radius)/span) do
                        local bucket = column[j] or {}
                        column[j] = bucket
                        if bucket[#bucket] ~= site then bucket[#bucket + 1] = site end
                    end
                end
            end
        end
    end
end

local function getBucket(x, z)
    local span = ADS_Config.ROOM_PROBE.MAX_DISTANCE
    local column = cells[math.floor(x/span)]
    return column and column[math.floor(z/span)]
end

local function getIndexedBay(bucket, x, y, z)
    for _, site in ipairs(bucket) do
        local bay = scanner.getBay(site, x, y, z)
        if bay then return bay end
    end
end

function M.getStorageTemperature(x, y, z)
    local bucket = getBucket(x, z)
    local bay = bucket and getIndexedBay(bucket, x, y, z)
    return bay and bay.zone and bay.zone.temperature
end

local function mayContainSavedBay(records, x, y, z)
    if not records then return false end
    for _, record in ipairs(records) do
        if scanner.mayContainPendingBay(record, x, y, z, true) then return true end
    end
    return false
end

function M.findThermometerZone(x, y, z)
    local pending = false
    for _, site in ipairs(sites) do
        if not site.invalid then
            local bay = scanner.getBay(site, x, y, z)
            if bay then return bay.zone, site, false end
            if not pending and (site.status == "scanning" or site.status == "moving" or (site.savedBays and site.jobs)) then
                pending = scanner.mayContainPendingBay(site, x, y, z)
                    or (not site.area and mayContainSavedBay(site.savedBays, x, y, z))
            end
        end
    end
    if not pending then
        -- Only one residual site is created per frame. An unprocessed
        -- anchor can hold the reading until its scan can classify it.
        for _, records in ipairs(residual) do
            if mayContainSavedBay(records, x, y, z) then return nil, nil, true end
        end
    end
    return nil, nil, pending
end

local function addStage(zone, source, at)
    local state = source.owner and source.owner.adsWallHeater
    local target = state and state.target or ADS_Config.ROOM_PROBE.HEAT.TARGET_C
    zone.stages = zone.stages or {}
    local stages = zone.stages
    local i = 1
    while stages[i] and stages[i].target > target do i = i + 1 end
    if not stages[i] or stages[i].target ~= target then
        local running = not state or not state.satisfied
        if source.stage and source.stage.target == target then running = source.stage.on end
        table.insert(stages, i, {target = target, power = 0, output = 0,
            on = ADS_WallHeater.callsForHeat(zone.temperature, target, running)})
    end
    if source.owner and not source.stage and ADS_Electricity then
        ADS_Electricity.setLoad(source.owner, 0, nil, at)
    end
    source.stage = stages[i]
    source.meterHours, source.meterPower = 0, source.power
    source.stage.power = source.stage.power + source.power
end

local function totalPower(site, at)
    local heat = site.heat
    heat.layoutChanged, heat.carrier = true, nil
    heat.power, heat.output, heat.dirty, heat.forecastDirty = 0, 0, true, true
    for _, zone in ipairs(heat.zones) do zone.power, zone.output, zone.stages = 0, 0, nil end
    for _, source in ipairs(heat.sources) do
        heat.carrier = heat.carrier or source.owner
        heat.power = heat.power + source.power
        if source.zone then source.zone.power = source.zone.power + source.power end
    end
    for _, source in ipairs(heat.sources) do
        if source.owner and source.owner.adsWallHeater.portable and source.stage and ADS_MainsCord then
            local outlet = ADS_MainsCord.getOutlet(source.owner)
            if outlet and outlet.adsPowerOutlet and outlet.adsPowerOutlet.generator then
                local elapsed = (source.stage.runHours or 0) - source.meterHours
                if elapsed > 0 then source.unreadKWh = (source.unreadKWh or 0) + elapsed * source.meterPower end
            end
        end
        if heat.carrier and source.zone and source.power > 0 then
            addStage(source.zone, source, at)
        else
            source.stage, source.meterHours = nil, 0
        end
    end
end

function M.findSite(x, y, z, outletY)
    for _, site in ipairs(sites) do
        local bay = scanner.getBay(site, x, outletY or y + 0.5, z)
        if bay then return site, bay end
    end
end

-- XML coordinates can differ slightly after a float round trip. Until
-- the walls are known, only coalesce centres within one centimetre.
local function hasSavedAnchor(records, record)
    for _, other in ipairs(records) do
        if math.abs(other.x - record.x) <= 0.01 and math.abs(other.y - record.y) <= 0.01
                and math.abs(other.z - record.z) <= 0.01 then return true end
    end
    return false
end

-- A second heater can join a measured hall while an isolated wing is
-- still being scanned. Resolve known rooms even if the queue is full.
-- Live zones and pending anchors share the same savegame slot limit.
local function restore(site, incoming)
    if not site.savedBays and not incoming then return end
    local remaining = ADS_Config.ROOM_PROBE.MAX_ROOMS - #site.heat.zones
    local pending = {}
    local function collect(records)
        if not records then return end
        for _, record in ipairs(records) do
            local bay = site.jobs and scanner.getBay(site, record.x, record.y + 0.5, record.z)
            local zone = bay and bay.zone
            if zone then
                if zone.loadedAir == nil then
                    zone.temperature = record.temperature
                    zone.loadedAir, zone.loadedAt = record.temperature, scanner.gameTimeMs()
                end
            elseif #pending < remaining and not hasSavedAnchor(pending, record) then
                pending[#pending + 1] = record
            end
        end
    end
    collect(site.savedBays)
    collect(incoming)
    site.savedBays = #pending > 0 and pending or nil
end

function M.onScanned(site)
    restore(site)
    for _, source in ipairs(site.heat.sources) do
        local bay = scanner.getBay(site, source.x, source.outletY or source.y + 0.5, source.z)
        source.zone = bay and bay.zone
    end
    totalPower(site)
    rebuildIndex()
    if site.waiters and site.jobs then ADS_WallHeater.resume(site) end
end

local function finite(n)
    return type(n) == "number" and n == n and math.abs(n) < math.huge
end

function M.install(x, y, z, power, owner, outletY)
    if not g_server or not g_currentMission then return nil, "Server only" end
    if not finite(x) or not finite(y) or not finite(z) or not finite(power) or power <= 0 or power > 1000 then
        return nil, "Invalid position or power"
    end
    local site, bay = M.findSite(x, y, z, outletY)
    if not site then
        local heat = {live = true, sources = {}, power = 0, output = 0, speed = 1, elapsed = 0,
            seconds = 0, outside = ADS_Thermal.getEnvironmentTemperature(), zones = {}, dirty = true}
        local pending = scanner.createSite(x, y, z, heat)
        for _, other in ipairs(sites) do
            -- Unmarked shells acquire their owner from the first physics
            -- queries. Do not start overlapping scans before that fit exists.
            if not pending.area and not other.area
                    and math.abs(other.y - y) < 4
                    and math.abs(other.x - x) <= 2 * ADS_Config.ROOM_PROBE.MAX_DISTANCE
                    and math.abs(other.z - z) <= 2 * ADS_Config.ROOM_PROBE.MAX_DISTANCE then
                if other.status == "scanning" or other.status == "moving" then
                    return nil, "Nearby building scan in progress", other
                end
                if not other.ceiling and math.abs(other.x - x) < 1 and math.abs(other.z - z) < 1 then
                    return nil, "Close the gate and wait for the room scan", other
                end
            end
            if pending.building and pending.building == other.building
                    and math.abs(other.y - y) < 4 then
                if other.status == "scanning" or other.status == "moving" then return nil, "Building scan in progress", other end
                local added, atLimit = scanner.addBay(other, x, y, z)
                if not added then return nil, atLimit and M.ROOM_LIMIT or "Cannot add another bay here" end
                site = other
                markThermometerLayout()
                break
            end
        end
        if not site then
            site = pending
            sites[#sites + 1] = site
            M.active = true
            markThermometerLayout()
        end
    end
    scanner.flushHeat(site)
    lastId = lastId + 1
    local source = {id = lastId, site = site, zone = bay and bay.zone, power = power, x = x, y = y, z = z,
        outletY = outletY, owner = owner}
    if owner then
        local state = owner.adsWallHeater
        state.source = source
        source.power = ADS_WallHeater.getHeatingPower(state)
        if state.savedBays then
            restore(site, state.savedBays)
            state.savedBays = nil
        end
    end
    sources[lastId] = source
    table.insert(site.heat.sources, source)
    totalPower(site)
    scanner.refreshOverlay(site)
    return lastId
end

function M.getHeater(id)
    return sources[id]
end

function M.setPower(id, power, owner, at)
    local source = sources[id]
    if not g_server or not source or source.owner ~= owner or not finite(power) or power < 0 or power > 1000 then return false end
    if owner and source.power == power and (power == 0 or
            (source.stage and source.stage.target == owner.adsWallHeater.target)) then return true end
    scanner.flushHeat(source.site, at)
    source.power = power
    totalPower(source.site, at)
    return true
end

function M.remove(id, owner)
    local source = sources[id]
    if not g_server or not source or source.owner ~= owner then return false end
    local site = source.site
    scanner.flushHeat(site)
    for i, item in ipairs(site.heat.sources) do
        if item == source then table.remove(site.heat.sources, i) break end
    end
    sources[id] = nil
    if owner then owner.adsWallHeater.source = nil end
    if owner and #site.heat.sources == 0 then site.residual = true end
    totalPower(site)
    scanner.refreshOverlay(site)
    return true
end

function M.list()
    if not next(sources) then print("ADS room: no installed heaters.") end
    for _, site in ipairs(sites) do
        for _, source in ipairs(site.heat.sources) do
            print(string.format("ADS room: heater %d | %g kW | (%.2f, %.2f, %.2f) | %s | room=%s | air=%s C",
                source.id, source.power, source.x, source.y, source.z, site.status,
                source.zone and source.zone.id or "-", source.zone and string.format("%.1f", source.zone.temperature) or "-"))
        end
    end
end

-- ==========================================================
--                      ENGINE POSITION
-- ==========================================================

local function setZone(vehicle, spec, zone, restoring)
    if spec.heatedRoom == zone then return end
    local missing = restoring and spec.initialThermalReadings
    if restoring and zone and zone.loadedAt and spec.parkedThermalMs <= zone.loadedAt then
        -- Catch up in the saved air, including an immediate sleep. Ordinary
        -- entries must still settle against the previous surroundings.
        spec.heatedRoom = zone
        spec.parkedAir = ADS_Thermal.getLabOverride(vehicle, "ambient") or zone.loadedAir
    end
    -- Settle a pending parked interval against its previous surroundings.
    if spec.adsUpdateSchedule and spec.adsUpdateSchedule.slow then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle, true)
    else
        ADS_Thermal.flushParked(vehicle, zone ~= nil)
    end
    spec.heatedRoom = zone
    -- The next interval, including an immediate sleep, starts in the new air.
    if missing then spec.initialThermalReadings = missing end
    ADS_Thermal.resetParkedClock(vehicle)
end

function M.detach(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec then spec.pendingRoomLoad = nil end
    if spec and spec.heatedRoom then
        if vehicle.isDeleted or vehicle.isDeleting then
            spec.heatedRoom = nil
        else
            setZone(vehicle, spec, nil)
        end
    end
    tracked[vehicle] = nil
end

-- Saved centres are only a broad phase. A porch, a different bay in the
-- same building, or an outdoor vehicle must never inherit the nearest value.
local function nearSavedBay(records, x, z)
    if not records then return false end
    local radius = ADS_Config.ROOM_PROBE.MAX_DISTANCE + ADS_Config.ROOM_PROBE.OUTSIDE_MARGIN
    for _, record in ipairs(records) do
        if math.abs(record.x - x) <= radius and math.abs(record.z - z) <= radius then return true end
    end
    return false
end

local function isRestoring(site)
    return site and site.savedBays and not site.invalid and (site.status == "scanning" or site.status == "moving")
end

local function pendingSite(x, z, ex, ey, ez)
    for _, site in ipairs(sites) do
        if isRestoring(site) and nearSavedBay(site.savedBays, x, z)
                and (not ex or not site.area or scanner.mayContainPendingBay(site, ex, ey, ez)) then return site end
    end
    -- One appliance and one residual site are installed per frame.
    if ADS_WallHeater and ADS_WallHeater.restoring then
        for _, records in pairs(ADS_WallHeater.restoring) do
            if nearSavedBay(records, x, z) then return true end
        end
    end
    for _, records in ipairs(residual) do
        if nearSavedBay(records, x, z) then return true end
    end
end

-- A full-width opening can remove a whole side during a refit. Keep the
-- last thermal mass for recovery but never expose its stale footprint.
function M.onScanFailed(site)
    if #site.animations == 0 then
        site.invalid = true
        for _, source in ipairs(site.heat.sources) do
            print(string.format("ADS room: no bounded room found for heater %d.", source.id))
        end
        return
    end
    M.onScanned(site)
    if site.waiters then
        for owner in pairs(site.waiters) do ADS_WallHeater.useOutdoorAir(owner) end
    end
    for vehicle, record in pairs(tracked) do
        if record.site == site then M.detach(vehicle) end
    end
end

-- Called in the distributed ADS server pass. Re-read the engine transform
-- even at zero speed (teleport, tow or articulation), but retain the bay
-- membership until that point moves or a building finishes a new scan.
function M.updateVehicle(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec or not vehicle.isServer then return end
    local root = vehicle.rootNode
    if vehicle.isDeleted or vehicle.isDeleting or not vehicle.spec_motorized
            or not root or root == 0 or not entityExists(root)
            or (VehiclePropertyState and VehiclePropertyState.SHOP_CONFIG and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG)
            or vehicle.propertyState == "SHOP_CONFIG" then
        M.detach(vehicle)
        return
    end
    local pending = spec.pendingRoomLoad
    local restoring = (pending or not spec.adsUpdateSchedule) and not spec.heatedRoom
        and spec.parkedThermalMs and ADS_Thermal.isParked(vehicle)
    if not restoring and (not M.active or not next(cells)) then
        M.detach(vehicle)
        return
    end
    local x, _, z = getWorldTranslation(root)
    local bucket = getBucket(x, z)
    local candidate = restoring and (pending or pendingSite(x, z))
    local offset = (bucket or candidate) and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        and ADS_ServicePoints.getEngineOffset(vehicle)
    if not offset or (offset.node and (offset.node == 0 or not entityExists(offset.node))) then
        M.detach(vehicle)
        return
    end
    local ex, ey, ez = ADS_ServicePoints.getOffsetPosition(vehicle, offset)
    if pending and ((ex-pending.x)^2 + (ey-pending.y)^2 + (ez-pending.z)^2 > ADS_Config.ROOM_PROBE.RESTORE_MOVE_M^2
            or g_time >= pending.deadline) then
        restoring, candidate = false, nil
    end
    local record = tracked[vehicle]
    if not pending and record and record.revision == revision and record.x == ex and record.y == ey and record.z == ez then return end
    local bay = bucket and getIndexedBay(bucket, ex, ey, ez)
    if not bay and candidate then
        local site = pending and pending.site
        if not isRestoring(site) then site = pendingSite(x, z, ex, ey, ez) end
        if site then
            pending = pending or {x = ex, y = ey, z = ez, deadline = g_time + ADS_Config.ROOM_PROBE.RESTORE_TIMEOUT_MS}
            if site ~= true then
                site.restorePriority = true
                pending.site = site
            end
            spec.pendingRoomLoad = pending
            return
        end
    end
    spec.pendingRoomLoad = nil
    if not bucket then return end
    if not record then record = {} tracked[vehicle] = record end
    record.revision, record.x, record.y, record.z = revision, ex, ey, ez
    record.site = bay and (bay.probe or bay)
    setZone(vehicle, spec, bay and bay.zone, restoring)
end

-- ==========================================================
--                ROOMS WITHOUT AN APPLIANCE
-- ==========================================================

local function roomFile()
    local info = g_currentMission and g_currentMission.missionInfo
    if not g_server or not info then return end
    local directory = info.savegameDirectory
    if not directory and tonumber(info.savegameIndex) then
        directory = string.format("%ssavegame%d", getUserProfileAppPath(), info.savegameIndex)
    end
    if directory then return directory .. "/ads_roomHeat.xml" end
end

function M.saveResidual()
    local path = roomFile()
    if not path then return end
    local xml, index = nil, 0
    local function write(records, extra)
        if not records or #records == 0 then return end
        if not xml then xml = createXMLFile("roomHeat", path, "roomHeat") end
        if not xml or xml == 0 then return end
        local count = 0
        local function append(bays)
            for _, bay in ipairs(bays) do
                local key = string.format("roomHeat.site(%d).bay(%d)", index, count)
                setXMLFloat(xml, key .. "#x", bay.x)
                setXMLFloat(xml, key .. "#y", bay.y)
                setXMLFloat(xml, key .. "#z", bay.z)
                setXMLFloat(xml, key .. "#temperature", bay.temperature)
                count = count + 1
            end
        end
        append(records)
        if extra then append(extra) end
        index = index + 1
    end
    for _, site in ipairs(sites) do
        if site.residual and #site.heat.sources == 0 then
            scanner.flushHeat(site)
            if #site.heat.zones > 0 then write(site.heat.zones, site.savedBays)
            else write(site.savedBays) end
        end
    end
    for _, records in ipairs(residual) do write(records) end
    -- Clear an older snapshot after cooling or reinstalling a heater.
    if not xml and fileExists(path) then xml = createXMLFile("roomHeat", path, "roomHeat") end
    if xml and xml ~= 0 then saveXMLFile(xml) delete(xml) end
end

function M.loadResidual()
    local path = roomFile()
    if not path or not fileExists(path) then return end
    local xml = loadXMLFile("roomHeat", path)
    if not xml or xml == 0 then return end
    local i = 0
    while hasXMLProperty(xml, string.format("roomHeat.site(%d)", i)) do
        local bays = {}
        for j = 0, ADS_Config.ROOM_PROBE.MAX_ROOMS - 1 do
            local key = string.format("roomHeat.site(%d).bay(%d)", i, j)
            local t = getXMLFloat(xml, key .. "#temperature")
            if not t then break end
            local x, y, z = getXMLFloat(xml, key .. "#x"), getXMLFloat(xml, key .. "#y"), getXMLFloat(xml, key .. "#z")
            if finite(x) and finite(y) and finite(z) and t >= -80 and t <= 80 then
                bays[#bays+1] = {x=x, y=y, z=z, temperature=t}
            end
        end
        if #bays > 0 then residual[#residual+1] = bays end
        i = i + 1
    end
    delete(xml)
    if #residual > 0 then
        M.active = true
        markThermometerLayout()
    end
end

local function restoreResidual()
    local records = table.remove(residual)
    local first = records[1]
    local heat = {live = true, sources = {}, power = 0, output = 0, speed = 1, elapsed = 0,
        seconds = 0, outside = ADS_Thermal.getEnvironmentTemperature(), zones = {}, dirty = true}
    local site = scanner.createSite(first.x, first.y, first.z, heat)
    site.savedBays, site.residual = records, true
    sites[#sites+1] = site
    markThermometerLayout()
end

-- ==========================================================
--                    MISSION UPDATE
-- ==========================================================

function M.refreshHeatLoss()
    for _, site in ipairs(sites) do scanner.refreshHeatLoss(site) end
end

local function canRetire(site)
    local heat = site.heat
    if heat.power > 0 or site.savedBays then return false end
    for _, source in ipairs(heat.sources) do
        if not source.owner then return false end
        local state = source.owner.adsWallHeater
        if state.enabled and state.timerEnabled and state.mode ~= 1 and (not state.portable or state.supplied) then return false end
    end
    for _, zone in ipairs(heat.zones) do
        if math.abs(zone.temperature - heat.outside) > ADS_Config.ROOM_PROBE.HEAT.RETIRE_DELTA_C then return false end
    end
    return true
end

local function release(site)
    scanner.flushHeat(site)
    scanner.stop(site)
    if site.waiters then ADS_WallHeater.resume(site) end
    for _, source in ipairs(site.heat.sources) do
        if source.owner then ADS_WallHeater.releaseSource(source.owner) end
        sources[source.id] = nil
    end
    for vehicle, record in pairs(tracked) do
        if record.site == site then M.detach(vehicle) end
    end
end

function M.update(dt, allowScan)
    if not g_server or not M.active then return end
    if #residual > 0 and g_currentMission.isMissionStarted then restoreResidual() end
    -- Finish an occupied saved building before rotating through ordinary
    -- scans. This still spends at most one scanner's ray budget per frame.
    -- Every site's heat and animation timers still receive the full dt.
    local selected, nextCursor
    if allowScan then
        for i = 1, #sites do
            local slot = (cursor + i - 1) % #sites + 1
            local site = sites[slot]
            if site.status == "scanning" or site.checkIndex then
                if site.restorePriority and site.savedBays then
                    selected, nextCursor = site, nil
                    break
                elseif not selected then
                    selected, nextCursor = site, slot
                end
            end
        end
        if nextCursor then cursor = nextCursor end
    end
    local removed = false
    for i = #sites, 1, -1 do
        local site = sites[i]
        scanner.updateSite(site, dt, site == selected)
        if site.savedBays and (site.status == "open" or site.status == "closed") and site.jobs then
            local record = site.savedBays[1]
            if not record.seeded and scanner.addBay(site, record.x, record.y, record.z) then
                record.seeded = true
            else
                table.remove(site.savedBays, 1)
                if #site.savedBays == 0 then site.savedBays = nil end
                markThermometerLayout()
            end
        end
        if site.invalid or canRetire(site) then
            release(site)
            table.remove(sites, i)
            removed = true
        elseif site.heat.carrier then
            ADS_WallHeater.publish(site, dt)
        end
    end
    if removed then
        M.active = #sites > 0 or #residual > 0
        rebuildIndex()
    end
end

function M.clear()
    for _, site in ipairs(sites) do release(site) end
    sites, sources, cells = {}, {}, {}
    residual = {}
    tracked = setmetatable({}, {__mode = "k"})
    lastId, revision, cursor, M.active = 0, 0, 0, false
    M.thermometerRevision = 0
end

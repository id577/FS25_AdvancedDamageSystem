-- ==========================================================
--                    GRID ELECTRICITY
-- The server owns each farm's meter and bills it once per game month.
-- The farm supplying the socket pays, even when another farm uses the
-- tool. A bank has one owner and independent sockets. A fixed heater is
-- its own feed.
-- Chargers and thermostats report energy from their actual simulation
-- steps. Constant loads settle on edges and reads, without a fleet timer.
-- Prices apply as energy is consumed. A settings change settles open
-- intervals first, so previous costs never depend on the current price.
-- ads_electricity.xml stores lifetime kWh, unsettled months and the last
-- closed month. The base game's finances own the paid expense history.
-- One farm notification carries the paid amount and the closed month's kWh.
-- Inventory and nearby wall meters share a read-only farm snapshot.
-- With running WO-8 units only, collect simultaneous demand before
-- posting the grid remainder. Savings never enter the money ledger.
-- Settle room air before vehicle thermostats. Display reads wait for
-- saved rooms without postponing a mandatory accounting boundary.
-- At save and settings boundaries also finish off-grid pump and MC-60 charge
-- before the power switch or a generator tank can be serialized.
-- ==========================================================

ADS_Electricity = ADS_Electricity or {}
local M = ADS_Electricity
local generation = ADS_FarmGeneration
local MOD_NAME = g_currentModName
local connections, totals = {}, {}
local calendar, savedMonth, moneyType, display, displayTime, started
local STAT_NAME = "adsElectricityCosts"
local SAVE_ROOT = "adsElectricity"
local HOUR_MS, DAY_MS = 3600000, 86400000
local DAY_START = ADS_Config.ELECTRICITY.DAY_START_HOUR * HOUR_MS
local NIGHT_START = ADS_Config.ELECTRICITY.NIGHT_START_HOUR * HOUR_MS

local function ownerFarm(owner)
    local id = owner:getOwnerFarmId()
    if id ~= nil and id > 0 and (FarmManager == nil or id ~= FarmManager.SPECTATOR_FARM_ID) then
        return id
    end
end

-- ----------------------------------------------------------
--                     CALENDAR AND TARIFFS
-- ----------------------------------------------------------

-- A month can have a different length after a season change. Anchor the
-- calendar to monotonic days, not the rescaled day number of the season.
local function readCalendar()
    local env = g_currentMission and g_currentMission.environment
    if not env or not env.currentPeriod then return end
    local day = env.currentMonotonicDay or env.currentDay
    if not day then return end
    local days = math.max(1, env.daysPerPeriod or 1)
    local offset = env.currentDayInPeriod and env.currentDayInPeriod - 1 or ((env.currentDay or day) - 1) % days
    return {
        month = (env.currentYear or 0) * 12 + env.currentPeriod,
        startMs = (day - offset) * DAY_MS, lengthMs = days * DAY_MS
    }
end

local function calendarAt(ms)
    if calendar.previous and ms < calendar.changeMs then return calendar.previous end
    return calendar
end

local function monthAt(ms)
    if not calendar then return 0 end
    if not ms then return calendar.month end
    local span = calendarAt(ms)
    return span.month + math.floor((ms - span.startMs) / span.lengthMs)
end

local function nextMonth(ms)
    if not calendar then return math.huge end
    local span = calendarAt(ms)
    local offset = math.floor((ms - span.startMs) / span.lengthMs)
    return span.startMs + (offset + 1) * span.lengthMs
end

--- Variable loads can stop or throttle during sleep. Give their solvers
--- fixed cut points independent of billing preferences. In particular a
--- thermostat cycle or a battery charge can finish before month end.
function M.nextBoundary(ms)
    local clock = ms % DAY_MS
    local midnight = ms - clock
    if clock < DAY_START then return midnight + DAY_START end
    if clock < NIGHT_START then return midnight + NIGHT_START end
    return math.min(midnight + DAY_MS + DAY_START, nextMonth(ms))
end

-- Only uniform loads can be prorated. Count full days in one operation
-- even if a constant load stays connected for many months between reads.
local function dayFraction(startMs, endMs)
    if startMs == nil then startMs = ADS_RoomProbe and ADS_RoomProbe.gameTimeMs() end
    if startMs == nil then return 1 end
    local clock = startMs % DAY_MS
    if endMs == nil or endMs <= startMs or endMs <= M.nextBoundary(startMs) then
        return clock >= DAY_START and clock < NIGHT_START and 1 or 0
    end
    local span = NIGHT_START - DAY_START
    local days = math.floor(endMs / DAY_MS) - math.floor(startMs / DAY_MS)
    local daytime = days * span + math.min(span, math.max(0, endMs % DAY_MS - DAY_START))
        - math.min(span, math.max(0, clock - DAY_START))
    return daytime / (endMs - startMs)
end

-- The single-rate schedule assigns every interval to T1, including at night.
function M.getActiveTariff()
    local tariff = ADS_Config.ELECTRICITY
    if not tariff.ENABLED then return 0 end
    return (not tariff.DUAL_RATE or dayFraction() == 1) and 1 or 2
end

local function newTotals()
    return { dayKWh = 0, nightKWh = 0, dayCost = 0, nightCost = 0, generatedKWh = 0, savedCost = 0 }
end

local function addToMonth(farm, kWh, startMs, endMs, generated)
    local month = monthAt(startMs)
    if month <= farm.closedThrough then return end
    local total = farm.months[month]
    if total == nil then
        total = newTotals()
        farm.months[month] = total
    end
    local tariff = ADS_Config.ELECTRICITY
    local fraction = tariff.DUAL_RATE and dayFraction(startMs, endMs) or 1
    local day = kWh * fraction
    if generated then
        total.generatedKWh = total.generatedKWh + generated
        if tariff.ENABLED then
            total.savedCost = total.savedCost + generated * (fraction * tariff.DAY_PRICE + (1 - fraction) * tariff.NIGHT_PRICE)
        end
    end
    local night = kWh - day
    farm.lifetimeKWh = farm.lifetimeKWh + kWh
    total.dayKWh = total.dayKWh + day
    total.nightKWh = total.nightKWh + night
    if tariff.ENABLED then
        total.dayCost = total.dayCost + day * tariff.DAY_PRICE
        total.nightCost = total.nightCost + night * tariff.NIGHT_PRICE
    end
end

local function getTotals(id)
    local farm = totals[id]
    if farm == nil then
        farm = { lifetimeKWh = 0, closedThrough = -1, months = {} }
        totals[id] = farm
    end
    return farm
end

local function postGeneration(id, grid, generated, startMs, endMs)
    addToMonth(getTotals(id), grid, startMs, endMs, generated)
end

local function credit(entry, kWh, startMs, endMs)
    local id = entry.farmId
    if id == nil or not (kWh > 0 and kWh < math.huge) then return end
    if generation and generation.active(id) and startMs and endMs and endMs > startMs then
        local kw = kWh * HOUR_MS / (endMs - startMs)
        if generation.record(id, startMs, endMs, kw, kw) then return end
    end
    local farm = getTotals(id)
    -- Solvers already split non-uniform work. Constant loads can span
    -- midnight without a single update, including while everyone sleeps.
    if calendar and startMs and endMs then
        local boundary = nextMonth(startMs)
        while boundary < endMs do
            local amount = kWh * ((boundary - startMs) / (endMs - startMs))
            addToMonth(farm, amount, startMs, boundary)
            kWh, startMs = kWh - amount, boundary
            boundary = nextMonth(boundary)
        end
    end
    addToMonth(farm, kWh, startMs, endMs)
end

function M.needsProfile(consumer)
    local entry = connections[consumer]
    return generation and entry and generation.active(entry.farmId)
end

function M.addRamp(consumer, first, last, startKW, endKW)
    local entry = connections[consumer]
    if not entry or last <= first then return end
    if entry.blockHeater and ADS_Thermal.getEngineBlockHeaterSource(consumer) ~= entry.outlet then return end
    if not generation.record(entry.farmId, first, last, startKW, endKW) then
        credit(entry, (startKW + endKW) * 0.5 * (last - first) / HOUR_MS, first, last)
    end
end

--- Only the physics of this consumer knows how much charge or heat was delivered.
function M.addEnergy(consumer, kWh, startMs, endMs)
    local entry = connections[consumer]
    if entry == nil then return end
    -- Thermal can release the lead before the outlet's next validity check.
    if entry.blockHeater and ADS_Thermal.getEngineBlockHeaterSource(consumer) ~= entry.outlet then return end
    credit(entry, kWh, startMs, endMs)
end

-- A receiver run-on or a pump request may expire between cord checks.
-- Clip just that last interval to the real-time deadline. Energy itself
-- always follows the game clock, including sleep and changes of time scale.
local function settle(entry, now)
    local previous, deadline = entry.since, entry.deadline
    if previous ~= nil and now ~= nil and now > previous then
        local elapsed = now - previous
        if deadline ~= nil and g_time > deadline and g_time > entry.realTime then
            elapsed = elapsed * math.max(0, deadline - entry.realTime) / (g_time - entry.realTime)
        end
        credit(entry, entry.kw * elapsed / HOUR_MS, previous, previous + elapsed)
    end
    entry.since, entry.realTime = now, g_time
    if deadline ~= nil and g_time >= deadline then entry.kw, entry.deadline = 0, nil end
end

--- A zero load closes the previous interval, even for a sub-tick trigger press.
function M.setLoad(consumer, kw, deadline, at)
    local entry = connections[consumer]
    if entry == nil or (entry.kw == kw and entry.deadline == deadline) then return end
    local now = at or ADS_RoomProbe.gameTimeMs()
    if entry.kw > 0 then settle(entry, now) end
    entry.kw, entry.deadline, entry.since, entry.realTime = kw, deadline, now, g_time
end

--- Reuse the cord's periodic check only for real-time cutoffs.
function M.checkDeadline(consumer, now)
    local entry = connections[consumer]
    if entry ~= nil and entry.deadline ~= nil then settle(entry, now) end
end

--- The native holder remains attached to a tethered gun in the player's hand.
function M.toolChanged(tool)
    local holder = tool.spec_tethered and tool.spec_tethered.attachedHolder
    local appliance = holder and holder.parent
    if appliance and appliance.adsWasteOilGenerator then
        -- The WO-8 scavenging pump is powered even when the engine is off.
        -- The cart's normal suction path deliberately reports zero watts.
        local spec = tool[ADS_OilBarrels.GUN_SPEC]
        local request = spec and spec.wastePump
        if request and appliance.adsWasteOilGenerator.pumping then
            M.setLoad(appliance, ADS_Config.WASTE_OIL_GENERATOR.PUMP_KW, request.expiresAt)
        end
    elseif connections[appliance] ~= nil then
        M.setLoad(appliance, ADS_MainsCord.getToolLoadKW(appliance))
    end
end

-- ----------------------------------------------------------
--                  SUPPLY AND MISSION LIFETIME
-- ----------------------------------------------------------

function M.connect(consumer, outlet)
    if not consumer.isServer then return end
    local state = outlet and outlet.adsPowerOutlet
    if state and (state.mobile or state.generator) then return end
    if outlet == nil and not consumer.adsWasteOilGenerator
        and (not consumer.adsWallHeater or consumer.adsWallHeater.portable) then return end
    local owner = outlet and ADS_PowerOutlet.getSocketOwner(outlet) or consumer
    connections[consumer] = {
        owner = owner, farmId = ownerFarm(owner), outlet = outlet, kw = 0,
        blockHeater = state ~= nil and state.vehicle == consumer
    }
    return true
end

--- The consumer finishes its variable load while the old supply is still live.
function M.disconnect(consumer)
    local entry = connections[consumer]
    if entry ~= nil and entry.kw > 0 then settle(entry, ADS_RoomProbe.gameTimeMs()) end
    connections[consumer] = nil
end

local function flush(consumer, entry)
    if consumer.adsWallHeater ~= nil then
        ADS_WallHeater.flushElectricity(consumer)
    elseif entry.blockHeater then
        ADS_Thermal.flushParked(consumer)
    elseif not consumer.adsWasteOilGenerator then
        ADS_MainsCord.flushCharge(consumer)
    end
    if entry.kw > 0 then settle(entry, ADS_RoomProbe.gameTimeMs()) end
end

-- A nearby meter can be sampled before this vehicle's first distributed
-- update. Use the same membership check, without running a building scan.
local function waitingForRoom(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec.adsUpdateSchedule and not spec.pendingRoomLoad and not spec.heatedRoom
            and ADS_RoomHeating and (ADS_RoomHeating.active or (ADS_WallHeater and next(ADS_WallHeater.restoring))) then
        ADS_RoomHeating.updateVehicle(vehicle)
    end
    return spec.pendingRoomLoad ~= nil
end

local function includeConsumer(consumer, entry, onlyFarm, generatingOnly)
    return entry.farmId ~= nil and (not onlyFarm or entry.farmId == onlyFarm)
        and (not generatingOnly or generation.active(entry.farmId)) and not consumer.isDeleted and not consumer.isDeleting
end

function M.flushAll(forDisplay, onlyFarm, generatingOnly)
    if not forDisplay and not onlyFarm and ADS_MainsCord and ADS_MainsCord.flushOffGridChargers then
        ADS_MainsCord.flushOffGridChargers()
    end
    local hasBlockHeaters, waiting = false, nil
    for consumer, entry in pairs(connections) do
        if includeConsumer(consumer, entry, onlyFarm, generatingOnly) then
            if entry.blockHeater then
                hasBlockHeaters = true
            else
                flush(consumer, entry)
            end
        end
    end
    -- A wall heater advances the air for every tractor in its building.
    -- Sample all block heaters after the last such change, in any key order.
    if hasBlockHeaters then
        for consumer, entry in pairs(connections) do
            if entry.blockHeater and includeConsumer(consumer, entry, onlyFarm, generatingOnly) then
                if not forDisplay or not waitingForRoom(consumer) then
                    flush(consumer, entry)
                elseif generation and generation.active(entry.farmId) then
                    -- Keep the farm's other intervals pending too. After room
                    -- restoration the parked heater can report the same span.
                    waiting = waiting or {}
                    waiting[entry.farmId] = true
                end
            end
        end
    end
    if generation and generation.hasRunning() then
        generation.settle(ADS_RoomProbe.gameTimeMs(), postGeneration, M.nextBoundary, onlyFarm, waiting)
    end
end

function M.setGeneratorRunning(item, state, running)
    local entry = connections[item]
    if not entry then return end
    M.flushAll(false, entry.farmId)
    generation.setRunning(entry.farmId, state, running, ADS_RoomProbe.gameTimeMs())
    display = nil
end

function M.restoreGenerator(item, state)
    local entry = connections[item]
    if entry then generation.setRunning(entry.farmId, state, state.running, ADS_RoomProbe.gameTimeMs()) end
end

function M.ownerChanged(owner)
    if not owner.isServer then return end
    display = nil
    for consumer, entry in pairs(connections) do
        if entry.owner == owner then
            flush(consumer, entry)
            entry.farmId = ownerFarm(owner)
        end
    end
end

function M.onFarmDeleted(_, farmId)
    if generation then generation.removeFarm(farmId) end
    totals[farmId] = nil
    display = nil
    for _, entry in pairs(connections) do
        if entry.farmId == farmId then entry.farmId = nil end
    end
end

function M.reset()
    if generation then generation.reset() end
    connections, totals = {}, {}
    calendar, savedMonth, moneyType, display, displayTime, started = nil, nil, nil, nil, nil, nil
    if ADS_ElectricitySyncEvent then ADS_ElectricitySyncEvent.reset() end
end

-- ==========================================================
--                 MONTH END AND FARM FINANCES
-- ==========================================================

-- Register the stat before farms are constructed. Money types are created
-- per map on all peers, after the base game resets its dynamic IDs.
function M.registerFinanceStat()
    if not FinanceStats or not FinanceStats.statNames or not FinanceStats.statNameToIndex then return end
    if not FinanceStats.statNameToIndex[STAT_NAME] then
        local index = #FinanceStats.statNames + 1
        FinanceStats.statNames[index] = STAT_NAME
        FinanceStats.statNameToIndex[STAT_NAME] = index
    end
end

function M.loadMap()
    M.registerFinanceStat()
    if FinanceStats and FinanceStats.statNamesI18n and g_i18n then
        FinanceStats.statNamesI18n[STAT_NAME] = g_i18n:getText("finance_adsElectricityCosts")
    end
    if not moneyType and MoneyType and MoneyType.register then
        moneyType = MoneyType.register(STAT_NAME, "ads_electricityExpense", MOD_NAME)
    end
    if not moneyType and Logging then Logging.error("[ADS] Electricity payment type is unavailable") end
end

local function closeMonths(id, farm, current)
    local due = {}
    for month in pairs(farm.months) do
        if month < current then due[#due + 1] = month end
    end
    table.sort(due)
    for _, month in ipairs(due) do
        local row = farm.months[month]
        local amount = row.dayCost + row.nightCost
        if amount > 0 then
            -- Keep an unpaid month intact if the world is not ready yet.
            if not moneyType or not g_farmManager or not g_farmManager:getFarmById(id) then return end
            -- Keep the native balance and finance entry, but never queue a
            -- second, amount-only notification in the game's money ledger.
            g_currentMission:addMoney(-amount, id, moneyType, false, false)
        end
        farm.months[month] = nil
        if amount > 0 then
            ADS_ElectricityBillEvent.send(id, month, amount, row.dayKWh + row.nightKWh)
        end
    end
    farm.closedThrough = current - 1
end

-- DAY_CHANGED normally runs before the farm's finance archive. The archive
-- hook and PERIOD_CHANGED also enter here. Only the first new month can
-- settle the loads, even when each farm has its own archive callback.
function M.onCalendarChanged()
    if not started or g_server == nil then return end
    local current = readCalendar()
    if not current or (calendar and current.month <= calendar.month) then return end
    -- If sleep crossed a season change, count how many complete old-length
    -- months fit before the switch. The two observed month starts also
    -- cover a time skip where several calendar messages were coalesced.
    if calendar and calendar.lengthMs ~= current.lengthMs then
        local count = current.month - calendar.month
        local elapsed = current.startMs - calendar.startMs
        local oldCount = (elapsed - count * current.lengthMs) / (calendar.lengthMs - current.lengthMs)
        current.previous = calendar
        current.changeMs = calendar.startMs + math.max(1, math.min(count, oldCount)) * calendar.lengthMs
    end
    calendar, display = current, nil
    M.flushAll()
    current.previous = nil
    for id, farm in pairs(totals) do closeMonths(id, farm, current.month) end
    return true
end

function M.startMission()
    if g_server == nil or started then return end
    started = true
    calendar = readCalendar()
    if not calendar then return end
    -- The base game and mod XML may be restored from different backups or
    -- one of the files may have failed to save. Never charge old readings
    -- on top of a balance from a newer month, or import a future invoice.
    if savedMonth and savedMonth ~= calendar.month then
        if Logging then Logging.warning("[ADS] Electricity readings and savegame months differ, ignoring mismatched invoices") end
        if savedMonth > calendar.month then totals = {} end
        for _, farm in pairs(totals) do
            farm.months, farm.closedThrough = {}, calendar.month - 1
        end
    end
    -- All farms and the environment are now present, including on reload.
    for id, farm in pairs(totals) do
        if g_farmManager and not g_farmManager:getFarmById(id) then
            totals[id] = nil
        else
            closeMonths(id, farm, calendar.month)
        end
    end
end

-- ==========================================================
--                  SAVEGAME (SERVER ONLY)
-- ==========================================================

local function savePath()
    local info = g_currentMission and g_currentMission.missionInfo
    if g_server == nil or not info then return end
    local path = info.savegameDirectory
    if not path and info.savegameIndex then
        path = string.format("%ssavegame%d", getUserProfileAppPath(), info.savegameIndex)
    end
    if path then return path .. "/ads_electricity.xml" end
end

-- A float32 round-trip loses small draws on a high lifetime meter. Store
-- meter values and unrounded costs as decimal strings with Lua precision.
local fields = {"dayKWh", "nightKWh", "dayCost", "nightCost", "generatedKWh", "savedCost"}
local function readNumber(xml, key)
    local value = tonumber(xml:getString(key, "0"))
    if value and value >= 0 and value < math.huge then return value end
    return 0
end

--- Settle batteries, thermostats, money and meter BEFORE the game's own
--- save so the separate XML and the native world refer to the same instant.
function M.prepareSave()
    if g_server == nil or not started then return end
    if not M.onCalendarChanged() then M.flushAll() end
    -- Generator sockets are independent of the farm meter.
    if ADS_DieselGenerator then ADS_DieselGenerator.prepareSave() end
end

function M.saveToXMLFile()
    local path = savePath()
    if not path or not started or not calendar then return false end
    local xml = XMLFile.create(SAVE_ROOT, path, SAVE_ROOT)
    if not xml then
        Logging.error("[ADS] Could not write electricity readings to %s", path)
        return false
    end
    xml:setInt(SAVE_ROOT .. "#version", 1)
    xml:setInt(SAVE_ROOT .. "#month", calendar.month)
    local index = 0
    for id, farm in pairs(totals) do
        local key = string.format("%s.farm(%d)", SAVE_ROOT, index)
        xml:setInt(key .. "#id", id)
        xml:setInt(key .. "#closedThrough", farm.closedThrough)
        xml:setString(key .. "#lifetimeKWh", string.format("%.17g", farm.lifetimeKWh))
        local item = 0
        for month, row in pairs(farm.months) do
            local base = string.format("%s.month(%d)", key, item)
            xml:setInt(base .. "#index", month)
            for _, field in ipairs(fields) do
                xml:setString(base .. "#" .. field, string.format("%.17g", row[field]))
            end
            item = item + 1
        end
        index = index + 1
    end
    local result = xml:save()
    xml:delete()
    if result == false then
        Logging.error("[ADS] Could not save electricity readings to %s", path)
        return false
    end
    return true
end

function M.loadFromXMLFile()
    local path = savePath()
    if not path or started then return false end
    totals, display, savedMonth = {}, nil, nil
    if not fileExists(path) then return false end
    local xml = XMLFile.loadIfExists(SAVE_ROOT, path)
    if not xml then return false end
    savedMonth = xml:getInt(SAVE_ROOT .. "#month", -1)
    local index = 0
    while true do
        local key = string.format("%s.farm(%d)", SAVE_ROOT, index)
        if not xml:hasProperty(key) then break end
        local id = xml:getInt(key .. "#id", 0)
        if id > 0 and (not FarmManager or id ~= FarmManager.SPECTATOR_FARM_ID) then
            local farm = {
                closedThrough = xml:getInt(key .. "#closedThrough", -1),
                lifetimeKWh = readNumber(xml, key .. "#lifetimeKWh"), months = {}
            }
            local item = 0
            while true do
                local base = string.format("%s.month(%d)", key, item)
                if not xml:hasProperty(base) then break end
                local month = xml:getInt(base .. "#index", -1)
                if month > farm.closedThrough then
                    local row = {}
                    for _, field in ipairs(fields) do row[field] = readNumber(xml, base .. "#" .. field) end
                    farm.months[month] = row
                end
                item = item + 1
            end
            totals[id] = farm
        end
        index = index + 1
    end
    xml:delete()
    return true
end

-- ==========================================================
--                 INVENTORY AND HOST DIAGNOSTICS
-- ==========================================================

local function currentKW(consumer, entry)
    if entry.blockHeater and consumer.spec_AdvancedDamageSystem.pendingRoomLoad then return 0 end
    if entry.outlet ~= nil then return ADS_PowerOutlet.getLoadKW(entry.outlet) end
    if consumer.adsWasteOilGenerator then return entry.kw end
    return ADS_WallHeater.getLoadKW(consumer)
end

-- A dedicated server has no displays. Advance running stations independently
-- of client polling, without flushing loads on uninvolved farms.
local liveDemand = {}
function M.updateGeneration()
    if not generation.hasRunning() then return end
    M.flushAll(true, nil, true)
    for consumer, entry in pairs(connections) do
        if includeConsumer(consumer, entry, nil, true) then
            local id = entry.farmId
            liveDemand[id] = (liveDemand[id] or 0) + currentKW(consumer, entry)
        end
    end
    for id, kw in pairs(liveDemand) do
        generation.sample(id, kw)
        liveDemand[id] = nil
    end
end

--- Read on demand. A room can have several sources, so finish the live
--- simulations before copying any farm totals. Never consume a generator's
--- average-power reading or estimate past energy from instantaneous kW.
function M.getReadings()
    M.flushAll(true)
    local readings = {}
    local month = monthAt()
    for id, farm in pairs(totals) do
        local total = farm.months[month] or newTotals()
        readings[id] = {
            kw = 0, lifetimeKWh = farm.lifetimeKWh,
            generatedKWh = total.generatedKWh, savedCost = total.savedCost,
            kWh = total.dayKWh + total.nightKWh, cost = total.dayCost + total.nightCost,
            dayKWh = total.dayKWh, nightKWh = total.nightKWh,
            dayCost = total.dayCost, nightCost = total.nightCost
        }
    end
    for consumer, entry in pairs(connections) do
        local id = entry.farmId
        if id ~= nil and not consumer.isDeleted and not consumer.isDeleting then
            local kw = currentKW(consumer, entry)
            local row = readings[id]
            if row == nil then
                row = newTotals()
                row.kw, row.kWh, row.cost, row.lifetimeKWh = 0, 0, 0, 0
                readings[id] = row
            end
            row.kw = row.kw + kw
        end
    end
    if generation then
        for id, row in pairs(readings) do
            row.generatedKW = generation.sample(id, row.kw)
            row.kw = row.kw - row.generatedKW
        end
    end
    return readings
end

--- Host displays and simultaneous client requests share one sample.
--- With no nearby meters or open inventories the display cache stays idle.
function M.getFarmReading(farmId)
    if not farmId or farmId <= 0 or (FarmManager and farmId == FarmManager.SPECTATOR_FARM_ID) then return end
    if g_server == nil then return ADS_ElectricitySyncEvent.getFarmReading(farmId) end
    local now = g_time
    if not display or now < displayTime or now - displayTime >= ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS then
        display, displayTime = M.getReadings(), now
    end
    if not display[farmId] then
        display[farmId] = {kw = 0, kWh = 0, dayKWh = 0, nightKWh = 0, cost = 0, lifetimeKWh = 0}
    end
    return display[farmId]
end

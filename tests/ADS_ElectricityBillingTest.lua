-- Server calendar, save/reload and native finance operation. No real save is touched.
local hour, day = 3600000, 86400000
local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-9, tostring(actual) .. " expected " .. expected)
end
g_server, g_dedicatedServer, g_time = {}, {}, 1
g_currentModDirectory, g_currentModName = "", "ADS"
function addModEventListener() end
local env = {currentYear = 1, currentPeriod = 12, currentDay = 23,
    currentMonotonicDay = 23, daysPerPeriod = 2, currentDayInPeriod = 1, dayTime = 20 * hour}
g_currentMission = {environment = env, missionInfo = {savegameDirectory = "copy"}}
FarmManager = {SPECTATOR_FARM_ID = 0}
local farms = {[1] = {}, [2] = {}, [3] = {}}
g_farmManager = {getFarmById = function(_, id) return farms[id] end}
FinanceStats = {statNames = {"other"}, statNameToIndex = {other = 1}, statNamesI18n = {}}
g_i18n = {getText = function(_, key) return key end}
local registration, payments = 0, {}
MoneyType = {register = function(name, key, mod)
    assert(name == "adsElectricityCosts" and key == "ads_electricityExpense" and mod == "ADS")
    registration = registration + 1
    return {statistic = name}
end}
function g_currentMission:addMoney(amount, id, kind, addChange, forceShow)
    assert(g_server and farms[id] and amount < 0 and addChange == false and forceShow == false)
    assert(FinanceStats.statNameToIndex[kind.statistic] == 2)
    payments[id] = payments[id] or {}
    table.insert(payments[id], -amount)
end

local notices = {}
ADS_ElectricityBillEvent = {send = function(id, month, amount, kWh)
    notices[id] = notices[id] or {}
    assert(#payments[id] == #notices[id] + 1 and payments[id][#payments[id]] == amount)
    table.insert(notices[id], {month = month, kWh = kWh})
end}

local files = {}
local errors, warnings = 0, 0
Logging = {
    error = function() errors = errors + 1 end,
    warning = function() warnings = warnings + 1 end
}
local xmlMethods = {}
function xmlMethods:setString(key, value) assert(type(value) == "string") self.values[key] = value end
function xmlMethods:setInt(key, value) assert(value == math.floor(value)) self.values[key] = value end
function xmlMethods:getString(key, fallback) return self.values[key] or fallback end
xmlMethods.getInt = xmlMethods.getString
function xmlMethods:hasProperty(key)
    for path in pairs(self.values) do
        if path:sub(1, #key + 1) == key .. "#" then return true end
    end
    return false
end
function xmlMethods:save() files[self.path] = self end
function xmlMethods:delete() end
function fileExists(path) return files[path] ~= nil end
XMLFile = {}
function XMLFile.create(_, path, root)
    assert(path == "copy/ads_electricity.xml" and root == "adsElectricity")
    return setmetatable({values = {}, path = path}, {__index = xmlMethods})
end
function XMLFile.loadIfExists(_, path) return files[path] end

local flushes = 0
ADS_WallHeater = {
    flushElectricity = function() flushes = flushes + 1 end,
    getLoadKW = function(fan) return fan.kw end
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_RoomProbe.lua")
dofile("scripts/core/ADS_FarmGeneration.lua")
dofile("scripts/core/ADS_Electricity.lua")
g_currentModName = nil -- The mod loader's context need not still exist at map load.
local grid, price = ADS_Electricity, ADS_Config.ELECTRICITY
local function fan(id, kw)
    local device = {kw = kw, isServer = true, adsWallHeater = {}, getOwnerFarmId = function() return id end}
    assert(grid.connect(device))
    grid.setLoad(device, kw)
    return device
end
local function reload()
    grid.reset()
    grid.loadMap()
    assert(grid.loadFromXMLFile())
    grid.startMission()
end
local function save()
    grid.prepareSave()
    assert(grid.saveToXMLFile())
end

grid.registerFinanceStat()
grid.loadMap()
grid.loadMap()
assert(registration == 1 and #FinanceStats.statNames == 2)
assert(FinanceStats.statNamesI18n.adsElectricityCosts == "finance_adsElectricityCosts")
assert(not grid.loadFromXMLFile(), "existing saves do not require a meter file")
grid.startMission()
local a = fan(1, 1)
assert(grid.nextBoundary(23 * day + 21 * hour) == 24 * day + 7 * hour)
-- A day change inside the same month is not a payment.
env.currentDay, env.currentMonotonicDay, env.currentDayInPeriod, env.dayTime = 24, 24, 2, 20 * hour
grid.onCalendarChanged()
assert(next(payments) == nil)
assert(grid.nextBoundary(24 * day + 21 * hour) == 25 * day, "stop variable loads at the month boundary")
-- Read requests from eight players share the same sample.
for i = 1, 8 do near(grid.getFarmReading(1).kWh, 24) end
assert(flushes == 1)
g_time = g_time + ADS_Config.ELECTRICITY.DISPLAY_UPDATE_MS
near(grid.getFarmReading(1).cost, 3.8)
assert(flushes == 2)
env.dayTime = 20.5 * hour
save()
reload()
local before = grid.getReadings()[1]
near(before.lifetimeKWh, 24.5)
near(before.kWh, 24.5)
near(before.dayCost, 2.9)
near(before.nightCost, 1)
assert(next(payments) == nil)

-- Sleep across the year and a new season with shorter months. The monotonic
-- clock advances normally while FS resizes its separate calendar day.
a = fan(1, 1)
local b = fan(2, 0)
local free = fan(3, 0)
grid.addEnergy(b, 5)
price.ENABLED = false
grid.addEnergy(free, 2)
price.ENABLED = true
env.currentDay, env.currentMonotonicDay, env.currentDayInPeriod = 13, 25, 1
env.currentYear, env.currentPeriod, env.daysPerPeriod, env.dayTime = 2, 1, 1, 8 * hour
-- A solver can settle a complete interval before the calendar callback.
grid.addEnergy(b, 4, 25 * day - 2 * hour, 25 * day + 2 * hour)
grid.onCalendarChanged()
grid.onCalendarChanged()
grid.onCalendarChanged()
assert(#payments[1] == 1 and #payments[2] == 1 and not payments[3])
assert(#notices[1] == 1 and #notices[2] == 1 and not notices[3])
assert(notices[1][1].month == 24)
near(notices[1][1].kWh, 28)
near(notices[2][1].kWh, 7)
near(payments[1][1], 4.3)
near(payments[2][1], 1.2)
local first = grid.getReadings()
near(first[1].nightKWh, 7)
near(first[1].dayKWh, 1)
near(first[1].cost, 0.9)
near(first[1].lifetimeKWh, 36)
near(first[2].kWh, 2)
near(first[2].lifetimeKWh, 9)
near(first[3].kWh, 0)
near(first[3].lifetimeKWh, 2)
near(grid.getFarmReading(1).kWh, 8)

-- Save after a bill, then load it twice. A stale record for an already
-- paid period must never cause another transaction.
save()
local values = files["copy/ads_electricity.xml"].values
for i = 0, 2 do
    local key = "adsElectricity.farm(" .. i .. ")"
    if values[key .. "#id"] == 1 then
        values[key .. ".month(1)#index"] = values[key .. "#closedThrough"]
        values[key .. ".month(1)#dayCost"] = "900"
    end
end
reload()
save()
reload()
assert(#payments[1] == 1 and #payments[2] == 1 and #FinanceStats.statNames == 2)
assert(#notices[1] == 1 and #notices[2] == 1, "loading a paid month never resends its bill")
near(grid.getReadings()[1].lifetimeKWh, 36)

-- Only future consumption is free. Deleting the other farm also cancels
-- its pending usage before its ID can be reused.
price.ENABLED = false
a = fan(1, 1)
grid.onFarmDeleted(nil, 2)
env.currentDay, env.currentMonotonicDay, env.currentPeriod, env.dayTime = 14, 26, 2, 0
grid.prepareSave()
assert(#payments[1] == 2 and #payments[2] == 1)
near(payments[1][2], 0.9)
near(grid.getReadings()[1].lifetimeKWh, 52)
near(grid.getReadings()[1].cost, 0)
assert(not grid.getReadings()[2])
assert(grid.saveToXMLFile())
reload()
assert(not grid.getReadings()[2])

-- A multi-period jump closes each consumed month exactly once.
price.ENABLED = true
a = fan(1, 1)
env.currentDay, env.currentMonotonicDay, env.currentPeriod, env.dayTime = 16, 28, 4, hour
grid.onCalendarChanged()
assert(#payments[1] == 4)
assert(#notices[1] == 4 and notices[1][4].month == notices[1][3].month + 1)
near(notices[1][3].kWh, 24)
near(notices[1][4].kWh, 24)
near(payments[1][3], 3.8)
near(payments[1][4], 3.8)
near(grid.getReadings()[1].lifetimeKWh, 101)
near(grid.getReadings()[1].kWh, 1)

-- A season changes the month length from two days to one during a skip.
-- Two complete months close before the first calendar message arrives.
grid.reset()
env.currentDay, env.currentMonotonicDay, env.currentDayInPeriod = 24, 24, 2
env.currentYear, env.currentPeriod, env.daysPerPeriod, env.dayTime = 1, 12, 2, 20 * hour
grid.loadMap()
grid.startMission()
a = fan(1, 1)
env.dayTime = 21 * hour
save()
env.currentDay, env.currentMonotonicDay, env.currentDayInPeriod = 14, 26, 1
env.currentYear, env.currentPeriod, env.daysPerPeriod, env.dayTime = 2, 2, 1, 8 * hour
grid.onCalendarChanged()
near(payments[1][5], 0.5)
near(payments[1][6], 3.8)
near(grid.getReadings()[1].kWh, 8)
near(grid.getReadings()[1].cost, 0.9)
near(grid.getReadings()[1].lifetimeKWh, 36)

-- The native balance saved after payment but writing the mod XML failed.
-- Reopening the older file must not debit its partial month a second time.
local create = XMLFile.create
XMLFile.create = function() return nil end
grid.prepareSave()
assert(not grid.saveToXMLFile() and errors == 1)
XMLFile.create = create
reload()
near(grid.getReadings()[1].cost, 0)
assert(#payments[1] == 6 and warnings == 1)
grid.onCalendarChanged()
assert(#payments[1] == 6)
grid.reset()
g_server = nil
grid.loadMap()
grid.startMission()
grid.onCalendarChanged()
assert(not grid.loadFromXMLFile() and not grid.saveToXMLFile() and #payments[1] == 6)

-- Only external energy is chargeable. Own production and avoided cost
-- survive a save but start a new monthly record at midnight.
g_server = {}
grid.reset()
grid.loadMap()
price.ENABLED, price.DUAL_RATE, price.DAY_PRICE, price.NIGHT_PRICE = true, true, 0.2, 0.1
env.currentDay, env.currentMonotonicDay, env.currentDayInPeriod = 14, 26, 1
env.currentYear, env.currentPeriod, env.daysPerPeriod, env.dayTime = 2, 2, 1, 20 * hour
grid.startMission()
local state = {order = 1, liters = 100}
local unit = {isServer = true, adsWasteOilGenerator = state, getOwnerFarmId = function() return 1 end}
assert(grid.connect(unit))
grid.setGeneratorRunning(unit, state, true)
fan(1, 10)
env.dayTime = 22 * hour
save()
reload()
local record = grid.getReadings()[1]
near(record.kWh, 4)
near(record.generatedKWh, 16)
near(record.savedCost, 2.4)
near(record.cost, 0.6)
grid.connect(unit)
grid.restoreGenerator(unit, state)
fan(1, 10)
env.currentDay, env.currentMonotonicDay, env.currentPeriod, env.dayTime = 15, 27, 3, hour
grid.onCalendarChanged()
near(payments[1][7], 1)
near(notices[1][7].kWh, 8)
record = grid.getReadings()[1]
near(record.generatedKWh, 8)
near(record.kWh, 2)
near(record.savedCost, 0.8)
near(record.lifetimeKWh, 10)

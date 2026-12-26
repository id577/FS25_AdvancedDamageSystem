-- Station shop prices, quote validation, and native fill-unit delivery.
g_currentModName, g_currentModDirectory = "ADS_TEST", "/mod/"
dofile("scripts/ADS_Config.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/items/ADS_Canisters.lua")

local Station = ADS_FieldServiceSkid
local specKey = "spec_ADS_TEST.adsFieldServiceSkid"
local materialKey = "spec_ADS_TEST.adsServiceMaterial"
local function close(actual, expected)
    assert(math.abs(actual - expected) < 0.000001, tostring(actual) .. " ~= " .. tostring(expected))
end

ADS_OilBarrels = {LITERS_PER_BARREL = 200}
AdvancedDamageSystem = {sanitizeNumber = function(value, fallback, minimum)
    return math.max(tonumber(value) or fallback, minimum)
end}
MathUtil = {round = function(value) return math.floor(value + 0.5) end}
ToolType = {UNDEFINED = 0}
FillType = {UNKNOWN = 0, DIESEL = 1, RED_DIESEL = 2}
local fillTypeIndices = {
    ADS_MOTOR_OIL_LIZARD = 11, ADS_MOTOR_OIL_ORIGINAL = 12, ADS_MOTOR_OIL_PREMIUM = 13,
    ADS_UTTO_OIL_LIZARD = 21, ADS_UTTO_OIL_ORIGINAL = 22, ADS_UTTO_OIL_PREMIUM = 23,
    ADS_HYDRAULIC_OIL_LIZARD = 31, ADS_HYDRAULIC_OIL_ORIGINAL = 32, ADS_HYDRAULIC_OIL_PREMIUM = 33,
    ADS_COOLANT_LIZARD = 41, ADS_COOLANT_ORIGINAL = 42, ADS_COOLANT_PREMIUM = 43,
}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return fillTypeIndices[name] end}
g_storeManager = {getItemByXMLFilename = function(_, filename)
    return {xmlFilename = filename, configurations = {multipleItemPurchaseAmount = {{name = "1"}, {name = "4"}}}}
end}
local tiers = {LIZARD = 4, ORIGINAL = 6, PREMIUM = 9}
ADS_Maintenance = {getFluidPricePerLiter = function(_, tier) return tiers[tier] end}
g_currentMission = {economyManager = {getCostPerLiter = function(_, fillType)
    return fillType == FillType.DIESEL and 1.21 or 0.91
end}}

local farm = {money = 10000}
g_farmManager = {getFarmById = function(_, farmId) if farmId == 1 then return farm end end}
local payments = {}
ADS_Workshop = {changeFarmBalance = function(farmId, delta)
    assert(farmId == 1)
    payments[#payments + 1] = -delta
    farm.money = farm.money + delta
    return true
end}
Station.canShopRefill = function(_, player) return player.hasAccess end

local function makeStation(isDaily)
    local offset = isDaily and 1 or 0
    local tanks = {
        {level = 0, capacity = 60, fillType = 0, types = {[11] = true, [12] = true, [13] = true}},
        {level = 0, capacity = 140, fillType = 0, types = {[21] = true, [22] = true, [23] = true}},
        {level = 0, capacity = 100, fillType = 0, types = {[31] = true, [32] = true, [33] = true}},
        {level = 0, capacity = 100, fillType = 0, types = {[41] = true, [42] = true, [43] = true}},
        {level = 0, capacity = 400, fillType = 0, types = {[1] = true, [2] = true}},
        {level = 5, capacity = 40, fillType = 51, types = {[51] = true}},
        {level = 7, capacity = 40, fillType = 52, types = {[52] = true}},
    }
    if isDaily then table.insert(tanks, 1, {level = 10, capacity = 90, fillType = 1, types = {[1] = true}}) end
    local station = {
        [specKey] = {isDaily = isDaily, fuelFillUnitIndex = 5 + offset},
        [materialKey] = {remainingCost = 25},
        isServer = true,
        getOwnerFarmId = function() return 1 end,
        getFillUnitFillLevel = function(_, index) return tanks[index].level end,
        getFillUnitFillType = function(_, index) return tanks[index].fillType end,
        getFillUnitCapacity = function(_, index) return tanks[index].capacity end,
        getFillUnitFreeCapacity = function(_, index) return tanks[index].capacity - tanks[index].level end,
        getFillUnitSupportsFillType = function(_, index, fillType) return tanks[index].types[fillType] end,
        raiseDirtyFlags = function() end,
    }
    function station:addFillUnitFillLevel(farmId, index, liters, fillType)
        assert(farmId == 1 and index > offset and index <= 5 + offset)
        local tank = tanks[index]
        assert(tank.types[fillType] and (tank.level == 0 or tank.fillType == fillType))
        assert(liters <= tank.capacity - tank.level)
        local delivered = math.min(liters, tank.accepts or math.huge)
        if delivered > 0 then
            tank.level = tank.level + delivered
            tank.fillType = fillType
        end
        return delivered
    end
    return station, tanks
end

local function emptyOrder()
    local order = {}
    for slot = 1, 5 do order[slot] = {fillType = FillType.UNKNOWN, liters = 0} end
    return order
end

local driver = {farmId = 1, hasAccess = true}
local markup = 1 + ADS_Config.FIELD_SERVICE_SKID.REFILL_MARKUP
local drumPrice = ADS_Canisters.getShopPrice(g_storeManager:getItemByXMLFilename("/mod/objects/oilBarrel/buy_motorOil.xml"),
    {fillUnit = 2, multipleItemPurchaseAmount = 1})
local motorPrice, dieselPrice = drumPrice / 200 * markup, 1.21 * markup
local skid, skidTanks = makeStation(false)
local skidRows = Station.getRefillRows(skid)
assert(#skidRows == 5 and skidRows[1].index == 1 and skidRows[5].index == 5)
assert(#skidRows[1].options == 3 and #skidRows[5].options == 2)
assert(skidRows[1].options[2].grade == "original" and skidRows[1].options[2].fillType == 12)
close(skidRows[1].options[2].price, motorPrice)
close(skidRows[5].options[1].price, dieselPrice)
close(skidRows[5].options[2].price, 0.91 * markup)

local daily, dailyTanks = makeStation(true)
dailyTanks[2].level, dailyTanks[2].fillType = 59.65, 12
dailyTanks[6].level, dailyTanks[6].fillType = 1, 1
dailyTanks[6].accepts = 2 -- Native FillUnit can deliver part of an order.
local dailyRows = Station.getRefillRows(daily)
assert(#dailyRows == 5 and dailyRows[1].index == 2 and dailyRows[5].index == 6)
assert(#dailyRows[1].options == 1 and dailyRows[1].options[1].fillType == 12)
assert(#dailyRows[5].options == 1 and dailyRows[5].options[1].fillType == 1)
local order = emptyOrder()
order[1], order[5] = {fillType = 12, liters = 1}, {fillType = 1, liters = 4}
local quote = 0.35 * motorPrice + 4 * dieselPrice
local function verifyRefusedNoMutation()
    assert(#payments == 0 and dailyTanks[2].level == 59.65 and dailyTanks[6].level == 1)
end

assert(not Station.purchaseRefill(daily, {farmId = 2, hasAccess = true}, order, quote))
assert(not Station.purchaseRefill(daily, {farmId = 1, hasAccess = false}, order, quote))
assert(not Station.purchaseRefill(daily, driver, order, quote + 3))
assert(not Station.purchaseRefill(daily, driver, order, 0 / 0))
farm.money = quote - 0.1
assert(not Station.purchaseRefill(daily, driver, order, quote))
farm.money = 10000
order[1].fillType = 13
assert(not Station.purchaseRefill(daily, driver, order, quote), "small residue keeps its original grade")
order[1].fillType, order[1].liters = 12, 2
assert(not Station.purchaseRefill(daily, driver, order, quote), "reject amounts above rounded capacity")
order[1].liters, order[5].liters = 1, -1
assert(not Station.purchaseRefill(daily, driver, order, quote))
order[5] = {fillType = 51, liters = 4}
assert(not Station.purchaseRefill(daily, driver, order, quote), "reject waste fluid")
verifyRefusedNoMutation()

order[5] = {fillType = 1, liters = 4}
local success, actualCost = Station.purchaseRefill(daily, driver, order, quote)
assert(success and #payments == 1)
close(actualCost, 0.35 * motorPrice + 2 * dieselPrice)
close(payments[1], actualCost)
close(ADS_ServiceMaterial.getCost(daily), 25 + 0.35 * motorPrice)
assert(dailyTanks[1].level == 10 and dailyTanks[2].level == 60 and dailyTanks[6].level == 3)
assert(dailyTanks[7].level == 5 and dailyTanks[8].level == 7)
assert(not Station.purchaseRefill(daily, driver, order, quote), "reject stale quote after first fill")

order = emptyOrder()
order[1] = {fillType = 12, liters = 5}
skidTanks[1].accepts = 0
assert(not Station.purchaseRefill(skid, driver, order, 5 * motorPrice) and #payments == 1)
skidTanks[1].accepts = nil
assert(Station.purchaseRefill(skid, driver, order, 5 * motorPrice))
assert(skidTanks[1].level == 5 and #payments == 2)
close(ADS_ServiceMaterial.getCost(skid), 25 + 5 * motorPrice)

-- Local GIANTS connections do not serialize the event. Reproduce the full
-- Daily order with the real purchase, confirmation and receipt handlers.
function Class(t) return {__index = t} end
function InitEventClass() end
g_server, g_localPlayer = {}, driver
g_client = {getServerConnection = function() error("local purchase sent over network") end}
Farm = {PERMISSION = {BUY_VEHICLE = 42}}
local permitted = false
g_currentMission.getHasPlayerPermission = function(_, permission, connection, farmId)
    assert(permission == 42 and connection == nil and farmId == driver.farmId)
    return permitted
end
dofile("scripts/events/ADS_FieldServiceSkidEvent.lua")
dofile("gui/dialogs/ADS_StationRefillDialog.lua")
local dialog = ADS_StationRefillDialog
local host, tanks = makeStation(true)
for i = 2, 6 do tanks[i].capacity = tanks[i].capacity * 2 end
local quoted = 0
order = {}
for i, row in ipairs(Station.getRefillRows(host)) do
    order[i] = {fillType = row.options[1].fillType, liters = row.capacity}
    quoted = quoted + row.capacity * row.options[1].price
end
local before, message = farm.money
g_i18n = {getText = function(_, key) return key end, formatMoney = function(_, value) return tostring(value) end}
YesNoDialog = {show = function(callback, target) callback(target, true) end}
InfoDialog = {show = function(text) message = text end}
local function confirm(expected)
    message = nil
    dialog.onClickBuy({station = host, order = order, quotedTotal = quoted,
        close = function(self) self.station = nil end})
    assert(not dialog.pending and message == "ads_station_refill_" .. expected)
end
confirm("failed")
assert(#payments == 2 and farm.money == before)
permitted = true
confirm("done")
assert(#payments == 3 and tanks[1].level == 10 and tanks[7].level == 5 and tanks[8].level == 7)
for i = 2, 6 do assert(tanks[i].level == tanks[i].capacity) end
close(before - farm.money, quoted)
confirm("failed")
assert(#payments == 3, "no second charge for a full station")
g_server, g_client = nil, nil
confirm("failed")

-- A custom vehicle maps arbitrary native tank indices. Reject a consumer
-- tank and leave absent rows unorderable, even for a forged client order.
local custom, units = makeStation(true)
local key = "spec_ADS_TEST.adsServiceFluids"
custom[specKey], custom[key] = nil, {}
custom.getFillUnits = function() return units end
custom.getConsumerFillUnitIndex = function() return 1 end
local values = {
    ["vehicle.adsServiceFluids.motorOil#fillUnitIndex"] = 2,
    ["vehicle.adsServiceFluids.diesel#fillUnitIndex"] = 1,
    ["vehicle.adsServiceFluids.utto#fillUnitIndex"] = 2
}
custom.xmlFile = {getValue = function(_, path) return values[path] end}
local warnings = 0
Logging = {xmlWarning = function() warnings = warnings + 1 end}
ADS_ServiceFluids.onLoad(custom)
assert(warnings == 2)
local rows = Station.getRefillRows(custom)
assert(rows[1].index == 2 and #rows[1].options == 3)
for slot = 2, 5 do assert(rows[slot].capacity == 0 and #rows[slot].options == 0) end
local purchase = emptyOrder()
purchase[5] = {fillType = 1, liters = 1}
assert(not Station.purchaseRefill(custom, driver, purchase, dieselPrice))
purchase = emptyOrder()
purchase[1] = {fillType = 12, liters = 2}
assert(Station.purchaseRefill(custom, driver, purchase, 2 * motorPrice))
assert(units[1].level == 10 and units[2].level == 2 and Station.getMaterialLiters(custom) == 2)
close(ADS_ServiceMaterial.getCost(custom), 25 + 2 * motorPrice)

-- A second diesel tank must not change DEF. Preserve the engine callback.
values["vehicle.adsServiceFluids.diesel#fillUnitIndex"] = 6
custom[key], custom.spec_motorized = {}, {}
custom.getFillUnitExactFillRootNode = function(_, index) assert(index == 6) return 101 end
local forwarded
Motorized = {onFillUnitFillLevelChanged = function(_, index) forwarded = index end}
SpecializationUtil = {removeEventListener = function(vehicle, event, owner)
    assert(vehicle == custom and event == "onFillUnitFillLevelChanged" and owner == Motorized)
end}
ADS_ServiceFluids.onLoad(custom)
assert(Station.getRefillRows(custom)[5].index == 6)
ADS_ServiceFluids.onFillUnitFillLevelChanged(custom, 6, 12, FillType.DIESEL)
assert(forwarded == nil)
ADS_ServiceFluids.onFillUnitFillLevelChanged(custom, 1, 12, FillType.DIESEL)
assert(forwarded == 1)

-- SU-400 uses its own configured tanks even when mounted on a pickup.
local bed, bedTanks = makeStation(false)
bed[specKey].isBed = true
bed[specKey].tanks = {1, 2, 3, 4, 5, [8] = 6, [9] = 7}
bed.rootVehicle = {addFillUnitFillLevel = function() error("refilled the pickup") end}
local bedOrder, bedQuote = emptyOrder(), 0
for slot, row in ipairs(Station.getRefillRows(bed)) do
    local option = row.options[1]
    bedOrder[slot] = {fillType = option.fillType, liters = row.capacity}
    bedQuote = bedQuote + option.price * row.capacity
end
local balanceBefore = farm.money
assert(Station.purchaseRefill(bed, driver, bedOrder, bedQuote))
close(balanceBefore - farm.money, bedQuote)
for i = 1, 5 do assert(bedTanks[i].level == bedTanks[i].capacity) end
assert(bedTanks[6].level == 5 and bedTanks[7].level == 7)
assert(Station.getMaterialLiters(bed) == 400)
close(ADS_ServiceMaterial.getCost(bed), 25 + bedQuote - 400 * dieselPrice)

print("ADS_StationPurchaseTest: PASS")

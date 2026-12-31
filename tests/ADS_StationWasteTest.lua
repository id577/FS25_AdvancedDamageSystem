-- At a dealer the restocking menu shows both waste tanks of a station and empties
-- them one at a time: dealer areas only, at the drum delivery prices, and only what
-- the player confirmed.
dofile("scripts/ADS_Units.lua")
g_currentModName, g_currentModDirectory = "ADS_TEST", ""
FillType = {UNKNOWN = 0, DIESEL = 9}
ToolType = {UNDEFINED = 1}
VehiclePropertyState = {OWNED = 1}
Farm = {PERMISSION = {BUY_VEHICLE = 42}}
AdvancedDamageSystem = {WORKSHOP = {DEALER = "dealer", OWN = "own", MOBILE = "mobile"}}
function Class(t) return {__index = t} end
function InitEventClass() end
Event = {new = function(mt) return setmetatable({}, mt) end}
MessageDialog = {update = function() end}
g_time = 0
g_i18n = {getText = function(_, key) return key == "ads_station_waste_confirm" and "%s|%s" or key .. ":%s" end,
    formatMoney = function(_, value) return tostring(value) end}
local names = {ADS_USED_OIL = 1, ADS_USED_COOLANT = 2}
g_fillTypeManager = {getFillTypeIndexByName = function(_, name) return names[name] end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/items/ADS_UsedFluids.lua")
dofile("scripts/items/ADS_FieldServiceSkid.lua")
dofile("scripts/events/ADS_FieldServiceSkidEvent.lua")
dofile("gui/dialogs/ADS_StationRefillDialog.lua")
local S, F, D = ADS_FieldServiceSkid, ADS_UsedFluids, ADS_StationRefillDialog

local units = {}
local function fill(oil, coolant)
    for i = 1, 6 do units[i] = {level = 50, type = 7} end
    units[7], units[8] = {level = oil, type = oil > 0 and 1 or 0}, {level = coolant, type = coolant > 0 and 2 or 0}
end
local station = {
    ["spec_ADS_TEST.adsFieldServiceSkid"] = {isDaily = true}, rootNode = 1, isServer = true, uniqueId = "daily",
    getFillUnits = function() return units end,
    getFillUnitFillLevel = function(_, i) return units[i].level end,
    getFillUnitFillType = function(_, i) return units[i].type end,
    getFillUnitCapacity = function(_, i) return i == 7 and 250 or 120 end,
    getOwnerFarmId = function() return 1 end,
    getLastSpeed = function(self) return self.speed or 0 end,
    getIsSynchronized = function() return true end,
    delete = function() error("the station itself is never handed over") end,
}
function station:addFillUnitFillLevel(farmId, i, delta, fillType)
    assert(farmId == 1 and (i == 7 or i == 8), "only waste tanks change")
    if self.stuck == i and delta < 0 then return 0 end
    units[i].level = units[i].level + delta
    units[i].type = units[i].level > 0 and fillType or 0
    return delta
end
local player = {farmId = 1, getCurrentVehicle = function() return station end, getIsInVehicle = function() return true end}
local connection = {getIsServer = function() return false end}
local permitted, siteType, inArea, balance = true, "dealer", true, 0
g_currentMission = {
    accessHandler = {canPlayerAccess = function() return true end},
    getHasPlayerPermission = function() return permitted end,
    connectionsToPlayer = {[connection] = player},
}
ADS_Workshop = {
    getSites = function() return {{owner = {}, point = {}}} end,
    getSiteType = function() return siteType end,
    isSiteAccessibleToFarm = function() return true end,
    isVehicleInSellingPoint = function(_, vehicle) return inArea and vehicle == station end,
    changeFarmBalance = function(_, amount) balance = balance + amount return true end,
}
g_server, g_localPlayer = {}, player

fill(80, 40)
local quote = assert(S.getWasteQuote(station, player, 1))
assert(quote.income == 8 and quote.expense == 0 and quote.total == 8, "same rate as an oil drum")
assert(S.getWasteQuote(station, player, 2).total == -12, "used fluids cost money")
assert(S.getWasteQuote(station, player, 3) == nil and S.getWasteQuote(station, player, nil) == nil, "unknown tank")
local signature = F.getQuoteSignature(quote)

local function refused(reason, tank, expected)
    local ok, total = S.emptyWasteTank(station, player, tank or 1, expected or signature)
    assert(ok == false and total == 0 and balance == 0 and units[7].level == 80 and units[8].level == 40, reason)
end
siteType = "own"
assert(S.canShopRefill(station, player), "an own workshop still restocks")
assert(S.getWasteRows(station, player) == nil, "without the waste section")
refused("own workshops take no waste")
siteType = "mobile"; refused("mobile workshops take no waste"); siteType = "dealer"
local rows = S.getWasteRows(station, player)
assert(rows[1].level == 80 and rows[2].level == 40 and rows[1].capacity == 250 and rows[2].capacity == 120 and rows[2].quote ~= nil)
inArea = false; refused("outside the area"); inArea = true
station.speed = 5; refused("moving station"); station.speed = 0
player.farmId = 2; refused("another farm"); player.farmId = 1
refused("contents changed since the confirmation", 1, signature .. "x")
refused("the confirmation of one tank does not empty the other", 2)
refused("unknown tank", 9)
station.stuck = 7; refused("a failed removal is not settled"); station.stuck = nil

-- The dialog, local event and settlement together.
local message, answer = nil, false
InfoDialog = {show = function(text) message = text end}
local confirmText
YesNoDialog = {show = function(callback, target, text)
    confirmText = text
    callback(target, answer)
end}
local function control()
    return {setText = function(self, value) self.text = value end, setDisabled = function(self, value) self.disabled = value end}
end
g_i18n.formatMoney = function(_, value) return tostring(value) end
local dialog = setmetatable({station = station, onSelectionChanged = function() end}, {__index = D})
D.superClass = function() return MessageDialog end
for _, name in ipairs({"wasteContents", "wasteRate", "wasteLevel", "wasteSettlement", "wasteButton"}) do
    dialog[name .. 1], dialog[name .. 2] = control(), control()
end
D.INSTANCE = dialog
dialog:updateWaste()
assert(dialog.wasteContents1.text == "ads_filltype_used_oil:%s" and dialog.wasteContents2.text == "ads_station_waste_coolant:%s")
assert(dialog.wasteLevel1.text:find("80.0 / 250", 1, true) and dialog.wasteLevel2.text:find("40.0 / 120", 1, true))
assert(dialog.wasteSettlement1.text == "+8" and dialog.wasteSettlement2.text == "-12")
assert(not dialog.wasteButton1.disabled and not dialog.wasteButton2.disabled)
ADS_Config.HUD.UNIT_SYSTEM = 2
dialog:updateWaste()
assert(dialog.wasteLevel1.text == "21.1 / 66.0 ads_unit_gal:%s")
assert(math.abs(tonumber(dialog.wasteRate1.text:match("^([%+%.%d]+)")) - 0.1 * 3.785411784) < 0.00001)
assert(dialog.wasteSettlement1.text == "+8" and dialog.wasteSettlement2.text == "-12")
ADS_Config.HUD.UNIT_SYSTEM = 1
siteType, g_time = "own", 100
dialog:update(1)
assert(not dialog.wasteButton1.disabled, "refreshed at intervals")
g_time = 300
dialog:update(1)
assert(dialog.wasteButton1.disabled and dialog.wasteButton2.disabled, "locked once away from the dealer")
siteType = "dealer"

local function click(tank)
    message = nil
    if tank == 1 then dialog:onClickEmptyLower() else dialog:onClickEmptyUpper() end
end
click(1)
assert(confirmText == "ads_filltype_used_oil:%s: 80.0 ads_ws_liters_unit:%s|+8", confirmText)
assert(message == nil and units[7].level == 80, "cancelled")
answer, permitted = true, false
click(1)
assert(message:find("failed", 1, true) and balance == 0, "no permission")
permitted = true
click(1)
assert(message == "ads_station_waste_done:+8" and balance == 8 and not D.pending)
assert(units[7].level == 0 and units[8].level == 40 and units[6].level == 50, "the other tank keeps its contents")
assert(dialog.station == station and dialog.wasteContents1.text == "-" and dialog.wasteButton1.disabled and not dialog.wasteButton2.disabled,
    "the open menu shows the emptied tank")
click(1)
assert(message:find("failed", 1, true) and balance == 8, "an empty tank settles once")
click(2)
assert(message == "ads_station_waste_done:-12" and balance == -4 and units[8].level == 0)

-- Either tank can hold either fluid.
fill(0, 0)
units[7], units[8] = {level = 10, type = 2}, {level = 20, type = 1}
rows = S.getWasteRows(station, player)
assert(rows[1].quote.total == -3 and rows[2].quote.total == 2, "priced by contents, not by tank")

-- Remote client: request, server settlement and receipt over a token stream.
local stream, cursor = {}, 0
local function push(_, value) stream[#stream + 1] = value end
local function pop() cursor = cursor + 1 return stream[cursor] end
NetworkUtil = {writeNodeObject = push, readNodeObject = pop, getObjectId = function(object) return object.uniqueId end}
streamWriteString, streamReadString, streamWriteBool, streamReadBool = push, pop, push, pop
streamWriteUInt8, streamReadUInt8 = push, pop
streamWriteFloat32, streamReadFloat32 = push, pop
ADS_Utils.isHeadlessServer = function() return false end
fill(30, 5)
balance = 0
local sent
local serverConnection = {getIsServer = function() return true end, sendEvent = function(_, event) sent = event end}
connection.sendEvent = function(_, event) sent = event end
g_client = {getServerConnection = function() return serverConnection end}
g_server = nil
D.pending, message = true, nil
ADS_StationWasteEvent.send(station, 1, F.getQuoteSignature(S.getWasteQuote(station, player, 1)))
sent:writeStream(1, serverConnection)
g_server = {}
ADS_StationWasteEvent.emptyNew():readStream(1, connection)
assert(units[7].level == 0 and units[8].level == 5 and balance == 3)
stream, cursor = {}, 0
sent:writeStream(1, connection)
g_server = nil
ADS_StationWasteEvent.emptyNew():readStream(1, serverConnection)
assert(message == "ads_station_waste_done:+3" and not D.pending)

-- Stations of other vehicle mods (<adsServiceFluids>) share the restocking menu.
g_server, balance = {}, 0
fill(80, 40)
station["spec_ADS_TEST.adsFieldServiceSkid"] = nil
station["spec_ADS_TEST.adsServiceFluids"] = {configured = true, hasSupply = true, tanks = {[8] = 7, [9] = 8}}
signature = F.getQuoteSignature(assert(S.getWasteQuote(station, player, 1)))
siteType = "own"; refused("own workshops take no waste from other stations"); siteType = "dealer"
local ok, total = S.emptyWasteTank(station, player, 1, signature)
assert(ok and total == 8 and balance == 8 and units[7].level == 0 and units[8].level == 40)
station["spec_ADS_TEST.adsServiceFluids"].tanks = {}
assert(S.getWasteRows(station, player) == nil and S.getWasteQuote(station, player, 2) == nil, "a station without waste tanks")

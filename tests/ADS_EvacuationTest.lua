-- Exercise the authoritative move and payment with game physics mocked at the API boundary.
local function equal(actual, expected, context)
    assert(actual == expected, string.format("%s: expected %s, got %s", context, tostring(expected), tostring(actual)))
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
local config = ADS_Config.MAINTENANCE.EVACUATION
equal(config.INSTANT, false, "delayed evacuation is the default")
config.INSTANT = true

local money, moves, dirtyFlags = 1000, 0, 0
local blocked, busy, hasPermission, attached = false, false, true, false
local location, category = 0, "tractorsM"
local playerLocation = 0
local gameHour = 23.75
local farm = {farmId = 1, getBalance = function() return money end}
local dealerPoint = {sellTriggerNode = 10, vehicleShapesInRange = {}}
local workshopPoint = {sellTriggerNode = 20, vehicleShapesInRange = {}}
local ownWorkshop = {getOwnerFarmId = function() return 1 end}
local foreignWorkshop = {getOwnerFarmId = function() return 2 end}
local dealer = {spec_workshop = {sellingPoint = dealerPoint}}
local destinations = {
    {placeable = ownWorkshop, point = workshopPoint, name = "Farm Workshop"},
    {placeable = foreignWorkshop, point = {sellTriggerNode = 21}, name = "Other Farm"}
}

g_server = {}
g_i18n = {getText = function(_, key)
    return key == "ads_evacuation_refunded" and "Payment refunded. %s" or key
end}
g_farmManager = {getFarmById = function(_, id) return id == 1 and farm or nil end,
    getFarmByUserId = function(_, userId)
        return ({[1] = farm, [2] = {farmId = 2}})[userId]
    end}
Farm = {PERMISSION = {BUY_VEHICLE = "buy"}}
g_currentMission = {placeableSystem = {placeables = {dealer}}, storeSpawnPlaces = {{startX = 1000, startZ = 0}},
    getHasPlayerPermission = function() return hasPermission end,
    getIsServer = function() return true end,
    isMissionStarted = true,
    showBlinkingWarning = function(self, text) self.warning = text end,
    getFarmId = function() return 1 end,
    userManager = {getUserIdByConnection = function(_, connection) return connection.userId end},
    connectionsToPlayer = {}}
local player = {rootNode = 2}
local vehicle = {
    uniqueId = "testVehicle", rootNode = 1, size = {width = 2.9, length = 5, height = 3},
    spec_AdvancedDamageSystem = {failure = "engine"}, spec_motorized = {}, vehicleDirtyFlag = 9,
    getOwnerFarmId = function() return 1 end,
    getTotalMass = function() return 6000 end,
    getIsSynchronized = function() return true end,
    getIsInUse = function() return busy end,
    getLastSpeed = function() return 0 end,
    getIsMotorStarted = function() return false end,
    getAttachedImplements = function() return attached and {true} or {} end,
    setAbsolutePosition = function(_, x) location, moves = x, moves + 1 end,
    removeFromPhysics = function() end,
    addToPhysics = function() end,
    raiseActive = function() end,
    raiseDirtyFlags = function(_, flag) dirtyFlags = flag end
}
g_currentMission.vehicleSystem = {getVehicleByUniqueId = function(_, key) return key == vehicle.uniqueId and vehicle or nil end}
AdvancedDamageSystem = {WORKSHOP = {DEALER = 1}, getStoreCategoryNames = function() return {category} end}
ADS_PlayerWorkshop = {hasActiveWork = function() return false end}
dofile("scripts/core/workshop/ADS_Workshop.lua")
local workshop = ADS_Workshop
ADS_Workshop = {
    SITE_TYPE_MODULE = "siteType", SERVICE_PARTNERS_MODULE = "servicePartners",
    invalidateContexts = function() end,
    getAbsoluteHours = function() return gameHour end,
    getSiteTriggerNode = function(point) return point ~= nil and point.sellTriggerNode or nil end,
    getSiteKey = function(placeable) return placeable == dealer and "dealer" or "workshop" end,
    isSiteAccessibleToFarm = function() return true end,
    getSiteType = function() return AdvancedDamageSystem.WORKSHOP.DEALER end,
    isVehicleInSellingPoint = function(point) return point.vehicleShapesInRange[vehicle.rootNode] == true end,
    changeFarmBalance = function(farmId, amount)
        equal(farmId, 1, "charged farm")
        money = money + amount
        return true
    end
}
ADS_OwnWorkshop = {getFarmWorkshops = function() return destinations end}
ADS_Utils.getDistanceToVehicleBounds = function() return math.abs(location - playerLocation) end

getWorldTranslation = function(node)
    local x = ({[1] = location, [2] = playerLocation, [10] = 1000, [20] = 2000})[node]
    return x, 0, 0
end
localToWorld = function(node, x, y, z) return getWorldTranslation(node) + x, y, z end
getWorldRotation = function() return 0, 0, 0 end
getTerrainHeightAtWorldPos = function() return 0 end
getShapeWorldBoundingSphere = function(node) return getWorldTranslation(node) end
getCollisionFilterGroup = function() return 1 end
getHasTrigger = function() return false end
bit32 = {bor = function() return 1 end}
CollisionFlag = setmetatable({}, {__index = function() return 1 end})
overlapBox = function(x, _, _, _, _, _, halfWidth, _, _, callback, target)
    if callback == "onTrigger" then
        if math.abs(x - 1000) <= 4 + halfWidth then target:onTrigger(10) end
        if math.abs(x - 2000) <= 4 + halfWidth then target:onTrigger(20) end
    elseif blocked then
        target:onObstacle(30)
    end
end
raycastAll = function() end

dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/workshop/ADS_Evacuation.lua")
local options = ADS_Evacuation.getDestinations(vehicle, 1)
equal(#options, 2, "dealer and own workshop only")
equal(options[1].point, dealerPoint, "dealer is a real service trigger")
local dealerPrice = ADS_Evacuation.getPrice(vehicle, options[1])
local workshopPrice = ADS_Evacuation.getPrice(vehicle, options[2])
assert(workshopPrice > dealerPrice, "farther destination should cost more")
category = "harvesters"
assert(ADS_Evacuation.getPrice(vehicle, options[1]) > dealerPrice, "larger equipment class costs more")
category = "tractorsM"

local function request(toWorkshop, placeable, price)
    return ADS_Evacuation.evacuate(vehicle, player, 1, nil, toWorkshop, placeable, price, config.INSTANT)
end
equal(request(true, nil, dealerPrice), "destinationUnavailable", "missing workshop cannot become dealer")
equal(request(true, foreignWorkshop, workshopPrice), "destinationUnavailable", "foreign workshop")
equal(request(true, ownWorkshop, workshopPrice - 5), "priceChanged", "stale or forged price")
hasPermission = false
equal(request(false, nil, dealerPrice), "noPermission", "farm purchase permission")
hasPermission, busy = true, true
equal(request(false, nil, dealerPrice), "busy", "vehicle already in use")
busy, attached = false, true
equal(request(false, nil, dealerPrice), "attached", "attached implement")
attached, location, playerLocation = false, 1000, 1000
equal(request(false, nil, dealerPrice), "alreadyThere", "already in dealer receive area")
location, playerLocation, blocked = 0, 0, true
equal(request(true, ownWorkshop, workshopPrice), "noSpace", "blocked destination")
blocked, money = false, 10
equal(request(true, ownWorkshop, workshopPrice), "insufficientFunds", "insufficient funds")
equal(money, 10, "no charge for refused move")
equal(moves, 0, "no movement for refused requests")

money, playerLocation = 1000, 5000
equal(request(true, ownWorkshop, workshopPrice), nil, "successful move ordered from afar")
equal(location, 2000, "arrives at selected workshop")
equal(money, 1000 - workshopPrice, "exact quote charged")
equal(dirtyFlags, 9, "native vehicle transform stream dirtied")
equal(vehicle.spec_AdvancedDamageSystem.failure, "engine", "condition survives the move")
equal(request(true, ownWorkshop, workshopPrice), "alreadyThere", "cannot replay a completed request")

-- A physics move must not leave the origin counting as a destination, even
-- when both vanilla selling points still report the same vehicle shape.
workshopPoint.vehicleShapesInRange[vehicle.rootNode] = true
playerLocation = 2000
local returnPrice = ADS_Evacuation.getPrice(vehicle, options[1])
equal(request(false, nil, returnPrice), nil, "transfer from farm workshop to dealer")
dealerPoint.vehicleShapesInRange[vehicle.rootNode] = true
equal(ADS_Workshop.isVehicleInSellingPoint(workshopPoint, vehicle), true, "origin cache still lists vehicle")
equal(ADS_Evacuation.isAtDestination(vehicle, options[2]), false, "origin is available for the return trip")
equal(ADS_Evacuation.isAtDestination(vehicle, options[1]), true, "vehicle actually at the dealer")
playerLocation, money = 1000, 1000
equal(request(true, ownWorkshop, returnPrice), nil, "return to farm workshop succeeds with stale trigger cache")
playerLocation, money = 0, 1000

-- Round-trip requests (including the optional placeable) and replies through their real serializers.
Event = {new = function(mt) return setmetatable({}, mt) end}
Class = function(class) return {__index = class} end
InitEventClass = function() end
local function writer(kind)
    return function(stream, value)
        stream[#stream + 1] = {kind, value}
        return value
    end
end
local function reader(kind)
    return function(stream)
        local field = table.remove(stream, 1)
        equal(field[1], kind, "stream field type")
        return field[2]
    end
end
streamWriteInt32, streamReadInt32 = writer("int32"), reader("int32")
streamWriteUInt16, streamReadUInt16 = writer("uint16"), reader("uint16")
streamWriteBool, streamReadBool = writer("bool"), reader("bool")
streamWriteString, streamReadString = writer("string"), reader("string")
NetworkUtil = {writeNodeObject = writer("object"), readNodeObject = reader("object")}

local client = {userId = 2, getIsServer = function() return false end, getIsLocal = function() return false end,
    sendEvent = function(self, event) self.result = event end}
local server = {getIsServer = function() return true end}
g_currentMission.connectionsToPlayer[client] = player
local resultId, resultReason
ADS_EvacuationDialog = {onResult = function(id, reason) resultId, resultReason = id, reason end}
ADS_VehicleChangeStatusEvent = {sendLocalized = function() end}
local entryCalls = 0
VehicleEnterRequestEvent = {run = function() entryCalls = entryCalls + 1 end}
EnterablePassengerEnterRequestEvent = {run = VehicleEnterRequestEvent.run}
Utils = {overwrittenFunction = function(original, overwrite)
    return function(self, ...) return overwrite(self, original, ...) end
end}
dofile("scripts/events/ADS_EvacuationEvent.lua")

local stream = {}
ADS_EvacuationEvent.new(vehicle, ownWorkshop, workshopPrice, 20, true):writeStream(stream, server)
ADS_EvacuationEvent.emptyNew():readStream(stream, client)
equal(#stream, 0, "request fully decoded")
equal(client.result.reason, "noPermission", "sender farm resolved on server")

client.userId, location = 1, 0
ADS_EvacuationEvent.new(vehicle, nil, dealerPrice, 21, true):writeStream(stream, server)
ADS_EvacuationEvent.emptyNew():readStream(stream, client)
equal(#stream, 0, "dealer request without placeable fully decoded")
equal(location, 1000, "remote request delivers to dealer trigger")
client.result:writeStream(stream, client)
ADS_EvacuationResultEvent.emptyNew():readStream(stream, server)
equal(#stream, 0, "result fully decoded")
equal(resultId, 21, "result matches request")
equal(resultReason, nil, "remote move succeeded")

g_currentMission.placeableSystem.placeables = {}
local storePlace = g_currentMission.storeSpawnPlaces[1]
local storePose = {dirPerpX = 0, dirPerpZ = 1}
PlacementUtil = {
    getPlace = function() return storePlace.startX, 0.5, storePlace.startZ, storePose end,
    isInsidePlacementPlaces = function(_, x) return x == storePlace.startX end
}
MathUtil = {getYRotationFromDirection = function() return 0 end}
location = 0
equal(request(false, nil, dealerPrice), nil, "dealer falls back to shop delivery on maps without a workshop")
equal(location, storePlace.startX, "shop delivery pose used")
equal(ADS_Evacuation.isAtDestination(vehicle, ADS_Evacuation.getDestinations(vehicle, 1)[1]), true,
    "already in the shop spawn area")

g_currentMission.placeableSystem.placeables = {dealer}
config.INSTANT, location, money = false, 0, 1000
local priorMoves = moves
equal(ADS_Evacuation.evacuate(vehicle, player, 1, nil, true, ownWorkshop, workshopPrice, true),
    "modeChanged", "rejects a changed setting before charging")
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "delayed order")
equal(moves, priorMoves, "vehicle stays at its original location")
equal(money, 1000 - workshopPrice, "payment reserved up front")
local order = assert(ADS_Evacuation.getPending(vehicle))
equal(order.dueHours, 24.75, "exactly one game hour even across midnight")
equal(request(true, ownWorkshop, workshopPrice), "inProgress", "cannot place a duplicate order")

-- Round-trip the same payload used by XML and late-joining clients.
local payload = assert(ADS_WorkshopState.serializeData(order))
ADS_Evacuation.reset()
equal(ADS_Evacuation.getPending(vehicle), nil, "map unload drops local lookup")
assert(ADS_WorkshopState.applySync("evacuation", "vehicle", vehicle.uniqueId,
    ADS_WorkshopState.getModule("evacuation").version, payload))
equal(ADS_Evacuation.getPending(vehicle).dueHours, 24.75, "serialization restores the deadline")

local xmlValues = {}
local document = {}
function document:setString(key, value) xmlValues[key] = value end
function document:getString(key, default) return xmlValues[key] or default end
document.setInt, document.getInt = document.setString, document.getString
function document:hasProperty(key)
    for path in pairs(xmlValues) do
        if path == key or path:sub(1, #key + 1) == key .. "#" or path:sub(1, #key + 1) == key .. "." then
            return true
        end
    end
    return false
end
function document:save() end
function document:delete() end
XMLFile = {create = function() return document end, loadIfExists = function() return document end}
g_currentMission.missionInfo = {savegameDirectory = "test-save"}
fileExists = function() return true end
assert(ADS_WorkshopState.saveToXMLFile())
ADS_Evacuation.reset()
assert(ADS_WorkshopState.loadFromXMLFile())
local loaded = assert(ADS_Evacuation.getPending(vehicle))
equal(loaded.siteKey, "workshop", "save reload keeps the destination")
equal(loaded.dueHours, 24.75, "save reload keeps the deadline")
equal(loaded.price, workshopPrice, "save reload keeps the refundable amount")

for _, nativeEvent in ipairs({VehicleEnterRequestEvent, EnterablePassengerEnterRequestEvent}) do
    nativeEvent.run({object = vehicle}, client)
    equal(client.result.reason, "inProgress", "native ingress produces warning while pending")
end
equal(entryCalls, 0, "neither driver nor passenger gets in")

gameHour = 24.74
ADS_Evacuation.processServer()
equal(moves, priorMoves, "still waiting before due time")
ADS_EvacuationEvent.new(vehicle):writeStream(stream, server)
ADS_EvacuationEvent.emptyNew():readStream(stream, client)
equal(#stream, 0, "cancel request fully decoded")
client.result:writeStream(stream, client)
ADS_EvacuationResultEvent.emptyNew():readStream(stream, server)
equal(g_currentMission.warning, "ads_evacuation_cancelled", "refund notice")
equal(money, 1000, "full refund with no movement")
equal(ADS_Evacuation.cancel(vehicle, player, 1), "noOrder", "duplicate cancel cannot refund twice")
VehicleEnterRequestEvent.run({object = vehicle}, client)
equal(entryCalls, 1, "entry restored after cancellation")

equal(request(true, ownWorkshop, workshopPrice), "scheduled", "new order after cancellation")
gameHour = gameHour + 1
ADS_Evacuation.processServer()
equal(location, 2000, "delivered when due")
equal(money, 1000 - workshopPrice, "no second charge at delivery")
equal(ADS_Evacuation.getPending(vehicle), nil, "order cleared after delivery")

location, blocked, money = 0, true, 1000
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "space rechecked when order comes due")
gameHour = gameHour + 1
ADS_Evacuation.processServer()
equal(location, 0, "blocked workshop does not move the vehicle")
equal(money, 1000, "failed delivery refunds full payment")
equal(ADS_Evacuation.getPending(vehicle), nil, "failed delivery releases entry lock")
client.result:writeStream(stream, client)
ADS_EvacuationResultEvent.emptyNew():readStream(stream, server)
equal(g_currentMission.warning, "Payment refunded. ads_evacuation_noSpace", "refund gives the reason in a client notice")

blocked = false
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "order before workshop removal")
local removedWorkshop = table.remove(destinations, 1)
gameHour = gameHour + 1
ADS_Evacuation.processServer()
equal(money, 1000, "missing workshop refunds payment")
client.result:writeStream(stream, client)
ADS_EvacuationResultEvent.emptyNew():readStream(stream, server)
equal(g_currentMission.warning, "Payment refunded. ads_evacuation_destinationUnavailable",
    "missing workshop has a different reason from a blocked one")
table.insert(destinations, 1, removedWorkshop)

local otherClient = {userId = 2, getIsLocal = function() return false end,
    sendEvent = function() error("another farm must not receive this refund notice") end}
g_currentMission.connectionsToPlayer[otherClient] = {}
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "order before vehicle removal")
g_currentMission.vehicleSystem.getVehicleByUniqueId = function() return nil end
gameHour = gameHour + 1
ADS_Evacuation.processServer()
equal(money, 1000, "removed vehicle refunds the paying farm")
client.result:writeStream(stream, client)
ADS_EvacuationResultEvent.emptyNew():readStream(stream, server)
equal(g_currentMission.warning, "Payment refunded. ads_evacuation_vehicleUnavailable",
    "removed vehicle still notifies the paying farm")

-- The same server order moves a detached tillage implement without a motor.
dofile("scripts/core/ADS_ImplementState.lua")
vehicle.spec_AdvancedDamageSystem, vehicle.spec_motorized, vehicle.getIsMotorStarted = nil, nil, nil
vehicle.spec_AdvancedDamageSystemImplement = {implementCapabilities = {tillageProfile = "plow"}}
vehicle.getAttacherVehicle = function() return attached and vehicle or nil end
g_currentMission.vehicleSystem.getVehicleByUniqueId = function(_, id) return id == vehicle.uniqueId and vehicle or nil end
attached = true
equal(request(true, ownWorkshop, workshopPrice), "attached", "must detach the plow first")
attached = false
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "detached plow can be scheduled")
local replica = {uniqueId = "clientOnlyId", spec_AdvancedDamageSystemImplement = {serverUniqueId = vehicle.uniqueId}}
assert(ADS_Evacuation.getPending(replica) ~= nil, "client resolves the order by the implement server ID")
gameHour = gameHour + config.DELAY_HOURS
ADS_Evacuation.processServer()
equal(location, 2000, "plow arrives at the workshop")
equal(money, 1000 - workshopPrice, "plow transport uses the quoted price")

location, money = 0, 1000
vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities = {isTractorFrontLoader = true}
attached = true
equal(ADS_Evacuation.canOffer(vehicle, 1), false, "mounted loader is not a standalone recovery target")
attached = false
equal(ADS_Evacuation.canOffer(vehicle, 1), true, "detached loader can be recovered")
equal(request(true, ownWorkshop, workshopPrice), "scheduled", "detached loader accepts the ordinary recovery order")
gameHour = gameHour + config.DELAY_HOURS
ADS_Evacuation.processServer()
equal(location, 2000, "recovery delivers the detached loader itself")

-- Use the real clocks for both directions of a calendar length change.
ADS_Workshop.getAbsoluteHours = workshop.getAbsoluteHours
ADS_Workshop.getCalendarHours = workshop.getCalendarHours
dofile("scripts/events/ADS_WorkshopStateSyncEvent.lua")
local state, entry = ADS_WorkshopState, "adsWorkshops.module(0).entry(0)"
local env = {dayTime = 0}
g_currentMission.environment = env
for _, days in ipairs({1, 2}) do
    location, money = 0, 1000
    env.daysPerPeriod, env.currentDay, env.currentMonotonicDay = days, 12 * days, 40
    env.dayTime = 23.75 * 3600000
    equal(request(true, ownWorkshop, workshopPrice), "scheduled", "order before calendar change")
    local due = 41 * 24 + 0.75
    equal(ADS_Evacuation.getPending(vehicle).dueHours, due, "order uses monotonic day")
    assert(state.saveToXMLFile())
    equal(xmlValues[entry .. "#version"], 2, "deadline clock version saved")
    env.daysPerPeriod, env.currentDay, env.currentMonotonicDay = 3 - days, 12 * (3 - days) + 1, 41
    env.dayTime = 0
    ADS_Evacuation.reset()
    assert(state.loadFromXMLFile())
    ADS_Evacuation.processServer()
    equal(location, 0, "midnight did not finish a one-hour order")
    equal(ADS_Evacuation.getPending(vehicle).dueHours, due, "reloaded wait survives calendar change")
    env.dayTime = 0.75 * 3600000
    ADS_Evacuation.processServer()
    equal(location, 2000, "delivery at the original deadline")
    equal(money, 1000 - workshopPrice, "reloaded order charged only once")
end

-- The old XML record used calendar hours. The already booked wait can
-- exceed today's setting. Its converted deadline must survive reload and join.
local legacy = state.deserializeData(xmlValues[entry])
legacy.dueHours = workshop.getCalendarHours() + 2.5
xmlValues[entry], xmlValues[entry .. "#version"] = state.serializeData(legacy), 1
local due = workshop.getAbsoluteHours() + 2.5
assert(state.loadFromXMLFile())
equal(ADS_Evacuation.getPending(vehicle).dueHours, due, "version 1 retains the booked remainder")
assert(state.saveToXMLFile())
equal(xmlValues[entry .. "#version"], 2, "migration persisted")
env.currentDay = 25
assert(state.loadFromXMLFile())
state.synchronize(client)
equal(client.result.version, 2, "join sends the new clock version")
client.result:writeStream(stream, client)
ADS_Evacuation.reset()
ADS_WorkshopStateSyncEvent.emptyNew():readStream(stream, server)
equal(#stream, 0, "join order stream consumed")
equal(ADS_Evacuation.getPending(replica).dueHours, due, "join never applies the migration twice")
legacy.dueHours = workshop.getCalendarHours() - 0.25
assert(state.applySync("evacuation", "vehicle", vehicle.uniqueId, 1, state.serializeData(legacy)))
equal(ADS_Evacuation.getPending(vehicle).dueHours, workshop.getAbsoluteHours(), "overdue legacy delivery is ready")
assert(state.applySync("evacuation", "vehicle", vehicle.uniqueId, 1, state.serializeData({})))
equal(ADS_Evacuation.getPending(vehicle), nil, "legacy cancellation stays cancelled")

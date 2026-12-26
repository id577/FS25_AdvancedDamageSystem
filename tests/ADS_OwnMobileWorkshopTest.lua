-- Own mobile workshop (OWN_MOBILE): a building the farm marks with this
-- type is a second place of its own workshop. The staff or the player work
-- there with the mobile van's kit, without labor, call-out or off-hours
-- charges; the bought equipment stays in the own workshop building.
-- Run: python tests/run_tests.py ADS_OwnMobileWorkshopTest.lua

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum then value = math.max(value, minimum) end
        if maximum then value = math.min(value, maximum) end
        return value
    end
}
g_currentMission = {
    environment = {dayTime = 22 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1},
    getIsServer = function() return true end
}
g_i18n = {getText = function(_, key) return key end}
g_time = 0
addModEventListener = function() end
FarmManager = {SPECTATOR_FARM_ID = 0}
local farm = {farmId = 1}
g_farmManager = {getFarmById = function(_, farmId) return farmId == 1 and farm or nil end,
    getFarms = function() return {farm} end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")

local W, S, O, P = ADS_Workshop, ADS_WorkshopState, ADS_OwnWorkshop, ADS_PlayerWorkshop
local T = AdvancedDamageSystem.WORKSHOP
local CATEGORIES = W.WORK_CATEGORIES

function getWorldTranslation(node) return node.x, node.y, node.z end
function getShapeBoundingSphere(node) return 0, 0, 0, node.radius or 0 end

local tractor = {spec_AdvancedDamageSystem = {}, uniqueId = "tractor", rootNode = {x = 0, y = 0, z = 0},
    getOwnerFarmId = function() return 1 end}
tractor.rootVehicle = tractor
g_currentMission.nodeToObject = {shapeTractor = tractor}

-- The type: OWN pricing, MOBILE tools, no call-out.
local definition = W.getType(T.OWN_MOBILE)
equal(definition ~= nil, true, "type registered")
equal(definition.key, "OWN_MOBILE", "registry key")
equal(definition.equipmentLevel, 2, "no diagnostics bench")
equal(table.concat(W.getKitTools(definition.kit), ","), table.concat(W.getKitTools(W.getType(T.MOBILE).kit), ","),
    "the mobile van kit")
equal(definition.serviceLimits, W.getType(T.MOBILE).serviceLimits, "the mobile van service limits")
equal(O.isStaffType(T.OWN_MOBILE), true, "a place of the farm workshop")
equal(O.isStaffType(T.OWN), true, "the own workshop as well")
equal(O.isStaffType(T.MOBILE), false, "not the hired van")
equal(O.isStaffType(T.PLAYER), false, "not the player")
local isSite = false
for _, typeId in ipairs(W.getSiteTypes()) do
    if typeId == T.OWN_MOBILE then isSite = true end
end
equal(isSite, true, "a building can be marked with it")

-- A vanilla mobile workshop the farm owns is its own mobile workshop; a
-- public one is the hired mobile workshop. A workshop built as a dealer or
-- an own workshop can never become one.
local trigger = {x = 0, y = 0, z = 0, radius = 10}
local point = {mobileWorkshop = true, sellTriggerNode = trigger, vehicleShapesInRange = {}}
local vanOwner = 0
local building = {isPreplaced = true, preplacedIndex = 7, spec_workshop = {sellingPoint = point},
    getOwnerFarmId = function() return vanOwner end}
local dealerPoint = {sellTriggerNode = {x = 500, y = 0, z = 0}, vehicleShapesInRange = {}}
local dealer = {isPreplaced = true, preplacedIndex = 8, spec_workshop = {sellingPoint = dealerPoint},
    getOwnerFarmId = function() return 0 end}
g_currentMission.placeableSystem = {placeables = {building, dealer}}
equal(W.getSiteType(building, point), T.MOBILE, "a public mobile workshop is the hired one")
vanOwner = 1
equal(W.getSiteType(building, point), T.OWN_MOBILE, "an owned mobile workshop is the farm's own")
equal(W.isSiteTypeAllowed(point, T.OWN_MOBILE), true, "a mobile workshop may be the own mobile one")
equal(W.isSiteTypeAllowed(dealerPoint, T.OWN_MOBILE), false, "a dealer building may not")
equal(W.isSiteTypeAllowed({ownWorkshop = true}, T.OWN_MOBILE), false, "an own workshop building may not")
equal(S.update(W.SITE_TYPE_MODULE, W.getSiteKey(dealer), function(data) data.type = T.OWN_MOBILE end), true,
    "a stale record on a dealer building")
equal(W.getSiteType(dealer, dealerPoint), T.DEALER, "is ignored")

-- Outside the area.
equal(O.getSite(tractor), nil, "outside")
equal(P.getLocation(tractor), P.LOCATIONS.FIELD, "player location outside")
local resolved, reason = W.resolveRequestedType(tractor, T.OWN_MOBILE)
equal(resolved, nil, "staff order outside refused")
equal(reason, "ownMobileWorkshopNotInZone", "refusal reason")

-- Inside the area.
point.vehicleShapesInRange = {shapeTractor = true}
g_time = 2000
local site, siteType = O.getSite(tractor)
equal(site, point, "site found")
equal(siteType, T.OWN_MOBILE, "site kind")
equal(O.getSiteWorkshopType(tractor), T.OWN_MOBILE, "site workshop type")
equal(O.isVehicleAtSite(tractor, T.OWN_MOBILE), true, "at the mobile site")
equal(O.isVehicleAtSite(tractor, T.OWN), false, "not in the building")
equal(P.getLocation(tractor), P.LOCATIONS.MOBILE_WORKSHOP, "player location")
equal(P.getPartsRadius(tractor), 30, "parts around the van like around the workshop")
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), T.OWN_MOBILE, "staff order at the van")
resolved, reason = W.resolveRequestedType(tractor, T.OWN)
equal(resolved, nil, "the building's staff order refused at the van")
equal(reason, "ownWorkshopNotInZone", "the building's staff works in the building")
equal(W.resolveRequestedType(tractor, T.PLAYER), T.PLAYER, "the player works anywhere")
local playerCtx = W.getContext(T.PLAYER, tractor)
local badges = W.collectBadges(playerCtx, tractor)
equal(badges[1].text, "ads_ws_badge_player_location_mobile", "player location badge")

-- No charges besides parts and materials, even at night.
local ownMobileCtx = W.getContext(T.OWN_MOBILE, tractor)
equal(W.getValue(ownMobileCtx, "laborRatePerHour"), 0, "no labor rate")
equal(W.getValue(ownMobileCtx, "laborPriceMultiplier"), 0, "no labor price")
equal(W.hasFeature(ownMobileCtx, ADS_MobileWorkshop.FIELD_SERVICE_FEATURE), false, "no call-out or off-hours")
equal(W.hasFeature(ownMobileCtx, ADS_MobileWorkshop.QUICK_FIX_FEATURE), false, "no hired quick fix")
equal(ADS_MobileWorkshop.isQuickFixOffered(ownMobileCtx), false, "the own van does not offer a quick fix")
equal(W.hasFeature(ownMobileCtx, O.FREE_LABOR_FEATURE), true, "free labor")
local freeLabor = false
for _, badge in ipairs(W.collectBadges(ownMobileCtx, tractor, 10)) do
    if badge.text == "ads_ws_badge_own_free_labor" then freeLabor = true end
end
equal(freeLabor, true, "free labor badge")

-- Tools: the van kit, never the bought equipment of the building.
equal(S.update(O.STATE_MODULE, 1, function(data)
    data.staff = {}
    data.equipment = {crane = true, lift = true, diagnosticBench = true}
end), true, "the building has a crane, a lift and a bench")
W.invalidateContexts()
ownMobileCtx = W.getContext(T.OWN_MOBILE, tractor)
playerCtx = W.getContext(T.PLAYER, tractor)
for _, ctx in ipairs({ownMobileCtx, playerCtx}) do
    equal(W.hasToolAt(ctx, tractor, "lightCrane"), true, "loader crane of the van")
    equal(W.hasToolAt(ctx, tractor, "welding"), true, "welder of the van")
    equal(W.hasToolAt(ctx, tractor, "heavyCrane"), false, "no workshop crane at the van")
    equal(W.hasToolAt(ctx, tractor, "lift"), false, "no lift at the van")
    equal(W.hasToolAt(ctx, tractor, "bench"), false, "no test bench at the van")
end
equal(W.getEquipmentLevelAt(playerCtx, tractor), 2, "the player works at the van's level")
equal(W.hasToolAt(W.getContext(T.OWN, tractor), tractor, "heavyCrane"), true,
    "the building's staff keeps its crane")
equal(W.typeKitHasTool(T.OWN_MOBILE, W.TOOLS.HEAVY_CRANE), false, "the mobile type itself has no heavy crane")

-- Work access: the staff is needed, the van decides the tools.
local fluid = {category = CATEGORIES.FLUID, serviceClass = "service"}
local ok, why = W.checkProcedure(ownMobileCtx, tractor, {}, fluid)
equal(ok, false, "nothing without staff")
equal(why, "ownNeedsStaff", "a mechanic is needed")
S.update(O.STATE_MODULE, 1, function(data) data.staff = {mechanic = 1} end)
W.invalidateContexts()
ownMobileCtx = W.getContext(T.OWN_MOBILE, tractor)
equal(W.checkProcedure(ownMobileCtx, tractor, {}, fluid), true, "the mechanic works at the van")
local craneWork = {category = CATEGORIES.COMPONENT_REPLACEMENT, tools = {"lightCrane", "welding"},
    serviceClass = "field", operation = "replacement"}
local heavyWork = {category = CATEGORIES.COMPONENT_REPLACEMENT, tools = {"heavyCrane"},
    serviceClass = "shop", operation = "replacement"}
equal(W.checkProcedure(ownMobileCtx, tractor, {}, craneWork), true, "loader crane work at the van")
equal(W.checkProcedure(playerCtx, tractor, {}, craneWork), true, "the player as well, without staff")
ok, why = W.checkProcedure(ownMobileCtx, tractor, {}, heavyWork)
equal(ok, false, "engine out needs the building")
equal(why, "workshopToolMissing", "named as the missing tool")
ok, why = W.checkProcedure(playerCtx, tractor, {}, heavyWork)
equal(ok, false, "the player as well")
equal(why, "workshopToolMissing", "player refusal names the tool")
local complete = {category = CATEGORIES.INSPECTION, equipmentLevel = 3, serviceClass = "inspection",
    operation = "inspection:" .. tostring(ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS)}
equal(W.checkProcedure(ownMobileCtx, tractor, {}, complete), false, "no complete inspection at the van")
ok, why = W.checkProcedure(playerCtx, tractor, {}, complete)
equal(ok, false, "nor by the player there")
equal(why, "playerWorkshopRequired", "player refusal reason")

-- The bought equipment counts in the building only.
equal(O.contextHasEquipment(W.getContext(T.OWN, tractor), O.EQUIPMENT.PAINT_BOOTH), false,
    "the building has no paint booth")
equal(O.contextHasEquipment(ownMobileCtx, O.EQUIPMENT.PAINT_BOOTH), true, "the van brings its own place")

print("ADS_OwnMobileWorkshop: type, site, location, charges, tools and staff passed")

-- A workshop carried by a vehicle (the toolbox of FS25_MobileServiceKit: a
-- VehicleSellingPoint in a mod specialization) is a site as well. An owned
-- one is the own mobile workshop; it has no site key, so no override.
point.vehicleShapesInRange = {}
local toolPoint = {ownWorkshop = true, mobileWorkshop = true, sellTriggerNode = {x = 0, y = 0, z = 0, radius = 3},
    vehicleShapesInRange = {shapeTractor = true}}
local toolbox = {rootNode = {x = 0, y = 0, z = 0}, getOwnerFarmId = function() return 1 end,
    ["spec_FS25_MobileServiceKit.vehicleWorkshop"] = {sellingPoint = toolPoint}}
g_currentMission.vehicleSystem = {vehicles = {toolbox, tractor}}
g_time = g_time + 2000
local siteOwner, sitePoint = W.getWorkshopSite(tractor)
equal(siteOwner, toolbox, "the toolbox is found as a site")
equal(sitePoint, toolPoint, "with its own selling point")
equal(W.isVehicleSite(toolbox), true, "a carried workshop")
equal(W.getSiteKey(toolbox), nil, "no site key for a moving workshop")
equal(W.getSiteType(toolbox, toolPoint), T.OWN_MOBILE, "an owned toolbox is the own mobile workshop")
equal(W.detectWorkshopType({owner = toolPoint, isMobileWorkshop = true, isOwnWorkshop = true}), T.OWN_MOBILE,
    "the vanilla menu of the toolbox opens the own mobile workshop")
equal(O.getSite(tractor), toolPoint, "the farm workshop works at the toolbox")
equal(P.getLocation(tractor), P.LOCATIONS.MOBILE_WORKSHOP, "the player works with the van kit there")
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), T.OWN_MOBILE, "staff order at the toolbox")
-- The service trailer of FS25_FST99Service carries its own workshop object
-- (no selling point, no flags, a vehicle trigger): still the farm's own
-- mobile workshop when the farm owns it; a public one is the hired one.
toolPoint.vehicleShapesInRange = {}
local trailerWorkshop = {vehicleTrigger = {x = 0, y = 0, z = 0, radius = 4},
    vehicleShapesInRange = {shapeTractor = true}}
local trailerOwner = 1
local trailer = {rootNode = {x = 0, y = 0, z = 0}, getOwnerFarmId = function() return trailerOwner end,
    ["spec_FS25_FST99Service.serviceVehicle"] = {workshop = trailerWorkshop}}
trailerWorkshop.vehicle = trailer
g_currentMission.vehicleSystem = {vehicles = {toolbox, trailer, tractor}}
g_time = g_time + 2000
siteOwner, sitePoint = W.getWorkshopSite(tractor)
equal(siteOwner, trailer, "the service trailer is found as a site")
equal(sitePoint, trailerWorkshop, "with its own workshop object")
equal(W.getSiteType(trailer, trailerWorkshop), T.OWN_MOBILE, "an owned trailer is the own mobile workshop")
equal(W.detectWorkshopType({owner = trailerWorkshop, isMobileWorkshop = true, isOwnWorkshop = true}), T.OWN_MOBILE,
    "the trailer menu opens the own mobile workshop")
equal(O.getSite(tractor), trailerWorkshop, "the farm workshop works at the trailer")
equal(O.getSiteDistance(trailerWorkshop, 10, 0, 0), 6, "parts measured from the trailer trigger")
trailerOwner = 0
equal(W.getSiteType(trailer, trailerWorkshop), T.MOBILE, "a public carried workshop is the hired one")
g_currentMission.vehicleSystem = nil
trailerWorkshop.vehicleShapesInRange = {}
g_time = g_time + 2000

-- The skid uses a live service area and checks crane readiness separately.
-- Keep the same contexts while moving, transferring or folding the station.
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
-- Exercise the Daily through the actual station registry and repair
-- resolver before replacing the registry with the multi-skid fixture below.
do
    dofile("scripts/items/ADS_FieldServiceSkid.lua")
    local station = ADS_FieldServiceSkid
    local spec = {isDaily = true, craneType = 1, craneDeployed = false, craneProgress = 0, craneReady = false}
    local speed = 0
    local daily = {
        ["spec_ADS_TEST.adsFieldServiceSkid"] = spec, spec_AdvancedDamageSystem = {},
        spec_handToolHolders = {handToolHolders = {}}, isServer = true,
        rootNode = {x = 5, y = 0, z = 0}, getOwnerFarmId = function() return 1 end,
        getLastSpeed = function() return speed end, raiseDirtyFlags = function() end, raiseActive = function() end
    }
    daily.rootVehicle = daily
    g_currentMission.vehicleSystem = {vehicles = {tractor, daily}}
    ADS_MobileServiceWorkshop.onRegistered(daily)
    ADS_ServiceFluids.onRegistered(daily)
    local player, staff = W.getContext(T.PLAYER, tractor), W.getContext(T.OWN_MOBILE, tractor)
    local half = ADS_Config.FIELD_SERVICE_SKID.DAILY_CRANE_DURATION_MS / 2
    equal(W.getWorkshopSite(tractor), daily, "Daily registered as a workshop")
    equal(P.getLocation(tractor), P.LOCATIONS.MOBILE_WORKSHOP, "Daily provides manual service")
    local function checkDailyKit(light, heavy, label)
        for _, ctx in ipairs({player, staff}) do
            for _, tool in ipairs({W.TOOLS.JACK, W.TOOLS.WELDING, W.TOOLS.SCANNER}) do
                equal(W.hasToolAt(ctx, tractor, tool), true, label .. " provides " .. tool)
            end
            equal(W.hasToolAt(ctx, tractor, W.TOOLS.LIGHT_CRANE), light, label .. " light-crane work")
            equal(W.hasToolAt(ctx, tractor, W.TOOLS.HEAVY_CRANE), heavy, label .. " heavy-crane work")
        end
    end
    checkDailyKit(false, false, "stowed Daily")
    spec.craneDeployed = true
    station.onUpdate(daily, half)
    checkDailyKit(false, false, "deploying Daily")
    station.onUpdate(daily, half)
    checkDailyKit(true, false, "deployed light Daily")
    speed = 5
    station.onUpdate(daily, half)
    equal(W.hasToolAt(player, tractor, W.TOOLS.LIGHT_CRANE), false, "moving Daily loses manual crane access")
    equal(W.hasToolAt(staff, tractor, W.TOOLS.LIGHT_CRANE), false, "moving Daily loses staff crane access")
    speed = 0
    station.onUpdate(daily, half)
    W.invalidateFieldServiceSkidSites()
    checkDailyKit(false, false, "stopped Daily awaiting redeployment")
    spec.craneType = 2
    checkDailyKit(false, false, "Daily without a crane")
    spec.craneType = 3
    checkDailyKit(false, false, "stowed heavy Daily")
    spec.craneDeployed, spec.craneProgress, spec.craneReady = true, 1, true
    checkDailyKit(true, true, "deployed heavy Daily")
    station.getWorkshopStations()[daily] = nil
    W.invalidateFieldServiceSkidSites()
    equal(W.hasToolAt(player, tractor, W.TOOLS.HEAVY_CRANE), false, "removed Daily loses manual heavy-crane access")
    equal(W.hasToolAt(staff, tractor, W.TOOLS.HEAVY_CRANE), false, "removed Daily loses staff heavy-crane access")
end
local stationFarmId, craneDeployed, craneStationary = 1, false, true
local skid = {rootNode = {x = 0, y = 0, z = 0}, getOwnerFarmId = function() return stationFarmId end}
local skids = {[skid] = true}
ADS_FieldServiceSkid = {
    getWorkshopStations = function() return skids end,
    isWorkshopActive = function(station) return skids[station] and craneStationary end,
    isWorkshopCraneReady = function(station) return (station ~= skid or craneDeployed) and craneStationary end
}
g_currentMission.vehicleSystem = {vehicles = {tractor, skid}}
W.invalidateFieldServiceSkidSites()
local radius = ADS_Config.FIELD_SERVICE_SKID.WORKSHOP_RADIUS
tractor.size = {width = 2, length = 4, height = 3}
tractor.rootNode.z = radius + 1
local fieldCtx = W.getContext(T.PLAYER, tractor)
equal(P.getLocation(tractor), P.LOCATIONS.MOBILE_WORKSHOP, "folded skid provides the mobile workshop")
for _, tool in ipairs({W.TOOLS.JACK, W.TOOLS.WELDING, W.TOOLS.SCANNER}) do
    equal(W.hasToolAt(fieldCtx, tractor, tool), true, "parked skid provides " .. tool .. " before deployment")
    equal(W.hasToolAt(ownMobileCtx, tractor, tool), true, "staff have " .. tool .. " before deployment")
end
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "folded skid provides no crane")
equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "staff also need to deploy the crane")
local quickFix = {type = ADS_Maintenance.PROCEDURE_TYPES.QUICK_FIX_COMPONENT, targetId = "radiator"}
local previousComponents = ADS_Components
local fault = {componentId = quickFix.targetId, breakdownProgress = 0.5, isVisible = false}
tractor.getActiveBreakdowns = function() return {fault = fault} end
ADS_Components = {
    getComponentDefinition = function()
        return {workshop = {quickFixAllowed = true, priceRatio = 0.1, laborHours = {repair = 1}}}
    end,
    getComponentState = function() return {resource = 0.8} end,
    getConfiguredVehiclePrice = function() return 100000 end
}
equal(ADS_MobileWorkshop.isQuickFixOffered(ownMobileCtx), true, "staff offer a quick fix with the crane folded")
equal(ADS_MobileWorkshop.isQuickFixOffered(fieldCtx), false, "self-service does not offer a quick fix")
local quickFixQuote = ADS_Maintenance.quoteProcedure(tractor, quickFix, ownMobileCtx)
equal(quickFixQuote.reason, "quickFixNoFault", "own mobile staff also require a visible fault")
fault.isVisible = true
quickFixQuote = ADS_Maintenance.quoteProcedure(tractor, quickFix, ownMobileCtx)
equal(quickFixQuote.allowed, true, "staff can quote a quick fix")
equal(quickFixQuote.price, 0, "the own staff's quick fix keeps the usual free labor")
equal(ADS_MobileWorkshop.getArrivalHours(ownMobileCtx, tractor), 0, "own staff have no call-out delay")
S.update(O.STATE_MODULE, 1, function(data) data.staff = {} end)
quickFixQuote = ADS_Maintenance.quoteProcedure(tractor, quickFix, ownMobileCtx)
equal(quickFixQuote.allowed, false, "quick fix requires staff")
equal(quickFixQuote.reason, "ownNeedsStaff", "standard staff validation applies")
S.update(O.STATE_MODULE, 1, function(data) data.staff = {mechanic = 1} end)
craneDeployed = true
siteOwner, sitePoint = W.getWorkshopSite(tractor)
equal(siteOwner, skid, "the deployed skid serves the vehicle body inside its radius")
equal(W.getWorkshopSite(tractor, sitePoint), skid, "the dialog resolves the exact deployed skid")
equal(W.getSiteType(skid, sitePoint), T.OWN_MOBILE, "the skid uses the own mobile workshop")
equal(W.getSiteKey(skid), nil, "the skid has no fixed site key")
equal(W.isVehicleInSellingPoint(sitePoint, skid), false, "the skid does not service itself")
equal(O.getSite(tractor), sitePoint, "existing player and staff discover the skid")
equal(O.getSite(tractor, 2), nil, "another farm has no use of the skid")
equal(P.getLocation(tractor), P.LOCATIONS.MOBILE_WORKSHOP, "player uses the mobile workshop")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), true, "radial work has the mobile crane")
equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), true, "staff have the crane after deployment")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "the skid cannot replace an overhead crane")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.MACHINING), false, "crane cannot substitute for machining")
equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "the van staff kit stays unchanged")
stationFarmId = 2
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "another farm's crane is unavailable")
equal(ADS_MobileWorkshop.isQuickFixOffered(ownMobileCtx), false, "another farm's staff option is unavailable")
stationFarmId = 1
W.invalidateFieldServiceSkidSites()
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.SCANNER), true, "radial work has the rest of the mobile kit")
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), T.OWN_MOBILE, "staff orders are accepted at the skid")
equal(O.getSiteDistance(sitePoint, radius + 2, 0, 0), 2, "physical parts use the skid service area")
skid.rootNode.y = 2
equal(W.isVehicleInSellingPoint(sitePoint, tractor), true, "pickup bed is within body height")
skid.rootNode.y = radius + tractor.size.height + 1
equal(W.isVehicleInSellingPoint(sitePoint, tractor), false, "a vehicle far below a bridge is out of range")
skid.rootNode.y = 0

local implement = {rootVehicle = tractor, rootNode = {x = 0, y = 0, z = radius + 4},
    size = {width = 2, length = 4}, getOwnerFarmId = tractor.getOwnerFarmId}
equal(W.isVehicleInSellingPoint(sitePoint, implement), false, "implement outside the skid area")
implement.rootNode.z = radius
equal(O.getSite(implement), sitePoint, "an attached implement can be inside the skid area")

tractor.rootNode.z = radius + 3
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), nil, "vehicle leaving the skid area loses access")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "wrench loses crane beyond service radius")
equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "staff lose crane beyond service radius")
equal(ADS_MobileWorkshop.isQuickFixOffered(ownMobileCtx), false, "quick fix is limited to the skid's service radius")
tractor.rootNode.z = 0
W.invalidateFieldServiceSkidSites()
equal(O.getSite(tractor), sitePoint, "the same skid point is retained across updates")
craneStationary = false
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), nil, "a moving skid cannot accept staff orders")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "a moving skid provides no crane")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.WELDING), false, "a moving skid provides no welding")
quickFixQuote = ADS_Maintenance.quoteProcedure(tractor, quickFix, ownMobileCtx)
equal(quickFixQuote.allowed, false, "the server quote rejects quick fix after the skid moves")
equal(quickFixQuote.reason, "workshopFeatureMissing", "the quick fix is unavailable at the current workshop")
craneStationary = true
W.invalidateFieldServiceSkidSites()
equal(O.getSite(tractor), sitePoint, "the deployed skid is available when it stops")
craneDeployed = false
equal(W.getWorkshopSite(tractor, sitePoint), skid, "folding keeps an open dialog's point")
equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "folding removes the player's light crane")
equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "folding removes the staff's light crane")
equal(W.resolveRequestedType(tractor, T.OWN_MOBILE), T.OWN_MOBILE, "folding preserves staff order access")
equal(ADS_MobileWorkshop.isQuickFixOffered(ownMobileCtx), true, "folding preserves quick fix")
equal(O.getSiteDistance(sitePoint, 0, 0, 0), 0, "the folded skid retains its service area")
do
    -- Keep the folded station selected while a second pickup enters the area.
    local otherFarm, heavyReady = 1, false
    local other = {rootNode = {x = 0, y = 0, z = radius}, getOwnerFarmId = function() return otherFarm end}
    skids[other] = true
    ADS_FieldServiceSkid.isWorkshopHeavyCraneReady = function(station) return station == other and heavyReady end
    equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), true, "second deployed crane serves the player")
    equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), true, "second deployed crane serves staff")
    equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "the other light crane cannot do heavy work")
    equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "staff also need the heavy crane")

    local maintenance = ADS_Maintenance
    local procedure = {type = "testHeavyCrane", targetId = "engine"}
    maintenance.registerProcedureType(procedure.type, {
        getRequirements = function() return heavyWork end,
        quote = function() return {price = 100, duration = 1000} end
    })
    heavyReady = true
    for _, ctx in ipairs({fieldCtx, ownMobileCtx}) do
        equal(W.hasToolAt(ctx, tractor, W.TOOLS.HEAVY_CRANE), true, "overlapping heavy crane is available")
        equal(W.hasToolAt(ctx, tractor, W.TOOLS.LIFT), false, "a heavy crane cannot substitute for a lift")
        equal(maintenance.quoteProcedure(tractor, procedure, ctx).allowed, true, "the heavy work can be quoted")
    end
    equal(W.hasToolAt(W.getContext(T.MOBILE, tractor), tractor, W.TOOLS.HEAVY_CRANE), false,
        "the hired mobile workshop gets no heavy crane")

    -- Check the server entry point after a draft was quoted with a ready crane.
    heavyReady = false
    local spec = tractor.spec_AdvancedDamageSystem
    local previousState, previousServer = spec.currentState, tractor.isServer
    local previousDayTime = g_currentMission.environment.dayTime
    g_currentMission.environment.dayTime = 10 * 3600000
    tractor.isServer = true
    spec.currentState = AdvancedDamageSystem.STATUS.READY
    spec.workOrder = {
        status = maintenance.WORK_ORDER_STATUS.DRAFT, workshopType = T.OWN_MOBILE,
        options = {}, procedures = {procedure}
    }
    local started, reason = maintenance.startWorkOrder(tractor, 100)
    equal(started, false, "the server cannot start heavy work after folding")
    equal(reason, "workshopToolMissing", "the server rechecks heavy crane readiness")
    spec.workOrder, spec.currentState, tractor.isServer = nil, previousState, previousServer
    g_currentMission.environment.dayTime = previousDayTime
    maintenance.unregisterProcedureType(procedure.type)

    heavyReady = true
    otherFarm = 2
    equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "cannot borrow another farm's crane")
    equal(W.hasToolAt(fieldCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "cannot borrow another farm's heavy crane")
    otherFarm, other.rootNode.z = 1, radius + 3
    equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.LIGHT_CRANE), false, "second crane must be in range")
    equal(W.hasToolAt(ownMobileCtx, tractor, W.TOOLS.HEAVY_CRANE), false, "heavy crane must be in range as well")
    skids[other] = nil
end
stationFarmId = FarmManager.SPECTATOR_FARM_ID
W.invalidateFieldServiceSkidSites()
equal(O.getSite(tractor), nil, "an unowned skid does not become public")
stationFarmId = 1
W.invalidateFieldServiceSkidSites()
equal(O.getSite(tractor), sitePoint, "the own skid is available again")
skids[skid] = nil
equal(O.getSite(tractor), nil, "a removed skid cannot provide cached workshop access")
ADS_Components, tractor.getActiveBreakdowns = previousComponents, nil
ADS_FieldServiceSkid = nil
g_currentMission.vehicleSystem = nil
W.invalidateFieldServiceSkidSites()

-- ==========================================================
--               NO BAYS, ONE PLACE PER PERSON
-- ==========================================================

g_currentMission.environment.dayTime = 10 * 3600000
W.invalidateContexts()
local RUNNING = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING
-- Two works of the staff: a mechanic's and a diagnostician's.
local getHandler = ADS_Maintenance.getProcedureTypeHandler
ADS_Maintenance.getProcedureTypeHandler = function(typeId)
    if typeId == "testMechanic" then
        return {getRequirements = function() return {serviceClass = "service", trade = W.TRADES.MECHANICAL} end}
    elseif typeId == "testDiagnostics" then
        return {getRequirements = function() return {serviceClass = "service", operation = "repair",
            trade = W.TRADES.ELECTRICAL} end}
    end
    return getHandler(typeId)
end
local function newJob(uniqueId, workshopType, procedureType)
    local vehicle = {spec_AdvancedDamageSystem = {}, uniqueId = uniqueId, isServer = true,
        rootNode = {x = 0, y = 0, z = 0}, getOwnerFarmId = function() return 1 end}
    vehicle.rootVehicle = vehicle
    vehicle.spec_AdvancedDamageSystem.workOrder = {id = 1, status = RUNNING, workshopType = workshopType,
        procedures = {{type = procedureType, duration = 3600000, remainingTime = 3600000}}}
    return vehicle
end
local function progress(vehicle)
    local workOrder = vehicle.spec_AdvancedDamageSystem.workOrder
    local ok, reason, hold = W.canProgressWorkOrder(W.getContext(workOrder.workshopType, vehicle), vehicle, workOrder)
    workOrder.hold = ok and nil or hold
    return ok, reason, hold ~= nil and hold.labelKey or nil
end
S.update(O.STATE_MODULE, 1, function(data)
    data.staff = {mechanic = 1, diagnostician = 1}
    data.bays = {}
    data.crew = nil
end)
W.invalidateContexts()
local van = newJob("van", T.OWN_MOBILE, "testMechanic")
local secondVan = newJob("secondVan", T.OWN_MOBILE, "testMechanic")
local shop = newJob("shop", T.OWN, "testMechanic")
local shopDiagnostics = newJob("shopDiagnostics", T.OWN, "testDiagnostics")
ADS_Main = {vehicles = {van = van, secondVan = secondVan, shop = shop, shopDiagnostics = shopDiagnostics}}

-- The van has no bays: a full building does not hold it.
S.update(O.STATE_MODULE, 1, function(data) data.bays = {"shop"} end)
equal(O.getBayWaitHours(W.getContext(T.OWN_MOBILE, van), van), 0, "no bay wait at the van")
W.emit(W.EVENTS.WORK_ORDER_STARTED, W.getContext(T.OWN_MOBILE, van), van, van.spec_AdvancedDamageSystem.workOrder)
equal(#O.getRecord(1).bays, 1, "a van order takes no bay")
equal(O.getRecord(1).orderParts.van ~= nil, true, "but keeps its parts source")
local hasBayBadge = false
for _, badge in ipairs(W.collectBadges(W.getContext(T.OWN_MOBILE, van), van, 10)) do
    if badge.text == "ads_ws_badge_own_bays" then hasBayBadge = true end
end
equal(hasBayBadge, false, "no bay badge at the van")

-- The van takes the mechanic first; the building waits and says where he is.
equal(progress(van), true, "the van starts")
equal(O.getRecord(1).crew.mechanic, "van", "the mechanic is at the van")
equal(O.getStaffActivity(1, "mechanic"), "van", "the API says where the mechanic works")
equal(O.getStaffActivity(2, "mechanic"), nil, "another farm's mechanic is not working")
local ok, why, label = progress(shop)
equal(ok, false, "the building waits for the mechanic")
equal(why, O.CREW_HOLD_REASON, "crew reason")
equal(label, "ads_ws_hold_crew_mechanic_mobile", "the mechanic is busy at the own mobile workshop")
equal(progress(shopDiagnostics), true, "the diagnostician works in the building meanwhile")
ok, why, label = progress(secondVan)
equal(ok, false, "a second van waits as well")
equal(label, "ads_ws_hold_crew_mechanic_mobile", "the mechanic is at the other van")
equal(progress(van), true, "the van keeps him")

-- The van order finishes: the mechanic is free, the building takes him.
van.spec_AdvancedDamageSystem.workOrder.status = ADS_Maintenance.WORK_ORDER_STATUS.COMPLETED
O.processServer()
equal(O.getRecord(1).crew.mechanic, nil, "the server frees the mechanic")
equal(O.getStaffActivity(1, "mechanic"), nil, "the API says the mechanic is free")
equal(progress(shop), true, "the building gets the mechanic")
equal(O.getRecord(1).crew.mechanic, O.CREW_BUILDING, "the mechanic is in the building")
equal(O.getStaffActivity(1, "mechanic"), O.CREW_BUILDING, "the API says the building has him")
ok, why, label = progress(secondVan)
equal(ok, false, "the van waits now")
equal(label, "ads_ws_hold_crew_mechanic_own", "the mechanic is busy in the own workshop")
-- An order held for another reason does not keep the person.
shop.spec_AdvancedDamageSystem.workOrder.hold = {labelKey = "ads_ws_hold_own_bay"}
O.processServer()
equal(progress(secondVan), true, "a held building order lets the van have him")
ADS_Maintenance.getProcedureTypeHandler = getHandler
print("ADS_OwnMobileWorkshop: no bays and one place per person passed")

-- Self-service workshop type (WORKSHOP.TYPES.PLAYER) and
-- scripts/core/workshop/ADS_PlayerWorkshop.lua: pricing, equipment, real
-- time, access rules, badges and the not-yet-submittable state.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_PlayerWorkshopTest.lua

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
    environment = {dayTime = 2 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1}
}
g_i18n = {getText = function(_, key) return key end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")

local W = ADS_Workshop
local PLAYER = AdvancedDamageSystem.WORKSHOP.PLAYER
local DEALER = AdvancedDamageSystem.WORKSHOP.DEALER
local CATEGORIES = W.WORK_CATEGORIES

-- ==========================================================
--                      TYPE AND PRICING
-- ==========================================================

equal(W.getTypeKey(PLAYER), "PLAYER", "self-service type registered")
equal(W.getTypes()[3].key, "OWN", "existing type order kept")
local ctx = W.getContext(PLAYER, nil)
equal(W.getLaborRate(ctx), 0, "no labor rate")
equal(W.getLaborMultiplier(ctx, CATEGORIES.COMPONENT_REPLACEMENT), 0, "no component labor")
equal(W.getPartMultiplier(ctx, CATEGORIES.COMPONENT_REPLACEMENT), 0, "part paid by its parts box")
equal(W.getMaterialMultiplier(ctx, CATEGORIES.FLUID), 0, "nothing charged at the start (boxed parts are paid when bought)")
equal(W.getSuppliesMultiplier(ctx), 0, "no shop supplies")
equal(W.getPriceMultiplier(ctx, CATEGORIES.INSPECTION), 0, "own inspection is free")
equal(W.getEquipmentLevel(ctx), 1, "field kit")
equal(W.isOpen(ctx), true, "the player works around the clock")
equal(W.isConsumableOffered(ctx, "oilFilter"), false, "filters changed by hand at the vehicle")
equal(W.isConsumableOffered(ctx, "motorOil"), false, "oil changed with its own items, not here")
equal(W.isConsumableOffered(ctx, "battery"), false, "battery changed by hand")
equal(W.isConsumableOffered(W.getContext(DEALER, nil), "motorOil"), true, "other types service everything")
equal(W.offersServicePackages(ctx), false, "no service packages")
equal(W.offersServicePackages(DEALER), true, "dealer service packages")
equal(W.allowsQualityChoice(ctx), false, "quality of the part at hand")
equal(W.allowsQualityChoice(DEALER), true, "dealer quality choice")

-- ==========================================================
--                         REAL TIME
-- ==========================================================

equal(W.getRealSecondsPerWorkHour(ctx), 60, "one norm hour takes a real minute")
equal(W.getRealSecondsPerWorkHour(W.getContext(DEALER, nil)), 0, "other types run on the game clock")
ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.SECONDS_PER_NORM_HOUR = 90
ADS_Config.notifyConfigValuesChanged()
ctx = W.getContext(PLAYER, nil)
equal(W.getRealSecondsPerWorkHour(ctx), 90, "the setting reaches the context")

-- ==========================================================
--                       ACCESS RULES
-- ==========================================================

local ok, reason = W.checkProcedure(ctx, nil, {}, {category = CATEGORIES.COMPONENT_REPAIR, equipmentLevel = 2})
equal(ok, false, "workshop work refused in the field")
equal(reason, "playerWorkshopRequired", "named as a workshop need")
ok, reason = W.checkProcedure(ctx, nil,
    {type = ADS_Maintenance.PROCEDURE_TYPES.INSTALL_COMPONENT, targetId = "radiator"},
    {category = CATEGORIES.COMPONENT_REPLACEMENT, equipmentLevel = 1, parts = {componentId = "radiator", tier = "OEM", quantity = 1}})
equal(reason, "playerPartRequired", "installation needs its spare part")
equal(W.checkProcedure(ctx, nil, {}, {category = CATEGORIES.COMPONENT_REPAIR, equipmentLevel = 1}), true,
    "field repair allowed")
equal(select(2, W.checkProcedure(ctx, nil, {targetId = "motorOil"}, {category = CATEGORIES.FLUID})),
    "workshopConsumableNotOffered", "oil change refused")
equal(select(2, W.checkProcedure(ctx, nil, {targetId = "fuelFilter"}, {category = CATEGORIES.CONSUMABLE})),
    "workshopConsumableNotOffered", "filter change refused: done by hand at the vehicle")
local dealer = W.getContext(DEALER, nil)
equal(W.checkProcedure(dealer, nil, {}, {category = CATEGORIES.COMPONENT_REPLACEMENT, equipmentLevel = 2}), true,
    "other types unaffected")

-- ==========================================================
--                     ORDERS AND BADGES
-- ==========================================================

equal(W.isSubmittable(PLAYER), true, "self-service orders accepted (B4)")
equal(W.isSubmittable(DEALER), true, "other types accept orders")
equal(W.resolveRequestedType(nil, PLAYER), PLAYER, "server accepts a self-service order")
equal(W.resolveRequestedType(nil, DEALER), DEALER, "dealer orders accepted")
-- A started self-service order waits for its work session (B5 runs it).
local waiting, waitingReason, hold = W.canProgressWorkOrder(ctx, nil, {})
equal(waiting, false, "self-service order waits without a session")
equal(waitingReason, "playerWorkWaiting", "waiting reason")
equal(hold.labelKey, "ads_ws_hold_player_work", "waiting label")
local _, dealerReason = W.canProgressWorkOrder(W.getContext(DEALER, nil), nil, {})
equal(dealerReason ~= "playerWorkWaiting", true, "other types unaffected by the wait")

local badges = W.collectBadges(ctx, nil)
equal(#badges, 2, "location and worker badges only")
equal(badges[1].text, "ads_ws_badge_player_location_field", "location first: the field")
equal(badges[2].id, "playerWorker", "worker badge")
for _, badge in ipairs(W.collectBadges(dealer, nil)) do
    equal(badge.id ~= "playerWorker" and badge.id ~= "playerLocation", true, "no self-service badges elsewhere")
end

-- ==========================================================
--                     WORK AT A VEHICLE
-- ==========================================================

-- Flat world: a node is a table with a position; vehicles are not rotated.
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
function getWorldTranslation(node) return node.x, node.y, node.z end
g_i18n.getText = function(_, key)
    return key == "ads_self_repair_tool_box_needed" and "box within %d m" or key
end
g_currentMission.getFarmId = function() return 1 end
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 3}

local function newVehicle(x, z, farmId)
    return {
        spec_AdvancedDamageSystem = {}, rootNode = {x = x, y = 0, z = z},
        size = {width = 3, length = 6, widthOffset = 0, lengthOffset = 0.5},
        propertyState = 1,
        getIsADSExcluded = function() return false end,
        getOwnerFarmId = function() return farmId or 1 end
    }
end

local tractor = newVehicle(0, 0)
equal(ADS_Utils.getDistanceToVehicleBounds(tractor, 0, 0, 0), 0, "inside the body")
equal(ADS_Utils.getDistanceToVehicleBounds(tractor, 4.5, 0, 0.5), 3, "beside the body")
equal(ADS_Utils.getDistanceToVehicleBounds(tractor, 0, 0, 5.5), 2, "length offset counted")

local foreign = newVehicle(4, 0, 2)
local shopPreview = newVehicle(-4, 0)
shopPreview.propertyState = 3
ADS_Main = {vehicles = {a = tractor, b = foreign, c = shopPreview}}
local player = {getPosition = function() return 3.5, 0, 0 end}
equal(ADS_PlayerWorkshop.findWorkVehicle(player), tractor, "own vehicle in the work zone")
player.getPosition = function() return -2, 0, 0 end
equal(ADS_PlayerWorkshop.findWorkVehicle(player), tractor, "shop previews are not worked on")
player.getPosition = function() return 0, 0, 10 end
equal(ADS_PlayerWorkshop.findWorkVehicle(player), nil, "too far from every vehicle")

local wrench = {configFileName = "mods/ADS/objects/toolBox/impactWrench.xml"}
equal(ADS_PlayerWorkshop.isImpactWrench(wrench), true, "independent wrench recognised")
equal(ADS_PlayerWorkshop.isImpactWrench({configFileName = "data/handTools/chainsaw.xml"}), false, "other tools ignored")
player.getPosition = function() return 0, 0, 0 end
equal(ADS_PlayerWorkshop.canPrepareAtVehicle(player, tractor, wrench), true, "standalone wrench opens preparation without a case")

print("ADS_PlayerWorkshop: type, pricing, real time, rules, badges and work access passed")

-- ==========================================================
--                 PHYSICAL PARTS AND QUOTES
-- ==========================================================

local P = ADS_PlayerWorkshop
local T = ADS_Maintenance.PROCEDURE_TYPES
local types = AdvancedDamageSystem.PART_TYPES
tractor.configFileName = "tractor.xml"
local function part(component, tier, x, model)
    return {rootNode = {x = x or 4, y = 0, z = 0}, getOwnerFarmId = tractor.getOwnerFarmId,
        ["spec_ADS_TEST.adsSparePartsBox"] = {
            state = {componentId = component, tier = tier, vehicleModel = model or tractor.configFileName},
            reservation = {vehicleId = "", workOrderId = 0}}}
end
local component = {type = T.INSTALL_COMPONENT, targetId = "radiator", partType = types.OEM}
local filter = {type = T.REPLACE_CONSUMABLE, targetId = "fuelFilter", consumableQuality = "PREMIUM"}
local oem = part("radiator", "OEM", 11.5)
local premium = part("radiator", "PREMIUM")
local filterBox = part("fuelFilter", "PREMIUM")
local foreignBox = part("radiator", "OEM", 4, "other.xml")
local reserved = part("radiator", "OEM")
reserved["spec_ADS_TEST.adsSparePartsBox"].reservation.vehicleId = "anotherVehicle"
local preview = part("radiator", "OEM")
preview["spec_ADS_TEST.adsSparePartsBox"].state.isPreview = true
local distant = part("radiator", "OEM", 31.51)
do
    local savedState, savedPlayer = ADS_WorkshopState, g_localPlayer
    local grants = {["2"] = true}
    ADS_WorkshopState = {get = function(module, farm)
        if module == W.SERVICE_PARTNERS_MODULE and farm == 1 then return grants end
    end}
    local ownerBox, partnerBox, thirdBox = part("radiator", "OEM"), part("radiator", "OEM"), part("radiator", "OEM")
    ownerBox.getOwnerFarmId = tractor.getOwnerFarmId
    partnerBox.getOwnerFarmId = foreign.getOwnerFarmId
    thirdBox.getOwnerFarmId = function() return 3 end
    local supplies = newVehicle(2, 0)
    local collect = P.collectStockSources
    P.collectStockSources = function() error("partner must not draw on owner's bulk supplies") end
    g_currentMission.vehicleSystem = {vehicles = {ownerBox, partnerBox, thirdBox, supplies}}
    g_localPlayer = {farmId = 2}
    equal(#P.scanParts(tractor).boxes, 2, "partner sees both farms' parts in the picker")
    local savedWorkshop = ADS_OwnWorkshop
    ADS_OwnWorkshop = {getGuestSite = function() return {} end, getSiteDistance = function() return 1 end}
    local guest = P.scanParts(tractor, {guestService = true, farmId = 2})
    equal(#guest.boxes, 1, "paid guest work still uses only provider stock")
    equal(guest.boxes[1], partnerBox, "guest provider owns the available part")
    ADS_OwnWorkshop = savedWorkshop
    P.collectStockSources = collect
    local own = P.scanParts(tractor, W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, tractor))
    equal(#own.boxes, 1, "staff preview is independent of the local mechanic")
    equal(own.boxes[1], ownerBox, "own staff only use owner parts")
    tractor.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT, mechanicFarmId = 0}
    local hostInventory = P.scanParts(tractor)
    equal(#hostInventory.boxes, 1, "owner order ignores a listen host with service partner rights")
    equal(hostInventory.boxes[1], ownerBox, "owner draft keeps the correct farm")
    P.collectStockSources = function() error("partner must not draw on owner's bulk supplies") end
    g_localPlayer = nil
    tractor.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT, mechanicFarmId = 2}
    local serverInventory = P.scanParts(tractor)
    equal(#serverInventory.boxes, 2, "dedicated server excludes unrelated farm")
    equal(P.checkOrderParts(tractor, {component, component}, serverInventory), true, "mixed farm order")
    g_currentMission.vehicleSystem.vehicles = {ownerBox}
    equal(P.checkOrderParts(tractor, {component}), true, "partner may install owner's part alone")
    grants["2"] = nil
    equal(P.checkOrderParts(tractor, {component}), false, "revocation removes owner supply from draft")
    g_currentMission.vehicleSystem.vehicles = {partnerBox, thirdBox}
    equal(#P.scanParts(tractor).boxes, 1, "only mechanic stock remains in draft")
    tractor.spec_AdvancedDamageSystem.workOrder = nil
    P.collectStockSources = collect
    ADS_WorkshopState, g_localPlayer = savedState, savedPlayer
end
g_currentMission.vehicleSystem = {vehicles = {oem, oem, premium, filterBox, foreignBox, reserved, preview, distant}}
local inventory = P.scanParts(tractor)
equal(#inventory.boxes, 5, "scan excludes reserved/distant and deduplicates objects")
local qualities = P.getAvailableQualities(tractor, component, inventory)
equal(#qualities, 2, "only compatible real boxes offer quality")
equal(qualities[1].tier, "OEM", "OEM quality found")
equal(qualities[1].count, 1, "one box counts once")
equal(P.getAvailableQualities(tractor, filter, inventory)[1].value, "PREMIUM", "filter domain quality")
equal(P.checkOrderParts(tractor, {component, filter}, inventory), true, "component and filter both covered")
local allOk, missingReason, allocation = P.checkOrderParts(tractor, {component, component}, inventory)
equal(allOk, false, "one box cannot serve two procedures")
equal(missingReason, "playerPartQualityMismatch", "second demand only has another quality")
equal(allocation[1].boxes[1], oem, "first procedure allocated its box")
equal(allocation[2].allowed, false, "second procedure blocked")
equal(select(2, P.checkOrderParts(tractor, {filter, filter}, inventory)), "playerPartRequired",
    "exhausted filter stock is missing, not a quality mismatch")
local movedSignature = inventory.signature
oem.rootNode.x = 11.51
inventory = P.scanParts(tractor)
equal(inventory.signature ~= movedSignature, true, "body radius crossing changes snapshot")
equal(select(2, P.checkOrderParts(tractor, {component}, inventory)), "playerPartQualityMismatch", "wrong quality reason")
local originalLocation = P.getLocation
P.getLocation = function() return P.LOCATIONS.OWN_WORKSHOP end
equal(P.getPartsRadius(tractor), 30, "own workshop radius")
equal(P.checkOrderParts(tractor, {component}), true, "own workshop includes a box beyond field radius")
P.getLocation = originalLocation
g_currentMission.vehicleSystem.vehicles = {foreignBox, reserved, preview}
equal(select(2, P.checkOrderParts(tractor, {component})), "playerPartRequired", "incompatible/reserved/preview parts never cover demand")
-- Tri-wall pallet supply: a box kept in a pallet within its supply radius
-- counts although it is parked, and is taken out when the order reserves it.
;(function()
    local savedCanisters, savedPallet = ADS_Canisters, ADS_TriWallPallet
    local stored = part("radiator", "OEM", 40) -- parked far away, the pallet is near
    stored.uniqueId = "storedBox"
    local elsewhere = part("radiator", "OEM", 4) -- parked in a tool box, not a pallet
    local parked = {[stored] = true, [elsewhere] = true}
    local pulled = {}
    ADS_Canisters = {isParked = function(object) return parked[object] == true end}
    ADS_TriWallPallet = {
        getSupplyPallet = function(item, vehicle) return item == stored and vehicle == tractor and "pallet" or nil end,
        pullToVehicleServer = function(item, vehicle)
            if item ~= stored or vehicle ~= tractor then return false end
            parked[item] = nil
            pulled[#pulled + 1] = item
            return true
        end,
    }
    g_currentMission.vehicleSystem.vehicles = {stored, elsewhere}
    local supplied = P.scanParts(tractor)
    equal(#supplied.boxes, 1, "only the pallet-stored box counts")
    equal(supplied.boxes[1], stored, "the box in the pallet is at hand")
    ADS_VehicleToolBox = {getStoredContainer = function(item) return item == stored and "pallet" or nil end}
    ADS_TriWallPallet.isPallet = function(object) return object == "pallet" end
    local ok, _, allocation = P.checkOrderParts(tractor, {component}, supplied)
    equal(ok, true, "the pallet covers the order")
    local orderStub = {id = 99, procedures = {component}}
    local savedReserve, savedUniqueId = ADS_SparePartsBox.reserve, tractor.uniqueId
    ADS_SparePartsBox.reserve = function() return true end
    tractor.uniqueId = "tractor1"
    equal(P.reserveOrderParts(tractor, orderStub, allocation), true, "reserved")
    equal(pulled[1], stored, "reserving takes the box out of the pallet")
    equal(component.partBoxId, "storedBox", "the procedure keeps the pulled box")
    component.partBoxId = nil
    ADS_SparePartsBox.reserve, tractor.uniqueId = savedReserve, savedUniqueId
    -- Stock: a stored canister counts only when allowed, and is pulled when used.
    local list = {}
    local can = {spec_fillUnit = {fillUnits = {{}}}}
    parked[can] = true
    P.collectStockSources(can, list)
    equal(#list, 0, "parked stock is skipped by default")
    ADS_Canisters, ADS_TriWallPallet, ADS_VehicleToolBox = savedCanisters, savedPallet, nil
    g_currentMission.vehicleSystem.vehicles = {}
    print("ADS_PlayerWorkshop: tri-wall pallet supply passed")
end)()

g_currentMission.vehicleSystem.vehicles = {premium, filterBox}
local componentInstalled = false
ADS_Components = {
    getComponentDefinition = function() return {workshop = {repairAllowed = true,
        requiredEquipmentLevel = {replacement = 1}, priceRatio = 0.05, laborHours = {replacement = 1},
        usedPartAllowed = false}} end,
    getComponentState = function() return {installed = componentInstalled, resource = 1.0} end,
    getComponentMaintenanceAssessment = function() return {requiresRepair = false} end,
    isComponentInstalled = function() return componentInstalled end
}
tractor.getPrice = function() return 100000 end
tractor.spec_AdvancedDamageSystem.maintainability = 1
local quote = ADS_Maintenance.quoteProcedure(tractor, component, PLAYER)
equal(quote.allowed, false, "quote rejects wrong physical tier")
equal(quote.reason, "playerPartQualityMismatch", "quote exposes part rule reason")
equal(quote.blockedByWorkshop, true, "quote uses workshop block presentation")
equal(quote.requirements.parts.tier, "OEM", "quote carries part demand")
component.partType = types.PREMIUM
quote = ADS_Maintenance.quoteProcedure(tractor, component, PLAYER)
equal(quote.allowed, true, "quote accepts matching physical tier")
equal(quote.partPrice, 0, "box acquisition does not bill the component again")
equal(select(2, ADS_Maintenance.quoteProcedure(tractor,
    {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.PREMIUM}, PLAYER)),
    nil, "player quote object returned")
equal(ADS_Maintenance.quoteProcedure(tractor,
    {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.PREMIUM}, PLAYER).reason,
    "selfServiceUseDismantleInstall", "one-step replace rejected in self-service")

-- Hand work with the impact wrench: the window's own order item rules at the vehicle.
do
    local spec = tractor.spec_AdvancedDamageSystem
    local savedOrder, savedValidate, savedFarms = spec.workOrder, ADS_Maintenance.validateWorkOrderProcedure, g_farmManager
    spec.workOrder = nil
    tractor.getActiveBreakdowns = function() return {} end
    ADS_Maintenance.validateWorkOrderProcedure = function() return true end
    ADS_Components.getComponentStressRatio = function() return nil end
    g_farmManager = {getFarmById = function() return {money = 1000000} end}
    local report = {items = {components = {}, breakdowns = {}}}
    componentInstalled = false
    local install = P.getHandWorkOption(tractor, "radiator", T.INSTALL_COMPONENT, report, P.scanParts(tractor))
    equal(install.allowed, true, "a nearby box allows hand installation")
    equal(install.descriptor.partType, types.PREMIUM, "hand installation takes the nearby box's quality")
    equal(install.realSeconds, install.hours * P.getSecondsPerNormHour(), "hand work time in real seconds")
    componentInstalled = true
    local dismantle = P.getHandWorkOption(tractor, "radiator", T.DISMANTLE_COMPONENT, report, P.scanParts(tractor))
    equal(dismantle.allowed, true, "installed component can be dismantled without a box")
    local repair = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, report, P.scanParts(tractor))
    equal(repair.allowed, false, "nothing confirmed to repair")
    equal(repair.reason, "ads_ws_detail_no_faults", "the window's no-fault reason")
    componentInstalled = false
    g_currentMission.vehicleSystem.vehicles = {}
    local missing = P.getHandWorkOption(tractor, "radiator", T.INSTALL_COMPONENT, report, P.scanParts(tractor))
    equal(missing.allowed, false, "no box, no hand installation")
    spec.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
    local busy = P.getHandWorkOption(tractor, "radiator", T.INSTALL_COMPONENT, report, P.scanParts(tractor))
    equal(busy.reason, "ads_ws_work_status_active", "one order at a time")
    g_currentMission.vehicleSystem.vehicles = {premium, filterBox}
    spec.workOrder, ADS_Maintenance.validateWorkOrderProcedure, g_farmManager = savedOrder, savedValidate, savedFarms
    tractor.getActiveBreakdowns = nil
end
do
    equal(W.formatReason("repairNotAllowed"), "ads_ws_error_repairNotAllowed",
        "plain repairNotAllowed keeps generic error key")
    equal(W.formatReason("repairNotAllowed", {repairRestriction = "componentNotRepairable"}),
        "ads_ws_tip_block_component_not_repairable", "non-repairable restriction formats to specific key")
    equal(W.formatReason("repairNotAllowed", {repairRestriction = "componentTooWorn"}),
        "ads_ws_tip_block_component_worn", "too-worn restriction formats to specific key")
    equal(W.formatReason("repairNotAllowed", {repairRestriction = "componentTerminalDamage"}),
        "ads_ws_tip_block_component_terminal", "terminal restriction formats to specific key")
    equal(W.formatReason("quickFixNotAllowed", {quickFixRestriction = "quickFixTerminalDamage"}),
        "ads_ws_tip_block_quick_fix_terminal", "terminal quick-fix restriction formats to specific key")

    local spec = tractor.spec_AdvancedDamageSystem
    local savedInstalled = componentInstalled
    local savedOrder = spec.workOrder
    local savedQuote = ADS_Maintenance.quoteProcedure
    local savedStatus = ADS_Maintenance.getConfirmedComponentStatus
    local savedStress = ADS_Maintenance.hasRevealedStressFinding
    local savedFarms = g_farmManager
    componentInstalled = true
    spec.workOrder = nil
    tractor.getActiveBreakdowns = function() return {} end
    ADS_Maintenance.hasRevealedStressFinding = function() return false end
    g_farmManager = {getFarmById = function() return {money = 1000000} end}

    local mockQuote = {allowed = false, reason = "repairNotAllowed", reasonArgs = {repairRestriction = "componentNotRepairable"}}
    local mockStatus, mockResource = ADS_Maintenance.COMPONENT_STATUS.NORMAL, 0.9
    ADS_Maintenance.quoteProcedure = function() return mockQuote end
    ADS_Maintenance.getConfirmedComponentStatus = function() return mockStatus, nil, mockResource end

    local notRepairable = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(notRepairable.allowed, false, "non-repairable component blocked")
    equal(notRepairable.reason, "ads_ws_tip_block_component_not_repairable",
        "non-repairable component surfaces registry restriction without active fault")

    mockQuote = {allowed = false, reason = "repairNotAllowed", reasonArgs = {repairRestriction = "componentTooWorn"}}
    mockStatus, mockResource = ADS_Maintenance.COMPONENT_STATUS.NOT_INSPECTED, nil
    local uninspectedWorn = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(uninspectedWorn.reason, "ads_ws_detail_no_faults",
        "uninspected worn component hides unconfirmed wear behind no-faults message")

    mockStatus, mockResource = ADS_Maintenance.COMPONENT_STATUS.REPLACEMENT, 0.25
    local inspectedWorn = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(inspectedWorn.reason, "ads_ws_tip_block_component_worn",
        "inspected low-resource component surfaces worn repair restriction even without breakdown")

    mockStatus = ADS_Maintenance.COMPONENT_STATUS.FAULT
    local radiatorFault = {componentId = "radiator", isVisible = false}
    tractor.getActiveBreakdowns = function() return {b1 = radiatorFault} end
    mockResource = nil
    local stale = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(stale.reason, "ads_ws_detail_no_faults", "a stale fault status does not confirm a new hidden fault")
    radiatorFault.isVisible = true
    local faultWorn = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(faultWorn.reason, "ads_ws_tip_block_component_worn",
        "faulted low-resource component surfaces worn repair restriction")

    mockQuote = {allowed = false, reason = "repairNotAllowed", reasonArgs = {repairRestriction = "componentTerminalDamage"}}
    local terminalFault = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(terminalFault.reason, "ads_ws_tip_block_component_terminal",
        "terminal fault surfaces terminal repair restriction")

    mockQuote = {allowed = false, reason = "vehicleForSale"}
    mockStatus, mockResource = ADS_Maintenance.COMPONENT_STATUS.NOT_INSPECTED, nil
    tractor.getActiveBreakdowns = function() return {} end
    local forSale = P.getHandWorkOption(tractor, "radiator", T.REPAIR_COMPONENT, {}, {})
    equal(forSale.reason, "ads_ws_error_vehicleForSale",
        "vehicle-for-sale lock is surfaced before no-faults check")

    componentInstalled = savedInstalled
    spec.workOrder = savedOrder
    ADS_Maintenance.quoteProcedure = savedQuote
    ADS_Maintenance.getConfirmedComponentStatus = savedStatus
    ADS_Maintenance.hasRevealedStressFinding = savedStress
    g_farmManager = savedFarms
    tractor.getActiveBreakdowns = nil
end
equal(ADS_Maintenance.getProcedurePartRequirement(filter).tier, "PREMIUM", "filter tier conversion")
for tier, quality in pairs(ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PART_QUALITIES) do
    for _, target in ipairs(ADS_Config.SPARE_PARTS_BOX.CONSUMABLE_PARTS) do
        equal(ADS_Maintenance.getProcedurePartRequirement({type = T.REPLACE_CONSUMABLE,
            targetId = target.id, consumableQuality = quality}).tier, tier, "all boxed filter mappings")
    end
end
equal(ADS_Maintenance.getProcedurePartRequirement({type = T.REPAIR_COMPONENT, targetId = "radiator"}), nil,
    "repairs do not need replacement boxes")
equal(P.hasActiveWork(tractor), false, "idle vehicle")
tractor.spec_AdvancedDamageSystem.workOrder = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING, hold = {}}
equal(P.hasActiveWork(tractor), true, "held running order blocks hint")
tractor.spec_AdvancedDamageSystem.workOrder.status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT
equal(P.hasActiveWork(tractor), false, "draft is not running")
tractor.spec_AdvancedDamageSystem.fieldInspection = {isActive = true}
equal(P.hasActiveWork(tractor), true, "visual inspection blocks hint")
tractor.spec_AdvancedDamageSystem.fieldInspection.isActive = false
tractor.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.INSPECTION
equal(P.hasActiveWork(tractor), true, "workshop inspection blocks hint")
equal(W.getQualitySource(ctx), "nearbyParts", "type declares physical quality source")
equal(W.allowsQualityChoice(ctx), false, "global quality row stays hidden")
equal(P.getOpenDuration(), 1000, "one-second preparation")
print("ADS_PlayerWorkshop: physical stock, allocation, quotes and activity checks passed")

tractor.isServer = true
tractor.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.READY
tractor.spec_AdvancedDamageSystem.workOrder = {
    status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT, workshopType = PLAYER,
    procedures = {component, component}, options = {}}
g_currentMission.vehicleSystem.vehicles = {premium}
equal(select(2, ADS_Maintenance.startWorkOrder(tractor)), "playerPartRequired",
    "server refuses double demand before pricing or billing")
premium.rootNode.x = 30
equal(select(2, ADS_Maintenance.startWorkOrder(tractor)), "playerPartRequired",
    "server rescans moved stock rather than trusting an old inventory")

g_currentMission.vehicleSystem.vehicles = {premium}
premium.rootNode.x = 4
local shortage = P.getMissingParts(tractor, {component, component, filter, filter})
equal(#shortage, 2, "shortage combines same-component/tier demands")
equal(shortage[1].tier, "PREMIUM", "shortage keeps component quality")
equal(shortage[1].count, 1, "one matching box deducted from two demands")
equal(shortage[2].count, 2, "missing filter quantity")
equal(#P.getSelectableQualities(tractor, component), 1, "present tier limits choice to physical stock")
component.partType = types.OEM
equal(#P.getSelectableQualities(tractor, component), 3, "missing requested tier offers new purchasable qualities")
equal(#P.getSelectableQualities(tractor, filter), 3, "missing filter offers all three purchasable qualities")
do
    local oldResolver = ADS_Maintenance.getComponentProcedureTarget
    local loader = {configFileName = "loader.xml"}
    local mounted = loader
    ADS_Maintenance.getComponentProcedureTarget = function(_, procedure)
        if procedure.attachmentId == "loader1" then return mounted end
    end
    local loaderWork = {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.OEM,
        attachmentId = "loader1"}
    local loaderBox = part("radiator", "OEM", 4, loader.configFileName)
    local stock = {boxes = {oem, loaderBox}}
    local allocated, _, results = P.checkOrderParts(tractor, {loaderWork, component}, stock)
    equal(allocated, true, "same component can be allocated on tractor and attachment")
    equal(results[1].boxes[1], loaderBox, "attachment work uses the attachment model box")
    equal(results[2].boxes[1], oem, "root work keeps the tractor model box")
    equal(#P.getAvailableQualities(tractor, loaderWork, {boxes = {oem}}), 0,
        "tractor stock does not offer a tier for attachment work")
    equal(#P.getMissingParts(tractor, {loaderWork}, {boxes = {oem}}, loader), 1,
        "attachment parts catalog receives the missing model's demand")
    mounted = nil
    equal(select(2, P.checkOrderParts(tractor, {loaderWork}, stock)), "componentNotFound",
        "parts allocation refuses work on a detached loader")
    ADS_Maintenance.getComponentProcedureTarget = oldResolver
end
print("ADS_PlayerWorkshop: wishlist quality and shortage purchase requests passed")

-- ==========================================================
--                  WORK SESSION (B5)
-- ==========================================================

local STATUS = ADS_Maintenance.WORK_ORDER_STATUS
tractor.uniqueId = "tractor1"
tractor.spec_AdvancedDamageSystem.fieldInspection = nil
tractor.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.READY
local work = {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.PREMIUM,
    duration = 3600000, remainingTime = 3600000}
local order = {id = 7, status = STATUS.RUNNING, workshopType = PLAYER, procedures = {work}, completedProcedures = {}}
tractor.spec_AdvancedDamageSystem.workOrder = order
local workBox = part("radiator", "PREMIUM", 4)
workBox.uniqueId = "box1"
workBox["spec_ADS_TEST.adsSparePartsBox"].reservation = {vehicleId = "tractor1", workOrderId = 7}
workBox.delete = function(self) self.isDeleted = true end
g_currentMission.vehicleSystem.vehicles = {workBox}
g_server = {}
g_currentMission.playerUserId = 1
local states = {}
local originalOnSessionState = P.onSessionState
P.onSessionState = function(vehicle, active, reason) states[#states + 1] = {active = active, reason = reason} end

equal(P.getRunningSelfServiceOrder(tractor), order, "running self-service order found")
equal(P.hasActiveWork(tractor, true), false, "own order does not block the wrench")
equal(P.hasActiveWork(tractor), true, "own order still blocks the inspection")
equal(select(2, W.canProgressWorkOrder(ctx, tractor, order)), "playerWorkWaiting", "waits without a worker")

P.requestSession(tractor, true)
equal(states[#states].active, true, "work started")
equal(P.hasSession(tractor), true, "server session")
equal(work.partBoxId, "box1", "older order binds the box it holds")
equal(W.canProgressWorkOrder(ctx, tractor, order), true, "progresses while the player works")
P.requestSession(tractor, false, P.STOP_REASONS.ZONE)
equal(states[#states].active, false, "work stopped")
equal(states[#states].reason, "zone", "stop reason travels back")
equal(P.hasSession(tractor), false, "session gone")

workBox.rootNode.x = 40
P.requestSession(tractor, true)
equal(states[#states].reason, "part", "part out of reach refuses the start")
equal(P.hasSession(tractor), false, "no session without the part")
workBox.rootNode.x = 4
P.requestSession(tractor, true)
equal(P.hasSession(tractor), true, "part at hand: started")
workBox.rootNode.x = 40
equal(P.canBeginProcedure(ctx, tractor, order, work), false, "unstarted procedure checks its part")
equal(states[#states].reason, "part", "and stops the work")
work.remainingTime = 1000
equal(P.canBeginProcedure(ctx, tractor, order, work), true, "started procedure is not checked again")
equal(P.canBeginProcedure(W.getContext(DEALER, nil), tractor, order, {type = T.REPLACE_COMPONENT}), true,
    "other workshops are not checked")

ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, ctx, tractor, order, work)
equal(workBox.isDeleted, true, "box used up when its procedure completes")

workBox.isDeleted = false
workBox.rootNode.x = 4
work.remainingTime = 3600000
P.requestSession(tractor, true)
ADS_Workshop.emit(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, ctx, tractor, order, STATUS.COMPLETED)
equal(P.hasSession(tractor), false, "session ends with the order")
equal(states[#states].reason, "done", "completion reason")

-- The worker's own checks.
local held = wrench
local worker = {
    getIsInVehicle = function() return false end,
    getHeldHandTool = function() return held end,
    getIsHoldingHandTool = function() return held ~= nil end,
    getPosition = function() return 3, 0, 0 end
}
equal(P.getStopReason(worker, tractor), nil, "work can proceed with the wrench alone")
worker.getPosition = function() return 6, 0, 0 end
equal(P.getStopReason(worker, tractor), "zone", "walked away")
worker.getPosition = function() return 3, 0, 0 end
held = nil
equal(P.getStopReason(worker, tractor), "wrench", "wrench put away")
worker.getIsInVehicle = function() return true end
equal(P.getStopReason(worker, tractor), "vehicle", "got into a vehicle")
print("ADS_PlayerWorkshop: work session, part checks and box use passed")

-- Work sounds: background while worked on, random accents, silence after.
local played, loopActive, playing = {}, nil, {}
ADS_Audio = {
    getDefinition = function() return {variants = {"a", "b", "c", "d", "e", "f"}} end,
    updateLoop = function(_, _, options) loopActive = options.active end,
    play = function(_, _, options) played[#played + 1] = options.variant; playing[options.variant] = true; return true end,
    isPlaying = function(_, _, options) return playing[options.variant] == true end
}
ADS_Main.vehicles = {tractor}
order.status = STATUS.RUNNING
order.hold = nil
for _ = 1, 400 do
    P.updateWorkSounds(100)
    for variant in pairs(playing) do playing[variant] = nil end
end
equal(loopActive, true, "background loop while the player works")
equal(#played > 5, true, "accents play over 40 s")
for index = 2, #played do
    equal(played[index] ~= played[index - 1], true, "no accent twice in a row")
end
order.hold = {labelKey = "ads_ws_hold_player_work"}
P.updateWorkSounds(100)
equal(loopActive, false, "silence when the work stops")
print("ADS_PlayerWorkshop: work sounds passed")

-- ==========================================================
--                   PAUSE AND RESUME (B6)
-- ==========================================================

ADS_Audio = nil
order.status = STATUS.RUNNING
order.completedProcedures = {}
work.remainingTime = work.duration
workBox.isDeleted = false
workBox.rootNode.x = 4
local function holdLabel()
    return select(3, W.canProgressWorkOrder(ctx, tractor, order)).labelKey
end
equal(holdLabel(), "ads_ws_hold_player_work", "fresh order waits for the start")
P.requestSession(tractor, true)
P.requestSession(tractor, false, P.STOP_REASONS.ZONE)
equal(holdLabel(), "ads_ws_hold_player_pause_zone", "pause names its reason")
P.requestSession(tractor, false, P.STOP_REASONS.WRENCH)
equal(holdLabel(), "ads_ws_hold_player_pause_wrench", "putting the wrench away pauses work")
work.remainingTime = 1000
equal(P.hasWorkProgress(order), true, "work done")
ADS_Workshop.emit(ADS_Workshop.EVENTS.WORK_ORDER_FINISHED, ctx, tractor, order, STATUS.CANCELLED)
equal(holdLabel(), "ads_ws_hold_player_pause_loaded", "progress without a known reason: after a load")

-- An own inspection order keeps the vehicle at hand for the wrench.
tractor.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.INSPECTION
equal(P.hasActiveWork(tractor, true), false, "own inspection order does not block the wrench")
equal(P.hasActiveWork(tractor), true, "it still blocks the pre-shift inspection")
tractor.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.READY

-- A window pauses the work and resumes it when it closes.
local guiOpen = false
g_gui = {getIsGuiVisible = function() return guiOpen end}
held = wrench
worker.getIsInVehicle = function() return false end
worker.getPosition = function() return 3, 0, 0 end
g_localPlayer = worker
ADS_Hud = {setHandActivity = function() end, clearHandActivity = function() end, showNotification = function() end}
P.onSessionState = function(vehicle, active, reason)
    states[#states + 1] = {active = active, reason = reason}
    originalOnSessionState(vehicle, active, reason)
end
P.requestSession(tractor, true)
equal(P.hasSession(tractor), true, "working")
guiOpen = true
P.updateClient(16)
equal(P.hasSession(tractor), false, "an open window pauses")
equal(holdLabel(), "ads_ws_hold_player_pause_menu", "menu pause label")
P.updateClient(16)
equal(P.hasSession(tractor), false, "stays paused while the window is open")
guiOpen = false
P.updateClient(16)
equal(P.hasSession(tractor), true, "resumes when the window closes")
guiOpen = true
P.updateClient(16)
worker.getPosition = function() return 9, 0, 0 end
guiOpen = false
P.updateClient(16)
equal(P.hasSession(tractor), false, "no resume away from the vehicle")
equal(holdLabel(), "ads_ws_hold_player_pause_zone", "the real reason replaces the menu")
print("ADS_PlayerWorkshop: pause reasons, window pause and resume passed")

-- The start event and the vehicle's dirty update travel independently.
local clientVehicle = ADS_Utils.shallowCopy(tractor)
clientVehicle.isServer = false
clientVehicle.spec_AdvancedDamageSystem = ADS_Utils.shallowCopy(tractor.spec_AdvancedDamageSystem)
clientVehicle.spec_AdvancedDamageSystem.workOrder = nil
worker.getPosition = function() return 3, 0, 0 end
P.onSessionState(clientVehicle, true)
P.updateClient(16)
equal(P.isLocalWorking(clientVehicle), true, "early confirmation survives a frame before the order arrives")

local clientProcedure = ADS_Utils.shallowCopy(work)
clientProcedure.type = T.INSTALL_COMPONENT
clientVehicle.spec_AdvancedDamageSystem.workOrder = {
    id = 8, status = STATUS.RUNNING, workshopType = PLAYER, procedures = {clientProcedure}
}
P.updateClient(16)
equal(P.isMiniGameActive(), true, "installation can start when the client receives the order")
clientVehicle.spec_AdvancedDamageSystem.workOrder.status = STATUS.COMPLETED
P.updateClient(16)
equal(P.isLocalWorking(clientVehicle), false, "completion clears the local session after synchronization")

clientVehicle.spec_AdvancedDamageSystem.workOrder = nil
P.onSessionState(clientVehicle, true)
P.onSessionState(clientVehicle, false, P.STOP_REASONS.PLAYER)
P.updateClient(16)
equal(P.isLocalWorking(clientVehicle), false, "stop acknowledgements clear a session even before order synchronization")

-- A worker can also restart with a stale copy of the same procedure. Feed
-- actual serialized orders to the client before and after the session event.
do
    local function receive(id, kind, hits, automatic)
        local procedure = ADS_Utils.shallowCopy(work)
        procedure.id, procedure.type = id, kind
        procedure.miniGameHits, procedure.autoDismantle = hits, automatic
        local payload = ADS_Maintenance.serializeWorkOrder({
            id = 9, status = STATUS.RUNNING, workshopType = PLAYER, procedures = {procedure}
        })
        clientVehicle.spec_AdvancedDamageSystem.workOrder = ADS_Maintenance.deserializeWorkOrder(payload)
    end
    receive(1, T.DISMANTLE_COMPONENT, 0)
    P.onSessionState(clientVehicle, true)
    equal(P.getMiniGameView().doneCount, 0, "HUD opened before the new count arrived")
    receive(1, T.DISMANTLE_COMPONENT, 3)
    local resumed = P.getMiniGameView()
    equal(resumed.doneCount, 3, "newer count catches up without waiting for another session")
    receive(1, T.DISMANTLE_COMPONENT, 3)
    P.updateClient(16)
    equal(P.getMiniGameView().bolts, resumed.bolts, "matching server count keeps the current game")
    receive(1, T.DISMANTLE_COMPONENT, 2)
    equal(P.getMiniGameView().doneCount, 3, "a late update cannot undo local progress")
    P.onSessionState(clientVehicle, false, P.STOP_REASONS.PLAYER)

    receive(2, T.INSTALL_COMPONENT, 1)
    P.onSessionState(clientVehicle, true)
    local install = P.getMiniGameView()
    equal(install.phase, "bolts", "resume skips seating after a confirmed bolt")
    equal(install.doneCount, 1, "one bolt tightened")
    equal(install.nextBoltIndex, 1 + math.floor(install.totalCount / 2), "resume follows cross order")
    receive(2, T.INSTALL_COMPONENT, 0, true)
    equal(P.getMiniGameView(), nil, "automatic installation hides the manual game")
    P.onSessionState(clientVehicle, false, P.STOP_REASONS.PLAYER)
    P.onSessionState(clientVehicle, true)
    equal(P.isMiniGameActive(), false, "automatic mode survives a session restart")
    P.onAutoDismantleState(clientVehicle, true)
    receive(3, T.REPAIR_COMPONENT, 1)
    local repair = P.getMiniGameView()
    equal(repair.mode, "repair", "the next manual procedure is independent of the previous mode")
    equal(repair.doneCount, 1, "confirmed fault restored")
    local repaired = 0
    for _, node in ipairs(repair.bolts) do
        if node.status == "removed" then repaired = repaired + 1 end
    end
    equal(repaired, 1, "one fault is visibly repaired")
    P.onSessionState(clientVehicle, false, P.STOP_REASONS.PLAYER)
end

-- ==========================================================
--                LOST BOXES AND RESERVATIONS (B7)
-- ==========================================================

local SPEC_KEY = "spec_ADS_TEST.adsSparePartsBox"
P.localSession = nil
g_gui = nil
P.requestSession(tractor, false, P.STOP_REASONS.PLAYER)
local function reservationOf(box) return box[SPEC_KEY].reservation.vehicleId end
order.status = STATUS.RUNNING
order.completedProcedures = {}
workBox.isServer = true
workBox.isDeleted = false
workBox.rootNode.x = 4
workBox[SPEC_KEY].reservation = {vehicleId = "tractor1", workOrderId = 7}
work.partBoxId = "box1"
local spare = part("radiator", "PREMIUM", 30)
spare.uniqueId = "box2"
spare.isServer = true
g_currentMission.vehicleSystem.vehicles = {tractor, workBox, spare}

-- A started procedure only needs its box to exist.
work.remainingTime = 1000
workBox.isDeleted = true
equal(P.canBeginProcedure(ctx, tractor, order, work), false, "a lost box stops even a started procedure")
equal(holdLabel(), "ads_ws_hold_player_pause_lost", "lost part label")
spare.rootNode.x = 5
-- Deletion can start between the parts scan, allocation and reservation.
do
    local install = {type = T.INSTALL_COMPONENT, targetId = "radiator", partType = types.PREMIUM}
    local snapshot = P.scanParts(tractor)
    local ok, _, selected = P.checkOrderParts(tractor, {install}, snapshot)
    equal(ok, true, "the live spare covers a new order")
    equal(selected[1].boxes[1], spare, "the spare was allocated before deletion")
    for _, flag in ipairs({"markedForDeletion", "isDeleting"}) do
        spare[flag] = true
        equal(#P.scanParts(tractor).boxes, 0, "a departing box is absent from the workshop")
        equal(#P.scanFarmParts(1).boxes, 0, "a departing box is absent from farm stock")
        equal(#P.getInstallCandidates(tractor, "radiator", snapshot), 0, "a stale picker skips departing boxes")
        equal(P.checkOrderParts(tractor, {install}, snapshot), false, "a stale scan cannot supply a new order")
        install.partBoxId = spare.uniqueId
        equal(P.checkOrderParts(tractor, {install}, snapshot), false, "choosing the departing box by id also fails")
        install.partBoxId = nil
        equal(P.reserveOrderParts(tractor, {id = 8}, selected), false, "a stale allocation cannot reserve the box")
        equal(P.canBeginProcedure(ctx, tractor, order, work), false, "a departing box cannot substitute a lost part")
        equal(reservationOf(spare), "", "the departing box stays free")
        equal(work.partBoxId, "box1", "no substitution was recorded")
        spare[flag] = nil
    end
end
equal(P.canBeginProcedure(ctx, tractor, order, work), true, "a bought box of the same part takes over")
equal(work.partBoxId, "box2", "procedure bound to the new box")
equal(reservationOf(spare), "tractor1", "new box reserved")

-- A distant box gives way to the same part nearby before the start.
workBox.isDeleted = false
workBox[SPEC_KEY].reservation = {vehicleId = "", workOrderId = 0}
work.partBoxId = "box2"
work.remainingTime = work.duration
spare.rootNode.x = 40
workBox.rootNode.x = 4
equal(P.canBeginProcedure(ctx, tractor, order, work), true, "nearby free box substitutes a distant one")
equal(work.partBoxId, "box1", "bound to the nearby box")
equal(reservationOf(workBox), "tractor1", "nearby box reserved")
equal(reservationOf(spare), "", "distant box freed")

-- A change of owner revokes the reservation, even while the order is live.
workBox.getOwnerFarmId = foreign.getOwnerFarmId
spare.rootNode.x = 5
equal(P.canBeginProcedure(ctx, tractor, order, work), true, "use the remaining authorized box")
equal(work.partBoxId, "box2", "foreign box replaced")
equal(reservationOf(workBox), "", "the former owner no longer holds the transferred box")
equal(reservationOf(spare), "tractor1", "substitute reserved once")
workBox.getOwnerFarmId = tractor.getOwnerFarmId
spare.rootNode.x = 40
equal(P.canBeginProcedure(ctx, tractor, order, work), true, "reserve the original box anew when eligible")

-- A manual installation can recover its own box, never a lookalike.
do
    work.type, work.remainingTime = T.INSTALL_COMPONENT, 1000
    spare.rootNode.x = 5
    for _, legacy in ipairs({false, true}) do
        if legacy then work.partBoxId = nil end
        workBox.getOwnerFarmId = foreign.getOwnerFarmId
        equal(P.canBeginProcedure(ctx, tractor, order, work), false, "transfer pauses manual installation")
        equal(reservationOf(workBox), "", "the foreign box is released even for a loaded order")
        equal(work.partBoxId, "box1", "manual installation remembers the selected box")
        equal(reservationOf(spare), "", "free equivalent cannot replace a chosen part")
        workBox.getOwnerFarmId = tractor.getOwnerFarmId
        equal(P.getProcedurePartState(tractor, order, work), nil, "reading condition cannot take a free box")
        equal(reservationOf(workBox), "", "only resuming can renew the reservation")
        workBox.rootNode.x = 40
        equal(P.canBeginProcedure(ctx, tractor, order, work), false, "free box outside reach stays free")
        equal(reservationOf(workBox), "", "no remote reservation for a started procedure")
        workBox.rootNode.x = 4
        workBox[SPEC_KEY].state.tier = "OEM"
        equal(P.canBeginProcedure(ctx, tractor, order, work), false, "incompatible tier cannot be reclaimed")
        workBox[SPEC_KEY].state.tier = "PREMIUM"
        equal(ADS_SparePartsBox.reserve(workBox, "anotherTractor", 9), true, "another order took it")
        equal(P.canBeginProcedure(ctx, tractor, order, work), false, "another order blocks resumption")
        equal(reservationOf(workBox), "anotherTractor", "other reservation is preserved")
        ADS_SparePartsBox.release(workBox)
        equal(P.canBeginProcedure(ctx, tractor, order, work), true, "installation resumes with its original box")
        equal(reservationOf(workBox), "tractor1", "box reserved again")
        equal(workBox[SPEC_KEY].reservation.workOrderId, order.id, "same order holds it")
        equal(reservationOf(spare), "", "equivalent part is still available")
    end
    local savedState, grants = ADS_WorkshopState, {}
    ADS_WorkshopState = {get = function(module, farm)
        if module == W.SERVICE_PARTNERS_MODULE and farm == 1 then return grants end
    end}
    order.mechanicFarmId = 2
    equal(P.canBeginProcedure(ctx, tractor, order, work), false, "owner's box requires a partner grant")
    equal(P.canBeginProcedure(ctx, tractor, order, work), false, "a free box still requires permission")
    equal(reservationOf(workBox), "", "no reservation while the grant is missing")
    grants["2"] = true
    workBox.markedForDeletion = true
    equal(P.canBeginProcedure(ctx, tractor, order, work), false, "cannot reclaim a departing box")
    workBox.markedForDeletion = nil
    equal(P.startSession(tractor, 1), true, "resuming after access returns reserves the original part")
    equal(reservationOf(workBox), "tractor1", "renewed grant permits the order to use the owner's box")
    P.stopSession(tractor, P.STOP_REASONS.LEFT)
    order.mechanicFarmId, ADS_WorkshopState = nil, savedState
    work.type, work.remainingTime = T.REPLACE_COMPONENT, work.duration
end

-- Stale reservations are freed; live ones stay.
spare[SPEC_KEY].reservation = {vehicleId = "soldTractor", workOrderId = 3}
equal(P.releaseStaleReservations(), 1, "box of a vanished order freed")
equal(reservationOf(spare), "", "stale reservation gone")
equal(reservationOf(workBox), "tractor1", "running order keeps its box")
order.status = STATUS.CANCELLED
equal(P.releaseStaleReservations(), 1, "box of a finished order freed")
print("ADS_PlayerWorkshop: lost boxes, substitution and stale reservations passed")

-- ==========================================================
--                    BOXED PART INSTALLATION
-- ==========================================================

-- Exercise the real maintenance handler and component installer after the
-- box resolver has bound a legacy order or selected a substitute.
do
    dofile("scripts/core/ADS_Components.lua")
    ADS_Components.recalculateSystemResources = function() end
    local vehicle = newVehicle(0, 0)
    vehicle.isServer = true
    vehicle.uniqueId = "conditionTractor"
    vehicle.configFileName = tractor.configFileName
    local installed = {resource = 0.1, stress = 0.9, partType = types.OEM, defect = true}
    vehicle.spec_AdvancedDamageSystem.components = {radiator = installed}
    vehicle.spec_AdvancedDamageSystem.activeBreakdowns = {}
    vehicle.spec_AdvancedDamageSystem.adsDirtyFlag_components = 8
    local dirty = 0
    vehicle.raiseDirtyFlags = function(_, flag)
        equal(flag, 8, "installed state uses component dirty flag")
        dirty = dirty + 1
    end
    vehicle.getActiveBreakdowns = function() return {} end
    vehicle.replaceADSComponent = ADS_Components.replaceComponent
    local own = W.getContext(AdvancedDamageSystem.WORKSHOP.OWN, vehicle)
    ADS_OwnWorkshop = {needsPhysicalParts = function(context) return context == own end}
    local procedure = {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.USED,
        duration = 3600000, remainingTime = 3600000}
    local workOrder = {id = 9, workshopType = AdvancedDamageSystem.WORKSHOP.OWN, status = STATUS.RUNNING,
        procedures = {procedure}, completedProcedures = {}}
    local first = part("radiator", "USED", 4)
    first.uniqueId, first.isServer = "conditionBox1", true
    first[SPEC_KEY].state.resource, first[SPEC_KEY].state.stress = 0.83, 0.298
    first[SPEC_KEY].reservation = {vehicleId = vehicle.uniqueId, workOrderId = workOrder.id}
    first.delete = function(self) self.isDeleted = true end
    g_currentMission.vehicleSystem.vehicles = {vehicle, first}
    local handler = ADS_Maintenance.getProcedureTypeHandler(T.REPLACE_COMPONENT)
    local originalRandom = math.random
    local draws = 0
    math.random = function() draws = draws + 1; return 1 end
    equal(handler.apply(vehicle, workOrder, procedure, own), true, "loaded older order installs boxed state")
    equal(procedure.partBoxId, first.uniqueId, "loaded order binds its reserved box")
    equal(installed.resource, 0.83, "installation keeps saved box resource")
    equal(installed.stress, 0.298, "installation keeps saved box stress")
    equal(installed.partType, types.OEM, "used box installs an OEM part")
    equal(procedure.partType, types.USED, "order keeps the purchased tier for pricing and warranty")
    equal(draws, 1, "boxed installation does not reroll condition")
    equal(dirty, 1, "boxed installation synchronizes component state")
    ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, own, vehicle, workOrder, procedure)
    equal(first.isDeleted, true, "installed box consumed on successful completion")

    local substitute = part("radiator", "USED", 4)
    substitute.uniqueId, substitute.isServer = "conditionBox2", true
    substitute[SPEC_KEY].state.resource, substitute[SPEC_KEY].state.stress = 0.57, 0.412
    substitute.delete = first.delete
    g_currentMission.vehicleSystem.vehicles = {vehicle, first, substitute}
    equal(P.canBeginProcedure(own, vehicle, workOrder, procedure), true, "substitute selected after loss")
    equal(procedure.partBoxId, substitute.uniqueId, "procedure references substitute")
    equal(handler.apply(vehicle, workOrder, procedure, own), true, "substitute installed")
    equal(installed.resource, 0.57, "resource comes from substitute rather than original box")
    equal(installed.stress, 0.412, "stress comes from substitute rather than original box")
    equal(draws, 2, "substitution also rolls only a defect")
    equal(first[SPEC_KEY].state.resource, 0.83, "original box condition unchanged")
    equal(substitute[SPEC_KEY].state.resource, 0.57, "substitute condition unchanged")

    -- Player INSTALL_COMPONENT installs exact chosen box and updates dirty state.
    local installProcedure = {type = T.INSTALL_COMPONENT, targetId = "radiator", partType = types.USED,
        partBoxId = substitute.uniqueId, duration = 3600000, remainingTime = 3600000}
    local installOrder = {id = 10, workshopType = PLAYER, status = STATUS.RUNNING,
        procedures = {installProcedure}, completedProcedures = {}}
    substitute[SPEC_KEY].reservation = {vehicleId = vehicle.uniqueId, workOrderId = installOrder.id}
    local installHandler = ADS_Maintenance.getProcedureTypeHandler(T.INSTALL_COMPONENT)
    equal(installHandler.apply(vehicle, installOrder, installProcedure, ctx), true, "player install uses physical condition")
    equal(installed.resource, 0.57, "player install retains box resource")
    equal(draws, 3, "player install does not reroll condition")

    local function rejected(message)
        local previousDraws, previousDirty = draws, dirty
        equal(handler.apply(vehicle, workOrder, procedure, own), false, message)
        equal(draws, previousDraws, "rejection does not roll")
        equal(dirty, previousDirty, "rejection does not dirty component state")
        equal(installed.resource, 0.57, "rejection preserves installed state")
    end
    substitute[SPEC_KEY].reservation.vehicleId = "anotherTractor"
    rejected("another vehicle's box rejected")
    substitute[SPEC_KEY].reservation.vehicleId = vehicle.uniqueId
    substitute[SPEC_KEY].reservation.workOrderId = 10
    rejected("another order's box rejected")
    substitute[SPEC_KEY].reservation.workOrderId = workOrder.id
    substitute[SPEC_KEY].state.tier = "OEM"
    rejected("wrong tier rejected")
    substitute[SPEC_KEY].state.tier = "USED"
    substitute[SPEC_KEY].state.vehicleModel = "other.xml"
    rejected("wrong model rejected")
    substitute[SPEC_KEY].state.vehicleModel = vehicle.configFileName
    substitute[SPEC_KEY].state.resource = -1
    rejected("uninitialized box state rejected without reroll")
    substitute[SPEC_KEY].state.resource = 0.57
    substitute.isDeleted = true
    rejected("lost box rejected at completion")
    vehicle.isServer = false
    rejected("client cannot install box condition")
    vehicle.isServer = true

    -- Workshops that supply their own parts retain the existing generator.
    local previousDraws = draws
    equal(handler.apply(vehicle, workOrder, procedure, dealer), true, "dealer supplies its own part")
    equal(draws - previousDraws, 3, "dealer USED part rolls condition and defect")
    equal(installed.resource, 0.9, "dealer uses existing resource generator")
    equal(installed.stress, 0.5, "dealer uses existing stress generator")
    ADS_Workshop.emit(ADS_Workshop.EVENTS.PROCEDURE_COMPLETED, own, vehicle, workOrder, procedure)
    equal(substitute.isDeleted, true, "no deleted box rebound after completion")
    math.random = originalRandom
    ADS_OwnWorkshop = nil
    print("ADS_PlayerWorkshop: boxed installation, substitution, staff, validation and dirty state passed")
end

-- The same wrench path accepts an implement and installs the chosen physical part.
do
    dofile("scripts/core/ADS_ImplementState.lua")
    dofile("scripts/core/ADS_ImplementSpecialization.lua")
    local maintenance = ADS_Maintenance
    local implement = newVehicle(0, 0)
    local spec = implement.spec_AdvancedDamageSystem
    implement.spec_AdvancedDamageSystem, implement.spec_AdvancedDamageSystemImplement = nil, spec
    implement.isServer, implement.uniqueId = true, "repairPlow"
    implement.configFileName = "xml/mounted_plow.xml"
    implement.getIsADSExcluded = function() return false end
    implement.getActiveBreakdowns = function() return {} end
    implement.dismantleADSComponent = ADS_Components.dismantleComponent
    implement.replaceADSComponent = ADS_Components.replaceComponent
    spec.implementCapabilities = {tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW}
    spec.components = {plowShares = {installed = true, resource = 0.3, stress = 0.1, partType = types.OEM}}
    spec.componentSimulationTime, spec.activeBreakdowns = 11, {}
    local component = spec.components.plowShares
    local root = {getIsMotorStarted = function() return true end}
    implement.getRootVehicle = function() return root end
    local dismantle = {type = T.DISMANTLE_COMPONENT, targetId = "plowShares"}
    local refusal = maintenance.quoteProcedure(implement, dismantle, PLAYER)
    equal(refusal.reason, "engineRunning", "wrench refuses the running carrier")
    root.getIsMotorStarted = function() return false end
    equal(maintenance.quoteProcedure(implement, dismantle, PLAYER).allowed, true, "wrench quotes implement parts")

    local spawn = P.spawnDismantledComponentBox
    P.spawnDismantledComponentBox = function(_, _, removed)
        equal(removed.resource, 0.3, "dismantling preserves the removed part's condition")
    end
    equal(maintenance.getProcedureTypeHandler(T.DISMANTLE_COMPONENT).apply(implement, {}, dismantle, ctx), true,
        "manual dismantle takes the implement part out")
    P.spawnDismantledComponentBox = spawn
    equal(component.installed, false, "working component is dismantled")
    equal(component.lastStressTime, 11, "dismantle uses the implement simulation clock")

    local spare = part("plowShares", "USED", 4)
    spare.uniqueId, spare.isServer = "plowPartBox", true
    spare[SPEC_KEY].state.vehicleModel = implement.configFileName
    spare[SPEC_KEY].state.resource, spare[SPEC_KEY].state.stress = 0.68, 0.11
    local order = {id = 103, workshopType = PLAYER, status = STATUS.RUNNING, procedures = {}, completedProcedures = {}}
    spare[SPEC_KEY].reservation = {vehicleId = implement.uniqueId, workOrderId = order.id}
    spare.delete = function(self) self.isDeleted = true end
    g_currentMission.vehicleSystem.vehicles = {implement, spare}
    local install = {type = T.INSTALL_COMPONENT, targetId = "plowShares", partType = types.USED, partBoxId = spare.uniqueId}
    order.procedures[1] = install
    equal(maintenance.getProcedureTypeHandler(T.INSTALL_COMPONENT).apply(implement, order, install, ctx), true,
        "manual installation accepts the reserved implement part")
    equal(component.installed, true, "replacement is installed")
    equal(component.resource, 0.68, "installation retains the physical part's resource")
    W.emit(W.EVENTS.PROCEDURE_COMPLETED, ctx, implement, order, install)
    equal(spare.isDeleted, true, "installed implement box is consumed")
end

-- Instant inspection setting: the player's inspections run at once, the
-- rest of the order still waits for the wrench work.
;(function()
    local saved = ADS_Config.MAINTENANCE.INSTANT_INSPECTION
    ADS_Config.MAINTENANCE.INSTANT_INSPECTION = true
    local types = ADS_Maintenance.PROCEDURE_TYPES
    local inspection = {type = types.INSPECTION, inspectionLevel = 1}
    local repair = {type = types.REPAIR_COMPONENT, targetId = "turbocharger"}
    equal(ADS_PlayerWorkshop.isInstantProcedure(inspection), true, "inspection is instant")
    equal(ADS_PlayerWorkshop.isInstantProcedure(repair), false, "repair is not")
    ADS_Config.MAINTENANCE.INSTANT_INSPECTION = false
    equal(ADS_PlayerWorkshop.isInstantProcedure(inspection), false, "setting off")
    ADS_Config.MAINTENANCE.INSTANT_INSPECTION = saved
    print("ADS_PlayerWorkshop: instant inspection passed")
end)()

-- A wrench scan has no work order to identify the mechanic's farm.
;(function()
    local M = ADS_Maintenance
    local level = M.INSPECTION_LEVELS.COMPONENTS
    local zoneId = "engineFront"
    local vehicle = newVehicle(0, 0)
    vehicle.isServer = true
    vehicle.getIsSynchronized = function() return true end
    vehicle.getPrice = tractor.getPrice
    vehicle.getConditionLevel = function() return 1 end
    vehicle.getActiveBreakdowns = function() return {} end
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.maintainability, spec.maintenanceLog, spec.activeIndicators = 1, {}, {}
    AdvancedDamageSystem.INSPECTION_TYPES = {COMPLETE = "complete"}
    ADS_Components = {
        ORDERED_COMPONENTS = {{id = "radiator", assemblyId = "coolingCircuit"}},
        hasComponent = function() return true end,
        revealPartDefects = function() end,
        createComponentSnapshot = function() return {radiator = {resource = 1}} end
    }
    ADS_VehiclePerformance = {createEffectSnapshot = function() return {} end}

    local grants = {["2"] = true, ["4"] = true}
    ADS_WorkshopState = {get = function(module, farmId)
        if module == W.SERVICE_PARTNERS_MODULE and farmId == 1 then return grants end
    end}
    local sites = {[2] = {}, [3] = {}}
    local records = {[2] = {bench = true}, [3] = {bench = true}}
    ADS_OwnWorkshop = {
        getSite = function(_, farmId)
            if sites[farmId] ~= nil then return sites[farmId], AdvancedDamageSystem.WORKSHOP.OWN end
        end,
        getRecord = function(farmId) return records[farmId] end,
        getWorkNeed = function() return {equipment = "diagnosticBench"} end,
        hasEquipment = function(record, equipment)
            return equipment == "diagnosticBench" and record ~= nil and record.bench == true
        end
    }
    FarmManager = {SPECTATOR_FARM_ID = 0}
    g_farmManager = {getFarmByUserId = function(_, userId) return {farmId = userId} end}
    g_currentMission.userManager = {getUserIdByConnection = function(_, peer) return peer.farmId end}
    g_currentMission.connectionsToPlayer = {}
    local function newPeer(farmId)
        local peer = {farmId = farmId, getIsServer = function() return false end}
        g_currentMission.connectionsToPlayer[peer] = {
            rootNode = vehicle.rootNode,
            getHeldHandTool = function() return wrench end
        }
        return peer
    end
    Class = function(class) return {__index = class} end
    Event = {new = function(mt) return setmetatable({}, mt) end}
    InitEventClass = function() end
    dofile("scripts/events/ADS_InspectionZoneEvent.lua")

    local event = ADS_InspectionZoneEvent.new(vehicle, zoneId, level, 1)
    local partner, outsider, otherPartner = newPeer(2), newPeer(3), newPeer(4)
    g_localPlayer = nil
    equal(M.getInspectionZoneQuote(vehicle, level).reason, "playerWorkshopRequired", "owner has no workshop here")
    event:run(outsider)
    equal(#spec.maintenanceLog, 0, "an equipped workshop does not grant access to the vehicle")
    event:run(partner)
    equal(#spec.maintenanceLog, 1, "dedicated server records a scan using the connected partner's bench")
    equal(spec.maintenanceLog[1].inspectionLevel, level, "dedicated server records full component depth")
    grants["2"] = nil
    event:run(partner)
    equal(#spec.maintenanceLog, 1, "revoked access blocks the next scan")
    grants["2"] = true

    g_currentMission.getFarmId = function() return 2 end
    g_localPlayer = g_currentMission.connectionsToPlayer[partner]
    equal(M.getInspectionZoneQuote(vehicle, level).allowed, true, "listen host sees its own bench in the quote")
    event:run(otherPartner)
    equal(#spec.maintenanceLog, 1, "a different partner cannot use the listen host's workshop")
    sites[4] = {}
    equal(M.getInspectionZoneQuote(vehicle, level, 4).reason, "playerNeedsEquipment", "the actor needs its own bench")
    event:run(otherPartner)
    equal(#spec.maintenanceLog, 1, "an unequipped workshop refuses the full scan")
    equal(ADS_InspectionZoneEvent.send(vehicle, zoneId, level, 1), true, "a local host can use its own bench")
    equal(#spec.maintenanceLog, 2, "the local host scan records the result")
    print("ADS_PlayerWorkshop: zone inspection uses the authenticated mechanic's equipment")
end)()

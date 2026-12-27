-- Own workshop on the map (self-service C1): a vehicle in the vanilla
-- workshop area of its farm stands in the own workshop; staff orders need
-- it there; the self-service location and the parts radius follow it.
-- Run with: node tmp/lua-check/run-lua.js tests/ADS_OwnWorkshopSiteTest.lua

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
g_time = 0
addModEventListener = function() end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")

local W = ADS_Workshop
local O = ADS_OwnWorkshop
local P = ADS_PlayerWorkshop
local OWN = AdvancedDamageSystem.WORKSHOP.OWN
local PLAYER = AdvancedDamageSystem.WORKSHOP.PLAYER

-- Flat world: a node is a table with a position.
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
function getWorldTranslation(node) return node.x, node.y, node.z end
function getShapeBoundingSphere(node) return 0, 0, 0, node.radius or 0 end

local function newVehicle(x, z, farmId)
    local vehicle = {
        spec_AdvancedDamageSystem = {}, rootNode = {x = x, y = 0, z = z},
        size = {width = 3, length = 6, widthOffset = 0, lengthOffset = 0},
        getOwnerFarmId = function() return farmId or 1 end
    }
    vehicle.rootVehicle = vehicle
    return vehicle
end

local tractor = newVehicle(0, 0)
local trailer = newVehicle(0, -8)
trailer.rootVehicle = tractor
local foreign = newVehicle(2, 0, 2)
local trigger = {x = 0, y = 0, z = 0, radius = 10}
local point = {ownWorkshop = true, sellTriggerNode = trigger, vehicleShapesInRange = {}}
local farmWorkshop = {spec_workshop = {sellingPoint = point}, getOwnerFarmId = function() return 1 end}
local dealerPoint = {ownWorkshop = false, sellTriggerNode = {x = 0, y = 0, z = 0}, vehicleShapesInRange = {shapeTractor = true}}
local dealer = {spec_workshop = {sellingPoint = dealerPoint}, getOwnerFarmId = function() return 1 end}
g_currentMission.placeableSystem = {placeables = {dealer, farmWorkshop}}
g_currentMission.nodeToObject = {shapeTractor = tractor, shapeTrailer = trailer, shapeForeign = foreign}

equal(O.getSite(tractor), nil, "outside the workshop (a dealer area does not count)")
point.vehicleShapesInRange = {shapeTrailer = true, shapeForeign = true}
g_time = 2000
equal(O.getSite(tractor), point, "an attached implement brings the vehicle in")
equal(O.getSite(foreign), nil, "workshop of another farm")
equal(P.getLocation(tractor), P.LOCATIONS.OWN_WORKSHOP, "self-service location")
equal(P.getPartsRadius(tractor), 30, "workshop parts radius")
equal(O.getSiteDistance(point, 25, 0, 0), 15, "distance from the workshop area")
equal(O.getSiteDistance(point, 5, 0, 0), 0, "inside the area")
equal(P.getPartsDistance(tractor, 39, 0, 0), 29, "parts measured from the workshop, not the vehicle")

local badges = W.collectBadges(W.getContext(PLAYER, nil), tractor)
equal(badges[1].text, "ads_ws_badge_player_location_workshop", "location badge in the workshop")

-- Staff orders only in the workshop.
equal(W.resolveRequestedType(tractor, OWN), OWN, "staff order in the workshop")
point.vehicleShapesInRange = {}
g_time = 4000
equal(P.getLocation(tractor), P.LOCATIONS.FIELD, "left the workshop")
local resolved, reason = W.resolveRequestedType(tractor, OWN)
equal(resolved, nil, "staff order outside the workshop refused")
equal(reason, "ownWorkshopNotInZone", "refusal reason")
equal(W.resolveRequestedType(tractor, PLAYER), PLAYER, "self-service anywhere")
equal(W.resolveRequestedType(nil, OWN), OWN, "no vehicle, no location check")

-- The site is cached for a second.
point.vehicleShapesInRange = {shapeTractor = true}
g_time = 4500
equal(O.getSite(tractor), nil, "cached within a second")
g_time = 5100
equal(O.getSite(tractor), point, "refreshed after a second")
print("ADS_OwnWorkshopSite: site, location, parts radius and staff trust passed")

-- ==========================================================
--                 EQUIPMENT AND STAFF (C2)
-- ==========================================================

local CATEGORIES = W.WORK_CATEGORIES
local playerCtx = W.getContext(PLAYER, nil)
local shopReplacement = {category = CATEGORIES.COMPONENT_REPLACEMENT, tools = {"heavyCrane"},
    serviceClass = "shop", operation = "replacement"}
local fieldReplacement = {category = CATEGORIES.COMPONENT_REPLACEMENT, tools = {"jack"},
    serviceClass = "field", operation = "replacement"}
local equipment = {}
local originalHasEquipment = O.hasEquipment
O.hasEquipment = function(record, id) return equipment[id] == true end

point.vehicleShapesInRange = {}
g_time = 10000
local ok, reason = W.checkProcedure(playerCtx, tractor, {}, shopReplacement)
equal(reason, "workshopToolMissing", "workshop work refused in the field: no crane in the kit")
point.vehicleShapesInRange = {shapeTractor = true}
g_time = 12000
equal(W.getEquipmentLevelAt(playerCtx, tractor), 3, "workshop tools in the workshop")
ok, reason = W.checkProcedure(playerCtx, tractor, {}, shopReplacement)
equal(ok, false, "heavy unit needs the crane")
equal(reason, "workshopToolMissing", "named as the missing tool")
equipment.crane = true
equal(W.checkProcedure(playerCtx, tractor, {}, shopReplacement), true, "the player changes it with the crane, no staff")
equal(W.checkProcedure(playerCtx, tractor, {}, fieldReplacement), true, "field work needs no lift for the player")
O.hasEquipment = originalHasEquipment

-- Staff: no work without a mechanic.
local ownCtx = W.getContext(OWN, tractor)
ok, reason = W.checkProcedure(ownCtx, tractor, {}, {category = CATEGORIES.FLUID, serviceClass = "service"})
equal(ok, false, "simple work refused without staff")
equal(reason, "ownNeedsStaff", "a mechanic is needed")
equal(badges ~= nil, true, "badges collected")
local ownBadges = W.collectBadges(ownCtx, tractor)
local noStaff = false
for _, badge in ipairs(ownBadges) do
    if badge.text == "ads_ws_badge_own_no_staff" then noStaff = true end
end
equal(noStaff, true, "no-staff badge")
-- Check additional work through the same procedure requirements and rules as a quote.
local function canDoAdditionalWork(ctx, id)
    local procedure = {type = ADS_Maintenance.PROCEDURE_TYPES.ADDITIONAL_WORK, targetId = id}
    local handler = ADS_Maintenance.getProcedureTypeHandler(procedure.type)
    return W.checkProcedure(ctx, tractor, procedure, handler.getRequirements(tractor, procedure))
end
local function checkMissingStaff(id, role, equipmentId)
    local allowed, why, args = canDoAdditionalWork(ownCtx, id)
    equal(allowed, false, id .. " is blocked")
    equal(why, equipmentId and "ownNeedsStaffAndEquipment" or "ownNeedsStaff", id .. " refusal")
    equal(args[1], "$l10n_ads_own_staff_" .. role, id .. " staff")
    if equipmentId then equal(args[3], "$l10n_ads_own_equipment_" .. equipmentId, id .. " equipment") end
end
checkMissingStaff("fullRepaint", "bodyworker", "paintBooth")
checkMissingStaff("bodyProtectiveTreatment", "bodyworker")
checkMissingStaff("engineChipTuning", "diagnostician", "diagnosticBench")
equal(canDoAdditionalWork(W.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, tractor), "fullRepaint"),
    true, "the dealer offers repainting")

-- Hiring: the mechanic first.
local record = O.getRecord(1)
local priced, priceReason = O.priceItems(record, {{kind = O.PLAN_KINDS.HIRE, target = O.ROLES.DIAGNOSTICIAN}})
equal(priced, false, "no diagnostician before a mechanic")
equal(priceReason, "ownPlanNeedsMechanic", "hire order reason")
equal(O.priceItems(record, {{kind = O.PLAN_KINDS.HIRE, target = O.ROLES.DIAGNOSTICIAN},
    {kind = O.PLAN_KINDS.HIRE, target = O.ROLES.MECHANIC}}), true, "with a mechanic in the same plan")
equal(O.priceItems(record, {{kind = O.PLAN_KINDS.HIRE, target = O.ROLES.MECHANIC}}), true, "the mechanic alone")
-- F2: a storekeeper needs the parts storage; selling it needs the storekeeper fired.
;(function()
    local K = O.PLAN_KINDS
    local mech = {kind = K.HIRE, target = O.ROLES.MECHANIC}
    local keeper = {kind = K.HIRE, target = O.ROLES.STOREKEEPER}
    local ok2, why, args = O.priceItems(record, {mech, keeper})
    equal(ok2, false, "storekeeper refused without storage")
    equal(why, "ownPlanNeedsEquipment", "storage reason")
    equal(args ~= nil and args[1] ~= nil, true, "storage reason args")
    equal(O.priceItems(record, {mech, {kind = K.BUY, target = O.EQUIPMENT.PARTS_STORAGE}, keeper}), true,
        "storekeeper with storage in the same plan")
    local savedStaff, savedEquipment = record.staff, record.equipment
    record.staff = {mechanic = 1, storekeeper = 1}
    record.equipment = {partsStorage = true}
    ok2, why = O.priceItems(record, {{kind = K.SELL, target = O.EQUIPMENT.PARTS_STORAGE}})
    equal(ok2, false, "storage sale refused with a storekeeper")
    equal(why, "ownPlanNeedsFire", "fire reason")
    equal(O.priceItems(record, {{kind = K.FIRE, target = O.ROLES.STOREKEEPER},
        {kind = K.SELL, target = O.EQUIPMENT.PARTS_STORAGE}}), true, "fire then sell")
    -- Parts source: without a storekeeper always the storage; with one the
    -- storage by default, new parts when the setting says so.
    record.staff = {mechanic = 1}
    equal(O.getPartsSource(record), O.PARTS_SOURCES.STORAGE, "no storekeeper: storage")
    record.settings = {partsSource = O.PARTS_SOURCES.BUY}
    equal(O.getPartsSource(record), O.PARTS_SOURCES.STORAGE, "setting ignored without a storekeeper")
    record.staff = {mechanic = 1, storekeeper = 1}
    equal(O.getPartsSource(record), O.PARTS_SOURCES.BUY, "storekeeper buys when set")
    record.settings = nil
    equal(O.getPartsSource(record), O.PARTS_SOURCES.STORAGE, "storekeeper uses the storage by default")
    -- The mechanic is fired last.
    record.staff = {mechanic = 2, diagnostician = 1, bodyworker = 1}
    local fireMechanic = {kind = K.FIRE, target = O.ROLES.MECHANIC}
    local okFire, whyFire, argsFire = O.priceItems(record, {fireMechanic})
    equal(okFire, false, "mechanic stays while others work")
    equal(whyFire, "ownPlanMechanicLast", "mechanic last reason")
    equal(argsFire[1], "$l10n_ads_own_staff_diagnostician, $l10n_ads_own_staff_bodyworker", "who works")
    equal(O.priceItems(record, {{kind = K.FIRE, target = O.ROLES.DIAGNOSTICIAN},
        {kind = K.FIRE, target = O.ROLES.BODYWORKER}, fireMechanic}), true, "everyone else first")
    record.staff = {mechanic = 1}
    equal(O.priceItems(record, {fireMechanic}), true, "the mechanic alone can go")
    record.staff, record.equipment = savedStaff, savedEquipment
end)()
print("ADS_OwnWorkshopSite: workshop equipment, mechanic rule and hire order passed")

-- ==========================================================
--                 PARTS FROM STORAGE (C3)
-- ==========================================================

g_currentMission.vehicleSystem = {vehicles = {}}
tractor.configFileName = "tractor.xml"
local replace = {type = ADS_Maintenance.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = "radiator",
    partType = AdvancedDamageSystem.PART_TYPES.OEM}
local replaceNeeds = {category = CATEGORIES.COMPONENT_REPLACEMENT, equipmentLevel = 1,
    serviceClass = "field", operation = "replacement",
    parts = ADS_Maintenance.getProcedurePartRequirement(replace)}
equal(O.needsPhysicalParts(ownCtx), true, "no storekeeper: storage only")
equal(P.usesPhysicalParts(ownCtx, tractor), true, "staff uses parts boxes")
equal(P.usesPhysicalParts(W.getContext(AdvancedDamageSystem.WORKSHOP.DEALER, tractor), tractor), false,
    "the dealer buys the part")
ok, reason = W.checkProcedure(ownCtx, tractor, replace, replaceNeeds)
equal(reason, "playerPartRequired", "staff needs the box in storage")
local originalStaffLevel = O.getStaffLevel
O.getStaffLevel = function(record, role) return role == O.ROLES.STOREKEEPER and 1 or originalStaffLevel(record, role) end
equal(O.needsPhysicalParts(ownCtx), true, "a storekeeper uses the storage by default")
local originalSource = O.getPartsSource
O.getPartsSource = function() return O.PARTS_SOURCES.BUY end
equal(O.needsPhysicalParts(ownCtx), false, "a storekeeper set to buy buys the part")
ok, reason = W.checkProcedure(ownCtx, tractor, replace, replaceNeeds)
equal(reason ~= "playerPartRequired", true, "no box needed when buying")
O.getPartsSource = originalSource
O.getStaffLevel = originalStaffLevel
print("ADS_OwnWorkshopSite: storage parts for the staff passed")

-- ==========================================================
--                     WORKSHOP STORAGE (C5)
-- ==========================================================
;(function()
    local FLUIDS = {
        [11] = {consumableKey = "motorOil", tier = "ORIGINAL"},
        [12] = {consumableKey = "motorOil", tier = "PREMIUM"}
    }
    ADS_Canisters = {
        getFluidInfo = function(fillType) return FLUIDS[fillType] end,
        isParked = function(object) return object.parked == true end,
        isToolItem = function(object) return object.tool == true end
    }
    ADS_Consumables = {getGreaseTierByFillType = function(fillType) return fillType == 21 and "PREMIUM" or nil end}
    ADS_ConsumablePack = {
        isPack = function(object) return object.pack ~= nil end,
        getPartState = function(object)
            return {targetId = object.pack.target, grade = object.pack.grade, quality = object.pack.quality}
        end,
        getSelection = function(object) return 1, object.pack.quality, object.pack.count end
    }
    local function fluidItem(x, fillType, liters, extra)
        local item = {rootNode = {x = x, y = 0, z = 0}, spec_fillUnit = {fillUnits = {{}}},
            getFillUnitFillLevel = function() return liters end,
            getFillUnitFillType = function() return fillType end}
        for key, value in pairs(extra or {}) do item[key] = value end
        return item
    end
    local function box(x, componentId, tier, model, reserved)
        return {rootNode = {x = x, y = 0, z = 0}, ["spec_ADS_TEST.adsSparePartsBox"] = {
            state = {componentId = componentId, tier = tier, vehicleModel = model,
                vehicleName = model .. " name", isPreview = false},
            reservation = {vehicleId = reserved and "v1" or "", workOrderId = reserved and 1 or 0}}}
    end
    g_currentMission.vehicleSystem.vehicles = {
        fluidItem(5, 11, 10), fluidItem(6, 11, 7.5), fluidItem(7, 12, 200),
        fluidItem(8, 11, 10, {parked = true}),
        fluidItem(60, 11, 10),
        fluidItem(9, 21, 800),
        {rootNode = {x = 4, y = 0, z = 0}, pack = {target = "battery", grade = "M", quality = "ORIGINAL", count = 6}},
        {rootNode = {x = 4, y = 0, z = 1}, pack = {target = "battery", grade = "M", quality = "ORIGINAL", count = 0}},
        box(3, "turbocharger", "OEM", "fendt"), box(3, "turbocharger", "OEM", "fendt"),
        box(3, "turbocharger", "PREMIUM", "deutz", true),
        box(3, "oilFilter", "AFTERMARKET", "fendt")
    }
    for _, item in ipairs(g_currentMission.vehicleSystem.vehicles) do
        item.getOwnerFarmId = tractor.getOwnerFarmId
    end
    table.insert(g_currentMission.vehicleSystem.vehicles, fluidItem(5, 11, 99, {getOwnerFarmId = foreign.getOwnerFarmId}))
    point.vehicleShapesInRange = {shapeTractor = true}
    g_time = g_time + 5000
    local sphere, position, radii, centers = getShapeBoundingSphere, getWorldTranslation, 0, 0
    getShapeBoundingSphere = function(node)
        if node == trigger then radii = radii + 1 end
        return sphere(node)
    end
    getWorldTranslation = function(node)
        if node == trigger then centers = centers + 1 end
        return position(node)
    end
    local storage = O.getStorage(tractor)
    equal(radii, 1, "one storage radius per scan")
    equal(centers, 1, "one storage center per scan")
    equal(O.getStorage(nil, point, 2).entries.motorOil.total, 99, "on-foot inventory only counts the specified farm")
    equal(storage.site, point, "storage of the workshop")
    local oil = storage.entries.motorOil
    equal(oil.total, 217.5, "oil in range, held and far canisters skipped")
    equal(#oil.details, 2, "oil per quality")
    equal(oil.detailIndex.ORIGINAL.amount, 17.5, "original oil")
    equal(storage.entries.grease.total, 800, "grease grams")
    equal(storage.entries.grease.group, O.STORAGE_GROUPS.FLUIDS, "grease with fluids")
    equal(storage.entries.battery.total, 6, "battery pallet counted, empty pallet skipped")
    local turbo = storage.entries.turbocharger
    equal(turbo.group, O.STORAGE_GROUPS.PARTS, "component in parts")
    equal(turbo.total, 2, "free boxes only")
    equal(turbo.reserved, 1, "reserved box apart")
    equal(#turbo.details, 2, "per vehicle model and quality")
    equal(storage.entries.oilFilter.group, O.STORAGE_GROUPS.CONSUMABLES, "filter box with consumables")
    local edge = box(40, "turbocharger", "OEM", "fendt")
    local outside = box(40.01, "turbocharger", "OEM", "fendt")
    edge.getOwnerFarmId, outside.getOwnerFarmId = tractor.getOwnerFarmId, tractor.getOwnerFarmId
    g_currentMission.vehicleSystem.vehicles = {edge, outside}
    radii, centers = 0, 0
    local scan = P.scanParts(tractor)
    equal(radii, 1, "parts scan reads the radius once")
    equal(centers, 1, "parts scan reads the center once")
    equal(#scan.boxes, 1, "the exact workshop boundary is inclusive")
    equal(scan.boxes[1], edge, "the more distant box is unavailable")
    trigger.x = 1
    equal(#P.scanParts(tractor).boxes, 2, "a moved site is measured in the next scan")
    trigger.radius = 8
    equal(#P.scanParts(tractor).boxes, 0, "a resized trigger is measured in the next scan")
    trigger.x, trigger.radius = 0, 10
    getShapeBoundingSphere, getWorldTranslation = sphere, position
    point.vehicleShapesInRange = {}
    g_time = g_time + 5000
    equal(#O.getStorage(tractor).list, 0, "no storage outside the workshop")
    ADS_Canisters, ADS_Consumables, ADS_ConsumablePack = nil, nil, nil
    g_currentMission.vehicleSystem.vehicles = {}
    print("ADS_OwnWorkshopSite: workshop storage passed")
end)()

-- ==========================================================
--                STAFF ORDER PARTS RESERVATION
-- ==========================================================
;(function()
    local M = ADS_Maintenance
    local STATUS = M.WORK_ORDER_STATUS
    local savedComponents, savedFarmManager, savedFarmClass = ADS_Components, g_farmManager, FarmManager
    local savedIsServer = g_currentMission.getIsServer
    g_currentMission.getIsServer = function() return true end
    local farm = {money = 1000000}
    FarmManager = {SPECTATOR_FARM_ID = 0}
    g_farmManager = {getFarmById = function() return farm end}
    ADS_Components = {
        getComponentDefinition = function()
            return {workshop = {requires = {replacement = {}}, serviceClass = "field",
                priceRatio = 0.02, laborHours = {replacement = 1}}}
        end,
        getComponentState = function() return {} end
    }
    local upgrades = O.getRecord(1)
    local savedStaff, savedEquipment, savedSettings, savedBays =
        upgrades.staff, upgrades.equipment, upgrades.settings, upgrades.bays
    equal(ADS_WorkshopState.update(O.STATE_MODULE, 1, function(data)
        data.staff = {mechanic = 3, storekeeper = 1}
        data.equipment = {partsStorage = true}
        data.settings = {partsSource = O.PARTS_SOURCES.STORAGE}
        data.bays = {}
    end), true, "staff and storage settings synchronized")
    g_currentMission.environment.dayTime = 10 * 3600000
    W.invalidateContexts()
    point.vehicleShapesInRange = {}
    g_currentMission.vehicleSystem.vehicles = {}
    local SPEC = "spec_ADS_TEST.adsSparePartsBox"

    local function newJob(id, model, tier)
        local vehicle = newVehicle(0, 0)
        vehicle.uniqueId, vehicle.configFileName, vehicle.isServer = id, model, true
        vehicle.getPrice = function() return 100000 end
        vehicle.getIsOperating = function() return false end
        vehicle.spec_AdvancedDamageSystem.currentState = AdvancedDamageSystem.STATUS.READY
        vehicle.spec_AdvancedDamageSystem.maintainability = 1
        vehicle.spec_AdvancedDamageSystem.nextWorkOrderId = 1
        point.vehicleShapesInRange[id] = true
        g_currentMission.nodeToObject[id] = vehicle
        local box = {rootNode = {x = 5, y = 0, z = 0}, uniqueId = id .. "Box", isServer = true,
            getOwnerFarmId = vehicle.getOwnerFarmId,
            [SPEC] = {state = {componentId = "radiator", tier = tier or "OEM", vehicleModel = model},
                reservation = {vehicleId = "", workOrderId = 0}}}
        table.insert(g_currentMission.vehicleSystem.vehicles, vehicle)
        table.insert(g_currentMission.vehicleSystem.vehicles, box)
        return vehicle, box
    end

    local descriptor = {type = M.PROCEDURE_TYPES.REPLACE_COMPONENT, targetId = "radiator",
        partType = AdvancedDamageSystem.PART_TYPES.OEM}
    local first, firstBox = newJob("staffFirst", "modelA.xml")
    local second, secondBox = newJob("staffSecond", "modelB.xml")
    local draft = M.createWorkOrder(first, OWN)
    equal(draft ~= nil, true, "staff draft created")
    equal(M.addWorkOrderProcedure(first, descriptor) ~= nil, true, "boxed replacement added")
    equal(W.canProgressWorkOrder(W.getContext(OWN, first), first, draft), true, "draft progress check")
    equal(ADS_SparePartsBox.isReserved(firstBox), false, "draft check leaves box free")
    equal(draft.procedures[1].partBoxId, nil, "draft check does not bind a box")
    equal(M.startWorkOrder(first), true, "staff starts with exactly one matching box")
    equal(draft.status, STATUS.RUNNING, "staff order running")
    equal(ADS_SparePartsBox.getReservation(firstBox), first.uniqueId, "first order owns its box")
    equal(draft.procedures[1].partBoxId, firstBox.uniqueId, "first procedure bound to box")
    equal(ADS_SparePartsBox.isReserved(secondBox), false, "other model's box remains free")
    equal(M.submitWorkOrder(second, OWN, {descriptor}), true, "second staff order starts in same area")
    equal(ADS_SparePartsBox.getReservation(secondBox), second.uniqueId, "second order owns its box")
    equal(P.releaseStaleReservations(), 0, "running orders keep their reservations")

    local missing, missingBox = newJob("staffMissing", "modelC.xml")
    missingBox.rootNode.x = 100
    local started, why = M.submitWorkOrder(missing, OWN, {descriptor})
    equal(started, false, "missing box still blocks staff")
    equal(why, "playerPartRequired", "missing box reason")
    equal(missing.spec_AdvancedDamageSystem.workOrder, nil, "failed submission clears draft")
    equal(ADS_SparePartsBox.isReserved(missingBox), false, "failed submission takes no box")
    missingBox.rootNode.x = 5
    started, why = M.submitWorkOrder(missing, OWN, {descriptor}, nil, nil, nil, 100)
    equal(started, false, "changed confirmation price refused")
    equal(why, "priceChanged", "price drift reason")
    equal(ADS_SparePartsBox.isReserved(missingBox), false, "price refusal leaves box free")
    farm.money = -1
    local balanceChanges = 0
    farm.changeBalance = function(self, amount)
        balanceChanges = balanceChanges + 1
        self.money = self.money + amount
    end
    local free, freeBox = newJob("staffFree", "modelFree.xml")
    equal(M.submitWorkOrder(free, OWN, {descriptor}, nil, nil, nil, 0), true,
        "free order starts with a negative balance")
    equal(free.spec_AdvancedDamageSystem.workOrder.paidAmount, 0, "free order paid amount")
    equal(ADS_SparePartsBox.getReservation(freeBox), free.uniqueId, "free order reserves its box")
    equal(farm.money, -1, "free order leaves debt unchanged")
    equal(balanceChanges, 0, "free order makes no balance change")

    W.registerQuoteAdjuster("testPaymentFee", {adjust = function()
        return {{id = "testPaymentFee", kind = "surcharge", amount = 100}}
    end})
    started, why = M.submitWorkOrder(missing, OWN, {descriptor})
    equal(started, false, "insufficient funds refused")
    equal(why, "insufficientFunds", "payment refusal reason")
    equal(ADS_SparePartsBox.isReserved(missingBox), false, "payment refusal releases box")
    farm.money = 1000000
    equal(M.submitWorkOrder(missing, OWN, {descriptor}), true, "retry succeeds without reservation sweep")
    equal(farm.money, 999900, "paid order charges its quoted price")
    equal(balanceChanges, 1, "only the successful paid order changes the balance")
    W.unregisterQuoteAdjuster("testPaymentFee")

    -- Running orders still replace a box moved outside the workshop.
    firstBox.rootNode.x = 100
    local _, substitute = newJob("staffSpare", "modelA.xml")
    substitute.getOwnerFarmId = function() return 2 end
    equal(W.canProgressWorkOrder(W.getContext(OWN, first), first, draft), false, "cannot use foreign spare")
    equal(ADS_SparePartsBox.isReserved(substitute), false, "other farm keeps its spare")
    substitute.getOwnerFarmId = first.getOwnerFarmId
    equal(W.canProgressWorkOrder(W.getContext(OWN, first), first, draft), true, "running order substitutes box")
    equal(ADS_SparePartsBox.isReserved(firstBox), false, "distant box released")
    equal(ADS_SparePartsBox.getReservation(substitute), first.uniqueId, "substitute belongs to running order")
    equal(draft.procedures[1].partBoxId, substitute.uniqueId, "running procedure rebound")

    ADS_WorkshopState.update(O.STATE_MODULE, 1, function(data)
        data.staff, data.equipment, data.settings, data.bays =
            savedStaff, savedEquipment, savedSettings, savedBays
    end)
    g_currentMission.getIsServer = savedIsServer
    ADS_Components, g_farmManager, FarmManager = savedComponents, savedFarmManager, savedFarmClass
    W.invalidateContexts()
    print("ADS_OwnWorkshopSite: staff order start, separate reservations, failure cleanup and substitution passed")
end)()

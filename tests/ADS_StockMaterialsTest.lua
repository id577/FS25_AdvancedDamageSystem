-- Stock materials of the own workshop staff (D1, claude/self-service-plan.md):
-- without a storekeeper the staff takes fluids, grease, battery and air
-- filter from the workshop storage: opened drums, opened canisters, full
-- drums, full canisters; an empty canister stays; the purchase cost
-- moves with the material.
-- Run with: python tests/run_tests.py ADS_StockMaterialsTest.lua
dofile("scripts/ADS_Units.lua")

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

unpack = unpack or table.unpack
table.unpack = table.unpack or unpack
math.log10 = math.log10 or function(value) return math.log(value) / math.log(10) end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or tonumber(fallback) or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getVehicleCapability = function() return false end,
    getIsElectricVehicle = function() return false end
}
ADS_Factors = {get = function() return 0 end, getEventCount = function() return 0 end}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    beginEffectUpdateBatch = function() end, endEffectUpdateBatch = function() end,
    resolveEffectForComponent = function() return 1 end,
    didCrossEffectThreshold = function() return false end,
    didResolvedEffectBucketChange = function() return false end,
    raiseDirty = function() end, markDirty = function() end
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
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
ADS_Consumables = ADS_Consumables or {}
ADS_Consumables.getMaintenanceComponentHours = function() return 0 end
ADS_Consumables.getMaintenanceRecord = ADS_Consumables.getMaintenanceRecord or function() return {badMs = {}} end
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")



local P = ADS_PlayerWorkshop
local M = ADS_Maintenance
do
    local box = {spec_ADS_TEST = {}}
    box["spec_ADS_TEST.adsSparePartsBox"] = {state = {
        isUsed = true, resource = 1, stress = 0, defect = true, defectRevealed = false, breakdowns = ""
    }}
    local mode = ADS_OwnWorkshop.USED_PARTS.NONE
    equal(P.isBoxAllowed(box, mode), true, "hidden defect does not reject a nearly new used part")
    box["spec_ADS_TEST.adsSparePartsBox"].state.defect = false
    equal(P.isBoxAllowed(box, mode), true, "client sees same eligibility for hidden defect")
    box["spec_ADS_TEST.adsSparePartsBox"].state.defectRevealed = true
    equal(P.isBoxAllowed(box, mode), false, "revealed defect rejects a nearly new used part")
end
ToolType = ToolType or {UNDEFINED = 0}
FillType = FillType or {UNKNOWN = 0}

-- Stubs of the physical items.
function getWorldTranslation(node) return node.x, 0, 0 end
function worldToLocal(_, x, y, z) return x, y, z end
ADS_Canisters = ADS_Canisters or {}
local fluids = {[1] = {consumableKey = "motorOil", tier = "ORIGINAL"}, [2] = {consumableKey = "motorOil", tier = "PREMIUM"}}
ADS_Canisters.getFluidInfo = function(fillType) return fluids[fillType] end
ADS_Canisters.getCanisterFluid = function(object) return object.canister and 1 or nil end
ADS_Canisters.isEmptyVolume = function(liters) return liters <= 0.001 end
ADS_Canisters.isParked = function(object) return object.parked == true end
ADS_Canisters.isToolItem = function() return false end
local costs = {}
ADS_ServiceMaterial = {consumeCost = function(object, amount, total)
    local cost = (costs[object] or 0) * amount / total
    costs[object] = (costs[object] or 0) - cost
    return cost
end}
local function container(name, level, capacity, canister, fillType)
    local object = {name = name, level = level, canister = canister, isServer = true,
        rootNode = {x = 2}, owner = 1, spec_fillUnit = {fillUnits = {{}}}}
    function object:getFillUnitFillLevel() return self.level end
    function object:getFillUnitFillType() return fillType or 1 end
    function object:getFillUnitCapacity() return capacity end
    function object:getOwnerFarmId() return self.owner end
    function object:addFillUnitFillLevel(farmId, _, delta)
        self.chargedFarm = farmId
        self.level = self.level + delta
        return delta
    end
    function object:delete() self.isDeleted = true end
    costs[object] = level  -- 1 per litre
    return object
end

local fullCan = container("fullCan", 10, 10, true)
local openCan = container("openCan", 4, 10, true)
local fullDrums = container("fullDrums", 400, 800, false)
local openDrum = container("openDrum", 330, 800, false)
local premium = container("premium", 10, 10, true, 2)
local held = container("held", 10, 10, true); held.parked = true
local vehicle = {isServer = true, rootNode = {x = 0}, getOwnerFarmId = function() return 1 end}
g_currentMission.vehicleSystem = {vehicles = {fullCan, openCan, fullDrums, openDrum, premium, held}}
local inventory = P.scanParts(vehicle)
equal(#inventory.stock, 6, "held canister skipped, opened drum apart")
local need = {kind = P.STOCK_KINDS.FLUID, key = "motorOil", tier = "ORIGINAL", amount = 150}
local order = {}
for _, source in ipairs(P.getStockSources(need, inventory)) do order[#order + 1] = source.object.name end
equal(table.concat(order, ","), "openDrum,openCan,openDrum,fullDrums,fullCan", "use order")
equal(P.getStockAmount(need, inventory), 744, "original oil on the shelves")
print("ADS_StockMaterials: sources and order passed")

-- Taking 140 l: the opened drum gives 130, the opened canister 4 and the
-- next full drum of that pallet the rest.
local ok, cost = P.takeStock(vehicle, {kind = P.STOCK_KINDS.FLUID, key = "motorOil", tier = "ORIGINAL",
    amount = 140}, inventory)
equal(ok, true, "taken")
equal(openDrum.level, 194, "opened drum, then its next drum")
equal(openCan.level, 0, "opened canister emptied")
equal(openCan.isDeleted, nil, "empty canister kept for refilling")
equal(fullDrums.level, 400, "full drums untouched")
equal(fullDrums.isDeleted, nil, "a drum pallet stays")
equal(math.floor(cost + 0.5), 140, "purchase cost moves with the litres")
equal(fullCan.level, 10, "full canister untouched")
local tooMuch = P.takeStock(vehicle, {kind = P.STOCK_KINDS.FLUID, key = "motorOil", tier = "PREMIUM",
    amount = 20}, inventory)
equal(tooMuch, false, "not enough premium")
equal(premium.level, 10, "nothing taken when short")
print("ADS_StockMaterials: taking passed")

-- Quotes are snapshots. A second farm can move or acquire the only
-- compatible box while an order is waiting for its turn in the workshop.
do
    local savedTier = ADS_Consumables.getGreaseTierByFillType
    ADS_Consumables.getGreaseTierByFillType = function(index) return index == 99 and "PREMIUM" or nil end
    local function greaseBox(owner)
        local box = container("grease", 40, 4000, false, 99)
        box.configFileName, box.owner = "objects/greaseCartridge/greaseCartridgeBox.xml", owner
        return box
    end
    local own, other = greaseBox(1), greaseBox(2)
    local job = {status = M.WORK_ORDER_STATUS.DRAFT, mechanicFarmId = 0}
    vehicle.spec_AdvancedDamageSystem = {workOrder = job}
    local grease = {kind = P.STOCK_KINDS.GREASE, key = "grease", tier = "PREMIUM", amount = 40}
    g_currentMission.vehicleSystem.vehicles = {other, own}
    g_currentMission.accessHandler = {canFarmAccess = function(_, farmId, item)
        return farmId == item.owner and not item.blocked
    end}
    local quote = P.scanParts(vehicle)
    equal(P.getStockAmount(grease, quote), 40, "only this farm's grease is in the quote")
    equal(quote.stock[1].object, own, "foreign box excluded")
    job.status = M.WORK_ORDER_STATUS.RUNNING
    own.owner = 2
    local function unexpectedApply() error("must check access before applying lubrication") end
    equal(P.takeStock(vehicle, grease, quote, nil, unexpectedApply), false, "owner changed after quote")
    own.owner, own.rootNode.x = 1, 100
    equal(P.takeStock(vehicle, grease, quote, nil, unexpectedApply), false, "box moved away after quote")
    own.rootNode.x, own.blocked = 2, true
    equal(P.takeStock(vehicle, grease, quote, nil, unexpectedApply), false, "game denies access")
    equal(costs[own], 40, "failed withdrawals preserve cost")
    equal(own.level, 40, "failed withdrawals preserve stock")
    own.blocked = nil
    equal(P.takeStock(vehicle, grease, quote), true, "owner can use the returned box")
    equal(own.chargedFarm, 1, "owner issued the withdrawal")
    equal(own.isDeleted, true, "owner's empty box removed")
    equal(other.level, 40, "other farm's box remains full")
    equal(other.isDeleted, nil, "other farm's box not removed")
    local savedGuest, savedDistance = ADS_OwnWorkshop.getGuestSite, ADS_OwnWorkshop.getSiteDistance
    ADS_OwnWorkshop.getGuestSite = function(_, order) return order == job and {} or nil end
    ADS_OwnWorkshop.getSiteDistance = function() return 1 end
    job.guestProviderFarmId = 2
    local customer = greaseBox(1)
    g_currentMission.vehicleSystem.vehicles = {customer, other}
    equal(P.getStockAmount(grease, P.scanParts(vehicle)), 40, "guest only sees provider materials")
    equal(P.takeStock(vehicle, grease, quote), true, "guest order uses the assigned provider")
    equal(other.chargedFarm, 2, "provider issued the withdrawal")
    equal(customer.level, 40, "guest's own material stays untouched")
    ADS_OwnWorkshop.getGuestSite, ADS_OwnWorkshop.getSiteDistance = savedGuest, savedDistance
    vehicle.spec_AdvancedDamageSystem, g_currentMission.accessHandler = nil, nil
    ADS_Consumables.getGreaseTierByFillType = savedTier
end

do
    local nearlyEmpty = container("nearlyEmpty", 4.005, 10, true)
    local lastDrop = container("lastDrop", 4.0005, 10, true)
    local fluidNeed = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 4}
    g_currentMission.vehicleSystem.vehicles = {nearlyEmpty}
    local stock = P.scanParts(vehicle)
    equal(P.takeStock(vehicle, fluidNeed, stock), true, "canister supplied the requested four litres")
    equal(math.floor(nearlyEmpty.level * 1000 + 0.5), 5, "usable residue remains in the canister")
    stock.stock = {}
    P.collectStockSources(nearlyEmpty, stock.stock)
    equal(#stock.stock, 1, "usable residue remains available to the workshop")
    g_currentMission.vehicleSystem.vehicles = {lastDrop}
    stock = P.scanParts(vehicle)
    equal(P.takeStock(vehicle, fluidNeed, stock), true, "last-drop canister supplied the requested four litres")
    equal(lastDrop.level, 0, "residue below the canister threshold is cleared")
    equal(lastDrop.isDeleted, nil, "drained canister kept for refilling")
    equal(costs[lastDrop], 0, "a later refill cannot inherit purchase cost from the cleared residue")
end

-- Every drum of a pallet is a source of its own with its own fill unit,
-- fluid and cost; a drum of another fluid beside it stays untouched.
do
    local palletSpec = "spec_ADS_TEST.adsBarrelPallet"
    local savedOilBarrels = ADS_OilBarrels
    ADS_OilBarrels = {PALLET_SPEC = palletSpec, getLabelKey = function() return "motor_oil_original" end}
    dofile("scripts/items/ADS_BarrelPallet.lua")
    local pallet = container("trackedDrums", 400, 800, false)
    local drumTypes, drumLiters = {1, 1, 1, 1, 2}, {70, 0, 130, 200, 90}
    pallet[palletSpec] = {drums = {}}
    for index in ipairs(drumLiters) do pallet[palletSpec].drums[index] = {present = true, cost = 0} end
    pallet.spec_fillUnit = {fillUnits = drumLiters}
    pallet.getFillUnitFillLevel = function(_, index) return drumLiters[index] end
    pallet.getFillUnitCapacity = function() return 200 end
    pallet.getFillUnitFillType = function(_, index) return drumTypes[index] end
    pallet.addFillUnitFillLevel = function(_, _, index, delta)
        drumLiters[index] = drumLiters[index] + delta
        return delta
    end

    local opened = container("opened", 4, 10, true)
    g_currentMission.vehicleSystem.vehicles = {fullCan, pallet, opened}
    local stock = P.scanParts(vehicle)
    local fluidNeed = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 75}
    local sources = P.getStockSources(fluidNeed, stock)
    equal(#sources, 5, "each occupied physical drum is listed")
    equal(sources[1].drumIndex, 1, "emptiest opened drum first")
    equal(sources[2].drumIndex, 3, "second opened drum before canister")
    equal(sources[3].object, opened, "opened canister before full drum")
    equal(sources[4].drumIndex, 4, "full drum after opened sources")
    equal(sources[5].object, fullCan, "full canister last")
    equal(P.getStockAmount(fluidNeed, stock), 414, "only drums with this fluid count")
    equal(P.takeStock(vehicle, fluidNeed, stock), true, "oil taken from tracked pallet")
    equal(drumLiters[1], 0, "the first open drum has been drained")
    equal(drumLiters[2], 0, "the empty drum is untouched")
    equal(drumLiters[3], 125, "the second open drum gave the balance")
    equal(drumLiters[4], 200, "the last drum of this fluid stayed full")
    equal(drumLiters[5], 90, "the drum with another fluid is untouched")
    equal(opened.level, 4, "opened canister untouched")
    ADS_OilBarrels = savedOilBarrels
end

-- A canister kept in a tri-wall pallet near the vehicle: listed only when
-- scanParts allows it, and taken out of the pallet when it is used.
do
    local stored = container("stored", 10, 10, true, 2); stored.parked = true
    local list = {}
    P.collectStockSources(stored, list)
    equal(#list, 0, "a parked canister is skipped by default")
    P.collectStockSources(stored, list, true)
    equal(#list, 1, "a pallet-supplied canister is listed")
    local pulled = {}
    g_currentMission.vehicleSystem.vehicles = {stored}
    ADS_TriWallPallet = {getSupplyPallet = function() return {} end, pullToVehicleServer = function(item, target)
        pulled[#pulled + 1] = item
        item.parked = false
        return true
    end}
    local ok = P.takeStock(vehicle, {kind = P.STOCK_KINDS.FLUID, key = "motorOil", tier = "PREMIUM",
        amount = 3}, {stock = list})
    equal(ok, true, "taken from the pallet canister")
    equal(pulled[1], stored, "the canister comes out of the pallet")
    equal(stored.level, 7, "litres taken")
    ADS_TriWallPallet = nil
    print("ADS_StockMaterials: tri-wall pallet supply passed")
end

-- An order needs all of its material at once.
local inv2 = {stock = {}}
P.collectStockSources(container("c1", 10, 10, true), inv2.stock)
local savedNeed = P.getStockNeed
P.getStockNeed = function(_, procedure) return procedure.need end
equal(P.checkOrderStock(vehicle, {{need = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 6}},
    {need = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 6}}}, inv2), false, "12 l from 10 l")
equal(P.checkOrderStock(vehicle, {{need = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 6}},
    {stockCost = 3, need = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 6}}}, inv2), true,
    "taken material is not counted again")
P.getStockNeed = savedNeed
print("ADS_StockMaterials: order check passed")

-- Which procedures take stock.
local types = M.PROCEDURE_TYPES
equal(P.isStockProcedure({type = types.REPLACE_FLUID, targetId = "motorOil"}), true, "fluid change")
equal(P.isStockProcedure({type = types.LUBRICATE, targetId = "chassisLubrication"}), true, "lubrication")
equal(P.isStockProcedure({type = types.REPLACE_CONSUMABLE, targetId = "battery"}), true, "battery")
equal(P.isStockProcedure({type = types.REPLACE_CONSUMABLE, targetId = "oilFilter"}), false, "boxed filter")
equal(P.isStockProcedure({type = types.REPAIR_COMPONENT, targetId = "radiator"}), false, "repair")
equal(P.isPartShortageReason("stockMaterialMissing"), true, "planning allowed when short")
print("ADS_StockMaterials: procedures passed")

-- The server records only matching stock and refreshes the same hold on a
-- partial refill. The save and multiplayer stream use this same serializer.
dofile("scripts/core/ADS_PartsShop.lua")
local W = ADS_Workshop
local procedure = {type = types.REPLACE_FLUID, targetId = "motorOil", consumableQuality = "ORIGINAL",
    need = {kind = "fluid", key = "motorOil", tier = "ORIGINAL", amount = 25}}
local job = {status = M.WORK_ORDER_STATUS.RUNNING, procedures = {procedure}, completedProcedures = {}}
vehicle.spec_AdvancedDamageSystem = {workOrder = job}
local dirty = 0
M.raiseDirty = function() dirty = dirty + 1 end
W.isOpen = function() return true end
P.usesPhysicalParts = function() return true end
P.canBuyMissingParts = function() return false end
P.getStockNeed = function(_, step) return step.need end
P.scanParts = function() return inv2 end
local strings = {
    ads_ws_hold_part_lost = "Box lost",
    ads_ws_stock_waiting = "Waiting for %s", ads_ws_stock_shortage = "%s (%s) %s / %s / %s",
    ads_ws_consumable_motor_oil = "Engine oil", ads_ws_quality_original = "Original",
    ads_ws_liters_unit = "L", ads_unit_gram_short = "g", ads_own_storage_pieces = "%d pcs.",
    ads_grease_type_premium = "Bearing grease", ads_ws_quality_premium = "Premium",
    ads_ws_consumable_air_filter = "Air filter", ads_ws_consumable_oil_filter = "Oil filter"
}
g_i18n.getText = function(_, key) return strings[key] or key end
M.processWorkOrder(vehicle, 100)
equal(dirty, 1, "first hold")
M.processWorkOrder(vehicle, 100)
equal(dirty, 1, "unchanged shortage")
inv2.stock[1].amount = 18
inv2.stock[2] = {object = premium, kind = "fluid", key = "motorOil", tier = "PREMIUM", amount = 50}
M.processWorkOrder(vehicle, 100)
equal(dirty, 2, "partial refill")
local restored = M.deserializeWorkOrder(M.serializeWorkOrder(job))
local short, detail = W.formatHoldStatus(restored.hold)
equal(short, "Waiting for Engine oil", "fleet label")
equal(detail, "Engine oil (Original) 25 L / 18 L / 7 L", "only compatible oil")
inv2.stock[1].amount = 25
equal(W.canProgressWorkOrder({}, vehicle, job), true, "refilled")
procedure.type, procedure.targetId = types.LUBRICATE, "chassisLubrication"
procedure.need = {kind = "grease", key = "grease", tier = "PREMIUM", amount = 12.25}
M.processWorkOrder(vehicle, 100)
equal(select(2, W.formatHoldStatus(job.hold)), "Bearing grease (Premium) 12.25 g / 0 g / 12.25 g", "grease")
procedure.type, procedure.targetId = types.REPLACE_CONSUMABLE, "airFilter"
procedure.need = {kind = "pack", key = "airFilter", tier = "ORIGINAL", grade = "M", amount = 1}
M.processWorkOrder(vehicle, 100)
equal(select(2, W.formatHoldStatus(job.hold)), "Air filter M (Original) 1 pcs. / 0 pcs. / 1 pcs.", "graded filter")
procedure.targetId = "oilFilter"
M.processWorkOrder(vehicle, 100)
equal(select(2, W.formatHoldStatus(job.hold)), "Oil filter (Original) 1 pcs. / 0 pcs. / 1 pcs. · Box lost",
    "boxed filter preserves the reason")
job.hold = {labelKey = "ads_ws_hold_stock_storage"}
equal(W.formatHoldStatus(M.deserializeWorkOrder(M.serializeWorkOrder(job)).hold),
    "ads_ws_hold_stock_storage", "older order fallback")

-- The workshop card and the fleet card use the same localized details.
Class = function() return {} end
dofile("gui/pages/ADS_InGameMenuFrame.lua")
local function newText()
    return {setText = function(self, value) self.text = value end, setTextColor = function() end}
end
local frame = {fleetInvestValue = newText(), fleetHoldText = newText()}
local vehicleSpec = M.getVehicleSpec(vehicle)
local savedState, savedOrder = vehicleSpec.currentState, vehicleSpec.workOrder
vehicleSpec.currentState, vehicleSpec.workOrder = AdvancedDamageSystem.STATUS.MAINTENANCE, restored
ADS_InGameMenuFrame.updateFleetInvestment(frame, vehicle, nil)
equal(frame.fleetHoldText.text, detail, "fleet card of a waiting order")
vehicleSpec.workOrder = nil
ADS_InGameMenuFrame.updateFleetInvestment(frame, vehicle, nil)
equal(frame.fleetHoldText.text, "", "no shortage without a held order")
vehicleSpec.currentState, vehicleSpec.workOrder = savedState, savedOrder
dofile("gui/dialogs/workshop/ADS_WorkshopDialog.lua")
vehicle.getWorkOrder = function() return restored end
local dialog = {vehicle = vehicle}
ADS_WorkshopDialog.updateServiceProgressText(dialog)
equal(dialog.workProgressOperationValue, detail, "workshop card")

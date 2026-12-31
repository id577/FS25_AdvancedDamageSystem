-- Manual service accounting: daily history groups, partial material use,
-- purchase-cost carry-over, replacement counters and save/network symmetry.
-- Run from the mod root with a Lua 5.1+ host.

local function equal(actual, expected, message)
    assert(actual == expected, string.format("%s: expected %s, got %s",
        message, tostring(expected), tostring(actual)))
end

local function near(actual, expected, message)
    assert(type(actual) == "number" and math.abs(actual - expected) < 0.00001,
        string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
g_currentModName, g_currentModDirectory = "ADS", ""
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance",
        REPAIR = "repair", BROKEN = "broken"},
    sanitizeNumber = function(value, fallback, minimum, maximum)
        local result = tonumber(value) or fallback or 0
        if minimum ~= nil then result = math.max(result, minimum) end
        if maximum ~= nil then result = math.min(result, maximum) end
        return result
    end,
    getVehicleCapability = function() return false end
}
ADS_Components = {
    hasComponentSystem = function() return true end,
    getComponentSystemResource = function() return 1 end,
    createComponentSnapshot = function() return {} end,
    getComponentDefinition = function() return nil end
}
ADS_VehicleProfile = {
    getFluidCapacity = function() return 10 end,
    getConsumableGrade = function() return "S" end,
    getFluidCapacityFamily = function() return "other" end,
    getCatalogValue = function() return nil end
}
AdvancedDamageSystem.getVehicleCapabilities = function() return {} end
AdvancedDamageSystem.hasStoreCategory = function() return false end
ADS_VehiclePerformance = {createEffectSnapshot = function() return {} end}
g_currentMission = {
    environment = {currentDayInPeriod = 1, currentPeriod = 2, currentYear = 3},
    accessHandler = {canPlayerAccess = function() return true end}
}
g_i18n = {
    getText = function(_, key) return key end,
    formatMoney = function(_, price) return tostring(price) end
}
Class = function(class) return {__index = class} end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
MessageDialog = {}
Vehicle = {xmlSchemaSavegame = {register = function() end}}
VehiclePropertyState = {SHOP_CONFIG = 0}
SpecializationUtil = {}
XMLValueType = {FLOAT = "float"}
StoreItemUtil = {}
ToolType = {UNDEFINED = 0}
local sent = {}
g_server = {broadcastEvent = function(_, event) sent[#sent + 1] = event end}
g_fillTypeManager = {getFillTypeNameByIndex = function() return "ADS_MOTOR_OIL_PREMIUM" end}
FillType = {UNKNOWN = 0}
MathUtil = {
    round = function(value) return math.floor(value + 0.5) end,
    vector2Length = function(x, z) return math.sqrt(x * x + z * z) end
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/items/ADS_Canisters.lua")
dofile("scripts/items/ADS_ConsumablePack.lua")
dofile("scripts/items/ADS_OilDispenser.lua")
dofile("scripts/items/ADS_BarrelPallet.lua")
dofile("scripts/events/ADS_LogEntrySyncEvent.lua")
dofile("scripts/ADS_Units.lua")
dofile("gui/dialogs/ADS_MaintenanceLogDialog.lua")

local M, material = ADS_Maintenance, ADS_ServiceMaterial
local types = M.PROCEDURE_TYPES
local materialSpec = "spec_ADS.adsServiceMaterial"
local receiptOnlyVehicle = {
    isServer = true,
    spec_AdvancedDamageSystem = {maintenanceLog = {}, realOperatingTime = 100 * 3600000},
    getConditionLevel = function() error("manual service must not read vehicle condition") end,
    getActiveBreakdowns = function() error("manual service must not read hidden breakdowns") end
}
local receipt = M.recordManualService(receiptOnlyVehicle, types.REPLACE_CONSUMABLE, "airFilter", "PREMIUM", 45, nil, true, true)
equal(receipt.conditionData, nil, "manual work succeeds without querying inspection state")
near(receipt.operatingHours, 100, "manual work counter is independent of inspection state")
local function vehicle(hours)
    local result = {
        isServer = true,
        spec_AdvancedDamageSystem = {
            maintenanceLog = {}, realOperatingTime = (hours or 100) * 3600000,
            adsDirtyFlag_consumables = 1, year = 1, reliability = 1, maintainability = 1,
            batterySoc = 0.9
        },
        raiseDirtyFlags = function() end,
        getConditionLevel = function() return 1 end,
        getActiveBreakdowns = function() return {} end,
        getOperatingTime = function(self) return self.spec_AdvancedDamageSystem.realOperatingTime end,
        getOwnerFarmId = function() return 1 end,
        getDistanceToNode = function() return 1 end,
        getIsMotorStarted = function() return false end,
        getIsSynchronized = function() return true end,
        getFullName = function() return "Test vehicle" end
    }
    ADS_Consumables.normalizeState(result)
    return result
end

local function supply(cost, liters, filename)
    return {
        isServer = true, customEnvironment = "ADS", configFileName = filename,
        [materialSpec] = {remainingCost = cost, dirtyFlag = 1},
        liters = liters or 10,
        raiseDirtyFlags = function() end,
        getFillUnitFillType = function() return 1 end,
        getFillUnitFillLevel = function(self) return self.liters end,
        getFillUnitCapacity = function(self) return self.capacity or 10 end,
        getFillUnitSupportsFillType = function() return true end,
        getOwnerFarmId = function() return 1 end,
        addFillUnitFillLevel = function(self, _, _, amount)
            self.liters = self.liters + amount
            return amount
        end
    }
end

-- Overview consumes the confirmed report, not the current simulation state.
-- Manual work confirms its own result without turning into an inspection.
local servicedVehicle = vehicle(120)
local servicedSpec = servicedVehicle.spec_AdvancedDamageSystem
local servicedOil = servicedSpec.consumables.motorOil
servicedOil.level, servicedOil.quality = 0.4, 0.3
servicedSpec.consumables.oilFilter.clogging = 0.9
servicedSpec.consumables.coolant.level = 0.2
local servicedBaseline = M.addEntryToMaintenanceLog(servicedVehicle,
    AdvancedDamageSystem.STATUS.INSPECTION, "NONE", "NONE", false, 0)
local originalReport = M.getConfirmedData(servicedVehicle)
near(ADS_Consumables.addFluidVolume(servicedVehicle, "motorOil", 5, "PREMIUM"), 5,
    "manual work adds oil before confirming its result")
local manualOil = M.recordManualService(servicedVehicle, types.TOP_UP_FLUID,
    "motorOil", "PREMIUM", 5, 5, true, true)
local manualReport = M.getConfirmedData(servicedVehicle)
local confirmedOil = manualReport.items.consumables.motorOil
near(confirmedOil.fields.level, 0.9, "manual top-up confirms the achieved level")
near(confirmedOil.fields.quality, 0.3, "top-up preserves the last measured quality")
equal(M.getConsumableRecommendation(confirmedOil.fields, "fluid", "motorOil"), "critical",
    "bad oil still needs replacement after topping up")
equal(confirmedOil.sources.level.entry, manualOil, "manual work is the new level source")
near(confirmedOil.sources.level.operatingHours, 120, "manual confirmation uses the work counter")
equal(manualReport.latestInspection.entry, servicedBaseline, "manual work keeps the inspection date")
near(manualReport.condition, originalReport.condition, "manual work keeps aggregate condition")
near(manualReport.items.consumables.coolant.fields.level, 0.2, "other consumables stay unchanged")
equal(manualOil.servicedConsumables.motorOil.quality, nil, "top-up stores no unmeasured quality")
equal(manualOil.servicedConsumables.coolant, nil, "work result contains only the serviced target")
ADS_Consumables.addFluidVolume(servicedVehicle, "coolant", 8, "ORIGINAL")
M.recordManualService(servicedVehicle, types.TOP_UP_FLUID,
    "coolant", "ORIGINAL", 8, 8, true, true)
equal(M.getConsumableRecommendation(M.getConfirmedData(servicedVehicle).items.consumables.coolant.fields,
    "fluid", "coolant"), nil, "manual top-up clears an underfill recommendation for good fluid")

-- A paused replacement must not remove the recommendation prematurely.
ADS_Consumables.drainFluid(servicedVehicle, "motorOil")
ADS_Consumables.addFluidVolume(servicedVehicle, "motorOil", 4, "PREMIUM")
local manualReplacement = M.recordManualService(servicedVehicle, types.REPLACE_FLUID,
    "motorOil", "PREMIUM", 4, 4, false, true)
equal(manualReplacement.servicedConsumables, nil, "unfinished work confirms nothing")
near(M.getConfirmedData(servicedVehicle).items.consumables.motorOil.fields.quality, 0.3,
    "unfinished oil change preserves the recommendation")
ADS_Consumables.addFluidVolume(servicedVehicle, "motorOil", 6, "PREMIUM")
equal(M.recordManualService(servicedVehicle, types.REPLACE_FLUID,
    "motorOil", "PREMIUM", 6, 6, true, true), manualReplacement,
    "completed pour updates the existing work")
manualReport = M.getConfirmedData(servicedVehicle)
equal(M.getConsumableRecommendation(manualReport.items.consumables.motorOil.fields, "fluid", "motorOil"), nil,
    "completed manual oil change clears the recommendation")
servicedOil.level, servicedOil.quality = 0.1, 0.1
manualReport = M.getConfirmedData(servicedVehicle)
near(manualReport.items.consumables.motorOil.fields.level, 1, "work result is frozen after completion")
near(manualReport.items.consumables.motorOil.fields.quality, 1, "live wear does not rewrite confirmation")

ADS_Consumables.replaceConsumable(servicedVehicle, "oilFilter", "PREMIUM")
local manualFilter = M.recordManualService(servicedVehicle, types.REPLACE_CONSUMABLE,
    "oilFilter", "PREMIUM", 25, nil, true, true)
manualReport = M.getConfirmedData(servicedVehicle)
equal(M.getConsumableRecommendation(manualReport.items.consumables.oilFilter.fields, "filter", "oilFilter"), nil,
    "manual filter replacement clears the recommendation")
equal(manualReport.items.consumables.oilFilter.sources.clogging.entry, manualFilter,
    "filter replacement confirms its own condition")
equal(M.getIsLogEntryHasReport(manualFilter), false, "manual work stays a receipt without an inspection report")
local legacyManual = ADS_Utils.deepCopy(manualFilter)
legacyManual.servicedConsumables = nil
legacyManual.conditionData = {consumables = {oilFilter = {clogging = 0}}}
servicedSpec.maintenanceLog = {servicedBaseline, legacyManual}
servicedSpec.inspectionKnowledge = nil -- An old save has no independent record.
near(M.getConfirmedData(servicedVehicle).items.consumables.oilFilter.fields.clogging, 0.9,
    "old incidental manual snapshots never confirm consumable condition")

local farmVehicle = vehicle()
local baseline = M.addEntryToMaintenanceLog(farmVehicle, AdvancedDamageSystem.STATUS.INSPECTION,
    "NONE", "NONE", false, 0)
local oil = farmVehicle.spec_AdvancedDamageSystem.consumables.motorOil
oil.level, oil.quality = 0.5, 0.8
oil.lastReplacementOperatingHours = 50
local canister = supply(100, 10)
local pour = {pourVehicle = farmVehicle, pourConsumableKey = "motorOil", pourTier = "PREMIUM"}

local function pourLiters(spec, source, liters)
    local before = source.liters
    local added = ADS_Consumables.addFluidVolume(spec.pourVehicle, spec.pourConsumableKey, liters, spec.pourTier, true)
    ADS_Canisters.recordPourUse(spec, source, added, before)
    source.liters = before - added
    return added
end

near(pourLiters(pour, canister, 2), 2, "partial top-up volume")
near(material.getCost(canister), 80, "unspent canister cost")
near(oil.lastReplacementOperatingHours, 50, "top-up keeps replacement counter")
local topUp = farmVehicle.spec_AdvancedDamageSystem.maintenanceLog[2]
equal(topUp.procedureType, types.TOP_UP_FLUID, "top-up history type")
equal(topUp.conditionData, nil, "manual pour never captures vehicle state")
near(topUp.operatingHours, 100, "manual work retains its operating-hour timestamp")
near(topUp.price, 20, "only consumed oil is allocated")
near(topUp.liters, 2, "actual liters are recorded")
equal(#sent, 0, "pour event is batched")
ADS_Canisters.syncPourLog(pour)
equal(#sent, 1, "partial pour is synchronized")
equal(sent[1].updateEntry, true, "upsert avoids duplicate initial-stream records")
pourLiters(pour, canister, 1)
near(topUp.price, 30, "continuing the pour accumulates cost")
near(topUp.liters, 3, "continuing the pour accumulates liters")
equal(#farmVehicle.spec_AdvancedDamageSystem.maintenanceLog, 2, "ticks do not create history spam")
ADS_Canisters.syncPourLog(pour)

local filter = supply(45, 1)
local filterCost = material.consumeCost(filter, 1, 1)
local filterEntry = M.recordManualService(farmVehicle, types.REPLACE_CONSUMABLE, "airFilter", "PREMIUM", filterCost)
near(filterEntry.price, 45, "manual part material cost")
near(material.consumeCost(filter, 1, 1), 0, "same paid part cannot be counted twice")
equal(M.getLogRecordKey(topUp), M.getLogRecordKey(filterEntry), "same-day manual works share one group")
equal(filterEntry.conditionData, nil, "manual replacement never captures vehicle state")
equal(M.getIsLogEntryHasReport(filterEntry), false, "manual replacement is not an inspection report")

local workshop = M.addEntryToMaintenanceLog(farmVehicle, AdvancedDamageSystem.STATUS.MAINTENANCE,
    types.REPLACE_CONSUMABLE, "ORIGINAL", false, 25, true,
    {procedureType = types.REPLACE_CONSUMABLE, targetId = "oilFilter", workOrderId = 7})
workshop.isVisible = true
local coolantEntry = M.recordManualService(farmVehicle, types.TOP_UP_FLUID, "coolant", "ORIGINAL", 5, 1)
equal(M.getLogRecordKey(coolantEntry), M.getLogRecordKey(filterEntry), "workshop visit does not split manual day")
assert(M.getLogRecordKey(workshop) ~= M.getLogRecordKey(filterEntry), "workshop remains separate")
local otherVehicle = vehicle()
M.recordManualService(otherVehicle, types.REPLACE_CONSUMABLE, "battery", "ORIGINAL", 120)
equal(#otherVehicle.spec_AdvancedDamageSystem.maintenanceLog, 1, "vehicle histories stay separate")

local dialog = setmetatable({vehicle = farmVehicle}, {__index = ADS_MaintenanceLogDialog})
dialog:rebuildVisibleLogData()
equal(#dialog.logData, 2, "one manual day and one workshop record")
near(dialog.logData[1].totalCost, 80, "daily manual total includes all materials")
equal(#dialog.logData[1].entries, 3, "manual group retains all work items")
equal(dialog.logData[1].entry, coolantEntry, "manual group uses its latest work timestamp")
dialog.selectedLogIndex = 2
dialog.selectedTab = 2
dialog:rebuildHistoricalData()
equal(dialog.selectedTab, 2, "manual receipt keeps the chosen state tab for the next visit")
equal(#dialog.consumableSections, 0, "manual receipt has no consumable snapshot")
equal(#dialog.componentSections, 0, "manual receipt has no component snapshot")
equal(#dialog.vehicleSpecRows, 0, "manual receipt has no performance snapshot")
equal(#dialog.workSections[1].items, 4, "manual receipt lists only its three works and total")
equal(dialog.selectedEntry.conditionData, nil, "manual receipt has no report state")
assert(workshop.conditionData ~= nil, "workshop snapshot remains intact")

do
    local log = ADS_MaintenanceLogDialog
    local hud = ADS_Config.HUD
    ADS_Config.HUD = {UNIT_SYSTEM = 2}
    local row = log.buildWorkRow(farmVehicle, coolantEntry)
    assert(row.workType:find("0.26", 1, true) and row.workType:find("ads_unit_gal", 1, true),
        "historical manual volume follows the reader's preference")
    equal(coolantEntry.liters, 1, "historical entry retains liters")
    equal(log.formatPairValue(100, 200, "bar", "bar"), "1450 ads_unit_psi / 2901 ads_unit_psi",
        "current and nominal pressure use the same presentation unit")
    ADS_Config.HUD = hud
end

-- Exercise the real works tab builder without unrelated vehicle-spec UI.
local buildWorkSections
for index = 1, 100 do
    local name, value = debug.getupvalue(ADS_MaintenanceLogDialog.rebuildHistoricalData, index)
    if name == nil then break end
    if name == "buildWorkSections" then buildWorkSections = value end
end
assert(buildWorkSections ~= nil, "work list builder is reachable")
local works = buildWorkSections(farmVehicle, coolantEntry)[1]
near(works.totalCost, 80, "expanded work list has the same manual total")
equal(#works.items, 4, "three manual works plus total row")
assert(string.find(works.items[1].workType, "3.0", 1, true), "fluid volume is shown")
near(buildWorkSections(farmVehicle, workshop)[1].totalCost, 25, "workshop work list excludes manual costs")

local date = g_currentMission.environment
date.currentDayInPeriod = 2
local nextDay = M.recordManualService(farmVehicle, types.REPLACE_CONSUMABLE, "battery", "ORIGINAL", 120)
assert(M.getLogRecordKey(nextDay) ~= M.getLogRecordKey(filterEntry), "next day has another manual record")
date.currentDayInPeriod, date.currentPeriod = 1, 3
local nextMonth = M.recordManualService(farmVehicle, types.TOP_UP_FLUID, "motorOil", "PREMIUM", 1, 0.1)
assert(M.getLogRecordKey(nextMonth) ~= M.getLogRecordKey(topUp), "same day number in another month stays separate")
date.currentPeriod, date.currentYear = 2, 4
local nextYear = M.recordManualService(farmVehicle, types.TOP_UP_FLUID, "motorOil", "PREMIUM", 1, 0.1)
assert(M.getLogRecordKey(nextYear) ~= M.getLogRecordKey(topUp), "same day and month in another year stays separate")
date.currentYear = 3
dialog:rebuildVisibleLogData()
equal(#dialog.logData, 5, "distinct dates and workshop retain five records")

-- A full drain remains pending across canisters and save/load. Only a fresh
-- fill reaching the service level records a finished replacement.
local replacementVehicle = vehicle(150)
local replacementOil = replacementVehicle.spec_AdvancedDamageSystem.consumables.motorOil
replacementOil.level = 0.8
replacementOil.lastReplacementOperatingHours = 50
ADS_Consumables.drainFluid(replacementVehicle, "motorOil", 1)
equal(replacementOil.manualReplacementPending, false, "partial drain is not a replacement")
ADS_Consumables.drainFluid(replacementVehicle, "motorOil")
equal(replacementOil.manualReplacementPending, true, "full drain starts replacement")
local replacementPour = {pourVehicle = replacementVehicle, pourConsumableKey = "motorOil",
    pourTier = "PREMIUM", pourIsReplacement = true}
pourLiters(replacementPour, supply(100, 10), 4)
near(replacementOil.lastReplacementOperatingHours, 50, "partial fresh fill keeps old replacement time")
equal(replacementPour.pourLogEntry.isCompleted, false, "partial replacement is recorded as unfinished")
pourLiters(replacementPour, supply(100, 10), 4.5)
equal(replacementOil.manualReplacementPending, false, "fresh fill reaching 85% finishes replacement")
near(replacementOil.lastReplacementOperatingHours, 150, "replacement counter uses real hours")
equal(replacementPour.pourLogEntry.procedureType, types.REPLACE_FLUID, "oil change appears in history")
equal(replacementPour.pourLogEntry.isCompleted, true, "oil change becomes completed")
near(replacementPour.pourLogEntry.liters, 8.5, "several canisters form one fluid work")
local clientVehicle = vehicle()
clientVehicle.isServer = false
equal(M.recordManualService(clientVehicle, types.TOP_UP_FLUID, "motorOil", "PREMIUM", 10, 1), nil,
    "client cannot create or price manual service")

-- New shop materials freeze their price; old saves without provenance use
-- zero, and restored items keep their unallocated cost.
local storeItem = {xmlFilename = "objects/canister/items/motorOil.xml", configurations = {}}
g_storeManager = {getItemByXMLFilename = function() return storeItem end}
local newMaterial = supply(0, 10, storeItem.xmlFilename)
newMaterial.configurations = {fillUnit = 3}
newMaterial.getNextDirtyFlag = function() return 1 end
material.onLoad(newMaterial)
material.onLoadFinished(newMaterial)
local purchaseCost = ADS_Canisters.getShopPrice(storeItem, newMaterial.configurations)
near(material.getCost(newMaterial), purchaseCost, "new item captures shop price")
material.consumeCost(newMaterial, 2, 10)

local function memoryXML()
    local values = {}
    return {
        values = values,
        setValue = function(_, key, value) values[key] = value end,
        getValue = function(_, key, default)
            if values[key] ~= nil then return values[key] end
            return default
        end,
        hasProperty = function(_, key)
            for name in pairs(values) do
                if name == key or string.sub(name, 1, #key + 1) == key .. "#"
                    or string.sub(name, 1, #key + 1) == key .. "." then return true end
            end
            return false
        end,
        removeProperty = function(_, key)
            for name in pairs(values) do
                if name == key or string.sub(name, 1, #key + 1) == key .. "#"
                    or string.sub(name, 1, #key + 1) == key .. "." then values[name] = nil end
            end
        end
    }
end
local savedMaterial = memoryXML()
local materialKey = "vehicles.vehicle(0).ADS.adsServiceMaterial"
material.saveToXMLFile(newMaterial, savedMaterial, materialKey)
local restoredMaterial = supply(0)
restoredMaterial.getNextDirtyFlag = function() return 1 end
material.onLoad(restoredMaterial, {xmlFile = savedMaterial, key = "vehicles.vehicle(0)"})
material.onLoadFinished(restoredMaterial, {})
near(material.getCost(restoredMaterial), purchaseCost * 0.8, "remaining material cost survives save/load")
material.onLoad(restoredMaterial, {xmlFile = memoryXML(), key = "vehicles.vehicle(0)"})
near(material.getCost(restoredMaterial), 0, "old items never become newly charged purchases")
local legacyCanisterXML = memoryXML()
legacyCanisterXML.values["vehicles.vehicle(0)#price"] = 100
restoredMaterial.liters = 6
material.onLoad(restoredMaterial, {xmlFile = legacyCanisterXML, key = "vehicles.vehicle(0)"})
material.onLoadFinished(restoredMaterial, {})
near(material.getCost(restoredMaterial), 60, "old canister recovers remaining cost from its actual saved purchase")
restoredMaterial.capacity = 200
material.onLoad(restoredMaterial, {xmlFile = legacyCanisterXML, key = "vehicles.vehicle(0)"})
material.onLoadFinished(restoredMaterial, {})
near(material.getCost(restoredMaterial), 0, "old trolley price is never mistaken for fluid cost")
restoredMaterial.capacity = 10

local pallet, loosePart = supply(180), supply(45)
material.setCost(loosePart, 0)
material.transferCost(pallet, loosePart, 1, 4)
near(material.getCost(loosePart), 45, "one part receives one quarter of pallet cost")
near(material.getCost(pallet), 135, "pallet retains other part costs")
local usedPart = supply(45)
usedPart["spec_ADS.adsConsumablePack"] = {targetId = "airFilter", state = {clogging = 0}}
equal(ADS_ConsumablePack.setPartState(usedPart, {clogging = 0.3}), true, "removed part receives its carried state")
near(material.getCost(usedPart), 0, "part taken out of a vehicle has no new purchase cost")
local barrels, trolley = supply(1400, 400), supply(0, 0)
material.transferCost(barrels, trolley, 200, 400)
near(material.getCost(trolley), 700, "drum retains bulk purchase price")
near(material.consumeCost(trolley, 10, 200), 35, "gun uses discounted per-liter cost")
material.transferCost(trolley, barrels, 190, 190)
near(material.getCost(barrels), 1365, "unloading returns only unspent drum cost")

-- Exercise both pouring tools and the actual trolley transfers, including
-- a pour that crosses midnight before its batched history event is sent.
local player = {rootNode = 1, getIsInVehicle = function() return false end}
local playerX = 0
getWorldTranslation = function(node) return node == player.rootNode and playerX or 0, 0, 0 end
localToWorld = function(_, x, y, z) return x, y, z end
local flowVehicle = vehicle()
flowVehicle.rootNode = 2
flowVehicle.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.5
local flowSource = supply(100, 10)
local proxy = {
    isServer = true,
    [ADS_Canisters.HAND_TOOL_SPEC_NAME] = {vehicle = flowSource, dirtyFlag = 1},
    getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end, raiseActive = function() end
}
playerX = 4
equal(ADS_Canisters.startPourServer(player, proxy, flowVehicle), false, "canister rejects a filler out of reach")
playerX = 0
equal(ADS_Canisters.startPourServer(player, proxy, flowVehicle), true, "canister starts server pour")
ADS_Canisters.updatePourServer(proxy, 100)
date.currentDayInPeriod = 2
ADS_Canisters.updatePourServer(proxy, 100)
playerX = 4
ADS_Canisters.updatePourServer(proxy, 100)
equal(proxy[ADS_Canisters.HAND_TOOL_SPEC_NAME].isPouring, false, "canister stops out of filler reach")
playerX = 0
local flowLog = flowVehicle.spec_AdvancedDamageSystem.maintenanceLog
equal(#flowLog, 2, "pour crossing midnight is split between days")
near(flowLog[1].liters, 0.08, "previous day keeps its actual volume")
near(flowLog[2].liters, 0.08, "new day receives its actual volume")
near(flowLog[1].price + flowLog[2].price, 1.6, "midnight never loses consumed material cost")
near(material.getCost(flowSource), 98.4, "canister retains unspent cost after stop")
date.currentDayInPeriod = 1

-- FillUnit can reject a withdrawal when the fill source is mounted on a
-- vehicle from another farm. A rejected step stops the held canister.
local flowSpec = flowVehicle.spec_AdvancedDamageSystem
local flowLevelBefore = flowSpec.consumables.motorOil.level
flowSource.addFillUnitFillLevel = function() return 0 end
assert(ADS_Canisters.startPourServer(player, proxy, flowVehicle))
ADS_Canisters.updatePourServer(proxy, 100)
equal(proxy[ADS_Canisters.HAND_TOOL_SPEC_NAME].isPouring, false, "denied withdrawal stops the canister")
near(flowSource.liters, 9.84, "denied withdrawal keeps the source volume")
near(flowSpec.consumables.motorOil.level, flowLevelBefore, "denied withdrawal leaves the vehicle unchanged")
near(material.getCost(flowSource), 98.4, "denied withdrawal leaves material cost unchanged")
equal(#flowLog, 2, "denied withdrawal creates no service entry")
near(flowLog[1].liters + flowLog[2].liters, 0.16, "denied withdrawal does not extend an existing service entry")

-- A station's material balance covers all service tanks. Split a partial
-- withdrawal between the vehicle and the spill at that pre-pour unit cost.
do
    local target, source = vehicle(), supply(110, 10)
    local state = target.spec_AdvancedDamageSystem.consumables.motorOil
    state.level = 1.15
    local spilled, warnings = 0, 0
    local drain = ADS_FieldDrain
    ADS_FieldDrain = {addOverflowSpillServer = function(_, _, amount) spilled = spilled + amount end}
    local spec = {pourVehicle = target, pourConsumableKey = "motorOil", pourTier = "PREMIUM",
        sendOverflowFeedback = function() warnings = warnings + 1 end}
    source.addFillUnitFillLevel = function(self, _, index, amount, fillType)
        equal(index, 2, "withdrawal uses the requested station tank")
        equal(fillType, 1, "withdrawal uses the tank's fluid")
        near(state.level, 1.15, "source is withdrawn before the vehicle is filled")
        equal(amount, -4, "source receives the requested withdrawal")
        self.liters = self.liters - 2
        return -2
    end

    local added, drained = ADS_Canisters.pourIntoVehicle(spec, source, 2, 1, target, 4, 11)
    near(added, 1, "only the portion fitting the vehicle is added")
    near(drained, 2, "source use reports the whole actual withdrawal")
    near(spilled, 1, "only withdrawn liquid can spill")
    near(spec.pourLogEntry.liters, 1, "only accepted liquid reaches history")
    near(spec.pourLogEntry.price, 10, "accepted liquid uses pre-withdrawal material cost per liter")
    near(material.getCost(source), 90, "withdrawal consumes cost for accepted and spilled liquid")

    source.addFillUnitFillLevel = function() return 0 end
    added, drained = ADS_Canisters.pourIntoVehicle(spec, source, 2, 1, target, 4, 9)
    equal(added, 0, "denied withdrawal at the ceiling adds nothing")
    equal(drained, 0, "denied withdrawal at the ceiling uses no source liquid")
    near(spilled, 1, "denied withdrawal at the ceiling creates no spill")
    near(material.getCost(source), 90, "denied withdrawal at the ceiling consumes no material cost")
    equal(warnings, 1, "only the actual spill warns the player")
    ADS_FieldDrain = drain
end

local transferPallet, transferTrolley = supply(1400, 400), supply(0, 0)
-- Two drums of 200 l, each with its own fill unit and share of the cost.
local drumLiters = {200, 200}
transferPallet.getFillUnitFillLevel = function(_, index) return drumLiters[index] end
transferPallet.addFillUnitFillLevel = function(_, _, index, amount)
    drumLiters[index] = drumLiters[index] + amount
    return amount
end
transferTrolley.capacity = 200
transferPallet[ADS_OilBarrels.PALLET_SPEC] = {litersPerBarrel = 200, barrels = {}, drums = {
    {present = true, taped = false, origin = 1, cost = 700}, {present = true, taped = false, origin = 1, cost = 700}}}
transferTrolley[ADS_OilBarrels.DISPENSER_SPEC] = {fillUnitIndex = 1, drum = {present = false}}
transferPallet.rootNode, transferTrolley.rootNode = 1, 2
equal(ADS_OilBarrels.transferBarrelServer(transferPallet, transferTrolley, false), true,
    "actual server action loads a drum")
near(transferTrolley.liters, 200, "one drum is transferred")
near(material.getCost(transferTrolley), 700, "loading action carries drum cost")
local gunVehicle = vehicle()
gunVehicle.rootNode = 2
gunVehicle.spec_AdvancedDamageSystem.consumables.motorOil.level = 0.5
local gun = {
    isServer = true,
    [ADS_OilBarrels.GUN_SPEC] = {dirtyFlag = 1},
    spec_tethered = {attachedHolder = {parent = transferTrolley}},
    getCarryingPlayer = function() return player end,
    raiseDirtyFlags = function() end, raiseActive = function() end
}
playerX = 4
equal(ADS_OilBarrels.startGunPourServer(player, gun, gunVehicle), false, "drum gun rejects a filler out of reach")
playerX = 0
equal(ADS_OilBarrels.startGunPourServer(player, gun, gunVehicle), true, "drum gun starts server pour")
ADS_OilBarrels.updateGunPourServer(gun, 100)
playerX = 4
ADS_OilBarrels.updateGunPourServer(gun, 100)
equal(gun[ADS_OilBarrels.GUN_SPEC].isPouring, false, "drum gun stops out of filler reach")
playerX = 0
local gunEntry = gunVehicle.spec_AdvancedDamageSystem.maintenanceLog[1]
near(gunEntry.liters, 0.15, "gun logs actual pumped volume")
near(gunEntry.price, 0.525, "gun logs bulk material cost")
near(material.getCost(transferTrolley), 699.475, "gun leaves remaining drum cost")
equal(ADS_OilBarrels.transferBarrelServer(transferPallet, transferTrolley, true), true,
    "actual server action unloads the remaining drum")
near(material.getCost(transferPallet), 1399.475, "unloading preserves all unspent bulk cost")
near(material.getCost(transferTrolley), 0, "empty trolley carries no residual cost")

local savedLog = memoryXML()
M.saveLog(farmVehicle, savedLog, "vehicle.ads")
local restoredVehicle = vehicle()
M.loadLog(restoredVehicle, savedLog, "vehicle.ads")
equal(#restoredVehicle.spec_AdvancedDamageSystem.maintenanceLog,
    #farmVehicle.spec_AdvancedDamageSystem.maintenanceLog, "all procedures survive save/load")
for index, entry in ipairs(farmVehicle.spec_AdvancedDamageSystem.maintenanceLog) do
    local restored = restoredVehicle.spec_AdvancedDamageSystem.maintenanceLog[index]
    equal(restored.isManualService, entry.isManualService == true, "manual marker survives XML")
    near(restored.price, entry.price, "material price survives XML")
    near(restored.liters, entry.liters or 0, "fluid liters survive XML")
    local decoded = ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(entry))
    equal(decoded.isManualService, entry.isManualService == true, "manual marker survives log stream")
    near(decoded.liters, entry.liters or 0, "fluid liters survive log stream")
    if entry.isManualService == true then
        local entryKey = string.format("vehicle.ads.maintenanceLog.entry(%d)", index - 1)
        equal(savedLog:hasProperty(entryKey .. ".conditionData"), false, "manual XML has no snapshot")
        equal(savedLog:hasProperty(entryKey .. "#inspectionSnapshot"), false, "manual XML has no inspection")
        equal(restored.conditionData, nil, "manual XML load does not synthesize a snapshot")
        equal(decoded.conditionData, nil, "manual stream does not synthesize a snapshot")
        near(restored.operatingHours, entry.operatingHours, "manual timestamp survives XML")
        near(decoded.operatingHours, entry.operatingHours, "manual timestamp survives stream")
        for targetId, fields in pairs(entry.servicedConsumables or {}) do
            for field, value in pairs(fields) do
                near(restored.servicedConsumables[targetId][field], value, "manual result survives XML")
                near(decoded.servicedConsumables[targetId][field], value, "manual result survives stream")
            end
        end
    end
end

-- Discard incidental snapshots from earlier manual saves and payloads while
-- retaining work metadata and timestamps. Encoding old state must not leak it.
local oldManualKey = "vehicle.ads.maintenanceLog.entry(1)"
savedLog:removeProperty(oldManualKey .. "#operatingHours")
savedLog:setValue(oldManualKey .. ".conditionData#operatingHours", 123)
savedLog:setValue(oldManualKey .. ".conditionData#condition", 0.3)
savedLog:setValue(oldManualKey .. "#inspectionSnapshot", "stale report")
M.loadLog(restoredVehicle, savedLog, "vehicle.ads")
local migrated = restoredVehicle.spec_AdvancedDamageSystem.maintenanceLog[2]
equal(migrated.conditionData, nil, "old manual save discards its incidental snapshot")
equal(migrated.inspectionSnapshot, nil, "old manual save discards its incidental inspection")
near(migrated.operatingHours, 123, "old manual save retains original hours")
M.saveLog(restoredVehicle, savedLog, "vehicle.ads")
equal(savedLog:hasProperty(oldManualKey .. ".conditionData"), false, "resave removes old manual snapshot")
equal(savedLog:hasProperty(oldManualKey .. "#inspectionSnapshot"), false, "resave removes old manual inspection")
local oldEntry = ADS_Utils.deepCopy(topUp)
oldEntry.conditionData = {operatingHours = 123, condition = 0.3, consumables = {motorOil = {level = 0.8}}}
oldEntry.inspectionSnapshot, oldEntry.inspectionLevel = "stale report", 3
oldEntry.operatingHours = nil
local payload = ADS_Utils.serializeMaintenanceLogEntry(oldEntry)
local parts = {}
for part in string.gmatch(payload .. "|", "(.-)|") do parts[#parts + 1] = part end
for index = 12, 26 do equal(parts[index], "", "manual stream omits condition fields") end
equal(parts[31], "", "manual stream omits inspection level")
equal(parts[32], "", "manual stream omits inspection snapshot")
near(ADS_Utils.deserializeMaintenanceLogEntry(payload).operatingHours, 123, "codec migrates old manual hours")
parts[13], parts[15], parts[31], parts[32] = "123", "0.3", "3", "stale report"
-- An old stream ends at field 35; fields appended later must be absent.
for index = #parts, 36, -1 do parts[index] = nil end
local oldDecoded = ADS_Utils.deserializeMaintenanceLogEntry(table.concat(parts, "|"))
equal(oldDecoded.conditionData, nil, "old 35-field manual stream loses its snapshot")
equal(oldDecoded.inspectionSnapshot, nil, "old manual stream loses its inspection")
near(oldDecoded.operatingHours, 123, "old manual stream retains hours")
local oldReport = ADS_MaintenanceLogDialog.resolveHistoricalEntry(farmVehicle, oldEntry)
equal(oldReport.conditionData, nil, "old manual state cannot populate report panels")
equal(oldReport.inspectionSnapshot, nil, "old manual inspection cannot populate report panels")
local restoredDialog = setmetatable({vehicle = restoredVehicle}, {__index = ADS_MaintenanceLogDialog})
restoredDialog:rebuildVisibleLogData()
equal(#restoredDialog.logData, 5, "daily grouping survives save/load")
local standaloneVehicle = vehicle()
standaloneVehicle.spec_AdvancedDamageSystem.maintenanceLog = {
    {id = 0, type = "maintenance", isVisible = true, price = 1},
    {id = 0, type = "maintenance", isVisible = true, price = 2}
}
local standaloneDialog = setmetatable({vehicle = standaloneVehicle}, {__index = ADS_MaintenanceLogDialog})
standaloneDialog:rebuildVisibleLogData()
equal(#standaloneDialog.logData, 2, "old standalone entries with repeated ids never merge")

-- Typed streams verify both initial and dirty updates consume exactly the
-- fields written, including pending replacement and remaining material cost.
local tokens, cursor
local function resetStream() tokens, cursor = {}, 1 end
for _, kind in ipairs({"Bool", "Float32", "UInt8", "UIntN"}) do
    _G["streamWrite" .. kind] = function(_, value)
        tokens[#tokens + 1] = {kind, value}
        return value
    end
    _G["streamRead" .. kind] = function()
        local token = tokens[cursor]
        cursor = cursor + 1
        equal(token[1], kind, "symmetric stream type")
        return token[2]
    end
end
bit32 = {btest = function(a, b) return a == b end}
local serverConnection = {getIsServer = function() return true end}
local clientConnection = {getIsServer = function() return false end}
resetStream()
material.onWriteStream(newMaterial, 1, clientConnection)
material.onReadStream(restoredMaterial, 1, serverConnection)
near(material.getCost(restoredMaterial), material.getCost(newMaterial), "material initial stream")
equal(cursor, #tokens + 1, "material initial stream has no unread fields")
for _, dirty in ipairs({0, 1}) do
    resetStream()
    material.onWriteUpdateStream(newMaterial, 1, clientConnection, dirty)
    material.onReadUpdateStream(restoredMaterial, 1, 0, serverConnection)
    equal(cursor, #tokens + 1, "material update stream has no unread fields")
    equal(#tokens, dirty == 1 and 2 or 1, "material dirty marker controls payload")
end
replacementOil.manualReplacementPending = true
resetStream()
ADS_Consumables.writeStream(replacementVehicle, 1)
ADS_Consumables.readStream(restoredVehicle, 1)
equal(cursor, #tokens + 1, "consumable stream has no unread fields")
equal(restoredVehicle.spec_AdvancedDamageSystem.consumables.motorOil.manualReplacementPending, true,
    "pending drain survives consumable stream")
local savedConsumables = memoryXML()
ADS_Consumables.saveState(replacementVehicle, savedConsumables, "vehicle.ads")
ADS_Consumables.loadState(restoredVehicle, savedConsumables, "vehicle.ads")
equal(restoredVehicle.spec_AdvancedDamageSystem.consumables.motorOil.manualReplacementPending, true,
    "pending drain survives save/load")

-- A small final top-up followed by continuous overflow still consumes and
-- spills material. Only changed readings and actual service reach peers.
do
    dofile("scripts/items/ADS_DrumBung.lua")
    dofile("scripts/items/ADS_OilGunHandTool.lua")
    local barrels, tool = ADS_OilBarrels, ADS_OilGunHandTool
    local target, source = vehicle(), supply(200, 100)
    target.rootNode = 2
    source[barrels.DISPENSER_SPEC] = {fillUnitIndex = 1, drum = {present = true}}
    gun.spec_tethered.attachedHolder.parent = source
    local state = target.spec_AdvancedDamageSystem
    state.consumables.motorOil.level = 1.249
    ADS_Consumables.initializeSyncState(target)
    local gunFlags, vehicleFlags, warnings, spilled = 0, 0, 0, 0
    gun.raiseDirtyFlags = function() gunFlags = gunFlags + 1 end
    target.raiseDirtyFlags = function() vehicleFlags = vehicleFlags + 1 end
    local drain = ADS_FieldDrain
    ADS_FieldDrain = {addOverflowSpillServer = function(_, _, amount) spilled = spilled + amount end}
    local function pump(steps)
        for _ = 1, steps do barrels.updateGunPourServer(gun, 100) end
    end
    assert(barrels.startGunPourServer(player, gun, target))
    gun[barrels.GUN_SPEC].sendOverflowFeedback = function() warnings = warnings + 1 end
    equal(gunFlags, 1, "start is replicated")
    local before = #sent
    pump(10)
    equal(gunFlags, 2, "reaching the ceiling changes the display once")
    equal(vehicleFlags, 1, "a final addition smaller than the sync threshold is flushed")
    equal(#sent, before + 1, "the last partial fill reaches the service log")
    pump(50)
    equal(gunFlags, 2, "five seconds of overflow do not resend the gun state")
    equal(vehicleFlags, 1, "overflow does not resend unchanged consumables")
    equal(#sent, before + 1, "spills do not create service entries")
    near(state.maintenanceLog[1].liters, 0.01, "only the accepted volume is logged")
    near(source.liters, 91, "the drum continues to empty")
    near(material.getCost(source), 182, "spilled oil still costs material")
    near(spilled, 8.99, "excess oil reaches the spill handler")
    equal(warnings, 1, "overflow warning is sent once")

    resetStream()
    tool.onWriteStream(gun, 1, clientConnection)
    equal(#tokens, 0, "joining adds no initial stream fields")
    pump(1)
    equal(gunFlags, 3, "a new peer gets the unchanged reading")
    local peer = {[barrels.GUN_SPEC] = {}, raiseActive = function() end}
    tool.onWriteUpdateStream(gun, 1, clientConnection, 1)
    tool.onReadUpdateStream(peer, 1, 0, serverConnection)
    equal(cursor, #tokens + 1, "gun update is symmetric")
    equal(peer[barrels.GUN_SPEC].isPouring, true, "the joining peer sees the pour")
    near(peer[barrels.GUN_SPEC].pourLevel, 1.25, "the joining peer sees the ceiling")
    pump(9)
    equal(gunFlags, 3, "join refresh is one-shot")
    for i = 1, 3 do
        state.consumables.coolant.level = state.consumables.coolant.level - 0.002
        pump(10)
        equal(vehicleFlags, i == 3 and 2 or 1, "other changes accumulate against the last replication")
    end
    state.consumables.motorOil.level = 1.2
    pump(1)
    equal(gunFlags, 4, "flow back into the engine resumes live updates")
    barrels.stopGunPourServer(gun)
    equal(gunFlags, 5, "stop is replicated")
    equal(vehicleFlags, 3, "stop flushes the partial batch")
    near(state.maintenanceLog[1].liters, 0.16, "resumed fill updates the service log")
    resetStream()
    tool.onWriteUpdateStream(gun, 1, clientConnection, 1)
    tool.onReadUpdateStream(peer, 1, 0, serverConnection)
    equal(peer[barrels.GUN_SPEC].isPouring, false, "the joining peer sees the stop")
    equal(cursor, #tokens + 1, "stop update is symmetric")
    ADS_FieldDrain = drain
end

-- Receiving a batched update twice must replace the same entry, not add
-- another charge. Open history views on host and client refresh as well.
local refreshes = 0
ADS_MaintenanceLogDialog.INSTANCE = {vehicle = restoredVehicle, isDialogOpen = true,
    updateScreen = function() refreshes = refreshes + 1 end}
local overviewRefreshes = 0
ADS_WorkshopDialog = {INSTANCE = {vehicle = restoredVehicle, isDialogOpen = true,
    updateScreen = function() end, setupServiceLists = function() end,
    updateInspectionState = function() end,
    buildServiceData = function()
        local report = M.getConfirmedData(restoredVehicle)
        near(report.items.consumables.motorOil.fields.level, topUp.servicedConsumables.motorOil.level,
            "open workshop reads the synchronized manual result")
        overviewRefreshes = overviewRefreshes + 1
    end}}
local event = ADS_LogEntrySyncEvent.new(restoredVehicle, ADS_Utils.serializeMaintenanceLogEntry(topUp), false, true)
local beforeCount = #restoredVehicle.spec_AdvancedDamageSystem.maintenanceLog
event:run(serverConnection)
event:run(serverConnection)
equal(#restoredVehicle.spec_AdvancedDamageSystem.maintenanceLog, beforeCount, "duplicate updates never duplicate costs")
equal(refreshes, 2, "client history refreshes on log updates")
equal(overviewRefreshes, 2, "client overview refreshes on coalesced log updates")
M.syncManualServiceEntry(restoredVehicle, topUp)
equal(refreshes, 3, "host history refreshes on log updates")
equal(overviewRefreshes, 3, "host overview refreshes on log updates")

-- Exercise two physical grease points with the real maintenance history.
math.atan2 = math.atan2 or function(y, x) return math.atan(y / x) end
worldToLocal = function(_, x, y, z) return x, y, z end
AdvancedDamageSystem.getVehicleCapability = function(target, name)
    return (target.spec_AdvancedDamageSystem.adsVehicleCapabilities or {})[name] == true
end
dofile("scripts/items/ADS_HandTools.lua")
local greaseVehicle = vehicle(160)
greaseVehicle.rootNode = 1
local greaseSpec = greaseVehicle.spec_AdvancedDamageSystem
greaseSpec.adsVehicleCapabilities = {
    requiresLubrication = true, workUnitLubricationEnabled = true,
    loaderEquipmentLubricationEnabled = true, hitchLubricationEnabled = true
}
for _, key in ipairs({"workUnitLubrication", "loaderLubrication", "hitchLubrication"}) do
    greaseSpec.consumables[key].level = 0.1
end
M.addEntryToMaintenanceLog(greaseVehicle, AdvancedDamageSystem.STATUS.INSPECTION,
    "NONE", "NONE", false, 0)
local greasePlayer = {rootNode = 2, getPosition = function() return 0.8, 0, 0 end}
local greaseItem = {
    grams = 400, getFillUnitFillLevel = function(self) return self.grams end,
    getFillUnitCapacity = function() return 400 end, getFillUnitFillType = function() return 1 end,
    getOwnerFarmId = function() return 1 end,
    addFillUnitFillLevel = function(self, _, _, delta) self.grams = self.grams + delta end
}
local greaseGun = {
    isServer = true, isClient = false, configFileName = "objects/greaseGun/greaseGunHand.xml",
    getNextDirtyFlag = function() return 1 end, raiseDirtyFlags = function() end,
    raiseActive = function() end, getCarryingPlayer = function() return greasePlayer end,
    getCanisterVehicle = function() return greaseItem end
}
local oldFillName = g_fillTypeManager.getFillTypeNameByIndex
g_fillTypeManager.getFillTypeNameByIndex = function() return "ADS_GREASE_ORIGINAL" end
-- Retain the dose per point of the former shared stroke.
ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS = ADS_Config.HAND_TOOLS.GREASE_STROKE_GRAMS * 0.5
adsHandTools.onLoad(greaseGun)
adsHandTools.onPostLoad(greaseGun)
local greasePoints = {"workUnitLubrication", "loaderLubrication"}
local function strokePoint(key)
    equal(adsHandTools.applyGreaseServer(greaseGun, greaseVehicle, key), true, "physical gun greases " .. key)
end
for _, key in ipairs(greasePoints) do strokePoint(key) end
local greaseReport = M.getConfirmedData(greaseVehicle)
equal(M.getConsumableRecommendation(greaseReport.items.consumables.workUnitLubrication.fields,
    "lubrication", "workUnitLubrication"), "critical", "one short stroke does not clear a low grease warning")
for _ = 1, 12 do
    for _, key in ipairs(greasePoints) do
        if ADS_Consumables.canAcceptGrease(greaseVehicle, {key}, "ORIGINAL") then strokePoint(key) end
    end
end
greaseReport = M.getConfirmedData(greaseVehicle)
for _, key in ipairs({"workUnitLubrication", "loaderLubrication"}) do
    local record = greaseReport.items.consumables[key]
    near(record.fields.level, greaseSpec.consumables[key].level, "gun confirms the achieved level")
    equal(M.getConsumableRecommendation(record.fields, "lubrication", key), nil,
        "sufficient manual grease clears the overview recommendation")
end
near(greaseReport.items.consumables.hitchLubrication.fields.level, 0.1, "unserviced hitch still needs grease")
equal(#greaseSpec.maintenanceLog, 3, "two side points retain two work lines across thirteen strokes")
for index = 2, 3 do
    equal(greaseSpec.maintenanceLog[index].liters, nil, "grease is never recorded as fluid liters")
    near(greaseSpec.maintenanceLog[index].price, 0, "manual grease charges no additional money")
end
local greaseSave = memoryXML()
M.saveLog(greaseVehicle, greaseSave, "vehicle.ads")
local greaseClient = vehicle(160)
greaseClient.isServer = false
M.loadLog(greaseClient, greaseSave, "vehicle.ads")
near(M.getConfirmedData(greaseClient).items.consumables.workUnitLubrication.fields.level,
    greaseReport.items.consumables.workUnitLubrication.fields.level, "manual grease result survives save/load")
greaseSpec.consumables.workUnitLubrication.level = 0.2
strokePoint("workUnitLubrication")
local greaseEntry = greaseSpec.maintenanceLog[2]
ADS_LogEntrySyncEvent.new(greaseClient, ADS_Utils.serializeMaintenanceLogEntry(greaseEntry), false, true):run(serverConnection)
near(M.getConfirmedData(greaseClient).items.consumables.workUnitLubrication.fields.level,
    greaseSpec.consumables.workUnitLubrication.level, "client receives coalesced grease confirmation")
local previousGreaseEntry = greaseEntry
M.addEntryToMaintenanceLog(greaseVehicle, AdvancedDamageSystem.STATUS.INSPECTION,
    "NONE", "NONE", false, 0)
for _, key in ipairs(greasePoints) do
    greaseSpec.consumables[key].level = 0.2
    strokePoint(key)
end
equal(#greaseSpec.maintenanceLog, 6, "new confirmations remain after the intervening inspection")
equal(greaseSpec.maintenanceLog[2], previousGreaseEntry, "earlier confirmation stays in place")
near(M.getConfirmedData(greaseVehicle).items.consumables.workUnitLubrication.fields.level,
    greaseSpec.consumables.workUnitLubrication.level, "intervening inspection cannot hide later grease work")
g_fillTypeManager.getFillTypeNameByIndex = oldFillName

-- The hired worker's greasing replaces the pre-shift observation, too, also
-- when the later work of the day joins a line older than that observation.
do
    local key = "hitchLubrication"
    local oldPoint = ADS_ServicePoints.getInspectionPointOffset
    ADS_ServicePoints.getInspectionPointOffset = function(_, id) return id == key and {} or nil end
    local function fields() return M.getConfirmedData(greaseVehicle).items.consumables[key].fields end
    local workerEntry = nil
    for _ = 1, 2 do
        greaseSpec.consumables[key].level = 0.1
        g_currentMission.environment.dayTime = (g_currentMission.environment.dayTime or 0) + 60000
        equal(M.recordPreShiftInspection(greaseVehicle, key), true, "pre-shift inspection records the dry hitch")
        equal(M.getConsumableRecommendation(fields(), "lubrication", key), "critical", "the dry hitch needs grease")
        greaseSpec.consumables[key].level = 1
        g_currentMission.environment.dayTime = g_currentMission.environment.dayTime + 60000
        local entry = M.recordWorkerService(greaseVehicle, types.LUBRICATE, key, "ORIGINAL", 2)
        equal(entry, workerEntry or entry, "the worker keeps one line per point and day")
        workerEntry = entry
        near(fields().level, 1, "worker greasing confirms the achieved level")
        equal(M.getConsumableRecommendation(fields(), "lubrication", key), nil, "worker greasing clears the warning")
    end
    ADS_ServicePoints.getInspectionPointOffset = oldPoint
    local blowOut = M.recordWorkerService(greaseVehicle, M.BLOW_OUT_LOG_PROCEDURE_TYPE, "airFilter", nil, 0)
    equal(blowOut.servicedConsumables, nil, "a blow-out confirms no reading")
end

-- Millilitre-sized chain-oil strokes retain their cost in the history and its totals.
do
    local chainVehicle = vehicle()
    local chainKey = "implementChainLubrication"
    local entry = M.recordManualService(chainVehicle, types.LUBRICATE, chainKey, nil, 0.032, nil, true, true)
    equal(M.recordManualService(chainVehicle, types.LUBRICATE, chainKey, nil, 0.032, nil, true, true), entry,
        "chain strokes merge into one line")
    near(entry.price, 0.064, "merged chain oil cost")
    local originalFormat = g_i18n.formatMoney
    g_i18n.formatMoney = function(_, amount, decimals) return string.format("%." .. decimals .. "f", amount) end
    equal(ADS_MaintenanceLogDialog.buildWorkRow(chainVehicle, entry).price, "0.06", "chain line shows cents")
    local section = buildWorkSections(chainVehicle, entry)[1]
    equal(section.hasChainOil, true, "visit identifies chain oil for total formatting")
    near(section.totalCost, 0.064, "chain visit total")
    local unrelated = {targetId = "motorOil", procedureType = types.TOP_UP_FLUID, price = 0.064}
    equal(ADS_MaintenanceLogDialog.buildWorkRow(chainVehicle, unrelated).price, "0", "other lines retain their format")
    local saved = memoryXML()
    M.saveLog(chainVehicle, saved, "vehicle.ads")
    local restored = vehicle()
    M.loadLog(restored, saved, "vehicle.ads")
    local restoredEntry = restored.spec_AdvancedDamageSystem.maintenanceLog[1]
    near(restoredEntry.price, 0.064, "chain cost survives save and load")
    local decoded = ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(entry))
    near(decoded.price, 0.064, "chain cost survives synchronization")
    equal(ADS_MaintenanceLogDialog.buildWorkRow(restored, restoredEntry).price, "0.06", "restored line shows cents")
    g_i18n.formatMoney = originalFormat
end

print("ADS_ManualServiceTest: PASS")

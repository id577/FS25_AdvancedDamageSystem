-- Step 14 tests: Used Vehicles (history, UEY, RedTape, appraisal, reinit, XML save/load)
-- and Leasing (refreshService, breakdown, SellItemDialog / InGameMenuFrame) for supported implements
-- while isolating unsupported implements.
-- Run: python tests/run_tests.py ADS_ImplementUsedAndLeasingTest.lua

local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, tostring(message))
end
local function equal(actual, expected, message)
    assertions = assertions + 1
    assert(actual == expected, tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function noop() end
math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
table.deepCopy = function(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = table.deepCopy(v) end
    return copy
end

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_time = 0
utf8ToUpper = string.upper

Utils = {
    deepCopy = table.deepCopy,
    prependedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then return newFunc end
        return function(...) newFunc(...); return oldFunc(...) end
    end,
    appendedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then return newFunc end
        return function(...) oldFunc(...); return newFunc(...) end
    end,
    overwrittenFunction = function(oldFunc, newFunc)
        return function(self, ...) return newFunc(self, oldFunc, ...) end
    end
}

Class = function(class, parent)
    class.superClass = function() return parent end
    return { __index = class }
end

AdvancedDamageSystem = {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    STATES = { UNKNOWN = "unknown", TERRIBLE = "terrible", BAD = "bad", NORMAL = "normal", GOOD = "good", EXCELLENT = "excellent" },
    PART_TYPES = { USED = "used", AFTERMARKET = "aftermarket", OEM = "oem", PREMIUM = "premium" },
    WORKSHOP = { DEALER = "dealer", MOBILE = "mobile", OWN = "own", [1] = "dealer", [2] = "mobile", [3] = "own" },
    INSPECTION_TYPES = { VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete" },
    sanitizeNumber = function(n, fallback, lo, hi)
        n = tonumber(n) or fallback or 0
        if lo ~= nil then n = math.max(n, lo) end
        if hi ~= nil then n = math.min(n, hi) end
        return n
    end,
    getVehicleCapability = function() return false end,
    getVehicleCapabilities = function() return {} end,
    getIsVehicleExcludedByDefault = function() return false end
}

Attachable = {}
Motorized = {}
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4, JOINTTYPE_SEMITRAILER = 5, JOINTTYPE_SEMITRAILERHOOK = 6, JOINTTYPE_SEMITRAILERCAR = 7
}
WorkAreaType = { AUXILIARY = 1, CULTIVATOR = 2, PLOW = 3, SOWINGMACHINE = 4 }
VehiclePropertyState = { NONE = 1, OWNED = 2, LEASED = 3, MISSION = 4, SHOP_CONFIG = 5 }
FarmManager = { SPECTATOR_FARM_ID = 15 }
Farm = { PERMISSION = { SELL_VEHICLE = "sell" } }
MoneyType = { VEHICLE_RUNNING_COSTS = "costs" }
EconomyManager = { DEFAULT_LEASING_DEPOSIT_FACTOR = 0.02, DIRECT_SELL_MULTIPLIER = 1.0 }
MathUtil = { round = function(n) return math.floor(n + 0.5) end }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
Wearable = {
    calculateRepairPrice = function(price, damage) return price * damage * 0.2 end,
    calculateRepaintPrice = function(price, wear) return price * wear * 0.1 end
}
StoreItemUtil = {
    loadSpecsFromXML = noop,
    getDefaultPrice = function(item) return item.price or 25000 end
}
Vehicle = {
    PROPERTY_STATE_LEASED = 3,
    calculateSellPrice = function(item, _, opTime, price)
        return math.floor((price or item.price or 25000) * 0.7)
    end
}
ShopDisplayItem = { NO_CONCRETE_ITEM = {} }
SellVehicleEvent = { run = noop }
ShopController = { sell = noop }
Mission00 = { load = noop }
NetworkUtil = { getObject = function(id) return nil end }
addModEventListener = noop
g_messageCenter = { publish = noop, subscribe = noop }
g_farmManager = { getFarmById = function(_, id) return { farmId = id or 1, money = 100000, changeBalance = noop } end }
g_i18n = {
    hasText = function() return true end,
    getText = function(_, k) return tostring(k) end,
    formatMoney = function(_, v) return tostring(v) end
}
local storeItems = {
    ["plow_test.xml"] = { xmlFilename = "plow_test.xml", price = 25000, specs = { year = 2020 } },
    ["trailer_test.xml"] = { xmlFilename = "trailer_test.xml", price = 20000, specs = { year = 2020 } }
}
g_storeManager = {
    getItemByXMLFilename = function(_, f) return storeItems[f] end
}
local mockVehicles = {}
g_currentMission = {
    time = 1000,
    missionInfo = { timeScale = 1, savegameDirectory = "test" },
    environment = { dayTime = 8 * 3600000, currentDay = 1, currentPeriod = 3, currentYear = 2027 },
    missionDynamicInfo = { isMultiplayer = false },
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    getFarmId = function() return 1 end,
    getHasPlayerPermission = function() return true end,
    addMoneyChange = noop,
    vehicleSystem = {
        vehicles = mockVehicles,
        getVehicleByUniqueId = function(_, id) return mockVehicles[id] end
    }
}
g_modIsLoaded = { FS25_UsedEquipmentYards = true, FS25_RedTape = true }
g_shopController = {
    sellCalls = 0,
    sell = function(self) self.sellCalls = self.sellCalls + 1 end
}

source = function(path)
    if path == "scripts/ADS_Config.lua"
        or path == "scripts/ADS_Utils.lua"
        or path == "scripts/core/ADS_ImplementState.lua" then
        return dofile(path)
    end
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
dofile("scripts/ADS_Leasing.lua")
dofile("scripts/ADS_UsedVehicles.lua")
dofile("gui/pages/ADS_InGameMenuFrame.lua")

ADS_Leasing.preLoad()

ADS_Components.getConfiguredVehiclePrice = function(v) return v:getPrice() end
ADS_VehicleProfile = {
    getFluidCapacity = function() return 10 end,
    refresh = noop,
    resolveComponentPresence = function(_, _, applicable) return applicable end,
    getBrandReliability = function() return 1.0, 1.0 end
}
ADS_VehiclePerformance = {
    CONDITION_KINDS = { COMPONENT = "COMPONENT" },
    ConditionRegistry = {
        FAIL = { kind = "COMPONENT" },
        IMPLEMENT_HYDRAULIC_SEEPAGE = { kind = "COMPONENT" }
    },
    isComponentBreakdown = function(id)
        return id == "FAIL" or id == "IMPLEMENT_HYDRAULIC_SEEPAGE"
    end,
    createEffectSnapshot = function() return {} end,
    invalidateResolvedEffects = noop
}
ADS_VehicleState = {
    setTrackedOperatingTime = noop,
    markDirty = noop
}
ADS_LogEntrySyncEvent = {
    replaceOnClients = noop
}
ADS_UEYItemSyncEvent = {
    sendToClients = noop
}
ADS_Maintenance.raiseLifecycleDirtyFlags = noop

-- Register minimal UEY and RedTape test doubles
local ueyItems = {}
local baseValueCalls = 0
FS25_UsedEquipmentYards = {
    UsedEquipmentYards = {
        findItemForVehicle = function(v) return ueyItems[v] end
    },
    YardInventory = {
        onVehicleLoaded = noop,
        spawn = noop,
        rollItem = function() return {} end,
        createItemFromVehicle = function(_, v) return { vehicle = v } end
    },
    SellBarterDialog = {
        getBaseValue = function(v)
            baseValueCalls = baseValueCalls + 1
            return Vehicle.calculateSellPrice(g_storeManager:getItemByXMLFilename(v.configFileName))
        end
    },
    VehicleSoldEvent = { run = noop }
}

local function makeSupportedImplement(id, opHours, propertyState)
    local v
    v = {
        uniqueId = id,
        isServer = true,
        isDeleted = false,
        age = 12,
        operatingTime = (opHours or 120) * 3600000,
        damageAmount = 0.25,
        propertyState = propertyState or VehiclePropertyState.OWNED,
        configFileName = "plow_test.xml",
        spec_plow = { rotationPart = { turnAnimation = "turnPlow" } },
        spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
        spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
        spec_AdvancedDamageSystemImplement = {
            currentState = AdvancedDamageSystem.STATUS.READY,
            plannedState = AdvancedDamageSystem.STATUS.READY,
            maintenanceTimer = 0,
            conditionLevel = 1.0,
            activeBreakdowns = {},
            implementCapabilities = {
                tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.PLOW,
                hasFoldable = true,
                hasHydraulicCylinders = true,
                hasHydraulicLines = true,
                hasSoilTools = true,
                hasRotatingSoilBearings = true
            },
            components = {},
            consumables = {}
        },
        getOperatingTime = function(self) return self.operatingTime end,
        setOperatingTime = function(self, value) self.operatingTime = value end,
        getDamageAmount = function(self) return self.damageAmount end,
        setDamageAmount = function(self, value) self.damageAmount = value end,
        getPrice = function() return 25000 end,
        getDirtAmount = function() return 0 end,
        getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Test Plow " .. id end,
        getIsADSExcluded = function() return false end,
        getIsADSImplementExcluded = function() return false end,
        getIsInUse = function() return false end,
        getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystemImplement.activeBreakdowns end,
        getConditionLevel = function(self) return self.spec_AdvancedDamageSystemImplement.conditionLevel end,
        addEntryToMaintenanceLog = ADS_Maintenance.addEntryToMaintenanceLog,
        updateConditionLevel = function(self) return ADS_Components.updateConditionLevel(self) end,
        reconcileEffectLifecycle = noop
    }
    function v:getSellPrice()
        return ADS_Components.getSellPrice(self, function() return 17500 end)
    end
    ADS_Components.initializeState(v)
    ADS_Components.finalizeLoadedState(v)
    ADS_Consumables.initializeImplementState(v)
    ADS_Maintenance.initializeState(v)
    ADS_UsedVehicles.initializeState(v)
    return v
end

local function makeUnsupportedTrailer(id, propertyState)
    local v = {
        uniqueId = id,
        isServer = true,
        isDeleted = false,
        age = 12,
        operatingTime = 120 * 3600000,
        damageAmount = 0.25,
        propertyState = propertyState or VehiclePropertyState.OWNED,
        configFileName = "trailer_test.xml",
        spec_trailer = {},
        spec_AdvancedDamageSystemImplement = {
            currentState = AdvancedDamageSystem.STATUS.READY,
            plannedState = AdvancedDamageSystem.STATUS.READY,
            conditionLevel = 1.0,
            activeBreakdowns = {},
            implementCapabilities = {
                tillageProfile = ADS_ImplementState.TILLAGE_PROFILES.NONE
            }
        },
        getOperatingTime = function(self) return self.operatingTime end,
        setOperatingTime = function(self, value) self.operatingTime = value end,
        getDamageAmount = function(self) return self.damageAmount end,
        setDamageAmount = function(self, value) self.damageAmount = value end,
        getPrice = function() return 20000 end,
        getDirtAmount = function() return 0.5 end,
        getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Test Trailer " .. id end,
        getIsADSExcluded = function() return true end,
        getIsADSImplementExcluded = function() return true end,
        getActiveBreakdowns = function() return {} end
    }
    ADS_UsedVehicles.initializeState(v)
    return v
end

local function createXmlMock()
    local data = {}
    return {
        data = data,
        hasProperty = function(_, key)
            for k in pairs(data) do
                if k:sub(1, #key) == key then return true end
            end
            return false
        end,
        getValue = function(_, k, default)
            if data[k] == nil then return default end
            return data[k]
        end,
        setValue = function(_, k, val)
            data[k] = val
        end
    }
end

-- ==========================================================
--   1. ADS_UsedVehicles: HISTORY + GREASE + REINITIALIZATION
-- ==========================================================

local impl = makeSupportedImplement("impl_hist_1", 120)
local okHist, condHist = ADS_UsedVehicles.initializeVehicleFromHistory(impl, { seed = 42, pattern = "normal" })
equal(okHist, true, "initializeVehicleFromHistory succeeds on supported implement")
check(condHist < 1.0, "implement history wears condition below 1.0 after 120h (got " .. tostring(condHist) .. ")")
equal(impl.damageAmount, 0, "native damageAmount cleared after history init")
equal(impl.spec_AdvancedDamageSystemImplement._hasLoadedADSState, true, "_hasLoadedADSState marked true")
local jointState = impl.spec_AdvancedDamageSystemImplement.consumables.implementJointLubrication
check(jointState ~= nil and jointState.level < 1.0, "implement joint lubrication initialized with realistic wear from history")
check(jointState.greaseShares ~= nil, "implement joint grease shares populated from history")

local trailer = makeUnsupportedTrailer("trailer_hist_1")
local okTrailer, _, trailerReason = ADS_UsedVehicles.initializeVehicleFromHistory(trailer, { seed = 42 })
equal(okTrailer, false, "initializeVehicleFromHistory rejects unsupported trailer")
equal(trailerReason, "EXCLUDED", "unsupported trailer returns EXCLUDED reason")

-- Reinitialization & fleet loop
ADS_Main = { vehicles = { [impl.uniqueId] = impl, [trailer.uniqueId] = trailer }, numVehicles = 2 }
local reinitOk, newCond = ADS_UsedVehicles.reinitializeVehicle(impl, { seed = 99, pattern = "neglected" })
equal(reinitOk, true, "reinitializeVehicle succeeds on supported implement")
check(newCond ~= nil and newCond < 1.0, "reinitializeVehicle produces worn condition on supported implement")
local reinitTrailer, _, reinitTrailerReason = ADS_UsedVehicles.reinitializeVehicle(trailer, { seed = 99 })
equal(reinitTrailer, false, "reinitializeVehicle rejects unsupported trailer")
equal(reinitTrailerReason, "EXCLUDED", "reinitializeVehicle returns EXCLUDED for unsupported trailer")

local rCount, bCount, sCount = ADS_UsedVehicles.reinitializeAllVehicles()
equal(rCount, 1, "reinitializeAllVehicles updates only supported implement")
equal(bCount, 0, "busyCount is 0")
equal(sCount, 0, "unsupported trailer is skipped without counting as failed")

-- ==========================================================
--   2. UEY PRICING, INITIALIZATION, CUSTOMER FARM, REDTAPE, XML
-- ==========================================================

ADS_UsedVehicles.installUEYPlayerSalePricing(FS25_UsedEquipmentYards)
local tradeInImpl = makeSupportedImplement("impl_trade", 150)
tradeInImpl.spec_AdvancedDamageSystemImplement.components.implementFrame.resource = 0.50
local appraisalPrice = ADS_Components.getSellPrice(tradeInImpl, function() return 17500 end)
local tradePriceImpl = FS25_UsedEquipmentYards.SellBarterDialog.getBaseValue(tradeInImpl)
equal(tradePriceImpl, appraisalPrice, "UEY trade-in uses ADS appraisal for supported implement")
equal(baseValueCalls, 1, "UEY calls base dialog wrapper with ADS appraisal active")

local tradePriceTrailer = FS25_UsedEquipmentYards.SellBarterDialog.getBaseValue(trailer)
equal(tradePriceTrailer, 14000, "UEY trade-in keeps vanilla base price for unsupported trailer")

local ueyImpl = makeSupportedImplement("impl_uey", 10)
ueyImpl.spec_AdvancedDamageSystemImplement._hasLoadedADSState = false
local item = {
    xmlFilename = "plow_test.xml",
    operatingTime = 60 * 3600000,
    age = 24,
    damage = 0.3,
    wear = 0.2,
    price = 12000,
    minPrice = 10000,
    adsNewListing = true
}
ueyItems[ueyImpl] = item
local ueyInit = ADS_UsedVehicles.initializeUEYItem(ueyImpl, item)
equal(ueyInit, true, "initializeUEYItem initializes supported implement")
equal(ueyImpl.spec_AdvancedDamageSystemImplement.UEYItem, true, "UEYItem flag set on implement")
check(ueyImpl.spec_AdvancedDamageSystemImplement.conditionLevel < 1.0, "UEY implement receives worn components")

-- Customer farm resolution on for-sale implement
ueyImpl.spec_AdvancedDamageSystemImplement.workOrder = {
    status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING,
    customerFarmId = 2
}
equal(ADS_UsedVehicles.getCustomerFarmId(ueyImpl), 2, "getCustomerFarmId reads workOrder on implement spec")

-- Unsupported trailer skipped by UEY init
ueyItems[trailer] = { xmlFilename = "trailer_test.xml", operatingTime = 60 * 3600000, price = 9000, minPrice = 8000 }
equal(ADS_UsedVehicles.initializeUEYItem(trailer, ueyItems[trailer]), false, "initializeUEYItem skips unsupported trailer")

-- RedTape initialization
local redTapeImpl = makeSupportedImplement("impl_rt", 0, VehiclePropertyState.MISSION)
local scheme = { schemeIndex = 1, isSchemeVehicle = function(_, v) return v == redTapeImpl end }
local rtOk = ADS_UsedVehicles.initializeRedTapeVehicle(redTapeImpl, scheme, false)
equal(rtOk, true, "initializeRedTapeVehicle initializes supported mission implement")
equal(redTapeImpl.spec_AdvancedDamageSystemImplement.redTapeInitialized, true, "redTapeInitialized set on implement")
check(redTapeImpl.operatingTime > 0, "RedTape assigns positive operating hours to mission implement")
equal(ADS_UsedVehicles.initializeRedTapeVehicle(trailer, scheme, false), false, "RedTape skips unsupported trailer")

-- Save / Load round-trip
local xmlMock = createXmlMock()
ADS_UsedVehicles.saveState(ueyImpl, xmlMock, "vehicles.vehicle(0).ADSImplement")
local loadedImpl = makeSupportedImplement("impl_loaded", 0)
ADS_UsedVehicles.loadState(loadedImpl, xmlMock, "vehicles.vehicle(0).ADSImplement")
equal(loadedImpl.spec_AdvancedDamageSystemImplement.UEYItem, true, "UEYItem survives save/load on implement")
equal(loadedImpl.spec_AdvancedDamageSystemImplement._hasLoadedADSState, true, "_hasLoadedADSState preserved on implement load")

-- ==========================================================
--   3. ADS_Leasing & ADS_InGameMenuFrame RETURN FOR IMPLEMENT
-- ==========================================================

local leasedImpl = makeSupportedImplement("impl_lease", 20, VehiclePropertyState.LEASED)
equal(ADS_Leasing.isSupportedVehicle(leasedImpl), true, "ADS_Leasing supports leased supported implement")

local leasedTrailer = makeUnsupportedTrailer("trailer_lease", VehiclePropertyState.LEASED)
equal(ADS_Leasing.isSupportedVehicle(leasedTrailer), false, "ADS_Leasing excludes leased unsupported trailer")

ADS_Leasing.refreshService(leasedImpl)
local leaseRecord = ADS_Leasing.getServiceRecord(leasedImpl)
equal(leaseRecord.initialized, true, "ADS_Leasing.refreshService initializes lease record for implement")
check(leaseRecord.componentBaselines.implementFrame ~= nil, "lease baseline records implementFrame stress")

-- Add dry grease and an active hydraulic breakdown to verify breakdown rows on leased implement
leasedImpl.spec_AdvancedDamageSystemImplement.consumables.implementJointLubrication.level = 0.0
leasedImpl.spec_AdvancedDamageSystemImplement.activeBreakdowns = {
    IMPLEMENT_HYDRAULIC_SEEPAGE = { componentId = "implementHydraulicHoses", progress = 1.0 }
}
local breakdown = ADS_Leasing.getReturnBreakdown(leasedImpl)
check(breakdown.raw.repairs > 0, "leased implement return includes active breakdown repair cost")
check(breakdown.raw.consumables > 0, "leased implement return includes dry grease service cost")
check(breakdown.charge.total < 0, "leased implement return produces negative charge total for penalties")

local trailerBreakdown = ADS_Leasing.getReturnBreakdown(leasedTrailer)
equal(trailerBreakdown.charge.total, 0, "leased unsupported trailer incurs zero ADS lease penalties")

-- ADS_InGameMenuFrame:onSellSelectedVehicle
local sellDialogShownFor = nil
ADS_SellItemDialog = {
    show = function(v, _, callback, target, args)
        sellDialogShownFor = v
        ADS_SellItemDialog.confirm = function() callback(target, true, unpack(args or {})) end
    end
}
local menuFrame = {
    selectedVehicle = leasedImpl,
    getSelectedVehicle = function(self) return self.selectedVehicle end,
    sellVehicle = ADS_InGameMenuFrame.sellVehicle,
    onADSSellDialogCallback = ADS_InGameMenuFrame.onADSSellDialogCallback
}
g_shopController.sellCalls = 0
ADS_InGameMenuFrame.onSellSelectedVehicle(menuFrame)
equal(sellDialogShownFor, leasedImpl, "InGameMenuFrame opens ADS_SellItemDialog for leased supported implement")
equal(g_shopController.sellCalls, 0, "InGameMenuFrame skips direct vanilla sell for leased supported implement")

-- The selection moves while the dialog is open: the shown implement is sold.
do
    local oldEvent, oldClient, oldBlock, sold = SellVehicleEvent, g_client, ADS_Leasing.showVehicleSaleBlock, nil
    SellVehicleEvent = {new = function(vehicle) return vehicle end}
    g_client = {getServerConnection = function() return {sendEvent = function(_, vehicle) sold = vehicle end} end}
    ADS_Leasing.showVehicleSaleBlock = function() return false end
    menuFrame.selectedVehicle = leasedTrailer
    ADS_SellItemDialog.confirm()
    equal(sold, leasedImpl, "the confirmed vehicle is the one shown in the dialog")
    sold, leasedImpl.isDeleted = nil, true
    ADS_SellItemDialog.confirm()
    equal(sold, nil, "a vehicle gone meanwhile sells nothing")
    leasedImpl.isDeleted = nil
    SellVehicleEvent, g_client, ADS_Leasing.showVehicleSaleBlock = oldEvent, oldClient, oldBlock
end

sellDialogShownFor = nil
menuFrame.selectedVehicle = leasedTrailer
ADS_InGameMenuFrame.onSellSelectedVehicle(menuFrame)
equal(sellDialogShownFor, nil, "InGameMenuFrame does not open ADS_SellItemDialog for leased unsupported trailer")
equal(g_shopController.sellCalls, 1, "InGameMenuFrame passes leased unsupported trailer straight to vanilla sell")

print(string.format("ADS_ImplementUsedAndLeasingTest: %d assertions passed", assertions))

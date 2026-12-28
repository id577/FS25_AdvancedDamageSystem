-- Phase 1 AdvancedDamageSystemImplement specialization, registration, capabilities,
-- hitch context, save/network symmetry, and consumer isolation.
-- Run: python tests/run_tests.py ADS_ImplementSpecializationTest.lua

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(condition, message)
    checks = checks + 1
    assert(condition, tostring(message))
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end

bitAND = function(a, b)
    local result, bit = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then
            result = result + bit
        end
        a = math.floor(a / 2)
        b = math.floor(b / 2)
        bit = bit * 2
    end
    return result
end

local function noop() end

Utils = {
    prependedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then
            return newFunc
        end
        return function(...)
            newFunc(...)
            return oldFunc(...)
        end
    end,
    appendedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then
            return newFunc
        end
        return function(...)
            oldFunc(...)
            return newFunc(...)
        end
    end,
    overwrittenFunction = function(oldFunc, newFunc)
        return function(self, ...)
            return newFunc(self, oldFunc, ...)
        end
    end
}

local registeredEventListeners = {}
local registeredFunctions = {}
local registeredOverwritten = {}
SpecializationUtil = {
    hasSpecialization = function(spec, specializations)
        for _, candidate in ipairs(specializations) do
            if candidate == spec then
                return true
            end
        end
        return false
    end,
    registerEventListener = function(vehicleType, eventName, specObject)
        registeredEventListeners[vehicleType] = registeredEventListeners[vehicleType] or {}
        table.insert(registeredEventListeners[vehicleType], { eventName = eventName, spec = specObject })
    end,
    registerFunction = function(vehicleType, funcName, func)
        registeredFunctions[vehicleType] = registeredFunctions[vehicleType] or {}
        registeredFunctions[vehicleType][funcName] = func
    end,
    registerOverwrittenFunction = function(vehicleType, funcName, func)
        registeredOverwritten[vehicleType] = registeredOverwritten[vehicleType] or {}
        registeredOverwritten[vehicleType][funcName] = func
    end
}

Attachable = {}
Motorized = {}
AttacherJoints = {
    JOINTTYPE_IMPLEMENT = 1,
    JOINTTYPE_TRAILER = 2,
    JOINTTYPE_TRAILERLOW = 3,
    JOINTTYPE_TRAILERCAR = 4,
    JOINTTYPE_SEMITRAILER = 5,
    JOINTTYPE_SEMITRAILERHOOK = 6,
    JOINTTYPE_SEMITRAILERCAR = 7
}
WorkAreaType = {
    AUXILIARY = 1,
    CULTIVATOR = 2,
    PLOW = 3,
    SOWINGMACHINE = 4
}
VehiclePropertyState = {
    NONE = 0,
    OWNED = 1,
    LEASED = 2,
    MISSION = 3,
    SHOP_CONFIG = 4
}
FarmManager = { SPECTATOR_FARM_ID = 15 }
g_farmManager = {
    getFarmById = function(_, farmId)
        if farmId == 1 then
            return { farmId = 1 }
        end
        return nil
    end
}
WeatherType = { SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4 }
StoreSpecies = { VEHICLE = 1 }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
XMLFile = { loadIfExists = function() return nil end }

local specializationClasses = {}
g_specializationManager = {
    addSpecialization = function(_, name, className, filename)
        specializationClasses[name] = { className = className, filename = filename }
    end,
    getSpecializationObjectByName = function(self, name)
        if self.overrideObjects ~= nil and self.overrideObjects[name] ~= nil then
            return self.overrideObjects[name]
        end
        local entry = specializationClasses[name]
        if entry == nil then
            return nil
        end
        return _G[entry.className]
    end
}

g_storeManager = { addSpecType = noop, specTypes = {} }
g_vehicleTypeManager = { types = {} }
TypeManager = { finalizeTypes = noop }
FSBaseMission = { onStartMission = noop, saveSavegame = noop, sendInitialClientState = noop }
Mission00 = { loadMission00Finished = noop }
WorkshopScreen = { setVehicle = noop, setStatusBarValue = noop }
InGameMenuStatisticsFrame = { populateCellForItemInSection = noop }
ShopConfigScreen = { processAttributeData = noop, updateButtons = noop }
g_messageCenter = { publish = noop }
addModEventListener = noop
addConsoleCommand = noop

ADS_Canisters = {
    installShopHooks = noop,
    updateFillTypeWarning = noop,
    updatePendingParkStates = noop,
    updateGroundRescueServer = noop,
    resetFillTypeAvailability = noop,
    releaseAssets = noop,
    resetPendingParkStates = noop
}
adsHandTools = { installToolBoxColorHooks = noop }
ADS_ObjectStorage = { installHooks = noop }
ADS_Cables = { update = noop, deleteAll = noop }
dofile("scripts/items/ADS_DrumPump.lua")
ADS_DrumPlacement = {update = function() end, reset = function() end}
ADS_DrumBung = {update = function() end, reset = function() end}
ADS_VehicleToolBox = { update = noop, reset = noop }
ADS_Compat = { tryInstallAll = noop }
ADS_WorkshopDialog = {}
ADS_WorkshopChangeStatusEvent = { send = noop }
ADS_UsedFluids = { reset = noop }
ADS_ServicePointHud = { delete = noop }
ADS_FieldDrain = { reset = noop }
ADS_FieldFilters = { reset = noop }
ADS_SettingsPage = { reset = noop }

local missionTime = 1000
local missionIsServer = true
local vehiclesByUniqueId = {}
g_currentMission = {
    time = missionTime,
    getIsServer = function() return missionIsServer end,
    getIsClient = function() return false end,
    vehicleSystem = {
        getVehicleByUniqueId = function(_, uniqueId)
            return vehiclesByUniqueId[uniqueId]
        end
    }
}

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"

-- Load real config, utils, implement specialization, and ADS_Main.
source = function(path)
    if path == "scripts/ADS_Config.lua"
        or path == "scripts/ADS_Utils.lua"
        or path == "scripts/core/ADS_ImplementState.lua" then
        return dofile(path)
    end
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")

AdvancedDamageSystem = AdvancedDamageSystem or {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" }
}
dofile("scripts/ADS_Main.lua")
dofile("scripts/ADS_UsedVehicles.lua")

local function createStream()
    return { index = 0 }
end
streamWriteBool = function(stream, value)
    table.insert(stream, { valueType = "bool", value = value == true })
    return value == true
end
streamWriteUIntN = function(stream, value, bits)
    check(value >= 0 and value < 2 ^ bits, "unsigned stream value fits the field")
    table.insert(stream, { valueType = "uint" .. bits, value = value })
end
streamWriteString = function(stream, value)
    table.insert(stream, { valueType = "string", value = tostring(value) })
end
local function readStreamTyped(stream, expectedType)
    stream.index = stream.index + 1
    local entry = stream[stream.index]
    check(entry ~= nil, "stream has unread entry of type " .. expectedType)
    equal(entry.valueType, expectedType, "stream type matches " .. expectedType)
    return entry.value
end
streamReadBool = function(stream) return readStreamTyped(stream, "bool") end
streamReadString = function(stream) return readStreamTyped(stream, "string") end
streamReadUIntN = function(stream, bits) return readStreamTyped(stream, "uint" .. bits) end

local function createXmlStorage(initialValues)
    local values = initialValues or {}
    return {
        values = values,
        setValue = function(_, key, value)
            values[key] = value
        end,
        getValue = function(_, key, defaultValue)
            if values[key] == nil then
                return defaultValue
            end
            return values[key]
        end
    }
end

local function makeImplementVehicle(opts)
    opts = opts or {}
    local nextFlag = 1
    local vehicle = {
        uniqueId = opts.uniqueId,
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isDeleted = opts.isDeleted == true,
        isDeleting = opts.isDeleting == true,
        isVehicleSaved = opts.isVehicleSaved,
        isRegistered = opts.isRegistered,
        propertyState = opts.propertyState ~= nil and opts.propertyState or VehiclePropertyState.OWNED,
        ownerFarmId = opts.ownerFarmId ~= nil and opts.ownerFarmId or 1,
        inShowroom = opts.inShowroom == true,
        attacherVehicle = opts.attacherVehicle,
        rootVehicle = opts.rootVehicle,
        chainLowered = opts.chainLowered == true,
        lowered = opts.lowered == true,
        dirtyCount = 0,
        lastRaisedFlag = nil,
        updateCalls = {},
        spec_workArea = opts.spec_workArea,
        spec_foldable = opts.spec_foldable,
        spec_wheels = opts.spec_wheels,
        spec_powerTakeOffs = opts.spec_powerTakeOffs,
        spec_powerConsumer = opts.spec_powerConsumer,
        spec_connectionHoses = opts.spec_connectionHoses,
        spec_cylindered = opts.spec_cylindered,
        spec_plow = opts.spec_plow,
        spec_trailer = opts.spec_trailer,
        spec_attachable = opts.spec_attachable
    }

    function vehicle:getNextDirtyFlag()
        local flag = nextFlag
        nextFlag = nextFlag * 2
        return flag
    end
    function vehicle:raiseDirtyFlags(flag)
        self.dirtyCount = self.dirtyCount + 1
        self.lastRaisedFlag = flag
    end
    function vehicle:getOwnerFarmId()
        return self.ownerFarmId
    end
    function vehicle:getIsInShowroom()
        return self.inShowroom
    end
    function vehicle:getAttacherVehicle()
        return self.attacherVehicle
    end
    function vehicle:getRootVehicle()
        return self.rootVehicle or self
    end
    function vehicle:getIsImplementChainLowered()
        return self.chainLowered
    end
    function vehicle:getIsLowered()
        return self.lowered
    end
    function vehicle:getIsWorkAreaActive(area)
        return area.mockActive == true
    end
    function vehicle:getIsWorkAreaProcessing(area)
        return area.mockProcessing == true
    end

    vehicle.onLoad = AdvancedDamageSystemImplement.onLoad
    vehicle.onPostLoad = AdvancedDamageSystemImplement.onPostLoad
    vehicle.onLoadEnd = AdvancedDamageSystemImplement.onLoadEnd
    vehicle.onDelete = AdvancedDamageSystemImplement.onDelete
    vehicle.onUpdate = AdvancedDamageSystemImplement.onUpdate
    vehicle.onPostAttach = AdvancedDamageSystemImplement.onPostAttach
    vehicle.onPostDetach = AdvancedDamageSystemImplement.onPostDetach
    vehicle.onWriteStream = AdvancedDamageSystemImplement.onWriteStream
    vehicle.onReadStream = AdvancedDamageSystemImplement.onReadStream
    vehicle.onWriteUpdateStream = AdvancedDamageSystemImplement.onWriteUpdateStream
    vehicle.onReadUpdateStream = AdvancedDamageSystemImplement.onReadUpdateStream
    vehicle.saveToXMLFile = AdvancedDamageSystemImplement.saveToXMLFile
    vehicle.setADSImplementPlayerExcluded = AdvancedDamageSystemImplement.setADSImplementPlayerExcluded
    vehicle.getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded
    vehicle.getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded
    vehicle.repairVehicle = Utils.overwrittenFunction(
        opts.nativeRepair or function(self) self.nativeRepairCalls = (self.nativeRepairCalls or 0) + 1 end,
        AdvancedDamageSystemImplement.repairVehicle
    )
    vehicle.adsImplementUpdate = function(self, dt, isInactive, calendarTime)
        table.insert(self.updateCalls, { dt = dt, isInactive = isInactive, calendarTime = calendarTime })
        AdvancedDamageSystemImplement.adsImplementUpdate(self, dt, isInactive, calendarTime)
    end

    return vehicle
end

-- ==========================================================
-- 1. TYPE SPECIALIZATION ASSIGNMENT
-- ==========================================================

equal(AdvancedDamageSystemImplement.prerequisitesPresent({ Attachable }), true, "attachable without motorized qualifies")
equal(AdvancedDamageSystemImplement.prerequisitesPresent({ Attachable, Motorized }), false, "motorized excluded from prerequisites")
equal(AdvancedDamageSystemImplement.prerequisitesPresent({ Motorized }), false, "motorized-only excluded")
equal(AdvancedDamageSystemImplement.prerequisitesPresent({}), false, "empty specializations excluded")

local listenerType = {}
AdvancedDamageSystemImplement.registerEventListeners(listenerType)
local listenerNames = {}
for _, entry in ipairs(registeredEventListeners[listenerType] or {}) do
    listenerNames[entry.eventName] = entry.spec
end
for _, expectedEvent in ipairs({
    "onLoad", "onPostLoad", "onLoadEnd", "onDelete", "onUpdate",
    "onPostAttach", "onPostDetach",
    "onWriteStream", "onReadStream", "onWriteUpdateStream", "onReadUpdateStream"
}) do
    equal(listenerNames[expectedEvent], AdvancedDamageSystemImplement, "event listener registered: " .. expectedEvent)
end

do
    local oldSowing, oldAI = SowingMachine, AIImplement
    SowingMachine, AIImplement = {}, {}
    local drillType = {specializations = {Attachable, SowingMachine, AIImplement}}
    AdvancedDamageSystemImplement.registerEventListeners(drillType)
    local listeners = {}
    for _, entry in ipairs(registeredEventListeners[drillType]) do listeners[entry.eventName] = entry.spec end
    for _, event in ipairs({"onEndWorkAreaProcessing", "onStateChange", "onAIImplementEnd"}) do
        equal(listeners[event], AdvancedDamageSystemImplement, "supply listener " .. event)
        equal(listenerNames[event], nil, "supply listener absent from unrelated types " .. event)
    end
    SowingMachine, AIImplement = oldSowing, oldAI
end

local funcType = {}
AdvancedDamageSystemImplement.registerFunctions(funcType)
for _, expectedFunc in ipairs({
    "adsImplementUpdate", "setADSImplementPlayerExcluded", "getIsADSImplementExcluded"
}) do
    check(type(registeredFunctions[funcType][expectedFunc]) == "function", "function registered: " .. expectedFunc)
end

local overwrittenType = {}
AdvancedDamageSystemImplement.registerOverwrittenFunctions(overwrittenType)
for _, expectedOverwritten in ipairs({
    "isDetachAllowed",
    "getPowerMultiplier", "getSpeedLimit",
    "processPlowArea", "processCultivatorArea", "processVineCultivatorArea",
    "processWeederArea", "processRidgeFormerArea", "processRollerArea",
    "repairVehicle"
}) do
    check(type(registeredOverwritten[overwrittenType][expectedOverwritten]) == "function",
        "overwritten function registered: " .. expectedOverwritten)
end

check(type(ADS_ImplementState.getDirectionNode) == "function", "ADS_ImplementState.getDirectionNode is exported")
equal(ADS_ImplementState.getDirectionNode({ spec_plow = { directionNode = 41 }, rootNode = 99 }), 41,
    "getDirectionNode prefers plow directionNode")
equal(ADS_ImplementState.getDirectionNode({ spec_cultivator = { directionNode = 42 }, rootNode = 99 }), 42,
    "getDirectionNode falls back to cultivator directionNode")
equal(ADS_ImplementState.getDirectionNode({ rootNode = 99 }), 99,
    "getDirectionNode falls back to rootNode")

local function makeTypeEntry(specNames)
    local byName = {}
    for _, name in ipairs(specNames) do
        byName[name] = {}
    end
    return {
        specializationsByName = byName,
        specializationNames = {},
        specializations = {}
    }
end

g_vehicleTypeManager.types = {
    tractor = makeTypeEntry({ "motorized", "attachable" }),
    cultivator = makeTypeEntry({ "attachable", "workArea" }),
    bigBag = makeTypeEntry({ "attachable", "pallet" }),
    trainTrailer = makeTypeEntry({ "attachable", "splineVehicle" }),
    conveyorBeltUnpowered = makeTypeEntry({ "attachable" }),
    baleWrapper = makeTypeEntry({ "attachable" }),
    craneTrailer = makeTypeEntry({ "attachable" }),
    pushHandTool = makeTypeEntry({ "attachable", "pushHandTool" }),
    customPushHandTool = makeTypeEntry({ "attachable", "FS25_Example.PushHandTool" })
}

ADS_Main.registerSpecializationToVehicles()

check(g_vehicleTypeManager.types.tractor.specializationsByName.AdvancedDamageSystem ~= nil,
    "motorized tractor gets AdvancedDamageSystem")
equal(g_vehicleTypeManager.types.tractor.specializationsByName.AdvancedDamageSystemImplement, nil,
    "motorized tractor does not get AdvancedDamageSystemImplement")

equal(g_vehicleTypeManager.types.cultivator.specializationsByName.AdvancedDamageSystem, nil,
    "mounted cultivator does not get AdvancedDamageSystem")
equal(g_vehicleTypeManager.types.cultivator.specializationsByName.AdvancedDamageSystemImplement,
    AdvancedDamageSystemImplement, "mounted cultivator gets AdvancedDamageSystemImplement")

for _, excludedType in ipairs({
    "bigBag", "trainTrailer", "conveyorBeltUnpowered", "baleWrapper",
    "craneTrailer", "pushHandTool", "customPushHandTool"
}) do
    local byName = g_vehicleTypeManager.types[excludedType].specializationsByName
    equal(byName.AdvancedDamageSystemImplement, nil, excludedType .. " excluded from AdvancedDamageSystemImplement")
    equal(byName.AdvancedDamageSystem, nil, excludedType .. " excluded from AdvancedDamageSystem")
end

-- ==========================================================
-- 2. FLEET QUEUE LIFECYCLE & FRAME DISTRIBUTION
-- ==========================================================

ADS_Main:deleteMap()
vehiclesByUniqueId = {}

-- Loaded implement already has uniqueId before onLoad/onLoadEnd.
local loadedImplement = makeImplementVehicle({ uniqueId = "imp_loaded", spec_plow = {} })
vehiclesByUniqueId["imp_loaded"] = loadedImplement
loadedImplement:onLoad(nil)
loadedImplement:onPostLoad(nil)
loadedImplement:onLoadEnd(nil)
equal(ADS_Main.vehicles["imp_loaded"], loadedImplement, "loaded implement registers on onLoadEnd")
equal(ADS_Main.numVehicles, 1, "numVehicles increments for loaded implement")
equal(loadedImplement.spec_AdvancedDamageSystemImplement.registeredUniqueId, "imp_loaded", "registeredUniqueId saved")

-- Newly bought implement gets uniqueId only after onPostLoad and before onLoadEnd.
local boughtImplement = makeImplementVehicle({ uniqueId = nil, spec_plow = {} })
boughtImplement:onLoad(nil)
boughtImplement:onPostLoad(nil)
equal(ADS_Main.numVehicles, 1, "unassigned uniqueId does not register during onPostLoad")
boughtImplement.uniqueId = "imp_bought"
vehiclesByUniqueId["imp_bought"] = boughtImplement
boughtImplement:onLoadEnd(nil)
equal(ADS_Main.vehicles["imp_bought"], boughtImplement, "bought implement registers on onLoadEnd")
equal(ADS_Main.numVehicles, 2, "numVehicles increments for bought implement")

-- Late-assigned uniqueId registers via onUpdate fallback once.
local lateImplement = makeImplementVehicle({ uniqueId = nil, spec_plow = {} })
lateImplement:onLoad(nil)
lateImplement:onPostLoad(nil)
lateImplement:onLoadEnd(nil)
equal(ADS_Main.numVehicles, 2, "nil uniqueId stays unregistered after onLoadEnd")
lateImplement.uniqueId = "imp_late"
vehiclesByUniqueId["imp_late"] = lateImplement
lateImplement:onUpdate(16)
equal(ADS_Main.vehicles["imp_late"], lateImplement, "late uniqueId registers on onUpdate")
equal(ADS_Main.numVehicles, 3, "numVehicles increments for late implement")
lateImplement:onDelete()
vehiclesByUniqueId["imp_late"] = nil
equal(ADS_Main.numVehicles, 2, "deleting late implement restores numVehicles")

-- Shop preview implement must NEVER register or simulate.
local shopPreview = makeImplementVehicle({
    uniqueId = "imp_preview",
    propertyState = VehiclePropertyState.SHOP_CONFIG,
    inShowroom = true,
    isVehicleSaved = false,
    isRegistered = false,
    isServer = true
})
vehiclesByUniqueId["imp_preview"] = shopPreview
shopPreview:onLoad(nil)
shopPreview:onPostLoad(nil)
shopPreview:onLoadEnd(nil)
shopPreview:onUpdate(250)
shopPreview:onUpdate(250)
equal(ADS_Main.vehicles["imp_preview"], nil, "shop preview never registers in ADS_Main.vehicles")
equal(ADS_Main.numVehicles, 2, "shop preview does not change numVehicles")
equal(shopPreview.spec_AdvancedDamageSystemImplement.registeredUniqueId, nil, "shop preview registeredUniqueId stays nil")
equal(#shopPreview.updateCalls, 0, "shop preview never simulates via onUpdate")
shopPreview:onDelete()
equal(ADS_Main.numVehicles, 2, "deleting unregistered preview leaves numVehicles intact")

-- Individual non-trackable gates also block registration.
local gateCases = {
    { label = "SHOP_CONFIG alone", opts = { uniqueId = "g1", propertyState = VehiclePropertyState.SHOP_CONFIG } },
    { label = "showroom alone", opts = { uniqueId = "g2", inShowroom = true } },
    { label = "isVehicleSaved=false", opts = { uniqueId = "g3", isVehicleSaved = false } },
    { label = "isRegistered=false", opts = { uniqueId = "g4", isRegistered = false } },
    { label = "not in vehicleSystem", opts = { uniqueId = "g5", skipVehicleSystem = true } },
    { label = "non-server", opts = { uniqueId = "g6", isServer = false } },
    { label = "spectator farm", opts = { uniqueId = "g7", ownerFarmId = FarmManager.SPECTATOR_FARM_ID } }
}
for _, case in ipairs(gateCases) do
    local candidate = makeImplementVehicle(case.opts)
    if not case.opts.skipVehicleSystem then
        vehiclesByUniqueId[candidate.uniqueId] = candidate
    end
    candidate:onLoad(nil)
    candidate:onPostLoad(nil)
    candidate:onLoadEnd(nil)
    candidate:onUpdate(250)
    equal(ADS_Main.vehicles[candidate.uniqueId], nil, "rejected by gate: " .. case.label)
    vehiclesByUniqueId[candidate.uniqueId] = nil
end

-- Frame-distributed simulation via ADS_Main:update alongside a motorized tractor.
ADS_Main:deleteMap()
vehiclesByUniqueId = {}
missionTime = 1000
g_currentMission.time = missionTime

local tractorUpdates = 0
local savedTractorUpdate = AdvancedDamageSystem.updateScheduledSimulation
AdvancedDamageSystem.updateScheduledSimulation = function(vehicle, dt)
    tractorUpdates = tractorUpdates + 1
    equal(dt, ADS_Config.MAIN.UPDATE_DELAY, "tractor receives UPDATE_DELAY step")
end

local tractor = {
    uniqueId = "trac_1",
    isServer = true,
    spec_motorized = {},
    spec_AdvancedDamageSystem = { metaUpdateTimer = 0 },
    getIsADSExcluded = function() return false end,
    isUnderRoof = function() return false end
}
local simImplement = makeImplementVehicle({ uniqueId = "imp_sim", spec_plow = {} })
vehiclesByUniqueId["imp_sim"] = simImplement
simImplement:onLoad(nil)
simImplement:onPostLoad(nil)
simImplement:onLoadEnd(nil)
check(ADS_Main.registerTrackedVehicle(tractor), "tractor registered via ADS_Main")
equal(ADS_Main.numVehicles, 2, "fleet has 1 tractor + 1 implement")

-- Registered implement's onUpdate must NOT run simulation.
for _ = 1, 5 do
    simImplement:onUpdate(250)
end
equal(#simImplement.updateCalls, 0, "registered implement onUpdate does not duplicate simulation")

-- With 2 vehicles and UPDATE_DELAY = 250 ms, timePerVehicle = 125 ms.
ADS_Main:update(100)
equal(tractorUpdates + #simImplement.updateCalls, 0, "sub-step dt=100 waits for 125ms slice")

g_currentMission.time = g_currentMission.time + 125
ADS_Main:update(25)
equal(tractorUpdates + #simImplement.updateCalls, 1, "first 125ms slice updates exactly 1 vehicle")

g_currentMission.time = g_currentMission.time + 125
ADS_Main:update(125)
equal(tractorUpdates, 1, "tractor updated once over 250ms")
equal(#simImplement.updateCalls, 1, "implement updated once over 250ms")

g_currentMission.time = g_currentMission.time + 125
ADS_Main:update(125)
g_currentMission.time = g_currentMission.time + 125
ADS_Main:update(125)
equal(tractorUpdates, 2, "tractor updated twice over 500ms")
equal(#simImplement.updateCalls, 2, "implement updated twice over 500ms")

-- Deleting an implement when ADS_Main.previousKey == implement.uniqueId must clear previousKey.
local safetyCounter = 0
while ADS_Main.previousKey ~= simImplement.uniqueId do
    safetyCounter = safetyCounter + 1
    check(safetyCounter <= 4, "previousKey reaches implement uniqueId")
    g_currentMission.time = g_currentMission.time + 125
    ADS_Main:update(125)
end
equal(ADS_Main.previousKey, simImplement.uniqueId, "previousKey points at implement before delete")

simImplement:onDelete()
vehiclesByUniqueId["imp_sim"] = nil
equal(ADS_Main.previousKey, nil, "onDelete clears ADS_Main.previousKey when it matched")
equal(ADS_Main.vehicles["imp_sim"], nil, "onDelete removes implement from ADS_Main.vehicles")
equal(ADS_Main.numVehicles, 1, "onDelete decrements ADS_Main.numVehicles")

local tractorBeforeDeleteNext = tractorUpdates
g_currentMission.time = g_currentMission.time + 250
ADS_Main:update(250)
g_currentMission.time = g_currentMission.time + 250
ADS_Main:update(250)
equal(tractorUpdates, tractorBeforeDeleteNext + 2, "subsequent ADS_Main:update continues without next() error")

-- deleteMap resets vehicles, numVehicles, previousKey, and updateAlphaTimer.
ADS_Main:update(50)
check(ADS_Main.updateAlphaTimer > 0, "updateAlphaTimer accumulated before deleteMap")
check(ADS_Main.previousKey ~= nil, "previousKey non-nil before deleteMap")
ADS_Main:deleteMap()
equal(next(ADS_Main.vehicles), nil, "deleteMap clears ADS_Main.vehicles")
equal(ADS_Main.numVehicles, 0, "deleteMap resets numVehicles")
equal(ADS_Main.previousKey, nil, "deleteMap resets previousKey")
equal(ADS_Main.updateAlphaTimer, 0, "deleteMap resets updateAlphaTimer")

AdvancedDamageSystem.updateScheduledSimulation = savedTractorUpdate

-- ==========================================================
-- 3. CAPABILITY DETECTION
-- ==========================================================

local function loadCapabilities(opts)
    local v = makeImplementVehicle(opts)
    v:onLoad(nil)
    v:onPostLoad(nil)
    return v.spec_AdvancedDamageSystemImplement.implementCapabilities
end

local function assertCapabilities(actual, expected, label)
    for _, key in ipairs({
        "hasWorkAreas", "hasFoldable", "hasOwnWheels", "hasPtoInput",
        "hasHydraulicLines", "hasHydraulicCylinders", "isTrailed"
    }) do
        equal(actual[key], expected[key] == true, label .. "." .. key)
    end
end

-- akp122-like rigid 3-point mounted cultivator
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_powerConsumer = { forceNode = 1 },
    spec_cylindered = { movingParts = {}, movingTools = {} },
    spec_foldable = { hasFoldingParts = false, foldingParts = {} },
    spec_wheels = { wheels = {
        { visualWheels = {}, physics = { radius = 0.07 } },
        { visualWheels = {}, physics = { radius = 0.07 } },
        { visualWheels = {}, physics = { radius = 0.07 } }
    } },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true }, "akp122-like rigid cultivator")

-- combiplow-like pass-through PTO + hoseSkipNodes
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_powerTakeOffs = { inputPowerTakeOffs = {}, outputPowerTakeOffs = { { node = 1 } } },
    spec_connectionHoses = { hoseNodes = {}, hoseSkipNodes = { { node = 1 } } },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true }, "combiplow-like pass-through PTO")

-- powerchain800-like virtual powerConsumer without inputPowerTakeOffs
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_powerConsumer = { forceNode = 1 },
    spec_powerTakeOffs = { inputPowerTakeOffs = {} },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true }, "powerchain800-like virtual powerConsumer")

-- zats3200-like virtual powerConsumer with hydraulic lines, no cylinders
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } },
    spec_powerConsumer = {},
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } },
    spec_cylindered = { movingParts = {}, movingTools = {} },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true, hasHydraulicLines = true }, "zats3200-like spreader")

-- kredo-like active PTO implement: hydraulic lines & cylinders toggle via connectionHoses.hoseNodes
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_powerTakeOffs = { inputPowerTakeOffs = { { inputNode = 1 } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
    spec_connectionHoses = { hoseNodes = { { type = "electric" } } }
}), { hasWorkAreas = true, hasPtoInput = true }, "kredo-like without hydraulic hoses")

assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_powerTakeOffs = { inputPowerTakeOffs = { { inputNode = 1 } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
}), { hasWorkAreas = true, hasPtoInput = true, hasHydraulicLines = true, hasHydraulicCylinders = true },
    "kredo-like with hydraulic hoses")

-- cenio4000-like hydraulic depth cultivator
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true, hasHydraulicLines = true, hasHydraulicCylinders = true }, "cenio4000-like hydraulic depth")

-- tiger8MT-like trailed folding 2-point drawbar cultivator
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR } } },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } }
    },
    spec_wheels = { wheels = { { visualWheels = { { node = 1 } } } } },
    spec_foldable = { foldingParts = { { animName = "fold" } } },
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
}), {
    hasWorkAreas = true,
    hasFoldable = true,
    hasOwnWheels = true,
    hasHydraulicLines = true,
    hasHydraulicCylinders = true,
    isTrailed = true
}, "tiger8MT-like trailed folding cultivator")

-- pov5xl-like reversible plow
assertCapabilities(loadCapabilities({
    spec_workArea = { workAreas = { { type = WorkAreaType.PLOW } } },
    spec_plow = { rotationPart = { turnAnimation = "turnPlow" } },
    spec_foldable = { foldingParts = { { animName = "fold" } } },
    spec_attachable = {
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
    }
}), { hasWorkAreas = true, hasFoldable = true, hasHydraulicCylinders = true }, "pov5xl-like reversible plow")

-- hdht52 / frontloaderPalletFork-like non-hydraulic cylindered
assertCapabilities(loadCapabilities({
    spec_cylindered = {
        movingParts = { { translatingParts = { { node = 1 } }, playSound = false } },
        movingTools = { { playSound = false } }
    },
    spec_connectionHoses = { hoseNodes = {} }
}), {}, "hdht52/palletFork-like non-hydraulic cylindered")

-- ==========================================================
-- 4. HITCH CONTEXT
-- ==========================================================

local auxArea = { type = WorkAreaType.AUXILIARY, mockActive = true, mockProcessing = true, lastProcessingTime = 5 }
local mainArea = { type = WorkAreaType.CULTIVATOR, isActive = true, mockActive = false, mockProcessing = false, lastProcessingTime = 0 }
local hitchImp = makeImplementVehicle({
    uniqueId = "imp_hitch",
    spec_workArea = { workAreas = { auxArea, mainArea } }
})
hitchImp:onLoad(nil)
hitchImp:onPostLoad(nil)

local ctx = hitchImp.spec_AdvancedDamageSystemImplement.hitchContext
equal(ctx.rootVehicle, nil, "detached rootVehicle is nil")
equal(ctx.isAttached, false, "detached isAttached is false")
equal(ctx.isLowered, false, "detached isLowered is false")
equal(ctx.workAreaActive, false, "auxiliary and area.isActive do not activate workAreaActive")

-- Attached to a detached non-motorized dolly
local dolly = { uniqueId = "dolly_1" }
hitchImp.attacherVehicle = dolly
hitchImp.rootVehicle = dolly
hitchImp.chainLowered = true
hitchImp:onPostAttach(dolly, 1, 1, false)
equal(ctx.isAttached, true, "attached to detached dolly marks isAttached")
equal(ctx.rootVehicle, nil, "detached dolly does not count as motorized rootVehicle")
equal(ctx.isLowered, true, "chain lowered read when attached to dolly")

-- Direct attachment to a motorized tractor
local hitchTractor = { uniqueId = "trac_hitch", spec_motorized = {} }
hitchImp.attacherVehicle = hitchTractor
hitchImp.rootVehicle = hitchTractor
hitchImp.chainLowered = false
hitchImp:onPostAttach(hitchTractor, 1, 1, false)
equal(ctx.isAttached, true, "direct tractor attach sets isAttached")
equal(ctx.rootVehicle, hitchTractor, "direct tractor attach sets motorized rootVehicle")
equal(ctx.isLowered, false, "getIsImplementChainLowered=false sets isLowered=false")

-- Chained attachment (implement -> intermediate dolly -> tractor)
hitchImp.attacherVehicle = dolly
hitchImp.rootVehicle = hitchTractor
hitchImp.chainLowered = true
hitchImp:onPostAttach(dolly, 1, 1, false)
equal(ctx.isAttached, true, "chained attach sets isAttached")
equal(ctx.rootVehicle, hitchTractor, "chained attach resolves motorized rootVehicle")
equal(ctx.isLowered, true, "chained attach respects getIsImplementChainLowered=true")

-- Work area activation detection (ignoring AUXILIARY and area.isActive)
mainArea.mockActive = true
hitchImp:onPostAttach(dolly, 1, 1, false)
equal(ctx.workAreaActive, true, "getIsWorkAreaActive sets workAreaActive=true")

mainArea.mockActive = false
mainArea.mockProcessing = true
mainArea.lastProcessingTime = 0
hitchImp:onPostAttach(dolly, 1, 1, false)
equal(ctx.workAreaActive, false, "processing requires positive lastProcessingTime")

mainArea.lastProcessingTime = 12
hitchImp:onPostAttach(dolly, 1, 1, false)
equal(ctx.workAreaActive, true, "getIsWorkAreaProcessing with lastProcessingTime>0 sets workAreaActive=true")

-- Detach updates hitchContext immediately
mainArea.mockProcessing = false
hitchImp.attacherVehicle = nil
hitchImp.rootVehicle = nil
hitchImp.chainLowered = false
hitchImp:onPostDetach(dolly, hitchImp)
equal(ctx.isAttached, false, "onPostDetach clears isAttached")
equal(ctx.rootVehicle, nil, "onPostDetach clears rootVehicle")
equal(ctx.isLowered, false, "onPostDetach clears isLowered")
equal(ctx.workAreaActive, false, "onPostDetach clears workAreaActive")

-- Player exclusion keeps hitchContext cleared across onPostAttach and onPostDetach.
equal(hitchImp:setADSImplementPlayerExcluded(true), true, "server can exclude implement")
hitchImp.attacherVehicle = hitchTractor
hitchImp.rootVehicle = hitchTractor
hitchImp.chainLowered = true
mainArea.mockActive = true
hitchImp:onPostAttach(hitchTractor, 1, 1, false)
equal(ctx.isAttached, false, "excluded implement keeps isAttached cleared on attach")
equal(ctx.rootVehicle, nil, "excluded implement keeps rootVehicle cleared on attach")
equal(ctx.isLowered, false, "excluded implement keeps isLowered cleared on attach")
equal(ctx.workAreaActive, false, "excluded implement keeps workAreaActive cleared on attach")
hitchImp:onPostDetach(hitchTractor, hitchImp)
equal(ctx.isAttached, false, "excluded implement keeps isAttached cleared on detach")

-- ==========================================================
-- 5. SAVEGAME & NETWORK SYMMETRY
-- ==========================================================

-- Schema registration guard against non-canonical specialization object.
local registeredSchemaKeys = {}
local mockSchema = {
    register = function(_, valueType, key, description, defaultValue)
        registeredSchemaKeys[key] = { valueType = valueType, defaultValue = defaultValue }
    end
}
Vehicle = { xmlSchemaSavegame = mockSchema }
g_specializationManager.overrideObjects = { AdvancedDamageSystemImplement = {} }
AdvancedDamageSystemImplement.initSpecialization()
equal(next(registeredSchemaKeys), nil, "non-canonical specialization does not register schema")
g_specializationManager.overrideObjects = nil
AdvancedDamageSystemImplement.initSpecialization()
equal(registeredSchemaKeys["vehicles.vehicle(?).ADSImplement#isExcludedByPlayer"].valueType,
    XMLValueType.BOOL, "schema registers isExcludedByPlayer")
equal(registeredSchemaKeys["vehicles.vehicle(?).ADSImplement#isSimulationInactive"].valueType,
    XMLValueType.BOOL, "schema registers isSimulationInactive")
equal(registeredSchemaKeys["vehicles.vehicle(?).ADSImplement#isSimulationInactive"].defaultValue,
    false, "schema defaults isSimulationInactive to false")

-- Legacy savegame without ADSImplement section loads defaults.
local legacyImp = makeImplementVehicle({ uniqueId = "imp_legacy", spec_plow = {} })
legacyImp:onLoad({ xmlFile = createXmlStorage({}), key = "vehicles.vehicle(0)", resetVehicles = false })
legacyImp:onPostLoad({ xmlFile = createXmlStorage({}), key = "vehicles.vehicle(0)", resetVehicles = false })
equal(legacyImp.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, false, "legacy load defaults isExcludedByPlayer")
equal(legacyImp.spec_AdvancedDamageSystemImplement.isSimulationInactive, false, "legacy load defaults isSimulationInactive")
equal(legacyImp.spec_AdvancedDamageSystemImplement.adsUpdateInactiveOnLoad, false, "legacy load defaults inactiveOnLoad")

-- Save + reload round-trip for plain and namespaced specialization keys.
local saveImp = makeImplementVehicle({ uniqueId = "imp_save", spec_plow = {} })
saveImp:onLoad(nil)
saveImp:onPostLoad(nil)
saveImp.spec_AdvancedDamageSystemImplement.adsUpdateSchedule = {
    lastUpdateTime = missionTime,
    lastSampleTime = missionTime,
    slow = true
}
local plainXml = createXmlStorage()
saveImp:saveToXMLFile(plainXml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
equal(plainXml.values["vehicles.vehicle(0).ADSImplement#isExcludedByPlayer"], false,
    "plain key writes ADSImplement#isExcludedByPlayer")
equal(plainXml.values["vehicles.vehicle(0).ADSImplement#isSimulationInactive"], true,
    "plain key writes ADSImplement#isSimulationInactive")

local nsXml = createXmlStorage()
saveImp:saveToXMLFile(nsXml, "vehicles.vehicle(0).FS25_AdvancedDamageSystem.AdvancedDamageSystemImplement")
equal(nsXml.values["vehicles.vehicle(0).ADSImplement#isExcludedByPlayer"], false,
    "namespaced key writes ADSImplement#isExcludedByPlayer")
equal(nsXml.values["vehicles.vehicle(0).ADSImplement#isSimulationInactive"], true,
    "namespaced key writes ADSImplement#isSimulationInactive")

local reloadedImp = makeImplementVehicle({ uniqueId = "imp_reloaded", spec_plow = {} })
local reloadSave = { xmlFile = nsXml, key = "vehicles.vehicle(0)", resetVehicles = false }
reloadedImp:onLoad(reloadSave)
reloadedImp:onPostLoad(reloadSave)
equal(reloadedImp.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, false, "round-trip preserves isExcludedByPlayer=false")
equal(reloadedImp.spec_AdvancedDamageSystemImplement.isSimulationInactive, true, "round-trip preserves isSimulationInactive=true")
equal(reloadedImp.spec_AdvancedDamageSystemImplement.adsUpdateInactiveOnLoad, true, "round-trip sets adsUpdateInactiveOnLoad")

-- Excluded implement persists isExcludedByPlayer=true and forces isSimulationInactive=false.
equal(reloadedImp:setADSImplementPlayerExcluded(true), true, "exclude before save")
local excludedXml = createXmlStorage()
reloadedImp:saveToXMLFile(excludedXml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
equal(excludedXml.values["vehicles.vehicle(0).ADSImplement#isExcludedByPlayer"], true, "save writes excluded=true")
equal(excludedXml.values["vehicles.vehicle(0).ADSImplement#isSimulationInactive"], false, "excluded save writes inactive=false")

-- resetVehicles=true preserves isExcludedByPlayer and resets isSimulationInactive.
local resetXml = createXmlStorage({
    ["vehicles.vehicle(0).ADSImplement#isExcludedByPlayer"] = true,
    ["vehicles.vehicle(0).ADSImplement#isSimulationInactive"] = true
})
local resetImp = makeImplementVehicle({ uniqueId = "imp_reset", spec_plow = {} })
local resetSave = { xmlFile = resetXml, key = "vehicles.vehicle(0)", resetVehicles = true }
resetImp:onLoad(resetSave)
resetImp:onPostLoad(resetSave)
equal(resetImp.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, true, "resetVehicles preserves isExcludedByPlayer")
equal(resetImp.spec_AdvancedDamageSystemImplement.isSimulationInactive, false, "resetVehicles resets isSimulationInactive")
equal(resetImp.spec_AdvancedDamageSystemImplement.adsUpdateInactiveOnLoad, false, "resetVehicles resets adsUpdateInactiveOnLoad")

-- Network stream symmetry (onWriteStream / onReadStream).
local netServer = makeImplementVehicle({ uniqueId = "imp_net_1", isServer = true, spec_plow = {} })
local netClient = makeImplementVehicle({ uniqueId = "imp_net_local", isServer = false, spec_plow = {} })
netServer:onLoad(nil)
netServer:onPostLoad(nil)
netClient:onLoad(nil)
netClient:onPostLoad(nil)

equal(netServer:setADSImplementPlayerExcluded(true), true, "server excludes before stream write")
local joinStream = createStream()
netServer:onWriteStream(joinStream, {})
netClient.spec_AdvancedDamageSystemImplement.hitchContext.isAttached = true
netClient:onReadStream(joinStream, {})
equal(joinStream.index, #joinStream, "onReadStream consumes all bytes written by onWriteStream")
equal(netClient.spec_AdvancedDamageSystemImplement.serverUniqueId, "imp_net_1", "client receives serverUniqueId")
equal(netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, true, "client receives isExcludedByPlayer=true")
equal(netClient.spec_AdvancedDamageSystemImplement.hitchContext.isAttached, false, "client resets hitchContext when excluded")

-- Empty uniqueId + excluded=false stream round-trip.
local netServerEmpty = makeImplementVehicle({ uniqueId = nil, isServer = true, spec_plow = {} })
netServerEmpty:onLoad(nil)
netServerEmpty:onPostLoad(nil)
local emptyJoinStream = createStream()
netServerEmpty:onWriteStream(emptyJoinStream, {})
netClient:onReadStream(emptyJoinStream, {})
equal(emptyJoinStream.index, #emptyJoinStream, "empty-id join stream symmetry")
equal(netClient.spec_AdvancedDamageSystemImplement.serverUniqueId, nil, "empty serverUniqueId decodes to nil")
equal(netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, false, "client receives isExcludedByPlayer=false")

-- Update stream directions & dirty/clean masks.
local clientToServerConn = { getIsServer = function() return true end }
local serverFromClientConn = { getIsServer = function() return false end }
local serverToClientConn = { getIsServer = function() return false end }
local clientFromServerConn = { getIsServer = function() return true end }

local c2sStream = createStream()
netClient:onWriteUpdateStream(c2sStream, clientToServerConn, 0xFFFF)
netServer:onReadUpdateStream(c2sStream, 0, serverFromClientConn)
equal(#c2sStream, 0, "client->server update stream writes nothing")
equal(c2sStream.index, 0, "server<-client update stream reads nothing")

local dirtyFlag = netServer.spec_AdvancedDamageSystemImplement.dirtyFlag
check(dirtyFlag ~= nil and dirtyFlag > 0, "server has dirtyFlag")

-- Clean mask (dirtyFlag not set).
local cleanStream = createStream()
netServer:onWriteUpdateStream(cleanStream, serverToClientConn, 0)
netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false
netClient:onReadUpdateStream(cleanStream, 0, clientFromServerConn)
equal(cleanStream.index, #cleanStream, "clean update stream consumes exact bytes")
equal(#cleanStream, 2, "clean update stream writes the two dirty bits only")
equal(netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, false, "clean update stream preserves client state")

-- Dirty mask (dirtyFlag set inside combined mask).
local dirtyStream = createStream()
netClient.spec_AdvancedDamageSystemImplement.hitchContext.isAttached = true
netServer:onWriteUpdateStream(dirtyStream, serverToClientConn, dirtyFlag + 8)
netClient:onReadUpdateStream(dirtyStream, 0, clientFromServerConn)
equal(dirtyStream.index, #dirtyStream, "dirty update stream consumes exact bytes")
equal(#dirtyStream, 3, "exclusion update stream writes the flag and value plus the audio dirty bit")
equal(netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, true, "dirty update stream syncs excluded=true")
equal(netClient.spec_AdvancedDamageSystemImplement.hitchContext.isAttached, false, "dirty update stream clears hitchContext")

-- setADSImplementPlayerExcluded server authority & dirtyFlag behavior.
equal(netClient:setADSImplementPlayerExcluded(false), false, "non-server cannot change player exclusion")
equal(netClient.dirtyCount, 0, "non-server raises no dirty flags")

local initialDirty = netServer.dirtyCount
equal(netServer:setADSImplementPlayerExcluded(true), false, "no-op exclusion does not raise dirtyFlag")
equal(netServer.dirtyCount, initialDirty, "dirtyCount unchanged on no-op")
netServer.spec_AdvancedDamageSystemImplement.isSimulationInactive = true
netServer.spec_AdvancedDamageSystemImplement.adsUpdateSchedule = { slow = true }
netServer.spec_AdvancedDamageSystemImplement.adsUpdateInactiveOnLoad = true
equal(netServer:setADSImplementPlayerExcluded(false), true, "server toggles exclusion true -> false")
equal(netServer.dirtyCount, initialDirty + 1, "dirtyFlag raised on state change")
equal(netServer.lastRaisedFlag, dirtyFlag, "raised dirtyFlag matches spec.dirtyFlag")
equal(netServer.spec_AdvancedDamageSystemImplement.isSimulationInactive, false, "exclusion change clears isSimulationInactive")
equal(netServer.spec_AdvancedDamageSystemImplement.adsUpdateSchedule, nil, "exclusion change clears adsUpdateSchedule")
equal(netServer.spec_AdvancedDamageSystemImplement.adsUpdateInactiveOnLoad, false, "exclusion change clears adsUpdateInactiveOnLoad")

-- Re-including over update stream clears client native damage and invalidates effects,
-- and onWriteStream never resets ADS_VehiclePerformance sync state.
do
    local savedPerf = ADS_VehiclePerformance
    local syncInitCalls, invalidatedClient = 0, nil
    ADS_VehiclePerformance = {
        serializeImplementState = function() return "" end,
        deserializeImplementState = function() end,
        initializeSyncState = function() syncInitCalls = syncInitCalls + 1 end,
        invalidateResolvedEffects = function(v) invalidatedClient = v end
    }
    local clientDamageCalls = {}
    netClient.damageAmount = 0.35
    netClient.getDamageAmount = function(self) return self.damageAmount end
    netClient.setDamageAmount = function(self, value, noEventSend)
        self.damageAmount = value
        table.insert(clientDamageCalls, { value = value, noEventSend = noEventSend })
    end

    local reenableStream = createStream()
    netServer:onWriteUpdateStream(reenableStream, serverToClientConn, dirtyFlag)
    netClient:onReadUpdateStream(reenableStream, 0, clientFromServerConn)
    equal(netClient.spec_AdvancedDamageSystemImplement.isExcludedByPlayer, false,
        "client receives re-included state over update stream")
    equal(netClient.damageAmount, 0, "re-included client implement clears stale native damage")
    equal(#clientDamageCalls, 1, "client clearNativeDamage called once")
    equal(clientDamageCalls[1].noEventSend, true, "client clears native damage locally with noEventSend=true")
    equal(invalidatedClient, netClient, "re-included client invalidates resolved effects")

    local lateJoinStream = createStream()
    netServer:onWriteStream(lateJoinStream, {})
    equal(syncInitCalls, 0, "onWriteStream does not reset server ADS_VehiclePerformance sync state")
    ADS_VehiclePerformance = savedPerf
end

-- Soil turn and paved drag audio share the replicated operation sound state.
do
    local savedAudio = ADS_Audio
    dofile("scripts/core/ADS_Audio.lua")
    local serverSpec = netServer.spec_AdvancedDamageSystemImplement
    local clientSpec = netClient.spec_AdvancedDamageSystemImplement
    local savedFactors = ADS_Factors
    local intensity = 0.51
    local dragIntensity = 0
    ADS_Factors = {updateImplement = function()
        return {values = {implementTurnInSoil = intensity, implementHardSurfaceDrag = dragIntensity}}
    end}

    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundLevel, 8, "server quantizes the live soil turn factor")
    equal(netServer.lastRaisedFlag, serverSpec.adsDirtyFlag_operationSound, "operation audio uses a separate dirty flag")
    local previouslySent = netServer.dirtyCount
    intensity = 0.52
    netServer:adsImplementUpdate(250, false)
    equal(netServer.dirtyCount, previouslySent, "unchanged creak quantization does not raise dirty")

    local turnJoin = createStream()
    netServer:onWriteStream(turnJoin, {})
    netClient:onReadStream(turnJoin, {})
    equal(clientSpec.operationSoundLevel, 8, "late join receives active creak level")
    equal(clientSpec.operationSoundCue, ADS_Audio.TURN_IN_SOIL_CREAK, "late join receives the creak cue")
    equal(turnJoin.index, #turnJoin, "turn sound join stream is symmetrical")

    intensity = 0.19
    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundLevel, 0, "gentle turn below the sound threshold stays quiet")
    intensity = 0.20
    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundLevel, 3, "creak starts at the configured soil turn threshold")
    intensity = 1
    ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL.SOUND_ENABLED = false
    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundLevel, 0, "disabled creak stays quiet at full factor")
    ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL.SOUND_ENABLED = true
    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundLevel, 15, "full factor uses the maximum sound level")

    -- Switching contact at the same intensity still publishes and stops the previous cue.
    intensity = 0.51
    netServer:adsImplementUpdate(250, false)
    local oldDirtyCount = netServer.dirtyCount
    intensity, dragIntensity = 0, 0.51
    netServer:adsImplementUpdate(250, false)
    equal(serverSpec.operationSoundCue, ADS_Audio.HARD_SURFACE_SCRAPE, "paved contact selects scrape")
    equal(serverSpec.operationSoundLevel, 8, "drag factor sets scrape volume")
    equal(netServer.dirtyCount, oldDirtyCount + 1, "cue change raises dirty with the same quantized level")
    local mockSample = {}
    local stopped = 0
    local savedStop = ADS_Audio.stopContinuousOperationSound
    ADS_Audio.stopContinuousOperationSound = function(spec)
        equal(spec.operationSoundSample, mockSample, "old creak is stopped on the client")
        spec.operationSoundSample = nil
        stopped = stopped + 1
    end
    clientSpec.operationSoundSample = mockSample
    local dragStream = createStream()
    netServer:onWriteUpdateStream(dragStream, serverToClientConn, serverSpec.adsDirtyFlag_operationSound)
    netClient:onReadUpdateStream(dragStream, 0, clientFromServerConn)
    equal(stopped, 1, "cue switch stops the old sample once at the same level")
    equal(clientSpec.operationSoundLevel, 8, "connected client receives active scrape level")
    equal(clientSpec.operationSoundCue, ADS_Audio.HARD_SURFACE_SCRAPE, "connected client receives scrape cue")
    ADS_Audio.stopContinuousOperationSound = savedStop

    local dragJoin = createStream()
    netServer:onWriteStream(dragJoin, {})
    netClient:onReadStream(dragJoin, {})
    equal(clientSpec.operationSoundCue, ADS_Audio.HARD_SURFACE_SCRAPE, "late join receives active scrape")
    equal(dragJoin.index, #dragJoin, "scrape join stream is symmetrical")

    netServer:onPostDetach(nil, nil)
    equal(serverSpec.operationSoundLevel, 0, "detach clears the scrape immediately")
    local stopStream = createStream()
    netServer:onWriteUpdateStream(stopStream, serverToClientConn, serverSpec.adsDirtyFlag_operationSound)
    netClient:onReadUpdateStream(stopStream, 0, clientFromServerConn)
    equal(clientSpec.operationSoundLevel, 0, "connected client receives the stop transition")
    equal(clientSpec.operationSoundCue, nil, "client clears the operation audio cue")
    equal(stopStream.index, #stopStream, "operation sound update stream is symmetrical")
    equal(#stopStream, 3, "audio-only update writes two dirty bits and one five-bit state")
    ADS_Audio = savedAudio
    ADS_Factors = savedFactors
end

-- A dropped exclusion still needs a network wake-up when the distributed
-- fleet loop skips all simulation work for this tool.
do
    local clock = g_time
    g_time = 10000
    local tool = makeImplementVehicle({uniqueId = "retry", isServer = true, spec_plow = {}})
    tool:onLoad(nil)
    tool:onPostLoad(nil)
    ADS_Main.registerTrackedVehicle(tool)
    local conn = {getIsServer = function() return false end}
    tool:onWriteStream(createStream(), conn)
    check(tool:setADSImplementPlayerExcluded(true), "exclude tracked implement")
    tool:onWriteUpdateStream(createStream(), conn, tool.spec_AdvancedDamageSystemImplement.dirtyFlag)
    local before = tool.dirtyCount
    g_time = g_time + 1500
    ADS_Main:update(ADS_Config.MAIN.UPDATE_DELAY)
    equal(tool.dirtyCount, before + 1, "fleet retries lost exclusion even with simulation disabled")
    ADS_Main:update(ADS_Config.MAIN.UPDATE_DELAY)
    equal(tool.dirtyCount, before + 1, "pending retry requested only once")
    ADS_Main.unregisterTrackedVehicle(tool)
    g_time = clock
end

-- ==========================================================
-- 6. FLEET REINITIALIZATION (SUPPORTED IMPLEMENT + ISOLATED EXCLUDED)
-- ==========================================================

ADS_Main:deleteMap()
vehiclesByUniqueId = {}
missionIsServer = true

local isoImplement = makeImplementVehicle({ uniqueId = "imp_iso", spec_plow = {} })
vehiclesByUniqueId["imp_iso"] = isoImplement
isoImplement:onLoad(nil)
isoImplement:onPostLoad(nil)
isoImplement:onLoadEnd(nil)

local excludedImplement = makeImplementVehicle({ uniqueId = "imp_iso_excl", spec_plow = {} })
vehiclesByUniqueId["imp_iso_excl"] = excludedImplement
excludedImplement:onLoad(nil)
excludedImplement:onPostLoad(nil)
excludedImplement:onLoadEnd(nil)
excludedImplement:setADSImplementPlayerExcluded(true)

local isoTractor = {
    uniqueId = "trac_iso",
    isServer = true,
    spec_AdvancedDamageSystem = {}
}
ADS_Main.registerTrackedVehicle(isoTractor)

local reinitCalls = {}
local savedReinitializeVehicle = ADS_UsedVehicles.reinitializeVehicle
ADS_UsedVehicles.reinitializeVehicle = function(vehicle)
    table.insert(reinitCalls, vehicle)
    if vehicle == excludedImplement then
        error("reinitializeVehicle must not be called for excluded implements")
    end
    return true, 0.9, nil, {}
end

local reinitializedCount, busyCount, skippedCount = ADS_UsedVehicles.reinitializeAllVehicles()
ADS_UsedVehicles.reinitializeVehicle = savedReinitializeVehicle

equal(#reinitCalls, 2, "reinitializeAllVehicles invokes reinitializeVehicle for tractor and supported implement")
equal(reinitializedCount, 2, "reinitializedCount counts tractor and supported implement")
equal(busyCount, 0, "busyCount is 0")
equal(skippedCount, 0, "excluded implement does not increment skippedCount")

-- A dedicated autosave may fall in the middle of a short transport.
-- Use the native operating flag even while stationary, but ignore scaled
-- readings on the display and never count the intervening parked period.
do
    local tool = isoImplement
    local spec = tool.spec_AdvancedDamageSystemImplement
    spec.currentState, spec.plannedState = AdvancedDamageSystem.STATUS.READY, AdvancedDamageSystem.STATUS.READY
    local setup = {dedicated = true, vehicles = {[tool] = {seed = 123, damageAmount = 0.1, implementRuntimeMs = 0}}}
    g_currentMission.adsInitialSetup = setup
    local function step(ms, operating)
        tool.getIsOperating = function() return operating end
        g_currentMission.time = g_currentMission.time + ms
        AdvancedDamageSystemImplement.updateScheduledSimulation(tool, ms)
    end
    step(180000, true)
    tool.operatingTime = 180000 * 120
    local xml, key = createXmlStorage(), "vehicles.vehicle(0).ADSImplement"
    tool:saveToXMLFile(xml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    equal(xml.values[key .. "#pendingSetupRuntimeMs"], 180000, "active autosave carries three real minutes")
    setup.vehicles = {}
    g_currentMission.adsSetupWasPending = true
    ADS_UsedVehicles.loadState(tool, xml, key)
    equal(setup.vehicles[tool].implementRuntimeMs, 180000, "reload works without a native meter in XML")
    step(900000, false)
    equal(setup.vehicles[tool].implementRuntimeMs, 180000, "parked time does not consume allowance")
    step(120000, true)
    equal(setup.vehicles[tool].implementRuntimeMs, 300000, "five cumulative minutes inclusive")
    step(1, true)
    equal(setup.vehicles[tool], nil, "one millisecond over five minutes protects implement")

    local oldFinite, oldChange = AdvancedDamageSystem.isFiniteNumber, ADS_SettingsChangeEvent
    AdvancedDamageSystem.isFiniteNumber = function(v) return type(v) == "number" and math.abs(v) < math.huge end
    ADS_SettingsChangeEvent = {commit = function() end}
    local replayed = 0
    ADS_UsedVehicles.reinitializeVehicle = function(v)
        equal(v, tool, "only the pending implement is replayed")
        replayed = replayed + 1
    end
    local function confirm(operating)
        g_currentMission.adsInitialSetup, g_currentMission.adsSetupWasPending = setup, true
        ADS_UsedVehicles.loadState(tool, xml, key)
        step(120000, true)
        if not operating then step(250, false) end
        ADS_UsedVehicles.finishInitialSetup(setup,
            {vehicleLifespan = 220, consumablesWearMultiplier = 0.5},
            {vehicleLifespan = 100, consumablesWearMultiplier = 1})
    end
    confirm(true)
    equal(replayed, 0, "active implement is never rebuilt during use")
    confirm(false)
    equal(replayed, 1, "parked implement is eligible at exactly five minutes")
    ADS_UsedVehicles.reinitializeVehicle = savedReinitializeVehicle
    AdvancedDamageSystem.isFiniteNumber, ADS_SettingsChangeEvent = oldFinite, oldChange
end

-- ==========================================================
-- 7. UNSUPPORTED IMPLEMENT ISOLATION (VANILLA BEHAVIOR)
-- ==========================================================

ADS_Main:deleteMap()
vehiclesByUniqueId = {}

local unsupportedTrailer = makeImplementVehicle({
    uniqueId = "imp_trailer_unsupported",
    spec_trailer = { tipSides = { { animationName = "tip" } } },
    spec_foldable = { hasFoldingParts = true, foldingParts = { { animName = "fold" } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } }, playSound = true } } },
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_wheels = { wheels = { { visualWheels = { {} }, physics = { radius = 0.55 } } } },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_TRAILER } } }
})
unsupportedTrailer.damageAmount = 0.42
unsupportedTrailer.getDamageAmount = function(self) return self.damageAmount end
unsupportedTrailer.setDamageAmount = function(self, value) self.damageAmount = value end

vehiclesByUniqueId["imp_trailer_unsupported"] = unsupportedTrailer
unsupportedTrailer:onLoad(nil)
unsupportedTrailer:onPostLoad(nil)
unsupportedTrailer:onLoadEnd(nil)
unsupportedTrailer:onUpdate(250)

local trailerCaps = unsupportedTrailer.spec_AdvancedDamageSystemImplement.implementCapabilities
equal(trailerCaps.tillageProfile, "none", "unsupported trailer keeps tillageProfile=none")
equal(trailerCaps.hasFoldable, true, "unsupported trailer still detects generic foldable capability")
equal(trailerCaps.hasHydraulicCylinders, true, "unsupported trailer still detects generic hydraulic cylinder capability")
equal(unsupportedTrailer:getIsADSExcluded(), true, "unsupported trailer reports getIsADSExcluded=true")
equal(ADS_Main.vehicles["imp_trailer_unsupported"], nil, "unsupported trailer is never registered in ADS_Main.vehicles")
equal(ADS_Main.numVehicles, 0, "unsupported trailer does not increment ADS_Main.numVehicles")
equal(unsupportedTrailer.damageAmount, 0.42, "unsupported trailer preserves native FS25 damageAmount")
unsupportedTrailer:repairVehicle()
equal(unsupportedTrailer.nativeRepairCalls, 1, "unsupported trailer passes repairVehicle through to vanilla superFunc")

print("ADS_ImplementSpecializationTest: " .. checks .. " checks passed")

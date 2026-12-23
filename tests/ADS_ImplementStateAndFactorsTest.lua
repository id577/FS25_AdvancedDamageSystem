-- Phase 3 ADS_ImplementState snapshot sampling, ADS_Factors implement framework,
-- and getDebugSnapshot / ADS_DebugPanel ctx line integration.
-- Run: python tests/run_tests.py ADS_ImplementStateAndFactorsTest.lua

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(condition, message)
    checks = checks + 1
    assert(condition, tostring(message))
end
local function near(actual, expected, message)
    checks = checks + 1
    assert(math.abs((tonumber(actual) or 0) - expected) < 0.0001,
        tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end

local function entriesById(entries)
    local byId = {}
    for _, entry in ipairs(entries) do
        check(byId[entry.id] == nil, "unique display entry: " .. entry.id)
        byId[entry.id] = entry
    end
    return byId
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

SpecializationUtil = {
    hasSpecialization = function(spec, specializations)
        for _, candidate in ipairs(specializations) do
            if candidate == spec then
                return true
            end
        end
        return false
    end,
    registerEventListener = noop,
    registerFunction = noop,
    registerOverwrittenFunction = noop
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
    SOWINGMACHINE = 4,
    SPRAYER = 5,
    PLOW_SHARE = 6,
    MOWER = 7,
    STONEPICKER = 8,
    WEEDER = 9,
    RIDGEMAKER = 10,
    RIDGEMARKER = 11
}
Trailer = {
    TIPSTATE_CLOSED = 0,
    TIPSTATE_OPENING = 1,
    TIPSTATE_OPEN = 2,
    TIPSTATE_CLOSING = 3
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
WheelContactType = { NONE = 0, GROUND = 1, GROUND_HEIGHT = 2, OBJECT = 3 }
MotorState = { OFF = 0, STARTING = 1, ON = 2, TURNING_OFF = 3 }
StoreSpecies = { VEHICLE = 1 }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
XMLFile = { loadIfExists = function() return nil end }

g_specializationManager = {
    addSpecialization = noop,
    getSpecializationObjectByName = function() return nil end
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
ADS_Workshop = { isInWorkingHours = function() return true end }
ADS_WorkshopChangeStatusEvent = { send = noop }
ADS_UsedFluids = { reset = noop }
ADS_ServicePointHud = { delete = noop }
ADS_FieldDrain = { reset = noop }
ADS_FieldFilters = { reset = noop }
ADS_SettingsPage = { reset = noop }
ADS_Hydraulic = {
    getState = noop,
    getHydraulicAnimations = function(vehicle)
        return vehicle ~= nil and vehicle.mockHydraulicAnims or nil
    end
}

local sleepingNodes = {}
getIsSleeping = function(node)
    return sleepingNodes[node] == true
end

local nodeTranslations = {}
getWorldTranslation = function(node)
    local pos = nodeTranslations[node]
    if pos ~= nil then
        return pos[1], pos[2], pos[3]
    end
    return 0, 0, 0
end

local nodeDirections = {}
local localToWorldCalls = {}
localToWorld = function(node, dx, dy, dz)
    table.insert(localToWorldCalls, { node = node, dx = dx, dy = dy, dz = dz })
    local pos = nodeTranslations[node] or { 0, 0, 0 }
    local dir = nodeDirections[node] or { 0, 0, 1 }
    -- Simple forward projection along local Z for unit tests.
    local len = math.sqrt(dir[1] * dir[1] + dir[2] * dir[2] + dir[3] * dir[3])
    if len < 0.0001 then
        len = 1
    end
    local ux, uy, uz = dir[1] / len, dir[2] / len, dir[3] / len
    return pos[1] + ux * dz, pos[2] + uy * dz + dy, pos[3] + uz * dz
end

localDirectionToWorld = function(node, dx, dy, dz)
    local dir = nodeDirections[node] or { 0, 0, 1 }
    if dz ~= nil and dz < 0 then
        return -dir[1], -dir[2], -dir[3]
    end
    return dir[1], dir[2], dir[3]
end

worldToLocal = function(node, wx, wy, wz)
    local pos = nodeTranslations[node] or { 0, 0, 0 }
    local dir = nodeDirections[node] or { 0, 0, 1 }
    local len = math.sqrt(dir[1] * dir[1] + dir[3] * dir[3])
    if len < 0.0001 then
        len = 1
    end
    local ux, uz = dir[1] / len, dir[3] / len
    local rx, ry, rz = wx - pos[1], wy - pos[2], wz - pos[3]
    local lx = rx * uz - rz * ux
    local lz = rx * ux + rz * uz
    return lx, ry, lz
end

local function coordKey(x, z)
    return string.format("%.3f:%.3f", tonumber(x) or 0, tonumber(z) or 0)
end

local fieldDataByCoord = {}
FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function(x, _, z)
        local entry = fieldDataByCoord[coordKey(x, z)]
        if entry ~= nil then
            return entry.isOnField == true, entry.groundLayer or 0, entry.groundType or 0
        end
        return false, 0, 0
    end
}

FieldDensityMap = {
    GROUND_TYPE = 1
}

local densityValueLookup = {}
FieldGroundType = {
    NONE = 0,
    STUBBLE_TILLAGE = 1,
    CULTIVATED = 2,
    PLOWED = 3,
    SEEDBED = 4,
    getTypeByValue = function(value)
        if densityValueLookup[value] ~= nil then
            return densityValueLookup[value]
        end
        return value
    end
}

local densityMapValues = {}
getDensityAtWorldPos = function(mapId, x, _, z)
    local mapTable = densityMapValues[mapId]
    if mapTable == nil then
        return 0
    end
    return mapTable[coordKey(x, z)] or 0
end

local missionTime = 10000
local vehiclesByUniqueId = {}
local mockWetness = 0
local mockTemperature = 15
local mockTerrainDepth = nil
g_terrainNode = 1
getTerrainAttributesAtWorldPos = function(_, _, _, _, _, _, _, _, _)
    if mockTerrainDepth ~= nil then
        return 0, 0, 0, mockTerrainDepth
    end
    return 0, 0, 0, 0.5
end
local mockStonesEnabled = false
local mockMapHasStones = false
local mockGroundFirstCh = 0
local mockGroundNumCh = 4
local mockStoneFirstCh = 0
local mockStoneNumCh = 3
local mockStoneMinVal = 2
local mockStoneMaxVal = 4
local mockStoneMaskVal = 1

g_currentMission = {
    time = missionTime,
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    vehicleSystem = {
        getVehicleByUniqueId = function(_, uniqueId)
            return vehiclesByUniqueId[uniqueId]
        end
    },
    missionInfo = {
        stonesEnabled = false
    },
    fieldGroundSystem = {
        getDensityMapData = function(_, mapType)
            if mapType == FieldDensityMap.GROUND_TYPE then
                return 101, mockGroundFirstCh, mockGroundNumCh
            end
            return nil, 0, 0
        end
    },
    stoneSystem = {
        getMapHasStones = function() return mockMapHasStones end,
        getDensityMapData = function() return 202, mockStoneFirstCh, mockStoneNumCh end,
        getMinMaxValues = function() return mockStoneMinVal, mockStoneMaxVal end,
        getMaskValue = function() return mockStoneMaskVal end
    },
    environment = {
        daysPerPeriod = 1,
        currentDayInPeriod = 1,
        currentYear = 1,
        currentPeriod = 1,
        dayTime = 43200000,
        weather = {
            getCurrentWeatherType = function() return WeatherType.SUN end,
            getGroundWetness = function() return mockWetness end,
            getCurrentTemperature = function() return mockTemperature end
        }
    }
}

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"

source = function(path)
    if path == "scripts/ADS_Config.lua"
        or path == "scripts/ADS_Utils.lua"
        or path == "scripts/core/ADS_ImplementState.lua"
        or path == "scripts/core/ADS_Factors.lua" then
        return dofile(path)
    end
end

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")

AdvancedDamageSystem = AdvancedDamageSystem or {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    PART_TYPES = { OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM" },
    WORKSHOP = { DEALER = "dealer" }
}
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/ADS_Main.lua")
dofile("gui/hud/ADS_DebugPanel.lua")

local function setTime(t)
    missionTime = t
    g_currentMission.time = t
end

local function setStoneSettings(enabled, mapHasStones)
    mockStonesEnabled = enabled == true
    mockMapHasStones = mapHasStones == true
    g_currentMission.missionInfo.stonesEnabled = mockStonesEnabled
end

local function makeImplementVehicle(opts)
    opts = opts or {}
    local nextFlag = 1
    local vehicle = {
        uniqueId = opts.uniqueId or "imp_1",
        name = opts.name or "Test Implement",
        rootNode = opts.rootNode,
        components = opts.components,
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
        speedTrue = opts.speedTrue or 0,
        speedLimit = opts.speedLimit,
        rawSpeedLimitValue = opts.rawSpeedLimitValue,
        useGetRawSpeedLimit = opts.useGetRawSpeedLimit == true,
        powerMultiplierValue = opts.powerMultiplierValue,
        doConsumePtoPower = opts.doConsumePtoPower,
        turnedOn = opts.turnedOn == true,
        onFieldFallback = opts.onFieldFallback == true,
        playingAnimations = opts.playingAnimations or {},
        mockHydraulicAnims = opts.mockHydraulicAnims,
        dirtyCount = 0,
        spec_workArea = opts.spec_workArea,
        spec_foldable = opts.spec_foldable,
        spec_wheels = opts.spec_wheels,
        spec_powerTakeOffs = opts.spec_powerTakeOffs,
        spec_powerConsumer = opts.spec_powerConsumer,
        spec_connectionHoses = opts.spec_connectionHoses,
        spec_cylindered = opts.spec_cylindered,
        spec_plow = opts.spec_plow,
        spec_cultivator = opts.spec_cultivator,
        spec_roller = opts.spec_roller,
        spec_trailer = opts.spec_trailer,
        spec_attachable = opts.spec_attachable,
        spec_mower = opts.spec_mower,
        spec_stonePicker = opts.spec_stonePicker,
        spec_sowingMachine = opts.spec_sowingMachine,
        spec_weeder = opts.spec_weeder,
        spec_ridgeFormer = opts.spec_ridgeFormer
    }

    function vehicle:getNextDirtyFlag()
        local flag = nextFlag
        nextFlag = nextFlag * 2
        return flag
    end
    function vehicle:raiseDirtyFlags()
        self.dirtyCount = self.dirtyCount + 1
    end
    function vehicle:getOwnerFarmId()
        return self.ownerFarmId
    end
    function vehicle:getIsInShowroom()
        return self.inShowroom
    end
    function vehicle:getFullName()
        return self.name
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
    function vehicle:getLastSpeed(onlyIfMoved)
        return self.speedTrue
    end
    function vehicle:getIsOnField()
        return self.onFieldFallback == true
    end
    function vehicle:getIsWorkAreaActive(area)
        return area.mockActive == true
    end
    function vehicle:getIsWorkAreaProcessing(area)
        return area.mockProcessing == true
    end
    function vehicle:getIsAnimationPlaying(animName)
        return self.playingAnimations[animName] == true
    end
    if opts.useGetRawSpeedLimit == true then
        function vehicle:getRawSpeedLimit()
            return self.rawSpeedLimitValue
        end
    end
    if opts.hasGetPowerMultiplier ~= false then
        function vehicle:getPowerMultiplier()
            return self.powerMultiplierValue
        end
    end
    if opts.hasGetDoConsumePtoPower == true then
        function vehicle:getDoConsumePtoPower()
            return self.doConsumePtoPower
        end
    end
    if opts.hasGetIsTurnedOn ~= false then
        function vehicle:getIsTurnedOn()
            return self.turnedOn == true
        end
    end

    vehicle.onLoad = AdvancedDamageSystemImplement.onLoad
    vehicle.onPostLoad = AdvancedDamageSystemImplement.onPostLoad
    vehicle.onLoadEnd = AdvancedDamageSystemImplement.onLoadEnd
    vehicle.onDelete = AdvancedDamageSystemImplement.onDelete
    vehicle.onUpdate = AdvancedDamageSystemImplement.onUpdate
    vehicle.onPostAttach = AdvancedDamageSystemImplement.onPostAttach
    vehicle.onPostDetach = AdvancedDamageSystemImplement.onPostDetach
    vehicle.setADSImplementPlayerExcluded = AdvancedDamageSystemImplement.setADSImplementPlayerExcluded
    vehicle.getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded
    vehicle.adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate

    return vehicle
end

local function spawnAndRegister(vehicle)
    vehiclesByUniqueId[vehicle.uniqueId] = vehicle
    vehicle:onLoad(nil)
    vehicle:onPostLoad(nil)
    vehicle:onLoadEnd(nil)
    return vehicle
end

local function tickImplementDirect(vehicle, dtMs)
    if dtMs ~= nil and dtMs > 0 then
        setTime(missionTime + dtMs)
    end
    AdvancedDamageSystemImplement.updateScheduledSimulation(vehicle, dtMs or ADS_Config.MAIN.UPDATE_DELAY)
end

local function resetWorld(startTime)
    ADS_Main:deleteMap()
    vehiclesByUniqueId = {}
    sleepingNodes = {}
    nodeTranslations = {}
    nodeDirections = {}
    localToWorldCalls = {}
    fieldDataByCoord = {}
    densityValueLookup = {}
    densityMapValues = {}
    mockWetness = 0
    mockTemperature = 15
    mockTerrainDepth = nil
    mockGroundFirstCh = 0
    mockGroundNumCh = 4
    mockStoneFirstCh = 0
    mockStoneNumCh = 3
    mockStoneMinVal = 2
    mockStoneMaxVal = 4
    mockStoneMaskVal = 1
    setStoneSettings(false, false)
    setTime(startTime or 10000)
end

-- ==========================================================
-- 1. ADS_IMPLEMENTSTATE SNAPSHOT SAMPLING
-- ==========================================================

resetWorld(10000)
local tractor = { uniqueId = "trac_1", spec_motorized = {} }

-- 1a. Speed limit & speedRatio: getRawSpeedLimit(), vehicle.speedLimit fallback, invalid/<=0 safety.
local speedImpl = makeImplementVehicle({
    uniqueId = "speed_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    useGetRawSpeedLimit = true,
    rawSpeedLimitValue = 12.0,
    speedTrue = 9.0
})
spawnAndRegister(speedImpl)
local speedState = AdvancedDamageSystemImplement.getOperatingState(speedImpl)
equal(speedState.rawSpeedLimitKmh, 12.0, "getRawSpeedLimit() populates rawSpeedLimitKmh")
near(speedState.speedRatio, 0.75, "speedRatio = speedKmh / rawSpeedLimitKmh")

speedImpl.rawSpeedLimitValue = 0
tickImplementDirect(speedImpl, 250)
equal(speedState.rawSpeedLimitKmh, 0, "getRawSpeedLimit() == 0 resets rawSpeedLimitKmh to 0")
equal(speedState.speedRatio, 0, "speedRatio is 0 when limit == 0")

speedImpl.rawSpeedLimitValue = -8
tickImplementDirect(speedImpl, 250)
equal(speedState.rawSpeedLimitKmh, 0, "negative getRawSpeedLimit() clamps safely to 0")
equal(speedState.speedRatio, 0, "speedRatio is 0 when limit < 0")

speedImpl.rawSpeedLimitValue = 0 / 0
tickImplementDirect(speedImpl, 250)
equal(speedState.rawSpeedLimitKmh, 0, "NaN getRawSpeedLimit() resets safely to 0")
equal(speedState.speedRatio, 0, "speedRatio is 0 when limit is NaN")

speedImpl.rawSpeedLimitValue = math.huge
tickImplementDirect(speedImpl, 250)
equal(speedState.rawSpeedLimitKmh, 0, "huge getRawSpeedLimit() resets safely to 0")
equal(speedState.speedRatio, 0, "speedRatio is 0 when limit is huge")

speedImpl.rawSpeedLimitValue = 0.05
tickImplementDirect(speedImpl, 250)
near(speedState.rawSpeedLimitKmh, 0.05, "tiny positive limit <= 0.1 keeps rawSpeedLimitKmh")
equal(speedState.speedRatio, 0, "speedRatio stays 0 when rawSpeedLimitKmh <= 0.1")

local fallbackSpeedImpl = makeImplementVehicle({
    uniqueId = "speed_fallback_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    useGetRawSpeedLimit = false,
    speedLimit = 15.0,
    speedTrue = 7.5
})
spawnAndRegister(fallbackSpeedImpl)
local fallbackState = AdvancedDamageSystemImplement.getOperatingState(fallbackSpeedImpl)
equal(fallbackState.rawSpeedLimitKmh, 15.0, "vehicle.speedLimit fallback populates rawSpeedLimitKmh")
near(fallbackState.speedRatio, 0.5, "vehicle.speedLimit fallback computes speedRatio")

fallbackSpeedImpl.speedLimit = nil
tickImplementDirect(fallbackSpeedImpl, 250)
equal(fallbackState.rawSpeedLimitKmh, 0, "nil speedLimit fallback resets rawSpeedLimitKmh to 0")
equal(fallbackState.speedRatio, 0, "nil speedLimit fallback resets speedRatio to 0")

-- 1b. Tillage depth mode: plow, subsoiler, deep, shallow, none, and PlowPacker precedence.
local depthCases = {
    { label = "plow", opts = { spec_plow = {} }, expected = "plow" },
    { label = "subsoiler", opts = { spec_cultivator = { isSubsoiler = true, useDeepMode = false } }, expected = "subsoiler" },
    { label = "deep explicit", opts = { spec_cultivator = { useDeepMode = true } }, expected = "deep" },
    { label = "deep default", opts = { spec_cultivator = {} }, expected = "deep" },
    { label = "shallow", opts = { spec_cultivator = { useDeepMode = false } }, expected = "shallow" },
    { label = "none", opts = {}, expected = "none" },
    {
        label = "PlowPacker (spec_plow + spec_cultivator)",
        opts = { spec_plow = {}, spec_cultivator = { isSubsoiler = true, useDeepMode = false } },
        expected = "plow"
    }
}
for i, case in ipairs(depthCases) do
    case.opts.uniqueId = "depth_impl_" .. i
    local v = makeImplementVehicle(case.opts)
    spawnAndRegister(v)
    equal(AdvancedDamageSystemImplement.getOperatingState(v).tillageDepthMode, case.expected,
        "tillageDepthMode " .. case.label)
end

-- 1c. Own draft demand: maxForce, powerMultiplier (clamped [0, 1] and 0 when detached), effectiveDraftForce.
local draftImpl = makeImplementVehicle({
    uniqueId = "draft_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_powerConsumer = { maxForce = 45.0 },
    powerMultiplierValue = 0.6
})
spawnAndRegister(draftImpl)
local draftState = AdvancedDamageSystemImplement.getOperatingState(draftImpl)
near(draftState.maxForce, 45.0, "maxForce read from spec_powerConsumer")
near(draftState.powerMultiplier, 0.6, "powerMultiplier read when attached")
near(draftState.effectiveDraftForce, 27.0, "effectiveDraftForce = maxForce * powerMultiplier")

draftImpl.powerMultiplierValue = 1.8
tickImplementDirect(draftImpl, 250)
near(draftState.powerMultiplier, 1.0, "powerMultiplier clamped above to 1.0")
near(draftState.effectiveDraftForce, 45.0, "effectiveDraftForce uses clamped 1.0")

draftImpl.powerMultiplierValue = -0.35
tickImplementDirect(draftImpl, 250)
near(draftState.powerMultiplier, 0.0, "powerMultiplier clamped below to 0.0")
near(draftState.effectiveDraftForce, 0.0, "effectiveDraftForce uses clamped 0.0")

draftImpl.powerMultiplierValue = 0.85
draftImpl.attacherVehicle = nil
draftImpl.rootVehicle = nil
draftImpl:onPostDetach(tractor, draftImpl)
tickImplementDirect(draftImpl, 250)
near(draftState.maxForce, 45.0, "detached implement retains static maxForce capability")
equal(draftState.powerMultiplier, 0, "detached implement zeroes powerMultiplier")
equal(draftState.effectiveDraftForce, 0, "detached implement zeroes effectiveDraftForce")

draftImpl.attacherVehicle = tractor
draftImpl.rootVehicle = tractor
draftImpl.spec_powerConsumer.maxForce = -12.0
tickImplementDirect(draftImpl, 250)
equal(draftState.maxForce, 0, "negative maxForce clamped to 0")
equal(draftState.effectiveDraftForce, 0, "effectiveDraftForce is 0 when maxForce clamped to 0")

-- 1d. Pre-tillage groundType & groundTypeName:
--     1.0 m ahead probe, wx/wy/wz fallback at field edge, fieldGroundSystem fallback, reverse lookup.
resetWorld(20000)
local groundRefNode = {}
local cultDirNode = {}
nodeTranslations[groundRefNode] = { 10, 0, 20 }
nodeTranslations[cultDirNode] = { 10, 0, 20 }
nodeDirections[cultDirNode] = { 0, 0, 1 } -- ahead (0, 0, 1.0) -> (10, 0, 21)

local soilArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = groundRefNode },
    mockActive = true,
    lastProcessingTime = 0
}
local soilImpl = makeImplementVehicle({
    uniqueId = "soil_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 10.0,
    spec_workArea = { workAreas = { soilArea } },
    spec_cultivator = { directionNode = cultDirNode, useDeepMode = true }
})
spawnAndRegister(soilImpl)
local soilState = AdvancedDamageSystemImplement.getOperatingState(soilImpl)

-- Ahead has STUBBLE_TILLAGE while current refNode has PLOWED -> ahead wins (pre-tillage).
fieldDataByCoord[coordKey(10, 21)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = true, groundType = FieldGroundType.PLOWED }
soilArea.lastProcessingTime = missionTime + 250
localToWorldCalls = {}
tickImplementDirect(soilImpl, 250)
equal(soilState.operatingMode, "WORK_CONTACT", "soil test implement enters WORK_CONTACT")
check(#localToWorldCalls >= 1, "localToWorld called during WORK_CONTACT")
equal(localToWorldCalls[1].node, cultDirNode, "localToWorld probes spec_cultivator.directionNode")
equal(localToWorldCalls[1].dx, 0, "localToWorld probe dx == 0")
equal(localToWorldCalls[1].dy, 0, "localToWorld probe dy == 0")
equal(localToWorldCalls[1].dz, 1.0, "localToWorld probe dz == 1.0 m ahead")
equal(soilState.groundType, FieldGroundType.STUBBLE_TILLAGE, "ahead 1.0m groundType sampled first")
equal(soilState.groundTypeName, "STUBBLE_TILLAGE", "reverse lookup maps STUBBLE_TILLAGE")

-- Edge of field: ahead returns 0 while current wx, wy, wz has PLOWED -> falls back to wx, wy, wz.
fieldDataByCoord[coordKey(10, 21)] = { isOnField = false, groundType = 0 }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = true, groundType = FieldGroundType.PLOWED }
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.groundType, FieldGroundType.PLOWED, "edge of field falls back to wx, wy, wz groundType")
equal(soilState.groundTypeName, "PLOWED", "reverse lookup maps PLOWED")

-- FSDensityMapUtil returns 0 -> fallback to fieldGroundSystem + getDensityAtWorldPos + FieldGroundType.getTypeByValue.
fieldDataByCoord[coordKey(10, 21)] = { isOnField = false, groundType = 0 }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = false, groundType = 0 }
mockGroundFirstCh = 2
mockGroundNumCh = 4
-- Raw channel value = 7 shifted by 2 -> 7 * 4 = 28, plus unrelated high bits (16 * 64 = 1024) -> 1052.
densityMapValues[101] = {
    [coordKey(10, 21)] = 1052
}
densityValueLookup[7] = FieldGroundType.SEEDBED
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.groundType, FieldGroundType.SEEDBED,
    "fieldGroundSystem + getDensityAtWorldPos + FieldGroundType.getTypeByValue fallback resolves groundType")
equal(soilState.groundTypeName, "SEEDBED", "reverse lookup maps SEEDBED from fallback")

-- Both FSDensityMapUtil and fieldGroundSystem return 0 -> groundType=0, groundTypeName="NONE".
densityMapValues[101] = {}
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.groundType, 0, "zero density maps to groundType == 0")
equal(soilState.groundTypeName, "NONE", "groundType == 0 maps to NONE")

-- 1e. groundWetness clamping [0, 1].
fieldDataByCoord[coordKey(10, 21)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
mockWetness = 0.42
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
near(soilState.groundWetness, 0.42, "groundWetness reads weather:getGroundWetness()")

mockWetness = 1.65
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
near(soilState.groundWetness, 1.0, "groundWetness clamped to 1.0")

mockWetness = -0.3
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
near(soilState.groundWetness, 0.0, "groundWetness clamped to 0.0")

-- 1f. stoneLevel, stoneMask, stonesEnabled (pure Lua 5.1 channel extraction, non-zero firstCh).
-- Case 1: missionInfo.stonesEnabled ~= true -> stonesEnabled=false, stoneLevel=0, stoneMask=false.
setStoneSettings(false, true)
mockStoneFirstCh = 0
mockStoneNumCh = 3
densityMapValues[202] = { [coordKey(10, 21)] = 3 }
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.stonesEnabled, false, "stonesEnabled=false when missionInfo.stonesEnabled=false")
equal(soilState.stoneLevel, 0, "stoneLevel=0 when missionInfo.stonesEnabled=false")
equal(soilState.stoneMask, false, "stoneMask=false when missionInfo.stonesEnabled=false")

-- Case 2: getMapHasStones() == false -> stonesEnabled=false, stoneLevel=0, stoneMask=false.
setStoneSettings(true, false)
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.stonesEnabled, false, "stonesEnabled=false when getMapHasStones()=false")
equal(soilState.stoneLevel, 0, "stoneLevel=0 when getMapHasStones()=false")
equal(soilState.stoneMask, false, "stoneMask=false when getMapHasStones()=false")

-- Case 3: stones enabled with firstCh = 0 (fallback 1.0 m ahead at (10, 0, 21)).
setStoneSettings(true, true)
local stoneCases = {
    { raw = 0, expectedLevel = 0, expectedMask = false, label = "raw=0" },
    { raw = 1, expectedLevel = 0, expectedMask = true, label = "raw=maskVal(1)" },
    { raw = 2, expectedLevel = 1, expectedMask = true, label = "raw=2 -> level 1" },
    { raw = 3, expectedLevel = 2, expectedMask = true, label = "raw=3 -> level 2" },
    { raw = 4, expectedLevel = 3, expectedMask = true, label = "raw=4 -> level 3" },
    { raw = 5, expectedLevel = 0, expectedMask = false, label = "raw=pickedVal(5)" }
}
for _, sc in ipairs(stoneCases) do
    densityMapValues[202] = { [coordKey(10, 21)] = sc.raw }
    soilArea.lastProcessingTime = missionTime + 250
    tickImplementDirect(soilImpl, 250)
    equal(soilState.stonesEnabled, true, "stonesEnabled=true for " .. sc.label)
    equal(soilState.stoneLevel, sc.expectedLevel, "stoneLevel for " .. sc.label)
    equal(soilState.stoneMask, sc.expectedMask, "stoneMask for " .. sc.label)
end

-- Stones behind at (10, 0, 20) and (10, 0, 19) must NOT leak into fallback forward sample at (10, 0, 21).
densityMapValues[202] = {
    [coordKey(10, 20)] = 4,
    [coordKey(10, 19)] = 4
}
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.stoneLevel, 0, "stones behind at (10, 20)/(10, 19) do not leak into fallback forward sample")
equal(soilState.stoneMask, false, "stoneMask remains false when only behind positions have stones")

-- Case 4: non-zero firstCh bit shift (firstCh = 4, numCh = 3).
-- Pack lower bits (5) + raw (3) << 4 + upper bit (2 << 7 = 256) = 5 + 48 + 256 = 309.
mockStoneFirstCh = 4
mockStoneNumCh = 3
densityMapValues[202] = { [coordKey(10, 21)] = 309 }
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.stoneLevel, 2, "non-zero firstCh extracts raw=3 -> stoneLevel=2")
equal(soilState.stoneMask, true, "non-zero firstCh extracts raw=3 -> stoneMask=true")

-- Also test raw=maskVal(1) with firstCh=4: 1 * 16 + 11 = 27.
densityMapValues[202] = { [coordKey(10, 21)] = 27 }
soilArea.lastProcessingTime = missionTime + 250
tickImplementDirect(soilImpl, 250)
equal(soilState.stoneLevel, 0, "non-zero firstCh extracts maskVal=1 -> stoneLevel=0")
equal(soilState.stoneMask, true, "non-zero firstCh extracts maskVal=1 -> stoneMask=true")

-- 1f-2. Explicit 3-point workArea leading-edge stone sampling.
mockStoneFirstCh = 0
mockStoneNumCh = 3
local leadRefNode = {}
local leadDirNode = {}
local leadStartNode = {}
local leadWidthNode = {}
local leadHeightNode = {}
nodeTranslations[leadRefNode] = { 0, 0, 9 }
nodeTranslations[leadDirNode] = { 0, 0, 9 }
nodeDirections[leadDirNode] = { 0, 0, 1 } -- facing +Z: fx=0, fz=1
nodeTranslations[leadStartNode] = { -2, 0, 10 }
nodeTranslations[leadWidthNode] = { 2, 0, 10 }
nodeTranslations[leadHeightNode] = { -2, 0, 8 }
fieldDataByCoord[coordKey(0, 9)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(0, 10)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }

local leadArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = leadRefNode },
    start = leadStartNode,
    width = leadWidthNode,
    height = leadHeightNode,
    mockActive = true,
    lastProcessingTime = 0
}
local leadImpl = makeImplementVehicle({
    uniqueId = "lead_edge_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 15.0,
    spec_workArea = { workAreas = { leadArea } },
    spec_cultivator = { directionNode = leadDirNode, useDeepMode = true }
})
spawnAndRegister(leadImpl)
local leadState = AdvancedDamageSystemImplement.getOperatingState(leadImpl)

-- Stones inside/behind workArea (x in [-2..2], z in [8..10]) have raw=4, while 0.5m ahead (z=10.5) has maskVal=1.
densityMapValues[202] = {
    [coordKey(-2, 8)] = 4, [coordKey(0, 8)] = 4, [coordKey(2, 8)] = 4,
    [coordKey(-2, 9)] = 4, [coordKey(0, 9)] = 4, [coordKey(2, 9)] = 4,
    [coordKey(-2, 10)] = 4, [coordKey(0, 10)] = 4, [coordKey(2, 10)] = 4,
    [coordKey(-2, 10.5)] = 1, [coordKey(0, 10.5)] = 1, [coordKey(2, 10.5)] = 1
}
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.operatingMode, "WORK_CONTACT", "leadImpl enters WORK_CONTACT")
equal(leadState.stoneLevel, 0, "workArea leading-edge ignores excavated stones inside/behind [8..10] when z=10.5 has maskVal=1")
equal(leadState.stoneMask, true, "workArea leading-edge detects stoneMask=true at z=10.5")
equal(ADS_Factors.get(leadImpl, "implementStoneImpact"), 0, "implementStoneImpact is 0 when stoneLevel == 0")

-- Single surface stone at left (-2, 10.5) only.
densityMapValues[202] = { [coordKey(-2, 10.5)] = 3 }
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 2, "3-point leading-edge detects surface stone at left (-2, 10.5)")
equal(leadState.stoneMask, true, "3-point leading-edge sets stoneMask=true for left stone")

-- Single surface stone at right (2, 10.5) only.
densityMapValues[202] = { [coordKey(2, 10.5)] = 4 }
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 3, "3-point leading-edge detects surface stone at right (2, 10.5)")

-- Single surface stone at center (0, 10.5) only.
densityMapValues[202] = { [coordKey(0, 10.5)] = 3 }
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 2, "3-point leading-edge detects surface stone at center (0, 10.5)")

-- Mixed stone levels across the 3 leading-edge points -> takes max.
densityMapValues[202] = {
    [coordKey(-2, 10.5)] = 2,
    [coordKey(0, 10.5)] = 4,
    [coordKey(2, 10.5)] = 3
}
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 3, "3-point leading-edge takes max across (-2, 10.5), (0, 10.5), (2, 10.5)")

-- Reversed height node orientation: height in front of start (z=12) picks height leading edge (z=12.5).
nodeTranslations[leadHeightNode] = { -2, 0, 12 }
densityMapValues[202] = {
    [coordKey(-2, 10.5)] = 4,
    [coordKey(0, 10.5)] = 4,
    [coordKey(2, 10.5)] = 4
}
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 0, "reversed height node ignores stones behind at z=10.5")
equal(leadState.stoneMask, false, "reversed height node sets stoneMask=false when z=12.5 is clear")

densityMapValues[202] = {
    [coordKey(2, 12.5)] = 3
}
leadArea.lastProcessingTime = missionTime + 250
tickImplementDirect(leadImpl, 250)
equal(leadState.stoneLevel, 2, "reversed height node samples 0.5m ahead of height edge at z=12.5")
equal(leadState.stoneMask, true, "reversed height node sets stoneMask=true at z=12.5")

-- 1g. yawRateDegPerSec: entry init without spike, <=2.0s rate, pi/-pi wraparound, reset on leave.
resetWorld(30000)
local yawNode = {}
nodeTranslations[yawNode] = { 10, 0, 20 }
nodeDirections[yawNode] = { 0, 0, 1 } -- 0 deg
fieldDataByCoord[coordKey(10, 21)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }

local yawArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = yawNode },
    mockActive = true,
    lastProcessingTime = 0
}
local yawImpl = makeImplementVehicle({
    uniqueId = "yaw_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 10.0,
    spec_workArea = { workAreas = { yawArea } },
    spec_cultivator = { directionNode = yawNode }
})
spawnAndRegister(yawImpl)
local yawSpec = yawImpl.spec_AdvancedDamageSystemImplement
local yawState = yawSpec.operatingState

-- Entry tick into WORK_CONTACT initializes lastHeadingYaw without spiking.
yawArea.lastProcessingTime = missionTime + 250
tickImplementDirect(yawImpl, 250)
equal(yawState.operatingMode, "WORK_CONTACT", "yawImpl enters WORK_CONTACT")
equal(yawState.yawRateDegPerSec, 0, "entry tick initializes yawRateDegPerSec == 0 without spike")
check(yawSpec.lastHeadingYaw ~= nil, "entry tick records lastHeadingYaw")
equal(yawSpec.lastHeadingSampleTime, missionTime, "entry tick records lastHeadingSampleTime")

-- Rotate +15 deg over 500 ms -> 30 deg/s.
local rad15 = math.rad(15)
nodeDirections[yawNode] = { math.sin(rad15), 0, math.cos(rad15) }
yawArea.lastProcessingTime = missionTime + 500
tickImplementDirect(yawImpl, 500)
near(yawState.yawRateDegPerSec, 30.0, "15 deg over 0.5 s yields 30 deg/s")

-- Wraparound across pi / -pi: jump to +175 deg, then rotate +10 deg across pi to -175 deg over 500 ms -> 20 deg/s.
local rad175 = math.rad(175)
nodeDirections[yawNode] = { math.sin(rad175), 0, math.cos(rad175) }
yawArea.lastProcessingTime = missionTime + 250
tickImplementDirect(yawImpl, 250)

local radNeg175 = math.rad(-175)
nodeDirections[yawNode] = { math.sin(radNeg175), 0, math.cos(radNeg175) }
yawArea.lastProcessingTime = missionTime + 500
tickImplementDirect(yawImpl, 500)
near(yawState.yawRateDegPerSec, 20.0, "pi/-pi wraparound (+175 deg to -175 deg in 0.5 s) yields 20 deg/s")

-- Leaving WORK_CONTACT clears lastHeadingYaw / lastHeadingSampleTime and zeroes yawRateDegPerSec + soil/wet/stone.
yawImpl.chainLowered = false
yawImpl.lowered = false
yawArea.mockActive = false
yawArea.lastProcessingTime = 0
setStoneSettings(true, true)
mockWetness = 0.75
densityMapValues[202] = { [coordKey(10, 21)] = 4 }
tickImplementDirect(yawImpl, 250)
equal(yawState.operatingMode, "TRANSPORT", "lifted moving implement leaves WORK_CONTACT to TRANSPORT")
equal(yawSpec.lastHeadingYaw, nil, "leaving WORK_CONTACT clears lastHeadingYaw")
equal(yawSpec.lastHeadingSampleTime, nil, "leaving WORK_CONTACT clears lastHeadingSampleTime")
equal(yawState.yawRateDegPerSec, 0, "leaving WORK_CONTACT resets yawRateDegPerSec to 0")
equal(yawState.groundType, 0, "leaving WORK_CONTACT resets groundType to 0")
equal(yawState.groundTypeName, "NONE", "leaving WORK_CONTACT resets groundTypeName to NONE")
equal(yawState.groundWetness, 0, "leaving WORK_CONTACT resets groundWetness to 0")
equal(yawState.stonesEnabled, false, "leaving WORK_CONTACT resets stonesEnabled to false")
equal(yawState.stoneLevel, 0, "leaving WORK_CONTACT resets stoneLevel to 0")
equal(yawState.stoneMask, false, "leaving WORK_CONTACT resets stoneMask to false")

-- 1h. isPtoActive checks.
local noPtoImpl = makeImplementVehicle({
    uniqueId = "no_pto_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    hasGetIsTurnedOn = true,
    turnedOn = true,
    hasGetDoConsumePtoPower = true,
    doConsumePtoPower = true
})
spawnAndRegister(noPtoImpl)
equal(AdvancedDamageSystemImplement.getOperatingState(noPtoImpl).isPtoActive, false,
    "isPtoActive is false when hasPtoInput == false even if turnedOn == true")

local ptoConsumeImpl = makeImplementVehicle({
    uniqueId = "pto_consume_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_powerTakeOffs = { inputPowerTakeOffs = { { inputNode = 1 } } },
    hasGetDoConsumePtoPower = true,
    doConsumePtoPower = true,
    turnedOn = false
})
spawnAndRegister(ptoConsumeImpl)
equal(AdvancedDamageSystemImplement.getOperatingState(ptoConsumeImpl).isPtoActive, true,
    "isPtoActive is true when hasPtoInput + attached + getDoConsumePtoPower() == true")

ptoConsumeImpl.doConsumePtoPower = false
ptoConsumeImpl.turnedOn = true
tickImplementDirect(ptoConsumeImpl, 250)
equal(AdvancedDamageSystemImplement.getOperatingState(ptoConsumeImpl).isPtoActive, false,
    "getDoConsumePtoPower() == false takes precedence over getIsTurnedOn()")

ptoConsumeImpl.doConsumePtoPower = true
ptoConsumeImpl.attacherVehicle = nil
ptoConsumeImpl.rootVehicle = nil
ptoConsumeImpl:onPostDetach(tractor, ptoConsumeImpl)
equal(AdvancedDamageSystemImplement.getOperatingState(ptoConsumeImpl).isPtoActive, false,
    "isPtoActive is false when detached even if getDoConsumePtoPower() == true")

local ptoTurnedOnFallbackImpl = makeImplementVehicle({
    uniqueId = "pto_fallback_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_powerTakeOffs = { inputPowerTakeOffs = { { inputNode = 1 } } },
    hasGetDoConsumePtoPower = false,
    hasGetIsTurnedOn = true,
    turnedOn = true
})
spawnAndRegister(ptoTurnedOnFallbackImpl)
equal(AdvancedDamageSystemImplement.getOperatingState(ptoTurnedOnFallbackImpl).isPtoActive, true,
    "isPtoActive falls back to getIsTurnedOn() when getDoConsumePtoPower is nil")

-- ==========================================================
-- 2. ADS_FACTORS IMPLEMENT FRAMEWORK
-- ==========================================================

resetWorld(40000)

local motorizedVehicle = {
    uniqueId = "motor_1",
    isServer = true,
    spec_AdvancedDamageSystem = {},
    getIsADSExcluded = function() return false end
}
ADS_Factors.initializeState(motorizedVehicle)

local factorImpl = makeImplementVehicle({
    uniqueId = "factor_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor
})
spawnAndRegister(factorImpl)

-- 2a. Display relevance comes from installed components and explicit diagnostics.
do
    local savedConsumables = ADS_Consumables
    local points = {implementFasteners = true}
    ADS_Consumables = {isConsumableApplicable = function(_, key) return points[key] == true end}

    local roller = spawnAndRegister(makeImplementVehicle({uniqueId = "display_roller", spec_roller = {}}))
    local rollerSpec = roller.spec_AdvancedDamageSystemImplement
    local rollerEntries = entriesById(ADS_Factors.getDisplayEntries(roller))
    equal(rollerEntries.implementReverseWork, nil, "roller has no reverse work diagnostic")
    equal(rollerEntries.implementStoneImpact.abbreviation, "STN", "roller displays stone impact")
    equal(rollerEntries.implementStoneImpact.isEvent, true, "stone impact is an event")
    equal(rollerEntries.implementEntryShock.isEvent, true, "entry shock is an event")
    equal(rollerEntries.implementVibration.intensity, 0, "used continuous factor is visible at zero")
    equal(rollerEntries.implementBearingGreaseDeficit, nil, "no bearing grease factor without a point")
    equal(rollerEntries.implementJointGreaseDeficit, nil, "no joint grease factor without a point")
    equal(rollerEntries.implementLooseFasteners.abbreviation, "iFst", "applicable fasteners factor is visible")
    equal(rollerEntries.engineLoad, nil, "implement excludes engine factors")

    points.implementJointLubrication = true
    points.implementBearingLubrication = true
    points.implementFasteners = false
    rollerEntries = entriesById(ADS_Factors.getDisplayEntries(roller))
    equal(rollerEntries.implementJointGreaseDeficit.abbreviation, "iJnt", "joint grease factor with a point")
    equal(rollerEntries.implementBearingGreaseDeficit.abbreviation, "iBrg", "bearing grease factor with a point")
    equal(rollerEntries.implementLooseFasteners, nil, "no fastener factor without a point")

    -- On a sparse build, FRZ is referenced only by crack acceleration and STN
    -- only by event wear. The dismantled bearing cannot contribute its factor.
    rollerSpec.components = {
        implementFrame = rollerSpec.components.implementFrame,
        implementToolBearings = {installed = false}
    }
    rollerSpec.factorFrame.values.implementWetSoil = 0.5
    rollerEntries = entriesById(ADS_Factors.getDisplayEntries(roller))
    equal(rollerEntries.implementFrozenSoil.abbreviation, "FRZ", "crack acceleration factor is displayed")
    equal(rollerEntries.implementStoneImpact.intensity, 0, "event factor is visible at zero")
    equal(rollerEntries.implementWetSoil, nil, "unused soil factor is hidden even at positive intensity")
    equal(rollerEntries.implementBearingGreaseDeficit, nil, "dismantled bearing contributes no factors")

    local seeder = spawnAndRegister(makeImplementVehicle({
        uniqueId = "display_seeder", spec_sowingMachine = {},
        spec_workArea = {workAreas = {{type = WorkAreaType.SOWINGMACHINE, requiresGroundContact = true}}}
    }))
    local syntheticFactor = {
        id = "testImplementFactor", abbreviation = "TIF", group = "implement",
        debugName = "Test Implement Factor", domain = "implement"
    }
    table.insert(ADS_Factors.DEFINITIONS, syntheticFactor)
    local seederEntries = entriesById(ADS_Factors.getDisplayEntries(seeder))
    equal(seederEntries.implementReverseWork.abbreviation, "REV", "seeder displays unbound reverse diagnostic")
    equal(seederEntries.implementReverseWork.intensity, 0, "seeder displays REV while stopped")
    equal(seederEntries.testImplementFactor, nil, "new unbound factor is hidden by default")
    equal(entriesById(ADS_Factors.getDisplayEntries(roller)).testImplementFactor, nil,
        "new unbound factor is also hidden on another implement")

    syntheticFactor.isDiagnosticApplicable = function(capabilities) return capabilities.seeding ~= nil end
    seederEntries = entriesById(ADS_Factors.getDisplayEntries(seeder))
    equal(seederEntries.testImplementFactor.abbreviation, "TIF", "explicit diagnostic opts in relevant seeder")
    equal(entriesById(ADS_Factors.getDisplayEntries(roller)).testImplementFactor, nil,
        "explicit diagnostic does not opt in unrelated roller")

    local motorizedEntries = entriesById(ADS_Factors.getDisplayEntries(motorizedVehicle))
    for _, definition in ipairs(ADS_Factors.DEFINITIONS) do
        if definition.domain == "implement" then
            equal(motorizedEntries[definition.id], nil, "motorized excludes " .. definition.id)
        elseif definition.diagnosticComponent ~= nil then
            equal(motorizedEntries[definition.id], nil, "motorized excludes the missing component's " .. definition.id)
        elseif definition.displayConsumableKey ~= nil then
            equal(motorizedEntries[definition.id], nil, "no grease diagnostics without a fitting " .. definition.id)
        else
            check(motorizedEntries[definition.id] ~= nil, "motorized retains " .. definition.id)
        end
    end
    points.harvestDriveLubrication, points.harvestProcessingLubrication = true, true
    motorizedEntries = entriesById(ADS_Factors.getDisplayEntries(motorizedVehicle))
    check(motorizedEntries.harvestDriveLubricationDeficit and motorizedEntries.harvestProcessingLubricationDeficit,
        "harvester exposes installed grease groups")
    equal(motorizedEntries.harvestUnloadingLubricationDeficit, nil, "no imaginary outlet")
    equal(motorizedEntries.workUnitLubricationDeficit, nil, "no duplicate work-unit grease")
    points.harvestDriveLubrication, points.harvestProcessingLubrication = nil, nil
    points.workUnitLubrication = true
    check(entriesById(ADS_Factors.getDisplayEntries(motorizedVehicle)).workUnitLubricationDeficit,
        "legacy equipment retains the common grease diagnostic")
    points.workUnitLubrication = nil
    motorizedVehicle.spec_AdvancedDamageSystem.components = {glowPlugSet = {installed = true}}
    motorizedEntries = entriesById(ADS_Factors.getDisplayEntries(motorizedVehicle))
    check(motorizedEntries.glowOverheat ~= nil, "motorized exposes heating events for fitted glow plugs")
    check(motorizedEntries.glowInjectorStress ~= nil, "motorized exposes injector stress for fitted glow plugs")
    equal(motorizedEntries.intakeOverheat, nil, "glow plugs have no grid diagnostic")
    motorizedVehicle.spec_AdvancedDamageSystem.components = {intakeAirHeater = {installed = true}}
    motorizedEntries = entriesById(ADS_Factors.getDisplayEntries(motorizedVehicle))
    check(motorizedEntries.intakeOverheat ~= nil, "the intake heater has its own overheating diagnostic")
    equal(motorizedEntries.glowInjectorStress, nil, "injectors do not damage the intake heater")
    equal(motorizedEntries.glowOverheat, nil, "the intake heater has no glow plug diagnostic")
    table.remove(ADS_Factors.DEFINITIONS)
    ADS_Consumables = savedConsumables
end

-- 2b. ADS_Factors.updateImplement active vs inactive vs excluded + adsImplementUpdate wiring.
local implSpec = factorImpl.spec_AdvancedDamageSystemImplement
local initialGen = implSpec.factorFrame.generation
equal(initialGen, 0, "initial implement factorFrame generation is 0")

-- Queue a synthetic event and event impact on the implement.
check(ADS_Factors.recordEvent(factorImpl, "testShock", 2), "recordEvent succeeds for implement")
implSpec.factorRuntime.pendingEventImpacts.testShock = {
    intensity = 0.65,
    count = 1,
    consumedBy = {}
}

-- Inactive tick: increments generation, emits empty frame, does NOT drain pendingEvents/pendingEventImpacts,
-- and does NOT create motorized tutorial timers.
local inactiveFrame = ADS_Factors.updateImplement(factorImpl, 2000, true)
equal(inactiveFrame.generation, 1, "inactive updateImplement increments generation")
equal(ADS_Factors.getEventCount(factorImpl, "testShock"), 0,
    "inactive implement frame emits empty events without draining pendingEvents")
equal(implSpec.factorRuntime.pendingEvents.testShock, 2,
    "inactive updateImplement preserves pendingEvents")
check(implSpec.factorRuntime.pendingEventImpacts.testShock ~= nil,
    "inactive updateImplement preserves pendingEventImpacts")
equal(implSpec.luggingTutorialTimer, nil, "implement spec has no luggingTutorialTimer")
equal(implSpec.wheelSlipTutorialTimer, nil, "implement spec has no wheelSlipTutorialTimer")
equal(implSpec.alternatorLoadTutorialTimer, nil, "implement spec has no alternatorLoadTutorialTimer")

-- Active tick via adsImplementUpdate: drains pendingEvents and pendingEventImpacts into factorFrame.
factorImpl:adsImplementUpdate(250, false, nil, implSpec.operatingState)
equal(implSpec.factorFrame.generation, 2, "adsImplementUpdate triggers ADS_Factors.updateImplement (generation=2)")
equal(ADS_Factors.getEventCount(factorImpl, "testShock"), 2,
    "active implement frame drains pendingEvents into frame.events")
equal(implSpec.factorRuntime.pendingEvents.testShock, nil,
    "active implement frame clears runtime.pendingEvents")
equal(implSpec.factorRuntime.pendingEventImpacts.testShock, nil,
    "active implement frame clears runtime.pendingEventImpacts")
near(ADS_Factors.consumeEventImpact(factorImpl, "testShock", "compA"), 0.65,
    "consumeEventImpact returns impact intensity for first component")
equal(ADS_Factors.consumeEventImpact(factorImpl, "testShock", "compA"), 0,
    "consumeEventImpact returns 0 on repeat consumption by same component")
near(ADS_Factors.consumeEventImpact(factorImpl, "testShock", "compB"), 0.65,
    "consumeEventImpact returns impact intensity for another component")

-- Subsequent active tick clears drained event counts/impacts.
ADS_Factors.updateImplement(factorImpl, 250, false)
equal(implSpec.factorFrame.generation, 3, "next active updateImplement increments generation to 3")
equal(ADS_Factors.getEventCount(factorImpl, "testShock"), 0, "next active frame clears previous event count")
equal(ADS_Factors.consumeEventImpact(factorImpl, "testShock", "compC"), 0,
    "next active frame clears previous event impact")

-- Excluded implement: setADSImplementPlayerExcluded(true) calls resetImplementFrame,
-- and subsequent updateImplement skips updating.
check(ADS_Factors.recordEvent(factorImpl, "excludedShock", 1), "queue event before exclusion")
equal(factorImpl:setADSImplementPlayerExcluded(true), true, "exclude implement via setADSImplementPlayerExcluded")
equal(implSpec.factorFrame.generation, 4, "exclusion calls resetImplementFrame and increments generation")
equal(implSpec.factorRuntime.pendingEvents.excludedShock, nil, "resetImplementFrame clears pendingEvents")
equal(ADS_Factors.getEventCount(factorImpl, "excludedShock"), 0, "resetImplementFrame clears frame events")

local skippedFrame = ADS_Factors.updateImplement(factorImpl, 250, false)
equal(skippedFrame.generation, 4, "updateImplement skips excluded implement without incrementing generation")

-- 2c. implementStoneImpact exact formula: weight(lvl: 0/0.25/0.60/1.00) * clamp(spd / 15, 0, 1).
resetWorld(45000)
local stnRefNode = {}
local stnDirNode = {}
local stnStartNode = {}
local stnWidthNode = {}
local stnHeightNode = {}
nodeTranslations[stnRefNode] = { 0, 0, 9 }
nodeTranslations[stnDirNode] = { 0, 0, 9 }
nodeDirections[stnDirNode] = { 0, 0, 1 }
nodeTranslations[stnStartNode] = { -2, 0, 10 }
nodeTranslations[stnWidthNode] = { 2, 0, 10 }
nodeTranslations[stnHeightNode] = { -2, 0, 8 }
fieldDataByCoord[coordKey(0, 9)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(0, 10)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }

local stnArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = stnRefNode },
    start = stnStartNode,
    width = stnWidthNode,
    height = stnHeightNode,
    mockActive = true,
    lastProcessingTime = 0
}
local stnImpl = makeImplementVehicle({
    uniqueId = "stone_factor_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 15.0,
    spec_workArea = { workAreas = { stnArea } },
    spec_cultivator = { directionNode = stnDirNode, useDeepMode = true }
})
spawnAndRegister(stnImpl)

-- stonesEnabled = false -> 0
setStoneSettings(false, true)
densityMapValues[202] = { [coordKey(0, 10.5)] = 4 }
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250)
equal(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0, "implementStoneImpact == 0 when stonesEnabled = false")

-- hasWorkContact = false -> 0
setStoneSettings(true, true)
stnImpl.chainLowered = false
stnImpl.lowered = false
stnArea.mockActive = false
stnArea.lastProcessingTime = 0
tickImplementDirect(stnImpl, 250)
equal(AdvancedDamageSystemImplement.getOperatingState(stnImpl).hasWorkContact, false, "hasWorkContact == false when lifted/inactive")
equal(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0, "implementStoneImpact == 0 when hasWorkContact = false")

-- Restore work contact.
stnImpl.chainLowered = true
stnImpl.lowered = true
stnArea.mockActive = true

-- Config ENABLED = false -> 0 (restore immediately after).
ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT.ENABLED = false
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250)
equal(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0, "implementStoneImpact == 0 when config ENABLED = false")
ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT.ENABLED = true

-- stoneLevel = 0 (raw=0, maskVal=1, pickedVal=5) at 15 km/h -> 0
for _, rawVal in ipairs({ 0, 1, 5 }) do
    densityMapValues[202] = { [coordKey(0, 10.5)] = rawVal }
    stnImpl.speedTrue = 15.0
    stnArea.lastProcessingTime = missionTime + 250
    tickImplementDirect(stnImpl, 250)
    equal(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0,
        "implementStoneImpact == 0 for stoneLevel=0 (raw=" .. rawVal .. ")")
end

local function triggerStoneCase(rawVal, speedKmh)
    densityMapValues[202] = {}
    stnArea.lastProcessingTime = missionTime + 250
    tickImplementDirect(stnImpl, 250)
    densityMapValues[202] = { [coordKey(0, 10.5)] = rawVal }
    stnImpl.speedTrue = speedKmh
    stnArea.lastProcessingTime = missionTime + 1000
    tickImplementDirect(stnImpl, 1000)
end

-- stoneLevel = 1 (raw=2): 7.5 km/h -> 0.125, 15 km/h -> 0.25
triggerStoneCase(2, 7.5)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0.125, "stoneLevel=1 at 7.5 km/h -> 0.125")

triggerStoneCase(2, 15.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0.25, "stoneLevel=1 at 15 km/h -> 0.25")

-- stoneLevel = 2 (raw=3): 7.5 km/h -> 0.30, 15 km/h -> 0.60
triggerStoneCase(3, 7.5)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0.30, "stoneLevel=2 at 7.5 km/h -> 0.30")

triggerStoneCase(3, 15.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0.60, "stoneLevel=2 at 15 km/h -> 0.60")

-- stoneLevel = 3 (raw=4): 7 km/h -> 7/15, 12 km/h -> 0.80, 15 km/h -> 1.00, 20 km/h -> 1.00 (clamped)
triggerStoneCase(4, 7.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 7.0 / 15.0, "stoneLevel=3 at 7 km/h -> 7/15")

triggerStoneCase(4, 12.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0.80, "stoneLevel=3 at 12 km/h -> 0.80")

triggerStoneCase(4, 15.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 1.00, "stoneLevel=3 at 15 km/h -> 1.00")

triggerStoneCase(4, 20.0)
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 1.00, "stoneLevel=3 at 20 km/h -> 1.00 (clamped)")

-- One-shot consumption + 3s display peak hold.
near(ADS_Factors.consumeEventImpact(stnImpl, "implementStoneImpact", "frame"), 1.00, "stone impact is available once")
equal(ADS_Factors.consumeEventImpact(stnImpl, "implementStoneImpact", "frame"), 0, "same component cannot consume stone twice")
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250)
equal(ADS_Factors.get(stnImpl, "implementStoneImpact"), 0, "next tick without retrigger has 0 live stone impact")
local stnDisplay, stnHeld = ADS_Factors.getDisplayIntensity(stnImpl, "implementStoneImpact")
near(stnDisplay, 1.00, "stone display holds peak after event drains")
check(stnHeld, "stone peak is marked as display only")

-- 1.0 s cooldown after leaving stone: <1000 ms is blocked, >=1000 ms triggers fresh hit.
densityMapValues[202] = {}
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250) -- +500 ms since last hit
densityMapValues[202] = { [coordKey(0, 10.5)] = 4 }
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250) -- +750 ms since last hit (<1000 ms) -> blocked
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 0, "rapid stone reentry within 1s cooldown does not trigger")

densityMapValues[202] = {}
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250) -- +1000 ms since hit
densityMapValues[202] = { [coordKey(0, 10.5)] = 4 }
stnImpl.speedTrue = 3.6 -- 1.0 m/s
stnArea.lastProcessingTime = missionTime + 250
tickImplementDirect(stnImpl, 250) -- fresh entry after >=1000 ms -> triggers at 3.6/15 = 0.24
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 1, "fresh stone entry after 1s cooldown triggers")
near(ADS_Factors.get(stnImpl, "implementStoneImpact"), 3.6 / 15.0, "stone impact scales linearly with speed")

-- Staying inside a continuous patch requires >= 1.0s AND >= 5.0m traveled before retriggering.
stnArea.lastProcessingTime = missionTime + 1500
tickImplementDirect(stnImpl, 1500) -- +1.5m traveled at 1 m/s -> below 5.0m -> blocked
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 0, "continuous patch does not retrigger before 5m distance")

stnArea.lastProcessingTime = missionTime + 1500
tickImplementDirect(stnImpl, 1500) -- +3.0m total -> still below 5.0m
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 0, "continuous patch waits for full 5m distance")

stnArea.lastProcessingTime = missionTime + 2000
tickImplementDirect(stnImpl, 2000) -- +5.0m total -> retriggers
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 1, "continuous patch retriggers once 5m distance is reached")

-- AI worker still receives stone impact events.
local stnAiTractor = {
    uniqueId = "stn_ai_trac",
    spec_motorized = {},
    getIsAIActive = function() return true end
}
stnImpl.attacherVehicle = stnAiTractor
stnImpl.rootVehicle = stnAiTractor
triggerStoneCase(4, 15.0)
equal(ADS_Factors.getEventCount(stnImpl, "implementStoneImpact"), 1, "AI worker still triggers stone impact")
stnImpl.attacherVehicle = tractor
stnImpl.rootVehicle = tractor

-- Peak expires after 3 seconds without stones, and client/reset guards work.
densityMapValues[202] = {}
stnArea.lastProcessingTime = missionTime + 3000
tickImplementDirect(stnImpl, 3000)
equal(ADS_Factors.getDisplayIntensity(stnImpl, "implementStoneImpact"), 0, "stone display peak expires after 3 seconds")
triggerStoneCase(4, 20.0)
stnImpl.isServer = false
check(not ADS_Factors.recordImplementStoneImpact(stnImpl, 3, 15), "client cannot record stone impact")
stnImpl.isServer = true

-- Verify diagnostic string and formula on the stone impact entry.
local stnEntry = entriesById(ADS_Factors.getDisplayEntries(stnImpl)).implementStoneImpact
equal(stnEntry.formula, ADS_Factors.DIAGNOSTIC_FORMULAS.implementStoneImpact,
    "implementStoneImpact formula matches ADS_Factors.DIAGNOSTIC_FORMULAS.implementStoneImpact")
local stnDiag = stnEntry.diagnostic
check(string.find(stnDiag, "last lvl=3 spd=20.0/15 I1.00 (#", 1, true) ~= nil, "diagnostic contains last stone hit")
check(string.find(stnDiag, "now work=1 stonesOn=1 lvl=3 mask=1", 1, true) ~= nil, "diagnostic contains live stone state")

ADS_Factors.resetImplementFrame(stnImpl)
equal(ADS_Factors.getDisplayIntensity(stnImpl, "implementStoneImpact"), 0, "resetImplementFrame clears stone display peak")

-- 2d. implementTurnInSoil: curvature, radius, lateral offset, with/against/sym, depth/speed scaling, AI, resets.
resetWorld(47000)

local function makeWorkAreaBox(dirNode, offsetX)
    local sNode, wNode, hNode = {}, {}, {}
    local function syncNodes()
        local pos = nodeTranslations[dirNode] or { 0, 0, 0 }
        local dir = nodeDirections[dirNode] or { 0, 0, 1 }
        local len = math.sqrt(dir[1] * dir[1] + dir[3] * dir[3])
        if len < 0.0001 then len = 1 end
        local ux, uz = dir[1] / len, dir[3] / len
        local lx, lz = uz, -ux -- local +X (left)
        -- Parallelogram centered laterally at offsetX around z = -2..-4:
        -- width at (offsetX + 0.5, -2), height at (offsetX - 0.5, -4) -> center = (offsetX, -3)
        nodeTranslations[sNode] = { pos[1] + lx * (offsetX - 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 2 }
        nodeTranslations[wNode] = { pos[1] + lx * (offsetX + 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX + 0.5) - uz * 2 }
        nodeTranslations[hNode] = { pos[1] + lx * (offsetX - 0.5) - ux * 4, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 4 }
    end
    syncNodes()
    return sNode, wNode, hNode, syncNodes
end

local trnRefNode = {}
local trnDirNode = {}
nodeTranslations[trnRefNode] = { 10, 0, 20 }
nodeTranslations[trnDirNode] = { 10, 0, 20 }
nodeDirections[trnDirNode] = { 0, 0, 1 }
fieldDataByCoord[coordKey(10, 21)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }

local symS, symW, symH, syncSymBox = makeWorkAreaBox(trnDirNode, 0.20) -- |0.20| < 0.35 -> "sym"
local symArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = trnRefNode },
    start = symS,
    width = symW,
    height = symH,
    mockActive = true,
    lastProcessingTime = 0
}
local trnImpl = makeImplementVehicle({
    uniqueId = "turn_soil_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 12.0,
    spec_workArea = { workAreas = { symArea } },
    spec_cultivator = { directionNode = trnDirNode, useDeepMode = true }
})
spawnAndRegister(trnImpl)
local trnState = AdvancedDamageSystemImplement.getOperatingState(trnImpl)

local headingDeg = 0
local function stepHeading(deltaDeg, dtMs)
    headingDeg = headingDeg + deltaDeg
    local rad = math.rad(headingDeg)
    nodeDirections[trnDirNode] = { math.sin(rad), 0, math.cos(rad) }
    syncSymBox()
    fieldDataByCoord[coordKey(10 + math.sin(rad), 20 + math.cos(rad))] = {
        isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE
    }
    symArea.lastProcessingTime = missionTime + dtMs
    tickImplementDirect(trnImpl, dtMs)
end

-- Initial tick at 0 deg: curvature == 0, factor == 0, offset == 0.20, relation == "sym".
stepHeading(0, 250)
equal(trnState.signedYawRateDegPerSec, 0, "initial turn tick signedYawRateDegPerSec == 0")
equal(trnState.turnCurvatureDegPerM, 0, "initial turn tick turnCurvatureDegPerM == 0")
equal(trnState.turnRadiusM, 0, "initial turn tick turnRadiusM == 0")
near(trnState.workAreaOffsetX, 0.20, "symmetric cultivator workAreaOffsetX == 0.20")
equal(trnState.turnDirectionRelation, "sym", "initial turnDirectionRelation == sym")
equal(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0, "initial implementTurnInSoil == 0")

-- Gentle contour: R = 50 m at 12 km/h (3.333... m/s) -> curv = 57.2957795 / 50 = 1.1459 deg/m <= 1.6 -> 0.
local gentleDeltaDeg = (57.2957795 / 50.0) * (12.0 / 3.6) * 0.5
stepHeading(gentleDeltaDeg, 500)
near(trnState.turnCurvatureDegPerM, 57.2957795 / 50.0, "gentle contour curvature ~= 1.1459 deg/m")
near(trnState.turnRadiusM, 50.0, "gentle contour turnRadiusM ~= 50.0 m")
equal(trnState.turnDirectionRelation, "sym", "offset 0.20 < 0.35 stays sym during turn")
equal(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0, "gentle contour (curv <= 1.6) produces 0")

-- Symmetric cultivator left turn vs right turn: curv = 3.8 deg/m at 12 km/h -> identical intensity.
-- At 12 km/h (10/3 m/s) over 0.5 s, delta = 3.8 * (10/3) * 0.5 = 19/3 deg.
local curv38Delta = 3.8 * (12.0 / 3.6) * 0.5
local expectedBase38 = ((3.8 - 1.6) / (6.0 - 1.6)) ^ 2 -- (2.2 / 4.4)^2 = 0.25
stepHeading(curv38Delta, 500)
near(trnState.signedYawRateDegPerSec, 3.8 * (12.0 / 3.6), "left turn positive signedYawRateDegPerSec")
near(trnState.turnCurvatureDegPerM, 3.8, "left turn curvature == 3.8")
near(trnState.turnRadiusM, 57.2957795 / 3.8, "left turn radius == 57.2957795 / 3.8")
equal(trnState.turnDirectionRelation, "sym", "symmetric left turn relation is sym")
local symLeftIntensity = ADS_Factors.get(trnImpl, "implementTurnInSoil")
near(symLeftIntensity, expectedBase38, "symmetric deep cultivator at 3.8 deg/m, 12 km/h -> 0.25")

stepHeading(-curv38Delta, 500)
near(trnState.signedYawRateDegPerSec, -3.8 * (12.0 / 3.6), "right turn negative signedYawRateDegPerSec")
equal(trnState.turnDirectionRelation, "sym", "symmetric right turn relation is sym")
near(ADS_Factors.get(trnImpl, "implementTurnInSoil"), symLeftIntensity,
    "symmetric cultivator left and right turns have identical intensity")

-- Depth mode multipliers at curv = 3.8 deg/m, 12 km/h, sym (base = 0.25):
-- subsoiler (1.25), plow (1.15), deep (1.00), shallow (0.75).
trnImpl.spec_cultivator = { directionNode = trnDirNode, isSubsoiler = true, useDeepMode = false }
stepHeading(curv38Delta, 500)
near(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0.25 * 1.25, "subsoiler depth multiplier 1.25")

trnImpl.spec_cultivator = { directionNode = trnDirNode, useDeepMode = false }
stepHeading(curv38Delta, 500)
near(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0.25 * 0.75, "shallow depth multiplier 0.75")

-- Speed scaling: at 6.0 km/h -> speedK = 0.70 + 0.30 * (6 / 12) = 0.85; at 0.5 km/h (if moving) / 1.0 km/h -> 0.725;
-- verify 6.0 km/h with deep (1.00) and sym (1.00) at curv = 3.8 -> 0.25 * 0.85 = 0.2125.
trnImpl.spec_cultivator = { directionNode = trnDirNode, useDeepMode = true }
trnImpl.speedTrue = 6.0
local curv38DeltaAt6 = 3.8 * (6.0 / 3.6) * 0.5
stepHeading(curv38DeltaAt6, 500)
near(trnState.turnCurvatureDegPerM, 3.8, "6 km/h curvature == 3.8")
near(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0.25 * 0.85, "speed scaling at 6 km/h -> 0.85")

-- Near-zero speed scaling check (1.0 km/h > 0.5 threshold -> speedK = 0.70 + 0.30/12 = 0.725).
trnImpl.speedTrue = 1.0
local curv38DeltaAt1 = 3.8 * (1.0 / 3.6) * 0.5
stepHeading(curv38DeltaAt1, 500)
near(ADS_Factors.get(trnImpl, "implementTurnInSoil"), 0.25 * (0.70 + 0.30 * (1.0 / 12.0)),
    "low speed scaling near MIN_SPEED_SCALE 0.70")

-- Offset plow (+1.2 m) with dual valid PLOW areas averaging to +1.2 m (+0.8 m and +1.6 m),
-- plus an AUXILIARY area (at +10 m) and PLOW_SHARE area (at -10 m) that must be excluded/deprioritized.
resetWorld(48000)
local plowRefNode = {}
local plowDirNode = {}
nodeTranslations[plowRefNode] = { 0, 0, 0 }
nodeTranslations[plowDirNode] = { 0, 0, 0 }
nodeDirections[plowDirNode] = { 0, 0, 1 }
fieldDataByCoord[coordKey(0, 1)] = { isOnField = true, groundType = FieldGroundType.PLOWED }
fieldDataByCoord[coordKey(0, 0)] = { isOnField = true, groundType = FieldGroundType.PLOWED }

local plowOffsetSign = 1
local p1S, p1W, p1H, syncP1 = makeWorkAreaBox(plowDirNode, 0.8)
local p2S, p2W, p2H, syncP2 = makeWorkAreaBox(plowDirNode, 1.6)
local auxS, auxW, auxH, syncAux = makeWorkAreaBox(plowDirNode, 10.0)
local shareS, shareW, shareH, syncShare = makeWorkAreaBox(plowDirNode, -10.0)

local function makeBoxAtOffset(offsetX)
    local sN, wN, hN = {}, {}, {}
    local function sync()
        local pos = nodeTranslations[plowDirNode] or { 0, 0, 0 }
        local dir = nodeDirections[plowDirNode] or { 0, 0, 1 }
        local len = math.sqrt(dir[1] * dir[1] + dir[3] * dir[3])
        if len < 0.0001 then len = 1 end
        local ux, uz = dir[1] / len, dir[3] / len
        local lx, lz = uz, -ux
        nodeTranslations[sN] = { pos[1] + lx * (offsetX - 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 2 }
        nodeTranslations[wN] = { pos[1] + lx * (offsetX + 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX + 0.5) - uz * 2 }
        nodeTranslations[hN] = { pos[1] + lx * (offsetX - 0.5) - ux * 4, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 4 }
    end
    sync()
    return sN, wN, hN, sync
end

local function makeDynBox(getOffset)
    local sN, wN, hN = {}, {}, {}
    local function sync()
        local offsetX = getOffset()
        local pos = nodeTranslations[plowDirNode] or { 0, 0, 0 }
        local dir = nodeDirections[plowDirNode] or { 0, 0, 1 }
        local len = math.sqrt(dir[1] * dir[1] + dir[3] * dir[3])
        if len < 0.0001 then len = 1 end
        local ux, uz = dir[1] / len, dir[3] / len
        local lx, lz = uz, -ux
        nodeTranslations[sN] = { pos[1] + lx * (offsetX - 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 2 }
        nodeTranslations[wN] = { pos[1] + lx * (offsetX + 0.5) - ux * 2, pos[2], pos[3] + lz * (offsetX + 0.5) - uz * 2 }
        nodeTranslations[hN] = { pos[1] + lx * (offsetX - 0.5) - ux * 4, pos[2], pos[3] + lz * (offsetX - 0.5) - uz * 4 }
    end
    sync()
    return sN, wN, hN, sync
end

p1S, p1W, p1H, syncP1 = makeDynBox(function() return 0.8 * plowOffsetSign end)
p2S, p2W, p2H, syncP2 = makeDynBox(function() return 1.6 * plowOffsetSign end)
auxS, auxW, auxH, syncAux = makeBoxAtOffset(10.0)
shareS, shareW, shareH, syncShare = makeBoxAtOffset(-10.0)

local plowArea1 = {
    type = WorkAreaType.PLOW,
    requiresGroundContact = true,
    groundReferenceNode = { node = plowRefNode },
    start = p1S, width = p1W, height = p1H,
    mockActive = true, lastProcessingTime = 0
}
local plowArea2 = {
    type = WorkAreaType.PLOW,
    requiresGroundContact = true,
    groundReferenceNode = { node = plowRefNode },
    start = p2S, width = p2W, height = p2H,
    mockActive = true, lastProcessingTime = 0
}
local plowAuxArea = {
    type = WorkAreaType.AUXILIARY,
    requiresGroundContact = true,
    start = auxS, width = auxW, height = auxH
}
local plowShareArea = {
    type = WorkAreaType.PLOW_SHARE,
    requiresGroundContact = true,
    start = shareS, width = shareW, height = shareH
}

local plowImpl = makeImplementVehicle({
    uniqueId = "plow_turn_impl",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 12.0,
    spec_workArea = { workAreas = { plowAuxArea, plowShareArea, plowArea1, plowArea2 } },
    spec_plow = { directionNode = plowDirNode }
})
spawnAndRegister(plowImpl)
local plowState = AdvancedDamageSystemImplement.getOperatingState(plowImpl)

local plowHeadingDeg = 0
local function stepPlowHeading(deltaDeg, dtMs)
    plowHeadingDeg = plowHeadingDeg + deltaDeg
    local rad = math.rad(plowHeadingDeg)
    nodeDirections[plowDirNode] = { math.sin(rad), 0, math.cos(rad) }
    syncP1(); syncP2(); syncAux(); syncShare()
    fieldDataByCoord[coordKey(math.sin(rad), math.cos(rad))] = { isOnField = true, groundType = FieldGroundType.PLOWED }
    plowArea1.lastProcessingTime = missionTime + dtMs
    tickImplementDirect(plowImpl, dtMs)
end

-- Seed heading with +1.2 m offset.
stepPlowHeading(0, 250)
near(plowState.workAreaOffsetX, 1.2, "dual-area plow averages +0.8 and +1.6 to +1.2 (ignoring AUXILIARY and PLOW_SHARE)")

-- Turn left (signedYawRate > 0) with +1.2 m offset -> "with" (0.80 * 1.15 * 0.25 = 0.23).
stepPlowHeading(curv38Delta, 500)
equal(plowState.turnDirectionRelation, "with", "offset +1.2 m turning left -> with")
near(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0.25 * 1.15 * 0.80,
    "plow with-furrow at 3.8 deg/m, 12 km/h -> 0.25 * 1.15 * 0.80")

-- Turn right (signedYawRate < 0) with +1.2 m offset -> "against" (1.25 * 1.15 * 0.25 = 0.359375).
stepPlowHeading(-curv38Delta, 500)
equal(plowState.turnDirectionRelation, "against", "offset +1.2 m turning right -> against")
near(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0.25 * 1.15 * 1.25,
    "plow against-furrow at 3.8 deg/m, 12 km/h -> 0.25 * 1.15 * 1.25")

-- Flip plow to -1.2 m offset: left turn becomes "against", right turn becomes "with".
plowOffsetSign = -1
stepPlowHeading(curv38Delta, 500)
near(plowState.workAreaOffsetX, -1.2, "flipped plow workAreaOffsetX == -1.2")
equal(plowState.turnDirectionRelation, "against", "flipped plow (-1.2 m) turning left -> against")
near(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0.25 * 1.15 * 1.25,
    "flipped plow against-furrow intensity matches")

stepPlowHeading(-curv38Delta, 500)
equal(plowState.turnDirectionRelation, "with", "flipped plow (-1.2 m) turning right -> with")
near(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0.25 * 1.15 * 0.80,
    "flipped plow with-furrow intensity matches")

-- Clamping at 1.0 under extreme curvature (e.g. curv = 7.0 deg/m against furrow).
local curv70Delta = 7.0 * (12.0 / 3.6) * 0.5
stepPlowHeading(curv70Delta, 500)
equal(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 1.0, "implementTurnInSoil clamped at 1.0")

-- AI worker active (isAutomationActive == true) still computes implementTurnInSoil.
local aiTractor = {
    uniqueId = "ai_trac",
    spec_motorized = {},
    getIsAIActive = function() return true end
}
plowImpl.attacherVehicle = aiTractor
plowImpl.rootVehicle = aiTractor
stepPlowHeading(curv38Delta, 500)
near(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0.25 * 1.15 * 1.25,
    "AI worker active still evaluates implementTurnInSoil without zeroing")
plowImpl.attacherVehicle = tractor
plowImpl.rootVehicle = tractor

-- Config ENABLED = false -> 0 (restore immediately).
ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL.ENABLED = false
stepPlowHeading(curv38Delta, 500)
equal(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0, "implementTurnInSoil == 0 when config ENABLED = false")
ADS_Config.FACTORS.IMPLEMENT_TURN_IN_SOIL.ENABLED = true

-- Leaving WORK_CONTACT -> resets all 5 new fields and factor == 0.
plowImpl.chainLowered = false
plowImpl.lowered = false
plowArea1.mockActive = false
plowArea2.mockActive = false
plowArea1.lastProcessingTime = 0
plowArea2.lastProcessingTime = 0
tickImplementDirect(plowImpl, 250)
equal(plowState.hasWorkContact, false, "plow left WORK_CONTACT")
equal(plowState.signedYawRateDegPerSec, 0, "leaving WORK_CONTACT resets signedYawRateDegPerSec")
equal(plowState.turnCurvatureDegPerM, 0, "leaving WORK_CONTACT resets turnCurvatureDegPerM")
equal(plowState.turnRadiusM, 0, "leaving WORK_CONTACT resets turnRadiusM")
equal(plowState.workAreaOffsetX, 0, "leaving WORK_CONTACT resets workAreaOffsetX")
equal(plowState.turnDirectionRelation, "sym", "leaving WORK_CONTACT resets turnDirectionRelation to sym")
equal(ADS_Factors.get(plowImpl, "implementTurnInSoil"), 0, "leaving WORK_CONTACT resets implementTurnInSoil to 0")

-- ==========================================================
-- 3. DEBUG SNAPSHOT & ADS_DEBUGPANEL INTEGRATION
-- ==========================================================

do
    resetWorld(48000)
    local area = {type = WorkAreaType.CULTIVATOR, requiresGroundContact = true, mockActive = false}
    local root = {spec_motorized = {}, ai = false, cp = false, autoDrive = false}
    root.getIsAIActive = function(self) return self.ai end
    root.getIsCpActive = function(self) return self.cp end
    root.ad = {stateModule = {isActive = function() return root.autoDrive end}}
    local implement = spawnAndRegister(makeImplementVehicle({
        uniqueId = "entry_overspeed", attacherVehicle = root, rootVehicle = root,
        speedTrue = 12, useGetRawSpeedLimit = true, rawSpeedLimitValue = 12,
        onFieldFallback = true, spec_workArea = {workAreas = {area}}, spec_cultivator = {}
    }))
    local spec = implement.spec_AdvancedDamageSystemImplement
    local function sample(dt, contact, lowered)
        setTime(missionTime + dt)
        area.mockActive = contact
        implement.chainLowered, implement.lowered = lowered, lowered
        ADS_ImplementState.updateHitchContext(implement)
        ADS_ImplementState.updateOperatingState(implement, missionTime)
        ADS_Factors.updateImplement(implement, dt, false)
    end

    for _, case in ipairs({{0, 0}, {0.5, 0}, {0.75, 0.25}, {1, 1}, {2, 1}}) do
        sample(250, false, false)
        implement.speedTrue = 12 * case[1]
        sample(250, true, true)
        near(ADS_Factors.get(implement, "implementEntryShock"), case[2], "entry curve at " .. case[1])
    end
    near(ADS_Factors.consumeEventImpact(implement, "implementEntryShock", "frame"), 1, "entry impact is available once")
    equal(ADS_Factors.consumeEventImpact(implement, "implementEntryShock", "frame"), 0, "same component cannot consume twice")
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementEntryShock"), 0, "continuous soil work does not repeat entry")
    equal(ADS_Factors.consumeEventImpact(implement, "implementEntryShock", "other"), 0, "next frame has no impact")
    local intensity, held = ADS_Factors.getDisplayIntensity(implement, "implementEntryShock")
    near(intensity, 1, "entry display holds peak after event drains")
    check(held, "entry peak is marked as display only")
    check(string.find(spec.factorFrame.diagnostics.implementEntryShock, "(#", 1, true) ~= nil, "last entry sequence remains visible")
    sample(250, false, true)
    sample(250, true, true)
    equal(ADS_Factors.getEventCount(implement, "implementEntryShock"), 0, "brief contact loss does not repeat entry")
    sample(250, false, true)
    sample(1500, true, true)
    near(ADS_Factors.get(implement, "implementEntryShock"), 1, "long absence rearms lowered field entry")
    sample(250, false, false)
    sample(250, true, true)
    near(ADS_Factors.get(implement, "implementEntryShock"), 1, "lifting rearms entry immediately")
    sample(3000, true, true)
    equal(ADS_Factors.getDisplayIntensity(implement, "implementEntryShock"), 0, "entry peak expires after three seconds")

    for _, mode in ipairs({"ai", "cp", "autoDrive"}) do
        sample(250, false, false)
        root[mode] = true
        sample(250, true, true)
        equal(ADS_Factors.get(implement, "implementEntryShock"), 0, mode .. " skips entry shock")
        equal(ADS_Factors.getEventCount(implement, "implementEntryShock"), 0, mode .. " queues no entry event")
        root[mode] = false
        sample(250, true, true)
        equal(ADS_Factors.getEventCount(implement, "implementEntryShock"), 0, "automation handoff does not replay entry")
    end
    for _, case in ipairs({{1, 0}, {1.05, 0}, {1.275, 0.25}, {1.5, 1}, {2, 1}}) do
        implement.speedTrue = 12 * case[1]
        sample(250, true, true)
        near(ADS_Factors.get(implement, "implementWorkOverspeed"), case[2], "overspeed curve at " .. case[1])
    end
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementWorkOverspeed"), 0, "overspeed requires soil contact")
    implement.rawSpeedLimitValue = 0
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementWorkOverspeed"), 0, "overspeed ignores missing nominal limit")
    ADS_Config.FACTORS.IMPLEMENT_ENTRY_SHOCK.ENABLED = false
    sample(250, false, false)
    sample(250, true, true)
    equal(ADS_Factors.getEventCount(implement, "implementEntryShock"), 0, "disabled entry does not queue events")
    ADS_Config.FACTORS.IMPLEMENT_ENTRY_SHOCK.ENABLED = true
    implement.rawSpeedLimitValue = 12
    ADS_Config.FACTORS.IMPLEMENT_WORK_OVERSPEED.ENABLED = false
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementWorkOverspeed"), 0, "overspeed respects toggle")
    ADS_Config.FACTORS.IMPLEMENT_WORK_OVERSPEED.ENABLED = true
    implement.isServer = false
    check(not ADS_Factors.recordImplementEntryShock(implement, 12, 12), "client cannot record authoritative entry")
    implement.isServer = true
    ADS_Factors.resetImplementFrame(implement)
    equal(ADS_Factors.getDisplayIntensity(implement, "implementEntryShock"), 0, "exclusion reset clears display peak")

    -- Wet soil quadratic curve, work-contact gate, AI inclusion, and toggle.
    for _, case in ipairs({{0.0, 0}, {0.20, 0}, {0.60, 0.25}, {1.00, 1.0}}) do
        mockWetness = case[1]
        sample(250, true, true)
        near(ADS_Factors.get(implement, "implementWetSoil"), case[2], "wet soil curve at " .. case[1])
    end
    root.ai = true
    sample(250, true, true)
    near(ADS_Factors.get(implement, "implementWetSoil"), 1.0, "wet soil still applies under AI automation")
    root.ai = false
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementWetSoil"), 0, "wet soil requires soil contact")
    ADS_Config.FACTORS.IMPLEMENT_WET_SOIL.ENABLED = false
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementWetSoil"), 0, "wet soil respects toggle")
    ADS_Config.FACTORS.IMPLEMENT_WET_SOIL.ENABLED = true
    mockWetness = 0

    -- Frozen soil quadratic curve, mutual exclusion with wet soil at <=0C, AI inclusion, and toggle.
    mockWetness = 1.0
    for _, case in ipairs({{5, 0, 1.0}, {0, 0, 0}, {-3, 0.25, 0}, {-6, 1.0, 0}, {-12, 1.0, 0}}) do
        mockTemperature = case[1]
        sample(250, true, true)
        near(ADS_Factors.get(implement, "implementFrozenSoil"), case[2], "frozen soil curve at " .. case[1] .. "C")
        near(ADS_Factors.get(implement, "implementWetSoil"), case[3], "wet soil mutual exclusion at " .. case[1] .. "C")
    end
    mockTemperature = 0.5
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementFrozenSoil"), 0, "frozen soil is 0 above 0C")
    near(ADS_Factors.get(implement, "implementWetSoil"), 1.0, "wet soil returns when temp > 0C")
    mockWetness = 0
    mockTemperature = -6
    root.ai = true
    sample(250, true, true)
    near(ADS_Factors.get(implement, "implementFrozenSoil"), 1.0, "frozen soil still applies under AI automation")
    root.ai = false
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementFrozenSoil"), 0, "frozen soil requires soil contact")
    equal(AdvancedDamageSystemImplement.getOperatingState(implement).ambientTemperature, nil,
        "leaving WORK_CONTACT resets ambientTemperature to nil")
    ADS_Config.FACTORS.IMPLEMENT_FROZEN_SOIL.ENABLED = false
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementFrozenSoil"), 0, "frozen soil respects toggle")
    ADS_Config.FACTORS.IMPLEMENT_FROZEN_SOIL.ENABLED = true
    mockTemperature = nil
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementFrozenSoil"), 0, "nil temperature yields 0 frozen soil safely")
    mockTemperature = 15

    -- Hard surface drag: off-field paved terrain (depth < 0.1) or WheelContactType.OBJECT, 1..10 km/h linear, AI included, soil-factor isolated.
    local hardRefNode = {}
    nodeTranslations[hardRefNode] = { 50, 0, 50 }
    area.groundReferenceNode = { node = hardRefNode }
    implement.onFieldFallback = false
    mockWetness = 1.0
    mockTemperature = -10
    setStoneSettings(true, true)
    densityMapValues[202] = { [coordKey(50, 50)] = 4 }

    mockTerrainDepth = 0.05 -- < 0.1 -> paved
    for _, case in ipairs({{0.8, 0}, {1.0, 0}, {5.5, 0.50}, {10.0, 1.0}, {20.0, 1.0}}) do
        implement.speedTrue = case[1]
        sample(250, true, true)
        near(ADS_Factors.get(implement, "implementHardSurfaceDrag"), case[2], "hard surface drag at " .. case[1] .. " km/h")
    end
    local hardState = AdvancedDamageSystemImplement.getOperatingState(implement)
    equal(hardState.hasHardSurfaceContact, true, "hasHardSurfaceContact=true on paved road")
    equal(hardState.surfaceType, "paved", "surfaceType=paved on asphalt/road")
    equal(hardState.hasWorkContact, false, "hasWorkContact=false on paved road")
    equal(hardState.operatingMode, "TRANSPORT", "operatingMode=TRANSPORT while dragging lowered implement on paved road")
    equal(hardState.componentWearMode, "active", "componentWearMode=active while dragging lowered implement on paved road")
    equal(ADS_Factors.get(implement, "implementWetSoil"), 0, "wet soil stays 0 on paved road")
    equal(ADS_Factors.get(implement, "implementFrozenSoil"), 0, "frozen soil stays 0 on paved road")
    equal(ADS_Factors.get(implement, "implementStoneImpact"), 0, "stone impact stays 0 on paved road")

    -- Off-field processing stamp (e.g. allowCreateFields on asphalt) still routes to hard surface drag instead of soil work.
    area.mockProcessing = true
    area.lastProcessingTime = missionTime + 250
    sample(250, true, true)
    equal(hardState.hasHardSurfaceContact, true, "processing off-field on asphalt routes to hasHardSurfaceContact=true")
    equal(hardState.hasWorkContact, false, "processing off-field on asphalt keeps hasWorkContact=false")
    near(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 1.0, "asphalt drag applies with processing stamp")
    area.mockProcessing = false
    area.lastProcessingTime = 0

    -- Grass verge / hardTerrain (0.35) and softTerrain (0.90) do not trigger hard surface drag.
    mockTerrainDepth = 0.35
    sample(250, true, true)
    equal(hardState.hasHardSurfaceContact, false, "hardTerrain grass verge does not set hasHardSurfaceContact")
    equal(hardState.surfaceType, "hardTerrain", "hardTerrain surfaceType detected")
    equal(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 0, "grass verge gives 0 hard surface drag")

    mockTerrainDepth = 0.90
    sample(250, true, true)
    equal(hardState.surfaceType, "softTerrain", "softTerrain surfaceType detected")
    equal(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 0, "softTerrain gives 0 hard surface drag")

    -- 3D object road via implement WheelContactType.OBJECT overrides terrain depth.
    mockTerrainDepth = 0.50
    implement.spec_wheels = { wheels = { { physics = { contact = WheelContactType.OBJECT } } } }
    sample(250, true, true)
    equal(hardState.hasHardSurfaceContact, true, "WheelContactType.OBJECT sets hasHardSurfaceContact=true")
    equal(hardState.surfaceType, "paved", "WheelContactType.OBJECT classifies surfaceType=paved")
    near(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 1.0, "3D object road triggers hard surface drag")

    -- Lifted implement on paved road does not drag.
    sample(250, false, false)
    equal(hardState.hasHardSurfaceContact, false, "lifted implement on paved road clears hasHardSurfaceContact")
    equal(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 0, "lifted implement has 0 hard surface drag")

    -- Field soil overrides paved terrain depth and WheelContactType.OBJECT.
    fieldDataByCoord[coordKey(50, 50)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
    mockTerrainDepth = 0.05
    sample(250, true, true)
    equal(hardState.hasWorkContact, true, "field soil activates hasWorkContact even at low terrain depth")
    equal(hardState.hasHardSurfaceContact, false, "field soil clears hasHardSurfaceContact")
    equal(hardState.surfaceType, "field", "field soil classifies surfaceType=field")
    equal(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 0, "field soil gives 0 hard surface drag")
    fieldDataByCoord[coordKey(50, 50)] = nil
    implement.spec_wheels = nil

    -- AI active still triggers hard surface drag; toggle disables it cleanly.
    mockTerrainDepth = 0.05
    root.ai = true
    sample(250, true, true)
    near(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 1.0, "hard surface drag still applies under AI automation")
    root.ai = false

    ADS_Config.FACTORS.IMPLEMENT_HARD_SURFACE_DRAG.ENABLED = false
    sample(250, true, true)
    equal(ADS_Factors.get(implement, "implementHardSurfaceDrag"), 0, "hard surface drag respects toggle")
    ADS_Config.FACTORS.IMPLEMENT_HARD_SURFACE_DRAG.ENABLED = true

    area.groundReferenceNode = nil
    implement.onFieldFallback = true
    mockTerrainDepth = nil
    mockWetness = 0
    mockTemperature = 15
    densityMapValues[202] = {}
    setStoneSettings(false, false)

    -- Transport vibration: mirrors rootVehicle vibration factor strictly in TRANSPORT mode.
    implement.speedTrue = 12
    root.spec_AdvancedDamageSystem = { factorFrame = { values = { vibration = 0.65 } } }
    sample(250, false, false)
    equal(AdvancedDamageSystemImplement.getOperatingState(implement).operatingMode, "TRANSPORT",
        "lifted moving implement is in TRANSPORT mode")
    near(ADS_Factors.get(implement, "implementVibration"), 0.65,
        "implementVibration mirrors rootVehicle vibration in TRANSPORT mode")

    root.spec_AdvancedDamageSystem.factorFrame.values.vibration = 1.4
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementVibration"), 1.0, "implementVibration clamps above 1.0")

    root.spec_AdvancedDamageSystem.factorFrame.values.vibration = 0.65
    sample(250, true, true)
    equal(AdvancedDamageSystemImplement.getOperatingState(implement).operatingMode, "WORK_CONTACT",
        "implement enters WORK_CONTACT")
    equal(ADS_Factors.get(implement, "implementVibration"), 0, "implementVibration is 0 in WORK_CONTACT mode")

    local savedHydCap = spec.implementCapabilities.hasHydraulicCylinders
    spec.implementCapabilities.hasHydraulicCylinders = true
    implement.spec_plow = { rotationPart = { turnAnimation = "turnAnim" } }
    implement.playingAnimations = { turnAnim = true }
    sample(250, false, false)
    equal(AdvancedDamageSystemImplement.getOperatingState(implement).operatingMode, "HYDRAULIC_MOTION",
        "implement enters HYDRAULIC_MOTION")
    equal(ADS_Factors.get(implement, "implementVibration"), 0, "implementVibration is 0 in HYDRAULIC_MOTION mode")
    implement.playingAnimations = {}
    implement.spec_plow = nil
    spec.implementCapabilities.hasHydraulicCylinders = savedHydCap

    implement.speedTrue = 0
    sample(250, false, false)
    equal(AdvancedDamageSystemImplement.getOperatingState(implement).operatingMode, "STATIC",
        "stopped implement is in STATIC mode")
    equal(ADS_Factors.get(implement, "implementVibration"), 0, "implementVibration is 0 in STATIC mode")

    implement.speedTrue = 12
    ADS_Config.FACTORS.IMPLEMENT_VIBRATION.ENABLED = false
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementVibration"), 0, "implementVibration respects toggle")
    ADS_Config.FACTORS.IMPLEMENT_VIBRATION.ENABLED = true

    root.spec_AdvancedDamageSystem = nil
    sample(250, false, false)
    equal(ADS_Factors.get(implement, "implementVibration"), 0, "missing rootVehicle ADS yields 0 vibration safely")
end

-- 2e. Capability applicability gates: hasSoilTools and isStonePicker.
do
    resetWorld(49000)
    local gateNode = {}
    nodeTranslations[gateNode] = { 30, 0, 40 }
    nodeDirections[gateNode] = { 0, 0, 1 }
    fieldDataByCoord[coordKey(30, 40)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
    fieldDataByCoord[coordKey(30, 41)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
    mockWetness = 1.0
    mockTemperature = -10
    setStoneSettings(true, true)
    densityMapValues[202] = { [coordKey(30, 40)] = 4, [coordKey(30, 41)] = 4 }

    local gateRoot = {
        spec_motorized = {},
        spec_AdvancedDamageSystem = { factorFrame = { values = { vibration = 0.50 } } }
    }

    local mowerArea = {
        type = WorkAreaType.MOWER,
        requiresGroundContact = true,
        groundReferenceNode = { node = gateNode },
        mockActive = true,
        lastProcessingTime = 0
    }
    local mower = spawnAndRegister(makeImplementVehicle({
        uniqueId = "cap_mower",
        attacherVehicle = gateRoot,
        rootVehicle = gateRoot,
        chainLowered = true,
        lowered = true,
        speedTrue = 18.0,
        useGetRawSpeedLimit = true,
        rawSpeedLimitValue = 12.0,
        spec_workArea = { workAreas = { mowerArea } },
        spec_mower = {}
    }))
    local mowerCaps = AdvancedDamageSystemImplement.getDebugSnapshot(mower).capabilities
    equal(mowerCaps.hasSoilTools, false, "mower hasSoilTools == false")
    equal(mowerCaps.isStonePicker, false, "mower isStonePicker == false")

    -- Tick 1 establishes heading and triggers stone impact; Tick 2 turns sharply on frozen wet field.
    mowerArea.lastProcessingTime = missionTime + 250
    tickImplementDirect(mower, 250)
    equal(ADS_Factors.get(mower, "implementEntryShock"), 0, "mower skips entry shock (hasSoilTools == false)")
    equal(ADS_Factors.getEventCount(mower, "implementEntryShock"), 0, "mower queues no entry shock event")
    near(ADS_Factors.get(mower, "implementStoneImpact"), 1.0, "mower still receives stone impact in field work")
    near(ADS_Factors.get(mower, "implementWorkOverspeed"), 1.0, "mower still evaluates work overspeed")
    equal(ADS_Factors.get(mower, "implementWetSoil"), 0, "mower skips wet soil")
    equal(ADS_Factors.get(mower, "implementFrozenSoil"), 0, "mower skips frozen soil")

    local rad20 = math.rad(20)
    nodeDirections[gateNode] = { math.sin(rad20), 0, math.cos(rad20) }
    mowerArea.lastProcessingTime = missionTime + 500
    tickImplementDirect(mower, 500)
    equal(ADS_Factors.get(mower, "implementTurnInSoil"), 0, "mower skips turn-in-soil despite sharp turn")

    -- Transport still mirrors vibration, and paved surface drag still works when lowered on asphalt.
    mower.chainLowered = false
    mower.lowered = false
    mowerArea.mockActive = false
    mowerArea.lastProcessingTime = 0
    tickImplementDirect(mower, 250)
    near(ADS_Factors.get(mower, "implementVibration"), 0.50, "mower still receives transport vibration")

    fieldDataByCoord = {}
    mockTerrainDepth = 0.05
    mowerArea.mockActive = true
    tickImplementDirect(mower, 250)
    near(ADS_Factors.get(mower, "implementHardSurfaceDrag"), 1.0, "mower still triggers hard surface drag on paved road")

    -- Stone picker skips STN as well as soil factors.
    fieldDataByCoord[coordKey(30, 40)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
    fieldDataByCoord[coordKey(30, 41)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
    mockTerrainDepth = nil
    local pickerArea = {
        type = WorkAreaType.STONEPICKER,
        requiresGroundContact = true,
        groundReferenceNode = { node = gateNode },
        mockActive = true,
        lastProcessingTime = 0
    }
    local picker = spawnAndRegister(makeImplementVehicle({
        uniqueId = "cap_stone_picker",
        attacherVehicle = gateRoot,
        rootVehicle = gateRoot,
        chainLowered = true,
        lowered = true,
        speedTrue = 12.0,
        spec_workArea = { workAreas = { pickerArea } },
        spec_stonePicker = {}
    }))
    local pickerCaps = AdvancedDamageSystemImplement.getDebugSnapshot(picker).capabilities
    equal(pickerCaps.isStonePicker, true, "stone picker isStonePicker == true")
    equal(pickerCaps.hasSoilTools, false, "stone picker hasSoilTools == false")
    pickerArea.lastProcessingTime = missionTime + 250
    tickImplementDirect(picker, 250)
    equal(ADS_Factors.get(picker, "implementStoneImpact"), 0, "stone picker skips stone impact")
    equal(ADS_Factors.getEventCount(picker, "implementStoneImpact"), 0, "stone picker queues no stone impact event")
    check(not ADS_Factors.recordImplementStoneImpact(picker, 3, 15), "recordImplementStoneImpact rejects stone picker")
    equal(ADS_Factors.get(picker, "implementWetSoil"), 0, "stone picker skips wet soil")
    equal(ADS_Factors.get(picker, "implementFrozenSoil"), 0, "stone picker skips frozen soil")

    -- Seeder / weeder without spec_plow or spec_cultivator still detect hasSoilTools == true.
    local seeder = spawnAndRegister(makeImplementVehicle({
        uniqueId = "cap_seeder",
        spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE, requiresGroundContact = true } } },
        spec_sowingMachine = {}
    }))
    equal(AdvancedDamageSystemImplement.getDebugSnapshot(seeder).capabilities.hasSoilTools, true,
        "seeder detects hasSoilTools == true")
    equal(AdvancedDamageSystemImplement.getDebugSnapshot(seeder).capabilities.isStonePicker, false,
        "seeder detects isStonePicker == false")
end

-- Engine work-area activity is false in reverse even when the tool touches soil.
do
    for _, case in ipairs({
        {"seeder", "spec_sowingMachine", WorkAreaType.SOWINGMACHINE, 1},
        {"plow", "spec_plow", WorkAreaType.PLOW, 1},
        {"cultivator", "spec_cultivator", WorkAreaType.CULTIVATOR, 1},
        {"weeder", "spec_weeder", WorkAreaType.WEEDER, 0},
        {"mower", "spec_mower", WorkAreaType.MOWER, 0}
    }) do
        local area = {type = case[3], requiresGroundContact = true, disableBackwards = true,
            groundReferenceNode = {isActive = true}}
        local impl = spawnAndRegister(makeImplementVehicle({
            uniqueId = "reverse_" .. case[1], attacherVehicle = tractor, rootVehicle = tractor,
            chainLowered = true, lowered = true, speedTrue = 4,
            spec_workArea = {workAreas = {area}}, [case[2]] = {}
        }))
        function impl:getIsWorkAreaActive(workArea)
            return not workArea.disableBackwards or self.movingDirection > 0
        end
        local function sample(direction, speed, lowered, contact)
            impl.movingDirection, impl.speedTrue = direction, speed
            impl.chainLowered, impl.lowered = lowered, lowered
            area.groundReferenceNode.isActive = contact
            tickImplementDirect(impl, 250)
            return ADS_Factors.get(impl, "implementReverseWork")
        end
        equal(sample(-1, 15, true, true), case[4], case[1] .. " reverse-work applicability at 15 km/h")
        equal(impl.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact, false,
            case[1] .. " does not need productive work contact")
        if case[4] == 1 then
            near(sample(-1, 7.5, true, true), 0.25, case[1] .. " reverse intensity at 7.5 km/h")
            near(sample(-1, 12, true, true), 0.64, case[1] .. " reverse intensity at 12 km/h")
            equal(sample(-1, 18, true, true), 1, case[1] .. " reverse intensity capped above 15 km/h")
            near(sample(-1, 0.25, true, true), (0.25 / 15)^2, case[1] .. " creeping in reverse")
            equal(sample(0, 4, true, true), 0, case[1] .. " no reverse direction despite positive speed")
            equal(sample(1, 4, true, true), 0, case[1] .. " forward")
            equal(sample(-1, 0, true, true), 0, case[1] .. " stopped with stale reverse direction")
            equal(sample(-1, 4, false, true), 0, case[1] .. " raised")
            equal(sample(-1, 4, true, false), 0, case[1] .. " lowered without contact")
            area.type = WorkAreaType.AUXILIARY
            equal(sample(-1, 4, true, true), 0, case[1] .. " auxiliary contact only")
            area.type, area.requiresGroundContact = case[3], false
            equal(sample(-1, 4, true, true), 0, case[1] .. " contact not required by area")
        end
    end
end

-- Seeder activity follows the actual sowing area, with separate ground and delivery checks.
do
    local function makeArea(areaType, functionName, onlyActiveWhenLowered)
        return {
            type = areaType,
            functionName = functionName,
            requiresGroundContact = true,
            groundReferenceNode = {isActive = true},
            onlyActiveWhenLowered = onlyActiveWhenLowered,
            disableBackwards = true,
            lastProcessingTime = 0
        }
    end

    local function makeSeeder(drive, combined)
        local sowingArea = makeArea(WorkAreaType.SOWINGMACHINE, "processSowingMachineArea", true)
        local params = {isActive = true, canFruitBePlanted = true, seedsVehicleFillUnitIndex = 1}
        local seeder = makeImplementVehicle({
            uniqueId = "scheduled_seeder_" .. drive .. (combined and "_combined" or ""),
            attacherVehicle = tractor, rootVehicle = tractor,
            chainLowered = true, lowered = true, turnedOn = true,
            speedTrue = 8, speedLimit = 12, onFieldFallback = true,
            spec_workArea = {workAreas = {sowingArea}},
            spec_sowingMachine = {needsActivation = drive ~= "mechanical", workAreaParameters = params},
            spec_cultivator = combined and {} or nil
        })
        seeder.movingDirection = 1
        params.seedsVehicle = seeder
        function seeder:getIsWorkAreaActive(area)
            return (not area.requiresGroundContact or area.groundReferenceNode.isActive)
                and (not area.needsSetIsTurnedOn or self.turnedOn)
                and (not area.onlyActiveWhenLowered or self:getIsLowered(false))
                and (not area.disableBackwards or self.movingDirection > 0)
        end
        function seeder:getIsWorkAreaProcessing(area)
            return area.lastProcessingTime + 200 >= g_currentMission.time
        end
        function seeder:getIsAIActive()
            return self.aiActive == true
        end

        -- Exercise real capability detection with explicit catalog classifications.
        local previousProfile = ADS_VehicleProfile
        local profile = {
            ["seeding.isCombined"] = combined == true,
            ["seeding.usesTines"] = combined == true,
            ["seeding.meterDrive"] = drive,
            ["seeding.fanDrive"] = "hydraulic",
            ["seeding.delivery"] = "pneumatic",
            ["seeding.preparation"] = combined and "cultivator" or "none"
        }
        ADS_VehicleProfile = {
            getCatalogValue = function(_, path) return profile[path] end,
            resolveFeature = function(_, path, fallback)
                if profile[path] ~= nil then return profile[path] end
                return fallback
            end
        }
        spawnAndRegister(seeder)
        ADS_VehicleProfile = previousProfile
        return seeder, sowingArea, params
    end

    local function expectActivity(seeder, ground, meter, distribution, context, elapsed)
        tickImplementDirect(seeder, elapsed or 250)
        local state = AdvancedDamageSystemImplement.getOperatingState(seeder)
        if seeder.spec_cultivator then
            check(ADS_Components.isComponentActive(seeder, "cultivatorTines"), context .. " working tines")
            check(not ADS_Components.hasComponent(seeder, "seedOpeners"), context .. " no separate openers")
        else
            equal(ADS_Components.isComponentActive(seeder, "seedOpeners"), ground, context .. " seed openers")
            equal(ADS_Components.isComponentActive(seeder, "seedRowUnits"), ground, context .. " seed row units")
        end
        equal(ADS_ImplementState.isSeedMeterActive(seeder, state), meter, context .. " metering")
        equal(ADS_ImplementState.isSeedDistributionActive(seeder, state), distribution, context .. " distribution")
        equal(ADS_Components.isComponentActive(seeder, "seedMeter"), meter, context .. " seed meter component")
        equal(ADS_Components.isComponentActive(seeder, "seedDistribution"), distribution,
            context .. " seed distribution component")
    end

    local seeder, sowingArea, params = makeSeeder("electric")
    expectActivity(seeder, true, true, true, "active sowing area")

    local marker = makeArea(WorkAreaType.RIDGEMARKER, "processRidgeMarkerArea", false)
    seeder.spec_workArea.workAreas[2] = marker
    seeder.chainLowered, seeder.lowered = false, false
    sowingArea.groundReferenceNode.isActive = false
    marker.lastProcessingTime = missionTime
    expectActivity(seeder, false, false, false, "raised seeder with only ridge marker contact", 100)
    check(ADS_Components.isComponentActive(seeder, "seedHydraulicFan"), "powered fan runs on a headland")

    seeder.chainLowered, seeder.lowered = true, true
    expectActivity(seeder, false, false, false, "lowered seeder with only ridge marker contact")
    marker.groundReferenceNode.isActive = false
    marker.lastProcessingTime = 0
    sowingArea.groundReferenceNode.isActive = true
    sowingArea.needsSetIsTurnedOn = true
    seeder.turnedOn, params.isActive = false, false
    expectActivity(seeder, true, false, false, "switched-off seeder still in the soil")
    seeder.lowered = false
    expectActivity(seeder, false, false, false, "seed bar lifted independently of the rest of the chain")
    seeder.lowered = true

    seeder.turnedOn, params.isActive = true, true
    params.canFruitBePlanted = false
    expectActivity(seeder, true, false, false, "outside the planting season")
    params.canFruitBePlanted = true
    params.seedsVehicle, params.seedsVehicleFillUnitIndex = nil, nil
    expectActivity(seeder, true, false, false, "electric drive without an available seed source")

    params.seedsVehicle, params.seedsVehicleFillUnitIndex = seeder, 1
    function seeder:getFillUnitFillLevel(index)
        assert(index == 1)
        return self.level
    end
    -- Compare resource deltas over equal intervals, allowing any passive aging.
    local meter = ADS_Components.getComponentState(seeder, "seedMeter")
    local distribution = ADS_Components.getComponentState(seeder, "seedDistribution")
    local openers = ADS_Components.getComponentState(seeder, "seedOpeners")
    local beforeMeter, beforeDistribution, beforeOpeners = meter.resource, distribution.resource, openers.resource
    seeder.level = 0
    expectActivity(seeder, true, false, false, "local hopper just ran dry")
    local dryMeter, dryDistribution = meter.resource, distribution.resource
    check(openers.resource < beforeOpeners, "openers keep wearing in soil with an empty hopper")
    seeder.level = 10
    expectActivity(seeder, true, true, true, "local hopper refilled")
    check(dryMeter - meter.resource > beforeMeter - dryMeter, "refilling restores powered meter wear")
    check(dryDistribution - distribution.resource > beforeDistribution - dryDistribution,
        "refilling restores distributor wear")
    seeder.isInWater = true
    expectActivity(seeder, true, false, false, "dry seeder in water")
    seeder.spec_sowingMachine.waterSeeding = true
    expectActivity(seeder, true, true, true, "water seeder in water")
    seeder.isInWater, seeder.spec_sowingMachine.waterSeeding = false, false

    seeder.spec_sowingMachine.seedFillType = 1
    local source = {rootVehicle = tractor, level = 10, fillType = 1}
    function source:getFillUnitFillType(index)
        assert(index == 2)
        return self.fillType
    end
    function source:getFillUnitFillLevel(index)
        assert(index == 2)
        return self.level
    end
    params.seedsVehicle, params.seedsVehicleFillUnitIndex = source, 2
    expectActivity(seeder, true, true, true, "selected external hopper")
    source.fillType = 2
    expectActivity(seeder, true, false, false, "selected hopper now contains fertilizer")
    source.fillType, source.level = 1, 0
    expectActivity(seeder, true, false, false, "last native selection has run dry")
    source.level, source.rootVehicle = 10, source
    expectActivity(seeder, true, false, false, "last native selection is detached")

    local previousHelperBuySeeds = g_currentMission.missionInfo.helperBuySeeds
    params.seedsVehicle, params.seedsVehicleFillUnitIndex = nil, nil
    g_currentMission.missionInfo.helperBuySeeds = true
    expectActivity(seeder, true, false, false, "helper purchases enabled under player control")
    seeder.aiActive = true
    expectActivity(seeder, true, true, true, "helper buys seed without a selected hopper")
    g_currentMission.missionInfo.helperBuySeeds = previousHelperBuySeeds

    local mechanical, _, mechanicalParams = makeSeeder("mechanical")
    mechanicalParams.seedsVehicle, mechanicalParams.seedsVehicleFillUnitIndex = nil, nil
    expectActivity(mechanical, true, true, false, "mechanical meter rotates with an empty hopper")
    check(ADS_Components.isComponentActive(mechanical, "seedMechanicalMeterDrive"),
        "mechanical drive wears during dry rotation")

    local hydraulic, hydraulicArea, hydraulicParams = makeSeeder("hydraulic")
    expectActivity(hydraulic, true, true, true, "hydraulic meter with seed")
    hydraulicArea.groundReferenceNode.isActive = false
    hydraulic.spec_workArea.workAreas[2] = makeArea(WorkAreaType.SOWINGMACHINE, "processSowingMachineArea", true)
    expectActivity(hydraulic, true, true, true, "second sowing section still working")
    hydraulicParams.seedsVehicle, hydraulicParams.seedsVehicleFillUnitIndex = nil, nil
    expectActivity(hydraulic, true, false, false, "hydraulic drive without an available seed source")

    local combined, combinedSowing = makeSeeder("electric", true)
    local cultivator = makeArea(WorkAreaType.CULTIVATOR, "processCultivatorArea", true)
    combined.spec_workArea.workAreas[1], combined.spec_workArea.workAreas[2] = cultivator, combinedSowing
    expectActivity(combined, true, true, true, "cultivator area precedes an active sowing area")
    combinedSowing.groundReferenceNode.isActive = false
    expectActivity(combined, false, false, false, "only cultivator area engages")
    check(AdvancedDamageSystemImplement.getOperatingState(combined).hasWorkContact,
        "combined tool keeps cultivator work contact")

    -- The cultivator with a sowing attachment still uses discrete stone hits.
    combinedSowing.groundReferenceNode.isActive = true
    cultivator.start, cultivator.width, cultivator.height = 21, 22, 23
    nodeTranslations[21], nodeTranslations[22], nodeTranslations[23] = {-2, 0, 0}, {2, 0, 0}, {-2, 0, -1}
    local readDensity = getDensityAtWorldPos
    getDensityAtWorldPos = function(mapId, x, y, z)
        if mapId == 202 then return 4 end
        return readDensity(mapId, x, y, z)
    end
    setStoneSettings(true, true)
    local tines = ADS_Components.getComponentState(combined, "cultivatorTines")
    local beforeHit = tines.stressHistory.implementStoneImpact or 0
    expectActivity(combined, true, true, true, "combined cultivator enters stones")
    equal(ADS_Factors.getEventCount(combined, "implementStoneImpact"), 1, "combined tool records the first stone hit")
    local afterHit = tines.stressHistory.implementStoneImpact
    check(afterHit ~= nil and afterHit > beforeHit, "combined tool tines receive discrete stone stress")
    expectActivity(combined, true, true, true, "combined cultivator on the same patch", 100)
    equal(tines.stressHistory.implementStoneImpact, afterHit, "combined tool waits for the next stone hit")
    getDensityAtWorldPos = readDensity

    sowingArea.lastProcessingTime = missionTime
    seeder.chainLowered, seeder.lowered = false, false
    params.seedsVehicle, params.seedsVehicleFillUnitIndex = seeder, 1
    expectActivity(seeder, false, false, false, "lifted immediately after sowing processed", 100)
    check(seeder:getIsWorkAreaProcessing(sowingArea), "lifted case retains a native processing stamp")
end

-- Seeder stone wear and stress follow the distance worked on stones.
do
    local componentIds = {"seedOpeners", "seedRowUnits", "implementToolBearings"}
    local updateDelay = ADS_Config.MAIN.UPDATE_DELAY
    local stoneConfig = ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT
    local stoneImpactEnabled = stoneConfig.ENABLED
    local readDensity = getDensityAtWorldPos
    local readField = FSDensityMapUtil.getFieldDataAtWorldPosition

    local function runStonePass(level, speed, stepMs, stripLength, scenario)
        resetWorld(10000)
        ADS_Config.MAIN.UPDATE_DELAY = stepMs
        setStoneSettings(true, true)
        local area = {
            type = WorkAreaType.SOWINGMACHINE,
            requiresGroundContact = true,
            groundReferenceNode = {node = 20, isActive = true},
            start = 21,
            width = 22,
            height = 23,
            mockActive = true
        }
        nodeTranslations[20] = {0, 0, -1}
        nodeTranslations[21] = {-3, 0, -1}
        nodeTranslations[22] = {3, 0, -1}
        nodeTranslations[23] = {-3, 0, -2}
        local reads = 0
        getDensityAtWorldPos = function(mapId, x, y, z)
            if mapId == 202 then
                reads = reads + 1
                if scenario == "mixed" then return z % 2 < 1 and 2 or 4 end
                local offset = scenario == "offset" and 0.27 or 0
                return level > 0 and (z + offset) % (2 * stripLength) < stripLength and level + 1 or 0
            end
            return readDensity(mapId, x, y, z)
        end
        FSDensityMapUtil.getFieldDataAtWorldPosition = function()
            return true, 0, FieldGroundType.PLOWED
        end
        local seeder = spawnAndRegister(makeImplementVehicle({
            uniqueId = "stone_exposure_seeder", rootNode = 20, attacherVehicle = tractor, rootVehicle = tractor,
            chainLowered = true, lowered = true, turnedOn = true, speedTrue = speed,
            rawSpeedLimitValue = speed, useGetRawSpeedLimit = true, onFieldFallback = true,
            spec_workArea = {workAreas = {area}}, spec_sowingMachine = {needsActivation = true}
        }))
        local spec = seeder.spec_AdvancedDamageSystemImplement
        spec.reliability = 1
        seeder.movingDirection = 1

        local stepDistance = speed * stepMs / 3600
        local numberOfSteps = math.floor(200 / stepDistance + 0.5)
        local measuredDistance = 0
        for step = 1, numberOfSteps do
            -- Put the three leading-edge samples at the center of this traveled interval.
            local sampleDistance = (step - 0.5) * stepDistance
            local z = sampleDistance - 0.5
            nodeTranslations[20][3], nodeTranslations[21][3], nodeTranslations[22][3] = z, z, z
            nodeTranslations[23][3] = z - 1
            if step == 2 and (scenario == "raised" or scenario == "disabled stones" or scenario == "disabled factor") then
                local previousStress = {}
                for _, id in ipairs(componentIds) do
                    previousStress[id] = spec.components[id].stressHistory.implementStoneImpact or 0
                end
                if scenario == "raised" then
                    seeder.chainLowered, seeder.lowered = false, false
                    area.mockActive, area.groundReferenceNode.isActive = false, false
                    area.lastProcessingTime = 0
                elseif scenario == "disabled stones" then
                    setStoneSettings(false, true)
                    area.lastProcessingTime = missionTime + 5000
                else
                    stoneConfig.ENABLED = false
                    area.lastProcessingTime = missionTime + 5000
                end
                tickImplementDirect(seeder, 5000)
                for _, id in ipairs(componentIds) do
                    equal(spec.components[id].stressHistory.implementStoneImpact or 0, previousStress[id],
                        id .. " gains no stone stress during " .. scenario)
                end
                seeder.chainLowered, seeder.lowered = true, true
                area.mockActive, area.groundReferenceNode.isActive = true, true
                setStoneSettings(true, true)
                stoneConfig.ENABLED = stoneImpactEnabled
            end
            area.lastProcessingTime = missionTime + stepMs
            reads = 0
            tickImplementDirect(seeder, stepMs)
            check(reads <= 3 * stoneConfig.SEEDER_MAX_SAMPLES, "bounded lateral stone probes")
            local expectedLevel = sampleDistance % (2 * stripLength) < stripLength and level or 0
            equal(spec.operatingState.hasWorkContact, true, "seeder is in work contact")
            if scenario == "mixed" then
                near(spec.operatingState.stoneWeight, (stoneConfig.SMALL_WEIGHT + stoneConfig.LARGE_WEIGHT) / 2,
                    "different stone sizes in one interval contribute by length")
            elseif stepDistance <= stripLength and scenario ~= "offset" then
                equal(spec.operatingState.stoneLevel, expectedLevel, "seeder reads stones at the leading edge")
            end
            if level > 0 and scenario ~= "mixed" then
                measuredDistance = measuredDistance + stepDistance * spec.operatingState.stoneWeight
                    / ADS_Factors.getStoneWeight(level)
            end
        end
        if scenario ~= "mixed" then
            near(measuredDistance, level > 0 and 100 or 0, "distance with measured stone exposure")
        end

        local results = {}
        for _, id in ipairs(componentIds) do
            local component = spec.components[id]
            local stoneStress = component.stressHistory.implementStoneImpact or 0
            if level == 0 then equal(stoneStress, 0, id .. " has no stone stress on a clear field") end
            results[id] = {wear = 1 - component.resource, stress = stoneStress, totalStress = component.totalStress}
        end
        return results
    end

    local function stoneDeltas(level, speed, stepMs, stripLength, scenario)
        local clear = runStonePass(0, speed, stepMs, stripLength, scenario)
        local rocky = runStonePass(level, speed, stepMs, stripLength, scenario)
        for _, id in ipairs(componentIds) do
            rocky[id].wear = rocky[id].wear - clear[id].wear
            check(rocky[id].wear > 0, id .. " accumulates extra wear on stones")
            check(rocky[id].stress > 0, id .. " accumulates attributed stress on stones")
            near(rocky[id].totalStress - clear[id].totalStress, rocky[id].stress,
                id .. " adds the stone contribution to accumulated stress")
        end
        return rocky
    end

    local reference = stoneDeltas(3, 14.4, 250, 100)
    local function expectSameExposure(actual, context)
        for _, id in ipairs(componentIds) do
            for _, metric in ipairs({"wear", "stress"}) do
                local ratio = actual[id][metric] / reference[id][metric]
                check(math.abs(ratio - 1) < 0.01,
                    string.format("%s %s at %s: %.3f of the same stone exposure", id, metric, context, ratio))
            end
        end
    end
    for _, stepMs in ipairs({100, 250, 1000}) do
        expectSameExposure(stoneDeltas(3, 14.4, stepMs, 20), stepMs .. " ms in shorter strips")
    end
    -- Each four-metre tick spans two one-metre strips and two clean metres.
    expectSameExposure(stoneDeltas(3, 14.4, 1000, 1), "multiple stone strips per sample")
    expectSameExposure(stoneDeltas(3, 14.4, 200, 1, "offset"), "offset strips with partial metres")
    runStonePass(3, 14.4, 1000, 1, "mixed")
    expectSameExposure(stoneDeltas(3, 14.4, 5000, 100), "bounded sampling after a long tick")
    check(reference.seedOpeners.stress > reference.seedRowUnits.stress
        and reference.seedRowUnits.stress > reference.implementToolBearings.stress,
        "direct opener impacts transfer less stress to linkages and bearings")
    expectSameExposure(stoneDeltas(3, 14.4, 250, 100, "raised"), "resuming after lifting")
    expectSameExposure(stoneDeltas(3, 14.4, 250, 100, "disabled stones"), "resuming after disabled stones")
    expectSameExposure(stoneDeltas(3, 14.4, 250, 100, "disabled factor"), "resuming after disabled factor")

    local smallStones = stoneDeltas(1, 14.4, 250, 100)
    local mediumStones = stoneDeltas(2, 14.4, 250, 100)
    local slower = stoneDeltas(3, 7.2, 250, 100)
    for _, id in ipairs(componentIds) do
        for _, metric in ipairs({"wear", "stress"}) do
            check(smallStones[id][metric] < mediumStones[id][metric]
                and mediumStones[id][metric] < reference[id][metric], id .. " " .. metric .. " rises with stone level")
            check(slower[id][metric] < reference[id][metric], id .. " " .. metric .. " rises with speed")
        end
    end

    ADS_Config.MAIN.UPDATE_DELAY = updateDelay
    stoneConfig.ENABLED = stoneImpactEnabled
    getDensityAtWorldPos = readDensity
    FSDensityMapUtil.getFieldDataAtWorldPosition = readField
end

resetWorld(50000)
local dbgRefNode = {}
local dbgDirNode = {}
nodeTranslations[dbgRefNode] = { 10, 0, 20 }
nodeTranslations[dbgDirNode] = { 10, 0, 20 }
nodeDirections[dbgDirNode] = { 0, 0, 1 }
fieldDataByCoord[coordKey(10, 21)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
fieldDataByCoord[coordKey(10, 20)] = { isOnField = true, groundType = FieldGroundType.STUBBLE_TILLAGE }
mockWetness = 0.35
setStoneSettings(true, true)
local rad5 = math.rad(5)
densityMapValues[202] = {
    [coordKey(10, 21)] = 4,
    [coordKey(10 + math.sin(rad5), 20 + math.cos(rad5))] = 4
} -- fallback 1.0m ahead: stoneLevel = 3, stoneMask = true

local dbgArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = dbgRefNode },
    mockActive = true,
    lastProcessingTime = 0
}
local dbgImpl = makeImplementVehicle({
    uniqueId = "dbg_cultivator_ctx",
    name = "Debug CultiMax 400",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 12.0,
    useGetRawSpeedLimit = true,
    rawSpeedLimitValue = 15.0,
    powerMultiplierValue = 0.75,
    hasGetDoConsumePtoPower = true,
    doConsumePtoPower = true,
    spec_workArea = { workAreas = { dbgArea } },
    spec_cultivator = { directionNode = dbgDirNode, useDeepMode = true },
    spec_powerConsumer = { maxForce = 40.0 },
    spec_powerTakeOffs = { inputPowerTakeOffs = { { inputNode = 1 } } }
})
spawnAndRegister(dbgImpl)

-- Tick 1 initializes heading; Tick 2 rotates heading by 5 deg in 0.5 s -> 10.0 deg/s (3.0 deg/m at 12 km/h, R=19.1m).
dbgArea.lastProcessingTime = missionTime + 250
tickImplementDirect(dbgImpl, 250)
nodeDirections[dbgDirNode] = { math.sin(rad5), 0, math.cos(rad5) }
dbgArea.lastProcessingTime = missionTime + 500
tickImplementDirect(dbgImpl, 500)

local snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
check(snap ~= nil, "getDebugSnapshot returns snapshot")
near(snap.rawSpeedLimitKmh, 15.0, "snapshot.rawSpeedLimitKmh")
near(snap.speedRatio, 0.80, "snapshot.speedRatio")
equal(snap.tillageDepthMode, "deep", "snapshot.tillageDepthMode")
near(snap.maxForce, 40.0, "snapshot.maxForce")
near(snap.powerMultiplier, 0.75, "snapshot.powerMultiplier")
near(snap.effectiveDraftForce, 30.0, "snapshot.effectiveDraftForce")
equal(snap.groundType, FieldGroundType.STUBBLE_TILLAGE, "snapshot.groundType")
equal(snap.groundTypeName, "STUBBLE_TILLAGE", "snapshot.groundTypeName")
near(snap.groundWetness, 0.35, "snapshot.groundWetness")
equal(snap.stonesEnabled, true, "snapshot.stonesEnabled")
equal(snap.stoneLevel, 3, "snapshot.stoneLevel")
equal(snap.stoneMask, true, "snapshot.stoneMask")
near(snap.yawRateDegPerSec, 10.0, "snapshot.yawRateDegPerSec")
near(snap.signedYawRateDegPerSec, 10.0, "snapshot.signedYawRateDegPerSec")
near(snap.turnCurvatureDegPerM, 3.0, "snapshot.turnCurvatureDegPerM")
near(snap.turnRadiusM, 57.2957795 / 3.0, "snapshot.turnRadiusM")
equal(snap.workAreaOffsetX, 0, "snapshot.workAreaOffsetX")
equal(snap.turnDirectionRelation, "sym", "snapshot.turnDirectionRelation")
equal(snap.isPtoActive, true, "snapshot.isPtoActive")
do
    local entries = entriesById(snap.factors)
    for _, expected in ipairs({
        {"implementStoneImpact", "STN", 0.80},
        {"implementTurnInSoil", "TRN", ((3.0 - 1.6) / (6.0 - 1.6)) ^ 2},
        {"implementWetSoil", "WET", ((0.35 - 0.20) / 0.80) ^ 2},
        {"implementFrozenSoil", "FRZ", 0},
        {"implementHardSurfaceDrag", "PAV", 0},
        {"implementVibration", "VIB", 0},
        {"implementReverseWork", "REV", 0}
    }) do
        local entry = entries[expected[1]]
        equal(entry.abbreviation, expected[2], "snapshot abbreviation for " .. entry.id)
        near(entry.intensity, expected[3], "snapshot intensity for " .. entry.id)
    end
end
equal(snap.hasHardSurfaceContact, false, "snapshot.hasHardSurfaceContact on field")
equal(snap.surfaceType, "field", "snapshot.surfaceType on field")
equal(snap.capabilities.hasSoilTools, true, "snapshot.capabilities.hasSoilTools on cultivator")
equal(snap.capabilities.isStonePicker, false, "snapshot.capabilities.isStonePicker on cultivator")
near(snap.ambientTemperature, 15.0, "snapshot.ambientTemperature")

-- Render through ADS_DebugPanel.drawActiveVehicleHUD and verify ADS ctx: line + IMPLEMENT FACTORS.
local savedConsumables = ADS_Consumables
local savedVehiclePerf = ADS_VehiclePerformance
local savedGetSimulationUpdateMode = AdvancedDamageSystem.getSimulationUpdateMode
local savedI18n = g_i18n
local savedGetTextWidth = getTextWidth
local savedRenderText = renderText
local savedSetTextAlignment = setTextAlignment
local savedSetTextVerticalAlignment = setTextVerticalAlignment
local savedSetTextBold = setTextBold
local savedSetTextColor = setTextColor
local savedDrawFilledRect = drawFilledRect
local savedRenderTextConst = RenderText
local savedDebugConfig = ADS_Config.DEBUG
local savedMasterUser = g_currentMission.isMasterUser
local savedInput = Input

local renderedTexts = {}
RenderText = { ALIGN_LEFT = 0, VERTICAL_ALIGN_TOP = 0 }
getTextWidth = function(size, text) return size * #(tostring(text or "")) * 0.5 end
setTextAlignment = noop
setTextVerticalAlignment = noop
setTextBold = noop
setTextColor = noop
drawFilledRect = noop
renderText = function(_, _, _, text)
    table.insert(renderedTexts, tostring(text or ""))
end
g_i18n = {
    getText = function(_, key)
        if key == "ads_debug_update_interval" then return "%s | %d ms" end
        if key == "ads_debug_update_waiting" then return "waiting %ds" end
        return tostring(key)
    end,
    hasText = function() return false end
}
ADS_Consumables = { getLowestSupportedLubricationLevel = function() return 1.0 end }
ADS_VehiclePerformance = { RUNTIME_STATE_DEFINITIONS = {}, EffectRegistry = {} }
AdvancedDamageSystem.getSimulationUpdateMode = function() return "active", 250, 0 end
ADS_Config.DEBUG = true
g_currentMission.isMasterUser = true
Input = { MOUSE_BUTTON_LEFT = 1, MOUSE_BUTTON_RIGHT = 3 }

local function containsExactLine(lines, target)
    for _, line in ipairs(lines) do
        if line == target then
            return true
        end
    end
    return false
end

local function containsPrefixLine(lines, prefix)
    for _, line in ipairs(lines) do
        if string.sub(line, 1, #prefix) == prefix then
            return true
        end
    end
    return false
end

local function containsSubstringLine(lines, substr)
    for _, line in ipairs(lines) do
        if string.find(line, substr, 1, true) ~= nil then
            return true
        end
    end
    return false
end

local hudTractor = {
    isServer = true,
    getFullName = function() return "HUD Host Tractor" end,
    getMotor = function() return {} end,
    getIsAIActive = function() return false end,
    getOperatingTime = function() return 0 end,
    getFormattedOperatingTime = function() return 0 end,
    spec_AdvancedDamageSystem = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        adsVehicleCapabilities = {},
        fluidCapacities = { motorOilLiters = 10, transmissionHydraulicOilLiters = 20, coolantLiters = 10 },
        consumables = {
            motorOil = { level = 1, quality = 1 },
            transmissionHydraulicOil = { level = 1, quality = 1 },
            coolant = { level = 1, quality = 1, tier = "ORIGINAL" },
            oilFilter = { clogging = 0 },
            airFilter = { clogging = 0, permanentClogging = 0 },
            transmissionHydraulicOilFilter = { clogging = 0 },
            fuelFilter = { clogging = 0 },
            battery = { tier = "ORIGINAL", health = 1 }
        },
        activeBreakdowns = {},
        components = {},
        implements = {
            { name = "Debug CultiMax 400", mass = 1200, jointTypeId = 1 }
        },
        implementObjects = { dbgImpl }
    }
}
local mockHud = {
    vehicle = hudTractor,
    text = { normalSize = 0.014 },
    activeVehicleDebugPanel = { x = 0.1, y = 0.05, width = 0.6, padding = 0.01, lineHeight = 0.015, isVisible = true },
    activeVehicleDebugCache = { refreshIntervalMs = 100, lastUpdateTime = -math.huge },
    debugMouse = { cursorActive = true },
    debugSectionStates = {
        overview = false, clogging = false, factors = false, components = false,
        consumables = false, temperature = false, drivetrain = false, hydraulics = false,
        electrical = false, implements = true, service = false, states = false,
        effects = false, aiCruise = false
    }
}

ADS_DebugPanel.drawActiveVehicleHUD(mockHud)

local expectedCtxLine = "  ADS ctx: lim=15 r=0.80 | F=30.0/40.0 | d=deep | soil=STUBBLE_TILLAGE wet=0.35 stn=3(m=1) | yaw=10.0 curv=3.0(sym) | pto=1 | fac=STN=80%, TRN=10%, ENT=36%, WET=4%"
check(containsExactLine(renderedTexts, expectedCtxLine),
    "ADS_DebugPanel renders expected ADS ctx line with fac=STN=80%, TRN=10%: " .. expectedCtxLine)
check(not containsPrefixLine(renderedTexts, "Inputs: mode=WORK_CONTACT"),
    "Implements section no longer renders Inputs factor block when factors section is collapsed")

-- Expand Factors section: implement factors appear as a collapsible subsection (collapsed by default).
mockHud.debugSectionStates.factors = true
mockHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
mockHud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)

check(containsSubstringLine(renderedTexts, "[-] HUD Host Tractor (Vehicle |"),
    "Factors renders default-expanded head vehicle subsection")
check(containsSubstringLine(renderedTexts, "[+] Debug CultiMax 400 (Implement | WORK_CONTACT |"),
    "Factors renders collapsed implement subsection header by default")
check(not containsPrefixLine(renderedTexts, "Inputs: mode=WORK_CONTACT"),
    "Collapsed implement factor subsection hides Inputs until expanded")

local implFactorsSubBtn = nil
for _, btn in ipairs(mockHud.activeVehicleDebugCache.buttons or {}) do
    if btn.id == "factors:impl:dbg_cultivator_ctx" then
        implFactorsSubBtn = btn
        break
    end
end
check(implFactorsSubBtn ~= nil, "Factors registers collapsible subsection button for dbg_cultivator_ctx")

local subClickX = implFactorsSubBtn.x + implFactorsSubBtn.width * 0.5
local subClickY = implFactorsSubBtn.y + implFactorsSubBtn.height * 0.5
ADS_DebugPanel.onMouseEvent(mockHud, subClickX, subClickY, true, false, Input.MOUSE_BUTTON_LEFT)
ADS_DebugPanel.onMouseEvent(mockHud, subClickX, subClickY, false, true, Input.MOUSE_BUTTON_LEFT)
equal(mockHud.debugSectionStates["factors:impl:dbg_cultivator_ctx"], true,
    "clicking implement factors subsection button expands it")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)

check(containsSubstringLine(renderedTexts, "[-] Debug CultiMax 400 (Implement | WORK_CONTACT |"),
    "expanded implement factors subsection flips toggle marker to [-]")
check(containsPrefixLine(renderedTexts, "Inputs: mode=WORK_CONTACT"),
    "ADS_DebugPanel renders Inputs: mode=... line inside expanded Factors implement subsection")
check(containsSubstringLine(renderedTexts, "soil=STUBBLE_TILLAGE surf=field | wet=0.35 T=15.0C"),
    "ADS_DebugPanel Inputs line renders soil=STUBBLE_TILLAGE surf=field | wet=0.35 T=15.0C")
check(containsSubstringLine(renderedTexts, "curv=3.0/m R=19.1m sym(0.00)"),
    "ADS_DebugPanel Inputs line renders curv=3.0/m R=19.1m sym(0.00)")
check(containsExactLine(renderedTexts, "Stone Impact"),
    "ADS_DebugPanel renders Stone Impact label")
check(containsExactLine(renderedTexts, "80.0%"),
    "ADS_DebugPanel renders 80.0% intensity")
check(containsExactLine(renderedTexts, "Turn in Soil"),
    "ADS_DebugPanel renders Turn in Soil label")
check(containsExactLine(renderedTexts, "10.1%"),
    "ADS_DebugPanel renders 10.1% intensity for Turn in Soil")
check(containsExactLine(renderedTexts, "0.0%"), "ADS_DebugPanel renders applicable factors at zero")
check(not containsExactLine(renderedTexts, "Joint grease"), "ADS_DebugPanel hides grease with no applicable point")
check(containsExactLine(renderedTexts, "Click an implement factor to show its detailed formula"),
    "ADS_DebugPanel renders unselected implement factor prompt")

local implFactorBtn = nil
local turnFactorBtn = nil
for _, btn in ipairs(mockHud.activeVehicleDebugCache.buttons or {}) do
    if btn.kind == "implementFactor" then
        if btn.implementFactorKey == "dbg_cultivator_ctx:implementStoneImpact" then
            implFactorBtn = btn
        elseif btn.implementFactorKey == "dbg_cultivator_ctx:implementTurnInSoil" then
            turnFactorBtn = btn
        end
    end
end
check(implFactorBtn ~= nil, "ADS_DebugPanel registers an implementFactor button for implementStoneImpact")
check(turnFactorBtn ~= nil, "ADS_DebugPanel registers an implementFactor button for implementTurnInSoil")

-- Simulate mouse click on the registered implementStoneImpact button to select it.
local clickX = implFactorBtn.x + implFactorBtn.width * 0.5
local clickY = implFactorBtn.y + implFactorBtn.height * 0.5
ADS_DebugPanel.onMouseEvent(mockHud, clickX, clickY, true, false, Input.MOUSE_BUTTON_LEFT)
ADS_DebugPanel.onMouseEvent(mockHud, clickX, clickY, false, true, Input.MOUSE_BUTTON_LEFT)
equal(mockHud.debugSelectedImplementFactorKey, "dbg_cultivator_ctx:implementStoneImpact",
    "clicking implementFactor button sets debugSelectedImplementFactorKey")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
local expectedDetailLine = "Stone Impact | Event I = weight(lvl: 0/0.25/0.60/1.00) * clamp(spd / 15, 0, 1) | inputs: last lvl=3 spd=12.0/15 I0.80 (#1); events 0 | now work=1 stonesOn=1 lvl=3 mask=1 | result: 80.0% (peak)"
check(containsExactLine(renderedTexts, expectedDetailLine),
    "selected implementFactor renders detailed formula line: " .. expectedDetailLine)

-- Click Turn in Soil button to expand its formula footer.
local trnClickX = turnFactorBtn.x + turnFactorBtn.width * 0.5
local trnClickY = turnFactorBtn.y + turnFactorBtn.height * 0.5
ADS_DebugPanel.onMouseEvent(mockHud, trnClickX, trnClickY, true, false, Input.MOUSE_BUTTON_LEFT)
ADS_DebugPanel.onMouseEvent(mockHud, trnClickX, trnClickY, false, true, Input.MOUSE_BUTTON_LEFT)
equal(mockHud.debugSelectedImplementFactorKey, "dbg_cultivator_ctx:implementTurnInSoil",
    "clicking Turn in Soil button sets debugSelectedImplementFactorKey")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
local expectedTrnDetailLine = "Turn in Soil | quadraticAbove(curv, 1.6, 6.0) * depthK * dirK * (0.70 + 0.30 * clamp(spd / 12, 0, 1)) | inputs: work=1 curv=3.00/m R=19.1m depth=deep dir=sym(off=0.00) spd=12.0 | result: 10.1%"
check(containsExactLine(renderedTexts, expectedTrnDetailLine),
    "selected Turn in Soil renders detailed formula line: " .. expectedTrnDetailLine)

-- Verify the selected event shows a held peak without an hourly extrapolation.
mockHud.debugSelectedImplementFactorKey = "dbg_cultivator_ctx:implementEntryShock"
mockHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
mockHud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
check(containsSubstringLine(renderedTexts, "result: 36.0% (peak)"), "entry detail marks held peak")
for _, line in ipairs(renderedTexts) do
    if string.find(line, "Soil Entry Shock |", 1, true) ~= nil then
        check(string.find(line, "%/h", 1, true) == nil, "entry detail has no hourly rate")
    end
end

-- Verify fac=none once continuous factors and the event peak are zero.
densityMapValues[202] = {}
mockWetness = 0
dbgArea.lastProcessingTime = missionTime + 3000
tickImplementDirect(dbgImpl, 3000)
mockHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
mockHud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
local expectedZeroCtxLine = "  ADS ctx: lim=15 r=0.80 | F=30.0/40.0 | d=deep | soil=STUBBLE_TILLAGE wet=0.00 stn=0(m=0) | yaw=0.0 curv=0.0(sym) | pto=1 | fac=none"
check(containsExactLine(renderedTexts, expectedZeroCtxLine),
    "ADS_DebugPanel renders fac=none when implement factors == 0")

-- Back up without any active or recently processed work area. Check the real
-- snapshot and click the independent factor in the existing HUD.
do
    dbgImpl.movingDirection = -1
    dbgArea.mockActive, dbgArea.lastProcessingTime = false, 0
    dbgArea.groundReferenceNode.isActive = true
    tickImplementDirect(dbgImpl, 250)
    check(not dbgImpl.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact,
        "debug implement has no productive contact in reverse")
    local entry = entriesById(AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl).factors).implementReverseWork
    near(entry.intensity, 0.64, "snapshot shows reverse intensity at 12 km/h")
    mockHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
    mockHud.activeVehicleDebugCache.commands = nil
    renderedTexts = {}
    ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
    check(containsExactLine(renderedTexts, "Reverse Work"), "panel renders Reverse Work label")
    check(containsSubstringLine(renderedTexts, "fac=REV=64%"), "compact context also renders REV from the snapshot")
    local reverseButton
    for _, btn in ipairs(mockHud.activeVehicleDebugCache.buttons or {}) do
        if btn.implementFactorKey == "dbg_cultivator_ctx:implementReverseWork" then reverseButton = btn end
    end
    check(reverseButton ~= nil, "Reverse Work has a selectable diagnostics row")
    local x = reverseButton.x + reverseButton.width * 0.5
    local y = reverseButton.y + reverseButton.height * 0.5
    ADS_DebugPanel.onMouseEvent(mockHud, x, y, true, false, Input.MOUSE_BUTTON_LEFT)
    ADS_DebugPanel.onMouseEvent(mockHud, x, y, false, true, Input.MOUSE_BUTTON_LEFT)
    renderedTexts = {}
    ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
    check(containsExactLine(renderedTexts, "Reverse Work | " .. entry.formula
        .. " | inputs: app=1 reverse=1 lowered=1 contact=1 spd=12.0/15.0 km/h | result: 64.0%"),
        "panel renders Reverse Work formula, inputs and result")
end

-- The real hydraulic pressure query must distinguish the seeder motor from
-- other motors and from cylinder work on the same object.
do
    local savedHydraulic = ADS_Hydraulic
    ADS_Hydraulic = nil
    dofile("scripts/core/ADS_Hydraulic.lua")
    local functions = ADS_Hydraulic.FUNCTIONS
    local hydraulicState = {isRunning = true, relief = 200, viscosityRatio = 1, oilTemperature = 60}
    local carrier = {
        spec_motorized = {},
        spec_AdvancedDamageSystem = {
            hydraulicState = hydraulicState,
            factorFrame = {values = {coldHydraulicOil = 1, hydraulicOverheat = 1}}
        }
    }
    local function makeSeeder(id, fan, meter)
        local seeder = spawnAndRegister(makeImplementVehicle({
            uniqueId = id, name = id, attacherVehicle = carrier, rootVehicle = carrier,
            spec_sowingMachine = {},
            spec_workArea = {workAreas = {{type = WorkAreaType.SOWINGMACHINE, requiresGroundContact = true}}}
        }))
        local build = seeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding
        build.fanDrive, build.meterDrive = fan, meter
        ADS_ImplementState.updateHitchContext(seeder)
        return seeder
    end
    local fanSeeder = makeSeeder("debug_hydraulic_fan", "hydraulic", "electric")
    local meterSeeder = makeSeeder("debug_hydraulic_meter", "none", "hydraulic")
    local mechanicalSeeder = makeSeeder("debug_mechanical_seeder", "mechanical", "mechanical")
    local electricSeeder = makeSeeder("debug_electric_seeder", "none", "electric")
    local noMotorSeeder = makeSeeder("debug_no_motor_seeder", "none", "none")
    local cylinders = dbgImpl
    cylinders.attacherVehicle, cylinders.rootVehicle = carrier, carrier
    cylinders.spec_AdvancedDamageSystemImplement.implementCapabilities.hasHydraulicCylinders = true
    ADS_ImplementState.updateHitchContext(cylinders)
    local motor = {object = fanSeeder, functionId = functions.MOTOR, required = 80}
    hydraulicState.consumers = {
        motor,
        {object = fanSeeder, functionId = functions.CYLINDERS, required = 180},
        {object = meterSeeder, functionId = functions.MOTOR, required = 120},
        {object = cylinders, functionId = functions.CYLINDERS, required = 200}
    }
    local function sample(implement, inactive)
        ADS_Factors.updateImplement(implement, 250, inactive)
        return entriesById(AdvancedDamageSystemImplement.getDebugSnapshot(implement).factors)
    end
    for _, implement in ipairs({mechanicalSeeder, electricSeeder, noMotorSeeder, cylinders}) do
        local entries = sample(implement)
        equal(entries.coldHydraulicOil, nil, implement.uniqueId .. " has no cold oil diagnostic")
        equal(entries.hydraulicOverheat, nil, implement.uniqueId .. " has no hot oil diagnostic")
    end
    for _, implement in ipairs({fanSeeder, meterSeeder}) do
        local entries = sample(implement)
        equal(entries.coldHydraulicOil.intensity, 0, implement.uniqueId .. " shows cold oil at zero")
        equal(entries.hydraulicOverheat.intensity, 0, implement.uniqueId .. " shows hot oil at zero")
    end

    hydraulicState.viscosityRatio, hydraulicState.oilTemperature = 12, 0
    local entries = sample(fanSeeder)
    near(entries.coldHydraulicOil.intensity, 0.4, "cold oil uses only this fan's pressure")
    equal(entries.coldHydraulicOil.diagnostic, "V12.0 x P0.40", "cold oil shows scoped inputs")
    near(sample(meterSeeder).coldHydraulicOil.intensity, 0.6, "meter has its own motor pressure")
    carrier.getIsAIActive = function() return true end
    equal(sample(fanSeeder).coldHydraulicOil.intensity, 0, "carrier automation exempts cold oil")
    carrier.getIsAIActive = nil
    motor.isActive = false
    equal(sample(fanSeeder).coldHydraulicOil.intensity, 0, "the same seeder's cylinders cannot stand in for an idle motor")
    motor.isActive = true

    hydraulicState.viscosityRatio, hydraulicState.oilTemperature = 1, 100
    hydraulicState.hasOwnOilTemperature = true
    entries = sample(fanSeeder)
    near(entries.hydraulicOverheat.intensity, 0.4, "hot oil uses this fan's pressure and the separate circuit limits")
    equal(entries.hydraulicOverheat.diagnostic, "T100s x P0.40", "hot oil shows scoped inputs")
    near(sample(meterSeeder).hydraulicOverheat.intensity, 0.6, "hot oil uses this meter's pressure")
    near(sample(fanSeeder, true).hydraulicOverheat.intensity, 0, "inactive tick clears diagnostic values")
    hydraulicState.isRunning = false
    equal(sample(fanSeeder).hydraulicOverheat.intensity, 0, "stopped carrier has no hot oil factor")
    carrier.spec_AdvancedDamageSystem.hydraulicState = nil
    equal(sample(fanSeeder).hydraulicOverheat.intensity, 0, "no tractor aggregate fallback without hydraulic state")
    carrier.spec_AdvancedDamageSystem.hydraulicState = hydraulicState
    hydraulicState.isRunning = true
    fanSeeder.attacherVehicle, fanSeeder.rootVehicle = nil, nil
    ADS_ImplementState.updateHitchContext(fanSeeder)
    equal(sample(fanSeeder).hydraulicOverheat.intensity, 0, "detached seeder has no carrier oil heat")
    fanSeeder.attacherVehicle, fanSeeder.rootVehicle = carrier, carrier
    ADS_ImplementState.updateHitchContext(fanSeeder)
    sample(fanSeeder)

    -- Open only the implement's subsection so tractor factors cannot satisfy
    -- the label or intensity checks.
    ADS_Hydraulic = savedHydraulic
    hudTractor.spec_AdvancedDamageSystem.implements = {{name = fanSeeder.name}}
    hudTractor.spec_AdvancedDamageSystem.implementObjects = {fanSeeder}
    mockHud.debugSectionStates["factors:vehicle"] = false
    mockHud.debugSectionStates["factors:impl:" .. fanSeeder.uniqueId] = true
    mockHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
    mockHud.activeVehicleDebugCache.commands = nil
    renderedTexts = {}
    ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
    local keys = {}
    for _, button in ipairs(mockHud.activeVehicleDebugCache.buttons or {}) do
        if button.implementFactorKey then keys[button.implementFactorKey] = true end
    end
    check(keys[fanSeeder.uniqueId .. ":coldHydraulicOil"], "panel has seeder cold oil row at zero")
    check(keys[fanSeeder.uniqueId .. ":hydraulicOverheat"], "panel has seeder hot oil row")
    check(containsExactLine(renderedTexts, "Cold hydraulic oil"), "panel renders cold oil label")
    check(containsExactLine(renderedTexts, "Hydraulic oil heat"), "panel renders hot oil label")
    check(containsExactLine(renderedTexts, "40.0%"), "panel renders scoped hot oil intensity")
end

ADS_Config.DEBUG = savedDebugConfig
g_currentMission.isMasterUser = savedMasterUser
Input = savedInput
ADS_Consumables = savedConsumables
ADS_VehiclePerformance = savedVehiclePerf
AdvancedDamageSystem.getSimulationUpdateMode = savedGetSimulationUpdateMode
g_i18n = savedI18n
getTextWidth = savedGetTextWidth
renderText = savedRenderText
setTextAlignment = savedSetTextAlignment
setTextVerticalAlignment = savedSetTextVerticalAlignment
setTextBold = savedSetTextBold
setTextColor = savedSetTextColor
drawFilledRect = savedDrawFilledRect
RenderText = savedRenderTextConst

print("ADS_ImplementStateAndFactorsTest: " .. checks .. " checks passed")

-- Implement lubrication drying/washout simulation, grease-type scaling, XML save/load
-- (including legacy backward compatibility), network stream sync, grease-deficit factors,
-- and component wear impact across tillage and seeding profiles.
-- Run: python tests/run_tests.py ADS_ImplementLubricationSimTest.lua

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function check(condition, message)
    checks = checks + 1
    assert(condition, tostring(message))
end
local function near(actual, expected, message, eps)
    checks = checks + 1
    local tol = eps or 0.0001
    assert(math.abs((tonumber(actual) or 0) - expected) <= tol,
        tostring(message) .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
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

SpecializationUtil = {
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
    JOINTTYPE_FRONTLOADER = 4,
    JOINTTYPE_ATTACHABLEFRONTLOADER = 5
}
WorkAreaType = {
    AUXILIARY = 1,
    PLOW = 2,
    PLOW_SHARE = 3,
    CULTIVATOR = 4,
    SOWINGMACHINE = 5,
    WEEDER = 6,
    STONEPICKER = 7,
    ROLLER = 8
}
Trailer = { TIPSTATE_CLOSED = 0, TIPSTATE_OPENING = 1, TIPSTATE_OPEN = 2, TIPSTATE_CLOSING = 3 }
VehiclePropertyState = { NONE = 0, OWNED = 1, LEASED = 2, MISSION = 3, SHOP_CONFIG = 4 }
FarmManager = { SPECTATOR_FARM_ID = 15 }
g_farmManager = {
    getFarmById = function(_, farmId)
        if farmId == 1 then return { farmId = 1 } end
        return nil
    end
}
WeatherType = { SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4 }
WheelContactType = { NONE = 0, GROUND = 1, GROUND_HEIGHT = 2, OBJECT = 3 }
MotorState = { OFF = 0, STARTING = 1, ON = 2, TURNING_OFF = 3 }
StoreSpecies = { VEHICLE = 1 }
XMLValueType = { BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string" }
XMLFile = { loadIfExists = function() return nil end }

local storeItemsByXml = {}
g_specializationManager = {
    addSpecialization = noop,
    getSpecializationObjectByName = function() return nil end
}
g_storeManager = {
    addSpecType = noop,
    specTypes = {},
    getItemByXMLFilename = function(_, filename) return storeItemsByXml[filename] end
}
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
g_i18n = {
    hasText = function() return false end,
    getText = function(_, key) return key end
}

ADS_Canisters = {
    installShopHooks = noop, updateFillTypeWarning = noop, updatePendingParkStates = noop,
    updateGroundRescueServer = noop, resetFillTypeAvailability = noop, releaseAssets = noop, resetPendingParkStates = noop
}
adsHandTools = { installToolBoxColorHooks = noop }
ADS_ObjectStorage = { installHooks = noop }
ADS_Cables = { update = noop, deleteAll = noop }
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
ADS_Hydraulic = { getHydraulicAnimations = function() return nil end }
ADS_VehicleProfile = {
    getVehicleStoreItem = function(vehicle)
        return vehicle ~= nil and storeItemsByXml[vehicle.configFileName] or nil
    end,
    getBrandReliability = function(vehicle)
        return (vehicle ~= nil and vehicle.mockReliability) or 1.0,
               (vehicle ~= nil and vehicle.mockMaintainability) or 1.0
    end,
    getOwnMassTons = function(vehicle)
        return vehicle ~= nil and vehicle.mockMassTons or 8.0
    end,
    getTransmissionType = function() return 1 end
}

ADS_VehicleProfile.getGreaseMassTons = ADS_VehicleProfile.getOwnMassTons

g_terrainNode = 1
local mockWetness = 0
local mockTemperature = 15
local mockTerrainDepth = 0.5
local mockWeatherType = WeatherType.SUN
local mockIsOnField = true
local missionTime = 10000
local vehiclesByUniqueId = {}

getTerrainAttributesAtWorldPos = function() return 0, 0, 0, mockTerrainDepth end
getName = function(node) return type(node) == "table" and node.name or "node" end
getParent = function() return 0 end
getVisibility = function() return true end
FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function()
        return mockIsOnField, 0, mockIsOnField and 1 or 0
    end
}
FieldDensityMap = { GROUND_TYPE = 1 }
FieldGroundType = { NONE = 0, STUBBLE_TILLAGE = 1, getTypeByValue = function(v) return v end }
getDensityAtWorldPos = function() return 0 end
getWorldTranslation = function() return 0, 0, 0 end
localToWorld = function(_, x, y, z) return x or 0, y or 0, z or 0 end
localDirectionToWorld = function(node)
    if type(node) == "table" and node.dir ~= nil then
        return node.dir[1], node.dir[2], node.dir[3]
    end
    return 0, 0, 1
end
worldToLocal = function(_, x, y, z) return x or 0, y or 0, z or 0 end
getIsSleeping = function() return false end

g_currentMission = {
    time = missionTime,
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    vehicleSystem = { getVehicleByUniqueId = function(_, id) return vehiclesByUniqueId[id] end },
    missionInfo = { stonesEnabled = false },
    fieldGroundSystem = { getDensityMapData = function() return 101, 0, 4 end },
    stoneSystem = { getMapHasStones = function() return false end, getDensityMapData = function() return nil, 0, 0 end },
    environment = {
        daysPerPeriod = 1, currentDayInPeriod = 1, currentYear = 1, currentPeriod = 1, dayTime = 43200000,
        weather = {
            getCurrentWeatherType = function() return mockWeatherType end,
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
    STATES = { EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad", TERRIBLE = "terrible", UNKNOWN = "unknown" },
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    PART_TYPES = { OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM" },
    WORKSHOP = { DEALER = "dealer" },
    TRANSMISSION_TYPES = { MANUAL = 1, MANUAL_POWERSHIFT = 2, POWERSHIFT = 3, AUTOMATIC = 4, VARIABLE = 5 },
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        value = tonumber(value)
        if value == nil or value ~= value then value = fallback end
        if minValue ~= nil then value = math.max(value, minValue) end
        if maxValue ~= nil then value = math.min(value, maxValue) end
        return value
    end,
    getVehicleCapability = function() return false end,
    getHasCrawlerTracks = function() return false end
}

dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/ADS_Main.lua")

-- Headless vehicle factory without ADS_ServicePoints dependency: ADS_Consumables falls back
-- to implementCapabilities and spec_plow / spec_foldable cleanly.
local function setTime(t)
    missionTime = t
    g_currentMission.time = t
end

local function makeMemoryXml()
    local data = {}
    return {
        data = data,
        setValue = function(_, key, value) data[key] = value end,
        getValue = function(_, key, defaultValue)
            local v = data[key]
            if v == nil then return defaultValue end
            return v
        end
    }
end

local function makeStream()
    return { index = 0 }
end
streamWriteString = function(s, v) table.insert(s, { "string", tostring(v or "") }) end
streamReadString = function(s) s.index = s.index + 1; assert(s[s.index][1] == "string"); return s[s.index][2] end
streamWriteBool = function(s, v) table.insert(s, { "bool", v == true }); return v == true end
streamReadBool = function(s) s.index = s.index + 1; assert(s[s.index][1] == "bool"); return s[s.index][2] end
streamWriteUInt8 = function(s, v) table.insert(s, { "uint8", tonumber(v) or 0 }) end
streamReadUInt8 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "uint8"); return s[s.index][2] end
streamWriteFloat32 = function(s, v) table.insert(s, { "float32", tonumber(v) or 0 }) end
streamReadFloat32 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "float32"); return s[s.index][2] end

local function makeImplement(opts)
    opts = opts or {}
    local nextFlag = 1
    local workAreas = opts.workAreas or {
        { type = WorkAreaType.CULTIVATOR, requiresGroundContact = true, lastProcessingTime = 0 }
    }
    local v = {
        uniqueId = opts.uniqueId or "imp_lub_1",
        name = opts.name or "Test Implement",
        configFileName = opts.configFileName,
        typeName = opts.typeName,
        rootNode = opts.rootNode or { dir = { 0, 0, 1 } },
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isVehicleSaved = true,
        isRegistered = true,
        propertyState = VehiclePropertyState.OWNED,
        ownerFarmId = 1,
        operatingTime = opts.operatingTime or 0,
        mockReliability = opts.reliability or 1.0,
        mockMassTons = opts.massTons or 8.0,
        attacherVehicle = opts.attacherVehicle,
        rootVehicle = opts.rootVehicle,
        lowered = opts.lowered == true,
        speedTrue = opts.speedTrue or 0,
        rawSpeedLimitValue = opts.rawSpeedLimitValue or 12,
        powerMult = opts.powerMult or 0.6,
        onField = opts.onField ~= false,
        playingAnimations = opts.playingAnimations or {},
        dirtyCount = 0,
        lastRaisedFlag = 0,
        spec_workArea = { workAreas = workAreas },
        spec_foldable = opts.spec_foldable,
        spec_plow = opts.spec_plow,
        spec_cultivator = opts.spec_cultivator,
        spec_roller = opts.spec_roller,
        spec_powerConsumer = { maxForce = 40 },
        spec_speedRotatingParts = opts.spec_speedRotatingParts,
        spec_wheels = opts.spec_wheels,
        spec_attachable = opts.spec_attachable,
        spec_attacherJoints = opts.spec_attacherJoints,
        spec_cylindered = opts.spec_cylindered,
        spec_AdvancedDamageSystemImplement = {},
        getNextDirtyFlag = function() local f = nextFlag; nextFlag = nextFlag * 2; return f end,
        raiseDirtyFlags = function(self, flag) self.dirtyCount = self.dirtyCount + 1; self.lastRaisedFlag = flag end,
        getFullName = function(self) return self.name end,
        getName = function(self) return self.name end,
        getRootVehicle = function(self) return self.rootVehicle end,
        getAttacherVehicle = function(self) return self.attacherVehicle end,
        getIsLowered = function(self) return self.lowered end,
        getLastSpeed = function(self) return self.speedTrue end,
        getRawSpeedLimit = function(self) return self.rawSpeedLimitValue end,
        getPowerMultiplier = function(self) return self.powerMult end,
        getIsWorkAreaActive = function(self) return self.lowered end,
        getIsWorkAreaProcessing = function(self) return self.lowered and self.speedTrue > 0.5 end,
        getIsOnField = function(self) return self.onField end,
        getIsAnimationPlaying = function(self, name) return self.playingAnimations[name] == true end,
        getOwnerFarmId = function(self) return self.ownerFarmId end,
        getOperatingTime = function(self) return self.operatingTime or 0 end,
        getIsInShowroom = function() return false end,
        adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate,
        getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded,
        getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
        saveToXMLFile = AdvancedDamageSystemImplement.saveToXMLFile,
        onWriteStream = AdvancedDamageSystemImplement.onWriteStream,
        onReadStream = AdvancedDamageSystemImplement.onReadStream,
        onWriteUpdateStream = AdvancedDamageSystemImplement.onWriteUpdateStream,
        onReadUpdateStream = AdvancedDamageSystemImplement.onReadUpdateStream
    }
    if v.isServer then vehiclesByUniqueId[v.uniqueId] = v end
    AdvancedDamageSystemImplement.onLoad(v, opts.savegame)
    AdvancedDamageSystemImplement.onPostLoad(v, opts.savegame)
    return v
end

local function makeFoldableDiscHarrow(uniqueId, greaseTier)
    local impl = makeImplement({
        uniqueId = uniqueId,
        configFileName = "xml/discHarrow.xml",
        spec_cultivator = { useDeepMode = false, isSubsoiler = false },
        spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } },
        spec_speedRotatingParts = { speedRotatingParts = { { repr = 10 } } }
    })
    storeItemsByXml["xml/discHarrow.xml"] = { categoryName = "DISCHARROWS" }
    ADS_ImplementState.detectCapabilities(impl)
    if greaseTier ~= nil then
        ADS_Consumables.lubricatePoint(impl, "implementJointLubrication", greaseTier)
        ADS_Consumables.lubricatePoint(impl, "implementBearingLubrication", greaseTier)
    end
    return impl
end

local ONE_HOUR_MS = 3600000

-- ==========================================================
-- 1. IMPLEMENT JOINT LUBRICATION MODES & GREASE TYPES
-- ==========================================================

local tractor = { isServer = true, spec_motorized = {}, getIsOnField = function() return mockIsOnField end }

-- Parked calendar loss: open point washes out in rain, slows under roof.
local parkedRoof = makeFoldableDiscHarrow("imp_park_roof", "ORIGINAL")
local parkedOutside = makeFoldableDiscHarrow("imp_park_out", "ORIGINAL")
local parkedRain = makeFoldableDiscHarrow("imp_park_rain", "ORIGINAL")

ADS_Consumables.updateImplementLubricationPoints(parkedRoof, ONE_HOUR_MS, {
    inactive = true, parkedMonths = 1.0, isUnderRoof = true, weather = WeatherType.RAIN
})
ADS_Consumables.updateImplementLubricationPoints(parkedOutside, ONE_HOUR_MS, {
    inactive = true, parkedMonths = 1.0, isUnderRoof = false, weather = WeatherType.SUN
})
ADS_Consumables.updateImplementLubricationPoints(parkedRain, ONE_HOUR_MS, {
    inactive = true, parkedMonths = 1.0, isUnderRoof = false, weather = WeatherType.RAIN
})

local roofLossJoint = 1 - ADS_Consumables.getConsumableState(parkedRoof, "implementJointLubrication").level
local outLossJoint = 1 - ADS_Consumables.getConsumableState(parkedOutside, "implementJointLubrication").level
local rainLossJoint = 1 - ADS_Consumables.getConsumableState(parkedRain, "implementJointLubrication").level
near(roofLossJoint, 0.04, "parked joint under roof loses 4% per month")
near(outLossJoint, 0.12, "parked joint outside dry loses 12% per month")
-- With ORIGINAL (WATER=0.4): env = 1 + (3.0 - 1) * 0.4 = 1.8 -> 0.12 * 1.8 = 0.216
near(rainLossJoint, 0.12 * 1.8, "parked joint outside in rain loses 21.6% per month with ORIGINAL")

-- Sealed bearing point: parked rain does NOT wash it out (same as outside dry).
local outLossBearing = 1 - ADS_Consumables.getConsumableState(parkedOutside, "implementBearingLubrication").level
local rainLossBearing = 1 - ADS_Consumables.getConsumableState(parkedRain, "implementBearingLubrication").level
near(outLossBearing, 0.12, "parked bearing outside dry loses 12% per month")
near(rainLossBearing, 0.12, "parked bearing is sealed against parked rain washout")

-- Road vs field transport on joints; transport near-zero on bearings.
local roadImpl = makeFoldableDiscHarrow("imp_road", "ORIGINAL")
roadImpl.attacherVehicle = tractor
roadImpl.rootVehicle = tractor
roadImpl.speedTrue = 20
roadImpl.onField = false
mockIsOnField = false
mockWeatherType = WeatherType.SUN
mockWetness = 0
ADS_ImplementState.updateHitchContext(roadImpl)
ADS_ImplementState.updateOperatingState(roadImpl, missionTime)
equal(roadImpl.spec_AdvancedDamageSystemImplement.operatingState.operatingMode, "TRANSPORT", "road transport mode")
equal(roadImpl.spec_AdvancedDamageSystemImplement.operatingState.isOnField, false, "road transport is off-field")
ADS_Consumables.updateImplementLubricationPoints(roadImpl, ONE_HOUR_MS, {})

local fieldTransImpl = makeFoldableDiscHarrow("imp_field_trans", "ORIGINAL")
fieldTransImpl.attacherVehicle = tractor
fieldTransImpl.rootVehicle = tractor
fieldTransImpl.speedTrue = 15
fieldTransImpl.onField = true
mockIsOnField = true
ADS_ImplementState.updateHitchContext(fieldTransImpl)
ADS_ImplementState.updateOperatingState(fieldTransImpl, missionTime)
equal(fieldTransImpl.spec_AdvancedDamageSystemImplement.operatingState.isOnField, true, "field transport sets isOnField=true")
ADS_Consumables.updateImplementLubricationPoints(fieldTransImpl, ONE_HOUR_MS, {})

local roadJointLoss = 1 - ADS_Consumables.getConsumableState(roadImpl, "implementJointLubrication").level
local fieldTransJointLoss = 1 - ADS_Consumables.getConsumableState(fieldTransImpl, "implementJointLubrication").level
local transBearingLoss = 1 - ADS_Consumables.getConsumableState(roadImpl, "implementBearingLubrication").level
check(fieldTransJointLoss > roadJointLoss, "field transport wears joint grease faster than road transport")
near(transBearingLoss, 0.05 / 5.0, "raised transport barely consumes bearing grease")

-- Hydraulic folding peak on joints (3.5 * LOAD=0.6 = 2.1 -> 2.1 / 5 = 0.42/h).
local foldImpl = makeFoldableDiscHarrow("imp_fold", "ORIGINAL")
foldImpl.attacherVehicle = tractor
foldImpl.rootVehicle = tractor
foldImpl.playingAnimations = { fold = true }
ADS_ImplementState.updateHitchContext(foldImpl)
ADS_ImplementState.updateOperatingState(foldImpl, missionTime)
equal(foldImpl.spec_AdvancedDamageSystemImplement.operatingState.operatingMode, "HYDRAULIC_MOTION", "hydraulic folding mode")
ADS_Consumables.updateImplementLubricationPoints(foldImpl, ONE_HOUR_MS, {})
near(1 - ADS_Consumables.getConsumableState(foldImpl, "implementJointLubrication").level, 3.5 * 0.6 / 5.0,
    "folding motion applies MOVING peak scaled by LOAD factor")

-- Grease-type comparison in WORK_CONTACT (dry soil, straight line, nominal speed & load):
-- Joint: ORIGINAL < LIZARD < PREMIUM; Bearing: PREMIUM < LIZARD < ORIGINAL.
local function runDryWork(tier, seeding, profile, mode, curvature)
    local impl = makeFoldableDiscHarrow("imp_work_" .. tier, tier)
    impl.attacherVehicle = tractor
    impl.rootVehicle = tractor
    impl.lowered = true
    impl.speedTrue = 12
    impl.rawSpeedLimitValue = 12
    impl.powerMult = 0.6
    impl.onField = true
    mockIsOnField = true
    mockWeatherType = WeatherType.SUN
    mockWetness = 0
    ADS_ImplementState.updateHitchContext(impl)
    ADS_ImplementState.updateOperatingState(impl, missionTime)
    local spec = impl.spec_AdvancedDamageSystemImplement
    spec.implementCapabilities.seeding = seeding
    spec.implementCapabilities.tillageProfile = profile or spec.implementCapabilities.tillageProfile
    spec.operatingState.operatingMode = mode or spec.operatingState.operatingMode
    spec.operatingState.turnCurvatureDegPerM = curvature or 0
    ADS_Consumables.updateImplementLubricationPoints(impl, ONE_HOUR_MS, {})
    return 1 - ADS_Consumables.getConsumableState(impl, "implementJointLubrication").level,
           1 - ADS_Consumables.getConsumableState(impl, "implementBearingLubrication").level
end

local jOrig, bOrig = runDryWork("ORIGINAL")
local jLiz, bLiz = runDryWork("LIZARD")
local jPrem, bPrem = runDryWork("PREMIUM")
check(jOrig < jLiz and jLiz < jPrem, "joint grease life order: ORIGINAL > LIZARD > PREMIUM")
check(bPrem < bLiz and bLiz < bOrig, "bearing grease life order: PREMIUM > LIZARD > ORIGINAL")

-- Hold the load and speed constant and vary only the fitted seeding equipment.
do
    local drill = {meterDrive = "electric"}
    for profile, multiplier in pairs({none = 0.85, cultivator = 0.85, roller = 0.90, discHarrow = 0.95}) do
        local joint, bearing = runDryWork("LIZARD", drill, profile)
        near(joint, jLiz * 0.90, profile .. " drill working joint rate")
        near(bearing, bLiz * multiplier / 1.15, profile .. " drill bearing speed rate")
    end
    local kitJoint, kitBearing = runDryWork("LIZARD", {isCombined = true}, "discHarrow")
    near(kitJoint, jLiz, "seeding kit preserves host joint rate")
    near(kitBearing, bLiz, "seeding kit preserves host bearing rate")
    for _, mode in ipairs({"TRANSPORT", "HYDRAULIC_MOTION"}) do
        local joint, bearing = runDryWork("ORIGINAL", drill, "discHarrow", mode)
        local hostJoint, hostBearing = runDryWork("ORIGINAL", nil, "discHarrow", mode)
        near(joint, hostJoint, mode .. " keeps joint rate")
        near(bearing, hostBearing, mode .. " keeps bearing rate")
    end
    local _, turningDrill = runDryWork("PREMIUM", drill, "discHarrow", "WORK_CONTACT", 6)
    local _, turningHost = runDryWork("PREMIUM", nil, "discHarrow", "WORK_CONTACT", 6)
    near(turningDrill - bPrem * 0.95 / 1.15, turningHost - bPrem, "bearing turn load stays independent of speed rate")
end

-- ==========================================================
-- 2. PROFILE MULTIPLIERS, TURN LOAD, WET SOIL, HARD SURFACE
-- ==========================================================

local function runProfileBearingWork(profileName, specs)
    local impl = makeImplement({
        uniqueId = "imp_prof_" .. profileName,
        configFileName = "xml/prof_" .. profileName .. ".xml",
        spec_cultivator = specs.cultivator,
        spec_plow = specs.plow,
        spec_roller = specs.roller,
        spec_speedRotatingParts = { speedRotatingParts = { { repr = { name = "roller01" } } } },
        workAreas = { { type = specs.workAreaType or WorkAreaType.CULTIVATOR, requiresGroundContact = true, lastProcessingTime = 0 } }
    })
    storeItemsByXml["xml/prof_" .. profileName .. ".xml"] = { categoryName = specs.category }
    ADS_ImplementState.detectCapabilities(impl)
    ADS_Consumables.lubricatePoint(impl, "implementBearingLubrication", "PREMIUM")
    impl.attacherVehicle = tractor
    impl.rootVehicle = tractor
    impl.lowered = true
    impl.speedTrue = 12
    impl.rawSpeedLimitValue = 12
    mockIsOnField = true
    mockWetness = 0
    mockWeatherType = WeatherType.SUN
    ADS_ImplementState.updateHitchContext(impl)
    ADS_ImplementState.updateOperatingState(impl, missionTime)
    ADS_Consumables.updateImplementLubricationPoints(impl, ONE_HOUR_MS, {})
    return 1 - ADS_Consumables.getConsumableState(impl, "implementBearingLubrication").level
end

local bDisc = runProfileBearingWork("discHarrow", { category = "DISCHARROWS", cultivator = { useDeepMode = false } })
local bRoller = runProfileBearingWork("roller", { category = "ROLLERS", roller = {}, workAreaType = WorkAreaType.ROLLER })
local bCult = runProfileBearingWork("cultivator", { category = "CULTIVATORS", cultivator = { useDeepMode = true } })
check(bDisc > bRoller and bRoller > bCult, "bearing wear rate follows profile order: discHarrow > roller > cultivator")

-- Wet soil + turning in soil accelerate both points; hard-surface drag spikes bearings.
local wetTurnImpl = makeFoldableDiscHarrow("imp_wet_turn", "PREMIUM")
wetTurnImpl.attacherVehicle = tractor
wetTurnImpl.rootVehicle = tractor
wetTurnImpl.lowered = true
wetTurnImpl.speedTrue = 12
wetTurnImpl.rawSpeedLimitValue = 12
mockIsOnField = true
mockWetness = 1.0
ADS_ImplementState.updateHitchContext(wetTurnImpl)
ADS_ImplementState.updateOperatingState(wetTurnImpl, missionTime)
wetTurnImpl.spec_AdvancedDamageSystemImplement.operatingState.turnCurvatureDegPerM = 6.0
ADS_Consumables.updateImplementLubricationPoints(wetTurnImpl, ONE_HOUR_MS, {})
local bWetTurn = 1 - ADS_Consumables.getConsumableState(wetTurnImpl, "implementBearingLubrication").level
check(bWetTurn > bPrem * 1.5, "wet soil + tight turning strongly accelerate bearing grease loss")

local hardImpl = makeFoldableDiscHarrow("imp_hard", "PREMIUM")
hardImpl.attacherVehicle = tractor
hardImpl.rootVehicle = tractor
hardImpl.lowered = true
hardImpl.speedTrue = 10
hardImpl.onField = false
mockIsOnField = false
mockTerrainDepth = 0.02
mockWetness = 0
ADS_ImplementState.updateHitchContext(hardImpl)
ADS_ImplementState.updateOperatingState(hardImpl, missionTime)
equal(hardImpl.spec_AdvancedDamageSystemImplement.operatingState.hasHardSurfaceContact, true, "paved contact detected")
ADS_Consumables.updateImplementLubricationPoints(hardImpl, ONE_HOUR_MS, {})
local bHard = 1 - ADS_Consumables.getConsumableState(hardImpl, "implementBearingLubrication").level
check(bHard > bPrem * 1.8, "dragging lowered implement on hard surface rapidly consumes bearing grease")

-- ==========================================================
-- 3. SAVE / LOAD (INCL. LEGACY BACKWARD COMPAT) & NETWORK SYNC
-- ==========================================================

local saveImpl = makeFoldableDiscHarrow("imp_save", "LIZARD")
local jointState = ADS_Consumables.getConsumableState(saveImpl, "implementJointLubrication")
local bearingState = ADS_Consumables.getConsumableState(saveImpl, "implementBearingLubrication")
jointState.level = 0.42
bearingState.level = 0.67
saveImpl.operatingTime = 12 * 3600000
ADS_Consumables.setReplacementHours(saveImpl, "implementJointLubrication", 9.5)

local xml = makeMemoryXml()
saveImpl:saveToXMLFile(xml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
local loadedImpl = makeFoldableDiscHarrow("imp_loaded")
AdvancedDamageSystemImplement.onPostLoad(loadedImpl, { xmlFile = xml, key = "vehicles.vehicle(0)", resetVehicles = false })
near(ADS_Consumables.getConsumableState(loadedImpl, "implementJointLubrication").level, 0.42, "saved joint grease level restores")
near(ADS_Consumables.getConsumableState(loadedImpl, "implementBearingLubrication").level, 0.67, "saved bearing grease level restores")
equal(ADS_Consumables.getGreaseTier(loadedImpl, "implementJointLubrication"), "LIZARD", "saved joint grease tier restores")
near(ADS_Consumables.getConsumableState(loadedImpl, "implementJointLubrication").lastReplacementOperatingHours, 9.5,
    "saved replacement hours restore")

-- Legacy save without consumables section defaults safely to level=1.0 and recommended tier.
local legacyXml = makeMemoryXml()
local legacyImpl = makeFoldableDiscHarrow("imp_legacy")
AdvancedDamageSystemImplement.onPostLoad(legacyImpl, { xmlFile = legacyXml, key = "vehicles.vehicle(0)", resetVehicles = false })
near(ADS_Consumables.getConsumableState(legacyImpl, "implementJointLubrication").level, 1.0, "legacy save defaults joint level to 1.0")
equal(ADS_Consumables.getGreaseTier(legacyImpl, "implementJointLubrication"), "ORIGINAL", "legacy save defaults joint tier to ORIGINAL")
equal(ADS_Consumables.getGreaseTier(legacyImpl, "implementBearingLubrication"), "PREMIUM", "legacy save defaults bearing tier to PREMIUM")

-- Network stream & dirty update stream symmetry.
local clientImpl = makeFoldableDiscHarrow("imp_client")
clientImpl.isServer = false
clientImpl.isClient = true
local joinStream = makeStream()
loadedImpl:onWriteStream(joinStream, {})
clientImpl:onReadStream(joinStream, {})
equal(joinStream.index, #joinStream, "join stream consumes exact bytes")
near(ADS_Consumables.getConsumableState(clientImpl, "implementJointLubrication").level, 0.42, "join stream syncs joint level")
equal(ADS_Consumables.getGreaseTier(clientImpl, "implementJointLubrication"), "LIZARD", "join stream syncs joint tier")

ADS_Consumables.getConsumableState(loadedImpl, "implementBearingLubrication").level = 0.31
local s2cConn = { getIsServer = function() return false end }
local c2sConn = { getIsServer = function() return true end }
local updateStream = makeStream()
loadedImpl:onWriteUpdateStream(updateStream, s2cConn, loadedImpl.spec_AdvancedDamageSystemImplement.adsDirtyFlag_consumables)
clientImpl:onReadUpdateStream(updateStream, 0, c2sConn)
equal(updateStream.index, #updateStream, "update stream consumes exact bytes")
near(ADS_Consumables.getConsumableState(clientImpl, "implementBearingLubrication").level, 0.31, "update stream syncs bearing level")

-- ==========================================================
-- 4. DEFICIT FACTORS & COMPONENT WEAR IMPACT
-- ==========================================================

local dryWearImpl = makeFoldableDiscHarrow("imp_dry_wear", "ORIGINAL")
dryWearImpl.attacherVehicle = tractor
dryWearImpl.rootVehicle = tractor
dryWearImpl.lowered = true
dryWearImpl.speedTrue = 12
dryWearImpl.rawSpeedLimitValue = 12
mockIsOnField = true
mockWetness = 0
ADS_ImplementState.updateHitchContext(dryWearImpl)
ADS_ImplementState.updateOperatingState(dryWearImpl, missionTime)

local freshWearImpl = makeFoldableDiscHarrow("imp_fresh_wear", "ORIGINAL")
freshWearImpl.attacherVehicle = tractor
freshWearImpl.rootVehicle = tractor
freshWearImpl.lowered = true
freshWearImpl.speedTrue = 12
freshWearImpl.rawSpeedLimitValue = 12
ADS_ImplementState.updateHitchContext(freshWearImpl)
ADS_ImplementState.updateOperatingState(freshWearImpl, missionTime)

ADS_Consumables.getConsumableState(dryWearImpl, "implementJointLubrication").level = 0.0
ADS_Consumables.getConsumableState(dryWearImpl, "implementBearingLubrication").level = 0.0
-- Pass empty options without time step on lubrication or use updateFactors + ADS_Components.update directly
ADS_Factors.updateImplement(dryWearImpl, 10000, false)
ADS_Factors.updateImplement(freshWearImpl, 10000, false)
near(ADS_Factors.get(dryWearImpl, "implementJointGreaseDeficit"), 1.0, "empty joint grease gives deficit factor 1.0")
near(ADS_Factors.get(dryWearImpl, "implementBearingGreaseDeficit"), 1.0, "empty bearing grease gives deficit factor 1.0")
near(ADS_Factors.get(freshWearImpl, "implementJointGreaseDeficit"), 0.0, "full joint grease gives deficit factor 0.0")
near(ADS_Factors.get(freshWearImpl, "implementBearingGreaseDeficit"), 0.0, "full bearing grease gives deficit factor 0.0")

ADS_Components.update(dryWearImpl, ONE_HOUR_MS, { inactive = false })
ADS_Components.update(freshWearImpl, ONE_HOUR_MS, { inactive = false })

local dryBearingsLoss = 1 - ADS_Components.getComponentState(dryWearImpl, "implementToolBearings").resource
local freshBearingsLoss = 1 - ADS_Components.getComponentState(freshWearImpl, "implementToolBearings").resource
local dryFrameLoss = 1 - ADS_Components.getComponentState(dryWearImpl, "implementFrame").resource
local freshFrameLoss = 1 - ADS_Components.getComponentState(freshWearImpl, "implementFrame").resource
check(dryBearingsLoss > freshBearingsLoss * 3, "dry bearing grease sharply accelerates implementToolBearings wear")
check(dryFrameLoss > freshFrameLoss * 1.4, "dry joint grease accelerates implementFrame wear")

-- Hydraulic motion with dry joints accelerates implementHydraulicCylinders wear.
dryWearImpl.lowered = false
dryWearImpl.speedTrue = 0
dryWearImpl.playingAnimations = { fold = true }
freshWearImpl.lowered = false
freshWearImpl.speedTrue = 0
freshWearImpl.playingAnimations = { fold = true }
ADS_ImplementState.updateOperatingState(dryWearImpl, missionTime + 1000)
ADS_ImplementState.updateOperatingState(freshWearImpl, missionTime + 1000)
ADS_Factors.updateImplement(dryWearImpl, 10000, false)
ADS_Factors.updateImplement(freshWearImpl, 10000, false)
local dryCylBefore = ADS_Components.getComponentState(dryWearImpl, "implementHydraulicCylinders").resource
local freshCylBefore = ADS_Components.getComponentState(freshWearImpl, "implementHydraulicCylinders").resource
ADS_Components.update(dryWearImpl, ONE_HOUR_MS, { inactive = false })
ADS_Components.update(freshWearImpl, ONE_HOUR_MS, { inactive = false })
local dryCylLoss = dryCylBefore - ADS_Components.getComponentState(dryWearImpl, "implementHydraulicCylinders").resource
local freshCylLoss = freshCylBefore - ADS_Components.getComponentState(freshWearImpl, "implementHydraulicCylinders").resource
check(dryCylLoss > freshCylLoss * 3, "dry joint grease accelerates implementHydraulicCylinders wear during folding")

-- A real equipment profile joins the distributed scheduler from an old save
-- and uses the boom controls, with a calendar tick while left on its stands.
do
    dofile("scripts/core/ADS_Hydraulic.lua")
    local joint = {jointType = AttacherJoints.JOINTTYPE_FRONTLOADER}
    local lift = {axis = "AXIS_FRONTLOADER_ARM", rotSpeed = 1, attacherJoints = {joint}}
    local stand = {axis = "SUPPORT_LOCK", animSpeed = 1}
    local function makeLoader(options)
        options.workAreas = {}
        options.massTons = 1
        options.spec_attachable = {inputAttacherJoints = {{jointType = AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER}}}
        options.spec_attacherJoints = {attacherJoints = {joint}}
        options.spec_cylindered = {movingTools = {lift, stand}}
        return makeImplement(options)
    end
    local key = "implementJointLubrication"
    setTime(100000)
    mockWeatherType = WeatherType.SUN
    g_currentMission.environment.dayTime = 0
    local payloadMass = 3.5
    dofile("scripts/core/ADS_VehicleState.lua")
    ADS_VehicleState.getHitchLoadMass = function() return 1 + payloadMass end
    ADS_VehicleState.isUnderRoof = function() return false end
    local loader = makeLoader({uniqueId = "frontLoaderGrease"})
    AdvancedDamageSystemImplement.onLoadEnd(loader, nil)
    check(ADS_Main.vehicles[loader.uniqueId] == loader, "detached front loader joins the implement schedule")
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    g_currentMission.environment.dayTime = g_currentMission.environment.daysPerPeriod * 8640000
    setTime(101000)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    local grease = ADS_Consumables.getConsumableState(loader, key)
    near(grease.level, 0.988, "detached grease dries with the standard calendar rate")

    loader.attacherVehicle = {mockMassTons = 9, getIsMotorStarted = function() return true end,
        getLastSpeed = function() return 10 end}
    setTime(102000)
    ADS_ImplementState.onMovingToolChanged(loader, stand, 1, 100)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    local debugPoint = loader.spec_AdvancedDamageSystemImplement.debugData.lubricationPoints.implementJoint
    check(debugPoint.mode:find("^driving") ~= nil, "moving the stand does not start the loader work window")
    local drivingLoss = debugPoint.levelToReducePerInterval
    setTime(103000)
    ADS_ImplementState.onMovingToolChanged(loader, lift, 1, 100)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    check(debugPoint.mode:find("work, load 35%", 1, true) ~= nil, "boom uses its own payload and the tractor plus loader mass")
    local heavyLoss = debugPoint.levelToReducePerInterval
    check(heavyLoss > drivingLoss, "heavy loading consumes grease faster than driving")
    setTime(125000)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    near(debugPoint.levelToReducePerInterval, heavyLoss, "the work window remains active when carrying a load")
    setTime(137000)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loader, 250)
    near(debugPoint.levelToReducePerInterval, drivingLoss, "grease returns to driving after the work window")

    grease.level = 0.47
    local grams = ADS_Consumables.getLubricationPointGrams(loader, key)
    g_currentMission.adsInitialSetup = {vehicles = {[loader] = {implementRuntimeMs = 1000}}}
    ADS_Consumables.initializeImplementSyncState(loader)
    grease.level = 0.45
    check(ADS_Consumables.markImplementDirty(loader), "normal grease consumption still syncs")
    check(g_currentMission.adsInitialSetup.vehicles[loader] ~= nil, "grease consumption preserves setup eligibility")
    grease.level = 0.47
    ADS_Consumables.addGrease(loader, {key}, grams * 0.2, "PREMIUM")
    check(g_currentMission.adsInitialSetup.vehicles[loader] == nil, "a grease stroke protects the loader immediately")
    g_currentMission.adsInitialSetup = nil
    local saveKey = "vehicles.vehicle(0)"
    local xml = makeMemoryXml()
    loader:saveToXMLFile(xml, saveKey .. ".AdvancedDamageSystemImplement")
    local loaded = makeLoader({uniqueId = "frontLoaderReload", savegame = {key = saveKey, xmlFile = xml}})
    local client = makeLoader({uniqueId = "frontLoaderClient", isServer = false, isClient = true})
    local stream = makeStream()
    loaded:onWriteStream(stream, {})
    client:onReadStream(stream, {})
    local clientGrease = ADS_Consumables.getConsumableState(client, key)
    near(clientGrease.level, 0.67, "stored grease level survives save and initial network stream")
    near(clientGrease.greaseShares.PREMIUM, 0.2 / 0.67, "stored mixture survives save and initial network stream")
    equal(stream.index, #stream, "loader initial stream stays aligned")

    local function syncExclusion(excluded)
        check(AdvancedDamageSystemImplement.setADSImplementPlayerExcluded(loaded, excluded), "server changes loader exclusion")
        local update = makeStream()
        loaded:onWriteUpdateStream(update, s2cConn, loaded.spec_AdvancedDamageSystemImplement.dirtyFlag)
        client:onReadUpdateStream(update, 0, c2sConn)
        equal(update.index, #update, "loader exclusion update stream stays aligned")
        equal(AdvancedDamageSystemImplement.getIsADSExcluded(client), excluded, "client sees the server loader exclusion")
    end
    syncExclusion(true)
    AdvancedDamageSystemImplement.updateScheduledSimulation(loaded, 3600000)
    equal(ADS_Consumables.getConsumableState(loaded, key), nil, "excluded loader has no serviceable grease point")
    syncExclusion(false)
    near(ADS_Consumables.getConsumableState(loaded, key).level, 0.67, "re-enabled loader resumes with the same grease level")

    local function parkedLevel(options)
        ADS_Consumables.lubricatePoint(loaded, key, "ORIGINAL")
        ADS_Consumables.updateFrontLoaderLubrication(loaded, 1000, options)
        return ADS_Consumables.getConsumableState(loaded, key).level
    end
    near(parkedLevel({parkedMonths = 1, isUnderRoof = true, weather = WeatherType.RAIN}), 0.96,
        "roof shelters detached grease from rain")
    near(parkedLevel({parkedMonths = 1, weather = WeatherType.RAIN}), 0.784,
        "exposed loader grease washes out at the shared rain and grease-resistance rates")

    -- Compare the real factor evaluators and component update with equal input.
    ADS_Thermal = {getCoolingFanSpeed = function() return 0 end}
    ADS_VehicleProfile.HYDRAULIC_FIELDS = {liftCapacityKg = "number"}
    loader.getTotalMass = function() return loader.mockMassTons end
    loader.adsHydraulicOverrides = {liftCapacityKg = 5000}
    local carrier = loader.attacherVehicle
    carrier.isServer = true
    carrier.getIsADSExcluded = function() return false end
    carrier.adsSeparateHydraulicCircuit = true
    local oil = {level = 0.6, quality = 0.2, tier = "LIZARD"}
    local arm = {object = loader, functionId = ADS_Hydraulic.FUNCTIONS.CYLINDERS,
        direction = ADS_Hydraulic.DIRECTIONS.UP, required = 190, loadKg = 3500, capacityKg = 5000}
    local builtInArm = {}
    for key, value in pairs(arm) do builtInArm[key] = value end
    builtInArm.object = carrier
    local hydraulicState = {isRunning = true, relief = 200, oilTemperature = 95,
        hasOwnOilTemperature = true, viscosityRatio = 7, consumers = {arm, builtInArm}}
    carrier.spec_AdvancedDamageSystem = {
        adsVehicleCapabilities = {hasWorkEquipment = true, hasThreePointHitch = true,
            hydraulicsEnabled = true, loaderEquipmentLubricationEnabled = true},
        implements = {},
        reliability = 1,
        loaderSinceBoomMovedSeconds = 1,
        hydraulicLubricationLevel = 0.3,
        transmissionHydraulicLubricationLevel = 1,
        hydraulicState = hydraulicState,
        chassisVibState = {smoothed = 0.28, fieldMultiplier = 2},
        consumables = {loaderLubrication = {level = 0.2}, hydraulicOil = oil}
    }
    local getCapability = AdvancedDamageSystem.getVehicleCapability
    AdvancedDamageSystem.getVehicleCapability = function(vehicle, key)
        if vehicle == carrier then return carrier.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] end
        return getCapability(vehicle, key)
    end
    local loaderSpec = loader.spec_AdvancedDamageSystemImplement
    loaderSpec.loaderSinceBoomMovedSeconds, grease.level = 1, 0.2
    ADS_Components.initializeFromOperatingHours(carrier, 0)
    ADS_Components.initializeFromOperatingHours(loader, 0)
    ADS_Factors.update(carrier, 250, false)
    ADS_Factors.updateImplement(loader, 250, false)
    local factorIds = {"hydraulicLubricationDeficit", "coldHydraulicOil", "heavyLift", "hydraulicShock",
        "hydraulicOverheat", "loaderLubricationDeficit", "vibration"}
    equal(#ADS_Factors.getDisplayEntries(loader), #factorIds, "loader diagnostics list the seven boom factors")
    for _, id in ipairs(factorIds) do
        local native = ADS_Factors.get(carrier, id, "workEquipment")
        check(native > 0, "test exercises the built-in factor " .. id)
        near(ADS_Factors.get(loader, id), native, "same factor for equal inputs: " .. id)
    end
    local wearOptions = {oilSourceVehicle = carrier}
    ADS_Components.update(carrier, 3600)
    ADS_Components.update(loader, 3600, wearOptions)
    local cylinders, pins = "workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"
    for _, id in ipairs({cylinders, pins}) do
        local factory = ADS_Components.getComponentState(carrier, id)
        local detachable = ADS_Components.getComponentState(loader, id)
        near(detachable.resource, factory.resource, "same resource loss: " .. id, 1e-10)
        near(detachable.stress, factory.stress, "same stress with the same oil grade and age: " .. id, 1e-10)
        near(detachable.maintenanceStress, factory.maintenanceStress, "same maintenance attribution: " .. id, 1e-10)
    end

    -- Other hydraulic consumers and the carrier's own grease do not become inputs.
    local rearLift = {functionId = ADS_Hydraulic.FUNCTIONS.LIFT, isHolding = true,
        isRearThreePoint = true, required = 200, capacityKg = 10000, loadKg = 9500}
    hydraulicState.consumers = {rearLift}
    carrier.spec_AdvancedDamageSystem.consumables.loaderLubrication.level = 1
    ADS_Factors.updateImplement(loader, 250, false)
    near(ADS_Factors.get(loader, "heavyLift"), 0, "rear lift pressure is excluded")
    near(ADS_Factors.get(loader, "coldHydraulicOil"), 0, "cold oil factor uses only the arm's working pressure")
    near(ADS_Hydraulic.getHeldLoadRatio(carrier, loader), 0.7, "stationary arm retains its own held load")
    near(ADS_Factors.get(loader, "loaderLubricationDeficit"), 0.6, "grease deficit samples the loader")
    payloadMass = 0
    ADS_Factors.updateImplement(loader, 250, false)
    near(ADS_Factors.get(loader, "hydraulicShock"), 0, "rear held load cannot cause shock on the empty arm")

    -- Check both directions of isolation, including the actual component update.
    ADS_VehicleState.getThreePointImplementState = function() return false, true, true end
    local rearScope = ADS_Hydraulic.REAR_HITCH_WEAR_SCOPE
    local builtInState = ADS_Components.getComponentState(carrier, cylinders)
    local hitchState = ADS_Components.getComponentState(carrier, "hitchLiftCylinders")
    local boomStress = builtInState.stressHistory.heavyLift
    ADS_Factors.update(carrier, 250, false)
    for _, factor in ipairs({"heavyLift", "hydraulicShock", "coldHydraulicOil"}) do
        near(ADS_Factors.get(carrier, factor, "workEquipment"), 0, "rear lift excluded from built-in boom " .. factor)
        check(ADS_Factors.get(carrier, factor, rearScope) > 0, "rear lift keeps its own " .. factor)
    end
    check(ADS_Factors.get(carrier, "hydraulicOverheat", "workEquipment") > 0, "shared oil heat still reaches the boom")
    check(ADS_Factors.get(carrier, "hydraulicOverheat", rearScope)
        > ADS_Factors.get(carrier, "hydraulicOverheat", "workEquipment"), "rear pressure raises only its own heat-induced load")
    ADS_Components.update(carrier, 3600)
    near(builtInState.stressHistory.heavyLift, boomStress, "the boom component takes no rear pressure stress")
    check(hitchState.stressHistory.heavyLift > 0, "rear cylinders take their own pressure stress")

    local rearStress = hitchState.stressHistory.heavyLift
    hydraulicState.consumers = {arm, builtInArm}
    ADS_Factors.update(carrier, 250, false)
    near(ADS_Factors.get(carrier, "heavyLift", rearScope), 0, "boom pressure is excluded from rear wear")
    near(ADS_Factors.get(carrier, "hydraulicShock", rearScope), 0, "boom payload is excluded from rear shock")
    check(ADS_Factors.get(carrier, "heavyLift") > 0, "whole-system pressure still sees the boom")
    ADS_Components.update(carrier, 3600)
    near(hitchState.stressHistory.heavyLift, rearStress, "rear cylinders take no boom pressure stress")
    check(builtInState.stressHistory.heavyLift > boomStress, "the built-in cylinders take their own pressure stress")

    local boomFactor = ADS_Factors.get(carrier, "heavyLift", "workEquipment")
    hydraulicState.consumers = {arm, builtInArm, rearLift}
    ADS_Factors.update(carrier, 250, false)
    near(ADS_Factors.get(carrier, "heavyLift", "workEquipment"), boomFactor, "the concurrent rear lift does not raise boom pressure")
    near(ADS_Factors.get(carrier, "heavyLift", rearScope), 1, "concurrent rear and boom work keeps separate lift factors")

    local carrierSpec = carrier.spec_AdvancedDamageSystem
    local rearTool = {mass = 12, isMoving = true, isLowered = false, supportWheelCount = 0}
    local nativePayload = 0
    ADS_VehicleState.getWorkEquipmentLoadMass = function() return nativePayload end
    carrier.getTotalMass = function() return 10 end
    carrierSpec.hydraulicState = nil
    carrierSpec.implements, carrierSpec.implementParents = {rearTool}, {carrier}
    carrierSpec.implementJointDescs = {{jointType = AttacherJoints.JOINTTYPE_IMPLEMENT}}
    carrierSpec.liftedMass = 12
    ADS_Factors.update(carrier, 250, false)
    near(ADS_Factors.get(carrier, "heavyLift", "workEquipment"), 0, "without detailed hydraulics the boom ignores rear mass")
    near(ADS_Factors.get(carrier, "heavyLift", rearScope), 1, "without detailed hydraulics rear lift uses rear mass")
    rearTool.isMoving, rearTool.isLowered, nativePayload = false, true, 12
    ADS_Factors.update(carrier, 250, false)
    near(ADS_Factors.get(carrier, "heavyLift", "workEquipment"), 1, "without detailed hydraulics the boom uses its own payload")
    near(ADS_Factors.get(carrier, "heavyLift", rearScope), 0, "without detailed hydraulics the rear lift ignores boom mass")
    carrierSpec.hydraulicState = hydraulicState
    hydraulicState.consumers = {rearLift}

    loaderSpec.loaderSinceBoomMovedSeconds = 31
    loader:adsImplementUpdate(250, false)
    check(loaderSpec.componentDebug[cylinders].isIdle, "expired work window leaves standard idle wear")
    near(loaderSpec.componentDebug[cylinders].factorWearRate, 0, "working factors do not apply at idle")

    -- A carried load can transmit bumps without a new boom stroke. Both
    -- types stay in driving mode for grease and apply only the shock at idle.
    local elapsed = ADS_Config.CONSUMABLES.LOADER_LUBRICATION.WORK_HOLD_SECONDS + 30
    carrierSpec.loaderSinceBoomMovedSeconds, loaderSpec.loaderSinceBoomMovedSeconds = elapsed, elapsed
    carrierSpec.debugData = {lubricationPoints = {loader = {}}}
    loaderSpec.lastGreaseMotionSample = loaderSpec.lastFrontLoaderMotionTime
    hydraulicState.consumers = {arm, builtInArm, rearLift}
    for _, consumer in ipairs({arm, builtInArm}) do
        consumer.direction, consumer.isActive = ADS_Hydraulic.DIRECTIONS.NEUTRAL, false
    end

    local speed, clearance, probes = 10, 0.6, 0
    carrier.getLastSpeed = function() return speed end
    local savedMass = ADS_VehicleState.getWorkEquipmentLoadMass
    local savedPerformance = ADS_VehiclePerformance
    ADS_VehiclePerformance = {}
    local targets = {{node = 10}}
    ADS_VehicleState.getWorkEquipmentLoadMass = function() return 3.5, targets end
    ADS_VehiclePerformance.getWorkEquipmentGroundClearance = function(boom, sampledTargets, tractor)
        equal(sampledTargets, targets, "transport checks the actual boom's ground references")
        equal(tractor, boom == loader and carrier or nil, "mounted loader excludes its tractor from the ground query")
        probes = probes + 1
        return clearance
    end

    local function expectTransportShock(positive, message)
        ADS_Factors.update(carrier, 250, false)
        ADS_Factors.updateImplement(loader, 250, false)
        local detachable = ADS_Factors.get(loader, "hydraulicShock")
        equal(detachable > 0, positive, message)
        near(ADS_Factors.get(carrier, "hydraulicShock", "workEquipment"), detachable,
            "same built-in and detachable transport shock")
    end

    expectTransportShock(true, "rough travel with a suspended load creates shock after the window")
    local builtInStress = builtInState.stressHistory.hydraulicShock or 0
    local detachableState = ADS_Components.getComponentState(loader, cylinders)
    local detachableStress = detachableState.stressHistory.hydraulicShock or 0
    ADS_Components.update(carrier, 250)
    loader:adsImplementUpdate(250, false)
    ADS_Consumables.updateLoaderLubrication(carrier, 250 / (ADS_Config.getConsumablesWearIntervalHours() * 3600000))
    check(builtInState.stressHistory.hydraulicShock > builtInStress, "the idling built-in cylinder accumulates shock")
    check(detachableState.stressHistory.hydraulicShock > detachableStress, "the idling detachable cylinder accumulates shock")
    check(loaderSpec.componentDebug[cylinders].isIdle, "travel shock does not make the cylinders active")
    near(loaderSpec.componentDebug[pins].factorWearRate, 0, "travel shock does not re-enable pin work factors")
    check(loaderSpec.loaderSinceBoomMovedSeconds > elapsed and carrierSpec.loaderSinceBoomMovedSeconds > elapsed,
        "holding a load never refreshes either work timer")
    check(loaderSpec.debugData.lubricationPoints.implementJoint.mode:find("^driving") ~= nil,
        "detachable loader grease stays in driving mode")
    check(carrierSpec.debugData.lubricationPoints.loader.mode:find("^driving") ~= nil,
        "built-in grease stays in driving mode")

    local lastProbes = probes
    speed = 0
    expectTransportShock(false, "stopped equipment ignores residual vibration")
    speed = 10
    carrierSpec.chassisVibState.smoothed = 0.01
    expectTransportShock(false, "smooth travel produces no shock")
    carrierSpec.chassisVibState.smoothed = 0.28
    arm.loadKg, builtInArm.loadKg = 200, 200
    expectTransportShock(false, "a light tool cannot qualify using the rear load")
    equal(probes, lastProbes, "irrelevant loads, speeds and vibrations skip the ground query")
    arm.loadKg, builtInArm.loadKg = 3500, 3500
    clearance = 0
    expectTransportShock(false, "a tool resting on the ground is supported")
    clearance = nil
    expectTransportShock(false, "no extra wear without a usable ground reference")
    clearance = 0.6
    carrierSpec.hydraulicState = nil
    expectTransportShock(false, "no pressure-based shock with detailed hydraulics disabled")
    carrierSpec.hydraulicState = hydraulicState
    ADS_VehicleState.getWorkEquipmentLoadMass = savedMass
    ADS_VehiclePerformance = savedPerformance

    loader.attacherVehicle = nil
    loader:adsImplementUpdate(250, true, nil, nil, {inactive = true, isUnderRoof = true})
    near(loaderSpec.componentDebug[pins].resourceLoss, 0, "sheltered parked boom does not wear")
    loader:adsImplementUpdate(250, true, nil, nil, {inactive = true, isUnderRoof = false})
    check(loaderSpec.componentDebug[pins].isPassive, "detached outdoor boom uses shared passive wear")
    near(ADS_Factors.get(loader, "vibration"), 0, "parked step clears working factors")

    local wearXml = makeMemoryXml()
    loader:saveToXMLFile(wearXml, saveKey .. ".AdvancedDamageSystemImplement")
    local worn = makeLoader({uniqueId = "frontLoaderWorn", savegame = {key = saveKey, xmlFile = wearXml}})
    local wornStream = makeStream()
    worn:onWriteStream(wornStream, {})
    client:onReadStream(wornStream, {})
    for _, id in ipairs({cylinders, pins}) do
        local expected = ADS_Components.getComponentState(loader, id).resource
        check(expected < 1, "component accumulated wear before reload: " .. id)
        near(ADS_Components.getComponentState(worn, id).resource, expected, "wear survives save and reload: " .. id, 1e-6)
        near(ADS_Components.getComponentState(client, id).resource, expected, "wear reaches the client stream: " .. id, 1e-6)
    end
end

print(string.format("ADS_ImplementLubricationSimTest: %d checks passed", checks))

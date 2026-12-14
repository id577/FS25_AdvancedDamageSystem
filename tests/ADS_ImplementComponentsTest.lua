-- Implement profiles, components, save/network sync, and ADS_DebugPanel integration tests.
-- Run: python tests/run_tests.py ADS_ImplementComponentsTest.lua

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
        return function(...)
            newFunc(...)
            return oldFunc(...)
        end
    end,
    appendedFunction = function(oldFunc, newFunc)
        if oldFunc == nil then return newFunc end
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
    registerEventListener = noop,
    registerFunction = noop,
    registerOverwrittenFunction = noop
}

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
    getItemByXMLFilename = function(_, filename)
        return storeItemsByXml[filename]
    end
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
        local rel = vehicle ~= nil and vehicle.mockReliability or 1.0
        local maint = vehicle ~= nil and vehicle.mockMaintainability or 0.95
        return rel, maint
    end,
    getTransmissionType = function()
        return 1
    end
}

g_i18n = {
    hasText = function(_, key) return key == "ads_debug_event_impact_format" end,
    getText = function(_, key)
        if key == "ads_debug_event_impact_format" then
            return "%s: -%.2f%% res / +%.2f%% str [I=%.2f]"
        end
        return key
    end
}

local renderedTexts = {}
local renderedRects = {}
renderText = function(x, y, size, text)
    table.insert(renderedTexts, { x = x, y = y, size = size, text = tostring(text) })
end
setTextAlignment = noop
setTextBold = noop
setTextColor = noop
getTextWidth = function(size, text) return (#tostring(text or "")) * (tonumber(size) or 0.01) * 0.45 end
getTextHeight = function(size) return tonumber(size) or 0.01 end
drawFilledRect = function(x, y, w, h, r, g, b, a)
    table.insert(renderedRects, { x = x, y = y, w = w, h = h, r = r, g = g, b = b, a = a })
end
RenderText = { ALIGN_LEFT = 1 }
Input = { MOUSE_BUTTON_LEFT = 1 }
InputBinding = { registerActionEvent = noop, setActionEventTextVisibility = noop }
InputAction = {}

g_terrainNode = 1
local mockWetness = 0
local mockTemperature = 15
local mockTerrainDepth = 0.5
getTerrainAttributesAtWorldPos = function()
    return 0, 0, 0, mockTerrainDepth
end

local coordFieldMap = {}
FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function(x, _, z)
        local key = string.format("%.3f:%.3f", x or 0, z or 0)
        local entry = coordFieldMap[key]
        if entry ~= nil then
            return entry.isOnField == true, entry.groundLayer or 0, entry.groundType or 0
        end
        return false, 0, 0
    end
}
FieldDensityMap = { GROUND_TYPE = 1 }
FieldGroundType = {
    NONE = 0, STUBBLE_TILLAGE = 1, CULTIVATED = 2, PLOWED = 3, SEEDBED = 4,
    getTypeByValue = function(v) return v end
}
getDensityAtWorldPos = function() return 0 end
getWorldTranslation = function() return 0, 0, 0 end
localToWorld = function(_, x, y, z) return x or 0, y or 0, z or 0 end
localDirectionToWorld = function() return 0, 0, 1 end
worldToLocal = function(_, x, y, z) return x or 0, y or 0, z or 0 end
getIsSleeping = function() return false end

local missionTime = 10000
local vehiclesByUniqueId = {}
g_currentMission = {
    time = missionTime,
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    vehicleSystem = {
        getVehicleByUniqueId = function(_, id) return vehiclesByUniqueId[id] end
    },
    missionInfo = { stonesEnabled = false },
    fieldGroundSystem = {
        getDensityMapData = function() return 101, 0, 4 end
    },
    stoneSystem = {
        getMapHasStones = function() return false end,
        getDensityMapData = function() return nil, 0, 0 end
    },
    environment = {
        daysPerPeriod = 1, currentDayInPeriod = 1, currentYear = 1, currentPeriod = 1, dayTime = 43200000,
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
    STATES = { EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad", TERRIBLE = "terrible", UNKNOWN = "unknown" },
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    PART_TYPES = { OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM" },
    WORKSHOP = { DEALER = "dealer" },
    TRANSMISSION_TYPES = { MANUAL = 1, MANUAL_POWERSHIFT = 2, POWERSHIFT = 3, AUTOMATIC = 4, VARIABLE = 5 },
    getHasCrawlerTracks = function() return false end
}
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/ADS_Main.lua")
dofile("gui/hud/ADS_DebugPanel.lua")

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
    local s = { index = 0 }
    return s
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
    local v = {
        uniqueId = opts.uniqueId or "imp_1",
        name = opts.name or "Test Implement",
        configFileName = opts.configFileName,
        typeName = opts.typeName,
        rootNode = opts.rootNode or 10,
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isVehicleSaved = true,
        isRegistered = true,
        propertyState = VehiclePropertyState.OWNED,
        ownerFarmId = 1,
        operatingTime = opts.operatingTime or 0,
        mockReliability = opts.reliability or 1.0,
        attacherVehicle = opts.attacherVehicle,
        rootVehicle = opts.rootVehicle,
        chainLowered = opts.chainLowered == true,
        lowered = opts.lowered == true,
        speedTrue = opts.speedTrue or 0,
        rawSpeedLimitValue = opts.rawSpeedLimitValue or 12,
        speedLimit = opts.speedLimit or 12,
        turnedOn = opts.turnedOn == true,
        onFieldFallback = opts.onFieldFallback ~= false,
        playingAnimations = opts.playingAnimations or {},
        dirtyCount = 0,
        spec_workArea = opts.spec_workArea,
        spec_foldable = opts.spec_foldable,
        spec_wheels = opts.spec_wheels,
        spec_powerTakeOffs = opts.spec_powerTakeOffs,
        spec_connectionHoses = opts.spec_connectionHoses,
        spec_cylindered = opts.spec_cylindered,
        spec_plow = opts.spec_plow,
        spec_cultivator = opts.spec_cultivator,
        spec_powerHarrow = opts.spec_powerHarrow,
        spec_roller = opts.spec_roller,
        spec_trailer = opts.spec_trailer,
        spec_attachable = opts.spec_attachable,
        spec_attacherJoints = opts.spec_attacherJoints,
        spec_stonePicker = opts.spec_stonePicker,
        spec_sowingMachine = opts.spec_sowingMachine,
        spec_planter = opts.spec_planter,
        spec_weeder = opts.spec_weeder,
        spec_speedRotatingParts = opts.spec_speedRotatingParts,
        i3dMappings = opts.i3dMappings,
        spec_AdvancedDamageSystemImplement = {},
        getNextDirtyFlag = function()
            local flag = nextFlag
            nextFlag = nextFlag * 2
            return flag
        end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end,
        getFullName = function(self) return self.name end,
        getName = function(self) return self.name end,
        getDamageAmount = function() return opts.damageAmount or 0 end,
        getRootVehicle = function(self) return self.rootVehicle end,
        getAttacherVehicle = function(self) return self.attacherVehicle end,
        getIsLowered = function(self) return self.lowered or self.chainLowered end,
        getLastSpeed = function(self) return self.speedTrue end,
        getRawSpeedLimit = function(self) return self.rawSpeedLimitValue end,
        getIsTurnedOn = function(self) return self.turnedOn end,
        getIsOnField = function(self) return self.onFieldFallback end,
        getIsAnimationPlaying = function(self, name) return self.playingAnimations[name] == true end,
        getOwnerFarmId = function(self) return self.ownerFarmId end,
        getOperatingTime = function(self) return self.operatingTime or 0 end,
        getIsInShowroom = function() return false end,
        adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate,
        getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
        getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded,
        setADSImplementPlayerExcluded = AdvancedDamageSystemImplement.setADSImplementPlayerExcluded,
        saveToXMLFile = AdvancedDamageSystemImplement.saveToXMLFile,
        onWriteStream = AdvancedDamageSystemImplement.onWriteStream,
        onReadStream = AdvancedDamageSystemImplement.onReadStream,
        onWriteUpdateStream = AdvancedDamageSystemImplement.onWriteUpdateStream,
        onReadUpdateStream = AdvancedDamageSystemImplement.onReadUpdateStream
    }
    if v.isServer then
        vehiclesByUniqueId[v.uniqueId] = v
    end
    AdvancedDamageSystemImplement.onLoad(v, opts.savegame)
    AdvancedDamageSystemImplement.onPostLoad(v, opts.savegame)
    return v
end

local function makeWheelSpec(radius, count)
    local wheels = {}
    for i = 1, (count or 2) do
        wheels[i] = { physics = { radius = radius or 0.45 }, contact = WheelContactType.NONE }
    end
    return { wheels = wheels }
end

local function hasKey(list, id)
    for _, def in ipairs(list) do
        if def.id == id then return true end
    end
    return false
end

-- ==========================================================
-- 1. PROFILE DETECTION & CAPABILITY MATRICES
-- ==========================================================

storeItemsByXml["xml/mounted_plow.xml"] = { categoryName = "PLOWS" }
storeItemsByXml["xml/trailed_disc.xml"] = { categoryName = "DISCHARROWS" }
storeItemsByXml["xml/subsoiler.xml"] = { categoryName = "SUBSOILERS" }
storeItemsByXml["xml/trailed_cultivator.xml"] = { categoryName = "CULTIVATORS" }
storeItemsByXml["xml/trailed_roller.xml"] = { categoryName = "ROLLERS" }
storeItemsByXml["xml/power_harrow.xml"] = { categoryName = "POWERHARROWS" }
storeItemsByXml["xml/trailer.xml"] = { categoryName = "TRAILERS" }
storeItemsByXml["xml/seeder.xml"] = { categoryName = "SEEDERS" }

local mountedPlow = makeImplement({
    uniqueId = "imp_plow",
    configFileName = "xml/mounted_plow.xml",
    spec_plow = { rotationPart = { turnAnimation = "turn" } },
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = 99 } } }
})
local plowCaps = mountedPlow.spec_AdvancedDamageSystemImplement.implementCapabilities
equal(plowCaps.tillageProfile, ADS_ImplementState.TILLAGE_PROFILES.PLOW, "mounted plow profile")
equal(plowCaps.hasRotatingSoilBearings, false, "plow has no rotating soil bearings")
equal(plowCaps.hasTransportChassis, false, "3-point plow has no transport chassis")
local plowComps = ADS_Components.getApplicableComponents(mountedPlow)
equal(#plowComps, 4, "mounted reversible plow has shares, hydraulics and a frame")
check(hasKey(plowComps, "plowShares") and hasKey(plowComps, "implementHydraulicCylinders")
    and hasKey(plowComps, "implementHydraulicHoses") and hasKey(plowComps, "implementFrame"),
    "mounted plow has a frame even without transport chassis")
check(not hasKey(plowComps, "implementToolBearings") and not hasKey(plowComps, "implementRunningGear"),
    "mounted plow excludes bearings and running gear")

local trailedDisc = makeImplement({
    uniqueId = "imp_disc",
    configFileName = "xml/trailed_disc.xml",
    spec_cultivator = { useDeepMode = false, isSubsoiler = false },
    spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } },
    spec_wheels = makeWheelSpec(0.50, 2),
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } } }
})
local discCaps = trailedDisc.spec_AdvancedDamageSystemImplement.implementCapabilities
equal(discCaps.tillageProfile, ADS_ImplementState.TILLAGE_PROFILES.DISC_HARROW, "trailed disc harrow profile")
equal(discCaps.hasRotatingSoilBearings, true, "disc harrow has rotating soil bearings")
equal(discCaps.hasTransportChassis, true, "trailed wheeled disc harrow has transport chassis")
local discComps = ADS_Components.getApplicableComponents(trailedDisc)
equal(#discComps, 5, "trailed disc harrow has five components including its frame")
check(hasKey(discComps, "harrowDiscs") and hasKey(discComps, "implementToolBearings")
    and hasKey(discComps, "implementHydraulicCylinders") and hasKey(discComps, "implementHydraulicHoses")
    and hasKey(discComps, "implementFrame") and not hasKey(discComps, "implementRunningGear"),
    "trailed disc harrow includes discs, bearings, cylinders, hoses and frame")

local rigidSubsoiler = makeImplement({
    uniqueId = "imp_sub",
    configFileName = "xml/subsoiler.xml",
    spec_cultivator = { isSubsoiler = true },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = 88 } } }
})
local subComps = ADS_Components.getApplicableComponents(rigidSubsoiler)
equal(rigidSubsoiler.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "subsoiler", "subsoiler profile")
equal(#subComps, 2, "rigid non-hydraulic subsoiler has shanks and a frame")
check(hasKey(subComps, "subsoilerShanks") and hasKey(subComps, "implementFrame"), "rigid subsoiler component IDs")

local trailedCult = makeImplement({
    uniqueId = "imp_cult",
    configFileName = "xml/trailed_cultivator.xml",
    spec_cultivator = { isSubsoiler = false, useDeepMode = true },
    spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } },
    spec_wheels = makeWheelSpec(0.45, 2),
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } } }
})
local cultComps = ADS_Components.getApplicableComponents(trailedCult)
equal(#cultComps, 4, "trailed cultivator has four components including its frame")
check(hasKey(cultComps, "cultivatorTines") and hasKey(cultComps, "implementHydraulicCylinders")
    and hasKey(cultComps, "implementHydraulicHoses") and hasKey(cultComps, "implementFrame")
    and not hasKey(cultComps, "implementToolBearings") and not hasKey(cultComps, "implementRunningGear"),
    "cultivator components")

local trailedRoller = makeImplement({
    uniqueId = "imp_roll",
    configFileName = "xml/trailed_roller.xml",
    spec_roller = {},
    spec_workArea = { workAreas = { { type = WorkAreaType.ROLLER } } },
    spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } },
    spec_wheels = makeWheelSpec(0.40, 2),
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_TRAILERLOW } } }
})
local rollerComps = ADS_Components.getApplicableComponents(trailedRoller)
equal(trailedRoller.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "roller", "roller profile")
equal(#rollerComps, 5, "trailed folding roller has five components including its frame")
check(hasKey(rollerComps, "rollerDrums") and hasKey(rollerComps, "implementToolBearings")
    and hasKey(rollerComps, "implementFrame") and not hasKey(rollerComps, "implementRunningGear"), "roller components")

local powerHarrow = makeImplement({
    uniqueId = "imp_ph",
    configFileName = "xml/power_harrow.xml",
    spec_powerHarrow = {},
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = 77 } } }
})
equal(powerHarrow.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "cultivator", "power harrow falls back to cultivator tines")
equal(powerHarrow.spec_AdvancedDamageSystemImplement.implementCapabilities.hasRotatingSoilBearings, true, "power harrow has rotating soil bearings")

local trailer = makeImplement({
    uniqueId = "imp_trl",
    configFileName = "xml/trailer.xml",
    spec_trailer = { tipSides = { { animationName = "tip" } } },
    spec_wheels = makeWheelSpec(0.55, 4)
})
equal(trailer.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "none", "trailer has none profile")
equal(#ADS_Components.getApplicableComponents(trailer), 0, "trailer gets 0 tillage components")

local seeder = makeImplement({
    uniqueId = "imp_seed",
    configFileName = "xml/seeder.xml",
    spec_sowingMachine = {},
    spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
})
for _, id in ipairs({"implementFrame", "implementToolBearings", "seedOpeners", "seedRowUnits", "seedMeter", "seedMeterDrive"}) do
    check(ADS_Components.hasComponent(seeder, id), "gravity drill has " .. id)
end
for _, id in ipairs({"seedFan", "seedDistribution", "harrowDiscs", "implementRunningGear"}) do
    check(not ADS_Components.hasComponent(seeder, id), "gravity drill omits " .. id)
end
check(ADS_ImplementState.isStandaloneServiceImplement(seeder), "drill has standalone workshop access")

local cultivatingSeeder = makeImplement({
    uniqueId = "imp_cult_seed",
    configFileName = "xml/seeder.xml",
    spec_sowingMachine = {},
    spec_cultivator = {},
    spec_workArea = { workAreas = { { type = WorkAreaType.CULTIVATOR }, { type = WorkAreaType.SOWINGMACHINE } } }
})
equal(cultivatingSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "cultivator",
    "cultivatingSeeder retains its soil equipment")
check(ADS_Components.hasComponent(cultivatingSeeder, "cultivatorTines") and ADS_Components.hasComponent(cultivatingSeeder, "seedMeter"),
    "cultivatingSeeder combines working tools and seeding")

local seedingRoller = makeImplement({
    uniqueId = "imp_seed_roller",
    configFileName = "xml/seeder.xml",
    spec_sowingMachine = {},
    spec_roller = {},
    spec_workArea = { workAreas = { { type = WorkAreaType.ROLLER }, { type = WorkAreaType.SOWINGMACHINE } } }
})
equal(seedingRoller.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "roller",
    "seedingRoller retains its soil equipment")
check(ADS_Components.hasComponent(seedingRoller, "rollerDrums") and ADS_Components.hasComponent(seedingRoller, "seedMeter"),
    "seedingRoller combines working tools and seeding")

local weederSeeder = makeImplement({
    uniqueId = "imp_weeder_seed",
    configFileName = "xml/seeder.xml",
    spec_sowingMachine = {},
    spec_weeder = {},
    spec_workArea = { workAreas = { { type = WorkAreaType.WEEDER }, { type = WorkAreaType.SOWINGMACHINE } } }
})
equal(weederSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, "none",
    "weederSowingmachine stays excluded (tillageProfile=none)")
equal(#ADS_Components.getApplicableComponents(weederSeeder), 0,
    "weederSowingmachine gets 0 ADS components")

-- ==========================================================
-- 2. DOMAIN ISOLATION (MOTORIZED VS IMPLEMENT)
-- ==========================================================

local tractor = {
    isServer = true,
    isClient = false,
    operatingTime = 0,
    spec_motorized = {},
    spec_wheels = makeWheelSpec(0.6, 4),
    spec_AdvancedDamageSystem = {
        reliability = 1.0,
        conditionLevel = 1.0,
        activeBreakdowns = {},
        adsVehicleCapabilities = {
            hasCombustionEngine = true,
            hasBrakes = true,
            hasHydraulics = true,
            hydraulicsEnabled = true
        }
    },
    getMotor = function() return {} end,
    getIsADSExcluded = function() return false end,
    getHydraulicSystems = function() return {} end
}
ADS_Components.initializeState(tractor)
local tractorComps = ADS_Components.getApplicableComponents(tractor)
check(#tractorComps > 0, "motorized tractor still gets motorized components")
check(not hasKey(tractorComps, "plowShares") and not hasKey(tractorComps, "implementFrame"), "motorized tractor excludes implement components")
equal(ADS_Components.isApplicable(tractor, ADS_Components.APPLICABILITY.IMPLEMENT_TILLAGE), false, "IMPLEMENT_TILLAGE returns false on tractor")
equal(ADS_Components.isApplicable(mountedPlow, ADS_Components.APPLICABILITY.ALWAYS), true, "always returns true")
check(not hasKey(plowComps, "engineBlock") and not hasKey(plowComps, "transmission"), "implement excludes motorized components")

-- ==========================================================
-- 3. WEAR MODES, FACTORS & EVENT IMPACTS
-- ==========================================================

local tractorForSim = {
    isServer = true,
    spec_AdvancedDamageSystem = { reliability = 1.0 },
    getLastSpeed = function(self) return self.speedTrue or 0 end,
    getIsAIActive = function() return false end,
    getIsAutomationActive = function() return false end
}
ADS_Factors.initializeState(tractorForSim)

local workDisc = makeImplement({
    uniqueId = "imp_sim_disc",
    configFileName = "xml/trailed_disc.xml",
    attacherVehicle = tractorForSim,
    rootVehicle = tractorForSim,
    spec_cultivator = { useDeepMode = false, isSubsoiler = false },
    spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } },
    spec_wheels = makeWheelSpec(0.50, 2),
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_attachable = {
        attacherVehicle = tractorForSim,
        inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } },
        attacherJoint = { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil }
    },
    spec_workArea = {
        workAreas = {
            { type = WorkAreaType.CULTIVATOR, start = 1, width = 2, height = 3, isActive = true, lastProcessingTime = missionTime }
        }
    }
})

-- 3A. TRANSPORT (lifted, clean road): zero wear on harrowDiscs, active wear on runningGear, idle wear on frame
workDisc.lowered = false
workDisc.speedTrue = 25
mockTerrainDepth = 0.0
workDisc.spec_AdvancedDamageSystemImplement.hitchContext.isAttached = true
workDisc.spec_AdvancedDamageSystemImplement.hitchContext.isLowered = false
workDisc.spec_AdvancedDamageSystemImplement.hitchContext.workAreaActive = false
workDisc.spec_AdvancedDamageSystemImplement.operatingState.operatingMode = AdvancedDamageSystemImplement.OPERATING_MODES.TRANSPORT
workDisc.spec_AdvancedDamageSystemImplement.operatingState.componentWearMode = AdvancedDamageSystemImplement.WEAR_MODES.ACTIVE
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = false
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasHardSurfaceContact = false
workDisc.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 25

local discState = ADS_Components.getComponentState(workDisc, "harrowDiscs")
local cylState = ADS_Components.getComponentState(workDisc, "implementHydraulicCylinders")
local hoseState = ADS_Components.getComponentState(workDisc, "implementHydraulicHoses")

workDisc:adsImplementUpdate(3600000, false) -- 1 hour lifted transport
near(1.0 - discState.resource, 0.05 / (100 * 0.50), "harrowDiscs take light idle wear in lifted road transport", 0.0002)
near(1.0 - cylState.resource, 0.10 / (100 * 0.60), "cylinders take idle holding wear in transport", 0.0002)
near(1.0 - hoseState.resource, 0.12 / (100 * 0.55), "hoses take idle wear in transport", 0.0002)

-- 3B. TRANSPORT with hasHardSurfaceContact = true -> IMPLEMENT_GROUND_ENGAGEMENT + implementHardSurfaceDrag wear discs
local prevDiscRes = discState.resource
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasHardSurfaceContact = true
workDisc.spec_AdvancedDamageSystemImplement.operatingState.surfaceType = "paved"
workDisc.spec_factors = workDisc.spec_factors or {}
ADS_Factors.getFrame(workDisc).values.implementHardSurfaceDrag = 1.0
-- Recompute clean frame with paved contact by setting operating state:
ADS_Components.update(workDisc, 3600000, { inactive = false, isUnderRoof = false })
check(discState.resource < prevDiscRes, "hard-surface drag activates IMPLEMENT_GROUND_ENGAGEMENT on discs")
near(prevDiscRes - discState.resource, (1.0 + 18.0) / (100 * 0.50), "hard surface drag at I=1.0 applies 1 + 18.0 factor multiplier", 0.002)

-- 3C. HYDRAULIC_MOTION activates cylinders and hoses
local prevCylRes = cylState.resource
local prevHoseRes = hoseState.resource
ADS_Factors.getFrame(workDisc).values.implementHardSurfaceDrag = 0
workDisc.spec_AdvancedDamageSystemImplement.operatingState.operatingMode = AdvancedDamageSystemImplement.OPERATING_MODES.HYDRAULIC_MOTION
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasHydraulicMotion = true
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasHardSurfaceContact = false
ADS_Components.update(workDisc, 3600000, { inactive = false, isUnderRoof = false })
near(prevCylRes - cylState.resource, 1 / (100 * 0.60), "cylinders lose nominal active wear per hour", 0.0005)
near(prevHoseRes - hoseState.resource, 1 / (100 * 0.55), "hoses lose nominal active wear per hour", 0.0005)

-- 3D. STATIC parked: discs accrue 0.03, cylinders accrue 0.03, hoses accrue 0.08 passive wear
local staticDiscBefore = discState.resource
local staticCylBefore = cylState.resource
local staticHoseBefore = hoseState.resource
local frameState = ADS_Components.getComponentState(workDisc, "implementFrame")
local staticFrameBefore = frameState.resource
workDisc.spec_AdvancedDamageSystemImplement.operatingState.hasHydraulicMotion = false
workDisc.spec_AdvancedDamageSystemImplement.operatingState.operatingMode = AdvancedDamageSystemImplement.OPERATING_MODES.STATIC
workDisc.spec_AdvancedDamageSystemImplement.operatingState.componentWearMode = AdvancedDamageSystemImplement.WEAR_MODES.PASSIVE
ADS_Components.update(workDisc, 3600000, { inactive = true, isUnderRoof = false })
near(staticDiscBefore - discState.resource, 0.03 / (100 * 0.50), "harrowDiscs accrue 0.03 passive wear while parked", 0.0001)
near(staticCylBefore - cylState.resource, 0.03 / (100 * 0.60), "implementHydraulicCylinders accrues 0.03 passive wear while parked", 0.0001)
near(staticHoseBefore - hoseState.resource, 0.08 / (100 * 0.55), "implementHydraulicHoses accrues 0.08 passive wear while parked", 0.0002)
near(staticFrameBefore - frameState.resource, 0.02 / (100 * 3.0), "parked frame accrues small passive wear", 0.00001)

-- Exercise the shared roof probe and the parked scheduler against real component wear.
do
    dofile("scripts/core/ADS_VehicleState.lua")
    local hour = 3600000
    local roofInterval = ADS_Config.VEHICLE_STATE.ROOF_RAYCAST_INTERVAL
    local start = missionTime
    local longDelay = ADS_Config.MAIN.INACTIVE_UPDATE_DELAY
    ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 4 * hour

    local parked = makeImplement({
        uniqueId = "imp_parked_disc",
        configFileName = "xml/trailed_disc.xml",
        rootNode = 44,
        spec_cultivator = { useDeepMode = false, isSubsoiler = false }
    })
    local parkedSpec = parked.spec_AdvancedDamageSystemImplement
    local parkedFrame = ADS_Components.getComponentState(parked, "implementFrame")
    local parkedDiscs = ADS_Components.getComponentState(parked, "harrowDiscs")
    local savedFlags, savedRaycast, savedTranslation = CollisionFlag, raycastClosest, getWorldTranslation
    local covered, raycasts = true, 0
    CollisionFlag = { STATIC_OBJECT = 1, BUILDING = 2 }
    getWorldTranslation = function(node)
        if node == parked.rootNode then
            return 15, 2, 20
        end
        return savedTranslation(node)
    end
    raycastClosest = function(x, _, z, _, dy, _, _, callback, target)
        check(x == 15 and z == 20 and dy == 1 and target == parked, "roof probe points up from the implement")
        raycasts = raycasts + 1
        if covered then
            target[callback](target)
        end
    end
    parked.isUnderRoofRaycastCallback = ADS_VehicleState.isUnderRoofRaycastCallback
    parkedSpec.adsUpdateInactiveOnLoad = true

    local function sample(offset)
        setTime(start + offset)
        AdvancedDamageSystemImplement.updateScheduledSimulation(parked, 0)
    end

    sample(0)
    check(parkedSpec.isUnderRoof and parkedSpec.adsUpdateSchedule.slow, "parked implement starts sheltered")
    parkedSpec.adsUpdateSchedule.nextInactiveTime = start + 4 * hour
    sample(hour)
    local coveredRaycasts = raycasts
    covered = false
    sample(hour + 250)
    check(parkedSpec.isUnderRoof and raycasts == coveredRaycasts, "roof detection reuses its result between probes")
    sample(hour + roofInterval)
    equal(parkedSpec.isUnderRoof, false, "parked implement detects the loss of shelter")
    equal(parkedFrame.resource, 1, "queued covered time causes no frame wear")
    equal(parkedDiscs.resource, 1, "queued covered time causes no disc wear")

    sample(2 * hour + 250)
    covered = true
    sample(2 * hour + 250 + roofInterval)
    equal(parkedSpec.isUnderRoof, true, "parked implement detects shelter")
    near(1 - parkedFrame.resource, 0.02 / (100 * 3.0), "queued outdoor hour wears the frame", 0.0000001)
    near(1 - parkedDiscs.resource, 0.03 / (100 * 0.50), "queued outdoor hour wears the discs", 0.0000001)
    local shelteredResource = parkedFrame.resource
    setTime(start + 3 * hour)
    AdvancedDamageSystemImplement.flushInactiveSimulation(parked, true)
    equal(parkedFrame.resource, shelteredResource, "covered time stays protected when flushing parked simulation")

    CollisionFlag, raycastClosest, getWorldTranslation = savedFlags, savedRaycast, savedTranslation
    ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = longDelay
    setTime(start)
end

-- 3E. Event impacts (implementStoneImpact & implementEntryShock) through ADS_Factors -> ADS_Components
local cleanDisc = makeImplement({
    uniqueId = "imp_evt_disc",
    configFileName = "xml/trailed_disc.xml",
    spec_cultivator = { useDeepMode = false, isSubsoiler = false },
    spec_wheels = makeWheelSpec(0.50, 2),
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } } }
})
local cleanDiscState = ADS_Components.getComponentState(cleanDisc, "harrowDiscs")
setTime(20000)
cleanDisc.spec_AdvancedDamageSystemImplement.operatingState.operatingMode = AdvancedDamageSystemImplement.OPERATING_MODES.WORK_CONTACT
cleanDisc.spec_AdvancedDamageSystemImplement.operatingState.componentWearMode = AdvancedDamageSystemImplement.WEAR_MODES.ACTIVE
cleanDisc.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = true
cleanDisc.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 15
ADS_Factors.recordImplementStoneImpact(cleanDisc, 3, 15, missionTime)
ADS_Factors.recordImplementEntryShock(cleanDisc, 12, 12, missionTime)
cleanDisc:adsImplementUpdate(250, false) -- 250 ms tick
check(cleanDiscState.resource < 0.9995, "stone + entry shock apply immediate one-shot event loss on harrowDiscs")
check(cleanDiscState.stress > 0.005, "stone + entry shock build stress immediately on harrowDiscs")
local afterEventDisc = cleanDiscState.resource
-- Subsequent tick with NO new events must not re-consume the same stone/entry events:
setTime(20250)
cleanDisc:adsImplementUpdate(250, false)
check(math.abs(afterEventDisc - cleanDiscState.resource) < 0.0001, "event impact consumed once per component")

-- 3F. Excluded implement clears componentDebug & skips wear
cleanDisc:setADSImplementPlayerExcluded(true)
local excludedResBefore = cleanDiscState.resource
ADS_Components.update(cleanDisc, 3600000, { inactive = false, isUnderRoof = false })
equal(cleanDiscState.resource, excludedResBefore, "excluded implement skips component wear")
equal(next(cleanDisc.spec_AdvancedDamageSystemImplement.componentDebug), nil, "excluded implement clears componentDebug")

-- ==========================================================
-- 4. SAVEGAME & NETWORK STREAM SYMMETRY
-- ==========================================================

do
    local saved = makeMemoryXml()
    local key = "vehicles.vehicle(3)"
    ADS_Components.getComponentState(seeder, "seedMeter").resource = 0.72
    seeder:saveToXMLFile(saved, key .. ".AdvancedDamageSystemImplement")
    local function drill(id, server)
        return makeImplement({
            uniqueId = id, isServer = server, isClient = not server,
            configFileName = "xml/seeder.xml", spec_sowingMachine = {},
            spec_workArea = {workAreas = {{type = WorkAreaType.SOWINGMACHINE}}},
            savegame = server and {xmlFile = saved, key = key, resetVehicles = false} or nil
        })
    end
    local restored, peer = drill("seed_saved", true), drill("seed_peer", false)
    local stream = makeStream()
    restored:onWriteStream(stream, {})
    peer:onReadStream(stream, {})
    equal(stream.index, #stream, "drill full stream symmetry")
    near(ADS_Components.getComponentState(peer, "seedMeter").resource, 0.72, "saved meter reaches peer", 0.001)
    local update = makeStream()
    ADS_Components.getComponentState(restored, "seedMeter").resource = 0.46
    restored:onWriteUpdateStream(update, {getIsServer = function() return false end},
        restored.spec_AdvancedDamageSystemImplement.adsDirtyFlag_components)
    peer:onReadUpdateStream(update, 0, {getIsServer = function() return true end})
    equal(update.index, #update, "drill delta stream symmetry")
    near(ADS_Components.getComponentState(peer, "seedMeter").resource, 0.46, "updated meter reaches peer", 0.001)
end

local saveXml = makeMemoryXml()
cleanDisc:setADSImplementPlayerExcluded(false)
cleanDisc:saveToXMLFile(saveXml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
check(saveXml.data["vehicles.vehicle(0).ADSImplement#componentsState"] ~= nil, "savegame writes #componentsState")

local loadedDisc = makeImplement({
    uniqueId = "imp_loaded",
    configFileName = "xml/trailed_disc.xml",
    spec_cultivator = { useDeepMode = false, isSubsoiler = false },
    spec_wheels = makeWheelSpec(0.50, 2),
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } } },
    savegame = { xmlFile = saveXml, key = "vehicles.vehicle(0)", resetVehicles = false }
})
near(ADS_Components.getComponentState(loadedDisc, "harrowDiscs").resource, cleanDiscState.resource, "save/load preserves harrowDiscs resource", 0.001)
near(ADS_Components.getComponentState(loadedDisc, "harrowDiscs").stress, cleanDiscState.stress, "save/load preserves harrowDiscs stress", 0.001)

-- Legacy save without #componentStateVersion initializes from operatingTime (10h in ms)
local legacyXml = makeMemoryXml()
local legacyCult = makeImplement({
    uniqueId = "imp_legacy",
    configFileName = "xml/trailed_cultivator.xml",
    operatingTime = 10 * 3600 * 1000,
    spec_cultivator = { isSubsoiler = false, useDeepMode = true },
    savegame = { xmlFile = legacyXml, key = "vehicles.vehicle(1)", resetVehicles = false }
})
check(ADS_Components.getComponentState(legacyCult, "cultivatorTines").resource < 1.0, "legacy save initializes worn components from operatingTime")

-- A pre-existing subsoiler can acquire a bearing component from its rear
-- packer, with no change to the save or network schema.
do
    local old = ADS_Components.getComponentState(rigidSubsoiler, "subsoilerShanks")
    old.resource, old.stress = 0.63, 0.07
    local oldSave = makeMemoryXml()
    local key = "vehicles.vehicle(2)"
    local parts = rigidSubsoiler.spec_AdvancedDamageSystemImplement.components
    local oldFrame = parts.implementFrame
    parts.implementFrame = nil
    rigidSubsoiler:saveToXMLFile(oldSave, key .. ".AdvancedDamageSystemImplement")
    parts.implementFrame = oldFrame

    local bearingNode = 1999
    local originalGetName = getName
    getName = function(node)
        if node == bearingNode then return "rearPacker" end
        return originalGetName ~= nil and originalGetName(node) or ""
    end
    -- Pose visibility is never used to decide whether to load and sync the component.
    local originalGetVisibility = getVisibility
    getVisibility = function(node) assert(node ~= bearingNode, "visibility must stay out of component detection") end

    local options = {
        uniqueId = "imp_sub_packer",
        configFileName = "xml/subsoiler.xml",
        spec_cultivator = {isSubsoiler = true},
        spec_speedRotatingParts = {speedRotatingParts = {{repr = bearingNode}}},
        savegame = {xmlFile = oldSave, key = key, resetVehicles = false}
    }
    local sub = makeImplement(options)
    local bearing = ADS_Components.getComponentState(sub, "implementToolBearings")
    check(bearing ~= nil, "a cultivator-style implement with a packer acquires the bearing component")
    near(bearing.resource, 0.63, "new component inherits condition from the existing save", 0.001)
    near(ADS_Components.getComponentState(sub, "implementFrame").resource, 0.63,
        "an older save acquires a frame at its previously recorded condition", 0.001)
    near(ADS_Components.getComponentState(sub, "subsoilerShanks").stress, 0.07,
        "migration preserves existing component stress", 0.001)
    bearing.resource = 0.41
    sub:saveToXMLFile(oldSave, key .. ".AdvancedDamageSystemImplement")
    options.uniqueId = "imp_sub_packer_reload"
    local reloaded = makeImplement(options)
    near(ADS_Components.getComponentState(reloaded, "implementToolBearings").resource, 0.41,
        "reload preserves the packer bearings' own resource", 0.001)

    options.uniqueId, options.isServer, options.isClient, options.savegame = "imp_sub_packer_client", false, true, nil
    local client = makeImplement(options)
    local stream = makeStream()
    reloaded:onWriteStream(stream, {})
    client:onReadStream(stream, {})
    equal(stream.index, #stream, "packer bearing state round-trips the existing stream")
    near(ADS_Components.getComponentState(client, "implementToolBearings").resource, 0.41,
        "connected client receives the retained bearing resource", 0.001)

    options.uniqueId, options.isServer, options.isClient = "imp_explicit_bearings", true, false
    options.spec_speedRotatingParts = nil
    options.i3dMappings = {adsGreaseToolBearings = {nodeId = bearingNode}}
    local mapped = makeImplement(options)
    check(ADS_Components.hasComponent(mapped, "implementToolBearings"), "an authored grease node also enables the component")
    options.uniqueId, options.configFileName = "imp_plain_seeder", "xml/seeder.xml"
    options.spec_cultivator, options.spec_sowingMachine = nil, {}
    local seeder = makeImplement(options)
    check(not ADS_Components.hasComponent(seeder, "implementToolBearings"), "an authored node does not enable unsupported equipment")
    getName, getVisibility = originalGetName, originalGetVisibility
end

-- Full stream sync (onWriteStream / onReadStream) & dirty update stream (onWriteUpdateStream / onReadUpdateStream)
local netClient = makeImplement({
    uniqueId = "imp_net_client",
    isServer = false,
    isClient = true,
    configFileName = "xml/trailed_disc.xml",
    spec_cultivator = { useDeepMode = false, isSubsoiler = false },
    spec_wheels = makeWheelSpec(0.50, 2),
    spec_attachable = { inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = nil } } }
})
local joinStream = makeStream()
loadedDisc:onWriteStream(joinStream, {})
netClient:onReadStream(joinStream, {})
equal(joinStream.index, #joinStream, "onReadStream consumes exact bytes written by onWriteStream")
near(ADS_Components.getComponentState(netClient, "harrowDiscs").resource, cleanDiscState.resource, "full stream syncs harrowDiscs resource", 0.001)

loadedDisc.spec_AdvancedDamageSystemImplement.components.harrowDiscs.resource = 0.52
local updateStream = makeStream()
local c2sConn = { getIsServer = function() return true end }
local s2cConn = { getIsServer = function() return false end }
local mask = loadedDisc.spec_AdvancedDamageSystemImplement.adsDirtyFlag_components
loadedDisc:onWriteUpdateStream(updateStream, s2cConn, mask)
netClient:onReadUpdateStream(updateStream, 0, c2sConn)
equal(updateStream.index, #updateStream, "onReadUpdateStream consumes exact bytes written by onWriteUpdateStream")
near(ADS_Components.getComponentState(netClient, "harrowDiscs").resource, 0.52, "dirty update stream syncs updated component resource", 0.001)

-- The tractor's attachment selects a loader, but the loader owns its parts and save state.
local debugFrontLoader
do
    local cylinderId, pinsId = "workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"
    local bracketType = AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER
    local toolType = AttacherJoints.JOINTTYPE_FRONTLOADER
    local function makeFrontLoader(options)
        local toolJoint = {jointType = toolType}
        options.typeName = "baler" -- A child XML can declare an unrelated type name.
        options.spec_attachable = {inputAttacherJoints = {{jointType = bracketType}}}
        options.spec_attacherJoints = {attacherJoints = {toolJoint}}
        options.spec_cylindered = {movingTools = {{axis = "CUSTOM_LIFT", rotSpeed = 1, attacherJoints = {toolJoint}}}}
        return makeImplement(options)
    end

    local saveKey = "vehicles.vehicle(0)"
    local legacyXml = makeMemoryXml()
    legacyXml:setValue(saveKey .. ".ADSImplement#componentStateVersion", ADS_Components.STATE_VERSION)
    legacyXml:setValue(saveKey .. ".ADSImplement#componentsState", "")
    local loader = makeFrontLoader({uniqueId = "frontLoaderOne", damageAmount = 0.25,
        savegame = {key = saveKey, xmlFile = legacyXml}})
    local otherLoader = makeFrontLoader({uniqueId = "frontLoaderTwo"})
    local tractor = {spec_AdvancedDamageSystem = {}, spec_attacherJoints = {
        attacherJoints = {{jointType = bracketType}, {jointType = AttacherJoints.JOINTTYPE_IMPLEMENT}},
        attachedImplements = {{jointDescIndex = 1, object = loader}}
    }}
    local attachment = tractor.spec_attacherJoints.attachedImplements[1]
    check(ADS_ImplementState.isTractorFrontLoader(loader), "detect loader from live hardware")
    equal(loader:getIsADSExcluded(), false, "enabled loader belongs to ADS without a tillage profile")
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), loader, "resolve the loader on the tractor bracket")
    local definitions = ADS_Components.getApplicableComponents(loader)
    equal(#definitions, 2, "loader gets only the existing boom parts")
    equal(definitions[1], ADS_Components.getComponentDefinition(cylinderId), "share the cylinder definition")
    equal(definitions[2], ADS_Components.getComponentDefinition(pinsId), "share the pin and bushing definition")
    near(ADS_Components.getComponentState(loader, cylinderId).resource, 0.75, "import old native cylinder wear")
    near(ADS_Components.getComponentState(loader, pinsId).resource, 0.75, "import old native pin wear")
    near(loader.spec_AdvancedDamageSystemImplement.conditionLevel, 0.75, "include loader parts in its own condition")
    equal(ADS_Components.getComponentState(tractor, cylinderId), nil, "the tractor receives no duplicate cylinder state")

    attachment.jointDescIndex = 2
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), nil, "ignore a connection away from the loader bracket")
    attachment.jointDescIndex, attachment.object = 1, otherLoader
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), otherLoader, "replacement loader becomes the tractor target")
    near(ADS_Components.getComponentState(otherLoader, cylinderId).resource, 1, "replacement uses its own condition")

    function otherLoader:getAttacherVehicle() return tractor end
    local otherCylinder = ADS_Components.getComponentState(otherLoader, cylinderId)
    otherCylinder.resource = 0.62
    check(otherLoader:setADSImplementPlayerExcluded(true), "the loader can be excluded while mounted")
    equal(otherLoader:getIsADSExcluded(), true, "manually excluded loader leaves ADS")
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), nil, "excluded loader leaves the tractor service targets")
    AdvancedDamageSystemImplement.updateScheduledSimulation(otherLoader, 3600000)
    equal(otherLoader.spec_AdvancedDamageSystemImplement.adsUpdateSchedule, nil, "excluded loader skips simulation")
    check(otherLoader:setADSImplementPlayerExcluded(false), "the same loader can be re-enabled")
    equal(otherLoader:getIsADSExcluded(), false, "re-enabled loader returns to ADS")
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), otherLoader, "the tractor sees the re-enabled loader")
    near(otherCylinder.resource, 0.62, "the loader keeps its cylinder condition across exclusion")

    -- MX U410 with its MX carrier selected: only the custom output is loaded.
    local mxJoint = {jointType = 6}
    local mxLoader = makeImplement({uniqueId = "mxU410", name = "MX U410", typeName = "attachableFrontloader",
        spec_attachable = {inputAttacherJoints = {{jointType = bracketType}}},
        spec_attacherJoints = {attacherJoints = {mxJoint}},
        spec_cylindered = {movingTools = {
            {axis = "AXIS_FRONTLOADER_ARM", rotSpeed = 1, attacherJoints = {mxJoint}},
            {axis = "AXIS_FRONTLOADER_TOOL", rotSpeed = 1, attacherJoints = {mxJoint}}
        }}
    })
    attachment.object = mxLoader
    equal(ADS_ImplementState.getAttachedFrontLoader(tractor), mxLoader, "resolve a loader with the selected MX carrier")
    equal(#ADS_Components.getApplicableComponents(mxLoader), 2, "custom carrier gets the shared boom components")
    debugFrontLoader = mxLoader

    local bucket = makeImplement({uniqueId = "loaderBucket",
        spec_attachable = {inputAttacherJoints = {{jointType = mxJoint.jointType}, {jointType = toolType}}},
        spec_cylindered = {movingTools = {{axis = "AXIS_FRONTLOADER_TOOL2", rotSpeed = 1}}}
    })
    check(not ADS_ImplementState.isTractorFrontLoader(bucket), "the loader tool is not a loader")
    equal(#ADS_Components.getApplicableComponents(bucket), 0, "loader tool receives no boom parts")
    local adapter = makeImplement({uniqueId = "loaderAdapter",
        spec_attachable = {inputAttacherJoints = {{jointType = bracketType}}},
        spec_attacherJoints = {attacherJoints = {mxJoint}},
        spec_cylindered = {movingTools = {{axis = "SUPPORT_LOCK", animSpeed = 1}}}
    })
    check(not ADS_ImplementState.isTractorFrontLoader(adapter), "an unrelated moving tool does not qualify as a driven carrier")

    dofile("scripts/core/ADS_VehiclePerformance.lua")
    local failureId = "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE"
    check(ADS_VehiclePerformance.addBreakdown(loader, failureId, {breakdownProgress = 0.45}),
        "a front loader receives its own cylinder failure")
    local saved = makeMemoryXml()
    loader:saveToXMLFile(saved, saveKey .. ".AdvancedDamageSystemImplement")
    local restored = makeFrontLoader({uniqueId = "frontLoaderRestored", damageAmount = 0.9,
        savegame = {key = saveKey, xmlFile = saved}})
    near(ADS_Components.getComponentState(restored, cylinderId).resource, 0.75, "saved ADS state takes precedence over native damage")
    near(restored.spec_AdvancedDamageSystemImplement.activeBreakdowns[failureId].breakdownProgress, 0.45,
        "loader failure survives save/load")
    local client = makeFrontLoader({uniqueId = "frontLoaderClient", isServer = false, isClient = true})
    local initial = makeStream()
    restored:onWriteStream(initial, {})
    client:onReadStream(initial, {})
    equal(initial.index, #initial, "front loader initial stream stays aligned")
    near(ADS_Components.getComponentState(client, cylinderId).resource, 0.75, "sync restored loader component to the client")
    near(client.spec_AdvancedDamageSystemImplement.activeBreakdowns[failureId].breakdownProgress, 0.45,
        "loader failure reaches the joining client")
    ADS_Components.getComponentState(restored, pinsId).resource = 0.42
    check(ADS_Components.markDirty(restored), "changing the loader part raises its component dirty flag")
    local update = makeStream()
    restored:onWriteUpdateStream(update, s2cConn, restored.spec_AdvancedDamageSystemImplement.adsDirtyFlag_components)
    client:onReadUpdateStream(update, 0, c2sConn)
    equal(update.index, #update, "front loader update stream stays aligned")
    near(ADS_Components.getComponentState(client, pinsId).resource, 0.42, "sync changed loader part to the client")
    check(ADS_VehiclePerformance.setBreakdownProgress(restored, failureId, 1),
        "the loader's failure can reach the terminal stage")
    local effectsUpdate = makeStream()
    restored:onWriteUpdateStream(effectsUpdate, s2cConn, restored.spec_AdvancedDamageSystemImplement.adsDirtyFlag_effects)
    client:onReadUpdateStream(effectsUpdate, 0, c2sConn)
    equal(effectsUpdate.index, #effectsUpdate, "front loader failure update stream stays aligned")
    near(ADS_VehiclePerformance.resolveEffect(client, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT").value, 1,
        "the connected client resolves the received terminal loader effect")
end

-- ==========================================================
-- 5. ADS_DEBUG_PANEL IMPLEMENT COMPONENTS UI
-- ==========================================================

ADS_Consumables = { getLowestSupportedLubricationLevel = function() return 1.0 end }
ADS_VehiclePerformance = {
    RUNTIME_STATE_DEFINITIONS = {},
    EffectRegistry = {},
    CONDITION_KINDS = { COMPONENT = "component" },
    ConditionRegistry = {},
    getConditionDefinition = function() return nil end,
    getResolvedEffects = function() return {} end,
    getActiveEffects = function() return {} end,
    getActiveEffectDisplayEntries = function() return {} end
}
AdvancedDamageSystem.getSimulationUpdateMode = function() return "active", 250, 0 end
ADS_Config.DEBUG = true
g_currentMission.isMasterUser = true
RenderText = { ALIGN_LEFT = 0, VERTICAL_ALIGN_TOP = 0 }
setTextVerticalAlignment = noop
g_i18n = {
    hasText = function(_, key) return key == "ads_debug_event_impact_format" end,
    getText = function(_, key)
        if key == "ads_debug_update_interval" then return "%s | %d ms" end
        if key == "ads_debug_update_waiting" then return "waiting %ds" end
        if key == "ads_debug_event_impact_format" then return "%s: -%.2f%% res / +%.2f%% str [I=%.2f]" end
        return tostring(key)
    end
}
local hostTractor = {
    isServer = true,
    rootNode = 1,
    getFormattedOperatingTime = function() return 0 end,
    getOperatingTime = function(self) return 0 end,
    getIsAIActive = function() return false end,
    spec_AdvancedDamageSystem = {
        currentState = AdvancedDamageSystem.STATUS.READY,
        isImplementLowered = true,
        isImplementOperating = true,
        isImplementLifted = false,
        operatingMass = 2500,
        liftedMass = 0,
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
        implements = { { name = "Trailed Disc", mass = 2500, jointTypeId = 1, isLowered = true, supportWheelCount = 2 } },
        implementObjects = { loadedDisc },
        adsVehicleCapabilities = {},
        components = {},
        factors = {},
        activeBreakdowns = {},
        componentSystemResources = {},
        conditionLevel = 1.0
    },
    getFullName = function() return "Test Tractor" end,
    getMotor = function() return {} end,
    getIsADSExcluded = function() return false end,
    getHydraulicSystems = function() return {} end,
    getMotorLoadPercentage = function() return 0.3 end,
    getLastSpeed = function() return 10 end
}
ADS_DebugPanel.getVehicleTypeCategoryLabel(hostTractor)
local hud = {
    vehicle = hostTractor,
    text = { normalSize = 0.014 },
    panelBackgroundRounded = nil
}
ADS_DebugPanel.initialize(hud)
hud.debugMouse = { cursorActive = true }
local sectionStates = ADS_DebugPanel.getSectionStates(hud)
sectionStates.components = true
ADS_DebugPanel.setVisible(hud, true)

local function findHudButton(buttonId)
    for _, btn in ipairs((hud.activeVehicleDebugCache and hud.activeVehicleDebugCache.buttons) or {}) do
        if btn.id == buttonId then
            return btn
        end
    end
    return nil
end

local function clickHudButton(btn)
    local cx = btn.x + btn.width * 0.5
    local cy = btn.y + btn.height * 0.5
    ADS_DebugPanel.onMouseEvent(hud, cx, cy, true, false, Input.MOUSE_BUTTON_LEFT)
    ADS_DebugPanel.onMouseEvent(hud, cx, cy, false, true, Input.MOUSE_BUTTON_LEFT)
end

local function hasLineContaining(substr)
    for _, item in ipairs(renderedTexts) do
        if item.text:find(substr, 1, true) ~= nil then
            return true
        end
    end
    return false
end

-- 1) COMPONENTS section: head vehicle expanded by default, implement collapsed by default.
renderedTexts = {}
renderedRects = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)

local loadedCompCount = #ADS_Components.getApplicableComponents(loadedDisc)
check(hasLineContaining("[-] Test Tractor (Vehicle |"), "Components renders head vehicle subsection expanded by default")
check(hasLineContaining("[+] ") and hasLineContaining(string.format("(Implement | %d comps |", loadedCompCount)),
    "Components renders implement subsection collapsed by default")
check(not hasLineContaining("Harrow Discs"), "Collapsed implement components subsection hides rows until expanded")

-- Clicking default-expanded vehicle subsection collapses it on the first click.
local compVehBtn = findHudButton("components:vehicle")
check(compVehBtn ~= nil, "Components registers collapsible subsection button for head vehicle")
clickHudButton(compVehBtn)
equal(sectionStates["components:vehicle"], false, "clicking default-expanded vehicle subsection collapses it on first click")

-- Redraw before clicking the next button because onMouseEvent invalidates cached button bounds.
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("[+] Test Tractor (Vehicle |"), "Collapsed vehicle components subsection updates marker to [+]")

-- Clicking default-collapsed implement subsection expands it on the first click.
local compImplBtn = findHudButton("components:impl:imp_loaded")
check(compImplBtn ~= nil, "Components registers collapsible subsection button for attached implement")
clickHudButton(compImplBtn)
equal(sectionStates["components:impl:imp_loaded"], true, "clicking collapsed implement components subsection expands it")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("Harrow Discs"), "Expanded implement components subsection renders component rows")
check(hasLineContaining("prof=discHarrow"), "Expanded implement components subsection renders prof=discHarrow summary")

-- Clicking an implementComponent button selects it via registered implementComponentKey.
local discCompBtn = findHudButton("implementComponent:imp_loaded:harrowDiscs")
check(discCompBtn ~= nil, "Components registers implementComponent button for imp_loaded:harrowDiscs")
clickHudButton(discCompBtn)
equal(hud.debugSelectedImplementComponentKey, "imp_loaded:harrowDiscs",
    "clicking implementComponent button sets debugSelectedImplementComponentKey")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("life=50h") and hasLineContaining("Stone Impact"),
    "DebugPanel renders selected implement component factor & event detail line")

-- 2) FACTORS section: collapsible subsections for head vehicle and implement.
sectionStates.components = false
sectionStates.factors = true
hud.activeVehicleDebugCache.lastUpdateTime = -math.huge
hud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("[-] Test Tractor (Vehicle |"), "Factors renders default-expanded vehicle subsection")
check(hasLineContaining("[+] ") and hasLineContaining("(Implement |"), "Factors renders default-collapsed implement subsection")
local facVehBtn = findHudButton("factors:vehicle")
local facImplBtn = findHudButton("factors:impl:imp_loaded")
check(facVehBtn ~= nil and facImplBtn ~= nil, "Factors registers collapsible buttons for both vehicle and implement")
clickHudButton(facImplBtn)
equal(sectionStates["factors:impl:imp_loaded"], true, "clicking implement factors subsection expands it")

-- 3) ACTIVE STATES & ACTIVE EFFECTS sections: collapsible per-machine subsections (ready for Stage 5).
sectionStates.factors = false
sectionStates.states = true
sectionStates.effects = true
hud.activeVehicleDebugCache.lastUpdateTime = -math.huge
hud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)

check(hasLineContaining("[-] Test Tractor (Vehicle | breakdowns=0, states=0)"), "Active States renders vehicle subsection expanded")
check(hasLineContaining("[+] ") and hasLineContaining("(Implement | breakdowns=0, states=0)"), "Active States renders implement subsection collapsed")
check(hasLineContaining("No active breakdowns or states"), "Empty expanded vehicle states shows placeholder text")
check(hasLineContaining("[-] Test Tractor (Vehicle | effects=0)"), "Active Effects renders vehicle subsection expanded")
check(hasLineContaining("[+] ") and hasLineContaining("(Implement | effects=0)"), "Active Effects renders implement subsection collapsed")
check(hasLineContaining("No active effects"), "Empty expanded vehicle effects shows placeholder text")

-- Stage 5 readiness: populate a breakdown on the implement and expand both implement subsections.
loadedDisc.spec_AdvancedDamageSystemImplement.activeBreakdowns = {
    TEST_IMPL_BREAKDOWN = { breakdownProgress = 0.45, componentId = "harrowDiscs", isVisible = true }
}
local stateImplBtn = findHudButton("states:impl:imp_loaded")
check(stateImplBtn ~= nil, "States registers collapsible button for implement")
clickHudButton(stateImplBtn)
equal(sectionStates["states:impl:imp_loaded"], true, "clicking implement states subsection expands it")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
local effectImplBtn = findHudButton("effects:impl:imp_loaded")
check(effectImplBtn ~= nil, "Effects registers collapsible button for implement")
clickHudButton(effectImplBtn)
equal(sectionStates["effects:impl:imp_loaded"], true, "clicking implement effects subsection expands it")

renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("[-] ") and hasLineContaining("(Implement | breakdowns=1, states=0)"),
    "Expanded implement states subsection reflects implement activeBreakdowns count")
check(hasLineContaining("TEST IMPL BREAKDOWN"), "Expanded implement states subsection renders implement breakdown label")
check(hasLineContaining("45.0%"), "Expanded implement states subsection renders breakdown progress")

-- Step 8: Economy balance, unclamped laborHours, and single lubrication config checks.
do
    local hosesDef = ADS_Components.getComponentDefinition("implementHydraulicHoses")
    local frameDef = ADS_Components.getComponentDefinition("implementFrame")
    near(hosesDef.workshop.laborHours.repair, 0.6, "unclamped hose repair hours preserve 0.6")
    near(hosesDef.workshop.laborHours.replacement, 0.8, "unclamped hose replacement hours preserve 0.8")
    near(hosesDef.workshop.priceRatio, 0.05, "balanced hose priceRatio = 0.05")
    near(frameDef.workshop.laborHours.repair, 2.0, "balanced frame repair hours = 2.0")
    near(frameDef.workshop.laborHours.replacement, 3.0, "balanced frame replacement hours = 3.0")
    near(frameDef.workshop.priceRatio, 0.32, "balanced frame priceRatio = 0.32")

    local discRatioSum = 0
    for _, def in ipairs(ADS_Components.getApplicableComponents(trailedDisc)) do
        discRatioSum = discRatioSum + (tonumber(def.workshop and def.workshop.priceRatio) or 0)
    end
    near(discRatioSum, 0.85, "5-component disc harrow base priceRatio sums to ~0.85 like a tractor")

    local sizes = ADS_Config.SPARE_PARTS_BOX.COMPONENT_SIZES
    local expectedSizes = {
        implementFrame = "L",
        implementRunningGear = "L",
        rollerDrums = "L",
        implementHydraulicCylinders = "L",
        plowShares = "M",
        subsoilerShanks = "M",
        harrowDiscs = "M",
        cultivatorTines = "M",
        implementHydraulicHoses = "M",
        implementToolBearings = "S"
    }
    for componentId, expectedSize in pairs(expectedSizes) do
        equal(sizes[componentId], expectedSize, "SPARE_PARTS_BOX size for " .. componentId)
    end
end

-- The tractor panel groups the attached loader's parts, states and effects by name.
hostTractor.spec_AdvancedDamageSystem.implementObjects = {debugFrontLoader}
hostTractor.spec_AdvancedDamageSystem.implements = {{name = "MX U410"}}
sectionStates.states, sectionStates.effects = false, false
sectionStates.components, sectionStates.implements = true, true
hud.activeVehicleDebugCache.lastUpdateTime = -math.huge
hud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(hasLineContaining("prof=frontLoader"), "implement diagnostics report frontLoader instead of the tillage profile")
local loaderButton = findHudButton("components:impl:mxU410")
check(loaderButton ~= nil and hasLineContaining("MX U410 (Implement | 2 comps"), "components lists the attached loader by name")
clickHudButton(loaderButton)
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(findHudButton("implementComponent:mxU410:workEquipmentHydraulicCylinders") ~= nil, "renders the loader cylinder row")
check(findHudButton("implementComponent:mxU410:workEquipmentPinsBushings") ~= nil, "renders the loader pivot row")

ADS_VehiclePerformance = nil
dofile("scripts/core/ADS_VehiclePerformance.lua")
sectionStates.states, sectionStates.effects = true, true
sectionStates["states:impl:mxU410"], sectionStates["effects:impl:mxU410"] = true, true
ADS_Components.getComponentState(debugFrontLoader, "workEquipmentPinsBushings").resource = 0
check(ADS_VehiclePerformance.addBreakdown(debugFrontLoader, "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE",
    {breakdownProgress = 0.50}), "the debug fixture can activate a real loader failure")
hud.activeVehicleDebugCache.lastUpdateTime = -math.huge
hud.activeVehicleDebugCache.commands = nil
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
check(findHudButton("states:impl:mxU410") ~= nil and hasLineContaining("MX U410 (Implement | breakdowns=1"),
    "Active States shows the loader and its own breakdown count")
check(hasLineContaining("50.0%") and hasLineContaining("150 ms reversal delay"),
    "Active States shows failure progress and the separately worn pivots")
check(findHudButton("effects:impl:mxU410") ~= nil and hasLineContaining("WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT"),
    "Active Effects renders the loader's resolved hydraulic effect")

hostTractor.spec_AdvancedDamageSystem.implementObjects = {}
hostTractor.spec_AdvancedDamageSystem.implements = {}
hud.activeVehicleDebugCache.lastUpdateTime = -math.huge
hud.activeVehicleDebugCache.commands = nil
ADS_DebugPanel.drawActiveVehicleHUD(hud)
equal(findHudButton("components:impl:mxU410"), nil, "detached loader is removed from the tractor component view")
equal(findHudButton("states:impl:mxU410"), nil, "detached loader leaves Active States")
equal(findHudButton("effects:impl:mxU410"), nil, "detached loader leaves Active Effects")

print(string.format("ADS_ImplementComponentsTest: %d checks passed", checks))

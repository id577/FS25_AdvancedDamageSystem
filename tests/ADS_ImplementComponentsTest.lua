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
        spec_fillUnit = opts.spec_fillUnit,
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
for _, id in ipairs({"implementFrame", "implementToolBearings", "seedOpeners", "seedRowUnits", "seedMeter", "seedMechanicalMeterDrive"}) do
    check(ADS_Components.hasComponent(seeder, id), "gravity drill has " .. id)
end
for _, id in ipairs({"seedMechanicalFan", "seedHydraulicFan", "seedDistribution", "seedElectricMeterDrive", "seedHydraulicMeterDrive", "harrowDiscs", "implementRunningGear"}) do
    check(not ADS_Components.hasComponent(seeder, id), "gravity drill omits " .. id)
end
check(ADS_ImplementState.isStandaloneServiceImplement(seeder), "drill has standalone workshop access")

-- Check optional drives too, even when this particular drill does not have them.
equal(ADS_Components.getComponentIconPath("implementHydraulicHoses"),
    "images/icons/service/components/hydraulicHoses.dds", "implement and tractor hoses share artwork")
for _, part in ipairs(ADS_Components.ASSEMBLIES_BY_ID.implementSeeding.components) do
    local icon = part.id == "seedMechanicalFan" and "coolingFanDrive" or part.id
    local path = "images/icons/service/components/" .. icon .. ".dds"
    equal(ADS_Components.getComponentIconPath(part.id), path, "parts shop icon for " .. part.id)
    equal(part.icon, path, "seeding part and workshop use the same icon")
    local file = assert(io.open(path, "rb"))
    equal(file:read(4), "DDS ", "workshop texture for " .. part.id)
    file:close()
end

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

-- Seed openers wear configuration, ground engagement, reverse work in idle, transport idle, and events.
do
    local openersDef = ADS_Components.getComponentDefinition("seedOpeners")
    check(openersDef ~= nil, "seedOpeners definition is registered")
    equal(openersDef.activityMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT, "seedOpeners uses IMPLEMENT_GROUND_ENGAGEMENT")
    equal(openersDef.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, "seedOpeners uses IMPLEMENT_TRANSPORT idle mode")
    near(openersDef.idleWear, 0.04, "seedOpeners idleWear = 0.04")
    near(openersDef.passiveWear, 0.03, "seedOpeners passiveWear = 0.03")
    near(openersDef.nominalLife, 0.45, "seedOpeners nominalLife = 0.45")
    near(openersDef.stressMultiplier, 6.0, "seedOpeners stressMultiplier = 6.0")
    equal(openersDef.baseWearMultiplier, nil, "seedOpeners no longer uses zero baseWearMultiplier")
    near(openersDef.wearFactors.implementHardSurfaceDrag, 20.0, "seedOpeners hard surface multiplier")
    near(openersDef.wearFactors.implementReverseWork, 16.0, "seedOpeners reverse work multiplier")
    near(openersDef.wearFactors.implementTurnInSoil, 3.5, "seedOpeners turn in soil multiplier")
    near(openersDef.wearFactors.implementFrozenSoil, 3.5, "seedOpeners frozen soil multiplier")
    near(openersDef.wearFactors.implementWorkOverspeed, 2.0, "seedOpeners work overspeed multiplier")
    near(openersDef.wearFactors.implementWetSoil, 1.0, "seedOpeners wet soil multiplier")
    near(openersDef.wearFactors.implementLooseFasteners, 5.5, "seedOpeners loose fasteners multiplier")
    near(openersDef.wearFactors.implementVibration, 0.35, "seedOpeners vibration multiplier")
    near(openersDef.eventWearFactors.implementStoneImpact.resourceLoss, 0.00050, "seedOpeners stone impact resourceLoss")
    near(openersDef.eventWearFactors.implementStoneImpact.stress, 0.0060, "seedOpeners stone impact stress")
    near(openersDef.eventWearFactors.implementEntryShock.resourceLoss, 0.00025, "seedOpeners entry shock resourceLoss")
    near(openersDef.eventWearFactors.implementEntryShock.stress, 0.0030, "seedOpeners entry shock stress")

    local testSeeder = makeImplement({
        uniqueId = "imp_seed_openers_test",
        configFileName = "xml/seeder.xml",
        reliability = 1.0,
        spec_sowingMachine = {},
        spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    })
    local implSpec = testSeeder.spec_AdvancedDamageSystemImplement
    local openersState = ADS_Components.getComponentState(testSeeder, "seedOpeners")
    local baseWearPerHour = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.45)

    -- 1) Active work contact accrues base 1 / (100 * 0.45) resource loss per hour.
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    implSpec.operatingState.hasWorkContact = true
    implSpec.operatingState.hasHardSurfaceContact = false
    implSpec.factorFrame = {
        dt = 3600000,
        values = {},
        events = {},
        eventImpacts = {}
    }
    local beforeRes = openersState.resource
    ADS_Components.update(testSeeder, 3600000)
    near(beforeRes - openersState.resource, baseWearPerHour, "seedOpeners active work contact accrues nominalLife=0.45 wear")

    -- 2) Lowered reverse work in TRANSPORT (work areas inactive) applies implementReverseWork via idleWearFactors.
    openersState.resource = 1.0
    openersState.stress = 0.0
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    implSpec.operatingState.hasWorkContact = false
    implSpec.operatingState.hasHardSurfaceContact = false
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementReverseWork = 0.5,
            implementTurnInSoil = 1.0,
            implementFrozenSoil = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(testSeeder, 3600000)
    local expectedReverseLoss = (0.04 + 0.5 * 16.0) * baseWearPerHour
    near(1.0 - openersState.resource, expectedReverseLoss, "seedOpeners applies implementReverseWork in transport idle and skips soil-only factors")
    check(openersState.stress > 0, "seedOpeners reverse work adds operational stress")

    -- 3) Raised transport accrues only idleWear + vibration (ignores work-only factors).
    openersState.resource = 1.0
    openersState.stress = 0.0
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementVibration = 1.0,
            implementTurnInSoil = 1.0,
            implementWorkOverspeed = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(testSeeder, 3600000)
    local expectedTransportLoss = (0.04 + 1.0 * 0.35) * baseWearPerHour
    near(1.0 - openersState.resource, expectedTransportLoss, "seedOpeners transport idle applies idleWear + implementVibration only")

    -- 4) One-shot stone impact & entry shock reduce resource and add stress.
    openersState.resource = 1.0
    openersState.stress = 0.0
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    implSpec.operatingState.hasWorkContact = true
    implSpec.factorFrame = {
        dt = 1000,
        values = {},
        events = {},
        eventImpacts = {
            implementStoneImpact = { intensity = 1.0, count = 1, consumedBy = {} },
            implementEntryShock = { intensity = 0.5, count = 1, consumedBy = {} }
        }
    }
    ADS_Components.update(testSeeder, 1000)
    local expectedBase1s = baseWearPerHour / 3600
    local expectedEventLoss = 0.00050 + 0.00025 * 0.5 * 0.5
    near(1.0 - openersState.resource, expectedBase1s + expectedEventLoss,
        "seedOpeners applies full stone and half entry shock resource loss", 0.00000001)
    near(openersState.stress, 0.0060 + 0.0030 * 0.5 * 0.5,
        "seedOpeners applies full stone and half entry shock stress", 0.00000001)
end

-- Seed row units wear configuration, work contact, reverse work in idle, transport idle, and events.
do
    local rowUnitsDef = ADS_Components.getComponentDefinition("seedRowUnits")
    check(rowUnitsDef ~= nil, "seedRowUnits definition is registered")
    equal(rowUnitsDef.activityMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_GROUND_ENGAGEMENT, "seedRowUnits uses IMPLEMENT_GROUND_ENGAGEMENT")
    equal(rowUnitsDef.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, "seedRowUnits uses IMPLEMENT_TRANSPORT idle mode")
    near(rowUnitsDef.idleWear, 0.08, "seedRowUnits idleWear = 0.08")
    near(rowUnitsDef.passiveWear, 0.02, "seedRowUnits passiveWear = 0.02")
    near(rowUnitsDef.nominalLife, 0.75, "seedRowUnits nominalLife = 0.75")
    near(rowUnitsDef.stressMultiplier, 7.5, "seedRowUnits stressMultiplier = 7.5")
    equal(rowUnitsDef.baseWearMultiplier, nil, "seedRowUnits no longer uses zero baseWearMultiplier")
    near(rowUnitsDef.wearFactors.implementReverseWork, 14.0, "seedRowUnits reverse work multiplier")
    near(rowUnitsDef.wearFactors.implementHardSurfaceDrag, 10.0, "seedRowUnits hard surface multiplier")
    near(rowUnitsDef.wearFactors.implementTurnInSoil, 4.5, "seedRowUnits turn in soil multiplier")
    near(rowUnitsDef.wearFactors.implementWorkOverspeed, 3.2, "seedRowUnits work overspeed multiplier")
    near(rowUnitsDef.wearFactors.implementFrozenSoil, 2.2, "seedRowUnits frozen soil multiplier")
    near(rowUnitsDef.wearFactors.implementWetSoil, 1.2, "seedRowUnits wet soil multiplier")
    near(rowUnitsDef.wearFactors.implementJointGreaseDeficit, 4.5, "seedRowUnits joint grease deficit multiplier")
    near(rowUnitsDef.wearFactors.implementLooseFasteners, 6.5, "seedRowUnits loose fasteners multiplier")
    near(rowUnitsDef.wearFactors.implementVibration, 1.0, "seedRowUnits vibration multiplier")
    near(rowUnitsDef.eventWearFactors.implementStoneImpact.resourceLoss, 0.00035, "seedRowUnits stone impact resourceLoss")
    near(rowUnitsDef.eventWearFactors.implementStoneImpact.stress, 0.0055, "seedRowUnits stone impact stress")
    near(rowUnitsDef.eventWearFactors.implementEntryShock.resourceLoss, 0.00030, "seedRowUnits entry shock resourceLoss")
    near(rowUnitsDef.eventWearFactors.implementEntryShock.stress, 0.0040, "seedRowUnits entry shock stress")

    local testSeeder = makeImplement({
        uniqueId = "imp_seed_row_units_test",
        configFileName = "xml/seeder.xml",
        reliability = 1.0,
        spec_sowingMachine = {},
        spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    })
    local implSpec = testSeeder.spec_AdvancedDamageSystemImplement
    local rowUnitsState = ADS_Components.getComponentState(testSeeder, "seedRowUnits")
    local baseWearPerHour = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.75)

    -- 1) Active work contact accrues base 1 / (100 * 0.75) + active factor wear.
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    implSpec.operatingState.hasWorkContact = true
    implSpec.operatingState.hasHardSurfaceContact = false
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementTurnInSoil = 0.4,
            implementWorkOverspeed = 0.5,
            implementJointGreaseDeficit = 0.2
        },
        events = {},
        eventImpacts = {}
    }
    local beforeRes = rowUnitsState.resource
    ADS_Components.update(testSeeder, 3600000)
    local expectedWorkLoss = (1.0 + 0.4 * 4.5 + 0.5 * 3.2 + 0.2 * 4.5) * baseWearPerHour
    near(beforeRes - rowUnitsState.resource, expectedWorkLoss, "seedRowUnits active work accrues base + turn/overspeed/jointGrease wear")

    -- 2) Reverse work in TRANSPORT applies implementReverseWork via idleWearFactors and ignores work-only factors.
    rowUnitsState.resource = 1.0
    rowUnitsState.stress = 0.0
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    implSpec.operatingState.hasWorkContact = false
    implSpec.operatingState.hasHardSurfaceContact = false
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementReverseWork = 0.5,
            implementTurnInSoil = 1.0,
            implementJointGreaseDeficit = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(testSeeder, 3600000)
    local expectedReverseLoss = (0.08 + 0.5 * 14.0) * baseWearPerHour
    near(1.0 - rowUnitsState.resource, expectedReverseLoss, "seedRowUnits applies implementReverseWork in transport idle and skips work-only factors")
    check(rowUnitsState.stress > 0, "seedRowUnits reverse work adds operational stress")

    -- 3) Raised transport accrues only idleWear + vibration.
    rowUnitsState.resource = 1.0
    rowUnitsState.stress = 0.0
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementVibration = 1.0,
            implementTurnInSoil = 1.0,
            implementWorkOverspeed = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(testSeeder, 3600000)
    local expectedTransportLoss = (0.08 + 1.0 * 1.0) * baseWearPerHour
    near(1.0 - rowUnitsState.resource, expectedTransportLoss, "seedRowUnits transport idle applies idleWear + implementVibration only")

    -- 4) One-shot stone impact & entry shock reduce resource and add stress.
    rowUnitsState.resource = 1.0
    rowUnitsState.stress = 0.0
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    implSpec.operatingState.hasWorkContact = true
    implSpec.factorFrame = {
        dt = 1000,
        values = {},
        events = {},
        eventImpacts = {
            implementStoneImpact = { intensity = 1.0, count = 1, consumedBy = {} },
            implementEntryShock = { intensity = 0.5, count = 1, consumedBy = {} }
        }
    }
    ADS_Components.update(testSeeder, 1000)
    local expectedBase1s = baseWearPerHour / 3600
    local expectedEventLoss = 0.00035 + 0.00030 * 0.5 * 0.5
    near(1.0 - rowUnitsState.resource, expectedBase1s + expectedEventLoss,
        "seedRowUnits applies full stone and half entry shock resource loss", 0.00000001)
    near(rowUnitsState.stress, 0.0055 + 0.0040 * 0.5 * 0.5,
        "seedRowUnits applies full stone and half entry shock stress", 0.00000001)
end

-- Soil entry reaches the components through the normal implement update.
do
    local previousCatalogValue = ADS_VehicleProfile.getCatalogValue
    local profiles = {
        ["xml/entry_combined.xml"] = {
            ["seeding.isCombined"] = true,
            ["seeding.preparation"] = "roller"
        },
        ["xml/entry_hopper.xml"] = {
            ["seeding.isFrontHopper"] = true,
            ["seeding.preparation"] = "roller"
        }
    }
    ADS_VehicleProfile.getCatalogValue = function(vehicle, key)
        local profile = profiles[vehicle.configFileName]
        return profile and profile[key]
    end
    local sowingArea = {type = WorkAreaType.SOWINGMACHINE}
    local rollerArea = {type = WorkAreaType.ROLLER}
    local cases = {
        {
            name = "drill", hasRowUnits = true,
            spec_sowingMachine = {}, spec_workArea = {workAreas = {sowingArea}}
        },
        {
            name = "planter", hasRowUnits = true,
            spec_planter = {}, spec_workArea = {workAreas = {sowingArea}}
        },
        {
            name = "roller", hasRowUnits = false,
            spec_roller = {}, spec_workArea = {workAreas = {rollerArea}}
        },
        {
            name = "combined", hasRowUnits = false, excludedBy = "isCombined",
            spec_sowingMachine = {}, spec_roller = {}, spec_workArea = {workAreas = {rollerArea, sowingArea}}
        },
        {
            name = "hopper", hasRowUnits = false, excludedBy = "isFrontHopper",
            spec_fillUnit = {}, spec_roller = {}, spec_workArea = {workAreas = {rollerArea}}
        }
    }
    local eventId = "implementEntryShock"
    local tickMs = 250
    local start = missionTime
    for _, options in ipairs(cases) do
        local name = options.name
        options.uniqueId = "imp_entry_" .. name
        options.configFileName = "xml/entry_" .. name .. ".xml"
        local implement = makeImplement(options)
        local spec = implement.spec_AdvancedDamageSystemImplement
        local caps = spec.implementCapabilities
        if options.excludedBy ~= nil then
            check(caps.seeding and caps.seeding[options.excludedBy], name .. " uses the catalogued seeding profile")
        end
        equal(ADS_ImplementState.hasSeedRowUnits(caps), options.hasRowUnits, name .. " standalone row unit eligibility")
        spec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
        spec.operatingState.hasWorkContact = true
        spec.operatingState.speedKmh = 12

        check(ADS_Factors.recordImplementEntryShock(implement, 12, 12, missionTime), name .. " records entry shock")
        implement:adsImplementUpdate(tickMs, false)
        near(ADS_Factors.getFrame(implement).eventImpacts[eventId].intensity, 1, name .. " raw entry shock", 0.00000001)
        local rowMultiplier = options.hasRowUnits and 0.5 or 1
        local multipliers = {implementFrame = 1, implementToolBearings = rowMultiplier}
        if options.hasRowUnits then
            multipliers.seedOpeners = rowMultiplier
            multipliers.seedRowUnits = rowMultiplier
        end
        for id, multiplier in pairs(multipliers) do
            local label = name .. " " .. id
            local eventWear = ADS_Components.getComponentDefinition(id).eventWearFactors[eventId]
            local state = ADS_Components.getComponentState(implement, id)
            near(spec.componentDebug[id].eventResourceLoss, eventWear.resourceLoss * multiplier,
                label .. " entry resource loss", 0.00000001)
            near(state.stressHistory[eventId], eventWear.stress * multiplier,
                label .. " entry stress", 0.00000001)
        end

        setTime(missionTime + tickMs)
        implement:adsImplementUpdate(tickMs, false)
        local displayIntensity, held = ADS_Factors.getDisplayIntensity(implement, eventId, missionTime)
        near(displayIntensity, 1, name .. " retained diagnostic intensity", 0.00000001)
        check(held, name .. " displays the shock peak after event consumption")
        for id in pairs(multipliers) do
            near(spec.componentDebug[id].eventResourceLoss, 0, name .. " " .. id .. " consumes entry loss only once", 0.00000001)
        end
    end
    setTime(start)
    ADS_VehicleProfile.getCatalogValue = previousCatalogValue
end

-- Seed meter wear configuration, SEED_METER_ACTIVE gating across drive types, and transport idle.
do
    local meterDef = ADS_Components.getComponentDefinition("seedMeter")
    check(meterDef ~= nil, "seedMeter definition is registered")
    equal(meterDef.applicability, ADS_Components.APPLICABILITY.SEED_METER, "seedMeter uses SEED_METER applicability")
    equal(meterDef.activityMode, ADS_Components.ACTIVITY_MODES.SEED_METER_ACTIVE, "seedMeter uses SEED_METER_ACTIVE")
    equal(meterDef.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, "seedMeter uses IMPLEMENT_TRANSPORT idle mode")
    near(meterDef.idleWear, 0.03, "seedMeter idleWear = 0.03")
    near(meterDef.passiveWear, 0.03, "seedMeter passiveWear = 0.03")
    near(meterDef.nominalLife, 0.70, "seedMeter nominalLife = 0.70")
    near(meterDef.stressMultiplier, 8.0, "seedMeter stressMultiplier = 8.0")
    equal(meterDef.baseWearMultiplier, nil, "seedMeter no longer uses zero baseWearMultiplier")
    near(meterDef.wearFactors.implementWorkOverspeed, 3.5, "seedMeter work overspeed multiplier")
    near(meterDef.wearFactors.implementWetSoil, 0.5, "seedMeter wet soil multiplier")
    near(meterDef.wearFactors.implementLooseFasteners, 3.5, "seedMeter loose fasteners multiplier")
    near(meterDef.wearFactors.implementVibration, 0.8, "seedMeter vibration multiplier")
    equal(next(meterDef.eventWearFactors), nil, "seedMeter has no eventWearFactors")

    local testSeeder = makeImplement({
        uniqueId = "imp_seed_meter_test",
        configFileName = "xml/seeder.xml",
        reliability = 1.0,
        spec_sowingMachine = { needsActivation = true },
        spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    })
    local implSpec = testSeeder.spec_AdvancedDamageSystemImplement
    local meterState = ADS_Components.getComponentState(testSeeder, "seedMeter")
    local baseWearPerHour = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.70)

    -- 1) Active sowing gating: requires work contact, speedRatio > 0, turnedOn (when needsActivation), and meterDrive ~= "none".
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    implSpec.operatingState.hasWorkContact = true
    implSpec.operatingState.sowingAreaActive, implSpec.operatingState.seedSupplyActive = true, true
    implSpec.operatingState.speedRatio = 1.0
    testSeeder.turnedOn = false
    equal(ADS_Components.isComponentActive(testSeeder, meterDef), false, "seedMeter inactive while needsActivation and turned off")

    testSeeder.turnedOn = true
    for _, driveMode in ipairs({ "mechanical", "electric", "hydraulic" }) do
        implSpec.implementCapabilities.seeding.meterDrive = driveMode
        equal(ADS_Components.isComponentActive(testSeeder, meterDef), true, "seedMeter active for meterDrive=" .. driveMode)
    end
    implSpec.implementCapabilities.seeding.meterDrive = "none"
    equal(ADS_Components.isComponentActive(testSeeder, meterDef), false, "seedMeter inactive when meterDrive=none")

    implSpec.implementCapabilities.seeding.meterDrive = "mechanical"
    implSpec.operatingState.speedRatio = 0
    equal(ADS_Components.isComponentActive(testSeeder, meterDef), false, "seedMeter inactive when speedRatio == 0")

    implSpec.operatingState.speedRatio = 1.0
    implSpec.operatingState.hasWorkContact = false
    equal(ADS_Components.isComponentActive(testSeeder, meterDef), false, "seedMeter inactive without work contact")

    -- 2) Active sowing accrues base 1 / (100 * 0.70) + work factors.
    implSpec.operatingState.hasWorkContact = true
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementWorkOverspeed = 0.5,
            implementWetSoil = 0.4,
            implementLooseFasteners = 0.2
        },
        events = {},
        eventImpacts = {}
    }
    local beforeRes = meterState.resource
    ADS_Components.update(testSeeder, 3600000)
    local expectedWorkLoss = (1.0 + 0.5 * 3.5 + 0.4 * 0.5 + 0.2 * 3.5) * baseWearPerHour
    near(beforeRes - meterState.resource, expectedWorkLoss, "seedMeter active sowing accrues base + overspeed/wet/fasteners wear")
    near(meterState.stressHistory.implementWetSoil, 0.4 * 0.5 * baseWearPerHour * 8.0,
        "seedMeter records reduced wet soil stress")

    -- 3) Raised transport accrues idleWear (0.03) + vibration (0.8) only and ignores work-only factors.
    meterState.resource = 1.0
    meterState.stress = 0.0
    implSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    implSpec.operatingState.hasWorkContact = false
    implSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementVibration = 1.0,
            implementWorkOverspeed = 1.0,
            implementWetSoil = 1.0,
            implementLooseFasteners = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(testSeeder, 3600000)
    local expectedTransportLoss = (0.03 + 1.0 * 0.8) * baseWearPerHour
    near(1.0 - meterState.resource, expectedTransportLoss, "seedMeter transport idle applies idleWear + implementVibration only")
end

-- Three seed meter drive components: mechanical, electric, hydraulic (applicability, factor isolation, and transport).
do
    local mechDef = ADS_Components.getComponentDefinition("seedMechanicalMeterDrive")
    local elecDef = ADS_Components.getComponentDefinition("seedElectricMeterDrive")
    local hydDef = ADS_Components.getComponentDefinition("seedHydraulicMeterDrive")
    check(mechDef ~= nil and elecDef ~= nil and hydDef ~= nil, "all three meter drive definitions are registered")
    equal(ADS_Components.getComponentDefinition("seedMeterDrive"), nil, "legacy unified seedMeterDrive is removed")

    equal(mechDef.applicability, ADS_Components.APPLICABILITY.SEED_MECHANICAL_METER_DRIVE, "mech drive applicability")
    equal(elecDef.applicability, ADS_Components.APPLICABILITY.SEED_ELECTRIC_METER_DRIVE, "electric drive applicability")
    equal(hydDef.applicability, ADS_Components.APPLICABILITY.SEED_HYDRAULIC_METER_DRIVE, "hydraulic drive applicability")

    for _, def in ipairs({ mechDef, elecDef, hydDef }) do
        equal(def.activityMode, ADS_Components.ACTIVITY_MODES.SEED_METER_ACTIVE, def.id .. " uses SEED_METER_ACTIVE")
        equal(def.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, def.id .. " uses IMPLEMENT_TRANSPORT idle")
        near(def.idleWear, 0.03, def.id .. " idleWear = 0.03")
        equal(def.baseWearMultiplier, nil, def.id .. " has baseline wear enabled")
        equal(next(def.eventWearFactors), nil, def.id .. " has no eventWearFactors")
    end

    near(mechDef.nominalLife, 0.65, "mech drive nominalLife = 0.65")
    near(mechDef.stressMultiplier, 8.0, "mech drive stressMultiplier = 8.0")
    near(mechDef.passiveWear, 0.04, "mech drive passiveWear = 0.04")
    near(mechDef.wearFactors.implementChainGreaseDeficit, 4.0, "mech drive chain grease multiplier = 4.0")

    near(elecDef.nominalLife, 0.85, "electric drive nominalLife = 0.85")
    near(elecDef.stressMultiplier, 8.5, "electric drive stressMultiplier = 8.5")
    near(elecDef.passiveWear, 0.02, "electric drive passiveWear = 0.02")
    near(elecDef.wearFactors.implementVibration, 1.0, "electric drive vibration multiplier = 1.0")

    near(hydDef.nominalLife, 0.75, "hydraulic drive nominalLife = 0.75")
    near(hydDef.stressMultiplier, 9.0, "hydraulic drive stressMultiplier = 9.0")
    near(hydDef.passiveWear, 0.03, "hydraulic drive passiveWear = 0.03")
    near(hydDef.wearFactors.coldHydraulicOil, 18.0, "hydraulic drive cold oil multiplier = 18.0")
    near(hydDef.wearFactors.hydraulicOverheat, 22.0, "hydraulic drive overheat multiplier = 22.0")

    local function makeMeterDriveTestSeeder(driveMode, uid)
        local impl = makeImplement({
            uniqueId = uid,
            configFileName = "xml/seeder.xml",
            reliability = 1.0,
            spec_sowingMachine = {},
            spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
        })
        impl.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.meterDrive = driveMode
        ADS_Components.reconcileInstalledComponents(impl)
        return impl
    end

    local mechSeeder = makeMeterDriveTestSeeder("mechanical", "imp_drive_mech")
    local elecSeeder = makeMeterDriveTestSeeder("electric", "imp_drive_elec")
    local hydSeeder = makeMeterDriveTestSeeder("hydraulic", "imp_drive_hyd")
    local noneSeeder = makeMeterDriveTestSeeder("none", "imp_drive_none")

    check(ADS_Components.hasComponent(mechSeeder, "seedMechanicalMeterDrive")
        and not ADS_Components.hasComponent(mechSeeder, "seedElectricMeterDrive")
        and not ADS_Components.hasComponent(mechSeeder, "seedHydraulicMeterDrive"),
        "mechanical drill installs only seedMechanicalMeterDrive")
    check(ADS_Components.hasComponent(elecSeeder, "seedElectricMeterDrive")
        and not ADS_Components.hasComponent(elecSeeder, "seedMechanicalMeterDrive")
        and not ADS_Components.hasComponent(elecSeeder, "seedHydraulicMeterDrive"),
        "electric drill installs only seedElectricMeterDrive")
    check(ADS_Components.hasComponent(hydSeeder, "seedHydraulicMeterDrive")
        and not ADS_Components.hasComponent(hydSeeder, "seedMechanicalMeterDrive")
        and not ADS_Components.hasComponent(hydSeeder, "seedElectricMeterDrive"),
        "hydraulic drill installs only seedHydraulicMeterDrive")
    check(not ADS_Components.hasComponent(noneSeeder, "seedMechanicalMeterDrive")
        and not ADS_Components.hasComponent(noneSeeder, "seedElectricMeterDrive")
        and not ADS_Components.hasComponent(noneSeeder, "seedHydraulicMeterDrive"),
        "meterDrive=none installs no meter drive component")

    -- Mechanical drive wear: consumes chain grease deficit and wet soil factors.
    local mechSpec = mechSeeder.spec_AdvancedDamageSystemImplement
    local mechState = ADS_Components.getComponentState(mechSeeder, "seedMechanicalMeterDrive")
    local mechBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.65)
    mechSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    mechSpec.operatingState.hasWorkContact = true
    mechSpec.operatingState.sowingAreaActive, mechSpec.operatingState.seedSupplyActive = true, true
    mechSpec.operatingState.speedRatio = 1.0
    mechSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementChainGreaseDeficit = 0.5, implementWetSoil = 0.5,
            coldHydraulicOil = 1.0, hydraulicOverheat = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(mechSeeder, 3600000)
    near(1.0 - mechState.resource, (1.0 + 0.5 * 4.0 + 0.5 * 0.9) * mechBase,
        "mechanical drive applies chain grease deficit and wet soil wear")
    near(mechState.stressHistory.implementWetSoil, 0.5 * 0.9 * mechBase * 8.0,
        "mechanical drive records reduced wet soil stress")

    -- Electric drive wear: accrues base, overspeed and loose-fastener wear.
    local elecSpec = elecSeeder.spec_AdvancedDamageSystemImplement
    local elecState = ADS_Components.getComponentState(elecSeeder, "seedElectricMeterDrive")
    local elecBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.85)
    elecSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    elecSpec.operatingState.hasWorkContact = true
    elecSpec.operatingState.sowingAreaActive, elecSpec.operatingState.seedSupplyActive = true, true
    elecSpec.operatingState.speedRatio = 1.0
    elecSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementChainGreaseDeficit = 1.0,
            coldHydraulicOil = 1.0,
            hydraulicOverheat = 1.0,
            implementWorkOverspeed = 0.5,
            implementWetSoil = 0.5,
            implementLooseFasteners = 0.2
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(elecSeeder, 3600000)
    near(1.0 - elecState.resource, (1.0 + 0.5 * 2.8 + 0.2 * 3.5) * elecBase,
        "electric drive accrues base, overspeed and loose-fastener wear")
    equal(elecState.stressHistory.implementWetSoil, nil, "electric drive has no wet soil stress")

    -- Hydraulic drive wear: consumes coldHydraulicOil + hydraulicOverheat and ignores chain grease deficit.
    local hydSpec = hydSeeder.spec_AdvancedDamageSystemImplement
    local hydState = ADS_Components.getComponentState(hydSeeder, "seedHydraulicMeterDrive")
    local hydBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.75)
    hydSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    hydSpec.operatingState.hasWorkContact = true
    hydSpec.operatingState.sowingAreaActive, hydSpec.operatingState.seedSupplyActive = true, true
    hydSpec.operatingState.speedRatio = 1.0
    hydSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementChainGreaseDeficit = 1.0,
            coldHydraulicOil = 0.25,
            hydraulicOverheat = 0.1,
            implementWetSoil = 0.5
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(hydSeeder, 3600000)
    near(1.0 - hydState.resource, (1.0 + 0.25 * 18.0 + 0.1 * 22.0) * hydBase,
        "hydraulic drive applies cold/hot hydraulic oil factors and ignores chain grease deficit")
    equal(hydState.stressHistory.implementWetSoil, nil, "hydraulic drive has no wet soil stress")

    -- Raised transport accrues idleWear (0.03) + vibration (1.0 for electric, 0.8 for hydraulic) only.
    elecState.resource = 1.0
    elecSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    elecSpec.operatingState.hasWorkContact = false
    elecSpec.factorFrame = {
        dt = 3600000,
        values = { implementVibration = 1.0, implementWorkOverspeed = 1.0 },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(elecSeeder, 3600000)
    near(1.0 - elecState.resource, (0.03 + 1.0 * 1.0) * elecBase,
        "electric drive transport idle applies idleWear + implementVibration only")
end

-- Two seed fan components: mechanical (PTO) and hydraulic (SEED_FAN_ACTIVE gating, wear, events, and transport).
do
    local mechFanDef = ADS_Components.getComponentDefinition("seedMechanicalFan")
    local hydFanDef = ADS_Components.getComponentDefinition("seedHydraulicFan")
    check(mechFanDef ~= nil and hydFanDef ~= nil, "both seed fan definitions are registered")
    equal(ADS_Components.getComponentDefinition("seedFan"), nil, "legacy unified seedFan is removed")

    equal(mechFanDef.applicability, ADS_Components.APPLICABILITY.SEED_MECHANICAL_FAN, "mech fan applicability")
    equal(hydFanDef.applicability, ADS_Components.APPLICABILITY.SEED_HYDRAULIC_FAN, "hydraulic fan applicability")

    for _, def in ipairs({ mechFanDef, hydFanDef }) do
        equal(def.activityMode, ADS_Components.ACTIVITY_MODES.SEED_FAN_ACTIVE, def.id .. " uses SEED_FAN_ACTIVE")
        equal(def.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, def.id .. " uses IMPLEMENT_TRANSPORT idle")
        near(def.idleWear, 0.03, def.id .. " idleWear = 0.03")
        near(def.passiveWear, 0.03, def.id .. " passiveWear = 0.03")
        equal(def.baseWearMultiplier, nil, def.id .. " has baseline wear enabled")
    end

    near(mechFanDef.nominalLife, 0.75, "mech fan nominalLife = 0.75")
    near(mechFanDef.stressMultiplier, 8.5, "mech fan stressMultiplier = 8.5")
    near(mechFanDef.wearFactors.implementWorkOverspeed, 1.8, "mech fan overspeed multiplier = 1.8")
    equal(mechFanDef.wearFactors.implementWetSoil, nil, "mechanical fan omits wet soil")
    near(mechFanDef.wearFactors.implementLooseFasteners, 4.0, "mech fan loose fasteners multiplier = 4.0")
    near(mechFanDef.wearFactors.implementVibration, 0.8, "mech fan vibration multiplier = 0.8")
    near(mechFanDef.eventWearFactors.ptoEngagementShock.resourceLoss, 0.0010, "mech fan ptoEngagementShock resourceLoss")
    near(mechFanDef.eventWearFactors.ptoEngagementShock.stress, 0.0120, "mech fan ptoEngagementShock stress")

    near(hydFanDef.nominalLife, 0.80, "hydraulic fan nominalLife = 0.80")
    near(hydFanDef.stressMultiplier, 9.0, "hydraulic fan stressMultiplier = 9.0")
    near(hydFanDef.wearFactors.coldHydraulicOil, 24.0, "hydraulic fan cold oil multiplier = 24.0")
    near(hydFanDef.wearFactors.hydraulicOverheat, 28.0, "hydraulic fan overheat multiplier = 28.0")
    near(hydFanDef.wearFactors.implementWorkOverspeed, 1.5, "hydraulic fan overspeed multiplier = 1.5")
    equal(hydFanDef.wearFactors.implementWetSoil, nil, "hydraulic fan omits wet soil")
    near(hydFanDef.wearFactors.implementLooseFasteners, 4.0, "hydraulic fan loose fasteners multiplier = 4.0")
    near(hydFanDef.wearFactors.implementVibration, 0.8, "hydraulic fan vibration multiplier = 0.8")
    equal(next(hydFanDef.eventWearFactors), nil, "hydraulic fan has no eventWearFactors")

    local function makeFanTestSeeder(fanDrive, uid)
        local carrier = {
            motorStarted = true,
            getIsMotorStarted = function(self) return self.motorStarted end
        }
        local impl = makeImplement({
            uniqueId = uid,
            configFileName = "xml/seeder.xml",
            reliability = 1.0,
            attacherVehicle = carrier,
            rootVehicle = carrier,
            spec_sowingMachine = { needsActivation = true },
            spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
        })
        impl.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.fanDrive = fanDrive
        impl.spec_AdvancedDamageSystemImplement.hitchContext.isAttached = true
        impl.spec_AdvancedDamageSystemImplement.hitchContext.rootVehicle = carrier
        ADS_Components.reconcileInstalledComponents(impl)
        return impl, carrier
    end

    local mechFanSeeder, mechCarrier = makeFanTestSeeder("mechanical", "imp_fan_mech")
    local hydFanSeeder, hydCarrier = makeFanTestSeeder("hydraulic", "imp_fan_hyd")
    local noFanSeeder = makeFanTestSeeder("none", "imp_fan_none")

    check(ADS_Components.hasComponent(mechFanSeeder, "seedMechanicalFan")
        and not ADS_Components.hasComponent(mechFanSeeder, "seedHydraulicFan"),
        "mechanical fan seeder installs only seedMechanicalFan")
    check(ADS_Components.hasComponent(hydFanSeeder, "seedHydraulicFan")
        and not ADS_Components.hasComponent(hydFanSeeder, "seedMechanicalFan"),
        "hydraulic fan seeder installs only seedHydraulicFan")
    check(not ADS_Components.hasComponent(noFanSeeder, "seedMechanicalFan")
        and not ADS_Components.hasComponent(noFanSeeder, "seedHydraulicFan"),
        "fanDrive=none installs no fan component")

    -- SEED_FAN_ACTIVE gating checks:
    local mechSpec = mechFanSeeder.spec_AdvancedDamageSystemImplement
    local hydSpec = hydFanSeeder.spec_AdvancedDamageSystemImplement

    -- Detached or carrier motor off -> inactive.
    mechSpec.hitchContext.isAttached = false
    mechFanSeeder.turnedOn = true
    equal(ADS_Components.isComponentActive(mechFanSeeder, mechFanDef), false, "detached fan is inactive")
    mechSpec.hitchContext.isAttached = true
    mechCarrier.motorStarted = false
    equal(ADS_Components.isComponentActive(mechFanSeeder, mechFanDef), false, "fan inactive when carrier motor is off")
    mechCarrier.motorStarted = true
    mechFanSeeder.turnedOn = false

    -- Mechanical fan: active when PTO active OR turnedOn, even without work contact (headland / forgotten on road).
    mechSpec.operatingState.hasWorkContact = false
    mechSpec.operatingState.isPtoActive = false
    equal(ADS_Components.isComponentActive(mechFanSeeder, mechFanDef), false, "mech fan inactive when PTO and turnedOn are off")
    mechSpec.operatingState.isPtoActive = true
    equal(ADS_Components.isComponentActive(mechFanSeeder, mechFanDef), true, "mech fan active when PTO is active without work contact")
    mechSpec.operatingState.isPtoActive = false
    mechFanSeeder.turnedOn = true
    equal(ADS_Components.isComponentActive(mechFanSeeder, mechFanDef), true, "mech fan active when turned on without work contact")

    -- Hydraulic fan: active when turnedOn (even without work contact), or needsActivation == false + hasWorkContact.
    hydSpec.operatingState.hasWorkContact = false
    hydFanSeeder.turnedOn = false
    equal(ADS_Components.isComponentActive(hydFanSeeder, hydFanDef), false, "hyd fan inactive when turned off and needsActivation=true")
    hydFanSeeder.turnedOn = true
    equal(ADS_Components.isComponentActive(hydFanSeeder, hydFanDef), true, "hyd fan active when turned on without work contact")
    hydFanSeeder.turnedOn = false
    hydFanSeeder.spec_sowingMachine.needsActivation = false
    equal(ADS_Components.isComponentActive(hydFanSeeder, hydFanDef), false, "needsActivation=false hyd fan inactive without work contact")
    hydSpec.operatingState.hasWorkContact = true
    equal(ADS_Components.isComponentActive(hydFanSeeder, hydFanDef), true, "needsActivation=false hyd fan active during work contact")
    hydFanSeeder.spec_sowingMachine.needsActivation = true

    -- Mechanical fan wear & isolation: consumes ptoEngagementShock and ignores hydraulic oil factors.
    local mechFanState = ADS_Components.getComponentState(mechFanSeeder, "seedMechanicalFan")
    local mechFanBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.75)
    mechSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    mechSpec.operatingState.hasWorkContact = true
    mechSpec.factorFrame = {
        dt = 3600000,
        values = { coldHydraulicOil = 1.0, hydraulicOverheat = 1.0, implementWetSoil = 0.5 },
        events = {},
        eventImpacts = {
            ptoEngagementShock = { intensity = 0.5, count = 1, consumedBy = {} }
        }
    }
    ADS_Components.update(mechFanSeeder, 3600000)
    near(1.0 - mechFanState.resource, mechFanBase + 0.0010 * 0.5,
        "mech fan consumes ptoEngagementShock and ignores hydraulic oil factors")
    check(mechFanState.stress >= 0.006, "mech fan consumes ptoEngagementShock stress")
    equal(mechFanState.stressHistory.implementWetSoil, nil, "mechanical fan has no wet soil stress")

    -- Hydraulic fan wear & isolation: consumes coldHydraulicOil + hydraulicOverheat and ignores ptoEngagementShock.
    local hydFanState = ADS_Components.getComponentState(hydFanSeeder, "seedHydraulicFan")
    local hydFanBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.80)
    hydFanSeeder.turnedOn = true
    hydSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    hydSpec.operatingState.hasWorkContact = true
    hydSpec.factorFrame = {
        dt = 3600000,
        values = { coldHydraulicOil = 0.2, hydraulicOverheat = 0.1, implementWetSoil = 0.5 },
        events = {},
        eventImpacts = {
            ptoEngagementShock = { intensity = 1.0, count = 1, consumedBy = {} }
        }
    }
    ADS_Components.update(hydFanSeeder, 3600000)
    near(1.0 - hydFanState.resource, (1.0 + 0.2 * 24.0 + 0.1 * 28.0) * hydFanBase,
        "hyd fan consumes cold/hot hydraulic oil and ignores ptoEngagementShock")
    equal(hydFanState.stressHistory.implementWetSoil, nil, "hydraulic fan has no wet soil stress")

    -- Transport idle (turned off) applies idleWear (0.03) + vibration (0.8) only.
    hydFanState.resource = 1.0
    hydFanSeeder.turnedOn = false
    hydSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    hydSpec.operatingState.hasWorkContact = false
    hydSpec.factorFrame = {
        dt = 3600000,
        values = { implementVibration = 1.0, coldHydraulicOil = 1.0, implementWorkOverspeed = 1.0 },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(hydFanSeeder, 3600000)
    near(1.0 - hydFanState.resource, (0.03 + 1.0 * 0.8) * hydFanBase,
        "hyd fan transport idle applies idleWear + implementVibration only")
end

-- Seed distribution system: SEED_DISTRIBUTION_ACTIVE (including meterDrive=none bars), wear, and transport.
do
    equal(ADS_Components.ACTIVITY_MODES.SEEDING_PENDING, nil, "SEEDING_PENDING stub activity mode is removed")

    local distDef = ADS_Components.getComponentDefinition("seedDistribution")
    check(distDef ~= nil, "seedDistribution definition is registered")
    equal(distDef.applicability, ADS_Components.APPLICABILITY.SEED_DISTRIBUTION, "seedDistribution applicability")
    equal(distDef.activityMode, ADS_Components.ACTIVITY_MODES.SEED_DISTRIBUTION_ACTIVE, "seedDistribution uses SEED_DISTRIBUTION_ACTIVE")
    equal(distDef.idleMode, ADS_Components.ACTIVITY_MODES.IMPLEMENT_TRANSPORT, "seedDistribution uses IMPLEMENT_TRANSPORT idle")
    near(distDef.idleWear, 0.06, "seedDistribution idleWear = 0.06")
    near(distDef.passiveWear, 0.06, "seedDistribution passiveWear = 0.06")
    near(distDef.nominalLife, 0.65, "seedDistribution nominalLife = 0.65")
    near(distDef.stressMultiplier, 7.0, "seedDistribution stressMultiplier = 7.0")
    equal(distDef.baseWearMultiplier, nil, "seedDistribution has baseline wear enabled")
    near(distDef.wearFactors.implementWorkOverspeed, 2.5, "seedDistribution overspeed multiplier = 2.5")
    near(distDef.wearFactors.implementWetSoil, 1.0, "seedDistribution wet soil multiplier = 1.0")
    equal(distDef.wearFactors.implementFrozenSoil, nil, "seedDistribution omits frozen soil")
    near(distDef.wearFactors.implementLooseFasteners, 4.0, "seedDistribution loose fasteners multiplier = 4.0")
    near(distDef.wearFactors.implementVibration, 1.5, "seedDistribution vibration multiplier = 1.5")
    equal(next(distDef.eventWearFactors), nil, "seedDistribution has no eventWearFactors")

    local function makeDistributionSeeder(delivery, meterDrive, uid)
        local impl = makeImplement({
            uniqueId = uid,
            configFileName = "xml/seeder.xml",
            reliability = 1.0,
            spec_sowingMachine = { needsActivation = true },
            spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
        })
        impl.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.delivery = delivery
        impl.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.meterDrive = meterDrive
        ADS_Components.reconcileInstalledComponents(impl)
        return impl
    end

    local gravitySeeder = makeDistributionSeeder("gravity", "mechanical", "imp_dist_grav")
    local pneumaticBar = makeDistributionSeeder("pneumatic", "none", "imp_dist_bar")
    equal(ADS_Components.hasComponent(gravitySeeder, "seedDistribution"), false, "gravity drill omits seedDistribution")
    equal(ADS_Components.hasComponent(pneumaticBar, "seedDistribution"), true,
        "pneumatic seed bar with meterDrive=none installs seedDistribution")

    -- SEED_DISTRIBUTION_ACTIVE gating on pneumatic bar with meterDrive=none:
    local barSpec = pneumaticBar.spec_AdvancedDamageSystemImplement
    barSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
    barSpec.operatingState.hasWorkContact = true
    barSpec.operatingState.sowingAreaActive, barSpec.operatingState.seedSupplyActive = true, true
    barSpec.operatingState.speedRatio = 1.0
    pneumaticBar.turnedOn = false
    equal(ADS_Components.isComponentActive(pneumaticBar, distDef), false,
        "seedDistribution inactive while needsActivation and turned off")

    pneumaticBar.turnedOn = true
    equal(ADS_Components.isComponentActive(pneumaticBar, distDef), true,
        "seedDistribution active on pneumatic bar even with meterDrive=none")

    barSpec.operatingState.hasWorkContact = false
    equal(ADS_Components.isComponentActive(pneumaticBar, distDef), false,
        "seedDistribution inactive without work contact")

    barSpec.operatingState.hasWorkContact = true
    barSpec.operatingState.speedRatio = 0
    equal(ADS_Components.isComponentActive(pneumaticBar, distDef), false,
        "seedDistribution inactive when speedRatio == 0")

    -- Active wear accrues base, overspeed, wet soil and loose-fastener wear.
    barSpec.operatingState.speedRatio = 1.0
    local distState = ADS_Components.getComponentState(pneumaticBar, "seedDistribution")
    local distBase = 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * 0.65)
    barSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementWorkOverspeed = 0.4,
            implementWetSoil = 0.5,
            implementFrozenSoil = 0.5,
            implementLooseFasteners = 0.25
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(pneumaticBar, 3600000)
    local expectedWorkLoss = (1.0 + 0.4 * 2.5 + 0.5 * 1.0 + 0.25 * 4.0) * distBase
    near(1.0 - distState.resource, expectedWorkLoss,
        "seedDistribution active wear accrues base, overspeed, wet soil and loose-fastener wear")
    near(distState.stressHistory.implementWetSoil, 0.5 * 1.0 * distBase * 7.0,
        "seedDistribution records reduced wet soil stress")
    equal(distState.stressHistory.implementFrozenSoil, nil, "seedDistribution has no frozen soil stress")

    -- Raised transport accrues idleWear (0.06) + vibration (1.5) only and ignores work-only factors.
    distState.resource = 1.0
    distState.stress = 0.0
    barSpec.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.TRANSPORT
    barSpec.operatingState.hasWorkContact = false
    barSpec.factorFrame = {
        dt = 3600000,
        values = {
            implementVibration = 1.0,
            implementWorkOverspeed = 1.0,
            implementWetSoil = 1.0,
            implementFrozenSoil = 1.0,
            implementLooseFasteners = 1.0
        },
        events = {},
        eventImpacts = {}
    }
    ADS_Components.update(pneumaticBar, 3600000)
    near(1.0 - distState.resource, (0.06 + 1.0 * 1.5) * distBase,
        "seedDistribution transport idle applies idleWear + implementVibration only")
end

print(string.format("ADS_ImplementComponentsTest: %d checks passed", checks))

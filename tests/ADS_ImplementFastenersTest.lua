-- Bolted fastener tightening (implementFasteners) lifecycle: applicability across all
-- five tillage profiles, work/transport/self-accel simulation, implementLooseFasteners factor
-- and wear weights, XML/MP persistence symmetry, LMB-hold tightening with ratchet (8 s) and
-- impact wrench (4 s), workshop TIGHTEN_FASTENERS, AI worker, tutorial, and point editor.
-- Run: python tests/run_tests.py ADS_ImplementFastenersTest.lua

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

function Class(class, base)
    local mt = {__index = class}
    if base ~= nil then setmetatable(class, {__index = base}) end
    return mt
end

DialogElement = {}
DialogElement_mt = Class(DialogElement)
function DialogElement.new(target, customMt)
    return setmetatable(target or {}, customMt or DialogElement_mt)
end
function DialogElement:onOpen() end
function DialogElement:onClose() end

AIMessage = {}
function AIMessage.new(customMt) return setmetatable({}, customMt) end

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
AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_TRAILER = 2, JOINTTYPE_TRAILERLOW = 3}
WorkAreaType = {
    AUXILIARY = 1, PLOW = 2, PLOW_SHARE = 3, CULTIVATOR = 4,
    SOWINGMACHINE = 5, WEEDER = 6, STONEPICKER = 7, ROLLER = 8
}
Trailer = {TIPSTATE_CLOSED = 0, TIPSTATE_OPENING = 1, TIPSTATE_OPEN = 2, TIPSTATE_CLOSING = 3}
VehiclePropertyState = {NONE = 0, OWNED = 1, LEASED = 2, MISSION = 3, SHOP_CONFIG = 4}
FarmManager = {SPECTATOR_FARM_ID = 15}
MoneyType = {VEHICLE_RUNNING_COSTS = "running", OTHER = "other"}
WeatherType = {SUN = 1, RAIN = 2, SNOW = 3, HAIL = 4}
WheelContactType = {NONE = 0, GROUND = 1, GROUND_HEIGHT = 2, OBJECT = 3}
MotorState = {OFF = 0, STARTING = 1, ON = 2, TURNING_OFF = 3}
StoreSpecies = {VEHICLE = 1}
AudioGroup = {VEHICLE = 1, GUI = 2}
g_soundManager = {loadSample2DFromXML = function() return nil end, deleteSample = noop}
XMLValueType = {BOOL = "bool", FLOAT = "float", INT = "int", STRING = "string"}
local profileFiles = {}
local function makeProfileXmlDoc(values, filename)
    return {
        hasProperty = function(_, prefix)
            for key in pairs(values) do
                if key:sub(1, #prefix + 1) == prefix .. "#" then return true end
            end
            return false
        end,
        getInt = function(_, key) return values[key] end,
        getString = function(_, key) return values[key] end,
        setInt = function(_, key, value) values[key] = value end,
        setString = function(_, key, value) values[key] = value end,
        save = function() profileFiles[filename] = values; return true end,
        delete = function() end
    }
end
XMLFile = {
    loadIfExists = function(_, filename)
        if profileFiles[filename] ~= nil and next(profileFiles[filename]) ~= nil then
            return makeProfileXmlDoc(profileFiles[filename], filename)
        end
        return nil
    end,
    create = function(_, filename)
        return makeProfileXmlDoc({}, filename)
    end
}
getUserProfileAppPath = function() return "profile/" end
createFolder = noop
fileExists = function(filename) return profileFiles[filename] ~= nil end

local farmMoney = 100000
local accessAllowed = true
local accessCalls = 0
local missionTime = 10000
local mockWetness = 0
local mockTemperature = 15
local mockTerrainDepth = 0.5
local mockWeatherType = WeatherType.SUN
local mockIsOnField = true
local vehiclesByUniqueId = {}
local storeItemsByXml = {}
local handToolActions = {}

g_farmManager = {
    getFarmById = function(_, farmId)
        if farmId == 1 then
            return {
                farmId = 1,
                money = farmMoney,
                changeBalance = function(_, delta)
                    farmMoney = farmMoney + delta
                end
            }
        end
        return nil
    end
}

g_specializationManager = {
    addSpecialization = noop,
    getSpecializationObjectByName = function() return nil end
}
g_storeManager = {
    addSpecType = noop,
    specTypes = {},
    getItemByXMLFilename = function(_, filename) return storeItemsByXml[filename] end
}
g_vehicleTypeManager = {types = {}}
TypeManager = {finalizeTypes = noop}
FSBaseMission = {onStartMission = noop, saveSavegame = noop, sendInitialClientState = noop}
Mission00 = {loadMission00Finished = noop}
WorkshopScreen = {setVehicle = noop, setStatusBarValue = noop}
InGameMenuStatisticsFrame = {populateCellForItemInSection = noop}
ShopConfigScreen = {processAttributeData = noop, updateButtons = noop}
g_messageCenter = {publish = noop}
g_gui = {getIsGuiVisible = function() return false end}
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
adsHandTools = {
    installToolBoxColorHooks = noop,
    isRatchetHandTool = function(tool) return tool ~= nil and tool.isRatchet == true end
}
ADS_ObjectStorage = {installHooks = noop}
ADS_Cables = {update = noop, deleteAll = noop}
ADS_VehicleToolBox = {update = noop, reset = noop}
ADS_Compat = {tryInstallAll = noop}
ADS_WorkshopDialog = {}
ADS_UsedFluids = {reset = noop}
ADS_ServicePointHud = {
    delete = noop,
    getPointIconPath = function(key) return "icon_" .. tostring(key) end
}
ADS_FieldDrain = {reset = noop}
ADS_FieldFilters = {reset = noop}
ADS_SettingsPage = {reset = noop}
ADS_Hydraulic = {
    getHydraulicAnimations = function() return nil end,
    getWorkPressureRatio = function() return nil end
}
ADS_VehiclePerformance = {
    CONDITION_KINDS = {COMPONENT = "component"},
    isEntryApplicable = function() return true end,
    getEffectRuntime = function() return nil end,
    ConditionRegistry = {}
}
ADS_Warranty = {
    getFactoryWarrantyLimits = function() return 12, 100 end,
    isVehicleUnderWarranty = function() return false end
}
ADS_Leasing = {isLeasedVehicle = function() return false end}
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
    getTransmissionType = function() return 1 end,
    getCatalogValue = function() return nil end,
    getCatalogKey = function(vehicle) return "base:" .. (vehicle ~= nil and vehicle.configFileName or "unknown") end,
    getObjectCatalogValue = function() return nil end,
    resolveComponentPresence = function(vehicle, componentId)
        local caps = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil
            and vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities or nil
        if caps == nil then return false end
        if componentId == "implementToolBearings" then
            return caps.hasRotatingSoilBearings == true or caps.tillageProfile == "roller"
        end
        return true
    end
}
ADS_Hud = {showNotification = noop}
ADS_WelcomeDialog = {show = function() return true end}
ADS_ConsumableActionEvent = {
    send = noop,
    sendSetFastenerTighten = function(vehicle, active)
        handToolActions[#handToolActions + 1] = {vehicle = vehicle, active = active}
    end,
    refreshDialogs = noop
}
ADS_LogEntrySyncEvent = {send = noop, sendToClients = noop, updateOnClients = noop}
g_server = {broadcastEvent = noop}

g_terrainNode = 1
getTerrainAttributesAtWorldPos = function() return 0, 0, 0, mockTerrainDepth end
getName = function(node) return type(node) == "table" and node.name or "node" end
getParent = function() return 0 end
getVisibility = function() return true end
entityExists = function(node) return node ~= nil and node ~= 0 end
FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function()
        return mockIsOnField, 0, mockIsOnField and 1 or 0
    end
}
FieldDensityMap = {GROUND_TYPE = 1}
FieldGroundType = {NONE = 0, STUBBLE_TILLAGE = 1, getTypeByValue = function(v) return v end}
getDensityAtWorldPos = function() return 0 end
getWorldTranslation = function(node)
    if type(node) == "table" and node.worldPos ~= nil then
        return node.worldPos[1], node.worldPos[2], node.worldPos[3]
    end
    return 0, 0, 0
end
localToWorld = function(_, x, y, z) return x or 0, y or 0, z or 0 end
localToLocal = function(_, _, x, y, z) return x or 0, y or 0, z or 0 end
localDirectionToWorld = function(node)
    if type(node) == "table" and node.dir ~= nil then
        return node.dir[1], node.dir[2], node.dir[3]
    end
    return 0, 0, 1
end
worldToLocal = function(_, x, y, z) return x or 0, y or 0, z or 0 end
getIsSleeping = function() return false end
I3DUtil = {indexToObject = function() return nil end}

local currentVehicle = nil
g_localPlayer = {
    farmId = 1,
    rootNode = {worldPos = {0, 0, 0}},
    getCurrentVehicle = function() return currentVehicle end,
    getIsInVehicle = function() return currentVehicle ~= nil end,
    getIsHoldingHandTool = function(self) return self.heldTool ~= nil end,
    getHeldHandTool = function(self) return self.heldTool end
}

g_currentMission = {
    time = missionTime,
    missionDynamicInfo = {isMultiplayer = false},
    getIsServer = function() return true end,
    getIsClient = function() return true end,
    addMoney = function(_, delta) farmMoney = farmMoney + delta end,
    accessHandler = {canPlayerAccess = function() accessCalls = accessCalls + 1; return accessAllowed end},
    vehicleSystem = {getVehicleByUniqueId = function(_, id) return vehiclesByUniqueId[id] end},
    missionInfo = {stonesEnabled = false},
    fieldGroundSystem = {getDensityMapData = function() return 101, 0, 4 end},
    stoneSystem = {getMapHasStones = function() return false end, getDensityMapData = function() return nil, 0, 0 end},
    environment = {
        daysPerPeriod = 1, currentDayInPeriod = 1, currentYear = 1, currentPeriod = 1, dayTime = 43200000,
        weather = {
            getCurrentWeatherType = function() return mockWeatherType end,
            getGroundWetness = function() return mockWetness end,
            getCurrentTemperature = function() return mockTemperature end,
            forecast = {getCurrentWeather = function() return {temperature = mockTemperature} end}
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
AdvancedDamageSystem = {
    STATES = {EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad", TERRIBLE = "terrible", UNKNOWN = "unknown"},
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    PART_TYPES = {OEM = "OEM", USED = "USED", PREMIUM = "PREMIUM"},
    WORKSHOP = {DEALER = "dealer", OWN = "own", MOBILE = "mobile"},
    TRANSMISSION_TYPES = {MANUAL = 1, MANUAL_POWERSHIFT = 2, POWERSHIFT = 3, AUTOMATIC = 4, VARIABLE = 5},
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
dofile("scripts/core/ADS_Audio.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_ServicePointOverrides.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
dofile("scripts/core/ADS_AIWorker.lua")
dofile("scripts/ADS_Tutorial.lua")
dofile("scripts/ADS_Main.lua")
dofile("gui/dialogs/pointEditor/ADS_PointEditor.lua")

local function setTime(t)
    missionTime = t
    g_currentMission.time = t
end

local function makeMemoryXml()
    local data = {}
    local function set(_, k, v) data[k] = v end
    local function get(_, k, d) local v = data[k]; if v == nil then return d end; return v end
    return {
        data = data,
        hasProperty = function(_, prefix)
            for key in pairs(data) do
                if key:sub(1, #prefix) == prefix then return true end
            end
            return false
        end,
        setValue = set, getValue = get,
        setBool = set, getBool = get,
        setInt = set, getInt = get,
        setFloat = set, getFloat = get,
        setString = set, getString = get
    }
end

local function makeStream()
    return {index = 0}
end
streamWriteString = function(s, v) table.insert(s, {"string", tostring(v or "")}) end
streamReadString = function(s) s.index = s.index + 1; assert(s[s.index][1] == "string"); return s[s.index][2] end
streamWriteBool = function(s, v) table.insert(s, {"bool", v == true}); return v == true end
streamReadBool = function(s) s.index = s.index + 1; assert(s[s.index][1] == "bool"); return s[s.index][2] end
streamWriteUInt8 = function(s, v) table.insert(s, {"uint8", tonumber(v) or 0}) end
streamReadUInt8 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "uint8"); return s[s.index][2] end
streamWriteUInt16 = function(s, v) table.insert(s, {"uint16", tonumber(v) or 0}) end
streamReadUInt16 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "uint16"); return s[s.index][2] end
streamWriteInt32 = function(s, v) table.insert(s, {"int32", tonumber(v) or 0}) end
streamReadInt32 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "int32"); return s[s.index][2] end
streamWriteFloat32 = function(s, v) table.insert(s, {"float32", tonumber(v) or 0}) end
streamReadFloat32 = function(s) s.index = s.index + 1; assert(s[s.index][1] == "float32"); return s[s.index][2] end

local function makeImplement(opts)
    opts = opts or {}
    local nextFlag = 1
    local workAreas = opts.workAreas or {
        {type = WorkAreaType.CULTIVATOR, requiresGroundContact = true, lastProcessingTime = 0}
    }
    if opts.configFileName ~= nil and opts.categoryName ~= nil then
        storeItemsByXml[opts.configFileName] = {categoryName = opts.categoryName}
    end
    local v = {
        uniqueId = opts.uniqueId or "imp_fst_1",
        name = opts.name or "Test Implement",
        configFileName = opts.configFileName or "xml/cultivator_rigid.xml",
        typeName = opts.typeName,
        size = opts.size or {width = 3.0, height = 1.6, length = 3.5},
        rootNode = opts.rootNode or {dir = {0, 0, 1}, worldPos = {0, 0, 0}},
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isVehicleSaved = true,
        isRegistered = true,
        propertyState = opts.propertyState or VehiclePropertyState.OWNED,
        ownerFarmId = opts.ownerFarmId or 1,
        operatingTime = opts.operatingTime or 0,
        age = opts.age or 0,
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
        currentStatus = opts.currentStatus or AdvancedDamageSystem.STATUS.READY,
        dirtyCount = 0,
        lastRaisedFlag = 0,
        spec_workArea = {workAreas = workAreas},
        spec_foldable = opts.spec_foldable,
        spec_plow = opts.spec_plow,
        spec_cultivator = opts.spec_cultivator,
        spec_roller = opts.spec_roller,
        spec_sowingMachine = opts.spec_sowingMachine,
        spec_powerConsumer = {maxForce = 40},
        spec_speedRotatingParts = opts.spec_speedRotatingParts,
        spec_wheels = opts.spec_wheels,
        spec_attachable = opts.spec_attachable,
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
        getPrice = function() return 24000 end,
        getCurrentStatus = function(self) return self.currentStatus end,
        getIsControlled = function() return false end,
        getActiveBreakdowns = function() return {} end,
        setCurrentStatus = function(self, status) self.currentStatus = status end,
        adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate,
        getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded,
        getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
        tightenADSFasteners = ADS_Consumables.tightenFasteners,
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

local function makeWorkingRig(impl)
    local tractor = {
        uniqueId = "tractor_" .. impl.uniqueId,
        isServer = true,
        isMotorStarted = true,
        spec_motorized = {isMotorStarted = true},
        getIsMotorStarted = function() return true end,
        getIsAIActive = function() return false end,
        getAttacherVehicle = function() return nil end
    }
    function tractor:getAttachedImplements()
        return {{object = impl}}
    end
    tractor.getRootVehicle = function() return tractor end
    impl.attacherVehicle = tractor
    impl.rootVehicle = tractor
    impl.getAttacherVehicle = function() return tractor end
    impl.getRootVehicle = function() return tractor end
    return tractor
end

-- ----------------------------------------------------------
-- 1. APPLICABILITY & DEFAULTS ACROSS ALL 5 TILLAGE PROFILES
-- ----------------------------------------------------------
local profileSpecs = {
    {id = "plow", category = "PLOWS", extra = {spec_plow = {}, workAreas = {{type = WorkAreaType.PLOW, requiresGroundContact = true, lastProcessingTime = 0}}}},
    {id = "subsoiler", category = "SUBSOILERS", extra = {spec_cultivator = {useDeepMode = true, isSubsoiler = true}}},
    {id = "discHarrow", category = "DISCHARROWS", extra = {spec_cultivator = {}, spec_speedRotatingParts = {speedRotatingParts = {{repr = 10}}}}},
    {id = "cultivator", category = "CULTIVATORS", extra = {spec_cultivator = {}}},
    {id = "roller", category = "ROLLERS", extra = {spec_roller = {}, workAreas = {{type = WorkAreaType.ROLLER, requiresGroundContact = true, lastProcessingTime = 0}}}}
}

for _, def in ipairs(profileSpecs) do
    local impl = makeImplement({
        uniqueId = "prof_" .. def.id,
        configFileName = "xml/prof_" .. def.id .. ".xml",
        categoryName = def.category,
        spec_plow = def.extra.spec_plow,
        spec_cultivator = def.extra.spec_cultivator,
        spec_roller = def.extra.spec_roller,
        spec_speedRotatingParts = def.extra.spec_speedRotatingParts,
        workAreas = def.extra.workAreas
    })
    equal(impl.spec_AdvancedDamageSystemImplement.implementCapabilities.tillageProfile, def.id,
        def.id .. " profile detected")
    check(ADS_Consumables.isConsumableApplicable(impl, "implementFasteners"),
        def.id .. " has implementFasteners applicable (even rigid without grease points)")
    local state = ADS_Consumables.getConsumableState(impl, "implementFasteners")
    check(state ~= nil, def.id .. " creates implementFasteners state")
    equal(state.level, 1.0, def.id .. " starts at level 1.0")
    equal(ADS_Consumables.getConsumableKind("implementFasteners"), "fasteners",
        def.id .. " reports fasteners consumable kind")
    local offset = ADS_ServicePoints.getImplementFastenersOffset(impl)
    check(offset ~= nil, def.id .. " places an in-world fastener point")
end

local seeder = makeImplement({
    uniqueId = "non_tillage_seeder",
    configFileName = "xml/non_tillage_seeder.xml",
    categoryName = "PLANTERS",
    spec_sowingMachine = {},
    workAreas = {{type = WorkAreaType.SOWINGMACHINE, workWidth = 4, requiresGroundContact = true, lastProcessingTime = 0}}
})
equal(ADS_ImplementState.isSupportedTillageImplement(seeder), false, "drill without soil preparation has no tillage profile")
equal(ADS_Consumables.isConsumableApplicable(seeder, "implementFasteners"), true,
    "seeder frame has fasteners even without soil preparation")
equal(ADS_ServicePoints.getImplementFastenersOffset(seeder) ~= nil, true,
    "seeder frame has a reachable fastener point")

-- Rigid cultivator specifically has zero grease points, yet still gets implementFasteners.
local rigidCultivator = makeImplement({
    uniqueId = "rigid_cult_no_grease",
    configFileName = "xml/rigid_cult_no_grease.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {}
})
equal(ADS_Consumables.isConsumableApplicable(rigidCultivator, "implementJointLubrication"), false,
    "rigid cultivator has no joint grease point")
equal(ADS_Consumables.isConsumableApplicable(rigidCultivator, "implementBearingLubrication"), false,
    "rigid cultivator has no bearing grease point")
equal(ADS_Consumables.isConsumableApplicable(rigidCultivator, "implementFasteners"), true,
    "rigid cultivator still has implementFasteners")

-- ----------------------------------------------------------
-- 2. SIMULATION: WORK (~5 H TO 50%), TRANSPORT, STATIC, RAIN, SELF-ACCEL
-- ----------------------------------------------------------
local origWearMult = ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1.0

local simImpl = makeImplement({
    uniqueId = "sim_cult",
    configFileName = "xml/sim_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {}
})
makeWorkingRig(simImpl)
ADS_ImplementState.updateHitchContext(simImpl)
local fstState = ADS_Consumables.getConsumableState(simImpl, "implementFasteners")

-- Static / inactive -> zero loosening.
simImpl.lowered = false
simImpl.speedTrue = 0
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 3600 * 1000, false)
ADS_Consumables.updateImplementFasteners(simImpl, 3600 * 1000, {})
equal(fstState.level, 1.0, "parked/static implement does not loosen fasteners")

ADS_Consumables.updateImplementFasteners(simImpl, 3600 * 1000, {inactive = true})
equal(fstState.level, 1.0, "inactive update does not loosen fasteners")

-- Active soil work at moderate load drops from 1.0 to 0.50 in 5 hours (default 5 h wear interval).
simImpl.lowered = true
simImpl.speedTrue = 10
simImpl.powerMult = 0.50
simImpl.onField = true
mockIsOnField = true
mockWeatherType = WeatherType.SUN
mockTemperature = 15
simImpl.spec_workArea.workAreas[1].lastProcessingTime = missionTime
setTime(missionTime + 100)
simImpl.spec_workArea.workAreas[1].lastProcessingTime = missionTime
ADS_ImplementState.updateHitchContext(simImpl)
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 100, false)
equal(simImpl.spec_AdvancedDamageSystemImplement.operatingState.operatingMode, "WORK_CONTACT",
    "lowered working implement on field enters WORK_CONTACT")

-- Five hours (18,000,000 ms) of moderate soil work.
ADS_Consumables.updateImplementFasteners(simImpl, 5 * 3600 * 1000, {})
near(fstState.level, 0.50, "5 h active moderate work loosens fasteners to 50%", 0.01)
local levelAfter5hSun = fstState.level

-- Scaling check: halving CONSUMABLES_WEAR_MULTIPLIER halves the loosening rate.
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 0.5
fstState.level = 1.0
ADS_Consumables.updateImplementFasteners(simImpl, 5 * 3600 * 1000, {})
near(1.0 - fstState.level, (1.0 - levelAfter5hSun) * 0.5,
    "fastener loosening scales with MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER")
ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = 1.0

-- Rain must NOT change fastener loosening rate.
fstState.level = 1.0
mockWeatherType = WeatherType.RAIN
ADS_Consumables.updateImplementFasteners(simImpl, 5 * 3600 * 1000, {})
near(fstState.level, levelAfter5hSun, "rain does not alter fastener loosening rate")
mockWeatherType = WeatherType.SUN

-- Frozen soil + overspeed + heavy load loosen faster than moderate work.
fstState.level = 1.0
simImpl.powerMult = 0.95
simImpl.speedTrue = 20
mockTemperature = -6
setTime(missionTime + 100)
simImpl.spec_workArea.workAreas[1].lastProcessingTime = missionTime
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 100, false)
ADS_Consumables.updateImplementFasteners(simImpl, 2 * 3600 * 1000, {})
local levelHarsh2h = fstState.level

fstState.level = 1.0
simImpl.powerMult = 0.45
simImpl.speedTrue = 10
mockTemperature = 15
setTime(missionTime + 100)
simImpl.spec_workArea.workAreas[1].lastProcessingTime = missionTime
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 100, false)
ADS_Consumables.updateImplementFasteners(simImpl, 2 * 3600 * 1000, {})
check(levelHarsh2h < fstState.level, "heavy load + frozen soil + overspeed accelerates loosening")

-- Transport / vibration loosens slower than active soil work, faster than stationary.
fstState.level = 1.0
simImpl.lowered = false
simImpl.onField = false
mockIsOnField = false
simImpl.speedTrue = 32
-- The work area must be outside the recent-processing window before testing transport.
setTime(missionTime + 500)
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 100, false)
ADS_Consumables.updateImplementFasteners(simImpl, 2 * 3600 * 1000, {})
equal(simImpl.spec_AdvancedDamageSystemImplement.operatingState.operatingMode, "TRANSPORT", "raised transport")
local transportLoss2h = 1.0 - fstState.level
local moderateWorkLoss2h = 1.0 - (1.0 - (1.0 - levelAfter5hSun) * (2 / 5))
check(transportLoss2h > 0 and transportLoss2h < moderateWorkLoss2h,
    "transport vibration causes gradual loosening, slower than active soil work")

-- Self-acceleration below 50%: loss multiplier increases when level < 0.50.
simImpl.lowered = true
simImpl.onField = true
mockIsOnField = true
simImpl.speedTrue = 10
simImpl.powerMult = 0.50
setTime(missionTime + 100)
simImpl.spec_workArea.workAreas[1].lastProcessingTime = missionTime
ADS_ImplementState.updateOperatingState(simImpl, missionTime)
ADS_Factors.updateImplement(simImpl, 100, false)

fstState.level = 0.90
ADS_Consumables.updateImplementFasteners(simImpl, 3600 * 1000, {})
local lossAbove50 = 0.90 - fstState.level

fstState.level = 0.40
ADS_Consumables.updateImplementFasteners(simImpl, 3600 * 1000, {})
local lossBelow50 = 0.40 - fstState.level
near(lossBelow50 / lossAbove50, 1.35, "below-50% fasteners accelerate loosening by x1.35", 0.001)

-- Alternate loads on consecutive updates to catch stale or missing factor frames.
do
    local drill = makeImplement({
        uniqueId = "fastener_loads", configFileName = "xml/fastener_loads.xml", categoryName = "SEEDERS",
        spec_sowingMachine = {},
        workAreas = {{type = WorkAreaType.SOWINGMACHINE, workWidth = 4, requiresGroundContact = true}}
    })
    local tractor = makeWorkingRig(drill)
    tractor.spec_AdvancedDamageSystem = {factorFrame = {values = {vibration = 0}}}
    ADS_ImplementState.updateHitchContext(drill)
    local state = drill.spec_AdvancedDamageSystemImplement.operatingState
    local bolts = ADS_Consumables.getConsumableState(drill, "implementFasteners")
    state.isMoving, state.powerMultiplier, state.rawSpeedLimitKmh = true, 0.50, 12
    local function loss(mode, temp, speed, vibration, paved)
        state.operatingMode, state.hasWorkContact = mode, mode == "WORK_CONTACT"
        state.hasHardSurfaceContact, state.ambientTemperature = paved == true, temp
        state.speedKmh, state.speedRatio = speed, speed / 12
        tractor.spec_AdvancedDamageSystem.factorFrame.values.vibration = vibration or 0
        bolts.level = 1
        drill:adsImplementUpdate(36000, false, nil, state, {})
        return 1 - bolts.level
    end
    local base = loss("WORK_CONTACT", 15, 12)
    check(base > 0, "drill fasteners loosen under load")
    near(loss("WORK_CONTACT", -6, 12) / base, 1.50, "frozen soil alone")
    near(loss("WORK_CONTACT", 15, 18) / base, 1.50, "overspeed alone")
    near(loss("WORK_CONTACT", 15, 12) / base, 1, "overspeed ends immediately")
    near(loss("TRANSPORT", 15, 12, 0.5) / base, 0.65, "transport vibration")
    near(loss("TRANSPORT", 15, 12, 0, true) / base, 2.55, "dragging on pavement")
    near(loss("HYDRAULIC_MOTION", 15, 12, 0, true) / base, 2.55, "still touching pavement during lift")
    near(loss("TRANSPORT", 15, 12) / base, 0.05, "raised, smooth transport")
end

ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER = origWearMult

-- ----------------------------------------------------------
-- 3. FACTOR CURVE (implementLooseFasteners) & COMPONENT WEIGHTS
-- ----------------------------------------------------------
local function evalFastenerFactor(level)
    fstState.level = level
    simImpl.lowered = false
    simImpl.speedTrue = 0
    setTime(missionTime + 100)
    ADS_ImplementState.updateOperatingState(simImpl, missionTime)
    ADS_Factors.updateImplement(simImpl, 100, false)
    return ADS_Factors.getDisplayIntensity(simImpl, "implementLooseFasteners")
end

equal(evalFastenerFactor(1.0), 0.0, "implementLooseFasteners is 0.0 at level 1.0")
equal(evalFastenerFactor(0.50), 0.0, "implementLooseFasteners is 0.0 at level 0.50")
near(evalFastenerFactor(0.25), 0.50, "implementLooseFasteners is 0.50 at level 0.25")
near(evalFastenerFactor(0.0), 1.0, "implementLooseFasteners is 1.0 at level 0.0")

-- Verify configured component wear weights & crack acceleration.
local frameCfg = ADS_Config.COMPONENTS.IMPLEMENT_FRAME
equal(frameCfg.WEAR_FACTORS.implementLooseFasteners, 6.0, "implementFrame wear factor is 6.0")
equal(frameCfg.CRACK_ACCELERATION_FACTORS.implementLooseFasteners, 6.0,
    "implementFrame crack acceleration factor is 6.0")

local comps = ADS_Components.COMPONENTS_BY_ID
equal(comps.plowShares.wearFactors.implementLooseFasteners, 6.5, "plowShares fastener weight is 6.5")
equal(comps.subsoilerShanks.wearFactors.implementLooseFasteners, 6.5, "subsoilerShanks fastener weight is 6.5")
equal(comps.cultivatorTines.wearFactors.implementLooseFasteners, 6.5, "cultivatorTines fastener weight is 6.5")
equal(comps.harrowDiscs.wearFactors.implementLooseFasteners, 5.5, "harrowDiscs fastener weight is 5.5")
equal(comps.rollerDrums.wearFactors.implementLooseFasteners, 5.5, "rollerDrums fastener weight is 5.5")
equal(comps.implementToolBearings.wearFactors.implementLooseFasteners, 7.0, "implementToolBearings fastener weight is 7.0")
equal(comps.implementHydraulicCylinders.wearFactors.implementLooseFasteners, 4.5,
    "implementHydraulicCylinders fastener weight is 4.5")
equal(comps.implementHydraulicHoses.wearFactors.implementLooseFasteners, nil,
    "implementHydraulicHoses is unaffected by implementLooseFasteners")

-- ----------------------------------------------------------
-- 4. PERSISTENCE (XML), MP STREAMS, AND USED HISTORY
-- ----------------------------------------------------------
fstState.level = 0.37
fstState.lastReplacementOperatingHours = 42.5
local xml = makeMemoryXml()
local key = "vehicles.vehicle(0)"
simImpl:saveToXMLFile(xml, key .. ".ADSImplement")

local loadedImpl = makeImplement({
    uniqueId = "sim_cult_loaded",
    configFileName = "xml/sim_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {},
    savegame = {xmlFile = xml, key = key}
})
local loadedFst = ADS_Consumables.getConsumableState(loadedImpl, "implementFasteners")
near(loadedFst.level, 0.37, "XML save/load preserves implementFasteners.level")
near(loadedFst.lastReplacementOperatingHours, 42.5,
    "XML save/load preserves implementFasteners.lastReplacementOperatingHours")

-- Backward compatibility: legacy save without implementFasteners defaults to 1.0.
local legacyXml = makeMemoryXml()
simImpl:saveToXMLFile(legacyXml, key .. ".ADSImplement")
for k in pairs(legacyXml.data) do
    if k:find("implementFasteners", 1, true) ~= nil then
        legacyXml.data[k] = nil
    end
end
local legacyLoaded = makeImplement({
    uniqueId = "sim_cult_legacy",
    configFileName = "xml/sim_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {},
    savegame = {xmlFile = legacyXml, key = key}
})
equal(ADS_Consumables.getConsumableState(legacyLoaded, "implementFasteners").level, 1.0,
    "legacy save without implementFasteners safely defaults to 1.0")

-- Full stream sync & delta stream sync symmetry.
local initialStream = makeStream()
simImpl:onWriteStream(initialStream, {})
local remoteImpl = makeImplement({
    uniqueId = "sim_cult_remote",
    configFileName = "xml/sim_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {},
    isServer = false,
    isClient = true
})
remoteImpl:onReadStream(initialStream, {})
equal(initialStream.index, #initialStream, "initial implement stream aligns end-to-end")
near(ADS_Consumables.getConsumableState(remoteImpl, "implementFasteners").level, 0.37,
    "initial stream syncs implementFasteners.level")
near(ADS_Consumables.getConsumableState(remoteImpl, "implementFasteners").lastReplacementOperatingHours, 42.5,
    "initial stream syncs implementFasteners.lastReplacementOperatingHours")

g_currentMission.adsInitialSetup = {vehicles = {[simImpl] = {implementRuntimeMs = 250}}}
ADS_Consumables.initializeImplementSyncState(simImpl)
ADS_Consumables.getConsumableState(simImpl, "implementFasteners").level = 0.27
check(ADS_Consumables.markImplementDirty(simImpl), "loosened fasteners still sync")
check(g_currentMission.adsInitialSetup.vehicles[simImpl] ~= nil, "normal loosening is not service")
ADS_Consumables.getConsumableState(simImpl, "implementFasteners").level = 0.37
ADS_Consumables.tightenFasteners(simImpl, "implementFasteners", 0.25)
equal(g_currentMission.adsInitialSetup.vehicles[simImpl], nil, "manual tightening blocks welcome replay immediately")
g_currentMission.adsInitialSetup = nil
local updateStream = makeStream()
local s2cConn = {getIsServer = function() return false end}
local c2sConn = {getIsServer = function() return true end}
simImpl:onWriteUpdateStream(updateStream, s2cConn, simImpl.spec_AdvancedDamageSystemImplement.adsDirtyFlag_consumables)
remoteImpl:onReadUpdateStream(updateStream, 0, c2sConn)
equal(updateStream.index, #updateStream, "implement delta stream aligns end-to-end")
near(ADS_Consumables.getConsumableState(remoteImpl, "implementFasteners").level, 0.62,
    "delta stream syncs tightened implementFasteners.level")

-- Used history seeding.
local usedImpl = makeImplement({
    uniqueId = "used_cult",
    configFileName = "xml/used_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {},
    operatingTime = 65 * 3600 * 1000
})
ADS_Consumables.initializeFromHistory(usedImpl, {
    operatingHours = 65,
    servicePhase = 0.85,
    ageMonths = 24,
    maturity = 1,
    pattern = {RECOMMENDED_GREASE_CHANCE = 1},
    random = function() return 0.5 end,
    range = function(r) return r[1] end
})
local usedLevel = ADS_Consumables.getConsumableState(usedImpl, "implementFasteners").level
check(usedLevel >= 0 and usedLevel < 1.0, "used history seeds implementFasteners below 1.0 (got " .. tostring(usedLevel) .. ")")

-- ----------------------------------------------------------
-- 5. IN-WORLD POINT, OVERRIDES, AND BLOCK RULES
-- ----------------------------------------------------------
local ptImpl = makeImplement({
    uniqueId = "pt_cult",
    configFileName = "xml/pt_cult.xml",
    categoryName = "CULTIVATORS",
    spec_cultivator = {}
})
local ptState = ADS_Consumables.getConsumableState(ptImpl, "implementFasteners")
local defaultOffset = ADS_ServicePoints.getImplementFastenersOffset(ptImpl)
check(defaultOffset ~= nil, "service point offset computed")

local fstOverrideId = ADS_ServicePointOverrides.pointId("fasteners", "implementFasteners", "marker")
local anchor = ADS_ServicePointOverrides.getAnchor(ptImpl, ptImpl.rootNode)
check(ADS_ServicePointOverrides.save(ptImpl, {[fstOverrideId] = {anchor = anchor, 1.25, 0.85, -0.4}}),
    "overrides save accepts fasteners point")
local customOffset = ADS_ServicePoints.getImplementFastenersOffset(ptImpl)
near(customOffset[1], 1.25, "override shifts fasteners point X")
near(customOffset[2], 0.85, "override shifts fasteners point Y")
check(ADS_ServicePointOverrides.save(ptImpl, {[fstOverrideId] = false}),
    "overrides save clears fasteners point")
ADS_ServicePoints.resetGeometryCache(ptImpl)
local restoredOffset = ADS_ServicePoints.getImplementFastenersOffset(ptImpl)
near(restoredOffset[1], defaultOffset[1], "clearing override and resetting cache restores default X")

local ratchetTool = {typeName = g_currentModName .. ".adsRatchet", configFileName = "objects/handTools/ratchet.xml"}
local wrenchTool = {configFileName = "objects/toolBox/impactWrench.xml"}
local unrelatedTool = {configFileName = "objects/handTools/greaseGun.xml"}
local player = g_localPlayer

-- Stand right at the fastener point.
local function movePlayerToPoint(veh)
    local off = ADS_ServicePoints.getImplementFastenersOffset(veh)
    player.rootNode.worldPos = {off[1], off[2], off[3]}
end
movePlayerToPoint(ptImpl)

-- Block rules.
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), "ads_fasteners_already_tight",
    "full fasteners (>= 0.99) returns already-tight block key")
ptState.level = 0.30
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, unrelatedTool), "ads_service_point_unavailable",
    "unrelated tool returns unavailable")
ptImpl.speedTrue = 1.5
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), "ads_fasteners_moving",
    "moving >= 1.0 km/h returns moving block key")
ptImpl.speedTrue = 0
ptImpl.currentStatus = AdvancedDamageSystem.STATUS.MAINTENANCE
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), "ads_ws_work_status_active",
    "non-READY status returns work-status block key")
ptImpl.currentStatus = AdvancedDamageSystem.STATUS.READY
player.rootNode.worldPos = {99, 0, 99}
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), "ads_service_point_unavailable",
    "out of reach returns unavailable")
movePlayerToPoint(ptImpl)
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), nil,
    "ratchet at loose stationary implement is unblocked")
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, wrenchTool), nil,
    "impact wrench at loose stationary implement is unblocked")

-- Pre-authorization repair contract lock blocks hands-on fastener tightening.
local origRepairContracts = ADS_RepairContracts
ADS_RepairContracts = {
    WORK_LOCK_TEXT_KEY = "ads_ws_error_contractNotAuthorized",
    isWorkLocked = function(veh)
        return veh == ptImpl
    end
}
equal(ADS_ServicePoints.getFastenersBlockKey(ptImpl, player, ratchetTool), "ads_ws_error_contractNotAuthorized",
    "locked repair contract returns contract block key for fasteners point")
equal(ADS_PlayerWorkshop.setFastenerTightenServer(ptImpl, player, true), false,
    "locked repair contract blocks server fastener tighten session")
ADS_RepairContracts = origRepairContracts

-- ----------------------------------------------------------
-- 6. SERVER-AUTHORITATIVE LMB TIGHTENING (8 s RATCHET, 4 s IMPACT WRENCH)
-- ----------------------------------------------------------
local manualLogs = {}
local origRecordManual = ADS_Maintenance.recordManualService
ADS_Maintenance.recordManualService = function(veh, procType, targetId, quality, price, extra, complete)
    manualLogs[#manualLogs + 1] = {
        vehicle = veh, procType = procType, targetId = targetId,
        price = price, complete = complete
    }
    return origRecordManual(veh, procType, targetId, quality, price, extra, complete)
end

-- Ratchet: 8000 ms for 0.0 -> 1.0.
ptState.level = 0.0
player.heldTool = ratchetTool
ptImpl.dirtyCount = 0
check(ADS_PlayerWorkshop.setFastenerTightenServer(ptImpl, player, true), "server starts ratchet tighten session")
check(ADS_PlayerWorkshop.isFastenerSessionActiveServer(player), "ratchet session active on server")
ADS_PlayerWorkshop.updateServer(4000)
near(ptState.level, 0.50, "ratchet reaches 50% after 4.0 s (half of 8.0 s)", 0.001)
check(ADS_PlayerWorkshop.isFastenerSessionActiveServer(player), "ratchet session stays active mid-hold")
ADS_PlayerWorkshop.updateServer(4000)
near(ptState.level, 1.0, "ratchet reaches 100% after 8.0 s total", 0.001)
equal(ADS_PlayerWorkshop.isFastenerSessionActiveServer(player), false, "ratchet session stops at 100%")
check(#manualLogs == 1 and manualLogs[1].procType == ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS
    and manualLogs[1].targetId == "implementFasteners" and manualLogs[1].price == 0,
    "completed ratchet hold logs manual TIGHTEN_FASTENERS service at $0")
check(ptImpl.dirtyCount > 0, "ratchet completion raises consumable dirty flag")

-- Impact Wrench: 4000 ms for 0.0 -> 1.0.
ptState.level = 0.0
player.heldTool = wrenchTool
check(ADS_PlayerWorkshop.setFastenerTightenServer(ptImpl, player, true), "server starts impact wrench tighten session")
ADS_PlayerWorkshop.updateServer(2000)
near(ptState.level, 0.50, "impact wrench reaches 50% after 2.0 s (half of 4.0 s)", 0.001)
ADS_PlayerWorkshop.updateServer(2000)
near(ptState.level, 1.0, "impact wrench reaches 100% after 4.0 s total", 0.001)
equal(ADS_PlayerWorkshop.isFastenerSessionActiveServer(player), false, "impact wrench session stops at 100%")
equal(#manualLogs, 2, "completed impact wrench hold logs manual TIGHTEN_FASTENERS service")

-- Mid-hold interruption (vehicle begins moving >= 1.0 km/h) stops and preserves partial tighten.
ptState.level = 0.20
check(ADS_PlayerWorkshop.setFastenerTightenServer(ptImpl, player, true), "starts partial session")
ADS_PlayerWorkshop.updateServer(1000) -- +0.25 with 4 s wrench -> 0.45
near(ptState.level, 0.45, "partial hold advances level cleanly", 0.001)
ptImpl.speedTrue = 2.0
ADS_PlayerWorkshop.updateServer(500)
equal(ADS_PlayerWorkshop.isFastenerSessionActiveServer(player), false, "movement >= 1.0 km/h aborts active tighten")
near(ptState.level, 0.45, "aborted tick does not tighten beyond pre-move progress", 0.001)
ptImpl.speedTrue = 0
equal(#manualLogs, 3, "partial work logs before abort")

-- A driver can start the engine while another player holds the tool. Let
-- the server tick first so a client stop request cannot mask a missed check.
do
    dofile("scripts/core/ADS_Mowers.lua")
    local workshop = ADS_PlayerWorkshop
    local previousEvent = ADS_ConsumableActionRequestEvent
    local stops = 0
    ADS_ConsumableActionRequestEvent = {
        START_TIGHTEN = "start", STOP_TIGHTEN = "stop",
        send = function(vehicle, key, action)
            if action == "stop" then stops = stops + 1 end
            return workshop.setFastenerTightenServer(vehicle, player, action == "start")
        end
    }
    for _, powered in ipairs({false, true}) do
        local mower = makeImplement({uniqueId = powered and "bigM" or "mounted", isClient = true})
        local spec = mower.spec_AdvancedDamageSystemImplement
        local engine = powered and mower or {}
        engine.getIsMotorStarted = function(self) return self.running == true end
        if powered then
            mower.spec_AdvancedDamageSystemImplement, mower.spec_AdvancedDamageSystem = nil, spec
            spec.implementCapabilities = nil
            spec.adsVehicleCapabilities = {mower = {kind = "disc"}}
            ADS_Consumables.initializeState(mower)
            ADS_Consumables.initializeSyncState(mower)
        else
            mower.rootVehicle, mower.attacherVehicle = engine, engine
            spec.implementCapabilities = {mower = {kind = "disc"}}
        end
        ADS_Maintenance.initializeState(mower)
        local tool = powered and wrenchTool or ratchetTool
        local quarterMs = powered and 1000 or 2000
        local state = ADS_Consumables.getConsumableState(mower, "implementFasteners")
        state.level, player.heldTool = 0, tool
        movePlayerToPoint(mower)
        local logs, previousStops = #manualLogs, stops
        check(workshop.startFastenerTighten(mower, tool), "mower tightening starts with engine stopped")
        workshop.updateServer(quarterMs)
        workshop.updateClient(quarterMs)
        near(workshop.getFastenerTightenProgress(), 0.25, "local progress before engine start")
        engine.running = true
        equal(ADS_ServicePoints.getFastenersBlockKey(mower, player, tool), "ads_service_point_park_and_stop",
            "service point explains why tightening stopped")
        workshop.updateServer(quarterMs)
        near(state.level, 0.25, "server preserves progress without applying the interrupted tick")
        check(not workshop.isFastenerSessionActiveServer(player), "server stops independently of client")
        workshop.updateClient(quarterMs)
        check(not workshop.isFastenerTightening(), "client stops tool on engine start")
        equal(stops, previousStops + 1, "one client stop request")
        equal(#manualLogs, logs + 1, "partial work logged only once")
        check(not workshop.startFastenerTighten(mower, tool), "running engine blocks local start")
        check(not workshop.setFastenerTightenServer(mower, player, true), "running engine blocks delayed start")
        engine.running = false
        workshop.updateServer(quarterMs)
        workshop.updateClient(quarterMs)
        near(state.level, 0.25, "engine shutdown does not restart tightening")
        check(workshop.startFastenerTighten(mower, tool), "manual restart allowed")
        near(workshop.getFastenerTightenProgress(), 0.25, "restart uses retained level")
        workshop.updateServer(3 * quarterMs)
        workshop.updateClient(3 * quarterMs)
        near(state.level, 1, "remaining work completes at normal rate")
    end
    ADS_ConsumableActionRequestEvent = previousEvent
    movePlayerToPoint(ptImpl)
    ptImpl.rootVehicle = {getIsMotorStarted = function() return true end}
    check(workshop.setFastenerTightenServer(ptImpl, player, true), "running tractor still permits cultivator service")
    workshop.updateServer(1000)
    near(ptState.level, 0.70, "cultivator tightening remains unchanged")
    workshop.setFastenerTightenServer(ptImpl, player, false)
    ptImpl.rootVehicle = nil
end

-- ----------------------------------------------------------
-- 7. WORKSHOP, AI WORKER, CONDITION MONITOR, TUTORIAL, AND POINT EDITOR
-- ----------------------------------------------------------
ptState.level = 0.40
local dealer = AdvancedDamageSystem.WORKSHOP.DEALER

-- Mechanical seed-meter drives use chain oil and have no blower target.
do
    local C, F = ADS_Consumables, ADS_Factors
    local spec = seeder.spec_AdvancedDamageSystemImplement
    local chainKey, factorId = "implementChainLubrication", "implementChainGreaseDeficit"
    local oldKey = "seedMeterCleanliness"
    local chain = C.getConsumableState(seeder, chainKey)
    local operating = spec.operatingState
    operating.operatingMode, operating.hasWorkContact, operating.speedRatio = "WORK_CONTACT", true, 1
    operating.sowingAreaActive = true
    C.updateImplementLubricationPoints(seeder, 3600000, {weather = WeatherType.SUN})
    near(chain.level, 0.904, "one hour at rated speed with chain oil")
    equal(C.getGreaseTier(seeder, chainKey), nil, "oil has no cartridge grade")
    equal(C.getGreaseShares(seeder, {chainKey}), nil, "oil has no grease blend")
    local grease = ADS_Config.CONSUMABLES.GREASE_TYPES.PREMIUM
    local speed, water = grease.SPEED, grease.WATER
    grease.SPEED, grease.WATER = 3, 0
    C.updateImplementLubricationPoints(seeder, 3600000, {weather = WeatherType.RAIN})
    near(chain.level, 0.904 - 0.096 * 1.27, "metering oil washout ignores cartridge settings")
    grease.SPEED, grease.WATER = speed, water
    local afterRain = chain.level
    C.updateImplementLubricationPoints(seeder, 0, {inactive = true, parkedMonths = 1, weather = WeatherType.RAIN})
    near(chain.level, afterRain - 0.12 * 2.8, "parked chain oil loss uses elapsed months")
    check(ADS_ServicePoints.getLubricationPointOffset(seeder, chainKey) ~= nil, "chain oil point")
    equal(ADS_ServicePoints.getBlowOutZones(seeder), nil, "drill has no blow-out zone")
    equal(ADS_ServicePoints.getInspectionPointOffset(seeder, oldKey), nil, "retired inspection point")
    equal(ADS_Maintenance.getProcedureTypeHandler("cleanSeedMeter"), nil, "retired workshop procedure")
    local oilQuote = ADS_Maintenance.quoteProcedure(seeder,
        {type = ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE, targetId = chainKey}, dealer)
    check(oilQuote.allowed, "dealer services the chain")
    near(oilQuote.quantity, C.getChainOilCapacityMl(seeder) * (1 - chain.level), "dealer bills the missing oil")

    local drive = ADS_Components.getComponentDefinition("seedMechanicalMeterDrive")
    check(drive.wearFactors[factorId] > 0, "mechanical seed meter drive consumes chain grease factor")
    check(ADS_Components.getComponentDefinition("mowerDrive").wearFactors[factorId] > 0,
        "an equipped mower drive consumes the chain grease factor")
    for id, definition in pairs(ADS_Components.COMPONENTS_BY_ID) do
        if id ~= drive.id and id ~= "headerDrive" and id ~= "headerFeed" and id ~= "mowerDrive" then
            equal((definition.wearFactors or {})[factorId], nil, "chain grease does not affect " .. id)
        end
    end
    for _, sample in ipairs({{1, 0}, {0.5, 0}, {0.25, 0.25}, {0, 1}}) do
        chain.level = sample[1]
        F.updateImplement(seeder, 100, false)
        equal(F.get(seeder, factorId), sample[2], "quadratic chain deficit at " .. sample[1])
    end
    local driveState = ADS_Components.getComponentState(seeder, drive.id)
    local meterState = ADS_Components.getComponentState(seeder, "seedMeter")
    local driveResource, meterResource = driveState.resource, meterState.resource
    ADS_Components.update(seeder, 3600000)
    local dryDriveLoss = driveResource - driveState.resource
    check(dryDriveLoss > 0, "dry working chain consumes drive resource")
    local meterLossDry = meterResource - meterState.resource
    chain.level = 1
    F.updateImplement(seeder, 100, false)
    driveResource = driveState.resource
    meterResource = meterState.resource
    ADS_Components.update(seeder, 3600000)
    local lubedDriveLoss = driveResource - driveState.resource
    near(lubedDriveLoss, 1.0 / (ADS_Config.COMPONENTS.VEHICLE_LIFESPAN * drive.nominalLife),
        "lubricated mechanical drive accrues baseline wear only")
    near(dryDriveLoss, 5.0 * lubedDriveLoss, "dry chain wears 5x faster than lubricated mechanical drive")
    near(meterResource - meterState.resource, meterLossDry, "chain grease deficit does not add wear to seedMeter")
    local function hasChainDiagnostic()
        for _, entry in ipairs(F.getDisplayEntries(seeder)) do
            if entry.id == factorId then return true end
        end
        return false
    end
    check(hasChainDiagnostic(), "mechanical drive shows chain grease deficit even at zero intensity")
    chain.level = 0
    ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT.ENABLED = false
    F.updateImplement(seeder, 100, false)
    equal(F.get(seeder, factorId), 0, "chain wear factor can be disabled")
    equal(hasChainDiagnostic(), false, "disabled factor is not displayed")
    ADS_Config.FACTORS.IMPLEMENT_CHAIN_GREASE_DEFICIT.ENABLED = true
    check(ADS_Components.isComponentActive(seeder, drive), "working chain drive applies wear")
    operating.hasWorkContact = false
    equal(ADS_Components.isComponentActive(seeder, drive), false, "raised chain drive does not wear")
    operating.hasWorkContact = true
    seeder.spec_sowingMachine.needsActivation = true
    local originalGetIsTurnedOn = seeder.getIsTurnedOn
    seeder.getIsTurnedOn = function() return false end
    equal(ADS_Components.isComponentActive(seeder, drive), false, "switched-off metering drive does not wear")
    seeder.getIsTurnedOn = function() return true end
    check(ADS_Components.isComponentActive(seeder, drive), "enabled metering drive wears while working")
    seeder.getIsTurnedOn = originalGetIsTurnedOn
    seeder.spec_sowingMachine.needsActivation = nil
    for _, mode in ipairs({"electric", "hydraulic", "none"}) do
        spec.implementCapabilities.seeding.meterDrive = mode
        F.updateImplement(seeder, 100, false)
        equal(F.get(seeder, factorId), 0, mode .. " has no chain grease deficit")
        equal(hasChainDiagnostic(), false, mode .. " has no chain diagnostic")
        equal(ADS_Components.isApplicable(seeder, drive.applicability), false, mode .. " does not install mechanical chain drive")
        equal(C.getConsumableState(seeder, chainKey), nil, mode .. " has no chain service")
    end
    spec.implementCapabilities.seeding.meterDrive = "mechanical"
    chain.level = 0.7
    local saved = makeMemoryXml()
    C.saveImplementState(seeder, saved, "seed")
    local oldPath = "seed.consumables." .. oldKey .. "#level"
    equal(saved.data[oldPath], nil, "retired reading is not saved")
    saved.data[oldPath] = 0.2
    local chainPath = "seed.consumables." .. chainKey
    equal(saved.data[chainPath .. "#greasePremium"], nil, "oil saves no cartridge shares")
    saved.data[chainPath .. "#greaseOriginal"] = 1
    C.loadImplementState(seeder, saved, "seed")
    equal(chain.greaseShares, nil, "legacy grease shares are ignored")
    equal(chain.tier, nil, "legacy oil retains no tier")
    equal(spec.consumables[oldKey], nil, "legacy reading is ignored")
    near(chain.level, 0.7, "chain oil level still loads")
    local snapshot = "2|2||||" .. ADS_Utils.encodeDelimitedString(oldKey .. ".level|0.2;" .. chainKey .. ".level|0.7") .. "|"
    saved.data["seed#lastInspectionSnapshot"] = ADS_Utils.encodeDelimitedString(snapshot)
    saved.data["seed.maintenanceLog.entry(0)#isManualService"] = true
    saved.data["seed.maintenanceLog.entry(0)#procedureType"] = "cleanSeedMeter"
    saved.data["seed.maintenanceLog.entry(0)#targetId"] = oldKey
    saved.data["seed.maintenanceLog.entry(1)#isManualService"] = true
    saved.data["seed.maintenanceLog.entry(1)#procedureType"] = "lubricate"
    saved.data["seed.maintenanceLog.entry(1)#targetId"] = chainKey
    saved.data["seed#workOrder"] = ADS_Maintenance.serializeWorkOrder({
        status = ADS_Maintenance.WORK_ORDER_STATUS.DRAFT, workshopType = dealer,
        procedures = {{type = "cleanSeedMeter", targetId = oldKey}, {type = "lubricate", targetId = chainKey}}
    })
    ADS_Maintenance.loadState(seeder, saved, "seed")
    equal(#spec.workOrder.procedures, 1, "retired step is removed from saved orders")
    equal(spec.workOrder.procedures[1].targetId, chainKey, "other work stays in the order")
    ADS_Maintenance.loadLog(seeder, saved, "seed")
    local report = ADS_Maintenance.getLastInspectionSnapshot(seeder)
    equal(report.consumables[oldKey], nil, "legacy inspection drops the retired reading")
    near(report.consumables[chainKey].level, 0.7, "legacy inspection retains grease reading")
    check(not spec.lastInspectionSnapshot:find(oldKey, 1, true), "legacy snapshot will not be re-saved with the reading")
    equal(#spec.maintenanceLog, 1, "legacy cleaning entry is dropped")
    equal(spec.maintenanceLog[1].targetId, chainKey, "chain service history is preserved")

    local peer = makeImplement({uniqueId = "remote_drill", categoryName = "PLANTERS",
        configFileName = "xml/non_tillage_seeder.xml", spec_sowingMachine = {}, isServer = false, isClient = true,
        workAreas = {{type = WorkAreaType.SOWINGMACHINE, workWidth = 4}}})
    local stream = makeStream()
    C.writeImplementStream(seeder, stream)
    equal(#stream, #C.IMPLEMENT_LUBRICATION_KEYS * (#C.GREASE_TYPES + 2) + 2,
        "initial stream contains only grease and fasteners")
    C.readImplementStream(peer, stream)
    equal(stream.index, #stream, "seed stream symmetry")
    near(C.getConsumableState(peer, chainKey).level, 0.7, "peer receives chain oil level")
    equal(C.getConsumableState(peer, chainKey).greaseShares, nil, "reserved stream slots do not recreate a blend")
    chain.level = 0.3
    local update = makeStream()
    seeder:onWriteUpdateStream(update, s2cConn, spec.adsDirtyFlag_consumables)
    peer:onReadUpdateStream(update, 0, c2sConn)
    equal(update.index, #update, "seed update stream symmetry")
    near(C.getConsumableState(peer, chainKey).level, 0.3, "peer receives later chain oil changes")
    equal(C.getConsumableState(peer, oldKey), nil, "legacy reading is not replicated")
end

local tightProc = {type = ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS, targetId = "implementFasteners"}
local quote, err = ADS_Maintenance.quoteProcedure(ptImpl, tightProc, dealer)
check(quote ~= nil and quote.allowed, "dealer quotes TIGHTEN_FASTENERS on loose implement: " .. tostring(err))
equal(quote.materialPrice, 0, "TIGHTEN_FASTENERS material cost is $0")
near(quote.laborHours, 0.25, "TIGHTEN_FASTENERS labor duration is 0.25 h")

local applied, applyErr = ptImpl:tightenADSFasteners("implementFasteners")
check(applied, "implement:tightenADSFasteners applies cleanly: " .. tostring(applyErr))
equal(ptState.level, 1.0, "implement:tightenADSFasteners restores level to 1.0")

local fullQuote = ADS_Maintenance.quoteProcedure(ptImpl, tightProc, dealer)
equal(fullQuote.allowed, false, "workshop rejects TIGHTEN_FASTENERS when already 100%")

-- Condition monitor mappings for warranty/leasing.
equal(ADS_Config.MAINTENANCE.CONDITION_MONITOR.MIN_CONDITION, 0.50,
    "CONDITION_MONITOR keeps 0.50 return threshold")
equal(ADS_Config.MAINTENANCE.CONDITION_MONITOR.STRESS_FACTORS.implementFasteners[1], "implementLooseFasteners",
    "CONDITION_MONITOR links implementFasteners to implementLooseFasteners stress factor")
equal(ADS_Config.MAINTENANCE.CONDITION_MONITOR.COMPONENT_FACTORS.implementFasteners[1], "implementLooseFasteners",
    "CONDITION_MONITOR links implementFasteners to implementLooseFasteners component factor")

-- Recommendation & follow-up quotes.
ptState.level = 0.20
local rec, recKind = ADS_Maintenance.getConsumableRecommendation(ptState, "fasteners", "implementFasteners")
equal(rec, "critical", "loose fasteners (< 50%) produce critical recommendation")
equal(recKind, "tighten", "loose fasteners recommendation suggests tighten")
local followUpQuotes = ADS_Maintenance.getInspectionFollowUpQuotes(
    ptImpl,
    ADS_Maintenance.FOLLOW_UP.REPAIR.CRITICAL,
    ADS_Maintenance.FOLLOW_UP.MAINTENANCE.NONE,
    dealer,
    ADS_Maintenance.INSPECTION_LEVELS.COMPLETE
)
local hasTightenFollowUp = false
for _, q in ipairs(followUpQuotes or {}) do
    local p = q.descriptor
    if p ~= nil and p.type == ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS
        and p.targetId == "implementFasteners" then
        hasTightenFollowUp = true
    end
end
check(hasTightenFollowUp, "inspection follow-up quotes include TIGHTEN_FASTENERS for loose fasteners")

-- AI Worker self-service & refusal reasons.
local aiTractor = makeWorkingRig(ptImpl)
aiTractor.spec_AdvancedDamageSystem = {
    consumables = {},
    components = {},
    operatingState = {}
}
aiTractor.getOwnerFarmId = function() return 1 end
aiTractor.getIsOnField = function() return true end
aiTractor.getFullName = function() return "AI Tractor" end
aiTractor.getIsADSExcluded = function() return false end
aiTractor.isUnderService = function() return false end
aiTractor.getIsInShowroom = function() return false end
ptImpl.isUnderService = function() return false end

ADS_Config.AI_WORKER.SELF_SERVICE.ENABLED = true
ADS_Config.AI_WORKER.REFUSAL.ENABLED = true
local moneyBeforeAI = farmMoney
ptState.level = 0.40
local serviceResult = ADS_AIWorker.serviceVehicle(aiTractor)
equal(serviceResult.changed, true, "AI worker services loose implement fasteners")
equal(serviceResult.missingMoney, false, "AI worker fastener tightening never fails for missing money")
equal(farmMoney, moneyBeforeAI, "AI worker fastener tightening is free")
equal(ptState.level, 1.0, "AI worker restores implementFasteners to 1.0")

ptState.level = 0.15
local refusalReasons = ADS_AIWorker.getRefusalReasons(aiTractor)
local foundFastenersRefusal = false
for _, r in ipairs(refusalReasons) do
    if r.key == "implementFasteners" and r.operation == "tighten" and r.severity > 0 then
        foundFastenersRefusal = true
    end
end
check(foundFastenersRefusal, "AI worker getRefusalReasons flags critically loose implementFasteners")

-- A mechanical drill needs both grease (grams) and chain oil (millilitres).
do
    local C, M, worker = ADS_Consumables, ADS_Maintenance, ADS_AIWorker
    local chainKey, jointKey = "implementChainLubrication", "implementJointLubrication"
    local spec = seeder.spec_AdvancedDamageSystemImplement
    local chain, joint = C.getConsumableState(seeder, chainKey), C.getConsumableState(seeder, jointKey)
    local originalAttached, originalProperty = aiTractor.getAttachedImplements, seeder.propertyState
    aiTractor.getAttachedImplements = function() return {{object = seeder}} end
    joint.level, C.getConsumableState(seeder, "implementBearingLubrication").level = 1, 1
    chain.level = 0
    local fullPrice = C.getChainOilCapacityMl(seeder) * M.getChainOilPricePerMl()
    local dirty, entries = seeder.dirtyCount, #spec.maintenanceLog
    local result = worker.serviceVehicle(aiTractor)
    check(result.changed and not result.missingMoney, "worker oils the dry drill chain")
    near(chain.level, 1, "chain filled")
    near(result.price, fullPrice, "worker prices chain oil by volume")
    near(moneyBeforeAI - farmMoney, fullPrice, "farm charged for one full chain")
    equal(#worker.getRefusalReasons(aiTractor), 0, "oiled drill no longer prevents work")
    equal(seeder.dirtyCount, dirty + 2, "one maintenance update and one consumables update")
    equal(seeder.lastRaisedFlag, spec.adsDirtyFlag_consumables, "oil change uses the consumables flag")
    equal(#spec.maintenanceLog, entries + 1, "worker logs chain oil")
    local entry = spec.maintenanceLog[entries + 1]
    equal(entry.location, M.WORKER_SERVICE_LOG_LOCATION, "chain oil recorded as worker service")
    equal(entry.targetId, chainKey, "chain log target")
    near(entry.price, fullPrice, "chain log price")

    chain.level, farmMoney = 0.75, fullPrice * 0.25 - 0.01
    result = worker.serviceVehicle(aiTractor)
    check(not result.changed and result.missingMoney, "unaffordable top-up remains pending")
    near(chain.level, 0.75, "no oil on insufficient funds")
    near(farmMoney, fullPrice * 0.25 - 0.01, "no payment on insufficient funds")
    equal(seeder.dirtyCount, dirty + 2, "no update for skipped service")
    farmMoney = fullPrice * 0.25 + 0.01
    local job = {vehicleParameter = {getVehicle = function() return aiTractor end}}
    worker.onJobStartWork(job)
    equal(aiTractor.spec_AdvancedDamageSystem.aiWorkerShift.refused, false, "affordable chain top-up allows job start")
    near(chain.level, 1, "worker adds the missing quarter")
    near(farmMoney, 0.01, "only the missing quarter is billed")
    near(entry.price, fullPrice * 1.25, "same-day oil charges accumulate")

    seeder.propertyState, chain.level, farmMoney = 4, 0, -1
    result = worker.serviceVehicle(aiTractor)
    check(result.changed and not result.missingMoney and result.price == 0, "contract chain is oiled free")
    near(chain.level, 1, "contract chain filled")
    near(farmMoney, -1, "contract oil is free even when the farm is in debt")
    seeder.propertyState, chain.level, joint.level, farmMoney = originalProperty, 0.5, 0.5, moneyBeforeAI
    local greasePrice = C.getLubricationPointGrams(seeder, jointKey)
        * M.getGreasePricePerGram(C.getRecommendedGreaseType(jointKey, seeder))
    result = worker.serviceVehicle(aiTractor)
    near(chain.level, 1, "mixed service oils chain")
    near(joint.level, 1, "mixed service greases joint")
    near(moneyBeforeAI - farmMoney, (fullPrice + greasePrice) * 0.5, "mixed service uses both unit prices")

    -- If the point accepts less than requested, bill only the accepted volume.
    local addOil, previousPrice = C.addChainOil, entry.price
    C.addChainOil = function(target, ml) return addOil(target, ml / 2) end
    chain.level = 0
    result = worker.serviceVehicle(aiTractor)
    C.addChainOil = addOil
    near(chain.level, 0.5, "limited dose reaches the point")
    near(result.price, fullPrice * 0.5, "only the accepted volume is charged")
    near(entry.price - previousPrice, result.price, "log uses the actual dose")
    aiTractor.getAttachedImplements, farmMoney = originalAttached, moneyBeforeAI
end

-- Tutorial check: client-safe and fires when attached implement has loose fasteners.
local tutNotifs = {}
ADS_Hud.showNotification = function(msg, _, title)
    tutNotifs[#tutNotifs + 1] = {msg = msg, title = title}
    return true
end
ADS_Config.saveTutorialSettings = function() return true end
ADS_Config.TUTORIAL.MODE = true
ADS_Config._tutorialSettingsLoaded = true
ADS_Config.TUTORIAL.BY_THE_WAY_INTERVAL = 0
for msgId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
    ADS_Config.TUTORIAL.MESSAGES[msgId] = msgId ~= "IMPLEMENT_LOOSE_FASTENERS"
end

g_currentMission.hud = {isVisible = true}
ADS_Main.hud = {notificationPanel = {}, setNotification = function() return true end}
ADS_Main.currentWeather = WeatherType.SUN
ADS_VehicleState = ADS_VehicleState or {getFuelLevelRatio = function() return 1 end}
ptState.level = 0.45
ptImpl.isServer = false
aiTractor.isServer = false
aiTractor.getIsMotorStarted = function() return true end
aiTractor.getLastSpeed = function() return 5 end
aiTractor.getMotorState = function() return MotorState.ON end
aiTractor.getTotalMass = function() return 100 end
aiTractor.spec_AdvancedDamageSystem.fuelState = {level = 1.0}
aiTractor.spec_AdvancedDamageSystem.adsVehicleCapabilities = {}
aiTractor.getConsumerFillUnitIndex = function() return nil end
aiTractor.hasBreakdown = function() return false end
aiTractor.hasEffect = function() return false end
currentVehicle = aiTractor

ADS_Tutorial:loadMap()
ADS_Tutorial.messageDowntime = 0
ADS_Tutorial:update(1000)
equal(#tutNotifs, 1, "remote client displays IMPLEMENT_LOOSE_FASTENERS tutorial")
equal(ADS_Config.TUTORIAL.MESSAGES.IMPLEMENT_LOOSE_FASTENERS, true,
    "IMPLEMENT_LOOSE_FASTENERS marked shown after trigger")

-- Standalone equipment has editor access independently of fastener availability.
check(ADS_PointEditor.isUsable(ptImpl), "ADS_PointEditor recognizes supported tillage implement")
check(ADS_PointEditor.isUsable(seeder), "ADS_PointEditor recognizes standalone drill")

-- Debug panel CONSUMABLES section displays head-vehicle and attached implement subsections
-- (grease points + bolted fasteners) with isolated per-implement click diagnostics.
getTextWidth = function(_, t) return #tostring(t or "") * 0.005 end
getTextHeight = function(s) return s end
setTextColor = noop
setTextBold = noop
setTextAlignment = noop
setTextVerticalAlignment = noop
local renderedTexts = {}
renderText = function(_, _, _, txt) renderedTexts[#renderedTexts + 1] = tostring(txt) end
drawFilledRect = noop
RenderText = {ALIGN_LEFT = 0, ALIGN_RIGHT = 1, ALIGN_CENTER = 2, VERTICAL_ALIGN_TOP = 0, VERTICAL_ALIGN_MIDDLE = 1, VERTICAL_ALIGN_BOTTOM = 2}
ADS_Thermal = {DEFAULT_AMBIENT_TEMP = 20, getSystems = function() return {} end}
ADS_Electrical = {getDebugView = function() return {} end}
ADS_DrivetrainDebug = {getSnapshot = function() return nil end}
ADS_Main.vehicles = {}
AdvancedDamageSystem.getSimulationUpdateMode = function() return "active", 250, 0 end
AdvancedDamageSystem.getVehicleConditionStatus = function() return "GOOD" end
AdvancedDamageSystem.getHasCrawlerTracks = function() return false end

dofile("gui/hud/ADS_DebugPanel.lua")

local dbgHud = {text = {normalSize = 0.012, headerSize = 0.016}}
ADS_DebugPanel.initialize(dbgHud)
dbgHud.debugSectionStates.consumables = true
dbgHud.debugSectionStates["consumables:vehicle"] = true
dbgHud.debugSectionStates["consumables:impl:pt_cult"] = true
dbgHud.debugSelectedConsumableId = "pt_cult:implementFasteners"

renderedTexts = {}

local originalGetLubricationPointOffset = ADS_ServicePoints.getLubricationPointOffset
ADS_ServicePoints.getLubricationPointOffset = function(vehicle, key, defaultsOnly)
    if vehicle == ptImpl then return {0, 0, 0} end
    return originalGetLubricationPointOffset(vehicle, key, defaultsOnly)
end

dbgHud.vehicle = aiTractor
aiTractor.isServer = true
aiTractor.spec_AdvancedDamageSystem = {
    conditionLevel = 1.0, reliability = 1.0, maintainability = 1.0,
    adsVehicleCapabilities = {hasCombustionEngine = true},
    implementObjects = {ptImpl},
    consumables = {
        motorOil = {level = 1.0, quality = 1.0},
        oilFilter = {clogging = 0},
        airFilter = {clogging = 0, permanentClogging = 0},
        airIntake = {clogging = 0},
        fuelFilter = {clogging = 0},
        transmissionHydraulicOil = {level = 1.0, quality = 1.0},
        transmissionHydraulicOilFilter = {clogging = 0},
        coolant = {level = 1.0, quality = 1.0},
        battery = {health = 1.0, soc = 1.0},
        engineDeposits = {level = 0}
    },
    components = {}, componentDebug = {}, debugData = {lubricationPoints = {}}, operatingState = {}
}
aiTractor.spec_motorized = {isMotorStarted = true}
aiTractor.getMotor = function() return {getClutchRotSpeed = function() return 0 end, getMotorRotSpeed = function() return 0 end} end
aiTractor.getMotorLoadPercentage = function() return 0 end
aiTractor.getMotorRpmPercentage = function() return 0 end
aiTractor.getIsAIActive = function() return false end
ptImpl.isServer = true
ptImpl.spec_AdvancedDamageSystemImplement.consumables.implementJointLubrication = {
    level = 0.72, greaseShares = {ORIGINAL = 0.7, PREMIUM = 0.3}, tier = "ORIGINAL", lastReplacementOperatingHours = 12.5
}
ptImpl.spec_AdvancedDamageSystemImplement.consumables.implementBearingLubrication = {
    level = 0.61, greaseShares = {PREMIUM = 1.0}, tier = "PREMIUM", lastReplacementOperatingHours = 14.0
}
ptImpl.spec_AdvancedDamageSystemImplement.debugData.lubricationPoints = {
    implementJoint = {baseRate = 0.5, envMultiplier = 1.2, activeMultiplier = 1.5, totalMultiplier = 1.8, mode = "work", levelToReducePerInterval = 0.15},
    implementBearing = {baseRate = 0.4, envMultiplier = 1.0, activeMultiplier = 2.0, totalMultiplier = 2.0, mode = "work", levelToReducePerInterval = 0.20}
}
ptImpl.spec_AdvancedDamageSystemImplement.debugData.implementFasteners = {
    baseRate = 0.5, envMultiplier = 1.35, activeMultiplier = 1.1, totalMultiplier = 1.485, mode = "work, load 60%", levelToReducePerInterval = 0.7425
}

ADS_DebugPanel.drawActiveVehicleHUD(dbgHud)
local dbgOutput1 = table.concat(renderedTexts, "\n")
check(dbgOutput1:find("AI Tractor (Vehicle |", 1, true) ~= nil,
    "debug consumables renders head vehicle subsection")
check(dbgOutput1:find("(Implement | jnt=72% | brg=61% | bolts=45%)", 1, true) ~= nil,
    "debug consumables renders implement summary header")
check(dbgOutput1:find("LUBRICATION POINTS", 1, true) ~= nil, "debug consumables renders implement lubrication card")
check(dbgOutput1:find("BOLTED FASTENERS", 1, true) ~= nil, "debug consumables renders implement fasteners card")
check(dbgOutput1:find("FASTENERS: Tightness: 45.0%", 1, true) ~= nil,
    "clicking implement fasteners shows fastener diagnostics")

renderedTexts = {}
dbgHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
dbgHud.debugSelectedConsumableId = "pt_cult:implementJointLubrication"
ADS_DebugPanel.drawActiveVehicleHUD(dbgHud)
local dbgOutput2 = table.concat(renderedTexts, "\n")
check(dbgOutput2:find("GREASE: Joints | Level: 72.0%", 1, true) ~= nil
    and dbgOutput2:find("ORIGINAL 70%/PREMIUM 30%", 1, true) ~= nil,
    "clicking implement joint grease shows grease mix diagnostics")

ADS_ServicePoints.getLubricationPointOffset = originalGetLubricationPointOffset

do
    local loader = makeImplement({uniqueId = "debug_loader", name = "MX U410", workAreas = {}})
    local loaderSpec = loader.spec_AdvancedDamageSystemImplement
    loaderSpec.implementCapabilities.isTractorFrontLoader = true
    check(loaderSpec.consumables.implementFasteners ~= nil, "loader fixture has the shared fasteners slot")
    check(not ADS_Consumables.isConsumableApplicable(loader, "implementFasteners"),
        "loader fasteners are not simulated")

    local tractorSpec = aiTractor.spec_AdvancedDamageSystem
    tractorSpec.implementObjects = {loader}
    tractorSpec.implements = {{name = loader.name}}
    dbgHud.debugSectionStates.implements = true
    dbgHud.debugSectionStates["consumables:impl:debug_loader"] = true
    dbgHud.activeVehicleDebugCache.lastUpdateTime = -math.huge
    renderedTexts = {}
    ADS_DebugPanel.drawActiveVehicleHUD(dbgHud)

    local debugOutput = table.concat(renderedTexts, "\n")
    check(debugOutput:find("MX U410 (Implement | jnt=100%)", 1, true) ~= nil,
        "loader consumables summarize only the joint grease")
    check(debugOutput:find("LUBRICATION POINTS", 1, true) ~= nil,
        "loader joint grease remains visible")
    check(debugOutput:find("BOLTED FASTENERS", 1, true) == nil,
        "loader does not show the fasteners card")
    check(debugOutput:find("prof=frontLoader", 1, true) ~= nil,
        "loader is present in the Implements diagnostics")
    check(debugOutput:find("fasteners: lvl=", 1, true) == nil,
        "loader does not show a fasteners line under Implements")
end

print(string.format("ADS_ImplementFastenersTest: %d checks passed", checks))

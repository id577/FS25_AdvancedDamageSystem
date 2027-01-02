-- Base implement effects tests: registry/schemas, PowerConsumer draft force,
-- working speed limit, WorkArea strip/bounce skip + proxy node lifecycle,
-- lateral side pull force, network stream sync, console commands, and DebugPanel.
-- Header ownership, service contracts and workshop completion use catalog profiles.
-- Run: python tests/run_tests.py ADS_ImplementEffectsTest.lua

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
    JOINTTYPE_ATTACHABLEFRONTLOADER = 4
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
Event = { new = function(meta) return setmetatable({}, meta) end }
function Class(class) return { __index = class } end
function InitEventClass() end
Logging = { error = function() end }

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

local registeredConsoleCommands = {}
addConsoleCommand = function(name, desc, funcName, target)
    registeredConsoleCommands[name] = { desc = desc, funcName = funcName, target = target }
end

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
ADS_SettingsSyncEvent = { synchronize = noop }

Input = { MOUSE_BUTTON_LEFT = 1, MOUSE_BUTTON_RIGHT = 3 }
InputBinding = { registerActionEvent = noop, setActionEventTextVisibility = noop }
InputAction = {}

-- Simulated GIANTS engine scene graph & physics primitives.
g_terrainNode = 1
local ROOT_NODE = 100
getRootNode = function() return ROOT_NODE end

local nextNodeId = 1000
local nodePositions = {}
local liveNodes = {}
local deletedNodes = {}

createTransformGroup = function(name)
    nextNodeId = nextNodeId + 1
    local id = nextNodeId
    liveNodes[id] = true
    nodePositions[id] = { x = 0, y = 0, z = 0, name = name }
    return id
end
link = function(parent, child)
    if nodePositions[child] ~= nil then
        nodePositions[child].parent = parent
    end
end
entityExists = function(node)
    return liveNodes[node] == true
end
delete = function(node)
    liveNodes[node] = nil
    deletedNodes[node] = true
end
getWorldTranslation = function(node)
    local p = nodePositions[node] or { x = 0, y = 0, z = 0 }
    return p.x, p.y, p.z
end
setWorldTranslation = function(node, x, y, z)
    nodePositions[node] = nodePositions[node] or {}
    nodePositions[node].x = x
    nodePositions[node].y = y
    nodePositions[node].z = z
end
localDirectionToWorld = function(_, lx, ly, lz)
    return lx or 0, ly or 0, lz or 0
end
localToWorld = function(_, x, y, z) return x or 0, y or 0, z or 0 end
worldToLocal = function(_, x, y, z) return x or 0, y or 0, z or 0 end
getCenterOfMass = function() return 0, 0, 0 end
getIsSleeping = function() return false end
getTerrainAttributesAtWorldPos = function() return 0, 0, 0, 0.5 end
getDensityAtWorldPos = function() return 0 end

local appliedForces = {}
addForce = function(node, dx, dy, dz, px, py, pz, worldSpace)
    table.insert(appliedForces, {
        node = node, dx = dx, dy = dy, dz = dz, px = px, py = py, pz = pz, worldSpace = worldSpace
    })
end

FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function() return true, 0, 1 end
}
FieldDensityMap = { GROUND_TYPE = 1 }
FieldGroundType = {
    NONE = 0, STUBBLE_TILLAGE = 1, CULTIVATED = 2, PLOWED = 3, SEEDBED = 4,
    getTypeByValue = function(v) return v end
}

local missionTime = 10000
local vehiclesByUniqueId = {}
g_currentMission = {
    time = missionTime,
    isMasterUser = true,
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
            getGroundWetness = function() return 0 end,
            getCurrentTemperature = function() return 15 end
        }
    }
}

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_brandManager = {getBrandByIndex = function() return nil end}

source = function(path)
    if path == "scripts/ADS_Config.lua"
        or path == "scripts/ADS_Utils.lua"
        or path == "scripts/core/ADS_ImplementState.lua"
        or path == "scripts/core/ADS_Factors.lua" then
        return dofile(path)
    end
end

AdvancedDamageSystem = AdvancedDamageSystem or {
    STATUS = { READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken" },
    raiseAllADSDirtyFlags = noop
}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/ADS_Main.lua")
dofile("scripts/core/ADS_Headers.lua")
dofile("scripts/core/ADS_Mowers.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_ImplementState.lua")
dofile("scripts/core/ADS_VehicleCatalog.lua")
dofile("scripts/core/catalog/tillage.lua")
dofile("scripts/core/catalog/seeders.lua")
dofile("scripts/core/catalog/headers.lua")
dofile("scripts/core/catalog/mowers.lua")
dofile("scripts/core/ADS_VehicleProfile.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_ImplementSpecialization.lua")
dofile("scripts/events/ADS_ConsoleCommandEvent.lua")
dofile("scripts/ADS_ConsoleCommands.lua")

-- Stream helpers matching FS25 API.
local function makeStream()
    return { index = 0 }
end
streamWriteBool = function(stream, value)
    table.insert(stream, { t = "bool", v = value == true })
    return value == true
end
streamWriteString = function(stream, value)
    table.insert(stream, { t = "string", v = tostring(value) })
end
streamWriteFloat32 = function(stream, value)
    table.insert(stream, { t = "float", v = tonumber(value) or 0 })
end
streamWriteUInt8 = function(stream, value)
    table.insert(stream, { t = "uint8", v = tonumber(value) or 0 })
end
streamWriteUIntN = function(stream, value)
    table.insert(stream, { t = "uintn", v = tonumber(value) or 0 })
end
local function readTyped(stream, t)
    stream.index = stream.index + 1
    local entry = stream[stream.index]
    assert(entry ~= nil, "unexpected EOF reading " .. tostring(t))
    assert(entry.t == t, "stream type mismatch: expected " .. tostring(t) .. ", got " .. tostring(entry.t))
    return entry.v
end
streamReadBool = function(s) return readTyped(s, "bool") end
streamReadString = function(s) return readTyped(s, "string") end
streamReadFloat32 = function(s) return readTyped(s, "float") end
streamReadUInt8 = function(s) return readTyped(s, "uint8") end
streamReadUIntN = function(s) return readTyped(s, "uintn") end

local function makeXml()
    local data = {}
    return {
        data = data,
        getValue = function(_, path, defaultValue)
            local v = data[path]
            if v == nil then return defaultValue end
            return v
        end,
        setValue = function(_, path, val) data[path] = val end,
        hasProperty = function(_, path)
            if data[path] ~= nil then return true end
            for key in pairs(data) do
                local nextChar = key:sub(#path + 1, #path + 1)
                if key:sub(1, #path) == path and (nextChar == "#" or nextChar == ".") then return true end
            end
            return false
        end
    }
end

local function makePlow(opts)
    opts = opts or {}
    local obj = {
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isRegistered = true,
        isVehicleSaved = true,
        propertyState = opts.propertyState or VehiclePropertyState.OWNED,
        ownerFarmId = 1,
        uniqueId = opts.uniqueId or "plow_1",
        configFileName = opts.configFileName or "xml/mounted_plow.xml",
        configurations = opts.configurations,
        rootNode = opts.rootNode or 10,
        lastSpeedKmh = opts.speedKmh or 10,
        isLoweredFlag = opts.isLowered ~= false,
        basePowerMult = opts.basePowerMult or 1.0,
        baseSpeedLimit = opts.baseSpeedLimit or 12.0,
        baseDoCheckSpeedLimit = opts.doCheckSpeedLimit ~= false,
        spec_plow = opts.spec_plow ~= false and { rotationPart = { turnAnimation = "turn" } } or nil,
        spec_cutter = opts.spec_cutter,
        spec_mower = opts.spec_mower,
        spec_cultivator = opts.spec_cultivator,
        spec_fillUnit = opts.spec_fillUnit,
        spec_sowingMachine = opts.spec_sowingMachine,
        spec_workArea = opts.spec_workArea,
        spec_roller = opts.spec_roller,
        spec_speedRotatingParts = opts.spec_speedRotatingParts,
        spec_powerConsumer = {
            forceNode = opts.forceNode or 10,
            forceDirNode = opts.forceDirNode or 10,
            maxForce = opts.maxForce ~= nil and opts.maxForce or 40
        },
        spec_attachable = {
            inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = 99 } }
        },
        spec_AdvancedDamageSystemImplement = {},
        dirtyFlagsRaised = {},
        nextDirtyBit = 1
    }

    obj.getOwnerFarmId = function(self) return self.ownerFarmId end
    obj.getBrand = function() return 0 end
    obj.getFullName = function() return opts.name or "Test Plow 500" end
    obj.getName = function() return opts.name or "Test Plow 500" end
    obj.getTotalMass = function() return opts.mass or 2.5 end
    obj.getLastSpeed = function(self) return self.lastSpeedKmh end
    obj.getIsLowered = function(self) return self.isLoweredFlag end
    obj.getIsAIActive = function() return false end
    obj.getNextDirtyFlag = function(self)
        local flag = self.nextDirtyBit
        self.nextDirtyBit = self.nextDirtyBit * 2
        return flag
    end
    obj.raiseDirtyFlags = function(self, flag)
        table.insert(self.dirtyFlagsRaised, flag)
    end
    obj.getAttacherVehicle = function(self) return self.attacherVehicle end
    obj.getRootVehicle = function(self) return self.attacherVehicle or self end
    obj.adsImplementUpdate = AdvancedDamageSystemImplement.adsImplementUpdate
    obj.setADSImplementPlayerExcluded = AdvancedDamageSystemImplement.setADSImplementPlayerExcluded
    obj.getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded
    obj.getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded
    obj.onLoad = AdvancedDamageSystemImplement.onLoad
    obj.onPostLoad = AdvancedDamageSystemImplement.onPostLoad
    obj.onLoadEnd = AdvancedDamageSystemImplement.onLoadEnd
    obj.onDelete = AdvancedDamageSystemImplement.onDelete
    obj.onPostDetach = AdvancedDamageSystemImplement.onPostDetach
    obj.onUpdate = AdvancedDamageSystemImplement.onUpdate
    obj.saveToXMLFile = AdvancedDamageSystemImplement.saveToXMLFile
    obj.onWriteStream = AdvancedDamageSystemImplement.onWriteStream
    obj.onReadStream = AdvancedDamageSystemImplement.onReadStream
    obj.onWriteUpdateStream = AdvancedDamageSystemImplement.onWriteUpdateStream
    obj.onReadUpdateStream = AdvancedDamageSystemImplement.onReadUpdateStream
    obj.addBreakdown = ADS_VehiclePerformance.addBreakdown
    obj.removeBreakdown = ADS_VehiclePerformance.removeBreakdown
    obj.hasBreakdown = ADS_VehiclePerformance.hasBreakdown
    obj.setBreakdownProgress = ADS_VehiclePerformance.setBreakdownProgress
    obj.getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns
    obj.hasEffect = ADS_VehiclePerformance.hasEffect
    obj.setBreakdownVisible = ADS_VehiclePerformance.setBreakdownVisible
    obj.setBreakdownSelectedForRepair = ADS_VehiclePerformance.setBreakdownSelectedForRepair

    obj.getPowerMultiplier = Utils.overwrittenFunction(
        function(self) return self.basePowerMult end,
        AdvancedDamageSystemImplement.getPowerMultiplier
    )
    obj.getSpeedLimit = Utils.overwrittenFunction(
        function(self) return self.baseSpeedLimit, self.baseDoCheckSpeedLimit end,
        AdvancedDamageSystemImplement.getSpeedLimit
    )

    if opts.nativeDamage ~= nil then
        obj.nativeDamage = opts.nativeDamage
        obj.getDamageAmount = function(self) return self.nativeDamage end
        obj.setDamageAmount = function(self, value) self.nativeDamage = value end
    end
    for name, fn in pairs(opts.workshopMethods or {}) do obj[name] = fn end
    vehiclesByUniqueId[obj.uniqueId] = obj
    obj:onLoad()
    if opts.firstHandover then
        obj:onPostLoad(nil)
    else
        obj:onPostLoad({ xmlFile = opts.xmlFile or makeXml(), key = "vehicles.vehicle(0)", resetVehicles = false })
    end
    obj:onLoadEnd()
    return obj
end

storeItemsByXml["xml/mounted_plow.xml"] = { categoryName = "PLOWS" }

-- ==========================================================
-- 1. EFFECT REGISTRY & PARAMETER SCHEMAS
-- ==========================================================

local expectedEffects = {
    "IMPLEMENT_DRAFT_FORCE_MODIFIER",
    "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
    "IMPLEMENT_WORK_AREA_SKIP",
    "IMPLEMENT_SIDE_PULL"
}
local seenIds = {}
for _, name in ipairs(expectedEffects) do
    local def = ADS_VehiclePerformance.EffectRegistry[name]
    check(def ~= nil, name .. " registered in EffectRegistry")
    equal(def.domain, "implement", name .. " domain is 'implement'")
    check(def.registryId ~= nil and def.registryId > 300, name .. " appended without shifting legacy IDs")
    check(not seenIds[def.registryId], name .. " has unique registryId")
    seenIds[def.registryId] = true
    local resolvedName, resolvedDef = ADS_VehiclePerformance.getEffectDefinition(def.registryId)
    equal(resolvedName, name, name .. " resolves by numeric registryId")
    equal(resolvedDef, def, name .. " definition matches lookup")
end

local skipSchema = ADS_VehiclePerformance.getEffectParameterSchema("IMPLEMENT_WORK_AREA_SKIP")
check(skipSchema ~= nil, "skip schema exists")
equal(table.concat(skipSchema.positional, ","), "value,mode,pos,period,duration", "skip positional params order")
equal(skipSchema.optional.mode, true, "skip mode optional")
equal(skipSchema.optional.pos, true, "skip pos optional")

local pullSchema = ADS_VehiclePerformance.getEffectParameterSchema("IMPLEMENT_SIDE_PULL")
check(pullSchema ~= nil, "side pull schema exists")
equal(table.concat(pullSchema.positional, ","), "value,maxRatio", "side pull positional params order")
equal(pullSchema.optional.maxRatio, true, "side pull maxRatio optional")

-- ==========================================================
-- 2. DEBUG EFFECT RESOLUTION, EXCLUSION & DIRTY FLAG
-- ==========================================================

local plow = makePlow({ uniqueId = "plow_dbg", name = "Lemken Juwel 8" })
local tractor = {
    isServer = true,
    rootNode = 1,
    spec_AdvancedDamageSystem = {
        currentState = 1,
        adsVehicleCapabilities = {},
        components = {},
        factors = {},
        activeBreakdowns = {},
        componentSystemResources = {},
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
        implements = { { name = "Lemken Juwel 8", mass = 2500, jointTypeId = 1 } },
        implementObjects = { plow },
        conditionLevel = 1.0
    },
    getFullName = function() return "Test Tractor 300" end,
    getMotor = function() return {} end,
    getIsADSExcluded = function() return false end,
    getIsAIActive = function() return false end,
    getOperatingTime = function() return 0 end,
    getFormattedOperatingTime = function() return 0 end,
    getAttachedImplements = function() return { { object = plow } } end,
    getSelectedImplement = function() return { object = plow } end
}
plow.attacherVehicle = tractor

local ok, err = ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER", { value = 0.5 })
check(ok == true and err == nil, "setDebugEffect works on implement")
equal(plow.dirtyFlagsRaised[#plow.dirtyFlagsRaised], plow.spec_AdvancedDamageSystemImplement.adsDirtyFlag_effects,
    "setDebugEffect raises adsDirtyFlag_effects on implement")

local resolvedDraft = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER")
check(resolvedDraft ~= nil, "resolveEffect resolves debug effect on implement")
near(resolvedDraft.value, 0.5, "resolved IMPLEMENT_DRAFT_FORCE_MODIFIER value")

-- Excluded implement resolves to nil without deleting stored debugEffects.
plow:setADSImplementPlayerExcluded(true)
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "excluded implement resolves no effects")
plow:setADSImplementPlayerExcluded(false)
check(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER") ~= nil,
    "un-excluding implement restores effect resolution")

-- ==========================================================
-- 3. IMPLEMENT_DRAFT_FORCE_MODIFIER & IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER
-- ==========================================================

near(plow:getPowerMultiplier(), 1.5, "getPowerMultiplier scales base 1.0 by (1 + 0.5)")
plow.basePowerMult = 0
equal(plow:getPowerMultiplier(), 0, "getPowerMultiplier keeps 0 when lifted / inactive")
plow:setADSImplementPlayerExcluded(true)
plow.basePowerMult = 1.0
equal(plow:getPowerMultiplier(), 1.0, "excluded implement restores native getPowerMultiplier")
plow:setADSImplementPlayerExcluded(false)
near(plow:getPowerMultiplier(), 1.5, "restored getPowerMultiplier scaling")

check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", { value = -0.35 }),
    "set speed limit modifier")
local slWorking, doCheckW = plow:getSpeedLimit(true)
near(slWorking, 12.0 * 0.65, "getSpeedLimit reduces active working speed limit")
equal(doCheckW, true, "doCheckSpeedLimit preserved")

plow.baseDoCheckSpeedLimit = false
local slTransport, doCheckT = plow:getSpeedLimit(false)
equal(slTransport, 12.0, "transport speed (doCheckSpeedLimit=false) not modified")
equal(doCheckT, false, "transport doCheckSpeedLimit preserved")
plow.baseDoCheckSpeedLimit = true

-- Clamp check against MIN_SPEED_LIMIT_FACTOR (0.20).
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", { value = -0.80 }),
    "set strong speed limit modifier")
local slClamped = plow:getSpeedLimit(true)
near(slClamped, 12.0 * 0.20, "speed limit respects MIN_SPEED_LIMIT_FACTOR floor")

-- Clear those before subsequent tests
ADS_VehiclePerformance.clearDebugEffects(plow)

-- ==========================================================
-- 4. IMPLEMENT_WORK_AREA_SKIP (STRIP, BOUNCE, COMBINED, CLEANUP)
-- ==========================================================

local waStart = createTransformGroup("origStart")
local waWidth = createTransformGroup("origWidth")
local waHeight = createTransformGroup("origHeight")
setWorldTranslation(waStart, 0, 0, 0)
setWorldTranslation(waWidth, 4, 0, 0)
setWorldTranslation(waHeight, 0, 0, -1)

local workArea = { start = waStart, width = waWidth, height = waHeight }
local processedCalls = {}
local plowAreaWrapper = Utils.overwrittenFunction(function(_, area, _)
    local sx, sy, sz = getWorldTranslation(area.start)
    local wx, wy, wz = getWorldTranslation(area.width)
    local hx, hy, hz = getWorldTranslation(area.height)
    table.insert(processedCalls, {
        sx = sx, wx = wx, hx = hx, zs = sz, zw = wz, zh = hz, area = math.abs(wx - sx)
    })
    return math.abs(wx - sx), 4.0
end, AdvancedDamageSystemImplement.processSoilWorkArea)

-- Unmodified pass
processedCalls = {}
local c0, t0 = plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 1, "baseline calls superFunc once with original area")
near(c0, 4.0, "baseline changed area")
near(t0, 4.0, "baseline total area")

-- Mode 0: central 30% strip around pos=0.5 -> [0, 1.4] and [2.6, 4.0]
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 0.30, mode = 0, pos = 0.5 }),
    "set strip skip mode=0 value=0.30 pos=0.5")
processedCalls = {}
local cStrip, tStrip = plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 2, "central strip splits work area into 2 sub-strips")
near(processedCalls[1].sx, 0.0, "left segment start X")
near(processedCalls[1].wx, 1.4, "left segment width X")
near(processedCalls[2].sx, 2.6, "right segment start X")
near(processedCalls[2].wx, 4.0, "right segment width X")
near(cStrip, 2.8, "total changed area minus 30% gap")
local skipRt = ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP")
equal(skipRt.status, "STRIP", "skip runtime status=STRIP")
near(skipRt.stripWidth, 0.30, "skip runtime stripWidth")

-- Mode 0 edge strip: pos=0, value=0.25 -> left skipped, only [1.0, 4.0] runs
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 0.25, mode = 0, pos = 0.0 }),
    "set edge strip pos=0 value=0.25")
processedCalls = {}
local cEdge = plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 1, "edge strip runs single remaining segment")
near(processedCalls[1].sx, 1.0, "edge strip starts at 0.25 * 4m = 1.0m")
near(processedCalls[1].wx, 4.0, "edge strip ends at 4.0m")
near(cEdge, 3.0, "edge strip changed area = 3.0")

-- Full skip (value >= 0.99)
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 1.0, mode = 0 }),
    "set full skip value=1.0")
processedCalls = {}
local cFull, tFull = plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 0, "full skip suppresses superFunc")
equal(cFull, 0, "full skip returns 0 changed area")
equal(tFull, 0, "full skip returns 0 total area")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP").status, "SKIP", "full skip runtime status=SKIP")

-- The recorded reading follows the same strip and duty cycle, also after saving.
do
    local function estimate(effects)
        return AdvancedDamageSystemImplement.estimatePerformance(
            ADS_Utils.deserializeEffectSnapshot(ADS_Utils.serializeEffectSnapshot(effects)))
    end
    local sound = estimate({})
    for _, key in ipairs({"workSpeedRatio", "draftRatio", "hydraulicRatio", "seedUsageRatio"}) do
        near(sound[key], 1, "a sound implement reads 1 for " .. key)
    end
    near(sound.soilWork.workedShare + sound.sowing.workedShare, 2, "a sound implement works its whole area")
    equal(sound.sidePull + sound.oilLoss, 0, "a sound implement neither pulls aside nor leaks")
    local strip = estimate({IMPLEMENT_WORK_AREA_SKIP = {value = 0.30, metadata = {mode = 0, pos = 0.5}}})
    near(strip.soilWork.workedShare, 0.70, "a strip leaves the rest of the width")
    check(strip.soilWork.hasStrip and not strip.soilWork.hasGaps, "a strip is named alone")
    local gaps = estimate({IMPLEMENT_WORK_AREA_SKIP = {value = 0.5, metadata = {mode = 1, period = 1000, duration = 400}}})
    near(gaps.soilWork.workedShare, 825 / 1225, "gaps leave the working part of the cycle")
    check(gaps.soilWork.hasGaps and not gaps.soilWork.hasStrip, "gaps are named alone")
    local both = estimate({IMPLEMENT_WORK_AREA_SKIP = {value = 0.5, metadata = {mode = 2, period = 1000, duration = 400}}})
    near(both.soilWork.workedShare, 0.75 * 825 / 1225, "a strip and gaps add up")
    check(both.soilWork.hasGaps and both.soilWork.hasStrip, "a strip and gaps are both named")
    equal(estimate({IMPLEMENT_WORK_AREA_SKIP = {value = 1, metadata = {mode = 0}}}).soilWork.workedShare, 0, "a full skip works nothing")
    near(estimate({IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = {value = -0.95}}).workSpeedRatio, 0.2,
        "the working speed keeps its floor")
end

-- Mode 1 bounce: WORK -> BOUNCING -> WORK across ticks, and single advance per timestamp across multiple work areas.
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 0.5, mode = 1, period = 1000, duration = 400 }),
    "set bounce mode=1")
missionTime = 20000
g_currentMission.time = missionTime
processedCalls = {}
-- workDuration = 1000 * (1.25 - 0.85 * 0.5) = 825 ms; skipDuration = 400 * (0.65 + 0.35) = 400 ms
plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 1, "bounce starts in WORK phase")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP").status, "WORK", "bounce WORK runtime status")

-- Advance to 850 ms elapsed across two work areas sharing timestamp 20850
missionTime = 20850
g_currentMission.time = missionTime
processedCalls = {}
plowAreaWrapper(plow, workArea, 850)
equal(#processedCalls, 0, "bounce enters BOUNCING skip phase when work timer expires")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP").status, "BOUNCING", "bounce runtime status=BOUNCING")
local skipTimerBeforeSecondArea = plow.spec_AdvancedDamageSystemImplement.adsWorkAreaSkipState.timerMs
plowAreaWrapper(plow, workArea, 850)
equal(plow.spec_AdvancedDamageSystemImplement.adsWorkAreaSkipState.timerMs, skipTimerBeforeSecondArea,
    "second work area in same frame/timestamp does not double-advance bounce timer")

-- Advance past 400 ms bounce duration -> back to WORK
missionTime = 21300
g_currentMission.time = missionTime
processedCalls = {}
plowAreaWrapper(plow, workArea, 450)
equal(#processedCalls, 1, "bounce recovers back to WORK phase")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP").status, "WORK", "recovered bounce runtime status=WORK")

-- Mode 2 combined: strip active during WORK phase and runtime status=COMBINED
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 0.6, mode = 2, pos = 0.5, period = 1000, duration = 400 }),
    "set combined mode=2")
processedCalls = {}
plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 2, "combined mode splits strip during WORK phase")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_WORK_AREA_SKIP").status, "COMBINED", "combined runtime status=COMBINED")

-- Save proxy IDs to verify cleanup on onDelete
local proxyStart = plow.spec_AdvancedDamageSystemImplement.adsWorkAreaProxyNodes.start
local proxyWidth = plow.spec_AdvancedDamageSystemImplement.adsWorkAreaProxyNodes.width
local proxyHeight = plow.spec_AdvancedDamageSystemImplement.adsWorkAreaProxyNodes.height
check(entityExists(proxyStart) and entityExists(proxyWidth) and entityExists(proxyHeight),
    "proxy TransformGroups exist before onDelete")

-- ==========================================================
-- 5. IMPLEMENT_SIDE_PULL
-- ==========================================================

ADS_VehiclePerformance.clearDebugEffects(plow)
plow.spec_AdvancedDamageSystemImplement.operatingState = {
    hasWorkContact = true,
    speedKmh = 10.0,
    operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
}
plow.lastSpeedKmh = 10.0
plow.isLoweredFlag = true
plow.basePowerMult = 1.0

check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_SIDE_PULL", { value = 0.5, maxRatio = 0.40 }),
    "set side pull right (+0.5)")
appliedForces = {}
plow:onUpdate(16)
equal(#appliedForces, 1, "onUpdate applies single lateral force during WORK_CONTACT")
-- Expected: 40 * 0.40 * 0.5 * 1.0 = 8.0 kN; GIANTS +X is left, so dx = -8.0 pulls right.
near(appliedForces[1].dx, -8.0, "positive side pull produces -X force (pulls right)")
local pullRt = ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_SIDE_PULL")
equal(pullRt.active, true, "side pull runtime active=true")
near(pullRt.appliedForceKn, 8.0, "side pull runtime appliedForceKn")
equal(pullRt.direction, 1, "side pull direction=+1")

-- Negative pulls left (+X) & scales with speed ramp (< 5 km/h).
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_SIDE_PULL", { value = -0.5, maxRatio = 0.40 }),
    "set side pull left (-0.5)")
plow.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 2.5
plow.lastSpeedKmh = 2.5
appliedForces = {}
plow:onUpdate(16)
near(appliedForces[1].dx, 4.0, "negative side pull ramps with speed/5kmh and pulls left (+X)")

-- Zero force when lifted or no work contact or excluded
plow.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = false
appliedForces = {}
plow:onUpdate(16)
equal(#appliedForces, 0, "no side pull without work contact")
equal(ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_SIDE_PULL").active, false, "side pull runtime becomes inactive")

plow.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = true
plow.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 0.2
appliedForces = {}
plow:onUpdate(16)
equal(#appliedForces, 0, "no side pull below MIN_SPEED_KMH")

-- ==========================================================
-- 6. NETWORK STREAM SYMMETRY (JOIN + UPDATE STREAM)
-- ==========================================================

plow.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 10.0
plow.lastSpeedKmh = 10.0
check(ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_WORK_AREA_SKIP", { value = 0.40, mode = 0, pos = 0.25 }),
    "add strip skip alongside side pull for stream test")

local netClient = makePlow({ uniqueId = "plow_net_client", isServer = false, isClient = true })
local joinStream = makeStream()
plow:onWriteStream(joinStream, {})
netClient:onReadStream(joinStream, {})
equal(joinStream.index, #joinStream, "onReadStream consumes exact bytes written by onWriteStream")

local clientPull = ADS_VehiclePerformance.resolveEffect(netClient, "IMPLEMENT_SIDE_PULL")
local clientSkip = ADS_VehiclePerformance.resolveEffect(netClient, "IMPLEMENT_WORK_AREA_SKIP")
check(clientPull ~= nil and clientSkip ~= nil, "client receives all implement debugEffects on join stream")
near(clientPull.value, -0.5, "client synced IMPLEMENT_SIDE_PULL value")
near(clientSkip.value, 0.40, "client synced IMPLEMENT_WORK_AREA_SKIP value")
near(clientSkip.metadata.pos, 0.25, "client synced IMPLEMENT_WORK_AREA_SKIP metadata.pos")

-- Update stream when effects dirty flag fires
ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER", { value = 0.75 })
local updateStream = makeStream()
local c2sConn = { getIsServer = function() return true end }
local s2cConn = { getIsServer = function() return false end }
local effectsMask = plow.spec_AdvancedDamageSystemImplement.adsDirtyFlag_effects
plow:onWriteUpdateStream(updateStream, s2cConn, effectsMask)
netClient:onReadUpdateStream(updateStream, 0, c2sConn)
equal(updateStream.index, #updateStream, "onReadUpdateStream consumes exact bytes written by onWriteUpdateStream")
near(ADS_VehiclePerformance.resolveEffect(netClient, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.75,
    "dirty update stream syncs updated debugEffects")

-- ==========================================================
-- 7. CONSOLE COMMANDS, FRONT WEIGHT PRIORITY & DEBUG PANEL
-- ==========================================================

check(registeredConsoleCommands["ads_implAddEffect"] ~= nil, "ads_implAddEffect registered")
check(registeredConsoleCommands["ads_implRemoveEffect"] ~= nil, "ads_implRemoveEffect registered")
check(registeredConsoleCommands["ads_implEffects"] ~= nil, "ads_implEffects registered")

-- Simulate a tractor carrying a front weight [1] (unsupported) and two supported implements:
-- front cultivator [2] and rear plow [3].
local frontWeight = {
    isServer = true,
    spec_AdvancedDamageSystemImplement = {
        isExcludedByPlayer = false,
        implementCapabilities = { tillageProfile = "none", hasSoilTools = false },
        debugEffects = {},
        effectRevision = 0,
        resolvedEffectCache = {},
        effectRuntime = {}
    },
    getFullName = function() return "AGCO 650" end,
    getName = function() return "AGCO 650" end,
    getIsADSImplementExcluded = function() return false end,
    getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
    getNextDirtyFlag = function() return 1 end,
    raiseDirtyFlags = noop
}
local frontRoller = {
    isServer = true,
    spec_AdvancedDamageSystemImplement = {
        isExcludedByPlayer = false,
        implementCapabilities = { tillageProfile = "roller", hasSoilTools = true },
        debugEffects = {},
        effectRevision = 0,
        resolvedEffectCache = {},
        effectRuntime = {}
    },
    getFullName = function() return "Front Roller 300" end,
    getName = function() return "Front Roller 300" end,
    getIsADSImplementExcluded = function() return false end,
    getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
    getNextDirtyFlag = function() return 1 end,
    raiseDirtyFlags = noop
}
tractor.getAttachedImplements = function()
    return { { object = frontWeight }, { object = plow }, { object = frontRoller } }
end
tractor.getSelectedImplement = function()
    return { object = frontWeight }
end
tractor.spec_AdvancedDamageSystem.implements = {
    { name = "AGCO 650", mass = 650, jointTypeId = 1 },
    { name = "Lemken Juwel 8", mass = 2500, jointTypeId = 1 },
    { name = "Front Roller 300", mass = 900, jointTypeId = 1 }
}
tractor.spec_AdvancedDamageSystem.implementObjects = { frontWeight, plow, frontRoller }

local cmd = AdvancedDamageSystem.ConsoleCommands
local savedLocalPlayer = g_localPlayer
g_localPlayer = { getCurrentVehicle = function() return tractor end }
ADS_VehiclePerformance.clearDebugEffects(plow)

-- Missing or non-numeric implIndex is rejected cleanly without mutating front weight or plow.
cmd:implAddEffect("IMPLEMENT_DRAFT_FORCE_MODIFIER", "0.60")
equal(ADS_VehiclePerformance.resolveEffect(frontWeight, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "front weight [1] untouched when first argument is not an integer implIndex")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "plow [2] untouched when first argument is not an integer implIndex")
cmd:implAddEffect("2")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "plow [2] untouched when effect argument is missing")

-- Explicit index 2 targets rear plow [2]; unsupported front weight [1] never resolves ADS effects.
cmd:implAddEffect("2", "IMPLEMENT_DRAFT_FORCE_MODIFIER", "0.60")
equal(ADS_VehiclePerformance.resolveEffect(frontWeight, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "front weight [1] untouched when targeting index 2")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.60,
    "ads_implAddEffect targets plow [2] by explicit index 2")

cmd:implAddEffect("1", "309", "0.25")
equal(ADS_VehiclePerformance.resolveEffect(frontWeight, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "unsupported front weight [1] never resolves ADS draft effect")
ADS_VehiclePerformance.clearDebugEffects(frontWeight)

cmd:implAddEffect("3", "309", "0.25")
near(ADS_VehiclePerformance.resolveEffect(frontRoller, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.25,
    "explicit index 3 targets supported front roller [3]")
ADS_VehiclePerformance.clearDebugEffects(frontRoller)

local skipId = tostring(ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_WORK_AREA_SKIP.registryId)
cmd:addEffect(skipId, "0.35", "mode=2", "pos=0.7")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP"), nil,
    "ads_addEffect no longer auto-routes implement effects to plow")
equal(ADS_VehiclePerformance.resolveEffect(frontWeight, "IMPLEMENT_WORK_AREA_SKIP"), nil,
    "ads_addEffect does not apply implement effect to front weight")
cmd:implAddEffect("2", skipId, "0.35", "mode=2", "pos=0.7")
local directSkip = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP")
check(directSkip ~= nil, "ads_implAddEffect applies IMPLEMENT_WORK_AREA_SKIP to plow [2]")
near(directSkip.value, 0.35, "direct skip value")
equal(directSkip.metadata.mode, 2, "direct skip mode")
near(directSkip.metadata.pos, 0.7, "direct skip pos")

-- Invalid impl index rejected cleanly without mutating plow
cmd:implAddEffect("9", "IMPLEMENT_SIDE_PULL", "0.5")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_SIDE_PULL"), nil, "out-of-range implIndex rejected")

-- Valid side pull add + real operatingState draft force & speed limit runtime update
cmd:implAddEffect("2", "IMPLEMENT_SIDE_PULL", "0.5", "maxRatio=0.4")
plow.lastSpeedKmh = 10.0
plow.basePowerMult = 1.0
ADS_ImplementState.updateHitchContext(plow)
plow.spec_AdvancedDamageSystemImplement.hitchContext.isAttached = true
plow.spec_AdvancedDamageSystemImplement.hitchContext.isLowered = true
plow.spec_AdvancedDamageSystemImplement.hitchContext.rootVehicle = tractor
ADS_ImplementState.updateOperatingState(plow, missionTime)
plow.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = true
plow.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 10.0
plow:onUpdate(16)

local opState = plow.spec_AdvancedDamageSystemImplement.operatingState
near(opState.rawPowerMultiplier, 1.60, "operatingState exposes unclamped rawPowerMultiplier=1.60")
near(opState.powerMultiplier, 1.0, "operatingState keeps clamped wear powerMultiplier=1.0")
near(opState.effectiveDraftForce, 40.0, "operatingState keeps clamped effectiveDraftForce=40.0 kN for wear")
near(opState.rawDraftForce, 64.0, "operatingState exposes unclamped rawDraftForce=64.0 kN")
local draftRt = ADS_VehiclePerformance.getEffectRuntime(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER")
check(draftRt ~= nil and draftRt.active == true, "getPowerMultiplier populates IMPLEMENT_DRAFT_FORCE_MODIFIER runtime")
near(draftRt.baseForceKn, 40.0, "draft runtime baseForceKn")
near(draftRt.appliedForceKn, 64.0, "draft runtime appliedForceKn")

local renderedTexts = {}
RenderText = { ALIGN_LEFT = 0, VERTICAL_ALIGN_TOP = 0 }
getTextWidth = function(size, text) return size * #(tostring(text or "")) * 0.5 end
setTextAlignment = noop
setTextVerticalAlignment = noop
setTextBold = noop
setTextColor = noop
drawFilledRect = noop
renderText = function(_, _, _, text) table.insert(renderedTexts, tostring(text or "")) end
g_i18n = {
    getText = function(_, key)
        if key == "ads_debug_update_interval" then return "%s | %d ms" end
        if key == "ads_debug_update_waiting" then return "waiting %ds" end
        return tostring(key)
    end,
    hasText = function() return false end
}
ADS_Consumables = { getLowestSupportedLubricationLevel = function() return 1.0 end }
AdvancedDamageSystem.getSimulationUpdateMode = function() return "active", 250, 0 end
ADS_Config.DEBUG = true

dofile("gui/hud/ADS_DebugPanel.lua")
local hud = { vehicle = tractor, text = { normalSize = 0.014 } }
ADS_DebugPanel.initialize(hud)
local hudStates = ADS_DebugPanel.getSectionStates(hud)
hudStates.implements = true
hudStates.effects = true
hudStates["effects:impl:plow_dbg"] = true
ADS_DebugPanel.setVisible(hud, true)
ADS_DebugPanel.drawActiveVehicleHUD(hud)

local sawImplEffectsHeader = false
local sawSidePullDetails = false
local sawDraftEffect = false
local sawDraftInModeLine = false
for _, line in ipairs(renderedTexts) do
    if line:find("[-] Lemken Juwel 8 (Implement | effects=3)", 1, true) ~= nil then
        sawImplEffectsHeader = true
    end
    if line:find("IMPLEMENT_SIDE_PULL", 1, true) ~= nil and line:find("sidePull{active:true", 1, true) ~= nil then
        sawSidePullDetails = true
    end
    if line:find("IMPLEMENT_DRAFT_FORCE_MODIFIER", 1, true) ~= nil
        and line:find("draft{active:true base:40.0kN cur:64.0kN max:40.0kN mult:1.60}", 1, true) ~= nil then
        sawDraftEffect = true
    end
    if line:find("draft=64.0/40.0kN", 1, true) ~= nil then
        sawDraftInModeLine = true
    end
end
check(sawImplEffectsHeader, "DebugPanel renders expanded Active Effects subsection for plow with effects=3")
check(sawSidePullDetails, "DebugPanel renders IMPLEMENT_SIDE_PULL runtime details")
check(sawDraftEffect, "DebugPanel renders IMPLEMENT_DRAFT_FORCE_MODIFIER runtime details")
check(sawDraftInModeLine, "DebugPanel renders live draft=64.0/40.0kN in Implements section")

cmd:implRemoveEffect("2", "IMPLEMENT_DRAFT_FORCE_MODIFIER")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil, "ads_implRemoveEffect clears single effect by index")
cmd:removeEffect(skipId)
check(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP") ~= nil, "ads_removeEffect no longer auto-routes implement removal")
cmd:implRemoveEffect("2", skipId)
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP"), nil, "ads_implRemoveEffect removes implement effect by index")
cmd:implEffects()
cmd:implRemoveEffect("2", "all")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_SIDE_PULL"), nil, "ads_implRemoveEffect <index> all clears remaining debug effects")

-- ==========================================================
-- 8. PLOWSHARES WEAR EFFECTS & PLOW_SHARES_FAILURE LIFECYCLE
-- ==========================================================

local hoseDef = ADS_VehiclePerformance.getConditionDefinition("HYDRAULIC_HOSE_FAILURE")
local plowDef = ADS_VehiclePerformance.getConditionDefinition("PLOW_SHARES_FAILURE")
check(plowDef ~= nil, "PLOW_SHARES_FAILURE registered in ConditionRegistry")
equal(plowDef.registryId, hoseDef.registryId + 1, "PLOW_SHARES_FAILURE registryId appended after HYDRAULIC_HOSE_FAILURE")
equal(plowDef.componentId, "plowShares", "PLOW_SHARES_FAILURE owned by plowShares")
equal(plowDef.applicability, ADS_Components.APPLICABILITY.IMPLEMENT_PLOW, "PLOW_SHARES_FAILURE scoped to implementPlow")
equal(ADS_VehiclePerformance.isFailureRandomlyTriggerable("PLOW_SHARES_FAILURE"), true,
    "PLOW_SHARES_FAILURE is stress-triggerable")

-- Wear effect thresholds (rule: >= 40% resource exhausted; draft starts at 40% remaining, speed limit at 20% remaining)
cmd:implSetComponentResource("2", "plowShares", "0.45")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "plowShares draft wear effect inactive above 40% remaining resource (0.45)")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
    "plowShares speed limit wear effect inactive at 0.45")

cmd:implSetComponentResource("2", "plowShares", "0.40")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.05,
    "plowShares draft wear starts at 40% remaining resource (0.05)")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
    "plowShares speed limit wear still inactive at 40% remaining resource")

cmd:implSetComponentResource("2", "plowShares", "0.20")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.15,
    "plowShares draft wear scales quadratically at 20% remaining resource (0.15)")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.05,
    "plowShares speed limit wear starts at 20% remaining resource (-0.05)")

cmd:implSetComponentResource("2", "plowShares", "0.00")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.45,
    "plowShares draft wear reaches +45% at 0% remaining resource")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.25,
    "plowShares speed limit wear reaches -25% at 0% remaining resource")

-- Invalid / inapplicable implement console breakdown commands rejected cleanly
cmd:implAddBreakdown("1", "PLOW_SHARES_FAILURE", "0.5")
equal(ADS_VehiclePerformance.hasBreakdown(frontWeight, "PLOW_SHARES_FAILURE"), false,
    "PLOW_SHARES_FAILURE rejected on front counterweight [1]")
cmd:implSetComponentResource("2", "nonExistentComp", "0.5")
cmd:implSetComponentResource("2", "plowShares", "1.00")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
    "restoring plowShares to 1.00 clears wear effects")

-- Breakdown progression via console commands
cmd:implAddBreakdown("2", tostring(plowDef.registryId), "0.00")
equal(plow:hasBreakdown("PLOW_SHARES_FAILURE"), true, "ads_implAddBreakdown attaches PLOW_SHARES_FAILURE by short ID")
equal(#ADS_ServicePoints.getVisualFindings(plow), 0, "early plowshare fault is not yet visible")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.15,
    "stage 1 PLOW_SHARES_FAILURE draft=+15%")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_SIDE_PULL").value, 0.25,
    "stage 1 PLOW_SHARES_FAILURE sidePull=0.25")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
    "speed limit inactive below breakdownProgress=0.20")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP"), nil,
    "work area skip inactive below breakdownProgress=0.25")

cmd:implSetBreakdownProgress("2", "0.30")
equal(ADS_ServicePoints.getVisualFindings(plow)[1].textKey, "ads_inspection_finding_plow_shares_chipped",
    "plowshare fault describes the chipped cutting edges")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.10,
    "stage 2 speed limit active at progress=0.30")
local bdSkipStrip = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP")
check(bdSkipStrip ~= nil, "stage 2 strip skip active at progress=0.30")
near(bdSkipStrip.value, 0.265, "stage 2 strip skip width at progress=0.30")
equal(bdSkipStrip.metadata.mode, 0, "stage 2 strip skip mode=0")
near(bdSkipStrip.metadata.pos, 0.75, "stage 2 strip skip pos=0.75")

cmd:implSetBreakdownProgress("2", "0.75")
local bdSkipCombined = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP")
check(bdSkipCombined ~= nil, "stage 3 combined skip active at progress=0.75")
near(bdSkipCombined.value, 0.66, "stage 3 combined skip overrides strip skip (max)")
equal(bdSkipCombined.metadata.mode, 2, "stage 3 combined skip adopts mode=2")
equal(bdSkipCombined.metadata.period, 1800, "stage 3 combined skip period=1800")
equal(bdSkipCombined.metadata.duration, 850, "stage 3 combined skip duration=850")

cmd:implSetBreakdownProgress("2", "1.00")
local bdSkipTerminal = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP")
near(bdSkipTerminal.value, 1.0, "terminal progress=1.00 activates full skip=1.0")
processedCalls = {}
local cTerm, tTerm = plowAreaWrapper(plow, workArea, 16)
equal(#processedCalls, 0, "terminal PLOW_SHARES_FAILURE prevents tillage superFunc call")
equal(cTerm, 0, "terminal changed area = 0")
equal(tTerm, 0, "terminal total area = 0")

-- Stacking of wear + breakdown draft force
cmd:implSetComponentResource("2", "plowShares", "0.00")
cmd:implSetBreakdownProgress("2", "0.00")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.60,
    "wear (0.45) and breakdown (0.15) draft modifiers sum cleanly to 0.60")
near(plow:getPowerMultiplier(), 1.60, "plow:getPowerMultiplier reflects combined wear+breakdown draft")

-- DebugPanel renders breakdown count for plow
missionTime = missionTime + 1000
g_currentMission.time = missionTime
hudStates.states = true
hudStates["states:impl:plow_dbg"] = true
renderedTexts = {}
ADS_DebugPanel.drawActiveVehicleHUD(hud)
local sawBreakdownHeader = false
for _, line in ipairs(renderedTexts) do
    if line:find("Lemken Juwel 8 (Implement | breakdowns=1, states=0)", 1, true) ~= nil then
        sawBreakdownHeader = true
    end
end
check(sawBreakdownHeader, "DebugPanel renders Implement | breakdowns=1 for plow with active PLOW_SHARES_FAILURE")

-- Savegame round-trip & backward compatibility when #breakdowns is missing
ADS_VehiclePerformance.setDebugEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER", { value = 0.10 })
local saveXml = makeXml()
plow:saveToXMLFile(saveXml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
check(type(saveXml.data["vehicles.vehicle(0).ADSImplement#breakdowns"]) == "string"
    and saveXml.data["vehicles.vehicle(0).ADSImplement#breakdowns"] ~= "",
    "saveToXMLFile persists implement #breakdowns")

local loadedPlow = makePlow({
    uniqueId = "plow_loaded",
    xmlFile = saveXml
})
equal(loadedPlow:hasBreakdown("PLOW_SHARES_FAILURE"), true, "onPostLoad restores implement activeBreakdowns")
near(ADS_VehiclePerformance.resolveEffect(loadedPlow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.70,
    "loaded plow resolves saved wear (0.45) + breakdown (0.15) + debug (0.10) draft force")

-- Backward compatibility: missing #breakdowns on legacy save loads cleanly with zero breakdowns
local legacyXml = makeXml()
legacyXml:setValue("vehicles.vehicle(0).ADSImplement#isExcludedByPlayer", false)
local legacyPlow = makePlow({
    uniqueId = "plow_legacy",
    xmlFile = legacyXml
})
equal(next(legacyPlow:getActiveBreakdowns()), nil, "legacy save without #breakdowns initializes empty activeBreakdowns")

-- Stream join & update sync for implement activeBreakdowns + debugEffects
local bdJoinStream = makeStream()
local bdClient = makePlow({ uniqueId = "plow_bd_client", isServer = false, isClient = true })
plow:onWriteStream(bdJoinStream, {})
bdClient:onReadStream(bdJoinStream, {})
equal(bdJoinStream.index, #bdJoinStream, "breakdown join stream consumed cleanly")
equal(bdClient:hasBreakdown("PLOW_SHARES_FAILURE"), true, "client receives PLOW_SHARES_FAILURE on join stream")

ADS_VehiclePerformance.clearDebugEffects(plow)
cmd:implSetBreakdownProgress("2", "0.50")
local bdUpdateStream = makeStream()
plow:onWriteUpdateStream(bdUpdateStream, s2cConn, effectsMask)
bdClient:onReadUpdateStream(bdUpdateStream, 0, c2sConn)
equal(bdUpdateStream.index, #bdUpdateStream, "breakdown update stream consumed cleanly")
near(bdClient:getActiveBreakdowns().PLOW_SHARES_FAILURE.breakdownProgress, 0.50,
    "client update stream receives new breakdownProgress=0.50")

-- Removing via console resets stress and clears effects
cmd:implRemoveBreakdown("2", "PLOW_SHARES_FAILURE")
equal(plow:hasBreakdown("PLOW_SHARES_FAILURE"), false, "ads_implRemoveBreakdown clears PLOW_SHARES_FAILURE")
equal(plow.spec_AdvancedDamageSystemImplement.components.plowShares.stress, 0.0,
    "ads_implRemoveBreakdown resets component stress")
cmd:implSetComponentResource("2", "plowShares", "1.00")

-- Stress-triggered automatic failure via ADS_Components.update
local plowSharesState = ADS_Components.getComponentState(plow, "plowShares")
plowSharesState.resource = 0.50
plowSharesState.stress = 0.60
plow.spec_AdvancedDamageSystemImplement.operatingState.operatingMode = ADS_ImplementState.OPERATING_MODES.WORK_CONTACT
plow.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = true
ADS_Components.update(plow, 1000)
equal(plow:hasBreakdown("PLOW_SHARES_FAILURE"), true,
    "ADS_Components.update stress-triggers PLOW_SHARES_FAILURE when stress >= effectiveResource")
cmd:implRemoveBreakdown("2")
equal(next(plow:getActiveBreakdowns()), nil, "ads_implRemoveBreakdown without ID clears all breakdowns")
cmd:implSetComponentResource("2", "plowShares", "1.00")

-- ==========================================================
-- 9. REMAINING SOIL-WORKING TOOLS (SUBSOILER, CULTIVATOR, DISC HARROW, ROLLER)
-- ==========================================================

for _, compId in ipairs({
    "plowShares", "subsoilerShanks", "cultivatorTines",
    "harrowDiscs", "rollerDrums", "implementToolBearings"
}) do
    local compDef = ADS_Components.getComponentDefinition(compId)
    check(compDef ~= nil and #compDef.wearEffects > 0 and #compDef.failureModes == 1,
        compId .. " defines wearEffects and single primary failure")
    for _, fx in ipairs(compDef.wearEffects) do
        check(ADS_VehiclePerformance.EffectRegistry[fx.id] ~= nil, compId .. " wearEffect registered: " .. tostring(fx.id))
        check((tonumber(fx.startProgress) or 0) >= 0.60, compId .. " wearEffect obeys <=40% remaining rule")
    end
end

storeItemsByXml["xml/subsoiler.xml"] = { categoryName = "SUBSOILERS" }
storeItemsByXml["xml/cultivator.xml"] = { categoryName = "CULTIVATORS" }
storeItemsByXml["xml/disc_harrow.xml"] = { categoryName = "DISCHARROWS" }
storeItemsByXml["xml/roller.xml"] = { categoryName = "ROLLERS" }

local function checkWorkerAtFullFailure(tool, failureId)
    local originalCarrier, stops = tool.attacherVehicle, 0
    tool.attacherVehicle = {
        getIsAIActive = function() return stops == 0 end,
        stopCurrentAIJob = function() stops = stops + 1 end
    }
    tool:setBreakdownProgress(failureId, 0.99999)
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(tool)
    equal(stops, 0, failureId .. " allows partial work up to the last stage")
    tool:setBreakdownProgress(failureId, 1)
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(tool)
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(tool)
    equal(stops, 1, failureId .. " stops the job once at full failure")
    tool.attacherVehicle = originalCarrier
end

for _, ts in ipairs({
    {
        id = "subsoilerShanks",
        finding = "ads_inspection_finding_subsoiler_shanks_bent",
        failureId = "SUBSOILER_SHANKS_FAILURE",
        offset = 1,
        applicability = ADS_Components.APPLICABILITY.IMPLEMENT_SUBSOILER,
        configFileName = "xml/subsoiler.xml",
        spec_cultivator = { isSubsoiler = true },
        wearDraft40 = 0.08, wearDraft20 = 0.1975, wearDraft0 = 0.55, wearSpeed20 = -0.05, wearSpeed0 = -0.30,
        failDraft0 = 0.20, failSide0 = 0.20, stripProgress = 0.15, stripVal = 0.25, stripPos = 0.35,
        combProgress = 0.60, combVal = 0.60
    },
    {
        id = "cultivatorTines",
        finding = "ads_inspection_finding_cultivator_tools_misaligned",
        variantXml = "data/vehicles/amazone/cenio4000/cenio4000.xml",
        variantFinding = "ads_inspection_finding_cultivator_tines_bent",
        failureId = "CULTIVATOR_TINES_FAILURE",
        offset = 2,
        applicability = ADS_Components.APPLICABILITY.IMPLEMENT_CULTIVATOR,
        configFileName = "xml/cultivator.xml",
        spec_cultivator = { isSubsoiler = false },
        wearDraft40 = 0.05, wearDraft20 = 0.125, wearDraft0 = 0.35, wearSpeed20 = -0.05, wearSpeed0 = -0.25,
        failDraft0 = 0.12, failSide0 = 0.15, stripProgress = 0.25, stripVal = 0.20, stripPos = 0.60,
        combProgress = 0.65, combVal = 0.55
    },
    {
        id = "harrowDiscs",
        finding = "ads_inspection_finding_harrow_discs_damaged",
        failureId = "HARROW_DISCS_FAILURE",
        offset = 3,
        applicability = ADS_Components.APPLICABILITY.IMPLEMENT_DISC_HARROW,
        configFileName = "xml/disc_harrow.xml",
        spec_cultivator = { isSubsoiler = false },
        wearDraft40 = 0.04, wearDraft20 = 0.105, wearDraft0 = 0.30, wearSpeed20 = -0.05, wearSpeed0 = -0.25,
        failDraft0 = 0.10, failSide0 = -0.20, stripProgress = 0.25, stripVal = 0.22, stripPos = 0.25,
        combProgress = 0.65, combVal = 0.58
    },
    {
        id = "rollerDrums",
        finding = "ads_inspection_finding_roller_surface_damaged",
        variantXml = "data/vehicles/vaderstad/rexius1230/rexius1230.xml",
        variantFinding = "ads_inspection_finding_roller_rings_damaged",
        failureId = "ROLLER_DRUMS_FAILURE",
        offset = 4,
        applicability = ADS_Components.APPLICABILITY.IMPLEMENT_ROLLER,
        configFileName = "xml/roller.xml",
        spec_roller = {},
        wearDraft40 = 0.03, wearDraft20 = 0.0725, wearDraft0 = 0.20, wearSpeed20 = -0.04, wearSpeed0 = -0.20,
        failDraft0 = 0.10, failSide0 = nil, stripProgress = 0.25, stripVal = 0.25, stripPos = 0.50,
        combProgress = 0.65, combVal = 0.60
    },
    {
        id = "implementToolBearings",
        failureId = "IMPLEMENT_TOOL_BEARINGS_FAILURE",
        offset = 5,
        applicability = ADS_Components.APPLICABILITY.IMPLEMENT_ROTATING_SOIL_BEARINGS,
        configFileName = "xml/disc_harrow.xml",
        spec_cultivator = { isSubsoiler = false },
        isolatePrimaryWearComp = "harrowDiscs",
        wearDraft40 = 0.05, wearDraft20 = 0.125, wearDraft0 = 0.35, wearSpeed20 = -0.05, wearSpeed0 = -0.25,
        failDraft0 = 0.15, failSide0 = nil, stripProgress = 0.25, stripVal = 0.25, stripPos = 0.70,
        combProgress = 0.65, combVal = 0.60
    }
}) do
    local fDef = ADS_VehiclePerformance.getConditionDefinition(ts.failureId)
    check(fDef ~= nil, ts.failureId .. " registered")
    equal(fDef.registryId, plowDef.registryId + ts.offset, ts.failureId .. " registryId appended in order")
    equal(fDef.componentId, ts.id, ts.failureId .. " owned by " .. ts.id)
    equal(fDef.applicability, ts.applicability, ts.failureId .. " applicability matches")
    equal(ADS_VehiclePerformance.isFailureRandomlyTriggerable(ts.failureId), true,
        ts.failureId .. " is stress-triggerable")

    -- Cross-type failure rejected on plow
    equal(plow:addBreakdown(ts.failureId, { breakdownProgress = 0.5 }), false,
        ts.failureId .. " rejected on plow")

    local tool = makePlow({
        uniqueId = "tool_" .. ts.id,
        name = "Test " .. ts.id,
        configFileName = ts.configFileName,
        spec_plow = false,
        spec_cultivator = ts.spec_cultivator,
        spec_roller = ts.spec_roller
    })
    local compState = ADS_Components.getComponentState(tool, ts.id)
    check(compState ~= nil, ts.id .. " component initialized on " .. ts.configFileName)
    if ts.isolatePrimaryWearComp ~= nil then
        local sibling = ADS_Components.getComponentState(tool, ts.isolatePrimaryWearComp)
        check(sibling ~= nil, ts.isolatePrimaryWearComp .. " also present alongside " .. ts.id)
        sibling.resource = 1.00
    end

    -- Verify roller also installs implementToolBearings and accepts IMPLEMENT_TOOL_BEARINGS_FAILURE,
    -- while non-rotating tools reject it.
    if ts.id == "cultivatorTines" then
        equal(tool:addBreakdown("IMPLEMENT_TOOL_BEARINGS_FAILURE", { breakdownProgress = 0.2 }), false,
            "IMPLEMENT_TOOL_BEARINGS_FAILURE rejected on non-rotating cultivator")
    elseif ts.id == "rollerDrums" then
        check(ADS_Components.hasComponent(tool, "implementToolBearings"),
            "roller also installs implementToolBearings")
    end

    -- Rule: all wear effects inactive above 40% remaining resource
    compState.resource = 0.45
    ADS_VehiclePerformance.invalidateResolvedEffects(tool)
    equal(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
        ts.id .. " wear draft inactive at 0.45")
    equal(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        ts.id .. " wear speed inactive at 0.45")

    compState.resource = 0.40
    ADS_VehiclePerformance.invalidateResolvedEffects(tool)
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, ts.wearDraft40,
        ts.id .. " wear draft starts at 0.40")
    equal(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        ts.id .. " wear speed still inactive at 0.40")

    compState.resource = 0.20
    ADS_VehiclePerformance.invalidateResolvedEffects(tool)
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, ts.wearDraft20,
        ts.id .. " wear draft at 0.20")
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, ts.wearSpeed20,
        ts.id .. " wear speed starts at 0.20")

    compState.resource = 0.00
    ADS_VehiclePerformance.invalidateResolvedEffects(tool)
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, ts.wearDraft0,
        ts.id .. " wear draft max at 0.00")
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, ts.wearSpeed0,
        ts.id .. " wear speed max at 0.00")

    -- Failure lifecycle on clean 1.00 resource
    compState.resource = 1.00
    ADS_VehiclePerformance.invalidateResolvedEffects(tool)
    check(tool:addBreakdown(ts.failureId, { breakdownProgress = 0.00 }), ts.failureId .. " attaches to target tool")
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, ts.failDraft0,
        ts.failureId .. " stage 1 draft")
    if ts.failSide0 ~= nil then
        near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_SIDE_PULL").value, ts.failSide0,
            ts.failureId .. " stage 1 side pull")
    else
        equal(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_SIDE_PULL"), nil,
            ts.failureId .. " has no side pull")
    end

    tool:setBreakdownProgress(ts.failureId, ts.stripProgress - 0.01, true)
    equal(#ADS_ServicePoints.getVisualFindings(tool), 0, ts.failureId .. " is not visible below the existing threshold")
    tool:setBreakdownProgress(ts.failureId, ts.stripProgress, true)
    local findings = ADS_ServicePoints.getVisualFindings(tool)
    equal(#findings, ts.finding ~= nil and 1 or 0, ts.failureId .. " publishes only an exterior observation")
    if ts.finding ~= nil then equal(findings[1].textKey, ts.finding, ts.failureId .. " uses symptom-specific wording") end
    if ts.variantXml ~= nil then
        local variant = makePlow({uniqueId = "variant_" .. ts.id, configFileName = ts.variantXml,
            spec_plow = false, spec_cultivator = ts.spec_cultivator, spec_roller = ts.spec_roller})
        check(variant:addBreakdown(ts.failureId, {breakdownProgress = ts.stripProgress}), "variant fault applies")
        local observations = ADS_ServicePoints.getVisualFindings(variant)
        equal(#observations, 1, "variant still gives just one finding per component")
        equal(observations[1].textKey, ts.variantFinding, "confirmed construction selects specific wording")
    end
    local stripFx = ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_AREA_SKIP")
    check(stripFx ~= nil, ts.failureId .. " strip skip activates")
    near(stripFx.value, ts.stripVal, ts.failureId .. " strip skip min value")
    equal(stripFx.metadata.mode, 0, ts.failureId .. " strip skip mode=0")
    near(stripFx.metadata.pos, ts.stripPos, ts.failureId .. " strip skip pos")

    tool:setBreakdownProgress(ts.failureId, ts.combProgress, true)
    local combFx = ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_AREA_SKIP")
    near(combFx.value, ts.combVal, ts.failureId .. " combined skip min value")
    equal(combFx.metadata.mode, 2, ts.failureId .. " combined skip mode=2")

    checkWorkerAtFullFailure(tool, ts.failureId)
    near(ADS_VehiclePerformance.resolveEffect(tool, "IMPLEMENT_WORK_AREA_SKIP").value, 1.0,
        ts.failureId .. " terminal full skip=1.0")
    tool:removeBreakdown(ts.failureId)
    equal(#ADS_ServicePoints.getVisualFindings(tool), 0, "repair clears the visible symptom")
end

do
    local rootNode = createTransformGroup("testCultivatorFrame")
    local packerNode = createTransformGroup("rearPacker")
    local originalGetName = getName
    getName = function(node)
        if node == packerNode then return "rearPacker" end
        return originalGetName ~= nil and originalGetName(node) or ""
    end
    local cultivator = makePlow({
        uniqueId = "tool_cultivator_packer",
        rootNode = rootNode,
        configFileName = "xml/cultivator.xml",
        spec_plow = false,
        spec_cultivator = {useDeepMode = true},
        spec_speedRotatingParts = {speedRotatingParts = {{repr = packerNode}}}
    })
    getName = originalGetName
    check(ADS_Components.hasComponent(cultivator, "implementToolBearings"), "mounted packer initializes bearing wear state")
    check(cultivator:addBreakdown("IMPLEMENT_TOOL_BEARINGS_FAILURE", {breakdownProgress = 0.5}),
        "mounted packer accepts its bearing failure")
    local effect = ADS_VehiclePerformance.resolveEffect(cultivator, "IMPLEMENT_DRAFT_FORCE_MODIFIER")
    check(effect ~= nil and effect.value > 0, "packer bearing failure increases the cultivator's draft")
end

-- ==========================================================
-- 9a. FRAME DEFORMATION, CRACK AND FIELD INSPECTION
-- ==========================================================

do
    local frameTool = makePlow({uniqueId = "frame_effect_plow", baseSpeedLimit = 12})
    local frame = ADS_Components.getComponentState(frameTool, "implementFrame")
    local registry = ADS_VehiclePerformance
    local config = ADS_Config.COMPONENTS.IMPLEMENT_FRAME
    local function getDeformation(resource)
        frame.resource = resource
        registry.invalidateResolvedEffects(frameTool)
        local effect = registry.resolveEffect(frameTool, "IMPLEMENT_WORK_AREA_SKIP")
        return effect ~= nil and effect.value or 0
    end
    equal(getDeformation(0.201), 0, "frame deformation inactive above 20 percent remaining")
    near(getDeformation(0.20), 0, "deformation starts from zero at 20 percent resource")
    equal(#ADS_ServicePoints.getVisualFindings(frameTool), 0, "zero strip width is not a visible deformation")
    near(getDeformation(0.10), config.DEFORMATION_MAX_STRIP * 0.5, "advanced deformation widens the edge strip")
    equal(ADS_ServicePoints.getVisualFindings(frameTool)[1].textKey, "ads_inspection_finding_implement_frame_deformed",
        "a stationary frame can show deformation even without a breakdown")
    check(registry.setDebugEffect(frameTool, "IMPLEMENT_WORK_AREA_SKIP", {value = 0.6}), "debug skip can mask frame effect")
    equal(ADS_ServicePoints.getVisualFindings(frameTool)[1].textKey, "ads_inspection_finding_implement_frame_deformed",
        "a stronger skip does not hide the deformation")
    registry.removeDebugEffect(frameTool, "IMPLEMENT_WORK_AREA_SKIP")
    local worked, total = plowAreaWrapper(frameTool, workArea, 16)
    check(worked > 0 and total > 0, "deformation leaves a partial working swath")
    local deformation = frameTool.spec_AdvancedDamageSystemImplement.effectRuntime.IMPLEMENT_WORK_AREA_SKIP
    equal(deformation.mode, 0, "frame deformation leaves a continuous strip")
    equal(deformation.pos, 1, "deformation is at a fixed edge")
    frame.resource = 1.0
    registry.invalidateResolvedEffects(frameTool)
    equal(#ADS_ServicePoints.getVisualFindings(frameTool), 0, "an intact frame has no crack observation")
    local crack = "IMPLEMENT_FRAME_FAILURE"
    check(frameTool:addBreakdown(crack, {breakdownProgress = 0}), "frames support the crack failure")
    local findings = ADS_ServicePoints.getVisualFindings(frameTool)
    equal(#findings, 1, "a new frame crack has a visible inspection finding")
    equal(findings[1].componentId, "implementFrame", "frame crack finding belongs to the frame")
    equal(findings[1].textKey, "ads_inspection_finding_implement_frame_crack", "frame uses its localized crack observation")
    getDeformation(0.10)
    findings = ADS_ServicePoints.getVisualFindings(frameTool)
    equal(#findings, 1, "a bent and cracked frame has only one point to check")
    equal(findings[1].textKey, "ads_inspection_finding_implement_frame_cracked_and_deformed",
        "a cracked frame can report deformation as well")
    getDeformation(1.0)
    near(frameTool:getSpeedLimit(true), 12, "crack starts at the native working speed")
    for _, progress in ipairs({0.25, 0.515, 1.0}) do
        frameTool:setBreakdownProgress(crack, progress)
        near(frameTool:getSpeedLimit(true), 12 * (1 - config.CRACK_MAX_SPEED_REDUCTION * progress^2),
            "frame crack progressively reduces working speed on a continuous quadratic curve")
    end

    local frameSpec = frameTool.spec_AdvancedDamageSystemImplement
    frameSpec.operatingState.hasWorkContact = true
    frameSpec.operatingState.componentWearMode = AdvancedDamageSystemImplement.WEAR_MODES.ACTIVE
    frameTool:setBreakdownProgress(crack, 0)
    local savedGetFactor = ADS_Factors.get
    ADS_Factors.get = function(_, factorId) return factorId == "implementTurnInSoil" and 1 or 0 end
    ADS_Components.update(frameTool, 1000)
    ADS_Factors.get = savedGetFactor
    local wear = frameSpec.componentDebug.implementFrame
    local baseProgressRate = ADS_Config.COMPONENTS.BREAKDOWN_PROGRESSION_DIVISOR
        / wear.vehicleLifespan / wear.reliabilityDivider * wear.breakdownConditionRateMultiplier
    near(wear.factorWearRate, 0.90, "turning in soil uses the reduced frame wear factor")
    near(wear.breakdownProgressRatePerHour,
        baseProgressRate * (1 + 4.0 * wear.factorStressGlobalMultiplier),
        "the same turn still accelerates an existing crack at its original rate")

    local carrier = {getMotor = function() return {getMaximumForwardSpeed = function() return 50 / 3.6 end} end}
    frameTool.getRootVehicle = function() return carrier end
    frameTool.baseDoCheckSpeedLimit, frameTool.baseSpeedLimit = false, math.huge
    frameTool:setBreakdownProgress(crack, 0.5)
    local limit, active = frameTool:getSpeedLimit(true)
    equal(limit, math.huge, "a cracked frame does not cap its carrier's transport speed")
    equal(active, false, "no transport limit reaches the carrier")

    -- Fast transport tears the crack open, slow transport hardly touches it.
    frameSpec.operatingState.hasWorkContact = false
    frameSpec.operatingState.componentWearMode = AdvancedDamageSystemImplement.WEAR_MODES.IDLE
    frameSpec.operatingState.operatingMode = "TRANSPORT"
    local savedHitch = frameSpec.hitchContext
    frameSpec.hitchContext = {isAttached = true, rootVehicle = carrier}
    local function transportRate(speedKmh)
        frameSpec.operatingState.speedKmh = speedKmh
        ADS_Factors.updateImplement(frameTool, 100, false)
        local intensity = ADS_Factors.get(frameTool, "implementTransportSpeed", "implementChassis")
        ADS_Factors.get = function(_, factorId) return factorId == "implementTransportSpeed" and intensity or 0 end
        frameTool:setBreakdownProgress(crack, 0.5)
        ADS_Components.update(frameTool, 1000)
        ADS_Factors.get = savedGetFactor
        return frameSpec.componentDebug.implementFrame.breakdownProgressRatePerHour / baseProgressRate
    end
    near(transportRate(15), 0.18, "careful transport keeps the idle crack rate")
    near(transportRate(50), 0.18 + config.CRACK_TRANSPORT_FACTORS.implementTransportSpeed,
        "full speed tears the crack open", 0.001)
    check(transportRate(30) < transportRate(40), "the crack grows faster with speed")
    frameSpec.hitchContext = savedHitch

    ADS_VehiclePerformance.clearDebugEffects(frameTool)
    frameTool.baseDoCheckSpeedLimit, frameTool.baseSpeedLimit = false, math.huge
    frameTool:setBreakdownProgress(crack, 0.5)
    frameTool:getSpeedLimit(true)
    getDeformation(0.10)
    local saved = makeXml()
    frameTool:saveToXMLFile(saved, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    local restored = makePlow({uniqueId = "frame_effect_reloaded", xmlFile = saved})
    check(restored:hasBreakdown(crack), "save and reload preserve the frame crack")
    local remote = makePlow({uniqueId = "frame_effect_client", isServer = false, isClient = true})
    local stream = makeStream()
    restored:onWriteStream(stream, {})
    remote:onReadStream(stream, {})
    equal(stream.index, #stream, "frame crack leaves the join stream aligned")
    check(remote:hasBreakdown(crack), "joined client receives the frame crack")
    equal(ADS_ServicePoints.getVisualFindings(remote)[1].textKey, "ads_inspection_finding_implement_frame_cracked_and_deformed",
        "joined client derives the same frame observation from existing synced state")
    near(remote:getSpeedLimit(true), 12 * (1 - config.CRACK_MAX_SPEED_REDUCTION * 0.5^2),
        "joined client resolves the speed limit from the synced crack")
    frameTool.getRootVehicle = function() return frameTool end
    equal(frameTool:getSpeedLimit(true), math.huge, "detached frame cannot impose a carrier speed")
    frameTool:removeBreakdown(crack)
    equal(ADS_ServicePoints.getVisualFindings(frameTool)[1].textKey, "ads_inspection_finding_implement_frame_deformed",
        "removing the crack does not hide remaining deformation")
    getDeformation(1.0)
    equal(#ADS_ServicePoints.getVisualFindings(frameTool), 0, "restoring the frame clears its remaining visual finding")
end

-- ==========================================================
-- 10. IMPLEMENT HYDRAULIC EFFECTS, CYLINDERS & HOSES
-- ==========================================================

dofile("scripts/core/ADS_ExhaustPuffs.lua")
equal(ADS_VehiclePerformance.validateRegistries(), true,
    "ADS_VehiclePerformance.validateRegistries passes with implement hydraulic effects and failures")

local sidePullRule = ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_SIDE_PULL
local hydSpeedRule = ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER
local hydLeakRule = ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_HYDRAULIC_LEAK_RATE
check(hydSpeedRule ~= nil and hydLeakRule ~= nil, "implement hydraulic base effects registered")
equal(hydSpeedRule.registryId, sidePullRule.registryId + 1,
    "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER registryId appended after IMPLEMENT_SIDE_PULL")
equal(hydLeakRule.registryId, sidePullRule.registryId + 2,
    "IMPLEMENT_HYDRAULIC_LEAK_RATE registryId appended after IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
equal(hydSpeedRule.aggregation, "sum", "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER uses sum aggregation")
equal(hydLeakRule.aggregation, "sum", "IMPLEMENT_HYDRAULIC_LEAK_RATE uses sum aggregation")

local bearingsFailDef = ADS_VehiclePerformance.getConditionDefinition("IMPLEMENT_TOOL_BEARINGS_FAILURE")
local implCylFailDef = ADS_VehiclePerformance.getConditionDefinition("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
local implHoseFailDef = ADS_VehiclePerformance.getConditionDefinition("IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
check(implCylFailDef ~= nil and implHoseFailDef ~= nil, "implement hydraulic failures registered")
equal(implCylFailDef.registryId, bearingsFailDef.registryId + 1,
    "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE registryId appended after IMPLEMENT_TOOL_BEARINGS_FAILURE")
equal(implHoseFailDef.registryId, bearingsFailDef.registryId + 2,
    "IMPLEMENT_HYDRAULIC_HOSES_FAILURE registryId appended after IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
equal(implCylFailDef.componentId, "implementHydraulicCylinders",
    "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE owned by implementHydraulicCylinders")
equal(implHoseFailDef.componentId, "implementHydraulicHoses",
    "IMPLEMENT_HYDRAULIC_HOSES_FAILURE owned by implementHydraulicHoses")

for _, compId in ipairs({ "implementHydraulicCylinders", "implementHydraulicHoses" }) do
    local compDef = ADS_Components.getComponentDefinition(compId)
    check(compDef ~= nil and #compDef.wearEffects > 0 and #compDef.failureModes == 1,
        compId .. " defines wearEffects and single failure mode")
    for _, fx in ipairs(compDef.wearEffects) do
        equal(fx.id, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", compId .. " wearEffect uses hydraulic speed modifier")
        check((tonumber(fx.startProgress) or 0) >= 0.60, compId .. " hydraulic wearEffect obeys <=40% remaining rule")
    end
end

-- Helper to construct a folding/hydraulic plow with cylindered + foldable + hydraulic animations.
local function makeHydraulicPlow(uniqueId, name)
    local hydPlow = makePlow({
        uniqueId = uniqueId or "hyd_plow_1",
        name = name or "Hyd Plow",
        configFileName = "xml/mounted_plow.xml"
    })
    hydPlow.spec_foldable = {
        foldingParts = { { speedScale = 2.0 }, { speedScale = 1.0 } }
    }
    hydPlow.spec_cylindered = {
        movingTools = {
            { rotSpeed = 1.5, transSpeed = 0.8, rotAcceleration = 3.0, lastRotSpeed = 1.5 }
        }
    }
    hydPlow.spec_plow = {
        rotationPart = { turnAnimation = "turnPlow" },
        ai = { centerPosition = 0.5 }
    }
    hydPlow.animSpeeds = {}
    hydPlow.animTimes = { turnPlow = 0.2 }
    hydPlow.setAnimationSpeed = function(self, animName, speed)
        self.animSpeeds[animName] = speed
    end
    hydPlow.getAnimationTime = function(self, animName)
        return self.animTimes[animName] or 0
    end
    hydPlow.hydraulicAnims = { tipBed = "tipping", foldMarker = "auxiliary", foldPlow = "fold", turnPlow = "plowRotation" }
    local plowSpecs = ADS_Components.getComponentStates and ADS_Components.getComponentState(hydPlow, "plowShares")
    if plowSpecs ~= nil then plowSpecs.resource = 1.00 end
    return hydPlow
end

-- Configure root tractor with hydraulic mock & cylindered tools
ADS_Hydraulic = ADS_Hydraulic or {
    FUNCTIONS = { TIPPING = "tipping", AUXILIARY = "auxiliary", FOLD = "fold", TURNOVER = "plowRotation" },
    hasSeparateCircuit = function(v) return v.separate == true end,
    getWorkPressureRatio = function(v) return v.pressure or 0 end,
    getFlowRatio = function(v) return v.flowRatio or 1 end,
    getAnimationFunction = function(obj, animName)
        return (obj.hydraulicAnims or {})[animName]
    end
}
AdvancedDamageSystem.sanitizeNumber = AdvancedDamageSystem.sanitizeNumber or function(value, fallback, minValue, maxValue)
    local result = tonumber(value)
    if result == nil or result ~= result then result = tonumber(fallback) or 0 end
    if minValue ~= nil then result = math.max(result, minValue) end
    if maxValue ~= nil then result = math.min(result, maxValue) end
    return result
end
AdvancedDamageSystem.getVehicleCapability = AdvancedDamageSystem.getVehicleCapability or function() return false end
AdvancedDamageSystem.getIsElectricVehicle = AdvancedDamageSystem.getIsElectricVehicle or function() return false end
AdvancedDamageSystem.hasCVTTransmission = AdvancedDamageSystem.hasCVTTransmission or function() return false end

local hydPlow = makeHydraulicPlow("hyd_plow_main", "Hydraulic Plow 8")
local cylState = ADS_Components.getComponentState(hydPlow, "implementHydraulicCylinders")
local hoseState = ADS_Components.getComponentState(hydPlow, "implementHydraulicHoses")
check(cylState ~= nil and hoseState ~= nil, "mounted plow initializes implementHydraulicCylinders and implementHydraulicHoses")

-- Cross-type check: plow without hydraulic lines rejects hydraulic component failures
local rigidRoller = makePlow({
    uniqueId = "rigid_roller_1",
    name = "Rigid Roller",
    configFileName = "xml/roller.xml",
    spec_plow = false,
    spec_roller = {}
})
equal(rigidRoller:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", { breakdownProgress = 0.2 }), false,
    "rigid roller without hydraulics rejects IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
equal(rigidRoller:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 0.2 }), false,
    "rigid roller without hydraulics rejects IMPLEMENT_HYDRAULIC_HOSES_FAILURE")

-- 10a) Cylinder wear thresholds (0.40 -> 0, 0.20 -> -0.0875, 0.00 -> -0.35)
cylState.resource = 0.45
hoseState.resource = 1.00
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
equal(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER"), nil,
    "cylinder wear inactive above 40% resource")

cylState.resource = 0.40
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, 0.0,
    "cylinder wear starts at 0.40 with value 0")

cylState.resource = 0.20
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.0875,
    "cylinder wear quadratic midpoint at 0.20 remaining")

cylState.resource = 0.00
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.35,
    "cylinder wear max speed penalty -0.35 at 0.00 remaining")

-- 10b) Hose wear thresholds (0.40 -> 0, 0.20 -> -0.0375, 0.00 -> -0.15)
cylState.resource = 1.00
hoseState.resource = 0.45
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
equal(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER"), nil,
    "hose wear inactive above 40% resource")

hoseState.resource = 0.00
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.15,
    "hose wear max speed penalty -0.15 at 0.00 remaining")

-- 10c) Within-implement stacking (both worn -> -0.35 + -0.15 = -0.50)
cylState.resource = 0.00
hoseState.resource = 0.00
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.50,
    "cylinders + hoses wear sum cleanly to -0.50")

-- 10d) IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE lifecycle
cylState.resource = 1.00
hoseState.resource = 1.00
ADS_VehiclePerformance.invalidateResolvedEffects(hydPlow)

check(hydPlow:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", { breakdownProgress = 0.00 }),
    "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE attaches at 0.00")
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.25,
    "cylinders failure speed at 0.00")
equal(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), nil,
    "cylinders failure leak inactive at 0.00")
equal(#ADS_ServicePoints.getVisualFindings(hydPlow), 0, "a slow cylinder with no external leak gives no visual finding")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", 0.20, true)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value, 4.0,
    "cylinders failure leak begins at 0.20 with 4.0")
equal(ADS_ServicePoints.getVisualFindings(hydPlow)[1].textKey, "ads_inspection_finding_implement_cylinder_leak",
    "the exterior cylinder finding begins with actual oil loss")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", 0.99, true)
local cyl99Speed = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value
local cyl99Leak = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value
check(cyl99Speed < -0.78 and cyl99Speed >= -0.80, "cylinders failure speed approaches -0.80 at 0.99")
check(cyl99Leak > 24.4 and cyl99Leak <= 25.0, "cylinders failure leak approaches 25.0 at 0.99")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", 1.00, true)
local cylTerminalSpeed = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
near(cylTerminalSpeed.value, -1.00, "cylinders failure terminal speed=-1.00 at 1.00")
equal(cylTerminalSpeed.metadata.disableAi, true, "cylinders failure terminal sets disableAi=true")
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value, 25.0,
    "cylinders failure leak=25.0 at 1.00")
hydPlow:removeBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")

-- 10e) IMPLEMENT_HYDRAULIC_HOSES_FAILURE lifecycle + Variant B burst at 1.00
check(hydPlow:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 0.00 }),
    "IMPLEMENT_HYDRAULIC_HOSES_FAILURE attaches at 0.00")
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value, 3.0,
    "hoses failure leak starts at 0.00 with 3.0")
equal(ADS_ServicePoints.getVisualFindings(hydPlow)[1].textKey, "ads_inspection_finding_hydraulic_hoses_weeping",
    "early hose finding preserves the original oily fitting clue")
equal(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER"), nil,
    "hoses failure speed inactive below 0.25")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", 0.25, true)
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.10,
    "hoses failure speed starts at 0.25 with -0.10")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", 0.99, true)
equal(ADS_ServicePoints.getVisualFindings(hydPlow)[1].textKey, "ads_inspection_finding_hydraulic_hoses_damaged",
    "later hose finding replaces seepage with visible hose damage")
local hose99Leak = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value
local hose99Speed = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value
check(hose99Leak > 29.0 and hose99Leak <= 30.0, "hoses failure leak approaches 30.0 at 0.99")
near(hose99Speed, -0.5275, "hoses failure speed at 0.99 (0.95 quantized bucket)")

hydPlow:setBreakdownProgress("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", 1.00, true)
local hoseBurstLeak = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
local hoseBurstSpeed = ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
near(hoseBurstLeak.rawValue, 50.0, "Variant B burst raw leak sums cleanly to 50.0 (30 + 20)")
near(hoseBurstLeak.value, 50.0, "Variant B burst leak=50.0 at 1.00")
near(hoseBurstSpeed.value, -1.00, "Variant B burst speed=-1.00 at 1.00")
equal(hoseBurstSpeed.metadata.disableAi, true, "hoses burst sets disableAi=true")
equal(hoseBurstSpeed.metadata.message, "ads_breakdowns_hydraulic_hose_burst_message",
    "hoses burst uses burst notification message")

-- Both failures simultaneously still clamp safely to bounds [-1, 0] and [0, 50]
hydPlow:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", { breakdownProgress = 0.50 })
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -1.00,
    "combined failures speed clamps at -1.00")
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE").value, 50.0,
    "combined failures leak clamps at 50.0")
hydPlow:removeBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
hydPlow:removeBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE")

-- 10f) Multiplicative combination across Foldable, Plow, Cylindered & AnimatedVehicle
local hydTractor = {
    isServer = true,
    spec_AdvancedDamageSystem = { debugEffects = {}, activeBreakdowns = {}, components = {} },
    spec_attacherJoints = { attachedImplements = { { object = hydPlow } } },
    spec_cylindered = {
        movingTools = { { rotSpeed = 2.0, transSpeed = 1.0, rotAcceleration = 4.0, lastRotSpeed = 2.0 } }
    },
    getFullName = function() return "Hyd Tractor" end,
    getRootVehicle = function(self) return self end,
    getAttachedImplements = function(self) return self.spec_attacherJoints.attachedImplements end,
    getIsMotorStarted = function() return true end,
    getNextDirtyFlag = function() return 1 end,
    raiseDirtyFlags = noop
}
hydPlow.attacherVehicle = hydTractor

-- Tractor at 0.50 (HYDRAULIC_SPEED_MODIFIER = -0.50), implement at -0.40 -> 0.50 * 0.60 = 0.30
ADS_VehiclePerformance.setDebugEffect(hydTractor, "HYDRAULIC_SPEED_MODIFIER", { value = -0.50 })
ADS_VehiclePerformance.setDebugEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", { value = -0.40 })

local observedFoldSpeed = nil
ADS_VehiclePerformance.applyHydraulicDamageToFoldable(hydPlow, function(self)
    observedFoldSpeed = self.spec_foldable.foldingParts[1].speedScale
    return true
end, 1, false, false)
near(observedFoldSpeed, 2.0, "AnimatedVehicle Foldable keeps speedScale unbaked (scaled live per frame)")

-- Skeletal i3d folding tracks (animCharSet ~= 0) scale at start and track live updates in onUpdate
local trackSpeedCalls = {}
local originalSetAnimTrackSpeedScale = setAnimTrackSpeedScale
setAnimTrackSpeedScale = function(charSet, track, speed)
    trackSpeedCalls[#trackSpeedCalls + 1] = { charSet = charSet, track = track, speed = speed }
end
hydPlow.spec_foldable.foldingParts[1].animCharSet = 42
hydPlow.spec_foldable.foldMoveDirection = 1
ADS_VehiclePerformance.applyHydraulicDamageToFoldable(hydPlow, function(self)
    observedFoldSpeed = self.spec_foldable.foldingParts[1].speedScale
    return true
end, 1, false, false)
near(observedFoldSpeed, 2.0 * 0.30, "Skeletal Foldable scales multiplicatively: 2.0 * (0.5 * 0.6) = 0.60")
near(hydPlow.spec_foldable.foldingParts[1].speedScale, 2.0, "Skeletal Foldable restores original speedScale")
ADS_VehiclePerformance.applyHydraulicDamageToFoldableUpdate(hydPlow, noop, 16)
near(trackSpeedCalls[#trackSpeedCalls].speed, 2.0 * 0.30, "Foldable.onUpdate tracks live speed on animCharSet")
hydPlow.spec_foldable.foldingParts[1].animCharSet = 0
hydPlow.spec_foldable.foldMoveDirection = 0
setAnimTrackSpeedScale = originalSetAnimTrackSpeedScale

near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "foldPlow"), 0.30,
    "Foldable AnimatedVehicle scales multiplicatively to 0.30")
near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "turnPlow"), 0.30,
    "Plow turnover scales multiplicatively to 0.30")

-- Live per-frame dt scaling tracks mid-animation flow changes and pose restores
hydTractor.flowRatio = 0.40
ADS_VehiclePerformance.clearDebugEffects(hydTractor)
ADS_VehiclePerformance.clearDebugEffects(hydPlow)
local seenAnimDt = nil
local function captureAnimTime(_, animation, scaledDt)
    seenAnimDt = scaledDt
    return scaledDt, false
end
ADS_VehiclePerformance.updateHarvestTipperAnimationTime(hydPlow, captureAnimTime, { name = "foldPlow" }, 20, nil)
near(seenAnimDt, 20 * 0.40, "Foldable animation starts at low idle flow (0.40)")
-- Mid-animation flow increase (e.g. auto-throttle) accelerates next frame immediately
hydTractor.flowRatio = 1.0
ADS_VehiclePerformance.updateHarvestTipperAnimationTime(hydPlow, captureAnimTime, { name = "foldPlow" }, 20, nil)
near(seenAnimDt, 20 * 1.0, "Foldable animation accelerates immediately when flow rises mid-animation")
hydTractor.flowRatio = 0.40
ADS_VehiclePerformance.updateHarvestTipperAnimationTime(hydPlow, captureAnimTime, { name = "turnPlow" }, 20, nil)
near(seenAnimDt, 20 * 0.40, "Plow turnover scales at low flow (0.40)")
hydTractor.flowRatio = 0.90
ADS_VehiclePerformance.updateHarvestTipperAnimationTime(hydPlow, captureAnimTime, { name = "turnPlow" }, 20, nil)
near(seenAnimDt, 20 * 0.90, "Plow turnover accelerates mid-animation when flow rises to 0.90")
-- Stalled flow (0) pauses animation, while pose restoration (setRealAnimationTime / fixedTimeUpdate) runs full dt
hydTractor.flowRatio = 0
ADS_VehiclePerformance.updateHarvestTipperAnimationTime(hydPlow, captureAnimTime, { name = "turnPlow" }, 20, nil)
near(seenAnimDt, 0, "Stalled flow (0) pauses animation without losing direction")
ADS_VehiclePerformance.setRealHarvestAnimationTime(hydPlow, function(self)
    ADS_VehiclePerformance.updateHarvestTipperAnimationTime(self, captureAnimTime, { name = "turnPlow" }, 20, nil)
end)
near(seenAnimDt, 20, "setRealAnimationTime pose restoration bypasses hydraulic speed scaling")
ADS_VehiclePerformance.updateHarvestAnimations(hydPlow, function(self, dt, fixedTimeUpdate)
    ADS_VehiclePerformance.updateHarvestTipperAnimationTime(self, captureAnimTime, { name = "foldPlow" }, dt, nil)
end, 20, true)
near(seenAnimDt, 20, "fixedTimeUpdate pose restoration bypasses hydraulic speed scaling")
hydTractor.flowRatio = 1.0
ADS_VehiclePerformance.setDebugEffect(hydTractor, "HYDRAULIC_SPEED_MODIFIER", { value = -0.50 })
ADS_VehiclePerformance.setDebugEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", { value = -0.40 })

local observedImplCylSpeed = nil
ADS_VehiclePerformance.applyHydraulicDamageToCylindered(hydPlow, function(self)
    observedImplCylSpeed = self.spec_cylindered.movingTools[1].rotSpeed
end, 16)
near(observedImplCylSpeed, 1.5 * 0.30, "Implement Cylindered scales multiplicatively to 0.30")
near(hydPlow.spec_cylindered.movingTools[1].rotSpeed, 1.5, "Implement Cylindered restores original rotSpeed")

local observedTractorCylSpeed = nil
ADS_VehiclePerformance.applyHydraulicDamageToCylindered(hydTractor, function(self)
    observedTractorCylSpeed = self.spec_cylindered.movingTools[1].rotSpeed
end, 16)
near(observedTractorCylSpeed, 2.0 * 0.50, "Tractor own Cylindered unaffected by implement modifier (0.50)")

near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "foldMarker"), 0.30,
    "getHydraulicAnimationSpeed scales multiplicatively to 0.30")
near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "nonHydraulicAnim"), 1.0,
    "non-hydraulic animations remain unscaled at 1.0")

-- Implement stall (-1.00) stops implement hydraulics cleanly (0.0) without stopping tractor's
ADS_VehiclePerformance.setDebugEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", { value = -1.00 })
near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "foldPlow"), 0.0,
    "Foldable AnimatedVehicle stops (0.0) when implement modifier is -1.00")
near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "turnPlow"), 0.0,
    "Plow turnover stops (0.0) when implement modifier is -1.00")
ADS_VehiclePerformance.applyHydraulicDamageToCylindered(hydTractor, function(self)
    observedTractorCylSpeed = self.spec_cylindered.movingTools[1].rotSpeed
end, 16)
near(observedTractorCylSpeed, 2.0 * 0.50, "Tractor Cylindered keeps moving when attached implement is stalled")

local hydSpeedRt = ADS_VehiclePerformance.getEffectRuntime(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
check(hydSpeedRt ~= nil and hydSpeedRt.status == "STALLED" and hydSpeedRt.active == true,
    "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER runtime tracks STALLED state")

ADS_VehiclePerformance.clearDebugEffects(hydTractor)
ADS_VehiclePerformance.clearDebugEffects(hydPlow)
-- Removing implement effect clears stale speed runtime cleanly on next evaluation
near(ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "foldMarker"), 1.0,
    "clean implement restores animation speed to 1.0")
equal(ADS_VehiclePerformance.getEffectRuntime(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER"), nil,
    "clearing implement modifier clears IMPLEMENT_HYDRAULIC_SPEED_MODIFIER runtime")

-- 10g) Additive oil drain in ADS_Consumables (shared UTTO, separate HVLP, chains, detach, stopped motor)
dofile("scripts/core/ADS_Consumables.lua")

local function makeConsumableTractor(separate)
    local v = {
        isServer = true,
        separate = separate,
        motorStarted = true,
        spec_AdvancedDamageSystem = {
            debugEffects = {},
            activeBreakdowns = {},
            components = {},
            dynamicMotorLoad = 0.0,
            transmissionTemperature = 60,
            hydraulicOilTemperature = 50
        },
        spec_attacherJoints = { attachedImplements = {} },
        getFullName = function() return "Consumable Tractor" end,
        getRootVehicle = function(self) return self end,
        getIsMotorStarted = function(self) return self.motorStarted end,
        getMotorLoadPercentage = function() return 0 end,
        getAttachedImplements = function(self) return self.spec_attacherJoints.attachedImplements end,
        getNextDirtyFlag = function() return 1 end,
        raiseDirtyFlags = noop
    }
    ADS_Consumables.initializeState(v)
    v.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level = 1.0
    v.spec_AdvancedDamageSystem.consumables.hydraulicOil.level = 1.0
    return v
end

-- Shared UTTO: baseline vs implement leak=10 + tractor leak=5 => 16x baseline
local sharedBase = makeConsumableTractor(false)
ADS_Consumables.updateTransmissionHydraulicConsumables(sharedBase, 3600 * 1000)
local baseUttoLoss = 1.0 - sharedBase.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level

local sharedLeaking = makeConsumableTractor(false)
local leakImpl1 = makeHydraulicPlow("leak_impl_1", "Leak Impl 1")
local leakImpl2 = makeHydraulicPlow("leak_impl_2", "Leak Impl 2")
leakImpl1.spec_attacherJoints = { attachedImplements = { { object = leakImpl2 } } }
sharedLeaking.spec_attacherJoints.attachedImplements = { { object = leakImpl1 } }
ADS_VehiclePerformance.setDebugEffect(sharedLeaking, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER", { value = 5.0 })
ADS_VehiclePerformance.setDebugEffect(leakImpl1, "IMPLEMENT_HYDRAULIC_LEAK_RATE", { value = 7.0 })
ADS_VehiclePerformance.setDebugEffect(leakImpl2, "IMPLEMENT_HYDRAULIC_LEAK_RATE", { value = 3.0 })

ADS_Consumables.updateTransmissionHydraulicConsumables(sharedLeaking, 3600 * 1000)
local combinedUttoLoss = 1.0 - sharedLeaking.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level
near(combinedUttoLoss, baseUttoLoss * (1 + 5.0 + 7.0 + 3.0),
    "shared UTTO sums tractor leak (5) + chained implements (7 + 3)", 1e-6)
equal(sharedLeaking.spec_AdvancedDamageSystem.debugData.transmissionHydraulicConsumables.implementHydraulicLeakRate, 10.0,
    "UTTO debugData records implementHydraulicLeakRate=10.0")

local leakRt = ADS_VehiclePerformance.getEffectRuntime(leakImpl1, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
check(leakRt ~= nil and leakRt.active == true and leakRt.rate == 7.0 and leakRt.circuit == "transmissionHydraulicOil",
    "IMPLEMENT_HYDRAULIC_LEAK_RATE runtime records active circuit=transmissionHydraulicOil")

-- Detaching clears runtime and stops extra UTTO drain
leakImpl1:onPostDetach(sharedLeaking, {})
equal(ADS_VehiclePerformance.getEffectRuntime(leakImpl1, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), nil,
    "onPostDetach clears IMPLEMENT_HYDRAULIC_LEAK_RATE runtime")
sharedLeaking.spec_attacherJoints.attachedImplements = {}
sharedLeaking.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level = 1.0
ADS_Consumables.updateTransmissionHydraulicConsumables(sharedLeaking, 3600 * 1000)
local tractorOnlyUttoLoss = 1.0 - sharedLeaking.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level
near(tractorOnlyUttoLoss, baseUttoLoss * (1 + 5.0),
    "detaching leaking implement immediately stops its UTTO oil drain", 1e-6)

-- Separate HVLP: implement leak drains hydraulicOil, NOT transmissionHydraulicOil
local hvlpBase = makeConsumableTractor(true)
ADS_Consumables.updateHydraulicConsumables(hvlpBase, 3600 * 1000)
ADS_Consumables.updateTransmissionHydraulicConsumables(hvlpBase, 3600 * 1000)
local baseHvlpLoss = 1.0 - hvlpBase.spec_AdvancedDamageSystem.consumables.hydraulicOil.level
local baseSeparateUttoLoss = 1.0 - hvlpBase.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level

leakImpl1.spec_attacherJoints = nil
local hvlpLeaking = makeConsumableTractor(true)
hvlpLeaking.spec_attacherJoints.attachedImplements = { { object = leakImpl1 } }
ADS_VehiclePerformance.setDebugEffect(hvlpLeaking, "HYDRAULIC_OIL_CONSUMPTION_MODIFIER", { value = 4.0 })
ADS_Consumables.updateHydraulicConsumables(hvlpLeaking, 3600 * 1000)
ADS_Consumables.updateTransmissionHydraulicConsumables(hvlpLeaking, 3600 * 1000)
local combinedHvlpLoss = 1.0 - hvlpLeaking.spec_AdvancedDamageSystem.consumables.hydraulicOil.level
local separateUttoWithImplLeak = 1.0 - hvlpLeaking.spec_AdvancedDamageSystem.consumables.transmissionHydraulicOil.level
near(combinedHvlpLoss, baseHvlpLoss * (1 + 4.0 + 7.0),
    "separate HVLP sums tractor leak (4) + attached implement leak (7)", 1e-6)
near(separateUttoWithImplLeak, baseSeparateUttoLoss,
    "separate HVLP implement leak does NOT drain transmissionHydraulicOil", 1e-6)

-- Motor stopped: no hydraulic oil drained despite attached leaking implement
hvlpLeaking.motorStarted = false
local levelBeforeOff = hvlpLeaking.spec_AdvancedDamageSystem.consumables.hydraulicOil.level
ADS_Consumables.updateHydraulicConsumables(hvlpLeaking, 3600 * 1000)
equal(hvlpLeaking.spec_AdvancedDamageSystem.consumables.hydraulicOil.level, levelBeforeOff,
    "stopped tractor motor drains zero oil from attached leaking implement")

-- 10h) Console commands + DebugPanel rendering for both new hydraulic effects
ADS_Consumables.initializeState(tractor)
tractor.getIsMotorStarted = function() return true end
tractor.getMotorLoadPercentage = function() return 0 end
tractor.spec_AdvancedDamageSystem.implements = {
    { name = "Hydraulic Plow 8", mass = 2500, jointTypeId = 1 }
}
tractor.spec_AdvancedDamageSystem.implementObjects = { hydPlow }
tractor.getAttachedImplements = function() return { { object = hydPlow } } end
hydPlow.attacherVehicle = tractor

g_localPlayer = { getCurrentVehicle = function() return tractor end }
cmd:implAddBreakdown("1", "IMPLEMENT_HYDRAULIC_HOSES_FAILURE", "0.50")
check(hydPlow:hasBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE"),
    "ads_implAddBreakdown applies IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
check(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER") ~= nil,
    "hoses breakdown resolves IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
check(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_LEAK_RATE") ~= nil,
    "hoses breakdown resolves IMPLEMENT_HYDRAULIC_LEAK_RATE")

-- Trigger both runtime records via animation speed + UTTO update
ADS_VehiclePerformance.getHydraulicAnimationSpeed(hydPlow, "foldPlow")
ADS_Consumables.updateTransmissionHydraulicConsumables(tractor, 1000)

renderedTexts = {}
missionTime = missionTime + 500
g_currentMission.time = missionTime
local hydHud = { vehicle = tractor, text = { normalSize = 0.014 } }
ADS_DebugPanel.initialize(hydHud)
local hydHudStates = ADS_DebugPanel.getSectionStates(hydHud)
hydHudStates.implements = true
hydHudStates.effects = true
hydHudStates["effects:impl:hyd_plow_main"] = true
ADS_DebugPanel.setVisible(hydHud, true)
ADS_DebugPanel.drawActiveVehicleHUD(hydHud)

local sawHydSpeedLine = false
local sawHydLeakLine = false
for _, line in ipairs(renderedTexts) do
    if line:find("IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", 1, true) ~= nil
        and line:find("hydSpeed{active:true ch:foldable", 1, true) ~= nil then
        sawHydSpeedLine = true
    end
    if line:find("IMPLEMENT_HYDRAULIC_LEAK_RATE", 1, true) ~= nil
        and line:find("hydLeak{active:true rate:+", 1, true) ~= nil
        and line:find("circuit:transmissionHydraulicOil}", 1, true) ~= nil then
        sawHydLeakLine = true
    end
end
check(sawHydSpeedLine, "DebugPanel renders IMPLEMENT_HYDRAULIC_SPEED_MODIFIER runtime details")
check(sawHydLeakLine, "DebugPanel renders IMPLEMENT_HYDRAULIC_LEAK_RATE runtime details")

cmd:implRemoveBreakdown("1")
cmd:implSetComponentResource("1", "implementHydraulicCylinders", "0.20")
near(ADS_VehiclePerformance.resolveEffect(hydPlow, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -0.0875,
    "ads_implSetComponentResource triggers cylinder wear effect")
hydPlow:onDelete()

g_localPlayer = savedLocalPlayer

-- Verify onDelete cleans up proxy nodes created by WorkArea skip
plow:onDelete()
check(not entityExists(proxyStart) and not entityExists(proxyWidth) and not entityExists(proxyHeight),
    "onDelete destroys WorkArea proxy TransformGroups")

-- Workshop orders use the same implement instance, components, save section and streams as field work.
do
    dofile("scripts/core/workshop/ADS_Workshop.lua")
    dofile("scripts/core/ADS_Maintenance.lua")
    dofile("scripts/core/ADS_Consumables.lua")
    local maintenance = ADS_Maintenance
    local types = maintenance.PROCEDURE_TYPES
    AdvancedDamageSystem.INSPECTION_TYPES = { VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete" }
    AdvancedDamageSystem.STATES = {EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad",
        TERRIBLE = "terrible", UNKNOWN = "unknown"}
    local register = SpecializationUtil.registerFunction
    SpecializationUtil.registerFunction = function(target, name, fn) target[name] = fn end
    local methods = {}
    AdvancedDamageSystemImplement.registerFunctions(methods)
    SpecializationUtil.registerFunction = register
    local farm = {farmId = 1, money = 100000, changeBalance = function(self, amount) self.money = self.money + amount end}
    g_farmManager.getFarmById = function(_, id) return id == farm.farmId and farm or nil end
    g_currentMission.missionInfo.timeScale = 1
    g_currentMission.environment.dayTime = 12 * 3600000
    streamWriteInt32 = function(stream, value) table.insert(stream, {t = "int32", v = value}) end
    streamReadInt32 = function(stream) return readTyped(stream, "int32") end
    streamWriteUInt16 = function(stream, value) table.insert(stream, {t = "uint16", v = value}) end
    streamReadUInt16 = function(stream) return readTyped(stream, "uint16") end

    local tool = makePlow({uniqueId = "workshop_plow", workshopMethods = methods, nativeDamage = 0.6})
    equal(tool.nativeDamage, 0, "starting ADS clears legacy native damage on the supported implement")
    local baseline = maintenance.getBaselineLogEntry(tool)
    check(baseline ~= nil and baseline.isVisible == false, "registered plow has a hidden initial report")
    local initialReport = maintenance.getConfirmedData(tool)
    check(initialReport.hasInspection and initialReport.items.components.implementFrame ~= nil,
        "workshop can show the plow condition and its original frame reading")
    tool.getPrice = function() return 18000 end
    tool.getIsOperating = function() return false end
    tool.getLastSpeed = function() return 0 end
    local spec = maintenance.getVehicleSpec(tool)
    check(spec ~= nil and spec.adsDirtyFlag_maintenance ~= nil, "supported plow initializes shared workshop state")
    check(maintenance.getInspectionZone(tool, "implementWorkingTools") ~= nil, "wrench diagnostics expose the plowshares zone")
    check(maintenance.getInspectionZone(tool, "implementChassis") ~= nil, "wrench diagnostics expose the frame zone")
    local untreated = makePlow({uniqueId = "no_workshop", configFileName = "xml/non_tillage.xml", spec_plow = false})
    equal(maintenance.getVehicleSpec(untreated), nil, "unrelated attachable has no workshop state")

    local overwritten = SpecializationUtil.registerOverwrittenFunction
    local hooks = {}
    SpecializationUtil.registerOverwrittenFunction = function(_, name, fn) hooks[name] = fn end
    AdvancedDamageSystemImplement.registerOverwrittenFunctions({})
    SpecializationUtil.registerOverwrittenFunction = overwritten
    local function nativeSellPrice() return 13000 end
    local function nativeWear() return 0.25 end
    local function nativeRepair(vehicle) vehicle:setDamageAmount(0) return true end

    local frame = ADS_Components.getComponentState(tool, "implementFrame")
    local healthyPrice = hooks.getSellPrice(tool, nativeSellPrice)
    frame.resource, frame.stress = 0.75, 0.60
    local wornPrice = hooks.getSellPrice(tool, nativeSellPrice)
    check(wornPrice < healthyPrice, "the native resale entry point accounts for ADS component wear")
    check(tool:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 0.5}), "plow starts with a cracked frame")
    local crackedPrice = hooks.getSellPrice(tool, nativeSellPrice)
    check(crackedPrice < wornPrice and tool:getADSAppraisal().recoveryLabor > 0, "an active crack lowers resale further")
    equal(hooks.updateDamageAmount(tool, nativeWear, 50), 0, "ADS stops additional native damage accrual")
    hooks.repairVehicle(tool, function() error("native repair would bill a supported implement") end)
    check(tool:hasBreakdown("IMPLEMENT_FRAME_FAILURE"), "native repairs cannot erase ADS faults")

    tool:setADSImplementPlayerExcluded(true)
    equal(hooks.getSellPrice(tool, nativeSellPrice), 13000, "excluded implement uses the native price")
    equal(hooks.updateDamageAmount(tool, nativeWear, 50), 0.25, "excluded implement accrues native damage")
    tool.nativeDamage = 0.4
    equal(hooks.repairVehicle(tool, nativeRepair), true, "excluded implement can receive native repairs")
    equal(tool.nativeDamage, 0, "excluded implement repair clears native damage")
    tool.nativeDamage = 0.2
    tool:setADSImplementPlayerExcluded(false)
    equal(tool.nativeDamage, 0, "re-enabling ADS clears native damage")
    equal(hooks.getSellPrice(untreated, nativeSellPrice), 13000, "unrelated attachable keeps native resale")
    equal(hooks.updateDamageAmount(untreated, nativeWear, 50), 0.25, "unrelated attachable keeps native damage")
    local opened
    ADS_WorkshopDialog = {show = function(vehicle) opened = vehicle end}
    local screen = {vehicle = tool, repairButton = {setDisabled = noop}}
    ADS_Main.hookRepairButton(screen, tool)
    screen.repairButton.onClickCallback()
    equal(opened, tool, "vanilla workshop repair button opens ADS for the implement")
    local dealer = AdvancedDamageSystem.WORKSHOP.DEALER
    for _, category in ipairs({"SUBSOILERS", "CULTIVATORS", "DISCHARROWS", "ROLLERS"}) do
        local filename = "xml/workshop_" .. category .. ".xml"
        storeItemsByXml[filename] = {categoryName = category}
        local implement = makePlow({
            uniqueId = category, configFileName = filename, spec_plow = false,
            spec_cultivator = category == "DISCHARROWS" and {} or nil,
            workshopMethods = methods
        })
        implement.getPrice = tool.getPrice
        check(hooks.getSellPrice(implement, nativeSellPrice) == implement:getADSAppraisal().price,
            category .. " uses the ADS resale estimate through the native hook")
        check(maintenance.quoteProcedure(implement, {
            type = types.REPLACE_COMPONENT, targetId = "implementFrame", partType = AdvancedDamageSystem.PART_TYPES.OEM
        }, dealer).allowed, category .. " can order component replacement")
    end

    local greaseOffset = ADS_ServicePoints.getLubricationPointOffset
    ADS_ServicePoints.getLubricationPointOffset = function(vehicle, key)
        if (vehicle == tool or (vehicle ~= nil and vehicle.uniqueId == "remote_workshop_plow"))
            and key == "implementJointLubrication" then
            return {0, 0, 0}
        end
        return nil
    end
    local grease = {type = types.LUBRICATE, targetId = "implementJointLubrication", consumableQuality = "ORIGINAL"}
    check(not maintenance.quoteProcedure(tool, grease, dealer).allowed, "dealer rejects an already-full implement grease point")
    ADS_Consumables.getConsumableState(tool, "implementJointLubrication").level = 0.40
    check(maintenance.quoteProcedure(tool, grease, dealer).allowed, "dealer offers the tool's depleted modeled grease point")
    grease.targetId = "implementBearingLubrication"
    check(not maintenance.quoteProcedure(tool, grease, dealer).allowed, "dealer rejects an absent bearing grease point")
    grease.targetId = "implementJointLubrication"
    local requested = {
        {type = types.INSPECTION, inspectionLevel = maintenance.INSPECTION_LEVELS.COMPONENTS},
        {type = types.REPAIR_COMPONENT, targetId = "implementFrame"},
        {type = types.REPLACE_COMPONENT, targetId = "plowShares", partType = AdvancedDamageSystem.PART_TYPES.OEM},
        grease
    }
    local shares = ADS_Components.getComponentState(tool, "plowShares")
    shares.resource = 0.12
    local premature, reason = tool:submitWorkOrder(dealer, requested, false)
    check(not premature and reason == "componentAlreadyRepaired", "a planned inspection cannot unlock hidden frame damage")
    tool:setBreakdownVisible("IMPLEMENT_FRAME_FAILURE", true)
    local started, order = tool:submitWorkOrder(dealer, requested, false)
    check(started, "dealer accepts inspection, welding and parts for a plow: " .. tostring(order))
    check(farm.money < 100000, "dealer work charges the owning farm")
    local initial = makeStream()
    tool:onWriteStream(initial, {})
    local remote = makePlow({uniqueId = "remote_workshop_plow", isServer = false, isClient = true})
    remote:onReadStream(initial, {})
    equal(initial.index, #initial, "initial implement stream includes workshop state and log")
    equal(maintenance.getWorkOrder(remote).status, maintenance.WORK_ORDER_STATUS.RUNNING, "running order reaches a joining client")
    check(maintenance.getBaselineLogEntry(remote) ~= nil, "initial readings reach the joining client")

    tool.getLastSpeed = function() return 5 end
    tool:adsImplementUpdate(1000, false)
    equal(order.procedures[1].remainingTime, order.procedures[1].duration, "workshop pauses while the tool moves")
    tool.getLastSpeed = function() return 0 end
    tool:adsImplementUpdate(order.totalDuration + 1000, false)
    equal(order.status, maintenance.WORK_ORDER_STATUS.COMPLETED, "scheduled implement tick finishes the paid order")
    equal(ADS_Consumables.getConsumableState(tool, "implementJointLubrication").level, 1.0, "dealer service refills implement grease point")
    local update = makeStream()
    tool:onWriteUpdateStream(update, s2cConn, spec.adsDirtyFlag_maintenance + spec.adsDirtyFlag_consumables + spec.adsDirtyFlag_components + spec.adsDirtyFlag_effects)
    remote:onReadUpdateStream(update, 0, c2sConn)
    equal(update.index, #update, "implement workshop delta leaves the stream aligned")
    equal(ADS_Consumables.getConsumableState(remote, "implementJointLubrication").level, 1.0, "client receives refilled implement grease level")
    equal(maintenance.getWorkOrder(remote).status, maintenance.WORK_ORDER_STATUS.COMPLETED, "completed order reaches an existing client")
    check(not tool:hasBreakdown("IMPLEMENT_FRAME_FAILURE"), "welding resolves the frame crack")
    check(hooks.getSellPrice(tool, nativeSellPrice) > crackedPrice, "ADS repair and replacement recover resale value")
    equal(shares.resource, 1, "dealer replacement restores the plowshares")
    check(maintenance.getLastInspectionDate(tool) ~= nil, "workshop inspection supplies the implement inspection date")
    local logged = {}
    for _, entry in ipairs(spec.maintenanceLog) do
        if entry.targetId ~= nil then logged[entry.targetId] = entry.procedureType end
    end
    equal(logged.plowShares, types.REPLACE_COMPONENT, "replacement has a shared history entry")
    equal(logged.implementJointLubrication, types.LUBRICATE, "greasing is logged")
    ADS_ServicePoints.getLubricationPointOffset = greaseOffset

    -- A paid mower order stops its drive immediately. A joining client
    -- must see the same restriction until the server releases the order.
    do
        local function unit(id, server)
            local areas = {{index = 1, functionName = "processMowerArea", workWidth = 3}}
            local deck = makePlow({uniqueId = id, spec_plow = false, workshopMethods = methods,
                configFileName = "data/vehicles/kuhn/gmd3123F/gmd3123F.xml", speedKmh = 0,
                isServer = server, isClient = not server, spec_mower = {workAreas = areas}, spec_workArea = {workAreas = areas}})
            deck.getPrice = tool.getPrice
            deck.getIsTurnedOn = function(self) return self.on end
            deck.setIsTurnedOn = function(self, active)
                check(self.isServer and not active, "server stops the drive without automatic restart")
                self.on, self.stops = active, (self.stops or 0) + 1
            end
            return deck
        end
        local deck = unit("service_mower", true)
        local inspection = {{type = types.INSPECTION, inspectionLevel = maintenance.INSPECTION_LEVELS.COMPONENTS}}
        deck.on = true
        local ok, job = deck:submitWorkOrder(dealer, inspection, false)
        check(ok, "mower inspection starts: " .. tostring(job))
        equal(deck.stops, 1, "order stops mower before next simulation tick")
        local other = unit("service_mower_client", false)
        local initial = makeStream()
        deck:onWriteStream(initial, {})
        other:onReadStream(initial, {})
        check(ADS_Mowers.isBlocked(other), "joining client sees mower in service")
        check(deck:cancelWorkOrder(job.id), "cancel mower inspection")
        check(not ADS_Mowers.isBlocked(deck) and not deck.on, "cancellation releases the stopped mower")
        local update = makeStream()
        deck:onWriteUpdateStream(update, s2cConn, deck.spec_AdvancedDamageSystemImplement.adsDirtyFlag_maintenance)
        other:onReadUpdateStream(update, 0, c2sConn)
        check(not ADS_Mowers.isBlocked(other), "client resumes after cancellation")
        ok, job = deck:submitWorkOrder(dealer, inspection, false)
        check(ok and maintenance.forceFinishService(deck), "finish mower inspection")
        check(not ADS_Mowers.isBlocked(deck) and not deck.on, "completion permits manual restart")
        equal(deck.stops, 1, "no repeated stop command")
        deck:onDelete()
        other:onDelete()
    end

    -- A visit remembers the header it inspected together with its carrier.
    do
        local header = makePlow({uniqueId = "visit_header", spec_plow = false, spec_cutter = {}, workshopMethods = methods,
            configFileName = "data/vehicles/caseIH/terraFlex3020/terraFlex3020.xml"})
        header.getPrice = tool.getPrice or function() return 50000 end
        local getAttachedHeader, savedMission = ADS_Headers.getAttachedHeader, g_currentMission.vehicleSystem
        ADS_Headers.getAttachedHeader = function(vehicle) 
            if vehicle == tool then return header, tool end
        end
        g_currentMission.vehicleSystem = {vehicles = {tool, header}}
        local _, headerId = maintenance.getWorkshopHeader(tool)
        local visitStarted, visit = tool:submitWorkOrder(dealer, {{type = types.INSPECTION, attachmentId = headerId,
            inspectionLevel = maintenance.INSPECTION_LEVELS.COMPONENTS}}, false)
        check(visitStarted, "a joint inspection starts: " .. tostring(visit))
        tool:adsImplementUpdate(visit.totalDuration + 1000, false)
        local entry = spec.maintenanceLog[#spec.maintenanceLog]
        local headerLog = header.spec_AdvancedDamageSystemImplement.maintenanceLog
        local inspected, headerEntry = maintenance.getInspectedAttachment(entry)
        equal(inspected, header, "the visit names its header")
        equal(headerEntry, headerLog[#headerLog], "the visit names the header's own entry")
        equal(headerEntry.inspectionLevel, maintenance.INSPECTION_LEVELS.COMPONENTS, "the header keeps the depth of the visit")
        ADS_Headers.getAttachedHeader = getAttachedHeader
        equal(maintenance.getInspectedAttachment(entry), header, "a later detach does not change the visit")
        equal(maintenance.getInspectedAttachment(spec.maintenanceLog[1]), nil, "other visits have no header")
        local caps = header.spec_AdvancedDamageSystemImplement.implementCapabilities
        local profile = caps.header
        caps.header, caps.isTractorFrontLoader = nil, true
        equal(maintenance.getInspectedAttachment(entry), header, "a visit names a front loader the same way")
        caps.header, caps.isTractorFrontLoader = profile, false
        g_currentMission.vehicleSystem = savedMission
        header:onDelete()
    end

    local saved = makeXml()
    tool:saveToXMLFile(saved, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    local loaded = makePlow({uniqueId = "loaded_workshop_plow", xmlFile = saved, workshopMethods = methods})
    equal(maintenance.getWorkOrder(loaded).status, maintenance.WORK_ORDER_STATUS.COMPLETED, "completed order survives reload")
    equal(#maintenance.getVehicleSpec(loaded).maintenanceLog, #spec.maintenanceLog, "service history survives reload")

    local currentLog = spec.maintenanceLog
    local oldReceipt = ADS_Utils.deepCopy(currentLog[2])
    oldReceipt.id = 1
    spec.maintenanceLog = {oldReceipt}
    local legacy = makeXml()
    tool:saveToXMLFile(legacy, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    spec.maintenanceLog = currentLog
    local migrated = makePlow({uniqueId = "migrated_workshop_plow", xmlFile = legacy, workshopMethods = methods})
    local migratedLog = maintenance.getVehicleSpec(migrated).maintenanceLog
    equal(migratedLog[1].id, 0, "legacy plow receives an initial report")
    equal(migratedLog[2].id, 1, "migration preserves existing receipt identity")
    equal(migratedLog[2].procedureType, oldReceipt.procedureType, "migration preserves existing work")
    check(maintenance.getConfirmedData(migrated).hasInspection, "legacy plow also has initial readings")

    dofile("scripts/core/workshop/ADS_WorkshopState.lua")
    dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")
    local environment = g_currentMission.environment
    environment.currentDay = 1
    local mobile = AdvancedDamageSystem.WORKSHOP.MOBILE
    check(tool:addBreakdown("PLOW_SHARES_FAILURE", {breakdownProgress = 0.5}), "plow needs a mobile quick fix")
    local patch = {type = types.QUICK_FIX_COMPONENT, targetId = "plowShares"}
    local previousBalance = farm.money
    local earlyVisit, refusal = tool:submitWorkOrder(mobile, {patch}, false)
    check(not earlyVisit and refusal == "quickFixNoFault", "hidden share failure cannot call out a mechanic")
    equal(farm.money, previousBalance, "no visit fee before diagnosis")
    tool:setBreakdownVisible("PLOW_SHARES_FAILURE", true)
    local mobileStarted, mobileOrder = tool:submitWorkOrder(mobile, {patch}, false)
    check(mobileStarted, "mobile accepts quick fix for the plow: " .. tostring(mobileOrder))
    check(previousBalance - farm.money >= ADS_MobileWorkshop.getCallOutFee(), "owning farm pays for the visit")
    equal(mobileOrder.hold.labelKey, ADS_MobileWorkshop.HOLD_LABEL, "mobile order waits for arrival")
    dofile("scripts/events/ADS_VehicleExclusionEvent.lua")
    local exclusion = ADS_VehicleExclusionRequestEvent
    check(not exclusion.canLocalPlayerSetExcluded(tool, true), "a running order blocks exclusion")
    check(not exclusion.canSetExcluded(untreated, true), "unrelated implements cannot be toggled")

    do
        -- A client has the mission objects and their streams, but no server implement registry.
        local clientStream = makeStream()
        tool:onWriteStream(clientStream, {})
        for name, fn in pairs(methods) do remote[name] = fn end
        remote:onReadStream(clientStream, {})
        for _, vehicle in ipairs({remote, untreated}) do
            vehicle.price = 18000
            vehicle.getPrice = tool.getPrice
            vehicle.getSellPrice = function() return 14000 end
            vehicle.getShowInVehiclesOverview = function() return true end
        end
        local mission = g_currentMission
        mission.getFarmId = function() return 1 end
        mission.accessHandler = {canPlayerAccess = function() return true end}
        mission.vehicleSystem.vehicles = {remote, untreated}
        Utils.getFilename = function(path) return path end
        g_i18n.formatMoney = function(_, value) return tostring(value) end
        g_i18n.formatNumber = function(_, value) return tostring(value) end
        dofile("gui/pages/ADS_InGameMenuFrame.lua")
        local page = setmetatable({
            updateBalanceDisplay = noop, updateEmptyStates = noop,
            updateDetailsForCurrentSection = noop, updateActionButtons = noop
        }, {__index = ADS_InGameMenuFrame})
        page:reloadRows()
        equal(#page.rows, 1, "client shows the owned plow in the active fleet")
        equal(page.rows[1].vehicle, remote, "fleet uses the synced implement")
        equal(page.rows[1].vehicleIconFilename, "images/icons/vehicles/tillagePlow.dds", "fleet uses the tillage icon")
        local iconCaps = remote.spec_AdvancedDamageSystemImplement.implementCapabilities
        iconCaps.seeding = {method = "row"}
        page:reloadRows()
        equal(page.rows[1].vehicleIconFilename, "images/icons/vehicles/seeder.dds", "combined drill uses the seed icon")
        iconCaps.seeding = nil
        page:reloadRows()
        check(page.rows[1].conditionValue >= 0 and page.rows[1].costValue > 0, "fleet reads saved inspection and service costs")
        equal(page.rows[1].serviceInterval, nil, "implement does not offer a motorized service interval")
        local serviceRow
        for _, row in ipairs(page.rows) do
            if row.isInService then serviceRow = row end
        end
        check(serviceRow ~= nil, "client shows the mobile work order in active service")
        equal(serviceRow.serviceCost, g_i18n:formatMoney(mobileOrder.paidAmount, 0, true), "service list uses the paid implement order")
        equal(page.otherRows[1].vehicle, untreated, "unrelated attachable remains in Other")

        local hubTarget
        ADS_VehicleHubDialog = {show = function(vehicle) hubTarget = vehicle end}
        page.getSelectedVehicle = function() return remote end
        page:onClickFleetSpecs()
        page.getSelectedVehicle = nil
        equal(hubTarget, remote, "fleet opens the hub of the implement")
        remote.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
        page:reloadRows()
        equal(#page.rows, 0, "excluded implement leaves the active fleet")
        equal(#page.otherRows, 2, "excluded implement returns to Other")
        remote.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false

        local remoteSpec = remote.spec_AdvancedDamageSystemImplement
        local originalCapabilities = remoteSpec.implementCapabilities
        remoteSpec.implementCapabilities = {isTractorFrontLoader = true}
        page:reloadRows()
        equal(page.rows[1].vehicle, remote, "client shows an enabled front loader in the ADS fleet")
        equal(page.rows[1].vehicleIconFilename, "images/icons/vehicles/front_loader.dds", "fleet uses the loader icon")
        local nativeRepairClick = function() end
        local loaderScreen = {vehicle = remote, repairButton = {setDisabled = noop, onClickCallback = nativeRepairClick}}
        ADS_Main.hookRepairButton(loaderScreen, remote)
        loaderScreen.repairButton.onClickCallback()
        equal(opened, remote, "repair opens ADS for a detached enabled loader")
        remoteSpec.isExcludedByPlayer = true
        page:reloadRows()
        equal(#page.rows, 0, "excluded loader leaves the client's ADS fleet")
        equal(#page.otherRows, 2, "excluded loader appears in Other")
        ADS_Main.hookRepairButton(loaderScreen, remote)
        equal(loaderScreen.repairButton.onClickCallback, nativeRepairClick, "excluded loader uses the native repair button")
        remoteSpec.isExcludedByPlayer = false
        remoteSpec.implementCapabilities = originalCapabilities
    end

    do
        local tractor = {
            spec_AdvancedDamageSystem = {},
            getIsADSExcluded = function(self) return self.excluded == true end,
            getOwnerFarmId = function(self) return self.ownerFarmId end,
            ownerFarmId = 1
        }
        local loader = {
            uniqueId = "workshop_loader",
            spec_AdvancedDamageSystemImplement = {implementCapabilities = {isTractorFrontLoader = true}},
            getAttacherVehicle = function(self) return self.attacher end,
            getOwnerFarmId = function() return 1 end,
            attacher = tractor
        }
        tractor.spec_attacherJoints = {
            attacherJoints = {{jointType = AttacherJoints.JOINTTYPE_ATTACHABLEFRONTLOADER}},
            attachedImplements = {{jointDescIndex = 1, object = loader}}
        }
        local nativeRepairClick = function() end
        local screen = {vehicle = loader, repairButton = {setDisabled = noop, onClickCallback = nativeRepairClick}}
        local function setVehicles(self, vehicles) self.vehicles = vehicles end
        local candidates = {tractor, loader, tool}
        ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
        equal(#screen.vehicles, 2, "loader serviced through its tractor is omitted from the native workshop list")
        equal(screen.vehicles[1], tractor, "tractor remains in the workshop list")
        equal(screen.vehicles[2], tool, "other implements remain in the workshop list")
        equal(#candidates, 3, "the native candidate list is untouched")

        tractor.excluded = true
        ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
        equal(screen.vehicles[2], loader, "mounted loader keeps its native row when the tractor is excluded")
        ADS_Main.hookRepairButton(screen, loader)
        equal(screen.repairButton.onClickCallback, nativeRepairClick, "mounted loader retains the native repair action")
        equal(AdvancedDamageSystemImplement.repairVehicle(loader, function() return "repaired" end), "repaired",
            "native repair reaches the game's repair implementation")
        tractor.excluded = false
        ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
        equal(#screen.vehicles, 2, "enabling the tractor restores ADS workshop service through it")

        tractor.ownerFarmId = 2
        ADS_Main.setWorkshopVehicles(screen, setVehicles, {loader})
        equal(screen.vehicles[1], loader, "a loader already listed by the game stays visible on another farm's tractor")
        tractor.ownerFarmId = 1

        loader.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
        ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
        equal(screen.vehicles[2], loader, "manually excluded loader remains visible while mounted")
        loader.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false
        loader.attacher = nil
        ADS_Main.setWorkshopVehicles(screen, setVehicles, candidates)
        equal(screen.vehicles[2], loader, "detached loader returns to its normal list position")
    end

    do
        local orderStatus = maintenance.WORK_ORDER_STATUS
        local order = {status = orderStatus.RUNNING, procedures = {{attachmentId = "different_loader"}}}
        local carrier = {isServer = true, spec_AdvancedDamageSystem = {workOrder = order}}
        local loader = {
            uniqueId = "local_client_id",
            spec_AdvancedDamageSystemImplement = {
                implementCapabilities = {isTractorFrontLoader = true}, serverUniqueId = "server_loader_id"
            },
            getAttacherVehicle = function() return carrier end
        }
        local function nativeAction() return true end
        equal(AdvancedDamageSystemImplement.isDetachAllowed(loader, nativeAction), true,
            "an active tractor order for unrelated work leaves the loader detachable")
        order.procedures[2] = {attachmentId = "server_loader_id"}
        local allowed, warning, show = AdvancedDamageSystemImplement.isDetachAllowed(loader, nativeAction)
        equal(allowed, false, "client cannot detach the loader if a later service step references it")
        equal(warning, g_i18n:getText("ads_work_order_loader_hitch_blocked"), "blocked detach has a workshop explanation")
        equal(show, true, "native detach reports the reason")
        equal(ADS_Main.onStartDetachEvent({vehicle = loader}, nativeAction, s2cConn), nil,
            "server rejects a stale detach-animation request")
        equal(ADS_Main.detachImplementByObject(carrier, nativeAction, loader, false), false,
            "server rejects a direct detach request")
        equal(ADS_Main.detachImplementByObject(carrier, nativeAction, loader, true), true,
            "native cleanup can still release the joint")
        table.remove(order.procedures, 2)
        equal(ADS_Main.detachImplementByObject(carrier, nativeAction, loader, false), true,
            "finishing the loader step allows detach while the tractor order is still active")

        loader.getAttacherVehicle = function() return nil end
        loader.spec_AdvancedDamageSystemImplement.workOrder = {status = orderStatus.RUNNING}
        local info = {attachable = loader}
        equal(AdvancedDamageSystemImplement.isAttachAllowed(loader, nativeAction, 1, carrier), false,
            "the detached loader cannot be attached during its own order")
        equal(ADS_Main.attachImplementFromInfo(carrier, nativeAction, info), false,
            "server rejects an attach request during the detached loader's order")
        loader.spec_AdvancedDamageSystemImplement.workOrder.status = orderStatus.CANCELLED
        equal(ADS_Main.attachImplementFromInfo(carrier, nativeAction, info), true, "cancellation releases the loader")
        local ready = false
        local skid = {adsCanLiftSkid = function() return ready end}
        equal(ADS_Main.attachImplementFromInfo(carrier, nativeAction, {attachable = skid}), false,
            "server rejects a stale hook request after the skid has been strapped down")
        ready = true
        equal(ADS_Main.attachImplementFromInfo(carrier, nativeAction, {attachable = skid}), true,
            "server forwards the free skid to the native hook")
    end
    tool:adsImplementUpdate(1000, false)
    equal(mobileOrder.procedures[1].remainingTime, mobileOrder.procedures[1].duration, "work waits before arrival")
    environment.dayTime = environment.dayTime + 2 * 3600000
    tool:adsImplementUpdate(mobileOrder.totalDuration + 1000, false)
    equal(mobileOrder.status, maintenance.WORK_ORDER_STATUS.COMPLETED, "mobile quick fix completes after arrival")
    check(tool:getActiveBreakdowns().PLOW_SHARES_FAILURE.breakdownProgress < 0.5, "quick fix reduces fault progression")

    local mission = g_currentMission
    mission.missionDynamicInfo = {isMultiplayer = true}
    mission.playerUserId, mission.isMasterUser = 4, false
    local getUser = ADS_Utils.getConnectionUser
    ADS_Utils.getConnectionUser = function() return {getIsMasterUser = function() return false end}, 4 end
    tool.getIsSynchronized = function() return true end
    check(not exclusion.canLocalPlayerSetExcluded(tool, true), "ordinary farm member cannot use the button")
    local request = exclusion.new(tool, true)
    request:run(s2cConn)
    check(not tool:getIsADSImplementExcluded(), "server rejects the unauthorized toggle")
    farm.userIdToPlayer = {[4] = {isFarmManager = true}}
    check(exclusion.canLocalPlayerSetExcluded(tool, true), "owning farm manager can exclude an idle implement")
    request:run(s2cConn)
    check(tool:getIsADSImplementExcluded(), "the server excludes the implement through the fleet request")
    local flags = makeStream()
    tool:onWriteUpdateStream(flags, s2cConn, spec.dirtyFlag)
    remote:onReadUpdateStream(flags, 0, c2sConn)
    check(remote:getIsADSImplementExcluded(), "the implement dirty stream updates the connected client")
    check(exclusion.canLocalPlayerSetExcluded(remote, false), "client can include the excluded implement again")
    exclusion.new(tool, false):run(s2cConn)
    check(not tool:getIsADSImplementExcluded(), "the same request includes the implement again")
    flags = makeStream()
    tool:onWriteUpdateStream(flags, s2cConn, spec.dirtyFlag)
    remote:onReadUpdateStream(flags, 0, c2sConn)
    check(not remote:getIsADSImplementExcluded(), "the client also sees the implement re-enabled")
    ADS_Utils.getConnectionUser = getUser
end

-- ==========================================================
-- 10. UNSUPPORTED HYDRAULIC TRAILER / SEEDER ISOLATION
-- ==========================================================

do
    local hydraulicTrailer = makePlow({
        uniqueId = "imp_hyd_trailer_isolated",
        configFileName = "xml/hyd_trailer.xml",
        spec_plow = false,
        nativeDamage = 0.35,
        basePowerMult = 1.25,
        baseSpeedLimit = 40.0,
        doCheckSpeedLimit = true
    })
    hydraulicTrailer.spec_trailer = { tipSides = { { animationName = "tip" } } }
    hydraulicTrailer.spec_foldable = { hasFoldingParts = true, foldingParts = { { animName = "fold" } } }
    hydraulicTrailer.spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } }, playSound = true } } }
    hydraulicTrailer.spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
    hydraulicTrailer:onPostLoad(nil)

    local caps = hydraulicTrailer.spec_AdvancedDamageSystemImplement.implementCapabilities
    equal(caps.tillageProfile, "none", "hydraulic trailer keeps tillageProfile=none")
    equal(caps.hasHydraulicCylinders, true, "hydraulic trailer retains generic hasHydraulicCylinders")
    equal(caps.hasHydraulicLines, true, "hydraulic trailer retains generic hasHydraulicLines")
    equal(ADS_Components.isApplicable(hydraulicTrailer, "implementHydraulicCylinders"), false,
        "unsupported trailer is not applicable for implementHydraulicCylinders")
    equal(ADS_Components.isApplicable(hydraulicTrailer, "implementHydraulicLines"), false,
        "unsupported trailer is not applicable for implementHydraulicLines")
    equal(#ADS_Components.getApplicableComponents(hydraulicTrailer), 0,
        "unsupported trailer has zero ADS components")
    equal(hydraulicTrailer:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", { breakdownProgress = 0.5 }), false,
        "unsupported trailer rejects IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
    equal(hydraulicTrailer:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 0.5 }), false,
        "unsupported trailer rejects IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
    equal(ADS_VehiclePerformance.resolveEffect(hydraulicTrailer, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER"), nil,
        "unsupported trailer resolves no hydraulic speed modifier")
    equal(ADS_VehiclePerformance.resolveEffect(hydraulicTrailer, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), nil,
        "unsupported trailer resolves no hydraulic leak rate")
    near(hydraulicTrailer:getPowerMultiplier(), 1.25,
        "unsupported trailer returns vanilla getPowerMultiplier untouched")
    local speedLimit, doCheck = hydraulicTrailer:getSpeedLimit(true)
    near(speedLimit, 40.0, "unsupported trailer returns vanilla getSpeedLimit untouched")
    equal(doCheck, true, "unsupported trailer preserves vanilla doCheckSpeedLimit")
    equal(hydraulicTrailer.nativeDamage, 0.35, "unsupported trailer keeps vanilla damage untouched")
end

-- ==========================================================
-- 11. IMPLEMENT AI WORKER STOP & BREAKDOWN NOTIFICATIONS
-- ==========================================================

do
    local savedAiMessage = AIMessageErrorVehicleBroken
    local savedI18n = g_i18n
    local savedHud = g_currentMission.hud
    local savedGetFarmId = g_currentMission.getFarmId
    local savedGetWarnEnabled = AdvancedDamageSystem.getWarningMessagesEnabled

    local aiMessageInstances = 0
    AIMessageErrorVehicleBroken = {
        new = function()
            aiMessageInstances = aiMessageInstances + 1
            return { tag = "broken" }
        end
    }
    g_i18n = {
        getText = function(_, key)
            return "L10N:" .. tostring(key)
        end
    }
    local sideNotifications = {}
    g_currentMission.hud = {
        addSideNotification = function(_, color, text)
            table.insert(sideNotifications, { color = color, text = text })
        end
    }
    g_currentMission.getFarmId = function() return 1 end
    AdvancedDamageSystem.getWarningMessagesEnabled = function() return true end

    local register = SpecializationUtil.registerFunction
    SpecializationUtil.registerFunction = function(target, name, fn) target[name] = fn end
    local methods = {}
    AdvancedDamageSystemImplement.registerFunctions(methods)
    SpecializationUtil.registerFunction = register

    local hydImplement = makePlow({
        uniqueId = "imp_ai_notif_plow",
        name = "Lemken Juwel 8",
        configFileName = "xml/mounted_plow.xml",
        isServer = true,
        isClient = true,
        workshopMethods = methods
    })
    hydImplement.spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } }
    hydImplement.spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
    hydImplement:onPostLoad(nil)

    local loopsDoneSet = nil
    local autoDriveStopCalls = 0
    local aiStopCalls = 0
    local aiActive = true
    local entered = false
    local carrierTractor = {
        isServer = true,
        isClient = true,
        spec_AdvancedDamageSystem = {
            effectRuntime = {},
            pendingSideNotifications = {},
            activeBreakdowns = {},
            debugEffects = {},
            resolvedEffectCache = {},
            effectRevision = 0
        },
        getIsADSExcluded = function() return false end,
        getIsAIActive = function() return aiActive end,
        getIsEntered = function() return entered end,
        getOwnerFarmId = function() return 1 end,
        getFullName = function() return "Test Tractor" end,
        getAttachedImplements = function() return { { object = hydImplement } } end,
        stopCurrentAIJob = function(_, msg)
            aiStopCalls = aiStopCalls + 1
            check(msg ~= nil and msg.tag == "broken", "stopCurrentAIJob receives AIMessageErrorVehicleBroken")
        end,
        ad = {
            stateModule = {
                isActive = function() return true end,
                setLoopsDone = function(_, v) loopsDoneSet = v end
            }
        },
        stopAutoDrive = function()
            autoDriveStopCalls = autoDriveStopCalls + 1
        end
    }
    hydImplement.attacherVehicle = carrierTractor
    hydImplement.getRootVehicle = function() return carrierTractor end

    -- Initial stage-4 failure suppressed on load/join when suppressInitial=true.
    check(hydImplement:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 1.0 }),
        "stage-4 hose failure added to implement")
    ADS_VehiclePerformance.syncImplementNotifications(hydImplement, true)
    equal(#sideNotifications, 0, "suppressInitial prevents load/join notification spam")

    -- Stage-4 hose burst stops AI worker and AutoDrive via tractor syncDisableAiWorkers.
    ADS_VehiclePerformance.syncDisableAiWorkers(carrierTractor)
    equal(aiStopCalls, 1, "stage-4 implement hose burst stops AIJob via carrier")
    equal(autoDriveStopCalls, 1, "stage-4 implement hose burst stops AutoDrive via carrier")
    equal(loopsDoneSet, 0, "AutoDrive loopsDone reset on implement breakdown")
    equal(carrierTractor.ad.isStoppingWithError, true, "AutoDrive marked stopping with error")
    equal(ADS_VehiclePerformance.getImplementWarningMessage(carrierTractor),
        "ads_breakdowns_hydraulic_hose_burst_message",
        "getImplementWarningMessage returns stage-4 hose burst message for blinking warning")
    local frame = hydImplement.spec_AdvancedDamageSystemImplement.components.implementFrame
    frame.installed = false
    equal(ADS_VehiclePerformance.getImplementWarningMessage(carrierTractor, true, false),
        "ads_breakdowns_hydraulic_hose_burst_message", "disabled restrictions cannot mask a concurrent fault")
    equal(ADS_VehiclePerformance.getImplementWarningMessage(carrierTractor, false, true),
        "dismantled:implementFrame", "disabled faults leave the implement restriction visible")
    equal(ADS_VehiclePerformance.getImplementWarningMessage(carrierTractor, false, false),
        nil, "both disabled categories suppress the implement warning")
    frame.installed = true

    -- Non-ADS carrier tractor is also stopped via syncDisableAiWorkersForImplement.
    local nonAdsAutoDriveStops, nonAdsAiStops = 0, 0
    local nonAdsCarrier = {
        isServer = true,
        getIsAIActive = function() return true end,
        stopCurrentAIJob = function() nonAdsAiStops = nonAdsAiStops + 1 end,
        ad = { stateModule = { isActive = function() return true end } },
        stopAutoDrive = function() nonAdsAutoDriveStops = nonAdsAutoDriveStops + 1 end
    }
    hydImplement.getRootVehicle = function() return nonAdsCarrier end
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(hydImplement)
    equal(nonAdsAiStops, 1, "syncDisableAiWorkersForImplement stops AIJob on non-ADS carrier")
    equal(nonAdsAutoDriveStops, 1, "syncDisableAiWorkersForImplement stops AutoDrive on non-ADS carrier")
    hydImplement.getRootVehicle = function() return carrierTractor end

    -- Clear hose burst, reset notification baseline, then trigger stage-4 cylinder leak while nobody is entered.
    hydImplement:removeBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
    ADS_VehiclePerformance.syncImplementNotifications(hydImplement, false)
    equal(#sideNotifications, 0, "clearing breakdown does not emit notification")

    check(hydImplement:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", { breakdownProgress = 1.0 }),
        "stage-4 cylinder failure added to implement")
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    equal(#sideNotifications, 1, "new stage-4 implement failure emits exactly one side notification")
    equal(sideNotifications[1].text,
        "Lemken Juwel 8: L10N:ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message",
        "implement side notification includes implement name and localized breakdown text")

    -- Repeated tick does not duplicate the same notification.
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    equal(#sideNotifications, 1, "repeated tick does not duplicate implement side notification")

    -- When player is entered in carrier tractor, side notification is suppressed (blinking warning handles it).
    hydImplement:removeBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE")
    ADS_VehiclePerformance.syncImplementNotifications(hydImplement, false)
    entered = true
    hydImplement:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 1.0 })
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    equal(#sideNotifications, 1, "entered player receives blinking warning instead of side notification")

    local cards = {}
    local savedAdsHud = ADS_Hud
    ADS_Hud = {showSideNotice = function(title, body, kind, icon)
        cards[#cards + 1] = {title = title, body = body, kind = kind, icon = icon}
        return true
    end}
    entered = false
    hydImplement:removeBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    hydImplement:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", { breakdownProgress = 1.0 })
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    equal(#sideNotifications, 1, "the ADS card replaces the native notification")
    equal(#cards, 1, "the host receives the fault card once")
    equal(cards[1].title, "Lemken Juwel 8", "the faulty implement is the subject")
    equal(cards[1].body, "L10N:ads_breakdowns_hydraulic_hose_burst_message", "the card shows the visible symptom")
    equal(cards[1].kind, "warning", "hose burst is a warning")
    equal(cards[1].icon, "hose", "hose burst uses the hose icon")
    carrierTractor.spec_AdvancedDamageSystem.pendingSideNotifications = {
        "ads_breakdowns_hydraulic_hose_burst_message"
    }
    ADS_VehiclePerformance.syncSideNotifications(carrierTractor)
    equal(#cards, 2, "a queued motorized vehicle fault also appears as a card")
    equal(cards[2].title, "Test Tractor", "the motorized vehicle is the subject of its own fault")
    equal(cards[2].body, cards[1].body, "both queues localize the message key")
    equal(cards[2].icon, "hose", "both queues use the same icon for the hose fault")
    ADS_Hud = savedAdsHud

    -- Unsupported trailer attached to tractor never stops AI or emits warnings.
    hydImplement:removeBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE")
    local ignoredTrailer = makePlow({
        uniqueId = "imp_ai_ignored_trailer",
        configFileName = "xml/hyd_trailer.xml",
        spec_plow = false,
        isServer = true,
        isClient = true
    })
    ignoredTrailer.spec_trailer = { tipSides = { { animationName = "tip" } } }
    ignoredTrailer.spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } }
    ignoredTrailer:onPostLoad(nil)
    carrierTractor.getAttachedImplements = function() return { { object = ignoredTrailer } } end
    ADS_VehiclePerformance.syncDisableAiWorkers(carrierTractor)
    equal(aiStopCalls, 1, "unsupported trailer does not stop AI worker")
    equal(ADS_VehiclePerformance.getImplementWarningMessage(carrierTractor), nil,
        "unsupported trailer exposes no implement warning message")

    -- Partial skips still leave workable ground. Only a complete loss of
    -- plowing should end the job, including after loading an existing fault.
    carrierTractor.getAttachedImplements = function() return { { object = hydImplement } } end
    aiStopCalls, autoDriveStopCalls = 0, 0
    check(hydImplement:addBreakdown("PLOW_SHARES_FAILURE", {breakdownProgress = 0.99999}),
        "plowshare failure just below total failure")
    ADS_VehiclePerformance.syncDisableAiWorkers(carrierTractor)
    equal(aiStopCalls, 0, "partial plowshare failure lets the worker continue")
    equal(autoDriveStopCalls, 0, "partial plowshare failure lets AutoDrive continue")

    hydImplement:setBreakdownProgress("PLOW_SHARES_FAILURE", 1, true)
    ADS_VehiclePerformance.syncDisableAiWorkers(carrierTractor)
    equal(aiStopCalls, 1, "failed plowshares stop the tractor worker")
    equal(autoDriveStopCalls, 1, "failed plowshares stop AutoDrive")

    local plowSave = makeXml()
    hydImplement:saveToXMLFile(plowSave, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    local restored = makePlow({uniqueId = "plow_ai_restored", xmlFile = plowSave, workshopMethods = methods})
    restored.attacherVehicle = carrierTractor
    carrierTractor.getAttachedImplements = function() return { { object = restored } } end
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(restored)
    equal(aiStopCalls, 2, "reloaded plow stops a new job through the implement update")
    check(ADS_Components.repairComponent(restored, "plowShares"), "repair failed plowshares")
    ADS_VehiclePerformance.syncDisableAiWorkers(carrierTractor)
    equal(aiStopCalls, 2, "repaired plow allows work again")

    -- A packer bearing can already be skipping the full width when the shares fail.
    restored.rootNode = createTransformGroup("plowWithPacker")
    restored.i3dMappings = {adsGreaseToolBearings = {nodeId = createTransformGroup("packerBearing")}}
    restored:onPostLoad(nil)
    check(restored:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 0.25}), "cracked plow frame")
    check(restored:addBreakdown("IMPLEMENT_TOOL_BEARINGS_FAILURE", {breakdownProgress = 1}), "failed packer bearing")
    check(restored:addBreakdown("PLOW_SHARES_FAILURE", {breakdownProgress = 1}), "failed shares with packer")
    ADS_VehiclePerformance.syncDisableAiWorkersForImplement(restored)
    equal(aiStopCalls, 3, "another full-width skip cannot mask failed shares")

    AIMessageErrorVehicleBroken = savedAiMessage
    g_i18n = savedI18n
    g_currentMission.hud = savedHud
    g_currentMission.getFarmId = savedGetFarmId
    AdvancedDamageSystem.getWarningMessagesEnabled = savedGetWarnEnabled
end

-- ==========================================================
-- 12. DISMANTLED IMPLEMENT COMPONENT RESTRICTIONS
-- ==========================================================

do
    local savedAiMessage = AIMessageErrorVehicleBroken
    local savedI18n = g_i18n
    local savedGetWarnEnabled = AdvancedDamageSystem.getWarningMessagesEnabled
    local savedShowWarning = g_currentMission.showBlinkingWarning

    AIMessageErrorVehicleBroken = {
        new = function() return { tag = "broken" } end
    }
    local templates = {
        ads_implement_attach_missing_component = "ATTACH_BLOCKED:%s",
        ads_implement_hydraulic_missing_component = "HYDRAULIC_BLOCKED:%s",
        ads_implement_work_missing_component = "WORK_BLOCKED:%s"
    }
    g_i18n = {
        getText = function(_, key)
            return templates[key] or ("COMP:" .. tostring(key))
        end
    }
    AdvancedDamageSystem.getWarningMessagesEnabled = function() return true end
    local blinkingWarnings = {}
    g_currentMission.showBlinkingWarning = function(_, text, duration)
        table.insert(blinkingWarnings, { text = text, duration = duration })
    end

    local register = SpecializationUtil.registerFunction
    SpecializationUtil.registerFunction = function(target, name, fn) target[name] = fn end
    local methods = {}
    AdvancedDamageSystemImplement.registerFunctions(methods)
    SpecializationUtil.registerFunction = register

    local function bindDismantleHooks(impl)
        impl.isAttachAllowed = Utils.overwrittenFunction(
            function() return true, nil end,
            AdvancedDamageSystemImplement.isAttachAllowed
        )
        impl.getAllowsLowering = Utils.overwrittenFunction(
            function() return true, nil end,
            AdvancedDamageSystemImplement.getAllowsLowering
        )
        impl.getIsFoldAllowed = Utils.overwrittenFunction(
            function() return true, nil end,
            AdvancedDamageSystemImplement.getIsFoldAllowed
        )
        impl.getIsPlowRotationAllowed = Utils.overwrittenFunction(
            function() return true end,
            AdvancedDamageSystemImplement.getIsPlowRotationAllowed
        )
        impl.getCanTogglePlowRotation = Utils.overwrittenFunction(
            function() return true end,
            AdvancedDamageSystemImplement.getCanTogglePlowRotation
        )
        impl.getIsMovingToolActive = Utils.overwrittenFunction(
            function() return true end,
            AdvancedDamageSystemImplement.getIsMovingToolActive
        )
        impl.getCanBeTurnedOn = Utils.overwrittenFunction(
            function() return true end,
            AdvancedDamageSystemImplement.getCanBeTurnedOn
        )
        impl.getTurnedOnNotAllowedWarning = Utils.overwrittenFunction(
            function() return nil end,
            AdvancedDamageSystemImplement.getTurnedOnNotAllowedWarning
        )
        impl.processPlowArea = Utils.overwrittenFunction(
            function() return 11, 22 end,
            AdvancedDamageSystemImplement.processSoilWorkArea
        )
    end

    local impl = makePlow({
        uniqueId = "imp_dismantle_test",
        configFileName = "xml/mounted_plow.xml",
        isServer = true,
        isClient = true,
        workshopMethods = methods
    })
    impl.spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } }
    impl.spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
    impl:onPostLoad(nil)
    bindDismantleHooks(impl)

    storeItemsByXml["xml/disc_harrow_dismantle.xml"] = { categoryName = "DISCHARROWS" }
    local discHarrow = makePlow({
        uniqueId = "imp_dismantle_disc_harrow",
        configFileName = "xml/disc_harrow_dismantle.xml",
        spec_plow = false,
        spec_cultivator = { useDeepMode = false },
        spec_speedRotatingParts = { speedRotatingParts = { { node = 1 } } },
        isServer = true,
        isClient = true,
        workshopMethods = methods
    })
    discHarrow.spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } }
    discHarrow.spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" }, { type = "hydraulicOut" } } }
    discHarrow:onPostLoad(nil)
    bindDismantleHooks(discHarrow)

    local aiStops, adStops = 0, 0
    local tractor = {
        isServer = true,
        isClient = true,
        spec_AdvancedDamageSystem = {
            effectRuntime = {},
            pendingSideNotifications = {},
            activeBreakdowns = {},
            debugEffects = {},
            resolvedEffectCache = {},
            effectRevision = 0
        },
        getIsADSExcluded = function() return false end,
        getIsAIActive = function() return true end,
        getAttachedImplements = function() return { { object = impl } } end,
        stopCurrentAIJob = function() aiStops = aiStops + 1 end,
        ad = { stateModule = { isActive = function() return true end } },
        stopAutoDrive = function() adStops = adStops + 1 end
    }
    impl.attacherVehicle = tractor
    impl.getRootVehicle = function() return tractor end
    discHarrow.attacherVehicle = tractor
    discHarrow.getRootVehicle = function() return tractor end

    local comps = impl.spec_AdvancedDamageSystemImplement.components
    local discComps = discHarrow.spec_AdvancedDamageSystemImplement.components
    local frameDef = ADS_Components.getComponentDefinition("implementFrame")
    local cylDef = ADS_Components.getComponentDefinition("implementHydraulicCylinders")
    local hoseDef = ADS_Components.getComponentDefinition("implementHydraulicHoses")
    local sharesDef = ADS_Components.getComponentDefinition("plowShares")
    local discsDef = ADS_Components.getComponentDefinition("harrowDiscs")
    local bearingsDef = ADS_Components.getComponentDefinition("implementToolBearings")
    check(comps.implementFrame ~= nil and comps.implementHydraulicCylinders ~= nil
        and comps.implementHydraulicHoses ~= nil and comps.plowShares ~= nil,
        "all tested plow components exist on hydraulic plow")
    check(discComps.harrowDiscs ~= nil and discComps.implementToolBearings ~= nil,
        "harrowDiscs and implementToolBearings exist on disc harrow")

    -- Baseline: everything installed -> all checks pass.
    local attachOk, attachWarn = impl:isAttachAllowed(1, tractor)
    equal(attachOk, true, "installed components allow attaching")
    equal(attachWarn, nil, "installed components give no attach warning")
    equal(impl:getAllowsLowering(), true, "installed components allow lowering")
    equal(impl:getIsFoldAllowed(1, false), true, "installed components allow folding")
    equal(impl:getIsPlowRotationAllowed(), true, "installed components allow plow rotation")
    equal(impl:getCanTogglePlowRotation(), true, "installed components allow toggle plow rotation")
    equal(impl:getIsMovingToolActive({}), true, "installed components keep moving tools active")
    equal(impl:getCanBeTurnedOn(), true, "installed components allow turn-on")
    equal(ADS_VehiclePerformance.getImplementHydraulicSpeedModifier(impl), 0, "installed hydraulic modifier is 0")
    local c0, a0 = impl:processPlowArea({ start = 1, width = 2, height = 3 }, 16)
    equal(c0, 11, "installed components allow soil work area")
    equal(a0, 22, "installed components preserve soil work totalArea")

    -- 12a) Dismantled implementFrame -> blocks attach, lower, work, turnOn, AI, and warns.
    comps.implementFrame.installed = false
    attachOk, attachWarn = impl:isAttachAllowed(1, tractor)
    equal(attachOk, false, "dismantled implementFrame blocks isAttachAllowed")
    equal(attachWarn, "ATTACH_BLOCKED:COMP:" .. frameDef.name,
        "dismantled implementFrame returns formatted attach warning")
    local superAttachCalled = false
    local infoAttachResult = ADS_VehiclePerformance.attachImplementFromInfoOverwrite(
        tractor,
        function() superAttachCalled = true; return true end,
        { attachable = impl }
    )
    equal(infoAttachResult, false, "dismantled implementFrame blocks attachImplementFromInfoOverwrite")
    equal(superAttachCalled, false, "attachImplementFromInfoOverwrite does not invoke superFunc")
    local lowerOk, lowerWarn = impl:getAllowsLowering()
    equal(lowerOk, false, "dismantled implementFrame also blocks lowering when attached")
    equal(lowerWarn, attachWarn, "dismantled implementFrame lowering returns attach warning")
    equal(impl:getCanBeTurnedOn(), false, "dismantled implementFrame blocks turn-on")
    equal(impl:getTurnedOnNotAllowedWarning(), attachWarn, "turn-on warning matches frame attach warning")
    local wc, wa = impl:processPlowArea({ start = 1, width = 2, height = 3 }, 16)
    equal(wc, 0, "dismantled implementFrame blocks soil work")
    equal(wa, 0, "dismantled implementFrame soil work returns 0 area")
    ADS_VehiclePerformance.syncDisableAiWorkers(tractor)
    equal(aiStops, 1, "dismantled implementFrame stops AIJob via tractor")
    equal(adStops, 1, "dismantled implementFrame stops AutoDrive via tractor")
    local warnKey, warnText = ADS_VehiclePerformance.getImplementWarningMessage(tractor)
    equal(warnKey, "dismantled:implementFrame", "getImplementWarningMessage dedup key identifies frame")
    equal(warnText, attachWarn, "getImplementWarningMessage returns formatted frame warning")
    comps.implementFrame.installed = true

    -- 12b) Dismantled implementHydraulicCylinders & Hoses -> allow attach, block all hydraulics + AI + work.
    for _, case in ipairs({
        { id = "implementHydraulicCylinders", label = cylDef.name },
        { id = "implementHydraulicHoses", label = hoseDef.name }
    }) do
        comps[case.id].installed = false
        local expectedHydWarn = "HYDRAULIC_BLOCKED:COMP:" .. case.label
        attachOk = impl:isAttachAllowed(1, tractor)
        equal(attachOk, true, case.id .. " dismantled still allows attaching")
        local foldOk, foldWarn = impl:getIsFoldAllowed(1, false)
        equal(foldOk, false, case.id .. " dismantled blocks folding")
        equal(foldWarn, expectedHydWarn, case.id .. " dismantled fold warning matches")
        local lOk, lWarn = impl:getAllowsLowering()
        equal(lOk, false, case.id .. " dismantled blocks lowering")
        equal(lWarn, expectedHydWarn, case.id .. " dismantled lower warning matches")
        equal(impl:getIsPlowRotationAllowed(), false, case.id .. " dismantled blocks plow rotation")
        equal(impl:getCanTogglePlowRotation(), false, case.id .. " dismantled blocks toggle plow rotation")
        equal(impl:getIsMovingToolActive({}), false, case.id .. " dismantled blocks cylindered moving tools")
        equal(ADS_VehiclePerformance.getImplementHydraulicSpeedModifier(impl), -1.0,
            case.id .. " dismantled stalls implement hydraulic speed modifier at -1.0")

        local beforeWarnCount = #blinkingWarnings
        local plowTurnSuperCalled = false
        ADS_VehiclePerformance.plowActionEventTurnOverwrite(impl, function() plowTurnSuperCalled = true end)
        equal(plowTurnSuperCalled, false, case.id .. " dismantled skips Plow.actionEventTurn superFunc")
        equal(#blinkingWarnings, beforeWarnCount + 1, case.id .. " dismantled shows blinking warning on plow turn")
        equal(blinkingWarnings[#blinkingWarnings].text, expectedHydWarn,
            case.id .. " dismantled plow turn shows hydraulic warning text")

        equal(impl:getCanBeTurnedOn(), false, case.id .. " dismantled blocks turn-on")
        local hydC, hydA = impl:processPlowArea({ start = 1, width = 2, height = 3 }, 16)
        equal(hydC, 0, case.id .. " dismantled blocks soil work")
        equal(hydA, 0, case.id .. " dismantled soil work returns 0 area")

        local beforeAi = aiStops
        ADS_VehiclePerformance.syncDisableAiWorkersForImplement(impl)
        equal(aiStops, beforeAi + 1, case.id .. " dismantled stops AI worker via syncDisableAiWorkersForImplement")

        local wKey, wText = ADS_VehiclePerformance.getImplementWarningMessage(tractor)
        equal(wKey, "dismantled:" .. case.id, case.id .. " dismantled warning key")
        equal(wText, expectedHydWarn, case.id .. " dismantled warning text")
        comps[case.id].installed = true
    end

    -- 12c) Dismantled working tools (plowShares, harrowDiscs) & bearings -> allow attach & hydraulics, block soil work & turn-on + AI.
    for _, case in ipairs({
        { target = impl, comps = comps, id = "plowShares", label = sharesDef.name },
        { target = discHarrow, comps = discComps, id = "harrowDiscs", label = discsDef.name },
        { target = discHarrow, comps = discComps, id = "implementToolBearings", label = bearingsDef.name }
    }) do
        local targetImpl = case.target
        tractor.getAttachedImplements = function() return { { object = targetImpl } } end
        case.comps[case.id].installed = false
        local expectedWorkWarn = "WORK_BLOCKED:COMP:" .. case.label
        equal(targetImpl:isAttachAllowed(1, tractor), true, case.id .. " dismantled allows attaching")
        equal(targetImpl:getIsFoldAllowed(1, false), true, case.id .. " dismantled still allows folding")
        equal(targetImpl:getAllowsLowering(), true, case.id .. " dismantled still allows lowering/lifting")
        equal(targetImpl:getIsMovingToolActive({}), true, case.id .. " dismantled still allows moving tools")
        equal(ADS_VehiclePerformance.getImplementHydraulicSpeedModifier(targetImpl), 0,
            case.id .. " dismantled does not stall hydraulic speed")

        local tc, ta = targetImpl:processPlowArea({ start = 1, width = 2, height = 3 }, 16)
        equal(tc, 0, case.id .. " dismantled blocks soil work")
        equal(ta, 0, case.id .. " dismantled soil work returns 0 area")
        equal(targetImpl:getCanBeTurnedOn(), false, case.id .. " dismantled blocks turn-on")
        equal(targetImpl:getTurnedOnNotAllowedWarning(), expectedWorkWarn,
            case.id .. " dismantled turn-on warning explains missing tool/bearing")

        local beforeAi = aiStops
        ADS_VehiclePerformance.syncDisableAiWorkers(tractor)
        equal(aiStops, beforeAi + 1, case.id .. " dismantled stops AI worker")

        local wKey, wText = ADS_VehiclePerformance.getImplementWarningMessage(tractor)
        equal(wKey, "dismantled:" .. case.id, case.id .. " dismantled warning key")
        equal(wText, expectedWorkWarn, case.id .. " dismantled warning text")
        case.comps[case.id].installed = true
    end
    tractor.getAttachedImplements = function() return { { object = impl } } end

    -- 12d) Unsupported trailer & player-excluded implement bypass all dismantled restrictions cleanly.
    local trailer = makePlow({
        uniqueId = "imp_dismantle_ignored_trailer",
        configFileName = "xml/hyd_trailer.xml",
        spec_plow = false,
        isServer = true,
        isClient = true
    })
    trailer.spec_trailer = { tipSides = { { animationName = "tip" } } }
    trailer.spec_foldable = { hasFoldingParts = true, foldingParts = { { animationName = "fold" } } }
    trailer:onPostLoad(nil)
    bindDismantleHooks(trailer)
    trailer.spec_AdvancedDamageSystemImplement.components = {
        implementFrame = { installed = false },
        implementHydraulicCylinders = { installed = false }
    }
    equal(trailer:isAttachAllowed(1, tractor), true, "unsupported trailer bypasses isAttachAllowed")
    equal(trailer:getAllowsLowering(), true, "unsupported trailer bypasses getAllowsLowering")
    equal(trailer:getIsFoldAllowed(1, false), true, "unsupported trailer bypasses getIsFoldAllowed")
    equal(ADS_VehiclePerformance.getImplementHydraulicSpeedModifier(trailer), 0,
        "unsupported trailer bypasses hydraulic speed stall")
    local trC, trA = trailer:processPlowArea({ start = 1, width = 2, height = 3 }, 16)
    equal(trC, 11, "unsupported trailer bypasses soil work block")
    equal(trA, 22, "unsupported trailer preserves area return")

    AIMessageErrorVehicleBroken = savedAiMessage
    g_i18n = savedI18n
    AdvancedDamageSystem.getWarningMessagesEnabled = savedGetWarnEnabled
    g_currentMission.showBlinkingWarning = savedShowWarning
end

-- ==========================================================
-- 13. SEED OPENERS WEAR EFFECTS, FAILURE & SOWING WORK AREA
-- ==========================================================
do
    workArea.type = WorkAreaType.SOWINGMACHINE
    local registeredOverwrites = {}
    local savedRegisterOverwritten = SpecializationUtil.registerOverwrittenFunction
    SpecializationUtil.registerOverwrittenFunction = function(_, name, fn)
        registeredOverwrites[name] = fn
    end
    AdvancedDamageSystemImplement.registerOverwrittenFunctions({})
    SpecializationUtil.registerOverwrittenFunction = savedRegisterOverwritten
    equal(registeredOverwrites.processSowingMachineArea, AdvancedDamageSystemImplement.processSoilWorkArea,
        "processSowingMachineArea is overwritten with processSoilWorkArea")

    storeItemsByXml["xml/test_seeder.xml"] = { categoryName = "SEEDERS" }
    local seeder = makePlow({
        uniqueId = "seeder_openers_test",
        configFileName = "xml/test_seeder.xml",
        spec_plow = false,
        isServer = true,
        isClient = true
    })
    seeder.spec_sowingMachine = { needsActivation = true }
    seeder.spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    seeder:onPostLoad(nil)
    seeder.processSowingMachineArea = Utils.overwrittenFunction(
        function(_, area, _)
            local sx = getWorldTranslation(area.start)
            local wx = getWorldTranslation(area.width)
            return math.abs(wx - sx), math.abs(wx - sx)
        end,
        AdvancedDamageSystemImplement.processSoilWorkArea
    )

    -- 13a) Wear effects activate at <=40% / <=20% resource and reach full values at 0% resource.
    local openersState = ADS_Components.getComponentState(seeder, "seedOpeners")
    check(openersState ~= nil, "seeder has seedOpeners state")
    openersState.resource = 0.50
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
        "seedOpeners draft wear effect inactive at 50% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        "seedOpeners speed wear effect inactive at 50% resource")

    openersState.resource = 0.0
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    near(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.25,
        "seedOpeners wear reaches +0.25 draft force at 0% resource")
    near(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.20,
        "seedOpeners wear reaches -0.20 speed limit at 0% resource")

    -- 13b) SEED_OPENERS_FAILURE progression, skip on processSowingMachineArea, and disc/tine inspection findings.
    openersState.resource = 1.0
    local failureDef = ADS_VehiclePerformance.ConditionRegistry.SEED_OPENERS_FAILURE
    check(failureDef ~= nil, "SEED_OPENERS_FAILURE registered in ConditionRegistry")
    equal(failureDef.componentId, "seedOpeners", "SEED_OPENERS_FAILURE maps to seedOpeners")
    equal(failureDef.applicability, "implementSeeder", "SEED_OPENERS_FAILURE applicability is implementSeeder")

    check(seeder:addBreakdown("SEED_OPENERS_FAILURE", { breakdownProgress = 0.40 }),
        "can activate SEED_OPENERS_FAILURE on seeder")
    local failSkip = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    check(failSkip ~= nil and failSkip.value > 0.15 and failSkip.value < 0.45,
        "SEED_OPENERS_FAILURE resolves strip skip at progress 0.40")
    equal(failSkip.metadata.mode, 0, "SEED_OPENERS_FAILURE stage 1 uses strip skip mode=0")
    near(failSkip.metadata.pos, 0.30, "SEED_OPENERS_FAILURE skip pos=0.30")
    local sc, sa = seeder:processSowingMachineArea(workArea, 16)
    near(sc, (1.0 - failSkip.value) * 4.0, "processSowingMachineArea skips damaged strip width")
    near(sa, (1.0 - failSkip.value) * 4.0, "processSowingMachineArea returns reduced total area")

    -- Disc vs tine opener finding variant
    seeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.opener = "disc"
    local discFindings = ADS_ServicePoints.getVisualFindings(seeder)
    equal(discFindings[1].textKey, "ads_inspection_finding_seed_openers_damaged",
        "disc seeder reports disc opener finding")
    seeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.opener = "tine"
    local tineFindings = ADS_ServicePoints.getVisualFindings(seeder)
    equal(tineFindings[1].textKey, "ads_inspection_finding_seed_openers_tines_damaged",
        "tine seeder reports tine opener finding")

    -- Progress 1.00 stops sowing completely
    checkWorkerAtFullFailure(seeder, "SEED_OPENERS_FAILURE")
    local fullC, fullA = seeder:processSowingMachineArea(workArea, 16)
    equal(fullC, 0, "SEED_OPENERS_FAILURE at 1.00 produces 0 sown area")
    equal(fullA, 0, "SEED_OPENERS_FAILURE at 1.00 produces 0 total area")
    seeder:removeBreakdown("SEED_OPENERS_FAILURE")

    -- 13c) Dismantled seedOpeners blocks processSowingMachineArea and turn-on.
    openersState.installed = false
    local dc, da = seeder:processSowingMachineArea(workArea, 16)
    equal(dc, 0, "dismantled seedOpeners blocks processSowingMachineArea")
    equal(da, 0, "dismantled seedOpeners returns 0 area")
    local warnText, warnComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(seeder)
    equal(warnComp, "seedOpeners", "dismantled work warning identifies seedOpeners")
    check(warnText ~= nil, "dismantled seedOpeners returns warning text")
    openersState.installed = true

    -- ==========================================================
    -- 14. SEED ROW UNITS WEAR EFFECTS & FAILURE
    -- ==========================================================
    local rowUnitsState = ADS_Components.getComponentState(seeder, "seedRowUnits")
    check(rowUnitsState ~= nil, "seeder has seedRowUnits state")

    -- 14a) Wear effects thresholds: inactive at 35% resource (progress 0.65), speed+draft at 20%, bounce skip at 0%.
    rowUnitsState.resource = 0.35
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        "seedRowUnits speed wear inactive at 35% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
        "seedRowUnits draft wear inactive at 35% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedRowUnits skip wear inactive at 35% resource")

    rowUnitsState.resource = 0.20
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER") ~= nil,
        "seedRowUnits speed wear active at 20% resource")
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER") ~= nil,
        "seedRowUnits draft wear active at 20% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedRowUnits bounce skip wear still inactive at 20% resource")

    rowUnitsState.resource = 0.0
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    near(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.25,
        "seedRowUnits wear reaches -0.25 speed limit at 0% resource")
    near(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.15,
        "seedRowUnits wear reaches +0.15 draft force at 0% resource")
    local rowWearSkip = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    check(rowWearSkip ~= nil, "seedRowUnits bounce skip wear active at 0% resource")
    near(rowWearSkip.value, 0.25, "seedRowUnits wear bounce skip reaches 0.25 at 0% resource")
    equal(rowWearSkip.metadata.mode, 1, "seedRowUnits wear bounce skip uses mode=1")
    equal(rowWearSkip.metadata.period, 2400, "seedRowUnits wear bounce skip period=2400")
    equal(rowWearSkip.metadata.duration, 300, "seedRowUnits wear bounce skip duration=300")

    -- 14b) SEED_ROW_UNITS_FAILURE progression and finding
    rowUnitsState.resource = 1.0
    local rowFailDef = ADS_VehiclePerformance.ConditionRegistry.SEED_ROW_UNITS_FAILURE
    check(rowFailDef ~= nil, "SEED_ROW_UNITS_FAILURE registered in ConditionRegistry")
    equal(rowFailDef.componentId, "seedRowUnits", "SEED_ROW_UNITS_FAILURE maps to seedRowUnits")
    equal(rowFailDef.applicability, "implementSeeder", "SEED_ROW_UNITS_FAILURE applicability is implementSeeder")

    check(seeder:addBreakdown("SEED_ROW_UNITS_FAILURE", { breakdownProgress = 0.30 }),
        "can activate SEED_ROW_UNITS_FAILURE on seeder")
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value < -0.10,
        "SEED_ROW_UNITS_FAILURE slows work speed at progress 0.30")
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value > 0.05,
        "SEED_ROW_UNITS_FAILURE raises draft force at progress 0.30")
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_SIDE_PULL").value < 0,
        "SEED_ROW_UNITS_FAILURE pulls slightly left at progress 0.30")
    local rowSkip1 = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    check(rowSkip1 ~= nil and rowSkip1.value > 0.15 and rowSkip1.value < 0.50,
        "SEED_ROW_UNITS_FAILURE stage 1 bounce skip value at 0.30")
    equal(rowSkip1.metadata.mode, 1, "SEED_ROW_UNITS_FAILURE stage 1 uses mode=1 bounce")
    equal(rowSkip1.metadata.period, 1900, "SEED_ROW_UNITS_FAILURE stage 1 period=1900")
    equal(rowSkip1.metadata.duration, 450, "SEED_ROW_UNITS_FAILURE stage 1 duration=450")

    local rowFindings = ADS_ServicePoints.getVisualFindings(seeder)
    equal(rowFindings[1].textKey, "ads_inspection_finding_seed_row_units_damaged",
        "SEED_ROW_UNITS_FAILURE exposes row units inspection finding at 0.30")

    seeder:setBreakdownProgress("SEED_ROW_UNITS_FAILURE", 0.70)
    local rowSkip2 = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    equal(rowSkip2.metadata.mode, 2, "SEED_ROW_UNITS_FAILURE stage 2 switches to combined mode=2 at 0.70")
    near(rowSkip2.metadata.pos, 0.70, "SEED_ROW_UNITS_FAILURE stage 2 pos=0.70")

    checkWorkerAtFullFailure(seeder, "SEED_ROW_UNITS_FAILURE")
    local rowFullC, rowFullA = seeder:processSowingMachineArea(workArea, 16)
    equal(rowFullC, 0, "SEED_ROW_UNITS_FAILURE at 1.00 produces 0 sown area")
    equal(rowFullA, 0, "SEED_ROW_UNITS_FAILURE at 1.00 produces 0 total area")
    seeder:removeBreakdown("SEED_ROW_UNITS_FAILURE")

    -- 14c) Dismantled seedRowUnits blocks processSowingMachineArea
    rowUnitsState.installed = false
    local rdc, rda = seeder:processSowingMachineArea(workArea, 16)
    equal(rdc, 0, "dismantled seedRowUnits blocks processSowingMachineArea")
    equal(rda, 0, "dismantled seedRowUnits returns 0 area")
    local rWarnText, rWarnComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(seeder)
    equal(rWarnComp, "seedRowUnits", "dismantled work warning identifies seedRowUnits")
    check(rWarnText ~= nil, "dismantled seedRowUnits returns warning text")
    rowUnitsState.installed = true

    -- ==========================================================
    -- 15. IMPLEMENT_SEED_USAGE_MODIFIER & SEED METER
    -- ==========================================================
    local seedUsageDef = ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_SEED_USAGE_MODIFIER
    check(seedUsageDef ~= nil, "IMPLEMENT_SEED_USAGE_MODIFIER registered in EffectRegistry")
    equal(seedUsageDef.domain, "implement", "IMPLEMENT_SEED_USAGE_MODIFIER domain is 'implement'")
    check(seedUsageDef.registryId ~= nil and seedUsageDef.registryId > 300,
        "IMPLEMENT_SEED_USAGE_MODIFIER has appended registryId > 300")
    local resolvedUsageName, resolvedUsageDef = ADS_VehiclePerformance.getEffectDefinition(seedUsageDef.registryId)
    equal(resolvedUsageName, "IMPLEMENT_SEED_USAGE_MODIFIER", "IMPLEMENT_SEED_USAGE_MODIFIER resolves by registryId")
    equal(resolvedUsageDef, seedUsageDef, "IMPLEMENT_SEED_USAGE_MODIFIER definition matches lookup")

    -- 15a) Debug effect scales seedUsageScale cleanly and restores base value on removal / exclusion
    seeder.spec_sowingMachine.seedUsageScale = 1.2
    seeder.spec_AdvancedDamageSystemImplement.baseSeedUsageScale = nil
    check(ADS_VehiclePerformance.setDebugEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER", { value = 0.50 }),
        "can apply IMPLEMENT_SEED_USAGE_MODIFIER debug effect")
    seeder:processSowingMachineArea(workArea, 16)
    near(seeder.spec_sowingMachine.seedUsageScale, 1.8,
        "IMPLEMENT_SEED_USAGE_MODIFIER=0.50 scales seedUsageScale 1.2 -> 1.8")
    local usageRt = ADS_VehiclePerformance.getEffectRuntime(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER")
    check(usageRt ~= nil and usageRt.active == true, "IMPLEMENT_SEED_USAGE_MODIFIER runtime active=true")
    near(usageRt.baseScale, 1.2, "seedUsage runtime preserves baseScale=1.2")
    near(usageRt.appliedScale, 1.8, "seedUsage runtime tracks appliedScale=1.8")
    near(usageRt.multiplier, 1.5, "seedUsage runtime tracks multiplier=1.5")

    ADS_VehiclePerformance.removeDebugEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER")
    seeder:processSowingMachineArea(workArea, 16)
    near(seeder.spec_sowingMachine.seedUsageScale, 1.2,
        "removing IMPLEMENT_SEED_USAGE_MODIFIER restores base seedUsageScale=1.2")
    equal(ADS_VehiclePerformance.getEffectRuntime(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER"), nil,
        "removing IMPLEMENT_SEED_USAGE_MODIFIER clears effectRuntime")

    -- 15b) seedMeter wear effects
    local meterState = ADS_Components.getComponentState(seeder, "seedMeter")
    check(meterState ~= nil, "seeder has seedMeter state")
    meterState.resource = 0.50
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER"), nil,
        "seedMeter seedUsage wear inactive at 50% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedMeter skip wear inactive at 50% resource")

    meterState.resource = 0.25
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER") ~= nil,
        "seedMeter seedUsage wear active at 25% resource")
    equal(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedMeter bounce skip still inactive at 25% resource")

    meterState.resource = 0.0
    ADS_VehiclePerformance.invalidateResolvedEffects(seeder)
    near(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER").value, 0.45,
        "seedMeter wear reaches +0.45 seedUsage at 0% resource")
    local meterWearSkip = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    check(meterWearSkip ~= nil, "seedMeter bounce skip active at 0% resource")
    near(meterWearSkip.value, 0.18, "seedMeter bounce skip reaches 0.18 at 0% resource")
    equal(meterWearSkip.metadata.mode, 1, "seedMeter wear bounce skip uses mode=1")
    equal(meterWearSkip.metadata.period, 2600, "seedMeter wear bounce skip period=2600")
    equal(meterWearSkip.metadata.duration, 280, "seedMeter wear bounce skip duration=280")

    -- 15c) SEED_METER_FAILURE progression, terminal AI stop, and inspection finding
    meterState.resource = 1.0
    local meterFailDef = ADS_VehiclePerformance.ConditionRegistry.SEED_METER_FAILURE
    check(meterFailDef ~= nil, "SEED_METER_FAILURE registered in ConditionRegistry")
    equal(meterFailDef.componentId, "seedMeter", "SEED_METER_FAILURE maps to seedMeter")
    equal(meterFailDef.applicability, "seedMeter", "SEED_METER_FAILURE applicability is seedMeter")

    check(seeder:addBreakdown("SEED_METER_FAILURE", { breakdownProgress = 0.30 }),
        "can activate SEED_METER_FAILURE on seeder")
    check(ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_SEED_USAGE_MODIFIER").value > 0.15,
        "SEED_METER_FAILURE raises seedUsage at 0.30")
    seeder:processSowingMachineArea(workArea, 16)
    check(seeder.spec_sowingMachine.seedUsageScale > 1.2 * 1.15,
        "SEED_METER_FAILURE increases spec_sowingMachine.seedUsageScale in work")
    local meterSkip1 = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    equal(meterSkip1.metadata.mode, 1, "SEED_METER_FAILURE stage 1 uses mode=1")
    equal(meterSkip1.metadata.period, 1700, "SEED_METER_FAILURE stage 1 period=1700")
    equal(meterSkip1.metadata.duration, 450, "SEED_METER_FAILURE stage 1 duration=450")

    local meterFindings = ADS_ServicePoints.getVisualFindings(seeder)
    equal(meterFindings[1].textKey, "ads_inspection_finding_seed_meter_damaged",
        "SEED_METER_FAILURE exposes seed meter finding at 0.30")

    seeder:setBreakdownProgress("SEED_METER_FAILURE", 0.70)
    local meterSkip2 = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    equal(meterSkip2.metadata.mode, 2, "SEED_METER_FAILURE stage 2 uses combined mode=2 at 0.70")
    near(meterSkip2.metadata.pos, 0.45, "SEED_METER_FAILURE stage 2 pos=0.45")

    seeder:setBreakdownProgress("SEED_METER_FAILURE", 1.00)
    local meterSkip3 = ADS_VehiclePerformance.resolveEffect(seeder, "IMPLEMENT_WORK_AREA_SKIP")
    near(meterSkip3.value, 1.0, "SEED_METER_FAILURE terminal skip=1.0")
    equal(meterSkip3.metadata.disableAi, true, "SEED_METER_FAILURE terminal sets disableAi=true")
    equal(meterSkip3.metadata.message, "ads_breakdowns_seed_meter_jammed_message",
        "SEED_METER_FAILURE terminal exposes jammed message")
    local mc, ma = seeder:processSowingMachineArea(workArea, 16)
    equal(mc, 0, "SEED_METER_FAILURE at 1.00 produces 0 sown area")
    equal(ma, 0, "SEED_METER_FAILURE at 1.00 produces 0 total area")
    seeder:removeBreakdown("SEED_METER_FAILURE")
    seeder:processSowingMachineArea(workArea, 16)
    near(seeder.spec_sowingMachine.seedUsageScale, 1.2,
        "removing SEED_METER_FAILURE restores base seedUsageScale=1.2")

    -- 15d) Dismantled seedMeter blocks processSowingMachineArea
    meterState.installed = false
    local mdc, mda = seeder:processSowingMachineArea(workArea, 16)
    equal(mdc, 0, "dismantled seedMeter blocks processSowingMachineArea")
    equal(mda, 0, "dismantled seedMeter returns 0 area")
    local mWarnText, mWarnComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(seeder)
    equal(mWarnComp, "seedMeter", "dismantled work warning identifies seedMeter")
    check(mWarnText ~= nil, "dismantled seedMeter returns warning text")
    meterState.installed = true
end

-- ==========================================================
-- 16. SEED METER DRIVES (MECHANICAL, ELECTRIC, HYDRAULIC)
-- ==========================================================
local function runSeedMeterDrivesTest()
    local meterCondDef = ADS_VehiclePerformance.getConditionDefinition("SEED_METER_FAILURE")
    local driveSpecs = {
        {
            compId = "seedMechanicalMeterDrive",
            driveMode = "mechanical",
            failureId = "SEED_MECHANICAL_METER_DRIVE_FAILURE",
            offset = 1,
            wearStartResource = 0.25,
            wearMinSpeed = -0.05,
            wearMaxSpeed = -0.25,
            expectedSkipStage = { progress = 0.20, mode = 1, period = 1500, duration = 550 },
            expectedFinding = "ads_inspection_finding_seed_mechanical_meter_drive_damaged",
            expectedMessage = "ads_breakdowns_seed_mechanical_meter_drive_broken_message",
            otherFailures = { "SEED_ELECTRIC_METER_DRIVE_FAILURE", "SEED_HYDRAULIC_METER_DRIVE_FAILURE" }
        },
        {
            compId = "seedElectricMeterDrive",
            driveMode = "electric",
            failureId = "SEED_ELECTRIC_METER_DRIVE_FAILURE",
            offset = 2,
            wearStartResource = 0.25,
            wearMinSpeed = -0.05,
            wearMaxSpeed = -0.22,
            expectedSkipStage = { progress = 0.30, mode = 0, pos = 0.65 },
            expectedCombStage = { progress = 0.70, mode = 2, pos = 0.65, period = 1500, duration = 700 },
            expectedFinding = "ads_inspection_finding_seed_electric_meter_drive_damaged",
            expectedMessage = "ads_breakdowns_seed_electric_meter_drive_failed_message",
            otherFailures = { "SEED_MECHANICAL_METER_DRIVE_FAILURE", "SEED_HYDRAULIC_METER_DRIVE_FAILURE" }
        },
        {
            compId = "seedHydraulicMeterDrive",
            driveMode = "hydraulic",
            failureId = "SEED_HYDRAULIC_METER_DRIVE_FAILURE",
            offset = 3,
            wearStartResource = 0.30,
            wearMinSpeed = -0.05,
            wearMaxSpeed = -0.25,
            expectedSkipStage = { progress = 0.30, mode = 1, period = 1600, duration = 550 },
            expectedFinding = "ads_inspection_finding_seed_hydraulic_meter_drive_damaged",
            expectedMessage = "ads_breakdowns_seed_hydraulic_meter_drive_failed_message",
            expectLeak = true,
            otherFailures = { "SEED_MECHANICAL_METER_DRIVE_FAILURE", "SEED_ELECTRIC_METER_DRIVE_FAILURE" }
        }
    }

    for _, ds in ipairs(driveSpecs) do
        local fDef = ADS_VehiclePerformance.getConditionDefinition(ds.failureId)
        check(fDef ~= nil, ds.failureId .. " registered in ConditionRegistry")
        equal(fDef.registryId, meterCondDef.registryId + ds.offset, ds.failureId .. " registryId appended in order")
        equal(fDef.componentId, ds.compId, ds.failureId .. " maps to " .. ds.compId)
        equal(fDef.applicability, ds.compId, ds.failureId .. " applicability is " .. ds.compId)
        equal(ADS_VehiclePerformance.isFailureRandomlyTriggerable(ds.failureId), true,
            ds.failureId .. " is stress-triggerable")

        local driveSeeder = makePlow({
            uniqueId = "seeder_drive_" .. ds.driveMode,
            configFileName = "xml/test_seeder.xml",
            spec_plow = false,
            isServer = true,
            isClient = true
        })
        driveSeeder.spec_sowingMachine = { needsActivation = true }
        driveSeeder.spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
        driveSeeder:onPostLoad(nil)
        driveSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.meterDrive = ds.driveMode
        ADS_Components.reconcileInstalledComponents(driveSeeder)
        driveSeeder.processSowingMachineArea = Utils.overwrittenFunction(
            function(_, area, _)
                local sx = getWorldTranslation(area.start)
                local wx = getWorldTranslation(area.width)
                return math.abs(wx - sx), math.abs(wx - sx)
            end,
            AdvancedDamageSystemImplement.processSoilWorkArea
        )

        -- Cross-type drive failures must be rejected
        for _, otherFail in ipairs(ds.otherFailures) do
            equal(driveSeeder:addBreakdown(otherFail, { breakdownProgress = 0.50 }), false,
                ds.driveMode .. " drill rejects " .. otherFail)
        end

        local driveState = ADS_Components.getComponentState(driveSeeder, ds.compId)
        check(driveState ~= nil, ds.driveMode .. " seeder has " .. ds.compId)

        -- Wear effects: speed limit only, strictly NO IMPLEMENT_WORK_AREA_SKIP in wear
        driveState.resource = ds.wearStartResource + 0.05
        ADS_VehiclePerformance.invalidateResolvedEffects(driveSeeder)
        equal(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
            ds.compId .. " wear skip inactive above threshold")
        equal(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
            ds.compId .. " wear speed inactive above threshold")

        driveState.resource = ds.wearStartResource
        ADS_VehiclePerformance.invalidateResolvedEffects(driveSeeder)
        near(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value,
            ds.wearMinSpeed, ds.compId .. " wear speed starts at threshold")

        driveState.resource = 0.0
        ADS_VehiclePerformance.invalidateResolvedEffects(driveSeeder)
        near(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value,
            ds.wearMaxSpeed, ds.compId .. " wear speed reaches max at 0% resource")
        equal(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
            ds.compId .. " wear has NO IMPLEMENT_WORK_AREA_SKIP even at 0% resource")

        -- Failure progression
        driveState.resource = 1.0
        ADS_VehiclePerformance.invalidateResolvedEffects(driveSeeder)
        check(driveSeeder:addBreakdown(ds.failureId, { breakdownProgress = ds.expectedSkipStage.progress }),
            "can activate " .. ds.failureId)
        local skip1 = ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_AREA_SKIP")
        check(skip1 ~= nil and skip1.value > 0, ds.failureId .. " activates skip in breakdown")
        equal(skip1.metadata.mode, ds.expectedSkipStage.mode, ds.failureId .. " skip stage mode matches")
        if ds.expectedSkipStage.pos ~= nil then
            near(skip1.metadata.pos, ds.expectedSkipStage.pos, ds.failureId .. " skip stage pos matches")
        end
        if ds.expectedSkipStage.period ~= nil then
            equal(skip1.metadata.period, ds.expectedSkipStage.period, ds.failureId .. " skip stage period matches")
            equal(skip1.metadata.duration, ds.expectedSkipStage.duration, ds.failureId .. " skip stage duration matches")
        end

        local driveFindings = ADS_ServicePoints.getVisualFindings(driveSeeder)
        equal(#driveFindings, 1, ds.failureId .. " exposes inspection finding at stage 1")
        equal(driveFindings[1].textKey, ds.expectedFinding, ds.failureId .. " finding text matches")

        if ds.expectLeak then
            local leak = ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
            check(leak ~= nil and leak.value >= 3.0, ds.failureId .. " applies hydraulic oil leak rate")
        else
            equal(ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), nil,
                ds.failureId .. " does not emit hydraulic leak")
        end

        if ds.expectedCombStage ~= nil then
            driveSeeder:setBreakdownProgress(ds.failureId, ds.expectedCombStage.progress)
            local skip2 = ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_AREA_SKIP")
            equal(skip2.metadata.mode, ds.expectedCombStage.mode, ds.failureId .. " stage 2 mode matches")
            near(skip2.metadata.pos, ds.expectedCombStage.pos, ds.failureId .. " stage 2 pos matches")
        end

        -- Terminal breakdown stops sowing & AI
        driveSeeder:setBreakdownProgress(ds.failureId, 1.00)
        local skipTerm = ADS_VehiclePerformance.resolveEffect(driveSeeder, "IMPLEMENT_WORK_AREA_SKIP")
        near(skipTerm.value, 1.0, ds.failureId .. " terminal skip=1.0")
        equal(skipTerm.metadata.disableAi, true, ds.failureId .. " terminal sets disableAi=true")
        equal(skipTerm.metadata.message, ds.expectedMessage, ds.failureId .. " terminal exposes breakdown message")
        local dc, da = driveSeeder:processSowingMachineArea(workArea, 16)
        equal(dc, 0, ds.failureId .. " terminal produces 0 sown area")
        equal(da, 0, ds.failureId .. " terminal produces 0 total area")
        driveSeeder:removeBreakdown(ds.failureId)

        -- Dismantled drive blocks work
        driveState.installed = false
        local bdc, bda = driveSeeder:processSowingMachineArea(workArea, 16)
        equal(bdc, 0, "dismantled " .. ds.compId .. " blocks processSowingMachineArea")
        equal(bda, 0, "dismantled " .. ds.compId .. " returns 0 area")
        local wText, wComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(driveSeeder)
        equal(wComp, ds.compId, "dismantled work warning identifies " .. ds.compId)
        check(wText ~= nil, "dismantled " .. ds.compId .. " returns warning text")
        driveState.installed = true
    end
end
runSeedMeterDrivesTest()

-- ==========================================================
-- 17. SEED FANS (MECHANICAL AND HYDRAULIC)
-- ==========================================================
local function runSeedFansTest()
    local hydDriveDef = ADS_VehiclePerformance.getConditionDefinition("SEED_HYDRAULIC_METER_DRIVE_FAILURE")
    local fanSpecs = {
        {
            compId = "seedMechanicalFan",
            fanDrive = "mechanical",
            failureId = "SEED_MECHANICAL_FAN_FAILURE",
            offset = 1,
            wearStartResource = 0.30,
            wearMinDraft = 0.04,
            wearMaxDraft = 0.20,
            wearMinSpeed = -0.05,
            wearMaxSpeed = -0.22,
            expectDraftInFailure = true,
            expectLeak = false,
            expectedFinding = "ads_inspection_finding_seed_mechanical_fan_damaged",
            expectedMessage = "ads_breakdowns_seed_mechanical_fan_failed_message",
            otherFailure = "SEED_HYDRAULIC_FAN_FAILURE"
        },
        {
            compId = "seedHydraulicFan",
            fanDrive = "hydraulic",
            failureId = "SEED_HYDRAULIC_FAN_FAILURE",
            offset = 2,
            wearStartResource = 0.30,
            wearMinSpeed = -0.05,
            wearMaxSpeed = -0.25,
            expectDraftInFailure = false,
            expectLeak = true,
            expectedFinding = "ads_inspection_finding_seed_hydraulic_fan_damaged",
            expectedMessage = "ads_breakdowns_seed_hydraulic_fan_failed_message",
            otherFailure = "SEED_MECHANICAL_FAN_FAILURE"
        }
    }

    for _, fs in ipairs(fanSpecs) do
        local fDef = ADS_VehiclePerformance.getConditionDefinition(fs.failureId)
        check(fDef ~= nil, fs.failureId .. " registered in ConditionRegistry")
        equal(fDef.registryId, hydDriveDef.registryId + fs.offset, fs.failureId .. " registryId appended in order")
        equal(fDef.componentId, fs.compId, fs.failureId .. " maps to " .. fs.compId)
        equal(fDef.applicability, fs.compId, fs.failureId .. " applicability is " .. fs.compId)
        equal(ADS_VehiclePerformance.isFailureRandomlyTriggerable(fs.failureId), true,
            fs.failureId .. " is stress-triggerable")

        local fanSeeder = makePlow({
            uniqueId = "seeder_fan_" .. fs.fanDrive,
            configFileName = "xml/test_seeder.xml",
            spec_plow = false,
            isServer = true,
            isClient = true
        })
        fanSeeder.spec_sowingMachine = { needsActivation = true }
        fanSeeder.spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
        fanSeeder:onPostLoad(nil)
        fanSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.delivery = "pneumatic"
        fanSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.fanDrive = fs.fanDrive
        ADS_Components.reconcileInstalledComponents(fanSeeder)
        fanSeeder.processSowingMachineArea = Utils.overwrittenFunction(
            function(_, area, _)
                local sx = getWorldTranslation(area.start)
                local wx = getWorldTranslation(area.width)
                return math.abs(wx - sx), math.abs(wx - sx)
            end,
            AdvancedDamageSystemImplement.processSoilWorkArea
        )

        equal(fanSeeder:addBreakdown(fs.otherFailure, { breakdownProgress = 0.50 }), false,
            fs.fanDrive .. " fan rejects " .. fs.otherFailure)

        local fanState = ADS_Components.getComponentState(fanSeeder, fs.compId)
        check(fanState ~= nil, fs.fanDrive .. " seeder has " .. fs.compId)

        -- Wear effects: no skip in wear
        fanState.resource = fs.wearStartResource + 0.05
        ADS_VehiclePerformance.invalidateResolvedEffects(fanSeeder)
        equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
            fs.compId .. " wear speed inactive above threshold")
        equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
            fs.compId .. " wear draft inactive above threshold")
        equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
            fs.compId .. " wear skip inactive above threshold")

        fanState.resource = fs.wearStartResource
        ADS_VehiclePerformance.invalidateResolvedEffects(fanSeeder)
        near(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value,
            fs.wearMinSpeed, fs.compId .. " wear speed starts at threshold")
        if fs.wearMinDraft ~= nil then
            near(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value,
                fs.wearMinDraft, fs.compId .. " wear draft starts at threshold")
        end

        fanState.resource = 0.0
        ADS_VehiclePerformance.invalidateResolvedEffects(fanSeeder)
        near(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value,
            fs.wearMaxSpeed, fs.compId .. " wear speed reaches max at 0% resource")
        if fs.wearMaxDraft ~= nil then
            near(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value,
                fs.wearMaxDraft, fs.compId .. " wear draft reaches max at 0% resource")
        else
            equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
                fs.compId .. " hydraulic fan wear does not add draft force")
        end
        equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
            fs.compId .. " wear has NO IMPLEMENT_WORK_AREA_SKIP at 0% resource")

        -- Failure progression
        fanState.resource = 1.0
        ADS_VehiclePerformance.invalidateResolvedEffects(fanSeeder)
        check(fanSeeder:addBreakdown(fs.failureId, { breakdownProgress = 0.30 }),
            "can activate " .. fs.failureId)

        local skip1 = ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_AREA_SKIP")
        check(skip1 ~= nil and skip1.value > 0, fs.failureId .. " stage 1 skip active at 0.30")
        equal(skip1.metadata.mode, 0, fs.failureId .. " stage 1 mode=0")
        near(skip1.metadata.pos, 0.80, fs.failureId .. " stage 1 pos=0.80")

        if fs.expectDraftInFailure then
            local draft = ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER")
            check(draft ~= nil and draft.value > 0.10, fs.failureId .. " adds PTO/draft load")
        else
            equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil,
                fs.failureId .. " does not add draft load")
        end

        if fs.expectLeak then
            local leak = ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_HYDRAULIC_LEAK_RATE")
            check(leak ~= nil and leak.value >= 4.0, fs.failureId .. " applies hydraulic oil leak rate")
        else
            equal(ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), nil,
                fs.failureId .. " does not emit hydraulic leak")
        end

        local fanFindings = ADS_ServicePoints.getVisualFindings(fanSeeder)
        equal(#fanFindings, 1, fs.failureId .. " exposes inspection finding at 0.30")
        equal(fanFindings[1].textKey, fs.expectedFinding, fs.failureId .. " finding text matches")

        fanSeeder:setBreakdownProgress(fs.failureId, 0.70)
        local skip2 = ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_AREA_SKIP")
        equal(skip2.metadata.mode, 2, fs.failureId .. " stage 2 mode=2 at 0.70")
        near(skip2.metadata.pos, 0.80, fs.failureId .. " stage 2 pos=0.80")
        equal(skip2.metadata.period, 1500, fs.failureId .. " stage 2 period=1500")
        equal(skip2.metadata.duration, 650, fs.failureId .. " stage 2 duration=650")

        -- Terminal breakdown stops sowing & AI
        fanSeeder:setBreakdownProgress(fs.failureId, 1.00)
        local skipTerm = ADS_VehiclePerformance.resolveEffect(fanSeeder, "IMPLEMENT_WORK_AREA_SKIP")
        near(skipTerm.value, 1.0, fs.failureId .. " terminal skip=1.0")
        equal(skipTerm.metadata.disableAi, true, fs.failureId .. " terminal sets disableAi=true")
        equal(skipTerm.metadata.message, fs.expectedMessage, fs.failureId .. " terminal exposes breakdown message")
        local fc, fa = fanSeeder:processSowingMachineArea(workArea, 16)
        equal(fc, 0, fs.failureId .. " terminal produces 0 sown area")
        equal(fa, 0, fs.failureId .. " terminal produces 0 total area")
        fanSeeder:removeBreakdown(fs.failureId)

        -- Dismantled fan blocks work
        fanState.installed = false
        local bfc, bfa = fanSeeder:processSowingMachineArea(workArea, 16)
        equal(bfc, 0, "dismantled " .. fs.compId .. " blocks processSowingMachineArea")
        equal(bfa, 0, "dismantled " .. fs.compId .. " returns 0 area")
        local wText, wComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(fanSeeder)
        equal(wComp, fs.compId, "dismantled work warning identifies " .. fs.compId)
        check(wText ~= nil, "dismantled " .. fs.compId .. " returns warning text")
        fanState.installed = true
    end
end
runSeedFansTest()

-- ==========================================================
-- 18. SEED DISTRIBUTION SYSTEM (PNEUMATIC HEAD & HOSES)
-- ==========================================================
local function runSeedDistributionTest()
    local hydFanDef = ADS_VehiclePerformance.getConditionDefinition("SEED_HYDRAULIC_FAN_FAILURE")
    local distFailDef = ADS_VehiclePerformance.getConditionDefinition("SEED_DISTRIBUTION_FAILURE")
    check(distFailDef ~= nil, "SEED_DISTRIBUTION_FAILURE registered in ConditionRegistry")
    equal(distFailDef.registryId, hydFanDef.registryId + 1, "SEED_DISTRIBUTION_FAILURE registryId appended in order")
    equal(distFailDef.componentId, "seedDistribution", "SEED_DISTRIBUTION_FAILURE maps to seedDistribution")
    equal(distFailDef.applicability, "seedDistribution", "SEED_DISTRIBUTION_FAILURE applicability is seedDistribution")
    equal(ADS_VehiclePerformance.isFailureRandomlyTriggerable("SEED_DISTRIBUTION_FAILURE"), true,
        "SEED_DISTRIBUTION_FAILURE is stress-triggerable")

    local pneumaticSeeder = makePlow({
        uniqueId = "seeder_distribution_pneumatic",
        configFileName = "xml/test_seeder.xml",
        spec_plow = false,
        isServer = true,
        isClient = true
    })
    pneumaticSeeder.spec_sowingMachine = { needsActivation = true, seedUsageScale = 1.0 }
    pneumaticSeeder.spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    pneumaticSeeder:onPostLoad(nil)
    pneumaticSeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.delivery = "pneumatic"
    ADS_Components.reconcileInstalledComponents(pneumaticSeeder)
    pneumaticSeeder.processSowingMachineArea = Utils.overwrittenFunction(
        function(_, area, _)
            local sx = getWorldTranslation(area.start)
            local wx = getWorldTranslation(area.width)
            return math.abs(wx - sx), math.abs(wx - sx)
        end,
        AdvancedDamageSystemImplement.processSoilWorkArea
    )

    local gravitySeeder = makePlow({
        uniqueId = "seeder_distribution_gravity",
        configFileName = "xml/test_seeder.xml",
        spec_plow = false,
        isServer = true,
        isClient = true
    })
    gravitySeeder.spec_sowingMachine = { needsActivation = true }
    gravitySeeder.spec_workArea = { workAreas = { { type = WorkAreaType.SOWINGMACHINE } } }
    gravitySeeder:onPostLoad(nil)
    gravitySeeder.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.delivery = "gravity"
    ADS_Components.reconcileInstalledComponents(gravitySeeder)

    equal(ADS_Components.hasComponent(gravitySeeder, "seedDistribution"), false,
        "gravity seeder does not install seedDistribution")
    equal(gravitySeeder:addBreakdown("SEED_DISTRIBUTION_FAILURE", { breakdownProgress = 0.50 }), false,
        "gravity seeder rejects SEED_DISTRIBUTION_FAILURE")

    local distState = ADS_Components.getComponentState(pneumaticSeeder, "seedDistribution")
    check(distState ~= nil, "pneumatic seeder has seedDistribution")

    -- Wear effects: seed usage + speed limit only, strictly NO IMPLEMENT_WORK_AREA_SKIP
    distState.resource = 0.40
    ADS_VehiclePerformance.invalidateResolvedEffects(pneumaticSeeder)
    equal(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_SEED_USAGE_MODIFIER"), nil,
        "seedDistribution seed usage wear inactive at 40% resource")
    equal(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        "seedDistribution speed wear inactive at 40% resource")
    equal(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedDistribution wear skip inactive at 40% resource")

    distState.resource = 0.35
    ADS_VehiclePerformance.invalidateResolvedEffects(pneumaticSeeder)
    near(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_SEED_USAGE_MODIFIER").value, 0.04,
        "seedDistribution seed usage wear starts at 35% resource")
    equal(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"), nil,
        "seedDistribution speed wear still inactive at 35% resource")

    distState.resource = 0.25
    ADS_VehiclePerformance.invalidateResolvedEffects(pneumaticSeeder)
    near(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.04,
        "seedDistribution speed wear starts at 25% resource")

    distState.resource = 0.0
    ADS_VehiclePerformance.invalidateResolvedEffects(pneumaticSeeder)
    near(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_SEED_USAGE_MODIFIER").value, 0.30,
        "seedDistribution wear reaches +0.30 seed usage at 0% resource")
    near(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER").value, -0.18,
        "seedDistribution wear reaches -0.18 speed limit at 0% resource")
    equal(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_AREA_SKIP"), nil,
        "seedDistribution wear has NO IMPLEMENT_WORK_AREA_SKIP at 0% resource")

    -- Failure progression
    distState.resource = 1.0
    ADS_VehiclePerformance.invalidateResolvedEffects(pneumaticSeeder)
    check(pneumaticSeeder:addBreakdown("SEED_DISTRIBUTION_FAILURE", { breakdownProgress = 0.30 }),
        "can activate SEED_DISTRIBUTION_FAILURE on pneumatic seeder")
    check(ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_SEED_USAGE_MODIFIER").value > 0.10,
        "SEED_DISTRIBUTION_FAILURE raises seed usage at 0.30")
    pneumaticSeeder:processSowingMachineArea(workArea, 16)
    check(pneumaticSeeder.spec_sowingMachine.seedUsageScale > 1.10,
        "SEED_DISTRIBUTION_FAILURE increases spec_sowingMachine.seedUsageScale in work")

    local skip1 = ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_AREA_SKIP")
    check(skip1 ~= nil and skip1.value > 0.12, "SEED_DISTRIBUTION_FAILURE stage 1 skip active at 0.30")
    equal(skip1.metadata.mode, 0, "SEED_DISTRIBUTION_FAILURE stage 1 uses mode=0")
    near(skip1.metadata.pos, 0.25, "SEED_DISTRIBUTION_FAILURE stage 1 pos=0.25")

    local distFindings = ADS_ServicePoints.getVisualFindings(pneumaticSeeder)
    equal(#distFindings, 1, "SEED_DISTRIBUTION_FAILURE exposes inspection finding at 0.30")
    equal(distFindings[1].textKey, "ads_inspection_finding_seed_distribution_damaged",
        "SEED_DISTRIBUTION_FAILURE finding text matches")

    pneumaticSeeder:setBreakdownProgress("SEED_DISTRIBUTION_FAILURE", 0.70)
    local skip2 = ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_AREA_SKIP")
    equal(skip2.metadata.mode, 2, "SEED_DISTRIBUTION_FAILURE stage 2 uses mode=2 at 0.70")
    near(skip2.metadata.pos, 0.25, "SEED_DISTRIBUTION_FAILURE stage 2 pos=0.25")
    equal(skip2.metadata.period, 1500, "SEED_DISTRIBUTION_FAILURE stage 2 period=1500")
    equal(skip2.metadata.duration, 650, "SEED_DISTRIBUTION_FAILURE stage 2 duration=650")

    pneumaticSeeder:setBreakdownProgress("SEED_DISTRIBUTION_FAILURE", 1.00)
    local skipTerm = ADS_VehiclePerformance.resolveEffect(pneumaticSeeder, "IMPLEMENT_WORK_AREA_SKIP")
    near(skipTerm.value, 1.0, "SEED_DISTRIBUTION_FAILURE terminal skip=1.0")
    equal(skipTerm.metadata.disableAi, true, "SEED_DISTRIBUTION_FAILURE terminal sets disableAi=true")
    equal(skipTerm.metadata.message, "ads_breakdowns_seed_distribution_failed_message",
        "SEED_DISTRIBUTION_FAILURE terminal exposes breakdown message")
    local dc, da = pneumaticSeeder:processSowingMachineArea(workArea, 16)
    equal(dc, 0, "SEED_DISTRIBUTION_FAILURE terminal produces 0 sown area")
    equal(da, 0, "SEED_DISTRIBUTION_FAILURE terminal produces 0 total area")

    pneumaticSeeder:removeBreakdown("SEED_DISTRIBUTION_FAILURE")
    pneumaticSeeder:processSowingMachineArea(workArea, 16)
    near(pneumaticSeeder.spec_sowingMachine.seedUsageScale, 1.0,
        "removing SEED_DISTRIBUTION_FAILURE restores base seedUsageScale=1.0")

    -- Dismantled seedDistribution blocks work
    distState.installed = false
    local bdc, bda = pneumaticSeeder:processSowingMachineArea(workArea, 16)
    equal(bdc, 0, "dismantled seedDistribution blocks processSowingMachineArea")
    equal(bda, 0, "dismantled seedDistribution returns 0 area")
    local wText, wComp = ADS_VehiclePerformance.getImplementDismantledWorkWarning(pneumaticSeeder)
    equal(wComp, "seedDistribution", "dismantled work warning identifies seedDistribution")
    check(wText ~= nil, "dismantled seedDistribution returns warning text")
    distState.installed = true
end
runSeedDistributionTest()

-- ==========================================================
--    FRONT HOPPER SUPPLY ACROSS NATIVE WORK AREA SECTIONS
-- ==========================================================
local function getImplementMethods()
    local register, methods = SpecializationUtil.registerFunction, {}
    SpecializationUtil.registerFunction = function(target, name, fn) target[name] = fn end
    AdvancedDamageSystemImplement.registerFunctions(methods)
    SpecializationUtil.registerFunction = register
    return methods
end

local function runHopperSupplyTest()
    local M, perf = AdvancedDamageSystemImplement, ADS_VehiclePerformance
    local methods = getImplementMethods()
    local seed = {isActive = true, canFruitBePlanted = true, seedsVehicleFillUnitIndex = 1}
    local spray = {sprayVehicleFillUnitIndex = 1, sprayFillLevel = 500, usage = 10}
    local area = {type = WorkAreaType.SOWINGMACHINE, start = waStart, width = waWidth, height = waHeight}
    local function tool(name, tank)
        local file = "data/vehicles/" .. name .. ".xml"
        storeItemsByXml[file] = {categoryName = tank and "SEEDTANKS" or "SEEDERS"}
        return makePlow({uniqueId = name, spec_plow = false, configFileName = file,
            workshopMethods = methods,
            spec_fillUnit = {}, spec_sowingMachine = not tank and {workAreaParameters = seed, seedUsageScale = 1.25} or nil,
            spec_workArea = not tank and {workAreas = {area}} or nil})
    end
    local drill = tool("kuhn/btfr6030/btfr6030", false)
    local tank = tool("kuhn/tf1512/tf1512", true)
    local spare = tool("horsch/partner1600FT/partner1600FT", true)
    local planter = tool("sola/velox300_12/velox300_12", false)
    local aura = tool("sola/aura/aura", true)
    local oldFillType, oldState = FillType, VehicleStateChange
    VehicleStateChange = {DETACH = 1, ENTER_VEHICLE = 2}
    FillType = {FERTILIZER = 4}
    spray.sprayFillType = FillType.FERTILIZER
    planter.spec_sprayer = {workAreaParameters = spray}
    local ai, stops = false, 0
    local carrier = {isServer = true, getIsAIActive = function() return ai end,
        stopCurrentAIJob = function() stops = stops + 1 ai = false end}
    for _, obj in ipairs({drill, tank, spare, planter, aura}) do
        obj.attacherVehicle, obj.rootVehicle = carrier, carrier
        obj.getIsAIActive = carrier.getIsAIActive
    end
    local function process(obj, polygon)
        local x1 = getWorldTranslation(polygon.start)
        local x2 = getWorldTranslation(polygon.width)
        if obj.spec_sprayer and spray.sprayFillLevel > 0 then spray.isActive = true end
        return math.abs(x2 - x1), math.abs(x2 - x1)
    end
    local rollerArea = {type = WorkAreaType.ROLLER, start = waStart, width = waWidth, height = waHeight}
    local function cycle(obj, sections)
        spray.isActive = false
        if obj == drill then M.processSoilWorkArea(obj, process, rollerArea, 16) end
        local changed = 0
        for i = 1, sections or 1 do
            changed = changed + M.processSoilWorkArea(obj, process, area, 16)
            equal(spray.sprayFillLevel, 500, "original fertilizer level restored after section")
        end
        if obj == drill then
            near(M.processSoilWorkArea(obj, process, rollerArea, 16), 4, "hopper does not interrupt roller")
        end
        local scale = obj.spec_sowingMachine.seedUsageScale
        local fertilizer = spray.isActive and spray.usage or 0
        M.onEndWorkAreaProcessing(obj, 16, true)
        near(spray.usage, 10, "fertilizer rate restored after native charge")
        near(obj.spec_sowingMachine.seedUsageScale, 1.25, "seed rate restored after native charge")
        return changed, scale, fertilizer
    end

    seed.seedsVehicle = tank
    check(tank:addBreakdown("SEED_METER_FAILURE", {breakdownProgress = 0.1}), "hopper meter failure")
    local meterLoss = perf.resolveEffect(tank, "IMPLEMENT_SEED_USAGE_MODIFIER").value
    local recorded = M.estimatePerformance(perf.createEffectSnapshot(tank))
    near(recorded.seedUsageRatio, 1 + meterLoss, "the hopper records its material over-use")
    tank:setBreakdownProgress("SEED_METER_FAILURE", 0.5)
    recorded = M.estimatePerformance(perf.createEffectSnapshot(tank))
    check(recorded.sowing.workedShare < 1, "the hopper records its interrupted delivery")
    near(recorded.soilWork.workedShare, 1, "interrupted delivery is no packer fault")
    tank:setBreakdownProgress("SEED_METER_FAILURE", 0.1)
    local changed, scale = cycle(drill, 2)
    near(changed, 8, "two sowing sections")
    near(scale, 1.25 * (1 + meterLoss), "one meter modifier across two sections")
    check(drill:addBreakdown("SEED_DISTRIBUTION_FAILURE", {breakdownProgress = 0.1}), "rear distribution fault")
    local localLoss = perf.resolveEffect(drill, "IMPLEMENT_SEED_USAGE_MODIFIER").value
    M.processSoilWorkArea(drill, process, area, 16)
    near(drill.spec_sowingMachine.seedUsageScale, 1.25 * (1 + math.max(meterLoss, localLoss)),
        "same penalty on both tools is never multiplied")
    M.onEndWorkAreaProcessing(drill, 16, true)
    near(drill.spec_sowingMachine.seedUsageScale, 1.25 * (1 + localLoss), "own loss survives hopper cleanup")
    drill:removeBreakdown("SEED_DISTRIBUTION_FAILURE")
    tank:setBreakdownProgress("SEED_METER_FAILURE", 0.4)
    local gaps = 0
    for i = 1, 150 do
        drill.operatingTime = i * 16
        g_currentMission.time = g_currentMission.time + 16
        if cycle(drill) == 0 then gaps = gaps + 1 end
    end
    check(gaps > 0 and gaps < 150, "other soil areas cannot reset the intermittent seed failure")
    tank:removeBreakdown("SEED_METER_FAILURE")
    check(tank:addBreakdown("SEED_HYDRAULIC_FAN_FAILURE", {breakdownProgress = 0.4}), "hopper fan failure")
    local skip = perf.resolveEffect(tank, "IMPLEMENT_WORK_AREA_SKIP")
    near(cycle(drill), 4 * (1 - skip.value), "hopper fan affects seed polygon")
    check(drill:getSpeedLimit(true) < 12, "fan limits receiving drill speed")
    near(tank:getSpeedLimit(true), 12, "hopper does not apply the same speed loss twice")
    tank:setBreakdownProgress("SEED_HYDRAULIC_FAN_FAILURE", 1)
    ai = true
    seed.seedsVehicle = drill
    near(cycle(drill), 4, "own seed has priority over failed front tank")
    near(drill:getSpeedLimit(true), 12, "no speed loss on own seed")
    seed.seedsVehicle = tank
    g_currentMission.missionInfo.helperBuySeeds = true
    near(cycle(drill), 4, "helper purchase bypasses nominal physical source")
    g_currentMission.missionInfo.helperBuySeeds = false
    equal(stops, 0, "unused tank does not stop AI")
    near(cycle(drill, 2), 0, "terminal failure stops both sections")
    equal(stops, 1, "one job stop for two sections")
    local notify, warnings = perf.notifyFrontHopperFailure, 0
    perf.notifyFrontHopperFailure = function() warnings = warnings + 1 end
    drill.isClient, drill.isServer = true, false
    near(cycle(drill), 0, "client also suppresses sowing")
    cycle(drill)
    equal(warnings, 1, "one manual warning while supply is blocked")
    M.onStateChange(drill, VehicleStateChange.ENTER_VEHICLE)
    cycle(drill)
    equal(warnings, 2, "new driver receives existing supply warning")
    drill.isClient, drill.isServer = false, true
    perf.notifyFrontHopperFailure = notify
    tank.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
    near(cycle(drill), 4, "disabled ADS on supplier bypasses its own faults")
    tank.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false
    seed.seedsVehicle = spare
    near(cycle(drill), 4, "switch to another hopper immediately clears skip")
    tank:removeBreakdown("SEED_HYDRAULIC_FAN_FAILURE")
    seed.seedsVehicle = tank
    near(cycle(drill), 4, "repaired tank resumes sowing")
    local meter = ADS_Components.getComponentState(tank, "seedMeter")
    meter.installed = false
    near(cycle(drill), 0, "missing meter cannot supply seed")
    meter.installed = true
    near(cycle(drill), 4, "reinstalled meter resumes supply")

    seed.seedsVehicle, spray.sprayVehicle = planter, aura
    check(aura:addBreakdown("SEED_METER_FAILURE", {breakdownProgress = 0.1}), "fertilizer meter failure")
    local fertilizer
    changed, scale, fertilizer = cycle(planter, 2)
    near(changed, 8, "fertilizer loss leaves both sowing sections intact")
    near(scale, 1.25, "fertilizer loss does not change seed consumption")
    near(fertilizer, 10 * (1 + meterLoss), "one fertilizer modifier per pass")
    aura:removeBreakdown("SEED_METER_FAILURE")
    check(aura:addBreakdown("SEED_ELECTRIC_METER_DRIVE_FAILURE", {breakdownProgress = 0.4}), "fertilizer drive failure")
    local period = ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS.WORK_AREA_SKIP.DEFAULT_PERIOD_MS
    planter.operatingTime = period
    g_currentMission.time = period * 2 - 1
    changed, scale, fertilizer = cycle(planter, 2)
    near(changed, 8, "fertilizer gap leaves seed polygon unchanged")
    near(fertilizer, 0, "gap suppresses fertilizer on all sections")
    near(planter:getSpeedLimit(true), 12, "fertilizer fault does not limit sowing speed")
    g_currentMission.time = period
    planter.operatingTime = period * 2 - 1
    ai = true
    changed, scale, fertilizer = cycle(planter)
    near(fertilizer, 10, "intermittent supply resumes")
    aura:setBreakdownProgress("SEED_ELECTRIC_METER_DRIVE_FAILURE", 1)
    changed, scale, fertilizer = cycle(planter, 2)
    near(changed, 8, "lost fertilizer leaves seeding possible")
    near(fertilizer, 0, "no charge for missing fertilizer")
    equal(stops, 2, "worker stops when previously active fertilizer fails")
    ai = true
    cycle(planter)
    equal(stops, 2, "no repeated stop when starting without fertilizer")
    spray.sprayVehicle = nil
    changed, scale, fertilizer = cycle(planter)
    near(fertilizer, 10, "external purchase bypasses failed tank")
    spray.sprayVehicle = planter
    changed, scale, fertilizer = cycle(planter)
    near(fertilizer, 10, "onboard fertilizer has priority")
    spray.sprayVehicle = aura
    cycle(planter)
    equal(stops, 3, "switch from onboard fertilizer to failed external tank stops worker")
    ai = true
    spray.sprayVehicle = planter
    cycle(planter)
    M.onAIImplementEnd(planter)
    spray.sprayVehicle = aura
    cycle(planter)
    equal(stops, 3, "new job does not inherit fertilizer history from old job")
    aura:removeBreakdown("SEED_ELECTRIC_METER_DRIVE_FAILURE")
    changed, scale, fertilizer = cycle(planter)
    near(fertilizer, 10, "repaired fertilizer supply")
    M.onStateChange(planter, VehicleStateChange.DETACH)
    equal(planter.spec_AdvancedDamageSystemImplement.frontHopperSupply, nil, "detach releases cached supply")

    -- A TF 1512 packer works independently of the selected seed source.
    local before = stops
    ai = true
    seed.seedsVehicle = drill
    check(tank:addBreakdown("SEED_METER_FAILURE", {breakdownProgress = 1}), "failed unused hopper meter")
    perf.syncDisableAiWorkersForImplement(tank)
    equal(stops, before, "unused delivery alone cannot stop the worker")
    check(tank:addBreakdown("ROLLER_DRUMS_FAILURE", {breakdownProgress = 1}), "failed front packer")
    perf.syncDisableAiWorkersForImplement(tank)
    equal(stops, before + 1, "failed packer stops the worker even with a failed unused meter")
    VehicleStateChange, FillType = oldState, oldFillType
end
runHopperSupplyTest()

-- ==========================================================
--               COMBINED SOIL AND SOWING AREAS
-- ==========================================================
local function runCombinedWorkAreaTest()
    local implement, performance = AdvancedDamageSystemImplement, ADS_VehiclePerformance
    local file = "data/vehicles/dalbo/maxiroll630Greenline/maxiroll630Greenline.xml"
    storeItemsByXml[file] = {categoryName = "GRASSLANDCARE"}
    local seedArea = {type = WorkAreaType.SOWINGMACHINE, start = waStart, width = waWidth, height = waHeight}
    local rollerArea = {type = WorkAreaType.ROLLER, start = waStart, width = waWidth, height = waHeight}
    local params = {isActive = true, canFruitBePlanted = true, seedsVehicleFillUnitIndex = 1}
    local sowing = {needsActivation = true, seedUsageScale = 1.2, workAreaParameters = params}
    local roller = makePlow({uniqueId = "combined_roller", name = "MaxiRoll 630 Greenline", configFileName = file,
        configurations = {vehicleType = 2},
        workshopMethods = getImplementMethods(),
        spec_plow = false, spec_fillUnit = {}, spec_roller = {}, spec_sowingMachine = sowing,
        spec_workArea = {workAreas = {rollerArea, seedArea}}})
    params.seedsVehicle = roller
    local turnedOn = true
    roller.getIsTurnedOn = function() return turnedOn end
    local aiStops = 0
    local carrier = {
        getAttachedImplements = function() return {{object = roller}} end,
        getIsAIActive = function() return true end,
        stopCurrentAIJob = function() aiStops = aiStops + 1 end
    }
    roller.attacherVehicle = carrier
    local spec = roller.spec_AdvancedDamageSystemImplement
    check(spec.implementCapabilities.seeding.isCombined, "MaxiRoll with seeding kit detects both operations")
    local function process(_, polygon)
        if polygon.type == WorkAreaType.SOWINGMACHINE and not turnedOn then return 0, 0 end
        local width = math.abs(getWorldTranslation(polygon.width) - getWorldTranslation(polygon.start))
        return width, width
    end
    local function work(area, dt)
        return implement.processSoilWorkArea(roller, process, area, dt or 16)
    end
    local function verifySeedFailureResponse(messageKey)
        local before = aiStops
        turnedOn = false
        equal(performance.getImplementWarningMessage(carrier), nil, "idle seed failure has no work warning")
        performance.syncDisableAiWorkersForImplement(roller)
        equal(aiStops, before, "idle seed failure allows the worker to keep rolling")
        turnedOn = true
        equal(performance.getImplementWarningMessage(carrier), messageKey, "working seed failure warns the operator")
        performance.syncDisableAiWorkersForImplement(roller)
        equal(aiStops, before + 1, "working seed failure stops the worker")
    end

    check(roller:addBreakdown("SEED_METER_FAILURE", {breakdownProgress = 0.75}), "combo seed meter can fail")
    local sowed = work(seedArea)
    check(sowed > 0 and sowed < 4, "failing meter leaves a band in the seed area")
    check(sowing.seedUsageScale > 1.2, "failing meter increases native seed rate")
    equal(spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP.mode, 2, "failing meter alternates skipped and full passes")
    equal(spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP.status, "COMBINED", "first failing meter tick is in the work phase")
    equal(spec.adsWorkAreaSkipState, nil, "seed timing does not use the soil timer")
    local seedTimer = spec.adsSowingWorkAreaSkipState.timerMs
    near(work(rollerArea), 4, "full-width rolling during seed-meter failure")
    equal(spec.adsSowingWorkAreaSkipState.timerMs, seedTimer, "rolling preserves seed timer")
    g_currentMission.time = g_currentMission.time + seedTimer + 1
    near(work(seedArea, seedTimer + 1), 0, "seed interruption advances through an intervening roller area")
    near(work(rollerArea), 4, "roller works during the timed seed interruption")

    roller:setBreakdownProgress("SEED_METER_FAILURE", 1)
    near(work(seedArea), 0, "terminal metering fault stops sowing")
    near(work(rollerArea), 4, "terminal metering fault leaves rolling intact")
    verifySeedFailureResponse("ads_breakdowns_seed_meter_jammed_message")
    check(roller:addBreakdown("ROLLER_DRUMS_FAILURE", {breakdownProgress = 0.4}), "simultaneous drum damage")
    local partial = work(rollerArea)
    check(partial > 0 and partial < 4, "jammed meter cannot mask a partial roller failure")
    near(work(seedArea), 0, "roller damage does not change a terminal meter failure")
    local recorded = implement.estimatePerformance(ADS_Utils.deserializeEffectSnapshot(
        ADS_Utils.serializeEffectSnapshot(performance.createEffectSnapshot(roller))))
    equal(recorded.sowing.workedShare, 0, "the record keeps the stopped sowing")
    check(recorded.soilWork.workedShare > 0 and recorded.soilWork.workedShare < 1,
        "the record keeps the partial rolling apart")
    check(recorded.seedUsageRatio > 1, "the record keeps the seed over-use")
    turnedOn = false
    near(work(rollerArea), partial, "roller damage persists with the seed kit off")
    roller:removeBreakdown("ROLLER_DRUMS_FAILURE")
    near(work(rollerArea), 4, "roller repair clears only the soil fault")
    turnedOn = true
    near(work(seedArea), 0, "meter still needs repair")
    roller:removeBreakdown("SEED_METER_FAILURE")
    near(work(seedArea), 4, "sowing resumes after metering repair")
    near(sowing.seedUsageScale, 1.2, "meter repair restores base seed rate")

    check(roller:addBreakdown("ROLLER_DRUMS_FAILURE", {breakdownProgress = 0.75}), "combo roller drums can fail")
    work(rollerArea)
    local rollerTimer = spec.adsWorkAreaSkipState.timerMs
    near(work(seedArea), 4, "full-width sowing during roller damage")
    equal(spec.adsWorkAreaSkipState.timerMs, rollerTimer, "sowing preserves roller timer")
    g_currentMission.time = g_currentMission.time + rollerTimer + 1
    near(work(rollerArea, rollerTimer + 1), 0, "roller interruption advances through an intervening seed area")
    near(work(seedArea), 4, "sowing works during the timed roller interruption")
    local before = aiStops
    performance.syncDisableAiWorkersForImplement(roller)
    equal(aiStops, before, "temporary skips do not end a combined job")
    roller:setBreakdownProgress("ROLLER_DRUMS_FAILURE", 1)
    near(work(rollerArea), 0, "failed roller drums stop rolling")
    near(work(seedArea), 4, "failed roller drums leave sowing intact")
    performance.syncDisableAiWorkersForImplement(roller)
    equal(aiStops, before + 1, "failed roller stops the job even when sowing still works")
    turnedOn = false
    performance.syncDisableAiWorkersForImplement(roller)
    equal(aiStops, before + 2, "failed roller also stops rolling with the seed kit off")
    turnedOn = true
    roller:removeBreakdown("ROLLER_DRUMS_FAILURE")

    local meter = ADS_Components.getComponentState(roller, "seedMeter")
    meter.installed = false
    near(work(seedArea), 0, "missing meter blocks the seed area")
    near(work(rollerArea), 4, "missing meter leaves the roller area intact")
    equal(implement.getCanBeTurnedOn(roller, function() return true end), false, "missing meter blocks turning seeding on")
    verifySeedFailureResponse("dismantled:seedMeter")
    meter.installed = true
    local drums = ADS_Components.getComponentState(roller, "rollerDrums")
    drums.installed = false
    near(work(rollerArea), 0, "missing drums block the roller area")
    near(work(seedArea), 4, "missing drums leave the seed area intact")
    equal(implement.getCanBeTurnedOn(roller, function() return true end), true, "missing drums allow turning seeding on")
    drums.installed = true

    local frame = ADS_Components.getComponentState(roller, "implementFrame")
    frame.installed = false
    near(work(rollerArea), 0, "missing shared frame blocks rolling")
    near(work(seedArea), 0, "missing shared frame blocks sowing")
    frame.installed = true
    check(roller:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 0.9}), "combo frame can crack")
    local crackedSpeed = roller:getSpeedLimit(true)
    check(crackedSpeed < 12, "shared frame crack limits working speed")
    turnedOn = false
    near(roller:getSpeedLimit(true), crackedSpeed, "shared frame cap survives deactivating the seed kit")
    turnedOn = true
    roller:removeBreakdown("IMPLEMENT_FRAME_FAILURE")

    local contact = {hasWorkContact = true, speedRatio = 0.7}
    local function verifyDelivery(active)
        equal(ADS_ImplementState.isSeedMeterActive(roller, contact), active, "combined meter activity")
        equal(ADS_ImplementState.isSeedDistributionActive(roller, contact), active, "combined distributor activity")
    end
    verifyDelivery(true)
    local dist = ADS_Components.getComponentState(roller, "seedDistribution")
    dist.resource = 0.01
    performance.invalidateResolvedEffects(roller)
    check(roller:getSpeedLimit(true) < 12, "active worn seed delivery limits working speed")
    turnedOn = false
    near(roller:getSpeedLimit(true), 12, "turning off the seed kit restores the soil-only speed")
    verifyDelivery(false)
    near(work(rollerArea), 4, "idle seed kit leaves the roller area intact")
    turnedOn = true
    params.seedsVehicle = nil
    near(roller:getSpeedLimit(true), 12, "empty seed kit leaves the roller speed intact")
    verifyDelivery(false)
    local helperBuySeeds = g_currentMission.missionInfo.helperBuySeeds
    local nativeGetIsAIActive = roller.getIsAIActive
    g_currentMission.missionInfo.helperBuySeeds = true
    roller.getIsAIActive = function() return true end
    check(roller:getSpeedLimit(true) < 12, "worker seed purchase activates worn delivery even without a tank")
    verifyDelivery(true)
    g_currentMission.missionInfo.helperBuySeeds = helperBuySeeds
    roller.getIsAIActive = nativeGetIsAIActive
    params.seedsVehicle = roller
    params.canFruitBePlanted = false
    near(roller:getSpeedLimit(true), 12, "seed kit outside the planting season leaves the roller speed intact")
    verifyDelivery(false)
    params.canFruitBePlanted = true
    check(roller:addBreakdown("ROLLER_DRUMS_FAILURE", {breakdownProgress = 0.9}), "roller speed penalty remains available")
    local speed = roller:getSpeedLimit(true)
    turnedOn = false
    near(roller:getSpeedLimit(true), speed, "stronger roller speed penalty survives deactivating the seed kit")
end
runCombinedWorkAreaTest()

local function runCombinedHopperTest()
    local implement = AdvancedDamageSystemImplement
    local finerFile, hopperFile = "data/vehicles/horsch/finer6SL/finer6SL.xml", "data/vehicles/horsch/partner1600FT/partner1600FT.xml"
    storeItemsByXml[finerFile] = {categoryName = "CULTIVATORS"}
    storeItemsByXml[hopperFile] = {categoryName = "SEEDTANKS"}
    local methods = getImplementMethods()
    local hopper = makePlow({uniqueId = "combined_front_hopper", configFileName = hopperFile,
        spec_plow = false, spec_fillUnit = {}, workshopMethods = methods})
    local seedArea = {type = WorkAreaType.SOWINGMACHINE, start = waStart, width = waWidth, height = waHeight}
    local soilArea = {type = WorkAreaType.CULTIVATOR, start = waStart, width = waWidth, height = waHeight}
    local params = {isActive = true, canFruitBePlanted = true, seedsVehicle = hopper, seedsVehicleFillUnitIndex = 1}
    local sowing = {needsActivation = true, seedUsageScale = 1, workAreaParameters = params}
    local finer = makePlow({uniqueId = "combined_finer", configFileName = finerFile, configurations = {vehicleType = 2},
        spec_plow = false, spec_cultivator = {}, spec_fillUnit = {}, spec_sowingMachine = sowing,
        spec_workArea = {workAreas = {soilArea, seedArea}}, workshopMethods = methods})
    finer.rootVehicle = {}
    hopper.rootVehicle = finer.rootVehicle
    finer.getIsTurnedOn = function() return true end
    local function process(_, polygon)
        local width = math.abs(getWorldTranslation(polygon.width) - getWorldTranslation(polygon.start))
        return width, width
    end
    local function work(area)
        return implement.processSoilWorkArea(finer, process, area, 16)
    end

    check(hopper:addBreakdown("SEED_METER_FAILURE", {breakdownProgress = 0.75}), "selected front hopper meter starts failing")
    check(work(seedArea) < 4, "external hopper damage reaches the Finer seed area")
    check(sowing.seedUsageScale > 1, "Finer uses the active hopper's seed loss")
    near(work(soilArea), 4, "external metering damage leaves cultivator width intact")
    implement.onEndWorkAreaProcessing(finer, 16, true)
    near(sowing.seedUsageScale, 1, "Finer clears the hopper usage modifier after the native charge")
    hopper:setBreakdownProgress("SEED_METER_FAILURE", 1)
    near(work(seedArea), 0, "lost external seed delivery stops sowing")
    near(work(soilArea), 4, "lost external seed delivery leaves cultivation available")
    implement.onEndWorkAreaProcessing(finer, 16, true)
    hopper:removeBreakdown("SEED_METER_FAILURE")
    check(finer:addBreakdown("SEED_DISTRIBUTION_FAILURE", {breakdownProgress = 1}), "Finer distribution can fail independently")
    near(work(seedArea), 0, "failed Finer distribution stops sowing")
    near(work(soilArea), 4, "Finer cultivates with failed distribution")
    implement.onEndWorkAreaProcessing(finer, 16, true)
    finer:removeBreakdown("SEED_DISTRIBUTION_FAILURE")
    check(finer:addBreakdown("CULTIVATOR_TINES_FAILURE", {breakdownProgress = 1}), "Finer uses cultivator tines as coulters")
    near(work(soilArea), 0, "failed shared tines block cultivation")
    near(work(seedArea), 0, "failed shared tines block sowing")
end
runCombinedHopperTest()

-- Cutter callbacks have cumulative areas, unlike the seeder/tillage callbacks.
local function testHeaders()
    local vp, headers = ADS_VehiclePerformance, ADS_Headers
    local host = {
        spec_combine = {attachedCutters = {}, threshingScale = 0.8},
        spec_motorized = {}, spec_AdvancedDamageSystem = {activeBreakdowns = {}},
        isServer = true, running = true,
        getIsTurnedOn = function(self) return self.running end,
        setIsTurnedOn = function(self, active) self.running = active end,
        getIsFieldWorkActive = function() return true end,
        getIsAIActive = function() return true end,
        stopCurrentAIJob = function(self) self.stopped = true end
    }
    local params = {combineVehicle = host, lastArea = 0, lastLiters = 0}
    local header = makePlow({uniqueId = "header_a", spec_plow = false, workshopMethods = getImplementMethods(),
        configFileName = "data/vehicles/caseIH/terraFlex3020/terraFlex3020.xml",
        spec_cutter = {workAreaParameters = params}})
    local spec = header.spec_AdvancedDamageSystemImplement
    local profile = headers.getProfile(header)
    check(profile and profile.kind == "auger", "3020 TerraFlex detected")
    check(spec.components.headerKnife and spec.components.headerDrive and spec.components.headerFeed,
        "three header mechanism components")
    equal(spec.components.headerCorn, nil, "no corn rows on auger platform")
    header.attacherVehicle = host
    host.spec_combine.attachedCutters[header] = header
    equal(headers.getAttachedHeader(host), header, "working attachment")
    header.operatingTime = 5000
    header.getCutterLoad = function() return 0.65 end
    local area = {start = 810, width = 811, height = 812, chopperAreaIndex = 2}
    local residue = {start = 820, width = 821, height = 822}
    header.spec_workArea = {workAreas = {area, residue}}
    setWorldTranslation(820, 0, 0, -1)
    setWorldTranslation(821, 10, 0, -1)
    setWorldTranslation(822, 0, 0, -2)
    setWorldTranslation(810, 0, 0, 1)
    setWorldTranslation(811, 10, 0, 1)
    setWorldTranslation(812, 0, 0, 2)
    local oldLocalToLocal, projections = localToLocal, 0
    local positions = {[810] = -5, [811] = 5, [831] = -1.3, [832] = 1.3, [833] = -1.1, [834] = 1.1}
    localToLocal = function(node, root, x, y, z)
        projections = projections + 1
        return positions[node] + x, y, z
    end
    host.rootNode = 830
    host.spec_wheels = {wheels = {
        {destruction = {destructionNodes = {{node = 831, width = 1}}}},
        {destruction = {destructionNodes = {{node = 832, width = 1}}}},
        {driveNode = 833, physics = {width = 0.6}},
        {driveNode = 834, physics = {width = 0.6}}
    }}
    local calls = 0
    local gapStart, gapEnd
    local function native(self, wa, dt)
        calls = calls + 1
        local x = getWorldTranslation(wa.start)
        local width = getWorldTranslation(wa.width) - x
        if calls == 1 then gapStart = x + width else gapEnd = x end
        local chopper = self.spec_workArea.workAreas[wa.chopperAreaIndex]
        near(getWorldTranslation(chopper.start), x, "chopper starts at matching row")
        near(getWorldTranslation(chopper.width), x + width, "no residue on missed rows")
        near(getWorldTranslation(wa.height), x, "preserve cut depth")
        equal(dt, 16, "native cutter receives dt")
        params.lastArea = params.lastArea + width
        return params.lastArea, width
    end
    local function work()
        params.lastArea, calls = 0, 0
        local result, total = vp.processHarvestCutterArea(header, native, area, 16)
        equal(header.spec_workArea.workAreas[2], residue, "native residue area restored")
        near(result, total, "cumulative area counted once")
        return total
    end
    near(work(), 10, "healthy full width")
    equal(spec.adsWorkAreaProxyNodes, nil, "healthy path allocates no proxy nodes")
    near(spec.headerLastHarvestLoad, 0.65, "positive crop load sampled")
    check(header:addBreakdown("HEADER_KNIFE_FAILURE", {breakdownProgress = 0.24}), "add knife fault")
    near(work(), 10, "early damage between misses")
    equal(projections, 0, "healthy and inactive skips do not scan wheels")
    header.operatingTime = 50
    check(work() < 10 and calls == 2, "early intermittent gap")
    near(gapEnd - gapStart, 0.55, "early knife miss retains width")
    near((gapStart + gapEnd) / 2, 1.6, "early gap centered outside wheel tracks")
    equal(projections, 6, "one projection per cutter endpoint and tyre")
    header.operatingTime = 5000
    header:setBreakdownProgress("HEADER_KNIFE_FAILURE", 0.24999, true)
    local encoded = vp.serializeImplementState(spec, false)
    local replica = ADS_Utils.deserializeBreakdowns(encoded)
    check(replica.HEADER_KNIFE_FAILURE.breakdownProgress < 0.25, "no premature continuous strip on join")
    vp.initializeSyncState(header)
    spec.activeBreakdowns.HEADER_KNIFE_FAILURE.breakdownProgress = 0.25
    check(vp.markDirty(header), "crossing 25 percent replicates inside same progress bucket")
    vp.invalidateResolvedEffects(header)
    local fruits = {1, 2}
    params.fruitTypeIndicesToUse = fruits
    local function boundary(self, wa, dt)
        local amount, total = native(self, wa, dt)
        if calls == 1 then
            params.lastFruitType = 2
        else
            equal(#params.fruitTypeIndicesToUse, 1, "one output crop per native pass")
            equal(params.fruitTypeIndicesToUse[1], 2, "second segment keeps first crop")
        end
        return amount, total
    end
    calls, params.lastArea = 0, 0
    vp.processHarvestCutterArea(header, boundary, area, 16)
    equal(params.fruitTypeIndicesToUse, fruits, "restore all candidate fruits")
    local failed = pcall(vp.processHarvestCutterArea, header, function(self, wa, dt)
        if params.fruitTypeIndicesToUse ~= fruits then error("native cut failed") end
        return native(self, wa, dt)
    end, area, 16)
    check(not failed, "native cutter error propagated")
    equal(params.fruitTypeIndicesToUse, fruits, "restore crop selection after callback failure")
    equal(header.spec_workArea.workAreas[2], residue, "restore auxiliary area after callback failure")
    params.lastFruitType = nil
    local reduced = work()
    check(reduced < 10 and reduced > 8 and calls == 2, "continuous gap from 25 percent")
    near((gapStart + gapEnd) / 2, 1.6, "continuous gap stays at the same knife section")
    equal(projections, 6, "cutting reuses track geometry")
    localToLocal = oldLocalToLocal
    spec.components.implementFrame.resource = 0
    vp.invalidateResolvedEffects(header)
    near(work(), reduced - 1.8, "frame and knife gaps coexist")
    ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED = false
    near(work(), 10, "disable all misses")
    equal(calls, 1, "native cutter once when disabled")
    check(header:addBreakdown("HEADER_FEED_FAILURE", {breakdownProgress = 0.60}), "feed fault")
    near(header:getSpeedLimit(true), 12, "no duplicate implement speed penalty")
    near(vp.getHarvestWorkSpeedLimit(host, 12), 7.2, "feed reduces speed once")
    check(not host.stopped, "partial failure does not stop job")
    header:setBreakdownProgress("HEADER_KNIFE_FAILURE", 1, true)
    near(work(), 0, "terminal block even with misses off")
    equal(calls, 0, "blocked before removing crop")
    equal(AdvancedDamageSystemImplement.getCanBeTurnedOn(header, function() return true end), false, "restart blocked")
    vp.syncDisableAiWorkersForImplement(header)
    check(host.stopped and not host.running, "terminal fault stops harvesting job")
    host.stopped = false
    host.ad = {stateModule = {isActive = function() return true end}}
    vp.syncDisableAiWorkersForImplement(header)
    check(not host.stopped, "AutoDrive delivery stays active")
    ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED = true
    header.attacherVehicle = {getRootVehicle = function() return host end}
    equal(headers.getAttachedHeader(host), nil, "transport carrier excluded even on same root")
    host.running = true
    near(vp.getHarvestWorkSpeedLimit(host, 12), 12, "no stale limits on transport")
    header.attacherVehicle = host
    header:removeBreakdown()
    check(header:addBreakdown("HEADER_DRIVE_FAILURE", {breakdownProgress = 0.5}), "drive failure")
    equal(vp.resolveEffect(header, "IMPLEMENT_GEAR_OIL_LEAK_RATE"), nil, "dry drive cannot leak")
    profile.gearOilLiters = 2
    vp.invalidateResolvedEffects(header)
    check(vp.resolveEffect(header, "IMPLEMENT_GEAR_OIL_LEAK_RATE").value > 0, "fault on oil-filled gearbox leaks")
    local l, r, last = headers.getCutWindow({kind = "corn", rows = 8}, 0, 0.25, 3000)
    near(r - l, 1 / 8, "one corn row at 25 percent")
    l, r, last = headers.getCutWindow({kind = "corn", rows = 8}, 0.43, 0.25, 3000)
    check(r == last and l < last, "overlap clipped to usable edge")
    for _, kind in ipairs({"poplar", "pickup"}) do
        l, r, last = headers.getCutWindow({kind = kind}, 0, 0.6, 100)
        check(l == 0 and r == last, kind .. " short miss")
        l, r, last = headers.getCutWindow({kind = kind}, 0, 0.6, 5000)
        check(l == r and last == 1, kind .. " never continuous")
    end
    header:removeBreakdown()
    host.ad, host.stopped, host.running = nil, false, true
    header.spec_foldable = {hasFoldingParts = true, allowUnfoldingByAI = true, turnOnFoldDirection = 1, foldAnimTime = 0}
    check(header:addBreakdown("IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", {breakdownProgress = 1}), "jammed reel")
    vp.syncDisableAiWorkersForImplement(header)
    check(not host.stopped and host.running, "deployed header does not need unfolding")
    header.spec_foldable.foldAnimTime = 0.6
    vp.syncDisableAiWorkersForImplement(header)
    check(host.stopped and host.running, "worker blocked only when deployment requires cylinder")
    header:removeBreakdown()
    profile.hasOwnHydraulicDrive, profile.hydraulicLinesUseOwnCircuit = true, true
    check(header:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", {breakdownProgress = 1}), "draper hose burst")
    check(headers.isBlocked(header, profile), "failed draper lines stop powered belt")
    near(vp.getImplementHydraulicSpeedModifier(header), 0, "combine-fed cylinder remains operable")
    header:removeBreakdown()
    local savedHydraulics = ADS_Hydraulic
    ADS_Hydraulic = {FUNCTIONS = {FOLD = "fold"}, getAnimationFunction = function() return "fold" end,
        getFlowRatio = function() return 0 end}
    near(vp.getHydraulicAnimationSpeed(header, "fold"), 0, "shared fold needs combine flow")
    profile.hydraulicCylindersUseOwnCircuit = true
    near(vp.getHydraulicAnimationSpeed(header, "fold"), 1, "autonomous fold independent of combine flow")
    ADS_Hydraulic = savedHydraulics
    local original = vp.resolveEffect
    vp.resolveEffect = function(vehicle, id)
        if id == "HARVEST_WORK_SPEED_MODIFIER" then return {value = -0.30} end
        if id == "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER" then return {value = -0.40} end
        if id == "YIELD_REDUCTION_MODIFIER" then return {value = -0.35} end
        if id == "HEADER_YIELD_LOSS" then return {value = 0.10} end
    end
    near(vp.getHarvestWorkSpeedLimit(host, 12), 7.2, "strongest penalty wins")
    local output = vp.addCutterAreaOverwrite(host, function(self, a, liters)
        return self.spec_combine.threshingScale * liters
    end, 10, 100)
    near(output, 48, "35 + 10 percent loss capped at 40 on native scale")
    near(host.spec_combine.threshingScale, 0.8, "restore native scale")
    vp.resolveEffect = original
    header:onPostDetach(host, {})
    equal(spec.headerStripCenters, nil, "detach forgets wheel tracks")
    header:onDelete()
end
testHeaders()

-- The FD250's draper lines and reel cylinders have separate oil supplies.
-- Exercise real removal, replication and reinstallation on both circuit layouts.
do
    local impl, vp = AdvancedDamageSystemImplement, ADS_VehiclePerformance
    local function allowed() return true end
    local function denied() return false, "native" end
    local function verifyHydraulics(path, separate)
        local function makeHeader(server)
            return makePlow({uniqueId = path .. tostring(server), isServer = server, isClient = not server,
                spec_plow = false, spec_cutter = {}, workshopMethods = getImplementMethods(),
                configFileName = "data/vehicles/" .. path .. ".xml"})
        end
        local header, client = makeHeader(true), makeHeader(false)
        local cylinders, hoses = "implementHydraulicCylinders", "implementHydraulicHoses"
        local function verify(missing, canHarvest)
            local update = makeStream()
            header:onWriteUpdateStream(update, s2cConn, header.spec_AdvancedDamageSystemImplement.adsDirtyFlag_components)
            client:onReadUpdateStream(update, 0, c2sConn)
            equal(update.index, #update, "hydraulic component update consumed")
            for _, h in ipairs({header, client}) do
                local motion = missing == nil
                equal(impl.getIsMovingToolActive(h, allowed, {}), motion, path .. " reel adjustment")
                local fold, warning = impl.getIsFoldAllowed(h, allowed, 1, false)
                equal(fold, motion, path .. " fold control")
                local reason, component = vp.getImplementDismantledHydraulicWarning(h)
                equal(component, missing, path .. " correct circuit in hydraulic warning")
                equal(warning, reason, path .. " fold returns hydraulic warning")
                equal(vp.getImplementHydraulicSpeedModifier(h), motion and 0 or -1, path .. " cylinder speed")
                equal(impl.getAllowsLowering(h, allowed), true, "combine still controls feederhouse")
                equal(impl.getCanBeTurnedOn(h, allowed), canHarvest, path .. " drive permission")
                equal(impl.getTurnedOnNotAllowedWarning(h), not canHarvest and g_i18n:getText("ads_header_work_blocked")
                    or nil, path .. " work warning follows drive")
                if motion then
                    equal(impl.getIsMovingToolActive(h, denied, {}), false, "native axis restriction retained")
                    local ok, message = impl.getIsFoldAllowed(h, denied, 1, false)
                    check(not ok and message == "native", "native folding restriction and message retained")
                end
            end
        end
        local removed, lines = ADS_Components.dismantleComponent(header, hoses)
        check(removed, "remove hydraulic lines")
        verify(not separate and hoses or nil, false)
        local removedCylinders, rams = ADS_Components.dismantleComponent(header, cylinders)
        check(removedCylinders, "remove reel cylinders")
        verify(cylinders, false)
        check(ADS_Components.replaceComponent(header, hoses, lines.partType, {partState = lines}), "restore lines")
        verify(cylinders, true)
        check(ADS_Components.replaceComponent(header, cylinders, rams.partType, {partState = rams}), "restore cylinders")
        verify(nil, true)
        header:onDelete()
        client:onDelete()
    end
    verifyHydraulics("macDon/fd250/fd250", true)
    verifyHydraulics("caseIH/terraFlex3020/terraFlex3020", false)
end

-- A small change within one progress bucket can switch the entire cutting
-- window. Exercise the actual implement join and effects-only update streams.
do
    local vp = ADS_VehiclePerformance
    local function verifyPattern(path, id, before, boundary, time, oldWidth, newWidth)
        local function makeHeader(server)
            return makePlow({uniqueId = id .. tostring(server), isServer = server, isClient = not server,
                spec_plow = false, spec_cutter = {}, workshopMethods = getImplementMethods(),
                configFileName = "data/vehicles/" .. path .. ".xml"})
        end
        local host, remote = makeHeader(true), makeHeader(false)
        local spec = host.spec_AdvancedDamageSystemImplement
        local function width(header)
            local damage = vp.resolveEffect(header, "HEADER_WORK_FAILURE")
            local left, right = ADS_Headers.getCutWindow(ADS_Headers.getProfile(header), 0, damage.value, time)
            return right - left
        end
        check(host:addBreakdown(id, {breakdownProgress = before}), id .. " initial damage")
        local join = makeStream()
        host:onWriteStream(join, s2cConn)
        remote:onReadStream(join, c2sConn)
        equal(join.index, #join, id .. " exact join read")
        near(width(remote), oldWidth, id .. " pre-transition window on join")
        host.dirtyFlagsRaised = {}
        local function advance(progress, expected)
            check(host:setBreakdownProgress(id, progress), id .. " progress changed")
            equal(#host.dirtyFlagsRaised, 1, id .. " one update at transition")
            local mask = host.dirtyFlagsRaised[1]
            equal(mask, spec.adsDirtyFlag_effects, id .. " effects only")
            local update = makeStream()
            host:onWriteUpdateStream(update, s2cConn, mask)
            remote:onReadUpdateStream(update, 0, c2sConn)
            equal(update.index, #update, id .. " exact update read")
            near(width(host), expected, id .. " server window")
            near(width(remote), expected, id .. " client window")
            host.dirtyFlagsRaised = {}
            check(not vp.markDirty(host), id .. " unchanged state stays clean")
        end
        advance(boundary, newWidth)
        check(host:setBreakdownProgress(id, boundary + 0.00001), id .. " within-step wear")
        equal(#host.dirtyFlagsRaised, 0, id .. " no extra update inside step")
        advance(before, oldWidth)
        host:onDelete()
        remote:onDelete()
    end
    verifyPattern("claas/pickUp300/pickUp300", "HEADER_PICKUP_FAILURE", 0.49999, 0.5, 10700, 0, 1)
    verifyPattern("newHolland/fb130/fb130", "HEADER_SAWS_FAILURE", 0.49999, 0.5, 10700, 0, 1)
    verifyPattern("caseIH/terraFlex3020/terraFlex3020", "HEADER_KNIFE_FAILURE", 0.19999, 0.2, 15080, 0, 0.055)
    verifyPattern("johnDeere/headerC16F/headerC16F", "HEADER_CORN_FAILURE", 0.36718, 0.3671875, 5000, 1/16, 2/16)

    local function verifyQuiet(path, id)
        local header = makePlow({uniqueId = "quiet_" .. id, spec_plow = false, spec_cutter = {},
            workshopMethods = getImplementMethods(), configFileName = "data/vehicles/" .. path .. ".xml"})
        check(header:addBreakdown(id, {breakdownProgress = 0.49999}), id .. " quiet baseline")
        header.dirtyFlagsRaised = {}
        check(header:setBreakdownProgress(id, 0.5), id .. " crosses 50 percent")
        equal(#header.dirtyFlagsRaised, 0, id .. " no pattern change")
        header:onDelete()
    end
    verifyQuiet("claas/pickUp300/pickUp300", "HEADER_FEED_FAILURE")
    verifyQuiet("johnDeere/headerC16F/headerC16F", "HEADER_CORN_FAILURE")
    ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED = false
    verifyQuiet("claas/pickUp300/pickUp300", "HEADER_PICKUP_FAILURE")
    ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED = true
end

-- Continuous damage changes the server's cached effect every step. Only
-- the effects stream carries that progress, including the last fraction.
do
    local components, vp = ADS_Components, ADS_VehiclePerformance
    local oldTime, oldDebug, oldServer = g_time, ADS_Config.DEBUG, g_dedicatedServer
    g_time, ADS_Config.DEBUG, g_dedicatedServer = 10000, false, {}
    local function pickup(server)
        return makePlow({uniqueId = "sync_pickup_" .. tostring(server), isServer = server, isClient = not server,
            spec_plow = false, spec_cutter = {}, workshopMethods = getImplementMethods(),
            configFileName = "data/vehicles/claas/pickUp300/pickUp300.xml"})
    end
    local host, remote = pickup(true), pickup(false)
    local spec = host.spec_AdvancedDamageSystemImplement
    local id = "HEADER_PICKUP_FAILURE"
    local function join()
        local stream = makeStream()
        host:onWriteStream(stream, s2cConn)
        remote:onReadStream(stream, c2sConn)
        equal(stream.index, #stream, "pickup full snapshot consumed")
    end
    local function step()
        host.dirtyFlagsRaised = {}
        g_time = g_time + 250
        components.update(host, 250)
        local parts, effects = 0, 0
        for _, flag in ipairs(host.dirtyFlagsRaised) do
            if flag == spec.adsDirtyFlag_components then parts = parts + 1 end
            if flag == spec.adsDirtyFlag_effects then effects = effects + 1 end
        end
        return parts, effects
    end
    local function sendEffects(parts)
        local update = makeStream()
        local mask = spec.adsDirtyFlag_effects + (parts > 0 and spec.adsDirtyFlag_components or 0)
        -- The stream is written once per client: a write must not move the
        -- snapshot that decides which changes still have to be sent.
        local initializeSyncState = vp.initializeSyncState
        vp.initializeSyncState = function() error("update write moved the sync snapshot") end
        host:onWriteUpdateStream(update, s2cConn, mask)
        vp.initializeSyncState = initializeSyncState
        remote:onReadUpdateStream(update, 0, c2sConn)
        equal(update.index, #update, "pickup update consumed")
        near(vp.resolveEffect(remote, "HEADER_WORK_FAILURE").value,
            spec.activeBreakdowns[id].breakdownProgress, "client refreshes cached pickup damage", 1e-12)
    end
    spec.operatingState.hasWorkContact, spec.operatingState.headerDriveActive = true, true
    check(host:addBreakdown(id, {breakdownProgress = 0.49999}), "progressing pickup failure")
    components.initializeSyncState(host)
    vp.initializeSyncState(host)
    join()
    near(vp.resolveEffect(remote, "HEADER_WORK_FAILURE").value, 0.49999, "initial pickup damage", 1e-12)
    local snapshots, updates = 0, 0
    for i = 1, 240 do
        local parts, effects = step()
        snapshots, updates = snapshots + parts, updates + effects
        near(vp.resolveEffect(host, "HEADER_WORK_FAILURE").value,
            spec.activeBreakdowns[id].breakdownProgress, "server tracks continuous pickup damage", 1e-12)
        if i == 1 then
            equal(effects, 1, "period change syncs immediately")
            equal(parts, 1, "first failure stress jump syncs immediately")
        end
        if effects > 0 then sendEffects(parts) end
    end
    equal(snapshots, 1, "only the initial stress jump sends all components")
    equal(spec.componentDebug, nil, "dedicated server skips debug collection")
    equal(updates, 2, "one period change and one ordinary progress step")
    equal(step(), 0, "small wear accumulates from the first step after the stress jump")
    equal(step(), 0, "invisible wear does not flush at the component staleness limit")
    spec.components.headerFeed.resource = spec.components.headerFeed.resource
        - 2 * components.SYNC_MINOR_EPSILON
    equal(step(), 0, "small wear starts the staleness timer")
    g_time = g_time + components.SYNC_MAX_STALE_MS
    equal(step(), 1, "small wear still flushes at the component staleness limit")

    -- Feed wear starts affecting speed at 65%, inside one resource band.
    ADS_Config.DEBUG = true
    spec.components.headerFeed.resource = 0.350000001
    components.initializeSyncState(host)
    equal(step(), 1, "simultaneous wear effect still sends component state in debug mode")
    check(spec.components.headerFeed.resource < 0.35, "feed crossed its wear threshold")
    host:setBreakdownProgress(id, 0.999999, true)
    join()
    check(not ADS_Headers.isBlocked(remote, ADS_Headers.getProfile(remote)), "nearly seized on join")
    local parts, effects = step()
    equal(parts, 0, "terminal breakdown alone needs no component snapshot")
    equal(effects, 1, "terminal breakdown updates immediately")
    sendEffects(parts)
    check(ADS_Headers.isBlocked(remote, ADS_Headers.getProfile(remote)), "client sees seized pickup")
    spec.components.headerFeed.resource = 0.000000001
    components.initializeSyncState(host)
    parts, effects = step()
    check(parts > 0 and effects > 0, "exhausting a second part sends component and new failure")
    join()
    local joined = remote.spec_AdvancedDamageSystemImplement
    equal(joined.components.headerFeed.resource, 0, "late join gets exhausted feed")
    equal(joined.activeBreakdowns.HEADER_FEED_FAILURE.breakdownProgress, 1, "late join gets terminal failure")
    host:onDelete()
    remote:onDelete()
    g_time, ADS_Config.DEBUG, g_dedicatedServer = oldTime, oldDebug, oldServer
end

-- A header snapshot keeps the drive hose apart from the lifting cylinders and
-- the workshop reads the same limits the harvest uses.
do
    local estimate = ADS_Headers.estimatePerformance
    local auger, corn = {kind = "auger", workComponentId = "headerKnife"}, {kind = "corn", workComponentId = "headerCorn", gearOilLiters = 10}
    local healthy = estimate(auger, {})
    check(not healthy.isStopped and healthy.speedRatio == 1 and healthy.yieldRatio == 1
        and healthy.cut.workedShare == 1 and healthy.hydraulicRatio == 1
        and healthy.hydraulicLoss == 0 and healthy.gearLoss == 0, "a sound header reads nominal")
    local effects = ADS_Utils.deserializeEffectSnapshot(ADS_Utils.serializeEffectSnapshot({
        IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = {value = -0.2},
        IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = {value = -0.4, metadata = {driveValue = -0.4, cylinderValue = -0.1}},
        IMPLEMENT_WORK_AREA_SKIP = {value = 0.25}, HEADER_YIELD_LOSS = {value = 0.08}
    }))
    local worn = estimate(corn, effects)
    near(worn.speedRatio, 0.6, "a leaking drive hose limits the harvest more than the knife")
    near(worn.hydraulicRatio, 0.9, "the cylinders keep their own speed")
    near(worn.cut.workedShare, 0.75, "the uncut edge narrows the cut")
    check(worn.cut.hasStrip and not worn.cut.hasGaps, "an uncut edge is a strip")
    near(worn.yieldRatio, 0.92, "worn picking units lose crop")
    effects.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER.metadata.driveValue = -1
    worn = estimate(corn, effects)
    check(worn.isStopped and worn.speedRatio == 0 and worn.cut.workedShare == 0, "a burst drive hose stops the header")
    check(estimate(auger, {HEADER_STOP = {value = 1}}).isStopped, "a failed mechanism stops the header")
    check(estimate(corn, {IMPLEMENT_GEAR_OIL_LEAK_RATE = {value = 0.0001}}).gearLoss > 0, "a gearbox leak loses oil")
    local damaged = estimate(auger, {HEADER_WORK_FAILURE = {value = 0.6}}).cut
    check(damaged.workedShare > 0 and damaged.workedShare < 1 and (damaged.hasGaps or damaged.hasStrip),
        "a damaged knife leaves crop behind")
    local entry = {id = 4, attachmentInspection = "7:header_a", conditionData = {}}
    equal(ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(entry)).attachmentInspection,
        "7:header_a", "a synced visit keeps its header inspection")
end

-- A spinning cutter can be raised. Its crack must not become an input
-- to the work penalty or the hydraulic motor's flow multiplier.
do
    local vp, savedHydraulics = ADS_VehiclePerformance, ADS_Hydraulic
    ADS_Hydraulic = nil
    dofile("scripts/core/ADS_Hydraulic.lua")
    local header = makePlow({uniqueId = "speed_fd250", spec_plow = false, spec_cutter = {},
        configFileName = "data/vehicles/macDon/fd250/fd250.xml", workshopMethods = getImplementMethods()})
    local motor = {getMaximumForwardSpeed = function() return 40 / 3.6 end}
    local host = {spec_motorized = {}, spec_AdvancedDamageSystem = {activeBreakdowns = {}},
        spec_combine = {attachedCutters = {[header] = true}}, getMotor = function() return motor end,
        getIsTurnedOn = function(self) return self.running end}
    header.attacherVehicle = host
    header.doCheckSpeedLimit = function(self) return host.running and self:getIsLowered() end
    local function cutterLimit(self, onlyIfWorking)
        local active = self:doCheckSpeedLimit()
        return (onlyIfWorking == nil or (onlyIfWorking and active)) and 12 or math.huge, active
    end
    header.getSpeedLimit = Utils.overwrittenFunction(cutterLimit, AdvancedDamageSystemImplement.getSpeedLimit)
    local otherLimit
    local function native(_, onlyIfWorking)
        local speed, active = header:getSpeedLimit(onlyIfWorking)
        if otherLimit then return math.min(speed, otherLimit), true end
        return speed, active
    end
    local function verify(running, lowered, expected, label)
        host.running, header.isLoweredFlag = running, lowered
        local speed, active = vp.getSpeedLimitOverwrite(host, native, true)
        equal(active, expected ~= math.huge, label .. " flag")
        if expected == math.huge then
            equal(speed, math.huge, label .. " native unlimited sentinel")
        else
            near(speed, expected, label)
        end
        near(math.min(speed, 40), math.min(expected, 40), label .. " motor bound")
    end
    verify(true, false, math.huge, "healthy headland")
    check(header:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 1}), "cracked header")
    for _, server in ipairs({true, false}) do
        host.isServer = server
        verify(false, false, math.huge, "parked drive")
        verify(true, true, 4.8, "one work penalty")
        verify(true, false, math.huge, "no road cap while spinning")
        otherLimit = 9
        verify(true, false, 9, "a stricter implement keeps its limit")
        otherLimit = nil
    end
    equal(vp.getSpeedLimitOverwrite(host, native, false), math.huge, "no road cap in a false query")
    host.isServer = true
    local motorId = ADS_Hydraulic.FUNCTIONS.MOTOR
    host.spec_AdvancedDamageSystem.hydraulicState = {flowRatios = {[motorId] = 0},
        consumers = {{object = header, functionId = motorId}}}
    verify(true, false, math.huge, "starved reel does not limit transport")
    verify(true, true, math.min(4.8, 12 * ADS_Hydraulic.getMotorSpeedFactor(0)), "working hydraulic limit")
    host.spec_AdvancedDamageSystem.hydraulicState = nil
    check(header:addBreakdown("IMPLEMENT_HYDRAULIC_HOSES_FAILURE", {breakdownProgress = 1}), "burst draper hose")
    verify(true, true, 0, "burst hose stops work")
    verify(true, false, math.huge, "lifting a stopped drive does not limit transport")
    header:removeBreakdown("IMPLEMENT_FRAME_FAILURE")
    verify(true, false, math.huge, "burst hose before shutdown")
    otherLimit = 9
    verify(true, false, 9, "burst hose cannot stop another implement")
    otherLimit = nil
    check(header:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 1}), "restore crack")
    header.attacherVehicle = {getRootVehicle = function() return host end}
    verify(true, false, math.huge, "trailer with the same root")
    host.spec_combine.attachedCutters[header], header.attacherVehicle = nil, nil
    verify(false, false, math.huge, "detached cutter")
    header:onDelete()
    ADS_Hydraulic = savedHydraulics
end

local function testMountedHarvester()
    local headers, vp = ADS_Headers, ADS_VehiclePerformance
    local tractor = {
        spec_motorized = {}, spec_AdvancedDamageSystem = {}, spec_attacherJoints = {attachedImplements = {}},
        getIsAIActive = function() return true end,
        stopCurrentAIJob = function(self) self.stopped = true end
    }
    local receiver = {
        spec_combine = {attachedCutters = {}}, spec_attachable = {}, spec_AdvancedDamageSystemImplement = {},
        getAttacherVehicle = function(self) return self.parent end, parent = tractor,
        getIsADSExcluded = AdvancedDamageSystemImplement.getIsADSExcluded,
        getIsTurnedOn = function(self) return self.running end, running = true,
        setIsTurnedOn = function(self, active) self.running = active end
    }
    local header = makePlow({uniqueId = "kemper", spec_plow = false, workshopMethods = getImplementMethods(),
        configFileName = "data/vehicles/kemper/plus345/plus345.xml",
        spec_cutter = {workAreaParameters = {combineVehicle = receiver}}})
    header.getRootVehicle = function() return tractor end
    header.attacherVehicle = receiver
    receiver.spec_combine.attachedCutters[header] = header
    equal(headers.getAttachedHeader(tractor), nil, "empty tractor before hitching")
    tractor.spec_attacherJoints.attachedImplements[1] = {object = receiver}
    headers.onImplementAttached(receiver, tractor)
    check(receiver:getIsADSExcluded(), "LH II has no independent ADS simulation")
    equal(headers.getCombine(header), tractor, "mounted harvester uses tractor power")
    equal(headers.getAttachedHeader(tractor), header, "tractor finds registered Kemper")
    local function rows(_, vehicles) return vehicles end
    local visible = ADS_Main.setWorkshopVehicles({}, rows, {tractor, receiver, header})
    equal(#visible, 2, "one workshop entry for tractor and cutter, LH II remains independent")
    equal(visible[2], receiver, "do not hide the intermediate implement")
    tractor.isServer, receiver.isServer = true, true
    local order = {status = ADS_Maintenance.WORK_ORDER_STATUS.RUNNING}
    tractor.spec_AdvancedDamageSystem.workOrder = order
    local function allow() return true end
    for _, hitch in ipairs({receiver, header}) do
        equal(AdvancedDamageSystemImplement.isDetachAllowed(hitch, allow), false, "local hitch locked")
        equal(ADS_Main.detachImplementByObject(hitch:getAttacherVehicle(), allow, hitch, false), false, "server hitch locked")
    end
    tractor.spec_AdvancedDamageSystem.workOrder = nil
    equal(ADS_Main.detachImplementByObject(tractor, allow, receiver, false), true, "order releases LH II")
    local mount = headers.getServiceMount(header)
    check(header:addBreakdown("HEADER_FEED_FAILURE", {breakdownProgress = 0.6}), "partial Kemper feed failure")
    near(header:getSpeedLimit(true), 12, "native cutter limit preserved")
    near(vp.getHarvestWorkSpeedLimit(receiver, 12), 12, "no penalty at LH II")
    near(vp.getHarvestWorkSpeedLimit(tractor, 12), 7.2, "penalty applied at tractor")
    near(vp.getHarvestWorkSpeedLimit(tractor, 10), 6, "Kemper nominal speed")
    dofile("scripts/core/ADS_AIWorker.lua")
    near(ADS_AIWorker.getAiWorkerImplementSpeedLimit(tractor), 7.2, "worker includes second hitch once")
    tractor.getMotor = function() return {getMaximumForwardSpeed = function() return 40 / 3.6 end} end
    check(header:addBreakdown("IMPLEMENT_FRAME_FAILURE", {breakdownProgress = 1}), "mounted frame cracked")
    header.doCheckSpeedLimit = function(self) return receiver.running and self:getIsLowered() end
    header.isLoweredFlag = false
    equal(ADS_AIWorker.getAiWorkerImplementSpeedLimit(tractor), math.huge, "raised Kemper does not cap the tractor")
    header.isLoweredFlag = true
    near(ADS_AIWorker.getAiWorkerImplementSpeedLimit(tractor), 4.8, "Kemper uses the strongest work limit once")
    header:removeBreakdown("IMPLEMENT_FRAME_FAILURE")
    receiver.running = false
    near(vp.getHarvestWorkSpeedLimit(tractor, 12), 12, "transport ignores feed failure")
    receiver.running = true
    local headerDrive = header.spec_AdvancedDamageSystemImplement.components.headerDrive
    headerDrive.installed = false
    check(headers.getWorkingWarning(header, tractor, false, true), "missing header drive is a restriction")
    equal(headers.getWorkingWarning(header, tractor, true, false), nil, "missing header drive is not a fault")
    headerDrive.installed = true
    check(header:addBreakdown("HEADER_DISCS_FAILURE", {breakdownProgress = 1}), "seized Kemper discs")
    local calls = 0
    local function native() calls = calls + 1 return 7, 7 end
    near(headers.processArea(header, native, {}, 16), 0, "seized before crop removal")
    equal(calls, 0, "native cutter untouched")
    check(headers.getWorkingWarning(header, tractor), "command comes from LH II")
    check(headers.getWorkingWarning(header, tractor, true, false), "header discs failure is a fault")
    equal(headers.getWorkingWarning(header, tractor, false, true), nil, "header discs failure is not a restriction")
    vp.syncDisableAiWorkersForImplement(header)
    check(tractor.stopped and not receiver.running, "stop tractor job and mounted mechanism")
    receiver.running = true
    receiver.parent = nil
    header.spec_AdvancedDamageSystemImplement.workOrder = order
    equal(ADS_Main.attachImplementFromInfo(tractor, allow, {attachable = receiver}), false, "header order blocks hitching LH II")
    header.spec_AdvancedDamageSystemImplement.workOrder = nil
    check(not headers.isServiceMountCurrent(header, mount), "dropping LH II cancels pending field work")
    equal(headers.getCombine(header), nil, "unpowered adapter")
    receiver.parent = tractor
    receiver.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = true
    equal(headers.getCombine(header), nil, "explicit exclusion respected")
    receiver.spec_AdvancedDamageSystemImplement.isExcludedByPlayer = false
    receiver.spec_combine.attachedCutters[header] = nil
    equal(headers.getCombine(header), nil, "registration required")
    receiver.spec_combine.attachedCutters[header] = header
    header.attacherVehicle = {getAttacherVehicle = function() return tractor end}
    equal(headers.getAttachedHeader(tractor), nil, "trailer cannot inherit stale cutter registration")
    near(vp.getHarvestWorkSpeedLimit(tractor, 12), 12, "transport on same tractor")
    tractor.spec_attacherJoints.attachedImplements[1] = nil
    equal(headers.getAttachedHeader(tractor), nil, "no retained harvester after detachment")
end
testMountedHarvester()

local function testHeaderTracks()
    local oldLocalToLocal = localToLocal
    localToLocal = function(node) return node.x, 0, 0 end
    local function tyre(x, width)
        return {node = {x = x}, width = width}
    end
    local host = {rootNode = 1, spec_wheels = {wheels = {
        {destruction = {destructionNodes = {tyre(-1.5, 1), tyre(-2.5, 1)}}},
        {destruction = {destructionNodes = {tyre(1.5, 1), tyre(2.5, 1)}}}
    }}}
    local area = {start = {x = 4}, width = {x = -4}}
    local spec, knife = {}, {kind = "auger"}
    local function window(progress)
        return ADS_Headers.getCutWindow(knife, 0, progress, 0, spec, host, area)
    end
    local a, b = window(0.25)
    near(a + b, 1, "duals leave the widest gap at dead center")
    a, b = window(0.75)
    check(a >= 0.375 and b <= 0.625, "strip grows between tyres while it fits")
    a, b = window(1)
    near(b - a, 0.32, "insufficient clearance does not truncate damage")
    host.rootNode = 2
    host.spec_wheels.wheels = {
        {destruction = {destructionNodes = {tyre(-1.5, 1), tyre(1.5, 1)}}},
        {destruction = {destructionNodes = {tyre(-1, 0.8), tyre(1.9, 0.8)}}}
    }
    a, b = window(0.25)
    near((a + b) / 2, 0.875, "new combine and reversed area account for rear tyres")
    local corn = {kind = "corn", rows = 8}
    for _, progress in ipairs({0.25, 0.55}) do
        a, b = ADS_Headers.getCutWindow(corn, 0, progress, 0, {}, host, area)
        check(a >= 0.75 and b <= 1, "corn favors clear rows over wheel tracks")
        near((b - a) * 8, progress == 0.25 and 1 or 2, "corn keeps whole rows")
    end
    host.rootNode, host.spec_wheels = 3, nil
    a, b = window(0.25)
    near(a + b, 1, "unknown wheel layout defaults to dead center")
    localToLocal = oldLocalToLocal
end
testHeaderTracks()

-- A first handover runs ownership generation after the profile is resolved.
-- A reload starts with the generic implement state before reading vehicle XML.
local function testHeaderHandover()
    dofile("scripts/ADS_UsedVehicles.lua")
    local methods = getImplementMethods()
    local M = ADS_Consumables
    local prefix = "vehicles.vehicle(0).ADSImplement.consumables."
    local sequence = 0
    local function load(path, xml, property)
        sequence = sequence + 1
        local header = makePlow({uniqueId = "handover_" .. sequence, spec_plow = false, spec_cutter = {},
            configFileName = path, workshopMethods = methods, xmlFile = xml, firstHandover = xml == nil, propertyState = property})
        local spec = header.spec_AdvancedDamageSystemImplement
        check(spec._hasLoadedADSState, path .. " registered and initialized")
        return header, spec.consumables
    end
    local fd = "data/vehicles/macDon/fd250/fd250.xml"
    local header, state = load(fd, nil, VehiclePropertyState.LEASED)
    equal(M.getFluidCapacity(header, "gearOil"), 6, "MacDon gearbox capacity")
    equal(M.getFluidCapacity(header, "hydraulicOil"), 95, "MacDon hydraulic capacity")
    check(state.gearOil and state.hydraulicOil and state.hydraulicOilFilter, "FD250 handover keeps oils and filter")
    for _, key in ipairs({"gearOil", "hydraulicOil", "hydraulicOilFilter"}) do
        equal(state[key].lastReplacementOperatingHours, 0, "FD250 factory counter " .. key)
    end
    local saved = makeXml()
    state.gearOil.level = 0.62
    state.hydraulicOil.quality = 0.71
    state.hydraulicOilFilter.clogging = 0.35
    header:saveToXMLFile(saved, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
    near(saved.data[prefix .. "gearOil#level"], 0.62, "first save contains gearbox level")
    header:onDelete()
    local loaded, restored = load(fd, saved)
    near(restored.gearOil.level, 0.62, "reload gearbox level")
    near(restored.hydraulicOil.quality, 0.71, "reload hydraulic quality")
    near(restored.hydraulicOilFilter.clogging, 0.35, "reload hydraulic filter")
    loaded:onDelete()

    -- Early saves only recorded grease and fasteners. Retain the old values
    -- and supply factory defaults for the missing header equipment.
    local legacy = makeXml()
    legacy.data[prefix .. "implementBearingLubrication#level"] = 0.43
    legacy.data[prefix .. "implementFasteners#level"] = 0.87
    local recovered, defaults = load(fd, legacy, VehiclePropertyState.LEASED)
    near(defaults.implementBearingLubrication.level, 0.43, "legacy grease preserved")
    near(defaults.implementFasteners.level, 0.87, "legacy fasteners preserved")
    near(defaults.gearOil.level, 1, "legacy gearbox starts full")
    near(defaults.hydraulicOil.level, 1, "legacy hydraulic tank starts full")
    check(defaults.hydraulicOilFilter.installed, "legacy hydraulic filter installed")
    recovered:onDelete()

    local count = 0
    for identity, entry in pairs(ADS_VehicleCatalog.vehicles) do
        local profile = entry.features and entry.features.header
        if profile ~= nil then
            local path = identity:gsub("^basegame:", "")
            local machine, fluids = load(path)
            local xml = makeXml()
            local expected = {gearOil = profile.gearOilLiters or 0, hydraulicOil = profile.hydraulicOilLiters or 0}
            for key, liters in pairs(expected) do
                equal(M.getFluidCapacity(machine, key), liters, identity .. " capacity " .. key)
                equal(M.isConsumableApplicable(machine, key), liters > 0, identity .. " applicable " .. key)
                if liters > 0 then fluids[key].level = 0.68 end
            end
            local filter = expected.hydraulicOil > 0 and profile.hasHydraulicFilter == true
            equal(M.isConsumableApplicable(machine, "hydraulicOilFilter"), filter, identity .. " filter")
            if filter then fluids.hydraulicOilFilter.installed = false end
            machine:saveToXMLFile(xml, "vehicles.vehicle(0).AdvancedDamageSystemImplement")
            machine:onDelete()
            local copy, reloaded = load(path, xml)
            for key, liters in pairs(expected) do
                local level = liters > 0 and 0.68 or nil
                equal(xml.data[prefix .. key .. "#level"], level, identity .. " saved " .. key)
                equal(reloaded[key] and reloaded[key].level, level, identity .. " restored " .. key)
            end
            equal(xml.data[prefix .. "hydraulicOilFilter#installed"] ~= nil, filter, identity .. " filter saved")
            equal(reloaded.hydraulicOilFilter ~= nil, filter, identity .. " filter restored")
            if filter then equal(reloaded.hydraulicOilFilter.installed, false, identity .. " removed filter") end
            copy:onDelete()
            count = count + 1
        end
    end
    check(count >= 48, "all stock header variants covered")
end
testHeaderHandover()

local function testHeaderContracts()
    dofile("scripts/core/workshop/ADS_RepairContracts.lua")
    local contracts, maintenance = ADS_RepairContracts, ADS_Maintenance
    local types, dealer = maintenance.PROCEDURE_TYPES, AdvancedDamageSystem.WORKSHOP.DEALER
    local oil, chain = "gearOil", "implementChainLubrication"
    local fd = "data/vehicles/macDon/fd250/fd250.xml"
    local freeFlow = "data/vehicles/masseyFerguson/freeFlow25FT/freeFlow25FT.xml"
    local function header(path, id)
        local machine = makePlow({uniqueId = "contract_" .. id, configFileName = path,
            spec_plow = false, spec_cutter = {}, firstHandover = true, workshopMethods = getImplementMethods()})
        machine.getLastSpeed = function() return 0 end
        machine.getIsOperating = function() return false end
        machine.getPrice = function() return path == fd and 144500 or 42500 end
        return machine
    end
    local dispose = ADS_UsedFluids.disposeServiceFluidServer
    ADS_UsedFluids.disposeServiceFluidServer = noop
    local function service(path, key, seed, expected, label)
        local machine = header(path, expected)
        local ok, reason = contracts.prepareVehicle(machine, {kind = "maintenance", severity = 2,
            seed = seed, targets = {{consumable = key}}})
        check(ok, "prepare " .. key .. " contract: " .. tostring(reason))
        local quote = contracts.getQuote(machine)
        equal(#quote.items, 1, "only the requested header service is quoted")
        local item = quote.items[1]
        equal(item.consumableId, key, "contract names the correct consumable")
        equal(item.nameKey, label, "header service label")
        equal(item.procedure, expected, "contract selects the service from the actual deficit")
        local work = {type = item.procedure, targetId = item.consumableId}
        equal(maintenance.quoteProcedure(machine, work, dealer).reason, contracts.WORK_LOCK_REASON,
            "service requires customer approval")
        check(contracts.authorize(machine), "authorize header work")
        local state = ADS_WorkshopState
        local payload = assert(state.serializeData(contracts.getContract(machine)))
        check(state.applySync(contracts.STATE_MODULE, "vehicle", machine.uniqueId, 1, payload), "contract state round-trip")
        equal(contracts.getStatus(machine).state, "open", "service pending after sync")
        local started, order = maintenance.submitWorkOrder(machine, dealer, {work}, false)
        check(started, "accept quoted header procedure: " .. tostring(order))
        check(item.price > 0, "header service is priced")
        near(order.totalPrice, quote.marketPrice, "dealer charge matches the contract estimate")
        check(maintenance.forceFinishService(machine), "complete the actual workshop procedure")
        equal(contracts.getStatus(machine).state, "done", "service satisfies contract thresholds")
        equal(contracts.getQuote(machine).price, quote.price, "original offer remains fixed")
        check(contracts.release(machine), "release serviced header")
        machine:onDelete()
    end
    service(fd, oil, 203, types.TOP_UP_FLUID, "ads_ws_consumable_gear_oil")
    service(fd, oil, 9, types.REPLACE_FLUID, "ads_ws_consumable_gear_oil")
    service(freeFlow, chain, 203, types.LUBRICATE, "ads_ws_consumable_header_chain_grease")
    ADS_UsedFluids.disposeServiceFluidServer = dispose

    for path, key in pairs({[fd] = oil, [freeFlow] = chain}) do
        local machine = header(path, key)
        local operatingTime = machine.operatingTime
        local missing = key == oil and chain or oil
        local ok, reason = contracts.prepareVehicle(machine, {kind = "maintenance", seed = 203,
            targets = {{consumable = key}, {consumable = missing}}})
        check(not ok and reason == "targetNotApplicable", "reject a missing header option")
        equal(machine.operatingTime, operatingTime, "rejection precedes history generation")
        check(not contracts.isContractVehicle(machine), "no partial maintenance contract")
        check(contracts.prepareVehicle(machine, {kind = "maintenance", severity = 3, seed = 204}),
            "random header service")
        local seen = {}
        for _, item in ipairs(contracts.getQuote(machine).items) do seen[item.id] = true end
        check(seen[key] and not seen[missing], "random maintenance respects header equipment")
        contracts.release(machine)
        machine:onDelete()
    end
end
testHeaderContracts()

-- The hub shows what tuning alone does to the factory data, whatever is broken.
local function testTuningValues()
    local installed = {}
    local machine = {hasBreakdown = function(_, id) return installed[id] == true end}
    local performance, factory = ADS_VehiclePerformance, 40 / 3.6
    local function near(actual, expected, message)
        check(math.abs(actual - expected) < 0.0001, message)
    end
    near(performance.getTuningValue(machine, "ENGINE_TORQUE_MODIFIER"), 0, "no tuning, no change")
    near(performance.getTunedMaximumSpeed(machine, factory), factory, "factory speed")
    installed = {ENGINE_POWER_FIRMWARE = true, FIELD_TRANSMISSION_TUNING = true}
    near(performance.getTuningValue(machine, "ENGINE_TORQUE_MODIFIER"), 0.10, "power firmware")
    near(performance.getTuningValue(machine, "FUEL_CONSUMPTION_MODIFIER"), 0.10, "its consumption")
    near(performance.getTunedMaximumSpeed(machine, factory), factory * 0.96, "field settings are slower")
    installed = {ENGINE_ECONOMY_FIRMWARE = true, TRANSPORT_TRANSMISSION_TUNING = true}
    near(performance.getTuningValue(machine, "ENGINE_TORQUE_MODIFIER"), -0.05, "economy firmware")
    near(performance.getTunedMaximumSpeed(machine, factory), factory * 1.08, "transport settings are faster")
end
testTuningValues()

print(string.format("ADS_ImplementEffectsTest: %d checks passed", checks))

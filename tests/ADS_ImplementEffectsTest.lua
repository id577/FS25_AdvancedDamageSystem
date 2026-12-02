-- Base implement effects tests: registry/schemas, PowerConsumer draft force,
-- working speed limit, WorkArea strip/bounce skip + proxy node lifecycle,
-- lateral side pull force, network stream sync, console commands, and DebugPanel.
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
    JOINTTYPE_TRAILERLOW = 3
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
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_ImplementState.lua")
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
        hasProperty = function(_, path) return data[path] ~= nil end
    }
end

local function makePlow(opts)
    opts = opts or {}
    local obj = {
        isServer = opts.isServer ~= false,
        isClient = opts.isClient == true,
        isRegistered = true,
        isVehicleSaved = true,
        propertyState = VehiclePropertyState.OWNED,
        ownerFarmId = 1,
        uniqueId = opts.uniqueId or "plow_1",
        configFileName = opts.configFileName or "xml/mounted_plow.xml",
        rootNode = opts.rootNode or 10,
        lastSpeedKmh = opts.speedKmh or 10,
        isLoweredFlag = opts.isLowered ~= false,
        basePowerMult = opts.basePowerMult or 1.0,
        baseSpeedLimit = opts.baseSpeedLimit or 12.0,
        baseDoCheckSpeedLimit = opts.doCheckSpeedLimit ~= false,
        spec_plow = { rotationPart = { turnAnimation = "turn" } },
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
    obj.onLoad = AdvancedDamageSystemImplement.onLoad
    obj.onPostLoad = AdvancedDamageSystemImplement.onPostLoad
    obj.onLoadEnd = AdvancedDamageSystemImplement.onLoadEnd
    obj.onDelete = AdvancedDamageSystemImplement.onDelete
    obj.onUpdate = AdvancedDamageSystemImplement.onUpdate
    obj.onWriteStream = AdvancedDamageSystemImplement.onWriteStream
    obj.onReadStream = AdvancedDamageSystemImplement.onReadStream
    obj.onWriteUpdateStream = AdvancedDamageSystemImplement.onWriteUpdateStream
    obj.onReadUpdateStream = AdvancedDamageSystemImplement.onReadUpdateStream

    obj.getPowerMultiplier = Utils.overwrittenFunction(
        function(self) return self.basePowerMult end,
        AdvancedDamageSystemImplement.getPowerMultiplier
    )
    obj.getSpeedLimit = Utils.overwrittenFunction(
        function(self) return self.baseSpeedLimit, self.baseDoCheckSpeedLimit end,
        AdvancedDamageSystemImplement.getSpeedLimit
    )

    vehiclesByUniqueId[obj.uniqueId] = obj
    obj:onLoad()
    obj:onPostLoad({ xmlFile = opts.xmlFile or makeXml(), key = "vehicles.vehicle(0)", resetVehicles = false })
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
-- 7. CONSOLE COMMANDS & ADS_DEBUG_PANEL INTEGRATION
-- ==========================================================

check(registeredConsoleCommands["ads_implAddEffect"] ~= nil, "ads_implAddEffect registered")
check(registeredConsoleCommands["ads_implRemoveEffect"] ~= nil, "ads_implRemoveEffect registered")
check(registeredConsoleCommands["ads_implEffects"] ~= nil, "ads_implEffects registered")

local cmd = AdvancedDamageSystem.ConsoleCommands
local savedLocalPlayer = g_localPlayer
g_localPlayer = { getCurrentVehicle = function() return tractor end }
ADS_VehiclePerformance.clearDebugEffects(plow)

-- Test ads_implAddEffect with named + positional args and ads_addEffect domain auto-routing
cmd:implAddEffect("IMPLEMENT_DRAFT_FORCE_MODIFIER", "0.65")
near(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0.65,
    "ads_implAddEffect adds draft force effect to attached plow")

local skipId = tostring(ADS_VehiclePerformance.EffectRegistry.IMPLEMENT_WORK_AREA_SKIP.registryId)
cmd:addEffect(skipId, "0.35", "mode=2", "pos=0.7", "impl=1")
local autoSkip = ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP")
check(autoSkip ~= nil, "ads_addEffect auto-routes implement effect to attached plow")
near(autoSkip.value, 0.35, "auto-routed skip value")
equal(autoSkip.metadata.mode, 2, "auto-routed skip mode")
near(autoSkip.metadata.pos, 0.7, "auto-routed skip pos")

-- Invalid impl index rejected cleanly without mutating plow
cmd:implAddEffect("IMPLEMENT_SIDE_PULL", "0.5", "impl=9")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_SIDE_PULL"), nil, "out-of-range impl= rejected")

-- Valid side pull add + DebugPanel ACTIVE EFFECTS rendering check
cmd:implAddEffect("IMPLEMENT_SIDE_PULL", "0.5", "maxRatio=0.4")
plow.spec_AdvancedDamageSystemImplement.operatingState.hasWorkContact = true
plow.spec_AdvancedDamageSystemImplement.operatingState.speedKmh = 10.0
plow.lastSpeedKmh = 10.0
plow:onUpdate(16)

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
hudStates.effects = true
hudStates["effects:impl:plow_dbg"] = true
ADS_DebugPanel.setVisible(hud, true)
ADS_DebugPanel.drawActiveVehicleHUD(hud)

local sawImplEffectsHeader = false
local sawSidePullDetails = false
local sawDraftEffect = false
for _, line in ipairs(renderedTexts) do
    if line:find("[-] Lemken Juwel 8 (Implement | effects=3)", 1, true) ~= nil then
        sawImplEffectsHeader = true
    end
    if line:find("IMPLEMENT_SIDE_PULL", 1, true) ~= nil and line:find("sidePull{active:true", 1, true) ~= nil then
        sawSidePullDetails = true
    end
    if line:find("IMPLEMENT_DRAFT_FORCE_MODIFIER", 1, true) ~= nil and line:find("value:0.65", 1, true) ~= nil then
        sawDraftEffect = true
    end
end
check(sawImplEffectsHeader, "DebugPanel renders expanded Active Effects subsection for plow with effects=3")
check(sawSidePullDetails, "DebugPanel renders IMPLEMENT_SIDE_PULL runtime details")
check(sawDraftEffect, "DebugPanel renders IMPLEMENT_DRAFT_FORCE_MODIFIER entry")

cmd:implRemoveEffect("IMPLEMENT_DRAFT_FORCE_MODIFIER")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_DRAFT_FORCE_MODIFIER"), nil, "ads_implRemoveEffect clears single effect")
cmd:removeEffect(skipId)
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_WORK_AREA_SKIP"), nil, "ads_removeEffect auto-routes implement removal")
cmd:implEffects()
cmd:implRemoveEffect("all")
equal(ADS_VehiclePerformance.resolveEffect(plow, "IMPLEMENT_SIDE_PULL"), nil, "ads_implRemoveEffect all clears remaining debug effects")

g_localPlayer = savedLocalPlayer

-- Verify onDelete cleans up proxy nodes created by WorkArea skip
plow:onDelete()
check(not entityExists(proxyStart) and not entityExists(proxyWidth) and not entityExists(proxyHeight),
    "onDelete destroys WorkArea proxy TransformGroups")

print(string.format("ADS_ImplementEffectsTest: %d checks passed", checks))

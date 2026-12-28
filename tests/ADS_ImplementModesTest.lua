-- Phase 2 AdvancedDamageSystemImplement operating modes, hydraulic motion detection,
-- ADS_Components activity rule integration, and getDebugSnapshot / ADS_DebugPanel contract.
-- Run: python tests/run_tests.py ADS_ImplementModesTest.lua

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
    SPRAYER = 5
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

local fieldDataByCoord = {}
FSDensityMapUtil = {
    getFieldDataAtWorldPosition = function(x, _, z)
        local key = tostring(x) .. ":" .. tostring(z)
        local entry = fieldDataByCoord[key]
        if entry ~= nil then
            return entry.isOnField == true, entry.groundLayer or 0, entry.groundType or 0
        end
        return false, 0, 0
    end
}

ADS_Hydraulic = {
    getHydraulicAnimations = function(vehicle)
        return vehicle ~= nil and vehicle.mockHydraulicAnims or nil
    end
}

local missionTime = 10000
local vehiclesByUniqueId = {}
g_currentMission = {
    time = missionTime,
    getIsServer = function() return true end,
    getIsClient = function() return false end,
    vehicleSystem = {
        getVehicleByUniqueId = function(_, uniqueId)
            return vehiclesByUniqueId[uniqueId]
        end
    },
    environment = {
        daysPerPeriod = 1,
        currentDayInPeriod = 1,
        currentYear = 1,
        currentPeriod = 1,
        dayTime = 43200000,
        weather = {
            getCurrentWeatherType = function() return WeatherType.SUN end
        }
    }
}

g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"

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

local function advanceAndTick(vehicle, dtMs)
    setTime(missionTime + dtMs)
    ADS_Main:update(dtMs)
end

local function tickImplementDirect(vehicle, dtMs)
    if dtMs ~= nil and dtMs > 0 then
        setTime(missionTime + dtMs)
    end
    AdvancedDamageSystemImplement.updateScheduledSimulation(vehicle, dtMs or ADS_Config.MAIN.UPDATE_DELAY)
end

local function makeImplementVehicle(opts)
    opts = opts or {}
    local nextFlag = 1
    local vehicle = {
        uniqueId = opts.uniqueId or "imp_1",
        name = opts.name or "Test Implement",
        rootNode = opts.rootNode,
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
        speedFalse = opts.speedFalse or 0,
        lastSpeedQueries = {},
        onFieldFallback = opts.onFieldFallback == true,
        playingAnimations = opts.playingAnimations or {},
        mockHydraulicAnims = opts.mockHydraulicAnims,
        tipStateValue = opts.tipStateValue,
        dirtyCount = 0,
        updateCalls = {},
        spec_workArea = opts.spec_workArea,
        spec_foldable = opts.spec_foldable,
        spec_wheels = opts.spec_wheels,
        spec_powerTakeOffs = opts.spec_powerTakeOffs,
        spec_powerConsumer = opts.spec_powerConsumer,
        spec_connectionHoses = opts.spec_connectionHoses,
        spec_cylindered = opts.spec_cylindered,
        spec_plow = opts.spec_plow,
        spec_cultivator = opts.spec_cultivator,
        spec_trailer = opts.spec_trailer,
        spec_attachable = opts.spec_attachable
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
        table.insert(self.lastSpeedQueries, onlyIfMoved)
        if onlyIfMoved == true then
            return self.speedTrue
        end
        return self.speedFalse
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
    function vehicle:getTipState()
        return self.tipStateValue
    end

    vehicle.onLoad = AdvancedDamageSystemImplement.onLoad
    vehicle.onPostLoad = AdvancedDamageSystemImplement.onPostLoad
    vehicle.onLoadEnd = AdvancedDamageSystemImplement.onLoadEnd
    vehicle.onDelete = AdvancedDamageSystemImplement.onDelete
    vehicle.onUpdate = AdvancedDamageSystemImplement.onUpdate
    vehicle.onPostAttach = AdvancedDamageSystemImplement.onPostAttach
    vehicle.onPostDetach = AdvancedDamageSystemImplement.onPostDetach
    vehicle.onMovingToolChanged = AdvancedDamageSystemImplement.onMovingToolChanged
    vehicle.onFoldTimeChanged = AdvancedDamageSystemImplement.onFoldTimeChanged
    vehicle.setADSImplementPlayerExcluded = AdvancedDamageSystemImplement.setADSImplementPlayerExcluded
    vehicle.getIsADSImplementExcluded = AdvancedDamageSystemImplement.getIsADSImplementExcluded
    vehicle.adsImplementUpdate = function(self, dt, isInactive, calendarTime, operatingState)
        table.insert(self.updateCalls, {
            dt = dt,
            isInactive = isInactive,
            calendarTime = calendarTime,
            operatingMode = operatingState ~= nil and operatingState.operatingMode or nil
        })
        AdvancedDamageSystemImplement.adsImplementUpdate(self, dt, isInactive, calendarTime, operatingState)
    end

    return vehicle
end

local function makeAkp122Cultivator(uniqueId)
    local groundNode = {}
    nodeTranslations[groundNode] = { 10, 0, 20 }
    local area = {
        type = WorkAreaType.CULTIVATOR,
        requiresGroundContact = true,
        groundReferenceNode = { node = groundNode },
        mockActive = false,
        mockProcessing = false,
        lastProcessingTime = 0
    }
    local vehicle = makeImplementVehicle({
        uniqueId = uniqueId or "akp122",
        name = "Akpil AKP 122",
        rootNode = {},
        spec_cultivator = {},
        spec_workArea = { workAreas = { area } },
        spec_powerConsumer = { forceNode = 1 },
        spec_cylindered = { movingParts = {}, movingTools = {} },
        spec_foldable = { hasFoldingParts = false, foldingParts = {} },
        spec_wheels = {
            wheels = {
                { visualWheels = {}, physics = { radius = 0.07 } },
                { visualWheels = {}, physics = { radius = 0.07 } },
                { visualWheels = {}, physics = { radius = 0.07 } }
            }
        },
        spec_attachable = {
            inputAttacherJoints = { { jointType = AttacherJoints.JOINTTYPE_IMPLEMENT, topReferenceNode = {} } }
        }
    })
    return vehicle, area, groundNode
end

local function spawnAndRegister(vehicle)
    vehiclesByUniqueId[vehicle.uniqueId] = vehicle
    vehicle:onLoad(nil)
    vehicle:onPostLoad(nil)
    vehicle:onLoadEnd(nil)
    return vehicle
end

local function resetWorld(startTime)
    ADS_Main:deleteMap()
    vehiclesByUniqueId = {}
    sleepingNodes = {}
    fieldDataByCoord = {}
    setTime(startTime or 10000)
end

-- ==========================================================
-- 1. MODE TRANSITION CYCLE (RIGID 3-POINT CULTIVATOR & EDGE CASES)
-- ==========================================================

resetWorld(10000)
local akp, akpArea, akpGroundNode = makeAkp122Cultivator("akp122_1")
spawnAndRegister(akp)

-- Before first ADS_Main:update tick, simulationStatus is "waiting" with remainingMs=0.
local status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(akp)
equal(status, "waiting",
    "registered implement before first tick is waiting")
equal(remainingMs, 0,
    "registered implement before first tick has remainingMs=0")
equal(AdvancedDamageSystemImplement.getOperatingMode(akp), "STATIC",
    "initial detached cultivator mode is STATIC")
equal(AdvancedDamageSystemImplement.getComponentWearMode(akp), "passive",
    "initial detached cultivator wear mode is passive")

-- First tick starts INACTIVE_AFTER countdown in "waiting" for detached stationary implement.
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(akp)
equal(status, "waiting",
    "detached stationary implement stays waiting during INACTIVE_AFTER countdown")
equal(remainingMs, ADS_Config.MAIN.INACTIVE_AFTER,
    "detached stationary implement starts full INACTIVE_AFTER countdown")
equal(AdvancedDamageSystemImplement.getOperatingMode(akp), "STATIC",
    "detached stationary implement stays STATIC")
equal(AdvancedDamageSystemImplement.getComponentWearMode(akp), "passive",
    "detached stationary implement stays passive")

-- Detached & stationary transitions from "waiting" -> "inactive" after INACTIVE_AFTER.
local inactiveAfter = ADS_Config.MAIN.INACTIVE_AFTER
local inactiveDelay = ADS_Config.MAIN.INACTIVE_UPDATE_DELAY
advanceAndTick(akp, inactiveAfter - ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(akp)
equal(status, "waiting",
    "detached implement stays waiting just before INACTIVE_AFTER")
equal(remainingMs, ADS_Config.MAIN.UPDATE_DELAY,
    "detached implement reports remainingMs just before INACTIVE_AFTER")
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(akp)
equal(status, "inactive",
    "detached stationary implement transitions to inactive after INACTIVE_AFTER")
equal(remainingMs, 0,
    "detached stationary implement clears remainingMs once inactive")
equal(akp.spec_AdvancedDamageSystemImplement.adsUpdateSchedule.slow, true,
    "detached stationary implement sets slow schedule flag")

-- Slow tick runs after INACTIVE_UPDATE_DELAY with isInactive = true.
local callsBeforeSlow = #akp.updateCalls
setTime(missionTime + inactiveDelay)
ADS_Main:update(ADS_Config.MAIN.UPDATE_DELAY)
equal(#akp.updateCalls, callsBeforeSlow + 1, "slow tick invokes adsImplementUpdate after INACTIVE_UPDATE_DELAY")
equal(akp.updateCalls[#akp.updateCalls].isInactive, true, "slow tick passes isInactive=true")

-- Attach to tractor while stationary -> wakes immediately to "active" and stays active past INACTIVE_AFTER.
local tractor = { uniqueId = "trac_1", spec_motorized = {} }
akp.attacherVehicle = tractor
akp.rootVehicle = tractor
akp.chainLowered = false
akp.lowered = false
akp:onPostAttach(tractor, 1, 1, false)
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(AdvancedDamageSystemImplement.getSimulationStatus(akp), "active",
    "attaching wakes implement back to active")
equal(AdvancedDamageSystemImplement.getOperatingMode(akp), "STATIC",
    "attached stationary implement is STATIC")
equal(AdvancedDamageSystemImplement.getComponentWearMode(akp), "passive",
    "attached stationary implement wear mode is passive")

for _ = 1, 5 do
    advanceAndTick(akp, inactiveAfter)
end
equal(AdvancedDamageSystemImplement.getSimulationStatus(akp), "active",
    "attached stationary implement stays active on 250ms queue past INACTIVE_AFTER")
equal(akp.spec_AdvancedDamageSystemImplement.adsUpdateSchedule.slow, false,
    "attached stationary implement does not enter slow schedule")

-- Lifting/lowering 3-point hitch while tractor is stationary:
-- getLastSpeed(true) == 0 while getLastSpeed(false) == 2.0 -> stays STATIC & no hydraulic motion.
akp.speedTrue = 0
akp.speedFalse = 2.0
akp.chainLowered = true
akp.lowered = true
akp.lastSpeedQueries = {}
g_currentMission.adsInitialSetup = {vehicles = {[akp] = {implementRuntimeMs = 0}}}
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(g_currentMission.adsInitialSetup.vehicles[akp] ~= nil, true, "stationary implement still eligible for setup")
equal(akp.lastSpeedQueries[#akp.lastSpeedQueries], true,
    "implement speed query passes onlyIfMoved=true")
local akpState = AdvancedDamageSystemImplement.getOperatingState(akp)
equal(akpState.speedKmh, 0, "stationary hitch lift/lower reports 0 km/h")
equal(akpState.isMoving, false, "stationary hitch lift/lower is not moving")
equal(akpState.operatingMode, "STATIC", "stationary hitch lift/lower stays STATIC")
equal(akpState.componentWearMode, "passive", "stationary hitch lift/lower stays passive")
equal(akpState.hasHydraulicMotion, false, "rigid cultivator hitch lift/lower has no hydraulic motion")

-- Driving lifted on road -> TRANSPORT / "idle".
akp.chainLowered = false
akp.lowered = false
akp.speedTrue = 14.0
akp.speedFalse = 14.0
akpArea.mockActive = false
akpArea.mockProcessing = false
akpArea.lastProcessingTime = 0
fieldDataByCoord["10:20"] = { isOnField = false, groundType = 0 }
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.operatingMode, "TRANSPORT", "driving lifted enters TRANSPORT")
equal(g_currentMission.adsInitialSetup.vehicles[akp].implementRuntimeMs, ADS_Config.MAIN.UPDATE_DELAY,
    "transport counts real time even without a native hour meter")
equal(akpState.componentWearMode, "idle", "driving lifted has idle wear mode")
equal(akpState.isMoving, true, "driving lifted marks isMoving")
equal(akpState.hasWorkContact, false, "driving lifted has no work contact")

-- Lowered & moving on first pass (isOnField = true, fresh lastProcessingTime within 350 ms) -> WORK_CONTACT ("processing").
akp.chainLowered = true
akp.lowered = true
akp.speedTrue = 9.5
akpArea.mockActive = true
akpArea.mockProcessing = false
fieldDataByCoord["10:20"] = { isOnField = true, groundType = 1 }
akpArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY - 100
akp.getIsOperating = function() return true end
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(g_currentMission.adsInitialSetup.vehicles[akp].implementRuntimeMs, 2 * ADS_Config.MAIN.UPDATE_DELAY,
    "simultaneous work contact, movement and native operation count only once")
akp.getIsOperating = nil
g_currentMission.adsInitialSetup = nil
equal(akpState.operatingMode, "WORK_CONTACT", "first pass on field enters WORK_CONTACT")
equal(akpState.componentWearMode, "active", "first pass on field has active wear mode")
equal(akpState.hasWorkContact, true, "first pass sets hasWorkContact")
equal(akpState.workContactSource, "processing", "fresh lastProcessingTime uses processing source")
equal(akpState.isOnFieldSoil, true, "first pass on field sets isOnFieldSoil")

-- Repeated pass over already-cultivated field (lastProcessingTime = 0, isOnField = true, getIsWorkAreaActive == true)
-- -> STILL WORK_CONTACT ("fieldSoil") / "active".
akpArea.lastProcessingTime = 0
akpArea.mockActive = true
akpArea.mockProcessing = false
fieldDataByCoord["10:20"] = { isOnField = true, groundType = 2 }
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.operatingMode, "WORK_CONTACT", "second pass over cultivated field stays WORK_CONTACT")
equal(akpState.componentWearMode, "active", "second pass over cultivated field stays active")
equal(akpState.hasWorkContact, true, "second pass keeps hasWorkContact")
equal(akpState.workContactSource, "fieldSoil", "second pass uses fieldSoil source")
equal(akpState.isOnFieldSoil, true, "second pass keeps isOnFieldSoil")

-- Lowered & moving on asphalt road (isOnField = false, lastProcessingTime = 0) -> TRANSPORT / "idle" (NOT WORK_CONTACT).
fieldDataByCoord["10:20"] = { isOnField = false, groundType = 0 }
akpArea.lastProcessingTime = 0
akpArea.mockActive = true
akpArea.mockProcessing = false
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.operatingMode, "TRANSPORT", "lowered & moving on asphalt road is TRANSPORT")
equal(akpState.componentWearMode, "idle", "lowered & moving on asphalt road is idle")
equal(akpState.hasWorkContact, false, "lowered & moving on asphalt road has no work contact")
equal(akpState.workContactSource, nil, "lowered & moving on asphalt road clears workContactSource")

-- Lowered & stationary on field (speedKmh <= 0.5) -> STATIC / "passive".
fieldDataByCoord["10:20"] = { isOnField = true, groundType = 1 }
akpArea.mockActive = true
akpArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY
akp.speedTrue = 0.5
advanceAndTick(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.isMoving, false, "speedKmh == 0.5 is not moving")
equal(akpState.operatingMode, "STATIC", "lowered & stationary on field is STATIC")
equal(akpState.componentWearMode, "passive", "lowered & stationary on field is passive")
equal(akpState.hasWorkContact, false, "lowered & stationary on field has no work contact")

-- Plow creating field on wild grass (isOnField = false, fresh lastProcessingTime within 350 ms window)
-- -> WORK_CONTACT (workContactSource == "processing").
local plowNode = {}
nodeTranslations[plowNode] = { 30, 0, 40 }
fieldDataByCoord["30:40"] = { isOnField = false, groundType = 0 }
local plowArea = {
    type = WorkAreaType.PLOW,
    requiresGroundContact = true,
    groundReferenceNode = { node = plowNode },
    mockActive = true,
    mockProcessing = false,
    lastProcessingTime = 0
}
local plow = makeImplementVehicle({
    uniqueId = "plow_1",
    name = "Reversible Plow",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 8.0,
    spec_workArea = { workAreas = { plowArea } },
    spec_plow = { rotationPart = { turnAnimation = "turnPlow" } },
    spec_foldable = { foldingParts = { { animationName = "foldPlow", animCharSet = 0 } } }
})
spawnAndRegister(plow)
plowArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY - 200
tickImplementDirect(plow, ADS_Config.MAIN.UPDATE_DELAY)
local plowState = AdvancedDamageSystemImplement.getOperatingState(plow)
equal(plowState.operatingMode, "WORK_CONTACT", "plow creating field on grass enters WORK_CONTACT")
equal(plowState.workContactSource, "processing", "plow creating field uses processing source")
equal(plowState.isOnFieldSoil, false, "wild grass reports isOnFieldSoil=false")
equal(plowState.componentWearMode, "active", "plow creating field is active")

-- Processing window expiry (> 350 ms) with isOnField = false drops back to TRANSPORT.
plowArea.lastProcessingTime = missionTime - ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS - 1
tickImplementDirect(plow, 0)
-- Advance time by 1 ms on a new sample so updateScheduledSimulation runs.
plowArea.lastProcessingTime = missionTime - ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS
tickImplementDirect(plow, 1)
equal(plowState.operatingMode, "TRANSPORT", "expired processing window off-field drops to TRANSPORT")
equal(plowState.hasWorkContact, false, "expired processing window off-field clears hasWorkContact")

-- Detached sleeping body with stale lastSpeed (getIsSleeping(rootNode) == true) -> speedKmh == 0 -> STATIC.
akp.attacherVehicle = nil
akp.rootVehicle = nil
akp.chainLowered = false
akp.lowered = false
akp:onPostDetach(tractor, akp)
akp.speedTrue = 6.2
sleepingNodes[akp.rootNode] = true
tickImplementDirect(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.speedKmh, 0, "sleeping detached body clamps stale speed to 0")
equal(akpState.isMoving, false, "sleeping detached body is not moving")
equal(akpState.operatingMode, "STATIC", "sleeping detached body is STATIC")
equal(akpState.componentWearMode, "passive", "sleeping detached body is passive")

-- Rolling awake detached body uses speed -> TRANSPORT.
sleepingNodes[akp.rootNode] = false
tickImplementDirect(akp, ADS_Config.MAIN.UPDATE_DELAY)
equal(akpState.speedKmh, 6.2, "awake detached body reads getLastSpeed(true)")
equal(akpState.operatingMode, "TRANSPORT", "rolling detached body is TRANSPORT")

-- Broadcast workArea with requiresGroundContact == false (sprayer/spreader) does NOT trigger WORK_CONTACT.
local sprayArea = {
    type = WorkAreaType.SPRAYER,
    requiresGroundContact = false,
    mockActive = true,
    mockProcessing = true,
    lastProcessingTime = missionTime
}
local sprayer = makeImplementVehicle({
    uniqueId = "sprayer_1",
    name = "Mounted Sprayer",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = false,
    lowered = false,
    speedTrue = 12.0,
    onFieldFallback = true,
    spec_workArea = { workAreas = { sprayArea } }
})
spawnAndRegister(sprayer)
sprayArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY
tickImplementDirect(sprayer, ADS_Config.MAIN.UPDATE_DELAY)
local sprayerState = AdvancedDamageSystemImplement.getOperatingState(sprayer)
equal(sprayerState.hasWorkContact, false, "sprayer with requiresGroundContact=false has no WORK_CONTACT")
equal(sprayerState.operatingMode, "TRANSPORT", "moving sprayer without ground contact stays TRANSPORT")
equal(sprayerState.componentWearMode, "idle", "moving sprayer without ground contact stays idle")

-- ==========================================================
-- 2. HYDRAULIC_MOTION DETECTION (SERVER/DEDI-SAFE, NO SAMPLES)
-- ==========================================================

resetWorld(50000)

-- Note: None of these vehicles define .samples or .isHydraulicSamplePlaying.
-- (a) Foldable animation playing -> HYDRAULIC_MOTION ("fold").
local folder = makeImplementVehicle({
    uniqueId = "fold_1",
    name = "Folding Cultivator",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_foldable = {
        foldMoveDirection = 0,
        foldAnimTime = 0.25,
        foldingParts = { { animationName = "foldParts", animCharSet = 0 } }
    }
})
spawnAndRegister(folder)
local folderState = AdvancedDamageSystemImplement.getOperatingState(folder)
equal(folder.spec_AdvancedDamageSystemImplement.implementCapabilities.hasFoldable, true, "folder hasFoldable")
equal(folder.spec_AdvancedDamageSystemImplement.implementCapabilities.hasHydraulicCylinders, true, "folder hasHydraulicCylinders")

folder.playingAnimations["foldParts"] = true
tickImplementDirect(folder, ADS_Config.MAIN.UPDATE_DELAY)
equal(folderState.operatingMode, "HYDRAULIC_MOTION", "fold animation playing triggers HYDRAULIC_MOTION")
equal(folderState.componentWearMode, "active", "fold animation sets active wear mode")
equal(folderState.hasHydraulicMotion, true, "fold animation sets hasHydraulicMotion")
equal(folderState.hydraulicMotionSource, "fold", "fold animation sets source='fold'")

-- (b) Foldable delayedLowering: foldMoveDirection ~= 0 while animation NOT playing & animCharSet == 0
-- -> must NOT false-trigger HYDRAULIC_MOTION.
folder.playingAnimations["foldParts"] = false
folder.spec_foldable.foldMoveDirection = 1
tickImplementDirect(folder, ADS_Config.MAIN.UPDATE_DELAY)
equal(folderState.hasHydraulicMotion, false, "delayedLowering with animCharSet==0 does not false-trigger hydraulic motion")
equal(folderState.operatingMode, "STATIC", "delayedLowering stationary stays STATIC")

-- Foldable animCharSet ~= 0 with foldMoveDirection ~= 0 -> triggers HYDRAULIC_MOTION ("fold").
folder.spec_foldable.foldingParts[1].animCharSet = 3
tickImplementDirect(folder, ADS_Config.MAIN.UPDATE_DELAY)
equal(folderState.operatingMode, "HYDRAULIC_MOTION", "active animCharSet with foldMoveDirection triggers HYDRAULIC_MOTION")
equal(folderState.hydraulicMotionSource, "fold", "animCharSet fold sets source='fold'")
folder.spec_foldable.foldMoveDirection = 0
folder.spec_foldable.foldingParts[1].animCharSet = 0

-- (c) Plow rotationPart.turnAnimation playing -> HYDRAULIC_MOTION ("plow").
local turnPlow = makeImplementVehicle({
    uniqueId = "plow_turn",
    name = "Turnable Plow",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_plow = { rotationPart = { turnAnimation = "turnPlow" } }
})
spawnAndRegister(turnPlow)
turnPlow.playingAnimations["turnPlow"] = true
tickImplementDirect(turnPlow, ADS_Config.MAIN.UPDATE_DELAY)
local turnPlowState = AdvancedDamageSystemImplement.getOperatingState(turnPlow)
equal(turnPlowState.operatingMode, "HYDRAULIC_MOTION", "plow turnAnimation triggers HYDRAULIC_MOTION")
equal(turnPlowState.hydraulicMotionSource, "plow", "plow turnAnimation sets source='plow'")
turnPlow.playingAnimations["turnPlow"] = false
tickImplementDirect(turnPlow, ADS_Config.MAIN.UPDATE_DELAY)
equal(turnPlowState.operatingMode, "STATIC", "stopped plow turnAnimation returns to STATIC")

-- (d) Trailer TIPSTATE_OPENING / TIPSTATE_CLOSING -> HYDRAULIC_MOTION ("trailer"); TIPSTATE_OPEN -> STATIC.
local tipper = makeImplementVehicle({
    uniqueId = "tipper_1",
    name = "Tipper Trailer",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    tipStateValue = Trailer.TIPSTATE_CLOSED,
    spec_trailer = { tipSides = { { name = "back" } }, tipState = Trailer.TIPSTATE_CLOSED }
})
spawnAndRegister(tipper)
local tipperState = AdvancedDamageSystemImplement.getOperatingState(tipper)

tipper.tipStateValue = Trailer.TIPSTATE_OPENING
tickImplementDirect(tipper, ADS_Config.MAIN.UPDATE_DELAY)
equal(tipperState.operatingMode, "HYDRAULIC_MOTION", "TIPSTATE_OPENING triggers HYDRAULIC_MOTION")
equal(tipperState.hydraulicMotionSource, "trailer", "TIPSTATE_OPENING sets source='trailer'")

tipper.tipStateValue = Trailer.TIPSTATE_OPEN
tickImplementDirect(tipper, ADS_Config.MAIN.UPDATE_DELAY)
equal(tipperState.operatingMode, "STATIC", "static TIPSTATE_OPEN returns to STATIC")
equal(tipperState.hasHydraulicMotion, false, "static TIPSTATE_OPEN clears hasHydraulicMotion")

tipper.tipStateValue = Trailer.TIPSTATE_CLOSING
tickImplementDirect(tipper, ADS_Config.MAIN.UPDATE_DELAY)
equal(tipperState.operatingMode, "HYDRAULIC_MOTION", "TIPSTATE_CLOSING triggers HYDRAULIC_MOTION")
equal(tipperState.hydraulicMotionSource, "trailer", "TIPSTATE_CLOSING sets source='trailer'")

-- (e) Attachable.lowerAnimation playing -> HYDRAULIC_MOTION ("lowerAnim").
local lowerImpl = makeImplementVehicle({
    uniqueId = "lower_anim_impl",
    name = "Hydraulic Lowered Implement",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
    spec_attachable = { lowerAnimation = "lowerDrawbar" }
})
spawnAndRegister(lowerImpl)
lowerImpl.playingAnimations["lowerDrawbar"] = true
tickImplementDirect(lowerImpl, ADS_Config.MAIN.UPDATE_DELAY)
local lowerImplState = AdvancedDamageSystemImplement.getOperatingState(lowerImpl)
equal(lowerImplState.operatingMode, "HYDRAULIC_MOTION", "lowerAnimation playing triggers HYDRAULIC_MOTION")
equal(lowerImplState.hydraulicMotionSource, "lowerAnim", "lowerAnimation sets source='lowerAnim'")

-- (f) ADS_Hydraulic.getHydraulicAnimations playing -> HYDRAULIC_MOTION ("hydraulicAnim").
local hydAnimImpl = makeImplementVehicle({
    uniqueId = "hyd_anim_impl",
    name = "Custom Hydraulic Anim Implement",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicOut" } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } } },
    mockHydraulicAnims = { unfoldArm = true }
})
spawnAndRegister(hydAnimImpl)
hydAnimImpl.playingAnimations["unfoldArm"] = true
tickImplementDirect(hydAnimImpl, ADS_Config.MAIN.UPDATE_DELAY)
local hydAnimState = AdvancedDamageSystemImplement.getOperatingState(hydAnimImpl)
equal(hydAnimState.operatingMode, "HYDRAULIC_MOTION", "ADS_Hydraulic animation triggers HYDRAULIC_MOTION")
equal(hydAnimState.hydraulicMotionSource, "hydraulicAnim", "ADS_Hydraulic animation sets source='hydraulicAnim'")

-- (g) onMovingToolChanged brief pulse latched within HYDRAULIC_EVENT_WINDOW_MS (450 ms) and expires after window.
local movingToolImpl = makeImplementVehicle({
    uniqueId = "moving_tool_impl",
    name = "Cylindered Moving Tool Implement",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_connectionHoses = { hoseNodes = { { type = "hydraulicIn" } } },
    spec_cylindered = { movingParts = { { translatingParts = { { node = 1 } } } }, adsPassiveToolMotion = false }
})
spawnAndRegister(movingToolImpl)
local movingToolState = AdvancedDamageSystemImplement.getOperatingState(movingToolImpl)
local confirmedTool = { rotSpeed = 0.01, rotationAxis = 1 }

-- Ignored cases must not latch hydraulic motion.
movingToolImpl.spec_cylindered.adsPassiveToolMotion = true
movingToolImpl:onMovingToolChanged(confirmedTool, 0.5, 16)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores adsPassiveToolMotion")
movingToolImpl.spec_cylindered.adsPassiveToolMotion = false

movingToolImpl:onMovingToolChanged(confirmedTool, 0, 16)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores speed == 0")

movingToolImpl:onMovingToolChanged(confirmedTool, 0.5, 0)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores dt == 0")

movingToolImpl:onMovingToolChanged({ rotSpeed = 0.01, rotationAxis = 1, isEasyControlTarget = true }, 0.5, 16)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores isEasyControlTarget")

movingToolImpl:onMovingToolChanged({}, 0.5, 16)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores unconfirmed tool without axes or animName")

-- Implement with hasHydraulicCylinders == false ignores onMovingToolChanged.
local noCylImpl = makeImplementVehicle({
    uniqueId = "no_cyl_impl",
    name = "Pallet Fork",
    spec_cylindered = {
        movingParts = { { translatingParts = { { node = 1 } }, playSound = false } },
        movingTools = { { playSound = false } }
    },
    spec_connectionHoses = { hoseNodes = {} }
})
spawnAndRegister(noCylImpl)
equal(noCylImpl.spec_AdvancedDamageSystemImplement.implementCapabilities.hasHydraulicCylinders, false,
    "pallet fork has hasHydraulicCylinders=false")
noCylImpl:onMovingToolChanged(confirmedTool, 0.5, 16)
equal(noCylImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "onMovingToolChanged ignores implements with hasHydraulicCylinders=false")

-- Real pulse latches for HYDRAULIC_EVENT_WINDOW_MS (450 ms) and expires after 450 ms.
local pulseTime = missionTime
movingToolImpl:onMovingToolChanged(confirmedTool, 0.5, 16)
equal(movingToolImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, pulseTime,
    "valid movingTool pulse records simulation timestamp")
tickImplementDirect(movingToolImpl, 450)
equal(movingToolState.operatingMode, "HYDRAULIC_MOTION",
    "movingTool pulse remains HYDRAULIC_MOTION at 450ms boundary")
equal(movingToolState.hydraulicMotionSource, "movingTool",
    "movingTool pulse sets source='movingTool'")
tickImplementDirect(movingToolImpl, 1)
equal(movingToolState.operatingMode, "STATIC",
    "movingTool pulse expires after 450ms window")
equal(movingToolState.hasHydraulicMotion, false,
    "expired movingTool pulse clears hasHydraulicMotion")

-- (h) onFoldTimeChanged ignores initial load value and latches subsequent real fold delta (> 0.0001).
local foldTimeImpl = makeImplementVehicle({
    uniqueId = "fold_time_impl",
    name = "Fold Time Implement",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_foldable = {
        foldingParts = { { animationName = "foldMain", animCharSet = 0 } }
    }
})
spawnAndRegister(foldTimeImpl)
local foldTimeState = AdvancedDamageSystemImplement.getOperatingState(foldTimeImpl)
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastFoldAnimTime, nil,
    "lastFoldAnimTime starts nil when foldAnimTime absent at onPostLoad")
foldTimeImpl:onFoldTimeChanged(0.5)
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "first onFoldTimeChanged (initial load value) does not latch hydraulic motion")
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastFoldAnimTime, 0.5,
    "first onFoldTimeChanged seeds lastFoldAnimTime")

foldTimeImpl:onFoldTimeChanged(0.50005)
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "tiny fold delta <= 0.0001 does not latch hydraulic motion")

local foldDeltaTime = missionTime
foldTimeImpl:onFoldTimeChanged(0.51)
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, foldDeltaTime,
    "real fold delta > 0.0001 latches hydraulic motion")
equal(foldTimeImpl.spec_AdvancedDamageSystemImplement.lastHydraulicMotionSource, "fold",
    "fold delta sets lastHydraulicMotionSource='fold'")
tickImplementDirect(foldTimeImpl, 200)
equal(foldTimeState.operatingMode, "HYDRAULIC_MOTION", "fold delta activates HYDRAULIC_MOTION")
equal(foldTimeState.hydraulicMotionSource, "fold", "fold delta reports source='fold'")
tickImplementDirect(foldTimeImpl, 300)
equal(foldTimeState.operatingMode, "STATIC", "fold delta expires after 450ms window")

-- Also verify onPostLoad-seeded foldAnimTime ignores identical initial onFoldTimeChanged.
equal(folder.spec_AdvancedDamageSystemImplement.lastFoldAnimTime, 0.25,
    "onPostLoad seeds lastFoldAnimTime from spec_foldable.foldAnimTime")
folder.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime = nil
folder:onFoldTimeChanged(0.25)
equal(folder.spec_AdvancedDamageSystemImplement.lastHydraulicMotionTime, nil,
    "initial foldAnimTime matching onPostLoad does not latch")

-- (i) Precedence: WORK_CONTACT + HYDRAULIC_MOTION simultaneously -> operatingMode == "WORK_CONTACT"
-- while hasHydraulicMotion == true remains true.
local comboNode = {}
nodeTranslations[comboNode] = { 50, 0, 60 }
fieldDataByCoord["50:60"] = { isOnField = true, groundType = 1 }
local comboArea = {
    type = WorkAreaType.CULTIVATOR,
    requiresGroundContact = true,
    groundReferenceNode = { node = comboNode },
    mockActive = true,
    lastProcessingTime = 0
}
local comboImpl = makeImplementVehicle({
    uniqueId = "combo_impl",
    name = "Folding Active Cultivator",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    chainLowered = true,
    lowered = true,
    speedTrue = 10.0,
    spec_cultivator = {},
    spec_workArea = { workAreas = { comboArea } },
    spec_foldable = { foldingParts = { { animationName = "foldWings", animCharSet = 0 } } }
})
spawnAndRegister(comboImpl)
comboImpl.playingAnimations["foldWings"] = true
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
local comboState = AdvancedDamageSystemImplement.getOperatingState(comboImpl)
equal(comboState.operatingMode, "WORK_CONTACT",
    "WORK_CONTACT takes precedence over HYDRAULIC_MOTION for operatingMode")
equal(comboState.componentWearMode, "active", "simultaneous mode has active wear mode")
equal(comboState.hasWorkContact, true, "simultaneous mode keeps hasWorkContact=true")
equal(comboState.hasHydraulicMotion, true, "simultaneous mode keeps hasHydraulicMotion=true")
equal(comboState.hydraulicMotionSource, "fold", "simultaneous mode preserves hydraulicMotionSource")

-- ==========================================================
-- 3. ADS_COMPONENTS INTEGRATION (6 IMPLEMENT_* ACTIVITY_MODES)
-- ==========================================================

local MODES = ADS_Components.ACTIVITY_MODES
local allModeDefs = {
    { id = "test_work_contact", activityMode = MODES.IMPLEMENT_WORK_CONTACT, idleMode = false },
    { id = "test_hyd_motion", activityMode = MODES.IMPLEMENT_HYDRAULIC_MOTION, idleMode = false },
    { id = "test_transport", activityMode = MODES.IMPLEMENT_TRANSPORT, idleMode = false },
    { id = "test_moving", activityMode = MODES.IMPLEMENT_MOVING, idleMode = false },
    { id = "test_active", activityMode = MODES.IMPLEMENT_ACTIVE, idleMode = false },
    { id = "test_idle", activityMode = MODES.IMPLEMENT_IDLE, idleMode = false }
}

local function assertActivityMatrix(vehicle, expected, label)
    local byMode = {}
    for _, def in ipairs(allModeDefs) do
        byMode[def.activityMode] = ADS_Components.isComponentActive(vehicle, def)
    end
    equal(byMode[MODES.IMPLEMENT_WORK_CONTACT], expected.workContact == true, label .. ": IMPLEMENT_WORK_CONTACT")
    equal(byMode[MODES.IMPLEMENT_HYDRAULIC_MOTION], expected.hydraulic == true, label .. ": IMPLEMENT_HYDRAULIC_MOTION")
    equal(byMode[MODES.IMPLEMENT_TRANSPORT], expected.transport == true, label .. ": IMPLEMENT_TRANSPORT")
    equal(byMode[MODES.IMPLEMENT_MOVING], expected.moving == true, label .. ": IMPLEMENT_MOVING")
    equal(byMode[MODES.IMPLEMENT_ACTIVE], expected.active == true, label .. ": IMPLEMENT_ACTIVE")
    equal(byMode[MODES.IMPLEMENT_IDLE], expected.idle == true, label .. ": IMPLEMENT_IDLE")
end

-- WORK_CONTACT only (comboImpl without hydraulic animation)
comboImpl.playingAnimations["foldWings"] = false
comboArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, { workContact = true, moving = true, active = true }, "WORK_CONTACT")

-- Verify isComponentIdle with IMPLEMENT_IDLE and IMPLEMENT_TRANSPORT
local idleCheckDef = { id = "test_idle_rule", activityMode = MODES.IMPLEMENT_WORK_CONTACT, idleMode = MODES.IMPLEMENT_IDLE }
local transportIdleDef = { id = "test_tr_idle_rule", activityMode = MODES.IMPLEMENT_WORK_CONTACT, idleMode = MODES.IMPLEMENT_TRANSPORT }
equal(ADS_Components.isComponentIdle(comboImpl, idleCheckDef), false, "WORK_CONTACT is not IMPLEMENT_IDLE")

-- Simultaneous WORK_CONTACT + HYDRAULIC_MOTION
comboImpl.playingAnimations["foldWings"] = true
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, { workContact = true, hydraulic = true, moving = true, active = true },
    "WORK_CONTACT + HYDRAULIC_MOTION")

-- HYDRAULIC_MOTION only (stationary)
comboArea.mockActive = false
comboArea.lastProcessingTime = 0
comboImpl.speedTrue = 0
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, { hydraulic = true, active = true }, "HYDRAULIC_MOTION stationary")

-- HYDRAULIC_MOTION while moving (no work contact)
comboImpl.speedTrue = 10.0
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, { hydraulic = true, moving = true, active = true }, "HYDRAULIC_MOTION moving")

-- TRANSPORT
comboImpl.playingAnimations["foldWings"] = false
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, { transport = true, moving = true, idle = true }, "TRANSPORT")
equal(ADS_Components.isComponentIdle(comboImpl, idleCheckDef), true, "TRANSPORT triggers isComponentIdle(IMPLEMENT_IDLE)")
equal(ADS_Components.isComponentIdle(comboImpl, transportIdleDef), true, "TRANSPORT triggers isComponentIdle(IMPLEMENT_TRANSPORT)")

-- STATIC
comboImpl.speedTrue = 0
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
assertActivityMatrix(comboImpl, {}, "STATIC")
equal(ADS_Components.isComponentIdle(comboImpl, idleCheckDef), false, "STATIC is not IMPLEMENT_IDLE")

-- Excluded implement -> all false (even if operatingState had active flags)
comboImpl.speedTrue = 10.0
comboArea.mockActive = true
comboImpl.playingAnimations["foldWings"] = true
tickImplementDirect(comboImpl, ADS_Config.MAIN.UPDATE_DELAY)
equal(comboImpl:setADSImplementPlayerExcluded(true), true, "exclude comboImpl for ADS_Components check")
assertActivityMatrix(comboImpl, {}, "excluded implement")
equal(ADS_Components.isComponentIdle(comboImpl, idleCheckDef), false, "excluded implement isComponentIdle=false")

-- ==========================================================
-- 4. GETDEBUGSNAPSHOT & ADS_DEBUGPANEL CONTRACT
-- ==========================================================

equal(AdvancedDamageSystemImplement.getDebugSnapshot(nil), nil, "getDebugSnapshot(nil) returns nil")
equal(AdvancedDamageSystemImplement.getDebugSnapshot({ uniqueId = "plain_tractor" }), nil,
    "getDebugSnapshot returns nil for non-implement")

resetWorld(100000)
local dbgImpl, dbgArea = makeAkp122Cultivator("dbg_cultivator")
dbgImpl.name = "Debug Akpil AKP 122"
spawnAndRegister(dbgImpl)

-- Detached waiting (before first tick: remainingMs == 0)
local snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
check(snap ~= nil, "snapshot exists for registered implement")
equal(snap.name, "Debug Akpil AKP 122", "snapshot name")
equal(snap.uniqueId, "dbg_cultivator", "snapshot uniqueId")
equal(snap.isExcluded, false, "snapshot isExcluded=false")
equal(snap.simulationStatus, "waiting", "snapshot detached waiting")
equal(snap.simulationRemainingMs, 0, "snapshot detached waiting remainingMs=0 before first tick")
equal(snap.operatingMode, "STATIC", "snapshot waiting operatingMode")
equal(snap.componentWearMode, "passive", "snapshot waiting componentWearMode")
equal(snap.isAttached, false, "snapshot detached isAttached=false")
equal(snap.capabilities.hasWorkAreas, true, "snapshot capabilities.hasWorkAreas")
equal(snap.capabilities.hasFoldable, false, "snapshot capabilities.hasFoldable")
equal(snap.capabilities.hasOwnWheels, false, "snapshot capabilities.hasOwnWheels")
equal(snap.capabilities.hasPtoInput, false, "snapshot capabilities.hasPtoInput")
equal(snap.capabilities.hasHydraulicLines, false, "snapshot capabilities.hasHydraulicLines")
equal(snap.capabilities.hasHydraulicCylinders, false, "snapshot capabilities.hasHydraulicCylinders")
equal(snap.capabilities.isTrailed, false, "snapshot capabilities.isTrailed")

-- Detached waiting countdown -> detached inactive
advanceAndTick(dbgImpl, ADS_Config.MAIN.UPDATE_DELAY)
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
equal(snap.simulationStatus, "waiting", "snapshot detached waiting countdown")
equal(snap.simulationRemainingMs, ADS_Config.MAIN.INACTIVE_AFTER,
    "snapshot detached waiting countdown starts at INACTIVE_AFTER")

advanceAndTick(dbgImpl, ADS_Config.MAIN.INACTIVE_AFTER)
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
equal(snap.simulationStatus, "inactive", "snapshot detached inactive")
equal(snap.simulationRemainingMs, 0, "snapshot detached inactive clears remainingMs")
equal(snap.operatingMode, "STATIC", "snapshot detached inactive operatingMode")
equal(snap.componentWearMode, "passive", "snapshot detached inactive componentWearMode")

-- Working state
dbgImpl.attacherVehicle = tractor
dbgImpl.rootVehicle = tractor
dbgImpl.chainLowered = true
dbgImpl.lowered = true
dbgImpl.speedTrue = 11.2
dbgArea.mockActive = true
dbgArea.lastProcessingTime = missionTime + ADS_Config.MAIN.UPDATE_DELAY
fieldDataByCoord["10:20"] = { isOnField = true, groundType = 1 }
dbgImpl:onPostAttach(tractor, 1, 1, false)
advanceAndTick(dbgImpl, ADS_Config.MAIN.UPDATE_DELAY)
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
equal(snap.simulationStatus, "active", "snapshot working simulationStatus")
equal(snap.simulationRemainingMs, 0, "snapshot working simulationRemainingMs=0")
equal(snap.operatingMode, "WORK_CONTACT", "snapshot working operatingMode")
equal(snap.componentWearMode, "active", "snapshot working componentWearMode")
near(snap.speedKmh, 11.2, "snapshot working speedKmh")
equal(snap.isMoving, true, "snapshot working isMoving")
equal(snap.isAttached, true, "snapshot working isAttached")
equal(snap.isLowered, true, "snapshot working isLowered")
equal(snap.workAreaActive, true, "snapshot working workAreaActive")
equal(snap.hasWorkContact, true, "snapshot working hasWorkContact")
equal(snap.workContactSource, "processing", "snapshot working workContactSource")
equal(snap.isOnFieldSoil, true, "snapshot working isOnFieldSoil")
equal(snap.hasHydraulicMotion, false, "snapshot working hasHydraulicMotion")
equal(snap.hydraulicMotionSource, nil, "snapshot working hydraulicMotionSource")

-- Transporting state
dbgImpl.chainLowered = false
dbgImpl.lowered = false
dbgImpl.speedTrue = 18.5
dbgArea.mockActive = false
dbgArea.lastProcessingTime = 0
advanceAndTick(dbgImpl, ADS_Config.MAIN.UPDATE_DELAY)
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
equal(snap.operatingMode, "TRANSPORT", "snapshot transporting operatingMode")
equal(snap.componentWearMode, "idle", "snapshot transporting componentWearMode")
near(snap.speedKmh, 18.5, "snapshot transporting speedKmh")
equal(snap.isMoving, true, "snapshot transporting isMoving")
equal(snap.isLowered, false, "snapshot transporting isLowered")
equal(snap.workAreaActive, false, "snapshot transporting workAreaActive")
equal(snap.hasWorkContact, false, "snapshot transporting hasWorkContact")
equal(snap.workContactSource, nil, "snapshot transporting workContactSource")

-- Hydraulic motion state (on folding implement)
local dbgFolder = makeImplementVehicle({
    uniqueId = "dbg_folder",
    name = "Debug Folding Cultivator",
    attacherVehicle = tractor,
    rootVehicle = tractor,
    spec_cultivator = {},
    spec_foldable = { foldingParts = { { animationName = "foldWings", animCharSet = 0 } } }
})
spawnAndRegister(dbgFolder)
dbgFolder.playingAnimations["foldWings"] = true
advanceAndTick(dbgFolder, ADS_Config.MAIN.UPDATE_DELAY)
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgFolder)
equal(snap.operatingMode, "HYDRAULIC_MOTION", "snapshot hydraulic operatingMode")
equal(snap.componentWearMode, "active", "snapshot hydraulic componentWearMode")
equal(snap.hasHydraulicMotion, true, "snapshot hydraulic hasHydraulicMotion")
equal(snap.hydraulicMotionSource, "fold", "snapshot hydraulic hydraulicMotionSource")
equal(snap.capabilities.hasFoldable, true, "snapshot hydraulic capabilities.hasFoldable")
equal(snap.capabilities.hasHydraulicCylinders, true, "snapshot hydraulic capabilities.hasHydraulicCylinders")

-- Excluded state
equal(dbgImpl:setADSImplementPlayerExcluded(true), true, "exclude dbgImpl for snapshot")
snap = AdvancedDamageSystemImplement.getDebugSnapshot(dbgImpl)
equal(snap.isExcluded, true, "snapshot excluded isExcluded=true")
equal(snap.simulationStatus, "excluded", "snapshot excluded simulationStatus")
equal(snap.simulationRemainingMs, 0, "snapshot excluded simulationRemainingMs=0")
equal(snap.operatingMode, "STATIC", "snapshot excluded resets operatingMode to STATIC")
equal(snap.componentWearMode, "passive", "snapshot excluded resets componentWearMode to passive")
equal(snap.isAttached, false, "snapshot excluded clears isAttached")
equal(snap.isMoving, false, "snapshot excluded clears isMoving")
equal(snap.hasWorkContact, false, "snapshot excluded clears hasWorkContact")
equal(snap.hasHydraulicMotion, false, "snapshot excluded clears hasHydraulicMotion")

-- Verify ADS_DebugPanel loaded and consumes getDebugSnapshot via appendImplementAdsLines.
check(type(ADS_DebugPanel) == "table" and type(ADS_DebugPanel.drawActiveVehicleHUD) == "function",
    "ADS_DebugPanel loaded cleanly")

-- ==========================================================
-- 5. ATTACHED IMPLEMENT INACTIVE SCHEDULING & HUD COUNTDOWN
-- ==========================================================

resetWorld(200000)

local savedVehicleState = ADS_VehicleState
ADS_VehicleState = {
    getIsSimulationInactive = function(vehicle)
        return vehicle ~= nil and vehicle.mockSimulationInactive == true
    end
}

-- (a) Attached to running ADS tractor -> stays active past INACTIVE_AFTER.
--     When ADS tractor becomes parked/inactive -> waiting(30s..1s) -> inactive, then wakes immediately.
local adsTractor = {
    uniqueId = "ads_trac_1",
    spec_motorized = {},
    spec_AdvancedDamageSystem = {},
    mockSimulationInactive = false
}
local adsAttachedImpl = makeAkp122Cultivator("ads_attached_impl")
adsAttachedImpl.name = "ADS Attached Cultivator"
adsAttachedImpl.attacherVehicle = adsTractor
adsAttachedImpl.rootVehicle = adsTractor
spawnAndRegister(adsAttachedImpl)
adsAttachedImpl:onPostAttach(adsTractor, 1, 1, false)

advanceAndTick(adsAttachedImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "active", "implement attached to active ADS tractor starts active")
equal(remainingMs, 0, "implement attached to active ADS tractor has remainingMs=0")

for _ = 1, 3 do
    advanceAndTick(adsAttachedImpl, ADS_Config.MAIN.INACTIVE_AFTER)
end
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "active", "implement attached to active ADS tractor stays active past INACTIVE_AFTER")
equal(remainingMs, 0, "implement attached to active ADS tractor keeps remainingMs=0")

adsTractor.mockSimulationInactive = true
advanceAndTick(adsAttachedImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "waiting", "implement attached to parked ADS tractor enters waiting countdown")
equal(remainingMs, ADS_Config.MAIN.INACTIVE_AFTER,
    "implement attached to parked ADS tractor starts full INACTIVE_AFTER countdown")

advanceAndTick(adsAttachedImpl, 10000)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "waiting", "implement attached to parked ADS tractor remains waiting mid-countdown")
equal(remainingMs, ADS_Config.MAIN.INACTIVE_AFTER - 10000,
    "implement attached to parked ADS tractor decrements remainingMs accurately")
local parkedSnap = AdvancedDamageSystemImplement.getDebugSnapshot(adsAttachedImpl)
equal(parkedSnap.simulationStatus, "waiting", "snapshot reflects attached waiting status")
equal(parkedSnap.simulationRemainingMs, ADS_Config.MAIN.INACTIVE_AFTER - 10000,
    "snapshot includes simulationRemainingMs during attached countdown")

-- Render through ADS_DebugPanel.drawActiveVehicleHUD and verify sim=waiting(20s).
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
AdvancedDamageSystem.getSimulationUpdateMode = function() return "inactive", 2000, 0 end

local hudTractor = {
    isServer = true,
    getFullName = function() return "HUD Test Tractor" end,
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
            { name = "ADS Attached Cultivator", mass = 500, jointTypeId = 1 }
        },
        implementObjects = { adsAttachedImpl }
    }
}
local mockHud = {
    vehicle = hudTractor,
    text = { normalSize = 0.014 },
    activeVehicleDebugPanel = { x = 0.1, y = 0.05, width = 0.6, padding = 0.01, lineHeight = 0.015 },
    activeVehicleDebugCache = { refreshIntervalMs = 100, lastUpdateTime = -math.huge },
    debugSectionStates = {
        overview = false, clogging = false, factors = false, components = false,
        consumables = false, temperature = false, drivetrain = false, hydraulics = false,
        electrical = false, implements = true, service = false, states = false,
        effects = false, aiCruise = false
    }
}

ADS_DebugPanel.drawActiveVehicleHUD(mockHud)
local expectedSeconds = math.ceil((ADS_Config.MAIN.INACTIVE_AFTER - 10000) / 1000)
local expectedSimToken = string.format("sim=waiting(%ds)", expectedSeconds)
local foundCountdownLine = false
for _, line in ipairs(renderedTexts) do
    if line:find(expectedSimToken, 1, true) ~= nil then
        foundCountdownLine = true
        break
    end
end
check(foundCountdownLine, "ADS_DebugPanel.drawActiveVehicleHUD renders " .. expectedSimToken .. " during countdown")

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

advanceAndTick(adsAttachedImpl, ADS_Config.MAIN.INACTIVE_AFTER - 10000)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "inactive", "implement attached to parked ADS tractor becomes inactive after INACTIVE_AFTER")
equal(remainingMs, 0, "implement attached to parked ADS tractor clears remainingMs once inactive")

adsTractor.mockSimulationInactive = false
advanceAndTick(adsAttachedImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(adsAttachedImpl)
equal(status, "active", "implement wakes immediately to active when ADS tractor becomes active")
equal(remainingMs, 0, "woken implement clears remainingMs")

-- (b) Attached to non-ADS motorized tractor with MotorState.OFF vs MotorState.ON.
local nonAdsTractor = {
    uniqueId = "plain_motor_trac",
    spec_motorized = {},
    motorState = MotorState.OFF,
    getMotorState = function(self) return self.motorState end,
    getIsMotorStarted = function(self) return self.motorState == MotorState.ON end,
    getIsAIActive = function() return false end,
    getIsTurnedOn = function() return false end
}
local nonAdsImpl = makeAkp122Cultivator("non_ads_attached_impl")
nonAdsImpl.attacherVehicle = nonAdsTractor
nonAdsImpl.rootVehicle = nonAdsTractor
spawnAndRegister(nonAdsImpl)
nonAdsImpl:onPostAttach(nonAdsTractor, 1, 1, false)

advanceAndTick(nonAdsImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(nonAdsImpl)
equal(status, "waiting", "implement attached to non-ADS tractor with MotorState.OFF enters waiting")
equal(remainingMs, ADS_Config.MAIN.INACTIVE_AFTER,
    "implement attached to non-ADS tractor with MotorState.OFF starts countdown")

advanceAndTick(nonAdsImpl, ADS_Config.MAIN.INACTIVE_AFTER)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(nonAdsImpl)
equal(status, "inactive", "implement attached to non-ADS tractor with MotorState.OFF becomes inactive")

nonAdsTractor.motorState = MotorState.ON
advanceAndTick(nonAdsImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(nonAdsImpl)
equal(status, "active", "implement wakes to active when non-ADS tractor switches to MotorState.ON")

for _ = 1, 3 do
    advanceAndTick(nonAdsImpl, ADS_Config.MAIN.INACTIVE_AFTER)
end
status = AdvancedDamageSystemImplement.getSimulationStatus(nonAdsImpl)
equal(status, "active", "implement attached to non-ADS tractor with MotorState.ON stays active past INACTIVE_AFTER")

-- (c) Attached to detached non-motorized dolly (hitchContext.rootVehicle == nil) in STATIC.
local dolly = { uniqueId = "detached_dolly" }
local dollyImpl = makeAkp122Cultivator("dolly_attached_impl")
dollyImpl.attacherVehicle = dolly
dollyImpl.rootVehicle = dolly
spawnAndRegister(dollyImpl)
dollyImpl:onPostAttach(dolly, 1, 1, false)
equal(dollyImpl.spec_AdvancedDamageSystemImplement.hitchContext.isAttached, true,
    "dolly-attached implement reports isAttached=true")
equal(dollyImpl.spec_AdvancedDamageSystemImplement.hitchContext.rootVehicle, nil,
    "dolly-attached implement has rootVehicle=nil (non-motorized)")

advanceAndTick(dollyImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(dollyImpl)
equal(status, "waiting", "dolly-attached STATIC implement enters waiting")
equal(remainingMs, ADS_Config.MAIN.INACTIVE_AFTER, "dolly-attached STATIC implement starts countdown")

advanceAndTick(dollyImpl, ADS_Config.MAIN.INACTIVE_AFTER)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(dollyImpl)
equal(status, "inactive", "dolly-attached STATIC implement transitions to inactive after INACTIVE_AFTER")

-- (d) When INACTIVE_UPDATE_DELAY = 0, implement stays active past INACTIVE_AFTER.
local savedInactiveUpdateDelay = ADS_Config.MAIN.INACTIVE_UPDATE_DELAY
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = 0
local disabledSlowImpl = makeAkp122Cultivator("disabled_slow_impl")
spawnAndRegister(disabledSlowImpl)
advanceAndTick(disabledSlowImpl, ADS_Config.MAIN.UPDATE_DELAY)
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(disabledSlowImpl)
equal(status, "active", "INACTIVE_UPDATE_DELAY=0 keeps detached implement active on first tick")
equal(remainingMs, 0, "INACTIVE_UPDATE_DELAY=0 keeps remainingMs=0")

for _ = 1, 3 do
    advanceAndTick(disabledSlowImpl, ADS_Config.MAIN.INACTIVE_AFTER)
end
status, remainingMs = AdvancedDamageSystemImplement.getSimulationStatus(disabledSlowImpl)
equal(status, "active", "INACTIVE_UPDATE_DELAY=0 keeps implement active past INACTIVE_AFTER")
equal(disabledSlowImpl.spec_AdvancedDamageSystemImplement.adsUpdateSchedule.slow, false,
    "INACTIVE_UPDATE_DELAY=0 never enables slow schedule")
ADS_Config.MAIN.INACTIVE_UPDATE_DELAY = savedInactiveUpdateDelay

ADS_VehicleState = savedVehicleState

print("ADS_ImplementModesTest: " .. checks .. " checks passed")

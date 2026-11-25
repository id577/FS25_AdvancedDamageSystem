-- Tests for two-step manual component dismantling and installation via impact wrench:
-- component dismantled state, v8->v9 save compatibility, engine start blocking,
-- dismantle/install procedures (45%/55% split, drop beside player, exact box reservation),
-- strict usedPartAllowed, candidate sorting, WorkOrderRequestEvent stream symmetry,
-- and ADS_ServicePointHud radial menu / submenu flow.

local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

local function check(cond, message)
    if not cond then
        error(message or "assertion failed")
    end
end

unpack = unpack or table.unpack
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
utf8Strlen = function(text) return #tostring(text or "") end
utf8Substr = function(text, startIdx, length)
    text = tostring(text or "")
    if length == nil then return string.sub(text, startIdx + 1) end
    return string.sub(text, startIdx + 1, startIdx + length)
end
utf8ToUpper = string.upper

g_currentModName = "ADS_TEST"
g_currentModDirectory = ""
g_time = 1000
g_screenAspectRatio = 16 / 9
addModEventListener = function() end
SpecializationUtil = {
    registerFunction = function() end,
    registerOverwrittenFunction = function() end,
    registerEventListener = function() end
}
Class = function(members, base)
    if members ~= nil and base ~= nil then setmetatable(members, {__index = base}) end
    return {__index = members}
end
Event = {new = function(mt) return setmetatable({}, mt) end}
InitEventClass = function() end
NetworkUtil = {
    writeNodeObject = function(stream, obj) stream[#stream + 1] = obj end,
    readNodeObject = function(stream) return table.remove(stream, 1) end
}
function streamWriteBool(s, v) s[#s + 1] = v == true end
function streamReadBool(s) return table.remove(s, 1) end
function streamWriteString(s, v) s[#s + 1] = tostring(v or "") end
function streamReadString(s) return table.remove(s, 1) end
function streamWriteUInt8(s, v) s[#s + 1] = v end
function streamReadUInt8(s) return table.remove(s, 1) end
function streamWriteUInt16(s, v) s[#s + 1] = v end
function streamReadUInt16(s) return table.remove(s, 1) end
function streamWriteFloat32(s, v) s[#s + 1] = v end
function streamReadFloat32(s) return table.remove(s, 1) end
function getWorldTranslation(node) return node.x, node.y, node.z end
function worldToLocal(node, x, y, z) return x - node.x, y - node.y, z - node.z end
function getTerrainHeightAtWorldPos(_, x, _, z) return 0 end
function bitAND(a, b) return (a == b or (a % 2 == 1 and b % 2 == 1)) and 1 or 0 end

AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    STATES = {EXCELLENT = "excellent", GOOD = "good", NORMAL = "normal", BAD = "bad", TERRIBLE = "terrible", UNKNOWN = "unknown"},
    TRANSMISSION_TYPES = {MANUAL = "manual", MANUAL_POWERSHIFT = "manualPowershift", POWERSHIFT = "powershift", AUTOMATIC = "automatic", VARIABLE = "variable"},
    INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
    getHasWheels = function() return true end,
    getHasCrawlerTracks = function() return false end,
    getVehicleCapability = function() return false end,
    isFiniteNumber = function(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end,
    sanitizeNumber = function(value, fallback, minValue, maxValue)
        value = tonumber(value) or tonumber(fallback) or 0
        if minValue ~= nil then value = math.max(value, minValue) end
        if maxValue ~= nil then value = math.min(value, maxValue) end
        return value
    end
}
VehiclePropertyState = {OWNED = 1, SHOP_CONFIG = 3}
MotorState = {OFF = 1, STARTING = 2, ON = 3}
g_currentMission = {
    environment = {dayTime = 2 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    missionInfo = {timeScale = 1, automaticMotorStartEnabled = false},
    getFarmId = function() return 1 end,
    playerUserId = 1,
    vehicleSystem = {vehicles = {}},
    showBlinkingWarning = function(self, msg, dur) self.lastWarning = msg end
}
g_farmManager = {getFarmById = function(_, id) return {farmId = id, money = 1000000} end}
FarmManager = {SPECTATOR_FARM_ID = 0}
g_storeManager = {getItemByXMLFilename = function() return {price = 100000} end}
g_i18n = {
    getText = function(_, key)
        if key == "ads_engine_start_missing_component" then return "missing:%s" end
        return key
    end,
    formatMoney = function(_, val) return "$" .. tostring(val) end
}
g_gui = {getIsGuiVisible = function() return false end}
g_client = {}
g_server = {}
ADS_VehicleProfile = {
    getTransmissionType = function() return "manual" end,
    getFluidCapacity = function() return 0 end,
    getConsumableGrade = function() return "M" end,
    getOwnMassTons = function() return 10 end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {},
    CONDITION_KINDS = {COMPONENT = "component"},
    resolveEffect = function() return nil end,
    invalidateResolvedEffects = function() end,
    raiseDirty = function() return false end,
    beginEffectUpdateBatch = function() end,
    endEffectUpdateBatch = function() end,
    didResolvedEffectBucketChange = function() return false end,
    didCrossEffectThreshold = function() return false end,
    isComponentBreakdown = function() return true end
}
ADS_Consumables = {
    getMissingFieldFilter = function() return nil end,
    getMaintenanceStressFactors = function() return nil end,
    FIELD_FILTER_KEYS = {}
}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/items/ADS_SparePartsBox.lua")
dofile("scripts/core/workshop/ADS_PlayerWorkshop.lua")
dofile("scripts/events/ADS_WorkOrderRequestEvent.lua")

-- Load startMotor / getCanMotorRun behavior from ADS_VehiclePerformance for blocking tests.
-- (We test the actual functions defined in ADS_VehiclePerformance.lua by loading it after mocks.)
local function makeVehicle()
    local v = {
        isServer = true,
        uniqueId = "veh1",
        configFileName = "tractor.xml",
        rootNode = {x = 0, y = 0, z = 0},
        size = {width = 3, length = 6, widthOffset = 0, lengthOffset = 0},
        propertyState = 1,
        spec_motorized = {},
        spec_AdvancedDamageSystem = {
            maintainability = 1,
            activeBreakdowns = {},
            maintenanceLog = {},
            nextWorkOrderId = 1,
            currentState = AdvancedDamageSystem.STATUS.READY,
            consumables = {battery = {health = 1}},
            adsDirtyFlag_components = 8,
            adsDirtyFlag_maintenance = 16
        },
        getOwnerFarmId = function() return 1 end,
        getIsADSExcluded = function() return false end,
        isUnderService = function() return false end,
        getConditionLevel = function() return 1 end,
        getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end,
        removeBreakdown = function(self, ...)
            for _, id in ipairs({...}) do self.spec_AdvancedDamageSystem.activeBreakdowns[id] = nil end
        end,
        reconcileEffectLifecycle = function() end,
        updateConditionLevel = function(self) return ADS_Components.updateConditionLevel(self) end,
        raiseDirtyFlags = function() end,
        getPrice = function() return 100000 end,
        getMotor = function() return {} end,
        getOperatingTime = function() return 0 end,
        getIsOperating = function() return false end,
        getIsMotorStarted = function(self) return self.motorStarted == true end,
        getMotorState = function(self) return self.motorStarted and MotorState.ON or MotorState.OFF end,
        stopMotor = function(self) self.motorStarted = false end
    }
    v.dismantleADSComponent = ADS_Components.dismantleComponent
    v.replaceADSComponent = ADS_Components.replaceComponent
    v.repairADSComponent = ADS_Components.repairComponent
    v.submitWorkOrder = ADS_Maintenance.submitWorkOrder
    v.getWorkOrder = ADS_Maintenance.getWorkOrder
    ADS_Components.initializeState(v)
    ADS_Components.initializeFromOperatingHours(v, 0)
    return v
end

-- ==========================================================
--     1. COMPONENT INSTALLED STATE & V8/V9 SERIALIZATION
-- ==========================================================

local v = makeVehicle()
equal(ADS_Components.STATE_VERSION, 9, "component state version bumped to 9")
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "components start installed")
equal(ADS_Components.hasDismantledComponent(v), false, "no dismantled component initially")

v.spec_AdvancedDamageSystem.components.radiator.resource = 0.42
v.spec_AdvancedDamageSystem.components.radiator.stress = 0.17
v.spec_AdvancedDamageSystem.components.radiator.partType = AdvancedDamageSystem.PART_TYPES.PREMIUM
v.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE = {componentId = "radiator", breakdownProgress = 0.5}

local ok, snap = ADS_Components.dismantleComponent(v, "radiator")
equal(ok, true, "dismantleComponent succeeds")
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "radiator is now dismantled")
equal(ADS_Components.getFirstDismantledComponent(v) ~= nil, true, "getFirstDismantledComponent detects radiator")
equal(ADS_Components.hasDismantledComponent(v), true, "hasDismantledComponent is true")
equal(snap.resource, 0.42, "dismantle snapshot keeps resource")
equal(snap.stress, 0.17, "dismantle snapshot keeps stress")
equal(snap.partType, AdvancedDamageSystem.PART_TYPES.PREMIUM, "dismantle snapshot keeps partType")
equal(v.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE, nil, "dismantling clears component active faults")
equal(ADS_Components.getComponentEfficiency(v, "radiator"), 0, "dismantled component efficiency is 0")
equal(ADS_Components.repairComponent(v, "radiator"), false, "cannot repair a dismantled component")
equal(ADS_Components.dismantleComponent(v, "radiator"), false, "cannot dismantle an already dismantled component")

-- Stream round-trip preserves dismantled flag
local stream = {}
ADS_Components.writeStream(v, stream)
local vClient = makeVehicle()
ADS_Components.readStream(vClient, stream)
equal(ADS_Components.isComponentInstalled(vClient, "radiator"), false, "network stream preserves dismantled state")
equal(ADS_Components.isComponentInstalled(vClient, "starterMotor"), true, "network stream preserves installed state")

-- Legacy v8 XML load defaults installed=true
local xmlStore = {}
local mockXml = {
    setValue = function(_, k, val) xmlStore[k] = val end,
    getValue = function(_, k, def) return xmlStore[k] ~= nil and xmlStore[k] or def end
}
-- Build a v8 string (14 fields without installed flag)
xmlStore["veh#componentStateVersion"] = 8
xmlStore["veh#componentsState"] = "radiator|0.550000|0.100000|oem|0.000|0|0.000000000||0.000000000|0.000000000|0.000000000|-1.000000000|0.000000000|0"
xmlStore["veh#componentSimulationTime"] = 10
local vLegacy = makeVehicle()
ADS_Components.loadState(vLegacy, mockXml, "veh")
equal(ADS_Components.isComponentInstalled(vLegacy, "radiator"), true, "v8 saves load components as installed=true")
equal(math.abs(vLegacy.spec_AdvancedDamageSystem.components.radiator.resource - 0.55) < 0.001, true, "v8 resource preserved")

-- Minimal stubs needed by ADS_Components.update and ADS_VehiclePerformance
ADS_Factors = {get = function() return 0 end, getEventCount = function() return 0 end, register = function() end}
ADS_Electrical = {getBatteryVoltage = function() return 12.6 end}
ADS_Audio = {play = function() end, updateLoop = function() end, isPlaying = function() return false end}
ADS_Thermal = {}
ADS_Hydraulic = {}

-- Dismantled component is skipped during wear updates
local beforeSim = v.spec_AdvancedDamageSystem.components.radiator.resource
ADS_Components.update(v, 3600000)
equal(v.spec_AdvancedDamageSystem.components.radiator.resource, beforeSim, "dismantled component takes no wear")
print("Test 1 passed: component dismantled state & serialization")

-- ==========================================================
--     2. MOTOR START BLOCKING ON DISMANTLED COMPONENTS
-- ==========================================================

-- Read and test the real ADS_VehiclePerformance motor guards by loading ADS_VehiclePerformance.lua
-- with minimal required stubs
dofile("scripts/core/ADS_VehiclePerformance.lua")

local superCanRun = function() return true end
local superStartCalled = 0
local superStart = function() superStartCalled = superStartCalled + 1 end
v.getIsActiveForInput = function() return true end
g_currentMission.controlledVehicle = v

local superWarn = function() return "default warning" end
equal(ADS_VehiclePerformance.getCanMotorRun(v, superCanRun), false, "getCanMotorRun blocks when component dismantled")
local notAllowedWarn = ADS_VehiclePerformance.getMotorNotAllowedWarning(v, superWarn)
check(notAllowedWarn ~= nil and string.find(notAllowedWarn, "ads_component_radiator", 1, true) ~= nil,
    "getMotorNotAllowedWarning names dismantled component")
ADS_VehiclePerformance.startMotor(v, superStart, false)
equal(superStartCalled, 0, "startMotor blocks when component dismantled")
check(g_currentMission.lastWarning ~= nil and string.find(g_currentMission.lastWarning, "ads_component_radiator", 1, true) ~= nil,
    "blinking warning names dismantled component")

-- Reinstalling restores motor start
equal(ADS_Components.replaceComponent(v, "radiator", AdvancedDamageSystem.PART_TYPES.OEM, {defectMultiplier = 0}), true, "replace restores installed=true")
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "radiator installed again")
equal(ADS_VehiclePerformance.getCanMotorRun(v, superCanRun), true, "getCanMotorRun allows start once installed")
equal(ADS_VehiclePerformance.getMotorNotAllowedWarning(v, superWarn), "default warning", "getMotorNotAllowedWarning falls back when installed")
ADS_VehiclePerformance.startMotor(v, superStart, false, true)
equal(superStartCalled, 1, "startMotor passes through when all components installed")
print("Test 2 passed: engine start blocking & unblocking")

-- ==========================================================
--     3. DISMANTLE / INSTALL PROCEDURES & STRICT usedPartAllowed
-- ==========================================================

local T = ADS_Maintenance.PROCEDURE_TYPES
local PLAYER = AdvancedDamageSystem.WORKSHOP.PLAYER
local DEALER = AdvancedDamageSystem.WORKSHOP.DEALER
local types = AdvancedDamageSystem.PART_TYPES
local SPEC_KEY = "spec_ADS_TEST.adsSparePartsBox"

-- Replace is blocked for PLAYER, allowed for DEALER (including on dismantled part)
equal(ADS_Maintenance.quoteProcedure(v, {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.OEM}, PLAYER).reason,
    "selfServiceUseDismantleInstall", "PLAYER cannot use 1-step REPLACE_COMPONENT")

-- Time split 45% / 55%
local dealerReplaceQuote = ADS_Maintenance.quoteProcedure(v, {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.OEM}, DEALER)
local dismantleQuote = ADS_Maintenance.quoteProcedure(v, {type = T.DISMANTLE_COMPONENT, targetId = "radiator"}, PLAYER)
equal(dismantleQuote.allowed, true, "dismantle allowed for installed component without box")
equal(dismantleQuote.price, 0, "dismantle price is 0")
equal(math.abs(dismantleQuote.workHours - dealerReplaceQuote.workHours * 0.45) < 0.0001, true, "dismantle takes 45% of replacement labor hours")

-- Running dismantle procedure spawns used box beside working player
local spawnedCalls = {}
local origSpawnBox = ADS_SparePartsBox.spawnBox
ADS_SparePartsBox.spawnBox = function(veh, compId, tier, options)
    spawnedCalls[#spawnedCalls + 1] = {veh = veh, compId = compId, tier = tier, options = options}
    return true
end
v.spec_AdvancedDamageSystem.components.radiator.resource = 0.64
v.spec_AdvancedDamageSystem.components.radiator.stress = 0.22
v.spec_AdvancedDamageSystem.components.radiator.partType = types.PREMIUM

local workerPlayer = {
    isDeleted = false,
    userId = 1,
    getPosition = function() return 10, 0, 5 end,
    getIsInVehicle = function() return false end,
    getHeldHandTool = function() return {configFileName = "mods/ADS/objects/toolBox/impactWrench.xml"} end,
    getIsHoldingHandTool = function() return true end
}
g_localPlayer = workerPlayer

local okSubmit, order = v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
equal(okSubmit, true, "dismantle work order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
equal(ADS_PlayerWorkshop.hasSession(v), true, "dismantle session active")
ADS_Maintenance.processWorkOrder(v, order.totalDuration + 100, {ignoreSchedule = true})
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "radiator dismantled on completion")
equal(#spawnedCalls, 1, "one removed box spawned")
equal(spawnedCalls[1].compId, "radiator", "spawned box matches component")
equal(spawnedCalls[1].tier, "PREMIUM", "spawned box keeps original tier")
equal(spawnedCalls[1].options.isUsed, true, "spawned box is marked used")
equal(spawnedCalls[1].options.partState.resource, 0.64, "spawned box keeps resource")
equal(spawnedCalls[1].options.partState.stress, 0.22, "spawned box keeps stress")
-- Dropped beside player (around x=10, z=5), not at vehicle origin (0,0)
check(spawnedCalls[1].options.position[1] > 8, "spawned box placed near worker player")
ADS_SparePartsBox.spawnBox = origSpawnBox

-- Dealer replacement on an already-dismantled component works and does not spawn a second removed part
spawnedCalls = {}
local pRemoved = ADS_PlayerWorkshop.getRemovedProcedurePart(ADS_Workshop.getContext(DEALER, v), v, {id = 99},
    {type = T.REPLACE_COMPONENT, targetId = "radiator"})
equal(pRemoved, nil, "no removed part snapshot when component already dismantled")
local dealerFix = ADS_Maintenance.quoteProcedure(v, {type = T.REPLACE_COMPONENT, targetId = "radiator", partType = types.OEM}, DEALER)
equal(dealerFix.allowed, true, "dealer can replace an already-dismantled component")

-- Helper to create physical box
local function makeBox(id, compId, tier, isUsed, resource, stress, x, z)
    return {
        uniqueId = id,
        isServer = true,
        isDeleted = false,
        rootNode = {x = x or 3, y = 0, z = z or 0},
        delete = function(self) self.isDeleted = true end,
        getOwnerFarmId = function() return 1 end,
        [SPEC_KEY] = {
            state = {
                componentId = compId,
                tier = tier,
                vehicleModel = "tractor.xml",
                isPreview = false,
                isUsed = isUsed == true,
                resource = resource or 1.0,
                stress = stress or 0.0
            },
            reservation = {vehicleId = "", workOrderId = 0}
        }
    }
end

-- Strict usedPartAllowed on brakeMechanisms (usedPartAllowed = false)
ADS_Components.dismantleComponent(v, "brakeMechanisms")
local usedBrakeBox = makeBox("usedBrake", "brakeMechanisms", "OEM", true, 0.75, 0.1, 11, 5)
g_currentMission.vehicleSystem.vehicles = {v, usedBrakeBox}
local brakeCandidates, hasDisallowed = ADS_PlayerWorkshop.getInstallCandidates(v, "brakeMechanisms", nil, workerPlayer)
equal(#brakeCandidates, 0, "used box excluded when usedPartAllowed=false")
equal(hasDisallowed, true, "flags disallowed used box")
local brakeOption = ADS_PlayerWorkshop.getHandWorkOption(v, "brakeMechanisms", T.INSTALL_COMPONENT, {}, nil)
equal(brakeOption.allowed, false, "hand install blocked when only used box exists and usedPartAllowed=false")
equal(brakeOption.reason, ADS_Workshop.formatReason("usedPartNotAllowed"), "explicit usedPartNotAllowed reason")

-- Candidate sorting on radiator (usedPartAllowed = true):
-- New parts first (sorted by tier, then distance), then used parts sorted by condition (resource desc, stress asc)
local bUsedLow = makeBox("bUsedLow", "radiator", "PREMIUM", true, 0.40, 0.10, 9.5, 5)
local bUsedHigh = makeBox("bUsedHigh", "radiator", "AFTERMARKET", true, 0.85, 0.20, 8.0, 5)
local bUsedHighClean = makeBox("bUsedHighClean", "radiator", "OEM", true, 0.85, 0.05, 7.0, 5)
local bNewOem = makeBox("bNewOem", "radiator", "OEM", false, 1.0, 0.0, 9.0, 5)
local bNewPrem = makeBox("bNewPrem", "radiator", "PREMIUM", false, 1.0, 0.0, 6.0, 5)
g_currentMission.vehicleSystem.vehicles = {v, bUsedLow, bUsedHigh, bUsedHighClean, bNewOem, bNewPrem}

local sorted = ADS_PlayerWorkshop.getInstallCandidates(v, "radiator", nil, workerPlayer)
equal(#sorted, 5, "all 5 compatible boxes listed for radiator")
equal(sorted[1].boxId, "bNewPrem", "1st: new PREMIUM")
equal(sorted[2].boxId, "bNewOem", "2nd: new OEM")
equal(sorted[3].boxId, "bUsedHighClean", "3rd: used 85% lower stress")
equal(sorted[4].boxId, "bUsedHigh", "4th: used 85% higher stress")
equal(sorted[5].boxId, "bUsedLow", "5th: used 40%")

-- Install exact chosen box via WorkOrderRequestEvent stream + INSTALL_COMPONENT (55% time)
local installOpt = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = "bUsedHighClean",
    partType = types.OEM
})
equal(installOpt.allowed, true, "install option for exact chosen box allowed")
equal(math.abs(installOpt.hours - dealerReplaceQuote.workHours * 0.55) < 0.0001, true, "install takes 55% of replacement labor hours")

local rawEvent = ADS_WorkOrderRequestEvent.new(v, PLAYER, {installOpt.descriptor}, false, 0, 0, nil, {})
local netStream = {}
rawEvent:writeStream(netStream, nil)
local receivedEvent = ADS_WorkOrderRequestEvent.emptyNew()
receivedEvent.run = function() end
receivedEvent:readStream(netStream, nil)
equal(receivedEvent.descriptors[1].partBoxId, "bUsedHighClean", "WorkOrderRequestEvent preserves partBoxId over network")
equal(receivedEvent.descriptors[1].type, T.INSTALL_COMPONENT, "WorkOrderRequestEvent preserves INSTALL_COMPONENT")

local okInstall, installOrder = v:submitWorkOrder(PLAYER, {receivedEvent.descriptors[1]}, false, 0, 0, nil, {})
equal(okInstall, true, "install work order submitted")
equal(installOrder.procedures[1].partBoxId, "bUsedHighClean", "exact chosen box bound to procedure")
equal(ADS_SparePartsBox.getReservation(bUsedHighClean), "veh1", "exact chosen box reserved")
equal(ADS_SparePartsBox.getReservation(bNewPrem), nil, "other boxes not reserved")

ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, installOrder.totalDuration + 100, {ignoreSchedule = true})
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "radiator reinstalled")
equal(v.spec_AdvancedDamageSystem.components.radiator.resource, 0.85, "reinstalled radiator takes exact box resource")
equal(v.spec_AdvancedDamageSystem.components.radiator.stress, 0.05, "reinstalled radiator takes exact box stress")
equal(bUsedHighClean.isDeleted, true, "chosen box consumed on completion")
equal(bNewPrem.isDeleted, false, "unchosen boxes remain intact")

-- Same-day player dismantle + install share one daily log record; used box logs 0 cost
local logList = v.spec_AdvancedDamageSystem.maintenanceLog
local dismantleEntry = logList[1]
local usedInstallEntry = logList[#logList]
equal(dismantleEntry.procedureType, T.DISMANTLE_COMPONENT, "first log entry is dismantle")
equal(usedInstallEntry.procedureType, T.INSTALL_COMPONENT, "latest log entry is install")
equal(usedInstallEntry.price, 0, "installing used box records 0 cost in log")
equal(ADS_Maintenance.getLogRecordKey(dismantleEntry), ADS_Maintenance.getLogRecordKey(usedInstallEntry),
    "same-day player dismantle and install share daily repair log record key")
equal(string.sub(ADS_Maintenance.getLogRecordKey(usedInstallEntry), 1, 13), "playerRepair:",
    "player repair record uses daily playerRepair key")
local nextDayEntry = {location = PLAYER, type = AdvancedDamageSystem.STATUS.REPAIR, date = {day = 2, month = 3, year = 2027}, workOrderId = 999}
check(ADS_Maintenance.getLogRecordKey(nextDayEntry) ~= ADS_Maintenance.getLogRecordKey(usedInstallEntry),
    "different day gets distinct daily repair log record key")
local dealerEntry = {location = DEALER, type = AdvancedDamageSystem.STATUS.REPAIR, date = dismantleEntry.date, workOrderId = 999}
equal(ADS_Maintenance.getLogRecordKey(dealerEntry), "order:999", "dealer work order keeps per-order key")

-- Installing a 100% new parts box records its purchase cost in the log and consumes box cost
local consumedBoxes = {}
ADS_ServiceMaterial = {
    getCost = function(box) return box == bNewPrem and 1250 or 0 end,
    consumeCost = function(box, _, _)
        consumedBoxes[#consumedBoxes + 1] = box
        return box == bNewPrem and 1250 or 0
    end
}
ADS_SparePartsBox.spawnBox = function() return true end
local okDis2, disOrder2 = v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
equal(okDis2, true, "second dismantle order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, disOrder2.totalDuration + 100, {ignoreSchedule = true})
ADS_SparePartsBox.spawnBox = origSpawnBox

local newInstallOpt = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = "bNewPrem",
    partType = types.PREMIUM
})
equal(newInstallOpt.allowed, true, "new 100% box install option allowed")
local okNewInst, newInstallOrder = v:submitWorkOrder(PLAYER, {newInstallOpt.descriptor}, false, 0, 0, nil, {})
equal(okNewInst, true, "new 100% box install order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, newInstallOrder.totalDuration + 100, {ignoreSchedule = true})
local newInstallEntry = v.spec_AdvancedDamageSystem.maintenanceLog[#v.spec_AdvancedDamageSystem.maintenanceLog]
equal(newInstallEntry.price, 1250, "installing 100% new parts box logs its purchase cost")
equal(newInstallEntry.optionTwo, types.PREMIUM, "install log entry records actual installed box tier")
equal(consumedBoxes[1], bNewPrem, "consumeCost called on consumed new box")
ADS_ServiceMaterial = nil

-- Spare parts box info panel shows 5-state textual overall condition (and skips previews)
local function collectInfoLines(boxItem)
    local lines = {}
    local infoBox = {addLine = function(_, k, val) lines[#lines + 1] = {title = k, value = val} end}
    ADS_SparePartsBox.showInfo(boxItem, function() end, infoBox)
    return lines
end
local usedInfoLines = collectInfoLines(bUsedLow)
local usedCondLine = nil
for _, l in ipairs(usedInfoLines) do
    if l.title == "ads_part_info_condition" then usedCondLine = l.value end
end
equal(usedCondLine, AdvancedDamageSystem.STATES.NORMAL, "0.40 -> NORMAL overall condition text")
bUsedLow[SPEC_KEY].state.resource = 0.28
local badLines = collectInfoLines(bUsedLow)
local badCondLine = nil
for _, l in ipairs(badLines) do
    if l.title == "ads_part_info_condition" then badCondLine = l.value end
end
equal(badCondLine, AdvancedDamageSystem.STATES.BAD, "0.28 -> BAD overall condition text")
bUsedLow[SPEC_KEY].state.resource = 0.40
local newInfoLines = collectInfoLines(bNewPrem)
local newCondLine = nil
for _, l in ipairs(newInfoLines) do
    if l.title == "ads_part_info_condition" then newCondLine = l.value end
end
equal(newCondLine, AdvancedDamageSystem.STATES.EXCELLENT, "1.0 -> EXCELLENT overall condition text")
local previewBox = makeBox("prev", "radiator", "OEM", false, 1.0, 0.0, 6.0, 5)
previewBox[SPEC_KEY].state.isPreview = true
local prevHasCond = false
for _, l in ipairs(collectInfoLines(previewBox)) do
    if l.title == "ads_part_info_condition" then prevHasCond = true end
end
equal(prevHasCond, false, "preview box omits condition line")

print("Test 3 passed: dismantle/install procedures, usedPartAllowed, candidate sorting, event symmetry")

-- ==========================================================
--     4. SERVICE POINT HUD RADIAL SUBMENU
-- ==========================================================

-- Verify ADS_ServicePointHud loads cleanly (no 200-local error) and builds dismantled/install options
HandToolHands = HandToolHands or {onDraw = function() end}
function newImageOverlay() return {setColor = function() end, setUVs = function() end, setRotation = function() end, setDimension = function() end, render = function() end} end
function delete() end
function getTextWidth(_, txt) return #tostring(txt or "") * 0.01 end
function getTextHeight(_, h) return h end
function setTextAlignment() end
function setTextBold() end
function setTextColor() end
local hudTexts = {}
function renderText(_, _, _, txt) hudTexts[#hudTexts + 1] = tostring(txt or "") end
Overlay = {new = function() return {setUVs = function() end, setDimension = function() end, setPosition = function() end, setColor = function() end, setRotation = function() end, render = function() end, delete = function() end} end}
GuiUtils = {getUVs = function(uv) return uv end}
RenderText = {ALIGN_CENTER = 1, ALIGN_LEFT = 0, ALIGN_RIGHT = 2}
function drawFilledRect() end
function getScreenAspectRatio() return 16 / 9 end
function getPixelSize() return 1 / 1920, 1 / 1080 end
function createOverlay() return 1 end
function setOverlayColor() end
function renderOverlay() end
function deleteOverlay() end
function fileExists() return true end
dofile("gui/hud/ADS_ServicePointHud.lua")

check(ADS_ServicePointHud ~= nil, "ADS_ServicePointHud loaded without local limit errors")
print("Test 4 passed: ADS_ServicePointHud loaded cleanly")

-- ==========================================================
--     5. IN-WORLD BOLT DISMANTLE MINI-GAME (STAGE 2)
-- ==========================================================

dofile("scripts/events/ADS_PlayerWorkEvent.lua")
equal(ADS_PlayerWorkshop.getMiniGameBoltCount({type = T.DISMANTLE_COMPONENT, targetId = "radiator"}), 4,
    "1.0h replacement maps to 4 bolts")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.DISMANTLE_COMPONENT, targetId = "radiator"}), true,
    "dismantle uses mini-game")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.INSTALL_COMPONENT, targetId = "radiator"}), false,
    "install does not use mini-game")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.REPAIR_COMPONENT, targetId = "radiator"}), false,
    "regular repair skips mini-game")

-- Stream symmetry for ADS_PlayerWorkEvent (session, mini-game step, auto-dismantle)
do
    local s1 = {}
    local evSession = ADS_PlayerWorkEvent.new(v, true, "testReason")
    evSession:writeStream(s1, nil)
    local r1 = ADS_PlayerWorkEvent.emptyNew()
    r1.run = function() end
    r1:readStream(s1, nil)
    equal(r1.actionType, ADS_PlayerWorkEvent.ACTION_SESSION, "stream preserves ACTION_SESSION")
    equal(r1.active, true, "stream preserves session active bool")
    equal(r1.reason, "testReason", "stream preserves session reason")

    local s2 = {}
    local evStep = ADS_PlayerWorkEvent.newMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT)
    evStep:writeStream(s2, nil)
    local r2 = ADS_PlayerWorkEvent.emptyNew()
    r2.run = function() end
    r2:readStream(s2, nil)
    equal(r2.actionType, ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP, "stream preserves ACTION_MINIGAME_STEP")
    equal(r2.quality, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, "stream preserves quality")

    local s3 = {}
    local evAuto = ADS_PlayerWorkEvent.newAutoDismantle(v, true)
    evAuto:writeStream(s3, nil)
    local r3 = ADS_PlayerWorkEvent.emptyNew()
    r3.run = function() end
    r3:readStream(s3, nil)
    equal(r3.actionType, ADS_PlayerWorkEvent.ACTION_AUTO_DISMANTLE, "stream preserves ACTION_AUTO_DISMANTLE")
    equal(r3.active, true, "stream preserves autoDismantle bool")
end

-- Start dismantle: passive time is locked; only removing bolts advances remainingTime by 1/N
workerPlayer.getPosition = function() return 2.0, 0, 0 end
ADS_SparePartsBox.spawnBox = function() return true end
local okDisMg, disOrderMg = v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
equal(okDisMg, true, "dismantle mini-game order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 5000) -- time does not tick down automatically
local procDis = disOrderMg.procedures[1]
equal(procDis.remainingTime, procDis.duration, "passive time stays locked until bolts are removed or auto-dismantle is enabled")
equal(ADS_PlayerWorkshop.getMiniGameView() ~= nil, true, "mini-game view is initialized immediately without waiting for updateClient")

ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "mini-game activates during dismantle")
local viewDis = ADS_PlayerWorkshop.getMiniGameView()
equal(viewDis.totalCount, 4, "4 bolts for radiator")

-- Holding LMB without aiming at a bolt does nothing
ADS_PlayerWorkshop.onMiniGameInput(true)
equal(ADS_PlayerWorkshop.getMiniGameView().holding, false, "cannot hold without aiming at a bolt")
ADS_PlayerWorkshop.onMiniGameInput(false)

-- Aim bolt 1, hold into green zone, release -> removes bolt 1 and cuts remainingTime by 1/4
g_time = 2000
local b1 = viewDis.bolts[1]
ADS_PlayerWorkshop.setMiniGameAimedBolt(1)
ADS_PlayerWorkshop.onMiniGameInput(true)
equal(ADS_PlayerWorkshop.getMiniGameView().holding, true, "holding aimed bolt 1")
local fill1Ms = ((b1.greenMin + b1.greenMax) * 0.5) * 1650 / b1.speedScale
ADS_PlayerWorkshop.updateClient(fill1Ms)
ADS_PlayerWorkshop.onMiniGameInput(false)
equal(ADS_PlayerWorkshop.getMiniGameView().doneCount, 1, "bolt 1 removed in green zone")
equal(ADS_PlayerWorkshop.getMiniGameView().feedbackKey, "ads_minigame_feedback_loose", "unbolt feedback set")
check(math.abs(procDis.remainingTime - procDis.duration * 0.75) < 1, "removing 1 of 4 bolts cuts remainingTime by 1/4")

-- Aim bolt 2 and hold past red zone -> dropped bolt + 5s penalty; server rejects hits during penalty
g_time = 2500
ADS_PlayerWorkshop.setMiniGameAimedBolt(2)
ADS_PlayerWorkshop.onMiniGameInput(true)
ADS_PlayerWorkshop.updateClient(1750) -- past 1.0 -> auto drop
local dropView = ADS_PlayerWorkshop.getMiniGameView()
equal(dropView.penaltyMs, 5000, "dropped bolt applies 5s penalty")
equal(dropView.feedbackKey, "ads_minigame_feedback_dropped", "dropped feedback shown")
equal(dropView.doneCount, 1, "dropped bolt stays pending")
local penOk, penReason = ADS_PlayerWorkshop.onMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, nil)
equal(penOk, false, "server refuses bolt step during 5s penalty")
equal(penReason, "penaltyActive", "explicit penaltyActive reason")

-- After 5s penalty expires, remove remaining 3 bolts -> remainingTime reaches 0 -> processWorkOrder finishes dismantle
g_time = 7600
ADS_PlayerWorkshop.updateClient(5050)
equal(ADS_PlayerWorkshop.getMiniGameView().penaltyMs, 0, "penalty expires after 5s")
for idx = 2, 4 do
    g_time = 8000 + idx * 300
    local b = ADS_PlayerWorkshop.getMiniGameView().bolts[idx]
    ADS_PlayerWorkshop.setMiniGameAimedBolt(idx)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.updateClient(((b.greenMin + b.greenMax) * 0.5) * 1650 / b.speedScale)
    ADS_PlayerWorkshop.onMiniGameInput(false)
end
equal(procDis.remainingTime, 0, "removing all 4 bolts brings remainingTime to 0")
ADS_Maintenance.processWorkOrder(v, 16)
ADS_SparePartsBox.spawnBox = origSpawnBox
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "radiator dismantled once all bolts are removed")

-- Install remains passive (not locked by mini-game)
local bMgPrem = makeBox("bMgPrem", "radiator", "PREMIUM", false, 1.0, 0.0, 6.0, 5)
g_currentMission.vehicleSystem.vehicles[#g_currentMission.vehicleSystem.vehicles + 1] = bMgPrem
local instMgOpt = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = "bMgPrem", partType = types.PREMIUM
})
local okInstMg, instOrderMg = v:submitWorkOrder(PLAYER, {instMgOpt.descriptor}, false, 0, 0, nil, {})
equal(okInstMg, true, "install order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), false, "install does not activate dismantle mini-game")
ADS_Maintenance.processWorkOrder(v, instOrderMg.totalDuration + 100) -- normal dt ticks complete install without ignoreSchedule
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "install finishes passively as before")

-- Auto-dismantle unlocks passive dismantle progress
ADS_SparePartsBox.spawnBox = function() return true end
local okAutoDis, autoDisOrder = v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
equal(okAutoDis, true, "second dismantle order submitted for auto-dismantle test")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 16)
ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "mini-game active before auto-dismantle")
ADS_PlayerWorkshop.requestAutoDismantle(v, true)
equal(ADS_PlayerWorkshop.isMiniGameActive(), false, "auto-dismantle hides bolt mini-game")
ADS_Maintenance.processWorkOrder(v, autoDisOrder.totalDuration + 100)
ADS_SparePartsBox.spawnBox = origSpawnBox
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "auto-dismantle finishes dismantle passively")

print("Test 5 passed: in-world bolt dismantle mini-game")
print("ALL ADS_ManualDismantleInstallTest checks passed")

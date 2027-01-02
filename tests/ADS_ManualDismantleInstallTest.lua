-- Tests for two-step manual component dismantling and installation via impact wrench:
-- component dismantled state, v8->v9 save compatibility, engine start blocking,
-- dismantle/install procedures (45%/55% split, drop beside player, exact box reservation),
-- used-part installation, candidate sorting, WorkOrderRequestEvent stream symmetry,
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
    getVehicleCapability = function(vehicle, key)
        local caps = vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
        return caps ~= nil and caps[key] == true
    end,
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
-- A price refusal logs the mismatch and resends the settings.
Logging = {info = function() end}
ADS_SettingsSyncEvent = {synchronize = function() end}

-- Load startMotor / getCanMotorRun behavior from ADS_VehiclePerformance for blocking tests.
-- (We test the actual functions defined in ADS_VehiclePerformance.lua by loading it after mocks.)
local function makeVehicle(capabilities)
    local v = {
        isServer = true,
        uniqueId = "veh1",
        configFileName = "tractor.xml",
        rootNode = {x = 0, y = 0, z = 0},
        size = {width = 3, length = 6, widthOffset = 0, lengthOffset = 0},
        propertyState = 1,
        spec_motorized = {},
        spec_AdvancedDamageSystem = {
            adsVehicleCapabilities = capabilities,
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
equal(ADS_Components.STATE_VERSION, 10, "component state includes the defect discovery")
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
--     3. DISMANTLE / INSTALL PROCEDURES & USED PARTS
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
v.spec_AdvancedDamageSystem.components.radiator.defect = true
v.spec_AdvancedDamageSystem.components.starterMotor.defect = true
ADS_Components.revealPartDefects(v, {radiator = true})
equal(ADS_Components.isPartDefectRevealed(v, "starterMotor"), false, "another zone's defect remains hidden")
local breakdownProgress = 0.99999
v.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE = {
    componentId = "radiator", breakdownProgress = breakdownProgress,
    isVisible = true, isSelectedForRepair = false
}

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
equal(spawnedCalls[1].options.partState.defect, true, "spawned box keeps the defect")
equal(spawnedCalls[1].options.partState.defectRevealed, true, "spawned box keeps the discovery")
equal(ADS_Components.isPartDefectRevealed(v, "radiator"), false, "discovery leaves the donor")
equal(v.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE, nil, "fault leaves the donor vehicle")
-- Dropped beside player (around x=10, z=5), not at vehicle origin (0,0)
check(spawnedCalls[1].options.position[1] > 8, "spawned box placed near worker player")
local removedRadiator = spawnedCalls[1].options.partState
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

-- A compatible used brake box is selectable even at full condition.
ADS_Components.dismantleComponent(v, "brakeMechanisms")
local usedBrakeBox = makeBox("usedBrake", "brakeMechanisms", "OEM", true, 1, 0, 11, 5)
g_currentMission.vehicleSystem.vehicles = {v, usedBrakeBox}
local brakeCandidates = ADS_PlayerWorkshop.getInstallCandidates(v, "brakeMechanisms", nil, workerPlayer)
equal(#brakeCandidates, 1, "used brake box is offered")
local brakeInventory = ADS_PlayerWorkshop.scanParts(v)
local function brakeAvailable()
    return ADS_PlayerWorkshop.getAvailableInstallParts(v, brakeInventory).brakeMechanisms
end
equal(brakeAvailable(), true, "used part is available for the wrench badge")
usedBrakeBox[SPEC_KEY].reservation.vehicleId = "other"
equal(brakeAvailable(), nil, "reserved part cannot trigger a check")
usedBrakeBox[SPEC_KEY].reservation.vehicleId = ""
local brakeModel = usedBrakeBox[SPEC_KEY].state.vehicleModel
usedBrakeBox[SPEC_KEY].state.vehicleModel = "other"
equal(brakeAvailable(), nil, "wrong model cannot trigger a check")
usedBrakeBox[SPEC_KEY].state.vehicleModel = brakeModel
local brakeOption = ADS_PlayerWorkshop.getHandWorkOption(v, "brakeMechanisms", T.INSTALL_COMPONENT, {}, nil)
equal(brakeOption.allowed, true, "compatible used brakes can be installed")
equal(brakeOption.descriptor.partBoxId, usedBrakeBox.uniqueId, "installation picks the used brake box")

-- New parts first (sorted by tier, then distance), then used parts sorted by condition (resource desc, stress asc)
local bUsedLow = makeBox("bUsedLow", "radiator", "PREMIUM", true, 0.40, 0.10, 9.5, 5)
local bUsedHigh = makeBox("bUsedHigh", "radiator", "AFTERMARKET", true, 0.85, 0.20, 8.0, 5)
local bUsedHighClean = makeBox("bUsedHighClean", "radiator", "OEM", true, 0.85, 0.05, 7.0, 5)
bUsedHighClean[SPEC_KEY].state.defect = removedRadiator.defect
bUsedHighClean[SPEC_KEY].state.defectRevealed = removedRadiator.defectRevealed
bUsedHighClean[SPEC_KEY].state.breakdowns = removedRadiator.breakdowns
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

local knownDefect = makeBox("aKnownDefect", "radiator", "OEM", true, 0.85, 0.05, 7.0, 5)
knownDefect[SPEC_KEY].state.defectRevealed = true
local soundPart = makeBox("zSound", "radiator", "OEM", true, 0.85, 0.05, 7.0, 5)
g_currentMission.vehicleSystem.vehicles = {v, knownDefect, soundPart}
local equalCondition = ADS_PlayerWorkshop.getInstallCandidates(v, "radiator", nil, workerPlayer)
equal(equalCondition[1].boxId, "zSound", "sound part precedes equally worn known defective part")
local originalRequirement = ADS_Maintenance.getProcedurePartRequirement
ADS_Maintenance.getProcedurePartRequirement = function()
    return {componentId = "radiator", tier = "OEM", quantity = 1}
end
local _, _, allocations = ADS_PlayerWorkshop.checkOrderParts(v, {{}}, {boxes = {knownDefect, soundPart}})
ADS_Maintenance.getProcedurePartRequirement = originalRequirement
equal(allocations[1].boxes[1].uniqueId, "zSound", "work order selects sound part over equal known defective part")
g_currentMission.vehicleSystem.vehicles = {v, bUsedLow, bUsedHigh, bUsedHighClean, bNewOem, bNewPrem}

-- Install exact chosen box via WorkOrderRequestEvent stream + INSTALL_COMPONENT (55% time)
local clientBox = makeBox("clientUsedHighClean", "radiator", "OEM", true, 0.85, 0.05, 7.0, 5)
g_currentMission.vehicleSystem.vehicles[4] = clientBox
local installOpt = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = clientBox.uniqueId,
    partType = types.OEM
})
equal(installOpt.allowed, true, "install option for exact chosen box allowed")
equal(math.abs(installOpt.hours - dealerReplaceQuote.workHours * 0.55) < 0.0001, true, "install takes 55% of replacement labor hours")

local function transferInstallRequest(serverBox)
    NetworkUtil.getObjectId = function(box)
        equal(box, clientBox, "request writes the network ID of the exact box picked by the client")
        return 42
    end
    NetworkUtil.getObject = function(id)
        equal(id, 42, "server receives the selected box's network ID")
        return serverBox
    end
    local rawEvent = ADS_WorkOrderRequestEvent.new(v, PLAYER, {installOpt.descriptor}, false, 0, 0, nil, {})
    local netStream = {}
    rawEvent:writeStream(netStream, nil)
    local receivedEvent = ADS_WorkOrderRequestEvent.emptyNew()
    receivedEvent.run = function() end
    receivedEvent:readStream(netStream, nil)
    return receivedEvent
end

g_currentMission.vehicleSystem.vehicles[4] = bUsedHighClean
local missingBoxEvent = transferInstallRequest(nil)
local okMissingBox, missingBoxReason = missingBoxEvent:submit(nil, 1)
equal(okMissingBox, false, "unresolved box selection is refused even when another compatible box is nearby")
equal(missingBoxReason, "playerPartRequired", "missing selected box returns the existing parts error")

local receivedEvent = transferInstallRequest(bUsedHighClean)
equal(receivedEvent.descriptors[1].partBoxId, "bUsedHighClean", "request resolves the server's own box uniqueId")
equal(receivedEvent.descriptors[1].type, T.INSTALL_COMPONENT, "WorkOrderRequestEvent preserves INSTALL_COMPONENT")

local okInstall, installOrder = receivedEvent:submit(nil, 1)
equal(okInstall, true, "install work order submitted")
equal(installOrder.procedures[1].partBoxId, "bUsedHighClean", "exact chosen box bound to procedure")
equal(ADS_SparePartsBox.getReservation(bUsedHighClean), "veh1", "exact chosen box reserved")
equal(ADS_SparePartsBox.getReservation(bNewPrem), nil, "other boxes not reserved")

local originalRaiseDirtyFlags = v.raiseDirtyFlags
local breakdownsDirty = false
v.spec_AdvancedDamageSystem.adsDirtyFlag_breakdowns = 32
v.raiseDirtyFlags = function(self, flag)
    if flag == self.spec_AdvancedDamageSystem.adsDirtyFlag_breakdowns then
        breakdownsDirty = true
    end
end
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, installOrder.totalDuration + 100, {ignoreSchedule = true})
v.raiseDirtyFlags = originalRaiseDirtyFlags
equal(breakdownsDirty, true, "restored failure is queued for sync")
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "radiator reinstalled")
equal(v.spec_AdvancedDamageSystem.components.radiator.resource, 0.85, "reinstalled radiator takes exact box resource")
equal(v.spec_AdvancedDamageSystem.components.radiator.stress, 0.05, "reinstalled radiator takes exact box stress")
equal(v.spec_AdvancedDamageSystem.components.radiator.defect, true, "reinstalled radiator retains the defect")
equal(ADS_Components.isPartDefectRevealed(v, "radiator"), true, "reinstall restores the discovery without inspection")
ADS_Components.saveState(v, mockXml, "veh")
local vReloaded = makeVehicle()
ADS_Components.loadState(vReloaded, mockXml, "veh")
equal(ADS_Components.isPartDefectRevealed(vReloaded, "radiator"), true, "installed discovery survives save/load")
local discoveredStream = {}
ADS_Components.writeStream(vReloaded, discoveredStream)
ADS_Components.readStream(vClient, discoveredStream)
equal(ADS_Components.isPartDefectRevealed(vClient, "radiator"), true, "installed discovery reaches a client")
local _, transferredPart = ADS_Components.dismantleComponent(vReloaded, "radiator")
local donorReplacement = {resource = 1, stress = 0, isUsed = true, defect = false}
equal(ADS_Components.replaceComponent(vReloaded, "radiator", types.OEM, {partState = donorReplacement}),
    true, "healthy radiator installs on the donor")
equal(ADS_Components.isPartDefectRevealed(vReloaded, "radiator"), false, "healthy part has no discovery")
local receiver = makeVehicle()
equal(ADS_Components.replaceComponent(receiver, "radiator", types.OEM, {partState = transferredPart}),
    true, "diagnosed radiator installs on another vehicle")
equal(ADS_Components.isPartDefectRevealed(receiver, "radiator"), true, "discovery follows the part across vehicles")
local restoredFailure = v.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE
check(restoredFailure ~= nil, "reinstalled radiator retains its active failure")
equal(restoredFailure.breakdownProgress, breakdownProgress, "reinstalled failure stays below the terminal threshold")
equal(restoredFailure.isVisible, true, "reinstalled failure keeps visibility")
equal(restoredFailure.isSelectedForRepair, false, "reinstalled failure keeps repair selection")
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
local usedCondLine, usedStatusLine = nil, nil
for _, l in ipairs(usedInfoLines) do
    if l.title == "ads_part_info_condition" then usedCondLine = l.value end
    if l.title == "ads_part_info_status" then usedStatusLine = l.value end
end
equal(usedCondLine, AdvancedDamageSystem.STATES.NORMAL, "0.40 -> NORMAL overall condition text")
equal(usedStatusLine, "ads_wrench_part_used", "used box info panel shows Used status")
bUsedLow[SPEC_KEY].state.resource = 0.28
local badLines = collectInfoLines(bUsedLow)
local badCondLine = nil
for _, l in ipairs(badLines) do
    if l.title == "ads_part_info_condition" then badCondLine = l.value end
end
equal(badCondLine, AdvancedDamageSystem.STATES.BAD, "0.28 -> BAD overall condition text")
bUsedLow[SPEC_KEY].state.resource = 0.40
local newInfoLines = collectInfoLines(bNewPrem)
local newCondLine, newStatusLine = nil, nil
for _, l in ipairs(newInfoLines) do
    if l.title == "ads_part_info_condition" then newCondLine = l.value end
    if l.title == "ads_part_info_status" then newStatusLine = l.value end
end
equal(newCondLine, AdvancedDamageSystem.STATES.EXCELLENT, "1.0 -> EXCELLENT overall condition text")
equal(newStatusLine, "ads_wrench_part_new", "new box info panel shows New status")
local pristineUsedBox = makeBox("pristineUsed", "radiator", "OEM", true, 1.0, 0.0, 6.0, 5)
local pristineStatusLine = nil
for _, l in ipairs(collectInfoLines(pristineUsedBox)) do
    if l.title == "ads_part_info_status" then pristineStatusLine = l.value end
end
equal(pristineStatusLine, "ads_wrench_part_used", "pristine removed box still shows Used status")
local previewBox = makeBox("prev", "radiator", "OEM", false, 1.0, 0.0, 6.0, 5)
previewBox[SPEC_KEY].state.isPreview = true
local prevHasCond, prevHasStatus = false, false
for _, l in ipairs(collectInfoLines(previewBox)) do
    if l.title == "ads_part_info_condition" then prevHasCond = true end
    if l.title == "ads_part_info_status" then prevHasStatus = true end
end
equal(prevHasCond, false, "preview box omits condition line")
equal(prevHasStatus, false, "preview box omits status line")

print("Test 3 passed: dismantle/install procedures, used parts, candidate sorting, event symmetry")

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
function streamWriteInt32(s, v) s[#s + 1] = v end
function streamReadInt32(s) return table.remove(s, 1) end
equal(ADS_PlayerWorkshop.getMiniGameBoltCount({type = T.DISMANTLE_COMPONENT, targetId = "radiator"}), 8,
    "1.0h replacement maps to 8 bolts (doubled)")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.DISMANTLE_COMPONENT, targetId = "radiator"}), true,
    "dismantle uses mini-game")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.INSTALL_COMPONENT, targetId = "radiator"}), true,
    "install uses mini-game (seat + cross-pattern torque)")
equal(ADS_PlayerWorkshop.isMiniGameProcedure({type = T.REPAIR_COMPONENT, targetId = "radiator"}), true,
    "regular repair uses defect-finding + balancing mini-game")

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
    local step = {orderId = 70001, procedureId = 3, stepId = 80002, hits = 2}
    local evStep = ADS_PlayerWorkEvent.newMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, step)
    evStep:writeStream(s2, nil)
    local r2 = ADS_PlayerWorkEvent.emptyNew()
    r2.run = function() end
    r2:readStream(s2, nil)
    equal(r2.actionType, ADS_PlayerWorkEvent.ACTION_MINIGAME_STEP, "stream preserves ACTION_MINIGAME_STEP")
    equal(r2.quality, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, "stream preserves quality")
    for key, value in pairs(step) do equal(r2.progress[key], value, "attempt field " .. key) end
    equal(#s2, 0, "no unread step data")

    step.penaltyMs = 3210
    step.pendingExtract = true
    for _, ev in ipairs({ADS_PlayerWorkEvent.newMiniGameRejection(v, step), ADS_PlayerWorkEvent.new(v, true, "", step)}) do
        local stream = {}
        ev:writeStream(stream, nil)
        local received = ADS_PlayerWorkEvent.emptyNew()
        received.run = function() end
        received:readStream(stream, nil)
        equal(received.actionType, ev.actionType, "server progress action")
        for key, value in pairs(step) do
            if key ~= "stepId" or ev.actionType ~= ADS_PlayerWorkEvent.ACTION_SESSION then
                equal(received.progress[key], value, "server progress field " .. key)
            end
        end
        equal(#stream, 0, "no unread server progress data")
    end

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
local mgCfg = ADS_PlayerWorkshop.getMiniGameConfig()
equal(mgCfg.UNBOLT_FILL_MS, 1270, "unbolt fill is 30% faster (1270 ms)")
local viewDis = ADS_PlayerWorkshop.getMiniGameView()
equal(viewDis.totalCount, 8, "8 bolts for radiator")
local w0 = viewDis.bolts[2].greenMax - viewDis.bolts[2].greenMin

-- Holding LMB without aiming at a bolt does nothing
ADS_PlayerWorkshop.onMiniGameInput(true)
equal(ADS_PlayerWorkshop.getMiniGameView().holding, false, "cannot hold without aiming at a bolt")
ADS_PlayerWorkshop.onMiniGameInput(false)

-- Aim bolt 1, hold into green zone, release -> rotates bolt 1, removes it, sets bolt feedback, cuts remainingTime by 1/8, narrows green zone
g_time = 2000
local b1 = viewDis.bolts[1]
ADS_PlayerWorkshop.setMiniGameAimedBolt(1)
ADS_PlayerWorkshop.onMiniGameInput(true)
equal(ADS_PlayerWorkshop.getMiniGameView().holding, true, "holding aimed bolt 1")
local fill1Ms = ((b1.greenMin + b1.greenMax) * 0.5) * mgCfg.UNBOLT_FILL_MS / b1.speedScale
ADS_PlayerWorkshop.updateClient(fill1Ms)
check((viewDis.bolts[1].angle or 0) > 0, "bolt rotates while unscrewing")
ADS_PlayerWorkshop.onMiniGameInput(false)
equal(ADS_PlayerWorkshop.getMiniGameView().doneCount, 1, "bolt 1 removed in green zone")
equal(ADS_PlayerWorkshop.getMiniGameView().feedbackKey, "ads_minigame_feedback_loose", "unbolt feedback set")
equal(ADS_PlayerWorkshop.getMiniGameView().feedbackBoltIndex, 1, "feedback attaches to bolt 1")
check(math.abs(procDis.remainingTime - procDis.duration * 0.875) < 1, "removing 1 of 8 bolts cuts remainingTime by 1/8")
local w1 = viewDis.bolts[2].greenMax - viewDis.bolts[2].greenMin
check(w1 < w0 - 0.005, "green zone narrows after 1st bolt")

-- A stalled server processes two predictions together. Neither the rejected
-- bolt nor a step depending on it may advance work. Exercise both wire paths.
do
    local P, EventType = ADS_PlayerWorkshop, ADS_PlayerWorkEvent
    local oldServer, oldClient, users = g_server, g_client, g_currentMission.userManager
    local requests, responses = {}, {}
    local peer = {getIsServer = function() return false end, sendEvent = function(_, ev) responses[#responses + 1] = ev end}
    local server = {getIsServer = function() return true end, sendEvent = function(_, ev) requests[#requests + 1] = ev end}
    g_currentMission.userManager = {getUserIdByConnection = function(_, c) return c == peer and 1 or 2 end}
    local function deliver(ev, from)
        local stream = {}
        ev:writeStream(stream, nil)
        EventType.emptyNew():readStream(stream, from)
        equal(#stream, 0, "mini-game packet consumed")
    end
    local function predict(idx)
        local b = P.getMiniGameView().bolts[idx]
        P.setMiniGameAimedBolt(idx)
        P.onMiniGameInput(true)
        P.updateClient((b.greenMin + b.greenMax) * 0.5 * mgCfg.UNBOLT_FILL_MS / b.speedScale)
        P.onMiniGameInput(false)
    end
    g_server, g_client, v.isServer = nil, {getServerConnection = function() return server end}, false
    predict(8)
    predict(4)
    equal(P.getMiniGameView().doneCount, 3, "pending hits feel immediate")
    equal(#requests, 2, "one request per attempt")
    g_server, v.isServer, g_time = oldServer, true, 2050
    local remaining = procDis.remainingTime
    local step = requests[1].progress
    step.orderId = step.orderId + 1
    deliver(requests[1], peer)
    step.orderId = step.orderId - 1
    step.procedureId = step.procedureId + 1
    deliver(requests[1], peer)
    step.procedureId = step.procedureId - 1
    equal(#responses, 0, "old order and procedure cannot trigger corrections for their replacement")
    deliver(requests[1], peer)
    g_time = 2300
    deliver(requests[2], peer)
    equal(#responses, 2, "rate-limited and dependent hits both refused")
    equal(procDis.remainingTime, remaining, "no time credited for refused steps")
    g_server, v.isServer = nil, false
    local reply = responses[1].progress
    reply.procedureId = reply.procedureId + 1
    deliver(responses[1], server)
    reply.procedureId = reply.procedureId - 1
    deliver(responses[1], peer)
    equal(P.getMiniGameView().doneCount, 3, "ignore stale procedure and client-origin corrections")
    deliver(responses[1], server)
    local view = P.getMiniGameView()
    equal(view.doneCount, 1, "rollback to the confirmed count")
    equal(view.bolts[1].status, "removed", "accepted bolt preserved")
    equal(view.bolts[8].status, "pending", "rejected bolt can be retried")
    equal(view.bolts[4].status, "pending", "later prediction can be retried")
    predict(6)
    deliver(responses[2], server)
    equal(P.getMiniGameView().doneCount, 2, "late rejection cannot erase a fresh retry")
    g_server, v.isServer = oldServer, true
    procDis.miniGamePenaltyUntil = g_time + 150
    deliver(requests[3], peer)
    deliver(responses[3], server)
    equal(P.getMiniGameView().doneCount, 1, "fresh rejection handled")
    equal(P.getMiniGameView().penaltyMs, 150, "server penalty restored")
    P.updateClient(150)
    g_client, g_currentMission.userManager = oldClient, users
end

-- Aim bolt 2 and hold past red zone -> dropped bolt + failed flag + bolt 2 feedback + 5s penalty; server rejects hits during penalty
g_time = 2500
ADS_PlayerWorkshop.setMiniGameAimedBolt(2)
ADS_PlayerWorkshop.onMiniGameInput(true)
ADS_PlayerWorkshop.updateClient(mgCfg.UNBOLT_FILL_MS + 100) -- past 1.0 -> auto drop
local dropView = ADS_PlayerWorkshop.getMiniGameView()
equal(dropView.penaltyMs, 5000, "dropped bolt applies 5s penalty")
equal(dropView.feedbackKey, "ads_minigame_feedback_dropped", "dropped feedback shown")
equal(dropView.feedbackBoltIndex, 2, "drop feedback attaches to bolt 2")
equal(dropView.doneCount, 1, "dropped bolt stays pending")
equal(dropView.bolts[2].failed, true, "dropped bolt is marked failed")
local penOk, penReason = ADS_PlayerWorkshop.onMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, nil)
equal(penOk, false, "server refuses bolt step during 5s penalty")
equal(penReason, "penaltyActive", "explicit penaltyActive reason")

-- After 5s extraction completes, bolt 2 automatically turns removed (green) without needing re-unscrewing,
-- remainingTime cuts by another 1/8, and green zone narrows further across remaining bolts 3..8.
g_time = 7600
ADS_PlayerWorkshop.updateClient(5050)
equal(ADS_PlayerWorkshop.getMiniGameView().penaltyMs, 0, "penalty expires after 5s")
equal(dropView.bolts[2].status, "removed", "extracted bolt 2 turns removed (green) after 5s")
equal(dropView.bolts[2].failed, false, "extracted bolt 2 clears red failed mark")
equal(ADS_PlayerWorkshop.getMiniGameView().doneCount, 2, "bolt 2 counts toward completed bolts")
check(math.abs(procDis.remainingTime - procDis.duration * 0.75) < 1, "extracted bolt 2 reduces remainingTime by 1/8")
local widthsAfter = {}
do
    -- Regression test: releasing LMB inside the red zone (greenMax < g < 1.0) must keep boltIndex,
    -- trigger 5s penalty, mark bolt 3 failed, play back-to-back extraction accents (variants 11..20),
    -- stop the extraction sound on completion, and turn bolt 3 removed.
    local prevAudio, prevMain = ADS_Audio, ADS_Main
    local playedSounds, extractVariants, stoppedAccents = {}, {}, {}
    ADS_Main = {vehicles = {}}
    ADS_Audio = {
        getDefinition = function() return nil end,
        play = function(veh, id, opts)
            playedSounds[#playedSounds + 1] = {vehicle = veh, id = id, variant = opts and opts.variant or nil}
            if id == "vehicle.repair.accent" and opts ~= nil and opts.variant ~= nil then
                extractVariants[#extractVariants + 1] = opts.variant
            end
            return true
        end,
        isPlaying = function() return false end,
        stop = function(veh, id, opts)
            stoppedAccents[#stoppedAccents + 1] = {vehicle = veh, id = id, variant = opts and opts.variant or nil}
            return true
        end
    }

    g_time = 8200
    local b3 = ADS_PlayerWorkshop.getMiniGameView().bolts[3]
    widthsAfter[3] = b3.greenMax - b3.greenMin
    ADS_PlayerWorkshop.setMiniGameAimedBolt(3)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    local redHoldMs = ((b3.greenMax + 1.0) * 0.5) * mgCfg.UNBOLT_FILL_MS / b3.speedScale
    ADS_PlayerWorkshop.updateClient(redHoldMs)
    ADS_PlayerWorkshop.onMiniGameInput(false)

    local redDropView = ADS_PlayerWorkshop.getMiniGameView()
    equal(redDropView.penaltyMs, 5000, "red-zone release applies 5s penalty")
    equal(redDropView.bolts[3].failed, true, "red-zone release marks aimed bolt 3 failed")
    equal(redDropView.feedbackBoltIndex, 3, "red-zone release attaches feedback to bolt 3")
    equal(redDropView.doneCount, 2, "red-zone release keeps bolt 3 pending during extraction")

    extractVariants = {}
    stoppedAccents = {}
    for _ = 1, 5 do
        ADS_PlayerWorkshop.updateClient(200)
    end
    check(#extractVariants >= 4, "extraction chains repair11..repair20 accents continuously without gaps")
    for k, variant in ipairs(extractVariants) do
        check(variant >= 11 and variant <= 20, "extraction sound uses repair11..repair20 variants")
        if k > 1 then
            check(variant ~= extractVariants[k - 1], "consecutive extraction sound variants do not repeat")
        end
    end

    g_time = 13500
    ADS_PlayerWorkshop.updateClient(4100)
    local afterExtractView = ADS_PlayerWorkshop.getMiniGameView()
    equal(afterExtractView.penaltyMs, 0, "red-zone extraction penalty expires after 5s")
    equal(afterExtractView.bolts[3].status, "removed", "red-zone extracted bolt 3 turns removed")
    equal(afterExtractView.bolts[3].failed, false, "red-zone extracted bolt 3 clears failed flag")
    equal(afterExtractView.doneCount, 3, "red-zone extracted bolt 3 increments doneCount")
    check(#stoppedAccents >= 1, "active extraction sound is stopped when extraction completes")
    local hasScrewSuccess = false
    for _, s in ipairs(playedSounds) do
        if s.id == "player.repairGame.boltUnscrewSuccess" then hasScrewSuccess = true break end
    end
    equal(hasScrewSuccess, true, "dismantle bolt completion plays boltUnscrewSuccess sound")

    ADS_Audio, ADS_Main = prevAudio, prevMain
end

for idx = 4, 8 do
    g_time = 14000 + idx * 300
    local b = ADS_PlayerWorkshop.getMiniGameView().bolts[idx]
    widthsAfter[idx] = b.greenMax - b.greenMin
    ADS_PlayerWorkshop.setMiniGameAimedBolt(idx)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.updateClient(((b.greenMin + b.greenMax) * 0.5) * mgCfg.UNBOLT_FILL_MS / b.speedScale)
    ADS_PlayerWorkshop.onMiniGameInput(false)
end
check(widthsAfter[3] < w1 - 0.005 and widthsAfter[8] < widthsAfter[7] - 0.005, "green zone keeps shrinking on each bolt")
check(math.abs(widthsAfter[8] - w0 / 3) < 0.002, "final bolt green zone is 1/3 of initial width")
equal(procDis.remainingTime, 0, "removing all 8 bolts brings remainingTime to 0")
ADS_Maintenance.processWorkOrder(v, 16)
ADS_SparePartsBox.spawnBox = origSpawnBox
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "radiator dismantled once all bolts are removed")

-- Install mini-game: Part Seating (Stage 1) -> Cross-Pattern Star Tightening (Stage 2)
-- with clockwise bolt rotation and green zone that both shrinks to 1/3 and shifts higher toward the end.
local bMgPrem = makeBox("bMgPrem", "radiator", "PREMIUM", false, 1.0, 0.0, 6.0, 5)
g_currentMission.vehicleSystem.vehicles[#g_currentMission.vehicleSystem.vehicles + 1] = bMgPrem
local instMgOpt = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = "bMgPrem", partType = types.PREMIUM
})
local okInstMg, instOrderMg = v:submitWorkOrder(PLAYER, {instMgOpt.descriptor}, false, 0, 0, nil, {})
equal(okInstMg, true, "install order submitted")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 5000) -- passive time stays locked until bolts or Auto-install
local procInst = instOrderMg.procedures[1]
equal(procInst.remainingTime, procInst.duration, "install passive time stays locked during mini-game")

ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "install activates mini-game")
local instView = ADS_PlayerWorkshop.getMiniGameView()
equal(instView.mode, "install", "install mini-game mode")
equal(instView.phase, "seat", "install starts with Part Seating ring stage")
equal(instView.seatState, "ready", "seat stage starts ready on center marker")
equal(instView.nextBoltIndex, 1, "cross-pattern starts at bolt 1")

-- Stage 1: click center marker -> shrinking accelerating ring -> miss outside zone widens zone +20% -> retry and hit inside zone
equal(instView.seatRingDiam, 0.322, "install Stage 1 starts with +20% larger ring diameter")
local initialWidth = instView.seatOuterDiam - instView.seatInnerDiam
check(math.abs(initialWidth - 0.026) < 1e-6, "install Stage 1 initial target zone width is halved to 0.026")
equal(instView.seatMissCount, 0, "install Stage 1 starts with 0 misses")

local prevInstallAudio = ADS_Audio
local installSounds = {}
ADS_Audio = {
    play = function(_, id)
        installSounds[#installSounds + 1] = id
        return true
    end
}
local function hasPlayedInstallSound(targetId)
    for _, id in ipairs(installSounds) do
        if id == targetId then return true end
    end
    return false
end

ADS_PlayerWorkshop.setMiniGameSeatAimed(true)
ADS_PlayerWorkshop.onMiniGameInput(true)
ADS_PlayerWorkshop.onMiniGameInput(false)
instView = ADS_PlayerWorkshop.getMiniGameView()
equal(instView.seatState, "active", "clicking aimed center marker starts shrinking ring")
local d0 = instView.seatRingDiam
ADS_PlayerWorkshop.updateClient(500)
local dHalf = ADS_PlayerWorkshop.getMiniGameView().seatRingDiam
ADS_PlayerWorkshop.updateClient(500)
local dLater = ADS_PlayerWorkshop.getMiniGameView().seatRingDiam
local speed1, speed2 = d0 - dHalf, dHalf - dLater
check(speed2 > speed1 * 1.8, "seat ring accelerates strongly as it shrinks")

-- Click while still above outer zone -> miss resets back to ready and widens next zone by +20%
ADS_PlayerWorkshop.onMiniGameInput(true)
instView = ADS_PlayerWorkshop.getMiniGameView()
equal(instView.seatState, "ready", "stopping outside target zone resets seat stage to ready")
equal(instView.seatMissCount, 1, "miss increments seatMissCount")
equal(instView.seatZoneStep, 1, "miss increments seatZoneStep for HUD atlas")
local widenedWidth = instView.seatOuterDiam - instView.seatInnerDiam
check(math.abs(widenedWidth - initialWidth * 1.20) < 1e-6, "miss widens next target zone by +20%")
equal(instView.feedbackKey, "ads_minigame_feedback_seat_miss", "miss feedback shown")
equal(hasPlayedInstallSound("player.repairGame.partSeatFail"), true, "install seat miss plays partSeatFail sound")

-- Restart and step into the target zone [seatInnerDiam, seatOuterDiam], then click to seat
ADS_PlayerWorkshop.setMiniGameSeatAimed(true)
ADS_PlayerWorkshop.onMiniGameInput(true)
for _ = 1, 130 do
    ADS_PlayerWorkshop.updateClient(20)
    instView = ADS_PlayerWorkshop.getMiniGameView()
    if instView.seatInZone then break end
end
equal(instView.seatInZone, true, "shrinking ring enters target green annulus")
ADS_PlayerWorkshop.onMiniGameInput(true)
instView = ADS_PlayerWorkshop.getMiniGameView()
equal(instView.phase, "bolts", "stopping ring in target zone opens bolt cross-pattern stage")
equal(instView.feedbackKey, "ads_minigame_feedback_seated", "part seated feedback shown")
equal(hasPlayedInstallSound("player.repairGame.partSeatSuccess"), true, "install seat success plays partSeatSuccess sound")

-- Stage 2: enforce star/cross order (1, 5, 3, 7, 2, 6, 4, 8 for 8 bolts)
ADS_PlayerWorkshop.setMiniGameAimedBolt(2)
equal(instView.aimedIndex, nil, "cannot aim out-of-order bolt 2 when bolt 1 is active")

-- Over-torquing bolt 1 into the red zone applies 5s penalty and requires re-tightening bolt 1 afterwards
do
    g_time = 17000
    local b1Inst = ADS_PlayerWorkshop.getMiniGameView().bolts[1]
    ADS_PlayerWorkshop.setMiniGameAimedBolt(1)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.updateClient(((b1Inst.greenMax + 1.0) * 0.5) * mgCfg.UNBOLT_FILL_MS / b1Inst.speedScale)
    ADS_PlayerWorkshop.onMiniGameInput(false)

    local otView = ADS_PlayerWorkshop.getMiniGameView()
    equal(otView.penaltyMs, 5000, "install over-torque applies 5s penalty")
    equal(otView.bolts[1].failed, true, "install over-torque marks bolt 1 failed")
    equal(otView.bolts[1].status, "pending", "install over-torque keeps bolt 1 pending")
    equal(otView.nextBoltIndex, 1, "install over-torque keeps nextBoltIndex on bolt 1")
    equal(otView.doneCount, 0, "install over-torque does not advance doneCount")
    local exOk, exReason = ADS_PlayerWorkshop.onMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.EXTRACTED, nil)
    equal(exOk, false, "server refuses EXTRACTED auto-completion in install mode")
    equal(exReason, "noPendingExtract", "install over-torque sets miniGamePendingExtract to false")
    local perfOk, perfReason = ADS_PlayerWorkshop.onMiniGameStep(v, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, nil)
    equal(perfOk, false, "server refuses PERFECT hit during install 5s penalty")
    equal(perfReason, "penaltyActive", "install penaltyActive enforced")

    g_time = 22100
    ADS_PlayerWorkshop.updateClient(5050)
    local afterOtView = ADS_PlayerWorkshop.getMiniGameView()
    equal(afterOtView.penaltyMs, 0, "install over-torque penalty expires after 5s")
    equal(afterOtView.bolts[1].status, "pending", "install bolt 1 stays pending after 5s penalty (must tighten again)")
    equal(afterOtView.bolts[1].failed, false, "install bolt 1 clears failed mark after 5s")
    equal(afterOtView.bolts[1].angle, 0, "install bolt 1 angle resets to 0 for re-tightening")
    equal(afterOtView.nextBoltIndex, 1, "nextBoltIndex stays on bolt 1 for re-tightening")
    equal(afterOtView.doneCount, 0, "doneCount remains 0 after install 5s penalty")
    equal(procInst.remainingTime, procInst.duration, "install remainingTime stays unchanged until bolt 1 is actually tightened")
end

local expectedCrossOrder = {1, 5, 3, 7, 2, 6, 4, 8}
do
    local P = ADS_PlayerWorkshop
    procInst.miniGameLastHitAt = g_time
    local b = P.getMiniGameView().bolts[1]
    P.setMiniGameAimedBolt(1)
    P.onMiniGameInput(true)
    P.updateClient((b.greenMin + b.greenMax) * 0.5 * mgCfg.UNBOLT_FILL_MS / b.speedScale)
    P.onMiniGameInput(false)
    local view = P.getMiniGameView()
    equal(view.doneCount, 0, "host immediately rolls back refused tightening")
    equal(view.phase, "bolts", "part stays seated")
    equal(view.nextBoltIndex, 1, "restore cross pattern after refusal")
    equal(view.bolts[1].angle, 0, "restore rotation")
    equal(procInst.remainingTime, procInst.duration, "no credit for refused tightening")
end
local instCenters, instWidths = {}, {}
for stepIdx, boltIdx in ipairs(expectedCrossOrder) do
    g_time = 23000 + stepIdx * 300
    instView = ADS_PlayerWorkshop.getMiniGameView()
    equal(instView.nextBoltIndex, boltIdx, "cross order step " .. stepIdx .. " selects bolt " .. boltIdx)
    local b = instView.bolts[boltIdx]
    instCenters[stepIdx] = (b.greenMin + b.greenMax) * 0.5
    instWidths[stepIdx] = b.greenMax - b.greenMin
    ADS_PlayerWorkshop.setMiniGameAimedBolt(boltIdx)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.updateClient(((b.greenMin + b.greenMax) * 0.5) * mgCfg.UNBOLT_FILL_MS / b.speedScale)
    check((b.angle or 0) < 0, "install bolt rotates clockwise (negative HUD angle)")
    ADS_PlayerWorkshop.onMiniGameInput(false)
end
equal(hasPlayedInstallSound("player.repairGame.boltTightenSuccess"), true, "install bolt tightening plays boltTightenSuccess sound")
ADS_Audio = prevInstallAudio
check(instCenters[8] > instCenters[1] + 0.15, "install green zone shifts closer to the end across bolts")
check(instWidths[8] < instWidths[1] * 0.40, "install green zone shrinks to ~1/3 across bolts")
equal(procInst.remainingTime, 0, "completing all cross bolts finishes install time")
ADS_Maintenance.processWorkOrder(v, 16)
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "install finishes once all cross bolts are tightened")

-- Auto-install resets progress to 0% regardless of already-tightened bolts and finishes passively
ADS_SparePartsBox.spawnBox = function() return true end
v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {ignoreSchedule = true})
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 999999, {ignoreSchedule = true})
local bMgPrem2 = makeBox("bMgPrem2", "radiator", "PREMIUM", false, 1.0, 0.0, 6.0, 5)
g_currentMission.vehicleSystem.vehicles[#g_currentMission.vehicleSystem.vehicles + 1] = bMgPrem2
local instMgOpt2 = ADS_PlayerWorkshop.getHandWorkOption(v, "radiator", T.INSTALL_COMPONENT, {}, nil, {
    partBoxId = "bMgPrem2", partType = types.PREMIUM
})
local okInstAuto, instOrderAuto = v:submitWorkOrder(PLAYER, {instMgOpt2.descriptor}, false, 0, 0, nil, {})
equal(okInstAuto, true, "second install order submitted for Auto-install test")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 16)
ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "second install order activates mini-game")
ADS_PlayerWorkshop.setMiniGameSeatAimed(true)
ADS_PlayerWorkshop.onMiniGameInput(true)
for _ = 1, 130 do
    ADS_PlayerWorkshop.updateClient(20)
    if ADS_PlayerWorkshop.getMiniGameView().seatInZone then break end
end
ADS_PlayerWorkshop.onMiniGameInput(true)
local firstBolt = ADS_PlayerWorkshop.getMiniGameView().bolts[1]
g_time = 28000
ADS_PlayerWorkshop.setMiniGameAimedBolt(1)
ADS_PlayerWorkshop.onMiniGameInput(true)
ADS_PlayerWorkshop.updateClient(((firstBolt.greenMin + firstBolt.greenMax) * 0.5) * mgCfg.UNBOLT_FILL_MS / firstBolt.speedScale)
ADS_PlayerWorkshop.onMiniGameInput(false)
local autoInstProc = instOrderAuto.procedures[1]
check(autoInstProc.remainingTime < autoInstProc.duration, "tightening bolt 1 reduced remainingTime before Auto-install")
ADS_PlayerWorkshop.requestAutoDismantle(v, true)
equal(ADS_PlayerWorkshop.isMiniGameActive(), false, "Auto-install deactivates mini-game")
equal(autoInstProc.remainingTime, autoInstProc.duration, "Auto-install resets remainingTime to 100%")
equal(autoInstProc.miniGameHits, 0, "Auto-install resets miniGameHits to 0")
local fullInstRealMs = math.ceil(autoInstProc.duration * ADS_PlayerWorkshop.getSecondsPerNormHour() / 3600)
ADS_Maintenance.processWorkOrder(v, math.floor(fullInstRealMs * 0.85))
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "85% tick does not finish early after Auto-install reset")
ADS_Maintenance.processWorkOrder(v, math.ceil(fullInstRealMs * 0.20) + 100)
ADS_SparePartsBox.spawnBox = origSpawnBox
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "Auto-install finishes component install from 0%")

-- Auto-dismantle restarts dismantle from 0% (regardless of removed bolts) and finishes passively
ADS_SparePartsBox.spawnBox = function() return true end
local okAutoDis, autoDisOrder = v:submitWorkOrder(PLAYER, {{type = T.DISMANTLE_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
equal(okAutoDis, true, "second dismantle order submitted for auto-dismantle test")
ADS_PlayerWorkshop.requestSession(v, true)
ADS_Maintenance.processWorkOrder(v, 16)
ADS_PlayerWorkshop.updateClient(16)
equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "mini-game active before auto-dismantle")
for idx = 1, 2 do
    g_time = 12000 + idx * 300
    local b = ADS_PlayerWorkshop.getMiniGameView().bolts[idx]
    ADS_PlayerWorkshop.setMiniGameAimedBolt(idx)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.updateClient(((b.greenMin + b.greenMax) * 0.5) * mgCfg.UNBOLT_FILL_MS / b.speedScale)
    ADS_PlayerWorkshop.onMiniGameInput(false)
end
local autoProc = autoDisOrder.procedures[1]
check(autoProc.remainingTime < autoProc.duration, "2 manual bolts reduced remainingTime before auto-dismantle")
equal(autoProc.miniGameHits, 2, "2 bolts recorded before auto-dismantle")
do
    local P = ADS_PlayerWorkshop
    g_time = 14000
    P.setMiniGameAimedBolt(3)
    P.onMiniGameInput(true)
    P.updateClient(mgCfg.UNBOLT_FILL_MS + 100)
    P.requestSession(v, false, P.STOP_REASONS.MENU)
    g_time = 15500
    P.requestSession(v, true)
    g_time = 16000
    equal(P.getMiniGameView().penaltyMs, 3000, "time waiting for the order counts toward the penalty")
    g_time = 19000
    P.updateClient(3000)
    equal(autoProc.miniGameHits, 3, "pending extraction completes once after resuming")
    equal(P.getMiniGameView().doneCount, 3, "host and workshop agree after extraction")
end
ADS_PlayerWorkshop.requestAutoDismantle(v, true)
equal(ADS_PlayerWorkshop.isMiniGameActive(), false, "auto-dismantle hides bolt mini-game")
equal(autoProc.remainingTime, autoProc.duration, "auto-dismantle resets dismantle remainingTime to full 100%")
equal(autoProc.miniGameHits, 0, "auto-dismantle resets miniGameHits to 0")
local fullRealMs = math.ceil(autoProc.duration * ADS_PlayerWorkshop.getSecondsPerNormHour() / 3600)
ADS_Maintenance.processWorkOrder(v, math.floor(fullRealMs * 0.80))
equal(ADS_Components.isComponentInstalled(v, "radiator"), true, "80% tick does not finish early after auto-dismantle reset from 25% progress")
ADS_Maintenance.processWorkOrder(v, math.ceil(fullRealMs * 0.25) + 100)
ADS_SparePartsBox.spawnBox = origSpawnBox
equal(ADS_Components.isComponentInstalled(v, "radiator"), false, "auto-dismantle finishes dismantle passively from 0%")

-- Repair mini-game: Option 1 (Defect Finding + Tolerance Balancing)
do
    local prevMissingTools = ADS_Workshop.getMissingToolsReason
    ADS_Workshop.getMissingToolsReason = function() return nil end
    local prevGetLocation = ADS_PlayerWorkshop.getLocation
    ADS_PlayerWorkshop.getLocation = function() return ADS_PlayerWorkshop.LOCATIONS.OWN_WORKSHOP end
    ADS_SparePartsBox.spawnBox = origSpawnBox
    local vRep = makeVehicle()
    vRep.spec_AdvancedDamageSystem.components.radiator.condition = 0.45
    vRep.spec_AdvancedDamageSystem.components.radiator.resource = 0.70
    vRep.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE = {
        componentId = "radiator", breakdownProgress = 0.4, isVisible = true
    }
    local okRep, repOrder = vRep:submitWorkOrder(PLAYER, {{type = T.REPAIR_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
    equal(okRep, true, "repair mini-game order submitted: " .. tostring(repOrder))
    ADS_PlayerWorkshop.requestSession(vRep, true)
    ADS_Maintenance.processWorkOrder(vRep, 5000) -- passive time stays locked until faults repaired or Auto-repair
    local procRep = repOrder.procedures[1]
    equal(procRep.remainingTime, procRep.duration, "repair passive time stays locked during mini-game")

    ADS_PlayerWorkshop.updateClient(16)
    equal(ADS_PlayerWorkshop.isMiniGameActive(), true, "repair activates mini-game")
    local repView = ADS_PlayerWorkshop.getMiniGameView()
    equal(repView.mode, "repair", "repair mini-game mode")
    equal(repView.phase, "repair", "repair mini-game phase")
    equal(#repView.bolts, 6, "repair exposes 6 inspection nodes around marker")
    check(repView.totalCount >= 2 and repView.totalCount <= 4, "repair selects 2..4 faults")
    equal(repView.doneCount, 0, "repair starts with 0 fixed faults")

    local cleanIdx, faultIdxs = nil, {}
    for i, node in ipairs(repView.bolts) do
        if node.faulty then faultIdxs[#faultIdxs + 1] = i else cleanIdx = cleanIdx or i end
    end
    check(cleanIdx ~= nil and #faultIdxs == repView.totalCount, "clean and faulty nodes partitioned cleanly")

    -- Hovering alone must NOT scan; clicking initiates the scan
    ADS_PlayerWorkshop.setMiniGameAimedBolt(cleanIdx)
    ADS_PlayerWorkshop.updateClient(500)
    equal(repView.bolts[cleanIdx].inspected, false, "hover without click does not inspect node")

    -- Click to inspect clean node -> inspected, stays ok
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.onMiniGameInput(false)
    ADS_PlayerWorkshop.updateClient(400)
    equal(repView.bolts[cleanIdx].inspected, true, "click inspects clean node")
    equal(repView.bolts[cleanIdx].status, "ok", "clean node stays ok after inspection")

    -- Click to inspect first faulty node -> fault found feedback + verify shrunk green zone and doubled red zone
    local f1 = faultIdxs[1]
    ADS_PlayerWorkshop.setMiniGameAimedBolt(f1)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.onMiniGameInput(false)
    ADS_PlayerWorkshop.updateClient(400)
    repView = ADS_PlayerWorkshop.getMiniGameView()
    equal(repView.bolts[f1].inspected, true, "click inspects faulty node")
    equal(repView.feedbackKey, "ads_minigame_feedback_fault_found", "fault found feedback shown")
    check(math.abs((repView.repairZoneMax - repView.repairZoneMin) - 0.25) < 1e-6, "first repair starts with the full green zone")
    equal(repView.repairRedThreshold, 0.84, "repair red zone doubled to [0.84, 1.0]")

    -- Instant overload test: reaching gauge >= 0.84 immediately triggers 2.6s penalty and stop
    local prevRepAudio = ADS_Audio
    local repSounds = {}
    ADS_Audio = {
        play = function(_, id)
            repSounds[#repSounds + 1] = id
            return true
        end
    }
    g_time = 40000
    ADS_PlayerWorkshop.setMiniGameAimedBolt(f1)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    -- Step just past 0.84 (rise speed 0.88/s -> 0.84 / 0.88 = 0.955s; one 1000ms step reaches 0.88 >= 0.84 on that step)
    ADS_PlayerWorkshop.updateClient(1000)
    repView = ADS_PlayerWorkshop.getMiniGameView()
    equal(repView.penaltyMs, 2600, "touching red zone immediately triggers 2.6s penalty")
    equal(repView.holding, false, "touching red zone immediately stops holding")
    equal(repView.bolts[f1].holdProgress, 0, "overload resets holdProgress to 0")
    equal(repView.feedbackKey, "ads_minigame_feedback_repair_slip", "slip feedback shown")
    local repExOk, repExReason = ADS_PlayerWorkshop.onMiniGameStep(vRep, ADS_PlayerWorkshop.MINIGAME_QUALITY.EXTRACTED, nil)
    equal(repExOk, false, "server refuses EXTRACTED during repair slip")
    equal(repExReason, "noPendingExtract", "repair slip keeps miniGamePendingExtract false")
    local repPerfOk, repPerfReason = ADS_PlayerWorkshop.onMiniGameStep(vRep, ADS_PlayerWorkshop.MINIGAME_QUALITY.PERFECT, nil)
    equal(repPerfOk, false, "server refuses PERFECT during repair slip penalty")
    equal(repPerfReason, "penaltyActive", "repair slip penaltyActive enforced")

    g_time = 43000
    ADS_PlayerWorkshop.updateClient(2700)
    repView = ADS_PlayerWorkshop.getMiniGameView()
    equal(repView.penaltyMs, 0, "repair slip cooldown expires after 2.6s")
    equal(repView.bolts[f1].failed, false, "failed flag clears when cooldown expires")

    -- Tolerance balance all faults by clicking to inspect then pulsing LMB inside moving green band
    for stepNum, fIdx in ipairs(faultIdxs) do
        g_time = 44000 + stepNum * 5000
        if not repView.bolts[fIdx].inspected then
            ADS_PlayerWorkshop.setMiniGameAimedBolt(fIdx)
            ADS_PlayerWorkshop.onMiniGameInput(true)
            ADS_PlayerWorkshop.onMiniGameInput(false)
            ADS_PlayerWorkshop.updateClient(400)
        end
        if stepNum == 1 then
            procRep.miniGamePenaltyUntil = g_time + 900
            for _ = 1, 250 do
                repView = ADS_PlayerWorkshop.getMiniGameView()
                ADS_PlayerWorkshop.setMiniGameAimedBolt(fIdx)
                ADS_PlayerWorkshop.onMiniGameInput(repView.gauge < (repView.repairZoneMin + repView.repairZoneMax) * 0.5)
                ADS_PlayerWorkshop.updateClient(40)
                if ADS_PlayerWorkshop.getMiniGameView().penaltyMs > 0 then break end
            end
            repView = ADS_PlayerWorkshop.getMiniGameView()
            equal(repView.penaltyMs, 900, "host receives the remaining repair penalty")
            equal(repView.doneCount, 0, "rejected repair does not count")
            equal(repView.bolts[fIdx].status, "pending", "repair fault can be retried")
            equal(repView.bolts[fIdx].inspected, true, "inspection retained")
            equal(repView.bolts[fIdx].holdProgress, 0, "rejected repair clears hold progress")
            g_time = g_time + 900
            ADS_PlayerWorkshop.updateClient(900)
        end
        for _ = 1, 250 do
            repView = ADS_PlayerWorkshop.getMiniGameView()
            if repView.bolts[fIdx].status == "removed" then break end
            ADS_PlayerWorkshop.setMiniGameAimedBolt(fIdx)
            local wantHold = repView.gauge < (repView.repairZoneMin + repView.repairZoneMax) * 0.5
            ADS_PlayerWorkshop.onMiniGameInput(wantHold)
            ADS_PlayerWorkshop.updateClient(40)
        end
        repView = ADS_PlayerWorkshop.getMiniGameView()
        equal(repView.bolts[fIdx].status, "removed", "balancing inside green zone completes fault " .. stepNum)
        equal(repView.doneCount, stepNum, "doneCount advances on repaired fault " .. stepNum)
    end
    local playedTighten = false
    for _, id in ipairs(repSounds) do
        if id == "player.repairGame.boltTightenSuccess" then playedTighten = true break end
    end
    equal(playedTighten, true, "repaired fault plays boltTightenSuccess sound")
    ADS_Audio = prevRepAudio
    equal(procRep.remainingTime, 0, "repairing all faults reduces remainingTime to 0")
    ADS_Maintenance.processWorkOrder(vRep, 16)
    check(vRep.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE == nil, "repair completes once all faults fixed")

    -- Auto-repair fallback: fix 1 fault, trigger Auto-repair -> resets to 100% and finishes passively
    vRep.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE = {
        componentId = "radiator", breakdownProgress = 0.4, isVisible = true
    }
    local okRepAuto, repOrderAuto = vRep:submitWorkOrder(PLAYER, {{type = T.REPAIR_COMPONENT, targetId = "radiator"}}, false, 0, 0, nil, {})
    equal(okRepAuto, true, "second repair order submitted for Auto-repair test: " .. tostring(repOrderAuto))
    ADS_PlayerWorkshop.requestSession(vRep, true)
    ADS_Maintenance.processWorkOrder(vRep, 16)
    ADS_PlayerWorkshop.updateClient(16)
    local rv2 = ADS_PlayerWorkshop.getMiniGameView()
    local firstFault2 = nil
    for i, node in ipairs(rv2.bolts) do if node.faulty then firstFault2 = i break end end
    g_time = 70000
    ADS_PlayerWorkshop.setMiniGameAimedBolt(firstFault2)
    ADS_PlayerWorkshop.onMiniGameInput(true)
    ADS_PlayerWorkshop.onMiniGameInput(false)
    ADS_PlayerWorkshop.updateClient(400)
    for _ = 1, 250 do
        rv2 = ADS_PlayerWorkshop.getMiniGameView()
        if rv2.bolts[firstFault2].status == "removed" then break end
        local wantHold = rv2.gauge < (rv2.repairZoneMin + rv2.repairZoneMax) * 0.5
        ADS_PlayerWorkshop.onMiniGameInput(wantHold)
        ADS_PlayerWorkshop.updateClient(40)
    end
    local autoRepProc = repOrderAuto.procedures[1]
    check(autoRepProc.remainingTime < autoRepProc.duration, "fixing 1 fault reduced remainingTime before Auto-repair")
    ADS_PlayerWorkshop.requestAutoDismantle(vRep, true)
    equal(ADS_PlayerWorkshop.isMiniGameActive(), false, "Auto-repair hides mini-game")
    equal(autoRepProc.remainingTime, autoRepProc.duration, "Auto-repair resets remainingTime to 100%")
    equal(autoRepProc.miniGameHits, 0, "Auto-repair resets miniGameHits to 0")
    local fullRepRealMs = math.ceil(autoRepProc.duration * ADS_PlayerWorkshop.getSecondsPerNormHour() / 3600)
    ADS_Maintenance.processWorkOrder(vRep, math.floor(fullRepRealMs * 0.80))
    check(vRep.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE ~= nil, "80% tick does not finish early after Auto-repair reset")
    ADS_Maintenance.processWorkOrder(vRep, math.ceil(fullRepRealMs * 0.25) + 100)
    check(vRep.spec_AdvancedDamageSystem.activeBreakdowns.RADIATOR_FAILURE == nil, "Auto-repair finishes repair passively from 0%")
    ADS_PlayerWorkshop.getLocation = prevGetLocation
    ADS_Workshop.getMissingToolsReason = prevMissingTools
end

print("Test 5 passed: in-world bolt dismantle mini-game")

-- The skid's light crane handles loader cylinders, but cannot lift the cranktrain.
do
    dofile("scripts/core/workshop/ADS_WorkshopState.lua")
    dofile("scripts/core/workshop/ADS_OwnWorkshop.lua")
    dofile("scripts/items/ADS_FieldServiceSkid.lua")
    local tractor = makeVehicle({hydraulicsEnabled = true, hasWorkEquipment = true})
    local id = "workEquipmentHydraulicCylinders"
    local state = {craneReady = false}
    local skid = {
        ["spec_ADS_TEST.adsFieldServiceSkid"] = state,
        rootNode = {x = 0, y = 1, z = 9},
        getOwnerFarmId = function() return 1 end,
        getLastSpeed = function() return 0 end,
        spec_handToolHolders = {handToolHolders = {}}
    }
    g_currentMission.vehicleSystem.vehicles = {tractor, skid}
    ADS_MobileServiceWorkshop.onRegistered(skid)
    ADS_ServiceFluids.onRegistered(skid)
    local function option(kind)
        return ADS_PlayerWorkshop.getHandWorkOption(tractor, id, kind, {}, nil)
    end
    equal(option(T.DISMANTLE_COMPONENT).allowed, false, "folded crane cannot remove hydraulic cylinders")
    state.craneReady = true
    ADS_Workshop.invalidateFieldServiceSkidSites()
    local heavy = ADS_PlayerWorkshop.getHandWorkOption(tractor, "cylinderPistonCranktrain", T.DISMANTLE_COMPONENT, {}, nil)
    equal(heavy.allowed, false, "the impact wrench still needs an overhead crane for the cranktrain")
    equal(ADS_Maintenance.quoteProcedure(tractor, heavy.descriptor, PLAYER).reason, "workshopToolMissing",
        "the cranktrain is blocked specifically by the missing tool")
    equal(tractor:submitWorkOrder(PLAYER, {heavy.descriptor}, false, 0, 0, nil, {}), false,
        "server rejects a heavy crane job at a deployed station")
    local remove = option(T.DISMANTLE_COMPONENT)
    equal(remove.allowed, true, "deployed crane unlocks the wrench radial menu: " .. tostring(remove.reason))
    skid.rootNode.z = 21
    equal(option(T.DISMANTLE_COMPONENT).allowed, true, "18 m from the tractor body is in range")
    local accepted, cylinderOrder = tractor:submitWorkOrder(PLAYER, {remove.descriptor}, false, 0, 0, nil, {})
    equal(accepted, true, "server accepts the same dismantle request: " .. tostring(cylinderOrder))
    state.craneReady = false
    ADS_PlayerWorkshop.requestSession(tractor, true)
    equal(ADS_PlayerWorkshop.hasSession(tractor), false, "server rechecks the crane after the order is submitted")
    state.craneReady = true
    ADS_PlayerWorkshop.requestSession(tractor, true)
    equal(ADS_PlayerWorkshop.hasSession(tractor), true, "worker can begin the cylinder job")
    ADS_SparePartsBox.spawnBox = function() return true end
    ADS_Maintenance.processWorkOrder(tractor, cylinderOrder.totalDuration + 100, {ignoreSchedule = true})
    ADS_SparePartsBox.spawnBox = origSpawnBox
    equal(ADS_Components.isComponentInstalled(tractor, id), false, "hydraulic cylinders removed")
    local box = makeBox("cylinderBox", id, "OEM", true, 0.9, 0, 1, 0)
    g_currentMission.vehicleSystem.vehicles = {tractor, skid, box}
    local install = option(T.INSTALL_COMPONENT)
    equal(install.allowed, true, "same crane allows installing a compatible part")
    state.craneReady = false
    ADS_Workshop.invalidateFieldServiceSkidSites()
    equal(option(T.INSTALL_COMPONENT).allowed, false, "folding revokes installation access")
    equal(tractor:submitWorkOrder(PLAYER, {install.descriptor}, false, 0, 0, nil, {}), false,
        "server rejects a stale request after folding")
    state.craneReady = true
    ADS_Workshop.invalidateFieldServiceSkidSites()
    local installed, installOrder = tractor:submitWorkOrder(PLAYER, {install.descriptor}, false, 0, 0, nil, {})
    equal(installed, true, "server accepts installation after redeployment")
    ADS_PlayerWorkshop.requestSession(tractor, true)
    ADS_Maintenance.processWorkOrder(tractor, installOrder.totalDuration + 100, {ignoreSchedule = true})
    equal(ADS_Components.isComponentInstalled(tractor, id), true, "hydraulic cylinders reinstalled")
end
-- Two workers on the same farm. Orders and sessions travel independently
-- of vehicle snapshots, including while a worker has the map open.
do
    dofile("scripts/events/ADS_WorkOrderCancelEvent.lua")
    local P, tractor, client = ADS_PlayerWorkshop, makeVehicle(), makeVehicle()
    tractor.getIsSynchronized = function() return true end
    tractor.cancelWorkOrder = ADS_Maintenance.cancelWorkOrder
    tractor.spec_AdvancedDamageSystem.nextWorkOrderId = 70001
    client.isServer = false
    g_currentMission.userManager = {getUserIdByConnection = function(_, c) return c.id end}
    g_farmManager.getFarmByUserId = function() return g_farmManager:getFarmById(1) end
    local function peer(id)
        return {id = id, getIsServer = function() return id == 0 end,
            sendEvent = function(self, event) self[#self + 1] = event end}
    end
    local server, first, second = peer(0), peer(2), peer(3)
    local function deliver(event, from)
        local stream = {}
        event:writeStream(stream, nil)
        stream[1] = from == server and client or tractor
        event.emptyNew():readStream(stream, from)
        equal(#stream, 0, "whole packet consumed")
    end
    local radiator = P.getHandWorkOption(tractor, "radiator", T.DISMANTLE_COMPONENT)
    local starter = P.getHandWorkOption(tractor, "starterMotor", T.DISMANTLE_COMPONENT)
    g_server, g_client = nil, {getServerConnection = function() return server end}
    check(P.startHandWork(client, radiator))
    check(P.startHandWork(client, starter))
    equal(#server, 2, "no unconditional session request after submission")
    g_server = {}
    deliver(server[1], first)
    check(first[1].success and first[2].active and P.hasSession(tractor))
    local old = tractor:getWorkOrder()
    equal(first[2].orderId, old.id, "server starts the submitted order")
    deliver(ADS_PlayerWorkEvent.new(client, false, P.STOP_REASONS.PLAYER, nil, old.id), first)
    check(not P.hasSession(tractor))
    deliver(server[2], second)
    equal(second[1].errorCode, "vehicleAlreadyServiced", "concurrent starter order rejected")
    check(#second == 1 and not P.hasSession(tractor), "rejection cannot resume the radiator")

    local menu = true
    g_gui.getIsGuiVisible = function() return menu end
    g_localPlayer.getPosition = function() return 3, 0, 0 end
    P.requestSession(tractor, true)
    check(P.isLocalWorking(tractor))
    ADS_Maintenance.processWorkOrder(tractor, 16)
    check(old.hold == nil, "old snapshot would otherwise be playable")
    P.updateClient(16)
    check(not P.hasSession(tractor), "host paused on the map")
    client.spec_AdvancedDamageSystem.workOrder = ADS_Maintenance.deserializeWorkOrder(
        ADS_Maintenance.serializeWorkOrder(old))
    deliver(ADS_WorkOrderCancelEvent.new(client, old.id), second)
    check(second[2].success, "second worker cancels the paused order")
    deliver(server[2], second)
    local replacement = tractor:getWorkOrder()
    check(second[3].success and second[4].active and replacement.id ~= old.id)
    equal(replacement.procedures[1].targetId, "starterMotor", "replacement job")
    deliver(ADS_PlayerWorkEvent.new(client, false, P.STOP_REASONS.MENU, nil, replacement.id), second)
    menu = false
    P.updateClient(16)
    check(not P.hasSession(tractor) and not P.isLocalWorking(tractor), "closing the map cannot start the replacement")

    g_server = nil
    P.requestSession(client, true)
    g_server = {}
    deliver(server[3], first)
    check(not first[#first].active and not P.hasSession(tractor), "server also rejects a stale client snapshot")
    deliver(ADS_PlayerWorkEvent.new(client, true, "", nil, replacement.id), second)
    check(P.hasSession(tractor))
    deliver(second[#second], server)
    equal(P.localSession.orderId, replacement.id, "acknowledgement identifies the new order")
    deliver(first[2], server)
    equal(P.localSession.orderId, replacement.id, "a delayed acknowledgement cannot replace a newer session")
    equal(P.getMiniGameView(), nil, "old client snapshot cannot open the wrong mini-game")
    deliver(ADS_PlayerWorkEvent.new(client, false, P.STOP_REASONS.MENU, nil, old.id), second)
    deliver(second[#second], server)
    check(P.hasSession(tractor) and P.isLocalWorking(client), "late stop cannot clear the new session")

    -- The start and menu stop acknowledgements can both beat the order
    -- snapshot. Closing the map must still resume this exact order once.
    g_server, menu = nil, true
    P.updateClient(16)
    equal(server[4].orderId, replacement.id, "menu stop targets the acknowledged order")
    g_server = {}
    deliver(server[4], second)
    deliver(second[#second], server)
    check(not P.isLocalWorking(client) and not P.hasSession(tractor), "map paused the remote worker")
    g_server, menu = nil, false
    P.updateClient(16)
    equal(#server, 4, "no resume against an older snapshot")
    deliver(first[2], server)
    check(not P.isLocalWorking(client), "an old start cannot displace the paused order")
    client.spec_AdvancedDamageSystem.workOrder = ADS_Maintenance.deserializeWorkOrder(
        ADS_Maintenance.serializeWorkOrder(replacement))
    P.updateClient(250)
    P.updateClient(250)
    equal(#server, 5, "one resume after the matching snapshot arrives")
    check(server[5].active and server[5].orderId == replacement.id)
    g_server = {}
    deliver(server[5], second)
    deliver(second[#second], server)
    check(P.hasSession(tractor) and P.isLocalWorking(client))
    ADS_Maintenance.processWorkOrder(tractor, 16)
    client.spec_AdvancedDamageSystem.workOrder = ADS_Maintenance.deserializeWorkOrder(
        ADS_Maintenance.serializeWorkOrder(replacement))
    check(P.isMiniGameActive(), "mini-game can start once the matching snapshot arrives")
    deliver(ADS_WorkOrderCancelEvent.new(client, replacement.id), second)
    deliver(second[#second - 1], server)
    check(not P.hasSession(tractor) and not P.isLocalWorking(client), "cancellation ends the matching session")

    deliver(ADS_WorkOrderRequestEvent.new(client, PLAYER, {radiator.descriptor}, false, 0, 0, 100), first)
    equal(first[#first].errorCode, "priceChanged", "normal requests still check the quoted price")
    deliver(ADS_WorkOrderRequestEvent.new(client, PLAYER, {radiator.descriptor}, false, 0, 0, 0), first)
    check(first[#first].success and not P.hasSession(tractor), "a normal workshop order waits for the worker")

    -- A pending menu resume is discarded permanently on timeout, deletion,
    -- cancellation, a newer order, or a refusal of the stop request.
    local snapshot = client.spec_AdvancedDamageSystem.workOrder
    local function discardResume(observed, elapsed, deleted, reason)
        local before = #server
        client.spec_AdvancedDamageSystem.workOrder = nil
        g_server, menu = nil, true
        P.onSessionState(client, true, "", nil, snapshot.id)
        P.updateClient(16)
        P.onSessionState(client, false, reason or P.STOP_REASONS.MENU, nil, snapshot.id)
        client.spec_AdvancedDamageSystem.workOrder = observed
        client.isDeleted, menu = deleted, false
        P.updateClient(elapsed or 16)
        client.isDeleted = false
        client.spec_AdvancedDamageSystem.workOrder = snapshot
        P.updateClient(16)
        equal(#server, before + 1, "only the stop was sent, no delayed resume")
    end
    discardResume(nil, ADS_Config.MAINTENANCE.PLAYER_WORKSHOP.ORDER_SYNC_TIMEOUT_MS)
    discardResume(nil, 16, true)
    discardResume(replacement) -- server copy was cancelled after the client snapshot
    discardResume(tractor:getWorkOrder())
    discardResume(nil, 16, false, P.STOP_REASONS.ORDER)
end
print("ALL ADS_ManualDismantleInstallTest checks passed")

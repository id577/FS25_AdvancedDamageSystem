-- Tracked scope, delayed crawler loading, persistence, belt activity and failures.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_TrackTensionerTest.lua")
local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    checks = checks + 1
    assert(math.abs(actual - expected) < 0.00001, message)
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
table.unpack = table.unpack or unpack
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local C, P = ADS_Components, ADS_VehiclePerformance
local componentId, failureId = "trackTensioner", "TRACK_TENSIONER_MALFUNCTION"
local function wheel(node, speed)
    return {physics = {node = node, wheelShape = node, radius = 0.5,
        netInfo = {xDriveSpeed = speed or 0}, positionX = 1, positionZ = node, brakeFactor = 1}}
end
local function vehicle(tracked, motorized, vehicleType, options)
    options = options or {}
    local trackWheel, tire = wheel(1), wheel(2)
    local v = {
        type = {name = vehicleType or "tractor"},
        configFileName = options.configFileName,
        configurations = options.configurations,
        xmlFile = options.xmlFile,
        spec_motorized = motorized ~= false and {} or nil,
        spec_crawlers = {crawlers = tracked and {{wheels = {{wheel = trackWheel}}}} or {}},
        spec_wheels = {wheels = {trackWheel, tire}},
        spec_AdvancedDamageSystem = {reliability = 1, isUnderRoof = true,
            adsDirtyFlag_components = 4, adsDirtyFlag_breakdowns = 8},
        isServer = options.isServer ~= false, motorRunning = true, speed = 0, dirtyCount = 0,
        getIsMotorStarted = function(self) return self.motorRunning end,
        getLastSpeed = function(self) return self.speed end,
        getIsADSExcluded = function() return false end,
        getActiveBreakdowns = P.getActiveBreakdowns, hasBreakdown = P.hasBreakdown,
        addBreakdown = P.addBreakdown, removeBreakdown = P.removeBreakdown,
        reconcileEffectLifecycle = function() end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(v)
    P.initializeState(v)
    ADS_VehicleState.initializeState(v)
    C.initializeState(v)
    C.finalizeLoadedState(v)
    ADS_Factors.initializeState(v)
    return v
end
for _, vehicleType in ipairs({"tractor", "combineDrivable", "forestryExcavator", "teleHandler"}) do
    equal(C.hasComponent(vehicle(true, true, vehicleType), componentId), true, vehicleType .. " tracks install tensioners")
    equal(C.hasComponent(vehicle(false, true, vehicleType), componentId), false, vehicleType .. " tires exclude tensioners")
end
equal(C.hasComponent(vehicle(true, false), componentId), false, "unmotorized tracks excluded")
equal(ADS_Factors.DEFINITIONS_BY_ID.crawlerTurningLoad, nil, "no new turning factor")

-- A save can reach ADS before the selected crawler models finish loading.
do
    local originalStoreManager = g_storeManager
    g_storeManager = {getItemByXMLFilename = function() return {categoryName = "FORESTRYEXCAVATORS"} end}
    local crawlerKey = "vehicle.wheels.wheelConfigurations.wheelConfiguration(0).crawlers.crawler(0)"
    local vehicleXml = {
        hasProperty = function(_, key) return key == crawlerKey end,
        getValue = function(_, _, fallback) return fallback end
    }
    local options = {configFileName = "test/ec380DL.xml", xmlFile = vehicleXml, configurations = {wheel = 1}}
    local purchased = vehicle(true, true, "forestryExcavator", options)
    local state = purchased.spec_AdvancedDamageSystem.components[componentId]
    state.resource, state.stress, state.partType = 0.42, 0.23, "AFTERMARKET"
    state.lastStressTime, state.defect = 12.5, true
    local saved = {values = {}}
    function saved:setValue(key, value) self.values[key] = value end
    function saved:getValue(key, fallback)
        if self.values[key] ~= nil then return self.values[key] end
        return fallback
    end
    C.saveState(purchased, saved, "ads")

    for _, isServer in ipairs({true, false}) do
        options.isServer = isServer
        local loaded = vehicle(false, true, "forestryExcavator", options)
        local capabilities = AdvancedDamageSystem.getVehicleCapabilities(loaded)
        equal(next(loaded.spec_crawlers.crawlers), nil, "crawler models still pending")
        equal(capabilities.hasCrawlerTracks, true, "selected XML tracks resolved before models on server and client")
        equal(capabilities.trackBreakdowns, true, "track failures remain enabled")
        equal(capabilities.wheelBearingBreakdowns, false, "wheel failures stay disabled")
        equal(capabilities.brakeBreakdowns, false, "wheel brake failures stay disabled")
        equal(capabilities.steeringLinkageBreakdowns, false, "steering failures stay disabled")
        equal(capabilities.frontAxleSteeringLubricationEnabled, false, "front grease point stays disabled")
        ADS_Consumables.normalizeState(loaded)
        loaded.spec_AdvancedDamageSystem.consumables.chassisLubrication.level = 0
        equal(ADS_Consumables.isConsumableApplicable(loaded, "chassisLubrication"), false,
            "an empty grease state cannot add a front axle point on tracks")
        C.loadState(loaded, saved, "ads")
        C.finalizeLoadedState(loaded)
        equal(C.hasComponent(loaded, "steeringMechanism"), false, "save reload does not install steering")
        local restoredState = assert(loaded.spec_AdvancedDamageSystem.components[componentId], "saved tensioner retained")
        near(restoredState.resource, state.resource, "delayed loading preserves saved resource")
        near(restoredState.stress, state.stress, "delayed loading preserves saved stress")
        equal(restoredState.partType, state.partType, "delayed loading preserves part type")
        near(restoredState.lastStressTime, state.lastStressTime, "delayed loading preserves stress time")
        equal(restoredState.defect, state.defect, "delayed loading preserves defect")
        loaded.spec_crawlers.crawlers = {{wheels = {}}}
        equal(AdvancedDamageSystem.getHasCrawlerTracks(loaded), true, "finished models agree with earlier classification")
    end

    options.isServer = true
    options.configurations = {wheel = 2}
    local wheeled = vehicle(false, true, "forestryExcavator", options)
    equal(AdvancedDamageSystem.getHasCrawlerTracks(wheeled), false, "unselected track configuration ignored")
    equal(C.hasComponent(wheeled, componentId), false, "wheel configuration excludes tensioner")
    equal(C.hasComponent(wheeled, "steeringMechanism"), true, "wheel configuration retains steering")
    equal(AdvancedDamageSystem.getVehicleCapability(wheeled, "frontAxleSteeringLubricationEnabled"), true,
        "wheel configuration retains front grease point")
    ADS_Consumables.normalizeState(wheeled)
    equal(ADS_Consumables.isConsumableApplicable(wheeled, "chassisLubrication"), true,
        "the selected wheel configuration has a serviceable front axle")
    C.loadState(wheeled, saved, "ads")
    equal(C.hasComponent(wheeled, componentId), false, "saved tensioner cannot override selected wheels")
    options.configurations = nil
    equal(AdvancedDamageSystem.getHasCrawlerTracks(vehicle(false, true, "forestryExcavator", options)), true,
        "missing wheel selection uses first configuration like the game")
    equal(AdvancedDamageSystem.getHasCrawlerTracks(nil), false, "missing vehicle has no tracks")
    equal(AdvancedDamageSystem.getHasCrawlerTracks({xmlFile = {}}), false, "missing XML API remains supported")

    -- Modded tractors with custom vehicle types inherit lubrication & front axle rules.
    local originalTypeManager = g_vehicleTypeManager
    g_vehicleTypeManager = {
        types = {
            tractor = {name = "tractor", parent = "baseDrivable"},
            ["FS25_JD7430.tractor7430"] = {name = "FS25_JD7430.tractor7430", parent = "tractor"},
            ["FS25_Custom.customDrivable"] = {name = "FS25_Custom.customDrivable", parent = "baseDrivable"}
        },
        getTypeByName = function(self, name) return self.types[name] end
    }
    g_storeManager = {getItemByXMLFilename = function() return {categoryName = "tractorsM"} end}
    local function moddedTractor(typeName)
        local t = {
            isServer = true,
            configFileName = "mod_tractor.xml",
            type = g_vehicleTypeManager.types[typeName],
            spec_wheels = {wheels = {{}}},
            spec_crawlers = {crawlers = {}},
            spec_AdvancedDamageSystem = {components = {}, consumables = {}}
        }
        AdvancedDamageSystem.initializeVehicleCapabilities(t)
        return t
    end
    local inherited = moddedTractor("FS25_JD7430.tractor7430")
    equal(AdvancedDamageSystem.getVehicleCapability(inherited, "frontAxleSteeringLubricationEnabled"), true,
        "modded tractor inheriting from tractor gets chassis lubrication")
    equal(C.isApplicable(inherited, C.APPLICABILITY.FRONT_DRIVEN_AXLE), true,
        "modded tractor inheriting from tractor gets front driven axle")
    local categoryOnly = moddedTractor("FS25_Custom.customDrivable")
    equal(AdvancedDamageSystem.getVehicleCapability(categoryOnly, "frontAxleSteeringLubricationEnabled"), true,
        "modded wheeled tractor in tractorsM category gets chassis lubrication")
    equal(C.isApplicable(categoryOnly, C.APPLICABILITY.FRONT_DRIVEN_AXLE), true,
        "modded wheeled tractor in tractorsM category gets front driven axle")
    g_vehicleTypeManager = originalTypeManager
    g_storeManager = originalStoreManager
end

-- Use the real private sampler; the game calls it only in snapshot group two.
local function extract(path, functionName)
    local file = assert(io.open(path, "r"))
    local contents = file:read("*a"):gsub("\r\n", "\n")
    file:close()
    return assert(loadstring(assert(contents:match("local function " .. functionName .. "%b().-\nend"))
        .. "\nreturn " .. functionName))()
end
local sample = extract("scripts/core/ADS_VehicleState.lua", "updateCrawlerMotion")
local v = vehicle(true)
local spec = v.spec_AdvancedDamageSystem
sample(v)
equal(C.isComponentActive(v, componentId), false, "stationary machine inactive")
v.spec_wheels.wheels[2].physics.netInfo.xDriveSpeed = 10
v.speed = 10
sample(v)
equal(C.isComponentActive(v, componentId), false, "ordinary tire and vehicle speed alone do not activate belt wear")
v.speed = 0
for _, speed in ipairs({1, -1}) do
    v.spec_wheels.wheels[1].physics.netInfo.xDriveSpeed = speed
    sample(v)
    equal(C.isComponentActive(v, componentId), true, "either track direction activates stationary pivot wear")
end
v.spec_wheels.wheels[1].physics.netInfo.xDriveSpeed = 0.001
sample(v)
equal(C.isComponentActive(v, componentId), false, "resting wheel jitter ignored")
spec.implements = {{isCylinderedMoving = true}}
sample(v)
equal(C.isComponentActive(v, componentId), false, "stationary boom movement is not track activity")

local reference = {wheels = {}, speedReferenceNode = 42}
v.spec_crawlers.crawlers = {reference}
local z = 0
getWorldTranslation = function() return 0, 0, z end
worldDirectionToLocal = function(_, x, y, localZ) return x, y, localZ end
g_currentMission = {time = 0}
sample(v)
equal(C.isComponentActive(v, componentId), false, "first node sample establishes baseline")
for _, elapsed in ipairs({200, 237, 400}) do
    g_currentMission.time = g_currentMission.time + elapsed
    z = z + elapsed / 1000 * 0.02
    sample(v)
    equal(C.isComponentActive(v, componentId), true, "node fallback respects actual elapsed time")
end
g_currentMission.time = g_currentMission.time + 200
sample(v)
equal(C.isComponentActive(v, componentId), false, "node fallback stops promptly")
v.spec_crawlers.crawlers = {}
sample(v)
equal(next(spec.crawlerMotionPositions), nil, "configuration removal clears motion cache")
g_currentMission = nil

-- Exercise the actual timer owner with unrelated snapshot calculations stubbed.
local stateFile = assert(io.open("scripts/core/ADS_VehicleState.lua", "r"))
local stateSource = stateFile:read("*a"):gsub("\r\n", "\n")
stateFile:close()
local timerBody = assert(stateSource:match("function M.updateVehicleStateSnapshot%b().-\nend"))
local noOpHelpers = {"updateAvgAbsDiffAccWindow", "updateDynamicMotorLoad", "updateStarterState",
    "updateWheelSlip", "updateChassisVibState", "updateChassisSteeringState", "updateChassisBrakingState",
    "updateActiveDraftStats", "updateAverageTireGroundFrictionCoeff", "updateImplementChainState", "updateHarvestState", "updateFuelState",
    "updateCloggingSources"}
local timerCode = "local updateCrawlerMotion = ...; local M = {updateFuelReadings = function() end}\n"
for _, name in ipairs(noOpHelpers) do timerCode = timerCode .. "local function " .. name .. "() end\n" end
timerCode = timerCode .. timerBody .. "\nreturn M.updateVehicleStateSnapshot"
for _, frameDt in ipairs({10, 20, 50}) do
    local samples = 0
    local update = assert(loadstring(timerCode))(function(subject) samples = samples + 1 sample(subject) end)
    local subject = vehicle(true)
    subject.getMotor = function() return nil end
    subject.isUnderRoof = function() return true end
    local state = subject.spec_AdvancedDamageSystem
    state.updateVehicleStateTimerOne, state.updateVehicleStateTimerTwo, state.updateVehicleStateTimerThree = 0, 0, 0
    for _ = 1, 1000 / frameDt do update(subject, frameDt) end
    equal(samples, 5, "belt sampling remains five times per second at frame dt " .. frameDt)
    subject.isServer = false
    update(subject, 1000)
    equal(samples, 5, "clients skip derived belt sampling")
end

local xml = {values = {}}
function xml:setValue(key, value) self.values[key] = value end
function xml:getValue(key, fallback) if self.values[key] ~= nil then return self.values[key] end return fallback end
v = vehicle(true)
spec = v.spec_AdvancedDamageSystem
C.finalizeLoadedState(v)
spec.components[componentId].resource = 0.42
spec.components[componentId].stress = 0.23
spec.components[componentId].defect = true
C.saveState(v, xml, "ads")
local restored = vehicle(true)
C.loadState(restored, xml, "ads")
near(restored.spec_AdvancedDamageSystem.components[componentId].resource, 0.42, "saved resource")
near(restored.spec_AdvancedDamageSystem.components[componentId].stress, 0.23, "saved stress")
equal(restored.spec_AdvancedDamageSystem.components[componentId].defect, true, "saved defect")
xml.values["ads#componentStateVersion"] = 5
xml.values["ads#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
C.loadState(restored, xml, "ads")
near(restored.spec_AdvancedDamageSystem.components[componentId].resource, 0.8, "missing tensioner inherits saved condition")
near(restored.spec_AdvancedDamageSystem.components[componentId].stress, 0, "migration invents no stress")
local tires = vehicle(false)
C.loadState(tires, xml, "ads")
equal(C.hasComponent(tires, componentId), false, "saved parts do not bypass tracked scope")

local stream, cursor = {}, 1
local function write(_, value) stream[#stream + 1] = value return value end
local function read() local value = stream[cursor] cursor = cursor + 1 return value end
streamWriteUInt8, streamWriteString, streamWriteBool = write, write, write
streamReadUInt8, streamReadString, streamReadBool = read, read, read
bitAND = function(a, b) return a == b and b or 0 end
C.writeStream(v, 1)
C.readStream(restored, 1)
near(restored.spec_AdvancedDamageSystem.components[componentId].stress, 0.23, "initial component stream")
equal(cursor, #stream + 1, "initial component stream symmetry")
stream, cursor = {}, 1
spec.components[componentId].resource = 0.37
C.writeUpdateStream(v, 1, 4)
C.readUpdateStream(restored, 1)
near(restored.spec_AdvancedDamageSystem.components[componentId].resource, 0.37, "component update stream")
equal(cursor, #stream + 1, "component update stream symmetry")

local function effectValue(effectId)
    local effect = P.resolveEffect(v, effectId)
    return effect ~= nil and effect.value or 0
end
local function resource(amount)
    spec.components[componentId].resource = amount
    P.invalidateResolvedEffects(v)
end
resource(0.31)
near(effectValue("DRIVE_AXLE_DRAG_EFFECT"), 0, "wear drag absent above thirty percent resource")
resource(0)
near(effectValue("DRIVE_AXLE_DRAG_EFFECT"), 0.10, "fully worn track drag")
resource(1)
equal(v:addBreakdown(failureId), true, "tracked failure accepted")
equal(tires:addBreakdown(failureId), false, "wheel-only failure rejected")
local failure = spec.activeBreakdowns[failureId]
near(effectValue("DRIVE_AXLE_DRAG_EFFECT"), 0.15, "initial failure drag")
near(effectValue("WHEEL_SEIZURE_GRIND_NOISE_EFFECT"), 0, "no early grind")
failure.breakdownProgress = 0.25
P.invalidateResolvedEffects(v)
near(effectValue("WHEEL_SEIZURE_GRIND_NOISE_EFFECT"), 0.20, "grind starts at quarter progress")
failure.breakdownProgress = 0.99
P.invalidateResolvedEffects(v)
near(effectValue("WHEEL_SEIZURE_EFFECT"), 0, "no premature seizure")
failure.breakdownProgress = 1
P.invalidateResolvedEffects(v)
near(effectValue("DRIVE_AXLE_DRAG_EFFECT"), 0.65, "terminal drag")
near(effectValue("WHEEL_SEIZURE_GRIND_NOISE_EFFECT"), 1.20, "terminal grind")
near(effectValue("WHEEL_SEIZURE_EFFECT"), 1, "terminal seizure")
equal(P.resolveEffect(v, "WHEEL_SEIZURE_EFFECT").metadata.crawlerOnly, true, "seizure targets a track")
local definition = P.getConditionDefinition(failureId)
equal(definition.componentId, componentId, "existing failure belongs to tensioners")
equal(definition.registryId, P.getConditionDefinition("THERMOSTAT_FAILURE").registryId - 1, "legacy short ID preserved")
equal(#definition.indicators, 0, "no dashboard lamps")
equal(definition.inspection[1].additional, "ads_inspection_finding_track_tensioner", "visual inspection finding")
equal(P.isFailureRandomlyTriggerable(failureId), true, "normal stress triggering")

P.saveState(v, xml, "failure")
P.loadState(restored, xml, "failure")
near(restored.spec_AdvancedDamageSystem.activeBreakdowns[failureId].breakdownProgress, 1, "saved failure progress")
stream, cursor = {}, 1
P.writeStream(v, 1)
P.readStream(restored, 1)
equal(cursor, #stream + 1, "performance stream symmetry")
stream, cursor = {}, 1
P.writeUpdateStream(v, 1, 8)
P.readUpdateStream(restored, 1)
equal(cursor, #stream + 1, "performance update symmetry")
failure.componentId = nil
P.saveState(v, xml, "legacy")
P.loadState(restored, xml, "legacy")
equal(restored.spec_AdvancedDamageSystem.activeBreakdowns[failureId].componentId, componentId, "legacy failure gains ownership immediately")
restored.spec_AdvancedDamageSystem.components[componentId].resource = 0.5
equal(C.repairComponent(restored, componentId), true, "repair available above the minimum resource")
equal(restored:hasBreakdown(failureId), false, "repair removes legacy failure")
P.normalizeState(v)
resource(0)
equal(C.replaceComponent(v, componentId, "OEM", {defectMultiplier = 0}), true, "replacement available")
equal(v:hasBreakdown(failureId), false, "replacement removes terminal failure")
near(effectValue("DRIVE_AXLE_DRAG_EFFECT"), 0, "replacement clears drag")

-- On mixed running gear, the ordinary wheel deliberately wins the old position
-- preference; the scoped selector must choose the track and then use its cache.
local selectWheel = extract("scripts/core/ADS_VehiclePerformance.lua", "getWheelSeizureTargetWheel")
local selected = selectWheel(v, true)
equal(selected.wheel, v.spec_wheels.wheels[1], "track seizure excludes ordinary tire")
v.spec_crawlers = nil
equal(selectWheel(v, true).wheel, selected.wheel, "cached selection avoids crawler scans")
equal(selectWheel(v, false).wheel, v.spec_wheels.wheels[2], "ordinary seizure keeps existing selection")

-- Exercise wear mode rates and stress triggering through the real simulation.
local function step(active, running)
    local subject = vehicle(true)
    local state = subject.spec_AdvancedDamageSystem
    state.components = {[componentId] = {resource = 1, stress = 0, partType = "OEM"}}
    state.isCrawlerMoving = active
    state.isUnderRoof = false
    subject.motorRunning = running
    C.update(subject, 1000)
    return 1 - state.components[componentId].resource
end
local activeLoss = step(true, true)
near(step(false, true) / activeLoss, 0.05, "idle is an exclusive five percent rate")
near(step(false, false) / activeLoss, 0.03, "passive is an exclusive three percent rate")
local stressed = vehicle(true)
stressed.spec_AdvancedDamageSystem.components = {[componentId] = {resource = 0.01, stress = 1, partType = "OEM"}}
stressed.spec_AdvancedDamageSystem.isCrawlerMoving = true
C.update(stressed, 1000)
equal(stressed:hasBreakdown(failureId), true, "stress triggers reused failure")
equal(stressed.dirtyCount > 0, true, "state changes raise dirty flag")
print(string.format("ADS_TrackTensionerTest: PASS (%d checks)", checks))

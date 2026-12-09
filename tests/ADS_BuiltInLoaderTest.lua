-- Optional built-in tractor loader detection and hydraulic flow; no mod ZIP required.
-- Run: python tests/run_tests.py ADS_BuiltInLoaderTest.lua

local checks = 0
local function equal(actual, expected, message)
    checks = checks + 1
    assert(actual == expected, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
local function near(actual, expected, message)
    checks = checks + 1
    assert(math.abs(actual - expected) < 0.00001, message)
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
-- Load the real core coordinator with only engine registration mocked.
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")

local storeItems = {}
g_storeManager = {
    getItemByXMLFilename = function(_, filename) return storeItems[filename] end
}
local nextVehicle = 0
local function makeVehicle(vehicleType, category, motorized, movingTools)
    nextVehicle = nextVehicle + 1
    local filename = "testVehicle" .. nextVehicle
    storeItems[filename] = {categoryName = category}
    local vehicle = {
        type = {name = vehicleType},
        configFileName = filename,
        isServer = true,
        motorRunning = true,
        speed = 0,
        dirtyCount = 0,
        spec_motorized = motorized ~= false and {} or nil,
        spec_cylindered = {movingTools = movingTools ~= false and {{node = 1}} or {}},
        spec_AdvancedDamageSystem = {
            reliability = 1,
            isUnderRoof = true,
            implements = {{isHead = true, mass = 10, isCylinderedMoving = false}},
            debugData = {lubricationPoints = {loader = {}}},
            adsDirtyFlag_components = 4,
            adsDirtyFlag_breakdowns = 8
        },
        getIsMotorStarted = function(self) return self.motorRunning end,
        getLastSpeed = function(self) return self.speed end,
        getIsADSExcluded = function() return false end,
        getTotalMass = function() return 10 end,
        getActiveBreakdowns = ADS_VehiclePerformance.getActiveBreakdowns,
        hasBreakdown = ADS_VehiclePerformance.hasBreakdown,
        addBreakdown = ADS_VehiclePerformance.addBreakdown,
        reconcileEffectLifecycle = function() end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(vehicle)
    ADS_VehiclePerformance.initializeState(vehicle)
    ADS_Components.initializeState(vehicle)
    ADS_Factors.initializeState(vehicle)
    ADS_Consumables.normalizeState(vehicle)
    return vehicle
end

local cylinderId, pinsId = "workEquipmentHydraulicCylinders", "workEquipmentPinsBushings"
-- JD 4640-style optional built-in loaders retain moving tools in every trim.
-- Only the selected trim contributes its fifth attacher joint to the live table.
do
    local previousJoints = AttacherJoints
    AttacherJoints = {JOINTTYPE_IMPLEMENT = 1, JOINTTYPE_FRONTLOADER = 4, JOINTTYPE_ATTACHABLEFRONTLOADER = 5}
    local function configuredTractor(jointType, ownJoint, modernIcons)
        local v = makeVehicle("tractor", "tractorsM")
        local joint = {jointType = jointType, jointTransform = {}}
        local lift = {node = {}, axis = "AXIS_FRONTLOADER_ARM", rotSpeed = 0.01, rotationAxis = 1,
            attacherJoints = {joint}, curRot = {0, 0, 0}, move = 0}
        local tilt = {node = {}, axis = "AXIS_FRONTLOADER_TOOL", rotSpeed = 0.01,
            attacherJoints = {joint}, curRot = {0, 0, 0}, move = 0}
        local rear = {node = {}, axis = "AXIS_FRONTLOADER_ARM", rotSpeed = 0.01, rotationAxis = 1,
            axisActionIcon = "CRANE_ARM1_ROTATE_X", curRot = {0, 0, 0}, move = 0}
        if modernIcons then
            lift.axis, tilt.axis = "AXIS_CRANE_ARM", "AXIS_CRANE_TOOL"
            lift.axisActionIcon, tilt.axisActionIcon = "CRANE_ARM1_ROTATE_X", "CRANE_ARM2_ROTATE_TOOL"
        end
        local rearJoint = {jointType = 1, bottomArm = {rotationNode = rear.node}}
        v.spec_cylindered.movingTools = {lift, tilt, rear}
        v.spec_attacherJoints = {attacherJoints = {rearJoint, {}, {}, {}, ownJoint == false and {} or joint}}
        AdvancedDamageSystem.initializeVehicleCapabilities(v)
        return v, lift, tilt, rear
    end
    local function checkConfiguration(jointType, expected, label)
        local v, lift, tilt, rear = configuredTractor(jointType)
        local caps = v.spec_AdvancedDamageSystem.adsVehicleCapabilities
        equal(caps.hasWorkEquipment, expected, label .. " equipment")
        equal(ADS_Hydraulic.hasOwnBoom(v), expected, label .. " hydraulic consumer eligibility")
        local scopes = ADS_VehicleProfile.getHydraulicToolScopes(v)
        equal(scopes[lift], expected and "workEquipment" or nil, label .. " lift role")
        equal(scopes[tilt], expected and "workEquipment" or nil, label .. " tilt role")
        equal(scopes[rear], "hitch", label .. " rear hitch keeps its role")
        local found = {}
        for _, definition in ipairs(ADS_Components.getApplicableComponents(v)) do found[definition.id] = true end
        equal(found[cylinderId] == true, expected, label .. " cylinder installation")
        equal(found[pinsId] == true, expected, label .. " pivot installation")
        equal(caps.loaderEquipmentLubricationEnabled, expected, label .. " loader service point")
        return v, lift, tilt, rear
    end
    checkConfiguration(5, false, "no loader / external-loader bracket")
    checkConfiguration(1, false, "saddle tanks with hidden loader tools")
    local v, lift, tilt, rear = checkConfiguration(4, true, "158 built-in loader")
    local bracket = checkConfiguration(5, false, "760 separately attachable loader")
    local externalJoint = {jointType = 4}
    local externalLoader = {spec_attacherJoints = {attacherJoints = {externalJoint}},
        spec_cylindered = {movingTools = {{node = {}, axis = "AXIS_FRONTLOADER_ARM",
            rotSpeed = 0.01, attacherJoints = {externalJoint}}}}}
    bracket.spec_attacherJoints.attachedImplements = {{object = externalLoader}}
    AdvancedDamageSystem.initializeVehicleCapabilities(bracket)
    equal(ADS_Hydraulic.hasOwnBoom(bracket), false, "attached loader does not install the tractor's own boom")
    equal(ADS_VehicleProfile.detectHasWorkEquipment(externalLoader, {resolvedVehicleType = "attachableFrontloader"}),
        false, "unmotorized separate loader stays outside own-equipment support")
    equal(#ADS_VehicleProfile.getWorkEquipmentLiftTools(v), 1, "legacy lift axis gets the lift role")
    equal(#ADS_VehicleProfile.getWorkEquipmentContactTools(v), 1, "legacy tilt axis gets the tool-contact role")
    local modern = configuredTractor(4, true, true)
    equal(ADS_Hydraulic.hasOwnBoom(modern), true, "modern built-in loader icons also supported")
    local foreign = configuredTractor(4, false)
    equal(ADS_Hydraulic.hasOwnBoom(foreign), false, "a joint from another object is not an installed loader")
    local unrelated = {node = {}, rotSpeed = 0.01, axisActionIcon = "CRANE_ARM1_ROTATE_X"}
    table.insert(v.spec_cylindered.movingTools, unrelated)
    equal(ADS_VehicleProfile.getHydraulicToolScopes(v)[unrelated], nil, "unrelated tractor control is not a loader")
    -- Verify the newly recognized assembly reaches the real hydraulic consumer path.
    local motor = {maxRpm = 2200, peakMotorPower = 140 / 1.36,
        getLastModulatedMotorRpm = function() return 2200 end}
    v.getMotor = function() return motor end
    v.spec_AdvancedDamageSystem.components.mainHydraulicPump = {resource = 1, installed = true}
    v.spec_AdvancedDamageSystem.implementObjects = {v}
    ADS_Hydraulic.update(v, 200)
    lift.move, lift.curRot[1] = 0.5, 0.1
    ADS_Hydraulic.update(v, 200)
    local state = ADS_Hydraulic.getState(v)
    local activeConsumer
    for _, consumer in ipairs(state.consumers) do
        if consumer.functionId == "cylinders" then activeConsumer = consumer end
    end
    equal(activeConsumer ~= nil and activeConsumer.isActive, true, "built-in loader movement draws oil")
    near(activeConsumer.demand, state.pump.boomFlow * ADS_Config.HYDRAULICS.SIMULATION.TOOL_FLOW_SHARE * 0.5,
        "built-in loader keeps proportional joystick demand")
    lift.move = 0
    ADS_Hydraulic.update(v, 200)
    equal(ADS_Hydraulic.getState(v).consumers[1].isActive, false, "released built-in loader stops drawing oil")

    -- Sample real joint and Cylindered events before running the grease update.
    local updateImplementChainState
    for index = 1, 200 do
        local name, value = debug.getupvalue(ADS_VehicleState.updateVehicleStateSnapshot, index)
        if name == "updateImplementChainState" then
            updateImplementChainState = value
            break
        end
        if name == nil then break end
    end
    assert(updateImplementChainState ~= nil)
    local carrierSpec = v.spec_AdvancedDamageSystem
    local rearTool = {node = {}, transSpeed = 0.01, translationAxis = 1}
    local rearImplement = {
        isServer = true, rootVehicle = v,
        spec_cylindered = {movingTools = {rearTool}},
        getTotalMass = function() return 5 end
    }
    local bucket = {getTotalMass = function() return 2 end}
    v.spec_attacherJoints.attachedImplements = {
        {object = rearImplement, jointDescIndex = 1}, {object = bucket, jointDescIndex = 5}
    }
    v.getAttachedImplements = function(self) return self.spec_attacherJoints.attachedImplements end
    local rearJoint = v.spec_attacherJoints.attacherJoints[1]
    rearJoint.moveAlpha = 0
    local function stepGrease(seconds)
        g_time = g_time + seconds * 1000
        updateImplementChainState(v)
        ADS_Consumables.updateLoaderLubrication(v, seconds / (ADS_Config.getConsumablesWearIntervalHours() * 3600))
        return carrierSpec.debugData.lubricationPoints.loader
    end
    g_time = 1000
    local idleRate = stepGrease(0.5).levelToReducePerInterval
    rearJoint.moveAlpha, rearJoint.isMoving = 0.4, true
    ADS_VehicleState.onMovingToolChanged(v, rear, 1, 16)
    near(stepGrease(0.5).levelToReducePerInterval, idleRate, "raising the rear hitch leaves boom grease at idle rate")
    equal(carrierSpec.implements[1].isCylinderedMoving, true, "the native rear actuator stroke still registers")
    rearJoint.moveAlpha = 0
    near(stepGrease(0.5).levelToReducePerInterval, idleRate, "lowering the rear hitch leaves boom grease at idle rate")
    rearJoint.isMoving = false
    ADS_VehicleState.onMovingToolChanged(rearImplement, rearTool, 1, 16)
    near(stepGrease(0.5).levelToReducePerInterval, idleRate, "rear implement cylinder leaves boom grease at idle rate")
    equal(carrierSpec.implements[2].isCylinderedMoving, true, "the rear implement cylinder stroke still registers")
    equal(ADS_Consumables.isLoaderEquipmentActive(v), false, "rear hydraulics do not activate the loader")

    ADS_VehicleState.onMovingToolChanged(v, lift, 1, 16)
    local loaderDebug = stepGrease(0.5)
    equal(loaderDebug.mode:find("^work, load 20%%") ~= nil, true, "the loader uses the bucket mass only")
    equal(ADS_Consumables.isLoaderEquipmentActive(v), true, "own boom cylinder starts the loader work window")
    ADS_VehicleState.onMovingToolChanged(rearImplement, rearTool, 1, 16)
    stepGrease(0.5)
    near(carrierSpec.loaderSinceBoomMovedSeconds, 0.5, "rear motion does not refresh the loader work window")
    near(stepGrease(30).levelToReducePerInterval, idleRate, "the loader work window ends after 30 seconds")

    -- Reloading another trim must drop cached roles, even with the same joint count.
    v.spec_attacherJoints.attacherJoints[5] = {jointType = 5}
    AdvancedDamageSystem.initializeVehicleCapabilities(v)
    equal(ADS_Hydraulic.hasOwnBoom(v), false, "changing to an external bracket removes the own boom")
    equal(ADS_VehicleProfile.getHydraulicToolScopes(v)[lift], nil, "old loader role is not retained")
    AttacherJoints = previousJoints
end

print("ADS_BuiltInLoaderTest: " .. checks .. " checks passed")

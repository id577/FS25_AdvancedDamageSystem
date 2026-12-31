-- Real operating time survives large XML values and recovers legacy wraps
-- only when the unscaled native odometer corroborates the missing time.
-- Drivable counts and saves distance. ADS mirrors the server's reading for
-- every driver, including vehicles without active cruise control on join.
-- Mechanical drums use local travel since the last server sample for display only.
-- Dynamic load uses vanilla motorLoad, optional released-throttle damping
-- compensation for turned-on equipment, and the existing field fluctuations.
-- Load samples age by the time between observations, independently of FPS.
-- Compensation amounts are transient server diagnostics; the resulting load
-- keeps its existing save/network contract. Nominal PTO demand is shared
-- with wear factors and debug, excluding virtual scaling and drivetrain losses.
-- Native fuel consumption and its client replica are owned here; initial and
-- update streams share the fuel/load payload without legacy HUD caches.
-- Server tank temperature uses real time while running and game time while
-- parked, when the fill fraction determines its inertia. Actual diesel
-- additions mix at local air temperature. Only tank temperature is saved.
-- In ads_room heater tests only its temperature follows the probe clock.
-- The tank level and fuel usage snapshot are independent of that thermal state.
-- The server snapshot and local tutorials share native tank queries, including
-- RED_DIESEL. Presentation keeps unavailable tank data distinct from empty.
-- The engine consumer also selects the Red Diesel gauge tint.
-- Fuel readouts are transient client presentation, sampled in the 500 ms group:
-- a time-weighted nonzero-usage window and estimated litres per hectare from
-- that average, active working width and current speed. No saved/wire fields.
-- Turn-on tracking captures engine RPM before a command and groups nested
-- harvester/header activation into one transient, server-side engagement.
-- Only implements that actually engage in the command get the diagnostic.
-- PTO activity, engagement and nominal load require a connected mechanical
-- drive to this engine, or its own internal consumer. Hydraulic/electric tools
-- may use the native PowerConsumer API without engaging the tractor's PTO.
-- Shaft grease follows active, physically connected outputs only. The rear
-- hitch snapshot excludes front and downstream implement joints.
-- Native turn-on restrictions also gate PTO state: a source tank switched on
-- for a folded sprayer is cancelled by TurnOnVehicle, not a working engagement.
-- Spray-line pressure is a local estimate during native liquid application.
-- The same activity window gates the native solution flow in litres per minute.
-- The switch can remain on even when no solution reaches the boom.
-- It never changes field coverage, consumption or the machine's hydraulic circuit.
-- Work-equipment payload mass is derived live from boom attachments and held
-- objects/wood, excluding hitch branches. Contact targets follow the same chain;
-- both are derived data with no saved or networked fields.
-- The hitch carries only a share of an implement standing on its own wheels,
-- from the lever between its coupling, wheels in contact and centre of mass
-- (getHitchLoadShare). Rows keep the share for lift, holding and wear loads.
-- Folding moves the centre of mass, so declared shares exist per end position.
-- Trailer couplings exclude chassis/payload mass from hydraulic lift and motion
-- loads. Their own moving mechanisms still signal hydraulic activity.
-- Hydraulic motion combines commanded hitch height, named folding/plow/tool
-- animations and confirmed Cylindered actuator events. Every channel needs a
-- command signal, including a changed JMZ target when Manual Machine Hydraulics
-- Control is installed. Its hitch and a moving tool can draw oil together.
-- Observed motion alone is never pump work. Arbitrary
-- node transforms, sound/dirty flags, passive hold drift, ground following of
-- lowered implements and automatic header damping do not establish activity.
-- Events bridge short control strokes between the 500 ms attachment snapshots;
-- loading, reattachment and configuration changes establish fresh baselines.
-- A stroke confirmed continuously while driving beyond the configured guard is
-- treated as passive and logged once; each row records its command source.
-- These samples are transient, pruned with the chain, and never saved/networked.
-- Implement objects, parents and joints are cached beside the rows for the
-- hydraulic simulation, which runs in the 200 ms group (ADS_Hydraulic).
-- Its transient instrument readings share this module's initial/update stream;
-- temperature remains owned and synchronized by ADS_Thermal.
-- The attachment snapshot records motion of the machine's own boom separately
-- for grease and component wear.
-- Main-simulation inactivity is decided here from live signals and those caches;
-- the specialization saves its mode; timing stays transient and independent of snapshots.
-- Selecting a parked vehicle with Tab does not interrupt its idle period.
-- Its speed deadzone absorbs resting-physics spikes during enter/leave.
-- Belt motion is sampled in the 200 ms group from native wheel speed; reference
-- nodes cover crawlers without wheel data. These activity caches are transient.
-- Cached belt speed separates fine wear motion from the main wake-up deadzone.
-- Crawler slip compares belt speed with rigid-body velocity at each support wheel,
-- projected along its rolling direction. Yaw and lateral skid during turns are
-- not wheelspin. Missing velocity resets that wheel's server-only smoothing
-- history so the first valid sample after release starts from zero.
-- Harvest drive, crop input and unloading are separate server-side caches in
-- the 200 ms group. Native Combine input includes vine and pickup harvesters;
-- successful discharge events bridge frames without sampling tank deltas.
-- Throughput uses actual admitted crop over a short real-time window.
-- Harvested area uses native worked hectares; unloading rates use only measured
-- transfers. ADS work-speed limits and unloading effects supply readable stages.
-- Only vehicles with the native Combine specialization replicate rounded
-- readings. Neither the instrument nor its history is persisted.
-- During processing, nil crop load means the combine supplied no reading.
-- These caches and their event timestamps have no save or network payload.
-- Component wear follows mechanism engagement, independently of actual flow.
-- Vineyard tipping uses the selected crop-hopper animations, not gravity flow.
-- Operating-time streams preserve explicit zero resets from administrative
-- commands; legacy real-hours fallback uses the incoming displayed counter.
-- Clogging sources (dust, debris, mud) are a server-side 500 ms preview built
-- from the wheel surface, active work and weather; transient, not yet consumed.
ADS_VehicleState = ADS_VehicleState or {}

local M = ADS_VehicleState
M.className = "ADS_VehicleState"
local ptoEngagementHookInstalled = false
local hydraulicMotionHooksInstalled = {}

-- ==========================================================
--                    SIMULATION ACTIVITY
-- ==========================================================

-- Use live engine/input state for wake-up; the expensive implement/motion
-- caches keep their independent snapshot timers. Unknown vehicles stay fast.
-- Occupancy alone is not work: ignition, preheating, native engine state,
-- motion and working systems wake the simulation.
function M.getIsSimulationInactive(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle.getMotorState == nil or MotorState == nil
        or MotorState.OFF == nil or vehicle.getLastSpeed == nil then
        return false
    end
    local root = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle.rootVehicle or vehicle
    if root == nil then return false end
    local speedLimit = math.max(tonumber(ADS_Config.MAIN.INACTIVE_SPEED_THRESHOLD) or 0.5, 0)
    -- This check runs even for parked vehicles. Visit both live objects
    -- without allocating a temporary list on every scheduler pass.
    for index = 1, (root == vehicle and 1 or 2) do
        local object = index == 1 and vehicle or root
        if object.getMotorState == nil then return false end
        if object:getMotorState() ~= MotorState.OFF then return false end
        if object.getLastSpeed == nil then return false end
        local speed = tonumber(object:getLastSpeed())
        if speed == nil or speed ~= speed then return false end
        if math.abs(speed) > speedLimit then return false end
        if object.getIsMotorStarted ~= nil and object:getIsMotorStarted() then return false end
        if object.getIsAIActive ~= nil and object:getIsAIActive() then return false end
        if object.getIsOperating ~= nil and object:getIsOperating() then return false end
        if object.getIsTurnedOn ~= nil and object:getIsTurnedOn() then return false end
        local lights = object.spec_lights
        if lights ~= nil and (lights.beaconLightsActive or (lights.alwaysActiveBeaconLights ~= nil
            and ADS_Electrical.hasAutomaticBeacon(object)) or (lights.turnLightState ~= nil
            and lights.turnLightState ~= Lights.TURNLIGHT_OFF)) then return false end
        if object.spec_honk ~= nil and object.spec_honk.isPlaying then return false end
        if object.getLightsTypesMask ~= nil and (tonumber(object:getLightsTypesMask()) or 0) ~= 0 then
            return false
        end
    end
    local runtime = spec.factorRuntime
    if spec.startButtonDown then return false end
    if spec.startButtonHeld then return false end
    if spec.isCranking or spec.glowPlugActive then return false end
    -- Wear detects fine belt motion; wake-up uses the same physics deadzone
    -- as chassis speed. Missing speed data remains conservatively active.
    if spec.isCrawlerMoving and (spec.crawlerMotionSpeed == nil or spec.crawlerMotionSpeed * 3.6 > speedLimit) then
        return false
    end
    if spec.isPtoActive then return false end
    if spec.isImplementOperating then return false end
    if spec.harvestState ~= nil and (spec.harvestState.isUnloading or spec.harvestState.isUnloadingActive) then return false end
    if spec.externalPowerConnection ~= nil then return false end
    -- A parked yard listing suppresses accessory current until sale.
    if spec.externalLoadA ~= nil and (not AdvancedDamageSystem.getUEYItem
        or AdvancedDamageSystem.getUEYItem(vehicle) == nil) then return false end
    if vehicle.isUnderService ~= nil and vehicle:isUnderService() then return false end
    if runtime ~= nil and runtime.pendingEvents ~= nil and next(runtime.pendingEvents) ~= nil then return false end
    if runtime ~= nil and runtime.pendingEventImpacts ~= nil and next(runtime.pendingEventImpacts) ~= nil then return false end
    return true
end

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function getSyncOperatingTime(vehicle)
    if vehicle == nil then
        return 0
    end

    if vehicle.getOperatingTime ~= nil then
        return tonumber(vehicle:getOperatingTime()) or 0
    end

    return tonumber(vehicle.operatingTime) or 0
end

local function getSafeMissionTimeScale()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local timeScale = missionInfo ~= nil and missionInfo.timeScale or 1
    if timeScale <= 0 then
        timeScale = 1
    end
    return timeScale
end

-- FS25 reports application activity and requested litres, but no line pressure.
-- A healthy regulator holds pressure as sections close. Use the resolved source
-- (including AI) and the last application, since Precision Farming can suppress
-- vanilla spray effects even while its own nozzles are working.
-- Return the switch state separately so an empty line cannot hide an enabled pump.
function M.getSprayPressureBar(vehicle)
    local spray = vehicle.spec_sprayer
    if not spray or not vehicle.getIsTurnedOn or not vehicle:getIsTurnedOn() then
        return 0, false, 0
    end
    local params = spray.workAreaParameters
    local flowLitresPerMin = params and params.usagePerMin or 0
    if not params or (params.sprayFillLevel or 0) <= 0 or flowLitresPerMin <= 0
        or params.lastSprayTime == nil or params.lastSprayTime + ADS_Config.HUD.SPRAY_LINE_ACTIVE_MS <= g_time then
        return 0, true, 0
    end
    return ADS_Config.HUD.SPRAY_LINE_NOMINAL_BAR, true, flowLitresPerMin
end

-- ==========================================================
--                       PTO DRIVE STATE
-- ==========================================================

local function hasInternalPtoConsumer(vehicle)
    local consumer = vehicle.spec_powerConsumer
    if consumer == nil or AdvancedDamageSystem.sanitizeNumber(consumer.ptoRpm, 0, 0) <= 0 then return false end
    if math.max(AdvancedDamageSystem.sanitizeNumber(consumer.neededMaxPtoPower, 0, 0),
        AdvancedDamageSystem.sanitizeNumber(consumer.neededMinPtoPower, 0, 0)) > 0 then return true end
    if vehicle.getConsumedPtoTorque ~= nil then
        local ok, torque = pcall(vehicle.getConsumedPtoTorque, vehicle, nil, true)
        return ok and AdvancedDamageSystem.sanitizeNumber(torque, 0, 0) > 0
    end
    return false
end

local function hasConnectedPtoDrive(vehicle, rootVehicle, visited)
    if vehicle == rootVehicle then return true end
    if vehicle == nil or visited[vehicle] or vehicle.getInputPowerTakeOffs == nil then return false end
    visited[vehicle] = true
    for _, input in pairs(vehicle:getInputPowerTakeOffs() or {}) do
        if input.connectedOutput ~= nil
            and hasConnectedPtoDrive(input.connectedVehicle, rootVehicle, visited) then
            return true
        end
    end
    return false
end

-- Resolve this object's drive, never a different implement's connection or
-- the 500 ms snapshot: turn-on commands can arrive immediately after attaching.
local function getIsPtoDriven(vehicle, rootVehicle)
    if vehicle == nil then return false end
    local root = rootVehicle or (vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle())
        or vehicle.rootVehicle or vehicle
    if vehicle == root then return hasInternalPtoConsumer(vehicle) end
    return hasConnectedPtoDrive(vehicle, root, {})
end

local function willCancelTurnOn(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_turnOnVehicle or nil
    return spec ~= nil and spec.turnOffIfNotAllowed == true and spec.isAlwaysTurnedOn ~= true
        and vehicle.getCanBeTurnedOn ~= nil and not vehicle:getCanBeTurnedOn()
end

local function getCanMaintainPtoEngagement(vehicle)
    if willCancelTurnOn(vehicle) then return false end
    -- TurnOnVehicle:onUpdateTick also stops the direct attacher when its
    -- attached tool cannot run. Sprayer's AI source activation ignores that
    -- restriction and can otherwise produce an ON/OFF loop every game tick.
    for _, implement in pairs(vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements() or {}) do
        if willCancelTurnOn(implement.object) then return false end
    end
    return true
end

local function getIsPtoConsumerActive(vehicle, rootVehicle)
    if not getIsPtoDriven(vehicle, rootVehicle) or not getCanMaintainPtoEngagement(vehicle) then return false end
    if vehicle.getIsPowerTakeOffActive ~= nil and vehicle:getIsPowerTakeOffActive() then return true end
    if vehicle.getDoConsumePtoPower ~= nil and vehicle:getDoConsumePtoPower() then return true end
    if vehicle.getPtoRpm ~= nil and (tonumber(vehicle:getPtoRpm()) or 0) > 10 then return true end
    if vehicle.spec_turnOnVehicle ~= nil and vehicle.spec_turnOnVehicle.isTurnedOn == true then return true end
    if vehicle.getConsumedPtoTorque ~= nil then
        local ok, torque = pcall(vehicle.getConsumedPtoTorque, vehicle, nil, true)
        return ok and AdvancedDamageSystem.sanitizeNumber(torque, 0, 0) > 0.001
    end
    return false
end

-- Failure effects run in their existing timer and need the current chain.
function M.getIsPtoActive(vehicle)
    if vehicle == nil or vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then return false end
    local visited = {}
    local function walk(object)
        if object == nil or visited[object] then return false end
        visited[object] = true
        if getIsPtoConsumerActive(object, vehicle) then return true end
        for _, implement in pairs(object.getAttachedImplements ~= nil and object:getAttachedImplements() or {}) do
            if walk(implement.object) then return true end
        end
        return false
    end
    return walk(vehicle)
end

function M.disengagePtoConsumers(vehicle)
    local turnedOff, visited = false, {}
    local function walk(object)
        if object == nil or visited[object] then return end
        visited[object] = true
        if getIsPtoDriven(object, vehicle) and object.getIsTurnedOn ~= nil
            and object:getIsTurnedOn() and object.setIsTurnedOn ~= nil then
            object:setIsTurnedOn(false)
            turnedOff = true
        end
        for _, implement in pairs(object.getAttachedImplements ~= nil and object:getAttachedImplements() or {}) do
            walk(implement.object)
        end
    end
    walk(vehicle)
    return turnedOff
end

-- Mounted implements on this vehicle's own three-point hitch (implement chain
-- snapshot): whether any of them is lowered, raised without support wheels,
-- or being raised or lowered.
function M.getThreePointImplementState(vehicleOrSpec)
    local isVehicle = vehicleOrSpec ~= nil and vehicleOrSpec.spec_AdvancedDamageSystem ~= nil
    local vehicle = isVehicle and vehicleOrSpec or nil
    local spec = isVehicle and vehicleOrSpec.spec_AdvancedDamageSystem or vehicleOrSpec
    if spec == nil then
        return false, false, false
    end
    local implementJointType = (AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT) or 1
    local implementParents = spec.implementParents
    local hasLowered, hasRaised, isHitchMoving = false, false, false
    for index, implement in ipairs(spec.implements or {}) do
        local parent = implementParents ~= nil and implementParents[index] or nil
        local isOwnHitch = vehicle == nil or implementParents == nil or parent == vehicle
        if isOwnHitch and implement.isHead ~= true and implement.jointTypeId == implementJointType
            and implement.isFrontHitch ~= true then
            if implement.isMoving == true then
                isHitchMoving = true
            end
            if implement.isLowered == true then
                hasLowered = true
            elseif (implement.supportWheelCount or 0) == 0 then
                hasRaised = true
            end
        end
    end
    return hasLowered, hasRaised, isHitchMoving
end

-- Holding a raised load still works the lift cylinders, but a stationary
-- pin has no sliding motion. Use the same rule for grease loss and wear.
function M.getRearHitchWorkMode(vehicle)
    local lowered, raised, moving = M.getThreePointImplementState(vehicle)
    if moving then return "lifting" end
    if (lowered or raised) and vehicle.getLastSpeed
        and math.abs(vehicle:getLastSpeed() or 0) > ADS_Config.CONSUMABLES.HITCH_LUBRICATION.MOVING_SPEED then
        return lowered and "lowered" or "raised"
    end
    return "idle"
end

-- ==========================================================
--                      PTO POWER DEMAND
-- ==========================================================

local function getNominalPtoDemandPower(vehicle)
    local internalPower = 0
    local function sumConsumers(object)
        local totalTorque, totalPower = 0, 0
        if object.getConsumedPtoTorque ~= nil then
            local torque = AdvancedDamageSystem.sanitizeNumber(object:getConsumedPtoTorque(nil, true), 0, 0)
            -- Keep all native demand in the modifier's denominator: power
            -- from a hydraulic fan must not amplify a neighboring PTO load.
            totalTorque = torque
            if torque > 0 and getIsPtoDriven(object, vehicle) and getCanMaintainPtoEngagement(object) then
                local consumer = object.spec_powerConsumer
                local rpm = consumer ~= nil and consumer.ptoRpm
                    or (object.getPtoRpm ~= nil and object:getPtoRpm())
                rpm = AdvancedDamageSystem.sanitizeNumber(rpm, 0, 0)
                if rpm <= 0.001 then
                    return nil, nil
                end
                -- Each consumer defines torque at its own nominal shaft rpm.
                totalPower = torque * rpm * math.pi / 30
                if object == vehicle then internalPower = totalPower end
            end
        end
        if object.getAttachedImplements ~= nil then
            for _, implement in pairs(object:getAttachedImplements()) do
                local torque, power = sumConsumers(implement.object)
                if power == nil then
                    return nil, nil
                end
                totalTorque, totalPower = totalTorque + torque, totalPower + power
            end
        end
        return totalTorque, totalPower
    end

    local consumerTorque, consumerPower = sumConsumers(vehicle)
    if consumerPower == nil then
        return nil
    end
    local totalTorque = AdvancedDamageSystem.sanitizeNumber(
        PowerConsumer.getTotalConsumedPtoTorque(vehicle, nil, nil, true), 0, 0
    )
    if consumerTorque <= 0 then
        return totalTorque == 0 and 0 or nil
    end
    -- Preserve the aggregate torque modifier applied by ADS to PTO demand.
    -- Virtual amplification is the API's second return value and is excluded.
    return consumerPower * totalTorque / consumerTorque, (consumerPower - internalPower) * totalTorque / consumerTorque
end

-- Live derived data shared by wear factors and debug; no saved or networked state.
function M.getPtoLoadData(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local ratedPower = AdvancedDamageSystem.sanitizeNumber(motor ~= nil and motor.peakMotorPower, 0, 0)
    local demandPower, externalPower
    local isEngineActive = vehicle ~= nil and vehicle.getIsMotorStarted ~= nil
        and vehicle:getIsMotorStarted() == true
    if vehicle ~= nil and vehicle.getMotorState ~= nil and MotorState ~= nil then
        local motorState = vehicle:getMotorState()
        isEngineActive = motorState == MotorState.ON or motorState == MotorState.STARTING
    end
    if not isEngineActive then
        demandPower = 0
    elseif PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
        local ok, requestedPower, shaftPower = pcall(getNominalPtoDemandPower, vehicle)
        if ok then
            demandPower, externalPower = requestedPower, shaftPower
        end
    end
    return {
        demandPower = demandPower,
        shaftLoad = externalPower and ratedPower > 0.001 and externalPower / ratedPower or 0,
        ratedPower = ratedPower,
        load = demandPower ~= nil and ratedPower > 0.001 and demandPower / ratedPower or 0
    }
end

-- ==========================================================
--                    PTO ENGAGEMENT TRACKING
-- ==========================================================

local function getPreEngagementRpmRatio(vehicle)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil then
        return 0
    end
    local rpm = motor.getLastRealMotorRpm ~= nil and motor:getLastRealMotorRpm() or nil
    if rpm == nil and motor.getMotorRotSpeed ~= nil then
        rpm = AdvancedDamageSystem.sanitizeNumber(motor:getMotorRotSpeed(), 0, 0) * 30 / math.pi
    end
    if rpm == nil and motor.getLastModulatedMotorRpm ~= nil then
        rpm = motor:getLastModulatedMotorRpm()
    end
    local maxRpm = AdvancedDamageSystem.sanitizeNumber(motor.maxRpm, 0, 0)
    return maxRpm > 0 and AdvancedDamageSystem.sanitizeNumber(rpm, 0, 0) / maxRpm or 0
end

function M.setIsTurnedOn(self, superFunc, isTurnedOn, noEventSend)
    local root = self.getRootVehicle ~= nil and self:getRootVehicle() or self.rootVehicle or self
    local spec = root ~= nil and root.spec_AdvancedDamageSystem or nil
    local runtime = spec ~= nil and spec.factorRuntime or nil
    if isTurnedOn == true and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(root)
    end
    if isTurnedOn ~= true or self.spec_turnOnVehicle == nil
        or self.spec_turnOnVehicle.isTurnedOn == true or root == nil or root.isServer ~= true
        or runtime == nil or runtime.ptoEngagementTrackingReady ~= true
        or ADS_Config.FACTORS.PTO_ENGAGEMENT_SHOCK.ENABLED ~= true
        or root.getIsMotorStarted == nil or not root:getIsMotorStarted()
        or (root.getIsADSExcluded ~= nil and root:getIsADSExcluded()) then
        return superFunc(self, isTurnedOn, noEventSend)
    end

    local command = spec.ptoEngagementCommand
    local ownsCommand = command == nil
    if ownsCommand then
        command = {rpmRatio = getPreEngagementRpmRatio(root), hasConsumer = false}
        spec.ptoEngagementCommand = command
    end
    local ok, result = pcall(superFunc, self, isTurnedOn, noEventSend)
    if not ok then
        if ownsCommand then spec.ptoEngagementCommand = nil end
        error(result)
    end
    if self.spec_turnOnVehicle.isTurnedOn == true and getIsPtoConsumerActive(self, root) then
        -- An unloaded, mechanically connected rotor still engages its drive.
        command.hasConsumer = true
        if self ~= root and self.spec_AdvancedDamageSystemImplement ~= nil then
            command.implements = command.implements or {}
            command.implements[self] = true
        end
    end
    if ownsCommand then
        spec.ptoEngagementCommand = nil
        if command.hasConsumer then
            ADS_Factors.recordPtoEngagement(root, command.rpmRatio, command.implements)
        end
    end
    return result
end

function M.installPtoEngagementTracking()
    if ptoEngagementHookInstalled or TurnOnVehicle == nil or Utils == nil
        or TurnOnVehicle.registerOverwrittenFunctions == nil then
        return
    end
    -- Register for every TurnOnVehicle type: even an implement without ADS
    -- can engage its motorized root's PTO.
    TurnOnVehicle.registerOverwrittenFunctions = Utils.appendedFunction(
        TurnOnVehicle.registerOverwrittenFunctions,
        function(vehicleType)
            SpecializationUtil.registerOverwrittenFunction(vehicleType, "setIsTurnedOn", M.setIsTurnedOn)
        end
    )
    ptoEngagementHookInstalled = true
end

-- ==========================================================
--                        STATE FACTORIES
-- ==========================================================

local function createChassisVibrationState()
    return {
        prevSuspension = {},
        smoothed = 0,
        raw = 0,
        signal = 0,
        wheelCount = 0,
        speedFactor = 0,
        avgDensityType = 0,
        fieldMultiplier = 1
    }
end

local function createChassisSteeringState()
    return {
        prevPosition = nil,
        position = 0,
        deltaRate = 0,
        rateFactor = 0,
        groundContact = 0,
        isLowSpeedActive = false,
        isMoving = false
    }
end

local function createChassisBrakeState()
    return {
        pedal = 0,
        massRatio = 0,
        trailerMass = 0,
        totalMass = 0,
        hpMassRatio = 1000,
        hpTrailerMassRatio = 1000,
        hpGrossMassRatio = 1000,
        isBraking = false,
        isBrakingByAxis = false
    }
end

local function createFuelState()
    return {
        level = 0,
        needsLevelSample = true,
        currentUsageRatio = 0,
        smoothedUsageRatio = 0
    }
end

local function createFuelReadings()
    return {current = nil, average = nil, perHectare = nil,
        samples = {}, sampleHead = 1, sampleTail = 0,
        duration = 0, usageIntegral = 0, speedIntegral = 0, hasSample = false}
end

local function resetMovingStateRecursive(vehicle, visited)
    if vehicle == nil or visited[vehicle] then
        return
    end

    visited[vehicle] = true

    local attacherJoints = vehicle.spec_attacherJoints
    if attacherJoints == nil then
        return
    end

    if attacherJoints.attacherJoints ~= nil then
        for _, jointDesc in pairs(attacherJoints.attacherJoints) do
            if jointDesc ~= nil then
                jointDesc.isMoving = false
            end
        end
    end

    if attacherJoints.attachedImplements ~= nil then
        for _, implementData in pairs(attacherJoints.attachedImplements) do
            if implementData ~= nil and implementData.object ~= nil then
                resetMovingStateRecursive(implementData.object, visited)
            end
        end
    end
end

-- ==========================================================
--                        STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec.isUnderRoof = true
    spec.realOperatingTime = math.max(tonumber(spec.realOperatingTime) or 0, getSyncOperatingTime(vehicle))
    spec._allowAdsOperatingTimeWrite = false
    spec.roofRaycastHit = false
    spec.roofRaycastResult = nil
    spec.roofLastRaycastTime = nil
    spec.roofWasStationary = false

    spec.dynamicMotorLoad = 0
    spec.dynamicMotorLoadFieldAddition = 0
    spec.dynamicMotorLoadDampingCompensation = 0
    spec.avgDynamicMotorLoad = 0
    spec.avgSpeed = 0
    spec.avgAbsDiffAcc = 0
    spec._fuelUsageRaw = 0
    spec.activeDraftMaxForce = 0
    spec.activeDraftEffectiveForceCap = 0
    spec.isCranking = false
    spec.wheelSlipIntensity = 0
    spec.crawlerSlipStates = {}
    spec.isCrawlerMoving = false
    spec.crawlerMotionSpeed = 0
    spec.crawlerMotionPositions = {}
    spec.avgTireGroundFrictionCoeff = 0

    spec.implements = {}
    spec.isImplementLifted = false
    spec.isImplementLowered = false
    spec.isImplementOperating = false
    spec.liftedMass = 0
    spec.operatingMass = 0
    spec.isPtoActive = false
    spec.ptoEngagementCommand = nil
    spec.maxConnectedPtoAngleDeg = 0
    spec.hasConnectedPto = false
    spec.isPtoShaftActive = false
    spec.ptoShaftAngleDeg = 0
    spec.hydraulicsMoveAlphaCache = {}
    spec.hydraulicToolMotionCache = {}
    spec.hydraulicJointCommandCache = {}
    spec.hydraulicStrokeStates = {}
    spec.hydraulicReadings = nil

    spec.chassisVibState = createChassisVibrationState()
    spec.chassisSteerState = createChassisSteeringState()
    spec.chassisBrakeState = createChassisBrakeState()
    spec.fuelState = createFuelState()
    spec.fuelReadings = createFuelReadings()
    spec.isHarvesting = false
    spec.harvestState = {isDriveActive = false, isProcessing = false, isUnloading = false,
        isUnloadingActive = false, isModuleFormingActive = false, throughputTph = 0, harvestEfficiency = 0, lossStage = 0,
        areaHaH = 0, workSpeedStage = 0, unloadingStage = 0, unloadingCycle = false}
    spec.cloggingSources = nil

    spec._avgDynamicMotorLoadSamples = nil
    spec._avgSpeedSamples = nil
    spec._avgAbsDiffAccSamples = nil

    spec.updateVehicleStateTimerOne = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE
    spec.motorLoadRemainder = nil
    spec.updateVehicleStateTimerTwo = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO
    spec.updateVehicleStateTimerThree = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE
end

function M.finalizeLoadedState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec.hydraulicsMoveAlphaCache = {}
    spec.hydraulicToolMotionCache = {}
    spec.hydraulicJointCommandCache = {}
    spec.hydraulicStrokeStates = {}
    spec.isCrawlerMoving = false
    spec.crawlerMotionSpeed = 0
    spec.crawlerMotionPositions = {}
    spec.crawlerSlipStates = {}
    spec._lastSyncOdometerMeters = M.getOdometerMeters(vehicle)
    local currentOperatingTime = getSyncOperatingTime(vehicle)
    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end
    resetMovingStateRecursive(vehicle, {})
end

-- ==========================================================
--                     OPERATING TIME
-- ==========================================================

function M.setTrackedOperatingTime(vehicle, operatingTime, isLoading)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle.setOperatingTime == nil then
        return false
    end

    local sanitizedTime = AdvancedDamageSystem.sanitizeNumber(operatingTime, getSyncOperatingTime(vehicle), 0)
    local previousWritePermission = spec._allowAdsOperatingTimeWrite
    spec._allowAdsOperatingTimeWrite = true
    vehicle:setOperatingTime(sanitizedTime, isLoading == true)
    spec._allowAdsOperatingTimeWrite = previousWritePermission
    spec.realOperatingTime = sanitizedTime
    return true
end

function M.updateOperatingTime(vehicle, dt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local currentOperatingTime = getSyncOperatingTime(vehicle)
    if (spec.realOperatingTime == nil or spec.realOperatingTime <= 0) and currentOperatingTime > 0 then
        spec.realOperatingTime = currentOperatingTime
    end

    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    if motorState ~= MotorState.ON then
        return
    end

    local updateDt = dt or 0
    local operatingDt = updateDt
    if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        operatingDt = updateDt * getSafeMissionTimeScale()
    end

    spec.realOperatingTime = (spec.realOperatingTime or 0) + updateDt
    local previousWritePermission = spec._allowAdsOperatingTimeWrite
    spec._allowAdsOperatingTimeWrite = true
    vehicle:setOperatingTime(currentOperatingTime + operatingDt, false)
    spec._allowAdsOperatingTimeWrite = previousWritePermission
end

function M.setOperatingTime(self, superFunc, operatingTime, isLoading)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and not self:getIsADSExcluded() and not isLoading and not spec._allowAdsOperatingTimeWrite then
        return
    end

    superFunc(self, operatingTime, isLoading)
end

-- ==========================================================
--                      SAVEGAME STATE
-- ==========================================================

function M.registerSavegameSchema(schema, baseKey)
    schema:register(XMLValueType.FLOAT, baseKey .. "#realOperatingTime", "Real operating time")
    schema:register(XMLValueType.FLOAT, baseKey .. "#fuelTemperature", "Fuel temperature")
end

function M.saveState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local currentOperatingTime = getSyncOperatingTime(vehicle)
    local realOperatingTime = spec.realOperatingTime
    if (realOperatingTime == nil or realOperatingTime <= 0) and currentOperatingTime > 0 then
        realOperatingTime = currentOperatingTime
        spec.realOperatingTime = realOperatingTime
    end

    xmlFile:setValue(key .. "#realOperatingTime", realOperatingTime or currentOperatingTime)
    if xmlFile.handle ~= nil then
        setXMLFloat(xmlFile.handle, key .. "#realOperatingTime", tonumber(realOperatingTime or currentOperatingTime) or 0)
    end

    if vehicle.isServer and spec.fuelState ~= nil then
        local temperature = spec.fuelState.temperature
        if spec.roomProbe ~= nil then
            temperature = spec.roomProbe.fuelTemperature
        end
        if AdvancedDamageSystem.isFiniteNumber(temperature) then
            xmlFile:setValue(key .. "#fuelTemperature", temperature)
        end
    end
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    local currentOperatingTime = getSyncOperatingTime(vehicle)
    local loadedRealOperatingTime, recoveredMs = ADS_Utils.readRealOperatingTime(vehicle, xmlFile, key)
    if recoveredMs ~= nil then
        print(string.format("[ADS] Restored real operating hours for %s: %.3f -> %.3f",
            tostring(vehicle.uniqueId or key), (loadedRealOperatingTime - recoveredMs) / 3600000,
            loadedRealOperatingTime / 3600000))
    end

    spec.realOperatingTime = loadedRealOperatingTime ~= nil
        and AdvancedDamageSystem.sanitizeNumber(loadedRealOperatingTime, currentOperatingTime, 0)
        or currentOperatingTime

    if vehicle.isServer and spec.fuelState ~= nil then
        local temperature = xmlFile:getValue(key .. "#fuelTemperature")
        -- Local air is resolved together with the other missing readings.
        spec.fuelState.temperature = ADS_Thermal.validTemperature(temperature, -100, 150)
    end
    return recoveredMs
end

-- ==========================================================
--                        LOAD STATE
-- ==========================================================

-- Keep the original depth-first addition order. Multiplier hooks can update
-- implement effects before the later mass and hydraulic snapshot.
local function collectDraftStats(attachments, visited, totalForce, effectiveForceCap)
    for _, implement in pairs(attachments) do
        local object = implement ~= nil and implement.object or nil
        if object ~= nil and not visited[object] then
            visited[object] = true
            local powerConsumer = object.spec_powerConsumer
            if powerConsumer ~= nil then
                local maxForce = tonumber(powerConsumer.maxForce) or 0
                local multiplier = object.getPowerMultiplier ~= nil and (tonumber(object:getPowerMultiplier()) or 0) or 1
                local speed = math.abs(tonumber(object.lastSpeedReal) or 0)
                local movingDirection = tonumber(object.movingDirection) or 0
                local forceDir = tonumber(powerConsumer.forceDir) or 0

                local isActiveDraft = maxForce > 0
                    and multiplier > 0.001
                    and powerConsumer.forceNode ~= nil
                    and movingDirection == forceDir
                    and speed > 0.0001

                if isActiveDraft then
                    totalForce = totalForce + maxForce
                    effectiveForceCap = effectiveForceCap + maxForce * multiplier
                end
            end

            local children = object.getAttachedImplements ~= nil and object:getAttachedImplements() or nil
            if children ~= nil and next(children) ~= nil then
                totalForce, effectiveForceCap = collectDraftStats(children, visited, totalForce, effectiveForceCap)
            end
        end
    end
    return totalForce, effectiveForceCap
end

local function updateActiveDraftStats(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0, 0
    end

    local attachments = vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements() or nil
    if attachments == nil or next(attachments) == nil then
        spec.activeDraftMaxForce, spec.activeDraftEffectiveForceCap = 0, 0
        return
    end
    spec.activeDraftMaxForce, spec.activeDraftEffectiveForceCap = collectDraftStats(attachments, {[vehicle] = true}, 0, 0)
end

local function updateAvgDynamicMotorLoadWindow(spec, dynamicMotorLoad, dt)
    if spec == nil then
        return 0
    end

    if not ADS_Config.DEBUG then
        spec._avgDynamicMotorLoadSamples = nil
        spec.avgDynamicMotorLoad = 0
        return 0
    end

    local durationMs = math.max(tonumber(dt) or 0, 1)
    local value = math.max(tonumber(dynamicMotorLoad) or 0, 0)
    local periodMs = 10000

    if type(spec._avgDynamicMotorLoadSamples) ~= "table" then
        spec._avgDynamicMotorLoadSamples = {}
    end

    local samples = spec._avgDynamicMotorLoadSamples
    table.insert(samples, {
        durationMs = durationMs,
        value = value
    })

    local totalDurationMs = 0
    local weightedSum = 0
    for _, sample in ipairs(samples) do
        local sampleDurationMs = math.max(tonumber(sample.durationMs) or 0, 0)
        local sampleValue = math.max(tonumber(sample.value) or 0, 0)
        totalDurationMs = totalDurationMs + sampleDurationMs
        weightedSum = weightedSum + sampleValue * sampleDurationMs
    end

    while #samples > 0 and totalDurationMs > periodMs do
        local oldest = samples[1]
        local oldestDurationMs = math.max(tonumber(oldest.durationMs) or 0, 0)
        local overflowMs = totalDurationMs - periodMs

        if oldestDurationMs <= overflowMs then
            totalDurationMs = totalDurationMs - oldestDurationMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * oldestDurationMs)
            table.remove(samples, 1)
        else
            oldest.durationMs = oldestDurationMs - overflowMs
            totalDurationMs = totalDurationMs - overflowMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * overflowMs)
        end
    end

    local avgValue = totalDurationMs > 0 and math.max(weightedSum / totalDurationMs, 0) or 0
    spec.avgDynamicMotorLoad = avgValue

    return avgValue
end

local function updateAvgSpeedWindow(spec, speed, dt)
    if spec == nil then
        return 0
    end

    if not ADS_Config.DEBUG then
        spec._avgSpeedSamples = nil
        spec.avgSpeed = 0
        return 0
    end

    local durationMs = math.max(tonumber(dt) or 0, 1)
    local value = math.max(tonumber(speed) or 0, 0)
    local periodMs = 10000

    if type(spec._avgSpeedSamples) ~= "table" then
        spec._avgSpeedSamples = {}
    end

    local samples = spec._avgSpeedSamples
    table.insert(samples, {
        durationMs = durationMs,
        value = value
    })

    local totalDurationMs = 0
    local weightedSum = 0
    for _, sample in ipairs(samples) do
        local sampleDurationMs = math.max(tonumber(sample.durationMs) or 0, 0)
        local sampleValue = math.max(tonumber(sample.value) or 0, 0)
        totalDurationMs = totalDurationMs + sampleDurationMs
        weightedSum = weightedSum + sampleValue * sampleDurationMs
    end

    while #samples > 0 and totalDurationMs > periodMs do
        local oldest = samples[1]
        local oldestDurationMs = math.max(tonumber(oldest.durationMs) or 0, 0)
        local overflowMs = totalDurationMs - periodMs

        if oldestDurationMs <= overflowMs then
            totalDurationMs = totalDurationMs - oldestDurationMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * oldestDurationMs)
            table.remove(samples, 1)
        else
            oldest.durationMs = oldestDurationMs - overflowMs
            totalDurationMs = totalDurationMs - overflowMs
            weightedSum = weightedSum - (math.max(tonumber(oldest.value) or 0, 0) * overflowMs)
        end
    end

    local avgValue = totalDurationMs > 0 and math.max(weightedSum / totalDurationMs, 0) or 0
    spec.avgSpeed = avgValue

    return avgValue
end

local function hasTurnedOnEquipment(vehicle, visited)
    if vehicle == nil or visited[vehicle] then
        return false
    end
    visited[vehicle] = true
    if (vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn())
        or (vehicle.getDoConsumePtoPower ~= nil and vehicle:getDoConsumePtoPower()) then
        return true
    end
    local implements = vehicle.getAttachedImplements ~= nil and vehicle:getAttachedImplements()
        or (vehicle.spec_attacherJoints or {}).attachedImplements or {}
    for _, implement in pairs(implements) do
        if hasTurnedOnEquipment(implement.object, visited) then
            return true
        end
    end
    return false
end

local function getReleasedThrottleCompensation(vehicle, motor, motorLoad, previousCompensation, dt)
    local config = ADS_Config.VEHICLE_STATE.RELEASED_THROTTLE_COMPENSATION
    if config == nil or config.ENABLED ~= true or motor == nil then
        return 0
    end
    local pedal = math.abs(AdvancedDamageSystem.sanitizeNumber(motor.lastAcceleratorPedal, 1, -1, 1))
    local maxPedal = AdvancedDamageSystem.sanitizeNumber(config.MAX_PEDAL, 0.05, 0, 1)
    if maxPedal <= 0 or pedal >= maxPedal or not hasTurnedOnEquipment(vehicle, {}) then
        return 0
    end

    local availableTorque = AdvancedDamageSystem.sanitizeNumber(motor.lastMotorAvailableTorque, 0, 0)
    local rotSpeed = motor.getMotorRotSpeed ~= nil and motor:getMotorRotSpeed() or motor.motorRotSpeed
    rotSpeed = AdvancedDamageSystem.sanitizeNumber(rotSpeed, 0, 0)
    if availableTorque <= 0.0001 or rotSpeed <= 0 then
        return 0
    end

    local fullDamping = motor.getDampingRateFullThrottle ~= nil and motor:getDampingRateFullThrottle()
        or motor.dampingRateFullThrottle
    local engagedDamping = motor.getDampingRateZeroThrottleClutchEngaged ~= nil
        and motor:getDampingRateZeroThrottleClutchEngaged() or motor.dampingRateZeroThrottleClutchEngaged
    local disengagedDamping = motor.getDampingRateZeroThrottleClutchDisengaged ~= nil
        and motor:getDampingRateZeroThrottleClutchDisengaged() or motor.dampingRateZeroThrottleClutchDisengaged
    -- Missing live damping data must not turn into a guessed wear discount.
    fullDamping = AdvancedDamageSystem.sanitizeNumber(fullDamping, -1)
    engagedDamping = AdvancedDamageSystem.sanitizeNumber(engagedDamping, -1)
    disengagedDamping = AdvancedDamageSystem.sanitizeNumber(disengagedDamping, -1)
    if fullDamping < 0 or engagedDamping < 0 or disengagedDamping < 0 then
        return 0
    end
    local clutch = motor.getClutchPedal ~= nil and motor:getClutchPedal() or motor.manualClutchValue
    clutch = AdvancedDamageSystem.sanitizeNumber(clutch, 0, 0, 1)
    local zeroDamping = engagedDamping + (disengagedDamping - engagedDamping) * clutch
    -- Keep normal full-throttle losses; compensate only the excess zero-gas
    -- damping. The vanilla base still contains its normal PTO multiplier.
    local excessTorque = math.max(zeroDamping - fullDamping, 0) * rotSpeed * (1 - pedal)
    local targetCompensation = excessTorque / availableTorque * (1 - pedal / maxPedal)
    if targetCompensation <= 0 then
        return 0
    end

    local protectedTorque = AdvancedDamageSystem.sanitizeNumber(motor.lastMotorExternalTorque, 0, 0)
    local ptoRatio = motor.getPtoMotorRpmRatio ~= nil and motor:getPtoMotorRpmRatio() or motor.ptoMotorRpmRatio
    ptoRatio = AdvancedDamageSystem.sanitizeNumber(ptoRatio, 0, 0)
    if ptoRatio > 0.0001 and PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
        local ok, torque = pcall(PowerConsumer.getTotalConsumedPtoTorque, vehicle, nil, nil, true)
        if ok then
            protectedTorque = math.max(protectedTorque, AdvancedDamageSystem.sanitizeNumber(torque, 0, 0) / ptoRatio)
        end
    end
    -- Do not discount real external demand or hide an oversized PTO consumer.
    local maximumCompensation = math.max(motorLoad - protectedTorque / availableTorque, 0)
    targetCompensation = math.min(targetCompensation, maximumCompensation)
    local smoothingMs = AdvancedDamageSystem.sanitizeNumber(config.SMOOTHING_TIME_MS, 300, 0)
    local durationMs = AdvancedDamageSystem.sanitizeNumber(dt, 0, 0)
    local alpha = smoothingMs > 0 and durationMs / (smoothingMs + durationMs) or 1
    local previous = AdvancedDamageSystem.sanitizeNumber(previousCompensation, 0, 0)
    return math.clamp(previous + (targetCompensation - previous) * alpha, 0, maximumCompensation)
end

local function updateDynamicMotorLoad(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    local isEngineActive = motorState == MotorState.ON or motorState == MotorState.STARTING
    local motorLoad = 0
    if isEngineActive then
        motorLoad = AdvancedDamageSystem.sanitizeNumber(vehicle:getMotorLoadPercentage(), 0, 0, 1.5)
    end
    local previousCompensation = spec.dynamicMotorLoadDampingCompensation
    spec.dynamicMotorLoadFieldAddition = 0
    spec.dynamicMotorLoadDampingCompensation = 0
    local hasMoreRealistic = g_modIsLoaded ~= nil and g_modIsLoaded["MoreRealistic"] == true

    if hasMoreRealistic then
        -- MR writes its own damping directly to physics; the vanilla motor
        -- fields cannot reliably estimate its excess resistance.
        spec.dynamicMotorLoad = motorLoad
        updateAvgDynamicMotorLoadWindow(spec, motorLoad, dt)
        updateAvgSpeedWindow(spec, vehicle:getLastSpeed(), dt)
        return
    end

    if isEngineActive then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        spec.dynamicMotorLoadDampingCompensation = getReleasedThrottleCompensation(
            vehicle, motor, motorLoad, previousCompensation, dt
        )
    end
    local compensatedMotorLoad = motorLoad - spec.dynamicMotorLoadDampingCompensation
    local dynamicMotorLoad = compensatedMotorLoad

    if isEngineActive and vehicle:getIsOnField() then
        local isWorking = false
        if vehicle.spec_attacherJoints and vehicle.spec_attacherJoints.attachedImplements and next(vehicle.spec_attacherJoints.attachedImplements) ~= nil then
            for _, implementData in pairs(vehicle.spec_attacherJoints.attachedImplements) do
                if implementData.object ~= nil then
                    local implement = implementData.object
                    if implement:getIsLowered() then
                        isWorking = true
                    end
                end
            end
        end

        if isWorking then
            local motor = vehicle:getMotor()
            local peakPowerHp = AdvancedDamageSystem.sanitizeNumber((motor.peakMotorPower or 0) * 1.36, 0, 0)
            local avgAbsDiffAcc = AdvancedDamageSystem.sanitizeNumber(spec.avgAbsDiffAcc, 0, 0, 100)
            if peakPowerHp > 0.001 then
                local activeDraftEffectiveForceCap = AdvancedDamageSystem.sanitizeNumber(spec.activeDraftEffectiveForceCap, 0, 0, 1000000)
                dynamicMotorLoad = math.min(compensatedMotorLoad + math.min(avgAbsDiffAcc / 3, 0.15) * ((activeDraftEffectiveForceCap / peakPowerHp) / 0.15) ^ 2, 1.15)
                spec.dynamicMotorLoadFieldAddition = math.max(dynamicMotorLoad - compensatedMotorLoad, 0)
            end
        end
    end

    spec.dynamicMotorLoad = AdvancedDamageSystem.sanitizeNumber(dynamicMotorLoad, motorLoad, 0, 1.5)

    updateAvgDynamicMotorLoadWindow(spec, spec.dynamicMotorLoad or motorLoad, dt)
    updateAvgSpeedWindow(spec, vehicle:getLastSpeed(), dt)
end

local function updateAvgAbsDiffAccWindow(spec, motor, dt)
    if spec == nil or motor == nil then
        if spec ~= nil then
            spec.avgAbsDiffAcc = 0
        end
        return 0
    end

    local windowDurationMs = 500
    local diffAcc = math.abs(tonumber(motor.differentialRotAccelerationSmoothed) or 0)

    local elapsed = tonumber(dt) or 0
    local samples = spec._avgAbsDiffAccSamples
    if samples == nil then
        samples = {first = 1, count = 0}
        spec._avgAbsDiffAccSamples = samples
    end

    -- Keep the inclusive 500 ms boundary and add from oldest to newest.
    -- Subtracting expired values from a running sum would change rounding.
    local capacity, first = #samples, samples.first
    local read, write = first, first
    local sum, kept = 0, 0
    for i = 1, samples.count do
        local sample = samples[read]
        local age = sample.ageMs + elapsed
        read = read == capacity and 1 or read + 1
        if age > windowDurationMs then
            if kept == 0 then first, write = read, read end
        else
            local slot = samples[write]
            slot.ageMs, slot.value = age, sample.value
            sum = sum + sample.value
            kept = kept + 1
            write = write == capacity and 1 or write + 1
        end
    end

    -- Grow only when all slots are still live. The logical end of a
    -- wrapped window is just before its oldest sample.
    if kept == capacity then
        if first == 1 then
            write = capacity + 1
            samples[write] = {}
        else
            table.insert(samples, write, {})
            first = first + 1
        end
    end

    local newest = samples[write]
    newest.ageMs, newest.value = 0, diffAcc
    samples.first, samples.count = first, kept + 1
    spec.avgAbsDiffAcc = (sum + diffAcc) / samples.count
end

local function updateStarterState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return false
    end

    local engineHardStartRuntime = ADS_VehiclePerformance.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
    local engineFailedRuntime = ADS_VehiclePerformance.getEffectRuntime(vehicle, "ENGINE_FAILURE")
    local starterFullFailure = ADS_VehiclePerformance.resolveEffect(vehicle, "STARTER_FULL_FAILURE_EFFECT")

    local isCranking = vehicle:getMotorState() == 3 or
        (engineHardStartRuntime ~= nil and (engineHardStartRuntime.status == "CRANKING" or engineHardStartRuntime.status == "PASSED")) or
        (engineFailedRuntime ~= nil and engineFailedRuntime.status == "CRANKING")

    if starterFullFailure ~= nil and starterFullFailure.value == true then
        isCranking = false
    end

    spec.isCranking = isCranking
end

-- ==========================================================
--                        TRANSMISSION STATE
-- ==========================================================

local function getCrawlerWheelSlip(wheel, previous, now)
    local physics = wheel.physics
    local info = physics.netInfo
    local node = wheel.node
    local angularSpeed = tonumber(info.xDriveSpeed)
    local radius = tonumber(physics.radius)
    -- Without physical wheel data the belt animation cannot establish slip.
    -- Do not fall back to vanilla's known false signal during crawler turns.
    if node == nil or node == 0 or angularSpeed == nil or radius == nil or radius <= 0
        or physics.positionX == nil or physics.positionY == nil or physics.positionZ == nil
        or getVelocityAtLocalPos == nil then
        return 0, nil
    end

    local vx, vy, vz = getVelocityAtLocalPos(node,
        physics.positionX, physics.positionY, physics.positionZ)
    -- An anchored yarder can retain ground contact while its kinematic chassis
    -- supplies no velocity. Passing nil to the engine also logs a script error.
    if vx == nil or vy == nil or vz == nil then return 0, nil end

    local lx, _, lz = worldDirectionToLocal(node, vx, vy, vz)
    if lx == nil or lz == nil then return 0, nil end

    local angle = tonumber(physics.steeringAngle) or 0
    local groundSpeed = lx * math.sin(angle) + lz * math.cos(angle)
    local beltSpeed = angularSpeed * radius
    -- Only excess rotation under traction counts, not a locked/slower belt.
    -- Signed projection also detects a belt driving against actual motion.
    local tractionSpeed = math.max(groundSpeed * (beltSpeed < 0 and -1 or 1), 0)
    local config = ADS_Config.FACTORS.WHEEL_SLIP
    local excess = math.max(math.abs(beltSpeed) - tractionSpeed - config.CRAWLER_SPEED_TOLERANCE, 0)
    local target = math.min(excess / math.max(tractionSpeed, config.CRAWLER_MIN_REFERENCE_SPEED), 1)
    local elapsed = previous ~= nil and now - previous.time or 0
    local value = 0
    if elapsed > 0 then
        local alpha = 1 - math.exp(-elapsed / config.CRAWLER_SMOOTHING_TIME)
        value = previous.value + (target - previous.value) * alpha
    end
    return value, {time = now, value = value}
end

local function updateWheelSlip(vehicle)
    local spec_wheels = vehicle.spec_wheels
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec_wheels == nil then
        return 0
    end

    local wheelSlipIntensity = 0
    local crawlerWheels = {}
    local crawlers = vehicle.spec_crawlers ~= nil and vehicle.spec_crawlers.crawlers or nil
    for _, crawler in pairs(crawlers or {}) do
        for _, data in ipairs(crawler.wheels or {}) do
            if data.wheel ~= nil then crawlerWheels[data.wheel] = true end
        end
    end
    local previousCrawlerStates = spec.crawlerSlipStates or {}
    local crawlerStates = {}
    local now = g_currentMission ~= nil and g_currentMission.time or g_time or 0

    if spec_wheels ~= nil and spec_wheels.wheels ~= nil then
        local drivenWheels = {}
        local drivenWheelCount = 0
        local differentials = vehicle.spec_motorized ~= nil and vehicle.spec_motorized.differentials or nil

        if differentials ~= nil and next(differentials) ~= nil then
            local visitedDifferentials = {}
            local function collectDifferential(diffIndex)
                local runtimeIndex = (tonumber(diffIndex) or -1) + 1
                if runtimeIndex < 1 or visitedDifferentials[runtimeIndex] then
                    return
                end

                local differential = differentials[runtimeIndex]
                if differential == nil then
                    return
                end

                visitedDifferentials[runtimeIndex] = true

                if differential.diffIndex1IsWheel then
                    local wheelIndex = tonumber(differential.diffIndex1)
                    if wheelIndex ~= nil and drivenWheels[wheelIndex] ~= true then
                        drivenWheels[wheelIndex] = true
                        drivenWheelCount = drivenWheelCount + 1
                    end
                else
                    collectDifferential(differential.diffIndex1)
                end

                if differential.diffIndex2IsWheel then
                    local wheelIndex = tonumber(differential.diffIndex2)
                    if wheelIndex ~= nil and drivenWheels[wheelIndex] ~= true then
                        drivenWheels[wheelIndex] = true
                        drivenWheelCount = drivenWheelCount + 1
                    end
                else
                    collectDifferential(differential.diffIndex2)
                end
            end

            for differentialIndex, _ in ipairs(differentials) do
                collectDifferential(differentialIndex - 1)
            end
        end

        if drivenWheelCount == 0 then
            for wheelIndex, wheel in ipairs(spec_wheels.wheels) do
                local physicsWheel = wheel.physics
                if physicsWheel ~= nil and (tonumber(physicsWheel.driveMode) or 0) ~= 0 then
                    drivenWheels[wheelIndex] = true
                    drivenWheelCount = drivenWheelCount + 1
                end
            end
        end

        local slipValues = {}

        for wheelIndex, wheel in ipairs(spec_wheels.wheels) do
            local physicsWheel = wheel.physics
            if drivenWheels[wheelIndex] == true and physicsWheel ~= nil and physicsWheel.netInfo ~= nil and physicsWheel.hasGroundContact then
                local slip
                if crawlerWheels[wheel] then
                    slip, crawlerStates[wheel] = getCrawlerWheelSlip(wheel, previousCrawlerStates[wheel], now)
                else
                    slip = math.max(tonumber(physicsWheel.netInfo.slip) or 0, 0)
                end
                table.insert(slipValues, slip)
            end
        end

        table.sort(slipValues, function(a, b)
            return a > b
        end)

        local wheelSlipConfig = ADS_Config.FACTORS.WHEEL_SLIP
        local highestSlipWheelCount = math.max(
            math.floor(tonumber(wheelSlipConfig.HIGHEST_SLIP_WHEEL_COUNT) or 2),
            1
        )
        local topCount = math.min(#slipValues, highestSlipWheelCount)
        if topCount > 0 then
            local topSlipSum = 0
            for i = 1, topCount do
                topSlipSum = topSlipSum + slipValues[i]
            end
            wheelSlipIntensity = topSlipSum / topCount
        end
    end

    local signalDeadzone = math.max(
        tonumber(ADS_Config.FACTORS.WHEEL_SLIP.SIGNAL_DEADZONE) or 0.01,
        0
    )
    if wheelSlipIntensity < signalDeadzone then
        wheelSlipIntensity = 0
    end

    spec.wheelSlipIntensity = wheelSlipIntensity
    -- Prune removed/reconfigured and airborne wheels so stale slip cannot return.
    spec.crawlerSlipStates = crawlerStates
end

local function updateAverageTireGroundFrictionCoeff(vehicle)
    local spec_wheels = vehicle.spec_wheels
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec_wheels == nil then
        return 0
    end

    local sum = 0
    local count = 0
    for _, wheel in ipairs(spec_wheels.wheels) do
        local physics = wheel ~= nil and wheel.physics or nil
        local coeff = physics ~= nil and tonumber(physics.tireGroundFrictionCoeff) or nil
        if coeff ~= nil and coeff > 0 then
            sum = sum + coeff
            count = count + 1
        end
    end

    if count == 0 then
        return 0
    end

    spec.avgTireGroundFrictionCoeff = sum / count
end

-- ==========================================================
--                        IMPLEMENT STATE
-- ==========================================================

local function isTrailerJointType(jointType)
    if jointType == nil or AttacherJoints == nil then
        return false
    end
    return jointType == AttacherJoints.JOINTTYPE_TRAILER
        or jointType == AttacherJoints.JOINTTYPE_TRAILERLOW
        or jointType == AttacherJoints.JOINTTYPE_TRAILERCAR
end

local function getHasGroundContact(wheel)
    if wheel.physics ~= nil then
        return wheel.physics.wheelShapeCreated ~= false and wheel.physics.hasGroundContact == true
    end
    return wheel.hasGroundContact == true
end

local function getSupportWheelCount(vehicle)
    local supportWheelCount = 0
    if vehicle ~= nil and vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            if getHasGroundContact(wheel) then
                supportWheelCount = supportWheelCount + 1
            end
        end
    end
    return supportWheelCount
end

local function isFiniteNumber(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Lever of an implement resting on its coupling and its wheels in ground contact,
-- along its own length: metres from the wheels to the centre of mass and to the
-- coupling. The native centre of mass includes the material in the fill units.
-- Wheels leaving the ground drop out, so the pivot moves with a raised implement.
-- useAllWheels ignores the contact, for a reference value of a lifted implement.
local function getHitchLever(object, jointDesc, inputJoint, useAllWheels)
    local root = object.rootNode or ((object.components or {})[1] or {}).node
    local attachable = object.spec_attachable
    inputJoint = inputJoint or (attachable ~= nil and attachable.attacherJoint or nil)
    local coupling = inputJoint ~= nil and inputJoint.node
        or (jointDesc ~= nil and jointDesc.jointTransform) or nil
    if root == nil or coupling == nil or object.getOverallCenterOfMass == nil
        or localToLocal == nil or worldToLocal == nil then
        return nil
    end
    local wheelSum, wheelCount = 0, 0
    for _, wheel in ipairs((object.spec_wheels or {}).wheels or {}) do
        local node = wheel.driveNode or wheel.repr or wheel.node
        if node ~= nil and (useAllWheels or getHasGroundContact(wheel)) then
            local _, _, z = localToLocal(node, root, 0, 0, 0)
            if isFiniteNumber(z) then wheelSum, wheelCount = wheelSum + z, wheelCount + 1 end
        end
    end
    if wheelCount == 0 then return nil end
    local _, _, couplingZ = localToLocal(coupling, root, 0, 0, 0)
    local x, y, z = object:getOverallCenterOfMass()
    if not (isFiniteNumber(couplingZ) and isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z)) then
        return nil
    end
    local _, _, massZ = worldToLocal(root, x, y, z)
    if not isFiniteNumber(massZ) then return nil end
    local wheelZ = wheelSum / wheelCount
    return massZ - wheelZ, couplingZ - wheelZ
end

-- 1 = unfolded (working or its raised middle position), 0 = folded. Implements
-- without folding parts count as unfolded and return false as second value.
local function getUnfoldRatio(object)
    local fold = object.spec_foldable
    if fold == nil or fold.hasFoldingParts ~= true or not isFiniteNumber(fold.foldAnimTime) then return 1, false end
    local isReversed = fold.turnOnFoldDirection == -1
    local ratio = isReversed and 1 - fold.foldAnimTime or fold.foldAnimTime
    if isFiniteNumber(fold.foldMiddleAnimTime) then
        local middle = isReversed and 1 - fold.foldMiddleAnimTime or fold.foldMiddleAnimTime
        if middle > 0 then ratio = ratio / middle end
    end
    if ratio < 0.01 then return 0, true end
    return ratio > 0.99 and 1 or ratio, true
end

local function getDeclaredHitchShare(object, field)
    if ADS_Hydraulic == nil or ADS_Hydraulic.getDataValue == nil then return nil end
    return ADS_Hydraulic.getDataValue(object, field)
end

-- Geometry of the current position. The end positions of a folding implement are
-- remembered, so the vehicle setup can show both (runtime only, not saved).
local function getGeometricHitchShare(object, jointDesc, inputJoint, useAllWheels, unfoldRatio)
    local C = ADS_Config.HYDRAULICS.HITCH_LOAD_SHARE
    local massLever, couplingLever = getHitchLever(object, jointDesc, inputJoint, useAllWheels)
    if massLever ~= nil and math.abs(couplingLever) >= C.MIN_LEVER then
        local share = massLever / couplingLever
        if share >= C.PLAUSIBLE_RANGE[1] and share <= C.PLAUSIBLE_RANGE[2] then
            share = math.min(math.max(share, C.LIMITS[1]), C.LIMITS[2])
            if not useAllWheels then
                if unfoldRatio == 1 then
                    object.adsHitchShareUnfolded = share
                elseif unfoldRatio == 0 then
                    object.adsHitchShareFolded = share
                end
            end
            return share, "geometry", massLever, couplingLever
        end
    end
    return C.FALLBACK, "estimate", massLever, couplingLever
end

-- Folding implements declare a share per end position (hitchLoadShare unfolded,
-- hitchLoadShareFolded folded); an undeclared end uses the geometry, and the
-- share moves between both ends while folding.
local function resolveSupportedHitchShare(object, jointDesc)
    local ratio = getUnfoldRatio(object)
    local unfolded, unfoldedSource, folded, foldedSource
    if ratio > 0 then unfolded, unfoldedSource = getDeclaredHitchShare(object, "hitchLoadShare") end
    if ratio < 1 then folded, foldedSource = getDeclaredHitchShare(object, "hitchLoadShareFolded") end
    if ratio == 1 and unfolded ~= nil then return unfolded, unfoldedSource end
    if ratio == 0 and folded ~= nil then return folded, foldedSource end
    if unfolded ~= nil and folded ~= nil then
        return folded + (unfolded - folded) * ratio, unfoldedSource
    end
    local share, source, massLever, couplingLever = getGeometricHitchShare(object, jointDesc, nil, false, ratio)
    if unfolded ~= nil or folded ~= nil then
        share = (folded or share) + ((unfolded or share) - (folded or share)) * ratio
        source = unfoldedSource or foldedSource
    end
    return share, source, massLever, couplingLever
end

-- Share (0..1) of the implement's mass carried by its hitch and the source:
-- "no wheel contact", declared data (console, "catalog:*", "xml"), "geometry"
-- or "estimate". The levers in metres are returned with a geometry result.
function M.getHitchLoadShare(object, jointDesc, supportWheelCount)
    if object == nil then return 1, "no wheel contact" end
    if (supportWheelCount or getSupportWheelCount(object)) == 0 then return 1, "no wheel contact" end
    return resolveSupportedHitchShare(object, jointDesc)
end

local function getThreePointInputJoint(object)
    local attachable = object ~= nil and object.spec_attachable or nil
    if attachable == nil then return nil end
    local implementType = (AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT) or 1
    local active = attachable.attacherJoint
    if active ~= nil and active.jointType == implementType then return active end
    for _, joint in ipairs(attachable.inputAttacherJoints or {}) do
        if joint.jointType == implementType then return joint end
    end
    return nil
end

-- Whether the hitch shares the implement's mass with its wheels, and whether
-- that share has separate folded and unfolded values.
function M.getHasSupportedHitchLoad(object)
    local wheels = object ~= nil and object.spec_wheels ~= nil and object.spec_wheels.wheels or nil
    if wheels == nil or #wheels == 0 or getThreePointInputJoint(object) == nil then return false, false end
    local _, isFoldable = getUnfoldRatio(object)
    return true, isFoldable
end

-- Share of one end position while the implement rests on its wheels, for the
-- vehicle setup: also when it is detached or lifted off the ground. The geometry
-- of a position is known once the implement has been in it; until then the
-- result is nil, "unmeasured".
function M.getSupportedHitchLoadShare(object, isFolded)
    local isSupported, isFoldable = M.getHasSupportedHitchLoad(object)
    if not isSupported or (isFolded and not isFoldable) then return nil, nil end
    local value, source = getDeclaredHitchShare(object, isFolded and "hitchLoadShareFolded" or "hitchLoadShare")
    if value ~= nil then return value, source end
    local ratio = getUnfoldRatio(object)
    if ratio == (isFolded and 0 or 1) then
        local share, shareSource = getGeometricHitchShare(object, nil, getThreePointInputJoint(object),
            getSupportWheelCount(object) == 0, ratio)
        return share, shareSource
    end
    local measured
    if isFolded then measured = object.adsHitchShareFolded else measured = object.adsHitchShareUnfolded end
    if measured ~= nil then return measured, "geometry" end
    return nil, "unmeasured"
end

-- Mass in tonnes that the hitch carries of a snapshot row.
function M.getRowHitchMass(row)
    local mass = tonumber(row.mass) or 0
    if (tonumber(row.supportWheelCount) or 0) == 0 then return mass end
    return mass * (tonumber(row.hitchLoadShare) or ADS_Config.HYDRAULICS.HITCH_LOAD_SHARE.FALLBACK)
end

-- A raised three-point hitch also holds its share of an implement on its own
-- wheels. Without a known share such an implement counts as carrying itself.
function M.isRowHeldByHitch(row, jointDesc)
    if (tonumber(row.supportWheelCount) or 0) == 0 then return true end
    local implementType = (AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT) or 1
    local jointType = jointDesc ~= nil and jointDesc.jointType or row.jointTypeId
    return jointType == implementType and row.hitchLoadShare ~= nil and row.hitchLoadSource ~= "estimate"
end

-- Shared live attachment traversal: fill, held objects and transferred masses
-- are counted once, irrespective of the hydraulic circuit carrying them.
local function attachedHydraulicObjects(object)
    return object.getAttachedImplements ~= nil and object:getAttachedImplements()
        or (object.spec_attacherJoints or {}).attachedImplements or {}
end

local function createHydraulicLoadCollector()
    local visited, shapes, supportTargets, supportNodes = {}, {}, {}, {}
    local function addSupportNode(node, object, useBodyBounds)
        if node == nil or node == 0 then return nil end
        local target = supportNodes[node]
        if target == nil then
            target = {node = node, object = object, useBodyBounds = useBodyBounds ~= false}
            supportNodes[node] = target
            table.insert(supportTargets, target)
        elseif target.object == nil then
            target.object = object
        end
        return target
    end
    local function mass(value)
        value = tonumber(value)
        return value ~= nil and value == value and value < math.huge and math.max(value, 0) or 0
    end
    local function shapeMass(node)
        if node == nil or node == 0 or shapes[node] or getMass == nil
            or (entityExists ~= nil and not entityExists(node)) then
            return 0
        end
        shapes[node] = true
        addSupportNode(node)
        return mass(getMass(node))
    end
    local function objectMass(object, useDefault)
        if useDefault and object.getDefaultMass ~= nil then
            return mass(object:getDefaultMass())
        elseif object.getTotalMass ~= nil then
            return mass(object:getTotalMass(true))
        elseif object.getMass ~= nil then
            return mass(object:getMass())
        end
        return shapeMass(object.nodeId or object.rootNode)
    end
    local collect
    collect = function(object, includeOwnMass, useDefault)
        if object == nil or visited[object] then
            return 0
        end
        visited[object] = true
        local total = includeOwnMass and objectMass(object, useDefault) or 0
        if includeOwnMass then
            addSupportNode(object.nodeId or object.rootNode, object)
            for _, component in ipairs(object.components or {}) do addSupportNode(component.node, object) end
        end
        if object.nodeId ~= nil then shapes[object.nodeId] = true end
        for _, component in ipairs(object.components or {}) do
            if component.node ~= nil then shapes[component.node] = true end
        end

        local mount = object.spec_dynamicMountAttacher
        for mounted, _ in pairs(mount ~= nil and mount.dynamicMountedObjects or {}) do
            local transferred = mount.transferMass == true and mount.dynamicMountAttacherTrigger ~= nil
                and mounted.getAllowComponentMassReduction ~= nil and mounted:getAllowComponentMassReduction()
                and mounted.getDefaultMass ~= nil
            if includeOwnMass and transferred then
                -- Vanilla adds (defaultMass - 0.1t) to the carrier and reduces
                -- the mounted body. Recover the full object once, not twice.
                total = total - math.max(mass(mounted:getDefaultMass()) - 0.1, 0)
            end
            total = total + collect(mounted, true, transferred)
        end
        local logGrab = object.spec_logGrab
        for _, grab in ipairs(logGrab ~= nil and logGrab.grabs or {}) do
            for node, _ in pairs(grab.dynamicMountedShapes or {}) do
                total = total + shapeMass(node)
            end
        end
        local harvester = object.spec_woodHarvester
        if harvester ~= nil then total = total + shapeMass(harvester.attachedSplitShape) end
        local buncher = object.spec_fellerBuncher
        if buncher ~= nil and buncher.mainGrab ~= nil then
            total = total + shapeMass(buncher.mainGrab.shapeId)
        end
        if includeOwnMass then
            for _, entry in pairs(attachedHydraulicObjects(object)) do
                if getSupportWheelCount(entry.object) == 0 then
                    total = total + collect(entry.object, true, false)
                end
            end
        end
        return math.max(total, 0)
    end

    return collect, addSupportNode, supportTargets
end

-- Contact, rather than the mere presence of wheels, determines support.
function M.getHitchLoadMass(implement)
    if implement == nil then return 0, {}, 0 end
    local collect, _, targets = createHydraulicLoadCollector()
    return collect(implement, true, false), targets, getSupportWheelCount(implement)
end

-- Root joints must actually be driven by the machine's own boom. Rear hitches
-- and trailers contribute no mass, even with their wheels off the ground.
function M.getWorkEquipmentLoadMass(vehicle)
    if vehicle == nil then return 0 end
    local collect, addSupportNode, supportTargets = createHydraulicLoadCollector()
    local total = collect(vehicle, false, false)
    local boomJoints = {}
    local cylindered = vehicle.spec_cylindered
    local scopes = ADS_VehicleProfile.getHydraulicToolScopes(vehicle)
    for _, tool in ipairs(cylindered ~= nil and cylindered.movingTools or {}) do
        if scopes[tool] == "workEquipment" then
            for _, joint in ipairs(tool.attacherJoints or {}) do boomJoints[joint] = true end
        end
    end
    local joints = (vehicle.spec_attacherJoints or {}).attacherJoints or {}
    for _, entry in pairs(attachedHydraulicObjects(vehicle)) do
        if boomJoints[joints[entry.jointDescIndex]] then
            if getSupportWheelCount(entry.object) == 0 then
                total = total + collect(entry.object, true, false)
            elseif entry.object ~= nil then
                local object = entry.object
                local node = object.rootNode or object.nodeId
                    or ((object.components or {})[1] or {}).node
                local target = addSupportNode(node, object)
                if target ~= nil then target.hasGroundContact = true end
            end
        end
    end
    -- The machine's chassis is excluded. Only head/coupler tools provide the
    -- bare boom's contact references; attached tools and held loads are above.
    for _, tool in ipairs(ADS_VehicleProfile.getWorkEquipmentContactTools(vehicle)) do
        -- A moving-tool transform can belong to the chassis compound. Its
        -- rigid-body bounds would then include parts that do not descend.
        addSupportNode(tool.node, nil, false)
        for _, entry in ipairs(tool.componentJoints or {}) do
            local joint = entry.componentJoint
            local index = joint ~= nil and (joint.componentIndices or {})[2] or nil
            local component = index ~= nil and (vehicle.components or {})[index] or nil
            if index ~= 1 and component ~= nil then addSupportNode(component.node) end
        end
    end
    if #supportTargets == 0 then
        for joint in pairs(boomJoints) do addSupportNode(joint.jointTransform) end
        local harvester = vehicle.spec_woodHarvester
        if harvester ~= nil then addSupportNode(harvester.cutNode) end
        local easy = cylindered ~= nil and cylindered.easyArmControl or nil
        if easy ~= nil then addSupportNode(easy.targetRefNode) end
    end
    return total, supportTargets
end

-- ==========================================================
--                  HYDRAULIC MOTION TRACKING
-- ==========================================================

local function getHydraulicMotionSpec(vehicle)
    if vehicle == nil or vehicle.isServer ~= true then return nil end
    local root = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle.rootVehicle or vehicle
    if root == nil or root.isServer ~= true
        or (root.getIsADSExcluded ~= nil and root:getIsADSExcluded()) then
        return nil
    end
    return root.spec_AdvancedDamageSystem
end

local function isHydraulicActuator(tool)
    -- MovingTools also register passive wheel/brake/body geometry. Only an
    -- authored drive or named tool animation can establish actuator activity.
    -- Easy-control targets are virtual handles; their driven arm joints count.
    return tool ~= nil and tool.isEasyControlTarget ~= true
        and ((tool.rotSpeed ~= nil and tool.rotationAxis ~= nil)
            or (tool.transSpeed ~= nil and tool.translationAxis ~= nil)
            or tool.animName ~= nil)
end

local function hasRecentHydraulicMotion(sample)
    local now = g_time
    local time = sample ~= nil and sample.motionTime or nil
    return now ~= nil and time ~= nil and now >= time
        and now - time <= ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.EVENT_WINDOW_MS
end

function M.onMovingToolChanged(vehicle, tool, speed, dt)
    local cylindered = vehicle.spec_cylindered
    -- Native load/network/limit corrections use zero speed/time. Absolute
    -- runtime positioning uses nil speed and remains valid (e.g. easy control).
    if cylindered == nil or cylindered.adsPassiveToolMotion == true
        or speed == 0 or (dt == 0 and speed ~= nil) then
        return
    end
    local spec = getHydraulicMotionSpec(vehicle)
    local samples = spec ~= nil and spec.hydraulicToolMotionCache or nil
    local sample = samples ~= nil and samples[tool] or nil
    if sample ~= nil and sample.owner == vehicle and sample.isActuator
        and sample.node == tool.node
        and sample.rotationAxis == tool.rotationAxis and sample.translationAxis == tool.translationAxis
        and sample.animationName == tool.animName and isHydraulicActuator(tool) then
        -- The native setter raises this only after a real stroke. Retain the
        -- signal until the next snapshot even if input/position has returned.
        sample.motionTime = g_time
    end
end

function M.onFoldTimeChanged(vehicle, foldTime)
    local fold = vehicle.spec_foldable
    if fold == nil or math.abs(fold.foldMoveDirection or 0) <= 0.1 then return end
    local spec = getHydraulicMotionSpec(vehicle)
    local samples = spec ~= nil and spec.hydraulicToolMotionCache or nil
    local sample = samples ~= nil and samples[fold] or nil
    if sample ~= nil and sample.owner == vehicle and sample.value ~= nil
        and math.abs(foldTime - (sample.eventValue or sample.value))
            > ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.ANIMATION_EPSILON then
        sample.motionTime = g_time
        sample.eventValue = foldTime
    end
end

-- Native lower/raise command of an implement (setJointMoveDown -> setLowered).
-- Bridges strokes that start and finish between two attachment snapshots.
function M.onSetLowered(vehicle, lowered)
    local spec = getHydraulicMotionSpec(vehicle)
    if spec == nil or g_time == nil then return end
    spec.hydraulicJointCommandCache = spec.hydraulicJointCommandCache or {}
    spec.hydraulicJointCommandCache[vehicle] = g_time
end

local HYDRAULIC_MOTION_EVENTS = {
    Cylindered = "onMovingToolChanged",
    Foldable = "onFoldTimeChanged",
    Attachable = "onSetLowered"
}

function M.installHydraulicMotionTracking()
    if Utils == nil or Utils.appendedFunction == nil then return end
    -- Implements need these listeners too, despite having no ADS specialization.
    -- Install before vehicle types copy the native registration callbacks.
    for name, target in pairs({Cylindered = Cylindered, Foldable = Foldable, Attachable = Attachable}) do
        if not hydraulicMotionHooksInstalled[name] and target.registerEventListeners ~= nil then
            local event = HYDRAULIC_MOTION_EVENTS[name]
            target.registerEventListeners = Utils.appendedFunction(target.registerEventListeners,
                function(vehicleType)
                    SpecializationUtil.registerEventListener(vehicleType, event, M)
                end)
            hydraulicMotionHooksInstalled[name] = true
        end
    end
end

local function isRecentCommandTime(time)
    local now = g_time
    return now ~= nil and time ~= nil
        and now - time <= ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.EVENT_WINDOW_MS
end

-- Joint alpha also changes without any command: native ground following of
-- lowered implements (heightNodes) and header damping (AttacherJointControl)
-- move it continuously while driving. Only a commanded stroke is pump work:
-- a native lower/raise command (isMoving or a recent onSetLowered), or a
-- manual/set-point height command of a controllable header. Automatic
-- damping never qualifies. Returns the command source name or nil.
local function getJointCommandSource(spec, jointDesc, implement)
    if jointDesc == nil then return nil end
    local control = implement ~= nil and implement.spec_attacherJointControl or nil
    if control ~= nil and control.jointDesc == jointDesc then
        -- Native manual input and set-point travel push this deadline ahead;
        -- automatic damping runs only after it has expired.
        return isRecentCommandTime(tonumber(control.nextHeightDampingUpdateTime)) and "jointControl" or nil
    end
    if jointDesc.isMoving == true then return "hitch" end
    local commands = spec.hydraulicJointCommandCache
    if implement ~= nil and commands ~= nil and isRecentCommandTime(commands[implement]) then
        return "hitch"
    end
    return nil
end

local function hasJointAlphaProgress(spec, key, value, nextMoveAlphaCache)
    local previous = (spec.hydraulicsMoveAlphaCache or {})[key]
    nextMoveAlphaCache[key] = value
    return previous ~= nil and value ~= nil
        and math.abs(value - previous) > ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.JOINT_ALPHA_EPSILON
end

-- Returns the command source of a confirmed joint stroke, or nil.
local function getMoveState(vehicle, moveKey, jointDesc, nextMoveAlphaCache, implement, manualDt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or jointDesc == nil then return nil end
    local moved = hasJointAlphaProgress(spec, moveKey, jointDesc.moveAlpha, nextMoveAlphaCache)
    local manual = ADS_Compat ~= nil and ADS_Compat.sampleManualLinkage ~= nil
        and ADS_Compat.sampleManualLinkage(vehicle, implement, jointDesc, spec.hydraulicsMoveAlphaCache,
            nextMoveAlphaCache, manualDt or ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE)
    -- Header tilt changes rotation offsets, not moveAlpha.
    local control = implement ~= nil and implement.spec_attacherJointControl or nil
    local tilt = control ~= nil and control.jointDesc == jointDesc and control.tiltController or nil
    if tilt ~= nil then
        moved = hasJointAlphaProgress(spec, moveKey .. ":tilt", tilt.moveAlpha, nextMoveAlphaCache) or moved
    end
    -- A command alone (including a blocked lowering request) is not a stroke.
    -- Hold drift is gravity/leakage rather than powered hitch movement.
    if not moved or jointDesc.ads_holdDriftForced == true then return nil end
    return getJointCommandSource(spec, jointDesc, implement) or (manual and "hitch" or nil), manual
end

-- ----------------------------------------------------------
--                   STROKE PLAUSIBILITY GUARD
-- ----------------------------------------------------------

local function logSuppressedStroke(spec, impl, durationMs)
    spec.hydraulicStrokeWarnings = spec.hydraulicStrokeWarnings or {}
    local key = tostring(impl.name) .. "|" .. tostring(impl.workSource)
    if spec.hydraulicStrokeWarnings[key] then return end
    spec.hydraulicStrokeWarnings[key] = true
    local message = string.format(
        "[ADS_VEHICLE_STATE] Hydraulic stroke on '%s' (source=%s) confirmed for %.0f s while driving; treated as passive motion. Please report this vehicle.",
        tostring(impl.name), tostring(impl.workSource), durationMs / 1000)
    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning("%s", message)
    else
        print(message)
    end
end

-- Real strokes end at their limits within seconds. A stroke that stays
-- confirmed while driving comes from a passive source the detectors above do
-- not know yet; it stops heating until the signal drops once.
local function isPlausibleStroke(spec, impl, object, previousStates, nextStates, speedKmh)
    local guard = ADS_Config.VEHICLE_STATE.HYDRAULIC_STROKE_GUARD or {}
    local maxDuration = math.max(tonumber(guard.MAX_CONTINUOUS_STROKE_MS) or 0, 0)
    local now = g_time or 0
    if maxDuration <= 0 or object == nil then return true end
    local state = previousStates[object] or {startTime = now}
    nextStates[object] = state
    if speedKmh < math.max(tonumber(guard.MIN_SPEED_KMH) or 0, 0) and not state.suppressed then
        state.startTime = now
    end
    local duration = now - state.startTime
    impl.strokeDurationMs = duration
    if not state.suppressed and duration > maxDuration then
        state.suppressed = true
        logSuppressedStroke(spec, impl, duration)
    end
    impl.isStrokeSuppressed = state.suppressed == true
    return not state.suppressed
end

local function sampleHydraulicAnimation(vehicle, key, animationName, value, previousSamples, nextSamples)
    local previous = previousSamples[key]
    local sameSource = previous ~= nil and previous.owner == vehicle
        and previous.animationName == animationName
    local sample = {owner = vehicle, animationName = animationName, value = value}
    nextSamples[key] = sample
    return sameSource and ((value ~= nil and previous.value ~= nil
        and math.abs(value - previous.value)
            > ADS_Config.VEHICLE_STATE.HYDRAULIC_TOOL_MOTION.ANIMATION_EPSILON)
        or hasRecentHydraulicMotion(previous)) or false
end

local function sampleHydraulicToolMotion(vehicle, previousSamples, nextSamples, toolScopes)
    local cylindered = vehicle.spec_cylindered
    if cylindered == nil then return false, false end
    local isMoving = false
    local isWorkEquipmentMoving = false
    for _, tool in ipairs(cylindered.movingTools or {}) do
        if isHydraulicActuator(tool) then
            local animationTime = tool.animName ~= nil and vehicle.getAnimationTime ~= nil
                and vehicle:getAnimationTime(tool.animName) or tool.curAnimTime
            -- Only the declared animation is sampled. Local rotations/translations
            -- can be changed by towing, terrain alignment or another mechanism.
            local moved = sampleHydraulicAnimation(vehicle, tool, tool.animName,
                tool.animName ~= nil and animationTime or nil, previousSamples, nextSamples)
            local previous = previousSamples[tool]
            if previous ~= nil and (previous.node ~= tool.node
                or previous.rotationAxis ~= tool.rotationAxis
                or previous.translationAxis ~= tool.translationAxis) then
                moved = false
            end
            local sample = nextSamples[tool]
            sample.isActuator = true
            sample.node = tool.node
            sample.rotationAxis = tool.rotationAxis
            sample.translationAxis = tool.translationAxis
            isMoving = moved or isMoving
            if moved and toolScopes ~= nil and toolScopes[tool] == "workEquipment" then
                isWorkEquipmentMoving = true
            end
        end
    end
    return isMoving, isWorkEquipmentMoving
end

local function getToolMotionFlags(vehicle, previousToolSamples, nextToolSamples, toolScopes)
    local isFoldMoving = false
    local fold = vehicle.spec_foldable
    if fold ~= nil then
        local changed = sampleHydraulicAnimation(vehicle, fold, nil, fold.foldAnimTime,
            previousToolSamples, nextToolSamples)
        local previous = previousToolSamples[fold]
        isFoldMoving = (changed and math.abs(fold.foldMoveDirection or 0) > 0.1)
            or hasRecentHydraulicMotion(previous)
        -- Also cover named folding animations driven directly by custom controls.
        for _, part in ipairs(fold.foldingParts or {}) do
            if part.animationName ~= nil and vehicle.getAnimationTime ~= nil then
                local moved = sampleHydraulicAnimation(vehicle, part, part.animationName,
                    vehicle:getAnimationTime(part.animationName), previousToolSamples, nextToolSamples)
                isFoldMoving = moved or isFoldMoving
            end
        end
    end

    local isPlowRotationMoving = false
    local part = vehicle.spec_plow ~= nil and vehicle.spec_plow.rotationPart or nil
    if part ~= nil and part.turnAnimation ~= nil and vehicle.getAnimationTime ~= nil then
        isPlowRotationMoving = sampleHydraulicAnimation(vehicle, part, part.turnAnimation,
            vehicle:getAnimationTime(part.turnAnimation), previousToolSamples, nextToolSamples)
    end
    local isCylinderedMoving, isWorkEquipmentMoving =
        sampleHydraulicToolMotion(vehicle, previousToolSamples, nextToolSamples, toolScopes)
    return isFoldMoving, isPlowRotationMoving, isCylinderedMoving, isWorkEquipmentMoving
end

local function updateImplementChainState(vehicle, manualDt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return 0
    end

    spec.liftedMass = 0
    spec.operatingMass = 0
    spec.isImplementLifted = false
    spec.isImplementOperating = false
    spec.isImplementLowered = false
    spec.isWorkEquipmentMoving = false

    local capabilities = spec.adsVehicleCapabilities
    local toolScopes = capabilities ~= nil and capabilities.hasWorkEquipment == true
        and ADS_VehicleProfile.getHydraulicToolScopes(vehicle) or nil
    local nextMoveAlphaCache = {}
    local previousToolSamples = spec.hydraulicToolMotionCache or {}
    local nextToolSamples = {}
    -- Command events arrive between snapshots; read them from the live cache.
    local previousJointCommands = spec.hydraulicJointCommandCache or {}
    spec.hydraulicJointCommandCache = previousJointCommands
    local nextJointCommands = {}
    local previousStrokeStates = spec.hydraulicStrokeStates or {}
    local nextStrokeStates = {}
    local implements = {}
    local implementObjects = {}
    local implementParents = {}
    local implementJointDescs = {}
    local visited = {}
    local maxConnectedPtoAngleDeg = 0
    local shaftActive, shaftAngle = false, 0
    local hasConnectedPto = false
    local isMotorStarted = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()

    local function updateConnectedPtoState(parentObj, childObj, jointDescIndex, isActive)
        if parentObj ~= nil and parentObj.getOutputPowerTakeOffsByJointDescIndex ~= nil and jointDescIndex ~= nil then
            local outputs = parentObj:getOutputPowerTakeOffsByJointDescIndex(jointDescIndex) or {}
            for _, output in ipairs(outputs) do
                if output ~= nil and output.connectedInput ~= nil then
                    hasConnectedPto = true

                    local inputPto = output.connectedInput
                    local outputNode = output.outputNode
                    local inputNode = inputPto ~= nil and inputPto.inputNode or nil

                    if isActive and outputNode ~= nil and inputNode ~= nil then
                        -- Match both ends of this connection. A running internal
                        -- drive and a different, parked implement do not qualify.
                        local drivesShaft = spec.externalPtoOutputs and spec.externalPtoOutputs[output]
                            and inputPto.connectedOutput == output and output.connectedVehicle == childObj
                        if drivesShaft then shaftActive = true end
                        local outDirX, outDirY, outDirZ = localDirectionToWorld(outputNode, 0, 0, 1)
                        local inDirX, inDirY, inDirZ = localDirectionToWorld(inputNode, 0, 0, 1)
                        local angleDeg = nil

                        outDirX, outDirY, outDirZ = MathUtil.vector3Normalize(outDirX, outDirY, outDirZ)
                        inDirX, inDirY, inDirZ = MathUtil.vector3Normalize(inDirX, inDirY, inDirZ)

                        local outLen = MathUtil.vector3Length(outDirX, outDirY, outDirZ)
                        local inLen = MathUtil.vector3Length(inDirX, inDirY, inDirZ)
                        if outLen > 0.0001 and inLen > 0.0001 then
                            local cosine = MathUtil.dotProduct(outDirX, outDirY, outDirZ, inDirX, inDirY, inDirZ)
                            angleDeg = math.deg(math.acos(math.abs(math.clamp(cosine, -1.0, 1.0))))
                        end

                        if angleDeg == nil then
                            local x1, y1, z1 = getWorldTranslation(outputNode)
                            local x2, y2, z2 = getWorldTranslation(inputNode)
                            local dx, dy, dz = x1 - x2, y1 - y2, z1 - z2
                            local length = MathUtil.vector3Length(dx, dy, dz)
                            if length > 0.0001 then
                                local length2D = MathUtil.vector2Length(dx, dz)
                                local cosine = math.clamp(length2D / length, -1.0, 1.0)
                                angleDeg = math.deg(math.acos(cosine))
                            end
                        end

                        if angleDeg ~= nil then
                            maxConnectedPtoAngleDeg = math.max(maxConnectedPtoAngleDeg, angleDeg)
                            if drivesShaft then shaftAngle = math.max(shaftAngle, angleDeg) end
                        end
                    end
                end
            end
        end
    end

    local function collectImplementState(vehicleObj, parentObj, jointDesc, jointDescIndex, isHead)
        if vehicleObj == nil or visited[vehicleObj] then
            return
        end

        visited[vehicleObj] = true
        local isPtoActive = isMotorStarted and getIsPtoConsumerActive(vehicleObj, vehicle) or false

        local moveSource, manualHitch
        if isHead then
            if vehicleObj.spec_attacherJoints ~= nil and vehicleObj.spec_attacherJoints.attacherJoints ~= nil then
                -- Same command rules as the attached rows (e.g. header damping).
                local attachedByJoint = {}
                for _, entry in pairs(attachedHydraulicObjects(vehicleObj)) do
                    if entry.jointDescIndex ~= nil then attachedByJoint[entry.jointDescIndex] = entry.object end
                end
                for index, headJointDesc in pairs(vehicleObj.spec_attacherJoints.attacherJoints) do
                    moveSource = getMoveState(vehicleObj, "__head:" .. tostring(index), headJointDesc,
                        nextMoveAlphaCache, attachedByJoint[index], manualDt) or moveSource
                end
            end
        else
            local moveKey = string.format("%s:%s", tostring(vehicleObj), tostring(jointDescIndex or -1))
            moveSource, manualHitch = getMoveState(vehicle, moveKey, jointDesc, nextMoveAlphaCache, vehicleObj, manualDt)
        end
        local isMoving = moveSource ~= nil
        local recentCommand = previousJointCommands[vehicleObj]
        if isRecentCommandTime(recentCommand) then
            nextJointCommands[vehicleObj] = recentCommand
        end

        local isFoldMoving, isPlowRotationMoving, isCylinderedMoving, isWorkEquipmentMoving = getToolMotionFlags(
            vehicleObj, previousToolSamples, nextToolSamples, isHead and toolScopes or nil)
        if isHead then
            spec.isWorkEquipmentMoving = isWorkEquipmentMoving
        end
        local isLowered = false

        if vehicleObj.getIsLowered ~= nil then
            isLowered = vehicleObj:getIsLowered(false)
        elseif jointDesc ~= nil then
            isLowered = jointDesc.moveDown == true
        end

        local supportWheelCount = getSupportWheelCount(vehicleObj)
        local hitchLoadShare, hitchLoadSource
        if not isHead then
            hitchLoadShare, hitchLoadSource = M.getHitchLoadShare(vehicleObj, jointDesc, supportWheelCount)
        end

        table.insert(implements, {
            name = vehicleObj.getFullName ~= nil and vehicleObj:getFullName() or tostring(vehicleObj.configFileName or vehicleObj.customEnvironment or "implement"),
            mass = vehicleObj.getTotalMass ~= nil and (vehicleObj:getTotalMass(true) or 0) or 0,
            jointTypeId = isHead and 0 or (jointDesc ~= nil and jointDesc.jointType or nil),
            isFrontHitch = parentObj == vehicle and jointDesc ~= nil and AttacherJoints ~= nil
                and jointDesc.jointType == AttacherJoints.JOINTTYPE_IMPLEMENT
                and not ADS_VehicleProfile.isRearHitchJoint(vehicle, jointDesc) or nil,
            isLowered = isLowered,
            supportWheelCount = supportWheelCount,
            hitchLoadShare = hitchLoadShare,
            hitchLoadSource = hitchLoadSource,
            isMoving = isMoving,
            moveSource = moveSource,
            manualHitch = manualHitch or nil,
            isFoldMoving = isFoldMoving,
            isPlowRotationMoving = isPlowRotationMoving,
            isCylinderedMoving = isCylinderedMoving,
            isHead = isHead == true
        })
        -- Kept outside the snapshot rows: those are printed by console commands.
        implementObjects[#implements] = vehicleObj
        implementParents[#implements] = parentObj
        implementJointDescs[#implements] = jointDesc

        local attachedImplements = vehicleObj.getAttachedImplements ~= nil and vehicleObj:getAttachedImplements() or nil
        if attachedImplements ~= nil then
            for _, implementData in pairs(attachedImplements) do
                local childObj = implementData ~= nil and implementData.object or nil
                if childObj ~= nil then
                    local childJointDesc = nil
                    if vehicleObj.spec_attacherJoints ~= nil and vehicleObj.spec_attacherJoints.attacherJoints ~= nil then
                        childJointDesc = vehicleObj.spec_attacherJoints.attacherJoints[implementData.jointDescIndex]
                    end
                    local childPtoActive = collectImplementState(childObj, vehicleObj, childJointDesc, implementData.jointDescIndex, false)
                    isPtoActive = isPtoActive or childPtoActive == true
                end
            end
        end
        if not isHead then
            updateConnectedPtoState(parentObj, vehicleObj, jointDescIndex, isPtoActive)
        end
        return isPtoActive
    end

    local isPtoActive = collectImplementState(vehicle, nil, nil, nil, true)
    local speedKmh = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0

    for index, impl in ipairs(implements) do
        local isTrailer = isTrailerJointType(impl.jointTypeId)
        if impl.isLowered then
            spec.isImplementLowered = true
        end
        if not impl.isHead and not isTrailer and not impl.isLowered
            and M.isRowHeldByHitch(impl, implementJointDescs[index]) then
            spec.liftedMass = spec.liftedMass + M.getRowHitchMass(impl)
            spec.isImplementLifted = true
        end
        local isJointStroke = impl.isMoving and not impl.isHead and not isTrailer
        local isCylinderStroke = impl.isCylinderedMoving and not impl.isHead
        -- The pump samples the JMZ hitch independently of this tool command.
        impl.workSource = (impl.manualHitch and isCylinderStroke and "cylinders")
            or (isJointStroke and impl.moveSource)
            or (impl.isFoldMoving and "fold")
            or (impl.isPlowRotationMoving and "plowRotation")
            or (isCylinderStroke and "cylinders")
            or nil
        if impl.workSource ~= nil and isPlausibleStroke(spec, impl, implementObjects[index],
                previousStrokeStates, nextStrokeStates, speedKmh) then
            spec.isImplementOperating  = true
            -- Trailer hydraulics can be active without lifting the trailer's
            -- entire chassis and cargo, even when wheel contact is lost.
            if not impl.isHead and not isTrailer then
                spec.operatingMass = spec.operatingMass + M.getRowHitchMass(impl)
            end
        end
    end

    spec.hydraulicsMoveAlphaCache = nextMoveAlphaCache
    spec.hydraulicToolMotionCache = nextToolSamples
    spec.hydraulicJointCommandCache = nextJointCommands
    spec.hydraulicStrokeStates = nextStrokeStates
    spec.maxConnectedPtoAngleDeg = maxConnectedPtoAngleDeg
    spec.hasConnectedPto = hasConnectedPto
    spec.isPtoShaftActive = shaftActive
    spec.ptoShaftAngleDeg = shaftAngle
    spec.isPtoActive = isPtoActive
    spec.implements = implements
    -- Parallel to spec.implements: object, its parent and the parent's joint,
    -- read by ADS_Hydraulic between snapshots.
    spec.implementObjects = implementObjects
    spec.implementParents = implementParents
    spec.implementJointDescs = implementJointDescs
end

-- ==========================================================
--                     HARVEST ACTIVITY
-- ==========================================================

local function isRecentHarvestEvent(timestamp, now, window)
    return timestamp ~= nil and now ~= nil and timestamp >= 0
        and now >= timestamp and now - timestamp <= window
end

-- The producer calls this after native admission. Undo only the ADS loss
-- multiplier in the reference volume so native crop and weather factors are shared.
function M.recordHarvestThroughput(state, inputFruitType, outputFillType, acceptedLiters, yieldRatio)
    local now = g_currentMission ~= nil and g_currentMission.time or nil
    if now == nil then return end

    local config = ADS_Config.VEHICLE_STATE.HARVEST_THROUGHPUT
    local window = state.throughputWindow
    if window ~= nil and (window.inputFruitType ~= inputFruitType or window.outputFillType ~= outputFillType
        or not isRecentHarvestEvent(window.lastTime, now, config.INACTIVITY_MS)) then
        window.lastTime = nil
    end
    if type(acceptedLiters) ~= "number" or not (acceptedLiters > 0 and acceptedLiters < math.huge)
        or yieldRatio <= 0 then return end

    if window == nil or window.lastTime == nil then
        local manager = g_fillTypeManager
        local fillType = manager ~= nil and manager.getFillTypeByIndex ~= nil
            and manager:getFillTypeByIndex(outputFillType) or nil
        if fillType == nil or type(fillType.massPerLiter) ~= "number"
            or not (fillType.massPerLiter > 0 and fillType.massPerLiter < math.huge) then return end
        if window == nil then
            window = {starts = {}, ends = {}, actual = {}, potential = {}}
            state.throughputWindow = window
        end
        window.inputFruitType, window.outputFillType = inputFruitType, outputFillType
        window.massPerLiter = fillType.massPerLiter -- Native fill-type density is tonnes per litre.
        window.startedAt, window.sampleTime, window.lastTime = now, now, now
        window.pendingActual, window.pendingPotential = 0, 0
        window.cursor, window.count = 0, 0
        window.capacity = math.ceil(config.WINDOW_MS / ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO) + 2
    end

    -- The first frame supplies an origin, without an observed interval for its volume.
    if now > window.startedAt then
        window.pendingActual = window.pendingActual + acceptedLiters
        window.pendingPotential = window.pendingPotential + acceptedLiters / yieldRatio
        window.lastTime = now
    end
end

local function updateHarvestThroughput(state, active, now)
    local window = state.throughputWindow
    if window == nil then return end

    local config = ADS_Config.VEHICLE_STATE.HARVEST_THROUGHPUT
    if not active or not isRecentHarvestEvent(window.lastTime, now, config.INACTIVITY_MS) then
        window.lastTime = nil
        state.throughputTph, state.harvestEfficiency, state.lossStage = 0, 0, 0
        return
    end

    -- At most one bucket per snapshot interval. All per-frame intake shares it.
    if window.lastTime - window.sampleTime >= ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO then
        local index = window.cursor % window.capacity + 1
        window.starts[index], window.ends[index] = window.sampleTime, window.lastTime
        window.actual[index], window.potential[index] = window.pendingActual, window.pendingPotential
        window.cursor, window.count = index, math.min(window.count + 1, window.capacity)
        window.sampleTime = window.lastTime
        window.pendingActual, window.pendingPotential = 0, 0
    end

    local cutoff = math.max(window.startedAt, window.sampleTime - config.WINDOW_MS)
    local elapsed = window.sampleTime - cutoff
    if elapsed < config.MIN_SAMPLE_MS then
        state.throughputTph, state.harvestEfficiency, state.lossStage = 0, 0, 0
        return
    end

    local actual, potential = 0, 0
    for offset = 0, window.count - 1 do
        local index = (window.cursor - offset - 1) % window.capacity + 1
        local ending = window.ends[index]
        if ending <= cutoff then break end
        local starting = window.starts[index]
        local fraction = (ending - math.max(starting, cutoff)) / (ending - starting)
        actual = actual + window.actual[index] * fraction
        potential = potential + window.potential[index] * fraction
    end

    local tenths = math.min(math.floor(actual * window.massPerLiter * 36000000 / elapsed + 0.5), 65535)
    if tenths == 0 or potential <= 0 then
        state.throughputTph, state.harvestEfficiency, state.lossStage = 0, 0, 0
        return
    end

    local efficiency = math.clamp(actual / potential, 0, 1)
    -- Compare before instrument rounding. Tolerate arithmetic error at each boundary.
    local stage = 0
    if efficiency < 1 - config.CRITICAL_LOSS - 1e-9 then
        stage = 2
    elseif efficiency <= 1 - config.WARNING_LOSS + 1e-9 then
        stage = 1
    end
    state.throughputTph = tenths / 10
    state.harvestEfficiency = math.floor(efficiency * 1000 + 0.5) / 1000
    state.lossStage = stage
end

-- Ignore secondary tanks (e.g. additives) when sampling crop discharge.
local function isMainHarvestOutlet(vehicle, node)
    local index = vehicle.spec_combine and vehicle.spec_combine.fillUnitIndex
    return index == nil or node == nil or node.fillUnitIndex == nil or node.fillUnitIndex == index
end

local function hasMeasuredHarvestOutflow(profile)
    return profile.hasFiniteHopper and profile.id ~= "forage"
        and (profile.unloading == "auger" or profile.unloading == "conveyor")
end

local function recordHarvestRate(sample, amount, now)
    sample = sample or {}
    local activityWindow = math.max(ADS_Config.VEHICLE_STATE.HARVEST_ACTIVITY_WINDOW_MS, ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO)
    if not isRecentHarvestEvent(sample.lastTime, now, activityWindow) then
        -- The first event has no observed preceding interval.
        sample.startedAt, sample.originTime, sample.amount, sample.value = now, now, 0, nil
    elseif now > sample.originTime then
        sample.amount = sample.amount + amount
    end
    sample.lastTime = now
    return sample
end

local function getHarvestRate(sample, duration, scale, maxTenths)
    if sample == nil then return nil end
    local elapsed = sample.lastTime - sample.startedAt
    if elapsed >= duration then
        local tenths = math.min(math.floor(sample.amount * scale * 10 / elapsed + 0.5), maxTenths)
        sample.value, sample.startedAt, sample.amount = tenths / 10, sample.lastTime, 0
    end
    return sample.value
end

function M.recordHarvestArea(state, hectares)
    local now = g_currentMission ~= nil and g_currentMission.time or nil
    if now == nil then return end
    if hectares ~= nil and hectares > 0 and hectares < math.huge then
        state.areaSample = recordHarvestRate(state.areaSample, hectares, now)
    else
        -- Native pickup counts litres, with no mapped area to attach to them.
        state.areaSample = nil
    end
end

local function getHarvestReductionStage(loss, warning, critical)
    if loss >= critical then return 2 end
    return loss >= warning and 1 or 0
end

-- This hook only records an actual transfer. The native dischargedLiters
-- field can retain a previous value after unloading stops; an open pipe or
-- an enabled discharge node does not prove that material is moving.
function M.discharge(self, superFunc, dischargeNode, emptyLiters)
    local dischargedLiters, minDropReached, hasMinDropFillLevel = superFunc(self, dischargeNode, emptyLiters)
    local spec = self.spec_AdvancedDamageSystem
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    local profile = capabilities ~= nil and capabilities.harvestProfile or nil
    if self.isServer and profile ~= nil and isMainHarvestOutlet(self, dischargeNode) and not self:getIsADSExcluded() then
        local transferred = math.abs(tonumber(dischargedLiters) or 0)
        local state = spec.harvestState
        if state ~= nil and transferred > 0 and transferred < math.huge then
            local now = g_currentMission ~= nil and g_currentMission.time or nil
            state.lastDischargeTime = now
            if now ~= nil and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] ~= nil and hasMeasuredHarvestOutflow(profile) then
                state.unloadingSample = recordHarvestRate(state.unloadingSample, transferred, now)
            end
        end
    end
    return dischargedLiters, minDropReached, hasMinDropFillLevel
end

local function updateHarvestState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.harvestState
    local capabilities = spec.adsVehicleCapabilities
    local profile = capabilities ~= nil and capabilities.harvestProfile or nil
    state.isDriveActive, state.isProcessing, state.isUnloading = false, false, false
    state.isUnloadingActive, state.isModuleFormingActive = false, false
    state.cropLoad, state.groundWetness = 0, 0
    state.areaHaH, state.workSpeedStage = 0, 0
    state.unloadingLps, state.unloadingStage, state.unloadingCycle = nil, 0, false
    state.isCompacting = false
    spec.isHarvesting = false
    if profile == nil then
        state.lastDischargeTime, state.areaSample, state.unloadingSample = nil, nil, nil
        updateHarvestThroughput(state, false)
        return
    end

    local now = g_currentMission ~= nil and g_currentMission.time or nil
    local window = math.max(tonumber(ADS_Config.VEHICLE_STATE.HARVEST_ACTIVITY_WINDOW_MS) or 500,
        ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO)
    state.isDriveActive = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
        and vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() == true
    -- Combine records accepted crop input independently of cutter type, speed,
    -- field membership and simultaneous unloading. Tank growth is not input.
    local combine = vehicle.spec_combine
    state.isProcessing = state.isDriveActive and combine ~= nil
        and isRecentHarvestEvent(combine.lastCuttersAreaTime, now, window)
    spec.isHarvesting = state.isProcessing
    local hasProcessingReadings = ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] ~= nil
    updateHarvestThroughput(state, state.isDriveActive and hasProcessingReadings, now)
    if state.isProcessing then
        -- Native load is ordinary cutter coverage/speed, not an overload signal.
        local load = vehicle.getCombineLoadPercentage and vehicle:getCombineLoadPercentage()
        state.cropLoad = load and AdvancedDamageSystem.sanitizeNumber(load, 0, 0, 1) or nil
        local weather = g_currentMission ~= nil and g_currentMission.environment ~= nil
            and g_currentMission.environment.weather or nil
        -- Vanilla exposes ground wetness, used here as a crop-moisture proxy.
        state.groundWetness = math.clamp(tonumber(weather ~= nil and weather.getGroundWetness ~= nil
            and weather:getGroundWetness() or 0) or 0, 0, 1)
    end

    if profile.unloading == "module" then
        local baler = vehicle.spec_baler
        if baler ~= nil then
            state.isCompacting = baler.compactingAnimation ~= nil and vehicle.getIsAnimationPlaying ~= nil
                and vehicle:getIsAnimationPlaying(baler.compactingAnimation)
            state.isModuleFormingActive = state.isDriveActive or state.isCompacting
                or (baler.buffer ~= nil and baler.buffer.unloadingStarted == true)
            -- An open, stationary chamber is not an unloading operation.
            state.isUnloading = baler.isBaleUnloading == true or baler.platformDropInProgress == true
                or (Baler ~= nil and Baler.UNLOADING_OPENING ~= nil
                    and baler.unloadingState == Baler.UNLOADING_OPENING)
                or (Baler ~= nil and Baler.UNLOADING_CLOSING ~= nil
                    and baler.unloadingState == Baler.UNLOADING_CLOSING)
            state.isUnloadingActive = state.isUnloading
        end
    elseif profile.unloading == "tipper" then
        state.isUnloading = isRecentHarvestEvent(state.lastDischargeTime, now, window)
        -- Commanded movement includes empty and fault-blocked tipping. A stationary
        -- raised hopper and gravity discharge do not engage the hydraulic mechanism.
        for name in pairs(profile.tipperAnimations or {}) do
            if vehicle.getIsAnimationPlaying ~= nil and vehicle:getIsAnimationPlaying(name) then
                state.isUnloadingActive = true
                break
            end
        end
    elseif profile.unloading ~= "none" then
        state.isUnloading = isRecentHarvestEvent(state.lastDischargeTime, now, window)
        local dischargeable = vehicle.spec_dischargeable
        -- Discharge state drives the native mechanism animations. Opening the
        -- pipe alone does not engage it; an enabled mechanism remains active
        -- even if material cannot currently reach a target.
        state.isUnloadingActive = dischargeable ~= nil and Dischargeable ~= nil
            and Dischargeable.DISCHARGE_STATE_OFF ~= nil
            and dischargeable.currentDischargeState ~= nil
            and dischargeable.currentDischargeState ~= Dischargeable.DISCHARGE_STATE_OFF
            and isMainHarvestOutlet(vehicle, vehicle.getCurrentDischargeNode and vehicle:getCurrentDischargeNode())
    end

    if not hasProcessingReadings then return end
    local config = ADS_Config.VEHICLE_STATE.HARVEST_READINGS
    local performance = ADS_VehiclePerformance
    if state.isProcessing then
        local measured = state.areaSample
        if measured ~= nil then
            state.areaHaH = getHarvestRate(measured, config.AREA_SAMPLE_MS, 3600000, 65534) or 0
        else
            state.areaHaH = nil
        end
        state.workSpeedStage = getHarvestReductionStage(performance.getHarvestWorkSpeedLoss(vehicle),
            config.WORK_SPEED_WARNING_LOSS, config.WORK_SPEED_CRITICAL_LOSS)
    else
        state.areaSample = nil
    end

    local mechanism = profile.unloading
    local activeReduction = false
    local blocked = false
    if hasMeasuredHarvestOutflow(profile) then
        -- Recheck on the same revision that invalidates the resolved effects.
        -- Even a parked machine can enter or leave a terminal fault after service.
        if state.outletFaultRevision ~= spec.effectRevision or state.outletFaultProfile ~= profile then
            state.outletFaultRevision, state.outletFaultProfile = spec.effectRevision, profile
            state.outletBlocked = performance.isHarvestUnloadingBlocked(vehicle, mechanism)
        end
        blocked = state.outletBlocked
        if blocked then
            state.unloadingSample, state.unloadingLps, state.unloadingStage = nil, 0, 2
        elseif state.isUnloading then
            state.unloadingLps = getHarvestRate(state.unloadingSample, config.UNLOADING_SAMPLE_MS, 1000, 65535)
            activeReduction = state.unloadingSample ~= nil
        else
            state.unloadingSample = nil
        end
    elseif not profile.isDirectDischarge and (mechanism == "tipper" or mechanism == "module") then
        state.unloadingCycle = state.isUnloadingActive or state.isUnloading
        -- Gravity flow alone does not use a tipper ram.
        activeReduction = state.isUnloadingActive == true
        blocked = activeReduction and performance.isHarvestUnloadingBlocked(vehicle, mechanism)
    end
    if activeReduction then
        local loss = blocked and 1 or -performance.getHarvestUnloadingSpeedModifier(vehicle, mechanism)
        state.unloadingStage = getHarvestReductionStage(loss, config.UNLOADING_WARNING_LOSS, config.UNLOADING_CRITICAL_LOSS)
    end
end

-- ==========================================================
--                     CLOGGING SOURCES
-- ==========================================================

-- What the air around the machine carries, independent of how much air the
-- engine or the fan draws through it. Three indices (1.0 ~ ordinary field
-- work): DUST from the wheels' surface and dusty work, killed by moisture;
-- DEBRIS from crop and grass work, barely affected by moisture; MUD thrown up
-- from wet ground. The indices ease toward their targets so dust lingers
-- after the implement is raised. Consumed by ADS_Consumables for radiator,
-- air-intake and air-filter clogging. Transient server state, no save or network payload.

local function createCloggingSourcesState()
    return {
        dust = 0, debris = 0, mud = 0,
        targetDust = 0, targetDebris = 0, targetMud = 0,
        speed = 0, speedFactor = 0,
        surface = {id = "none", dust = 0, mud = 0, groundedWheels = 0, wheelCount = 0, snowShare = 0, counts = {}},
        work = {dust = 0, debris = 0, dustKind = nil, debrisKind = nil, dustSource = nil, debrisSource = nil,
            crop = nil, cropClass = nil, entries = {}},
        weather = {wetness = 0, rain = 0, temperature = nil, hoursSinceRain = nil, wetnessFactor = 1,
            rainFactor = 1, droughtFactor = 1, heatFactor = 1, dryness = 1, debrisWetFactor = 1, mudWetFactor = 0}
    }
end

local fieldGroundSurfaces = nil

-- Native FieldGroundType values resolved once by name; unknown names are skipped.
local function getFieldGroundSurfaces()
    if fieldGroundSurfaces == nil then
        fieldGroundSurfaces = {}
        if FieldGroundType ~= nil then
            for name, surfaceId in pairs(ADS_Config.VEHICLE_STATE.CLOGGING_SOURCES.FIELD_GROUND_TYPES) do
                local value = FieldGroundType[name]
                if value ~= nil then
                    fieldGroundSurfaces[value] = surfaceId
                end
            end
        end
    end
    return fieldGroundSurfaces
end

-- Surface under one wheel from the native contact data of WheelPhysics.
local function getWheelSurface(wheel, config)
    local physics = wheel ~= nil and wheel.physics or nil
    if physics == nil or WheelContactType == nil then
        return nil
    end
    local contact = physics.contact
    if contact == nil or contact == WheelContactType.NONE then
        return nil
    end
    if physics.hasSnowContact == true then
        return "snow"
    end
    if contact == WheelContactType.GROUND_HEIGHT then
        return "heap"
    end
    if contact == WheelContactType.OBJECT then
        return "paved"
    end
    if contact ~= WheelContactType.GROUND then
        return nil
    end
    if FieldGroundType ~= nil and physics.densityType ~= nil and physics.densityType ~= FieldGroundType.NONE then
        return getFieldGroundSurfaces()[physics.densityType] or config.DEFAULT_FIELD_SURFACE
    end

    -- Off-field terrain: the terrain layer's softness, as WheelsUtil.getGroundType.
    local x, y, z = physics.lastContactX, physics.lastContactY, physics.lastContactZ
    if x == nil and wheel.driveNode ~= nil then
        x, y, z = getWorldTranslation(wheel.driveNode)
    end
    if x == nil or g_terrainNode == nil or getTerrainAttributesAtWorldPos == nil then
        return "hardTerrain"
    end
    local _, _, _, depth = getTerrainAttributesAtWorldPos(g_terrainNode, x, y, z, true, true, true, true, false)
    depth = tonumber(depth) or 0
    if depth < config.TERRAIN_PAVED_MAX_DEPTH then
        return "paved"
    elseif depth > config.TERRAIN_SOFT_MIN_DEPTH then
        return "softTerrain"
    end
    return "hardTerrain"
end

local function updateCloggingSurface(vehicle, surface, config)
    local counts = surface.counts
    for key in pairs(counts) do
        counts[key] = nil
    end
    local wheels = vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels or nil
    local wheelCount, grounded, dustSum, mudSum = 0, 0, 0, 0
    for _, wheel in ipairs(wheels or {}) do
        wheelCount = wheelCount + 1
        local surfaceId = getWheelSurface(wheel, config)
        local values = surfaceId ~= nil and config.SURFACES[surfaceId] or nil
        if values ~= nil then
            grounded = grounded + 1
            counts[surfaceId] = (counts[surfaceId] or 0) + 1
            dustSum = dustSum + values.DUST
            mudSum = mudSum + values.MUD
        end
    end

    -- Machines without wheel data fall back to the field flag.
    if wheelCount == 0 then
        local fallbackId = vehicle.getIsOnField ~= nil and vehicle:getIsOnField() and config.DEFAULT_FIELD_SURFACE or "paved"
        local values = config.SURFACES[fallbackId]
        counts[fallbackId] = 1
        grounded, dustSum, mudSum = 1, values.DUST, values.MUD
    end

    local dominantId, dominantCount = "none", 0
    for surfaceId, count in pairs(counts) do
        if count > dominantCount then
            dominantId, dominantCount = surfaceId, count
        end
    end
    surface.id = dominantId
    surface.wheelCount = wheelCount
    surface.groundedWheels = grounded
    surface.dust = grounded > 0 and dustSum / grounded or 0
    surface.mud = grounded > 0 and mudSum / grounded or 0
    surface.snowShare = grounded > 0 and (counts.snow or 0) / grounded or 0
end

local function getHarvestCrop(object, config)
    local combine = object ~= nil and object.spec_combine or nil
    local fruitIndex = combine ~= nil and combine.lastValidInputFruitType or nil
    local fruitType = fruitIndex ~= nil and g_fruitTypeManager ~= nil
        and g_fruitTypeManager:getFruitTypeByIndex(fruitIndex) or nil
    local name = fruitType ~= nil and fruitType.name or nil
    local cropClass = name ~= nil and config.FRUIT_CLASSES[name] or nil
    if config.CROPS[cropClass or ""] == nil then
        cropClass = config.DEFAULT_CROP
    end
    return name, cropClass
end

local function getImplementName(object, row)
    -- The chain was sampled in this same update. Only its fallback for a
    -- mod object without a filename can differ from the work source label.
    if row ~= nil and (object.configFileName or not object.customEnvironment) then
        return row.name
    end
    return object.getFullName ~= nil and object:getFullName() or tostring(object.configFileName or "implement")
end

local function isImplementWorking(object)
    if object.spec_turnOnVehicle ~= nil and object.getIsTurnedOn ~= nil and not object:getIsTurnedOn() then
        return false
    end
    if object.getIsLowered ~= nil and not object:getIsLowered(true) then
        return false
    end
    return true
end

local function addWorkKind(work, config, kind, sourceName, object)
    local values = config.WORK[kind]
    if values == nil then
        return
    end
    local dust, debris = values.DUST, values.DEBRIS
    local crop, cropClass = nil, nil
    if kind == "harvest" then
        crop, cropClass = getHarvestCrop(object, config)
        local cropValues = config.CROPS[cropClass]
        dust, debris = dust * cropValues.DUST, debris * cropValues.DEBRIS
        work.crop, work.cropClass = crop, cropClass
    end
    table.insert(work.entries, {name = sourceName, kind = kind, crop = crop, dust = dust, debris = debris})
    if dust > work.dust then
        work.dust, work.dustKind, work.dustSource = dust, kind, sourceName
    end
    if debris > work.debris then
        work.debris, work.debrisKind, work.debrisSource = debris, kind, sourceName
    end
end

local function updateCloggingWork(vehicle, spec, work, config, speed)
    work.dust, work.debris = 0, 0
    work.dustKind, work.debrisKind, work.dustSource, work.debrisSource = nil, nil, nil, nil
    work.crop, work.cropClass = nil, nil
    local entries = work.entries
    for index = #entries, 1, -1 do
        entries[index] = nil
    end
    if speed < config.WORK_MIN_SPEED then
        return
    end

    local now = g_time or 0
    -- Index 1 is the vehicle itself (cached by updateImplementChainState).
    for index, object in ipairs(spec.implementObjects or {}) do
        local name = getImplementName(object, spec.implements[index])
        local isHead = index == 1
        -- Sprayers and spreaders, towed or self-propelled: native spray time.
        local sprayer = object.spec_sprayer
        local params = sprayer ~= nil and sprayer.workAreaParameters or nil
        local sprayTime = params ~= nil and tonumber(params.lastSprayTime) or nil
        if sprayTime ~= nil and now - sprayTime <= config.SPRAY_ACTIVITY_WINDOW_MS then
            local fillTypeName = params.sprayFillType ~= nil and g_fillTypeManager ~= nil
                and g_fillTypeManager:getFillTypeNameByIndex(params.sprayFillType) or nil
            addWorkKind(work, config, config.SPRAY_FILL_TYPES[fillTypeName or ""] or "spraying", name, object)
        end
        -- Self-propelled harvesters use the native crop input (updateHarvestState).
        if isHead and spec.isHarvesting == true then
            addWorkKind(work, config, "harvest", name, object)
        end
        -- A self-propelled machine (mower, wood harvester) counts only when switched on.
        local isWorking
        if isHead then
            isWorking = object.spec_turnOnVehicle ~= nil and object.getIsTurnedOn ~= nil and object:getIsTurnedOn()
        else
            isWorking = isImplementWorking(object)
        end
        if isWorking then
            local onField = nil
            for _, rule in ipairs(config.WORK_SPECIALIZATIONS) do
                if object[rule.spec] ~= nil and not (isHead and rule.kind == "harvest") then
                    if rule.fieldOnly == true then
                        if onField == nil then
                            onField = (object.getIsOnField ~= nil and object:getIsOnField() == true)
                                or (vehicle.getIsOnField ~= nil and vehicle:getIsOnField() == true)
                        end
                        if onField then
                            addWorkKind(work, config, rule.kind, name, object)
                        end
                    else
                        addWorkKind(work, config, rule.kind, name, object)
                    end
                end
            end
        end
    end
end

local function updateCloggingWeather(weatherState, config)
    local weatherConfig = config.WEATHER
    local weather = g_currentMission ~= nil and g_currentMission.environment ~= nil
        and g_currentMission.environment.weather or nil
    local wetness = math.clamp(tonumber(weather ~= nil and weather.getGroundWetness ~= nil
        and weather:getGroundWetness() or 0) or 0, 0, 1)
    local rain = math.clamp(tonumber(weather ~= nil and weather.getRainFallScale ~= nil
        and weather:getRainFallScale() or 0) or 0, 0, 1)
    local temperature = weather ~= nil and weather.getCurrentTemperature ~= nil
        and tonumber(weather:getCurrentTemperature()) or nil
    -- Native value in minutes (Washable compares it with 30).
    local minutesSinceRain = weather ~= nil and weather.getTimeSinceLastRain ~= nil
        and tonumber(weather:getTimeSinceLastRain()) or nil

    weatherState.wetness = wetness
    weatherState.rain = rain
    weatherState.temperature = temperature
    weatherState.hoursSinceRain = minutesSinceRain ~= nil and minutesSinceRain / 60 or nil
    weatherState.wetnessFactor = (1 - wetness) ^ weatherConfig.DUST_WETNESS_EXPONENT
    weatherState.rainFactor = (rain > weatherConfig.RAIN_MIN_SCALE and (temperature == nil or temperature > 0))
        and weatherConfig.RAIN_DUST_FACTOR or 1
    local droughtShare = weatherState.hoursSinceRain ~= nil
        and math.clamp(weatherState.hoursSinceRain / weatherConfig.DROUGHT_FULL_HOURS, 0, 1) or 0
    weatherState.droughtFactor = 1 + (weatherConfig.DROUGHT_MAX_FACTOR - 1) * droughtShare
    local heatShare = temperature ~= nil and math.clamp((temperature - weatherConfig.HEAT_START)
        / math.max(weatherConfig.HEAT_FULL - weatherConfig.HEAT_START, 0.001), 0, 1) or 0
    weatherState.heatFactor = 1 + (weatherConfig.HEAT_MAX_FACTOR - 1) * heatShare
    weatherState.dryness = weatherState.wetnessFactor * weatherState.rainFactor
        * weatherState.droughtFactor * weatherState.heatFactor
    weatherState.debrisWetFactor = 1 - weatherConfig.DEBRIS_WETNESS_INFLUENCE * wetness
    weatherState.mudWetFactor = wetness ^ weatherConfig.MUD_WETNESS_EXPONENT
end

local function easeCloggingIndex(current, target, dt, config)
    local timeConstant = target > current and config.RISE_TIME_MS or config.FALL_TIME_MS
    if timeConstant <= 0 then
        return target
    end
    return current + (target - current) * (1 - math.exp(-dt / timeConstant))
end

local function updateCloggingSources(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local config = ADS_Config.VEHICLE_STATE.CLOGGING_SOURCES
    spec.cloggingSources = spec.cloggingSources or createCloggingSourcesState()
    local state = spec.cloggingSources

    local speed = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    local isMoving = speed >= config.MIN_MOVING_SPEED
    state.speed = speed
    state.speedFactor = isMoving and math.clamp(speed / config.SPEED_REFERENCE, 0, config.SPEED_FACTOR_MAX) or 0
    -- A parked machine keeps its last surface; it raises nothing from it.
    if isMoving or state.surface.groundedWheels == 0 then
        updateCloggingSurface(vehicle, state.surface, config)
    end
    updateCloggingWork(vehicle, spec, state.work, config, speed)
    updateCloggingWeather(state.weather, config)

    local surface, work, weather = state.surface, state.work, state.weather
    local maxIndex = tonumber(config.MAX_INDEX) or 3.0
    state.targetDust = math.min((surface.dust * state.speedFactor + work.dust) * weather.dryness, maxIndex)
    state.targetDebris = math.min(work.debris * weather.debrisWetFactor, maxIndex)
    state.targetMud = math.min(surface.mud * state.speedFactor * weather.mudWetFactor, maxIndex)

    state.dust = easeCloggingIndex(state.dust, state.targetDust, dt, config)
    state.debris = easeCloggingIndex(state.debris, state.targetDebris, dt, config)
    state.mud = easeCloggingIndex(state.mud, state.targetMud, dt, config)
end

-- ==========================================================
--                        CHASSIS STATE
-- ==========================================================

local function updateChassisVibState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local vibState = spec.chassisVibState
    if vibState == nil then
        vibState = createChassisVibrationState()
        spec.chassisVibState = vibState
    end

    local prevSuspension = vibState.prevSuspension or {}
    vibState.prevSuspension = prevSuspension

    local speed = tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0
    local vibRaw = 0
    local vibWheelCount = 0
    local vibAvgDensityType = 0
    local vibSpeedFactor = 0
    local vibFieldMultiplier = 1
    local vibrationConfig = ADS_Config.FACTORS.VIBRATION
    local minimumSpeed = math.max(tonumber(vibrationConfig.MINIMUM_SPEED) or 0.003, 0)
    local fullEffectSpeed = math.max(
        tonumber(vibrationConfig.FULL_EFFECT_SPEED) or 50.0,
        minimumSpeed + 0.001
    )
    local suspensionDeltaCap = math.max(
        tonumber(vibrationConfig.SUSPENSION_DELTA_CAP) or 3.0,
        0
    )

    if speed > minimumSpeed and vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        local sumSuspNorm = 0
        local countSuspNorm = 0
        local sumDensityType = 0
        local countDensityType = 0

        for wheelIndex, wheel in ipairs(vehicle.spec_wheels.wheels) do
            local runtimeWheel = wheel.physics or wheel
            local netInfo = runtimeWheel.netInfo or wheel.netInfo
            local suspTravel = tonumber(runtimeWheel.suspTravel or wheel.suspTravel) or 0
            local suspLength = tonumber((netInfo and netInfo.suspensionLength) or runtimeWheel.suspensionLength or wheel.suspensionLength) or 0
            local prevSuspLength = tonumber(prevSuspension[wheelIndex]) or suspLength
            local suspDelta = math.abs(suspLength - prevSuspLength)
            prevSuspension[wheelIndex] = suspLength

            local suspNorm = 0
            if suspTravel > 0.0001 then
                suspNorm = math.min(suspDelta / suspTravel, suspensionDeltaCap)
            end

            local hasGroundContact = false
            if wheel.physics ~= nil and wheel.physics.hasGroundContact ~= nil then
                hasGroundContact = wheel.physics.hasGroundContact == true
            elseif runtimeWheel.hasGroundContact ~= nil then
                hasGroundContact = runtimeWheel.hasGroundContact == true
            elseif wheel.hasGroundContact ~= nil then
                hasGroundContact = wheel.hasGroundContact == true
            end

            local densityType = tonumber(runtimeWheel.densityType or wheel.densityType) or -1

            if hasGroundContact then
                sumSuspNorm = sumSuspNorm + suspNorm
                countSuspNorm = countSuspNorm + 1
                if densityType >= 0 then
                    sumDensityType = sumDensityType + densityType
                    countDensityType = countDensityType + 1
                end
            end
        end

        vibRaw = countSuspNorm > 0 and (sumSuspNorm / countSuspNorm) or 0
        vibWheelCount = countSuspNorm
        vibAvgDensityType = countDensityType > 0 and (sumDensityType / countDensityType) or 0
        vibSpeedFactor = math.clamp(speed, 0.0, fullEffectSpeed) / fullEffectSpeed
        if vehicle.getIsOnField ~= nil and vehicle:getIsOnField() then
            vibFieldMultiplier = tonumber(vibrationConfig.FIELD_MULTIPLIER) or 2.0
        end
    end

    local vibSignal = vibRaw * vibSpeedFactor
    local smoothingTimeMs = math.max(tonumber(vibrationConfig.SMOOTHING_TIME_MS) or 300.0, 0)
    local alpha = dt / (smoothingTimeMs + dt)

    vibState.raw = vibRaw
    vibState.signal = vibSignal
    vibState.wheelCount = vibWheelCount
    vibState.speedFactor = vibSpeedFactor
    vibState.avgDensityType = vibAvgDensityType
    vibState.fieldMultiplier = vibFieldMultiplier
    vibState.smoothed = vibState.smoothed + (vibSignal - vibState.smoothed) * alpha
end

local function updateChassisSteeringState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local steerState = spec.chassisSteerState
    if steerState == nil then
        steerState = createChassisSteeringState()
        spec.chassisSteerState = steerState
    end

    local speed = tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0
    local C = ADS_Config.FACTORS.STEERING_LOAD
    local steerSpeedThreshold = tonumber(C.SPEED_THRESHOLD) or 4.0
    local steeringPosition = 0

    if vehicle.spec_wheels ~= nil and vehicle.spec_wheels.rotatedTime ~= nil then
        steeringPosition = tonumber(vehicle.spec_wheels.rotatedTime) or 0
    elseif vehicle.getSteeringDirection ~= nil then
        steeringPosition = tonumber(vehicle:getSteeringDirection()) or 0
    end

    local prevSteeringPosition = tonumber(steerState.prevPosition)
    local steerDeltaRate = 0
    local steerRateFactor = 0
    if prevSteeringPosition ~= nil then
        local dtSeconds = math.max((tonumber(dt) or 0) / 1000, 0.001)
        local steerDelta = math.abs(steeringPosition - prevSteeringPosition)
        steerDeltaRate = steerDelta / dtSeconds

        local rateDeadzone = math.max(tonumber(C.RATE_DEADZONE) or 0.02, 0)
        local fullRate = math.max(tonumber(C.RATE_FULL_EFFECT) or 0.60, rateDeadzone + 0.0001)
        local normalizedRate = math.clamp((steerDeltaRate - rateDeadzone) / math.max(fullRate - rateDeadzone, 0.0001), 0, 1)
        steerRateFactor = normalizedRate * normalizedRate
    end
    steerState.prevPosition = steeringPosition
    steerState.position = steeringPosition
    steerState.deltaRate = steerDeltaRate
    steerState.rateFactor = steerRateFactor

    local steerGroundContact = 0
    if vehicle.spec_wheels ~= nil and vehicle.spec_wheels.wheels ~= nil then
        for _, wheel in ipairs(vehicle.spec_wheels.wheels) do
            local hasGroundContact = false
            if wheel.physics ~= nil and wheel.physics.hasGroundContact ~= nil then
                hasGroundContact = wheel.physics.hasGroundContact == true
            elseif wheel.hasGroundContact ~= nil then
                hasGroundContact = wheel.hasGroundContact == true
            end

            if hasGroundContact then
                steerGroundContact = 1
                break
            end
        end
    end

    steerState.groundContact = steerGroundContact
    steerState.isLowSpeedActive = steerSpeedThreshold > 0 and speed <= steerSpeedThreshold
    steerState.isMoving = steerRateFactor > 0
end

local function updateChassisBrakingState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local brakeState = spec.chassisBrakeState
    if brakeState == nil then
        brakeState = createChassisBrakeState()
        spec.chassisBrakeState = brakeState
    end

    brakeState.pedal = 0
    brakeState.massRatio = 0
    brakeState.trailerMass = 0
    brakeState.totalMass = 0
    brakeState.hpMassRatio = 1000
    brakeState.hpTrailerMassRatio = 1000
    brakeState.hpGrossMassRatio = 1000
    brakeState.isBraking = false
    brakeState.isBrakingByAxis = false

    local totalMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass() or 0) or 0
    local selfMass = tonumber(vehicle.getTotalMass ~= nil and vehicle:getTotalMass(true) or 0) or 0
    local trailerMass = math.max(totalMass - selfMass, 0)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local horsepower = math.max(((motor ~= nil and motor.peakMotorPower) or 0) * 1.36, 0.001)
    brakeState.trailerMass = trailerMass
    brakeState.totalMass = totalMass
    brakeState.hpTrailerMassRatio = horsepower / math.max(trailerMass, 0.01)
    brakeState.hpGrossMassRatio = horsepower / math.max(totalMass, 0.01)
    brakeState.hpMassRatio = brakeState.hpTrailerMassRatio

    local drivable = vehicle.spec_drivable
    if drivable == nil or vehicle.spec_wheels == nil then
        return
    end

    local brakePedalRaw = tonumber(vehicle.spec_wheels.brakePedal) or 0
    local axisForward = tonumber(drivable.axisForward or drivable.axisForwardSend or (drivable.lastInputValues and drivable.lastInputValues.axisForward) or 0) or 0
    local movingDirection = tonumber(vehicle.movingDirection) or 0
    local directionMode = vehicle.getDirectionChangeMode ~= nil and vehicle:getDirectionChangeMode() or 1
    local isBrakingByAxis = false

    if directionMode == 2 then
        isBrakingByAxis = axisForward < -0.01
    else
        isBrakingByAxis = movingDirection ~= 0 and axisForward ~= 0 and math.sign(movingDirection) ~= math.sign(axisForward)
    end

    local brakePedalThreshold = tonumber(ADS_Config.FACTORS.BRAKE_LOAD.PEDAL_THRESHOLD) or 0.15
    local brakePedal = math.clamp(brakePedalRaw, 0, 1)
    local isBraking = isBrakingByAxis or brakePedal > brakePedalThreshold

    local brakeMassRatio = selfMass > 0 and math.max(totalMass / selfMass, 0) or 0

    brakeState.pedal = brakePedal
    brakeState.massRatio = brakeMassRatio
    brakeState.isBraking = isBraking
    brakeState.isBrakingByAxis = isBrakingByAxis
end

-- ==========================================================
--                        FUEL STATE
-- ==========================================================

local function applyReplicatedFuelUsage(vehicle)
    local motorized = vehicle.spec_motorized
    if motorized ~= nil then
        motorized.lastFuelUsage = AdvancedDamageSystem.sanitizeNumber(
            vehicle.spec_AdvancedDamageSystem._fuelUsageRaw, 0, 0, 10000
        )
    end
end

function M.updateFuelConsumption(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local motorized = vehicle ~= nil and vehicle.spec_motorized or nil
    if spec == nil or motorized == nil then
        return
    end

    if vehicle.isServer then
        local consumption = 0
        if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() then
            consumption = motorized.lastFuelUsage
        end
        spec._fuelUsageRaw = AdvancedDamageSystem.sanitizeNumber(consumption, 0, 0, 10000)
    elseif vehicle.isClient then
        applyReplicatedFuelUsage(vehicle)
    end
end

-- Client-derived presentation uses the existing authoritative consumption slot.
-- Taking the largest active width avoids counting a combined drill/cultivator
-- or a cutter/combine twice. This is work-rate estimation, not unique field area.
local function getActiveFuelWorkWidth(vehicle)
    local width = 0
    local function includeWorkAreas(object)
        local workSpec = object.spec_workArea
        if workSpec == nil or object.getIsWorkAreaActive == nil then
            return
        end
        if object.getIsTurnedOn ~= nil and not object:getIsTurnedOn() then
            return
        end
        for _, area in ipairs(workSpec.workAreas or {}) do
            local isFieldArea = g_workAreaTypeManager ~= nil
                and g_workAreaTypeManager:getWorkAreaTypeIsAIArea(area.type)
            if isFieldArea and object:getIsWorkAreaActive(area) then
                width = math.max(width, AdvancedDamageSystem.sanitizeNumber(area.workWidth, 0, 0))
            end
        end
    end

    includeWorkAreas(vehicle)
    for _, child in ipairs(vehicle.rootVehicle ~= nil and vehicle.rootVehicle.childVehicles or {}) do
        if child ~= vehicle then
            includeWorkAreas(child)
        end
    end
    return width
end

local function getFuelConsumer(motorizedSpec)
    local fuelConsumer = nil

    if motorizedSpec.consumersByFillTypeName ~= nil then
        fuelConsumer = motorizedSpec.consumersByFillTypeName["DIESEL"]
            or motorizedSpec.consumersByFillTypeName["RED_DIESEL"]
            or motorizedSpec.consumersByFillTypeName["METHANE"]
            or motorizedSpec.consumersByFillTypeName["ELECTRICCHARGE"]
    end

    if fuelConsumer == nil and motorizedSpec.consumers ~= nil then
        for _, consumer in pairs(motorizedSpec.consumers) do
            if consumer ~= nil and consumer.fillType ~= nil then
                if consumer.fillType == FillType.DIESEL
                or consumer.fillType == FillType.RED_DIESEL
                or consumer.fillType == FillType.METHANE
                or consumer.fillType == FillType.ELECTRICCHARGE then
                    fuelConsumer = consumer
                    break
                end
            end
        end
    end

    return fuelConsumer
end

function M.updateFuelReadings(vehicle, dt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or not vehicle.isClient or vehicle.spec_motorized == nil then
        return
    end
    local readings = spec.fuelReadings
    if readings == nil then
        readings = createFuelReadings()
        spec.fuelReadings = readings
    end
    -- Native methane consumption is in kg/h. Use the same consumer as the
    -- vehicle card, including after a motor configuration change.
    local consumer = getFuelConsumer(vehicle.spec_motorized)
    readings.redDiesel = consumer ~= nil and FillType.RED_DIESEL ~= nil and consumer.fillType == FillType.RED_DIESEL
    readings.byMass = consumer ~= nil and FillType.METHANE ~= nil and consumer.fillType == FillType.METHANE
    readings.hasSample = true
    readings.perHectare = nil
    readings.currentKmPerLiter = nil
    if AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        readings.current = nil
        readings.average = nil
        readings.averageKmPerLiter = nil
        return
    end

    local isRunning = vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()
    readings.current = isRunning and AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000) or 0
    if not isRunning then
        return
    end

    local config = ADS_Config.VEHICLE_STATE.FUEL_READINGS
    local window = math.max(tonumber(config.AVERAGE_WINDOW_MS) or 300000, 1)
    local speed = vehicle.getLastSpeed ~= nil
        and math.abs(AdvancedDamageSystem.sanitizeNumber(vehicle:getLastSpeed(), 0)) or 0
    if speed > 0 and readings.current > 0 then
        readings.currentKmPerLiter = speed / readings.current
    end
    dt = AdvancedDamageSystem.sanitizeNumber(dt, 0, 0)
    if dt > 0 and readings.current > 0 then
        -- A sparse FIFO frees expired entries without shifting the whole window.
        readings.sampleTail = readings.sampleTail + 1
        readings.samples[readings.sampleTail] = {usage = readings.current, speed = speed, duration = dt}
        readings.duration = readings.duration + dt
        readings.usageIntegral = readings.usageIntegral + readings.current * dt
        readings.speedIntegral = readings.speedIntegral + speed * dt
        local excess = readings.duration - window
        while excess > 0 and readings.sampleHead <= readings.sampleTail do
            local sample = readings.samples[readings.sampleHead]
            local removed = math.min(excess, sample.duration)
            readings.duration = readings.duration - removed
            readings.usageIntegral = readings.usageIntegral - sample.usage * removed
            readings.speedIntegral = readings.speedIntegral - sample.speed * removed
            sample.duration = sample.duration - removed
            excess = excess - removed
            if sample.duration <= 0 then
                readings.samples[readings.sampleHead] = nil
                readings.sampleHead = readings.sampleHead + 1
            end
        end
        readings.average = readings.usageIntegral / readings.duration
        -- Both integrals cover the same samples, giving km/l or km/kg.
        readings.averageKmPerLiter = readings.speedIntegral > 0
            and readings.speedIntegral / readings.usageIntegral or nil
    end

    if speed < config.MIN_WORK_SPEED or vehicle.getIsOnField == nil or not vehicle:getIsOnField() then
        return
    end
    local width = getActiveFuelWorkWidth(vehicle)
    if width > 0 and readings.average ~= nil then
        -- km/h * metres / 10 gives hectares/hour.
        readings.perHectare = readings.average * 10 / (speed * width)
    end
end

local function getFuelFillUnit(vehicle)
    if vehicle == nil or FillType == nil
        or vehicle.getFillUnitFillLevel == nil or vehicle.getFillUnitCapacity == nil then
        return nil
    end

    local fuelFillUnit = nil
    if vehicle.getConsumerFillUnitIndex ~= nil then
        if FillType.DIESEL ~= nil then
            fuelFillUnit = vehicle:getConsumerFillUnitIndex(FillType.DIESEL)
        end
        if fuelFillUnit == nil and FillType.RED_DIESEL ~= nil then
            fuelFillUnit = vehicle:getConsumerFillUnitIndex(FillType.RED_DIESEL)
        end
    end
    if type(fuelFillUnit) == "table" then
        fuelFillUnit = fuelFillUnit.fillUnitIndex or fuelFillUnit.index or fuelFillUnit[1]
    end
    fuelFillUnit = tonumber(fuelFillUnit)
    if fuelFillUnit == nil or fuelFillUnit ~= fuelFillUnit
        or fuelFillUnit <= 0 or fuelFillUnit == math.huge or fuelFillUnit % 1 ~= 0 then
        fuelFillUnit = nil
        local motorizedSpec = vehicle.spec_motorized
        for _, consumer in pairs(motorizedSpec ~= nil and motorizedSpec.consumers or {}) do
            local fillType = consumer.fillType
            if fillType ~= nil and (fillType == FillType.DIESEL
                or fillType == FillType.RED_DIESEL or fillType == FillType.METHANE
                or fillType == FillType.ELECTRICCHARGE) then
                fuelFillUnit = tonumber(consumer.fillUnitIndex)
                if fuelFillUnit ~= nil and fuelFillUnit == fuelFillUnit
                    and fuelFillUnit > 0 and fuelFillUnit < math.huge and fuelFillUnit % 1 == 0 then
                    break
                end
                fuelFillUnit = nil
            end
        end
    end
    return fuelFillUnit
end

-- Read the native replicated tank on either peer. Unknown is distinct from
-- empty for presentation; the server simulation keeps its historical zero fallback.
function M.getFuelLevelRatio(vehicle)
    local fuelFillUnit = getFuelFillUnit(vehicle)
    if fuelFillUnit == nil then return nil end

    local level = tonumber(vehicle:getFillUnitFillLevel(fuelFillUnit))
    local capacity = tonumber(vehicle:getFillUnitCapacity(fuelFillUnit))
    if level == nil or capacity == nil or level ~= level or capacity ~= capacity
        or level < 0 or level == math.huge or capacity <= 0 or capacity == math.huge then
        return nil
    end
    return math.clamp(level / capacity, 0, 1)
end

--- Fuel an undamaged engine burns at full load and rated speed, in units per
--- hour with the game's fuel setting, and its consumer (nil without an engine).
function M.getFullLoadFuelUsage(vehicle)
    local motorizedSpec = vehicle.spec_motorized
    if motorizedSpec == nil then
        return 0
    end

    local fuelConsumer = getFuelConsumer(motorizedSpec)
    local baseFuelUsageLh = 0
    if fuelConsumer ~= nil and fuelConsumer.usage ~= nil then
        if fuelConsumer.permanentConsumption then
            baseFuelUsageLh = (fuelConsumer.usage or 0) * 60 * 60 * 1000
        else
            baseFuelUsageLh = fuelConsumer.usage or 0
        end
    end

    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local usageFactor = 1.5
    if missionInfo ~= nil then
        if missionInfo.fuelUsage == 1 then
            usageFactor = 1.0
        elseif missionInfo.fuelUsage == 3 then
            usageFactor = 2.5
        end
    end

    return baseFuelUsageLh * usageFactor, fuelConsumer
end

local function resolveFuelUsageRatio(vehicle)
    local fullLoadUsageLh = M.getFullLoadFuelUsage(vehicle)
    if fullLoadUsageLh <= 0 then
        return 0
    end

    local currentFuelUsageLh = AdvancedDamageSystem.sanitizeNumber(
        vehicle.spec_motorized.lastFuelUsage, 0, 0, 10000)
    local damageFactor = 1.0
    if vehicle.getVehicleDamage ~= nil and Motorized ~= nil and Motorized.DAMAGED_USAGE_INCREASE ~= nil then
        local vehicleDamage = vehicle:getVehicleDamage() or 0
        if vehicleDamage > 0 then
            damageFactor = damageFactor * (1 + vehicleDamage * Motorized.DAMAGED_USAGE_INCREASE)
        end
    end

    local maxFuelUsageLh = fullLoadUsageLh * damageFactor
    if maxFuelUsageLh > 0 then
        return currentFuelUsageLh / maxFuelUsageLh
    end

    return 0
end

local function sampleFuelLevel(vehicle, fuel)
    local ratio = M.getFuelLevelRatio(vehicle)
    fuel.level = ratio or 0
    fuel.levelUnknown = ratio == nil
    fuel.needsLevelSample = nil
end

-- FillUnit notifies after clamping the delivery to available space. It has
-- no source temperature, so use the air at the receiving machine.
function M.onFillUnitFillLevelChanged(vehicle, index, requested, fillType, toolType, position, applied)
    if not vehicle.isServer or applied == 0 or fillType == nil
        or (fillType ~= FillType.DIESEL and fillType ~= FillType.RED_DIESEL)
        or not AdvancedDamageSystem.isFiniteNumber(applied) or not vehicle:getIsSynchronized()
        or (applied < 0 and vehicle:getIsMotorStarted()) or vehicle:getIsADSExcluded()
        or index ~= getFuelFillUnit(vehicle) then return end

    local spec = vehicle.spec_AdvancedDamageSystem
    local fuel = spec.fuelState
    local liters, capacity = vehicle:getFillUnitFillLevel(index), vehicle:getFillUnitCapacity(index)
    if not fuel or not AdvancedDamageSystem.isFiniteNumber(liters) or liters < 0
        or not AdvancedDamageSystem.isFiniteNumber(capacity) or capacity <= 0 then return end

    -- Settle time before delivery at the old volume, even if the snapshot
    -- hasn't run yet. Repeated small deliveries then conserve the same heat.
    fuel.level = math.clamp((liters - applied) / capacity, 0, 1)
    fuel.needsLevelSample, fuel.levelUnknown = nil, false
    local incoming = ADS_Thermal.getEnvironmentTemperature(vehicle)
    ADS_Thermal.settleParkedFuel(vehicle, incoming)
    if applied > 0 and liters > 0 then
        local fraction = math.min(applied / liters, 1)
        local current = ADS_Thermal.validTemperature(fuel.temperature, -100, 150) or incoming
        fuel.temperature = incoming + (current - incoming) * (1 - fraction)
    end
    fuel.level = math.min(liters / capacity, 1)
end

local function fuelTemperatureTarget(spec, air)
    local engine = AdvancedDamageSystem.sanitizeNumber(spec.engineTemperature, air, -80, 160)
    local transfer = math.clamp(tonumber(ADS_Config.FACTORS.COLD_FUEL.ENGINE_HEAT_TRANSFER) or 0.25, 0, 1)
    return air + math.max(engine - air, 0) * transfer
end

local function advanceFuelTemperature(spec, seconds, air, running)
    local fuel = spec.fuelState
    if not fuel then return end
    local target = running and fuelTemperatureTarget(spec, air) or air
    local alpha = 1 - math.exp(-seconds / ADS_Config.THERMAL.FUEL_TAU_S)
    local current = ADS_Thermal.validTemperature(fuel.temperature, -100, 150) or air
    fuel.temperature = current + (target - current) * alpha
end

function M.updateFuelTemperature(vehicle, dt, isMotorStarted, ambientC)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.fuelState == nil then
        spec.fuelState = createFuelState()
    end
    advanceFuelTemperature(spec, dt / 1000, ambientC, isMotorStarted)
end

function M.advanceParkedFuelTemperature(vehicle, seconds, airStart, airEnd)
    local spec = vehicle.spec_AdvancedDamageSystem
    local fuel = spec.fuelState
    if fuel == nil then
        fuel = createFuelState()
        spec.fuelState = fuel
    end
    -- Sleeping vehicles can reach their first thermal step before the snapshot.
    if fuel.needsLevelSample then sampleFuelLevel(vehicle, fuel) end
    local cfg = ADS_Config.THERMAL.PARKED_INERTIA
    local level = not fuel.levelUnknown and fuel.level or 0.5
    local tau = math.max(cfg.FUEL_MIN_H, ADS_Config.THERMAL.PARKED_TAU_H.FUEL + (level - 0.5) * cfg.FUEL_SLOPE_H)
    local current = ADS_Thermal.validTemperature(fuel.temperature, -100, 150) or airStart
    fuel.temperature = ADS_Thermal.exchangeParked(current, airStart, airEnd, seconds, tau)
end

function M.updateRoomFuelTemperature(vehicle, seconds, air, running)
    if not running and vehicle.spec_AdvancedDamageSystem.fuelState ~= nil then
        M.advanceParkedFuelTemperature(vehicle, seconds, air, air)
    end
end

local function updateFuelState(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then
        return
    end

    local fuelState = spec.fuelState
    if fuelState == nil then
        fuelState = createFuelState()
        spec.fuelState = fuelState
    end

    sampleFuelLevel(vehicle, fuelState)

    if vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted()
        and not AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        fuelState.currentUsageRatio = resolveFuelUsageRatio(vehicle)

        local highFuelDemandConfig = ADS_Config.FACTORS.HIGH_FUEL_DEMAND
        local smoothingTimeSeconds = math.max(
            tonumber(highFuelDemandConfig.SMOOTHING_TIME_SECONDS) or 2.0,
            0
        )
        local smoothingTarget = math.clamp(fuelState.currentUsageRatio, 0, 1)
        if smoothingTimeSeconds > 0 then
            local dtSeconds = math.max((tonumber(dt) or 0) / 1000, 0)
            local smoothingAlpha = dtSeconds / (smoothingTimeSeconds + dtSeconds)
            local previousValue = math.clamp(tonumber(fuelState.smoothedUsageRatio) or 0, 0, 1)
            fuelState.smoothedUsageRatio = previousValue
                + (smoothingTarget - previousValue) * smoothingAlpha
        else
            fuelState.smoothedUsageRatio = smoothingTarget
        end

    else
        fuelState.currentUsageRatio = 0
        fuelState.smoothedUsageRatio = 0
    end
end

-- ==========================================================
--                        SNAPSHOT UPDATE
-- ==========================================================

local function updateCrawlerMotion(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.isCrawlerMoving = false
    spec.crawlerMotionSpeed = 0
    local crawlers = vehicle.spec_crawlers ~= nil and vehicle.spec_crawlers.crawlers or nil
    if type(crawlers) ~= "table" or next(crawlers) == nil then
        spec.crawlerMotionPositions = {}
        return
    end

    local speedLimit = ADS_Config.VEHICLE_STATE.CRAWLER_MOVEMENT_SPEED_LIMIT
    local positions = {}
    local now = g_currentMission ~= nil and g_currentMission.time or g_time or 0
    local previousPositions = spec.crawlerMotionPositions or {}
    for _, crawler in pairs(crawlers) do
        local hasWheelSpeed = false
        for _, wheelData in ipairs(crawler.wheels or {}) do
            local physics = wheelData.wheel ~= nil and wheelData.wheel.physics or nil
            local speed = physics ~= nil and physics.netInfo ~= nil
                and tonumber(physics.netInfo.xDriveSpeed) or nil
            if speed ~= nil then
                hasWheelSpeed = true
                local beltSpeed = math.abs(speed) * (tonumber(physics.radius) or 0)
                spec.crawlerMotionSpeed = math.max(spec.crawlerMotionSpeed, beltSpeed)
                if beltSpeed > speedLimit then
                    spec.isCrawlerMoving = true
                end
            end
        end

        -- Native belt distance is per-frame and distance-culled. Sampling its
        -- reference node here avoids FPS and camera-distance dependent wear.
        local node = crawler.speedReferenceNode
        if not hasWheelSpeed and node ~= nil and node ~= 0 then
            local x, y, z = getWorldTranslation(node)
            positions[crawler] = { x, y, z, now }
            local previous = previousPositions[crawler]
            if previous ~= nil and now > previous[4] then
                local _, _, dz = worldDirectionToLocal(node,
                    x - previous[1], y - previous[2], z - previous[3])
                local beltSpeed = math.abs(dz) * 1000 / (now - previous[4])
                spec.crawlerMotionSpeed = math.max(spec.crawlerMotionSpeed, beltSpeed)
                if beltSpeed > speedLimit then
                    spec.isCrawlerMoving = true
                end
            end
        end
    end
    spec.crawlerMotionPositions = positions
end

function M.updateVehicleStateSnapshot(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle:getIsADSExcluded() then return end

    local delayOne = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_ONE
    local delayTwo = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_TWO
    local delayThree = ADS_Config.VEHICLE_STATE.UPDATE_DELAY_THREE

    if not vehicle.isServer then
        spec.updateVehicleStateTimerThree = spec.updateVehicleStateTimerThree + dt
        if spec.updateVehicleStateTimerThree >= delayThree then
            local elapsed = spec.updateVehicleStateTimerThree - spec.updateVehicleStateTimerThree % delayThree
            spec.updateVehicleStateTimerThree = spec.updateVehicleStateTimerThree % delayThree
            local sampleDt = spec.fuelReadings ~= nil and spec.fuelReadings.hasSample and elapsed or dt
            M.updateFuelReadings(vehicle, sampleDt)
        end
        return
    end

    spec.updateVehicleStateTimerOne = spec.updateVehicleStateTimerOne + dt
    spec.updateVehicleStateTimerTwo = spec.updateVehicleStateTimerTwo + dt
    spec.updateVehicleStateTimerThree = spec.updateVehicleStateTimerThree + dt

    if spec.updateVehicleStateTimerOne >= delayOne then
        -- The first sample is primed. Later samples exclude the remainder
        -- that was already included in the previous observation.
        local elapsed = spec.motorLoadRemainder ~= nil and spec.updateVehicleStateTimerOne - spec.motorLoadRemainder or dt
        spec.updateVehicleStateTimerOne = spec.updateVehicleStateTimerOne % delayOne
        spec.motorLoadRemainder = spec.updateVehicleStateTimerOne
        updateAvgAbsDiffAccWindow(spec, vehicle:getMotor(), elapsed)
        updateDynamicMotorLoad(vehicle, elapsed)
    end

    if spec.updateVehicleStateTimerTwo >= delayTwo then
        -- Fractional timer remainders belong to the previous observation.
        -- Keep the native simulation step unchanged for all other consumers.
        local remainder = spec.updateVehicleStateTimerTwo % delayTwo
        local manualDt
        if ADS_Compat ~= nil and (ADS_Compat.sampleManualLinkage ~= nil or ADS_Compat.sampleManualTip ~= nil) then
            manualDt = spec.updateVehicleStateTimerTwo - (spec.manualPumpRemainder or 0)
            spec.manualPumpRemainder = remainder
        end
        spec.updateVehicleStateTimerTwo = remainder
        updateCrawlerMotion(vehicle)
        updateHarvestState(vehicle)
        updateStarterState(vehicle)
        updateWheelSlip(vehicle)
        updateChassisVibState(vehicle, delayTwo)
        updateChassisSteeringState(vehicle, delayTwo)
        updateChassisBrakingState(vehicle)
        if ADS_Hydraulic ~= nil then
            ADS_Hydraulic.update(vehicle, delayTwo, manualDt)
        end
    end

    if spec.updateVehicleStateTimerThree >= delayThree then
        local remainder = spec.updateVehicleStateTimerThree % delayThree
        local manualDt
        if ADS_Compat ~= nil and ADS_Compat.sampleManualLinkage ~= nil then
            manualDt = spec.updateVehicleStateTimerThree - (spec.manualChainRemainder or 0)
            spec.manualChainRemainder = remainder
        end
        local elapsed = spec.updateVehicleStateTimerThree - remainder
        spec.updateVehicleStateTimerThree = remainder
        updateActiveDraftStats(vehicle)
        updateAverageTireGroundFrictionCoeff(vehicle)
        updateImplementChainState(vehicle, manualDt)
        updateCloggingSources(vehicle, delayThree)
        updateFuelState(vehicle, delayThree)
        local sampleDt = spec.fuelReadings ~= nil and spec.fuelReadings.hasSample and elapsed or dt
        M.updateFuelReadings(vehicle, sampleDt)
        spec.isUnderRoof = vehicle:isUnderRoof()
    end
end

-- ==========================================================
--                        ROOF DETECTION
-- ==========================================================

function M.isUnderRoofRaycastCallback(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    if spec ~= nil then
        spec.roofRaycastHit = true
    end
end

function M.isUnderRoof(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return false
    end

    local rootVehicle = vehicle.rootVehicle or vehicle
    local isMotorStarted = (vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true)
        or (rootVehicle.getIsMotorStarted ~= nil and rootVehicle:getIsMotorStarted() == true)
        or (vehicle.getIsOperating ~= nil and vehicle:getIsOperating() == true)

    local movementVehicle = rootVehicle
    local speed = movementVehicle.getLastSpeed ~= nil and math.abs(tonumber(movementVehicle:getLastSpeed(true)) or 0) or 0
    local stationarySpeedLimit = tonumber(ADS_Config.VEHICLE_STATE.ROOF_STATIONARY_SPEED_LIMIT) or 0.5
    local isStationary = speed <= stationarySpeedLimit

    if isMotorStarted or not isStationary then
        spec.roofWasStationary = false
        spec.roofLastRaycastTime = nil
        spec.roofRaycastResult = false
        return false
    end

    local node = vehicle.rootNode
    if (node == nil or node == 0) and vehicle.components ~= nil and vehicle.components[1] ~= nil then
        node = vehicle.components[1].node
    end

    if node == nil or node == 0 then
        return false
    end

    local mission = g_currentMission
    local now = (mission ~= nil and mission.time) or g_time or 0
    local raycastInterval = tonumber(ADS_Config.VEHICLE_STATE.ROOF_RAYCAST_INTERVAL) or 5000
    local lastRaycastTime = tonumber(spec.roofLastRaycastTime)
    local needsRaycast = spec.roofWasStationary ~= true
        or lastRaycastTime == nil
        or now < lastRaycastTime
        or now - lastRaycastTime >= raycastInterval

    spec.roofWasStationary = true

    if needsRaycast and raycastClosest ~= nil and CollisionFlag ~= nil then
        spec.roofLastRaycastTime = now
        spec.roofRaycastHit = false

        local x, y, z = getWorldTranslation(node)
        local roofMask = CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING
        raycastClosest(
            x,
            y + (tonumber(ADS_Config.VEHICLE_STATE.ROOF_RAYCAST_START_OFFSET) or 1),
            z,
            0,
            1,
            0,
            tonumber(ADS_Config.VEHICLE_STATE.ROOF_RAYCAST_DISTANCE) or 40,
            "isUnderRoofRaycastCallback",
            vehicle,
            roofMask
        )

        spec.roofRaycastResult = spec.roofRaycastHit == true
    end

    if spec.roofRaycastResult ~= nil then
        return spec.roofRaycastResult == true
    end

    return false
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- FS25 accumulates lastMovedDistance in kilometres in this exact field.
local function nativeOdometerKm(vehicle)
    local km = vehicle.spec_drivable.odometerMilage
    if type(km) == "number" and km >= 0 and km < math.huge then return km end
end

-- Keep the native fractional distance intact. Whole metres on the wire avoid
-- rounding a float across a register boundary on one side of the connection.
function M.getOdometerMeters(vehicle, continuous)
    if not vehicle.spec_drivable then return nil end
    if not vehicle.isServer then
        local spec = vehicle.spec_AdvancedDamageSystem
        local meters = spec.odometerMeters
        local origin = spec._odometerLocalKm
        if not continuous or not meters or not origin then return meters end
        local km = nativeOdometerKm(vehicle)
        if not km or km <= origin then return meters end
        -- Drivable advances on both peers, but their absolute readings may
        -- differ. Never extrapolate past the next metric sync boundary.
        return meters + math.min((km - origin) * 1000, 100 - meters % 100)
    end
    local km = nativeOdometerKm(vehicle)
    if not km then return nil end
    local meters = math.min(km * 1000, 2147483647)
    return continuous and meters or math.floor(meters)
end

local function markOdometerChanged(vehicle, spec)
    local meters = M.getOdometerMeters(vehicle)
    local last = spec._lastSyncOdometerMeters
    if meters == last then return false end
    if meters and last and ADS_Units.getDistanceTenths(meters, true) == ADS_Units.getDistanceTenths(last, true)
        and ADS_Units.getDistanceTenths(meters, false) == ADS_Units.getDistanceTenths(last, false) then
        return false
    end
    spec._lastSyncOdometerMeters = meters
    spec.adsSyncRevision_odometer = (spec.adsSyncRevision_odometer or 0) + 1
    return true
end

local function writeOdometer(vehicle, streamId)
    streamWriteInt32(streamId, M.getOdometerMeters(vehicle) or -1)
end

local function readOdometer(vehicle, streamId)
    local meters = streamReadInt32(streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.odometerMeters = meters >= 0 and meters or nil
    spec._odometerLocalKm = spec.odometerMeters and nativeOdometerKm(vehicle)
end

local function getSyncMotorLoad(vehicle)
    if vehicle == nil or vehicle.getMotorLoadPercentage == nil then
        return 0
    end

    local motorState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil
    if motorState ~= nil and motorState ~= MotorState.ON and motorState ~= MotorState.STARTING then
        return 0
    end

    return tonumber(vehicle:getMotorLoadPercentage()) or 0
end

local function syncFloatChanged(firstValue, secondValue, epsilon)
    local first = AdvancedDamageSystem.sanitizeNumber(firstValue, 0)
    local second = AdvancedDamageSystem.sanitizeNumber(secondValue, 0)
    return math.abs(first - second) > (epsilon or 0)
end

function M.initializeSyncState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end

    spec._lastSyncVehicleState_operatingTime = getSyncOperatingTime(vehicle)
    spec._lastSyncVehicleState_realOperatingTime = spec.realOperatingTime
    spec._lastSyncVehicleState_fuelUsageRaw = spec._fuelUsageRaw
    spec._lastSyncVehicleState_motorLoad = getSyncMotorLoad(vehicle)
    spec._lastSyncVehicleState_dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0
    spec._lastSyncedHydraulicReadings = spec.hydraulicReadings
    local harvest = spec.harvestState
    spec._lastSyncHarvestThroughput = harvest ~= nil and harvest.throughputTph or 0
    spec._lastSyncHarvestEfficiency = harvest ~= nil and harvest.harvestEfficiency or 0
    spec._lastSyncHarvestLossStage = harvest ~= nil and harvest.lossStage or 0
    spec._lastSyncHarvestArea = harvest ~= nil and harvest.areaHaH or nil
    spec._lastSyncHarvestWorkSpeedStage = harvest ~= nil and harvest.workSpeedStage or 0
    spec._lastSyncHarvestUnloading = harvest ~= nil and harvest.unloadingLps or nil
    spec._lastSyncHarvestUnloadingStage = harvest ~= nil and harvest.unloadingStage or 0
    spec._lastSyncHarvestUnloadingCycle = harvest ~= nil and harvest.unloadingCycle == true
end

function M.raiseDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or not vehicle.isServer or spec == nil or spec.adsDirtyFlag_vehicleState == nil then
        return false
    end

    markOdometerChanged(vehicle, spec)
    spec.adsSyncRevision_vehicleState = (spec.adsSyncRevision_vehicleState or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_vehicleState)
    M.initializeSyncState(vehicle)
    return true
end

M.SYNC_OPERATING_TIME_EPSILON = 15000.0

local function isVehicleControlledByPlayer(vehicle)
    if vehicle == nil or vehicle.getIsControlled == nil then
        return true
    end
    return vehicle:getIsControlled() == true
end

function M.markDirty(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicle == nil or not vehicle.isServer or spec == nil or spec.adsDirtyFlag_vehicleState == nil then
        return false
    end

    local operatingTime = getSyncOperatingTime(vehicle)
    local realOperatingTime = spec.realOperatingTime or 0
    local timeEpsilon = M.SYNC_OPERATING_TIME_EPSILON

    if syncFloatChanged(spec._lastSyncVehicleState_operatingTime, operatingTime, timeEpsilon)
        or syncFloatChanged(spec._lastSyncVehicleState_realOperatingTime, realOperatingTime, timeEpsilon) then
        return M.raiseDirty(vehicle)
    end

    local harvest = spec.harvestState
    if vehicle.spec_combine ~= nil and harvest ~= nil and ((spec._lastSyncHarvestThroughput or 0) ~= (harvest.throughputTph or 0)
        or (spec._lastSyncHarvestEfficiency or 0) ~= (harvest.harvestEfficiency or 0)
        or (spec._lastSyncHarvestLossStage or 0) ~= (harvest.lossStage or 0)
        or spec._lastSyncHarvestArea ~= harvest.areaHaH
        or (spec._lastSyncHarvestWorkSpeedStage or 0) ~= (harvest.workSpeedStage or 0)
        or spec._lastSyncHarvestUnloading ~= harvest.unloadingLps
        or (spec._lastSyncHarvestUnloadingStage or 0) ~= (harvest.unloadingStage or 0)
        or (spec._lastSyncHarvestUnloadingCycle == true) ~= (harvest.unloadingCycle == true)) then
        return M.raiseDirty(vehicle)
    end

    if isVehicleControlledByPlayer(vehicle) then
        local motorLoad = getSyncMotorLoad(vehicle)
        local dynamicMotorLoad = tonumber(spec.dynamicMotorLoad) or 0
        if syncFloatChanged(spec._lastSyncVehicleState_fuelUsageRaw, spec._fuelUsageRaw, 0.3)
            or syncFloatChanged(spec._lastSyncVehicleState_motorLoad, motorLoad, 0.02)
            or syncFloatChanged(spec._lastSyncVehicleState_dynamicMotorLoad, dynamicMotorLoad, 0.02) then
            return M.raiseDirty(vehicle)
        end
    end

    if markOdometerChanged(vehicle, spec) then
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_vehicleState)
        return true
    end
    return false
end

-- Keep all three legacy wire slots: raw load is still the fallback for an
-- invalid dynamic load, but neither load needs a second cached spec field.
local function writePowertrainMetrics(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec._fuelUsageRaw, 0, 0, 10000))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(getSyncMotorLoad(vehicle), 0, 0, 1.5))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.dynamicMotorLoad, 0, 0, 1.5))
end

local function readPowertrainMetrics(spec, streamId)
    spec._fuelUsageRaw = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 10000)
    local vanillaLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), 0, 0, 1.5)
    spec.dynamicMotorLoad = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), vanillaLoad, 0, 1.5)
end

-- The native specialization is fixed on both peers. Never gate the wire
-- layout on the local panel, the selected crop or a configurable profile.
local function writeHarvestReadings(vehicle, streamId)
    if vehicle.spec_combine == nil then return end
    local harvest = vehicle.spec_AdvancedDamageSystem.harvestState
    local throughput = harvest ~= nil and harvest.throughputTph or 0
    if streamWriteBool(streamId, throughput > 0) then
        streamWriteUIntN(streamId, math.floor(throughput * 10 + 0.5), 16)
        streamWriteUIntN(streamId, math.floor(harvest.harvestEfficiency * 1000 + 0.5), 10)
        streamWriteUIntN(streamId, harvest.lossStage, 2)
    end

    local workStage = harvest ~= nil and harvest.workSpeedStage or 0
    local unloadStage = harvest ~= nil and harvest.unloadingStage or 0
    local cycle = harvest ~= nil and harvest.unloadingCycle == true
    local hasAreaUpdate = harvest ~= nil and harvest.areaHaH ~= 0
    local hasUnloadingRate = harvest ~= nil and harvest.unloadingLps ~= nil
    if streamWriteBool(streamId, hasAreaUpdate or hasUnloadingRate or cycle or workStage > 0 or unloadStage > 0) then
        streamWriteUIntN(streamId, workStage, 2)
        streamWriteUIntN(streamId, unloadStage, 2)
        streamWriteBool(streamId, cycle)
        if streamWriteBool(streamId, hasAreaUpdate) then
            -- All ones distinguishes an unavailable area from a measured zero.
            local area = harvest.areaHaH
            streamWriteUIntN(streamId, area ~= nil and math.floor(area * 10 + 0.5) or 65535, 16)
        end
        if streamWriteBool(streamId, hasUnloadingRate) then
            streamWriteUIntN(streamId, math.floor(harvest.unloadingLps * 10 + 0.5), 16)
        end
    end
end

local function readHarvestReadings(vehicle, streamId)
    if vehicle.spec_combine == nil then return end
    local throughput, efficiency, stage = 0, 0, 0
    if streamReadBool(streamId) then
        throughput = streamReadUIntN(streamId, 16) / 10
        efficiency = math.min(streamReadUIntN(streamId, 10), 1000) / 1000
        stage = math.min(streamReadUIntN(streamId, 2), 2)
    end
    local area, unloading = 0, nil
    local workStage, unloadStage, cycle = 0, 0, false
    if streamReadBool(streamId) then
        workStage = math.min(streamReadUIntN(streamId, 2), 2)
        unloadStage = math.min(streamReadUIntN(streamId, 2), 2)
        cycle = streamReadBool(streamId)
        if streamReadBool(streamId) then
            local tenths = streamReadUIntN(streamId, 16)
            area = tenths ~= 65535 and tenths / 10 or nil
        end
        if streamReadBool(streamId) then
            unloading = streamReadUIntN(streamId, 16) / 10
        end
    end
    local harvest = vehicle.spec_AdvancedDamageSystem.harvestState
    if harvest ~= nil then
        harvest.throughputTph, harvest.harvestEfficiency, harvest.lossStage = throughput, efficiency, stage
        harvest.areaHaH, harvest.workSpeedStage = area, workStage
        harvest.unloadingLps, harvest.unloadingStage, harvest.unloadingCycle = unloading, unloadStage, cycle
    end
end

local function readOperatingTimes(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    local currentTime = getSyncOperatingTime(vehicle)
    local operatingTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), currentTime, 0)
    vehicle:setOperatingTime(operatingTime, true)
    spec.realOperatingTime = AdvancedDamageSystem.sanitizeNumber(streamReadFloat32(streamId), operatingTime, 0)
    if spec.realOperatingTime <= 0 and operatingTime > 0 then
        spec.realOperatingTime = operatingTime
    end
end

function M.writeStream(vehicle, streamId)
    local spec = vehicle.spec_AdvancedDamageSystem
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(getSyncOperatingTime(vehicle), 0, 0))
    streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.realOperatingTime, getSyncOperatingTime(vehicle), 0))
    writePowertrainMetrics(vehicle, streamId)
    -- Always loaded in the game; tests of the stream load this file alone.
    if ADS_Hydraulic ~= nil then
        ADS_Hydraulic.writeFlowSteps(vehicle, streamId)
        ADS_Hydraulic.writeReadings(vehicle, streamId)
    end
    writeHarvestReadings(vehicle, streamId)
    if vehicle.spec_drivable then writeOdometer(vehicle, streamId) end
end

function M.readStream(vehicle, streamId)
    readOperatingTimes(vehicle, streamId)
    readPowertrainMetrics(vehicle.spec_AdvancedDamageSystem, streamId)
    if ADS_Hydraulic ~= nil then
        ADS_Hydraulic.readFlowSteps(vehicle, streamId)
        ADS_Hydraulic.readReadings(vehicle, streamId)
    end
    readHarvestReadings(vehicle, streamId)
    if vehicle.spec_drivable then readOdometer(vehicle, streamId) end
    if not vehicle.isServer then
        applyReplicatedFuelUsage(vehicle)
    end
end

function M.writeUpdateStream(vehicle, streamId, dirtyMask, odometerChanged)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_vehicleState) ~= 0) then
        streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(getSyncOperatingTime(vehicle), 0, 0))
        streamWriteFloat32(streamId, AdvancedDamageSystem.sanitizeNumber(spec.realOperatingTime, 0, 0))
        writePowertrainMetrics(vehicle, streamId)
        if ADS_Hydraulic ~= nil then
            ADS_Hydraulic.writeFlowSteps(vehicle, streamId)
            ADS_Hydraulic.writeReadings(vehicle, streamId)
        end
        writeHarvestReadings(vehicle, streamId)
    end
    if vehicle.spec_drivable and streamWriteBool(streamId, odometerChanged == true) then
        writeOdometer(vehicle, streamId)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        readOperatingTimes(vehicle, streamId)
        readPowertrainMetrics(vehicle.spec_AdvancedDamageSystem, streamId)
        if ADS_Hydraulic ~= nil then
            ADS_Hydraulic.readFlowSteps(vehicle, streamId)
            ADS_Hydraulic.readReadings(vehicle, streamId)
        end
        readHarvestReadings(vehicle, streamId)
    end
    if vehicle.spec_drivable and streamReadBool(streamId) then readOdometer(vehicle, streamId) end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "updateVehicleStateSnapshot", M.updateVehicleStateSnapshot)
    SpecializationUtil.registerFunction(vehicleType, "isUnderRoof", M.isUnderRoof)
    SpecializationUtil.registerFunction(vehicleType, "isUnderRoofRaycastCallback", M.isUnderRoofRaycastCallback)
end

function M.registerOverwrittenFunctions(vehicleType)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setOperatingTime", M.setOperatingTime)
    if vehicleType.functions ~= nil and vehicleType.functions.discharge ~= nil then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "discharge", M.discharge)
    end
end

function M.installCompatibilityAliases()
    M.installPtoEngagementTracking()
    M.installHydraulicMotionTracking()
    AdvancedDamageSystem.updateVehicleStateSnapshot = M.updateVehicleStateSnapshot
    AdvancedDamageSystem.isUnderRoof = M.isUnderRoof
    AdvancedDamageSystem.isUnderRoofRaycastCallback = M.isUnderRoofRaycastCallback
    AdvancedDamageSystem.setTrackedOperatingTime = M.setTrackedOperatingTime
    AdvancedDamageSystem.updateADSOperatingTime = M.updateOperatingTime
    AdvancedDamageSystem.setOperatingTime = M.setOperatingTime
end

-- Install before vehicle types copy specialization callbacks. Initialization
-- also retries through installCompatibilityAliases if vanilla is not ready yet.
M.installPtoEngagementTracking()
M.installHydraulicMotionTracking()

-- Grain/rice and forage harvesting: scope, wear, native effects, persistence and recovery.
local checks = 0
local function equal(a, b, label)
    checks = checks + 1
    assert(a == b, label .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
local function near(a, b, label)
    checks = checks + 1
    assert(math.abs(a - b) < 0.00001, label .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
math.clamp = function(v, lo, hi) return math.min(math.max(v, lo), hi) end
table.unpack = table.unpack or unpack
source = dofile
addModEventListener = function() end
addConsoleCommand = function() end
g_currentModDirectory = ""
g_currentModName = "FS25_AdvancedDamageSystem"
g_currentMission = {time = 10000, environment = {weather = {getGroundWetness = function() return 0.8 end}}}
VehicleMotor = {TRANSMISSION_TYPE = {POWERSHIFT = 2}}
Dischargeable = {DISCHARGE_STATE_OFF = 0, DISCHARGE_STATE_OBJECT = 1}
-- Capture the actual global header hook before vehicle type registration.
Utils = {overwrittenFunction = function(original, wrapper)
    return function(self, ...) return wrapper(self, original, ...) end
end}
Cutter = {processCutterArea = function() return 12, 15 end, processPickupCutterArea = function() return 3, 7 end}
FruitPreparer = {processFruitPreparerArea = function() return 0, 9 end}
VineCutter = {getCanStartVineDetection = function() return true end,
    handleVinePlaceable = function(self) self.plantOperations = (self.plantOperations or 0) + 1 end}
PlaceableVine = {harvestVine = function(self) self.harvestCalls = (self.harvestCalls or 0) + 1 end}
AnimatedVehicle = AnimatedVehicle or {}
-- A runner may supply the SDK clock; the fallback models its native contract.
AnimatedVehicle.updateAnimationCurrentTime = AnimatedVehicle.updateAnimationCurrentTime or function(self, anim, dt, stopTime)
    anim.previousTime = anim.currentTime
    anim.currentTime = anim.currentTime + dt * anim.currentSpeed
    return dt * math.abs(anim.currentSpeed), false
end
AnimatedVehicle.setRealAnimationTime = function(self, name, time)
    local anim = self.spec_animatedVehicle.animations[name]
    local oldSpeed = anim.currentSpeed
    anim.currentSpeed = anim.currentTime > time and -1 or 1
    AnimatedVehicle.updateAnimationCurrentTime(self, anim, math.abs(time - anim.currentTime), time)
    anim.currentSpeed = oldSpeed
end
AnimatedVehicle.updateAnimationByName = function(self, name, dt)
    return AnimatedVehicle.updateAnimationCurrentTime(self, self.spec_animatedVehicle.animations[name], dt)
end
AnimatedVehicle.updateAnimations = function(self, dt)
    return AnimatedVehicle.updateAnimationCurrentTime(self, self.spec_animatedVehicle.animations.tipCrop, dt)
end
Baler = Baler or {UNLOADING_CLOSED = 1, UNLOADING_OPENING = 2, UNLOADING_OPEN = 3, UNLOADING_CLOSING = 4}
Baler.setIsUnloadingBale = function(self, opening)
    local baler = self.spec_baler
    self.unloadCommands = (self.unloadCommands or 0) + 1
    if opening and #baler.bales == 0 then
        -- Native unfinished transaction inflates the chamber before finishBale.
        baler.lastBaleFillLevel = self.cottonLiters
        self.cottonLiters = 10000
        self:finishBale()
    end
    baler.unloadingState = opening and Baler.UNLOADING_OPENING or Baler.UNLOADING_CLOSING
end
Baler.dropBaleFromPlatform = function(self) self.platformCommands = (self.platformCommands or 0) + 1 end
Baler.finishBale = function(self)
    self.finishCommands = (self.finishCommands or 0) + 1
    self.spec_baler.bales[#self.spec_baler.bales + 1] = {fillLevel = self.cottonLiters}
end
Baler.onUpdate = function(self)
    if self.spec_baler.createBaleNextFrame then self:finishBale(); self.spec_baler.createBaleNextFrame = nil end
end
Baler.onUpdateTick = function(self)
    local baler = self.spec_baler
    if baler.buffer.overloadingDelay < math.huge then
        self.cottonLiters = self.cottonLiters + self.bufferLiters
        self.bufferLiters = 0
    end
    if #baler.bales > 0 and self.releaseAtDropPoint then
        table.remove(baler.bales, 1)
        self.cottonLiters = 0 -- native tick clears fill after a drop transaction
        self.released = (self.released or 0) + 1
    end
end
Baler.onLoadFinished = Baler.onUpdate
Baler.onReadStream = function(self) self:setIsUnloadingBale(true) end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Specialization.lua")
local C, P = ADS_Components, ADS_VehiclePerformance
local ids = {"harvestDrive", "threshingSeparationUnit", "unloadingAuger"}
local failures = {"HARVEST_DRIVE_FAILURE", "HARVEST_PROCESSING_SYSTEM_WEAR", "UNLOADING_AUGER_MALFUNCTION"}
local effects = {"HARVEST_WORK_SPEED_MODIFIER", "YIELD_REDUCTION_MODIFIER", "UNLOADING_SPEED_MODIFIER"}
local stores = {}
g_storeManager = {getItemByXMLFilename = function(_, path) return stores[path] end}
local function vehicle(category, motorized, discharge, direct, tipper)
    local v = {
        type = {name = "Mod.harvest"}, configFileName = category,
        isServer = true, turnedOn = true, motorRunning = true, dirtyCount = 0,
        spec_motorized = motorized ~= false and {} or nil,
        spec_combine = {lastCuttersAreaTime = -1000, attachedCutters = {}, threshingScale = 0.9, fillUnitIndex = 1,
            isBufferCombine = direct == true or (direct == nil and (category == "forageHarvesters" or category == "sugarcaneHarvesters"))},
        spec_dischargeable = discharge ~= false and {dischargeNodes = {{fillUnitIndex = 1}}, currentDischargeState = 1} or nil,
        spec_AdvancedDamageSystem = {adsDirtyFlag_components = 4, adsDirtyFlag_breakdowns = 8},
        getMotor = function() return {} end,
        getFillUnitCapacity = function(self) return self.spec_combine.isBufferCombine and math.huge or 10000 end,
        getIsMotorStarted = function(self) return self.motorRunning end,
        getIsTurnedOn = function(self) return self.turnedOn end,
        setIsTurnedOn = function(self, value) self.turnedOn = value end,
        getIsADSExcluded = function() return false end,
        getCombineLoadPercentage = function() return 0.5 end,
        getActiveBreakdowns = P.getActiveBreakdowns, hasBreakdown = P.hasBreakdown,
        addBreakdown = P.addBreakdown, removeBreakdown = P.removeBreakdown,
        reconcileEffectLifecycle = function() end,
        raiseDirtyFlags = function(self) self.dirtyCount = self.dirtyCount + 1 end
    }
    if category == "cottonHarvesters" then
        v.spec_cutter = {workAreaParameters = {combineVehicle = v}}
        v.cottonLiters, v.bufferLiters = 1000, 500
        v.finishBale = Baler.finishBale
        v.setIsUnloadingBale = Baler.setIsUnloadingBale
        v.spec_baler = {fillUnitIndex = 1, bales = {}, buffer = {overloadingDelay = 0},
            baleTypes = {{animations = {unloading = "unloadBale"}}},
            baleCloseAnimationName = "closeDoor", platformAnimation = "dropBale", compactingAnimation = "compact", unloadingState = 1}
        v.spec_animatedVehicle = {animations = {}}
        for _, name in ipairs({"unloadBale", "closeDoor", "dropBale", "compact"}) do
            v.spec_animatedVehicle.animations[name] = {name = name, currentTime = 0, currentSpeed = 1, duration = 1000, playing = false}
        end
        v.getAnimationTime = function(self, name) return self.spec_animatedVehicle.animations[name].currentTime / 1000 end
        v.getAnimationSpeed = function(self, name) return self.spec_animatedVehicle.animations[name].currentSpeed end
        v.getIsAnimationPlaying = function(self, name) return self.spec_animatedVehicle.animations[name].playing end
        v.setAnimationTime = function(self, name, time) AnimatedVehicle.setRealAnimationTime(self, name, time * 1000) end
        v.playAnimation = function(self, name, speed, time)
            local anim = self.spec_animatedVehicle.animations[name]
            anim.currentSpeed, anim.currentTime, anim.playing = speed, time * 1000, true
        end
        v.stopAnimation = function(self, name) self.spec_animatedVehicle.animations[name].playing = false end
    end
    if category == "grapeHarvesters" or category == "oliveHarvesters" then
        v.spec_vineCutter = {}
        if direct == true or tipper == false then v.spec_conveyorBelt = {} end
        if discharge ~= false and not direct and tipper ~= false then
            v.spec_trailer = {tipSides = {{dischargeNodeIndex = 1, animation = {name = "tipCrop"}}}}
        end
        v.getIsAnimationPlaying = function(self) return self.tipperMoving == true end
    end
    stores[category] = {categoryName = category}
    AdvancedDamageSystem.initializeVehicleCapabilities(v)
    P.initializeState(v)
    ADS_VehicleState.initializeState(v)
    C.initializeState(v)
    C.finalizeLoadedState(v)
    ADS_Factors.initializeState(v)
    return v
end
local function upvalue(fn, wanted)
    for i = 1, 100 do
        local name, value = debug.getupvalue(fn, i)
        if name == nil then break end
        if name == wanted then return value end
    end
    error("missing upvalue " .. wanted)
end
local sample = upvalue(ADS_VehicleState.updateVehicleStateSnapshot, "updateHarvestState")

do
    local VS = ADS_VehicleState
    local oldTime, oldMissionInfo, oldFillTypeManager = g_currentMission.time, g_currentMission.missionInfo, g_fillTypeManager
    local oldResolveEffect, oldGetHeader = P.resolveEffect, ADS_Headers.getAttachedHeader
    g_currentMission.missionInfo = {timeScale = 120}
    local densities = {[1] = {massPerLiter = 0.0008}, [2] = {massPerLiter = 0.001}}
    g_fillTypeManager = {getFillTypeByIndex = function(_, index) return densities[index] end}
    P.resolveEffect = function(subject, name, ...)
        if subject.testDrumLoss ~= nil and name == "YIELD_REDUCTION_MODIFIER" then
            return {value = -subject.testDrumLoss}
        end
        if subject.testHeaderLoss ~= nil and name == "HEADER_YIELD_LOSS" then
            return {value = subject.testHeaderLoss}
        end
        local modifier = subject.testHarvestModifiers and subject.testHarvestModifiers[name]
        if modifier ~= nil then return {value = modifier} end
        return oldResolveEffect(subject, name, ...)
    end
    ADS_Headers.getAttachedHeader = function(subject) return subject.testHeader or oldGetHeader(subject) end

    local function admit(subject, area, liters)
        local combine = subject.spec_combine
        combine.lastCuttersAreaTime = g_currentMission.time
        if combine.workedHectars ~= nil then
            combine.workedHectars = combine.workedHectars + area * 0.00025
        end
        local credited = liters * combine.threshingScale * 0.8 -- Independent native yield adjustment.
        if subject.testQueueSlotAvailable then
            combine.loadingDelaySlotsDelayedInsert = not combine.loadingDelaySlotsDelayedInsert
        end
        -- Simulated concurrent unload leaves the grain tank unchanged.
        return credited
    end
    local function intake(subject, liters, crop)
        return P.addCutterAreaOverwrite(subject, admit, 2, liters, crop, crop)
    end
    local function readouts(subject, throughput, efficiency, stage, context)
        local state = subject.spec_AdvancedDamageSystem.harvestState
        near(state.throughputTph, throughput, context .. " throughput")
        near(state.harvestEfficiency, efficiency, context .. " efficiency")
        equal(state.lossStage, stage, context .. " loss stage")
    end

    local subject = vehicle("harvesters")
    subject.testDrumLoss, subject.testHeader = 0.10, {testHeaderLoss = 0.05}
    subject.getIsControlled = function() return false end
    local state = subject.spec_AdvancedDamageSystem
    state.adsDirtyFlag_vehicleState = 1
    VS.initializeSyncState(subject)
    g_currentMission.time = 20000
    intake(subject, 1000, 1)
    sample(subject)
    readouts(subject, 0, 0, 0, "first frame has no measured interval")
    for now = 20100, 26000, 100 do
        g_currentMission.time = now
        local credited = intake(subject, 3, 1) + intake(subject, 2, 1)
        if now == 20100 then near(credited, 3.06, "native yield unchanged on two same-frame cuts") end
        sample(subject)
    end
    readouts(subject, 88.1, 0.85, 1, "15% ADS loss while unloading at 120x game time")
    equal(VS.markDirty(subject), true, "active throughput uses existing vehicle state dirty group")
    equal(VS.markDirty(subject), false, "unchanged throughput emits no update")

    local replica = vehicle("harvesters")
    replica.isServer, replica.isClient = false, true
    replica.setOperatingTime = function(self, value) self.operatingTime = value end
    local streamGlobals = {"streamWriteBool", "streamReadBool", "streamWriteFloat32", "streamReadFloat32",
        "streamWriteUIntN", "streamReadUIntN", "bitAND"}
    local oldGlobals = {}
    for _, name in ipairs(streamGlobals) do oldGlobals[name] = _G[name] end
    local function write(stream, value, bits)
        stream[#stream + 1] = {value, bits}
        return value
    end
    local function read(stream, bits)
        stream.cursor = (stream.cursor or 0) + 1
        equal(stream[stream.cursor][2], bits, "stream field width")
        return stream[stream.cursor][1]
    end
    streamWriteBool, streamWriteFloat32, streamWriteUIntN = write, write, write
    streamReadBool, streamReadFloat32, streamReadUIntN = read, read, read
    bitAND = function(a, b) return a == b and a or 0 end
    local full = {}
    VS.writeStream(subject, full)
    VS.readStream(replica, full)
    equal(full.cursor, #full, "late join consumes the complete state")
    VS.updateVehicleStateSnapshot(replica, 600)
    readouts(replica, 88.1, 0.85, 1, "late join holds server readings through client sampling")

    subject.testDrumLoss = 0.1001
    for now = 26100, 31400, 100 do
        g_currentMission.time = now
        intake(subject, 5, 1)
        sample(subject)
    end
    readouts(subject, 88.1, 0.85, 2, "slightly above 15% changes stage before display rounding")
    equal(VS.markDirty(subject), true, "severity changes trigger replication with the same rounded values")
    local update = {}
    VS.writeUpdateStream(subject, update, 1)
    VS.readUpdateStream(replica, update)
    equal(update.cursor, #update, "active update consumes the complete state")
    readouts(replica, 88.1, 0.85, 2, "multiplayer critical stage")

    for now = 31500, 32400, 100 do
        g_currentMission.time = now
        subject.testDrumLoss = 0
        intake(subject, 5, 2)
        sample(subject)
        if now == 31500 then readouts(subject, 0, 0, 0, "crop switch clears the rolling state") end
    end
    readouts(subject, 123.1, 0.95, 1, "5% header-only loss uses the new crop density")
    g_currentMission.time = 33000
    sample(subject)
    readouts(subject, 0, 0, 0, "empty crop path clears throughput while the drive remains on")
    equal(VS.markDirty(subject), true, "clearing a displayed reading is dirty")
    local stopped = {}
    VS.writeUpdateStream(subject, stopped, 1)
    VS.readUpdateStream(replica, stopped)
    equal(stopped.cursor, #stopped, "inactive update consumes the complete state")
    readouts(replica, 0, 0, 0, "multiplayer inactive update clears an old reading")
    equal(VS.markDirty(subject), false, "steady idle reuses the clean state")

    local buffered = vehicle("riceHarvesters")
    buffered.spec_combine.loadingDelay = 1000
    buffered.spec_combine.loadingDelaySlotsDelayedInsert = false
    buffered.testQueueSlotAvailable = true
    for now = 34000, 36000, 200 do
        g_currentMission.time = now
        buffered.testDrumLoss = now <= 35000 and 0 or 0.20
        intake(buffered, now <= 35000 and 10 or 30, 1)
        sample(buffered)
    end
    readouts(buffered, 176.3, 0.85, 1, "rice loading slots and yield-weighted losses")
    buffered.testQueueSlotAvailable = false
    for now = 36200, 36600, 200 do
        g_currentMission.time = now
        intake(buffered, 30, 1)
        sample(buffered)
    end
    readouts(buffered, 0, 0, 0, "a full delayed-loading queue cannot report credited grain")

    local healthy = vehicle("harvesters")
    healthy.testDrumLoss = 0.0499
    for now = 37000, 38000, 200 do
        g_currentMission.time = now
        intake(healthy, 10, 1)
        sample(healthy)
    end
    readouts(healthy, 98.5, 0.95, 0, "slightly below 5% suppresses the warning before display rounding")
    healthy.turnedOn = false
    sample(healthy)
    readouts(healthy, 0, 0, 0, "switching off clears recent crop immediately")

    for _, category in ipairs({"beetHarvesters", "potatoHarvesting", "vegetableHarvesters", "sugarcaneHarvesters",
            "grapeHarvesters", "oliveHarvesters", "cottonHarvesters"}) do
        local machine = vehicle(category)
        for now = 39000, 40000, 200 do
            g_currentMission.time = now
            intake(machine, 10, 1)
            sample(machine)
        end
        readouts(machine, 103.7, 1, 0, category)
    end

    -- Chopped output has a different density from the crop entering the header.
    local fodder = vehicle("forageHarvesters")
    for now = 39000, 40000, 200 do
        g_currentMission.time = now
        P.addCutterAreaOverwrite(fodder, admit, 2, 10, 1, 2)
        sample(fodder)
    end
    readouts(fodder, 129.6, 1, 0, "forage uses density of chopped output")
    fodder.spec_combine.lastDischargeTime, fodder.spec_combine.fillLevelBufferTime = 37000, 2000
    fodder.getIsAIActive = function() return false end
    fodder.getFillUnitFillLevel = function() return 10 end
    for now = 40200, 40800, 200 do
        g_currentMission.time = now
        P.addCutterAreaOverwrite(fodder, admit, 2, 10, 1, 2)
        sample(fodder)
    end
    readouts(fodder, 0, 0, 0, "expired direct transfer buffer rejects computed yield")
    fodder.spec_combine.lastDischargeTime = 40800
    fodder.testHeader = {testHeaderLoss = 0.1}
    for now = 41000, 42000, 200 do
        g_currentMission.time = now
        P.addCutterAreaOverwrite(fodder, admit, 2, 10, 1, 2)
        sample(fodder)
    end
    readouts(fodder, 116.6, 0.9, 1, "header loss after forage discharge resumes")
    local forageStream = {}
    VS.writeStream(fodder, forageStream)
    VS.readStream(replica, forageStream)
    readouts(replica, 116.6, 0.9, 1, "remote driver receives forage throughput and loss")

    -- Exercise the real cleaning-unit effect, including the direct-delivery
    -- profile where the same fault only limits working speed.
    for _, direct in ipairs({false, true}) do
        local roots = vehicle("beetHarvesters", true, true, direct)
        assert(roots:addBreakdown("ROOT_CROP_CLEANING_UNIT_FAILURE"))
        roots.spec_AdvancedDamageSystem.activeBreakdowns.ROOT_CROP_CLEANING_UNIT_FAILURE.breakdownProgress = 0.9
        P.invalidateResolvedEffects(roots)
        for now = 43000, 44000, 200 do
            g_currentMission.time = now
            intake(roots, 10, 1)
            sample(roots)
        end
        if direct then
            readouts(roots, 103.7, 1, 0, "direct delivery does not invent losses from reduced work speed")
        else
            local readings = roots.spec_AdvancedDamageSystem.harvestState
            equal(readings.lossStage, 2, "cleaning-unit yield loss turns the scale red")
            assert(readings.throughputTph > 0 and readings.throughputTph < 103.7 * 0.85)
        end
    end
    local generic = vehicle("misc")
    intake(generic, 10, 1)
    equal(generic.spec_AdvancedDamageSystem.harvestState.throughputWindow, nil, "no invented processor for an unknown machine")

    local function transfer(subject, node, liters)
        return VS.discharge(subject, function(_, _, amount) return -amount, true, true end, node, liters)
    end

    for _, category in ipairs({"harvesters", "riceHarvesters", "forageHarvesters", "beetHarvesters", "vegetableHarvesters",
            "sugarcaneHarvesters", "grapeHarvesters", "cottonHarvesters"}) do
        local machine = vehicle(category)
        local state = machine.spec_AdvancedDamageSystem.harvestState
        machine.spec_combine.workedHectars = 300 -- An existing lifetime counter is not current work.
        machine.testHarvestModifiers = {HARVEST_WORK_SPEED_MODIFIER = -0.15}
        machine.getLastSpeed = function() return 1 end -- Travelling slowly doesn't change ADS's limit reduction.
        machine.tipperMoving = false
        if category == "cottonHarvesters" then machine.spec_baler.unloadingState = Baler.UNLOADING_CLOSED end
        g_currentMission.time = 45000
        intake(machine, 100, 1)
        sample(machine)
        near(state.areaHaH, 0, category .. " first cut has no area measurement interval")
        -- Nonuniform frame times, two simultaneous cuts and a non-default native pixel-area conversion.
        for _, now in ipairs({45100, 45250, 45450, 45750, 46000}) do
            g_currentMission.time = now
            intake(machine, 2, 1)
            intake(machine, 200, 1)
            sample(machine)
        end
        near(state.areaHaH, 18, category .. " counts actual area independently of crop volume and scaled game time")
        equal(state.workSpeedStage, 1, category .. " working-speed warning begins at 15 percent loss")
        if category == "harvesters" then
            local areaStream = {}
            VS.writeStream(machine, areaStream)
            VS.readStream(replica, areaStream)
            near(replica.spec_AdvancedDamageSystem.harvestState.areaHaH, 18, "join restores measured area")
            equal(replica.spec_AdvancedDamageSystem.harvestState.workSpeedStage, 1, "join restores work speed warning")
        end
        machine.getSpeedLimit = function() return math.huge end
        sample(machine)
        equal(state.workSpeedStage, 0, category .. " no loss against an unlimited native work speed")
        machine.getSpeedLimit = nil
        machine.testHeader = {testHarvestModifiers = {IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = -0.40},
            doCheckSpeedLimit = function(self) return self.working end, working = true}
        sample(machine)
        equal(state.workSpeedStage, 2, category .. " critical header work limit takes precedence")
        machine.testHeader.working = false
        sample(machine)
        equal(state.workSpeedStage, 0, category .. " raised cutter has no active speed reduction")
        g_currentMission.time = 46600
        sample(machine)
        near(state.areaHaH, 0, category .. " empty path resets measured area")
    end

    local matrix = vehicle("harvesters")
    local matrixSpec = matrix.spec_AdvancedDamageSystem
    local matrixState, replicaState = matrixSpec.harvestState, replica.spec_AdvancedDamageSystem.harvestState
    matrixSpec.adsDirtyFlag_vehicleState = 1
    VS.initializeSyncState(matrix)
    matrix.spec_combine.workedHectars = 0
    matrix.spec_dischargeable.currentDischargeState = Dischargeable.DISCHARGE_STATE_OFF
    matrix.testHarvestModifiers = {UNLOADING_SPEED_MODIFIER = -0.4}
    local main = matrix.spec_dischargeable.dischargeNodes[1]
    for now = 47000, 48000, 100 do
        g_currentMission.time = now
        P.addCutterAreaOverwrite(matrix, admit, 0, 100, 1, 1) -- Pickup intake supplies no area.
        local amount, minDrop, hasFill = transfer(matrix, main, 10)
        equal(amount, -10, "preserve native discharge amount and sign")
        equal(minDrop and hasFill, true, "preserve native discharge flags")
        transfer(matrix, {fillUnitIndex = 2}, 1000)
        sample(matrix)
    end
    equal(matrixState.areaHaH, nil, "pickup area is unavailable during successful intake")
    near(matrixState.unloadingLps, 100, "measure main outlet only, independent of the discharge flag")
    equal(matrixState.unloadingStage, 2, "critical unloading speed reduction begins at 40 percent")
    VS.initializeSyncState(matrix)
    matrix.testHarvestModifiers.UNLOADING_SPEED_MODIFIER = -0.15
    sample(matrix)
    equal(matrixState.unloadingStage, 1, "unloading stage follows the reduction, not observed rate")
    equal(VS.markDirty(matrix), true, "stage-only change synchronizes with steady raw rates")
    equal(VS.markDirty(matrix), false, "unchanged stage and rates emit no extra state update")

    local active = {}
    VS.writeStream(matrix, active)
    VS.readStream(replica, active)
    equal(active.cursor, #active, "join consumes the matrix payload")
    equal(replicaState.areaHaH, nil, "join distinguishes missing area from idle")
    near(replicaState.unloadingLps, 100, "join restores finite hopper flow")
    equal(replicaState.unloadingStage, 1, "join restores active unloading stage")

    matrix.testHarvestModifiers.UNLOADING_SPEED_MODIFIER = 0
    for now = 48100, 48600, 100 do
        g_currentMission.time = now
        transfer(matrix, main, 0.1) -- A trailer reaching capacity lowers flow without an ADS penalty.
        sample(matrix)
    end
    near(matrixState.unloadingLps, 1, "low flow still uses actual transfer")
    equal(matrixState.unloadingStage, 0, "recipient capacity does not cause a slowdown warning")
    g_currentMission.time = 49200
    sample(matrix)
    equal(matrixState.unloadingLps, nil, "no recent transfer leaves the unloading display blank")
    assert(matrix:addBreakdown("UNLOADING_AUGER_MALFUNCTION"))
    matrixSpec.activeBreakdowns.UNLOADING_AUGER_MALFUNCTION.breakdownProgress = 1
    P.invalidateResolvedEffects(matrix)
    sample(matrix)
    near(matrixState.unloadingLps, 0, "terminal auger becomes a measured zero even after the outlet stops")
    equal(matrixState.unloadingStage, 2, "terminal auger remains critical while idle")

    local broken = {}
    VS.writeUpdateStream(matrix, broken, 1)
    VS.readUpdateStream(replica, broken)
    equal(broken.cursor, #broken, "update consumes the matrix payload")
    near(replicaState.areaHaH, 0, "update distinguishes idle area from a pickup")
    near(replicaState.unloadingLps, 0, "update distinguishes stopped auger from absent flow")
    matrix:removeBreakdown("UNLOADING_AUGER_MALFUNCTION")
    sample(matrix)
    equal(matrixState.unloadingLps, nil, "repair clears zero reading without requiring discharge")

    for _, category in ipairs({"grapeHarvesters", "cottonHarvesters"}) do
        local machine = vehicle(category)
        local state = machine.spec_AdvancedDamageSystem.harvestState
        machine.testHarvestModifiers = {HARVEST_TIPPER_SPEED_MODIFIER = -0.40, COTTON_MODULE_UNLOADING_SPEED_MODIFIER = -0.15}
        machine.tipperMoving = true
        if machine.spec_baler ~= nil then machine.spec_baler.unloadingState = Baler.UNLOADING_OPENING end
        sample(machine)
        equal(state.unloadingCycle, true, category .. " shows active discrete unloading cycle")
        equal(state.unloadingLps, nil, category .. " cycle supplies no flow reading")
        equal(state.unloadingStage, category == "grapeHarvesters" and 2 or 1, category .. " uses the relevant cycle effect")
        local cycle = {}
        VS.writeStream(machine, cycle)
        VS.readStream(replica, cycle)
        equal(replicaState.unloadingCycle, true, category .. " replicates the active cycle")
        machine.tipperMoving = false
        if machine.spec_baler ~= nil then machine.spec_baler.unloadingState = Baler.UNLOADING_OPEN end
        sample(machine)
        equal(state.unloadingCycle, false, category .. " stationary unloading pose is not a cycle")
        equal(state.unloadingStage, 0, category .. " clears the cycle reduction when idle")
    end

    for _, category in ipairs({"beetHarvesters", "forageHarvesters"}) do
        for _, direct in ipairs({false, true}) do
            local machine = vehicle(category, true, true, direct)
            local state = machine.spec_AdvancedDamageSystem.harvestState
            for now = 50000, 50600, 200 do
                g_currentMission.time = now
                transfer(machine, machine.spec_dischargeable.dischargeNodes[1], 20)
                sample(machine)
            end
            local hasHopperConveyor = category == "beetHarvesters" and not direct
            equal(state.unloadingLps, hasHopperConveyor and 100 or nil, "only the finite hopper conveyor measures outflow")
        end
    end

    for _, name in ipairs(streamGlobals) do _G[name] = oldGlobals[name] end
    P.resolveEffect, ADS_Headers.getAttachedHeader = oldResolveEffect, oldGetHeader
    g_currentMission.time, g_currentMission.missionInfo, g_fillTypeManager = oldTime, oldMissionInfo, oldFillTypeManager
end

do
    local oldFillTypeManager, oldFruitTypeManager, oldAttacherJoints = g_fillTypeManager, g_fruitTypeManager, AttacherJoints
    local grainHeader, forageHeader = 101, 102
    AttacherJoints = {JOINTTYPE_CUTTER = grainHeader, JOINTTYPE_CUTTERHARVESTER = forageHeader}
    local names = {"WHEAT", "MAIZE", "CHAFF", "CARROT", "GREENBEAN", "MAP_CROP", "COTTON"}
    g_fillTypeManager = {getFillTypeNameByIndex = function(_, index) return names[index] end}
    g_fruitTypeManager = {getFruitTypeNameByIndex = function(_, index) return names[index] end}
    local function prepare(subject)
        AdvancedDamageSystem.initializeVehicleCapabilities(subject)
        C.finalizeLoadedState(subject)
        return subject.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile
    end
    local function modMachine(category, supported, jointType, direct)
        local subject = vehicle(category, true, true, direct)
        subject.customEnvironment = "FS25_HarvestFixture"
        subject.spec_turnOnVehicle = {}
        subject.spec_attacherJoints = {attacherJoints = {{jointType = jointType}}}
        subject.getFillUnitSupportedFillTypes = function(_, index)
            equal(index, 1, "derive profile from the primary crop fill unit")
            return supported
        end
        subject.getFillUnitFillLevel = function() error("profile must not read live hopper contents") end
        subject.getFillUnitFillType = function() error("profile must not read the crop currently being harvested") end
        return subject
    end

    local generic = modMachine("misc", {[6] = true})
    local profile = prepare(generic)
    equal(profile.id, "generic", "unknown crop and generic intake keep unconfirmed mechanisms out")
    equal(profile.hasHarvestDrive, true, "native switched drive confirms the generic drive")
    equal(generic.spec_AdvancedDamageSystem.adsVehicleCapabilities.hasHarvestProcessingSystem, false,
        "generic drive does not expose a processor diagnostic")
    equal(C.getSystemComponentCount(generic, "harvest"), 1, "generic harvester has exactly one component")
    sample(generic)
    equal(C.isComponentActive(generic, "harvestDrive"), true, "generic drive tracks engagement")
    equal(generic:addBreakdown("HARVEST_PROCESSING_SYSTEM_WEAR"), false, "generic processor fault rejected")
    equal(generic:addBreakdown("HARVEST_DRIVE_FAILURE"), true, "generic drive fault accepted")
    generic.spec_AdvancedDamageSystem.activeBreakdowns.HARVEST_DRIVE_FAILURE.breakdownProgress = 1
    P.invalidateResolvedEffects(generic)
    equal(P.getCanBeTurnedOnOverwrite(generic, function() return true end), false, "generic drive failure blocks engagement")
    equal(C.replaceComponent(generic, "harvestDrive", "OEM", {defectMultiplier = 0}), true, "generic drive uses existing workshop replacement")
    equal(P.getCanBeTurnedOnOverwrite(generic, function() return true end), true, "replacing generic drive restores engagement")

    local grain = modMachine("misc", {[1] = true, [2] = true, [6] = true}, grainHeader)
    grain.spec_pipe = {dischargeNodeIndex = 1}
    profile = prepare(grain)
    equal(profile.id, "grain", "empty main grain hopper, grain coupling and linked pipe identify grain combine")
    equal(profile.unloading, "auger", "grain pipe linked to main crop")
    equal(C.hasComponent(grain, "threshingSeparationUnit"), true, "inferred grain processor installed")
    equal(C.hasComponent(grain, "unloadingAuger"), true, "inferred grain auger installed")
    grain.spec_attacherJoints.attachedImplements = {{object = {spec_cutter = {fruitTypeIndices = {3}}}}}
    equal(prepare(grain).id, "grain", "changing a mounted header does not change construction")

    local forage = modMachine("misc", {[3] = true}, forageHeader, true)
    forage.spec_pipe = {dischargeNodeIndex = 1}
    profile = prepare(forage)
    equal(profile.id, "forage", "forage coupling, chopped product and direct linked discharge identify chopper")
    equal(profile.unloading, "blower", "direct forage pipe identifies the blower")
    equal(C.hasComponent(forage, "forageDischargeUnit"), true, "inferred chopper blower installed")
    forage.spec_attacherJoints.attacherJoints = {}
    forage.spec_cutter = {fruitTypeIndices = {2}, fruitTypeConverters = {[2] = {fillTypeIndex = 3}}}
    equal(prepare(forage).id, "forage", "integrated maize-to-chaff conversion confirms forage without a detachable header")

    -- A stale shop category cannot prove a drum on a direct-discharge chopper.
    -- An unknown map product also cannot prove that the machine chops its input.
    local mapped = modMachine("harvesters", {[6] = true}, forageHeader, true)
    mapped.spec_pipe = {dischargeNodeIndex = 1}
    profile = prepare(mapped)
    equal(profile.id, "generic", "opposing hardware rules out the shop's grain profile")
    equal(C.getSystemComponentCount(mapped, "harvest"), 1, "only the confirmed drive remains")
    equal(C.hasComponent(mapped, "threshingSeparationUnit"), false, "no fictional drum")
    equal(ADS_Consumables.getHarvestLubricationComponent(mapped, "harvestProcessingLubrication"), nil,
        "no grease point for an unconfirmed processor")
    mapped.xmlFile = {getValue = function(_, key)
        if key == ADS_VehicleProfile.HARVEST_XML_KEY .. "#id" then return "forage" end
    end}
    equal(prepare(mapped).unloading, "blower", "author can identify a custom chopped product")

    local rice = modMachine("riceHarvesters", {[6] = true}, forageHeader, true)
    rice.spec_pipe = {dischargeNodeIndex = 1}
    equal(prepare(rice).id, "generic", "rice threshing also requires compatible hardware")
    rice.spec_dischargeable.dischargeNodes[1].fillUnitIndex = 2
    equal(prepare(rice).id, "rice", "an auxiliary pipe alone cannot contradict the category")
    equal(C.hasComponent(rice, "unloadingAuger"), false, "auxiliary pipe does not add a rice auger")

    local stale = modMachine("harvesters", {[3] = true}, forageHeader, true)
    stale.spec_pipe = {dischargeNodeIndex = 1}
    equal(prepare(stale).id, "forage", "chaff and direct forage hardware override a stale grain category")
    equal(C.hasComponent(stale, "forageChoppingUnit"), true, "confirmed processor installed")
    equal(C.hasComponent(stale, "forageDischargeUnit"), true, "confirmed blower installed")
    stale.spec_attacherJoints.attacherJoints = {}
    stale.spec_cutter = {fruitTypeIndices = {2}, fruitTypeConverters = {[2] = {fillTypeIndex = 3}}}
    equal(prepare(stale).id, "forage", "built-in conversion can also disprove the shop category")
    stale.spec_dischargeable.dischargeNodes[1].fillUnitIndex = 2
    equal(prepare(stale).id, "generic", "auxiliary pipe cannot confirm the opposing profile")

    local reversed = modMachine("forageHarvesters", {[1] = true}, grainHeader, false)
    reversed.spec_pipe = {dischargeNodeIndex = 1}
    equal(prepare(reversed).id, "grain", "wheat and a grain hopper override a stale forage category")
    equal(C.hasComponent(reversed, "unloadingAuger"), true, "only the main grain auger is installed")
    equal(C.hasComponent(reversed, "forageChoppingUnit"), false, "no fictional chopper")

    -- A baler processing a secondary product must not decide the main crop.
    local straw = modMachine("harvesters", {[1] = true}, grainHeader)
    straw.spec_cutter = {}
    straw.spec_baler = {fillUnitIndex = 2, buffer = {fillUnitIndex = 3}}
    straw.spec_pipe = {dischargeNodeIndex = 1}
    profile = prepare(straw)
    equal(profile.id, "grain", "secondary baler preserves the grain profile")
    equal(profile.unloading, "auger", "secondary baler preserves the main outlet")
    equal(C.hasComponent(straw, "threshingSeparationUnit"), true, "drum remains serviceable")
    equal(C.hasComponent(straw, "cottonPickingUnit"), false, "no picker for a straw baler")
    equal(ADS_Consumables.getHarvestLubricationComponent(straw, "harvestProcessingLubrication"),
        "threshingSeparationUnit", "processor grease still belongs to the drum")

    local custom = modMachine("misc", {[6] = true})
    custom.spec_cutter = {}
    custom.spec_baler = {fillUnitIndex = 2}
    equal(prepare(custom).id, "generic", "secondary baler cannot identify an unknown map product")
    equal(C.getSystemComponentCount(custom, "harvest"), 1, "only the drive is confirmed")
    custom.spec_baler.fillUnitIndex = 1
    equal(prepare(custom).id, "generic", "baling an unknown product alone does not establish cotton")

    local picker = modMachine("misc", {[7] = true})
    picker.spec_cutter = {}
    picker.spec_baler = {fillUnitIndex = 1}
    equal(prepare(picker).unloading, "module", "cotton fed directly to the chamber")
    picker.spec_baler = {fillUnitIndex = 2, buffer = {fillUnitIndex = 1}}
    equal(prepare(picker).unloading, "module", "cotton fed through a dedicated buffer")
    equal(C.hasComponent(picker, "cottonModuleHandlingUnit"), true, "buffered module unit installed")
    picker.spec_baler.buffer.fillUnitIndex = 3
    equal(prepare(picker).id, "generic", "unrelated baler cannot prove an integrated cotton picker")
    picker.xmlFile = {getValue = function(_, key)
        if key == ADS_VehicleProfile.HARVEST_XML_KEY .. "#id" then return "cotton" end
    end}
    profile = prepare(picker)
    equal(profile.id, "cotton", "author can identify a picker independently of the press")
    equal(profile.cottonModule, nil, "secondary press animations stay outside the cotton profile")
    equal(C.hasComponent(picker, "cottonModuleHandlingUnit"), false, "no module unit for an unrelated press")

    local dual = vehicle("harvesters")
    local node = {fillUnitIndex = 2}
    dual.getCurrentDischargeNode = function() return node end
    local function transfer() return 20, true, false end
    ADS_VehicleState.discharge(dual, transfer, node, 20)
    sample(dual)
    local hs = dual.spec_AdvancedDamageSystem.harvestState
    equal(hs.isUnloadingActive, false, "secondary tank cannot engage main outlet")
    equal(hs.isUnloading, false, "secondary tank cannot report crop flow")
    node.fillUnitIndex = 1
    ADS_VehicleState.discharge(dual, transfer, node, 20)
    sample(dual)
    equal(hs.isUnloadingActive, true, "main outlet engaged")
    equal(hs.isUnloading, true, "main outlet crop flow")

    local auxiliary = modMachine("misc", {[1] = true}, grainHeader)
    auxiliary.spec_dischargeable.dischargeNodes[1].fillUnitIndex = 2
    auxiliary.spec_pipe = {dischargeNodeIndex = 1}
    profile = prepare(auxiliary)
    equal(profile.id, "generic", "auxiliary outlet cannot identify grain harvesting")
    equal(profile.unloading, "none", "an outlet on another fill unit does not unload the crop")

    -- A crop conveyor is identifiable even when the map crop and processor are unknown.
    local belt = modMachine("misc", {[6] = true})
    belt.spec_dischargeable.dischargeNodes = {{fillUnitIndex = 2}, {fillUnitIndex = 1}}
    belt.spec_conveyorBelt = {dischargeNodeIndex = 2}
    profile = prepare(belt)
    equal(profile.id, "generic", "conveyor does not identify a processor")
    equal(profile.unloading, "conveyor", "belt outlet points at the main crop unit")
    equal(C.getSystemComponentCount(belt, "harvest"), 2, "only drive and conveyor installed")
    equal(C.hasComponent(belt, "unloadingConveyor"), true, "conveyor is serviceable")
    local grease = ADS_Consumables
    local driveKey, processorKey, outletKey = unpack(grease.HARVEST_LUBRICATION_KEYS)
    grease.initializeState(belt)
    local points = belt.spec_AdvancedDamageSystem.consumables
    equal(points[processorKey], nil, "no invented processing grease")
    equal(points[outletKey].tier, "LIZARD", "standard conveyor material")
    equal(grease.isConsumableApplicable(belt, "workUnitLubrication"), false, "no duplicate work-unit grease")
    belt.getCurrentDischargeNode = function(self) return self.spec_dischargeable.dischargeNodes[2] end
    sample(belt)
    equal(C.isComponentActive(belt, "unloadingConveyor"), true, "main hopper discharge engages conveyor")
    grease.updateWorkUnitLubrication(belt, 0.01, {isUnderRoof = true})
    assert(points[outletKey].level < 1, "engaged belt consumes its own grease")
    belt.spec_conveyorBelt.dischargeNodeIndex = 1
    equal(prepare(belt).unloading, "unknown", "a different main outlet cannot validate an auxiliary belt")
    grease.reconcileHarvestLubrication(belt)
    equal(C.hasComponent(belt, "unloadingConveyor"), false, "no component for an auxiliary conveyor")
    equal(points[outletKey], nil, "no auxiliary belt grease")
    assert(points[driveKey], "changing the outlet preserves the drive")
    belt.spec_conveyorBelt = nil
    equal(prepare(belt).unloading, "unknown", "a plain discharge node does not prove a conveyor")
    belt.xmlFile = {getValue = function(_, key)
        if key == ADS_VehicleProfile.HARVEST_CONVEYOR_XML_KEY then return true end
    end}
    equal(prepare(belt).unloading, "conveyor", "declared custom conveyor on the main crop outlet")
    belt.spec_dischargeable.dischargeNodes[2] = nil
    equal(prepare(belt).unloading, "none", "a conveyor declaration still needs a main crop outlet")

    local directBelt = modMachine("misc", {[6] = true}, nil, true)
    directBelt.spec_conveyorBelt = {dischargeNodeIndex = 1}
    directBelt.spec_dischargeable.currentDischargeState = Dischargeable.DISCHARGE_STATE_OFF
    prepare(directBelt)
    sample(directBelt)
    equal(C.isComponentActive(directBelt, "unloadingConveyor"), true, "direct belt runs with the harvest drive")
    equal(directBelt:addBreakdown("UNLOADING_CONVEYOR_FAILURE"), true, "confirmed belt can fail")
    equal(C.replaceComponent(directBelt, "unloadingConveyor", "OEM", {defectMultiplier = 0}), true,
        "confirmed belt uses the standard replacement procedure")

    local conflicting = modMachine("harvesters", {[1] = true, [3] = true}, grainHeader)
    conflicting.spec_pipe = {dischargeNodeIndex = 1}
    equal(prepare(conflicting).id, "generic", "conflicting primary products override the generic shop category")
    equal(C.getSystemComponentCount(conflicting, "harvest"), 1, "only independent drive evidence survives conflict")

    local root = modMachine("misc", {[6] = true})
    root.spec_cutter = {fruitTypeIndices = {4}, fruitTypeConverters = {[4] = {fillTypeIndex = 6}}}
    equal(prepare(root).id, "rootCrop", "built-in root cutter conversion identifies an unknown map product")
    equal(C.hasComponent(root, "unloadingConveyor"), false, "outlet alone is insufficient conveyor evidence")
    root.spec_conveyorBelt = {dischargeNodeIndex = 1}
    equal(prepare(root).unloading, "conveyor", "conveyor attached to primary crop outlet")
    equal(C.hasComponent(root, "unloadingConveyor"), true, "inferred conveyor component installed")
    root.spec_conveyorBelt = nil
    root.spec_trailer = {tipSides = {{dischargeNodeIndex = 1, animation = {name = "tipCrop"}}}}
    equal(prepare(root).unloading, "tipper", "main crop hopper tip animation confirms mechanical unloading")
    equal(C.hasComponent(root, "hopperUnloadingMechanism"), true, "existing tipper component applies to root-crop machine")

    generic.xmlFile = {getValue = function(_, key)
        if key == ADS_VehicleProfile.HARVEST_XML_KEY .. "#hasHarvestDrive" then return false end
    end}
    equal(prepare(generic).hasHarvestDrive, false, "explicit author exclusion removes the generic drive")
    equal(C.getSystemComponentCount(generic, "harvest"), 0, "excluded drive leaves no generic system")
    generic.spec_conveyorBelt = {dischargeNodeIndex = 1}
    equal(prepare(generic).unloading, "conveyor", "main belt is independent of the drive override")
    equal(C.getSystemComponentCount(generic, "harvest"), 1, "only the conveyor remains")
    grease.initializeState(generic)
    equal(grease.isConsumableApplicable(generic, driveKey), false, "no grease for the excluded drive")
    equal(grease.isConsumableApplicable(generic, outletKey), true, "standalone conveyor can be greased")
    equal(grease.isConsumableApplicable(generic, "workUnitLubrication"), false, "standalone belt replaces legacy grease")

    g_fillTypeManager, g_fruitTypeManager, AttacherJoints = oldFillTypeManager, oldFruitTypeManager, oldAttacherJoints
end

for _, category in ipairs({"harvesters", "riceHarvesters", "forageHarvesters", "potatoHarvesting", "sugarcaneHarvesters", "grapeHarvesters", "cottonHarvesters", "misc"}) do
    local v = vehicle(category)
    for _, id in ipairs(ids) do
        equal(C.hasComponent(v, id), category == "harvesters" or category == "riceHarvesters" or ((category == "forageHarvesters" or category == "potatoHarvesting" or category == "sugarcaneHarvesters" or category == "grapeHarvesters" or category == "cottonHarvesters") and id == "harvestDrive"), category .. " scope " .. id)
    end
end
do
    local grease, profile = ADS_Consumables, ADS_VehicleProfile
    local combine = vehicle("harvesters")
    local weight = {componentMass = 21.845, configurations = {[2] = 18}, fillUnitMassData = {mass = 1}}
    stores.harvesters.specs = {weight = weight}
    combine.configurations = {component = 1}
    function combine:getTotalMass() return self.loadedMass end
    -- First access after loading a save with 20,000 L of wheat must also be safe.
    for _, mass in ipairs({37.445, 21.845, 37.445, 21.845}) do
        combine.loadedMass = mass
        for i, key in ipairs(grease.HARVEST_LUBRICATION_KEYS) do
            near(grease.getLubricationPointGrams(combine, key), ({60, 90, 30})[i] * math.sqrt(21.845 / 8),
                "crop-independent capacity " .. key)
        end
        near(profile.getOwnMassTons(combine), mass, "existing non-grease sizing is unchanged")
    end
    combine.configurations.component = 2
    weight.wheelMassDefaultConfig = 0.5
    profile.refreshCatalog(combine)
    near(profile.getGreaseMassTons(combine), 18.5, "selected store components and fallback wheels in tonnes")

    -- FS25 includes configured ballast in getDefaultMass, but only the server adds wheels to the field.
    for _, server in ipairs({true, false}) do
        local reads = 0
        combine.isServer, combine.defaultMass = server, server and 20 or 19
        combine.finishedLoading = false
        function combine:getDefaultMass() return self.finishedLoading and 19 or 18 end
        combine.spec_wheels = {wheels = {}}
        profile.refreshCatalog(combine)
        near(profile.getGreaseMassTons(combine), 18, "provisional mass before native post-load")
        combine.finishedLoading = true
        local function wheelMass() reads = reads + 1; return 0.5 end
        combine.spec_wheels = {wheels = {{getMass = wheelMass}, {getMass = wheelMass}}}
        for i = 1, 3 do near(profile.getGreaseMassTons(combine), 20, "selected wheels counted once on both peers") end
        equal(reads, 2, "one wheel scan per profile")
        combine.spec_wheels.wheels[2].getMass = function() return 1 end
        profile.refreshCatalog(combine)
        near(grease.getLubricationPointGrams(combine, "harvestDriveLubrication"), 60 * math.sqrt(20.5 / 8),
            "new wheel package resizes the point")
    end
    local implement = {spec_AdvancedDamageSystemImplement = {}, configFileName = "testHeader",
        getTotalMass = function() error("grease must never sample live payload") end}
    stores.testHeader = {specs = {weight = 4250}}
    near(profile.getGreaseMassTons(implement), 4.25, "numeric implement weight in kilograms")
    implement.configurations = {design = 2}
    implement.spec_wheels = combine.spec_wheels
    stores.testHeader.specs.weight = {storeDataMin = 4250, storeDataConfigs = {{name = "design", index = 2, value = 5}}}
    profile.refreshCatalog(implement)
    near(profile.getGreaseMassTons(implement), 5, "complete store configuration already includes wheels")
    stores.testHeader = nil
    profile.refreshCatalog(implement)
    near(profile.getGreaseMassTons(implement), 1, "missing dry weight uses a stable default")
end
local header = vehicle("headers", false)
for _, id in ipairs(ids) do equal(C.hasComponent(header, id), false, "header excludes " .. id) end
local noDischarge = vehicle("harvesters", true, false)
equal(C.hasComponent(noDischarge, "harvestDrive"), true, "combine without unloading keeps drive")
equal(C.hasComponent(noDischarge, "unloadingAuger"), false, "no fictional auger")

local v = vehicle("harvesters")
local spec = v.spec_AdvancedDamageSystem
local function value(id)
    local effect = P.resolveEffect(v, id)
    if effect ~= nil and type(effect.value) == "boolean" then return effect.value and 1 or 0 end
    return effect ~= nil and effect.value or 0
end
local function reset()
    spec.activeBreakdowns = {}
    for _, id in ipairs(ids) do spec.components[id].resource = 1; spec.components[id].stress = 0 end
    P.invalidateResolvedEffects(v)
    v.turnedOn = true
end
for index, id in ipairs(ids) do
    reset()
    spec.components[id].resource = index == 3 and 0.36 or 0.31
    P.invalidateResolvedEffects(v)
    near(value(effects[index]), 0, "no early wear penalty " .. id)
    spec.components[id].resource = 0
    P.invalidateResolvedEffects(v)
    near(value(effects[index]), ({-0.15, -0.12, -0.25})[index], "fully worn " .. id)
    equal(v:addBreakdown(failures[index]), true, "failure accepted " .. id)
    near(value(effects[index]), ({-0.15, -0.17, -0.25})[index], "wear/fault aggregation " .. id)
    spec.activeBreakdowns[failures[index]].breakdownProgress = 0.99
    P.invalidateResolvedEffects(v)
    near(value(index == 3 and "UNLOADING_AUGER_FAILURE" or "HARVEST_PROCESSING_FAILURE"), 0, "no premature stop")
    spec.activeBreakdowns[failures[index]].breakdownProgress = 1
    P.invalidateResolvedEffects(v)
    near(value(effects[index]), ({-0.50, -0.40, -0.80})[index], "terminal effect " .. id)
    near(value(index == 3 and "UNLOADING_AUGER_FAILURE" or "HARVEST_PROCESSING_FAILURE"), 1, "terminal stop")
    local d = P.getConditionDefinition(failures[index])
    equal(d.componentId, id, "fault ownership")
    equal(#d.inspection, index == 3 and 1 or 0, "only auger has an accessible visual clue")
    equal(#d.indicators, index == 2 and 2 or (index == 1 and 1 or 0), "grain warnings only apply to threshing")
end
local forage = vehicle("forageHarvesters")
for _, failure in ipairs(failures) do
    equal(forage:addBreakdown(failure), failure == "HARVEST_DRIVE_FAILURE", "forage only shares the drive " .. failure)
end

reset()
spec.components.harvestDrive.resource = 0
P.invalidateResolvedEffects(v)
local speed, limited = P.getSpeedLimitOverwrite(v, function() return 10, true end, true)
near(speed, 8.5, "working limit changes once")
equal(limited, true, "native working flag preserved")
v.turnedOn = false
near(P.getSpeedLimitOverwrite(v, function() return 40, false end), 40, "transport unchanged")
v.turnedOn = true
v.spec_attacherJoints = {attachedImplements = {{object = {speedLimit = 10, getIsLowered = function() return true end}}}}
near(ADS_AIWorker.getAiWorkerImplementSpeedLimit(v), 8.5, "ADS worker respects working reduction")
reset()
spec.components.threshingSeparationUnit.resource = 0
P.invalidateResolvedEffects(v)
local result = P.addCutterAreaOverwrite(v, function(self, area, liters)
    equal(area, 2, "area preserved")
    return liters * self.spec_combine.threshingScale
end, 2, 100)
near(result, 79.2, "yield scales accepted liters")
near(v.spec_combine.threshingScale, 0.9, "factory threshing scale restored")
reset()
spec.components.unloadingAuger.resource = 0
P.invalidateResolvedEffects(v)
near(P.getDischargeNodeEmptyFactorOverwrite(v, function() return 100 end, {}), 75, "unloading throughput")

reset()
v:addBreakdown("HARVEST_DRIVE_FAILURE")
spec.activeBreakdowns.HARVEST_DRIVE_FAILURE.breakdownProgress = 1
P.invalidateResolvedEffects(v)
equal(P.getCanBeTurnedOnOverwrite(v, function() return true end), false, "terminal drive blocks start")
local cutter = {spec_cutter = {workAreaParameters = {combineVehicle = v}}, turnedOn = true,
    getIsTurnedOn = function(self) return self.turnedOn end,
    setIsTurnedOn = function(self, on) self.turnedOn = on end}
v.spec_combine.attachedCutters = {[cutter] = true}
local area, liters = Cutter.processCutterArea(cutter)
equal(area, 0, "failed combine prevents native crop removal")
equal(liters, 0, "failed header returns no material")
P.EffectRegistry.HARVEST_PROCESSING_FAILURE.handler.apply(v, {}, {})
for _, fn in pairs(spec.activeFunctions) do fn(v, 100) end
equal(v.turnedOn, false, "periodic stop shuts down combine")
equal(cutter.turnedOn, false, "periodic stop shuts down native cutter")
local other = {spec_cutter = {}}
near(Cutter.processCutterArea(other), 12, "unassociated header unchanged")
equal(P.getIsDischargeNodeActiveOverwrite(v, function() return true end, {}), true, "drive failure leaves unloading available")
equal(C.replaceComponent(v, "harvestDrive", "OEM", {defectMultiplier = 0}), true, "terminal replacement")
equal(P.getCanBeTurnedOnOverwrite(v, function() return true end), true, "replacement unlocks harvesting")
reset()
v:addBreakdown("UNLOADING_AUGER_MALFUNCTION")
spec.activeBreakdowns.UNLOADING_AUGER_MALFUNCTION.breakdownProgress = 1
P.invalidateResolvedEffects(v)
equal(P.getIsDischargeNodeActiveOverwrite(v, function() return true end, {}), false, "auger failure blocks unloading")
equal(P.getCanBeTurnedOnOverwrite(v, function() return true end), true, "auger failure leaves harvesting available")

local function step(id, active, running, roof, vibration, greaseFactor)
    local subject = vehicle("harvesters")
    local state = subject.spec_AdvancedDamageSystem
    state.components = {[id] = {resource = 1, stress = 0, partType = "OEM"}}
    subject.motorRunning = running
    state.harvestState.isDriveActive = active
    state.harvestState.isUnloadingActive = active
    state.isUnderRoof = roof
    state.factorFrame = {values = {vibration = vibration or 0}}
    if greaseFactor ~= nil then state.factorFrame.values[greaseFactor] = 1 end
    C.update(subject, 1000)
    return 1 - state.components[id].resource, state.components[id].stress
end
local splitFactors = {"harvestDriveLubricationDeficit", "harvestProcessingLubricationDeficit", "harvestUnloadingLubricationDeficit"}
for i, id in ipairs(ids) do
    local activeLoss = step(id, true, true, false)
    near(step(id, false, true, false) / activeLoss, ({0.12, 0.07, 0.07})[i], "exclusive idle rate " .. id)
    near(step(id, false, false, false) / activeLoss, ({0.10, 0.05, 0.05})[i], "exclusive passive rate " .. id)
    near(step(id, false, false, true), 0, "roof protects passive wear")
    local passiveLoss, passiveStress = step(id, false, false, false, 1)
    near(passiveLoss, step(id, false, false, false), "passive excludes vibration")
    near(passiveStress, 0, "passive invents no stress")
    local idleLoss, idleStress = step(id, false, true, false, 1)
    near(idleLoss, step(id, false, true, false), "idle excludes vibration")
    near(idleStress, 0, "idle vibration creates no stress")
    local activeVibLoss, activeVibStress = step(id, true, true, false, 1)
    equal(activeVibLoss > activeLoss, true, "active accepts vibration")
    equal(activeVibStress > 0, true, "active vibration creates stress")
    for j, factor in ipairs(splitFactors) do
        local loss, stress = step(id, true, true, false, 0, factor)
        near(loss / activeLoss, i == j and ({7, 9, 7})[i] or 1, "isolated active grease penalty " .. id .. " " .. factor)
        equal(stress > 0, i == j, "isolated grease stress " .. id .. " " .. factor)
    end
end
for i, id in ipairs(ids) do
    local stressed = vehicle("harvesters")
    local state = stressed.spec_AdvancedDamageSystem
    state.components = {[id] = {resource = 0.01, stress = 1, partType = "OEM"}}
    state.harvestState.isDriveActive, state.harvestState.isUnloadingActive = true, true
    C.update(stressed, 1000)
    equal(stressed:hasBreakdown(failures[i]), true, "stress triggers owned failure " .. id)
    equal(stressed.dirtyCount > 0, true, "stress changes synchronize " .. id)
end
v.turnedOn = true
v.spec_combine.lastCuttersAreaTime = g_currentMission.time
sample(v)
near(spec.harvestState.groundWetness, 0.8, "cached native ground wetness")
near(spec.harvestState.cropLoad, 0.5, "ordinary crop load")
do
    local subject = vehicle("harvesters")
    local state = subject.spec_AdvancedDamageSystem
    ADS_Consumables.initializeState(subject)
    local point = state.consumables.harvestProcessingLubrication
    local function loss(processing, signal, motor)
        local reads = 0
        subject.getCombineLoadPercentage = nil
        if signal ~= "absent" then
            function subject:getCombineLoadPercentage()
                reads = reads + 1
                return signal
            end
        end
        subject.spec_combine.lastCuttersAreaTime = processing and g_currentMission.time or -10000
        state.dynamicMotorLoad = motor
        sample(subject)
        equal(state.harvestState.isProcessing, processing, "crop event gates the load estimate")
        point.level = 1
        ADS_Consumables.updateWorkUnitLubrication(subject, 0.1 / ADS_Config.getConsumablesWearIntervalHours(),
            {isUnderRoof = true})
        equal(reads, processing and signal ~= "absent" and 1 or 0, "only the snapshot queries cutter load")
        ADS_Factors.update(subject, 250, false)
        local wetLoad = type(signal) == "number" and signal or 1
        near(ADS_Factors.get(subject, "wetCrop"), processing and 0.8 * wetLoad or 0, "wet crop wear is unchanged")
        return 1 - point.level
    end
    local light = loss(true, 0, 0.2)
    near(loss(true, nil, 0.2), light, "nil signal uses the same motor estimate as zero")
    near(loss(true, "absent", 0.2), light, "missing method uses motor load")
    local heavy = loss(true, 0.8, 0.2)
    equal(heavy > light, true, "valid positive cutter load takes precedence")
    near(loss(true, nil, 0.8), heavy, "fallback follows changing motor load")
    local idle = loss(false, nil, 0.2)
    equal(idle < light, true, "idle drive has no processing load")
    near(loss(false, nil, 0.9), idle, "uphill without crop ignores high motor load")
    near(loss(false, 0, 0.9), idle, "zero signal without crop")
    near(loss(false, 0.8, 0.9), idle, "positive signal without crop")
    near(loss(false, "absent", 0.9), idle, "missing method without crop")
end
local greaseMode = upvalue(ADS_Consumables.updateWorkUnitLubrication, "calculateWorkUnitLubricationMultipliers")
local legacyHarvester = vehicle("misc")
local legacyState = legacyHarvester.spec_AdvancedDamageSystem
legacyHarvester.turnedOn = false
legacyState.harvestState.isDriveActive, legacyState.harvestState.isProcessing, legacyState.isHarvesting = false, false, false
legacyState.harvestState.isUnloadingActive, legacyState.harvestState.isUnloading = true, false
local _, rate, _, _, _, working = greaseMode(legacyHarvester, legacyState, {isUnderRoof = true})
near(rate, ADS_Config.CONSUMABLES.WORK_UNIT_LUBRICATION.RUNNING, "enabled empty auger consumes running grease")
equal(working, false, "empty auger has no crop-flow grease rate")
legacyState.harvestState.isUnloading = true
_, rate, _, _, _, working = greaseMode(legacyHarvester, legacyState, {isUnderRoof = true})
equal(working, true, "actual discharge activates working grease rate")
legacyState.harvestState.isUnloadingActive, legacyState.harvestState.isUnloading = false, false
_, rate = greaseMode(legacyHarvester, legacyState, {isUnderRoof = true})
near(rate, ADS_Config.CONSUMABLES.WORK_UNIT_LUBRICATION.IDLE, "disabled unloading returns to grease idle")
local evaluate = upvalue(ADS_Factors.update, "evaluateWorkProcessFactors")
local frame = {values = {}}
local context = {isMotorStarted = true, isElectric = false, isTurnedOn = false, isHarvesting = true,
    harvestGroundWetness = 0.8, harvestCropLoad = 0.5,
    capabilities = {workUnitLubricationEnabled = true}, workUnitLubricationLevel = 0.25}
evaluate(frame, context)
near(frame.values.wetCrop, 0.4, "wet crop intensity includes actual flow/load")
near(frame.values.workUnitLubricationDeficit, 0.5, "grease deficit independent of main switch")
context.isHarvesting = false; context.workUnitLubricationLevel = 0
frame = {values = {}}; evaluate(frame, context)
equal(frame.values.wetCrop, nil, "no wet crop with empty mechanism")
near(frame.values.workUnitLubricationDeficit, 1, "empty grease full deficit")
context.workUnitLubricationLevel = 0.5
frame = {values = {}}; evaluate(frame, context)
near(frame.values.workUnitLubricationDeficit or 0, 0, "half-full grease protected")
context.capabilities.harvestProfile = spec.adsVehicleCapabilities.harvestProfile
context.hasSplitHarvestGrease = true
context.workUnitLubricationLevel = 0
context.harvestDriveLubricationLevel = 0.25
context.harvestProcessingLubricationLevel = 0
context.harvestUnloadingLubricationLevel = 0.5
frame = {values = {}}; evaluate(frame, context)
equal(frame.values.workUnitLubricationDeficit, nil, "legacy grease level does not affect a split profile")
near(frame.values.harvestDriveLubricationDeficit, 0.5, "drive has its own level")
near(frame.values.harvestProcessingLubricationDeficit, 1, "empty processing grease has full penalty")
near(frame.values.harvestUnloadingLubricationDeficit or 0, 0, "half-full unloading grease protected")

-- A saved work-unit level remains in storage when the last split point is disabled.
do
    local subject = vehicle("harvesters")
    local state = subject.spec_AdvancedDamageSystem
    local catalog = state.vehicleProfile.catalogValues
    local grease, factors = ADS_Consumables, ADS_Factors
    for _, id in ipairs({"harvestDrive", "threshingSeparationUnit", "unloadingAuger"}) do
        catalog["components." .. id] = false
    end
    grease.initializeState(subject)
    state.consumables.workUnitLubrication.level = 0
    equal(grease.isConsumableApplicable(subject, "workUnitLubrication"), false, "legacy point remains hidden")
    for _, key in ipairs(grease.HARVEST_LUBRICATION_KEYS) do
        equal(state.consumables[key], nil, "disabled point absent: " .. key)
    end
    factors.update(subject, 250, false)
    near(factors.get(subject, "workUnitLubricationDeficit"), 0, "no deficit from the hidden legacy point")
    for _, factor in ipairs(splitFactors) do near(factors.get(subject, factor), 0, "disabled " .. factor) end

    catalog["components.harvestDrive"] = true
    grease.reconcileHarvestLubrication(subject)
    state.consumables.harvestDriveLubrication.level = 0.25
    factors.update(subject, 250, false)
    near(factors.get(subject, "harvestDriveLubricationDeficit"), 0.5, "only the restored drive contributes")
    near(factors.get(subject, "workUnitLubricationDeficit"), 0, "restored drive does not revive legacy grease")

    grease.initializeState(legacyHarvester)
    equal(grease.isConsumableApplicable(legacyHarvester, "workUnitLubrication"), true, "ordinary shared point")
    legacyState.consumables.workUnitLubrication.level = 0
    factors.update(legacyHarvester, 250, false)
    near(factors.get(legacyHarvester, "workUnitLubricationDeficit"), 1, "an applicable empty point keeps its deficit")
end

reset()
for i, id in ipairs(ids) do spec.components[id].resource = 0.30 + i * 0.1; spec.components[id].stress = i * 0.1 end
v:addBreakdown("HARVEST_DRIVE_FAILURE")
spec.activeBreakdowns.HARVEST_DRIVE_FAILURE.breakdownProgress = 0.5
v:addBreakdown("HARVEST_PROCESSING_SYSTEM_WEAR")
spec.activeBreakdowns.HARVEST_PROCESSING_SYSTEM_WEAR.breakdownProgress = 0.75
v:addBreakdown("UNLOADING_AUGER_MALFUNCTION")
spec.activeBreakdowns.UNLOADING_AUGER_MALFUNCTION.breakdownProgress = 1
P.invalidateResolvedEffects(v)
local xml = {values = {}}
function xml:setValue(k, x) self.values[k] = x end
function xml:getValue(k, fallback) if self.values[k] ~= nil then return self.values[k] end return fallback end
C.saveState(v, xml, "ads")
P.saveState(v, xml, "ads")
local restored = vehicle("riceHarvesters")
C.loadState(restored, xml, "ads")
P.loadState(restored, xml, "ads")
for i, id in ipairs(ids) do
    near(restored.spec_AdvancedDamageSystem.components[id].resource, spec.components[id].resource, "save resource " .. id)
    near(restored.spec_AdvancedDamageSystem.activeBreakdowns[failures[i]].breakdownProgress,
        spec.activeBreakdowns[failures[i]].breakdownProgress, "save failure " .. id)
end
local stream, cursor = {}, 1
local function write(_, x) stream[#stream + 1] = x; return x end
local function read() local x = stream[cursor]; cursor = cursor + 1; return x end
streamWriteUInt8, streamWriteString, streamWriteBool = write, write, write
streamReadUInt8, streamReadString, streamReadBool = read, read, read
bitAND = function(a, b) return a == b and b or 0 end
for _, update in ipairs({false, true}) do
    stream, cursor = {}, 1
    if update then C.writeUpdateStream(v, 1, 4); P.writeUpdateStream(v, 1, 8)
    else C.writeStream(v, 1); P.writeStream(v, 1) end
    if update then C.readUpdateStream(restored, 1); P.readUpdateStream(restored, 1)
    else C.readStream(restored, 1); P.readStream(restored, 1) end
    equal(cursor, #stream + 1, "component/performance stream symmetry")
    for i, id in ipairs(ids) do
        near(restored.spec_AdvancedDamageSystem.components[id].stress, spec.components[id].stress, "network stress " .. id)
        near(restored.spec_AdvancedDamageSystem.activeBreakdowns[failures[i]].breakdownProgress,
            spec.activeBreakdowns[failures[i]].breakdownProgress, "network failure " .. id)
    end
end
xml.values["ads#componentStateVersion"] = 5
xml.values["ads#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
local legacy = vehicle("harvesters")
C.loadState(legacy, xml, "ads")
for _, id in ipairs(ids) do
    near(legacy.spec_AdvancedDamageSystem.components[id].resource, 0.8, "old save inherits condition " .. id)
    near(legacy.spec_AdvancedDamageSystem.components[id].stress, 0, "old save invents no stress")
end
-- Forage has three units sharing engagement, but no grain processing or auger.
local forageIds = {"harvestDrive", "forageChoppingUnit", "forageDischargeUnit"}
local forageFailures = {"HARVEST_DRIVE_FAILURE", "FORAGE_CHOPPING_UNIT_FAILURE", "FORAGE_DISCHARGE_UNIT_FAILURE"}
for _, category in ipairs({"harvesters", "riceHarvesters", "forageHarvesters", "potatoHarvesting", "sugarcaneHarvesters", "grapeHarvesters", "cottonHarvesters", "misc"}) do
    local subject = vehicle(category)
    for _, id in ipairs({"forageChoppingUnit", "forageDischargeUnit"}) do
        equal(C.hasComponent(subject, id), category == "forageHarvesters", "forage-specific scope " .. category .. " " .. id)
    end
end
local forageWithoutDischarge = vehicle("forageHarvesters", true, false)
equal(C.hasComponent(forageWithoutDischarge, "forageChoppingUnit"), true, "chopping without native output remains installed")
equal(C.hasComponent(forageWithoutDischarge, "forageDischargeUnit"), false, "no invented blower without native output")
for _, id in ipairs(forageIds) do equal(C.hasComponent(header, id), false, "unmotorized header excludes forage unit") end
local f = vehicle("forageHarvesters")
local fs = f.spec_AdvancedDamageSystem
local function forageValue(id)
    local effect = P.resolveEffect(f, id)
    if effect ~= nil and type(effect.value) == "boolean" then return effect.value and 1 or 0 end
    return effect ~= nil and effect.value or 0
end
local function forageReset()
    fs.activeBreakdowns = {}
    for _, id in ipairs(forageIds) do fs.components[id].resource = 1; fs.components[id].stress = 0 end
    f.motorRunning, f.turnedOn = true, true
    sample(f)
    P.invalidateResolvedEffects(f)
end
for i, id in ipairs(forageIds) do
    forageReset()
    equal(C.isComponentActive(f, id), true, "empty enabled forage unit is active " .. id)
    f.spec_dischargeable.currentDischargeState = Dischargeable.DISCHARGE_STATE_OFF
    sample(f)
    equal(C.isComponentActive(f, id), true, "blower engagement is independent of discharge state " .. id)
    f.turnedOn = false; sample(f)
    equal(C.isComponentActive(f, id), false, "main switch stops forage unit " .. id)
    f.turnedOn = true; sample(f)
    fs.components[id].resource = i == 3 and 0.36 or 0.31
    P.invalidateResolvedEffects(f)
    near(forageValue("HARVEST_WORK_SPEED_MODIFIER"), 0, "no early forage wear penalty")
    fs.components[id].resource = 0
    P.invalidateResolvedEffects(f)
    near(forageValue("HARVEST_WORK_SPEED_MODIFIER"), ({-0.15, -0.25, -0.20})[i], "forage wear limits productivity " .. id)
    near(forageValue("YIELD_REDUCTION_MODIFIER"), 0, "forage wear preserves crop amount")
    near(P.getDischargeNodeEmptyFactorOverwrite(f, function() return 100 end, {}), 100, "forage wear preserves buffer emptying rate")
    fs.components[id].resource = 1; P.invalidateResolvedEffects(f)
    equal(f:addBreakdown(forageFailures[i]), true, "forage owns failure " .. id)
    near(forageValue("HARVEST_WORK_SPEED_MODIFIER"), ({-0.10, -0.15, -0.10})[i], "initial forage failure")
    local failure = fs.activeBreakdowns[forageFailures[i]]
    failure.breakdownProgress = 0.99; P.invalidateResolvedEffects(f)
    near(forageValue("HARVEST_PROCESSING_FAILURE"), 0, "no premature forage lock")
    near(forageValue("FORAGE_DISCHARGE_FAILURE"), 0, "no premature output lock")
    failure.breakdownProgress = 1; P.invalidateResolvedEffects(f)
    near(forageValue("HARVEST_WORK_SPEED_MODIFIER"), ({-0.50, -0.65, -0.60})[i], "terminal forage productivity")
    near(forageValue("HARVEST_PROCESSING_FAILURE"), 1, "each forage terminal failure stops crop input")
    near(forageValue("FORAGE_DISCHARGE_FAILURE"), i == 3 and 1 or 0, "only output failure blocks output")
    equal(P.getIsDischargeNodeActiveOverwrite(f, function() return true end, {}), i ~= 3, "scoped forage output failure")
    equal(P.getCanBeTurnedOnOverwrite(f, function() return true end), false, "terminal forage restart blocked")
    local pick = {spec_cutter = {workAreaParameters = {combineVehicle = f}}, turnedOn = true,
        getIsTurnedOn = function(self) return self.turnedOn end,
        setIsTurnedOn = function(self, on) self.turnedOn = on end}
    f.spec_combine.attachedCutters = {[pick] = true}
    local area, total = Cutter.processPickupCutterArea(pick)
    equal(area, 0, "failed forage pickup cannot remove windrow")
    equal(total, 0, "failed pickup preserves two-result contract")
    area, total = Cutter.processCutterArea(pick)
    equal(area, 0, "failed forage cutter cannot cut standing crop")
    equal(total, 0, "failed cutter preserves two-result contract")
    P.EffectRegistry.HARVEST_PROCESSING_FAILURE.handler.apply(f, {}, {})
    for _, fn in pairs(fs.activeFunctions) do fn(f, 100) end
    equal(f.turnedOn, false, "periodic forage stop")
    equal(pick.turnedOn, false, "periodic forage header stop")
    local d = P.getConditionDefinition(forageFailures[i])
    equal(d.componentId, id, "forage fault ownership")
    equal(#d.indicators, i == 1 and 1 or 0, "shared drive warning is gated by confirmed vine hardware")
    equal(#d.inspection, i == 1 and 0 or 1, "forage clues exclude drive and belts")
    equal(C.replaceComponent(f, id, "OEM", {defectMultiplier = 0}), true, "forage terminal replacement")
    equal(P.getCanBeTurnedOnOverwrite(f, function() return true end), true, "forage replacement unlocks mechanism")
    near(forageValue("FORAGE_DISCHARGE_FAILURE"), 0, "replacement clears discharge lock")
end
forageReset()
for _, id in ipairs(forageIds) do fs.components[id].resource = 0 end
P.invalidateResolvedEffects(f)
near(P.getSpeedLimitOverwrite(f, function() return 10, true end), 7.5, "multiple forage wear limits use strongest bottleneck")
f:addBreakdown("FORAGE_CHOPPING_UNIT_FAILURE")
fs.activeBreakdowns.FORAGE_CHOPPING_UNIT_FAILURE.breakdownProgress = 1; P.invalidateResolvedEffects(f)
near(P.getSpeedLimitOverwrite(f, function() return 10, true end), 3.5, "wear/failure speed limits never sum")
f.turnedOn = false
near(P.getSpeedLimitOverwrite(f, function() return 40, false end), 40, "forage transport speed unchanged")
forageReset()
fs.components.forageChoppingUnit.resource = 0; P.invalidateResolvedEffects(f)
f.spec_attacherJoints = {attachedImplements = {{object = {speedLimit = 10, getIsLowered = function() return true end}}}}
near(ADS_AIWorker.getAiWorkerImplementSpeedLimit(f), 7.5, "forage AI observes productivity limit")
near(P.addCutterAreaOverwrite(f, function(self, area, liters) return liters * self.spec_combine.threshingScale end, 2, 100),
    90, "forage chopping wear never invents yield loss")
local nativeArea, nativeTotal = Cutter.processPickupCutterArea({spec_cutter = {workAreaParameters = {combineVehicle = f}}})
equal(nativeArea, 3, "healthy native pickup delegated")
equal(nativeTotal, 7, "healthy pickup native outputs preserved")

local function forageStep(id, active, running, roof, vibration)
    local subject = vehicle("forageHarvesters")
    local state = subject.spec_AdvancedDamageSystem
    state.components = {[id] = {resource = 1, stress = 0, partType = "OEM"}}
    subject.motorRunning, subject.turnedOn = running, active
    sample(subject)
    state.isUnderRoof = roof
    state.factorFrame = {values = {vibration = vibration or 0}}
    C.update(subject, 1000)
    return 1 - state.components[id].resource, state.components[id].stress
end
for i, id in ipairs(forageIds) do
    local activeLoss = forageStep(id, true, true, false)
    near(activeLoss, 1 / (({70, 80, 100})[i] * 3600), "nominal forage life " .. id)
    near(forageStep(id, false, true, false) / activeLoss, ({0.12, 0.10, 0.08})[i], "forage idle rate " .. id)
    near(forageStep(id, false, false, false) / activeLoss, ({0.10, 0.08, 0.06})[i], "forage passive rate " .. id)
    near(forageStep(id, false, false, true), 0, "roof protects parked forage unit")
    local passiveLoss, passiveStress = forageStep(id, false, false, false, 1)
    near(passiveLoss, forageStep(id, false, false, false), "forage passive ignores vibration")
    near(passiveStress, 0, "forage passive creates no stress")
    local idleLoss, idleStress = forageStep(id, false, true, false, 1)
    near(idleLoss, forageStep(id, false, true, false), "forage idle ignores operating vibration")
    near(idleStress, 0, "forage idle creates no vibration stress")
    local activeVibLoss, activeVibStress = forageStep(id, true, true, false, 1)
    equal(activeVibLoss > activeLoss, true, "forage vibration increases engaged wear")
    equal(activeVibStress > 0, true, "forage vibration creates engaged stress")
    local stressed = vehicle("forageHarvesters")
    local state = stressed.spec_AdvancedDamageSystem
    state.components = {[id] = {resource = 0.01, stress = 1, partType = "OEM"}}
    sample(stressed); C.update(stressed, 1000)
    equal(stressed:hasBreakdown(forageFailures[i]), true, "forage stress triggers correct fault")
    equal(stressed.dirtyCount > 0, true, "forage changes mark state dirty")
end
context.capabilities.harvestProfile = {id = "forage"}
context.isHarvesting = true; context.workUnitLubricationLevel = 0
frame = {values = {}}; evaluate(frame, context)
near(frame.values.wetCrop or 0, 0, "normally wet forage has no wet-crop factor")
near(frame.values.harvestProcessingLubricationDeficit, 1, "forage grease remains active")
context.capabilities.harvestProfile = {id = "grain"}
frame = {values = {}}; evaluate(frame, context)
near(frame.values.wetCrop, 0.4, "grain wet-crop factor preserved")

forageReset()
for i, id in ipairs(forageIds) do
    fs.components[id].resource = 0.3 + i * 0.1; fs.components[id].stress = i * 0.1
    f:addBreakdown(forageFailures[i])
    fs.activeBreakdowns[forageFailures[i]].breakdownProgress = i == 3 and 1 or i * 0.25
end
P.invalidateResolvedEffects(f)
C.saveState(f, xml, "forage"); P.saveState(f, xml, "forage")
local forageRestored = vehicle("forageHarvesters")
C.loadState(forageRestored, xml, "forage"); P.loadState(forageRestored, xml, "forage")
for i, id in ipairs(forageIds) do
    near(forageRestored.spec_AdvancedDamageSystem.components[id].resource, fs.components[id].resource, "forage saved resource")
    near(forageRestored.spec_AdvancedDamageSystem.activeBreakdowns[forageFailures[i]].breakdownProgress,
        fs.activeBreakdowns[forageFailures[i]].breakdownProgress, "forage saved failure")
end
forageRestored.isServer = false
for _, update in ipairs({false, true}) do
    stream, cursor = {}, 1
    if update then C.writeUpdateStream(f, 1, 4); P.writeUpdateStream(f, 1, 8)
    else C.writeStream(f, 1); P.writeStream(f, 1) end
    if update then C.readUpdateStream(forageRestored, 1); P.readUpdateStream(forageRestored, 1)
    else C.readStream(forageRestored, 1); P.readStream(forageRestored, 1) end
    equal(cursor, #stream + 1, "forage read/write stream symmetry")
    for i, id in ipairs(forageIds) do
        near(forageRestored.spec_AdvancedDamageSystem.components[id].stress, fs.components[id].stress, "forage client stress")
        near(forageRestored.spec_AdvancedDamageSystem.activeBreakdowns[forageFailures[i]].breakdownProgress,
            fs.activeBreakdowns[forageFailures[i]].breakdownProgress, "forage client failure")
    end
    local clientBlock = P.resolveEffect(forageRestored, "FORAGE_DISCHARGE_FAILURE")
    equal(clientBlock ~= nil and clientBlock.value, true, "forage client restores terminal output lock")
end
xml.values["forage#componentStateVersion"] = 5
xml.values["forage#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
C.loadState(forageRestored, xml, "forage")
for _, id in ipairs(forageIds) do
    near(forageRestored.spec_AdvancedDamageSystem.components[id].resource, 0.8, "old forage save inherits condition")
    near(forageRestored.spec_AdvancedDamageSystem.components[id].stress, 0, "old forage save invents no stress")
end
local driveDefinition = P.getConditionDefinition("HARVEST_DRIVE_FAILURE")
equal(P.getConditionDefinition("FORAGE_CHOPPING_UNIT_FAILURE").registryId, driveDefinition.registryId + 1, "chopping wire ID appended")
equal(P.getConditionDefinition("FORAGE_DISCHARGE_UNIT_FAILURE").registryId, driveDefinition.registryId + 2, "output wire ID appended")
equal(P.EffectRegistry.FORAGE_DISCHARGE_FAILURE.registryId, P.EffectRegistry.HARVEST_PROCESSING_FAILURE.registryId + 1, "output effect wire ID appended")

-- Real dashboard aggregation uses active fault progress, independent of wear/yield.
local warningVehicle = vehicle("harvesters")
local ws = warningVehicle.spec_AdvancedDamageSystem
local function warning(progress, processing, resource)
    ws.activeBreakdowns = progress ~= nil and {HARVEST_PROCESSING_SYSTEM_WEAR = {breakdownProgress = progress}} or {}
    ws.harvestState.isProcessing = processing
    ws.components.threshingSeparationUnit.resource = resource or 1
    P.invalidateResolvedEffects(warningVehicle)
    P.recalculateAndApplyIndicators(warningVehicle)
    return ws.activeIndicators[P.DASHBOARD.WARNING]
end
for _, resource in ipairs({0, 0.2, 1}) do
    equal(warning(nil, true, resource), nil, "resource alone never lights a warning")
    equal(warning(0.249, true, resource), nil, "warning absent below fault threshold")
    local yellow = warning(0.25, true, resource)
    equal(yellow.color, P.COLORS.WARNING, "warning follows 25% fault progress")
    equal(yellow.withoutHarvest, false, "dedicated drum alert replaces the general buzzer")
    equal(yellow.switchOn(warningVehicle), true, "warning activates during processing")
    equal(warning(0.749, true, resource).color, P.COLORS.WARNING, "warning stays yellow below critical progress")
    equal(warning(0.75, true, resource).color, P.COLORS.CRITICAL, "critical follows 75% fault progress")
    equal(warning(1, false, resource), nil, "no harvest warning outside crop processing")
end
warning(0.75, true)
ws.activeBreakdowns.TRANSMISSION_HYDRAULIC_CONTROL_FAILURE = {breakdownProgress = 0.25}
P.recalculateAndApplyIndicators(warningVehicle)
equal(ws.activeIndicators[P.DASHBOARD.WARNING].color, P.COLORS.CRITICAL, "standard warning keeps highest priority")
equal(ws.activeIndicators[P.DASHBOARD.WARNING].withoutHarvest, P.COLORS.WARNING, "independent warning remains audible")
warning(nil, true, 0)
ws.debugEffects = {YIELD_REDUCTION_MODIFIER = {value = -0.4}}
P.recalculateAndApplyIndicators(warningVehicle)
equal(ws.activeIndicators[P.DASHBOARD.WARNING], nil, "yield loss effect alone never lights warning")
warning(0.75, true, 1)
warningVehicle:removeBreakdown("HARVEST_PROCESSING_SYSTEM_WEAR")
P.recalculateAndApplyIndicators(warningVehicle)
equal(ws.activeIndicators[P.DASHBOARD.WARNING], nil, "repair removes warning")

-- A remote driver has no server crop-intake cache. The existing breakdown
-- stream carries only stage changes, including those inside a single sync step.
do
    local server, client = vehicle("harvesters"), vehicle("harvesters")
    client.isServer = false
    -- The regular lifecycle rebuilds indicators on join and fault transitions.
    -- A crop intake change alone does not cross a breakdown threshold.
    client.reconcileEffectLifecycle = P.recalculateAndApplyIndicators
    client.recalculateAndApplyIndicators = P.recalculateAndApplyIndicators
    local host, remote = server.spec_AdvancedDamageSystem, client.spec_AdvancedDamageSystem
    local fault = {breakdownProgress = 0.24999, componentId = "threshingSeparationUnit"}
    host.activeBreakdowns = {HARVEST_PROCESSING_SYSTEM_WEAR = fault}
    host.harvestState.isProcessing = true
    for _, progress in ipairs({0.74999, 0.24999}) do
        fault.breakdownProgress = progress
        P.saveState(server, xml, "threshing")
        local saved = xml:getValue("threshing#breakdowns")
        assert(not saved:find("tw,", 1, true), "crop intake must not persist")
        equal(ADS_Utils.deserializeBreakdowns(saved).HARVEST_PROCESSING_SYSTEM_WEAR.breakdownProgress,
            progress, "save keeps lamp just below threshold")
    end
    P.initializeSyncState(server)
    local function transfer(stage, join, otherWarning)
        stream, cursor = {}, 1
        if join then
            P.writeStream(server, 1)
            P.readStream(client, 1)
        else
            equal(P.markDirty(server), true, "threshing lamp transition is sent")
            P.writeUpdateStream(server, 1, 8)
            P.readUpdateStream(client, 1)
        end
        equal(cursor, #stream + 1, "threshing stream symmetry")
        equal(P.getThreshingWarningStage(host), stage, "local threshing lamp")
        equal(P.getThreshingWarningStage(remote), stage, "remote threshing lamp")
        if client.configFileName == "harvesters" then
            if join then client:reconcileEffectLifecycle() end
            local general = remote.activeIndicators[P.DASHBOARD.WARNING]
            local expected = stage == 2 and P.COLORS.CRITICAL or stage == 1 and P.COLORS.WARNING or otherWarning
            equal(general and general.color, expected, "remote GENERAL follows the synchronized threshing stage")
        end
        equal(P.markDirty(server), false, "steady lamp never resends its blink")
    end
    transfer(0, true)
    fault.breakdownProgress = 0.25
    transfer(1)
    transfer(1, true)
    host.harvestState.isProcessing = false
    transfer(0)
    host.harvestState.isProcessing = true
    transfer(1)
    fault.breakdownProgress = 0.74999
    transfer(1)
    fault.breakdownProgress = 0.75
    transfer(2)
    transfer(2, true)
    host.activeBreakdowns.TRANSMISSION_HYDRAULIC_CONTROL_FAILURE = {breakdownProgress = 0.25}
    transfer(2)
    equal(remote.activeIndicators[P.DASHBOARD.WARNING].withoutHarvest, P.COLORS.WARNING,
        "remote drum warning preserves the separate transmission alarm")
    host.harvestState.isProcessing = false
    transfer(0, false, P.COLORS.WARNING)
    host.activeBreakdowns.TRANSMISSION_HYDRAULIC_CONTROL_FAILURE = nil
    host.harvestState.isProcessing = true
    transfer(2)
    fault.breakdownProgress = 0.99999
    transfer(2)
    assert(remote.activeBreakdowns.HARVEST_PROCESSING_SYSTEM_WEAR.breakdownProgress < 1, "steady red before stoppage")
    fault.breakdownProgress = 1
    transfer(2)
    equal(remote.activeBreakdowns.HARVEST_PROCESSING_SYSTEM_WEAR.breakdownProgress, 1, "flash on remote stoppage")
    fault.breakdownProgress = 0.75
    host.harvestState.isProcessing = false
    transfer(0)
    fault.breakdownProgress = 1
    transfer(2)
    host.activeBreakdowns = {}
    transfer(0)

    -- Drive engagement already travels with TurnOnVehicle. Only progress
    -- thresholds need to cross the ADS stream, even with no incoming crop.
    local drive = {componentId = "harvestDrive", breakdownProgress = 0.74999}
    host.activeBreakdowns = {HARVEST_DRIVE_FAILURE = drive}
    P.initializeSyncState(server)
    P.saveState(server, xml, "harvestDrive")
    equal(ADS_Utils.deserializeBreakdowns(xml:getValue("harvestDrive#breakdowns")).HARVEST_DRIVE_FAILURE.breakdownProgress,
        drive.breakdownProgress, "save below drive warning threshold")
    transfer(0, true)
    equal(P.getHarvestDriveWarningStage(client), 0, "joining driver below threshold")
    drive.breakdownProgress = 0.75
    transfer(0)
    equal(P.getHarvestDriveWarningStage(client), 1, "engaged drive without crop")
    client.turnedOn = false
    equal(P.getHarvestDriveWarningStage(client), 0, "disengaged drive")
    drive.breakdownProgress = 1
    transfer(0)
    equal(P.getHarvestDriveWarningStage(client), 2, "stoppage persists with drive off")
    transfer(0, true)
    equal(P.getHarvestDriveWarningStage(client), 2, "joining after drive failure")
    host.activeBreakdowns = {}
    transfer(0)
    equal(P.getHarvestDriveWarningStage(client), 0, "repaired drive")

    for _, fields in ipairs({
        {"forageHarvesters", "FORAGE_CHOPPING_UNIT_FAILURE", "forageChoppingUnit"},
        {"beetHarvesters", "ROOT_CROP_CLEANING_UNIT_FAILURE", "rootCropCleaningUnit"},
        {"vegetableHarvesters", "VEGETABLE_HARVESTING_UNIT_FAILURE", "vegetableHarvestingUnit"},
        {"sugarcaneHarvesters", "SUGARCANE_CHOPPING_UNIT_FAILURE", "sugarcaneChoppingUnit"},
        {"grapeHarvesters", "VINE_SHAKING_UNIT_FAILURE", "vineShakingUnit"},
        {"cottonHarvesters", "COTTON_PICKING_UNIT_FAILURE", "cottonPickingUnit"},
        {"cottonHarvesters", "COTTON_PICKING_INTERNAL_FAILURE", "cottonPickingUnit"}
    }) do
        server, client = vehicle(fields[1]), vehicle(fields[1])
        client.isServer = false
        host, remote = server.spec_AdvancedDamageSystem, client.spec_AdvancedDamageSystem
        fault = {breakdownProgress = 0.24999, componentId = fields[3]}
        host.activeBreakdowns = {[fields[2]] = fault}
        host.harvestState.isProcessing = true
        -- Seed the separate baler pose before comparing lamp-only stream changes.
        P.captureCottonModuleState(server)
        P.initializeSyncState(server)
        transfer(0, true)
        equal(remote.activeBreakdowns[fields[2]].breakdownProgress, 0.24999, "no rounding up to first warning")
        fault.breakdownProgress = 0.25
        transfer(1)
        fault.breakdownProgress = 0.74999
        transfer(1)
        fault.breakdownProgress = 0.75
        transfer(2)
        transfer(2, true)
        host.harvestState.isProcessing = false
        transfer(0)
        fault.breakdownProgress = 1
        transfer(2)
        host.activeBreakdowns = {}
        transfer(0)
    end
    host.harvestState.isProcessing = true
    host.activeBreakdowns = {COTTON_MODULE_HANDLING_UNIT_FAILURE = fault, HARVEST_PROCESSING_SYSTEM_WEAR = fault}
    equal(P.getThreshingWarningStage(host), 0, "forming and unrelated drum faults cannot light the cotton picking lamp")
end

-- Execute the actual inspection collector rather than reproduce its rules.
local dialogFile = assert(io.open("gui/dialogs/ADS_InspectionDialog.lua", "r"))
local dialogSource = dialogFile:read("*a"):gsub("\r\n", "\n")
dialogFile:close()
local appendFinding = assert(dialogSource:match("local function appendAdditionalLine%b().-\nend"))
local applyFindings = assert(dialogSource:match("local function applyBreakdownInspectionFindings%b().-\nend"))
local collectFindings = assert(loadstring(appendFinding .. "\n" .. applyFindings
    .. "\nreturn applyBreakdownInspectionFindings"))()
local oldI18n = g_i18n
g_i18n = {getText = function(_, key) return key end}
local function findings(subject)
    local lines = {}
    collectFindings({vehicle = subject}, lines)
    return lines
end
for _, case in ipairs({
    {"harvesters", "unloadingAuger", "UNLOADING_AUGER_MALFUNCTION", 0.50, "ads_inspection_finding_unloading_auger"},
    {"riceHarvesters", "unloadingAuger", "UNLOADING_AUGER_MALFUNCTION", 0.50, "ads_inspection_finding_unloading_auger"},
    {"forageHarvesters", "forageChoppingUnit", "FORAGE_CHOPPING_UNIT_FAILURE", 0.35, "ads_inspection_finding_forage_chopping_unit"},
    {"forageHarvesters", "forageDischargeUnit", "FORAGE_DISCHARGE_UNIT_FAILURE", 0.65, "ads_inspection_finding_forage_discharge_unit"}
}) do
    local subject = vehicle(case[1])
    local state = subject.spec_AdvancedDamageSystem
    local profile = state.adsVehicleCapabilities.harvestProfile
    equal(profile.inspectionAccess[case[2]], true, "conventional service access " .. case[2])
    state.components[case[2]].resource = 0
    equal(#findings(subject), 0, "resource alone creates no visual finding")
    subject:addBreakdown(case[3])
    local fault = state.activeBreakdowns[case[3]]
    fault.breakdownProgress = case[4] - 0.001
    equal(#findings(subject), 0, "no visual clue before threshold")
    fault.breakdownProgress = case[4]
    local lines = findings(subject)
    equal(#lines, 1, "physical clue appears at fault threshold")
    equal(lines[1], case[5], "specific physical clue is displayed")
    state.components[case[2]].resource = 1
    equal(#findings(subject), 1, "visual clue independent of component resource")
    subject.xmlFile = {
        hasProperty = function(_, key) return key == ADS_VehicleProfile.HARVEST_INSPECTION_XML_KEY .. "#" .. case[2] end,
        getValue = function() return false end
    }
    AdvancedDamageSystem.initializeVehicleCapabilities(subject)
    equal(#findings(subject), 0, "inaccessible component has no pre-shift clue")
    equal(P.isEntryApplicable(subject, P.getConditionDefinition(case[3])), true, "inaccessible component can still be diagnosed/repaired")
    subject.xmlFile.getValue = function() return "true" end
    AdvancedDamageSystem.initializeVehicleCapabilities(subject)
    equal(#findings(subject), 1, "explicit service access restores clue")
    state.components[case[2]].resource = 0
    subject:removeBreakdown(case[3])
    equal(#findings(subject), 0, "repair clears physical clue even at zero resource")
end
for _, category in ipairs({"harvesters", "forageHarvesters"}) do
    local subject = vehicle(category)
    subject:addBreakdown("HARVEST_DRIVE_FAILURE")
    subject.spec_AdvancedDamageSystem.activeBreakdowns.HARVEST_DRIVE_FAILURE.breakdownProgress = 1
    equal(#findings(subject), 0, "no drive/belt clue")
end
local hidden = vehicle("harvesters")
hidden:addBreakdown("HARVEST_PROCESSING_SYSTEM_WEAR")
hidden.spec_AdvancedDamageSystem.activeBreakdowns.HARVEST_PROCESSING_SYSTEM_WEAR.breakdownProgress = 1
equal(#findings(hidden), 0, "hidden threshing failure requires workshop diagnosis")
local generic = vehicle("misc")
for _, access in pairs(generic.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.inspectionAccess) do
    equal(access, false, "unknown mechanism has no assumed inspection access")
end
local originalValueTypes = XMLValueType
XMLValueType = {BOOL = "bool", FLOAT = "float", STRING = "string"}
local schemaKeys = {}
ADS_VehicleProfile.registerXMLPaths({register = function(_, valueType, key)
    schemaKeys[key] = valueType
end})
for _, id in ipairs({"unloadingAuger", "forageChoppingUnit", "forageDischargeUnit"}) do
    equal(schemaKeys[ADS_VehicleProfile.HARVEST_INSPECTION_XML_KEY .. "#" .. id], XMLValueType.BOOL,
        "inspection access registered in vehicle XML schema")
end
XMLValueType = originalValueTypes
local absent = vehicle("forageHarvesters", true, false)
equal(absent.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.inspectionAccess.forageDischargeUnit,
    false, "no inspection access for absent blower")
g_i18n = oldI18n

-- Root/vegetable profiles: three installed units, with own mechanism evidence.
local newIds = {"harvestDrive", "rootCropCleaningUnit", "vegetableHarvestingUnit", "unloadingConveyor", "sugarcaneChoppingUnit"}
for _, category in ipairs({"beetHarvesters", "potatoHarvesting", "vegetableHarvesters", "greenBeanHarvesters",
    "peaHarvesters", "spinachHarvesters", "harvesters", "forageHarvesters", "sugarcaneHarvesters", "misc"}) do
    local subject = vehicle(category)
    local root = category == "beetHarvesters" or category == "potatoHarvesting"
    local veg = category == "vegetableHarvesters" or category == "greenBeanHarvesters"
        or category == "peaHarvesters" or category == "spinachHarvesters"
    equal(C.hasComponent(subject, "rootCropCleaningUnit"), root, "root scope " .. category)
    equal(C.hasComponent(subject, "vegetableHarvestingUnit"), veg, "vegetable scope " .. category)
    equal(C.hasComponent(subject, "unloadingConveyor"), root or veg or category == "sugarcaneHarvesters", "conveyor scope " .. category)
    equal(C.hasComponent(subject, "sugarcaneChoppingUnit"), category == "sugarcaneHarvesters", "sugarcane processing scope " .. category)
    if root or veg or category == "sugarcaneHarvesters" then
        equal(C.getSystemComponentCount(subject, "harvest"), 3, "exactly three work units " .. category)
        equal(C.hasComponent(subject, "threshingSeparationUnit"), false, "no fictional grain drum")
        equal(C.hasComponent(subject, "forageChoppingUnit"), false, "no fictional forage chopper")
    end
end
for _, category in ipairs({"beetHarvesters", "vegetableHarvesters", "sugarcaneHarvesters"}) do
    local trailed = vehicle(category, false)
    for _, id in ipairs(newIds) do equal(C.hasComponent(trailed, id), false, "no self-propelled part on trailed machine") end
    local withoutOutput = vehicle(category, true, false)
    equal(C.hasComponent(withoutOutput, "unloadingConveyor"), false, "absent native conveyor has no part")
    equal(C.getSystemComponentCount(withoutOutput, "harvest"), 2, "drive and processor without conveyor")
end
local function newValue(subject, id)
    local effect = P.resolveEffect(subject, id)
    if effect == nil then return 0 end
    if type(effect.value) == "boolean" then return effect.value and 1 or 0 end
    return effect.value
end
local function clearNew(subject)
    local state = subject.spec_AdvancedDamageSystem
    state.activeBreakdowns, state.debugEffects = {}, {}
    for _, part in pairs(state.components) do part.resource, part.stress = 1, 0 end
    subject.turnedOn, subject.motorRunning = true, true
    P.invalidateResolvedEffects(subject)
    sample(subject)
end
local rootCase = {"beetHarvesters", "rootCropCleaningUnit", "ROOT_CROP_CLEANING_UNIT_FAILURE", 0.35, -0.55, -0.20, 0.30, 90}
local vegCase = {"peaHarvesters", "vegetableHarvestingUnit", "VEGETABLE_HARVESTING_UNIT_FAILURE", 0.30, -0.60, -0.25, 0.35, 85}
local sugarCase = {"sugarcaneHarvesters", "sugarcaneChoppingUnit", "SUGARCANE_CHOPPING_UNIT_FAILURE", 0.30, -0.65, -0.20, 0.30, 75, -0.25}
for _, case in ipairs({rootCase, vegCase, sugarCase}) do
    for _, direct in ipairs({false, true}) do
        local subject = vehicle(case[1], true, true, direct)
        local state = subject.spec_AdvancedDamageSystem
        local profile = state.adsVehicleCapabilities.harvestProfile
        equal(profile.hasFiniteHopper, not direct, "native main hopper is finite")
        equal(profile.isDirectDischarge, direct, "native infinite buffer identified")
        clearNew(subject)
        state.components[case[2]].resource = case[4] + 0.01; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), 0, "no processor wear before threshold")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "no early yield penalty")
        state.components[case[2]].resource = 0; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), case[9] or -0.20, "worn processor work speed")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), direct and 0 or -0.10, "yield wear limited to finite hopper")
        clearNew(subject)
        equal(subject:addBreakdown(case[3]), true, "processor fault accepted")
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.15, "initial processor fault speed")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), direct and 0 or -0.05, "initial processor fault yield")
        local fault = state.activeBreakdowns[case[3]]
        fault.breakdownProgress = 0.99; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "HARVEST_PROCESSING_FAILURE"), 0, "processor no early full stop")
        fault.breakdownProgress = 1; state.components[case[2]].resource = 0; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), case[5], "processor strongest speed effect")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), direct and 0 or -(0.10 - case[6]), "yield wear/fault sum")
        near(newValue(subject, "HARVEST_PROCESSING_FAILURE"), 1, "terminal processor stop")
        equal(P.getIsDischargeNodeActiveOverwrite(subject, function() return true end, {}), true, "processor failure preserves unloading")
        local cutter = {spec_cutter = {workAreaParameters = {combineVehicle = subject}}}
        local area, total = Cutter.processCutterArea(cutter)
        equal(area, 0, "terminal root/vegetable cutter preserves standing crop")
        equal(total, 0, "root/vegetable cutter result symmetry")
        equal(C.replaceComponent(subject, case[2], "OEM", {defectMultiplier = 0}), true, "processor replacement")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "replacement clears yield penalty")
        equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), true, "replacement unlocks processing")
        -- Cap is visible to all effect consumers, not just the native yield hook.
        state.debugEffects.YIELD_REDUCTION_MODIFIER = {value = -1}; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -case[7], "profile yield cap")
        clearNew(subject)
        state.components[case[2]].resource = 0; P.invalidateResolvedEffects(subject)
        local liters = P.addCutterAreaOverwrite(subject, function(self, areaValue, inputLiters)
            near(areaValue, 2, "native harvested area preserved")
            return inputLiters * self.spec_combine.threshingScale
        end, 2, 100)
        near(liters, direct and 90 or 81, "actual native hopper entry includes yield penalty")
        near(subject.spec_combine.threshingScale, 0.9, "native multiplier restored")
        clearNew(subject)
        state.components.harvestDrive.resource = 0
        state.components.unloadingConveyor.resource = 0; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "drive and conveyor never create yield loss")
        -- Independently controlled hopper conveyors versus main-drive direct feed.
        clearNew(subject)
        subject.spec_dischargeable.currentDischargeState = 0; sample(subject)
        equal(C.isComponentActive(subject, "unloadingConveyor"), direct, "main switch only drives direct conveyor")
        subject.turnedOn = false; subject.spec_dischargeable.currentDischargeState = 1; sample(subject)
        equal(C.isComponentActive(subject, "unloadingConveyor"), not direct, "hopper conveyor independent of main switch")
        clearNew(subject)
        state.components.unloadingConveyor.resource = 0; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "UNLOADING_SPEED_MODIFIER"), direct and 0 or -0.25, "conveyor wear chooses physical path")
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), direct and -0.20 or 0, "direct conveyor intake wear limit")
        near(P.getDischargeNodeEmptyFactorOverwrite(subject, function() return 100 end, {}), direct and 100 or 75,
            "native direct buffer emptying rate preserved")
        clearNew(subject); subject:addBreakdown("UNLOADING_CONVEYOR_FAILURE")
        near(newValue(subject, "UNLOADING_SPEED_MODIFIER"), direct and 0 or -0.20, "initial conveyor output fault")
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), direct and -0.10 or 0, "initial direct conveyor fault")
        local conveyorFault = state.activeBreakdowns.UNLOADING_CONVEYOR_FAILURE
        conveyorFault.breakdownProgress = 0.99; P.invalidateResolvedEffects(subject)
        equal(P.getIsDischargeNodeActiveOverwrite(subject, function() return true end, {}), true, "no early conveyor discharge lock")
        conveyorFault.breakdownProgress = 1; P.invalidateResolvedEffects(subject)
        equal(P.getIsDischargeNodeActiveOverwrite(subject, function() return true end, {}), false, "conveyor terminal output lock")
        equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), not direct, "only direct conveyor blocks harvesting")
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), direct and -0.60 or 0, "terminal conveyor speed path")
        local terminal = P.resolveEffect(subject, direct and "HARVEST_PROCESSING_FAILURE" or "HARVEST_CONVEYOR_FAILURE")
        equal(terminal.metadata.disableAi, direct, "hopper conveyor failure keeps harvesting worker available")
        local areaResult = Cutter.processCutterArea(cutter)
        equal(areaResult, direct and 0 or 12, "native cutter harvests until hopper fills, direct feed is guarded")
        equal(C.replaceComponent(subject, "unloadingConveyor", "OEM", {defectMultiplier = 0}), true, "conveyor replacement")
        equal(P.getIsDischargeNodeActiveOverwrite(subject, function() return true end, {}), true, "conveyor replacement restores output")
        equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), true, "conveyor replacement restores intake")
    end
end
-- Unknown capacity fails closed for yield losses; capability derives once from XML/native state.
local uncertain = vehicle("vegetableHarvesters")
uncertain.getFillUnitCapacity = nil; uncertain.spec_combine.isBufferCombine = nil
AdvancedDamageSystem.initializeVehicleCapabilities(uncertain)
equal(uncertain.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.hasFiniteHopper, false, "unknown main capacity is not a finite hopper")
uncertain.spec_AdvancedDamageSystem.components.vegetableHarvestingUnit.resource = 0; P.invalidateResolvedEffects(uncertain)
near(newValue(uncertain, "YIELD_REDUCTION_MODIFIER"), 0, "unknown capacity has no inferred yield loss")
uncertain:addBreakdown("UNLOADING_CONVEYOR_FAILURE")
uncertain.spec_AdvancedDamageSystem.activeBreakdowns.UNLOADING_CONVEYOR_FAILURE.breakdownProgress = 1
P.invalidateResolvedEffects(uncertain)
near(newValue(uncertain, "HARVEST_CONVEYOR_FAILURE"), 1, "unknown capacity cannot make conveyor fault ineffective")
equal(P.getCanBeTurnedOnOverwrite(uncertain, function() return true end), true, "unknown-capacity conveyor preserves harvesting")
local function newStep(category, id, active, running, roof, vibration, grease)
    local subject = vehicle(category)
    local state = subject.spec_AdvancedDamageSystem
    state.components = {[id] = {resource = 1, stress = 0, partType = "OEM"}}
    subject.motorRunning, subject.turnedOn = running, active
    subject.tipperMoving = active
    subject.spec_dischargeable.currentDischargeState = active and 1 or 0
    sample(subject); state.isUnderRoof = roof
    local isUnloading = id == "unloadingConveyor" or id == "hopperUnloadingMechanism"
    local factor = isUnloading and "harvestUnloadingLubricationDeficit" or "harvestProcessingLubricationDeficit"
    state.factorFrame = {values = {vibration = vibration or 0, [factor] = grease or 0}}
    C.update(subject, 1000)
    return 1 - state.components[id].resource, state.components[id].stress
end
for _, case in ipairs({
    {"beetHarvesters", "rootCropCleaningUnit", 90, 0.10, 0.08, "ROOT_CROP_CLEANING_UNIT_FAILURE"},
    {"peaHarvesters", "vegetableHarvestingUnit", 85, 0.10, 0.08, "VEGETABLE_HARVESTING_UNIT_FAILURE"},
    {"sugarcaneHarvesters", "sugarcaneChoppingUnit", 75, 0.12, 0.10, "SUGARCANE_CHOPPING_UNIT_FAILURE"},
    {"vegetableHarvesters", "unloadingConveyor", 100, 0.09, 0.07, "UNLOADING_CONVEYOR_FAILURE"},
    {"grapeHarvesters", "vineShakingUnit", 100, 0.10, 0.08, "VINE_SHAKING_UNIT_FAILURE"},
    {"oliveHarvesters", "hopperUnloadingMechanism", 120, 0.08, 0.06, "HOPPER_UNLOADING_MECHANISM_FAILURE"}
}) do
    local baseline = newStep(case[1], case[2], true, true, false)
    near(baseline, 1 / (case[3] * 3600), "new component nominal active life")
    near(newStep(case[1], case[2], false, true, false) / baseline, case[4], "new component idle wear")
    near(newStep(case[1], case[2], false, false, false) / baseline, case[5], "new component passive wear")
    near(newStep(case[1], case[2], false, false, true), 0, "roof protects parked component")
    local parked, parkedStress = newStep(case[1], case[2], false, false, false, 1, 1)
    near(parked, newStep(case[1], case[2], false, false, false), "passive ignores all factors")
    near(parkedStress, 0, "passive adds no stress")
    local idle, idleStress = newStep(case[1], case[2], false, true, false, 1, 1)
    near(idle, newStep(case[1], case[2], false, true, false), "idle ignores vibration/lubrication wear")
    near(idleStress, 0, "idle adds no factor stress")
    local activeFactors, activeStress = newStep(case[1], case[2], true, true, false, 1, 1)
    equal(activeFactors > baseline, true, "active accepts vibration/lubrication wear")
    equal(activeStress > 0, true, "active accepts factor stress")
    local stressed = vehicle(case[1]); local state = stressed.spec_AdvancedDamageSystem
    state.components = {[case[2]] = {resource = 0.01, stress = 1, partType = "OEM"}}
    sample(stressed); C.update(stressed, 1000)
    equal(stressed:hasBreakdown(case[6]), true, "new component stress selects own failure")
    equal(stressed.dirtyCount > 0, true, "new state change synchronized")
end
for _, id in ipairs({"rootCrop", "vegetable", "sugarcane", "vine"}) do
    context.capabilities.harvestProfile = {id = id}; context.isHarvesting = true
    frame = {values = {}}; evaluate(frame, context)
    near(frame.values.wetCrop or 0, 0, "ground wetness cannot become root/vegetable crop moisture")
    near(frame.values.harvestProcessingLubricationDeficit, 1, "root/vegetable grease deficit remains active")
end
-- Existing serializers carry new component IDs/progress on save, join and dirty update.
for _, case in ipairs({rootCase, vegCase, sugarCase}) do
    for _, direct in ipairs({false, true}) do
        local subject = vehicle(case[1], true, true, direct)
        local state = subject.spec_AdvancedDamageSystem
        local parts = {"harvestDrive", case[2], "unloadingConveyor"}
        local faults = {"HARVEST_DRIVE_FAILURE", case[3], "UNLOADING_CONVEYOR_FAILURE"}
        for i, id in ipairs(parts) do
            state.components[id].resource, state.components[id].stress = 0.3 + i * 0.1, i * 0.1
            subject:addBreakdown(faults[i]); state.activeBreakdowns[faults[i]].breakdownProgress = i == 3 and 1 or i * 0.25
        end
        P.invalidateResolvedEffects(subject)
        C.saveState(subject, xml, "newHarvest"); P.saveState(subject, xml, "newHarvest")
        local receiver = vehicle(case[1], true, true, direct)
        C.loadState(receiver, xml, "newHarvest"); P.loadState(receiver, xml, "newHarvest")
        for i, id in ipairs(parts) do
            near(receiver.spec_AdvancedDamageSystem.components[id].resource, state.components[id].resource, "new saved resource")
            near(receiver.spec_AdvancedDamageSystem.activeBreakdowns[faults[i]].breakdownProgress,
                state.activeBreakdowns[faults[i]].breakdownProgress, "new saved failure")
        end
        receiver.isServer = false
        for _, update in ipairs({false, true}) do
            stream, cursor = {}, 1
            if update then C.writeUpdateStream(subject, 1, 4); P.writeUpdateStream(subject, 1, 8)
            else C.writeStream(subject, 1); P.writeStream(subject, 1) end
            if update then C.readUpdateStream(receiver, 1); P.readUpdateStream(receiver, 1)
            else C.readStream(receiver, 1); P.readStream(receiver, 1) end
            equal(cursor, #stream + 1, "new stream read/write symmetry")
            for i, id in ipairs(parts) do
                near(receiver.spec_AdvancedDamageSystem.components[id].stress, state.components[id].stress, "new networked stress")
                near(receiver.spec_AdvancedDamageSystem.activeBreakdowns[faults[i]].breakdownProgress,
                    state.activeBreakdowns[faults[i]].breakdownProgress, "new networked failure")
            end
            near(newValue(receiver, "HARVEST_CONVEYOR_FAILURE"), 1, "client conveyor lock restored")
            near(newValue(receiver, "HARVEST_PROCESSING_FAILURE"), direct and 1 or 0, "client direct-only intake lock")
        end
        receiver.isServer = true
        xml.values["newHarvest#componentStateVersion"] = 5
        xml.values["newHarvest#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
        C.loadState(receiver, xml, "newHarvest")
        for _, id in ipairs(parts) do
            near(receiver.spec_AdvancedDamageSystem.components[id].resource, 0.8, "old save initializes new component consistently")
            near(receiver.spec_AdvancedDamageSystem.components[id].stress, 0, "old save adds no artificial stress")
        end
    end
end
local previousI18n = g_i18n
g_i18n = {getText = function(_, key) return key end}
for _, case in ipairs({
    {"beetHarvesters", "rootCropCleaningUnit", "ROOT_CROP_CLEANING_UNIT_FAILURE", 0.50, "ads_inspection_finding_root_crop_cleaning_unit"},
    {"beetHarvesters", "unloadingConveyor", "UNLOADING_CONVEYOR_FAILURE", 0.60, "ads_inspection_finding_unloading_conveyor"},
    {"vegetableHarvesters", "unloadingConveyor", "UNLOADING_CONVEYOR_FAILURE", 0.60, "ads_inspection_finding_unloading_conveyor"},
    {"sugarcaneHarvesters", "sugarcaneChoppingUnit", "SUGARCANE_CHOPPING_UNIT_FAILURE", 0.35, "ads_inspection_finding_sugarcane_chopping_unit"},
    {"sugarcaneHarvesters", "unloadingConveyor", "UNLOADING_CONVEYOR_FAILURE", 0.60, "ads_inspection_finding_unloading_conveyor"},
    {"grapeHarvesters", "vineShakingUnit", "VINE_SHAKING_UNIT_FAILURE", 0.40, "ads_inspection_finding_vine_shaking_unit"}
}) do
    local subject = vehicle(case[1]); local state = subject.spec_AdvancedDamageSystem
    state.components[case[2]].resource = 0
    equal(#findings(subject), 0, "new wear alone has no visual finding")
    subject:addBreakdown(case[3]); local fault = state.activeBreakdowns[case[3]]
    fault.breakdownProgress = case[4] - 0.001
    equal(#findings(subject), 0, "new clue absent before fault threshold")
    fault.breakdownProgress = case[4]
    equal(findings(subject)[1], case[5], "new clue specific to physical mechanism")
    subject.xmlFile = {hasProperty = function(_, key)
        return key == ADS_VehicleProfile.HARVEST_INSPECTION_XML_KEY .. "#" .. case[2]
    end, getValue = function() return false end}
    AdvancedDamageSystem.initializeVehicleCapabilities(subject)
    equal(#findings(subject), 0, "new inaccessible unit has no visual clue")
    equal(P.isEntryApplicable(subject, P.getConditionDefinition(case[3])), true, "new inaccessible component remains diagnosable")
    P.recalculateAndApplyIndicators(subject)
    equal(next(state.activeIndicators), nil, "new faults do not invent warning lamps")
    subject:removeBreakdown(case[3]); equal(#findings(subject), 0, "new fault repair removes clue")
end
local closedVeg = vehicle("peaHarvesters")
closedVeg:addBreakdown("VEGETABLE_HARVESTING_UNIT_FAILURE")
closedVeg.spec_AdvancedDamageSystem.activeBreakdowns.VEGETABLE_HARVESTING_UNIT_FAILURE.breakdownProgress = 1
equal(#findings(closedVeg), 0, "no generic vegetable visual clue")
g_i18n = previousI18n
local conveyorPart = C.getComponentDefinition("unloadingConveyor")
equal(conveyorPart.workshop.quickFixAllowed, true, "partial conveyor allows quick fix")
equal(C.getComponentDefinition("rootCropCleaningUnit").workshop.quickFixAllowed, false, "root processor requires full workshop")
equal(C.getComponentDefinition("vegetableHarvestingUnit").workshop.quickFixAllowed, false, "vegetable processor requires full workshop")
for _, id in ipairs({"rootCropCleaningUnit", "vegetableHarvestingUnit", "unloadingConveyor", "sugarcaneChoppingUnit"}) do
    equal(C.getComponentDefinition(id).workshop.usedInInitialHistory, false, "used work-unit parts excluded from initial history")
end
equal(P.getConditionDefinition("ROOT_CROP_CLEANING_UNIT_FAILURE").registryId,
    P.getConditionDefinition("FORAGE_DISCHARGE_UNIT_FAILURE").registryId + 1, "root failure wire ID appended")
equal(P.getConditionDefinition("VEGETABLE_HARVESTING_UNIT_FAILURE").registryId,
    P.getConditionDefinition("ROOT_CROP_CLEANING_UNIT_FAILURE").registryId + 1, "vegetable failure wire ID appended")
equal(P.getConditionDefinition("UNLOADING_CONVEYOR_FAILURE").registryId,
    P.getConditionDefinition("VEGETABLE_HARVESTING_UNIT_FAILURE").registryId + 1, "conveyor failure wire ID appended")
equal(P.EffectRegistry.HARVEST_CONVEYOR_FAILURE.registryId, P.EffectRegistry.FORAGE_DISCHARGE_FAILURE.registryId + 1,
    "conveyor effect wire ID appended")

-- Preparers have their own field mutation entry, before the cutter/periodic stop.
for _, case in ipairs({
    {"sugarcaneHarvesters", "SUGARCANE_CHOPPING_UNIT_FAILURE"},
    {"potatoHarvesting", "ROOT_CROP_CLEANING_UNIT_FAILURE"}
}) do
    local subject = vehicle(case[1]); subject.spec_fruitPreparer = {}
    local cut, prepared = FruitPreparer.processFruitPreparerArea(subject, {})
    equal(cut, 0, "healthy integrated preparer native first result")
    equal(prepared, 9, "healthy integrated preparer preserves field preparation")
    subject:addBreakdown(case[2])
    subject.spec_AdvancedDamageSystem.activeBreakdowns[case[2]].breakdownProgress = 0.99
    P.invalidateResolvedEffects(subject)
    cut, prepared = FruitPreparer.processFruitPreparerArea(subject, {})
    equal(prepared, 9, "partial fault still allows native preparation")
    subject.spec_AdvancedDamageSystem.activeBreakdowns[case[2]].breakdownProgress = 1
    P.invalidateResolvedEffects(subject)
    cut, prepared = FruitPreparer.processFruitPreparerArea(subject, {})
    equal(cut, 0, "terminal preparer first result preserved")
    equal(prepared, 0, "terminal processing blocks field changes before periodic stop")
    subject:removeBreakdown(case[2])
    cut, prepared = FruitPreparer.processFruitPreparerArea(subject, {})
    equal(prepared, 9, "fault removal restores native preparation")
end
local barePreparer = {spec_fruitPreparer = {}}
local bareCut, barePrepared = FruitPreparer.processFruitPreparerArea(barePreparer, {})
equal(barePrepared, 9, "unrelated preparers retain native field operations")
local excludedCane = vehicle("sugarcaneHarvesters")
excludedCane:addBreakdown("SUGARCANE_CHOPPING_UNIT_FAILURE")
excludedCane.spec_AdvancedDamageSystem.activeBreakdowns.SUGARCANE_CHOPPING_UNIT_FAILURE.breakdownProgress = 1
excludedCane.getIsADSExcluded = function() return true end
local _, excludedPrepared = FruitPreparer.processFruitPreparerArea(excludedCane, {})
equal(excludedPrepared, 9, "excluded vehicle bypasses new preparer guard")
local canePart = C.getComponentDefinition("sugarcaneChoppingUnit")
equal(canePart.workshop.quickFixAllowed, false, "cane chopping requires normal workshop repair")
near(canePart.workshop.priceRatio, 0.035, "cane chopping part price")
near(canePart.workshop.laborHours.repair, 3.5, "cane repair labor")
near(canePart.workshop.laborHours.replacement, 2.5, "cane replacement labor")
near(canePart.workshop.diagnosticDifficulty, 0.35, "cane diagnostic difficulty")
equal(canePart.workshop.requiredEquipmentLevel.repair, 2, "cane repair equipment level")
equal(P.getConditionDefinition("SUGARCANE_CHOPPING_UNIT_FAILURE").registryId,
    P.getConditionDefinition("UNLOADING_CONVEYOR_FAILURE").registryId + 1, "cane fault ID appended after conveyor")
local oldTypes = XMLValueType
XMLValueType = {BOOL = "bool", FLOAT = "float", STRING = "string"}
local paths = {}
ADS_VehicleProfile.registerXMLPaths({register = function(_, kind, key) paths[key] = kind end})
equal(paths[ADS_VehicleProfile.HARVEST_INSPECTION_XML_KEY .. "#sugarcaneChoppingUnit"], "bool",
    "cane inspection access registered in vehicle schema")
XMLValueType = oldTypes

-- Vineyard: native finite tipping hoppers and conveyor variants.
for _, category in ipairs({"grapeHarvesters", "oliveHarvesters"}) do
    local subject = vehicle(category)
    local state = subject.spec_AdvancedDamageSystem
    local profile = state.adsVehicleCapabilities.harvestProfile
    equal(profile.unloading, "tipper", "configured main crop hopper selects tipping")
    equal(profile.hasFiniteHopper, true, "vine crop capacity is finite")
    equal(C.getSystemComponentCount(subject, "harvest"), 3, "exactly three vine harvest units")
    for _, id in ipairs({"unloadingConveyor", "threshingSeparationUnit", "forageChoppingUnit"}) do
        equal(C.hasComponent(subject, id), false, "no fictional vine unit " .. id)
    end
    sample(subject)
    equal(state.harvestState.isDriveActive, true, "empty shaker active")
    equal(state.harvestState.isUnloadingActive, false, "stationary hopper not active despite discharge command")
    subject.tipperMoving = true; subject.turnedOn = false; sample(subject)
    equal(state.harvestState.isUnloadingActive, true, "empty hopper movement active independently of picking")
    subject.tipperMoving = false; state.harvestState.lastDischargeTime = g_currentMission.time; sample(subject)
    equal(state.harvestState.isUnloading, true, "gravity discharge observed")
    equal(state.harvestState.isUnloadingActive, false, "gravity flow does not engage ram")
    clearNew(subject)
    state.components.vineShakingUnit.resource = 0.36; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), 0, "no early shaker wear penalty")
    state.components.vineShakingUnit.resource = 0; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.15, "worn shaker speed")
    near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -0.10, "worn shaker yield")
    subject:addBreakdown("VINE_SHAKING_UNIT_FAILURE")
    near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.15, "strongest shaker speed penalty")
    near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -0.15, "initial fault plus wear yield")
    local fault = state.activeBreakdowns.VINE_SHAKING_UNIT_FAILURE
    fault.breakdownProgress = 0.999; P.invalidateResolvedEffects(subject)
    equal(VineCutter.getCanStartVineDetection(subject), true, "partial shaker fault permits picking")
    fault.breakdownProgress = 1; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.45, "terminal shaker speed")
    near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -0.35, "vine yield loss cap")
    equal(VineCutter.getCanStartVineDetection(subject), false, "terminal shaker blocks detection")
    VineCutter.handleVinePlaceable(subject)
    equal(subject.plantOperations, nil, "cached plant callback blocked before fruit removal")
    local plant = {}
    PlaceableVine.harvestVine(plant, 1, 0, 0, 0, 1, 1, 1, "callback", subject)
    equal(plant.harvestCalls, nil, "queued detection blocked before fruit removal")
    C.replaceComponent(subject, "vineShakingUnit", "OEM", {defectMultiplier = 0})
    equal(VineCutter.getCanStartVineDetection(subject), true, "replacement restores detection")
    VineCutter.handleVinePlaceable(subject)
    equal(subject.plantOperations, 1, "healthy plant callback delegated")
    PlaceableVine.harvestVine(plant, 1, 0, 0, 0, 1, 1, 1, "callback", subject)
    equal(plant.harvestCalls, 1, "healthy harvest delegated")
    clearNew(subject)
    state.components.vineShakingUnit.resource = 0; P.invalidateResolvedEffects(subject)
    local liters = P.addCutterAreaOverwrite(subject, function(self, area, inputLiters)
        near(area, 2, "vine native crop area unchanged")
        return inputLiters * self.spec_combine.threshingScale
    end, 2, 100)
    near(liters, 81, "finite vine hopper loss at native entry")
    near(subject.spec_combine.threshingScale, 0.9, "native yield scale restored")
    clearNew(subject)
    state.components.hopperUnloadingMechanism.resource = 0; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_TIPPER_SPEED_MODIFIER"), -0.25, "worn tipping movement")
    near(newValue(subject, "UNLOADING_SPEED_MODIFIER"), 0, "tipper never modifies gravity rate")
    near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "tipper has no crop loss")
    subject:addBreakdown("HOPPER_UNLOADING_MECHANISM_FAILURE")
    fault = state.activeBreakdowns.HOPPER_UNLOADING_MECHANISM_FAILURE
    fault.breakdownProgress = 1; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_TIPPER_FAILURE"), 1, "terminal tipping lock")
    near(newValue(subject, "HARVEST_PROCESSING_FAILURE"), 0, "tipper preserves picking")
    equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), true, "tipper allows picking until native tank full")
    equal(P.getIsDischargeNodeActiveOverwrite(subject, function() return true end, {}), true, "gravity output preserved")
    near(P.getDischargeNodeEmptyFactorOverwrite(subject, function() return 0.73 end, {}), 0.73, "native gravity factor preserved")
    equal(P.getConditionDefinition("HOPPER_UNLOADING_MECHANISM_FAILURE").effects[2].metadata.disableAi, false, "helper remains available")
    for _, direction in ipairs({1, -1}) do
        for _, position in ipairs({0, 0.5, 1}) do
            local anim = {name = "tipCrop", currentTime = position * 1000, currentSpeed = direction, duration = 1000}
            subject.spec_animatedVehicle = {animations = {tipCrop = anim}}
            local used, stopped = AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 10)
            near(anim.currentTime, position * 1000, "terminal hopper holds pose")
            near(used, 0, "terminal motion consumes no physical time")
            equal(stopped, false, "native animation kept for serialization and repair")
            near(anim.currentSpeed, direction, "native direction preserved")
            AnimatedVehicle.setRealAnimationTime(subject, "tipCrop", 420)
            near(anim.currentTime, 420, "save/network pose restored despite fault")
            equal(state.adsHarvestRestoringAnimation, nil, "restore guard cleared")
        end
    end
    local anim = {name = "tipCrop", currentTime = 500, currentSpeed = 1}
    subject.spec_animatedVehicle = {animations = {tipCrop = anim}}
    AnimatedVehicle.updateAnimationByName(subject, "tipCrop", 10, true)
    near(anim.currentTime, 510, "fixed native positioning bypasses fault")
    AnimatedVehicle.updateAnimations(subject, 10, true)
    near(anim.currentTime, 520, "fixed batch positioning bypasses fault")
    local ok = pcall(P.setRealHarvestAnimationTime, subject, function() error("expected restore failure") end)
    equal(ok, false, "native restore failure propagated")
    equal(state.adsHarvestRestoringAnimation, nil, "restore failure cannot leave bypass enabled")
    C.replaceComponent(subject, "hopperUnloadingMechanism", "OEM", {defectMultiplier = 0})
    AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 10)
    near(anim.currentTime, 530, "replacement resumes held pose")
    state.components.hopperUnloadingMechanism.resource = 0; P.invalidateResolvedEffects(subject)
    for _, direction in ipairs({1, -1}) do
        anim.currentTime, anim.currentSpeed = 500, direction
        local used = AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
        near(anim.currentTime, 500 + direction * 75, "wear slows both directions")
        near(used, 75, "scaled native physical timestep")
    end
    subject:addBreakdown("HOPPER_UNLOADING_MECHANISM_FAILURE")
    state.activeBreakdowns.HOPPER_UNLOADING_MECHANISM_FAILURE.breakdownProgress = 0.999; P.invalidateResolvedEffects(subject)
    anim.currentTime, anim.currentSpeed = 500, 1
    AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
    equal(anim.currentTime > 500, true, "partial failure retains slow movement")
    anim.name = "steering"; anim.currentTime = 500
    AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
    near(anim.currentTime, 600, "unrelated animations untouched")
    anim.name = "tipCrop"; anim.currentTime = 500
    state.activeBreakdowns.HOPPER_UNLOADING_MECHANISM_FAILURE.breakdownProgress = 1; P.invalidateResolvedEffects(subject)
    subject.getIsADSExcluded = function() return true end
    AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
    near(anim.currentTime, 600, "excluded vehicle retains native tipping")
end
local declaredConveyor = vehicle("grapeHarvesters", true, true, false, false)
declaredConveyor.spec_conveyorBelt = nil
AdvancedDamageSystem.initializeVehicleCapabilities(declaredConveyor)
equal(declaredConveyor.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.unloading, "unknown", "discharge outlet alone cannot prove vine conveyor")
C.finalizeLoadedState(declaredConveyor)
equal(C.hasComponent(declaredConveyor, "unloadingConveyor"), false, "uncertain machine gets no invented conveyor")
declaredConveyor.xmlFile = {getValue = function(_, key)
    return key == ADS_VehicleProfile.HARVEST_CONVEYOR_XML_KEY and true or nil
end}
AdvancedDamageSystem.initializeVehicleCapabilities(declaredConveyor); C.finalizeLoadedState(declaredConveyor)
equal(declaredConveyor.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.unloading, "conveyor", "mod author can declare real conveyor")
equal(C.hasComponent(declaredConveyor, "unloadingConveyor"), true, "declared conveyor gets approved component")
equal(paths[ADS_VehicleProfile.HARVEST_CONVEYOR_XML_KEY], "bool", "conveyor confirmation registered in schema")

local vineI18n = g_i18n
g_i18n = {getText = function(_, key) return key end}
local hiddenVine = vehicle("grapeHarvesters")
hiddenVine:addBreakdown("HARVEST_DRIVE_FAILURE")
hiddenVine.spec_AdvancedDamageSystem.activeBreakdowns.HARVEST_DRIVE_FAILURE.breakdownProgress = 1
equal(#findings(hiddenVine), 0, "hidden drive fault cannot invent damaged shaker rods")
hiddenVine:addBreakdown("HOPPER_UNLOADING_MECHANISM_FAILURE")
hiddenVine.spec_AdvancedDamageSystem.activeBreakdowns.HOPPER_UNLOADING_MECHANISM_FAILURE.breakdownProgress = 1
equal(#findings(hiddenVine), 0, "aggregate tipper fault has no universal visual clue")
g_i18n = vineI18n

local conveyorVine = vehicle("grapeHarvesters", true, true, false, false)
equal(C.hasComponent(conveyorVine, "unloadingConveyor"), true, "vine conveyor uses established component")
equal(C.hasComponent(conveyorVine, "hopperUnloadingMechanism"), false, "no invented tipping mechanism")
local directVine = vehicle("grapeHarvesters", true, true, true)
directVine.spec_AdvancedDamageSystem.components.vineShakingUnit.resource = 0
directVine:addBreakdown("VINE_SHAKING_UNIT_FAILURE"); P.invalidateResolvedEffects(directVine)
near(newValue(directVine, "YIELD_REDUCTION_MODIFIER"), 0, "direct vine buffer has no artificial loss")
near(newValue(directVine, "HARVEST_WORK_SPEED_MODIFIER"), -0.15, "direct vine retains speed wear")
local aux = vehicle("grapeHarvesters")
aux.spec_trailer.tipSides[1].dischargeNodeIndex = 2
aux.spec_dischargeable.dischargeNodes[2] = {fillUnitIndex = 2}
AdvancedDamageSystem.initializeVehicleCapabilities(aux)
equal(aux.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.unloading, "unknown", "auxiliary tipping does not invent a main hopper conveyor")
for _, monitored in ipairs({false, true}) do
    for _, failureId in ipairs({"HARVEST_DRIVE_FAILURE", "VINE_SHAKING_UNIT_FAILURE"}) do
        local subject = vehicle("grapeHarvesters")
        if monitored then
            subject.configFileName = "$data/vehicles/ero/grapeliner7000/grapeliner7000.xml"
            AdvancedDamageSystem.initializeVehicleCapabilities(subject)
        end
        local state = subject.spec_AdvancedDamageSystem
        state.components.vineShakingUnit.resource = 0
        P.recalculateAndApplyIndicators(subject)
        equal(next(state.activeIndicators), nil, "resource alone never enables monitor")
        subject:addBreakdown(failureId)
        state.activeBreakdowns[failureId].breakdownProgress = 0.999
        P.recalculateAndApplyIndicators(subject)
        equal(next(state.activeIndicators), nil, "warning absent before stoppage")
        state.activeBreakdowns[failureId].breakdownProgress = 1
        P.recalculateAndApplyIndicators(subject)
        equal(next(state.activeIndicators) ~= nil, monitored, "ERO hardware warning follows fault progress")
        C.replaceComponent(subject, failureId == "HARVEST_DRIVE_FAILURE" and "harvestDrive" or "vineShakingUnit", "OEM", {defectMultiplier = 0})
        P.recalculateAndApplyIndicators(subject)
        equal(next(state.activeIndicators), nil, "replacement clears warning")
    end
end
for _, category in ipairs({"grapeHarvesters", "oliveHarvesters"}) do
    local subject = vehicle(category)
    local parts = {"vineShakingUnit", "hopperUnloadingMechanism"}
    local faults = {"VINE_SHAKING_UNIT_FAILURE", "HOPPER_UNLOADING_MECHANISM_FAILURE"}
    for i, id in ipairs(parts) do
        local state = subject.spec_AdvancedDamageSystem
        state.components[id].resource, state.components[id].stress = i * 0.15, i * 0.2
        subject:addBreakdown(faults[i]); state.activeBreakdowns[faults[i]].breakdownProgress = 1
    end
    C.saveState(subject, xml, "vine"); P.saveState(subject, xml, "vine")
    local receiver = vehicle(category)
    C.loadState(receiver, xml, "vine"); P.loadState(receiver, xml, "vine")
    near(newValue(receiver, "HARVEST_TIPPER_FAILURE"), 1, "saved tipper lock restored")
    near(newValue(receiver, "HARVEST_PROCESSING_FAILURE"), 1, "saved shaker lock restored")
    receiver.isServer = false
    for _, update in ipairs({false, true}) do
        stream, cursor = {}, 1
        if update then C.writeUpdateStream(subject, 1, 4); P.writeUpdateStream(subject, 1, 8)
        else C.writeStream(subject, 1); P.writeStream(subject, 1) end
        if update then C.readUpdateStream(receiver, 1); P.readUpdateStream(receiver, 1)
        else C.readStream(receiver, 1); P.readStream(receiver, 1) end
        equal(cursor, #stream + 1, "vine network symmetry")
        for i, id in ipairs(parts) do
            near(receiver.spec_AdvancedDamageSystem.components[id].stress, i * 0.2, "vine network stress")
            near(receiver.spec_AdvancedDamageSystem.activeBreakdowns[faults[i]].breakdownProgress, 1, "vine network fault")
        end
        near(newValue(receiver, "HARVEST_TIPPER_FAILURE"), 1, "client tipper lock")
        near(newValue(receiver, "HARVEST_PROCESSING_FAILURE"), 1, "client shaker lock")
    end
    xml.values["vine#componentStateVersion"] = 5
    xml.values["vine#componentsState"] = "mainHydraulicPump|0.800000|0.200000|OEM|0.000|0"
    C.loadState(receiver, xml, "vine")
    for _, id in ipairs(parts) do
        near(receiver.spec_AdvancedDamageSystem.components[id].resource, 0.8, "old save vine resource")
        near(receiver.spec_AdvancedDamageSystem.components[id].stress, 0, "old save adds no vine stress")
    end
end
for _, id in ipairs({"vineShakingUnit", "hopperUnloadingMechanism"}) do
    local part = C.getComponentDefinition(id)
    equal(part.workshop.usedInInitialHistory, false, "vine has no used parts in initial history")
    equal(part.workshop.requiredEquipmentLevel.repair, 2, "vine requires workshop equipment")
end
equal(P.getConditionDefinition("VINE_SHAKING_UNIT_FAILURE").registryId,
    P.getConditionDefinition("SUGARCANE_CHOPPING_UNIT_FAILURE").registryId + 1, "vine fault appended")
equal(P.getConditionDefinition("HOPPER_UNLOADING_MECHANISM_FAILURE").registryId,
    P.getConditionDefinition("VINE_SHAKING_UNIT_FAILURE").registryId + 1, "tipper fault appended")
equal(P.getConditionDefinition("HOPPER_UNLOADING_MECHANISM_FAILURE").inspection[1], nil, "no universal tipper visual clue")
equal(paths[ADS_VehicleProfile.HARVEST_INSPECTION_XML_KEY .. "#vineShakingUnit"], "bool", "vine inspection schema registered")

-- Cotton: scope, one-time crop loss, independent forming/unloading failures.
local function cotton(model, direct)
    local subject = vehicle("cottonHarvesters", true, false, direct)
    subject.configFileName = model == "CP690" and "$data/vehicles/johnDeere/cp690/cp690.xml"
        or "$data/vehicles/caseIH/moduleExpress635/moduleExpress635.xml"
    if model == "CP690" then
        subject.spec_combine.fillUnitIndex = 2
        subject.spec_baler.buffer.fillUnitIndex = 2
        subject.spec_baler.nonStopBaling = true
        subject.getFillUnitCapacity = function(_, index) return direct and math.huge or (index == 2 and 2500 or 10000) end
    else
        subject.getFillUnitCapacity = function() return direct and math.huge or 20000 end
    end
    AdvancedDamageSystem.initializeVehicleCapabilities(subject); C.finalizeLoadedState(subject)
    return subject
end
local pickingModes = {"COTTON_PICKING_UNIT_FAILURE", "COTTON_PICKING_INTERNAL_FAILURE"}
local formingId, unloadingId = "COTTON_MODULE_HANDLING_UNIT_FAILURE", "COTTON_MODULE_UNLOADING_MECHANISM_FAILURE"
local function fullCottonFault(subject, id)
    equal(subject:addBreakdown(id), true, "cotton fault accepted " .. id)
    subject.spec_AdvancedDamageSystem.activeBreakdowns[id].breakdownProgress = 1
    P.invalidateResolvedEffects(subject)
end
for _, model in ipairs({"CP690", "Case635"}) do
    local subject = cotton(model)
    local state = subject.spec_AdvancedDamageSystem
    local profile = state.adsVehicleCapabilities.harvestProfile
    equal(C.getSystemComponentCount(subject, "harvest"), 3, "exactly three cotton harvest units")
    equal(profile.unloading, "module", "cotton module mechanism")
    equal(profile.hasFiniteHopper, true, "cotton prechamber is finite, not an infinite buffer")
    equal(profile.isSpindlePicker, true, "factory spindle apparatus confirmed")
    equal(profile.hasCottonFeedMonitor, model == "CP690", "feed monitoring confirmed only on CP690")
    equal(C.hasComponent(subject, "threshingSeparationUnit"), false, "cotton has no threshing drum")
    equal(C.hasComponent(subject, "unloadingConveyor"), false, "cotton has no fictional discharge conveyor")
    for _, failureId in ipairs(pickingModes) do
        clearNew(subject)
        state.components.cottonPickingUnit.resource = 0.36; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "cotton no premature resource loss")
        state.components.cottonPickingUnit.resource = 0; P.invalidateResolvedEffects(subject)
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.20, "cotton worn picking speed")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -0.10, "cotton worn picking yield")
        fullCottonFault(subject, failureId)
        near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.55, "cotton terminal picking speed")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), -0.35, "cotton combined loss cap")
        local cut, area = Cutter.processCutterArea(subject)
        near(cut, 0, "full picking failure cannot remove standing cotton")
        near(area, 0, "full picking failure preserves cutter results")
        equal(C.replaceComponent(subject, "cottonPickingUnit", "OEM", {defectMultiplier = 0}), true, "picking replacement")
        near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "replacement clears both picking modes")
    end
    clearNew(subject)
    state.components.cottonPickingUnit.resource = 0; P.invalidateResolvedEffects(subject)
    local admitted = P.addCutterAreaOverwrite(subject, function(self, area, liters)
        near(area, 2, "native cotton crop area retained")
        return liters * self.spec_combine.threshingScale
    end, 2, 100)
    near(admitted, 81, "cotton loss applied once at intake")
    near(subject.spec_combine.threshingScale, 0.9, "native cotton scale restored")
    subject.cottonLiters, subject.bufferLiters = 0, admitted
    Baler.onUpdateTick(subject)
    near(subject.cottonLiters, admitted, "buffer transfer does not apply crop loss again")
    near(subject.bufferLiters, 0, "native buffer emptied without loss")
    clearNew(subject)
    state.components.cottonModuleHandlingUnit.resource = 0; P.invalidateResolvedEffects(subject)
    near(newValue(subject, "HARVEST_WORK_SPEED_MODIFIER"), -0.15, "worn module productivity")
    near(newValue(subject, "COTTON_MODULE_UNLOADING_SPEED_MODIFIER"), -0.25, "worn unloading cycle speed")
    near(newValue(subject, "YIELD_REDUCTION_MODIFIER"), 0, "module wear never destroys cotton")
    clearNew(subject); fullCottonFault(subject, formingId)
    equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), false, "forming stops new picking")
    local baler = subject.spec_baler
    subject.cottonLiters, subject.bufferLiters = 1000, 500
    subject:setIsUnloadingBale(true)
    equal(subject.unloadCommands, nil, "failed builder blocks unfinished inflation transaction")
    near(subject.cottonLiters, 1000, "failed unfinished command cannot invent cotton")
    Baler.onUpdateTick(subject)
    near(subject.bufferLiters, 500, "failed forming retains prechamber cotton")
    near(subject.cottonLiters, 1000, "failed forming retains module chamber cotton")
    near(baler.buffer.overloadingDelay, 0, "native timing configuration restored")
    subject:finishBale(); equal(#baler.bales, 0, "failed forming cannot create module")
    equal(baler.createBaleNextFrame, true, "formation request queued")
    Baler.onUpdate(subject); equal(baler.createBaleNextFrame, true, "blocked update cannot discard queued request")
    baler.bales = {{fillLevel = 1000}}
    subject:setIsUnloadingBale(true)
    equal(subject.unloadCommands, 1, "ready module remains unloadable during forming failure")
    baler.bales = {}; baler.unloadingState = Baler.UNLOADING_CLOSED
    C.replaceComponent(subject, "cottonModuleHandlingUnit", "OEM", {defectMultiplier = 0})
    Baler.onUpdate(subject); equal(#baler.bales, 1, "repair completes queued module exactly once")
    Baler.onUpdate(subject); equal(#baler.bales, 1, "later update cannot duplicate completed module")
    clearNew(subject); fullCottonFault(subject, unloadingId)
    baler.bales = {{fillLevel = 1000}}; subject.cottonLiters, subject.bufferLiters = 1000, 0
    subject.releaseAtDropPoint = true
    subject:setIsUnloadingBale(false)
    equal(subject.unloadCommands, 1, "terminal unloading blocks closing command")
    Baler.dropBaleFromPlatform(subject)
    equal(subject.platformCommands, nil, "terminal platform cannot detach ready module")
    Baler.onUpdateTick(subject)
    equal(#baler.bales, 1, "native release transaction retains held module")
    near(subject.cottonLiters, 1000, "native release transaction cannot erase chamber cotton")
    equal(subject.released, nil, "terminal unloading never releases module twice")
    equal(P.getCanBeTurnedOnOverwrite(subject, function() return true end), true, "unloading failure permits picking until native capacity full")
    equal(P.getConditionDefinition(unloadingId).effects[2].metadata.disableAi, false, "unloading failure preserves helper")
    for _, name in ipairs({"unloadBale", "closeDoor", "dropBale"}) do
        for _, direction in ipairs({1, -1}) do
            local anim = subject.spec_animatedVehicle.animations[name]
            anim.currentTime, anim.currentSpeed, anim.playing = 500, direction, true
            local used, stopped = AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
            near(anim.currentTime, 500, "failed unloading holds mechanism pose")
            near(used, 0, "failed unloading consumes no physical time")
            equal(stopped, false, "native failure cannot masquerade as finished animation")
            AnimatedVehicle.setRealAnimationTime(subject, name, 430)
            near(anim.currentTime, 430, "network/save positioning bypasses unloading fault")
        end
    end
    C.replaceComponent(subject, "cottonModuleHandlingUnit", "OEM", {defectMultiplier = 0})
    Baler.onUpdateTick(subject)
    equal(subject.released, 1, "repair releases existing module once")
    equal(#baler.bales, 0, "completed release removes held module")
    subject.releaseAtDropPoint = false
    state.components.cottonModuleHandlingUnit.resource = 0; P.invalidateResolvedEffects(subject)
    local anim = subject.spec_animatedVehicle.animations.unloadBale
    anim.currentTime, anim.currentSpeed = 500, -1
    AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
    near(anim.currentTime, 425, "resource slows native return cycle")
    local compact = subject.spec_animatedVehicle.animations.compact
    fullCottonFault(subject, formingId)
    compact.currentTime = 500
    AnimatedVehicle.updateAnimationCurrentTime(subject, compact, 100)
    near(compact.currentTime, 500, "forming failure holds compactor")
    anim.currentTime = 500; AnimatedVehicle.updateAnimationCurrentTime(subject, anim, 100)
    near(anim.currentTime, 425, "forming failure does not block working unloading")
    subject.turnedOn = false; baler.buffer.unloadingStarted = false; compact.playing = false
    baler.unloadingState = Baler.UNLOADING_OPEN; baler.platformReadyToDrop = true; baler.platformDropInProgress = false
    sample(subject)
    equal(C.ACTIVITY_RULES[C.ACTIVITY_MODES.HARVEST_MODULE_ACTIVE](subject), false, "open stationary chamber and waiting platform are not ACTIVE")
    baler.unloadingState = Baler.UNLOADING_CLOSING; sample(subject)
    equal(C.ACTIVITY_RULES[C.ACTIVITY_MODES.HARVEST_MODULE_ACTIVE](subject), true, "empty closing command is ACTIVE")
    baler.unloadingState = Baler.UNLOADING_CLOSED; baler.buffer.unloadingStarted = true; sample(subject)
    equal(C.ACTIVITY_RULES[C.ACTIVITY_MODES.HARVEST_MODULE_ACTIVE](subject), true, "buffer feed command is ACTIVE independently of main switch")
end
for _, case in ipairs({{"cottonPickingUnit", 90, 0.10, 0.08}, {"cottonModuleHandlingUnit", 110, 0.09, 0.07}}) do
    local base = newStep("cottonHarvesters", case[1], true, true, false)
    near(base, 1 / (case[2] * 3600), "cotton nominal active resource")
    near(newStep("cottonHarvesters", case[1], false, true, false) / base, case[3], "cotton IDLE wear")
    near(newStep("cottonHarvesters", case[1], false, false, false) / base, case[4], "cotton PASSIVE wear")
    near(newStep("cottonHarvesters", case[1], false, false, true), 0, "cotton roof protection")
    local parked, stress = newStep("cottonHarvesters", case[1], false, false, false, 1, 1)
    near(parked, newStep("cottonHarvesters", case[1], false, false, false), "cotton parked factors ignored")
    near(stress, 0, "cotton parked vibration creates no stress")
    local part = C.getComponentDefinition(case[1])
    equal(part.workshop.quickFixAllowed, false, "cotton repair requires workshop")
    equal(part.workshop.requiredEquipmentLevel.repair, 2, "cotton equipment level")
    equal(part.workshop.usedInInitialHistory, false, "cotton has no used parts in initial history")
end
local previousCottonI18n = g_i18n; g_i18n = {getText = function(_, key) return key end}
for _, model in ipairs({"CP690", "Case635"}) do
    local subject = cotton(model); local state = subject.spec_AdvancedDamageSystem
    state.components.cottonPickingUnit.resource = 0
    equal(#findings(subject), 0, "cotton resource alone has no physical clue")
    subject:addBreakdown(pickingModes[1]); state.activeBreakdowns[pickingModes[1]].breakdownProgress = 0.399
    equal(#findings(subject), 0, "cotton physical clue threshold")
    state.activeBreakdowns[pickingModes[1]].breakdownProgress = 0.40
    equal(findings(subject)[1], "ads_inspection_finding_cotton_picking_unit", "spindle damage clue belongs to physical fault")
    subject:removeBreakdown(pickingModes[1]); fullCottonFault(subject, pickingModes[2])
    equal(#findings(subject), 0, "hidden cotton fault cannot invent spindle damage")
    fullCottonFault(subject, unloadingId)
    equal(#findings(subject), 0, "unloading aggregate has no universal physical clue")
    clearNew(subject); subject:addBreakdown(formingId)
    state.activeBreakdowns[formingId].breakdownProgress = 0.749; P.recalculateAndApplyIndicators(subject)
    equal(next(state.activeIndicators), nil, "no early cotton feed warning")
    state.activeBreakdowns[formingId].breakdownProgress = 0.75; P.recalculateAndApplyIndicators(subject)
    equal(next(state.activeIndicators) ~= nil, model == "CP690", "cotton warning requires confirmed CP690 monitoring")
    C.replaceComponent(subject, "cottonModuleHandlingUnit", "OEM", {defectMultiplier = 0}); P.recalculateAndApplyIndicators(subject)
    equal(next(state.activeIndicators), nil, "replacement clears cotton warning")
end
g_i18n = previousCottonI18n
local unknownCotton = vehicle("cottonHarvesters")
equal(unknownCotton.spec_AdvancedDamageSystem.adsVehicleCapabilities.harvestProfile.inspectionAccess.cottonPickingUnit, false, "unknown apparatus does not invent spindle access")
local trailedCotton = vehicle("cottonHarvesters", false)
equal(C.hasComponent(trailedCotton, "cottonPickingUnit"), false, "trailed balers have no cotton picking components")
local infiniteCotton = cotton("CP690", true)
infiniteCotton.spec_AdvancedDamageSystem.components.cottonPickingUnit.resource = 0
fullCottonFault(infiniteCotton, pickingModes[1])
near(newValue(infiniteCotton, "YIELD_REDUCTION_MODIFIER"), 0, "virtual cotton buffer has no artificial loss")
-- Pose records use the unchanged performance envelope for disk, join and dirty updates.
for _, model in ipairs({"CP690", "Case635"}) do
    local subject = cotton(model); local state = subject.spec_AdvancedDamageSystem
    fullCottonFault(subject, unloadingId)
    subject.spec_baler.unloadingState = Baler.UNLOADING_OPENING
    subject.spec_baler.platformDropInProgress = true
    subject.spec_baler.lastBaleFillLevel, subject.spec_baler.fillUnitOverflowFillLevel = 1250, 50
    subject.spec_baler.bales = {{fillLevel = 1250}}
    local anim = subject.spec_animatedVehicle.animations.unloadBale
    anim.currentTime, anim.currentSpeed, anim.playing = 430, -1, true
    state.components.cottonPickingUnit.resource = 0.6; state.components.cottonModuleHandlingUnit.stress = 0.7
    C.saveState(subject, xml, "cotton"); P.saveState(subject, xml, "cotton")
    equal(xml.values["cotton#breakdowns"]:find("v7c", 1, true) ~= nil, true, "cotton command state saved in extensible envelope")
    local receiver = cotton(model)
    C.loadState(receiver, xml, "cotton"); P.loadState(receiver, xml, "cotton")
    P.restoreCottonModuleState(receiver)
    near(receiver:getAnimationTime("unloadBale"), 0.43, "saved unloading pose restored")
    near(receiver.spec_baler.lastBaleFillLevel, 1250, "unfinished module actual fill retained")
    near(receiver.spec_baler.fillUnitOverflowFillLevel, 50, "native overflow retained")
    near(receiver.spec_AdvancedDamageSystem.components.cottonPickingUnit.resource, 0.6, "cotton saved resource")
    equal(receiver.spec_baler.platformDropInProgress, true, "saved platform motion restored")
    receiver.isServer = false
    for _, update in ipairs({false, true}) do
        stream, cursor = {}, 1
        if update then C.writeUpdateStream(subject, 1, 4); P.writeUpdateStream(subject, 1, 8)
        else C.writeStream(subject, 1); P.writeStream(subject, 1) end
        if update then C.readUpdateStream(receiver, 1); P.readUpdateStream(receiver, 1)
        else C.readStream(receiver, 1); P.readStream(receiver, 1) end
        equal(cursor, #stream + 1, "cotton component and pose stream symmetry")
        P.restoreCottonModuleState(receiver)
        near(receiver:getAnimationTime("unloadBale"), 0.43, "client unloading pose restored")
        near(receiver.spec_AdvancedDamageSystem.components.cottonModuleHandlingUnit.stress, 0.7, "client cotton stress")
        near(newValue(receiver, "COTTON_MODULE_UNLOADING_FAILURE"), 1, "client unloading fault")
        local clock = receiver.spec_animatedVehicle.animations.unloadBale
        AnimatedVehicle.updateAnimationCurrentTime(receiver, clock, 100)
        near(clock.currentTime, 430, "restored client pose stays frozen")
    end
    P.initializeSyncState(subject); local before = subject.dirtyCount
    anim.currentTime = 440; P.captureCottonModuleState(subject); P.markDirty(subject)
    equal(subject.dirtyCount > before, true, "pose change raises existing dirty flag")
    xml.values["cotton#breakdowns"] = "v7c,999,0,0,0,0,0,-1,0;v7a,closeDoor,nan,1,1"
    P.loadState(receiver, xml, "cotton")
    equal(receiver.spec_AdvancedDamageSystem.cottonModuleState, nil, "invalid cotton pose data rejected")
    xml.values["cotton#breakdowns"] = ""
    P.loadState(receiver, xml, "cotton")
    equal(receiver.spec_AdvancedDamageSystem.cottonModuleState, nil, "legacy saves need no cotton pose record")
end
equal(P.getConditionDefinition("COTTON_PICKING_UNIT_FAILURE").registryId,
    P.getConditionDefinition("HOPPER_UNLOADING_MECHANISM_FAILURE").registryId + 1, "cotton IDs appended")
for _, id in ipairs({"cottonPickingUnit", "cottonModuleHandlingUnit"}) do
    local component = C.getComponentDefinition(id)
    equal(#component.failureModes, 2, "two distinct fault modes belong to one component")
end
context.capabilities.harvestProfile = {id = "cotton"}; context.isHarvesting = true
frame = {values = {}}; evaluate(frame, context)
near(frame.values.wetCrop or 0, 0, "cotton uses no ground wetness overload proxy")

-- Exercise the actual installed Baler tick when supplied by an SDK runner.
if ADS_TestNativeBalerTick ~= nil then
    Baler.updateActionEvents = function() end
    local subject = cotton("Case635")
    local baler = subject.spec_baler
    subject.turnedOn, subject.isClient = false, false
    baler.isBaleUnloading, baler.hasPlatform, baler.nonStopBaling = false, false, false
    baler.hasUnloadingAnimation, baler.currentBaleTypeIndex, baler.preSelectedBaleTypeIndex = true, 1, 1
    baler.unloadingState = Baler.UNLOADING_OPENING
    baler.baleTypes[1].animations.dropAnimationTime = 1
    subject.spec_animatedVehicle.animations.unloadBale.currentTime = 500
    subject.spec_animatedVehicle.animations.unloadBale.playing = true
    baler.pickUpLitersBuffer = {add = function() end}
    baler.workAreaParameters = {lastPickedUpLiters = 0}
    baler.additives = {isActiveTimer = 0}
    baler.bales, baler.pickupFillTypes = {{fillLevel = 1234}}, {}
    baler.showBaleLimitWarning = false
    subject.cottonLiters = 1234
    subject.getIsAIActive = function() return false end
    subject.getRealAnimationTime = function(self, name) return self.spec_animatedVehicle.animations[name].currentTime end
    subject.dropBale = function(self) table.remove(self.spec_baler.bales, 1); self.actualDrops = (self.actualDrops or 0) + 1 end
    subject.addFillUnitFillLevel = function(self) self.cottonLiters = 0 end
    subject.getOwnerFarmId = function() return 1 end
    subject.getFillUnitFillType = function() return 1 end
    subject.getFillUnitFillLevel = function(self) return self.cottonLiters end
    fullCottonFault(subject, unloadingId)
    P.updateCottonBalerTick(subject, ADS_TestNativeBalerTick, 16, false, false, false)
    equal(#baler.bales, 1, "actual FS25 tick retains failed module")
    near(subject.cottonLiters, 1234, "actual FS25 tick retains chamber cotton")
    equal(subject.actualDrops, nil, "actual FS25 tick cannot complete blocked release")
    subject:removeBreakdown(unloadingId)
    P.updateCottonBalerTick(subject, ADS_TestNativeBalerTick, 16, false, false, false)
    equal(#baler.bales, 0, "actual FS25 tick releases repaired module")
    near(subject.cottonLiters, 0, "actual FS25 tick clears chamber after real release")
    equal(subject.actualDrops, 1, "actual FS25 tick releases exactly once")
end
-- Restore the native deferred-formation transaction without losing or duplicating a ready module.
for _, ready in ipairs({false, true}) do
    local subject = cotton("CP690")
    fullCottonFault(subject, formingId)
    subject.cottonLiters = 10000
    subject.spec_baler.bales = ready and {{fillLevel = 10000}} or {}
    subject.spec_baler.createBaleNextFrame = not ready
    P.saveState(subject, xml, "cottonQueue")
    local receiver = cotton("CP690")
    receiver.cottonLiters = 10000
    receiver.getFillUnitFreeCapacity = function() return 0 end
    receiver.spec_baler.createBaleNextFrame = true -- native FillUnit restoration queues full chambers
    P.loadState(receiver, xml, "cottonQueue")
    Baler.onLoadFinished(receiver)
    equal(#receiver.spec_baler.bales, ready and 1 or 0, "load reconstructs only an already formed module")
    equal(receiver.spec_baler.createBaleNextFrame == true, not ready, "load preserves pending formation only when needed")
    C.replaceComponent(receiver, "cottonModuleHandlingUnit", "OEM", {defectMultiplier = 0})
    Baler.onUpdate(receiver); Baler.onUpdate(receiver)
    equal(#receiver.spec_baler.bales, 1, "repair after load completes one module without duplication")
end
local errorSubject = cotton("CP690")
fullCottonFault(errorSubject, formingId); fullCottonFault(errorSubject, unloadingId)
local originalBales = errorSubject.spec_baler.bales
local ok = pcall(P.updateCottonBalerTick, errorSubject, function() error("expected native tick error") end)
equal(ok, false, "native tick error propagated")
equal(errorSubject.spec_baler.bales, originalBales, "native tick error restores held module table")
near(errorSubject.spec_baler.buffer.overloadingDelay, 0, "native tick error restores buffer timing")

print(string.format("ADS_HarvestComponentsTest: PASS (%d checks)", checks))

ADS_VehiclePerformance = ADS_VehiclePerformance or {}

local M = ADS_VehiclePerformance

-- A mower hydraulic stall stops field automation only when that mower
-- needs to move. Transport and fixed-position passes retain normal control.
-- Mower commands own cutting and merger warnings. Hitch and hydraulic
-- restrictions still use the common implement checks.
-- A transient mission-time cutoff releases starter current before native STARTING ends.
-- Network snapshots also seed the display relays for joins during voltage recovery.
-- The working-unit lamp and GENERAL share the breakdown stream. Crop intake is
-- server-only, so clients receive the warning stage, never individual blink phases.
-- The separate drive lamp uses the synchronized machine switch and drive fault.
-- The general warning also retains the highest unrelated severity for
-- clusters that announce these two faults through dedicated lamps.
-- The throughput instrument samples the same admission and yield ratio
-- as the native combine, including crop queued in its loading buffer.
-- Electric machines retain native starting, motor state and driving controls.
-- Starter wear and faults reduce useful diesel cranking torque once per
-- motor, independently of the current draw and engagement effects.
-- Diesel faults share one physical crank, including terminal faults that
-- permit rotation. Timed starts and diagnostic ratings retain the old scale.
-- Direct STARTING requests from occupied diesel cabs share the server's
-- physical starter path. Native confirmations and automation remain independent.
-- A physical attempt can outlive its driver. Expire an interrupted server
-- simulation before it can replay an old catch on the next cab entry.
-- The starter drives against a cyclic compression torque. Forecast and
-- pitch use the steady shaft target. Local ripple alone sends no packets.
-- During diesel cranking, sample the injection branch with the starter.
-- An ECU or declared stop valve can lose power while the shaft still turns.
-- Pump wear and failure reduce delivery only. The resulting pressure drives
-- knock and seizure risk, while the oil film determines additional heat.
-- Replicate pressure starvation independently of the oil-film deficit. Pressure
-- thresholds and shutdown clear the relevant effects without a smoothing delay.
-- Hosts and remote dashboards use this same state for oil warnings and flashing.
-- Local start buttons and ignition locks act only on the driver's own cab.
-- Observers follow server starter transitions without simulating a held key.
-- On multiplayer entry the server decides automatic starts. Replicas wait
-- for the native start event even when their last parked reading was warm.
-- Server-accepted AI and unattended starts also publish STARTING. Direct
-- motor-state requests wait for the same electrical check before replication.
-- FS never reconciles motor state after its one-off events. The server repeats
-- its state after cab, helper and motor requests, when replicas can diverge.
-- Any active no-crank failure vetoes starter engagement, even when
-- other failures would allow cranking without ignition.
-- The server checks live starter supply before engaging and at the crank's catch.
-- A starter can turn too slowly to ignite. The server checks mean shaft
-- speed before the catch cue and native start, including direct STARTING.
-- The local driver can prepare a muted motor on entry, shutdown, a failed
-- catch or a new physical start request. Normal starts allocate no extra voice.
-- Physical tractor starts hand over to the engine without a recorded
-- starter ending, even while the engine sample is still warming up muted.
-- Publish the fueled cranking time with the live clutch release so the
-- soot burst follows the audible catch before the native start delay.
-- On a cutoff during STARTING, check for a native shutdown after the state
-- change before covering a silent stop with the diesel coast-down.
-- Driver stops and stalls share cylinder heat across retries, even before
-- ON. Native shutdown handles a running engine and ADS keeps fuel priming.
-- Diesel ECU and harness faults act on injection during that window.
-- Their normal torque limits stay active and random running symptoms resume afterward.
-- Only the short physical start window owns idle speed. The ordinary
-- idle wave fades back in while the final missed stroke fades out.
-- A network-only snapshot carries ongoing cranking to players joining mid-start.
-- New attempts play a single starter run-up. Joining mid-crank skips straight to the loop.
-- A failed attempt can chatter or give a brief strained turn and cut out.
-- A depleted battery gives a single kick on the driver's start input even
-- when the motor is blocked before startMotor. None of these cues crank it.
-- Local machine size colors the starter loop and its coast. Road diesels retain
-- voltage, drag and combustion accents without the separate tractor hits.
-- Engine undervoltage follows the same resolved hardware as the electrical loads.
-- Server warning exposure tracks continued operation without adding physical
-- damage. Only a pressure-induced seizure can use the critical-time exception.
-- Gradual smoke and oil burn changes refresh only their own cached values.
-- Thresholds still refresh the resolved effects at once.
-- During manual diesel hard starts the server integrates shaft speed and
-- compression pressure and temperature from live supply, wear and oil drag.
-- ADS_DieselStart gates firing on speed, compression, temperature and injection.
-- The starter overruns before PASSED. The server continues firing strokes
-- with no starter torque until idle takeover or a stall, even on key release.
-- Only a physical catch accepted by FS carries its charge into after-start
-- combustion. Misses modulate the native RPM readout without changing the
-- motor's idle limit, PTO or gearing. A retry or veto drops the pending sample.
-- The starter fades into the engine's first sustained firing sequence.
-- A stall before STARTING uses the run-up voice's shutdown. Once FS owns
-- the motor, its own samples must be audible when it receives OFF.
-- Physical strokes still drive exhaust independently of the audio handoff.
-- ADS_DieselFuel retains line priming across attempts. Only a coarse exhaust
-- and firing cue travels with the existing RPM updates.
-- Local retry heat never warms the coolant or restores previous shaft speed.
-- Timed previews and engines without an ADS diesel drive retain their timing.
-- Physical cranks transmit recent combustion impulses with the RPM correction.
-- Only timed previews and legacy starts use a seeded firing schedule.
-- Starter audio tracks live source and predicted starter voltages
-- independently of the frozen delay. Only audible target changes are relayed.
-- The first isolated strokes favor the middle of the full cranking period.
-- Voltage sag, starter drag and uneven compression color the crank itself.
-- Weak batteries slow the recording through individual compression beats.
-- The playback cursor never drives firing, starter current or the catch timer.
-- Fuel pressure delays firing, air and electrical interruptions break up
-- bursts, injectors miss beats and compression changes individual impulses.
-- Warm diesel exhaust consumes the same accepted strokes even with audio muted.
-- ads_startTest substitutes a cab-local hard-start scenario only for runtime
-- handlers. Real faults, diagnostics, saved temperatures and voltage stay live.
-- The SOC audition uses only local samples, separate from the starter
-- runtime, driver input, instrument animation and firing schedule.
-- The standalone warm preview schedules neutral strokes for gray exhaust
-- and starter accents without adding any fault contributions.
-- On a confirmed cold start, the final firing roll and its exhaust pulses
-- overlap the starter catch at the same battery-dependent playback speed.
-- PASSED carries actual cranking time plus fading crank history for soot.
-- Smoke remembers interrupted fault delays too, without shortening them.
-- Combined implements resolve soil and seed effects from the same cached contributions.
-- Controllable implements take over hitch height during native smooth attachment.
-- Zero-time hitch travel stays within its limits without dividing by zero.
-- Component failures reaching or leaving 100% sync even within the last progress bucket.
-- Overheat shutdown and recovery sync even within one progress bucket.
-- Mowers share one effect set across motorized and implement owners.
-- Only the failed unit stops. A conveyor fault redirects native grass drops.
-- Header skip periods and missed row counts also sync at their exact transitions.
-- Test Lab previews use the same aggregation and limits for a component or consumable
-- without updating the vehicle's live effects, handlers or cache.
-- Harvest failures act on the combine and its native cutters. The powered
-- carrier applies the work penalty once.
-- Reel and folding controls follow the cylinder circuit even when the
-- header's separate powered drive is missing its hoses.
-- Yield losses are capped per profile
-- and limited to finite hoppers for root/vegetable/sugarcane/vine/cotton units.
-- Cotton losses apply only at crop intake. Separate forming/unloading faults
-- preserve native chamber cotton and ready modules; mechanism poses and queued
-- formation extend the existing save/network performance envelope.
-- Vineyard faults guard plant harvesting before fruit removal; tipper faults hold
-- native hopper motion while preserving gravity flow and pose restoration.
-- Tillage faults expose localized exterior symptoms at their existing effect
-- stages. Dry or damaged working bearings are not diagnosed by a visual check.
-- Failed soil tools, bearings, seed openers and row units stop the worker
-- only at full failure. Intermittent skips do not end the job.
-- New IDs are appended only.
-- Speed-lifting effects also extend the selectable cruise-control ceiling;
-- its full bonus is available at rest while the motor keeps its speed fade.
-- Native saved presets are restored after effects load, avoiding factory-cap
-- clamping by Drivable:onLoad before the tuning is available.
-- Transmission tuning also covers grouped starting gears. Physical clutch
-- feedback is converted back to factory ratios before the next physics call,
-- so a slipping clutch cannot accumulate the tuning multiplier.
-- PTO failures share the live mechanical-drive checks in ADS_VehicleState;
-- tools powered without a shaft are not disabled by the tractor's PTO faults.
-- ENGINE_WARMUP is a general dynamic condition driven by engine and air
-- temperature; its effect list currently supplies automatic white exhaust.
-- With no smoke contribution, motorized vehicles resolve the configured base
-- preset. The renderer keeps the shared diesel gate; no base state is saved.
-- Cylinder/piston, cylinder-head, turbo and injector failures carry explicit
-- smoke presets above their own wear smoke; the renderer blends all sources.
-- Passive boom leakage suppresses actuator-activity signals while native
-- setters keep the actual pose and its existing network flags consistent.
-- SERVICE_AIR_KIT marks a workshop-fitted compressed-air outlet for the shop blow gun.
-- ENGINE_BLOCK_HEATER marks a workshop-fitted heater that takes external mains power.
-- ANTI_THEFT_SYSTEM is a persistent installation mark for The Contractor;
-- ADS adds no theft behavior and retains the mark when that mod is disabled.
-- HYDRAULIC_AUTO_THROTTLE marks a workshop-fitted stepped hydraulic auto-throttle kit.
-- Workshop-only switches use the same save and stream records as installations.
-- They never change on their own and need no periodic activation checks.
-- Light effects require the native Lights state and mask API; motorized
-- objects without them must remain safe during save loading and MP joins.
-- Physical torque refreshes require a native motorized node; scripted map
-- equipment can retain a motor object without owning a physics motor.
-- Physical USB ignition locks (g_ignitionLockManager) bypass Motorized:startMotor,
-- so client input sync and setMotorState route their START edge through startMotor.
-- Front hopper delivery failures affect the seeder drawing from that source.
-- General implement protections still apply to faults outside its delivery path.

local CONDITION_NAME_ALIASES = {
    TORQUE_CONVERTER_FAILURE = "TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE"
}

local function normalizeConditionName(conditionName)
    conditionName = string.upper(tostring(conditionName or ""))
    return CONDITION_NAME_ALIASES[conditionName] or conditionName
end

local function log_dbg(...)
    if ADS_Config and ADS_Config.DEBUG then
        local args = {...}
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_VEHICLE_PERFORMANCE] " .. table.concat(args, " "))
    end
end

-- ==========================================================
--                        CONSTANTS
-- ==========================================================

M.DEFAULTS = {
    BREAKDOWN_PROGRESS = 0.0
}

M.CONDITION_KINDS = {
    STATE = "STATE",
    COMPONENT = "COMPONENT"
}

-- Component failures stay owned by their component for repair and diagnostics,
-- but only STRESS failures may be rolled by wear or stress. CONDITION failures
-- are added exclusively by their event or runtime state.
M.FAILURE_TRIGGERS = {
    STRESS = "STRESS",
    CONDITION = "CONDITION"
}

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function canRaiseDirtyFlag(vehicle, spec)
    return vehicle ~= nil and vehicle.isServer and spec ~= nil and spec.adsDirtyFlag_breakdowns ~= nil
end

local motorOilEffects = {}
function motorOilEffects.getPressureStage(deficit)
    local cfg = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
    if deficit > 1 - cfg.CRITICAL_RATIO then return 2 end
    if deficit > 1 - cfg.KNOCK_RATIO then return 1 end
    return 0
end

-- Presence signals low pressure even when a tiny deficit rounds to zero
-- in the stream. Critical transitions retain precision for the seizure threshold.
function M.getOilPressureWarning(spec)
    local state = spec.activeBreakdowns and spec.activeBreakdowns.LOW_ENGINE_OIL_PRESSURE
    if state == nil then return false, false end
    return true, motorOilEffects.getPressureStage(state.breakdownProgress) == 2
end

function M.getHarvestProcessingFault(spec)
    local caps = spec.adsVehicleCapabilities
    local profile = caps and caps.harvestProfile
    local ids = profile and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing]
    local faults = spec.activeBreakdowns
    if not ids or not faults then return nil end
    local fault = faults[ids[1]]
    for i = 2, #ids do
        local other = faults[ids[i]]
        if other and (not fault or (other.breakdownProgress or 0) > (fault.breakdownProgress or 0)) then
            fault = other
        end
    end
    return fault
end

-- Keep the original API and wire tag for every processor. At full failure
-- the machine stops accepting crop, so the warning must outlive intake.
function M.getThreshingWarningStage(spec)
    local fault = M.getHarvestProcessingFault(spec)
    if not fault then return 0 end
    if spec.syncedThreshingWarning ~= nil then return spec.syncedThreshingWarning end
    local progress = fault.breakdownProgress or 0
    local harvest = ADS_Config.COMPONENTS.HARVEST
    if progress >= harvest.TERMINAL_PROGRESS then return 2 end
    if not (spec.harvestState and spec.harvestState.isProcessing) then return 0 end
    if progress >= harvest.THRESHING.CRITICAL_PROGRESS then return 2 end
    return progress >= harvest.THRESHING.WARNING_PROGRESS and 1 or 0
end

-- The drive can run empty. A terminal failure forces the switch off, so
-- report it even after shutdown of the mechanism. The HUD gates cab power.
function M.getHarvestDriveWarningStage(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local fault = spec.activeBreakdowns and spec.activeBreakdowns.HARVEST_DRIVE_FAILURE
    if not fault then return 0 end
    local progress = fault.breakdownProgress or 0
    local harvest = ADS_Config.COMPONENTS.HARVEST
    if progress >= harvest.TERMINAL_PROGRESS then return 2 end
    if progress < harvest.DRIVE.LAMP_PROGRESS then return 0 end
    return vehicle.getIsTurnedOn and vehicle:getIsTurnedOn() and 1 or 0
end

local function serializeForDirtyCheck(spec, header)
    -- Empty groups still participate in the comparison so clearing the last effect syncs.
    local breakdowns = spec.activeBreakdowns
    if not breakdowns or next(breakdowns) == nil then return "" end
    local parts = {}
    local syncStep = math.max(
        tonumber(ADS_Config.BREAKDOWNS.BREAKDOWN_PROGRESS_SYNC_STEP) or 0.0025,
        0.000001
    )

    for id, breakdown in pairs(breakdowns) do
        local breakdownProgress = math.clamp(
            tonumber(breakdown.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
            0.0,
            1.0
        )
        local terminal = breakdown.componentId ~= nil and breakdownProgress == 1.0
        -- Include discrete transitions in the signature before rounding progress.
        if id == "OVERHEAT_PROTECTION"
            and breakdownProgress >= ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.ENGINE_STOP_PROGRESS then
            id = "OVERHEAT_PROTECTION/stop"
        elseif id == "LOW_ENGINE_OIL_PRESSURE" then
            id = id .. "/" .. motorOilEffects.getPressureStage(breakdownProgress)
        elseif ADS_Config.HARVEST_PROCESSING_BY_FAULT[id] then
            id = id .. "/" .. M.getThreshingWarningStage(spec)
        elseif id == "HARVEST_DRIVE_FAILURE" and breakdownProgress >= ADS_Config.COMPONENTS.HARVEST.DRIVE.LAMP_PROGRESS then
            id = id .. "/lamp"
        elseif id:sub(1, 6) == "MOWER_" then
            -- Do not round a client across an interruption, inspection or jam threshold.
            local cfg = ADS_Config.COMPONENTS.MOWER
            id = id .. "/" .. math.floor(breakdownProgress * 20 + 0.000001)
                .. (breakdownProgress >= cfg.STRIP_THRESHOLD and "/strip" or "")
                .. (breakdownProgress >= cfg.MERGER_CONTINUOUS_THRESHOLD and "/broad" or "")
        elseif id:sub(1, 7) == "HEADER_" then
            local stage = (breakdownProgress >= ADS_Config.COMPONENTS.HEADER.STRIP_THRESHOLD and 1 or 0)
                + (breakdownProgress >= 0.15 and 2 or 0) + (breakdownProgress >= 0.40 and 4 or 0)
            id = id .. "/" .. stage
            -- Only the cutting mechanism produces HEADER_WORK_FAILURE. Keep
            -- smooth changes to duration and width on the usual sync step.
            if header ~= nil and breakdown.componentId == header.workComponentId
                and ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED ~= false then
                local period, _, _, count = ADS_Headers.getSkipPattern(header, breakdownProgress)
                id = id .. "/" .. (period or 0) .. "/" .. (count or 0)
            end
        end
        breakdownProgress = math.floor(breakdownProgress / syncStep + 0.5) * syncStep
        local visible = breakdown.isVisible and 1 or 0
        local selected = breakdown.isSelectedForRepair and 1 or 0
        table.insert(parts, string.format(
            "%s,%.4f,%d,%d,%s,%d",
            id,
            breakdownProgress,
            visible,
            selected,
            tostring(breakdown.componentId or ""),
            terminal and 1 or 0
        ))
    end

    if #parts > 1 then table.sort(parts) end
    return table.concat(parts, ";")
end

local function serializeDebugEffects(debugEffects)
    if not debugEffects or next(debugEffects) == nil then return "" end
    local records = {}
    for effectId, parameters in pairs(debugEffects) do
        local fields = { "v5e", ADS_Utils.encodeDelimitedString(effectId) }
        local parameterNames = {}
        for parameterName, _ in pairs(parameters or {}) do
            table.insert(parameterNames, parameterName)
        end
        if #parameterNames > 1 then table.sort(parameterNames) end
        table.insert(fields, tostring(#parameterNames))
        for _, parameterName in ipairs(parameterNames) do
            table.insert(fields, ADS_Utils.encodeDelimitedString(parameterName))
            table.insert(fields, string.format("%.17g", tonumber(parameters[parameterName]) or 0))
        end
        table.insert(records, table.concat(fields, ","))
    end
    if #records > 1 then table.sort(records) end
    return table.concat(records, ";")
end

local function deserializeDebugEffects(serialized)
    local debugEffects = {}
    for record in string.gmatch(serialized or "", "([^;]+)") do
        local fields = {}
        for field in string.gmatch(record, "([^,]+)") do
            table.insert(fields, field)
        end
        if fields[1] == "v5e" then
            local effectId = ADS_Utils.decodeDelimitedString(fields[2])
            local parameterCount = tonumber(fields[3])
            if effectId ~= "" and parameterCount ~= nil and #fields == 3 + parameterCount * 2 then
                local parameters = {}
                local valid = true
                for index = 1, parameterCount do
                    local parameterName = ADS_Utils.decodeDelimitedString(fields[2 + index * 2])
                    local value = tonumber(fields[3 + index * 2])
                    if parameterName == "" or value == nil then
                        valid = false
                        break
                    end
                    parameters[parameterName] = value
                end
                if valid then
                    debugEffects[effectId] = parameters
                end
            end
        end
    end
    -- Older saves used separate visual prototypes. Keep their selected profile
    -- and parameters as one regular debug contribution to the production effect.
    local smoke = debugEffects.EXHAUST_SMOKE_EFFECT
    for _, retiredName in ipairs({"EXHAUST_PUFF_TEST_EFFECT", "EXHAUST_SMOKE_TEST_EFFECT", "DARK_EXHAUST_EFFECT"}) do
        if smoke == nil and debugEffects[retiredName] ~= nil then
            smoke = debugEffects[retiredName]
            smoke.profile = smoke.profile or 1
        end
        debugEffects[retiredName] = nil
    end
    debugEffects.EXHAUST_SMOKE_EFFECT = smoke
    return debugEffects
end

M.serializeDebugEffects = serializeDebugEffects
M.deserializeDebugEffects = deserializeDebugEffects

local function getTargetAdsSpec(vehicle)
    if vehicle == nil then
        return nil, false
    end
    if vehicle.spec_AdvancedDamageSystem ~= nil then
        return vehicle.spec_AdvancedDamageSystem, false
    end
    if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return vehicle.spec_AdvancedDamageSystemImplement, true
    end
    return nil, false
end

local function isTargetAdsExcluded(vehicle, isImplement)
    if vehicle == nil then
        return true
    end
    if isImplement then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
            and ADS_ImplementState.isSupportedFrontLoader(vehicle) then
            return false
        end
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil then
            return not ADS_ImplementState.isSupportedImplement(vehicle)
        end
        if vehicle.getIsADSExcluded ~= nil then
            return vehicle:getIsADSExcluded() == true
        end
        return vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded() == true
    end
    return vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() == true
end

local function getHitchImplementIdentity(object)
    return tostring((object.getUniqueId ~= nil and object:getUniqueId()) or object.uniqueId or object.configFileName or "-")
end

local function getHitchNetworkId(object)
    return tonumber(NetworkUtil ~= nil and NetworkUtil.getObjectId ~= nil and NetworkUtil.getObjectId(object)
        or object.id) or 0
end

local function serializeHitchHoldStates(states, forSave)
    if not states or next(states) == nil then return "" end
    local records = {}
    for index, state in pairs(states) do
        -- v6 keeps the same envelope/fields, distinguishing raised passive
        -- strokes and completed lowered holds from legacy lower-command leakage.
        table.insert(records, string.format("v6h,%d,%s,%d,%.6f,%.6f,%d,%d", index,
            ADS_Utils.encodeDelimitedString(state.implementId), forSave and 0 or state.networkId,
            state.alpha, state.speedRatio, state.forced and 1 or 0, state.moveDown and 1 or 0))
    end
    if #records > 1 then table.sort(records) end
    return table.concat(records, ";")
end

local function deserializeHitchHoldStates(serialized)
    local states = {}
    for record in string.gmatch(serialized or "", "([^;]+)") do
        local version, index, id, networkId, alpha, speed, forced, moveDown = string.match(record,
            "^v([56])h,(%d+),([^,]+),(%d+),([^,]+),([^,]+),([01]),([01])$")
        index, networkId, alpha, speed = tonumber(index), tonumber(networkId), tonumber(alpha), tonumber(speed)
        if index ~= nil and index > 0 and index <= 65535 and networkId ~= nil and networkId <= 4294967295
            and alpha ~= nil and alpha >= 0 and alpha <= 1
            and speed ~= nil and speed >= 0 and speed <= 1 then
            states[index] = {implementId = ADS_Utils.decodeDelimitedString(id), networkId = networkId,
                alpha = alpha, speedRatio = speed, forced = forced == "1", moveDown = moveDown == "1",
                legacyMoveDown = version == "5" and forced == "1" and moveDown == "1"}
        end
    end
    return states
end

-- Cotton mechanism poses share the existing extensible performance string.
-- Native Baler owns crop volumes and physical modules; these records restore only
-- commands, queued formation, poses and unfinished/overflow bookkeeping omitted
-- by the native Baler save, without copying crop volumes or physical bale objects.
local function serializeCottonModuleState(state)
    if state == nil then return "" end
    local parts = {string.format("v7c,%d,%d,%d,%d,%d,%d,%.6f,%.6f", state.unloadingState,
        state.platformReady and 1 or 0, state.platformDrop and 1 or 0,
        state.bufferStarted and 1 or 0, state.finishPending and 1 or 0, state.moduleReady and 1 or 0,
        state.lastBaleFillLevel, state.overflow)}
    local names = {}
    for name in pairs(state.animations or {}) do names[#names + 1] = name end
    if #names > 1 then table.sort(names) end
    for _, name in ipairs(names) do
        local animation = state.animations[name]
        parts[#parts + 1] = string.format("v7a,%s,%.6f,%.6f,%d", ADS_Utils.encodeDelimitedString(name),
            animation.time, animation.speed, animation.playing and 1 or 0)
    end
    return table.concat(parts, ";")
end

local function deserializeCottonModuleState(serialized)
    local state, animations = nil, {}
    for record in string.gmatch(serialized or "", "([^;]+)") do
        local status, ready, dropping, buffer, pending, moduleReady, lastFill, overflow = record:match(
            "^v7c,(%d+),([01]),([01]),([01]),([01]),([01]),([^,]+),([^,]+)$")
        status, lastFill, overflow = tonumber(status), tonumber(lastFill), tonumber(overflow)
        if status ~= nil and Baler ~= nil
            and (status == Baler.UNLOADING_CLOSED or status == Baler.UNLOADING_OPENING
                or status == Baler.UNLOADING_OPEN or status == Baler.UNLOADING_CLOSING)
            and lastFill ~= nil and lastFill >= -1 and lastFill < math.huge
            and overflow ~= nil and overflow >= 0 and overflow < math.huge then
            state = {unloadingState = status, platformReady = ready == "1", platformDrop = dropping == "1",
                bufferStarted = buffer == "1", finishPending = pending == "1", moduleReady = moduleReady == "1",
                lastBaleFillLevel = lastFill, overflow = overflow}
        end
        local name, time, speed, playing = record:match("^v7a,([^,]+),([^,]+),([^,]+),([01])$")
        time, speed = tonumber(time), tonumber(speed)
        if name ~= nil and time ~= nil and time >= 0 and time <= 1
            and speed ~= nil and speed >= -100 and speed <= 100 then
            name = ADS_Utils.decodeDelimitedString(name)
            if name ~= "" then animations[name] = {time = time, speed = speed, playing = playing == "1"} end
        end
    end
    if state ~= nil then state.animations = animations end
    return state
end

local function serializePerformanceState(spec, forSave)
    local breakdowns = spec.activeBreakdowns or {}
    local pressureState = breakdowns.LOW_ENGINE_OIL_PRESSURE
    if forSave and pressureState ~= nil then
        -- Pressure is recomputed once the engine runs again.
        local persistent = {}
        for id, breakdown in pairs(breakdowns) do
            if id ~= "LOW_ENGINE_OIL_PRESSURE" then persistent[id] = breakdown end
        end
        breakdowns = persistent
    end
    local parts = {}
    local preservePrecision = false
    if not forSave and pressureState ~= nil then
        local deficit = pressureState.breakdownProgress
        local cfg = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
        -- Four-digit rounding can land exactly on a strict threshold.
        preservePrecision = math.abs(deficit - (1 - cfg.KNOCK_RATIO)) <= 0.00005
            or math.abs(deficit - (1 - cfg.CRITICAL_RATIO)) <= 0.00005
    end
    for _, part in ipairs({ADS_Utils.serializeBreakdowns(breakdowns, preservePrecision
        or (spec.adsVehicleCapabilities ~= nil and spec.adsVehicleCapabilities.mower ~= nil)),
        serializeDebugEffects(spec.debugEffects), serializeHitchHoldStates(spec.hitchHoldDriftStates, forSave),
        serializeCottonModuleState(spec.cottonModuleState)}) do
        if part ~= "" then table.insert(parts, part) end
    end
    if not forSave and M.getHarvestProcessingFault(spec) then
        local stage = M.getThreshingWarningStage(spec)
        if stage > 0 then table.insert(parts, "tw," .. stage) end
    end
    -- An optional network-only record preserves both latches across late
    -- joins and coalesced voltage changes without changing the stream layout.
    if not forSave and spec.cabTerminalOff then
        table.insert(parts, spec.instrumentsOff and "dp,2" or "dp,1")
    end
    return table.concat(parts, ";")
end

function M.serializeImplementState(spec, preservePrecision)
    if spec == nil then
        return ""
    end
    local parts = {}
    for _, part in ipairs({
        ADS_Utils.serializeBreakdowns(spec.activeBreakdowns or {}, preservePrecision == true
            or (spec.implementCapabilities ~= nil and (spec.implementCapabilities.header ~= nil
                or spec.implementCapabilities.mower ~= nil))),
        serializeDebugEffects(spec.debugEffects)
    }) do
        if part ~= "" then
            table.insert(parts, part)
        end
    end
    return table.concat(parts, ";")
end

local function hasEnteredPlayerInVehicleChain(rootVehicle)
    if rootVehicle == nil then
        return false
    end

    if rootVehicle.getIsEntered ~= nil and rootVehicle:getIsEntered() then
        return true
    end

    if rootVehicle.getChildVehicles ~= nil then
        for _, vehicle in ipairs(rootVehicle:getChildVehicles()) do
            if vehicle ~= nil and vehicle.getIsEntered ~= nil and vehicle:getIsEntered() then
                return true
            end
        end
    end

    return false
end

-- ==========================================================
--                    SCHEMA REGISTRATION
-- ==========================================================

function M.registerSavegameSchema(schemaSavegame, baseKey)
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#breakdowns", "Breakdowns, debug effects and authoritative hitch hold poses")
    schemaSavegame:register(XMLValueType.STRING, baseKey .. "#operationWarnings", "Server warning exposure in operating milliseconds")
    schemaSavegame:register(XMLValueType.FLOAT, baseKey .. "#fuelLineAir", "Air fraction in a leaking diesel supply line")
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

function M.initializeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if ADS_ExhaustPuffs ~= nil then ADS_ExhaustPuffs.release(vehicle) end
    spec.debugData = {}
    spec.operationWarnings = nil
    spec.activeBreakdowns = {}
    spec.debugEffects = {}
    spec.starterTest = nil
    spec.starterPreview = nil
    spec.starterEngagedMs, spec.starterReleaseMs = nil, nil
    spec.physicalStarterReleased, spec.starterStalled = nil, nil
    spec.hitchHoldDriftStates = {}
    spec.hitchHoldRestorePending = {}
    -- Derived server-only samples; poses remain the saved/networked state.
    spec.hydraulicHoldDriftCache = nil
    if vehicle.spec_cylindered ~= nil then vehicle.spec_cylindered.adsWorkEquipmentInput = nil end
    spec.effectRuntime = {}
    spec.effectRevision = 0
    spec.resolvedEffectCache = {}
    spec.neutralHitchRevision, spec.neutralCylinderRevision = nil, nil
    spec.effectUpdateBatchDepth = 0
    spec.effectUpdateBatchResolvedChanged = false
    spec.effectUpdateBatchLifecycleChanged = false
    spec.activeIndicators = {}
    spec.syncedThreshingWarning = nil
    spec.activeFunctions = {}
    spec.originalFunctions = {}
    spec.pendingSideNotifications = {}
    spec.wheelSeizureTargetIndex = nil
    spec.wheelSeizureTargetWheel = nil
    spec.wheelSeizureTargetCrawlerOnly = nil
    spec.lastAppliedMotorPerformanceScale = nil
    spec.glowPlugCycle = nil
    spec.coldCrankProgress, spec.dieselRunningHeat = nil, nil
    spec.dieselPrime = nil
    spec.crankSmokeProgress = nil
    spec.coldCrankSound = nil
    spec.starterTail = nil
    spec.pendingCrankMs = nil
    spec.dieselAfterStart, spec.remoteDieselStart, spec.dieselIdleBlendMs = nil, nil, nil
    spec.observedStarter = nil
    spec.starterAttemptInProgress = false
    spec.depletedStarterPlayed = nil
    spec.starterAttemptNextAllowedTimeMs = 0
    spec.ignitionLockStartHeld = false
    spec.ignitionLockStartTriggered = false
    spec.allowNativeMotorStartingDepth = 0
end

function M.invalidateResolvedEffects(vehicle)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil then
        return 0
    end

    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0) + 1
    spec.neutralHitchRevision, spec.neutralCylinderRevision = nil, nil
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}
    return spec.effectRevision
end

local function commitResolvedEffectChanges(vehicle, resolvedChanged, lifecycleChanged)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil or (resolvedChanged ~= true and lifecycleChanged ~= true) then
        return
    end

    if (tonumber(spec.effectUpdateBatchDepth) or 0) > 0 then
        spec.effectUpdateBatchResolvedChanged = spec.effectUpdateBatchResolvedChanged == true or resolvedChanged == true
        spec.effectUpdateBatchLifecycleChanged = spec.effectUpdateBatchLifecycleChanged == true or lifecycleChanged == true
        return
    end

    if resolvedChanged then
        M.invalidateResolvedEffects(vehicle)
        if not isImplement then
            M.refreshMotorPerformance(vehicle, false)
        end
    end
    if lifecycleChanged and not isImplement and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
end

function M.beginEffectUpdateBatch(vehicle)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil then
        return false
    end

    spec.effectUpdateBatchDepth = math.max(math.floor(tonumber(spec.effectUpdateBatchDepth) or 0), 0) + 1
    return true
end

function M.endEffectUpdateBatch(vehicle, resolvedChanged, lifecycleChanged)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil or (tonumber(spec.effectUpdateBatchDepth) or 0) <= 0 then
        return false
    end

    spec.effectUpdateBatchDepth = spec.effectUpdateBatchDepth - 1
    if spec.effectUpdateBatchDepth > 0 then
        return false
    end

    resolvedChanged = spec.effectUpdateBatchResolvedChanged == true or resolvedChanged == true
    lifecycleChanged = spec.effectUpdateBatchLifecycleChanged == true or lifecycleChanged == true
    spec.effectUpdateBatchResolvedChanged = false
    spec.effectUpdateBatchLifecycleChanged = false
    commitResolvedEffectChanges(vehicle, resolvedChanged, lifecycleChanged)
    return resolvedChanged or lifecycleChanged
end

local function normalizeBreakdownsTable(activeBreakdowns, dropUnknown)
    local normalizedBreakdowns = {}
    for id, breakdown in pairs(type(activeBreakdowns) == "table" and activeBreakdowns or {}) do
        local canonicalId = normalizeConditionName(id)
        local definition = M.ConditionRegistry[canonicalId]
        local entry = nil
        if type(breakdown) == "table" and (not dropUnknown or definition ~= nil) then
            entry = breakdown
            entry.breakdownProgress = math.clamp(
                tonumber(entry.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
                0.0,
                1.0
            )
            entry.isVisible = entry.isVisible == true
            entry.isSelectedForRepair = entry.isSelectedForRepair == true
            if definition ~= nil and definition.componentId ~= nil
                and (entry.componentId == nil or entry.componentId == "") then
                entry.componentId = definition.componentId
            end
        end
        if entry ~= nil
            and (normalizedBreakdowns[canonicalId] == nil or id == canonicalId) then
            normalizedBreakdowns[canonicalId] = entry
        end
    end
    return normalizedBreakdowns
end

local function normalizeDebugEffectsTable(debugEffects)
    local normalizedDebugEffects = {}
    for effectId, parameters in pairs(type(debugEffects) == "table" and debugEffects or {}) do
        local canonicalEffectId, effectDefinition = M.getEffectDefinition(effectId)
        if effectDefinition ~= nil and type(parameters) == "table" then
            for parameterName, value in pairs(parameters) do
                if type(parameterName) ~= "string" or tonumber(value) == nil then
                    parameters[parameterName] = nil
                else
                    parameters[parameterName] = tonumber(value)
                end
            end
            -- Prefer an explicitly canonical entry if both the current and a
            -- legacy alias were present in an old serialized debug state.
            if normalizedDebugEffects[canonicalEffectId] == nil or effectId == canonicalEffectId then
                normalizedDebugEffects[canonicalEffectId] = parameters
            end
        end
    end
    return normalizedDebugEffects
end

function M.deserializeImplementState(vehicle, serialized)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil then
        return false
    end
    local text = type(serialized) == "string" and serialized or ""
    spec.activeBreakdowns = normalizeBreakdownsTable(ADS_Utils.deserializeBreakdowns(text), true)
    spec.debugEffects = normalizeDebugEffectsTable(deserializeDebugEffects(text))
    M.invalidateResolvedEffects(vehicle)
    return true
end

function M.normalizeState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.activeBreakdowns = type(spec.activeBreakdowns) == "table" and spec.activeBreakdowns or {}
    spec.debugEffects = type(spec.debugEffects) == "table" and spec.debugEffects or {}
    spec.hitchHoldDriftStates = type(spec.hitchHoldDriftStates) == "table" and spec.hitchHoldDriftStates or {}
    spec.hitchHoldRestorePending = type(spec.hitchHoldRestorePending) == "table" and spec.hitchHoldRestorePending or {}
    spec.cottonModuleState = type(spec.cottonModuleState) == "table" and spec.cottonModuleState or nil
    spec.cottonModuleRestorePending = spec.cottonModuleRestorePending == true
    spec.effectRuntime = type(spec.effectRuntime) == "table" and spec.effectRuntime or {}
    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0)
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}
    spec.effectUpdateBatchDepth = math.max(math.floor(tonumber(spec.effectUpdateBatchDepth) or 0), 0)
    spec.effectUpdateBatchResolvedChanged = spec.effectUpdateBatchResolvedChanged == true
    spec.effectUpdateBatchLifecycleChanged = spec.effectUpdateBatchLifecycleChanged == true
    spec.activeIndicators = type(spec.activeIndicators) == "table" and spec.activeIndicators or {}
    spec.activeFunctions = type(spec.activeFunctions) == "table" and spec.activeFunctions or {}
    spec.originalFunctions = type(spec.originalFunctions) == "table" and spec.originalFunctions or {}
    spec.pendingSideNotifications = type(spec.pendingSideNotifications) == "table"
        and spec.pendingSideNotifications
        or {}
    spec.lastAppliedMotorPerformanceScale = tonumber(spec.lastAppliedMotorPerformanceScale)
    spec.starterAttemptInProgress = spec.starterAttemptInProgress == true
    spec.starterAttemptNextAllowedTimeMs = math.max(
        tonumber(spec.starterAttemptNextAllowedTimeMs) or 0,
        0
    )
    spec.ignitionLockStartHeld = spec.ignitionLockStartHeld == true
    spec.ignitionLockStartTriggered = spec.ignitionLockStartTriggered == true
    spec.allowNativeMotorStartingDepth = math.max(
        math.floor(tonumber(spec.allowNativeMotorStartingDepth) or 0),
        0
    )

    spec.activeBreakdowns = normalizeBreakdownsTable(spec.activeBreakdowns, false)
    spec.debugEffects = normalizeDebugEffectsTable(spec.debugEffects)
end

-- ----------------------------------------------------------
--                     STATE MUTATION
-- ----------------------------------------------------------

function M.setBreakdownVisible(vehicle, breakdownId, isVisible)
    local breakdown = M.getActiveBreakdowns(vehicle)[normalizeConditionName(breakdownId)]
    if breakdown == nil or breakdown.isVisible == (isVisible == true) then
        return false
    end

    breakdown.isVisible = isVisible == true
    M.raiseDirty(vehicle)
    return true
end

function M.clearNotifications(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil then
        spec.pendingSideNotifications = {}
    end
end

function M.setBreakdownSelectedForRepair(vehicle, breakdownId, isSelected)
    local breakdown = M.getActiveBreakdowns(vehicle)[normalizeConditionName(breakdownId)]
    if breakdown == nil or breakdown.isSelectedForRepair == (isSelected == true) then
        return false
    end

    breakdown.isSelectedForRepair = isSelected == true
    M.raiseDirty(vehicle)
    return true
end

function M.getActiveBreakdowns(vehicle)
    local spec = getTargetAdsSpec(vehicle)
    return spec ~= nil and spec.activeBreakdowns or {}
end

-- ==========================================================
--                      SAVE AND LOAD
-- ==========================================================

function M.saveState(vehicle, xmlFile, key)
    M.captureCottonModuleState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    xmlFile:setValue(key .. "#breakdowns", serializePerformanceState(spec, true))
    if spec.activeBreakdowns and spec.activeBreakdowns.FUEL_LINE_AIR_LEAK then
        local air = ADS_DieselFuel.saveAir(vehicle)
        if air then xmlFile:setValue(key .. "#fuelLineAir", air) end
    end
    -- Timers are server inputs. Only the resulting component evidence is replicated.
    if spec.operationWarnings ~= nil then
        local entries = {}
        for id, exposure in pairs(spec.operationWarnings) do
            if exposure.elapsed > 0 then
                entries[#entries + 1] = string.format("%s:%.17g:%.17g:%.17g", id,
                    exposure.elapsed, exposure.critical, exposure.recovery)
            end
        end
        if #entries > 0 then xmlFile:setValue(key .. "#operationWarnings", table.concat(entries, ";")) end
    end
end

function M.loadState(vehicle, xmlFile, key)
    local spec = vehicle.spec_AdvancedDamageSystem
    local serialized = xmlFile:getValue(key .. "#breakdowns", "")
    spec.activeBreakdowns = serialized ~= nil and serialized ~= ""
        and ADS_Utils.deserializeBreakdowns(serialized)
        or {}
    spec.activeBreakdowns.LOW_ENGINE_OIL_PRESSURE = nil
    if spec.activeBreakdowns.FUEL_LINE_AIR_LEAK then
        ADS_DieselFuel.loadAir(spec, xmlFile:getValue(key .. "#fuelLineAir"))
    end
    spec.syncedThreshingWarning = nil
    spec.operationWarnings = nil
    local saved = xmlFile:getValue(key .. "#operationWarnings", "") or ""
    for id, elapsed, critical, recovery in saved:gmatch("([%w_]+):([^:;]+):([^:;]+):([^:;]+)") do
        local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[id]
        if rule ~= nil and rule.ENABLED and tonumber(elapsed) and tonumber(critical) and tonumber(recovery) then
            spec.operationWarnings = spec.operationWarnings or {}
            spec.operationWarnings[id] = {
                elapsed = math.clamp(tonumber(elapsed), 0, rule.FULL_MS),
                critical = math.clamp(tonumber(critical), 0, rule.CRITICAL_MS),
                recovery = math.clamp(tonumber(recovery), 0, rule.RECOVERY_MS)
            }
        end
    end
    spec.debugEffects = deserializeDebugEffects(serialized)
    spec.hitchHoldDriftStates = deserializeHitchHoldStates(serialized)
    spec.cottonModuleState = deserializeCottonModuleState(serialized)
    spec.cottonModuleRestorePending = spec.cottonModuleState ~= nil
    spec.hydraulicHoldDriftCache = nil
    if vehicle.spec_cylindered ~= nil then vehicle.spec_cylindered.adsWorkEquipmentInput = nil end
    spec.hitchHoldRestorePending = {}
    for index, state in pairs(spec.hitchHoldDriftStates) do
        -- Earlier saves used the native lower command for passive leakage.
        -- Keep their pose, but restore the new raised command state on attach.
        if state.legacyMoveDown then state.moveDown = false end
        spec.hitchHoldRestorePending[index] = true
    end
    M.normalizeState(vehicle)
    M.invalidateResolvedEffects(vehicle)
end

-- ==========================================================
--                   NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                       INITIAL STREAM
-- ----------------------------------------------------------

function M.writeStream(vehicle, streamId, isUpdate)
    M.captureCottonModuleState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local serialized = serializePerformanceState(spec)
    -- Subsequent transitions use effect events. Never replay a crank from a
    -- later breakdown update or persist it in a savegame.
    if not isUpdate and spec.effectRuntime ~= nil then
        local failure = spec.effectRuntime.ENGINE_FAILURE
        local hard = spec.effectRuntime.ENGINE_HARD_START_MODIFIER
        local active = failure and failure.status == "CRANKING" and failure or hard
        if hard and hard.status == "PASSED" and spec.pendingCrankMs then
            -- A new listener in the short handoff gap needs only the pending
            -- exhaust impulse. Replaying the starter would duplicate the catch.
            serialized = string.format("sd,%d%s;", spec.pendingCrankMs, spec.physicalStarterReleased and ",r" or "") .. serialized
        elseif (spec.startButtonHeld or spec.physicalStarterReleased) and active and active.status == "CRANKING" then
            local pitch = M.getStarterPitchTarget(vehicle, active)
            if active.drive then
                if active.drive.fuel then
                    serialized = string.format("sf,%d;", active.drive.fuel.mistCode or 1) .. serialized
                end
                local rpm = math.floor(active.drive.rpm + 0.5)
                serialized = string.format("sn,%d;", active.drive.runUp and -rpm or rpm) .. serialized
            end
            serialized = string.format("sp,%d;", math.floor(-pitch * 10000 + 0.5)) .. serialized
            local cue = active == hard and hard.starterCue
            if cue and (active.crankDurationMs or active.drive) then
                if active.drive then
                    serialized = string.format("sr,%d,%d;", math.floor((cue.rate or 0) * 10000 + 0.5),
                        math.floor(active.drive.elapsedMs)) .. serialized
                end
                local suffix = cue.profile ~= "" and "," .. cue.profile or ""
                serialized = string.format("%s,%d,%d,%d%s;", cue.cold and "cf" or "wf",
                    cue.total == 0 and 1 or math.floor(hard.timer + 0.5), cue.seed, cue.total, suffix) .. serialized
            end
            serialized = (active == failure and "sc,1;" or "sc,2;") .. serialized
        end
    end
    -- Only a joining observer needs the phase snapshot. Ordinary changes
    -- use short effect events, independent of breakdown revisions.
    if not isUpdate then
        if spec.dieselAfterStart then
            serialized = "sa;" .. serialized
        elseif spec.dieselIdleBlendMs then
            -- A joiner follows the rising wave without hearing a past miss.
            serialized = string.format("si,%d;", math.floor(spec.dieselIdleBlendMs)) .. serialized
        end
    end
    streamWriteString(streamId, serialized)
end

function M.readStream(vehicle, streamId, isUpdate)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not isUpdate then spec.remoteDieselStart, spec.dieselIdleBlendMs = nil, nil end
    local previousBreakdowns = spec.activeBreakdowns or {}
    local serialized = streamReadString(streamId)
    if serialized:sub(1, 3) == "sa;" then
        spec.remoteDieselStart = true
        serialized = serialized:sub(4)
    elseif not isUpdate and serialized:sub(1, 3) == "si," then
        local age, nextIndex = serialized:match("^si,(%d+);()")
        if age then
            spec.dieselIdleBlendMs = tonumber(age)
            serialized = serialized:sub(nextIndex)
        end
    end
    local crank = serialized:match("^sc,([12]);")
    if crank then
        serialized = serialized:sub(6)
        local kind, remaining, seed, total, profile, nextIndex = serialized:match("^([cw])f,(%d+),(%d+),(%d+),?([%a+]*);()")
        if remaining then serialized = serialized:sub(nextIndex) end
        local rate, age, afterRate = serialized:match("^sr,(%d+),(%d+);()")
        if rate then serialized = serialized:sub(afterRate) end
        local drop, afterPitch = serialized:match("^sp,(%d+);()")
        if drop then serialized = serialized:sub(afterPitch) end
        local rpm, afterRpm = serialized:match("^sn,(%-?%d+);()")
        if rpm then serialized = serialized:sub(afterRpm) end
        local mist, afterMist = serialized:match("^sf,(%d+);()")
        if mist then serialized = serialized:sub(afterMist) end
        M.receiveStarterSound(vehicle, crank == "1" and "ENGINE_FAILURE" or "ENGINE_HARD_START_MODIFIER",
            "CRANKING", true, drop and -tonumber(drop) / 10000, nil, tonumber(rpm), tonumber(mist))
        if remaining then
            M.receiveColdCrankSound(vehicle, tonumber(remaining), tonumber(seed), tonumber(total), profile, kind == "w")
            if rate then
                M.receiveCrankProgress(vehicle, tonumber(seed), tonumber(total) - tonumber(remaining),
                    tonumber(rate) / 10000, tonumber(age))
            end
        end
    elseif serialized:sub(1, 3) == "sd," then
        local duration, released, nextIndex = serialized:match("^sd,(%d+)(,?r?);()")
        if duration then
            if released == ",r" then
                spec.physicalStarterReleased = true
                spec.starterReleaseMs = g_currentMission.time
            end
            spec.pendingCrankMs = tonumber(duration)
            serialized = serialized:sub(nextIndex)
        end
    end
    local previousDebugEffects = spec.debugEffects or {}
    if ADS_Electrical ~= nil and ADS_Electrical.syncDisplayPower ~= nil then
        local cut = serialized:match("^dp,([12])$") or serialized:match(";dp,([12])$")
        ADS_Electrical.syncDisplayPower(vehicle, tonumber(cut) or 0)
    end
    spec.activeBreakdowns = ADS_Utils.deserializeBreakdowns(serialized)
    spec.syncedThreshingWarning = nil
    if M.getHarvestProcessingFault(spec) then
        spec.syncedThreshingWarning = tonumber(serialized:match(";tw,([12])")) or 0
    end
    spec.debugEffects = deserializeDebugEffects(serialized)
    spec.hitchHoldDriftStates = deserializeHitchHoldStates(serialized)
    spec.cottonModuleState = deserializeCottonModuleState(serialized)
    spec.cottonModuleRestorePending = spec.cottonModuleState ~= nil
    spec.hitchHoldRestorePending = {}
    for index in pairs(spec.hitchHoldDriftStates) do spec.hitchHoldRestorePending[index] = true end
    M.normalizeState(vehicle)

    local resolvedChanged, lifecycleChanged = M.getEffectChangeFlags(
        vehicle,
        previousBreakdowns,
        spec.activeBreakdowns
    )
    local changedDebugEffectIds = {}
    for effectId, _ in pairs(previousDebugEffects) do
        if serializeDebugEffects({ [effectId] = previousDebugEffects[effectId] })
            ~= serializeDebugEffects({ [effectId] = spec.debugEffects[effectId] }) then
            changedDebugEffectIds[effectId] = true
        end
    end
    for effectId, _ in pairs(spec.debugEffects) do
        if serializeDebugEffects({ [effectId] = previousDebugEffects[effectId] })
            ~= serializeDebugEffects({ [effectId] = spec.debugEffects[effectId] }) then
            changedDebugEffectIds[effectId] = true
        end
    end
    for effectId, _ in pairs(changedDebugEffectIds) do
        M.resetEffectRuntime(vehicle, effectId)
        resolvedChanged = true
        lifecycleChanged = true
    end
    if resolvedChanged then
        M.invalidateResolvedEffects(vehicle)
    end
    return resolvedChanged, lifecycleChanged
end

-- ----------------------------------------------------------
--                       UPDATE STREAM
-- ----------------------------------------------------------

function M.writeUpdateStream(vehicle, streamId, dirtyMask)
    local spec = vehicle.spec_AdvancedDamageSystem
    if streamWriteBool(streamId, bitAND(dirtyMask, spec.adsDirtyFlag_breakdowns) ~= 0) then
        M.writeStream(vehicle, streamId, true)
    end
end

function M.readUpdateStream(vehicle, streamId)
    if streamReadBool(streamId) then
        local spec = vehicle.spec_AdvancedDamageSystem
        local previousStage = spec.syncedThreshingWarning
        local resolvedChanged, lifecycleChanged = M.readStream(vehicle, streamId, true)
        if lifecycleChanged then
            vehicle:reconcileEffectLifecycle()
        else
            if resolvedChanged then
                -- Severity-only updates do not add or remove handlers, but the motor
                -- properties must still follow the new effect values.
                M.refreshMotorPerformance(vehicle, false)
            end
            -- Crop intake can stop or resume at a headland with unchanged fault
            -- progress. Only the threshing unit has a processing-dependent GENERAL.
            if previousStage ~= spec.syncedThreshingWarning and spec.activeBreakdowns.HARVEST_PROCESSING_SYSTEM_WEAR then
                vehicle:recalculateAndApplyIndicators()
            end
        end
        return true
    end
    return false
end

-- ==========================================================
--                       DIRTY TRACKING
-- ==========================================================

function M.initializeSyncState(vehicle)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil then
        return
    end
    if isImplement then
        local header = spec.implementCapabilities and spec.implementCapabilities.header
        spec._lastSyncBreakdowns_serialized = serializeForDirtyCheck(spec, header)
            .. "|" .. serializeDebugEffects(spec.debugEffects)
        return
    end
    spec._lastSyncBreakdowns_serialized = serializeForDirtyCheck(spec)
        .. "|" .. serializeDebugEffects(spec.debugEffects)
        .. "|" .. serializeHitchHoldStates(spec.hitchHoldDriftStates)
        .. "|" .. serializeCottonModuleState(spec.cottonModuleState)
end

function M.raiseDirty(vehicle)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil or vehicle.isServer ~= true then
        return false
    end
    if isImplement then
        if spec.adsDirtyFlag_effects ~= nil and vehicle.raiseDirtyFlags ~= nil then
            spec.adsSyncRevision_effects = (spec.adsSyncRevision_effects or 0) + 1
            vehicle:raiseDirtyFlags(spec.adsDirtyFlag_effects)
            M.initializeSyncState(vehicle)
            return true
        end
        return false
    end
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    spec.adsSyncRevision_breakdowns = (spec.adsSyncRevision_breakdowns or 0) + 1
    vehicle:raiseDirtyFlags(spec.adsDirtyFlag_breakdowns)
    M.initializeSyncState(vehicle)
    return true
end

function M.markDirty(vehicle)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil or vehicle == nil or vehicle.isServer ~= true then
        return false
    end
    if isImplement then
        if spec.adsDirtyFlag_effects == nil or vehicle.raiseDirtyFlags == nil then
            return false
        end
        local header = spec.implementCapabilities and spec.implementCapabilities.header
        local serialized = serializeForDirtyCheck(spec, header)
            .. "|" .. serializeDebugEffects(spec.debugEffects)
        if spec._lastSyncBreakdowns_serialized ~= serialized then
            return M.raiseDirty(vehicle)
        end
        return false
    end
    if not canRaiseDirtyFlag(vehicle, spec) then
        return false
    end

    local serialized = serializeForDirtyCheck(spec)
        .. "|" .. serializeDebugEffects(spec.debugEffects)
        .. "|" .. serializeHitchHoldStates(spec.hitchHoldDriftStates)
        .. "|" .. serializeCottonModuleState(spec.cottonModuleState)
    if spec._lastSyncBreakdowns_serialized ~= serialized then
        return M.raiseDirty(vehicle)
    end

    return false
end

function M.updateActiveFunctions(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    -- The specialization calls this at its 100 ms cadence. Frame/physics hooks
    -- only consume these samples and account for movement since sampling.
    if vehicle.spec_baler ~= nil or spec.cottonModuleRestorePending or spec.cottonModuleState ~= nil then
        M.restoreCottonModuleState(vehicle)
        M.captureCottonModuleState(vehicle)
    end
    local loader = M.updateHydraulicHoldDriftStates(vehicle)
    if vehicle.spec_cylindered ~= nil and vehicle.spec_cylindered.adsWorkEquipmentInput ~= nil then
        M.updateWorkEquipmentStickingStates(vehicle)
    end
    if loader ~= nil and loader.spec_cylindered ~= nil and loader.spec_cylindered.adsWorkEquipmentInput ~= nil then
        M.updateWorkEquipmentStickingStates(loader)
    end
    for _, func in pairs(spec.activeFunctions or {}) do
        func(vehicle, dt)
    end
end


M.DASHBOARD = {
    ENGINE = "engine",
    WARNING = "warning",
    TRANSMISSION = "transmission",
    BRAKES = "brakes",
    BATTERY = "battery",
    COOLANT = "coolant",
    OIL = "oil"
}

M.COLORS = {
    DEFAULT = {1, 1, 1, 0.03},
    COOL = { 0.0097, 0.4287, 0.6445, 1 },
    WARNING  = { 1, 0.4287, 0.0006, 1 },
    CRITICAL = {0.8069, 0.0097, 0.0097, 1}
}

local color = ADS_VehiclePerformance.COLORS
local db = ADS_VehiclePerformance.DASHBOARD

ADS_VehiclePerformance.COLOR_PRIORITY = {
    [color.CRITICAL] = 3,
    [color.WARNING]  = 2,
    [color.COOL]     = 1,
    [color.DEFAULT]  = 0
}

-- ==========================================================
--                  PERFORMANCE REGISTRIES
-- ==========================================================

local function getTransmissionType(vehicle)
    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getTransmissionType ~= nil then
        return ADS_VehicleProfile.getTransmissionType(vehicle)
    end
    return AdvancedDamageSystem.TRANSMISSION_TYPES.UNKNOWN
end

--- Effects of overfilled UTTO on the transmission: hotter gearbox (a share of
--- its bad-lubrication heat), drag (less power, more fuel). Shared by the
--- separate-hydraulics and the shared-circuit overfill states.
function M.getTransmissionOverfillEffects()
    return {
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.MANUAL_BAD_LUBRICATION_EXTRA_HEAT
                        * ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.HEAT_SHARE
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.MANUAL_POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
                        * ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.HEAT_SHARE
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.AUTOMATIC_BAD_LUBRICATION_EXTRA_HEAT
                        * ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.HEAT_SHARE
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
                        * ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.HEAT_SHARE
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.CVT_BAD_LUBRICATION_EXTRA_HEAT
                        * ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.HEAT_SHARE
                },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.TORQUE },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.FUEL_CONSUMPTION },
            },
        },
    }
end

function M.isSharedHydraulicCircuit(vehicle)
    return ADS_Consumables ~= nil and ADS_Consumables.hasSeparateHydraulicOil ~= nil
        and not ADS_Consumables.hasSeparateHydraulicOil(vehicle)
end

function M.getUttoOverfillProgress(vehicle, startLevel)
    local spec = vehicle.spec_AdvancedDamageSystem
    local oil = spec ~= nil and spec.consumables ~= nil and spec.consumables.transmissionHydraulicOil or nil
    if oil == nil or ADS_Consumables == nil or ADS_Consumables.getOverfillProgress == nil then
        return 0.0
    end
    return ADS_Consumables.getOverfillProgress(oil, "transmissionHydraulicOil", startLevel)
end


local function isHydraulicSteppedTransmission(vehicle)
    local transmissionType = getTransmissionType(vehicle)
    return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
        or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
        or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
end

local function isVariableTransmission(vehicle)
    return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
end

function M.isEntryApplicable(vehicle, entry)
    if type(entry) ~= "table" then
        return true
    end
    if entry.isApplicable ~= nil then
        local isApplicable = type(entry.isApplicable) == "function"
            and entry.isApplicable(vehicle) == true
            or entry.isApplicable == true
        if not isApplicable then
            return false
        end
    end
    if entry.applicability ~= nil and ADS_Components ~= nil and ADS_Components.isApplicable ~= nil then
        return ADS_Components.isApplicable(vehicle, entry.applicability) == true
    end
    return true
end

-- ==========================================================
--                     EFFECT REGISTRY
-- ==========================================================

M.EFFECT_DELIVERY = {
    VALUE = "VALUE",
    HANDLER = "HANDLER",
    VALUE_AND_HANDLER = "VALUE_AND_HANDLER"
}

M.EFFECT_KINDS = {
    VALUE = "VALUE",
    BEHAVIOR = "BEHAVIOR",
    VALUE_AND_BEHAVIOR = "VALUE_AND_BEHAVIOR"
}

M.EFFECT_AGGREGATIONS = {
    SUM = "sum",
    MULTIPLY = "multiply",
    MINIMUM = "min",
    MAXIMUM = "max",
    BOOLEAN_OR = "boolean_or"
}

M.EFFECT_VALUE_MODES = {
    ADDITIVE_SCALE = "ADDITIVE_SCALE",
    DIRECT_SCALE = "DIRECT_SCALE",
    BOOLEAN = "BOOLEAN",
    NUMBER = "NUMBER"
}

local valueDelivery = M.EFFECT_DELIVERY.VALUE
local handledValueDelivery = M.EFFECT_DELIVERY.VALUE_AND_HANDLER
local valueModes = M.EFFECT_VALUE_MODES

local function getEffectKindForDelivery(delivery)
    if delivery == M.EFFECT_DELIVERY.HANDLER then
        return M.EFFECT_KINDS.BEHAVIOR
    elseif delivery == M.EFFECT_DELIVERY.VALUE_AND_HANDLER then
        return M.EFFECT_KINDS.VALUE_AND_BEHAVIOR
    end
    return M.EFFECT_KINDS.VALUE
end

local function defineEffect(aggregation, delivery, valueMode, minimumValue, maximumValue, runtimeDefaults, kind, domain)
    return {
        aggregation = aggregation,
        delivery = delivery,
        kind = kind or getEffectKindForDelivery(delivery),
        domain = domain or "motorized",
        valueMode = valueMode,
        valueBounds = {
            min = minimumValue,
            max = maximumValue
        },
        runtimeDefaults = runtimeDefaults or {}
    }
end

M.EffectRegistry = {
    -- Mean engine-running time between complete charging dropouts, in minutes.
    ALTERNATOR_CHARGE_DROPOUT_EFFECT = defineEffect(
        "min",
        handledValueDelivery,
        valueModes.NUMBER,
        0.1,
        120,
        { status = "IDLE", timer = 0 }
    ),
    ALTERNATOR_BEARING_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    ALTERNATOR_OUTPUT_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    BRAKE_FORCE_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0, { timer = 0, soundPlayed = false }),
    BREAKDOWN_PROBABILITIES_MODIFIER = defineEffect("sum", handledValueDelivery, valueModes.NUMBER, 0, 10),
    COOLANT_PUMP_BEARING_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    -- Fraction of the full coolant capacity lost over one configured maintenance interval.
    COOLANT_LEAK_RATE_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 2),
    CVT_MAX_RATIO_MODIFIER = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    CVT_PRESSURE_DROP_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 100000, { timer = 0, status = "IDLE" }),
    CVT_SLIP_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, {
        lastUpdateMs = 0,
        lastAccelerationFactor = 0.0,
        targetTorqueLoss = 0.0,
        appliedTorqueLoss = 0.0,
        speedRatio = 0.0,
        loadFactor = 0.0,
        lossTorque = 0.0,
        lostPowerHp = 0.0,
        extraHeat = 0.0,
        upperSlipActive = false
    }),
    EXHAUST_SMOKE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    ELECTRICAL_CONTACT_RESISTANCE_EFFECT = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 10, { timer = 0, status = "IDLE" }),
    EMPTY_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    ENGINE_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1, { status = "IDLE" }),
    ENGINE_HARD_START_MODIFIER = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 60, { timer = 0, status = "IDLE", currentCount = 0 }),
    ENGINE_MAX_HEAT_MODIFIER = defineEffect("sum", valueDelivery, valueModes.NUMBER, 0, 10),
    -- Mean engine-running time between hesitation incidents, in minutes.
    ENGINE_HESITATION_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0.1, 120, { timer = 0, status = "IDLE", cruiseState = 0 }),
    ENGINE_KNOCKING_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    ENGINE_LUBRICATION_LEVEL_MODIFIER = defineEffect("sum", valueDelivery, valueModes.NUMBER, -1, 0),
    -- Fraction of the engine heat added by mechanical issues such as bad lubrication.
    ENGINE_HEAT_MODIFIER = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    ENGINE_DEPOSIT_RATE_MODIFIER = defineEffect("sum", valueDelivery, valueModes.NUMBER, 0, 1),
    OIL_CONTAMINATION_RATE_MODIFIER = defineEffect("sum", valueDelivery, valueModes.NUMBER, 0, 1),
    ENGINE_LIMP_EFFECT = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    -- Mean engine-running time between seizure incidents, in minutes.
    ENGINE_SEIZURE_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0.1, 120, { timer = 0, status = "IDLE" }),
    ENGINE_STALLS_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 100000),
    ENGINE_TORQUE_MODIFIER = defineEffect(
        "sum",
        handledValueDelivery,
        valueModes.ADDITIVE_SCALE,
        -1,
        ADS_Config.VEHICLE_PERFORMANCE.ENGINE_TORQUE_MODIFIER_MAX
    ),
    FAN_CLUTCH_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    FAN_CLUTCH_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    FUEL_PUMP_TICKING_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    GEARBOX_WHINE_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    FINAL_DRIVE_WHINE_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    FUEL_CONSUMPTION_MODIFIER = defineEffect("sum", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 10),
    -- Fraction of discrete gear stages made unavailable; any positive value
    -- removes at least one stage, while 1.0 removes every stage.
    GEAR_STAGE_UNAVAILABLE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, {
        supported = false,
        status = "INACTIVE",
        blockedForward = {},
        blockedReverse = {},
        blockedGroups = {},
        blockedForwardCount = 0,
        blockedReverseCount = 0,
        totalForward = 0,
        totalReverse = 0,
        lastRequestedStage = nil,
        lastSelectedStage = nil,
        lastDirection = nil
    }),
    GEAR_REJECTION_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 100000, { timer = 0, status = "IDLE" }),
    GEAR_SHIFT_FAILURE_CHANCE = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, { timer = 0, status = "IDLE" }),
    HYDRAULIC_HOLD_DRIFT_EFFECT = defineEffect("max", handledValueDelivery, valueModes.DIRECT_SCALE, 0, 1, { status = "IDLE", timer = 0 }),
    HYDRAULIC_OIL_CONSUMPTION_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 50),
    -- Leaks of transmission parts: the UTTO also with separate hydraulics, whose
    -- leaks (HYDRAULIC_OIL_CONSUMPTION_MODIFIER) lose the hydraulic oil.
    TRANSMISSION_OIL_CONSUMPTION_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 50),
    -- Burst hose: share of the work hydraulics' oil tank lost per second while the
    -- pump runs (ADS_Consumables.applyHydraulicBurstLoss).
    HYDRAULIC_OIL_BURST_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Main pump wear and failure for the hydraulic simulation (ADS_Hydraulic):
    -- extra internal leakage at relief pressure, and the share of the delivery
    -- lost at any pressure (1 = the pump no longer delivers).
    HYDRAULIC_PUMP_LEAKAGE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    HYDRAULIC_PUMP_DELIVERY_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Valve block wear and failure for the simulation: spool leakage at relief
    -- pressure (share of a function's flow), relief pressure lost by a worn
    -- relief valve, and a failed block (1: the work functions get no oil).
    HYDRAULIC_VALVE_LEAKAGE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    HYDRAULIC_RELIEF_PRESSURE_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    HYDRAULIC_VALVE_BLOCK_FAILED = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Hitch lift cylinders for the simulation: oil passing the piston at relief
    -- pressure (share of the lifting flow); 1 = the hitch no longer lifts.
    HITCH_CYLINDER_LEAKAGE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- The same for the cylinders of the machine's own boom or arm.
    WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Work-circuit oil lost through a cracked hose at relief pressure (share of
    -- a work function's flow); 1 = burst, the work functions get no pressure.
    HYDRAULIC_HOSE_LEAKAGE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Electro-hydraulic spools opening only partly (undervoltage): share of a
    -- work function's flow lost at any pressure, without heat.
    HYDRAULIC_VALVE_OPENING_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    -- Fraction of the hydraulic heat added by mechanical issues such as bad lubrication.
    HYDRAULIC_HEAT_MODIFIER = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    HYDRAULIC_SPEED_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    WORK_EQUIPMENT_SPEED_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    HITCH_SPEED_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    WORK_EQUIPMENT_HOLD_DRIFT_EFFECT = defineEffect("max", valueDelivery, valueModes.DIRECT_SCALE, 0, 1),
    -- Command reversal dead time in milliseconds; native poses stay authoritative.
    WORK_EQUIPMENT_BACKLASH_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0,
        ADS_Config.HYDRAULICS.WORK_EQUIPMENT_BACKLASH.MAX_DELAY_MS),
    WORK_EQUIPMENT_STICKING_EFFECT = defineEffect("max", valueDelivery, valueModes.DIRECT_SCALE, 0, 1),
    IDLE_HUNTING_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, { timer = 0, rpmBackup = 0 }),
    LIGHTS_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    LIGHTS_FLICKER_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 100000, { timer = 0, status = "IDLE", maskBackup = 0 }),
    -- Undervoltage load shedding of the lights. Value 1.0 switches the lights
    -- off and latches them off until the effect is removed; the driver's
    -- light mask is restored then.
    LIGHTS_BROWNOUT_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    -- Per-consumer load multiplier (1.0 = full draw, 0.0 = switched off).
    -- Contributions name the consumer of ELECTRICAL.CONSUMERS in
    -- targetConsumer and are read through resolveEffectForConsumer.
    ELECTRICAL_CONSUMER_LOAD_MODIFIER = defineEffect("multiply", valueDelivery, valueModes.NUMBER, 0, 1),
    MAX_SPEED_MODIFIER = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    MOTOR_OIL_CONSUMPTION_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 10),
    -- Protective body treatment level: value 1.0 slows paint wear down ten
    -- times, intermediate values scale the protection linearly.
    PAINT_WEAR_RATE_MODIFIER = defineEffect("max", valueDelivery, valueModes.DIRECT_SCALE, 0, 1),
    TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 60, { timer = 0, status = "IDLE" }),
    PTO_AUTO_DISENGAGE_CHANCE = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0, 100000, { status = "IDLE" }),
    PTO_FAILURE = defineEffect("max", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    PTO_TORQUE_TRANSFER_MODIFIER = defineEffect("max", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 1),
    STEERING_SENSITIVITY_MODIFIER = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    STEERING_STATIC_BIAS_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    GLOW_PLUG_HEAT_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    GLOW_PLUG_DURATION_MODIFIER = defineEffect("max", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 1),
    STARTER_CURRENT_DRAW_MODIFIER = defineEffect("max", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 3),
    STARTER_ENGAGEMENT_FAILURE_EFFECT = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    STARTER_FULL_FAILURE_EFFECT = defineEffect("boolean_or", valueDelivery, valueModes.BOOLEAN, 0, 1),
    -- Mean regulating time between temporary sticking incidents, in minutes.
    THERMOSTAT_INTERMITTENT_STICK_EFFECT = defineEffect(
        "min",
        handledValueDelivery,
        valueModes.NUMBER,
        0.1,
        120,
        { status = "IDLE", timer = 0, stuckPosition = nil, lastPosition = nil }
    ),
    THERMOSTAT_MAX_OPENING_LIMIT = defineEffect("min", valueDelivery, valueModes.DIRECT_SCALE, 0, 1),
    THERMOSTAT_MIN_OPENING_LIMIT = defineEffect("max", valueDelivery, valueModes.DIRECT_SCALE, 0, 1),
    THERMOSTAT_RESPONSE_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    THERMOSTAT_STUCK_EFFECT = defineEffect("min", handledValueDelivery, valueModes.NUMBER, -1, 1),
    TRANSMISSION_MAX_HEAT_MODIFIER = defineEffect("sum", valueDelivery, valueModes.NUMBER, -1, 10),
    -- Fraction of the transmission heat added by mechanical issues such as bad lubrication.
    TRANSMISSION_HEAT_MODIFIER = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1),
    CLUTCH_SLIP_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, { slipFactor = 0.0 }),
    TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT = defineEffect(
        "max",
        handledValueDelivery,
        valueModes.NUMBER,
        0,
        1,
        {
            targetTorqueLoss = 0,
            appliedTorqueLoss = 0,
            speedRatio = 0,
            loadFactor = 0,
            slipRatio = 0,
            lossTorque = 0,
            lostPowerHp = 0,
            active = false
        }
    ),
    TRANSMISSION_INTERNAL_DRAG_EFFECT = defineEffect(
        "max",
        handledValueDelivery,
        valueModes.NUMBER,
        0,
        1,
        {
            targetTorqueLoss = 0,
            appliedTorqueLoss = 0,
            speedRatio = 0,
            speedFactor = 0,
            loadFactor = 0,
            effectIntensity = 0,
            lossTorque = 0,
            lostPowerHp = 0,
            extraHeat = 0,
            active = false
        }
    ),
    DRIVE_AXLE_DRAG_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, {
        targetTorqueLoss = 0,
        appliedTorqueLoss = 0,
        speedRatio = 0,
        lossTorque = 0,
        lostPowerHp = 0,
        extraHeat = 0,
        active = false
    }),
    -- Mean moving-under-load time between interruptions, in minutes.
    DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = defineEffect("min", handledValueDelivery, valueModes.NUMBER, 0.1, 120, {
        timer = 0,
        status = "IDLE",
        amplitude = 0,
        active = false
    }),
    FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1, {
        appliedTorqueLoss = 0,
        lossTorque = 0,
        lostPowerHp = 0,
        active = false
    }),
    TURBO_WHISTLE_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    UNLOADING_AUGER_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    UNLOADING_SPEED_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    VALVE_TRAIN_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 10),
    VIBRATION_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 10),
    WHEEL_HUB_BEARING_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 10),
    WHEEL_SEIZURE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 1),
    WHEEL_SEIZURE_GRIND_NOISE_EFFECT = defineEffect("max", handledValueDelivery, valueModes.NUMBER, 0, 10),
    YIELD_REDUCTION_MODIFIER = defineEffect("sum", handledValueDelivery, valueModes.ADDITIVE_SCALE,
        -math.max(ADS_Config.COMPONENTS.HARVEST.THRESHING.MAX_YIELD_LOSS,
            ADS_Config.COMPONENTS.HARVEST.ROOT_CROP.MAX_YIELD_LOSS, ADS_Config.COMPONENTS.HARVEST.VEGETABLE.MAX_YIELD_LOSS,
            ADS_Config.COMPONENTS.HARVEST.SUGARCANE.MAX_YIELD_LOSS, ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING.MAX_YIELD_LOSS, ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING.MAX_YIELD_LOSS), 0),
    HARVEST_WORK_SPEED_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    HARVEST_PROCESSING_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    FORAGE_DISCHARGE_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    HARVEST_CONVEYOR_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    HARVEST_TIPPER_SPEED_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    HARVEST_TIPPER_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    COTTON_MODULE_UNLOADING_SPEED_MODIFIER = defineEffect("min", handledValueDelivery, valueModes.ADDITIVE_SCALE, -1, 0),
    COTTON_MODULE_FORMING_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    COTTON_MODULE_UNLOADING_FAILURE = defineEffect("boolean_or", handledValueDelivery, valueModes.BOOLEAN, 0, 1),
    -- Generic effective-ratio tuning. The signed value raises or lowers wheel
    -- torque through the drivetrain ratio without touching engine torque, PTO
    -- transfer or the stored gear tables.
    TRANSMISSION_RATIO_MODIFIER = defineEffect("sum", handledValueDelivery, valueModes.NUMBER, -1, 1),
    -- Per-component wear rate: 1.0 keeps the factory rate, 0.5 halves it and
    -- 2.0 doubles it. Contributions carry a componentId in their source, so a
    -- single effect ID can drive several components independently.
    COMPONENT_WEAR_RATE_MODIFIER = defineEffect(
        "multiply",
        valueDelivery,
        valueModes.NUMBER,
        ADS_Config.COMPONENTS.COMPONENT_WEAR_RATE_FACTOR_MIN,
        ADS_Config.COMPONENTS.COMPONENT_WEAR_RATE_FACTOR_MAX
    ),
    -- Implement effects (domain = "implement"). Applied on non-motorized soil-working implements.
    IMPLEMENT_DRAFT_FORCE_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 3, nil, nil, "implement"),
    IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = defineEffect("min", valueDelivery, valueModes.ADDITIVE_SCALE, -0.8, 0, nil, nil, "implement"),
    HEADER_YIELD_LOSS = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 0.10, nil, nil, "implement"),
    HEADER_WORK_FAILURE = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    MOWER_STOP = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    MOWER_CUT_FAILURE = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    MOWER_MERGER_FAILURE = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    HEADER_STOP = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    IMPLEMENT_GEAR_OIL_LEAK_RATE = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, nil, nil, "implement"),
    IMPLEMENT_WORK_AREA_SKIP = defineEffect("max", valueDelivery, valueModes.NUMBER, 0, 1, {
        status = "IDLE",
        timer = 0,
        mode = 0,
        pos = 0.5,
        stripWidth = 0
    }, nil, "implement"),
    IMPLEMENT_SIDE_PULL = defineEffect("sum", valueDelivery, valueModes.NUMBER, -1, 1, {
        status = "IDLE",
        appliedForceKn = 0,
        direction = 0,
        active = false
    }, nil, "implement"),
    IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, -1, 0, {
        status = "IDLE",
        active = false,
        channel = "-",
        tractorPerf = 1,
        implPerf = 1,
        effectivePerf = 1
    }, nil, "implement"),
    IMPLEMENT_HYDRAULIC_LEAK_RATE = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 50, {
        status = "IDLE",
        active = false,
        rate = 0,
        circuit = "-"
    }, nil, "implement"),
    IMPLEMENT_SEED_USAGE_MODIFIER = defineEffect("sum", valueDelivery, valueModes.ADDITIVE_SCALE, 0, 2, {
        status = "IDLE",
        active = false,
        baseScale = 1,
        appliedScale = 1,
        multiplier = 1
    }, nil, "implement")
}

-- Stable append-only order. Entries must never be reordered or removed because
-- their short IDs are intended for scripts and quick console entry. A renamed
-- canonical entry keeps its position and exposes its former name through an alias.
local EFFECT_REGISTRY_NAMES = {
    "ALTERNATOR_CHARGE_DROPOUT_EFFECT", "ALTERNATOR_OUTPUT_MODIFIER", "BRAKE_FORCE_MODIFIER",
    "BREAKDOWN_PROBABILITIES_MODIFIER", "COOLANT_LEAK_RATE_MODIFIER", "CVT_MAX_RATIO_MODIFIER",
    "CVT_PRESSURE_DROP_CHANCE", "CVT_SLIP_EFFECT", false, -- retired ID 109
    "ELECTRICAL_CONTACT_RESISTANCE_EFFECT", "EMPTY_EFFECT", "ENGINE_FAILURE",
    "ENGINE_HARD_START_MODIFIER", "ENGINE_MAX_HEAT_MODIFIER", "ENGINE_HESITATION_CHANCE",
    "ENGINE_KNOCKING_NOISE_EFFECT", "ENGINE_LUBRICATION_LEVEL_MODIFIER", "ENGINE_LIMP_EFFECT",
    "ENGINE_STALLS_CHANCE", "ENGINE_TORQUE_MODIFIER", "FAN_CLUTCH_MODIFIER",
    "FAN_CLUTCH_NOISE_EFFECT", "FUEL_CONSUMPTION_MODIFIER", "GEAR_REJECTION_CHANCE",
    "GEAR_SHIFT_FAILURE_CHANCE", "HYDRAULIC_HOLD_DRIFT_EFFECT", "HYDRAULIC_SPEED_MODIFIER",
    "IDLE_HUNTING_EFFECT", "LIGHTS_FAILURE", "LIGHTS_FLICKER_CHANCE", "MAX_SPEED_MODIFIER",
    "MOTOR_OIL_CONSUMPTION_MODIFIER", "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
    "PTO_AUTO_DISENGAGE_CHANCE", "PTO_FAILURE", "PTO_TORQUE_TRANSFER_MODIFIER",
    "STEERING_SENSITIVITY_MODIFIER", "STEERING_STATIC_BIAS_EFFECT", "STARTER_CURRENT_DRAW_MODIFIER",
    "STARTER_ENGAGEMENT_FAILURE_EFFECT", "STARTER_FULL_FAILURE_EFFECT",
    "THERMOSTAT_INTERMITTENT_STICK_EFFECT", "THERMOSTAT_MAX_OPENING_LIMIT",
    "THERMOSTAT_MIN_OPENING_LIMIT", "THERMOSTAT_RESPONSE_MODIFIER", "THERMOSTAT_STUCK_EFFECT",
    "TRANSMISSION_MAX_HEAT_MODIFIER", "CLUTCH_SLIP_EFFECT", "TURBO_WHISTLE_NOISE_EFFECT",
    "UNLOADING_AUGER_FAILURE", "UNLOADING_SPEED_MODIFIER", "VALVE_TRAIN_NOISE_EFFECT",
    "VIBRATION_NOISE_EFFECT", "WHEEL_HUB_BEARING_NOISE_EFFECT", "WHEEL_SEIZURE_EFFECT",
    "WHEEL_SEIZURE_GRIND_NOISE_EFFECT", "YIELD_REDUCTION_MODIFIER",
    "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT", "GEAR_STAGE_UNAVAILABLE_EFFECT",
    "TRANSMISSION_INTERNAL_DRAG_EFFECT", "DRIVE_AXLE_DRAG_EFFECT",
    "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT", "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT",
    "HYDRAULIC_OIL_CONSUMPTION_MODIFIER", "ENGINE_DEPOSIT_RATE_MODIFIER",
    "OIL_CONTAMINATION_RATE_MODIFIER", "ENGINE_HEAT_MODIFIER",
    "ENGINE_SEIZURE_CHANCE", "TRANSMISSION_HEAT_MODIFIER",
    "HYDRAULIC_HEAT_MODIFIER", "PAINT_WEAR_RATE_MODIFIER",
    "TRANSMISSION_RATIO_MODIFIER", "COMPONENT_WEAR_RATE_MODIFIER",
    "LIGHTS_BROWNOUT_EFFECT", "ELECTRICAL_CONSUMER_LOAD_MODIFIER",
    "WORK_EQUIPMENT_SPEED_MODIFIER", "HITCH_SPEED_MODIFIER",
    "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT", "WORK_EQUIPMENT_BACKLASH_EFFECT",
    "WORK_EQUIPMENT_STICKING_EFFECT", false, -- retired ID 181
    "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE", "FORAGE_DISCHARGE_FAILURE",
    "HARVEST_CONVEYOR_FAILURE", "HARVEST_TIPPER_SPEED_MODIFIER", "HARVEST_TIPPER_FAILURE", "COTTON_MODULE_UNLOADING_SPEED_MODIFIER",
    "COTTON_MODULE_FORMING_FAILURE", "COTTON_MODULE_UNLOADING_FAILURE",
    false, "EXHAUST_SMOKE_EFFECT", -- retired ID 191; production exhaust remains 192
    "FUEL_PUMP_TICKING_NOISE_EFFECT", "COOLANT_PUMP_BEARING_NOISE_EFFECT",
    "ALTERNATOR_BEARING_NOISE_EFFECT", "GEARBOX_WHINE_NOISE_EFFECT", "FINAL_DRIVE_WHINE_NOISE_EFFECT",
    "TRANSMISSION_OIL_CONSUMPTION_MODIFIER", "HYDRAULIC_OIL_BURST_LOSS",
    "HYDRAULIC_PUMP_LEAKAGE_EFFECT", "HYDRAULIC_PUMP_DELIVERY_LOSS",
    "HYDRAULIC_VALVE_LEAKAGE_EFFECT", "HYDRAULIC_RELIEF_PRESSURE_LOSS", "HYDRAULIC_VALVE_BLOCK_FAILED",
    "HITCH_CYLINDER_LEAKAGE_EFFECT", "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT",
    "HYDRAULIC_HOSE_LEAKAGE_EFFECT", "HYDRAULIC_VALVE_OPENING_LOSS",
    "IMPLEMENT_DRAFT_FORCE_MODIFIER", "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
    "IMPLEMENT_WORK_AREA_SKIP", "IMPLEMENT_SIDE_PULL",
    "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", "IMPLEMENT_HYDRAULIC_LEAK_RATE",
    false, "IMPLEMENT_SEED_USAGE_MODIFIER", -- retired ID 315
    "GLOW_PLUG_HEAT_LOSS", "GLOW_PLUG_DURATION_MODIFIER",
    "HEADER_YIELD_LOSS", "HEADER_WORK_FAILURE", "HEADER_STOP", "IMPLEMENT_GEAR_OIL_LEAK_RATE",
    "MOWER_STOP", "MOWER_CUT_FAILURE", "MOWER_MERGER_FAILURE"
}

local EFFECT_NAME_BY_REGISTRY_ID = {}
-- Short IDs 101-200 hold the first 100 entries; runtime states own 201+, so
-- later entries continue at 301.
for index, effectName in ipairs(EFFECT_REGISTRY_NAMES) do
    local definition = M.EffectRegistry[effectName]
    if definition ~= nil then
        definition.registryId = index <= 100 and 100 + index or 200 + index
        EFFECT_NAME_BY_REGISTRY_ID[definition.registryId] = effectName
    end
end

local EFFECT_NAME_ALIASES = {
    POWERSHIFT_ENGAGEMENT_LAG_AND_HARSH_EFFECT = "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
    TRANASMISSION_HEAT_MODIFIER = "TRANSMISSION_MAX_HEAT_MODIFIER",
    TRANSMISSION_SLIP_EFFECT = "CLUTCH_SLIP_EFFECT",
    FINAL_DRIVE_DRAG_EFFECT = "DRIVE_AXLE_DRAG_EFFECT",
    FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT",
    -- Both ratio presets were merged into the parameterized
    -- TRANSMISSION_RATIO_MODIFIER; the former names stay resolvable.
    FIELD_TRANSMISSION_RATIO_MODIFIER = "TRANSMISSION_RATIO_MODIFIER",
    TRANSPORT_TRANSMISSION_RATIO_MODIFIER = "TRANSMISSION_RATIO_MODIFIER"
}

local function normalizeEffectName(effectName)
    effectName = string.upper(tostring(effectName or ""))
    return EFFECT_NAME_ALIASES[effectName] or effectName
end

-- Preserve read-only direct registry lookups used by older extensions without
-- exposing aliases to pairs(), lifecycle iteration, or registry-ID validation.
setmetatable(M.EffectRegistry, {
    __index = function(registry, effectName)
        local canonicalEffectName = EFFECT_NAME_ALIASES[string.upper(tostring(effectName or ""))]
        return canonicalEffectName ~= nil and rawget(registry, canonicalEffectName) or nil
    end
})

function M.getEffectNameByRegistryId(registryId)
    return EFFECT_NAME_BY_REGISTRY_ID[tonumber(registryId)]
end

function M.getEffectDefinition(effectNameOrId)
    local effectName = tonumber(effectNameOrId) ~= nil
        and M.getEffectNameByRegistryId(effectNameOrId)
        or normalizeEffectName(effectNameOrId)
    return effectName, M.EffectRegistry[effectName]
end

local function getHottestPowertrainTemperature(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return 20 end
    local rawEngineTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, 20, -80, 160)
    local rawTransmissionTemp = nil
    if AdvancedDamageSystem.hasCVTTransmission(vehicle)
            and not AdvancedDamageSystem.hasCVTAddon(vehicle) then
        rawTransmissionTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawTransmissionTemperature or spec.transmissionTemperature, 20, -80, 180)
    end
    return math.max(rawEngineTemp, rawTransmissionTemp or -80)
end

M.getHottestPowertrainTemperature = getHottestPowertrainTemperature

-- Oil quantity warnings read the reservoir level directly. Other fluids
-- retain the existing progress thresholds relative to their low-level setting.
local function createOilLevelIndicators(indicatorId, consumableKey, thresholdKey, criticalLevelKey)
    local function isLevelLow(vehicle, levelKey, minimumProgress)
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        local oil = spec ~= nil and spec.consumables ~= nil and spec.consumables[consumableKey] or nil
        if oil == nil then return false end
        local level = math.clamp(tonumber(oil.level) or 1.0, 0.0, 1.0)
        local threshold = math.clamp(tonumber(ADS_Config.CONSUMABLES[levelKey]) or 0.8, 0.0001, 1.0)
        if minimumProgress == nil then return level <= threshold end
        return (threshold - level) / threshold >= minimumProgress
    end

    return {
        { id = indicatorId, color = color.WARNING, switchOn = true, switchOff = false,
            isApplicable = function(vehicle)
                if criticalLevelKey ~= nil then return isLevelLow(vehicle, thresholdKey) end
                return isLevelLow(vehicle, thresholdKey, 0.075)
            end },
        { id = indicatorId, color = color.CRITICAL, switchOn = true, switchOff = false,
            isApplicable = function(vehicle)
                if criticalLevelKey ~= nil then return isLevelLow(vehicle, criticalLevelKey) end
                return isLevelLow(vehicle, thresholdKey, 0.50)
            end }
    }
end

motorOilEffects.levelIndicators = createOilLevelIndicators(
    db.OIL, "motorOil", "MOTOR_OIL_LEVEL_WARNING", "MOTOR_OIL_LEVEL_CRITICAL"
)

function motorOilEffects.hasMotorOil(vehicle)
    return ADS_Consumables == nil
        or ADS_Consumables.isConsumableApplicable == nil
        or ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
end

function motorOilEffects.getLevelIndicator(vehicle)
    local warning, critical = motorOilEffects.levelIndicators[1], motorOilEffects.levelIndicators[2]
    if warning.isApplicable(vehicle) and motorOilEffects.hasMotorOil(vehicle) then
        return critical.isApplicable(vehicle) and critical or warning
    end
end

function M.getMotorOilLevelIndicatorColor(vehicle)
    local indicator = motorOilEffects.getLevelIndicator(vehicle)
    return indicator and indicator.color
end

function motorOilEffects.getSeizureLoad(spec)
    return math.clamp(tonumber(spec.dynamicMotorLoad) or 0, 0, ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.MAX_LOAD)
end

function motorOilEffects.getLoadShare(load)
    local base = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.SEIZURE_BASE_LOAD_SHARE
    return base + (1 - base) * load
end

-- ==========================================================
--                OPERATION AFTER A WARNING
-- ==========================================================

do
    -- A new warning type supplies a sampled warning, critical duty and its
    -- own factor attribution. No timers run on clients or while parked.
    local function updateExposure(spec, id, dt, warning, criticalDuty, canRespond, normal)
        local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[id]
        local exposure = spec.operationWarnings and spec.operationWarnings[id]
        if not rule.ENABLED then
            if exposure then spec.operationWarnings[id] = nil end
            return
        end
        if not warning or not canRespond then
            if not exposure then return end
            exposure.active, exposure.wasCritical = false, false
            if normal then
                exposure.recovery = exposure.recovery + dt
                if exposure.recovery >= rule.RECOVERY_MS then spec.operationWarnings[id] = nil end
            else
                exposure.recovery = 0
            end
            return
        end
        if not exposure then
            exposure = {elapsed = 0, critical = 0}
            spec.operationWarnings = spec.operationWarnings or {}
            spec.operationWarnings[id] = exposure
        end
        -- The first sample announces a warning. Never bill the time before it.
        if exposure.active then
            exposure.elapsed = math.min(rule.FULL_MS, exposure.elapsed + dt)
            if exposure.wasCritical and criticalDuty > 0 then
                exposure.critical = math.min(rule.CRITICAL_MS, exposure.critical + dt * criticalDuty)
            end
        end
        exposure.recovery, exposure.active, exposure.wasCritical = 0, true, criticalDuty > 0
    end

    function M.getOperationResponsibility(vehicle, id)
        local spec = vehicle.spec_AdvancedDamageSystem
        local exposure = spec and spec.operationWarnings and spec.operationWarnings[id]
        if not exposure or not exposure.active then return 0 end
        local rule = ADS_Config.MAINTENANCE.CONDITION_MONITOR.OPERATION_WARNINGS[id]
        return math.clamp((exposure.elapsed - rule.GRACE_MS) / math.max(1, rule.FULL_MS - rule.GRACE_MS), 0, 1)
    end

    function motorOilEffects.updateWarning(vehicle, spec, dt, excluded)
        local low, critical = M.getOilPressureWarning(spec)
        if not low and not spec.aiWorkerOilPressureStopping
            and not (spec.operationWarnings and spec.operationWarnings.lowEngineOilPressure) then return end
        local stopped = not excluded and ADS_AIWorker and ADS_AIWorker.syncOilPressureStop
            and ADS_AIWorker.syncOilPressureStop(vehicle)
        local running = not excluded and not stopped and spec.engineOilPressureRatio ~= nil
            and vehicle:getIsMotorStarted()
        local canRespond = running and low and (vehicle.getIsControlled == nil or vehicle:getIsControlled())
            and not (vehicle.isUnderService and vehicle:isUnderService())
            and not (ADS_AIWorker and ADS_AIWorker.isOilPressureAutomationActive
                and ADS_AIWorker.isOilPressureAutomationActive(vehicle))
        local duty = critical and motorOilEffects.getLoadShare(math.min(1, motorOilEffects.getSeizureLoad(spec))) or 0
        updateExposure(spec, "lowEngineOilPressure", math.max(dt or 0, 0), low, duty, canRespond,
            running and not low and spec.engineOilPressureRatio >= 1)
    end
end

local function getEngineLubricationDeficitProgress(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0.0
    end

    local threshold = math.clamp(
        tonumber(ADS_Config.RUNTIME_STATES.LOW_ENGINE_LUBRICATION.LUBRICATION_THRESHOLD) or 0.5,
        0.0001,
        1.0
    )
    local lubricationLevel = math.clamp(tonumber(spec.engineLubricationLevel) or 1.0, 0.0, 1.0)
    if lubricationLevel < threshold then
        return math.clamp((threshold - lubricationLevel) / threshold, 0.0, 1.0)
    end

    return 0.0
end

-- Module fields, not locals: this file's main chunk is at Lua's limit of 200
-- local variables.
-- Without a separate hydraulic oil the UTTO also lubricates the hydraulics.
function M.isSharedHydraulicOil(vehicle)
    return ADS_Consumables == nil or ADS_Consumables.hasSeparateHydraulicOil == nil
        or not ADS_Consumables.hasSeparateHydraulicOil(vehicle)
end

-- The hydraulic simulation already turns low and aged oil into lost flow
-- (air in the pump, internal leakage); the flat slowdown is only for the
-- legacy model without it.
function M.isLegacyHydraulicSpeedModel()
    local simulation = ADS_Config.HYDRAULICS.SIMULATION
    return simulation == nil or simulation.ENABLED ~= true
end

function M.isSharedHydraulicOilLegacySpeed(vehicle)
    return M.isSharedHydraulicOil(vehicle) and M.isLegacyHydraulicSpeedModel()
end

function M.getSeparateHydraulicLubricationDeficitProgress(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0.0
    end
    local threshold = math.clamp(
        tonumber(ADS_Config.RUNTIME_STATES.LOW_SEPARATE_HYDRAULIC_LUBRICATION.LUBRICATION_THRESHOLD) or 0.5,
        0.0001,
        1.0
    )
    local lubricationLevel = math.clamp(tonumber(spec.hydraulicLubricationLevel) or 1.0, 0.0, 1.0)
    if lubricationLevel < threshold then
        return math.clamp((threshold - lubricationLevel) / threshold, 0.0, 1.0)
    end
    return 0.0
end

local function getHydraulicLubricationDeficitProgress(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return 0.0
    end

    local threshold = math.clamp(
        tonumber(ADS_Config.RUNTIME_STATES.LOW_HYDRAULIC_LUBRICATION.LUBRICATION_THRESHOLD) or 0.5,
        0.0001,
        1.0
    )
    local lubricationLevel = math.clamp(
        tonumber(spec.transmissionHydraulicLubricationLevel) or 1.0,
        0.0,
        1.0
    )
    if lubricationLevel < threshold then
        return math.clamp((threshold - lubricationLevel) / threshold, 0.0, 1.0)
    end

    return 0.0
end

-- Combustion engine components from the ADS_Components engine system
-- (engineCore, engineAirAndLubrication, fuelInjection) that follow a firmware
-- change. Cooling, electrical, transmission, hydraulic and body components are
-- intentionally not affected. validateRegistries checks these IDs against the
-- real component registry, so a rename cannot silently drop a target.
local ENGINE_FIRMWARE_WEAR_COMPONENTS = {
    "cylinderPistonCranktrain",
    "cylinderHeadValveTrain",
    "turbocharger",
    "engineOilPump",
    "highPressureFuelPump",
    "injectorSet"
}

-- Workshop states name why they do not fit a vehicle: isApplicable returns
-- false and a reason code (ads_ws_error_<code>) the workshop card shows.
local function getMotorWorkUnavailableReason(vehicle)
    if vehicle == nil or vehicle.getMotor == nil or vehicle:getMotor() == nil then
        return "additionalWorkNoEngine"
    end
    return nil
end

local function getEngineWorkUnavailableReason(vehicle)
    local reason = getMotorWorkUnavailableReason(vehicle)
    if reason == nil and AdvancedDamageSystem.getVehicleCapability(vehicle, "isElectricVehicle") then
        reason = "additionalWorkElectricDrive"
    end
    return reason
end

local function isMotorWorkApplicable(vehicle)
    local reason = getMotorWorkUnavailableReason(vehicle)
    return reason == nil, reason
end

local function isEngineWorkApplicable(vehicle)
    local reason = getEngineWorkUnavailableReason(vehicle)
    return reason == nil, reason
end

local function createEngineFirmwareEffects(firmware)
    local effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = firmware.TORQUE_MODIFIER,
                    max = firmware.TORQUE_MODIFIER
                },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = firmware.FUEL_CONSUMPTION_MODIFIER,
                    max = firmware.FUEL_CONSUMPTION_MODIFIER
                },
            },
        },
    }
    if firmware.MAX_HEAT_MODIFIER ~= nil then
        table.insert(effects, {
            id = "ENGINE_MAX_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = firmware.MAX_HEAT_MODIFIER,
                    max = firmware.MAX_HEAT_MODIFIER
                },
            },
        })
    end
    -- One contribution per engine component keeps every part on its own
    -- independent multiplier through the existing component wear resolver.
    for _, componentId in ipairs(ENGINE_FIRMWARE_WEAR_COMPONENTS) do
        table.insert(effects, {
            id = "COMPONENT_WEAR_RATE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            targetComponent = componentId,
            parameters = {
                value = {
                    min = firmware.WEAR_RATE_MODIFIER,
                    max = firmware.WEAR_RATE_MODIFIER
                },
            },
        })
    end
    return effects
end

-- ==========================================================
--               CONSUMER UNDERVOLTAGE STATES
-- ==========================================================

-- Limits of one consumer from ELECTRICAL.CONSUMERS. Read on every call, so
-- ads_setConfigVar changes of the voltages apply at once.
local function getConsumerUndervoltageConfig(consumerId)
    local electrical = ADS_Config.ELECTRICAL or {}
    local consumers = electrical.CONSUMERS or {}
    return consumers[consumerId]
end

local function getConsumerVoltageV(vehicle, consumerId)
    if ADS_Electrical == nil or ADS_Electrical.getConsumerVoltage == nil then
        return nil
    end
    return ADS_Electrical.getConsumerVoltage(vehicle, consumerId)
end

-- 0 at degradeV and above, 1 at failV and below.
local function getConsumerUndervoltageProgress(vehicle, consumerId)
    local consumerConfig = getConsumerUndervoltageConfig(consumerId)
    local voltageV = getConsumerVoltageV(vehicle, consumerId)
    if consumerConfig == nil or voltageV == nil then
        return 0.0
    end
    local degradeV = tonumber(consumerConfig.degradeV) or 0
    local failV = tonumber(consumerConfig.failV) or 0
    if voltageV >= degradeV then
        return 0.0
    end
    return math.clamp((degradeV - voltageV) / math.max(degradeV - failV, 0.01), 0.0, 1.0)
end

-- Builds the runtime state of one electrical consumer that receives too little
-- voltage. The state follows the voltage at the consumer terminals
-- (ADS_Electrical.getConsumerVoltage) and only clears once the voltage is back
-- at recoverV, which gives every consumer its own hysteresis.
-- definition.isRelevant(vehicle) optionally limits when the consumer works at
-- all (e.g. the engine ECU only while the engine runs); outside of it the
-- state reports no progress and may clear.
-- definition.holdWhile(vehicle) keeps an active state from clearing, e.g. the
-- starter state during a crank, whose effects drive the crank itself.
-- Every state except those with startGate = false stays quiet during the
-- crank and ELECTRICAL.START_GATE_MS after the engine started
-- (ADS_Electrical.isInStartGate).
local function isEngineRunning(vehicle)
    return vehicle.getIsMotorStarted ~= nil and vehicle:getIsMotorStarted() == true
end

local function canAssessStarter(vehicle)
    return not isEngineRunning(vehicle) and not ADS_Electrical.areBatteryTerminalsDisconnected(vehicle)
end

local function isCvtTransmission(vehicle)
    return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
end

local function hasTransmissionControlUnit(vehicle)
    return isHydraulicSteppedTransmission(vehicle) or isCvtTransmission(vehicle)
end

local function defineConsumerUndervoltageState(consumerId, definition)
    local consumerConfig = getConsumerUndervoltageConfig(consumerId) or {}
    local isRelevant = definition.isRelevant or function() return true end
    local holdWhile = definition.holdWhile or function() return false end
    local usesStartGate = definition.startGate ~= false
    local function isGated(vehicle)
        return usesStartGate
            and ADS_Electrical ~= nil
            and ADS_Electrical.isInStartGate ~= nil
            and ADS_Electrical.isInStartGate(vehicle)
    end
    return {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        electricalConsumerId = consumerId,
        effects = definition.effects or {},
        indicators = definition.indicators or {},
        inspection = {},
        state = {
            isApplicable = definition.isApplicable,
            beforeCrank = definition.beforeCrank,
            activationDelay = tonumber(consumerConfig.activationDelayMs) or 1500,
            smoothingRate = {
                attack = tonumber(consumerConfig.attackRate) or 2.0,
                release = tonumber(consumerConfig.releaseRate) or 0.5
            },
            calculateProgress = function(vehicle)
                if not isRelevant(vehicle) or isGated(vehicle) then
                    return 0.0
                end
                return getConsumerUndervoltageProgress(vehicle, consumerId)
            end,
            checkDeactivate = function(vehicle)
                if holdWhile(vehicle) then
                    return false
                end
                if not isRelevant(vehicle) or isGated(vehicle) then
                    return true
                end
                local currentConfig = getConsumerUndervoltageConfig(consumerId)
                local voltageV = getConsumerVoltageV(vehicle, consumerId)
                return currentConfig == nil
                    or voltageV == nil
                    or voltageV >= (tonumber(currentConfig.recoverV) or 0)
            end
        }
    }
end

local workEquipmentCylinderFailure = ADS_Config.COMPONENTS.WORK_EQUIPMENT.HYDRAULIC_CYLINDERS.FAILURE_EFFECTS
local workEquipmentPinsFailure = ADS_Config.COMPONENTS.WORK_EQUIPMENT.PINS_BUSHINGS.FAILURE_EFFECTS
local trackTensionerFailure = ADS_Config.COMPONENTS.TRACK_TENSIONER.FAILURE_EFFECTS

local function isHarvestProcessing(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec and spec.syncedThreshingWarning ~= nil then
        return spec.syncedThreshingWarning > 0
    end
    return spec ~= nil and spec.harvestState ~= nil and spec.harvestState.isProcessing == true
end

local function harvestStoppageWarning()
    return {id = db.WARNING, color = color.WARNING,
        startProgress = ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING.STOPPAGE_WARNING_PROGRESS,
        switchOn = true, switchOff = false,
        isApplicable = function(vehicle)
            local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
            local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
            local profile = caps ~= nil and caps.harvestProfile or nil
            return profile ~= nil and profile.hasStoppageMonitor == true
        end}
end

local function harvestFailure(config, effectId, terminalId, message, applicability, options)
    local harvest = ADS_Config.COMPONENTS.HARVEST
    options = options or {}
    local definition = {
        applicability = applicability,
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = effectId, startProgress = 0, curve = "quadratic",
                applicability = options.effectApplicability,
                parameters = {value = {min = (options.failureEffect or config.FAILURE_EFFECT).MIN_VALUE,
                    max = (options.failureEffect or config.FAILURE_EFFECT).MAX_VALUE}}
            },
            {
                id = terminalId, startProgress = harvest.TERMINAL_PROGRESS,
                applicability = options.terminalApplicability,
                activationProgress = harvest.TERMINAL_PROGRESS, metadataProgress = harvest.TERMINAL_PROGRESS,
                curve = "quadratic", parameters = {value = {min = 1, max = 1}},
                metadata = {message = message, disableAi = options.disableAi ~= false}
            }
        },
        -- Only explicitly modeled fault symptoms are exposed during inspection.
        -- Component resource and the resolved yield penalty never create clues.
        indicators = {},
        inspection = {}
    }
    if config.WARNING_PROGRESS ~= nil then
        definition.indicators = {
            {id = db.WARNING, color = color.WARNING, startProgress = config.WARNING_PROGRESS,
                switchOn = true, switchOff = false, isApplicable = isHarvestProcessing},
            {id = db.WARNING, color = color.CRITICAL, startProgress = config.CRITICAL_PROGRESS,
                switchOn = true, switchOff = false, isApplicable = isHarvestProcessing}
        }
    end
    for _, indicator in ipairs(options.extraIndicators or {}) do
        definition.indicators[#definition.indicators + 1] = indicator
    end
    if options.inspectionFinding ~= nil then
        definition.inspection = {{
            startProgress = config.INSPECTION_PROGRESS,
            additional = options.inspectionFinding,
            isApplicable = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
                local profile = caps ~= nil and caps.harvestProfile or nil
                return profile ~= nil and profile.inspectionAccess ~= nil
                    and profile.inspectionAccess[options.inspectionComponentId] == true
            end
        }}
    end
    if options.extraTerminalId ~= nil then
        definition.effects[#definition.effects + 1] = {
            id = options.extraTerminalId, startProgress = harvest.TERMINAL_PROGRESS,
            activationProgress = harvest.TERMINAL_PROGRESS,
            curve = "quadratic", parameters = {value = {min = 1, max = 1}}
        }
    end
    for _, effect in ipairs(options.extraEffects or {}) do
        definition.effects[#definition.effects + 1] = effect
    end
    return definition
end

local function harvestYieldFailureEffect(config)
    return {id = "YIELD_REDUCTION_MODIFIER", startProgress = 0, curve = "quadratic",
        applicability = "finiteHarvestHopper",
        parameters = {value = {min = config.YIELD_FAILURE_EFFECT.MIN_VALUE, max = config.YIELD_FAILURE_EFFECT.MAX_VALUE}}}
end

-- The runtime marker and the server's first crank tick share the cutoff.
-- Reuse the profile's resolved fuel type. Catalog refresh clears featureValues.
function M.getColdStartDeficit(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE
    local temp = spec.rawEngineTemperature or spec.engineTemperature
    -- -99 is the unmeasured temperature of a newly initialized vehicle.
    if temp == nil or temp <= -90 or temp >= cfg.DIESEL_THRESHOLD_C then return 0 end
    local features = spec.vehicleProfile and spec.vehicleProfile.featureValues
    local fuel = features and features["engine.fuelType"]
    if fuel == nil then fuel = ADS_VehicleProfile.getEngineFuelType(vehicle) end
    if fuel == "electric" then return 0 end
    if fuel == "diesel" then return cfg.DIESEL_THRESHOLD_C - temp, true end
    return math.max(cfg.OTHER_THRESHOLD_C - temp, 0), false
end

-- All starting-aid curves share the diesel temperature grid and cold limit.
function M.getColdStartCurveValue(deficit, points)
    local step = math.clamp(deficit / ADS_Config.RUNTIME_STATES.COLD_ENGINE.STEP_C, 0, #points - 1)
    local index = math.min(math.floor(step) + 1, #points - 1)
    return points[index] + (points[index + 1] - points[index]) * (step - (index - 1))
end

-- The high-pressure pump is shared by mechanical and common-rail diesels.
-- Use the configured control type, independent of ECU faults or voltage.
function M.getUnheatedDieselCrankSeconds(vehicle, deficit)
    local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE
    local seconds = M.getColdStartCurveValue(deficit, cfg.SECONDS)
    if ADS_Electrical.hasElectronicEngineControl(vehicle) then return seconds end
    return seconds * cfg.MECHANICAL_DIESEL_MULTIPLIER
end

M.ConditionRegistry = {


-- ----------------------------------------------------------
--                      RUNTIME STATES
-- ----------------------------------------------------------

    COLD_ENGINE = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        -- Enable manual cranking. Cold work is separate from other faults.
        effects = {
            {
                id = "ENGINE_HARD_START_MODIFIER",
                startProgress = 0,
                curve = "linear",
                parameters = {value = {min = 0, max = 0}}
            }
        },
        state = {
            beforeCrank = true,
            calculateProgress = function(vehicle)
                local deficit, diesel = M.getColdStartDeficit(vehicle)
                if deficit <= 0 then return 0 end
                if diesel and vehicle.spec_AdvancedDamageSystem.glowPlugCycle ~= nil
                    and ADS_GlowPlugs.getStoredEfficiency(vehicle, deficit, true) >= 1 then return 0 end
                local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE
                local span = diesel and cfg.STEP_C * (#ADS_Config.COMPONENTS.GLOW_PLUGS.COLD_RPM_REMAINDER - 1) or cfg.OTHER_PROGRESS_SPAN_C
                return math.clamp(deficit / span, ADS_Config.RUNTIME_STATES.ACTIVATION_THRESHOLD, 1)
            end
        }
    },

    ENGINE_WARMUP = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {{
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.RUNTIME_STATES.ENGINE_WARMUP.EXHAUST),
            metadata = {
                profile = ADS_Config.RUNTIME_STATES.ENGINE_WARMUP.EXHAUST.PROFILE
            }
        }},
        indicators = {},
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return vehicle.spec_motorized ~= nil
                    and AdvancedDamageSystem.getVehicleCapability(vehicle, "isElectricVehicle") ~= true
            end,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                if spec == nil then return 0 end
                local temperature = AdvancedDamageSystem.sanitizeNumber(
                    spec.rawEngineTemperature or spec.engineTemperature, -99, -99, 160)
                if temperature <= -90 then return 0 end
                local cfg = ADS_Config.RUNTIME_STATES.ENGINE_WARMUP
                -- Server-side progress also carries the air temperature to clients.
                local air = cfg.DEFAULT_AIR_TEMPERATURE
                if ADS_Thermal ~= nil and ADS_Thermal.getEnvironmentTemperature ~= nil then
                    air = ADS_Thermal.getEnvironmentTemperature(vehicle)
                end
                local frost = math.clamp((cfg.AIR_WARM_TEMPERATURE - air)
                    / math.max(cfg.AIR_WARM_TEMPERATURE - cfg.AIR_COLD_TEMPERATURE, 0.001), 0, 1)
                local endTemperature = cfg.END_TEMPERATURE + (cfg.FROST_END_TEMPERATURE - cfg.END_TEMPERATURE) * frost
                local coldness = math.clamp((endTemperature - temperature)
                    / math.max(endTemperature - cfg.FULL_EFFECT_TEMPERATURE, 0.001), 0, 1)
                return coldness * (cfg.WARM_AIR_SHARE + (1 - cfg.WARM_AIR_SHARE) * frost)
            end
        }
    },

    DEAD_BATTERY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_FAILURE",
            startProgress = 0.00,
            activationProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_dead_battery_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        {
            id = "LIGHTS_FAILURE",
            startProgress = 0.00,
            activationProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
        inspection = {},
        state = {
            chargeThreshold = ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD,
            calculateProgress = function(vehicle, dt, draftSoc)
                local spec = vehicle.spec_AdvancedDamageSystem
                if spec == nil then return 0.0 end
                local batteryInstalled = true
                if ADS_Consumables ~= nil and ADS_Consumables.isConsumableInstalled ~= nil then
                    batteryInstalled = ADS_Consumables.isConsumableInstalled(vehicle, "battery")
                elseif spec.consumables ~= nil and spec.consumables.battery ~= nil then
                    batteryInstalled = spec.consumables.battery.installed ~= false
                end
                local soc = draftSoc or spec.batterySoc or 1.0
                if (not batteryInstalled or soc < M.ConditionRegistry.DEAD_BATTERY.state.chargeThreshold)
                    and not ADS_Electrical.hasExternalStartPower(vehicle) then
                    local altScale = 1.0
                    if ADS_Electrical ~= nil and ADS_Electrical.getAlternatorOutputScale ~= nil then
                        altScale = ADS_Electrical.getAlternatorOutputScale(vehicle, draftSoc ~= nil)
                    else
                        local effect = M.resolveEffect(vehicle, "ALTERNATOR_OUTPUT_MODIFIER", draftSoc ~= nil)
                        altScale = math.clamp(1.0 + (tonumber(effect ~= nil and effect.value) or 0.0), 0.0, 1.0)
                    end
                    local isMotorStarted = vehicle.getIsMotorStarted ~= nil
                        and vehicle:getIsMotorStarted() == true
                    if not isMotorStarted or altScale < 0.01 then
                        return 1.0
                    end
                end
                return 0.0
            end,
            onActivate = function(vehicle)
                -- The periodic isCranking snapshot can lag a new request.
                if vehicle.spec_AdvancedDamageSystem ~= nil and not vehicle.spec_AdvancedDamageSystem.physicalStarterReleased then
                    M.cancelStarterCranking(vehicle, "ENGINE_HARD_START_MODIFIER", true)
                    M.cancelStarterCranking(vehicle, "ENGINE_FAILURE")
                end
            end
        }
    },

    -- VOLTAGE_SAG was replaced by the per-consumer undervoltage states below.
    -- Its name stays in RUNTIME_STATE_REGISTRY_NAMES to keep the short IDs.

    -- The lights flicker more and more often as their voltage falls; at failV
    -- they are shed (switched off) until the voltage recovers.
    LIGHTS_UNDERVOLTAGE = defineConsumerUndervoltageState("LIGHTS", {
        isApplicable = function(vehicle)
            return vehicle.spec_lights ~= nil
        end,
        effects = {
        {
            id = "LIGHTS_FLICKER_CHANCE",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                -- Mean time between flickers, minutes.
                value = { min = 2.0, max = 0.05 },
                duration = { min = 150, max = 500 },
            },
        },
        {
            id = "LIGHTS_BROWNOUT_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                value = { min = 0.0, max = 1.0 },
            },
        },
        },
    }),

    -- Cab fan and winter heater draw less as their voltage falls and are off
    -- at failV. Less load lifts the bus, so the state settles where the
    -- alternator can carry the rest.
    CAB_CLIMATE_UNDERVOLTAGE = defineConsumerUndervoltageState("CAB", {
        effects = {
        {
            id = "ELECTRICAL_CONSUMER_LOAD_MODIFIER",
            startProgress = 0.00,
            curve = "linear",
            targetConsumer = "CAB",
            parameters = {
                value = { min = 1.0, max = 0.0 },
            },
        },
        },
    }),

    -- Electronic engine control: the ECU misfires the injection, the
    -- idle hunts, it drops into limp mode and finally browns out (stall).
    ECU_UNDERVOLTAGE = defineConsumerUndervoltageState("ECU", {
        isApplicable = function(vehicle)
            return ADS_Electrical.hasElectronicEngineControl(vehicle)
        end,
        isRelevant = isEngineRunning,
        effects = {
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                -- Mean engine-running time between hesitations, minutes.
                value = { min = 3.0, max = 0.15 },
                duration = { min = 250, max = 600 },
                amplitude = { min = 0.30, max = 0.90 },
                motorLoad = { min = 0.90, max = 0.50 },
            },
        },
        {
            id = "IDLE_HUNTING_EFFECT",
            startProgress = 0.30,
            curve = "linear",
            parameters = {
                value = { min = 0.04, max = 0.12 },
                period = { min = 1900, max = 1400 },
            },
        },
        {
            id = "ENGINE_LIMP_EFFECT",
            startProgress = 0.50,
            curve = "linear",
            parameters = {
                value = { min = -0.10, max = -0.50 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.75,
            curve = "linear",
            parameters = {
                -- Mean time to the stall, minutes: 3 min down to 6 s.
                value = { min = 3.0, max = 0.1 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
    }),

    -- Mechanical injection: only the fuel shut-off solenoid
    -- needs power. It holds down to a low voltage, then starves the engine.
    FUEL_SOLENOID_UNDERVOLTAGE = defineConsumerUndervoltageState("FUEL_SOLENOID", {
        isApplicable = function(vehicle)
            return not ADS_Electrical.hasElectronicEngineControl(vehicle)
        end,
        isRelevant = isEngineRunning,
        effects = {
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                value = { min = 2.0, max = 0.2 },
                duration = { min = 300, max = 700 },
                amplitude = { min = 0.40, max = 1.00 },
                motorLoad = { min = 0.90, max = 0.50 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.50,
            curve = "linear",
            parameters = {
                value = { min = 2.0, max = 0.05 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
    }),

    -- Transmission control unit of powershift / automatic / CVT gearboxes:
    -- late and harsh engagements, missed shifts, CVT pressure drops.
    TCU_UNDERVOLTAGE = defineConsumerUndervoltageState("TCU", {
        isApplicable = hasTransmissionControlUnit,
        isRelevant = isEngineRunning,
        effects = {
        {
            id = "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            isApplicable = isHydraulicSteppedTransmission,
            parameters = {
                -- value: chance per shift; duration: engagement delay, ms.
                value = { min = 0.20, max = 0.90 },
                duration = { min = 300, max = 1500 },
            },
        },
        {
            id = "GEAR_SHIFT_FAILURE_CHANCE",
            startProgress = 0.50,
            curve = "linear",
            isApplicable = isHydraulicSteppedTransmission,
            parameters = {
                value = { min = 0.10, max = 0.80 },
                duration = { min = 1500, max = 2200 },
            },
        },
        {
            id = "CVT_PRESSURE_DROP_CHANCE",
            startProgress = 0.00,
            curve = "linear",
            isApplicable = isCvtTransmission,
            parameters = {
                value = { min = 3.0, max = 0.15 },
                duration = { min = 800, max = 3000 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
    }),

    -- Solenoid valves of the PTO clutch and the electro-hydraulics: the PTO
    -- drops out, the hydraulics slow down, at failV the PTO will not hold.
    VALVES_UNDERVOLTAGE = defineConsumerUndervoltageState("VALVES", {
        isRelevant = isEngineRunning,
        effects = {
        {
            id = "PTO_AUTO_DISENGAGE_CHANCE",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                value = { min = 10.0, max = 0.2 },
            },
        },
        {
            -- Weak solenoids open the spools only partly (the simulation).
            id = "HYDRAULIC_VALVE_OPENING_LOSS",
            startProgress = 0.30,
            curve = "linear",
            parameters = {
                value = { min = 0.10, max = 0.70 },
            },
        },
        {
            id = "PTO_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "linear",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
    }),

    -- Use the available source (including jump assistance), never the bus
    -- voltage depressed by the starter. Low charge alone cannot fail engagement.
    LOW_STARTING_VOLTAGE = {
        kind = M.CONDITION_KINDS.STATE,
        effects = {
            {
                id = "ENGINE_HARD_START_MODIFIER",
                startProgress = 0,
                curve = "quadratic",
                parameters = {
                    value = {
                        min = ADS_Config.COMPONENTS.HARD_START.BATTERY_SECONDS_MIN,
                        max = ADS_Config.COMPONENTS.HARD_START.BATTERY_SECONDS_MAX
                    }
                }
            }
        },
        state = {
            beforeCrank = true,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local voltage = spec.crankSourceOcvV
                local threshold = ADS_Config.COMPONENTS.HARD_START.PRE_START_VOLTAGE_V
                if voltage == nil or voltage >= threshold then return 0 end
                local span = math.max(threshold - ADS_Config.ELECTRICAL.OCV_EMPTY_V, 0.001)
                return math.clamp((threshold - voltage) / span, ADS_Config.RUNTIME_STATES.ACTIVATION_THRESHOLD, 1)
            end
        }
    },

    -- Starter, judged on the voltage it would get while cranking (see
    -- ELECTRICAL.CONSUMERS.STARTER.prospective): slow cranking, and with too
    -- little voltage the solenoid chatters instead of engaging. This estimate
    -- must not announce low system voltage before any current is drawn, so
    -- the battery lamp only joins once the solenoid may fail to engage.
    STARTER_UNDERVOLTAGE = defineConsumerUndervoltageState("STARTER", {
        beforeCrank = true,
        isRelevant = canAssessStarter,
        -- Allow a fresh assessment immediately after a stop.
        startGate = false,
        -- Removing ENGINE_HARD_START_MODIFIER mid-crank aborts the start.
        holdWhile = function(vehicle)
            local spec = vehicle.spec_AdvancedDamageSystem
            return spec ~= nil and spec.isCranking == true
        end,
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.00,
            curve = "linear",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.HARD_START.BATTERY_SECONDS_MIN,
                    max = ADS_Config.COMPONENTS.HARD_START.BATTERY_SECONDS_MAX
                },
            },
        },
        {
            id = "STARTER_ENGAGEMENT_FAILURE_EFFECT",
            startProgress = 0.50,
            curve = "linear",
            parameters = {
                value = { min = 0.05, max = 0.70 },
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.50 }
        },
    }),

    INSUFFICIENT_AIR_SUPPLY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.RUNTIME_STATES.INSUFFICIENT_AIR_SUPPLY.EXHAUST),
            metadata = {
                profile = ADS_Config.RUNTIME_STATES.INSUFFICIENT_AIR_SUPPLY.EXHAUST.PROFILE
            }
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.10 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.06, max = 0.18 },
            },
        },
        {
            id = "ENGINE_MAX_HEAT_MODIFIER",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.05 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.INSUFFICIENT_AIR_SUPPLY,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                if spec == nil then return 0.0 end
                local threshold = tonumber(ADS_Config.FACTORS.AIR_RESTRICTION.AIR_SUPPLY_THRESHOLD) or 0.5
                local engineAirSupplyLevel = math.clamp(tonumber(spec.engineAirSupplyLevel) or 1.0, 0.0, 1.0)
                if threshold > 0 and engineAirSupplyLevel < threshold then
                    return math.clamp(1 - engineAirSupplyLevel / threshold, 0.0, 1.0)
                end
                return 0.0
            end
        }
    },

    MISSING_AIR_FILTER ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_DEPOSIT_RATE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        {
            id = "OIL_CONTAMINATION_RATE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return ADS_Consumables == nil
                    or ADS_Consumables.isConsumableApplicable == nil
                    or ADS_Consumables.isConsumableApplicable(vehicle, "airFilter")
            end,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                if spec == nil or spec.consumables == nil or spec.consumables.airFilter == nil then
                    return 0.0
                end
                if spec.consumables.airFilter.installed == false then
                    return 1.0
                end
                return 0.0
            end
        }
    },

    INSUFFICIENT_FUEL_SUPPLY ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            applicability = "dieselEngine",
            startProgress = ADS_Config.COMPONENTS.HARD_START.FUEL.FILTER_START_RESTRICTION,
            curve = "quadratic",
            parameters = {value = {min = 0.5, max = 2}},
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.06, max = -0.24 },
            },
        },
        {
            id = "IDLE_HUNTING_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.10 },
                period = { min = 1800, max = 1500 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 10.0, max = 10.0 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.INSUFFICIENT_FUEL_SUPPLY,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                if spec == nil or spec.consumables == nil or spec.consumables.fuelFilter == nil then return 0.0 end
                return ADS_DieselFuel.filterRestriction(spec.consumables.fuelFilter)
            end
        }
    },

    OVERHEAT_PROTECTION ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_LIMP_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.2, max = -0.8 },
            },
            metadata = {
                reason = "OVERHEAT",
                message = "ads_breakdowns_overheat_protection_stage3_message",
                disableAi = true,
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.ENGINE_STOP_PROGRESS,
            activationProgress = ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.ENGINE_STOP_PROGRESS,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_overheat_protection_stage4_message",
                reason = "OVERHEAT",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.WARNING,
        color = color.CRITICAL,
        switchOn = true,
        switchOff = false, startProgress = 0.00 }
        },
        inspection = {},
        state = {
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.OVERHEAT_PROTECTION,
            sample = getHottestPowertrainTemperature,
            isApplicable = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                return spec ~= nil and (spec.year or 2020) >= 2000
            end,
            checkActivate = function(vehicle, dt, targetProgress, temperature)
                if vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then return false end
                local hottestTemperature = temperature or getHottestPowertrainTemperature(vehicle)
                return hottestTemperature > ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.ACTIVATION_TEMPERATURE
            end,
            checkDeactivate = function(vehicle, dt, targetProgress, temperature)
                local hottestTemperature = temperature or getHottestPowertrainTemperature(vehicle)
                return hottestTemperature < ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION.DEACTIVATION_TEMPERATURE
            end,
            calculateProgress = function(vehicle, dt, temperature)
                local overheatConfig = ADS_Config.RUNTIME_STATES.OVERHEAT_PROTECTION
                local hottestTemperature = temperature or getHottestPowertrainTemperature(vehicle)
                if hottestTemperature > overheatConfig.ACTIVATION_TEMPERATURE then
                    return math.clamp(
                        (hottestTemperature - overheatConfig.ACTIVATION_TEMPERATURE) / overheatConfig.TEMPERATURE_SPAN,
                        0.0,
                        1.0
                    )
                elseif hottestTemperature >= overheatConfig.DEACTIVATION_TEMPERATURE then
                    -- Hysteresis zone: keep minimum active limp progress if already active
                    return overheatConfig.HOLD_PROGRESS
                end
                return 0.0
            end,
            onActivate = function(vehicle)
                if vehicle.getIsControlled ~= nil and vehicle:getIsControlled() then
                    -- Classic and framed clusters handle overheat through their instrument alarms.
                    if ADS_Audio ~= nil and not ADS_Config.usesClassicDashboard(vehicle)
                        and not ADS_Config.usesMatrixDashboard(vehicle)
                        and not ADS_Config.usesFramedDigitalDashboard(vehicle) then
                        ADS_Audio.play(vehicle, "vehicle.alarm")
                    end
                end
            end,
            onUpdate = function(vehicle, dt)
                if vehicle.getCruiseControlState == nil or vehicle.setCruiseControlState == nil then
                    return
                end
                if vehicle:getCruiseControlState() ~= 0 then
                    vehicle:setCruiseControlState(0, true)
                end
            end
        }
    },

    LOW_ENGINE_LUBRICATION ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            continuous = true,
            parameters = {
                value = { min = 0.0, max = 1.0 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            continuous = true,
            parameters = {
                value = { min = 0.0, max = -0.10 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            continuous = true,
            parameters = {
                value = { min = 0.0, max = 0.16 },
            },
        },
        },
        inspection = {},
        state = {
            isApplicable = motorOilEffects.hasMotorOil,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.LOW_ENGINE_LUBRICATION,
            deactivationThreshold = 0.0,
            checkActivate = function(vehicle, dt, targetProgress)
                return (targetProgress or getEngineLubricationDeficitProgress(vehicle)) > 0.0
            end,
            calculateProgress = getEngineLubricationDeficitProgress
        }
    },

    -- Starvation follows gallery pressure even if the remaining oil is fresh.
    -- The effect progress is one minus pressure relative to the minimum.
    LOW_ENGINE_OIL_PRESSURE = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        isApplicable = motorOilEffects.hasMotorOil,
        effects = {
        {
            id = "MOTOR_OIL_CONSUMPTION_MODIFIER",
            startProgress = 0.0,
            curve = "quadratic",
            continuous = true,
            parameters = {
                value = { min = 0.0, max = 0.50 },
            },
        },
        {
            id = "ENGINE_SEIZURE_CHANCE",
            startProgress = 1 - ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.CRITICAL_RATIO,
            exclusiveStart = true,
            continuous = true,
            parameters = {
                value = function(vehicle, criticalDeficit)
                    local cfg = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
                    local load = motorOilEffects.getSeizureLoad(vehicle.spec_AdvancedDamageSystem)
                    local loadShare = motorOilEffects.getLoadShare(load)
                    return 1 / (cfg.SEIZURE_RATE_PER_MINUTE * criticalDeficit ^ cfg.SEIZURE_EXPONENT * loadShare)
                end,
            },
        },
        {
            id = "ENGINE_KNOCKING_NOISE_EFFECT",
            startProgress = 1 - ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.KNOCK_RATIO,
            exclusiveStart = true,
            curve = "quadratic",
            continuous = true,
            parameters = {
                value = { min = 0.10, max = 0.60 },
            },
        },
        },
        state = {
            deactivationThreshold = 0.0,
            checkActivate = function(vehicle, dt, targetProgress)
                return targetProgress ~= nil and targetProgress > 0.0
            end,
            calculateProgress = function(vehicle)
                if ADS_Consumables == nil or ADS_Consumables.isEngineOilPressureActive == nil
                    or not ADS_Consumables.isEngineOilPressureActive(vehicle) then
                    return 0
                end
                local factor = tonumber(vehicle.spec_AdvancedDamageSystem.engineOilPressureFactor) or 1
                if factor < 1 and motorOilEffects.hasMotorOil(vehicle) then
                    return 1 - math.clamp(factor, 0, 1)
                end
                return 0
            end,
        }
    },

    -- Motor oil above the MAX mark (manual overfill). The crankshaft whips the
    -- excess into foam: worse lubrication, drag (less power, more fuel), and
    -- crankcase pressure pushes oil mist through the breather into the intake,
    -- where it burns - blue smoke and a high oil consumption that brings the
    -- level back down by itself. Everything grows quadratically from START_LEVEL
    -- to the overfill ceiling (ADS_Consumables.getFluidLevelCeiling).
    MOTOR_OIL_OVERFILL ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.EXHAUST),
            metadata = {
                profile = ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.EXHAUST.PROFILE
            }
        },
        {
            id = "MOTOR_OIL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.OIL_CONSUMPTION },
            },
        },
        {
            id = "ENGINE_LUBRICATION_LEVEL_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.LUBRICATION_LOSS },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.TORQUE },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.FUEL_CONSUMPTION },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return ADS_Consumables == nil
                    or ADS_Consumables.isConsumableApplicable == nil
                    or ADS_Consumables.isConsumableApplicable(vehicle, "motorOil")
            end,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.MOTOR_OIL_OVERFILL,
            calculateProgress = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local motorOil = spec ~= nil and spec.consumables ~= nil and spec.consumables.motorOil or nil
                if motorOil == nil or ADS_Consumables == nil or ADS_Consumables.getFluidLevelCeiling == nil then
                    return 0.0
                end
                local startLevel = tonumber(ADS_Config.RUNTIME_STATES.MOTOR_OIL_OVERFILL.START_LEVEL) or 1.05
                local span = ADS_Consumables.getFluidLevelCeiling("motorOil") - startLevel
                if span <= 0 then return 0.0 end
                return math.clamp(((tonumber(motorOil.level) or 0) - startLevel) / span, 0.0, 1.0)
            end
        }
    },

    -- Transmission (UTTO) oil above the MAX mark beside separate hydraulics. The
    -- gears whip the excess into foam: the gearbox runs hotter and drags (less
    -- power, more fuel). The lubrication loss and the expulsion of the excess
    -- through the breather are in ADS_Consumables. Quadratic from START_LEVEL to
    -- the overfill ceiling.
    TRANSMISSION_OIL_OVERFILL ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = M.getTransmissionOverfillEffects(),
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return (ADS_Consumables == nil
                    or ADS_Consumables.isConsumableApplicable == nil
                    or ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil"))
                    and not M.isSharedHydraulicCircuit(vehicle)
            end,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.TRANSMISSION_OIL_OVERFILL,
            calculateProgress = function(vehicle)
                return M.getUttoOverfillProgress(vehicle, ADS_Config.RUNTIME_STATES.TRANSMISSION_OIL_OVERFILL.START_LEVEL)
            end
        }
    },

    -- UTTO above the MAX mark on a shared circuit (the UTTO also feeds the work
    -- hydraulics): the transmission effects above plus the hydraulic ones -
    -- aerated oil slows the hydraulics and heats in ADS_Hydraulic, the cylinders'
    -- return flow throws out more of the excess, the lubrication loses the larger
    -- share (ADS_Consumables). Quadratic from START_LEVEL to the overfill ceiling.
    SHARED_OIL_OVERFILL ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = M.getTransmissionOverfillEffects(),
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return (ADS_Consumables == nil
                    or ADS_Consumables.isConsumableApplicable == nil
                    or ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil"))
                    and M.isSharedHydraulicCircuit(vehicle)
            end,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.SHARED_OIL_OVERFILL,
            calculateProgress = function(vehicle)
                return M.getUttoOverfillProgress(vehicle, ADS_Config.RUNTIME_STATES.SHARED_OIL_OVERFILL.START_LEVEL)
            end
        }
    },

    LOW_HYDRAULIC_LUBRICATION ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            -- Base coefficient also covers vehicles with an unknown transmission type.
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.MANUAL_BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.MANUAL_POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.AUTOMATIC_BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        {
            id = "TRANSMISSION_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = function(vehicle)
                return getTransmissionType(vehicle)
                    == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
            end,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.TRANSMISSION.CVT_BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        {
            -- Separate hydraulics take these from LOW_SEPARATE_HYDRAULIC_LUBRICATION.
            -- With the simulation the oil itself slows the hydraulics.
            id = "HYDRAULIC_SPEED_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = M.isSharedHydraulicOilLegacySpeed,
            parameters = {
                value = { min = -0.05, max = -1.0 },
            },
        },
        {
            id = "HYDRAULIC_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = M.isSharedHydraulicOil,
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.HYDRAULIC.BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        },
        indicators = createOilLevelIndicators(db.TRANSMISSION, "transmissionHydraulicOil", "HYDRAULIC_OIL_LOW_LEVEL_THRESHOLD"),
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return ADS_Consumables == nil
                    or ADS_Consumables.isConsumableApplicable == nil
                    or ADS_Consumables.isConsumableApplicable(vehicle, "transmissionHydraulicOil")
            end,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.LOW_HYDRAULIC_LUBRICATION,
            checkActivate = function(vehicle, dt, targetProgress)
                return (targetProgress or getHydraulicLubricationDeficitProgress(vehicle)) > 0.0
            end,
            calculateProgress = getHydraulicLubricationDeficitProgress
        }
    },

    -- Separate work hydraulics with aged or low hydraulic oil: the pump loses
    -- flow and the oil heats, as the hydraulic part of LOW_HYDRAULIC_LUBRICATION.
    LOW_SEPARATE_HYDRAULIC_LUBRICATION ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            -- With the simulation the oil itself slows the hydraulics.
            id = "HYDRAULIC_SPEED_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            isApplicable = M.isLegacyHydraulicSpeedModel,
            parameters = {
                value = { min = -0.05, max = -1.0 },
            },
        },
        {
            id = "HYDRAULIC_HEAT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = 0.0,
                    max = ADS_Config.THERMAL.HYDRAULIC.BAD_LUBRICATION_EXTRA_HEAT
                },
            },
        },
        },
        indicators = createOilLevelIndicators(db.WARNING, "hydraulicOil", "HVLP_OIL_LOW_LEVEL_THRESHOLD"),
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                return ADS_Consumables ~= nil
                    and ADS_Consumables.isConsumableApplicable ~= nil
                    and ADS_Consumables.isConsumableApplicable(vehicle, "hydraulicOil")
            end,
            smoothingRate = ADS_Config.RUNTIME_STATES.SMOOTHING_RATES.LOW_SEPARATE_HYDRAULIC_LUBRICATION,
            checkActivate = function(vehicle, dt, targetProgress)
                return (targetProgress or M.getSeparateHydraulicLubricationDeficitProgress(vehicle)) > 0.0
            end,
            calculateProgress = M.getSeparateHydraulicLubricationDeficitProgress
        }
    },

-- ----------------------------------------------------------
--                    TUNING WORKS
-- ----------------------------------------------------------

    BODY_PROTECTIVE_TREATMENT ={
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "PAINT_WEAR_RATE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.0, max = 1.0 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                if vehicle.spec_wearable == nil then
                    return false, "additionalWorkNoPaint"
                end
                return true
            end,
            -- The workshop owns this state: the stored progress is the
            -- treatment level, it is never derived from telemetry, and only
            -- an explicit addBreakdown installs the work.
            checkActivate = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.BODY_PROTECTIVE_TREATMENT
                    or nil
                if breakdown == nil then
                    return false
                end
                return true, math.clamp(tonumber(breakdown.breakdownProgress) or 1.0, 0.0, 1.0)
            end
        }
    },

    -- Transmission tuning profiles are installed by the workshop. The stored
    -- breakdown entry is the installation mark and the tuning is binary, so
    -- progress stays at the full profile value. The speed curve lives inside
    -- the TRANSMISSION_RATIO_MODIFIER parameters.
    FIELD_TRANSMISSION_TUNING = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "TRANSMISSION_RATIO_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- +12% effective ratio below 20 km/h, fading out over 5 km/h.
                value = { min = 0.12, max = 0.12 },
                speed = { min = 20.0, max = 20.0 },
                above = { min = 0.0, max = 0.0 },
                span = { min = 5.0, max = 5.0 },
                maxSpeed = { min = 0.0, max = 0.0 },
                maxSpeedLimit = { min = 5.0, max = 5.0 },
            },
        },
        {
            -- A field setup trades 4% of the electronic top speed for the
            -- low-speed traction, so the working limit drops with the profile.
            id = "MAX_SPEED_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.04, max = 0.04 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = isMotorWorkApplicable,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.FIELD_TRANSMISSION_TUNING
                    or nil
                if breakdown == nil then
                    return false
                end
                return true
            end
        }
    },

    TRANSPORT_TRANSMISSION_TUNING = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "TRANSMISSION_RATIO_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- -8% effective ratio above 20 km/h, reaching full at 30 km/h,
                -- with the electronic forward limit lifted by 8% (max +5 km/h).
                value = { min = -0.08, max = -0.08 },
                speed = { min = 20.0, max = 20.0 },
                above = { min = 1.0, max = 1.0 },
                span = { min = 10.0, max = 10.0 },
                maxSpeed = { min = 0.08, max = 0.08 },
                maxSpeedLimit = { min = 5.0, max = 5.0 },
            },
        },
        },
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = isMotorWorkApplicable,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.TRANSPORT_TRANSMISSION_TUNING
                    or nil
                if breakdown == nil then
                    return false
                end
                return true
            end
        }
    },

    -- Installed engine firmware presets. The stored breakdown entry is the
    -- installation mark, the firmware is binary and the values never stack on
    -- themselves. The two presets are mutually exclusive in normal gameplay;
    -- if both are debug-activated they simply combine through the regular
    -- effect aggregation while the motor scale stays inside its bounds.
    ENGINE_POWER_FIRMWARE = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = createEngineFirmwareEffects(ADS_Config.VEHICLE_PERFORMANCE.ENGINE_FIRMWARE.POWER),
        indicators = {

        },
        inspection = {},
        state = {
            -- Firmware calibrates a combustion engine; the control unit
            -- requirement is checked by the work (requiredApplicability).
            isApplicable = isEngineWorkApplicable,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.ENGINE_POWER_FIRMWARE
                    or nil
                if breakdown == nil then
                    return false
                end
                return true
            end
        }
    },

    ENGINE_ECONOMY_FIRMWARE = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = createEngineFirmwareEffects(ADS_Config.VEHICLE_PERFORMANCE.ENGINE_FIRMWARE.ECONOMY),
        indicators = {

        },
        inspection = {},
        state = {
            -- Firmware calibrates a combustion engine; the control unit
            -- requirement is checked by the work (requiredApplicability).
            isApplicable = isEngineWorkApplicable,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.ENGINE_ECONOMY_FIRMWARE
                    or nil
                if breakdown == nil then
                    return false
                end
                return true
            end
        }
    },

    -- Reversible cooling fan installed by the workshop upgrade. The stored
    -- entry is the installation mark and enables the driver-started radiator
    -- blow-out (ADS_Consumables, reversible fan); it has no passive effects.
    -- A vehicle that loses its engine cooling capability drops the upgrade.
    REVERSIBLE_COOLING_FAN = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {

        },
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                local reason = getEngineWorkUnavailableReason(vehicle)
                if reason ~= nil then
                    return false, reason
                end
                -- Trucks and cars do not collect field dust in the radiator.
                if not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") then
                    return false, "additionalWorkNoRadiatorDust"
                end
                return ADS_Components ~= nil
                    and ADS_Components.getComponentState(vehicle, "coolingFanDrive") ~= nil
            end,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                local breakdown = spec ~= nil
                    and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.REVERSIBLE_COOLING_FAN
                    or nil
                return breakdown ~= nil
            end
        }
    },

    SERVICE_AIR_OUTLET_DISABLED = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {}, indicators = {}, inspection = {},
        state = {workshopOnly = true}
    },
    HYDRAULIC_AUTO_THROTTLE_DISABLED = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {}, indicators = {}, inspection = {},
        state = {workshopOnly = true}
    },

    -- Contractor steals drivable vehicles. Only installation depends on that
    -- mod being loaded; the purchased system survives disabling it in a save.
    ANTI_THEFT_SYSTEM = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {},
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                if vehicle == nil or vehicle.spec_drivable == nil then
                    return false, "additionalWorkNotDrivable"
                end
                return true
            end,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                return spec ~= nil and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.ANTI_THEFT_SYSTEM ~= nil
            end
        }
    },

    -- Compressed-air outlet fitted by the workshop upgrade: an installation mark that lets
    -- the shop blow gun connect (ADS_VehicleProfile.hasServiceAir); no passive effects.
    -- A machine with onboard air from the factory gets the reason instead of the work.
    SERVICE_AIR_KIT = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {},
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                local reason = getMotorWorkUnavailableReason(vehicle)
                if reason ~= nil then
                    return false, reason
                end
                if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getHasAirCompressor(vehicle) == true then
                    return false, "additionalWorkAirFactoryFitted"
                end
                return true
            end,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                return spec ~= nil and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.SERVICE_AIR_KIT ~= nil
            end
        }
    },

    -- Check fuel and settings only when ordering so the mark survives disabling the feature.
    ENGINE_BLOCK_HEATER = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {},
        inspection = {},
        state = {
            canInstall = function(vehicle)
                local config = ADS_Config.ENGINE_BLOCK_HEATER
                if config == nil or config.ENABLED ~= true then
                    return false, "additionalWorkEngineBlockHeaterDisabled"
                end
                local reason = getEngineWorkUnavailableReason(vehicle)
                if reason ~= nil then
                    return false, reason
                end
                if ADS_VehicleProfile.getEngineFuelType(vehicle) ~= "diesel" then
                    return false, "additionalWorkEngineBlockHeaterDieselOnly"
                end
                return true
            end,
            checkActivate = function(vehicle)
                return ADS_VehicleProfile.hasEngineBlockHeater(vehicle)
            end
        }
    },

    -- Stepped hydraulic auto-throttle fitted by the workshop upgrade: an installation
    -- mark read by ADS_Hydraulic.getEffectiveAutoThrottleMode; no passive effects.
    -- Machines without work hydraulics or with factory auto-throttle get the reason.
    HYDRAULIC_AUTO_THROTTLE = {
        kind = M.CONDITION_KINDS.STATE,
        description = "ads_log_repair_desc_generic",
        effects = {},
        indicators = {},
        inspection = {},
        state = {
            isApplicable = function(vehicle)
                local reason = getMotorWorkUnavailableReason(vehicle)
                if reason ~= nil then
                    return false, reason
                end
                if ADS_Hydraulic == nil or ADS_Hydraulic.hasWorkHydraulics == nil
                    or not ADS_Hydraulic.hasWorkHydraulics(vehicle) then
                    return false, "additionalWorkNoWorkHydraulics"
                end
                if ADS_Hydraulic.hasFactoryAutoThrottle ~= nil
                    and ADS_Hydraulic.hasFactoryAutoThrottle(vehicle) == true then
                    return false, "additionalWorkAutoThrottleFactoryFitted"
                end
                return true
            end,
            checkActivate = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
                return spec ~= nil and spec.activeBreakdowns ~= nil
                    and spec.activeBreakdowns.HYDRAULIC_AUTO_THROTTLE ~= nil
            end
        }
    },

-- ----------------------------------------------------------
--                 SELECTABLE: ELECTRICAL
-- ----------------------------------------------------------

    ENGINE_CONTROL_UNIT_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_LIMP_EFFECT",
            startProgress = ADS_Config.COMPONENTS.ECU_FAILURE_LIMP_PROGRESS,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_LIMP_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_LIMP_MAX
                },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- Mean engine-running time between incidents, in minutes.
                value = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_MEAN_MINUTES_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_MEAN_MINUTES_MAX
                },
                duration = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_DURATION_MS_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_DURATION_MS_MAX
                },
                amplitude = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_AMPLITUDE_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_AMPLITUDE_MAX
                },
                motorLoad = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_MOTOR_LOAD_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_HESITATION_MOTOR_LOAD_MAX
                },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = ADS_Config.COMPONENTS.ECU_FAILURE_STALL_PROGRESS,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_STALL_MEAN_MINUTES_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_STALL_MEAN_MINUTES_MAX
                },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = ADS_Config.COMPONENTS.ECU_FAILURE_HARD_START_PROGRESS,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.ECU_FAILURE_HARD_START_SECONDS_MIN,
                    max = ADS_Config.COMPONENTS.ECU_FAILURE_HARD_START_SECONDS_MAX
                },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_ecu_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.00 },
        {
            id = db.ENGINE,
            color = color.CRITICAL,
            switchOn = true,
            switchOff = false,
            startProgress = ADS_Config.COMPONENTS.ECU_FAILURE_CRITICAL_INDICATOR_PROGRESS
        }
        },
        inspection = {}
    },

    ENGINE_WIRING_HARNESS_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "LIGHTS_FLICKER_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.33 },
                duration = { min = 200, max = 300 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 3, max = 8 },
            },
        },
        {
            id = "ELECTRICAL_CONTACT_RESISTANCE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.1 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = -0.10, max = -0.10 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.65,
            curve = "quadratic",
            parameters = {
                value = { min = 30.0, max = 20.0 },
            },
        },
        {
            id = "LIGHTS_FAILURE",
            startProgress = 0.75,
            activationProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_corroded_wiring_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BATTERY, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.BATTERY, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_engine_wiring_harness" }
        }
    },

    ALTERNATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ALTERNATOR_OUTPUT_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.35, max = -0.85 },
            },
        },
        {
            id = "ALTERNATOR_CHARGE_DROPOUT_EFFECT",
            startProgress = 0.20,
            curve = "quadratic",
            parameters = {
                -- Mean time between complete charging dropouts, in minutes.
                value = { min = 12.0, max = 2.0 },
                duration = { min = 1500, max = 6000 },
            },
        },
        {
            -- The regular loss remains below complete failure. This terminal
            -- contribution alone removes all output, strictly at progress 1.0.
            id = "ALTERNATOR_OUTPUT_MODIFIER",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -1.0, max = -1.0 },
            },
        },
        {
            -- Dry alternator bearing: rough growl from the engine front, follows rpm.
            id = "ALTERNATOR_BEARING_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.40, max = 1.00 },
            },
        },
        },
        indicators = {
        {
            id = db.BATTERY,
            color = color.WARNING,
            switchOn = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local systemVoltageV = tonumber(spec ~= nil and spec.systemVoltageV) or 0
                return vehicle:getIsMotorStarted() and systemVoltageV < 13.2
            end,
            switchOff = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local systemVoltageV = tonumber(spec ~= nil and spec.systemVoltageV) or 0
                return not vehicle:getIsMotorStarted() or systemVoltageV >= 13.5
            end,
            startProgress = 0.00
        }
        },
        inspection = {}
    },

-- ----------------------------------------------------------
--                         ENGINE
-- ----------------------------------------------------------

    COOLANT_PUMP_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "COOLANT_LEAK_RATE_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.30, max = 0.70 }
                }
            },
            {
                -- Worn pump shaft bearing: rough growl from the engine front, follows rpm.
                id = "COOLANT_PUMP_BEARING_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {
            { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.50 },
            { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_coolant_pump" }
        }
    },

    STARTER_MOTOR_FAILURE = {
        kind = M.CONDITION_KINDS.COMPONENT,
        componentId = "starterMotor",
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.STARTER_FAILURE_HARD_START_SECONDS_MIN,
                    max = ADS_Config.COMPONENTS.STARTER_FAILURE_HARD_START_SECONDS_MAX
                }
            }
        },
        {
            id = "STARTER_CURRENT_DRAW_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.STARTER_FAILURE_CURRENT_DRAW_MIN,
                    max = ADS_Config.COMPONENTS.STARTER_FAILURE_CURRENT_DRAW_MAX
                }
            }
        },
        {
            id = "STARTER_ENGAGEMENT_FAILURE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = {
                    min = ADS_Config.COMPONENTS.STARTER_FAILURE_ENGAGEMENT_CHANCE_MIN,
                    max = ADS_Config.COMPONENTS.STARTER_FAILURE_ENGAGEMENT_CHANCE_MAX
                }
            }
        },
        {
            id = "STARTER_FULL_FAILURE_EFFECT",
            startProgress = 1.00,
            activationProgress = 1.00,
            parameters = {
                value = { min = 1, max = 1 }
            }
        }
        },
        indicators = {},
        inspection = {}
    },

    TURBOCHARGER_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.07, max = -0.32 },
            },
        },
        {
            id = "TURBO_WHISTLE_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.30, max = 0.85 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.40 },
            },
        },
        {
            id = "MOTOR_OIL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 1.00 },
            },
        },
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.BREAKDOWNS.TURBOCHARGER_FAILURE.EXHAUST),
            metadata = {
                profile = ADS_Config.BREAKDOWNS.TURBOCHARGER_FAILURE.EXHAUST.PROFILE
            }
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.65,
            curve = "quadratic",
            parameters = {
                value = { min = 15.0, max = 5.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_turbocharger_wear_stage4_description",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.50 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_turbocharger" }
        }
    },

    ENGINE_OIL_PUMP_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "ENGINE_LUBRICATION_LEVEL_MODIFIER",
                startProgress = 0.00,
                continuous = true,
                parameters = {
                    -- Keep the partial-failure curve. In the final stage the
                    -- remaining delivery falls to zero without a forced stop.
                    value = function(_, progress)
                        local c = ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE
                        local terminal = math.max(0, progress - c.PUMP_COLLAPSE_START) / (1 - c.PUMP_COLLAPSE_START)
                        local loss = c.PUMP_INITIAL_LOSS + (c.PUMP_PARTIAL_LOSS - c.PUMP_INITIAL_LOSS) * progress * progress
                        return -loss - (1 - c.PUMP_PARTIAL_LOSS) * terminal * terminal
                    end,
                },
            },
        },
        indicators = {},
        inspection = {}
    },

    CYLINDER_PISTON_CRANKTRAIN_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.BREAKDOWNS.CYLINDER_PISTON_CRANKTRAIN_FAILURE.EXHAUST),
            metadata = {
                profile = ADS_Config.BREAKDOWNS.CYLINDER_PISTON_CRANKTRAIN_FAILURE.EXHAUST.PROFILE
            }
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.04, max = -0.30 },
            },
        },
        {
            id = "ENGINE_KNOCKING_NOISE_EFFECT",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.85 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.03, max = 0.15 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 1.5, max = 4.0 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.15 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 1.0 },
                motorLoad = { min = 0.8, max = 0.5 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_engine_jam_stage1_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        {
        id = db.ENGINE,
        color = color.WARNING,
        switchOn = true,
        switchOff = false, startProgress = 0.25 },
        {
        id = db.ENGINE,
        color = color.CRITICAL,
        switchOn = true,
        switchOff = false, startProgress = 0.50 }
        },
        inspection = {}
    },

    ENGINE_SEIZURE ={
        description = "ads_log_repair_desc_generic",
        sound = "vehicle.engineSeizure",
        trigger = M.FAILURE_TRIGGERS.CONDITION,
        effects = {
        {
            id = "ENGINE_FAILURE",
            startProgress = 0.00,
            activationProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = false,
                message = "ads_breakdowns_engine_jam_stage1_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.00 }
        },
        inspection = {}
    },

    CYLINDER_HEAD_VALVE_TRAIN_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.BREAKDOWNS.CYLINDER_HEAD_VALVE_TRAIN_FAILURE.EXHAUST),
            metadata = {
                profile = ADS_Config.BREAKDOWNS.CYLINDER_HEAD_VALVE_TRAIN_FAILURE.EXHAUST.PROFILE
            }
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.02, max = -0.15 },
            },
        },
        {
            id = "VALVE_TRAIN_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.45, max = 1.0 },
            },
        },
        {
            -- A leaking valve must reach the cylinder model even on a warm
            -- diesel. Its effect magnitude never becomes a second delay.
            id = "ENGINE_HARD_START_MODIFIER",
            applicability = "dieselEngine",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {value = {min = 1.5, max = 4.0}},
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.20 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 2.0, max = 0.25 },
                duration = { min = 250, max = 600 },
                amplitude = { min = 0.35, max = 1.0 },
                motorLoad = { min = 0.85, max = 0.50 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.65,
            curve = "quadratic",
            parameters = {
                value = { min = 15.0, max = 5.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_valve_train_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.50 }
        },
        inspection = {}
    },

-- ----------------------------------------------------------
--                      TRANSMISSION
-- ----------------------------------------------------------

    DRY_CLUTCH_PACK_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CLUTCH_SLIP_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_transmission_slip_stage4_message",
                disableAi = true,
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 0.50 },
            },
        },
        },
        indicators = {

        },
        inspection = {}
    },

    MANUAL_GEAR_SET_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "GEAR_SHIFT_FAILURE_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 1.00 },
                duration = { min = 1500, max = 2200 },
            },
            metadata = {
                message = "ads_breakdowns_transmission_synchronizer_malfunction_stage4_message",
                disableAi = true,
            },
        },
        {
            id = "GEAR_REJECTION_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 3.0 },
                duration = { min = 2000, max = 2000 },
            },
        },
        },
        indicators = {

        },
        inspection = {}
    },

    TRANSMISSION_HYDRAULIC_CONTROL_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- value: chance per shift; duration: engagement delay, ms.
                value = { min = 0.20, max = 0.95 },
                duration = { min = 300, max = 2500 },
            },
            metadata = {
                disableAi = true,
            },
        },
        {
            id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.50, max = 8.00 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    CVT_VARIATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_SLIP_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.1, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_cvt_chain_wear_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.50 }
        },
        inspection = {}
    },

    TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_PRESSURE_DROP_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 3.0, max = 0.15 },
                duration = { min = 800, max = 3000 },
            },
        },
        {
            id = "CVT_MAX_RATIO_MODIFIER",
            startProgress = 0.20,
            curve = "quadratic",
            parameters = {
                value = { min = 0.10, max = 0.65 },
            }
        },
        {
            id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.50, max = 8.00 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    POWERSHIFT_CLUTCH_PACK_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "CLUTCH_SLIP_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.15, max = 1.0 },
                },
                metadata = {
                    message = "ads_breakdowns_transmission_slip_stage4_message",
                    disableAi = true,
                },
            },
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.0 }
                }
            }
        },
        indicators = {},
        inspection = {}
    },

    POWERSHIFT_GEAR_SET_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "TRANSMISSION_INTERNAL_DRAG_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.0 }
                }
            },
            {
                -- Keep a last usable ratio until the explicit terminal stage.
                -- Severity quantization can otherwise round a near-terminal
                -- progressive value up to 1.0 prematurely.
                id = "GEAR_STAGE_UNAVAILABLE_EFFECT",
                startProgress = 0.35,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.02, max = 0.95 }
                }
            },
            {
                id = "GEAR_STAGE_UNAVAILABLE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                }
            },
            {
                -- Worn gear mesh: speed-dependent whine.
                id = "GEARBOX_WHINE_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {},
        inspection = {}
    },

    AUTOMATIC_GEAR_SET_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "TRANSMISSION_INTERNAL_DRAG_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.0 }
                }
            },
            {
                -- Keep a last usable ratio until the explicit terminal stage.
                -- Severity quantization can otherwise round a near-terminal
                -- progressive value up to 1.0 prematurely.
                id = "GEAR_STAGE_UNAVAILABLE_EFFECT",
                startProgress = 0.35,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.02, max = 0.95 }
                }
            },
            {
                id = "GEAR_STAGE_UNAVAILABLE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                }
            },
            {
                -- Worn gear mesh: speed-dependent whine.
                id = "GEARBOX_WHINE_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    DIFFERENTIAL_FINAL_DRIVE_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "DRIVE_AXLE_DRAG_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.0 }
                }
            },
            {
                id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.25,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.00, max = 5.00 }
                }
            },
            {
                id = "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT",
                startProgress = 0.15,
                curve = "quadratic",
                parameters = {
                    -- Mean moving-under-load time between interruptions, in minutes.
                    value = { min = 6.0, max = 0.50 },
                    duration = { min = 250, max = 800 },
                    amplitude = { min = 0.30, max = 0.80 }
                }
            },
            {
                -- Retain partial drive before the terminal mechanical separation.
                id = "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT",
                startProgress = 0.25,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.20, max = 0.95 }
                }
            },
            {
                -- An exact terminal value avoids severity quantization leaving drive.
                id = "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                }
            },
            {
                -- Worn gear mesh: speed-dependent whine.
                id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_differential_final_drive" }
        }
    },

    FINAL_REDUCTION_SET_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "DRIVE_AXLE_DRAG_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.35, max = 0.85 }
                }
            },
            {
                id = "TRANSMISSION_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.25,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.00, max = 5.00 }
                }
            },
            {
                id = "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT",
                startProgress = 0.15,
                curve = "quadratic",
                parameters = {
                    value = { min = 5.0, max = 0.40 },
                    duration = { min = 200, max = 700 },
                    amplitude = { min = 0.30, max = 0.75 }
                }
            },
            {
                id = "WHEEL_SEIZURE_EFFECT",
                startProgress = 0.75,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.50, max = 1.0 }
                },
                metadata = {
                    disableAi = true
                }
            },
            {
                id = "WHEEL_SEIZURE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    disableAi = true
                }
            },
            {
                -- Worn gear mesh: speed-dependent whine.
                id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_final_reduction_set" }
        }
    },

PTO_DRIVE_SHAFT_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "PTO_AUTO_DISENGAGE_CHANCE",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 20.0, max = 2.0 }
                }
            },
            {
                -- Strict terminal failure of PTO drive at 1.0
                id = "PTO_FAILURE",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_pto_clutch_slip_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_pto_drive_shaft" }
        }
    },

    CVT_ADDON_MALFUNCTION ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "CVT_SLIP_EFFECT",
            startProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_cvt_addon_malfunction_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.50 }
        },
        inspection = {}
    },

-- ----------------------------------------------------------
--                       HYDRAULICS
-- ----------------------------------------------------------

MAIN_HYDRAULIC_PUMP_FAILURE = {
        description = "ads_log_repair_desc_generic",
        -- The simulation turns the failing pump into lost delivery: leakage that
        -- grows with pressure (heavy work stalls first, the oil heats up) and a
        -- loss at any pressure; at 1.0 the pump no longer delivers.
        effects = {
            {
                id = "HYDRAULIC_PUMP_LEAKAGE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.PUMP.FAILURE_LEAKAGE.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.PUMP.FAILURE_LEAKAGE.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_PUMP_DELIVERY_LOSS",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.PUMP.FAILURE_DELIVERY_LOSS.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.PUMP.FAILURE_DELIVERY_LOSS.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.20,
                curve = "quadratic",
                parameters = {
                    value = { min = 3.00, max = 20.00 }
                }
            },
            {
                -- Strict terminal failure of hydraulic pump at 1.0
                id = "HYDRAULIC_PUMP_DELIVERY_LOSS",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_hydraulic_pump_malfunction_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    -- Hose: weeping, then a growing leak with pressure loss, finally a burst
    -- that sprays the oil out while the pump runs (ADS_Config.HYDRAULICS.HOSES).
    HYDRAULIC_HOSE_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.HOSES.FAILURE_LEAK.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.HOSES.FAILURE_LEAK.MAX_VALUE }
                }
            },
            {
                -- A cracked hose loses flow under pressure (the simulation).
                id = "HYDRAULIC_HOSE_LEAKAGE_EFFECT",
                startProgress = ADS_Config.HYDRAULICS.HOSES.FAILURE_FLOW_LOSS.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.HOSES.FAILURE_FLOW_LOSS.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.HOSES.FAILURE_FLOW_LOSS.MAX_VALUE }
                }
            },
            {
                -- Burst: the work hydraulics stop and the oil sprays out while the
                -- pump runs; the steering lasts until the tank runs low.
                id = "HYDRAULIC_HOSE_LEAKAGE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_hydraulic_hose_burst_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            },
            {
                id = "HYDRAULIC_OIL_BURST_LOSS",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.HOSES.BURST_LOSS_PER_SECOND,
                        max = ADS_Config.HYDRAULICS.HOSES.BURST_LOSS_PER_SECOND }
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.40 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 1.00 }
        },
        inspection = {
            { startProgress = 0.00, additional = "ads_inspection_finding_hydraulic_hoses_weeping" },
            { startProgress = 0.35, additional = "ads_inspection_finding_hydraulic_hoses_damaged" }
        }
    },

HITCH_LIFT_CYLINDERS_FAILURE = {
        description = "ads_log_repair_desc_generic",
        -- Only the hitch suffers: oil passes the worn pistons (slower lifting of
        -- heavy implements, raised loads sink); at 1.0 the hitch cannot lift.
        effects = {
            {
                id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.10, max = 0.85 }
                }
            },
            {
                id = "HITCH_CYLINDER_LEAKAGE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.FAILURE_LEAKAGE.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.HITCH_CYLINDERS.FAILURE_LEAKAGE.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.20,
                curve = "quadratic",
                parameters = {
                    value = { min = 5.00, max = 30.00 }
                }
            },
            {
                -- Strict terminal failure of lift cylinders at 1.0
                id = "HITCH_CYLINDER_LEAKAGE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_hitch_lift_cylinders" }
        }
    },

    WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE = {
        applicability = "workEquipment",
        description = "ads_log_repair_desc_generic",
        -- Only the boom suffers: oil passes the worn pistons (a full bucket
        -- rises slower, the raised boom sinks); at 1.0 the boom cannot lift.
        effects = {
            {
                id = "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT",
                startProgress = workEquipmentCylinderFailure.LEAKAGE.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = workEquipmentCylinderFailure.LEAKAGE.MIN_VALUE,
                        max = workEquipmentCylinderFailure.LEAKAGE.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                startProgress = workEquipmentCylinderFailure.OIL_CONSUMPTION.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = workEquipmentCylinderFailure.OIL_CONSUMPTION.MIN_VALUE,
                        max = workEquipmentCylinderFailure.OIL_CONSUMPTION.MAX_VALUE }
                }
            },
            {
                id = "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT",
                startProgress = workEquipmentCylinderFailure.HOLD_DRIFT.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = workEquipmentCylinderFailure.HOLD_DRIFT.MIN_VALUE,
                        max = workEquipmentCylinderFailure.HOLD_DRIFT.MAX_VALUE }
                }
            },
            {
                id = "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT",
                startProgress = workEquipmentCylinderFailure.TERMINAL_PROGRESS,
                activationProgress = workEquipmentCylinderFailure.TERMINAL_PROGRESS,
                curve = "quadratic",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    message = "ads_breakdowns_work_equipment_hydraulic_cylinders_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        -- Local cylinder wear/leakage has no dedicated sensor in this model.
        indicators = {},
        inspection = {
            { startProgress = workEquipmentCylinderFailure.INSPECTION_PROGRESS,
                additional = "ads_inspection_finding_work_equipment_hydraulic_cylinders" }
        }
    },

    WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE = {
        applicability = "workEquipment",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "WORK_EQUIPMENT_BACKLASH_EFFECT",
                startProgress = workEquipmentPinsFailure.BACKLASH.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = workEquipmentPinsFailure.BACKLASH.MIN_VALUE,
                        max = workEquipmentPinsFailure.BACKLASH.MAX_VALUE }
                }
            },
            {
                id = "WORK_EQUIPMENT_STICKING_EFFECT",
                startProgress = workEquipmentPinsFailure.STICKING.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = workEquipmentPinsFailure.STICKING.MIN_VALUE,
                        max = workEquipmentPinsFailure.STICKING.MAX_VALUE }
                }
            },
            {
                id = "WORK_EQUIPMENT_SPEED_MODIFIER",
                startProgress = workEquipmentPinsFailure.TERMINAL_PROGRESS,
                activationProgress = workEquipmentPinsFailure.TERMINAL_PROGRESS,
                curve = "quadratic",
                parameters = { value = { min = -1.0, max = -1.0 } },
                metadata = {
                    message = "ads_breakdowns_work_equipment_pins_bushings_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = workEquipmentPinsFailure.INSPECTION_PROGRESS,
                additional = "ads_inspection_finding_work_equipment_pins_bushings" }
        }
    },

-- TODO: Revisit HYDRAULIC_HOLD_DRIFT_EFFECT tuning/behavior alongside wearEffects.
    HYDRAULIC_VALVE_BLOCK_FAILURE = {
        description = "ads_log_repair_desc_generic",
        -- The simulation turns the failing block into spool leakage and a weaker
        -- relief valve (lower lifting capacity); at 1.0 the block fails open.
        effects = {
            {
                id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
                startProgress = ADS_Config.HYDRAULICS.VALVE_BLOCK.FAILURE_HOLD_DRIFT_START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.15, max = 0.85 }
                }
            },
            {
                id = "HYDRAULIC_VALVE_LEAKAGE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.VALVE_BLOCK.FAILURE_LEAKAGE.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.VALVE_BLOCK.FAILURE_LEAKAGE.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_RELIEF_PRESSURE_LOSS",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = ADS_Config.HYDRAULICS.VALVE_BLOCK.FAILURE_RELIEF_LOSS.MIN_VALUE,
                        max = ADS_Config.HYDRAULICS.VALVE_BLOCK.FAILURE_RELIEF_LOSS.MAX_VALUE }
                }
            },
            {
                id = "HYDRAULIC_OIL_CONSUMPTION_MODIFIER",
                startProgress = 0.20,
                curve = "quadratic",
                parameters = {
                    value = { min = 2.00, max = 15.00 }
                }
            },
            {
                -- Strict terminal failure of valve block at 1.0
                id = "HYDRAULIC_VALVE_BLOCK_FAILED",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_hydraulic_control_valve_malfunction_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_hydraulic_valve_block" }
        }
    },

-- TODO: Revisit HYDRAULIC_HOLD_DRIFT_EFFECT tuning/behavior alongside wearEffects.
    THREE_POINT_HITCH_FAILURE = {
        description = "ads_log_repair_desc_generic",
        -- Only the rear hitch suffers: worn links lift slower and let the raised
        -- implement sink; at 1.0 the hitch cannot lift.
        effects = {
            {
                id = "HYDRAULIC_HOLD_DRIFT_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.10, max = 0.80 }
                }
            },
            {
                id = "HITCH_SPEED_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = -0.15, max = -0.75 }
                }
            },
            {
                -- Strict terminal failure of hitch linkage at 1.0
                id = "HITCH_SPEED_MODIFIER",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = -1.0, max = -1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_three_point_hitch" }
        }
    },

PTO_CLUTCH_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "PTO_AUTO_DISENGAGE_CHANCE",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 15.0, max = 1.5 }
                }
            },
            {
                -- Strict terminal failure of PTO drive at 1.0
                id = "PTO_FAILURE",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_pto_clutch_slip_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

-- ----------------------------------------------------------
--                        CHASSIS
-- ----------------------------------------------------------

BRAKE_MECHANISMS_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "BRAKE_FORCE_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = -0.35, max = -0.85 }
                }
            },
            {
                -- Strict terminal failure of brakes at 1.0
                id = "BRAKE_FORCE_MODIFIER",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = -1.0, max = -1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_brake_malfunction_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.BRAKES, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_brake_mechanisms" }
        }
    },

    BEARING_WEAR ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "WHEEL_HUB_BEARING_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 2.0 },
            },
        },
        {
            id = "VIBRATION_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 2.0 },
            },
        },
        {
            id = "MAX_SPEED_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.20 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.07 },
            },
        },
        {
            id = "WHEEL_SEIZURE_GRIND_NOISE_EFFECT",
            startProgress = 0.50,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 2.5 },
            },
        },
        {
            id = "WHEEL_SEIZURE_EFFECT",
            startProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                message = "ads_breakdowns_bearing_wear_stage4_message",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.BRAKES, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    FRONT_DRIVE_AXLE_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "DRIVE_AXLE_DRAG_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.35, max = 0.85 }
                }
            },
            {
                id = "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT",
                startProgress = 0.15,
                curve = "quadratic",
                parameters = {
                    value = { min = 5.0, max = 0.40 },
                    duration = { min = 200, max = 700 },
                    amplitude = { min = 0.30, max = 0.75 }
                }
            },
            {
                id = "WHEEL_SEIZURE_EFFECT",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 1.0, max = 1.0 }
                },
                metadata = {
                    message = "ads_breakdowns_bearing_wear_stage4_message",
                    disableAi = true,
                    reason = "BREAKDOWN"
                }
            },
            {
                -- Worn gear mesh: speed-dependent whine.
                id = "FINAL_DRIVE_WHINE_NOISE_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.40, max = 1.00 },
                },
            },
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_front_drive_axle" }
        }
    },

STEERING_MECHANISM_FAILURE = {
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "STEERING_STATIC_BIAS_EFFECT",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.003, max = 0.030 }
                }
            },
            {
                id = "STEERING_SENSITIVITY_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.15, max = 0.75 }
                }
            },
            {
                -- Strict terminal failure of steering at 1.0
                id = "STEERING_SENSITIVITY_MODIFIER",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = {
                    value = { min = 0.95, max = 0.95 }
                },
                metadata = {
                    message = "ads_breakdowns_steering_linkage_wear_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {
            { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
            { id = db.WARNING, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_steering_mechanism" }
        }
    },

    TRACK_TENSIONER_MALFUNCTION = {
        applicability = "crawlers",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "DRIVE_AXLE_DRAG_EFFECT",
                startProgress = trackTensionerFailure.DRAG.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = trackTensionerFailure.DRAG.MIN_VALUE,
                        max = trackTensionerFailure.DRAG.MAX_VALUE }
                }
            },
            {
                id = "WHEEL_SEIZURE_GRIND_NOISE_EFFECT",
                startProgress = trackTensionerFailure.GRIND_NOISE.START_PROGRESS,
                curve = "quadratic",
                parameters = {
                    value = { min = trackTensionerFailure.GRIND_NOISE.MIN_VALUE,
                        max = trackTensionerFailure.GRIND_NOISE.MAX_VALUE }
                }
            },
            {
                id = "WHEEL_SEIZURE_EFFECT",
                startProgress = trackTensionerFailure.TERMINAL_PROGRESS,
                activationProgress = trackTensionerFailure.TERMINAL_PROGRESS,
                curve = "quadratic",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    message = "ads_breakdowns_track_tensioner_malfunction_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true,
                    crawlerOnly = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = trackTensionerFailure.INSPECTION_PROGRESS,
                additional = "ads_inspection_finding_track_tensioner" }
        }
    },

-- ----------------------------------------------------------
--                        COOLING
-- ----------------------------------------------------------

    THERMOSTAT_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "THERMOSTAT_RESPONSE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.25, max = -0.75 },
            },
        },
        {
            id = "THERMOSTAT_INTERMITTENT_STICK_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- Mean active-regulation time between incidents, in minutes.
                value = { min = 15.0, max = 2.5 },
                duration = { min = 4000, max = 20000 },
            },
        },
        {
            id = "THERMOSTAT_MAX_OPENING_LIMIT",
            startProgress = 0.20,
            curve = "quadratic",
            parameters = {
                value = { min = 0.90, max = 0.60 },
            },
        },
        {
            id = "THERMOSTAT_MIN_OPENING_LIMIT",
            startProgress = 0.35,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.30 },
            },
        },
        {
            id = "THERMOSTAT_STUCK_EFFECT",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = -1.0, max = -1.0 },
            },
        },
        },
        indicators = {
        { id = db.WARNING, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.25 },
        { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.50 },
        { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {}
    },

    RADIATOR_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "COOLANT_LEAK_RATE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- The thermal model keeps full cooling down to 80% coolant and then
                -- applies a quadratic reduction. These rates approximate the former
                -- 10%-60% radiator-efficiency loss after one maintenance interval.
                value = { min = 0.45, max = 0.82 },
            },
        },
        },
        indicators = {
        { id = db.COOLANT, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.50 },
        { id = db.COOLANT, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.75 }
        },
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_radiator" }
        }
    },

    COOLING_FAN_DRIVE_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "FAN_CLUTCH_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- Caps the fan flow from 95% down to a dead drive; ram air and
                -- the base radiator factor remain.
                value = { min = -0.05, max = -1.0 },
            },
        },
        {
            id = "FAN_CLUTCH_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.20, max = 0.90 },
            },
        },
        },
        -- Coolant warnings are driven by the measured engine temperature. Failure
        -- progress alone must not illuminate them while ram air still keeps the
        -- engine within its safe range.
        indicators = {},
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_cooling_fan_drive" }
        }
    },

-- ----------------------------------------------------------
--                      FUEL SYSTEM
-- ----------------------------------------------------------

    HIGH_PRESSURE_FUEL_PUMP_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "IDLE_HUNTING_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.04, max = 0.14 },
                period = { min = 1900, max = 1350 },
            },
        },
        {
            -- Worn high-pressure pump: dry metallic ticking from the pump body,
            -- tempo/pitch follows engine rpm through the shared engine-noise loop.
            id = "FUEL_PUMP_TICKING_NOISE_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.35, max = 1.00 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.04, max = -0.30 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 2, max = 8 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.25 },
                duration = { min = 250, max = 600 },
                amplitude = { min = 0.35, max = 1.0 },
                motorLoad = { min = 0.90, max = 0.50 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.65,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 5.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_pump_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.20 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.70 }
        },
        inspection = {}
    },

    INJECTOR_SET_FAILURE ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "IDLE_HUNTING_EFFECT",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.05, max = 0.12 },
                period = { min = 2200, max = 1600 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                -- Together with injector wear (-12%), cap the terminal loss at 40%.
                value = { min = -0.05, max = -0.28 },
            },
        },
        {
            id = "FUEL_CONSUMPTION_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.08, max = 0.35 },
            },
        },
        {
            id = "EXHAUST_SMOKE_EFFECT",
            startProgress = 0.00,
            curve = "linear",
            continuous = true,
            parameters = ADS_Config.getExhaustSmokeParameters(ADS_Config.BREAKDOWNS.INJECTOR_SET_FAILURE.EXHAUST),
            metadata = {
                profile = ADS_Config.BREAKDOWNS.INJECTOR_SET_FAILURE.EXHAUST.PROFILE
            }
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 0.20 },
                duration = { min = 250, max = 550 },
                amplitude = { min = 0.35, max = 1.0 },
                motorLoad = { min = 0.90, max = 0.65 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.65,
            curve = "quadratic",
            parameters = {
                value = { min = 15.0, max = 5.0 },
            },
        },
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.40,
            curve = "quadratic",
            parameters = {
                value = { min = 2, max = 8 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_injector_malfunction_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {
        { id = db.ENGINE, color = color.WARNING, switchOn = true, switchOff = false, startProgress = 0.20 },
        { id = db.ENGINE, color = color.CRITICAL, switchOn = true, switchOff = false, startProgress = 0.70 }
        },
        inspection = {}
    },

    FUEL_FILTER_CLOGGING ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            applicability = "dieselEngine",
            startProgress = ADS_Config.COMPONENTS.HARD_START.FUEL.FILTER_START_RESTRICTION,
            curve = "quadratic",
            parameters = {value = {min = 0.5, max = 2}},
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 0.4, max = 0.2 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 0.7 },
                motorLoad = { min = 0.9, max = 0.9 },
            },
        },
        {
            id = "ENGINE_TORQUE_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = -0.03, max = -0.1 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 30.0, max = 20.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 0.75,
            activationProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_filter_clogging_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {

        },
        inspection = {}
    },

    FUEL_LINE_AIR_LEAK ={
        description = "ads_log_repair_desc_generic",
        effects = {
        {
            id = "ENGINE_HARD_START_MODIFIER",
            startProgress = 0.00,
            curve = "quadratic",
            parameters = {
                value = { min = 1, max = 3 },
            },
        },
        {
            id = "ENGINE_HESITATION_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 0.3, max = 0.2 },
                duration = { min = 300, max = 500 },
                amplitude = { min = 0.6, max = 0.7 },
                motorLoad = { min = 0.5, max = 0.5 },
            },
        },
        {
            id = "ENGINE_STALLS_CHANCE",
            startProgress = 0.25,
            curve = "quadratic",
            parameters = {
                value = { min = 20.0, max = 10.0 },
            },
        },
        {
            id = "ENGINE_FAILURE",
            startProgress = 0.75,
            activationProgress = 0.75,
            curve = "quadratic",
            parameters = {
                value = { min = 1.0, max = 1.0 },
            },
            metadata = {
                starter = true,
                message = "ads_breakdowns_fuel_line_air_leak_stage4_message",
                reason = "BREAKDOWN",
                disableAi = true,
            },
        },
        },
        indicators = {

        },
        inspection = {}
    },

-- ----------------------------------------------------------
--                      WORK PROCESS
-- ----------------------------------------------------------

    HARVEST_DRIVE_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.DRIVE,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_harvest_drive_stage4_message", "harvestMachine",
        {extraIndicators = {harvestStoppageWarning()}}),
    -- Existing public names and short wire IDs remain readable in old saves.
    HARVEST_PROCESSING_SYSTEM_WEAR = harvestFailure(ADS_Config.COMPONENTS.HARVEST.THRESHING,
        "YIELD_REDUCTION_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_harvest_processing_stopped", "threshingHarvester"),
    UNLOADING_AUGER_MALFUNCTION = harvestFailure(ADS_Config.COMPONENTS.HARVEST.UNLOADING,
        "UNLOADING_SPEED_MODIFIER", "UNLOADING_AUGER_FAILURE",
        "ads_breakdowns_unloading_auger_malfunction_stage4_message", "harvestAuger",
        {inspectionComponentId = "unloadingAuger", inspectionFinding = "ads_inspection_finding_unloading_auger"}),
    FORAGE_CHOPPING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.FORAGE_CHOPPING,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_forage_chopping_stopped", "forageHarvester",
        {inspectionComponentId = "forageChoppingUnit", inspectionFinding = "ads_inspection_finding_forage_chopping_unit"}),
    FORAGE_DISCHARGE_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.FORAGE_DISCHARGE,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_forage_discharge_stopped", "forageDischarge",
        {extraTerminalId = "FORAGE_DISCHARGE_FAILURE", inspectionComponentId = "forageDischargeUnit",
            inspectionFinding = "ads_inspection_finding_forage_discharge_unit"}),
    ROOT_CROP_CLEANING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.ROOT_CROP,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_root_crop_cleaning_stopped", "rootCropHarvester",
        {inspectionComponentId = "rootCropCleaningUnit", inspectionFinding = "ads_inspection_finding_root_crop_cleaning_unit",
            extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.ROOT_CROP)}}),
    VEGETABLE_HARVESTING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.VEGETABLE,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_vegetable_harvesting_stopped", "vegetableHarvester",
        {extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.VEGETABLE)}}),
    UNLOADING_CONVEYOR_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.CONVEYOR,
        "UNLOADING_SPEED_MODIFIER", "HARVEST_CONVEYOR_FAILURE",
        "ads_breakdowns_unloading_conveyor_stopped", "harvestConveyor",
        {effectApplicability = "hopperHarvestConveyor", terminalApplicability = "hopperHarvestConveyor",
            disableAi = false, inspectionComponentId = "unloadingConveyor",
            inspectionFinding = "ads_inspection_finding_unloading_conveyor",
            extraEffects = {
                {id = "HARVEST_CONVEYOR_FAILURE", applicability = "directHarvestConveyor",
                    startProgress = ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS,
                    activationProgress = ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS,
                    parameters = {value = {min = 1, max = 1}}},
                {id = "HARVEST_WORK_SPEED_MODIFIER", startProgress = 0, curve = "quadratic",
                    applicability = "directHarvestConveyor",
                    parameters = {value = {
                        min = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.DIRECT_FAILURE_EFFECT.MIN_VALUE,
                        max = ADS_Config.COMPONENTS.HARVEST.CONVEYOR.DIRECT_FAILURE_EFFECT.MAX_VALUE}}},
                {id = "HARVEST_PROCESSING_FAILURE", applicability = "directHarvestConveyor",
                    startProgress = ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS,
                    activationProgress = ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS,
                    parameters = {value = {min = 1, max = 1}},
                    metadata = {message = "ads_breakdowns_unloading_conveyor_processing_stopped", disableAi = true}}
            }}),
    SUGARCANE_CHOPPING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.SUGARCANE,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_sugarcane_chopping_stopped", "sugarcaneHarvester",
        {inspectionComponentId = "sugarcaneChoppingUnit", inspectionFinding = "ads_inspection_finding_sugarcane_chopping_unit",
            extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.SUGARCANE)}}),
    -- This physical fault owns rod/mount damage; the common drive fault is hidden.
    VINE_SHAKING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE",
        "ads_breakdowns_vine_shaking_stopped", "vineHarvester",
        {inspectionComponentId = "vineShakingUnit", inspectionFinding = "ads_inspection_finding_vine_shaking_unit",
            extraIndicators = {harvestStoppageWarning()},
            extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.VINE_SHAKING)}}),
    COTTON_PICKING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE", "ads_breakdowns_cotton_picking_stopped", "cottonHarvester",
        {inspectionComponentId = "cottonPickingUnit", inspectionFinding = "ads_inspection_finding_cotton_picking_unit",
            extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING)}}),
    COTTON_PICKING_INTERNAL_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING,
        "HARVEST_WORK_SPEED_MODIFIER", "HARVEST_PROCESSING_FAILURE", "ads_breakdowns_cotton_picking_stopped", "cottonHarvester",
        {extraEffects = {harvestYieldFailureEffect(ADS_Config.COMPONENTS.HARVEST.COTTON_PICKING)}}),
    COTTON_MODULE_HANDLING_UNIT_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE,
        "HARVEST_WORK_SPEED_MODIFIER", "COTTON_MODULE_FORMING_FAILURE", "ads_breakdowns_cotton_forming_stopped", "cottonModule",
        {extraTerminalId = "HARVEST_PROCESSING_FAILURE", extraIndicators = {{id = db.WARNING, color = color.WARNING,
            startProgress = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.FEED_WARNING_PROGRESS,
            switchOn = true, switchOff = false, isApplicable = function(vehicle)
                local spec = vehicle.spec_AdvancedDamageSystem
                local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
                local profile = caps ~= nil and caps.harvestProfile or nil
                return profile ~= nil and profile.hasCottonFeedMonitor == true
            end}}}),
    COTTON_MODULE_UNLOADING_MECHANISM_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE,
        "COTTON_MODULE_UNLOADING_SPEED_MODIFIER", "COTTON_MODULE_UNLOADING_FAILURE",
        "ads_breakdowns_cotton_unloading_stopped", "cottonModule",
        {disableAi = false, failureEffect = ADS_Config.COMPONENTS.HARVEST.COTTON_MODULE.UNLOADING_FAILURE_EFFECT}),
    HOPPER_UNLOADING_MECHANISM_FAILURE = harvestFailure(ADS_Config.COMPONENTS.HARVEST.HOPPER_TIPPER,
        "HARVEST_TIPPER_SPEED_MODIFIER", "HARVEST_TIPPER_FAILURE",
        "ads_breakdowns_hopper_unloading_mechanism_stopped", "harvestTipper", {disableAi = false})
}

do
    local function coldStartingFailure(config)
        return {
            description = "ads_log_repair_desc_generic",
            effects = {
                {
                    id = "GLOW_PLUG_HEAT_LOSS", startProgress = 0, curve = "linear",
                    parameters = {value = {min = config.FAILURE_LOSS_MIN, max = 1}}
                },
                {
                    id = "GLOW_PLUG_DURATION_MODIFIER", startProgress = 0, curve = "linear",
                    parameters = {value = {min = config.FAILURE_DURATION_MIN, max = config.FAILURE_DURATION_MAX}}
                }
            }
        }
    end
    M.ConditionRegistry.GLOW_PLUG_FAILURE = coldStartingFailure(ADS_Config.COMPONENTS.GLOW_PLUGS)
    M.ConditionRegistry.INTAKE_AIR_HEATER_FAILURE = coldStartingFailure(ADS_Config.COMPONENTS.INTAKE_HEATER)
end

do
    local function soilTillageFailure(cfg)
        local effects = {
            {
                id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = cfg.draftMin, max = cfg.draftMax } }
            }
        }
        if cfg.sideMin ~= nil and cfg.sideMax ~= nil then
            effects[#effects + 1] = {
                id = "IMPLEMENT_SIDE_PULL",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = cfg.sideMin, max = cfg.sideMax } }
            }
        end
        effects[#effects + 1] = {
            id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
            startProgress = 0.20,
            curve = "quadratic",
            parameters = { value = { min = cfg.speedMin, max = cfg.speedMax } }
        }
        effects[#effects + 1] = {
            id = "IMPLEMENT_WORK_AREA_SKIP",
            startProgress = cfg.stripStart,
            curve = "linear",
            parameters = { value = { min = cfg.stripMin, max = cfg.stripMax } },
            metadata = { mode = 0, pos = cfg.skipPos }
        }
        effects[#effects + 1] = {
            id = "IMPLEMENT_WORK_AREA_SKIP",
            startProgress = cfg.combinedStart,
            curve = "linear",
            parameters = { value = { min = cfg.combinedMin, max = cfg.combinedMax } },
            metadata = {
                mode = 2,
                pos = cfg.skipPos,
                period = cfg.period,
                duration = cfg.duration
            }
        }
        effects[#effects + 1] = {
            id = "IMPLEMENT_WORK_AREA_SKIP",
            startProgress = 1.00,
            activationProgress = 1.00,
            curve = "linear",
            parameters = { value = { min = 1.0, max = 1.0 } },
            metadata = { mode = 0, pos = 0.5, disableAi = true }
        }
        local inspection = {}
        if cfg.finding ~= nil then
            -- An observed symptom, not a diagnosis. Let a construction-specific
            -- description supersede the generic one at the same stage.
            inspection[1] = {startProgress = cfg.stripStart, additional = cfg.finding}
            if cfg.findingVariant ~= nil then
                inspection[2] = {
                    startProgress = cfg.stripStart,
                    additional = cfg.findingVariant.textKey,
                    isApplicable = cfg.findingVariant.isApplicable or function(vehicle)
                        return ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getObjectCatalogValue ~= nil
                            and ADS_VehicleProfile.getObjectCatalogValue(vehicle, "tillage.workingTool")
                                == cfg.findingVariant.workingTool
                    end
                }
            end
        end
        return {
            applicability = cfg.applicability,
            description = "ads_log_repair_desc_generic",
            effects = effects,
            indicators = {},
            -- Damage to exposed tools becomes visible once it disrupts the worked strip.
            inspection = inspection
        }
    end

    M.ConditionRegistry.PLOW_SHARES_FAILURE = soilTillageFailure({
        applicability = "implementPlow",
        finding = "ads_inspection_finding_plow_shares_chipped",
        draftMin = 0.15, draftMax = 0.75,
        sideMin = 0.25, sideMax = 0.85,
        speedMin = -0.10, speedMax = -0.45,
        stripStart = 0.25, stripMin = 0.25, stripMax = 0.55,
        skipPos = 0.75,
        combinedStart = 0.65, combinedMin = 0.60, combinedMax = 0.80,
        period = 1800, duration = 850
    })
    M.ConditionRegistry.SUBSOILER_SHANKS_FAILURE = soilTillageFailure({
        applicability = "implementSubsoiler",
        finding = "ads_inspection_finding_subsoiler_shanks_bent",
        draftMin = 0.20, draftMax = 0.90,
        sideMin = 0.20, sideMax = 0.70,
        speedMin = -0.12, speedMax = -0.50,
        stripStart = 0.15, stripMin = 0.25, stripMax = 0.55,
        skipPos = 0.35,
        combinedStart = 0.60, combinedMin = 0.60, combinedMax = 0.85,
        period = 1600, duration = 900
    })
    M.ConditionRegistry.CULTIVATOR_TINES_FAILURE = soilTillageFailure({
        applicability = "implementCultivator",
        finding = "ads_inspection_finding_cultivator_tools_misaligned",
        findingVariant = {workingTool = "tines", textKey = "ads_inspection_finding_cultivator_tines_bent"},
        draftMin = 0.12, draftMax = 0.60,
        sideMin = 0.15, sideMax = 0.55,
        speedMin = -0.10, speedMax = -0.45,
        stripStart = 0.25, stripMin = 0.20, stripMax = 0.50,
        skipPos = 0.60,
        combinedStart = 0.65, combinedMin = 0.55, combinedMax = 0.80,
        period = 1500, duration = 800
    })
    M.ConditionRegistry.HARROW_DISCS_FAILURE = soilTillageFailure({
        applicability = "implementDiscHarrow",
        finding = "ads_inspection_finding_harrow_discs_damaged",
        draftMin = 0.10, draftMax = 0.55,
        sideMin = -0.20, sideMax = -0.75,
        speedMin = -0.10, speedMax = -0.45,
        stripStart = 0.25, stripMin = 0.22, stripMax = 0.52,
        skipPos = 0.25,
        combinedStart = 0.65, combinedMin = 0.58, combinedMax = 0.82,
        period = 1400, duration = 800
    })
    M.ConditionRegistry.ROLLER_DRUMS_FAILURE = soilTillageFailure({
        applicability = "implementRoller",
        finding = "ads_inspection_finding_roller_surface_damaged",
        findingVariant = {workingTool = "rollerRings", textKey = "ads_inspection_finding_roller_rings_damaged"},
        draftMin = 0.10, draftMax = 0.50,
        speedMin = -0.08, speedMax = -0.40,
        stripStart = 0.25, stripMin = 0.25, stripMax = 0.55,
        skipPos = 0.50,
        combinedStart = 0.65, combinedMin = 0.60, combinedMax = 0.80,
        period = 1700, duration = 850
    })
    -- TODO(sound): Add a bearing squeal or grind while the failed implement hub is rotating under load.
    M.ConditionRegistry.IMPLEMENT_TOOL_BEARINGS_FAILURE = soilTillageFailure({
        applicability = "implementRotatingSoilBearings",
        draftMin = 0.15, draftMax = 0.85,
        speedMin = -0.10, speedMax = -0.50,
        stripStart = 0.25, stripMin = 0.25, stripMax = 0.55,
        skipPos = 0.70,
        combinedStart = 0.65, combinedMin = 0.60, combinedMax = 0.85,
        period = 1600, duration = 850
    })
    M.ConditionRegistry.SEED_OPENERS_FAILURE = soilTillageFailure({
        applicability = "implementSeeder",
        finding = "ads_inspection_finding_seed_openers_damaged",
        findingVariant = {
            textKey = "ads_inspection_finding_seed_openers_tines_damaged",
            isApplicable = function(vehicle)
                local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
                local caps = spec ~= nil and spec.implementCapabilities or nil
                return caps ~= nil and caps.seeding ~= nil and caps.seeding.opener == "tine"
            end
        },
        draftMin = 0.10, draftMax = 0.45,
        sideMin = 0.12, sideMax = 0.45,
        speedMin = -0.08, speedMax = -0.40,
        stripStart = 0.25, stripMin = 0.15, stripMax = 0.45,
        skipPos = 0.30,
        combinedStart = 0.65, combinedMin = 0.50, combinedMax = 0.78,
        period = 1500, duration = 800
    })
    M.ConditionRegistry.SEED_ROW_UNITS_FAILURE = {
        applicability = "implementSeeder",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.45 } }
            },
            {
                id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = 0.05, max = 0.30 } }
            },
            {
                id = "IMPLEMENT_SIDE_PULL",
                startProgress = 0.15,
                curve = "linear",
                parameters = { value = { min = -0.10, max = -0.35 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.15,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.50 } },
                metadata = { mode = 1, period = 1900, duration = 450 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.55,
                curve = "linear",
                parameters = { value = { min = 0.45, max = 0.80 } },
                metadata = { mode = 2, pos = 0.70, period = 1500, duration = 750 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = { mode = 0, pos = 0.50, disableAi = true }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.20, additional = "ads_inspection_finding_seed_row_units_damaged" }
        }
    }
    M.ConditionRegistry.SEED_METER_FAILURE = {
        applicability = "seedMeter",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_SEED_USAGE_MODIFIER",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.85 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.20,
                curve = "linear",
                parameters = { value = { min = 0.12, max = 0.45 } },
                metadata = { mode = 1, period = 1700, duration = 450 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.60,
                curve = "linear",
                parameters = { value = { min = 0.45, max = 0.80 } },
                metadata = { mode = 2, pos = 0.45, period = 1400, duration = 750 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_meter_jammed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_seed_meter_damaged" }
        }
    }
    M.ConditionRegistry.SEED_MECHANICAL_METER_DRIVE_FAILURE = {
        applicability = "seedMechanicalMeterDrive",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.65 } },
                metadata = { mode = 1, period = 1500, duration = 550 }
            },
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.15,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.40 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_mechanical_meter_drive_broken_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.20, additional = "ads_inspection_finding_seed_mechanical_meter_drive_damaged" }
        }
    }
    M.ConditionRegistry.SEED_ELECTRIC_METER_DRIVE_FAILURE = {
        applicability = "seedElectricMeterDrive",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.40 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.15,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.45 } },
                metadata = { mode = 0, pos = 0.65 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.55,
                curve = "linear",
                parameters = { value = { min = 0.45, max = 0.80 } },
                metadata = { mode = 2, pos = 0.65, period = 1500, duration = 700 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_electric_meter_drive_failed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_seed_electric_meter_drive_damaged" }
        }
    }
    M.ConditionRegistry.SEED_HYDRAULIC_METER_DRIVE_FAILURE = {
        applicability = "seedHydraulicMeterDrive",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.45 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.15,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.55 } },
                metadata = { mode = 1, period = 1600, duration = 550 }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_LEAK_RATE",
                startProgress = 0.25,
                curve = "quadratic",
                parameters = { value = { min = 3.0, max = 18.0 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_hydraulic_meter_drive_failed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_seed_hydraulic_meter_drive_damaged" }
        }
    }
    M.ConditionRegistry.SEED_MECHANICAL_FAN_FAILURE = {
        applicability = "seedMechanicalFan",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_DRAFT_FORCE_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = 0.10, max = 0.40 } }
            },
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.40 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.20,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.55 } },
                metadata = { mode = 0, pos = 0.80 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.60,
                curve = "linear",
                parameters = { value = { min = 0.50, max = 0.85 } },
                metadata = { mode = 2, pos = 0.80, period = 1500, duration = 650 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_mechanical_fan_failed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.20, additional = "ads_inspection_finding_seed_mechanical_fan_damaged" }
        }
    }
    M.ConditionRegistry.SEED_HYDRAULIC_FAN_FAILURE = {
        applicability = "seedHydraulicFan",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.45 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.20,
                curve = "linear",
                parameters = { value = { min = 0.15, max = 0.55 } },
                metadata = { mode = 0, pos = 0.80 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.60,
                curve = "linear",
                parameters = { value = { min = 0.50, max = 0.85 } },
                metadata = { mode = 2, pos = 0.80, period = 1500, duration = 650 }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_LEAK_RATE",
                startProgress = 0.20,
                curve = "quadratic",
                parameters = { value = { min = 4.0, max = 22.0 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_hydraulic_fan_failed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.25, additional = "ads_inspection_finding_seed_hydraulic_fan_damaged" }
        }
    }
    M.ConditionRegistry.SEED_DISTRIBUTION_FAILURE = {
        applicability = "seedDistribution",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_SEED_USAGE_MODIFIER",
                startProgress = 0.00,
                curve = "linear",
                parameters = { value = { min = 0.10, max = 0.55 } }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.15,
                curve = "linear",
                parameters = { value = { min = 0.12, max = 0.45 } },
                metadata = { mode = 0, pos = 0.25 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 0.55,
                curve = "linear",
                parameters = { value = { min = 0.45, max = 0.80 } },
                metadata = { mode = 2, pos = 0.25, period = 1500, duration = 650 }
            },
            {
                id = "IMPLEMENT_WORK_AREA_SKIP",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "linear",
                parameters = { value = { min = 1.0, max = 1.0 } },
                metadata = {
                    mode = 0,
                    pos = 0.50,
                    message = "ads_breakdowns_seed_distribution_failed_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.20, additional = "ads_inspection_finding_seed_distribution_damaged" }
        }
    }

    -- A slow cylinder alone has no exterior finding. The later stage actually
    -- loses oil from the connected circuit, representing external seal leakage.
    local cylinderExternalLeakProgress = 0.20
    M.ConditionRegistry.IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE = {
        applicability = "implementHydraulicCylinders",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = -0.25, max = -0.80 } }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = { value = { min = -1.00, max = -1.00 } },
                metadata = {
                    message = "ads_breakdowns_hydraulic_cylinder_internal_leak_stage4_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_LEAK_RATE",
                startProgress = cylinderExternalLeakProgress,
                curve = "quadratic",
                parameters = { value = { min = 4.0, max = 25.0 } }
            }
        },
        indicators = {},
        inspection = {{startProgress = cylinderExternalLeakProgress,
            additional = "ads_inspection_finding_implement_cylinder_leak"}}
    }

    -- TODO(sound): Add a sharp pop at hose rupture and a spray hiss while the line remains pressurized.
    M.ConditionRegistry.IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {
        applicability = "implementHydraulicLines",
        description = "ads_log_repair_desc_generic",
        effects = {
            {
                id = "IMPLEMENT_HYDRAULIC_LEAK_RATE",
                startProgress = 0.00,
                curve = "quadratic",
                parameters = { value = { min = 3.0, max = 30.0 } }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_LEAK_RATE",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = { value = { min = 20.0, max = 20.0 } }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                startProgress = 0.25,
                curve = "quadratic",
                parameters = { value = { min = -0.10, max = -0.55 } }
            },
            {
                id = "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER",
                startProgress = 1.00,
                activationProgress = 1.00,
                curve = "quadratic",
                parameters = { value = { min = -1.00, max = -1.00 } },
                metadata = {
                    message = "ads_breakdowns_hydraulic_hose_burst_message",
                    reason = "BREAKDOWN",
                    disableAi = true
                }
            }
        },
        indicators = {},
        inspection = {
            { startProgress = 0.00, additional = "ads_inspection_finding_hydraulic_hoses_weeping" },
            { startProgress = 0.35, additional = "ads_inspection_finding_hydraulic_hoses_damaged" }
        }
    }
end

do
    local maxReduction = ADS_Config.COMPONENTS.IMPLEMENT_FRAME.CRACK_MAX_SPEED_REDUCTION
    M.ConditionRegistry.IMPLEMENT_FRAME_FAILURE = {
        applicability = "implementTillage",
        effects = {
            {
                id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER",
                startProgress = 0.0,
                curve = "quadratic",
                continuous = true,
                parameters = { value = { min = 0, max = -maxReduction } }
            }
        },
        inspection = {{ startProgress = 0.0, additional = "ads_inspection_finding_implement_frame_crack" }}
    }
end

-- A drive leak belongs to the same fault and repair as mechanical damage.
do
    local config = ADS_Config.COMPONENTS.HEADER
    local function hasGearbox(vehicle)
        local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) or nil
        return header ~= nil and (header.gearOilLiters or 0) > 0
    end

    local function headerFailure(finding, threshold, maxSpeedLoss, mechanism)
        local effect = maxSpeedLoss ~= nil and "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER" or "HEADER_WORK_FAILURE"
        return {
            applicability = "implementHeader",
            description = "ads_log_repair_desc_header_" .. (mechanism or finding),
            effects = {
                {id = effect, startProgress = 0, curve = "linear", continuous = true,
                    parameters = {value = {min = maxSpeedLoss and -0.10 or 0, max = maxSpeedLoss or 1}}},
                {id = "HEADER_STOP", startProgress = 1, activationProgress = 1,
                    parameters = {value = {min = 1, max = 1}}}
            },
            inspection = {{startProgress = threshold, additional = "ads_inspection_finding_header_" .. finding}}
        }
    end

    -- TODO(sound): Add a repeated mechanical knock while the damaged header drive turns under load.
    local drive = headerFailure("drive", 0.40, -0.50)
    drive.effects[3] = {id = "IMPLEMENT_GEAR_OIL_LEAK_RATE", startProgress = 0, continuous = true,
        curve = "linear", isApplicable = hasGearbox,
        parameters = {value = {min = config.DRIVE_LEAK_MIN_LPS, max = config.DRIVE_LEAK_MAX_LPS}}}
    drive.inspection[2] = {startProgress = 0.15, isApplicable = hasGearbox,
        additional = "ads_inspection_finding_header_leak"}
    drive.inspection[3] = {startProgress = 0.40, isApplicable = hasGearbox,
        additional = "ads_inspection_finding_header_drive_leak"}
    M.ConditionRegistry.HEADER_DRIVE_FAILURE = drive
    M.ConditionRegistry.HEADER_KNIFE_FAILURE = headerFailure("knife", 0)
    M.ConditionRegistry.HEADER_CORN_FAILURE = headerFailure("corn", 0.25)
    M.ConditionRegistry.HEADER_DISCS_FAILURE = headerFailure("discs", 0)
    M.ConditionRegistry.HEADER_BAR_FAILURE = headerFailure("discs", 0, nil, "bar")
    M.ConditionRegistry.HEADER_SAWS_FAILURE = headerFailure("discs", 0, nil, "saws")
    M.ConditionRegistry.HEADER_PICKUP_FAILURE = headerFailure("pickup", 0)
    M.ConditionRegistry.HEADER_FEED_FAILURE = headerFailure("feed", 0.25, -0.60)
end

do
    local function mowerFailure(name, threshold, loss, routeOnly)
        local speed = loss ~= nil
        local effects = {{
            id = speed and "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"
                or routeOnly and "MOWER_MERGER_FAILURE" or "MOWER_CUT_FAILURE",
            startProgress = 0, curve = "linear", continuous = true,
            parameters = {value = {min = speed and -0.10 or 0, max = loss or 1}}
        }}
        if not routeOnly then
            effects[2] = {id = "MOWER_STOP", startProgress = 1, activationProgress = 1,
                parameters = {value = {min = 1, max = 1}}}
        end
        return {
            applicability = "mower", description = "ads_log_repair_desc_mower_" .. name,
            effects = effects,
            inspection = {{startProgress = threshold, additional = "ads_inspection_finding_mower_" .. name}}
        }
    end
    local function hasGearOil(vehicle)
        local profile = ADS_Mowers ~= nil and ADS_Mowers.getProfile(vehicle) or nil
        return profile ~= nil and (profile.gearOilLiters or 0) > 0
    end
    local drive = mowerFailure("drive", 0.40, -0.50)
    local cfg = ADS_Config.COMPONENTS.HEADER
    drive.effects[3] = {id = "IMPLEMENT_GEAR_OIL_LEAK_RATE", startProgress = 0, continuous = true,
        curve = "linear", isApplicable = hasGearOil,
        parameters = {value = {min = cfg.DRIVE_LEAK_MIN_LPS, max = cfg.DRIVE_LEAK_MAX_LPS}}}
    drive.inspection[2] = {startProgress = 0.15, isApplicable = hasGearOil,
        additional = "ads_inspection_finding_mower_leak"}
    drive.inspection[3] = {startProgress = 0.40, isApplicable = hasGearOil,
        additional = "ads_inspection_finding_mower_drive_leak"}
    M.ConditionRegistry.MOWER_DRIVE_FAILURE = drive
    M.ConditionRegistry.MOWER_BAR_FAILURE = mowerFailure("bar", 0)
    M.ConditionRegistry.MOWER_KNIFE_FAILURE = mowerFailure("knife", 0)
    M.ConditionRegistry.MOWER_CONDITIONER_FAILURE = mowerFailure("conditioner", 0.25, -0.60)
    M.ConditionRegistry.MOWER_SUSPENSION_FAILURE = mowerFailure("suspension", 0, -0.50)
    M.ConditionRegistry.MOWER_MERGER_FAILURE = mowerFailure("merger", 0.25, nil, true)
    M.ConditionRegistry.IMPLEMENT_RUNNING_GEAR_FAILURE = {
        applicability = "implementRunningGear", description = "ads_log_repair_desc_implement_running_gear",
        effects = {{id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER", startProgress = 0, curve = "linear",
            continuous = true, parameters = {value = {min = -0.10, max = -0.50}}}},
        inspection = {{startProgress = 0, additional = "ads_inspection_finding_implement_running_gear"}}
    }
end

-- Legacy condition names remain readable without becoming duplicate registry
-- entries during pairs() iteration or validation.
setmetatable(M.ConditionRegistry, {
    __index = function(registry, conditionName)
        local canonicalName = CONDITION_NAME_ALIASES[string.upper(tostring(conditionName or ""))]
        return canonicalName ~= nil and rawget(registry, canonicalName) or nil
    end
})

local COMPONENT_FAILURE_IDS = {
    CYLINDER_PISTON_CRANKTRAIN_FAILURE = "cylinderPistonCranktrain",
    ENGINE_SEIZURE = "cylinderPistonCranktrain",
    CYLINDER_HEAD_VALVE_TRAIN_FAILURE = "cylinderHeadValveTrain",
    TURBOCHARGER_FAILURE = "turbocharger",
    ENGINE_OIL_PUMP_FAILURE = "engineOilPump",
    HIGH_PRESSURE_FUEL_PUMP_FAILURE = "highPressureFuelPump",
    INJECTOR_SET_FAILURE = "injectorSet",
    RADIATOR_FAILURE = "radiator",
    COOLANT_PUMP_FAILURE = "coolantPump",
    THERMOSTAT_FAILURE = "thermostat",
    COOLING_FAN_DRIVE_FAILURE = "coolingFanDrive",
    ALTERNATOR_FAILURE = "alternator",
    STARTER_MOTOR_FAILURE = "starterMotor",
    ENGINE_CONTROL_UNIT_FAILURE = "engineControlUnit",
    ENGINE_WIRING_HARNESS_FAILURE = "engineWiringHarness",
    DRY_CLUTCH_PACK_FAILURE = "dryClutchPack",
    POWERSHIFT_CLUTCH_PACK_FAILURE = "powershiftClutchPack",
    TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE = "torqueConverter",
    CVT_VARIATOR_FAILURE = "cvtVariator",
    MANUAL_GEAR_SET_FAILURE = "manualGearSet",
    POWERSHIFT_GEAR_SET_FAILURE = "powershiftGearSet",
    AUTOMATIC_GEAR_SET_FAILURE = "automaticGearSet",
    TRANSMISSION_HYDRAULIC_CONTROL_FAILURE = "transmissionHydraulicControl",
    DIFFERENTIAL_FINAL_DRIVE_FAILURE = "differentialFinalDrive",
    FINAL_REDUCTION_SET_FAILURE = "finalReductionSet",
    PTO_CLUTCH_FAILURE = "ptoClutch",
    PTO_DRIVE_SHAFT_FAILURE = "ptoDriveShaft",
    MAIN_HYDRAULIC_PUMP_FAILURE = "mainHydraulicPump",
    HYDRAULIC_VALVE_BLOCK_FAILURE = "hydraulicValveBlock",
    HYDRAULIC_HOSE_FAILURE = "hydraulicHoses",
    HITCH_LIFT_CYLINDERS_FAILURE = "hitchLiftCylinders",
    WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE = "workEquipmentHydraulicCylinders",
    WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE = "workEquipmentPinsBushings",
    THREE_POINT_HITCH_FAILURE = "threePointHitch",
    BRAKE_MECHANISMS_FAILURE = "brakeMechanisms",
    STEERING_MECHANISM_FAILURE = "steeringMechanism",
    FRONT_DRIVE_AXLE_FAILURE = "frontDriveAxle",
    TRACK_TENSIONER_MALFUNCTION = "trackTensioner",
    HARVEST_DRIVE_FAILURE = "harvestDrive",
    HARVEST_PROCESSING_SYSTEM_WEAR = "threshingSeparationUnit",
    UNLOADING_AUGER_MALFUNCTION = "unloadingAuger",
    FORAGE_CHOPPING_UNIT_FAILURE = "forageChoppingUnit",
    FORAGE_DISCHARGE_UNIT_FAILURE = "forageDischargeUnit",
    ROOT_CROP_CLEANING_UNIT_FAILURE = "rootCropCleaningUnit",
    VEGETABLE_HARVESTING_UNIT_FAILURE = "vegetableHarvestingUnit",
    UNLOADING_CONVEYOR_FAILURE = "unloadingConveyor",
    SUGARCANE_CHOPPING_UNIT_FAILURE = "sugarcaneChoppingUnit",
    VINE_SHAKING_UNIT_FAILURE = "vineShakingUnit",
    HOPPER_UNLOADING_MECHANISM_FAILURE = "hopperUnloadingMechanism",
    COTTON_PICKING_UNIT_FAILURE = "cottonPickingUnit",
    COTTON_PICKING_INTERNAL_FAILURE = "cottonPickingUnit",
    COTTON_MODULE_HANDLING_UNIT_FAILURE = "cottonModuleHandlingUnit",
    COTTON_MODULE_UNLOADING_MECHANISM_FAILURE = "cottonModuleHandlingUnit",
    PLOW_SHARES_FAILURE = "plowShares",
    SUBSOILER_SHANKS_FAILURE = "subsoilerShanks",
    CULTIVATOR_TINES_FAILURE = "cultivatorTines",
    HARROW_DISCS_FAILURE = "harrowDiscs",
    ROLLER_DRUMS_FAILURE = "rollerDrums",
    IMPLEMENT_TOOL_BEARINGS_FAILURE = "implementToolBearings",
    IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE = "implementHydraulicCylinders",
    IMPLEMENT_HYDRAULIC_HOSES_FAILURE = "implementHydraulicHoses",
    IMPLEMENT_FRAME_FAILURE = "implementFrame",
    HEADER_DRIVE_FAILURE = "headerDrive",
    HEADER_KNIFE_FAILURE = "headerKnife",
    HEADER_CORN_FAILURE = "headerCorn",
    HEADER_DISCS_FAILURE = "headerDiscs",
    HEADER_BAR_FAILURE = "headerBar",
    HEADER_SAWS_FAILURE = "headerSaws",
    HEADER_PICKUP_FAILURE = "headerPickup",
    HEADER_FEED_FAILURE = "headerFeed",
    MOWER_DRIVE_FAILURE = "mowerDrive", MOWER_BAR_FAILURE = "mowerBar",
    MOWER_KNIFE_FAILURE = "mowerKnife", MOWER_CONDITIONER_FAILURE = "mowerConditioner",
    MOWER_MERGER_FAILURE = "mowerMerger", MOWER_SUSPENSION_FAILURE = "mowerSuspension",
    IMPLEMENT_RUNNING_GEAR_FAILURE = "implementRunningGear",
    SEED_OPENERS_FAILURE = "seedOpeners",
    SEED_ROW_UNITS_FAILURE = "seedRowUnits",
    SEED_METER_FAILURE = "seedMeter",
    SEED_MECHANICAL_METER_DRIVE_FAILURE = "seedMechanicalMeterDrive",
    SEED_ELECTRIC_METER_DRIVE_FAILURE = "seedElectricMeterDrive",
    SEED_HYDRAULIC_METER_DRIVE_FAILURE = "seedHydraulicMeterDrive",
    SEED_MECHANICAL_FAN_FAILURE = "seedMechanicalFan",
    SEED_HYDRAULIC_FAN_FAILURE = "seedHydraulicFan",
    SEED_DISTRIBUTION_FAILURE = "seedDistribution",
    GLOW_PLUG_FAILURE = "glowPlugSet",
    INTAKE_AIR_HEATER_FAILURE = "intakeAirHeater"
}

local function markEffectsApplicable(effects, applicability)
    for _, effect in ipairs(effects or {}) do
        effect.applicability = applicability
    end
end

local function appendApplicableEntries(target, source, applicability)
    target = target or {}
    for _, entry in ipairs(source or {}) do
        local copy = ADS_Utils.deepCopy(entry)
        copy.applicability = applicability
        table.insert(target, copy)
    end
    return target
end

local function mergeTransmissionHydraulicFailure()
    local registry = M.ConditionRegistry
    local definition = registry.TRANSMISSION_HYDRAULIC_CONTROL_FAILURE
    local cvtDefinition = registry.TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT
    if definition == nil or cvtDefinition == nil then
        return
    end

    local steppedApplicability = ADS_Components ~= nil and ADS_Components.APPLICABILITY ~= nil
        and ADS_Components.APPLICABILITY.HYDRAULIC_STEPPED_TRANSMISSION
        or "hydraulicSteppedTransmission"
    local cvtApplicability = ADS_Components ~= nil and ADS_Components.APPLICABILITY ~= nil
        and ADS_Components.APPLICABILITY.CVT_TRANSMISSION
        or "cvtTransmission"
    markEffectsApplicable(definition.effects, steppedApplicability)
    for _, finding in ipairs(definition.inspection or {}) do
        finding.applicability = steppedApplicability
    end

    definition.effects = appendApplicableEntries(
        definition.effects,
        cvtDefinition.effects,
        cvtApplicability
    )
    definition.inspection = appendApplicableEntries(
        definition.inspection,
        cvtDefinition.inspection,
        cvtApplicability
    )

    registry.TRANSMISSION_HYDRAULIC_CONTROL_CVT_VARIANT = nil
end

local function initializeConditionDefinitions()
    mergeTransmissionHydraulicFailure()

    for _, definition in pairs(M.ConditionRegistry) do
        definition.kind = definition.kind or M.CONDITION_KINDS.COMPONENT
        if definition.kind == M.CONDITION_KINDS.COMPONENT then
            definition.trigger = definition.trigger or M.FAILURE_TRIGGERS.STRESS
        end
        definition.description = definition.description or "ads_log_repair_desc_generic"
        definition.effects = definition.effects or {}
        definition.indicators = definition.indicators or {}
        definition.inspection = definition.inspection or {}
        for _, effect in ipairs(definition.effects) do
            if M.EffectRegistry[effect.id] == nil then
                print(string.format(
                    "[ADS_VEHICLE_PERFORMANCE] Missing effect definition '%s'",
                    tostring(effect.id)
                ))
            end
            local message = effect.metadata ~= nil and effect.metadata.message or nil
            local messageStage = tonumber(message ~= nil and string.match(message, "_stage(%d+)_") or nil)
            if message ~= nil then
                effect.metadataProgress = tonumber(effect.metadataProgress)
                    or (messageStage ~= nil and math.clamp((messageStage - 1) / 4, 0, 1))
                    or effect.startProgress
            end
        end
    end

    for failureId, componentId in pairs(COMPONENT_FAILURE_IDS) do
        local definition = M.ConditionRegistry[failureId]
        if definition == nil then
            print(string.format(
                "[ADS_VEHICLE_PERFORMANCE] Missing component failure '%s' for component '%s'",
                failureId,
                componentId
            ))
        else
            definition.kind = M.CONDITION_KINDS.COMPONENT
            definition.componentId = componentId
            definition.progressMultiplier = 1.0
        end
    end
end

initializeConditionDefinitions()

-- Separate append-only ID spaces keep component failures fastest to type while
-- retaining globally unique IDs for effects and dynamic runtime conditions.
local BREAKDOWN_REGISTRY_NAMES = {
    "ENGINE_CONTROL_UNIT_FAILURE", "ENGINE_WIRING_HARNESS_FAILURE", "ALTERNATOR_FAILURE",
    "COOLANT_PUMP_FAILURE", "STARTER_MOTOR_FAILURE", "TURBOCHARGER_FAILURE",
    "ENGINE_OIL_PUMP_FAILURE", "CYLINDER_PISTON_CRANKTRAIN_FAILURE",
    "CYLINDER_HEAD_VALVE_TRAIN_FAILURE", "DRY_CLUTCH_PACK_FAILURE", "MANUAL_GEAR_SET_FAILURE",
    "TRANSMISSION_HYDRAULIC_CONTROL_FAILURE", "CVT_VARIATOR_FAILURE",
    "POWERSHIFT_CLUTCH_PACK_FAILURE", "TORQUE_CONVERTER_LOCKUP_CLUTCH_FAILURE", "POWERSHIFT_GEAR_SET_FAILURE",
    "AUTOMATIC_GEAR_SET_FAILURE", "DIFFERENTIAL_FINAL_DRIVE_FAILURE", "FINAL_REDUCTION_SET_FAILURE",
    "PTO_DRIVE_SHAFT_FAILURE", "CVT_ADDON_MALFUNCTION", "MAIN_HYDRAULIC_PUMP_FAILURE",
    "HYDRAULIC_VALVE_BLOCK_FAILURE", "THREE_POINT_HITCH_FAILURE", "BRAKE_MECHANISMS_FAILURE",
    "BEARING_WEAR", "FRONT_DRIVE_AXLE_FAILURE", "STEERING_MECHANISM_FAILURE",
    "TRACK_TENSIONER_MALFUNCTION", "THERMOSTAT_FAILURE", "RADIATOR_FAILURE",
    "COOLING_FAN_DRIVE_FAILURE", "HIGH_PRESSURE_FUEL_PUMP_FAILURE", "INJECTOR_SET_FAILURE",
    "FUEL_FILTER_CLOGGING", "FUEL_LINE_AIR_LEAK", "UNLOADING_AUGER_MALFUNCTION",
    "HITCH_LIFT_CYLINDERS_FAILURE", "PTO_CLUTCH_FAILURE", "HARVEST_PROCESSING_SYSTEM_WEAR",
    "ENGINE_SEIZURE", "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE",
    "WORK_EQUIPMENT_PINS_BUSHINGS_FAILURE", "HARVEST_DRIVE_FAILURE",
    "FORAGE_CHOPPING_UNIT_FAILURE", "FORAGE_DISCHARGE_UNIT_FAILURE",
    "ROOT_CROP_CLEANING_UNIT_FAILURE", "VEGETABLE_HARVESTING_UNIT_FAILURE", "UNLOADING_CONVEYOR_FAILURE",
    "SUGARCANE_CHOPPING_UNIT_FAILURE", "VINE_SHAKING_UNIT_FAILURE", "HOPPER_UNLOADING_MECHANISM_FAILURE", "COTTON_PICKING_UNIT_FAILURE", "COTTON_PICKING_INTERNAL_FAILURE",
    "COTTON_MODULE_HANDLING_UNIT_FAILURE", "COTTON_MODULE_UNLOADING_MECHANISM_FAILURE",
    "HYDRAULIC_HOSE_FAILURE", "PLOW_SHARES_FAILURE",
    "SUBSOILER_SHANKS_FAILURE", "CULTIVATOR_TINES_FAILURE",
    "HARROW_DISCS_FAILURE", "ROLLER_DRUMS_FAILURE",
    "IMPLEMENT_TOOL_BEARINGS_FAILURE",
    "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", "IMPLEMENT_HYDRAULIC_HOSES_FAILURE",
    "IMPLEMENT_FRAME_FAILURE", "SEED_OPENERS_FAILURE", "SEED_ROW_UNITS_FAILURE",
    "SEED_METER_FAILURE", "SEED_MECHANICAL_METER_DRIVE_FAILURE",
    "SEED_ELECTRIC_METER_DRIVE_FAILURE", "SEED_HYDRAULIC_METER_DRIVE_FAILURE",
    "SEED_MECHANICAL_FAN_FAILURE", "SEED_HYDRAULIC_FAN_FAILURE",
    "SEED_DISTRIBUTION_FAILURE", "GLOW_PLUG_FAILURE", "INTAKE_AIR_HEATER_FAILURE",
    "HEADER_DRIVE_FAILURE", "HEADER_KNIFE_FAILURE", "HEADER_CORN_FAILURE", "HEADER_DISCS_FAILURE",
    "HEADER_BAR_FAILURE", "HEADER_SAWS_FAILURE", "HEADER_PICKUP_FAILURE", "HEADER_FEED_FAILURE",
    "MOWER_DRIVE_FAILURE", "MOWER_BAR_FAILURE", "MOWER_KNIFE_FAILURE", "MOWER_CONDITIONER_FAILURE",
    "MOWER_MERGER_FAILURE", "MOWER_SUSPENSION_FAILURE", "IMPLEMENT_RUNNING_GEAR_FAILURE"
}

local RUNTIME_STATE_REGISTRY_NAMES = {
    "COLD_ENGINE", "DEAD_BATTERY", "VOLTAGE_SAG", "INSUFFICIENT_AIR_SUPPLY",
    "INSUFFICIENT_FUEL_SUPPLY", "OVERHEAT_PROTECTION", "MISSING_AIR_FILTER",
    "LOW_ENGINE_LUBRICATION", "LOW_HYDRAULIC_LUBRICATION",
    "BODY_PROTECTIVE_TREATMENT", "FIELD_TRANSMISSION_TUNING",
    "TRANSPORT_TRANSMISSION_TUNING", "ENGINE_POWER_FIRMWARE",
    "ENGINE_ECONOMY_FIRMWARE", "LIGHTS_UNDERVOLTAGE", "CAB_CLIMATE_UNDERVOLTAGE",
    "ECU_UNDERVOLTAGE", "FUEL_SOLENOID_UNDERVOLTAGE", "TCU_UNDERVOLTAGE",
    "VALVES_UNDERVOLTAGE", "STARTER_UNDERVOLTAGE",
    -- Append only: registry ids are part of the network protocol.
    "REVERSIBLE_COOLING_FAN", "ENGINE_WARMUP", "ANTI_THEFT_SYSTEM",
    "LOW_SEPARATE_HYDRAULIC_LUBRICATION", "SERVICE_AIR_KIT", "MOTOR_OIL_OVERFILL",
    "TRANSMISSION_OIL_OVERFILL", "SHARED_OIL_OVERFILL", "HYDRAULIC_AUTO_THROTTLE",
    "LOW_STARTING_VOLTAGE", "ENGINE_BLOCK_HEATER",
    "SERVICE_AIR_OUTLET_DISABLED", "HYDRAULIC_AUTO_THROTTLE_DISABLED",
    "LOW_ENGINE_OIL_PRESSURE"
}

local CONDITION_NAME_BY_REGISTRY_ID = {}
local function assignConditionRegistryIds(names, firstId)
    for index, conditionName in ipairs(names) do
        local definition = M.ConditionRegistry[conditionName]
        if definition ~= nil then
            definition.registryId = firstId + index - 1
            CONDITION_NAME_BY_REGISTRY_ID[definition.registryId] = conditionName
        end
    end
end

assignConditionRegistryIds(BREAKDOWN_REGISTRY_NAMES, 1)
assignConditionRegistryIds(RUNTIME_STATE_REGISTRY_NAMES, 201)

M.RUNTIME_STATE_DEFINITIONS = {}
for _, conditionName in ipairs(RUNTIME_STATE_REGISTRY_NAMES) do
    local definition = M.ConditionRegistry[conditionName]
    if definition ~= nil and definition.kind == M.CONDITION_KINDS.STATE
        and definition.state ~= nil and not definition.state.workshopOnly then
        table.insert(M.RUNTIME_STATE_DEFINITIONS, {
            id = conditionName,
            definition = definition,
            state = definition.state
        })
    end
end
for conditionName, definition in pairs(M.ConditionRegistry) do
    if definition.kind == M.CONDITION_KINDS.STATE and definition.state ~= nil and not definition.state.workshopOnly then
        local found = false
        for _, entry in ipairs(M.RUNTIME_STATE_DEFINITIONS) do
            if entry.id == conditionName then
                found = true
                break
            end
        end
        if not found then
            table.insert(M.RUNTIME_STATE_DEFINITIONS, {
                id = conditionName,
                definition = definition,
                state = definition.state
            })
        end
    end
end

function M.getConditionNameByRegistryId(registryId)
    return CONDITION_NAME_BY_REGISTRY_ID[tonumber(registryId)]
end

function M.getConditionDefinitionByNameOrId(conditionNameOrId)
    local conditionName = tonumber(conditionNameOrId) ~= nil
        and M.getConditionNameByRegistryId(conditionNameOrId)
        or normalizeConditionName(conditionNameOrId)
    return conditionName, M.ConditionRegistry[conditionName]
end

local EFFECT_POSITIONAL_PARAMETERS = {
    -- value=amount of smoke 0..1, color=0 stock..1 full profile color,
    -- lifespan=seconds, load=extra color share from throttle and pedal rise.
    EXHAUST_SMOKE_EFFECT = { "value", "color", "lifespan", "profile", "load" },
    ENGINE_HESITATION_CHANCE = { "value", "duration", "amplitude", "motorLoad" },
    DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT = { "value", "duration", "amplitude" },
    FINAL_DRIVE_TORQUE_INTERRUPTION_EFFECT = { "value", "duration", "amplitude" },
    -- value=ratio change, speed=km/h threshold, above=1 above / 0 below,
    -- span=km/h transition, maxSpeed=optional fraction, maxSpeedLimit=km/h cap.
    TRANSMISSION_RATIO_MODIFIER = { "value", "speed", "above", "span", "maxSpeed", "maxSpeedLimit" },
    -- value=chance per shift (>=1 refuses the shift), duration=delay in ms.
    TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT = { "value", "duration" },
    -- Implement effects: skip value=fraction 0..1, mode=0 strip | 1 bounce | 2 combined, pos=0..1, period/duration in ms.
    IMPLEMENT_WORK_AREA_SKIP = { "value", "mode", "pos", "period", "duration" },
    IMPLEMENT_SIDE_PULL = { "value", "maxRatio" }
}

local EFFECT_OPTIONAL_PARAMETERS = {
    EXHAUST_SMOKE_EFFECT = { color = true, lifespan = true, profile = true, load = true },
    IMPLEMENT_WORK_AREA_SKIP = { mode = true, pos = true, period = true, duration = true },
    IMPLEMENT_SIDE_PULL = { maxRatio = true }
}

function M.getEffectParameterSchema(effectName)
    effectName = normalizeEffectName(effectName)
    if M.EffectRegistry[effectName] == nil then
        return nil
    end

    local parameterNames = { value = true }
    local function collect(effectDefinitions)
        for _, effectDefinition in ipairs(effectDefinitions or {}) do
            if effectDefinition.id == effectName then
                for parameterName, _ in pairs(effectDefinition.parameters or {}) do
                    parameterNames[parameterName] = true
                end
            end
        end
    end

    for _, conditionDefinition in pairs(M.ConditionRegistry) do
        collect(conditionDefinition.effects)
    end
    local componentsById = ADS_Components ~= nil and ADS_Components.COMPONENTS_BY_ID or {}
    for _, componentDefinition in pairs(componentsById) do
        collect(componentDefinition.wearEffects)
    end

    local positional = {}
    local positionalNames = {}
    for _, parameterName in ipairs(EFFECT_POSITIONAL_PARAMETERS[effectName] or { "value" }) do
        table.insert(positional, parameterName)
        positionalNames[parameterName] = true
        parameterNames[parameterName] = true
    end
    local remainingNames = {}
    for parameterName, _ in pairs(parameterNames) do
        if not positionalNames[parameterName] then
            table.insert(remainingNames, parameterName)
        end
    end
    table.sort(remainingNames)
    for _, parameterName in ipairs(remainingNames) do
        table.insert(positional, parameterName)
    end

    local canonicalByLowerName = {}
    for parameterName, _ in pairs(parameterNames) do
        canonicalByLowerName[string.lower(parameterName)] = parameterName
    end
    return {
        parameterNames = parameterNames,
        canonicalByLowerName = canonicalByLowerName,
        positional = positional,
        optional = EFFECT_OPTIONAL_PARAMETERS[effectName] or {}
    }
end

-- ==========================================================
--               STATE BREAKDOWN SYNCHRONIZATION
-- ==========================================================

function M.checkLegacyThermalDamage(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    if (spec.year or 2020) < 2000 then
        local rawEngineTemp = AdvancedDamageSystem.sanitizeNumber(spec.rawEngineTemperature or spec.engineTemperature, 20, -80, 160)
        local engineFailedEffect = M.resolveEffect(vehicle, "ENGINE_FAILURE")
        if rawEngineTemp > 125 and not engineFailedEffect then
            if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, 3) then
                vehicle:addBreakdown('CYLINDER_PISTON_CRANKTRAIN_FAILURE')
            end
        end
    end
end

-- Debug telemetry for runtime states: observed progress rate per hour and the
-- current target. Read by the debug panel; never serialized or synced.
local function recordStateProgressDebug(spec, stateId, previousProgress, appliedProgress, targetProgress, dtSeconds)
    local debugTable = spec.stateProgressDebug
    if debugTable == nil then
        debugTable = {}
        spec.stateProgressDebug = debugTable
    end
    debugTable[stateId] = {
        ratePerHour = (appliedProgress - previousProgress) / math.max(tonumber(dtSeconds) or 0, 0.001) * 3600,
        targetProgress = targetProgress
    }
end

local function clearStateProgressDebug(spec, stateId)
    if spec.stateProgressDebug ~= nil then
        spec.stateProgressDebug[stateId] = nil
    end
end

function M.syncRuntimeStates(vehicle, dt, coldStartOnly)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    -- A non-zero depth here can only be a batch aborted by an error in an
    -- earlier update; without recovery its flags would never be flushed again.
    if (tonumber(spec.effectUpdateBatchDepth) or 0) > 0 then
        log_dbg("Recovering aborted effect update batch; depth:", spec.effectUpdateBatchDepth)
        spec.effectUpdateBatchDepth = 0
        spec.effectUpdateBatchResolvedChanged = false
        spec.effectUpdateBatchLifecycleChanged = false
    end

    local activeBreakdowns = vehicle:getActiveBreakdowns()
    local dtSeconds = math.max(
        (tonumber(dt) or tonumber(ADS_Config.SPECIALIZATION.UPDATE_DELAY) or 100) / 1000,
        0.001
    )
    local isADSExcluded = vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()
    local activationThreshold = math.clamp(
        tonumber(ADS_Config.RUNTIME_STATES.ACTIVATION_THRESHOLD) or 0.01,
        0.000001,
        1.0
    )
    local deactivationThreshold = math.clamp(
        tonumber(ADS_Config.RUNTIME_STATES.DEACTIVATION_THRESHOLD) or 0.001,
        0.0,
        activationThreshold
    )

    -- The snapshot can lag a key press. Protect the entire ADS crank, including
    -- the interval between catching and handing over to the native starter.
    local hardStart = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    local cranking = spec.isCranking == true or (hardStart ~= nil
        and (hardStart.status == "CRANKING" or hardStart.status == "PASSED"))
        or (MotorState ~= nil and vehicle.getMotorState ~= nil and vehicle:getMotorState() == MotorState.STARTING)

    M.beginEffectUpdateBatch(vehicle)

    for _, stateEntry in ipairs(M.RUNTIME_STATE_DEFINITIONS or {}) do
        local stateId = stateEntry.id
        local stateCfg = stateEntry.state

        if stateCfg ~= nil and (not coldStartOnly or stateId == "COLD_ENGINE") then
            local isApplicable = not isADSExcluded
                and (not stateCfg.beforeCrank or canAssessStarter(vehicle))
                and (stateCfg.isApplicable == nil or stateCfg.isApplicable(vehicle))
            local currentBreakdown = activeBreakdowns[stateId]
            local isActive = currentBreakdown ~= nil
            local currentProgress = isActive and math.clamp(tonumber(currentBreakdown.breakdownProgress) or 0.0, 0.0, 1.0) or 0.0

            if not isApplicable then
                -- Cancel pending starter activation as well as an active
                -- penalty so neither carries into a quick restart.
                if (isActive or stateCfg.beforeCrank) and spec.runtimeStateTimers ~= nil then
                    spec.runtimeStateTimers[stateId] = nil
                end
                if isActive then
                    vehicle:removeBreakdown(stateId)
                    if stateCfg.onDeactivate ~= nil then
                        stateCfg.onDeactivate(vehicle)
                    end
                end
                clearStateProgressDebug(spec, stateId)
            elseif not stateCfg.beforeCrank or not cranking then
                local targetProgress = 0.0
                local wantsActivate, sample
                if stateCfg.calculateProgress ~= nil then
                    -- Keep a sample local to this state. Overheat checks need the
                    -- actual temperature even when progress is held or smoothed.
                    if stateCfg.sample ~= nil then sample = stateCfg.sample(vehicle) end
                    targetProgress = stateCfg.calculateProgress(vehicle, dt, sample) or 0.0
                elseif stateCfg.getProgress ~= nil then
                    targetProgress = stateCfg.getProgress(vehicle, dt) or 0.0
                elseif stateCfg.checkActivate ~= nil then
                    -- Workshop equipment reports installation and progress together.
                    -- Keep a negative answer distinct from a check still pending.
                    local shouldAct, prog = stateCfg.checkActivate(vehicle, dt)
                    wantsActivate = shouldAct == true
                    if shouldAct then
                        targetProgress = prog or 1.0
                    end
                end
                targetProgress = math.clamp(tonumber(targetProgress) or 0.0, 0.0, 1.0)

                local nextProgress = targetProgress
                if stateCfg.smoothingRate ~= nil and isActive then
                    local rate = 0.0
                    if type(stateCfg.smoothingRate) == "table" then
                        if targetProgress > currentProgress then
                            rate = tonumber(stateCfg.smoothingRate.attack) or tonumber(stateCfg.smoothingRate.worsen) or 0.0
                        else
                            rate = tonumber(stateCfg.smoothingRate.release) or tonumber(stateCfg.smoothingRate.recover) or 0.0
                        end
                    elseif type(stateCfg.smoothingRate) == "number" then
                        rate = stateCfg.smoothingRate
                    end

                    if rate > 0 then
                        local maxDelta = rate * dtSeconds
                        if targetProgress > currentProgress then
                            nextProgress = math.min(targetProgress, currentProgress + maxDelta)
                        elseif targetProgress < currentProgress then
                            nextProgress = math.max(targetProgress, currentProgress - maxDelta)
                        end
                    end
                end
                nextProgress = math.clamp(nextProgress, 0.0, 1.0)

                if isActive then
                    local releaseThreshold = stateCfg.deactivationThreshold or deactivationThreshold
                    local canDeactivate = true
                    if stateCfg.checkDeactivate ~= nil then
                        canDeactivate = stateCfg.checkDeactivate(vehicle, dt, targetProgress, sample) == true
                    end

                    if nextProgress <= releaseThreshold and canDeactivate then
                        vehicle:removeBreakdown(stateId)
                        if spec.runtimeStateTimers ~= nil then
                            spec.runtimeStateTimers[stateId] = nil
                        end
                        if stateCfg.onDeactivate ~= nil then
                            stateCfg.onDeactivate(vehicle)
                        end
                        clearStateProgressDebug(spec, stateId)
                    else
                        if nextProgress <= releaseThreshold and not canDeactivate then
                            nextProgress = activationThreshold
                        end
                        recordStateProgressDebug(spec, stateId, currentProgress, nextProgress, targetProgress, dtSeconds)
                        vehicle:setBreakdownProgress(stateId, nextProgress)
                        if stateCfg.onUpdate ~= nil then
                            stateCfg.onUpdate(vehicle, dt, nextProgress)
                        end
                    end
                else
                    if wantsActivate == nil then
                        if stateCfg.checkActivate ~= nil then
                            -- Even a positive oil deficit below the general threshold counts.
                            wantsActivate = stateCfg.checkActivate(vehicle, dt, targetProgress, sample) == true
                        else
                            wantsActivate = nextProgress >= activationThreshold
                        end
                    end

                    if wantsActivate then
                        local delay = tonumber(stateCfg.activationDelay) or 0
                        local ready = true

                        if delay > 0 then
                            spec.runtimeStateTimers = spec.runtimeStateTimers or {}
                            local currentTimer = spec.runtimeStateTimers[stateId] or delay
                            currentTimer = math.max(currentTimer - (dt or 0), 0)
                            spec.runtimeStateTimers[stateId] = currentTimer
                            ready = currentTimer <= 0
                        end

                        if ready then
                            -- Explicit checkActivate states may start below the
                            -- activation threshold (e.g. overheat just above its limit).
                            local initProgress = nextProgress > 0.0 and nextProgress or 1.0
                            vehicle:addBreakdown(stateId, { breakdownProgress = initProgress })
                            recordStateProgressDebug(spec, stateId, initProgress, initProgress, targetProgress, dtSeconds)
                            if spec.runtimeStateTimers ~= nil then
                                spec.runtimeStateTimers[stateId] = nil
                            end
                            if stateCfg.onActivate ~= nil then
                                stateCfg.onActivate(vehicle, initProgress)
                            end
                        end
                    else
                        local shouldResetTimer = stateCfg.shouldResetActivationTimer == nil
                            or stateCfg.shouldResetActivationTimer(vehicle, dt) == true
                        if shouldResetTimer
                            and spec.runtimeStateTimers ~= nil
                            and spec.runtimeStateTimers[stateId] ~= nil then
                            spec.runtimeStateTimers[stateId] = nil
                        end
                    end
                end
            end
        end
    end

    M.endEffectUpdateBatch(vehicle, false, false)
    if not coldStartOnly then
        motorOilEffects.updateWarning(vehicle, spec, dt, isADSExcluded or cranking)
        M.checkLegacyThermalDamage(vehicle, dt)
    end
end

-- Compatibility entry point for integrations that explicitly request CVT Addon sync.
function M.syncCVTaddonBreakdown(vehicle)
    if not AdvancedDamageSystem.hasCVTAddon(vehicle) then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not vehicle.isServer then return end

    local breakdownId = 'CVT_ADDON_MALFUNCTION'
    local spec_CVTaddon = vehicle.spec_CVTaddon
    if spec_CVTaddon ~= nil then
        local shouldHaveBreakdown = spec_CVTaddon.CVTdamage > 60.0
        local breakdownProgress = math.clamp((spec_CVTaddon.CVTdamage - 60) / 40, 0, 1)

        if shouldHaveBreakdown and not vehicle:hasBreakdown(breakdownId) then
            vehicle:addBreakdown(breakdownId, { breakdownProgress = breakdownProgress })
        elseif not shouldHaveBreakdown and vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        elseif shouldHaveBreakdown and vehicle:hasBreakdown(breakdownId) then
            vehicle:setBreakdownProgress(breakdownId, breakdownProgress)
        end
    else
        if vehicle:hasBreakdown(breakdownId) then
            vehicle:removeBreakdown(breakdownId)
        end
    end
end

-- ==========================================================
--                    BREAKDOWN LIFECYCLE
-- ==========================================================

local function getConditionDefinition(conditionId)
    return M.ConditionRegistry[normalizeConditionName(conditionId)]
end

M.getConditionDefinition = getConditionDefinition

function M.isFailureRandomlyTriggerable(conditionReference)
    if conditionReference == nil then
        return false
    end
    local definition = type(conditionReference) == "table"
        and conditionReference
        or getConditionDefinition(conditionReference)
    return definition ~= nil
        and definition.kind == M.CONDITION_KINDS.COMPONENT
        and definition.trigger ~= M.FAILURE_TRIGGERS.CONDITION
end

function M.isComponentBreakdown(breakdownId)
    local definition = getConditionDefinition(breakdownId)
    return definition ~= nil and definition.kind == M.CONDITION_KINDS.COMPONENT
end

-- How a failed starter engagement sounds, as shares of failed attempts:
-- solenoid chatter or a stalled starter, free spin (slipping overrunning
-- clutch), the rest a pinion grinding on the flywheel ring gear.
M.STARTER_ENGAGEMENT_FAILURE_CLICK_SHARE = 0.60
M.STARTER_ENGAGEMENT_FAILURE_FREE_SPIN_SHARE = 0.25

-- Number of drivelineClunk sample variants (vehicle.drivelineClunk1..N).
M.DRIVELINE_CLUNK_VARIANTS = 3
-- A delayed engagement shorter than this (seconds) still bites softly: no clunk.
M.DRIVELINE_CLUNK_MIN_ENGAGEMENT_LAG = 0.15 -- seconds of engagement delay

-- A one-shot breakdown reaction (for example the engine seizure) must not ride
-- the state stream, because then it would replay when a savegame is loaded or
-- a client joins. The server plays it locally and broadcasts it as a transient
-- event instead.
local function playBreakdownSound(vehicle, soundId)
    if vehicle == nil or soundId == nil then
        return
    end
    if vehicle.isClient and ADS_Audio ~= nil then
        ADS_Audio.play(vehicle, soundId)
    end
    if vehicle.isServer and ADS_EffectSyncEvent ~= nil and ADS_EffectSyncEvent.send ~= nil then
        ADS_EffectSyncEvent.send(vehicle, "BREAKDOWN_SOUND", soundId)
    end
end

local function isBreakdownApplicable(vehicle, definition)
    if definition.componentId ~= nil
        and (ADS_Components == nil
            or not ADS_Components.hasComponent(vehicle, definition.componentId)) then
        return false
    end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
        and ADS_ImplementState.isSupportedFrontLoader(vehicle) and definition.applicability ~= "workEquipment" then
        return false
    end
    return M.isEntryApplicable(vehicle, definition)
        and (definition.kind ~= M.CONDITION_KINDS.STATE
            or M.isEntryApplicable(vehicle, definition.state))
end

local function getRandomBreakdownId(vehicle, activeBreakdowns, componentId)
    local candidates = {}
    for id, definition in pairs(M.ConditionRegistry) do
        -- Standalone legacy failures and telemetry-driven states have no
        -- installed component whose simulation can progress and repair them.
        if M.isFailureRandomlyTriggerable(definition)
            and definition.componentId ~= nil
            and (componentId == nil or definition.componentId == componentId)
            and activeBreakdowns[id] == nil
            and isBreakdownApplicable(vehicle, definition) then
            table.insert(candidates, id)
        end
    end
    if #candidates == 0 then
        return nil
    end
    table.sort(candidates)
    return candidates[math.random(1, #candidates)]
end

-- Server-side integration API: no ID selects an eligible random component
-- failure; an explicit name (including legacy aliases) or short registry ID
-- selects that condition. options.breakdownProgress is 0..1 (default 0);
-- isVisible and isSelectedForRepair retain their existing defaults. An optional
-- componentId limits random selection or must match an explicit failure owner.
-- Returns true, canonicalId on addition; false when nothing can be added.
-- Runtime states and condition-triggered failures require an explicit ID.
function M.addBreakdown(self, breakdownId, options)
    local spec, isImplement = getTargetAdsSpec(self)
    if spec == nil or not self.isServer or isTargetAdsExcluded(self, isImplement) then
        return false
    end

    options = type(options) == "table" and options or {}
    spec.activeBreakdowns = type(spec.activeBreakdowns) == "table" and spec.activeBreakdowns or {}

    local activeBreakdowns = M.getActiveBreakdowns(self)
    if breakdownId == nil then
        breakdownId = getRandomBreakdownId(self, activeBreakdowns, options.componentId)
        if breakdownId == nil then
            return false
        end
    end
    local registryEntry
    breakdownId, registryEntry = M.getConditionDefinitionByNameOrId(breakdownId)
    if registryEntry == nil then
        log_dbg("addBreakdown skipped: unknown breakdown id:", tostring(breakdownId))
        return false
    end
    if not isBreakdownApplicable(self, registryEntry)
        or (options.componentId ~= nil and registryEntry.componentId ~= nil
            and options.componentId ~= registryEntry.componentId) then
        return false
    end

    local activeBreakdownsCount = 0
    for activeId, breakdownData in pairs(activeBreakdowns) do
        if type(breakdownData) == "table" and M.isComponentBreakdown(activeId) then
            activeBreakdownsCount = activeBreakdownsCount + 1
        end
    end

    local isComponentBreakdown = registryEntry.kind == M.CONDITION_KINDS.COMPONENT
    if activeBreakdownsCount >= ADS_Config.BREAKDOWNS.CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE
        and isComponentBreakdown then
        return false
    end

    if M.hasBreakdown(self, breakdownId) then
        return false
    end

    if isComponentBreakdown and ADS_Components ~= nil
        and ADS_Components.recordMaintenanceFailure ~= nil then
        ADS_Components.recordMaintenanceFailure(self, options.componentId or registryEntry.componentId,
            breakdownId, options.operationWarning)
    end
    spec.activeBreakdowns[breakdownId] = {
        breakdownProgress = math.clamp(
            tonumber(options.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
            0.0,
            1.0
        ),
        isVisible = ADS_Utils.normalizeBoolValue(options.isVisible, false),
        isSelectedForRepair = ADS_Utils.normalizeBoolValue(options.isSelectedForRepair, true),
        componentId = options.componentId or registryEntry.componentId
    }

    commitResolvedEffectChanges(self, true, true)

    M.raiseDirty(self)
    if registryEntry.sound ~= nil then
        playBreakdownSound(self, registryEntry.sound)
    end
    return true, breakdownId
end

--- Transfer faults that already occurred. The random failure limit, failure
--- history and one-shot sound apply only when a breakdown first occurs.
function M.restoreComponentBreakdowns(vehicle, componentId, breakdowns)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil or not vehicle.isServer then
        return
    end
    spec.activeBreakdowns = type(spec.activeBreakdowns) == "table" and spec.activeBreakdowns or {}
    local restored = false
    local activeBreakdowns = spec.activeBreakdowns
    for id, breakdown in pairs(breakdowns) do
        local canonicalId, definition = M.getConditionDefinitionByNameOrId(id)
        if breakdown.componentId == componentId and definition ~= nil
            and definition.kind == M.CONDITION_KINDS.COMPONENT and definition.componentId == componentId then
            activeBreakdowns[canonicalId] = breakdown
            restored = true
        end
    end
    if restored then
        commitResolvedEffectChanges(vehicle, true, true)
        M.raiseDirty(vehicle)
    end
end

function M.removeBreakdown(self, ...)
    local spec = getTargetAdsSpec(self)
    if not spec or not spec.activeBreakdowns or next(spec.activeBreakdowns) == nil then
        return
    end

    local idsToRemove = {...}

    if #idsToRemove == 0 then
        spec.activeBreakdowns = {}
        spec.dieselPrime = nil
        commitResolvedEffectChanges(self, true, true)
        M.raiseDirty(self)
        return
    end

    local removedCount = 0
    for _, id in ipairs(idsToRemove) do
        id = normalizeConditionName(id)
        if spec.activeBreakdowns[id] then
            spec.activeBreakdowns[id] = nil
            if id == "FUEL_LINE_AIR_LEAK" then spec.dieselPrime = nil end
            removedCount = removedCount + 1
        end
    end

    if removedCount > 0 then
        commitResolvedEffectChanges(self, true, true)
        M.raiseDirty(self)
    else
    end
end

function M.hasBreakdown(self, breakdownId)
    local spec = getTargetAdsSpec(self)
    if not spec or not spec.activeBreakdowns or next(spec.activeBreakdowns) == nil then
        return false
    end

    if breakdownId == nil then
        for activeBreakdownId, _ in pairs(spec.activeBreakdowns) do
            if M.isComponentBreakdown(activeBreakdownId) then
                return true
            end
        end

        return false
    end

    return spec.activeBreakdowns[normalizeConditionName(breakdownId)] ~= nil
end

function M.hasEffect(self, effectId)
    local spec = getTargetAdsSpec(self)
    if spec == nil then
        return false
    end

    if effectId == nil then
        for registeredEffectId, _ in pairs(M.EffectRegistry) do
            if M.resolveEffect(self, registeredEffectId) ~= nil then
                return true
            end
        end
        return false
    end

    return M.resolveEffect(self, effectId) ~= nil
end

function M.setBreakdownProgress(self, breakdownId, breakdownProgress, immediate)
    breakdownId = normalizeConditionName(breakdownId)
    local breakdown = M.getActiveBreakdowns(self)[breakdownId]
    if breakdown == nil or not self.isServer then
        return false
    end

    local newProgress = math.clamp(
        tonumber(breakdownProgress) or breakdown.breakdownProgress or M.DEFAULTS.BREAKDOWN_PROGRESS,
        0.0,
        1.0
    )
    local oldProgress = math.clamp(
        tonumber(breakdown.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
        0.0,
        1.0
    )
    if math.abs(newProgress - oldProgress) < 0.000001
        and (breakdownId ~= "LOW_ENGINE_OIL_PRESSURE"
            or motorOilEffects.getPressureStage(oldProgress) == motorOilEffects.getPressureStage(newProgress)) then
        return false
    end

    breakdown.breakdownProgress = newProgress
    local definition = getConditionDefinition(breakdownId)
    local crossedThreshold = M.didCrossEffectThreshold(definition, oldProgress, newProgress)
    local resolvedChanged = M.didResolvedEffectBucketChange(
        self,
        definition,
        oldProgress,
        newProgress
    )
    commitResolvedEffectChanges(
        self,
        immediate == true or crossedThreshold or resolvedChanged,
        immediate == true or crossedThreshold
    )
    M.markDirty(self)
    return true
end

local function applyCurve(progress, curve)
    progress = math.clamp(tonumber(progress) or 0, 0, 1)
    if curve == "quadratic" then
        return progress * progress
    end
    return progress
end

local function getEffectStrength(breakdownProgress, startProgress, curve)
    startProgress = math.clamp(tonumber(startProgress) or 0.0, 0.0, 1.0)
    breakdownProgress = math.clamp(tonumber(breakdownProgress) or 0.0, 0.0, 1.0)
    if breakdownProgress < startProgress then
        return nil
    end
    if startProgress >= 1.0 then
        return applyCurve(breakdownProgress >= 1.0 and 1.0 or 0.0, curve)
    end
    return applyCurve((breakdownProgress - startProgress) / (1.0 - startProgress), curve)
end

local function quantizeSeverity(severity)
    severity = math.clamp(tonumber(severity) or 0.0, 0.0, 1.0)
    local step = math.clamp(
        tonumber(ADS_Config.BREAKDOWNS.EFFECT_SEVERITY_STEP) or 0.05,
        0.000001,
        1.0
    )
    if severity <= 0.0 or severity >= 1.0 then
        return severity
    end
    -- Effect strength is intentionally stable inside a bucket. Raw progress is
    -- still used below for activation and metadata thresholds.
    return math.clamp(math.floor(severity / step + 0.5) * step, 0.0, 1.0)
end

local function interpolateParameter(parameter, progress, vehicle)
    if type(parameter) == "function" then return parameter(vehicle, progress) end
    if type(parameter) ~= "table" then
        return parameter
    end
    local minimum = tonumber(parameter.min)
    local maximum = tonumber(parameter.max)
    if minimum == nil or maximum == nil then
        return parameter.min
    end
    return minimum + (maximum - minimum) * progress
end

local function getEffectSeverity(effectDefinition, progress)
    if effectDefinition.exclusiveStart and progress <= effectDefinition.startProgress then return nil end
    local severity = getEffectStrength(progress, effectDefinition.startProgress, effectDefinition.curve)
    -- Continuous effects bypass the normal 5% buckets. Use the same policy
    -- for resolution and cache invalidation.
    if severity == nil or effectDefinition.continuous == true then return severity end
    return quantizeSeverity(severity)
end

local function createCalculatedEffect(vehicle, effectDefinition, progress, source)
    if not M.isEntryApplicable(vehicle, effectDefinition) then
        return nil
    end

    local effectRule = M.EffectRegistry[effectDefinition.id]
    if effectRule == nil then
        return nil
    end

    local activationProgress = effectDefinition.activationProgress
    if activationProgress ~= nil and progress < activationProgress then
        return nil
    end

    local effectStrength = getEffectSeverity(effectDefinition, progress)
    if effectStrength == nil then
        return nil
    end

    -- Contributions keep the raw candidates so debugging does not lose inputs
    -- when a min/max policy selects only one of them.
    local effect = {
        id = effectDefinition.id,
        channel = effectDefinition.id,
        aggregation = effectRule.aggregation,
        kind = effectRule.kind,
        metadata = {},
        severity = effectStrength
    }
    local metadataProgress = tonumber(effectDefinition.metadataProgress)
    if metadataProgress == nil or progress >= metadataProgress then
        effect.metadata = ADS_Utils.deepCopy(effectDefinition.metadata or {})
    end
    for key, parameter in pairs(effectDefinition.parameters or {}) do
        local value = interpolateParameter(parameter, effectStrength, vehicle)
        if key == "value" then
            effect.value = value
        else
            effect.metadata[key] = value
        end
    end
    effect.value = effect.value or 0
    effect.contributions = {
        {
            source = ADS_Utils.deepCopy(source or {}),
            value = effect.value,
            severity = effectStrength,
            metadata = ADS_Utils.deepCopy(effect.metadata)
        }
    }
    effect.sources = source ~= nil and { ADS_Utils.deepCopy(source) } or {}
    effect.winnerContributionIndex = 1
    return effect
end

local function mergeEffectContributions(target, candidate)
    for _, contribution in ipairs(candidate.contributions or {}) do
        table.insert(target.contributions, ADS_Utils.deepCopy(contribution))
    end
    for _, source in ipairs(candidate.sources or {}) do
        table.insert(target.sources, ADS_Utils.deepCopy(source))
    end
end

local function aggregateEffect(aggregatedEffects, candidate)
    local effectId = candidate.id
    local effectRule = M.EffectRegistry[effectId]
    if effectRule == nil then
        return
    end

    local existing = aggregatedEffects[effectId]
    if existing == nil then
        aggregatedEffects[effectId] = candidate
        return
    end

    local strategy = effectRule.aggregation
    local candidateContributionIndex = #(existing.contributions or {}) + 1
    mergeEffectContributions(existing, candidate)
    local function adoptMetadata()
        existing.metadata = candidate.metadata
        existing.severity = candidate.severity
        existing.winnerContributionIndex = candidateContributionIndex
    end
    if strategy == M.EFFECT_AGGREGATIONS.SUM then
        if math.abs(candidate.value) > math.abs(existing.value) then
            adoptMetadata()
        end
        existing.value = existing.value + candidate.value
    elseif strategy == M.EFFECT_AGGREGATIONS.MULTIPLY then
        if math.abs(candidate.value - 1) > math.abs(existing.value - 1) then
            adoptMetadata()
        end
        existing.value = existing.value * candidate.value
    elseif strategy == M.EFFECT_AGGREGATIONS.MINIMUM then
        if candidate.value < existing.value then
            existing.value = candidate.value
            adoptMetadata()
        end
    elseif strategy == M.EFFECT_AGGREGATIONS.MAXIMUM then
        if candidate.value > existing.value then
            existing.value = candidate.value
            adoptMetadata()
        end
    elseif strategy == M.EFFECT_AGGREGATIONS.BOOLEAN_OR then
        local existingActive = existing.value ~= false and existing.value ~= 0
        local candidateActive = candidate.value ~= false and candidate.value ~= 0
        existing.value = existingActive or candidateActive
        if candidateActive and not existingActive then
            adoptMetadata()
        elseif candidateActive and effectId == "ENGINE_FAILURE" then
            local existingStarter = existing.metadata ~= nil and existing.metadata.starter == true
            local candidateStarter = candidate.metadata ~= nil and candidate.metadata.starter == true
            -- Keep the blocking cause and its message regardless of traversal order.
            local disableAi = (existing.metadata and existing.metadata.disableAi == true)
                or (candidate.metadata and candidate.metadata.disableAi == true)
            if existingStarter and not candidateStarter then adoptMetadata() end
            if existing.metadata then existing.metadata.disableAi = disableAi end
        end
    end
end

function M.getHarvestYieldLossLimit(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local profile = spec ~= nil and spec.adsVehicleCapabilities ~= nil
        and spec.adsVehicleCapabilities.harvestProfile or nil
    local config = ADS_Config.COMPONENTS.HARVEST
    if profile ~= nil and profile.id == "rootCrop" then return config.ROOT_CROP.MAX_YIELD_LOSS end
    if profile ~= nil and profile.id == "vegetable" then return config.VEGETABLE.MAX_YIELD_LOSS end
    if profile ~= nil and profile.id == "sugarcane" then return config.SUGARCANE.MAX_YIELD_LOSS end
    if profile ~= nil and profile.id == "vine" then return config.VINE_SHAKING.MAX_YIELD_LOSS end
    if profile ~= nil and profile.id == "cotton" then return config.COTTON_PICKING.MAX_YIELD_LOSS end
    return config.THRESHING.MAX_YIELD_LOSS
end

-- These channels already serve built-in booms. A mounted boom resolves them
-- from its own components and breakdowns.
M.FRONT_LOADER_EFFECTS = {
    HYDRAULIC_OIL_CONSUMPTION_MODIFIER = true,
    WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT = true,
    WORK_EQUIPMENT_HOLD_DRIFT_EFFECT = true,
    WORK_EQUIPMENT_BACKLASH_EFFECT = true,
    WORK_EQUIPMENT_STICKING_EFFECT = true,
    WORK_EQUIPMENT_SPEED_MODIFIER = true
}

-- The max aggregation already selected the dominant cause and its metadata.
-- Count only the strongest symptom of each part, keeping independent states
-- (such as low starter voltage) separate even when they have no component.
-- Durations remain for timed starts and diagnostic ratings only.
local function getCombinedCrankingSeconds(effect)
    if #effect.contributions < 2 then return effect.value end
    local strongest = effect.value
    local byComponent = {}
    local total = 0
    for _, part in ipairs(effect.contributions) do
        local cause = part.source.breakdownId
        local id = part.source.componentId or COMPONENT_FAILURE_IDS[cause]
        if cause == "LOW_STARTING_VOLTAGE" or cause == "STARTER_UNDERVOLTAGE" then
            id = "battery"
        end
        local previous = byComponent[id] or 0
        if part.value > previous then
            strongest = math.max(strongest, part.value)
            total = total + part.value - previous
            if id then byComponent[id] = part.value end
        end
    end
    local cfg = ADS_Config.COMPONENTS.HARD_START
    return strongest + math.min((total - strongest) * cfg.SECONDARY_SHARE, strongest * cfg.SECONDARY_CAP)
end

local function finalizeEffect(vehicle, effect, rule)
    if effect == nil or rule == nil then return effect end
    effect.rawValue = effect.id == "ENGINE_HARD_START_MODIFIER"
        and getCombinedCrankingSeconds(effect) or effect.value
    if effect.id == "ENGINE_FAILURE" and effect.metadata.starter then
        -- A terminal loss of compression still passes unburned fuel.
        -- Any concurrent terminal fuel/control fault makes the crank dry.
        for _, part in ipairs(effect.contributions) do
            local id = part.source.breakdownId
            if id == "CYLINDER_PISTON_CRANKTRAIN_FAILURE" or id == "CYLINDER_HEAD_VALVE_TRAIN_FAILURE" then
                effect.compressionFailed = true
            else
                effect.cutInjection = true
            end
        end
    end
    if rule.valueMode == M.EFFECT_VALUE_MODES.BOOLEAN then
        effect.value = effect.rawValue ~= false and effect.rawValue ~= nil and effect.rawValue ~= 0
        return effect
    end
    local value = tonumber(effect.rawValue) or 0.0
    local bounds = rule.valueBounds or {}
    local minimum, maximum = tonumber(bounds.min), tonumber(bounds.max)
    if effect.id == "ENGINE_SEIZURE_CHANCE" then
        local winner = effect.contributions[effect.winnerContributionIndex]
        if winner.source.breakdownId == "LOW_ENGINE_OIL_PRESSURE" then
            -- The physical mean tends to infinity at the pressure cutoff.
            -- Keep the finite bounds of the manual adjustment.
            maximum = nil
        end
    end
    if minimum ~= nil and maximum ~= nil then
        value = math.clamp(value, minimum, maximum)
    elseif minimum ~= nil then
        value = math.max(value, minimum)
    elseif maximum ~= nil then
        value = math.min(value, maximum)
    end
    if effect.id == "YIELD_REDUCTION_MODIFIER" then
        value = math.max(value, -M.getHarvestYieldLossLimit(vehicle))
    end
    effect.value = value
    return effect
end

-- Test Lab previews aggregate only the supplied conditions and optional
-- component wear, using normal applicability, quantization and value bounds.
function M.previewConditionEffects(vehicle, failures, componentId, resource)
    local effects = {}
    local function collect(entries, progress, ownerId, breakdownId)
        for _, entry in ipairs(entries or {}) do
            if entry.id ~= "EMPTY_EFFECT" then
                local candidate = createCalculatedEffect(vehicle, entry, progress,
                    {componentId = ownerId, breakdownId = breakdownId})
                if candidate ~= nil then aggregateEffect(effects, candidate) end
            end
        end
    end
    for id, progress in pairs(failures) do
        local definition = getConditionDefinition(id)
        if definition ~= nil then collect(definition.effects, progress, definition.componentId, id) end
    end
    local component = componentId ~= nil and ADS_Components.getComponentDefinition(componentId, vehicle) or nil
    if component ~= nil then collect(component.wearEffects, 1 - math.clamp(resource, 0, 1), componentId) end
    for id, effect in pairs(effects) do
        finalizeEffect(vehicle, effect, M.EffectRegistry[id])
    end
    return effects
end

function M.previewComponentEffects(vehicle, componentId, resource, failures)
    return M.previewConditionEffects(vehicle, failures, componentId, resource)
end

local function calculateResolvedEffect(vehicle, effectId)
    local aggregatedEffects = {}
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil or effectId == nil then
        return nil
    end

    for breakdownId, breakdown in pairs(spec.activeBreakdowns or {}) do
        if type(breakdown) == "table" then
            local definition = getConditionDefinition(breakdownId)
            if definition ~= nil then
                local breakdownProgress = math.clamp(
                    tonumber(breakdown.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
                    0.0,
                    1.0
                )
                for _, effectDefinition in ipairs(definition.effects or {}) do
                    if effectDefinition.id == effectId then
                        local candidate = createCalculatedEffect(
                            vehicle,
                            effectDefinition,
                            breakdownProgress,
                            {
                                kind = "breakdown",
                                breakdownId = breakdownId,
                                -- targetComponent redirects a vehicle-level
                                -- contribution to a named component.
                                componentId = effectDefinition.targetComponent
                                    or breakdown.componentId,
                                -- targetConsumer scopes the contribution to one
                                -- electrical consumer (ELECTRICAL.CONSUMERS).
                                consumerId = effectDefinition.targetConsumer
                            }
                        )
                        if candidate ~= nil then
                            aggregateEffect(aggregatedEffects, candidate)
                        end
                    end
                end
            end
        end
    end

    for componentId, state in pairs(spec.components or {}) do
        local componentDefinition = ADS_Components ~= nil
            and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(componentId)
            or nil
        if componentDefinition ~= nil then
            local wearProgress = 1.0 - math.clamp(
                tonumber(state.resource) or 1.0,
                0.0,
                1.0
            )
            for _, effectDefinition in ipairs(componentDefinition.wearEffects or {}) do
                if effectDefinition.id == effectId then
                    local candidate = createCalculatedEffect(
                        vehicle,
                        effectDefinition,
                        wearProgress,
                        {
                            kind = "wear",
                            -- targetComponent redirects a wear contribution to
                            -- another component, for example a failing part that
                            -- accelerates the wear of its assembly.
                            componentId = effectDefinition.targetComponent or componentId
                        }
                    )
                    if candidate ~= nil then
                        aggregateEffect(aggregatedEffects, candidate)
                    end
                end
            end
        end
    end

    local debugParameters = spec.debugEffects ~= nil and spec.debugEffects[effectId] or nil
    local effectRule = M.EffectRegistry[effectId]
    if type(debugParameters) == "table" and effectRule ~= nil then
        local debugValue = debugParameters.value
        if effectRule.valueMode == M.EFFECT_VALUE_MODES.BOOLEAN then
            debugValue = debugValue ~= 0
        end
        local metadata = ADS_Utils.deepCopy(debugParameters)
        metadata.value = nil
        aggregateEffect(aggregatedEffects, {
            id = effectId,
            channel = effectId,
            aggregation = effectRule.aggregation,
            kind = effectRule.kind,
            value = debugValue,
            severity = 1.0,
            metadata = metadata,
            contributions = {
                {
                    source = { kind = "debug" },
                    value = debugValue,
                    severity = 1.0,
                    metadata = ADS_Utils.deepCopy(metadata)
                }
            },
            sources = { { kind = "debug" } },
            winnerContributionIndex = 1
        })
    end

    -- Normal exhaust is a fallback, not a minimum severity: even a weak
    -- fault/debug source keeps its own complete parameters and color. It uses
    -- the regular effect lifecycle, so repairs return to ADS rather than native
    -- exhaust. Fuel eligibility stays in the renderer, including late consumers.
    if effectId == "EXHAUST_SMOKE_EFFECT" and vehicle.spec_motorized ~= nil
        and aggregatedEffects[effectId] == nil then
        local baseline = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.BASELINE
        local candidate = createCalculatedEffect(vehicle, {
            id = effectId,
            parameters = {
                value = baseline.INTENSITY,
                color = baseline.COLOR,
                lifespan = baseline.LIFESPAN,
                load = baseline.LOAD
            },
            metadata = {profile = baseline.PROFILE}
        }, 1, {kind = "baseline"})
        if candidate ~= nil then aggregateEffect(aggregatedEffects, candidate) end
    end

    return finalizeEffect(vehicle, aggregatedEffects[effectId], effectRule)
end

-- This additive channel includes the current (possibly still smoothing)
-- overfill. Keep every other source, even if the live sum was clamped.
function M.getBaseLubricationModifier(vehicle)
    local effect = calculateResolvedEffect(vehicle, "ENGINE_LUBRICATION_LEVEL_MODIFIER")
    local modifier = 0
    for _, entry in ipairs(effect and effect.contributions or {}) do
        if entry.source.breakdownId ~= "MOTOR_OIL_OVERFILL" then
            modifier = modifier + entry.value
        end
    end
    return modifier
end

function M.resolveEffect(vehicle, effectId, uncached)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil or effectId == nil or isTargetAdsExcluded(vehicle, isImplement) then return nil end

    effectId = normalizeEffectName(effectId)
    if isImplement and ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
        and ADS_ImplementState.isSupportedFrontLoader(vehicle) and not M.FRONT_LOADER_EFFECTS[effectId] then
        return nil
    end

    if uncached then return calculateResolvedEffect(vehicle, effectId) end

    spec.effectRevision = math.max(math.floor(tonumber(spec.effectRevision) or 0), 0)
    spec.resolvedEffectCache = type(spec.resolvedEffectCache) == "table"
        and spec.resolvedEffectCache
        or {}

    -- Load may change between pressure samples without changing effectRevision.
    local seizureLoad
    if effectId == "ENGINE_SEIZURE_CHANCE" then
        local pressureState = spec.activeBreakdowns and spec.activeBreakdowns.LOW_ENGINE_OIL_PRESSURE
        if pressureState ~= nil and motorOilEffects.getPressureStage(pressureState.breakdownProgress) == 2 then
            seizureLoad = motorOilEffects.getSeizureLoad(spec)
        end
    end
    local cached = spec.resolvedEffectCache[effectId]
    if cached ~= nil and cached.revision == spec.effectRevision and cached.seizureLoad == seizureLoad then
        return cached.effect ~= false and cached.effect or nil
    end

    local effect = calculateResolvedEffect(vehicle, effectId)
    spec.resolvedEffectCache[effectId] = {
        revision = spec.effectRevision,
        effect = effect or false,
        seizureLoad = seizureLoad
    }
    return effect
end

-- Resolves an effect for one component. Contributions without a componentId
-- apply globally, contributions whose componentId matches apply only to that
-- component. The contribution values are folded with the effect's own
-- aggregation strategy and clamped to its bounds, so a single effect ID can
-- drive several components independently through one cached resolution.
local function resolveEffectForSourceKey(vehicle, effectId, sourceKey, targetId)
    local effectName, effectRule = M.getEffectDefinition(effectId)
    if effectRule == nil then
        return 1.0
    end

    local effect = M.resolveEffect(vehicle, effectName)
    if effect == nil then
        return 1.0
    end

    local strategy = effectRule.aggregation
    local value = nil
    for _, contribution in ipairs(effect.contributions or {}) do
        local source = type(contribution.source) == "table" and contribution.source or nil
        local contributionTargetId = source ~= nil and source[sourceKey] or nil
        if contributionTargetId == nil or contributionTargetId == targetId then
            local contributionValue = tonumber(contribution.value)
            if contributionValue ~= nil then
                if value == nil then
                    value = contributionValue
                elseif strategy == M.EFFECT_AGGREGATIONS.MULTIPLY then
                    value = value * contributionValue
                elseif strategy == M.EFFECT_AGGREGATIONS.SUM then
                    value = value + contributionValue
                elseif strategy == M.EFFECT_AGGREGATIONS.MINIMUM then
                    value = math.min(value, contributionValue)
                elseif strategy == M.EFFECT_AGGREGATIONS.MAXIMUM then
                    value = math.max(value, contributionValue)
                end
            end
        end
    end

    if value == nil then
        return strategy == M.EFFECT_AGGREGATIONS.SUM and 0.0 or 1.0
    end

    local bounds = effectRule.valueBounds or {}
    local minimumValue = tonumber(bounds.min)
    local maximumValue = tonumber(bounds.max)
    if minimumValue ~= nil and maximumValue ~= nil then
        return math.clamp(value, minimumValue, maximumValue)
    elseif minimumValue ~= nil then
        return math.max(value, minimumValue)
    elseif maximumValue ~= nil then
        return math.min(value, maximumValue)
    end
    return value
end

function M.resolveEffectForComponent(vehicle, effectId, componentId)
    return resolveEffectForSourceKey(vehicle, effectId, "componentId", componentId)
end

-- Same as resolveEffectForComponent for electrical consumers: contributions
-- without a consumerId apply to every consumer, the others to their own one.
function M.resolveEffectForConsumer(vehicle, effectId, consumerId)
    return resolveEffectForSourceKey(vehicle, effectId, "consumerId", consumerId)
end

function M.getEffectRuntime(vehicle, effectId)
    local spec = getTargetAdsSpec(vehicle)
    if spec == nil or type(spec.effectRuntime) ~= "table" then
        return nil
    end
    effectId = normalizeEffectName(effectId)
    return spec.effectRuntime[effectId]
end

function M.isAlternatorChargeDropoutActive(vehicle)
    if vehicle == nil or not vehicle.isServer then
        return false
    end

    local runtime = M.getEffectRuntime(vehicle, "ALTERNATOR_CHARGE_DROPOUT_EFFECT")
    return runtime ~= nil and runtime.status == "DROPOUT"
end

function M.createEffectSnapshot(vehicle)
    local snapshot = {}
    for effectId, _ in pairs(M.EffectRegistry) do
        local effect = M.resolveEffect(vehicle, effectId)
        if effect ~= nil then
            snapshot[effectId] = {
                id = effect.id,
                channel = effect.channel,
                aggregation = effect.aggregation,
                kind = effect.kind,
                value = effect.value,
                rawValue = effect.rawValue,
                severity = effect.severity,
                metadata = ADS_Utils.deepCopy(effect.metadata or {}),
                -- Maintenance snapshots retain id/value for every effect and the
                -- maximum-speed tuning metadata needed by historical diagnostics.
                -- Runtime trace remains available through resolveEffect for debugging.
                winnerContributionIndex = effect.winnerContributionIndex
            }
        end
    end
    -- One recorded effect keeps both interruptions of a machine whose sowing
    -- or material delivery fails apart from its soil tools.
    local entry = snapshot.IMPLEMENT_WORK_AREA_SKIP
    if entry ~= nil then
        local isSeparate, soil, seed = M.getSeparateWorkInterruptions(vehicle)
        if isSeparate then
            local seedMetadata = seed ~= nil and seed.metadata or {}
            entry.value = soil ~= nil and soil.value or 0
            entry.metadata = ADS_Utils.deepCopy(soil ~= nil and soil.metadata or {})
            entry.metadata.seedValue = seed ~= nil and seed.value or 0
            entry.metadata.seedMode = seedMetadata.mode
            entry.metadata.seedPeriod = seedMetadata.period
            entry.metadata.seedDuration = seedMetadata.duration
        end
    end
    -- The lines and cylinders of a header may belong to different circuits.
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) or nil
    if header ~= nil then
        entry = snapshot.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER
        if entry ~= nil then
            entry.metadata.driveValue = ADS_Headers.getDriveModifier(vehicle, header)
            entry.metadata.cylinderValue = M.getImplementHydraulicSpeedModifier(vehicle)
        end
        entry = snapshot.IMPLEMENT_HYDRAULIC_LEAK_RATE
        if entry ~= nil then
            entry.metadata.ownRate = ADS_Consumables.getHeaderHydraulicLeakRate(vehicle,
                M.resolveEffect(vehicle, "IMPLEMENT_HYDRAULIC_LEAK_RATE"), true)
        end
    end
    return snapshot
end

-- Keep the console preview out of component calculations, workshop snapshots,
-- save data and the resolved effect cache, including across a lifecycle refresh.
local resolveRuntimeEffect
do
local function dieselCrankRequest(vehicle, spec, forecast)
    if not spec or spec.batterySoc == nil or not ADS_Electrical or not ADS_Electrical.getCrankSupply
        or (spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.isElectricVehicle)
        or vehicle:getIsADSExcluded() then return nil, false end
    local cold
    if forecast then
        -- Running clears COLD_ENGINE. A stop can precede its next refresh.
        -- Use the same temperature and residual preheat rule without writing it.
        local temp = spec.rawEngineTemperature or spec.engineTemperature
        if temp and temp > -90 then cold = M.ConditionRegistry.COLD_ENGINE.state.calculateProgress(vehicle) > 0 end
    end
    return ADS_DieselStart.getCrankRequest(vehicle, spec, cold)
end

resolveRuntimeEffect = function(vehicle, effectId)
    if effectId == "ENGINE_HARD_START_MODIFIER" then
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec and spec.starterTest and not vehicle:getIsADSExcluded() then return spec.starterTest end
        local request, diesel = dieselCrankRequest(vehicle, spec)
        if diesel then return request end
    end
    return M.resolveEffect(vehicle, effectId)
end

-- Only forecast admission, never roll a fault, consume stored preheat or
-- advance the shaft. Server acceptance still decides whether to crank.
function M.primeStarterAudio(vehicle)
    if not ADS_Utils.isLocalVehicleDriver(vehicle) then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.dieselStandby or spec.starterTest or spec.batterySoc == nil
        or not ADS_Audio or not ADS_Audio.primeDieselRunSound
        or not MotorState or not vehicle.getMotorState then return end
    local mode = vehicle:getMotorState()
    if mode ~= MotorState.OFF and mode ~= MotorState.IGNITION then return end
    local request = dieselCrankRequest(vehicle, spec, true)
    if not request or ADS_Electrical.areBatteryTerminalsDisconnected(vehicle) then return end
    local failure = M.resolveEffect(vehicle, "ENGINE_FAILURE")
    if failure and not (failure.metadata and failure.metadata.starter) then return end
    local blocked = M.resolveEffect(vehicle, "STARTER_FULL_FAILURE_EFFECT")
    if not (blocked and blocked.value) then ADS_Audio.primeDieselRunSound(vehicle) end
end
end

local function getEffectState(vehicle, effectId)
    local effect = resolveRuntimeEffect(vehicle, effectId)
    if effect == nil then
        return nil
    end

    local runtime = M.getEffectRuntime(vehicle, effectId) or {}
    local metadata = effect.metadata or {}
    -- Safety net: if an effect resolved without a lifecycle reconcile, reads
    -- still see the declared runtime defaults instead of nil.
    local effectDefinition = M.EffectRegistry[effect.id]
    local runtimeDefaults = effectDefinition ~= nil and effectDefinition.runtimeDefaults or {}
    local extraData = setmetatable({}, {
        __index = function(_, key)
            local runtimeValue = runtime[key]
            if runtimeValue ~= nil then
                return runtimeValue
            end
            local metadataValue = metadata[key]
            if metadataValue ~= nil then
                return metadataValue
            end
            return runtimeDefaults[key]
        end,
        __newindex = function(_, key, value)
            runtime[key] = value
        end
    })

    return {
        id = effect.id,
        value = effect.value,
        severity = effect.severity,
        contributions = effect.contributions,
        metadata = metadata,
        physical = effect.physical,
        coldOnly = effect.coldOnly,
        dieselRequest = effect.physical and effect or nil,
        extraData = extraData
    }
end

local function activateEffectRuntime(vehicle, effectId, handler)
    local effectDefinition = M.EffectRegistry[effectId]
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.effectRuntime[effectId] = ADS_Utils.deepCopy(effectDefinition.runtimeDefaults or {})
    if handler ~= nil and handler.apply ~= nil then
        handler.apply(vehicle, getEffectState(vehicle, effectId), handler)
    end
end

-- The live motor and the recorded readings share the limits of both scales.
function M.getEngineTorqueScale(effect)
    local performanceConfig = ADS_Config.VEHICLE_PERFORMANCE or {}
    return math.clamp(
        1.0 + (tonumber(effect ~= nil and effect.value) or 0.0),
        tonumber(performanceConfig.MOTOR_SCALE_MIN) or 0.2,
        tonumber(performanceConfig.MOTOR_SCALE_MAX) or 1.25
    )
end

function M.getEngineLimpScale(effect)
    if effect ~= nil and effect.value ~= nil then
        return math.clamp(1 + effect.value, 0.2, 1.0)
    end
    return 1.0
end

-- Share of the nominal power left by a recorded effect snapshot: the torque
-- losses and tuning, then the accelerator cap of the limp mode.
function M.estimateEnginePowerRatio(activeEffects)
    local effects = type(activeEffects) == "table" and activeEffects or {}
    local function getEffect(effectId)
        local effect = effects[effectId]
        return type(effect) == "table" and effect or nil
    end
    return M.getEngineTorqueScale(getEffect("ENGINE_TORQUE_MODIFIER"))
        * M.getEngineLimpScale(getEffect("ENGINE_LIMP_EFFECT"))
end

-- ENGINE_FAILURE also covers states that leave the engine itself intact, such
-- as a dead battery. Only a recorded breakdown means that the engine failed.
function M.hasEngineStoppingBreakdown(activeBreakdowns)
    for breakdownId, breakdown in pairs(activeBreakdowns or {}) do
        local condition = M.ConditionRegistry[breakdownId]
        local progress = type(breakdown) == "table"
            and tonumber(breakdown.breakdownProgress) or 0
        for _, effect in ipairs(condition ~= nil and condition.effects or {}) do
            if effect.id == "ENGINE_FAILURE"
                and progress >= (effect.activationProgress or effect.startProgress or 0) then
                return true
            end
        end
    end
    return false
end

local function getMotorPerformanceScale(vehicle)
    return M.getEngineTorqueScale(M.resolveEffect(vehicle, "ENGINE_TORQUE_MODIFIER"))
end

function M.refreshMotorPerformance(vehicle, force)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or vehicle.updateMotorProperties == nil then
        return false
    end

    -- Motorized is also used by scripted map equipment without motor physics.
    -- Do not cache a skipped refresh: a node may become available later.
    local motorized = vehicle.spec_motorized
    if motorized == nil or motorized.motor == nil
        or motorized.motorizedNode == nil or motorized.motorizedNode == 0 then
        return false
    end

    local scale = getMotorPerformanceScale(vehicle)
    local performanceConfig = ADS_Config.VEHICLE_PERFORMANCE or {}
    local step = math.clamp(
        tonumber(performanceConfig.MOTOR_SCALE_STEP) or 0.01,
        0.000001,
        1.0
    )
    local previousScale = tonumber(spec.lastAppliedMotorPerformanceScale)
    if force ~= true and previousScale ~= nil
        and math.abs(scale - previousScale) < step then
        return false
    end

    vehicle:updateMotorProperties()
    spec.lastAppliedMotorPerformanceScale = scale
    return true
end

local emptyEntries = {}
local function getProgressEffects(definition)
    -- Accept component definitions directly so both checks can use the same wear list.
    return definition and (definition.effects or definition.wearEffects) or emptyEntries
end

local function crossedProgressThreshold(threshold, oldProgress, newProgress, exclusive)
    threshold = tonumber(threshold)
    if exclusive and threshold ~= nil then
        return (oldProgress > threshold) ~= (newProgress > threshold)
    end
    return threshold ~= nil
        and ((oldProgress < threshold and newProgress >= threshold)
            or (oldProgress >= threshold and newProgress < threshold))
end

function M.didCrossEffectThreshold(definition, oldProgress, newProgress)
    for _, effect in ipairs(getProgressEffects(definition)) do
        -- Preserve the original ipairs boundary. Without an activation threshold,
        -- metadata can refresh the effect value without restarting its handlers.
        if effect.startProgress ~= nil then
            if crossedProgressThreshold(effect.startProgress, oldProgress, newProgress, effect.exclusiveStart) then
                return true
            end
            if effect.activationProgress ~= nil then
                if crossedProgressThreshold(effect.activationProgress, oldProgress, newProgress) then return true end
                if effect.metadataProgress ~= nil
                    and crossedProgressThreshold(effect.metadataProgress, oldProgress, newProgress) then return true end
            end
        end
    end
    for _, indicator in ipairs(definition and definition.indicators or emptyEntries) do
        if crossedProgressThreshold(indicator.startProgress, oldProgress, newProgress) then return true end
    end
    return false
end

local function getEffectResolutionState(effectDefinition, breakdownProgress)
    breakdownProgress = math.clamp(
        tonumber(breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
        0.0,
        1.0
    )
    local activationProgress = tonumber(effectDefinition.activationProgress)
    if activationProgress ~= nil and breakdownProgress < activationProgress then
        return false, nil, false
    end

    local severity = getEffectSeverity(effectDefinition, breakdownProgress)
    if severity == nil then
        return false, nil, false
    end

    local metadataProgress = tonumber(effectDefinition.metadataProgress)
    local hasMetadata = metadataProgress == nil or breakdownProgress >= metadataProgress
    return true, severity, hasMetadata
end

--- Returns whether resolved effects must be refreshed and whether the change
--- is discrete. Continuous severity moves with every wear step, so callers
--- must not treat it as a reason for an immediate component packet.
--- Smoke density and oil burn affect neither handlers nor motor performance.
--- Discard only their own cached values while wear changes continuously.
function M.didResolvedEffectBucketChange(vehicle, definition, oldProgress, newProgress)
    local continuousChanged = false
    for _, effectDefinition in ipairs(getProgressEffects(definition)) do
        -- Both progress values use the same live vehicle configuration.
        -- Recheck it on every comparison, independently of lifecycle thresholds.
        if M.isEntryApplicable(vehicle, effectDefinition) then
            local oldActive, oldSeverity, oldHasMetadata = getEffectResolutionState(effectDefinition, oldProgress)
            local newActive, newSeverity, newHasMetadata = getEffectResolutionState(effectDefinition, newProgress)
            if oldActive ~= newActive or oldHasMetadata ~= newHasMetadata then
                return true, true
            end
            if oldSeverity ~= newSeverity then
                if effectDefinition.continuous ~= true then
                    return true, true
                elseif effectDefinition.id == "EXHAUST_SMOKE_EFFECT"
                    or effectDefinition.id == "MOTOR_OIL_CONSUMPTION_MODIFIER" then
                    local spec = getTargetAdsSpec(vehicle)
                    if spec ~= nil and spec.resolvedEffectCache ~= nil then
                        spec.resolvedEffectCache[effectDefinition.id] = nil
                    end
                else
                    continuousChanged = true
                end
            end
        end
    end
    return continuousChanged, false
end

function M.getEffectChangeFlags(vehicle, previousBreakdowns, currentBreakdowns)
    previousBreakdowns = type(previousBreakdowns) == "table" and previousBreakdowns or {}
    currentBreakdowns = type(currentBreakdowns) == "table" and currentBreakdowns or {}

    local resolvedChanged = false
    local lifecycleChanged = false
    local visited = {}

    for breakdownId, currentState in pairs(currentBreakdowns) do
        visited[breakdownId] = true
        local previousState = previousBreakdowns[breakdownId]
        if type(currentState) ~= "table" or type(previousState) ~= "table" then
            resolvedChanged = true
            lifecycleChanged = true
        else
            local definition = getConditionDefinition(breakdownId)
            local oldProgress = math.clamp(
                tonumber(previousState.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
                0.0,
                1.0
            )
            local newProgress = math.clamp(
                tonumber(currentState.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
                0.0,
                1.0
            )
            if currentState.componentId ~= previousState.componentId then
                resolvedChanged = true
                lifecycleChanged = true
            elseif definition ~= nil then
                resolvedChanged = resolvedChanged
                    or M.didResolvedEffectBucketChange(vehicle, definition, oldProgress, newProgress)
                lifecycleChanged = lifecycleChanged
                    or M.didCrossEffectThreshold(definition, oldProgress, newProgress)
            elseif oldProgress ~= newProgress then
                resolvedChanged = true
                lifecycleChanged = true
            end
        end
    end

    for breakdownId, _ in pairs(previousBreakdowns) do
        if not visited[breakdownId] then
            resolvedChanged = true
            lifecycleChanged = true
        end
    end

    return resolvedChanged, lifecycleChanged
end

local function getEffectHandler(effectDefinition)
    if effectDefinition == nil
        or (effectDefinition.kind ~= M.EFFECT_KINDS.BEHAVIOR
            and effectDefinition.kind ~= M.EFFECT_KINDS.VALUE_AND_BEHAVIOR)
        or (effectDefinition.delivery ~= M.EFFECT_DELIVERY.HANDLER
            and effectDefinition.delivery ~= M.EFFECT_DELIVERY.VALUE_AND_HANDLER) then
        return nil
    end
    return effectDefinition.handler
end

function M.resetEffectRuntime(vehicle, effectId)
    local spec = getTargetAdsSpec(vehicle)
    effectId = normalizeEffectName(effectId)
    local effectDefinition = M.EffectRegistry[effectId]
    if spec == nil or effectDefinition == nil then
        return false
    end

    local handler = getEffectHandler(effectDefinition)
    if spec.effectRuntime ~= nil and spec.effectRuntime[effectId] ~= nil then
        if handler ~= nil and handler.remove ~= nil then
            handler.remove(vehicle, handler)
        end
        spec.effectRuntime[effectId] = nil
        return true
    end
    return false
end

function M.setDebugEffect(vehicle, effectName, parameters)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    effectName = normalizeEffectName(effectName)
    local effectRule = M.EffectRegistry[effectName]
    if spec == nil or not vehicle.isServer then
        return false, "server only"
    end
    if effectRule == nil or type(parameters) ~= "table" then
        return false, "unknown effect"
    end

    local value = tonumber(parameters.value)
    if value == nil then
        return false, "value is required"
    end
    local bounds = effectRule.valueBounds or {}
    if (tonumber(bounds.min) ~= nil and value < bounds.min)
        or (tonumber(bounds.max) ~= nil and value > bounds.max) then
        return false, string.format(
            "value %.6g is outside [%.6g, %.6g]",
            value,
            tonumber(bounds.min) or -math.huge,
            tonumber(bounds.max) or math.huge
        )
    end

    local normalized = {}
    for parameterName, parameterValue in pairs(parameters) do
        local numericValue = tonumber(parameterValue)
        if numericValue == nil then
            return false, string.format("parameter '%s' must be numeric", tostring(parameterName))
        end
        normalized[parameterName] = numericValue
    end

    spec.debugEffects = type(spec.debugEffects) == "table" and spec.debugEffects or {}
    if serializeDebugEffects({ [effectName] = spec.debugEffects[effectName] })
        == serializeDebugEffects({ [effectName] = normalized }) then
        return false, "unchanged"
    end

    -- A debug contribution can change the aggregate while a real contribution
    -- remains active, so force the handler through remove/apply as well.
    M.resetEffectRuntime(vehicle, effectName)
    spec.debugEffects[effectName] = normalized
    M.invalidateResolvedEffects(vehicle)
    if not isImplement and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    M.raiseDirty(vehicle)
    return true
end

function M.clearDebugEffects(vehicle)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    if spec == nil or not vehicle.isServer or type(spec.debugEffects) ~= "table"
        or next(spec.debugEffects) == nil then
        return false
    end

    for effectName, _ in pairs(spec.debugEffects) do
        M.resetEffectRuntime(vehicle, effectName)
    end
    spec.debugEffects = {}
    M.invalidateResolvedEffects(vehicle)
    if not isImplement and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    M.raiseDirty(vehicle)
    return true
end

function M.removeDebugEffect(vehicle, effectName)
    local spec, isImplement = getTargetAdsSpec(vehicle)
    effectName = normalizeEffectName(effectName)
    if spec == nil or not vehicle.isServer or type(spec.debugEffects) ~= "table"
        or spec.debugEffects[effectName] == nil then
        return false
    end

    M.resetEffectRuntime(vehicle, effectName)
    spec.debugEffects[effectName] = nil
    M.invalidateResolvedEffects(vehicle)
    if not isImplement and vehicle.reconcileEffectLifecycle ~= nil then
        vehicle:reconcileEffectLifecycle()
    end
    M.raiseDirty(vehicle)
    return true
end

function M.reconcileEffectLifecycle(self)
    local spec = self.spec_AdvancedDamageSystem
    if not spec then return end
    spec.neutralHitchRevision, spec.neutralCylinderRevision = nil, nil

    if self:getIsADSExcluded() then
        local previousRuntime = spec.effectRuntime or {}
        if spec.observedStarter ~= nil then
            M.cancelStarterCranking(self, spec.observedStarter.id, true)
        end

        for effectId, effectDefinition in pairs(M.EffectRegistry) do
            local handler = getEffectHandler(effectDefinition)
            if previousRuntime[effectId] ~= nil and handler ~= nil and handler.remove then
                handler.remove(self, handler)
            end
        end
        spec.effectRuntime = {}
        spec.coldCrankProgress, spec.dieselRunningHeat = nil, nil
        spec.crankSmokeProgress, spec.pendingCrankMs = nil, nil
        spec.dieselAfterStart, spec.remoteDieselStart, spec.dieselIdleBlendMs = nil, nil, nil

        M.refreshMotorPerformance(self, false)
        self:recalculateAndApplyIndicators()
        M.applyElectronicMaxSpeedLimit(self)
        return
    end

    local previousRuntime = spec.effectRuntime or {}
    local unknownBreakdownIds = {}

    for id, breakdown in pairs(self:getActiveBreakdowns()) do
        local registryEntry = getConditionDefinition(id)

        if registryEntry == nil then
            table.insert(unknownBreakdownIds, id)
        end
    end

    if #unknownBreakdownIds > 0 then
        for _, unknownId in ipairs(unknownBreakdownIds) do
            spec.activeBreakdowns[unknownId] = nil
        end
        M.invalidateResolvedEffects(self)
        M.raiseDirty(self)
    end

    for effectId, effectDefinition in pairs(M.EffectRegistry) do
        local handler = getEffectHandler(effectDefinition)
        local currentEffect = resolveRuntimeEffect(self, effectId)
        local isCurrentlyActive = currentEffect ~= nil
        local wasPreviouslyActive = previousRuntime[effectId] ~= nil

        if isCurrentlyActive then
            if not wasPreviouslyActive then
                activateEffectRuntime(self, effectId, handler)
            end

            -- A new no-crank fault can override a running attempt without
            -- changing the effect ID. Stop it before the next shaft update.
            if effectId == "ENGINE_FAILURE" and self.isServer then
                local crank = spec.effectRuntime.ENGINE_HARD_START_MODIFIER
                local blocked = not (currentEffect.metadata and currentEffect.metadata.starter)
                if blocked then M.cancelStarterCranking(self, "ENGINE_FAILURE") end
                -- A terminal fault may still permit rotation, but must veto
                -- free run-up and the pending native handoff as well.
                if crank and crank.status ~= "IDLE" and (blocked or crank.status == "PASSED"
                    or spec.physicalStarterReleased) then
                    if spec.physicalStarterReleased and spec.startButtonHeld then spec.starterStalled = true end
                    M.cancelStarterCranking(self, "ENGINE_HARD_START_MODIFIER", true)
                end
            end

            local runtime = spec.effectRuntime[effectId]
            local currentMessage = currentEffect.metadata ~= nil
                and currentEffect.metadata.message
                or nil
            local previousMessage = runtime ~= nil and runtime.lastNotificationMessage or nil
            if self.isClient and currentMessage ~= nil and currentMessage ~= previousMessage
                and not ADS_Utils.isHeadlessServer() then
                local rootVehicle = self.rootVehicle or self
                local hasEnteredPlayer = hasEnteredPlayerInVehicleChain(rootVehicle)

                if not hasEnteredPlayer then
                    spec.pendingSideNotifications = spec.pendingSideNotifications or {}
                    table.insert(spec.pendingSideNotifications, currentMessage)
                end
            end
            if runtime ~= nil then
                runtime.lastNotificationMessage = currentMessage
            end
        elseif wasPreviouslyActive then
            if handler ~= nil and handler.remove then
                handler.remove(self, handler)
            end
            spec.effectRuntime[effectId] = nil
        end
    end

    M.refreshMotorPerformance(self, false)
    self:recalculateAndApplyIndicators()
    M.applyElectronicMaxSpeedLimit(self)
end

function M.recalculateAndApplyIndicators(self)
    local spec = self.spec_AdvancedDamageSystem
    if not spec then return end

    if self:getIsADSExcluded() then
        if spec.activeIndicators == nil or next(spec.activeIndicators) ~= nil then
            spec.activeIndicators = {}
        end
        return
    end

    local activeBreakdowns = self:getActiveBreakdowns() or emptyEntries
    local oilLevelIndicator = motorOilEffects.getLevelIndicator(self)
    if oilLevelIndicator == nil and next(activeBreakdowns) == nil then
        if spec.activeIndicators == nil or next(spec.activeIndicators) ~= nil then
            spec.activeIndicators = {}
        end
        return
    end

    spec.activeIndicators = {}
    local aggregatedIndicatorData = {}
    local hasHarvestWarning, otherWarningColor
    if oilLevelIndicator ~= nil then
        aggregatedIndicatorData[oilLevelIndicator.id] = {
            color = oilLevelIndicator.color,
            switchOnConditions = {oilLevelIndicator.switchOn},
            switchOffConditions = {},
        }
    end

    for sourceId, breakdown in pairs(activeBreakdowns) do
        local registryEntry = getConditionDefinition(sourceId)
        if registryEntry then
            local breakdownProgress = math.clamp(
                tonumber(breakdown.breakdownProgress) or M.DEFAULTS.BREAKDOWN_PROGRESS,
                0.0,
                1.0
            )

            if registryEntry.indicators then
                for _, indicatorDef in ipairs(registryEntry.indicators) do
                    local isThresholdActive = breakdownProgress
                        >= (tonumber(indicatorDef.startProgress) or 0.0)
                    if isThresholdActive and M.isEntryApplicable(self, indicatorDef) then
                    local id = indicatorDef.id

                    if aggregatedIndicatorData[id] == nil then
                        aggregatedIndicatorData[id] = {
                            color = indicatorDef.color,
                            switchOnConditions = {},
                            switchOffConditions = {}
                        }
                    end

                    local currentData = aggregatedIndicatorData[id]

                    local newPriority = ADS_VehiclePerformance.COLOR_PRIORITY[indicatorDef.color] or 0
                    local existingPriority = ADS_VehiclePerformance.COLOR_PRIORITY[currentData.color] or 0

                    if newPriority > existingPriority then
                        currentData.color = indicatorDef.color
                    end

                    -- Preserve unrelated alarms when a dedicated lamp is red.
                    if id == db.WARNING then
                        if ADS_Config.HARVEST_PROCESSING_BY_FAULT[sourceId] or sourceId == "HARVEST_DRIVE_FAILURE" then
                            hasHarvestWarning = true
                        elseif newPriority > (M.COLOR_PRIORITY[otherWarningColor] or 0) then
                            otherWarningColor = indicatorDef.color
                        end
                    end

                    if id == db.BATTERY and registryEntry.kind == M.CONDITION_KINDS.COMPONENT then
                        currentData.breakdownSoundSeverity = math.max(currentData.breakdownSoundSeverity or 0, newPriority)
                    end

                    if indicatorDef.switchOn then
                        table.insert(currentData.switchOnConditions, indicatorDef.switchOn)
                    end
                    if indicatorDef.switchOff then
                        table.insert(currentData.switchOffConditions, indicatorDef.switchOff)
                    end
                    end
                end
            end
        end
    end

    for id, data in pairs(aggregatedIndicatorData) do
        local finalIndicator = {
            color = data.color,
            isActive = false,
            breakdownSoundSeverity = data.breakdownSoundSeverity,
        }

        if id == db.WARNING and hasHarvestWarning then
            finalIndicator.withoutHarvest = otherWarningColor or false
        end
        finalIndicator.switchOn = function(vehicle)
            for _, condition in ipairs(data.switchOnConditions) do
                local result = false
                if type(condition) == 'function' then
                    result = condition(vehicle)
                elseif type(condition) == 'boolean' then
                    result = condition
                end

                if result then
                    return true
                end
            end
            return false
        end

        finalIndicator.switchOff = function(vehicle)
            for _, condition in ipairs(data.switchOffConditions) do
                local result = false
                if type(condition) == 'function' then
                    result = condition(vehicle)
                elseif type(condition) == 'boolean' then
                    result = condition
                end

                if result then
                    return true
                end
            end
            return false
        end

        spec.activeIndicators[id] = finalIndicator
    end
end

function M.updateBreakdownSystems(self, dt)
    self:updateConditionLevel()
    M.refreshMotorPerformance(self, false)
    -- Fluid level may change while quality keeps the lubrication state unchanged.
    self:recalculateAndApplyIndicators()
end

-- ==========================================================
--              EFFECT RESPONSES AND NOTIFICATIONS
-- ==========================================================

do
    local cachedImplementEffectIds, cachedFrontLoaderEffectIds
    local FRONT_HOPPER_DELIVERY_COMPONENTS = {
        "seedMeter",
        "seedMechanicalMeterDrive",
        "seedElectricMeterDrive",
        "seedHydraulicMeterDrive",
        "seedMechanicalFan",
        "seedHydraulicFan"
    }
    local frontHopperDeliveryComponentIds = {}
    for _, componentId in ipairs(FRONT_HOPPER_DELIVERY_COMPONENTS) do
        frontHopperDeliveryComponentIds[componentId] = true
    end

    local function isFrontHopper(implement)
        local spec = implement ~= nil and implement.spec_AdvancedDamageSystemImplement or nil
        local capabilities = spec ~= nil and spec.implementCapabilities or nil
        local seeding = capabilities ~= nil and capabilities.seeding or nil
        return seeding ~= nil and seeding.isFrontHopper == true
    end

    function M.isFrontHopperDeliveryComponent(componentId)
        return frontHopperDeliveryComponentIds[componentId] == true
    end

    local function getContributionComponentId(contribution)
        local source = contribution and contribution.source
        if source == nil then return nil end
        if source.componentId ~= nil then return source.componentId end
        local condition = source.breakdownId ~= nil and getConditionDefinition(source.breakdownId) or nil
        return condition and condition.componentId
    end

    function M.getFrontHopperDeliveryComponentId(contribution)
        local componentId = getContributionComponentId(contribution)
        return M.isFrontHopperDeliveryComponent(componentId) and componentId or nil
    end

    -- The aggregate on a hopper may be dominated by a frame or packer fault.
    -- Returns its strongest delivery or its strongest mechanical contribution.
    function M.getFrontHopperEffect(effect, isDelivery)
        local best
        for _, part in ipairs(effect ~= nil and effect.contributions or {}) do
            if (M.getFrontHopperDeliveryComponentId(part) ~= nil) == isDelivery
                and (best == nil or math.abs(part.value) > math.abs(best.value)) then
                best = part
            end
        end
        return best
    end

    local function hasIdleSeedKit(implement)
        local spec = implement and implement.spec_AdvancedDamageSystemImplement
        local caps = spec and spec.implementCapabilities
        return caps and caps.seeding and caps.seeding.isCombined
            and not ADS_ImplementState.isCombinedSowingActive(implement)
    end

    -- The chassis and hydraulics serve both operations. The two sets of
    -- working parts can fail independently, even on the same effect channel.
    local function appliesToWorkArea(vehicle, componentId, isSowing)
        -- Finer places seed through the cultivator tines themselves.
        if componentId == "cultivatorTines"
            and vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities.seeding.usesTines then
            return true
        end
        local definition = ADS_Components.COMPONENTS_BY_ID[componentId]
        local assembly = definition and definition.assemblyId
        if assembly == "implementSeeding" then return isSowing end
        if assembly == "implementWorkingTools" then return not isSowing end
        return true
    end

    local function scopedWorkEffect(vehicle, effect, isSowing)
        if effect == nil or effect.contributions == nil then return effect end
        local key = isSowing and "combinedSowing" or "combinedSoil"
        if effect[key] ~= nil then return effect[key] or nil end
        -- Reuse the normal aggregation rules and winning metadata. The parent
        -- effect and both selections expire together on the next effect revision.
        local selected = {}
        for _, part in ipairs(effect.contributions) do
            if appliesToWorkArea(vehicle, getContributionComponentId(part), isSowing) then
                aggregateEffect(selected, {
                    id = effect.id, value = part.value, severity = part.severity, metadata = part.metadata,
                    contributions = {part}, winnerContributionIndex = 1
                })
            end
        end
        local result = finalizeEffect(vehicle, selected[effect.id], M.EffectRegistry[effect.id])
        effect[key] = result or false
        return result
    end

    function M.getCombinedWorkEffect(vehicle, effectId, isSowing)
        return scopedWorkEffect(vehicle, M.resolveEffect(vehicle, effectId), isSowing)
    end

    -- Whether sowing or delivery is interrupted apart from the soil tools,
    -- followed by the soil and the seed effect.
    function M.getSeparateWorkInterruptions(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        local caps = spec ~= nil and spec.implementCapabilities or nil
        local seeding = caps ~= nil and caps.seeding or nil
        if seeding == nil or not (seeding.isCombined or seeding.isFrontHopper) then return false end
        local effect = M.resolveEffect(vehicle, "IMPLEMENT_WORK_AREA_SKIP")
        if seeding.isFrontHopper then
            return true, M.getFrontHopperEffect(effect, false), M.getFrontHopperEffect(effect, true)
        end
        return true, scopedWorkEffect(vehicle, effect, false), scopedWorkEffect(vehicle, effect, true)
    end

    local function missingWorkComponent(vehicle, isSowing)
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        if spec.components == nil then return nil end
        for id, state in pairs(spec.components) do
            if state.installed == false and appliesToWorkArea(vehicle, id, isSowing) then return id end
        end
        return nil
    end

    function M.hasCombinedWorkBlock(vehicle, isSowing)
        return missingWorkComponent(vehicle, isSowing) ~= nil
    end

    local function getImplementResponse(implement, effect, field)
        if effect == nil or effect.metadata == nil then return nil end
        if hasIdleSeedKit(implement) then
            local soil = scopedWorkEffect(implement, effect, false)
            return soil and soil.metadata and soil.metadata[field]
        end
        if not isFrontHopper(implement) then return effect.metadata[field] end
        local contributions = effect.contributions
        local winner = contributions ~= nil and contributions[effect.winnerContributionIndex] or nil
        if M.getFrontHopperDeliveryComponentId(winner) == nil then
            return effect.metadata[field]
        end
        -- A delivery fault can share a channel with an independent mechanical fault.
        for _, contribution in ipairs(contributions) do
            local value = contribution.metadata ~= nil and contribution.metadata[field] or nil
            if value and M.getFrontHopperDeliveryComponentId(contribution) == nil then return value end
        end
        return nil
    end

    local function getImplementEffectIds(implement)
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
            and ADS_ImplementState.isSupportedFrontLoader(implement) then
            if cachedFrontLoaderEffectIds == nil then
                cachedFrontLoaderEffectIds = {}
                for effectId in pairs(M.FRONT_LOADER_EFFECTS) do
                    table.insert(cachedFrontLoaderEffectIds, effectId)
                end
                table.sort(cachedFrontLoaderEffectIds)
            end
            return cachedFrontLoaderEffectIds
        end
        if cachedImplementEffectIds ~= nil then
            return cachedImplementEffectIds
        end
        cachedImplementEffectIds = {}
        for effectId, definition in pairs(M.EffectRegistry or {}) do
            if definition ~= nil and definition.domain == "implement" then
                table.insert(cachedImplementEffectIds, effectId)
            end
        end
        table.sort(cachedImplementEffectIds)
        return cachedImplementEffectIds
    end

    local function isSupportedAttachedImplement(object)
        if object == nil or object.spec_AdvancedDamageSystemImplement == nil then
            return false
        end
        if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil then
            return ADS_ImplementState.isSupportedImplement(object)
        end
        return not (object.getIsADSExcluded ~= nil and object:getIsADSExcluded())
    end

    local function collectAttachedSupportedImplements(rootVehicle)
        local result, visited = {}, {}
        local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
            and ADS_ImplementState.getAttachedFrontLoader(rootVehicle) or nil
        local function visit(node)
            if node == nil or visited[node] then
                return
            end
            visited[node] = true
            if node ~= rootVehicle and (node == loader or isSupportedAttachedImplement(node)) then
                table.insert(result, node)
            end
            local attached = node.getAttachedImplements ~= nil and node:getAttachedImplements()
                or (node.spec_attacherJoints ~= nil and node.spec_attacherJoints.attachedImplements or nil)
            for _, entry in pairs(attached or {}) do
                if entry ~= nil and entry.object ~= nil then
                    visit(entry.object)
                end
            end
        end
        visit(rootVehicle)
        return result
    end

    local function stopAiOnVehicle(vehicle)
        local autoDriveActive = vehicle.ad ~= nil
            and vehicle.ad.stateModule ~= nil
            and vehicle.ad.stateModule.isActive ~= nil
            and vehicle.ad.stateModule:isActive()

        if autoDriveActive and vehicle.stopAutoDrive ~= nil then
            vehicle.ad.isStoppingWithError = true

            if vehicle.ad.stateModule.setLoopsDone ~= nil then
                vehicle.ad.stateModule:setLoopsDone(0)
            end

            vehicle:stopAutoDrive()
        end

        if vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() and vehicle.stopCurrentAIJob ~= nil then
            local msg = AIMessageErrorVehicleBroken ~= nil and AIMessageErrorVehicleBroken.new() or nil
            vehicle:stopCurrentAIJob(msg)
        end
    end

    local IMPLEMENT_ATTACH_BLOCK_COMPONENTS = {
        "implementFrame",
        "implementRunningGear"
    }
    local IMPLEMENT_HYDRAULIC_BLOCK_COMPONENTS = {
        "implementHydraulicCylinders",
        "implementHydraulicHoses"
    }
    local IMPLEMENT_WORK_BLOCK_COMPONENTS = {
        "headerDrive", "headerKnife", "headerCorn", "headerDiscs",
        "headerBar", "headerSaws", "headerPickup", "headerFeed",
        "plowShares",
        "subsoilerShanks",
        "cultivatorTines",
        "harrowDiscs",
        "rollerDrums",
        "implementToolBearings",
        "seedOpeners",
        "seedRowUnits",
        "seedMeter",
        "seedMechanicalMeterDrive",
        "seedElectricMeterDrive",
        "seedHydraulicMeterDrive",
        "seedMechanicalFan",
        "seedHydraulicFan",
        "seedDistribution"
    }

    local function findFirstDismantledInList(vehicle, componentIds, skipFrontHopperDelivery)
        if vehicle == nil or vehicle.spec_AdvancedDamageSystemImplement == nil
            or isTargetAdsExcluded(vehicle, true)
            or ADS_Components == nil or ADS_Components.getComponentState == nil then
            return nil
        end
        for _, componentId in ipairs(componentIds) do
            local state = ADS_Components.getComponentState(vehicle, componentId)
            if state ~= nil and state.installed == false
                and not (skipFrontHopperDelivery and M.isFrontHopperDeliveryComponent(componentId)) then
                return componentId
            end
        end
        return nil
    end

    function M.getMissingFrontHopperComponent(hopper)
        if not isFrontHopper(hopper) then return nil end
        return findFirstDismantledInList(hopper, FRONT_HOPPER_DELIVERY_COMPONENTS)
    end

    local function getComponentDisplayName(componentId)
        local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
            and ADS_Components.getComponentDefinition(componentId) or nil
        if g_i18n ~= nil and definition ~= nil and definition.name ~= nil then
            return g_i18n:getText(definition.name)
        end
        return tostring(componentId)
    end

    function M.stopFrontHopperWorker(drill, hopper, isFertilizer, componentId)
        local root = drill ~= nil and drill.getRootVehicle ~= nil and drill:getRootVehicle() or drill
        if root == nil or not root.isServer or not isFrontHopper(hopper)
            or not M.isFrontHopperDeliveryComponent(componentId) or root.getIsAIActive == nil
            or not root:getIsAIActive() or root.stopCurrentAIJob == nil then
            return false
        end
        local message = ADS_AIWorker ~= nil and ADS_AIWorker.createFrontHopperStopMessage(isFertilizer) or nil
        if message == nil and AIMessageErrorVehicleBroken ~= nil then
            message = AIMessageErrorVehicleBroken.new()
        end
        root:stopCurrentAIJob(message)
        return true
    end

    function M.notifyFrontHopperFailure(drill, hopper, isFertilizer, componentId)
        if ADS_Utils.isHeadlessServer() or drill == nil or not drill.isClient or not isFrontHopper(hopper)
            or not M.isFrontHopperDeliveryComponent(componentId)
            or g_i18n == nil or g_currentMission == nil
            or (AdvancedDamageSystem ~= nil and AdvancedDamageSystem.getWarningMessagesEnabled ~= nil
                and not AdvancedDamageSystem.getWarningMessagesEnabled("fault")) then
            return
        end
        local root = drill.getRootVehicle ~= nil and drill:getRootVehicle() or drill
        if root.getIsActiveForInput ~= nil then
            if not root:getIsActiveForInput(true) then return end
        elseif g_currentMission.controlledVehicle ~= root then
            return
        end
        ADS_Utils.showWarningKey("ads_symptom_delivery", 4000)
    end

    local function formatImplementDismantledWarning(textKey, componentId)
        if componentId == nil then return nil end
        local componentName = getComponentDisplayName(componentId)
        if g_i18n ~= nil then
            return string.format(g_i18n:getText(textKey), componentName)
        end
        return componentName
    end

    function M.getCombinedWorkWarning(implement, isSowing)
        local id = missingWorkComponent(implement, isSowing)
        return formatImplementDismantledWarning("ads_implement_work_missing_component", id), id
    end

    function M.getImplementDismantledAttachWarning(implement)
        local componentId = findFirstDismantledInList(implement, IMPLEMENT_ATTACH_BLOCK_COMPONENTS)
        if componentId ~= nil then
            return formatImplementDismantledWarning("ads_implement_attach_missing_component", componentId), componentId
        end
        return nil, nil
    end

    local function getMissingHydraulicControlComponent(implement)
        local componentId = findFirstDismantledInList(implement, IMPLEMENT_HYDRAULIC_BLOCK_COMPONENTS)
        -- Cylinders are checked first. Separate drive hoses still block
        -- harvesting through ADS_Headers.getDriveModifier.
        if componentId == "implementHydraulicHoses" and ADS_Headers ~= nil
            and ADS_Headers.hasSeparateCylinderCircuit(implement) then
            return nil
        end
        return componentId
    end

    function M.getImplementDismantledHydraulicWarning(implement)
        local componentId = getMissingHydraulicControlComponent(implement)
        if componentId ~= nil then
            return formatImplementDismantledWarning("ads_implement_hydraulic_missing_component", componentId), componentId
        end
        return nil, nil
    end

    function M.getImplementDismantledWorkWarning(implement)
        if implement and implement.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(implement) then
            local warning, id = ADS_Mowers.getBlockWarning(implement, false, true)
            if id then return warning, id end
            return nil, nil
        end
        local componentId = findFirstDismantledInList(implement, IMPLEMENT_WORK_BLOCK_COMPONENTS,
            isFrontHopper(implement))
        if componentId ~= nil then
            return formatImplementDismantledWarning("ads_implement_work_missing_component", componentId), componentId
        end
        return nil, nil
    end

    function M.getImplementDismantledBlockWarning(implement, hardwareOnly)
        if implement == nil or implement.spec_AdvancedDamageSystemImplement == nil
            or isTargetAdsExcluded(implement, true) then
            return nil, nil
        end
        local warning, componentId = M.getImplementDismantledAttachWarning(implement)
        if warning ~= nil then
            return warning, componentId
        end
        warning, componentId = M.getImplementDismantledHydraulicWarning(implement)
        if warning ~= nil then
            return warning, componentId
        end
        if hardwareOnly then return nil, nil end
        if implement.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(implement) then
            return M.getImplementDismantledWorkWarning(implement)
        end
        if hasIdleSeedKit(implement) then return M.getCombinedWorkWarning(implement, false) end
        warning, componentId = M.getImplementDismantledWorkWarning(implement)
        if warning ~= nil then
            return warning, componentId
        end
        local fallbackId = ADS_Components ~= nil and ADS_Components.getFirstDismantledComponent ~= nil
            and ADS_Components.getFirstDismantledComponent(implement) or nil
        if isFrontHopper(implement) and M.isFrontHopperDeliveryComponent(fallbackId) then
            fallbackId = nil
            local components = implement.spec_AdvancedDamageSystemImplement.components or {}
            for _, definition in ipairs(ADS_Components.ORDERED_COMPONENTS or {}) do
                local state = components[definition.id]
                if state ~= nil and state.installed == false and not M.isFrontHopperDeliveryComponent(definition.id) then
                    fallbackId = definition.id
                    break
                end
            end
        end
        if fallbackId ~= nil then
            return formatImplementDismantledWarning("ads_implement_work_missing_component", fallbackId), fallbackId
        end
        return nil, nil
    end

    function M.hasImplementDismantledAttachBlock(implement)
        return M.getImplementDismantledAttachWarning(implement) ~= nil
    end

    function M.hasImplementDismantledHydraulics(implement)
        return getMissingHydraulicControlComponent(implement) ~= nil
    end

    function M.hasImplementDismantledWorkBlock(implement)
        return M.getImplementDismantledWorkWarning(implement) ~= nil
    end

    -- Only active conditions and debug overrides can supply dynamic AI flags.
    -- Index static wear sources separately. The resolver still owns thresholds,
    -- interpolation, aggregation and exclusion checks.
    local wearCatalog, wearAiIds
    local function canDisableAi(definition)
        return (definition.metadata ~= nil and definition.metadata.disableAi)
            or (definition.parameters ~= nil and definition.parameters.disableAi ~= nil)
    end

    local function disablesAi(vehicle, id)
        -- Preserve the same domain as getImplementEffectIds, including the
        -- shared work-equipment effects of a mounted front loader.
        if vehicle.spec_AdvancedDamageSystemImplement ~= nil then
            if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedFrontLoader ~= nil
                and ADS_ImplementState.isSupportedFrontLoader(vehicle) then
                if not M.FRONT_LOADER_EFFECTS[id] then return false end
            elseif M.EffectRegistry[id] == nil or M.EffectRegistry[id].domain ~= "implement" then
                return false
            end
        end
        local effect = M.resolveEffect(vehicle, id)
        return getImplementResponse(vehicle, effect, "disableAi")
    end

    local function hasDisableAiEffect(vehicle, spec)
        if spec.activeBreakdowns ~= nil then
            for id, state in pairs(spec.activeBreakdowns) do
                local condition = type(state) == "table" and getConditionDefinition(id) or nil
                if condition ~= nil and condition.effects ~= nil then
                    for _, definition in ipairs(condition.effects) do
                        if canDisableAi(definition) and disablesAi(vehicle, definition.id) then return true end
                    end
                end
            end
        end
        if spec.debugEffects ~= nil then
            for id, params in pairs(spec.debugEffects) do
                if type(params) == "table" and params.disableAi and disablesAi(vehicle, id) then return true end
            end
        end
        local catalog = ADS_Components ~= nil and ADS_Components.COMPONENTS_BY_ID or nil
        if catalog ~= wearCatalog then
            wearCatalog, wearAiIds = catalog, {}
            for _, component in pairs(catalog or {}) do
                for _, definition in ipairs(component.wearEffects or {}) do
                    if canDisableAi(definition) then wearAiIds[definition.id] = true end
                end
            end
        end
        if wearAiIds ~= nil then
            for id in pairs(wearAiIds) do
                if disablesAi(vehicle, id) then return true end
            end
        end
        return false
    end

    local function isMowerMotionStalled(mower)
        local spec = mower.spec_AdvancedDamageSystemImplement
        if spec == nil then return false end
        -- A stopped actuator may never leave its end position. FS25 keeps
        -- the fold command set while waiting for the animation to finish.
        local fold = mower.spec_foldable
        local folding = fold and math.abs(fold.foldMoveDirection or 0) > 0.1
        local state = spec.operatingState
        if not folding and not (state and state.hasHydraulicMotion) then return false end
        return M.getImplementHydraulicSpeedModifier(mower) <= -1
    end

    local function isBlockedMowingJob(mower, root)
        if root == nil then return false end
        local stalled = isMowerMotionStalled(mower)
        if not stalled and not ADS_Mowers.isBlocked(mower) then return false end
        local ad = root.ad and root.ad.stateModule
        if ad and ad.isActive and ad:isActive() then return false end
        local running = mower.getIsTurnedOn and mower:getIsTurnedOn()
        -- A parked front mower can accompany a different field job. A jammed
        -- mower that has already been switched off still blocks a lowered pass.
        if mower ~= root and not running then
            -- A separate workshop order leaves other tools available to the worker.
            if mower.isUnderService ~= nil and mower:isUnderService() then return false end
            if not stalled then
                if mower.getIsUnfolded and not mower:getIsUnfolded() then return false end
                if not mower.getIsLowered or not mower:getIsLowered(false) then return false end
            end
        end
        return (root.getIsFieldWorkActive and root:getIsFieldWorkActive())
            or (root.getIsCpFieldWorkActive and root:getIsCpFieldWorkActive())
            or (running and root.getIsAIActive and root:getIsAIActive())
    end

    local function hasImplementDisableAiEffect(implement)
        local spec = implement.spec_AdvancedDamageSystemImplement
        if spec == nil or isTargetAdsExcluded(implement, true) then return false end
        if spec.implementCapabilities and spec.implementCapabilities.mower then
            local root = implement.getRootVehicle and implement:getRootVehicle()
            return isBlockedMowingJob(implement, root)
        end
        local profile = ADS_Headers ~= nil and ADS_Headers.getProfile(implement) or nil
        if profile ~= nil then
            if not ADS_Headers.isHarvestJob(implement) then return false end
            if ADS_Headers.isBlocked(implement, profile) then return true end
            -- A cylinder fault can prevent deployment. It does not prevent
            -- a pass with an already deployed, fixed-height header.
            local fold = implement.spec_foldable
            local required = fold ~= nil and fold.hasFoldingParts and fold.allowUnfoldingByAI
                and ((fold.turnOnFoldDirection > 0 and fold.foldAnimTime > 0)
                    or (fold.turnOnFoldDirection <= 0 and fold.foldAnimTime < 1))
            return required == true and M.getImplementHydraulicSpeedModifier(implement) <= -1
        end
        if isFrontHopper(implement) then
            for componentId, state in pairs(spec.components or {}) do
                if state.installed == false and not M.isFrontHopperDeliveryComponent(componentId) then return true end
            end
        elseif hasIdleSeedKit(implement) then
            if M.hasCombinedWorkBlock(implement, false) then return true end
        elseif ADS_Components ~= nil and ADS_Components.hasDismantledComponent ~= nil
            and ADS_Components.hasDismantledComponent(implement) then
            return true
        end
        return hasDisableAiEffect(implement, spec)
    end

    function M.syncDisableAiWorkers(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec == nil or not vehicle.isServer then
            return
        end

        if spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.mower then
            local blockedJob = isBlockedMowingJob(vehicle, vehicle)
            ADS_Mowers.stopBlockedWork(vehicle)
            if blockedJob then
                stopAiOnVehicle(vehicle)
                return
            end
        end
        local isAiActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive()
        local autoDriveActive = vehicle.ad ~= nil
            and vehicle.ad.stateModule ~= nil
            and vehicle.ad.stateModule.isActive ~= nil
            and vehicle.ad.stateModule:isActive()
        if not isAiActive and not autoDriveActive then
            return
        end

        if hasDisableAiEffect(vehicle, spec) then
            stopAiOnVehicle(vehicle)
            return
        end

        for _, implement in ipairs(collectAttachedSupportedImplements(vehicle)) do
            if hasImplementDisableAiEffect(implement) then
                stopAiOnVehicle(vehicle)
                return
            end
        end
    end

    function M.syncDisableAiWorkersForImplement(implement)
        if implement == nil or not implement.isServer or isTargetAdsExcluded(implement, true) then
            return
        end
        local stopJob = hasImplementDisableAiEffect(implement)
        if ADS_Headers ~= nil and ADS_Headers.getProfile(implement) ~= nil then
            ADS_Headers.stopBlockedWork(implement)
        elseif implement.spec_mower and ADS_Mowers then
            ADS_Mowers.stopBlockedWork(implement)
        end
        if not stopJob then return end
        local root = implement.getRootVehicle ~= nil and implement:getRootVehicle() or nil
        if root ~= nil and root ~= implement then
            stopAiOnVehicle(root)
        end
    end

    function M.getImplementWarningMessage(vehicle, faultsEnabled, restrictionsEnabled)
        faultsEnabled = faultsEnabled ~= false
        restrictionsEnabled = restrictionsEnabled ~= false
        if vehicle == nil or (not faultsEnabled and not restrictionsEnabled) then
            return nil, nil
        end
        local mergerWarning
        if vehicle.spec_mower and ADS_Mowers then
            local warning, key = ADS_Mowers.getWorkingWarning(vehicle, faultsEnabled, restrictionsEnabled)
            if warning and key ~= "mowerMergerMissing" then return key, warning end
            mergerWarning = warning
        end
        for _, implement in ipairs(collectAttachedSupportedImplements(vehicle)) do
            local mower = implement.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(implement)
            if mower then
                local warning, key = ADS_Mowers.getWorkingWarning(implement, faultsEnabled, restrictionsEnabled)
                if warning and key ~= "mowerMergerMissing" then return key, warning end
                mergerWarning = mergerWarning or warning
            end
            local header = ADS_Headers ~= nil and ADS_Headers.getProfile(implement) or nil
            if header ~= nil then
                local warning = ADS_Headers.getWorkingWarning(implement, vehicle, faultsEnabled, restrictionsEnabled)
                if warning ~= nil then return "headerStopped", warning end
            else
                if restrictionsEnabled then
                    local dismantledWarning, dismantledComponentId = M.getImplementDismantledBlockWarning(implement, mower ~= nil)
                    if dismantledWarning ~= nil then
                        return "dismantled:" .. tostring(dismantledComponentId or "component"), dismantledWarning
                    end
                end
                if faultsEnabled then
                    for _, effectId in ipairs(getImplementEffectIds(implement)) do
                        local message = getImplementResponse(implement, M.resolveEffect(implement, effectId), "message")
                        if message ~= nil then return message, nil end
                    end
                end
            end
        end
        if mergerWarning then return "mowerMergerMissing", mergerWarning end
        return nil, nil
    end

    local function showFaultNotice(displayName, messageKey)
        if ADS_Utils.isHeadlessServer() then return end
        local text = g_i18n ~= nil and g_i18n:getText(messageKey) or tostring(messageKey)
        local icon = messageKey == "ads_breakdowns_hydraulic_hose_burst_message" and "hose" or "warning"
        if ADS_Hud ~= nil and ADS_Hud.showSideNotice ~= nil
            and ADS_Hud.showSideNotice(displayName, text, "warning", icon) then
            return
        end
        if g_currentMission.hud.addSideNotification then
            g_currentMission.hud:addSideNotification(M.COLORS.WARNING, displayName .. ": " .. text)
        end
    end

    function M.syncImplementNotifications(implement, suppressInitial)
        if ADS_Utils.isHeadlessServer() then return end
        local spec = implement ~= nil and implement.spec_AdvancedDamageSystemImplement or nil
        if spec == nil then
            return
        end

        if isTargetAdsExcluded(implement, true) then
            spec.lastImplementNotificationMessages = {}
            spec.pendingSideNotifications = {}
            return
        end

        spec.lastImplementNotificationMessages = spec.lastImplementNotificationMessages or {}
        for _, effectId in ipairs(getImplementEffectIds(implement)) do
            local currentMessage = getImplementResponse(implement, M.resolveEffect(implement, effectId), "message")
            local previousMessage = spec.lastImplementNotificationMessages[effectId]

            if not suppressInitial and implement.isClient and currentMessage ~= nil and currentMessage ~= previousMessage then
                local rootVehicle = (implement.getRootVehicle ~= nil and implement:getRootVehicle()) or implement
                if not hasEnteredPlayerInVehicleChain(rootVehicle) then
                    spec.pendingSideNotifications = spec.pendingSideNotifications or {}
                    table.insert(spec.pendingSideNotifications, currentMessage)
                end
            end
            spec.lastImplementNotificationMessages[effectId] = currentMessage
        end

        if not suppressInitial and implement.isClient
            and spec.pendingSideNotifications ~= nil and next(spec.pendingSideNotifications) ~= nil then
            if (AdvancedDamageSystem == nil or AdvancedDamageSystem.getWarningMessagesEnabled == nil
                    or AdvancedDamageSystem.getWarningMessagesEnabled())
                and g_currentMission ~= nil and g_currentMission.hud ~= nil
                and (implement.getOwnerFarmId == nil or implement:getOwnerFarmId() == g_currentMission:getFarmId()) then
                local displayName = (implement.getFullName ~= nil and implement:getFullName())
                    or (implement.getName ~= nil and implement:getName())
                    or tostring(implement.name or "Implement")
                for _, messageKey in ipairs(spec.pendingSideNotifications) do
                    showFaultNotice(displayName, messageKey)
                end
            end
            spec.pendingSideNotifications = {}
        end
    end

    function M.syncSideNotifications(vehicle)
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec == nil or not vehicle.isClient then
            return
        end

        if not AdvancedDamageSystem.getWarningMessagesEnabled() then
            return
        end

        for _, implement in ipairs(collectAttachedSupportedImplements(vehicle)) do
            M.syncImplementNotifications(implement, false)
        end

        if spec.pendingSideNotifications == nil or next(spec.pendingSideNotifications) == nil then
            return
        end

        if vehicle:getOwnerFarmId() ~= g_currentMission:getFarmId() or g_currentMission.hud == nil then
            return
        end

        local displayName = vehicle:getFullName()
        for _, messageKey in ipairs(spec.pendingSideNotifications) do
            showFaultNotice(displayName, messageKey)
        end

        spec.pendingSideNotifications = {}
    end
end

-- ==========================================================
--                       EFFECT HANDLERS
-- ==========================================================

local function addFuncToActive(v, effectName, func)
    if v.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
        v.spec_AdvancedDamageSystem.activeFunctions[effectName] = func
    end
end

local function removeFuncFromActive(v, effectName)
    if v.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
        v.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
    end
end

local function getActiveStarterCrankingEffect(vehicle)
    if vehicle == nil then
        return nil
    end

    local starterFullFailure = M.resolveEffect(vehicle, "STARTER_FULL_FAILURE_EFFECT")
    if starterFullFailure ~= nil and starterFullFailure.value == true then
        return nil
    end

    local engineFailureRuntime = M.getEffectRuntime(vehicle, "ENGINE_FAILURE")
    if engineFailureRuntime ~= nil and engineFailureRuntime.status == "CRANKING" then
        return engineFailureRuntime
    end

    local engineHardStartRuntime = M.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
    if engineHardStartRuntime ~= nil and engineHardStartRuntime.status == "CRANKING" then
        return engineHardStartRuntime
    end

    return nil
end

local function syncStarterCrankingSample(vehicle)
    if vehicle == nil or not vehicle.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    local starterCrankingSample = spec ~= nil and spec.samples ~= nil and spec.samples.starterCranking or nil
    if spec == nil or (starterCrankingSample == nil and spec.coldCrankSound == nil) then
        return
    end

    local activeEffect = spec.observedStarter or ((spec.startButtonHeld or spec.physicalStarterReleased)
        and getActiveStarterCrankingEffect(vehicle))
    if spec.starterPreview then
        if not activeEffect then return end
        M.stopStarterPreview(vehicle)
    end
    local shouldPlay = activeEffect and not vehicle:getIsMotorStarted()

    if shouldPlay and spec.physicalStarterReleased then
        -- Keep the physical firing queue alive without replaying the pinion.
        local sound = spec.starterVoice
        if sound and not sound.disengaged then
            sound.disengaged = true
            if starterCrankingSample and ADS_Audio then
                ADS_Audio.releaseDieselStarter(vehicle, sound)
            end
        end
    elseif shouldPlay then
        local voice = spec.starterVoice
        if not voice and ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED and starterCrankingSample then
            local pitch = M.getStarterPitchTarget(vehicle, activeEffect)
            voice = {elapsedMs = 0, basePitch = pitch + (spec.starterPitchOffset or 0),
                loadPitch = pitch, crank = activeEffect, lift = 0}
            spec.starterVoice = voice
        end
        local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND
        if voice and not voice.loopPitch and cfg.ENABLED and voice.loadPitch < -cfg.WEAK_BATTERY.DROP_START then
            -- The host may already have the firing schedule before queuing audio.
            M.updateStarterSound(vehicle, 0)
        end
        local pitchOffset = voice and (voice.loopPitch or voice.basePitch) or M.getStarterPitchTarget(vehicle, activeEffect)
        if starterCrankingSample and ADS_Audio ~= nil then
            ADS_Audio.updateLoop(vehicle, "vehicle.starterCranking", {
                pitch = pitchOffset, volumeScale = voice and voice.loopGain or 1, active = true, loops = 0,
                introId = not activeEffect.joinedMidCrank and "vehicle.starterCrankingStart" or nil
            })
        end
    else
        spec.coldCrankSound, spec.starterVoice = nil, nil
        if starterCrankingSample and ADS_Audio ~= nil then
            ADS_Audio.updateLoop(vehicle, "vehicle.starterCranking", {active = false, pitch = 0, volumeScale = 1})
        end
    end
end

local function playStarterCrankingEndSample(vehicle, pitchOffset, coldSeed)
    if vehicle == nil or not vehicle.isClient or ADS_Utils.isHeadlessServer() then
        return
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec then return end
    if spec.dieselRunSound then
        -- PASSED can arrive between audio frames or during the muted GLS
        -- intro. Keep the confirmed copy alive so it can still crossfade.
        local run = spec.dieselRunSound
        if not run.stopping and (run.confirmed or run.audible) then return end
        ADS_Audio.stopDieselRunSound(vehicle)
    end
    -- The clutch stays released through PASSED even if a clone is unavailable
    -- or disappears. A joining listener can also have only the last strokes.
    -- Road banks have separate endings without the tractor starter recording.
    if (spec.physicalStarterReleased or (spec.starterTail and spec.starterTail.physical))
        and not (spec.starterSoundProfile and spec.starterSoundProfile.BANK) then return end
    -- Keep the catch and its smoke clock at the same loaded pitch. Momentary
    -- drag and individual combustion kicks end when the engine takes over.
    pitchOffset = pitchOffset or M.getStarterPitchTarget(vehicle)
    local playedRoll = false
    local hasEnd = spec.samples and spec.samples.starterCrankingEnd and ADS_Audio
    if hasEnd and not ADS_Audio.isPlaying(vehicle, "vehicle.starterCrankingEnd") then
        ADS_Audio.play(vehicle, "vehicle.starterCrankingEnd", {volume = 0, pitch = pitchOffset or 0})
        local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
        local roll = spec.starterSoundProfile and spec.starterSoundProfile.ROLL or 1
        if coldSeed and cfg.ENABLED and cfg.CATCH_VOLUME > 0 and roll > 0 then
            playedRoll = ADS_Audio.play(vehicle, "vehicle.coldStartCatch", {
                pitch = pitchOffset or 0, volumeScale = cfg.VOLUME * cfg.CATCH_VOLUME * roll
            })
        end
    end
    -- Only the first PASSED tick carries the seed. Muting the firing layer
    -- must not suppress the corresponding white exhaust.
    if coldSeed and spec.exhaustSmoke then
        ADS_ExhaustPuffs.setColdCatch(vehicle, pitchOffset or 0, playedRoll)
    end
end

-- The effect may not have been installed yet (join or a pending breakdown
-- update). Keep the observer's loop independent of local input. A successful
-- catch still uses the normal synchronized start delay when available.
function M.receiveStarterSound(vehicle, effectId, status, joinedMidCrank, pitch, crankMs, rpm, mistCode)
    if vehicle.isServer or not vehicle.isClient or ADS_Utils.isHeadlessServer() then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil then return false end
    if effectId == "ENGINE_HARD_START_MODIFIER" and status == "PASSED" then
        M.finishStarterPulses(spec, pitch)
        spec.coldCrankSound = nil
        spec.pendingCrankMs = crankMs
    end
    if status == "IDLE" then
        if spec.physicalStarterReleased and spec.startButtonHeld and effectId == "ENGINE_HARD_START_MODIFIER" then
            spec.starterStalled = true
        end
        M.cancelStarterCranking(vehicle, effectId, true)
        -- A late join during PASSED can have a pending handoff but no
        -- installed runtime to cancel if the native start is vetoed.
        if effectId == "ENGINE_HARD_START_MODIFIER" and spec.physicalStarterReleased then
            spec.physicalStarterReleased, spec.starterReleaseMs = nil, nil
        end
        return true
    end
    if status == "CRANKING" or status == "PITCH" then
        -- A signed shaft speed keeps takeover in the same reliable packet
        -- as the strokes. RPM magnitude is the actual forward speed.
        local released = rpm and rpm < 0
        if released then
            rpm = -rpm
            if not spec.physicalStarterReleased then
                spec.physicalStarterReleased, spec.starterReleaseMs = true, g_currentMission.time
                syncStarterCrankingSample(vehicle)
            end
        end
        local observed = spec.observedStarter
        if observed and observed.id == effectId then
            observed.starterPitch, observed.shaftRpm, observed.mistCode = pitch, rpm, mistCode
            return true
        end
        local runtime = M.getEffectRuntime(vehicle, effectId)
        -- The server can accept a new physical fault before the local
        -- diagnosis arrives. In that case follow its observer stream.
        if ADS_Utils.isLocalVehicleDriver(vehicle) and (runtime or not spec.startButtonHeld)
            and (not released or (runtime and runtime.status == "CRANKING")) then
            if not (spec.startButtonHeld or released) or not runtime then return true end
            if runtime.status == "CRANKING" then
                runtime.starterPitch, runtime.shaftRpm, runtime.mistCode = pitch, rpm, mistCode
                return true
            end
            if status == "PITCH" then return true end
            runtime.starterPitch, runtime.shaftRpm, runtime.mistCode = pitch, rpm, mistCode
            return false
        end
        if status == "PITCH" and not released then return true end
        spec.observedStarter = {id = effectId, joinedMidCrank = joinedMidCrank, starterPitch = pitch, shaftRpm = rpm, mistCode = mistCode}
        syncStarterCrankingSample(vehicle)
        if released and not spec.starterVoice and not joinedMidCrank then
            -- The driver's release can beat the server's takeover packet.
            M.receiveColdCrankSound(vehicle, 1, 1, 0, "", false)
        end
        return true
    end
    if status == "PASSED" and spec.observedStarter ~= nil and spec.observedStarter.id == effectId then
        pitch = pitch or M.getStarterPitchTarget(vehicle, spec.observedStarter)
        local coldSeed = spec.observedStarter.coldCrankSoundSeed
        spec.observedStarter = nil
        syncStarterCrankingSample(vehicle)
        local runtime = M.getEffectRuntime(vehicle, effectId)
        if runtime == nil then
            playStarterCrankingEndSample(vehicle, pitch, coldSeed)
            return true
        end
        runtime.coldCrankSoundSeed = coldSeed
    end
    if status == "PASSED" then
        local runtime = M.getEffectRuntime(vehicle, effectId)
        if runtime then
            runtime.starterPitch = pitch or M.getStarterPitchTarget(vehicle, runtime)
            runtime.shaftRpm = nil
        end
    end
    return false
end

-- ==========================================================
--                DISCRETE FAILURE BEHAVIOR
-- ==========================================================

-- ----------------------------------------------------------
--                     ENGINE_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_FAILURE.handler = {
    getEffectName = function()
        return "ENGINE_FAILURE"
    end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_FAILURE effect.")
        local effectName = handler.getEffectName()
        local spec = vehicle.spec_AdvancedDamageSystem
        local activeFunc = function(v, dt)
            local currentEffect = getEffectState(v, effectName)
            if currentEffect == nil then
                return
            end

            if v:getIsMotorStarted() then
                v:stopMotor()
            end
            if currentEffect.extraData.status ~= "CRANKING" then return end
            if not spec.startButtonHeld then
                M.cancelStarterCranking(v, effectName)
                return
            end
            M.syncStarterPitch(v, effectName, currentEffect.extraData)
            syncStarterCrankingSample(v)
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_FAILURE effect.")
        M.cancelStarterCranking(vehicle, handler.getEffectName())
        removeFuncFromActive(vehicle, handler.getEffectName())
    end,
}

-- ----------------------------------------------------------
--                     LIGHTS_FAILURE
-- ----------------------------------------------------------

local function canControlLights(vehicle)
    return vehicle ~= nil and vehicle.spec_lights ~= nil
        and type(vehicle.getLightsTypesMask) == "function"
        and type(vehicle.setLightsTypesMask) == "function"
end

M.EffectRegistry.LIGHTS_FAILURE.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying LIGHTS_FAILURE effect")
        if not canControlLights(vehicle) then
            return
        end
        local currentLightMask = vehicle:getLightsTypesMask()
        if currentLightMask ~= 0 then
            vehicle:setLightsTypesMask(0, true, true)
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing LIGHTS_FAILURE effect")
        local spec = vehicle.spec_AdvancedDamageSystem
        if spec ~= nil and spec.signalLightsOff then ADS_Electrical.syncEquipmentPower(vehicle) end
    end
}

-- ----------------------------------------------------------
--                  LIGHTS_BROWNOUT_EFFECT
-- ----------------------------------------------------------

-- Sets the light mask past the brownout latch (the ADS own switch-off and
-- restore). Attached implements follow inside the same call.
local function setLightsMaskBypassingBrownout(vehicle, mask)
    local spec = vehicle.spec_AdvancedDamageSystem
    spec.lightsMaskBypass = true
    local ok, err = pcall(vehicle.setLightsTypesMask, vehicle, mask, true, true)
    spec.lightsMaskBypass = false
    if not ok then
        log_dbg("LIGHTS_BROWNOUT_EFFECT: failed to set lights mask:", tostring(err))
    end
end

M.EffectRegistry.LIGHTS_BROWNOUT_EFFECT.handler = {
    getEffectName = function()
        return "LIGHTS_BROWNOUT_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying LIGHTS_BROWNOUT_EFFECT effect")
        local effectName = handler.getEffectName()

        -- Latch: once the value reaches 1.0 the lights go off and stay off
        -- until the effect is removed. Switching them back on as soon as the
        -- voltage recovers would only strobe them at the update rate.
        local activeFunc = function(v, dt)
            local spec = v.spec_AdvancedDamageSystem
            if spec == nil or not canControlLights(v) or spec.lightsBrownoutShed == true then
                return
            end
            local effect = M.resolveEffect(v, effectName)
            if effect ~= nil and (tonumber(effect.value) or 0) >= 0.999 then
                spec.lightsBrownoutMaskBackup = v:getLightsTypesMask()
                spec.lightsBrownoutShed = true
                if ADS_Electrical ~= nil and ADS_Electrical.syncEquipmentPower ~= nil then
                    ADS_Electrical.syncEquipmentPower(v)
                end
                if not spec.signalLightsOff and spec.lightsBrownoutMaskBackup ~= 0 then
                    setLightsMaskBypassingBrownout(v, 0)
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing LIGHTS_BROWNOUT_EFFECT effect")
        removeFuncFromActive(vehicle, handler.getEffectName())

        local spec = vehicle.spec_AdvancedDamageSystem
        if spec == nil or spec.lightsBrownoutShed ~= true then
            return
        end
        local mask = tonumber(spec.lightsBrownoutMaskBackup) or 0
        spec.lightsBrownoutShed = false
        spec.lightsBrownoutMaskBackup = nil
        if spec.signalLightsOff then
            ADS_Electrical.syncEquipmentPower(vehicle)
            return
        end
        if mask ~= 0 and canControlLights(vehicle)
            and M.resolveEffect(vehicle, "LIGHTS_FAILURE") == nil then
            setLightsMaskBypassingBrownout(vehicle, mask)
        end
    end
}

function ADS_VehiclePerformance.setLightsTypesMask(self, superFunc, lightsTypesMask, force, noEventSend)
    if not canControlLights(self) then
        if superFunc ~= nil then
            return superFunc(self, lightsTypesMask, force, noEventSend)
        end
        return
    end
    local rootVehicle = self:getRootVehicle()
    local power = rootVehicle ~= nil and rootVehicle.spec_AdvancedDamageSystem or nil
    if power ~= nil and rootVehicle.getIsADSExcluded ~= nil and rootVehicle:getIsADSExcluded() then
        return superFunc(self, lightsTypesMask, force, noEventSend)
    end
    if power ~= nil and power.signalLightsOff then
        if not power.cuttingLights then
            if self == rootVehicle and not self.isServer and noEventSend then power.savedSignalMask = lightsTypesMask end
            return
        end
        return superFunc(self, 0, force, noEventSend)
    end
    if self:getLightsTypesMask() ~= lightsTypesMask and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(rootVehicle)
    end
    if power ~= nil and power.signalLightsOff then return end
    local lightsFailure = M.resolveEffect(rootVehicle, "LIGHTS_FAILURE")
    local rootSpec = power
    if lightsFailure == nil
        and rootSpec ~= nil
        and rootSpec.lightsBrownoutShed == true
        and rootSpec.lightsMaskBypass ~= true then
        -- Shed by undervoltage: keep the request for the restore, stay dark.
        if self == rootVehicle then
            rootSpec.lightsBrownoutMaskBackup = lightsTypesMask
        end
        if self:getLightsTypesMask() ~= 0 then
            superFunc(self, 0, force, noEventSend)
        end
        return
    end

    if lightsFailure == nil then
        superFunc(self, lightsTypesMask, force, noEventSend)
    else
        local currentLightMask = self:getLightsTypesMask()
        if currentLightMask ~= 0 then
            superFunc(self, 0, force, noEventSend)
        end
        return
    end
end

-- ----------------------------------------------------------
--                UNLOADING_AUGER_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.UNLOADING_AUGER_FAILURE.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying UNLOADING_AUGER_FAILURE:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing UNLOADING_AUGER_FAILURE effect.")
    end
}

local function isHarvestEffectBlocking(vehicle, effectId)
    local effect = M.resolveEffect(vehicle, effectId)
    return effect ~= nil and (effect.value == true or (tonumber(effect.value) or 0) > 0)
end

function ADS_VehiclePerformance.getIsDischargeNodeActiveOverwrite(vehicle, superFunc, dischargeNode, ...)
    if isHarvestEffectBlocking(vehicle, "UNLOADING_AUGER_FAILURE")
        or isHarvestEffectBlocking(vehicle, "FORAGE_DISCHARGE_FAILURE")
        or isHarvestEffectBlocking(vehicle, "HARVEST_CONVEYOR_FAILURE") then
        return false
    end
    return superFunc(vehicle, dischargeNode, ...)
end

-- ----------------------------------------------------------
--                  HARVEST DRIVE / PROCESSING
-- ----------------------------------------------------------

local function getHarvestEffectVehicle(vehicle)
    if vehicle.spec_combine ~= nil and vehicle.spec_motorized ~= nil then
        return vehicle
    end
    -- A cutter uses its native combine association, not unrelated hitch branches.
    if vehicle.spec_cutter ~= nil then
        local parameters = vehicle.spec_cutter.workAreaParameters
        if parameters ~= nil and parameters.combineVehicle ~= nil then
            return parameters.combineVehicle
        end
        if vehicle.getCombine ~= nil then return vehicle:getCombine() end
    end
    return nil
end

local function isHarvestProcessingBlocked(vehicle)
    local harvester = getHarvestEffectVehicle(vehicle)
    local effect = harvester ~= nil and M.resolveEffect(harvester, "HARVEST_PROCESSING_FAILURE") or nil
    return effect ~= nil and (effect.value == true or (tonumber(effect.value) or 0) > 0)
end

-- Guard native harvesting even for cutters without an ADS specialization
-- before it removes crop, including the frame before the periodic stop runs.
-- This hook is installed while modules load, before vehicle types register it.
function M.processHarvestCutterArea(vehicle, superFunc, ...)
    if isHarvestProcessingBlocked(vehicle) then return 0, 0 end
    if ADS_Headers ~= nil and vehicle.spec_cutter ~= nil and ADS_Headers.getProfile(vehicle) ~= nil then
        return ADS_Headers.processArea(vehicle, superFunc, ...)
    end
    return superFunc(vehicle, ...)
end

-- A vineyard cutter uses plant callbacks instead of Cutter work areas.
function M.getCanStartHarvestVineDetection(vehicle, superFunc, ...)
    if isHarvestProcessingBlocked(vehicle) then return false end
    return superFunc(vehicle, ...)
end

function M.handleHarvestVinePlaceable(vehicle, superFunc, ...)
    if isHarvestProcessingBlocked(vehicle) then return end
    return superFunc(vehicle, ...)
end

function M.harvestVineOverwrite(placeable, superFunc, node, startX, startY, startZ, currentX, currentY, currentZ, callback, target)
    -- Also guard an asynchronous detection callback already queued before the fault.
    if target ~= nil and target.spec_vineCutter ~= nil and isHarvestProcessingBlocked(target) then return end
    return superFunc(placeable, node, startX, startY, startZ, currentX, currentY, currentZ, callback, target)
end

local function getCottonModuleProfile(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
    local profile = caps ~= nil and caps.harvestProfile or nil
    return profile ~= nil and profile.id == "cotton" and profile.unloading == "module" and profile.cottonModule or nil
end

function M.captureCottonModuleState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or spec.cottonModuleRestorePending then return end
    local module = getCottonModuleProfile(vehicle)
    if module == nil then spec.cottonModuleState = nil; return end
    local baler = vehicle.spec_baler
    local state = {unloadingState = tonumber(baler.unloadingState) or (Baler ~= nil and Baler.UNLOADING_CLOSED or 0),
        platformReady = baler.platformReadyToDrop == true, platformDrop = baler.platformDropInProgress == true,
        bufferStarted = baler.buffer ~= nil and baler.buffer.unloadingStarted == true,
        finishPending = baler.createBaleNextFrame == true, moduleReady = #(baler.bales or {}) > 0,
        lastBaleFillLevel = tonumber(baler.lastBaleFillLevel) or -1,
        overflow = math.max(tonumber(baler.fillUnitOverflowFillLevel) or 0, 0), animations = {}}
    local function capture(names)
        for name in pairs(names) do
            if vehicle.getAnimationTime ~= nil then
                state.animations[name] = {time = math.clamp(tonumber(vehicle:getAnimationTime(name)) or 0, 0, 1),
                    speed = math.clamp(tonumber(vehicle.getAnimationSpeed ~= nil and vehicle:getAnimationSpeed(name) or 1) or 1, -100, 100),
                    playing = vehicle.getIsAnimationPlaying ~= nil and vehicle:getIsAnimationPlaying(name) == true}
            end
        end
    end
    capture(module.unloadingAnimations); capture(module.formingAnimations)
    spec.cottonModuleState = state
end

function M.restoreCottonModuleState(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not spec.cottonModuleRestorePending then return end
    local module = getCottonModuleProfile(vehicle)
    local state = spec.cottonModuleState
    if module == nil or state == nil then
        spec.cottonModuleState, spec.cottonModuleRestorePending = nil, false
        return
    end
    local baler = vehicle.spec_baler
    baler.unloadingState = state.unloadingState
    baler.platformReadyToDrop, baler.platformDropInProgress = state.platformReady, state.platformDrop
    if baler.buffer ~= nil then baler.buffer.unloadingStarted = state.bufferStarted end
    baler.lastBaleFillLevel = state.lastBaleFillLevel >= 0 and state.lastBaleFillLevel or nil
    baler.fillUnitOverflowFillLevel = state.overflow
    if vehicle.isServer then baler.createBaleNextFrame = state.finishPending and true or nil end
    for name, animation in pairs(state.animations) do
        if module.unloadingAnimations[name] or module.formingAnimations[name] then
            if vehicle.setAnimationTime ~= nil then vehicle:setAnimationTime(name, animation.time, true, false) end
            if animation.playing and vehicle.playAnimation ~= nil then
                vehicle:playAnimation(name, animation.speed, animation.time, true)
            elseif vehicle.stopAnimation ~= nil then
                vehicle:stopAnimation(name, true)
            end
        end
    end
    spec.cottonModuleRestorePending = false
end

function M.setCottonIsUnloadingBale(vehicle, superFunc, opening, ...)
    if getCottonModuleProfile(vehicle) ~= nil and not vehicle.spec_AdvancedDamageSystem.adsHarvestRestoringAnimation then
        if isHarvestEffectBlocking(vehicle, "COTTON_MODULE_UNLOADING_FAILURE") then return end
        -- Native unfinished unloading inflates the chamber before forming a bale.
        -- A failed builder must not enter that transaction, but can unload a ready module.
        if opening and isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE")
            and #(vehicle.spec_baler.bales or {}) == 0 then return end
    end
    return superFunc(vehicle, opening, ...)
end

function M.dropCottonBaleFromPlatform(vehicle, superFunc, ...)
    if getCottonModuleProfile(vehicle) ~= nil and not vehicle.spec_AdvancedDamageSystem.adsHarvestRestoringAnimation
        and isHarvestEffectBlocking(vehicle, "COTTON_MODULE_UNLOADING_FAILURE") then return end
    return superFunc(vehicle, ...)
end

function M.finishCottonBale(vehicle, superFunc, ...)
    if getCottonModuleProfile(vehicle) ~= nil and not vehicle.spec_AdvancedDamageSystem.adsHarvestRestoringAnimation
        and isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE") then
        vehicle.spec_baler.createBaleNextFrame = true
        return
    end
    return superFunc(vehicle, ...)
end

function M.updateCottonBaler(vehicle, superFunc, ...)
    if getCottonModuleProfile(vehicle) == nil or not vehicle.spec_baler.createBaleNextFrame
        or not isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE") then return superFunc(vehicle, ...) end
    -- Preserve the native queued request until repair, including a full chamber loaded from disk.
    local baler = vehicle.spec_baler
    baler.createBaleNextFrame = nil
    local results = {pcall(superFunc, vehicle, ...)}
    baler.createBaleNextFrame = true
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2)
end

-- Native Baler transfers and releases cotton every tick. Guard these irreversible
-- transactions at their entry points; all fault values are already cached.
function M.updateCottonBalerTick(vehicle, superFunc, ...)
    if getCottonModuleProfile(vehicle) == nil then return superFunc(vehicle, ...) end
    local forming = isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE")
    local unloading = isHarvestEffectBlocking(vehicle, "COTTON_MODULE_UNLOADING_FAILURE")
    if not forming and not unloading then return superFunc(vehicle, ...) end
    local baler = vehicle.spec_baler
    local buffer = baler.buffer
    local delay = buffer ~= nil and buffer.overloadingDelay or nil
    if forming and buffer ~= nil then buffer.overloadingDelay = math.huge end
    local bales = baler.bales or {}
    -- Native tick clears chamber fill immediately after dropBale, even if a wrapper
    -- rejected that drop. Hide held bales during the blocked release transaction instead.
    if unloading then baler.bales = {} end
    local results = {pcall(superFunc, vehicle, ...)}
    if forming and buffer ~= nil then buffer.overloadingDelay = delay end
    if unloading then
        for _, bale in ipairs(baler.bales or {}) do bales[#bales + 1] = bale end
        baler.bales = bales
    end
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2)
end

do
    local unloadingEffects = {
        auger = {speed = "UNLOADING_SPEED_MODIFIER", failure = "UNLOADING_AUGER_FAILURE"},
        conveyor = {speed = "UNLOADING_SPEED_MODIFIER", failure = "HARVEST_CONVEYOR_FAILURE"},
        tipper = {speed = "HARVEST_TIPPER_SPEED_MODIFIER", failure = "HARVEST_TIPPER_FAILURE"},
        module = {speed = "COTTON_MODULE_UNLOADING_SPEED_MODIFIER", failure = "COTTON_MODULE_UNLOADING_FAILURE"}
    }

    function M.isHarvestUnloadingBlocked(vehicle, mechanism)
        return isHarvestEffectBlocking(vehicle, unloadingEffects[mechanism].failure)
    end

    function M.getHarvestUnloadingSpeedModifier(vehicle, mechanism)
        local effect = M.resolveEffect(vehicle, unloadingEffects[mechanism].speed)
        return effect ~= nil and tonumber(effect.value) or 0
    end
end

-- Tipping must advance with native physical animations every frame. Only their
-- time step consumes the cached effects; no fleet/tool scans or new timer run here.
-- Keep the native speed/direction and active animation so Trailer saves and joins
-- restore the actual pose and a repaired mechanism resumes without teleporting.
function M.updateHarvestTipperAnimationTime(vehicle, superFunc, animation, dt, stopTime)
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
    local profile = caps ~= nil and caps.harvestProfile or nil
    if profile ~= nil and profile.unloading == "tipper"
        and (profile.tipperAnimations or {})[animation.name] == true and not spec.adsHarvestRestoringAnimation then
        if M.isHarvestUnloadingBlocked(vehicle, "tipper") then
            animation.previousTime = animation.currentTime
            return 0, false
        end
        dt = dt * math.clamp(1 + M.getHarvestUnloadingSpeedModifier(vehicle, "tipper"), 0, 1)
    elseif profile ~= nil and profile.cottonModule ~= nil and not spec.adsHarvestRestoringAnimation then
        local module = profile.cottonModule
        local unloading = module.unloadingAnimations[animation.name] == true
        local forming = module.formingAnimations[animation.name] == true
        if (unloading and M.isHarvestUnloadingBlocked(vehicle, "module"))
            or (forming and isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE")) then
            animation.previousTime = animation.currentTime
            return 0, false
        end
        if unloading then
            dt = dt * math.clamp(1 + M.getHarvestUnloadingSpeedModifier(vehicle, "module"), 0, 1)
        end
    end
    -- Hydraulic animations (tipping body, covers, markers, folding, plow turnover...)
    -- run at the speed the pump flow allows. Skip during save/network pose restoration.
    if not vehicle.adsRestoringAnimation and ADS_Hydraulic ~= nil and M.getHydraulicAnimationSpeed ~= nil then
        dt = dt * M.getHydraulicAnimationSpeed(vehicle, animation.name)
    end
    return superFunc(vehicle, animation, dt, stopTime)
end

local function restoreHarvestAnimation(vehicle, superFunc, ...)
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec ~= nil and spec.adsVehicleCapabilities or nil
    local profile = caps ~= nil and caps.harvestProfile or nil
    local previousRestore = vehicle.adsRestoringAnimation
    vehicle.adsRestoringAnimation = true
    local trackHarvest = spec ~= nil and profile ~= nil
        and (profile.unloading == "tipper" or profile.unloading == "module")
    local previousHarvestRestore = nil
    if trackHarvest then
        previousHarvestRestore = spec.adsHarvestRestoringAnimation
        spec.adsHarvestRestoringAnimation = true
    end
    local results = {pcall(superFunc, vehicle, ...)}
    vehicle.adsRestoringAnimation = previousRestore
    if trackHarvest then
        spec.adsHarvestRestoringAnimation = previousHarvestRestore
    end
    if not results[1] then error(results[2], 0) end
    return unpack(results, 2)
end

function M.setRealHarvestAnimationTime(vehicle, superFunc, ...)
    -- Savegame/network pose restoration is not a command to move the damaged ram.
    return restoreHarvestAnimation(vehicle, superFunc, ...)
end

function M.updateHarvestAnimationByName(vehicle, superFunc, name, dt, fixedTimeUpdate)
    if fixedTimeUpdate then return restoreHarvestAnimation(vehicle, superFunc, name, dt, fixedTimeUpdate) end
    return superFunc(vehicle, name, dt, fixedTimeUpdate)
end

function M.updateHarvestAnimations(vehicle, superFunc, dt, fixedTimeUpdate)
    if fixedTimeUpdate then return restoreHarvestAnimation(vehicle, superFunc, dt, fixedTimeUpdate) end
    return superFunc(vehicle, dt, fixedTimeUpdate)
end

function M.readCottonBalerStream(vehicle, superFunc, ...)
    return restoreHarvestAnimation(vehicle, superFunc, ...)
end

function M.loadCottonBalerFinished(vehicle, superFunc, ...)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec ~= nil and spec.cottonModuleState or nil
    local results
    if state ~= nil and state.moduleReady then
        -- Native save stores full modules as chamber fill; rebuild that existing module.
        results = {restoreHarvestAnimation(vehicle, superFunc, ...)}
    else
        results = {superFunc(vehicle, ...)}
    end
    if getCottonModuleProfile(vehicle) ~= nil then
        M.restoreCottonModuleState(vehicle)
        if isHarvestEffectBlocking(vehicle, "COTTON_MODULE_FORMING_FAILURE")
            and #(vehicle.spec_baler.bales or {}) == 0 and vehicle.getFillUnitFreeCapacity ~= nil
            and vehicle:getFillUnitFreeCapacity(vehicle.spec_baler.fillUnitIndex) == 0 then
            vehicle.spec_baler.createBaleNextFrame = true
        end
    end
    return unpack(results)
end

if Utils ~= nil then
    if Baler ~= nil then
        for name, wrapper in pairs({setIsUnloadingBale = M.setCottonIsUnloadingBale,
                dropBaleFromPlatform = M.dropCottonBaleFromPlatform, finishBale = M.finishCottonBale,
                onUpdate = M.updateCottonBaler, onUpdateTick = M.updateCottonBalerTick,
                onReadStream = M.readCottonBalerStream, onLoadFinished = M.loadCottonBalerFinished}) do
            if Baler[name] ~= nil then Baler[name] = Utils.overwrittenFunction(Baler[name], wrapper) end
        end
    end
    if VineCutter ~= nil then
        for name, wrapper in pairs({getCanStartVineDetection = M.getCanStartHarvestVineDetection,
                handleVinePlaceable = M.handleHarvestVinePlaceable}) do
            if VineCutter[name] ~= nil then VineCutter[name] = Utils.overwrittenFunction(VineCutter[name], wrapper) end
        end
    end
    if PlaceableVine ~= nil and PlaceableVine.harvestVine ~= nil then
        PlaceableVine.harvestVine = Utils.overwrittenFunction(PlaceableVine.harvestVine, M.harvestVineOverwrite)
    end
    if AnimatedVehicle ~= nil then
        for name, wrapper in pairs({updateAnimationCurrentTime = M.updateHarvestTipperAnimationTime,
                setRealAnimationTime = M.setRealHarvestAnimationTime,
                updateAnimationByName = M.updateHarvestAnimationByName, updateAnimations = M.updateHarvestAnimations}) do
            if AnimatedVehicle[name] ~= nil then AnimatedVehicle[name] = Utils.overwrittenFunction(AnimatedVehicle[name], wrapper) end
        end
    end
    -- Both standing-crop cutters and pickups remove material before Combine.
    -- These frame-level guards consume cached faults, without scanning machinery.
    if Cutter ~= nil then
        if Cutter.processCutterArea ~= nil then
            Cutter.processCutterArea = Utils.overwrittenFunction(Cutter.processCutterArea, M.processHarvestCutterArea)
        end
        if Cutter.processPickupCutterArea ~= nil then
            Cutter.processPickupCutterArea = Utils.overwrittenFunction(Cutter.processPickupCutterArea, M.processHarvestCutterArea)
        end
    end
    -- Integrated cane/potato preparers also mutate the field before processing.
    -- Stop them in the same frame, rather than waiting for the periodic switch-off.
    if FruitPreparer ~= nil and FruitPreparer.processFruitPreparerArea ~= nil then
        FruitPreparer.processFruitPreparerArea = Utils.overwrittenFunction(
            FruitPreparer.processFruitPreparerArea, M.processHarvestCutterArea)
    end
end

M.EffectRegistry.HARVEST_PROCESSING_FAILURE.handler = {
    apply = function(vehicle, effectData, handler)
        addFuncToActive(vehicle, "HARVEST_PROCESSING_FAILURE", function(v, dt)
            if not v.isServer or not isHarvestProcessingBlocked(v) then return end
            local function stopMechanism(object)
                if object ~= nil and object.getIsTurnedOn ~= nil and object:getIsTurnedOn()
                    and object.setIsTurnedOn ~= nil then
                    object:setIsTurnedOn(false)
                end
            end
            stopMechanism(v)
            for cutter in pairs(v.spec_combine ~= nil and v.spec_combine.attachedCutters or {}) do
                stopMechanism(cutter)
            end
        end)
    end,
    remove = function(vehicle, handler)
        removeFuncFromActive(vehicle, "HARVEST_PROCESSING_FAILURE")
    end
}

M.EffectRegistry.HARVEST_WORK_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler) end,
    remove = function(vehicle, handler) end
}

M.EffectRegistry.FORAGE_DISCHARGE_FAILURE.handler = {
    apply = function(vehicle, effectData, handler) end,
    remove = function(vehicle, handler) end
}

for _, effectId in ipairs({"COTTON_MODULE_UNLOADING_SPEED_MODIFIER", "COTTON_MODULE_FORMING_FAILURE", "COTTON_MODULE_UNLOADING_FAILURE"}) do
    M.EffectRegistry[effectId].handler = {
        apply = function(vehicle, effectData, handler) end,
        remove = function(vehicle, handler) end
    }
end

M.EffectRegistry.HARVEST_TIPPER_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler) end,
    remove = function(vehicle, handler) end
}

M.EffectRegistry.HARVEST_TIPPER_FAILURE.handler = {
    apply = function(vehicle, effectData, handler) end,
    remove = function(vehicle, handler) end
}

M.EffectRegistry.HARVEST_CONVEYOR_FAILURE.handler = {
    apply = function(vehicle, effectData, handler) end,
    remove = function(vehicle, handler) end
}

function M.getCanBeTurnedOnOverwrite(vehicle, superFunc, ...)
    if isHarvestProcessingBlocked(vehicle) or (vehicle.spec_mower and ADS_Mowers.isBlocked(vehicle)) then return false end
    return superFunc(vehicle, ...)
end

function M.getMowerNotAllowedWarning(vehicle, superFunc, ...)
    local warning = ADS_Mowers.getBlockWarning(vehicle)
    if warning then return warning end
    return superFunc(vehicle, ...)
end

do
    local function getHarvestWorkSpeedModifier(vehicle, header)
        local machine = vehicle.spec_combine ~= nil and M.resolveEffect(vehicle, "HARVEST_WORK_SPEED_MODIFIER") or nil
        if header == nil then return machine and machine.value or 0 end
        local limit = M.resolveEffect(header, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER")
        local profile = ADS_Headers.getProfile(header)
        local drive = profile ~= nil and ADS_Headers.getDriveModifier(header, profile) or 0
        return math.min(machine and machine.value or 0, limit and limit.value or 0, drive)
    end

    local function canApplyHarvestSpeedLimit(combine, header, onlyIfWorking)
        -- The aggregate work check can belong to another tool. Use the cutter's own.
        return combine.getIsTurnedOn ~= nil and combine:getIsTurnedOn()
            and not (onlyIfWorking and header and header.doCheckSpeedLimit and not header:doCheckSpeedLimit())
    end

    local function getHarvestSpeedLimits(vehicle, speedLimit, directImplementsOnly, onlyIfWorking)
        if vehicle.spec_motorized == nil or speedLimit == nil then return speedLimit end
        local header, receiver
        if ADS_Headers ~= nil then header, receiver = ADS_Headers.getAttachedHeader(vehicle) end
        local combine = receiver or (vehicle.spec_combine ~= nil and vehicle)
        if not combine then return speedLimit end

        if not canApplyHarvestSpeedLimit(combine, header, onlyIfWorking) then return speedLimit end
        -- FS25 recurses through the chain. The worker's cruise control only saw
        -- the first hitch, so include a mounted harvester's cutter here.
        if vehicle.spec_combine == nil and directImplementsOnly then
            local limit, active = header:getSpeedLimit(true)
            if active then speedLimit = math.min(speedLimit, limit) end
        end
        -- No native work limit. A burst hose can otherwise multiply infinity by zero.
        if speedLimit == math.huge then return speedLimit end
        local loss = getHarvestWorkSpeedModifier(vehicle, header)
        if loss < 0 then return speedLimit * math.max(1 + loss, 0) end
        return speedLimit
    end

    function M.getHarvestWorkSpeedLimit(vehicle, speedLimit, directImplementsOnly)
        return getHarvestSpeedLimits(vehicle, speedLimit, directImplementsOnly, true)
    end

    function M.getHarvestWorkSpeedLoss(vehicle)
        if vehicle.spec_motorized == nil then return 0 end
        local header = ADS_Headers ~= nil and ADS_Headers.getAttachedHeader(vehicle) or nil
        if not canApplyHarvestSpeedLimit(vehicle, header, true) then return 0 end
        local loss = getHarvestWorkSpeedModifier(vehicle, header)
        if loss >= 0 or (vehicle.getSpeedLimit ~= nil and vehicle:getSpeedLimit(true) == math.huge) then return 0 end
        return -loss
    end

    function M.getSpeedLimitOverwrite(vehicle, superFunc, ...)
        local speedLimit, doCheckSpeedLimit = superFunc(vehicle, ...)
        local onlyIfWorking = ...
        speedLimit = getHarvestSpeedLimits(vehicle, speedLimit, false, onlyIfWorking)
        if vehicle.spec_mower and doCheckSpeedLimit and ADS_Mowers.getProfile(vehicle)
            and vehicle:getIsTurnedOn() and speedLimit and speedLimit < math.huge then
            local effect = M.resolveEffect(vehicle, "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER")
            if effect then
                local raw = vehicle.getRawSpeedLimit and vehicle:getRawSpeedLimit() or speedLimit
                speedLimit = math.min(speedLimit, raw * (1 + effect.value))
            end
        end
        if ADS_Hydraulic ~= nil and vehicle.isServer == true then
            speedLimit = ADS_Hydraulic.limitWorkingSpeed(vehicle, speedLimit)
        end
        return speedLimit, doCheckSpeedLimit
    end
end

-- ----------------------------------------------------------
--                      PTO_FAILURE
-- ----------------------------------------------------------

M.EffectRegistry.PTO_FAILURE.handler = {
    getEffectName = function() return "PTO_FAILURE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_FAILURE effect.")
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
            local effect = getEffectState(v, effectName)
            if effect == nil or (tonumber(effect.value) or 0) <= 0 then
                return
            end
            ADS_VehicleState.disengagePtoConsumers(v)
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing PTO_FAILURE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                     WHEEL EFFECTS
-- ----------------------------------------------------------

local function getWheelSeizureTargetWheel(vehicle, crawlerOnly)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local spec_wheels = vehicle.spec_wheels
    if spec_ads == nil or spec_wheels == nil or spec_wheels.wheels == nil then
        return nil
    end

    local wheels = spec_wheels.wheels

    local function resolveWheelRuntime(wheel)
        local runtimeWheel = (wheel ~= nil and wheel.physics ~= nil) and wheel.physics or wheel
        if runtimeWheel == nil then
            return nil
        end

        local data = {
            wheel = wheel,
            runtime = runtimeWheel
        }

        data.node = runtimeWheel.node or (wheel and wheel.node) or nil
        data.wheelShape = runtimeWheel.wheelShape or (wheel and wheel.wheelShape) or nil
        data.wheelShapeCreated = (runtimeWheel.wheelShapeCreated == true) or (wheel and wheel.wheelShapeCreated == true) or false
        data.isLeft = runtimeWheel.isLeft
        if data.isLeft == nil and wheel ~= nil then
            data.isLeft = wheel.isLeft
        end
        data.brakeFactor = tonumber(runtimeWheel.brakeFactor) or tonumber(wheel and wheel.brakeFactor) or 0
        data.driveNode = runtimeWheel.driveNode or (wheel and wheel.driveNode) or data.node
        data.positionX = tonumber(runtimeWheel.positionX) or tonumber(wheel and wheel.positionX) or 0
        data.positionZ = tonumber(runtimeWheel.positionZ) or tonumber(wheel and wheel.positionZ) or 0
        data.steeringAngle = tonumber(runtimeWheel.steeringAngle) or tonumber(wheel and wheel.steeringAngle) or 0
        data.rotationDamping = tonumber(runtimeWheel.rotationDamping) or tonumber(wheel and wheel.rotationDamping) or 0
        data.torqueTarget = runtimeWheel

        return data
    end

    local function isValidWheelData(wd)
        return wd ~= nil
            and wd.node ~= nil and wd.node ~= 0
            and wd.wheelShape ~= nil and wd.wheelShape ~= 0
    end
    local cachedIndex = spec_ads.wheelSeizureTargetIndex
    if cachedIndex ~= nil and spec_ads.wheelSeizureTargetCrawlerOnly == (crawlerOnly == true)
        and wheels[cachedIndex] == spec_ads.wheelSeizureTargetWheel then
        local cachedWheel = wheels[cachedIndex]
        local cachedData = resolveWheelRuntime(cachedWheel)
        if isValidWheelData(cachedData) then
            return cachedData
        end
    end

    -- Cache the target after selection. A tensioner failure on a mixed running
    -- gear must seize a track wheel rather than an ordinary steering tire.
    local crawlerWheels = {}
    if crawlerOnly then
        for _, crawler in pairs((vehicle.spec_crawlers or {}).crawlers or {}) do
            for _, wheelData in ipairs(crawler.wheels or {}) do
                if wheelData.wheel ~= nil then crawlerWheels[wheelData.wheel] = true end
            end
        end
    end

    local rootNode = vehicle.components and vehicle.components[1] and vehicle.components[1].node
    local function getWheelLocalPos(wheelData)
        if rootNode ~= nil and wheelData ~= nil then
            local sampleNode = wheelData.driveNode or wheelData.node
            if sampleNode ~= nil then
                local x, _, z = localToLocal(sampleNode, rootNode, 0, 0, 0)
                return x or 0, z or 0
            end
        end
        return wheelData and wheelData.positionX or 0, wheelData and wheelData.positionZ or 0
    end

    local function pickBest(predicate)
        local bestIndex = nil
        local bestZ = -math.huge
        for i, wheel in ipairs(wheels) do
            local wheelData = resolveWheelRuntime(wheel)
            if isValidWheelData(wheelData) and (not crawlerOnly or crawlerWheels[wheel])
                and predicate(wheelData) then
                local _, z = getWheelLocalPos(wheelData)
                if bestIndex == nil or z > bestZ then
                    bestIndex = i
                    bestZ = z
                end
            end
        end
        return bestIndex
    end

    local bestIndex = pickBest(function(wheelData)
        local x = getWheelLocalPos(wheelData)
        return (wheelData.isLeft == false or x > 0) and wheelData.brakeFactor > 0
    end)

    if bestIndex == nil then
        bestIndex = pickBest(function(wheelData)
            local x = getWheelLocalPos(wheelData)
            return (wheelData.isLeft == false or x > 0)
        end)
    end

    if bestIndex == nil then
        bestIndex = pickBest(function(wheelData)
            return wheelData.brakeFactor > 0
        end)
    end

    if bestIndex == nil then
        bestIndex = pickBest(function(_)
            return true
        end)
    end

    spec_ads.wheelSeizureTargetWheel = bestIndex ~= nil and wheels[bestIndex] or nil
    spec_ads.wheelSeizureTargetIndex = bestIndex
    spec_ads.wheelSeizureTargetCrawlerOnly = crawlerOnly == true
    if bestIndex ~= nil then
        return resolveWheelRuntime(wheels[bestIndex])
    end
    return nil
end

-- ==========================================================
--                   DRIVING PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                   ENGINE_LIMP_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_LIMP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_LIMP_EFFECT:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_LIMP_EFFECT effect.")
    end
}

-- ----------------------------------------------------------
--                  BRAKE_FORCE_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.BRAKE_FORCE_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying BRAKE_FORCE_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing BRAKE_FORCE_MODIFIER effect.")
    end
}

-- ----------------------------------------------------------
--              STEERING_STATIC_BIAS_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.STEERING_STATIC_BIAS_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
    end
}

-- ----------------------------------------------------------
--             STEERING_SENSITIVITY_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.STEERING_SENSITIVITY_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
    end
}

-- ----------------------------------------------------------
--                  WHEEL_SEIZURE_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.WHEEL_SEIZURE_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
    end,
    remove = function(vehicle, handler)
        if vehicle.spec_AdvancedDamageSystem ~= nil then
            vehicle.spec_AdvancedDamageSystem.wheelSeizureTargetIndex = nil
            vehicle.spec_AdvancedDamageSystem.wheelSeizureTargetWheel = nil
            vehicle.spec_AdvancedDamageSystem.wheelSeizureTargetCrawlerOnly = nil
        end
    end
}

-- ----------------------------------------------------------
--                ENGINE_HESITATION_CHANCE
-- ----------------------------------------------------------

-- Filter only the two running chance handlers. Diagnostics, repairs and
-- other effects retain the full cached result. Both rules select the
-- shortest mean time, including the metadata of the selected source.
do
    local modeled = {
        INJECTOR_SET_FAILURE = true, HIGH_PRESSURE_FUEL_PUMP_FAILURE = true,
        INSUFFICIENT_FUEL_SUPPLY = true, FUEL_FILTER_CLOGGING = true, FUEL_LINE_AIR_LEAK = true,
        CYLINDER_PISTON_CRANKTRAIN_FAILURE = true, CYLINDER_HEAD_VALVE_TRAIN_FAILURE = true,
        ENGINE_WIRING_HARNESS_FAILURE = true
    }

    function M.resolveRunningChance(vehicle, id)
        local effect = M.resolveEffect(vehicle, id)
        local running = vehicle.spec_AdvancedDamageSystem.dieselAfterStart
        if not running or not effect or not effect.contributions then
            return effect
        end

        local best
        for _, part in ipairs(effect.contributions) do
            local source = part.source
            local covered = modeled[source.breakdownId]
                or (source.breakdownId == "ENGINE_CONTROL_UNIT_FAILURE" and not running.mechanical)
                or (source.kind == "wear"
                    and (source.componentId == "highPressureFuelPump" or source.componentId == "injectorSet"))
            if not covered and (not best or part.value < best.value) then best = part end
        end
        if best and best == effect.contributions[effect.winnerContributionIndex] then return effect end
        return best
    end
end

M.EffectRegistry.ENGINE_HESITATION_CHANCE.handler = {
    getEffectName = function() return "ENGINE_HESITATION_CHANCE" end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_HESITATION_CHANCE effect")

        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            local extra = M.getEffectRuntime(v, effectName)
            if not extra then return end
            if extra.status == "CHOKING" then
                local state = getEffectState(v, effectName)
                if not state then return end
                extra.timer = extra.timer + dt
                if extra.timer > state.extraData.duration then
                    if extra.cruiseState ~= 0 then v:setCruiseControlState(extra.cruiseState, true) end
                    extra.status, extra.timer, extra.cruiseState = "IDLE", 0, 0
                    extra.duration, extra.amplitude = nil, nil
                end
                return
            end
            if not v.isServer or extra.status ~= "IDLE" or not v:getIsMotorStarted() then return end
            local effect = M.resolveRunningChance(v, effectName)
            if not effect or effect.value <= 0 or v:getMotorLoadPercentage() <= effect.metadata.motorLoad
                or math.random() >= ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then return end

            extra.cruiseState = v:getCruiseControlState()
            if extra.cruiseState ~= 0 then v:setCruiseControlState(0, true) end
            extra.status = "CHOKING"
            -- A different source can win again before this interruption ends.
            if v.spec_AdvancedDamageSystem.dieselAfterStart then
                extra.duration = math.floor(effect.metadata.duration + 0.5)
                extra.amplitude = effect.metadata.amplitude
            end
            ADS_EffectSyncEvent.send(v, effectName, "CHOKING", 0, extra.duration, extra.amplitude)
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_HESITATION_CHANCE")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                     THROTTLE CONTROL
-- ----------------------------------------------------------

-- MR uses the incoming pedal for shift requests, clutch engagement and target
-- RPM. Its user throttle cap belongs at controlVehicle, after those decisions;
-- engine protection still limits the incoming pedal as before.
local function getThrottlePedalLimit(vehicle, allowFullThrottleOverride)
    local spec_ads = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec_ads == nil then
        return 1.0
    end

    local useFullThrottle = allowFullThrottleOverride == true and spec_ads.fullThrottleOverridePressed == true
    return useFullThrottle
        and 1.0
        or math.clamp(tonumber(spec_ads.acceleratorPedalLimit) or 1.0, 0.0, 1.0)
end

local function getEngineLimpAccelerationLimit(vehicle)
    return M.getEngineLimpScale(M.resolveEffect(vehicle, "ENGINE_LIMP_EFFECT"))
end

function ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, allowFullThrottleOverride)
    return math.min(getThrottlePedalLimit(vehicle, allowFullThrottleOverride),
        getEngineLimpAccelerationLimit(vehicle))
end

function ADS_VehiclePerformance.updateVehiclePhysics(vehicle, superFunc, axisForward, axisSide, doHandbrake, dt)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local capabilities = spec_ads and spec_ads.adsVehicleCapabilities
    if spec_ads == nil or (capabilities and capabilities.isElectricVehicle) then
        return superFunc(vehicle, axisForward, axisSide, doHandbrake, dt)
    end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local deferThrottleLimit = g_modIsLoaded ~= nil and g_modIsLoaded.MoreRealistic == true
        and motor ~= nil and motor.mrMinRot ~= nil
    local engineLimpLimit = deferThrottleLimit and getEngineLimpAccelerationLimit(vehicle) or 1.0
    local drivableSpec = vehicle.spec_drivable
    local cruiseControl = drivableSpec ~= nil and drivableSpec.cruiseControl or nil
    local cruiseControlState = cruiseControl ~= nil and cruiseControl.state or nil
    local isCruiseControlActive = cruiseControlState ~= nil
        and cruiseControlState ~= Drivable.CRUISECONTROL_STATE_OFF
    local isCruiseAcceleration = isCruiseControlActive and axisForward == 0
    local useLimitedCruiseAcceleration = isCruiseAcceleration
        and (not deferThrottleLimit or engineLimpLimit < 1.0)

    if useLimitedCruiseAcceleration then
        axisForward = deferThrottleLimit and engineLimpLimit
            or ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, false)
    end

    local brakeEffect = getEffectState(vehicle, "BRAKE_FORCE_MODIFIER")
    local hesitationEffect = getEffectState(vehicle, "ENGINE_HESITATION_CHANCE")
    local steeringStaticBiasEffect = M.resolveEffect(vehicle, "STEERING_STATIC_BIAS_EFFECT")
    local steeringSensitivityEffect = M.resolveEffect(vehicle, "STEERING_SENSITIVITY_MODIFIER")
    local wheelSeizureEffect = M.resolveEffect(vehicle, "WHEEL_SEIZURE_EFFECT")
    local isBraking = false
    local drivingMode = vehicle:getDirectionChangeMode()

    if hesitationEffect and hesitationEffect.extraData and hesitationEffect.extraData.status == "CHOKING" then
        axisForward = axisForward * math.max(1 - hesitationEffect.extraData.amplitude, 0)
    end

    if steeringSensitivityEffect ~= nil and steeringSensitivityEffect.value ~= nil then
        local value = math.max(tonumber(steeringSensitivityEffect.value) or 0, 0)
        local sensitivity = math.clamp(1 - value, 0.05, 1.0)
        axisSide = axisSide * sensitivity
    end

    if steeringStaticBiasEffect ~= nil and steeringStaticBiasEffect.value ~= nil then
        local value = math.abs(tonumber(steeringStaticBiasEffect.value) or 0)
        local leftBias = -math.clamp(value, 0, 1.0)
        local x = math.clamp(axisSide, -1.0, 1.0)

        if x < 0 then
            axisSide = (1 + leftBias) * x + leftBias
        else
            axisSide = (1 - leftBias) * x + leftBias
        end
        axisSide = math.clamp(axisSide, -1.0, 1.0)
    end

    -- Hydrostatic steering: the wheels follow only as fast as the steering oil allows.
    if vehicle.isServer and ADS_Hydraulic ~= nil then
        axisSide = ADS_Hydraulic.filterSteeringInput(vehicle, axisSide, dt)
    end

    local maxAllowedAcceleration = deferThrottleLimit and engineLimpLimit
        or ADS_VehiclePerformance.getMaxAllowedAcceleration(vehicle, true)

    if math.abs(axisForward) > maxAllowedAcceleration then
        if drivingMode == 2 then
            if axisForward > maxAllowedAcceleration then
                axisForward = maxAllowedAcceleration
            end
        else
            if math.sign(vehicle.movingDirection) == math.sign(axisForward) then
                if axisForward > 0 then
                    axisForward = maxAllowedAcceleration
                else
                    axisForward = -1 * maxAllowedAcceleration
                end
            end
        end
    end

    if brakeEffect and brakeEffect.value ~= 0 then
        if drivingMode == 2 then
            isBraking = axisForward < -0.01
        else
            isBraking = vehicle.movingDirection ~= 0 and axisForward ~= 0 and math.sign(vehicle.movingDirection) ~= math.sign(axisForward)
        end

        if isBraking then
            local modifier = math.max(0.01, 1 + brakeEffect.value)
            local origAxisForward = axisForward
            axisForward = axisForward * modifier
            if brakeEffect.extraData ~= nil and vehicle:getLastSpeed() < 15 then
                if not brakeEffect.extraData.soundPlayed and math.abs(origAxisForward) > 0.999 then
                    if math.random() < brakeEffect.value then
                        if ADS_Audio ~= nil then
                            ADS_Audio.playRandom(vehicle, "vehicle.brakes")
                        end
                    end
                    brakeEffect.extraData.soundPlayed = true
                    brakeEffect.extraData.timer = 1500
                end
            end
        end

        if brakeEffect.extraData ~= nil and (tonumber(brakeEffect.extraData.timer) or 0) > 0 then
            brakeEffect.extraData.timer = brakeEffect.extraData.timer - dt
        elseif brakeEffect.extraData ~= nil and brakeEffect.extraData.soundPlayed == true then
            brakeEffect.extraData.soundPlayed = false
            brakeEffect.extraData.timer = 0
        end
    end

    if useLimitedCruiseAcceleration then
        cruiseControl.state = Drivable.CRUISECONTROL_STATE_OFF
    end

    -- This transient cap exists only during the physics update, not in saved or
    -- networked state. Native cruise may generate the pedal downstream; its
    -- automatic input must not use the manual boost.
    local previousPhysicsThrottleLimit = spec_ads.physicsThrottlePedalLimit
    if deferThrottleLimit then
        spec_ads.physicsThrottlePedalLimit = getThrottlePedalLimit(vehicle, not isCruiseAcceleration)
    end
    local result = superFunc(vehicle, axisForward, axisSide, doHandbrake, dt)
    spec_ads.physicsThrottlePedalLimit = previousPhysicsThrottleLimit

    if useLimitedCruiseAcceleration then
        cruiseControl.state = cruiseControlState
    end

    if wheelSeizureEffect ~= nil and (tonumber(wheelSeizureEffect.value) or 0) > 0 and vehicle.isAddedToPhysics then
        local wheelData = getWheelSeizureTargetWheel(vehicle,
            wheelSeizureEffect.metadata ~= nil and wheelSeizureEffect.metadata.crawlerOnly == true)
        if wheelData ~= nil and wheelData.node ~= nil and wheelData.node ~= 0 and wheelData.wheelShape ~= nil and wheelData.wheelShape ~= 0 then
            local intensity = math.clamp(tonumber(wheelSeizureEffect.value) or 1.0, 0, 1.0)
            local baseBrakeForce = 0
            if vehicle.getBrakeForce ~= nil then
                baseBrakeForce = tonumber(vehicle:getBrakeForce()) or 0
            end
            if baseBrakeForce <= 0 and vehicle.spec_motorized ~= nil and vehicle.spec_motorized.motor ~= nil and vehicle.spec_motorized.motor.getBrakeForce ~= nil then
                baseBrakeForce = tonumber(vehicle.spec_motorized.motor:getBrakeForce()) or 0
            end
            baseBrakeForce = math.max(baseBrakeForce, 100)

            local lockBrakeForce = math.max(baseBrakeForce * intensity, 100)
            local lockDamping = math.max((tonumber(wheelData.rotationDamping) or 0) * (3 + 4 * intensity), 5)

            if wheelData.torqueTarget ~= nil then
                wheelData.torqueTarget.torque = 0
            end
            if wheelData.wheel ~= nil and wheelData.wheel ~= wheelData.torqueTarget then
                wheelData.wheel.torque = 0
            end
            setWheelShapeProps(
                wheelData.node,
                wheelData.wheelShape,
                0,
                lockBrakeForce,
                wheelData.steeringAngle or 0,
                lockDamping
            )
        end
    end

    return result
end

-- ==========================================================
--                  POWERTRAIN PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                 ENGINE_TORQUE_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_TORQUE_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_TORQUE_MODIFIER:", effectData.value)
        M.refreshMotorPerformance(vehicle, true)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_TORQUE_MODIFIER effect.")
        M.refreshMotorPerformance(vehicle, true)
    end
}

local function getAdsEngineTorque(motor, nextTorque, rpm)
    local baseTorque = nextTorque(motor, rpm)
    local vehicle = motor.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return baseTorque
    end
    return baseTorque * getMotorPerformanceScale(vehicle)
end

if VehicleMotor ~= nil and VehicleMotor.getTorqueCurveValue ~= nil then
    VehicleMotor.getTorqueCurveValue = Utils.overwrittenFunction(VehicleMotor.getTorqueCurveValue, getAdsEngineTorque)
end

-- ----------------------------------------------------------
--              PTO_TORQUE_TRANSFER_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.PTO_TORQUE_TRANSFER_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_TORQUE_TRANSFER_MODIFIER:", effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing PTO_TORQUE_TRANSFER_MODIFIER effect.")
    end
}

local ptoAggregationActive = false

local function evaluatePtoDemand(consumer, nextDemand, excludeVehicle, expected, ignoreTurnOnPeak, applyTransfer)
    local succeeded, demand, virtualMultiplier = pcall(nextDemand, consumer, excludeVehicle, expected, ignoreTurnOnPeak)
    if not succeeded then
        log_dbg("ERROR in PowerConsumer.getTotalConsumedPtoTorque hook:", tostring(demand))
        return 0, 1
    end
    if not applyTransfer then
        return demand, virtualMultiplier
    end

    local root = consumer
    if root ~= nil and root.getRootVehicle ~= nil then
        root = root:getRootVehicle()
    end
    local effect = M.resolveEffect(root, "PTO_TORQUE_TRANSFER_MODIFIER")
    if effect == nil then
        return demand, virtualMultiplier
    end
    return demand * math.max(0, 1 + (tonumber(effect.value) or 0)), virtualMultiplier
end

local function getAdsPtoDemand(consumer, nextDemand, excludeVehicle, expected, ignoreTurnOnPeak)
    local enclosingCalculation = ptoAggregationActive
    ptoAggregationActive = true
    -- Keep the whole aggregation protected, including root and effect resolution.
    local succeeded, demand, virtualMultiplier = pcall(
        evaluatePtoDemand, consumer, nextDemand, excludeVehicle, expected, ignoreTurnOnPeak, not enclosingCalculation
    )
    ptoAggregationActive = enclosingCalculation
    if not succeeded then
        error(demand, 0)
    end
    return demand, virtualMultiplier
end

if PowerConsumer ~= nil and PowerConsumer.getTotalConsumedPtoTorque ~= nil then
    PowerConsumer.getTotalConsumedPtoTorque = Utils.overwrittenFunction(PowerConsumer.getTotalConsumedPtoTorque, getAdsPtoDemand)
end

-- ----------------------------------------------------------
--               FUEL_CONSUMPTION_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.FUEL_CONSUMPTION_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying FUEL_CONSUMPTION_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing FUEL_CONSUMPTION_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.updateConsumers(vehicle, dt, accInput)
	local spec = vehicle.spec_motorized
	local idleFactor = 0.5
	local rpmPercentage = (spec.motor.lastMotorRpm - spec.motor.minRpm) / (spec.motor.maxRpm - spec.motor.minRpm)
	local rpmFactor = idleFactor + rpmPercentage * (1 - idleFactor)
	local loadFactor = math.max(spec.smoothedLoadPercentage * rpmPercentage, 0)
	local motorFactor = 0.5 * (0.2 * rpmFactor + 1.8 * loadFactor)
    local timeScale = 1

    if g_modIsLoaded ~= nil and g_modIsLoaded["FS25_ingameTimeOperatingHours"] then
        local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
        timeScale = (missionInfo and missionInfo.timeScale) or 1
        if timeScale <= 0 then
            timeScale = 1
        end
    end

    local fuelUsageFactors = {
        [1] = 1.0,
        [2] = 1.5,
        [3] = 2.5
    }

    local missionInfo = g_currentMission.missionInfo
    local usageFactor = fuelUsageFactors[missionInfo.fuelUsage] or 1.5

	local damage = vehicle:getVehicleDamage()

	if damage > 0 then
		usageFactor = usageFactor * (1 + damage * Motorized.DAMAGED_USAGE_INCREASE)
	end

    if vehicle.spec_AdvancedDamageSystem ~= nil then
        local fuelEffect = M.resolveEffect(vehicle, "FUEL_CONSUMPTION_MODIFIER")
        local adsFuelModifier = (fuelEffect and fuelEffect.value) or 0
        usageFactor = usageFactor * (1 + adsFuelModifier)
    end

	local redDieselFillType = FillType.RED_DIESEL
	for _, consumer in pairs(spec.consumers) do
		if consumer.permanentConsumption and consumer.usage > 0 then
			local used = usageFactor * motorFactor * consumer.usage * dt * timeScale

			if used ~= 0 then
				consumer.fillLevelToChange = consumer.fillLevelToChange + used

				if math.abs(consumer.fillLevelToChange) > 1 then
					local liters = consumer.fillLevelToChange
					consumer.fillLevelToChange = 0
					local fillType = vehicle:getFillUnitLastValidFillType(consumer.fillUnitIndex)
					local farmId = vehicle:getOwnerFarmId()
					local isDiesel = fillType == FillType.DIESEL or (redDieselFillType ~= nil and fillType == redDieselFillType)

					g_farmManager:updateFarmStats(farmId, "fuelUsage", liters)

					if missionInfo.helperBuyFuel and vehicle:getIsAIActive() and (isDiesel or fillType == FillType.DEF) then
						if isDiesel then
							local price = liters * g_currentMission.economyManager:getCostPerLiter(fillType) * 1.5

							g_farmManager:updateFarmStats(farmId, "expenses", price)
							g_currentMission:addMoney(-price, farmId, MoneyType.PURCHASE_FUEL, true)
						end

						liters = 0
					end

					if fillType == consumer.fillType then
						vehicle:addFillUnitFillLevel(farmId, consumer.fillUnitIndex, -liters, fillType, ToolType.UNDEFINED)
					end
				end

				-- The tank and farm settle whole batches; telemetry uses the current frame.
				local usage = used / dt * 1000 * 60 * 60
                if timeScale ~= 0 then
                    usage = usage / timeScale
                end

				if consumer.fillType == FillType.DIESEL or (redDieselFillType ~= nil and consumer.fillType == redDieselFillType)
					or consumer.fillType == FillType.ELECTRICCHARGE or consumer.fillType == FillType.METHANE then
					spec.lastFuelUsage = usage
				elseif consumer.fillType == FillType.DEF then
					spec.lastDefUsage = usage
				end
			end
		end
	end

	if spec.consumersByFillTypeName.AIR ~= nil then
		local consumer = spec.consumersByFillTypeName.AIR
		local fillType = vehicle:getFillUnitLastValidFillType(consumer.fillUnitIndex)

		if fillType == consumer.fillType then
			local usage = 0
			local direction = vehicle.movingDirection * vehicle:getReverserDirection()
			local forwardBrake = direction > 0 and accInput < 0
			local backwardBrake = direction < 0 and accInput > 0
			local brakeIsPressed = vehicle:getLastSpeed() > 1 and (forwardBrake or backwardBrake)

			if brakeIsPressed then
				local delta = math.abs(accInput) * dt * vehicle:getAirConsumerUsage() / 1000

				vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), consumer.fillUnitIndex, -delta, consumer.fillType, ToolType.UNDEFINED)

				usage = delta / dt * 1000
			end

			local fillLevelPercentage = vehicle:getFillUnitFillLevelPercentage(consumer.fillUnitIndex)

			if fillLevelPercentage < consumer.refillCapacityPercentage then
				consumer.doRefill = true
			elseif fillLevelPercentage == 1 then
				consumer.doRefill = false
			end

			if consumer.doRefill then
				local delta = consumer.refillLitersPerSecond / 1000 * dt

				vehicle:addFillUnitFillLevel(vehicle:getOwnerFarmId(), consumer.fillUnitIndex, delta, consumer.fillType, ToolType.UNDEFINED)

				usage = -delta / dt * 1000
			end

			spec.lastAirUsage = usage
		end
	end
end

function ADS_VehiclePerformance.updateConsumersOverwrite(vehicle, superFunc, dt, accInput)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads ~= nil then
        local effect = M.resolveEffect(vehicle, "FUEL_CONSUMPTION_MODIFIER")
        if effect ~= nil and effect.value ~= nil then
            return ADS_VehiclePerformance.updateConsumers(vehicle, dt, accInput)
        end
    end
    return superFunc(vehicle, dt, accInput)
end

-- ==========================================================
--                 TRANSMISSION PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--          TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT
-- ----------------------------------------------------------

local TORQUE_CONVERTER_LOCKUP = {
    MAX_TORQUE_LOSS = 0.60,
    LOCKUP_START_SPEED_RATIO = 0.15,
    LOCKUP_FULL_SPEED_RATIO = 0.30,
    LOAD_START = 0.35,
    LOAD_FULL = 0.85,
    ENGAGE_TAU_MS = 900,
    RELEASE_TAU_MS = 300,
    MAX_EXTRA_HEAT = 0.85
}

local function getTorqueConverterLockupTarget(vehicle, motor, effectValue)
    if ADS_Components == nil
        or ADS_Components.hasComponent == nil
        or not ADS_Components.hasComponent(vehicle, "torqueConverter")
        or getTransmissionType(vehicle) ~= AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
        or vehicle.getIsMotorStarted == nil
        or not vehicle:getIsMotorStarted() then
        return 0, 0, 0, false
    end

    local lastSpeed = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    local maximumSpeed = motor.transmissionDirection ~= nil and motor.transmissionDirection < 0
        and tonumber(motor:getMaximumBackwardSpeed())
        or tonumber(motor:getMaximumForwardSpeed())
    maximumSpeed = math.max((maximumSpeed or 0) * 3.6, 0.001)
    local speedRatio = math.clamp(lastSpeed / maximumSpeed, 0, 1)

    local stableGear = tonumber(motor.gear) ~= 0
        and math.abs(tonumber(motor.gearRatio) or 0) > 0.000001
        and (tonumber(motor.gearChangeTimer) or 0) <= 0
        and (tonumber(motor.groupChangeTimer) or 0) <= 0
        and (tonumber(motor.directionChangeTimer) or 0) <= 0
        and (tonumber(motor.clutchSlippingTimer) or 0) <= 0
        and (motor.getManualClutchPedal == nil or (tonumber(motor:getManualClutchPedal()) or 0) < 0.1)
    if not stableGear or speedRatio <= TORQUE_CONVERTER_LOCKUP.LOCKUP_START_SPEED_RATIO then
        return 0, speedRatio, 0, false
    end

    local accelerator = math.abs(tonumber(motor.lastAcceleratorPedal) or 0)
    if vehicle.getAccelerationAxis ~= nil then
        accelerator = math.max(accelerator, math.abs(tonumber(vehicle:getAccelerationAxis()) or 0))
    end
    local motorLoad = vehicle.getMotorLoadPercentage ~= nil
        and math.clamp(tonumber(vehicle:getMotorLoadPercentage()) or 0, 0, 1)
        or 0
    local spec = vehicle.spec_AdvancedDamageSystem
    local smoothedLoad = spec ~= nil and math.clamp(tonumber(spec.dynamicMotorLoad) or 0, 0, 1) or 0
    local demand = math.max(accelerator, motorLoad, smoothedLoad)
    local loadFactor = math.clamp(
        (demand - TORQUE_CONVERTER_LOCKUP.LOAD_START)
            / (TORQUE_CONVERTER_LOCKUP.LOAD_FULL - TORQUE_CONVERTER_LOCKUP.LOAD_START),
        0,
        1
    )
    local lockupFactor = math.clamp(
        (speedRatio - TORQUE_CONVERTER_LOCKUP.LOCKUP_START_SPEED_RATIO)
            / (TORQUE_CONVERTER_LOCKUP.LOCKUP_FULL_SPEED_RATIO
                - TORQUE_CONVERTER_LOCKUP.LOCKUP_START_SPEED_RATIO),
        0,
        1
    )
    local targetLoss = math.clamp(tonumber(effectValue) or 0, 0, 1)
        * TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS
        * lockupFactor
        * loadFactor
    return targetLoss, speedRatio, loadFactor, targetLoss > 0.0001
end

local function updateTorqueConverterLockupRuntime(vehicle, dt)
    local effectName = "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT"
    local effect = getEffectState(vehicle, effectName)
    local runtime = M.getEffectRuntime(vehicle, effectName)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if effect == nil or runtime == nil or motor == nil then
        return
    end

    local targetLoss, speedRatio, loadFactor, isInLockupZone = getTorqueConverterLockupTarget(
        vehicle,
        motor,
        effect.value
    )
    local appliedLoss = math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS)
    local tau = targetLoss > appliedLoss
        and TORQUE_CONVERTER_LOCKUP.ENGAGE_TAU_MS
        or TORQUE_CONVERTER_LOCKUP.RELEASE_TAU_MS
    local alpha = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) / math.max(tau, 1))
    appliedLoss = appliedLoss + (targetLoss - appliedLoss) * alpha
    if targetLoss == 0 and appliedLoss < 0.0001 then
        appliedLoss = 0
    end

    local motorRpm = math.abs(motor.getNonClampedMotorRpm ~= nil
        and (tonumber(motor:getNonClampedMotorRpm()) or 0)
        or (tonumber(motor.lastMotorRpm) or 0))
    local clutchRpm = math.abs(motor.getClutchRpm ~= nil and (tonumber(motor:getClutchRpm()) or 0) or 0)
    local rpmReference = math.max(motorRpm, tonumber(motor.minRpm) or 0, 1)
    local slipRatio = math.clamp(math.abs(motorRpm - clutchRpm) / rpmReference, 0, 1)

    runtime.targetTorqueLoss = targetLoss
    runtime.appliedTorqueLoss = appliedLoss
    runtime.speedRatio = speedRatio
    runtime.loadFactor = loadFactor
    runtime.slipRatio = slipRatio
    runtime.active = isInLockupZone and appliedLoss > 0.0001
    if appliedLoss == 0 then
        runtime.lossTorque = 0
        runtime.lostPowerHp = 0
    end
end

M.EffectRegistry.TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT:", effectData.value)
        addFuncToActive(vehicle, "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT", updateTorqueConverterLockupRuntime)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT effect.")
        local runtime = M.getEffectRuntime(vehicle, "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT")
        if runtime ~= nil then
            runtime.targetTorqueLoss = 0
            runtime.appliedTorqueLoss = 0
            runtime.speedRatio = 0
            runtime.loadFactor = 0
            runtime.slipRatio = 0
            runtime.lossTorque = 0
            runtime.lostPowerHp = 0
            runtime.active = false
        end
        removeFuncFromActive(vehicle, "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT")
    end
}

-- ----------------------------------------------------------
--             TRANSMISSION_INTERNAL_DRAG_EFFECT
-- ----------------------------------------------------------

-- Internal bearing and gear drag rises mostly with rotational speed.  A small
-- load floor is retained so the effect does not disappear entirely at light
-- throttle, but speed remains the dominant input.
local TRANSMISSION_INTERNAL_DRAG = {
    MAX_TORQUE_LOSS = 0.60,
    START_SPEED_RATIO = 0.05,
    FULL_SPEED_RATIO = 0.70,
    MIN_LOAD_FACTOR = 0.35,
    ENGAGE_TAU_MS = 700,
    RELEASE_TAU_MS = 250,
    MAX_EXTRA_HEAT = 0.18,
    IDLE_HEAT_FACTOR = 0.25
}

local function getTransmissionInternalDragTarget(vehicle, motor, effectValue)
    if vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return 0, 0, 0, 0, false
    end

    local maximumSpeed = motor.transmissionDirection ~= nil and motor.transmissionDirection < 0
        and tonumber(motor:getMaximumBackwardSpeed())
        or tonumber(motor:getMaximumForwardSpeed())
    maximumSpeed = math.max((maximumSpeed or 0) * 3.6, 0.001)
    local lastSpeed = vehicle.getLastSpeed ~= nil
        and math.abs(tonumber(vehicle:getLastSpeed()) or 0)
        or 0
    local speedRatio = math.clamp(lastSpeed / maximumSpeed, 0, 1)
    local speedFactor = math.clamp(
        (speedRatio - TRANSMISSION_INTERNAL_DRAG.START_SPEED_RATIO)
            / (TRANSMISSION_INTERNAL_DRAG.FULL_SPEED_RATIO - TRANSMISSION_INTERNAL_DRAG.START_SPEED_RATIO),
        0,
        1
    )
    local stableDrive = tonumber(motor.gear) ~= 0
        and math.abs(tonumber(motor.gearRatio) or 0) > 0.000001
        and (tonumber(motor.gearChangeTimer) or 0) <= 0
        and (tonumber(motor.groupChangeTimer) or 0) <= 0
        and (tonumber(motor.directionChangeTimer) or 0) <= 0
        and (tonumber(motor.clutchSlippingTimer) or 0) <= 0
    if not stableDrive or speedFactor <= 0 then
        return 0, speedRatio, speedFactor, 0, false
    end

    local accelerator = math.abs(tonumber(motor.lastAcceleratorPedal) or 0)
    if vehicle.getAccelerationAxis ~= nil then
        accelerator = math.max(accelerator, math.abs(tonumber(vehicle:getAccelerationAxis()) or 0))
    end
    local motorLoad = vehicle.getMotorLoadPercentage ~= nil
        and math.clamp(tonumber(vehicle:getMotorLoadPercentage()) or 0, 0, 1)
        or 0
    local spec = vehicle.spec_AdvancedDamageSystem
    local smoothedLoad = spec ~= nil and math.clamp(tonumber(spec.dynamicMotorLoad) or 0, 0, 1) or 0
    local loadFactor = math.max(
        TRANSMISSION_INTERNAL_DRAG.MIN_LOAD_FACTOR,
        math.max(accelerator, motorLoad, smoothedLoad)
    )
    local targetLoss = math.clamp(tonumber(effectValue) or 0, 0, 1)
        * TRANSMISSION_INTERNAL_DRAG.MAX_TORQUE_LOSS
        * speedFactor
        * loadFactor
    return targetLoss, speedRatio, speedFactor, loadFactor, targetLoss > 0.0001
end

local function updateTransmissionInternalDragRuntime(vehicle, dt)
    local effectName = "TRANSMISSION_INTERNAL_DRAG_EFFECT"
    local effect = getEffectState(vehicle, effectName)
    local runtime = M.getEffectRuntime(vehicle, effectName)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if effect == nil or runtime == nil or motor == nil then
        return
    end

    local targetLoss, speedRatio, speedFactor, loadFactor, active = getTransmissionInternalDragTarget(
        vehicle,
        motor,
        effect.value
    )
    local appliedLoss = math.clamp(
        tonumber(runtime.appliedTorqueLoss) or 0,
        0,
        TRANSMISSION_INTERNAL_DRAG.MAX_TORQUE_LOSS
    )
    local tau = targetLoss > appliedLoss
        and TRANSMISSION_INTERNAL_DRAG.ENGAGE_TAU_MS
        or TRANSMISSION_INTERNAL_DRAG.RELEASE_TAU_MS
    local alpha = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) / math.max(tau, 1))
    appliedLoss = appliedLoss + (targetLoss - appliedLoss) * alpha
    if targetLoss == 0 and appliedLoss < 0.0001 then
        appliedLoss = 0
    end

    runtime.targetTorqueLoss = targetLoss
    runtime.appliedTorqueLoss = appliedLoss
    runtime.speedRatio = speedRatio
    runtime.speedFactor = speedFactor
    runtime.loadFactor = loadFactor
    runtime.effectIntensity = math.clamp(tonumber(effect.value) or 0, 0, 1)
    runtime.active = active and appliedLoss > 0.0001
    if appliedLoss == 0 then
        runtime.lossTorque = 0
        runtime.lostPowerHp = 0
        runtime.extraHeat = 0
    end
end

M.EffectRegistry.TRANSMISSION_INTERNAL_DRAG_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TRANSMISSION_INTERNAL_DRAG_EFFECT:", effectData.value)
        addFuncToActive(vehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT", updateTransmissionInternalDragRuntime)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TRANSMISSION_INTERNAL_DRAG_EFFECT effect.")
        local runtime = M.getEffectRuntime(vehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT")
        if runtime ~= nil then
            runtime.targetTorqueLoss = 0
            runtime.appliedTorqueLoss = 0
            runtime.speedRatio = 0
            runtime.speedFactor = 0
            runtime.loadFactor = 0
            runtime.effectIntensity = 0
            runtime.lossTorque = 0
            runtime.lostPowerHp = 0
            runtime.extraHeat = 0
            runtime.active = false
        end
        removeFuncFromActive(vehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT")
    end
}

-- ----------------------------------------------------------
--                  FINAL DRIVE EFFECTS
-- ----------------------------------------------------------

local FINAL_DRIVE = {
    MAX_DRAG_TORQUE_LOSS = 0.60,
    DRAG_START_SPEED_RATIO = 0.02,
    DRAG_FULL_SPEED_RATIO = 0.75,
    DRAG_ENGAGE_TAU_MS = 650,
    DRAG_RELEASE_TAU_MS = 250,
    MAX_DRAG_HEAT = 0.10
}

-- Historical diagnostics cannot reproduce the live speed and load factors, so
-- this reports the maximum loss implied by each recorded effect intensity.
local TRANSMISSION_LOSS_DIAGNOSTIC_EFFECTS = {
    {id = "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT", maximumLoss = TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS},
    {id = "TRANSMISSION_INTERNAL_DRAG_EFFECT", maximumLoss = TRANSMISSION_INTERNAL_DRAG.MAX_TORQUE_LOSS},
    {id = "DRIVE_AXLE_DRAG_EFFECT", maximumLoss = FINAL_DRIVE.MAX_DRAG_TORQUE_LOSS},
    {id = "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT", maximumLoss = 1}
}

function M.estimateMaximumTransmissionLoss(activeEffects)
    local estimatedLoss = 0
    for _, definition in ipairs(TRANSMISSION_LOSS_DIAGNOSTIC_EFFECTS) do
        local effect = type(activeEffects) == "table" and activeEffects[definition.id] or nil
        local intensity = type(effect) == "table" and tonumber(effect.value) or nil
        if intensity ~= nil then
            estimatedLoss = estimatedLoss
                + math.clamp(intensity, 0, 1) * definition.maximumLoss
        end
    end
    return math.clamp(estimatedLoss, 0, 1)
end

local function getFinalDriveSpeedRatio(vehicle, motor)
    local maximumSpeed = motor.transmissionDirection ~= nil and motor.transmissionDirection < 0
        and tonumber(motor:getMaximumBackwardSpeed())
        or tonumber(motor:getMaximumForwardSpeed())
    maximumSpeed = math.max((maximumSpeed or 0) * 3.6, 0.001)

    -- Stock VehicleMotor documents differentialRotSpeed as rad/s; its virtual
    -- one-metre wheel means rad/s maps to m/s. More Realistic has used a
    -- millisecond-scaled variant, so pick the conversion that agrees with the
    -- available vehicle-speed signal rather than assuming either convention.
    local differentialRot = math.abs(tonumber(motor.differentialRotSpeed) or 0)
    local vehicleSpeed = vehicle.getLastSpeed ~= nil and math.abs(tonumber(vehicle:getLastSpeed()) or 0) or 0
    local stockDifferentialSpeed = differentialRot * 3.6
    local moreRealisticDifferentialSpeed = differentialRot * 3600
    local differentialSpeed = stockDifferentialSpeed
    if vehicleSpeed > 0.1
        and math.abs(moreRealisticDifferentialSpeed - vehicleSpeed)
            < math.abs(stockDifferentialSpeed - vehicleSpeed) then
        differentialSpeed = moreRealisticDifferentialSpeed
    end
    local speedKph = differentialSpeed > 0.01 and differentialSpeed or vehicleSpeed
    return math.clamp(speedKph / maximumSpeed, 0, 1), speedKph
end

local function getFinalDriveDragTarget(vehicle, motor, effectValue)
    if vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted() then
        return 0, 0, false
    end
    local speedRatio = getFinalDriveSpeedRatio(vehicle, motor)
    local speedFactor = math.clamp(
        (speedRatio - FINAL_DRIVE.DRAG_START_SPEED_RATIO)
            / (FINAL_DRIVE.DRAG_FULL_SPEED_RATIO - FINAL_DRIVE.DRAG_START_SPEED_RATIO),
        0,
        1
    )
    local stableDrive = tonumber(motor.gear) ~= 0 and math.abs(tonumber(motor.gearRatio) or 0) > 0.000001
    if not stableDrive or speedFactor <= 0 then
        return 0, speedRatio, false
    end
    local targetLoss = math.clamp(tonumber(effectValue) or 0, 0, 1)
        * FINAL_DRIVE.MAX_DRAG_TORQUE_LOSS * speedFactor
    return targetLoss, speedRatio, targetLoss > 0.0001
end

local function updateDriveAxleDragRuntime(vehicle, dt)
    local effect = getEffectState(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    local runtime = M.getEffectRuntime(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if effect == nil or runtime == nil or motor == nil then return end
    local targetLoss, speedRatio, active = getFinalDriveDragTarget(vehicle, motor, effect.value)
    local appliedLoss = math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, FINAL_DRIVE.MAX_DRAG_TORQUE_LOSS)
    local tau = targetLoss > appliedLoss and FINAL_DRIVE.DRAG_ENGAGE_TAU_MS or FINAL_DRIVE.DRAG_RELEASE_TAU_MS
    local alpha = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) / math.max(tau, 1))
    appliedLoss = appliedLoss + (targetLoss - appliedLoss) * alpha
    if targetLoss == 0 and appliedLoss < 0.0001 then appliedLoss = 0 end
    runtime.targetTorqueLoss = targetLoss
    runtime.appliedTorqueLoss = appliedLoss
    runtime.speedRatio = speedRatio
    runtime.active = active and appliedLoss > 0.0001
    if appliedLoss == 0 then runtime.lossTorque, runtime.lostPowerHp, runtime.extraHeat = 0, 0, 0 end
end

M.EffectRegistry.DRIVE_AXLE_DRAG_EFFECT.handler = {
    apply = function(vehicle)
        addFuncToActive(vehicle, "DRIVE_AXLE_DRAG_EFFECT", updateDriveAxleDragRuntime)
    end,
    remove = function(vehicle)
        local runtime = M.getEffectRuntime(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
        if runtime ~= nil then
            runtime.targetTorqueLoss, runtime.appliedTorqueLoss, runtime.speedRatio = 0, 0, 0
            runtime.lossTorque, runtime.lostPowerHp, runtime.extraHeat, runtime.active = 0, 0, 0, false
        end
        removeFuncFromActive(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    end
}

local function isFinalDriveUnderLoad(vehicle, motor)
    local speedRatio, speedKph = getFinalDriveSpeedRatio(vehicle, motor)
    local accelerator = math.abs(tonumber(motor.lastAcceleratorPedal) or 0)
    if vehicle.getAccelerationAxis ~= nil then accelerator = math.max(accelerator, math.abs(tonumber(vehicle:getAccelerationAxis()) or 0)) end
    local load = vehicle.getMotorLoadPercentage ~= nil and math.max(tonumber(vehicle:getMotorLoadPercentage()) or 0, 0) or 0
    return speedKph > 1 and speedRatio > 0 and math.max(accelerator, load) > 0.1
end

M.EffectRegistry.DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT.handler = {
    getEffectName = function() return "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT" end,
    apply = function(vehicle, effectData, handler)
        local effectName = handler.getEffectName()
        addFuncToActive(vehicle, effectName, function(v, dt)
            local effect = getEffectState(v, effectName)
            local motor = v.getMotor ~= nil and v:getMotor() or nil
            if effect == nil or motor == nil then return end
            local runtime = effect.extraData
            runtime.status = tostring(runtime.status or "IDLE")
            runtime.timer = math.max(tonumber(runtime.timer) or 0, 0)
            runtime.amplitude = math.clamp(tonumber(effect.metadata.amplitude) or 0, 0, 1)
            if runtime.status == "INTERRUPTING" then
                runtime.timer = runtime.timer - math.max(tonumber(dt) or 0, 0)
                if runtime.timer <= 0 then runtime.timer, runtime.status = 0, "IDLE" end
            elseif v.isServer and v.getIsMotorStarted ~= nil and v:getIsMotorStarted()
                and isFinalDriveUnderLoad(v, motor)
                and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                runtime.status = "INTERRUPTING"
                runtime.timer = math.max(tonumber(effect.metadata.duration) or 0, 1)
                -- Backlash taken up under load: a heavy driveline clunk.
                playBreakdownSound(v, "vehicle.drivelineClunk" .. math.random(1, M.DRIVELINE_CLUNK_VARIANTS))
                if ADS_EffectSyncEvent ~= nil and ADS_EffectSyncEvent.send ~= nil then
                    ADS_EffectSyncEvent.send(v, effectName, runtime.status, runtime.timer, 0, runtime.amplitude)
                end
            end
            runtime.active = runtime.status == "INTERRUPTING" and runtime.timer > 0
        end)
    end,
    remove = function(vehicle, handler)
        local runtime = M.getEffectRuntime(vehicle, handler.getEffectName())
        if runtime ~= nil then
            runtime.status, runtime.timer, runtime.amplitude, runtime.active = "IDLE", 0, 0, false
            runtime.lossTorque, runtime.lostPowerHp = 0, 0
        end
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

M.EffectRegistry.FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT.handler = {
    apply = function(vehicle)
        addFuncToActive(vehicle, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT", function(v)
            local effect = getEffectState(v, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
            local runtime = M.getEffectRuntime(v, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
            if effect ~= nil and runtime ~= nil then
                runtime.appliedTorqueLoss = math.clamp(tonumber(effect.value) or 0, 0, 1)
                runtime.active = runtime.appliedTorqueLoss > 0
            end
        end)
    end,
    remove = function(vehicle)
        local runtime = M.getEffectRuntime(vehicle, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
        if runtime ~= nil then
            runtime.appliedTorqueLoss, runtime.lossTorque, runtime.lostPowerHp, runtime.active = 0, 0, 0, false
        end
        removeFuncFromActive(vehicle, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
    end
}

-- ----------------------------------------------------------
--                    CVT_SLIP_EFFECT
-- ----------------------------------------------------------

-- The existing ratio behavior below represents belt/chain slip while pulling
-- away. Once the vehicle is moving, a failed variator instead dissipates the
-- requested drive torque as heat, so traction falls without forcing a ratio.
local CVT_UPPER_SLIP = {
    MAX_TORQUE_LOSS = 1.00,
    START_SPEED_RATIO = 0.35,
    FULL_SPEED_RATIO = 0.65,
    LOAD_START = 0.25,
    LOAD_FULL = 0.80,
    ENGAGE_TAU_MS = 750,
    RELEASE_TAU_MS = 250,
    MAX_EXTRA_HEAT = 1.00
}

TRANSMISSION_LOSS_DIAGNOSTIC_EFFECTS[#TRANSMISSION_LOSS_DIAGNOSTIC_EFFECTS + 1] = {
    id = "CVT_SLIP_EFFECT", maximumLoss = CVT_UPPER_SLIP.MAX_TORQUE_LOSS
}

local function getCvtUpperSlipTarget(vehicle, motor, effectValue)
    if ADS_Components == nil
        or ADS_Components.hasComponent == nil
        or not ADS_Components.hasComponent(vehicle, "cvtVariator")
        or not isVariableTransmission(vehicle)
        or vehicle.getIsMotorStarted == nil
        or not vehicle:getIsMotorStarted() then
        return 0, 0, 0, false
    end

    local maximumSpeed = motor.transmissionDirection ~= nil and motor.transmissionDirection < 0
        and tonumber(motor:getMaximumBackwardSpeed())
        or tonumber(motor:getMaximumForwardSpeed())
    maximumSpeed = math.max((maximumSpeed or 0) * 3.6, 0.001)
    local speedRatio = math.clamp(math.abs(tonumber(vehicle:getLastSpeed()) or 0) / maximumSpeed, 0, 1)
    -- A VARIABLE transmission can keep the discrete gear index at zero while
    -- it continuously carries torque through its active ratio range.
    local hasActiveRatio = math.abs(tonumber(motor.gearRatio) or 0) > 0.000001
        and (math.abs(tonumber(motor.minForwardGearRatio) or 0) > 0.000001
            or math.abs(tonumber(motor.maxForwardGearRatio) or 0) > 0.000001)
    local stableDrive = hasActiveRatio
        and (tonumber(motor.gearChangeTimer) or 0) <= 0
        and (tonumber(motor.groupChangeTimer) or 0) <= 0
        and (tonumber(motor.directionChangeTimer) or 0) <= 0
        and (tonumber(motor.clutchSlippingTimer) or 0) <= 0
    if not stableDrive or speedRatio <= CVT_UPPER_SLIP.START_SPEED_RATIO then
        return 0, speedRatio, 0, false
    end

    local accelerator = math.abs(tonumber(motor.lastAcceleratorPedal) or 0)
    if vehicle.getAccelerationAxis ~= nil then
        accelerator = math.max(accelerator, math.abs(tonumber(vehicle:getAccelerationAxis()) or 0))
    end
    local motorLoad = vehicle.getMotorLoadPercentage ~= nil
        and math.clamp(tonumber(vehicle:getMotorLoadPercentage()) or 0, 0, 1)
        or 0
    local spec = vehicle.spec_AdvancedDamageSystem
    local smoothedLoad = spec ~= nil and math.clamp(tonumber(spec.dynamicMotorLoad) or 0, 0, 1) or 0
    local loadFactor = math.clamp(
        (math.max(accelerator, motorLoad, smoothedLoad) - CVT_UPPER_SLIP.LOAD_START)
            / (CVT_UPPER_SLIP.LOAD_FULL - CVT_UPPER_SLIP.LOAD_START),
        0,
        1
    )
    local speedFactor = math.clamp(
        (speedRatio - CVT_UPPER_SLIP.START_SPEED_RATIO)
            / (CVT_UPPER_SLIP.FULL_SPEED_RATIO - CVT_UPPER_SLIP.START_SPEED_RATIO),
        0,
        1
    )
    local targetLoss = math.clamp(tonumber(effectValue) or 0, 0, 1)
        * CVT_UPPER_SLIP.MAX_TORQUE_LOSS * speedFactor * loadFactor
    return targetLoss, speedRatio, loadFactor, targetLoss > 0.0001
end

local function updateCvtUpperSlipRuntime(vehicle, dt)
    local effectName = "CVT_SLIP_EFFECT"
    local effect = getEffectState(vehicle, effectName)
    local runtime = M.getEffectRuntime(vehicle, effectName)
    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if effect == nil or runtime == nil or motor == nil then
        return
    end

    local targetLoss, speedRatio, loadFactor, active = getCvtUpperSlipTarget(vehicle, motor, effect.value)
    local appliedLoss = math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, CVT_UPPER_SLIP.MAX_TORQUE_LOSS)
    local tau = targetLoss > appliedLoss and CVT_UPPER_SLIP.ENGAGE_TAU_MS or CVT_UPPER_SLIP.RELEASE_TAU_MS
    local alpha = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) / math.max(tau, 1))
    appliedLoss = appliedLoss + (targetLoss - appliedLoss) * alpha
    if targetLoss == 0 and appliedLoss < 0.0001 then
        appliedLoss = 0
    end

    runtime.targetTorqueLoss = targetLoss
    runtime.appliedTorqueLoss = appliedLoss
    runtime.speedRatio = speedRatio
    runtime.loadFactor = loadFactor
    runtime.upperSlipActive = active and appliedLoss > 0.0001
    if runtime.upperSlipActive ~= true then
        runtime.extraHeat = 0
    end
    if appliedLoss == 0 then
        runtime.lossTorque = 0
        runtime.lostPowerHp = 0
        runtime.extraHeat = 0
    end
end

M.EffectRegistry.CVT_SLIP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_SLIP_EFFECT:", effectData.value)
        addFuncToActive(vehicle, "CVT_SLIP_EFFECT", updateCvtUpperSlipRuntime)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing CVT_SLIP_EFFECT effect.")
        local runtime = M.getEffectRuntime(vehicle, "CVT_SLIP_EFFECT")
        if runtime ~= nil then
            runtime.targetTorqueLoss = 0
            runtime.appliedTorqueLoss = 0
            runtime.speedRatio = 0
            runtime.loadFactor = 0
            runtime.lossTorque = 0
            runtime.lostPowerHp = 0
            runtime.extraHeat = 0
            runtime.upperSlipActive = false
        end
        local motor = vehicle:getMotor()
        if motor ~= nil then
            motor:setExternalTorqueVirtualMultiplicator(1)
        end
        removeFuncFromActive(vehicle, "CVT_SLIP_EFFECT")
    end
}

function M.controlVehicleOverwrite(vehicle, superFunc, acceleratorPedal, maxSpeed, maxAcceleration,
        minMotorRotSpeed, maxMotorRotSpeed, maxMotorRotAcceleration, minGearRatio, maxGearRatio,
        maxClutchTorque, neededPtoTorque)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local capabilities = spec_ads and spec_ads.adsVehicleCapabilities
    if capabilities and capabilities.isElectricVehicle then
        return superFunc(vehicle, acceleratorPedal, maxSpeed, maxAcceleration,
            minMotorRotSpeed, maxMotorRotSpeed, maxMotorRotAcceleration, minGearRatio, maxGearRatio,
            maxClutchTorque, neededPtoTorque)
    end
    local throttleLimit = spec_ads ~= nil and spec_ads.physicsThrottlePedalLimit or nil
    if throttleLimit ~= nil and (tonumber(maxSpeed) or 0) > 0
        and (tonumber(maxAcceleration) or 0) > 0
        and (math.abs(tonumber(minGearRatio) or 0) > 0.000001
            or math.abs(tonumber(maxGearRatio) or 0) > 0.000001) then
        -- Keep MR's RPM, ratio and clutch decisions intact. Apply the cap before
        -- parasitic-loss calculations so they use the physical pedal as well.
        acceleratorPedal = math.clamp(acceleratorPedal, -throttleLimit, throttleLimit)
    end
    local runtime = M.getEffectRuntime(vehicle, "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT")
    if runtime ~= nil then
        runtime.lossTorque = 0
        runtime.lostPowerHp = 0
    end
    local cvtRuntime = M.getEffectRuntime(vehicle, "CVT_SLIP_EFFECT")
    if cvtRuntime ~= nil then
        cvtRuntime.lossTorque = 0
        cvtRuntime.lostPowerHp = 0
    end
    local internalDragRuntime = M.getEffectRuntime(vehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT")
    if internalDragRuntime ~= nil then
        internalDragRuntime.lossTorque = 0
        internalDragRuntime.lostPowerHp = 0
    end
    local finalDriveDragRuntime = M.getEffectRuntime(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    local finalDriveInterruptionRuntime = M.getEffectRuntime(vehicle, "DRIVE_AXLE_TORQUE_INTERRUPTION_EFFECT")
    local finalDriveTransferRuntime = M.getEffectRuntime(vehicle, "FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT")
    for _, finalDriveRuntime in pairs({
        drag = finalDriveDragRuntime,
        interruption = finalDriveInterruptionRuntime,
        transfer = finalDriveTransferRuntime
    }) do
        if finalDriveRuntime ~= nil then
            finalDriveRuntime.lossTorque = 0
            finalDriveRuntime.lostPowerHp = 0
        end
    end

    local isDriveCall = runtime ~= nil
        and runtime.active == true
        and (tonumber(maxSpeed) or 0) > 0
        and (tonumber(maxAcceleration) or 0) > 0
        and (math.abs(tonumber(minGearRatio) or 0) > 0.000001
            or math.abs(tonumber(maxGearRatio) or 0) > 0.000001)
    if isDriveCall then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local accelerator = math.clamp(math.abs(tonumber(acceleratorPedal) or 0), 0, 1)
        local appliedLoss = math.clamp(
            tonumber(runtime.appliedTorqueLoss) or 0,
            0,
            TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS
        )
        if motor ~= nil and accelerator > 0 and appliedLoss > 0 then
            local rpm = math.clamp(
                math.abs(motor.getNonClampedMotorRpm ~= nil
                    and (tonumber(motor:getNonClampedMotorRpm()) or 0)
                    or (tonumber(motor.lastMotorRpm) or 0)),
                tonumber(motor.minRpm) or 0,
                tonumber(motor.maxRpm) or math.huge
            )
            local curveTorque = motor.getTorqueCurveValue ~= nil
                and math.max(tonumber(motor:getTorqueCurveValue(rpm)) or 0, 0)
                or math.max(tonumber(motor.peakMotorTorque) or 0, 0)
            local lossTorque = curveTorque * accelerator * appliedLoss
            local motorRotSpeed = math.max(tonumber(motor.motorRotSpeed) or rpm * math.pi / 30, 0)
            runtime.lossTorque = lossTorque
            runtime.lostPowerHp = lossTorque * motorRotSpeed * 1.36
            neededPtoTorque = (tonumber(neededPtoTorque) or 0) + lossTorque
        end
    end

    local isCvtDriveCall = cvtRuntime ~= nil
        and cvtRuntime.upperSlipActive == true
        and (tonumber(maxSpeed) or 0) > 0
        and (tonumber(maxAcceleration) or 0) > 0
        and (math.abs(tonumber(minGearRatio) or 0) > 0.000001
            or math.abs(tonumber(maxGearRatio) or 0) > 0.000001)
    if isCvtDriveCall then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local accelerator = math.clamp(math.abs(tonumber(acceleratorPedal) or 0), 0, 1)
        local appliedLoss = math.clamp(tonumber(cvtRuntime.appliedTorqueLoss) or 0, 0, CVT_UPPER_SLIP.MAX_TORQUE_LOSS)
        if motor ~= nil and accelerator > 0 and appliedLoss > 0 then
            local rpm = math.clamp(
                math.abs(motor.getNonClampedMotorRpm ~= nil
                    and (tonumber(motor:getNonClampedMotorRpm()) or 0)
                    or (tonumber(motor.lastMotorRpm) or 0)),
                tonumber(motor.minRpm) or 0,
                tonumber(motor.maxRpm) or math.huge
            )
            local curveTorque = motor.getTorqueCurveValue ~= nil
                and math.max(tonumber(motor:getTorqueCurveValue(rpm)) or 0, 0)
                or math.max(tonumber(motor.peakMotorTorque) or 0, 0)
            local lossTorque = curveTorque * accelerator * appliedLoss
            local motorRotSpeed = math.max(tonumber(motor.motorRotSpeed) or rpm * math.pi / 30, 0)
            cvtRuntime.lossTorque = lossTorque
            cvtRuntime.lostPowerHp = lossTorque * motorRotSpeed * 1.36
            neededPtoTorque = (tonumber(neededPtoTorque) or 0) + lossTorque
        end
    end

    local isInternalDragDriveCall = internalDragRuntime ~= nil
        and internalDragRuntime.active == true
        and (tonumber(maxSpeed) or 0) > 0
        and (tonumber(maxAcceleration) or 0) > 0
        and (math.abs(tonumber(minGearRatio) or 0) > 0.000001
            or math.abs(tonumber(maxGearRatio) or 0) > 0.000001)
    if isInternalDragDriveCall then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local accelerator = math.clamp(math.abs(tonumber(acceleratorPedal) or 0), 0, 1)
        local appliedLoss = math.clamp(
            tonumber(internalDragRuntime.appliedTorqueLoss) or 0,
            0,
            TRANSMISSION_INTERNAL_DRAG.MAX_TORQUE_LOSS
        )
        if motor ~= nil and accelerator > 0 and appliedLoss > 0 then
            local rpm = math.clamp(
                math.abs(motor.getNonClampedMotorRpm ~= nil
                    and (tonumber(motor:getNonClampedMotorRpm()) or 0)
                    or (tonumber(motor.lastMotorRpm) or 0)),
                tonumber(motor.minRpm) or 0,
                tonumber(motor.maxRpm) or math.huge
            )
            local curveTorque = motor.getTorqueCurveValue ~= nil
                and math.max(tonumber(motor:getTorqueCurveValue(rpm)) or 0, 0)
                or math.max(tonumber(motor.peakMotorTorque) or 0, 0)
            local lossTorque = curveTorque * accelerator * appliedLoss
            local motorRotSpeed = math.max(tonumber(motor.motorRotSpeed) or rpm * math.pi / 30, 0)
            internalDragRuntime.lossTorque = lossTorque
            internalDragRuntime.lostPowerHp = lossTorque * motorRotSpeed * 1.36
            neededPtoTorque = (tonumber(neededPtoTorque) or 0) + lossTorque
        end
    end

    local isFinalDriveCall = (tonumber(maxSpeed) or 0) > 0
        and (tonumber(maxAcceleration) or 0) > 0
        and (math.abs(tonumber(minGearRatio) or 0) > 0.000001
            or math.abs(tonumber(maxGearRatio) or 0) > 0.000001)
    if isFinalDriveCall then
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local accelerator = math.clamp(math.abs(tonumber(acceleratorPedal) or 0), 0, 1)
        local dragLoss = finalDriveDragRuntime ~= nil and finalDriveDragRuntime.active == true
            and math.clamp(tonumber(finalDriveDragRuntime.appliedTorqueLoss) or 0, 0, FINAL_DRIVE.MAX_DRAG_TORQUE_LOSS)
            or 0
        local interruptionLoss = finalDriveInterruptionRuntime ~= nil and finalDriveInterruptionRuntime.active == true
            and math.clamp(tonumber(finalDriveInterruptionRuntime.amplitude) or 0, 0, 1)
            or 0
        local transferLoss = finalDriveTransferRuntime ~= nil and finalDriveTransferRuntime.active == true
            and math.clamp(tonumber(finalDriveTransferRuntime.appliedTorqueLoss) or 0, 0, 1)
            or 0
        local combinedLoss = 1 - (1 - dragLoss) * (1 - interruptionLoss) * (1 - transferLoss)
        if motor ~= nil and accelerator > 0 and combinedLoss > 0 then
            local rpm = math.clamp(
                math.abs(motor.getNonClampedMotorRpm ~= nil
                    and (tonumber(motor:getNonClampedMotorRpm()) or 0)
                    or (tonumber(motor.lastMotorRpm) or 0)),
                tonumber(motor.minRpm) or 0,
                tonumber(motor.maxRpm) or math.huge
            )
            local curveTorque = motor.getTorqueCurveValue ~= nil
                and math.max(tonumber(motor:getTorqueCurveValue(rpm)) or 0, 0)
                or math.max(tonumber(motor.peakMotorTorque) or 0, 0)
            local lossTorque = curveTorque * accelerator * combinedLoss
            local motorRotSpeed = math.max(tonumber(motor.motorRotSpeed) or rpm * math.pi / 30, 0)
            neededPtoTorque = (tonumber(neededPtoTorque) or 0) + lossTorque
            local function recordFinalDriveLoss(runtime, lossFraction)
                if runtime ~= nil and lossFraction > 0 then
                    local partTorque = curveTorque * accelerator * lossFraction
                    runtime.lossTorque = partTorque
                    runtime.lostPowerHp = partTorque * motorRotSpeed * 1.36
                end
            end
            recordFinalDriveLoss(finalDriveDragRuntime, dragLoss)
            recordFinalDriveLoss(finalDriveInterruptionRuntime, interruptionLoss)
            recordFinalDriveLoss(finalDriveTransferRuntime, transferLoss)
        end
    end

    -- Transmission tuning is applied at the physics funnel so the effective
    -- ratio reaches exactly the same place as the clutch, CVT and final-drive
    -- failure ratios. Only positive (forward) ratios are scaled, neutral and
    -- reverse calls stay untouched.
    -- Under MoreRealistic the tuning is applied in getAdsGearRatioLimits:
    -- MR smooths each engagement from the ratio it last passed here, so a
    -- factor applied at this point would feed back into itself every frame.
    local ratioFactor = M.getTransmissionRatioFactor(vehicle)
    if ratioFactor ~= 1.0 and M._mrGearRatioLimitsHookInstalled ~= true then
        if minGearRatio ~= nil and minGearRatio > 0 then
            minGearRatio = minGearRatio * ratioFactor
        end
        if maxGearRatio ~= nil and maxGearRatio > 0 then
            maxGearRatio = maxGearRatio * ratioFactor
        end
    end

    local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor ~= nil then
        -- Transient feedback provenance, not saved/networked vehicle state.
        -- Neutral/reverse calls reset the factor for their physics feedback.
        motor.adsTransmissionRatioPhysicsFactor = (tonumber(maxGearRatio) or 0) > 0
            and ratioFactor or 1.0
    end

    if vehicle.isServer == true and ADS_Hydraulic ~= nil and ADS_Hydraulic.getAutoThrottleRpm ~= nil then
        local boostRpm = ADS_Hydraulic.getAutoThrottleRpm(vehicle)
        if boostRpm > 0 then
            local boostRot = boostRpm * math.pi / 30
            local isStationaryCall = (tonumber(maxSpeed) or 0) <= 0
                or math.abs(tonumber(acceleratorPedal) or 0) <= 0.001
            local isCvtCall = math.abs((tonumber(minGearRatio) or 0) - (tonumber(maxGearRatio) or 0)) > 0.001
            if isStationaryCall or isCvtCall or maxMotorRotSpeed == math.huge then
                minMotorRotSpeed = math.max(tonumber(minMotorRotSpeed) or 0, boostRot)
                if maxMotorRotSpeed ~= nil and maxMotorRotSpeed < minMotorRotSpeed then
                    maxMotorRotSpeed = minMotorRotSpeed
                end
            end
        end
    end

    return superFunc(vehicle, acceleratorPedal, maxSpeed, maxAcceleration,
        minMotorRotSpeed, maxMotorRotSpeed, maxMotorRotAcceleration, minGearRatio, maxGearRatio,
        maxClutchTorque, neededPtoTorque)
end

function M.getTorqueConverterLockupSlipHeat(vehicle, motor, motorLoad, heatRange)
    local runtime = M.getEffectRuntime(vehicle, "TORQUE_CONVERTER_LOCKUP_SLIP_EFFECT")
    if runtime == nil or runtime.active ~= true then
        return 0, 0, 0, 0, 0, 0
    end

    local torqueLoss = math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS)
    local slipRatio = math.clamp(tonumber(runtime.slipRatio) or 0, 0, 1)
    local loadFactor = math.clamp(math.max(
        tonumber(runtime.loadFactor) or 0,
        tonumber(motorLoad) or 0
    ), 0, 1)
    local lossTorque = math.max(tonumber(runtime.lossTorque) or 0, 0)
    local lostPowerHp = math.max(tonumber(runtime.lostPowerHp) or 0, 0)
    local peakPowerHp = math.max((tonumber(motor.peakMotorPower) or 0) * 1.36, 0.001)
    local normalizedLostPower = math.clamp(
        lostPowerHp / peakPowerHp / TORQUE_CONVERTER_LOCKUP.MAX_TORQUE_LOSS,
        0,
        1
    )
    local extraHeat = math.max(tonumber(heatRange) or 0, 0)
        * TORQUE_CONVERTER_LOCKUP.MAX_EXTRA_HEAT
        * normalizedLostPower
    return extraHeat, torqueLoss, slipRatio, loadFactor, lossTorque, lostPowerHp
end

function M.getTransmissionInternalDragHeat(vehicle, heatRange)
    local runtime = M.getEffectRuntime(vehicle, "TRANSMISSION_INTERNAL_DRAG_EFFECT")
    if runtime == nil or runtime.active ~= true then
        return 0, 0, 0, 0, 0
    end

    local speedRatio = math.clamp(tonumber(runtime.speedRatio) or 0, 0, 1)
    local speedFactor = math.clamp(tonumber(runtime.speedFactor) or 0, 0, 1)
    local effectIntensity = math.clamp(tonumber(runtime.effectIntensity) or 0, 0, 1)
    -- Bearing and gear losses produce heat whenever the transmission rotates;
    -- unlike clutch slip, this baseline does not require applied drive torque.
    local extraHeat = math.max(tonumber(heatRange) or 0, 0)
        * TRANSMISSION_INTERNAL_DRAG.MAX_EXTRA_HEAT
        * effectIntensity
        * (TRANSMISSION_INTERNAL_DRAG.IDLE_HEAT_FACTOR
            + (1 - TRANSMISSION_INTERNAL_DRAG.IDLE_HEAT_FACTOR) * speedFactor)
    runtime.extraHeat = extraHeat
    return extraHeat,
        math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, TRANSMISSION_INTERNAL_DRAG.MAX_TORQUE_LOSS),
        speedRatio,
        speedFactor,
        math.max(tonumber(runtime.lostPowerHp) or 0, 0)
end

function M.getDriveAxleDragHeat(vehicle, heatRange)
    local runtime = M.getEffectRuntime(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    if runtime == nil or runtime.active ~= true then return 0 end
    local effect = M.resolveEffect(vehicle, "DRIVE_AXLE_DRAG_EFFECT")
    if effect == nil then return 0 end
    -- Drive-axle / final-drive drag is dissipated into the shared transmission-oil thermal mass.
    local extraHeat = math.max(tonumber(heatRange) or 0, 0)
        * FINAL_DRIVE.MAX_DRAG_HEAT
        * math.clamp(tonumber(effect.value) or 0, 0, 1)
        * math.clamp(tonumber(runtime.speedRatio) or 0, 0, 1)
    runtime.extraHeat = extraHeat
    return extraHeat
end
M.getFinalDriveDragHeat = M.getDriveAxleDragHeat

function M.getCvtUpperSlipHeat(vehicle, motor, heatRange)
    local runtime = M.getEffectRuntime(vehicle, "CVT_SLIP_EFFECT")
    if runtime == nil or runtime.upperSlipActive ~= true then
        return 0, 0, 0, 0, 0, 0, 0
    end

    local torqueLoss = math.clamp(tonumber(runtime.appliedTorqueLoss) or 0, 0, CVT_UPPER_SLIP.MAX_TORQUE_LOSS)
    local speedRatio = math.clamp(tonumber(runtime.speedRatio) or 0, 0, 1)
    local loadFactor = math.clamp(tonumber(runtime.loadFactor) or 0, 0, 1)
    local lossTorque = math.max(tonumber(runtime.lossTorque) or 0, 0)
    local lostPowerHp = math.max(tonumber(runtime.lostPowerHp) or 0, 0)
    local peakPowerHp = math.max((tonumber(motor.peakMotorPower) or 0) * 1.36, 0.001)
    local extraHeat = math.max(tonumber(heatRange) or 0, 0)
        * CVT_UPPER_SLIP.MAX_EXTRA_HEAT
        * math.clamp(lostPowerHp / peakPowerHp, 0, 1)
    runtime.extraHeat = extraHeat
    local commandedLoss = math.clamp(tonumber(runtime.targetTorqueLoss) or 0, 0, CVT_UPPER_SLIP.MAX_TORQUE_LOSS)
    return extraHeat, torqueLoss, commandedLoss, speedRatio, loadFactor, lossTorque, lostPowerHp
end

-- ----------------------------------------------------------
--                    CLUTCH_SLIP_EFFECT
-- ----------------------------------------------------------

-- Worn clutch pack: it holds (1 - value) of the engine torque. Above that the
-- pack slips; the slip is expressed as a higher effective ratio, so the engine
-- flares while the wheels lag behind. The target is sampled in the 100 ms
-- effect timer; getMinMaxGearRatio only applies the cached factor.
local CLUTCH_PACK_SLIP = {
    MIN_CAPACITY = 0.05,
    MAX_RATIO_GAIN = 1.00,   -- full overload: up to twice the engine speed
    MAX_RPM_SHARE = 0.95,    -- stay below the pedal target (MR cuts throttle above)
    MIN_PEDAL = 0.05,
    ENGAGE_TAU_MS = 400,
    RELEASE_TAU_MS = 300
}

local function getClutchPackSlipTarget(vehicle, motor, value)
    if vehicle.getIsMotorStarted == nil or not vehicle:getIsMotorStarted()
        or vehicle.getMotorLoadPercentage == nil then
        return 0
    end
    local ratio = tonumber(motor.minGearRatio) or 0
    if ratio == 0 or (tonumber(motor.gear) or 0) == 0
        or (tonumber(motor.gearChangeTimer) or 0) > 0
        or (tonumber(motor.groupChangeTimer) or 0) > 0 then
        return 0
    end
    local pedal = math.abs(tonumber(motor.lastAcceleratorPedal) or 0)
    if pedal < CLUTCH_PACK_SLIP.MIN_PEDAL then
        return 0
    end

    local capacity = math.max(1 - value, CLUTCH_PACK_SLIP.MIN_CAPACITY)
    local load = math.clamp(tonumber(vehicle:getMotorLoadPercentage()) or 0, 0, 1.5)
    if load <= capacity then
        return 0
    end
    local overload = math.clamp((load - capacity) / math.max(1 - capacity, CLUTCH_PACK_SLIP.MIN_CAPACITY), 0, 1)
    local gain = overload * CLUTCH_PACK_SLIP.MAX_RATIO_GAIN

    -- Keep the slipping engine below the speed the pedal asks for.
    local maxRot
    if motor.mrMinRot ~= nil and motor.mrMaxRot ~= nil then
        maxRot = motor.mrMinRot + math.min(pedal, 1) * (motor.mrMaxRot - motor.mrMinRot)
    else
        maxRot = (tonumber(motor.maxRpm) or 0) * math.pi / 30
    end
    maxRot = maxRot * CLUTCH_PACK_SLIP.MAX_RPM_SHARE
    local clutchRot = math.abs((tonumber(motor.differentialRotSpeed) or 0) * ratio)
    if clutchRot > 0.1 and maxRot > 0 then
        gain = math.min(gain, math.max(maxRot / clutchRot - 1, 0))
    end
    return gain
end

local function updateClutchPackSlip(vehicle, motor, effect, dt)
    local value = math.clamp(tonumber(effect.value) or 0, 0, 1)
    local target = value < 1 and getClutchPackSlipTarget(vehicle, motor, value) or 0
    local current = tonumber(effect.extraData.slipFactor) or 0
    local tau = target > current and CLUTCH_PACK_SLIP.ENGAGE_TAU_MS or CLUTCH_PACK_SLIP.RELEASE_TAU_MS
    local alpha = 1 - math.exp(-math.max(tonumber(dt) or 0, 0) / tau)
    local slipFactor = current + (target - current) * alpha
    if slipFactor < 0.001 then
        slipFactor = 0
    end
    effect.extraData.slipFactor = slipFactor
end

M.EffectRegistry.CLUTCH_SLIP_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CLUTCH_SLIP_EFFECT:", effectData.value)
        local motor = vehicle:getMotor()
        if motor == nil then return end

        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads._origClutchSlippingTime == nil then
            spec_ads._origClutchSlippingTime = motor.clutchSlippingTime
        end
        -- MoreRealistic times the starting-clutch slip with its own field
        -- (mrClutchSlippingTime, 4 s by default) and ignores clutchSlippingTime.
        if motor.mrClutchSlippingTime ~= nil and spec_ads._origMrClutchSlippingTime == nil then
            spec_ads._origMrClutchSlippingTime = motor.mrClutchSlippingTime
        end
        local effectName = "CLUTCH_SLIP_EFFECT"
        addFuncToActive(vehicle, effectName, function(v, dt)
            local effect = getEffectState(v, effectName)
            local currentMotor = v:getMotor()
            local currentSpec = v.spec_AdvancedDamageSystem
            if effect ~= nil and currentMotor ~= nil then
                updateClutchPackSlip(v, currentMotor, effect, dt)
            end
            if effect ~= nil and currentMotor ~= nil and currentSpec._origClutchSlippingTime ~= nil then
                currentMotor.clutchSlippingTime = currentSpec._origClutchSlippingTime * (1 + effect.value) ^ 3
            end
            -- Softer curve under MR: its base slip is already ~4x the vanilla one.
            if effect ~= nil and currentMotor ~= nil and currentSpec._origMrClutchSlippingTime ~= nil then
                local value = math.max(tonumber(effect.value) or 0, 0)
                currentMotor.mrClutchSlippingTime = currentSpec._origMrClutchSlippingTime * (1 + value) ^ 2
                -- Mirror for ads_printSpecVar: the motor is outside the spec path.
                currentSpec._mrClutchSlippingTimeActive = currentMotor.mrClutchSlippingTime
            end
        end)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing CLUTCH_SLIP_EFFECT effect.")
        local motor = vehicle:getMotor()
        if motor == nil then return end

        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads._origClutchSlippingTime ~= nil then
            motor.clutchSlippingTime = spec_ads._origClutchSlippingTime
            spec_ads._origClutchSlippingTime = nil
        end
        if spec_ads._origMrClutchSlippingTime ~= nil then
            motor.mrClutchSlippingTime = spec_ads._origMrClutchSlippingTime
            spec_ads._origMrClutchSlippingTime = nil
            spec_ads._mrClutchSlippingTimeActive = nil
        end
        local runtime = M.getEffectRuntime(vehicle, "CLUTCH_SLIP_EFFECT")
        if runtime ~= nil then
            runtime.slipFactor = 0
        end
        removeFuncFromActive(vehicle, "CLUTCH_SLIP_EFFECT")
    end
}

-- ----------------------------------------------------------
--                 CVT_MAX_RATIO_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.CVT_MAX_RATIO_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_MAX_RATIO_MODIFIER:", effectData.value)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing CVT_MAX_RATIO_MODIFIER effect.")
    end
}

local function getAdsGearRatioLimits(self, superFunc)
    -- With MoreRealistic this wrapper is installed twice (see
    -- installMrTransmissionRatioHooks). The inner copy passes through so the
    -- effects are never applied twice if MR ever starts calling superFunc.
    if self.adsGearRatioLimitsActive == true then
        return superFunc(self)
    end
    self.adsGearRatioLimitsActive = true
    local minRatio, maxRatio = superFunc(self)
    self.adsGearRatioLimitsActive = nil
    local vehicle = self.vehicle
    if vehicle == nil then return minRatio, maxRatio end

    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads == nil then return minRatio, maxRatio end

    local slipEffect = getEffectState(vehicle, "CLUTCH_SLIP_EFFECT")
    if slipEffect ~= nil and slipEffect.value ~= nil then
        local modifier = tonumber(slipEffect.value) or 0

        if modifier >= 1 then
            return minRatio * 100, maxRatio * 100
        end

        -- Cached by the 100 ms effect timer (updateClutchPackSlip).
        local slipFactor = tonumber(slipEffect.extraData.slipFactor) or 0
        if slipFactor > 0 and minRatio ~= 0 then
            minRatio = minRatio * (1 + slipFactor)
            maxRatio = maxRatio * (1 + slipFactor)
        end
    end

    local cvtSlipEffect = getEffectState(vehicle, "CVT_SLIP_EFFECT")
    local isSliping = false
    if cvtSlipEffect ~= nil and cvtSlipEffect.value ~= nil and self.minForwardGearRatio ~= nil then
        local modifier = tonumber(cvtSlipEffect.value) or 0

        if modifier >= 1 then
            return minRatio * 100, maxRatio * 100
        end

        local nowMs = (g_currentMission and g_currentMission.time) or 0
        local lastUpdateMs = tonumber(cvtSlipEffect.extraData.lastUpdateMs) or nowMs
        local dtSec = math.max((nowMs - lastUpdateMs) / 1000, 0)
        if dtSec > 1 then dtSec = 1 end
        cvtSlipEffect.extraData.lastUpdateMs = nowMs

        local lastAccelerationFactor = tonumber(cvtSlipEffect.extraData.lastAccelerationFactor) or 0
        local speedFactor = math.min(self.vehicle:getLastSpeed() / (self:getMaximumForwardSpeed() * 3.6 / 2), 1.0)
        local loadFactor = vehicle:getMotorLoadPercentage() + 0.2
        local massFactor = vehicle:getTotalMass() / vehicle:getTotalMass(true)

        if modifier > 0 and minRatio ~= 0 and maxRatio ~= 0 and speedFactor < 0.5 then
            local decatPerSecond = 0.01 / modifier * math.max(speedFactor, 0.1) * 1 / loadFactor * 1 / massFactor
            local motorAccel = self.motorRotAccelerationSmoothed
            local accelLimit = math.max(tonumber(self.motorRotationAccelerationLimit) or 0, 0.000001)
            local accelerationFactor = math.clamp(motorAccel / accelLimit, 0, 1)
            if accelerationFactor < lastAccelerationFactor then
                accelerationFactor = math.clamp(lastAccelerationFactor - decatPerSecond * dtSec, 0, 1)
            end
            cvtSlipEffect.extraData.lastAccelerationFactor = accelerationFactor
            isSliping = accelerationFactor >= 0.98 and speedFactor < 0.8

            local clampMin = math.min(minRatio, minRatio * 10)
            local clampMax = math.max(minRatio, minRatio * 10)
            minRatio = math.clamp(self.gearRatio * accelerationFactor, clampMin, clampMax)
        end
    end

    local cvtMaxEffect = M.resolveEffect(vehicle, "CVT_MAX_RATIO_MODIFIER")
    local speedFactor = math.min(self.vehicle:getLastSpeed() / (self:getMaximumForwardSpeed() * 3.6 / 2), 1.0)
    if cvtMaxEffect ~= nil and cvtMaxEffect.value ~= nil and self.minForwardGearRatio ~= nil and not isSliping and speedFactor > 0.5 then
        local value = tonumber(cvtMaxEffect.value) or 0
        minRatio = minRatio + minRatio * value * speedFactor
    end

    local pressureDropEffect = getEffectState(vehicle, "CVT_PRESSURE_DROP_CHANCE")
    if pressureDropEffect ~= nil and pressureDropEffect.extraData ~= nil
        and pressureDropEffect.extraData.status == "PROGRESS"
        and (pressureDropEffect.extraData.timer or 0) > 0 then
        minRatio = minRatio * 1.5
    end

    -- MoreRealistic: transmission tuning goes in before MR's ratio smoothing
    -- (controlVehicleOverwrite skips it then). Forward ratios only.
    if M._mrGearRatioLimitsHookInstalled == true then
        local ratioFactor = M.getTransmissionRatioFactor(vehicle)
        if ratioFactor ~= 1.0 then
            if minRatio > 0 then
                minRatio = minRatio * ratioFactor
            end
            if maxRatio > 0 then
                maxRatio = maxRatio * ratioFactor
            end
        end
    end

    return minRatio, maxRatio
end

if VehicleMotor ~= nil and VehicleMotor.getMinMaxGearRatio ~= nil then
    VehicleMotor.getMinMaxGearRatio = Utils.overwrittenFunction(VehicleMotor.getMinMaxGearRatio, getAdsGearRatioLimits)
end

-- ----------------------------------------------------------
--              GEAR_STAGE_UNAVAILABLE_EFFECT
-- ----------------------------------------------------------

local GEAR_STAGE_EFFECT_NAME = "GEAR_STAGE_UNAVAILABLE_EFFECT"

local function getGearStageFailureOrder(stageCount)
    local order = {}
    stageCount = math.max(math.floor(tonumber(stageCount) or 0), 0)
    if stageCount == 0 then
        return order
    end

    -- Large gear lists usually represent several working ranges. Split them into
    -- balanced groups of about six stages, then remove an equal number from every
    -- group. Within a group the interior stages disappear before its boundaries,
    -- preserving usable low, middle, and high ratios as severity rises.
    local rangeCount = math.max(math.ceil(stageCount / 6), 1)
    local baseRangeSize = math.floor(stageCount / rangeCount)
    local largerRangeCount = stageCount % rangeCount
    local rangeOrders = {}
    local maximumRangeOrderLength = 0
    local rangeStart = 1

    for rangeIndex = 1, rangeCount do
        local rangeSize = baseRangeSize + (rangeIndex <= largerRangeCount and 1 or 0)
        local rangeEnd = rangeStart + rangeSize - 1
        local rangeOrder = {}
        local lowerInterior = rangeStart + 1
        local upperInterior = rangeEnd - 1

        while lowerInterior <= upperInterior do
            table.insert(rangeOrder, lowerInterior)
            if upperInterior ~= lowerInterior then
                table.insert(rangeOrder, upperInterior)
            end
            lowerInterior = lowerInterior + 1
            upperInterior = upperInterior - 1
        end
        if rangeEnd > rangeStart then
            table.insert(rangeOrder, rangeEnd)
        end
        table.insert(rangeOrder, rangeStart)

        rangeOrders[rangeIndex] = rangeOrder
        maximumRangeOrderLength = math.max(maximumRangeOrderLength, #rangeOrder)
        rangeStart = rangeEnd + 1
    end

    for orderIndex = 1, maximumRangeOrderLength do
        for rangeIndex = 1, rangeCount do
            local stage = rangeOrders[rangeIndex][orderIndex]
            if stage ~= nil and stage ~= 1 then
                table.insert(order, stage)
            end
        end
    end

    -- First gear is the final surviving ratio until the explicit 1.0 failure.
    table.insert(order, 1)

    return order
end

function M.getUnavailableGearStages(stageCount, value)
    stageCount = math.max(math.floor(tonumber(stageCount) or 0), 0)
    value = math.clamp(tonumber(value) or 0, 0, 1)
    if stageCount == 0 or value <= 0 then
        return {}
    end

    local blockedCount
    if value >= 1 then
        blockedCount = stageCount
    else
        -- Scale over the removable stages, keeping at least one ratio available
        -- for every partial severity. This matters especially for short reverse lists.
        blockedCount = math.ceil(value * math.max(stageCount - 1, 0))
    end

    local blocked = {}
    local order = getGearStageFailureOrder(stageCount)
    for index = 1, blockedCount do
        blocked[index] = order[index]
    end
    table.sort(blocked)
    return blocked
end

local function makeBlockedStageSet(stageCount, value)
    local blockedList = M.getUnavailableGearStages(stageCount, value)
    local blockedSet = {}
    for _, stage in ipairs(blockedList) do
        blockedSet[stage] = true
    end
    return blockedList, blockedSet
end

-- Working ranges multiply the gear list, and every range loses the same stages.
-- A negative range ratio is a reverse range. Returns forward and reverse ranges.
function M.getGearRangeCounts(motor)
    local forwardCount, reverseCount = 0, 0
    for _, group in ipairs(motor ~= nil and motor.gearGroups or {}) do
        if (tonumber(group.ratio) or 1) < 0 then
            reverseCount = reverseCount + 1
        else
            forwardCount = forwardCount + 1
        end
    end
    forwardCount = math.max(forwardCount, 1)
    return forwardCount, reverseCount > 0 and reverseCount or forwardCount
end

-- Share of the top speed left by the fastest forward stage still available.
function M.getGearStageSpeedRatio(forwardGears, value)
    local blocked = {}
    for _, stage in ipairs(M.getUnavailableGearStages(#forwardGears, value)) do
        blocked[stage] = true
    end
    local fastest, fastestAvailable = math.huge, math.huge
    for stage, gear in ipairs(forwardGears) do
        local ratio = math.abs(tonumber(gear.ratio) or 0)
        if ratio > 0 then
            fastest = math.min(fastest, ratio)
            if blocked[stage] ~= true then
                fastestAvailable = math.min(fastestAvailable, ratio)
            end
        end
    end
    if fastest == math.huge then return 1 end
    return fastest / fastestAvailable
end

function M.selectAvailableGearStage(stageCount, value, requestedStage, referenceStage)
    stageCount = math.max(math.floor(tonumber(stageCount) or 0), 0)
    requestedStage = math.floor(tonumber(requestedStage) or 0)
    referenceStage = math.floor(tonumber(referenceStage) or requestedStage)
    value = math.clamp(tonumber(value) or 0, 0, 1)
    if value <= 0 then
        return requestedStage
    end
    if requestedStage <= 0 or stageCount == 0 then
        return 0
    end

    requestedStage = math.clamp(requestedStage, 1, stageCount)
    local _, blocked = makeBlockedStageSet(stageCount, value)
    if blocked[requestedStage] ~= true then
        return requestedStage
    end

    local function scan(first, last, step)
        for stage = first, last, step do
            if blocked[stage] ~= true then
                return stage
            end
        end
        return nil
    end

    local selected
    if requestedStage > referenceStage then
        selected = scan(requestedStage + 1, stageCount, 1)
            or scan(requestedStage - 1, 1, -1)
    elseif requestedStage < referenceStage then
        selected = scan(requestedStage - 1, 1, -1)
            or scan(requestedStage + 1, stageCount, 1)
    else
        selected = scan(requestedStage - 1, 1, -1)
            or scan(requestedStage + 1, stageCount, 1)
    end
    return selected or 0
end

function M.getGearStageEffectSupport(vehicle, motor)
    local transmissionTypes = AdvancedDamageSystem ~= nil
        and AdvancedDamageSystem.TRANSMISSION_TYPES
        or nil
    if transmissionTypes == nil then
        return false, "UNSUPPORTED"
    end

    local transmissionType = getTransmissionType(vehicle)
    local isSupportedType = transmissionType == transmissionTypes.MANUAL_POWERSHIFT
        or transmissionType == transmissionTypes.POWERSHIFT
        or transmissionType == transmissionTypes.AUTOMATIC
    local hasStages = motor ~= nil
        and ((motor.forwardGears ~= nil and #motor.forwardGears > 0)
            or (motor.backwardGears ~= nil and #motor.backwardGears > 0))
    local isGroupOnly = motor ~= nil
        and VehicleMotor ~= nil
        and VehicleMotor.TRANSMISSION_TYPE ~= nil
        and motor.groupType == VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
        and motor.gearType ~= VehicleMotor.TRANSMISSION_TYPE.POWERSHIFT
        and math.max(
            motor.forwardGears ~= nil and #motor.forwardGears or 0,
            motor.backwardGears ~= nil and #motor.backwardGears or 0
        ) <= 1
        and motor.gearGroups ~= nil
        and #motor.gearGroups > 1
    if isGroupOnly then
        return false, "GROUP_ONLY_UNSUPPORTED"
    elseif not hasStages then
        return false, "NO_STAGES"
    elseif not isSupportedType then
        return false, "UNSUPPORTED"
    end
    return true, nil
end

local function refreshGearStageRuntime(vehicle, motor, value)
    local runtime = M.getEffectRuntime(vehicle, GEAR_STAGE_EFFECT_NAME)
    if runtime == nil then
        return nil
    end

    local totalForward = motor ~= nil and motor.forwardGears ~= nil and #motor.forwardGears or 0
    local totalReverse = motor ~= nil and motor.backwardGears ~= nil and #motor.backwardGears or 0
    if totalReverse == 0 and motor ~= nil and motor.forwardGears ~= nil then
        totalReverse = #motor.forwardGears
    end
    runtime.totalForward = totalForward
    runtime.totalReverse = totalReverse
    local supported, unsupportedStatus = M.getGearStageEffectSupport(vehicle, motor)
    runtime.supported = supported
    runtime.blockedForward = supported and M.getUnavailableGearStages(totalForward, value) or {}
    runtime.blockedReverse = supported and M.getUnavailableGearStages(totalReverse, value) or {}
    runtime.blockedGroups = {}
    runtime.blockedForwardCount = #runtime.blockedForward
    runtime.blockedReverseCount = #runtime.blockedReverse

    if runtime.supported ~= true then
        runtime.status = unsupportedStatus
    elseif (tonumber(value) or 0) <= 0 then
        runtime.status = "INACTIVE"
    elseif value >= 1 then
        runtime.status = "FULL_FAILURE"
    else
        runtime.status = "ACTIVE"
    end
    return runtime
end

local function getCurrentGearStageAxis(motor, gears)
    if motor == nil then
        return nil, 0, nil
    end
    gears = gears or motor.currentGears
    if motor.backwardGears ~= nil and gears == motor.backwardGears then
        return "REVERSE", #motor.backwardGears, motor.backwardGears
    end
    if motor.forwardGears ~= nil and gears == motor.forwardGears then
        return motor.currentDirection ~= nil and motor.currentDirection < 0 and "REVERSE" or "FORWARD",
            #motor.forwardGears,
            motor.forwardGears
    end
    return nil, 0, gears
end

local function resolveGearStageRequest(motor, requestedStage, referenceStage, gears)
    local vehicle = motor ~= nil and motor.vehicle or nil
    local effect = vehicle ~= nil and getEffectState(vehicle, GEAR_STAGE_EFFECT_NAME) or nil
    if effect == nil then
        return requestedStage
    end

    local runtime = refreshGearStageRuntime(vehicle, motor, effect.value)
    local direction, stageCount = getCurrentGearStageAxis(motor, gears)
    if runtime == nil or runtime.supported ~= true or stageCount == 0 then
        return requestedStage
    end

    local selectedStage = M.selectAvailableGearStage(
        stageCount,
        effect.value,
        requestedStage,
        referenceStage
    )
    if selectedStage ~= requestedStage or runtime.lastRequestedStage == nil then
        runtime.lastRequestedStage = requestedStage
        runtime.lastSelectedStage = selectedStage
        runtime.lastDirection = direction
    end
    return selectedStage
end

local function forceMotorToNeutral(motor)
    if motor == nil then
        return
    end
    local previousGear = motor.gear or 0
    motor.targetGear = 0
    motor.minGearRatio = 0
    motor.maxGearRatio = 0
    if motor.applyTargetGear ~= nil then
        motor:applyTargetGear()
    end
    if motor.gear ~= 0 or motor.minGearRatio ~= 0 or motor.maxGearRatio ~= 0 then
        motor.gear = 0
        motor.minGearRatio = 0
        motor.maxGearRatio = 0
        if motor.vehicle ~= nil and SpecializationUtil ~= nil
            and SpecializationUtil.raiseEvent ~= nil then
            SpecializationUtil.raiseEvent(motor.vehicle, "onGearChanged", 0, 0, 0, previousGear)
        end
    end
end

function M.getGearStageDiagnostics(vehicle)
    local runtime = M.getEffectRuntime(vehicle, GEAR_STAGE_EFFECT_NAME)
    if runtime == nil then
        return nil
    end
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local effect = M.resolveEffect(vehicle, GEAR_STAGE_EFFECT_NAME)
    return refreshGearStageRuntime(vehicle, motor, effect ~= nil and effect.value or 0)
end

M.EffectRegistry.GEAR_STAGE_UNAVAILABLE_EFFECT.handler = {
    apply = function(vehicle, effectData)
        log_dbg("Applying GEAR_STAGE_UNAVAILABLE_EFFECT:", effectData.value)
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        local runtime = refreshGearStageRuntime(vehicle, motor, effectData.value)
        if not vehicle.isServer or runtime == nil or runtime.supported ~= true then
            return
        end

        local requestedStage = motor.gear ~= nil and motor.gear > 0
            and motor.gear
            or motor.targetGear
        local selectedStage = resolveGearStageRequest(motor, requestedStage, motor.gear)
        if selectedStage ~= requestedStage then
            if selectedStage == 0 then
                forceMotorToNeutral(motor)
            elseif motor.setGear ~= nil then
                motor:setGear(selectedStage)
            end
        end
    end,

    remove = function(vehicle)
        log_dbg("Removing GEAR_STAGE_UNAVAILABLE_EFFECT effect.")
    end
}

if VehicleMotor ~= nil and VehicleMotor.setGear ~= nil then
    VehicleMotor.setGear = Utils.overwrittenFunction(VehicleMotor.setGear, function(self, superFunc, gearIndex, isLocked)
        if self.vehicle ~= nil and self.vehicle.isServer then
            gearIndex = resolveGearStageRequest(self, gearIndex, self.targetGear or self.gear)
        end
        return superFunc(self, gearIndex, isLocked)
    end)
end

local function resolveAdsGearStageOnApply(self, superFunc)
    if self.vehicle ~= nil and self.vehicle.isServer then
        self.targetGear = resolveGearStageRequest(self, self.targetGear, self.previousGear or self.gear)
    end
    return superFunc(self)
end

if VehicleMotor ~= nil and VehicleMotor.applyTargetGear ~= nil then
    VehicleMotor.applyTargetGear = Utils.overwrittenFunction(VehicleMotor.applyTargetGear, resolveAdsGearStageOnApply)
end

if VehicleMotor ~= nil and VehicleMotor.getBestStartGear ~= nil then
    VehicleMotor.getBestStartGear = Utils.overwrittenFunction(VehicleMotor.getBestStartGear, function(self, superFunc, gears)
        local selectedStage, selectedGroup = superFunc(self, gears)
        if self.vehicle ~= nil and self.vehicle.isServer then
            selectedStage = resolveGearStageRequest(self, selectedStage, self.gear, gears)
        end
        return selectedStage, selectedGroup
    end)
end

if VehicleMotor ~= nil and VehicleMotor.findGearChangeTargetGearPrediction ~= nil then
    VehicleMotor.findGearChangeTargetGearPrediction = Utils.overwrittenFunction(
        VehicleMotor.findGearChangeTargetGearPrediction,
        function(self, superFunc, curGear, gears, gearSign, gearChangeTimer, acceleratorPedal, dt)
            local selectedStage = superFunc(
                self,
                curGear,
                gears,
                gearSign,
                gearChangeTimer,
                acceleratorPedal,
                dt
            )
            if self.vehicle ~= nil and self.vehicle.isServer then
                selectedStage = resolveGearStageRequest(self, selectedStage, curGear, gears)
            end
            return selectedStage
        end
    )
end

-- Returns true when every stage is lost: the motor is held in neutral and
-- the gear update has to be skipped. Shared by vanilla updateGear and MR.
local function applyAdsGearStageBeforeUpdate(self)
    local vehicle = self.vehicle
    if vehicle == nil or not vehicle.isServer then
        return false
    end
    local effect = getEffectState(vehicle, GEAR_STAGE_EFFECT_NAME)
    local runtime = effect ~= nil and refreshGearStageRuntime(vehicle, self, effect.value) or nil
    if runtime == nil or runtime.supported ~= true then
        return false
    end
    local requestedStage = self.gear ~= nil and self.gear > 0
        and self.gear
        or self.targetGear
    local selectedStage = resolveGearStageRequest(
        self,
        requestedStage,
        self.previousGear or requestedStage
    )
    if selectedStage ~= requestedStage then
        if selectedStage == 0 then
            forceMotorToNeutral(self)
        else
            self:setGear(selectedStage)
        end
    end
    if runtime.status == "FULL_FAILURE" then
        if self.gear ~= 0 or self.targetGear ~= 0
            or self.minGearRatio ~= 0 or self.maxGearRatio ~= 0 then
            forceMotorToNeutral(self)
        end
        return true
    end
    return false
end

if VehicleMotor ~= nil and VehicleMotor.updateGear ~= nil then
    VehicleMotor.updateGear = Utils.overwrittenFunction(VehicleMotor.updateGear, function(self, superFunc, acceleratorPedal, brakePedal, dt)
        if applyAdsGearStageBeforeUpdate(self) then
            return 0, brakePedal
        end
        return superFunc(self, acceleratorPedal, brakePedal, dt)
    end)
end

-- ----------------------------------------------------------
--              TRANSMISSION_RATIO_MODIFIER
-- ----------------------------------------------------------

-- A single, signed effective-ratio tuning effect. value is the ratio change at
-- full effect (0.12 = +12 %, -0.08 = -8 %), speed is the km/h threshold where
-- the effect starts to act, above selects whether it acts above (1) or below
-- (0) that threshold and span is the km/h transition to the full value. The
-- optional maxSpeed/maxSpeedLimit pair lifts the electronic forward speed
-- limit along the same curve. The factor is recalculated from the resolved
-- parameters and the current speed on every call, so repeated updates cannot
-- accumulate and removing the effect always restores the factory ratio.

local TRANSMISSION_RATIO_EFFECT_NAME = "TRANSMISSION_RATIO_MODIFIER"
local TRANSMISSION_RATIO_SELECTION_FIELD = "adsTransmissionRatioSelectionFactor"
local TRANSMISSION_RATIO_START_FIELD = "adsTransmissionRatioStartFactor"

local function getTransmissionRatioConfiguration()
    return ADS_Config.VEHICLE_PERFORMANCE or {}
end

local function getTransmissionEffectFade(speedKph, thresholdSpeed, span, actsAbove)
    if actsAbove then
        return math.clamp((speedKph - thresholdSpeed) / span, 0.0, 1.0)
    end
    return math.clamp((thresholdSpeed - speedKph) / span, 0.0, 1.0)
end

local function getTransmissionRatioParameters(effect)
    local configuration = getTransmissionRatioConfiguration()
    local metadata = type(effect) == "table" and type(effect.metadata) == "table"
        and effect.metadata
        or {}
    local thresholdSpeed = tonumber(metadata.speed)
        or tonumber(configuration.TRANSMISSION_RATIO_DEFAULT_SPEED)
        or 20.0
    local span = math.max(
        tonumber(metadata.span)
            or tonumber(configuration.TRANSMISSION_RATIO_DEFAULT_SPAN)
            or 10.0,
        0.001
    )
    local aboveValue = tonumber(metadata.above)
    local actsAbove = aboveValue == nil or aboveValue >= 0.5
    return thresholdSpeed, span, actsAbove
end

local function getTransmissionRatioFade(vehicle, effect)
    if effect == nil then
        return 0.0
    end
    local speedKph = math.max(tonumber(vehicle ~= nil and vehicle:getLastSpeed()) or 0.0, 0.0)
    local thresholdSpeed, span, actsAbove = getTransmissionRatioParameters(effect)
    return getTransmissionEffectFade(speedKph, thresholdSpeed, span, actsAbove)
end

function M.getTransmissionRatioFactor(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return 1.0
    end

    local runtime = spec.effectRuntime
    if type(runtime) ~= "table" or runtime[TRANSMISSION_RATIO_EFFECT_NAME] == nil then
        return 1.0
    end

    local effect = M.resolveEffect(vehicle, TRANSMISSION_RATIO_EFFECT_NAME)
    if effect == nil then
        return 1.0
    end

    local value = math.clamp(tonumber(effect.value) or 0.0, -1.0, 1.0)
    local fade = getTransmissionRatioFade(vehicle, effect)
    if value == 0.0 or fade <= 0.0 then
        return 1.0
    end

    local configuration = getTransmissionRatioConfiguration()
    return math.clamp(
        1.0 + value * fade,
        tonumber(configuration.TRANSMISSION_RATIO_FACTOR_MIN) or 0.50,
        tonumber(configuration.TRANSMISSION_RATIO_FACTOR_MAX) or 2.00
    )
end

-- VehicleMotor caches the physical ratio while the starting clutch slips.
-- Keep the factor from that capture: the profile can fade or be removed while
-- the cached ratio is still being blended into the factory gear ratios.
if VehicleMotor ~= nil and VehicleMotor.update ~= nil then
    VehicleMotor.update = Utils.overwrittenFunction(VehicleMotor.update, function(self, superFunc, dt)
        superFunc(self, dt)
        if self.gearShiftMode ~= VehicleMotor.SHIFT_MODE_MANUAL_CLUTCH
            and (self.backwardGears ~= nil or self.forwardGears ~= nil)
            and self.gearRatio ~= 0 and self.maxGearRatio ~= 0
            and self.lastAcceleratorPedal ~= 0
            and self.clutchSlippingTimer == self.clutchSlippingTime then
            self.adsTransmissionClutchRatioFactor = self.adsTransmissionRatioPhysicsFactor or 1.0
        end
    end)
end

if VehicleMotor ~= nil and VehicleMotor.getMinMaxGearRatio ~= nil then
    VehicleMotor.getMinMaxGearRatio = Utils.overwrittenFunction(
        VehicleMotor.getMinMaxGearRatio,
        function(self, superFunc)
            local factor = self.adsTransmissionClutchRatioFactor or 1.0
            local physicalRatio = self.clutchSlippingGearRatio
            if factor == 1.0 or physicalRatio == nil or physicalRatio <= 0
                or (self.clutchSlippingTimer or 0) <= 0 then
                return superFunc(self)
            end

            self.clutchSlippingGearRatio = physicalRatio / factor
            local minRatio, maxRatio = superFunc(self)
            self.clutchSlippingGearRatio = physicalRatio
            return minRatio, maxRatio
        end
    )
end

local function getTransmissionRatioSelectionFactor(motor, vehicle)
    if motor == nil or vehicle == nil
        or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return 1.0
    end
    return M.getTransmissionRatioFactor(vehicle)
end

local function getTunedBestStartGear(self, superFunc, gears)
    local previous = self[TRANSMISSION_RATIO_START_FIELD]
    self[TRANSMISSION_RATIO_START_FIELD] = getTransmissionRatioSelectionFactor(self, self.vehicle)
    local selectedGear, selectedGroup = superFunc(self, gears)
    self[TRANSMISSION_RATIO_START_FIELD] = previous
    return selectedGear, selectedGroup
end

-- Grouped gearboxes read group.ratio directly, bypassing the multiplier getter.
-- Tune the completed candidate ratio here for both grouped and plain starts;
-- prediction already supplies effective ratios and is outside this scope.
local function getTunedStartInGearFactor(self, superFunc, ratio)
    local factor = self[TRANSMISSION_RATIO_START_FIELD]
    if factor ~= nil and ratio > 0 then
        ratio = ratio * factor
    end
    return superFunc(self, ratio)
end

if VehicleMotor ~= nil and VehicleMotor.getStartInGearFactor ~= nil then
    VehicleMotor.getStartInGearFactor = Utils.overwrittenFunction(
        VehicleMotor.getStartInGearFactor,
        getTunedStartInGearFactor
    )
end

local function pushTransmissionRatioSelectionFactor(motor, vehicle)
    local previous = motor[TRANSMISSION_RATIO_SELECTION_FIELD]
    motor[TRANSMISSION_RATIO_SELECTION_FIELD] = getTransmissionRatioSelectionFactor(motor, vehicle)
    return previous
end

local function popTransmissionRatioSelectionFactor(motor, previous)
    motor[TRANSMISSION_RATIO_SELECTION_FIELD] = previous
end

-- Gear selection has to predict engine speed with the same effective ratio the
-- physics receives. The factor is scoped to the selection calls, so it never
-- reaches applyTargetGear and the stored ratios stay factory-based.
if VehicleMotor ~= nil and VehicleMotor.getGearRatioMultiplier ~= nil then
    VehicleMotor.getGearRatioMultiplier = Utils.overwrittenFunction(
        VehicleMotor.getGearRatioMultiplier,
        function(self, superFunc)
            local multiplier = superFunc(self)
            local factor = self[TRANSMISSION_RATIO_SELECTION_FIELD]
            -- Negative multipliers drive the reverse gears and stay untouched.
            if factor ~= nil and factor ~= 1.0 and multiplier > 0 then
                return multiplier * factor
            end
            return multiplier
        end
    )
end

if VehicleMotor ~= nil and VehicleMotor.findGearChangeTargetGearPrediction ~= nil then
    VehicleMotor.findGearChangeTargetGearPrediction = Utils.overwrittenFunction(
        VehicleMotor.findGearChangeTargetGearPrediction,
        function(self, superFunc, curGear, gears, gearSign, gearChangeTimer, acceleratorPedal, dt)
            local previous = pushTransmissionRatioSelectionFactor(self, self.vehicle)
            local selectedGear = superFunc(self, curGear, gears, gearSign, gearChangeTimer, acceleratorPedal, dt)
            popTransmissionRatioSelectionFactor(self, previous)
            return selectedGear
        end
    )
end

if VehicleMotor ~= nil and VehicleMotor.getBestStartGear ~= nil then
    VehicleMotor.getBestStartGear = Utils.overwrittenFunction(
        VehicleMotor.getBestStartGear,
        getTunedBestStartGear
    )
end

-- Defined with TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT below.
local applyAdsDelayedTargetGear
-- Defined with GEAR_SHIFT_FAILURE_CHANCE below.
local shiftAdsGear
local rollAdsGearShiftFailure

-- MoreRealistic bypasses VehicleMotor:updateGear through mrUpdateGear and uses
-- its own prediction functions. These hooks are installed after all mods were
-- loaded (see registerFunctions), so MR is wrapped regardless of load order.
local function installMrTransmissionRatioHooks()
    if VehicleMotor == nil then
        return false
    end

    if M._mrGearPredictionRatioHookInstalled ~= true
        and type(VehicleMotor.mrFindGearChangeTargetGearPrediction) == "function" then
        local originalPrediction = VehicleMotor.mrFindGearChangeTargetGearPrediction
        VehicleMotor.mrFindGearChangeTargetGearPrediction = function(self, curGear, gears, curGroupRatio, acceleratorPedal, dt)
            local vehicle = self.vehicle
            -- MR passes the absolute group ratio, so the direction has to be
            -- checked separately to keep reverse selection factory-based.
            if vehicle ~= nil and curGroupRatio ~= nil and curGroupRatio > 0
                and self.currentDirection > 0 then
                local factor = M.getTransmissionRatioFactor(vehicle)
                if factor ~= 1.0 then
                    curGroupRatio = curGroupRatio * factor
                end
            end
            return originalPrediction(self, curGear, gears, curGroupRatio, acceleratorPedal, dt)
        end
        M._mrGearPredictionRatioHookInstalled = true
    end

    -- MR replaces getMinMaxGearRatio without calling superFunc, so the
    -- wrapper installed at load time never runs. MR physics reads the ratio
    -- through this getter (WheelsUtil.mrUpdateWheelsPhysics), so wrapping it
    -- again from outside brings the ratio effects back into MR physics.
    if M._mrGearRatioLimitsHookInstalled ~= true
        and type(VehicleMotor.mrGetMinMaxGearRatio) == "function" then
        VehicleMotor.getMinMaxGearRatio = Utils.overwrittenFunction(
            VehicleMotor.getMinMaxGearRatio,
            getAdsGearRatioLimits
        )
        M._mrGearRatioLimitsHookInstalled = true
    end

    -- MR replaces applyTargetGear without calling superFunc. Wrap it again
    -- from outside in the vanilla order: gear stage inside, engagement lag
    -- outside. Inner copies stay unreachable; a second pass would be harmless
    -- (the lag only intercepts IDLE, the stage resolution is idempotent).
    if M._mrApplyTargetGearHooksInstalled ~= true
        and type(VehicleMotor.mrApplyTargetGear) == "function" then
        VehicleMotor.applyTargetGear = Utils.overwrittenFunction(
            VehicleMotor.applyTargetGear,
            resolveAdsGearStageOnApply
        )
        VehicleMotor.applyTargetGear = Utils.overwrittenFunction(
            VehicleMotor.applyTargetGear,
            function(self, superFunc)
                return applyAdsDelayedTargetGear(self, superFunc)
            end
        )
        M._mrApplyTargetGearHooksInstalled = true
    end

    -- MR never calls updateGear: WheelsUtil.mrUpdateWheelsPhysics calls
    -- VehicleMotor.mrUpdateGear directly (looked up at call time). Wrap it
    -- for the gear stage availability and the automatic shift failures.
    if M._mrUpdateGearHookInstalled ~= true
        and type(VehicleMotor.mrUpdateGear) == "function" then
        local originalMrUpdateGear = VehicleMotor.mrUpdateGear
        VehicleMotor.mrUpdateGear = function(self, acceleratorPedal, brakePedal, dt)
            if applyAdsGearStageBeforeUpdate(self) then
                return
            end
            -- MR starts a shift with gear = 0 and a pending targetGear; a
            -- powershift has gearChangeTimer 0, so the timer is no signal.
            local wasShifting = self.gear == 0 and (self.targetGear or 0) ~= 0
            local result = originalMrUpdateGear(self, acceleratorPedal, brakePedal, dt)
            if not wasShifting and self.gear == 0 and (self.targetGear or 0) ~= 0 then
                rollAdsGearShiftFailure(self)
            end
            return result
        end
        M._mrUpdateGearHookInstalled = true
    end

    -- MR replaces shiftGear without calling superFunc; manual up/down shift
    -- failures need the wrapper outside MR.
    if M._mrShiftGearHookInstalled ~= true
        and type(VehicleMotor.mrShiftGear) == "function" then
        VehicleMotor.shiftGear = Utils.overwrittenFunction(
            VehicleMotor.shiftGear,
            function(self, superFunc, up)
                return shiftAdsGear(self, superFunc, up)
            end
        )
        M._mrShiftGearHookInstalled = true
    end

    -- MR replaces getStartInGearFactor without calling superFunc, so the tuned
    -- start ratio has to be wrapped from outside as well.
    if M._mrStartInGearFactorHookInstalled ~= true
        and type(VehicleMotor.mrGetStartInGearFactor) == "function" then
        VehicleMotor.getStartInGearFactor = Utils.overwrittenFunction(
            VehicleMotor.getStartInGearFactor,
            getTunedStartInGearFactor
        )
        M._mrStartInGearFactorHookInstalled = true
    end

    if M._mrStartGearRatioHookInstalled ~= true
        and type(VehicleMotor.mrGetBestStartGear) == "function" then
        local originalStartGear = VehicleMotor.mrGetBestStartGear
        VehicleMotor.mrGetBestStartGear = function(self, gears)
            return getTunedBestStartGear(self, originalStartGear, gears)
        end
        M._mrStartGearRatioHookInstalled = true
    end

    local mrPredictionHooked = M._mrGearPredictionRatioHookInstalled == true
        or type(VehicleMotor.mrFindGearChangeTargetGearPrediction) ~= "function"
    local mrStartGearHooked = M._mrStartGearRatioHookInstalled == true
        or type(VehicleMotor.mrGetBestStartGear) ~= "function"
    local mrGearRatioLimitsHooked = M._mrGearRatioLimitsHookInstalled == true
        or type(VehicleMotor.mrGetMinMaxGearRatio) ~= "function"
    local mrApplyTargetGearHooked = M._mrApplyTargetGearHooksInstalled == true
        or type(VehicleMotor.mrApplyTargetGear) ~= "function"
    local mrUpdateGearHooked = M._mrUpdateGearHookInstalled == true
        or type(VehicleMotor.mrUpdateGear) ~= "function"
    local mrShiftGearHooked = M._mrShiftGearHookInstalled == true
        or type(VehicleMotor.mrShiftGear) ~= "function"
    local mrStartInGearFactorHooked = M._mrStartInGearFactorHookInstalled == true
        or type(VehicleMotor.mrGetStartInGearFactor) ~= "function"
    return mrPredictionHooked and mrStartGearHooked and mrGearRatioLimitsHooked
        and mrApplyTargetGearHooked and mrUpdateGearHooked and mrShiftGearHooked
        and mrStartInGearFactorHooked
end

function M.installTransmissionRatioCompatibilityHooks()
    local complete = installMrTransmissionRatioHooks()
    if complete and M._transmissionRatioCompatibilityHooksComplete ~= true then
        M._transmissionRatioCompatibilityHooksComplete = true
        log_dbg("Transmission ratio compatibility hooks installed")
    end
    return complete
end

-- The electronic speed limits are always derived from the saved factory values
-- in one place: the transmission tuning may lift the forward limit and
-- MAX_SPEED_MODIFIER (failures and the field profile) may cut both limits.
-- getSpeedLimit() is never touched, so working-tool and AI limits keep their
-- own authority. Cruise control exposes the full tuning lift separately.
local function getMaxSpeedReduction(vehicle)
    local effect = M.resolveEffect(vehicle, "MAX_SPEED_MODIFIER")
    if effect == nil then
        return 0.0
    end
    return math.clamp(tonumber(effect.value) or 0.0, 0.0, 0.99)
end

local function getTransmissionMaximumSpeedLift(factorySpeedMps, effect)
    local factorySpeed = math.max(tonumber(factorySpeedMps) or 0.0, 0.0)
    if factorySpeed <= 0.0 or type(effect) ~= "table" then
        return 0.0
    end
    local metadata = type(effect.metadata) == "table" and effect.metadata or {}
    local increaseRatio = math.max(tonumber(metadata.maxSpeed) or 0.0, 0.0)
    if increaseRatio <= 0.0 then
        return 0.0
    end
    local configuration = getTransmissionRatioConfiguration()
    local increaseLimitKph = math.max(
        tonumber(metadata.maxSpeedLimit)
            or tonumber(configuration.TRANSMISSION_RATIO_MAX_SPEED_INCREASE_LIMIT)
            or 5.0,
        0.0
    )
    return math.min(factorySpeed * increaseRatio, increaseLimitKph / 3.6)
end

--- What the installed tuning works add to one effect parameter (zero without
--- any). Unlike resolveEffect, faults, wear and runtime states stay out.
function M.getTuningValue(vehicle, effectId, parameterId)
    local total = 0
    for _, work in ipairs(ADS_Config.MAINTENANCE.ADDITIONAL_WORKS) do
        if work.stateId ~= nil and vehicle:hasBreakdown(work.stateId) then
            local condition = M.ConditionRegistry[work.stateId]
            for _, effect in ipairs(condition ~= nil and condition.effects or {}) do
                local parameter = effect.id == effectId and effect.parameters[parameterId or "value"] or nil
                total = total + (parameter ~= nil and parameter.max or 0)
            end
        end
    end
    return total
end

--- Top speed of an undamaged machine with its transmission tuning, in m/s.
function M.getTunedMaximumSpeed(vehicle, factorySpeedMps)
    local lift = getTransmissionMaximumSpeedLift(factorySpeedMps, {metadata = {
        maxSpeed = M.getTuningValue(vehicle, TRANSMISSION_RATIO_EFFECT_NAME, "maxSpeed"),
        maxSpeedLimit = M.getTuningValue(vehicle, TRANSMISSION_RATIO_EFFECT_NAME, "maxSpeedLimit")
    }})
    return (factorySpeedMps + lift) * (1 - M.getTuningValue(vehicle, "MAX_SPEED_MODIFIER"))
end

-- Maximum speed for a recorded effect snapshot: the electronic limit or what the
-- damaged driveline still reaches, whichever is lower. The driveline share needs
-- the vehicle.
function M.estimateMaximumSpeed(factorySpeedMps, activeEffects, vehicle)
    local factorySpeed = math.max(tonumber(factorySpeedMps) or 0.0, 0.0)
    local effects = type(activeEffects) == "table" and activeEffects or {}
    local liftMps = getTransmissionMaximumSpeedLift(
        factorySpeed,
        effects[TRANSMISSION_RATIO_EFFECT_NAME]
    )
    local reductionEffect = effects.MAX_SPEED_MODIFIER
    local reduction = type(reductionEffect) == "table"
        and tonumber(reductionEffect.value) or 0.0
    local electronicSpeed = (factorySpeed + liftMps) * (1.0 - math.clamp(reduction or 0.0, 0.0, 0.99))

    local function getValue(effectId)
        local effect = effects[effectId]
        return type(effect) == "table" and tonumber(effect.value) or 0.0
    end
    -- A separated drive or a fully slipping clutch or variator moves nothing.
    if getValue("FINAL_DRIVE_TORQUE_TRANSFER_LOSS_EFFECT") >= 1
        or getValue("CLUTCH_SLIP_EFFECT") >= 1 or getValue("CVT_SLIP_EFFECT") >= 1 then
        return 0.0
    end

    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    local drivelineSpeed = factorySpeed + liftMps
    local ratioLoss = math.max(getValue("CVT_MAX_RATIO_MODIFIER"), 0.0)
    if ratioLoss > 0 then
        -- The transmission may be geared faster than its electronic limit; that
        -- reserve hides a small ratio loss. The cap guards against odd vehicle data.
        local gearRatio = math.abs(tonumber(motor ~= nil and motor.minForwardGearRatio) or 0)
        local maximumRpm = tonumber(motor ~= nil and motor.maxRpm) or 0
        if gearRatio > 0 and maximumRpm > 0 then
            drivelineSpeed = math.clamp(maximumRpm * math.pi / 30 / gearRatio,
                drivelineSpeed, drivelineSpeed * 1.5)
        end
        drivelineSpeed = drivelineSpeed / (1 + ratioLoss)
    end
    local lostGears = getValue("GEAR_STAGE_UNAVAILABLE_EFFECT")
    if lostGears > 0 and motor ~= nil and motor.forwardGears ~= nil
        and M.getGearStageEffectSupport(vehicle, motor) == true then
        drivelineSpeed = drivelineSpeed * M.getGearStageSpeedRatio(motor.forwardGears, lostGears)
    end
    return math.min(electronicSpeed, drivelineSpeed)
end

local function getTransmissionSpeedLift(vehicle, forwardOrigin)
    local effect = M.resolveEffect(vehicle, TRANSMISSION_RATIO_EFFECT_NAME)
    local liftMps = getTransmissionMaximumSpeedLift(forwardOrigin, effect)
    if liftMps <= 0.0 then
        return 0.0, 0.0
    end
    return liftMps * getTransmissionRatioFade(vehicle, effect), liftMps
end

local function applyCruiseControlSpeedLift(vehicle, liftMps)
    local drivableSpec = vehicle.spec_drivable
    local cruiseControl = drivableSpec ~= nil and drivableSpec.cruiseControl or nil
    if cruiseControl == nil then
        return
    end

    -- Drivable swaps both ceilings when reversing the driving orientation.
    -- Remove only our previous bonus to preserve XML/custom cruise ceilings.
    local isReversed = (tonumber(cruiseControl.transmissionDirection) or 1) < 0
    local maximumField = isReversed and "maxSpeedReverse" or "maxSpeed"
    local speedField = isReversed and "speedReverse" or "speed"
    local maximumSpeed = tonumber(cruiseControl[maximumField])
    if maximumSpeed == nil then
        return
    end

    local previousLift = tonumber(cruiseControl.adsMaxSpeedLiftKph) or 0
    -- Use the full lift, not its current-speed fade: slowing down must not
    -- erase a higher preset or prevent selecting it before accelerating.
    -- Native cruise events use integer km/h. Round up so a fractional bonus
    -- remains reachable; the electronic motor limit caps the actual speed.
    local liftKph = math.ceil(liftMps * 3.6)
    if previousLift == liftKph then
        return
    end
    local maximumTarget = maximumSpeed - previousLift + liftKph
    cruiseControl[maximumField] = maximumTarget
    cruiseControl.adsMaxSpeedLiftKph = liftKph

    -- Only the server clamps a preset after removal; the native event carries
    -- that change. The ceiling itself is derived from synchronized effects.
    if vehicle.isServer and (tonumber(cruiseControl[speedField]) or 0) > maximumTarget
        and vehicle.setCruiseControlMaxSpeed ~= nil then
        if isReversed then
            vehicle:setCruiseControlMaxSpeed(nil, maximumTarget)
        else
            vehicle:setCruiseControlMaxSpeed(maximumTarget)
        end
        if g_server ~= nil then
            g_server:broadcastEvent(SetCruiseControlSpeedEvent.new(
                vehicle, cruiseControl.speed, cruiseControl.speedReverse
            ), nil, nil, vehicle)
            cruiseControl.speedSent = cruiseControl.speed
            cruiseControl.speedReverseSent = cruiseControl.speedReverse
        end
    end
end

function M.applyElectronicMaxSpeedLimit(vehicle)
    local motor = vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() or nil
    if motor == nil then
        return
    end

    local forwardOrigin = tonumber(motor.maxForwardSpeedOrigin)
    local backwardOrigin = tonumber(motor.maxBackwardSpeedOrigin)
    if forwardOrigin == nil or backwardOrigin == nil then
        return
    end

    -- Reversed orientations swap the fields, so the machine-forward limit is
    -- loaded from the factory backward value there.
    local isReversed = motor.transmissionDirection ~= nil and motor.transmissionDirection < 0
    local machineForwardOrigin = isReversed and backwardOrigin or forwardOrigin
    local machineBackwardOrigin = isReversed and forwardOrigin or backwardOrigin

    local reduction = getMaxSpeedReduction(vehicle)
    local liftMps, maximumLiftMps = getTransmissionSpeedLift(vehicle, forwardOrigin)
    if isReversed then
        liftMps, maximumLiftMps = 0.0, 0.0
    end

    -- Everything derives from the factory values, so repeated updates cannot
    -- accumulate and removing one source restores the remaining profile.
    local forwardTarget = (machineForwardOrigin + liftMps) * (1.0 - reduction)
    local backwardTarget = machineBackwardOrigin * (1.0 - reduction)
    if tonumber(motor.maxForwardSpeed) ~= forwardTarget then
        motor.maxForwardSpeed = forwardTarget
    end
    if tonumber(motor.maxBackwardSpeed) ~= backwardTarget then
        motor.maxBackwardSpeed = backwardTarget
    end
    applyCruiseControlSpeedLift(vehicle, maximumLiftMps)
end

-- The main chunk is at Lua's local-variable limit; keep these helpers scoped.
do
    -- Native Drivable applies saved and streamed presets before ADS effects exist,
    -- so a tuned preset is clamped to the factory ceiling. Re-apply the original
    -- preset once the effects have extended the ceiling.
    local function getLiftedCruiseControl(vehicle)
        local drivableSpec = vehicle ~= nil and vehicle.spec_drivable or nil
        local cruiseControl = drivableSpec ~= nil and drivableSpec.cruiseControl or nil
        if cruiseControl == nil or vehicle.setCruiseControlMaxSpeed == nil
            or (tonumber(cruiseControl.adsMaxSpeedLiftKph) or 0) <= 0 then
            return nil
        end
        return cruiseControl
    end

    local function reapplyCruiseControlPresets(vehicle, cruiseControl, speed, speedReverse)
        -- The native setter still validates the range against the lifted ceiling.
        vehicle:setCruiseControlMaxSpeed(speed, speedReverse)
        cruiseControl.speedSent = cruiseControl.speed
        cruiseControl.speedReverseSent = cruiseControl.speedReverse
    end

    function M.restoreSavedCruiseControlSpeed(vehicle, savegame)
        if vehicle == nil or not vehicle.isServer or savegame == nil then
            return
        end
        local cruiseControl = getLiftedCruiseControl(vehicle)
        if cruiseControl == nil then
            return
        end

        local key = savegame.key .. ".drivable"
        reapplyCruiseControlPresets(vehicle, cruiseControl,
            savegame.xmlFile:getValue(key .. "#cruiseControl"),
            savegame.xmlFile:getValue(key .. "#cruiseControlReverse"))
    end

    -- Joining clients receive the presets in Drivable's stream, which is read
    -- before ADS rebuilds the effects. ADS sends its own copy after its state so
    -- the client can restore a tuned preset instead of keeping the factory clamp.
    function M.writeCruiseControlStream(vehicle, streamId)
        local drivableSpec = vehicle ~= nil and vehicle.spec_drivable or nil
        local cruiseControl = drivableSpec ~= nil and drivableSpec.cruiseControl or nil
        local hasPresets = cruiseControl ~= nil
            and tonumber(cruiseControl.speed) ~= nil and tonumber(cruiseControl.speedReverse) ~= nil
        streamWriteBool(streamId, hasPresets)
        if hasPresets then
            streamWriteUInt8(streamId, math.clamp(math.floor(cruiseControl.speed + 0.5), 0, 255))
            streamWriteUInt8(streamId, math.clamp(math.floor(cruiseControl.speedReverse + 0.5), 0, 255))
        end
    end

    function M.readCruiseControlStream(vehicle, streamId)
        if not streamReadBool(streamId) then
            return nil, nil
        end
        return streamReadUInt8(streamId), streamReadUInt8(streamId)
    end

    function M.restoreStreamedCruiseControlSpeed(vehicle, speed, speedReverse)
        if vehicle == nil or vehicle.isServer or speed == nil then
            return
        end
        local cruiseControl = getLiftedCruiseControl(vehicle)
        if cruiseControl == nil then
            return
        end
        reapplyCruiseControlPresets(vehicle, cruiseControl, speed, speedReverse)
    end
end

M.EffectRegistry.TRANSMISSION_RATIO_MODIFIER.handler = {
    getEffectName = function()
        return TRANSMISSION_RATIO_EFFECT_NAME
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TRANSMISSION_RATIO_MODIFIER:", effectData.value)
        M.applyElectronicMaxSpeedLimit(vehicle)
        addFuncToActive(vehicle, handler.getEffectName(), function(v)
            M.applyElectronicMaxSpeedLimit(v)
        end)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TRANSMISSION_RATIO_MODIFIER effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
        -- The lifecycle recomputes the combined limit once the removal has
        -- settled, so the remaining sources are preserved.
        M.applyElectronicMaxSpeedLimit(vehicle)
    end
}

if VehicleMotor ~= nil and VehicleMotor.setTransmissionDirection ~= nil then
    VehicleMotor.setTransmissionDirection = Utils.overwrittenFunction(
        VehicleMotor.setTransmissionDirection,
        function(self, superFunc, direction)
            superFunc(self, direction)
            local vehicle = self.vehicle
            -- Only re-apply while one of the limit sources is active, so other
            -- scripts keep whatever limits they configured themselves.
            if vehicle ~= nil
                and (M.getEffectRuntime(vehicle, TRANSMISSION_RATIO_EFFECT_NAME) ~= nil
                    or M.getEffectRuntime(vehicle, "MAX_SPEED_MODIFIER") ~= nil) then
                M.applyElectronicMaxSpeedLimit(vehicle)
            end
        end
    )
end

-- ----------------------------------------------------------
--       TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT
-- ----------------------------------------------------------

-- value: chance per shift (>= 1 refuses the shift), duration: delay in ms.
M.ENGAGEMENT_LAG_DEFAULT_DELAY_MS = 800

function M.getEngagementLagDelayMs(effect)
    local duration = effect ~= nil and effect.extraData ~= nil and tonumber(effect.extraData.duration) or nil
    if duration == nil or duration <= 0 then
        return M.ENGAGEMENT_LAG_DEFAULT_DELAY_MS
    end
    return duration
end

M.EffectRegistry.TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT.handler = {
    getEffectName = function()
        return "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT:", effectData.value)

        local effectName = handler.getEffectName()

        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = function(v, dt)

                if v:getIsMotorStarted() then
                    local effect = getEffectState(v, "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT")
                    if effect and effect.value > 0 and effect.extraData.status ~= "IDLE" then
                        local motor = v:getMotor()
                        effect.extraData.timer = effect.extraData.timer + dt

                        if effect.extraData.timer > M.getEngagementLagDelayMs(effect) and effect.extraData.status == "DELAYED" then
                            effect.extraData.timer = 0
                            -- PASSED lets our own applyTargetGear through the hook.
                            effect.extraData.status = "PASSED"
                            -- The delayed gear bites at once: a harsh driveline clunk.
                            if v.isServer and M.getEngagementLagDelayMs(effect) >= M.DRIVELINE_CLUNK_MIN_ENGAGEMENT_LAG * 1000 then
                                playBreakdownSound(v, "vehicle.drivelineClunk" .. math.random(1, M.DRIVELINE_CLUNK_VARIANTS))
                            end
                            motor:applyTargetGear()
                            -- MR eases every engagement in (20 % of the ratio
                            -- step per frame from mrLastMinGearRatioSet, which
                            -- starts at the engine-matched ratio). Moving that
                            -- start towards the target by the severity skips
                            -- part of the smoothing: the gear bites harder.
                            local motorized = v.spec_motorized
                            local target = motor.minGearRatio
                            if motorized ~= nil and motorized.mrLastMinGearRatioSet ~= nil
                                and target ~= nil and target ~= 0 then
                                local harshness = math.clamp(tonumber(effect.value) or 0, 0, 1)
                                local diffRot = tonumber(motor.differentialRotSpeed) or 0
                                local engineRot = tonumber(motor.mrLastMotorObjectRotSpeed) or 0
                                local matched = math.abs(diffRot) > 0.5 and engineRot / diffRot or 0
                                if matched ~= 0 and (matched > 0) == (target > 0) then
                                    motorized.mrLastMinGearRatioSet = matched + (target - matched) * harshness
                                else
                                    motorized.mrLastMinGearRatioSet = target
                                end
                            end
                            -- Every following shift is delayed again. A window
                            -- without delay (old "duration") swallowed most
                            -- shifts, because MR shifts every ~0.7 s.
                            effect.extraData.status = "IDLE"
                        end
                    end
                end
            end
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT effect.")

        local effectName = handler.getEffectName()
        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
        end

        -- A pending engagement holds the driveline open; finish it so the
        -- vehicle is not left in neutral when the effect goes away.
        local runtime = M.getEffectRuntime(vehicle, effectName)
        local wasDelayed = runtime ~= nil and runtime.status == "DELAYED"
        if runtime ~= nil then
            runtime.status = "IDLE"
            runtime.timer = 0
        end
        local motor = vehicle.getMotor ~= nil and vehicle:getMotor() or nil
        if wasDelayed and motor ~= nil and motor.gear == 0
            and motor.targetGear ~= nil and motor.targetGear ~= 0 then
            motor:applyTargetGear()
        end
    end
}

applyAdsDelayedTargetGear = function(self, superFunc)
    local vehicle = self.vehicle
    if vehicle ~= nil then
        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads ~= nil then
            local effect = getEffectState(vehicle, "TRANSMISSION_ENGAGEMENT_LAG_AND_HARSH_EFFECT")
            if effect ~= nil and effect.value ~= nil and effect.extraData.status == "IDLE" then
                if effect.value >= 1.0 then
                    -- Refuse the shift. A powershift group change keeps the
                    -- current gear engaged (previousGear is stale then).
                    self.targetGear = (self.gear ~= nil and self.gear ~= 0) and self.gear or self.previousGear
                    return superFunc(self)
                end
                -- value is the chance that this shift is delayed.
                if math.random() >= effect.value then
                    return superFunc(self)
                end
                -- Hold the driveline open until the delayed engagement.
                -- Powershift steps and group changes keep the old ratio
                -- while waiting, so without this the lag was not felt.
                self.gear = 0
                self.minGearRatio = 0
                self.maxGearRatio = 0
                effect.extraData.status = "DELAYED"
                effect.extraData.timer = 0
                return
            end
        end
    end
    return superFunc(self)
end

if VehicleMotor ~= nil and VehicleMotor.applyTargetGear ~= nil then
    VehicleMotor.applyTargetGear = Utils.overwrittenFunction(VehicleMotor.applyTargetGear, applyAdsDelayedTargetGear)
end


-- ==========================================================
--                  HYDRAULIC PERFORMANCE
-- ==========================================================

local function isHydraulicHoldDriftBlockedByFold(implement)
    if implement == nil then
        return false
    end

    if implement.getIsUnfolded ~= nil then
        local isUnfolded = implement:getIsUnfolded()
        if isUnfolded ~= nil then
            return not isUnfolded
        end
    end

    if implement.getFoldAnimTime ~= nil then
        local foldAnimTime = implement:getFoldAnimTime()
        if foldAnimTime ~= nil then
            return foldAnimTime < 0.99
        end
    end

    return false
end

local function setHydraulicHoldDriftSpeedLimitBypass(implement, enabled)
    if implement == nil or implement.doCheckSpeedLimit == nil then
        return
    end

    if implement.ads_holdDriftOrigDoCheckSpeedLimit == nil then
        implement.ads_holdDriftOrigDoCheckSpeedLimit = implement.doCheckSpeedLimit
        implement.doCheckSpeedLimit = function(obj, ...)
            if obj.ads_holdDriftBypassSpeedLimit == true then
                local attacherVehicle = obj.getAttacherVehicle ~= nil and obj:getAttacherVehicle() or nil
                if attacherVehicle ~= nil then
                    return false
                end
                obj.ads_holdDriftBypassSpeedLimit = false
            end

            local origFunc = obj.ads_holdDriftOrigDoCheckSpeedLimit
            if origFunc ~= nil then
                return origFunc(obj, ...)
            end

            return false
        end
    end

    implement.ads_holdDriftBypassSpeedLimit = enabled == true
end

local function restoreHydraulicHoldDriftSpeedLimitBypass(implement)
    if implement == nil then
        return
    end

    if implement.ads_holdDriftOrigDoCheckSpeedLimit ~= nil then
        implement.doCheckSpeedLimit = implement.ads_holdDriftOrigDoCheckSpeedLimit
        implement.ads_holdDriftOrigDoCheckSpeedLimit = nil
    end

    implement.ads_holdDriftBypassSpeedLimit = nil
end

-- flowRatio is the pump-flow speed ratio of the function (ADS_Hydraulic.getFlowRatio).
local function getHydraulicPerformance(hydraulicModifier, flowRatio)
    -- A load above the relief pressure does not move at all.
    if (tonumber(flowRatio) or 1) <= 0 then return 0 end
    local minimumPerformance = math.clamp(
        tonumber(ADS_Config.HYDRAULICS.MIN_SPEED_PERFORMANCE) or 0.01,
        0.0001,
        1.0
    )
    return math.max(minimumPerformance, (1.0 + (tonumber(hydraulicModifier) or 0)) * (tonumber(flowRatio) or 1))
end

local function getFlowRatio(vehicle, functionId, arm)
    return ADS_Hydraulic ~= nil and ADS_Hydraulic.getFlowRatio(vehicle, functionId, arm) or 1
end

-- Speed modifier of the hydraulics from wear and failures. The pump and the
-- valve block act through the simulation (lost delivery, spool leakage, relief
-- pressure); without the simulation their effects slow the hydraulics here.
function M.getHydraulicSpeedModifier(rootVehicle)
    local effect = M.resolveEffect(rootVehicle, "HYDRAULIC_SPEED_MODIFIER")
    local modifier = effect ~= nil and tonumber(effect.value) or 0
    local simulation = ADS_Config.HYDRAULICS.SIMULATION
    if simulation == nil or simulation.ENABLED ~= true then
        local leakage = M.resolveEffect(rootVehicle, "HYDRAULIC_PUMP_LEAKAGE_EFFECT")
        local loss = M.resolveEffect(rootVehicle, "HYDRAULIC_PUMP_DELIVERY_LOSS")
        local opening = M.resolveEffect(rootVehicle, "HYDRAULIC_VALVE_OPENING_LOSS")
        modifier = modifier - (opening ~= nil and tonumber(opening.value) or 0)
        local hoseLeakage = M.resolveEffect(rootVehicle, "HYDRAULIC_HOSE_LEAKAGE_EFFECT")
        local hoseLoss = hoseLeakage ~= nil and tonumber(hoseLeakage.value) or 0
        local valveLeakage = M.resolveEffect(rootVehicle, "HYDRAULIC_VALVE_LEAKAGE_EFFECT")
        local reliefLoss = M.resolveEffect(rootVehicle, "HYDRAULIC_RELIEF_PRESSURE_LOSS")
        local failed = M.resolveEffect(rootVehicle, "HYDRAULIC_VALVE_BLOCK_FAILED")
        local scale = ADS_Config.HYDRAULICS.PUMP.LEGACY_SPEED_SCALE
        local pumpLoss = ((leakage ~= nil and tonumber(leakage.value) or 0)
            + (valveLeakage ~= nil and tonumber(valveLeakage.value) or 0)
            + (reliefLoss ~= nil and tonumber(reliefLoss.value) or 0)) * scale
            + (loss ~= nil and tonumber(loss.value) or 0)
            + (failed ~= nil and tonumber(failed.value) or 0)
            + (hoseLoss >= 1 and 1 or hoseLoss * scale)
        modifier = math.max(modifier - pumpLoss, -1)
    end
    return modifier
end

-- Speed modifier of an attached implement's own hydraulic components (0..-1).
function M.getImplementHydraulicSpeedModifier(vehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystemImplement == nil then
        return 0
    end
    if ADS_Headers ~= nil and ADS_Headers.hasSeparateCylinderCircuit(vehicle) then
        local components = vehicle.spec_AdvancedDamageSystemImplement.components
        local cylinder = components and components.implementHydraulicCylinders
        if cylinder ~= nil and cylinder.installed == false then return -1 end
        if M.resolveEffect(vehicle, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER") == nil then return 0 end
        return M.resolveEffectForComponent(vehicle, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", "implementHydraulicCylinders")
    end
    if M.hasImplementDismantledHydraulics ~= nil and M.hasImplementDismantledHydraulics(vehicle) then
        return -1.0
    end
    local effect = M.resolveEffect(vehicle, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
    return math.clamp(tonumber(effect ~= nil and effect.value or 0) or 0, -1.0, 0.0)
end

-- Combines tractor pump/hydraulic performance with implement hydraulic losses
-- multiplicatively so either side failing stops motion cleanly while preserving
-- independent scaling when both are partially degraded.
function M.combineImplementHydraulicPerformance(vehicle, tractorPerformance, implementModifier, channel)
    local basePerf = math.max(tonumber(tractorPerformance) or 1.0, 0.0)
    local mod = math.clamp(tonumber(implementModifier) or 0.0, -1.0, 0.0)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if mod == 0 then
        if spec ~= nil and spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER ~= nil then
            spec.effectRuntime.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = nil
        end
        return basePerf
    end

    local implPerf = math.clamp(1.0 + mod, 0.0, 1.0)
    local effective = 0.0
    if basePerf > 0 and implPerf > 0 then
        local minimumPerformance = math.clamp(
            tonumber(ADS_Config.HYDRAULICS.MIN_SPEED_PERFORMANCE) or 0.01,
            0.0001,
            1.0
        )
        effective = math.max(minimumPerformance, basePerf * implPerf)
    end

    if spec ~= nil then
        spec.effectRuntime = spec.effectRuntime or {}
        spec.effectRuntime.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = {
            status = effective <= 0 and "STALLED" or "ACTIVE",
            active = true,
            channel = tostring(channel or "-"),
            tractorPerf = basePerf,
            implPerf = implPerf,
            effectivePerf = effective
        }
    end
    return effective
end

-- Speed factor of an implement animation driven by the machine's hydraulics:
-- 1 for animations that are not hydraulic, 0 for a stalled function.
function M.getHydraulicAnimationSpeed(vehicle, animationName)
    local functionId = ADS_Hydraulic.getAnimationFunction(vehicle, animationName)
    if functionId == nil then return 1 end
    local rootVehicle = vehicle.getRootVehicle ~= nil and vehicle:getRootVehicle() or vehicle
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) or nil
    local autonomous = header ~= nil and header.hydraulicCylindersUseOwnCircuit
    local modifier = autonomous and 0 or M.getHydraulicSpeedModifier(rootVehicle)
    local flowRatio = autonomous and 1 or getFlowRatio(rootVehicle, functionId)
    local implementModifier = M.getImplementHydraulicSpeedModifier(vehicle)
    local channel = functionId == ADS_Hydraulic.FUNCTIONS.FOLD and "foldable"
        or (functionId == ADS_Hydraulic.FUNCTIONS.TURNOVER and "plowRotation" or "animation")
    if modifier == 0 and flowRatio >= 1 and implementModifier == 0 then
        return M.combineImplementHydraulicPerformance(vehicle, 1, 0, channel)
    end
    return M.combineImplementHydraulicPerformance(
        vehicle,
        getHydraulicPerformance(modifier, flowRatio),
        implementModifier,
        channel
    )
end

-- ----------------------------------------------------------
--                HYDRAULIC_SPEED_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.HYDRAULIC_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying HYDRAULIC_SPEED_MODIFIER effect")
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing HYDRAULIC_SPEED_MODIFIER effect.")
    end
}

-- ----------------------------------------------------------
--              HYDRAULIC_HOLD_DRIFT_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.HYDRAULIC_HOLD_DRIFT_EFFECT.handler = {
    getEffectName = function()
        return "HYDRAULIC_HOLD_DRIFT_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying HYDRAULIC_HOLD_DRIFT_EFFECT:", effectData.value)
        local activeFunc = function(v, dt)
            if v.isServer == false then return end
            local joints = v.spec_attacherJoints
            if joints == nil then return end
            for _, entry in pairs(joints.attachedImplements or {}) do
                local joint = joints.attacherJoints[entry.jointDescIndex]
                if entry.object ~= nil and M.isRearThreePointHitchJoint(joint) and joint.allowsLowering
                    and joint.moveDown == false and not joint.isMoving
                    and (joint.moveAlpha or 0) <= (joint.upperAlpha or 0) + 0.0001 then
                    local samples = v.spec_AdvancedDamageSystem.hydraulicHoldDriftCache
                    local state = samples ~= nil and samples.hitches[entry.jointDescIndex] or nil
                    if state ~= nil and state.speedRatio > 0 then
                        joint.ads_holdDriftForced = true
                        v.spec_attacherJoints.adsHoldDriftCleanup = true
                        -- Leakage changes pose, not the player's lower command.
                    end
                end
            end
        end
        addFuncToActive(vehicle, handler.getEffectName(), activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing HYDRAULIC_HOLD_DRIFT_EFFECT effect.")
        if vehicle.spec_attacherJoints ~= nil and vehicle.spec_attacherJoints.attachedImplements ~= nil then
            for _, implementData in pairs(vehicle.spec_attacherJoints.attachedImplements) do
                if implementData.object ~= nil then
                    restoreHydraulicHoldDriftSpeedLimitBypass(implementData.object)
                end

                -- Severity changes also invoke remove/apply. Preserve the pose
                -- until the authoritative tick sees whether the effect still exists.
            end
        end

        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ==========================================================
--                 SCOPED HYDRAULIC SPEED
-- ==========================================================

local function getHydraulicEffectValue(vehicle, effectName)
    local ads = vehicle.spec_AdvancedDamageSystem
    local cached = ads ~= nil and ads.resolvedEffectCache ~= nil and ads.resolvedEffectCache[effectName] or nil
    if cached ~= nil and cached.revision == ads.effectRevision and cached.effect == false then return 0 end
    local effect = M.resolveEffect(vehicle, effectName)
    return effect ~= nil and (tonumber(effect.value) or 0) or 0
end

local function packHydraulicResults(...)
    return { n = select("#", ...), ... }
end

local function getWorkEquipmentWheelSupport(vehicle)
    local known, missing = 0, 0
    for _, wheel in ipairs((vehicle.spec_wheels or {}).wheels or {}) do
        local physics = wheel.physics
        local contact = nil
        if physics ~= nil then
            if physics.wheelShapeCreated ~= false then contact = physics.hasGroundContact end
        else
            contact = wheel.hasGroundContact
        end
        if contact ~= nil then
            known = known + 1
            if contact == false then missing = missing + 1 end
        end
    end
    return missing, known
end

local function hasHydraulicWheelSupportLost(vehicle, state)
    if state == nil then return false end
    local missing = getWorkEquipmentWheelSupport(vehicle)
    local groundConfig = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
    return missing > 0 and ((state.supportWheelCount or 0) > 0
        or (state.groundClearance ~= nil and state.groundClearance <= groundConfig.GROUND_RAYCAST_OFFSET))
end

local function hitchHoldStateMatches(state, object, isServer)
    if state == nil then return false end
    if state.implement ~= nil then return state.implement == object end
    if not isServer and state.networkId > 0 then return state.networkId == getHitchNetworkId(object) end
    return state.implementId == getHitchImplementIdentity(object)
end

local function restoreHitchHoldPose(vehicle, joint, alpha, implement)
    joint.moveAlpha = math.clamp(alpha, 0, 1)
    local upper, lower = joint.upperAlpha or 0, joint.lowerAlpha or 1
    joint.moveLimitAlpha = lower ~= upper and math.clamp((joint.moveAlpha - upper) / (lower - upper), 0, 1) or 1
    vehicle:updateAttacherJointRotationNodes(joint, joint.moveAlpha)
    vehicle:updateAttacherJointRotation(joint, implement)
    joint.jointFrameInvalid = true
end

function M.setHydraulicHitchMoveDown(self, superFunc, index, moveDown, noEventSend)
    local joint = (self.spec_attacherJoints.attacherJoints or {})[index]
    if joint ~= nil and joint.ads_holdDriftLogicalMoveDown ~= nil then
        joint.moveDown = joint.ads_holdDriftLogicalMoveDown
        joint.ads_holdDriftLogicalMoveDown = nil
    end
    local wasDrifting = joint ~= nil and joint.ads_holdDriftForced == true
    if wasDrifting then
        joint.ads_holdDriftForced, joint.ads_holdDriftPreviousAlpha = false, nil
        self.spec_attacherJoints.adsHoldDriftCleanup = true
        local ads = self.spec_AdvancedDamageSystem
        if ads ~= nil then
            if ads.hydraulicHoldDriftCache ~= nil then ads.hydraulicHoldDriftCache.hitches[index] = nil end
            local state = ads.hitchHoldDriftStates[index]
            if state ~= nil then state.forced, state.moveDown = false, moveDown == true end
            ads.hitchHoldRestorePending[index] = nil
        end
        if self.isServer == false then joint.ads_holdDriftCommandPending = moveDown == true end
    end
    local unchangedRaise = wasDrifting and moveDown == false and joint.moveDown == false
    local result = superFunc(self, index, moveDown, noEventSend)
    if unchangedRaise then
        -- Explicit controller/AI raise commands can arrive while leakage still
        -- has the raised status. Restart lifting and replicate their cancellation.
        joint.isMoving = true
        VehicleLowerImplementEvent.sendEvent(self, index, false, noEventSend)
    end
    if wasDrifting and self.isServer ~= false then M.markDirty(self) end
    return result
end

do
-- FS25 recomputes moveTime inside onUpdateTick immediately before interpolation.
-- A fixed implement can return identical limits, including on the next raise.
-- Scope the guard to the native call. Only inspect joints on the zero-time path.
-- TODO: Re-enable after reproducing the Xylon hitch error on the test build.
local HITCH_ZERO_TIME_GUARD = false
local hitchTravel = {}

function hitchTravel.move(current, lower, upper, time, dt, raise, ...)
    if time == 0 and hitchTravel.spec ~= nil then
        local spec = hitchTravel.spec
        for _, entry in pairs(spec.attachedImplements) do
            local joint = spec.attacherJoints[entry.jointDescIndex]
            if joint ~= nil and joint.allowsLowering and joint.moveTime == 0
                and joint.moveAlpha == current and (not joint.moveDown) == raise
                -- Lowering writes the freshly calculated limits only after this call.
                and (joint.moveDown or (joint.lowerAlpha == lower and joint.upperAlpha == upper)) then
                -- With no time to interpolate, hold the nearest valid position.
                return math.clamp(current, math.min(lower, upper), math.max(lower, upper))
            end
        end
    end
    return hitchTravel.original(current, lower, upper, time, dt, raise, ...)
end

function hitchTravel.finish(previous, ok, ...)
    hitchTravel.spec = previous
    if previous == nil then
        Utils.getMovedLimitedValue = hitchTravel.original
        hitchTravel.original = nil
    end
    return ok, ...
end

function hitchTravel.call(self, superFunc, dt, ...)
    if not HITCH_ZERO_TIME_GUARD or Utils == nil or Utils.getMovedLimitedValue == nil then return pcall(superFunc, self, dt, ...) end
    local previous = hitchTravel.spec
    if previous == nil then
        hitchTravel.original = Utils.getMovedLimitedValue
        Utils.getMovedLimitedValue = hitchTravel.move
    end
    hitchTravel.spec = self.spec_attacherJoints
    return hitchTravel.finish(previous, pcall(superFunc, self, dt, ...))
end

function hitchTravel.result(ok, ...)
    if not ok then error((...), 0) end
    return ...
end

function hitchTravel.neutral(self, superFunc, dt, ...)
    if not HITCH_ZERO_TIME_GUARD then return superFunc(self, dt, ...) end
    local attached = self.spec_attacherJoints.attachedImplements
    if attached == nil or next(attached) == nil then return superFunc(self, dt, ...) end
    return hitchTravel.result(hitchTravel.call(self, superFunc, dt, ...))
end

function ADS_VehiclePerformance.applyHydraulicDamageToAttacher(self, superFunc, dt, ...)
    local spec = self.spec_attacherJoints
    if spec == nil then
        return superFunc(self, dt, ...)
    end
    local rootVehicle = self:getRootVehicle()
    -- Only reuse a neutral result for this root and simulation mode. Flow
    -- can change between frames without an effect revision (shared pump).
    local simulation = ADS_Config.HYDRAULICS.SIMULATION
    local simulated = simulation ~= nil and simulation.ENABLED == true
    local flowRatio = getFlowRatio(rootVehicle, "lift")
    local ads = self.spec_AdvancedDamageSystem
    local cacheable = self == rootVehicle and ads ~= nil
    local samples = ads ~= nil and ads.hydraulicHoldDriftCache or nil
    local hitches = samples ~= nil and samples.hitches or nil
    local cleanup = spec.adsHoldDriftCleanup
        or (ads ~= nil and ads.hitchHoldDriftStates ~= nil and next(ads.hitchHoldDriftStates) ~= nil)
        or (ads ~= nil and ads.hitchHoldRestorePending ~= nil and next(ads.hitchHoldRestorePending) ~= nil)
        or (hitches ~= nil and next(hitches) ~= nil)
    if cacheable and not cleanup and flowRatio >= 1 and ads.neutralHitchRevision ~= nil
        and ads.neutralHitchRevision == ads.effectRevision and ads.neutralHitchSimulated == simulated then
        return hitchTravel.neutral(self, superFunc, dt, ...)
    end
    local hydraulicModifier = M.getHydraulicSpeedModifier(rootVehicle)
    local holdModifier = self == rootVehicle and getHydraulicEffectValue(rootVehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT") or 0
    -- Damaged links hold back only the raising of the rear hitch.
    local linkageModifier = self == rootVehicle
        and getHydraulicEffectValue(rootVehicle, "HITCH_SPEED_MODIFIER") or 0
    local hitchModifier = 0
    -- Leaking hitch cylinders act through the simulation; without it they
    -- slow the hitch here (a failed cylinder stops it).
    if self == rootVehicle and (simulation == nil or simulation.ENABLED ~= true) then
        local leakage = getHydraulicEffectValue(rootVehicle, "HITCH_CYLINDER_LEAKAGE_EFFECT")
        local loss = leakage >= 1 and 1 or leakage * ADS_Config.HYDRAULICS.PUMP.LEGACY_SPEED_SCALE
        hitchModifier = -loss
    end
    if holdModifier > 0 then
        spec.adsHoldDriftCleanup = true
    elseif cleanup then
        spec.adsHoldDriftCleanup = nil
        for _, joint in pairs(spec.attacherJoints or {}) do
            joint.ads_holdDriftForced, joint.ads_holdDriftPreviousAlpha, joint.ads_holdDriftCommandPending = nil, nil, nil
        end
        for _, entry in pairs(spec.attachedImplements or {}) do
            if entry.object ~= nil then restoreHydraulicHoldDriftSpeedLimitBypass(entry.object) end
        end
        if ads ~= nil then
            if ads.hitchHoldDriftStates ~= nil and next(ads.hitchHoldDriftStates) ~= nil then
                ads.hitchHoldDriftStates = {}
                M.markDirty(self)
            end
            if ads.hitchHoldRestorePending ~= nil and next(ads.hitchHoldRestorePending) ~= nil then
                ads.hitchHoldRestorePending = {}
            end
            if hitches ~= nil and next(hitches) ~= nil then ads.hydraulicHoldDriftCache.hitches = {} end
        end
    end
    if hydraulicModifier == 0 and holdModifier == 0 and hitchModifier == 0 and linkageModifier == 0
        and flowRatio >= 1 then
        if cacheable and (self.getIsADSExcluded == nil or not self:getIsADSExcluded()) then
            ads.neutralHitchRevision, ads.neutralHitchSimulated = ads.effectRevision, simulated
        end
        return hitchTravel.neutral(self, superFunc, dt, ...)
    end

    local globalPerformance = getHydraulicPerformance(hydraulicModifier, flowRatio)
    local hitchPerformance = math.clamp(1 + hitchModifier, 0, 1)
    local linkagePerformance = math.clamp(1 + linkageModifier, 0, 1)
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    local originals, drifts, seen = {}, {}, {}
    local paused = false
    for _, implement in ipairs(spec.attachedImplements or {}) do
        local joint = spec.attacherJoints[implement.jointDescIndex]
        if implement.object ~= nil and joint ~= nil and originals[joint] == nil then
            local index = implement.jointDescIndex
            local rear = M.isRearThreePointHitchJoint(joint)
            local cached = ads ~= nil and ads.hitchHoldDriftStates[index] or nil
            if not hitchHoldStateMatches(cached, implement.object, self.isServer ~= false) then
                if cached ~= nil then
                    joint.ads_holdDriftForced, joint.ads_holdDriftPreviousAlpha, joint.ads_holdDriftCommandPending = nil, nil, nil
                end
                cached = nil
                if ads ~= nil then ads.hitchHoldDriftStates[index], ads.hitchHoldRestorePending[index] = nil, nil end
            elseif rear and holdModifier > 0 and ads.hitchHoldRestorePending[index] then
                if joint.ads_holdDriftCommandPending ~= nil and not cached.forced
                    and cached.moveDown == joint.ads_holdDriftCommandPending then
                    joint.ads_holdDriftCommandPending = nil
                end
                if cached.legacyMoveDown and self.isServer ~= false and joint.moveDown then
                    self:setJointMoveDown(index, false, false)
                    cached.legacyMoveDown = nil
                end
                if cached.moveDown == joint.moveDown and joint.ads_holdDriftCommandPending == nil then
                    restoreHitchHoldPose(self, joint, cached.alpha, implement.object)
                    joint.ads_holdDriftForced = cached.forced
                end
                ads.hitchHoldRestorePending[index] = nil
            end
            local samples = ads ~= nil and ads.hydraulicHoldDriftCache or nil
            local sample = samples ~= nil and samples.hitches[index] or nil
            if sample ~= nil and (sample.implement ~= implement.object or sample.strength ~= holdModifier
                or math.abs((joint.moveAlpha or 0) - sample.sampleAlpha) > 0.000001) then
                samples.hitches[index], sample = nil, nil
            end
            local forcedDrift = rear and holdModifier > 0
                and joint.ads_holdDriftCommandPending == nil
                and (self.isServer ~= false and joint.ads_holdDriftForced == true
                    or self.isServer == false and cached ~= nil and cached.moveDown == joint.moveDown and cached.forced)
            local performance = 1
            if forcedDrift then
                if self.isServer == false then
                    performance = cached.speedRatio
                else
                    local state = sample
                    performance = not joint.moveDown and state ~= nil and state.speedRatio or 0
                    local wheelSupportLost = hasHydraulicWheelSupportLost(self, state)
                    if wheelSupportLost then performance = 0 end
                    if state ~= nil and wheelSupportLost
                        and joint.ads_holdDriftPreviousAlpha ~= nil then
                        restoreHitchHoldPose(self, joint, joint.ads_holdDriftPreviousAlpha, implement.object)
                        joint.ads_holdDriftPreviousAlpha = nil
                        state.sampleAlpha = joint.moveAlpha
                        state.speedRatio = 0
                    end
                    if state ~= nil and state.groundClearance ~= nil and dt > 0 then
                        local groundConfig = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
                        local allowed = math.max(state.groundClearance - groundConfig.GROUND_STOP_CLEARANCE, 0)
                            / state.heightPerAlpha
                        performance = math.min(performance, allowed * math.max(joint.moveDefaultTime or 0, 0) / dt)
                    end
                end
                if performance <= 0 then joint.ads_holdDriftPreviousAlpha = nil end
                drifts[joint] = {alpha = joint.moveAlpha, performance = performance}
                joint.isMoving = performance > 0
            elseif joint.moveDown == false then
                performance = rear and globalPerformance * linkagePerformance or globalPerformance
            elseif self.isServer == false and rear and holdModifier > 0 and joint.moveDown == true
                and joint.ads_holdDriftCommandPending == nil
                and (cached == nil or not cached.moveDown) then
                -- A native lower event can arrive before its ADS pose packet.
                -- Wait for server authority rather than dropping at full speed.
                performance = 0
            end
            -- A local lift-speed fault restricts commanded movement, not gravity
            -- drift. Trailer and loader coupling joints are not three-point hitches.
            if not forcedDrift and implementType ~= nil and joint.jointType == implementType then
                performance = performance * hitchPerformance
            end
            if self.isServer ~= false and rear and holdModifier > 0 then seen[index] = implement end
            if forcedDrift and performance > 0 then setHydraulicHoldDriftSpeedLimitBypass(implement.object, true)
            else restoreHydraulicHoldDriftSpeedLimitBypass(implement.object) end
            if not forcedDrift then joint.ads_holdDriftPreviousAlpha = nil end
            if not forcedDrift and samples ~= nil then samples.hitches[index] = nil end
            -- onPostAttach can claim height control inside superFunc. Leave the
            -- flag intact both for its detach backup and after this tick.
            local inputJoint = implement.attachingIsInProgress and implement.object.spec_attacherJointControl
                and implement.object.spec_attachable.attacherJoint
            if performance ~= 1 and joint.allowsLowering == true
                and not (inputJoint and inputJoint.isControllable) then
                originals[joint] = {
                    moveDefaultTime = joint.moveDefaultTime, moveTime = joint.moveTime,
                    allowsLowering = joint.allowsLowering, performance = performance
                }
                if forcedDrift then
                    -- Native physics needs a downward direction for this step.
                    -- Keep it transient so input, saves and work state stay raised.
                    joint.ads_holdDriftLogicalMoveDown = joint.moveDown
                    joint.moveDown = true
                    paused = true
                end
                if performance == 0 then
                    paused = true
                    -- Skip only this joint's motion, avoiding infinite times and
                    -- 0 * infinity when the ground-dependent travel range is zero.
                    joint.allowsLowering = false
                else
                    joint.moveDefaultTime = joint.moveDefaultTime / performance
                    if joint.moveTime ~= nil then
                        joint.moveTime = joint.moveTime / performance
                    end
                end
            end
        end
    end

    local results = packHydraulicResults(hitchTravel.call(self, superFunc, dt, ...))
    for joint, original in pairs(originals) do
        joint.moveDefaultTime = original.moveDefaultTime
        joint.allowsLowering = original.allowsLowering
        if joint.ads_holdDriftLogicalMoveDown ~= nil then
            joint.moveDown = joint.ads_holdDriftLogicalMoveDown
            joint.ads_holdDriftLogicalMoveDown = nil
        end
        -- Vanilla recomputes moveTime while lowering as ground clearance changes.
        -- Keep that updated range, but remove our temporary speed multiplier.
        if original.performance > 0 and joint.moveTime ~= nil then
            joint.moveTime = joint.moveTime * original.performance
        else
            joint.moveTime = original.moveTime
        end
    end
    if not results[1] then
        if paused then AttacherJoints.updateActionEvents(self) end
        print("ERROR in original AttacherJoints.onUpdateTick: " .. tostring(results[2]))
        return nil
    end
    if self.isServer ~= false and ads ~= nil then
        local completed = false
        for index in pairs(ads.hitchHoldDriftStates) do
            if seen[index] == nil and not ads.hitchHoldRestorePending[index] then ads.hitchHoldDriftStates[index] = nil end
        end
        for index, entry in pairs(seen) do
            local joint = spec.attacherJoints[index]
            local drift = joint.ads_holdDriftForced == true and drifts[joint] or nil
            if drift == nil and not joint.moveDown and math.abs(joint.moveAlpha - (joint.upperAlpha or 0)) <= 0.0001 then
                -- Vanilla tests its previous alpha before assigning the final
                -- pose. A large tick can otherwise leave a completed raise moving.
                joint.isMoving = false
            end
            if drift ~= nil and joint.moveAlpha ~= drift.alpha then joint.ads_holdDriftPreviousAlpha = drift.alpha end
            local samples = ads.hydraulicHoldDriftCache
            local sample = samples ~= nil and samples.hitches[index] or nil
            if sample ~= nil then
                if drift ~= nil and sample.groundClearance ~= nil then
                    sample.groundClearance = sample.groundClearance
                        - math.abs(joint.moveAlpha - drift.alpha) * sample.heightPerAlpha
                end
                sample.sampleAlpha = joint.moveAlpha
            end
            local groundConfig = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
            -- A spent clearance budget predicts contact. Commit only after a
            -- periodic sample confirms it, allowing next-frame wheel rollback.
            local reachedGround = sample ~= nil and sample.isGroundSupported and sample.groundClearance ~= nil
                and sample.groundClearance <= groundConfig.GROUND_STOP_CLEARANCE + 0.000001
                and not hasHydraulicWheelSupportLost(self, sample)
            if drift ~= nil and not joint.moveDown
                and ((joint.moveAlpha or 0) >= (joint.lowerAlpha or 1) - 0.000001 or reachedGround) then
                -- Commit the lowered work state once the passive stroke actually
                -- finishes. Pin it there until a real raise/lower command arrives.
                self:setJointMoveDown(index, true, false)
                restoreHitchHoldPose(self, joint, joint.moveAlpha, entry.object)
                joint.ads_holdDriftForced = true
                joint.isMoving = false
                drift.performance = 0
                completed = true
            end
            ads.hitchHoldDriftStates[index] = {implement = entry.object,
                implementId = getHitchImplementIdentity(entry.object), networkId = getHitchNetworkId(entry.object),
                alpha = joint.moveAlpha, speedRatio = drift ~= nil and drift.performance or 1,
                forced = drift ~= nil, moveDown = joint.moveDown == true}
        end
        -- Continuous poses use the regular ADS cadence. Completion is a
        -- command-state change, so publish its final pose without waiting.
        if completed then M.markDirty(self) end
    end
    if paused then
        -- Refresh input with the real command and capabilities after the native
        -- physics step, keeping the lower button available during passive drift.
        AttacherJoints.updateActionEvents(self)
    end
    return unpack(results, 2, results.n)
end

end

local HYDRAULIC_SPEED_CHANNELS = { "rot", "trans", "anim" }

-- ----------------------------------------------------------
--              WORK_EQUIPMENT_HOLD_DRIFT_EFFECT
-- ----------------------------------------------------------

-- Keep physical underside queries separate from static-world support queries.
local function isWorkEquipmentNodeUnder(node, roots)
    while node ~= nil and node ~= 0 do
        if roots[node] then return true end
        if getParent == nil then break end
        node = getParent(node)
    end
    return false
end

function M.workEquipmentGroundRaycastCallback(context, node, x, y, z, distance, nx, ny, nz, subShapeIndex, shapeId)
    if node == nil or node == 0 or (getHasTrigger ~= nil and getHasTrigger(node)) then return true end
    if shapeId ~= nil and shapeId ~= 0 and getHasTrigger ~= nil and getHasTrigger(shapeId) then return true end
    if isWorkEquipmentNodeUnder(node, context.ignoredNodes)
        or isWorkEquipmentNodeUnder(shapeId, context.ignoredNodes) then return true end
    if ny == nil or ny > 0 then context.height = math.max(context.height or -math.huge, y) end
    return true
end

-- The AABB is a broad-phase envelope, not a contact surface. Near the ground,
-- upward rays locate the actual underside of this body, excluding triggers,
-- other bodies and empty space at the corners of a rotated envelope.
function M.workEquipmentBodyRaycastCallback(context, node, x, y, z, distance, nx, ny, nz, subShapeIndex, shapeId)
    if (getHasTrigger ~= nil and node ~= nil and node ~= 0 and getHasTrigger(node))
        or (getHasTrigger ~= nil and shapeId ~= nil and shapeId ~= 0 and getHasTrigger(shapeId)) then return true end
    if not isWorkEquipmentNodeUnder(shapeId, context.bodyNodes)
        and not isWorkEquipmentNodeUnder(node, context.bodyNodes) then return true end
    if context.height == nil or y < context.height then context.height = y end
    -- Native raycastAll uses true to keep reporting, including after rejected
    -- hits. Keep the lowest body hit regardless of callback order.
    return true
end

function M.workEquipmentBodyOverlapCallback(context, node)
    if node ~= nil and node ~= 0 and not (getHasTrigger ~= nil and getHasTrigger(node))
        and isWorkEquipmentNodeUnder(node, context.bodyNodes) then context.hasBody = true end
    return true
end

-- Find the bottom of the actual body, including narrow tines and tilted pallet
-- feet between ray samples. Queries are read-only and limited to nearby bodies.
local function getWorkEquipmentBodyBottom(target, bounds, upperHeight, offset, config)
    if overlapBox == nil then return nil end
    local minX, maxX, minY, maxY, minZ, maxZ = unpack(bounds)
    local baseY = minY - offset
    local tolerance = math.max(tonumber(config.GROUND_QUERY_TOLERANCE) or 0.002, 0.0001)
    local iterations = math.clamp(tonumber(config.GROUND_QUERY_MAX_ITERATIONS) or 12, 1, 20)
    local context = {bodyNodes = {[target.node] = true},
        workEquipmentBodyOverlapCallback = M.workEquipmentBodyOverlapCallback}
    local function containsBody(x1, x2, y2, z1, z2)
        context.hasBody = false
        overlapBox((x1 + x2) * 0.5, (baseY + y2) * 0.5, (z1 + z2) * 0.5, 0, 0, 0,
            math.max((x2 - x1) * 0.5, 0.0001), math.max((y2 - baseY) * 0.5, 0.0001),
            math.max((z2 - z1) * 0.5, 0.0001), "workEquipmentBodyOverlapCallback", context,
            nil, true, true, false, true)
        return context.hasBody
    end
    local low, high = baseY, math.min(upperHeight or maxY, maxY) + tolerance
    if not containsBody(minX, maxX, high, minZ, maxZ) then return nil end
    for _ = 1, iterations do
        if high - low <= tolerance then break end
        local middle = (low + high) * 0.5
        if containsBody(minX, maxX, middle, minZ, maxZ) then high = middle else low = middle end
    end
    -- Localize the supporting corner too: terrain/platform height must be
    -- checked beneath this point, rather than beneath the envelope's center.
    for _ = 1, iterations do
        if maxX - minX <= tolerance then break end
        local middle = (minX + maxX) * 0.5
        if containsBody(minX, middle, high, minZ, maxZ) then maxX = middle else minX = middle end
    end
    for _ = 1, iterations do
        if maxZ - minZ <= tolerance then break end
        local middle = (minZ + maxZ) * 0.5
        if containsBody(minX, maxX, high, minZ, middle) then maxZ = middle else minZ = middle end
    end
    -- The lower bound cannot overestimate available clearance.
    return (minX + maxX) * 0.5, low, (minZ + maxZ) * 0.5
end

-- Tool/load collision surfaces, with bounds or authored references as a
-- fallback when physics cannot provide underside hits.
function M.getWorkEquipmentGroundClearance(vehicle, targets, carrier)
    for _, target in ipairs(targets) do
        if target.hasGroundContact == true then return 0, {} end
    end
    if getWorldTranslation == nil then return nil end
    local config = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
    local offset = math.max(tonumber(config.GROUND_RAYCAST_OFFSET) or 0.5, 0.01)
    local stopClearance = math.max(tonumber(config.GROUND_STOP_CLEARANCE) or 0.02, 0)
    local terrain = g_terrainNode or (g_currentMission ~= nil and g_currentMission.terrainRootNode)
    if not (terrain ~= nil and terrain ~= 0 and getTerrainHeightAtWorldPos ~= nil)
        and not ((raycastAll ~= nil or raycastClosest ~= nil) and CollisionFlag ~= nil) then return nil end
    local ignored = {}
    for _, object in ipairs({vehicle, carrier}) do
        for _, component in ipairs(object.components or {}) do
            if component.node ~= nil then ignored[component.node] = true end
        end
        if object.rootNode ~= nil then ignored[object.rootNode] = true end
    end
    for _, target in ipairs(targets) do ignored[target.node] = true end
    local context = { ignoredNodes = ignored }
    context.workEquipmentGroundRaycastCallback = M.workEquipmentGroundRaycastCallback
    local clearance, points, probe = nil, {}, nil
    local function sample(result, target, reference, x, y, z)
        local ground = nil
        if terrain ~= nil and terrain ~= 0 and getTerrainHeightAtWorldPos ~= nil then
            ground = getTerrainHeightAtWorldPos(terrain, x, y, z)
        end
        local cast = raycastAll or raycastClosest
        if cast ~= nil and CollisionFlag ~= nil then
            context.height = nil
            -- Search below the underside. Starting half a meter above it can
            -- mistake a nearby higher surface for support beneath the load.
            cast(x, y + stopClearance, z, 0, -1, 0, offset + stopClearance,
                "workEquipmentGroundRaycastCallback", context,
                CollisionFlag.TERRAIN + CollisionFlag.STATIC_OBJECT + CollisionFlag.ROAD)
            if context.height ~= nil then ground = math.max(ground or -math.huge, context.height) end
        end
        if ground ~= nil then
            local gap = y - ground
            if result.clearance == nil or gap < result.clearance then
                result.clearance = gap
                result.probe = {node = target.node, reference = reference,
                    x = x, y = y, z = z, groundHeight = ground}
            end
            table.insert(result.points, {x = x, y = y, z = z})
        end
    end
    for _, target in ipairs(targets) do
        local result = {points = {}}
        local minX, maxX, minY, maxY, minZ, maxZ
        if target.useBodyBounds ~= false and getRigidBodyAABB ~= nil then
            minX, maxX, minY, maxY, minZ, maxZ = getRigidBodyAABB(target.node)
        end
        if minX ~= nil and maxX ~= nil and minY ~= nil and maxY ~= nil and minZ ~= nil and maxZ ~= nil then
            sample(result, target, "body bounds", (minX + maxX) * 0.5, minY, (minZ + maxZ) * 0.5)
            sample(result, target, "body bounds", minX, minY, minZ)
            sample(result, target, "body bounds", minX, minY, maxZ)
            sample(result, target, "body bounds", maxX, minY, minZ)
            sample(result, target, "body bounds", maxX, minY, maxZ)
            if (raycastAll ~= nil or overlapBox ~= nil) and result.clearance ~= nil
                and result.clearance <= offset + stopClearance then
                local exact = {points = {}}
                local body = {bodyNodes = {[target.node] = true},
                    workEquipmentBodyRaycastCallback = M.workEquipmentBodyRaycastCallback}
                local function sampleUnderside(x, z)
                    if raycastAll == nil then return end
                    body.height = nil
                    -- No mask restriction: forks, pallets, bales and split
                    -- shapes use different groups. The callback keeps this body only.
                    raycastAll(x, minY - offset, z, 0, 1, 0, maxY - minY + offset * 2,
                        "workEquipmentBodyRaycastCallback", body)
                    if body.height ~= nil then sample(exact, target, "collision", x, body.height, z) end
                end
                for _, fx in ipairs({0.001, 0.5, 0.999}) do
                    for _, fz in ipairs({0.001, 0.5, 0.999}) do
                        sampleUnderside(minX + (maxX - minX) * fx, minZ + (maxZ - minZ) * fz)
                    end
                end
                -- Thin fork tines can fall between the envelope's grid points.
                local mount = target.object ~= nil and target.object.spec_dynamicMountAttacher or nil
                for _, fork in ipairs(mount ~= nil and mount.forks or {}) do
                    if fork.node ~= nil then
                        local x, _, z = getWorldTranslation(fork.node)
                        sampleUnderside(x, z)
                    end
                end
                local upperHeight = nil
                for _, point in ipairs(exact.points) do upperHeight = math.min(upperHeight or maxY, point.y) end
                local x, y, z = getWorkEquipmentBodyBottom(target,
                    {minX, maxX, minY, maxY, minZ, maxZ}, upperHeight, offset, config)
                if x ~= nil then sample(exact, target, "collision corner", x, y, z) end
                if exact.clearance ~= nil then result = exact end
            end
        else
            local x, y, z = getWorldTranslation(target.node)
            sample(result, target, "pivot", x, y, z)
            -- Pickup-edge references cover shovel models without a live AABB.
            local shovel = target.object ~= nil and target.object.spec_shovel or nil
            for _, entry in ipairs(shovel ~= nil and shovel.shovelNodes or {}) do
                if localToWorld ~= nil then
                    for _, side in ipairs({-0.5, 0, 0.5}) do
                        sample(result, target, "shovel edge", localToWorld(entry.node,
                            side * (entry.width or 0), entry.yOffset or 0, entry.zOffset or 0))
                    end
                end
            end
        end
        if result.clearance ~= nil and (clearance == nil or result.clearance < clearance) then
            clearance, probe = result.clearance, result.probe
        end
        for _, point in ipairs(result.points) do table.insert(points, point) end
    end
    return clearance, points, probe
end


-- Both hydraulic circuits share the weight-only holding model. Geometry is
-- used for ground safety, never for load amplification or balance tuning.
local function getHydraulicHoldBalance(ownMass, strength, payloadMass, config, selfWeightRatio)
    ownMass = math.max(ownMass, 0.001)
    local loadRatio = math.max(tonumber(selfWeightRatio) or 0, 0) + payloadMass / ownMass
    local healthyHoldRatio = math.max(tonumber(config.HEALTHY_HOLD_LOAD_RATIO) or 0, 0.001)
    local holdRatio = healthyHoldRatio * (1 - strength)
    local speedRatio = math.clamp(tonumber(config.MAX_SPEED_RATIO) or 0, 0, 1) * strength
        * math.clamp(math.max(loadRatio - holdRatio, 0) / healthyHoldRatio, 0, 1)
    return {strength = strength, ownMassTons = ownMass, payloadMassTons = payloadMass,
        loadMassTons = loadRatio * ownMass, holdingMassTons = holdRatio * ownMass, speedRatio = speedRatio}
end

function M.isRearThreePointHitchJoint(joint)
    local implementType = AttacherJoints ~= nil and AttacherJoints.JOINTTYPE_IMPLEMENT or nil
    return joint ~= nil and implementType ~= nil and joint.jointType == implementType
        and (joint.attacherJointDirection == nil or joint.attacherJointDirection < 0)
end

local function getHitchDescentPerAlpha(joint, implement, points)
    local descent = math.abs((joint.upperDistanceToGround or 1) - (joint.lowerDistanceToGround or 0))
    if getWorldTranslation ~= nil then
        for _, descriptor in ipairs({
            {joint.rotationNode, joint.upperRotation, joint.lowerRotation},
            {joint.rotationNode2, joint.upperRotation2, joint.lowerRotation2},
            {joint.jointTransform, joint.upperRotationOffset, joint.lowerRotationOffset},
            {joint.jointTransform, (implement.spec_attachable or {}).attacherJoint
                and implement.spec_attachable.attacherJoint.upperRotationOffset,
                (implement.spec_attachable or {}).attacherJoint and implement.spec_attachable.attacherJoint.lowerRotationOffset}
        }) do
            local node, upper, lower = descriptor[1], descriptor[2], descriptor[3]
            if node ~= nil and upper ~= nil and lower ~= nil then
                local angle = 0
                if type(upper) == "table" and type(lower) == "table" then
                    for i = 1, 3 do angle = angle + math.abs((upper[i] or 0) - (lower[i] or 0)) end
                elseif tonumber(upper) ~= nil and tonumber(lower) ~= nil then
                    -- Joint/implement pitch offsets are native scalar angles.
                    angle = math.abs(tonumber(upper) - tonumber(lower))
                end
                local x, y, z = getWorldTranslation(node)
                local reach = 0
                for _, point in ipairs(points or {}) do
                    reach = math.max(reach, math.sqrt((point.x - x)^2 + (point.y - y)^2 + (point.z - z)^2))
                end
                descent = descent + reach * angle
            end
        end
    end
    return math.max(descent, 0.001)
end

function M.getHitchHoldDriftState(vehicle, jointIndex, strength)
    local joints = vehicle ~= nil and vehicle.spec_attacherJoints or nil
    local joint = joints ~= nil and joints.attacherJoints[jointIndex] or nil
    if not M.isRearThreePointHitchJoint(joint) then return nil end
    local implement = nil
    for _, entry in pairs(joints.attachedImplements or {}) do
        if entry.jointDescIndex == jointIndex then implement = entry.object break end
    end
    if implement == nil then return nil end
    strength = math.clamp(tonumber(strength) or getHydraulicEffectValue(vehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT"), 0, 1)
    local config = ADS_Config.HYDRAULICS.HITCH_HOLD_DRIFT
    local payload, targets, supportWheels = ADS_VehicleState.getHitchLoadMass(implement)
    local loadScale, loadSource = ADS_VehicleState.getHitchLoadShare(implement, joint, supportWheels)
    local state = getHydraulicHoldBalance(ADS_VehicleProfile.getOwnMassTons(vehicle), strength,
        payload * loadScale, config, config.SELF_WEIGHT_RATIO * loadScale)
    state.payloadMassTons, state.supportedLoadRatio, state.supportedLoadSource = payload, loadScale, loadSource
    local clearance, points, probe = M.getWorkEquipmentGroundClearance(vehicle, targets)
    local groundConfig = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
    -- Gauge wheels reduce the effective load; only body contact stops descent.
    local supported = clearance ~= nil and clearance <= groundConfig.GROUND_STOP_CLEARANCE + 0.000001
    local missingWheels, knownWheels = getWorkEquipmentWheelSupport(vehicle)
    state.isWheelSupportLost = missingWheels > 0 and (supportWheels > 0
        or (clearance ~= nil and clearance <= groundConfig.GROUND_RAYCAST_OFFSET))
    state.supportWheelCount = supportWheels
    state.missingSupportWheels, state.knownSupportWheels = missingWheels, knownWheels
    state.isGroundSupported, state.groundClearance, state.groundProbe = supported, clearance, probe
    state.isPassiveStrokeCompleted = joint.moveDown == true and joint.ads_holdDriftForced == true
    state.isFoldBlocked = isHydraulicHoldDriftBlockedByFold(implement)
    state.heightPerAlpha = getHitchDescentPerAlpha(joint, implement, points)
    state.jointIndex, state.implement = jointIndex, implement
    if supported or state.isWheelSupportLost or state.isFoldBlocked or state.isPassiveStrokeCompleted then state.speedRatio = 0 end
    return state
end

-- Weight-only test model: increasing severity lowers the holding threshold
-- and increases creep above it. Shared with diagnostics and focused tests.
function M.getWorkEquipmentHoldDriftState(vehicle, strength, carrier)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec ~= nil and spec.adsVehicleCapabilities or nil
    if carrier == nil and (capabilities == nil or capabilities.hasWorkEquipment ~= true) then
        return nil
    end
    local config = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT
    strength = strength ~= nil and strength
        or getHydraulicEffectValue(vehicle, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT")
    strength = math.clamp(tonumber(strength) or 0, 0, 1)
    local payloadMass, supportTargets = ADS_VehicleState.getWorkEquipmentLoadMass(vehicle)
    local ownMass = ADS_VehicleProfile.getOwnMassTons(vehicle)
    if carrier ~= nil then ownMass = ownMass + ADS_VehicleProfile.getOwnMassTons(carrier) end
    local state = getHydraulicHoldBalance(ownMass, strength, payloadMass, config, config.BOOM_SELF_WEIGHT_RATIO)
    local clearance, groundPoints, groundProbe = M.getWorkEquipmentGroundClearance(vehicle, supportTargets, carrier)
    local supported = clearance ~= nil
        and clearance <= math.max(tonumber(config.GROUND_STOP_CLEARANCE) or 0.02, 0) + 0.000001
    local missingWheels, knownWheels = getWorkEquipmentWheelSupport(vehicle)
    local wheelSupportLost = missingWheels > 0 and clearance ~= nil
        and clearance <= math.max(tonumber(config.GROUND_RAYCAST_OFFSET) or 0.5, 0.01)
    if supported or wheelSupportLost then state.speedRatio = 0 end
    state.groundClearance, state.groundPoints, state.groundProbe = clearance, groundPoints, groundProbe
    state.isGroundSupported, state.isWheelSupportLost = supported, wheelSupportLost
    state.missingSupportWheels, state.knownSupportWheels = missingWheels, knownWheels
    return state
end

local function hasWorkEquipmentCommand(vehicle, scopes)
    for _, tool in ipairs(vehicle.spec_cylindered.movingTools or {}) do
        if scopes[tool] == "workEquipment" and ((tonumber(tool.move) or 0) ~= 0
            or (tonumber(tool.externalMove) or 0) ~= 0 or tool.curTargetPosition ~= nil) then
            return true
        end
    end
    return false
end

-- ==========================================================
--                  HYDRAULIC HOLD SAMPLING
-- ==========================================================

do
local function sampleWorkEquipmentHoldDrift(vehicle, strength, carrier)
    if strength <= 0 or vehicle.spec_cylindered == nil then return nil end
    local scopes = ADS_VehicleProfile.getHydraulicToolScopes(vehicle)
    if not hasWorkEquipmentCommand(vehicle, scopes) then
        return M.getWorkEquipmentHoldDriftState(vehicle, strength, carrier)
    end
end

function M.updateHydraulicHoldDriftStates(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or vehicle.isServer == false then return end
    local loader = ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
        and ADS_ImplementState.getAttachedFrontLoader(vehicle) or nil
    if loader ~= nil then
        local strength = getHydraulicEffectValue(loader, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT")
        local state = sampleWorkEquipmentHoldDrift(loader, strength, vehicle)
        loader.spec_AdvancedDamageSystemImplement.hydraulicHoldDriftCache = state ~= nil and {workEquipment = state} or nil
    end
    local workStrength = getHydraulicEffectValue(vehicle, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT")
    local hitchStrength = getHydraulicEffectValue(vehicle, "HYDRAULIC_HOLD_DRIFT_EFFECT")
    if workStrength <= 0 and hitchStrength <= 0 then
        spec.hydraulicHoldDriftCache = nil
        return loader
    end
    local samples = {hitches = {}}
    spec.hydraulicHoldDriftCache = samples
    samples.workEquipment = sampleWorkEquipmentHoldDrift(vehicle, workStrength)
    if hitchStrength > 0 then
        local joints = vehicle.spec_attacherJoints
        for _, entry in pairs(joints ~= nil and joints.attachedImplements or {}) do
            local joint = joints.attacherJoints[entry.jointDescIndex]
            if M.isRearThreePointHitchJoint(joint) and (joint.ads_holdDriftForced or joint.moveDown or not joint.isMoving) then
                local state = M.getHitchHoldDriftState(vehicle, entry.jointDescIndex, hitchStrength)
                if state ~= nil then
                    state.sampleAlpha = joint.moveAlpha or 0
                    samples.hitches[entry.jointDescIndex] = state
                end
            end
        end
        M.markDirty(vehicle)
    end
    return loader
end
end

local function getWorkEquipmentDriftDirection(vehicle, tool, groundPoints)
    if localDirectionToWorld == nil or getWorldTranslation == nil or localToWorld == nil then
        return 0
    end
    local endpoint = nil
    for _, joint in ipairs(tool.attacherJoints or {}) do
        if joint.jointTransform ~= nil then endpoint = joint.jointTransform break end
    end
    local easy = vehicle.spec_cylindered.easyArmControl
    local harvester = vehicle.spec_woodHarvester
    endpoint = endpoint or (easy ~= nil and easy.targetRefNode)
        or (harvester ~= nil and harvester.cutNode)
    local x, _, z = getWorldTranslation(tool.node)
    local endX, endZ
    if endpoint ~= nil then
        endX, _, endZ = getWorldTranslation(endpoint)
    else
        -- Without an authored end point, the arm's local forward direction is
        -- a conservative orientation fallback. Geometry chooses the sign and
        -- safe ground step; it does not change the weight/speed formula.
        endX, _, endZ = localToWorld(tool.node, 0, 0, 1)
    end
    local axis = tool.rotationAxis or 1
    local axisX, _, axisZ = localDirectionToWorld(tool.node,
        axis == 1 and 1 or 0, axis == 2 and 1 or 0, axis == 3 and 1 or 0)
    local heightDerivative = axisZ * (endX - x) - axisX * (endZ - z)
    if math.abs(heightDerivative) < 0.000001 then return 0 end
    local direction = heightDerivative < 0 and 1 or -1
    local heightPerRadian = math.abs(heightDerivative)
    for _, point in ipairs(groundPoints or {}) do
        local descent = (axisX * (point.z - z) - axisZ * (point.x - x)) * direction
        heightPerRadian = math.max(heightPerRadian, descent)
    end
    return direction, heightPerRadian
end

local function canWorkEquipmentDrift(vehicle, tool)
    if tool.curTargetPosition ~= nil or (tonumber(tool.lastRotSpeed) or 0) ~= 0 then
        return false
    end
    if vehicle.getIsMovingToolActive ~= nil and not vehicle:getIsMovingToolActive(tool) then
        return false
    end
    local fold = vehicle.spec_foldable
    if fold ~= nil then
        if (tonumber(fold.foldMoveDirection) or 0) ~= 0 then return false end
        if vehicle.getFoldAnimTime ~= nil then
            local time = vehicle:getFoldAnimTime()
            local minimum = tool.foldMinLimit or 0
            local maximum = tool.foldMaxLimit or 1
            if time < minimum or time > maximum then return false end
        end
    end
    return true
end

local function markWorkEquipmentDriftToolDirty(vehicle, tool)
    for _, dependent in pairs(tool.dependentMovingTools or {}) do
        Cylindered.updateRotationBasedLimits(vehicle, tool, dependent)
        vehicle:updateDependentToolLimits(tool, dependent)
    end
    Cylindered.setDirty(vehicle, tool)
    tool.networkPositionIsDirty = true
    tool.networkDirtyNextFrame = true
    vehicle:raiseDirtyFlags(tool.dirtyFlag)
    vehicle:raiseDirtyFlags(vehicle.spec_cylindered.cylinderedDirtyFlag)
    if vehicle.raiseActive ~= nil then vehicle:raiseActive() end
end

local function applyWorkEquipmentHoldDrift(vehicle, dt, strength, hasCommand)
    local cylindered = vehicle.spec_cylindered
    local ads = getTargetAdsSpec(vehicle)
    local samples = ads ~= nil and ads.hydraulicHoldDriftCache or nil
    if hasCommand then
        if samples ~= nil then samples.workEquipment = nil end
        cylindered.adsHoldDriftRemainders = nil
        cylindered.adsHoldDriftPreviousRotations = nil
        return
    end
    if dt <= 0 then return end
    local state = samples ~= nil and samples.workEquipment or nil
    if state ~= nil and state.strength ~= strength then state = nil end
    local wheelSupportLost = hasHydraulicWheelSupportLost(vehicle, state)
    if state == nil or state.speedRatio <= 0 or wheelSupportLost then
        -- Physics can report wheel unloading one frame after contact. Undo
        -- only our last passive step; never undo a player's control movement.
        if wheelSupportLost and cylindered.adsHoldDriftPreviousRotations ~= nil then
            local scopes = ADS_VehicleProfile.getHydraulicToolScopes(vehicle)
            for tool, previous in pairs(cylindered.adsHoldDriftPreviousRotations) do
                if scopes[tool] == "workEquipment" then
                    local lastSpeed = tool.lastRotSpeed
                    local changed = Cylindered.setToolRotation(vehicle, tool, nil, 0,
                        previous - tool.curRot[tool.rotationAxis or 1])
                    tool.lastRotSpeed = lastSpeed
                    if changed then markWorkEquipmentDriftToolDirty(vehicle, tool) end
                end
            end
        end
        if wheelSupportLost and state ~= nil then state.speedRatio = 0 end
        cylindered.adsHoldDriftRemainders = nil
        cylindered.adsHoldDriftPreviousRotations = nil
        return
    end
    -- Transient integration residue only: native poses remain the saved and
    -- replicated state. Discard residue on commands, held loads or effect removal.
    local remainders = cylindered.adsHoldDriftRemainders or {}
    cylindered.adsHoldDriftRemainders = remainders
    local previousRotations = {}
    cylindered.adsHoldDriftPreviousRotations = previousRotations
    local clearance = state.groundClearance
    local stopClearance = math.max(tonumber(ADS_Config.HYDRAULICS.WORK_EQUIPMENT_HOLD_DRIFT.GROUND_STOP_CLEARANCE) or 0.02, 0)
    for _, tool in ipairs(ADS_VehicleProfile.getWorkEquipmentLiftTools(vehicle)) do
        if canWorkEquipmentDrift(vehicle, tool) then
            local direction, heightPerRadian = getWorkEquipmentDriftDirection(vehicle, tool, state.groundPoints)
            local speed = math.abs(tool.rotSpeed or 0) * state.speedRatio * direction
            local delta = remainders[tool] or 0
            if delta * speed < 0 then delta = 0 end
            delta = direction ~= 0 and (delta + speed * dt) or 0
            -- Spend the remaining clearance across all lifting joints in this
            -- frame. Otherwise two individually safe steps can cross the floor.
            if clearance ~= nil and heightPerRadian ~= nil and heightPerRadian > 0 then
                local allowed = math.max(clearance - stopClearance, 0) / heightPerRadian
                delta = math.clamp(delta, -allowed, allowed)
            end
            local lastSpeed = tool.lastRotSpeed
            local previousPosition = tool.curRot[tool.rotationAxis or 1]
            -- Native setters discard steps below 0.0001 radians. Integrate the
            -- unapplied fraction, otherwise weak faults stop working at high FPS.
            local changed = Cylindered.setToolRotation(vehicle, tool, delta / dt, dt)
            -- Leakage is passive motion, not control-axis momentum. Feeding its
            -- speed back into vanilla deceleration would add a second creep.
            tool.lastRotSpeed = lastSpeed
            if changed and clearance ~= nil and heightPerRadian ~= nil then
                clearance = clearance - math.abs(tool.curRot[tool.rotationAxis or 1] - previousPosition) * heightPerRadian
            end
            local position = tool.curRot[tool.rotationAxis or 1]
            local atLimit = (delta > 0 and tool.rotMax ~= nil and position >= tool.rotMax)
                or (delta < 0 and tool.rotMin ~= nil and position <= tool.rotMin)
            remainders[tool] = not changed and not atLimit and delta or nil
            if changed then
                previousRotations[tool] = previousPosition
                markWorkEquipmentDriftToolDirty(vehicle, tool)
            end
        else
            remainders[tool] = nil
        end
    end
    -- Spend cached clearance across frames until the next 100 ms sample.
    state.groundClearance = clearance
end

-- ----------------------------------------------------------
--            WORK_EQUIPMENT INPUT INTERRUPTIONS
-- ----------------------------------------------------------

function M.updateWorkEquipmentStickingStates(vehicle)
    if vehicle.isServer == false or vehicle.spec_cylindered == nil then return end
    local runtime = vehicle.spec_cylindered.adsWorkEquipmentInput
    if runtime == nil or runtime.stickingTools == nil then return end
    local strength = getHydraulicEffectValue(vehicle, "WORK_EQUIPMENT_STICKING_EFFECT")
    if strength <= 0 then
        runtime.stickingTools = nil
        return
    end
    local config = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_STICKING
    local now = math.max(runtime.clock, tonumber(g_time) or 0)
    for tool, state in pairs(runtime.stickingTools) do
        local activeMs = state.activeMs
        state.activeMs = 0
        if activeMs > 0 and now >= (state.recoveryUntil or 0)
            and tool.curTargetPosition == nil then
            -- Use accumulated effective input time, including mouse impulses;
            -- sampling raw input at this 100 ms tick would miss short commands.
            local chance = 1 - math.exp(-activeMs * strength / config.MEAN_INTERVAL_MS)
            if math.random() < chance then
                local duration = config.MIN_DURATION_MS
                    + math.random() * (config.MAX_DURATION_MS - config.MIN_DURATION_MS)
                state.blockedUntil = now + duration
                state.recoveryUntil = state.blockedUntil + config.RECOVERY_MS
                -- Transient audio uses the existing event, not saved state;
                -- the sample randomizes its tone and level on each playback.
                playBreakdownSound(vehicle, "vehicle.boomPivot")
            end
        end
    end
end

local function stopWorkEquipmentInputMomentum(vehicle, tool)
    for _, channel in ipairs(HYDRAULIC_SPEED_CHANNELS) do
        local key = "last" .. string.upper(string.sub(channel, 1, 1)) .. string.sub(channel, 2) .. "Speed"
        if tool[key] ~= nil then tool[key] = 0 end
    end
    local easy = vehicle.spec_cylindered.easyArmControl
    if easy ~= nil then
        if easy.targetNodeY == tool.node then easy.lastSpeedY = 0 end
        if easy.targetNodeZ == tool.node then easy.lastSpeedZ = 0 end
    end
end

-- Keep the existing public hook name; both interruptions share one effective
-- input and one restoration path for native coupled tools and easy arm control.
function M.filterWorkEquipmentBacklashInput(self, superFunc, tool)
    local runtime = self.spec_cylindered.adsWorkEquipmentInput
    local frame = runtime ~= nil and runtime.frame or nil
    if frame ~= nil and frame.originalMoves[tool] ~= nil then tool.move = frame.originalMoves[tool] end
    local move = superFunc(self, tool)
    if frame == nil or frame.scopes[tool] ~= "workEquipment" then return move end
    if runtime.dependentInputs[tool] and tool.move == 0 then
        -- Coupled telescope stages already receive the filtered parent input.
        -- Applying another reversal delay here would stagger the same actuator.
        runtime.tools[tool] = nil
        if runtime.stickingTools ~= nil then runtime.stickingTools[tool] = nil end
        return move
    end
    if tool.curTargetPosition ~= nil then
        -- Folding/configuration and other absolute positioning scripts own their
        -- targets. Discard lever history instead of delaying their positioning.
        runtime.tools[tool] = nil
        if runtime.stickingTools ~= nil then runtime.stickingTools[tool] = nil end
        return move
    end
    local state = runtime.tools[tool]
    if state == nil then
        state = {engagedDirection = 0}
        runtime.tools[tool] = state
    end
    local direction = move > 0 and 1 or (move < 0 and -1 or 0)
    local scale
    if state.frameSerial == runtime.serial and state.frameDirection == direction then
        -- Easy arm control and the individual tool loop can read this input in
        -- the same frame. Both must consume exactly the same time slice.
        scale = state.frameScale
    else
        scale = 1
        local commandTime = direction == 0 and frame.endTime or frame.startTime
        if state.lastCommandTime ~= nil and commandTime - state.lastCommandTime >= frame.idleResetMs then
            state.engagedDirection = 0
            state.pendingDirection, state.pendingSince = nil, nil
            state.lastCommandTime = nil
        end
        if direction ~= 0 then state.lastCommandTime = frame.endTime end
        if frame.delayMs <= 0 then
            state.engagedDirection = 0
            state.pendingDirection, state.pendingSince = nil, nil
        elseif direction == 0 then
            -- Mouse deltas can be separated by neutral frames. Keep the same
            -- deadline across short gaps, but never move without a command.
        elseif direction == state.engagedDirection then
            state.pendingDirection, state.pendingSince = nil, nil
        elseif state.engagedDirection == 0 then
            state.engagedDirection = direction
        else
            if state.pendingDirection ~= direction then
                state.pendingDirection, state.pendingSince = direction, frame.startTime
            end
            local releaseTime = state.pendingSince + frame.delayMs
            local activeTime = math.max(frame.endTime - math.max(frame.startTime, releaseTime), 0)
            scale = frame.dt > 0 and math.clamp(activeTime / frame.dt, 0, 1) or 0
            if scale > 0 then
                state.engagedDirection = direction
                state.pendingDirection, state.pendingSince = nil, nil
            end
        end
        state.frameSerial, state.frameDirection, state.frameScale = runtime.serial, direction, scale
    end
    if frame.stickingStrength > 0 then
        local sticking = runtime.stickingTools[tool]
        if sticking == nil then
            sticking = {activeMs = 0}
            runtime.stickingTools[tool] = sticking
        end
        local blockedUntil = sticking.blockedUntil or 0
        if blockedUntil > frame.startTime then
            local activeTime = math.max(frame.endTime - blockedUntil, 0)
            local stickingScale = frame.dt > 0 and math.clamp(activeTime / frame.dt, 0, 1) or 0
            -- Both pauses occupy the start of this frame. Their durations
            -- overlap; multiplying their scales would slow the release twice.
            scale = math.min(scale, stickingScale)
        end
        if direction ~= 0 and sticking.frameSerial ~= runtime.serial then
            sticking.activeMs = sticking.activeMs + frame.dt * scale
            sticking.frameSerial = runtime.serial
        end
    end
    if scale < 1 then
        stopWorkEquipmentInputMomentum(self, tool)
        -- Native dependent tools consume tool.move too. Propagate only the
        -- effective command, then restore the player's request after the tick.
        if frame.originalMoves[tool] == nil then frame.originalMoves[tool] = tool.move end
        tool.move = tool.move * scale
    end
    return move * scale
end

local function beginWorkEquipmentInputFrame(vehicle, dt, delayMs, stickingStrength, scopes)
    local spec = vehicle.spec_cylindered
    if delayMs <= 0 and stickingStrength <= 0 then
        spec.adsWorkEquipmentInput = nil
        return nil
    end
    local runtime = spec.adsWorkEquipmentInput
    if runtime == nil then
        runtime = {clock = 0, serial = 0, tools = {}}
        spec.adsWorkEquipmentInput = runtime
    end
    if runtime.scopes ~= scopes then
        runtime.tools, runtime.scopes, runtime.dependentInputs = {}, scopes, {}
        runtime.stickingTools = nil
        for _, tool in ipairs(spec.movingTools or {}) do
            for _, dependent in pairs(tool.dependentMovingTools or {}) do
                if dependent.speedScale ~= nil and dependent.movingTool ~= nil then
                    runtime.dependentInputs[dependent.movingTool] = true
                end
            end
        end
    end
    if stickingStrength > 0 then
        runtime.stickingTools = runtime.stickingTools or {}
    else
        runtime.stickingTools = nil
    end
    dt = math.max(tonumber(dt) or 0, 0)
    -- Vehicles can stop receiving native updates while idle. Use mission time
    -- as well so their first command after resting still expires the history.
    local endTime = math.max(runtime.clock + dt, tonumber(g_time) or 0)
    runtime.serial = runtime.serial + 1
    runtime.frame = {startTime = endTime - dt, endTime = endTime,
        dt = dt, delayMs = delayMs,
        stickingStrength = stickingStrength,
        idleResetMs = ADS_Config.HYDRAULICS.WORK_EQUIPMENT_BACKLASH.IDLE_RESET_MS,
        scopes = scopes, originalMoves = {}}
    runtime.clock = endTime
    return runtime
end

function ADS_VehiclePerformance.applyHydraulicDamageToCylindered(self, superFunc, dt, ...)
    local spec = self.spec_cylindered
    if spec == nil or self.isServer == false then
        return superFunc(self, dt, ...)
    end
    local rootVehicle = self:getRootVehicle()
    local implement = self.spec_AdvancedDamageSystemImplement
    local caps = implement ~= nil and implement.implementCapabilities or nil
    local isLoader = caps ~= nil and caps.isTractorFrontLoader == true
    local mountedLoader = isLoader and self ~= rootVehicle and ADS_ImplementState ~= nil
        and ADS_ImplementState.getAttachedFrontLoader ~= nil and ADS_ImplementState.getAttachedFrontLoader(rootVehicle) == self
    local workEquipment = mountedLoader or (self == rootVehicle and not isLoader)
    -- Only reuse a neutral result for this root and simulation mode. Flow
    -- can change between frames without an effect revision (shared pump).
    local simulation = ADS_Config.HYDRAULICS.SIMULATION
    local simulated = simulation ~= nil and simulation.ENABLED == true
    local autonomous = caps ~= nil and caps.header ~= nil and caps.header.hydraulicCylindersUseOwnCircuit
    local flowRatio = autonomous and 1 or getFlowRatio(rootVehicle, "cylinders")
    local ads = self.spec_AdvancedDamageSystem
    local cacheable = self == rootVehicle and ads ~= nil and implement == nil
    local cleanup = spec.adsWorkEquipmentInput ~= nil or spec.adsHoldDriftRemainders ~= nil
        or spec.adsHoldDriftPreviousRotations ~= nil
    if cacheable and not cleanup and flowRatio >= 1 and ads.neutralCylinderRevision ~= nil
        and ads.neutralCylinderRevision == ads.effectRevision and ads.neutralCylinderSimulated == simulated then
        return superFunc(self, dt, ...)
    end
    local hydraulicModifier = autonomous and 0 or M.getHydraulicSpeedModifier(rootVehicle)
    local workModifier = workEquipment and getHydraulicEffectValue(self, "WORK_EQUIPMENT_SPEED_MODIFIER") or 0
    -- Leaking boom cylinders act through the simulation; without it they slow
    -- the boom here (a failed cylinder stops it).
    if workEquipment and (simulation == nil or simulation.ENABLED ~= true) then
        local leakage = getHydraulicEffectValue(self, "WORK_EQUIPMENT_CYLINDER_LEAKAGE_EFFECT")
        local loss = leakage >= 1 and 1 or leakage * ADS_Config.HYDRAULICS.PUMP.LEGACY_SPEED_SCALE
        workModifier = math.max(workModifier - loss, -1)
    end
    local driftStrength = workEquipment and getHydraulicEffectValue(self, "WORK_EQUIPMENT_HOLD_DRIFT_EFFECT") or 0
    local backlashDelayMs = workEquipment and getHydraulicEffectValue(self, "WORK_EQUIPMENT_BACKLASH_EFFECT") or 0
    local stickingStrength = workEquipment and getHydraulicEffectValue(self, "WORK_EQUIPMENT_STICKING_EFFECT") or 0
    if backlashDelayMs <= 0 and stickingStrength <= 0 then spec.adsWorkEquipmentInput = nil end
    if driftStrength <= 0 then
        spec.adsHoldDriftRemainders = nil
        spec.adsHoldDriftPreviousRotations = nil
    end
    local implementModifier = M.getImplementHydraulicSpeedModifier(self)
    local boomFlowRatio = mountedLoader and getFlowRatio(rootVehicle, "cylinders", self) or flowRatio
    if hydraulicModifier == 0 and workModifier == 0 and driftStrength == 0
        and backlashDelayMs == 0 and stickingStrength == 0 and flowRatio >= 1 and boomFlowRatio >= 1 and implementModifier == 0 then
        M.combineImplementHydraulicPerformance(self, 1, 0, "cylindered")
        if cacheable and (self.getIsADSExcluded == nil or not self:getIsADSExcluded()) then
            ads.neutralCylinderRevision, ads.neutralCylinderSimulated = ads.effectRevision, simulated
        end
        return superFunc(self, dt, ...)
    end

    local globalPerformance = M.combineImplementHydraulicPerformance(
        self,
        getHydraulicPerformance(hydraulicModifier, flowRatio),
        implementModifier,
        "cylindered"
    )
    local boomPerformance = mountedLoader and getHydraulicPerformance(hydraulicModifier, boomFlowRatio) or globalPerformance
    local workPerformance = boomPerformance * math.clamp(1 + workModifier, 0, 1)
    local scopes = (workModifier ~= 0 or driftStrength > 0 or backlashDelayMs > 0 or stickingStrength > 0 or boomFlowRatio ~= flowRatio)
        and ADS_VehicleProfile.getHydraulicToolScopes(self) or {}
    local hasCommand = driftStrength > 0 and hasWorkEquipmentCommand(self, scopes)
    local originals = {}
    for _, tool in ipairs(spec.movingTools or {}) do
        local isLocal = scopes[tool] == "workEquipment"
        local performance = isLocal and workPerformance or globalPerformance
        if performance ~= 1 then
            local original = {}
            originals[tool] = original
            for _, channel in ipairs(HYDRAULIC_SPEED_CHANNELS) do
                local speedKey, accelerationKey = channel .. "Speed", channel .. "Acceleration"
                local lastSpeedKey = "last" .. string.upper(string.sub(channel, 1, 1))
                    .. string.sub(channel, 2) .. "Speed"
                if tool[speedKey] ~= nil then
                    original[speedKey] = tool[speedKey]
                    tool[speedKey] = tool[speedKey] * performance
                    if isLocal or performance <= 0 then
                        if tool[accelerationKey] ~= nil then
                            original[accelerationKey] = tool[accelerationKey]
                            tool[accelerationKey] = tool[accelerationKey] * performance
                        end
                        -- Clamp actual velocity as well: setting the requested speed
                        -- to zero alone leaves an accelerating actuator moving.
                        if tool[lastSpeedKey] ~= nil then
                            local limit = math.abs(tool[speedKey])
                            tool[lastSpeedKey] = math.clamp(tool[lastSpeedKey], -limit, limit)
                        end
                    end
                end
            end
        end
    end

    -- Easy arm control moves the end point with its own speed and then sets
    -- absolute joint positions, bypassing the individual tools' speed fields.
    local easy = spec.easyArmControl
    local easyOriginal = nil
    if easy ~= nil then
        local nodes = spec.nodesToMovingTools or {}
        local isLocal = scopes[nodes[easy.targetNodeY]] == "workEquipment"
            or scopes[nodes[easy.targetNodeZ]] == "workEquipment"
        local performance = isLocal and workPerformance or globalPerformance
        if performance ~= 1 then
            easyOriginal = { moveSpeed = easy.moveSpeed, moveAcceleration = easy.moveAcceleration, state = easy.state }
            easy.moveSpeed = easy.moveSpeed * performance
            if easy.moveAcceleration ~= nil then
                easy.moveAcceleration = easy.moveAcceleration * performance
            end
            for _, field in ipairs({ "lastSpeedY", "lastSpeedZ" }) do
                if easy[field] ~= nil then
                    local limit = math.abs(easy.moveSpeed)
                    easy[field] = math.clamp(easy[field], -limit, limit)
                end
            end
            if performance == 0 then
                easy.state = false
            end
        end
    end

    -- Short pauses need native frame timing and partial release frames. Random
    -- jams are sampled only by ADS's 100 ms cycle; this hook consumes deadlines
    -- and accumulates effective input time without load/geometry scans.
    local input = beginWorkEquipmentInputFrame(self, dt, backlashDelayMs, stickingStrength, scopes)
    local results = packHydraulicResults(pcall(superFunc, self, dt, ...))
    if input ~= nil then
        for tool, move in pairs(input.frame.originalMoves) do tool.move = move end
        input.frame = nil
    end
    -- Restore the current values, rather than a lifetime cache, so configuration
    -- changes and other mods retain ownership of the normal speed parameters.
    for tool, original in pairs(originals) do
        for field, value in pairs(original) do
            tool[field] = value
        end
    end
    if easyOriginal ~= nil then
        easy.moveSpeed = easyOriginal.moveSpeed
        easy.moveAcceleration = easyOriginal.moveAcceleration
        easy.state = easyOriginal.state
    end
    if not results[1] then
        log_dbg("ERROR in original Cylindered.onUpdate: " .. tostring(results[2]))
        return nil
    end
    if driftStrength > 0 then
        -- Native setters emit actuator events, but leakage and its corrective
        -- steps are passive. Restore the marker even if a geometry hook fails.
        local previousPassiveMotion = spec.adsPassiveToolMotion
        spec.adsPassiveToolMotion = true
        local ok, err = pcall(applyWorkEquipmentHoldDrift, self, dt, driftStrength, hasCommand)
        spec.adsPassiveToolMotion = previousPassiveMotion
        if not ok then error(err) end
    end
    return unpack(results, 2, results.n)
end


do
local function getFoldHydraulicPerformance(self)
    local rootVehicle = self:getRootVehicle()
    local header = ADS_Headers ~= nil and ADS_Headers.getProfile(self) or nil
    local autonomous = header ~= nil and header.hydraulicCylindersUseOwnCircuit
    local hydraulicModifier = autonomous and 0 or M.getHydraulicSpeedModifier(rootVehicle)
    local implementModifier = M.getImplementHydraulicSpeedModifier(self)
    local flowRatio = autonomous and 1 or getFlowRatio(rootVehicle, "fold")
    if hydraulicModifier == 0 and flowRatio >= 1 and implementModifier == 0 then
        return M.combineImplementHydraulicPerformance(self, 1, 0, "foldable")
    end
    return M.combineImplementHydraulicPerformance(
        self,
        getHydraulicPerformance(hydraulicModifier, flowRatio),
        implementModifier,
        "foldable"
    )
end

-- AnimatedVehicle folding parts scale live per frame inside updateAnimationCurrentTime.
-- Only skeletal i3d animation tracks (animCharSet ~= 0) still use speedScale here.
function ADS_VehiclePerformance.applyHydraulicDamageToFoldable(self, superFunc, direction, moveToMiddle, noEventSend)
    local spec = self.spec_foldable
    local charSetParts = {}
    for _, foldingPart in ipairs(spec ~= nil and spec.foldingParts or {}) do
        if (foldingPart.animCharSet or 0) ~= 0 then
            charSetParts[#charSetParts + 1] = foldingPart
        end
    end
    if #charSetParts == 0 then
        return superFunc(self, direction, moveToMiddle, noEventSend)
    end

    local performance = getFoldHydraulicPerformance(self)
    for _, foldingPart in ipairs(charSetParts) do
        if foldingPart.ads_originalSpeedScale == nil then
            foldingPart.ads_originalSpeedScale = foldingPart.speedScale
        end
        foldingPart.speedScale = foldingPart.ads_originalSpeedScale * performance
    end

    local success, result = pcall(superFunc, self, direction, moveToMiddle, noEventSend)

    for _, foldingPart in ipairs(charSetParts) do
        if foldingPart.ads_originalSpeedScale ~= nil then
            foldingPart.speedScale = foldingPart.ads_originalSpeedScale
        end
    end

    if not success then
        log_dbg("ERROR in original Foldable.setFoldState: " .. tostring(result))
    end

    return result
end

-- Live per-frame speed tracking for skeletal i3d folding tracks (animCharSet ~= 0).
function ADS_VehiclePerformance.applyHydraulicDamageToFoldableUpdate(self, superFunc, dt, ...)
    local spec = self.spec_foldable
    if spec == nil or math.abs(spec.foldMoveDirection or 0) <= 0.1 or setAnimTrackSpeedScale == nil then
        return superFunc(self, dt, ...)
    end
    local hasCharSet = false
    for _, foldingPart in ipairs(spec.foldingParts or {}) do
        if (foldingPart.animCharSet or 0) ~= 0 then
            hasCharSet = true
            break
        end
    end
    if hasCharSet then
        local performance = getFoldHydraulicPerformance(self)
        local direction = spec.foldMoveDirection
        for _, foldingPart in ipairs(spec.foldingParts) do
            local charSet = foldingPart.animCharSet or 0
            if charSet ~= 0 then
                local speedScale = nil
                if direction > 0.1 then
                    if not spec.moveToMiddle or spec.foldAnimTime < spec.foldMiddleAnimTime then
                        speedScale = foldingPart.speedScale
                    end
                elseif direction < -0.1 then
                    if not spec.moveToMiddle or spec.foldAnimTime > spec.foldMiddleAnimTime then
                        speedScale = -foldingPart.speedScale
                    end
                end
                if speedScale ~= nil then
                    setAnimTrackSpeedScale(charSet, 0, speedScale * performance)
                end
            end
        end
    end
    return superFunc(self, dt, ...)
end
end

function ADS_VehiclePerformance.attachImplementFromInfoOverwrite(self, superFunc, info, ...)
    if info ~= nil and info.attachable ~= nil
        and M.hasImplementDismantledAttachBlock ~= nil
        and M.hasImplementDismantledAttachBlock(info.attachable) then
        return false
    end
    if superFunc ~= nil then
        return superFunc(self, info, ...)
    end
    return false
end

function ADS_VehiclePerformance.plowActionEventTurnOverwrite(self, superFunc, actionName, inputValue, callbackState, isAnalog)
    if M.getImplementDismantledHydraulicWarning ~= nil then
        local warning = M.getImplementDismantledHydraulicWarning(self)
        if warning ~= nil then
            if (AdvancedDamageSystem == nil or AdvancedDamageSystem.getWarningMessagesEnabled == nil
                    or AdvancedDamageSystem.getWarningMessagesEnabled("restriction"))
                and g_currentMission ~= nil then
                ADS_Utils.showWarning(warning, 2000)
            end
            return
        end
    end
    if superFunc ~= nil then
        return superFunc(self, actionName, inputValue, callbackState, isAnalog)
    end
end

do
    if not ADS_VehiclePerformance._hydraulicSpeedHooksInstalled then
        local hydraulicSpeedHookDefs = {
            { objectName = "AttacherJoints", field = "onUpdateTick", wrapperName = "applyHydraulicDamageToAttacher" },
            { objectName = "AttacherJoints", field = "setJointMoveDown", wrapperName = "setHydraulicHitchMoveDown" },
            { objectName = "Cylindered", field = "onUpdate", wrapperName = "applyHydraulicDamageToCylindered" },
            { objectName = "Cylindered", field = "getMovingToolMoveValue", wrapperName = "filterWorkEquipmentBacklashInput" },
            { objectName = "Foldable", field = "setFoldState", wrapperName = "applyHydraulicDamageToFoldable" },
            { objectName = "Foldable", field = "onUpdate", wrapperName = "applyHydraulicDamageToFoldableUpdate" }
        }

        for _, def in ipairs(hydraulicSpeedHookDefs) do
            local targetObject = _G[def.objectName]
            local wrapperFunc = ADS_VehiclePerformance[def.wrapperName]
            if targetObject ~= nil and targetObject[def.field] ~= nil and wrapperFunc ~= nil then
                targetObject[def.field] = Utils.overwrittenFunction(targetObject[def.field], wrapperFunc)
                log_dbg("HYDRAULIC hook installed:", string.format("%s.%s", def.objectName, def.field))
            else
                log_dbg("HYDRAULIC hook skipped:", string.format("%s.%s", def.objectName, def.field))
            end
        end

        ADS_VehiclePerformance._hydraulicSpeedHooksInstalled = true
    end

    if not ADS_VehiclePerformance._implementDismantleHooksInstalled then
        local dismantleHookDefs = {
            { objectName = "AttacherJoints", field = "attachImplementFromInfo", wrapperName = "attachImplementFromInfoOverwrite" },
            { objectName = "Plow", field = "actionEventTurn", wrapperName = "plowActionEventTurnOverwrite" }
        }

        for _, def in ipairs(dismantleHookDefs) do
            local targetObject = _G[def.objectName]
            local wrapperFunc = ADS_VehiclePerformance[def.wrapperName]
            if targetObject ~= nil and targetObject[def.field] ~= nil and wrapperFunc ~= nil then
                targetObject[def.field] = Utils.overwrittenFunction(targetObject[def.field], wrapperFunc)
            end
        end

        ADS_VehiclePerformance._implementDismantleHooksInstalled = true
    end
end

-- ==========================================================
--               VEHICLE AND WORK PERFORMANCE
-- ==========================================================

-- ----------------------------------------------------------
--                PAINT_WEAR_RATE_MODIFIER
-- ----------------------------------------------------------

-- Vanilla keeps paint wear in Wearable:updateWearAmount, which is called
-- directly through the wearable node's stored updateFunc (not through the
-- vehicle method table), so the whole class function must be wrapped.
function ADS_VehiclePerformance.updateWearAmountOverwrite(vehicle, superFunc, nodeData, dt)
    local wearAmount = superFunc(vehicle, nodeData, dt)
    local effect = M.resolveEffect(vehicle, "PAINT_WEAR_RATE_MODIFIER")
    if effect == nil or effect.value == nil or effect.value <= 0.0 then
        return wearAmount
    end

    local configuration = ADS_Config.VEHICLE_PERFORMANCE or {}
    local reduction = math.clamp(
        tonumber(configuration.PAINT_WEAR_REDUCTION) or 0.0,
        0.0,
        1.0
    )
    local wearScale = math.clamp(
        1.0 - (tonumber(effect.value) or 0.0) * reduction,
        0.0,
        1.0
    )
    return wearAmount * wearScale
end

if Wearable ~= nil and Wearable.updateWearAmount ~= nil then
    Wearable.updateWearAmount = Utils.overwrittenFunction(
        Wearable.updateWearAmount,
        ADS_VehiclePerformance.updateWearAmountOverwrite
    )
end

-- ----------------------------------------------------------
--                   MAX_SPEED_MODIFIER
-- ----------------------------------------------------------

-- The modifier cuts the electronic maximum speed (forward and reverse) from
-- the saved factory values. It never touches Vehicle:getSpeedLimit(), so
-- working-tool, cruise-control and AI limits are not reduced by a failure.
M.EffectRegistry.MAX_SPEED_MODIFIER.handler = {
    getEffectName = function()
        return "MAX_SPEED_MODIFIER"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying MAX_SPEED_MODIFIER effect")
        M.applyElectronicMaxSpeedLimit(vehicle)
        addFuncToActive(vehicle, handler.getEffectName(), function(v)
            M.applyElectronicMaxSpeedLimit(v)
        end)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing MAX_SPEED_MODIFIER effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
        -- The lifecycle recomputes the combined limit once the removal has
        -- settled, so remaining sources (for example the transport tuning)
        -- are preserved.
        M.applyElectronicMaxSpeedLimit(vehicle)
    end
}

-- ----------------------------------------------------------
--                YIELD_REDUCTION_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.YIELD_REDUCTION_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying YIELD_REDUCTION_MODIFIER effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing YIELD_REDUCTION_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.addCutterAreaOverwrite(vehicle, superFunc, area, liters, ...)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local workprocessDbg = spec_ads ~= nil and spec_ads.debugData ~= nil and spec_ads.debugData.workprocess or nil
    if workprocessDbg ~= nil then
        workprocessDbg.currentHarvestRatio = 1.0
        workprocessDbg.currentHarvestPercent = 100.0
    end

    local spec_combine = vehicle.spec_combine
    local originalScale, currentHarvestRatio = nil, 1
    if spec_ads ~= nil then
        local effect = M.resolveEffect(vehicle, "YIELD_REDUCTION_MODIFIER")
        local header = ADS_Headers ~= nil and ADS_Headers.getAttachedHeader(vehicle) or nil
        local loss = header ~= nil and M.resolveEffect(header, "HEADER_YIELD_LOSS") or nil
        if spec_combine ~= nil and (effect ~= nil or loss ~= nil) then
            originalScale = spec_combine.threshingScale
            local totalLoss = (loss and loss.value or 0) - (effect and effect.value or 0)
            currentHarvestRatio = 1 - math.clamp(totalLoss, 0, M.getHarvestYieldLossLimit(vehicle))
            if workprocessDbg ~= nil then
                workprocessDbg.currentHarvestRatio = currentHarvestRatio
                workprocessDbg.currentHarvestPercent = currentHarvestRatio * 100
            end
            spec_combine.threshingScale = math.max(originalScale * currentHarvestRatio, 0)
        end
    end

    local capabilities = spec_ads ~= nil and spec_ads.adsVehicleCapabilities or nil
    local profile = capabilities ~= nil and capabilities.harvestProfile or nil
    local inputFruitType, outputFillType = ...
    local observeArea = vehicle.isServer and spec_combine ~= nil and profile ~= nil
        and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] ~= nil and spec_ads.harvestState ~= nil
        and not capabilities.isADSExcluded and outputFillType ~= nil
    local sample = observeArea and type(liters) == "number" and liters > 0
    local workedBefore = observeArea and spec_combine.workedHectars or nil
    if not observeArea and originalScale == nil then return superFunc(vehicle, area, liters, ...) end

    local delayed = sample and spec_combine.loadingDelay ~= nil and spec_combine.loadingDelay > 0
    local previousQueueToggle = delayed and spec_combine.loadingDelaySlotsDelayedInsert
    -- Delayed machines also skip the queue toggle when their buffer is closed.
    -- Only immediate delivery needs a separate timeout check.
    local bufferClosed = sample and not delayed and spec_combine.isBufferCombine
        and spec_combine.lastDischargeTime ~= nil and spec_combine.fillLevelBufferTime ~= nil
        and g_currentMission.time > spec_combine.lastDischargeTime + spec_combine.fillLevelBufferTime
        and not vehicle:getIsAIActive() and vehicle:getFillUnitFillLevel(spec_combine.fillUnitIndex) > 0.001

    local result = superFunc(vehicle, area, liters, ...)
    if originalScale ~= nil then spec_combine.threshingScale = originalScale end

    if observeArea then
        -- Native worked hectares account for map pixel density and ignore swaths.
        local workedAfter = spec_combine.workedHectars
        local hectares = type(workedBefore) == "number" and type(workedAfter) == "number" and workedAfter - workedBefore or nil
        if (hectares ~= nil and hectares > 0) or (type(result) == "number" and result > 0) then
            ADS_VehicleState.recordHarvestArea(spec_ads.harvestState, hectares)
        end
    end

    if sample then
        local accepted = result
        -- Native delayed loading reports the requested volume even with a full slot queue.
        -- A successful queue insertion flips its alternating timing selector.
        if delayed and previousQueueToggle == spec_combine.loadingDelaySlotsDelayedInsert then
            accepted = 0
        elseif bufferClosed then
            -- A direct-transfer combine can return a computed yield while its buffer is disabled.
            accepted = 0
        end
        ADS_VehicleState.recordHarvestThroughput(spec_ads.harvestState, inputFruitType, outputFillType,
            accepted, currentHarvestRatio)
    end
    return result
end

-- ----------------------------------------------------------
--                UNLOADING_SPEED_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.UNLOADING_SPEED_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying UNLOADING_SPEED_MODIFIER effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing UNLOADING_SPEED_MODIFIER effect.")
    end
}

function ADS_VehiclePerformance.getDischargeNodeEmptyFactorOverwrite(vehicle, superFunc, dischargeNode, ...)
    local originalFactor = superFunc(vehicle, dischargeNode, ...)
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    local workprocessDbg = spec_ads ~= nil and spec_ads.debugData ~= nil and spec_ads.debugData.workprocess or nil
    local currentFactor = originalFactor

    if spec_ads ~= nil then
        local effect = M.resolveEffect(vehicle, "UNLOADING_SPEED_MODIFIER")
        if effect ~= nil and effect.value ~= nil then
            currentFactor = originalFactor * (1 + effect.value)
        end
    end

    if workprocessDbg ~= nil then
        workprocessDbg.lastUnloadOriginalFactor = originalFactor
        workprocessDbg.lastUnloadFactor = currentFactor
        workprocessDbg.lastUnloadPercent = originalFactor > 0 and (currentFactor / originalFactor) * 100 or 100
    end

    return currentFactor
end

-- ==========================================================
--                  SYSTEM HEALTH MODIFIERS
-- ==========================================================

-- ----------------------------------------------------------
--            BREAKDOWN_PROBABILITIES_MODIFIER
-- ----------------------------------------------------------

M.EffectRegistry.BREAKDOWN_PROBABILITIES_MODIFIER.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying BREAKDOWN_PROBABILITIES_MODIFIER:", effectData.value)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing BREAKDOWN_PROBABILITIES_MODIFIER effect.")
    end
}

-- ==========================================================
--              STATEFUL VISUAL AND AUDIO EFFECTS
-- ==========================================================

-- ----------------------------------------------------------
--         THERMOSTAT_INTERMITTENT_STICK_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.THERMOSTAT_INTERMITTENT_STICK_EFFECT.handler = {
    getEffectName = function()
        return "THERMOSTAT_INTERMITTENT_STICK_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying THERMOSTAT_INTERMITTENT_STICK_EFFECT")
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
            if not v.isServer then
                return
            end

            local effect = getEffectState(v, effectName)
            local spec = v.spec_AdvancedDamageSystem
            if effect == nil or spec == nil then
                return
            end

            local runtime = effect.extraData
            local currentPosition = math.clamp(tonumber(spec.thermostatState) or 0.0, 0.0, 1.0)
            runtime.status = tostring(runtime.status or "IDLE")
            runtime.timer = math.max(tonumber(runtime.timer) or 0.0, 0.0)

            -- A stopped engine releases a transient bind. A terminal failure is
            -- handled independently and always takes priority in the thermal model.
            if not v:getIsMotorStarted() or spec.thermostatStuckedPosition ~= nil then
                runtime.status = "IDLE"
                runtime.timer = 0.0
                runtime.stuckPosition = nil
                runtime.lastPosition = currentPosition
                return
            end

            if runtime.status == "STUCK" then
                runtime.timer = math.max(runtime.timer - math.max(tonumber(dt) or 0.0, 0.0), 0.0)
                if runtime.timer <= 0.0 then
                    runtime.status = "IDLE"
                    runtime.stuckPosition = nil
                    runtime.lastPosition = currentPosition
                end
                return
            end

            local previousPosition = tonumber(runtime.lastPosition)
            runtime.lastPosition = currentPosition
            local isRegulating = previousPosition ~= nil
                and math.abs(currentPosition - previousPosition) > 0.001
            local meanTimeMinutes = math.max(tonumber(effect.value) or 0.0, 0.0)
            local elapsedMs = math.max(tonumber(dt) or 0.0, 0.0)
            local incidentChance = meanTimeMinutes > 0.0
                and (1.0 - math.exp(-elapsedMs / (meanTimeMinutes * 60 * 1000)))
                or 0.0

            if isRegulating and math.random() < incidentChance then
                runtime.status = "STUCK"
                runtime.timer = math.max(tonumber(effect.metadata.duration) or 0.0, 0.0)
                runtime.stuckPosition = currentPosition
            end
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing THERMOSTAT_INTERMITTENT_STICK_EFFECT")
        local runtime = M.getEffectRuntime(vehicle, handler.getEffectName())
        if runtime ~= nil then
            runtime.status = "IDLE"
            runtime.timer = 0.0
            runtime.stuckPosition = nil
            runtime.lastPosition = nil
        end
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                THERMOSTAT_STUCK_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.THERMOSTAT_STUCK_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying THERMOSTAT_STUCK_EFFECT")
        -- The effect sign selects a binary failure direction: closed for negative, open for positive.
        local stuckPosition = (tonumber(effectData.value) or 0) > 0 and 1.0 or 0.0
        ADS_Thermal.setThermostatStuckPosition(vehicle, stuckPosition)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing THERMOSTAT_STUCK_EFFECT")
        ADS_Thermal.setThermostatStuckPosition(vehicle, nil)
    end
}

-- ----------------------------------------------------------
--                  IDLE_HUNTING_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.IDLE_HUNTING_EFFECT.handler = {
    getEffectName = function()
        return "IDLE_HUNTING_EFFECT"
    end,

    restore = function(vehicle, runtime)
        if not runtime or not runtime.appliedRpm then return end
        local motor = vehicle:getMotor()
        -- A gearbox or another mod may already have changed the limit.
        if motor and motor.minRpm == runtime.appliedRpm then motor.minRpm = runtime.rpmBackup end
        runtime.appliedRpm, runtime.rpmBackup, runtime.timer = nil, 0, 0
    end,

    apply = function(vehicle, effectData, handler)
        local effectName = handler.getEffectName()
        local function activeFunc(v, dt)
            local spec = v.spec_AdvancedDamageSystem
            local runtime = spec.effectRuntime[effectName]
            if not runtime then return end
            -- The native idle floor feeds the physical solver. Only start
            -- the wave after the last stroke, even if its sound is fading.
            local pulse = spec.dieselMiss
            if spec.dieselAfterStart or spec.remoteDieselStart or (pulse and not pulse.handoffMs)
                or not v:getIsMotorStarted() then
                handler.restore(v, runtime)
                return
            end
            local elapsed = spec.dieselIdleBlendMs
            local weight = 1
            if elapsed then
                weight = ADS_DieselStart.idleWeight(elapsed + dt)
                spec.dieselIdleBlendMs = weight < 1 and elapsed + dt or nil
            end
            if v:getLastSpeed() >= 0.01 then
                handler.restore(v, runtime)
                return
            end
            local effect = M.resolveEffect(v, effectName)
            if not effect then
                handler.restore(v, runtime)
                return
            end
            local motor = v:getMotor()
            if runtime.appliedRpm ~= motor.minRpm then runtime.rpmBackup = motor.minRpm end
            runtime.timer = (elapsed or runtime.timer) + dt
            local phase = 2 * math.pi * runtime.timer / (effect.metadata.period or 1)
            runtime.appliedRpm = runtime.rpmBackup * (1 + weight * effect.value * math.sin(phase))
            motor.minRpm = runtime.appliedRpm
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        local id = handler.getEffectName()
        vehicle.spec_AdvancedDamageSystem.dieselIdleBlendMs = nil
        handler.restore(vehicle, M.getEffectRuntime(vehicle, id))
        removeFuncFromActive(vehicle, id)
    end
}

-- ----------------------------------------------------------
--                 STARTER AND EXHAUST MOTOR STATE HOOK
-- ----------------------------------------------------------

function M.getMotorRpmWithMiss(vehicle, superFunc, ...)
    local rpm = superFunc(vehicle, ...)
    local spec = vehicle.spec_AdvancedDamageSystem
    local pulse = spec and spec.dieselMiss
    if pulse and rpm then return rpm * (1 - pulse.offset) end
    return rpm
end

local function setMotorStateWithExhaust(vehicle, superFunc, ...)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local capabilities = spec and spec.adsVehicleCapabilities
    if capabilities and capabilities.isElectricVehicle then return superFunc(vehicle, ...) end
    local motorState, noEventSend = ...
    local previousState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or nil

    if spec ~= nil and vehicle.isClient == true and spec.ignitionLockStartHeld == true
        and (MotorState == nil or motorState ~= MotorState.STARTING)
        and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncIgnitionLockInput ~= nil then
        ADS_VehiclePerformance.syncIgnitionLockInput(vehicle)
    end

    local directStarting = spec ~= nil and MotorState ~= nil and motorState == MotorState.STARTING
        and (previousState == MotorState.OFF or previousState == MotorState.IGNITION)
        and (tonumber(spec.allowNativeMotorStartingDepth) or 0) <= 0
    if directStarting
        and not (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() == true)
        and vehicle.isClient == true and noEventSend ~= true and ADS_Utils.isLocalVehicleDriver(vehicle)
        and g_ignitionLockManager ~= nil and g_ignitionLockManager.getIsAvailable ~= nil
        and g_ignitionLockManager:getIsAvailable() == true
        and IgnitionLockState ~= nil and IgnitionLockState.START ~= nil
        and g_ignitionLockManager.getState ~= nil
        and g_ignitionLockManager:getState() == IgnitionLockState.START
        and not (vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true) then
        local isActiveForInput = false
        if vehicle.getIsActiveForInput ~= nil then
            isActiveForInput = vehicle:getIsActiveForInput(true) == true
        elseif g_currentMission ~= nil then
            isActiveForInput = g_currentMission.controlledVehicle == vehicle
        end

        if isActiveForInput then
            if not spec.ignitionLockStartHeld
                and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncIgnitionLockInput ~= nil then
                ADS_VehiclePerformance.syncIgnitionLockInput(vehicle, true)
            end
            if not spec.ignitionLockStartTriggered then
                spec.ignitionLockStartTriggered = true
                if vehicle.startMotor ~= nil then
                    vehicle:startMotor(false)
                end
            end
            return
        end
    end

    -- Native confirmations and initial streams set noEventSend. A direct
    -- integration request must not predict STARTING on the sender.
    if directStarting and not vehicle.isServer and not noEventSend
        and ADS_VehiclePerformance.requestDirectMotorStart(vehicle, spec) then
        return
    end

    if AdvancedDamageSystem.flushInactiveSimulation ~= nil
        and (motorState == nil or vehicle.getMotorState == nil or previousState ~= motorState) then
        AdvancedDamageSystem.flushInactiveSimulation(vehicle)
    end
    -- An incoming MotorStateEvent is applied silently on the server. It
    -- still needs admission. The native startMotor handoff is depth-guarded.
    if directStarting and vehicle.isServer and ADS_VehiclePerformance.requestDirectMotorStart(vehicle, spec) then
        return
    end
    if directStarting and ADS_VehiclePerformance.isCrankPowerBlocked(vehicle, true) then
        return
    end
    if spec and spec.dieselMiss and motorState ~= MotorState.ON then ADS_DieselStart.clearMiss(vehicle) end
    if spec and spec.dieselRunSound and MotorState and motorState == MotorState.STARTING
        and previousState ~= motorState then
        ADS_Audio.beginDieselHandoff(vehicle)
    elseif spec and spec.dieselRunSound and spec.dieselRunSound.native and MotorState
        and (motorState == MotorState.OFF or motorState == MotorState.IGNITION) then
        -- A running engine owns its shutdown. During STARTING let the
        -- game accept the transition first, then check for a missing tail.
        if previousState ~= MotorState.STARTING or spec.dieselRunSound.road then
            ADS_Audio.stopDieselRunSound(vehicle)
        end
    end
    local result = superFunc(vehicle, ...)
    if spec ~= nil and spec.signalLightsOff and motorState ~= previousState then
        ADS_Electrical.setDaytimeLights(vehicle, false)
    end
    local traceStarter = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.traceStarter or nil
    local currentState = vehicle.getMotorState ~= nil and vehicle:getMotorState() or motorState
    if spec and spec.dieselRunSound and spec.dieselRunSound.native and MotorState
        and currentState ~= MotorState.STARTING and currentState ~= MotorState.ON then
        local interrupted = previousState == MotorState.STARTING
            and (currentState == MotorState.OFF or currentState == MotorState.IGNITION)
        ADS_Audio.stopDieselRunSound(vehicle, interrupted)
    end
    if spec and MotorState and previousState ~= currentState then
        if spec.dieselStandby and (currentState == MotorState.STARTING or currentState == MotorState.ON) then
            -- A fully assisted or otherwise native start bypassed the crank.
            ADS_Audio.discardDieselStandby(vehicle)
        elseif (previousState == MotorState.STARTING or previousState == MotorState.ON)
            and (currentState == MotorState.OFF or currentState == MotorState.IGNITION)
            and ADS_VehiclePerformance.primeStarterAudio then
            ADS_VehiclePerformance.primeStarterAudio(vehicle)
        end
        if previousState == MotorState.ON and spec.effectRuntime and spec.effectRuntime.IDLE_HUNTING_EFFECT then
            M.EffectRegistry.IDLE_HUNTING_EFFECT.handler.restore(vehicle, spec.effectRuntime.IDLE_HUNTING_EFFECT)
        end
        if currentState ~= MotorState.ON and currentState ~= MotorState.STARTING then
            spec.remoteDieselStart, spec.dieselIdleBlendMs = nil, nil
        end
        if vehicle.isServer and (previousState == MotorState.STARTING or previousState == MotorState.ON)
            and (currentState == MotorState.OFF or currentState == MotorState.IGNITION)
            and (spec.dieselAfterStart or spec.dieselRunningHeat) then
            ADS_DieselStart.rememberStopHeat(spec)
        end
        -- Capture the last injection before releasing the transient solver.
        if vehicle.isServer and previousState == MotorState.ON and not spec.starterTest
            and (spec.dieselAfterStart or spec.vehicleProfile) then
            ADS_DieselFuel.onStopped(vehicle)
        end
        if vehicle.isServer and spec.dieselAfterStart then
            if currentState == MotorState.ON then
                -- The first effects tick may include part of STARTING.
                spec.dieselAfterStart.onAt = g_currentMission.time
            else
                spec.dieselAfterStart = nil
            end
        end
        if currentState == MotorState.STARTING then
            spec.starterEngagedMs, spec.starterReleaseMs = ADS_VehiclePerformance.getStarterLoadWindow(vehicle)
        elseif currentState == MotorState.ON or previousState == MotorState.STARTING or not spec.physicalStarterReleased then
            spec.starterEngagedMs, spec.starterReleaseMs, spec.physicalStarterReleased = nil, nil, nil
        end
    end
    if spec and vehicle.isServer and MotorState ~= nil and currentState == MotorState.ON then
        spec.coldCrankProgress = nil
        spec.crankSmokeProgress = nil
        if spec.starterTest then spec.starterTest.crankSmokeProgress = nil end
    end
    if spec and MotorState ~= nil and previousState == MotorState.ON and currentState ~= previousState then
        if ADS_Consumables ~= nil and ADS_Consumables.resetEngineOilPressure ~= nil then
            ADS_Consumables.resetEngineOilPressure(spec)
        else
            spec.engineOilPressureBar, spec.engineOilPressureFactor = 0, 0
            spec.engineOilPressureSampled = false
            spec.engineOilPressureRatio, spec.engineOilPressureStartMs = nil, nil
        end
        if vehicle.isServer then
            -- A stopped vehicle may sleep before the next runtime-state pass.
            local exposure = spec.operationWarnings and spec.operationWarnings.lowEngineOilPressure
            if exposure then exposure.active, exposure.wasCritical, exposure.recovery = false, false, 0 end
            if spec.activeBreakdowns ~= nil and spec.activeBreakdowns.LOW_ENGINE_OIL_PRESSURE ~= nil then
                M.removeBreakdown(vehicle, "LOW_ENGINE_OIL_PRESSURE")
            end
        end
    end
    if spec and vehicle.isServer and previousState ~= currentState and ADS_Thermal and ADS_Thermal.resetParkedClock
        and not vehicle:getIsADSExcluded() then
        ADS_Thermal.resetParkedClock(vehicle)
    end
    if spec ~= nil and vehicle.isServer and spec.glowPlugCycle ~= nil and previousState ~= currentState then
        ADS_GlowPlugs.onMotorStateChanged(vehicle, previousState, currentState)
    end
    if traceStarter ~= nil and vehicle.getMotorState ~= nil and previousState ~= currentState then
        traceStarter(vehicle, currentState == MotorState.OFF,
            "motor state %s -> %s", tostring(previousState), tostring(currentState))
    end
    local crankMs = spec and spec.pendingCrankMs
    -- Preheat or residual heat can remove the delay entirely. That start
    -- has no PASSED packet, so publish the remainder only on actual engagement.
    if spec and vehicle.isServer and spec.crankSmokeProgress and not spec.starterTest and not crankMs
        and MotorState and currentState == MotorState.STARTING and previousState ~= currentState
        and previousState ~= nil and previousState ~= MotorState.ON then
        crankMs = math.floor(ADS_VehiclePerformance.getRetainedCrankMs(spec.crankSmokeProgress, 0) + 0.5)
        if crankMs > 0 and g_server ~= nil then
            ADS_EffectSyncEvent.send(vehicle, "STARTER_SOOT", "", 0, crankMs)
        end
    end
    if ADS_ExhaustPuffs ~= nil then
        ADS_ExhaustPuffs.onMotorStateChanged(vehicle, previousState, currentState, crankMs)
    end
    if spec and spec.pendingCrankMs and MotorState and previousState ~= currentState
        and (currentState == MotorState.STARTING or currentState == MotorState.ON or currentState == MotorState.OFF) then
        spec.pendingCrankMs = nil
    end
    return result
end

-- ----------------------------------------------------------
--          ELECTRICAL_CONTACT_RESISTANCE_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.ELECTRICAL_CONTACT_RESISTANCE_EFFECT.handler = {
    getEffectName = function()
        return "ELECTRICAL_CONTACT_RESISTANCE_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ELECTRICAL_CONTACT_RESISTANCE_EFFECT effect")

        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
                local effect = getEffectState(v, "ELECTRICAL_CONTACT_RESISTANCE_EFFECT")
                if v.isServer and v:getIsMotorStarted() then
                    if effect and effect.value > 0 then
                        if effect.extraData.status == "IDLE" then
                            local chance = ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value)
                            if math.random() < chance then
                                effect.extraData.status = "SHORTC"
                                effect.extraData.timer = 1000
                                ADS_Electrical.setExtraCurrentPeak(v, 1000)
                            end
                        elseif effect.extraData.status == "SHORTC" then
                            effect.extraData.timer = math.max(effect.extraData.timer - dt, 0)
                            if effect.extraData.timer <= 0 then
                                effect.extraData.status = "IDLE"
                                effect.extraData.timer = 0
                                ADS_Electrical.setExtraCurrentPeak(v, 0)
                            end
                        end
                    end
                else
                    ADS_Electrical.setExtraCurrentPeak(v, 0)
                end
            end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ELECTRICAL_CONTACT_RESISTANCE_EFFECT effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--              ALTERNATOR_CHARGE_DROPOUT_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.ALTERNATOR_CHARGE_DROPOUT_EFFECT.handler = {
    getEffectName = function()
        return "ALTERNATOR_CHARGE_DROPOUT_EFFECT"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ALTERNATOR_CHARGE_DROPOUT_EFFECT")

        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            if not v.isServer then
                return
            end

            local runtime = M.getEffectRuntime(v, effectName)
            if runtime == nil then
                return
            end

            runtime.status = tostring(runtime.status or "IDLE")
            runtime.timer = math.max(tonumber(runtime.timer) or 0, 0)

            -- The fault is a transient charging interruption, not a latched
            -- alternator state. Stopping the engine always clears it.
            if not v:getIsMotorStarted() then
                runtime.status = "IDLE"
                runtime.timer = 0
                return
            end

            local effect = getEffectState(v, effectName)
            if effect == nil then
                runtime.status = "IDLE"
                runtime.timer = 0
                return
            end

            if runtime.status == "DROPOUT" then
                runtime.timer = math.max(runtime.timer - math.max(tonumber(dt) or 0, 0), 0)
                if runtime.timer <= 0 then
                    runtime.status = "IDLE"
                    runtime.timer = 0
                end
                return
            end

            local meanIntervalMinutes = math.max(tonumber(effect.value) or 0, 0)
            local elapsedMs = math.max(tonumber(dt) or 0, 0)
            local dropoutChance = meanIntervalMinutes > 0
                and (1 - math.exp(-elapsedMs / (meanIntervalMinutes * 60 * 1000)))
                or 0

            if math.random() < dropoutChance then
                runtime.status = "DROPOUT"
                runtime.timer = math.max(tonumber(effect.metadata.duration) or 0, 0)
            end
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing ALTERNATOR_CHARGE_DROPOUT_EFFECT")
        local runtime = M.getEffectRuntime(vehicle, handler.getEffectName())
        if runtime ~= nil then
            runtime.status = "IDLE"
            runtime.timer = 0
        end
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                     SOUND EFFECTS
-- ----------------------------------------------------------

local function adsStopAndResetNoiseSample(vehicle, sampleName)
    if ADS_Audio ~= nil and vehicle ~= nil and sampleName ~= nil then
        ADS_Audio.resetLoop(vehicle, "vehicle." .. sampleName)
    end
end

local function adsUpdateNoiseGate(spec, effectName, targetGate, dt)
    spec.__adsNoiseGates = spec.__adsNoiseGates or {}
    local previousGate = math.clamp(tonumber(spec.__adsNoiseGates[effectName]) or 0, 0, 1)
    local attackMs = 220
    local releaseMs = 520
    local responseMs = targetGate > previousGate and attackMs or releaseMs
    local alpha = math.min((tonumber(dt) or 0) / math.max(responseMs, 1), 1)
    local gate = previousGate + (targetGate - previousGate) * alpha
    gate = math.clamp(gate, 0, 1)
    spec.__adsNoiseGates[effectName] = gate
    return gate
end

local function createEngineNoiseEffectApplicator(effectName, sampleName, gateMode)
    return {
        getEffectName = function()
            return effectName
        end,

        apply = function(vehicle, effectData, handler)
            log_dbg(string.format("Applying %s effect", effectName))
            local activeFunc = function(v, dt)
                local spec_ads = v.spec_AdvancedDamageSystem
                if spec_ads == nil or spec_ads.samples == nil then return end
                local motor = v:getMotor()
                if motor == nil then return end

                local sample = spec_ads.samples[sampleName]
                if sample == nil then return end

                local currentEffect = M.resolveEffect(v, effectName)
                local baseVolumeScale = math.clamp(tonumber(currentEffect and currentEffect.value) or tonumber(effectData.value) or 1, 0, 2)

                if not v:getIsMotorStarted() then
                    adsStopAndResetNoiseSample(v, sampleName)
                    if spec_ads.__adsNoiseGates ~= nil then
                        spec_ads.__adsNoiseGates[effectName] = nil
                    end
                    return
                end

                local minRpm = tonumber(motor.minRpm) or 800
                local maxRpm = math.max(tonumber(motor.maxRpm) or (minRpm + 1), minRpm + 1)
                local lastRpm = (motor.getLastModulatedMotorRpm ~= nil and tonumber(motor:getLastModulatedMotorRpm())) or tonumber(motor.lastMotorRpm) or minRpm
                local rpmN = math.clamp((lastRpm - minRpm) / (maxRpm - minRpm), 0, 1)
                local loadN = math.clamp(tonumber(v:getMotorLoadPercentage()) or 0, 0, 1)
                local accelN = math.clamp(math.abs(tonumber(motor.lastAcceleratorPedal) or 0), 0, 1)
                local hotN = math.clamp(((tonumber(spec_ads.engineTemperature) or 0) - 70) / 40, 0, 1)
                local speedMps = tonumber(v:getLastSpeed()) or 0

                local dynamicIntensity =
                    (0.30 + 0.70 * rpmN)
                    * (0.65 + 0.35 * loadN)
                    * (0.70 + 0.30 * hotN)
                dynamicIntensity = math.clamp(dynamicIntensity, 0, 1.6)

                local gate = 1
                if gateMode == "accel" then
                    local accelThreshold = 0.02
                    local targetGate = math.clamp((accelN - accelThreshold) / (1 - accelThreshold), 0, 1)
                    gate = adsUpdateNoiseGate(spec_ads, effectName, targetGate, dt)
                    baseVolumeScale = baseVolumeScale * gate
                elseif gateMode == "speed" then
                    local speedThresholdMps = 0.20
                    local fullSpeedMps = 2.00
                    local targetGate = math.clamp((speedMps - speedThresholdMps) / (fullSpeedMps - speedThresholdMps), 0, 1)
                    gate = adsUpdateNoiseGate(spec_ads, effectName, targetGate, dt)
                    baseVolumeScale = baseVolumeScale * gate
                end

                if baseVolumeScale <= 0.02 then
                    if (gateMode == "accel" or gateMode == "speed") and gate > 0.001 then
                        baseVolumeScale = 0.02
                    else
                        adsStopAndResetNoiseSample(v, sampleName)
                        if spec_ads.__adsNoiseGates ~= nil then
                            spec_ads.__adsNoiseGates[effectName] = nil
                        end
                        return
                    end
                end

                local pitchOffset
                if sampleName == "turboWhistle" then
                    local accelThreshold = 0.02
                    local accelGate = math.clamp((accelN - accelThreshold) / (1 - accelThreshold), 0, 1)
                    pitchOffset = (0.20 * accelGate + 0.16 * (rpmN ^ 1.20) * accelGate + 0.03 * loadN * accelGate) * gate
                elseif sampleName == "fanNoice" then
                    pitchOffset = 0
                elseif sampleName == "wheelHubBearingNoise" then
                    local speedN = math.clamp(speedMps / 15.0, 0, 1)
                    pitchOffset = (0.12 * (speedN ^ 1.10) + 0.03 * loadN * speedN) * gate
                elseif sampleName == "wheelSeizureGrind" then
                    local speedN = math.clamp(speedMps / 12.0, 0, 1)
                    pitchOffset = (0.06 * (speedN ^ 1.05) + 0.05 * loadN * speedN) * gate
                elseif sampleName == "gearWhine" or sampleName == "finalDriveWhine" then
                    -- getLastSpeed() is km/h: gear-mesh frequency rises with road speed.
                    local speedN = math.clamp(speedMps / 35.0, 0, 1)
                    local span = sampleName == "gearWhine" and 0.60 or 0.40
                    pitchOffset = (span * speedN + 0.04 * loadN * speedN) * gate
                elseif sampleName == "vibrationNoice" then
                    local speedN = math.clamp(speedMps / 15.0, 0, 1)
                    pitchOffset = (0.08 * (speedN ^ 1.05) + 0.02 * loadN * speedN) * gate
                else
                    pitchOffset = 0.24 * (rpmN ^ 1.35) + 0.04 * dynamicIntensity * rpmN
                end
                if ADS_Audio ~= nil then
                    ADS_Audio.updateLoop(v, "vehicle." .. sampleName, {
                        active = true,
                        volumeScale = baseVolumeScale * (sampleName == "turboWhistle"
                            and ADS_Config.VEHICLE_PERFORMANCE.TURBO_WHISTLE_VOLUME_SCALE or 1),
                        loops = 0,
                        pitch = pitchOffset
                    })
                end
            end

            addFuncToActive(vehicle, effectName, activeFunc)
        end,

        remove = function(vehicle, handler)
            log_dbg(string.format("Removing %s effect", effectName))
            local spec_ads = vehicle.spec_AdvancedDamageSystem
            if spec_ads ~= nil and spec_ads.samples ~= nil then
                adsStopAndResetNoiseSample(vehicle, sampleName)
                if spec_ads.__adsNoiseGates ~= nil then
                    spec_ads.__adsNoiseGates[effectName] = nil
                end
            end
            removeFuncFromActive(vehicle, handler.getEffectName())
        end
    }
end

M.EffectRegistry.ENGINE_KNOCKING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("ENGINE_KNOCKING_NOISE_EFFECT", "engineKnocking", nil)
M.EffectRegistry.VALVE_TRAIN_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("VALVE_TRAIN_NOISE_EFFECT", "valveTrainNoise", nil)
M.EffectRegistry.FUEL_PUMP_TICKING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("FUEL_PUMP_TICKING_NOISE_EFFECT", "fuelPumpTicking", nil)
-- Shared belt-driven accessory bearing loop; the alternator uses its own XML entry
-- (higher pitch) so both can play at once without fighting over one sample.
M.EffectRegistry.COOLANT_PUMP_BEARING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("COOLANT_PUMP_BEARING_NOISE_EFFECT", "beltBearingNoise", nil)
M.EffectRegistry.ALTERNATOR_BEARING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("ALTERNATOR_BEARING_NOISE_EFFECT", "alternatorBearingNoise", nil)
-- Gear-mesh whine: one synthesized loop, two XML pitches (gearbox / final drive),
-- audible only while moving; pitch follows road speed, not engine rpm.
M.EffectRegistry.GEARBOX_WHINE_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("GEARBOX_WHINE_NOISE_EFFECT", "gearWhine", "speed")
M.EffectRegistry.FINAL_DRIVE_WHINE_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("FINAL_DRIVE_WHINE_NOISE_EFFECT", "finalDriveWhine", "speed")
M.EffectRegistry.TURBO_WHISTLE_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("TURBO_WHISTLE_NOISE_EFFECT", "turboWhistle", "accel")
M.EffectRegistry.FAN_CLUTCH_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("FAN_CLUTCH_NOISE_EFFECT", "fanNoice", nil)
M.EffectRegistry.VIBRATION_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("VIBRATION_NOISE_EFFECT", "vibrationNoice", "speed")
M.EffectRegistry.WHEEL_HUB_BEARING_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("WHEEL_HUB_BEARING_NOISE_EFFECT", "wheelHubBearingNoise", "speed")
M.EffectRegistry.WHEEL_SEIZURE_GRIND_NOISE_EFFECT.handler = createEngineNoiseEffectApplicator("WHEEL_SEIZURE_GRIND_NOISE_EFFECT", "wheelSeizureGrind", "speed")


-- ==========================================================
--                  INTERMITTENT FAILURES
-- ==========================================================

-- ----------------------------------------------------------
--                CVT_PRESSURE_DROP_CHANCE
-- ----------------------------------------------------------

local CVT_PRESSURE_DROP_HEAT = {
    -- A pressure-loss incident sheds energy in the variator, but it must not
    -- create a standing thermal penalty between incidents.
    MAX_EXTRA_HEAT = 0.12
}

function M.getCvtPressureDropHeat(vehicle, heatRange)
    local runtime = M.getEffectRuntime(vehicle, "CVT_PRESSURE_DROP_CHANCE")
    if runtime == nil or runtime.status ~= "PROGRESS" or (tonumber(runtime.timer) or 0) <= 0 then
        return 0
    end

    local effect = M.resolveEffect(vehicle, "CVT_PRESSURE_DROP_CHANCE")
    if effect == nil then
        return 0
    end
    local duration = math.max(tonumber(effect.metadata ~= nil and effect.metadata.duration) or 0, 1)
    local remainingFraction = math.clamp((tonumber(runtime.timer) or 0) / duration, 0, 1)
    return math.max(tonumber(heatRange) or 0, 0)
        * CVT_PRESSURE_DROP_HEAT.MAX_EXTRA_HEAT
        * math.clamp(tonumber(effect.severity) or 0, 0, 1)
        * (0.5 + 0.5 * remainingFraction)
end

M.EffectRegistry.CVT_PRESSURE_DROP_CHANCE.handler = {
    getEffectName = function()
        return "CVT_PRESSURE_DROP_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying CVT_PRESSURE_DROP_CHANCE:", effectData.value)
        local motor = vehicle:getMotor()
        if motor == nil then return end
        if motor.minForwardGearRatio == nil then return end
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)

            if v:getIsMotorStarted() and v:getLastSpeed() > 1 then
                local effect = getEffectState(v, "CVT_PRESSURE_DROP_CHANCE")
                if effect == nil then
                    return
                end
                effect.extraData.status = tostring(effect.extraData.status or "IDLE")
                effect.extraData.timer = tonumber(effect.extraData.timer) or 0
                local duration = tonumber(effect.metadata.duration) or 200

                if v.isServer and effect.extraData.status == 'IDLE' and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                    effect.extraData.status = 'DROP'
                    effect.extraData.timer = duration

                    ADS_EffectSyncEvent.send(v, handler.getEffectName(), "DROP", effect.extraData.timer, 0, 0)
                end
                if effect.extraData.status == 'DROP' and effect.extraData.timer > 0 then
                    effect.extraData.status = 'PROGRESS'
                end
                if effect.extraData.status == 'PROGRESS' then
                    effect.extraData.timer = effect.extraData.timer - dt
                end
                if effect.extraData.timer <= 0 then
                    effect.extraData.timer = 0
                    effect.extraData.status = 'IDLE'
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                  ENGINE_STALLS_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_STALLS_CHANCE.handler = {
    getEffectName = function() return "ENGINE_STALLS_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_STALLS_CHANCE effect.")
        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)

            if not v.isServer then return end

            if v:getIsMotorStarted() and not v:getIsAIActive() then
                local effect = M.resolveRunningChance(v, "ENGINE_STALLS_CHANCE")
                if effect and effect.value > 0 then
                    if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                        if v.stopMotor then
                            v:stopMotor()

                            ADS_EffectSyncEvent.send(v, "ENGINE_STALLS_CHANCE", "STALLED")

                            if v.isClient and not ADS_Utils.isHeadlessServer()
                                and AdvancedDamageSystem.getWarningMessagesEnabled("fault") and v:getIsActiveForInput(true) then
                                ADS_Utils.showWarningKey("ads_breakdowns_engine_stalled_message", 5000)
                            end
                        end
                    end
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_STALLS_CHANCE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end,
}

-- ----------------------------------------------------------
--                 ENGINE_SEIZURE_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.ENGINE_SEIZURE_CHANCE.handler = {
    getEffectName = function() return "ENGINE_SEIZURE_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_SEIZURE_CHANCE effect.")
        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            if not v.isServer then return end
            if not v:getIsMotorStarted() then return end
            if v:hasBreakdown("ENGINE_SEIZURE") then return end

            local effect = M.resolveEffect(v, "ENGINE_SEIZURE_CHANCE")
            if effect == nil or effect.value <= 0 then return end

            local chance = 1 - math.exp(-dt / (effect.value * 60000))
            if math.random() < chance then
                local cause = effect.contributions and effect.contributions[effect.winnerContributionIndex]
                v:addBreakdown("ENGINE_SEIZURE", {
                    breakdownProgress = 0.0,
                    operationWarning = cause and cause.source.breakdownId == "LOW_ENGINE_OIL_PRESSURE"
                        and "lowEngineOilPressure" or nil,
                    isVisible = true
                })
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_SEIZURE_CHANCE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end,
}

-- ----------------------------------------------------------
--               PTO_AUTO_DISENGAGE_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.PTO_AUTO_DISENGAGE_CHANCE.handler = {
    getEffectName = function() return "PTO_AUTO_DISENGAGE_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying PTO_AUTO_DISENGAGE_CHANCE effect.")
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)

            local effect = getEffectState(v, effectName)
            if effect == nil or (tonumber(effect.value) or 0) <= 0 then
                return
            end

            if effect.extraData.status == nil then
                effect.extraData.status = "IDLE"
            end

            if effect.extraData.status == "DISENGAGED" then
                if ADS_VehicleState.disengagePtoConsumers(v) then
                    if AdvancedDamageSystem.getWarningMessagesEnabled("fault") and v:getIsActiveForInput(true) then
                        ADS_Utils.showWarningKey("ads_breakdowns_pto_auto_disengage_message", 4000)
                    end
                end
                effect.extraData.status = "IDLE"
                return
            end

            if not v.isServer then
                return
            end

            if not ADS_VehicleState.getIsPtoActive(v) then
                return
            end

            if effect.extraData.status == "IDLE" and math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                effect.extraData.status = "DISENGAGED"
                ADS_EffectSyncEvent.send(v, effectName, "DISENGAGED", 0, 0, 0)
            end
        end

        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing PTO_AUTO_DISENGAGE_CHANCE effect.")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                    STARTER EFFECTS
-- ----------------------------------------------------------

-- ----------------------------------------------------------
--               ENGINE_HARD_START_MODIFIER
-- ----------------------------------------------------------

do
local function getStarterAttemptTimeMs()
    if g_currentMission ~= nil and tonumber(g_currentMission.time) ~= nil then
        return math.max(tonumber(g_currentMission.time) or 0, 0)
    end
    return math.max(tonumber(g_time) or 0, 0)
end

local function usesAuthoritativeCrankPower(vehicle, spec)
    return spec ~= nil and spec.batterySoc ~= nil
        and not (spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.isElectricVehicle)
        and not vehicle:getIsADSExcluded()
end

-- Automation can also take over during the first seconds of running.
function M.isAutomatedDriver(vehicle)
    local ad = vehicle.ad and vehicle.ad.stateModule
    return (vehicle.getIsAIActive and vehicle:getIsAIActive() == true)
        or (vehicle.getIsCpActive and vehicle:getIsCpActive() == true)
        or (ad and ad.isActive and ad:isActive() == true) or false
end

local cranking = {}

-- A colder diesel needs more compression heat. Read retained glow heat
-- without ending a heating cycle or consuming the next start attempt.
function cranking.requiredRpm(vehicle, spec)
    local cfg = ADS_Config.COMPONENTS.HARD_START
    local features = spec.vehicleProfile and spec.vehicleProfile.featureValues
    local fuel = features and features["engine.fuelType"] or ADS_VehicleProfile.getEngineFuelType(vehicle)
    if fuel ~= "diesel" then return cfg.MIN_CRANK_RPM end
    local deficit = M.getColdStartDeficit(vehicle)
    if deficit <= 0 then return cfg.DIESEL_MIN_CRANK_RPM end
    local span = ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C - cfg.DIESEL_FULL_EXTRA_C
    local assist = spec.glowPlugCycle and ADS_GlowPlugs.getStoredEfficiency(vehicle, deficit, true) or 0
    return cfg.DIESEL_MIN_CRANK_RPM + cfg.DIESEL_COLD_EXTRA_RPM * math.min(deficit / span, 1)
        * (1 - math.clamp(assist, 0, 1))
end

function M.isCrankPowerBlocked(vehicle, ignition)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isServer or not usesAuthoritativeCrankPower(vehicle, spec) then return false end
    return not ADS_Electrical.hasSufficientCrankPower(vehicle, ignition and cranking.requiredRpm(vehicle, spec) or nil)
end

-- The native duration includes acceleration to idle. The cold clip instead
-- has a known catch accent, timed from PASSED even on a headless server.
function M.getNativeCrankMs(duration)
    local cfg = ADS_Config.COMPONENTS.HARD_START
    return duration and math.min(duration * cfg.NATIVE_CRANK_SHARE, cfg.NATIVE_CRANK_MAX_MS)
        or cfg.NATIVE_CRANK_FALLBACK_MS
end

function M.getStarterLoadWindow(vehicle)
    local now = getStarterAttemptTimeMs()
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.physicalStarterReleased then return nil, spec.starterReleaseMs or now end
    local hard = M.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
    local duration = vehicle.spec_motorized and vehicle.spec_motorized.motorStartDuration
    if not vehicle.isServer then
        -- Remote charger displays can reuse the replicated catch cue.
        local smoke = vehicle.spec_AdvancedDamageSystem.exhaustSmoke
        local roll = smoke and smoke.coldCatch
        if roll then
            local cue = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.STARTUP_SOOT.CATCH_AT_MS
            return nil, now + (cue - roll.elapsedMs) / roll.speed
        end
    end
    -- A manual crank was already drawing power before native STARTING.
    -- Only a direct native start needs its first electrical interval clipped.
    if hard and hard.status == "PASSED" then
        return nil, hard.coldReleaseMs or now + M.getNativeCrankMs(duration)
    end
    return now, now + M.getNativeCrankMs(duration)
end

function cranking.voltagePitch(cfg, source, loaded)
    local restLoss = math.clamp((cfg.REST_FULL_V - source) / (cfg.REST_FULL_V - cfg.REST_WEAK_V), 0, 1)
    local loadLoss = math.clamp((cfg.LOADED_FULL_V - loaded) / (cfg.LOADED_FULL_V - cfg.LOADED_WEAK_V), 0, 1)
    return -cfg.MAX_DROP * math.max(restLoss * restLoss, loadLoss)
end

-- The displayed terminal voltage can still contain the previous crank's
-- drop. The electrical solve already supplies both values without that lag,
-- including a donor when connected. Never count the same deficit twice.
function M.getStarterPitchTarget(vehicle, crank)
    if not vehicle.isServer and crank and crank.starterPitch ~= nil then return crank.starterPitch end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.physicalStarterReleased then return 0 end
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND
    local source = (spec.starterTest and spec.starterTest.voltageV)
        or spec.crankSourceOcvV or spec.batteryOpenCircuitVoltageV or cfg.REST_FULL_V
    local starter = spec.electricalConsumers and spec.electricalConsumers.STARTER
    local loaded = starter and starter.isProspective and starter.voltageV or cfg.LOADED_FULL_V
    local drive = crank and crank.drive
    local pitch = cranking.voltagePitch(cfg, source, drive and drive.volts or loaded)
    if drive and drive.targetRpm then
        -- Preserve the recorded wind-up. Add only the mechanical loss that
        -- the existing battery pitch could not already convey.
        local loss = (ADS_Electrical.getCrankRpm(drive.volts) - drive.targetRpm)
            / ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
        pitch = math.max(-cfg.MAX_DROP, pitch - math.max(0, loss) * cfg.MAX_DROP)
    end
    return pitch
end

-- Announce the initial pitch on the transition itself. Corrections never
-- replay the intro, modify a countdown or carry individual firing accents.
function M.syncStarterPitch(vehicle, effectId, runtime, starting)
    if starting then
        runtime.mistCode = nil
        runtime.crankDurationMs, runtime.drive, runtime.shaftRpm = nil, nil, nil
        runtime.starterPitch = vehicle.isServer and M.getStarterPitchTarget(vehicle) or nil
        ADS_EffectSyncEvent.send(vehicle, effectId, "CRANKING", 0, 0, runtime.starterPitch or 0)
    elseif vehicle.isServer and g_server ~= nil then
        local pitch = M.getStarterPitchTarget(vehicle, runtime)
        local previous = runtime.starterPitch
        local drive = runtime.drive
        local rpm = drive and math.floor(drive.rpm + 0.5)
        -- Trigger corrections on mean starter acceleration and real combustion
        -- impulses. Still send the actual shaft speed on every such event.
        local trend = rpm
        if drive and not drive.runUp and drive.meanStarterRpm then
            trend = math.floor(drive.meanStarterRpm + drive.fireRpm + 0.5)
        end
        local sync = ADS_Config.COMPONENTS.HARD_START.DRIVE
        -- Send fuel cut and restoration immediately. Slower haze changes
        -- piggyback on RPM/pitch updates or wait for the next correction.
        local changed = drive and ((drive.pulses or 0) > 0 or drive.sentRunUp ~= drive.runUp
            or not drive.sentTrend or math.abs(drive.sentTrend - trend) >= sync.SYNC_RPM_STEP
            or (drive.sentMist ~= runtime.mistCode and (runtime.mistCode == 1 or drive.sentMist == 1
                or drive.elapsedMs - drive.sentAt >= sync.SYNC_INTERVAL_MS)))
        if not changed and previous == pitch then return end
        local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND
        if not changed and previous and pitch ~= 0 and pitch ~= -cfg.MAX_DROP
            and math.abs(pitch - previous) < cfg.PITCH_SYNC_STEP then return end
        runtime.starterPitch = pitch
        if drive then
            drive.sentTrend, drive.sentMist, drive.sentAt, drive.sentRunUp = trend, runtime.mistCode, drive.elapsedMs, drive.runUp
            if drive.runUp then rpm = -rpm end
        end
        local packet = (runtime.mistCode or 0) + 32 * (drive and drive.pulses or 0)
        ADS_EffectSyncEvent.send(vehicle, "STARTER_PITCH", effectId, rpm or 0, packet, pitch)
    end
end

-- Each listener advances the same small sequence without touching the
-- simulation RNG. Schedule against the full attempt, including retained heat.
function cranking.firingRandom(sound)
    sound.random = sound.random * 48271 % 2147483647
    return sound.random / 2147483647
end

-- Send each symptom once, in stable order even if the source table is
-- traversed differently. Wear and failure can describe the same component.
local faultProfiles = {
    highPressureFuelPump = "pump", injectorSet = "injector",
    engineControlUnit = "wiring", engineWiringHarness = "wiring",
    cylinderPistonCranktrain = "compression", cylinderHeadValveTrain = "compression"
}
cranking.profileOrder = {"air", "wiring", "injector", "compression", "pump"}

function cranking.needsWarmCrankTiming()
    local smoke = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
    return ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED or (smoke.ENABLED and smoke.WARM_CRANK.ENABLED)
end

-- Only mechanical accents remain on a physical crank. Actual fuel
-- delivery and shaft crossings already drive every firing and smoke pulse.
function cranking.getDriveProfile(spec, drive)
    if not ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED then return "" end
    local faults = spec.activeBreakdowns
    local starter = spec.components and spec.components.starterMotor
    local drag = (faults and faults.STARTER_MOTOR_FAILURE)
        or (starter and 1 - (starter.resource or 1) >= ADS_Config.COMPONENTS.STARTER_WEAR_HARD_START_PROGRESS)
    local uneven = drive.leak > ADS_Config.COMPONENTS.HARD_START.COMPRESSION.BASE_LEAK
    return (drag and "+drag" or "") .. (uneven and "+uneven" or "")
end

function cranking.getStarterProfile(contributions, cold, warmPreview)
    if not contributions then return "" end
    local audible = ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED
    if not audible and (cold or not cranking.needsWarmCrankTiming()) then return "" end
    if warmPreview then return "warm" end
    local symptoms = {}
    for _, part in ipairs(contributions) do
        if part.value > 0 then
            local cause = part.source.breakdownId
            local id = part.source.componentId or COMPONENT_FAILURE_IDS[cause]
            local profile = cause == "FUEL_LINE_AIR_LEAK" and "air"
                or (cause == "INSUFFICIENT_FUEL_SUPPLY" or cause == "FUEL_FILTER_CLOGGING") and "pump" or faultProfiles[id]
            if audible and id == "starterMotor" then symptoms.drag = true end
            if profile then symptoms[profile] = true end
        end
    end
    local profile = ""
    for _, name in ipairs(cranking.profileOrder) do
        if symptoms[name] then profile = profile == "" and name or profile .. "+" .. name end
    end
    return profile .. (symptoms.drag and "+drag" or "") .. (symptoms.compression and "+uneven" or "")
end

-- Count beats rather than frames. A missed injector repeats on the same
-- beat, air gives short irregular runs, control loss cuts the run cleanly.
function cranking.scheduleFaultFiring(sound, cfg)
    local faults, beat = sound.faults, cfg.BEAT_MS
    local at = sound.nextMs
    local left = sound.totalMs - at
    local progress = at / sound.totalMs
    sound.atMs = at
    sound.variant = sound.variant and 3 - sound.variant or (cranking.firingRandom(sound) < 0.5 and 1 or 2)
    sound.pitch = (2 * cranking.firingRandom(sound) - 1) * cfg.PITCH_VARIATION
    local gain = 0.48 + 0.42 * progress
    local gap = beat
    if faults.warm then
        gap = beat * math.ceil((1 - progress) * cfg.WARM_PREVIEW_GAP_BEATS)
    elseif faults.air or faults.wiring then
        if sound.burstLeft == 0 then
            sound.burstLeft = faults.air and (cranking.firingRandom(sound) < 0.5 and 3 or 2) or 4
        end
        sound.burstLeft = sound.burstLeft - 1
        if faults.wiring then gain = 0.87 end
        if sound.burstLeft == 0 then
            gap = faults.air and beat * (4 + 5 * cranking.firingRandom(sound)) or left
        end
        if faults.wiring and faults.air and sound.beat == 3 then
            gap = math.max(gap, left * cfg.MIX_WIRING_CUT_SHARE)
            sound.burstLeft = 0
        end
    elseif faults.injector then
        if sound.beat % 3 == 0 then gap = beat * 2 end
        if sound.beat % 3 == 2 then gain = gain * 0.66 end
        if progress < 0.42 then gap = beat * 4 end
    elseif faults.compression then
        gap = beat * (progress < 0.67 and 4 or 2)
        if not sound.mixed then gain = gain * 0.78 end
    end
    sound.strength = gain * (0.87 + 0.23 * cranking.firingRandom(sound))
    -- Leave a few connected strokes immediately before the normal catch.
    if left <= 3 * beat then gap = beat
    else gap = math.min(gap, left - 2.4 * beat) end
    sound.nextMs = at + math.max(0.8 * beat, gap)
end

function cranking.scheduleColdFiring(sound, cfg)
    local progress = sound.nextMs / sound.totalMs
    local remaining = sound.totalMs - sound.nextMs
    local final = remaining <= cfg.FINAL_MS and progress >= 0.55
    if sound.burstLeft == 0 then
        sound.variant = cranking.firingRandom(sound) < 0.5 and 1 or 2
        local roll = cranking.firingRandom(sound)
        if final then
            sound.burstLeft = roll < 0.45 and 3 or 2
        elseif progress >= cfg.FIRST_MAX_SHARE and roll < progress * progress then
            sound.burstLeft = progress > 0.65 and roll < 0.32 and 2 or 1
        end
    else
        -- Alternate handles inside a burst so the preceding tail can finish.
        sound.variant = 3 - sound.variant
        sound.burstLeft = sound.burstLeft - 1
    end
    sound.pitch = (2 * cranking.firingRandom(sound) - 1) * cfg.PITCH_VARIATION
    sound.strength = (0.50 + 0.50 * progress) * (0.82 + 0.32 * cranking.firingRandom(sound))
    local gap
    if final and remaining <= cfg.CATCH_RUN_MS then
        -- Leave roughly one stroke before the first hit in coldStartCatch.
        -- The preceding groups may pause, but this run is continuous.
        local spacing = cfg.BURST_SPACING_MS
        local lead = 0.7 * spacing
        local intervals = math.floor((remaining - lead) / spacing + 0.5)
        sound.burstLeft = 1
        gap = intervals > 0 and math.max(0.85 * spacing, (remaining - lead) / intervals) or remaining + spacing
    elseif sound.burstLeft > 0 then
        gap = cfg.BURST_SPACING_MS * (0.94 + 0.12 * cranking.firingRandom(sound))
    else
        gap = cfg.LATE_GAP_MS + (cfg.EARLY_GAP_MS - cfg.LATE_GAP_MS) * (1 - progress)^2
        gap = gap * (0.67 + 0.66 * cranking.firingRandom(sound)) * (final and 0.55 or 1)
        -- A long random pause must not swallow the end of a short start.
        gap = math.min(gap, math.max(2.2 * cfg.BURST_SPACING_MS, remaining * 0.46))
    end
    -- Keep the cold quiet phase and the confirmed final roll intact.
    local faults = sound.faults
    if faults and not final then
        if faults.air and sound.burstLeft == 0 then
            gap = math.min(gap * 1.65, remaining * 0.46)
        end
        if faults.wiring and progress > 0.55 and progress < 0.85 then
            gap = math.max(gap, remaining - math.max(cfg.FINAL_MS, sound.totalMs * 0.15))
        end
        if faults.injector and not sound.missInBurst and sound.burstLeft == 1 then
            gap = gap + cfg.BURST_SPACING_MS
        elseif not sound.mixed and faults.compression then
            sound.strength = sound.strength * 0.77
        end
    end
    sound.atMs = sound.nextMs
    sound.nextMs = sound.atMs + math.max(gap, 1)
end

-- Advance the underlying burst even on a missed beat. Do not draw any extra
-- random numbers here: adding an injector fault must not relocate air pockets.
-- Only accepted strokes reach the sound, pitch envelope and exhaust together.
function cranking.scheduleFiring(sound, cfg)
    local mix = ADS_Config.COMPONENTS.HARD_START.SOUND
    local protected = sound.warm and 3 * cfg.BEAT_MS or cfg.CATCH_RUN_MS
    repeat
        sound.beat = (sound.beat or 0) + 1
        if sound.warm then cranking.scheduleFaultFiring(sound, cfg)
        else cranking.scheduleColdFiring(sound, cfg) end
        if not sound.mixed then return end
    until not sound.missInBurst or sound.totalMs - sound.atMs <= protected
        or (sound.beat - 2) % math.max(2, mix.MIX_INJECTOR_PERIOD) ~= 0
    if sound.faults.compression then
        local phase = sound.atMs * math.pi / (2 * mix.BEAT_MS)
        sound.strength = sound.strength * (mix.MIX_COMPRESSION_GAIN + mix.MIX_COMPRESSION_VARIATION * math.cos(phase))
    end
end

-- Keep the existing timing packet and join snapshot for both presentations.
function cranking.needsColdCrankTiming(cfg)
    local smoke = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
    return cfg.ENABLED or (smoke.ENABLED and smoke.COLD_CRANK.ENABLED)
end

function M.receiveColdCrankSound(vehicle, remaining, seed, total, profile, warm)
    local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
    local starter = ADS_Config.COMPONENTS.HARD_START.SOUND
    local spec = vehicle.spec_AdvancedDamageSystem
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() or not spec or remaining <= 0 then return end
    local physical = total == 0
    if physical then
        spec.starterTail = nil
    elseif warm then
        if not cranking.needsWarmCrankTiming() or total < starter.MIN_PROFILE_MS then return end
    elseif not cranking.needsColdCrankTiming(cfg) or total < cfg.MIN_CRANK_MS then return end
    if spec.starterVoice and spec.starterVoice.seed == seed then return end
    local crank = spec.observedStarter
    if crank then
        if crank.id ~= "ENGINE_HARD_START_MODIFIER" then return end
    else
        crank = (spec.startButtonHeld or spec.physicalStarterReleased) and M.getEffectRuntime(vehicle, "ENGINE_HARD_START_MODIFIER")
        if not crank or crank.status ~= "CRANKING" then return end
    end

    profile = (warm or starter.ENABLED) and profile or ""
    local pitch = spec.starterVoice and spec.starterVoice.loadPitch or M.getStarterPitchTarget(vehicle, crank)
    local sound = {seed = seed, random = seed, totalMs = total, elapsedMs = total - remaining,
        basePitch = pitch + (spec.starterPitchOffset or 0), loadPitch = pitch, crank = crank,
        lift = 0, burstLeft = 0, warm = warm}
    -- The firing schedule can arrive after the run-up is already audible.
    local previous = spec.starterVoice
    if previous and previous.crank == crank then
        sound.phase, sound.turns = previous.phase, previous.turns
        sound.loopPitch, sound.loopGain = previous.loopPitch, previous.loopGain
        sound.playbackMs = previous.playbackMs
    end
    -- Retained heat advances the firing schedule, never a fresh starter run-up.
    if crank.joinedMidCrank then sound.playbackMs = sound.elapsedMs end
    if profile ~= "" then
        local faults, count = {}, 0
        for name in profile:gmatch("%a+") do
            if name ~= "drag" and name ~= "uneven" then count = count + 1 end
            faults[name] = true
        end
        sound.drag, sound.uneven = faults.drag, faults.uneven
        -- With no competing burst rhythm, keep the original injector cadence.
        sound.missInBurst = faults.injector and (faults.air or faults.wiring)
        if count > 0 then sound.faults, sound.mixed = faults, count > 1 end
    end
    spec.starterVoice = sound
    if physical then
        -- Zero total identifies an open-ended physical crank. Never arm a
        -- second firing clock or the prerecorded catch roll for this voice.
        sound.physical, sound.elapsedMs, sound.totalMs = true, 0, nil
        sound.events, sound.first, sound.pending = {}, 1, 0
        crank.coldCrankSoundSeed = nil
        if not warm then spec.coldCrankSound = sound end
        if ADS_Audio and ADS_Audio.prepareDieselRunSound then ADS_Audio.prepareDieselRunSound(vehicle, crank) end
        return
    end
    if warm then
        local faults = sound.faults
        if not faults then return end
        local lead
        if faults.pump then
            lead = sound.mixed and total * starter.MIX_PUMP_SHARE or total - 2.4 * starter.BEAT_MS
        else
            local onset = faults.compression and not sound.mixed and 0.39 or 0.15
            lead = total * (onset + 0.12 * cranking.firingRandom(sound))
        end
        sound.nextMs = math.max(lead, math.min(380, total * 0.52))
        repeat cranking.scheduleFiring(sound, starter) until sound.atMs > sound.elapsedMs
        return
    end
    -- Bias the first stroke toward the end of the window. A fixed time cap
    -- made even the longest frozen starts fire after just a few seconds.
    -- Preserve the starter run-up on very short attempts.
    local roll = cranking.firingRandom(sound)
    local share = cfg.FIRST_MIN_SHARE + (cfg.FIRST_MAX_SHARE - cfg.FIRST_MIN_SHARE) * math.sqrt(roll)
    local runUp = math.min(total * 0.65, cfg.MIN_CRANK_MS) * (0.78 + 0.44 * roll)
    sound.nextMs = math.max(total * share, runUp)
    if sound.faults and sound.faults.pump then
        local onset = sound.mixed and starter.MIX_COLD_PUMP_SHARE or 0.83
        sound.nextMs = math.max(sound.nextMs, math.min(total * onset, total - cfg.FINAL_MS))
    end
    repeat cranking.scheduleFiring(sound, cfg) until sound.atMs > sound.elapsedMs
    -- The local countdown can expire before PASSED arrives. Retain the cue on
    -- this attempt only, so an aborted crank can never trigger a catch.
    crank.coldCrankSoundSeed = seed
    spec.coldCrankSound = sound
end

-- The firing cursor can stop while the shaft still turns. Smoke age and the
-- starter loop always advance in real time, including on a failed attempt.
function M.receiveCrankProgress(vehicle, seed, cursor, rate, age)
    local sound = vehicle.spec_AdvancedDamageSystem.starterVoice
    if not sound or sound.seed ~= seed then return end
    if sound.physical then
        if age and sound.crank.joinedMidCrank then sound.elapsedMs, sound.playbackMs = age, age end
        return
    end
    if not sound.totalMs then return end
    if not sound.cursorMs then
        -- Retained work skips earlier strokes, never the new starter run-up.
        sound.elapsedMs = age or sound.playbackMs or 0
        if age and sound.crank.joinedMidCrank then sound.playbackMs = age end
    end
    sound.cursorMs = math.clamp(cursor, 0, sound.totalMs)
    sound.cursorRate = rate
end

-- One RPM packet can contain multiple cylinder impulses. Offset is local to
-- this batch, so replicas need no synchronized wall clock. Late observers get
-- only the current shaft speed, never an old stroke.
function M.receiveStarterPulses(vehicle, pulses)
    local sound = vehicle.spec_AdvancedDamageSystem.starterVoice
    if not sound or not sound.physical or pulses <= 0 then return end
    -- Two effect updates can arrive together. Keep a bounded six-slot ring
    -- and preserve stroke order without allocating tables per network event.
    local divisor = pulses >= 65536 and 65536 or pulses >= 256 and 256 or 1
    while divisor >= 1 do
        local pulse = math.floor(pulses / divisor) % 256
        local time = sound.elapsedMs + pulse % 16 * 10
        if sound.pending > 0 then time = math.max(time, sound.lastDue + 30) end
        if sound.pending == 6 then
            sound.first, sound.pending = sound.first % 6 + 1, 5
        end
        local index = (sound.first + sound.pending - 1) % 6 + 1
        sound.lastDue = math.min(time, sound.elapsedMs + 180)
        sound.events[index], sound.events[index + 6] = sound.lastDue, math.floor(pulse / 16) / 15
        sound.pending = sound.pending + 1
        divisor = divisor / 256
    end
end

-- Keep the last actual impulses audible across PASSED without extending the
-- starter loop, triggering a synthetic roll or delaying the native handoff.
function M.finishStarterPulses(spec, pitch)
    if spec.dieselRunSound then spec.dieselRunSound.confirmed = true end
    local sound = spec.starterVoice
    if not sound or not sound.physical then return end
    local cfg = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
    local duration = (sound.warm and cfg.WARM_CRANK or cfg.COLD_CRANK).FIRING_DURATION_MS
    sound.endMs = math.max(sound.elapsedMs, sound.lastDue or 0) + duration
    sound.endPitch = pitch or sound.loadPitch
    spec.starterTail, spec.starterVoice, spec.coldCrankSound = sound, nil, nil
end

function cranking.updateFiring(vehicle, spec, sound, cfg, dt)
    local voice = spec.starterSoundProfile
    local road = voice and voice.BANK
    local starter = ADS_Config.COMPONENTS.HARD_START.SOUND
    local cursor = sound.cursorMs or sound.elapsedMs
    local play = false
    if sound.physical then
        while sound.pending > 0 do
            local index = sound.first
            local age = cursor - sound.events[index]
            if age < 0 then break end
            sound.first, sound.pending = index % 6 + 1, sound.pending - 1
            -- Collapse missed beats after a hitch instead of playing a backlog.
            play = age < (cfg.BURST_SPACING_MS or cfg.BEAT_MS)
            sound.strength = sound.events[index + 6]
            sound.variant = sound.variant and 3 - sound.variant or (cranking.firingRandom(sound) < 0.5 and 1 or 2)
            sound.pitch = (2 * cranking.firingRandom(sound) - 1) * cfg.PITCH_VARIATION
        end
    else
        while sound.nextMs <= cursor do cranking.scheduleFiring(sound, cfg) end
        play = sound.atMs <= cursor and sound.crank.mistCode ~= 1
            and cursor - sound.atMs < (cfg.BURST_SPACING_MS or cfg.BEAT_MS)
    end
    if play then
        -- The same event drives exhaust even when the audio layer is muted.
        sound.firingMs, sound.firingStrength = sound.elapsedMs, sound.strength
        if cfg.ENABLED and spec.samples and spec.samples.starterCranking then
            local gain = voice and voice.PUFF or 1
            local motor = spec.dieselRunSound
            if gain > 0 and not (motor and motor.audible and (spec.physicalStarterReleased or motor.confirmed)) then
                local pitch = sound.pitch
                if spec.physicalStarterReleased and sound.physical then
                    local crank = sound.crank
                    local rpm = crank.drive and crank.drive.rpm or crank.shaftRpm
                    if rpm then
                        local catch = ADS_Config.COMPONENTS.HARD_START.COMBUSTION.CATCH_RPM
                        pitch = pitch + starter.RUN_UP_PUFF_LIFT * math.clamp(rpm / catch - 1, -1, 1)
                    end
                end
                ADS_Audio.play(vehicle, "vehicle.coldStartPuff", {
                    variant = sound.variant, pitch = pitch, volumeScale = cfg.VOLUME * sound.strength * gain
                })
            end
            sound.ageMs = 0
            sound.startLift = sound.lift
            local lift = (voice and voice.LIFT) or cfg.STARTER_PITCH_LIFT or cfg.PITCH_LIFT
            if road and not sound.warm and not sound.physical then lift = lift * cursor / sound.totalMs end
            sound.peak = math.min(lift * 1.2, lift * sound.strength + 0.25 * sound.lift)
        end
    end
    if not sound.physical and sound.atMs <= cursor then cranking.scheduleFiring(sound, cfg) end
    if sound.ageMs == nil then return end
    sound.ageMs = sound.ageMs + dt
    local rise = road and starter.ROAD_RISE_MS or cfg.RISE_MS
    local fall = road and starter.ROAD_FALL_MS or cfg.FALL_MS
    if sound.ageMs < rise then
        sound.lift = sound.startLift + (sound.peak - sound.startLift) * sound.ageMs / rise
    else
        local decay = math.max(0, 1 - (sound.ageMs - rise) / fall)
        sound.lift = sound.peak * decay * decay
        if decay == 0 then sound.ageMs = nil end
    end
end

-- Interpolate only the battery contribution, in both directions. The beat,
-- starter drag and firing accents remain local to the current crank.
function cranking.smoothRamp(t)
    if t >= 1 then return 1 end
    if t <= 0 then return 0 end
    return t * t * (3 - 2 * t)
end

-- Follow the recording in source time. Each compression stroke delays the
-- next one, with a small rebound after the peak. Bound work on a long frame.
function cranking.weakBatteryPitch(sound, cfg, beatMs, loss, dt)
    local elapsed = sound.playbackMs
    if sound.crank and sound.crank.joinedMidCrank then elapsed = math.max(elapsed, cfg.RUN_UP_MS + cfg.EXTRA_RUN_UP_MS) end
    local first = (cfg.INITIAL_DROP + cfg.EXTRA_DROP * loss) * loss ^ 0.7
        * (1 - cranking.smoothRamp(elapsed / (cfg.RUN_UP_MS + cfg.EXTRA_RUN_UP_MS * loss)))
    local drift = cfg.SPEED_LOSS * loss ^ 1.6 * cranking.smoothRamp(elapsed / cfg.FADE_MS)
    local drive = 1 + sound.basePitch - first - drift
    local strength = loss ^ 1.45 * (0.35 + 0.65 * cranking.smoothRamp(elapsed / 600))
    local depth = cfg.COMPRESSION + cfg.EXTRA_COMPRESSION * cranking.smoothRamp(elapsed / cfg.BUILD_MS)
    local turns = sound.turns or ((elapsed - dt) * (1 + sound.basePitch) / beatMs)
    local steps = math.clamp(math.ceil(dt * 16 / beatMs), 1, 8)
    local step = dt / (steps * beatMs)
    local speed
    for i = 1, steps do
        local angle = (turns + 0.16) * 2 * math.pi
        local load = 1 + 0.18 * math.sin(angle / 3) + 0.168 * math.sin(angle / 5) + 0.055 * math.cos(angle / 7)
        local push = (0.5 + 0.5 * math.cos(angle)) ^ 1.6
        local rebound = (0.5 + 0.5 * math.cos(angle - 0.66 * math.pi)) ^ 2
        speed = math.max(cfg.MIN_SPEED, drive * (1 + strength * (0.028 * rebound - depth * push * load)))
        turns = turns + speed * step
    end
    sound.turns = turns
    local gain = cfg.MIN_GAIN + (1 - cfg.MIN_GAIN)
        * cranking.smoothRamp((speed - cfg.MIN_SPEED) / (cfg.FULL_GAIN_SPEED - cfg.MIN_SPEED))
    return speed - 1, gain
end

function M.stopStarterPreview(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec.starterPreview then return end
    spec.starterPreview = nil
    ADS_Audio.resetLoop(vehicle, "vehicle.starterCranking")
end

function M.playStarterPreview(vehicle, percent, seconds)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() then return false end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.starterVoice or spec.observedStarter or spec.startButtonHeld or spec.isCranking
        or vehicle:getIsMotorStarted() or not spec.samples
        or ADS_Audio.isPlaying(vehicle, "vehicle.starterCrankingEnd") then return false end
    M.stopStarterPreview(vehicle)
    local soc = percent / 100
    if soc < ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD then
        return ADS_Audio.play(vehicle, "vehicle.starterDepleted")
    end
    local source, loaded = ADS_Electrical.getStarterPreviewVoltages(vehicle, soc)
    if source <= 0 or not spec.samples.starterCranking then return false end
    local pitch = cranking.voltagePitch(ADS_Config.COMPONENTS.HARD_START.SOUND, source, loaded)
    local preview = {percent = percent, totalMs = seconds * 1000, elapsedMs = 0,
        loadPitch = pitch, basePitch = pitch + (spec.starterPitchOffset or 0), lift = 0}
    spec.starterPreview = preview
    M.updateStarterSound(vehicle, 0)
    if not ADS_Audio.updateLoop(vehicle, "vehicle.starterCranking", {
        pitch = preview.loopPitch, volumeScale = preview.loopGain, active = true, loops = 0,
        introId = "vehicle.starterCrankingStart"
    }) then
        M.stopStarterPreview(vehicle)
        return false
    end
    return true
end

function M.updateStarterSound(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.dieselRunSound then ADS_Audio.updateDieselRunSound(vehicle, dt) end
    local tail = spec.starterTail
    if tail then
        tail.elapsedMs = tail.elapsedMs + dt
        cranking.updateFiring(vehicle, spec, tail, tail.warm and ADS_Config.COMPONENTS.HARD_START.SOUND
            or ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND, dt)
        local done = tail.elapsedMs >= tail.endMs
        if spec.starterSoundProfile and spec.starterSoundProfile.BANK and spec.samples
            and spec.samples.starterCrankingEnd and ADS_Audio and ADS_Audio.isPlaying(vehicle, "vehicle.starterCrankingEnd") then
            local fade = math.clamp((tail.endMs - tail.elapsedMs) / 100, 0, 1)
            ADS_Audio.setPitch(vehicle, "vehicle.starterCrankingEnd", tail.endPitch + tail.lift * fade)
        end
        if done then spec.starterTail = nil end
    end
    local sound = spec.starterPreview or spec.starterVoice
    if not sound then return end
    sound.elapsedMs = sound.elapsedMs + dt
    if sound.cursorMs then sound.cursorMs = math.min(sound.totalMs, sound.cursorMs + dt * sound.cursorRate) end
    sound.playbackMs = (sound.playbackMs or 0) + dt
    if spec.starterPreview then
        if sound.elapsedMs >= sound.totalMs or spec.startButtonHeld or spec.observedStarter
            or spec.isCranking or vehicle:getIsMotorStarted() then
            M.stopStarterPreview(vehicle)
            return
        end
    elseif (sound.totalMs and not sound.cursorMs and sound.elapsedMs >= sound.totalMs) or vehicle:getIsMotorStarted()
        or not (spec.observedStarter or spec.startButtonHeld or spec.physicalStarterReleased) then
        if sound.loopPitch and (sound.loopPitch ~= sound.basePitch or sound.loopGain ~= 1)
            and spec.samples and spec.samples.starterCranking then
            ADS_Audio.setPitch(vehicle, "vehicle.starterCranking", sound.basePitch, 1)
        end
        spec.coldCrankSound, spec.starterVoice = nil, nil
        return
    end
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND
    if sound.atMs or sound.physical then
        cranking.updateFiring(vehicle, spec, sound, sound.warm and cfg or ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND, dt)
    end
    if spec.physicalStarterReleased then return end
    if sound.warm and not cfg.ENABLED then return end
    if not spec.samples or not spec.samples.starterCranking or not ADS_Audio then return end
    local offset, loss = 0, 0
    if cfg.ENABLED then
        local target = spec.starterPreview and sound.loadPitch or M.getStarterPitchTarget(vehicle, sound.crank)
        local previous = sound.loadPitch
        sound.loadPitch = previous + (target - previous) * (1 - math.exp(-dt / cfg.RESPONSE_MS))
        local phase = (sound.phase or ((sound.elapsedMs - dt) / cfg.BEAT_MS)) + dt * (1 + sound.loadPitch) / cfg.BEAT_MS
        sound.phase = phase
        if sound.loadPitch < -0.001 and cfg.MAX_DROP > 0 then
            local weak = cfg.WEAK_BATTERY
            loss = math.clamp((-sound.loadPitch - weak.DROP_START) / (weak.DROP_FULL - weak.DROP_START), 0, 1)
            offset = cfg.BATTERY_PULSE * (1 - loss) * (sound.loadPitch / cfg.MAX_DROP) * math.sin(phase * 2 * math.pi)
        end
        if sound.drag then
            local drag = math.max(0, math.sin(phase * 1.06) + 0.33 * math.sin(phase * 0.72))
            offset = offset - cfg.STARTER_DRAG * (0.32 + 0.48 * drag * drag)
        end
        if sound.uneven then
            offset = offset + cfg.COMPRESSION_LIFT * math.max(0, math.sin(phase * math.pi / 2))^3
        end
        sound.basePitch = math.max(-0.38, sound.loadPitch + offset + (spec.starterPitchOffset or 0))
    end
    local voice = spec.starterSoundProfile
    local pitch, gain = sound.basePitch, 1
    if loss > 0 then
        pitch, gain = cranking.weakBatteryPitch(sound, cfg.WEAK_BATTERY, voice and voice.BEAT_MS or cfg.BEAT_MS, loss, dt)
    else
        sound.turns = nil
    end
    pitch = pitch + sound.lift
    local motor = spec.dieselRunSound
    if sound.physical and motor and not motor.road and not motor.stopping then
        -- Keep the live battery/size pitch for the coast clip. Its opening
        -- already contains the rise reached as the firing strokes take over.
        sound.coastPitch = pitch
        pitch = pitch + (1 + pitch) * cfg.RUN_UP.OFF_ROAD.UNLOAD_LIFT * motor.fade * motor.fade
    end
    if not sound.physical and voice and voice.BANK and sound.firingMs and not sound.warm then
        local remaining = sound.totalMs - (sound.cursorMs or sound.elapsedMs)
        if remaining < cfg.ROAD_RUN_UP_MS then
            local t = 1 - remaining / cfg.ROAD_RUN_UP_MS
            pitch = pitch + voice.LIFT * cfg.ROAD_RUN_UP_SHARE * t * t * (3 - 2 * t)
        end
    end
    if pitch ~= sound.loopPitch or gain ~= sound.loopGain then
        ADS_Audio.setPitch(vehicle, "vehicle.starterCranking", pitch, gain ~= (sound.loopGain or 1) and gain or nil)
        sound.loopPitch, sound.loopGain = pitch, gain
    end
end

M.updateColdCrankSound = M.updateStarterSound

-- Both retry histories use the same release loss and pause decay. Freeze
-- them at engagement, excluding the first tick from the preceding pause.
function cranking.pauseFactor(progress, dt)
    local pause = math.max(getStarterAttemptTimeMs() - dt - progress.pausedAtMs, 0)
    local halfLife = ADS_Config.RUNTIME_STATES.COLD_ENGINE.RETRY_HALF_LIFE_SECONDS * 1000
    return 0.5 ^ (pause / halfLife)
end

function M.getRetainedCrankMs(progress, dt)
    if not progress or not progress.retainedMs then return 0 end
    return progress.retainedMs * cranking.pauseFactor(progress, dt)
end

function cranking.rememberCrank(progress, retained, elapsed)
    progress = progress or {}
    progress.retainedMs = retained + elapsed * ADS_Config.RUNTIME_STATES.COLD_ENGINE.RETRY_RETAINED_SHARE
    progress.pausedAtMs = getStarterAttemptTimeMs()
    return progress
end

-- ----------------------------------------------------------
--                   DIESEL STARTER DRIVE
-- ----------------------------------------------------------

function cranking.cylinderWorkFactor(spec, cold)
    local cylinders = spec.components and spec.components.cylinderPistonCranktrain
    local wear = 1 - (cylinders and cylinders.resource or 1)
    local excess = math.clamp((wear - cold.WEAR_START) / (1 - cold.WEAR_START), 0, 1)
    return 1 + cold.MAX_WEAR_INCREASE * excess * excess
end

-- Retain local charge warming across attempts independently of real exhaust age.
-- Components are matched to machine size by the electrical model. A larger
-- battery/starter pair must not by itself make a larger motor easier to spin.
function cranking.prepareDrive(vehicle, spec)
    if spec.starterTest or not usesAuthoritativeCrankPower(vehicle, spec)
        or not ADS_Electrical.getCrankSupply then return nil end
    local kind, _, inferred = ADS_VehicleProfile.getDieselInjectionType(vehicle)
    if not kind then return nil end
    -- Injection type is resolved before this lookup, including model and
    -- XML overrides. A mechanical pump alone says nothing about its stop.
    local catalog = spec.vehicleProfile and spec.vehicleProfile.catalogValues
    local consumer = kind ~= "mechanical" and "ECU"
        or (catalog and catalog["engine.hasFuelShutoffSolenoid"] and "FUEL_SOLENOID") or nil
    local volts, amps, nominal, feedV = ADS_Electrical.getCrankSupply(vehicle, consumer)
    if not volts then return nil end

    local temp = spec.rawEngineTemperature or spec.engineTemperature
    if not temp or temp <= -90 then temp = 20 end
    return {engineC = temp, minimum = cranking.requiredRpm(vehicle, spec),
        drag = ADS_DieselStart.getOilDrag(spec, temp), volts = volts, amps = amps,
        nominal = nominal, injectionConsumer = consumer}, kind, inferred, feedV
end

function cranking.newDrive(vehicle, spec, assist, dt)
    local drive, kind, inferred, feedV = cranking.prepareDrive(vehicle, spec)
    if not drive then return nil end
    local history = spec.coldCrankProgress
    local retention = history and history.heatC and cranking.pauseFactor(history, dt) or 0
    local retained = retention > 0 and history.heatC * retention or 0
    drive.rpm, drive.turns, drive.elapsedMs, drive.assist = 0, 0, 0, assist
    drive.fuel = ADS_DieselFuel.beginCrank(vehicle, kind, inferred, feedV)
    ADS_DieselStart.initialize(vehicle, drive, retained)
    if history and history.wallRiseC then drive.wallRiseC = history.wallRiseC * retention end
    cranking.shaftBalance(spec, drive)
    return drive
end

-- DC motor with linear back EMF and viscous drag. Solve the first-order
-- shaft response and its integral analytically for each actual update dt.
-- Excess current from damaged windings is loss, never a torque bonus.
function cranking.shaftBalance(spec, drive)
    local cfg = ADS_Config.COMPONENTS.HARD_START.DRIVE
    local speed = ADS_Config.ELECTRICAL.CRANK_SPEED
    local starter = spec.components and spec.components.starterMotor
    local wear = 1 - (starter and starter.resource or 1)
    -- One motor can be both worn and damaged. The stronger mechanical
    -- loss wins, while the electrical solve already includes excess draw.
    local torqueLoss = cfg.WORN_TORQUE_LOSS * wear * wear
    local fault = spec.activeBreakdowns and spec.activeBreakdowns.STARTER_MOTOR_FAILURE
    if fault then
        local damage = math.clamp(fault.breakdownProgress or 0, 0, 1)
        torqueLoss = damage >= 1 and 1 or math.max(torqueLoss, cfg.FAULT_TORQUE_LOSS * damage * damage)
    end
    local torque = math.min(1, drive.amps / math.max(drive.nominal, 1)) * (1 - torqueLoss)
    drive.torqueFactor = torque
    local loss = speed.LOSS_V / math.max(torque, 0.01)
    local slope = speed.RATED_V - speed.LOSS_V + loss * drive.drag
    -- Keep audio and the forecast on the steady target. Only the shaft
    -- integrator sees the changing load between compression strokes.
    local scale = speed.RATED_RPM / slope
    drive.loadCenterRpm = (drive.volts - loss * drive.crankLoad) * scale
    drive.targetRpm = math.clamp(drive.loadCenterRpm, 0, speed.RATED_RPM)
    drive.rippleRpm = scale * loss * drive.loadRange
    drive.tau = cfg.INERTIA_MS * (speed.RATED_V - speed.LOSS_V) / (slope * math.max(torque, 0.01))
end

function cranking.powerLost(drive)
    return not drive.volts or drive.volts <= ADS_Config.ELECTRICAL.CONSUMERS.STARTER.failV or drive.amps <= 0
end

-- On-demand snapshot for a possible restart under the present loads. The
-- interval bounds the torque targets before flywheel smoothing. It cannot
-- certify engagement, fuel delivery or sustained combustion.
function M.getDieselCrankEstimate(vehicle)
    if not vehicle.isServer then return nil end
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec then return nil end
    local drive, kind, _, feedV = cranking.prepareDrive(vehicle, spec)
    if not drive then return nil end
    ADS_DieselStart.applyCompressionLoad(spec, drive)
    cranking.shaftBalance(spec, drive)
    local rated = ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
    local low = math.clamp(drive.loadCenterRpm - drive.rippleRpm, 0, rated)
    local high = math.clamp(drive.loadCenterRpm + drive.rippleRpm, 0, rated)
    return {lowRpm = low, nominalRpm = drive.targetRpm, highRpm = high, minimum = drive.minimum,
        volts = drive.volts, amps = drive.amps, feedV = feedV, kind = kind,
        powerBlocked = cranking.powerLost(drive)}
end

-- The effect owns the command. Once released, the shaft coasts and fires
-- independently of the source holding or withdrawing the request.
function cranking.advanceDrive(vehicle, spec, drive, dt, held, pedal)
    if not held and not drive.runUp then return false end
    local feedV
    if not drive.runUp then
        if drive.elapsedMs > 0 then
            drive.volts, drive.amps, drive.nominal, feedV = ADS_Electrical.getCrankSupply(vehicle, drive.injectionConsumer)
        end
        if cranking.powerLost(drive) then
            drive.result = "POWER LOSS"
            return false
        end
        if drive.elapsedMs > 0 then cranking.shaftBalance(spec, drive) end
        -- A starter can fail during a held attempt, before the next key poll.
        if drive.torqueFactor <= 0 then
            drive.result = "POWER LOSS"
            return false
        end
    end
    if drive.heater > 0 and ADS_DieselStart.refreshStartingAid(vehicle, drive) then
        local deficit = M.getColdStartDeficit(vehicle)
        drive.assist = ADS_GlowPlugs.getStoredEfficiency(vehicle, deficit, true)
        drive.minimum = cranking.requiredRpm(vehicle, spec)
    end
    if drive.elapsedMs > 0 then ADS_DieselFuel.sampleSupply(vehicle, drive.fuel, feedV) end
    local failure = spec.effectRuntime.ENGINE_FAILURE and M.resolveEffect(vehicle, "ENGINE_FAILURE")
    if failure and (not failure.metadata.starter or drive.runUp) then return false end
    drive.compressionFailed = failure and failure.compressionFailed
    if failure and failure.cutInjection then drive.fuel.supplied = false end
    local elapsed = drive.elapsedMs
    ADS_DieselStart.advance(drive, dt, vehicle, pedal)
    if drive.runUp and not spec.physicalStarterReleased then
        spec.physicalStarterReleased = true
        spec.starterReleaseMs = getStarterAttemptTimeMs() - (elapsed + dt - drive.releaseMs)
    end
    if drive.marginC == nil then return true end
    if M.isStarterTraced(vehicle) and (not drive.nextLog or drive.elapsedMs >= drive.nextLog
        or drive.caught or drive.stalled or (drive.releaseMs and elapsed < drive.releaseMs)
        or (drive.runUp and (drive.pedal > 0) ~= drive.loggedThrottle)) then
        M.traceStarter(vehicle, false, "DRIVE %.2fs %.2fV %.0fA %.2fkW torque=%.3f drag=%.3f rpm=%.1f min=%.1f turns=%.2f fires=%d/%d boost=%.1f seal=%.3f P=%.1fbar air=%.1fC heat=%.2fC glow=%.1fC margin=%+.1fC %s",
            drive.elapsedMs / 1000, drive.volts, drive.amps, drive.volts * drive.amps / 1000,
            drive.runUp and 0 or drive.torqueFactor, drive.drag, drive.rpm, drive.minimum, drive.turns, drive.fireCount, drive.strokeCount, drive.fireRpm,
            drive.seal, drive.pressureBar, drive.airC, drive.heatC, drive.glowC, drive.marginC, drive.result)
        local f = drive.fuel
        M.traceStarter(vehicle, false, "FUEL %s %.1f/%.1fbar pump=%.2f filter=%.2f air=%.2f spray=%.2f dose=%.2f unburned=%.2f pedal=%.0f%% extra=%.3f",
            f.kind, f.pressureBar, f.minimumBar, f.pump, f.restriction, f.air, f.spray, f.delivery, f.unburned, drive.pedal * 100, f.extraDose or 0)
        if f.feedV then
            M.traceStarter(vehicle, false, "SUPPLY %s %.2fV cut=%s reboot=%dms skip=%.0f%%",
                drive.injectionConsumer, f.feedV, tostring(f.powerCut == true), f.rebootMs or 0, (f.voltageSkip or 0) * 100)
        end
        if f.commandFault then
            M.traceStarter(vehicle, false, "INJECTION command=%s timing=%+.1f deg doseScale=%.2f cutsLeft=%d",
                f.cut or "on", f.timingError or 0, f.doseScale or 1, f.cutRemaining or 0)
        end
        drive.loggedThrottle = drive.pedal > 0
        drive.nextLog = drive.elapsedMs + 1000
    end
    return not drive.stalled and (drive.targetRpm > 0 or drive.rpm >= 1)
end

local function beginCrank(spec, runtime, durationMs, baseMs, dt)
    runtime.coldCrankInitialMs = nil
    runtime.coldCatch, runtime.coldReleaseMs = nil, nil
    runtime.coldCrankSoundSeed = nil
    runtime.starterCue = nil
    runtime.retainedSmokeMs = M.getRetainedCrankMs((spec.starterTest or spec).crankSmokeProgress, dt)
    if runtime.drive then return 0 end
    if baseMs == nil or durationMs <= baseMs then return durationMs end
    local retained = M.getRetainedCrankMs(not spec.starterTest and spec.coldCrankProgress, dt)
    local timer = math.max(durationMs - retained, baseMs)
    if timer == baseMs then return timer end
    runtime.coldCrankInitialMs = timer
    runtime.coldCrankBaseMs = baseMs
    runtime.coldCrankRetainedMs = retained
    return timer
end

-- Only delivered fuel adds soot credit. Test scenarios keep their own history.
-- The physical heat credit below is still restricted to the cold delay.
function M.notifyAfterStartStall(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.startButtonHeld then spec.starterStalled = true end
    if vehicle.isClient and not ADS_Utils.isHeadlessServer()
        and AdvancedDamageSystem.getWarningMessagesEnabled("fault") and vehicle:getIsActiveForInput(true) then
        ADS_Utils.showWarningKey("ads_breakdowns_engine_stalled_message", 5000)
    end
end

-- Native stop owns the sound, oil pressure, fuel snapshot and OFF replication.
function M.stallAfterStart(vehicle, drive)
    local spec = vehicle.spec_AdvancedDamageSystem
    -- Leave a veto by another specialization authoritative, without
    -- repeatedly requesting a stop from an exhausted shaft.
    vehicle:stopMotor()
    if vehicle:getMotorState() == MotorState.ON then
        ADS_DieselStart.endAfterStart(vehicle)
        return
    end
    -- Some integrations stop the motor without going through setMotorState.
    if spec.dieselAfterStart == drive then
        ADS_DieselFuel.remember(spec, drive.fuel)
        ADS_DieselStart.rememberStopHeat(spec)
        spec.dieselAfterStart = nil
    end
    drive.stalled, drive.stable = true, false
    M.notifyAfterStartStall(vehicle)
    if g_server then ADS_EffectSyncEvent.send(vehicle, "ENGINE_STALLS_CHANCE", "AFTER_START") end
end

local function pauseCrank(vehicle, spec, runtime, expiredAtMs)
    local drive = runtime.drive or (expiredAtMs and runtime.caughtDrive)
    local elapsed = drive and drive.elapsedMs or runtime.crankDurationMs - math.max(runtime.timer, 0)
    if elapsed > 0 then
        local features = spec.vehicleProfile and spec.vehicleProfile.featureValues
        local fuel = features and features["engine.fuelType"] or ADS_VehicleProfile.getEngineFuelType(vehicle)
        if fuel == "diesel" then
            local owner = spec.starterTest or spec
            local fueled = drive and drive.fuel.fueledMs or elapsed
            if fueled > 0 then
                owner.crankSmokeProgress = cranking.rememberCrank(owner.crankSmokeProgress, runtime.retainedSmokeMs, fueled)
            end
        end
    end
    if drive then
        if drive.heatC > 0 and elapsed > 0 then
            local gain = math.max(0, drive.heatC - drive.retainedHeatC)
            spec.coldCrankProgress = {pausedAtMs = expiredAtMs or getStarterAttemptTimeMs(),
                wallRiseC = spec.coldCrankProgress and spec.coldCrankProgress.wallRiseC and drive.wallRiseC,
                heatC = drive.heatC - gain * (1 - ADS_Config.RUNTIME_STATES.COLD_ENGINE.RETRY_RETAINED_SHARE)}
        end
        ADS_DieselFuel.remember(spec, drive.fuel)
        -- Retained heat, exhaust and rail pressure age from the last real
        -- stroke, not from the moment the vehicle wakes up.
        if expiredAtMs then
            if spec.crankSmokeProgress and drive.fuel.fueledMs > 0 then spec.crankSmokeProgress.pausedAtMs = expiredAtMs end
            if spec.dieselPrime then spec.dieselPrime.time = expiredAtMs end
        end
        ADS_DieselStart.finish(vehicle, drive, drive.stalled and "STALLED" or drive.result == "POWER LOSS" and "POWER LOSS" or "RELEASED")
        return
    end
    if runtime.coldCrankInitialMs == nil then return end
    local coldElapsed = runtime.coldCrankInitialMs - math.max(runtime.timer, runtime.coldCrankBaseMs)
    runtime.coldCrankInitialMs = nil
    runtime.coldCrankSoundSeed = nil
    if coldElapsed <= 0 or spec.starterTest then return end
    spec.coldCrankProgress = cranking.rememberCrank(spec.coldCrankProgress, runtime.coldCrankRetainedMs, coldElapsed)
end

M.EffectRegistry.ENGINE_HARD_START_MODIFIER.handler = {
    getEffectName = function() return "ENGINE_HARD_START_MODIFIER" end,
    getCrankingDurationMs = function(vehicle, seconds, preheatEfficiency)
        local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE
        local test = vehicle.spec_AdvancedDamageSystem.starterTest
        if test then
            -- The requested time includes the cold delay, even on a retry.
            return test.value * 1000, test.temperatureC < cfg.DIESEL_THRESHOLD_C and 0 or nil
        end
        local deficit, diesel = M.getColdStartDeficit(vehicle)
        local variation = ADS_Config.COMPONENTS.HARD_START.DURATION_VARIATION
        -- One sample per attempt, with a tighter range for the diesel cold delay.
        local roll = 2 * math.random() - 1
        local base = seconds * (1 + roll * variation)
        if deficit <= 0 then return base * 1000 end
        if not diesel then
            return (seconds + deficit * cfg.OTHER_SECONDS_PER_DEGREE) * (1 + roll * variation) * 1000
        end

        local cold = M.getUnheatedDieselCrankSeconds(vehicle, deficit)
        cold = cold * cranking.cylinderWorkFactor(vehicle.spec_AdvancedDamageSystem, cfg)
        -- Both starting aids affect ignition only. Coolant temperature stays unchanged.
        cold = cold * (1 - math.clamp(preheatEfficiency or 0, 0, 1))
        -- The second result is the minimum time even with all cold delay removed.
        return (base + cold * (1 + roll * cfg.DURATION_VARIATION)) * 1000, base * 1000
    end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying ENGINE_HARD_START_MODIFIER effect")
        if effectData and effectData.physical then M.primeStarterAudio(vehicle) end
        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
            local spec = v.spec_AdvancedDamageSystem
            if spec == nil then return end
            -- A persistent fault costs no shaft or fuel work once idle.
            local runtime = M.getEffectRuntime(v, effectName)
            if not runtime or (runtime.status == "IDLE" and not runtime.fadingCatch) then return end
            local effect = getEffectState(v, effectName)
            if not effect then return end

            local startCfg = ADS_Config.COMPONENTS.HARD_START
            if v.isServer and (runtime.lastDieselTickMs or (effect.physical and runtime.status == "CRANKING")) then
                local now = getStarterAttemptTimeMs()
                local last = runtime.lastDieselTickMs
                -- Only time missing from the simulation counts. A slow frame
                -- already supplies its elapsed time in dt, even across a pause.
                if last and now - last - dt >= startCfg.MISSED_UPDATE_LIMIT_MS then
                    M.traceStarter(v, false, "Aborting %s after %.0f ms without updates", runtime.status, now - last - dt)
                    if spec.startButtonHeld then spec.starterStalled = true end
                    M.cancelStarterCranking(v, effectName, true, nil, last)
                    return
                end
                runtime.lastDieselTickMs = now
            end
            local motorStartDelay = startCfg.MOTOR_START_DELAY_MS
            local startFadeMs = 0
            local endFadeMs = -1500

            if effect.extraData.status == 'CRANKING' then
                effect.extraData.fadingCatch = nil
                -- A replica can predict engagement. During a long attempt use
                -- the existing electrical snapshot to detect a stalled motor,
                -- confirming against live jump leads before interrupting it.
                local starter = spec.electricalConsumers and spec.electricalConsumers.STARTER
                if not effect.extraData.drive and (not effect.extraData.crankDurationMs or (starter and starter.isProspective
                    and starter.voltageV <= ADS_Config.ELECTRICAL.CONSUMERS.STARTER.failV))
                    and M.isCrankPowerBlocked(v) then
                    M.cancelStarterCranking(v, effectName, true)
                    return
                end
                local drive = effect.extraData.drive
                if v.isServer and not drive and not effect.extraData.crankDurationMs then
                    local assist = spec.glowPlugCycle ~= nil and ADS_GlowPlugs.getStartEfficiency(v, effect.physical) or 0
                    local durationMs, baseMs = 0, nil
                    if effect.physical then
                        drive = cranking.newDrive(v, spec, assist, dt)
                        if not drive then
                            -- A lost supply cannot turn a physical attempt
                            -- into a timed success.
                            M.cancelStarterCranking(v, effectName, true)
                            return
                        end
                        effect.extraData.drive = drive
                    else
                        durationMs, baseMs = handler.getCrankingDurationMs(v, effect.value, assist)
                    end
                    effect.extraData.timer = beginCrank(spec, effect.extraData, durationMs, baseMs, dt)
                    -- A stale crank request can arrive just as the delay
                    -- disappears. Never play the catch sample for zero time.
                    if not drive and effect.extraData.timer <= 0 then
                        effect.extraData.status = "IDLE"
                        effect.extraData.starterPitch = nil
                        ADS_EffectSyncEvent.send(v, effectName, "IDLE", 0, 0, 0)
                        syncStarterCrankingSample(v)
                        if spec.startButtonHeld and not v:getIsMotorStarted() then v:startMotor(false, true) end
                        return
                    end
                    if not drive then effect.extraData.crankDurationMs = effect.extraData.timer end
                    local cfg = ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
                    -- Keep the physical cutoff independent of client sound and smoke settings.
                    effect.extraData.coldCatch = not drive and effect.extraData.coldCrankInitialMs ~= nil
                        and durationMs - baseMs >= cfg.MIN_CRANK_MS and effect.extraData.timer > dt
                    local cold = drive and drive.engineC < ADS_Config.RUNTIME_STATES.COLD_ENGINE.DIESEL_THRESHOLD_C
                        or effect.extraData.coldCatch and cranking.needsColdCrankTiming(cfg)
                    local warmPreview = spec.starterTest and spec.starterTest.warmPreview and baseMs == nil
                    local profile = drive and cranking.getDriveProfile(spec, drive)
                        or cranking.getStarterProfile(effect.contributions, cold, warmPreview)
                    local fault = profile ~= "" and durationMs >= ADS_Config.COMPONENTS.HARD_START.SOUND.MIN_PROFILE_MS
                    if drive or ((cold or fault) and effect.extraData.timer > dt) then
                        local seed = spec.starterTest and spec.starterTest.seed
                            or math.floor(getStarterAttemptTimeMs() + durationMs * 10) % 2147483646 + 1
                        -- Existing audio packets use (remaining=1, total=0)
                        -- for open-ended cranking, independent of the timer.
                        local remaining = drive and 1 or math.floor(effect.extraData.timer - dt + 0.5)
                        local total = math.floor(durationMs + 0.5)
                        if cold and not drive then effect.extraData.coldCrankSoundSeed = seed end
                        effect.extraData.starterCue = {cold = cold, profile = profile, seed = seed, total = total}
                        M.receiveColdCrankSound(v, remaining, seed, total, profile, not cold)
                        ADS_EffectSyncEvent.send(v, cold and "COLD_CRANK_SOUND" or "STARTER_FAULT_SOUND",
                            profile, remaining, seed, total)
                    end
                end

                -- Check after sampling so even a one-tick crank cannot publish
                -- a catch, roll or soot burst below the required speed.
                local wasReleased = spec.physicalStarterReleased
                if drive then
                    if not cranking.advanceDrive(v, spec, drive, dt, spec.startButtonHeld) then
                        if drive.stalled and spec.startButtonHeld then spec.starterStalled = true end
                        M.cancelStarterCranking(v, effectName, true)
                        return
                    end
                    effect.extraData.mistCode = drive.fuel.mistCode
                    if drive.pulses > 0 and v.isClient and not ADS_Utils.isHeadlessServer() then
                        M.receiveStarterPulses(v, drive.pulses)
                    end
                elseif effect.extraData.timer <= dt and M.isCrankPowerBlocked(v, true) then
                    M.cancelStarterCranking(v, effectName, true)
                    return
                end
                if (spec.startButtonHeld or spec.physicalStarterReleased) and (drive or effect.extraData.timer > dt) then
                    M.syncStarterPitch(v, effectName, effect.extraData)
                end
                if drive and not wasReleased and spec.physicalStarterReleased then
                    -- Fuel accounting ends at disengagement. Send once after
                    -- the signed RPM update so observers share that same edge.
                    local fueled = math.floor(drive.fuel.fueledMs + effect.extraData.retainedSmokeMs + 0.5)
                    if v.isClient and not ADS_Utils.isHeadlessServer() and spec.exhaustSmoke then
                        ADS_ExhaustPuffs.receiveStarterSoot(v, fueled, true)
                    end
                    if g_server then ADS_EffectSyncEvent.send(v, "STARTER_SOOT", "RELEASE", 0, fueled) end
                end
            end

            if not effect.extraData.drive then
                effect.extraData.timer = math.max((effect.extraData.timer or 0) - dt, endFadeMs)
            end

            if v.isClient and effect.extraData.status == 'PASSED' then
                playStarterCrankingEndSample(v, effect.extraData.starterPitch, effect.extraData.coldCrankSoundSeed)
                effect.extraData.coldCrankSoundSeed = nil
            end

            if v.isClient and not ADS_Utils.isHeadlessServer() and effect.extraData.status ~= "CRANKING"
                and effect.extraData.timer <= startFadeMs and effect.extraData.timer >= endFadeMs then
                local starterCrankingEndSample = spec.samples ~= nil and spec.samples.starterCrankingEnd or nil
                if starterCrankingEndSample ~= nil then
                    local currentVolume = starterCrankingEndSample.current ~= nil
                        and starterCrankingEndSample.current.volume
                        or nil
                    local baseVolume = tonumber(currentVolume) or 2.0
                    local t = math.clamp(math.abs(effect.extraData.timer / endFadeMs), 0, 1)
                    local easedT = t * t
                    local offset = math.max(-(baseVolume * easedT), -0.65)

                    if ADS_Audio ~= nil and ADS_Audio.isPlaying(v, "vehicle.starterCrankingEnd") then
                        ADS_Audio.setVolume(v, "vehicle.starterCrankingEnd", offset)
                    end
                end
            end

            if effect.extraData.timer <= 0 and effect.extraData.status == 'PASSED' then
                -- Only the server publishes the native motor start. Replicas
                -- apply it locally without sending another request back.
                local caughtDrive = effect.extraData.caughtDrive
                effect.extraData.caughtDrive = nil
                v:startMotor(not v.isServer, true)
                if effect.extraData.status ~= 'PASSED' then return end
                if v.isServer and spec.physicalStarterReleased and not v:getIsMotorStarted()
                    and v.getMotorState and v:getMotorState() ~= MotorState.STARTING then
                    -- An external veto during the handoff must not lock out future attempts.
                    M.cancelStarterCranking(v, effectName, true)
                    return
                end
                if v.isServer and caughtDrive and not spec.starterTest then
                    local state = v:getMotorState()
                    if state == MotorState.STARTING or state == MotorState.ON then
                        ADS_DieselStart.beginAfterStart(v, caughtDrive)
                    end
                end
                effect.extraData.status = 'IDLE'
                effect.extraData.dieselRequest, runtime.lastDieselTickMs = nil, nil
                effect.extraData.coldCatch, effect.extraData.coldReleaseMs = nil, nil
                effect.extraData.crankDurationMs, effect.extraData.starterPitch = nil, nil
                effect.extraData.fadingCatch = v.isClient and not ADS_Utils.isHeadlessServer()
            elseif effect.extraData.timer <= endFadeMs then
                effect.extraData.fadingCatch = nil
            end

            if not v:getIsMotorStarted() and (spec.startButtonHeld or spec.physicalStarterReleased)
                and effect.extraData.status == 'CRANKING' then
                local drive = effect.extraData.drive
                if v.isServer and ((drive and drive.caught)
                    or (effect.extraData.crankDurationMs and effect.extraData.timer <= 0)) then
                    effect.extraData.timer = motorStartDelay
                    effect.extraData.status = 'PASSED'
                    effect.extraData.starterCue = nil
                    local pitch = M.getStarterPitchTarget(v, effect.extraData)
                    effect.extraData.starterPitch = pitch
                    if effect.extraData.coldCatch then
                        local cue = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.STARTUP_SOOT.CATCH_AT_MS
                        effect.extraData.coldReleaseMs = getStarterAttemptTimeMs() + cue / (1 + pitch)
                    end
                    local elapsed = drive and drive.fuel.fueledMs or effect.extraData.crankDurationMs
                    if drive then ADS_DieselStart.finish(v, drive, "CATCH") end
                    effect.extraData.caughtDrive, effect.extraData.drive = drive, nil
                    local crankMs = math.floor(elapsed + effect.extraData.retainedSmokeMs + 0.5)
                    spec.pendingCrankMs = crankMs
                    if v.isClient and not ADS_Utils.isHeadlessServer() then
                        M.finishStarterPulses(spec, pitch)
                        playStarterCrankingEndSample(v, pitch, effect.extraData.coldCrankSoundSeed)
                    end
                    effect.extraData.coldCrankSoundSeed = nil
                    ADS_EffectSyncEvent.send(v, handler.getEffectName(), "PASSED", motorStartDelay, crankMs, pitch)
                end

            elseif not spec.startButtonHeld and effect.extraData.status == 'CRANKING' then
                M.cancelStarterCranking(v, effectName)
                return
            end

            syncStarterCrankingSample(v)
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing ENGINE_HARD_START_MODIFIER effect.")
        if vehicle.spec_AdvancedDamageSystem.dieselStandby then ADS_Audio.discardDieselStandby(vehicle) end
        M.cancelStarterCranking(vehicle, handler.getEffectName(), true)
        if vehicle.isClient and not ADS_Utils.isHeadlessServer() and ADS_Audio ~= nil then
            ADS_Audio.stop(vehicle, "vehicle.starterCrankingEnd")
            ADS_Audio.stop(vehicle, "vehicle.coldStartCatch")
        end
        if vehicle.spec_AdvancedDamageSystem.exhaustSmoke then ADS_ExhaustPuffs.setColdCatch(vehicle, nil) end
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- A release ends a crank, but must not undo an already successful catch.
-- Loss of power and removal of the effect can also abort the catch delay.
function M.cancelStarterCranking(vehicle, effectId, abortPassed, excludedConnection, expiredAtMs)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not abortPassed and spec.physicalStarterReleased and effectId == "ENGINE_HARD_START_MODIFIER" then return end
    if abortPassed then spec.starterTail = nil end
    local runtime = M.getEffectRuntime(vehicle, effectId)
    local pendingRelease = not vehicle.isServer and spec.physicalStarterReleased and spec.pendingCrankMs
    if abortPassed and effectId == "ENGINE_HARD_START_MODIFIER" then spec.pendingCrankMs = nil end
    if spec.observedStarter ~= nil and spec.observedStarter.id == effectId then
        spec.observedStarter = nil
    elseif runtime == nil or (runtime.status ~= "CRANKING" and not (abortPassed and runtime.status == "PASSED")) then
        -- A replica can be waiting for native STARTING with only the
        -- release flag (late join or local PASSED timer already elapsed).
        if not abortPassed or effectId ~= "ENGINE_HARD_START_MODIFIER" or not pendingRelease then return end
    end
    local released = effectId == "ENGINE_HARD_START_MODIFIER" and spec.physicalStarterReleased
    -- An empty cab can sleep before the next vehicle-state snapshot.
    if released or (runtime and runtime.lastDieselTickMs) then
        spec.starterReleaseMs, spec.physicalStarterReleased, spec.isCranking = nil, nil, false
    end
    if effectId == "ENGINE_HARD_START_MODIFIER" and spec.dieselRunSound then
        ADS_Audio.stopDieselRunSound(vehicle, true)
        -- A failed catch never triggers the native shutdown hook. Give
        -- the next attempt the same head start while this one dies away.
        if released and spec.dieselRunSound and spec.dieselRunSound.stallKey then
            M.primeStarterAudio(vehicle)
        end
    end
    if (released or (runtime and runtime.status == "PASSED")) and vehicle.isClient and not ADS_Utils.isHeadlessServer() then
        if ADS_Audio then
            ADS_Audio.stop(vehicle, "vehicle.coldStartCatch")
            if released then ADS_Audio.stop(vehicle, "vehicle.starterCrankingEnd") end
        end
        if spec.exhaustSmoke then ADS_ExhaustPuffs.setColdCatch(vehicle, nil) end
    end
    if runtime ~= nil then
        if vehicle.isServer and effectId == "ENGINE_HARD_START_MODIFIER"
            and ((runtime.status == "CRANKING" and (runtime.drive or runtime.crankDurationMs))
                or (expiredAtMs and runtime.caughtDrive)) then
            pauseCrank(vehicle, spec, runtime, expiredAtMs)
        end
        runtime.lastDieselTickMs = nil
        runtime.status = "IDLE"
        runtime.timer = 0
        runtime.crankDurationMs, runtime.starterPitch, runtime.drive = nil, nil, nil
        runtime.caughtDrive, runtime.dieselRequest = nil, nil
        runtime.mistCode = nil
        runtime.shaftRpm = nil
        runtime.coldCatch, runtime.coldReleaseMs = nil, nil
        runtime.coldCrankSoundSeed = nil
        runtime.starterCue = nil
        runtime.fadingCatch = nil
    end
    if vehicle.isServer then
        ADS_EffectSyncEvent.send(vehicle, effectId, "IDLE", 0, 0, 0, excludedConnection)
    end
    syncStarterCrankingSample(vehicle)
end

-- The test owns only the synthetic hard-start runtime. Re-evaluate the real
-- sources on removal rather than restoring an old copy of the vehicle.
function M.setStarterTest(vehicle, test)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec and spec.starterPreview then M.stopStarterPreview(vehicle) end
    if not vehicle.isServer or not spec or (not test and not spec.starterTest) then return end
    local id = "ENGINE_HARD_START_MODIFIER"
    if spec.starterTest then M.resetEffectRuntime(vehicle, id) end
    spec.starterTest = test
    if not spec.effectRuntime[id] and resolveRuntimeEffect(vehicle, id) then
        activateEffectRuntime(vehicle, id, M.EffectRegistry[id].handler)
    end
end

function cranking.playPowerRefusal(vehicle, manual)
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.depletedStarterPlayed then return end
    if (spec.batteryTerminalsDisconnected or spec.electricalLabOverrides)
        and ADS_Electrical.areBatteryTerminalsDisconnected(vehicle) then return end
    if spec.consumables and (not spec.consumables.battery or spec.consumables.battery.installed == false) then return end
    if spec.batterySoc >= ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD then
        playBreakdownSound(vehicle, "vehicle.starterSolenoidClick")
        return
    end
    if not manual or (vehicle.isUnderService and vehicle:isUnderService()) then return end
    spec.depletedStarterPlayed = true
    playBreakdownSound(vehicle, "vehicle.starterDepleted")
end

-- A remote driver may have predicted a loop from an older supply reading.
-- Clear that prediction without recording wear or relaying an engagement.
function M.rejectUnpoweredStarterRequest(vehicle, effectId)
    if not M.isCrankPowerBlocked(vehicle) then return false end
    ADS_EffectSyncEvent.send(vehicle, effectId, "IDLE", 0, 0, 0)
    if M.beginStarterAttempt(vehicle, true) then cranking.playPowerRefusal(vehicle, true) end
    return true
end

-- DEAD_BATTERY can veto getCanMotorRun before startMotor is called. Handle
-- that input on the server too, without consuming an attempt or drawing current.
function M.onDepletedStarterInput(vehicle)
    if not vehicle.isServer then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec or spec.depletedStarterPlayed or not spec.batterySoc
        or spec.batterySoc >= ADS_Config.ELECTRICAL.DEAD_CHARGE_THRESHOLD then return end
    if vehicle:getIsMotorStarted() or (vehicle.getMotorState and vehicle:getMotorState() == MotorState.STARTING) then return end
    if M.isCrankPowerBlocked(vehicle) then cranking.playPowerRefusal(vehicle, true) end
end

function M.resetStarterAttempt(vehicle, releasedBy)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return
    end
    spec.starterAttemptInProgress = false
    spec.starterStalled = nil
    spec.depletedStarterPlayed = nil
    M.cancelStarterCranking(vehicle, "ENGINE_HARD_START_MODIFIER", false, releasedBy)
    M.cancelStarterCranking(vehicle, "ENGINE_FAILURE", false, releasedBy)
end

function M.beginStarterAttempt(vehicle, isManual)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then
        return false
    end

    local nowMs = getStarterAttemptTimeMs()
    if isManual == true then
        if spec.starterAttemptInProgress == true then
            return false
        end
        spec.starterAttemptInProgress = true
    elseif nowMs < math.max(tonumber(spec.starterAttemptNextAllowedTimeMs) or 0, 0) then
        return false
    end

    local retryIntervalMs = math.max(
        tonumber(ADS_Config.COMPONENTS.STARTER_AUTOMATIC_RETRY_INTERVAL_MS) or 1000,
        0
    )
    spec.starterAttemptNextAllowedTimeMs = nowMs + retryIntervalMs
    return true
end

function M.syncIgnitionLockInput(vehicle, isActiveForInputIgnoreSelection)
    if vehicle == nil or vehicle.isClient ~= true then
        return false
    end

    local spec = vehicle.spec_AdvancedDamageSystem
    if spec == nil or not ADS_Utils.isLocalVehicleDriver(vehicle) then
        return false
    end

    local isActiveForInput = false
    if isActiveForInputIgnoreSelection ~= nil then
        isActiveForInput = isActiveForInputIgnoreSelection == true
    elseif vehicle.getIsActiveForInput ~= nil then
        isActiveForInput = vehicle:getIsActiveForInput(true) == true
    elseif g_currentMission ~= nil then
        isActiveForInput = g_currentMission.controlledVehicle == vehicle
    end

    local isAIActive = vehicle.getIsAIActive ~= nil and vehicle:getIsAIActive() == true
    local isExcluded = vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded() == true
    local lockAvailable = g_ignitionLockManager ~= nil
        and g_ignitionLockManager.getIsAvailable ~= nil
        and g_ignitionLockManager:getIsAvailable() == true
        and IgnitionLockState ~= nil
        and IgnitionLockState.START ~= nil
    local canUseLock = isActiveForInput and not isAIActive and not isExcluded and lockAvailable
    local isStartPosition = canUseLock
        and g_ignitionLockManager.getState ~= nil
        and g_ignitionLockManager:getState() == IgnitionLockState.START

    if isStartPosition then
        local wasHeld = spec.startButtonHeld == true
        if not wasHeld and vehicle.isServer and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(vehicle)
        end
        local prevDown = spec.startButtonDown
        local prevHeld = spec.startButtonHeld
        local prevUp = spec.startButtonUp

        spec.ignitionLockStartHeld = true
        spec.startButtonDown = not wasHeld
        spec.startButtonHeld = true
        spec.startButtonUp = false
        if not wasHeld then M.onDepletedStarterInput(vehicle) end

        if prevDown ~= spec.startButtonDown or prevHeld ~= spec.startButtonHeld or prevUp ~= spec.startButtonUp then
            if ADS_StartButtonEvent ~= nil and ADS_StartButtonEvent.send ~= nil then
                ADS_StartButtonEvent.send(vehicle, spec.startButtonDown, spec.startButtonHeld, spec.startButtonUp)
            end
        end
        return true
    end

    if spec.ignitionLockStartHeld == true or spec.ignitionLockStartTriggered == true then
        local wasLockHeld = spec.ignitionLockStartHeld == true
        spec.ignitionLockStartHeld = false
        spec.ignitionLockStartTriggered = false

        if wasLockHeld then
            local wasHeld = spec.startButtonHeld == true
            local prevDown = spec.startButtonDown
            local prevHeld = spec.startButtonHeld
            local prevUp = spec.startButtonUp

            spec.startButtonDown = false
            spec.startButtonHeld = false
            spec.startButtonUp = canUseLock and wasHeld
            M.resetStarterAttempt(vehicle)

            if prevDown ~= spec.startButtonDown or prevHeld ~= spec.startButtonHeld or prevUp ~= spec.startButtonUp then
                if ADS_StartButtonEvent ~= nil and ADS_StartButtonEvent.send ~= nil then
                    ADS_StartButtonEvent.send(vehicle, spec.startButtonDown, spec.startButtonHeld, spec.startButtonUp)
                end
            end
        end
    end

    return false
end

function ADS_VehiclePerformance.onStartButtonAction(self, actionName, inputValue, callbackState, isAnalog, isMouse, deviceCategory, binding)
    local spec = self ~= nil and self.spec_AdvancedDamageSystem or nil
    if spec == nil or not ADS_Utils.isLocalVehicleDriver(self) then
        return
    end

    local value = tonumber(inputValue) or 0
    local isPressed = binding ~= nil and binding.isPressed == true
    local currentlyHeld = isPressed or value > 0.5
    local wasHeld = spec.startButtonHeld == true
    if currentlyHeld and not wasHeld and self.isServer and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(self)
    end

    local _prevStartButtonDown = spec.startButtonDown
    local _prevStartButtonUp = spec.startButtonUp
    local _prevStartButtonHeld = spec.startButtonHeld

    spec.startButtonDown = currentlyHeld and not wasHeld
    spec.startButtonUp = not currentlyHeld and wasHeld
    spec.startButtonHeld = currentlyHeld
    if not currentlyHeld then
        M.resetStarterAttempt(self)
    end

    if _prevStartButtonDown ~= spec.startButtonDown or _prevStartButtonUp ~= spec.startButtonUp or _prevStartButtonHeld ~= spec.startButtonHeld then
        ADS_StartButtonEvent.send(self, spec.startButtonDown, spec.startButtonHeld, spec.startButtonUp)
    end

    if spec.startButtonDown then
        M.onDepletedStarterInput(self)
        local automaticMotorStartEnabled = g_currentMission ~= nil
            and g_currentMission.missionInfo ~= nil
            and g_currentMission.missionInfo.automaticMotorStartEnabled == true

        if not automaticMotorStartEnabled then
            if actionName == InputAction.TOGGLE_MOTOR_STATE then
                Motorized.actionEventToggleMotorState(self, actionName, inputValue, callbackState, isAnalog)
            elseif actionName == InputAction.MOTOR_STATE_ON then
                Motorized.actionEventSetMotorStateOn(self, actionName, inputValue, callbackState, isAnalog)
            end
        end
    end
end

-- Diagnostic trace (ads_starterTrace): AdvancedDamageSystem.starterTrace is
-- nil (off), true (every vehicle) or one vehicle. Server side only.
function M.isStarterTraced(vehicle)
    local target = AdvancedDamageSystem ~= nil and AdvancedDamageSystem.starterTrace or nil
    return vehicle ~= nil and target ~= nil and (target == true or target == vehicle)
end

function M.traceStarter(vehicle, withStack, text, ...)
    if not M.isStarterTraced(vehicle) then
        return
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local starter = spec ~= nil and spec.components ~= nil and spec.components.starterMotor or nil
    local nowMs = g_currentMission ~= nil and tonumber(g_currentMission.time) or 0
    local name = vehicle.getFullName ~= nil and vehicle:getFullName() or tostring(vehicle)
    print(string.format("ADS starter [%.0f ms] %s | starter %.5f | %s", nowMs, tostring(name),
        starter ~= nil and (tonumber(starter.resource) or 0) or -1, string.format(text, ...)))
    if withStack and debug ~= nil and debug.traceback ~= nil then
        print(debug.traceback("ADS starter caller", 3))
    end
end

function M.getDismantledComponentWarning(vehicle)
    if vehicle == nil or (vehicle.getIsADSExcluded ~= nil and vehicle:getIsADSExcluded()) then
        return nil
    end
    local missingComponent = ADS_Components ~= nil and ADS_Components.getFirstDismantledComponent ~= nil
        and ADS_Components.getFirstDismantledComponent(vehicle, true) or nil
    if missingComponent == nil then
        return nil
    end
    local definition = ADS_Components.getComponentDefinition(missingComponent)
    local componentName = definition ~= nil and g_i18n ~= nil and g_i18n:getText(definition.name) or missingComponent
    if g_i18n ~= nil then
        return string.format(g_i18n:getText("ads_engine_start_missing_component"), componentName)
    end
    return componentName
end

function cranking.refreshColdMarker(vehicle, spec)
    local cold = M.ConditionRegistry.COLD_ENGINE.state.calculateProgress(vehicle) > 0
    if cold == (spec.activeBreakdowns.COLD_ENGINE ~= nil) then return false end
    M.syncRuntimeStates(vehicle, 0, true)
    return true
end

function M.requestDirectMotorStart(vehicle, spec)
    if not usesAuthoritativeCrankPower(vehicle, spec) then return false end
    if not vehicle.isServer then
        if M.beginStarterAttempt(vehicle, spec.startButtonHeld == true) then
            MotorStateEvent.sendEvent(vehicle, MotorState.STARTING, false)
        end
        return true
    end

    -- Only a controlled diesel can replace this state change with a held
    -- starter request. Powered attachments and workers keep their own controls.
    if not vehicle.getIsControlled or not vehicle:getIsControlled() or M.isAutomatedDriver(vehicle)
        or not ADS_Electrical.getCrankSupply or spec.starterTest then return false end
    local hard = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
    if spec.physicalStarterReleased or (hard and hard.dieselRequest and hard.status ~= "IDLE") then return true end

    local request, diesel = ADS_DieselStart.getCrankRequest(vehicle, spec)
    if not diesel then return false end
    -- The parked interval was settled above, possibly before the first
    -- cold-state tick. A fault already requires a crank at any temperature.
    if (not request or request.coldOnly) and cranking.refreshColdMarker(vehicle, spec) then
        request = ADS_DieselStart.getCrankRequest(vehicle, spec)
    end
    if not request and not M.resolveEffect(vehicle, "ENGINE_FAILURE") then return false end

    -- A state packet is not a key press. Do not synthesize a permanently
    -- held key or let repeated requests reroll engagement on the server.
    if spec.startButtonHeld and not spec.starterStalled and not spec.starterAttemptInProgress
        and vehicle.getCanMotorRun and vehicle:getCanMotorRun() then
        vehicle:startMotor(false)
    end
    return true
end

-- Peers decide silent starts and stops themselves on cab entry, exit and AI
-- jobs, and FS never answers a request that matches the server's state. Defer
-- the reply to the next update so it follows every event of the same action.
function M.queueMotorStateConfirmation(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local info = g_currentMission and g_currentMission.missionDynamicInfo
    if spec == nil or not vehicle.isServer or vehicle.getMotorState == nil or not (info and info.isMultiplayer) then
        return
    end
    spec.motorStateConfirmationPending = true
    if vehicle.raiseActive then vehicle:raiseActive() end
end

function M.sendMotorStateConfirmation(vehicle)
    vehicle.spec_AdvancedDamageSystem.motorStateConfirmationPending = nil
    MotorStateEvent.sendEvent(vehicle, vehicle:getMotorState(), false)
end

-- FS25 broadcasts the incoming motor event even if startMotor refuses. For
-- ADS combustion vehicles, let the accepted native start send the confirmation.
-- Mark native confirmations so clients can distinguish them from entering a cab.
function M.installMotorStartEventHook()
    -- A powered attachment can be started from the towing vehicle's cab.
    local function canRequestMotorStart(vehicle, connection)
        if not vehicle:getIsSynchronized() then return false end
        if vehicle.spec_enterable and vehicle:getIsControlled() then
            return ADS_Utils.connectionDrivesVehicle(connection, vehicle)
        end
        local root = vehicle.getRootVehicle and vehicle:getRootVehicle()
        return root ~= nil and root ~= vehicle and ADS_Utils.connectionDrivesVehicle(connection, root)
    end

    if not M.motorStateEventHookInstalled and MotorStateEvent and MotorStateEvent.run then
        MotorStateEvent.run = Utils.overwrittenFunction(MotorStateEvent.run, function(event, superFunc, connection, ...)
            local vehicle = event.vehicle
            if vehicle and vehicle.spec_AdvancedDamageSystem then
                if not connection:getIsServer() then
                    M.queueMotorStateConfirmation(vehicle)
                elseif vehicle:getIsSynchronized() and vehicle:getMotorState() == event.motorState then
                    -- A confirmation must not replay starter or engine sounds.
                    return
                end
            end
            if event.motorState ~= MotorState.STARTING or connection:getIsServer() or not vehicle
                or not vehicle.isServer or not usesAuthoritativeCrankPower(vehicle, vehicle.spec_AdvancedDamageSystem) then
                return superFunc(event, connection, ...)
            end
            if not canRequestMotorStart(vehicle, connection) then return end
            local previous = vehicle:getMotorState()
            if previous ~= MotorState.OFF and previous ~= MotorState.IGNITION then return end
            -- Apply silently, then include the requester in the confirmation
            -- only if the electrical gate and other state hooks accepted it.
            vehicle:setMotorState(MotorState.STARTING, true)
            if vehicle:getMotorState() == MotorState.STARTING then
                MotorStateEvent.sendEvent(vehicle, MotorState.STARTING, false)
            end
        end)
        M.motorStateEventHookInstalled = true
    end
    if M.motorStartEventHookInstalled or MotorSetTurnedOnEvent == nil or MotorSetTurnedOnEvent.run == nil then
        return
    end
    MotorSetTurnedOnEvent.run = Utils.overwrittenFunction(MotorSetTurnedOnEvent.run, function(event, superFunc, connection, ...)
        local vehicle = event.vehicle
        local spec = vehicle and vehicle.spec_AdvancedDamageSystem
        if spec and not connection:getIsServer() then M.queueMotorStateConfirmation(vehicle) end
        if spec == nil or not event.turnedOn or (not vehicle.isServer and not connection:getIsServer()) then
            return superFunc(event, connection, ...)
        end
        if vehicle.isServer and not connection:getIsServer() and usesAuthoritativeCrankPower(vehicle, spec) then
            if canRequestMotorStart(vehicle, connection) then vehicle:startMotor(false) end
            return
        end
        local previous = spec.receivingMotorStart
        spec.receivingMotorStart = true
        local ok, result = pcall(superFunc, event, connection, ...)
        spec.receivingMotorStart = previous
        if not ok then
            error(result, 0)
        end
        return result
    end)
    M.motorStartEventHookInstalled = true
end

function ADS_VehiclePerformance.startMotor(self, superFunc, noEventSend, passed, settled)
    local spec = self.spec_AdvancedDamageSystem
    local capabilities = spec and spec.adsVehicleCapabilities
    if capabilities and capabilities.isElectricVehicle then return superFunc(self, noEventSend) end
    local authoritativeStart = usesAuthoritativeCrankPower(self, spec)
    local serverConfirmedStart = authoritativeStart and not self.isServer and spec.receivingMotorStart == true
    local hasManualStartInput = spec ~= nil and (spec.startButtonHeld == true or spec.startButtonDown == true)
    local cabAutoStart

    local function invokeNativeStartMotor(vehicle, nativeFn, skipEventSend)
        if spec == nil then
            return nativeFn(vehicle, skipEventSend)
        end
        if authoritativeStart and not vehicle.isServer and not serverConfirmedStart then
            if not skipEventSend and M.beginStarterAttempt(vehicle, hasManualStartInput) then
                MotorSetTurnedOnEvent.sendEvent(vehicle, true, false)
            end
            return
        end
        -- Settling an accepted attempt can change the charge before the
        -- native call broadcasts. PASSED already settled before its recheck.
        if not passed and M.isCrankPowerBlocked(vehicle, true) then
            if hasManualStartInput then cranking.playPowerRefusal(vehicle, true) end
            return
        end
        -- Only the server retries auto-start after entry. Preheating can
        -- clear COLD_ENGINE between retries, before the next startMotor call.
        if spec.coldAutoStartDeferred then
            spec.coldAutoStartDeferred = nil
            if not spec.receivingMotorStart then skipEventSend = false end
        end
        -- FS also uses silent starts for AI jobs and unattended power demand.
        -- ADS clients wait for approval, so publish the accepted transition.
        if skipEventSend and vehicle.isServer and (authoritativeStart or cabAutoStart)
            and g_currentMission and g_currentMission.missionDynamicInfo and g_currentMission.missionDynamicInfo.isMultiplayer then
            skipEventSend = false
        end
        spec.allowNativeMotorStartingDepth = math.max(tonumber(spec.allowNativeMotorStartingDepth) or 0, 0) + 1
        local ok, result = pcall(nativeFn, vehicle, skipEventSend)
        spec.allowNativeMotorStartingDepth = math.max((tonumber(spec.allowNativeMotorStartingDepth) or 1) - 1, 0)
        if not ok then
            error(result, 0)
        end
        return result
    end

    -- Native startMotor ignores requests while the motor is STARTING or ON.
    -- AutoDrive repeats its request during STARTING, and Motorized:onAIJobStarted
    -- calls it on a running motor: neither engages the starter.
    if spec ~= nil and not passed and self.getMotorState ~= nil and MotorState ~= nil then
        local motorState = self:getMotorState()
        if motorState == MotorState.STARTING or motorState == MotorState.ON then
            superFunc(self, noEventSend)
            return
        end
    end
    if M.traceStarter ~= nil then
        M.traceStarter(self, false, "startMotor: state=%s passed=%s settled=%s held=%s down=%s",
            tostring(self.getMotorState ~= nil and self:getMotorState() or nil), tostring(passed), tostring(settled),
            tostring(spec ~= nil and spec.startButtonHeld), tostring(spec ~= nil and spec.startButtonDown))
    end

    -- A start request can arrive immediately after sleeping, before the next
    -- runtime-state tick. Reconcile only the cold marker, without advancing wear,
    -- other effect timers, or re-entering an already accepted crank.
    if self.isServer and spec and spec.parkedThermalMs and not passed and not settled
        and not spec.isCranking and not spec.coldAutoStartDeferred and not self:getIsADSExcluded() then
        ADS_Thermal.flushParked(self)
        cranking.refreshColdMarker(self, spec)
    end
    local engineFailure = getEffectState(self, "ENGINE_FAILURE")
    local engineHardStart = getEffectState(self, "ENGINE_HARD_START_MODIFIER")
    -- A wear threshold or late fuel declaration can cross between lifecycle
    -- refreshes. Install the same channel before accepting the first request.
    if engineHardStart and engineHardStart.physical and not spec.effectRuntime[engineHardStart.id] then
        activateEffectRuntime(self, engineHardStart.id, M.EffectRegistry[engineHardStart.id].handler)
        engineHardStart = getEffectState(self, engineHardStart.id)
    end
    local coldOnly = engineHardStart and (engineHardStart.coldOnly or
        (not engineHardStart.physical and engineHardStart.value == 0))
    local automaticMotorStartEnabled = g_currentMission ~= nil
        and g_currentMission.missionInfo ~= nil
        and g_currentMission.missionInfo.automaticMotorStartEnabled == true
    local isAutomaticStartAttempt = automaticMotorStartEnabled and not hasManualStartInput

    if spec == nil then
        superFunc(self, noEventSend)
        return
    end

    if serverConfirmedStart then
        if spec.observedStarter ~= nil then M.cancelStarterCranking(self, spec.observedStarter.id) end
        invokeNativeStartMotor(self, superFunc, true)
        return
    end

    -- Repeated key polls cannot re-engage an overrunning starter or retry
    -- a stalled engine before a fresh press.
    if not passed and (spec.physicalStarterReleased or (spec.starterStalled and hasManualStartInput)) then return end

    if (spec.batteryTerminalsDisconnected or spec.electricalLabOverrides)
        and ADS_Electrical.areBatteryTerminalsDisconnected(self) and not self:getIsADSExcluded() then
        return
    end

    local missingFilter = ADS_Consumables ~= nil and ADS_Consumables.getMissingFieldFilter ~= nil
        and ADS_Consumables.getMissingFieldFilter(self)
    if missingFilter then
        if g_client ~= nil and g_currentMission ~= nil and g_currentMission.controlledVehicle == self
            and (AdvancedDamageSystem.getWarningMessagesEnabled == nil
                or AdvancedDamageSystem.getWarningMessagesEnabled("restriction"))
            and g_i18n ~= nil and (spec.nextMissingFilterWarning == nil or g_time >= spec.nextMissingFilterWarning) then
            local duration = ADS_Config.SERVICE_POINTS.FIELD_FILTER.START_WARNING_MS
            spec.nextMissingFilterWarning = g_time + duration
            local filterName = g_i18n:getText(ADS_Consumables.getFieldFilterNameKey(missingFilter, self))
            ADS_Utils.showWarning(
                string.format(g_i18n:getText("ads_engine_start_missing_filter"), filterName), duration)
        end
        return
    end

    local missingComponentWarning = M.getDismantledComponentWarning(self)
    if missingComponentWarning ~= nil then
        if g_client ~= nil and g_currentMission ~= nil and g_currentMission.controlledVehicle == self
            and (AdvancedDamageSystem.getWarningMessagesEnabled == nil
                or AdvancedDamageSystem.getWarningMessagesEnabled("restriction"))
            and g_i18n ~= nil and (spec.nextMissingComponentWarning == nil or g_time >= spec.nextMissingComponentWarning) then
            local duration = ADS_Config.SERVICE_POINTS ~= nil and ADS_Config.SERVICE_POINTS.FIELD_FILTER ~= nil
                and ADS_Config.SERVICE_POINTS.FIELD_FILTER.START_WARNING_MS or 3500
            spec.nextMissingComponentWarning = g_time + duration
            ADS_Utils.showWarning(missingComponentWarning, duration)
        end
        return
    end

    -- Hired worker, Courseplay or AutoDrive. AutoDrive has no AIJob, so
    -- getIsAIActive() alone misses it, yet it calls startMotor() every frame
    -- until the motor state is ON (DrivePathModule, SpecialDrivingModule).
    local isAutomationStart = not hasManualStartInput and M.isAutomatedDriver(self)

    -- Enterable sets isControlled before Motorized requests a silent start on
    -- every peer. A sleeping replica may still lack the server's cold marker.
    -- Only the server retries on subsequent ticks, including after preheating.
    cabAutoStart = automaticMotorStartEnabled and noEventSend == true and not passed
        and not spec.receivingMotorStart and not isAutomationStart
        and self.getIsControlled ~= nil and self:getIsControlled() and not self:getIsADSExcluded()
    if cabAutoStart and not self.isServer then return end

    if passed and self.isServer and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        AdvancedDamageSystem.flushInactiveSimulation(self)
    end

    -- Check the live combined supply before random starter faults, including
    -- automation and a previously approved crank whose cable may now be gone.
    -- PASSED has already met the speed requirement. Keep the existing
    -- supply check for a disconnected donor, without rolling back ignition
    -- just because the last half-second of the catch spent more charge.
    local caught = passed and engineHardStart and engineHardStart.extraData.status == "PASSED"
    local directStart = not caught and (passed or isAutomationStart or (engineHardStart == nil and engineFailure == nil))
    if not spec.physicalStarterReleased and M.isCrankPowerBlocked(self, directStart) then
        M.cancelStarterCranking(self, "ENGINE_HARD_START_MODIFIER", true)
        M.cancelStarterCranking(self, "ENGINE_FAILURE")
        if not passed and not isAutomationStart and M.beginStarterAttempt(self, hasManualStartInput) then
            cranking.playPowerRefusal(self, hasManualStartInput)
        end
        return
    end

    -- Starter faults (no engagement, dead starter, hard start) never stop an
    -- automation start: one attempt, then the native start. The player keeps them.
    local starterFullFailure = M.resolveEffect(self, "STARTER_FULL_FAILURE_EFFECT")
    if starterFullFailure ~= nil and starterFullFailure.value == true and not isAutomationStart and not spec.physicalStarterReleased then
        local hardStartRuntime = M.getEffectRuntime(self, "ENGINE_HARD_START_MODIFIER")
        if self.isServer and hardStartRuntime and hardStartRuntime.drive then
            hardStartRuntime.drive.result = "POWER LOSS"
        end
        M.cancelStarterCranking(self, "ENGINE_HARD_START_MODIFIER", true)
        spec.isCranking = false
        -- A dead starter plays one burst of solenoid clicks per key press, no more
        -- often than the automatic retry interval while auto-start keeps asking.
        -- A client's refused request never reaches the server, so it plays locally.
        if M.beginStarterAttempt(self, hasManualStartInput) then
            if self.isServer then
                playBreakdownSound(self, "vehicle.starterSolenoidClick")
            elseif ADS_Audio ~= nil then
                ADS_Audio.play(self, "vehicle.starterSolenoidClick")
            end
        end
        syncStarterCrankingSample(self)
        return
    end

    -- MotorSetTurnedOnEvent can beat the cold marker removal or reach a
    -- spectator who joined between PASSED and the native start. Never send
    -- a new crank request for that start.
    local confirmedStart = spec.receivingMotorStart == true and not self.isServer and noEventSend == true
        and engineHardStart ~= nil and engineFailure == nil
        and (coldOnly or (engineHardStart.extraData.status == "IDLE"
            and not ADS_Utils.isLocalVehicleDriver(self)))
    if passed and self.isServer and engineFailure then
        M.cancelStarterCranking(self, "ENGINE_HARD_START_MODIFIER", true)
        return
    end
    if passed or confirmedStart then
        if spec.observedStarter ~= nil then
            M.cancelStarterCranking(self, spec.observedStarter.id)
        end
        if not passed and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(self)
        end
        invokeNativeStartMotor(self, superFunc, noEventSend)
        return
    end

    -- Automatic start repeats the request every frame while the engine is off.
    -- Attempts refused by the blocking effects below never engage the starter,
    -- so they must not be recorded as starter attempts and accumulate wear.
    -- Automation never holds the key: it bypasses the hard start below, and a
    -- failed engine stops it through disableAi, so its requests are refused
    -- here in both automatic-start modes instead of cranking every second.
    local isBlockedAutomaticAttempt
    if isAutomationStart then
        isBlockedAutomaticAttempt = engineFailure ~= nil
    else
        isBlockedAutomaticAttempt = isAutomaticStartAttempt
            and (engineFailure ~= nil or engineHardStart ~= nil)
    end

    if isBlockedAutomaticAttempt then
        if self.isServer and coldOnly then
            spec.coldAutoStartDeferred = true
        end
        return
    end

    local schedule = spec.adsUpdateSchedule
    if not settled and self.isServer and schedule ~= nil and schedule.slow and not schedule.updating
        and not self:getIsADSExcluded() and AdvancedDamageSystem.flushInactiveSimulation ~= nil then
        -- Tab can repeat an automatic request which ADS refuses before the
        -- starter engages. Keep the mode until the recheck accepts an attempt:
        -- passive wear can create a blocking effect during settlement.
        AdvancedDamageSystem.flushInactiveSimulation(self, true)
        return M.startMotor(self, superFunc, noEventSend, passed, true)
    end

    local engagementFailure = not isAutomationStart
        and M.resolveEffect(self, "STARTER_ENGAGEMENT_FAILURE_EFFECT") or nil
    if engagementFailure ~= nil then
        if not self.isServer then
            if M.beginStarterAttempt(self, hasManualStartInput) then
                ADS_EffectSyncEvent.send(self, "STARTER_ENGAGEMENT_FAILURE_EFFECT", "ATTEMPT", 0, 0, 0)
            end
            return
        end

        if not M.beginStarterAttempt(self, hasManualStartInput) then
            return
        end
        if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(self)
        end
        ADS_Factors.recordEvent(self, "starterAttempt", 1)
        if M.traceStarter ~= nil then
            M.traceStarter(self, true, "ATTEMPT RECORDED: automation=%s autoStart=%s manual=%s",
                tostring(isAutomationStart), tostring(isAutomaticStartAttempt), tostring(hasManualStartInput))
        end
        if math.random() < math.clamp(tonumber(engagementFailure.value) or 0, 0, 1) then
            -- Reuse the same roll and the cause that set the failure chance.
            -- Low voltage chatters. A damaged motor briefly strains and cuts out.
            local roll = math.random()
            local soundId = "vehicle.starterGrind"
            if roll < M.STARTER_ENGAGEMENT_FAILURE_CLICK_SHARE then
                local cause = engagementFailure.contributions and engagementFailure.contributions[engagementFailure.winnerContributionIndex]
                soundId = cause and cause.source and cause.source.breakdownId == "STARTER_MOTOR_FAILURE"
                    and "vehicle.starterStall" or "vehicle.starterSolenoidClick"
            elseif roll < M.STARTER_ENGAGEMENT_FAILURE_CLICK_SHARE + M.STARTER_ENGAGEMENT_FAILURE_FREE_SPIN_SHARE then
                soundId = "vehicle.starterFreeSpin"
            end
            playBreakdownSound(self, soundId)
            if M.traceStarter ~= nil then
                M.traceStarter(self, false, "engagement FAILED (%s), chance %.2f: motor not started",
                    soundId, math.clamp(tonumber(engagementFailure.value) or 0, 0, 1))
            end
            return
        end
        if M.traceStarter ~= nil then
            M.traceStarter(self, false, "engagement ok, chance of failure %.2f",
                math.clamp(tonumber(engagementFailure.value) or 0, 0, 1))
        end
    elseif self.isServer and M.beginStarterAttempt(self, hasManualStartInput) then
        if AdvancedDamageSystem.flushInactiveSimulation ~= nil then
            AdvancedDamageSystem.flushInactiveSimulation(self)
        end
        ADS_Factors.recordEvent(self, "starterAttempt", 1)
        if M.traceStarter ~= nil then
            M.traceStarter(self, true, "ATTEMPT RECORDED: automation=%s autoStart=%s manual=%s",
                tostring(isAutomationStart), tostring(isAutomaticStartAttempt), tostring(hasManualStartInput))
        end
    end

    if engineFailure == nil and engineHardStart == nil then
        invokeNativeStartMotor(self, superFunc, noEventSend)
        return
    end

    if isAutomationStart and not engineFailure then
        invokeNativeStartMotor(self, superFunc, noEventSend)
        return
    end

    if engineFailure and not (engineFailure.extraData.starter and engineHardStart and engineHardStart.physical) then
        -- Auto-start keeps polling while the driver holds the key.
        if engineFailure.extraData.starter and engineFailure.extraData.status == "IDLE" then
            engineFailure.extraData.status = 'CRANKING'
            M.syncStarterPitch(self, "ENGINE_FAILURE", engineFailure.extraData, true)
        end
        return
    end

    if engineHardStart and engineHardStart.extraData.status == 'IDLE' then
        if isAutomaticStartAttempt then
            return
        end
        -- A remote driver's diagnosis can lag the actual combination.
        -- Let the server select the owner and check engagement exactly once.
        if engineHardStart.physical then
            engineHardStart.extraData.dieselRequest = engineHardStart.dieselRequest
        end
        if not self.isServer and (coldOnly or engineHardStart.physical) then
            if M.beginStarterAttempt(self, hasManualStartInput) then
                ADS_EffectSyncEvent.send(self, "ENGINE_HARD_START_MODIFIER", "ATTEMPT", 0, 0, 0)
            end
            return
        end
        -- Only cold alone may be cleared by preheat. A fault still has
        -- to turn the shaft even when the heater is fully ready.
        if coldOnly and not engineFailure then
            if spec.glowPlugCycle ~= nil then
                local assist = ADS_GlowPlugs.getStartEfficiency(self, engineHardStart.physical)
                if assist >= 1 then
                    if spec.activeBreakdowns and spec.activeBreakdowns.COLD_ENGINE then
                        self:removeBreakdown("COLD_ENGINE")
                    end
                    -- With auto-start enabled only the server polls the held key.
                    -- Clients skipped the start on entry and need the native event.
                    invokeNativeStartMotor(self, superFunc, noEventSend and not automaticMotorStartEnabled)
                    return
                end
            end
        end
        engineHardStart.extraData.status = 'CRANKING'
        if self.isServer and engineHardStart.physical then
            engineHardStart.extraData.lastDieselTickMs = getStarterAttemptTimeMs()
            if self.raiseActive then self:raiseActive() end
        end
        M.syncStarterPitch(self, "ENGINE_HARD_START_MODIFIER", engineHardStart.extraData, true)
        return
    end
end
end

-- ----------------------------------------------------------
--               GEAR_SHIFT_FAILURE_CHANCE
-- ----------------------------------------------------------

M.GEAR_SHIFT_FAILURE_DEFAULT_DURATION_MS = 1500

M.EffectRegistry.GEAR_SHIFT_FAILURE_CHANCE.handler = {
    getEffectName = function()
        return "GEAR_SHIFT_FAILURE_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying GEAR_SHIFT_FAILURE_CHANCE:", effectData.value)

        local effectName = handler.getEffectName()

        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] == nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = function(v, dt)

                if v:getIsMotorStarted() then
                    local effect = getEffectState(v, "GEAR_SHIFT_FAILURE_CHANCE")
                    if effect and effect.value > 0 and effect.extraData.status == "FAILED" then
                        effect.extraData.timer = effect.extraData.timer + dt
                        local duration = tonumber(effect.extraData.duration) or M.GEAR_SHIFT_FAILURE_DEFAULT_DURATION_MS
                        if effect.extraData.timer > duration then
                            effect.extraData.timer = 0
                            effect.extraData.status = "IDLE"
                        end
                    end
                end
            end
        end
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing GEAR_SHIFT_FAILURE_CHANCE effect.")

        local effectName = handler.getEffectName()
        if vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] ~= nil then
            vehicle.spec_AdvancedDamageSystem.activeFunctions[effectName] = nil
        end
    end
}

shiftAdsGear = function(self, superFunc, up)
    local vehicle = self.vehicle
    if vehicle ~= nil then
        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads ~= nil then
            local effect = getEffectState(vehicle, "GEAR_SHIFT_FAILURE_CHANCE")
            if effect ~= nil and effect.value ~= nil then
                if effect.extraData.status == "FAILED" then return end
                if vehicle.isServer and math.random() < effect.value then
                    effect.extraData.status = "FAILED"
                    ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, 0)
                    if spec_ads and ADS_Audio ~= nil then
                        ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
                    end
                    return
                end
            end
        end
    end
    return superFunc(self, up)
end

if VehicleMotor ~= nil and VehicleMotor.shiftGear ~= nil then
    VehicleMotor.shiftGear = Utils.overwrittenFunction(VehicleMotor.shiftGear, shiftAdsGear)
end

local function selectAdsGear(self, superFunc, gearIndex, activation)
    local vehicle = self.vehicle
    if vehicle ~= nil then
        local spec_ads = vehicle.spec_AdvancedDamageSystem
        if spec_ads ~= nil then
            local effect = getEffectState(vehicle, "GEAR_SHIFT_FAILURE_CHANCE")
            if effect ~= nil and effect.value ~= nil then
                if effect.extraData.status == "FAILED" then return end
                if activation then
                    if vehicle.isServer and math.random() < effect.value then
                        effect.extraData.status = "FAILED"
                        ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, 0)
                        if spec_ads and ADS_Audio ~= nil then
                            ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
                        end
                        return
                    end
                end
            end
        end
    end
    return superFunc(self, gearIndex, activation)
end

if VehicleMotor ~= nil and VehicleMotor.selectGear ~= nil then
    VehicleMotor.selectGear = Utils.overwrittenFunction(VehicleMotor.selectGear, selectAdsGear)
end

-- Called once when an automatic shift has just started (gear = 0, target
-- pending). A failed shift keeps the gear out for `duration` ms.
rollAdsGearShiftFailure = function(self)
    local vehicle = self.vehicle
    if vehicle == nil then
        return
    end
    local spec_ads = vehicle.spec_AdvancedDamageSystem
    if spec_ads == nil then
        return
    end
    local effect = getEffectState(vehicle, "GEAR_SHIFT_FAILURE_CHANCE")
    if effect == nil or effect.value == nil then
        return
    end
    if vehicle.isServer and math.random() < effect.value then
        local duration = tonumber(effect.extraData.duration) or M.GEAR_SHIFT_FAILURE_DEFAULT_DURATION_MS
        effect.extraData.status = "FAILED"
        effect.extraData.timer = 0

        self.gearChangeTimer = duration
        self.autoGearChangeTimer = duration

        ADS_EffectSyncEvent.send(vehicle, "GEAR_SHIFT_FAILURE_CHANCE", "FAILED", 0, 0, duration)

        if ADS_Audio ~= nil then
            ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
        end
    end
    if effect.value >= 1.0 then
        self.targetGear = self.previousGear
    end
end

local function updateAdsGearFailure(self, superFunc, acceleratorPedal, brakePedal, dt)
    local wasShifting = (self.gear == 0 and self.gearChangeTimer > 0)
    local adjAcceleratorPedal, adjBrakePedal = superFunc(self, acceleratorPedal, brakePedal, dt)
    local isShifting = (self.gear == 0 and self.gearChangeTimer > 0)

    if isShifting and not wasShifting then
        rollAdsGearShiftFailure(self)
    end

    return adjAcceleratorPedal, adjBrakePedal
end

if VehicleMotor ~= nil and VehicleMotor.updateGear ~= nil then
    VehicleMotor.updateGear = Utils.overwrittenFunction(VehicleMotor.updateGear, updateAdsGearFailure)
end

-- ----------------------------------------------------------
--                 GEAR_REJECTION_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.GEAR_REJECTION_CHANCE.handler = {
    getEffectName = function() return "GEAR_REJECTION_CHANCE" end,
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying GEAR_REJECTION_CHANCE effect")
        local effectName = handler.getEffectName()
        local activeFunc = function(v, dt)
            if v:getIsMotorStarted() then
                local effect = getEffectState(v, "GEAR_REJECTION_CHANCE")
                if effect and effect.value > 0 then
                    local motor = v:getMotor()
                    if effect.extraData.status == 'REJECTED' then
                        motor.targetGear = 0
                        effect.extraData.timer = effect.extraData.timer + dt
                        if effect.extraData.timer >= effect.extraData.duration then
                            effect.extraData.status = 'IDLE'
                            if ADS_Audio ~= nil then
                                ADS_Audio.playRandom(vehicle, "vehicle.transmission.shiftFailed")
                            end
                        end

                    elseif v.isServer and v:getMotorLoadPercentage() > 0.8 and effect.extraData.status == 'IDLE' then
                        if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                            effect.extraData.status = 'REJECTED'
                            effect.extraData.timer = 0
                            if motor and motor.setGear then
                                motor:setGear(0, false)

                                ADS_EffectSyncEvent.send(v, "GEAR_REJECTION_CHANCE", "REJECTED", 0)

                                if ADS_Audio ~= nil then
                                    ADS_Audio.play(v, "vehicle.gearDisengage1")
                                end
                                if AdvancedDamageSystem.getWarningMessagesEnabled("fault") and v:getIsActiveForInput(true) then
                                    ADS_Utils.showWarningKey("ads_breakdowns_gear_disengage_message", 3000)
                                end
                            end
                        end
                    end
                end
            end
        end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing GEAR_REJECTION_CHANCE effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                 LIGHTS_FLICKER_CHANCE
-- ----------------------------------------------------------

M.EffectRegistry.LIGHTS_FLICKER_CHANCE.handler = {
    getEffectName = function()
        return "LIGHTS_FLICKER_CHANCE"
    end,

    apply = function(vehicle, effectData, handler)
        log_dbg("Applying LIGHTS_FLICKER_CHANCE effect")

        local effectName = handler.getEffectName()

        local activeFunc = function(v, dt)
                if not canControlLights(v) then return end
                if v:getIsMotorStarted() then
                    local effect = getEffectState(v, "LIGHTS_FLICKER_CHANCE")
                    if effect and effect.value > 0 then
                        if effect.extraData.status == 'FLICKING' and effect.extraData.timer < effect.extraData.duration then
                            effect.extraData.timer = effect.extraData.timer + dt
                            local maxMask = v.spec_lights.maxLightStateMask
                            local randomMask = math.random(0, maxMask)
                            v:setLightsTypesMask(randomMask, true, true)

                        elseif effect.extraData.status == 'FLICKING' and effect.extraData.timer > effect.extraData.duration then
                            effect.extraData.status = 'IDLE'
                            effect.extraData.timer = 0
                            v:setLightsTypesMask(effect.extraData.maskBackup, true, true)

                        elseif v.isServer and effect.extraData.status == 'IDLE' then
                            if math.random() < ADS_Utils.getChancePerFrameFromMeanTime(dt, effect.value) then
                                effect.extraData.maskBackup = v:getLightsTypesMask()
                                if effect.extraData.maskBackup == 0 then return end
                                effect.extraData.status = 'FLICKING'

                                ADS_EffectSyncEvent.send(v, "LIGHTS_FLICKER_CHANCE", "FLICKING", 0, effect.extraData.maskBackup)

                            end
                        end
                    end
                end
            end
        addFuncToActive(vehicle, effectName, activeFunc)
    end,

    remove = function(vehicle, handler)
        log_dbg("Removing LIGHTS_FLICKER_CHANCE effect")
        removeFuncFromActive(vehicle, handler.getEffectName())
    end
}

-- ----------------------------------------------------------
--                      EMPTY_EFFECT
-- ----------------------------------------------------------

M.EffectRegistry.EMPTY_EFFECT.handler = {
    apply = function(vehicle, effectData, handler)
        log_dbg("Applying EMPTY_EFFECT effect")
    end,
    remove = function(vehicle, handler)
        log_dbg("Removing EMPTY_EFFECT effect.")
    end
}

-- ----------------------------------------------------------
--                   MOTOR AVAILABILITY
-- ----------------------------------------------------------

function ADS_VehiclePerformance.getCanMotorRun(self, superFunc)
    local spec = self.spec_AdvancedDamageSystem
    if spec == nil or self:getIsADSExcluded() then
        return superFunc(self)
    end

    local engineFailure = M.resolveEffect(self, "ENGINE_FAILURE")
    if engineFailure ~= nil then
        if engineFailure.metadata ~= nil and engineFailure.metadata.starter then
            return superFunc(self)
        else
            return false
        end
    elseif ADS_Components ~= nil and ADS_Components.hasDismantledComponent ~= nil
        and ADS_Components.hasDismantledComponent(self, true) then
        return false
    elseif self:isUnderService() then
        if AdvancedDamageSystem.getWarningMessagesEnabled("restriction") and self:getIsActiveForInput(true) then
            ADS_Utils.showWarning(g_i18n:getText(self:getCurrentStatus()) .. " " .. g_i18n:getText("ads_breakdown_at_progress_message", 100))
        end
        return false
    end
    return superFunc(self)
end

function ADS_VehiclePerformance.getMotorNotAllowedWarning(self, superFunc)
    local spec = self.spec_AdvancedDamageSystem
    if spec ~= nil and not self:getIsADSExcluded() then
        local warning = M.getDismantledComponentWarning(self)
        if warning ~= nil then
            return warning
        end
    end
    return superFunc(self)
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

local VALIDATION_SETS = {
    AGGREGATIONS = {
        [M.EFFECT_AGGREGATIONS.SUM] = true,
        [M.EFFECT_AGGREGATIONS.MULTIPLY] = true,
        [M.EFFECT_AGGREGATIONS.MINIMUM] = true,
        [M.EFFECT_AGGREGATIONS.MAXIMUM] = true,
        [M.EFFECT_AGGREGATIONS.BOOLEAN_OR] = true
    },
    EFFECT_KINDS = {
        [M.EFFECT_KINDS.VALUE] = true,
        [M.EFFECT_KINDS.BEHAVIOR] = true,
        [M.EFFECT_KINDS.VALUE_AND_BEHAVIOR] = true
    },
    DELIVERIES = {
        [M.EFFECT_DELIVERY.VALUE] = true,
        [M.EFFECT_DELIVERY.HANDLER] = true,
        [M.EFFECT_DELIVERY.VALUE_AND_HANDLER] = true
    },
    VALUE_MODES = {
        [M.EFFECT_VALUE_MODES.ADDITIVE_SCALE] = true,
        [M.EFFECT_VALUE_MODES.DIRECT_SCALE] = true,
        [M.EFFECT_VALUE_MODES.BOOLEAN] = true,
        [M.EFFECT_VALUE_MODES.NUMBER] = true
    }
}

local function logRegistryValidation(level, message, ...)
    print(string.format(
        "[ADS_VEHICLE_PERFORMANCE] Registry %s: %s",
        level,
        string.format(message, ...)
    ))
end

local function validateProgressField(conditionId, ownerName, fieldName, value)
    if value == nil then
        return true
    end
    local numericValue = tonumber(value)
    if numericValue == nil or numericValue < 0 or numericValue > 1 then
        logRegistryValidation(
            "error",
            "%s '%s' has invalid %s '%s'",
            ownerName,
            conditionId,
            fieldName,
            tostring(value)
        )
        return false
    end
    return true
end

function M.validateRegistries()
    if M._registryValidationCompleted == true then
        return M._registriesValid == true
    end

    local errorCount = 0
    local warningCount = 0
    local function errorMessage(message, ...)
        errorCount = errorCount + 1
        logRegistryValidation("error", message, ...)
    end
    local function warningMessage(message, ...)
        warningCount = warningCount + 1
        logRegistryValidation("warning", message, ...)
    end

    local usedRegistryIds = {}
    local function validateRegistryId(registryName, entryName, definition)
        local registryId = definition.registryId
        if type(registryId) ~= "number" or registryId ~= math.floor(registryId) or registryId <= 0 then
            errorMessage("%s '%s' has invalid short ID '%s'", registryName, entryName, tostring(registryId))
            return
        end

        local previousOwner = usedRegistryIds[registryId]
        if previousOwner ~= nil then
            errorMessage(
                "%s '%s' reuses short ID %d already assigned to %s",
                registryName,
                entryName,
                registryId,
                previousOwner
            )
            return
        end
        usedRegistryIds[registryId] = string.format("%s '%s'", registryName, entryName)
    end

    for effectId, effectRule in pairs(M.EffectRegistry) do
        validateRegistryId("effect", effectId, effectRule)
        if not VALIDATION_SETS.AGGREGATIONS[effectRule.aggregation] then
            errorMessage("effect '%s' has unknown aggregation '%s'", effectId, tostring(effectRule.aggregation))
        end
        if not VALIDATION_SETS.DELIVERIES[effectRule.delivery] then
            errorMessage("effect '%s' has unknown delivery '%s'", effectId, tostring(effectRule.delivery))
        end
        if not VALIDATION_SETS.EFFECT_KINDS[effectRule.kind] then
            errorMessage("effect '%s' has unknown kind '%s'", effectId, tostring(effectRule.kind))
        end
        if not VALIDATION_SETS.VALUE_MODES[effectRule.valueMode] then
            errorMessage("effect '%s' has unknown valueMode '%s'", effectId, tostring(effectRule.valueMode))
        end

        local bounds = effectRule.valueBounds
        local minimumValue = type(bounds) == "table" and tonumber(bounds.min) or nil
        local maximumValue = type(bounds) == "table" and tonumber(bounds.max) or nil
        if minimumValue == nil or maximumValue == nil or minimumValue > maximumValue then
            errorMessage("effect '%s' has invalid valueBounds", effectId)
        end
        if type(effectRule.runtimeDefaults) ~= "table" then
            errorMessage("effect '%s' has invalid runtimeDefaults", effectId)
        end

        local requiresHandler = effectRule.delivery == M.EFFECT_DELIVERY.HANDLER
            or effectRule.delivery == M.EFFECT_DELIVERY.VALUE_AND_HANDLER
        local isBehaviorEffect = effectRule.kind == M.EFFECT_KINDS.BEHAVIOR
            or effectRule.kind == M.EFFECT_KINDS.VALUE_AND_BEHAVIOR
        if requiresHandler ~= isBehaviorEffect then
            errorMessage("effect '%s' has incompatible kind and delivery", effectId)
        end
        if requiresHandler and (type(effectRule.handler) ~= "table"
                or type(effectRule.handler.apply) ~= "function"
                or type(effectRule.handler.remove) ~= "function") then
            errorMessage("effect '%s' requires apply/remove handler functions", effectId)
        end
    end

    local electricalConsumers = ADS_Config.ELECTRICAL ~= nil and ADS_Config.ELECTRICAL.CONSUMERS or {}
    for consumerId, consumer in pairs(electricalConsumers) do
        if type(consumer) ~= "table" then
            errorMessage("electrical consumer '%s' must define a table", tostring(consumerId))
        else
            local validVoltages = true
            for _, fieldName in ipairs({ "failV", "degradeV", "recoverV", "circuitOhm" }) do
                local value = tonumber(consumer[fieldName])
                if value == nil or value ~= value or value < 0 or value == math.huge then
                    errorMessage("electrical consumer '%s' has invalid %s", tostring(consumerId), fieldName)
                    validVoltages = false
                end
            end
            if validVoltages and (tonumber(consumer.failV) >= tonumber(consumer.degradeV)
                    or tonumber(consumer.degradeV) > tonumber(consumer.recoverV)) then
                errorMessage("electrical consumer '%s' needs failV < degradeV <= recoverV", tostring(consumerId))
            end
        end
    end

    local componentsById = ADS_Components ~= nil and ADS_Components.COMPONENTS_BY_ID or {}
    for conditionId, definition in pairs(M.ConditionRegistry) do
        validateRegistryId("condition", conditionId, definition)
        if definition.kind ~= M.CONDITION_KINDS.STATE
            and definition.kind ~= M.CONDITION_KINDS.COMPONENT then
            errorMessage("condition '%s' has unknown kind '%s'", conditionId, tostring(definition.kind))
        end
        -- Standalone breakdowns (e.g. CVT_ADDON_MALFUNCTION, legacy fuel/bearing
        -- faults) are intentionally not bound to a component; only reject IDs
        -- that are set but do not resolve.
        if definition.kind == M.CONDITION_KINDS.COMPONENT
            and definition.componentId ~= nil
            and componentsById[definition.componentId] == nil then
            errorMessage(
                "component condition '%s' points to unknown component '%s'",
                conditionId,
                tostring(definition.componentId)
            )
        end
        if definition.kind == M.CONDITION_KINDS.STATE then
            if definition.electricalConsumerId ~= nil
                and electricalConsumers[tostring(definition.electricalConsumerId)] == nil then
                errorMessage(
                    "state condition '%s' targets unknown electrical consumer '%s'",
                    conditionId,
                    tostring(definition.electricalConsumerId)
                )
            end
            if type(definition.state) ~= "table" then
                errorMessage("state condition '%s' must define a state table", conditionId)
            elseif not definition.state.workshopOnly and type(definition.state.checkActivate) ~= "function"
                and type(definition.state.calculateProgress) ~= "function"
                and type(definition.state.getProgress) ~= "function" then
                errorMessage(
                    "state condition '%s' needs state.calculateProgress, getProgress or checkActivate",
                    conditionId
                )
            end
        end

        for effectIndex, effectDefinition in ipairs(definition.effects or {}) do
            local effectRule = M.EffectRegistry[effectDefinition.id]
            local ownerName = string.format("effect %d of condition", effectIndex)
            if effectRule == nil then
                errorMessage("condition '%s' points to unknown effect '%s'", conditionId, tostring(effectDefinition.id))
            end
            if effectDefinition.targetComponent ~= nil
                and componentsById[tostring(effectDefinition.targetComponent)] == nil then
                errorMessage(
                    "condition '%s' effect '%s' targets unknown component '%s'",
                    conditionId,
                    tostring(effectDefinition.id),
                    tostring(effectDefinition.targetComponent)
                )
            end
            if effectDefinition.targetConsumer ~= nil
                and electricalConsumers[tostring(effectDefinition.targetConsumer)] == nil then
                errorMessage(
                    "condition '%s' effect '%s' targets unknown electrical consumer '%s'",
                    conditionId,
                    tostring(effectDefinition.id),
                    tostring(effectDefinition.targetConsumer)
                )
            end
            for _, fieldName in ipairs({ "startProgress", "activationProgress", "metadataProgress" }) do
                if not validateProgressField(conditionId, ownerName, fieldName, effectDefinition[fieldName]) then
                    errorCount = errorCount + 1
                end
            end

            for parameterName, parameter in pairs(effectDefinition.parameters or {}) do
                if type(parameter) == "table" then
                    local minimumParameter = tonumber(parameter.min)
                    local maximumParameter = tonumber(parameter.max)
                    if minimumParameter == nil or maximumParameter == nil then
                        errorMessage(
                            "condition '%s' effect '%s' parameter '%s' must define numeric min/max",
                            conditionId,
                            tostring(effectDefinition.id),
                            parameterName
                        )
                    elseif parameterName == "value" and effectRule ~= nil then
                        local bounds = effectRule.valueBounds
                        if minimumParameter < bounds.min or minimumParameter > bounds.max
                            or maximumParameter < bounds.min or maximumParameter > bounds.max then
                            warningMessage(
                                "condition '%s' effect '%s' value range [%.3f, %.3f] exceeds bounds [%.3f, %.3f] and will be clamped",
                                conditionId,
                                effectDefinition.id,
                                minimumParameter,
                                maximumParameter,
                                bounds.min,
                                bounds.max
                            )
                        end
                    end
                end
            end
        end

        for indicatorIndex, indicator in ipairs(definition.indicators or {}) do
            if not validateProgressField(
                    conditionId,
                    string.format("indicator %d of condition", indicatorIndex),
                    "startProgress",
                    indicator.startProgress
                ) then
                errorCount = errorCount + 1
            end
        end
    end

    for componentId, componentDefinition in pairs(componentsById) do
        for _, failureId in ipairs(componentDefinition.failureModes or {}) do
            local failureDefinition = M.ConditionRegistry[failureId]
            if failureDefinition == nil then
                errorMessage("component '%s' points to unknown failure '%s'", componentId, tostring(failureId))
            elseif failureDefinition.componentId ~= componentId then
                errorMessage(
                    "failure '%s' belongs to '%s', but component '%s' references it",
                    failureId,
                    tostring(failureDefinition.componentId),
                    componentId
                )
            end
        end

        for effectIndex, effectDefinition in ipairs(componentDefinition.wearEffects or {}) do
            local effectRule = M.EffectRegistry[effectDefinition.id]
            local ownerName = string.format("wear effect %d of component", effectIndex)
            if effectRule == nil then
                errorMessage(
                    "component '%s' points to unknown wear effect '%s'",
                    componentId,
                    tostring(effectDefinition.id)
                )
            end
            if effectDefinition.targetComponent ~= nil
                and componentsById[tostring(effectDefinition.targetComponent)] == nil then
                errorMessage(
                    "component '%s' wear effect '%s' targets unknown component '%s'",
                    componentId,
                    tostring(effectDefinition.id),
                    tostring(effectDefinition.targetComponent)
                )
            end
            for _, fieldName in ipairs({ "startProgress", "activationProgress", "metadataProgress" }) do
                if not validateProgressField(componentId, ownerName, fieldName, effectDefinition[fieldName]) then
                    errorCount = errorCount + 1
                end
            end

            for parameterName, parameter in pairs(effectDefinition.parameters or {}) do
                if type(parameter) == "table" then
                    local minimumParameter = tonumber(parameter.min)
                    local maximumParameter = tonumber(parameter.max)
                    if minimumParameter == nil or maximumParameter == nil then
                        errorMessage(
                            "component '%s' wear effect '%s' parameter '%s' must define numeric min/max",
                            componentId,
                            tostring(effectDefinition.id),
                            parameterName
                        )
                    elseif parameterName == "value" and effectRule ~= nil then
                        local bounds = effectRule.valueBounds
                        if minimumParameter < bounds.min or minimumParameter > bounds.max
                            or maximumParameter < bounds.min or maximumParameter > bounds.max then
                            warningMessage(
                                "component '%s' wear effect '%s' value range [%.3f, %.3f] exceeds bounds [%.3f, %.3f] and will be clamped",
                                componentId,
                                effectDefinition.id,
                                minimumParameter,
                                maximumParameter,
                                bounds.min,
                                bounds.max
                            )
                        end
                    end
                end
            end
        end
    end

    M._registryValidationCompleted = true
    M._registriesValid = errorCount == 0
    logRegistryValidation(
        errorCount == 0 and "ok" or "failed",
        "%d errors, %d warnings",
        errorCount,
        warningCount
    )
    return M._registriesValid
end

-- ----------------------------------------------------------
--                 PUBLIC VEHICLE FUNCTIONS
-- ----------------------------------------------------------

function M.registerFunctions(vehicleType)
    M.validateRegistries()
    M.installTransmissionRatioCompatibilityHooks()
    if ADS_Hydraulic ~= nil and ADS_Hydraulic.installMotorHooks ~= nil then
        ADS_Hydraulic.installMotorHooks()
    end
    SpecializationUtil.registerFunction(vehicleType, "updateBreakdownSystems", M.updateBreakdownSystems)
    SpecializationUtil.registerFunction(vehicleType, "reconcileEffectLifecycle", M.reconcileEffectLifecycle)
    SpecializationUtil.registerFunction(vehicleType, "recalculateAndApplyIndicators", M.recalculateAndApplyIndicators)
    SpecializationUtil.registerFunction(vehicleType, "addBreakdown", M.addBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "removeBreakdown", M.removeBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "hasBreakdown", M.hasBreakdown)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownProgress", M.setBreakdownProgress)
    SpecializationUtil.registerFunction(vehicleType, "getActiveBreakdowns", M.getActiveBreakdowns)
    SpecializationUtil.registerFunction(vehicleType, "hasEffect", M.hasEffect)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownVisible", M.setBreakdownVisible)
    SpecializationUtil.registerFunction(vehicleType, "setBreakdownSelectedForRepair", M.setBreakdownSelectedForRepair)
end

-- ----------------------------------------------------------
--                VANILLA FUNCTION OVERRIDES
-- ----------------------------------------------------------

function M.registerOverwrittenFunctions(vehicleType)
    if vehicleType.specializationsByName and vehicleType.specializationsByName.mower then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "processMowerArea", ADS_Mowers.processArea)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getDropArea", ADS_Mowers.getDropArea)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getTurnedOnNotAllowedWarning", M.getMowerNotAllowedWarning)
    end
    M.installMotorStartEventHook()
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setMotorState", setMotorStateWithExhaust)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMotorRpmReal", M.getMotorRpmWithMiss)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanMotorRun", M.getCanMotorRun)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getMotorNotAllowedWarning", M.getMotorNotAllowedWarning)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "startMotor", M.startMotor)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "setLightsTypesMask", M.setLightsTypesMask)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateVehiclePhysics", M.updateVehiclePhysics)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsDischargeNodeActive", M.getIsDischargeNodeActiveOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "updateConsumers", M.updateConsumersOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "controlVehicle", M.controlVehicleOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeTurnedOn", M.getCanBeTurnedOnOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSpeedLimit", M.getSpeedLimitOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "addCutterArea", M.addCutterAreaOverwrite)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getDischargeNodeEmptyFactor", M.getDischargeNodeEmptyFactorOverwrite)
end

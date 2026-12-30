-- ==========================================================
--                  ADVANCED DAMAGE SYSTEM IMPLEMENT
-- ==========================================================
-- Coordinates registration, persistence, network sync, and scheduled
-- simulation for non-motorized implements using ADS_ImplementState
-- and ADS_Factors. A working header shares its combine's or tractor's order,
-- keeps its own component and fluid state, and uses ADS_Headers for cutting.
-- Soil turns and paved contact share one compact, client-played operation sound state.
-- Exclusion, sound, consumables, components, effects, maintenance and inspections use
-- independent revisions per recipient, even when engine flags overlap.
-- Cutter limits stay native here. The powered carrier applies header work
-- restrictions after FS25 has collected the attachment limits.
-- Supported soil and seeding profiles share workshop orders and
-- history and condition-based resale with motorized equipment.
-- A drill consumes only the delivery effects of the front hopper selected by
-- FS25. Seed and fertilizer failures are independent. Native area processing
-- owns field changes and charges each material once at the end of the tick.
-- The active sample interval also bounds the stony ground sampled for seeders.
-- Fastener loosening follows the current calculation of implement factors.
-- Pending first handovers count real use once per server sample, including
-- transport and powered operation without movement.
-- Combined implements process soil and seed areas independently, with shared
-- protections for components used by both operations.
-- Parked tillage implements use the shared roof probe
-- from their own position to determine whether passive wear applies.
-- A cracked frame limits working speed through the native implement speed query.
-- Detachable front loaders run the shared boom grease and component wear on
-- the implement schedule and retain their own component failures. Detached
-- loaders also progress their own workshop orders on this schedule.
-- Active workshop procedures can hold the loader in its current configuration.

if ADS_ImplementState == nil and source ~= nil then
    source((g_currentModDirectory or "") .. "scripts/core/ADS_ImplementState.lua")
end

AdvancedDamageSystemImplement = AdvancedDamageSystemImplement or {}
local M = AdvancedDamageSystemImplement

local SPECIALIZATION_NAME = "AdvancedDamageSystemImplement"
local SAVE_SECTION = ".ADSImplement"
local registeredSavegameSchema
local OPERATION_SOUND_LEVEL_MAX = 15
local HARD_SURFACE_SOUND_OFFSET = 16
local OPERATION_SOUND_STATE_BITS = 5
local SYNC_GROUPS = {"exclusion", "operationSound", "consumables", "components", "effects", "maintenance", "inspection"}

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.OPERATING_MODES = ADS_ImplementState.OPERATING_MODES
M.WEAR_MODES = ADS_ImplementState.WEAR_MODES
M.TILLAGE_DEPTH_MODES = ADS_ImplementState.TILLAGE_DEPTH_MODES
M.TILLAGE_PROFILES = ADS_ImplementState.TILLAGE_PROFILES

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function normalizeBool(value, defaultValue)
    if ADS_Utils ~= nil and ADS_Utils.normalizeBoolValue ~= nil then
        return ADS_Utils.normalizeBoolValue(value, defaultValue)
    end
    if value == nil then
        return defaultValue == true
    end
    return value == true or value == "true"
end

local function setOperationSound(vehicle, spec, cue, level)
    local changedCue = spec.operationSoundCue ~= cue
    if not changedCue and (spec.operationSoundLevel or 0) == level then return end

    if changedCue then
        if spec.operationSoundSample ~= nil then ADS_Audio.stopContinuousOperationSound(spec) end
        spec.operationSoundVariant = nil
    end
    spec.operationSoundCue = cue
    spec.operationSoundLevel = level
    spec.operationSoundUpdateRemaining = nil
    if vehicle.isServer and spec.adsDirtyFlag_operationSound ~= nil then
        spec.adsSyncRevision_operationSound = (spec.adsSyncRevision_operationSound or 0) + 1
        vehicle:raiseDirtyFlags(spec.adsDirtyFlag_operationSound)
    end
end

local function getOperationSoundLevel(intensity, config)
    if not config.SOUND_ENABLED or intensity < config.SOUND_MIN_INTENSITY then return 0 end
    return math.floor(intensity * OPERATION_SOUND_LEVEL_MAX + 0.5)
end

local function resetExcludedImplementState(vehicle, spec)
    ADS_ImplementState.resetHitchContext(spec)
    if ADS_Factors ~= nil and ADS_Factors.resetImplementFrame ~= nil then
        ADS_Factors.resetImplementFrame(vehicle)
    end
    if spec ~= nil then
        setOperationSound(vehicle, spec, nil, 0)
        if spec.baseSeedUsageScale ~= nil and vehicle ~= nil and vehicle.spec_sowingMachine ~= nil then
            vehicle.spec_sowingMachine.seedUsageScale = spec.baseSeedUsageScale
        end
        spec.frontHopperSupply, spec.workerFertilized = nil, nil
        spec.componentDebug = {}
        spec.effectRuntime = {}
        spec.adsWorkAreaSkipState = nil
        spec.adsSowingWorkAreaSkipState = nil
    end
    if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
        ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
    end
end

local function cleanupWorkAreaProxyNodes(spec)
    if spec == nil then
        return
    end
    if type(spec.adsWorkAreaProxyNodes) == "table" then
        for _, key in ipairs({ "start", "width", "height" }) do
            local node = spec.adsWorkAreaProxyNodes[key]
            if node ~= nil and (entityExists == nil or entityExists(node)) and delete ~= nil then
                delete(node)
            end
        end
    end
    spec.adsWorkAreaProxyNodes = nil
    spec.adsWorkAreaProxyTable = nil
end

local function serializeImplementPerformanceState(spec, preservePrecision)
    if spec == nil or ADS_VehiclePerformance == nil then
        return ""
    end
    if ADS_VehiclePerformance.serializeImplementState ~= nil then
        return ADS_VehiclePerformance.serializeImplementState(spec, preservePrecision)
    end
    if ADS_VehiclePerformance.serializeDebugEffects ~= nil then
        return ADS_VehiclePerformance.serializeDebugEffects(spec.debugEffects)
    end
    return ""
end

local function deserializeImplementPerformanceState(vehicle, serialized)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or ADS_VehiclePerformance == nil then
        return
    end
    if ADS_VehiclePerformance.deserializeImplementState ~= nil then
        ADS_VehiclePerformance.deserializeImplementState(vehicle, serialized)
        return
    end
    if ADS_VehiclePerformance.deserializeDebugEffects ~= nil then
        spec.debugEffects = ADS_VehiclePerformance.deserializeDebugEffects(serialized)
        if ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(vehicle)
        end
    end
end

local function resolveImplementEffect(vehicle, effectId)
    if ADS_VehiclePerformance == nil or ADS_VehiclePerformance.resolveEffect == nil then
        return nil
    end
    return ADS_VehiclePerformance.resolveEffect(vehicle, effectId)
end

local function setWorkAreaNodeWorldPos(node, x, y, z)
    if setWorldTranslation ~= nil then
        setWorldTranslation(node, x, y, z)
    elseif setTranslation ~= nil then
        setTranslation(node, x, y, z)
    end
end

local function ensureWorkAreaProxyNodes(spec)
    local nodes = spec.adsWorkAreaProxyNodes
    local valid = nodes ~= nil
        and nodes.start ~= nil and nodes.width ~= nil and nodes.height ~= nil
        and (entityExists == nil or (entityExists(nodes.start) and entityExists(nodes.width) and entityExists(nodes.height)))
    if valid then
        return nodes
    end

    cleanupWorkAreaProxyNodes(spec)
    if createTransformGroup == nil or link == nil or getRootNode == nil then
        return nil
    end

    local rootNode = getRootNode()
    if rootNode == nil or rootNode == 0 then
        return nil
    end

    local function makeNode(name)
        local n = createTransformGroup(name)
        if n == nil or n == 0 then
            return nil
        end
        link(rootNode, n)
        return n
    end

    local startNode = makeNode("ads_wa_start")
    local widthNode = makeNode("ads_wa_width")
    local heightNode = makeNode("ads_wa_height")
    if startNode == nil or widthNode == nil or heightNode == nil then
        spec.adsWorkAreaProxyNodes = { start = startNode, width = widthNode, height = heightNode }
        cleanupWorkAreaProxyNodes(spec)
        return nil
    end

    nodes = {
        start = startNode,
        width = widthNode,
        height = heightNode
    }
    spec.adsWorkAreaProxyNodes = nodes
    return nodes
end

local function getWorkAreaProxyTable(spec, workArea, proxyNodes)
    local proxy = spec.adsWorkAreaProxyTable
    if proxy == nil then
        proxy = {}
        spec.adsWorkAreaProxyTable = proxy
    else
        for k in pairs(proxy) do
            proxy[k] = nil
        end
    end
    for k, v in pairs(workArea) do
        proxy[k] = v
    end
    proxy.start = proxyNodes.start
    proxy.width = proxyNodes.width
    proxy.height = proxyNodes.height
    return proxy
end

-- Reuse the implement's temporary nodes. Preserve the native depth vector
-- and all work area attributes without touching the model or the original area.
function M.headerSegment(self, area, first, last, auxiliary)
    local spec = self.spec_AdvancedDamageSystemImplement
    if auxiliary then
        spec.headerAuxiliaryArea = spec.headerAuxiliaryArea or {}
        spec = spec.headerAuxiliaryArea
    end
    local nodes = ensureWorkAreaProxyNodes(spec)
    if nodes == nil or getWorldTranslation == nil then return nil end
    local x, y, z = getWorldTranslation(area.start)
    local wx, wy, wz = getWorldTranslation(area.width)
    local hx, hy, hz = getWorldTranslation(area.height)
    local dx, dy, dz = wx - x, wy - y, wz - z
    setWorkAreaNodeWorldPos(nodes.start, x + first * dx, y + first * dy, z + first * dz)
    setWorkAreaNodeWorldPos(nodes.width, x + last * dx, y + last * dy, z + last * dz)
    setWorkAreaNodeWorldPos(nodes.height, hx + first * dx, hy + first * dy, hz + first * dz)
    return getWorkAreaProxyTable(spec, area, nodes)
end

local function isImplementEffectsExcluded(vehicle)
    -- Loader effects are handled separately from other implement profiles.
    if vehicle == nil or ADS_ImplementState.isTractorFrontLoader(vehicle) then
        return true
    end
    if vehicle.getIsADSExcluded ~= nil then
        return vehicle:getIsADSExcluded() == true
    end
    if ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil then
        return not ADS_ImplementState.isSupportedImplement(vehicle)
    end
    return vehicle.getIsADSImplementExcluded ~= nil and vehicle:getIsADSImplementExcluded() == true
end

local function hasCombinedWorkAreas(spec)
    local caps = spec and spec.implementCapabilities
    return caps ~= nil and caps.seeding ~= nil and caps.seeding.isCombined == true
end

local function markWorkAreaSkipIdle(spec, isCombinedSowing)
    local runtime = spec.effectRuntime and spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP
    if runtime and spec.adsWorkAreaSkipRuntimeSowing == isCombinedSowing then
        runtime.status, runtime.timer, runtime.stripWidth = "IDLE", 0, 0
        spec.adsWorkAreaSkipRuntimeSowing = nil
    end
end

-- ----------------------------------------------------------
--                     FRONT HOPPER SUPPLY
-- ----------------------------------------------------------

local function isFrontHopper(spec)
    local caps = spec and spec.implementCapabilities
    return caps ~= nil and caps.seeding ~= nil and caps.seeding.isFrontHopper == true
end

-- SowingMachine and Sprayer have already resolved the selected unit, including
-- local-tank priority. A switched-on hopper alone is not evidence of delivery.
local function selectedHopper(drill, source, index)
    if source == nil or source == drill or index ~= 1 or source.isDeleted
        or source.rootVehicle ~= drill.rootVehicle then return nil end
    local spec = source.spec_AdvancedDamageSystemImplement
    if isFrontHopper(spec) and not isImplementEffectsExcluded(source) then return source end
    return nil
end

local function seedHopper(drill, sowing, params)
    if params == nil or not params.isActive or params.canFruitBePlanted == false
        or sowing.consumableName ~= nil or params.seedsVehicle == drill then return nil end
    local hopper = selectedHopper(drill, params.seedsVehicle, params.seedsVehicleFillUnitIndex)
    -- Unlike purchased fertilizer, purchased seed can still have a nominal source.
    local info = g_currentMission and g_currentMission.missionInfo
    if hopper and info and info.helperBuySeeds and drill:getIsAIActive() then return nil end
    return hopper
end

-- Only delivery contributions concern the drill, only local ones the packer.
local function hopperEffect(hopper, id, delivery)
    return ADS_VehiclePerformance.getFrontHopperEffect(resolveImplementEffect(hopper, id), delivery)
end

local function applyImplementSeedUsageModifier(self, spec, hopper)
    local sowing = self ~= nil and self.spec_sowingMachine or nil
    if sowing == nil or spec == nil then
        return
    end
    if spec.baseSeedUsageScale == nil then
        spec.baseSeedUsageScale = tonumber(sowing.seedUsageScale) or 1.0
    end
    if isImplementEffectsExcluded(self) or (hasCombinedWorkAreas(spec) and not ADS_ImplementState.isCombinedSowingActive(self)) then
        sowing.seedUsageScale = spec.baseSeedUsageScale
        if spec.effectRuntime ~= nil then
            spec.effectRuntime.IMPLEMENT_SEED_USAGE_MODIFIER = nil
        end
        return
    end
    local effect = resolveImplementEffect(self, "IMPLEMENT_SEED_USAGE_MODIFIER")
    local external = hopper and resolveImplementEffect(hopper, "IMPLEMENT_SEED_USAGE_MODIFIER")
    -- Both effects describe loss on the same material stream. Apply the larger
    -- modifier once to the original scale, never to the last modified value.
    local mod = math.clamp(math.max(effect and effect.value or 0, external and external.value or 0), 0, 2)
    if mod <= 0.0001 then
        sowing.seedUsageScale = spec.baseSeedUsageScale
        if spec.effectRuntime ~= nil then
            spec.effectRuntime.IMPLEMENT_SEED_USAGE_MODIFIER = nil
        end
        return
    end
    local multiplier = 1.0 + mod
    local appliedScale = spec.baseSeedUsageScale * multiplier
    sowing.seedUsageScale = appliedScale
    spec.effectRuntime = spec.effectRuntime or {}
    local runtime = spec.effectRuntime.IMPLEMENT_SEED_USAGE_MODIFIER
    if runtime == nil then
        runtime = {status = "ACTIVE", active = true}
        spec.effectRuntime.IMPLEMENT_SEED_USAGE_MODIFIER = runtime
    end
    runtime.baseScale, runtime.appliedScale, runtime.multiplier = spec.baseSeedUsageScale, appliedScale, multiplier
end

local function deliveryFault(hopper)
    if hopper == nil then return nil end
    local missing = ADS_VehiclePerformance.getMissingFrontHopperComponent(hopper)
    if missing then return missing end
    local skip = hopperEffect(hopper, "IMPLEMENT_WORK_AREA_SKIP", true)
    if skip and skip.value >= ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS.WORK_AREA_SKIP.FULL_SKIP_THRESHOLD then
        return ADS_VehiclePerformance.getFrontHopperDeliveryComponentId(skip)
    end
    return nil, skip
end

-- FertilizingSowingMachine uses one polygon for both products. Interrupt the
-- fertilizer over time instead of cutting a strip out of the seed polygon.
local function missesFertilizer(drill, skip)
    if not skip then return false end
    local cfg = ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS.WORK_AREA_SKIP
    local period = skip.metadata.period or cfg.DEFAULT_PERIOD_MS
    -- FS25 streams operatingTime to joining clients. Mission uptime may
    -- differ on a late join, even when both machines process the same area.
    local elapsed = drill.operatingTime or ADS_ImplementState.getSimulationTime()
    return elapsed % period < period * skip.value
end

-- Resolve once across all sowing sections in this native processing cycle.
-- Sprayer resets usage on start and debits it once on end if it actually sprayed.
local function prepareHopperSupply(drill, spec, sowing)
    local supply = spec.frontHopperSupply
    if supply and supply.processing then return supply end
    local params = sowing.workAreaParameters
    if not params or not params.isActive or params.canFruitBePlanted == false then return nil end
    local seed = seedHopper(drill, sowing, params)
    local spray = drill.spec_sprayer and drill.spec_sprayer.workAreaParameters
    local fertilizer
    if spray and spray.sprayFillType == FillType.FERTILIZER and spray.sprayFillLevel > 0 then
        fertilizer = selectedHopper(drill, spray.sprayVehicle, spray.sprayVehicleFillUnitIndex)
    end
    if not seed and not fertilizer then
        spec.frontHopperSupply = nil
        return nil
    end
    if not supply then
        supply = {}
        spec.frontHopperSupply = supply
    end
    if supply.seed ~= seed then
        supply.seedWarning, supply.adsWorkAreaSkipState = nil, nil
    end
    if supply.fertilizer ~= fertilizer then
        supply.fertilizerWarning = nil
    end
    supply.processing = true
    supply.seed, supply.fertilizer = seed, fertilizer
    supply.seedFailure, supply.seedSkip = deliveryFault(seed)
    local failure, skip = deliveryFault(fertilizer)
    supply.fertilizerFailure = failure
    supply.suppressFertilizer = failure ~= nil or missesFertilizer(drill, skip)
    if fertilizer and not supply.suppressFertilizer and drill.isServer then
        local loss = resolveImplementEffect(fertilizer, "IMPLEMENT_SEED_USAGE_MODIFIER")
        if loss then
            supply.originalUsage = spray.usage
            spray.usage = spray.usage * (1 + loss.value)
        end
    end
    return supply
end

function M:onAIImplementEnd()
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec then spec.workerFertilized = nil end
end

function M:onStateChange(state)
    local spec = self.spec_AdvancedDamageSystemImplement
    local supply = spec and spec.frontHopperSupply
    if not supply then return end
    if state == VehicleStateChange.DETACH then
        spec.frontHopperSupply = nil
    elseif state == VehicleStateChange.ENTER_VEHICLE then
        supply.seedWarning, supply.fertilizerWarning = nil, nil
    end
end

-- Stop the worker only after FS25 has charged the pass. Stopping in a section
-- callback would change the helper purchase branch midway through processing.
function M:onEndWorkAreaProcessing(dt, hasProcessed)
    local spec = self.spec_AdvancedDamageSystemImplement
    if not spec then return end
    if (spec.adsSowingWorkAreaSkipState or spec.adsWorkAreaSkipRuntimeSowing)
        and not ADS_ImplementState.isCombinedSowingActive(self) then
        -- Some native seed areas stop calling their processor when turned off.
        spec.adsSowingWorkAreaSkipState = nil
        markWorkAreaSkipIdle(spec, true)
    end
    local supply = spec.frontHopperSupply
    local spray = self.spec_sprayer and self.spec_sprayer.workAreaParameters
    local processing = supply and supply.processing
    if not processing and not (self.isServer and spray and (spray.isActive or spec.workerFertilized)) then return end
    local ai = self:getIsAIActive()
    -- This is a property of the job, not of one hopper. When the local tank
    -- empties, a failed external source must not silently end fertilization.
    if not ai then
        spec.workerFertilized = nil
    elseif self.isServer and spray and spray.isActive and spray.sprayFillType == FillType.FERTILIZER then
        spec.workerFertilized = true
    end
    if not processing then return end
    supply.processing = false
    if supply.originalUsage then
        spray.usage, supply.originalUsage = supply.originalUsage, nil
    end
    if self.isServer and supply.seed then applyImplementSeedUsageModifier(self, spec) end
    local seedFailure, fertilizerFailure = supply.seedFailure, supply.fertilizerFailure
    if self.isServer and ai then
        if seedFailure then
            ADS_VehiclePerformance.stopFrontHopperWorker(self, supply.seed, false, seedFailure)
            spec.workerFertilized = nil
        elseif fertilizerFailure and spec.workerFertilized then
            ADS_VehiclePerformance.stopFrontHopperWorker(self, supply.fertilizer, true, fertilizerFailure)
            spec.workerFertilized = nil
        end
    elseif not ai and self.isClient and (seedFailure or fertilizerFailure) then
        if seedFailure and seedFailure ~= supply.seedWarning then
            ADS_VehiclePerformance.notifyFrontHopperFailure(self, supply.seed, false, seedFailure)
        elseif fertilizerFailure and fertilizerFailure ~= supply.fertilizerWarning then
            ADS_VehiclePerformance.notifyFrontHopperFailure(self, supply.fertilizer, true, fertilizerFailure)
        end
    end
    supply.seedWarning = not ai and seedFailure or nil
    supply.fertilizerWarning = not ai and fertilizerFailure or nil
end

-- ----------------------------------------------------------
--                     IMPLEMENT SIDE PULL
-- ----------------------------------------------------------

local function applyImplementSidePullForce(self, spec, dt)
    if spec == nil or spec.isExcludedByPlayer == true or self.isServer ~= true
        or (ADS_ImplementState ~= nil and not ADS_ImplementState.isSupportedImplement(self)) then
        return
    end

    local effect
    if hasCombinedWorkAreas(spec) and not ADS_ImplementState.isCombinedSowingActive(self) then
        effect = ADS_VehiclePerformance.getCombinedWorkEffect(self, "IMPLEMENT_SIDE_PULL", false)
    else
        effect = resolveImplementEffect(self, "IMPLEMENT_SIDE_PULL")
    end
    local value = effect ~= nil and (tonumber(effect.value) or 0) or 0
    if effect == nil or math.abs(value) <= 1e-4 then
        local runtime = spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_SIDE_PULL or nil
        if runtime ~= nil then
            runtime.status = "IDLE"
            runtime.appliedForceKn = 0
            runtime.direction = 0
            runtime.active = false
        end
        return
    end

    local operatingState = spec.operatingState or {}
    local speedKmh = tonumber(operatingState.speedKmh) or (self.getLastSpeed ~= nil and tonumber(self:getLastSpeed()) or 0) or 0
    local cfg = (ADS_Config ~= nil and ADS_Config.VEHICLE_PERFORMANCE ~= nil
        and ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS ~= nil
        and ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS.SIDE_PULL)
        or {}
    local minSpeedKmh = tonumber(cfg.MIN_SPEED_KMH) or 0.5
    local isLowered = self.getIsLowered == nil or self:getIsLowered() == true
    local powerMult = (self.spec_powerConsumer == nil or self.getPowerMultiplier == nil)
        and 1
        or (tonumber(self:getPowerMultiplier()) or 0)

    if operatingState.hasWorkContact ~= true or not isLowered or speedKmh <= minSpeedKmh or powerMult <= 0 then
        spec.effectRuntime = spec.effectRuntime or {}
        spec.effectRuntime.IMPLEMENT_SIDE_PULL = {
            status = "IDLE",
            appliedForceKn = 0,
            direction = value >= 0 and 1 or -1,
            active = false
        }
        return
    end

    local pc = self.spec_powerConsumer
    local forceNode = (pc ~= nil and pc.forceNode) or self.rootNode
    local forceDirNode = (pc ~= nil and pc.forceDirNode)
        or (ADS_ImplementState ~= nil and ADS_ImplementState.getDirectionNode ~= nil and ADS_ImplementState.getDirectionNode(self))
        or forceNode
    if forceNode == nil or forceDirNode == nil or addForce == nil
        or localDirectionToWorld == nil or getCenterOfMass == nil then
        return
    end

    local baseForce = (pc ~= nil and tonumber(pc.maxForce)) or 0
    if baseForce <= 0 then
        local totalMass = (self.getTotalMass ~= nil and tonumber(self:getTotalMass(false))) or 2.0
        local perTon = tonumber(cfg.FALLBACK_FORCE_PER_TON_KN) or 6.0
        local minForce = tonumber(cfg.FALLBACK_MIN_FORCE_KN) or 10.0
        baseForce = math.max(totalMass * perTon, minForce)
    end

    local metadata = type(effect.metadata) == "table" and effect.metadata or {}
    local defaultMaxRatio = tonumber(cfg.DEFAULT_MAX_RATIO) or 0.45
    local maxRatio = math.clamp(tonumber(metadata.maxRatio) or defaultMaxRatio, 0.05, 2.0)
    local speedRampKmh = math.max(tonumber(cfg.SPEED_RAMP_KMH) or 5.0, 0.1)
    local speedFactor = math.clamp(speedKmh / speedRampKmh, 0, 1)
    local sideForce = baseForce * maxRatio * value * speedFactor

    -- Positive value pulls right in implement-local space (GIANTS +X points left, so pass -sideForce).
    local dx, dy, dz = localDirectionToWorld(forceDirNode, -sideForce, 0, 0)
    local px, py, pz = getCenterOfMass(forceNode)
    addForce(forceNode, dx, dy, dz, px, py, pz, true)

    spec.effectRuntime = spec.effectRuntime or {}
    spec.effectRuntime.IMPLEMENT_SIDE_PULL = {
        status = "ACTIVE",
        appliedForceKn = sideForce,
        direction = value >= 0 and 1 or -1,
        active = true
    }
end

-- ==========================================================
--                         REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return SpecializationUtil.hasSpecialization(Attachable, specializations)
        and not SpecializationUtil.hasSpecialization(Motorized, specializations)
end

function M.initSpecialization()
    -- modDesc may also expose a namespaced entry. Only the specialization
    -- installed by ADS_Main owns the save schema.
    if g_specializationManager ~= nil then
        local canonical = g_specializationManager:getSpecializationObjectByName(SPECIALIZATION_NAME)
        if canonical ~= nil and canonical ~= M then
            return
        end
    end

    local schema = Vehicle ~= nil and Vehicle.xmlSchemaSavegame or nil
    if schema == nil or registeredSavegameSchema == schema then
        return
    end

    local key = "vehicles.vehicle(?)" .. SAVE_SECTION
    schema:register(XMLValueType.BOOL, key .. "#isExcludedByPlayer", "Player-controlled ADS implement exclusion flag")
    schema:register(XMLValueType.BOOL, key .. "#isSimulationInactive", "Inactive ADS implement simulation mode", false)
    schema:register(XMLValueType.STRING, key .. "#breakdowns", "Serialized ADS implement breakdowns and debug effects", "")
    if ADS_Components ~= nil and ADS_Components.registerSavegameSchema ~= nil then
        ADS_Components.registerSavegameSchema(schema, key)
    end
    if ADS_Consumables ~= nil and ADS_Consumables.registerImplementSavegameSchema ~= nil then
        ADS_Consumables.registerImplementSavegameSchema(schema, key)
    end
    if ADS_Maintenance ~= nil then
        ADS_Maintenance.registerSavegameSchema(schema, key)
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.registerSavegameSchema ~= nil then
        ADS_UsedVehicles.registerSavegameSchema(schema, key)
    end
    if ADS_ParkedLeaks ~= nil and ADS_ParkedLeaks.registerSavegameSchema ~= nil then
        ADS_ParkedLeaks.registerSavegameSchema(schema, key)
    end
    registeredSavegameSchema = schema
end

function M.registerEventListeners(vehicleType)
    if SowingMachine ~= nil and vehicleType.specializations ~= nil
        and SpecializationUtil.hasSpecialization(SowingMachine, vehicleType.specializations) then
        SpecializationUtil.registerEventListener(vehicleType, "onEndWorkAreaProcessing", M)
        SpecializationUtil.registerEventListener(vehicleType, "onStateChange", M)
        if AIImplement ~= nil and SpecializationUtil.hasSpecialization(AIImplement, vehicleType.specializations) then
            SpecializationUtil.registerEventListener(vehicleType, "onAIImplementEnd", M)
        end
    end
    SpecializationUtil.registerEventListener(vehicleType, "onLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onPostLoad", M)
    SpecializationUtil.registerEventListener(vehicleType, "onLoadEnd", M)
    SpecializationUtil.registerEventListener(vehicleType, "onDelete", M)
    SpecializationUtil.registerEventListener(vehicleType, "onUpdate", M)
    SpecializationUtil.registerEventListener(vehicleType, "onPostAttach", M)
    SpecializationUtil.registerEventListener(vehicleType, "onPostDetach", M)
    SpecializationUtil.registerEventListener(vehicleType, "onMovingToolChanged", M)
    SpecializationUtil.registerEventListener(vehicleType, "onFoldTimeChanged", M)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteStream", M)
    SpecializationUtil.registerEventListener(vehicleType, "onReadStream", M)
    SpecializationUtil.registerEventListener(vehicleType, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(vehicleType, "onReadUpdateStream", M)
end

function M.registerFunctions(vehicleType)
    SpecializationUtil.registerFunction(vehicleType, "adsImplementUpdate", M.adsImplementUpdate)
    SpecializationUtil.registerFunction(vehicleType, "setADSImplementPlayerExcluded", M.setADSImplementPlayerExcluded)
    SpecializationUtil.registerFunction(vehicleType, "getIsADSImplementExcluded", M.getIsADSImplementExcluded)
    SpecializationUtil.registerFunction(vehicleType, "getIsADSExcluded", M.getIsADSExcluded)
    if ADS_Maintenance ~= nil then
        ADS_Maintenance.registerFunctions(vehicleType, true)
    end
    if ADS_Components ~= nil then
        ADS_Components.registerWorkshopFunctions(vehicleType)
    end
    if ADS_Consumables ~= nil then
        SpecializationUtil.registerFunction(vehicleType, "topUpFluid", ADS_Consumables.topUpFluid)
        SpecializationUtil.registerFunction(vehicleType, "replaceFluid", ADS_Consumables.replaceFluid)
        SpecializationUtil.registerFunction(vehicleType, "replaceADSConsumable", ADS_Consumables.replaceConsumable)
        SpecializationUtil.registerFunction(vehicleType, "lubricateADSPoint", ADS_Consumables.lubricatePoint)
        SpecializationUtil.registerFunction(vehicleType, "tightenADSFasteners", ADS_Consumables.tightenFasteners)
    end
    if ADS_VehicleState ~= nil then
        SpecializationUtil.registerFunction(vehicleType, "isUnderRoofRaycastCallback", ADS_VehicleState.isUnderRoofRaycastCallback)
    end
    if ADS_VehiclePerformance ~= nil then
        SpecializationUtil.registerFunction(vehicleType, "addBreakdown", ADS_VehiclePerformance.addBreakdown)
        SpecializationUtil.registerFunction(vehicleType, "removeBreakdown", ADS_VehiclePerformance.removeBreakdown)
        SpecializationUtil.registerFunction(vehicleType, "hasBreakdown", ADS_VehiclePerformance.hasBreakdown)
        SpecializationUtil.registerFunction(vehicleType, "setBreakdownProgress", ADS_VehiclePerformance.setBreakdownProgress)
        SpecializationUtil.registerFunction(vehicleType, "getActiveBreakdowns", ADS_VehiclePerformance.getActiveBreakdowns)
        SpecializationUtil.registerFunction(vehicleType, "hasEffect", ADS_VehiclePerformance.hasEffect)
        SpecializationUtil.registerFunction(vehicleType, "setBreakdownVisible", ADS_VehiclePerformance.setBreakdownVisible)
        SpecializationUtil.registerFunction(vehicleType, "setBreakdownSelectedForRepair", ADS_VehiclePerformance.setBreakdownSelectedForRepair)
    end
end

function M.registerOverwrittenFunctions(vehicleType)
    if vehicleType.specializationsByName and vehicleType.specializationsByName.mower then
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "processMowerArea", ADS_Mowers.processArea)
        SpecializationUtil.registerOverwrittenFunction(vehicleType, "getDropArea", ADS_Mowers.getDropArea)
    end
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getPowerMultiplier", M.getPowerMultiplier)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getSpeedLimit", M.getSpeedLimit)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "isAttachAllowed", M.isAttachAllowed)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "isDetachAllowed", M.isDetachAllowed)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getAllowsLowering", M.getAllowsLowering)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsFoldAllowed", M.getIsFoldAllowed)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsPlowRotationAllowed", M.getIsPlowRotationAllowed)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanTogglePlowRotation", M.getCanTogglePlowRotation)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getIsMovingToolActive", M.getIsMovingToolActive)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getCanBeTurnedOn", M.getCanBeTurnedOn)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "getTurnedOnNotAllowedWarning", M.getTurnedOnNotAllowedWarning)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processPlowArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processCultivatorArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processVineCultivatorArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processWeederArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processRidgeFormerArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processRollerArea", M.processSoilWorkArea)
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "processSowingMachineArea", M.processSoilWorkArea)
    if ADS_Components ~= nil then
        ADS_Components.registerOverwrittenFunctions(vehicleType)
    end
    SpecializationUtil.registerOverwrittenFunction(vehicleType, "repairVehicle", M.repairVehicle)
end

function M:repairVehicle(superFunc, ...)
    -- The workshop button opens ADS. A direct native repair would only reset
    -- Wearable damage, and could charge for work that leaves ADS faults intact.
    if not ADS_ImplementState.isSupportedImplement(self) then
        return superFunc(self, ...)
    end
end

-- ==========================================================
--                      PUBLIC ACCESSORS
-- ==========================================================

function M.getOperatingMode(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.isExcludedByPlayer then
        return nil
    end
    return spec.operatingState ~= nil and spec.operatingState.operatingMode or M.OPERATING_MODES.STATIC
end

function M.getComponentWearMode(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.isExcludedByPlayer then
        return nil
    end
    return spec.operatingState ~= nil and spec.operatingState.componentWearMode or M.WEAR_MODES.PASSIVE
end

function M.getOperatingState(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or spec.isExcludedByPlayer then
        return nil
    end
    return spec.operatingState
end

function M.getSimulationStatus(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec ~= nil and spec.isExcludedByPlayer == true then
        return "excluded", 0
    end
    if vehicle == nil or spec == nil or spec.registeredUniqueId == nil
        or ADS_Main == nil or ADS_Main.vehicles == nil
        or ADS_Main.vehicles[spec.registeredUniqueId] ~= vehicle then
        return "untracked", 0
    end

    local config = ADS_Config ~= nil and ADS_Config.MAIN or nil
    local baseDelay = tonumber(config ~= nil and config.UPDATE_DELAY) or 250
    local slowDelay = math.max(tonumber(config ~= nil and config.INACTIVE_UPDATE_DELAY) or 2000, baseDelay)
    local inactiveAfter = math.max(tonumber(config ~= nil and config.INACTIVE_AFTER) or 30000, 0)

    local schedule = spec.adsUpdateSchedule
    if schedule == nil then
        if (spec.isSimulationInactive == true or spec.adsUpdateInactiveOnLoad == true) and slowDelay > baseDelay then
            return "inactive", 0
        end
        return "waiting", 0
    end

    if slowDelay <= baseDelay then
        return "active", 0
    end
    if schedule.slow == true or spec.isSimulationInactive == true then
        return "inactive", 0
    end
    if schedule.inactiveSince ~= nil then
        local remainingMs = math.max(inactiveAfter - (ADS_ImplementState.getSimulationTime() - schedule.inactiveSince), 0)
        return "waiting", remainingMs
    end
    return "active", 0
end

function M.getDebugSnapshot(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if vehicle == nil or spec == nil then
        return nil
    end

    local state = spec.operatingState or {}
    local context = spec.hitchContext or {}
    local caps = spec.implementCapabilities or {}
    local simulationStatus, simulationRemainingMs = M.getSimulationStatus(vehicle)
    local name = (vehicle.getFullName ~= nil and vehicle:getFullName())
        or (vehicle.getName ~= nil and vehicle:getName())
        or tostring(vehicle.uniqueId or "implement")

    return {
        name = name,
        uniqueId = vehicle.uniqueId,
        isExcluded = spec.isExcludedByPlayer == true,
        operatingMode = state.operatingMode or M.OPERATING_MODES.STATIC,
        componentWearMode = state.componentWearMode or M.WEAR_MODES.PASSIVE,
        simulationStatus = simulationStatus,
        simulationRemainingMs = simulationRemainingMs or 0,
        speedKmh = tonumber(state.speedKmh) or 0,
        isMoving = state.isMoving == true,
        isAttached = context.isAttached == true,
        isLowered = context.isLowered == true,
        workAreaActive = context.workAreaActive == true,
        hasWorkContact = state.hasWorkContact == true,
        headerDriveActive = state.headerDriveActive == true,
        headerHarvestLoad = state.headerHarvestLoad,
        mowerDriveActive = state.mowerDriveActive, mowerLoad = state.mowerLoad,
        workContactSource = state.workContactSource,
        isOnFieldSoil = state.isOnFieldSoil == true,
        hasHardSurfaceContact = state.hasHardSurfaceContact == true,
        surfaceType = state.surfaceType or "none",
        hasHydraulicMotion = state.hasHydraulicMotion == true,
        hydraulicMotionSource = state.hydraulicMotionSource,
        rawSpeedLimitKmh = tonumber(state.rawSpeedLimitKmh) or 0,
        speedRatio = tonumber(state.speedRatio) or 0,
        tillageDepthMode = state.tillageDepthMode or M.TILLAGE_DEPTH_MODES.NONE,
        maxForce = tonumber(state.maxForce) or 0,
        powerMultiplier = tonumber(state.powerMultiplier) or 0,
        rawPowerMultiplier = tonumber(state.rawPowerMultiplier) or tonumber(state.powerMultiplier) or 0,
        effectiveDraftForce = tonumber(state.effectiveDraftForce) or 0,
        rawDraftForce = tonumber(state.rawDraftForce) or tonumber(state.effectiveDraftForce) or 0,
        groundType = tonumber(state.groundType) or 0,
        groundTypeName = state.groundTypeName or "NONE",
        groundWetness = tonumber(state.groundWetness) or 0,
        ambientTemperature = state.ambientTemperature,
        stoneLevel = tonumber(state.stoneLevel) or 0,
        stoneMask = state.stoneMask == true,
        stonesEnabled = state.stonesEnabled == true,
        yawRateDegPerSec = tonumber(state.yawRateDegPerSec) or 0,
        signedYawRateDegPerSec = tonumber(state.signedYawRateDegPerSec) or 0,
        turnCurvatureDegPerM = tonumber(state.turnCurvatureDegPerM) or 0,
        turnRadiusM = tonumber(state.turnRadiusM) or 0,
        workAreaOffsetX = tonumber(state.workAreaOffsetX) or 0,
        turnDirectionRelation = state.turnDirectionRelation or "sym",
        isPtoActive = state.isPtoActive == true,
        reliability = tonumber(spec.reliability) or 1.0,
        conditionLevel = tonumber(spec.conditionLevel) or 1.0,
        factors = (ADS_Factors ~= nil and ADS_Factors.getDisplayEntries ~= nil)
            and ADS_Factors.getDisplayEntries(vehicle)
            or {},
        capabilities = {
            hasWorkAreas = caps.hasWorkAreas == true,
            hasFoldable = caps.hasFoldable == true,
            hasOwnWheels = caps.hasOwnWheels == true,
            hasPtoInput = caps.hasPtoInput == true,
            hasHydraulicLines = caps.hasHydraulicLines == true,
            hasHydraulicCylinders = caps.hasHydraulicCylinders == true,
            isTrailed = caps.isTrailed == true,
            hasSoilTools = caps.hasSoilTools == true,
            isStonePicker = caps.isStonePicker == true,
            isTractorFrontLoader = caps.isTractorFrontLoader == true,
            seeding = caps.seeding,
            header = caps.header,
            mower = caps.mower,
            tillageProfile = caps.tillageProfile or M.TILLAGE_PROFILES.NONE,
            hasRotatingSoilBearings = caps.hasRotatingSoilBearings == true,
            hasTransportChassis = caps.hasTransportChassis == true
        }
    }
end

-- ==========================================================
--                    QUEUE REGISTRATION
-- ==========================================================

local function canTrackImplement(vehicle)
    if vehicle == nil or vehicle.isServer ~= true then
        return false
    end
    if vehicle.isDeleted == true or vehicle.isDeleting == true then
        return false
    end
    local spec = vehicle.spec_AdvancedDamageSystemImplement
    if spec == nil or (not ADS_ImplementState.isSupportedImplementProfile(spec.implementCapabilities)
        and not ADS_ImplementState.isTractorFrontLoader(vehicle)) then
        return false
    end
    if vehicle.uniqueId == nil then
        return false
    end
    if vehicle.getIsInShowroom ~= nil and vehicle:getIsInShowroom() == true then
        return false
    end
    if (VehiclePropertyState ~= nil and VehiclePropertyState.SHOP_CONFIG ~= nil
            and vehicle.propertyState == VehiclePropertyState.SHOP_CONFIG)
        or vehicle.propertyState == "SHOP_CONFIG" then
        return false
    end
    if vehicle.isVehicleSaved == false or vehicle.isRegistered == false then
        return false
    end

    local propertyState = vehicle.propertyState
    if VehiclePropertyState ~= nil then
        local hasSupportedPropertyState = propertyState ~= nil and (
            (VehiclePropertyState.OWNED ~= nil and propertyState == VehiclePropertyState.OWNED)
            or (VehiclePropertyState.LEASED ~= nil and propertyState == VehiclePropertyState.LEASED)
            or (VehiclePropertyState.MISSION ~= nil and propertyState == VehiclePropertyState.MISSION)
        )
        if not hasSupportedPropertyState then
            return false
        end
    end

    local ownerFarmId = vehicle.getOwnerFarmId ~= nil and vehicle:getOwnerFarmId() or vehicle.ownerFarmId
    local hasSupportedOwner = ownerFarmId == 0 or (
        ownerFarmId ~= nil
        and (FarmManager == nil or ownerFarmId ~= FarmManager.SPECTATOR_FARM_ID)
        and (g_farmManager == nil or g_farmManager:getFarmById(ownerFarmId) ~= nil)
    )
    if not hasSupportedOwner then
        return false
    end

    if g_currentMission ~= nil and g_currentMission.vehicleSystem ~= nil
        and g_currentMission.vehicleSystem.getVehicleByUniqueId ~= nil then
        if g_currentMission.vehicleSystem:getVehicleByUniqueId(vehicle.uniqueId) ~= vehicle then
            return false
        end
    end

    return true
end

local function clearNativeDamage(vehicle)
    if ADS_ImplementState.isSupportedImplement(vehicle) and vehicle.getDamageAmount ~= nil
        and vehicle.setDamageAmount ~= nil and vehicle:getDamageAmount() ~= 0 then
        vehicle:setDamageAmount(0, true)
    end
end

local function tryRegisterImplement(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or ADS_Main == nil or ADS_Main.registerTrackedVehicle == nil then
        return false
    end

    if spec.registeredUniqueId ~= nil and ADS_Main.vehicles ~= nil
        and ADS_Main.vehicles[spec.registeredUniqueId] == vehicle then
        return true
    end

    if not canTrackImplement(vehicle) then
        return false
    end

    if ADS_Main.registerTrackedVehicle(vehicle) then
        spec.registeredUniqueId = vehicle.uniqueId
        -- Loaders use this schedule for their own grease, including when parked detached.
        if ADS_ImplementState.isTractorFrontLoader(vehicle) then return true end
        if vehicle.isServer and ADS_UsedVehicles ~= nil then
            local isRepairContract = ADS_RepairContracts ~= nil
                and ADS_RepairContracts.isContractVehicle ~= nil
                and ADS_RepairContracts.isContractVehicle(vehicle)
            local propertyState = vehicle.propertyState
            local redTapeScheme = nil
            if not isRepairContract
                and VehiclePropertyState ~= nil
                and VehiclePropertyState.MISSION ~= nil
                and propertyState == VehiclePropertyState.MISSION
                and ADS_UsedVehicles.getRedTapeScheme ~= nil then
                redTapeScheme = ADS_UsedVehicles.getRedTapeScheme(vehicle)
            end

            local wasRedTapeInitialized = false
            if redTapeScheme ~= nil and not spec.redTapeInitialized
                and ADS_UsedVehicles.initializeRedTapeVehicle ~= nil then
                wasRedTapeInitialized = ADS_UsedVehicles.initializeRedTapeVehicle(vehicle, redTapeScheme, true)
            end
            if ADS_UsedVehicles.migrateRedTapeServiceBaseline ~= nil then
                ADS_UsedVehicles.migrateRedTapeServiceBaseline(vehicle)
            end

            local ueyItem = ADS_UsedVehicles.getUEYItem ~= nil and ADS_UsedVehicles.getUEYItem(vehicle) or nil
            local wasUEYInitialized = false
            if ueyItem ~= nil and not spec.UEYItem and not isRepairContract
                and ADS_UsedVehicles.initializeUEYItem ~= nil then
                wasUEYInitialized = ADS_UsedVehicles.initializeUEYItem(vehicle, ueyItem)
            end

            if not wasUEYInitialized
                and not wasRedTapeInitialized
                and redTapeScheme == nil
                and not isRepairContract
                and not spec._hasLoadedADSState
                and ADS_UsedVehicles.initializeVehicleFromHistory ~= nil then
                ADS_UsedVehicles.initializeVehicleFromHistory(vehicle)
            end
        end
        clearNativeDamage(vehicle)
        if spec.adsDirtyFlag_maintenance ~= nil then
            ADS_Maintenance.ensureBaselineLogEntry(vehicle)
        end
        return true
    end

    return false
end

-- ==========================================================
--                         LIFECYCLE
-- ==========================================================

function M:onLoad(savegame)
    local spec = self.spec_AdvancedDamageSystemImplement or {}
    self.spec_AdvancedDamageSystemImplement = spec

    spec.isExcludedByPlayer = false
    spec.isSimulationInactive = false
    spec.adsUpdateSchedule = nil
    spec.adsUpdateInactiveOnLoad = false
    spec.registeredUniqueId = nil
    spec.serverUniqueId = nil
    spec.reliability = 1.0
    spec.maintainability = 1.0
    spec.activeBreakdowns = {}
    spec.debugEffects = {}
    spec.effectRevision = 0
    spec.resolvedEffectCache = {}
    spec.effectRuntime = {}
    spec.adsWorkAreaProxyNodes = nil
    spec.adsWorkAreaProxyTable = nil
    spec.adsWorkAreaSkipState = nil
    spec._lastSyncBreakdowns_serialized = nil
    spec.isUnderRoof = false
    spec.componentDebug = {}

    ADS_ImplementState.initializeState(self)
    if ADS_Consumables ~= nil and ADS_Consumables.initializeImplementState ~= nil then
        ADS_Consumables.initializeImplementState(self)
    end
    if ADS_Components ~= nil and ADS_Components.initializeState ~= nil then
        ADS_Components.initializeState(self)
    end
    if ADS_Factors ~= nil and ADS_Factors.initializeState ~= nil then
        ADS_Factors.initializeState(self)
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.initializeState ~= nil then
        ADS_UsedVehicles.initializeState(self)
    end

    if self.isServer then
        spec.dirtyFlag = self:getNextDirtyFlag()
        spec.adsDirtyFlag_consumables = self:getNextDirtyFlag()
        spec.adsDirtyFlag_components = self:getNextDirtyFlag()
        spec.adsDirtyFlag_effects = self:getNextDirtyFlag()
        spec.adsDirtyFlag_operationSound = self:getNextDirtyFlag()
    end
end

function M:onPostLoad(savegame)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end

    if ADS_VehicleProfile ~= nil and ADS_VehicleProfile.resolveImplementProfile ~= nil then
        ADS_VehicleProfile.resolveImplementProfile(self)
    elseif ADS_VehicleProfile ~= nil and ADS_VehicleProfile.getBrandReliability ~= nil then
        local brandReliability, brandMaintainability = ADS_VehicleProfile.getBrandReliability(self)
        spec.reliability = tonumber(brandReliability) or 1.0
        spec.maintainability = tonumber(brandMaintainability) or 1.0
    else
        spec.reliability = 1.0
        spec.maintainability = 1.0
    end

    if savegame ~= nil then
        local key = savegame.key .. SAVE_SECTION
        -- Preserve player exclusion across shop vehicle resets.
        spec.isExcludedByPlayer = normalizeBool(savegame.xmlFile:getValue(key .. "#isExcludedByPlayer", false), false)

        if self.isServer and not savegame.resetVehicles then
            spec.isSimulationInactive = normalizeBool(savegame.xmlFile:getValue(key .. "#isSimulationInactive", false), false)
            spec.adsUpdateInactiveOnLoad = spec.isSimulationInactive
            deserializeImplementPerformanceState(self, savegame.xmlFile:getValue(key .. "#breakdowns", ""))
            if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.loadState ~= nil then
                ADS_UsedVehicles.loadState(self, savegame.xmlFile, key)
            end
            if ADS_ParkedLeaks ~= nil and ADS_ParkedLeaks.loadState ~= nil then
                ADS_ParkedLeaks.loadState(self, savegame.xmlFile, key)
            end
        end
    end

    ADS_ImplementState.onPostLoad(self)
    if ADS_Consumables ~= nil then
        if savegame ~= nil and self.isServer and not savegame.resetVehicles and ADS_Consumables.loadImplementState ~= nil then
            ADS_Consumables.loadImplementState(self, savegame.xmlFile, savegame.key .. SAVE_SECTION)
        end
        if ADS_Consumables.normalizeImplementState ~= nil then
            ADS_Consumables.normalizeImplementState(self)
        end
        if self.isServer and ADS_Consumables.initializeImplementSyncState ~= nil then
            ADS_Consumables.initializeImplementSyncState(self)
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.initializeState(self)
        if self.isServer then
            spec.adsDirtyFlag_maintenance = self:getNextDirtyFlag()
            if savegame ~= nil and not savegame.resetVehicles then
                local key = savegame.key .. SAVE_SECTION
                ADS_Maintenance.loadState(self, savegame.xmlFile, key)
                ADS_Maintenance.loadLog(self, savegame.xmlFile, key)
            end
            ADS_Maintenance.initializeSyncState(self)
        end
    end
    if ADS_Components ~= nil then
        if savegame ~= nil and self.isServer and not savegame.resetVehicles and ADS_Components.loadState ~= nil then
            ADS_Components.loadState(self, savegame.xmlFile, savegame.key .. SAVE_SECTION)
        end
        if ADS_Components.finalizeLoadedState ~= nil then
            ADS_Components.finalizeLoadedState(self)
        end
        if self.isServer and ADS_Components.initializeSyncState ~= nil then
            ADS_Components.initializeSyncState(self)
        end
    end
    if ADS_VehiclePerformance ~= nil then
        if self.isServer and ADS_VehiclePerformance.initializeSyncState ~= nil then
            ADS_VehiclePerformance.initializeSyncState(self)
        end
        if ADS_VehiclePerformance.syncImplementNotifications ~= nil then
            ADS_VehiclePerformance.syncImplementNotifications(self, true)
        end
    end

    if spec.isExcludedByPlayer then
        resetExcludedImplementState(self, spec)
    else
        ADS_ImplementState.updateHitchContext(self)
        if self.isServer == true then
            ADS_ImplementState.updateOperatingState(self, ADS_ImplementState.getSimulationTime())
        end
    end
end

function M:onLoadEnd(savegame)
    tryRegisterImplement(self)
end

function M:onDelete()
    local spec = self.spec_AdvancedDamageSystemImplement
    if ADS_Main ~= nil and ADS_Main.unregisterTrackedVehicle ~= nil then
        ADS_Main.unregisterTrackedVehicle(self, spec ~= nil and spec.registeredUniqueId or nil)
    end
    cleanupWorkAreaProxyNodes(spec)
    if spec ~= nil then cleanupWorkAreaProxyNodes(spec.headerAuxiliaryArea) end
    if spec ~= nil and spec.operationSamples ~= nil then ADS_Audio.releaseOperationSamples(spec) end
    if spec ~= nil then
        spec.adsWorkAreaSkipState = nil
        spec.adsSowingWorkAreaSkipState = nil
        spec.registeredUniqueId = nil
        spec.headerTransportRoot = nil
        if spec.hitchContext ~= nil then
            spec.hitchContext.rootVehicle = nil
        end
    end
    self.spec_AdvancedDamageSystemImplement = nil
end

function M:onUpdate(dt, isActiveForInput, isActiveForInputIgnoreSelection, isSelected)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec ~= nil and self.isClient and spec.operationSoundCue ~= nil then
        ADS_Audio.updateContinuousOperationSound(self, spec, spec.operationSoundLevel / OPERATION_SOUND_LEVEL_MAX, dt)
    end
    local frontLoader = ADS_ImplementState.isTractorFrontLoader(self)
    if spec == nil or not self.isServer
        or (not frontLoader and not ADS_ImplementState.isSupportedImplementProfile(spec.implementCapabilities)) then
        return
    end
    if spec.registeredUniqueId == nil then
        tryRegisterImplement(self)
    end
    if frontLoader then return end
    -- Side pull uses addForce which applies for a single physics step; resolveEffect hits revision cache in O(1) when inactive.
    applyImplementSidePullForce(self, spec, dt)
end

function M:onPostAttach(attacherVehicle, inputJointDescIndex, jointDescIndex, loadFromSavegame)
    if ADS_Headers ~= nil then ADS_Headers.onImplementAttached(self, attacherVehicle) end
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end
    if self.isServer and ADS_ImplementState.isTractorFrontLoader(self) then
        M.flushInactiveSimulation(self, true)
    end
    if spec.isExcludedByPlayer then
        ADS_ImplementState.resetHitchContext(spec)
    else
        ADS_ImplementState.updateHitchContext(self)
        if self.isServer == true then
            ADS_ImplementState.updateOperatingState(self, ADS_ImplementState.getSimulationTime())
        end
    end
end

function M:onPostDetach(attacherVehicle, implement)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end
    setOperationSound(self, spec, nil, 0)
    spec.headerStripCenters = nil
    spec.headerLastCommandTime, spec.headerLastHarvestTime, spec.headerLastHarvestLoad = nil, nil, nil
    if self.spec_mower and ADS_Mowers then ADS_Mowers.resetActivity(self) end
    spec.frontHopperSupply, spec.workerFertilized = nil, nil
    spec.adsSowingWorkAreaSkipState = nil
    markWorkAreaSkipIdle(spec, true)
    spec.lastFrontLoaderMotionTime = nil
    spec.lastGreaseMotionSample = nil
    spec.loaderSinceBoomMovedSeconds = nil
    spec.hydraulicHoldDriftCache = nil
    if spec.effectRuntime ~= nil then
        spec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE = nil
        spec.effectRuntime.IMPLEMENT_HYDRAULIC_SPEED_MODIFIER = nil
    end
    if spec.isExcludedByPlayer then
        ADS_ImplementState.resetHitchContext(spec)
    else
        ADS_ImplementState.updateHitchContext(self)
        if self.isServer == true then
            ADS_ImplementState.updateOperatingState(self, ADS_ImplementState.getSimulationTime())
        end
    end
end

function M:onMovingToolChanged(tool, speed, dt)
    ADS_ImplementState.onMovingToolChanged(self, tool, speed, dt)
end

function M:onFoldTimeChanged(foldAnimTime)
    ADS_ImplementState.onFoldTimeChanged(self, foldAnimTime)
end

-- ==========================================================
--                   MAIN SIMULATION SCHEDULE
-- ==========================================================

local function getLubricationCalendarTime()
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    if environment == nil or environment.dayTime == nil then
        return nil
    end

    local days = math.max(tonumber(environment.daysPerPeriod) or 1, 1)
    local day = (tonumber(environment.currentDayInPeriod) or 1) - 1
    local month = (tonumber(environment.currentYear) or 0) * 12 + (tonumber(environment.currentPeriod) or 1)
    return month + math.clamp((day + environment.dayTime / 86400000) / days, 0, 1)
end

local sampledWeatherSource, sampledWeatherTime, sampledWeatherType

local function getParkedWeather(now)
    local environment = g_currentMission ~= nil and g_currentMission.environment or nil
    local weather = environment ~= nil and environment.weather or nil
    if weather == nil or weather.getCurrentWeatherType == nil then
        return ADS_Main ~= nil and ADS_Main.currentWeather or nil
    end
    if sampledWeatherSource ~= weather or sampledWeatherTime ~= now then
        sampledWeatherSource, sampledWeatherTime = weather, now
        sampledWeatherType = weather:getCurrentWeatherType()
    end
    return sampledWeatherType
end

local function getSimulationErrorTrace(message)
    if debug ~= nil and type(debug.traceback) == "function" then
        return debug.traceback(tostring(message), 2)
    end
    return tostring(message)
end

function M:adsImplementUpdate(dt, isInactive, calendarTime, operatingState, options)
    if ADS_ImplementState.isTractorFrontLoader(self) then
        ADS_Consumables.updateFrontLoaderLubrication(self, dt, options)
        ADS_Factors.updateImplement(self, dt, isInactive)
        ADS_Components.update(self, dt, {
            inactive = isInactive == true,
            isUnderRoof = options ~= nil and options.isUnderRoof == true,
            oilSourceVehicle = self:getAttacherVehicle()
        })
        if self.isClient and ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.syncImplementNotifications ~= nil then
            ADS_VehiclePerformance.syncImplementNotifications(self, false)
        end
        if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
            ADS_Maintenance.processWorkOrder(self, dt)
        end
        return
    end
    if ADS_Consumables ~= nil and ADS_Consumables.updateImplementLubricationPoints ~= nil then
        ADS_Consumables.updateImplementLubricationPoints(self, dt, options)
    end
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec and spec.implementCapabilities and spec.implementCapabilities.mower and ADS_Consumables ~= nil then
        ADS_Consumables.updateMowerDriveOil(self, dt, options)
    elseif ADS_Consumables ~= nil and ADS_Consumables.updateHeaderFluids ~= nil then
        ADS_Consumables.updateHeaderFluids(self, dt, options)
    end
    if ADS_Factors ~= nil and ADS_Factors.updateImplement ~= nil then
        local frame = ADS_Factors.updateImplement(self, dt, isInactive)
        if self.isServer and spec ~= nil and ADS_Audio ~= nil then
            local values = frame ~= nil and frame.values or nil
            local config = ADS_Config.FACTORS
            -- Working the soil and dragging on pavement are mutually exclusive contact states.
            local dragLevel = getOperationSoundLevel(values and values.implementHardSurfaceDrag or 0, config.IMPLEMENT_HARD_SURFACE_DRAG)
            if dragLevel > 0 then
                setOperationSound(self, spec, ADS_Audio.HARD_SURFACE_SCRAPE, dragLevel)
            else
                local turnLevel = getOperationSoundLevel(values and values.implementTurnInSoil or 0, config.IMPLEMENT_TURN_IN_SOIL)
                setOperationSound(self, spec, turnLevel > 0 and ADS_Audio.TURN_IN_SOIL_CREAK or nil, turnLevel)
            end
        end
    end
    -- Sample tightness at the start of the interval, then loosen bolts using
    -- this interval's factors. A transport tick must not inherit field loads.
    if ADS_Consumables ~= nil and ADS_Consumables.updateImplementFasteners ~= nil then
        ADS_Consumables.updateImplementFasteners(self, dt, options)
    end
    if self.isServer and ADS_Leasing ~= nil and ADS_Leasing.refreshService ~= nil then
        ADS_Leasing.refreshService(self)
    end
    if ADS_Components ~= nil and ADS_Components.update ~= nil then
        ADS_Components.update(self, dt, { inactive = isInactive == true })
    end
    if self.isServer and self.spec_sowingMachine ~= nil then
        applyImplementSeedUsageModifier(self, self.spec_AdvancedDamageSystemImplement)
    end
    if self.isServer and ADS_Warranty ~= nil and ADS_Warranty.refresh ~= nil then
        ADS_Warranty.refresh(self)
    end
    if self.isServer and ADS_ParkedLeaks ~= nil and ADS_ParkedLeaks.updateServer ~= nil then
        ADS_ParkedLeaks.updateServer(self)
    end
    if ADS_VehiclePerformance ~= nil then
        if ADS_VehiclePerformance.syncDisableAiWorkersForImplement ~= nil then
            ADS_VehiclePerformance.syncDisableAiWorkersForImplement(self)
        end
        if self.isClient and ADS_VehiclePerformance.syncImplementNotifications ~= nil then
            ADS_VehiclePerformance.syncImplementNotifications(self, false)
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.processWorkOrder(self, dt)
    end
end

local function runImplementSimulation(vehicle, schedule, now, isInactive, calendarTime)
    local elapsed = now - schedule.lastUpdateTime
    if elapsed > 0 then
        local spec = vehicle.spec_AdvancedDamageSystemImplement
        local operatingState = spec ~= nil and spec.operatingState or nil
        local parkedMonths = calendarTime ~= nil
            and math.max(calendarTime - (schedule.lastUpdateCalendarTime or calendarTime), 0)
            or 0
        local options = {
            inactive = isInactive == true,
            parkedMonths = parkedMonths,
            isUnderRoof = spec ~= nil and spec.isUnderRoof == true,
            weather = schedule.weather
        }
        schedule.updating = true
        local ok, message = xpcall(function()
            vehicle:adsImplementUpdate(elapsed, isInactive, calendarTime, operatingState, options)
        end, getSimulationErrorTrace)
        schedule.updating = false
        if not ok then
            error(message, 0)
        end
    end
    schedule.lastUpdateTime = now
    schedule.lastUpdateCalendarTime = calendarTime
end

function M.flushInactiveSimulation(vehicle, keepSlow)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    local schedule = spec ~= nil and spec.adsUpdateSchedule or nil
    if vehicle == nil or not vehicle.isServer or schedule == nil or not schedule.slow
        or schedule.updating or vehicle:getIsADSImplementExcluded() then
        return
    end

    local now = ADS_ImplementState.getSimulationTime()
    local calendarTime = getLubricationCalendarTime()
    if now > schedule.lastUpdateTime then
        runImplementSimulation(vehicle, schedule, now, true, calendarTime)
    else
        schedule.lastUpdateTime = now
        schedule.lastUpdateCalendarTime = calendarTime
    end
    schedule.lastSampleTime = now
    schedule.lastSampleCalendarTime = calendarTime
    if not keepSlow then
        schedule.inactiveSince, schedule.slow = nil, false
    end
end

function M.updateScheduledSimulation(vehicle, initialDt)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not vehicle.isServer or spec.isExcludedByPlayer then
        return
    end

    local now = ADS_ImplementState.getSimulationTime()
    local schedule = spec.adsUpdateSchedule
    if schedule ~= nil and (schedule.updating or now == schedule.lastSampleTime) then
        return
    end

    local sampleDt = schedule ~= nil and now >= schedule.lastSampleTime
        and (now - schedule.lastSampleTime) or initialDt
    local frontLoader = ADS_ImplementState.isTractorFrontLoader(vehicle)
    local inactive
    if frontLoader then
        local carrier = vehicle:getAttacherVehicle()
        inactive = carrier == nil or carrier.getIsMotorStarted == nil or not carrier:getIsMotorStarted()
        if ADS_Maintenance ~= nil and ADS_Maintenance.isUnderService ~= nil
            and ADS_Maintenance.isUnderService(vehicle) then
            inactive = false
        end
    else
        -- Sample hitch and operating state even between slow ticks so wake-ups stay prompt.
        ADS_ImplementState.updateHitchContext(vehicle)
        ADS_ImplementState.updateOperatingState(vehicle, now, sampleDt)
        inactive = ADS_ImplementState.isSimulationInactive(vehicle)
            and (ADS_Maintenance == nil or ADS_Maintenance.getVehicleSpec(vehicle) == nil
                or not ADS_Maintenance.isUnderService(vehicle))
    end
    -- Sample before the parked simulation flush. Its accumulated idle time
    -- must not be attributed to the first movement after waking up.
    local setup = g_currentMission ~= nil and g_currentMission.adsInitialSetup or nil
    local inputs = setup ~= nil and setup.vehicles[vehicle] or nil
    if inputs ~= nil and inputs.implementRuntimeMs ~= nil and ADS_ImplementState.isOperatingForSetup(vehicle) then
        inputs.implementRuntimeMs = inputs.implementRuntimeMs + math.max(sampleDt or 0, 0)
        if inputs.implementRuntimeMs > ADS_Config.WELCOME.RUNTIME_GRACE_MINUTES * 60000 then
            setup.vehicles[vehicle] = nil
        end
    end
    local isUnderRoof = ADS_VehicleState ~= nil and ADS_VehicleState.isUnderRoof ~= nil
        and (frontLoader or ADS_ImplementState.isSupportedImplement(vehicle))
        and ADS_VehicleState.isUnderRoof(vehicle)
    local calendarTime = getLubricationCalendarTime()
    local config = ADS_Config.MAIN
    local slowDelay = math.max(tonumber(config.INACTIVE_UPDATE_DELAY) or 2000, config.UPDATE_DELAY)
    local inactiveAfter = math.max(tonumber(config.INACTIVE_AFTER) or 30000, 0)

    if schedule == nil or now < schedule.lastSampleTime then
        local resumeInactive = schedule == nil and spec.adsUpdateInactiveOnLoad
            and inactive and slowDelay > config.UPDATE_DELAY
        local idleAge = resumeInactive and inactiveAfter or 0
        schedule = {
            lastUpdateTime = now - math.max(initialDt or 0, 0),
            lastUpdateCalendarTime = calendarTime,
            lastSampleTime = now,
            lastSampleCalendarTime = calendarTime,
            inactiveSince = inactive and now - idleAge or nil,
            slow = resumeInactive,
            slowDelay = slowDelay,
            nextInactiveTime = resumeInactive and now + math.random() * slowDelay or nil,
            weather = getParkedWeather(now)
        }
        spec.isUnderRoof = isUnderRoof
        spec.adsUpdateSchedule = schedule
        spec.adsUpdateInactiveOnLoad = false
        spec.isSimulationInactive = resumeInactive
        runImplementSimulation(vehicle, schedule, now, resumeInactive, calendarTime)
        return
    end

    local weather = schedule.weather
    if inactive then
        weather = getParkedWeather(now)
    end
    if schedule.slow and (not inactive or spec.isUnderRoof ~= isUnderRoof or schedule.weather ~= weather) then
        -- Flush time before the last sample using the previous shelter state.
        runImplementSimulation(vehicle, schedule, schedule.lastSampleTime, true, schedule.lastSampleCalendarTime)
    end
    spec.isUnderRoof = isUnderRoof
    schedule.weather = weather

    if not inactive then
        schedule.inactiveSince, schedule.slow, schedule.nextInactiveTime = nil, false, nil
        runImplementSimulation(vehicle, schedule, now, false, calendarTime)
    else
        schedule.inactiveSince = schedule.inactiveSince or now

        local canSlow = slowDelay > config.UPDATE_DELAY and now - schedule.inactiveSince >= inactiveAfter
        if not schedule.slow or not canSlow then
            runImplementSimulation(vehicle, schedule, now, schedule.slow, calendarTime)
            schedule.nextInactiveTime = canSlow and now + math.random() * slowDelay or nil
            schedule.slow = canSlow
            schedule.slowDelay = slowDelay
        else
            if schedule.slowDelay ~= slowDelay then
                schedule.nextInactiveTime = schedule.lastUpdateTime + slowDelay
                schedule.slowDelay = slowDelay
            end
            if now >= schedule.nextInactiveTime then
                runImplementSimulation(vehicle, schedule, now, true, calendarTime)
                schedule.nextInactiveTime = now + slowDelay - (now - schedule.nextInactiveTime) % slowDelay
            end
        end
    end

    spec.isSimulationInactive = schedule.slow
    schedule.lastSampleTime = now
    schedule.lastSampleCalendarTime = calendarTime
end

-- ==========================================================
--                         SAVEGAME
-- ==========================================================

function M:saveToXMLFile(xmlFile, key, usedModNames)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end

    M.flushInactiveSimulation(self, true)

    -- Vehicle supplies "<vehicle key>.AdvancedDamageSystemImplement" (or namespaced).
    -- ADSImplement is a sibling save section, not a child of that key.
    local vehicleKey = key:gsub("%." .. SPECIALIZATION_NAME .. "$", "")
    if vehicleKey:match("%.vehicle%(%d+%)%.[^%.]+$") ~= nil then
        vehicleKey = vehicleKey:gsub("%.[^%.]+$", "")
    elseif g_currentModName ~= nil and g_currentModName ~= "" then
        local escapedModName = g_currentModName:gsub("([^%w])", "%%%1")
        vehicleKey = vehicleKey:gsub("%." .. escapedModName .. "$", "")
    end
    local saveKey = vehicleKey .. SAVE_SECTION
    xmlFile:setValue(saveKey .. "#isExcludedByPlayer", spec.isExcludedByPlayer == true)

    local schedule = spec.adsUpdateSchedule
    local inactiveMode = (schedule ~= nil and schedule.slow == true)
        or (schedule == nil and spec.adsUpdateInactiveOnLoad == true)
    local isExcluded = self.getIsADSExcluded ~= nil and self:getIsADSExcluded() or self:getIsADSImplementExcluded()
    xmlFile:setValue(saveKey .. "#isSimulationInactive",
        self.isServer == true and not isExcluded and inactiveMode)
    xmlFile:setValue(saveKey .. "#breakdowns", serializeImplementPerformanceState(spec, true))
    if ADS_Consumables ~= nil and ADS_Consumables.saveImplementState ~= nil then
        ADS_Consumables.saveImplementState(self, xmlFile, saveKey)
    end
    if ADS_Components ~= nil and ADS_Components.saveState ~= nil then
        ADS_Components.saveState(self, xmlFile, saveKey)
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.saveState(self, xmlFile, saveKey)
        ADS_Maintenance.saveLog(self, xmlFile, saveKey)
    end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.saveState ~= nil then
        ADS_UsedVehicles.saveState(self, xmlFile, saveKey)
    end
    if ADS_ParkedLeaks ~= nil and ADS_ParkedLeaks.saveState ~= nil then
        ADS_ParkedLeaks.saveState(self, xmlFile, saveKey)
    end
end

-- ==========================================================
--                         NETWORK
-- ==========================================================

local function writeOperationSound(streamId, spec)
    local state = spec.operationSoundLevel or 0
    if state > 0 and spec.operationSoundCue == ADS_Audio.HARD_SURFACE_SCRAPE then
        state = state + HARD_SURFACE_SOUND_OFFSET
    end
    streamWriteUIntN(streamId, state, OPERATION_SOUND_STATE_BITS)
end

local function readOperationSound(streamId, vehicle, spec)
    local state = streamReadUIntN(streamId, OPERATION_SOUND_STATE_BITS)
    if spec == nil then return end
    if state > HARD_SURFACE_SOUND_OFFSET then
        setOperationSound(vehicle, spec, ADS_Audio.HARD_SURFACE_SCRAPE, state - HARD_SURFACE_SOUND_OFFSET)
    elseif state > 0 and state <= OPERATION_SOUND_LEVEL_MAX then
        setOperationSound(vehicle, spec, ADS_Audio.TURN_IN_SOIL_CREAK, state)
    else
        setOperationSound(vehicle, spec, nil, 0)
    end
end

function M:onWriteStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end

    streamWriteString(streamId, tostring(self.uniqueId or ""))
    streamWriteBool(streamId, spec.isExcludedByPlayer == true)
    if streamWriteBool(streamId, spec.operationSoundCue ~= nil) then
        writeOperationSound(streamId, spec)
    end
    if ADS_Consumables ~= nil and ADS_Consumables.writeImplementStream ~= nil then
        ADS_Consumables.writeImplementStream(self, streamId)
    end
    if ADS_Components ~= nil and ADS_Components.writeStream ~= nil then
        ADS_Components.writeStream(self, streamId)
    end
    if ADS_VehiclePerformance ~= nil
        and (ADS_VehiclePerformance.serializeImplementState ~= nil or ADS_VehiclePerformance.serializeDebugEffects ~= nil) then
        streamWriteString(streamId, serializeImplementPerformanceState(spec, false))
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.writeStream(self, streamId)
        ADS_Maintenance.writeLogStream(self, streamId)
    end
    ADS_Utils.markFullStateSent(spec, connection, SYNC_GROUPS)
end

function M:onReadStream(streamId, connection)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil then
        return
    end

    local serverUniqueId = streamReadString(streamId)
    spec.serverUniqueId = serverUniqueId ~= "" and serverUniqueId or nil
    spec.isExcludedByPlayer = streamReadBool(streamId)
    if streamReadBool(streamId) then
        readOperationSound(streamId, self, spec)
    else
        setOperationSound(self, spec, nil, 0)
    end
    if ADS_Consumables ~= nil and ADS_Consumables.readImplementStream ~= nil then
        ADS_Consumables.readImplementStream(self, streamId)
    end
    if ADS_Components ~= nil and ADS_Components.readStream ~= nil then
        ADS_Components.readStream(self, streamId)
    end
    if ADS_VehiclePerformance ~= nil
        and (ADS_VehiclePerformance.deserializeImplementState ~= nil or ADS_VehiclePerformance.deserializeDebugEffects ~= nil) then
        deserializeImplementPerformanceState(self, streamReadString(streamId))
        if ADS_VehiclePerformance.syncImplementNotifications ~= nil then
            ADS_VehiclePerformance.syncImplementNotifications(self, true)
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.readStream(self, streamId)
        ADS_Maintenance.readLogStream(self, streamId)
    end
    if spec.isExcludedByPlayer then
        resetExcludedImplementState(self, spec)
    else
        clearNativeDamage(self)
    end
end

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() or self.spec_AdvancedDamageSystemImplement == nil then
        return
    end

    local spec = self.spec_AdvancedDamageSystemImplement
    local records = ADS_Utils.getSyncRecords(spec, connection, SYNC_GROUPS)
    local getSyncMask = ADS_Utils.getSyncMask
    local isDirty = getSyncMask(spec, records, "exclusion", dirtyMask) ~= 0
    streamWriteBool(streamId, isDirty)
    if isDirty then
        streamWriteBool(streamId, spec.isExcludedByPlayer == true)
    end
    local operationSoundDirty = getSyncMask(spec, records, "operationSound", dirtyMask) ~= 0
    if streamWriteBool(streamId, operationSoundDirty) then
        writeOperationSound(streamId, spec)
    end
    if ADS_Consumables ~= nil and ADS_Consumables.writeImplementUpdateStream ~= nil then
        ADS_Consumables.writeImplementUpdateStream(self, streamId, getSyncMask(spec, records, "consumables", dirtyMask))
    end
    if ADS_Components ~= nil and ADS_Components.writeUpdateStream ~= nil then
        ADS_Components.writeUpdateStream(self, streamId, getSyncMask(spec, records, "components", dirtyMask))
    end
    if ADS_VehiclePerformance ~= nil
        and (ADS_VehiclePerformance.serializeImplementState ~= nil or ADS_VehiclePerformance.serializeDebugEffects ~= nil) then
        local isEffectsDirty = getSyncMask(spec, records, "effects", dirtyMask) ~= 0
        streamWriteBool(streamId, isEffectsDirty)
        if isEffectsDirty then
            streamWriteString(streamId, serializeImplementPerformanceState(spec, false))
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.writeUpdateStream(self, streamId, getSyncMask(spec, records, "maintenance", dirtyMask),
            getSyncMask(spec, records, "inspection", dirtyMask))
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end

    local isDirty = streamReadBool(streamId)
    if isDirty then
        local excluded = streamReadBool(streamId)
        local spec = self.spec_AdvancedDamageSystemImplement
        if spec ~= nil then
            spec.isExcludedByPlayer = excluded
            if excluded then
                resetExcludedImplementState(self, spec)
            else
                clearNativeDamage(self)
                if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
                    ADS_VehiclePerformance.invalidateResolvedEffects(self)
                end
            end
        end
    end
    if streamReadBool(streamId) then
        readOperationSound(streamId, self, self.spec_AdvancedDamageSystemImplement)
    end
    if ADS_Consumables ~= nil and ADS_Consumables.readImplementUpdateStream ~= nil then
        ADS_Consumables.readImplementUpdateStream(self, streamId)
    end
    if ADS_Components ~= nil and ADS_Components.readUpdateStream ~= nil then
        ADS_Components.readUpdateStream(self, streamId)
    end
    if ADS_VehiclePerformance ~= nil
        and (ADS_VehiclePerformance.deserializeImplementState ~= nil or ADS_VehiclePerformance.deserializeDebugEffects ~= nil) then
        local isEffectsDirty = streamReadBool(streamId)
        if isEffectsDirty then
            local serialized = streamReadString(streamId)
            deserializeImplementPerformanceState(self, serialized)
            if ADS_VehiclePerformance.syncImplementNotifications ~= nil then
                ADS_VehiclePerformance.syncImplementNotifications(self, false)
            end
        end
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getVehicleSpec(self) ~= nil then
        ADS_Maintenance.readUpdateStream(self, streamId)
    end
end

function M:setADSImplementPlayerExcluded(excluded)
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil or not self.isServer then
        return false
    end

    local isExcluded = excluded == true
    if spec.isExcludedByPlayer == isExcluded then
        return false
    end

    if isExcluded and ADS_Maintenance ~= nil and ADS_Maintenance.getWorkOrder(self) ~= nil then
        ADS_Maintenance.cancelWorkOrder(self)
    end
    spec.headerLastHarvestTime, spec.headerLastHarvestLoad = nil, nil
    if self.spec_mower and ADS_Mowers then ADS_Mowers.resetActivity(self) end
    spec.isExcludedByPlayer = isExcluded
    spec.isSimulationInactive = false
    spec.adsUpdateSchedule = nil
    spec.adsUpdateInactiveOnLoad = false
    if isExcluded then
        resetExcludedImplementState(self, spec)
    else
        clearNativeDamage(self)
        if ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.invalidateResolvedEffects ~= nil then
            ADS_VehiclePerformance.invalidateResolvedEffects(self)
        end
    end
    if spec.dirtyFlag ~= nil then
        spec.adsSyncRevision_exclusion = (spec.adsSyncRevision_exclusion or 0) + 1
        self:raiseDirtyFlags(spec.dirtyFlag)
    end
    return true
end

--- ADS admission also includes loaders, which use their own simulation profile.
function M:getIsADSExcluded()
    return not (ADS_ImplementState.isSupportedImplement(self) or ADS_ImplementState.isSupportedFrontLoader(self))
end

function M:getIsADSImplementExcluded()
    local spec = self.spec_AdvancedDamageSystemImplement
    return spec ~= nil and spec.isExcludedByPlayer == true
end

-- ==========================================================
--                     IMPLEMENT EFFECTS
-- ==========================================================

function M:getPowerMultiplier(superFunc)
    local base = superFunc ~= nil and (tonumber(superFunc(self)) or 0) or 0
    local spec = self.spec_AdvancedDamageSystemImplement
    if base <= 0 or isImplementEffectsExcluded(self) then
        if spec ~= nil and spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_DRAFT_FORCE_MODIFIER ~= nil then
            local pc = self.spec_powerConsumer
            local maxForce = (pc ~= nil and tonumber(pc.maxForce)) or 0
            spec.effectRuntime.IMPLEMENT_DRAFT_FORCE_MODIFIER = {
                status = "IDLE",
                active = false,
                baseForceKn = 0,
                appliedForceKn = 0,
                maxForceKn = maxForce,
                multiplier = math.max(base, 0)
            }
        end
        return base
    end

    local effect
    if hasCombinedWorkAreas(spec) and not ADS_ImplementState.isCombinedSowingActive(self) then
        effect = ADS_VehiclePerformance.getCombinedWorkEffect(self, "IMPLEMENT_DRAFT_FORCE_MODIFIER", false)
    else
        effect = resolveImplementEffect(self, "IMPLEMENT_DRAFT_FORCE_MODIFIER")
    end
    if effect == nil then
        if spec ~= nil and spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_DRAFT_FORCE_MODIFIER ~= nil then
            spec.effectRuntime.IMPLEMENT_DRAFT_FORCE_MODIFIER = nil
        end
        return base
    end

    local scaled = base * (1 + math.max(tonumber(effect.value) or 0, 0))
    if spec ~= nil then
        local pc = self.spec_powerConsumer
        local maxForce = (pc ~= nil and tonumber(pc.maxForce)) or 0
        spec.effectRuntime = spec.effectRuntime or {}
        spec.effectRuntime.IMPLEMENT_DRAFT_FORCE_MODIFIER = {
            status = "ACTIVE",
            active = true,
            baseForceKn = maxForce * base,
            appliedForceKn = maxForce * scaled,
            maxForceKn = maxForce,
            multiplier = scaled
        }
    end
    return scaled
end

local function getSpeedLimitScale(effect)
    local effects = ADS_Config ~= nil and ADS_Config.VEHICLE_PERFORMANCE ~= nil
        and ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS or nil
    local minFactor = (effects ~= nil and tonumber(effects.MIN_SPEED_LIMIT_FACTOR)) or 0.20
    return math.clamp(1 + (tonumber(effect.value) or 0), minFactor, 1.0)
end

function M:getSpeedLimit(superFunc, onlyIfWorking)
    local speedLimit, doCheckSpeedLimit
    if superFunc ~= nil then
        speedLimit, doCheckSpeedLimit = superFunc(self, onlyIfWorking)
    else
        speedLimit, doCheckSpeedLimit = math.huge, false
    end

    local spec = self.spec_AdvancedDamageSystemImplement
    -- Hydraulic consumers also query this getter for the cutter's work speed.
    -- A road cap here would be scaled again as a hydraulic working limit.
    if (spec and spec.implementCapabilities and spec.implementCapabilities.mower and not self:getIsTurnedOn())
        or (ADS_Headers ~= nil and ADS_Headers.getProfile(self) ~= nil) then
        return speedLimit, doCheckSpeedLimit
    end
    local excluded = isImplementEffectsExcluded(self)

    if excluded
        or not doCheckSpeedLimit
        or speedLimit == nil
        or speedLimit == math.huge
        or speedLimit <= 0 then
        if spec ~= nil and spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER ~= nil then
            spec.effectRuntime.IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = {
                status = "IDLE",
                active = false,
                baseLimitKmh = (speedLimit ~= nil and speedLimit ~= math.huge) and speedLimit or 0,
                appliedLimitKmh = (speedLimit ~= nil and speedLimit ~= math.huge) and speedLimit or 0
            }
        end
        return speedLimit, doCheckSpeedLimit
    end

    local id = "IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER"
    local effect
    if isFrontHopper(spec) then
        effect = hopperEffect(self, id, false)
    else
        local sowing = self.spec_sowingMachine
        local combined = hasCombinedWorkAreas(spec)
        if combined then
            effect = ADS_VehiclePerformance.getCombinedWorkEffect(self, id, false)
            if not ADS_ImplementState.isCombinedSowingActive(self) then sowing = nil end
        else
            effect = resolveImplementEffect(self, id)
        end
        if sowing and combined then
            local seedEffect = ADS_VehiclePerformance.getCombinedWorkEffect(self, id, true)
            if seedEffect and (not effect or seedEffect.value < effect.value) then effect = seedEffect end
        end
        local hopper = sowing and seedHopper(self, sowing, sowing.workAreaParameters)
        local external = hopper and hopperEffect(hopper, id, true)
        if external and (not effect or external.value < effect.value) then effect = external end
    end
    if effect == nil then
        if spec ~= nil and spec.effectRuntime ~= nil and spec.effectRuntime.IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER ~= nil then
            spec.effectRuntime.IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = nil
        end
        return speedLimit, doCheckSpeedLimit
    end

    -- The native limit may already include a slower tool further down the hitch.
    local baseLimit = speedLimit
    if spec and spec.implementCapabilities and spec.implementCapabilities.mower then
        local raw = self.getRawSpeedLimit and self:getRawSpeedLimit() or self.speedLimit
        if raw and raw > 0 then baseLimit = raw end
    end
    local appliedLimit = math.min(speedLimit, baseLimit * getSpeedLimitScale(effect))
    if spec ~= nil then
        spec.effectRuntime = spec.effectRuntime or {}
        spec.effectRuntime.IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER = {
            status = "ACTIVE",
            active = true,
            baseLimitKmh = baseLimit,
            appliedLimitKmh = appliedLimit
        }
    end
    return appliedLimit, doCheckSpeedLimit
end

function M:isAttachAllowed(superFunc, farmId, attacherVehicle)
    if ADS_Maintenance ~= nil and ADS_Maintenance.getHeaderWorkOrder ~= nil
        and ADS_Maintenance.getHeaderWorkOrder(self) ~= nil then
        return false, g_i18n:getText("ads_work_order_header_hitch_blocked")
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getFrontLoaderWorkOrder ~= nil
        and ADS_Maintenance.getFrontLoaderWorkOrder(self) ~= nil then
        return false, g_i18n:getText("ads_work_order_loader_hitch_blocked")
    end
    if not isImplementEffectsExcluded(self)
        and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.getImplementDismantledAttachWarning ~= nil then
        local warning = ADS_VehiclePerformance.getImplementDismantledAttachWarning(self)
        if warning ~= nil then
            return false, warning
        end
    end
    if superFunc ~= nil then
        return superFunc(self, farmId, attacherVehicle)
    end
    return true, nil
end

function M:isDetachAllowed(superFunc)
    if ADS_Maintenance ~= nil and ADS_Maintenance.getHeaderWorkOrder ~= nil
        and ADS_Maintenance.getHeaderWorkOrder(self) ~= nil then
        return false, g_i18n:getText("ads_work_order_header_hitch_blocked"), true
    end
    if ADS_Maintenance ~= nil and ADS_Maintenance.getFrontLoaderWorkOrder ~= nil
        and ADS_Maintenance.getFrontLoaderWorkOrder(self) ~= nil then
        return false, g_i18n:getText("ads_work_order_loader_hitch_blocked"), true
    end
    return superFunc(self)
end

function M:getAllowsLowering(superFunc)
    -- Feederhouse lift belongs to the combine, even with a failed reel cylinder.
    if ADS_Headers ~= nil and ADS_Headers.getProfile(self) ~= nil then return superFunc(self) end
    if not isImplementEffectsExcluded(self) and ADS_VehiclePerformance ~= nil then
        local attachWarning = ADS_VehiclePerformance.getImplementDismantledAttachWarning ~= nil
            and ADS_VehiclePerformance.getImplementDismantledAttachWarning(self) or nil
        if attachWarning ~= nil then
            return false, attachWarning
        end
        local hydWarning = ADS_VehiclePerformance.getImplementDismantledHydraulicWarning ~= nil
            and ADS_VehiclePerformance.getImplementDismantledHydraulicWarning(self) or nil
        if hydWarning ~= nil then
            return false, hydWarning
        end
    end
    if superFunc ~= nil then
        return superFunc(self)
    end
    return true, nil
end

function M:getIsFoldAllowed(superFunc, direction, onAiTurnOn)
    if not isImplementEffectsExcluded(self)
        and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.getImplementDismantledHydraulicWarning ~= nil then
        local warning = ADS_VehiclePerformance.getImplementDismantledHydraulicWarning(self)
        if warning ~= nil then
            return false, warning
        end
    end
    if superFunc ~= nil then
        return superFunc(self, direction, onAiTurnOn)
    end
    return true, nil
end

function M:getIsPlowRotationAllowed(superFunc)
    if not isImplementEffectsExcluded(self)
        and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics(self) then
        return false
    end
    if superFunc ~= nil then
        return superFunc(self)
    end
    return true
end

function M:getCanTogglePlowRotation(superFunc)
    if not isImplementEffectsExcluded(self)
        and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics(self) then
        return false
    end
    if superFunc ~= nil then
        return superFunc(self)
    end
    return true
end

function M:getIsMovingToolActive(superFunc, movingTool)
    if not isImplementEffectsExcluded(self)
        and ADS_VehiclePerformance ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics ~= nil
        and ADS_VehiclePerformance.hasImplementDismantledHydraulics(self) then
        return false
    end
    if superFunc ~= nil then
        return superFunc(self, movingTool)
    end
    return true
end

local function getTurnOnBlockWarning(self)
    if self.spec_mower and ADS_Mowers and ADS_Mowers.getProfile(self) then
        return ADS_Mowers.getBlockWarning(self)
            or ADS_VehiclePerformance.getImplementDismantledAttachWarning(self)
            or ADS_VehiclePerformance.getImplementDismantledHydraulicWarning(self)
    end
    if ADS_Headers ~= nil and ADS_Headers.getProfile(self) ~= nil then
        return ADS_Headers.getBlockWarning(self)
    end
    if isImplementEffectsExcluded(self) or ADS_VehiclePerformance == nil then return nil end
    if hasCombinedWorkAreas(self.spec_AdvancedDamageSystemImplement) then
        -- These implements engage soil tools by lowering them. The turn-on
        -- control powers the seeding kit only.
        return ADS_VehiclePerformance.getCombinedWorkWarning(self, true)
    end
    if ADS_VehiclePerformance.getImplementDismantledBlockWarning ~= nil then
        return ADS_VehiclePerformance.getImplementDismantledBlockWarning(self)
    end
end

function M:getCanBeTurnedOn(superFunc)
    if getTurnOnBlockWarning(self) ~= nil then
        return false
    end
    if superFunc ~= nil then
        return superFunc(self)
    end
    return true
end

function M:getTurnedOnNotAllowedWarning(superFunc)
    local warning = getTurnOnBlockWarning(self)
    if warning ~= nil then
        return warning
    end
    if superFunc ~= nil then
        return superFunc(self)
    end
    return nil
end

-- Duty cycle of an interrupted work area and the width of its untreated strip,
-- shared by the work itself and by the recorded reading.
local function getSkipSettings(effect)
    local cfg = (ADS_Config ~= nil and ADS_Config.VEHICLE_PERFORMANCE ~= nil
        and ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS ~= nil
        and ADS_Config.VEHICLE_PERFORMANCE.IMPLEMENT_EFFECTS.WORK_AREA_SKIP)
        or {}
    local value = math.clamp(tonumber(effect.value) or 0, 0, 1)
    local metadata = type(effect.metadata) == "table" and effect.metadata or {}
    local mode = math.floor(tonumber(metadata.mode) or tonumber(cfg.DEFAULT_MODE) or 0)
    local periodMs = math.max(tonumber(metadata.period) or tonumber(cfg.DEFAULT_PERIOD_MS) or 1400, 250)
    local durationMs = math.max(tonumber(metadata.duration) or tonumber(cfg.DEFAULT_DURATION_MS) or 450, 80)
    local combinedStripWidth = math.clamp(value * (tonumber(cfg.COMBINED_STRIP_SCALE) or 0.50),
        tonumber(cfg.COMBINED_STRIP_MIN) or 0.05, tonumber(cfg.COMBINED_STRIP_MAX) or 0.85)
    return {
        cfg = cfg, value = value, metadata = metadata, mode = mode,
        periodMs = periodMs, durationMs = durationMs,
        workDurationMs = math.max(periodMs * (1.25 - 0.85 * value), 250),
        skipDurationMs = durationMs * (0.65 + 0.70 * value),
        stripWidth = mode == 2 and combinedStripWidth or mode == 0 and value or 0,
        isFullSkip = value >= (tonumber(cfg.FULL_SKIP_THRESHOLD) or 0.99)
    }
end

-- Share of the area an interrupted operation still covers, 1 when sound.
local function estimateInterruption(effect)
    local result = {workedShare = 1, hasStrip = false, hasGaps = false}
    local skip = getSkipSettings(effect)
    if skip.isFullSkip then
        result.workedShare = 0
    elseif skip.value > 0.0001 then
        result.hasStrip = skip.stripWidth > 0
        result.hasGaps = skip.mode == 1 or skip.mode == 2
        result.workedShare = 1 - skip.stripWidth
        if result.hasGaps then
            result.workedShare = result.workedShare * skip.workDurationMs
                / (skip.workDurationMs + skip.skipDurationMs)
        end
    end
    return result
end

--- Field performance implied by a recorded effect snapshot, for the workshop
--- readings. Ratios are 1 when sound, `soilWork` and `sowing` differ only where
--- the machine records them apart. The oil loss is the share of the
--- tractor's tank lost over one service interval at the reference burn rate.
function M.estimatePerformance(activeEffects)
    local function getEffect(effectId)
        local effect = activeEffects ~= nil and activeEffects[effectId] or nil
        return type(effect) == "table" and tonumber(effect.value) ~= nil and effect or {value = 0}
    end
    local result = {
        workSpeedRatio = getSpeedLimitScale(getEffect("IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER")),
        draftRatio = 1 + math.max(getEffect("IMPLEMENT_DRAFT_FORCE_MODIFIER").value, 0),
        sidePull = math.min(math.abs(getEffect("IMPLEMENT_SIDE_PULL").value), 1),
        hydraulicRatio = 1 + math.clamp(getEffect("IMPLEMENT_HYDRAULIC_SPEED_MODIFIER").value, -1, 0),
        oilLoss = math.clamp(getEffect("IMPLEMENT_HYDRAULIC_LEAK_RATE").value
            * ADS_Config.CONSUMABLES.HYDRAULIC_OIL_BURN_RATE, 0, 1),
        seedUsageRatio = 1 + math.clamp(getEffect("IMPLEMENT_SEED_USAGE_MODIFIER").value, 0, 2)
    }
    local interruption = getEffect("IMPLEMENT_WORK_AREA_SKIP")
    result.soilWork = estimateInterruption(interruption)
    result.sowing = result.soilWork
    local metadata = type(interruption.metadata) == "table" and interruption.metadata or {}
    if metadata.seedValue ~= nil then
        result.sowing = estimateInterruption({value = metadata.seedValue, metadata = {
            mode = metadata.seedMode, period = metadata.seedPeriod, duration = metadata.seedDuration}})
    end
    return result
end

local function processAreaWithSkip(self, superFunc, workArea, dt, spec, effect, timerOwner, isCombinedSowing)
    local timerKey = isCombinedSowing and timerOwner == spec and "adsSowingWorkAreaSkipState" or "adsWorkAreaSkipState"
    local value = effect ~= nil and math.clamp(tonumber(effect.value) or 0, 0, 1) or 0
    if effect == nil or value <= 0.0001 then
        timerOwner[timerKey] = nil
        markWorkAreaSkipIdle(spec, isCombinedSowing)
        return superFunc(self, workArea, dt)
    end

    local skip = getSkipSettings(effect)
    local cfg, mode, stripWidth = skip.cfg, skip.mode, skip.stripWidth
    local periodMs, durationMs = skip.periodMs, skip.durationMs
    local pos = math.clamp(tonumber(skip.metadata.pos) or tonumber(cfg.DEFAULT_POS) or 0.5, 0, 1)

    spec.effectRuntime = spec.effectRuntime or {}
    spec.adsWorkAreaSkipRuntimeSowing = isCombinedSowing

    if skip.isFullSkip then
        timerOwner[timerKey] = nil
        spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP = {
            status = "SKIP",
            timer = 0,
            mode = mode,
            pos = pos,
            stripWidth = 1
        }
        return 0, 0
    end

    local skipState = timerOwner[timerKey]
    if mode == 1 or mode == 2 then
        local now = (ADS_ImplementState ~= nil and ADS_ImplementState.getSimulationTime ~= nil)
            and ADS_ImplementState.getSimulationTime()
            or ((g_currentMission ~= nil and g_currentMission.time) or g_time or 0)
        local workDurationMs, skipDurationMs = skip.workDurationMs, skip.skipDurationMs
        if timerOwner ~= spec and self.operatingTime ~= nil then
            -- All sections and late joiners share the drill's operating clock.
            -- Keep the period stable as progressive damage changes the duty cycle.
            local cycle = periodMs + durationMs
            local phase = self.operatingTime % cycle
            local work = cycle * workDurationMs / (workDurationMs + skipDurationMs)
            skipState = skipState or {}
            skipState.phase = phase < work and "WORK" or "SKIP"
            skipState.timerMs = (phase < work and work or cycle) - phase
            timerOwner[timerKey] = skipState
        elseif skipState == nil then
            skipState = {
                phase = "WORK",
                timerMs = workDurationMs,
                lastUpdateTime = now
            }
            timerOwner[timerKey] = skipState
        elseif now ~= skipState.lastUpdateTime then
            local elapsedMs = math.max(tonumber(dt) or (now - skipState.lastUpdateTime), 0)
            skipState.lastUpdateTime = now
            skipState.timerMs = skipState.timerMs - elapsedMs
            while skipState.timerMs <= 0 do
                if skipState.phase == "WORK" then
                    skipState.phase = "SKIP"
                    skipState.timerMs = skipState.timerMs + skipDurationMs
                else
                    skipState.phase = "WORK"
                    skipState.timerMs = skipState.timerMs + workDurationMs
                end
            end
        end

        if skipState.phase == "SKIP" then
            spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP = {
                status = "BOUNCING",
                timer = math.max(skipState.timerMs, 0),
                mode = mode,
                pos = pos,
                stripWidth = stripWidth
            }
            return 0, 0
        end
    else
        timerOwner[timerKey] = nil
        skipState = nil
    end

    if mode == 0 or mode == 2 then
        if workArea.start == nil or workArea.width == nil or workArea.height == nil or getWorldTranslation == nil then
            return superFunc(self, workArea, dt)
        end

        local sx, sy, sz = getWorldTranslation(workArea.start)
        local wx, wy, wz = getWorldTranslation(workArea.width)
        local hx, hy, hz = getWorldTranslation(workArea.height)
        local dxW, dyW, dzW = wx - sx, wy - sy, wz - sz
        local dxH, dyH, dzH = hx - sx, hy - sy, hz - sz

        if (dxW * dxW + dyW * dyW + dzW * dzW) < 1e-6 then
            return superFunc(self, workArea, dt)
        end

        local proxyNodes = ensureWorkAreaProxyNodes(spec)
        if proxyNodes == nil then
            return superFunc(self, workArea, dt)
        end
        local proxyArea = getWorkAreaProxyTable(spec, workArea, proxyNodes)

        local gapA = math.clamp(pos - stripWidth * 0.5, 0, 1 - stripWidth)
        local gapB = math.clamp(gapA + stripWidth, gapA, 1)
        local minFrac = tonumber(cfg.MIN_SEGMENT_FRACTION) or 0.02
        local totalChanged, totalArea = 0, 0

        local function runSegment(u0, u1)
            local pxS, pyS, pzS = sx + dxW * u0, sy + dyW * u0, sz + dzW * u0
            local pxW, pyW, pzW = sx + dxW * u1, sy + dyW * u1, sz + dzW * u1
            local pxH, pyH, pzH = pxS + dxH, pyS + dyH, pzS + dzH
            setWorkAreaNodeWorldPos(proxyNodes.start, pxS, pyS, pzS)
            setWorkAreaNodeWorldPos(proxyNodes.width, pxW, pyW, pzW)
            setWorkAreaNodeWorldPos(proxyNodes.height, pxH, pyH, pzH)
            local changed, area = superFunc(self, proxyArea, dt)
            totalChanged = totalChanged + (tonumber(changed) or 0)
            totalArea = totalArea + (tonumber(area) or 0)
        end

        if gapA > minFrac then
            runSegment(0, gapA)
        end
        if (1 - gapB) > minFrac then
            runSegment(gapB, 1)
        end

        spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP = {
            status = mode == 2 and "COMBINED" or "STRIP",
            timer = skipState ~= nil and math.max(skipState.timerMs, 0) or 0,
            mode = mode,
            pos = pos,
            stripWidth = stripWidth
        }
        return totalChanged, totalArea
    end

    spec.effectRuntime.IMPLEMENT_WORK_AREA_SKIP = {
        status = "WORK",
        timer = skipState ~= nil and math.max(skipState.timerMs, 0) or 0,
        mode = mode,
        pos = pos,
        stripWidth = 0
    }
    return superFunc(self, workArea, dt)
end

function M:processSoilWorkArea(superFunc, workArea, dt)
    if superFunc == nil then
        return 0, 0
    end
    local spec = self.spec_AdvancedDamageSystemImplement
    if spec == nil or workArea == nil or isImplementEffectsExcluded(self) then
        return superFunc(self, workArea, dt)
    end

    if self.isUnderService ~= nil and self:isUnderService() then
        return 0, 0
    end

    local sowing = self.spec_sowingMachine
    local isSowing = sowing ~= nil and ADS_ImplementState.isSowingWorkArea(workArea)
    local isCombined = hasCombinedWorkAreas(spec)
    local isCombinedSowing = isCombined and isSowing
    local effect
    if isCombined then
        if ADS_VehiclePerformance.hasCombinedWorkBlock(self, isSowing) then return 0, 0 end
        if isCombinedSowing and not ADS_ImplementState.isCombinedSowingActive(self) then
            return processAreaWithSkip(self, superFunc, workArea, dt, spec, nil, spec, true)
        end
        effect = ADS_VehiclePerformance.getCombinedWorkEffect(self, "IMPLEMENT_WORK_AREA_SKIP", isSowing)
    else
        if ADS_Components ~= nil and ADS_Components.hasDismantledComponent(self) then return 0, 0 end
        effect = resolveImplementEffect(self, "IMPLEMENT_WORK_AREA_SKIP")
    end
    local supply
    if isSowing then
        supply = prepareHopperSupply(self, spec, sowing)
        if supply and supply.seedFailure then return 0, 0 end
        if self.isServer then applyImplementSeedUsageModifier(self, spec, supply and supply.seed) end
    end
    local timerOwner = spec
    if supply then
        -- A following roller/cultivator area must not reset the seed interruption.
        local skip = supply.seedSkip
        if skip and (not effect or skip.value > effect.value) then
            effect, timerOwner = skip, supply
        else
            supply.adsWorkAreaSkipState = nil
        end
        if supply.suppressFertilizer then
            local spray = self.spec_sprayer.workAreaParameters
            local level = spray.sprayFillLevel
            spray.sprayFillLevel = 0
            local changed, area = processAreaWithSkip(self, superFunc, workArea, dt, spec, effect, timerOwner,
                isCombinedSowing)
            spray.sprayFillLevel = level
            return changed, area
        end
    end
    return processAreaWithSkip(self, superFunc, workArea, dt, spec, effect, timerOwner, isCombinedSowing)
end

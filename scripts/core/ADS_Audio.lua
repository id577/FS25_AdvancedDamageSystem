-- ==========================================================
--                  ADVANCED DAMAGE SYSTEM
--                         AUDIO API
-- ==========================================================
-- Dedicated hosts register definitions but never load or play samples.
-- Implement cues load on the first audible event and live until implement deletion.
-- The server chooses a stone cue variant by size; the sound manager varies pitch and gain per playback.
-- Continuous operation sounds follow the replicated soil-turn or hard-surface drag intensity.
-- Each room heater owns its size-specific blower loop. Switches, instrument
-- buttons and the EM-100 door use positional one-shots shared across instances.
-- The operator hears the wrench locally. Equipment installation and removal
-- have their own completion samples independent of loose items and vehicle parts.
-- Fan layers load with ADS-only gain and source settings; vehicle sound XML
-- and model volume factors cannot alter their common playback profile.
-- One-shot playback can repeat a cue without changing its normal loop count.

ADS_Audio = ADS_Audio or {}
local M = ADS_Audio

local SOUND_XML = "sounds/ads_sounds.xml"
local modDirectory = g_currentModDirectory
local modName = g_currentModName
local registry = {}
local reportedLoadFailures = {}

local function reportLoadFailure(key, message, ...)
    if reportedLoadFailures[key] then
        return
    end
    reportedLoadFailures[key] = true

    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning(message, ...)
    else
        print(string.format("Warning: " .. message, ...))
    end
end

-- Register a logical sound.  Definitions are intentionally data-only so new
-- components can add sounds without duplicating loading/playback code.
function M.register(definition)
    if type(definition) ~= "table" or definition.id == nil then
        return false
    end
    local id = tostring(definition.id)
    if registry[id] == nil then
        registry[id] = definition
    end
    return true
end

function M.getDefinition(id)
    return registry[id]
end

local function getXmlFile()
    if loadXMLFile == nil or modDirectory == nil then
        return nil
    end
    return loadXMLFile("adsAudio", modDirectory .. SOUND_XML)
end

local function getSampleName(definition, variant)
    if variant ~= nil and type(definition.variants) == "table" then
        if variant == "random" then
            variant = math.random(#definition.variants)
        end
        local value = definition.variants[variant]
        if value ~= nil then
            return value
        end
    end
    return definition.xmlKey or definition.sample or definition.id
end

-- Owners loading several tool kinds at once (the oil gun: canister pour
-- sounds plus its own pump) name them in a set instead of a single string.
local function ownerMatchesToolKind(owner, toolKind)
    if toolKind == nil then
        return true
    end
    if owner.toolKind == toolKind or owner.adsAudioToolKind == toolKind then
        return true
    end
    return type(owner.adsAudioToolKind) == "table" and owner.adsAudioToolKind[toolKind] == true
end

local function loadSamples(owner, scope, audioGroup, onlyId)
    if owner == nil or g_soundManager == nil then
        return nil
    end
    local samples = {}
    local xmlFile = getXmlFile()
    if xmlFile == nil then
        reportLoadFailure(
            "xml",
            "[ADS_AUDIO] Unable to load sound XML '%s'.",
            tostring(modDirectory) .. SOUND_XML
        )
        return samples
    end
    -- The XML belongs to ADS, so its relative file paths must resolve from
    -- the mod directory rather than from a vehicle/tool asset directory.
    -- Components may opt into another root through audioBaseDirectory.
    local baseDirectory = owner.audioBaseDirectory or modDirectory
    local rootNode = owner.rootNode or owner.components
    -- Hand tool i3dMappings use component notation ("0>1|0"), which
    -- I3DUtil only resolves against a components table, not a root node.
    if scope == "tool" and type(owner.components) == "table" then
        rootNode = owner.components
    end
    for id, definition in pairs(registry) do
        if (onlyId == nil or onlyId == id) and definition.scope == scope and ownerMatchesToolKind(owner, definition.toolKind) then
            local names = definition.variants or {getSampleName(definition)}
            for _, name in ipairs(names) do
                local sample
                if definition.is2D then
                    sample = g_soundManager:loadSample2DFromXML(xmlFile, "sounds", name, definition.baseDirectory or baseDirectory, 1, audioGroup or definition.audioGroup or AudioGroup.GUI)
                else
                    local modifierTarget = owner
                    if definition.useVehicleVolumeFactor == false then
                        -- Isolate creation too, rather than correcting only the
                        -- gain after model-specific settings have been loaded.
                        modifierTarget = nil
                    end
                    sample = g_soundManager:loadSampleFromXML(xmlFile, "sounds", name, definition.baseDirectory or baseDirectory, rootNode, definition.linkNode or 1, audioGroup or definition.audioGroup or AudioGroup.VEHICLE, owner.i3dMappings, modifierTarget)
                end
                if sample ~= nil then
                    if definition.useVehicleVolumeFactor == false then
                        -- Preserve runtime ownership without inheriting the
                        -- vehicle's external sound definitions or volume gain.
                        sample.modifierTargetObject = owner
                        sample.volumeScale = getXMLFloat(xmlFile, "sounds." .. name .. "#volumeScale") or 1
                    end
                    -- Samples are keyed by XML name to preserve the legacy API.
                    -- Logical IDs are resolved to these names at playback time;
                    -- keeping one key per handle also makes deletion safe.
                    samples[name] = sample
                else
                    reportLoadFailure(
                        scope .. ":" .. tostring(name),
                        "[ADS_AUDIO] Unable to load sample '%s' for logical sound '%s' (scope '%s').",
                        tostring(name),
                        tostring(id),
                        tostring(scope)
                    )
                end
            end
        end
    end
    if delete ~= nil then
        delete(xmlFile)
    end
    return samples
end

function M.loadVehicleSamples(vehicle)
    if ADS_Utils.isHeadlessServer() then return nil end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then return nil end
    if vehicle.isClient ~= true then
        return spec.samples
    end
    spec.samples = spec.samples or {}
    local loaded = loadSamples(vehicle, "vehicle", AudioGroup.VEHICLE)
    if loaded ~= nil then
        for key, sample in pairs(loaded) do spec.samples[key] = sample end
    end
    return spec.samples
end

function M.releaseVehicleSamples(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec ~= nil and spec.samples ~= nil and g_soundManager ~= nil then
        g_soundManager:deleteSamples(spec.samples)
        spec.samples = nil
    end
end

function M.loadGlobalSamples()
    if ADS_Utils.isHeadlessServer() then return nil end
    M.samples = M.samples or {}
    local loaded = loadSamples({audioBaseDirectory = modDirectory}, "global2D", AudioGroup.GUI)
    if loaded ~= nil then for key, sample in pairs(loaded) do M.samples[key] = sample end end
    return M.samples
end

-- One-shots at a place in the world. The item itself is hidden or deleted when it
-- is taken, so each sound has a scene node of its own, created on first use.
local worldSounds = {}

--- Client: plays a "world" sound at the node's current position. A repeat within
--- guardMs belongs to the same action and stays silent.
function M.playAt(id, node, guardMs)
    if g_soundManager == nil or ADS_Utils.isHeadlessServer() or node == nil or node == 0
        or g_currentMission == nil or g_currentMission.isMissionStarted == false then return false end
    local owner, now = worldSounds[id], g_time or 0
    if owner == nil then
        owner = {rootNode = createTransformGroup("adsWorldSound")}
        link(getRootNode(), owner.rootNode)
        -- linkNode "0" of the sound XML is the first child of the owner's root.
        link(owner.rootNode, createTransformGroup("sound"))
        owner.adsAudio = {samples = loadSamples(owner, "world", AudioGroup.VEHICLE, id)}
        worldSounds[id] = owner
    elseif guardMs ~= nil and now - owner.playedAt < guardMs then
        return false
    end
    owner.playedAt = now
    setWorldTranslation(owner.rootNode, getWorldTranslation(node))
    return M.play(owner, id)
end

function M.releaseGlobalSamples()
    for _, owner in pairs(worldSounds) do
        if g_soundManager ~= nil then g_soundManager:deleteSamples(owner.adsAudio.samples) end
        delete(owner.rootNode)
    end
    worldSounds = {}
    if M.samples ~= nil and g_soundManager ~= nil then
        g_soundManager:deleteSamples(M.samples)
        M.samples = nil
    end
end

function M.loadToolSamples(handTool)
    if ADS_Utils.isHeadlessServer() then return nil end
    if handTool == nil or handTool.isClient ~= true then
        return nil
    end
    local spec = handTool ~= nil and handTool.adsAudio or nil
    if spec == nil then
        spec = {}; if handTool ~= nil then handTool.adsAudio = spec end
    end
    -- ADS_HandTools sets the resolved kind before loading. Keep it when the
    -- audio state has not been initialized yet, otherwise a nil value would
    -- filter out all tool-specific definitions.
    if handTool ~= nil then
        handTool.adsAudioToolKind = spec.toolKind or handTool.adsAudioToolKind or handTool.toolKind
    end
    spec.samples = loadSamples(handTool, "tool", AudioGroup.VEHICLE) or {}
    -- Legacy ADS_HandTools keys (without the XML suffix) remain available.
    local aliases = {
        airBlower = "airBlowerTool",
        airBlowerAirResistance = "airBlowerAirResistanceTool",
        greaseGun = "greaseGunTool",
        jumperCablesConnect = "jumperCablesConnectTool",
        jumperCablesDisconnect = "jumperCablesDisconnectTool",
        jumperCablesSparks = "jumperCablesSparksTool"
    }
    for legacyName, xmlName in pairs(aliases) do
        if spec.samples[xmlName] ~= nil then
            spec.samples[legacyName] = spec.samples[xmlName]
        end
    end
    -- Keep the hand-tool specialization's legacy table in sync while callers
    -- migrate to ADS_Audio.  The key is the same one used by ADS_HandTools.
    if handTool ~= nil and modName ~= nil then
        local legacySpec = handTool["spec_" .. modName .. ".adsHandTools"]
        if legacySpec ~= nil then
            legacySpec.samples = spec.samples
        end
    end
    return spec.samples
end

function M.releaseToolSamples(handTool)
    local spec = handTool ~= nil and handTool.adsAudio or nil
    if spec == nil and handTool ~= nil and modName ~= nil then
        spec = {samples = handTool["spec_" .. modName .. ".adsHandTools"] and handTool["spec_" .. modName .. ".adsHandTools"].samples}
    end
    if spec ~= nil and spec.samples ~= nil and g_soundManager ~= nil then
        local uniqueSamples = {}
        for _, sample in pairs(spec.samples) do
            if sample ~= nil then uniqueSamples[sample] = true end
        end
        for sample in pairs(uniqueSamples) do
            g_soundManager:deleteSample(sample)
        end
        spec.samples = nil
    end
end

local function resolveSample(owner, id, options)
    if ADS_Utils.isHeadlessServer() then return nil end
    -- Detachable loaders share the current carrier's loaded boom-pivot sample.
    if id == "vehicle.boomPivot" and ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader(owner) then
        local tractor = owner.getAttacherVehicle ~= nil and owner:getAttacherVehicle() or nil
        if tractor == nil or ADS_ImplementState.getAttachedFrontLoader(tractor) ~= owner then return nil end
        owner = tractor
    end
    local definition = registry[id]
    local samples
    if owner == nil then
        samples = M.samples
    elseif definition ~= nil and definition.scope == "tool" and owner.adsAudio ~= nil and owner.adsAudio.samples ~= nil then
        -- A self-propelled service station owns vehicle and tool samples at the same time.
        samples = owner.adsAudio.samples
    elseif owner.spec_AdvancedDamageSystem ~= nil then
        -- Vehicle samples remain in the legacy specialization table during
        -- migration; loop state is kept separately in owner.adsAudio.
        samples = owner.spec_AdvancedDamageSystem.samples
    elseif owner.adsAudio ~= nil then
        samples = owner.adsAudio.samples
    end
    if definition ~= nil and options ~= nil and options.variant ~= nil then
        local name = getSampleName(definition, options.variant)
        return samples ~= nil and samples[name] or nil
    end
    return samples ~= nil and definition ~= nil and samples[getSampleName(definition)] or (samples ~= nil and samples[id] or nil)
end

function M.play(owner, id, options)
    if g_soundManager == nil then return false end
    local sample = resolveSample(owner, id, options)
    if sample == nil then return false end
    if options ~= nil and options.volume ~= nil and g_soundManager.setSampleVolumeOffset ~= nil then g_soundManager:setSampleVolumeOffset(sample, options.volume) end
    if options ~= nil and options.pitch ~= nil and g_soundManager.setSamplePitchOffset ~= nil then g_soundManager:setSamplePitchOffset(sample, options.pitch) end
    if g_soundManager.playSample == nil then return false end
    -- SoundManager reads loops synchronously. A startup pair shares its
    -- sample with the single warning, so scope the override to this play.
    local loops = sample.loops
    if options and options.loops ~= nil then sample.loops = options.loops end
    g_soundManager:playSample(sample)
    if options and options.loops ~= nil then sample.loops = loops end
    return true
end

function M.play2D(id, options)
    return M.play(nil, id, options)
end

function M.getPlaybackElapsed(owner, id, options)
    local sample = resolveSample(owner, id, options)
    if getSamplePlayTimeLeft == nil or sample == nil or sample.soundSample == nil
        or sample.soundSample == 0 or sample.duration == nil or sample.duration <= 0 then return nil end
    local remaining = getSamplePlayTimeLeft(sample.soundSample)
    if remaining ~= nil and remaining > 0 then
        return math.max(sample.duration - remaining, 0)
    end
end

function M.playRandom(owner, id, options)
    options = options or {}; options.variant = "random"
    return M.play(owner, id, options)
end

function M.isPlaying(owner, id, options)
    local sample = resolveSample(owner, id, options)
    return sample ~= nil and g_soundManager ~= nil
        and g_soundManager.getIsSamplePlaying ~= nil
        and g_soundManager:getIsSamplePlaying(sample) == true
end

function M.setVolume(owner, id, volume, options)
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil or g_soundManager.setSampleVolumeOffset == nil then
        return false
    end
    g_soundManager:setSampleVolumeOffset(sample, tonumber(volume) or 0)
    return true
end

function M.stop(owner, id, options)
    local sample = resolveSample(owner, id, options)
    if sample ~= nil and g_soundManager ~= nil and g_soundManager.stopSample ~= nil then g_soundManager:stopSample(sample); return true end
    return false
end

function M.updateLoop(owner, id, options)
    options = options or {}
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil then return false end
    if options.volume ~= nil and g_soundManager.setSampleVolumeOffset ~= nil then g_soundManager:setSampleVolumeOffset(sample, options.volume) end
    if options.pitch ~= nil and g_soundManager.setSamplePitchOffset ~= nil then g_soundManager:setSamplePitchOffset(sample, options.pitch) end
    if options.volumeScale ~= nil then
        if sample.adsOriginalVolumeScale == nil then
            sample.adsOriginalVolumeScale = tonumber(sample.volumeScale) or 1
        end
        sample.volumeScale = sample.adsOriginalVolumeScale * (tonumber(options.volumeScale) or 0)
    end
    if options.loops ~= nil then
        if sample.adsOriginalLoops == nil then
            sample.adsOriginalLoops = tonumber(sample.loops) or 1
        end
        sample.loops = options.loops
    end
    local state = nil
    if owner ~= nil then
        owner.adsAudio = owner.adsAudio or {samples = {}}
        owner.adsAudio.loops = owner.adsAudio.loops or {}
        state = owner.adsAudio.loops[id] or {playing = false}
        owner.adsAudio.loops[id] = state
    end
    if options.active == false then
        if state ~= nil then state.playing = false end
        return M.stop(owner, id)
    end
    local isPlaying = state ~= nil and state.playing == true
    if g_soundManager.getIsSamplePlaying ~= nil then
        isPlaying = g_soundManager:getIsSamplePlaying(sample) == true
    end
    if not isPlaying and g_soundManager.playSample ~= nil then
        g_soundManager:playSample(sample)
    end
    if state ~= nil then state.playing = true end
    return true
end

function M.resetLoop(owner, id)
    M.updateLoop(owner, id, {active = false, volume = 0, pitch = 0})
    local sample = resolveSample(owner, id)
    if sample ~= nil and sample.adsOriginalLoops ~= nil then
        sample.loops = sample.adsOriginalLoops
    end
    if sample ~= nil and sample.adsOriginalVolumeScale ~= nil then
        sample.volumeScale = sample.adsOriginalVolumeScale
    end
end

-- ==========================================================
--                  IMPLEMENT OPERATION SOUNDS
-- ==========================================================

-- Stable numeric IDs travel over the network. A cue owns its own variant bank.
M.STONE_IMPACT = 1
M.TURN_IN_SOIL_CREAK = "turnInSoil"
M.HARD_SURFACE_SCRAPE = "hardSurfaceScrape"
local cues = {
    [M.STONE_IMPACT] = {
        id = "implement.stoneImpact", scope = "implement", useVehicleVolumeFactor = false,
        variants = {"stoneImpactSmall", "stoneImpactMedium", "stoneImpactLarge"},
        radius = 60, minGain = 0.45
    },
    [M.TURN_IN_SOIL_CREAK] = {
        id = "implement.turnInSoil", scope = "implement", useVehicleVolumeFactor = false,
        variants = {"turnInSoilCreak1", "turnInSoilCreak2", "turnInSoilCreak3", "turnInSoilCreak4"},
        radius = 45, minGain = 0
    },
    [M.HARD_SURFACE_SCRAPE] = {
        id = "implement.hardSurfaceScrape", scope = "implement", useVehicleVolumeFactor = false,
        variants = {"hardSurfaceScrape"}, radius = 45
    }
}
for _, cue in pairs(cues) do M.register(cue) end

function M.selectStoneImpactVariant(stoneLevel)
    local size = math.min(stoneLevel, 3)
    local weights = ADS_Config.FACTORS.IMPLEMENT_STONE_IMPACT.SOUND_VARIANT_WEIGHTS[size]
    local roll = math.random(weights[1] + weights[2] + weights[3])
    if roll <= weights[1] then return 1 end
    if roll <= weights[1] + weights[2] then return 2 end
    return 3
end

local function isOperationInRange(vehicle, radius)
    local camera = g_cameraManager ~= nil and g_cameraManager:getActiveCamera() or nil
    local node = vehicle.rootNode
    if node == nil or node == 0 or not entityExists(node) then return false end
    if camera ~= nil and camera ~= 0 and entityExists(camera) then
        local x, y, z = getWorldTranslation(node)
        local cx, cy, cz = getWorldTranslation(camera)
        if (x - cx)^2 + (y - cy)^2 + (z - cz)^2 > radius^2 then return false end
    end
    return true
end

local function getOperationSamples(vehicle, spec, cueId, cue)
    local banks = spec.operationSamples
    if banks == nil then
        banks = {}
        spec.operationSamples = banks
    end
    if banks[cueId] == nil then
        banks[cueId] = loadSamples(vehicle, cue.scope, AudioGroup.VEHICLE, cue.id)
    end
    return banks[cueId]
end

function M.playOperation(vehicle, cueId, variant, intensity)
    local cue = cues[cueId]
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement or nil
    if spec == nil or not vehicle.isClient or vehicle.isDeleted or ADS_Utils.isHeadlessServer()
        or cue == nil or cue.minGain == nil or cue.variants[variant] == nil or intensity <= 0 or g_soundManager == nil then
        return false
    end
    if spec.isExcludedByPlayer or not isOperationInRange(vehicle, cue.radius) then return false end

    local sample = getOperationSamples(vehicle, spec, cueId, cue)[cue.variants[variant]]
    if sample == nil then return false end
    local gain = cue.minGain + (1 - cue.minGain) * math.min(intensity, 1)
    g_soundManager:setSampleVolumeScale(sample, gain)
    g_soundManager:playSample(sample)
    return true
end

function M.stopContinuousOperationSound(spec)
    if spec.operationSoundSample ~= nil and g_soundManager ~= nil then
        g_soundManager:stopSample(spec.operationSoundSample)
    end
    spec.operationSoundSample = nil
end

function M.updateContinuousOperationSound(vehicle, spec, intensity, dt)
    local remaining = (spec.operationSoundUpdateRemaining or 0) - dt
    if remaining > 0 then
        spec.operationSoundUpdateRemaining = remaining
        return
    end
    local interval = ADS_Config.SPECIALIZATION.UPDATE_DELAY
    spec.operationSoundUpdateRemaining = interval - ((-remaining) % interval)

    if ADS_Utils.isHeadlessServer() or g_soundManager == nil then return end
    local cueId = spec.operationSoundCue
    local cue = cues[cueId]
    -- Keep moderate contact audible over the engine while preserving stronger sounds at high load.
    local gain = math.sqrt(intensity)
    local distance = vehicle.lastDistanceToCamera
    if gain <= 0 or spec.isExcludedByPlayer or vehicle.isDeleted
        or (distance ~= nil and distance > cue.radius)
        or (distance == nil and not isOperationInRange(vehicle, cue.radius)) then
        M.stopContinuousOperationSound(spec)
        return
    end

    local sample = spec.operationSoundSample
    if sample ~= nil and g_soundManager:getIsSamplePlaying(sample) then
        if sample.volumeScale ~= gain then g_soundManager:setSampleVolumeScale(sample, gain) end
        return
    end

    local samples = getOperationSamples(vehicle, spec, cueId, cue)
    local variant = 1
    if #cue.variants > 1 then
        local lastVariant = spec.operationSoundVariant
        variant = math.random(#cue.variants - (lastVariant ~= nil and 1 or 0))
        if lastVariant ~= nil and variant >= lastVariant then variant = variant + 1 end
    end
    sample = samples[cue.variants[variant]]
    spec.operationSoundSample, spec.operationSoundVariant = sample, variant
    if sample ~= nil then
        g_soundManager:setSampleVolumeScale(sample, gain)
        g_soundManager:playSample(sample)
    end
end

function M.releaseOperationSamples(spec)
    if spec == nil or spec.operationSamples == nil then return end
    for _, samples in pairs(spec.operationSamples) do
        g_soundManager:deleteSamples(samples)
    end
    spec.operationSamples = nil
    spec.operationSoundSample = nil
end

-- Built-in definitions preserve the existing XML/sample names.
for _, name in ipairs({"starterCranking", "starterCrankingEnd", "starterSolenoidClick", "starterGrind", "starterFreeSpin", "alarm", "warning", "clusterBuzzer", "clusterPiezo", "clusterDouble", "clusterWarning", "clusterCritical", "clusterColorWarning", "clusterColorCritical", "clusterMatrixWarning", "clusterMatrixCritical", "clusterFramedWarning", "clusterFramedCritical", "clusterModernStartup", "fanReversalSignal", "turboWhistle", "fanNoice", "wheelHubBearingNoise", "vibrationNoice", "wheelSeizureGrind", "gearDisengage1", "engineKnocking", "valveTrainNoise", "fuelPumpTicking", "beltBearingNoise", "alternatorBearingNoise", "gearWhine", "finalDriveWhine", "drivelineClunk1", "drivelineClunk2", "drivelineClunk3", "engineSeizure", "inspection", "fluidDrain", "partRemoval", "partInstallation", "boomPivot", "hydraulicReliefValve", "hydraulicPumpStrain", "hydraulicPumpStarving"}) do
    M.register({id = "vehicle." .. name, xmlKey = name, scope = "vehicle"})
end
M.register({id = "vehicle.radiatorFan", xmlKey = "radiatorFan", scope = "vehicle", useVehicleVolumeFactor = false})
M.register({id = "vehicle.radiatorFanPreparation", xmlKey = "radiatorFanPreparation", scope = "vehicle", useVehicleVolumeFactor = false})
-- The machine's own compressor while the shop blow gun is connected (ADS_HandTools, vehicle air gun).
M.register({id = "vehicle.serviceAir.compressor", xmlKey = "serviceAirCompressor", scope = "vehicle", useVehicleVolumeFactor = false})
M.register({id = "vehicle.batteryTerminals.connect", xmlKey = "batteryTerminalsConnect", scope = "vehicle", useVehicleVolumeFactor = false})
M.register({id = "vehicle.batteryTerminals.disconnect", xmlKey = "batteryTerminalsDisconnect", scope = "vehicle", useVehicleVolumeFactor = false})
for _, entry in ipairs({
    {id = "tool.airBlower", xmlKey = "airBlowerTool", linkNode = 0, toolKind = "airBlower"},
    {id = "tool.airBlower.airResistance", xmlKey = "airBlowerAirResistanceTool", linkNode = 0, toolKind = "airBlower"},
    {id = "tool.greaseGun", xmlKey = "greaseGunTool", linkNode = 1, toolKind = "greaseGun"},
    {id = "tool.greaseGun.connect", xmlKey = "greaseGunConnectTool", linkNode = 1, toolKind = "greaseGun"},
    {id = "tool.greaseGun.disconnect", xmlKey = "greaseGunDisconnectTool", linkNode = 1, toolKind = "greaseGun"},
    {id = "tool.greaseGun.reload", xmlKey = "greaseGunReloadTool", linkNode = 1, toolKind = "greaseGun"},
    -- Coupler clicks of the blow gun at a machine's air outlet.
    {id = "tool.airGun.connect", xmlKey = "greaseGunConnectTool", linkNode = 1, toolKind = "airBlower"},
    {id = "tool.airGun.disconnect", xmlKey = "greaseGunDisconnectTool", linkNode = 1, toolKind = "airBlower"},
    {id = "tool.jumperCables.connect", xmlKey = "jumperCablesConnectTool", toolKind = "jumperCables"},
    {id = "tool.jumperCables.disconnect", xmlKey = "jumperCablesDisconnectTool", toolKind = "jumperCables"},
    {id = "tool.jumperCables.sparks", xmlKey = "jumperCablesSparksTool", toolKind = "jumperCables"},
    {id = "tool.batteryTester.connect", xmlKey = "jumperCablesConnectTool", toolKind = "batteryTester"},
    {id = "tool.batteryTester.disconnect", xmlKey = "jumperCablesDisconnectTool", toolKind = "batteryTester"},
    {id = "tool.canister.pourOil", xmlKey = "oilTopUpTool", linkNode = 0, toolKind = "canister"},
    {id = "tool.canister.pourCoolant", xmlKey = "coolantTopUpTool", linkNode = 0, toolKind = "canister"},
    {id = "tool.oilDispenser.triggerLock", xmlKey = "oilGunTriggerLock", linkNode = 0, toolKind = "oilGun"},
    {id = "tool.oilDispenser.pump", xmlKey = "oilDispenserTool", linkNode = 0, toolKind = "oilGun"},
    {id = "tool.drumPump.stroke", xmlKey = "drumPumpStroke", toolKind = "mountedDrumPump"},
    {id = "tool.toolCase.open", xmlKey = "toolCaseOpen", toolKind = "toolCase"},
    {id = "tool.toolCase.close", xmlKey = "toolCaseClose", toolKind = "toolCase"},
    {id = "tool.tractorJack.pump", xmlKey = "tractorJackPump", toolKind = "tractorJack"},
    {id = "tool.tractorJack.release", xmlKey = "tractorJackRelease", toolKind = "tractorJack"},
    -- Rolling loops of the push carts (ADS_PushCart): toolKind = the id named in the cart XML.
    -- The drum trolley shares the dispenser trolley's id, with the drum handling sound below.
    {id = "tool.pushCart.oilDispenser", xmlKey = "oilDispenserRollingTool", linkNode = 0, toolKind = "tool.pushCart.oilDispenser"},
    -- One-shot drum handling on the dispenser trolley (ADS_OilDispenser), loaded with its rolling loop.
    {id = "tool.oilDispenser.barrel", xmlKey = "oilDispenserBarrel", toolKind = "tool.pushCart.oilDispenser"},
    {id = "tool.pushCart.airCompressor", xmlKey = "oilDispenserRollingTool", linkNode = 0, toolKind = "tool.pushCart.airCompressor"},
    {id = "tool.pushCart.dieselGenerator", xmlKey = "oilDispenserRollingTool", linkNode = 0, toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.dieselGenerator.switchOn", xmlKey = "dieselGeneratorSwitchOn", toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.dieselGenerator.switchOff", xmlKey = "dieselGeneratorSwitchOff", toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.dieselGenerator.start", xmlKey = "dieselGeneratorStart", linkNode = 0, toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.dieselGenerator.run", xmlKey = "dieselGeneratorRun", linkNode = 0, toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.dieselGenerator.stop", xmlKey = "dieselGeneratorStop", linkNode = 0, toolKind = "tool.pushCart.dieselGenerator"},
    {id = "tool.fieldServiceSkid.switchOn", xmlKey = "fieldServiceSkidSwitchOn", toolKind = "fieldServiceSkid"},
    {id = "tool.fieldServiceSkid.switchOff", xmlKey = "fieldServiceSkidSwitchOff", toolKind = "fieldServiceSkid"},
    {id = "tool.fieldServiceSkid.crane", xmlKey = "fieldServiceCraneDrive", toolKind = "fieldServiceSkidCrane"},
    {id = "tool.powerOutlet.connect", xmlKey = "powerOutletConnect", toolKind = "powerOutlet"},
    {id = "tool.roomHeater.small", xmlKey = "roomHeaterSmallBlower", linkNode = 0, toolKind = "tool.roomHeater.small"},
    {id = "tool.roomHeater.medium", xmlKey = "roomHeaterMediumBlower", linkNode = 0, toolKind = "tool.roomHeater.medium"},
    {id = "tool.roomHeater.large", xmlKey = "roomHeaterLargeBlower", linkNode = 0, toolKind = "tool.roomHeater.large"},
    {id = "tool.airCompressor.motor", xmlKey = "airCompressorMotorTool", linkNode = 0, toolKind = "tool.pushCart.airCompressor"},
    {id = "tool.pushCart.oilDrainCart", xmlKey = "oilDispenserRollingTool", linkNode = 0, toolKind = "tool.pushCart.oilDrainCart"},
    {id = "tool.pushCart.mobileCharger", xmlKey = "mobileChargerRollingTool", linkNode = 0, toolKind = "tool.pushCart.mobileCharger"},
    {id = "tool.pushCart.serviceCart", xmlKey = "oilDispenserRollingTool", linkNode = 0, toolKind = "tool.pushCart.serviceCart"}
}) do
    entry.scope = "tool"
    M.register(entry)
end
M.register({id = "vehicle.transmission.shiftFailed", scope = "vehicle", variants = {"transmissionShiftFailed1", "transmissionShiftFailed2", "transmissionShiftFailed3"}})
M.register({id = "vehicle.brakes", scope = "vehicle", variants = {"brakes1", "brakes2", "brakes3"}})
-- Self-service work (ADS_PlayerWorkshop): background loop and random accents.
M.register({id = "vehicle.repair.background", xmlKey = "repairBackground", scope = "vehicle"})
do
    local repairAccents = {}
    for index = 1, 25 do
        local name = "repair" .. index
        repairAccents[index] = name
    end
    M.register({id = "vehicle.repair.accent", scope = "vehicle", variants = repairAccents})
    -- Wall-mounted equipment has no vehicle audio owner. Use separate local
    -- handles for the same wrench clips so the vehicle repair mix is independent.
    local wrenchAccents = {}
    for _, index in ipairs({1, 2, 8, 9, 21, 22, 23, 24, 25}) do
        wrenchAccents[#wrenchAccents + 1] = repairAccents[index]
    end
    M.register({id = "player.servicePoint.impactWrench", scope = "global2D", is2D = true, variants = wrenchAccents})
end
M.register({id = "player.servicePoint.equipmentRemoval", xmlKey = "equipmentRemoval2D", scope = "global2D", is2D = true})
M.register({id = "player.servicePoint.equipmentInstallation", xmlKey = "equipmentInstallation2D", scope = "global2D", is2D = true})
M.register({id = "player.servicePoint.ratchet", xmlKey = "drainRatchet2D", scope = "global2D", is2D = true})
M.register({id = "player.servicePoint.filterUnscrew", xmlKey = "filterUnscrew2D", scope = "global2D", is2D = true})
M.register({id = "player.servicePoint.filterScrewIn", xmlKey = "filterScrewIn2D", scope = "global2D", is2D = true})
-- Loose items taken or set down, caps, the LP-200 on a drum and the drain cart's handle.
for id, xmlKey in pairs({
    ["world.canister.take"] = "itemCanisterTake", ["world.canister.put"] = "itemCanisterPut",
    ["world.box.take"] = "itemBoxTake", ["world.box.put"] = "itemBoxPut",
    ["world.canister.capOpen"] = "canisterCapOpen", ["world.canister.capClose"] = "canisterCapClose",
    ["world.drum.bungOpen"] = "drumBungOpen", ["world.drum.bungClose"] = "drumBungClose",
    ["world.drum.pumpMount"] = "drumPumpMount", ["world.drum.pumpUnmount"] = "drumPumpUnmount",
    ["world.drum.move"] = "oilDispenserBarrel",
    ["world.generator.connect"] = "generatorOutletConnect",
    ["world.heater.on"] = "roomHeaterOn", ["world.heater.off"] = "roomHeaterOff",
    ["world.button.press"] = "instrumentButton",
    ["world.meter.open"] = "em100DoorOpen", ["world.meter.close"] = "em100DoorClose",
    ["world.drainCart.fold"] = "drainCartFold", ["world.drainCart.unfold"] = "drainCartUnfold"
}) do
    M.register({id = id, xmlKey = xmlKey, scope = "world"})
end
M.register({id = "ui.notification", xmlKey = "notification2D", scope = "global2D", is2D = true})
M.register({id = "ui.maintenance.completed", xmlKey = "maintenanceCompleted2D", scope = "global2D", is2D = true})
M.register({id = "ui.toolCase.take", xmlKey = "toolCaseTake2D", scope = "global2D", is2D = true})
M.register({id = "ui.toolCase.return", xmlKey = "toolCaseReturn2D", scope = "global2D", is2D = true})
M.register({id = "ui.radial.open", xmlKey = "radialMenuOpen2D", scope = "global2D", is2D = true})
M.register({id = "ui.radial.hover", xmlKey = "radialMenuHover2D", scope = "global2D", is2D = true})
M.register({id = "ui.radial.select", xmlKey = "radialMenuSelect2D", scope = "global2D", is2D = true})
-- A manual inspection look reveals a point's condition for the first time.
M.register({id = "ui.radial.result", xmlKey = "radialMenuResult2D", scope = "global2D", is2D = true})
-- A click in the service point / tool menus that does nothing (blocked, unavailable, refused).
M.register({id = "ui.radial.denied", xmlKey = "radialMenuDenied2D", scope = "global2D", is2D = true})
-- A tool taken out of the tool case or the vehicle tool box through its wheel.
M.register({id = "ui.radial.equip", xmlKey = "radialMenuEquip2D", scope = "global2D", is2D = true})
-- The impact wrench zone inspection: a component revealed, and the last one of the zone.
M.register({id = "ui.radial.scanStep", xmlKey = "radialMenuScanStep2D", scope = "global2D", is2D = true})
M.register({id = "ui.radial.scanDone", xmlKey = "radialMenuScanDone2D", scope = "global2D", is2D = true})
M.register({id = "ui.radial.scanError", xmlKey = "radialMenuScanError2D", scope = "global2D", is2D = true})
M.register({id = "player.repairGame.boltFail", xmlKey = "repairGameBoltFail2D", scope = "global2D", is2D = true})
M.register({id = "player.repairGame.boltUnscrewSuccess", xmlKey = "repairGameBoltUnscrewSuccess2D", scope = "global2D", is2D = true})
M.register({id = "player.repairGame.boltTightenSuccess", xmlKey = "repairGameBoltTightenSuccess2D", scope = "global2D", is2D = true})
M.register({id = "player.repairGame.partSeatFail", xmlKey = "repairGamePartSeatFail2D", scope = "global2D", is2D = true})
M.register({id = "player.repairGame.partSeatSuccess", xmlKey = "repairGamePartSeatSuccess2D", scope = "global2D", is2D = true})

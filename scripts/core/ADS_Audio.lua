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
-- Cold diesel firing cues share the starter's positional profile. Per-shot
-- gain scales both cabin and exterior levels without overriding vehicle gain.
-- Physical diesels blend the last cranking strokes into the motor loop
-- selected by role from the entire configured sound bank. Diagnostics keep
-- its index and filename. A fading roll carries the last audible puffs
-- across disengagement without driving combustion or exhaust. On field
-- machines the starter disengages with a short click and coasts as the motor
-- climbs to idle. Road engines retain their brief flare. Both cross into
-- the stock engine after its intro.
-- A difficult start can prime one silent GLS for the seated driver. The
-- crank takes ownership without restarting playback. Field engines use
-- their own motor under the last strokes unless its intro is still playing.
-- During a long muted starter intro the bridge eases off after the peak.
-- A late motor loop still gets the full overlap from its first usable frame.
-- A cutoff before ON gets one shutdown cue if the game supplies none.
-- A failed field-engine catch falters and coasts to silence on the
-- current mix, even during a muted GLS intro on retry. Other shutdowns
-- retain the source through the declared ending even if the loop reports idle.
-- After ON, missed power strokes briefly pull down the playing motor layers.
-- The last attenuation fades with the tachometer, without restarting a loop.
-- Without a usable motor loop, the game retains its normal start audio.
-- SoundManager queues the steady loop behind its optional one-shot run-up.
-- The transition follows playback speed even when pitch changes mid-start.
-- Load one starter bank per vehicle under the same three logical handles.
-- Run-up and queued loop follow the same playback speed and compression dips.
-- A depleted battery uses a separate positional one-shot.
-- Only a change of road engine type needs to replace the recordings.
-- Failed engagements use single positional clips, including the full click series.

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

local starterKeys = {starterCrankingStart = true, starterCranking = true, starterCrankingEnd = true}

local function loadSamples(owner, scope, audioGroup, onlyId, starterBank, starterOnly)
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
        if (onlyId == nil or onlyId == id) and definition.scope == scope and (not starterOnly or starterKeys[definition.xmlKey])
            and ownerMatchesToolKind(owner, definition.toolKind) then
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
                    if starterBank and starterKeys[name] then
                        sample = g_soundManager:loadSampleFromXML(xmlFile, "sounds", name .. starterBank, baseDirectory,
                            rootNode, 1, audioGroup, owner.i3dMappings, modifierTarget)
                    end
                    if not sample then
                        sample = g_soundManager:loadSampleFromXML(xmlFile, "sounds", name, definition.baseDirectory or baseDirectory, rootNode, definition.linkNode or 1, audioGroup or definition.audioGroup or AudioGroup.VEHICLE, owner.i3dMappings, modifierTarget)
                    end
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

local function selectStarter(vehicle, spec)
    if ADS_VehicleProfile and ADS_VehicleProfile.getStarterSoundProfile then
        spec.starterSoundProfile, spec.starterPitchOffset = ADS_VehicleProfile.getStarterSoundProfile(vehicle)
    end
    return spec.starterSoundProfile and spec.starterSoundProfile.BANK
end

function M.refreshStarterProfile(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not spec.samples or not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end
    local previous = spec.starterSoundProfile and spec.starterSoundProfile.BANK
    local bank = selectStarter(vehicle, spec)
    if previous == bank then return end
    local loaded = loadSamples(vehicle, "vehicle", AudioGroup.VEHICLE, nil, bank, true)
    if not loaded or not next(loaded) then return end
    M.stop(vehicle, "vehicle.starterCranking")
    local old = {}
    for key, sample in pairs(loaded) do
        old[key], spec.samples[key] = spec.samples[key], sample
    end
    g_soundManager:deleteSamples(old)
end

function M.loadVehicleSamples(vehicle)
    if ADS_Utils.isHeadlessServer() then return nil end
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec == nil then return nil end
    if vehicle.isClient ~= true then
        return spec.samples
    end
    spec.samples = spec.samples or {}
    local loaded = loadSamples(vehicle, "vehicle", AudioGroup.VEHICLE, nil, selectStarter(vehicle, spec))
    if loaded ~= nil then
        for key, sample in pairs(loaded) do spec.samples[key] = sample end
    end
    return spec.samples
end

function M.releaseVehicleSamples(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if spec and spec.dieselMiss then ADS_DieselStart.clearMiss(vehicle) end
    if spec and spec.dieselRunSound then M.stopDieselRunSound(vehicle) end
    if spec and spec.dieselStandby then M.discardDieselStandby(vehicle) end
    if spec ~= nil and spec.samples ~= nil and g_soundManager ~= nil then
        local loops = vehicle.adsAudio and vehicle.adsAudio.loops
        if loops then
            for id, state in pairs(loops) do
                if state.intro then M.stop(vehicle, id) end
            end
        end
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

local function scaleSampleVolume(sample, scale)
    if sample.adsOriginalVolumeScale == nil then
        sample.adsOriginalVolumeScale = tonumber(sample.volumeScale) or 1
    end
    sample.volumeScale = sample.adsOriginalVolumeScale * (tonumber(scale) or 0)
end

function M.play(owner, id, options)
    if g_soundManager == nil then return false end
    local sample = resolveSample(owner, id, options)
    if sample == nil then return false end
    if options ~= nil and options.volumeScale ~= nil then scaleSampleVolume(sample, options.volumeScale) end
    if options ~= nil and options.volume ~= nil and g_soundManager.setSampleVolumeOffset ~= nil then g_soundManager:setSampleVolumeOffset(sample, options.volume) end
    if options ~= nil and options.pitch ~= nil and g_soundManager.setSamplePitchOffset ~= nil then g_soundManager:setSamplePitchOffset(sample, options.pitch) end
    if g_soundManager.playSample == nil then return false end
    -- SoundManager reads loops synchronously. A startup pair shares its
    -- sample with the single warning, so scope the override to this play.
    local loops = sample.loops
    if options and options.loops ~= nil then sample.loops = options.loops end
    g_soundManager:playSample(sample, options and options.delayMs)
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

local function getLoopState(owner, id)
    local audio = owner and owner.adsAudio
    return audio and audio.loops and audio.loops[id]
end

function M.isPlaying(owner, id, options)
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil or g_soundManager.getIsSamplePlaying == nil then return false end
    if g_soundManager:getIsSamplePlaying(sample) then return true end
    local state = getLoopState(owner, id)
    return state ~= nil and state.intro ~= nil and g_soundManager:getIsSamplePlaying(state.intro) == true
end

function M.setVolume(owner, id, volume, options)
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil or g_soundManager.setSampleVolumeOffset == nil then
        return false
    end
    g_soundManager:setSampleVolumeOffset(sample, tonumber(volume) or 0)
    return true
end

function M.setPitch(owner, id, pitch, volumeScale)
    local sample = resolveSample(owner, id)
    if sample == nil or g_soundManager == nil or g_soundManager.setSamplePitchOffset == nil then return false end
    g_soundManager:setSamplePitchOffset(sample, pitch)
    if volumeScale ~= nil then scaleSampleVolume(sample, volumeScale) end
    local state = getLoopState(owner, id)
    if state and state.intro then
        g_soundManager:setSamplePitchOffset(state.intro, pitch)
        if volumeScale ~= nil then scaleSampleVolume(state.intro, volumeScale) end
    end
    return true
end

function M.stop(owner, id, options)
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil or g_soundManager.stopSample == nil then return false end
    -- Cancel the queued loop before stopping the sample it is waiting for.
    local fade = options and options.fadeOutMs
    g_soundManager:stopSample(sample, nil, fade)
    local state = getLoopState(owner, id)
    if state then
        state.playing = false
        if state.intro then
            g_soundManager:stopSample(state.intro, nil, fade)
            state.intro = nil
        end
    end
    return true
end

function M.updateLoop(owner, id, options)
    options = options or {}
    local sample = resolveSample(owner, id, options)
    if sample == nil or g_soundManager == nil then return false end
    if options.volume ~= nil and g_soundManager.setSampleVolumeOffset ~= nil then g_soundManager:setSampleVolumeOffset(sample, options.volume) end
    if options.pitch ~= nil and g_soundManager.setSamplePitchOffset ~= nil then g_soundManager:setSamplePitchOffset(sample, options.pitch) end
    if options.volumeScale ~= nil then scaleSampleVolume(sample, options.volumeScale) end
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
        return M.stop(owner, id)
    end
    local isPlaying = state ~= nil and state.playing == true
    if g_soundManager.getIsSamplePlaying ~= nil then
        if state and state.intro then
            -- A queued sample can still report stopped during its run-up.
            if g_soundManager:getIsSamplePlaying(state.intro) then
                if options.pitch ~= nil and g_soundManager.setSamplePitchOffset ~= nil then
                    g_soundManager:setSamplePitchOffset(state.intro, options.pitch)
                end
                return true
            end
            state.intro = nil
        end
        isPlaying = g_soundManager:getIsSamplePlaying(sample) == true
    end
    if not isPlaying and g_soundManager.playSample ~= nil then
        local intro
        if options.introId and state and not state.playing then
            intro = resolveSample(owner, options.introId)
            if intro then
                state.intro = intro
                M.play(owner, options.introId, {pitch = options.pitch, volumeScale = options.volumeScale, loops = 1})
            end
        end
        g_soundManager:playSample(sample, 0, intro)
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

-- ==========================================================
--                 DIESEL TAKEOVER BELOW IDLE
-- ==========================================================

-- Only borrow the primary motor, never fans, hydraulics or cabin layers.
-- The stock motor still owns its samples and its normal STARTING/ON timing.
local function introDuration(sample)
    if not sample or not sample.isGlsFile then return 0 end
    return g_soundManager:getSampleLoopSynthesisStartDuration(sample) or 0
end

local function mixNative(state, gain)
    for _, entry in ipairs(state.native) do
        local sample = entry.sample
        sample.volumeScale = entry.scale * gain
        if entry.offset then sample.offsets.volume = entry.offset * gain end
    end
end

local function traceStall(vehicle, state, mode, tailMs)
    if ADS_VehiclePerformance and ADS_VehiclePerformance.isStarterTraced(vehicle) then
        ADS_VehiclePerformance.traceStarter(vehicle, false,
            "AUDIO STALL %s | run %.0f ms | tail %.0f ms | pitch %.2f | gain %.2f",
            mode, state.releaseMs, tailMs, state.voice.pitchScale, state.voice.volumeScale)
        if state.bridgeMs then
            ADS_VehiclePerformance.traceStarter(vehicle, false,
                "AUDIO STALL bridge | pitch %.2f | gain %.2f", 1 + state.bridgePitch, state.bridgeGain)
        end
    end
end

-- Only nearby physical field starts need these two handles. Keep them
-- with the vehicle's other samples for retries and deletion.
local function playDieselCue(vehicle, spec, name, options)
    if not spec.samples then return false end
    local id = "vehicle." .. name
    if not spec.samples[name] then
        local bank = loadSamples(vehicle, "dieselStart", AudioGroup.VEHICLE, id)
        spec.samples[name] = bank and bank[name]
    end
    return M.play(vehicle, id, options)
end

-- FS has no running motor to stop during an ADS-only run-up. A GLS may
-- own its shutdown recording, while other vehicles use a separate cue.
local function stopRunUpVoice(vehicle, state, cfg)
    local voice = state.voice
    local manager = g_soundManager
    state.stopping = 0
    state.stopMs = cfg.STALL_MS
    if state.releaseMs and not state.confirmed then
        local motor = vehicle.spec_motorized
        local stop = motor and motor.samples and motor.samples.motorStop
        local duration
        if voice.isGlsFile and getSampleLoopSynthesisStopDuration then
            duration = getSampleLoopSynthesisStopDuration(voice.soundSample)
        end
        if voice.isGlsFile and (duration == nil or duration > 0) then
            state.stopTail = voice
            state.tailMs = duration or 0
            -- Omit the delay so FS can play the embedded end of the GLS.
            manager:stopSample(voice)
        elseif stop and stop.soundSample and not stop.isEmptySample then
            if not manager:getIsSamplePlaying(stop) then
                state.stopTail = stop
                manager:playSample(stop)
            end
        else
            state.stopMs = cfg.SPINDOWN_MS
        end
        local mode = state.stopTail == voice and "GLS" or state.stopTail and "motorStop" or "spin-down"
        local tailMs = state.stopTail == voice and (duration or -1) or
            (state.stopTail and state.stopTail.duration) or state.stopMs
        traceStall(vehicle, state, mode, tailMs)
    end
    if state.stopTail ~= voice then
        -- A sleeping vehicle may get no more frames to finish this fade.
        state.stopPitch = voice.pitchScale
        manager:stopSample(voice, 0, state.stopMs)
    end
end

function M.stopDieselRunSound(vehicle, stall)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.dieselRunSound
    if not state then return end
    if stall and state.stopping then return end
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND.RUN_UP
    local interrupted = stall and state.confirmed and state.releaseMs and not state.road
    local failed = stall and not state.native and not state.road and not state.confirmed
        and state.releaseMs and (state.weak or (state.crank.drive and state.crank.drive.stalled))
    if state.bridgeMs and not failed then
        local fade = interrupted and cfg.OFF_ROAD.CATCH_STOP_FADE_MS or cfg.ROLL_STOP_MS
        M.stop(vehicle, "vehicle.dieselIdleBridge", {fadeOutMs = fade})
        state.bridgeMs = nil
    end
    if state.roll then
        M.stop(vehicle, "vehicle.dieselRunUpRoll", {fadeOutMs = cfg.ROLL_STOP_MS})
        state.roll = nil
    end
    if state.coast then
        M.stop(vehicle, "vehicle.starterCoast", {fadeOutMs = cfg.OFF_ROAD.RELEASE_MS})
        state.coast = nil
    end
    if interrupted then
        -- STARTING can end while the stock GLS still plays its silent
        -- starter. Never replay a stop already supplied by the game.
        local motor = vehicle.spec_motorized
        local stop = motor and motor.samples and motor.samples.motorStop
        local nativeStop = stop and g_soundManager:getIsSamplePlaying(stop)
        local nativeTail = state.blendMs and state.original.isGlsFile
            and g_soundManager:getIsSamplePlaying(state.original)
            and (not getSampleLoopSynthesisStopDuration or (getSampleLoopSynthesisStopDuration(state.original.soundSample) or 0) > 0)
        if state.native then
            mixNative(state, 1)
            state.native = nil
        end
        if not nativeStop and not nativeTail and playDieselCue(vehicle, spec, "dieselCatchStop", {
            loops = 1, pitch = spec.starterPitchOffset or 0, volumeScale = cfg.OFF_ROAD.CATCH_STOP_GAIN
        }) then
            state.stopTail = spec.samples.dieselCatchStop
            state.stopping, state.stopMs = 0, cfg.OFF_ROAD.CATCH_STOP_FADE_MS
            state.stopPitch = state.voice.pitchScale or state.pitch
            g_soundManager:stopSample(state.voice, 0, state.stopMs)
            traceStall(vehicle, state, "interrupted start", state.stopTail.duration or 0)
            return
        end
    elseif failed and (state.audible or state.bridgeMs) then
        -- Freeze the live mix. A quick retry can stall before the cloned
        -- motor is ready, or just as it starts to blend with the bridge.
        state.stallPitch, state.stallGain = state.voice.pitchScale, state.voice.volumeScale
        state.stallScale = state.scale
        if state.bridgeMs then
            state.stallScale = state.scale * math.sqrt(1 - state.bridgeShare)
            state.stallBridgeScale = cfg.OFF_ROAD.BRIDGE_GAIN * math.sqrt(state.bridgeShare)
        end
        state.stallKey, state.stallArea, state.stopping = 1, 0, 0
        local curve = cfg.OFF_ROAD.STALL_CURVE
        traceStall(vehicle, state, "failed catch", curve[#curve][1])
        if vehicle.raiseActive then vehicle:raiseActive() end
        return
    elseif stall and state.audible and not state.native then
        stopRunUpVoice(vehicle, state, cfg)
        return
    end
    if state.native then mixNative(state, 1) end
    spec.dieselRunSound = nil
    if g_soundManager then
        -- Interrupt only our own playback on a retry or when unloading.
        if state.stopTail and state.stopTail ~= state.voice and g_soundManager:getIsSamplePlaying(state.stopTail) then
            g_soundManager:stopSample(state.stopTail, 0, 0)
        end
        if g_soundManager:getIsSamplePlaying(state.voice) then g_soundManager:stopSample(state.voice, 0, 0) end
        g_soundManager:deleteSample(state.voice)
    end
end

function M.discardDieselStandby(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local standby = spec.dieselStandby
    if not standby then return end
    spec.dieselStandby = nil
    if g_soundManager then
        local voice = standby.voice
        if g_soundManager:getIsSamplePlaying(voice) then g_soundManager:stopSample(voice, 0, 0) end
        g_soundManager:deleteSample(voice)
    end
end

-- Motorized appends the selected configuration after the shared sounds.
-- Even an engine template can be reused by an exhaust or a cooling fan.
-- Inspect only the filename and template, never the vehicle's folder name.
local auxiliaryNames = {
    "transmission", "gearbox", "differential", "fan", "cabin", "interior",
    "rumble", "hydraulic", "compressor", "exhaust", "tracks", "beep",
    "starter", "startdetail", "lowload", "highload", "whine", "retarder"
}

local function isAuxiliary(name)
    for _, token in ipairs(auxiliaryNames) do
        if name:find(token, 1, true) then return true end
    end
    return name:find("turbo%f[%A]") or name:find("tone%f[%A]")
end

local function motorScore(sample, intro)
    if not sample.soundSample or sample.is2D or sample.isEmptySample or not sample.linkNode
        or sample.sourceRandomizations or not sample.filename or sample.filename == "" then return end
    local name = (sample.filename:match("[^/\\]+$") or ""):lower()
    local template = (sample.templateName or ""):lower()
    if isAuxiliary(template) or isAuxiliary(name) then return end

    local rpm = false
    if sample.modifiers and SoundModifierType then
        local types = SoundModifierType
        for attribute, curve in pairs(sample.modifiers) do
            if type(curve) == "table" then
                -- Some genuine engines (e.g. Vario 900) scale volume by
                -- travel speed. Only reject speed-driven synthesis itself.
                if curve[types.SUSPENSION] or (attribute == "loopSynthesisRpm" and curve[types.DIFFERENTIAL_SPEED]) then
                    return
                end
                if curve[types.MOTOR_RPM_REAL] or curve[types.MOTOR_RPM] then rpm = true end
            end
        end
    end

    -- Prefer a recorded startup and an explicit engine over a generic RPM
    -- layer. A GLS extension alone also matches transmissions and fans.
    intro = intro or introDuration(sample)
    local score = 0
    if template:find("^engine") or template:find("^motor") then score = score + 4 end
    if name:find("engine", 1, true) or name:find("motor", 1, true)
        or name:find("diesel", 1, true) or name:find("idle", 1, true) then score = score + 2 end
    if rpm then score = score + 2 end
    if intro > 0 then score = score + 5 end
    if score == 0 then return end
    return score + (sample.isGlsFile and 1 or 0), intro
end

-- Selection runs at preparation and engagement only. Recheck a primed
-- source against the current bank in case the motor configuration changed.
local function selectDieselMotor(vehicle, crank)
    local motor, manager = vehicle.spec_motorized, g_soundManager
    if not motor or not motor.motorSamples or not manager or not manager.cloneSample
        or not manager.getSampleLoopSynthesisStartDuration or not manager.setSampleLoopSynthesisParameters
        or not manager.deleteSample or not ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED then return end

    local best, index, intro, bestScore
    for i, sample in ipairs(motor.motorSamples) do
        local score, duration = motorScore(sample)
        if score and (not bestScore or score > bestScore) then
            best, index, intro, bestScore = sample, i, duration, score
        end
    end
    if not best or (crank and not isOperationInRange(vehicle, best.outerRadius or 0)) then return end
    return best, index, intro
end

-- Standby is separate from the live crank and any audible shutdown tail.
-- The mission clock covers time spent in the cab without a per-frame timer.
local function createDieselVoice(vehicle, crank, original, index, intro)
    local spec, motor, manager = vehicle.spec_AdvancedDamageSystem, vehicle.spec_motorized, g_soundManager
    if not original or (not crank and intro <= 0) then return end
    local voice = manager:cloneSample(original, original.linkNode, vehicle)
    if not voice then return end
    -- cloneSample may share nested tables. Stock motor modifiers read zero
    -- rpm while FS is still OFF, so this copy follows the ADS shaft instead.
    voice.offsets = {volume = 0, pitch = 0, lowpassGain = 0}
    voice.randomizationsIn, voice.randomizationsOut, voice.randomizations = nil, nil, nil
    voice.modifiers = {loopSynthesisRpm = {}, loopSynthesisLoad = {}}
    voice.loops, voice.fadeIn, voice.volumeScale = 0, 0, 0
    local idle = motor.motor and motor.motor.minRpm
    local state = {
        voice = voice, original = original, index = index, crank = crank, intro = intro, remaining = intro,
        idle = idle and idle > 0 and idle or ADS_Config.COMPONENTS.HARD_START.RUN_UP.IDLE_FALLBACK_RPM,
        scale = original.volumeScale or 1, pitch = original.pitchScale or 1, fade = 0,
        road = spec.starterSoundProfile and spec.starterSoundProfile.BANK ~= nil
    }
    -- Advance the embedded starter silently from entry or crank onset.
    -- Sources without an intro need no playback until the first firing.
    if intro > 0 then manager:playSample(voice) end
    return state
end

function M.primeDieselRunSound(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not ADS_Utils.isLocalVehicleDriver(vehicle) or spec.dieselStandby
        or (spec.dieselRunSound and not spec.dieselRunSound.stopping) then return end
    local state = createDieselVoice(vehicle, nil, selectDieselMotor(vehicle))
    if state then
        state.startedAt = g_currentMission.time
        spec.dieselStandby = state
    end
end

function M.prepareDieselRunSound(vehicle, crank)
    if not vehicle.isClient or ADS_Utils.isHeadlessServer() then return end
    local spec = vehicle.spec_AdvancedDamageSystem
    if spec.dieselRunSound then M.stopDieselRunSound(vehicle) end
    local original, index, intro = selectDieselMotor(vehicle, crank)
    local state = spec.dieselStandby
    if state and state.original == original and ADS_Utils.isLocalVehicleDriver(vehicle)
        and g_soundManager:getIsSamplePlaying(state.voice) then
        spec.dieselStandby = nil
        state.crank, state.index = crank, index
        state.remaining = math.max(0, state.intro - math.max(0, g_currentMission.time - state.startedAt))
        state.scale, state.pitch = original.volumeScale or 1, original.pitchScale or 1
        state.road = spec.starterSoundProfile and spec.starterSoundProfile.BANK ~= nil
    else
        if state then M.discardDieselStandby(vehicle) end
        state = createDieselVoice(vehicle, crank, original, index, intro)
    end
    spec.dieselRunSound = state

    -- Keep only scalar readings on the local attempt, never audio handles.
    local drive = crank and crank.drive
    if drive then
        drive.motorSoundIndex = state and index or 0
        drive.motorSoundFile = state and original.filename or nil
        drive.motorSoundTemplate = state and original.templateName or nil
    end
    if ADS_VehiclePerformance and ADS_VehiclePerformance.isStarterTraced(vehicle) then
        ADS_VehiclePerformance.traceStarter(vehicle, false, "AUDIO MOTOR #%d | %s | %s",
            state and index or 0, state and original.filename or "stock fallback", state and original.templateName or "-")
    end
end

local function holdNative(state, sample)
    if not sample or not sample.soundSample then return end
    local offset = sample.offsets and sample.offsets.volume
    state.native[#state.native + 1] = {sample = sample, scale = sample.volumeScale or 1, offset = offset}
end

-- Called just before the stock state change so its first audio frame is
-- already muted. Do not remove samples: the native queue depends on them.
function M.beginDieselHandoff(vehicle)
    local state, motor = vehicle.spec_AdvancedDamageSystem.dieselRunSound, vehicle.spec_motorized
    if not state or state.native then return end
    -- A quick physical catch can reach STARTING before the copy clears
    -- its embedded starter. The stock GLS must still start silently.
    local pending = not state.audible and state.confirmed and not state.road and state.intro > 0
        and g_soundManager:getIsSamplePlaying(state.voice)
    if (not state.audible and not pending) or state.stopping or not motor
        or not motor.motorSamples or motor.motorSamples[state.index] ~= state.original then
        M.stopDieselRunSound(vehicle)
        return
    end
    local start = motor.samples and motor.samples.motorStart
    state.native, state.nativeMs = {}, 0
    holdNative(state, start)
    state.waitMs = start and start.duration or 0
    for i, sample in ipairs(motor.motorSamples) do
        local intro = introDuration(sample)
        -- A secondary motor may have its own starter intro. Auxiliary
        -- loops must neither delay the handoff nor have their gain changed.
        if i == state.index or (intro > 0 and motorScore(sample, intro)) then
            holdNative(state, sample)
            state.waitMs = math.max(state.waitMs, intro)
        end
    end
    mixNative(state, 0)
    if ADS_VehiclePerformance and ADS_VehiclePerformance.isStarterTraced(vehicle) then
        ADS_VehiclePerformance.traceStarter(vehicle, false,
            "AUDIO HANDOFF | intro left %.0f ms | native %.0f ms | bridge %s",
            state.remaining, state.waitMs, tostring(state.bridgeMs ~= nil))
    end
end

-- Start once at disengagement, leaving room for the previous live attack.
-- The legacy catch recording includes starter noise and has its own smoke cues.
local function playRunUpRoll(vehicle, spec, state, cfg, dt)
    local sound = spec.starterVoice or spec.starterTail
    if not sound or not sound.physical or not sound.firingMs or state.road then return end
    local firing = sound.warm and ADS_Config.COMPONENTS.HARD_START.SOUND or ADS_Config.RUNTIME_STATES.COLD_ENGINE.FIRING_SOUND
    local profile = spec.starterSoundProfile
    local gain = cfg.ROLL_GAIN * firing.VOLUME * (profile and profile.ROLL or 1)
    if not firing.ENABLED or gain <= 0 then return end
    local pitch = spec.starterPitchOffset or 0
    local age = sound.elapsedMs - sound.firingMs + dt
    state.roll = M.play(vehicle, "vehicle.dieselRunUpRoll", {
        pitch = pitch, volumeScale = gain, loops = 1,
        delayMs = math.max(0, cfg.ROLL_GAP_MS / (1 + pitch) - age)
    })
    state.rollGain = gain
end

local function startIdleBridge(vehicle, spec, state)
    if playDieselCue(vehicle, spec, "dieselIdleBridge", {loops = 0, volumeScale = 0}) then
        state.bridgeMs = 0
    end
end

-- Crossfade the driven loop into its unloaded tail only on actual release.
-- A listener joining an already disengaged engine has no running loop.
function M.releaseDieselStarter(vehicle, sound)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.dieselRunSound
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND.RUN_UP
    local fade = state and cfg.RELEASE_MS
    if ADS_VehiclePerformance and ADS_VehiclePerformance.isStarterTraced(vehicle) then
        ADS_VehiclePerformance.traceStarter(vehicle, false,
            "AUDIO RELEASE %s | intro left %.0f ms | gain %.2f",
            state and state.voice.filename or "no motor sample", state and state.remaining or 0,
            state and state.voice.volumeScale or 0)
    end
    if state and not state.road and sound.physical and M.isPlaying(vehicle, "vehicle.starterCranking") then
        state.coast = M.play(vehicle, "vehicle.starterCoast", {
            pitch = sound.coastPitch or sound.loopPitch or sound.basePitch,
            volumeScale = sound.loopGain or 1, loops = 1
        })
        state.coastGain = sound.loopGain or 1
        if state.coast then fade = cfg.OFF_ROAD.RELEASE_MS end
    end
    M.stop(vehicle, "vehicle.starterCranking", {fadeOutMs = fade})
end

local function roadAccents(state, cfg, dt)
    local attack = math.max(0, 1 - state.releaseMs / cfg.CATCH_MS)
    local flare = 0
    if state.confirmed then
        state.flareMs = (state.flareMs or 0) + dt
        if state.flareMs < cfg.FLARE_RISE_MS then
            flare = state.flareMs / cfg.FLARE_RISE_MS
        else
            flare = math.max(0, 1 - (state.flareMs - cfg.FLARE_RISE_MS) / cfg.FLARE_FALL_MS)
        end
        flare = flare * flare * (3 - 2 * flare)
    end
    return attack * cfg.ROAD_SHARE, flare * cfg.ROAD_SHARE
end

local function smoothRamp(ms, first, last)
    local t = math.clamp((ms - first) / (last - first), 0, 1)
    return t * t * (3 - 2 * t)
end

-- The failure is final. Finish on the already audible motor, without
-- triggering a second GLS shutdown or motorStop after it reaches silence.
local function updateFailedCatch(vehicle, state, profile, dt)
    local curve, voice = profile.STALL_CURVE, state.voice
    local ms = state.stopping + dt
    state.stopping = ms
    if ms >= curve[#curve][1] then
        voice.volumeScale = 0
        if state.bridgeMs then M.setPitch(vehicle, "vehicle.dieselIdleBridge", 0, 0) end
        return M.stopDieselRunSound(vehicle)
    end

    -- Integrate the linear pitch segments so the last compression beats
    -- keep their phase even on frames that cross several keys.
    local i = state.stallKey
    while ms >= curve[i + 1][1] do
        local a, b = curve[i], curve[i + 1]
        state.stallArea = state.stallArea + (b[1] - a[1]) * (a[2] + b[2]) * 0.5
        i = i + 1
    end
    state.stallKey = i
    local a, b = curve[i], curve[i + 1]
    local t = (ms - a[1]) / (b[1] - a[1])
    local pitch = a[2] + (b[2] - a[2]) * t
    local gain = a[3] + (b[3] - a[3]) * t
    local area = state.stallArea + (ms - a[1]) * (a[2] + pitch) * 0.5
    local phase = area * 0.001 * profile.STALL_BEAT_HZ * 2 * math.pi
    local uneven = 0.026 * smoothRamp(ms, 90, 600) + 0.031 * smoothRamp(ms, 690, 1290)
    pitch = pitch * (1 + uneven * (0.67 * math.sin(phase) + 0.33 * math.sin(2 * phase + 0.6)))
    gain = gain * (1 + 0.155 * smoothRamp(ms, 230, 890) * math.sin(phase + 0.3)
        + 0.21 * smoothRamp(ms, 800, 1230) * math.sin(2 * phase - 1.6))

    -- Match the last live frame, including a partially faded-in engine.
    local blend = smoothRamp(ms, 0, curve[2][1])
    if state.bridgeMs then
        local offset = (1 + (vehicle.spec_AdvancedDamageSystem.starterPitchOffset or 0)) * pitch - 1
        M.setPitch(vehicle, "vehicle.dieselIdleBridge",
            state.bridgePitch + (offset - state.bridgePitch) * blend,
            state.bridgeGain + (state.stallBridgeScale * gain - state.bridgeGain) * blend)
    end
    if state.audible then
        voice.pitchScale = state.stallPitch + (state.pitch * pitch - state.stallPitch) * blend
        voice.volumeScale = state.stallGain + (state.stallScale * gain - state.stallGain) * blend
        if voice.isGlsFile then
            g_soundManager:setSampleLoopSynthesisParameters(voice, 0, (1 - state.ratio) * (1 - smoothRamp(ms, 0, 935)))
        end
    end
    if vehicle.raiseActive then vehicle:raiseActive() end
end

-- Follow the same live/replicated rpm as the firing cues. Smooth the
-- 100 ms shaft snapshots per audio frame only for this short-lived voice.
function M.updateDieselRunSound(vehicle, dt)
    local spec = vehicle.spec_AdvancedDamageSystem
    local state = spec.dieselRunSound
    local cfg = ADS_Config.COMPONENTS.HARD_START.SOUND.RUN_UP
    local profile = state.road and cfg or cfg.OFF_ROAD
    local voice = state.voice
    if state.stallKey then return updateFailedCatch(vehicle, state, profile, dt) end
    if state.stopping then
        state.stopping = state.stopping + dt
        -- The loop and the embedded stop recording share one audio node.
        -- A stopped loop alone is not proof that its ending has finished.
        if state.tailMs and state.stopping < math.min(state.tailMs, cfg.STOP_TIMEOUT_MS) then return end
        if state.stopTail and state.stopping < cfg.STOP_TIMEOUT_MS
            and g_soundManager:getIsSamplePlaying(state.stopTail) then return end
        if state.stopTail == voice or state.stopping >= state.stopMs then
            if state.tailMs and ADS_VehiclePerformance and ADS_VehiclePerformance.isStarterTraced(vehicle) then
                ADS_VehiclePerformance.traceStarter(vehicle, false,
                    "AUDIO END GLS | retained %.0f ms | tail %.0f ms", state.stopping, state.tailMs)
            end
            return M.stopDieselRunSound(vehicle)
        end
        local fade = 1 - state.stopping / state.stopMs
        voice.pitchScale = state.stopPitch * (profile.PITCH_FLOOR + (1 - profile.PITCH_FLOOR) * fade)
        return
    end
    if state.confirmed and not state.native then
        state.pendingMs = (state.pendingMs or 0) + dt
        if state.pendingMs > ADS_Config.COMPONENTS.HARD_START.MOTOR_START_DELAY_MS + cfg.HANDOFF_GRACE_MS then
            return M.stopDieselRunSound(vehicle)
        end
    end
    local settling = state.confirmed
    local released = spec.physicalStarterReleased or settling or state.native
    if state.native then state.nativeMs = state.nativeMs + dt end
    local readyMs = math.max(0, dt - state.remaining)
    if state.remaining > 0 then
        state.remaining = math.max(0, state.remaining - dt)
        if state.remaining > 0 and state.road then return end
    end
    local crank = state.crank
    local rpm = crank.drive and crank.drive.rpm or crank.shaftRpm or 0
    local lead = 0
    if not released then
        -- A starter alone cannot exceed rated speed. Fade the engine back
        -- out if a few early firings fail to carry it past the clutch.
        local rated = ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
        local catch = ADS_Config.COMPONENTS.HARD_START.COMBUSTION.CATCH_RPM
        lead = math.clamp((rpm - rated) / math.max(1, catch - rated), 0, 1) * profile.LEAD_GAIN
    end
    if not state.road and not released then
        -- Only firing torque can lift the shaft this far above starter speed.
        -- Keep a tentative catch reversible if the next compression wins.
        local target = smoothRamp(lead, profile.BRIDGE_LEAD_START, 1) * profile.BRIDGE_LEAD_SHARE
        if target > 0 and state.remaining > 0 and not state.bridgeMs then startIdleBridge(vehicle, spec, state) end
        if state.bridgeMs then
            local prior = state.leadShare or 0
            state.leadShare = prior + (target - prior) * (1 - math.exp(-dt / profile.BRIDGE_ATTACK_MS))
            if target == 0 and state.leadShare < 0.001 then
                M.stop(vehicle, "vehicle.dieselIdleBridge", {fadeOutMs = cfg.ROLL_STOP_MS})
                state.bridgeMs, state.leadShare = nil, nil
            end
        end
        if state.remaining > 0 and not state.bridgeMs then return end
    end
    if not state.audible and state.remaining == 0 then
        if not released and lead == 0 then return end
        if state.intro == 0 then g_soundManager:playSample(voice) end
        state.audible = true
    end
    if not g_soundManager:getIsSamplePlaying(voice) then return M.stopDieselRunSound(vehicle) end
    local mix = 0
    if state.native then
        if state.nativeMs >= state.waitMs then
            if g_soundManager:getIsSamplePlaying(state.original) then
                state.blendMs = (state.blendMs or 0) + math.min(dt, state.nativeMs - state.waitMs)
                mix = math.min(1, state.blendMs / cfg.CROSSFADE_MS)
            elseif state.nativeMs > state.waitMs + cfg.HANDOFF_GRACE_MS then
                return M.stopDieselRunSound(vehicle)
            end
        end
    end
    local ratio = settling and 1 or math.clamp(rpm / state.idle, 0, 1)
    local previous = state.ratio or ratio
    local response = 1 - math.exp(-dt / (settling and profile.SETTLE_MS or profile.SMOOTH_MS))
    state.ratio = previous + (ratio - previous) * response
    local attack, flare = 0, 0
    if released then
        if not state.releaseMs then
            playRunUpRoll(vehicle, spec, state, cfg, dt)
            if not state.road then
                if not state.audible and not state.bridgeMs then startIdleBridge(vehicle, spec, state) end
                state.nativeCatch = state.audible and not state.bridgeMs
                state.bridgeLead = state.audible
            end
        end
        state.releaseMs = (state.releaseMs or 0) + dt
        local fadeMs = state.bridgeMs and dt or readyMs
        local attackMs = state.nativeCatch and profile.BRIDGE_ATTACK_MS or profile.FADE_IN_MS
        state.fade = math.min(1, state.fade + fadeMs / attackMs)
        if state.road then attack, flare = roadAccents(state, cfg, dt) end
    else
        state.fade = state.fade + (lead - state.fade) * response
    end
    local gain = profile.GAIN_FLOOR + (profile.IDLE_GAIN - profile.GAIN_FLOOR) * state.ratio
    local pitchRatio = state.ratio
    if state.road then
        gain = gain + cfg.CATCH_GAIN * attack + cfg.FLARE_GAIN * flare
    elseif released then
        -- A 300 rpm catch can fall below firing speed in just four ticks.
        -- Keep the low-speed motor audible under the recorded accelerating roll.
        local catch = ADS_Config.COMPONENTS.HARD_START.COMBUSTION.CATCH_RPM
        local rated = ADS_Config.ELECTRICAL.CRANK_SPEED.RATED_RPM
        local weak = settling and 0 or math.clamp((catch - rpm) / math.max(1, catch - rated), 0, 1)
        if weak > 0 or state.weak then
            local amount = (state.weak or 0) + (weak - (state.weak or 0)) * response
            state.weak = amount > 0.001 and amount or nil
            local level = 1 - cfg.WEAK_RUN_DUCK * (state.weak or 0)
            if state.roll then scaleSampleVolume(spec.samples.dieselRunUpRoll, state.rollGain * level) end
            if state.coast then scaleSampleVolume(spec.samples.starterCoast, state.coastGain * level) end
            gain = gain + amount * cfg.WEAK_RUN_GAIN
        end
        local floor = catch / state.idle
        if pitchRatio < floor then pitchRatio = floor + (pitchRatio - floor) * cfg.LOW_RPM_PITCH_SHARE end
        if state.nativeCatch then
            -- Give the machine's own loop the same crest and decay as the
            -- fallback. Add load to the note without inventing shaft speed.
            local elapsed = state.releaseMs
            local blend = smoothRamp(elapsed - profile.BRIDGE_HOLD_MS, 0, profile.BRIDGE_BLEND_MS)
            attack = profile.CATCH_LOAD * smoothRamp(elapsed, 0, profile.BRIDGE_ATTACK_MS) * (1 - blend)
            if settling then gain = gain + (1 - gain) * blend end
            mix = math.min(mix, blend)
        elseif settling then
            -- Fade any extra gain back to the stock idle level before handoff.
            state.settleMs = (state.settleMs or 0) + dt
            local blend = math.clamp((state.settleMs - profile.GAIN_HOLD_MS) / profile.GAIN_DECAY_MS, 0, 1)
            gain = gain + (1 - gain) * blend * blend * (3 - 2 * blend)
        end
    end
    -- Split power between the catch and the two copies of the motor.
    -- The stock handoff must neither shorten the accent nor double its gain.
    local motorGain = 1
    local level = gain * state.fade
    if state.bridgeMs then
        local share = state.leadShare or 0
        local bridgeGain = profile.BRIDGE_GAIN
        if released then
            state.bridgeMs = state.bridgeMs + readyMs
            local elapsed = state.releaseMs
            -- A preheated engine can catch well before the GLS clears
            -- its starter. Start the entire fade only when BOTH layers
            -- are ready. CROSSFADE_MS is for two copies of the same motor.
            -- Elapsed minus ready time stops growing at the first audible
            -- motor frame. Keep that attenuation through the blend to avoid
            -- a second peak. Only the bridge gets this extra attenuation.
            local waitMs = elapsed - state.bridgeMs - profile.BRIDGE_HOLD_MS
            if waitMs > 0 then
                local eased = smoothRamp(waitMs, 0, profile.BRIDGE_WAIT_FADE_MS)
                bridgeGain = bridgeGain * (1 - (1 - profile.BRIDGE_WAIT_GAIN) * eased)
            end
            local overlapMs = math.min(elapsed - profile.BRIDGE_HOLD_MS, state.bridgeMs)
            local blend = smoothRamp(overlapMs, 0, profile.BRIDGE_BLEND_MS)
            if state.bridgeLead then
                local attackShare = smoothRamp(elapsed, 0, profile.BRIDGE_ATTACK_MS)
                share = share + (profile.BRIDGE_SHARE - share) * attackShare
                share = share * (1 - cfg.WEAK_RUN_DUCK * (state.weak or 0))
            else
                share = 1
            end
            share = share * (1 - blend)
            if blend >= 1 then
                M.stop(vehicle, "vehicle.dieselIdleBridge", {fadeOutMs = cfg.ROLL_STOP_MS})
                state.bridgeMs = nil
            end
        end
        if state.bridgeMs then
            local offset = (pitchRatio - 1) * (1 - profile.BRIDGE_PITCH_FLOOR)
            state.bridgePitch = offset + (spec.starterPitchOffset or 0)
            state.bridgeGain = bridgeGain * level * math.sqrt(share)
            state.bridgeShare = share
            M.setPitch(vehicle, "vehicle.dieselIdleBridge", state.bridgePitch, state.bridgeGain)
            motorGain = math.sqrt(1 - share)
        end
    end
    if mix >= 1 and not state.bridgeMs then return M.stopDieselRunSound(vehicle) end
    if mix > 0 then mixNative(state, math.sqrt(mix) * motorGain) end
    if not state.audible then return end
    voice.volumeScale = state.scale * level * motorGain * math.sqrt(1 - mix)
    local pitch = profile.PITCH_FLOOR + (1 - profile.PITCH_FLOOR) * pitchRatio
    if state.weak then
        pitch = pitch + math.max(0, cfg.WEAK_PITCH_FLOOR - pitch) * state.weak
    end
    voice.pitchScale = state.pitch * pitch
    if voice.isGlsFile then
        -- Zero is idle in the stock synthesizer. Use its recorded higher
        -- revs for the flare instead of transposing the entire GLS bank.
        local load = math.max(1 - state.ratio, attack, flare)
        g_soundManager:setSampleLoopSynthesisParameters(voice, flare * cfg.FLARE_RPM_SHARE, load)
    else
        voice.pitchScale = voice.pitchScale * (1 + cfg.FLARE_PITCH * flare)
    end
end

-- Native GLS clamps synthesis at idle. Apply the dip on the existing voices
-- after their normal mix, including the borrowed one during the handoff.
-- Restore only values we still own, since FS or a crossfade may replace them.
function M.restoreDieselMiss(pulse)
    for i = 1, pulse.mixed or 0 do
        local entry = pulse[i]
        local sample = entry.sample
        if sample.pitchScale == entry.writtenPitch then sample.pitchScale = entry.pitch end
        if sample.volumeScale == entry.writtenVolume then sample.volumeScale = entry.volume end
        entry.sample = nil
    end
    pulse.mixed = 0
end

local function modulateMiss(pulse, sample, pitch, volume)
    if not sample or not sample.soundSample or sample.isEmptySample then return end
    local i = pulse.mixed + 1
    local entry = pulse[i] or {}
    pulse[i], pulse.mixed = entry, i
    entry.sample, entry.pitch, entry.volume = sample, sample.pitchScale, sample.volumeScale
    entry.writtenPitch = (entry.pitch or 1) * pitch
    entry.writtenVolume = (entry.volume or 1) * volume
    sample.pitchScale, sample.volumeScale = entry.writtenPitch, entry.writtenVolume
end

function M.updateDieselMiss(vehicle, pulse, cfg)
    M.restoreDieselMiss(pulse)
    if not ADS_Config.COMPONENTS.HARD_START.SOUND.ENABLED then return end
    local motor = vehicle.spec_motorized
    local samples = motor and motor.motorSamples
    local run = vehicle.spec_AdvancedDamageSystem.dieselRunSound
    local pitch = 1 - pulse.offset * cfg.PITCH_SHARE
    -- Fade the actual attenuation after its limiter. Otherwise a strong
    -- miss stays at maximum ducking for the first part of the transition.
    local duck = math.clamp(pulse.offset * cfg.DUCK_SCALE, 0, cfg.MAX_DUCK)
    if pulse.handoffMs and pulse.age >= cfg.ATTACK_MS then
        duck = math.clamp(pulse.handoffOffset * cfg.DUCK_SCALE, 0, cfg.MAX_DUCK) * pulse.handoffWeight
    end
    local volume = 1 - duck
    if samples then
        for _, sample in ipairs(samples) do modulateMiss(pulse, sample, pitch, volume) end
    end
    if run and run.native then modulateMiss(pulse, run.voice, pitch, volume) end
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
M.register({id = "vehicle.starterCrankingStart", xmlKey = "starterCrankingStart", scope = "vehicle"})
M.register({id = "vehicle.starterStall", xmlKey = "starterStall", scope = "vehicle"})
M.register({id = "vehicle.starterDepleted", xmlKey = "starterDepleted", scope = "vehicle"})
M.register({id = "vehicle.coldStartPuff", variants = {"coldStartPuff1", "coldStartPuff2"}, scope = "vehicle"})
M.register({id = "vehicle.coldStartCatch", xmlKey = "coldStartCatch", scope = "vehicle"})
M.register({id = "vehicle.dieselRunUpRoll", xmlKey = "dieselRunUpRoll", scope = "vehicle"})
M.register({id = "vehicle.dieselIdleBridge", xmlKey = "dieselIdleBridge", scope = "dieselStart"})
M.register({id = "vehicle.dieselCatchStop", xmlKey = "dieselCatchStop", scope = "dieselStart"})
M.register({id = "vehicle.starterCoast", xmlKey = "starterCoast", scope = "vehicle"})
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

-- ==========================================================
--                 WO-8 LOCAL PRESENTATION
-- ==========================================================
-- The face reads the same farm snapshot as EM-100, plus the replicated
-- output of this set. Only nearby motion and expiring effects run per frame.
ADS_WasteOilView = ADS_WasteOilView or {}
local M = ADS_WasteOilView
local moving = {}
local DIGITS = {[0]=63, 6, 91, 79, 102, 109, 125, 7, 127, 111}
local RUN = "tool.dieselGenerator.run"
local function row(state, name, value, flag)
    local decimal = value < 999.95
    local n = math.min(9999, math.floor(value * (decimal and 10 or 1) + 0.5))
    if state[name] ~= n then
        state[name] = n
        local a = n >= 1000 and DIGITS[math.floor(n / 1000)] or 0
        local b = n >= 100 and DIGITS[math.floor(n / 100) % 10] or 0
        local c = (decimal or n >= 10) and DIGITS[math.floor(n / 10) % 10] or 0
        setShaderParameter(state.display, name, a, b, c, DIGITS[n % 10], false)
    end
    return decimal and flag or 0
end

local function display(state, reading, multiple)
    if not reading then
        if state.visible then setVisibility(state.display, false) end
        state.visible = false
        return
    end
    local sum = reading.generatedKW or 0
    local rate = state.running and ADS_FarmGeneration.rate(state.outputKW) or 0
    local flags = row(state, "loadDigits", reading.kw + sum, 1)
        + row(state, "genDigits", state.outputKW, 2)
        + row(state, "gridDigits", reading.kw, 4)
        + row(state, "oilDigits", state.liters, 8)
        + row(state, "rateDigits", rate, 16)
        + row(state, "sumDigits", sum, 32)
    local warning = state.liters <= 0 and 2 or state.liters <= ADS_Config.WASTE_OIL_GENERATOR.LOW_L and 1 or 0
    local mode = not state.running and 0 or state.outputKW > 0 and 2 or 1
    if state.flags ~= flags or state.multiple ~= multiple or state.warning ~= warning or state.mode ~= mode then
        setShaderParameter(state.display, "lcdState", multiple and 1 or 0, flags, warning, mode, false)
        state.flags, state.multiple, state.warning, state.mode = flags, multiple, warning, mode
    end
    if not state.visible then setVisibility(state.display, true) end
    state.visible = true
end

local function setHatch(state, fraction)
    state.hatchFraction = fraction
    local smooth = fraction * fraction * (3 - 2 * fraction)
    setRotation(state.hatchNode, 0, math.rad(-105) * smooth, 0)
end

local function park(state)
    setTranslation(state.visualNode, 0, 0, 0)
    setRotation(state.flapNode, 0, 0, 0)
    state.turning = false
end

function M.initialize(item, state)
    state.phase, state.hatchFraction, state.sound = 0, 0, {}
    setVisibility(state.display, false)
end

function M.sync(item, state, initial)
    local hatchChanged = state.shownHatch ~= state.hatchOpen
    if hatchChanged then
        if initial then
            setHatch(state, state.hatchOpen and 1 or 0)
        else
            moving[item] = state
            ADS_Audio.playAt(state.hatchOpen and "world.meter.open" or "world.meter.close", state.hatchNode)
        end
    end
    if hatchChanged or state.shownRefill ~= state.refillActive or state.shownPump ~= state.pumping then
        state.shownRefill, state.shownPump, state.shownHatch = state.refillActive, state.pumping, state.hatchOpen
        ADS_WasteOilRefill.updatePresentation(item)
    end
    if state.shownRunning ~= state.running then
        state.shownRunning = state.running
        setRotation(state.switchNode, 0, 0, math.rad(state.running and -32 or 32))
        setVisibility(state.lampNode, state.running)
        if state.running and not state.audioLoaded then
            item.adsAudioToolKind = "tool.pushCart.dieselGenerator"
            ADS_Audio.loadToolSamples(item)
            state.audioLoaded = true
        end
        if not state.running and state.audioLoaded then
            ADS_Audio.resetLoop(item, RUN)
            if not initial then ADS_Audio.play(item, "tool.dieselGenerator.stop") end
            state.sound.load = nil
        end
        if not initial then ADS_Audio.playAt("world.button.press", state.switchNode) end
    end
    if state.running then
        local sound = state.sound
        local load = state.outputKW / ADS_Config.WASTE_OIL_GENERATOR.MAX_KW
        if load ~= sound.load then
            sound.introId = not initial and not sound.load and "tool.dieselGenerator.start" or nil
            sound.load, sound.pitch, sound.volumeScale = load, -0.07 - 0.04 * load, 0.65 + 0.35 * load
            ADS_Audio.updateLoop(item, RUN, sound)
        end
        if state.nearby then moving[item] = state end
    elseif state.turning then
        park(state)
    end
end

function M.refresh(instances)
    local root = g_localPlayer and g_localPlayer.rootNode
    local farmId = g_currentMission:getFarmId()
    local x, y, z
    if root and root ~= 0 then x, y, z = getWorldTranslation(root) end
    local count, reading = 0, nil
    for item in pairs(instances) do
        if item:getOwnerFarmId() == farmId then count = count + 1 end
    end
    for item, state in pairs(instances) do
        if state.visual then
            local ox, oy, oz = getWorldTranslation(item.rootNode)
            local distance = x and ((x-ox)^2 + (y-oy)^2 + (z-oz)^2) or math.huge
            state.nearby = distance <= ADS_Config.WASTE_OIL_GENERATOR.VISUAL_DISTANCE_M^2
            local inspect = distance <= ADS_Config.ELECTRICITY.METER.DISPLAY_DISTANCE_M^2 and item:getOwnerFarmId() == farmId
            if inspect then reading = reading or ADS_Electricity.getFarmReading(farmId) end
            M.sync(item, state, false)
            display(state, inspect and reading, count > 1)
        end
    end
end

function M.update(dt)
    for item, state in pairs(moving) do
        local target = state.hatchOpen and 1 or 0
        if state.hatchFraction ~= target then
            local delta = dt / ADS_Config.WASTE_OIL_GENERATOR.HATCH_MS
            setHatch(state, state.hatchOpen and math.min(1, state.hatchFraction + delta) or math.max(0, state.hatchFraction - delta))
        end
        local cfg, demand = ADS_Config.DIESEL_GENERATOR.EXHAUST, nil
        if state.running and state.nearby then
            local load = state.outputKW / ADS_Config.WASTE_OIL_GENERATOR.MAX_KW
            state.turning = true
            state.phase = (state.phase + dt * 0.04) % (2 * math.pi)
            setRotation(state.fanNode, state.phase, 0, 0)
            setRotation(state.flapNode, math.rad(25 + 15 * load + 3 * math.sin(state.phase * 2)), 0, 0)
            setTranslation(state.visualNode, 0, 0.00055 * math.sin(state.phase * 3), 0)
            demand = cfg.RATED_DEMAND * (0.08 + 0.92 * load)
        elseif state.turning then
            park(state)
        end
        if (demand or state.smoke) and ADS_ExhaustPuffs then
            state.smoke = ADS_ExhaustPuffs.updateAuxiliaryExhaust(item, state, state.smoke, state.exhaustNode, cfg, dt, demand)
        end
        if not state.turning and not state.smoke and state.hatchFraction == target then moving[item] = nil end
    end
end

function M.release(item, state)
    moving[item] = nil
    if state.smoke then ADS_ExhaustPuffs.releasePuffLayer(state.smoke) state.smoke = nil end
    if state.audioLoaded then ADS_Audio.releaseToolSamples(item) state.audioLoaded = nil end
end

function M.clear()
    moving = {}
end

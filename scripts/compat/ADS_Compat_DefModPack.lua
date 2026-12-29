-- ==========================================================
--                DEF MOD PACK (FS25_DefModPack)
-- ==========================================================
-- Add a local design to the pack's own selector. Its input, saved design,
-- floating position and consumption stay under the pack's control. Use its
-- plain bar as the fallback when the ADS speedometer is unavailable.
ADS_Compat_DefModPack = ADS_Compat_DefModPack or {}
local M = ADS_Compat_DefModPack
M.modName = "FS25_DefModPack"

local ext, design

local function selected()
    return ext ~= nil and ext.DESIGNS[ext.currentDesignIndex] == design
end

function M.isAttached(meter)
    if not selected() or not meter.admOverlaysOk or not meter.customImage then return false end
    local level, capacity = ext.getVehicleAdBlueLevelAndCapacity(meter.vehicle)
    return level ~= nil and capacity ~= nil and capacity > 0
end

local function activeDial(meter)
    if meter and meter.vehicle and meter.isVehicleDrawSafe and selected() then
        return meter.adsDefDial
    end
end

-- The pack uses these offsets for both drawing and hit testing. Keep its
-- saved free position intact, even when the previous design was far away.
local left, right = {}, {}
local function getArrows(original)
    local meter = ext.activeDisplay
    local dial = activeDial(meter)
    if not dial then return original() end
    local x, y = meter:getPosition()
    local mid = (dial.fuelX + dial.defWidth - x - meter.customImageOffsetX) / meter:scalePixelToScreenWidth(1)
    local top = (dial.fuelY - y - meter.customImageOffsetY) / meter:scalePixelToScreenHeight(1) + 191
    left.x, right.x = mid - 5 - ext.TRIANGLE_LEFT_SIZE.width, mid + 5
    left.y, right.y = top, top
    return left, right
end

-- The pack's fixed warning arc assumes a stock-width speedometer. Its
-- original overlay follows the live dial here, including compact clusters.
local function drawLowWarning(meter, ratio)
    local arc = meter.warningExtraImage
    if ratio > 0.15 or not arc then return end
    local x, y = meter.speedBg:getPosition()
    arc:setPosition(x + meter.speedGaugeCenterOffsetX - arc.width * 0.5,
        y + meter:scalePixelToScreenHeight(66))
    arc:setColor(1, 0.1233, 0, math.abs(math.cos(g_time / 300)))
    arc:render()
end

-- The modern empty-tank banner is part of the pack's floating renderer.
-- Reuse its translated warning and banner without drawing a second gauge.
local function drawEmptyWarning(meter, i18n)
    local text = i18n:getText("adblue_warning_engine_text")
    local height = meter:scalePixelToScreenHeight(34)
    local size = meter:scalePixelToScreenHeight(15)
    local width = math.min(meter:scalePixelToScreenWidth(400), 0.98)
    local x, y = meter:getPosition()
    x = math.max(0, math.min(1, x) - width)
    y = math.min(1 - height, y + meter:scalePixelToScreenHeight(256))
    local banner = meter.admOverlays.banner
    banner:setPosition(x, y)
    banner:setDimension(width, height)
    banner:setColor(0.035, 0.04, 0.045, 0.92)
    banner:render()
    setTextBold(true)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(1, 0.85, 0.7, 1)
    local measured = getTextWidth(size, text)
    if measured > width * 0.94 then size = size * width * 0.94 / measured end
    renderText(x + width * 0.5, y + height * 0.5, size, text)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BASELINE)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextBold(false)
end

function M.install(env)
    if ADS_Utils.isHeadlessServer() or design then return true end
    local api = env.SpeedMeterDisplayExt
    -- Do not claim another version's saved slot or patch a different HUD API.
    if not api or not api.DESIGNS or #api.DESIGNS ~= 12
        or not api.DESIGNS[5] or not api.DESIGNS[5].settings or api.DESIGNS[5].settings.DESIGN_STYLE ~= "g_bar"
        or not api.getVehicleAdBlueLevelAndCapacity or not api.drawModernStyle
        or not api.getHudHitBox or not api.getTriangleOffsets or not api.loadSavedPosition then
        ADS_Compat.log("DEF Mod Pack HUD layout not supported, keeping its original designs")
        return true
    end

    local settings = {}
    for key, value in pairs(api.DESIGNS[5].settings) do settings[key] = value end
    settings.SHOW_WARNING_TACHO_BACKGROUND = false
    design = {name = g_i18n:getText("ads_def_dashboard"), settings = settings}
    ext = api
    api.DESIGNS[13] = design

    local hitBox, arrows, draw = api.getHudHitBox, api.getTriangleOffsets, api.drawModernStyle
    api.getHudHitBox = function(meter)
        if activeDial(meter) then return -1, -1, 0, 0 end
        return hitBox(meter)
    end
    api.getTriangleOffsets = function()
        return getArrows(arrows)
    end
    api.drawModernStyle = function(meter, level, capacity, ...)
        if selected() and capacity > 0 then
            local ratio = level / capacity
            drawLowWarning(meter, ratio)
            local dial = activeDial(meter)
            if dial then
                ADS_SpeedMeter.drawDefGauge(meter, dial, ratio)
                if level <= 0.01 then drawEmptyWarning(meter, env.g_i18n or g_i18n) end
                return
            end
        end
        return draw(meter, level, capacity, ...)
    end

    -- The HUD may have been constructed before loadMap. Its first read
    -- would have resolved saved index 13 to the pack's default design.
    if api.activeDisplay and api.activeDisplay.adBlueIconsInitialized then
        api.loadSavedPosition()
    end
    return true
end

ADS_Compat.register(M)

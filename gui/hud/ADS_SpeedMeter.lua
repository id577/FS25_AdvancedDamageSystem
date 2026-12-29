-- All period instruments share the same anchors and register layout.
-- Mechanical registers keep fractional operating time and roll cruise changes in either direction.
-- Through 1999 separate hour and cruise bezels match the service housing.
-- The 2000-05 inverse LCD has a dedicated narrow cruise window.
-- The right half of each surround mirrors the dashboard relief below the scale and controls.
-- Brass and chrome give way to a dark bezel and coloured scale in 1971.
-- Both 1980 gauge layouts use the same fluted case and orange pointer.
-- The 1985 panel adds a powered ten-segment fuel gauge alongside its mechanical pointer and drums.
-- From 1990 the pointer and electronic readouts share panel power. Physical scales and bezels remain visible.
-- The 1995 numeric panel keeps the live consumption column beside the fuel gauge.
-- The 2000 inverse LCD shares amber dimming and the ignition check with the side gauges.
-- The 2006 colour panel has ivory digits, green fuel segments and steel service-style bezels.
-- The 2011 matrix panel shares glyphs, graphite trim and the late service pass with the dashboard.
-- The 2016 TFT clips the luminous arc radially at the filtered pointer angle.
-- From 2021 a luminous tip and fading motion trail replace the needle. The dashboard owns the startup clock.
-- The digital cluster uses the hub space for speed, a continuous fuel level and unboxed readouts.
-- Its hours and icon centre as a unit. Cruise and steering share the left panel's separators.
-- Both backings isolate the dashboard windows when the two opacities differ.
-- The model's dial overrides the personal choice. The dashboard owns the service
-- register and draws the queued needle or arc above it, regardless of era.
-- Native drawing still owns visibility, gears, status and attachment layout.
-- DEF Mod Pack's optional ADS design shares the selected fuel gauge and reserves
-- one more column only while the native speedometer is laying out a DEF vehicle.
-- Keep the game's 232 px footprint, centre (117,116) and all external anchors.
ADS_SpeedMeter = ADS_SpeedMeter or {}
local M = ADS_SpeedMeter

-- ==========================================================
--                     DARK TACHOMETER
-- ==========================================================

local CREAM = {0.9, 0.78, 0.53, 1}
local WHITE = {0.94, 0.94, 0.94, 1}
local AMBER = {1, 0.79, 0.48, 1}
local DIMMED_SCALE = {0.76, 0.65, 0.50, 1}
local FUEL_DAY = {0.64, 0.75, 0.15, 1}
local FUEL_NIGHT = {0.49, 0.49, 0.075, 1}
local TFT_NIGHT = {0.64, 0.7, 0.77, 1}
local DIGITAL_NIGHT = {0.72, 0.72, 0.72, 1}
local STYLES = {
    ivory = {atlas = "ivorySpeedMeter.dds", ink = {0.91, 0.77, 0.54, 1}},
    sector = {atlas = "sectorSpeedMeter.dds", ink = {0.91, 0.84, 0.66, 1}},
    lamps = {atlas = "lampsSpeedMeter.dds", ink = WHITE, trim = WHITE},
    four = {atlas = "fourSpeedMeter.dds", ink = WHITE, trim = WHITE},
    bars = {atlas = "barsSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true},
    lcd = {atlas = "lcdSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true},
    numeric = {atlas = "numericSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true},
    amber = {atlas = "amberSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, inverse = true},
    color = {atlas = "colorSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, inverse = true, colorLcd = true},
    matrix = {atlas = "matrixSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, matrix = true},
    framed = {atlas = "framedSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, tft = true},
    modern = {atlas = "modernSpeedMeter.dds", ink = WHITE, trim = WHITE, lcd = true, tft = true, digital = true}
}

local function layer(texture, x, y, w, h)
    local overlay = Overlay.new(texture, 0, 0, 0, 0)
    overlay:setUVs(GuiUtils.getUVs({x, y, w or 512, h or 512}, {1024, 1024}))
    return overlay
end

local function skipRender() end

-- Cache each atlas on first use. The stock opacity adjustment only needs
-- the backing masks and never creates the moving parts or the registers.
local function getSkin(hud, id)
    hud.speedMeterSkins = hud.speedMeterSkins or {}
    local skin = hud.speedMeterSkins[id]
    if not skin then
        local style = STYLES[id]
        local texture = ADS_Hud.modDirectory .. "images/textures/ui/" .. style.atlas
        -- Padded joins prevent transparent seams when the strip stretches.
        skin = {texture = texture, ink = style.ink, trim = style.trim or CREAM, style = style,
            face = layer(texture, 0, 0, 504, 512),
            strip = style.digital and layer(texture, 548, 512, 8, 512) or layer(texture, 848, 568, 160, 448),
            cap = layer(texture, 560, 512, 52, 512)}
        hud.speedMeterSkins[id] = skin
    end
    return skin
end

-- On the needleless digital dial three sections fill up, across and down. Each is
-- monotone on its crop axis. Precompute two-degree cuts at the 99 px radius
-- so the live arc takes at most three draws, with no per-frame UV tables.
local function newDigitalArc(texture)
    local sections = {}
    for i = 1, 3 do
        sections[i] = {overlay = Overlay.new(texture, 0, 0, 0, 0), cuts = {}}
    end
    local function cut(section, step, u, v, x, y, w, h)
        sections[section].cuts[step] = {x = x, y = y, w = w, h = h,
            uvs = GuiUtils.getUVs({u, v, 2 * w, 2 * h}, {1024, 1024})}
    end
    for step = 1, 40 do
        local rise = step == 40 and 140 or 55 + math.floor(99 * math.cos(math.rad(120 - step * 2)) + 0.5)
        local span = step == 40 and 136 or 68 + math.floor(99 * math.sin(math.rad(step * 2 - 40)) + 0.5)
        local drop = step == 40 and 140 or 85 - math.floor(99 * math.cos(math.rad(40 + step * 2)) + 0.5)
        cut(1, step, 8, 800 - 2 * rise, -107, -55, 48, rise)
        cut(2, step, 224, 520, -68, 68, span, 38)
        cut(3, step, 112, 520, 59, 85 - drop, 48, drop)
    end
    return sections
end

local function drawDigitalSections(dial)
    if dial.lostPower then return end
    local steps = math.floor(dial.position * 120 + 0.5)
    for _, section in ipairs(dial.arc) do
        if steps <= 0 then break end
        local cut = section.cuts[math.min(steps, 40)]
        local part = section.overlay
        if section.current ~= cut then
            local dx, dy = dial.width / 232, dial.height / 232
            part:setUVs(cut.uvs)
            part:setPosition(dial.x + dx * cut.x, dial.y + dy * cut.y)
            part:setDimension(dx * cut.w, dy * cut.h)
            section.current = cut
        end
        part:render()
        steps = steps - 40
    end
end

-- The TFT atlas has two 80-degree sweeps at 2 texels/px, starting at
-- twelve o'clock. Only the last sweep includes the red zone.
local function newNeedleArc()
    local texture = ADS_Hud.modDirectory .. "images/textures/ui/framedRpmArc.dds"
    local sections = {}
    for i = 1, 3 do
        sections[i] = {overlay = Overlay.new(texture, 0, 0, 0, 0), uvs = {},
            origin = (i == 3 and 288 or 32) / 512}
    end
    return sections
end

local function arcCorner(section, index, c, s, x, y)
    section.uvs[index] = section.origin + (x * c + y * s) / 256
    section.uvs[index + 1] = (512 - 400) / 512 + (y * c - x * s) / 256
end

local function drawNeedleArc(dial)
    if dial.lostPower then return end
    local remaining = dial.position * 240
    for i, section in ipairs(dial.arc) do
        -- Ignore the subpixel residual of the damped needle at a seam.
        if remaining < 0.000001 then break end
        local fill = math.min(remaining, 80)
        local part = section.overlay
        if section.current ~= fill then
            -- The right edge of the rotating quad runs through the hub.
            -- Counter-rotate its UVs so the graduations stay fixed underneath.
            local angle = math.rad(fill)
            local c, s = math.cos(angle), math.sin(angle)
            local width, bottom = 107 * s, 90 * c
            arcCorner(section, 1, c, s, -width, bottom)
            arcCorner(section, 3, c, s, -width, 107)
            arcCorner(section, 5, c, s, 0, bottom)
            arcCorner(section, 7, c, s, 0, 107)
            local dx, dy = dial.width / 232, dial.height / 232
            part:setUVs(section.uvs)
            part:setPosition(dial.x - dx * width, dial.y + dy * bottom)
            part:setDimension(dx * width, dy * (107 - bottom))
            part:setRotation(math.rad(120 - (i - 1) * 80 - fill), dx * width, -dy * bottom)
            section.current = fill
        end
        part:render()
        remaining = remaining - 80
    end
end

-- The two apertures use the service atlas's era order. Keep the rolling
-- drums and day/night LCD glass underneath, including the original unit slot.
local function registerBezel(row, cruise, lcd)
    local width = cruise and 30 or lcd and 54 or 64
    local bezel = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/registerBezels.dds", 0, 0, 0, 0)
    bezel:setUVs(GuiUtils.getUVs({cruise and 288 or 0, 16 + row * 128, width * 4, 96}, {512, 1024}))
    bezel.pixelWidth = width
    bezel.inset = cruise and 3 or 4
    return bezel
end

local function createDial(skin, id)
    local texture = skin.texture
    local dial = {backing = skin, ticks = layer(texture, 512, 0),
        gear = layer(texture, 632, 520, 104, 104),
        labels = {}, lcd = skin.style.lcd, inverse = skin.style.inverse, colorLcd = skin.style.colorLcd,
        matrix = skin.style.matrix, tft = skin.style.tft, digital = skin.style.digital}
    -- Mirror only the circular relief. The outer instrument band and
    -- its coloured warning segments stay on the left.
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local outer, span = extension.outerRadius, extension.depthRight
    dial.rim = Overlay.new(ADS_Hud.modDirectory .. extension.depthTexture, 0, 0, 0, 0)
    dial.rim:setUVs(GuiUtils.getUVs({outer, 0, -span, 232}, {outer + span, 232}))
    if dial.digital then
        -- Tight light masks with transparent gutters. Rotating full-size
        -- quads can expose faint square edges after texture compression.
        dial.tip = layer(texture, 256, 800, 64, 96)
        dial.trail = Overlay.new(texture, 0, 0, 0, 0)
        dial.rising = GuiUtils.getUVs({8, 832, 224, 96}, {1024, 1024})
        dial.falling = GuiUtils.getUVs({248, 640, 224, 96}, {1024, 1024})
    else
        dial.rule = layer(texture, 632, 648, 112, 12)
        dial.needle = dial.tft and layer(texture, 208, 720, 304, 304) or layer(texture, 0, 512)
    end
    if dial.tft then dial.arc = dial.digital and newDigitalArc(texture) or newNeedleArc() end
    if dial.lcd then
        -- Both sockets keep the service bezel's corner radius without stretching
        -- the narrow cruise frame or consuming the adjacent odometer row.
        local framed = dial.colorLcd or dial.matrix or (dial.tft and not dial.digital)
        local hoursFrame = framed and layer(texture, 840, 518, 100, 42)
        local cruiseFrame = framed and layer(texture, 952, 518, 52, 42)
        if id == "amber" then
            -- The full-width inverse glass loses its side edges at 24 px.
            cruiseFrame = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/registerBezels.dds", 0, 0, 0, 0)
            cruiseFrame.inverseUVs = GuiUtils.getUVs({288, 912, 96, 76}, {512, 1024})
            cruiseFrame:setUVs(cruiseFrame.inverseUVs)
        end
        if dial.matrix or dial.tft then
            dial.hours, dial.cruise = {frame = hoursFrame}, {frame = cruiseFrame}
        else
            dial.hours = ADS_Hud.newLcdCounter(false, dial.inverse, nil, hoursFrame)
            local cruiseGlyphs = id == "amber" and "images/textures/ui/inverseReadings.dds" or nil
            dial.cruise = ADS_Hud.newLcdCounter(true, dial.inverse, cruiseGlyphs, cruiseFrame)
        end
        dial.glass = Overlay.new(texture, 0, 0, 0, 0)
        dial.dayGlass = GuiUtils.getUVs({752, 520, 32, 496}, {1024, 1024})
        dial.nightGlass = GuiUtils.getUVs({792, 520, 32, 496}, {1024, 1024})
    else
        dial.glass = layer(texture, 752, 520, 72, 496)
        dial.hours = ADS_Hud.newCounterDrums()
        dial.cruise = ADS_Hud.newCounterDrums(true)
        dial.hours.mark:setColor(unpack(skin.trim))
    end
    local index = ADS_Config.DASHBOARD_INDEX[id]
    if index <= ADS_Config.DASHBOARD_INDEX.numeric then
        local row = index - ADS_Config.DASHBOARD_INDEX.ivory
        dial.hours.bezel = registerBezel(row, false, dial.lcd)
        dial.cruise.bezel = registerBezel(row, true, dial.lcd)
    end
    if dial.digital then
        dial.liquid = layer(texture, 656, 688, 40, 320)
    elseif skin.style.segmentedFuel then
        -- Crop one illuminated strip from the bottom. Each cell has the same
        -- pitch as its unlit socket, regardless of fuel level or HUD scale.
        dial.liquid = Overlay.new(texture, 0, 0, 0, 0)
        dial.fuelUVs = {}
        for lit = 1, 10 do
            dial.fuelUVs[lit] = GuiUtils.getUVs({656, 1008 - lit * 32, 40, lit * 32}, {1024, 1024})
        end
    else
        dial.liquid = layer(texture, 840, 520, 24, 32)
        dial.float = layer(texture, 880, 520, 48, 20)
    end
    local radius = dial.digital and 73 or 66
    for i = 0, 6 do
        local angle = math.rad(i * 40 - 120)
        dial.labels[i + 1] = {x = math.sin(angle) * radius, y = math.cos(angle) * radius}
    end
    return dial
end

function M.release(hud)
    if not hud.speedMeterSkins then return end
    for _, skin in pairs(hud.speedMeterSkins) do
        skin.face:delete()
        skin.strip:delete()
        skin.cap:delete()
        local dial = skin.dial
        if dial then
            dial.ticks:delete()
            dial.rim:delete()
            if dial.digital then
                dial.tip:delete()
                dial.trail:delete()
            else
                dial.needle:delete()
                dial.rule:delete()
            end
            dial.gear:delete()
            dial.glass:delete()
            dial.liquid:delete()
            if dial.float then dial.float:delete() end
            if dial.arc then
                for _, section in ipairs(dial.arc) do section.overlay:delete() end
            end
            if dial.hours.bezel then
                dial.hours.bezel:delete()
                dial.cruise.bezel:delete()
            end
            if dial.matrix or (dial.tft and not dial.digital) then
                dial.hours.frame:delete()
                dial.cruise.frame:delete()
            elseif not dial.digital then
                local deleteCounter = dial.lcd and ADS_Hud.deleteLcdCounter or ADS_Hud.deleteCounterDrums
                deleteCounter(dial.hours)
                deleteCounter(dial.cruise)
            end
        end
    end
    hud.speedMeterSkins = nil
end

local function layout(dial, meter, cx, cy)
    local w, h = meter.speedBg.width, meter.speedBg.height
    if dial.x == cx and dial.y == cy and dial.width == w and dial.height == h then return end
    dial.x, dial.y, dial.width, dial.height = cx, cy, w, h
    dial.ticks:setPosition(cx - w * 0.5, cy - h * 0.5)
    dial.ticks:setDimension(w, h)
    dial.rim:setPosition(cx, cy - h * 0.5)
    dial.rim:setDimension(w * ADS_Hud.SPEEDMETER_EXTENSION.depthRight / 232, h)
    if dial.digital then
        -- Both sprites cover y = 72..120 relative to the stock dial centre.
        local dx, dy = w / 232, h / 232
        dial.lightPivotY = -72 * dy
        dial.tip:setPosition(cx - 16 * dx, cy - dial.lightPivotY)
        dial.tip:setDimension(32 * dx, 48 * dy)
        dial.trail:setPosition(cx - 56 * dx, cy - dial.lightPivotY)
        dial.trail:setDimension(112 * dx, 48 * dy)
    else
        dial.needle:setPosition(cx - w * 0.5, cy - h * 0.5)
        dial.needle:setDimension(w, h)
    end
    if dial.arc then
        for _, section in ipairs(dial.arc) do section.current = nil end
    end
    for _, label in ipairs(dial.labels) do
        label.screenX, label.screenY = cx + label.x * w / 232, cy + label.y * h / 232
    end
end

local function prepare(hud, meter)
    local vehicle = meter.vehicle
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local style = spec and ADS_Config.getSpeedMeterIndex(spec) or 0
    if style == 0 or ADS_Utils.isHeadlessServer()
        or not ADS_Hud.getIsSpeedMeterExtended(vehicle)
        or AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        or not meter.drawSpeedMeter or not meter.speedIndicatorBg or not meter.speedTextSize or not meter.gaugeUnitTextSize then
        return nil
    end
    local motor = vehicle.spec_motorized and vehicle.spec_motorized.motor
    if not motor or not motor.getLastMotorRpm or not motor.getMaxRpm then return nil end
    local index = ADS_Config.resolveHudStyle(vehicle, style)
    local id = ADS_Config.HUD_DASHBOARDS[index].id
    local skin = getSkin(hud, id)
    skin.dial = skin.dial or createDial(skin, id)
    return skin.dial
end

-- A translucent fill over the main background could only darken GENERAL.
-- When the sliders differ, start at the lower opacity and darken only the
-- rounded interior or its corners. Equal settings need no clipping.
local function drawDigitalBacking(status, alpha, part, x, y, isCap)
    local left, right = status.left, status.right
    local bottom, top = status.bottom, status.top
    local x2, y2 = x + part.width, y + part.height
    if alpha == part.a or right <= left then
        part:render()
        return
    end
    if right <= x or left >= x2 then
        part:render()
    else
        part:render(x, y, x2, bottom)
        part:render(x, top, x2, y2)
        if x < left then part:render(x, bottom, left, top) end
        if x2 > right then part:render(right, bottom, x2, top) end
    end
    if isCap then
        local low, high = math.min(part.a, alpha), math.max(part.a, alpha)
        local mask = alpha > part.a and status.fill or status.corners
        if low > 0 then drawFilledRect(left, bottom, right - left, top - bottom, 0, 0, 0, low) end
        mask:setPosition(left, bottom)
        mask:setDimension(right - left, top - bottom)
        mask:setColor(0, 0, 0, (high - low) / (1 - low))
        mask:render()
    end
end

-- Split only intersecting parts. Render the original UVs at dashboard
-- opacity inside each window, without adding a second fill underneath it.
-- The three disjoint windows bound recursion and require no frame allocations.
local function drawInstrumentBacking(part, slots, alpha, first, left, bottom, right, top)
    if right <= left or top <= bottom then return end
    for i = first, #slots do
        local rect = slots[i]
        if rect.active and rect.right > left and rect.left < right and rect.top > bottom and rect.bottom < top then
            local x1, x2 = math.max(left, rect.left), math.min(right, rect.right)
            local y1, y2 = math.max(bottom, rect.bottom), math.min(top, rect.top)
            drawInstrumentBacking(part, slots, alpha, i + 1, left, bottom, right, y1)
            drawInstrumentBacking(part, slots, alpha, i + 1, left, y2, right, top)
            drawInstrumentBacking(part, slots, alpha, i + 1, left, y1, x1, y2)
            drawInstrumentBacking(part, slots, alpha, i + 1, x2, y1, right, y2)
            local original = part.a
            if alpha > 0 then
                part:setColor(nil, nil, nil, alpha)
                part:render(x1, y1, x2, y2)
                part:setColor(nil, nil, nil, original)
            end
            return
        end
    end
    if part.a <= 0 then return end
    if first == 1 then
        part:render()
    else
        part:render(left, bottom, right, top)
    end
end

-- Keep all three live background anchors. The dial mask meets the stretch
-- strip at the same colour and opacity even when a mod widens the panel.
function M.drawBackground(meter, stock, originalRender, ...)
    local hud = ADS_Main.hud
    local vintage = meter.adsVintageDial ~= nil
    local boost = ADS_Config.HUD.SPEED_METER_OPACITY_BOOST
    local backing = vintage and meter.adsVintageDial.backing or getSkin(hud, "ivory")
    if backing.boost ~= boost or backing.vintage ~= vintage then
        -- Native overlays at alpha 1 have transparency baked into the image.
        -- Darken behind those pixels without redrawing native icons or hooks.
        local base = ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4]
        local alpha = ADS_Hud.getBoostedAlpha(base, boost)
        if not vintage then alpha = (alpha - base) / (1 - base) end
        local tint = vintage and 1 or 0
        backing.face:setColor(tint, tint, tint, alpha)
        backing.strip:setColor(tint, tint, tint, alpha)
        backing.cap:setColor(tint, tint, tint, alpha)
        backing.boost, backing.vintage = boost, vintage
    end
    local part = stock == meter.speedBg and backing.face or stock == meter.speedBgScale and backing.strip or backing.cap
    local x, y = stock:getPosition()
    part:setPosition(x, y)
    part:setDimension(stock.width, stock.height)
    local status = meter.adsModernStatus
    local slots = meter.adsInstrumentBackings
    if slots then
        local alpha = vintage and slots.alpha or slots.stockBoostAlpha
        drawInstrumentBacking(part, slots, alpha, 1, x, y, x + part.width, y + part.height)
    elseif status then
        -- Only clip our extra opacity behind the stock image. Its native
        -- draw and any chained mod callbacks still run once, unchanged.
        local alpha = vintage and status.alpha or status.stockBoostAlpha
        drawDigitalBacking(status, alpha, part, x, y, stock == meter.speedBgRight)
    else
        part:render()
    end
    if not vintage then return originalRender(stock, ...) end
    if originalRender ~= Overlay.render then
        -- Preserve chained overlay callbacks, without a second panel fill.
        local alpha = stock.a
        stock:setColor(nil, nil, nil, 0)
        local ok, result = pcall(originalRender, stock, ...)
        stock:setColor(nil, nil, nil, alpha)
        if not ok then error(result) end
        return result
    end
end

-- ==========================================================
--                  FUEL, GEARS AND STEERING
-- ==========================================================

local function drawTank(dial, x, y, dx, dy, glass, fraction, def)
    if glass then
        dial.glass:setPosition(x - 9 * dx, y)
        dial.glass:setDimension(18 * dx, 130 * dy)
        dial.glass:render()
    end
    fraction = dial.check and 1 or math.clamp(fraction, 0, 1)
    if fraction <= 0 or (dial.lostPower and not dial.float) then return true end
    local bottom = y + 6 * dy
    local low = not dial.lostPower and fraction <= 0.1
    local alpha = low and math.abs(math.cos(g_time / 300)) or 1
    if def and not low and (dial.colorLcd or dial.matrix or dial.tft) then
        local light = dial.backlit and 0.6 or 1
        dial.liquid:setColor(0.055 * light, 0.51 * light, light, 1)
    elseif dial.fuelTint and not low then
        dial.liquid:setColor(unpack(dial.fuelTint))
    else
        dial.liquid:setColor(1, low and 0.12 or 1, low and 0.06 or 1, alpha)
    end
    if dial.digital then
        dial.liquid:setPosition(x - 5 * dx, bottom)
        dial.liquid:setDimension(6 * dx, 118 * dy * fraction)
        dial.liquid:render()
        return true
    elseif dial.fuelUVs then
        local lit = math.max(1, math.floor(fraction * 10 + 0.5))
        if lit ~= dial.lit then
            dial.lit = lit
            dial.liquid:setUVs(dial.fuelUVs[lit])
        end
        dial.liquid:setPosition(x - 6 * dx, bottom)
        dial.liquid:setDimension(8.75 * dx, 118 * dy * lit / 10)
        dial.liquid:render()
        return true
    end
    local level = 118 * dy * fraction
    dial.liquid:setPosition(x - 2.5 * dx, bottom)
    dial.liquid:setDimension(5 * dx, level)
    dial.liquid:render()
    dial.float:setPosition(x - 6 * dx, bottom + level - 2.5 * dy)
    dial.float:setDimension(12 * dx, 5 * dy)
    dial.float:setColor(1, low and 0.15 or 1, low and 0.08 or 1, alpha)
    dial.float:render()
    return true
end

-- The game supplies the unfilled pass first, then a proportional fill.
-- Follow the live fuel icon to avoid consuming a DEF or repair bar pass.
function M.drawFuelBar(meter)
    local dial = meter.adsVintageDial
    if not dial.onFuel or not dial.barWidth or not meter.barMaxScaleWidth or meter.barMaxScaleWidth <= 0 then
        return false
    end
    local glass = not dial.glassDrawn
    if glass then
        dial.glassDrawn = true
        if dial.defWidth then meter.adsDefDial = dial end
    elseif dial.check then
        return true
    end
    -- An empty tank has no second pass. Test the entire strip on the first.
    return drawTank(dial, dial.fuelX, dial.fuelY, meter.speedBg.width / 232, meter.speedBg.height / 232,
        glass, glass and 0 or dial.barWidth / meter.barMaxScaleWidth, false)
end

-- DEF's own draw runs after the native bars, so the same overlays can be
-- reused without interleaving the two fuel passes or allocating a second skin.
function M.drawDefGauge(meter, dial, ratio)
    local dx, dy = meter.speedBg.width / 232, meter.speedBg.height / 232
    local x, y = dial.fuelX + dial.defWidth, dial.fuelY
    drawTank(dial, x, y, dx, dy, true, ratio, true)
end

local function drawHeader(icon)
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    icon:setColor(CREAM[1], CREAM[2], CREAM[3], a)
    local ok, result = pcall(icon.adsHeaderOriginalRender, icon)
    icon:setColor(r, g, b, a)
    if not ok then error(result) end
end

function M.drawHeaders(meter)
    if meter.adsGearHeader then drawHeader(meter.gearIcon) end
    if meter.adsFuelHeader then drawHeader(meter.fuelIcon) end
end

local function renderGearButton(icon)
    local button = icon.adsGearButton
    button:setPosition(icon:getPosition())
    button:setDimension(icon.width, icon.height)
    button:setColor(nil, nil, nil, icon.a)
    button:render()
end

local function renderAssistIcon(icon, ...)
    -- Keep ready and active states distinguishable from the idle icon.
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    if r == 1 and g == 1 and b == 1 then
        local trim = icon.adsAssistTrim
        icon:setColor(trim[1], trim[2], trim[3], a)
    elseif r == HUD.COLOR.ACTIVE[1] and g == HUD.COLOR.ACTIVE[2] then
        icon:setColor(1, 0.42, 0.045, a)
    end
    local ok, result = pcall(icon.adsAssistRender, icon, ...)
    icon:setColor(r, g, b, a)
    if not ok then error(result) end
    return result
end

local function setAssistStyle(icon, trim)
    if not icon then return end
    icon.adsAssistTrim = trim
    if trim then
        icon.adsAssistRender = icon.render
        icon.render = renderAssistIcon
    else
        icon.render = icon.adsAssistRender
        icon.adsAssistRender = nil
    end
end

local function drawDigitalSeparator(left, lineY, width, py)
    local arc = ADS_Hud.DASHBOARD_ARC
    local divider = ADS_Main.hud.dashboardSeparator
    local snappedY = math.floor(lineY * g_screenHeight + 0.5) / g_screenHeight
    divider:setPosition(left, snappedY - arc.separatorBelow * py)
    divider:setDimension(width, arc.separatorHeight * py)
    divider:render()
end

local function drawAssistRule(meter, dial, cx, cy)
    if not dial.assist then return end
    local px, py = dial.width / 232, dial.height / 232
    local x, y = meter:getPosition()
    local lineY = y + meter.aiSeperatorOffsetY
    local dy = (cy - lineY) / py
    local rim = math.sqrt(math.max(0, 117 * 117 - dy * dy))
    if dial.digital then
        -- Allow the soft ends to extend past the steering icon and label.
        local left = math.max(cx + (rim + 4) * px, x + meter.aiIconOffsetX - 5 * px)
        local right = math.min(x - 7 * px, x + dial.ruleEnd + 7 * px)
        if right > left then drawDigitalSeparator(left, lineY, right - left, py) end
        return
    end
    local left = math.max(cx + (rim + 4) * px, x + meter.aiIconOffsetX + 5 * px)
    local right = x + dial.ruleEnd
    if right <= left then return end
    dial.rule:setPosition(left, lineY - 2 * py)
    dial.rule:setDimension(right - left, 4 * py)
    dial.rule:render()
end

-- Scope presentation changes to one native draw, including hooks installed
-- by other mods. No stock dimensions or icons are replaced between frames.
function M.drawPanel(meter, original, ...)
    local dial = prepare(ADS_Main.hud, meter)
    meter.adsDialUsesStartupClock = dial and (dial.inverse or dial.digital)
    if not dial then return original(meter, ...) end
    meter.adsVintageDial, meter.adsVintagePanel = dial, true
    dial.lostPower = ADS_Hud.getIsDashboardUnpowered(meter.vehicle.spec_AdvancedDamageSystem)
    if dial.lcd then
        local backlit = ADS_Hud.getIsDashboardBacklit(meter.vehicle, dial.lostPower)
        if dial.inverse then
            local state, off, cranking = ADS_Hud.getDashboardMotorState(meter.vehicle, dial.lostPower)
            dial.check = ADS_Main.hud:updateSegmentCheck(true, true, off, state, cranking, g_time or 0)
        end
        if dial.backlit ~= backlit then
            dial.backlit = backlit
            dial.glass:setUVs(backlit and dial.nightGlass or dial.dayGlass)
            if dial.tft then
                local arc = ADS_Hud.DASHBOARD_ARC
                local night = dial.digital and DIGITAL_NIGHT or TFT_NIGHT
                dial.tint = backlit and night or dial.digital and WHITE or arc.digitalWhite
                dial.fuelTint = backlit and FUEL_NIGHT or arc.ringColors.normal
                for _, section in ipairs(dial.arc) do
                    section.overlay:setColor(unpack(backlit and night or WHITE))
                end
            elseif dial.colorLcd or dial.matrix then
                dial.tint = ADS_Hud.getColorLcdTint(backlit)
                dial.fuelTint = backlit and FUEL_NIGHT or FUEL_DAY
            elseif dial.inverse then
                dial.tint = ADS_Hud.getInverseColor(backlit)
                dial.fuelTint = dial.tint
            end
            local light = dial.tft and dial.tint or backlit and ((dial.inverse or dial.matrix) and DIMMED_SCALE or AMBER) or WHITE
            dial.ticks:setColor(unpack(light))
            dial.gear:setColor(unpack(light))
        end
    end
    dial.onFuel, dial.glassDrawn, dial.fuelX, dial.barWidth = false, false, nil, nil
    local gear = meter.gearBg
    local gearRender = gear and gear.render
    local gearTextSize = meter.gearTextSize
    local gearOff = dial.lcd and dial.lostPower
    if gear then
        gear.adsGearButton = dial.gear
        gear.render = gearOff and skipRender or renderGearButton
    end
    if gearOff then meter.gearTextSize = 0 end
    local offset, width = meter.aiSeperatorOffsetX, meter.aiSeperatorWidth
    dial.assist = meter.vehicle.getAIAutomaticSteeringState ~= nil and offset ~= nil and width ~= nil
    if dial.assist then
        dial.ruleEnd = offset + width
        -- The short-lived mode name uses the midpoint of this same line.
        meter.aiSeperatorOffsetX, meter.aiSeperatorWidth = offset + width * 0.5, 0
        setAssistStyle(meter.aiSteeringIcon, dial.tint or dial.backing.trim)
        setAssistStyle(meter.aiWorkerIcon, dial.tint or dial.backing.trim)
    end
    -- The right cap stays fixed. Moving the first slot also moves the gear,
    -- consumption and status slots, including their projected backing masks.
    local fuelWidth, fuelOffset = meter.fuelBarScaleWidth, meter.fuelOffsetX
    dial.defWidth = nil
    if fuelWidth and fuelOffset and ADS_Compat_DefModPack and ADS_Compat_DefModPack.isAttached(meter) then
        dial.defWidth = meter:scalePixelToScreenWidth(26)
        meter.fuelBarScaleWidth, meter.fuelOffsetX = fuelWidth + dial.defWidth, fuelOffset - dial.defWidth
    end
    local ok, result = pcall(original, meter, ...)
    if dial.defWidth then
        meter.fuelBarScaleWidth, meter.fuelOffsetX = fuelWidth, fuelOffset
    end
    if dial.assist then
        meter.aiSeperatorOffsetX, meter.aiSeperatorWidth = offset, width
        setAssistStyle(meter.aiSteeringIcon, nil)
        setAssistStyle(meter.aiWorkerIcon, nil)
    end
    if gear then gear.render, gear.adsGearButton = gearRender, nil end
    if gearOff then meter.gearTextSize = gearTextSize end
    meter.adsVintageDial = nil
    if not ok then error(result) end
    return result
end

-- Work in fractions of the existing 240-degree scale. The signed lag
-- chooses the trailing side of the light and decays when RPM holds steady.
-- Only this visible local readout needs render-rate interpolation.
function M.drawDigitalArc(dial, startup, off)
    if off or dial.lostPower then
        dial.time, dial.position, dial.lag = nil, 0, 0
        return
    end
    local now = g_time or 0
    local dt = dial.time and now - dial.time
    local decay = dt and dt >= 0 and math.exp(-dt / ADS_Config.HUD.ANALOG_NEEDLE_TAU_MS) or 0
    local previous = dial.position or 0
    local target = dial.target
    if startup ~= nil then
        -- One pass to full scale and back to the live reading. The key can
        -- stay at IGNITION without restarting the completed sweep.
        local sweep = math.sin(math.pi * startup)
        target = sweep + (1 - sweep) * startup * target
    else
        target = target + (previous - target) * decay
    end
    dial.lag = ((dial.lag or 0) + target - previous) * decay
    dial.time, dial.position = now, target
    drawDigitalSections(dial)

    local rotation = math.rad(120 - 240 * target)
    local rising = dial.lag > 0
    -- Fade the 26-degree tail before either end of the track. It must
    -- never rotate down into the external odometer and temperature slots.
    local room = (rising and target or 1 - target) * 240
    local alpha = math.min(1, math.abs(dial.lag) * 8) * math.clamp((room - 28) / 10, 0, 1)
    local red = target >= 5 / 6
    if alpha > 0.01 then
        local uv = rising and dial.rising or dial.falling
        if dial.trailUV ~= uv then
            dial.trail:setUVs(uv)
            dial.trailUV = uv
        end
        dial.trail:setRotation(rotation, dial.trail.width * 0.5, dial.lightPivotY)
        dial.trail:setColor(1, red and 0.42 or 1, red and 0.13 or 0.39, alpha * (dial.backlit and 0.67 or 0.91))
        dial.trail:render()
    end
    local brightness = dial.backlit and 0.85 or 1
    dial.tip:setColor(1, red and 0.83 or 1, red and 0.63 or 0.86, brightness)
    dial.tip:setRotation(rotation, dial.tip.width * 0.5, dial.lightPivotY)
    dial.tip:render()
end

local function drawTachometerLabels(dial, meter, cx, cy, step)
    if dial.step ~= step then
        dial.step = step
        for i, label in ipairs(dial.labels) do label.text = tostring((i - 1) * step) end
    end
    local px = dial.height / 232
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(dial.tint or dial.backlit and AMBER or dial.backing.ink))
    setTextBold(true)
    for _, label in ipairs(dial.labels) do
        if dial.matrix then
            ADS_Main.hud:drawMatrixText(label.text, label.screenX, label.screenY - px * 5, px * 10,
                dial.tint, RenderText.ALIGN_CENTER, nil, nil, label)
        else
            renderText(label.screenX, label.screenY, px * (dial.digital and 11.5 or 13), label.text)
        end
    end
    renderText(cx + meter.gaugeUnitOffsetX, cy + meter.gaugeUnitOffsetY, px * 9, meter.rpmUnitText)
    renderText(cx + meter.gaugeFactorOffsetX, cy + meter.gaugeFactorOffsetY, px * 9, "×100")
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawTachometer(dial, meter, cx, cy)
    local vehicle = meter.vehicle
    local motor = vehicle.spec_motorized.motor
    -- The right background strip overlaps the outer 13 px of the relief.
    -- Wait until all three background slices have been drawn.
    dial.rim:render()
    dial.ticks:render()

    local target = 0
    local pointerOff = dial.lcd and dial.lostPower
    if not (dial.digital and pointerOff) then
        -- Six equal major divisions, each labelled in hundreds of rpm.
        local step = math.max(1, math.ceil(motor:getMaxRpm() / 600))
        drawTachometerLabels(dial, meter, cx, cy, step)
        if not pointerOff then target = math.clamp(motor:getLastMotorRpm() / (600 * step), 0, 1) end
    end

    -- Only the local, visible needle follows the motor at render rate.
    if dial.digital then
        dial.target = target
        meter.adsDigitalDial = dial
        return
    end
    local now = g_time
    if not pointerOff and dial.time and now >= dial.time then
        target = target + (dial.position - target) * math.exp((dial.time - now) / ADS_Config.HUD.ANALOG_NEEDLE_TAU_MS)
    end
    dial.time, dial.position = not pointerOff and now or nil, target
    dial.needle:setRotation(math.rad(120 - 240 * target), dial.width * 0.5, dial.height * 0.5)
    if dial.arc then drawNeedleArc(dial) end
    meter.adsDashboardNeedle = dial.needle
end

-- ==========================================================
--                     NATIVE READOUTS
-- ==========================================================

-- Keep the actual icon and its call chain (e.g. Mouse Steering swaps the
-- cruise slice). Only a row the game elected to show gets a register.
local function renderRegisterIcon(icon, ...)
    local dial = icon.adsRegisterDial
    local registerOff = dial.lcd and dial.lostPower
    if registerOff and (dial.digital or icon.visible == false or icon.a == 0) then return end
    if icon.visible == false or icon.a == 0 then return icon.adsRegisterRender(icon, ...) end
    local cruise = icon == dial.cruiseIcon
    local active = false
    if cruise then
        dial.setpoint, active = dial.vehicle:getCruiseControlDisplayInfo()
    else
        dial.showHours = true
    end
    if registerOff then return end
    -- Keep icons and values inside the stock divider width and below the odometer gap.
    local oldX, oldY, oldWidth, oldHeight
    if dial.digital and (not cruise or dial.setpoint ~= nil) then
        local dx, dy = dial.width / 232, dial.height / 232
        local y = dial.y - (cruise and 86 or 58) * dy
        local left = cruise and -26 * dx or (dial.hoursLeft or -15 * dx) - 22 * dx
        oldX, oldY = icon:getPosition()
        oldWidth, oldHeight = icon.width, icon.height
        icon:setDimension(22 * dx, 22 * dy)
        icon:setPosition(dial.x + left, y - 11 * dy)
    end
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    if active then
        icon:setColor(1, 0.42, 0.045, a)
    else
        local trim = dial.tint or dial.backing.trim
        icon:setColor(trim[1], trim[2], trim[3], a)
    end
    local ok, result = pcall(icon.adsRegisterRender, icon, ...)
    if oldWidth then
        icon:setDimension(oldWidth, oldHeight)
        icon:setPosition(oldX, oldY)
    end
    icon:setColor(r, g, b, a)
    if not ok then error(result) end
    return result
end

local function useRegister(icon, dial)
    icon.adsRegisterDial, icon.adsRegisterRender = dial, icon.render
    icon.render = renderRegisterIcon
end

local function restoreIcon(icon)
    icon.render = icon.adsRegisterRender
    icon.adsRegisterDial, icon.adsRegisterRender = nil, nil
end

-- Match the service display's bold value and smaller unit. Fit long
-- readings inside the original sockets and only measure on a change.
local function measureTftValue(dial, counter, value, width, height)
    local hours = counter == dial.hours
    if counter.value ~= value or counter.width ~= width or counter.height ~= height
        or counter.language ~= g_i18n.languageShort then
        counter.value, counter.width, counter.height = value, width, height
        counter.language = g_i18n.languageShort
        counter.text = hours and g_i18n:formatNumber(value / 10, 1) or tostring(value)
        counter.unit = hours and " " .. g_i18n:getText("ads_ws_hours_unit") or nil
        local size, unitSize = height * 0.68, height * 0.42
        setTextBold(true)
        local main = getTextWidth(size, counter.text)
        setTextBold(false)
        local total = main + (hours and getTextWidth(unitSize, counter.unit) or 0)
        local fit = math.min(1, (width - 7 * dial.width / 232) / math.max(total, 0.000001))
        counter.size, counter.unitSize = size * fit, unitSize * fit
        counter.offset, counter.unitOffset = (width - total * fit) * 0.5, main * fit
        counter.textWidth = total * fit
    end
end

local function drawTftValue(dial, counter, left, y)
    -- Native middle alignment leaves the visible digits low in the TFT
    -- sockets. Compensate at each fitted size, leaving the open 2021 HUD alone.
    local lift = dial.digital and 0 or 0.15
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    setTextColor(unpack(dial.tint))
    renderText(left, y + lift * counter.size, counter.size, counter.text)
    setTextBold(false)
    if counter == dial.hours then
        setTextColor(unpack(ADS_Hud.SERVICE_INTERVAL_READOUT.secondaryColor))
        renderText(left + counter.unitOffset, y + lift * counter.unitSize, counter.unitSize, counter.unit)
    end
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function drawRegisterBezel(dial, bezel, x, y)
    if bezel.anchorX ~= x or bezel.anchorY ~= y or bezel.dialWidth ~= dial.width or bezel.dialHeight ~= dial.height then
        bezel.anchorX, bezel.anchorY = x, y
        bezel.dialWidth, bezel.dialHeight = dial.width, dial.height
        local dx, dy = dial.width / 232, dial.height / 232
        bezel:setPosition(x - bezel.inset * dx, y - 12 * dy)
        bezel:setDimension(bezel.pixelWidth * dx, 24 * dy)
    end
    bezel:render()
end

-- The two LCDs fit the same sockets as the mechanical registers. Compress
-- longer readings inside the glass instead of moving the neighbouring icons.
local function drawRegister(dial, counter, value, x, y, width, height)
    if not dial.lcd then
        ADS_Main.hud:drawCounterDrums(counter, value, g_time, x, y, width, height)
        drawRegisterBezel(dial, counter.bezel, x, y)
        if counter.mark then counter.mark:render() end
        return
    end
    if value ~= value or value >= math.huge then return end
    if dial.check then value = counter.dot and 88888 or 888 end
    if dial.matrix or dial.tft then
        if counter.frame then
            counter.frame:setPosition(x, y - height * 0.5)
            counter.frame:setDimension(width, height)
            counter.frame:render()
        end
        if dial.lostPower then return end
        if dial.tft then
            measureTftValue(dial, counter, value, width, height)
            drawTftValue(dial, counter, x + counter.offset, y)
        else
            if counter.value ~= value then
                counter.value = value
                counter.text = counter == dial.hours and string.format("%.1f h", value / 10) or string.format("%02d", value)
            end
            local size = height * 0.56
            ADS_Main.hud:drawMatrixText(counter.text, x + width * 0.5, y - size * 0.5, size, dial.tint,
                RenderText.ALIGN_CENTER, 1, width - 7 * dial.width / 232, counter)
        end
        return
    end
    local changed = ADS_Hud.updateLcdCounter(counter, value, dial.backlit, dial.tint)
    if changed or x ~= counter.x or y ~= counter.y or width ~= counter.width or height ~= counter.height then
        counter.x, counter.y, counter.width, counter.height = x, y, width, height
        counter.frame:setPosition(x, y - height * 0.5)
        counter.frame:setDimension(width, height)
        local dx, dy = dial.width / 232, dial.height / 232
        local gap = counter.dot and 2.5 * dx or 0
        local suffix = counter.hours and 7 * dx or 0
        local inset = (dial.colorLcd and 7 or 4) * dx
        local digitHeight = (dial.colorLcd and 11.6 or 13.6) * dy
        local pitch = math.min(9 * dx, (width - inset - gap - suffix) / counter.count)
        local right = x + (width + counter.count * pitch + gap - suffix) * 0.5
        for i = 1, counter.count do
            local digit = counter.digits[i]
            digit:setPosition(right - i * pitch - (i > 1 and gap or 0), y - digitHeight * 0.5)
            digit:setDimension(pitch * 0.94, digitHeight)
        end
        if counter.dot then
            counter.dot:setPosition(right - pitch - gap, y - 5.7 * dy)
            counter.dot:setDimension(1.9 * dx, 1.9 * dy)
            counter.hours:setPosition(right + dx, y - 5 * dy)
            counter.hours:setDimension(6 * dx, 9 * dy)
        end
    end
    counter.frame:render()
    if counter.bezel then drawRegisterBezel(dial, counter.bezel, x, y) end
    if dial.lostPower then return end
    for i = 1, counter.count do counter.digits[i]:render() end
    if counter.dot then
        counter.dot:render()
        counter.hours:render()
    end
end

local function getHoursValue(vehicle, lcd)
    local tenths = math.max(0, vehicle:getOperatingTime() or 0) / 360000
    return lcd and math.floor(tenths + 0.5) or tenths
end

-- Measure before the native icon callback. The icon follows the actual
-- formatted width, including decimal and thousands separators and the unit.
local function layoutDigitalHours(dial, vehicle)
    dial.hoursLeft = nil
    if dial.lostPower then return end
    local value = getHoursValue(vehicle, true)
    if value ~= value or value >= math.huge then return end
    local dx = dial.width / 232
    measureTftValue(dial, dial.hours, value, 61 * dx, 21 * dial.height / 232)
    dial.hoursLeft = 10 * dx - dial.hours.textWidth * 0.5
end

local function drawRegisters(dial, meter, cx, cy)
    local dx, dy = dial.width / 232, dial.height / 232
    -- Stock unit baseline is -27. Keep the entire gap through -43 clear
    -- for odometers, and both side columns at x = +/-40 and beyond free.
    if not (dial.lcd and dial.lostPower) then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        setTextBold(true)
        setTextColor(unpack(dial.tint or dial.backing.trim))
        renderText(cx, cy - 27 * dy, (dial.digital and 10 or 8) * dy, g_i18n:getSpeedMeasuringUnit())
        setTextColor(1, 1, 1, 1)
        setTextBold(false)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    if dial.showHours then
        if not dial.digital then
            drawRegister(dial, dial.hours, getHoursValue(meter.vehicle, dial.lcd), cx - 19 * dx, cy - 58 * dy, 46 * dx, 19 * dy)
        elseif dial.hoursLeft then
            drawTftValue(dial, dial.hours, cx + dial.hoursLeft, cy - 58 * dy)
            if dial.setpoint ~= nil then
                drawDigitalSeparator(cx - 36 * dx, cy - 72 * dy, 72 * dx, dy)
            end
        end
    end
    if dial.setpoint ~= nil then
        local speed = math.max(0, math.floor(g_i18n:getSpeed(dial.setpoint) + 0.5))
        drawRegister(dial, dial.cruise, speed, cx - (dial.digital and 5 or 1) * dx, cy - 86 * dy,
            (dial.digital and 32 or 24) * dx, (dial.digital and 21 or 19) * dy)
    elseif not dial.lcd then
        dial.cruise.value = nil
    end
end

local function drawSpeedMeter(meter, superFunc, cx, cy, ...)
    local dial = meter.adsVintageDial
    if not dial then return superFunc(meter, cx, cy, ...) end
    layout(dial, meter, cx, cy)
    drawTachometer(dial, meter, cx, cy)
    drawAssistRule(meter, dial, cx, cy)

    -- Keep the native speed source and chained mod hooks. Do not shift the
    -- public geometry to accommodate the custom artwork.
    local segment = meter.speedIndicatorBg
    local render = segment.render
    local speedSize, speedY = meter.speedTextSize, meter.speedTextOffsetY
    local unitSize = meter.speedUnitTextSize
    local rpmSize, factorSize = meter.gaugeUnitTextSize, meter.gaugeFactorTextSize
    local hoursSize, cruiseSize, separator = meter.workingHoursTextSize, meter.cruiseControlTextSize, meter.seperatorWidth
    local hours = meter.vehicle.getOperatingTime and meter.workingHours
    local cruise = meter.vehicle.getCruiseControlDisplayInfo and meter.cruiseControl
    dial.vehicle, dial.cruiseIcon = meter.vehicle, cruise
    dial.showHours, dial.setpoint = false, nil
    if hours then
        if dial.digital then layoutDigitalHours(dial, meter.vehicle) end
        useRegister(hours, dial)
        meter.workingHoursTextSize = 0
    end
    if cruise then
        useRegister(cruise, dial)
        meter.cruiseControlTextSize = 0
    end
    meter.seperatorWidth = 0
    local px = dial.height / 232
    segment.render = skipRender
    meter.speedTextSize = dial.lcd and dial.lostPower and 0 or (dial.digital and 40 or 16) * px
    meter.speedTextOffsetY = (dial.digital and -14 or -20.5) * px
    meter.speedUnitTextSize = 0
    meter.gaugeUnitTextSize, meter.gaugeFactorTextSize = 0, 0
    local ok, result = pcall(superFunc, meter, cx, cy, ...)
    if hours then restoreIcon(hours) end
    if cruise then restoreIcon(cruise) end
    dial.vehicle, dial.cruiseIcon = nil, nil
    meter.workingHoursTextSize, meter.cruiseControlTextSize, meter.seperatorWidth = hoursSize, cruiseSize, separator
    segment.render = render
    meter.speedTextSize, meter.speedTextOffsetY = speedSize, speedY
    meter.speedUnitTextSize = unitSize
    meter.gaugeUnitTextSize, meter.gaugeFactorTextSize = rpmSize, factorSize
    if not ok then error(result) end
    drawRegisters(dial, meter, cx, cy)
    return result
end

if SpeedMeterDisplay.drawSpeedMeter then
    SpeedMeterDisplay.drawSpeedMeter = Utils.overwrittenFunction(SpeedMeterDisplay.drawSpeedMeter, drawSpeedMeter)
end

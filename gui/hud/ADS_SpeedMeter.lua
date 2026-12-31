-- Needle tachometers follow the starter beat and settle toward idle at catch.
-- Matrix and TFT markings stay at their normal day or night brightness.
-- From 2016, each dashboard shares its counter numerals with side readings and consumption,
-- independently of the selected dial. Units and signs retain native typography.
-- The digital scale waits at zero until ON, then sweeps and shows live RPM.
-- Both tachometers share the short missed-stroke correction with the cab.
-- All period instruments share the same anchors and register layout.
-- Speed and live RPM use fixed-pitch cells. Valtra and Massey Ferguson reserve
-- three speed and four RPM cells, including the unlit leading positions.
-- Through 2010 each scale uses its own printed numerals within the original bold text bounds.
-- The 1990–2005 dials pair printed scales with powered seven-segment speed readouts.
-- The 2006–2010 colour dial pairs rounded scale markings with solid digital speed numerals.
-- Localized RPM legends without matching artwork keep the native typeface.
-- With mileage visible, the distance and hour windows stack centrally
-- below the speed, with a road and hourglass in matching left margins.
-- Hiding mileage restores the original speed unit,
-- hourglass and single register without changing the native odometer.
-- Mechanical distance and hours roll continuously with travel and elapsed
-- time, adding the thousands drum at 1000. Cruise rolls in either direction.
-- Through 1999 separate hour and cruise bezels match the service housing.
-- The 2000-05 inverse LCD has segmented register symbols and a narrow cruise window.
-- The right half of each surround mirrors the dashboard relief below the scale and controls.
-- Brass and chrome give way to a dark bezel and coloured scale in 1971.
-- Both 1980 gauge layouts use the same fluted case and orange pointer.
-- The 1985 panel adds a powered ten-segment fuel gauge alongside its mechanical pointer and drums.
-- From 1990 the pointer and electronic readouts share panel power. Physical scales and bezels remain visible.
-- The 1995 numeric panel uses outline register symbols and keeps live consumption beside the fuel gauge.
-- The 2000 inverse LCD shares amber dimming and the ignition check with the side gauges.
-- The 2006 colour panel has solid register symbols, ivory digits, green fuel segments and steel service-style bezels.
-- The 2011–2015 dial keeps the HUD's matrix scale and symbols. Its 5×7 speed
-- digits and compact RPM legends fit inside the original bold text bounds.
-- Distance, hours and cruise use dot masks with the existing live register colours.
-- The 2016–2020 TFT uses the same geometric numerals for the scale and speed,
-- with a heavier weight for speed within the existing space below the needle hub.
-- The 2016 TFT clips the luminous arc radially at the filtered pointer angle.
-- From 2021 the luminous tip sweeps once after the engine starts, independently of the ignition lamp test.
-- The digital cluster uses the hub space for speed and a continuous fuel level.
-- Its 11.5 px scale and bold 40 px speed keep the original digital text bounds.
-- From 2016 each cluster's counters and service hours use its scale digits with native localized units.
-- The digital dial separates distance, hours and cruise with the left panel's
-- dividers. Without distance, hours and their icon centre as a unit.
-- Modern John Deere instruments use segmented RPM, italic primary readouts,
-- and a yellow gear. The independent light strip owns the brand badge.
-- Service sits above RPM, leaving the usual distance row free for an
-- external odometer when ADS mileage is disabled.
-- Modern Fendt instruments use a continuous lime tachometer, white pointer,
-- and a shared row for hours and cruise above the service interval.
-- Modern CLAAS instruments share the compact registers and use a printed light
-- RPM band, red pointer, fixed-width speed cells and a continuous fuel level.
-- Modern Case IH instruments use a stepped blue RPM arc, white pointer and
-- segmented fuel level with an amber reserve. The compact registers share
-- the CLAAS layout and fixed-width speed cells.
-- New Holland CentreView puts the readouts in a blue radial hub and uses fixed
-- tachometer colour zones, a white live marker and a gradient fuel tube.
-- Massey Ferguson uses a split segmented sweep, a blue marker and tabular
-- seven-segment speed and RPM readouts, with a matching segmented fuel gauge.
-- Valtra wraps the tabular readouts in an uninterrupted segmented sweep with an
-- amber pointer, a lime operating band and a matching white fuel scale.
-- Deutz-Fahr uses fixed tachometer colour zones, a red pointer and a recessed
-- speed and RPM display, with a matching green segmented fuel gauge.
-- Kubota uses a pale LCD with dark fixed cells, an orange arc pointer and
-- selector outline, and a white segmented fuel gauge.
-- JCB combines a yellow segmented RPM sweep, white pointer and chamfered
-- selector with fixed-position RPM and speed digits in a recessed display.
-- The glass replaces the panel inside the fuel and DEF gauges. Relief and
-- readout frames follow the dashboard setting without dimming live values.
-- The model's dial overrides the personal choice. The dashboard owns the service
-- register and draws the queued needle or arc above it, regardless of era.
-- Native drawing owns gear selection, shifts, warnings, translated AI status and attachment layout.
-- The gear column uses the dial's lettering, with native fallback for unfamiliar vehicle labels.
-- Branded dials fit the range and upper divider below the selected dashboard's lamp housing.
-- Red Diesel tints the fuel column while retaining the flashing reserve warning.
-- DEF Mod Pack's optional ADS design shares the selected fuel gauge and reserves
-- one more column only while the native speedometer is laying out a DEF vehicle.
-- Vehicle Setup uses a private SpeedMeterDisplay for the native dial and EVs.
-- Sample readings and the optional ADS odometer never touch the driving HUD.
-- Keep the game's 232 px footprint, centre (117,116) and all external anchors.
ADS_SpeedMeter = ADS_SpeedMeter or {}
local M = ADS_SpeedMeter

-- ==========================================================
--                     DARK TACHOMETER
-- ==========================================================

local CREAM = {0.9, 0.78, 0.53, 1}
local WHITE = {0.94, 0.94, 0.94, 1}
local SPEED_WHITE = {1, 1, 1, 1}
local LCD_INK = {0.08, 0.09, 0.05, 1}
local AMBER = {1, 0.79, 0.48, 1}
local DIMMED_SCALE = {0.76, 0.65, 0.50, 1}
local FUEL_DAY = {0.64, 0.75, 0.15, 1}
local FUEL_NIGHT = {0.49, 0.49, 0.075, 1}
local TFT_NIGHT = {0.64, 0.7, 0.77, 1}
local DIGITAL_NIGHT = {0.72, 0.72, 0.72, 1}
local JOHN_DEERE_WHITE = {0.984, 0.988, 1, 1}
local JOHN_DEERE_GRAY = {0.702, 0.745, 0.776, 1}
local JOHN_DEERE_GREEN = {0.384, 0.8, 0.443, 1}
local JOHN_DEERE_YELLOW = {1, 0.855, 0.129, 1}
local JOHN_DEERE_RULE = {0.337, 0.376, 0.412, 1}
local FENDT_WHITE = {0.965, 0.969, 0.957, 1}
local FENDT_GRAY = {0.741, 0.784, 0.792, 1}
local FENDT_LIME = {0.675, 0.851, 0.259, 1}
local FENDT_AMBER = {0.914, 0.608, 0.188, 1}
local FENDT_RULE = {0.294, 0.333, 0.349, 1}
local FENDT_FACE = {0.063, 0.09, 0.098, 1}
local CLAAS_WHITE = {0.949, 0.949, 0.922, 1}
local CLAAS_LIME = {0.765, 0.831, 0.204, 1}
local CLAAS_FACE = {0.09, 0.106, 0.118, 1}
local CASE_IH_WHITE = {0.980, 0.984, 0.980, 1}
local CASE_IH_GRAY = {0.741, 0.788, 0.831, 1}
local CASE_IH_BLUE = {0.314, 0.718, 1, 1}
local CASE_IH_RULE = {0.259, 0.314, 0.388, 1}
local CASE_IH_FUEL_BLUE = {0.169, 0.588, 1, 1}
local CASE_IH_AMBER = {1, 0.784, 0.267, 1}
local NEW_HOLLAND_WHITE = {0.969, 0.980, 1, 1}
local NEW_HOLLAND_SOFT = {0.753, 0.835, 0.957, 1}
local NEW_HOLLAND_BLUE = {0.463, 0.792, 1, 1}
local NEW_HOLLAND_RULE = {0.349, 0.447, 0.596, 1}
local MASSEY_FERGUSON_WHITE = {0.973, 0.98, 0.984, 1}
local MASSEY_FERGUSON_SOFT = {0.773, 0.808, 0.835, 1}
local MASSEY_FERGUSON_BLUE = {0.286, 0.725, 1, 1}
local MASSEY_FERGUSON_RULE = {0.314, 0.345, 0.373, 1}
local VALTRA_WHITE = {0.973, 0.98, 0.984, 1}
local VALTRA_SOFT = {0.78, 0.812, 0.812, 1}
local VALTRA_AMBER = {1, 0.686, 0.114, 1}
local VALTRA_RULE = {0.314, 0.345, 0.353, 1}
local VALTRA_FACE = {0.055, 0.067, 0.071, 1}
local DEUTZ_FAHR_GREEN = {0.557, 0.855, 0.251, 1}
local KUBOTA_WHITE = {1, 0.996, 0.98, 1}
local KUBOTA_SOFT = {0.839, 0.847, 0.847, 1}
local KUBOTA_ORANGE = {1, 0.451, 0.173, 1}
local KUBOTA_RULE = {0.325, 0.349, 0.353, 1}
local KUBOTA_LCD_INK = {0.106, 0.141, 0.114, 1}
local JCB_WHITE = {1, 0.996, 0.98, 1}
local JCB_SOFT = {0.788, 0.82, 0.855, 1}
local JCB_YELLOW = {1, 0.725, 0.118, 1}
local JCB_RULE = {0.286, 0.318, 0.345, 1}
local JCB_SELECTOR_INK = {0.149, 0.173, 0.196, 1}
local JCB_NIGHT = {0.76, 0.76, 0.76, 1}
local JCB_SWEEP_SEGMENTS, JCB_OPERATING_SEGMENTS = 48, 40
local SWEEP_SEGMENTS = 60
local VALTRA_SWEEP_SEGMENTS = 80
local VALTRA_SWEEP_SPANS = {81, 81, 78}
local FENDT_TANK = {count = 16, pitch = 7.3, x = -3, width = 11, reserve = 2,
    u = 640, bottom = 874, w = 44, rule = FENDT_RULE, ink = FENDT_LIME, warning = FENDT_AMBER}
local CASE_IH_TANK = {count = 24, pitch = 4.8, x = -2.5, width = 11, reserve = 3,
    u = 640, bottom = 1002.4, w = 44, rule = CASE_IH_RULE, ink = CASE_IH_FUEL_BLUE, warning = CASE_IH_AMBER}
local MASSEY_FERGUSON_TANK = {count = 20, pitch = 5.7, x = -3, width = 11, reserve = 3,
    u = 640, bottom = 1000, w = 44, rule = {0.216, 0.247, 0.278, 1}, ink = MASSEY_FERGUSON_WHITE,
    warning = {0.922, 0.094, 0.2, 1}}
local VALTRA_TANK = {count = 30, pitch = 3.85, x = -2, width = 13, reserve = 3,
    u = 640, bottom = 1000, w = 44, rule = {0.235, 0.263, 0.278, 1}, ink = VALTRA_WHITE,
    warning = {0.937, 0.271, 0.216, 1}}
local DEUTZ_FAHR_TANK = {count = 18, pitch = 6.4, x = -2, width = 9, reserve = 2,
    u = 464, bottom = 1000, w = 44, rule = {0.067, 0.09, 0.102, 1}, ink = DEUTZ_FAHR_GREEN,
    warning = VALTRA_TANK.warning}
local KUBOTA_TANK = {count = 18, pitch = 6.4, x = -2, width = 9, reserve = 2,
    u = 464, bottom = 1000, w = 44, rule = {0.106, 0.114, 0.118, 1},
    ink = {0.949, 0.949, 0.922, 1}, warning = VALTRA_TANK.warning}
local JCB_TANK = {count = 18, pitch = 6.4, x = -2, width = 9, reserve = 2,
    u = 464, bottom = 1000, w = 44, rule = {0.086, 0.098, 0.114, 1}, ink = JCB_YELLOW, warning = VALTRA_TANK.warning}
local STYLES = {
    ivory = {atlas = "ivorySpeedMeter.dds", ink = {0.91, 0.77, 0.54, 1},
        font = {atlas = "ivoryDigits.dds", widths = {54, 42, 52, 52, 56, 52, 54, 52, 54, 54}, gap = 8, rpm = 132, factor = 138}},
    sector = {atlas = "sectorSpeedMeter.dds", ink = {0.91, 0.84, 0.66, 1},
        font = {atlas = "sectorDigits.dds", widths = {46, 30, 46, 44, 50, 44, 46, 44, 46, 46}, gap = 9, rpm = 108, factor = 118}},
    lamps = {atlas = "lampsSpeedMeter.dds", ink = WHITE, trim = WHITE,
        font = {atlas = "lampsDigits.dds", widths = {52, 36, 52, 52, 56, 52, 52, 52, 52, 52}, gap = 6, rpm = 120, factor = 128}},
    four = {atlas = "fourSpeedMeter.dds", ink = WHITE, trim = WHITE,
        font = {atlas = "fourDigits.dds", widths = {52, 36, 54, 54, 56, 54, 52, 54, 52, 52}, gap = 4, rpm = 120, factor = 124}},
    bars = {atlas = "barsSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true,
        font = {atlas = "barsDigits.dds", widths = {50, 34, 50, 48, 52, 50, 50, 50, 50, 50}, gap = 7, rpm = 114, factor = 126}},
    lcd = {atlas = "lcdSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true,
        font = {atlas = "lcdDigits.dds", widths = {50, 32, 50, 50, 56, 50, 50, 50, 50, 50}, gap = 7, rpm = 122, factor = 126}},
    numeric = {atlas = "numericSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true,
        font = {atlas = "numericDigits.dds", widths = {50, 34, 50, 50, 56, 50, 50, 48, 50, 50}, gap = 7, rpm = 120, factor = 126}},
    amber = {atlas = "amberSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, inverse = true,
        font = {atlas = "amberDigits.dds", pitch = 56, widths = {50, 36, 52, 50, 54, 50, 50, 52, 50, 50}, gap = 4, rpm = 122, factor = 124,
            speedOneWidth = 12, speedGap = 4}},
    color = {atlas = "colorSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, inverse = true, colorLcd = true,
        font = {atlas = "colorDigits.dds", pitch = 56, widths = {50, 34, 50, 50, 54, 50, 50, 50, 50, 50}, gap = 8, rpm = 120, factor = 126,
            speedOneWidth = 24, speedGap = 6}},
    matrix = {atlas = "matrixSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, matrix = true,
        font = {atlas = "matrixDigits.dds", widths = {50, 30, 50, 50, 50, 50, 50, 50, 50, 50}, gap = 9, rpm = 132, factor = 132}},
    framed = {atlas = "framedSpeedMeter.dds", ink = WHITE, trim = WHITE, segmentedFuel = true, lcd = true, tft = true,
        font = {atlas = "framedDigits.dds", pitch = 56, widths = {50, 34, 50, 50, 54, 50, 50, 50, 50, 50}, gap = 8, rpm = 120, factor = 126,
            speedOneWidth = 28, speedGap = 4, speedHeight = 64}},
    modern = {atlas = "modernSpeedMeter.dds", ink = WHITE, trim = WHITE, lcd = true, tft = true, digital = true,
        font = {atlas = "modernDigits.dds", pitch = 56, widths = {50, 34, 50, 50, 54, 50, 50, 50, 50, 50}, gap = 8, rpm = 120, factor = 126,
            speedOneWidth = 28, speedGap = 4, speedHeight = 64}}
}
STYLES.johnDeere = {atlas = "johnDeereSpeedMeter.dds", ink = JOHN_DEERE_WHITE, trim = JOHN_DEERE_WHITE,
    lcd = true, tft = true, digital = true, johnDeere = true, font = STYLES.modern.font, accent = JOHN_DEERE_GREEN}
STYLES.fendt = {atlas = "fendtSpeedMeter.dds", ink = FENDT_WHITE, trim = FENDT_WHITE,
    lcd = true, tft = true, digital = true, fendt = true, accent = FENDT_LIME}
STYLES.claas = {atlas = "claasSpeedMeter.dds", ink = CLAAS_WHITE, trim = CLAAS_WHITE,
    lcd = true, tft = true, digital = true, claas = true, accent = CLAAS_LIME}
STYLES.caseIH = {atlas = "caseIHSpeedMeter.dds", ink = CASE_IH_WHITE, trim = CASE_IH_WHITE,
    lcd = true, tft = true, digital = true, caseIH = true, accent = CASE_IH_BLUE}
STYLES.newHolland = {atlas = "newHollandSpeedMeter.dds", ink = NEW_HOLLAND_WHITE, trim = NEW_HOLLAND_WHITE,
    lcd = true, tft = true, digital = true, newHolland = true, accent = NEW_HOLLAND_BLUE}
STYLES.masseyFerguson = {atlas = "masseyFergusonSpeedMeter.dds", ink = MASSEY_FERGUSON_WHITE, trim = MASSEY_FERGUSON_WHITE,
    lcd = true, tft = true, digital = true, masseyFerguson = true, accent = MASSEY_FERGUSON_BLUE}
STYLES.valtra = {atlas = "valtraSpeedMeter.dds", ink = VALTRA_WHITE, trim = VALTRA_WHITE,
    lcd = true, tft = true, digital = true, valtra = true, accent = VALTRA_AMBER}
STYLES.deutzFahr = {atlas = "deutzFahrSpeedMeter.dds", ink = VALTRA_WHITE, trim = VALTRA_WHITE,
    lcd = true, tft = true, digital = true, deutzFahr = true, accent = DEUTZ_FAHR_GREEN}
STYLES.kubota = {atlas = "kubotaSpeedMeter.dds", ink = KUBOTA_WHITE, trim = KUBOTA_WHITE,
    lcd = true, tft = true, digital = true, kubota = true, accent = KUBOTA_ORANGE}
STYLES.jcb = {atlas = "jcbSpeedMeter.dds", ink = JCB_WHITE, trim = JCB_WHITE,
    lcd = true, tft = true, digital = true, jcb = true, accent = JCB_YELLOW}

local BRANDED_STYLES = {JOHNDEERE = "johnDeere", FENDT = "fendt", CLAAS = "claas", CASEIH = "caseIH",
    NEWHOLLAND = "newHolland", MASSEYFERGUSON = "masseyFerguson", VALTRA = "valtra", DEUTZFAHR = "deutzFahr",
    KUBOTA = "kubota", JCB = "jcb"}
local JOHN_DEERE_DIGITS = {atlas = "johnDeereDigits.dds", widths = {58, 46, 58, 58, 60, 58, 56, 56, 56, 56}, height = 80, gap = 5}
local BRANDED_TANK_BOTTOM, JOHN_DEERE_TANK_HEIGHT, CLAAS_TANK_HEIGHT = 14, 115, 116
local NEW_HOLLAND_TANK_HEIGHT = 118

local function dialFont(atlas, widths, x, y, pitch, gap)
    local glyphs = {}
    for i, width in ipairs(widths) do
        local column, row = (i - 1) % 5, math.floor((i - 1) / 5)
        glyphs[47 + i] = {width = width,
            uvs = GuiUtils.getUVs({x + column * pitch - width / 2, y + row * 88 - 40, width, 80}, {1024, 1024})}
    end
    return {atlas = atlas, glyphs = glyphs, height = 80, gap = gap, digitWidth = math.max(unpack(widths))}
end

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

-- The source sweeps start at twelve o'clock, then rotate onto the dial.
local function newNeedleArc(digitalTexture, segmentedSweep, spans, jcb)
    local texture = ADS_Hud.modDirectory .. "images/textures/ui/framedRpmArc.dds"
    local sections = {}
    local start = 120
    for i = 1, 3 do
        local span = spans and spans[i] or 80
        sections[i] = {overlay = Overlay.new(digitalTexture or texture, 0, 0, 0, 0), uvs = {},
            start = start, span = span,
            origin = digitalTexture and 32 / 1024 or (i == 3 and 288 or 32) / 512,
            bottom = digitalTexture and 112 / 1024 or 112 / 512,
            scale = digitalTexture and 2 / 1024 or 2 / 512}
        start = start - span
        if jcb then
            -- All three sections use the same sixteen cells from the atlas.
            local section = sections[i]
            section.origin, section.bottom, section.scale = 660 / 1024, 4 / 1024, 1.25 / 1024
        elseif segmentedSweep then
            -- Three separate sweeps preserve the cell shapes and gaps.
            local section = sections[i]
            section.origin = (i == 2 and 222 or 22) / 1024
            section.bottom = (i == 3 and 27 or 267) / 1024
            section.scale = 1.5 / 1024
        end
    end
    return sections
end

local function arcCorner(section, index, c, s, x, y)
    section.uvs[index] = section.origin + (x * c + y * s) * section.scale
    section.uvs[index + 1] = section.bottom + (y * c - x * s) * section.scale
end

local function drawNeedleArc(dial, position)
    if dial.lostPower then return end
    local remaining = (position or dial.position) * 240
    local inner, outer = dial.fendt and 98 or 90, (dial.fendt or dial.segmentedSweep) and 110 or 107
    for _, section in ipairs(dial.arc) do
        -- Ignore the subpixel residual of the damped needle at a seam.
        if remaining < 0.000001 then break end
        local fill = math.min(remaining, section.span)
        local part = section.overlay
        if section.current ~= fill then
            -- The right edge of the rotating quad runs through the hub.
            -- Counter-rotate its UVs so the graduations stay fixed underneath.
            local angle = math.rad(fill)
            local c, s = math.cos(angle), math.sin(angle)
            local width, bottom = outer * s, inner * c
            arcCorner(section, 1, c, s, -width, bottom)
            arcCorner(section, 3, c, s, -width, outer)
            arcCorner(section, 5, c, s, 0, bottom)
            arcCorner(section, 7, c, s, 0, outer)
            local dx, dy = dial.width / 232, dial.height / 232
            part:setUVs(section.uvs)
            part:setPosition(dial.x - dx * width, dial.y + dy * bottom)
            part:setDimension(dx * width, dy * (outer - bottom))
            part:setRotation(math.rad(section.start - fill), dx * width, -dy * bottom)
            section.current = fill
        end
        part:render()
        remaining = remaining - section.span
    end
end

-- The apertures use the service atlas's era order. Keep the rolling
-- drums and day/night LCD glass underneath, including the original unit slot.
local function registerBezel(row, cruise, lcd)
    local width = cruise and 30 or lcd and 54 or 64
    local bezel = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/registerBezels.dds", 0, 0, 0, 0)
    bezel:setUVs(GuiUtils.getUVs({cruise and 288 or 0, 16 + row * 128, width * 4, 96}, {512, 1024}))
    bezel.pixelWidth = width
    bezel.inset = cruise and 3 or 4
    return bezel
end

local METER_DRUMS = 4

local function createDial(hud, skin, id)
    local texture = skin.texture
    local dial = {hud = hud, backing = skin, id = id, ticks = layer(texture, 512, 0), narrowTank = id == "ivory" or id == "sector",
        labels = {}, lcd = skin.style.lcd, inverse = skin.style.inverse, colorLcd = skin.style.colorLcd,
        matrix = skin.style.matrix, tft = skin.style.tft, digital = skin.style.digital, johnDeere = skin.style.johnDeere,
        fendt = skin.style.fendt, claas = skin.style.claas, caseIH = skin.style.caseIH,
        newHolland = skin.style.newHolland, masseyFerguson = skin.style.masseyFerguson,
        valtra = skin.style.valtra, deutzFahr = skin.style.deutzFahr, kubota = skin.style.kubota, jcb = skin.style.jcb,
        accent = skin.style.accent}
    dial.sevenSegment = dial.masseyFerguson or dial.valtra
    dial.compact = dial.fendt or dial.claas or dial.caseIH or dial.newHolland or dial.sevenSegment or dial.deutzFahr
        or dial.kubota or dial.jcb
    dial.segmentedSweep = dial.caseIH or dial.sevenSegment or dial.jcb
    dial.secondary = dial.jcb and JCB_SOFT or dial.kubota and KUBOTA_SOFT or (dial.valtra or dial.deutzFahr) and VALTRA_SOFT
        or dial.masseyFerguson and MASSEY_FERGUSON_SOFT
        or dial.newHolland and NEW_HOLLAND_SOFT or dial.caseIH and CASE_IH_GRAY or FENDT_GRAY
    dial.branded = dial.johnDeere or dial.compact
    -- Mirror only the circular relief. The outer instrument band and
    -- its coloured warning segments stay on the left.
    if not dial.branded then
        local extension = ADS_Hud.SPEEDMETER_EXTENSION
        local outer, span = extension.outerRadius, extension.depthRight
        dial.rim = Overlay.new(ADS_Hud.modDirectory .. extension.depthTexture, 0, 0, 0, 0)
        dial.rim:setUVs(GuiUtils.getUVs({outer, 0, -span, 232}, {outer + span, 232}))
    end
    if not dial.johnDeere then dial.gear = layer(texture, 632, 520, 104, 104) end
    if dial.newHolland then dial.gearRail = layer(texture, 352, 544, 96, 360) end
    if dial.digital then
        -- Tight light masks with transparent gutters. Rotating full-size
        -- quads can expose faint square edges after texture compression.
        dial.tip = (dial.segmentedSweep or dial.deutzFahr or dial.kubota) and layer(texture, 412, 544, 64, 96)
            or layer(texture, 256, 800, 64, 96)
        if not dial.branded then
            dial.trail = Overlay.new(texture, 0, 0, 0, 0)
            dial.rising = GuiUtils.getUVs({8, 832, 224, 96}, {1024, 1024})
            dial.falling = GuiUtils.getUVs({248, 640, 224, 96}, {1024, 1024})
        end
    else
        dial.rule = layer(texture, 632, 648, 112, 12)
        dial.needle = dial.tft and layer(texture, 208, 720, 304, 304) or layer(texture, 0, 512)
    end
    if dial.tft and not (dial.claas or dial.newHolland or dial.deutzFahr or dial.kubota) then
        if dial.branded then
            dial.arc = newNeedleArc(texture, dial.segmentedSweep, dial.valtra and VALTRA_SWEEP_SPANS, dial.jcb)
        else
            dial.arc = dial.digital and newDigitalArc(texture) or newNeedleArc()
        end
    end
    if dial.compact then
        local atlas = skin.style.atlas
        if dial.sevenSegment then
            dial.font = dialFont(atlas, {46, 26, 46, 46, 52, 44, 44, 44, 48, 44}, 224, 832, 49, 4)
            dial.speedFont = dialFont(atlas, {48, 48, 48, 48, 48, 48, 48, 48, 48, 48}, 718, 680, 62, 9)
            dial.speedFont.cellWidth = 48
            -- The space glyph is an unlit cell. All digits include their own
            -- inactive segments, so each position needs just one overlay.
            dial.speedFont.glyphs[32] = {width = 48, uvs = GuiUtils.getUVs({818, 816, 48, 80}, {1024, 1024})}
        elseif dial.kubota then
            dial.font = dialFont(atlas, {46, 46, 46, 46, 46, 46, 46, 46, 46, 46}, 32, 584, 56, 10)
            dial.font.glyphs[32] = {width = 46, uvs = GuiUtils.getUVs({320, 544, 46, 80}, {1024, 1024})}
            -- The inactive segments share each coloured glyph with its active
            -- segments. A leading blank uses the unlit glyph at the same pitch.
            dial.speedFont = dialFont(atlas, {56, 56, 56, 56, 56, 56, 56, 56, 56, 56}, 680, 680, 73, -5)
            dial.speedFont.cellWidth = 56
            dial.speedFont.glyphs[32] = {width = 56, uvs = GuiUtils.getUVs({652, 816, 56, 80}, {1024, 1024})}
        elseif dial.deutzFahr or dial.jcb then
            dial.font = dialFont(atlas, {44, 24, 44, 46, 50, 44, 44, 44, 46, 44}, 32, 584, 56, 10)
            dial.speedFont = dialFont(atlas, {60, 54, 58, 58, 62, 58, 58, 60, 60, 58}, 680, 680, 73, 8)
            dial.speedFont.cellWidth = 62
            if dial.jcb then
                -- Blank leading cells reserve the same space with no printed segments.
                dial.font.glyphs[32] = {width = 50, uvs = GuiUtils.getUVs({868, 828, 50, 80}, {1024, 1024})}
                dial.speedFont.glyphs[32] = {width = 62, uvs = GuiUtils.getUVs({940, 828, 62, 80}, {1024, 1024})}
            end
        elseif dial.newHolland then
            dial.font = dialFont(atlas, {48, 32, 48, 48, 48, 48, 48, 48, 48, 48}, 36, 580, 54, 4)
            dial.speedFont = dialFont(atlas, {60, 54, 58, 58, 64, 58, 58, 60, 60, 60}, 680, 680, 73, 5)
            dial.speedFont.cellWidth = 64
        elseif dial.caseIH then
            dial.font = dialFont(atlas, {46, 26, 46, 48, 52, 46, 44, 46, 48, 44}, 222, 832, 54, 4)
            dial.speedFont = dialFont(atlas, {60, 54, 58, 58, 64, 58, 58, 60, 60, 60}, 720, 680, 66, 5)
            dial.speedFont.cellWidth = 64
        elseif dial.claas then
            dial.font = dialFont(atlas, {48, 32, 48, 48, 48, 48, 48, 48, 48, 48}, 36, 580, 54, 4)
            dial.speedFont = dialFont(atlas, {64, 46, 66, 66, 68, 66, 64, 64, 64, 64}, 680, 680, 73, 5)
            dial.speedFont.cellWidth = 68
        else
            dial.font = dialFont(atlas, {44, 32, 44, 44, 48, 46, 44, 44, 44, 44}, 286, 668, 54, 4)
            dial.speedFont = dialFont(atlas, {52, 38, 54, 52, 54, 54, 54, 54, 52, 54}, 720, 680, 60, 7)
            dial.speedFont.cellWidth = 54
        end
        dial.rpmFont = dial.sevenSegment and dial.speedFont or dial.font
        dial.printedLines = {}
    elseif skin.style.font then
        dial.font, dial.printedLines = skin.style.font, {}
    end
    if dial.lcd then
        -- Both sockets keep the service bezel's corner radius without stretching
        -- the narrow cruise frame.
        local framed = dial.colorLcd or dial.matrix or (dial.tft and not dial.digital)
        local hoursFrame = framed and layer(texture, 840, 518, 100, 42)
        local cruiseFrame = framed and layer(texture, 952, 518, 52, 42)
        if id == "numeric" or dial.inverse then
            dial.lcdSymbols = {
                hourglass = ADS_Hud.newLcdSymbol("hourglass", id),
                cruise = ADS_Hud.newLcdSymbol("cruise", id)
            }
        end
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
            if id == "lcd" or id == "numeric" then
                -- The inverse atlas has white masks at the same coordinates as the dark hour digits.
                -- Trim the blank left side of 1 so the visible speed remains centred.
                local glyphs = {}
                for n = 0, 9 do
                    glyphs[48 + n] = {width = 26, uvs = dial.hours.digitUVs[n]}
                end
                glyphs[49] = {width = 7, uvs = GuiUtils.getUVs({53, 820, 7, 42}, {512, 1024})}
                dial.speedFont = {atlas = "inverseReadings.dds", height = 42, gap = 4, cellWidth = 26, glyphs = glyphs}
            end
        end
        if dial.johnDeere then
            dial.speedFont = JOHN_DEERE_DIGITS
        elseif dial.font and dial.font.speedOneWidth then
            -- Dedicated speed digits occupy the right side of the scale atlas.
            local glyphs, height = {}, dial.font.speedHeight or 68
            for n = 0, 9 do
                local x, y = 304 + n % 5 * 46, 48 + math.floor(n / 5) * 96
                local width = n == 1 and dial.font.speedOneWidth or 42
                glyphs[48 + n] = {width = width, uvs = GuiUtils.getUVs({x - width / 2, y - height / 2, width, height}, {512, 256})}
            end
            dial.speedFont = {atlas = dial.font.atlas, height = height, gap = dial.font.speedGap, cellWidth = 42, glyphs = glyphs}
        end
        if not dial.branded then
            dial.glass = Overlay.new(texture, 0, 0, 0, 0)
            dial.dayGlass = GuiUtils.getUVs({752, 520, 32, 496}, {1024, 1024})
            dial.nightGlass = GuiUtils.getUVs({792, 520, 32, 496}, {1024, 1024})
        end
    else
        dial.glass = layer(texture, 752, 520, 72, 496)
        dial.hours = ADS_Hud.newCounterDrums(false, false, METER_DRUMS)
        dial.cruise = ADS_Hud.newCounterDrums(true)
        dial.hours.mark:setColor(unpack(skin.trim))
    end
    local index = ADS_Config.DASHBOARD_INDEX[id]
    if index <= ADS_Config.DASHBOARD_INDEX.numeric then
        local row = index - ADS_Config.DASHBOARD_INDEX.ivory
        dial.hours.bezel = registerBezel(row, false, dial.lcd)
        dial.cruise.bezel = registerBezel(row, true, dial.lcd)
    end
    if dial.compact then
        dial.roadSymbol = layer(texture, 752, 520, 64, 64)
        dial.hoursSymbol = layer(texture, 816, 520, 64, 64)
        dial.cruiseSymbol = layer(texture, 880, 520, 64, 64)
        dial.fuelSymbol = layer(texture, 944, 520, 64, 64)
    end
    if dial.newHolland then
        dial.fuelScale = layer(texture, 24, 776, 80, 240)
        dial.fuelFill = layer(texture, 128, 776, 32, 230)
    elseif dial.claas then
        dial.fuelScale = layer(texture, 32, 768, 64, 232)
    elseif dial.fendt or dial.segmentedSweep or dial.deutzFahr or dial.kubota then
        local tank = dial.jcb and JCB_TANK or dial.kubota and KUBOTA_TANK or dial.deutzFahr and DEUTZ_FAHR_TANK
            or dial.valtra and VALTRA_TANK
            or dial.masseyFerguson and MASSEY_FERGUSON_TANK
            or dial.fendt and FENDT_TANK or CASE_IH_TANK
        dial.segmentedTank = tank
        dial.fuelScale = Overlay.new(texture, 0, 0, 0, 0)
        if dial.caseIH then dial.fuelTicks = layer(texture, 464, 652, 40, 240) end
        if dial.masseyFerguson then dial.fuelFrame = layer(texture, 452, 780, 56, 234) end
        if dial.deutzFahr or dial.kubota or dial.jcb then dial.fuelFrame = layer(texture, 404, 764, 56, 236) end
        dial.fuelFillUVs, dial.fuelAboveReserveUVs = {}, {}
        local pitch = 2 * tank.pitch
        for lit = 1, tank.count do
            local y = tank.bottom - pitch * lit
            dial.fuelFillUVs[lit] = GuiUtils.getUVs({tank.u, y, tank.w, pitch * lit}, {1024, 1024})
            if lit > tank.reserve then
                dial.fuelAboveReserveUVs[lit] = GuiUtils.getUVs({tank.u, y, tank.w, pitch * (lit - tank.reserve)}, {1024, 1024})
            end
        end
    elseif dial.johnDeere then
        dial.fuelScale = layer(texture, 632, 512, 64, 460)
        dial.fuelSymbol = layer(texture, 712, 520, 64, 64)
    elseif dial.digital then
        dial.liquid = layer(texture, 656, 688, 40, 320)
    elseif skin.style.segmentedFuel then
        -- Crop one illuminated strip from the bottom. Each cell has the same
        -- pitch as its unlit socket, regardless of fuel level or HUD scale.
        dial.liquid = Overlay.new(texture, 0, 0, 0, 0)
        -- Printed LCD segments are nearly black. The 1985 strip has the same
        -- mask with enough red in the source pixels for multiplicative tinting.
        if id == "lcd" or id == "numeric" then
            dial.redSegments = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/" .. STYLES.bars.atlas, 0, 0, 0, 0)
        end
        dial.fuelUVs = {}
        for lit = 1, 10 do
            dial.fuelUVs[lit] = GuiUtils.getUVs({656, 1008 - lit * 32, 40, lit * 32}, {1024, 1024})
        end
    else
        dial.liquid = layer(texture, 840, 520, 24, 32)
        dial.float = layer(texture, 880, 520, 48, 20)
    end
    local radius = dial.jcb and 76 or dial.kubota and 78 or dial.deutzFahr and 77 or dial.sevenSegment and 74 or dial.newHolland and 75
        or dial.claas and 84 or dial.caseIH and 81 or dial.fendt and 80
        or dial.johnDeere and 78 or dial.digital and 73 or 66
    for i = 0, 6 do
        local angle = math.rad(i * 40 - 120)
        dial.labels[i + 1] = {x = math.sin(angle) * radius, y = math.cos(angle) * radius}
    end
    return dial
end

-- Stock borrows the TFT surround. The modern dial keeps both rows open.
local function createOdometer(dial)
    if dial.digital then
        dial.odometer = {}
    elseif dial.stock then
        local texture = ADS_Hud.modDirectory .. "images/textures/ui/" .. STYLES.framed.atlas
        dial.hours.pairFrame = layer(texture, 840, 518, 100, 42)
        dial.odometer = {frame = layer(texture, 840, 518, 100, 42)}
    elseif dial.matrix or dial.tft then
        dial.odometer = {frame = layer(dial.backing.texture, 840, 518, 100, 42)}
    elseif dial.lcd then
        local frame = dial.colorLcd and layer(dial.backing.texture, 840, 518, 100, 42) or nil
        dial.odometer = ADS_Hud.newLcdCounter(false, dial.inverse, nil, frame, true)
    else
        dial.odometer = ADS_Hud.newCounterDrums(false, true, METER_DRUMS)
    end
    if dial.lcdSymbols then
        dial.odometer.icon = ADS_Hud.newLcdSymbol("road", dial.id)
    elseif not dial.matrix and not dial.compact then
        dial.odometer.icon = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/odometerRoad.dds", 0, 0, 0, 0)
    end
    if dial.hours.bezel then
        dial.odometer.bezel = registerBezel(ADS_Config.DASHBOARD_INDEX[dial.id] - ADS_Config.DASHBOARD_INDEX.ivory, false, dial.lcd)
    end
end

local function releaseOdometer(dial)
    local counter = dial.odometer
    if not counter then return end
    if counter.icon and not dial.matrix then counter.icon:delete() end
    if dial.hours.pairFrame then dial.hours.pairFrame:delete() end
    if counter.bezel then counter.bezel:delete() end
    if dial.matrix or dial.tft then
        if counter.frame then counter.frame:delete() end
    elseif dial.lcd then
        ADS_Hud.deleteLcdCounter(counter)
    else
        ADS_Hud.deleteCounterDrums(counter)
    end
end

local function releasePrintedLines(owner)
    if not owner.printedLines then return end
    for _, line in pairs(owner.printedLines) do
        for _, glyph in ipairs(line) do glyph:delete() end
    end
end

function M.release(hud)
    local native = hud.previewSpeedMeter
    if native then
        native.vehicle, native.adsPreviewHud = nil, nil
        if native.delete then
            native:delete()
        else
            for _, key in ipairs({"speedBg", "speedBgScale", "speedBgRight", "speedIndicatorBg",
                    "workingHours", "cruiseControl", "aiWorkerIcon", "aiSteeringIcon", "fuelIcon",
                    "repairIcon", "gearIcon", "gearBg", "bar"}) do
                local part = native[key]
                if part and part.delete then part:delete() end
            end
        end
        hud.previewSpeedMeter = nil
    end
    if hud.speedMeterPreviewParts then
        for _, part in pairs(hud.speedMeterPreviewParts) do part:delete() end
        hud.speedMeterPreviewParts = nil
    end
    if hud.stockRegisters then
        releaseOdometer(hud.stockRegisters)
        hud.stockRegisters = nil
    end
    for _, key in ipairs({"framedServiceDigits", "modernServiceDigits", "framedReadings", "modernReadings"}) do
        if hud[key] then
            releasePrintedLines(hud[key])
            hud[key] = nil
        end
    end
    if not hud.speedMeterSkins then return end
    for _, skin in pairs(hud.speedMeterSkins) do
        skin.face:delete()
        skin.strip:delete()
        skin.cap:delete()
        local dial = skin.dial
        if dial then
            releaseOdometer(dial)
            releasePrintedLines(dial)
            if dial.gearLabels then releasePrintedLines(dial.gearLabels) end
            dial.ticks:delete()
            if dial.rim then dial.rim:delete() end
            if dial.digital then
                dial.tip:delete()
                if dial.trail then dial.trail:delete() end
            else
                dial.needle:delete()
                dial.rule:delete()
            end
            if dial.compact then
                dial.gear:delete()
                dial.roadSymbol:delete()
                dial.hoursSymbol:delete()
                dial.cruiseSymbol:delete()
                dial.fuelSymbol:delete()
                dial.fuelScale:delete()
                if dial.fuelTicks then dial.fuelTicks:delete() end
                if dial.fuelFrame then dial.fuelFrame:delete() end
                if dial.fuelFill then dial.fuelFill:delete() end
                if dial.gearRail then dial.gearRail:delete() end
            elseif dial.johnDeere then
                dial.fuelScale:delete()
                dial.fuelSymbol:delete()
            else
                dial.gear:delete()
                dial.glass:delete()
                dial.liquid:delete()
            end
            if dial.redSegments then dial.redSegments:delete() end
            if dial.lcdSymbols then
                dial.lcdSymbols.hourglass:delete()
                dial.lcdSymbols.cruise:delete()
            end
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
    local dx, dy = w / 232, h / 232
    if dial.rim then
        dial.rim:setPosition(cx, cy - h * 0.5)
        dial.rim:setDimension(w * ADS_Hud.SPEEDMETER_EXTENSION.depthRight / 232, h)
    end
    if dial.digital then
        -- Both sprites cover y = 72..120 relative to the stock dial centre.
        dial.lightPivotY = -72 * dy
        dial.tip:setPosition(cx - 16 * dx, cy - dial.lightPivotY)
        dial.tip:setDimension(32 * dx, 48 * dy)
        if dial.trail then
            dial.trail:setPosition(cx - 56 * dx, cy - dial.lightPivotY)
            dial.trail:setDimension(112 * dx, 48 * dy)
        end
    else
        dial.needle:setPosition(cx - w * 0.5, cy - h * 0.5)
        dial.needle:setDimension(w, h)
    end
    if dial.arc then
        for _, section in ipairs(dial.arc) do section.current = nil end
    end
    for _, label in ipairs(dial.labels) do
        label.screenX, label.screenY = cx + label.x * dx, cy + label.y * dy
    end
end

local function getDial(hud, vehicle, style)
    local index = ADS_Config.resolveHudStyle(vehicle, style)
    local id = ADS_Config.HUD_DASHBOARDS[index].id
    local brand = id == "modern" and BRANDED_STYLES[ADS_Config.getHudBrand(vehicle, "speedMeter")]
    local skin = getSkin(hud, brand or id)
    skin.dial = skin.dial or createDial(hud, skin, id)
    return skin.dial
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
    return getDial(hud, vehicle, style)
end

-- The native cap is positioned before any of the three slices render.
-- Reserve only the solid interior of each tank, leaving its rounded edges
-- over the panel. The first two glass sprites are narrower than their UVs.
local function drawTankBacking(part, dial, x, y)
    local right, top = x + part.width, y + part.height
    local left, edge = dial.tankLeft, dial.tankRight
    local offset = dial.defWidth or 0
    if not left or right <= left or x >= edge + offset or top <= dial.tankBottom or y >= dial.tankTop then
        part:render()
        return
    end
    local bottom, upper = math.max(y, dial.tankBottom), math.min(top, dial.tankTop)
    if y < bottom then part:render(x, y, right, bottom) end
    if top > upper then part:render(x, upper, right, top) end
    if x < left then part:render(x, bottom, math.min(right, left), upper) end
    if offset > 0 and right > edge and x < left + offset then
        part:render(math.max(x, edge), bottom, math.min(right, left + offset), upper)
    end
    if right > edge + offset then part:render(math.max(x, edge + offset), bottom, right, upper) end
end

local function setTankCutout(dial, x, y, dx, dy)
    if dial.segmentedTank then
        -- The spaces between the discrete segments show the same panel.
        dial.tankLeft = nil
    elseif dial.newHolland then
        -- Cut out only the straight glass interior. The rounded corners
        -- need the panel underneath them.
        dial.tankLeft, dial.tankRight = x - 2 * dx, x + 8 * dx
        dial.tankBottom = y + (BRANDED_TANK_BOTTOM + 5) * dy
        dial.tankTop = y + (BRANDED_TANK_BOTTOM + NEW_HOLLAND_TANK_HEIGHT - 5) * dy
    elseif dial.johnDeere or dial.claas then
        dial.tankLeft, dial.tankRight = x - dx, x + (dial.claas and 8 or 6) * dx
        dial.tankBottom = y + BRANDED_TANK_BOTTOM * dy
        dial.tankTop = dial.tankBottom + (dial.claas and CLAAS_TANK_HEIGHT or JOHN_DEERE_TANK_HEIGHT) * dy
    else
        local half = (dial.narrowTank and 5 or 8) * dx
        dial.tankLeft, dial.tankRight = x - half, x + half
        dial.tankBottom, dial.tankTop = y + 3 * dy, y + 127 * dy
    end
end

local function prepareTankBacking(hud, meter, dial)
    dial.tankLeft = nil
    local cap = meter.speedBgRight
    if not cap or not meter.sectionOffsetX or not meter.sectionOffsetY or not meter.fuelOffsetX
        or not meter.fuelOffsetY or not meter.fuelBarOffsetX or not meter.fuelBarOffsetY
        or not meter.fuelIcon or not meter.bar or not meter.barMaxScaleWidth or meter.barMaxScaleWidth <= 0 then return end
    -- Probe only on entry. Subsequent draws use the observed native bar pass.
    if hud.hasFuelGlass == nil and SpeedMeterDisplay.getVehicleFuelLevelAndCapacity then
        local _, capacity = SpeedMeterDisplay.getVehicleFuelLevelAndCapacity(meter.vehicle)
        hud.hasFuelGlass = capacity ~= nil
    end
    if not hud.hasFuelGlass then return end
    local x, y = cap:getPosition()
    x = x + cap.width + meter.sectionOffsetX + meter.fuelOffsetX + meter.fuelBarOffsetX
    y = y + meter.sectionOffsetY + meter.fuelOffsetY + meter.fuelBarOffsetY
    setTankCutout(dial, x, y, meter.speedBg.width / 232, meter.speedBg.height / 232)
end

-- Keep all three live background anchors. The dial mask meets the stretch
-- strip at the same colour and opacity even when a mod widens the panel.
function M.drawBackground(meter, stock, originalRender, ...)
    local hud = ADS_Main.hud
    local vintage = meter.adsVintageDial ~= nil
    local boost = ADS_Config.HUD.BACKGROUND_OPACITY_BOOST or 0
    local backing = vintage and meter.adsVintageDial.backing or getSkin(hud, "ivory")
    if backing.boost ~= boost or backing.vintage ~= vintage then
        -- Native overlays at alpha 1 have transparency baked into the image.
        -- Darken behind those pixels without redrawing native icons or hooks.
        local base = ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4]
        local alpha = ADS_Hud.getDashboardAlpha()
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
    local dial = meter.adsVintageDial
    if dial and stock == meter.speedBg then prepareTankBacking(hud, meter, dial) end
    if dial and dial.tankLeft and part.a < 1 then
        drawTankBacking(part, dial, x, y)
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

local function drawDialSymbol(icon, x, y, dx, dy, size, ink, alpha)
    icon:setPosition(x - size * 0.5 * dx, y - size * 0.5 * dy)
    icon:setDimension(size * dx, size * dy)
    icon:setColor(ink[1], ink[2], ink[3], alpha or 1)
    icon:render()
end

local function drawTankSegments(scale, tank, x, y, dx, dy, count, uvs, r, g, b, a)
    scale:setPosition(x + tank.x * dx, y)
    scale:setDimension(tank.width * dx, count * tank.pitch * dy)
    scale:setUVs(uvs)
    scale:setColor(r, g, b, a)
    scale:render()
end

local function drawSegmentedTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel)
    local scale, tank = dial.fuelScale, dial.segmentedTank
    local bottom = y + BRANDED_TANK_BOTTOM * dy
    local light = dial.backlit and 0.72 or 1
    if glass then
        if dial.fuelFrame then
            dial.fuelFrame:setPosition(x - 4.5 * dx, bottom - 1.5 * dy)
            dial.fuelFrame:setDimension(14 * dx, 117 * dy)
            dial.fuelFrame:setColor(light, light, light, ADS_Hud.getDashboardAlpha())
            dial.fuelFrame:render()
        end
        drawTankSegments(scale, tank, x, bottom, dx, dy, tank.count, dial.fuelFillUVs[tank.count], unpack(tank.rule))
        local ink = dial.secondary
        if dial.fuelTicks then
            dial.fuelTicks:setPosition(x + 9 * dx, bottom - 3 * dy)
            dial.fuelTicks:setDimension(10 * dx, 120 * dy)
            dial.fuelTicks:setColor(unpack(ink))
            dial.fuelTicks:render()
        end
        if not def then drawDialSymbol(dial.fuelSymbol, x + 2.5 * dx, bottom - 11 * dy, dx, dy, 14, ink) end
    end
    if dial.lostPower or fraction <= 0 then return true end
    local lit = math.max(1, math.floor(math.clamp(fraction, 0, 1) * tank.count + 0.5))
    local low = fraction <= 0.1
    local r, g, b = unpack(tank.ink)
    if def then r, g, b = 0.055, 0.51, 1 end
    if redDiesel then r, g, b = 1, 0.025, 0.012 end
    local alpha = low and math.abs(math.cos(g_time / 300)) or 1
    if def or redDiesel then
        drawTankSegments(scale, tank, x, bottom, dx, dy, lit, dial.fuelFillUVs[lit], r * light, g * light, b * light, alpha)
        return true
    end
    local reserve, warning = math.min(lit, tank.reserve), tank.warning
    drawTankSegments(scale, tank, x, bottom, dx, dy, reserve, dial.fuelFillUVs[reserve],
        warning[1] * light, warning[2] * light, warning[3] * light, alpha)
    if lit > tank.reserve then
        drawTankSegments(scale, tank, x, bottom + tank.reserve * tank.pitch * dy, dx, dy, lit - tank.reserve,
            dial.fuelAboveReserveUVs[lit], r * light, g * light, b * light, alpha)
    end
    return true
end

local function drawContinuousBrandedTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel)
    local claas = dial.claas
    local bottom = y + BRANDED_TANK_BOTTOM * dy
    local left = x - dx
    local width = (claas and 9 or 7) * dx
    local height = (claas and CLAAS_TANK_HEIGHT or JOHN_DEERE_TANK_HEIGHT) * dy
    local light = dial.backlit and 0.72 or 1
    if glass then
        local r, g, b = 0.259, 0.294, 0.314
        if claas then r, g, b = 0.318, 0.353, 0.373 end
        drawFilledRect(left, bottom, width, height, r, g, b, ADS_Hud.getDashboardAlpha())
        local scale = dial.fuelScale
        scale:setPosition(x - 3 * dx, bottom)
        scale:setDimension(16 * dx, height)
        scale:setColor(unpack(dial.tint))
        scale:render()
        if not def then
            if claas then
                drawDialSymbol(dial.fuelSymbol, x + 3.5 * dx, bottom - 11 * dy, dx, dy, 16, dial.tint)
            else
                local icon = dial.fuelSymbol
                icon:setPosition(x - 6 * dx, bottom - 19 * dy)
                icon:setDimension(16 * dx, 16 * dy)
                local color = dial.lostPower and JOHN_DEERE_GRAY or JOHN_DEERE_YELLOW
                icon:setColor(color[1] * light, color[2] * light, color[3] * light, 1)
                icon:render()
            end
        end
    end
    fraction = dial.check and 1 or math.clamp(fraction, 0, 1)
    if fraction <= 0 or dial.lostPower then return true end
    local level = fraction * height
    local low = fraction <= 0.1
    local r, g, b = unpack(dial.accent)
    if def then r, g, b = 0.055, 0.51, 1 end
    if redDiesel then r, g, b = 1, 0.025, 0.012 end
    if not low then
        drawFilledRect(left, bottom, width, level, r * light, g * light, b * light, 1)
        if claas then return true end
    end
    local reserve = low and level or math.min(level, 9 * dy)
    drawFilledRect(left, bottom, width, reserve, 0.863, 0.314, 0.231, low and math.abs(math.cos(g_time / 300)) or 1)
    return true
end

local function drawNewHollandTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel)
    local bottom = y + BRANDED_TANK_BOTTOM * dy
    local light = dial.backlit and 0.72 or 1
    if glass then
        local scale = dial.fuelScale
        scale:setPosition(x - 4 * dx, bottom - dy)
        scale:setDimension(20 * dx, (NEW_HOLLAND_TANK_HEIGHT + 2) * dy)
        scale:setColor(light, light, light, ADS_Hud.getDashboardAlpha())
        scale:render()
        if not def then
            drawDialSymbol(dial.fuelSymbol, x + 3 * dx, bottom - 10 * dy, dx, dy, 16, dial.tint)
        end
    end
    fraction = math.clamp(fraction, 0, 1)
    if dial.lostPower or fraction <= 0 then return true end
    local left, base = x - dx, bottom + 1.5 * dy
    local width, height = 8 * dx, (NEW_HOLLAND_TANK_HEIGHT - 3) * dy
    local level = height * fraction
    local low = fraction <= 0.1
    local alpha = low and math.abs(math.cos(g_time / 300)) or 1
    local r, g, b = unpack(NEW_HOLLAND_BLUE)
    if def then r, g, b = 0.055, 0.51, 1 end
    if redDiesel or low then r, g, b = 1, 0.21, 0.12 end
    local fill = dial.fuelFill
    fill:setPosition(left, base)
    fill:setDimension(width, height)
    fill:setColor(r * light, g * light, b * light, alpha)
    fill:render(left, base, left + width, base + level)
    local meniscus = math.min(level, 0.9 * dy)
    drawFilledRect(left, base + level - meniscus, width, meniscus,
        light, (low and g or 1) * light, (low and b or 1) * light, alpha)
    return true
end

local function drawTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel)
    if dial.segmentedTank then return drawSegmentedTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel) end
    if dial.newHolland then return drawNewHollandTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel) end
    if dial.branded then return drawContinuousBrandedTank(dial, x, y, dx, dy, glass, fraction, def, redDiesel) end
    if glass then
        dial.glass:setPosition(x - 9 * dx, y)
        dial.glass:setDimension(18 * dx, 130 * dy)
        ADS_Hud.renderDashboardLayer(dial.glass, false, dial.starterLight)
    end
    fraction = dial.check and 1 or math.clamp(fraction, 0, 1)
    if fraction <= 0 or (dial.lostPower and not dial.float) then return true end
    local bottom = y + 6 * dy
    local low = not dial.lostPower and fraction <= 0.1
    local alpha = low and math.abs(math.cos(g_time / 300)) or 1
    local liquid = redDiesel and dial.redSegments or dial.liquid
    if redDiesel then
        liquid:setColor(dial.backlit and 0.65 or 1, 0.025, 0.012, alpha)
    elseif def and not low and (dial.colorLcd or dial.matrix or dial.tft) then
        local light = dial.backlit and 0.6 or 1
        liquid:setColor(0.055 * light, 0.51 * light, light, 1)
    elseif dial.fuelTint and not low then
        liquid:setColor(unpack(dial.fuelTint))
    else
        liquid:setColor(1, low and 0.12 or 1, low and 0.06 or 1, alpha)
    end
    if dial.digital then
        liquid:setPosition(x - 5 * dx, bottom)
        liquid:setDimension(6 * dx, 118 * dy * fraction)
        liquid:render()
        return true
    elseif dial.fuelUVs then
        local lit = math.max(1, math.floor(fraction * 10 + 0.5))
        if lit ~= dial.lit then
            dial.lit = lit
            dial.liquid:setUVs(dial.fuelUVs[lit])
            if dial.redSegments then dial.redSegments:setUVs(dial.fuelUVs[lit]) end
        end
        liquid:setPosition(x - 6 * dx, bottom)
        liquid:setDimension(8.75 * dx, 118 * dy * lit / 10)
        liquid:render()
        return true
    end
    local level = 118 * dy * fraction
    liquid:setPosition(x - 2.5 * dx, bottom)
    liquid:setDimension(5 * dx, level)
    liquid:render()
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
    local readings = meter.vehicle.spec_AdvancedDamageSystem.fuelReadings
    -- An empty tank has no second pass. Test the entire strip on the first.
    return drawTank(dial, dial.fuelX, dial.fuelY, meter.speedBg.width / 232, meter.speedBg.height / 232,
        glass, glass and 0 or dial.barWidth / meter.barMaxScaleWidth, false, readings and readings.redDiesel)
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
    button:setColor(nil, nil, nil, icon.a * ADS_Hud.getDashboardAlpha(true))
    button:render()
end

local function recordBrandedGearButton(icon, ...)
    local dial = icon.adsBrandedDial
    local labels = dial.gearLabels
    if labels and labels.meter then
        labels.selectedY, labels.selectedAlpha = icon.y, icon.a
        return
    end
    return icon.adsBrandedRender(icon, ...)
end

local function renderAssistIcon(icon, ...)
    -- Keep ready and active states distinguishable from the idle icon.
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    if r == 1 and g == 1 and b == 1 then
        local trim = icon.adsAssistTrim
        icon:setColor(trim[1], trim[2], trim[3], a)
    elseif r == HUD.COLOR.ACTIVE[1] and g == HUD.COLOR.ACTIVE[2] then
        local color = icon.adsAssistActive
        if color then icon:setColor(color[1], color[2], color[3], a) else icon:setColor(1, 0.42, 0.045, a) end
    end
    local ok, result = pcall(icon.adsAssistRender, icon, ...)
    icon:setColor(r, g, b, a)
    if not ok then error(result) end
    return result
end

local function setAssistStyle(icon, trim, active)
    if not icon then return end
    icon.adsAssistTrim = trim
    icon.adsAssistActive = active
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
    ADS_Hud.renderDashboardLayer(divider, true)
end

local function drawAssistRule(meter, dial, cx, cy)
    if dial.branded or not dial.assist then return end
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
    ADS_Hud.renderDashboardLayer(dial.rule, true)
end

local function drawBrandedRules(dial, meter, cx, cy)
    local dx, dy = dial.width / 232, dial.height / 232
    local cap = meter.speedBgRight
    local edge = cap and cap.x + cap.width or cx + 208 * dx
    local left = cx + (dial.compact and 110 or 109) * dx
    local width = edge - 5 * dx - left
    local ink = dial.johnDeere and JOHN_DEERE_RULE or dial.jcb and JCB_RULE or dial.kubota and KUBOTA_RULE
        or (dial.valtra or dial.deutzFahr) and VALTRA_RULE or dial.masseyFerguson and MASSEY_FERGUSON_RULE
        or dial.newHolland and NEW_HOLLAND_RULE or dial.caseIH and CASE_IH_RULE or FENDT_RULE

    -- Re-evaluate on every draw. The same dial can be paired with a different
    -- header without changing its size, even while the vehicle is stationary.
    local bottom = meter.adsRightHeaderBottom and (meter.adsRightHeaderBottom - cy) / dy or math.huge
    local gap, rangeHalfHeight = 2, 5.5
    local twoRows = bottom < 65 + rangeHalfHeight + gap
    dial.rangeY = twoRows and 54 or 65
    dial.gearStep = twoRows and 22 or 27
    if width > 0 then
        local thickness = dial.compact and 0.65 or 0.7
        local top = math.min((dial.compact and 77 or 76) + thickness * 0.5, bottom - gap)
        -- Keep a stable gap even when the range is empty. The fuel scale and
        -- consumption label also occupy the space below a two-row housing.
        if not twoRows and top - thickness >= dial.rangeY + rangeHalfHeight + gap then
            drawFilledRect(left, cy + (top - thickness) * dy, width, thickness * dy, unpack(ink))
        end
        drawFilledRect(left, cy - (78 + thickness * 0.5) * dy, width, thickness * dy, unpack(ink))
    end
    if dial.johnDeere then
        drawFilledRect(cx - 36 * dx, cy - 46.35 * dy, 72 * dx, 0.7 * dy, unpack(JOHN_DEERE_RULE))
        drawFilledRect(cx - 35 * dx, cy - 73.35 * dy, 70 * dx, 0.7 * dy, unpack(JOHN_DEERE_RULE))
        return
    end
    if dial.segmentedSweep or dial.newHolland or dial.deutzFahr or dial.kubota then return end -- The borders are printed on the face.
    local half = dial.claas and 49 or 53
    drawFilledRect(cx - half * dx, cy - (dial.claas and 75.35 or 73.35) * dy, 2 * half * dx, 0.7 * dy, unpack(FENDT_RULE))
end

-- Scope presentation changes to one native draw, including hooks installed
-- by other mods. No stock dimensions or icons are replaced between frames.
local function updateDialBacklight(dial, backlit)
    if not dial.lcd or dial.backlit == backlit then return end
    dial.backlit = backlit
    if dial.branded then
        dial.tint = backlit and (dial.jcb and JCB_NIGHT or TFT_NIGHT) or dial.backing.ink
        if dial.arc then
            for _, section in ipairs(dial.arc) do section.overlay:setColor(unpack(dial.tint)) end
            dial.ticks:setColor(unpack(dial.tint))
        else
            local light = backlit and 0.76 or 1
            dial.ticks:setColor(light, light, light, 1)
        end
        return
    end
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

function M.drawPanel(meter, original, ...)
    local dial = prepare(ADS_Main.hud, meter)
    meter.adsBrandedCenterX, meter.adsBrandedCenterY = nil, nil
    meter.adsDialUsesStartupClock = dial and (dial.inverse or dial.digital)
    if not dial then return original(meter, ...) end
    meter.adsVintageDial, meter.adsVintagePanel = dial, true
    dial.lostPower = ADS_Hud.getIsDashboardUnpowered(meter.vehicle.spec_AdvancedDamageSystem)
    local state, off, cranking = ADS_Hud.getDashboardMotorState(meter.vehicle, dial.lostPower)
    local fx = ADS_Hud.updateStarterHud(ADS_Main.hud, meter.vehicle, cranking, state, dial.lostPower)
    -- The dial can be selected independently of the rest of the dashboard.
    if not dial.digital then
        dial.starterRpm = fx and fx.rpm
        dial.starterLight = not (dial.matrix or dial.tft) and fx and fx.backlight or nil
    end
    if dial.branded then dial.motorRunning = state == MotorState.ON end
    local start = ADS_Main.hud.nativeStart
    dial.runningUp = start and start.caught and not dial.lostPower
    if dial.inverse then
        dial.check = ADS_Main.hud:updateSegmentCheck(true, true, off, state, cranking, g_time or 0)
    end
    if dial.lcd then updateDialBacklight(dial, ADS_Hud.getIsDashboardBacklit(meter.vehicle, dial.lostPower)) end
    dial.onFuel, dial.glassDrawn, dial.fuelX, dial.barWidth = false, false, nil, nil
    local gear = meter.gearBg
    local gearRender = gear and gear.render
    local gearTextSize = meter.gearTextSize
    local gearOff = dial.lcd and dial.lostPower
    if gear then
        gear.adsGearButton = dial.gear
        if dial.branded then
            gear.adsBrandedDial, gear.adsBrandedRender = dial, gearRender
        end
        gear.render = gearOff and skipRender or dial.branded and recordBrandedGearButton or renderGearButton
    end
    if gearOff then meter.gearTextSize = 0 end
    local offset, width = meter.aiSeperatorOffsetX, meter.aiSeperatorWidth
    local aiTextSize = meter.aiTextSize
    dial.assist = meter.vehicle.getAIAutomaticSteeringState ~= nil and offset ~= nil and width ~= nil
    if dial.assist then
        dial.ruleEnd = offset + width
        -- The short-lived mode name uses the midpoint of this same line.
        meter.aiSeperatorOffsetX, meter.aiSeperatorWidth = offset + width * 0.5, 0
        local active = dial.accent
        if dial.branded then meter.aiTextSize = (dial.compact and 13 or 14) * meter.speedBg.height / 232 end
        setAssistStyle(meter.aiSteeringIcon, dial.tint or dial.backing.trim, active)
        setAssistStyle(meter.aiWorkerIcon, dial.tint or dial.backing.trim, active)
    end
    -- The right cap stays fixed. Moving the first slot also moves the gear,
    -- consumption and status slots, including the cutouts for both tanks.
    local fuelWidth, fuelOffset = meter.fuelBarScaleWidth, meter.fuelOffsetX
    dial.defWidth = nil
    if fuelWidth and fuelOffset and ADS_Compat_DefModPack and ADS_Compat_DefModPack.isAttached(meter) then
        dial.defWidth = meter:scalePixelToScreenWidth(26)
        meter.fuelBarScaleWidth, meter.fuelOffsetX = fuelWidth + dial.defWidth, fuelOffset - dial.defWidth
    end
    local ok, result = pcall(original, meter, ...)
    ADS_Main.hud.hasFuelGlass = dial.glassDrawn
    if dial.defWidth then
        meter.fuelBarScaleWidth, meter.fuelOffsetX = fuelWidth, fuelOffset
    end
    if dial.assist then
        meter.aiSeperatorOffsetX, meter.aiSeperatorWidth = offset, width
        setAssistStyle(meter.aiSteeringIcon, nil)
        setAssistStyle(meter.aiWorkerIcon, nil)
        meter.aiTextSize = aiTextSize
    end
    if gear then
        gear.render, gear.adsGearButton = gearRender, nil
        gear.adsBrandedDial, gear.adsBrandedRender = nil, nil
    end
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
        -- Sweep from zero and settle on the live reading.
        local sweep = math.sin(math.pi * startup)
        target = sweep + (1 - sweep) * target * startup
    else
        target = target + (previous - target) * decay
    end
    dial.lag = ((dial.lag or 0) + target - previous) * decay
    dial.time, dial.position = now, target
    if dial.branded then
        if dial.arc then
            -- Leave the printed red zone visible above the live fill.
            local fill
            if dial.jcb then
                fill = math.min(JCB_OPERATING_SEGMENTS, math.floor(target * JCB_SWEEP_SEGMENTS + 0.5)) / JCB_SWEEP_SEGMENTS
            elseif dial.valtra then
                fill = math.min(67, math.floor(target * VALTRA_SWEEP_SEGMENTS + 0.5)) / VALTRA_SWEEP_SEGMENTS
            elseif dial.segmentedSweep then
                fill = math.min(50, math.floor(target * SWEEP_SEGMENTS + 0.5)) / SWEEP_SEGMENTS
            elseif dial.fendt then
                fill = math.min(target, 220 / 240)
            else
                fill = math.min(40, math.floor(target * 48 + 0.5)) / 48
            end
            drawNeedleArc(dial, fill)
            dial.tip:setColor(unpack(dial.tint))
        else
            local light = dial.backlit and 0.76 or 1
            dial.tip:setColor(light, light, light, 1)
        end
        dial.tip:setRotation(math.rad(120 - 240 * target), dial.tip.width * 0.5, dial.lightPivotY)
        dial.tip:render()
        return
    end
    drawDigitalSections(dial)

    local rotation = math.rad(120 - 240 * target)
    local rising = dial.lag > 0
    -- Fade the 26-degree tail before either end of the track. It must
    -- never rotate down into the lower registers.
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
    ADS_Hud.renderStarterTint(dial.tip, dial.starterLight)
end

-- The two legends are complete stamps. Numbers use proportional digits so
-- changes in the motor's RPM range never require another dial texture.
local function prepareDialGlyphs(font)
    local atlas = {512, 256}
    font.digitWidth = math.max(unpack(font.widths))
    local pitch = font.pitch or 96
    local glyphs = {}
    for i, width in ipairs(font.widths) do
        local n = i - 1
        local x, y = (n % 5 + 0.5) * pitch, 48 + math.floor(n / 5) * 96
        glyphs[48 + n] = {width = width, uvs = GuiUtils.getUVs({x - width / 2, y - 40, width, 80}, atlas)}
    end
    -- Legends occupy 48 texels vertically. Normalize advances to the 80-texel digit height.
    if font.rpm then
        glyphs.rpm = {width = font.rpm * 80 / 48, uvs = GuiUtils.getUVs({128 - font.rpm / 2, 200, font.rpm, 48}, atlas)}
        glyphs["×100"] = {width = font.factor * 80 / 48, uvs = GuiUtils.getUVs({384 - font.factor / 2, 200, font.factor, 48}, atlas)}
    end
    if font == STYLES.framed.font or font == STYLES.modern.font then
        -- Localized decimal and grouping marks share the legends' baseline.
        for mark, x in pairs({["."] = 16, [","] = 40, ["'"] = 224, [" "] = 256}) do
            glyphs[string.byte(mark)] = {width = 20, uvs = GuiUtils.getUVs({x - 6, 200, 12, 48}, atlas)}
        end
    end
    font.glyphs = glyphs
end

-- Measure in the same bold state as renderText. Refit only when the text
-- or its native bounds change, keeping the whole run inside those bounds.
local function fitPrintedLine(dial, key, text, x, y, size, bottom, slotWidth)
    local line = dial.printedLines[key]
    if not line then
        line = {}
        dial.printedLines[key] = line
    end
    if line.text == text and line.x == x and line.y == y and line.size == size and line.slotWidth == slotWidth
        and line.screenWidth == g_screenWidth and line.screenHeight == g_screenHeight then return line end
    local font = key == "engineRpm" and dial.rpmFont or (key == "speed" or key == "engineRpm") and dial.speedFont or dial.font
    if not font.glyphs then prepareDialGlyphs(font) end
    local glyphs = font.glyphs
    local stamp = glyphs[text == "RPM" and "rpm" or text]
    local run = text
    if slotWidth and text:find("[\128-\255]") then
        -- Non-breaking spaces, narrow non-breaking spaces and typographic apostrophes.
        run = text:gsub("\194\160", " "):gsub("\226\128\175", " "):gsub("’", "'")
    end
    local cellWidth = font.cellWidth or (key == "speed" or key == "engineRpm") and font.digitWidth
    local count = stamp and 1 or #run
    local width = (count - 1) * font.gap
    for i = 1, count do
        local glyph = stamp or glyphs[string.byte(run, i)]
        if not glyph then return nil end
        width = width + (cellWidth or glyph.width)
    end
    -- Measuring the current number with a proportional font would move unchanged digits.
    local maxWidth = cellWidth and (slotWidth or count * getTextWidth(size, "0")) or getTextWidth(size, text)
    local maxHeight = cellWidth and size or getTextHeight(size, text)
    if slotWidth then maxWidth = math.min(maxWidth, slotWidth) end
    if width <= 0 or maxWidth <= 0 or maxHeight <= 0 then return nil end
    local height = math.min(maxHeight, size * 0.75)
    -- Size the RPM cells for four digits even at idle, then centre the visible digits.
    local fitWidth = key == "engineRpm" and count < 4 and 4 * cellWidth + 3 * font.gap or width
    local scale = math.min(maxWidth / fitWidth, height * g_screenHeight / ((font.height or 80) * g_screenWidth))
    if key == "speed" then line.right = x + width * scale * 0.5 end
    local left = x - width * scale * 0.5
    local base = bottom and y + (maxHeight - height) * 0.5 or y - height * 0.5
    if bottom and slotWidth then base = y end -- Align both service sizes with the native slash and unit.
    for i = 1, count do
        local glyph = stamp or glyphs[string.byte(run, i)]
        local sprite = line[i]
        if not sprite then
            sprite = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/" .. font.atlas, 0, 0, 0, 0)
            line[i] = sprite
            line.ink = nil
        end
        sprite:setUVs(glyph.uvs)
        sprite:setDimension(glyph.width * scale, height)
        local advance = cellWidth or glyph.width
        sprite:setPosition(left + (advance - glyph.width) * scale * 0.5, base)
        left = left + (advance + font.gap) * scale
    end
    line.text, line.x, line.y, line.size, line.count = text, x, y, size, count
    line.slotWidth = slotWidth
    line.screenWidth, line.screenHeight = g_screenWidth, g_screenHeight
    return line
end

local function drawPrintedLine(line, ink, light, alpha)
    if line.ink ~= ink or line.light ~= light or line.alpha ~= alpha then
        for _, sprite in ipairs(line) do
            sprite:setColor(ink[1] * light, ink[2] * light, ink[3] * light, (ink[4] or 1) * (alpha or 1))
        end
        line.ink, line.light, line.alpha = ink, light, alpha
    end
    for i = 1, line.count do line[i]:render() end
end

-- ==========================================================
--                     TRANSMISSION LABELS
-- ==========================================================

-- Each horizontal strip repeats the dial digits alongside matching letters.
-- Keep the UVs shared between the driving HUD and the private setup preview.
local GEAR_ROWS = {ivory = 0, sector = 1, lamps = 2, four = 3, bars = 4, lcd = 5,
    numeric = 6, amber = 7, color = 8, matrix = 9, framed = 10, modern = 11}
local GEAR_CHARACTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ-+./"
local DEUTZ_FAHR_GEAR_WIDTHS = {["1"] = 32, E = 32, F = 32, I = 26, J = 30, L = 32, ["-"] = 22, ["."] = 14, ["/"] = 30}

local function gearLabels(dial)
    if dial.gearLabels then return dial.gearLabels end
    local printed = dial.deutzFahr or dial.kubota or dial.jcb
    local style = printed and dial.backing.style or STYLES[dial.id]
    if not style.gearFont then
        local row, atlas = GEAR_ROWS[dial.id], {1024, printed and 1024 or 512}
        local glyphs = {}
        for i = 1, #GEAR_CHARACTERS do
            local key = string.byte(GEAR_CHARACTERS, i)
            if printed then
                local width = DEUTZ_FAHR_GEAR_WIDTHS[GEAR_CHARACTERS:sub(i, i)] or 34
                local x = 22 + (i - 1) % 10 * 39
                local y = 754 + math.floor((i - 1) / 10) * 64
                glyphs[key] = {width = width, uvs = GuiUtils.getUVs({x - width / 2, y - 24, width, 48}, atlas)}
            else
                local width = 22
                if key == 49 then width = row >= 5 and row <= 7 and 8 or 16 end -- 1
                if key == 73 then width = 14 end -- I
                if key == 46 then width = 8 end -- decimal
                local x = 24 + (i - 1) * 25
                glyphs[key] = {width = width, uvs = GuiUtils.getUVs({x - width / 2, 7 + row * 42, width, 36}, atlas)}
            end
        end
        style.gearFont = {atlas = printed and style.atlas or "gearLabels.dds", glyphs = glyphs,
            height = printed and 48 or 36, gap = 4}
    end
    dial.gearLabels = {font = style.gearFont, printedLines = {}}
    return dial.gearLabels
end

local function drawGearLabel(labels, slot, text, x, y, size, width, ink)
    if text == nil or text == "" then return end
    if type(text) ~= "string" then text = tostring(text) end
    -- The stock 26 px button begins 8 px below the baseline. Centre the
    -- replacement inside it without changing the engine's row offsets.
    local line = labels and #text <= 6 and fitPrintedLine(labels, slot, text, x, y + size * 5 / 12, size, false, width)
    if line then
        drawPrintedLine(line, ink, 1)
    else
        renderText(x, y, size, text)
    end
end

-- The game publishes the three visible rows in gearTexts, but keeps the
-- range local to drawGearText. Capture it from that same query, including
-- custom transmissions, without repeating the motor or input queries.
local function recordGearRange(labels, gear, range, available, automatic, ...)
    -- A replacement HUD that never asks for the native rows keeps its own text.
    labels.meter.gearTextSize = 0
    labels.current = gear
    if gear ~= nil and not automatic then labels.range = range end
    return gear, range, available, automatic, ...
end

local function drawBrandedGearLabel(labels, slot, text, x, y, size, width, ink, alpha)
    if text == nil or text == "" then return end
    if type(text) ~= "string" then text = tostring(text) end
    local line = #text <= 6 and fitPrintedLine(labels, slot, text, x, y, size, false, width)
    if line then
        drawPrintedLine(line, ink, 1, alpha)
    else
        local measured = getTextWidth(size, text)
        setTextColor(ink[1], ink[2], ink[3], alpha or 1)
        renderText(x, y, size * math.min(1, width / math.max(measured, 0.000001)), text)
    end
end

local function drawGearRail(dial, x, y, dx, dy)
    if not dial.gearRail then return end
    local rail = dial.gearRail
    rail:setPosition(x - 12 * dx, y - 77 * dy)
    rail:setDimension(24 * dx, 90 * dy)
    ADS_Hud.renderDashboardLayer(rail, true)
end

local function brandedGearInk(dial)
    if dial.jcb then return JCB_SELECTOR_INK end
    if dial.valtra then return VALTRA_FACE end
    if dial.claas then return CLAAS_FACE end
    if dial.fendt then return FENDT_FACE end
    return dial.compact and dial.backing.ink or JOHN_DEERE_YELLOW
end

local function compactGearGeometry(dial)
    if dial.deutzFahr or dial.kubota or dial.jcb then return -4, 28, 28 end
    if dial.valtra then return -4, 27, 28 end
    return 5, 26, 26
end

local function drawBrandedGears(meter, dial, labels, x, y, width)
    if labels.current == nil then return end
    local selected = 2
    for i, text in ipairs(meter.gearTexts) do
        if labels.selectedY and meter.gearBgOffsetY then
            if math.abs(labels.selectedY - y - meter.gearBgOffsetY[i]) < 0.000001 then selected = i end
        elseif text == labels.current then
            selected = i
        end
    end
    local py = dial.height / 232
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    local gray = dial.compact and dial.secondary or JOHN_DEERE_GRAY
    local ink = brandedGearInk(dial)
    local center, step, badge = -5, dial.gearStep
    if dial.compact then center, step, badge = compactGearGeometry(dial) end
    local full = dial.compact and 20 or 25
    local small = dial.compact and 12 or 13
    drawGearRail(dial, x, dial.y, dial.width / 232, py)
    drawBrandedGearLabel(labels, 4, labels.range, x, dial.y + dial.rangeY * py, 11 * py, width, gray)
    for i = 1, 3 do
        local current = i == selected
        local row = dial.y + (center + (i - (dial.compact and 3 or selected)) * step) * py
        local alpha = current and labels.selectedAlpha
            or i == 2 and meter.gearWarningTime and math.abs(math.cos(meter.gearWarningTime / 200)) or nil
        if dial.compact and current then
            drawDialSymbol(dial.gear, x, row, dial.width / 232, py, badge, SPEED_WHITE, alpha)
        end
        local labelWidth = (dial.deutzFahr or dial.kubota or dial.jcb) and current
            and math.min(width, 19 * dial.width / 232) or width
        drawBrandedGearLabel(labels, i, meter.gearTexts[i], x, row, (current and full or small) * py,
            labelWidth, current and ink or gray, alpha)
    end
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function drawGearText(meter, original, x, y, ...)
    local dial, vehicle, size = meter.adsVintageDial, meter.vehicle, meter.gearTextSize
    if not dial or dial.branded and not dial.y or not size or size <= 0 or not vehicle or not vehicle.getGearInfoToDisplay
        or not meter.gearTexts or not meter.gearGroupTextOffsetY or not meter.gearTextOffsetY
        or not meter.gearBg or not meter.gearBg.width or meter.gearBg.width <= 0 then
        return original(meter, x, y, ...)
    end
    local labels = gearLabels(dial)
    if not labels.query then
        labels.query = function(owner, ...)
            return recordGearRange(labels, labels.source(owner, ...))
        end
    end
    local previous = rawget(vehicle, "getGearInfoToDisplay")
    labels.source, labels.range, labels.meter = vehicle.getGearInfoToDisplay, nil, meter
    labels.current, labels.selectedY, labels.selectedAlpha = nil, nil, nil
    rawset(vehicle, "getGearInfoToDisplay", labels.query)
    local ok, result = pcall(original, meter, x, y, ...)
    local captured = meter.gearTextSize == 0
    meter.gearTextSize = size
    rawset(vehicle, "getGearInfoToDisplay", previous)
    labels.source, labels.meter = nil, nil
    if not ok then error(result) end
    if not captured then return result end

    local width = meter.gearBg.width * 22 / 26
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextBold(true)
    setTextColor(1, 1, 1, 1)
    if dial.branded then
        drawBrandedGears(meter, dial, labels, x, y, width)
        setTextColor(1, 1, 1, 1)
    else
        drawGearLabel(labels, 4, labels.range, x, y + meter.gearGroupTextOffsetY, size, width, SPEED_WHITE)
        for i = 1, 3 do
            drawGearLabel(labels, i, meter.gearTexts[i], x, y + meter.gearTextOffsetY[i], size, width, SPEED_WHITE)
        end
    end
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    return result
end

if SpeedMeterDisplay.drawGearText then
    SpeedMeterDisplay.drawGearText = Utils.overwrittenFunction(SpeedMeterDisplay.drawGearText, drawGearText)
end

-- ==========================================================
--                      DIGITAL READOUTS
-- ==========================================================

-- Service follows the dashboard selection even with a stock or older speedometer.
function M.drawModernServiceNumber(hud, key, text, left, y, size, width, ink, alpha, framed)
    local cache = framed and "framedServiceDigits" or "modernServiceDigits"
    if not hud[cache] then
        local style = framed and STYLES.framed or STYLES.modern
        hud[cache] = {font = style.font, printedLines = {}}
    end
    local line = fitPrintedLine(hud[cache], key, text, left + width * 0.5, y, size, true, width)
    if not line then return false end
    drawPrintedLine(line, ink, 1, alpha)
    return true
end

-- Keep the caller's native alignment and colour for units, signs and separators.
-- Cache each field separately, including the small secondary readings. The HUD
-- can change colour or opacity every frame without remeasuring the same text.
function M.drawModernReading(hud, key, text, x, y, size, ink, alpha, alignment, vertical, style)
    -- Each overlay keeps its atlas even when two panels show identical values.
    local framed = style == ADS_Config.DASHBOARD_INDEX.framed
    local cacheKey = framed and "framedReadings" or "modernReadings"
    local cache = hud[cacheKey]
    if not cache then
        local font = framed and STYLES.framed.font or STYLES.modern.font
        cache = {font = font, printedLines = {}, fields = {}}
        hud[cacheKey] = cache
    end
    local field = cache.fields[key]
    if not field or field.text ~= text or field.size ~= size or field.screenWidth ~= g_screenWidth
        or field.screenHeight ~= g_screenHeight then
        field = field or {}
        cache.fields[key] = field
        field.text, field.size = text, size
        field.screenWidth, field.screenHeight = g_screenWidth, g_screenHeight
        local first = text:find("%d")
        field.digits = nil
        if first then
            local last = text:match(".*()%d")
            field.prefix, field.suffix = text:sub(1, first - 1), text:sub(last + 1)
            field.digits = text:sub(first, last)
            field.width = getTextWidth(size, text)
            field.start = first == 1 and 0 or getTextWidth(size, field.prefix)
            field.finish = field.width - (last == #text and 0 or getTextWidth(size, field.suffix))
            field.height = math.min(size * 0.75, getTextHeight(size, text))
        end
    end
    if not field.digits then return false end
    local left = x
    if alignment == RenderText.ALIGN_CENTER then left = x - field.width * 0.5
    elseif alignment == RenderText.ALIGN_RIGHT then left = x - field.width end
    local centerY = y
    if vertical == RenderText.VERTICAL_ALIGN_TOP then centerY = y - field.height * 0.5
    elseif vertical == RenderText.VERTICAL_ALIGN_BOTTOM then centerY = y + field.height * 0.5 end
    local line = fitPrintedLine(cache, key, field.digits, left + (field.start + field.finish) * 0.5,
        centerY, size, false, field.finish - field.start)
    if not line then return false end
    drawPrintedLine(line, ink, 1, alpha)
    if field.prefix ~= "" or field.suffix ~= "" then
        if alignment ~= RenderText.ALIGN_LEFT then setTextAlignment(RenderText.ALIGN_LEFT) end
        if field.prefix ~= "" then renderText(left, y, size, field.prefix) end
        if field.suffix ~= "" then renderText(left + field.finish, y, size, field.suffix) end
        if alignment ~= RenderText.ALIGN_LEFT then setTextAlignment(alignment) end
    end
    return true
end

local function speedGeometry(dial, px)
    if dial.jcb then return 44 * px, -13.5 * px end
    if dial.kubota then return 48 * px, -4 * px end
    if dial.deutzFahr then return 46 * px, -16 * px end
    if dial.valtra then return 51 * px, -17 * px end
    if dial.masseyFerguson then return 54 * px, -17 * px end
    if dial.newHolland then return 52 * px, -17 * px end
    if dial.claas or dial.caseIH then return 60 * px, -17 * px end
    if dial.fendt then return 61 * px, -18 * px end
    if dial.johnDeere then return 46 * px, -17 * px end
    if dial.digital then return 40 * px, -14 * px end
    return 16 * px, -20.5 * px
end

local function fitPrintedSpeed(dial, speed, x, cy, size, offset)
    local value = math.floor(g_i18n:getSpeed(speed) + 0.5)
    if dial.speedValue ~= value then
        dial.speedValue = value
        dial.speedString = (dial.sevenSegment or dial.kubota or dial.jcb) and string.format("%3d", value) or tostring(value)
    end
    -- The needleless display centres the visible digits on the hub. Its native
    -- baseline includes font padding that varies with the text renderer.
    local dx, dy = dial.width / 232, dial.height / 232
    if dial.jcb then
        return fitPrintedLine(dial, "speed", dial.speedString, dial.x - 14 * dx, cy + 3 * dy, size, false, 86 * dx)
    elseif dial.kubota then
        return fitPrintedLine(dial, "speed", dial.speedString, dial.x - 12 * dx, cy + 4 * dy, size, false, 72 * dx)
    end
    local y = dial.deutzFahr and cy + 5 * dy or dial.newHolland and cy + 2.5 * dy or dial.segmentedSweep and cy + 3 * dy
        or dial.claas and cy + 5 * dy or dial.fendt and cy + 4 * dy
        or dial.johnDeere and cy + 2 * dy or dial.digital and cy or cy + offset
    local width = dial.johnDeere and 78 * dx or nil
    if dial.compact then
        x = x - (dial.deutzFahr and 13 or dial.valtra and 11 or dial.masseyFerguson and 14 or dial.newHolland and 7 or 5) * dx
        -- Two atlas texels per design pixel, capped at the available hub width.
        local font, count = dial.speedFont, #dial.speedString
        width = math.min(dial.deutzFahr and 90 or dial.sevenSegment and 72 or dial.newHolland and 68 or dial.fendt and 74 or 84,
            (count * font.cellWidth + (count - 1) * font.gap) * 0.5) * dx
    end
    return fitPrintedLine(dial, "speed", dial.speedString, x, y, size, not dial.digital, width)
end

local function drawTachometerLabels(dial, cx, cy, step, unit, unitX, unitY, factorX, factorY)
    if dial.step ~= step then
        dial.step = step
        for i, label in ipairs(dial.labels) do label.text = tostring((i - 1) * step) end
    end
    local px = dial.height / 232
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    local ink = dial.claas and CLAAS_FACE or dial.tint or dial.backlit and AMBER or dial.backing.ink
    local light = dial.starterLight or 1
    setTextColor(ink[1] * light, ink[2] * light, ink[3] * light, ink[4])
    setTextBold(true)
    local printedScale = dial.font and not dial.matrix and not dial.johnDeere
    local scaleSize = px * (dial.claas and 15
        or (dial.segmentedSweep or dial.newHolland or dial.deutzFahr or dial.kubota) and 12 or dial.fendt and 11
        or dial.johnDeere and 10.5 or dial.digital and 11.5 or 13)
    for i, label in ipairs(dial.labels) do
        local line = printedScale and fitPrintedLine(dial, i, label.text, label.screenX, label.screenY, scaleSize)
        if line then
            drawPrintedLine(line, ink, light)
        elseif dial.matrix then
            dial.hud:drawMatrixText(label.text, label.screenX, label.screenY - px * 5, px * 10,
                dial.tint, RenderText.ALIGN_CENTER, nil, nil, label)
        else
            renderText(label.screenX, label.screenY, scaleSize, label.text)
        end
    end
    if dial.fendt then
        setTextColor(unpack(FENDT_GRAY))
        renderText(cx - 69 * dial.width / 232, cy - 56 * px, 9 * px, "×100")
    elseif dial.johnDeere then
        local dx = dial.width / 232
        setTextColor(unpack(JOHN_DEERE_GRAY))
        renderText(cx - 62 * dx, cy - 48 * px, 7 * px, "×100")
    elseif not (dial.claas or dial.segmentedSweep or dial.newHolland or dial.deutzFahr or dial.kubota) then
        local rpm = dial.font and (unit == "RPM" or unit == "rpm")
            and fitPrintedLine(dial, "rpm", unit, cx + unitX, cy + unitY, px * 9)
        local factor = dial.font and fitPrintedLine(dial, "factor", "×100", cx + factorX, cy + factorY, px * 9)
        if rpm then drawPrintedLine(rpm, ink, light) else renderText(cx + unitX, cy + unitY, px * 9, unit) end
        if factor then drawPrintedLine(factor, ink, light) else renderText(cx + factorX, cy + factorY, px * 9, "×100") end
    end
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawJohnDeereRpm(dial, rpm)
    local dx, dy = dial.width / 232, dial.height / 232
    local x, y, size = dial.x - 11 * dx, dial.y + 33 * dy, 20 * dy
    local rounded = math.max(0, math.floor(rpm + 0.5))
    if dial.engineRpm ~= rounded then dial.engineRpm, dial.engineRpmText = rounded, tostring(rounded) end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    local line = fitPrintedLine(dial, "engineRpm", dial.engineRpmText, x, y, size, false, 52 * dx)
    if line then
        drawPrintedLine(line, dial.tint, 1)
    else
        setTextColor(unpack(dial.tint))
        renderText(x, y, size, dial.engineRpmText)
    end
    setTextColor(unpack(JOHN_DEERE_GRAY))
    renderText(dial.x + 27 * dx, dial.y + 31 * dy, 9 * dy, "r/min")
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextBold(false)
end

local function drawCompactRpm(dial, rpm, unit)
    local dx, dy = dial.width / 232, dial.height / 232
    local segmented = dial.sevenSegment
    local x = dial.x - ((dial.deutzFahr or dial.kubota or dial.jcb) and 10 or segmented and 12 or (dial.caseIH or dial.newHolland) and 8
        or dial.claas and 6 or 0) * dx
    local y = dial.y + (dial.jcb and 38 or dial.kubota and 37 or dial.deutzFahr and 41 or segmented and 46
        or dial.newHolland and 41.5 or 49) * dy
    local size = (dial.jcb and 20 or dial.kubota and 18 or dial.deutzFahr and 19 or segmented and 22 or dial.newHolland and 24 or 23) * dy
    local colored = dial.fendt or dial.deutzFahr or dial.jcb
    local ink = dial.kubota and KUBOTA_LCD_INK or colored and dial.accent or dial.tint
    local light = colored and dial.backlit and 0.72 or 1
    local rounded = math.max(0, math.floor(rpm + 0.5))
    if dial.engineRpm ~= rounded then
        dial.engineRpm = rounded
        dial.engineRpmText = (segmented or dial.kubota or dial.jcb) and string.format("%4d", rounded) or tostring(rounded)
    end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    local line = fitPrintedLine(dial, "engineRpm", dial.engineRpmText, x, y, size, false, (segmented and 49 or 44) * dx)
    if line then
        drawPrintedLine(line, ink, light)
    else
        setTextColor(unpack(ink))
        renderText(x, y, size, dial.engineRpmText)
    end
    setTextColor(unpack(dial.secondary))
    if dial.jcb then
        renderText(dial.x + 28 * dx, y - dy, 10 * dy, "r/min")
    elseif dial.kubota then
        setTextColor(unpack(KUBOTA_LCD_INK))
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(dial.x + 14 * dx, y, 10 * dy, "r/min")
    elseif dial.deutzFahr then
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(dial.x + 19 * dx, y - dy, 10 * dy, unit)
    else
        renderText(dial.x + (dial.newHolland and 26 or dial.segmentedSweep and 30 or dial.claas and 35 or 36) * dx,
            y - (dial.newHolland and 1.5 or dial.claas and 1 or 3) * dy, (dial.newHolland and 9 or 10) * dy,
            dial.valtra and "r/min" or (dial.segmentedSweep or dial.newHolland) and unit or "1/min")
    end
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextBold(false)
end

local function drawTachometerFace(dial)
    -- The right background strip overlaps the outer 13 px of the relief.
    -- Wait until all three background slices have been drawn.
    if dial.rim then ADS_Hud.renderDashboardLayer(dial.rim, true) end
    -- Each scale includes its own dark outer ring in the same sprite.
    ADS_Hud.renderDashboardLayer(dial.ticks, false, dial.starterLight)
end

local function drawTachometerPointer(dial, meter, target, pointerOff)
    -- Only the local, visible needle follows the motor at render rate.
    if dial.digital then
        dial.target = target
        meter.adsDigitalDial = dial
        return
    end
    local now = g_time
    if not pointerOff and dial.time and now >= dial.time then
        local tau = dial.starterRpm and ADS_Config.HUD.STARTER_HUD.TACH_TAU_MS or ADS_Config.HUD.ANALOG_NEEDLE_TAU_MS
        target = target + (dial.position - target) * math.exp((dial.time - now) / tau)
    end
    dial.time, dial.position = not pointerOff and now or nil, target
    dial.needle:setRotation(math.rad(120 - 240 * target), dial.width * 0.5, dial.height * 0.5)
    if dial.arc then drawNeedleArc(dial) end
    meter.adsDashboardNeedle = dial.needle
end

-- Six equal major divisions, each labelled in hundreds of rpm.
local function tachometerStep(motor)
    return math.max(1, math.ceil(motor:getMaxRpm() / 600))
end

-- Only needle dials follow the starter independently of drivetrain RPM.
local function drawTachometer(dial, meter, cx, cy)
    local motor = meter.vehicle.spec_motorized.motor
    drawTachometerFace(dial)
    local target = 0
    local pointerOff = dial.lcd and dial.lostPower
    if not (dial.digital and pointerOff) then
        local step = tachometerStep(motor)
        drawTachometerLabels(dial, cx, cy, step, meter.rpmUnitText,
            meter.gaugeUnitOffsetX, meter.gaugeUnitOffsetY, meter.gaugeFactorOffsetX, meter.gaugeFactorOffsetY)
        if not pointerOff then
            -- Native RPM can stay at zero until ON. Use normal needle damping
            -- for the run-up and leave the actual drivetrain RPM untouched.
            local idle = not dial.digital and dial.runningUp and motor.getMinRpm and motor:getMinRpm()
            local spec = meter.vehicle.spec_AdvancedDamageSystem
            local pulse = spec and spec.dieselMiss
            local rpm = dial.starterRpm or idle or motor:getLastMotorRpm()
            if dial.branded and not dial.motorRunning then rpm = 0 end
            if pulse then rpm = rpm * (1 - pulse.offset) end
            target = math.clamp(rpm / (600 * step), 0, 1)
            if dial.compact then drawCompactRpm(dial, rpm, meter.rpmUnitText)
            elseif dial.johnDeere then drawJohnDeereRpm(dial, rpm) end
        end
    end
    drawTachometerPointer(dial, meter, target, pointerOff)
end

-- ==========================================================
--                     NATIVE READOUTS
-- ==========================================================

-- Space the two windows evenly above cruise. Align the paired symbols
-- inside the left margin, preserving the original anchors without mileage.
local DISTANCE_Y, HOURS_Y, CRUISE_Y, ICON_WIDTH = -34, -60, -86, 13
local drawPairedRegister

local function positionRegisterIcon(dial, icon, id, y, x, size)
    -- Paired distance and hours use the same inset and symbol size.
    x, size = x or -21.5, size or 15
    local dx, dy = dial.width / 232, dial.height / 232
    if dial.matrix then
        return dial.hud:getMatrixSymbol(id, dial.x + x * dx, dial.y + y * dy, size * dy)
    end
    -- The odometer already owns its road mask.
    if dial.lcdSymbols and id ~= "road" then icon = dial.lcdSymbols[id] end
    icon:setDimension(size * dx, size * dy)
    icon:setPosition(dial.x + (x - size * 0.5) * dx, dial.y + (y - size * 0.5) * dy)
    return icon
end

local function registerColor(dial)
    return dial.tint or dial.lcd and LCD_INK or dial.backing.trim
end

-- setSliceId shares the UV table of the registered slice. A different
-- slice can carry a mod's own steering state, so leave that icon intact.
local function hasCustomCruiseIcon(dial, icon)
    if not icon.uvs or not g_overlayManager.getSliceInfoById then return false end
    if not dial.cruiseUVs then
        local slice = g_overlayManager:getSliceInfoById("gui.icon_tempomat")
        dial.cruiseUVs = slice and slice.uvs
    end
    return dial.cruiseUVs and icon.uvs ~= dial.cruiseUVs
end

-- Keep the native render callback and the game's decision to show each row.
local function renderRegisterIcon(icon, ...)
    local dial = icon.adsRegisterDial
    local registerOff = dial.lcd and dial.lostPower
    if registerOff and ((dial.digital and not dial.distance) or icon.visible == false or icon.a == 0) then return end
    if icon.visible == false or icon.a == 0 then return icon.adsRegisterRender(icon, ...) end
    local cruise = icon == dial.cruiseIcon
    local active = false
    if cruise then
        dial.setpoint, active = dial.vehicle:getCruiseControlDisplayInfo()
    else
        dial.showHours = true
        if dial.compact then return end
        if dial.johnDeere and not dial.distance then return end
        if dial.distance then drawPairedRegister(dial, dial.hours) end
    end
    if registerOff then return end
    local oldX, oldY, oldWidth, oldHeight
    local pairedHours = dial.distance and not cruise
    local native, alpha = icon, icon.a
    if dial.compact then
        dial.cruiseActive, dial.cruiseAlpha = active, alpha
        dial.customCruise = hasCustomCruiseIcon(dial, icon)
        if not dial.customCruise then return end
        oldX, oldY = icon:getPosition()
        oldWidth, oldHeight = icon.width, icon.height
        local row = (dial.claas or dial.segmentedSweep and not dial.jcb or dial.newHolland) and HOURS_Y - 1.5 or HOURS_Y
        positionRegisterIcon(dial, icon, "cruise", row, (dial.newHolland or dial.sevenSegment or dial.kubota or dial.jcb) and 20 or 24, 15)
    elseif (dial.matrix or dial.lcdSymbols) and (not cruise or not hasCustomCruiseIcon(dial, icon)) then
        if pairedHours then
            icon = positionRegisterIcon(dial, icon, "hourglass", HOURS_Y)
        elseif cruise then
            icon = positionRegisterIcon(dial, icon, "cruise", CRUISE_Y, -15, 18)
        else
            icon = positionRegisterIcon(dial, icon, "hourglass", -58, -30, 18)
        end
    elseif pairedHours or (dial.digital and (not cruise or dial.setpoint ~= nil)) then
        oldX, oldY = icon:getPosition()
        oldWidth, oldHeight = icon.width, icon.height
        if pairedHours then
            positionRegisterIcon(dial, icon, "hourglass", HOURS_Y)
        else
            local dx, dy = dial.width / 232, dial.height / 232
            local y = dial.y + (cruise and CRUISE_Y or -58) * dy
            local left = cruise and -26 * dx or (dial.hoursLeft or -15 * dx) - 22 * dx
            icon:setDimension(22 * dx, 22 * dy)
            icon:setPosition(dial.x + left, y - 11 * dy)
        end
    end
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    if active and dial.compact then
        local ink = dial.accent
        icon:setColor(ink[1], ink[2], ink[3], alpha)
    elseif active then
        icon:setColor(1, 0.42, 0.045, alpha)
    else
        local trim = pairedHours and registerColor(dial) or dial.tint or dial.backing.trim
        icon:setColor(trim[1], trim[2], trim[3], alpha)
    end
    if icon ~= native then return native.adsRegisterRender(icon, ...) end
    local ok, result = pcall(native.adsRegisterRender, icon, ...)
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
local function measureTftValue(dial, counter, value, width, height, distanceUnit)
    local hours = counter == dial.hours
    if counter.value ~= value or counter.width ~= width or counter.height ~= height
        or counter.language ~= g_i18n.languageShort or counter.distanceUnit ~= distanceUnit then
        counter.value, counter.width, counter.height = value, width, height
        counter.language, counter.distanceUnit = g_i18n.languageShort, distanceUnit
        local unit = hours and g_i18n:getText("ads_ws_hours_unit") or distanceUnit
        counter.text = unit and g_i18n:formatNumber(value / 10, 1) or tostring(value)
        counter.unit = unit and " " .. unit or nil
        local size, unitSize = height * 0.68, height * 0.42
        setTextBold(true)
        local main = getTextWidth(size, counter.text)
        setTextBold(false)
        local dx = dial.width / 232
        local unitWidth = unit and getTextWidth(unitSize, counter.unit) or 0
        -- Reserve the same unit column so a short hour suffix does not enlarge the digits.
        local paired = unit and dial.distance
        local suffix = paired and math.max(13 * dx, unitWidth) or unitWidth
        local total = main + suffix
        local fit = math.min(1, (width - 7 * dx) / math.max(total, 0.000001))
        counter.size, counter.unitSize = size * fit, unitSize * fit
        counter.numberWidth = main * fit
        counter.offset = (width - total * fit) * 0.5
        counter.unitOffset = (main + (suffix - unitWidth) * 0.5) * fit
        counter.textWidth = total * fit
    end
end

local function drawTftValue(dial, counter, left, y)
    -- Only native text needs a lift in the paired rows and TFT sockets.
    local lift = dial.digital and (counter == dial.cruise or not dial.distance) and 0 or 0.15
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    local line
    if dial.font then
        local key = counter == dial.hours and "hours" or counter == dial.cruise and "cruise" or "distance"
        line = fitPrintedLine(dial, key, counter.text, left + counter.numberWidth * 0.5,
            y, counter.size, false, counter.numberWidth)
    end
    if line then
        drawPrintedLine(line, dial.tint, 1)
    else
        setTextColor(unpack(dial.tint))
        renderText(left, y + lift * counter.size, counter.size, counter.text)
    end
    setTextBold(false)
    if counter.unit then
        setTextColor(unpack(ADS_Hud.SERVICE_INTERVAL_READOUT.secondaryColor))
        renderText(left + counter.unitOffset, y + lift * counter.unitSize, counter.unitSize, counter.unit)
    end
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function drawRegisterBezel(dial, bezel, x, y, paired)
    if bezel.anchorX ~= x or bezel.anchorY ~= y or bezel.dialWidth ~= dial.width or bezel.dialHeight ~= dial.height
        or bezel.paired ~= paired then
        bezel.paired = paired
        bezel.anchorX, bezel.anchorY = x, y
        bezel.dialWidth, bezel.dialHeight = dial.width, dial.height
        local dx, dy = dial.width / 232, dial.height / 232
        bezel:setPosition(x - bezel.inset * dx, y - 12 * dy)
        bezel:setDimension((paired and 64 or bezel.pixelWidth) * dx, 24 * dy)
    end
    ADS_Hud.renderDashboardLayer(bezel, true)
end

-- The two LCDs fit the same sockets as the mechanical registers. Compress
-- longer readings inside the glass instead of moving the neighbouring icons.
local function drawRegister(dial, counter, value, x, y, width, height, paired)
    local dx, dy = dial.width / 232, dial.height / 232
    local icon = paired and ICON_WIDTH * dx or nil
    if not dial.lcd then
        dial.hud:drawCounterDrums(counter, value, g_time, x, y, width, height, icon)
        drawRegisterBezel(dial, counter.bezel, x, y, paired)
        if counter.mark then counter.mark:render() end
        return
    end
    if value ~= value or value >= math.huge then return end
    if dial.check then value = counter.dot and 88888 or 888 end
    if dial.matrix or dial.tft then
        local frame = paired and counter.pairFrame or counter.frame
        if frame then
            frame:setPosition(x, y - height * 0.5)
            frame:setDimension(width, height)
            ADS_Hud.renderDashboardLayer(frame, true)
        end
        if dial.lostPower then return end
        if icon then x, width = x + icon, width - icon end
        local unit = counter == dial.odometer and dial.distanceUnit or nil
        if dial.tft then
            measureTftValue(dial, counter, value, width, height, unit)
            drawTftValue(dial, counter, x + counter.offset, y)
        else
            if counter.value ~= value or counter.distanceUnit ~= unit then
                counter.value, counter.distanceUnit = value, unit
                if unit then
                    local number = string.format("%.1f", value / 10):gsub("%.", g_i18n.decimalSeparator or ".")
                    counter.text = number .. " " .. unit
                else
                    counter.text = counter == dial.hours and string.format("%.1f h", value / 10) or string.format("%02d", value)
                end
            end
            local size = height * 0.56
            dial.hud:drawMatrixText(counter.text, x + width * 0.5, y - size * 0.5, size, dial.tint,
                RenderText.ALIGN_CENTER, 1, width - 7 * dial.width / 232, counter)
        end
        return
    end
    local changed = ADS_Hud.updateLcdCounter(counter, value, dial.backlit, dial.tint)
    if changed or x ~= counter.x or y ~= counter.y or width ~= counter.width or height ~= counter.height then
        counter.x, counter.y, counter.width, counter.height = x, y, width, height
        counter.frame:setPosition(x, y - height * 0.5)
        counter.frame:setDimension(width, height)
        local gap = counter.dot and 2.5 * dx or 0
        local suffix = (paired and 12 or counter.hours and 7 or 0) * dx
        local inset = (dial.colorLcd and 7 or 4) * dx
        if icon then x, width = x + icon, width - icon end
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
            counter.unitX = right + 6.5 * dx
        end
        if counter.hours then
            counter.hours:setPosition(right + (paired and 3.5 or 1) * dx, y - 5 * dy)
            counter.hours:setDimension(6 * dx, 9 * dy)
        end
    end
    ADS_Hud.renderDashboardLayer(counter.frame, true)
    if counter.bezel then drawRegisterBezel(dial, counter.bezel, counter.x, y, paired) end
    if dial.lostPower then return end
    for i = 1, counter.count do counter.digits[i]:render() end
    if counter.dot then counter.dot:render() end
    if counter.hours then counter.hours:render() end
end

local function getHoursValue(vehicle, lcd)
    local tenths = math.max(0, vehicle:getOperatingTime() or 0) / 360000
    return lcd and math.floor(tenths + 0.5) or tenths
end

-- Keep the dial's original glass, trim and power behaviour. Mechanical
-- bezels include a separate unit lens to the right of the drum aperture.
drawPairedRegister = function(dial, counter)
    local dx, dy = dial.width / 232, dial.height / 232
    local distance = counter == dial.odometer
    local center, y = dial.x, dial.y + (distance and DISTANCE_Y or HOURS_Y) * dy
    local value = distance and dial.distance or getHoursValue(dial.vehicle, dial.lcd)
    local framed = not counter.bezel
    local width = framed and 62 or dial.lcd and 56 or 46
    local x = center - (framed and 31 or 28) * dx
    drawRegister(dial, counter, value, x, y, width * dx, (framed and 21 or 19) * dy, true)
    if not distance or dial.matrix or dial.tft or (dial.lcd and dial.lostPower) then return end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(registerColor(dial)))
    renderText(counter.unitX or center + 23.5 * dx, y + dy, (dial.lcd and 8.5 or 7.5) * dy, dial.distanceUnit)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function prepareDistance(dial, meters)
    dial.distance = nil
    if not meters then return end
    if not dial.odometer then createOdometer(dial) end
    local metric = ADS_Units.isMetric()
    dial.distance = ADS_Units.getDistanceTenths(meters, metric, not dial.lcd)
    if dial.metric ~= metric or dial.language ~= g_i18n.languageShort then
        dial.metric, dial.language = metric, g_i18n.languageShort
        -- Only Latin capitals are present in the matrix atlas.
        dial.distanceUnit = dial.matrix and string.upper(ADS_Units.label("km", "km")) or ADS_Units.label("km")
    end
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

local function drawCompactRegisterText(counter, x, y, size, width, ink)
    if counter.fitText ~= counter.text or counter.fitSize ~= size or counter.fitWidth ~= width then
        counter.fitText, counter.fitSize, counter.fitWidth = counter.text, size, width
        local measured = getTextWidth(size, counter.text)
        counter.fittedSize = size * math.min(1, width / math.max(measured, 0.000001))
    end
    setTextColor(unpack(ink))
    renderText(x, y, counter.fittedSize, counter.text)
end

local function drawCompactRegisters(dial, meter, cx, cy, dx, dy)
    if dial.lostPower then return end
    local ink = dial.tint or dial.backing.ink
    local nh, segmented = dial.newHolland, dial.sevenSegment
    local wide = nh or segmented or dial.deutzFahr or dial.kubota or dial.jcb
    local iconDrop = (dial.claas or dial.caseIH) and 2 * dy or (nh or segmented) and dy or 0
    local secondary = wide and dial.secondary or FENDT_GRAY
    setTextBold(true)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    if dial.kubota or dial.jcb then
        dial.speedUnit = dial.speedUnit or {}
        dial.speedUnit.text = g_i18n:getSpeedMeasuringUnit()
        drawCompactRegisterText(dial.speedUnit, cx + (dial.jcb and 45 or 43) * dx, cy - (dial.jcb and 5 or 6) * dy,
            12 * dy, 32 * dx, dial.jcb and secondary or KUBOTA_LCD_INK)
    elseif dial.deutzFahr then
        setTextColor(unpack(dial.backing.ink))
        renderText(cx + 46 * dx, cy - 6 * dy, 11 * dy, g_i18n:getSpeedMeasuringUnit())
    elseif dial.valtra then
        local speed = dial.printedLines.speed
        local unitX = math.max(cx + 26 * dx, speed and speed.right and speed.right + 5 * dx or cx)
        setTextColor(unpack(ink))
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(unitX, cy - 7 * dy, 12 * dy, g_i18n:getSpeedMeasuringUnit())
        setTextAlignment(RenderText.ALIGN_CENTER)
    elseif nh then
        setTextColor(unpack(secondary))
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(cx + 28 * dx, cy - 5 * dy, 10 * dy, g_i18n:getSpeedMeasuringUnit())
        setTextAlignment(RenderText.ALIGN_CENTER)
    else
        setTextColor(unpack(segmented and ink or dial.fendt and FENDT_GRAY or dial.accent))
        renderText(cx + (segmented and 41 or 51) * dx, cy - 5 * dy, (segmented and 12 or 13) * dy,
            g_i18n:getSpeedMeasuringUnit())
    end
    setTextColor(unpack(dial.secondary))
    if dial.distance then
        local y = cy + DISTANCE_Y * dy
        local counter = dial.odometer
        if counter.value ~= dial.distance or counter.language ~= g_i18n.languageShort then
            counter.value, counter.language = dial.distance, g_i18n.languageShort
            counter.text = g_i18n:formatNumber(dial.distance / 10, 1)
        end
        drawDialSymbol(dial.roadSymbol, cx - ((dial.deutzFahr or dial.kubota or dial.jcb) and 28 or segmented and 29 or nh and 25 or 23) * dx,
            y - iconDrop, dx, dy, 13, wide and secondary or ink)
        drawCompactRegisterText(counter, cx - (wide and dx or 0), y, 13 * dy, (segmented and 32 or 35) * dx, ink)
        if wide then setTextColor(unpack(secondary)) end
        renderText(cx + ((dial.deutzFahr or dial.kubota or dial.jcb) and 25 or segmented and 28 or nh and 26 or 23) * dx, y - dy,
            9 * dy, dial.distanceUnit)
    end
    local y = cy + (HOURS_Y + (wide and 0 or 1)) * dy
    setTextAlignment(RenderText.ALIGN_LEFT)
    if dial.showHours then
        local value = getHoursValue(dial.vehicle or meter.vehicle, true)
        if value == value and value < math.huge then
            local counter = dial.hours
            if counter.value ~= value or counter.language ~= g_i18n.languageShort then
                counter.value, counter.language = value, g_i18n.languageShort
                counter.text = g_i18n:formatNumber(value / 10, 1) .. " " .. g_i18n:getText("ads_ws_hours_unit")
            end
            drawDialSymbol(dial.hoursSymbol, cx - (wide and 47 or 38) * dx, y - iconDrop, dx, dy, 15, secondary)
            drawCompactRegisterText(counter, cx - (wide and 33 or 26) * dx, y, 13 * dy, 42 * dx, ink)
        end
    end
    if dial.setpoint ~= nil then
        local speed = math.max(0, math.floor(g_i18n:getSpeed(dial.setpoint) + 0.5))
        if dial.cruise.value ~= speed then dial.cruise.value, dial.cruise.text = speed, tostring(speed) end
        if not dial.customCruise then
            drawDialSymbol(dial.cruiseSymbol, cx + (wide and 20 or 24) * dx, y - 1.25 * iconDrop, dx, dy, 15,
                dial.cruiseActive and dial.accent or secondary, dial.cruiseAlpha)
        end
        drawCompactRegisterText(dial.cruise, cx + 36 * dx, y, 16 * dy, 25 * dx, ink)
    end
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function drawRegisters(dial, meter, cx, cy)
    local dx, dy = dial.width / 232, dial.height / 232
    if dial.compact then return drawCompactRegisters(dial, meter, cx, cy, dx, dy) end
    if dial.johnDeere and not dial.lostPower then
        -- With mileage, place the unit beyond the last cell, including the padding around a narrow 1.
        -- Otherwise keep it above the space used by Enhanced Vehicle ODO/Trip.
        local x, y = cx, cy - 22 * dy
        if dial.distance then
            local speed = dial.printedLines.speed
            x = math.max(cx + 19 * dx, speed and speed.right and speed.right + 4 * dx or cx + 40 * dx)
            y = cy - 10 * dy
        end
        setTextAlignment(dial.distance and RenderText.ALIGN_LEFT or RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextBold(true)
        setTextColor(unpack(dial.tint))
        renderText(x, y, 10 * dy, g_i18n:getSpeedMeasuringUnit())
        setTextColor(1, 1, 1, 1)
        setTextBold(false)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    if dial.distance then
        drawPairedRegister(dial, dial.odometer)
        if not (dial.lcd and dial.lostPower) then
            local icon = positionRegisterIcon(dial, dial.odometer.icon, "road", DISTANCE_Y)
            dial.odometer.icon = icon
            local color = registerColor(dial)
            icon:setColor(color[1], color[2], color[3], dial.showHours and meter.workingHours.a or 1)
            icon:render()
        end
    elseif not dial.johnDeere and not (dial.lcd and dial.lostPower) then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        setTextBold(true)
        setTextColor(unpack(dial.tint or dial.backing.trim))
        renderText(cx, cy - 27 * dy, (dial.digital and 10 or 8) * dy, g_i18n:getSpeedMeasuringUnit())
        setTextColor(1, 1, 1, 1)
        setTextBold(false)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    if dial.showHours and not dial.distance then
        if dial.johnDeere then
            drawRegister(dial, dial.hours, getHoursValue(dial.vehicle or meter.vehicle, true),
                cx - 36 * dx, cy + HOURS_Y * dy, 72 * dx, 21 * dy)
        elseif not dial.digital then
            drawRegister(dial, dial.hours, getHoursValue(dial.vehicle or meter.vehicle, dial.lcd),
                cx - 19 * dx, cy - 58 * dy, 46 * dx, 19 * dy)
        elseif dial.hoursLeft then
            drawTftValue(dial, dial.hours, cx + dial.hoursLeft, cy - 58 * dy)
        end
    end
    if dial.digital and not dial.johnDeere and not dial.lostPower then
        local left, width = cx - 36 * dx, 72 * dx
        if dial.distance then
            drawDigitalSeparator(left, cy + (DISTANCE_Y + HOURS_Y) * 0.5 * dy, width, dy)
        end
        if dial.showHours and (dial.distance or dial.hoursLeft) and dial.setpoint ~= nil then
            local hoursY = dial.distance and HOURS_Y or -58
            drawDigitalSeparator(left, cy + (hoursY + CRUISE_Y) * 0.5 * dy, width, dy)
        end
    end
    if dial.setpoint ~= nil then
        local speed = math.max(0, math.floor(g_i18n:getSpeed(dial.setpoint) + 0.5))
        drawRegister(dial, dial.cruise, speed, cx - (dial.johnDeere and 9 or dial.digital and 5 or 1) * dx, cy + CRUISE_Y * dy,
            (dial.digital and 32 or 24) * dx, (dial.digital and 21 or 19) * dy)
    elseif not dial.lcd then
        dial.cruise.value = nil
    end
end

-- ==========================================================
--                     SETTINGS PREVIEW
-- ==========================================================

local PREVIEW_SPEED, PREVIEW_DISTANCE = 26, 128400
local PREVIEW_HOURS_SOURCE = {
    getOperatingTime = function() return 74.2 * 3600000 end,
    getCruiseControlDisplayInfo = function() return 32, false end
}
local COMPACT_PREVIEW_HOURS_SOURCE = {
    getOperatingTime = function() return 87.2 * 3600000 end,
    getCruiseControlDisplayInfo = function() return 53, true end
}

local function previewPart(hud, id)
    hud.speedMeterPreviewParts = hud.speedMeterPreviewParts or {}
    local parts = hud.speedMeterPreviewParts
    if not parts[id] then parts[id] = g_overlayManager:createOverlay("gui." .. id, 0, 0, 0, 0) end
    return parts[id]
end

local function positionPart(part, x, y, w, h)
    part:setPosition(x, y)
    part:setDimension(w, h)
end

local function drawPreviewBacking(hud, meter, dial, x, y, dx, dy)
    local face, strip, cap
    if dial then
        face, strip, cap = dial.backing.face, dial.backing.strip, dial.backing.cap
    else
        local native = hud.previewSpeedMeter
        face, strip, cap = native.speedBg, native.speedBgScale, native.speedBgRight
    end
    positionPart(face, x, y, 232 * dx, 232 * dy)
    positionPart(strip, x + 232 * dx, y, 70 * dx, 232 * dy)
    positionPart(cap, x + 302 * dx, y, 23 * dx, 232 * dy)
    meter.speedBgRight = cap
    hud:drawSpeedMeterExtension(meter)
    if dial then
        local alpha = ADS_Hud.getDashboardAlpha()
        face:setColor(1, 1, 1, alpha)
        strip:setColor(1, 1, 1, alpha)
        cap:setColor(1, 1, 1, alpha)
        drawTankBacking(face, dial, face.x, y)
        hud:drawSpeedMeterDepth(meter)
        drawTankBacking(strip, dial, strip.x, y)
        drawTankBacking(cap, dial, cap.x, y)
    else
        local base = ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4]
        local alpha = (ADS_Hud.getDashboardAlpha() - base) / (1 - base)
        local backing
        if alpha > 0 then
            backing = getSkin(hud, "ivory")
            positionPart(backing.face, face.x, y, face.width, face.height)
            positionPart(backing.strip, strip.x, y, strip.width, strip.height)
            positionPart(backing.cap, cap.x, y, cap.width, cap.height)
            backing.face:setColor(0, 0, 0, alpha)
            backing.strip:setColor(0, 0, 0, alpha)
            backing.cap:setColor(0, 0, 0, alpha)
            backing.face:render()
        end
        face:render()
        hud:drawSpeedMeterDepth(meter)
        if backing then backing.strip:render() end
        strip:render()
        if backing then backing.cap:render() end
        cap:render()
    end
end

-- Only drawSpeedMeter is needed: the full display also draws AI, gears and
-- fuel at the driving HUD anchor. Let GIANTS scale its own instrument layout.
local function prepareNativePreview(hud, vehicle, dx, dy)
    local native = hud.previewSpeedMeter
    if not native then
        native = SpeedMeterDisplay.new()
        hud.previewSpeedMeter = native
        native.adsPreviewHud = hud
        native.scalePixelToScreenWidth = hud.scalePixelToScreenWidth
        native.scalePixelToScreenHeight = hud.scalePixelToScreenHeight
        native.scalePixelValuesToScreenVector = hud.scalePixelValuesToScreenVector
    end
    if native.pixelWidth ~= dx or native.pixelHeight ~= dy then
        native.pixelWidth, native.pixelHeight = dx, dy
        native:storeScaledValues()
    end
    if native.vehicle ~= vehicle then
        native.vehicle = vehicle
        vehicle.getOperatingTime = PREVIEW_HOURS_SOURCE.getOperatingTime
        vehicle.getCruiseControlDisplayInfo = PREVIEW_HOURS_SOURCE.getCruiseControlDisplayInfo
        vehicle.lastSpeed, vehicle.lastSpeedReal = PREVIEW_SPEED / 3600, PREVIEW_SPEED / 3600
        function vehicle:getLastSpeed() return PREVIEW_SPEED end
        function vehicle:getIsMotorStarted() return true end
        local motorized = vehicle.spec_motorized
        if motorized and motorized.motor then
            local motor = motorized.motor
            local rpm = motor:getMaxRpm() * 0.58
            local sample = setmetatable({lastMotorRpm = rpm, lastRealMotorRpm = rpm,
                equalizedMotorRpm = rpm}, {__index = motor})
            vehicle.spec_motorized = setmetatable({motor = sample}, {__index = motorized})
            function vehicle:getMotor() return sample end
        end
    end
    return native
end

local function drawPreviewRegisters(hud, meter, dial, cx, cy, dx, dy)
    local workingHours = previewPart(hud, "icon_usage")
    local cruise = previewPart(hud, "icon_tempomat")
    meter.workingHours = workingHours
    positionPart(workingHours, cx - 45 * dx, cy - 73 * dy, 30 * dx, 30 * dy)
    positionPart(cruise, cx - 30 * dx, cy - 100 * dy, 30 * dx, 30 * dy)
    prepareDistance(dial, ADS_Config.HUD.SHOW_ODOMETER and (dial.compact and 124600 or PREVIEW_DISTANCE) or nil)
    dial.vehicle, dial.cruiseIcon = dial.compact and COMPACT_PREVIEW_HOURS_SOURCE or PREVIEW_HOURS_SOURCE, cruise
    dial.showHours, dial.setpoint = false, nil
    if dial.digital and not dial.branded and not dial.distance then layoutDigitalHours(dial, dial.vehicle) end
    useRegister(workingHours, dial)
    workingHours:render()
    restoreIcon(workingHours)
    useRegister(cruise, dial)
    cruise:render()
    restoreIcon(cruise)
    drawRegisters(dial, meter, cx, cy)
    dial.vehicle, dial.cruiseIcon = nil, nil
end

local function drawPreviewColumns(hud, meter, dial, cx, cy, dx, dy, electric)
    local vehicle = meter.vehicle
    local classic = ADS_Config.usesClassicDashboard(vehicle)
    local trim = dial and (dial.tint or dial.backing.trim) or WHITE
    local fuel = previewPart(hud, electric and "icon_electricCharge" or "icon_fuel")
    local gear = previewPart(hud, "icon_gear")
    local fuelX, baseY = cx + (dial and dial.branded and 189 or 188) * dx, cy - 69 * dy
    positionPart(fuel, fuelX - 16 * dx, cy + 75 * dy, 30 * dx, 30 * dy)
    positionPart(gear, cx + 112 * dx, cy + 75 * dy, 30 * dx, 30 * dy)
    fuel:setColor(unpack(trim))
    gear:setColor(unpack(trim))
    fuel.adsHeaderOriginalRender, gear.adsHeaderOriginalRender = fuel.render, gear.render
    meter.fuelIcon, meter.gearIcon = fuel, gear
    meter.adsAnalogHeaders, meter.adsVintagePanel = classic, dial ~= nil
    meter.adsFuelHeader, meter.adsGearHeader = classic, classic
    meter.adsFuelColumnX, meter.adsFuelColumnY, meter.adsFuelColumnHeight = nil, nil, nil
    if dial then
        drawTank(dial, fuelX, baseY, dx, dy, true,
            (dial.valtra or dial.deutzFahr or dial.kubota or dial.jcb) and 0.8 or dial.compact and 0.75 or 0.68, false)
    else
        drawFilledRect(fuelX - 3 * dx, baseY, 6 * dx, 130 * dy, 0, 0, 0, ADS_Hud.getDashboardAlpha(true))
        drawFilledRect(fuelX - 3 * dx, baseY + 2 * dy, 6 * dx, 86 * dy, 1, 0.43, 0, 1)
    end
    if dial and dial.branded then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextBold(true)
        local labels = gearLabels(dial)
        if dial.compact then
            local ink = brandedGearInk(dial)
            local gray = dial.secondary
            local center, step, badge = compactGearGeometry(dial)
            drawGearRail(dial, cx + 128 * dx, cy, dx, dy)
            drawDialSymbol(dial.gear, cx + 128 * dx, cy + center * dy, dx, dy, badge, SPEED_WHITE)
            drawBrandedGearLabel(labels, 3, "D", cx + 128 * dx, cy + center * dy, 20 * dy,
                ((dial.deutzFahr or dial.kubota or dial.jcb) and 19 or 22) * dx, ink)
            drawBrandedGearLabel(labels, 2, "N", cx + 128 * dx, cy + (center - step) * dy, 12 * dy, 22 * dx, gray)
            drawBrandedGearLabel(labels, 1, "R", cx + 128 * dx, cy + (center - 2 * step) * dy, 12 * dy, 22 * dx, gray)
        else
            drawBrandedGearLabel(labels, 3, "6", cx + 126 * dx, cy + (dial.gearStep - 5) * dy, 13 * dy, 22 * dx, JOHN_DEERE_GRAY)
            drawBrandedGearLabel(labels, 2, "5", cx + 126 * dx, cy - 5 * dy, 25 * dy, 22 * dx, JOHN_DEERE_YELLOW)
            drawBrandedGearLabel(labels, 1, "4", cx + 126 * dx, cy - (dial.gearStep + 5) * dy, 13 * dy, 22 * dx, JOHN_DEERE_GRAY)
        end
        setTextBold(false)
        setTextColor(1, 1, 1, 1)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        setTextAlignment(RenderText.ALIGN_LEFT)
    else
        local gearButton = dial and dial.gear or previewPart(hud, "gearBg")
        positionPart(gearButton, cx + 115 * dx, cy - 18 * dy, 26 * dx, 26 * dy)
        if not dial then gearButton:setColor(unpack(HUD.COLOR.ACTIVE)) end
        ADS_Hud.renderDashboardLayer(gearButton, true)
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextColor(unpack(trim))
        drawGearLabel(dial and gearLabels(dial), 2, "D", cx + 128 * dx, cy - 11 * dy, 12 * dy, 22 * dx, trim)
        setTextColor(1, 1, 1, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    if classic and not (dial and dial.branded) then
        if ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR then
            meter.adsFuelColumnX = cx + (158 + ADS_Hud.FUEL_READINGS_LAYOUT.offsetX) * dx
            meter.adsFuelColumnY, meter.adsFuelColumnHeight = baseY, 130 * dy
        end
    else
        -- Digital dashboards use the header positions to anchor the status display.
        hud:drawFuelReadings(meter, cx + 158 * dx, baseY, 130 * dy)
    end
end

function M.drawPreview(hud, meter, cx, cy)
    local vehicle = meter.vehicle
    local style = ADS_Config.getSpeedMeterIndex(vehicle.spec_AdvancedDamageSystem) or 0
    local electric = AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    local dx, dy = meter.speedBg.width / 232, meter.speedBg.height / 232
    local x, y = meter.speedBg:getPosition()
    local dial
    meter.adsBrandedCenterX, meter.adsBrandedCenterY = nil, nil
    if style > 0 and not electric then
        dial = getDial(hud, vehicle, style)
        layout(dial, meter, cx, cy)
        updateDialBacklight(dial, ADS_Hud.getIsDashboardBacklit(vehicle, false))
        setTankCutout(dial, cx + (dial.branded and 189 or 188) * dx, cy - 69 * dy, dx, dy)
    end
    if not dial then
        local native = prepareNativePreview(hud, vehicle, dx, dy)
        drawPreviewBacking(hud, meter, nil, x, y, dx, dy)
        native:drawSpeedMeter(cx, cy)
    else
        drawPreviewBacking(hud, meter, dial, x, y, dx, dy)
        drawTachometerFace(dial)
        local motor = vehicle.spec_motorized and vehicle.spec_motorized.motor
        local step = motor and motor.getMaxRpm and tachometerStep(motor) or 5
        local rpmUnit = g_i18n:getText("unit_rpmShort")
        drawTachometerLabels(dial, cx, cy, step, rpmUnit, -64 * dx, -50 * dy, 64 * dx, -50 * dy)
        local target, sampleSpeed = 0.58, PREVIEW_SPEED
        if dial.branded then meter.adsBrandedCenterX, meter.adsBrandedCenterY = cx, cy end
        if dial.compact then
            target, sampleSpeed = 0.65, 18
            drawCompactRpm(dial, 600 * step * target, rpmUnit)
        elseif dial.johnDeere then
            drawJohnDeereRpm(dial, 600 * step * 0.58)
        end
        if dial.branded then drawBrandedRules(dial, meter, cx, cy) end
        drawTachometerPointer(dial, meter, target, false)
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextBold(true)
        setTextColor(unpack(dial.tint or dial.backing.trim))
        local size, offset = speedGeometry(dial, dy)
        local speed = dial.font and fitPrintedSpeed(dial, sampleSpeed, cx, cy, size, offset)
        if speed then
            local ink = dial.kubota and SPEED_WHITE or (dial.deutzFahr or dial.jcb) and dial.backing.ink or dial.tint or dial.backing.trim
            drawPrintedLine(speed, ink, dial.kubota and dial.ticks.r or 1)
        else
            renderText(cx, cy + offset, size, tostring(math.floor(g_i18n:getSpeed(sampleSpeed) + 0.5)))
        end
        setTextColor(1, 1, 1, 1)
        setTextBold(false)
        setTextAlignment(RenderText.ALIGN_LEFT)
        drawPreviewRegisters(hud, meter, dial, cx, cy, dx, dy)
    end
    drawPreviewColumns(hud, meter, dial, cx, cy, dx, dy, electric)
end

-- Compatibility hooks need the same availability check, including the time
-- before a joining client receives its first distance reading.
function M.getDisplayedOdometerMeters(meter)
    local vehicle = meter.vehicle
    if meter.adsPreviewHud then
        return ADS_Config.HUD.SHOW_ODOMETER and PREVIEW_DISTANCE or nil
    elseif ADS_Config.HUD.SHOW_ODOMETER and vehicle and vehicle.spec_drivable and meter.speedBg
        and ADS_Main and ADS_Main.hud and not ADS_Utils.isHeadlessServer() and ADS_Hud.getIsSpeedMeterExtended(vehicle) then
        local dial = meter.adsVintageDial
        return ADS_VehicleState.getOdometerMeters(vehicle, dial and not dial.lcd)
    end
    return nil
end

local function drawSpeedMeter(meter, superFunc, cx, cy, ...)
    local dial = meter.adsVintageDial
    local vehicle = meter.vehicle
    local meters = M.getDisplayedOdometerMeters(meter)
    if not dial then
        if not meters then return superFunc(meter, cx, cy, ...) end
        local hud = meter.adsPreviewHud or ADS_Main.hud
        hud.stockRegisters = hud.stockRegisters or {stock = true, lcd = true, tft = true, hours = {}, tint = WHITE}
        dial = hud.stockRegisters
        dial.x, dial.y, dial.width, dial.height = cx, cy, meter.speedBg.width, meter.speedBg.height
    else
        layout(dial, meter, cx, cy)
        if dial.branded then meter.adsBrandedCenterX, meter.adsBrandedCenterY = cx, cy end
    end
    prepareDistance(dial, meters)
    if not dial.stock then
        drawTachometer(dial, meter, cx, cy)
        if dial.branded then drawBrandedRules(dial, meter, cx, cy)
        else drawAssistRule(meter, dial, cx, cy) end
    end

    -- Keep chained mod hooks and the native anchors. Only hide the speed
    -- text when the replacement has been fitted successfully.
    local speed
    local speedOff = dial.lcd and dial.lostPower
    local speedLimit, speedOffset = speedGeometry(dial, dial.height / 232)
    if dial.font and not dial.compact then speedLimit = math.min(meter.speedTextSize, speedLimit) end
    if dial.font and not speedOff and meter.speedTextSize > 0 and vehicle.getLastSpeed then
        local kmh = vehicle:getLastSpeed()
        if kmh and kmh >= 0 then
            setTextBold(true)
            speed = fitPrintedSpeed(dial, kmh, cx + (meter.speedTextOffsetX or 0), cy, speedLimit, speedOffset)
            setTextBold(false)
        end
    end
    local segment = meter.speedIndicatorBg
    local render = segment and segment.render
    local speedSize, speedY = meter.speedTextSize, meter.speedTextOffsetY
    local unitSize = meter.speedUnitTextSize
    local rpmSize, factorSize = meter.gaugeUnitTextSize, meter.gaugeFactorTextSize
    local hoursSize, cruiseSize, separator = meter.workingHoursTextSize, meter.cruiseControlTextSize, meter.seperatorWidth
    local hours = meter.vehicle.getOperatingTime and meter.workingHours
    local cruise = not dial.stock and meter.vehicle.getCruiseControlDisplayInfo and meter.cruiseControl
    dial.vehicle, dial.cruiseIcon = meter.vehicle, cruise
    dial.showHours, dial.setpoint = false, nil
    if hours then
        if dial.digital and not dial.branded and not dial.distance then layoutDigitalHours(dial, meter.vehicle) end
        useRegister(hours, dial)
        meter.workingHoursTextSize = 0
    end
    if cruise then
        useRegister(cruise, dial)
        meter.cruiseControlTextSize = 0
    end
    meter.seperatorWidth = 0
    if not dial.stock then
        segment.render = skipRender
        meter.speedTextSize = (speedOff or speed) and 0 or speedLimit
        meter.speedTextOffsetY = speedOffset
        meter.gaugeUnitTextSize, meter.gaugeFactorTextSize = 0, 0
    end
    meter.speedUnitTextSize = 0
    local ok, result = pcall(superFunc, meter, cx, cy, ...)
    if hours then restoreIcon(hours) end
    if cruise then restoreIcon(cruise) end
    dial.vehicle, dial.cruiseIcon = nil, nil
    meter.workingHoursTextSize, meter.cruiseControlTextSize, meter.seperatorWidth = hoursSize, cruiseSize, separator
    if not dial.stock then segment.render = render end
    meter.speedTextSize, meter.speedTextOffsetY = speedSize, speedY
    meter.speedUnitTextSize = unitSize
    meter.gaugeUnitTextSize, meter.gaugeFactorTextSize = rpmSize, factorSize
    if not ok then error(result) end
    if speed then
        local ink = dial.kubota and SPEED_WHITE or dial.sevenSegment and dial.tint or dial.compact and dial.backing.ink or SPEED_WHITE
        drawPrintedLine(speed, ink, dial.kubota and dial.ticks.r or 1)
    end
    drawRegisters(dial, meter, cx, cy)
    return result
end

if SpeedMeterDisplay.drawSpeedMeter then
    SpeedMeterDisplay.drawSpeedMeter = Utils.overwrittenFunction(SpeedMeterDisplay.drawSpeedMeter, drawSpeedMeter)
end

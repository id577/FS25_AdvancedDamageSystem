-- Starter load and compression modulate needle instruments and older lamps.
-- Where available the needle follows the same mean shaft speed as ignition.
-- Matrix and newer displays keep steady brightness while powered.
-- The visual crank ends at the cold catch cue or early in native STARTING.
-- The model dashboard takes precedence over the local HUD style. Both leave vehicle age unchanged.
-- Each model can independently inherit or override the dial and light strip.
-- The fitted lamp housing reserves space above the dial's gear range and fuel column.
-- Vehicle Setup uses private instruments and sample readings, without live HUD hooks or sounds.
-- Local console previews end when control passes to another vehicle or the player exits.
-- One local opacity controls the instrument panel, light strip and speedometer, including stock backgrounds.
-- ADS_SpeedMeter optionally supplies the central dial independently of the left instruments.
-- From 2016, each panel uses its own numerals for telemetry and consumption, even with a stock dial.
-- From 2011, arcs with four or more gauges show temperature and voltage units only in the captions.
-- Standard layouts centre the readings. Two- and three-gauge layouts keep their inline units.
-- Hour and distance drums follow partial tenths of time and travel. Only cruise uses a timed roll.
-- Mechanical speedometer registers start with four drums including tenths.
-- The separate service register keeps its five-drum face.
-- Its optional DEF gauge follows the live fuel slot for the current draw only.
-- Before 1995 the fuel block closes the unused consumption slot from the right.
-- The native HUD anchor, dial and gear positions stay fixed for other displays.
-- Through 1970 fuel and gear icons keep their slots during preheating and fan reversal.
-- Through 1970 the mechanical coolant thermometer works without power.
-- Oil gauges read local pressure. Red lamps and sounds follow the server's
-- low-pressure state, including on a late join before the first local reading.
-- Critical starvation flashes the lamp without repeating the activation sound.
-- The 1971–84 panels share 16 px warning symbols. Square light lenses give way
-- to round lenses on a smooth graphite plate in 1980. The 1985–89 rockers
-- sit on an uninterrupted curved plate. The 1990–94 LCD adds paired ribs
-- and a shared amber rim around the warning lights. The 1995–99 panel keeps
-- the amber rim and uses short trim above and below the light switches.
-- The 2000–05 switches sit in a dark recess with amber dividers on the warning strip.
-- The 2006–10 light strip uses silver end trim and a shared warning window.
-- Single rows through 2010 sit 4 px lower and use 16 px symbols.
-- Two-row layouts keep their original clearance.
-- The 1971–84 working-unit lamp is silent. The 1985–99 panels also monitor the
-- harvesting drive and sound one shared alert on critical transitions.
-- In 2000–05 both lamps join the self-test, sound on orange and red
-- transitions and flash red only when the mechanism stops.
-- Up to four lamps share one row. Five use 3+2 and six use 3+3 on every panel.
-- From 2006 the numerical oil pressure gauge and amber level lamp are independent.
-- The 1985–89 three-gauge face has printed striped captions. Four gauges use
-- smaller captions so the third one can follow the gearbox or sprayer symbol.
-- In 1990–94 three windows have captions below the bars. Four windows use
-- L and H beside each standalone symbol. Five-window panels stay unmarked.
-- Three-gauge LCDs stack icons above readings from 1995. The first passive
-- numeric panels have printed legends below the windows on three- and
-- four-gauge layouts. They follow the fitted instruments even without power.
-- Passive LCDs keep the oil symbol and scale together without digits. The amber bars sit
-- lower in their windows, while the 2006–10 colour panel has fixed bar recesses.
-- On 2006–10 harvesters the fourth window shows net t/h and
-- collection efficiency. Transmission warnings stay on the right, with
-- the harvesting drive. A stopped processor flashes in the throughput window.
-- Fuel glass and rectangular light switches replace the panel inside their sockets.
-- Keep moving pointers, live readings, warnings and light effects independent of the trim.
-- From 2011 the shared status window sits 4 px left and below the header centre.
-- The 2021+ light strip uses olive arc segments. Its idle status contour turns
-- to the current signal colour while a message is active.
-- The 2011-15 light arc sits in a recessed graphite strip. The status window
-- keeps the symbol in a fixed cell while the label fits the remaining width.
-- The 2016-20 TFT uses a blue-grey light strip and a fixed icon cell with
-- an olive accent. Both status lamps follow the selected warning and its blink phase.
-- The 2011-15 matrix panel uses pixel-aligned dot fonts. The selected strike
-- depends on screen height, HUD scale and available space in the instrument.
-- From 2011 load, pressure and flow keep one decimal at zero, even with the key off.
-- From 2011 loaders and forestry machines have separate pressure and delivery
-- gauges. The TFT adds a demand ring. From 2021 an equal ring around the
-- pressure icon shows the fraction of the pump's rated relief pressure.
-- Shared oil needs just one thermometer. Gearbox alerts still reach GENERAL.
-- From 2016, sensor, fuel and service readings share the same base sizes
-- and fit each value independently inside its available width.
-- From 2011, panels with coolant, voltage and optional oil pressure place icons above the readings.
-- From 2011 harvesters use rows four and seven for net crop and area rates.
-- From 2016 the ring shows collection efficiency. With the drive off, the last
-- row returns to hydraulic flow and pressure unless unloading takes priority.
-- From 2021 a loss warning adds the rounded percentage beside net throughput.
-- Hopper transfer temporarily replaces area with measured discharge. Tip and
-- module cycles use a symbol. Displaced mechanical alarms remain in GENERAL.
-- Matrix fields retain their glyph layout. Digital readings reuse scratch storage
-- but still sample, animate and draw every visible frame.
-- From 2021 both speedometers share the compact status frame and unboxed service and fuel readings.
-- From 2016 the service counter uses the selected panel's numerals with the original warning colours.
-- The digital tachometer sweeps only after a successful start. Lamps and side gauges test at ignition.
-- Its light strip repeats the upper and lower rules of the main panel.
-- The service bezel is drawn behind the register, including under the optional tachometer needle.
-- Early combustion vehicles use damped needles on ivory faces through 1959
-- and black sector dials in 1960-70. Printed marks precede the coloured
-- bands of 1971. Round bezels and sparse scales distinguish 1980-84.
-- Self-propelled sprayers show line pressure beside engine
-- oil pressure on 1950-89 panels. The nozzle lights green when switched on
-- in 1980-89. In 1985 the needle becomes a ten-segment bar. In 1990-99
-- one central LCD pairs spray flow with pressure (numeric from 1995).
-- Pressure and flow have separate windows from 2000, recessed through 2005.
-- From 2006 the nozzle lights green when the sprayer is switched on.
-- Work oil replaces gearbox temperature. In 1995-2010 the engine oil switch
-- moves to the warning strip in place of a separate gauge. The transmission
-- retains its own warning lamp and overheat buzzer where fitted.
-- From 2011 the two spray readings occupy the oil and transmission cells.
-- The shared status panel retains OIL and reports gearbox faults via GENERAL.
-- On sprayers without an ECU the first load cell instead carries the
-- period's engine oil pressure gauge from 1995. Warning lamps stay independent.
-- Without work hydraulics the 2011+ arc has five cells. Spray flow keeps
-- the fourth cell even on manual machines without a gearbox thermometer.
-- From 2016 the spray flow or harvest efficiency ring matches the hydraulic
-- ring in diameter. Flow readings retain tenths below 10 in the selected unit.
-- On either speedometer, the early light strip pairs a shared amber
-- turn lamp with a blue high-beam lamp. The
-- chrome 1960-70 housing adds a green low-beam lamp between them.
-- Both 1971-84 housings use recessed symbols with separate turn arrows.
-- From 1971 road panels omit the filter lamp. Cars also omit the
-- gearbox lamp and thermometer. From 1990 two lamps use the outer sockets of the period bezel.
-- The 1985-2010 light strips keep four road lights on cars and add equipped
-- work lights and beacons on trucks.
-- In 1995-2010 the same signals light up in recessed windows matched to each LCD.
-- From 2011 road panels keep the tractor trim and fit both arcs to the
-- equipment, including front and rear work lights and beacons on trucks.
-- Trucks, including timber trucks, show engine load only with electronic engine control.
-- On tractors and harvesters without an ECU, numeric LCDs and later dashboards
-- close up the load row. Harvest work readings keep their own instrument slots.
-- From 2011 the rows of tractors, harvesters and other self-propelled machines
-- follow the fitted engine, transmission and hydraulic instruments. A pending sample keeps its place through shutdown and startup.
-- Cars and pickups show coolant and voltage, with oil and engine alerts in
-- the status window. Both road categories omit consumption per hectare.
-- All turn indicators follow the exterior bulbs, including vehicles without a click sound.
-- Sprayer and loader panels share the trim of their selected dashboard era.
-- The 1960-84 loader cluster has five round dials. The pump gauge uses a
-- printed bar scale with a red relief mark until 1970. In 1971-84 its
-- coloured track turns amber at 85% and red at 95% of nominal relief.
-- The 1960-84 loader panel measures separate or shared hydraulic oil.
-- From 1971 its coloured scale and silent warning symbol follow that circuit,
-- independently of the transmission lamp. Other equipped panels show gearbox heat from 1980.
-- The 1985-89 cluster uses inset bars with printed ranges and a one-shot buzzer
-- for critical temperatures, low oil pressure or undervoltage. Loaders show
-- pump pressure on a silent ten-segment bar below the work oil thermometer.
-- Gearbox heat sounds a separate warning only with separate oil circuits.
-- The 1990-94 passive LCD retains both hydraulic windows and switches their
-- palette with the lights. Oil heat warnings use the thermometer symbol
-- and a single piezo tone at critical heat. Pump pressure stays silent.
-- The 1995-99 LCD adds outline pictograms, integrated digits and instantaneous
-- consumption beside the fuel gauge. Loaders and forestry machines pair hydraulic or shared oil
-- temperature with pump pressure. Only an ECU adds the sixth window for load.
-- Critical alarms progress from a buzzer to single and double tones.
-- With battery power and the key off, 1995-2010 instruments retain faint
-- inactive segments. From 1995 the panel's own double tone confirms a
-- successful start after the self-test. Cars and pickups keep the visual
-- preheat and start checks without chimes. On all 1985-99 panels the starter
-- voltage dip remains visible but silent until recovery or the start gate expires.
-- The 1995-99 double tone waits for recovery so it cannot mask a voltage alarm.
-- The 2000-05 amber LCD retains five recessed windows on loaders and forestry
-- machines with work hydraulics, plus engine load with an ECU. Its segmented
-- symbols share the live gauge and register tints. Headlights dim the display.
-- Engine oil pressure appears in bar or psi alongside the existing scale.
-- The trip computer adds average consumption.
-- Loaders pair the work oil thermometer with pump outlet pressure. The
-- oil symbol flashes at warning temperature and stays red at critical heat.
-- Cars and pickups keep the three windows for coolant, oil pressure and voltage.
-- Simultaneous alerts share one tone sequence: one warning or three critical pulses.
-- Cars retain three windows on the 2006-10 colour LCD, including oil pressure.
-- Solid pictograms share the original gauge, warning and backlight colours.
-- Loaders and forestry machines end the colour LCD with work oil temperature
-- and pump pressure. Only a separate, instrumented gearbox adds a second
-- oil thermometer. Engine load requires an ECU on every panel and vehicle type.
-- Other vehicles use modern gauge order, optional hydraulic
-- temperature and a separate oil warning in the right lamp bank. A piezo
-- beep signals a warning, and a long-short-short buzz takes priority for faults.
-- The 2011-15 matrix cluster uses dot masks for gauges and status symbols.
-- Printed captions and the external light strip keep their own artwork.
-- Seven shaded sectors share modern alert logic, with pressure shown
-- without a ring and a two-line fuel computer. The low
-- warning tone doubles at startup. A three-pulse buzzer takes priority.
-- The matrix and TFT tachometers paint the pointer after the service readout.
-- From 2021 the digital arc follows the same startup check as the gauge rings.
-- Inactive instrument icons use 42% opacity across vehicle classes. The
-- status window keeps its own dim phase for flashing warnings.
-- Digital readouts and the GENERAL window share the existing background.
-- Branded instruments, light strip and dial follow independent style selections.
-- The strip centres the brand shield between two banks and combines both work lights.
-- Fendt uses mini arcs, stacked units and a lower service row. CLAAS uses slanted segments.
-- Case IH and Deutz-Fahr use stepped bars, JCB uses diagonal segments. New Holland and Kubota use smooth bars with a white marker.
-- Massey Ferguson and Valtra use white segmented bars. On profiles with a flow icon the demand
-- tick shares the scale with delivery, leaving the pictogram visible under load.
-- The 2016-20 TFT uses segmented warning strips, native text, a short electronic
-- warning and a low three-pulse buzzer. The ring tracks flow versus demand.
-- Pressure controls its own strip even where it shares the flow cell.
-- ROTATE_DASHBOARD_ARCS selects the same strip style for gauges and lights
-- across vehicle classes. Road panels cut the strips at the fitted rows.
-- Modern gauge arcs use a glow mask matching the number of fitted instruments.
-- Sensor order, alert colours, glow and status windows stay with each panel.
-- The digital panels share the gearbox thermometer with the analog gauges.
-- From 2011 SERVICE uses a wrench; the warning triangle is reserved for GENERAL.
-- From 1971 a row of independent lamps takes the place of the native headers.
-- The analog air lamp and digital AIR FILTER status share one load-dependent threshold.
-- Only the digital warning uses the standard activation tone.
-- At overdue service a red shutter appears behind the mechanical h.
-- On 1990-2010 LCDs the SERVICE legend replaces the full interval bar.
-- On digital panels with power but no ignition, show dim temperatures, bus voltage and service
-- hours. A supply cut blanks electronic readouts and leaves mechanical instruments intact.
-- One self-test per ignition or supply cycle. Running faults take precedence over test lights.
-- A dash means a fitted sensor awaits a sample. Absent instruments close up their row.
-- Only the loader family still marks them with dots on the fixed 2011+ grid.
-- With the key off, powered digital panels keep a dim GENERAL header unless preheating takes priority.
-- The engine cell pairs measured load with the driver's pedal setting.
-- The separate adjustment bar remains available even without a load display.
-- Local units apply only to the numbers and captions. The flow ring,
-- warnings and the rolling fuel average keep their native scale.
-- Vehicle top-ups use the inspection dipstick, level status and matching frame accent.
-- Dispensing guns keep the latch state beside the title and bound controls below the gauges.
-- On foot, a compact supply card follows the held item above the native information boxes.
-- The bottom action card uses the winning game context and its live input bindings.
-- Trolley and station actions retain their driver priority and show fluid and volume.
-- Actions and targets keep their localized case. Restrictions stay above the card.
-- Tethered guns yield the card to the two transfer gauges, including their short hold.
-- Dispensing tools warn about low reserves. Suction hoses warn when the receiver fills.
-- ADS warnings share a steady frame below the reticle. Repeats extend the same row.
-- Timed feedback leaves tutorials open. Its frame clears the current wheel, captions,
-- work panels and native warnings using the bounds drawn in this pass.
-- Farm events have two slots below native notifications and their own waiting queue.
-- Both slots clear the visible damage and fuel panels from Enhanced Vehicle.
-- Graphite notifications use a shared information symbol for tutorials and distinct
-- warning and cancellation cues. Hints clear the visible vehicle name, work and
-- supply panels, then ease back with their confirmation button and input glyph.
-- The pedal limit stays beside the speedometer and fades during its final 250 ms.
ADS_Hud = {}
ADS_Hud.modDirectory = g_currentModDirectory
local ADS_Hud_mt = Class(ADS_Hud, HUDDisplay)

ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE = 64
ADS_Hud.ROUNDED_PANEL_CORNER_SIZE = 5
ADS_Hud.ROUNDED_PANEL_UV = {
    topLeft     = {  0,  0,  5,  5 },
    top         = {  5,  0, 54,  5 },
    topRight    = { 59,  0,  5,  5 },
    left        = {  0,  5,  5, 54 },
    center      = {  5,  5, 54, 54 },
    right       = { 59,  5,  5, 54 },
    bottomLeft  = {  0, 59,  5,  5 },
    bottom      = {  5, 59, 54,  5 },
    bottomRight = { 59, 59,  5,  5 }
}
ADS_Hud.COLOR_GAME_GREEN = {0.529, 0.706, 0, 1}
ADS_Hud.COLOR_HINT_WARNING = {1, 0.5, 0, 1}
ADS_Hud.TOOL_WARNING_COLOR = {1, 0.52, 0.14, 1}
ADS_Hud.TOOL_WARNING_ICON = "images/icons/workshop/workshop_status_attention.dds"
ADS_Hud.NOTIFICATION_GAMEPAD_CLOSE_BUTTON = 1

-- Panel extension left of the vanilla speedometer gauge, in vanilla HUD pixels
-- relative to the gauge centre: a band concentric with the green gauge ring
-- with a thin arc at an equal distance from the ring. The geometry is baked
-- into the texture by tools/generate_speedmeter_extension.py; keep
-- outerRadius and halfHeight in sync with it. The panel is an alpha mask;
-- the segmented arc also carries a baked bevel, tinted by its lamp colour.
ADS_Hud.SPEEDMETER_EXTENSION = {
    texture = "images/textures/ui/speedMeterExtension.dds",
    -- Same masks with the arc as thicker segments (same inner edge, growing
    -- outward), one per cell, split by gaps at the separator heights.
    -- Visual trial: false restores the continuous arc.
    segmentedLine = true,
    segmentedTexture = "images/textures/ui/speedMeterExtensionSegmented.dds",
    arcVariantsTexture = "images/textures/ui/dashboardArcVariants.dds",
    arcVariantsSize = {512, 512},
    -- Fixed seven-row masks and continuous counterparts for custom row counts.
    -- The fixed bevel is part of the segmented speedometer texture.
    arcStrips = {
        solid  = {fixedU = 128, roadU = 224, fieldU = 640, gap = 1.6},
        blocks = {fixedU = 0,   roadU = 320, fieldU = 768, gap = 1.4},
        bevel  = {              roadU = 416, fieldU = 896, gap = 3.1}
    },
    -- Transparent light/shadow only, drawn over the vanilla background but
    -- under its scale. Both halves of the relief share the same tint.
    depthTexture = "images/textures/ui/dashboardDepth.dds",
    depthRight = 128,
    -- Segmented arc only: each segment takes its cell's lamp colour. A lit
    -- segment also casts a glow into its cell and a soft halo behind its icon.
    -- The eighth layout uses a separate strip, loaded only on a full loader panel.
    glowTexture = "images/textures/ui/dashboardGlow.dds",
    glowTextureSize = {512, 512},
    loaderGlowTexture = "images/textures/ui/loaderDashboardGlow.dds",
    loaderGlowSize = {128, 512},
    glowStripWidth = 72,
    haloTexture = "images/textures/ui/dashboardHalo.dds",
    glowAlpha = 0.35,
    haloSize = 30,
    haloAlpha = 0.3,
    textureSize = {512, 512},
    panelUVs = {0, 0, 256, 512},
    lineUVs = {256, 0, 256, 512},
    outerRadius = 188,
    halfHeight = 116,
    lineRadius = 179,       -- grey arc baked into the texture
    gaugeRadius = 117,      -- edge of the vanilla gauge disc and its fill
    -- Matches the lighter vanilla panel fill around the gauge disc.
    panelColor = {0, 0, 0, 0.58},
    lineColor = {0.38, 0.38, 0.38, 0.85}
}

-- Up to eight instrument cells follow the existing arc and separators.
-- Compact layouts use the full width under each icon.
-- Matrix glyphs have a fixed height. Digital panels can pair flow with pressure.
-- Dimensions are vanilla HUD pixels, independent of screen aspect and scale.
ADS_Hud.DASHBOARD_ARC = {
    previewAlpha = 0.70,
    unavailableAlpha = 0.20,
    iconSize = 20,
    iconGlyphSize = 18,
    -- Visible alpha bounds in a common 72 px square, {x, y, w, h}.
    -- Size and align the artwork, not its uneven transparent margins.
    iconBounds = {
        engine = {2.25, 10.125, 67.5, 50.625}, coolant = {8, 10, 56, 53},
        transmission = {4.5, 4.5, 63, 63}, battery = {7, 14, 58, 39},
        hydraulicTemperature = {2.25, 5.625, 67.5, 60.75}, hydraulicFlow = {7, 7, 60, 59},
        hydraulicPressure = {7, 7, 59, 59}, oilPressure = {0, 7, 72, 58}
    },
    ringIconSize = 9,       -- fits inside the thicker ring stroke
    pressureIconSize = 12,  -- leaves two pixels clear of the 22 px ring
    ringSize = 18,
    -- The ring shows demand in local units, with a tick at the same value.
    ringSizes = {hydraulicFlow = 22},
    withoutIcon = {hydraulicFlow = true},
    demandTextSize = 7,
    demandTextColor = {1, 1, 1, 0.9},
    demandTickColor = {1, 1, 1, 1},
    demandTickSize = 1.5,   -- square dot size along the radial tick
    demandTickLength = 5.4, -- centred on the ring stroke, slightly longer than it
    -- Flow fill: green while the pump covers the demand, orange when the
    -- demand exceeds the delivered flow (same 2% margin as the simulation).
    flowColors = {covered = {0.65, 0.90, 0, 1}, short = {1, 0.55, 0, 1}, overMax = {1, 0, 0, 1}},
    flowShortRatio = 0.98,
    -- Display-only smoothing of flow, demand and pressure (first-order lag).
    -- Simulation, warnings and synchronized values keep the raw readings.
    readingSmoothingTauMs = 500,
    textGap = 6,
    textSize = 10.5,
    matrixTextSize = 9,
    captionSize = 7.5,
    -- Linear RGB for the cream lettering on both white-mask LCD atlases.
    printedLegendColor = {0.58, 0.55, 0.41},
    -- Each printed row includes both rules. The combined pressure/flow window uses SPRAY.
    numericLegendRows = {coolant = 0, oil = 1, battery = 2, engine = 3, transmission = 4, sprayPressure = 5},
    -- Three recessed windows follow the dial at the height of each element.
    stackedLcd = {
        numeric = {
            iconX = {-138, -152, -134.5}, iconRise = 11.3, pitch = 67,
            valueX = {-138, -152, -135.2}, valueY = -4.4, unitGap = 1.5
        },
        amber = {
            iconX = {-130, -151.7, -135}, iconRise = 14,
            valueX = {-135, -151.7, -130}, valueY = -4.5, unitGap = 2.2, barDrop = 19
        },
        color = {
            iconX = {-132, -151.7, -134}, iconRise = 21,
            valueX = {-135, -151.7, -131}, valueY = 2.7, unitGap = 1.5, barDrop = 10
        }
    },
    -- Each pair follows the gap between its symbol and the speedometer rim.
    -- The end rows need extra room for the pedal limit and the flow unit.
    modernFull = {
        centerX = {-104.7, -121.4, -132.3, -135.6, -132.3, -121.4, -100.5},
        textSize = 13, fractionSize = 12.5, valueRise = 4.05, captionDrop = 6.45
    },
    stackedReadings = {
        -- Both matrix layouts use the 21 px symbols. Allow full-width 234°F at 1080p.
        matrixIconSize = 21, matrixWidth = 47,
        [2] = {
            centerX = {-137.5, -137.5}, width = 47, iconGlyphSize = 22,
            iconRise = 15, valueDrop = 7, captionDrop = 21,
            textSize = 15, unitSize = 10.8, unitGap = 1
        },
        [3] = {
            -- Follow the curved band. The wide, shallow oil can needs a little more width.
            centerX = {-128, -149, -127}, width = 44, iconGlyphSize = 20, oilGlyphSize = 22,
            iconRise = 14, valueDrop = 5.5, captionDrop = 19,
            textSize = 14, unitSize = 10, unitGap = 1
        }
    },
    captionGap = 1,
    captionRightInset = 2,
    verticalInset = 6,
    captionColor = {1, 1, 1, 0.35},
    -- Instrument captions deliberately stay in English in every game language.
    captionTexts = {
        engine = "load", coolant = "celsius",
        transmission = "celsius", battery = "volts",
        hydraulicTemperature = "celsius",
        hydraulicPressure = "bars"
    },
    cellInset = 3,
    inactiveColor = {1, 1, 1, 0.42},
    order = {"engine", "coolant", "oilPressure", "transmission", "battery", "hydraulicTemperature", "hydraulicFlow"},
    matrixOrder = {"engine", "coolant", "oilPressure", "transmission", "battery", "hydraulicTemperature", "hydraulicPressure"},
    matrixGreen = {0.33, 0.45, 0.035, 0.90},
    matrixIcon = {0.72, 0.72, 0.69, 0.94},
    matrixWhite = {1, 0.97, 0.87, 1},
    digitalWhite = {0.91, 0.96, 1, 1},
    withReading = {engine = true, coolant = true, oilPressure = true, transmission = true, battery = true,
        hydraulicTemperature = true, hydraulicFlow = true, hydraulicPressure = true},
    withRing = {hydraulicFlow = true},
    flowUnitColor = {0.85, 0.85, 0.82, 1},
    pressureCaptionColor = {0.80, 0.80, 0.78, 1},
    ringTrackColor = {1, 1, 1, 0.18},
    startupSweepDuration = 3500 / 1.5,
    -- Stronger fill colours for the small flow ring, independent of
    -- warning-lamp colours and the text's existing warning rules.
    ringColors = {
        normal = {0.65, 0.90, 0, 1},
        warning = {1, 0.55, 0, 1},
        critical = {1, 0, 0, 1}
    },
    -- Pressure reaches the relief limit independently of the flow deficit.
    sectionCriticalColor = {1, 0, 0, 1},
    emptySlotDotSize = 4,
    emptySlotDotColor = {1, 1, 1, 0.3},
    -- Band separators stop short of the grey arc and of the gauge disc.
    separatorInset = 5,
    separatorTexture = "images/textures/ui/dashboardSeparator.dds",
    separatorOuterRadius = 178.35, -- SEGMENT_INNER in the texture generator
    separatorInnerRadius = 122, -- outer fade of the dial gradient in the generator
    separatorGradientGap = 1,
    separatorHeight = 6,
    separatorBelow = 4,
    -- Small suffix beside the pedal reading or the delivered flow.
    maxTextSize = 7.5,
    pedalTextColor = {1, 1, 1, 0.75},
    minMaxTextSize = 5.5,
    maxTextColor = {1, 1, 1, 0.5}
}

ADS_Hud.DASHBOARD_ARC.slotOf = {}
for slotIndex, indicatorId in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
    ADS_Hud.DASHBOARD_ARC.slotOf[indicatorId] = slotIndex
end

-- Baked ring frames (frame 0 is the full track); drawing a ring takes at most
-- two overlays, with no per-frame polygon generation. Keep this geometry in
-- sync with tools/generate_dashboard_rings.py. Radii and stroke are tile px.
-- Wide transparent padding keeps neighbouring frames out of the mip levels.
ADS_Hud.DASHBOARD_RING = {texture = "images/icons/hud/ads_dashboardRings.dds", textureSize = {512, 512},
    x = 0, y = 0, tileSize = 64, columns = 8, steps = 48,
    bounds = {11, 11, 42, 42}, outerRadius = 21, strokeWidth = 5.4}

-- One horizontal status panel replaces the gear, consumption and fuel header
-- icons. Standard lamp labels remain English. Priority is by indication,
-- independent of severity; hidden lamps still update their sounds/blinking.
ADS_Hud.DASHBOARD_STATUS = {
    texture = "images/textures/ui/dashboardStatusFill.dds",
    borderTexture = "images/textures/ui/dashboardStatusBorder.dds",
    glowTexture = "images/textures/ui/dashboardStatusGlow.dds",
    glowAlpha = 0.35,
    height = 27,
    offsetY = 5,
    iconSize = 18,
    padding = 7,
    gap = 6,
    textSize = 11,
    matrix = {width = 89, height = 23, iconSize = 15, padding = 10, gap = 5, rightPadding = 4, textSize = 9},
    displayShift = 4,
    idleContour = {0.38, 0.56, 0.012, 1},
    framed = {width = 101, height = 27, padding = 8, gap = 7, rightPadding = 5, textSize = 11},
    digital = {width = 92, height = 23, padding = 5, gap = 4, textSize = 12, textLift = 1},
    fallbackWidth = 90,
    inactiveColor = {0.60, 0.60, 0.60, 1},
    blinkOffColor = {1, 1, 1, 0.18},
    labels = {fanReversal = "FAN REVERSE", oil = "OIL", brakes = "BRAKES", warning = "GENERAL",
        air = "AIR FILTER", service = "SERVICE"},
    priorities = {preheat = 7, fanReversal = 6, oil = 5, brakes = 4, warning = 3, air = 2, service = 1}
}

-- Heating pulses in a yellowish amber. The warm-engine flash is a saturated
-- orange, distinct from it, from the green READY and from the red fault lamps.
local PREHEAT_LAMP = {
    color = {1, 0.65, 0.16, 1},
    dimColor = {1, 0.65, 0.16, 0.3},
    notNeededColor = {1, 0.2, 0, 1},
    labels = {preheat = "ads_hud_preheating", preheatReady = "ads_hud_preheat_ready",
        preheatNotNeeded = "ads_hud_preheat_not_needed"}
}

local function isLightTypeActive(vehicle, lightType)
    return bit32.band(vehicle.spec_lights.lightsTypesMask or 0, 2 ^ lightType) ~= 0
end

local function isTurnLightActive(vehicle, hud, turnLightState)
    local state = vehicle.spec_lights.turnLightState
    if state ~= turnLightState and state ~= Lights.TURNLIGHT_HAZARD then
        return false
    end
    return hud.turnLightPhaseOn
end

-- From 2011 the second band is a copy of the instrument arc shifted left by `shift` pixels
-- and cut to the part the arc does not cover (baked into the texture by
-- subtracting the shifted arc mask). It uses the same seven-row grid as the
-- instrument arc, one light symbol per row; the symbols are drawn in the strip
-- between both arcs. The textures are white masks tinted per state.
ADS_Hud.LIGHT_SYMBOLS = {
    shift = 48,
    ivoryTexture = "images/textures/ui/ivoryLights.dds",
    sectorTexture = "images/textures/ui/sectorLights.dds",
    squareTexture = "images/textures/ui/squareLights.dds",
    arrowTexture = "images/textures/ui/arrowLights.dds",
    rockerTexture = "images/textures/ui/rockerLights.dds",
    displayTexture = "images/textures/ui/displayLights.dds",
    texture = "images/textures/ui/lightExtension.dds",
    textureSize = {512, 512},
    panelUVs = {0, 8, 136, 316},
    framedPanelUVs = {140, 8, 180, 418},
    matrixPanelUVs = {328, 8, 180, 418},
    panelWidth = 100,
    iconSize = 18,
    haloSize = 36,
    haloAlpha = 0.52,
    inactiveColor = {0.57, 0.57, 0.55, 1},
    inactiveSegment = {0.39, 0.41, 0.24, 0.88},
    modernSegment = {0.25, 0.33, 0.06, 0.94},
    order = {
        {
            name = "blink_left",
            color = {0.40, 0.94, 0.34, 1},
            isActive = function(vehicle, hud)
                return isTurnLightActive(vehicle, hud, Lights.TURNLIGHT_LEFT)
            end
        },
        {
            name = "low",
            color = {0.40, 0.94, 0.34, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_DEFAULT)
                    and not isLightTypeActive(vehicle, Lights.LIGHT_TYPE_HIGHBEAM)
            end
        },
        {
            name = "high",
            color = {0.27, 0.62, 1, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_HIGHBEAM)
            end
        },
        {
            name = "work_front",
            color = {0.40, 0.94, 0.34, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_WORK_FRONT)
            end
        },
        {
            name = "work_back",
            color = {0.40, 0.94, 0.34, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_WORK_BACK)
            end
        },
        {
            name = "beacon",
            color = {1, 0.68, 0.13, 1},
            isActive = function(vehicle)
                return vehicle.spec_lights.beaconLightsActive == true
            end
        },
        {
            name = "blink_right",
            color = {0.40, 0.94, 0.34, 1},
            isActive = function(vehicle, hud)
                return isTurnLightActive(vehicle, hud, Lights.TURNLIGHT_RIGHT)
            end
        }
    }
}
assert(#ADS_Hud.LIGHT_SYMBOLS.order == #ADS_Hud.DASHBOARD_ARC.order)

-- The inline interval and bar keep the same layout while SERVICE is active.
-- All coordinates stay above the speed readout (gauge-centre pixels).
ADS_Hud.SERVICE_INTERVAL_READOUT = {
    textY = 35,
    elapsedTextSize = 13.3,
    intervalTextSize = 7.7,
    width = 46.2,
    barY = 27,
    barHeight = 2.5,
    secondaryColor = {1, 1, 1, 0.7},
    trackColor = {1, 1, 1, 0.18}
}

-- From 1995 one to three readouts replace the vanilla repair column, centred beside
-- the neighbouring fuel bar with equal, compact gaps around the separators.
-- Sizes are native HUD pixels; fuel and DEF keep their vanilla positions.
ADS_Hud.FUEL_READINGS_LAYOUT = {
    offsetX = 6,
    frameWidth = 34,
    width = 26,
    labelSize = 7,
    valueSize = 13,
    matrixValueSize = 9,
    unitSize = 6.5,
    textGap = 3,
    -- Vanilla's rotated three-part bar has 6 px end caps and a 130 px total
    -- length. Its live middle length follows HUD scale and bar extensions.
    barEndSize = 6,
    fallbackBarHeight = 130,
    separatorWidth = 18,
    separatorHeight = 1.5,
    secondaryColor = {1, 1, 1, 0.5},
    separatorColor = ADS_Hud.COLOR_GAME_GREEN
}

function ADS_Hud.getIndicatorHasReading(indicatorId)
    return ADS_Hud.DASHBOARD_ARC.withReading[indicatorId] == true
end

-- A lamp or gauge is fitted to machines built after its introduction year.
-- An unknown production year (no store or catalog year) does not hide it:
-- the profile's fallback year is a placeholder, not evidence.
function ADS_Hud.getIsIndicatorFitted(indicator, spec, vehicle)
    return (ADS_Config.getDashboardIndex(spec) == 1 and spec.isYearKnown == false) or indicator.year < ADS_Config.getDashboardYear(spec, vehicle)
end

-- Retained for callers of the previous layout. Instrument icons now always
-- stay beside their readings, including while their warning lamp is unlit.
function ADS_Hud.getIndicatorShowsCompactReading(indicatorId, isReadingVisible, isLampLit)
    return false
end

-- One grid owns all eight rules, including the top and bottom boundaries.
local function getDashboardSeparatorY(lineIndex, rows)
    local halfHeight = ADS_Hud.SPEEDMETER_EXTENSION.halfHeight - ADS_Hud.DASHBOARD_ARC.verticalInset
    return halfHeight - lineIndex * halfHeight * 2 / (rows or #ADS_Hud.DASHBOARD_ARC.order)
end

-- Left end of a rule, short of the arc's inner edge.
local function getDashboardSeparatorLeftX(y)
    return -math.sqrt(math.max(ADS_Hud.SPEEDMETER_EXTENSION.lineRadius ^ 2 - y ^ 2, 0))
        + ADS_Hud.DASHBOARD_ARC.separatorInset
end

local function getDashboardSeparatorBounds(y, rows)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local arc = ADS_Hud.DASHBOARD_ARC
    local bandHeight = (extension.halfHeight - arc.verticalInset) * 2 / (rows or #arc.order)
    local bodyHeight = math.max(arc.iconGlyphSize, arc.textSize)
    local captionTopOffset = (bandHeight - bodyHeight - arc.captionGap + arc.captionSize) * 0.5
    -- Keep a caption above the rule clear of the gauge as it curves inward.
    -- Apply the same clearance above and below the centre for balanced edges.
    local innerY = math.max(math.abs(y) - captionTopOffset, 0)
    local leftX = getDashboardSeparatorLeftX(y)
    local rightX = -math.sqrt(math.max(extension.gaugeRadius ^ 2 - innerY ^ 2, 0)) - arc.separatorInset
    local adjacentY = math.abs(getDashboardSeparatorY(1, rows))
    if math.abs(y) > adjacentY then
        -- Cap the outer rules to their adjacent interior rule's length,
        -- keeping their left ends inside the curved panel boundary.
        local adjacentInnerY = math.max(adjacentY - captionTopOffset, 0)
        local adjacentWidth = -math.sqrt(math.max(extension.gaugeRadius ^ 2 - adjacentInnerY ^ 2, 0))
            - arc.separatorInset - getDashboardSeparatorLeftX(adjacentY)
        rightX = math.min(rightX, leftX + adjacentWidth)
    end
    return leftX, rightX
end

-- Visual rules reach towards the gradient independently of the caption's
-- reserved space. Keep a gap from its outer fade, including the short outer
-- rules, without moving instrument values or captions.
local function getDashboardSeparatorDrawRightX(lineY)
    local arc = ADS_Hud.DASHBOARD_ARC
    -- Reserve clearance for the full shadow quad, not just its centre.
    local extent = math.max(arc.separatorBelow, arc.separatorHeight - arc.separatorBelow)
    local innerY = math.max(math.abs(lineY) - extent, 0)
    return -math.sqrt(math.max(arc.separatorInnerRadius ^ 2 - innerY ^ 2, 0))
        - arc.separatorGradientGap
end

local function getDashboardSeparatorDrawLeftX(y)
    return -math.sqrt(math.max(ADS_Hud.DASHBOARD_ARC.separatorOuterRadius ^ 2 - y ^ 2, 0))
end

local function getDashboardSeparatorDrawBounds(y, rows)
    local leftX = getDashboardSeparatorDrawLeftX(y)
    local rightX = getDashboardSeparatorDrawRightX(y)
    local adjacentY = math.abs(getDashboardSeparatorY(1, rows))
    if math.abs(y) > adjacentY then
        rightX = math.min(rightX, leftX + getDashboardSeparatorDrawRightX(adjacentY) - getDashboardSeparatorDrawLeftX(adjacentY))
    end
    return leftX, rightX
end

-- Texture rows of one cell's band in the extension-sized masks
-- ({x, y, width, height}, y from the top), cut at its two separators.
local function getDashboardBandUVs(slotIndex, offsetX, textureHeight, rows, width)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local toRow = textureHeight / (extension.halfHeight * 2)
    local topRow = (extension.halfHeight - getDashboardSeparatorY(slotIndex - 1, rows)) * toRow
    local bottomRow = (extension.halfHeight - getDashboardSeparatorY(slotIndex, rows)) * toRow
    return {offsetX, topRow, width or 256, bottomRow - topRow}
end

-- The vertical fade must end at this layout's separators. All arc masks
-- share the same height, so use the segment's exact crop, including its gap.
local function setDashboardGlowUVs(glow, rows, bandUVs)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local width = extension.glowStripWidth
    local x = rows == 8 and 0 or (rows - 1) * width
    glow:setUVs(GuiUtils.getUVs({x, bandUVs[2], width, bandUVs[4]},
        rows == 8 and extension.loaderGlowSize or extension.glowTextureSize))
end

local function getDashboardArcStrip(matrix, modern)
    local strips = ADS_Hud.SPEEDMETER_EXTENSION.arcStrips
    if ADS_Config.HUD.ROTATE_DASHBOARD_ARCS then
        return matrix and strips.blocks or modern and strips.solid or strips.bevel
    end
    return matrix and strips.solid or modern and strips.bevel or strips.blocks
end

-- Select the seven-section warning mask once at overlay creation.
local function newDashboardArcCell(hud, index, clusterTexture, matrix)
    local extension, arc = ADS_Hud.SPEEDMETER_EXTENSION, ADS_Hud.DASHBOARD_ARC
    local rows = matrix and #arc.matrixOrder or #arc.order
    local texture = clusterTexture or hud.modDirectory .. extension.segmentedTexture
    local size, u = extension.textureSize, extension.lineUVs[1]
    local width = clusterTexture and 96 or 256
    local idleColor = clusterTexture and arc.matrixGreen or extension.lineColor
    if ADS_Config.HUD.ROTATE_DASHBOARD_ARCS then
        local strip = getDashboardArcStrip(matrix, not clusterTexture)
        if not strip.fixedU then
            -- 2016-20 takes the modern bevel but keeps the green idle tint.
            texture = hud.modDirectory .. extension.segmentedTexture
        else
            -- 2011-15 takes TFT blocks, 2021+ takes the solid matrix strips.
            texture, size = hud.modDirectory .. extension.arcVariantsTexture, extension.arcVariantsSize
            u, width, idleColor = strip.fixedU, 96, arc.matrixGreen
        end
    end
    local segment = Overlay.new(texture, 0, 0, 0, 0)
    local uv = getDashboardBandUVs(index, u, size[2], rows, width)
    local cell = {segment = segment, widthScale = width / 256, idleColor = idleColor}
    if not clusterTexture and extension.segmentedLine then
        cell.glow = Overlay.new(hud.modDirectory .. extension.glowTexture, 0, 0, 0, 0)
        setDashboardGlowUVs(cell.glow, rows, uv)
    end
    segment:setUVs(GuiUtils.getUVs(uv, size))
    return cell
end

-- Vertical centre of a band, from the top of the framed grid down.
local function getDashboardSlotCenterY(slotIndex, rows)
    return (getDashboardSeparatorY(slotIndex - 1, rows) + getDashboardSeparatorY(slotIndex, rows)) * 0.5
end

-- Centre the placeholder in the visible framed cell, including shortened
-- outer rules, rather than in the wider untrimmed circle-to-circle band.
local function getDashboardCellCenterX(slotIndex, rows)
    local upperLeft, upperRight = getDashboardSeparatorDrawBounds(getDashboardSeparatorY(slotIndex - 1, rows), rows)
    local lowerLeft, lowerRight = getDashboardSeparatorDrawBounds(getDashboardSeparatorY(slotIndex, rows), rows)
    return (upperLeft + upperRight + lowerLeft + lowerRight) * 0.25
end

-- The first row doubles as the four classic warning lamps.
local dashboardLampSlots = {
    battery = 0, transmission = 1, air = 2, brakes = 3,
    engine = 4, hydraulicTemperature = 5, service = 6, fanReversal = 7
}

local function newDashboardLamp(name)
    local slot = dashboardLampSlots[name]
    local icon = Overlay.new(ADS_Hud.modDirectory .. "images/icons/hud/dashboardLamps.dds", 0, 0, 0, 0)
    icon:setUVs(GuiUtils.getUVs({slot % 4 * 64, math.floor(slot / 4) * 64, 64, 64}, {256, 128}))
    return icon
end

function ADS_Hud:initializeInstruments()
    self.throttlePedalLimitEndTime = 0
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local extensionTexture = self.modDirectory .. extension.texture
    self.speedMeterExtensionPanel = Overlay.new(extensionTexture, 0, 0, 0, 0)
    self.speedMeterExtensionPanel:setUVs(GuiUtils.getUVs(extension.panelUVs, extension.textureSize))
    self.speedMeterExtensionPanel:setColor(unpack(extension.panelColor))
    self.speedMeterDepth = Overlay.new(self.modDirectory .. extension.depthTexture, 0, 0, 0, 0)
    self.dashboardStatusPanel = Overlay.new(self.modDirectory .. ADS_Hud.DASHBOARD_STATUS.texture, 0, 0, 0, 0)
    self.dashboardStatusBorder = Overlay.new(self.modDirectory .. ADS_Hud.DASHBOARD_STATUS.borderTexture, 0, 0, 0, 0)
    self.dashboardStatusGlow = Overlay.new(self.modDirectory .. ADS_Hud.DASHBOARD_STATUS.glowTexture, 0, 0, 0, 0)
    self.dashboardStatusHalo = Overlay.new(self.modDirectory .. extension.haloTexture, 0, 0, 0, 0)
    self.dashboardSeparator = Overlay.new(self.modDirectory .. ADS_Hud.DASHBOARD_ARC.separatorTexture, 0, 0, 0, 0)

    local lineTexture = extension.segmentedLine and self.modDirectory .. extension.segmentedTexture or extensionTexture
    self.speedMeterExtensionLine = Overlay.new(lineTexture, 0, 0, 0, 0)
    self.speedMeterExtensionLine:setUVs(GuiUtils.getUVs(extension.lineUVs, extension.textureSize))
    self.speedMeterExtensionLine:setColor(unpack(extension.lineColor))
    -- The standard outer light strip uses these sections even with a continuous inner arc.
    self.modernSegments = {}
    for slotIndex = 1, #ADS_Hud.DASHBOARD_ARC.order do
        self.modernSegments[slotIndex] = newDashboardArcCell(self, slotIndex)
    end
    if extension.segmentedLine then
        self.dashboardSegments = self.modernSegments
        self.dashboardHalo = Overlay.new(self.modDirectory .. extension.haloTexture, 0, 0, 0, 0)
    end
    local lights = ADS_Hud.LIGHT_SYMBOLS
    self.lightExtensionPanel = Overlay.new(self.modDirectory .. lights.texture, 0, 0, 0, 0)
    self.lightExtensionPanel:setUVs(GuiUtils.getUVs(lights.panelUVs, lights.textureSize))
    self.lightExtensionPanel:setColor(1, 1, 1, extension.panelColor[4])
    self.lightHalo = Overlay.new(self.modDirectory .. extension.haloTexture, 0, 0, 0, 0)
    self.lightSymbols = {}
    for _, definition in ipairs(lights.order) do
        table.insert(self.lightSymbols, {
            icon = g_overlayManager:createOverlay("ads_LightSymbols." .. definition.name, 0, 0, 0, 0),
            color = definition.color,
            isActive = definition.isActive
        })
    end
    -- Vanilla filled circle (the selected gear marker), used as the empty-slot dot.
    self.emptySlotDot = g_overlayManager:createOverlay("gui.gearBg", 0, 0, 0, 0)


    self.indicators = {
        engine = {
            name = 'engine',
            icon = newDashboardLamp("engine"),
            year = 1990
        },
        transmission = {
            name = 'transmission',
            icon = newDashboardLamp("transmission"),
            -- Manual gearboxes are excluded separately; power shift tractors
            -- carried a transmission oil temperature gauge from the 1960s
            -- (e.g. John Deere 2510 Power Shift operator's manual).
            year = 1960,
        },
        brakes = {
            name = 'brakes',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.brakes", 0, 0, 0, 0),
            year = 1980
        },
        battery = {
            name = 'battery',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.battery", 0, 0, 0, 0),
            year = 1950
        },
        coolant = {
            name = 'coolant',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.coolant", 0, 0, 0, 0),
            year = 1950
        },
        warning = {
            name = 'warning',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.warning", 0, 0, 0, 0),
            year = 1990
        },
        service = {
            name = 'service',
            icon = newDashboardLamp("service"),
            year = 1970
        },
        oil = {
            name = 'oil',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.oil", 0, 0, 0, 0),
            year = 1950
        }
    }

    -- The right oil lamp owns level, pressure, priority and sound. Its icon
    -- moves to the shared status window, so the gauge needs its own overlay.
    self.oilPressureIndicator = {name = "oilPressure",
        icon = g_overlayManager:createOverlay("ads_DashboardHud.oil", 0, 0, 0, 0)}
    self.hydraulicIndicators = {}
    for _, name in ipairs({"hydraulicTemperature", "hydraulicFlow", "hydraulicPressure"}) do
        self.hydraulicIndicators[name] = {name = name,
            icon = name == "hydraulicTemperature" and newDashboardLamp(name)
                or g_overlayManager:createOverlay("ads_DashboardHud." .. name, 0, 0, 0, 0)}
    end
    self.dashboardRingUVs = {}
    local ring = ADS_Hud.DASHBOARD_RING
    for frame = 0, ring.steps do
        self.dashboardRingUVs[frame] = GuiUtils.getUVs({
            ring.x + frame % ring.columns * ring.tileSize,
            ring.y + math.floor(frame / ring.columns) * ring.tileSize,
            ring.tileSize, ring.tileSize}, ring.textureSize)
    end
    -- Cab cycle lamps share the general warning lamp's slot.
    self.fanReversalIcon = newDashboardLamp("fanReversal")
    self.fanReversalSignal = nil
    self.fanReversalDimColor = nil
    self.preheatIcon = Overlay.new(self.modDirectory .. "images/icons/hud/ads_glowPlugLamp.dds", 0, 0, 0, 0)

    self.indicatorRuntime = {}
    self.indicatorSoundConfig = {
        engine =        { cooldownMs = 1800, sampleName = "warning" },
        transmission =  { cooldownMs = 1800, sampleName = "warning" },
        brakes =        { cooldownMs = 1800, sampleName = "warning" },
        battery =       { cooldownMs = 1800, sampleName = "warning" },
        coolant =       { cooldownMs = 1800, sampleName = "warning" },
        hydraulicTemperature = { cooldownMs = 1800, sampleName = "warning" },
        hydraulicPressure = { cooldownMs = 1800, sampleName = "warning" },
        air =           { cooldownMs = 1800, sampleName = "warning" },
        warning =       { cooldownMs = 1400, sampleName = "warning" },
        oil =           { cooldownMs = 1800, sampleName = "warning" }
    }

    self.indicatorValueTextSize = 0
    self.tsTempText = {
        year = 1950
    }
end

function ADS_Hud:new()
	local self = ADS_Hud:superClass().new(ADS_Hud_mt)
	self.vehicle = nil

    self.panelBackgroundRounded = self.modDirectory .. "images/textures/ui/panelRounded.dds"

    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "images/icons/hud/ads_lightSymbols.xml", "ads_LightSymbols")
    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "images/icons/hud/ads_dashboardHud.xml", "ads_DashboardHud")
    g_overlayManager:createOverlay("ads_DashboardHud.reliability", 0, 0, 0, 0)
    g_overlayManager:createOverlay("ads_DashboardHud.maintainability", 0, 0, 0, 0)
    self:initializeInstruments()
    self.notificationPanel = {
        y = 0.14,
        width = 410,
        persistentDurationMs = 60000,
        title = nil,
        text = nil,
        endTime = 0,
        isVisible = false,
        isPersistent = false,
        closeGlyphSize = 26,
        closeGlyphTextSpacing = 6
    }

    self.notificationCloseGlyph = nil
    self.notificationCloseGlyphInputMode = nil
    self.notificationMouseButtonDownLast = false
    self.notificationGamepadButtonDownLast = false

    self.activitySpinnerOverlay = nil
    self.activitySpinnerUnavailable = false
    self.activityIcons = {}
    self.fieldInspectionActivityProgress = nil
    self.canisterPourDisplayCache = nil
    self.canisterPourDisplayEndTime = 0

    ADS_DebugPanel.initialize(self)

    self.text = {
        headerSize = 0.014,
        normalSize = 0.010,
        color = {1, 1, 1, 1}
    }

    self.tempData = {}
    self.conditionData = {}

    return self
end

function ADS_Hud:setVisible(isVisible)
    ADS_DebugPanel.setVisible(self, isVisible)
end

function ADS_Hud:releasePreheatLamp()
    if self.preheatIcon ~= nil then
        self.preheatIcon:delete()
        self.preheatIcon = nil
    end
    self.preheatSignalStart, self.preheatToneIndex = nil, nil
end

function ADS_Hud:releaseGunControls()
    if self.actionKeys then self.actionKeys:delete() end
    if self.actionButtons then self.actionButtons:delete() end
    self.actionKeys, self.actionButtons, self.handActionContext = nil, nil, nil
    if self.notificationCloseGlyph then
        self.notificationCloseGlyph:delete()
        self.notificationCloseGlyph, self.notificationCloseGlyphInputMode = nil, nil
    end
    if self.activityIcons then
        for path, icon in pairs(self.activityIcons) do
            icon:delete()
            self.activityIcons[path] = nil
        end
    end
    if self.gunGlyph ~= nil then self.gunGlyph:delete() end
    if self.gunSprites ~= nil then self.gunSprites:delete() end
    self.gunGlyph, self.gunSprites = nil, nil
    if self.activityPanelSlices ~= nil then
        for _, overlay in pairs(self.activityPanelSlices) do overlay:delete() end
        self.activityPanelSlices = nil
    end
end

function ADS_Hud:setVehicle(vehicle)
    ADS_DebugPanel.onVehicleChanged(self, vehicle)
    if self.vehicle ~= vehicle then
        local previous = self.vehicle and self.vehicle.spec_AdvancedDamageSystem
        if previous then previous.hudPreview = nil end
        self.indicatorRuntime = {}
        self.starterHud, self.nativeStart = nil, nil
        self.rockerEquipment, self.roadLightPanel = nil, nil
        self.hasFuelGlass = nil
        if self.roadGauges then self.roadGauges.checkedUpdate = nil end
        if self.fieldGauges then self.fieldGauges.checkedUpdate = nil end
        self.engineCheckedUpdate = nil
        if self.roadLights then self.roadLights.equipment = nil end
        self.dashboardPumpVehicle, self.dashboardPumpSample, self.dashboardPump = nil, nil, nil
        self.analogTime, self.segmentCheckStart, self.buzzerFaults = nil, nil, nil
        self.voltageRecoveryPending = nil
        self.oilFlashStart, self.threshingFlashStart, self.driveFlashStart = nil, nil, nil
        self.drumAlert, self.driveAlert = nil, nil
        if self.serviceDrums then self.serviceDrums.value = nil end
        if self.speedMeterSkins then
            for _, skin in pairs(self.speedMeterSkins) do
                if skin.dial then
                    skin.dial.time = nil
                    skin.dial.sweepPending, skin.dial.sweepStart = nil, nil
                    skin.dial.hours.value = nil
                    if not skin.dial.lcd then skin.dial.cruise.value = nil end
                end
            end
        end
        self.dashboardStartupProgress, self.dashboardEnergized, self.dashboardStartState = nil, nil, nil
        self.fanReversalSignal = nil
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        self.throttlePedalLimitCache = nil
        self.throttlePedalLimitEndTime = 0
    end

    self.vehicle = vehicle
end

function ADS_Hud:getIndicatorRuntimeState(indicatorId)
    if self.indicatorRuntime == nil then
        self.indicatorRuntime = {}
    end

    if self.indicatorRuntime[indicatorId] == nil then
        self.indicatorRuntime[indicatorId] = {
            isLit = false,
            soundPlayedForCurrentActivation = false,
            lastSoundTime = 0,
            severity = 0,
            lastSoundSeverity = 0,
            blinkStartTime = 0,
            blinkActive = false
        }
    end

    return self.indicatorRuntime[indicatorId]
end

function ADS_Hud:startIndicatorBlink(indicatorId)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
        return
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0

    runtimeState.blinkActive = true
    runtimeState.blinkStartTime = now
end

function ADS_Hud:applyIndicatorBlink(indicatorId, targetColor)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local colors = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.COLORS or nil
    local vehicle = self.vehicle
    if runtimeState == nil or colors == nil or runtimeState.blinkActive ~= true then
        return targetColor
    end

    if vehicle == nil or vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
        return targetColor
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
    local blinkIntervalMs = 600
    local totalPhases = 4
    local elapsed = math.max(now - (runtimeState.blinkStartTime or 0), 0)
    local phaseIndex = math.floor(elapsed / blinkIntervalMs)

    if phaseIndex >= totalPhases then
        runtimeState.blinkActive = false
        return targetColor
    end

    if phaseIndex % 2 == 1 then
        return colors.DEFAULT
    end

    return targetColor
end

function ADS_Hud:tryPlayIndicatorActivationSound(indicatorId, runtimeState, severity)
    local vehicle = self.vehicle
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    local config = self.indicatorSoundConfig ~= nil and self.indicatorSoundConfig[indicatorId] or nil
    if config == nil then
        return false
    end

    if vehicle.getMotorState == nil or vehicle:getMotorState() ~= 4 then
        return false
    end

    local sampleName = config.sampleName
    if sampleName == nil then
        return false
    end

    local now = (g_currentMission ~= nil and g_currentMission.time) or g_time or 0
    local cooldownMs = math.max(tonumber(config.cooldownMs) or 0, 0)
    local elapsed = now - (runtimeState.lastSoundTime or 0)

    if runtimeState.soundPlayedForCurrentActivation and severity <= (runtimeState.lastSoundSeverity or 0) then
        return false
    end

    local cluster = self.clusterSignalSeverity ~= nil
    local escalating = cluster and runtimeState.soundPlayedForCurrentActivation
        and severity > (runtimeState.lastSoundSeverity or 0)
    if elapsed < cooldownMs and not escalating then
        return false
    end

    if cluster then
        -- Battery breakdowns use COLOR_PRIORITY (2/3), other indicators use 1/2.
        local critical = indicatorId == self.indicators.battery.name and 3 or 2
        self.clusterSignalSeverity = math.max(self.clusterSignalSeverity, severity >= critical and 2 or 1)
    elseif ADS_Audio == nil or not ADS_Audio.play(vehicle, "vehicle." .. sampleName) then
        return false
    end
    -- A fault announced during the sweep replaces the start confirmation.
    if self.dashboardStartState == "running" then self.dashboardStartState = "done" end
    runtimeState.lastSoundTime = now
    runtimeState.soundPlayedForCurrentActivation = true
    runtimeState.lastSoundSeverity = severity or 0
    return true
end

function ADS_Hud:syncIndicatorActivation(indicatorId, shouldLight, targetColor, breakdownSoundSeverity)
    local runtimeState = self:getIndicatorRuntimeState(indicatorId)
    local colors = ADS_VehiclePerformance ~= nil and ADS_VehiclePerformance.COLORS or nil
    local severity = 0

    if shouldLight and colors ~= nil then
        if targetColor == colors.CRITICAL then
            severity = 2
        elseif targetColor == colors.WARNING then
            severity = 1
        end
    end

    local wasLit = runtimeState.isLit == true
    local previousSeverity = runtimeState.severity or 0
    local turnedOn = shouldLight and not wasLit
    local turnedOff = not shouldLight and wasLit
    local escalatedToCritical = shouldLight and previousSeverity == 1 and severity == 2

    runtimeState.isLit = shouldLight
    runtimeState.severity = severity
    local isBattery = indicatorId == self.indicators.battery.name
    if turnedOn or escalatedToCritical then
        if severity > 0 then
            self:startIndicatorBlink(indicatorId)
        end
        if not isBattery then
            self:tryPlayIndicatorActivationSound(indicatorId, runtimeState, severity)
        end
    elseif turnedOff then
        runtimeState.blinkActive = false
        runtimeState.blinkStartTime = 0
        if not isBattery then
            runtimeState.soundPlayedForCurrentActivation = false
            runtimeState.lastSoundSeverity = 0
        end
    end

    if isBattery then
        -- A charging dropout can turn the lamp off and on throughout the same fault.
        if breakdownSoundSeverity == nil then
            runtimeState.soundPlayedForCurrentActivation = false
            runtimeState.lastSoundSeverity = 0
        elseif shouldLight and breakdownSoundSeverity > runtimeState.lastSoundSeverity then
            self:tryPlayIndicatorActivationSound(indicatorId, runtimeState, breakdownSoundSeverity)
        end
    end
end

-- =====================================================================================
--                              DRAW
-- =====================================================================================

function ADS_Hud:draw()
    if g_currentMission == nil or not g_currentMission.hud.isVisible then
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        self.handActionContext = nil
        self.heldSupply = nil
        if self.canisterPourDisplayCache and self.canisterPourDisplayCache.gunTool then self.canisterPourDisplayCache = nil end
        return
    end

    if not ADS_DebugPanel.getIsCursorActive(self) then
        self:updateNotificationMouseInput()
    end

    -- Collect only frames actually drawn this pass, including expanding gun controls.
    if self.workBounds then self.workBounds.top = nil end
    if self.heldSupply then self.heldSupply.top = nil end
    self:drawCanisterPour()
    self:drawFieldInspectionActivity()
    self:drawHandActivity()
    self:drawHandActionHint()
    if self.handActionContext then self:drawReleasedHandAction() end
    self:drawHeldSupply()
    self:drawNotificationPanel()
    ADS_DebugPanel.draw(self)
    local warnings = self.centerWarnings
    if warnings then
        warnings.world = warnings.world or {}
        warnings.world.count = 0
    end
    if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.draw(warnings and warnings.world) end
    if self.centerWarnings or self.sideNotices then self:drawEventNotices() end

    if self.vehicle ~= nil then
        self:drawThrottlePedalLimit()
        self:drawDashboard()
    end
end

local ACTIVITY_STYLE = {
    fill = {0.012, 0.015, 0.014, 1},
    edge = {0.18, 0.19, 0.17, 1},
    accent = {0.64, 0.77, 0.074, 1},
    paper = {0.94, 0.89, 0.72, 1},
    detail = {0.72, 0.75, 0.70, 1},
    track = {0.095, 0.100, 0.085, 1},
    rule = {0.16, 0.17, 0.15, 1},
    chip = {0.095, 0.105, 0.083, 1},
    locked = {0.10, 0.14, 0.024, 1},
    empty = {}
}

-- All small HUD panels share the rounded atlas and its one-pixel inset.
function ACTIVITY_STYLE.frame(hud, x, y, width, height, alpha, fill)
    local style = ACTIVITY_STYLE
    hud.activityPanelSlices = hud.activityPanelSlices or {}
    local px, py = 1 / g_screenWidth, 1 / g_screenHeight
    x, y, width, height = hud:snapScreenRect(x, y, width, height)
    fill = fill or style.fill
    local edge = style.edge
    if alpha < 1 then
        hud.fadeEdge = hud.fadeEdge or {edge[1], edge[2], edge[3], 1}
        hud.fadeFill = hud.fadeFill or {fill[1], fill[2], fill[3], 1}
        hud.fadeFill[1], hud.fadeFill[2], hud.fadeFill[3] = fill[1], fill[2], fill[3]
        edge, fill = hud.fadeEdge, hud.fadeFill
        edge[4], fill[4] = alpha, alpha
    end
    hud:drawPanelBackground(hud.panelBackgroundRounded, x, y, width, height, edge, hud.activityPanelSlices)
    hud:drawPanelBackground(hud.panelBackgroundRounded, x + px, y + py, width - 2 * px, height - 2 * py,
        fill, hud.activityPanelSlices, 1)
    return x, y, width, height
end

function ADS_Hud:drawThrottlePedalLimit()
    local vehicle = self.vehicle
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local now = g_time or 0
    if spec ~= nil and spec.throttleAdjustmentModeActive == true then
        self.throttlePedalLimitCache = math.clamp(tonumber(spec.acceleratorPedalLimit) or 1.0, 0.0, 1.0)
        self.throttlePedalLimitEndTime = now + ADS_Config.HUD.THROTTLE_HIGHLIGHT_MS
    end

    local value = self.throttlePedalLimitCache
    if value == nil or now >= self.throttlePedalLimitEndTime then
        self.throttlePedalLimitCache = nil
        return
    end

    local alpha = math.min(1, (self.throttlePedalLimitEndTime - now) / 250)
    local style = ACTIVITY_STYLE
    local sx, sy = self:scalePixelToScreenWidth(1), self:scalePixelToScreenHeight(1)
    local backgroundWidth, backgroundHeight = 55 * sx, 232 * sy
    local speedMeter = g_currentMission.hud.speedMeter
    local speedBg = speedMeter ~= nil and speedMeter.speedBg or nil
    local speedBgX = ADS_Hud.getSpeedMeterLeftEdge(speedMeter) or (g_hudAnchorRight or 0.95)
    local speedBgY = speedBg ~= nil and speedBg.y or (g_hudAnchorBottom or 0.02)
    local speedBgHeight = speedBg ~= nil and speedBg.height or self:scalePixelToScreenHeight(232)
    local gapPixels = 17
    if AdvancedDamageSystem.hasCVTAddon(vehicle) then
        gapPixels = gapPixels + 70
    end
    local gap = self:scalePixelToScreenWidth(gapPixels)
    local backgroundX = speedBgX - gap - backgroundWidth
    local backgroundY = speedBgY + (speedBgHeight - backgroundHeight) * 0.5
    local x, y, width = style.frame(self, backgroundX, backgroundY, backgroundWidth, backgroundHeight, alpha)
    local center = x + width * 0.5
    local trackX, trackY = center - 5 * sx, y + 40 * sy
    local trackWidth, trackHeight = 10 * sx, 152 * sy
    local lime, paper = style.accent, style.paper
    drawFilledRect(trackX, trackY, trackWidth, trackHeight, 0.095, 0.100, 0.085, alpha)
    if value > 0 then
        drawFilledRect(trackX, trackY, trackWidth, trackHeight * value, lime[1], lime[2], lime[3], alpha)
    end
    for i = 1, 3 do
        local tick = trackY + trackHeight * i * 0.25 - sy
        drawFilledRect(trackX, tick, trackWidth, 2 * sy, 0.012, 0.015, 0.014, alpha)
        drawFilledRect(center + 9 * sx, tick, 4 * sx, 2 * sy, paper[1], paper[2], paper[3], 0.62 * alpha)
    end
    drawFilledRect(center - 9 * sx, trackY + value * trackHeight - 1.5 * sy,
        18 * sx, 3 * sy, paper[1], paper[2], paper[3], alpha)
    local pedal = self:getActivityIcon("images/icons/mod/hudPedal.dds")
    pedal:setPosition(center - 12 * sx, y + 8 * sy)
    pedal:setDimension(24 * sx, 24 * sy)
    pedal:setColor(paper[1], paper[2], paper[3], alpha)
    pedal:render()

    local percent = math.floor(value * 100 + 0.5)
    if self.throttlePercent ~= percent then
        self.throttlePercent, self.throttleLabel = percent, string.format("%d%%", percent)
    end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(lime[1], lime[2], lime[3], alpha)
    setTextBold(true)
    renderText(center, y + 204 * sy, 17 * sy, self.throttleLabel)
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                  ACTIVITY PANEL (FLUID TRANSFER / FIELD INSPECTION)
-- =====================================================================================

-- Bottom-center activity panel shared by transfers, inspection and hand work.
-- It follows the world action captions while keeping the receiver and source
-- readings, level marks and bound controls in their existing rows.

function ADS_Hud:drawActivityFrame(x, y, width, height, accent, alpha, supply)
    local style = ACTIVITY_STYLE
    local pixelX, pixelY = 1 / g_screenWidth, 1 / g_screenHeight
    accent = accent or style.accent
    x, y, width, height = style.frame(self, x, y, width, height, alpha or 1)
    -- All work frames share a centre and baseline. Keep the tallest one if
    -- activities overlap for a frame. The right-hand supply has its own bounds.
    local bounds = supply or self.workBounds
    if not bounds then
        bounds = {}
        self.workBounds = bounds
    end
    if not bounds.top or y + height >= bounds.top then
        bounds.left, bounds.right, bounds.bottom, bounds.top = x, x + width, y, y + height
    end
    local insetX = math.max(1, math.floor(self:scalePixelToScreenWidth(3) / pixelX + 0.5)) * pixelX
    local insetY = math.max(1, math.floor(self:scalePixelToScreenHeight(5) / pixelY + 0.5)) * pixelY
    drawFilledRect(x + insetX + pixelX * 0.001, y + insetY + pixelY * 0.001,
        insetX, height - 2 * insetY, accent[1], accent[2], accent[3], alpha or accent[4] or 1)
end

-- Snap both ends of each segment so adjacent materials meet on the same pixel.
function ACTIVITY_STYLE.drawTrackSpan(x, y, width, height, first, last, color)
    local left = math.floor((x + width * first) * g_screenWidth + 0.5)
    local right = math.floor((x + width * last) * g_screenWidth + 0.5)
    if right > left then
        drawFilledRect((left + 0.001) / g_screenWidth, y + 0.001 / g_screenHeight,
            (right - left) / g_screenWidth, height, unpack(color))
    end
end

local ACTIVITY_SPINNER_PROFILE = "adsWsStatusBlockSpinner"
local ACTIVITY_FALLBACK_SPINNER_PROFILE = "fs25_dialogLoading"
local POUR_ACTIVITY_TITLE_KEYS = {
    motorOil = "ads_canister_pour_title_motor_oil",
    transmissionHydraulicOil = "ads_canister_pour_title_transmission_hydraulic_oil",
    hydraulicOil = "ads_canister_pour_title_hydraulic_oil",
    coolant = "ads_canister_pour_title_coolant",
    diesel = "ads_skid_gun_refueling"
}
local ACTIVITY_ICON_DIRECTORY = "images/icons/workshop/"
local ACTIVITY_INSPECTION_ICON = "workshop_log_inspection.dds"
local ACTIVITY_TOP_UP_ICON = "workshop_fluid_top_up.dds"
local ACTIVITY_PART_ICON = "workshop_part_replacement.dds"
local ACTIVITY_LUBRICATION_ICON = "workshop_lubrication.dds"

-- Progress of the local player's inspection or repair preparation. Optional
-- title/icon keep the existing inspection callers unchanged.
function ADS_Hud.setFieldInspectionActivity(progress, titleText, iconName)
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud.fieldInspectionActivityProgress = math.max(tonumber(progress) or 0, 0)
        ADS_Main.hud.fieldInspectionActivityTitle = titleText
        ADS_Main.hud.fieldInspectionActivityIcon = iconName
    end
end

function ADS_Hud.clearFieldInspectionActivity()
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud.fieldInspectionActivityProgress = nil
        ADS_Main.hud.fieldInspectionActivityTitle = nil
        ADS_Main.hud.fieldInspectionActivityIcon = nil
    end
end

--- Timed work with a held item (part install): title, progress 0..1 and an
--- icon from the workshop icon set, shown in the bottom activity panel.
function ADS_Hud.setHandActivity(titleText, progress, iconName)
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud.handActivity = {
            title = titleText,
            progress = math.max(tonumber(progress) or 0, 0),
            iconName = iconName
        }
    end
end

function ADS_Hud.clearHandActivity()
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud.handActivity = nil
    end
end

-- The spinner is the workshop status spinner, resolved through the GUI profile
-- system so it keeps the vanilla texture and UVs.
function ADS_Hud:getActivitySpinnerOverlay()
    if self.activitySpinnerOverlay == nil and not self.activitySpinnerUnavailable then
        self.activitySpinnerUnavailable = true

        if GuiOverlay ~= nil and g_gui ~= nil and g_gui.getProfile ~= nil then
            local profile = g_gui:getProfile(ACTIVITY_SPINNER_PROFILE)
                or g_gui:getProfile(ACTIVITY_FALLBACK_SPINNER_PROFILE)

            if profile ~= nil then
                local imageSize = string.getVector(profile:getValue("imageSize"), 2) or {2048, 2048}
                local overlay = {}
                if GuiOverlay.loadOverlay(overlay, overlay, "image", imageSize, profile, nil, nil) ~= nil then
                    GuiOverlay.createOverlay(overlay)
                    self.activitySpinnerOverlay = overlay
                end
            end
        end
    end

    return self.activitySpinnerOverlay
end

function ADS_Hud:getActivityColor()
    local overlay = self.activitySpinnerOverlay
    if overlay ~= nil then
        return GuiOverlay.getOverlayColor(overlay, GuiOverlay.STATE_NORMAL)
    end
    return ADS_Hud.COLOR_GAME_GREEN
end

-- One full spinner turn per second, matching the workshop dialog animation.
function ADS_Hud:drawActivitySpinner(x, y, sizeX, sizeY)
    local overlay = self:getActivitySpinnerOverlay()
    if overlay == nil then
        return false
    end

    overlay.rotation = -2 * math.pi * ((g_time or 0) % 1000) / 1000
    GuiOverlay.renderOverlay(overlay, x, y, sizeX, sizeY, GuiOverlay.STATE_NORMAL)
    return true
end

function ADS_Hud:getActivityIcon(iconName)
    local icon = self.activityIcons[iconName]
    if icon == nil then
        local path = string.sub(iconName, 1, 7) == "images/" and iconName or ACTIVITY_ICON_DIRECTORY .. iconName
        icon = Overlay.new(self.modDirectory .. path, 0, 0, 0, 0)
        self.activityIcons[iconName] = icon
    end
    return icon
end

local function fitActivityTitle(hud, text, size, maximumWidth)
    text = tostring(text or "")
    local textWidth = getTextWidth(size, text)
    if textWidth <= maximumWidth then
        return text, size
    end

    local minimumSize = math.min(size, hud:scalePixelToScreenHeight(10))
    size = math.max(size * maximumWidth / textWidth, minimumSize)
    if getTextWidth(size, text) <= maximumWidth then
        return text, size
    end

    local shortenedText = text
    while #shortenedText > 0 and getTextWidth(size, shortenedText .. "...") > maximumWidth do
        local start = #shortenedText
        while start > 1 do
            local byte = string.byte(shortenedText, start)
            if byte < 0x80 or byte > 0xBF then
                break
            end
            start = start - 1
        end
        shortenedText = string.sub(shortenedText, 1, start - 1)
    end

    return shortenedText .. "...", size
end

-- ----------------------------------------------------------
--                     HELD SUPPLIES
-- ----------------------------------------------------------

ACTIVITY_STYLE.supplies = {
    drumGun = {unit = "l", icon = "images/icons/service/portableEquipment/oilGun.dds", empty = "ads_oil_gun_barrel_emptied"},
    stationGun = {unit = "l", icon = "images/icons/service/portableEquipment/oilGun.dds", empty = "ads_skid_gun_tank_empty"},
    dieselGun = {unit = "l", icon = "images/icons/service/consumables/diesel.dds", empty = "ads_skid_gun_tank_empty"},
    cartGun = {unit = "l", icon = "images/icons/service/portableEquipment/wasteGun.dds", empty = "ads_waste_pump_empty"},
    missingDrum = {icon = "images/icons/inventory/oilDispenserTrolley.dds", title = "ads_oil_dispenser_name", note = "ads_oil_gun_no_barrel"},
    stationWand = {unit = "l", icon = "images/icons/service/portableEquipment/wasteGun.dds", receiver = true},
    generatorWand = {unit = "l", icon = "images/icons/inventory/usedOil.dds", receiver = true, title = "ads_wo8_wand"},
    canister = {unit = "l", icon = "images/icons/inventory/emptyCanister.dds"},
    drainPan = {unit = "l", icon = "images/icons/inventory/portableDrainPan.dds"},
    grease = {unit = "g", icon = ACTIVITY_LUBRICATION_ICON},
    oiler = {unit = "ml", icon = "images/icons/service/leverOiler.dds", title = "ads_lever_oiler_name"},
    chainOil = {unit = "ml", icon = "images/icons/service/consumables/chainOil.dds", title = "ads_filltype_chain_oil"}
}

-- Cache strings and measurements only. The item itself can disappear during a fade.
function ACTIVITY_STYLE.updateSupply(row, kind, amount, capacity, content)
    local system = ADS_Units.getSystem()
    local supply = ACTIVITY_STYLE.supplies[kind]
    if supply.empty and amount < ADS_OilBarrels.MIN_DISPENSABLE_LITERS then amount = 0 end
    if row.kind == kind and row.content == content and row.amount == amount
        and row.capacity == capacity and row.system == system then return end
    local empty, full = amount and amount <= 0, capacity and amount >= capacity
    local low = supply.empty and not empty and amount <= capacity * ADS_Config.HUD.GUN_SUPPLY_LOW_FRACTION
    local waste = kind == "drainPan"
    if row.kind ~= kind or row.content ~= content or row.empty ~= empty or row.full ~= full or row.low ~= low then
        row.note, row.grade, row.alert = nil, nil, nil
        if supply.title then
            row.title = g_i18n:getText(supply.title)
            if supply.note then row.note = g_i18n:getText(supply.note) end
        elseif supply.receiver then
            row.title = content or g_i18n:getText("ads_filltype_used_coolant")
        elseif supply.empty and empty then
            row.title = g_i18n:getText(supply.empty)
        elseif kind == "grease" then
            if empty then
                row.title = g_i18n:getText("ads_activity_source_grease_gun_empty")
                row.note = g_i18n:getText("ads_supply_load_cartridge")
            else
                row.title = g_i18n:getText("ads_grease_type_" .. string.lower(content))
            end
        elseif empty then
            row.title = g_i18n:getText(waste and "ads_supply_pan_empty" or "ads_canister_pour_empty")
        else
            local fluid = content and g_fillTypeManager:getFillTypeByIndex(content)
            row.title = fluid and fluid.title or g_i18n:getText(supply.empty and "ads_oil_gun_name"
                or waste and "ads_drain_pan_name" or ADS_Canisters.TITLE_KEY)
            if waste and full then
                row.title = string.format(g_i18n:getText("ads_supply_pan_full"), row.title)
            elseif not waste then
                -- Preserve ungraded or custom fill titles verbatim.
                local name, grade = row.title:match("^(.+) %(([^()]+)%)$")
                if grade then row.title, row.grade = name, grade end
            end
        end
        if low then row.alert = g_i18n:getText("ads_supply_low")
        elseif supply.receiver and full then row.alert = g_i18n:getText("ads_skid_waste_tank_full") end
        row.empty, row.full, row.kind, row.content, row.low = empty, full, kind, content, low
        row.warning = row.alert ~= nil or (waste and full) or (not waste and not supply.receiver and empty)
        row.titleWidth = nil
    end
    if supply.note then
        row.system, row.unit, row.amount, row.capacity = system, nil, nil, nil
        return
    end
    if row.system ~= system or row.capacity ~= capacity or row.unit ~= supply.unit then
        row.suffix = " / " .. ADS_Units.format(capacity, supply.unit, nil, 0)
    end
    row.unit, row.system, row.capacity, row.amount = supply.unit, system, capacity, amount
    row.value = ADS_Units.number(amount, supply.unit, supply.unit == "l" and 1 or 0)
    row.fraction = math.min(1, math.max(0, amount / capacity))
end

-- A nearby card only needs clearance when its horizontal span also intersects.
function ACTIVITY_STYLE.clearPanel(bounds, x, y, width, height, gap)
    if bounds and bounds.top and x < bounds.right and x + width > bounds.left
        and y < bounds.top + gap and y + height > bounds.bottom then
        return bounds.top + gap
    end
    return y
end

-- Make space on the first visible frame. Return from the last displayed position
-- when a panel shrinks or disappears, even if a shorter panel is still present.
function ACTIVITY_STYLE.settle(row, base, target)
    local lift = target - base
    if not row.lift and lift <= 0 then return base end
    if row.lift and lift < row.lift then
        if row.liftTarget ~= lift then
            row.liftStart, row.liftTarget = row.lift, lift
            row.liftAt = row.liftLast
        end
        local remaining = 1 - (g_time - row.liftAt) / ADS_Config.HUD.NOTIFICATION_RETURN_MS
        if remaining > 0 then
            row.lift = lift + (row.liftStart - lift) * remaining ^ 3
            row.liftLast = g_time
            return base + row.lift
        end
    end
    row.lift, row.liftLast, row.liftTarget = lift > 0 and lift or nil, g_time, nil
    return target
end

function ADS_Hud:drawHeldSupply()
    if ADS_Utils.isHeadlessServer() then return end
    local player = g_localPlayer
    if self.vehicle ~= nil or player == nil or self.gunSupplyInPanel or g_gui:getIsGuiVisible() or player:getIsInVehicle() then
        self.heldSupply = nil
        return
    end
    local tool = player:getHeldHandTool()
    if tool == nil and self.heldSupply == nil then return end
    local kind, amount, capacity, content = adsCanisterHandTool.getHeldSupply(tool)
    if not kind and tool and ADS_OilGunHandTool then
        kind, amount, capacity, content = ADS_OilGunHandTool.getHeldSupply(tool)
    end
    local row = self.heldSupply
    local config = ADS_Config.HUD
    if kind and (ACTIVITY_STYLE.supplies[kind].note or (amount and capacity and capacity > 0)) then
        if row == nil then
            row = {}
            self.heldSupply = row
        end
        if row.kind ~= kind or row.releasedAt then
            row.startedAt, row.releasedAt = g_time, nil
        end
        ACTIVITY_STYLE.updateSupply(row, kind, amount, capacity, content)
    elseif row then
        row.releasedAt = row.releasedAt or g_time
        if g_time - row.releasedAt >= config.NOTIFICATION_FADE_OUT_MS then
            self.heldSupply = nil
            return
        end
    else
        return
    end

    local alpha = math.min(1, ((row.releasedAt or g_time) - row.startedAt) / config.NOTIFICATION_FADE_IN_MS)
    if row.releasedAt then alpha = alpha * (1 - (g_time - row.releasedAt) / config.NOTIFICATION_FADE_OUT_MS) end
    if alpha <= 0 then return end
    alpha = alpha * alpha * (3 - 2 * alpha)
    local style = ACTIVITY_STYLE
    local tone = row.kind == "missingDrum" and style.notices.stopped.color
        or row.warning and ADS_Hud.TOOL_WARNING_COLOR or style.accent
    local sx, sy = self:scalePixelValuesToScreenVector(1, 1)
    local width, height = math.min(286 * sx, 0.88), (row.alert and 76 or 58) * sy
    local right = g_hudAnchorRight or 0.98
    local info = g_currentMission.hud.infoDisplay
    local occupied = info and info:getDisplayHeight() or 0
    local bottom = (g_hudAnchorBottom or 0.02) + occupied + (occupied > 0 and 5 * sy or 0)
    local x, y = right - width, bottom + 6 * sy * alpha
    local target = style.clearPanel(self.handActionContext, x, y, width, height, 12 * sy)
    target = style.clearPanel(self.workBounds, x, target, width, height, 12 * sy)
    y = style.settle(row, y, target)
    self:drawActivityFrame(x, y, width, height, tone, alpha, row)
    local icon = self:getActivityIcon(style.supplies[row.kind].icon)
    icon:setPosition(x + 14 * sx, y + height * 0.5 - 15 * sy)
    icon:setDimension(30 * sx, 30 * sy)
    icon:setColor(tone[1], tone[2], tone[3], alpha)
    icon:render()

    local left = x + 53 * sx
    right = right - 13 * sx
    local available = right - left
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    if row.titleWidth == nil or row.sx ~= sx or row.sy ~= sy or row.available ~= available then
        row.sx, row.sy, row.available = sx, sy, available
        setTextBold(false)
        local gradeWidth = 0
        if row.grade then
            row.gradeText, row.gradeSize = fitActivityTitle(self, row.grade, 13 * sy, available * 0.4)
            gradeWidth = getTextWidth(row.gradeSize, row.gradeText) + 6 * sx
        end
        if row.note then row.noteText, row.noteSize = fitActivityTitle(self, row.note, 13 * sy, available) end
        if row.alert then row.alertText, row.alertSize = fitActivityTitle(self, row.alert, 13 * sy, available) end
        setTextBold(true)
        row.text, row.size = fitActivityTitle(self, row.title, 15 * sy, available - gradeWidth)
        row.titleWidth = getTextWidth(row.size, row.text)
        row.valueWidth = nil
    end
    local paper, detail = style.paper, style.detail
    if row.alert then
        setTextBold(false)
        setTextColor(tone[1], tone[2], tone[3], alpha)
        renderText(left, y + 18 * sy, row.alertSize, row.alertText)
        y = y + 18 * sy
    end
    setTextBold(true)
    setTextColor(paper[1], paper[2], paper[3], alpha)
    renderText(left, y + 39 * sy, row.size, row.text)
    setTextBold(false)
    setTextColor(detail[1], detail[2], detail[3], alpha)
    if row.grade then renderText(left + row.titleWidth + 6 * sx, y + 39 * sy, row.gradeSize, row.gradeText) end
    if row.note then
        setTextColor(tone[1], tone[2], tone[3], alpha)
        renderText(left, y + 19 * sy, row.noteSize, row.noteText)
    else
        if row.valueWidth == nil or row.measuredSuffix ~= row.suffix then
            row.suffixWidth, row.measuredSuffix = getTextWidth(13 * sy, row.suffix), row.suffix
        end
        local valueX = right - row.suffixWidth
        renderText(valueX, y + 19 * sy, 13 * sy, row.suffix)
        setTextBold(true)
        if row.valueWidth == nil or row.measuredValue ~= row.value then
            row.valueWidth, row.measuredValue = getTextWidth(15 * sy, row.value), row.value
        end
        valueX = valueX - row.valueWidth
        local color = row.warning and tone or paper
        setTextColor(color[1], color[2], color[3], alpha)
        renderText(valueX, y + 19 * sy, 15 * sy, row.value)
        setTextBold(false)
        local track = valueX - 10 * sx - left
        if track > 0 then
            local base = style.track
            drawFilledRect(left, y + 16 * sy, track, 5 * sy, base[1], base[2], base[3], alpha)
            if row.fraction > 0 then
                drawFilledRect(left, y + 16 * sy, track * row.fraction, 5 * sy, tone[1], tone[2], tone[3], alpha)
            end
        end
    end
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(1, 1, 1, 1)
end

-- The wheel is polled directly, so it has no action binding. Use the
-- combined native mouse symbol when available. Atlas cells 1..3 cover
-- missing glyphs, cell 4 is the status padlock.
local gunSpriteUVs = {}
local function drawGunSprite(hud, cell, x, y, w, h, color)
    if hud.gunSprites == nil then
        hud.gunSprites = Overlay.new(hud.modDirectory .. "images/textures/ui/gunControls.dds", 0, 0, 0, 0)
    end
    if gunSpriteUVs[cell] == nil then
        gunSpriteUVs[cell] = GuiUtils.getUVs({(cell - 1) * 64, 0, 64, 64}, {256, 64})
    end
    local sprite = hud.gunSprites
    sprite:setUVs(gunSpriteUVs[cell])
    sprite:setPosition(x, y)
    sprite:setDimension(w, h)
    sprite:setColor(unpack(color))
    sprite:render()
end

local function getGunGlyph(hud, locked, w, h)
    if not g_inputDisplayManager or not InputGlyphElement or not InputAction then return nil end
    local action = locked and InputAction.ACTIVATE_HANDTOOL or InputAction.ADS_GUN_LOCK
    if action == nil then return nil end
    local mode = g_inputBinding:getInputHelpMode()
    local glyph = hud.gunGlyph
    if glyph == nil or glyph.baseWidth ~= w or glyph.baseHeight ~= h then
        if glyph ~= nil then glyph:delete() end
        glyph = InputGlyphElement.new(g_inputDisplayManager, w, h)
        hud.gunGlyph, hud.gunGlyphAction = glyph, nil
    end
    if hud.gunGlyphAction ~= action or hud.gunGlyphMode ~= mode then
        glyph:setAction(action, nil, nil, false)
        hud.gunGlyphAction, hud.gunGlyphMode = action, mode
    end
    if glyph:getGlyphWidth() > 0 then return glyph end
end

local function drawGunControl(hud, gun, wheel, centerX, centerY, width)
    local w, h = hud:scalePixelToScreenWidth(23), hud:scalePixelToScreenHeight(23)
    local gap = hud:scalePixelToScreenWidth(5)
    local glyph = not wheel and getGunGlyph(hud, gun.locked, w, h) or nil
    local iconWidth = glyph and glyph:getGlyphWidth() or w
    local label = wheel and gun.wheelText or gun.actionText
    local modifier = gun.modifier
    local size = hud:scalePixelToScreenHeight(12)
    local prefixWidth = modifier and getTextWidth(size, modifier) + gap or 0
    local text
    text, size = fitActivityTitle(hud, label, size, width - prefixWidth - iconWidth - gap)
    local x = centerX - (prefixWidth + iconWidth + gap + getTextWidth(size, text)) * 0.5
    if modifier then
        setTextColor(unpack(ACTIVITY_STYLE.detail))
        renderText(x, centerY, hud:scalePixelToScreenHeight(12), modifier)
        x = x + prefixWidth
    end
    local y = centerY - h * 0.5
    local symbols = wheel and g_inputDisplayManager and g_inputDisplayManager.controllerSymbols
    local symbol = symbols and symbols.mouse_MOUSE_BUTTON_WHEEL_UPmouse_MOUSE_BUTTON_WHEEL_DOWN
    -- The footer already centers the entire icon/label pair. Render the
    -- bound buttons in that slot without InputGlyphElement's own alignment.
    local buttons = glyph and glyph.hasButtonOverlays and glyph.buttonOverlays[hud.gunGlyphAction]
    if buttons and #buttons == 1 and buttons[1].renderCustom then
        buttons[1]:renderCustom(x, y, iconWidth, h, 1, 1, 1, 1)
    elseif glyph then
        glyph.isLeftAligned = true
        local offsetX, offsetY = glyph:getPositionOffset()
        glyph:setPosition(x - offsetX, y - offsetY)
        glyph:draw()
    elseif symbol and symbol.overlay and symbol.overlay.renderCustom then
        symbol.overlay:renderCustom(x, y, w, h, 1, 1, 1, 1)
    else
        drawGunSprite(hud, wheel and 3 or gun.locked and 2 or 1, x, y, w, h, ACTIVITY_STYLE.paper)
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(ACTIVITY_STYLE.paper))
    renderText(x + iconWidth + gap, centerY, size, text)
end

--- fillColor (optional): colour of the filled track, lime by default.
--- details (optional) for refills, every field optional:
---   valueText       replaces the percentage in the header ("32 / 40 g")
---   segments        {{amount = 0..1 of the progress, color = {r,g,b,a}}, ...}
---                   drawn one after another from the left; their sum is the
---                   fill. Without them the fill is one colour.
---   highlightFrom   progress where the current refill began: the part from
---                   there to progress is drawn in highlightColor
---   legend          {{color = ..., text = ...}, ...} chips under the track
---   source          {label, fraction = 0..1, valueText, color}: thin bar of
---                   the container the refill comes from. Optional labelWidth
---                   allows longer labels, in HUD pixels.
function ADS_Hud:drawActivityPanel(titleText, progress, iconName, showFluidMarks, fillColor, details)
    local style = ACTIVITY_STYLE
    details = details or style.empty
    local progressValue = math.max(tonumber(progress) or 0, 0)
    local textSize = self:scalePixelToScreenHeight(13)
    local percentTextSize = self:scalePixelToScreenHeight(14)
    local smallTextSize = self:scalePixelToScreenHeight(11)
    local iconSizeX = self:scalePixelToScreenWidth(24)
    local iconSizeY = self:scalePixelToScreenHeight(24)
    local trackMinWidth = self:scalePixelToScreenWidth(300)
    local trackMaxWidth = self:scalePixelToScreenWidth(400)
    local dipstick = showFluidMarks and ADS_ServicePointHud ~= nil and ADS_ServicePointHud.drawDipstick ~= nil
        and ADS_InspectionDialog ~= nil and ADS_ServicePoints ~= nil
    local trackHeight = self:scalePixelToScreenHeight(dipstick and 8 or details.segments ~= nil and 7 or 5)
    local iconTextGap = self:scalePixelToScreenWidth(8)
    local percentGap = self:scalePixelToScreenWidth(10)
    local rowGap = self:scalePixelToScreenHeight(dipstick and 11 or 8)
    local paddingX = self:scalePixelToScreenWidth(14)
    local paddingY = self:scalePixelToScreenHeight(10)
    local hasLegend = details.legend ~= nil and #details.legend > 0
    local labelHeight = self:scalePixelToScreenHeight((dipstick or hasLegend) and 20 or 0)
    local source = details.source
    local gun = details.gun
    local controls = gun ~= nil and gun.actionText ~= nil
    -- Keep equal space above and below the source row. The flow gauge
    -- expands above the divider so the two controls stay anchored.
    local gunGap = controls and self:scalePixelToScreenHeight(10) or 0
    local gunHintHeight = gun ~= nil and self:scalePixelToScreenHeight(controls and 30 or 24) + gunGap or 0
    local gunFlowHeight = gun ~= nil and not gun.hideFlow and self:scalePixelToScreenHeight(30) * gun.expansion or 0
    local gunHeight = gunHintHeight + gunFlowHeight
    local sourceTrackHeight = self:scalePixelToScreenHeight(4)
    local sourceHeight = source ~= nil and self:scalePixelToScreenHeight(controls and 14 or 12) or 0
    local sourceGap = source ~= nil and (controls and gunGap or self:scalePixelToScreenHeight(6)) or 0
    local levelColor, levelKey, outside
    if dipstick then
        levelColor = fillColor or ADS_InspectionDialog.getDipstickBarColor(progressValue, details.consumableKey)
        levelKey = progressValue == ADS_ServicePoints.DIPSTICK_MAX_LEVEL and "ads_activity_level_maximum"
            or ADS_ServicePoints.getDipstickLevelKey(progressValue, details.consumableKey)
        outside = progressValue < ADS_Config.getDipstickLevelThresholds(details.consumableKey)
            or progressValue > ADS_ServicePoints.DIPSTICK_MAX_LEVEL
    end

    local percentText = details.valueText or string.format("%d%%", math.floor(progressValue * 100 + 0.5))
    setTextBold(true)
    local percentTextWidth = getTextWidth(percentTextSize, percentText)
    setTextBold(false)
    local badgeText, badgeSize, badgeWidth = nil, nil, 0
    if controls and gun.locked then
        setTextBold(true)
        badgeText, badgeSize = fitActivityTitle(self, gun.badgeText, smallTextSize, self:scalePixelToScreenWidth(98))
        badgeWidth = getTextWidth(badgeSize, badgeText) + self:scalePixelToScreenWidth(29)
        setTextBold(false)
    end
    local badgeSpace = badgeWidth > 0 and badgeWidth + iconTextGap or 0
    local maximumTitleWidth = trackMaxWidth - iconSizeX - iconTextGap - percentGap - percentTextWidth - badgeSpace
    setTextBold(true)
    titleText, textSize = fitActivityTitle(self, titleText, textSize, maximumTitleWidth)
    local titleWidth = getTextWidth(textSize, titleText)
    setTextBold(false)
    local headerWidth = iconSizeX + iconTextGap + titleWidth + percentGap + percentTextWidth
    local trackWidth = math.max(trackMinWidth, headerWidth + badgeSpace)
    local backgroundWidth = trackWidth + paddingX * 2
    local backgroundHeight = paddingY * 2 + iconSizeY + rowGap + trackHeight + labelHeight + sourceGap + sourceHeight + gunHeight
    local backgroundX = 0.5 - backgroundWidth * 0.5
    local backgroundY = (g_hudAnchorBottom or 0.02) + self:scalePixelToScreenHeight(90)
    local contentX = backgroundX + paddingX
    local gunY = backgroundY + paddingY
    local sourceY = gunY + gunHeight
    local labelY = sourceY + sourceHeight + sourceGap
    local trackY = labelY + labelHeight
    local headerY = trackY + trackHeight + rowGap

    self:drawActivityFrame(backgroundX, backgroundY, backgroundWidth, backgroundHeight, levelColor)

    -- Dedicated activity overlays avoid mutating the dashboard's shared icons.
    local icon = self:getActivityIcon(iconName)
    icon:setPosition(contentX, headerY)
    icon:setDimension(iconSizeX, iconSizeY)
    icon:setColor(unpack(style.paper))
    icon:render()

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(style.paper))
    setTextBold(true)
    renderText(contentX + iconSizeX + iconTextGap, headerY + iconSizeY * 0.5, textSize, titleText)
    setTextBold(false)

    if badgeText ~= nil then
        local x = contentX + iconSizeX + iconTextGap * 2 + titleWidth
        local y = headerY + iconSizeY * 0.5
        local half = self:scalePixelToScreenHeight(8)
        self:drawPanelBackground(self.panelBackgroundRounded, x, y - half, badgeWidth, half * 2,
            style.locked, self.activityPanelSlices)
        drawGunSprite(self, 4, x + self:scalePixelToScreenWidth(5), y - self:scalePixelToScreenHeight(6),
            self:scalePixelToScreenWidth(12), self:scalePixelToScreenHeight(12), style.accent)
        setTextBold(true)
        setTextColor(unpack(style.accent))
        renderText(x + self:scalePixelToScreenWidth(21), y, badgeSize, badgeText)
    end
    setTextAlignment(RenderText.ALIGN_RIGHT)
    setTextBold(true)
    setTextColor(unpack(outside and levelColor or style.paper))
    renderText(contentX + trackWidth, headerY + iconSizeY * 0.5, percentTextSize, percentText)
    setTextBold(false)

    local trackX, trackY, snappedWidth, snappedHeight = self:snapScreenRect(contentX, trackY, trackWidth, trackHeight)
    if dipstick then
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        local low, baseline = ADS_ServicePointHud.drawDipstick(trackX, trackY, snappedWidth, progressValue, 1,
            details.consumableKey, trackHeight, levelColor)
        setTextBold(true)
        local status, size = fitActivityTitle(self, g_i18n:getText(levelKey), smallTextSize,
            low - trackX - self:scalePixelToScreenWidth(20))
        setTextColor(unpack(levelColor))
        renderText(trackX, baseline, size, status)
        setTextBold(false)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    else
        style.drawTrackSpan(trackX, trackY, snappedWidth, snappedHeight, 0, 1, style.track)
        if details.segments ~= nil then
            local amount = 0
            for _, segment in ipairs(details.segments) do
                local to = math.min(amount + math.max(tonumber(segment.amount) or 0, 0), 1)
                style.drawTrackSpan(trackX, trackY, snappedWidth, snappedHeight, amount, to, segment.color or style.accent)
                amount = to
            end
        else
            style.drawTrackSpan(trackX, trackY, snappedWidth, snappedHeight, 0, math.min(progressValue, 1), fillColor or style.accent)
        end
        local highlightFrom = tonumber(details.highlightFrom)
        if highlightFrom ~= nil and details.highlightColor ~= nil then
            style.drawTrackSpan(trackX, trackY, snappedWidth, snappedHeight, math.clamp(highlightFrom, 0, 1),
                math.min(progressValue, 1), details.highlightColor)
        end
    end

    if hasLegend and not dipstick then
        local chipSize = self:scalePixelToScreenHeight(7)
        local chipWidth = self:scalePixelToScreenWidth(7)
        local chipGap = self:scalePixelToScreenWidth(4)
        local entryGap = self:scalePixelToScreenWidth(6)
        local chipHeight = self:scalePixelToScreenHeight(15)
        local chipPadding = self:scalePixelToScreenWidth(5)
        local x = contentX
        local legendY = labelY + labelHeight * 0.5
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextColor(unpack(style.paper))
        for _, entry in ipairs(details.legend) do
            local textX = x + chipPadding + chipWidth + chipGap
            local width = textX - x + getTextWidth(smallTextSize, entry.text) + chipPadding
            drawFilledRect(x, legendY - chipHeight * 0.5, width, chipHeight, unpack(style.chip))
            drawFilledRect(x + chipPadding, legendY - chipSize * 0.5, chipWidth, chipSize, unpack(entry.color or style.accent))
            renderText(textX, legendY, smallTextSize, entry.text)
            x = x + width + entryGap
        end
    end

    if source ~= nil then
        -- Label and value take their own width; the bar fills the rest.
        local barGap = self:scalePixelToScreenWidth(10)
        local valueText = source.valueText or ""
        local valueWidth = getTextWidth(smallTextSize, valueText)
        local sourceLabel, sourceLabelSize = fitActivityTitle(self, source.label, smallTextSize,
            self:scalePixelToScreenWidth(source.labelWidth or 150))
        local labelWidth = getTextWidth(sourceLabelSize, sourceLabel)
        local rowCenterY = sourceY + sourceHeight * 0.5
        local barX = contentX + labelWidth + barGap
        local barWidth = math.max(trackWidth - labelWidth - valueWidth - barGap * 2, 0)

        setTextColor(unpack(style.detail))
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(contentX, rowCenterY, sourceLabelSize, sourceLabel)
        setTextAlignment(RenderText.ALIGN_RIGHT)
        setTextColor(unpack(style.paper))
        renderText(contentX + trackWidth, rowCenterY, smallTextSize, valueText)

        if barWidth > 0 then
            local x, y, width, height = self:snapScreenRect(barX, rowCenterY - sourceTrackHeight * 0.5, barWidth, sourceTrackHeight)
            style.drawTrackSpan(x, y, width, height, 0, 1, style.track)
            style.drawTrackSpan(x, y, width, height, 0, math.clamp(tonumber(source.fraction) or 0, 0, 1), source.color or style.accent)
        end
    end

    if gun ~= nil then
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        if controls then
            local lineX, lineY = self:scalePixelToScreenWidth(1), self:scalePixelToScreenHeight(1)
            local dividerY = gunY + gunHintHeight - gunGap - lineY
            local centerY = (backgroundY + dividerY) * 0.5
            local halfWidth = trackWidth * 0.5
            drawFilledRect(contentX, dividerY, trackWidth, lineY, unpack(style.rule))
            drawFilledRect(contentX + halfWidth, centerY - lineY * 9, lineX, lineY * 18, unpack(style.rule))
            local available = halfWidth - self:scalePixelToScreenWidth(10)
            drawGunControl(self, gun, false, contentX + halfWidth * 0.5, centerY, available)
            drawGunControl(self, gun, true, contentX + halfWidth * 1.5, centerY, available)
        elseif gun.modifier then
            drawGunControl(self, gun, true, contentX + trackWidth * 0.5, gunY + gunHintHeight * 0.5, trackWidth)
        end
        local flowY = gunY + gunHintHeight
        if not gun.hideFlow and gun.expansion > 0.75 then
            local flowText = string.format("%d%%  ·  %s", math.floor(gun.percent + 0.5), gun.rateText)
            setTextColor(unpack(style.detail))
            renderText(contentX, flowY + gunFlowHeight - self:scalePixelToScreenHeight(7), smallTextSize,
                g_i18n:getText("ads_gun_flow"))
            setTextAlignment(RenderText.ALIGN_RIGHT)
            setTextColor(unpack(style.paper))
            renderText(contentX + trackWidth, flowY + gunFlowHeight - self:scalePixelToScreenHeight(7), smallTextSize, flowText)
            local x, y, width, height = self:snapScreenRect(contentX, flowY, trackWidth, sourceTrackHeight)
            style.drawTrackSpan(x, y, width, height, 0, 1, style.track)
            style.drawTrackSpan(x, y, width, height, 0, math.clamp(gun.percent / gun.maximum, 0, 1), style.accent)
        end
    end

    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

function ADS_Hud:drawFieldInspectionActivity()
    local progress = self.fieldInspectionActivityProgress
    if progress == nil then
        return
    end

    self:drawActivityPanel(self.fieldInspectionActivityTitle
        or g_i18n:getText("ads_field_inspection_in_progress"), progress,
        self.fieldInspectionActivityIcon or ACTIVITY_INSPECTION_ICON, false)
end

function ADS_Hud:drawHandActivity()
    local activity = self.handActivity
    if activity == nil or self.fieldInspectionActivityProgress ~= nil then
        return
    end

    self:drawActivityPanel(activity.title, activity.progress, activity.iconName or ACTIVITY_PART_ICON, false)
end

-- Bottom-center activity panel while a canister or the oil dispenser gun
-- is poured into a vehicle, while a drum pump fills a canister, and after a
-- grease gun stroke. These show the amount in the receiver (litres / grams)
-- and a thin bar for the source. Vehicle fluids use the inspection dipstick colours;
-- the grease bar is split by grease type, each in its own colour, with the
-- last stroke in a lighter shade.

-- Grease type colours (ADS_Consumables.GREASE_TYPES): universal lithium amber,
-- heavy MoS2 graphite blue, bearing polyurea red.
ADS_Hud.GREASE_TYPE_COLORS = {
    LIZARD = {0.937, 0.624, 0.153, 1},
    ORIGINAL = {0.431, 0.561, 0.710, 1},
    PREMIUM = {0.886, 0.294, 0.290, 1}
}
-- Colour of the source container's bar per fluid.
local POUR_SOURCE_COLORS = {
    chainOil = {0.840, 0.300, 0.034, 1},
    diesel = {0.914, 0.695, 0.262, 1},
    motorOil = {0.788, 0.694, 0.180, 1},
    transmissionHydraulicOil = {0.780, 0.451, 0.200, 1},
    gearOil = {0.880, 0.180, 0.067, 1},
    hydraulicOil = {0.910, 0.800, 0.480, 1},
    coolant = {0.365, 0.792, 0.647, 1},
    usedOil = {0.508, 0.283, 0.117, 1},
    usedFluids = {0.072, 0.396, 0.332, 1}
}
local POUR_SOURCE_LABEL_KEYS = {
    canister = "ads_activity_source_canister",
    dispenser = "ads_activity_source_dispenser",
    fieldServiceSkid = "ads_field_service_skid_name",
    drainCart = "ads_activity_source_drain_cart",
    drainPan = "ads_activity_source_drain_pan",
    skidWaste = "ads_field_service_skid_name"
}
-- Waste transfers share the pump panel and keep the action card below it.
local WASTE_POUR_SOURCES = { drainCart = true, drainPan = true, skidWaste = true }
-- The panel stays up this long after the last pour frame or stroke.
local REFILL_DISPLAY_HOLD_MS = 2000

local function getLighterColor(color)
    color = color or ADS_Hud.COLOR_GAME_GREEN
    return {
        color[1] + (1 - color[1]) * 0.45,
        color[2] + (1 - color[2]) * 0.45,
        color[3] + (1 - color[3]) * 0.45,
        color[4] or 1
    }
end

local function getGreaseTypeShortName(greaseType)
    return g_i18n:getText("ads_grease_type_short_" .. string.lower(greaseType))
end

-- Panel details of a grease stroke: segments by type with the gun's grease
-- last, so the lighter part of the last stroke sits on its own colour.
local function buildGreaseDetails(display)
    local pointGrams = math.max(tonumber(display.pointGrams) or 0, 0)
    if display.isChainOil then
        local ml = ADS_Units.label("ml")
        local color = POUR_SOURCE_COLORS.chainOil
        return {
            valueText = string.format("%s / %s %s", ADS_Units.number(display.level * pointGrams, "ml"),
                ADS_Units.number(pointGrams, "ml"), ml),
            segments = {{amount = display.level, color = color}},
            legend = {{color = color, text = g_i18n:getText("ads_filltype_chain_oil")}},
            highlightFrom = display.levelBefore,
            highlightColor = getLighterColor(color),
            source = {
                label = g_i18n:getText("ads_lever_oiler_name"),
                fraction = display.gunCapacity > 0 and display.gunGrams / display.gunCapacity or 0,
                valueText = ADS_Units.format(display.gunGrams, "ml"),
                color = color
            }
        }
    end
    local gunTier = display.gunTier
    -- Without the vehicle's data the fill is shown as the gun's grease.
    local shares = display.shares or {[gunTier or "ORIGINAL"] = 1}
    local order = {}
    for _, greaseType in ipairs(ADS_Consumables.GREASE_TYPES) do
        if greaseType ~= gunTier then
            table.insert(order, greaseType)
        end
    end
    if gunTier ~= nil then
        table.insert(order, gunTier)
    end

    local segments, legend = {}, {}
    for _, greaseType in ipairs(order) do
        local share = tonumber(shares[greaseType]) or 0
        local color = ADS_Hud.GREASE_TYPE_COLORS[greaseType]
        table.insert(segments, {amount = display.level * share, color = color})
        if share >= 0.005 then
            table.insert(legend, {color = color, text = string.format("%s %d%%",
                getGreaseTypeShortName(greaseType), math.floor(share * 100 + 0.5))})
        end
    end

    local gunColor = ADS_Hud.GREASE_TYPE_COLORS[gunTier or ""]
    local gunCapacity = math.max(tonumber(display.gunCapacity) or 0, 0)
    local gunGrams = math.max(tonumber(display.gunGrams) or 0, 0)
    local gunLabel = gunTier ~= nil
        and string.format(g_i18n:getText("ads_activity_source_grease_gun"), getGreaseTypeShortName(gunTier))
        or g_i18n:getText("ads_activity_source_grease_gun_empty")

    return {
        valueText = string.format(g_i18n:getText("ads_activity_amount_grams"),
            ADS_Units.number(display.level * pointGrams, "g"), ADS_Units.number(pointGrams, "g"), ADS_Units.label("g")),
        segments = segments,
        legend = legend,
        highlightFrom = display.levelBefore,
        highlightColor = gunColor ~= nil and getLighterColor(gunColor) or nil,
        source = {
            label = gunLabel,
            fraction = gunCapacity > 0 and gunGrams / gunCapacity or 0,
            valueText = string.format(g_i18n:getText("ads_activity_source_grams"), ADS_Units.number(gunGrams, "g"), ADS_Units.label("g")),
            color = gunColor
        }
    }
end

local function buildPourDetails(display)
    local capacity = math.max(tonumber(display.capacity) or 0, 0)
    -- Coloured by the level like the dipstick of the pre-shift inspection.
    local fillColor = not display.targetIsTank and ADS_InspectionDialog ~= nil
        and ADS_InspectionDialog.getDipstickBarColor ~= nil
        and ADS_InspectionDialog.getDipstickBarColor(display.level, display.consumableKey) or nil
    local details = {
        consumableKey = display.consumableKey,
        valueText = string.format(g_i18n:getText("ads_activity_amount_liters"),
            ADS_Units.number(display.level * capacity, "l", 1), ADS_Units.number(capacity, "l", 1), ADS_Units.label("l")),
        fillColor = fillColor
    }

    local sourceCapacity = tonumber(display.sourceCapacity) or 0
    local labelKey = POUR_SOURCE_LABEL_KEYS[display.sourceKind or ""]
    if labelKey ~= nil and sourceCapacity > 0 then
        local sourceLiters = math.max(tonumber(display.sourceLiters) or 0, 0)
        -- Waste pumps report the stream material (motorOil or coolant).
        -- Keep the same HUD colours as waste poured from cans and drums.
        local colorKey = display.consumableKey
        if WASTE_POUR_SOURCES[display.sourceKind] then
            colorKey = colorKey == "motorOil" and "usedOil" or "usedFluids"
        end
        details.source = {
            label = string.format(g_i18n:getText(labelKey), ADS_Units.number(sourceCapacity, "l"), ADS_Units.label("l")),
            fraction = sourceLiters / sourceCapacity,
            valueText = string.format(g_i18n:getText("ads_activity_source_liters"),
                ADS_Units.number(sourceLiters, "l", 1), ADS_Units.label("l")),
            color = POUR_SOURCE_COLORS[colorKey]
        }
    end
    return details
end

local function getDrumFillDisplay(previous)
    if ADS_DrumPump == nil then
        return nil
    end

    local item, pallet, fillType, drumLiters, drumCapacity = ADS_DrumPump.getLocalFillDisplay()
    if item == nil then
        return nil
    end

    local capacity = item:getFillUnitCapacity(1)
    local liters = item:getFillUnitFillLevel(1)
    if capacity <= 0 then
        return nil
    end

    if previous ~= nil and previous.isDrumFill and previous.unitSystem == ADS_Units.getSystem()
        and previous.item == item and previous.pallet == pallet
        and previous.fillType == fillType and previous.liters == liters and previous.capacity == capacity
        and previous.drumLiters == drumLiters and previous.drumCapacity == drumCapacity then
        return previous
    end

    local fluid = ADS_Canisters.getContentInfo(fillType)
    local color = fluid ~= nil and POUR_SOURCE_COLORS[fluid.consumableKey] or nil
    local source
    if drumCapacity > 0 then
        local labelKey = ADS_OilBarrels.getLabelKey(fillType)
        labelKey = labelKey ~= nil and "ads_barrel_pallet_" .. labelKey or nil
        source = {
            label = labelKey ~= nil and g_i18n:hasText(labelKey) and g_i18n:getText(labelKey)
                or g_fillTypeManager:getFillTypeTitleByIndex(fillType),
            labelWidth = 210,
            fraction = drumLiters / drumCapacity,
            valueText = string.format(g_i18n:getText("ads_activity_source_liters"),
                ADS_Units.number(drumLiters, "l", 1), ADS_Units.label("l")),
            color = color
        }
    end

    return {
        isDrumFill = true,
        unitSystem = ADS_Units.getSystem(),
        item = item,
        pallet = pallet,
        fillType = fillType,
        liters = liters,
        capacity = capacity,
        drumLiters = drumLiters,
        drumCapacity = drumCapacity,
        level = liters / capacity,
        title = g_i18n:getText("ads_drum_pump_progress"),
        details = {
            valueText = string.format(g_i18n:getText("ads_activity_amount_liters"),
                ADS_Units.number(liters, "l", 1), ADS_Units.number(capacity, "l", 1), ADS_Units.label("l")),
            fillColor = color,
            source = source
        }
    }
end

function ADS_Hud:drawCanisterPour()
    self.gunSupplyInPanel = false
    if ADS_Canisters == nil then
        return
    end

    local now = g_time or 0
    local player = g_localPlayer
    local held
    if player then
        if player.getHeldHandTool then held = player:getHeldHandTool() else held = player.currentHandTool end
    end
    local percent, rate, locked, showAdjustment
    if ADS_OilBarrels ~= nil and ADS_OilBarrels.getGunFlowHud ~= nil then
        percent, rate, locked, showAdjustment = ADS_OilBarrels.getGunFlowHud(held)
    end
    if percent == nil then self.gunGlyphAction = nil end
    local gunPour, pumpPour
    local display = getDrumFillDisplay(self.canisterPourDisplayCache) or ADS_Canisters.getLocalPourDisplay()
    if display == nil and ADS_OilBarrels ~= nil then
        gunPour = ADS_OilBarrels.getLocalPourDisplay()
        display = gunPour
    end
    if display == nil and ADS_OilDrainCart ~= nil then
        pumpPour = ADS_OilDrainCart.getLocalPourDisplay()
        display = pumpPour
    end
    -- The retained transfer belongs to this exact nozzle. Switching tools
    -- must immediately free the corner for the new tool's supply.
    if self.canisterPourDisplayCache and self.canisterPourDisplayCache.gunTool
        and self.canisterPourDisplayCache.gunTool ~= held then
        self.canisterPourDisplayCache = nil
    end
    if display ~= nil then
        if (gunPour or pumpPour) and held and ADS_OilBarrels and held[ADS_OilBarrels.GUN_SPEC] then
            display.gunTool = held
        end
        self.canisterPourDisplayCache = display
        self.canisterPourDisplayEndTime = now + REFILL_DISPLAY_HOLD_MS
    elseif adsHandTools ~= nil and adsHandTools.getLocalGreaseDisplay ~= nil then
        local greaseDisplay = adsHandTools.getLocalGreaseDisplay()
        if greaseDisplay ~= nil then
            greaseDisplay.isLubrication = true
            self.canisterPourDisplayCache = greaseDisplay
            self.canisterPourDisplayEndTime = now + REFILL_DISPLAY_HOLD_MS
        end
    end

    -- The inspection and hand activities own the shared bottom-center panel.
    if self.fieldInspectionActivityProgress ~= nil or self.handActivity ~= nil then
        return
    end

    local maximum = percent ~= nil and ADS_OilBarrels.getGunMaxFlowFactor() * 100 or 100
    if percent ~= nil and (self.gunRate ~= rate or self.gunUnitSystem ~= ADS_Units.getSystem()) then
        self.gunRate, self.gunUnitSystem = rate, ADS_Units.getSystem()
        self.gunRateText = string.format(g_i18n:getText("ads_gun_rate_per_second"),
            ADS_Units.number(rate, "l", 2), ADS_Units.label("l"))
    end
    local previousTime = self.gunFlowHudTime or now
    local elapsed = math.max(now - previousTime, 0)
    self.gunFlowHudTime = now
    local targetExpansion = percent ~= nil and showAdjustment and 1 or 0
    local expansion = self.gunFlowHudExpansion or 0
    local step = elapsed / 180
    if targetExpansion > expansion then
        expansion = math.min(targetExpansion, expansion + step)
    else
        expansion = math.max(targetExpansion, expansion - step)
    end
    self.gunFlowHudExpansion = expansion

    display = self.canisterPourDisplayCache
    if display == nil or now >= self.canisterPourDisplayEndTime or (gunPour == nil and showAdjustment) then
        self.canisterPourDisplayCache = nil
        if percent ~= nil and expansion > 0 then
            local details = {
                valueText = string.format("%d%%  ·  %s", math.floor(percent + 0.5), self.gunRateText),
                gun = {modifier = g_i18n:getText("ads_gun_hud_idle"), wheelText = g_i18n:getText("ads_gun_hud_wheel"),
                    hideFlow = true, expansion = expansion}
            }
            self:drawActivityPanel(g_i18n:getText("ads_gun_flow"), percent / maximum, ACTIVITY_TOP_UP_ICON, false, nil, details)
        end
        return
    end

    -- A paused pour may resume with the same display table after a settings change.
    if not display.isDrumFill and display.unitSystem ~= ADS_Units.getSystem() then
        display.unitSystem = ADS_Units.getSystem()
        display.details = nil
    end
    if display.isLubrication then
        display.details = display.details or buildGreaseDetails(display)
        local icon = display.isChainOil and adsHandTools.CHAIN_ACTIVITY_ICON or ACTIVITY_LUBRICATION_ICON
        self:drawActivityPanel(display.title, display.level, icon, false, nil, display.details)
        return
    end

    if display.isDrumFill then
        self:drawActivityPanel(display.title, display.level, ACTIVITY_TOP_UP_ICON, false,
            display.details.fillColor, display.details)
        return
    end

    display.details = display.details or buildPourDetails(display)
    self.gunSupplyInPanel = display.gunTool ~= nil and display.details.source ~= nil
    if gunPour ~= nil and percent ~= nil then
        local gun = self.gunPanel or {}
        self.gunPanel = gun
        gun.locked = locked
        gun.actionText = g_i18n:getText(locked and "ads_gun_hud_stop" or "ads_gun_hud_controls")
        gun.wheelText = g_i18n:getText("ads_gun_hud_wheel")
        gun.badgeText = locked and g_i18n:getText("ads_gun_hud_locked") or nil
        gun.percent, gun.maximum, gun.rateText = percent, maximum, self.gunRateText
        gun.expansion = expansion
        display.details.gun = gun
    else
        display.details.gun = nil
    end
    local isWastePump = WASTE_POUR_SOURCES[display.sourceKind or ""] == true
    local titleKey = isWastePump and (display.consumableKey == "motorOil" and "ads_waste_pump_progress_oil" or "ads_waste_pump_progress_coolant")
        or POUR_ACTIVITY_TITLE_KEYS[display.consumableKey] or "ads_canister_pour"
    self:drawActivityPanel(g_i18n:getText(titleKey), display.level, ACTIVITY_TOP_UP_ICON,
        not isWastePump and not display.targetIsTank, display.details.fillColor, display.details)
end

-- =====================================================================================
--                              HAND ACTION HINT
-- =====================================================================================

-- Keep the game's arbitration and resolved controls. Only the winning ADS
-- interaction gets a card. Tools and vehicles own their existing target scans.

local HAND_ACTION_HINT_LIFETIME_MS = 250

do
    local function actionBlocked(hud, keepDuringWastePump)
        local native = g_currentMission and g_currentMission.hud
        if not native or native.isVisible == false or (native.ingameMessage and native.ingameMessage:getVisible())
            or (g_gui and g_gui:getIsGuiVisible()) then return true end
        local notification = hud.notificationPanel
        if notification ~= nil and notification.isVisible and notification.text ~= nil
            and (g_time or 0) < (notification.endTime or 0) then
            return true
        end
        local pour = hud.canisterPourDisplayCache
        return hud.fieldInspectionActivityProgress ~= nil or hud.handActivity ~= nil
            or (pour ~= nil and not (keepDuringWastePump and WASTE_POUR_SOURCES[pour.sourceKind or ""]))
    end

    --- Submit every frame, like the game's attach context. A separate target
    --- avoids extracting a vehicle name from a translated sentence.
    local function submitActionContext(text, iconPath, inputAction, actionText, keepDuringWastePump, targetName, isDriver)
        if text == nil or text == "" or inputAction == nil or ContextActionDisplay == nil then return end
        if ADS_Utils and ADS_Utils.isHeadlessServer and ADS_Utils.isHeadlessServer() then return end
        local hud = ADS_Main and ADS_Main.hud
        local native = g_currentMission and g_currentMission.hud
        local display = native and native.contextActionDisplay
        if not hud or not display or actionBlocked(hud, keepDuringWastePump) then return end

        local priority = isDriver and HUD.CONTEXT_PRIORITY.MEDIUM or HUD.CONTEXT_PRIORITY.LOW
        local title = actionText or text
        display:setContext(inputAction, ContextActionDisplay.CONTEXT_ICON.ATTACH, text, priority, title)
        -- Remember only an accepted context. Another native interaction may win
        -- later in this frame; the draw hook checks ownership again.
        if display.contextAction == inputAction and display.text == utf8ToUpper(text)
            and display.contextPriority == priority and display.actionText == utf8ToUpper(title) then
            hud.handActionContext = hud.handActionContext or {}
            local context = hud.handActionContext
            context.display = display
            context.priority, context.isDriver = priority, isDriver
            context.inputAction = inputAction
            context.text = display.text
            context.actionText = display.actionText
            context.iconPath = iconPath
            context.title = title
            local target = targetName or text
            context.target = target ~= "" and target ~= title and target or nil
            context.keepDuringWastePump = keepDuringWastePump
            context.refreshed = g_time
        end
    end

    function ADS_Hud.showHandActionContext(text, iconPath, inputAction, actionText, keepDuringWastePump, targetName)
        submitActionContext(text, iconPath, inputAction, actionText, keepDuringWastePump, targetName, false)
    end

    function ADS_Hud.showDriverActionContext(text, iconPath, inputAction, actionText)
        submitActionContext(text, iconPath, inputAction, actionText, nil, nil, true)
    end

    -- Reuse the game's button and key renderers with private overlays so the
    -- animated tint never leaks into refuelling, attaching or another mod.
    local function actionControls(hud, controls, sx, sy)
        local height = 26 * sy
        if #controls.buttons > 0 then
            hud.actionButtons = hud.actionButtons or GlyphButtonOverlay.new()
            hud.actionButtons:setMinWidth(26 * sx)
            return hud.actionButtons, hud.actionButtons:getButtonWidth(controls.buttons, controls.isComboButtonMapping, false, height)
        end
        if #controls.keys == 0 then return nil, 0 end
        hud.actionKeys = hud.actionKeys or ButtonOverlay.new()
        hud.actionKeys:setMinWidth(26 * sx)
        local width = (#controls.keys - 1) * 3 * sx
        for i = 1, #controls.keys do
            width = width + hud.actionKeys:getButtonWidth(controls.keys[i], height)
        end
        return hud.actionKeys, width
    end

    local function layoutAction(hud, row, sx, sy, buttonWidth)
        -- Leave room for both keys of the station binding without squeezing the amount.
        local compact = row.isDriver and buttonWidth > 35 * sx
        local left = (row.iconPath and (compact and 52 or 54) or 16) * sx
        local gap = (compact and 9 or 12) * sx
        local padding = left + 12 * sx + (buttonWidth > 0 and buttonWidth + 2 * gap or 0)
        local room = math.max(sx, math.min(392 * sx, 0.9) - padding)
        if row.room == room and row.scale == sy and row.leftInset == left and row.keyGap == gap
            and row.lastTitle == row.title and row.lastTarget == row.target and row.lastDriver == row.isDriver then return end
        row.room, row.scale, row.lastTitle, row.lastTarget = room, sy, row.title, row.target
        row.leftInset, row.keyGap, row.lastDriver = left, gap, row.isDriver
        local titleSize = (compact and 15 or 16) * sy
        setTextBold(true)
        local lines = hud:wrapNotificationText(row.title, room, titleSize)
        row.first, row.firstSize = fitActivityTitle(hud, lines[1], titleSize, room)
        local width = getTextWidth(row.firstSize, row.first)
        row.second = nil
        if #lines > 1 then
            row.second, row.secondSize = fitActivityTitle(hud, table.concat(lines, " ", 2), titleSize, room)
            width = math.max(width, getTextWidth(row.secondSize, row.second))
        end
        setTextBold(false)
        if row.target then
            row.detail, row.detailSize = fitActivityTitle(hud, row.target, 14 * sy, room)
            -- When the fluid name is unusually long, keep the transfer amount visible.
            if row.isDriver and row.detail ~= row.target then
                local fluid, amount = row.target:match("^(.*) · (.+)$")
                if amount then
                    local remaining = room - getTextWidth(row.detailSize, " · " .. amount)
                    if remaining > getTextWidth(row.detailSize, "...") then
                        row.detail = fitActivityTitle(hud, fluid, row.detailSize, remaining) .. " · " .. amount
                    else
                        row.detail, row.detailSize = fitActivityTitle(hud, amount, row.detailSize, room)
                    end
                end
            end
            width = math.max(width, getTextWidth(row.detailSize, row.detail))
        end
        row.width = width + padding
        row.height = math.max(48, 40 + (row.second and 19 or 0) + (row.target and 20 or 0)) * sy
    end

    local function drawAction(hud, row)
        local config, now = ADS_Config.HUD, g_time
        local style, display, controls = ACTIVITY_STYLE, row.display, row.controls
        -- Tool draw callbacks can run on either side of the native HUD pass.
        -- Reverse a partial fade in place if the player immediately looks back.
        local dt = math.max(0, now - (row.lastDraw or now))
        local active = display.text ~= nil and row.refreshed >= (row.lastDraw or now)
        local delta = active and dt / config.NOTIFICATION_FADE_IN_MS or -dt / config.NOTIFICATION_FADE_OUT_MS
        local alpha = math.max(0, math.min(1, (row.progress or 0) + delta))
        row.lastDraw, row.progress = now, alpha
        row.top = nil
        if alpha <= 0 then return end
        alpha = alpha * (2 - alpha)
        local sx, sy = display:scalePixelValuesToScreenVector(1, 1)
        local button, buttonWidth = actionControls(hud, controls, sx, sy)
        layoutAction(hud, row, sx, sy, buttonWidth)
        local center, bottom = display:getPosition()
        local x, y = center - row.width * 0.5, bottom + 6 * sy * alpha
        local mid, left = y + row.height * 0.5, x + row.leftInset
        local accent, paper, detail = style.accent, style.paper, style.detail
        hud:drawActivityFrame(x, y, row.width, row.height, accent, alpha, row)
        if row.iconPath then
            local icon = hud:getModIcon(row.iconPath)
            icon:setDimension(27 * sx, 27 * sy)
            icon:setPosition(x + 16 * sx, mid - 13.5 * sy)
            icon:setColor(accent[1], accent[2], accent[3], alpha)
            icon:render()
        end
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextBold(true)
        setTextColor(paper[1], paper[2], paper[3], alpha)
        local line = mid + ((row.target and 10 or 0) + (row.second and 9.5 or 0)) * sy
        renderText(left, line, row.firstSize, row.first)
        if row.second then
            line = line - 19 * sy
            renderText(left, line, row.secondSize, row.second)
        end
        setTextBold(false)
        if row.target then
            setTextColor(detail[1], detail[2], detail[3], alpha)
            renderText(left, line - 20 * sy, row.detailSize, row.detail)
        end
        setTextColor(1, 1, 1, 1)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BASELINE)
        if button then
            local bx, by = x + row.width - 12 * sx - buttonWidth, mid - 13 * sy
            drawFilledRect(bx - row.keyGap, mid - 14 * sy, 1 / g_screenWidth, 28 * sy,
                style.rule[1], style.rule[2], style.rule[3], alpha)
            button:setColor(accent[1], accent[2], accent[3], alpha, style.chip[1], style.chip[2], style.chip[3], alpha)
            if #controls.buttons > 0 then
                button:renderButton(controls.buttons, controls.isComboButtonMapping, false, bx, by, 26 * sy)
            else
                for i = #controls.keys, 1, -1 do
                    local key = controls.keys[i]
                    button:renderButton(key, bx, by, 26 * sy, true)
                    bx = bx + button:getButtonWidth(key, 26 * sy) + 3 * sx
                end
            end
        end
    end

    -- A reset can remove the native display before the fade finishes. Retain
    -- only its last visual controls, never an input event or a target vehicle.
    function ADS_Hud:drawReleasedHandAction()
        local row = self.handActionContext
        local display = g_currentMission.hud.contextActionDisplay
        if display ~= row.display then self.handActionContext = nil; return end
        if display.text ~= nil then return end
        if not row.controls or row.progress <= 0 or g_time - row.refreshed > ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS
            or actionBlocked(self, row.keepDuringWastePump) then
            self.handActionContext = nil
            return
        end
        drawAction(self, row)
    end

    local function drawHandActionContext(display, superFunc, ...)
        local hud = ADS_Main ~= nil and ADS_Main.hud or nil
        local context = hud ~= nil and hud.handActionContext or nil
        if not context or display ~= context.display or display.text == nil then return superFunc(display, ...) end
        if display.contextPriority ~= context.priority or display.contextAction ~= context.inputAction
            or display.text ~= context.text or display.actionText ~= context.actionText then
            hud.handActionContext = nil
            return superFunc(display, ...)
        end
        if actionBlocked(hud, context.keepDuringWastePump) or (display.getVisible and not display:getVisible()) then
            context.lastDraw, context.progress, context.controls, context.top = nil, nil, nil, nil
            return
        end
        if display.controls and ButtonOverlay and GlyphButtonOverlay then
            context.controls = display.controls
            return drawAction(hud, context)
        end
        -- Alternate context displays without resolved controls own their layout.
        if not context.iconPath then return superFunc(display, ...) end
        local originalIcon = display.iconOverlay
        local icon = hud:getModIcon(context.iconPath)
        -- Equal normalized dimensions stretch with the screen's aspect ratio.
        -- Scale a pixel square through the native display, including its HUD scale.
        local width, height = display:scalePixelValuesToScreenVector(48, 48)
        icon:setDimension(width, height)
        icon:setColor(unpack(HUD.COLOR.ACTIVE))
        display.iconOverlay = icon
        superFunc(display, ...)
        display.iconOverlay = originalIcon
    end

    if ContextActionDisplay ~= nil and ContextActionDisplay.draw ~= nil then
        ContextActionDisplay.draw = Utils.overwrittenFunction(ContextActionDisplay.draw, drawHandActionContext)
    end
end

--- iconPath (optional): icon file relative to the mod directory.
--- textColor (optional): RGBA text colour; ordinary explanations stay white.
function ADS_Hud.setHandActionHint(text, iconPath, textColor)
    if ADS_Main == nil or ADS_Main.hud == nil then
        return
    end

    local hud = ADS_Main.hud
    if text == nil or text == "" then
        hud.handActionHint = nil
        hud.handActionHintIcon = nil
        hud.handActionHintColor = nil
        return
    end

    hud.handActionHint = text
    hud.handActionHintIcon = iconPath
    hud.handActionHintColor = textColor
    hud.handActionHintEndTime = (g_time or 0) + HAND_ACTION_HINT_LIFETIME_MS
end

-- Hint and activity panels share overlays for the same mod-relative path.
-- Workshop icons also accept a plain file name.
function ADS_Hud:getModIcon(relativePath)
    local icon = self.activityIcons[relativePath]
    if icon == nil then
        icon = Overlay.new(self.modDirectory .. relativePath, 0, 0, 0, 0)
        self.activityIcons[relativePath] = icon
    end
    return icon
end

function ADS_Hud.clearHandActionHint()
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud.handActionHint = nil
        ADS_Main.hud.handActionHintIcon = nil
        ADS_Main.hud.handActionHintColor = nil
    end
end

function ADS_Hud:drawHandActionHint()
    local text = self.handActionHint
    if text == nil then
        return
    end

    if (g_time or 0) >= (self.handActionHintEndTime or 0) then
        self.handActionHint = nil
        return
    end

    local notification = self.notificationPanel
    if notification ~= nil and notification.isVisible and notification.text ~= nil
        and (g_time or 0) < (notification.endTime or 0) then
        return
    end

    if self.fieldInspectionActivityProgress ~= nil or self.handActivity ~= nil
        or self.canisterPourDisplayCache ~= nil then
        return
    end

    -- Same metrics as the activity panel header (icon 24 px, gap 8 px).
    local textSize = self:scalePixelToScreenHeight(13)
    local iconSizeX = self:scalePixelToScreenWidth(24)
    local iconSizeY = self:scalePixelToScreenHeight(24)
    local iconTextGap = self:scalePixelToScreenWidth(8)
    local paddingX = self:scalePixelToScreenWidth(14)
    local paddingY = self:scalePixelToScreenHeight(10)
    local maximumTextWidth = self:scalePixelToScreenWidth(400)
    local iconPath = self.handActionHintIcon
    local iconBlockWidth = iconPath ~= nil and (iconSizeX + iconTextGap) or 0

    setTextBold(false)
    text, textSize = fitActivityTitle(self, text, textSize, maximumTextWidth - iconBlockWidth)
    local textWidth = getTextWidth(textSize, text)
    local backgroundWidth = iconBlockWidth + textWidth + paddingX * 2
    local backgroundHeight = iconSizeY + paddingY * 2
    local backgroundX = 0.5 - backgroundWidth * 0.5
    local backgroundY = (g_hudAnchorBottom or 0.02) + self:scalePixelToScreenHeight(90)
    local contentX = backgroundX + paddingX
    local contentY = backgroundY + paddingY

    self:drawActivityFrame(backgroundX, backgroundY, backgroundWidth, backgroundHeight, self.handActionHintColor)

    if iconPath ~= nil then
        local icon = self:getModIcon(iconPath)
        icon:setPosition(contentX, contentY)
        icon:setDimension(iconSizeX, iconSizeY)
        icon:setColor(unpack(iconPath == ADS_Hud.TOOL_WARNING_ICON and ADS_Hud.TOOL_WARNING_COLOR or ACTIVITY_STYLE.paper))
        icon:render()
    end

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    if self.handActionHintColor ~= nil and iconPath ~= ADS_Hud.TOOL_WARNING_ICON then
        setTextColor(unpack(self.handActionHintColor))
    else
        setTextColor(unpack(ACTIVITY_STYLE.paper))
    end
    renderText(contentX + iconBlockWidth, contentY + iconSizeY * 0.5, textSize, text)

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                              NOTIFICATION PANEL
-- =====================================================================================

-- Report acceptance so callers can defer progress when the HUD is unavailable.
function ADS_Hud.showNotification(text, durationMs, title, playSound, kind)
    if ADS_Main ~= nil and ADS_Main.hud ~= nil and type(ADS_Main.hud.setNotification) == "function" then
        return ADS_Main.hud:setNotification(text, durationMs, title, playSound, kind)
    end
    return false
end

-- A press and the first update of a held tool can report the same restriction.
function ADS_Hud.showToolNotice(text, durationMs, kind)
    if ADS_Utils.isHeadlessServer() then return end
    local hud = ADS_Main and ADS_Main.hud
    local panel = hud and hud.notificationPanel
    local active = panel and panel.isVisible and g_time < panel.endTime
    kind = kind or "warning"
    if active and not panel.isPersistent and panel.kind == kind and panel.text == text
        and g_time < panel.endTime - panel.fadeOutMs then return end
    if ADS_Hud.showNotification(text, durationMs, nil, nil, kind) then return end
    if g_currentMission ~= nil then ADS_Utils.showWarning(text, durationMs, kind) end
end

function ADS_Hud.hideNotification(transientOnly)
    local hud = ADS_Main and ADS_Main.hud
    if not hud or (transientOnly and hud.notificationPanel and hud.notificationPanel.isPersistent) then return end
    hud:clearNotification()
end

function ADS_Hud:setNotification(text, durationMs, title, playSound, kind)
    local panel = self.notificationPanel
    if panel == nil then return false end
    -- Locale-dependent %s can match individual bytes inside UTF-8 characters.
    local normalizedText = tostring(text or ""):gsub("[ \t\r\n\f\v]+", " "):gsub("^ ", ""):gsub(" $", "")
    local normalizedTitle = tostring(title or ""):gsub("[ \t\r\n\f\v]+", " "):gsub("^ ", ""):gsub(" $", "")
    local parsedDurationMs = tonumber(durationMs)

    if normalizedText == "" then
        self:clearNotification()
        return false
    end

    -- The tutorial has already been recorded as shown. Keep its original timing,
    -- input and closing animation even when a workshop reports a cancellation.
    local persistent = parsedDurationMs ~= nil and parsedDurationMs <= 0
    if not persistent and panel.isVisible and panel.isPersistent and g_time < panel.endTime then
        if normalizedTitle ~= "" then normalizedText = normalizedTitle .. " — " .. normalizedText end
        self:addWarning(normalizedText, parsedDurationMs or 3000, kind)
        return true
    end

    panel.title = normalizedTitle ~= "" and normalizedTitle or nil
    panel.startedAt = g_time
    panel.lift, panel.liftTarget = nil, nil
    panel.kind = kind or ((panel.title or (parsedDurationMs and parsedDurationMs <= 0)) and "info" or "warning")
    panel.text = normalizedText
    panel.isPersistent = persistent
    panel.endTime = panel.isPersistent
        and (g_time + math.max(panel.persistentDurationMs or 25000, 0))
        or (g_time + math.max(parsedDurationMs or 3000, 0))
    -- Include both transitions in the original lifetime, even for brief notices.
    local halfLife = (panel.endTime - g_time) * 0.5
    panel.fadeInMs = math.min(ADS_Config.HUD.NOTIFICATION_FADE_IN_MS, halfLife)
    panel.fadeOutMs = math.min(ADS_Config.HUD.NOTIFICATION_FADE_OUT_MS, halfLife)
    panel.isVisible = true

    if playSound and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.notification")
    end
    return true
end

function ADS_Hud:clearNotification()
    local panel = self.notificationPanel
    if panel.isVisible and g_time < panel.endTime then
        -- Reverse an unfinished entrance from its current opacity. Repeated
        -- dismissal cannot restart an exit or extend the original deadline.
        local fraction = math.min(1, (g_time - panel.startedAt) / panel.fadeInMs)
        panel.endTime = math.min(panel.endTime, g_time + fraction * panel.fadeOutMs)
        if panel.endTime > g_time then return end
    end
    panel.title = nil
    panel.text = nil
    panel.layout, panel.kind, panel.startedAt = nil, nil, nil
    panel.lift, panel.liftTarget = nil, nil
    panel.mouseX, panel.mouseY = nil, nil
    panel.endTime = 0
    panel.isVisible = false
    panel.isPersistent = false
end

function ADS_Hud:getNotificationGamepadState()
    if getNumOfGamepads == nil or getInputButton == nil then
        return false
    end

    local numGamepads = getNumOfGamepads()
    for gamepadId = 0, numGamepads - 1 do
        if getInputButton(ADS_Hud.NOTIFICATION_GAMEPAD_CLOSE_BUTTON, gamepadId) > 0 then
            return true
        end
    end

    return false
end

function ADS_Hud:updateNotificationMouseInput()
    local isMouseDown = Input.isMouseButtonPressed ~= nil and Input.isMouseButtonPressed(Input.MOUSE_BUTTON_LEFT)
    local isGamepadDown = self:getNotificationGamepadState()
    local isClosable = self:hasClosableNotification()

    if g_gui ~= nil and g_gui:getIsGuiVisible() then
        self.notificationMouseButtonDownLast = isMouseDown
        self.notificationGamepadButtonDownLast = isGamepadDown
        return
    end

    if isClosable and isMouseDown and not self.notificationMouseButtonDownLast then
        self:closePersistentNotification()
        self.notificationMouseButtonDownLast = true
        self.notificationGamepadButtonDownLast = isGamepadDown
        return
    end

    if isClosable and isGamepadDown and not self.notificationGamepadButtonDownLast then
        self:closePersistentNotification()
        self.notificationMouseButtonDownLast = isMouseDown
        self.notificationGamepadButtonDownLast = true
        return
    end

    self.notificationMouseButtonDownLast = isMouseDown
    self.notificationGamepadButtonDownLast = isGamepadDown
end

function ADS_Hud:hasClosableNotification()
    local panel = self.notificationPanel

    return panel ~= nil and panel.isVisible and panel.isPersistent and g_time < panel.endTime - panel.fadeOutMs
end

function ADS_Hud:closePersistentNotification()
    if not self:hasClosableNotification() then
        return false
    end

    self:clearNotification()

    return true
end

function ADS_Hud:wrapNotificationText(text, maxWidth, textSize)
    local lines = {}
    local currentLine = ""

    for word in tostring(text or ""):gmatch("[^ ]+") do
        local candidate = currentLine == "" and word or (currentLine .. " " .. word)

        if currentLine == "" or getTextWidth(textSize, candidate) <= maxWidth then
            currentLine = candidate
        else
            table.insert(lines, currentLine)
            currentLine = word
        end
    end

    if currentLine ~= "" then
        table.insert(lines, currentLine)
    end

    if #lines == 0 then
        table.insert(lines, "")
    end

    return lines
end

function ADS_Hud:getNotificationCloseGlyph(glyphWidth, glyphHeight)
    if g_inputDisplayManager == nil or InputGlyphElement == nil or InputAction == nil or InputAction.ADS_CLOSE_NOTIFICATION == nil then
        return nil
    end

    local create = self.notificationCloseGlyph == nil or self.notificationCloseGlyph.baseWidth ~= glyphWidth
        or self.notificationCloseGlyph.baseHeight ~= glyphHeight
    if create then
        if self.notificationCloseGlyph then self.notificationCloseGlyph:delete() end
        self.notificationCloseGlyph = InputGlyphElement.new(g_inputDisplayManager, glyphWidth, glyphHeight)
    end

    local inputMode = g_inputBinding ~= nil and g_inputBinding:getInputHelpMode() or nil
    if create or self.notificationCloseGlyphInputMode ~= inputMode then
        self.notificationCloseGlyph:setAction(InputAction.ADS_CLOSE_NOTIFICATION, nil, nil, true)
        self.notificationCloseGlyphHover = nil
        self.notificationCloseGlyphInputMode = inputMode
    end

    return self.notificationCloseGlyph
end

function ADS_Hud:snapScreenRect(x, y, width, height)
    local snappedX = math.floor(x * g_screenWidth + 0.5) / g_screenWidth
    local snappedY = math.floor(y * g_screenHeight + 0.5) / g_screenHeight
    local snappedWidth = math.max(math.floor(width * g_screenWidth + 0.5) / g_screenWidth, 1 / g_screenWidth)
    local snappedHeight = math.max(math.floor(height * g_screenHeight + 0.5) / g_screenHeight, 1 / g_screenHeight)

    return snappedX, snappedY, snappedWidth, snappedHeight
end

function ADS_Hud:renderPanelQuad(texturePath, x, y, width, height, color, uvs, sliceCache)
    if texturePath == nil or width <= 0 or height <= 0 then
        return
    end

    local overlay = sliceCache ~= nil and sliceCache[uvs] or nil
    if overlay == nil then
        overlay = Overlay.new(texturePath, x, y, width, height)
        if uvs ~= nil then
            overlay:setUVs(GuiUtils.getUVs(uvs, {ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE, ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE}))
            if sliceCache ~= nil then
                sliceCache[uvs] = overlay
            end
        end
    else
        overlay:setPosition(x, y)
        overlay:setDimension(width, height)
    end

    overlay:setColor(color[1], color[2], color[3], color[4] or 1)
    overlay:render()
end

function ADS_Hud:drawPanelBackground(texturePath, x, y, width, height, color, sliceCache, cornerInset)
    local panelColor = color or {0, 0, 0, 0.7}
    if texturePath == nil then
        return
    end

    local panelX, panelY, panelWidth, panelHeight = self:snapScreenRect(x, y, width, height)
    local inset = cornerInset or 0
    local cornerWidth = math.min(
        math.max(1, math.floor(self:scalePixelToScreenWidth(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenWidth + 0.5) - inset) / g_screenWidth,
        panelWidth * 0.5
    )
    local cornerHeight = math.min(
        math.max(1, math.floor(self:scalePixelToScreenHeight(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenHeight + 0.5) - inset) / g_screenHeight,
        panelHeight * 0.5
    )
    local leftX = panelX
    local centerX = panelX + cornerWidth
    local rightX = panelX + panelWidth - cornerWidth
    local bottomY = panelY
    local centerY = panelY + cornerHeight
    local topY = panelY + panelHeight - cornerHeight
    local centerWidth = math.max(rightX - centerX, 0)
    local centerHeight = math.max(topY - centerY, 0)
    local uv = ADS_Hud.ROUNDED_PANEL_UV

    self:renderPanelQuad(texturePath, leftX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomLeft, sliceCache)
    self:renderPanelQuad(texturePath, centerX, bottomY, centerWidth, cornerHeight, panelColor, uv.bottom, sliceCache)
    self:renderPanelQuad(texturePath, rightX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomRight, sliceCache)

    self:renderPanelQuad(texturePath, leftX, centerY, cornerWidth, centerHeight, panelColor, uv.left, sliceCache)
    self:renderPanelQuad(texturePath, centerX, centerY, centerWidth, centerHeight, panelColor, uv.center, sliceCache)
    self:renderPanelQuad(texturePath, rightX, centerY, cornerWidth, centerHeight, panelColor, uv.right, sliceCache)

    self:renderPanelQuad(texturePath, leftX, topY, cornerWidth, cornerHeight, panelColor, uv.topLeft, sliceCache)
    self:renderPanelQuad(texturePath, centerX, topY, centerWidth, cornerHeight, panelColor, uv.top, sliceCache)
    self:renderPanelQuad(texturePath, rightX, topY, cornerWidth, cornerHeight, panelColor, uv.topRight, sliceCache)
end

ACTIVITY_STYLE.notices = {
    info = {icon = "images/icons/mod/hudInfo.dds", color = ACTIVITY_STYLE.accent},
    warning = {icon = ADS_Hud.TOOL_WARNING_ICON, color = ADS_Hud.TOOL_WARNING_COLOR},
    stopped = {icon = "images/icons/workshop/workshop_status_fault.dds", color = {1, 0.36, 0.27}}
}
ACTIVITY_STYLE.notices.funds = {icon = "images/icons/workshop/workshop_total_cost.dds", color = ACTIVITY_STYLE.notices.stopped.color}

-- Wrap once per message or scale change. Reserve icon space beside the title
-- for hints and beside the whole message for short, untitled notifications.
function ACTIVITY_STYLE.noticeLayout(hud, panel, sx, sy, heightLimit)
    local layout = panel.layout
    local titleSize = (hud.text.headerSize * 1080 + 2) * sy
    local size = (hud.text.normalSize * 1080 + 4) * sy
    local width = math.min(0.9, heightLimit and layout.width * 1.25 or panel.width * sx)
    if not heightLimit and layout and layout.title == panel.title and layout.text == panel.text and layout.baseWidth == panel.width
        and layout.size == size and layout.titleSize == titleSize and layout.sx == sx and layout.sy == sy
        and layout.persistent == panel.isPersistent then return layout end
    setTextBold(true)
    local confirm = panel.isPersistent and g_i18n:getText("ads_notification_confirm") or nil
    local confirmWidth = confirm and getTextWidth(14 * sy, confirm) or 0
    local titleStep, step = titleSize * 1.22, size * 1.38
    local titles, lines, header, body, height
    -- Use the actual wrap count so a short translation stays compact.
    local longWidth = math.min(0.9, (panel.width + 80) * sx)
    -- At high HUD scales give long translations more width before they reach the top edge.
    while true do
        local content, compact = width - 42 * sx, width - 82 * sx
        setTextBold(true)
        titles = panel.title and hud:wrapNotificationText(panel.title, compact, titleSize) or {}
        setTextBold(false)
        lines = hud:wrapNotificationText(panel.text, panel.title and content or compact, size)
        header = panel.title and math.max(28 * sy, #titles * titleStep) + 9 * sy or 0
        body = math.max(#lines * step, panel.title and 0 or 28 * sy)
        height = 28 * sy + header + body + (confirm and 58 * sy or 0)
        if #lines > 4 and width < longWidth then
            width = longWidth
        elseif height > (heightLimit or 0.82) and width < 0.9 then
            width = math.min(0.9, width * math.max(1.25, height / (heightLimit or 0.75)))
        else
            break
        end
    end
    layout = {title = panel.title, text = panel.text, width = width, baseWidth = panel.width, size = size, titleSize = titleSize,
        sx = sx, sy = sy, titles = titles, lines = lines, header = header, body = body, step = step,
        titleStep = titleStep, persistent = panel.isPersistent, confirm = confirm, confirmWidth = confirmWidth,
        height = height}
    panel.layout = layout
    return layout
end

-- The native entry label is baseline-aligned. Read its live bounds only while
-- a notification is on screen. Entering a vehicle alone does not imply a label.
function ACTIVITY_STYLE.vehicleNameTop(x, width, panelTop, sy)
    local hud = g_currentMission and g_currentMission.hud
    if not hud or hud.isMenuVisible or hud.isVisible == false then return nil end
    local name = hud.vehicleNameDisplay
    local baseline, height
    if name and name.getVisible and name.getPosition then
        if not name:getVisible() or name.text == "" or (name.getAlpha and name:getAlpha() <= 0)
            or (name.textColor and name.textColor[4] == 0) then return nil end
        local anchorX, anchorY = name:getPosition()
        if anchorY and anchorY >= panelTop then return nil end
        local textWidth, textHeight
        if name.getDimension then textWidth, textHeight = name:getDimension() end
        if anchorX and textWidth and textWidth > 0 then
            local left = anchorX - textWidth * 0.5
            if name.textAlignment == RenderText.ALIGN_LEFT then left = anchorX
            elseif name.textAlignment == RenderText.ALIGN_RIGHT then left = anchorX - textWidth end
            if left >= x + width or left + textWidth <= x then return nil end
        end
        baseline = anchorY
        height = math.max(name.screenTextSize or 0, textHeight or 0)
    elseif not hud.currentVehicleName or hud.currentVehicleName == "" or (hud.vehicleNameTextTime or 0) <= 0 then
        return nil
    end
    local context, popup = hud.contextActionDisplay, hud.popupMessage
    if (context and context.getVisible and context:getVisible())
        or (popup and popup.getVisible and popup:getVisible()) then return nil end
    if not height or height <= 0 then
        height = (HUD and HUD.TEXT_SIZE and HUD.TEXT_SIZE.VEHICLE_NAME or 36) * sy
    end
    return (baseline or g_safeFrameOffsetY or g_hudAnchorBottom or 0.02) + height + 10 * sy
end

function ACTIVITY_STYLE.noticePosition(hud, panel, layout, sy)
    local style = ACTIVITY_STYLE
    local w, h = layout.width, layout.height
    local x = (1 - w) * 0.5
    local base = math.max(g_hudAnchorBottom or 0.02, panel.y + 0.018 - h * 0.5)
    local y = math.max(base, style.vehicleNameTop(x, w, base + h, sy) or 0)
    y = style.clearPanel(hud.workBounds, x, y, w, h, 12 * sy)
    y = style.clearPanel(hud.heldSupply, x, y, w, h, 12 * sy)
    return x, base, y
end

function ADS_Hud:drawNotificationPanel()
    local panel = self.notificationPanel
    if panel then panel.top = nil end
    if not panel or not panel.isVisible or not panel.text then return end
    if g_time >= panel.endTime then
        self:clearNotification()
        return
    end

    local progress = math.min(1, (g_time - panel.startedAt) / panel.fadeInMs, (panel.endTime - g_time) / panel.fadeOutMs)
    if progress <= 0 then return end
    local alpha = progress * progress * (3 - 2 * progress)
    local style = ACTIVITY_STYLE
    local notice = style.notices[panel.kind] or style.notices.info
    local tone = notice.color
    local sx, sy = self:scalePixelValuesToScreenVector(1, 1)
    local layout = style.noticeLayout(self, panel, sx, sy)
    local x, base, target = style.noticePosition(self, panel, layout, sy)
    -- Widen only if the lifted translation would run off screen. Retain the
    -- wider wrap for this message so changing progress cannot oscillate the text.
    local ceiling = 1 - 10 * sy
    while target + layout.height > ceiling and layout.width < 0.9 do
        layout = style.noticeLayout(self, panel, sx, sy, math.max(0.01, ceiling - target))
        x, base, target = style.noticePosition(self, panel, layout, sy)
    end
    local width, height = layout.width, layout.height
    local y = math.min(style.settle(panel, base, target), math.max(base, ceiling - height))
    -- Settle from above so even bottom-anchored cards stay clear of the name.
    y = y + math.min(7 * sy * (1 - alpha), math.max(0, 1 - height - y))
    panel.left, panel.right, panel.bottom, panel.top = x, x + width, y, y + height
    style.frame(self, x, y, width, height, alpha)
    drawFilledRect(x + 3 * sx, y + 7 * sy, 4 * sx, height - 14 * sy, tone[1], tone[2], tone[3], alpha)

    local left, top = x + 23 * sx, y + height - 14 * sy
    local icon = self:getActivityIcon(notice.icon)
    local row = panel.title and layout.header - 9 * sy or layout.body
    icon:setPosition(left, top - row * 0.5 - 14 * sy)
    icon:setDimension(28 * sx, 28 * sy)
    icon:setColor(tone[1], tone[2], tone[3], alpha)
    icon:render()
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(style.paper[1], style.paper[2], style.paper[3], alpha)
    setTextBold(true)
    local mid = top - row * 0.5
    for i, line in ipairs(layout.titles) do
        renderText(left + 40 * sx, mid + ((#layout.titles + 1) * 0.5 - i) * layout.titleStep, layout.titleSize, line)
    end
    setTextBold(false)
    mid = top - layout.header - layout.body * 0.5
    for i, line in ipairs(layout.lines) do
        renderText(panel.title and left or left + 40 * sx, mid + ((#layout.lines + 1) * 0.5 - i) * layout.step, layout.size, line)
    end

    if layout.confirm then
        local glyph = self:getNotificationCloseGlyph(panel.closeGlyphSize * sx, panel.closeGlyphSize * sy)
        local gw = glyph and glyph:getGlyphWidth() or 0
        local gap = gw > 0 and panel.closeGlyphTextSpacing * sx or 0
        local bw, bh = layout.confirmWidth + gw + gap + 26 * sx, 36 * sy
        local bx, by = x + width - 19 * sx - bw, y + 13 * sy
        local hover = panel.mouseX and panel.mouseX >= bx and panel.mouseX <= bx + bw
            and panel.mouseY >= by and panel.mouseY <= by + bh
            and g_inputBinding and g_inputBinding.getShowMouseCursor and g_inputBinding:getShowMouseCursor()
        drawFilledRect(left, by + bh + 10 * sy, width - 42 * sx, 1 / g_screenHeight, 0.16, 0.17, 0.15, alpha)
        style.frame(self, bx, by, bw, bh, alpha, hover and style.accent or style.fill)
        if gw > 0 then
            -- InputGlyphElement retains the button tint and copies keyboard colours.
            -- Never apply the animated alpha to the shared HUD palette.
            local fg, bg = panel.glyphInk, panel.glyphBackground
            if not fg then
                fg, bg = {}, {}
                panel.glyphInk, panel.glyphBackground = fg, bg
            end
            if self.notificationCloseGlyphHover ~= (hover == true) then
                local ink, backdrop = hover and style.fill or style.accent, hover and style.accent or style.fill
                fg[1], fg[2], fg[3], fg[4] = ink[1], ink[2], ink[3], 1
                bg[1], bg[2], bg[3], bg[4] = backdrop[1], backdrop[2], backdrop[3], nil
                glyph:setButtonGlyphColor(fg)
                self.notificationCloseGlyphHover = hover == true
            end
            if bg[4] ~= alpha then
                fg[4], bg[4] = alpha, alpha
                glyph:setKeyboardGlyphColor(fg, bg)
            end
            glyph:setPosition(bx + 13 * sx, by + (bh - panel.closeGlyphSize * sy) * 0.5)
            glyph:draw()
        end
        local ink = hover and style.fill or style.paper
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextBold(true)
        setTextColor(ink[1], ink[2], ink[3], alpha)
        renderText(bx + 13 * sx + gw + gap, by + bh * 0.5, 14 * sy, layout.confirm)
        setTextBold(false)
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

-- =====================================================================================
--                       DRIVER WARNINGS AND FARM EVENTS
-- =====================================================================================

do
    local style = ACTIVITY_STYLE
    local colors = {warning = ADS_Hud.TOOL_WARNING_COLOR, critical = style.notices.stopped.color,
        success = style.accent, info = style.accent}
    local icons = {
        engine = "ads_DashboardHud.engine", gear = "ads_DashboardHud.transmission", battery = "ads_DashboardHud.battery",
        pto = "workshop_performance_pto_torque.dds", hose = "images/icons/service/components/hydraulicHoses.dds",
        power = "workshop_performance_battery_charge.dds", repair = "workshop_repair.dds",
        done = "images/icons/mod/welcome_check.dds", transport = "images/icons/service/radial/evacuation.dds",
        info = style.notices.info.icon, warning = ADS_Hud.TOOL_WARNING_ICON,
        stopped = style.notices.stopped.icon, funds = style.notices.funds.icon
    }
    local warningIcons = {
        ads_breakdowns_engine_stalled_message = "engine", ads_breakdowns_pto_auto_disengage_message = "pto",
        ads_breakdowns_gear_disengage_message = "gear", ads_breakdowns_hydraulic_hose_burst_message = "hose",
        ads_spec_cold_engine_message = "engine", ads_spec_overheat_engine_message = "engine",
        ads_spec_overheat_transmission_message = "gear", ads_battery_terminals_disconnected_warning = "battery",
        ads_generator_empty = "power", info = "info", stopped = "stopped", funds = "funds"
    }
    local critical = {ads_breakdowns_engine_stalled_message = true, ads_spec_overheat_engine_message = true,
        ads_spec_overheat_transmission_message = true, ads_breakdowns_hydraulic_hose_burst_message = true,
        ads_symptom_pressure = true,
        stopped = true, funds = true}

    -- Preserve the first entrance when a condition is refreshed by a simulation tick
    -- or when the same effect reaches the driver through both local and network paths.
    function ADS_Hud:addWarning(text, duration, key)
        local now = g_time
        duration = duration or ADS_Config.HUD.WARNING_DEFAULT_MS
        self.centerWarnings = self.centerWarnings or {}
        local rows = self.centerWarnings
        for i = #rows, 1, -1 do
            local row = rows[i]
            if now >= row.ends then
                table.remove(rows, i)
            elseif row.text == text then
                row.ends = math.max(row.ends, now + duration)
                return
            end
        end
        local color = critical[key] and colors.critical or key == "info" and colors.info or colors.warning
        rows[#rows + 1] = {text = text, color = color, icon = warningIcons[key] or "warning",
            started = now, ends = now + duration}
    end

    -- Only ADS producers call this entry point. Never intercept the game's queue.
    function ADS_Hud.showSideNotice(title, text, kind, icon)
        if ADS_Utils.isHeadlessServer() then return true end
        local hud = ADS_Main and ADS_Main.hud
        if not hud or not text or text == "" then return false end
        hud.sideNotices = hud.sideNotices or {}
        local rows = hud.sideNotices
        rows[#rows + 1] = {title = title or "", text = text, color = colors[kind] or colors.info,
            icon = icon or (kind == "success" and "done" or "info")}
        return true
    end

    local function opacity(row)
        local cfg = ADS_Config.HUD
        local half = (row.ends - row.started) * 0.5
        local t = math.min(1, (g_time - row.started) / math.min(half, cfg.NOTIFICATION_FADE_IN_MS),
            (row.ends - g_time) / math.min(half, cfg.NOTIFICATION_FADE_OUT_MS))
        return t * t * (3 - 2 * t)
    end

    local function drawIcon(hud, row, x, y, sx, sy, alpha)
        local path = icons[row.icon] or icons.info
        local icon = hud.activityIcons[path]
        if not icon then
            if path:sub(1, 4) == "ads_" then
                icon = g_overlayManager:createOverlay(path, 0, 0, 0, 0)
                hud.activityIcons[path] = icon
            else
                icon = hud:getActivityIcon(path)
            end
        end
        icon:setDimension(22 * sx, 22 * sy)
        icon:setPosition(x, y - 11 * sy)
        icon:setColor(row.color[1], row.color[2], row.color[3], alpha)
        icon:render()
    end

    -- Reuse the normal HUD type scale. Long localized messages wrap at words,
    -- with a smaller font for a single token wider than the whole column.
    local function measure(hud, row, sx, sy, width)
        if row.sx == sx and row.sy == sy and row.width == width then return end
        row.sx, row.sy, row.width = sx, sy, width
        local space = width - 59 * sx
        if row.title then
            setTextBold(true)
            row.badge = getTextWidth(11 * sy, "ADS") + 10 * sx
            row.header, row.font = fitActivityTitle(hud, row.title, 15 * sy, space - row.badge - 7 * sx)
        end
        setTextBold(row.title == nil)
        row.size = (row.title and 14 or 16) * sy
        row.lines = hud:wrapNotificationText(row.text, space, row.size)
        local longest = 0
        for _, line in ipairs(row.lines) do longest = math.max(longest, getTextWidth(row.size, line)) end
        if longest > space then row.size = row.size * space / longest end
        row.span = math.min(width, longest + 59 * sx)
        row.step = (row.title and 18 or 20) * sy
        row.height = row.title and (38 * sy + #row.lines * row.step) or math.max(22 * sy, #row.lines * row.step)
    end

    local function body(row, x, y, color, alpha)
        setTextColor(color[1], color[2], color[3], alpha)
        for i, line in ipairs(row.lines) do
            renderText(x, y - (i - 1) * row.step, row.size, line)
        end
    end

    -- WarningDisplay centres its first box above the anchor using text heights,
    -- then steps down by the actual (at least icon-sized) box heights.
    local function nativeWarningBounds(rows, sy)
        local display = g_currentMission.hud.warningDisplay
        if not display or not display.getPosition or not display.warnings or #display.warnings == 0 then return end
        local cache = rows.nativeBounds or {left = 0, right = 1}
        rows.nativeBounds = cache
        local _, y = display:getPosition()
        if not display.textSize or not getTextHeight then
            -- A replacement HUD may expose only the anchor and queue.
            local half = #display.warnings * 31 * sy
            cache.bottom, cache.top = y - half, y + half + 20 * sy
            return cache
        end
        local size, wrap = display.textSize, display.maxTextWidth
        local pad, spacing = 2 * (display.boxPaddingY or 10 * sy), display.boxOffsetY or 6 * sy
        local icon = display.icon and display.icon.height or 36 * sy
        local total, offset = -spacing, 0
        for i, warning in ipairs(display.warnings) do
            local line = cache[i] or {}
            cache[i] = line
            if not line.height or line.text ~= warning.text or line.size ~= size or line.wrap ~= wrap then
                line.text, line.size, line.wrap = warning.text, size, wrap
                if wrap and setTextWrapWidth then setTextWrapWidth(wrap) end
                setTextBold(false)
                line.height = getTextHeight(size, warning.text)
                setTextBold(true)
                line.bold = getTextHeight(size, warning.text)
                if wrap and setTextWrapWidth then setTextWrapWidth(0) end
            end
            total = total + line.height + pad + spacing
            local half = (math.max(icon, line.bold) + pad) * 0.5
            if i == 1 then cache.top = half end
            cache.bottom = offset - half
            offset = offset - 2 * half - spacing
        end
        y = y + total * 0.5
        cache.top, cache.bottom = y + cache.top, y + cache.bottom
        return cache
    end

    local function warningPosition(hud, rows, x, width, height, sy, alpha)
        local gap = 10 * sy
        local floor, ceiling = g_hudAnchorBottom or 0.02, 0.98 - height
        local base = 0.36 - height * 0.5
        local panel = hud.notificationPanel
        if panel and panel.isPersistent and panel.top then base = panel.top + gap end
        local world, native = rows.world, nativeWarningBounds(rows, sy)
        local count = world and world.count or 0
        -- Try below the wheel first. If a caption or native box pushes the stack
        -- into the lower HUD, clear the whole group above instead. Rectangles can
        -- arrive in any draw order, so recheck only when a candidate has moved.
        local below = math.min(ceiling, math.max(floor, base + (1 - alpha) * 6 * sy))
        local above = below
        repeat
            local lastBelow, lastAbove = below, above
            for i = -3, count do
                local rect
                if i == -3 then rect = hud.workBounds
                elseif i == -2 then rect = hud.heldSupply
                elseif i == -1 then rect = panel
                elseif i == 0 then rect = native
                else rect = world[i] end
                if rect and rect.top and x < rect.right and x + width > rect.left then
                    local low, high = rect.bottom - gap - height, rect.top + gap
                    if below > low and below < high then below = i < 0 and -1 or low end
                    if above > low and above < high then above = high end
                end
            end
        until below == lastBelow and above == lastAbove
        if below >= floor then return below end
        return math.min(above, ceiling)
    end

    local function drawWarnings(hud, rows, sx, sy)
        local width, height, alpha, color = 0, 10 * sy, 0, rows[1].color
        for _, row in ipairs(rows) do
            measure(hud, row, sx, sy, math.min(460 * sx, 0.86))
            row.alpha = opacity(row)
            width = math.max(width, row.span)
            height = height + row.height + 6 * sy
            alpha = math.max(alpha, row.alpha)
            if row.color == colors.critical then color = row.color end
        end
        local x = (1 - width) * 0.5
        local y = warningPosition(hud, rows, x, width, height, sy, alpha)
        rows.top = nil
        hud:drawActivityFrame(x, y, width, height, color, alpha, rows)
        local top = y + height - 8 * sy
        setTextBold(true)
        for _, row in ipairs(rows) do
            local mid = top - row.height * 0.5
            drawIcon(hud, row, x + 14 * sx, mid, sx, sy, row.alpha)
            body(row, x + 45 * sx, mid + (#row.lines - 1) * row.step * 0.5, style.paper, row.alpha)
            top = top - row.height - 6 * sy
        end
    end

    local function sideAnchor(sy)
        local native = g_currentMission.hud.sideNotifications
        local right, top = g_hudAnchorRight or 0.98, (g_hudAnchorTop or 0.98) - 65 * sy
        if native then
            if native.getPosition then right, top = native:getPosition() end
            local gap = native.notificationOffsetY or 6 * sy
            local count = native.notificationQueue and #native.notificationQueue or 0
            count = math.min(count, native.MAX_NOTIFICATIONS or count)
            if native.isSaving then count = count + 1 end
            top = top - count * ((native.bgRight and native.bgRight.height or 25 * sy) + gap)
            if native.progressBars then
                local progress = 0
                for _, bar in ipairs(native.progressBars) do
                    if bar.isVisible then progress = progress + 1 end
                end
                if progress > 0 then top = top - progress * (56 * sy + gap) - (native.progressBarSectionOffsetY or gap) end
            end
        end
        return right, top - 7 * sy
    end

    local function hitsSideObstacle(top, bottom, obstacleTop, obstacleBottom, gap)
        return obstacleTop and top > obstacleBottom - gap and bottom < obstacleTop + gap
    end

    local function drawSide(hud, rows, sx, sy)
        local right, top = sideAnchor(sy)
        local width = math.min(286 * sx, right - 0.04)
        local gap = 7 * sy
        local firstTop, firstBottom, secondTop, secondBottom
        if ADS_Compat_EnhancedVehicle and ADS_Compat_EnhancedVehicle.getNoticeObstacles then
            firstTop, firstBottom, secondTop, secondBottom =
                ADS_Compat_EnhancedVehicle.getNoticeObstacles(right - width, right + 12 * sx)
        end
        for i = 1, math.min(2, #rows) do
            local row = rows[i]
            measure(hud, row, sx, sy, width)
            if not row.started then
                row.started, row.ends = g_time, g_time + ADS_Config.HUD.SIDE_NOTICE_MS
            end
            local alpha = opacity(row)
            local x = right - width + (1 - alpha) * 12 * sx
            local center = hud.centerWarnings
            local centerTop, centerBottom
            if center and x < center.right and x + width > center.left then
                centerTop, centerBottom = center.top, center.bottom
            end
            -- EV bounds already include the native queue. A lower position can
            -- encounter another card when the HUD elements are offset by the player.
            repeat
                local previous = top
                if hitsSideObstacle(top, top - row.height, firstTop, firstBottom, gap) then top = firstBottom - gap end
                if hitsSideObstacle(top, top - row.height, secondTop, secondBottom, gap) then top = secondBottom - gap end
                if hitsSideObstacle(top, top - row.height, centerTop, centerBottom, gap) then top = centerBottom - gap end
            until top == previous

            -- If the anchor opens up above a card, move there immediately.
            -- Easing is safe only when the whole upward path is clear.
            local previousBottom = row.lift and 1 - row.lift - row.height
            if previousBottom and top - row.height > previousBottom
                and (hitsSideObstacle(top, previousBottom, firstTop, firstBottom, gap)
                    or hitsSideObstacle(top, previousBottom, secondTop, secondBottom, gap)
                    or hitsSideObstacle(top, previousBottom, centerTop, centerBottom, gap)) then
                row.lift = nil
            end
            top = 1 - style.settle(row, 0, 1 - top)
            local y = top - row.height
            row.top = nil
            hud:drawActivityFrame(x, y, width, row.height, row.color, alpha, row)
            drawIcon(hud, row, x + 14 * sx, y + row.height * 0.5, sx, sy, alpha)
            local mid, left = top - 18 * sy, x + 45 * sx
            setTextBold(true)
            setTextColor(style.paper[1], style.paper[2], style.paper[3], alpha)
            renderText(left, mid, row.font, row.header)
            local bx = x + width - 14 * sx - row.badge
            style.frame(hud, bx, mid - 8 * sy, row.badge, 16 * sy, alpha, style.locked)
            setTextColor(style.accent[1], style.accent[2], style.accent[3], alpha)
            renderText(bx + 5 * sx, mid, 11 * sy, "ADS")
            setTextBold(false)
            body(row, left, top - 37 * sy, style.detail, alpha)
            top = y - 6 * sy
        end
    end

    function ADS_Hud:drawEventNotices()
        if ADS_Utils.isHeadlessServer() then return end
        local center, side = self.centerWarnings, self.sideNotices
        if center then
            for i = #center, 1, -1 do
                if g_time >= center[i].ends then table.remove(center, i) end
            end
            if #center == 0 then self.centerWarnings = nil end
        end
        if side then
            for i = math.min(2, #side), 1, -1 do
                if side[i].ends and g_time >= side[i].ends then table.remove(side, i) end
            end
            if #side == 0 then self.sideNotices = nil end
        end
        if not self.centerWarnings and not self.sideNotices then return end
        local sx, sy = self:scalePixelValuesToScreenVector(1, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        if self.centerWarnings then drawWarnings(self, center, sx, sy) end
        if self.sideNotices then drawSide(self, side, sx, sy) end
        setTextBold(false)
        setTextColor(1, 1, 1, 1)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    end
end

-- =====================================================================================
--                              DASHBOARD
-- =====================================================================================

-- Reversible fan cycle: returns the fan lamp colour while a cycle runs, else
-- nil, and plays the cab signal once per SIGNAL_INTERVAL. Evaluated every
-- frame only while a cycle is shown: the flash has to start with the tone,
-- which a timer step would visibly delay. Outside a cycle it is one lookup.
function ADS_Hud:updateFanReversalLamp(vehicle, silent)
    if self.setupPreview then return nil end
    local config = ADS_Config.CONSUMABLES.RADIATOR_FAN_REVERSAL.INDICATOR
    local elapsed = nil
    if config ~= nil and config.ENABLED == true and self.fanReversalIcon ~= nil
        and ADS_Consumables ~= nil and ADS_Consumables.getRadiatorFanIndicatorElapsed ~= nil then
        elapsed = ADS_Consumables.getRadiatorFanIndicatorElapsed(vehicle)
    end
    if elapsed == nil then
        self.fanReversalSignal = nil
        return nil
    end

    local interval = math.max(tonumber(config.SIGNAL_INTERVAL) or 1500, 100)
    local toneIndex = math.floor(elapsed / interval)
    local signal = self.fanReversalSignal
    -- A new cycle right after the previous one restarts the clock.
    if signal == nil or elapsed < signal.lastElapsed then
        signal = {lastToneIndex = -1, lastElapsed = 0}
        self.fanReversalSignal = signal
    end
    signal.lastElapsed = elapsed
    if toneIndex > signal.lastToneIndex then
        signal.lastToneIndex = toneIndex
        if not silent and config.SIGNAL_ENABLED == true and ADS_Audio ~= nil then
            ADS_Audio.play(vehicle, "vehicle.fanReversalSignal")
        end
    end

    local color = config.COLOR
    if elapsed - toneIndex * interval < (tonumber(config.FLASH_DURATION) or 540) then
        return color
    end
    if self.fanReversalDimColor == nil then
        local dimAlpha = math.clamp(tonumber(config.DIM_ALPHA) or 0.3, 0, 1)
        self.fanReversalDimColor = {color[1], color[2], color[3], (color[4] or 1) * dimAlpha}
    end
    return self.fanReversalDimColor
end

-- The specialization already resolves modded cars and trucks by shop category.
-- Only the dashboard layout is year-limited. Lights and sounds use the vehicle type.
local function roadPanelType(spec, year)
    if not spec or year and year < ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR then return end
    local caps = spec.adsVehicleCapabilities
    local kind = caps and caps.resolvedVehicleType
    if kind == "car" or kind == "carFillable" or kind == "motorbike" then return "car" end
    -- Timber trucks and their modded derivatives can be sold under forestry equipment.
    local hierarchy = caps and caps.vehicleTypeHierarchy
    if kind == "truck" or kind == "woodTruck" or hierarchy and hierarchy.woodTruck then return "truck" end
    -- A modded car type can be sold outside the car category. The shop category or
    -- working equipment still wins for a field machine built on a car type.
    if hierarchy and (hierarchy.car or hierarchy.carFillable or hierarchy.motorbike)
        and not (caps.usesLoaderDashboard or caps.isSelfPropelledSprayer or caps.harvestProfile
            or caps.primaryStoreCategory == "tractorsS" or caps.primaryStoreCategory == "tractorsM"
            or caps.primaryStoreCategory == "tractorsL") then
        return "car"
    end
end

-- Synchronize the flash and chime on rendered frames. Only chime on READY
-- if the driver saw the heating phase of the cycle. A request on a warm engine
-- gets one steady silent flash. Returns the lamp color and its indication.
function ADS_Hud:updatePreheatLamp(vehicle, isStarting, silent)
    if self.setupPreview then return nil end
    if isStarting or ADS_GlowPlugs == nil or self.preheatIcon == nil or not ADS_GlowPlugs.isActive(vehicle) then
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        if not isStarting and ADS_GlowPlugs ~= nil and self.preheatIcon ~= nil and ADS_GlowPlugs.isNotNeeded(vehicle) then
            return PREHEAT_LAMP.notNeededColor, "preheatNotNeeded"
        end
        return nil
    end

    silent = silent or roadPanelType(vehicle.spec_AdvancedDamageSystem) == "car"
    local indicator = ADS_Config.COMPONENTS.GLOW_PLUGS.INDICATOR
    if ADS_GlowPlugs.isReady(vehicle) then
        local wasHeating = self.preheatSignalStart ~= nil
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        if not silent and wasHeating and indicator.SIGNAL_ENABLED and ADS_Audio ~= nil then
            ADS_Audio.play(vehicle, "vehicle.fanReversalSignal")
        end
        return ADS_Hud.COLOR_GAME_GREEN, "preheatReady"
    end

    local now = g_time or 0
    self.preheatSignalStart = self.preheatSignalStart or now
    local elapsed = now - self.preheatSignalStart
    local toneIndex = math.floor(elapsed / indicator.SIGNAL_INTERVAL)
    if toneIndex ~= self.preheatToneIndex then
        self.preheatToneIndex = toneIndex
        if not silent and indicator.SIGNAL_ENABLED and ADS_Audio ~= nil then ADS_Audio.play(vehicle, "vehicle.fanReversalSignal") end
    end

    if elapsed - toneIndex * indicator.SIGNAL_INTERVAL < indicator.FLASH_DURATION then
        return PREHEAT_LAMP.color, "preheat"
    end
    return PREHEAT_LAMP.dimColor, "preheat"
end

-- Both framed housings share the same atlas layout for the arc and status window.
-- Build once on first use, including when the speedometer draws before the HUD.
local function getFramedCluster(hud, matrix)
    local key = matrix and "matrixCluster" or "digitalCluster"
    if hud[key] then return hud[key] end
    local texture = hud.modDirectory .. "images/textures/ui/" .. key .. ".dds"
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local function part(x, y, w, h)
        local overlay = Overlay.new(texture, 0, 0, 0, 0)
        overlay:setUVs(GuiUtils.getUVs({x, y, w, h}, extension.textureSize))
        return overlay
    end
    local cluster = {status = Overlay.new(hud.modDirectory .. ADS_Hud.DASHBOARD_STATUS.texture, 0, 0, 0, 0),
        border = part(384, 56, 128, 40), segments = {}, slotOf = {}}
    -- One mask includes the soft glow and either four segments or a continuous bar.
    cluster.statusLamp = part(392, 112, 96, matrix and 184 or 216)
    if not matrix then
        cluster.panel = part(0, 0, 256, 512)
        cluster.panel:setColor(1, 1, 1, extension.panelColor[4])
    end
    local order = matrix and ADS_Hud.DASHBOARD_ARC.matrixOrder or ADS_Hud.DASHBOARD_ARC.order
    for i, id in ipairs(order) do
        cluster.slotOf[id] = i
        cluster.segments[i] = newDashboardArcCell(hud, i, texture, matrix)
    end
    hud[key] = cluster
    return cluster
end

local function getDashboardGauge(hud, id)
    if id == "oilPressure" then return hud.oilPressureIndicator end
    return hud.indicators[id] or hud.hydraulicIndicators[id]
end

-- Keep the source in bar. Before the first sample, missing pressure is
-- distinct from a measured zero, including on a newly joined client.
function ADS_Hud.getOilPressureReading(spec, stopped)
    local bar = stopped and 0 or spec.engineOilPressureSampled and spec.engineOilPressureBar or nil
    if ADS_Units.isMetric() then return bar, 1, "bar" end
    return bar and ADS_Units.convert(bar, "bar"), 0, "psi"
end

-- The first hydraulic packet may arrive later than the vehicle profile.
-- Use the same capability as the simulation, without its server-only gate.
function ADS_Hud.hasDashboardHydraulics(vehicle)
    return ADS_Hydraulic ~= nil and ADS_Hydraulic.hasWorkHydraulics ~= nil
        and ADS_Config.HYDRAULICS.SIMULATION.ENABLED == true and ADS_Hydraulic.hasWorkHydraulics(vehicle)
end

local function hasTransmissionSensor(vehicle, year)
    if year and roadPanelType(vehicle.spec_AdvancedDamageSystem, year) == "car" then return false end
    return ADS_VehicleProfile.getTransmissionType(vehicle) ~= AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL
end

-- Variable row counts share the tractor housings without baked dividers.
local road = {texture = "images/textures/ui/fieldCluster.dds", size = {1024, 512}, gap = 1.4}

ADS_Hud.BRANDED = {
    compact = {
        [2] = {glyphSize = 32, textSize = 16, iconY = 16, textY = -13, barY = -28},
        [3] = {glyphSize = 27, textSize = 14, iconY = 13, textY = -11, barY = -24},
        [4] = {glyphSize = 22, textSize = 12.5, textY = 4, barY = -8}
    },
    texture = "images/textures/ui/johnDeereDashboard.dds",
    size = {512, 1024},
    panelUV = {8, 8, 376, 464},
    lightUV = {8, 480, 200, 464},
    green = {0.384, 0.8, 0.443, 1},
    dim = {0.702, 0.745, 0.776, 1},
    track = {0.26, 0.29, 0.32, 1},
    line = {0.26, 0.29, 0.32, 0.9},
    status = {bottom = 82.5, height = 23, iconSize = 14, padding = 7, gap = 8, textSize = 11}
}

function ADS_Hud.BRANDED.isSelected(vehicle, part)
    return ADS_Config.getIsBrandedHud ~= nil and ADS_Config.getIsBrandedHud(vehicle, part) == true
end

function ADS_Hud.BRANDED.drawBacking(hud, key, uv, x, y, width, height, profile)
    local style = ADS_Hud.BRANDED
    local panel = hud[key]
    if panel == nil then
        panel = Overlay.new(hud.modDirectory .. (profile and profile.texture or style.texture), 0, 0, 0, 0)
        panel:setUVs(GuiUtils.getUVs(uv, style.size))
        hud[key] = panel
    end
    panel:setPosition(x, y)
    panel:setDimension(width, height)
    ADS_Hud.renderDashboardLayer(panel, false)
end

do
    -- Keep the shield fixed even when a truck has just one optional lamp.
    -- Cache both dividers and centres in design pixels for the two draw passes.
    local function brandedLightLayout(upper, lower)
        local layout = {}
        local function addBank(bank, direction)
            local step = 90 / #bank
            for i, index in ipairs(bank) do
                local ruleY = direction * (20 + (i - 1) * step)
                local y = ruleY + direction * step * 0.5
                layout[#layout + 1] = {
                    index = index, x = -math.sqrt(188 ^ 2 - y ^ 2) - 24, y = y,
                    ruleX = -math.sqrt(188 ^ 2 - ruleY ^ 2) - 24, ruleY = ruleY
                }
            end
        end
        addBank(upper, 1)
        addBank(lower, -1)
        return layout
    end

    -- Indices into LIGHT_SYMBOLS, from the shield outwards on each side.
    ADS_Hud.BRANDED.lights = {
        full = brandedLightLayout({3, 2, 1}, {4, 6, 7}),
        work = brandedLightLayout({3, 2, 1}, {4, 7}),
        beacon = brandedLightLayout({3, 2, 1}, {6, 7}),
        basic = brandedLightLayout({2, 1}, {3, 7})
    }
end

function ADS_Hud.BRANDED.drawShield(hud, x, y, px, py)
    if not hud.johnDeereShield then
        local brand = g_brandManager and g_brandManager.getBrandByName and g_brandManager:getBrandByName("JOHNDEERE")
        hud.johnDeereShield = Overlay.new(brand and brand.image or "data/store/brands/brand_johnDeere.dds", 0, 0, 0, 0)
        hud.johnDeereShield:setUVs(GuiUtils.getUVs({172, 20, 168, 158}, {512, 256}))
    end
    local height = 30 * 158 / 168 * py
    hud.johnDeereShield:setDimension(30 * px, height)
    hud.johnDeereShield:setPosition(x - (212 + 15) * px, y - height * 0.5)
    hud.johnDeereShield:render()
end

function ADS_Hud.BRANDED.drawRule(hud, x, y, width, centered)
    local height = math.max(1 / g_screenHeight, hud:scalePixelToScreenHeight(0.7))
    drawFilledRect(x, centered and y - height * 0.5 or y, hud:scalePixelToScreenWidth(width),
        height, unpack(ADS_Hud.BRANDED.line))
end

function ADS_Hud.BRANDED.drawBar(x, y, width, height, progress, color)
    local style = ADS_Hud.BRANDED
    drawFilledRect(x, y, width, height, unpack(style.track))
    if progress and progress > 0 then
        drawFilledRect(x, y, width * math.min(progress, 1), height, unpack(color or style.green))
    end
end

local function layoutLightCell(hud, cell, slot, rows, gap)
    local extension, lights = ADS_Hud.SPEEDMETER_EXTENSION, ADS_Hud.LIGHT_SYMBOLS
    local y = getDashboardSlotCenterY(slot, rows)
    local left = -math.sqrt(extension.lineRadius ^ 2 - y ^ 2) - lights.shift
    local right = -math.sqrt(extension.outerRadius ^ 2 - y ^ 2)
    local x = (left + right) * 0.5
    cell.offsetX, cell.offsetY = hud:scalePixelValuesToScreenVector(x - lights.iconSize * 0.5, y - lights.iconSize * 0.5)
    cell.haloOffsetX, cell.haloOffsetY = hud:scalePixelValuesToScreenVector(x - lights.haloSize * 0.5, y - lights.haloSize * 0.5)
    cell.segmentOffsetX, cell.segmentOffsetY = hud:scalePixelValuesToScreenVector(
        -extension.outerRadius - lights.shift, getDashboardSeparatorY(slot, rows) + gap)
end

function road.layoutSegments(hud, band, style, rows, gauges)
    local styles, extension = ADS_Config.DASHBOARD_INDEX, ADS_Hud.SPEEDMETER_EXTENSION
    local matrix, modern = style == styles.matrix, style == styles.modern
    local strip = getDashboardArcStrip(matrix, modern)
    local fieldMask = band.fieldMask
    local texture = fieldMask and road.texture or extension.arcVariantsTexture
    local size = fieldMask and road.size or extension.arcVariantsSize
    local u = fieldMask and strip.fieldU or strip.roadU
    local maskWidth, panelWidth = fieldMask and 128 or 96, fieldMask and 320 or 256
    local gap = fieldMask and road.gap or strip.gap
    -- Fully equipped trucks can use the original seven-row mask as-is.
    if not fieldMask and rows == #ADS_Hud.DASHBOARD_ARC.order and strip.fixedU then
        u, gap = strip.fixedU, 0
    end
    local width = hud:scalePixelToScreenWidth(extension.outerRadius * maskWidth / panelWidth)
    local inset = gap * size[2] / (extension.halfHeight * 2)
    for i = 1, rows do
        local cell = band.segments[i]
        if not cell then
            cell = {segment = Overlay.new(hud.modDirectory .. texture, 0, 0, 0, 0)}
            band.segments[i] = cell
        end
        local bottom = getDashboardSeparatorY(i, rows)
        local height = getDashboardSeparatorY(i - 1, rows) - bottom
        local uv = getDashboardBandUVs(i, u, size[2], rows, maskWidth)
        uv[2], uv[4] = uv[2] + inset, uv[4] - 2 * inset
        cell.segment:setUVs(GuiUtils.getUVs(uv, size))
        cell.idleColor = modern and not ADS_Config.HUD.ROTATE_DASHBOARD_ARCS and extension.lineColor
            or ADS_Hud.DASHBOARD_ARC.matrixGreen
        if gauges then
            cell.offsetX, cell.offsetY = hud:scalePixelValuesToScreenVector(-extension.outerRadius, bottom + gap)
            if modern and hud.dashboardHalo then
                -- Reuse both masks when switching between compact and full panels.
                local textureName = rows == 8 and extension.loaderGlowTexture or extension.glowTexture
                if cell.glowTexture ~= textureName then
                    cell.glow, cell.spareGlow = cell.spareGlow or Overlay.new(hud.modDirectory .. textureName, 0, 0, 0, 0), cell.glow
                    cell.glowTexture = textureName
                end
                setDashboardGlowUVs(cell.glow, rows, uv)
                local glowWidth = extension.outerRadius * extension.glowStripWidth / extension.panelUVs[3]
                cell.glow:setDimension(hud:scalePixelValuesToScreenVector(glowWidth, height - gap * 2))
            end
        else
            layoutLightCell(hud, cell, i, rows, gap)
        end
        cell.segment:setDimension(width, hud:scalePixelToScreenHeight(height - gap * 2))
    end
end

local function hasDashboardEngineLamp(hud, vehicle)
    if ADS_VehicleProfile.getHasElectronicEngineControl ~= nil then
        if g_updateLoopIndex ~= nil and hud.vehicle == vehicle and hud.engineCheckedUpdate == g_updateLoopIndex then
            return hud.engineFitted
        end
        hud.engineFitted = ADS_VehicleProfile.getHasElectronicEngineControl(vehicle) == true
        hud.engineCheckedUpdate = hud.vehicle == vehicle and g_updateLoopIndex or nil
        return hud.engineFitted
    end
    return ADS_Hud.getIsIndicatorFitted(hud.indicators.engine, vehicle.spec_AdvancedDamageSystem, vehicle)
end

local function lacksWorkHydraulics(vehicle, spec, caps)
    -- A fitted pump keeps its cells while a joining client waits for data.
    return caps.hydraulicsEnabled == false or not ADS_Config.HYDRAULICS.SIMULATION.ENABLED
        or spec.hydraulicReadings == nil and not ADS_Hud.hasDashboardHydraulics(vehicle)
end

-- Every type without its own instruments shares the variable tractor rows,
-- so an absent sensor closes up instead of leaving an empty cell.
function road.compactFieldKind(hud, vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    local caps = spec.adsVehicleCapabilities
    if not caps then return end
    if caps.isSelfPropelledSprayer then
        if caps.isElectricVehicle then return end
        return lacksWorkHydraulics(vehicle, spec, caps) and "sprayer" or nil
    end
    if caps.usesLoaderDashboard then return "loader" end
    local profile = caps.harvestProfile
    if profile and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] then
        -- A fully equipped harvester fits the stock seven-row grid.
        if caps.isElectricVehicle or hasDashboardEngineLamp(hud, vehicle)
            and not lacksWorkHydraulics(vehicle, spec, caps) then return end
        return "harvester"
    end
    return "tractor"
end

-- The speedometer can draw the backing before the dashboard draws its values.
-- Rebuild the order only when the style or fitted instruments change.
-- The second result identifies tractors even when all seven gauges fit the stock grid.
function road.gauges(hud, vehicle, matrix, digital)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local kind = roadPanelType(spec) or spec and road.compactFieldKind(hud, vehicle)
    if not kind then return end
    local tractor = kind == "tractor"
    local sprayer = kind == "sprayer"
    local loader = kind == "loader"
    local field = tractor or kind == "harvester" or sprayer or loader
    local styles = ADS_Config.DASHBOARD_INDEX
    local style = matrix and styles.matrix or digital and styles.framed or styles.modern
    local branded = ADS_Hud.BRANDED.isSelected(vehicle, "dashboard")
    -- Pool by mask texture. Only matrix loaders use the field cluster's arc.
    local fieldMask = field and not tractor and (not loader or matrix)
    local key = fieldMask and "fieldGauges" or "roadGauges"
    local band = hud[key]
    if not band then
        band = {segments = {}, fieldMask = fieldMask}
        hud[key] = band
    end
    -- The backing, scaled geometry and readouts share one equipment check per update.
    -- Vehicle changes clear this stamp. Live equipment overrides apply on the next update.
    local samePanel = band.style == style and band.kind == kind and band.branded == branded
    if samePanel and g_updateLoopIndex ~= nil and hud.vehicle == vehicle and band.checkedUpdate == g_updateLoopIndex then
        return not band.full and band or nil, tractor
    end
    band.checkedUpdate = hud.vehicle == vehicle and g_updateLoopIndex or nil
    local caps = spec.adsVehicleCapabilities
    local electric = (tractor or loader) and caps.isElectricVehicle == true
    local engine = not electric and hasDashboardEngineLamp(hud, vehicle)
    local transmission = kind ~= "car" and hasTransmissionSensor(vehicle)
    local hydraulics = not sprayer and kind ~= "car"
        and not lacksWorkHydraulics(vehicle, spec, caps)
    -- Only the duplicate temperature disappears. The gearbox lamp is still fitted.
    local sharedOil = loader and transmission and hydraulics and ADS_Consumables.getHydraulicOilKey(vehicle) ~= "hydraulicOil"
    if samePanel and band.engine == engine and band.transmission == transmission
        and band.hydraulics == hydraulics and band.electric == electric and band.sharedOil == sharedOil then
        return not band.full and band or nil, tractor
    end
    band.engine, band.electric, band.field = engine, electric, field
    band.sharedOil = sharedOil
    band.style, band.kind, band.transmission, band.hydraulics = style, kind, transmission, hydraulics
    band.branded = branded
    band.full = tractor and engine and transmission and hydraulics and not branded
    if band.full then return nil, true end
    band.dirty = true
    -- The sprayer uses the load slot for oil pressure when there is no ECU.
    local order = {}
    if sprayer or kind ~= "car" and engine then order[#order + 1] = "engine" end
    if not electric then order[#order + 1] = "coolant" end
    if kind ~= "car" then
        if not electric then order[#order + 1] = "oilPressure" end
        -- Work readings replace gearbox temperature even on a manual machine.
        if transmission and not sharedOil or kind == "harvester" or sprayer then order[#order + 1] = "transmission" end
    end
    order[#order + 1] = "battery"
    if hydraulics then order[#order + 1] = "hydraulicTemperature" end
    if hydraulics or kind == "harvester" then
        local separatePressure = loader or branded and tractor
        order[#order + 1] = (matrix or separatePressure) and "hydraulicPressure" or "hydraulicFlow"
        if separatePressure then order[#order + 1] = "hydraulicFlow" end
    end
    band.order, band.slotOf = order, {}
    for i, id in ipairs(order) do band.slotOf[id] = i end
    if matrix or digital then
        if not band.panel then
            band.panel = Overlay.new(hud.modDirectory .. road.texture, 0, 0, 0, 0)
            band.panel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
        end
        band.panel:setUVs(GuiUtils.getUVs({matrix and 0 or 320, 0, matrix and 320 or 256, 512}, road.size))
    end
    return band, tractor
end

-- Resolve the nominal scale once per instrument sample, including vehicle changes.
local function getDashboardPump(self, vehicle, allowPending)
    local readings = vehicle.spec_AdvancedDamageSystem.hydraulicReadings
    if readings == nil and not allowPending then return nil end
    if self.dashboardPumpVehicle ~= vehicle or self.dashboardPumpSample ~= readings then
        self.dashboardPumpVehicle, self.dashboardPumpSample = vehicle, readings
        self.dashboardPump = ADS_Hydraulic.resolvePump(vehicle)
    end
    return self.dashboardPump
end

function ADS_Hud:layoutDashboardRing(indicator, ringSize, ringX, iconCenterY)
    local ring = ADS_Hud.DASHBOARD_RING
    if indicator.ring == nil then
        indicator.ring = Overlay.new(self.modDirectory .. ring.texture, 0, 0, 0, 0)
        indicator.ring:setUVs(self.dashboardRingUVs[0])
        indicator.ringFill = Overlay.new(self.modDirectory .. ring.texture, 0, 0, 0, 0)
    end
    local ringBounds = ring.bounds
    local ringScale = ringSize / math.max(ringBounds[3], ringBounds[4])
    local ringOverlaySize = ring.tileSize * ringScale
    indicator.ringOffsetX, indicator.ringOffsetY = self:scalePixelValuesToScreenVector(
        ringX - (ringBounds[1] + ringBounds[3] * 0.5) * ringScale,
        iconCenterY - (ring.tileSize - ringBounds[2] - ringBounds[4] * 0.5) * ringScale)
    indicator.ring:setDimension(self:scalePixelValuesToScreenVector(ringOverlaySize, ringOverlaySize))
    indicator.ringFill:setDimension(self:scalePixelValuesToScreenVector(ringOverlaySize, ringOverlaySize))
    return ringScale
end

-- Tractors can share the same slots as harvesters and sprayers. Switching
-- vehicles must also refresh the hydraulic ring's tick and text bounds.
function road.pairedRingSize(vehicle, matrix, band)
    if band and band.kind == "loader" and band.style == ADS_Config.DASHBOARD_INDEX.modern then
        return ADS_Hud.DASHBOARD_ARC.ringSizes.hydraulicFlow
    end
    if matrix or band and (not band.field or band.kind == "loader") then return nil end
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    local caps = spec and spec.adsVehicleCapabilities
    if not caps then return nil end
    local profile = caps.harvestProfile
    if caps.isSelfPropelledSprayer or profile and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] then
        return 20
    end
    return nil
end

-- Symbols use the same dot pitches as the matrix digits. Pick the strike
-- on layout changes and snap the final position after adding the HUD origin.
local matrixSymbols = {
    engine = 0, coolant = 1, oilPressure = 2, transmission = 3, battery = 4,
    hydraulicTemperature = 5, hydraulicPressure = 6, hydraulicFlow = 7,
    sprayPressure = 8, sprayFlow = 9, crop = 10, area = 11, unload = 12,
    warning = 13, brakes = 14, service = 15, air = 16, fanReversal = 17, preheat = 18, oil = 2,
    road = 19, hourglass = 20, cruise = 21
}

function matrixSymbols.get(hud, id, size)
    local icons = hud.matrixSymbols
    if not icons then
        icons = {}
        hud.matrixSymbols = icons
    end
    local icon = icons[id]
    if not icon then
        icon = Overlay.new(hud.modDirectory .. "images/icons/hud/matrixSymbols.dds", 0, 0, 0, 0)
        icons[id] = icon
    end
    local pixels = size * g_screenHeight
    if icon.adsPixels ~= pixels or icon.adsScreenWidth ~= g_screenWidth or icon.adsScreenHeight ~= g_screenHeight then
        local top, stride, span
        if pixels < 14 then top, stride, span = 0, 12, 9
        elseif pixels < 21 then top, stride, span = 12, 20, 17
        elseif pixels < 29 then top, stride, span = 52, 24, 21
        else top, stride, span = 100, 36, 32 end
        local slot, cols = matrixSymbols[id], math.floor(256 / stride)
        local x, y = slot % cols * stride, top + math.floor(slot / cols) * stride
        if slot >= matrixSymbols.road then
            -- The three register symbols share the last strip of the atlas.
            local left = stride == 36 and 132 or stride == 24 and 60 or 0
            x, y = left + (slot - matrixSymbols.road) * stride, stride == 12 and 244 or 208
        end
        icon:setUVs(GuiUtils.getUVs({x + 1, y + 1, span, span}, {256, 256}))
        -- Keep a pixel-for-pixel mask at standard HUD sizes. Scale only
        -- beyond the atlas range, e.g. in a tiny setup preview or on 8K.
        local side = span
        if pixels < 9 then side = math.max(1, math.floor(pixels + 0.5))
        elseif pixels > 36 then side = math.floor(pixels * 32 / 36 + 0.5) end
        icon:setDimension(side / g_screenWidth, side / g_screenHeight)
        icon.adsPixels, icon.adsScreenWidth, icon.adsScreenHeight = pixels, g_screenWidth, g_screenHeight
    end
    return icon
end

function matrixSymbols.position(icon, x, y)
    icon:setPosition(math.floor((x - icon.width * 0.5) * g_screenWidth + 0.5) / g_screenWidth,
        math.floor((y - icon.height * 0.5) * g_screenHeight + 0.5) / g_screenHeight)
end

-- The dial and left panel can be selected independently. Both use this
-- HUD's symbol cache, including in the vehicle setup preview.
function ADS_Hud:getMatrixSymbol(id, x, y, height)
    local icon = matrixSymbols.get(self, id, height)
    matrixSymbols.position(icon, x, y)
    return icon
end

function matrixSymbols.placeGauge(gauge, posX, posY)
    if gauge.icon.adsOriginal then
        matrixSymbols.position(gauge.icon, posX + gauge.matrixX, posY + gauge.matrixY)
    else
        gauge.icon:setPosition(posX + gauge.offsetX, posY + gauge.offsetY)
    end
end

-- Reuse the normal colour, visibility and starter logic on the selected
-- overlay. Restore the original references before reflow or HUD teardown.
function matrixSymbols.bind(hud, owner, key, id, size)
    local icon = matrixSymbols.get(hud, id, hud:scalePixelToScreenHeight(size or ADS_Hud.DASHBOARD_ARC.iconGlyphSize))
    icon.adsOwner, icon.adsKey, icon.adsOriginal = owner, key, owner[key]
    owner[key] = icon
end

function matrixSymbols.restore(hud)
    if not hud.matrixSymbols then return end
    for _, icon in pairs(hud.matrixSymbols) do
        if icon.adsOwner then
            icon.adsOwner[icon.adsKey] = icon.adsOriginal
            icon.adsOwner, icon.adsKey, icon.adsOriginal = nil, nil, nil
        end
    end
end

-- Keep the whole height of the text clear of the curved speedometer rim.
function road.readingRightEdge(y, size)
    local inner = math.max(0, math.abs(y) - size * 0.375)
    return -math.sqrt(ADS_Hud.SPEEDMETER_EXTENSION.gaugeRadius ^ 2 - inner ^ 2) - ADS_Hud.DASHBOARD_ARC.cellInset
end

-- Fendt uses the same silhouette and equipment masks, but centres each sensor
-- in its own 284-degree arc. Frames are shared by all rows and HUD scales.
ADS_Hud.FENDT = {
    name = "FENDT", logoKey = "fendtLogo", logoUV = {20, 84, 468, 80}, logoHeight = 6.5,
    lightsKey = "fendtLightsPanel", panelKey = "fendtInstrumentPanel", symbolsKey = "fendtSymbols",
    firstIcon = 208, columns = 16,
    texture = "images/textures/ui/fendtDashboard.dds",
    atlas = "images/textures/ui/fendtGauges.dds",
    size = {1024, 1024}, frames = {}, icon = {0.88, 0.91, 0.9, 1}
}

ADS_Hud.CLAAS = {
    name = "CLAAS", logoKey = "claasLogo", logoUV = {37, 87, 438, 77}, logoHeight = 6.7,
    lightsKey = "claasLightsPanel", panelKey = "claasInstrumentPanel", symbolsKey = "claasSymbols",
    firstIcon = 0, columns = 8,
    texture = "images/textures/ui/claasDashboard.dds",
    atlas = "images/textures/ui/claasGauges.dds",
    segments = 9, barHeight = 3, barOffset = 8, iconOffset = 19, iconSize = 19.8,
    textX = 10, textY = 3, textSize = 11.6,
    size = {512, 256}, frames = {}, icon = {0.88, 0.91, 0.9, 1}, lime = {0.765, 0.831, 0.204, 1}
}

ADS_Hud.CASEIH = {
    name = "CASEIH", logoKey = "caseIHLogo", logoUV = {32, 63, 442, 130}, logoWidth = 42, logoHeight = 12.4,
    logoFile = "data/store/brands/brand_caseIH.dds",
    lightsKey = "caseIHLightsPanel", panelKey = "caseIHInstrumentPanel", symbolsKey = "caseIHSymbols",
    firstIcon = 0, columns = 8,
    segments = 12, cropStep = 12, stripPitch = 32, barHeight = 6, barOffset = 9, iconOffset = 20, iconSize = 18.8,
    textX = 9, textY = 4, textSize = 12.4,
    texture = "images/textures/ui/caseIHDashboard.dds",
    atlas = "images/textures/ui/caseIHGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.74, 0.79, 0.83, 1}
}

ADS_Hud.NEWHOLLAND = {
    name = "NEWHOLLAND", logoKey = "newHollandLogo", logoUV = {111, 105, 383, 46}, logoWidth = 42, logoHeight = 5,
    emblemKey = "newHollandLeaf", emblemUV = {18, 87, 81, 82},
    lightsKey = "newHollandLightsPanel", panelKey = "newHollandInstrumentPanel", symbolsKey = "newHollandSymbols",
    firstIcon = 0, columns = 8,
    -- One step per texel keeps the gradient smooth and bounds the shared UV cache.
    segments = 144, cropStep = 1, stripPitch = 28, barHeight = 4, barOffset = 9.5, stackedWidth = 38,
    markerUV = {184, 136, 8, 24},
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/newHollandDashboard.dds",
    atlas = "images/textures/ui/newHollandGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.97, 0.98, 1, 1}
}

ADS_Hud.MASSEYFERGUSON = {
    name = "MASSEYFERGUSON", logoKey = "masseyFergusonLogo", logoUV = {127, 18, 258, 180},
    logoWidth = 34, logoHeight = 23.72, logoFile = "data/store/brands/brand_masseyFerguson.dds",
    lightsKey = "masseyFergusonLightsPanel", panelKey = "masseyFergusonInstrumentPanel", symbolsKey = "masseyFergusonSymbols",
    firstIcon = 0, columns = 8,
    segments = 12, cropStep = 12, stripPitch = 28, barHeight = 4, barOffset = 9, stackedWidth = 38,
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/masseyFergusonDashboard.dds",
    atlas = "images/textures/ui/masseyFergusonGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.77, 0.81, 0.84, 1}
}

ADS_Hud.VALTRA = {
    name = "VALTRA", logoKey = "valtraLogo", logoUV = {25, 71, 460, 111}, logoWidth = 37, logoHeight = 9,
    lightsKey = "valtraLightsPanel", panelKey = "valtraInstrumentPanel", symbolsKey = "valtraSymbols",
    firstIcon = 0, columns = 8,
    segments = 16, cropStep = 12, stripPitch = 28, barHeight = 4, barOffset = 8.6, stackedWidth = 38,
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/valtraDashboard.dds",
    atlas = "images/textures/ui/valtraGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.78, 0.81, 0.81, 1}
}

ADS_Hud.DEUTZFAHR = {
    name = "DEUTZFAHR", logoKey = "deutzFahrLogo", logoUV = {152, 2, 207, 253}, logoWidth = 24.5, logoHeight = 30,
    logoFile = "data/store/brands/brand_deutzFahr.dds",
    lightsKey = "deutzFahrLightsPanel", panelKey = "deutzFahrInstrumentPanel", symbolsKey = "deutzFahrSymbols",
    firstIcon = 0, columns = 8,
    segments = 10, cropStep = 24, stripPitch = 40, barHeight = 5.5, barOffset = 8.6, stackedWidth = 38,
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/deutzFahrDashboard.dds",
    atlas = "images/textures/ui/deutzFahrGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.78, 0.81, 0.81, 1}
}

ADS_Hud.KUBOTA = {
    name = "KUBOTA", logoKey = "kubotaLogo", logoUV = {129, 1, 254, 254}, logoWidth = 30, logoHeight = 30,
    lightsKey = "kubotaLightsPanel", panelKey = "kubotaInstrumentPanel", symbolsKey = "kubotaSymbols",
    firstIcon = 0, columns = 8,
    segments = 144, cropStep = 1, stripPitch = 28, barHeight = 4, barOffset = 8.25, stackedWidth = 38,
    markerUV = {184, 136, 8, 24},
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/kubotaDashboard.dds",
    atlas = "images/textures/ui/kubotaGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.84, 0.85, 0.85, 1}
}

ADS_Hud.JCB = {
    name = "JCB", logoKey = "jcbLogo", logoUV = {76, 56, 360, 144}, logoWidth = 39, logoHeight = 15.6,
    lightsKey = "jcbLightsPanel", panelKey = "jcbInstrumentPanel", symbolsKey = "jcbSymbols",
    firstIcon = 0, columns = 8,
    segments = 9, cropStep = 16, stripPitch = 28, barHeight = 4, barOffset = 8.6, stackedWidth = 38,
    iconOffset = 19, iconSize = 19, textX = 10, textY = 3.5, textSize = 12,
    texture = "images/textures/ui/jcbDashboard.dds",
    atlas = "images/textures/ui/jcbGauges.dds",
    size = {512, 256}, frames = {}, icon = {0.79, 0.82, 0.85, 1}
}

ADS_Hud.BRANDED.profiles = {
    FENDT = ADS_Hud.FENDT, CLAAS = ADS_Hud.CLAAS, CASEIH = ADS_Hud.CASEIH,
    NEWHOLLAND = ADS_Hud.NEWHOLLAND, MASSEYFERGUSON = ADS_Hud.MASSEYFERGUSON, VALTRA = ADS_Hud.VALTRA,
    DEUTZFAHR = ADS_Hud.DEUTZFAHR, KUBOTA = ADS_Hud.KUBOTA, JCB = ADS_Hud.JCB
}

function ADS_Hud.BRANDED.getProfile(vehicle, part)
    return ADS_Hud.BRANDED.profiles[ADS_Config.getHudBrand(vehicle, part)]
end

function ADS_Hud.BRANDED.drawLogo(profile, hud, x, y, px, py)
    local logo = hud[profile.logoKey]
    if not logo then
        local brand = g_brandManager and g_brandManager.getBrandByName and g_brandManager:getBrandByName(profile.name)
        local texture = brand and brand.image or profile.logoFile or "data/store/brands/brand_" .. string.lower(profile.name) .. ".dds"
        if profile.emblemKey then
            -- Stack the leaf over the lettering to fit the narrow light strip.
            local emblem = Overlay.new(texture, 0, 0, 0, 0)
            emblem:setUVs(GuiUtils.getUVs(profile.emblemUV, {512, 256}))
            hud[profile.emblemKey] = emblem
        end
        logo = Overlay.new(texture, 0, 0, 0, 0)
        logo:setUVs(GuiUtils.getUVs(profile.logoUV, {512, 256}))
        hud[profile.logoKey] = logo
    end
    if profile.emblemKey then
        local emblem = hud[profile.emblemKey]
        emblem:setDimension(16 * px, 16 * py)
        emblem:setPosition(x - 220 * px, y - 3 * py)
        emblem:render()
        y = y - 7.5 * py
    end
    local width = profile.logoWidth or 38
    logo:setDimension(width * px, profile.logoHeight * py)
    logo:setPosition(x - (212 + width * 0.5) * px, y - profile.logoHeight * 0.5 * py)
    logo:render()
end

function ADS_Hud.BRANDED.symbol(style, hud, key, index)
    local symbols = hud[style.symbolsKey]
    if not symbols then
        symbols = {}
        hud[style.symbolsKey] = symbols
    end
    local icon = symbols[key]
    if not icon then
        icon = Overlay.new(hud.modDirectory .. style.atlas, 0, 0, 0, 0)
        symbols[key] = icon
    end
    if icon.brandFrame ~= index then
        if not style.frames[index] then
            local columns = style.columns
            local uv
            if index == "marker" then
                uv = style.markerUV
            elseif style.cropStep and index >= 12 then
                -- The track and both strips share the same width, including the end caps.
                local frame = index - 12
                local count = frame == 0 and style.segments or (frame - 1) % style.segments + 1
                local row = frame == 0 and 0 or frame <= style.segments and 1 or 2
                uv = {8, 136 + row * style.stripPitch, count * style.cropStep, style.barHeight * 4}
            elseif style == ADS_Hud.CLAAS and index >= 12 then
                -- Empty track followed by nine progressively longer tint masks.
                local frame = index - 12
                uv = {8 + frame % 3 * 160, 136 + math.floor(frame / 3) * 24, 144, 12}
            else
                uv = {index % columns * 64 + 8, math.floor(index / columns) * 64 + 8, 48, 48}
            end
            style.frames[index] = GuiUtils.getUVs(uv, style.size)
        end
        icon:setUVs(style.frames[index])
        icon.brandFrame = index
    end
    return icon
end

function ADS_Hud.BRANDED.restore(symbols)
    if not symbols then return end
    for _, icon in pairs(symbols) do
        if icon.owner then
            icon.owner.icon = icon.original
            icon.owner, icon.original = nil, nil
        end
    end
end

function ADS_Hud.BRANDED.layoutProfileGauge(hud, slot, row, rows, id)
    local style = hud.gaugeStyle
    local stacked = rows <= 3
    local enlarged = rows == 4
    local y = ((rows + 1) * 0.5 - row) * (218.4 / rows)
    local x = -math.sqrt(153 ^ 2 - y ^ 2)
    local cx, cy = x - (stacked and 0 or 17), y + (stacked and 10 or 0)
    local size = stacked and 27 or enlarged and 17 or 15.6
    if style.segments then
        cx, cy = x - (stacked and 0 or style.iconOffset), y + (stacked and 11 or 0)
        size = stacked and 27 or enlarged and 22 or style.iconSize
    end
    local icon = ADS_Hud.BRANDED.symbol(style, hud, id, style.firstIcon + matrixSymbols[id])
    icon.owner, icon.original = slot, slot.icon
    slot.icon = icon
    icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
    slot.brandStack = stacked
    slot.brandTrack = id .. "Track"
    slot.brandUnitSize = hud:scalePixelToScreenHeight(enlarged and 9.5 or 8.5)
    slot.offsetX, slot.offsetY = hud:scalePixelValuesToScreenVector(cx - size / 2, cy - size / 2)
    local middle = x + (stacked and 0 or style.textX or 10)
    if style.segments then
        slot.brandTextSize = hud:scalePixelToScreenHeight(stacked and 15 or enlarged and 13 or style.textSize)
        slot.textWidth = hud:scalePixelToScreenWidth(stacked and 56 or 36)
        slot.textOffsetX, slot.textOffsetY = hud:scalePixelValuesToScreenVector(middle, y + (stacked and -9 or style.textY))
        slot.captionOffsetX, slot.captionOffsetY = hud:scalePixelValuesToScreenVector(middle, y - (stacked and 22 or 4))
        local width = stacked and style.stackedWidth or 36
        slot.arcX, slot.arcY = hud:scalePixelValuesToScreenVector(middle - width * 0.5, y - style.barOffset - (stacked and 16 or 0))
        slot.arcWidth, slot.arcHeight = hud:scalePixelValuesToScreenVector(width, style.barHeight)
        if style.markerUV then
            slot.markerWidth, slot.markerHeight = hud:scalePixelValuesToScreenVector(2, 6)
        end
        slot.captionTrackY = hud:scalePixelToScreenHeight(y - (stacked and 32 or 13))
        slot.captionLift = hud:scalePixelToScreenHeight(stacked and 0 or 3)
    else
        local span = stacked and 36 or enlarged and 26 or 24
        slot.brandTextSize = hud:scalePixelToScreenHeight(stacked and 15 or enlarged and 14 or 13)
        slot.textWidth = hud:scalePixelToScreenWidth(stacked and 56 or 37)
        slot.textOffsetX, slot.textOffsetY = hud:scalePixelValuesToScreenVector(middle, y + (stacked and -15 or 3))
        slot.captionOffsetX, slot.captionOffsetY = hud:scalePixelValuesToScreenVector(
            middle, y - (stacked and 27 or enlarged and 9 or 8))
        slot.arcX, slot.arcY = hud:scalePixelValuesToScreenVector(cx - span / 2, cy - span / 2)
        slot.arcWidth, slot.arcHeight = hud:scalePixelValuesToScreenVector(span, span)
    end
    slot.captionWidth = slot.textWidth
    slot.workIconSize = 14
    slot.workIconX, slot.workIconY = hud:scalePixelValuesToScreenVector(cx - 7, cy - 7)
    slot.sprayX, slot.sprayY = slot.workIconX, slot.workIconY
    if id == "engine" then slot.oilX, slot.oilY = slot.offsetX, slot.offsetY end
    return cx, cy
end

function ADS_Hud.BRANDED.layoutGauge(hud, indicator, row, rows, withRing, glyphScale, bounds, compact)
    local caps = hud.vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities
    local workRing = indicator.name == "transmission" and caps and (caps.harvestProfile or caps.isSelfPropelledSprayer)
    local rowY = ((rows + 1) * 0.5 - row) * (218.4 / rows)
    local stacked = compact and compact.iconY ~= nil
    local y = rowY + (stacked and compact.iconY or 0)
    local x, middle, width
    if stacked then
        -- Anchor the whole stack to the arc so the glyph and reading share one axis.
        x = -math.sqrt(153 ^ 2 - rowY ^ 2)
        middle, width = x, 56
    else
        x = -math.sqrt(171 ^ 2 - y ^ 2)
        local edge = -math.sqrt(118 ^ 2 - (math.max(0, math.abs(y) - 9)) ^ 2)
        local left = x + ((withRing or workRing) and 16 or compact and 12 or 10)
        local right = edge - 2
        middle, width = (left + right) * 0.5, right - left
    end
    indicator.offsetX, indicator.offsetY = hud:scalePixelValuesToScreenVector(
        x - (bounds[1] + bounds[3] * 0.5) * glyphScale,
        y - (72 - bounds[2] - bounds[4] * 0.5) * glyphScale)
    indicator.textOffsetX, indicator.textOffsetY = hud:scalePixelValuesToScreenVector(middle, rowY + (compact and compact.textY or 3))
    indicator.textWidth = hud:scalePixelToScreenWidth(width)
    indicator.captionOffsetX, indicator.captionOffsetY = hud:scalePixelValuesToScreenVector(middle, y - 11)
    indicator.captionWidth = indicator.textWidth
    local barWidth = math.min(stacked and 44 or 36, width)
    indicator.johnDeereBarX, indicator.johnDeereBarY = hud:scalePixelValuesToScreenVector(
        middle - barWidth * 0.5, rowY + (compact and compact.barY or -7))
    indicator.johnDeereBarWidth, indicator.johnDeereBarHeight = hud:scalePixelValuesToScreenVector(barWidth, stacked and 3 or 2)
    indicator.workIconSize = workRing and 9 or 19
    indicator.workIconX, indicator.workIconY = hud:scalePixelValuesToScreenVector(
        x - indicator.workIconSize * 0.5, y - indicator.workIconSize * 0.5)
    indicator.sprayX, indicator.sprayY = hud:scalePixelValuesToScreenVector(x - 10, y - 10)
    if indicator.name == "engine" then
        indicator.oilX, indicator.oilY = hud:scalePixelValuesToScreenVector(x - 9, y - 9)
    end
    return x, y
end

function ADS_Hud:storeScaledValues()
    for _, profile in pairs(ADS_Hud.BRANDED.profiles) do
        ADS_Hud.BRANDED.restore(self[profile.symbolsKey])
    end
    matrixSymbols.restore(self)
    self.analogLayoutDirty = true
    local arc = ADS_Hud.DASHBOARD_ARC
    local extension = ADS_Hud.SPEEDMETER_EXTENSION

    local matrix = ADS_Config.usesMatrixDashboard(self.vehicle)
    self.matrixDisplay = matrix
    self.brandedDashboard = ADS_Hud.BRANDED.isSelected(self.vehicle, "dashboard")
    self.gaugeStyle = self.brandedDashboard and ADS_Hud.BRANDED.getProfile(self.vehicle, "dashboard")
    self.fendtDashboard = self.gaugeStyle == ADS_Hud.FENDT
    self.framedDigital = ADS_Config.usesFramedDigitalDashboard(self.vehicle)
    self.framedCluster = (matrix or self.framedDigital) and getFramedCluster(self, matrix) or nil
    local band = not ADS_Config.usesClassicDashboard(self.vehicle)
        and road.gauges(self, self.vehicle, matrix, self.framedDigital) or nil
    self.activeRoadGauges = band
    self.pairedRingSize = road.pairedRingSize(self.vehicle, matrix, band)
    local order = band and band.order or matrix and arc.matrixOrder or arc.order
    local loader = band and band.kind == "loader"
    local spraySlots = not band or band.kind == "sprayer"
    local rows = #order
    local deereCompact = self.brandedDashboard and not self.gaugeStyle and band and order[rows] == "battery"
        and (band.kind == "car" or band.kind == "tractor" and not band.electric)
        and ADS_Hud.BRANDED.compact[rows]
    -- Changing the era leaves the vehicle's sensors intact. Shorter standard arcs
    -- use the same typography as the full arc, including during console previews.
    self.standardGaugeLayout = not self.brandedDashboard and rows >= 4
        and (not band or band.kind == "tractor" or band.kind == "truck")
    -- Use the fitted instruments, never the number of samples available this frame.
    local stack = not self.brandedDashboard and band and order[1] == "coolant" and order[rows] == "battery"
        and (rows == 2 or rows == 3 and order[2] == "oilPressure")
        and not AdvancedDamageSystem.getIsElectricVehicle(self.vehicle) and arc.stackedReadings[rows] or nil
    self.stackedReadings = stack
    local stackWidth = stack and (matrix and arc.stackedReadings.matrixWidth or stack.width)
    if band then
        if not self.brandedDashboard then road.layoutSegments(self, band, band.style, rows, true) end
        band.dirty = false
    end
    local segments = self.framedCluster and self.framedCluster.segments or self.modernSegments
    for slotIndex, indicatorId in ipairs(order) do
        local pressureRing = not self.brandedDashboard and loader and not self.framedCluster
            and indicatorId == "hydraulicPressure"
        local withRing = pressureRing or not matrix and arc.withRing[indicatorId]
        local indicator = getDashboardGauge(self, indicatorId)
        indicator.hasRing = withRing
        local iconSlotSize = arc.iconSize
        local glyphSize = deereCompact and deereCompact.glyphSize or self.brandedDashboard and 19
            or pressureRing and arc.pressureIconSize or withRing and arc.ringIconSize or arc.iconGlyphSize
        if stack then glyphSize = indicatorId == "oilPressure" and stack.oilGlyphSize or stack.iconGlyphSize end
        local bounds = arc.iconBounds[indicatorId]
        local glyphScale = glyphSize / math.max(bounds[3], bounds[4])
        local iconSize = 72 * glyphScale
        local iconWidth, iconHeight = self:scalePixelValuesToScreenVector(iconSize, iconSize)
        local bandBottomY = getDashboardSeparatorY(slotIndex, rows)
        local bandHeight = getDashboardSeparatorY(slotIndex - 1, rows) - bandBottomY
        local ringSize = self.pairedRingSize or arc.ringSizes[indicatorId] or arc.ringSize
        -- The vertical layout keeps the standard ring: a larger ring stays left of
        -- the right-aligned caption instead of pushing it onto the lower rule.
        local bodyHeight = math.max(withRing and arc.ringSize or glyphSize, arc.textSize)
        local contentHeight = bodyHeight + arc.captionGap + arc.captionSize
        local captionBottomY = bandBottomY + (bandHeight - contentHeight) * 0.5
        -- Keep the unit clear of the lower rule on the eight-row loader panel.
        if loader and rows == 8 then captionBottomY = bandBottomY + 2.6 end
        local slotY = getDashboardSlotCenterY(slotIndex, rows)
        local iconCenterY = slotY
        local centerY = iconCenterY + (arc.captionSize + arc.captionGap) * 0.5
        -- Keep the icon's outer corners and the reading's inner corners
        -- clear of the curved edges, using each element's own height.
        local extentY = math.abs(iconCenterY) + iconSlotSize * 0.5
        local innerY = math.max(math.abs(centerY) - arc.textSize * 0.5, 0)
        local leftX = -math.sqrt(math.max(extension.lineRadius ^ 2 - extentY ^ 2, 0)) + arc.cellInset
        local rightX = -math.sqrt(math.max(extension.gaugeRadius ^ 2 - innerY ^ 2, 0)) - arc.cellInset
        local iconRightX = leftX + iconSlotSize
        local iconCenterX = iconRightX - arc.iconGlyphSize * 0.5
        -- A ring larger than the icon slot grows to the left (into the round
        -- part of the cell), so the value keeps its place and gap; its glyph
        -- stays centred inside the ring.
        if withRing then iconCenterX = iconRightX - ringSize * 0.5 end
        if stack then
            iconCenterX, iconCenterY = stack.centerX[slotIndex], slotY + stack.iconRise
            iconRightX = iconCenterX + bounds[3] * glyphScale * 0.5
            centerY = slotY - stack.valueDrop
        end
        local glyphRightX = withRing and iconCenterX + bounds[3] * glyphScale * 0.5 or iconRightX
        indicator.offsetX, indicator.offsetY = self:scalePixelValuesToScreenVector(
            glyphRightX - (bounds[1] + bounds[3]) * glyphScale,
            iconCenterY - (72 - bounds[2] - bounds[4] * 0.5) * glyphScale)
        local textGap = self.framedDigital and withRing and not loader and 2 or self.framedCluster and 4 or arc.textGap
        -- rightX already includes the cell margin. Reserve one more pixel
        -- for matrix snapping so two-digit temperatures fit on lower rows.
        local inset = matrix and 1 or self.framedDigital and (withRing and 1.5 or arc.textGap - textGap) or 0
        indicator.textOffsetX, indicator.textOffsetY = self:scalePixelValuesToScreenVector(
            stack and iconCenterX or iconRightX + textGap, centerY)
        indicator.textWidth = self:scalePixelToScreenWidth(stackWidth or rightX - iconRightX - textGap - inset)
        indicator.textGeometry, indicator.fractionGeometry = nil, nil
        local captionTopY = captionBottomY + arc.captionSize
        local outerY = math.max(math.abs(captionBottomY), math.abs(captionTopY))
        local lineLeftX, lineRightX = getDashboardSeparatorBounds(bandBottomY, rows)
        if band then
            -- Short captions follow the dial at their own height, even in a half-height cell.
            lineLeftX = getDashboardSeparatorLeftX(outerY)
            local inner = math.max(0, math.abs(captionBottomY + arc.captionSize * 0.5) - arc.captionSize * 0.5)
            local dialEdge = -math.sqrt(extension.gaugeRadius ^ 2 - inner ^ 2) - arc.separatorInset
            lineRightX = loader and math.min(lineRightX, dialEdge) or dialEdge
        end
        local captionLeftX = math.max(lineLeftX + arc.captionRightInset,
            -math.sqrt(math.max(extension.lineRadius ^ 2 - outerY ^ 2, 0)) + arc.cellInset)
        local captionRightX = lineRightX - arc.captionRightInset
        indicator.captionOffsetX, indicator.captionOffsetY = self:scalePixelValuesToScreenVector(
            stack and iconCenterX or captionRightX, stack and slotY - stack.captionDrop or captionBottomY)
        indicator.captionWidth = self:scalePixelToScreenWidth(stack and stack.width or captionRightX - captionLeftX)
        if self.standardGaugeLayout then
            -- Special work gauges can share this backing. Keep their original
            -- offsets and cache the standard layout separately.
            local full = arc.modernFull
            local left = iconRightX + arc.cellInset
            local valueY, captionY = slotY + full.valueRise, slotY - full.captionDrop
            local right = road.readingRightEdge(valueY, full.textSize)
            local captionRight = road.readingRightEdge(captionY, arc.captionSize)
            -- With fewer rows, centre the pair in the space clear of the rim at both heights.
            local x = rows == #arc.order and full.centerX[slotIndex] or (left + math.min(right, captionRight)) * 0.5
            local layout = {}
            layout.textOffsetX, layout.textOffsetY = self:scalePixelValuesToScreenVector(x, valueY)
            layout.captionOffsetX, layout.captionOffsetY = self:scalePixelValuesToScreenVector(x, captionY)
            layout.textWidth = self:scalePixelToScreenWidth(2 * math.min(x - left, right - x))
            layout.captionWidth = self:scalePixelToScreenWidth(2 * math.min(x - left, captionRight - x))
            layout.fractionLeft = self:scalePixelToScreenWidth(left)
            layout.fractionWidth = self:scalePixelToScreenWidth(right - left)
            indicator.centered = layout
        end
        if spraySlots and indicatorId == "engine" then
            -- The oil can has a different transparent margin from the engine glyph.
            indicator.oilX, indicator.oilY = self:scalePixelValuesToScreenVector(
                iconCenterX - arc.iconGlyphSize * 0.5, iconCenterY - arc.iconGlyphSize * 0.5)
        elseif spraySlots and (indicatorId == "oilPressure" or matrix and indicatorId == "transmission") then
            -- The sprayer can share this layout with a tractor. Align the square
            -- artwork by its centre, independent of the original glyph's margins.
            indicator.sprayX, indicator.sprayY = self:scalePixelValuesToScreenVector(
                iconCenterX - iconSlotSize * 0.5, iconCenterY - iconSlotSize * 0.5)
        end
        if (not band or band.field) and (indicatorId == "transmission" or indicatorId == "hydraulicFlow"
            or indicatorId == "hydraulicPressure") then
            local size = arc.iconGlyphSize
            local center = iconRightX - size * 0.5
            if not matrix and indicatorId == "transmission" then
                -- Harvest efficiency and spray flow share the same ring and icon slot.
                self.workRing = self.workRing or {}
                size, center = arc.ringIconSize, iconRightX - ringSize * 0.5
                self:layoutDashboardRing(self.workRing, ringSize, center, iconCenterY)
            end
            indicator.workIconSize, indicator.lossWidth = size, nil
            indicator.workIconX, indicator.workIconY = self:scalePixelValuesToScreenVector(
                center - size * 0.5, iconCenterY - size * 0.5)
        end
        if self.gaugeStyle then
            iconCenterX, iconCenterY = ADS_Hud.BRANDED.layoutProfileGauge(self, indicator, slotIndex, rows, indicatorId)
        elseif self.brandedDashboard then
            iconCenterX, iconCenterY = ADS_Hud.BRANDED.layoutGauge(self, indicator, slotIndex, rows,
                withRing, glyphScale, bounds, deereCompact)
            if indicatorId == "transmission" and self.workRing then
                self:layoutDashboardRing(self.workRing, ringSize, iconCenterX, iconCenterY)
            end
        end
        if matrix then
            indicator.matrixX, indicator.matrixY = self:scalePixelValuesToScreenVector(iconCenterX, iconCenterY)
            matrixSymbols.bind(self, indicator, "icon", indicatorId, stack and arc.stackedReadings.matrixIconSize)
        elseif not self.gaugeStyle then
            indicator.icon:setDimension(iconWidth, iconHeight)
        end
        if withRing then
            local ring = ADS_Hud.DASHBOARD_RING
            local ringBounds = ring.bounds
            local ringX = iconCenterX
            local ringScale = self:layoutDashboardRing(indicator, ringSize, ringX, iconCenterY)
            -- Circle centre (tile centre) and stroke radii of the baked frames.
            local tileCenter = ring.tileSize * 0.5
            indicator.ringCenterX = ringX + (tileCenter - ringBounds[1] - ringBounds[3] * 0.5) * ringScale
            indicator.ringCenterY = iconCenterY - (tileCenter - ringBounds[2] - ringBounds[4] * 0.5) * ringScale
            indicator.ringOuterRadius = ring.outerRadius * ringScale
            indicator.ringInnerRadius = (ring.outerRadius - ring.strokeWidth) * ringScale
            indicator.demandCenterX, indicator.demandCenterY = self:scalePixelValuesToScreenVector(
                indicator.ringCenterX, indicator.ringCenterY)
            indicator.demandTextWidth = self:scalePixelToScreenWidth(indicator.ringInnerRadius * 1.7)
            indicator.demandTextSize = self:scalePixelToScreenHeight(arc.demandTextSize)
            if self.gaugeStyle then
                indicator.ringCenterX, indicator.ringCenterY = iconCenterX, iconCenterY
                indicator.ringOuterRadius, indicator.ringInnerRadius = 11.55, 9.65
                indicator.demandCenterX, indicator.demandCenterY = self:scalePixelValuesToScreenVector(iconCenterX, iconCenterY)
            end
            indicator.demandTick = nil
        end
        local haloHalf = ADS_Hud.SPEEDMETER_EXTENSION.haloSize * 0.5
        indicator.haloOffsetX, indicator.haloOffsetY = self:scalePixelValuesToScreenVector(
            iconCenterX - haloHalf, iconCenterY - haloHalf)
        local cell = not band and segments ~= nil and segments[slotIndex] or nil
        if cell ~= nil then
            local bandTopY = getDashboardSeparatorY(slotIndex - 1, rows)
            cell.offsetX, cell.offsetY = self:scalePixelValuesToScreenVector(-extension.outerRadius, bandBottomY)
            local width, height = self:scalePixelValuesToScreenVector(extension.outerRadius, bandTopY - bandBottomY)
            cell.segment:setDimension(width * cell.widthScale, height)
            if cell.glow then cell.glow:setDimension(width * extension.glowStripWidth / extension.panelUVs[3], height) end
        end
        local dotHalf = arc.emptySlotDotSize * 0.5
        indicator.emptyDotOffsetX, indicator.emptyDotOffsetY = self:scalePixelValuesToScreenVector(
            getDashboardCellCenterX(slotIndex, rows) - dotHalf, slotY - dotHalf)
    end
    if self.dashboardHalo ~= nil then
        local haloSize = ADS_Hud.SPEEDMETER_EXTENSION.haloSize
        self.dashboardHalo:setDimension(self:scalePixelValuesToScreenVector(haloSize, haloSize))
    end
    if self.emptySlotDot ~= nil then
        self.emptySlotDot:setDimension(self:scalePixelValuesToScreenVector(arc.emptySlotDotSize, arc.emptySlotDotSize))
    end
    if self.fanReversalIcon ~= nil then
        self.fanReversalIcon:setDimension(self:scalePixelValuesToScreenVector(arc.iconSize, arc.iconSize))
    end
    local lights = ADS_Hud.LIGHT_SYMBOLS
    self.lightHalo:setDimension(self:scalePixelValuesToScreenVector(lights.haloSize, lights.haloSize))
    self.lightExtensionPanelWidth, self.lightExtensionPanelHeight = self:scalePixelValuesToScreenVector(
        lights.panelWidth, extension.halfHeight * 2)
    self.lightArcStyle = nil
    if self.roadLights then self.roadLights.style = nil end
    for slotIndex, lightSymbol in ipairs(self.lightSymbols) do
        layoutLightCell(self, lightSymbol, slotIndex, #self.lightSymbols, 0)
        lightSymbol.icon:setDimension(self:scalePixelValuesToScreenVector(lights.iconSize, lights.iconSize))
    end
    self.indicatorValueTextSize = self:scalePixelToScreenHeight(
        deereCompact and deereCompact.textSize or stack and stack.textSize or matrix and arc.matrixTextSize or arc.textSize)
    self.indicatorCaptionTextSize = self:scalePixelToScreenHeight(arc.captionSize)
    self.centeredValueSize = self:scalePixelToScreenHeight(arc.modernFull.textSize)
    self.centeredFractionSize = self:scalePixelToScreenHeight(arc.modernFull.fractionSize)
    -- Status icons are positioned inside the live three-header span at draw.
    for _, name in ipairs({"brakes", "warning", "oil", "service"}) do
        local indicator = self.indicators[name]
        indicator.offsetX, indicator.offsetY = self:scalePixelValuesToScreenVector(112, 80)
        indicator.icon:setDimension(self:scalePixelValuesToScreenVector(arc.iconSize, arc.iconSize))
    end

    self.tsTempText.offsetX, self.tsTempText.offsetY = self:scalePixelValuesToScreenVector(38, 3)
	self.tsTempText.size = self:scalePixelToScreenHeight(8)

end

local function formatServiceHours(hours)
    if math.abs(hours - math.floor(hours + 0.5)) < 0.05 then
        return string.format("%d", math.floor(hours + 0.5))
    end
    return string.format("%.1f", hours)
end

local function readingColor(color, alpha)
    return color[1], color[2], color[3], (color[4] or 1) * (alpha or 1)
end

-- The service bezel and lamp sockets share the same period boundaries.
-- Auto and model overrides both supply the effective year.
local function getClassicDashboardIndex(hud, vehicle)
    local year = ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle)
    if hud.classicStyleYear ~= year then
        local index = ADS_Config.DASHBOARD_INDEX.color
        while index > ADS_Config.DASHBOARD_INDEX.ivory and year < ADS_Config.HUD_DASHBOARDS[index].year do
            index = index - 1
        end
        hud.classicStyleYear, hud.classicStyleIndex = year, index
    end
    return hud.classicStyleIndex
end

-- Single fill for the panel and exposed glass. Relief sprites often carry
-- their own black pixels on top of a dark face. Use the per-layer alpha
-- of two equal passes for these details instead of an opaque second coat.
do
    local lastBoost, alpha, relief
    function ADS_Hud.getDashboardAlpha(detail)
        local boost = ADS_Config.HUD.BACKGROUND_OPACITY_BOOST or 0
        if lastBoost ~= boost then
            lastBoost = boost
            alpha = ADS_Hud.getBoostedAlpha(ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4], boost)
            relief = 1 - math.sqrt(1 - alpha)
        end
        return detail and relief or alpha
    end
end

-- Restore RGB immediately: several instruments share cached sprites and UV banks.
function ADS_Hud.renderStarterTint(overlay, brightness)
    if not brightness then return overlay:render() end
    local r, g, b = overlay.r, overlay.g, overlay.b
    overlay:setColor(r * brightness, g * brightness, b * brightness, overlay.a)
    overlay:render()
    overlay:setColor(r, g, b, overlay.a)
end

function ADS_Hud.renderDashboardLayer(overlay, detail, brightness)
    local alpha = ADS_Hud.getDashboardAlpha(detail)
    if overlay.a ~= alpha then overlay:setColor(nil, nil, nil, alpha) end
    ADS_Hud.renderStarterTint(overlay, brightness)
end

local function renderInstrumentHousing(panel, x, y, width, height)
    panel:setPosition(x, y)
    panel:setDimension(width, height)
    ADS_Hud.renderDashboardLayer(panel, true)
end

local serviceTexture = "images/textures/ui/serviceBezels.dds"
local lcdTextureSize = {512, 1024}

local function serviceRegisterY(hud, centerY)
    local layout = ADS_Hud.SERVICE_INTERVAL_READOUT
    return centerY + hud:scalePixelToScreenHeight((layout.textY + layout.barY + layout.elapsedTextSize) * 0.5)
end

local function serviceBarY(hud, centerY)
    local y = centerY + hud:scalePixelToScreenHeight(ADS_Hud.SERVICE_INTERVAL_READOUT.barY)
    return math.floor(y * g_screenHeight + 0.5) / g_screenHeight
end

-- Two columns in dashboard order, omitting the automatic selector.
-- The transparent gutter keeps the rim clear of neighbouring tachometer labels.
local function drawServiceHousing(hud, index, centerX, centerY)
    local panel = hud.serviceHousing
    if not panel then
        panel = Overlay.new(hud.modDirectory .. serviceTexture, 0, 0, 0, 0)
        hud.serviceHousing = panel
    end
    if panel.styleIndex ~= index then
        local slot = index - ADS_Config.DASHBOARD_INDEX.ivory
        panel:setUVs(GuiUtils.getUVs({slot % 2 * 256, 12 + math.floor(slot / 2) * 128, 256, 104}, lcdTextureSize))
        panel.styleIndex = index
    end
    local width, height = hud:scalePixelValuesToScreenVector(64, 26)
    renderInstrumentHousing(panel, centerX - width * 0.5, centerY - height * 0.5, width, height)
end

local getMatrixTextWidth
do
local MATRIX_ATLAS = "images/textures/ui/matrixReadings.dds"
local MATRIX_SERVICE_COLOR = {1, 1, 1, 1}
-- Pre-rasterized dot grids. Small displays use 3 x 5 cells, larger ones
-- 5 x 7. A narrow strike keeps the row spacing of the full-size digits.
local tiny = {top = 0, cellW = 8, cellH = 8, height = 5, width = 3, pitch = 1, gap = 1}
local small = {top = 16, cellW = 8, cellH = 12, height = 9, width = 5, pitch = 2, gap = 2,
    narrow = {top = 40, cellW = 8, cellH = 12, height = 9, width = 3, pitch = 1, gap = 2}}
local regular = {top = 64, cellW = 16, cellH = 16, height = 13, width = 9, pitch = 2, gap = 2,
    narrow = {top = 112, cellW = 8, cellH = 16, height = 13, width = 5, pitch = 1, gap = 2}}
local large = {top = 144, cellW = 16, cellH = 22, height = 20, width = 14, pitch = 3, gap = 3,
    narrow = {top = 212, cellW = 11, cellH = 22, height = 20, width = 9, pitch = 2, gap = 2}}

local function loadMatrixGlyphs(font)
    local atlasSize, columns = {256, 256}, math.floor(256 / font.cellW)
    local order = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZh.,/-%"
    local glyphs = {[32] = {width = 0}} -- spaces separate two advances
    for cell = 0, #order do
        -- Use the final byte of UTF-8 degree as the key. Its leading byte is validated separately.
        local key = string.byte(order, cell + 1) or 176
        local width = font.width
        local dot = font.pitch == 3 and 2 or 1
        if key == 46 then width = dot end -- decimal point
        if key == 44 then width = dot + font.pitch end -- decimal comma
        if key == 45 or key == 176 then width = dot + 2 * font.pitch end -- minus and degree
        glyphs[key] = {width = width, uvs = GuiUtils.getUVs(
            {1 + font.cellW * (cell % columns), font.top + 1 + font.cellH * math.floor(cell / columns),
                width, font.height}, atlasSize)}
    end
    font.glyphs = glyphs
    return glyphs
end

local function measureMatrixLine(font, text)
    local glyphs = font.glyphs or loadMatrixGlyphs(font)
    local width, count, spaces, leadByte = 0, 0, 0, false
    for index = 1, #text do
        local key = string.byte(text, index)
        if key == 194 and not leadByte then
            leadByte = true
        else
            local glyph = glyphs[key]
            if glyph == nil or leadByte ~= (key == 176) then return nil end
            leadByte = false
            width, count = width + glyph.width, count + 1
            if key == 32 then spaces = spaces + 1 end
        end
    end
    if leadByte then return nil end
    return width, math.max(0, count - 1), spaces
end

-- Keep the sampling grid at 1:1 whenever possible. Fractional resampling
-- of a two-pixel pitch can erase every second row or join adjacent dots.
local function matrixMetrics(text, size, maxWidth)
    local pixels = size * g_screenHeight
    local font = pixels < 7 and tiny or pixels < 11 and small or pixels < 17 and regular or large
    local scale = font == large and math.max(1, pixels / font.height) or 1
    local limit = maxWidth and math.floor(maxWidth * g_screenWidth + 0.0001) or math.huge
    local width, gaps, spaces = measureMatrixLine(font, text)
    if not width then return nil end
    if (width + gaps) * scale > limit and font.narrow then
        font = font.narrow
        width = measureMatrixLine(font, text)
    end
    local gap = font.gap
    if maxWidth and gaps > 0 then gap = math.clamp(math.floor((limit / scale - width) / gaps), 1, gap) end
    -- Drop the extra advance around separators before squeezing long registers.
    local compact = (width + gaps * gap) * scale > limit and spaces > 0
    width = width + math.max(0, gaps - (compact and spaces or 0)) * gap
    local scaleX = width > 0 and math.min(scale, limit / width) or scale
    return width * scaleX, font, gap, scaleX, font.height * scale, compact
end

getMatrixTextWidth = function(text, size, maxWidth)
    local width = matrixMetrics(text, size, maxWidth)
    return width and width / g_screenWidth
end

-- Each instrument keeps its own line. Only the longest visible string in
-- that field determines the number of overlays, never the number of samples.
local function layoutMatrixLine(hud, line, text, x, y, size, alignment, maxWidth)
    local width, font, gap, scaleX, height, compact = matrixMetrics(text, size, maxWidth)
    if not width then return false end
    line.text, line.x, line.y, line.size = text, x, y, size
    line.alignment, line.maxWidth = alignment, maxWidth
    line.screenWidth, line.screenHeight = g_screenWidth, g_screenHeight
    line.count = 0
    if width == 0 then return true end
    x = x * g_screenWidth
    if alignment == RenderText.ALIGN_CENTER then
        x = x - width * 0.5
    elseif alignment == RenderText.ALIGN_RIGHT then
        x = x - width
    end
    x = math.floor(x + 0.5)
    y = math.floor((y + size * 0.5) * g_screenHeight - height * 0.5 + 0.5) / g_screenHeight
    local h = height / g_screenHeight
    for index = 1, #text do
        local glyph = font.glyphs[string.byte(text, index)]
        if glyph and (glyph.uvs or not compact) then
            if glyph.uvs ~= nil then
                line.count = line.count + 1
                local overlay = line[line.count]
                if not overlay then
                    overlay = Overlay.new(hud.modDirectory .. MATRIX_ATLAS, 0, 0, 0, 0)
                    line[line.count] = overlay
                end
                if overlay.uvs ~= glyph.uvs then overlay:setUVs(glyph.uvs) end
                local w = glyph.width * scaleX / g_screenWidth
                if overlay.width ~= w or overlay.height ~= h then overlay:setDimension(w, h) end
                overlay:setPosition(x / g_screenWidth, y)
            end
            x = x + (glyph.width + gap) * scaleX
        end
    end
    return true
end

function ADS_Hud:drawMatrixText(text, x, y, size, color, alignment, alpha, maxWidth, field)
    if not self.matrixLines then self.matrixLines = {} end
    field = field or "default"
    local line = self.matrixLines[field]
    if not line then
        line = {}
        self.matrixLines[field] = line
    end
    if line.text ~= text or line.x ~= x or line.y ~= y or line.size ~= size or line.alignment ~= alignment
        or line.maxWidth ~= maxWidth or line.screenWidth ~= g_screenWidth or line.screenHeight ~= g_screenHeight then
        if not layoutMatrixLine(self, line, text, x, y, size, alignment, maxWidth) then return false end
    end
    -- Warning colours and power can change while the number stays the same.
    -- Recolour hidden slots too, ready for a shorter value to grow again.
    local r, g, b, a = readingColor(color, alpha)
    if line.r ~= r or line.g ~= g or line.b ~= b or line.a ~= a or line.tinted ~= #line then
        for i = 1, #line do line[i]:setColor(r, g, b, a) end
        line.r, line.g, line.b, line.a, line.tinted = r, g, b, a, #line
    end
    for i = 1, line.count do line[i]:render() end
    return true
end

local function drawMatrixServiceReadout(hud, centerX, textY, width, hours, unit, alpha)
    local size = hud:scalePixelToScreenHeight(8.5)
    local insetWidth = width - hud:scalePixelToScreenWidth(4)
    if hud:drawMatrixText(hours .. unit, centerX, textY, size, MATRIX_SERVICE_COLOR, RenderText.ALIGN_CENTER,
        alpha, insetWidth, "service") then return end

    -- Keep localized unit abbreviations that are outside the matrix alphabet.
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(false)
    local geometry = hud.matrixServiceUnitGeometry
    if not geometry or geometry.unit ~= unit or geometry.size ~= size or geometry.screenWidth ~= g_screenWidth
        or geometry.screenHeight ~= g_screenHeight then
        geometry = {unit = unit, size = size, width = getTextWidth(size, unit),
            screenWidth = g_screenWidth, screenHeight = g_screenHeight}
        hud.matrixServiceUnitGeometry = geometry
    end
    -- The condensed strike can be narrower than the available width. Centre
    -- the localized suffix with the actual dots and reuse the fit between ticks.
    if geometry.hours ~= hours or geometry.inset ~= insetWidth then
        local hoursWidth = getMatrixTextWidth(hours, size)
        local fit = math.min(1, insetWidth / (hoursWidth + geometry.width))
        geometry.hours, geometry.inset = hours, insetWidth
        geometry.limit, geometry.unitSize = hoursWidth * fit, size * fit
        geometry.offset = getMatrixTextWidth(hours, size, geometry.limit)
        geometry.halfWidth = (geometry.offset + geometry.width * fit) * 0.5
    end
    local x = centerX - geometry.halfWidth
    hud:drawMatrixText(hours, x, textY, size, MATRIX_SERVICE_COLOR, RenderText.ALIGN_LEFT, alpha, geometry.limit, "service")
    setTextColor(readingColor(MATRIX_SERVICE_COLOR, alpha))
    renderText(x + geometry.offset, textY, geometry.unitSize, unit)
    setTextColor(1, 1, 1, 1)
end

local function drawInlineServiceHours(hud, centerX, textY, width, elapsedText, interval, unit, elapsedColor, alpha, framed)
    local layout = ADS_Hud.SERVICE_INTERVAL_READOUT
    local digits = ADS_SpeedMeter and ADS_SpeedMeter.drawModernServiceNumber
    local elapsedSize = hud:scalePixelToScreenHeight(layout.elapsedTextSize)
    local intervalSize = hud:scalePixelToScreenHeight(layout.intervalTextSize)
    local geometry = hud.serviceIntervalReadoutGeometry

    -- Re-measure only when the displayed tenth, interval, language or HUD scale changes.
    if geometry == nil or geometry.elapsedText ~= elapsedText or geometry.interval ~= interval or geometry.unit ~= unit
        or geometry.digits ~= digits
        or geometry.elapsedSize ~= elapsedSize or geometry.intervalSize ~= intervalSize or geometry.width ~= width then
        setTextBold(true)
        local elapsedWidth = getTextWidth(elapsedSize, elapsedText)
        setTextBold(false)
        local suffix = " " .. unit
        local intervalText = " / " .. interval .. suffix
        local intervalWidth = getTextWidth(intervalSize, intervalText)
        local fit = math.min(1, width / math.max(elapsedWidth + intervalWidth, 0.000001))
        geometry = {elapsedText = elapsedText, intervalText = intervalText, interval = interval, unit = unit, digits = digits,
            elapsedSize = elapsedSize, intervalSize = intervalSize, width = width,
            fit = fit, elapsedWidth = elapsedWidth * fit, textWidth = (elapsedWidth + intervalWidth) * fit}
        if digits then
            geometry.prefixWidth = getTextWidth(intervalSize, " / ") * fit
            geometry.suffix = suffix
            geometry.suffixOffset = (intervalWidth - getTextWidth(intervalSize, suffix)) * fit
        end
        hud.serviceIntervalReadoutGeometry = geometry
    end

    local textX = centerX - geometry.textWidth * 0.5
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(true)
    if not digits or not digits(hud, "elapsed", elapsedText, textX, textY, elapsedSize * geometry.fit,
            geometry.elapsedWidth, elapsedColor, alpha, framed) then
        setTextColor(readingColor(elapsedColor, alpha))
        renderText(textX, textY, elapsedSize * geometry.fit, elapsedText)
    end
    setTextBold(false)
    setTextColor(unpack(layout.secondaryColor))
    local intervalX, size = textX + geometry.elapsedWidth, intervalSize * geometry.fit
    if digits and digits(hud, "interval", interval, intervalX + geometry.prefixWidth, textY, size,
            geometry.suffixOffset - geometry.prefixWidth, layout.secondaryColor, nil, framed) then
        renderText(intervalX, textY, size, " / ")
        renderText(intervalX + geometry.suffixOffset, textY, size, geometry.suffix)
    else
        renderText(intervalX, textY, size, geometry.intervalText)
    end
    setTextColor(1, 1, 1, 1)
end

function ADS_Hud:drawServiceIntervalReadout(centerX, centerY, elapsedHours, intervalHours, alpha, brandedDial)
    if brandedDial then
        if elapsedHours == nil then return end
        local style = ADS_Hud.BRANDED
        local profile = ADS_Hud.BRANDED.getProfile(self.vehicle, "speedMeter")
        local width, barY = self:scalePixelValuesToScreenVector(48, 50)
        local size = self:scalePixelToScreenHeight(11)
        local unit = g_i18n:getText("ads_ws_hours_unit")
        local color = ADS_Utils.getServiceIntervalColor(elapsedHours, intervalHours)
        local colors = ADS_VehiclePerformance.COLORS
        local warning = (color == colors.WARNING or color == colors.CRITICAL) and color or nil
        setTextBold(true)
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextColor(readingColor(warning or ADS_Hud.DASHBOARD_ARC.digitalWhite, alpha))
        local text = string.format("%.1f / %s %s", elapsedHours, formatServiceHours(intervalHours), unit)
        local maximum = self:scalePixelToScreenWidth(74)
        local geometry = self.brandedServiceText or {}
        self.brandedServiceText = geometry
        if geometry.text ~= text or geometry.size ~= size or geometry.width ~= maximum then
            geometry.text, geometry.size, geometry.width = text, size, maximum
            geometry.fit = size * math.min(1, maximum / math.max(getTextWidth(size, text), 0.000001))
        end
        if profile then
            local x, y = self:scalePixelValuesToScreenVector(1, 1)
            local wrench = style.symbol(profile, self, "wrench", profile.firstIcon + 11)
            wrench:setDimension(18.8 * x, 18.8 * y)
            wrench:setPosition(centerX - 38.4 * x, centerY - 97.4 * y)
            wrench:setColor(readingColor(warning or style.dim, alpha))
            wrench:render()
            setTextAlignment(RenderText.ALIGN_LEFT)
            renderText(centerX - 17 * x, centerY - 88 * y, geometry.fit, text)
        else
            renderText(centerX, centerY + self:scalePixelToScreenHeight(59), geometry.fit, text)
            local progress = intervalHours > 0 and elapsedHours / intervalHours or 0
            style.drawBar(centerX - width * 0.5, centerY + barY, width,
                self:scalePixelToScreenHeight(2), progress, warning)
        end
        setTextBold(false)
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
        setTextColor(1, 1, 1, 1)
        return
    end
    local layout = ADS_Hud.SERVICE_INTERVAL_READOUT
    local width = self:scalePixelToScreenWidth(layout.width)
    local barX = centerX - width * 0.5
    local barY = serviceBarY(self, centerY)
    local matrix = ADS_Config.usesMatrixDashboard(self.vehicle)
    local framed = not matrix and ADS_Config.usesFramedDigitalDashboard(self.vehicle)
    -- Snap the groove and the progress bar together at fractional HUD scales.
    -- The larger modern digits need a lower baseline inside the same window.
    local textY = barY + self:scalePixelToScreenHeight(matrix and 6.3 or 5.2)
    if matrix or framed then
        local styles = ADS_Config.DASHBOARD_INDEX
        local index = matrix and styles.matrix or styles.framed
        drawServiceHousing(self, index, centerX, barY + self:scalePixelToScreenHeight(8.35))
    end
    if elapsedHours == nil then return end
    local elapsedColor = ADS_Utils.getServiceIntervalColor(elapsedHours, intervalHours)
    local elapsedText = string.format("%.1f", elapsedHours)
    local intervalText = formatServiceHours(intervalHours)
    local unit = g_i18n:getText("ads_ws_hours_unit")
    if matrix then
        drawMatrixServiceReadout(self, centerX, textY, width, elapsedText .. " / " .. intervalText, " " .. unit, alpha)
    else
        drawInlineServiceHours(self, centerX, textY, width, elapsedText, intervalText, unit, elapsedColor, alpha, framed)
    end

    local barHeight = math.max(self:scalePixelToScreenHeight(layout.barHeight), 1 / g_screenHeight)
    drawFilledRect(barX, barY, width, barHeight, unpack(layout.trackColor))
    local progress = intervalHours > 0 and math.clamp(elapsedHours / intervalHours, 0, 1) or 0
    if progress > 0 then
        local colors = ADS_VehiclePerformance.COLORS
        local fillColor = (elapsedColor == colors.WARNING or elapsedColor == colors.CRITICAL)
            and elapsedColor or ADS_Hud.COLOR_GAME_GREEN
        drawFilledRect(barX, barY, width * progress, barHeight, unpack(fillColor))
    end
end
end

function ADS_Hud:drawDashboardRing(indicator, posX, posY, progress, fillColor)
    if indicator.ring == nil or progress == nil then return end
    local testing = self.dashboardStartupProgress ~= nil
    if testing then progress = self.dashboardStartupProgress end
    local x, y = posX + indicator.ringOffsetX, posY + indicator.ringOffsetY
    indicator.ring:setPosition(x, y)
    indicator.ring:setColor(unpack(ADS_Hud.DASHBOARD_ARC.ringTrackColor))
    indicator.ring:render()
    local steps = ADS_Hud.DASHBOARD_RING.steps
    -- Reserve the completely filled frame for actual full scale, rather than
    -- rounding a still-orange 99% reading to a full-looking ring.
    local frame = progress >= 1 and steps
        or math.min(math.floor(math.clamp(progress, 0, 1) * steps + 0.5), steps - 1)
    if frame > 0 then
        local colors = ADS_Hud.DASHBOARD_ARC.ringColors
        local warningRatio = ADS_Config.HYDRAULICS.SIMULATION.READINGS_WARNING_RATIO
        local color = colors.normal
        if testing then color = ADS_VehiclePerformance.COLORS.WARNING
        elseif fillColor ~= nil then color = fillColor
        elseif progress >= 1 then color = colors.critical
        elseif progress > warningRatio then color = colors.warning end
        if indicator.ringFrame ~= frame then
            indicator.ringFill:setUVs(self.dashboardRingUVs[frame])
            indicator.ringFrame = frame
        end
        indicator.ringFill:setPosition(x, y)
        indicator.ringFill:setColor(unpack(color))
        indicator.ringFill:render()
    end
end

-- Radial tick at the demand's place on the ring, drawn as a short row of
-- small squares (overlays cannot rotate without aspect distortion). The
-- offsets are recomputed only when the demand ratio or the HUD scale changes.
function ADS_Hud:drawDashboardDemandTick(indicator, posX, posY, ratio)
    local arc = ADS_Hud.DASHBOARD_ARC
    ratio = math.clamp(ratio, 0, 1)
    if self.gaugeStyle and self.gaugeStyle.segments then
        local w, h = self:scalePixelValuesToScreenVector(1.2, self.gaugeStyle.barHeight + 2)
        drawFilledRect(posX + indicator.arcX + indicator.arcWidth * ratio - w * 0.5,
            posY + indicator.trackY + (indicator.arcHeight - h) * 0.5, w, h, unpack(arc.demandTickColor))
        return
    end
    local tick = indicator.demandTick
    if tick == nil or tick.ratio ~= ratio then
        local angle = self.fendtDashboard and math.rad(-142 + ratio * 284) or ratio * 2 * math.pi
        local sinA, cosA = math.sin(angle), math.cos(angle)
        local half = arc.demandTickSize * 0.5
        local width, height = self:scalePixelValuesToScreenVector(arc.demandTickSize, arc.demandTickSize)
        tick = {ratio = ratio, width = width, height = height, points = {}}
        local middle = (indicator.ringInnerRadius + indicator.ringOuterRadius) * 0.5
        local radius = middle - arc.demandTickLength * 0.5 + half
        local outer = middle + arc.demandTickLength * 0.5 - half
        while radius <= outer + 0.001 do
            -- Clockwise from the top, like the baked ring frames.
            local x, y = self:scalePixelValuesToScreenVector(indicator.ringCenterX + radius * sinA - half,
                indicator.ringCenterY + radius * cosA - half)
            tick.points[#tick.points + 1] = {x, y}
            radius = radius + arc.demandTickSize * 0.5
        end
        indicator.demandTick = tick
    end
    local color = arc.demandTickColor
    for _, point in ipairs(tick.points) do
        drawFilledRect(posX + point[1], posY + point[2], tick.width, tick.height, color[1], color[2], color[3], color[4])
    end
end

local function formatDashboardNumber(value, decimals)
    if decimals == 1 then
        return (string.format("%.1f", value):gsub("%.", g_i18n.decimalSeparator or "."))
    end
    return g_i18n:formatNumber(value, decimals)
end

-- Resolve the panel independently of the speedometer, including model and preview overrides.
function road.getReadingStyle(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem
    if not ADS_SpeedMeter or not spec then return nil end
    local style = ADS_Config.resolveHudStyle(vehicle, ADS_Config.getDashboardIndex(spec))
    if style == ADS_Config.DASHBOARD_INDEX.framed or style == ADS_Config.DASHBOARD_INDEX.modern then
        return style
    end
end

-- Pass the original colour to both glyphs and native units.
function road.drawReading(hud, key, text, x, y, size, color, alpha, alignment, vertical)
    setTextColor(readingColor(color, alpha))
    if key and hud.readingStyle
        and ADS_SpeedMeter.drawModernReading(hud, key, text, x, y, size, color, alpha,
            alignment or RenderText.ALIGN_LEFT, vertical or RenderText.VERTICAL_ALIGN_MIDDLE, hud.readingStyle) then return end
    renderText(x, y, size, text)
end

-- The test moves the ring only. Hide the tick until the ring tracks delivery.
function ADS_Hud:drawDashboardDemand(indicator, posX, posY, reading, sweepProgress)
    local arc = ADS_Hud.DASHBOARD_ARC
    local hasScale = reading.maxValue ~= nil and reading.maxValue > 0
    local demand = reading.demand
    if sweepProgress == nil and hasScale and not reading.hideDemandTick then
        self:drawDashboardDemandTick(indicator, posX, posY, demand / reading.maxValue)
    end
    local text = formatDashboardNumber(demand, demand < 10 and 1 or 0)
    local geometry = indicator.demandGeometry
    if geometry == nil or geometry.text ~= text or geometry.size ~= indicator.demandTextSize then
        setTextBold(true)
        local width = getTextWidth(indicator.demandTextSize, text)
        geometry = geometry or {}
        geometry.text, geometry.size = text, indicator.demandTextSize
        geometry.fittedSize = indicator.demandTextSize * math.min(1, indicator.demandTextWidth / math.max(width, 0.000001))
        indicator.demandGeometry = geometry
    end
    setTextBold(true)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    -- If the pump delivers nothing there is no coloured fill to warn the
    -- driver. Keep the empty track and colour the unmet demand itself.
    local noDelivery = sweepProgress == nil and demand > 0 and reading.progress == 0
    road.drawReading(self, "demand", text, posX + indicator.demandCenterX, posY + indicator.demandCenterY,
        geometry.fittedSize, noDelivery and reading.fillColor or arc.demandTextColor, reading.alpha, RenderText.ALIGN_CENTER)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function getDashboardTextSize(indicator, text, size, width, cacheKey)
    local geometry = indicator[cacheKey]
    if geometry == nil or geometry.text ~= text or geometry.size ~= size or geometry.width ~= width then
        local fittedSize = size
        if width ~= nil then
            fittedSize = size * math.min(1, width / math.max(getTextWidth(size, text), 0.000001))
        end
        geometry = geometry or {}
        geometry.text, geometry.size, geometry.width, geometry.fittedSize = text, size, width, fittedSize
        -- Status centring and preview units depend on the previous measurement.
        geometry.matrix, geometry.inset, geometry.unitSize, geometry.unitOffset = nil, nil, nil, nil
        indicator[cacheKey] = geometry
    end
    return geometry.fittedSize
end

local function getAirRestrictionIcon(hud)
    if hud.airRestrictionIcon == nil then
        hud.airRestrictionIcon = newDashboardLamp("air")
    end
    return hud.airRestrictionIcon
end

-- The upper atlas has paired lamp strips (three/four, then four/five for colour LCD)
-- followed by three message windows. The lower row holds the fuel columns.
local function drawInstrumentHousing(panel, slot, column, x, y, width, height)
    if panel.atlasSlot ~= slot then
        local uv = column and {8 + slot * 144, 492, 128, 520}
            or {8 + slot % 3 * 340, 4 + math.floor(slot / 3) * 80, 320, 72}
        panel:setUVs(GuiUtils.getUVs(uv, {1024, 1024}))
        panel.atlasSlot = slot
    end
    renderInstrumentHousing(panel, x, y, width, height)
end

local dashboardHeaderNames = {"gearIcon", "repairIcon", "fuelIcon"}
local function getDashboardStatusBounds(self, speedMeter, beforeHeaders, inset)
    local layout = ADS_Hud.DASHBOARD_STATUS
    local rightX, anchorY, anchorHeight
    if beforeHeaders and speedMeter.speedBgRight then
        -- The cap already has its live position when the background is drawn.
        -- Project the first header before the native icon pass updates it.
        local x, y = speedMeter.speedBgRight:getPosition()
        local icon = speedMeter.fuelIcon
        rightX = x + speedMeter.speedBgRight.width
        if icon and speedMeter.sectionOffsetX and speedMeter.sectionOffsetY and speedMeter.fuelOffsetX
            and speedMeter.fuelOffsetY and speedMeter.fuelIconOffsetX and speedMeter.fuelIconOffsetY then
            rightX = rightX + speedMeter.sectionOffsetX + speedMeter.fuelOffsetX + speedMeter.fuelIconOffsetX + icon.width
            anchorY = y + speedMeter.sectionOffsetY + speedMeter.fuelOffsetY + speedMeter.fuelIconOffsetY
            anchorHeight = icon.height
            -- Only the modern inset is drawn in this early pass. The other
            -- housings use the first live header (gear), which can be taller.
            local gear = speedMeter.gearIcon
            if inset ~= layout.digital and gear and (gear.width or 0) > 0 then
                if speedMeter.gearOffsetY and speedMeter.gearIconOffsetY then
                    anchorY = y + speedMeter.sectionOffsetY + speedMeter.gearOffsetY + speedMeter.gearIconOffsetY
                end
                anchorHeight = gear.height
            end
        else
            rightX = rightX - self:scalePixelToScreenWidth(7)
            anchorY, anchorHeight = y + self:scalePixelToScreenHeight(191), self:scalePixelToScreenHeight(30)
        end
    else
        -- Keep the live overlays intact for DEF/AdBlue and other HUD integrations.
        for _, name in ipairs(dashboardHeaderNames) do
            local icon = speedMeter[name]
            if icon ~= nil and (icon.width or 0) > 0 then
                local x, y = icon:getPosition()
                rightX = rightX ~= nil and math.max(rightX, x + icon.width) or x + icon.width
                if anchorY == nil then anchorY, anchorHeight = y, icon.height end
            end
        end
    end
    if rightX == nil then
        local bgX, bgY = speedMeter.speedBg:getPosition()
        local dx, dy = self:scalePixelValuesToScreenVector(112 + layout.fallbackWidth, 80)
        rightX, anchorY = bgX + speedMeter.speedGaugeCenterOffsetX + dx, bgY + speedMeter.speedGaugeCenterOffsetY + dy
        anchorHeight = self:scalePixelToScreenHeight(layout.height)
    end
    local height = self:scalePixelToScreenHeight(inset and inset.height or layout.height)
    local y = anchorY + (anchorHeight - height) * 0.5 + self:scalePixelToScreenHeight(layout.offsetY)
    -- The fuel header ends 7 px inside the right edge. Leave enough room
    -- for the complete lower-left corner, including on the compact cluster.
    local compact = speedMeter.adsAnalogHeaders and not speedMeter.adsFuelColumnX
    local width = self:scalePixelToScreenWidth(compact and 91 or 101)
    if speedMeter.speedBg and speedMeter.speedGaugeCenterOffsetX then
        local bgX = speedMeter.speedBg:getPosition()
        local limit = bgX + speedMeter.speedGaugeCenterOffsetX + self:scalePixelToScreenWidth(91)
        if rightX > limit then width = math.min(width, rightX - limit) end
    end
    if inset then
        local narrow = math.min(width, self:scalePixelToScreenWidth(inset.width))
        local dx, dy = self:scalePixelValuesToScreenVector(layout.displayShift, layout.displayShift)
        rightX = rightX - (width - narrow) * 0.5 - dx
        y = y - dy
        width = narrow
    end
    return rightX - width, rightX, y, height, anchorY
end

-- Keep the dark inset separate from the tintable contour, including during blinking.
local function prepareModernStatus(hud, speedMeter)
    local status = hud.modernStatus
    if not status then
        local lights = ADS_Hud.LIGHT_SYMBOLS
        local texture = hud.modDirectory .. lights.texture
        local panel = Overlay.new(texture, 0, 0, 0, 0)
        panel:setUVs(GuiUtils.getUVs({8, 436, 276, 69}, lights.textureSize))
        local border = Overlay.new(texture, 0, 0, 0, 0)
        border:setUVs(GuiUtils.getUVs({300, 436, 184, 46}, lights.textureSize))
        status = {panel = panel, border = border}
        hud.modernStatus = status
    end
    local left, right, bottom, height = getDashboardStatusBounds(hud, speedMeter, true, ADS_Hud.DASHBOARD_STATUS.digital)
    status.left, status.right, status.bottom, status.top = left, right, bottom, bottom + height
    return status
end

function ADS_Hud:drawDashboardStatus(speedMeter, indicatorId, color)
    local layout = ADS_Hud.DASHBOARD_STATUS
    local branded = self.brandedDashboard and ADS_Hud.BRANDED
    local matrix = ADS_Config.usesMatrixDashboard(self.vehicle)
    local cluster = (matrix or ADS_Config.usesFramedDigitalDashboard(self.vehicle)) and getFramedCluster(self, matrix)
    local panel = cluster and cluster.status or self.dashboardStatusPanel
    local status
    if not branded and not cluster and not ADS_Config.usesClassicDashboard(self.vehicle) then
        status = speedMeter.adsModernStatus or prepareModernStatus(self, speedMeter)
    end
    local border = status and status.border or cluster and cluster.border or self.dashboardStatusBorder
    local leftX, rightX, y, height
    if branded then
        if indicatorId == nil then return end
        local bgX, bgY = speedMeter.speedBg:getPosition()
        local cx = bgX + speedMeter.speedGaugeCenterOffsetX
        local cy = bgY + speedMeter.speedGaugeCenterOffsetY
        leftX = cx + self:scalePixelToScreenWidth(109)
        rightX = leftX + self:scalePixelToScreenWidth(94)
        y = cy + self:scalePixelToScreenHeight(branded.status.bottom)
        height = self:scalePixelToScreenHeight(branded.status.height)
        if not speedMeter.adsBrandedCenterY then
            branded.drawRule(self, leftX, cy + self:scalePixelToScreenHeight(76), 94)
        end
    elseif status then
        leftX, rightX, y, height = status.left, status.right, status.bottom, status.top - status.bottom
    else
        leftX, rightX, y, height = getDashboardStatusBounds(self, speedMeter, false, matrix and layout.matrix or cluster and layout.framed)
    end
    local isLit = color ~= layout.inactiveColor and color ~= layout.blinkOffColor
    if indicatorId == nil then
        if cluster then
            drawInstrumentHousing(panel, matrix and 14 or 15, false, leftX, y, rightX - leftX, height)
        end
        return
    end
    if isLit and not branded then
        -- The glow texture has 12 logical pixels of padding around the frame.
        local padX, padY = (rightX - leftX) * 12 / 128, height * 12 / 40
        self.dashboardStatusGlow:setPosition(leftX - padX, y - padY)
        self.dashboardStatusGlow:setDimension(rightX - leftX + padX * 2, height + padY * 2)
        self.dashboardStatusGlow:setColor(color[1], color[2], color[3], (color[4] or 1) * layout.glowAlpha)
        ADS_Hud.renderStarterTint(self.dashboardStatusGlow, self.starterHud and self.starterHud.lamp)
    end
    if not branded then
        if status then
            renderInstrumentHousing(status.panel, leftX, y, rightX - leftX, height)
        else
            drawInstrumentHousing(panel, matrix and 14 or cluster and 15 or 16, false, leftX, y, rightX - leftX, height)
        end
    end

    -- The unlit lens is part of the housing. Only draw its light on active frames.
    if cluster and isLit then
        local lamp = cluster.statusLamp
        lamp:setPosition(leftX, y)
        lamp:setDimension(self:scalePixelToScreenWidth(12), height)
        lamp:setColor(unpack(color))
        ADS_Hud.renderStarterTint(lamp, self.starterHud and self.starterHud.lamp)
    end

    local icon, label
    local preheatLabelKey = PREHEAT_LAMP.labels[indicatorId]
    if preheatLabelKey ~= nil then
        icon = self.preheatIcon
        self.preheatLabels = self.preheatLabels or {}
        self.preheatLabels[indicatorId] = self.preheatLabels[indicatorId] or g_i18n:getText(preheatLabelKey)
        label = self.preheatLabels[indicatorId]
    elseif indicatorId == "air" then
        icon, label = getAirRestrictionIcon(self), layout.labels.air
    else
        icon = indicatorId == "fanReversal" and self.fanReversalIcon or self.indicators[indicatorId].icon
        label = layout.labels[indicatorId]
    end
    local metrics = branded and branded.status or status and layout.digital or matrix and layout.matrix
        or cluster and layout.framed or layout
    local iconSize = metrics.iconSize or layout.iconSize
    local width, iconHeight = self:scalePixelValuesToScreenVector(iconSize, iconSize)
    local padding, gap = self:scalePixelToScreenWidth(metrics.padding), self:scalePixelToScreenWidth(metrics.gap)
    -- The matrix and TFT windows reserve a fixed cell to the left of the divider.
    local rightPadding = cluster and self:scalePixelToScreenWidth(metrics.rightPadding) or padding
    local available = math.max(rightX - leftX - padding - rightPadding - width - gap, 0.000001)
    self.dashboardStatusTextGeometry = self.dashboardStatusTextGeometry or {}
    setTextBold(true)
    local size = getDashboardTextSize(self.dashboardStatusTextGeometry, label,
        self:scalePixelToScreenHeight(metrics.textSize), available, "label")
    local geometry = self.dashboardStatusTextGeometry.label
    if geometry.matrix ~= matrix then
        local labelWidth = matrix and getMatrixTextWidth(label, size, available) or getTextWidth(size, label)
        geometry.matrix, geometry.inset = matrix, math.max(0, available - labelWidth) * 0.5
    end
    if not cluster and not branded then padding = padding + geometry.inset end
    if isLit and not branded then
        local haloWidth, haloHeight = self:scalePixelValuesToScreenVector(ADS_Hud.SPEEDMETER_EXTENSION.haloSize,
            ADS_Hud.SPEEDMETER_EXTENSION.haloSize)
        self.dashboardStatusHalo:setPosition(leftX + padding + (width - haloWidth) * 0.5, y + (height - haloHeight) * 0.5)
        self.dashboardStatusHalo:setDimension(haloWidth, haloHeight)
        self.dashboardStatusHalo:setColor(color[1], color[2], color[3], (color[4] or 1) * ADS_Hud.SPEEDMETER_EXTENSION.haloAlpha)
        ADS_Hud.renderStarterTint(self.dashboardStatusHalo, self.starterHud and self.starterHud.lamp)
    end
    if matrix then
        icon = self:getMatrixSymbol(preheatLabelKey and "preheat" or indicatorId,
            leftX + padding + width * 0.5, y + height * 0.5, iconHeight)
    else
        icon:setVisible(true)
        icon:setDimension(width, iconHeight)
        icon:setPosition(leftX + padding, y + (height - iconHeight) * 0.5)
    end
    icon:setColor(unpack(color))
    ADS_Hud.renderStarterTint(icon, isLit and self.starterHud and self.starterHud.lamp)

    local textX = leftX + padding + width + gap + (cluster and geometry.inset or 0)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(color))
    if not (matrix and self:drawMatrixText(label, textX, y + (height - size) * 0.5, size,
        color, RenderText.ALIGN_LEFT, 1, rightX - rightPadding - textX, "status")) then
        -- Native middle alignment puts the capitals just below the triangle.
        local lift = (status or cluster and not matrix) and self:scalePixelToScreenHeight(layout.digital.textLift) or 0
        renderText(textX, y + height * 0.5 + lift, size, label)
    end
    -- Keep the complete contour independent of the backplate and draw it
    -- last, so the lower edge cannot be covered by the panel's contents.
    if not branded then
        border:setPosition(leftX, y)
        border:setDimension(rightX - leftX, height)
        local idle = status and color == layout.inactiveColor
        local contour = idle and layout.idleContour or color
        local alpha = isLit and 1 or (idle and 1 or status and 0.28 or 0.18) * ADS_Hud.getDashboardAlpha()
        border:setColor(contour[1], contour[2], contour[3], (contour[4] or 1) * alpha)
        border:render()
    end
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

-- The pedal setting shares the fraction layout but does not cap measured engine load.
local function preparePedalReading(hud, spec, reading)
    local adjusting = spec.throttleAdjustmentModeActive == true or (g_time or 0) < hud.throttlePedalLimitEndTime
    local override = spec.fullThrottleOverridePressed and ADS_ThrottleControl.isFullThrottleOverrideActive(hud.vehicle)
    local limit = override and 1 or spec.acceleratorPedalLimit or 1
    local percent = math.floor(math.clamp(limit, 0, 1) * 100 + 0.5)

    local arc = ADS_Hud.DASHBOARD_ARC
    if hud.pedalPercent ~= percent then
        hud.pedalPercent = percent
        hud.pedalText = " / " .. tostring(percent) .. "%"
    end
    reading.maxText = hud.pedalText
    reading.suffixColor = (adjusting or override) and ADS_Hud.COLOR_GAME_GREEN
        or percent == 0 and arc.ringColors.critical
        or percent < ADS_Config.HUD.THROTTLE_LOW_PERCENT and arc.ringColors.warning
        or arc.pedalTextColor
end

-- Width the suffix needs at its smallest size, kept out of the
-- cell's value-size fit so the maximum never forces the value off the cell.
function ADS_Hud:getDashboardMaxReserve(indicator, maxText)
    local size = self:scalePixelToScreenHeight(ADS_Hud.DASHBOARD_ARC.minMaxTextSize)
    local reserve = indicator.maxReserve
    if reserve == nil or reserve.text ~= maxText or reserve.size ~= size then
        setTextBold(false)
        reserve = {text = maxText, size = size, width = getTextWidth(size, maxText)}
        setTextBold(true)
        indicator.maxReserve = reserve
    end
    return reserve.width
end

-- Align the flow unit or pedal setting with the bottom of the bold reading.
function ADS_Hud:drawDashboardFraction(indicator, posX, posY, valueSize, reading)
    local arc = ADS_Hud.DASHBOARD_ARC
    local width = indicator.fractionWidth or indicator.textWidth
    local geometry = indicator.fractionGeometry
    if geometry == nil or geometry.text ~= reading.text or geometry.maxText ~= reading.maxText
        or geometry.valueSize ~= valueSize or geometry.width ~= width then
        local maxSize = self:scalePixelToScreenHeight(arc.maxTextSize)
        local minSize = self:scalePixelToScreenHeight(arc.minMaxTextSize)
        setTextBold(true)
        local mainWidth = getTextWidth(valueSize, reading.text)
        setTextBold(false)
        local suffixWidth = getTextWidth(maxSize, reading.maxText)
        setTextBold(true)
        -- The main value already leaves room for the minimum suffix size.
        local suffixSize = maxSize
        if mainWidth + suffixWidth > width then
            suffixSize = math.max(maxSize * (width - mainWidth) / math.max(suffixWidth, 0.000001), minSize)
        end
        geometry = geometry or {}
        geometry.text, geometry.maxText, geometry.valueSize, geometry.width = reading.text, reading.maxText, valueSize, width
        geometry.mainSize, geometry.suffixSize, geometry.mainWidth = valueSize, suffixSize, mainWidth
        geometry.left = indicator.textOffsetX
        if indicator.fractionLeft then
            -- Shift a long pair within the available slot before shrinking it.
            local total = mainWidth + suffixWidth * suffixSize / maxSize
            geometry.left = math.clamp(geometry.left - total * 0.5, indicator.fractionLeft,
                indicator.fractionLeft + width - total)
        end
        indicator.fractionGeometry = geometry
    end

    local x, y = posX + geometry.left, posY + indicator.textOffsetY
    road.drawReading(self, reading.name, reading.text, x, y, geometry.mainSize, reading.color, reading.alpha)
    setTextBold(false)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    road.drawReading(self, reading.name == "engine" and "pedalLimit", reading.maxText,
        x + geometry.mainWidth, y - geometry.mainSize * (self.centeredReadings and 0.375 or 0.5), geometry.suffixSize,
        reading.suffixColor or arc.maxTextColor, reading.alpha, RenderText.ALIGN_LEFT, RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(true)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
end

-- Fit the two font sizes as one centred line. Layout changes clear textGeometry.
function road.drawStackedValue(hud, reading, x, y, motorOff, alpha)
    local indicator, stack = reading.indicator, hud.stackedReadings
    local geometry = indicator.textGeometry
    if not geometry or geometry.text ~= reading.text then
        local size = hud.indicatorValueTextSize
        local unitSize = hud:scalePixelToScreenHeight(stack.unitSize)
        local width = getTextWidth(size, reading.digits)
        -- Oil pressure already has bar/psi in its caption. Centre the digits alone.
        local offset = 0
        if reading.unit ~= "" then
            offset = width + hud:scalePixelToScreenWidth(stack.unitGap)
            width = offset + getTextWidth(unitSize, reading.unit)
        end
        local fit = math.min(1, indicator.textWidth / width)
        geometry = geometry or {}
        geometry.text, geometry.halfWidth = reading.text, width * fit * 0.5
        geometry.size, geometry.unitSize = size * fit, unitSize * fit
        geometry.unitOffset = offset * fit
        -- Both digital counter fonts share the native unit's optical centre.
        geometry.unitDrop = hud.readingStyle and 0 or (geometry.size - geometry.unitSize) * 0.35
        indicator.textGeometry = geometry
    end
    x = x - geometry.halfWidth
    road.drawReading(hud, reading.name, reading.digits, x, y, geometry.size, reading.color, alpha)
    if reading.unit == "" then return end
    if motorOff then setTextColor(1, 1, 1, 1) end
    renderText(x + geometry.unitOffset, y - geometry.unitDrop, geometry.unitSize, reading.unit)
end

function ADS_Hud:drawDashboardCaptions(posX, posY, tempSign, readings)
    if self.indicatorCaptionTextSize == nil then return end
    local arc = ADS_Hud.DASHBOARD_ARC
    setTextBold(false)
    local centered = self.stackedReadings or self.centeredReadings
    local alignment = centered and RenderText.ALIGN_CENTER or RenderText.ALIGN_RIGHT
    local vertical = centered and RenderText.VERTICAL_ALIGN_MIDDLE or RenderText.VERTICAL_ALIGN_BOTTOM
    setTextAlignment(alignment)
    setTextVerticalAlignment(vertical)
    for _, reading in ipairs(readings) do
        -- The value pass already resolved sensor availability and preferences.
        -- A printed zero is a reading; only missing text leaves a bare dot.
        if reading.text ~= nil then
            local indicator = reading.indicator
            local text = reading.caption or arc.captionTexts[indicator.name]
            if text == "celsius" and tempSign == "°F" then text = "fahrenheit" end
            if text then
                local layout = reading.layout
                local captionSize = self.indicatorCaptionTextSize
                if self.centeredReadings then
                    captionSize = getDashboardTextSize(layout, text, captionSize, layout.captionWidth, "captionGeometry")
                end
                road.drawReading(self, reading.combined and "pressureCaption", text,
                    posX + layout.captionOffsetX, posY + layout.captionOffsetY, captionSize,
                    reading.captionColor or arc.captionColor, reading.captionAlpha, alignment, vertical)
                if reading.lossText then
                    -- Keep the main digits steady. The lower line has room
                    -- between the ring and the right-aligned t/h caption.
                    if not indicator.lossWidth then
                        local left = indicator.textOffsetX - self:scalePixelToScreenWidth(arc.textGap - 1)
                        indicator.lossX = indicator.captionOffsetX
                            - getTextWidth(self.indicatorCaptionTextSize, text) - self:scalePixelToScreenWidth(2)
                        indicator.lossWidth = indicator.lossX - left
                    end
                    local size = getDashboardTextSize(indicator, reading.lossText, self.indicatorCaptionTextSize,
                        indicator.lossWidth, "lossGeometry")
                    road.drawReading(self, "harvestLoss", reading.lossText, posX + indicator.lossX,
                        posY + indicator.captionOffsetY, size, reading.color, reading.alpha, alignment, vertical)
                end
            end
        end
    end
end

-- Arc segment of one cell in its lamp colour, with the glow and the icon
-- halo while lit. Drawn just before the cell's icon so both glows stay under
-- it. A nil or unlit colour leaves the plain grey segment.
-- Presentation-only lag on the jumpy hydraulic readings, advanced per drawn
-- frame by the elapsed game time. A new vehicle, a missing clock or a missing
-- reading starts again from the raw value.
function ADS_Hud:smoothHydraulicReadings(vehicle, ...)
    local now = g_time
    local state = self.hydraulicSmoothing
    if state == nil or state.vehicle ~= vehicle or now == nil or state.time == nil then
        state = {vehicle = vehicle, values = {}}
        self.hydraulicSmoothing = state
    end
    local dt = now ~= nil and state.time ~= nil and now - state.time or 0
    state.time = now
    local alpha = dt > 0 and 1 - math.exp(-dt / ADS_Hud.DASHBOARD_ARC.readingSmoothingTauMs) or 0
    -- Within half a display step (tenths of l/min, whole bar) the lag snaps
    -- to the raw reading, so it still reaches thresholds such as full relief.
    for index = 1, select("#", ...) do
        local value, previous = select(index, ...), state.values[index]
        if value == nil or previous == nil then
            state.values[index] = value
        else
            local smoothed = previous + (value - previous) * alpha
            local halfStep = index == 2 and 0.5 or 0.05
            state.values[index] = math.abs(smoothed - value) < halfStep and value or smoothed
        end
    end
    return state.values[1], state.values[2], state.values[3]
end

function ADS_Hud:drawDashboardCellAccent(indicatorId, color, posX, posY, accented)
    local arc, cluster = ADS_Hud.DASHBOARD_ARC, self.framedCluster
    cluster = self.activeRoadGauges or cluster
    local slotIndex = (cluster or arc).slotOf[indicatorId]
    if self.brandedDashboard then
        if slotIndex then accented[slotIndex] = true end
        return
    end
    local segments = cluster and cluster.segments or self.dashboardSegments
    local cell = segments and segments[slotIndex]
    if cell == nil then return end
    accented[slotIndex] = true

    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local x, y = posX + cell.offsetX, posY + cell.offsetY
    if not self.framedCluster and cell.glow and color ~= nil and color ~= arc.inactiveColor then
        local alpha = color[4] or 1
        cell.glow:setPosition(x, y)
        cell.glow:setColor(color[1], color[2], color[3], alpha * extension.glowAlpha)
        cell.glow:render()
        local indicator = getDashboardGauge(self, indicatorId)
        -- Ring gauges carry no halo; their cell section alone shows the state.
        if indicator.haloOffsetX ~= nil and not indicator.hasRing then
            self.dashboardHalo:setPosition(posX + indicator.haloOffsetX, posY + indicator.haloOffsetY)
            self.dashboardHalo:setColor(color[1], color[2], color[3], alpha * extension.haloAlpha)
            self.dashboardHalo:render()
        end
    end
    -- Empty slots remain grey even when a fitted, healthy sensor is green.
    local tint = color == arc.inactiveColor and cell.idleColor or color or extension.lineColor
    cell.segment:setPosition(x, y)
    cell.segment:setColor(unpack(tint))
    cell.segment:render()
end

-- FS drives the bulbs from shader time. The repetition counter only
-- advances if a turn-signal sound sample exists.
function ADS_Hud:updateTurnLightPhase(vehicle)
    local state = vehicle.spec_lights.turnLightState
    self.turnLightPhaseOn = false
    if state == Lights.TURNLIGHT_LEFT or state == Lights.TURNLIGHT_RIGHT or state == Lights.TURNLIGHT_HAZARD then
        local phase = (getShaderTimeSec and getShaderTimeSec() or g_time / 1000) % 1
        self.turnLightPhaseOn = math.abs(phase - 0.5) > 0.2
    end
    return self.turnLightPhaseOn
end

-- The saved 71-84 option covers both plates. Auto still follows the vehicle year.
local function getLightStyle(vehicle)
    local style = ADS_Config.getLightSymbolIndex(vehicle.spec_AdvancedDamageSystem)
    if style == ADS_Config.DASHBOARD_INDEX.lamps then
        local year = ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle)
        if year and year >= ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR and year < ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR then
            return ADS_Config.DASHBOARD_INDEX.four
        end
    end
    return ADS_Config.resolveHudStyle(vehicle, style)
end

local function getVintageLightKey(index)
    local styles = ADS_Config.DASHBOARD_INDEX
    if index == styles.ivory then return "ivoryLights" end
    if index == styles.sector then return "sectorLights" end
    if index == styles.lamps then return "squareLights" end
    if index == styles.four then return "arrowLights" end
    if index == styles.bars or index == styles.lcd then return "rockerLights" end
    if index == styles.numeric then return "numericLights" end
    if index == styles.amber then return "amberLights" end
    if index == styles.color then return "colorLights" end
end

-- The 1995-2010 windows share the rocker layout. Each atlas column has
-- its own housing and a pair of sprites per signal.
local displayLightColumns = {numericLights = 0, amberLights = 1, colorLights = 2}

-- Keep pixel anchors separate from Overlay.offsetX/Y, which setDimension
-- recalculates in screen units when it reapplies alignment.
local function newSevenLightStrip(hud, column)
    local lights = ADS_Hud.LIGHT_SYMBOLS
    local file = hud.modDirectory .. (column and lights.displayTexture or lights.rockerTexture)
    local size = {1024, column and 1024 or 512}
    local panel = Overlay.new(file, 0, 0, 0, 0)
    local offX, onX = 316, 416
    if column then
        panel:setUVs(GuiUtils.getUVs({4 + column * 156, 8, 148, 348}, size))
        offX = 472 + column * 184
        onX = offX + 92
    else
        panel.barsUVs = GuiUtils.getUVs({4, 8, 148, 348}, size)
        panel.lcdUVs = GuiUtils.getUVs({160, 8, 148, 348}, size)
    end
    local function indicator(slot)
        local button = Overlay.new(file, 0, 0, 0, 0)
        button.isActive = lights.order[slot].isActive
        local row = 8 + (slot - 1) * 72
        button.offUVs = GuiUtils.getUVs({offX, row, 88, 64}, size)
        button.onUVs = GuiUtils.getUVs({onX, row, 88, 64}, size)
        return button
    end
    return {panel = panel, left = indicator(1), low = indicator(2), high = indicator(3),
        workFront = indicator(4), workBack = indicator(5), beacon = indicator(6), right = indicator(7)}
end

-- Each plate fits the same 48 px strip. The 1971 symbols are inside the
-- lenses, so their sprites omit the 12 px caption below the earlier glass.
local function newVintageLights(hud, key)
    local column = displayLightColumns[key]
    if key == "rockerLights" or column then return newSevenLightStrip(hud, column) end
    local lights = ADS_Hud.LIGHT_SYMBOLS
    local square = key == "squareLights"
    local arrows = square or key == "arrowLights"
    local file = hud.modDirectory .. (square and lights.squareTexture or arrows and lights.arrowTexture
        or key == "sectorLights" and lights.sectorTexture or lights.ivoryTexture)
    local size = arrows and {1024, 512} or lights.textureSize
    local panel = Overlay.new(file, 0, 0, 0, 0)
    panel:setUVs(GuiUtils.getUVs({4, 24, 200, 464}, size))
    panel.sockets = {}
    local function lens(row, y)
        local radius = ADS_Hud.SPEEDMETER_EXTENSION.outerRadius
        local x = -math.sqrt(radius * radius - y * y) - lights.shift * 0.5
        local lamp = Overlay.new(file, 0, 0, 0, 0)
        -- Exclude the solid centre of each lens, keeping the caption below.
        local half = arrows and 10 or key == "ivoryLights" and 8 or 9
        panel.sockets[#panel.sockets + 1] = {x - half, y - half, x + half, y + half}
        lamp.spriteWidth, lamp.spriteHeight = 40, arrows and 40 or 52
        lamp.adsLightX, lamp.adsLightY = x - 20, y + 20 - lamp.spriteHeight
        lamp.offUVs = GuiUtils.getUVs({224, row, 120, 3 * lamp.spriteHeight}, size)
        lamp.onUVs = GuiUtils.getUVs({368, row, 120, 3 * lamp.spriteHeight}, size)
        return lamp
    end
    if arrows then
        return {panel = panel, left = lens(4, 72), low = lens(132, 24), high = lens(260, -24), right = lens(388, -72)}
    elseif key == "sectorLights" then
        return {panel = panel, turn = lens(8, 65), low = lens(176, 6), high = lens(344, -53)}
    end
    return {panel = panel, turn = lens(16, 44), high = lens(208, -32)}
end

local function drawVintageLens(hud, lamp, lit, x, y, px, py)
    if lamp.lit ~= lit then
        lamp.lit = lit
        lamp:setUVs(lit and lamp.onUVs or lamp.offUVs)
    end
    lamp:setPosition(x + lamp.adsLightX * px, y + lamp.adsLightY * py)
    lamp:setDimension(lamp.spriteWidth * px, lamp.spriteHeight * py)
    ADS_Hud.renderDashboardLayer(lamp, false, lit and hud.starterHud and hud.starterHud.lamp)
end

-- Only inspect the loaded light groups on entry or when switching strips.
-- The active mask alone cannot distinguish absent equipment from a lamp that's off.
local function getLightEquipment(lights, kind)
    local front, back, beacon = kind == nil, kind == nil, kind == nil
    local automatic = false
    if kind == "truck" then
        local function collect(groups, states)
            if not groups then return end
            for _, group in ipairs(groups) do
                local types = states and group or group.lightTypes
                if types then
                    for _, id in ipairs(types) do
                        if id == Lights.LIGHT_TYPE_WORK_FRONT then front = true end
                        if id == Lights.LIGHT_TYPE_WORK_BACK then back = true end
                    end
                end
            end
        end
        collect(lights.lightStates, true)
        collect(lights.staticLights and lights.staticLights.defaultLights)
        collect(lights.staticLightCompounds)
        local real = lights.realLights
        collect(real and real.low and real.low.defaultLights)
        collect(real and real.high and real.high.defaultLights)
        automatic = lights.alwaysActiveBeaconLights ~= nil and #lights.alwaysActiveBeaconLights > 0
        beacon = automatic or (lights.beaconLights ~= nil and #lights.beaconLights > 0)
    end
    return front, back, beacon, automatic
end

local function layoutRockers(lamps, lights, kind)
    local front, back, beacon, automatic = getLightEquipment(lights, kind)
    lamps.beacon.automatic = automatic
    local count = 4 + (front and 1 or 0) + (back and 1 or 0) + (beacon and 1 or 0)
    local spacing = count == 7 and 30.5 or 208 / count
    local y = spacing * (count - 1) * 0.5
    local radius = ADS_Hud.SPEEDMETER_EXTENSION.outerRadius
    local sockets = {}
    lamps.panel.sockets = sockets
    local function place(button, fitted)
        button.fitted = fitted
        if not fitted then return end
        local x = -math.sqrt(radius * radius - y * y) - ADS_Hud.LIGHT_SYMBOLS.shift * 0.5
        button.spriteWidth, button.spriteHeight = count == 4 and 42 or 38, count == 4 and 33 or 30
        button.adsLightX, button.adsLightY = x - button.spriteWidth * 0.5, y - button.spriteHeight * 0.5
        -- 88 x 64 sprites have transparent gutters and rounded corners.
        local w, h = button.spriteWidth * 32 / 88, button.spriteHeight * 24 / 64
        sockets[#sockets + 1] = {x - w, y - h, x + w, y + h}
        y = y - spacing
    end
    place(lamps.left, true)
    place(lamps.low, true)
    place(lamps.high, true)
    place(lamps.workFront, front)
    place(lamps.workBack, back)
    place(lamps.beacon, beacon)
    place(lamps.right, true)
end

function ADS_Hud:drawVintageLights(vehicle, x, y, dark, key, lcd)
    local lamps = self[key]
    if not lamps then
        lamps = newVintageLights(self, key)
        self[key] = lamps
    end
    local px, py = self:scalePixelValuesToScreenVector(1, 1)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local left = x - (extension.outerRadius + ADS_Hud.LIGHT_SYMBOLS.shift) * px
    local panel = lamps.panel
    if panel.lcdUVs or displayLightColumns[key] then
        local kind = roadPanelType(vehicle.spec_AdvancedDamageSystem)
        if self.roadLightPanel ~= panel or panel.roadKind ~= kind or (kind == "truck" and self.rockerEquipment ~= vehicle.spec_lights) then
            layoutRockers(lamps, vehicle.spec_lights, kind)
            self.roadLightPanel, panel.roadKind = panel, kind
            self.rockerEquipment = kind == "truck" and vehicle.spec_lights or nil
        end
        if panel.lcdUVs and panel.lcd ~= lcd then
            panel.lcd = lcd
            panel:setUVs(lcd and panel.lcdUVs or panel.barsUVs)
        end
    end
    local bottom = y - extension.halfHeight * py
    panel:setPosition(left, bottom)
    panel:setDimension(100 * px, 2 * extension.halfHeight * py)
    local alpha = ADS_Hud.getDashboardAlpha()
    if panel.a ~= alpha then panel:setColor(nil, nil, nil, alpha) end
    -- Sockets are disjoint and ordered top to bottom. Draw each intervening
    -- band once, so the lens centres replace the fill instead of darkening it.
    if alpha == 1 then
        panel:render()
    else
        local right, top = left + panel.width, bottom + panel.height
        for _, socket in ipairs(panel.sockets) do
            local x1, x2 = x + socket[1] * px, x + socket[3] * px
            local y1, y2 = y + socket[2] * py, y + socket[4] * py
            panel:render(left, y2, right, top)
            panel:render(left, y1, x1, y2)
            panel:render(x2, y1, right, y2)
            top = y1
        end
        panel:render(left, bottom, right, top)
    end

    local state = vehicle.spec_lights.turnLightState
    local turn = not dark and self:updateTurnLightPhase(vehicle)
    local high = not dark and isLightTypeActive(vehicle, Lights.LIGHT_TYPE_HIGHBEAM)
    if lamps.turn then
        drawVintageLens(self, lamps.turn, turn, x, y, px, py)
    else
        drawVintageLens(self, lamps.left, turn and state ~= Lights.TURNLIGHT_RIGHT, x, y, px, py)
        drawVintageLens(self, lamps.right, turn and state ~= Lights.TURNLIGHT_LEFT, x, y, px, py)
    end
    if lamps.low then
        local low = not dark and not high and isLightTypeActive(vehicle, Lights.LIGHT_TYPE_DEFAULT)
        drawVintageLens(self, lamps.low, low, x, y, px, py)
    end
    drawVintageLens(self, lamps.high, high, x, y, px, py)
    if lamps.beacon then
        if lamps.workFront.fitted then
            drawVintageLens(self, lamps.workFront, not dark and lamps.workFront.isActive(vehicle), x, y, px, py)
        end
        if lamps.workBack.fitted then
            drawVintageLens(self, lamps.workBack, not dark and lamps.workBack.isActive(vehicle), x, y, px, py)
        end
        if lamps.beacon.fitted then
            local automatic = lamps.beacon.automatic and vehicle.spec_lights.lastIsActiveForLights == true
            drawVintageLens(self, lamps.beacon, not dark and (automatic or lamps.beacon.isActive(vehicle)), x, y, px, py)
        end
    end
end

function road.lights(hud, vehicle, style)
    local kind = roadPanelType(vehicle.spec_AdvancedDamageSystem)
    if not kind then return end
    local band = hud.roadLights
    if not band then
        band = {segments = {}}
        hud.roadLights = band
    end
    local equipment = vehicle.spec_lights
    if band.kind == kind and band.equipment == equipment and band.style == style then return band end
    local front, back, beacon, automatic = getLightEquipment(equipment, kind)
    local symbols = hud.lightSymbols
    local order = {symbols[1], symbols[2], symbols[3]}
    if front then order[#order + 1] = symbols[4] end
    if back then order[#order + 1] = symbols[5] end
    if beacon then order[#order + 1] = symbols[6] end
    order[#order + 1] = symbols[7]
    local layouts = ADS_Hud.BRANDED.lights
    band.brandedLayout = (front or back) and (beacon and layouts.full or layouts.work)
        or (beacon and layouts.beacon or layouts.basic)
    band.order, band.automatic = order, automatic
    band.kind, band.equipment, band.style = kind, equipment, style
    road.layoutSegments(hud, band, style, #order, false)
    return band
end

function ADS_Hud:drawLightArc(vehicle, posX, posY, dark)
    local index = getLightStyle(vehicle)
    local key = getVintageLightKey(index)
    local styles = ADS_Config.DASHBOARD_INDEX
    if key then
        self:drawVintageLights(vehicle, posX, posY, dark, key, index == styles.lcd)
        return
    end
    if dark then return end
    -- Reuse the selected era's segments, even if its dashboard is not
    -- currently drawn. A HUD scale change invalidates their dimensions.
    local band = road.lights(self, vehicle, index)
    local symbols = band and band.order or self.lightSymbols
    local branded = ADS_Hud.BRANDED.isSelected(vehicle, "lights")
    if branded then
        self:updateTurnLightPhase(vehicle)
        local style = ADS_Hud.BRANDED
        local px, py = self:scalePixelValuesToScreenVector(1, 1)
        for _, cell in ipairs(band and band.brandedLayout or style.lights.full) do
            local symbol = self.lightSymbols[cell.index]
            local lit = symbol.isActive(vehicle, self)
                or cell.index == 4 and self.lightSymbols[5].isActive(vehicle, self)
                or cell.index == 6 and band and band.automatic and vehicle.spec_lights.lastIsActiveForLights == true
            symbol.icon:setPosition(posX + (cell.x - 9) * px, posY + (cell.y - 9) * py)
            symbol.icon:setColor(unpack(lit and symbol.color or ADS_Hud.LIGHT_SYMBOLS.inactiveColor))
            ADS_Hud.renderStarterTint(symbol.icon, lit and self.starterHud and self.starterHud.lamp)
        end
        return
    end
    if band then
        self.lightArcStyle = nil
    elseif self.lightArcStyle ~= index then
        local cells = index == styles.modern and self.modernSegments or getFramedCluster(self, index == styles.matrix).segments
        for i, symbol in ipairs(self.lightSymbols) do
            local cell = cells[i]
            local height = getDashboardSeparatorY(i - 1) - getDashboardSeparatorY(i)
            symbol.segment = cell.segment
            symbol.segment:setDimension(self:scalePixelValuesToScreenVector(
                ADS_Hud.SPEEDMETER_EXTENSION.outerRadius * cell.widthScale, height))
        end
        self.lightArcStyle = index
    end
    local lights = ADS_Hud.LIGHT_SYMBOLS
    local inactive = index == styles.modern and lights.modernSegment or lights.inactiveSegment
    self:updateTurnLightPhase(vehicle)

    for i, lightSymbol in ipairs(symbols) do
        local cell = band and band.segments[i] or lightSymbol
        local isLit = lightSymbol.isActive(vehicle, self) or band and band.automatic and lightSymbol == self.lightSymbols[6]
            and vehicle.spec_lights.lastIsActiveForLights == true
        local color = lightSymbol.color
        cell.segment:setPosition(posX + cell.segmentOffsetX, posY + cell.segmentOffsetY)
        cell.segment:setColor(unpack(isLit and color or inactive))
        ADS_Hud.renderStarterTint(cell.segment, isLit and self.starterHud and self.starterHud.lamp)
        if isLit then
            self.lightHalo:setPosition(posX + cell.haloOffsetX, posY + cell.haloOffsetY)
            self.lightHalo:setColor(color[1], color[2], color[3], lights.haloAlpha)
            ADS_Hud.renderStarterTint(self.lightHalo, self.starterHud and self.starterHud.lamp)
        end
        lightSymbol.icon:setPosition(posX + cell.offsetX, posY + cell.offsetY)
        lightSymbol.icon:setColor(unpack(isLit and color or lights.inactiveColor))
        ADS_Hud.renderStarterTint(lightSymbol.icon, isLit and self.starterHud and self.starterHud.lamp)
    end
end

local function drawEmptyGauge(hud, indicator, posX, posY)
    if hud.emptySlotDot == nil or indicator.emptyDotOffsetX == nil then return end
    hud.emptySlotDot:setPosition(posX + indicator.emptyDotOffsetX, posY + indicator.emptyDotOffsetY)
    hud.emptySlotDot:setColor(unpack(ADS_Hud.DASHBOARD_ARC.emptySlotDotColor))
    hud.emptySlotDot:render()
end

local function getActiveIndicatorColor(vehicle, id, update)
    local data = vehicle.spec_AdvancedDamageSystem.activeIndicators[id]
    if data == nil then return nil end
    local start = data.switchOn(vehicle)
    if data.switchOff(vehicle) then
        if update then data.isActive = false end
    elseif data.isActive or start then
        if update then data.isActive = true end
        return data.color
    end
end

-- =====================================================================================
--                              ANALOG INSTRUMENTS
-- =====================================================================================

-- Match the coloured tracks in analogGauges.dds. Nonlinear scales give
-- normal operation more needle travel than a cold engine or a stalled bus.
local function gaugeRange(value, low, high, start, finish)
    return start + (finish - start) * math.clamp((value - low) / (high - low), 0, 1)
end

local COOLANT_CRITICAL = 110
local TRANSMISSION_CRITICAL = 110
local function transmissionPosition(spec)
    local t = spec.transmissionTemperature or 0
    local warn = ADS_Config.FACTORS.TRANSMISSION_OVERHEAT.TEMPERATURE_THRESHOLD
    if t < warn then return gaugeRange(t, 0, warn, 0, 0.70) end
    if t < TRANSMISSION_CRITICAL then return gaugeRange(t, warn, TRANSMISSION_CRITICAL, 0.70, 0.80) end
    return gaugeRange(t, TRANSMISSION_CRITICAL, 130, 0.80, 1)
end

local function coolantPosition(spec)
    local t = spec.engineTemperature or 0
    local cold = ADS_Config.FACTORS.COLD_ENGINE.TEMPERATURE_THRESHOLD
    if t < cold then return gaugeRange(t, 0, cold, 0, 0.25) end
    if t < 100 then return gaugeRange(t, cold, 100, 0.25, 0.70) end
    if t < COOLANT_CRITICAL then return gaugeRange(t, 100, COOLANT_CRITICAL, 0.70, 0.80) end
    return gaugeRange(t, COOLANT_CRITICAL, 130, 0.80, 1)
end

-- The printed 20-120 C scale enters the hydraulic red zone at 100 C.
local function vintageHydraulicPosition(_, temperature)
    return gaugeRange(temperature or 0, 20, 120, 0, 1)
end

-- Align the 1971-2005 oil scales with the cold, warning and critical bands for each circuit.
local function loaderOilPosition(_, temperature, warning)
    local t = temperature or 0
    local cold = ADS_Config.FACTORS.COLD_HYDRAULIC_OIL.TEMPERATURE_THRESHOLD
    local critical = ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.INDICATOR_CRITICAL_TEMPERATURE
    if t < cold then return gaugeRange(t, 0, cold, 0, 0.25) end
    if t < warning then return gaugeRange(t, cold, warning, 0.25, 0.70) end
    if t < critical then return gaugeRange(t, warning, critical, 0.70, 0.80) end
    return gaugeRange(t, critical, 120, 0.80, 1)
end

-- The numbered faces are linear in bar. The unnumbered tracks expand
-- the first bar to the end of their printed red band. Both scales are
-- fixed, so the same pressure reads the same at any engine speed.
local function vintageOilPressurePosition(spec)
    return gaugeRange(spec.engineOilPressureBar or 0, 0, 6, 0, 1)
end

local sprayDisplay = {scaleBar = 6}

-- The regulator's nominal 3 bar stays at the centre on both dial designs.
function sprayDisplay.pressurePosition(_, _, _, vehicle)
    local bar, switchedOn, flow = ADS_VehicleState.getSprayPressureBar(vehicle)
    return gaugeRange(bar, 0, sprayDisplay.scaleBar, 0, 1), switchedOn, flow
end

local function oilPressurePosition(spec)
    local bar = spec.engineOilPressureBar or 0
    if bar < 1 then return gaugeRange(bar, 0, 1, 0, 0.35) end
    return gaugeRange(bar, 1, 6, 0.35, 1)
end

local function voltagePosition(spec, hydraulicTemperature, hydraulicWarning, vehicle, hud)
    -- Needle travel uses 12 V equivalents. Only the printed numbers change for 24 V.
    local v = hud and not hud.segmentDisplay and hud.starterHud and hud.starterHud.volts or spec.systemVoltageV or 0
    -- Keep the normal regulator ceiling just inside the green band.
    local maxV = ADS_Config.ELECTRICAL.MAX_SYSTEM_VOLTAGE + 0.1
    if v < 12 then return gaugeRange(v, 9, 12, 0, 0.25) end
    if v < 13.5 then return gaugeRange(v, 12, 13.5, 0.25, 0.50) end
    if v <= maxV then return gaugeRange(v, 13.5, maxV, 0.50, 0.80) end
    return gaugeRange(v, maxV, 16, 0.80, 1)
end

function ADS_Hud.BRANDED.getProgress(hud, reading)
    if reading.value == nil then return nil end
    if reading.progress ~= nil then return reading.progress end
    local spec = hud.vehicle.spec_AdvancedDamageSystem
    if reading.name == "coolant" then return coolantPosition(spec) end
    if reading.name == "transmission" and not reading.caption then return transmissionPosition(spec) end
    if reading.name == "battery" then return voltagePosition(spec) end
    if reading.name == "oilPressure" then
        return oilPressurePosition(spec)
    end
end

function ADS_Hud.BRANDED.drawProfileReading(hud, reading, posX, posY, alpha, progress, fill)
    local slot = reading.indicator
    local style = hud.gaugeStyle
    local frame = math.floor(math.clamp(progress or 0, 0, 1) * (style.segments or 100) + 0.5)
    local normal = fill == ADS_Hud.BRANDED.green
    local track = ADS_Hud.BRANDED.symbol(style, hud, slot.brandTrack, style.segments and 12 or normal and frame or 0)
    local caption = reading.combined and reading.caption or reading.lossText
        or reading.name == "engine" and (hud.pedalPercent ~= 100
            or reading.suffixColor == ADS_Hud.COLOR_GAME_GREEN) and reading.maxText
    -- Keep the delivery bar and demand mark together below a second reading.
    local secondLine = style.segments and caption
    slot.trackY = secondLine and slot.captionTrackY or slot.arcY
    local left, bottom = posX + slot.arcX, posY + slot.trackY
    track:setDimension(slot.arcWidth, slot.arcHeight)
    track:setPosition(left, bottom)
    track:setColor(1, 1, 1, alpha)
    track:render()
    if (style.segments or not normal) and frame > 0 then
        local first = style.segments and 12 or 101
        local width = slot.arcWidth
        if style.cropStep then
            width = width * frame / style.segments
            if not normal then first = first + style.segments end
        end
        local mask = ADS_Hud.BRANDED.symbol(style, hud, "fillMask", first + frame)
        mask:setDimension(width, slot.arcHeight)
        mask:setPosition(left, bottom)
        if normal and style.cropStep then
            mask:setColor(1, 1, 1, alpha)
        else
            mask:setColor(readingColor(normal and style.lime or fill, alpha))
        end
        mask:render()
    end
    -- New Holland and Kubota use one white cursor. When demand is visible the fill
    -- already shows delivery, so reserve the cursor for the requested flow.
    local flow = slot.name == "hydraulicFlow" and not reading.harvest
    local showDemand = flow and reading.demand and reading.demand > 0 and not hud.dashboardStartupProgress
        and reading.maxValue and reading.maxValue > 0 and not reading.hideDemandTick
    if style.markerUV and progress ~= nil and not showDemand then
        local marker = ADS_Hud.BRANDED.symbol(style, hud, "marker", "marker")
        marker:setDimension(slot.markerWidth, slot.markerHeight)
        marker:setPosition(left + slot.arcWidth * frame / style.segments - slot.markerWidth * 0.5,
            bottom + (slot.arcHeight - slot.markerHeight) * 0.5)
        marker:setColor(1, 1, 1, alpha)
        marker:render()
    end
    if flow then
        if showDemand then
            hud:drawDashboardDemandTick(slot, posX, posY, reading.demand / reading.maxValue)
        end
        slot.icon:setPosition(posX + slot.offsetX, posY + slot.offsetY)
        slot.icon:setColor(readingColor(normal and style.icon or fill, alpha))
        slot.icon:render()
    end
    local unit = reading.fendtUnit
    local text = reading.text
    if caption and unit then text = text .. " " .. unit end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextBold(true)
    setTextColor(readingColor(reading.color, alpha))
    local size = getDashboardTextSize(slot, text, slot.brandTextSize, slot.textWidth, "brandText")
    renderText(posX + slot.textOffsetX, posY + slot.textOffsetY + (secondLine and slot.captionLift or 0), size, text)
    local label = caption or unit
    if label then
        setTextBold(false)
        setTextColor(readingColor(reading.captionColor or reading.suffixColor or ADS_Hud.BRANDED.dim, alpha))
        local small = getDashboardTextSize(slot, label, slot.brandUnitSize, slot.captionWidth, "brandCaption")
        renderText(posX + slot.captionOffsetX, posY + slot.captionOffsetY, small, label)
    end
end

function ADS_Hud.BRANDED.drawReading(hud, reading, posX, posY, alpha)
    local style = ADS_Hud.BRANDED
    local indicator = reading.indicator
    local progress = style.getProgress(hud, reading)
    local test = hud.dashboardStartupProgress
    local colors = ADS_VehiclePerformance.COLORS
    local warning = (reading.color == colors.WARNING or reading.color == colors.CRITICAL
        or reading.color == ADS_Hud.COLOR_HINT_WARNING) and reading.color or nil
    local normal = reading.fillColor == ADS_Hud.DASHBOARD_ARC.flowColors.covered
        or reading.fillColor == ADS_Hud.DASHBOARD_ARC.ringColors.normal
    local fill = test and colors.WARNING or not normal and reading.fillColor or warning or style.green
    if hud.gaugeStyle then
        ADS_Hud.BRANDED.drawProfileReading(hud, reading, posX, posY, alpha, test or progress, fill)
        return
    end
    if indicator.hasRing and progress ~= nil then
        hud:drawDashboardRing(indicator, posX, posY, progress, fill)
        if reading.demand ~= nil then hud:drawDashboardDemand(indicator, posX, posY, reading, test) end
    end
    style.drawBar(posX + indicator.johnDeereBarX, posY + indicator.johnDeereBarY,
        indicator.johnDeereBarWidth, indicator.johnDeereBarHeight, test or progress, fill)
    local x, y = posX + indicator.textOffsetX, posY + indicator.textOffsetY
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextBold(true)
    setTextColor(readingColor(reading.color, alpha))
    local size = getDashboardTextSize(indicator, reading.text, hud.indicatorValueTextSize,
        indicator.textWidth, "johnDeereText")
    renderText(x, y, size, reading.text)

    -- The combined work cell may carry a second hydraulic measurement.
    -- Keep it alongside live pedal limits and harvest loss where fitted.
    local caption = reading.combined and reading.caption
        or reading.name == "engine" and (hud.pedalPercent ~= 100
            or reading.suffixColor == ADS_Hud.COLOR_GAME_GREEN) and reading.maxText or reading.lossText
    if caption ~= nil then
        setTextBold(false)
        setTextColor(readingColor(reading.captionColor or reading.suffixColor or style.dim, alpha))
        local captionSize = getDashboardTextSize(indicator, caption, hud.indicatorCaptionTextSize,
            indicator.captionWidth, "johnDeereCaption")
        renderText(posX + indicator.captionOffsetX, posY + indicator.captionOffsetY, captionSize, caption)
    end
end

local analogAtlasSize = {1024, 512}
-- Match the sockets in analogPanels.dds and loaderAnalogPanel.dds. The chord includes clearance for
-- the two bezels and the radial divider between adjacent instruments.
local function dialLayout(radius, inset, gap)
    local orbit = ADS_Hud.SPEEDMETER_EXTENSION.gaugeRadius + inset + radius
    return {radius = radius, orbit = orbit, step = 2 * math.asin((radius + gap * 0.5) / orbit)}
end
local THREE_DIALS = dialLayout(30.6, 4, 14)
local FOUR_DIALS = dialLayout(25, 7, 9)

local function hasNumericLcd(vehicle)
    return ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR
end

local function hasInverseLcd(vehicle)
    return ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.INVERSE_LCD_FIRST_YEAR
end

local function hasColorLcd(vehicle)
    return ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.COLOR_LCD_FIRST_YEAR
end

local ivoryDay, ivoryNight = {1, 0.96, 0.84, 1}, {0.72, 0.69, 0.60, 1}
function ADS_Hud.getColorLcdTint(backlit)
    return backlit and ivoryNight or ivoryDay
end

local amberDay, amberNight = {1, 0.73, 0.20, 1}, {0.76, 0.47, 0.10, 1}
function ADS_Hud.getInverseColor(backlit)
    return backlit and amberNight or amberDay
end

-- Each instrument owns its white mask. Panel and dial styles are independent.
do
    local slots = {
        engine = 0, coolant = 1, oil = 2, transmission = 3, battery = 4,
        hydraulicTemperature = 5, hydraulicPressure = 6, sprayPressure = 7, sprayFlow = 8,
        road = 9, hourglass = 10, cruise = 11, throughput = 12
    }

    function ADS_Hud.newLcdSymbol(id, style)
        local slot = slots[id]
        local icon = Overlay.new(ADS_Hud.modDirectory .. "images/icons/hud/" .. style .. "Symbols.dds", 0, 0, 0, 0)
        icon:setUVs(GuiUtils.getUVs({slot % 4 * 64 + 2, math.floor(slot / 4) * 64 + 2, 60, 60}, {256, 256}))
        return icon
    end
end

-- The drum moves from the lamp strip to the fourth readout on the colour LCD.
-- Its presence follows the selected panel, independently of gearbox and dial.
local function harvestIndicatorCount(spec)
    local caps = spec.adsVehicleCapabilities
    local profile = caps and caps.harvestProfile
    if not profile or not ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] then return 0 end
    local year = ADS_Config.getDashboardYear(spec)
    if year < ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR or year >= ADS_Config.HUD.MATRIX_FIRST_YEAR then return 0 end
    if year >= ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR and profile.hasHarvestDrive ~= false then return 2 end
    return 1
end

function sprayDisplay.hasOilLamp(spec, year)
    local caps = spec.adsVehicleCapabilities
    return caps and caps.isSelfPropelledSprayer and year >= ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR
        and year < ADS_Config.HUD.MATRIX_FIRST_YEAR
end

local function classicGaugeCount(hud, vehicle, year)
    local spec = vehicle.spec_AdvancedDamageSystem
    year = year or ADS_Config.getDashboardYear(spec, vehicle)
    local fitted = year >= ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR and hasTransmissionSensor(vehicle, year)
    local rows = fitted and year >= ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR and 4 or 3
    local caps = spec.adsVehicleCapabilities
    if caps and caps.isSelfPropelledSprayer and year >= ADS_Config.HUD.SPRAY_GAUGE_FIRST_YEAR
        and year < ADS_Config.HUD.MATRIX_FIRST_YEAR then
        if year < ADS_Config.HUD.LCD_FIRST_YEAR then return 4, fitted, "sprayPressure" end
        local split = year >= ADS_Config.HUD.INVERSE_LCD_FIRST_YEAR
        local count = ADS_Hud.hasDashboardHydraulics(vehicle) and 5 or 4
        return split and count + 1 or count, fitted, split and "spraySplit" or "sprayLcd"
    end
    if year < ADS_Config.HUD.COLOR_LCD_FIRST_YEAR then
        -- Work oil takes the extra gauge even on manual loaders. The gearbox still owns its lamp.
        if year >= ADS_Config.HUD.SECTOR_GAUGE_FIRST_YEAR and caps and caps.usesLoaderDashboard then
            local numeric = year >= ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR
            local load = numeric and hasDashboardEngineLamp(hud, vehicle)
            if ADS_Hud.hasDashboardHydraulics(vehicle) then
                return load and 6 or 5, fitted, "hydraulicTemperature"
            end
            if numeric and not load then return rows, fitted, "noLoad" end
        end
        if year < ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR then return rows, fitted, false end
    end
    local roadKind = roadPanelType(spec, year)
    -- Load needs an ECU on every vehicle type. An EV given a classic panel
    -- keeps the resting window among its other unused combustion gauges.
    local compact = roadKind ~= "car" and not AdvancedDamageSystem.getIsElectricVehicle(vehicle)
        and not hasDashboardEngineLamp(hud, vehicle)
    if hasColorLcd(vehicle) then
        if roadKind == "car" then return 3, false, false end
        if not roadKind and caps and caps.usesLoaderDashboard then
            local load = hasDashboardEngineLamp(hud, vehicle)
            if not ADS_Hud.hasDashboardHydraulics(vehicle) then
                return load and rows + 1 or rows, fitted, not load and "noLoad" or false
            end
            -- Five fixed readings, plus independent load and gearbox sensors.
            -- Keep the gearbox lamp even when the shared oil has one thermometer.
            local separate = ADS_Consumables.getHydraulicOilKey(vehicle) == "hydraulicOil"
            local count = 5 + (load and 1 or 0) + (fitted and separate and 1 or 0)
            return count, fitted, load and "loaderColor" or "loaderCompact", nil, nil, nil, separate
        end
        local temperature, state
        if ADS_Hydraulic ~= nil then
            local value, _, _, _, _, _, status = ADS_Hydraulic.getReadings(vehicle)
            temperature, state = value, status
        end
        -- The layout can precede the first hydraulic reading on a client.
        local hasHydraulicTemperature = temperature ~= nil or ADS_Hud.hasDashboardHydraulics(vehicle)
        local throughput = harvestIndicatorCount(vehicle.spec_AdvancedDamageSystem) > 0
        local count = (throughput and 4 or rows) + (hasHydraulicTemperature and 1 or 0)
        return compact and count or count + 1, fitted, compact and "noLoad" or false, temperature, state, throughput
    end
    if compact then return rows, fitted, "noLoad" end
    return roadKind == "car" and rows or rows + 1, fitted, false
end

local function hasSegmentDisplay(vehicle)
    return ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR
end

local function hasLcdDisplay(vehicle)
    return ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle) >= ADS_Config.HUD.LCD_FIRST_YEAR
end

-- Vintage atlas rows 0/1 contain C, oil pressure (0-6 bar), 12 V and pointer.
-- Rows 2/3 substitute Fahrenheit and 24 V faces for the same needle travel.
local vintageAtlasSize = {1024, 1024}
local ivoryDial = {row = 0, sweep = 164, pivotDrop = 0, ink = {0.025, 0.020, 0.015, 1}}
local sectorDial = {row = 1, sweep = 104, pivotDrop = 14 / 256, ink = {0.88, 0.79, 0.59, 1}}
local loaderDial = {
    layout = dialLayout(20, 13, 8), atlas = {1024, 512},
    sectorTexture = "images/textures/ui/loaderSectorPanel.dds",
    lampTexture = "images/textures/ui/loaderLampPanel.dds"
}

-- Five printed faces cover 100..500 bar. The red index rotates independently
-- of the needle and stays calibrated to the original pump even as it wears.
function sectorDial.readPressure(gauge, hud, vehicle, running)
    local relief = getDashboardPump(hud, vehicle, true).relief
    if gauge.relief ~= relief then
        local tile = math.clamp(math.ceil(relief / 100), 1, 5) - 1
        gauge.relief, gauge.maxBar = relief, (tile + 1) * 100
        gauge.face:setUVs(GuiUtils.getUVs({416 + tile % 3 * 200, 8 + math.floor(tile / 3) * 200, 192, 192},
            loaderDial.atlas))
        gauge.icon:setRotation(math.rad(sectorDial.sweep * (0.5 - relief / gauge.maxBar)),
            gauge.icon.width * 0.5, gauge.icon.height * 0.5)
        gauge.position = nil
    end
    local sample = vehicle.spec_AdvancedDamageSystem.hydraulicReadings
    return running and sample and math.clamp((sample.pressure or 0) / gauge.maxBar, 0, 1) or 0
end

function sectorDial.newPressureGauge()
    local atlas = ADS_Hud.modDirectory .. loaderDial.sectorTexture
    local index = Overlay.new(atlas, 0, 0, 0, 0)
    index:setUVs(GuiUtils.getUVs({816, 208, 192, 192}, loaderDial.atlas))
    return {id = "hydraulicPressure", face = Overlay.new(atlas, 0, 0, 0, 0), icon = index,
        needle = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/vintageGauges.dds", 0, 0, 0, 0)}
end

local function newAnalogGauge(id, read, iconSize, vintage)
    local texture = ADS_Hud.modDirectory .. (vintage and "images/textures/ui/vintageGauges.dds" or "images/textures/ui/analogGauges.dds")
    local face = Overlay.new(texture, 0, 0, 0, 0)
    local needle = Overlay.new(texture, 0, 0, 0, 0)
    return {face = face, needle = needle, read = read, id = id, iconSize = iconSize,
        icon = id == "sprayPressure" and Overlay.new(ADS_Hud.modDirectory .. "images/icons/hud/sprayPressure.dds", 0, 0, 0, 0)
            or (id == "transmission" or id == "hydraulicTemperature") and newDashboardLamp(id)
            or g_overlayManager:createOverlay("ads_DashboardHud." .. id, 0, 0, 0, 0)}
end

-- A vertical strip runs 0..9..0 so the carry rolls through the same window
-- without spilling into the tachometer. Only the tenths strip is inverted.
function ADS_Hud.newCounterDrums(integer, distance, meterDigits)
    local path = ADS_Hud.modDirectory .. "images/textures/ui/serviceDrums.dds"
    local size = {256, 512}
    local drums = {path = path, wheels = {}, frame = Overlay.new(path, 0, 0, 0, 0), integer = integer}
    drums.meterDigits = meterDigits
    if not integer and not distance then
        drums.mark = Overlay.new(path, 0, 0, 0, 0)
        -- Both tiles keep the h at the same size and leave room for the shutter.
        drums.hoursUV = GuiUtils.getUVs({76, 68, 48, 64}, size)
        drums.overdueUV = GuiUtils.getUVs({128, 68, 48, 64}, size)
        drums.mark:setUVs(drums.hoursUV)
    end
    -- The narrow cruise window has matte edges. Compressing the wide
    -- register's highlight into that slot produces a bright vertical fleck.
    drums.frame:setUVs(GuiUtils.getUVs(integer and {72, 132, 72, 56} or {72, 4, 172, 56}, size))
    return drums
end

function ADS_Hud.deleteCounterDrums(drums)
    for _, wheel in ipairs(drums.wheels) do wheel.overlay:delete() end
    drums.frame:delete()
    if drums.mark then drums.mark:delete() end
end

do
local function setDrumPosition(wheel, digit)
    if wheel.digit == digit then return end
    wheel.digit = digit
    local top = 1 - (4 + digit * 44) / 512
    local bottom = top - 44 / 512
    local uv = wheel.uv
    uv[2], uv[4], uv[6], uv[8] = bottom, top, bottom, top
    wheel.overlay:setUVs(uv)
end

-- A new setpoint can arrive mid-roll while the player holds or reverses the control.
-- Start from the current shaft position, including any fractional turn through 9/0.
local function cruiseDrumPosition(drums, value, now)
    local position = drums.value
    if position == nil then
        drums.start = nil
        return value
    end
    if drums.start then
        local t = (now - drums.start) / ADS_Config.HUD.CRUISE_DRUM_ROLL_MS
        if t < 0 or t >= 1 then
            drums.start = nil
        else
            position = position + (drums.origin - position) * (1 - t) ^ 2
        end
    end
    if value ~= drums.value then
        drums.origin, drums.start = position, position ~= value and now or nil
    end
    return position
end

local function updateDrumPositions(drums, value, now)
    local position = drums.integer and cruiseDrumPosition(drums, value, now or 0) or value
    drums.value = value
    local whole = math.floor(position)
    local roll = position - whole
    -- Fractional hour ticks must not add the thousands wheel at 999.91 h.
    -- Service and cruise retain their leading wheel throughout a carry.
    local extent = drums.meterDigits and whole or math.max(value, math.ceil(position))
    if drums.extent ~= extent then
        drums.extent = extent
        drums.count = drums.meterDigits or (drums.integer and 2 or 5)
        local limit = 10 ^ drums.count
        while extent >= limit do
            drums.count = drums.count + 1
            limit = limit * 10
        end
        while #drums.wheels < drums.count do
            local u = not drums.integer and #drums.wheels == 0 and 32 / 256 or 0
            drums.wheels[#drums.wheels + 1] = {
                overlay = Overlay.new(drums.path, 0, 0, 0, 0),
                uv = {u, 0, u, 0, u + 32 / 256, 0, u + 32 / 256, 0}
            }
        end
    end
    -- Both shafts carry through 9/0 in the last part of the turn. Cache
    -- subpixel positions so slow movement does not need new UVs every frame.
    local carry = roll
    if not drums.integer then
        carry = math.max(0, 1 - (1 - roll) / ADS_Config.HUD.HOUR_DRUM_CARRY_FRACTION)
        roll = math.floor(roll * 256 + 0.5) / 256
        carry = math.floor(carry * 256 + 0.5) / 256
    end
    if drums.visibleCount ~= drums.count or drums.shown ~= whole or drums.roll ~= roll or drums.carry ~= carry then
        drums.shown, drums.roll, drums.carry = whole, roll, carry
        for i = 1, drums.count do
            local digit = whole % 10
            setDrumPosition(drums.wheels[i], digit + (i == 1 and roll or carry))
            if digit ~= 9 then carry = 0 end
            whole = math.floor(whole / 10)
        end
    end
end

-- x is the left edge, y the centre. Unrounded tenths keep the wheels at the
-- same partial turn when stopped, even after switching vehicles.
function ADS_Hud:drawCounterDrums(drums, value, now, x, y, width, height, iconWidth)
    if value ~= value or value >= math.huge then return end
    if drums.value ~= value or drums.start then
        updateDrumPositions(drums, value, now)
    end

    -- Reposition only when the vanilla anchor moves, HUD scale changes or
    -- an exceptionally long reading needs an extra wheel in the same window.
    if drums.x ~= x or drums.y ~= y or drums.width ~= width
        or drums.height ~= height or drums.visibleCount ~= drums.count or drums.iconWidth ~= iconWidth then
        drums.x, drums.y, drums.width, drums.height = x, y, width, height
        drums.iconWidth = iconWidth
        drums.visibleCount = drums.count
        local step = (width - (iconWidth or 0) - self:scalePixelToScreenWidth(2)) / drums.count
        local center = x + (width + (iconWidth or 0)) * 0.5
        local digitHeight = height * 44 / 56
        for i = 1, drums.count do
            local overlay = drums.wheels[i].overlay
            overlay:setDimension(step, digitHeight)
            overlay:setPosition(center + (drums.count * 0.5 - i) * step, y - digitHeight * 0.5)
        end
        drums.frame:setDimension(width, height)
        drums.frame:setPosition(x, y - height * 0.5)
        if drums.mark then
            local size = math.min(12, height / self:scalePixelToScreenHeight(14) * 10)
            drums.mark:setDimension(self:scalePixelValuesToScreenVector(size, size * 64 / 48))
            drums.mark:setPosition(x + width, y - drums.mark.height * 0.5)
        end
    end
    for i = 1, drums.count do ADS_Hud.renderDashboardLayer(drums.wheels[i].overlay) end
    ADS_Hud.renderDashboardLayer(drums.frame, true)
end
end

function ADS_Hud:drawServiceDrums(vehicle, centerX, centerY, now)
    local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(vehicle)
    if interval <= 0 or elapsed >= math.huge then
        if self.serviceDrums then self.serviceDrums.value = nil end
        return
    end
    local drums = self.serviceDrums or ADS_Hud.newCounterDrums()
    self.serviceDrums = drums
    local layout = ADS_Hud.SERVICE_INTERVAL_READOUT
    local x = centerX - self:scalePixelToScreenWidth(layout.width * 0.5)
    local y = serviceRegisterY(self, centerY)
    drawServiceHousing(self, getClassicDashboardIndex(self, vehicle), centerX, y)
    self:drawCounterDrums(drums, elapsed * 10, now, x, y,
        self:scalePixelValuesToScreenVector(layout.width - 10, 14))
    local overdue = elapsed > interval
    if overdue ~= drums.overdue then
        drums.overdue = overdue
        drums.mark:setUVs(overdue and drums.overdueUV or drums.hoursUV)
    end
    drums.mark:render()
end

local lcdTexture = "images/textures/ui/lcdReadings.dds"
local inverseTexture = "images/textures/ui/inverseReadings.dds"

local function newLcdFrame()
    local frame = Overlay.new(ADS_Hud.modDirectory .. inverseTexture, 0, 0, 0, 0)
    frame.dayUVs = GuiUtils.getUVs({4, 756, 152, 52}, lcdTextureSize)
    frame.nightUVs = GuiUtils.getUVs({164, 756, 152, 52}, lcdTextureSize)
    frame.inverseUVs = GuiUtils.getUVs({324, 756, 152, 52}, lcdTextureSize)
    return frame
end

-- Service and speedometer windows share seven-segment glyphs. A supplied
-- frame includes its own glass and trim, fitted to the register width,
-- and uses the service mask's white edges for clean tinted segments.
function ADS_Hud.newLcdCounter(integer, inverse, glyphTexture, frame, distance)
    local path = ADS_Hud.modDirectory .. (glyphTexture or frame and serviceTexture or inverse and inverseTexture or lcdTexture)
    local lcd = {frame = frame or newLcdFrame(), path = path, inverse = inverse, digits = {}, digitUVs = {}}
    for i = 0, 9 do
        lcd.digitUVs[i] = GuiUtils.getUVs({2 + 32 * i, 820, 26, 42}, lcdTextureSize)
    end
    if not integer then
        lcd.dot = Overlay.new(path, 0, 0, 0, 0)
        lcd.dot:setUVs(GuiUtils.getUVs({324, 822, 6, 6}, lcdTextureSize))
        if not distance then
            lcd.hours = Overlay.new(path, 0, 0, 0, 0)
            lcd.hours:setUVs(GuiUtils.getUVs({340, 824, 24, 32}, lcdTextureSize))
        end
    end
    return lcd
end

function ADS_Hud.deleteLcdCounter(lcd)
    for _, digit in ipairs(lcd.digits) do digit:delete() end
    lcd.frame:delete()
    if lcd.dot then lcd.dot:delete() end
    if lcd.hours then lcd.hours:delete() end
    if lcd.track then lcd.track:delete() end
    if lcd.mark then lcd.mark:delete() end
end

function ADS_Hud.updateLcdCounter(lcd, value, backlit, tint)
    local inverse = lcd.inverse
    if lcd.backlit ~= backlit then
        if lcd.frame.dayUVs then
            lcd.frame:setUVs(inverse and lcd.frame.inverseUVs or backlit and lcd.frame.nightUVs or lcd.frame.dayUVs)
        end
        if inverse then
            tint = tint or ADS_Hud.getInverseColor(backlit)
            lcd.tint = tint
            if lcd.dot then lcd.dot:setColor(unpack(tint)) end
            if lcd.hours then lcd.hours:setColor(unpack(tint)) end
            if lcd.track then lcd.track:setColor(unpack(tint)) end
            if lcd.mark then lcd.mark:setColor(unpack(tint)) end
            for _, digit in ipairs(lcd.digits) do digit:setColor(unpack(tint)) end
        end
        lcd.backlit = backlit
    end
    local relayout = false
    if lcd.value ~= value then
        lcd.value = value
        local count = 0
        repeat
            count = count + 1
            if not lcd.digits[count] then
                lcd.digits[count] = Overlay.new(lcd.path, 0, 0, 0, 0)
                if inverse then lcd.digits[count]:setColor(unpack(lcd.tint)) end
            end
            lcd.digits[count]:setUVs(lcd.digitUVs[value % 10])
            value = math.floor(value / 10)
        until count >= 2 and value == 0
        relayout = count ~= lcd.count
        lcd.count = count
    end
    return relayout
end

local function newServiceLcd(inverse)
    -- The lower atlas holds white masks in the standard LCD slots. A white
    -- colour bleed keeps the amber segments clean when sampled at HUD size.
    local lcd = ADS_Hud.newLcdCounter(false, inverse, inverse and serviceTexture)
    lcd.track = Overlay.new(lcd.path, 0, 0, 0, 0)
    lcd.trackUVs = {}
    lcd.mark = Overlay.new(ADS_Hud.modDirectory .. "images/textures/ui/serviceDrums.dds", 0, 0, 0, 0)
    for i = 0, 10 do
        lcd.trackUVs[i] = GuiUtils.getUVs({inverse and 344 or 4, 876 + 12 * i, 158, 6}, lcdTextureSize)
    end
    -- Fixed LCD legend, like the SERVICE label in the later status window.
    lcd.mark:setUVs(GuiUtils.getUVs({68, 204, 184, 20}, {256, 512}))
    if not inverse then lcd.mark:setColor(0.08, 0.09, 0.05, 1) end
    return lcd
end

-- Keep the counter at the drum anchor. Only changed readings select new
-- glyphs. Reflow on a move, scale, digit count or legend change only.
function ADS_Hud:drawServiceLcd(vehicle, centerX, centerY, backlit, lostPower, inverse, check)
    local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(vehicle)
    if interval <= 0 or elapsed >= math.huge then return end
    local key = inverse and "inverseServiceLcd" or "serviceLcd"
    local lcd = self[key] or newServiceLcd(inverse)
    self[key] = lcd
    local test = inverse and check
    local showService = test or elapsed > interval
    local value = test and 88888 or math.max(0, math.floor(elapsed * 10 + 0.5))
    local width, height = self:scalePixelValuesToScreenVector(52, 17)
    local y = serviceRegisterY(self, centerY)
    local countChanged = ADS_Hud.updateLcdCounter(lcd, value, backlit)
    if countChanged or lcd.showService ~= showService or lcd.x ~= centerX or lcd.y ~= y or lcd.width ~= width or lcd.height ~= height then
        lcd.showService = showService
        lcd.x, lcd.y, lcd.width, lcd.height = centerX, y, width, height
        local function place(part, x, dy, w, h)
            part:setPosition(centerX + self:scalePixelToScreenWidth(x), y + self:scalePixelToScreenHeight(dy))
            part:setDimension(self:scalePixelValuesToScreenVector(w, h))
        end
        place(lcd.frame, -26, -8.5, 52, 17)
        place(lcd.track, -23, -6.5, 46, 1.5)
        place(lcd.mark, -23, -7, 46, 5)
        local step = math.min(8.5, 36 / lcd.count)
        local tenths = (lcd.count * step + 3 + 8) * 0.5 - 8 - step
        local digitHeight = showService and 8 or 11
        for i = 1, lcd.count do
            place(lcd.digits[i], tenths - (i - 1) * step - (i > 1 and 3 or 0), 6.6 - digitHeight, step * 0.94, digitHeight)
        end
        place(lcd.dot, tenths - 2.7, showService and -1.2 or -3.5, 1.7, 1.7)
        place(lcd.hours, tenths + step + 1, showService and -1 or -4, 6, showService and 6.6 or 8)
    end
    drawServiceHousing(self, getClassicDashboardIndex(self, vehicle), centerX, y)
    ADS_Hud.renderDashboardLayer(lcd.frame, true, self.starterHud and self.starterHud.backlight)
    if lostPower then return end
    if showService then
        lcd.mark:render()
    else
        local bars = math.clamp(math.floor(elapsed / interval * 10), 0, 10)
        if lcd.bars ~= bars then
            lcd.track:setUVs(lcd.trackUVs[bars])
            lcd.bars = bars
        end
        lcd.track:render()
    end
    for i = 1, lcd.count do lcd.digits[i]:render() end
    lcd.dot:render()
    lcd.hours:render()
end

function ADS_Hud:releaseDashboardInstruments()
    self.dashboardFrame = nil
    for _, profile in pairs(ADS_Hud.BRANDED.profiles) do
        local symbols = self[profile.symbolsKey]
        if symbols then
            ADS_Hud.BRANDED.restore(symbols)
            for _, icon in pairs(symbols) do icon:delete() end
            self[profile.symbolsKey] = nil
        end
        for _, key in ipairs({profile.panelKey, profile.lightsKey, profile.logoKey, profile.emblemKey}) do
            if self[key] then self[key]:delete() end
            self[key] = nil
        end
    end
    for _, key in ipairs({"johnDeereInstrumentPanel", "johnDeereLightsPanel", "johnDeereShield"}) do
        if self[key] then self[key]:delete() end
        self[key] = nil
    end
    if self.matrixSymbols then
        matrixSymbols.restore(self)
        for _, icon in pairs(self.matrixSymbols) do icon:delete() end
        self.matrixSymbols = nil
    end
    for _, indicator in pairs(self.hydraulicIndicators or {}) do
        if indicator.ring then
            indicator.ring:delete()
            indicator.ringFill:delete()
            indicator.ring, indicator.ringFill, indicator.ringFrame = nil, nil, nil
        end
    end
    if self.workRing then
        self.workRing.ring:delete()
        self.workRing.ringFill:delete()
        self.workRing = nil
    end
    if self.harvestIcons then
        for _, icon in pairs(self.harvestIcons) do icon:delete() end
        self.harvestIcons = nil
    end
    if self.sprayIcons then
        for _, icon in pairs(self.sprayIcons) do icon:delete() end
        self.sprayIcons = nil
    end
    if self.lightSymbols then
        -- The segments belong to the clusters, not to the seven icons.
        for _, symbol in ipairs(self.lightSymbols) do symbol.icon:delete() end
        self.lightExtensionPanel:delete()
        self.lightHalo:delete()
        self.lightSymbols, self.lightExtensionPanel, self.lightHalo, self.lightArcStyle = nil, nil, nil, nil
    end
    if self.modernSegments then
        for _, cell in ipairs(self.modernSegments) do
            cell.segment:delete()
            if cell.glow then cell.glow:delete() end
        end
        if self.dashboardHalo then self.dashboardHalo:delete() end
        self.modernSegments, self.dashboardSegments, self.dashboardHalo = nil, nil, nil
    end
    self.rockerEquipment, self.roadLightPanel, self.activeRoadGauges = nil, nil, nil
    for _, key in ipairs({"roadGauges", "fieldGauges", "roadLights"}) do
        local band = self[key]
        if band then
            for _, cell in ipairs(band.segments) do
                cell.segment:delete()
                if cell.glow then cell.glow:delete() end
                if cell.spareGlow then cell.spareGlow:delete() end
            end
            if band.panel then band.panel:delete() end
            self[key] = nil
        end
    end
    for _, key in ipairs({"ivoryLights", "sectorLights", "squareLights", "arrowLights", "rockerLights",
            "numericLights", "amberLights", "colorLights"}) do
        local lamps = self[key]
        if lamps then
            for _, overlay in pairs(lamps) do overlay:delete() end
            self[key] = nil
        end
    end
    if self.modernStatus then
        self.modernStatus.panel:delete()
        self.modernStatus.border:delete()
        self.modernStatus = nil
    end
    if self.oilPressureIndicator then
        self.oilPressureIndicator.icon:delete()
        self.oilPressureIndicator = nil
    end
    if self.serviceHousing then
        self.serviceHousing:delete()
        self.serviceHousing = nil
    end
    if ADS_SpeedMeter then ADS_SpeedMeter.release(self) end
    if self.digitalPanel then
        self.digitalPanel:delete()
        self.digitalPanel = nil
    end
    if self.sprayLcd then
        local window = self.sprayLcd
        if window.lcdIcon then window.lcdIcon:delete() end
        if window.numericIcon then window.numericIcon:delete() end
        window.lcdBar:delete()
        for _, digit in ipairs(window.flow.digits) do digit:delete() end
        for _, digit in ipairs(window.pressure.digits) do digit:delete() end
        window.pressure.point:delete()
        self.sprayLcd = nil
    end
    if self.earlyDigitalPanel then
        self.earlyDigitalPanel:delete()
        self.earlyDigitalPanel = nil
    end
    for _, key in ipairs({"carNumericPanel", "carInversePanel", "carColorPanel", "loaderNumericPanel", "loaderInversePanel", "loaderColorPanel",
        "loaderSectorPanel", "loaderLampPanel", "loaderBarsPanel", "loaderLcdPanel", "sprayLcdPanel"}) do
        if self[key] then
            self[key]:delete()
            self[key] = nil
        end
    end
    if self.analogPanel then
        self.analogPanel:delete()
        self.analogPanel = nil
    end
    if self.loaderAnalogPanel then
        self.loaderAnalogPanel:delete()
        self.loaderAnalogPanel = nil
    end
    if self.matrixLines then
        for _, line in pairs(self.matrixLines) do
            for i = 1, #line do line[i]:delete() end
        end
        self.matrixLines = nil
    end
    self.framedCluster, self.matrixDisplay, self.framedDigital = nil, nil, nil
    for _, key in ipairs({"matrixCluster", "digitalCluster"}) do
        local cluster = self[key]
        if cluster then
            for _, cell in ipairs(cluster.segments) do cell.segment:delete() end
            if cluster.panel then cluster.panel:delete() end
            cluster.status:delete()
            cluster.statusLamp:delete()
            cluster.border:delete()
            self[key] = nil
        end
    end
    if self.fuelLcd then
        self.fuelLcd:delete()
        self.fuelLcd = nil
    end
    self.activeGaugeLegends = nil
    for _, key in ipairs({"barsLegends", "lcdLegends", "numericLegends"}) do
        for _, legend in pairs(self[key] or {}) do legend:delete() end
        self[key] = nil
    end
    for _, key in ipairs({"numericInstruments", "carNumericInstruments", "inverseInstruments", "colorInstruments"}) do
        for _, gauge in pairs(self[key] or {}) do
            gauge.icon:delete()
            gauge.lcdBar:delete()
            if gauge.digits then
                for _, digit in ipairs(gauge.digits) do digit:delete() end
                gauge.suffix:delete()
                if gauge.point then gauge.point:delete() end
                if gauge.minus then gauge.minus:delete() end
            end
        end
        self[key], self.analogGauges = nil, nil
    end
    for _, key in ipairs({"serviceLcd", "inverseServiceLcd"}) do
        local lcd = self[key]
        if lcd then
            ADS_Hud.deleteLcdCounter(lcd)
            self[key] = nil
        end
    end
    if self.airRestrictionIcon then
        self.airRestrictionIcon:delete()
        self.airRestrictionIcon = nil
    end
    if self.analogLamps then
        for _, icon in pairs(self.analogLamps) do icon:delete() end
        self.analogLamps = nil
    end
    if self.serviceDrums then
        ADS_Hud.deleteCounterDrums(self.serviceDrums)
        self.serviceDrums = nil
    end
    for _, key in ipairs({"classicInstruments", "vintageInstruments"}) do
        if self[key] then
            for _, gauge in pairs(self[key]) do
                gauge.face:delete()
                gauge.needle:delete()
                gauge.icon:delete()
                if gauge.lcdBar then gauge.lcdBar:delete() end
                if gauge.bar then gauge.bar:delete() end
            end
            self[key] = nil
        end
    end
    self.analogGauges, self.analogTime, self.vintageDial = nil, nil, nil
end

-- Icon, window and optional caption centres relative to the speedometer,
-- following the recesses in earlyDigitalPanels.dds and loaderBarsPanel.dds.
local segmentCenters = {
    [3] = {{-130.8, -139}, {-151, -151}, {-134.5, -122}},
    [4] = {{-127, -132, -121}, {-149, -151.5, -145.5}, {-150, -148.5, -151}, {-129, -115, -138}},
    [5] = {{-125, -131}, {-144, -148.5}, {-152, -152}, {-146, -142}, {-129, -117}}
}

-- Columns follow instrument identity even on three-gauge layouts. The printed
-- ranges share the scale breakpoints above and stay visible with the key off.
local barColumns = {coolant = 0, hydraulicTemperature = 0, oil = 1, sprayPressure = 1, transmission = 2, battery = 3}
local segmentBarWidth = 43
local function layoutSegmentGauge(hud, gauge, i, count)
    if gauge.bar == nil then
        -- The pump's printed scale shares the five-window plate's atlas.
        local pressure = gauge.id == "hydraulicPressure"
        local texture = pressure and "loaderBarsPanel.dds" or "dashboardBars.dds"
        gauge.bar = Overlay.new(hud.modDirectory .. "images/textures/ui/" .. texture, 0, 0, 0, 0)
        gauge.barUVs = {}
        local u = pressure and 386 or barColumns[gauge.id] * 64 + 2
        local atlas = {pressure and 512 or 256, 512}
        for frame = 0, 21 do
            -- The range stripe occupies its own four-pixel BC7 block row.
            gauge.barUVs[frame] = GuiUtils.getUVs({u, frame * 20, 60, 20}, atlas)
        end
    end
    local centers = segmentCenters[count][i]
    local mid = (getDashboardSeparatorY(i - 1, count) + getDashboardSeparatorY(i, count)) * 0.5
    local size = gauge.id == "oil" and 28 or 23
    local iconCenter, barCenter = centers[1], centers[2]
    local iconY, barY = mid + 7, mid - 18
    if count == 3 then
        -- Align the symbol between the printed caption and the lowered recess.
        size = gauge.id == "oil" and 28 or 22
        iconY, barY = mid + 3.8, mid - 22
    elseif count == 4 then
        size = gauge.id == "oil" and 24 or 18
        iconY = mid + (gauge.id == "oil" and 4.5 or 3.65)
        hud.barsLegends = hud.barsLegends or {}
        hud.activeGaugeLegends = hud.barsLegends
        local legend = hud.barsLegends[gauge.id]
        if not legend then
            -- TEMP, OIL, TRANS, VOLTS and the alternate third caption SPRAY.
            local row = gauge.id == "sprayPressure" and 4 or i - 1
            legend = Overlay.new(hud.modDirectory .. "images/textures/ui/barsLegends.dds", 0, 0, 0, 0)
            legend:setUVs(GuiUtils.getUVs({28, 4 + row * 48, 200, 40}, {256, 256}))
            hud.barsLegends[gauge.id] = legend
        end
        legend:setDimension(hud:scalePixelValuesToScreenVector(40, 8))
        legend.adsX, legend.adsY = hud:scalePixelValuesToScreenVector(centers[3] - 20, mid + 15.5 - 4)
    elseif count == 5 then
        size = gauge.id == "hydraulicPressure" and 26 or gauge.id == "oil" and 25 or 18
        iconY, barY = mid + 7.25, mid - 14
    end
    gauge.iconX, gauge.iconY = hud:scalePixelValuesToScreenVector(iconCenter - size / 2, iconY - size / 2)
    gauge.icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
    gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(barCenter - segmentBarWidth * 0.5, barY)
    gauge.bar:setDimension(hud:scalePixelValuesToScreenVector(segmentBarWidth, 10))
end

local function layoutLcdGauge(hud, gauge, i, count, sprayer)
    if gauge.lcdBar == nil then
        local pressure = gauge.id == "hydraulicPressure"
        local texture = pressure and "images/textures/ui/loaderLcdPanel.dds" or lcdTexture
        gauge.lcdBar = Overlay.new(hud.modDirectory .. texture, 0, 0, 0, 0)
        gauge.lcdUVs = {}
        local u = pressure and 772 or barColumns[gauge.id] * 128 + 4
        local atlas = pressure and loaderDial.atlas or lcdTextureSize
        for frame = 0, 21 do
            -- Only the pump strip has its backlit frames in the next column.
            local backlit = pressure and frame >= 11
            local x, row = backlit and u + 128 or u, backlit and frame - 11 or frame
            gauge.lcdUVs[frame] = GuiUtils.getUVs({x, row * 34 + 2, 120, 30}, atlas)
        end
    end
    local mid = (getDashboardSeparatorY(i - 1, count) + getDashboardSeparatorY(i, count)) * 0.5
    local size = gauge.id == "oil" and 28 or 23
    -- The three-window recesses sit eight atlas texels higher to clear the dividers.
    local lift = count == 3 and 3.625 or 0
    local iconY, barY = mid + 9 + lift, mid - 12 + lift
    -- Stagger the windows along the curve, especially at the top and bottom.
    local iconX = 4 - math.sqrt(155 ^ 2 - (mid + 5) ^ 2)
    local barX = 4 - math.sqrt(155 ^ 2 - (mid - 7) ^ 2)
    if sprayer or count == 5 then
        size = gauge.id == "oil" and 24 or gauge.id == "hydraulicPressure" and 26 or sprayer and 20 or 19
        iconX, iconY = -math.sqrt(152 ^ 2 - (mid + 8.5) ^ 2), mid + (sprayer and 9.4 or 10.1)
        barX, barY = -math.sqrt(152 ^ 2 - (mid - 7) ^ 2), mid - 9
    end
    gauge.iconX, gauge.iconY = hud:scalePixelValuesToScreenVector(iconX - size / 2, iconY - size / 2)
    gauge.icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
    gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(barX - 27, barY - 7)
    gauge.lcdBar:setDimension(hud:scalePixelValuesToScreenVector(54, 14))

    -- The combined sprayer window has its own layout and no standalone symbol.
    if count > 4 then return end
    hud.lcdLegends = hud.lcdLegends or {}
    hud.activeGaugeLegends = hud.lcdLegends
    local legend = hud.lcdLegends[gauge.id]
    if not legend then
        legend = Overlay.new(hud.modDirectory .. "images/textures/ui/lcdLegends.dds", 0, 0, 0, 0)
        local ink = ADS_Hud.DASHBOARD_ARC.printedLegendColor
        legend:setColor(ink[1], ink[2], ink[3], ADS_Hud.getDashboardAlpha())
        hud.lcdLegends[gauge.id] = legend
    end
    -- TEMP, OIL, VOLTS follow the three fixed windows. The wider oil can
    -- needs shorter rules between the letters and the symbol on four rows.
    local row = count == 3 and i - 1 or gauge.id == "oil" and 4 or 3
    local cx, cy = iconX, iconY
    if count == 3 then
        cx, cy = barX, barY - 15.5
        if gauge.id == "battery" then cx = cx + 3 end
    elseif i == 1 then
        cx, cy = cx - 1, cy - 1.3
    end
    legend:setUVs(GuiUtils.getUVs({11, 6 + row * 48, 234, 36}, {256, 256}))
    legend:setDimension(hud:scalePixelValuesToScreenVector(52, 8))
    legend.adsX, legend.adsY = hud:scalePixelValuesToScreenVector(cx - 26, cy - 4)
end

-- Since 1995 each window has a symbol and a ten-cell strip. The 2006 colour
-- LCD adds a numerical oil pressure field alongside its separate warning lamp.
local numericTexture = "images/textures/ui/numericReadings.dds"
local numericUnits = {percent = 0, C = 1, F = 2, V = 3, bar = 6, psi = 7}
local numericDigits, numericSuffixes = {}, {}

local function loadPosition(spec)
    return math.clamp(spec.dynamicMotorLoad or 0, 0, 1)
end

local function hydraulicTemperaturePosition(_, temperature)
    return gaugeRange(temperature or 0, 0, ADS_Config.FACTORS.HYDRAULIC_OVERHEAT.INDICATOR_CRITICAL_TEMPERATURE, 0, 1)
end

local function loaderPressurePosition(spec, _, _, vehicle, hud)
    local pressure = spec.hydraulicReadings and spec.hydraulicReadings.pressure
    if not pressure then return 0 end
    local pump = getDashboardPump(hud, vehicle)
    return pump and pump.relief > 0 and math.clamp(pressure / pump.relief, 0, 1) or 0
end

function loaderDial.newPressureGauge(roundDials)
    local atlas = ADS_Hud.modDirectory .. loaderDial.lampTexture
    local dials = ADS_Hud.modDirectory .. "images/textures/ui/analogGauges.dds"
    local face = Overlay.new(roundDials and dials or atlas, 0, 0, 0, 0)
    local icon = Overlay.new(atlas, 0, 0, 0, 0)
    local needle = Overlay.new(dials, 0, 0, 0, 0)
    if not roundDials then face:setUVs(GuiUtils.getUVs({768, 8, 256, 256}, loaderDial.atlas)) end
    icon:setUVs(GuiUtils.getUVs({832, 320, 128, 128}, loaderDial.atlas))
    return {id = "hydraulicPressure", face = face, icon = icon, iconSize = 29, needle = needle,
        read = loaderPressurePosition}
end

local function colorOilPressurePosition(spec)
    local bar = spec.engineOilPressureSampled and spec.engineOilPressureBar or 0
    return gaugeRange(bar, 0, ADS_Config.CONSUMABLES.MOTOR_OIL_PRESSURE.RELIEF_BAR, 0, 1)
end

local function harvestEfficiency(spec)
    local state = spec.harvestState
    if not state or (state.throughputTph or 0) <= 0 then return 0 end
    return state.harvestEfficiency or 0
end

local function newCombineOverlay(x, y, w, h)
    local overlay = Overlay.new(ADS_Hud.modDirectory .. "images/icons/hud/combineReadings.dds", 0, 0, 0, 0)
    overlay:setUVs(GuiUtils.getUVs({x, y, w, h}, {256, 128}))
    return overlay
end

-- Each atlas pairs two housings with one symbol at the same UV positions.
local function newCompactLampOverlay(x, y, w, h, drive)
    local path = drive and "images/icons/hud/harvestDriveLamps.dds" or "images/icons/hud/threshingLamps.dds"
    local overlay = Overlay.new(ADS_Hud.modDirectory .. path, 0, 0, 0, 0)
    overlay:setUVs(GuiUtils.getUVs({x, y, w, h}, {512, 128}))
    return overlay
end

local function prepareNumericDigits()
    if numericDigits[0] == nil then
        for i = 0, 9 do
            numericDigits[i] = GuiUtils.getUVs({2 + 32 * i, 820, 26, 42}, lcdTextureSize)
        end
        numericSuffixes.lpm = GuiUtils.getUVs({136, 8, 112, 48}, {256, 128})
        numericSuffixes.gpm = GuiUtils.getUVs({136, 72, 112, 48}, {256, 128})
        for unit, index in pairs(numericUnits) do
            numericSuffixes[unit] = GuiUtils.getUVs({index * 52, 977, 52, 40}, lcdTextureSize)
        end
    end
end

-- The two LCDs share the same nozzle and digits. Legends are printed in
-- the glass, with eleven pressure frames per lighting state on the first LCD.
local sprayTexture = "images/textures/ui/sprayerLcd.dds"
local function layoutSprayLcd(hud, numeric, count)
    local gauge = hud.sprayLcd
    if not gauge then
        prepareNumericDigits()
        local path = hud.modDirectory .. lcdTexture
        gauge = {id = "sprayPressure", read = sprayDisplay.pressurePosition, lcdUVs = {},
            lcdBar = Overlay.new(hud.modDirectory .. sprayTexture, 0, 0, 0, 0),
            flow = {digits = {}}, pressure = {digits = {}, point = Overlay.new(path, 0, 0, 0, 0)}}
        gauge.pressure.point:setUVs(GuiUtils.getUVs({324, 822, 6, 6}, lcdTextureSize))
        for i = 1, 4 do
            gauge.flow.digits[i] = Overlay.new(path, 0, 0, 0, 0)
            if i <= 2 then gauge.pressure.digits[i] = Overlay.new(path, 0, 0, 0, 0) end
        end
        for i = 0, 23 do
            gauge.lcdUVs[i] = GuiUtils.getUVs({642 + i % 3 * 128, 2 + math.floor(i / 3) * 64, 124, 60}, {1024, 512})
        end
        hud.sprayLcd = gauge
    end
    -- The 1990 and 1995 panels reuse the combined window, but not its nozzle.
    if numeric then
        gauge.numericIcon = gauge.numericIcon or ADS_Hud.newLcdSymbol("sprayPressure", "numeric")
        gauge.icon = gauge.numericIcon
    else
        gauge.lcdIcon = gauge.lcdIcon or sprayDisplay.newIcon(hud, "sprayPressure")
        gauge.icon = gauge.lcdIcon
    end
    local mid = (getDashboardSeparatorY(2, count) + getDashboardSeparatorY(3, count)) * 0.5
    local cx = -math.sqrt(152 ^ 2 - mid ^ 2)
    local w, h = numeric and 56 or 54, numeric and 26.13 or 26.5
    gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(cx - w / 2, mid - h / 2)
    gauge.lcdBar:setDimension(hud:scalePixelValuesToScreenVector(w, h))
    gauge.iconX, gauge.iconY = hud:scalePixelValuesToScreenVector(cx - (numeric and 25.25 or 23.95), mid - (numeric and 6.7 or 3.05))
    local size = numeric and 13.4 or 13
    gauge.icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
    local flow, pressure = gauge.flow, gauge.pressure
    flow.digitX, flow.digitY = hud:scalePixelValuesToScreenVector(cx + (numeric and -0.05 or 2.64), mid - (numeric and 9.85 or 1.4))
    flow.step = hud:scalePixelToScreenWidth(numeric and 5.55 or 6.32)
    flow.regularWidth = hud:scalePixelToScreenWidth(numeric and 5.3 or 6)
    flow.narrowWidth = hud:scalePixelToScreenWidth(numeric and 3.95 or 4.5)
    flow.narrowOffset = hud:scalePixelToScreenWidth(numeric and 1.8 or 2.4)
    flow.narrow = false
    for _, digit in ipairs(flow.digits) do
        digit:setDimension(flow.regularWidth, hud:scalePixelToScreenHeight(numeric and 8.8 or 10))
    end
    if numeric then
        pressure.digitX, pressure.digitY = hud:scalePixelValuesToScreenVector(cx - 1.24, mid + 0.68)
        pressure.pointOffset = hud:scalePixelToScreenWidth(1.61)
        pressure.decimalStep = hud:scalePixelToScreenWidth(7.3)
        pressure.step = pressure.decimalStep
        pressure.point:setDimension(hud:scalePixelValuesToScreenVector(1.5, 1.5))
        for _, digit in ipairs(pressure.digits) do digit:setDimension(hud:scalePixelValuesToScreenVector(5.48, 9.14)) end
    end
    gauge.numericPressure = numeric
    return gauge
end

function sprayDisplay.newIcon(hud, id)
    local icon = Overlay.new(hud.modDirectory .. "images/icons/hud/" .. id .. ".dds", 0, 0, 0, 0)
    if id == "sprayFlow" then icon:setUVs(GuiUtils.getUVs({0, 0, 128, 128}, {256, 128})) end
    return icon
end

local function newNumericGauge(hud, id, column, read, inverse, colorLcd, tall)
    local path = hud.modDirectory .. (colorLcd and "images/textures/ui/colorReadings.dds"
        or inverse and inverseTexture or numericTexture)
    local digitPath = inverse and path or hud.modDirectory .. lcdTexture
    local barPath = tall and hud.modDirectory .. "images/textures/ui/carNumericReadings.dds" or path
    local gauge = {id = id, read = read, colorLcd = colorLcd, lcdBar = Overlay.new(barPath, 0, 0, 0, 0), lcdUVs = {}}
    gauge.icon = ADS_Hud.newLcdSymbol(id, colorLcd and "color" or inverse and "amber" or "numeric")
    for frame = 0, colorLcd and 32 or 21 do
        local rect
        if tall then
            -- Five frames per row. The three banks retain their original BC7 block alignment.
            local slot = (id == "battery" and 2 or column) * 22 + frame
            rect = {slot % 5 * 100 + (column * 102 + 2) % 4, math.floor(slot / 5) * 72 + 2, 98, 70}
        else
            rect = colorLcd and {column * 102 + 2, frame * 22 + 2, 98, 18}
                or inverse and {column * 102 + 2, frame * 28 + 4, 98, 18}
                or {column * 102 + 2, frame * 44 + 2, 98, 42}
        end
        gauge.lcdUVs[frame] = GuiUtils.getUVs(rect, lcdTextureSize)
    end
    if id == "oil" and not inverse then return gauge end
    prepareNumericDigits()
    gauge.digits = {}
    for i = 1, (id == "throughput" or id == "hydraulicPressure" or id == "sprayFlow") and 4 or 3 do
        gauge.digits[i] = Overlay.new(digitPath, 0, 0, 0, 0)
    end
    -- Only the colour atlas contains the bar and psi legends. Tint them with the digits.
    local pressureUnit = id == "oil" or id == "hydraulicPressure" or id == "sprayPressure"
    local suffixPath = pressureUnit and hud.modDirectory .. "images/textures/ui/colorReadings.dds"
        or id == "sprayFlow" and hud.modDirectory .. "images/icons/hud/sprayFlow.dds" or path
    gauge.suffix = id == "throughput" and newCombineOverlay(192, 8, 52, 40) or Overlay.new(suffixPath, 0, 0, 0, 0)
    if id == "battery" or id == "oil" or id == "throughput" or id == "sprayPressure" then
        gauge.point = Overlay.new(digitPath, 0, 0, 0, 0)
        gauge.point:setUVs(GuiUtils.getUVs({324, 822, 6, 6}, lcdTextureSize))
    end
    if id ~= "engine" and id ~= "throughput" and id ~= "sprayPressure" and id ~= "sprayFlow" then
        gauge.minus = Overlay.new(path, 0, 0, 0, 0)
        gauge.minus:setUVs(GuiUtils.getUVs({219, 994, 19, 5}, lcdTextureSize))
    end
    return gauge
end

local function layoutNumericGauges(hud, count, inverse, colorLcd, transmission)
    local tall = not inverse and count == 3
    local key = colorLcd and "colorInstruments" or inverse and "inverseInstruments"
        or tall and "carNumericInstruments" or "numericInstruments"
    if hud[key] == nil then
        hud[key] = {
            coolant = newNumericGauge(hud, "coolant", barColumns.coolant, coolantPosition, inverse, colorLcd, tall),
            battery = newNumericGauge(hud, "battery", barColumns.battery, voltagePosition, inverse, colorLcd, tall)
        }
    end
    local set = hud[key]
    local loader = hud.displayExtraGauge == "hydraulicTemperature"
    local colorLoader = hud.displayExtraGauge == "loaderColor" or hud.displayExtraGauge == "loaderCompact"
    local compact = hud.displayExtraGauge == "noLoad" or hud.displayExtraGauge == "loaderCompact" or (loader and count == 5)
    if count > 3 and not compact and not hud.displaySprayOil and not set.engine then
        set.engine = newNumericGauge(hud, "engine", 4, loadPosition, inverse, colorLcd)
    end
    local split = hud.displayExtraGauge == "spraySplit"
    if split then
        set.sprayPressure = set.sprayPressure or newNumericGauge(hud, "sprayPressure", 4, sprayDisplay.pressurePosition, true, colorLcd)
        -- The preceding pressure gauge supplies both readings from the same work-area sample.
        set.sprayFlow = set.sprayFlow or newNumericGauge(hud, "sprayFlow", 4, nil, true, colorLcd)
        if count == 6 and not set.hydraulicTemperature then
            set.hydraulicTemperature = newNumericGauge(hud, "hydraulicTemperature", colorLcd and 1 or 0,
                colorLcd and hydraulicTemperaturePosition or loaderOilPosition, true, colorLcd)
        end
    end
    if (not split or hud.displaySprayOil) and set.oil == nil then
        -- Reuse the load strip's plain ten-cell scale for the pressure magnitude.
        set.oil = newNumericGauge(hud, "oil", colorLcd and 4 or barColumns.oil,
            colorLcd and colorOilPressurePosition or oilPressurePosition, inverse, colorLcd, tall)
    end
    local fourth
    local sprayer = hud.displayExtraGauge == "sprayLcd"
    if loader or (sprayer and count == 5) then
        set.hydraulicTemperature = set.hydraulicTemperature or newNumericGauge(hud, "hydraulicTemperature",
            barColumns.hydraulicTemperature, loaderOilPosition, inverse, colorLcd)
        fourth = set.hydraulicTemperature
    elseif hud.displayThroughput then
        set.throughput = set.throughput or newNumericGauge(hud, "throughput", 4, harvestEfficiency, true, true)
        fourth = set.throughput
    elseif transmission and not sprayer and not split then
        set.transmission = set.transmission or newNumericGauge(hud, "transmission", barColumns.transmission,
            transmissionPosition, inverse, colorLcd)
        fourth = set.transmission
    end
    local gauges = hud.analogGauges or {}
    hud.analogGauges = gauges
    local first = hud.displaySprayOil and set.oil or set.engine
    if split then
        gauges[1], gauges[2], gauges[3] = first, set.coolant, set.sprayPressure
        gauges[4], gauges[5], gauges[6] = set.sprayFlow, set.battery, count == 6 and set.hydraulicTemperature or nil
    elseif count == 3 then
        gauges[1], gauges[2], gauges[3] = set.coolant, set.oil, set.battery
        gauges[4], gauges[5], gauges[6] = nil, nil, nil
    else
        local offset = compact and 0 or 1
        gauges[5], gauges[6] = nil, nil
        if not compact then gauges[1] = first end
        gauges[1 + offset], gauges[2 + offset] = set.coolant, set.oil
        gauges[3 + offset], gauges[4 + offset] = fourth or set.battery, fourth and set.battery or nil
        if loader or colorLoader then
            set.hydraulicPressure = set.hydraulicPressure or newNumericGauge(hud, "hydraulicPressure", 4,
                loaderPressurePosition, inverse, colorLcd)
        end
        if loader then
            gauges[4 + offset], gauges[5 + offset] = set.hydraulicPressure, set.battery
        elseif colorLcd and count > (fourth and 4 or 3) + offset then
            set.hydraulicTemperature = set.hydraulicTemperature or newNumericGauge(hud, "hydraulicTemperature",
                1, hydraulicTemperaturePosition, true, true)
            if colorLoader then
                gauges[count - 1], gauges[count] = set.hydraulicTemperature, set.hydraulicPressure
            else
                gauges[count] = set.hydraulicTemperature
            end
        end
    end
    -- Only the compact 1995-99 windows scale as a unit.
    local lcdScale = inverse and 1 or 56 / 60
    local stacked = count == 3
    local stack = stacked and ADS_Hud.DASHBOARD_ARC.stackedLcd[colorLcd and "color" or inverse and "amber" or "numeric"]
    -- Keep both ends of each strip inside the curved bezel of the shorter windows.
    local shortRows = (inverse and not colorLcd and count == 6) or count == 7
    local barWidth = shortRows and 50 or colorLcd and 52 or 54
    local barDrop = stack and stack.barDrop or shortRows and 9 or 10
    -- The combined spray window has its own layout. Never lay out the same
    -- oil gauge again in its place after moving it to the first cell.
    for index = 1, sprayer and count - 1 or count do
        local i = sprayer and index >= 3 and index + 1 or index
        local gauge = gauges[i]
        local amberOil = inverse and not colorLcd and gauge.id == "oil"
        local compactDigits = gauge.id == "hydraulicPressure" or (inverse and gauge.id == "oil") or gauge.id == "throughput"
        local colorDecimal = colorLcd and gauge.point ~= nil
        local mid = (getDashboardSeparatorY(i - 1, count) + getDashboardSeparatorY(i, count)) * 0.5
        local cx = -math.sqrt(152 ^ 2 - mid ^ 2)
        if tall then
            mid, cx = (2 - i) * stack.pitch, stack.iconX[i]
            gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(cx - 24.5, mid - 23)
            gauge.lcdBar:setDimension(hud:scalePixelValuesToScreenVector(49, 46))
        elseif inverse then
            -- Centre the exposed bar at its own height along the dial.
            local barX = -math.sqrt(152 ^ 2 - (mid - barDrop) ^ 2)
            local barHeight = shortRows and 5 or 6
            gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(barX - barWidth * 0.5, mid - barDrop - barHeight * 0.5)
            gauge.lcdBar:setDimension(hud:scalePixelValuesToScreenVector(barWidth, barHeight))
        else
            gauge.x, gauge.y = hud:scalePixelValuesToScreenVector(cx - 30 * lcdScale, mid - 14 * lcdScale)
            gauge.lcdBar:setDimension(hud:scalePixelValuesToScreenVector(60 * lcdScale, 28 * lcdScale))
        end
        local size = (gauge.digits and (inverse and 19 or 16) or 21) * lcdScale
        -- The oil can fills its atlas width. Keep its left edge inside the
        -- strip even with the widest lamp-test reading (88.8 bar).
        local iconOffset = colorDecimal and 21.5 or 19
        local passivePump = not inverse and gauge.id == "hydraulicPressure"
        if tall then
            size = gauge.digits and 16 or 24
        elseif stack then
            size = amberOil and 17.6 or gauge.id == "oil" and 22 or 20
        elseif passivePump then
            size, iconOffset = 16.3, 15.65
        elseif amberOil then
            size, iconOffset = 15.6, 17.5
        elseif gauge.id == "sprayFlow" then
            size, iconOffset = 16.3, 20.2
        elseif gauge.id == "sprayPressure" then
            size, iconOffset = 18, 19
        elseif gauge.id == "hydraulicPressure" then
            size, iconOffset = 18, 18
        elseif gauge.id == "throughput" then
            size, iconOffset = 15.8, 20.8
        elseif compactDigits then
            size, iconOffset = 16.5, 18
        end
        if shortRows then size = math.min(size, 17) end
        -- Retain the wide amber silhouette in both layouts. The 1995 window is icon-only.
        local iconWidth = size
        if gauge.id == "oil" and not colorLcd then
            iconWidth = inverse and size * 1.25 or tall and 28 or 22.9
        end
        local iconX = gauge.digits and cx - iconOffset * lcdScale or cx
        local iconY = mid + 3.5 * lcdScale
        if stack then
            iconX, iconY = stack.iconX[i], mid + (gauge.digits and stack.iconRise or 4)
        end
        gauge.iconX, gauge.iconY = hud:scalePixelValuesToScreenVector(iconX - iconWidth / 2, iconY - size / 2)
        gauge.icon:setDimension(hud:scalePixelValuesToScreenVector(iconWidth, size))
        gauge.centerReading = stacked
        if stack and gauge.digits then
            local digitHeight = tall and 13 or 14
            local gap = hud:scalePixelToScreenWidth(tall and 0.85 or 1)
            gauge.digitX, gauge.digitY = hud:scalePixelValuesToScreenVector(
                stack.valueX[i], mid + stack.valueY - digitHeight * 0.5)
            local width, height = hud:scalePixelValuesToScreenVector(tall and 7.6 or 8.35, digitHeight)
            for _, digit in ipairs(gauge.digits) do digit:setDimension(width, height) end
            gauge.step = width + gap
            gauge.suffixOffset = width + hud:scalePixelToScreenWidth(stack.unitGap)
            gauge.suffix:setDimension(hud:scalePixelValuesToScreenVector((tall or gauge.id == "battery") and 12 or 14, 11))
            gauge.minus:setDimension(hud:scalePixelValuesToScreenVector(5, 2))
            if gauge.point then
                local pointSize = tall and 2.1 or 2.6
                gauge.point:setDimension(hud:scalePixelValuesToScreenVector(pointSize, pointSize))
                gauge.pointOffset = gauge.point.width + gap
                gauge.decimalStep = gauge.step + gauge.pointOffset
            end
        elseif gauge.digits then
            local flow, pressure = gauge.id == "sprayFlow", gauge.id == "sprayPressure"
            local narrowDigits = flow or pressure or amberOil
            local digitOffset = flow and 2.2 or pressure and 1.06 or amberOil and 8 or compactDigits and 7.5 or 7
            if passivePump then digitOffset = 5.8 end
            gauge.digitX, gauge.digitY = hud:scalePixelValuesToScreenVector(cx + digitOffset * lcdScale, mid - 2 * lcdScale)
            gauge.step = hud:scalePixelToScreenWidth((narrowDigits and 6.25 or compactDigits and 6.5 or 7) * lcdScale)
            local digitWidth = narrowDigits and 5.88 or compactDigits and 6.1 or 6.6
            if gauge.digits[4] then
                gauge.regularWidth = hud:scalePixelToScreenWidth(digitWidth * lcdScale)
                -- Four psi digits must clear both arrows on the smaller passive LCD.
                local width = passivePump and 4.15 or flow and 4.35 or 4.6
                gauge.narrowWidth = hud:scalePixelToScreenWidth(width * lcdScale)
                if passivePump then
                    gauge.narrowStep = gauge.step * 0.69
                    gauge.narrowOffset = hud:scalePixelToScreenWidth(1.95)
                elseif flow then
                    gauge.narrowOffset = hud:scalePixelToScreenWidth(1.35)
                end
                gauge.narrow = false
            end
            for _, digit in ipairs(gauge.digits) do digit:setDimension(hud:scalePixelValuesToScreenVector(digitWidth * lcdScale, 11 * lcdScale)) end
            local unitWidth = flow and 21 or pressure and 13.5 or compactDigits and 11.5 or 12
            local suffixOffset = flow and 6.3 or pressure and 10.1 or gauge.id == "hydraulicPressure" and 8.5 or digitOffset
            if passivePump then unitWidth, suffixOffset = 11, 7.55 end
            gauge.suffix:setDimension(hud:scalePixelValuesToScreenVector(unitWidth * lcdScale, 10 * lcdScale))
            gauge.suffixOffset = hud:scalePixelToScreenWidth(suffixOffset * lcdScale)
            if gauge.point then
                local pointSize = (pressure and 2.1 or colorDecimal and 2.4 or 1.7) * lcdScale
                gauge.point:setDimension(hud:scalePixelValuesToScreenVector(pointSize, pointSize))
                gauge.pointOffset = gauge.step * (pressure and 0.38 or colorDecimal and 0.50 or 0.30)
                gauge.decimalStep = gauge.step * (pressure and 1.44 or colorDecimal and 1.60 or 1.35)
            end
            if gauge.minus then gauge.minus:setDimension(hud:scalePixelValuesToScreenVector(4 * lcdScale, 1.5 * lcdScale)) end
        end
    end
    if sprayer then gauges[3] = layoutSprayLcd(hud, true, count) end
    if not inverse and count <= 4 then
        hud.numericLegends = hud.numericLegends or {}
        hud.activeGaugeLegends = hud.numericLegends
        local width, height = hud:scalePixelValuesToScreenVector(48, 6.4)
        local drop = hud:scalePixelToScreenHeight(10) + height * 0.5
        for _, gauge in ipairs(gauges) do
            local legend = hud.numericLegends[gauge.id]
            if not legend then
                legend = Overlay.new(hud.modDirectory .. "images/textures/ui/numericLegends.dds", 0, 0, 0, 0)
                local row = ADS_Hud.DASHBOARD_ARC.numericLegendRows[gauge.id]
                legend:setUVs(GuiUtils.getUVs({8, 8 + row * 40, 240, 32}, {256, 256}))
                local ink = ADS_Hud.DASHBOARD_ARC.printedLegendColor
                legend:setColor(ink[1], ink[2], ink[3], ADS_Hud.getDashboardAlpha())
                hud.numericLegends[gauge.id] = legend
            end
            legend:setDimension(width, height)
            legend.adsX = gauge.x + (gauge.lcdBar.width - width) * 0.5
            -- Keep the left rule inside the curved lower edge of the housing.
            if gauge.id == "battery" then
                legend.adsX = legend.adsX + hud:scalePixelToScreenWidth(tall and 4 or 2)
            end
            legend.adsY = gauge.y - drop
        end
    end
end

local function numericValue(vehicle, spec, id, target, hydraulicTemperature, stopped, sprayFlow)
    if id == "sprayPressure" then
        local bar = target * sprayDisplay.scaleBar
        if ADS_Units.isMetric() then return math.floor(bar * 10 + 0.5), "bar" end
        return math.floor(ADS_Units.convert(bar, "bar") + 0.5), "psi"
    end
    if id == "sprayFlow" then
        local value = ADS_Units.convert(sprayFlow, "l/min")
        return math.min(9999, math.floor(value + 0.5)), ADS_Units.isMetric() and "lpm" or "gpm"
    end
    if id == "engine" then return math.floor(target * 100 + 0.5), "percent" end
    if id == "throughput" then
        local rate = not stopped and spec.harvestState and spec.harvestState.throughputTph or 0
        return math.floor(rate * 10 + 0.5), "tph"
    end
    if id == "oil" then
        local pressure, decimals, unit = ADS_Hud.getOilPressureReading(spec, stopped)
        return pressure and math.floor(pressure * (decimals == 1 and 10 or 1) + 0.5), unit
    end
    if id == "hydraulicPressure" then
        local pressure = spec.hydraulicReadings and spec.hydraulicReadings.pressure
        if pressure and stopped then pressure = 0 end
        return pressure and math.floor(ADS_Units.convert(pressure, "bar") + 0.5), ADS_Units.isMetric() and "bar" or "psi"
    end
    if id == "battery" then
        local volts = spec.systemVoltageV
        if not volts then return nil, "V" end
        if ADS_Electrical and ADS_Electrical.toDisplayVoltage then
            volts = ADS_Electrical.toDisplayVoltage(vehicle, volts)
        end
        return math.floor(volts * 10 + 0.5), "V"
    end
    local temp = spec.engineTemperature
    if id == "transmission" then temp = spec.transmissionTemperature end
    if id == "hydraulicTemperature" then temp = hydraulicTemperature end
    local degrees, unit = ADS_Utils.getDisplayTemperature(temp or 0)
    return temp and math.floor(degrees + 0.5), unit
end

-- The light LCD has dark electrodes; the inverse panels have a smoked
-- window. Keep this much fainter than the lit all-segment check.
local passiveSegments = {1, 1, 1, 0.13}
local amberSegments = {0.92, 0.75, 0.51, 0.19}
local ivorySegments = {0.82, 0.82, 0.75, 0.20}
local normalSegments = {1, 1, 1, 1}

local function setNumericTint(gauge, inverse, backlit, shadow)
    local tint
    if shadow then
        tint = gauge.colorLcd and ivorySegments or inverse and amberSegments or passiveSegments
    elseif inverse then
        tint = gauge.colorLcd and ADS_Hud.getColorLcdTint(backlit) or ADS_Hud.getInverseColor(backlit)
    else
        tint = normalSegments
    end
    if gauge.digitTint == tint then return end
    gauge.digitTint = tint
    for _, digit in ipairs(gauge.digits) do digit:setColor(unpack(tint)) end
    if not inverse and gauge.id == "hydraulicPressure" then
        -- The bar/psi glyphs come from the white colour LCD atlas.
        gauge.suffix:setColor(0.08, 0.09, 0.03, tint[4])
    elseif gauge.suffix then
        gauge.suffix:setColor(unpack(tint))
    end
    if gauge.point then gauge.point:setColor(unpack(tint)) end
    if gauge.minus then gauge.minus:setColor(unpack(tint)) end
end

local function drawNumericValue(gauge, x, y, value, unit, light)
    local point = unit ~= "psi" and gauge.point
    if gauge.unit ~= unit then
        if unit ~= "tph" then gauge.suffix:setUVs(numericSuffixes[unit]) end
        gauge.unit, gauge.value = unit, nil
    end
    local dx, dy, step = x + gauge.digitX, y + gauge.digitY, gauge.step
    local decimalStep = gauge.decimalStep
    if gauge.digits[4] then
        -- Four narrower digits fit spray flow, pump pressure in psi or 100.0–999.9 t/h.
        -- Higher throughput switches to whole tonnes.
        local narrow = value ~= nil and value >= 1000
        if gauge.narrow ~= narrow then
            gauge.narrow, gauge.value = narrow, nil
            for _, digit in ipairs(gauge.digits) do
                digit:setDimension(narrow and gauge.narrowWidth or gauge.regularWidth, digit.height)
            end
        end
        if narrow then
            dx = dx + (gauge.narrowOffset or 0)
            step = gauge.narrowStep or step * 0.77
            if decimalStep then decimalStep = decimalStep * 0.88 end
            if unit == "tph" and value >= 10000 then
                value, point = math.floor(value / 10 + 0.5), nil
            end
        end
    end
    if value ~= nil and gauge.value ~= value then
        gauge.value = value
        local n = math.abs(value)
        gauge.count = n >= 1000 and gauge.digits[4] and 4 or n >= 100 and 3 or (n >= 10 or point) and 2 or 1
        for i = 1, gauge.count do
            gauge.digits[i]:setUVs(numericDigits[n % 10])
            n = math.floor(n / 10)
        end
    end
    if gauge.centerReading then
        -- Centre the whole run, including the sign, decimal point and unit.
        local left = value and (gauge.count - 1) * step or 0
        if value and point then left = left + gauge.pointOffset end
        if value and value < 0 then left = left + step * 0.7 end
        dx = dx + (left - gauge.suffixOffset - gauge.suffix.width) * 0.5
    end
    if gauge.suffix then
        gauge.suffix:setPosition(dx + gauge.suffixOffset, dy)
        ADS_Hud.renderStarterTint(gauge.suffix, light)
    end
    if value == nil then
        -- An installed sensor still shows its unit while waiting for a sample.
        gauge.minus:setPosition(dx, dy + gauge.digits[1].height * 0.42)
        ADS_Hud.renderStarterTint(gauge.minus, light)
        return
    end
    if point then
        point:setPosition(dx - gauge.pointOffset, dy)
        ADS_Hud.renderStarterTint(point, light)
    end
    for i = 1, gauge.count do
        local digit = gauge.digits[i]
        digit:setPosition(dx, dy)
        ADS_Hud.renderStarterTint(digit, light)
        dx = dx - (i == 1 and point and decimalStep or step)
    end
    if value < 0 and gauge.minus then
        gauge.minus:setPosition(dx + step * 0.3, dy + gauge.digits[1].height * 0.42)
        ADS_Hud.renderStarterTint(gauge.minus, light)
    end
end

function ADS_Hud:layoutAnalogGauges(count, segmented, lcd, numeric, inverse, colorLcd, transmission, vintage, fahrenheit, highVoltage, throughput, extraGauge)
    -- The same list is reused when switching from a seven-row LCD to an older dial.
    if self.analogGauges then self.analogGauges[7] = nil end
    self.vintageDial, self.dialFahrenheit, self.dialHighVoltage = vintage, fahrenheit, highVoltage
    self.colorDisplay, self.displayTransmission = colorLcd, transmission
    self.displayThroughput, self.displayExtraGauge = throughput, extraGauge
    self.inverseDisplay = inverse
    self.numericDisplay = numeric
    self.activeGaugeLegends = nil
    if numeric then
        layoutNumericGauges(self, count, inverse, colorLcd, transmission)
        self.analogLayoutDirty, self.segmentDisplay, self.lcdDisplay, self.analogTime = false, true, true, nil
        return
    end
    local key = vintage and "vintageInstruments" or "classicInstruments"
    if self[key] == nil then
        self[key] = {
            coolant = newAnalogGauge("coolant", coolantPosition, 22, vintage),
            oil = newAnalogGauge("oil", vintage and vintageOilPressurePosition or oilPressurePosition, 22, vintage),
            battery = newAnalogGauge("battery", voltagePosition, 24, vintage)
        }
        self.analogGauges = self.analogGauges or {}
    end
    local instruments = self[key]
    local sprayer = extraGauge == "sprayLcd"
    local extra = sprayer and "hydraulicTemperature" or extraGauge or "transmission"
    local loaderPressure = count == 5 and extraGauge == "hydraulicTemperature"
    if (loaderPressure or count == (sprayer and 5 or 4)) and instruments[extra] == nil then
        local read = transmissionPosition
        if extra == "sprayPressure" then
            read = sprayDisplay.pressurePosition
        elseif extra == "hydraulicTemperature" then
            read = vintage and vintageHydraulicPosition or loaderOilPosition
        end
        instruments[extra] = newAnalogGauge(extra, read, 21, vintage)
    end
    local gauges = self.analogGauges
    gauges[1], gauges[2] = instruments.coolant, instruments.oil
    gauges[3] = count == 4 and instruments[extra] or instruments.battery
    gauges[4] = count == 4 and instruments.battery or nil
    -- The colour LCD can leave a sixth hydraulic reading in this reused list.
    gauges[5], gauges[6] = nil, nil
    if loaderPressure then
        -- The 1971 pump face is on the loader plate, the 1980 face on the gauge atlas.
        local pressureKey = self.roundDials and "roundPressure" or "hydraulicPressure"
        instruments[pressureKey] = instruments[pressureKey]
            or (vintage and sectorDial or loaderDial).newPressureGauge(self.roundDials)
        gauges[3], gauges[4], gauges[5] = instruments.hydraulicTemperature, instruments[pressureKey], instruments.battery
    elseif sprayer then
        gauges[3] = layoutSprayLcd(self, false, count)
        gauges[4] = count == 5 and instruments.hydraulicTemperature or instruments.battery
        gauges[5] = count == 5 and instruments.battery or nil
    end
    local layout = loaderPressure and loaderDial.layout or count == 4 and FOUR_DIALS or THREE_DIALS
    local radius, orbit, angle = layout.radius, layout.orbit, layout.step
    local w, h = self:scalePixelValuesToScreenVector(radius * 2, radius * 2)
    for i, gauge in ipairs(gauges) do
        if lcd then
            if gauge ~= self.sprayLcd then layoutLcdGauge(self, gauge, i, count, sprayer) end
        elseif segmented then
            layoutSegmentGauge(self, gauge, i, count)
        else
            local a = ((count + 1) * 0.5 - i) * angle
            local x, y = -orbit * math.cos(a), orbit * math.sin(a)
            gauge.x, gauge.y = self:scalePixelValuesToScreenVector(x - radius, y - radius)
            local pressure = gauge.id == "oil" or gauge.id == "sprayPressure"
            if vintage then
                local column = gauge.id == "coolant" and 0 or pressure and 1 or 2
                local alternate = (gauge.id == "coolant" and fahrenheit) or (gauge.id == "battery" and highVoltage)
                local row = vintage.row + (alternate and 2 or 0)
                if gauge.id == "hydraulicTemperature" then
                    column, row = 3, fahrenheit and 3 or 2
                end
                if gauge.id ~= "hydraulicPressure" then
                    gauge.face:setUVs(GuiUtils.getUVs({column * 256, row * 256, 256, 256}, vintageAtlasSize))
                end
                gauge.needle:setUVs(GuiUtils.getUVs({768, vintage.row * 256, 256, 256}, vintageAtlasSize))
            elseif self.roundDials then
                -- Four faces surround a padded needle tile. The clear gutter keeps
                -- adjacent scales out of the rotated quad at lower mip levels.
                local pump = gauge.id == "hydraulicPressure"
                local u = (pressure or pump) and 816 or 528
                local v = (gauge.id == "battery" or pump) and 304 or 16
                gauge.face:setUVs(GuiUtils.getUVs({u, v, 192, 192}, analogAtlasSize))
                gauge.needle:setUVs(GuiUtils.getUVs({704, 192, 128, 128}, analogAtlasSize))
            else
                if gauge.id ~= "hydraulicPressure" then
                    local u, v = pressure and 256 or 0, gauge.id == "battery" and 256 or 0
                    gauge.face:setUVs(GuiUtils.getUVs({u, v, 256, 256}, analogAtlasSize))
                end
                gauge.needle:setUVs(GuiUtils.getUVs({256, 256, 256, 256}, analogAtlasSize))
            end
            gauge.face:setDimension(w, h)
            gauge.needle:setDimension(w, h)
            if vintage and gauge.id == "hydraulicPressure" then
                -- The red mark shares the sector needle's offset pivot.
                gauge.iconX, gauge.iconY = gauge.x, gauge.y - vintage.pivotDrop * h
                gauge.icon:setDimension(w, h)
                gauge.relief = nil
            else
                local size = gauge.iconSize * radius / 34
                gauge.iconX, gauge.iconY = self:scalePixelValuesToScreenVector(x - size / 2, y - (vintage and 17 or 15) * radius / 34 - size / 2)
                gauge.icon:setDimension(self:scalePixelValuesToScreenVector(size, size))
            end
        end
    end
    self.analogLayoutDirty, self.segmentDisplay, self.lcdDisplay, self.analogTime = false, segmented, lcd, nil
end

local function transmissionLampColor(spec, color)
    local temp = tonumber(spec.transmissionTemperature)
    local colors = ADS_VehiclePerformance.COLORS
    if temp ~= nil then
        if temp >= TRANSMISSION_CRITICAL then return colors.CRITICAL end
        if (not color or color == colors.DEFAULT) and temp >= (ADS_Config.FACTORS.TRANSMISSION_OVERHEAT.TEMPERATURE_THRESHOLD or 95) then
            return colors.WARNING
        end
    end
    return color
end

local function isTransmissionAlarm(color)
    local colors = ADS_VehiclePerformance.COLORS
    return color == colors.WARNING or color == colors.CRITICAL
end

local function drawAnalogLamp(hud, icon, x, y, width, height, index, lowerRowCount, color)
    if lowerRowCount and index >= 3 then
        index, y = index - 3 + (3 - lowerRowCount) * 0.5, y - height
    end
    x = x + index * width
    if color then
        local halo = hud.dashboardStatusHalo
        halo:setPosition(x, y)
        halo:setDimension(width, height)
        halo:setColor(color[1], color[2], color[3], 0.55)
        ADS_Hud.renderStarterTint(halo, hud.starterHud and hud.starterHud.lamp)
        icon:setColor(unpack(color))
    else
        icon:setColor(0.60, 0.60, 0.60, 0.90)
    end
    -- Both 19 and 21 px sockets leave the same clearance around each symbol.
    local padX, padY = hud:scalePixelValuesToScreenVector(5, 5)
    local w, h = width - padX, height - padY
    icon:setDimension(w, h)
    icon:setPosition(x + (width - w) * 0.5, y + (height - h) * 0.5)
    ADS_Hud.renderStarterTint(icon, color and hud.starterHud and hud.starterHud.lamp)
end

local function isAirRestrictionLampLit(spec)
    -- Each quarter of missing load raises the clogging threshold by 10 points.
    -- Cap demand at full load and allow for float32 rounding on clients.
    local demand = math.min(spec.dynamicMotorLoad or 0, 1)
    local config = ADS_Config.HUD
    local threshold = config.AIR_RESTRICTION_LAMP_MIN_CLOGGING + (1 - demand) * config.AIR_RESTRICTION_LAMP_LOAD_RANGE
    return demand > 0 and (spec.engineAirSupplyLevel or 1) <= 1 - threshold + 0.000001
end

-- Called with ignition power. The pressure switch closes before startup.
-- An oil quantity warning never escalates to red on its own.
local function oilLampColor(spec, running, levelColor)
    local colors = ADS_VehiclePerformance.COLORS
    if not running or ADS_VehiclePerformance.getOilPressureWarning(spec) then
        return colors.CRITICAL
    end
    if levelColor == colors.WARNING or levelColor == colors.CRITICAL then
        return colors.WARNING
    end
end

-- Apply only to the light, after activation, priority and buzzer decisions.
-- Mechanical needles and numerical readings stay visible in the dark phase.
function ADS_Hud:isOilLampDark(spec, running)
    local _, critical = ADS_VehiclePerformance.getOilPressureWarning(spec)
    if not running or not critical then
        self.oilFlashStart = nil
        return false
    end
    local now = g_time or 0
    if self.oilFlashStart == nil or now < self.oilFlashStart then self.oilFlashStart = now end
    return math.floor((now - self.oilFlashStart) / ADS_Config.HUD.OIL_CRITICAL_BLINK_MS) % 2 == 1
end

-- The 1971–89 atlases share the single rows. Only the 1971–84 atlases include the 3+2 plate.
local analogSockets = {
    [2] = {520, 8, 192, 108}, [3] = {728, 8, 276, 108},
    [4] = {520, 128, 360, 108}, [5] = {520, 248, 276, 192}
}

analogSockets.lcd = {
    [2] = {520, 248, 192, 108}, [3] = {728, 248, 276, 108},
    [4] = {8, 368, 270, 81}, [5] = {520, 368, 189, 132}, [6] = {724, 368, 189, 132}
}

analogSockets.numeric = {
    [2] = {8, 520, 192, 108}, [3] = {212, 520, 276, 108},
    [4] = {500, 520, 360, 108}, [5] = {8, 640, 252, 176}, [6] = {272, 640, 252, 176}
}

analogSockets.amber = {
    [2] = {540, 640, 192, 108}, [3] = {744, 640, 276, 108},
    [4] = {8, 832, 360, 108}, [5] = {384, 832, 252, 176}, [6] = {656, 832, 252, 176}
}

analogSockets.color = {
    [3] = {544, 756, 172, 68}, [4] = {728, 756, 224, 68},
    [5] = {8, 364, 189, 132}, [6] = {212, 364, 189, 132}
}

function road.lampStripEquipment(spec, year, hasTransmission)
    -- From 2006 oil occupies the drum's old socket. The drive stays on the strip.
    local oilOnStrip = year >= ADS_Config.HUD.COLOR_LCD_FIRST_YEAR or sprayDisplay.hasOilLamp(spec, year)
    local harvestCount = harvestIndicatorCount(spec)
    local hasAir = roadPanelType(spec, year) == nil
    local count = 2 + (hasAir and 1 or 0) + (hasTransmission and 1 or 0) + math.max(oilOnStrip and 1 or 0, harvestCount)
    return count, oilOnStrip, harvestCount, hasAir
end

local function lampStripBounds(hud, x, right, y, height, count, year)
    local largeSockets = year < ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR or count <= 4
    local pitch = largeSockets and 21 or 19
    local step, row = hud:scalePixelValuesToScreenVector(pitch, pitch)
    local dx, dy = hud:scalePixelValuesToScreenVector(3, 3)
    local lowerRowCount = count > 4 and count - 3 or nil
    local span = (lowerRowCount and 3 or count) * step + 2 * dx
    local left = (x + right - span) * 0.5
    local firstY = y + (height - row) * 0.5
    if largeSockets and lowerRowCount then
        -- Clear the tachometer arc and the top of the fuel gauge.
        local shiftX, shiftY = hud:scalePixelValuesToScreenVector(3.5, 2)
        left, firstY = left + shiftX, firstY + shiftY
    elseif largeSockets then
        firstY = firstY - hud:scalePixelToScreenHeight(4)
    end
    local bottom = firstY - dy - (lowerRowCount and row or 0)
    return left, bottom, span, firstY + row + dy - bottom, step, row, lowerRowCount, left + dx, firstY, largeSockets
end

-- The dial draws before the live header icons. Reserve the fitted housing even
-- while a temporary preheat or fan message replaces it, so gears stay still.
function road.rightHeaderBottom(hud, meter, classic, matrix, digital, branded, hasTransmission)
    if branded then
        return meter.speedBg.y + meter.speedGaugeCenterOffsetY + hud:scalePixelToScreenHeight(ADS_Hud.BRANDED.status.bottom)
    end
    if meter.adsModernStatus then return meter.adsModernStatus.bottom end
    local status = ADS_Hud.DASHBOARD_STATUS
    local inset = matrix and status.matrix or digital and status.framed or not classic and status.digital
    local x, right, y, height, headerY = getDashboardStatusBounds(hud, meter, true, inset)
    if not classic then return y end
    local spec = meter.vehicle.spec_AdvancedDamageSystem
    local year = ADS_Config.getDashboardYear(spec, meter.vehicle)
    if year < ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR then return headerY end
    local count = road.lampStripEquipment(spec, year, hasTransmission)
    local _, bottom = lampStripBounds(hud, x, right, y, height, count, year)
    return bottom
end

local function harvestLampStages(vehicle, count, running)
    if count == 0 or not running then return 0, 0 end
    return ADS_VehiclePerformance.getThreshingWarningStage(vehicle.spec_AdvancedDamageSystem),
        count == 2 and ADS_VehiclePerformance.getHarvestDriveWarningStage(vehicle) or 0
end

local function harvestLampColor(hud, stage, clock, inverse, flash)
    if not flash then hud[clock] = nil end
    if stage == 0 then return nil end
    if flash then
        local now = g_time or 0
        if not hud[clock] or now < hud[clock] then hud[clock] = now end
        if math.floor((now - hud[clock]) / ADS_Config.HUD.THRESHING_BLINK_MS) % 2 == 1 then return nil end
    end
    local colors = ADS_VehiclePerformance.COLORS
    return inverse and stage == 2 and colors.CRITICAL or colors.WARNING
end

-- Crossing a headland interrupts crop intake, not the underlying fault.
-- Latch the last announced severity until repair or loss of cab power.
local function updateHarvestAlerts(hud, spec, stage, drive)
    local harvest = ADS_Config.COMPONENTS.HARVEST
    local fault = ADS_VehiclePerformance.getHarvestProcessingFault(spec)
    local progress = fault and fault.breakdownProgress or 0
    local drumAlert, driveAlert = hud.drumAlert or 0, hud.driveAlert or 0
    local severity = math.max(stage > drumAlert and stage or 0, drive > driveAlert and drive or 0)
    if stage > 0 or progress < harvest.THRESHING.WARNING_PROGRESS then
        hud.drumAlert = stage
    elseif progress < harvest.THRESHING.CRITICAL_PROGRESS then
        hud.drumAlert = math.min(drumAlert, 1)
    end
    local belt = spec.activeBreakdowns and spec.activeBreakdowns.HARVEST_DRIVE_FAILURE
    if drive > 0 or not belt or (belt.breakdownProgress or 0) < harvest.DRIVE.LAMP_PROGRESS then
        hud.driveAlert = drive
    end
    return severity, progress >= harvest.TERMINAL_PROGRESS
end

function ADS_Hud:drawAnalogLamps(vehicle, meter, off, charge, running, hasTransmission, transmissionColor,
                                backlit, check, electric, statusId, statusColor)
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_VehiclePerformance.COLORS
    local colorLcd = hasColorLcd(vehicle)
    local inverse = hasInverseLcd(vehicle)
    local year = ADS_Config.getDashboardYear(spec, vehicle)
    local count, oilOnStrip, harvestCount, hasAir = road.lampStripEquipment(spec, year, hasTransmission)
    local stage, drive = harvestLampStages(vehicle, harvestCount, running)
    local alert, drumStopped = 0, false
    if harvestCount > 0 and running and (inverse or self.buzzerFaults) then
        alert, drumStopped = updateHarvestAlerts(self, spec, stage, drive)
        if inverse and alert > 0 and self.clusterSignalSeverity ~= nil then
            self.clusterSignalSeverity = math.max(self.clusterSignalSeverity, alert)
            if self.dashboardStartState == "running" then self.dashboardStartState = "done" end
        end
    else
        self.drumAlert, self.driveAlert = nil, nil
    end
    local air = hasAir and not electric and running and isAirRestrictionLampLit(spec)
    local brakes = not off and getActiveIndicatorColor(vehicle, "brakes", true)
    local oil
    if oilOnStrip and not electric and not off then
        oil = oilLampColor(spec, running, getActiveIndicatorColor(vehicle, "oil", true))
    end
    -- Warning activation follows real conditions even when a temporary
    -- message or the lamp check occupies this part of the panel.
    if inverse then
        self:syncIndicatorActivation("air", air, colors.WARNING)
        self:syncIndicatorActivation("brakes", running and brakes ~= nil and brakes ~= false, brakes)
    end
    if inverse and oilOnStrip then self:syncIndicatorActivation("oil", running and oil ~= nil, oil) end
    local emergency = running and (stage == 2 or drive == 2 or oil == colors.CRITICAL or brakes == colors.CRITICAL
        or hasTransmission and (transmissionColor == colors.CRITICAL
            or colorLcd and harvestCount > 0 and transmissionColor == colors.WARNING) or charge == colors.CRITICAL)
    if oilOnStrip then
        if self:isOilLampDark(spec, running and not electric) then
            oil = nil
        elseif not off and not electric and ((check and not emergency) or spec.engineOilPressureSampled ~= true) then
            oil = colors.CRITICAL
        end
    end
    if meter.adsFuelColumnX then self:drawClassicFuelReading(meter, backlit, check) end
    if statusColor and not emergency then
        self:drawDashboardStatus(meter, statusId, statusColor)
        return
    end
    if check and not emergency and inverse then
        charge, transmissionColor, air, brakes = colors.WARNING, colors.WARNING, hasAir and not electric, colors.WARNING
        stage, drive = 1, 1
    end
    if self.analogLamps == nil then
        self.analogLamps = {
            battery = newDashboardLamp("battery"),
            transmission = newDashboardLamp("transmission"),
            brakes = newDashboardLamp("brakes")
        }
    end
    local lamps = self.analogLamps
    local x, right, y, height = getDashboardStatusBounds(self, meter)
    local left, bottom, span, h, step, row, lowerRowCount, firstX, firstY, largeSockets =
        lampStripBounds(self, x, right, y, height, count, year)
    if largeSockets or year >= ADS_Config.HUD.LCD_FIRST_YEAR then
        local lights = ADS_Hud.LIGHT_SYMBOLS
        local key, texture, sockets, atlasHeight = nil, nil, analogSockets, 512
        if colorLcd then
            key, texture, sockets, atlasHeight = "colorHousing", lights.displayTexture, analogSockets.color, 1024
        elseif year >= ADS_Config.HUD.INVERSE_LCD_FIRST_YEAR then
            key, texture, sockets, atlasHeight = "amberHousing", lights.displayTexture, analogSockets.amber, 1024
        elseif year >= ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR then
            key, texture, sockets, atlasHeight = "numericHousing", lights.displayTexture, analogSockets.numeric, 1024
        elseif year >= ADS_Config.HUD.LCD_FIRST_YEAR then
            key, texture, sockets = "lcdHousing", lights.rockerTexture, analogSockets.lcd
        elseif year >= ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR then
            key, texture = "rockerHousing", lights.rockerTexture
        elseif year >= ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR then
            key, texture = "arrowHousing", lights.arrowTexture
        else
            key, texture = "squareHousing", lights.squareTexture
        end
        local panel = lamps[key]
        if not panel then
            panel = Overlay.new(self.modDirectory .. texture, 0, 0, 0, 0)
            lamps[key] = panel
        end
        if panel.atlasSlot ~= count then
            panel:setUVs(GuiUtils.getUVs(sockets[count], {1024, atlasHeight}))
            panel.atlasSlot = count
        end
        renderInstrumentHousing(panel, left, bottom, span, h)
    elseif lowerRowCount == 3 then
        lamps.barDriveHousing = lamps.barDriveHousing or newCompactLampOverlay(8, 6, 168, 116, true)
        renderInstrumentHousing(lamps.barDriveHousing, left, bottom, span, h)
    else
        lamps.housing = lamps.housing or newCompactLampOverlay(8, 6, 168, 116)
        renderInstrumentHousing(lamps.housing, left, bottom, span, h)
    end
    x, y = firstX, firstY
    drawAnalogLamp(self, lamps.battery, x, y, step, row, 0, lowerRowCount, charge)
    local index = 1
    if oilOnStrip then
        if lamps.oil == nil then
            lamps.oil = g_overlayManager:createOverlay("ads_DashboardHud.oil", 0, 0, 0, 0)
        end
        drawAnalogLamp(self, lamps.oil, x, y, step, row, index, lowerRowCount, oil)
        index = index + 1
    end
    if hasTransmission then
        drawAnalogLamp(self, lamps.transmission, x, y, step, row, index, lowerRowCount, transmissionColor)
        index = index + 1
    end
    if hasAir then
        drawAnalogLamp(self, getAirRestrictionIcon(self), x, y, step, row, index, lowerRowCount, air and colors.WARNING)
        index = index + 1
    end
    drawAnalogLamp(self, lamps.brakes, x, y, step, row, index, lowerRowCount, brakes)
    if harvestCount > 0 then
        if not colorLcd then
            lamps.threshing = lamps.threshing or newCompactLampOverlay(392, 8, 112, 112)
            drawAnalogLamp(self, lamps.threshing, x, y, step, row, index + 1, lowerRowCount,
                harvestLampColor(self, stage, "threshingFlashStart", inverse, stage == 2 and (not inverse or drumStopped)))
        end
        if harvestCount == 2 then
            lamps.harvestDrive = lamps.harvestDrive or newCompactLampOverlay(392, 8, 112, 112, true)
            drawAnalogLamp(self, lamps.harvestDrive, x, y, step, row, index + (colorLcd and 1 or 2), lowerRowCount,
                harvestLampColor(self, drive, "driveFlashStart", inverse, drive == 2))
        end
        return not inverse and alert == 2
    end
end

-- Test the fault before rendering so lamp checks and blink phases cannot
-- trigger or re-arm the buzzer.
local function isGaugeFault(id, spec, running)
    if id == "oil" then
        return running and oilLampColor(spec, true) ~= nil
    end
    if id == "battery" then return spec.systemVoltageV ~= nil and spec.systemVoltageV < 12 end
    if id == "coolant" then return (spec.engineTemperature or 0) >= COOLANT_CRITICAL end
    return id == "transmission" and (spec.transmissionTemperature or 0) >= TRANSMISSION_CRITICAL
end

local function drawSegmentReading(gauge, x, y, value, color, off, check, fault, lcd, backlit, inverse, fx)
    local colors = ADS_VehiclePerformance.COLORS
    if not off then
        if fault or (gauge.id == "battery" and value > 0.8) then
            color = colors.CRITICAL
        elseif gauge.id == "coolant" and not color and value >= 0.7 then
            color = colors.WARNING
        end
    end
    local readingColor = color
    if check then color = colors.WARNING end
    local critical = color == colors.CRITICAL
    -- Printed segments and empty sockets share a sprite. Keep the warning
    -- banks and the ignition lamp check legible over a translucent panel.
    local alpha = (critical or color == colors.WARNING) and 1 or ADS_Hud.getDashboardAlpha()
    -- A low-end alarm must still have a visible first segment at zero.
    local lit = check and 10 or math.max(critical and 1 or 0, math.floor(value * 10 + 0.5))
    if lcd then
        -- Colour bars have green, amber and red banks. Older displays have
        -- two banks for normal / critical or daylight / backlight.
        local index = lit
        if gauge.numericPressure then
            index = backlit and 23 or 22
        elseif gauge.colorLcd then
            index = lit + (critical and 22 or color == colors.WARNING and 11 or 0)
        elseif (inverse and critical) or (not inverse and backlit) then
            index = lit + 11
        end
        if gauge.lcdBar.a ~= alpha or (inverse and gauge.barDim ~= backlit) then
            gauge.barDim = backlit
            if inverse and backlit then
                gauge.lcdBar:setColor(0.76, 0.65, 0.50, alpha)
            else
                gauge.lcdBar:setColor(1, 1, 1, alpha)
            end
        end
        if gauge.lcdFrame ~= index then
            gauge.lcdBar:setUVs(gauge.lcdUVs[index])
            gauge.lcdFrame = index
        end
        gauge.lcdBar:setPosition(x + gauge.x, y + gauge.y)
        ADS_Hud.renderStarterTint(gauge.lcdBar, fx and fx.backlight)
        return readingColor
    end
    local frame = lit + (critical and 11 or 0)
    if gauge.frame ~= frame then
        gauge.bar:setUVs(gauge.barUVs[frame])
        gauge.frame = frame
    end
    gauge.bar:setPosition(x + gauge.x, y + gauge.y)
    if gauge.bar.a ~= alpha then gauge.bar:setColor(nil, nil, nil, alpha) end
    ADS_Hud.renderStarterTint(gauge.bar, fx and fx.lamp)
    return readingColor
end

function ADS_Hud.getIsDashboardUnpowered(spec)
    return spec.instrumentsOff == true or spec.systemVoltageV == 0
end

function ADS_Hud.getIsDashboardBacklit(vehicle, lostPower)
    -- FS appends brake, reverse and turn signals above the selectable light bits.
    local lights = vehicle.spec_lights
    return not lostPower and lights ~= nil
        and (lights.lightsTypesMask or 0) % ((lights.maxLightStateMask or 0) + 1) ~= 0
end

-- STARTING includes the run-up to idle. Keep its clock beyond the short
-- brightness recovery so a stale electrical crank flag cannot restart the HUD.
function ADS_Hud.updateNativeStart(hud, vehicle, now)
    local motorized = vehicle.spec_motorized
    local deadline = motorized and motorized.motorStartTime
    local start = hud.nativeStart
    if not start or start.vehicle ~= vehicle or start.deadline ~= deadline or now < start.frame then
        local spec = vehicle.spec_AdvancedDamageSystem
        local delay
        -- The motor hook resolves the same release for exhaust and gauges
        -- on both the host and replicas. Keep the estimates for late entry.
        if spec.starterReleaseMs and g_currentMission.time then
            delay = spec.starterReleaseMs - g_currentMission.time
        else
            local roll = spec.exhaustSmoke and spec.exhaustSmoke.coldCatch
            local elapsed = roll and roll.elapsedMs
            if not elapsed and spec.samples and spec.samples.coldStartCatch and ADS_Audio and ADS_Audio.getPlaybackElapsed then
                elapsed = ADS_Audio.getPlaybackElapsed(vehicle, "vehicle.coldStartCatch")
            end
            if elapsed then
                local cue = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE.STARTUP_SOOT.CATCH_AT_MS
                local speed = roll and roll.speed or 1 + ADS_VehiclePerformance.getStarterPitchTarget(vehicle)
                delay = (cue - elapsed) / speed
            else
                local duration = motorized and motorized.motorStartDuration
                delay = ADS_VehiclePerformance.getNativeCrankMs(duration)
                if duration and deadline and deadline > 0 and g_currentMission.time then
                    delay = delay - math.clamp(g_currentMission.time + duration - deadline, 0, duration)
                end
            end
        end
        start = {vehicle = vehicle, deadline = deadline, catchAt = now + delay}
        hud.nativeStart = start
    end
    start.frame = now
    start.caught = now >= start.catchAt
    return start.caught
end

-- Both HUD passes share the compression beat. Never feed presentation values
-- back into the bus, warning thresholds, motor or audio state.
function ADS_Hud.updateStarterHud(hud, vehicle, cranking, motorState, lostPower)
    local spec = vehicle.spec_AdvancedDamageSystem
    local cfg = ADS_Config.HUD.STARTER_HUD
    local fx = hud.starterHud
    local starting = motorState == (MotorState.STARTING or 3)
    if not starting then hud.nativeStart = nil end
    local active = motorState ~= MotorState.ON and (cranking or spec.observedStarter ~= nil or spec.starterVoice ~= nil)
    if not active and not fx then return end
    if cfg.INTENSITY <= 0 or AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        hud.starterHud, hud.nativeStart = nil, nil
        return
    end
    local now = g_time or 0
    if starting and ADS_Hud.updateNativeStart(hud, vehicle, now) then active = false end
    if lostPower then
        hud.starterHud = nil
        return
    end
    if fx and (fx.vehicle ~= vehicle or now < fx.time) then
        hud.starterHud, fx = nil, nil
    end
    if fx and fx.frame == now and fx.cranking == active then return fx end
    if active then
        if not fx or not fx.cranking then
            fx = {vehicle = vehicle, time = now, phase = 0}
            hud.starterHud = fx
        end
        local sound = ADS_Config.COMPONENTS.HARD_START.SOUND
        local voice = spec.starterVoice
        local volts = spec.batteryTerminalVoltageV or spec.systemVoltageV or sound.LOADED_FULL_V
        local weak = math.clamp((sound.LOADED_FULL_V - volts) / (sound.LOADED_FULL_V - sound.LOADED_WEAK_V), 0, 1)
        local rate = 1 + (voice and (voice.loopPitch or voice.basePitch) or -sound.MAX_DROP * weak)
        fx.phase = voice and voice.phase or fx.phase + (now - fx.time) * rate / sound.BEAT_MS
        fx.time = now
        local beat = math.sin(fx.phase * 2 * math.pi)
        local load = math.clamp((sound.REST_FULL_V - volts) / (sound.REST_FULL_V - sound.LOADED_FULL_V), 0.65, 1)
        fx.dip = math.clamp(cfg.INTENSITY * (load * cfg.NORMAL_DIM + weak * (cfg.WEAK_DIM - cfg.NORMAL_DIM)
            + beat * cfg.PULSE_DIM * (1 + 2 * weak)), 0, 0.9)
        -- Deepen only the compression trough, keeping the bright phase and gauge response intact.
        fx.lightDip = math.min(0.9, fx.dip + math.max(0, beat) * cfg.EXTRA_LAMP_DIP * cfg.INTENSITY)
        -- Replicas without a local circuit reading still have the starter cue.
        local starter = spec.electricalConsumers and spec.electricalConsumers.STARTER
        local hard = spec.effectRuntime and spec.effectRuntime.ENGINE_HARD_START_MODIFIER
        local rpm = spec.observedStarter and spec.observedStarter.shaftRpm
            or hard and hard.status == "CRANKING" and (hard.drive and hard.drive.rpm or hard.shaftRpm)
            or starter and starter.isProspective and ADS_Electrical.getCrankRpm(starter.voltageV) or cfg.RPM * rate
        fx.rpm = math.max(0, rpm - beat * cfg.PULSE_RPM * cfg.INTENSITY)
        fx.volts = volts - beat * cfg.PULSE_V * cfg.INTENSITY
    elseif not fx or now - fx.time >= cfg.RECOVERY_MS then
        hud.starterHud = nil
        return
    else
        fx.rpm, fx.volts = nil, nil
    end
    local styles = ADS_Config.HUD
    local index = ADS_Config.resolveHudStyle(vehicle, ADS_Config.getDashboardIndex(spec))
    local year = ADS_Config.HUD_DASHBOARDS[index].year
    local sensitivity = year < styles.SEGMENT_DISPLAY_FIRST_YEAR and 1
        or year < styles.INVERSE_LCD_FIRST_YEAR and cfg.SEGMENT_GAIN
        or year <= styles.CLASSIC_LAST_YEAR and cfg.LCD_GAIN
        or year <= styles.DIGITAL_LAST_YEAR and cfg.TFT_GAIN or cfg.MODERN_GAIN
    local response = sensitivity * (1 - (now - fx.time) / cfg.RECOVERY_MS)^2
    fx.frame, fx.cranking = now, active
    fx.gaugeDip = fx.dip * response
    local brightness = 1 - fx.lightDip * response
    fx.lamp = year < styles.MATRIX_FIRST_YEAR and brightness or nil
    fx.backlight = ADS_Hud.getIsDashboardBacklit(vehicle, lostPower) and brightness or nil
    return fx
end

function ADS_Hud.getDashboardMotorState(vehicle, lostPower)
    local spec = vehicle.spec_AdvancedDamageSystem
    local motorState = vehicle:getMotorState()
    local isMotorOff = lostPower or (motorState == 1 and not spec.isCranking)
    local cranking = motorState == (MotorState.STARTING or 3) or spec.isCranking == true
    return motorState, isMotorOff, cranking
end

-- The centre and sides can draw in either order. Latch a completed check
-- until key-off or loss of supply, even if a running engine stalls.
local function dashboardCheckElapsed(hud, off, ignition, now)
    if off then
        hud.dashboardEnergized, hud.segmentCheckStart = false, nil
    elseif not hud.dashboardEnergized then
        -- nil on entry to a running vehicle, false after a witnessed key-off
        -- or brownout. A quick start can skip both intermediate motor states.
        if ignition or hud.dashboardEnergized == false then hud.segmentCheckStart = now end
        hud.dashboardEnergized = true
    end
    if hud.segmentCheckStart ~= nil then return now - hud.segmentCheckStart end
end

function ADS_Hud:updateSegmentCheck(segmented, hasLamps, off, motorState, cranking, now, dialUsesClock)
    local ignitionCheck = hasLamps and not off and (motorState == 2 or cranking)
    if not segmented then
        -- The centre LCD can have its own lamp test even with mechanical gauges.
        if not dialUsesClock then self.dashboardEnergized, self.segmentCheckStart = not off, nil end
        return false, ignitionCheck
    end
    local elapsed = dashboardCheckElapsed(self, off, ignitionCheck, now)
    return elapsed ~= nil and elapsed >= 0 and elapsed < ADS_Config.HUD.SEGMENT_CHECK_MS, ignitionCheck
end

local startupPair = {loops = 2}
local function finishDashboardStart(hud, vehicle, checking, alert, sound)
    if hud.setupPreview or hud.dashboardStartState ~= "running" or checking then return end
    -- Wait for the cranking loop to stop. The separate engine catch sample
    -- fades into idle for several seconds after the starter has disengaged.
    if not alert and ADS_Audio and ADS_Audio.isPlaying
        and ADS_Audio.isPlaying(vehicle, "vehicle.starterCranking") then return end
    hud.dashboardStartState = "done"
    if not alert and ADS_Audio then
        -- The 1995 recording already contains both pulses.
        ADS_Audio.play(vehicle, sound, sound ~= "vehicle.clusterDouble" and startupPair or nil)
    end
end

function ADS_Hud:drawAnalogGauges(vehicle, off, lostPower, cranking, motorState, meter, x, y)
    if not meter then
        meter = g_currentMission.hud.speedMeter
        x, y = meter.speedBg:getPosition()
        x, y = x + meter.speedGaugeCenterOffsetX, y + meter.speedGaugeCenterOffsetY
    end
    local spec = vehicle.spec_AdvancedDamageSystem
    local year = ADS_Config.getDashboardYear(spec, vehicle)
    local electric = ADS_Config.getDashboardIndex(spec) ~= 1 and AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    local hasLamps = year >= ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR
    local vintage, fahrenheit, highVoltage
    if not hasLamps then
        vintage = year < ADS_Config.HUD.SECTOR_GAUGE_FIRST_YEAR and ivoryDial or sectorDial
        fahrenheit = g_gameSettings:getValue(GameSettings.SETTING.USE_FAHRENHEIT)
        highVoltage = ADS_Electrical and ADS_Electrical.toDisplayVoltage and ADS_Electrical.toDisplayVoltage(vehicle, 12) == 24
    end
    local count, hasTransmission, extraGauge, hydraulicTemperature, hydraulicState, throughput, separateOil =
        classicGaugeCount(self, vehicle, year)
    local sprayer = extraGauge == "sprayLcd"
    local split = extraGauge == "spraySplit"
    local colorLoader = separateOil ~= nil
    local transmissionGauge = hasTransmission and (not colorLoader or separateOil)
    local workOil = colorLoader or extraGauge == "hydraulicTemperature" or (sprayer and count == 5) or (split and count == 6)
    local hydraulicWarning
    if workOil then
        -- Thermal readings arrive independently of the pump telemetry. Never
        -- substitute gearbox heat while a separate tank's reading is pending.
        if separateOil == nil then separateOil = ADS_Consumables.getHydraulicOilKey(vehicle) == "hydraulicOil" end
        if separateOil then
            hydraulicTemperature = spec.hydraulicOilTemperature
        else
            hydraulicTemperature = spec.transmissionTemperature
        end
        if hasLamps then
            hydraulicState, hydraulicWarning = ADS_Hydraulic.getOilTemperatureState(hydraulicTemperature, separateOil)
            if hydraulicState == "COOL" then hydraulicState = nil end
        end
    end
    local colorLcd = hasColorLcd(vehicle)
    local segmented = hasSegmentDisplay(vehicle)
    local lcd = hasLcdDisplay(vehicle)
    local numeric = hasNumericLcd(vehicle)
    local inverse = hasInverseLcd(vehicle)
    local sprayOil = numeric and (sprayer or split) and not electric and not hasDashboardEngineLamp(self, vehicle)
    local backlit = lcd and ADS_Hud.getIsDashboardBacklit(vehicle, lostPower)
    local roundDials = not segmented and year >= ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR
    if self.analogGauges == nil or self.analogLayoutDirty or #self.analogGauges ~= count or self.roundDials ~= roundDials
        or self.segmentDisplay ~= segmented or self.lcdDisplay ~= lcd or self.numericDisplay ~= numeric
        or self.inverseDisplay ~= inverse or self.colorDisplay ~= colorLcd or self.displayTransmission ~= transmissionGauge
        or self.displayThroughput ~= throughput or self.displayExtraGauge ~= extraGauge or self.displaySprayOil ~= sprayOil
        or self.vintageDial ~= vintage or self.dialFahrenheit ~= fahrenheit or self.dialHighVoltage ~= highVoltage then
        self.displaySprayOil, self.roundDials = sprayOil, roundDials
        self:layoutAnalogGauges(count, segmented, lcd, numeric, inverse, colorLcd, transmissionGauge, vintage, fahrenheit, highVoltage, throughput, extraGauge)
    end
    -- Only the controlled vehicle interpolates at render rate. Snap to the
    -- current reading on entry so the previous vehicle never moves the needles.
    local now = g_time or 0
    local fx = self.starterHud
    local weight, voltWeight = 1, 1
    if not segmented and self.analogTime ~= nil and now >= self.analogTime then
        weight = 1 - math.exp(-(now - self.analogTime) / ADS_Config.HUD.ANALOG_NEEDLE_TAU_MS)
        if fx then voltWeight = 1 - math.exp(-(now - self.analogTime) / ADS_Config.HUD.STARTER_HUD.VOLT_TAU_MS) end
    end
    self.analogTime = now
    local check, ignitionCheck = self:updateSegmentCheck(segmented, hasLamps, off, motorState, cranking, now, meter.adsDialUsesStartupClock)
    local colors = ADS_VehiclePerformance.COLORS
    local transmissionActive = hasLamps and hasTransmission and not off
    local levelColor = transmissionActive and getActiveIndicatorColor(vehicle, "transmission", true)
    local transmissionColor = transmissionActive and transmissionLampColor(spec, levelColor)
    local charge
    local buzz = false
    local running = not off and not cranking and motorState == MotorState.ON
    local stopped = not running and not cranking
    if inverse then
        self.clusterSignalSeverity = 0
        -- Includes the overheat protection alarm normally played by the vehicle.
        local warning = running and getActiveIndicatorColor(vehicle, "warning", true)
        if warning and spec.activeIndicators.warning.withoutHarvest ~= nil and harvestIndicatorCount(spec) > 0 then
            warning = spec.activeIndicators.warning.withoutHarvest
        end
        self:syncIndicatorActivation("warning", warning == colors.WARNING or warning == colors.CRITICAL, warning)
        if throughput or split or (workOil and not (colorLoader and transmissionGauge)) then
            -- The shared thermometer already alarms for heat. Keep the independent level switch.
            local alarm = transmissionColor
            if workOil and not separateOil then alarm = levelColor end
            self:syncIndicatorActivation("transmission", running and isTransmissionAlarm(alarm), alarm)
        end
    end
    if segmented and not inverse and running then
        if not self.buzzerFaults then
            self.buzzerFaults = {}
            -- The first running frame can precede the electrical update or
            -- its replication. Entering an already running cab gets no grace.
            if self.voltageRecoveryPending then
                self.buzzerFaults.voltageRecoveryUntil = now + ADS_Config.ELECTRICAL.START_GATE_MS
                self.voltageRecoveryPending = nil
            end
        end
        if extraGauge and extraGauge ~= "noLoad" then
            -- The gearbox has no bar here. Shared oil already sounds at the hydraulic red mark.
            local gearboxHot = hasTransmission and (not workOil or separateOil) and isGaugeFault("transmission", spec, running)
            buzz = gearboxHot and not self.buzzerFaults.transmission
            self.buzzerFaults.transmission = gearboxHot
            if sprayer and numeric and not sprayOil then
                local lowOil = not electric and isGaugeFault("oil", spec, running)
                buzz = buzz or (lowOil and not self.buzzerFaults.oil)
                self.buzzerFaults.oil = lowOil
            end
        end
    else
        self.buzzerFaults = nil
        self.voltageRecoveryPending = segmented and not inverse and (cranking or motorState ~= MotorState.ON)
    end
    local sprayFlow = 0
    local legends = self.activeGaugeLegends
    local legendAlpha = legends and ADS_Hud.getDashboardAlpha()
    for _, gauge in ipairs(self.analogGauges) do
        local legend = legends and legends[gauge.id]
        if legend then
            if legend.a ~= legendAlpha then legend:setColor(nil, nil, nil, legendAlpha) end
            legend:setPosition(x + legend.adsX, y + legend.adsY)
            legend:render()
        end
        -- A manually selected classic panel can be fitted to an EV. Leave
        -- combustion-only instruments at rest rather than reporting faults.
        local mechanical = (vintage and gauge.id == "coolant") or (not segmented and gauge.id == "sprayPressure")
        local pressureReading = (colorLcd or sprayOil) and gauge.id == "oil"
        local unavailable = electric and (gauge.id == "engine" or gauge.id == "coolant" or gauge.id == "oil")
        local idle = (off and not mechanical) or unavailable
        local driveStopped = (gauge.id == "oil" and stopped) or (gauge.id == "engine" and not running)
            or (gauge.id == "hydraulicPressure" and not running)
            or (gauge.id == "sprayPressure" and (cranking or motorState ~= MotorState.ON))
        local target, switchedOn, flow = 0, false, 0
        if vintage and gauge.id == "hydraulicPressure" then
            target = sectorDial.readPressure(gauge, self, vehicle, running)
        elseif gauge.id == "sprayFlow" then
            target = math.min(sprayFlow / ADS_Config.HUD.SPRAY_FLOW_SCALE_LPM, 1)
        elseif not idle and not driveStopped then
            target, switchedOn, flow = gauge.read(spec, hydraulicTemperature, hydraulicWarning, vehicle, self)
        end
        gauge.icon:setPosition(x + gauge.iconX, y + gauge.iconY)
        local fault = not idle and not vintage and (segmented or gauge.id == "oil")
            and isGaugeFault(gauge.id, spec, running)
        local color, drumStopped
        if gauge.id == "oil" then
            -- The generic oil indicator measures quantity, not gallery pressure.
            if fault then color = colors.CRITICAL end
        elseif gauge.id == "sprayPressure" then
            sprayFlow = flow
            if (not lcd or colorLcd) and running and switchedOn and year >= ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR then
                color = ADS_Hud.COLOR_GAME_GREEN
            end
        elseif gauge.id == "throughput" then
            -- A stopped processor has no flow. Only its symbol flashes; zero
            -- delivery must not light the first segment of the loss scale.
            local drum = ADS_VehiclePerformance.getHarvestProcessingFault(spec)
            drumStopped = running and drum and (drum.breakdownProgress or 0) >= ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS
            driveStopped = not running or drumStopped
            if driveStopped then
                target = 0
            elseif target > 0 then
                local loss = spec.harvestState.lossStage
                if loss == 2 then color = colors.CRITICAL elseif loss == 1 then color = colors.WARNING end
            end
            if not drumStopped then self.threshingFlashStart = nil end
        elseif gauge.id == "transmission" then
            color = transmissionColor
        elseif gauge.id == "hydraulicTemperature" then
            if not off then color = colors[hydraulicState] end
            if workOil and segmented then fault = color == colors.CRITICAL end
        elseif not idle and not vintage and gauge.id ~= "hydraulicPressure" and gauge.id ~= "sprayFlow" then
            color = getActiveIndicatorColor(vehicle, gauge.id, true)
        end
        local gaugeCheck = check and not idle and not drumStopped and not (running and (fault or color == colors.CRITICAL))
        if segmented then
            local readingColor = drawSegmentReading(gauge, x, y, target, color, idle, gaugeCheck, fault, lcd, backlit, inverse, fx)
            if gauge.flow and not lostPower then
                local test = off or gaugeCheck
                setNumericTint(gauge.flow, false, backlit, off)
                drawNumericValue(gauge.flow, x, y, test and 888 or math.min(9999, math.floor(flow + 0.5)))
                if numeric then
                    setNumericTint(gauge.pressure, false, backlit, off)
                    drawNumericValue(gauge.pressure, x, y, test and 88 or math.floor(target * sprayDisplay.scaleBar * 10 + 0.5))
                end
            elseif numeric and gauge.digits and not lostPower and not unavailable then
                local value, unit = numericValue(vehicle, spec, gauge.id, target, hydraulicTemperature, stopped or driveStopped, sprayFlow)
                setNumericTint(gauge, inverse, backlit, off)
                if off or gaugeCheck then
                    value = gauge.id == "sprayPressure" and 88 or 888
                end
                drawNumericValue(gauge, x, y, value, unit, inverse and fx and fx.backlight)
            end
            if gauge.id == "coolant" or lcd then color = readingColor end
            if drumStopped then color = harvestLampColor(self, 2, "threshingFlashStart", true, true) end
            -- The oil and harvest alarms follow their actual faults, not the readings.
            if inverse and not pressureReading and gauge.id ~= "throughput" and gauge.id ~= "hydraulicPressure"
                and gauge.id ~= "sprayPressure" and gauge.id ~= "sprayFlow" then
                local data = spec.activeIndicators[gauge.id]
                local active = running and (color == colors.WARNING or color == colors.CRITICAL)
                self:syncIndicatorActivation(gauge.id, active, color, data and data.breakdownSoundSeverity)
            end
            if self.buzzerFaults then
                -- Only filter the audible edge. A persistent low reading must
                -- still trigger once, and a new dip after recovery is a fault.
                if gauge.id == "battery" and self.buzzerFaults.voltageRecoveryUntil then
                    if not fault or now >= self.buzzerFaults.voltageRecoveryUntil then
                        self.buzzerFaults.voltageRecoveryUntil = nil
                    else
                        fault = false
                    end
                end
                if fault and not self.buzzerFaults[gauge.id] then buzz = true end
                self.buzzerFaults[gauge.id] = fault
            end
        else
            local previous = lostPower and not mechanical and target or gauge.position or target
            if fx and not mechanical and not idle and (gauge.id == "coolant" or gauge.id == "transmission"
                or gauge.id == "hydraulicTemperature") then
                target = math.max(0, target - fx.gaugeDip * ADS_Config.HUD.STARTER_HUD.GAUGE_DIP)
            end
            gauge.position = previous + (target - previous) * (fx and gauge.id == "battery" and voltWeight or weight)
            gauge.face:setPosition(x + gauge.x, y + gauge.y)
            ADS_Hud.renderDashboardLayer(gauge.face, false, fx and fx.backlight)
        end
        if hasLamps and gauge.id == "battery" then
            charge = ignitionCheck and colors.CRITICAL or color
            if not inverse then color = nil end
        elseif hasLamps and not off and not pressureReading and not electric and gauge.id == "oil"
            and (ignitionCheck or not spec.engineOilPressureSampled) then
            -- Keep the pressure switch closed until the first reading. This
            -- happens after fault activation so it cannot start the buzzer.
            color = colors.CRITICAL
        end
        if off and not lostPower and not pressureReading and spec.activeIndicators[gauge.id] then
            spec.activeIndicators[gauge.id].isActive = false
        end
        if gauge.id == "oil" and not pressureReading and not vintage and self:isOilLampDark(spec, running and not electric) then
            color = nil
        end
        if vintage then
            -- Symbols are printed on the face and cannot light up.
            if gauge.id ~= "hydraulicPressure" then gauge.icon:setColor(unpack(vintage.ink)) end
        elseif colorLcd then
            if off then
                gauge.icon:setColor(0.75, 0.75, 0.72, lostPower and 0 or 0.3)
            elseif gaugeCheck or color == colors.WARNING or color == colors.CRITICAL
                or (gauge.id == "sprayPressure" and color == ADS_Hud.COLOR_GAME_GREEN) then
                gauge.icon:setColor(unpack(gaugeCheck and colors.WARNING or color))
            else
                local gray = backlit and 0.54 or 0.78
                gauge.icon:setColor(gray, gray, gray, 1)
            end
        elseif inverse and off then
            gauge.icon:setColor(1, 0.73, 0.20, lostPower and 0 or 0.3)
        elseif inverse and workOil and gauge.id == "hydraulicTemperature" and running and not gaugeCheck and color == colors.WARNING then
            gauge.icon:setColor(unpack(self:applyIndicatorBlink(gauge.id, ADS_Hud.getInverseColor(backlit))))
        elseif inverse and ((gaugeCheck and gauge.id ~= "oil") or color ~= colors.CRITICAL) then
            gauge.icon:setColor(unpack(ADS_Hud.getInverseColor(backlit)))
        elseif color then
            gauge.icon:setColor(unpack(color))
        elseif numeric or gauge.flow then
            gauge.icon:setColor(0.08, 0.09, 0.05, off and 0.4 or 1)
        else
            gauge.icon:setColor(1, 1, 1, off and 0.45 or 0.9)
        end
        if not (lcd and (lostPower or unavailable)) then
            ADS_Hud.renderStarterTint(gauge.icon, fx and (not vintage and color and fx.lamp or fx.backlight))
        end
        if not segmented then
            local needle = gauge.needle
            local sweep = vintage and vintage.sweep or 210
            needle:setPosition(x + gauge.x, y + gauge.y - (vintage and vintage.pivotDrop * needle.height or 0))
            needle:setRotation(math.rad(sweep * (0.5 - gauge.position)), needle.width * 0.5, needle.height * 0.5)
            ADS_Hud.renderStarterTint(needle, fx and fx.backlight)
        end
    end
    if meter.adsBrandedCenterY then
        if not lostPower and (vehicle:getServiceInterval() or 0) > 0
            and ADS_Hud.getIsIndicatorFitted(self.indicators.service, spec, vehicle) then
            local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(vehicle)
            self:drawServiceIntervalReadout(meter.adsBrandedCenterX, meter.adsBrandedCenterY,
                elapsed, interval, off and ADS_Hud.DASHBOARD_ARC.previewAlpha or 1, true)
        end
    elseif lcd then
        self:drawServiceLcd(vehicle, x, y, backlit, lostPower, inverse, check)
    else
        self:drawServiceDrums(vehicle, x, y, now)
    end
    if hasLamps then
        local fan = not off and self:updateFanReversalLamp(vehicle, true)
        local message, id = self:updatePreheatLamp(vehicle, lostPower or cranking, true)
        buzz = self:drawAnalogLamps(vehicle, meter, off, charge, running, hasTransmission, transmissionColor,
            backlit, check, electric, id or "fanReversal", message or fan) or buzz
    elseif meter.adsAnalogHeaders then
        -- Replay only headers requested by vanilla this frame, in their live slots.
        if meter.adsVintagePanel then
            ADS_SpeedMeter.drawHeaders(meter)
        else
            if meter.adsGearHeader then meter.gearIcon:adsHeaderOriginalRender() end
            if meter.adsFuelHeader then meter.fuelIcon:adsHeaderOriginalRender() end
        end
        if meter.adsRepairHeader then meter.repairIcon:adsFuelOriginalRender() end
    end
    if buzz and not self.setupPreview and ADS_Audio ~= nil then
        if self.dashboardStartState == "running" then self.dashboardStartState = "done" end
        local sound = numeric and "vehicle.clusterDouble" or lcd and "vehicle.clusterPiezo" or "vehicle.clusterBuzzer"
        ADS_Audio.play(vehicle, sound)
    end
    if inverse then
        local severity = self.clusterSignalSeverity
        self.clusterSignalSeverity = nil
        if severity > 0 and not self.setupPreview and ADS_Audio ~= nil then
            if colorLcd then
                ADS_Audio.play(vehicle, severity == 2 and "vehicle.clusterColorCritical" or "vehicle.clusterColorWarning")
            else
                ADS_Audio.play(vehicle, severity == 2 and "vehicle.clusterCritical" or "vehicle.clusterWarning")
            end
        end
        finishDashboardStart(self, vehicle, check, severity > 0 or message,
            colorLcd and "vehicle.clusterColorWarning" or "vehicle.clusterWarning")
    elseif numeric then
        local recovering = self.buzzerFaults and self.buzzerFaults.voltageRecoveryUntil ~= nil
        finishDashboardStart(self, vehicle, check or recovering, message, "vehicle.clusterDouble")
    end
end

function road.startupProgress(elapsed)
    local duration = ADS_Hud.DASHBOARD_ARC.startupSweepDuration
    if not elapsed or elapsed < 0 or elapsed > math.ceil(duration) then return nil end
    local t = math.min(elapsed / duration, 1)
    return t * t * (3 - 2 * t)
end

-- The centre queues these layers until the service bezel has been drawn.
local function finishDashboardDial(meter, running, off)
    local dial = meter.adsDigitalDial
    if dial then
        -- A long or failed crank must not consume the sweep. Entering a running
        -- vehicle or restoring its instrument power is not an engine start.
        local now = g_time or 0
        if not running then
            dial.sweepStart = nil
            -- Ignore native STARTING RPM and clear any trail left by a quick restart.
            dial.target, dial.position, dial.lag = 0, 0, 0
            if not dial.lostPower then dial.sweepPending = true end
        elseif dial.sweepPending then
            dial.sweepPending, dial.sweepStart = nil, now
        end
        local progress
        if dial.sweepStart then
            progress = road.startupProgress(now - dial.sweepStart)
            if not progress then dial.sweepStart = nil end
        end
        ADS_SpeedMeter.drawDigitalArc(dial, progress, off)
        meter.adsDigitalDial = nil
    elseif meter.adsDashboardNeedle then
        meter.adsDashboardNeedle:render()
        meter.adsDashboardNeedle = nil
    end
end

local DASHBOARD_WHITE = {1, 1, 1, 1}

-- Only storage survives the frame. The active list changes with the vehicle,
-- fitted sensors and ignition state, including frames with no readings.
local function beginDashboardFrame(hud)
    local frame = hud.dashboardFrame
    if not frame then
        frame = {visible = {}, hot = {}, rows = {}, pool = {}}
        hud.dashboardFrame = frame
    end
    for key in pairs(frame.visible) do frame.visible[key] = nil end
    for key in pairs(frame.hot) do frame.hot[key] = nil end
    for i = #frame.rows, 1, -1 do frame.rows[i] = nil end
    return frame
end

local function addDashboardReading(frame, indicator, value, decimals, unit, color)
    local index = #frame.rows + 1
    local reading = frame.pool[index]
    if not reading then
        reading = {}
        frame.pool[index] = reading
    end
    frame.rows[index] = reading
    reading.indicator, reading.name = indicator, indicator.name
    reading.value, reading.decimals, reading.unit, reading.color = value, decimals, unit, color
    -- A slot can move from a combustion gauge to hydraulics or back.
    reading.text, reading.digits, reading.alpha, reading.unitOffset = nil, nil, nil, nil
    reading.caption, reading.captionColor, reading.captionAlpha = nil, nil, nil
    reading.maxText, reading.suffixColor, reading.progress, reading.fillColor = nil, nil, nil, nil
    reading.combined, reading.pressure, reading.sectionColor, reading.warning = nil, nil, nil, nil
    reading.demand, reading.maxValue, reading.harvest, reading.lossText = nil, nil, nil, nil
    return reading
end

-- Evaluate live lamps even when their readings are hidden. Keep this helper
-- outside drawDashboard to avoid capturing the vehicle and its state every frame.
local function calculateIndicatorTargetColor(hud, id, isMotorOff, running, isElectric, hasTransmissionTemp, isServiceOverdue)
    local vehicle = hud.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_VehiclePerformance.COLORS
    if isMotorOff then
        local activeData = spec.activeIndicators[id]
        if activeData then activeData.isActive = false end
        return colors.DEFAULT
    end

    local targetColor = getActiveIndicatorColor(vehicle, id, true) or colors.DEFAULT
    if id == hud.indicators.warning.name and AdvancedDamageSystem.hasCVTAddon(vehicle)
        and vehicle.spec_CVTaddon ~= nil then
        local spec_CVTaddon = vehicle.spec_CVTaddon

        if targetColor == colors.DEFAULT and (spec_CVTaddon.forDBL_warndamage == 1 or spec_CVTaddon.forDBL_warnheat == 1 or spec_CVTaddon.forDBL_highpressure == 1) then
            targetColor = colors.WARNING
        end
        if targetColor == colors.WARNING and (spec_CVTaddon.forDBL_critdamage == 1 or spec_CVTaddon.forDBL_critheat == 1) then
            targetColor = colors.CRITICAL
        end
    end

    if id == hud.indicators.oil.name then
        targetColor = oilLampColor(spec, running, targetColor) or colors.DEFAULT
    elseif id == hud.indicators.battery.name and not running and not isElectric then
        -- With ignition on and no alternator drive the charge lamp
        -- is a control light. The voltage readout still follows the bus.
        targetColor = colors.CRITICAL
    elseif id == hud.indicators.coolant.name and spec.engineTemperature ~= nil then
        if spec.engineTemperature >= COOLANT_CRITICAL then
            targetColor = colors.CRITICAL
        elseif targetColor == colors.DEFAULT and spec.engineTemperature > 99 then
            targetColor = colors.WARNING
        elseif targetColor == colors.DEFAULT and spec.engineTemperature < ADS_Config.FACTORS.COLD_ENGINE.TEMPERATURE_THRESHOLD then
            targetColor = colors.COOL
        end
    elseif id == hud.indicators.transmission.name and hasTransmissionTemp then
        targetColor = transmissionLampColor(spec, targetColor)
    end

    if id == hud.indicators.service.name and isServiceOverdue then
        targetColor = colors.WARNING
    end
    return targetColor
end

-- Harvesters use the same physical cell anchors and opacity as the
-- standard cluster. The speedometer skin has no role in selecting these rows.
local harvestDisplay = {
    outletFaults = {
        auger = "UNLOADING_AUGER_MALFUNCTION", conveyor = "UNLOADING_CONVEYOR_FAILURE",
        blower = "FORAGE_DISCHARGE_UNIT_FAILURE", tipper = "HOPPER_UNLOADING_MECHANISM_FAILURE",
        module = "COTTON_MODULE_UNLOADING_MECHANISM_FAILURE"
    }
}

function harvestDisplay.isStopped(spec, profile)
    local faults = spec.activeBreakdowns
    if not faults or not next(faults) then return false end
    local unit = ADS_VehiclePerformance.getHarvestProcessingFault(spec)
    local drive = faults.HARVEST_DRIVE_FAILURE
    local outlet = faults[harvestDisplay.outletFaults[profile.unloading]]
    local module = profile.unloading == "module" and faults.COTTON_MODULE_HANDLING_UNIT_FAILURE
    local stop = ADS_Config.COMPONENTS.HARVEST.TERMINAL_PROGRESS
    return (unit and (unit.breakdownProgress or 0) >= stop)
        or (drive and (drive.breakdownProgress or 0) >= stop)
        or (outlet and (outlet.breakdownProgress or 0) >= stop)
        or (module and (module.breakdownProgress or 0) >= stop)
end

function harvestDisplay.draw(hud, frame, slot, posX, posY, starting, symbol, value, caption, stage)
    local icons = hud.harvestIcons
    if not icons then
        local dir = hud.modDirectory .. "images/icons/workshop/workshop_performance_"
        icons = {
            crop = newCompactLampOverlay(392, 8, 112, 112),
            area = Overlay.new(dir .. "harvest_speed.dds", 0, 0, 0, 0),
            unload = Overlay.new(dir .. "unloading_speed.dds", 0, 0, 0, 0)
        }
        hud.harvestIcons = icons
    end
    local colors, arc = ADS_VehiclePerformance.COLORS, ADS_Hud.DASHBOARD_ARC
    local warning = stage == 2 and colors.CRITICAL or stage == 1 and colors.WARNING
    local tint = warning or starting and colors.WARNING
    hud:drawDashboardCellAccent(slot.name, tint or arc.inactiveColor, posX, posY, hud.dashboardAccented)
    if hud.matrixDisplay and not icons[symbol].adsOriginal then
        matrixSymbols.bind(hud, icons, symbol, symbol)
    end
    local icon = icons[symbol]
    local size = slot.workIconSize
    local x, y = slot.workIconX, slot.workIconY
    if caption then
        frame.visible[slot.name] = true
        local decimals = value and value >= 100 and 0 or 1
        local white = hud.matrixDisplay and arc.matrixWhite or hud.framedDigital and arc.digitalWhite or DASHBOARD_WHITE
        local reading = addDashboardReading(frame, slot, value, decimals, "", warning or white)
        reading.caption, reading.harvest = caption, true
        if symbol == "crop" and not hud.matrixDisplay then
            local efficiency = value > 0 and harvestEfficiency(hud.vehicle.spec_AdvancedDamageSystem) or 0
            if hud.gaugeStyle then
                reading.progress = efficiency
            else
                hud:drawDashboardRing(hud.workRing, posX, posY, efficiency, warning or arc.ringColors.normal)
            end
            if not hud.framedDigital and warning and value > 0 then
                -- Grade before rounding on the server. Round only the label
                -- here, allowing for floating-point error at half a percent.
                local loss = math.floor((1 - efficiency) * 100 + 0.5 + 1e-9)
                if slot.lossPercent ~= loss then
                    slot.lossPercent, slot.lossText = loss, string.format("-%d%%", loss)
                end
                reading.lossText = slot.lossText
            end
        end
    else
        -- Discrete unload cycles have no continuous flow to measure.
        local inset = (size - arc.emptySlotDotSize) * 0.5
        x, y = slot.emptyDotOffsetX - hud:scalePixelToScreenWidth(inset), slot.emptyDotOffsetY - hud:scalePixelToScreenHeight(inset)
    end
    if hud.matrixDisplay then
        if caption then
            matrixSymbols.position(icon, posX + slot.matrixX, posY + slot.matrixY)
        else
            matrixSymbols.position(icon, posX + x + hud:scalePixelToScreenWidth(size * 0.5),
                posY + y + hud:scalePixelToScreenHeight(size * 0.5))
        end
    else
        icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
        icon:setPosition(posX + x, posY + y)
    end
    icon:setColor(unpack(tint or hud.framedCluster and arc.matrixIcon or arc.inactiveColor))
    icon:render()
end

function harvestDisplay.drawWork(hud, frame, posX, posY, starting, running, state)
    local slot = hud.matrixDisplay and hud.hydraulicIndicators.hydraulicPressure or hud.hydraulicIndicators.hydraulicFlow
    if running and state.unloadingCycle then
        harvestDisplay.draw(hud, frame, slot, posX, posY, starting, "unload", nil, nil, state.unloadingStage)
    elseif running and state.unloadingLps ~= nil then
        harvestDisplay.draw(hud, frame, slot, posX, posY, starting, "unload",
            ADS_Units.convert(state.unloadingLps, "l/s"), ADS_Units.isMetric() and "L/s" or "gal/s", state.unloadingStage)
    else
        local area = state.areaHaH
        if not running then area = 0 end
        harvestDisplay.draw(hud, frame, slot, posX, posY, starting, "area",
            area and ADS_Units.convert(area, "ha/h"), ADS_Units.isMetric() and "ha/h" or "ac/h", running and state.workSpeedStage)
    end
end

function sprayDisplay.drawGauge(hud, frame, slot, icon, posX, posY, starting, active, value, decimals, caption, progress)
    local arc = ADS_Hud.DASHBOARD_ARC
    local test = starting and ADS_VehiclePerformance.COLORS.WARNING
    hud:drawDashboardCellAccent(slot.name, test or arc.inactiveColor, posX, posY, hud.dashboardAccented)
    local size, x, y = arc.iconSize, slot.sprayX, slot.sprayY
    if hud.gaugeStyle then
        size = slot.workIconSize
    elseif progress ~= nil then
        hud:drawDashboardRing(hud.workRing, posX, posY, progress,
            hud.brandedDashboard and ADS_Hud.BRANDED.green or arc.ringColors.normal)
        size, x, y = slot.workIconSize, slot.workIconX, slot.workIconY
    end
    if hud.matrixDisplay then
        matrixSymbols.position(icon, posX + slot.matrixX, posY + slot.matrixY)
    else
        icon:setDimension(hud:scalePixelValuesToScreenVector(size, size))
        icon:setPosition(posX + x, posY + y)
    end
    local neutral = (hud.framedCluster or progress ~= nil) and arc.matrixIcon or arc.inactiveColor
    icon:setColor(unpack(test or active and ADS_Hud.COLOR_GAME_GREEN or neutral))
    icon:render()
    frame.visible[slot.name] = true
    local white = hud.matrixDisplay and arc.matrixWhite or hud.framedDigital and arc.digitalWhite or DASHBOARD_WHITE
    local reading = addDashboardReading(frame, slot, value, decimals, "", white)
    reading.caption = caption
    if hud.brandedDashboard then
        reading.progress = progress or value / ADS_Units.convert(sprayDisplay.scaleBar, "bar")
    end
end

-- A sprayer without an ECU puts this gauge in the load slot. The pressure
-- sensor and the warning switch keep the same units, blink and alarm rules.
function ADS_Hud:drawOilPressureGauge(frame, slot, posX, posY, stopped, lowPressure, starting, white)
    local spec = self.vehicle.spec_AdvancedDamageSystem
    local arc, colors = ADS_Hud.DASHBOARD_ARC, ADS_VehiclePerformance.COLORS
    local oil, decimals, unit = ADS_Hud.getOilPressureReading(spec, stopped)
    local lit = lowPressure and not self:isOilLampDark(spec, true)
    local tint = lit and colors.CRITICAL or starting and not lowPressure and colors.WARNING or arc.inactiveColor
    self:drawDashboardCellAccent(slot.name, tint, posX, posY, self.dashboardAccented)
    local icon = self.oilPressureIndicator.icon
    if self.matrixDisplay then
        matrixSymbols.position(icon, posX + slot.matrixX, posY + slot.matrixY)
    else
        icon:setPosition(posX + (slot.oilX or slot.offsetX), posY + (slot.oilY or slot.offsetY))
    end
    icon:setColor(unpack(tint == arc.inactiveColor and (self.gaugeStyle and self.gaugeStyle.icon or self.framedCluster and arc.matrixIcon) or tint))
    icon:render()
    frame.visible[slot.name] = true
    local reading = addDashboardReading(frame, slot, oil, decimals, "", lowPressure and colors.CRITICAL or white)
    reading.name, reading.caption = "oilPressure", unit
end

function ADS_Hud:drawDashboard()
    if self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystem == nil or self.vehicle:getIsADSExcluded() then
        return
    end

    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_VehiclePerformance.COLORS
    local lostPower = ADS_Hud.getIsDashboardUnpowered(spec)
    local motorState, isMotorOff, cranking = ADS_Hud.getDashboardMotorState(vehicle, lostPower)
    ADS_Hud.updateStarterHud(self, vehicle, cranking, motorState, lostPower)
    local classic = ADS_Config.usesClassicDashboard(vehicle)
    local running = not isMotorOff and not cranking and motorState == MotorState.ON
    -- Only a witnessed start arms the tone. The visual check can restart
    -- on a brownout, but entering a running cab or restoring power stays quiet.
    if motorState == 1 and not cranking then
        self.dashboardStartState = "off"
    elseif self.dashboardStartState == nil or self.dashboardStartState == "off" then
        local witnessed = self.dashboardStartState == "off" or motorState == 2 or cranking
        self.dashboardStartState = witnessed and not lostPower and (not classic or hasNumericLcd(vehicle))
            and roadPanelType(spec) ~= "car" and "armed" or "done"
    end
    if self.dashboardStartState == "armed" and running then
        self.dashboardStartState = "running"
    elseif self.dashboardStartState == "running" and not running then
        self.dashboardStartState = "done"
    end
    local arc = ADS_Hud.DASHBOARD_ARC
    local readingAlpha = isMotorOff and arc.previewAlpha or 1
    local meter = self.setupPreview and self or g_currentMission.hud.speedMeter
    local speedBgX, speedBgY = meter.speedBg:getPosition()
    local posX = speedBgX + meter.speedGaugeCenterOffsetX
    local posY = speedBgY + meter.speedGaugeCenterOffsetY
    -- Render the light segments before the gauges reuse their overlays.
    if ADS_Hud.getHasLightArc(vehicle) then self:drawLightArc(vehicle, posX, posY, lostPower) end
    if classic then
        self:drawAnalogGauges(vehicle, isMotorOff, lostPower, cranking, motorState, meter, posX, posY)
    end
    local elapsed = (not classic or meter.adsDigitalDial)
        and dashboardCheckElapsed(self, isMotorOff, motorState == 2 or cranking, g_time or 0)
    self.dashboardStartupProgress = road.startupProgress(elapsed)
    local isStarting = self.dashboardStartupProgress ~= nil

    if classic then
        finishDashboardDial(meter, running, isMotorOff)
        return
    end
    local matrix = ADS_Config.usesMatrixDashboard(vehicle)
    local digital = ADS_Config.usesFramedDigitalDashboard(vehicle)
    local band, tractor = road.gauges(self, vehicle, matrix, digital)
    local loader = band and band.kind == "loader"
    local car = band and band.kind == "car"
    if self.activeRoadGauges ~= band or band and band.dirty
        or (self.brandedDashboard == true) ~= ADS_Hud.BRANDED.isSelected(vehicle, "dashboard")
        or self.brandedDashboard and self.gaugeStyle ~= ADS_Hud.BRANDED.getProfile(vehicle, "dashboard")
        or self.pairedRingSize ~= road.pairedRingSize(vehicle, matrix, band)
        or (self.matrixDisplay == true) ~= matrix or (self.framedDigital == true) ~= digital then
        self:storeScaledValues()
    end
    self.analogTime, self.buzzerFaults, self.voltageRecoveryPending = nil, nil, nil
    self.drumAlert, self.driveAlert = nil, nil
    if self.serviceDrums then self.serviceDrums.value = nil end
    if lostPower then
        -- Keep the physical bezels. Do not query or print electronic telemetry.
        self.hydraulicSmoothing, self.oilFlashStart = nil, nil
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        if self.indicatorRuntime and next(self.indicatorRuntime) then self.indicatorRuntime = {} end
        if matrix or self.framedDigital then
            self:drawDashboardStatus(meter, nil)
            if not meter.adsBrandedCenterY and (vehicle:getServiceInterval() or 0) > 0
                and ADS_Hud.getIsIndicatorFitted(self.indicators.service, spec, vehicle) then
                self:drawServiceIntervalReadout(posX, posY)
            end
        end
        finishDashboardDial(meter, false, true)
        return
    end
    local activeIndicators = spec.activeIndicators
    local hoursSinceMaintenance = vehicle:getServiceIntervalElapsedHours() or 0
    local maintenanceInterval = vehicle:getServiceInterval() or 0
    local isServiceOverdue = maintenanceInterval > 0 and hoursSinceMaintenance > maintenanceInterval
    local isElectric = AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    -- A plain manual gearbox has no transmission oil lamp or temperature gauge.
    -- Hidden indicators still update their state while the engine is running.
    local transmissionFitted = ADS_Hud.getIsIndicatorFitted(self.indicators.transmission, spec, vehicle)
    -- A full tractor layout already confirmed both the transmission and pump.
    local hasTransmissionTemp = band and band.transmission or not band
        and (tractor or (transmissionFitted or not isMotorOff) and hasTransmissionSensor(vehicle))
    local hasTransmissionLamp = transmissionFitted and hasTransmissionTemp
    local framed = matrix or self.framedDigital
    local profile = spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.harvestProfile
    local harvest = not loader and (not band or band.field) and profile and ADS_Config.HARVEST_PROCESSING_FAULTS[profile.processing] and spec.harvestState
    local sprayer = (not band or band.kind == "sprayer") and not harvest and not isElectric
        and spec.adsVehicleCapabilities and spec.adsVehicleCapabilities.isSelfPropelledSprayer
    -- The native drive switch is also available on remote clients. It stays
    -- engaged on headlands, where the material flow can briefly fall to zero.
    local harvestWork = harvest and (matrix or band and not band.hydraulics
        or running and (harvest.unloadingCycle or harvest.unloadingLps ~= nil or vehicle.getIsTurnedOn and vehicle:getIsTurnedOn()))
    local transmissionAlert

    -- The engine lamp and its load reading come with an engine control unit and only with it.
    local hasEngineLamp = band and band.engine
    if not band then hasEngineLamp = hasDashboardEngineLamp(self, vehicle) end
    local oilFirst = sprayer and not hasEngineLamp

    if not meter.adsDashboardNeedle and not meter.adsDigitalDial then meter.speedTextSize = self:scalePixelToScreenHeight(43) end

    -- Combustion readings drawn this frame. Electric vehicles have none of
    -- these; their hydraulic instruments remain independent. Engine load and
    -- transmission temperature go with their lamps; coolant and battery
    -- readings stay even when the lamp is too new for the vehicle.
    local frame = beginDashboardFrame(self)
    local isReadingVisible = frame.visible
    local showTransmissionTemp = not isElectric and hasTransmissionLamp and not harvest and not sprayer
        and not (band and band.sharedOil)
    if not isElectric then
        isReadingVisible.engine = not car and hasEngineLamp and ADS_Hud.getIndicatorHasReading("engine")
        isReadingVisible.coolant = true
        isReadingVisible.battery = true
        isReadingVisible.transmission = showTransmissionTemp
    end
    local hasServiceInterval = maintenanceInterval > 0 and ADS_Hud.getIsIndicatorFitted(self.indicators.service, spec, vehicle)
    local lowOilPressure = not isElectric and running and ADS_VehiclePerformance.getOilPressureWarning(spec)
    local fanReversalColor = not isMotorOff and self:updateFanReversalLamp(vehicle, lowOilPressure) or nil
    local preheatColor, preheatId = self:updatePreheatLamp(vehicle, cranking or isStarting)
    local status = ADS_Hud.DASHBOARD_STATUS
    local sharedPriorities = status.priorities
    local sharedId, sharedColor, sharedPriority = "warning", status.inactiveColor, 0
    -- As with the other lamps, a higher-priority label must not re-arm
    -- the sound while the same restriction remains active.
    local airWarning = (not band or band.field) and not isElectric and running and isAirRestrictionLampLit(spec)
    local startupAlert = airWarning or preheatColor or fanReversalColor
    local criticalStatus = false
    if framed then self.clusterSignalSeverity = 0 end
    self:syncIndicatorActivation("air", airWarning, colors.WARNING)
    if preheatColor ~= nil then
        sharedId, sharedColor, sharedPriority = preheatId, preheatColor, sharedPriorities.preheat
    elseif fanReversalColor ~= nil then
        sharedId, sharedColor, sharedPriority = "fanReversal", fanReversalColor, sharedPriorities.fanReversal
    elseif airWarning then
        sharedId, sharedColor, sharedPriority = "air", colors.WARNING, sharedPriorities.air
    end
    -- Reused per frame: which cells already drew their arc segment.
    local accented = self.dashboardAccented or {}
    self.dashboardAccented = accented
    for slotIndex in pairs(accented) do accented[slotIndex] = nil end

    local hotReadingColors = frame.hot
    for hudIndicatorId, hudIndicatorData in pairs(self.indicators) do
        local icon = hudIndicatorData.icon
        local targetColor = calculateIndicatorTargetColor(self, hudIndicatorId, isMotorOff, running, isElectric,
            hasTransmissionTemp, isServiceOverdue)
        local isIndicatorVisible = ADS_Hud.getIsIndicatorFitted(hudIndicatorData, spec, vehicle)

        if hudIndicatorId == self.indicators.coolant.name or hudIndicatorId == self.indicators.oil.name then
            isIndicatorVisible = isIndicatorVisible and not isElectric
        elseif hudIndicatorId == self.indicators.transmission.name then
            isIndicatorVisible = hasTransmissionLamp
        elseif hudIndicatorId == self.indicators.engine.name then
            isIndicatorVisible = hasEngineLamp
        elseif hudIndicatorId == "warning" and harvest and running and harvestDisplay.isStopped(spec, profile) then
            targetColor = colors.CRITICAL
        end

        local hiddenGauge = band and arc.slotOf[hudIndicatorId] and not band.slotOf[hudIndicatorId]
            or sprayer and hudIndicatorId == "transmission"
            or oilFirst and hudIndicatorId == "engine"
        if not hiddenGauge then matrixSymbols.placeGauge(hudIndicatorData, posX, posY) end
        icon:setVisible(isIndicatorVisible or isReadingVisible[hudIndicatorId] == true)

        -- Lamp tests are visual only. Real critical warnings stay live even
        -- during a fast start or a reboot with the engine already running.
        local urgent = running and targetColor == colors.CRITICAL
        local testing = isStarting and not urgent and hudIndicatorId ~= self.indicators.service.name
        local shouldActivateIndicator = isIndicatorVisible and running and hudIndicatorId ~= self.indicators.service.name
            and (targetColor == colors.WARNING or urgent)
        if shouldActivateIndicator then startupAlert = true end
        local activeData = activeIndicators[hudIndicatorId]
        self:syncIndicatorActivation(hudIndicatorId, shouldActivateIndicator, targetColor,
            activeData and activeData.breakdownSoundSeverity)

        -- The pressure switch stays visible until the first sample. This
        -- control light alone must never trigger a fault sound or blink.
        if hudIndicatorId == "oil" and running and not spec.engineOilPressureSampled and not lowOilPressure then
            targetColor = colors.CRITICAL
        end
        local displayColor = testing and colors.WARNING or self:applyIndicatorBlink(hudIndicatorId, targetColor)
        if hudIndicatorId == "oil" and self:isOilLampDark(spec, running) then
            displayColor = colors.DEFAULT
        end
        if not testing and (displayColor == colors.WARNING or displayColor == colors.CRITICAL) then
            hotReadingColors[hudIndicatorId] = displayColor
        end
        local isBlinkOff = displayColor == colors.DEFAULT and targetColor ~= colors.DEFAULT
        if displayColor == colors.DEFAULT then displayColor = ADS_Hud.DASHBOARD_ARC.inactiveColor end

        -- Displaced gauges still compete for GENERAL and keep their own alarms.
        local statusId = hiddenGauge and "warning" or hudIndicatorId
        if harvest and hudIndicatorId == "transmission" then
            if shouldActivateIndicator then transmissionAlert = targetColor end
        elseif sharedPriorities[statusId] ~= nil then
            -- Selection is by indication priority, including during a dark
            -- blink phase. Continue evaluating every hidden lamp and sound.
            local priority = sharedPriorities[statusId]
            local isActive = targetColor ~= colors.DEFAULT and targetColor ~= colors.COOL
            if isIndicatorVisible and isActive and ((urgent and not criticalStatus)
                or (urgent == criticalStatus and priority > sharedPriority)) then
                criticalStatus = urgent
                sharedId, sharedColor, sharedPriority = statusId, isBlinkOff and status.blinkOffColor or displayColor, priority
            end
        else
            if ADS_Hud.DASHBOARD_ARC.slotOf[hudIndicatorId] ~= nil then
                local isIconShown = isIndicatorVisible or isReadingVisible[hudIndicatorId] == true
                self:drawDashboardCellAccent(hudIndicatorId, isIconShown and displayColor or nil, posX, posY, accented)
            end
            icon:setColor(unpack(displayColor == arc.inactiveColor and (self.gaugeStyle and self.gaugeStyle.icon or self.framedCluster and arc.matrixIcon) or displayColor))
            ADS_Hud.renderStarterTint(icon, isIndicatorVisible and self.starterHud and self.starterHud.lamp)
        end

        if not hiddenGauge and not isIndicatorVisible and isReadingVisible[hudIndicatorId] ~= true
            and not (harvest and hudIndicatorId == "transmission") then
            drawEmptyGauge(self, hudIndicatorData, posX, posY)
        end
    end

    if isStarting and not criticalStatus then sharedId, sharedColor = "warning", colors.WARNING end
    -- On harvesters wait for the raw hydraulic pressure warning below.
    if not harvest then self:drawDashboardStatus(meter, sharedId, sharedColor) end

    if hasServiceInterval then
        local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(vehicle)
        self:drawServiceIntervalReadout(meter.adsBrandedCenterX or posX, meter.adsBrandedCenterY or posY,
            elapsed, interval, readingAlpha, meter.adsBrandedCenterY ~= nil)
    end
    finishDashboardDial(meter, running, isMotorOff)

    local engineTemp, transTemp, systemVoltageV = spec.engineTemperature, spec.transmissionTemperature, spec.systemVoltageV
    local motorLoad = running and math.min(spec.dynamicMotorLoad or 0, 1) or 0

    local tempSign = "°C"

    if g_gameSettings:getValue(GameSettings.SETTING.USE_FAHRENHEIT) then
        engineTemp = engineTemp ~= nil and engineTemp * 1.8 + 32 or nil
        transTemp = transTemp ~= nil and transTemp * 1.8 + 32 or nil
        tempSign = "°F"
    end

    local displaySystemVoltageV = ADS_Electrical ~= nil and ADS_Electrical.toDisplayVoltage ~= nil
        and ADS_Electrical.toDisplayVoltage(vehicle, systemVoltageV)
        or systemVoltageV

    local white = matrix and arc.matrixWhite or self.framedDigital and arc.digitalWhite or DASHBOARD_WHITE
    local batteryVoltageTextColor = white
    if systemVoltageV ~= nil and systemVoltageV < 12 then
        batteryVoltageTextColor = colors.WARNING
    end

    local motorLoadTextColor = white
    if motorLoad > ADS_Config.FACTORS.ENGINE_LOAD.LOAD_THRESHOLD then
        motorLoadTextColor = colors.WARNING
    end

    local valueTexts = frame.rows
    if isReadingVisible.engine then
        local load = addDashboardReading(frame, self.indicators.engine, math.max(motorLoad * 100, 0), 0,
            matrix and "%" or "", motorLoadTextColor)
        load.progress = motorLoad
    elseif oilFirst then
        self:drawOilPressureGauge(frame, self.indicators.engine, posX, posY, not running and not cranking,
            lowOilPressure, isStarting, white)
    end
    if not isElectric then
        addDashboardReading(frame, self.indicators.coolant, engineTemp, 0, tempSign, hotReadingColors.coolant or white)
    end
    if sprayer then
        if not self.sprayIcons then
            self.sprayIcons = {pressure = sprayDisplay.newIcon(self, "sprayPressure"), flow = sprayDisplay.newIcon(self, "sprayFlow")}
        end
        if matrix and not self.sprayIcons.pressure.adsOriginal then
            matrixSymbols.bind(self, self.sprayIcons, "pressure", "sprayPressure")
            matrixSymbols.bind(self, self.sprayIcons, "flow", "sprayFlow")
        end
        local bar, switchedOn, flow = 0, false, 0
        if running then bar, switchedOn, flow = ADS_VehicleState.getSprayPressureBar(vehicle) end
        local metric = ADS_Units.isMetric()
        sprayDisplay.drawGauge(self, frame, self.oilPressureIndicator, self.sprayIcons.pressure, posX, posY,
            isStarting, switchedOn, ADS_Units.convert(bar, "bar"), metric and 1 or 0, metric and "bar" or "psi")
        local progress = not matrix and flow / ADS_Config.HUD.SPRAY_FLOW_SCALE_LPM or nil
        local displayFlow = ADS_Units.convert(flow, "l/min")
        local decimals = not matrix and displayFlow < 10 and 1 or 0
        sprayDisplay.drawGauge(self, frame, self.indicators.transmission, self.sprayIcons.flow, posX, posY,
            isStarting, false, displayFlow, decimals, metric and "L/min" or "GPM", progress)
    elseif not isElectric and not car then
        self:drawOilPressureGauge(frame, self.oilPressureIndicator, posX, posY, not running and not cranking,
            lowOilPressure, isStarting, white)
    end
    if harvest then
        harvestDisplay.draw(self, frame, self.indicators.transmission, posX, posY, isStarting, "crop",
            running and harvest.throughputTph or 0, "t/h", running and harvest.lossStage)
    elseif showTransmissionTemp then
        addDashboardReading(frame, self.indicators.transmission, transTemp, 0, tempSign, hotReadingColors.transmission or white)
    end
    if not isElectric then
        addDashboardReading(frame, self.indicators.battery, displaySystemVoltageV, 1, matrix and "" or "V", batteryVoltageTextColor)
    end

    local temperatureAlert, pressureAlert
    local showHydraulics = not band or band.hydraulics
    local separatePressure = loader or self.brandedDashboard and tractor
    local pressureId = (matrix or separatePressure) and "hydraulicPressure" or "hydraulicFlow"
    if (tractor or sprayer or loader) and not showHydraulics then self.hydraulicSmoothing = nil end
    local pendingHydraulics = showHydraulics and spec.hydraulicReadings == nil
        and (band ~= nil or tractor or sprayer or ADS_Hud.hasDashboardHydraulics(vehicle))
    if pendingHydraulics and self.hydraulicIndicators then
        self.hydraulicSmoothing = nil
        isReadingVisible.hydraulicTemperature, isReadingVisible[pressureId] = true, true
        addDashboardReading(frame, self.hydraulicIndicators.hydraulicTemperature, nil, nil, tempSign, white)
        if not harvestWork then
            local reading = addDashboardReading(frame, self.hydraulicIndicators[pressureId], nil, nil, "", white)
            reading.combined = pressureId == "hydraulicFlow"
            reading.caption = reading.combined and (ADS_Units.isMetric() and "- bar" or "- psi") or nil
            if separatePressure and not framed then reading.progress = 0 end
        end
        if separatePressure then
            isReadingVisible.hydraulicFlow = true
            local delivery = addDashboardReading(frame, self.hydraulicIndicators.hydraulicFlow, nil, 0, "", white)
            if not matrix then delivery.progress = 0 end
        end
    elseif showHydraulics and isMotorOff and ADS_Hydraulic ~= nil and self.hydraulicIndicators ~= nil then
        local temperature, flow, pressure = ADS_Hydraulic.getReadings(vehicle)
        if temperature ~= nil or tractor or loader then
            if tempSign == "°F" and temperature ~= nil then temperature = temperature * 1.8 + 32 end
            isReadingVisible.hydraulicTemperature = true
            addDashboardReading(frame, self.hydraulicIndicators.hydraulicTemperature, temperature, 0, tempSign, white)
        end
        -- Empty tracks and zero digits keep the instrument faces in place.
        -- Never reuse the last pump pressure or demand after shutdown.
        local combined = pressureId == "hydraulicFlow" and flow ~= nil
        if not harvestWork and (combined or pressure ~= nil or tractor or loader) then
            isReadingVisible[pressureId] = true
            local reading = addDashboardReading(frame, self.hydraulicIndicators[pressureId], 0, combined and 1 or 0, "", white)
            reading.combined, reading.pressure = combined, pressure ~= nil and 0 or nil
            if combined then reading.progress, reading.demand = 0, 0 end
            if loader and not framed then reading.progress = 0 end
        end
        if separatePressure then
            isReadingVisible.hydraulicFlow = true
            local delivery = addDashboardReading(frame, self.hydraulicIndicators.hydraulicFlow, 0, 0, "", white)
            if not matrix then delivery.progress, delivery.demand = 0, 0 end
        end
        self.hydraulicSmoothing = nil
    elseif showHydraulics and ADS_Hydraulic ~= nil and self.hydraulicIndicators ~= nil then
        local temperature, flow, pressure, _, highFlow, highPressure, temperatureState = ADS_Hydraulic.getReadings(vehicle)
        local rawPressure = pressure
        local demand
        if not matrix then
            demand = ADS_Hydraulic.getDemandReading(vehicle)
        elseif not loader then
            flow = nil
        end
        if running then
            flow, pressure, demand = self:smoothHydraulicReadings(vehicle, flow, pressure, demand)
        else
            -- A stall can leave the key on. Do not coast on the previous pump sample.
            self.hydraulicSmoothing = nil
            flow, pressure, demand = flow and 0, pressure and 0, demand and 0
            rawPressure, highFlow, highPressure = nil, false, false
        end
        local pump = getDashboardPump(self, vehicle)
        if tempSign == "°F" and temperature ~= nil then temperature = temperature * 1.8 + 32 end
        -- Warning thresholds use the raw sample, even if the display is still
        -- catching up. Pressure owns the strip, never the flow ring.
        local atRelief = pump ~= nil and pump.relief > 0 and rawPressure ~= nil and rawPressure >= pump.relief
        local pressureColor = pressure and (atRelief and arc.sectionCriticalColor or highPressure and colors.WARNING)
        local firstHydraulic = #valueTexts + 1
        local thermal = addDashboardReading(frame, self.hydraulicIndicators.hydraulicTemperature, temperature, 0, tempSign, white)
        if self.brandedDashboard and temperature ~= nil then
            thermal.progress = hydraulicTemperaturePosition(spec, tempSign == "°F" and (temperature - 32) / 1.8 or temperature)
        end
        local combined = pressureId == "hydraulicFlow" and flow ~= nil
        local delivery
        if not harvestWork and (combined or pressure ~= nil or tractor or loader) then
            local reading = addDashboardReading(frame, self.hydraulicIndicators[pressureId], combined and flow or pressure,
                combined and 1 or 0, "", white)
            reading.pressure, reading.combined = pressure, combined
            reading.sectionColor = pressureColor or arc.inactiveColor
            reading.warning = combined and highFlow or not combined and highPressure
            if separatePressure and not framed then
                -- Match the smoothed digits on the nominal scale. The server warning
                -- can arrive sooner if wear has reduced the valve's opening pressure.
                reading.progress = pressure and pump and pump.relief > 0 and pressure / pump.relief or 0
                reading.fillColor = atRelief and arc.ringColors.critical
                    or highPressure and arc.ringColors.warning or arc.ringColors.normal
            end
            if combined then
                delivery = reading
                reading.captionColor = pressureColor or arc.pressureCaptionColor
            end
        end
        if separatePressure then
            delivery = addDashboardReading(frame, self.hydraulicIndicators.hydraulicFlow, flow, matrix and 0 or 1, "", white)
            delivery.warning = highFlow
            -- The flow ring flags unmet demand. Only the pressure strip follows relief.
            if not matrix then delivery.sectionColor = arc.inactiveColor end
        end
        if delivery and not matrix and flow ~= nil then
            delivery.demand = demand
            if pump and pump.maxFlow > 0 then
                delivery.maxValue, delivery.progress = pump.maxFlow, flow / pump.maxFlow
            end
            if demand then
                delivery.fillColor = delivery.maxValue and demand > delivery.maxValue and arc.flowColors.overMax
                    or flow < demand * arc.flowShortRatio and arc.flowColors.short or arc.flowColors.covered
            end
        end
        if running and (framed or harvestWork) then
            temperatureAlert = temperature ~= nil and colors[temperatureState] or nil
            pressureAlert = atRelief and colors.CRITICAL or highPressure and pressure ~= nil and colors.WARNING or nil
        end
        for index = firstHydraulic, #valueTexts do
            local reading = valueTexts[index]
            local indicator = reading.indicator
            local activeColor
            if reading.name == "hydraulicTemperature" then
                activeColor = colors[temperatureState]
                reading.color = (not isStarting or running and activeColor == colors.CRITICAL)
                    and (activeColor == colors.WARNING or activeColor == colors.CRITICAL)
                    and activeColor or white
            else
                activeColor = reading.warning and ADS_Hud.COLOR_HINT_WARNING or nil
                reading.color = activeColor or white
            end
            -- A fitted instrument keeps its face and shows a dash for a missing sample.
            isReadingVisible[reading.name] = reading.value ~= nil or tractor or loader
            if isReadingVisible[reading.name] then
                matrixSymbols.placeGauge(indicator, posX, posY)
                local test = isStarting and not (running and (activeColor == colors.CRITICAL or atRelief))
                local iconColor = test and colors.WARNING or activeColor or ADS_Hud.DASHBOARD_ARC.inactiveColor
                self:drawDashboardCellAccent(reading.name, not test and reading.sectionColor or iconColor,
                    posX, posY, accented)
                if matrix or not arc.withoutIcon[reading.name] then
                    indicator.icon:setColor(unpack(iconColor == arc.inactiveColor and (self.gaugeStyle and self.gaugeStyle.icon or self.framedCluster and arc.matrixIcon) or iconColor))
                    ADS_Hud.renderStarterTint(indicator.icon, iconColor ~= arc.inactiveColor and self.starterHud and self.starterHud.lamp)
                end
            end
        end
    end

    if harvest then
        if harvestWork then
            harvestDisplay.drawWork(self, frame, posX, posY, isStarting, running, harvest)
        end
        -- The displaced gauges still own their buzzer transitions. Reuse
        -- GENERAL visually without sounding a second alarm for the same fault.
        local hiddenPressure = harvestWork and pressureAlert
        local urgent = transmissionAlert == colors.CRITICAL or hiddenPressure == colors.CRITICAL
        if (transmissionAlert or hiddenPressure) and not criticalStatus
            and (urgent or sharedPriority < sharedPriorities.warning) then
            sharedId, sharedColor = "warning", urgent and colors.CRITICAL or colors.WARNING
        end
        self:drawDashboardStatus(meter, sharedId, sharedColor)
    end
    local warningTone = matrix and "vehicle.clusterMatrixWarning" or "vehicle.clusterFramedWarning"
    if framed then
        self:syncIndicatorActivation("hydraulicTemperature",
            temperatureAlert == colors.WARNING or temperatureAlert == colors.CRITICAL, temperatureAlert)
        self:syncIndicatorActivation("hydraulicPressure", pressureAlert ~= nil, pressureAlert)
        local severity = self.clusterSignalSeverity
        self.clusterSignalSeverity = nil
        if severity > 0 and not self.setupPreview and ADS_Audio ~= nil then
            local criticalTone = matrix and "vehicle.clusterMatrixCritical" or "vehicle.clusterFramedCritical"
            ADS_Audio.play(vehicle, severity == 2 and criticalTone or warningTone)
        end
        startupAlert = startupAlert or severity > 0
    end
    -- From 2021 the startup cue is independent of the warning alarm.
    finishDashboardStart(self, vehicle, isStarting, startupAlert,
        framed and warningTone or "vehicle.clusterModernStartup")

    -- Decide after resolving readings so preview and running gauges share the same empty cells.
    for slotIndex, indicatorId in ipairs(band and band.order or matrix and arc.matrixOrder or arc.order) do
        if not accented[slotIndex] then
            self:drawDashboardCellAccent(indicatorId, isReadingVisible[indicatorId] and arc.inactiveColor or nil,
                posX, posY, accented)
            local gauge = indicatorId == "oilPressure" and self.oilPressureIndicator
                or self.hydraulicIndicators and self.hydraulicIndicators[indicatorId]
            if gauge ~= nil and not isReadingVisible[indicatorId] then
                drawEmptyGauge(self, gauge, posX, posY)
            elseif gauge ~= nil and (isMotorOff or pendingHydraulics) and isReadingVisible[indicatorId]
                and (matrix or not arc.withoutIcon[indicatorId]) then
                matrixSymbols.placeGauge(gauge, posX, posY)
                gauge.icon:setColor(unpack(self.gaugeStyle and self.gaugeStyle.icon or self.framedCluster and arc.matrixIcon or arc.inactiveColor))
                gauge.icon:render()
            end
        end
    end

    self.readingStyle = not self.brandedDashboard and not matrix and road.getReadingStyle(vehicle)
    -- Work instruments keep their own offsets, but use the same caption rule.
    -- Fitted sensors waiting for telemetry still have a row with a placeholder.
    local unitsInCaptions = (matrix or self.readingStyle) and (band and #band.order or #valueTexts) >= 4
    self.centeredReadings = unitsInCaptions and self.standardGaugeLayout
        and not isElectric and not harvest and not sprayer
        and (band ~= nil or hasEngineLamp and hasTransmissionTemp)
    local valueAlignment = matrix and (self.stackedReadings or self.centeredReadings)
        and RenderText.ALIGN_CENTER or RenderText.ALIGN_LEFT
    setTextAlignment(valueAlignment)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    for _, reading in ipairs(valueTexts) do
        if isReadingVisible[reading.indicator.name] == true then
            local id = reading.name
            if isMotorOff and reading.value ~= nil and (id == "engine" or id == "oilPressure" or sprayer and id == "transmission"
                or id == "hydraulicFlow" or id == "hydraulicPressure") then
                reading.value, reading.color, reading.alpha = 0, white, arc.unavailableAlpha
            end
            local decimals = reading.decimals
            reading.layout = self.centeredReadings and reading.indicator.centered or reading.indicator
            local width = reading.layout.textWidth
            if reading.combined or separatePressure and id == "hydraulicFlow" then
                -- Convert the value and both ring references together. A standalone
                -- gauge has room for its unit below the number.
                local metric = ADS_Units.isMetric()
                local factor = ADS_Units.convert(1, "l/min")
                reading.value = reading.value and reading.value * factor
                if reading.maxValue then reading.maxValue = reading.maxValue * factor end
                if reading.demand then reading.demand = reading.demand * factor end
                if reading.value and math.abs(reading.value) >= 10 then decimals = 0 end
                if reading.combined then
                    reading.maxText = metric and " L/min" or " GPM"
                    reading.suffixColor = arc.flowUnitColor
                else
                    reading.caption = metric and "L/min" or "GPM"
                end
                if reading.combined and reading.pressure ~= nil then
                    local pressure = string.format("%.0f", ADS_Units.convert(reading.pressure, "bar"))
                    reading.caption = (pressure == "0" and formatDashboardNumber(0, 1) or pressure) .. (metric and " bar" or " psi")
                    reading.captionAlpha = reading.alpha
                    reading.captionColor = reading.captionColor or arc.pressureCaptionColor
                end
            elseif not reading.harvest and (id == "hydraulicPressure" or id == "hydraulicFlow") then
                reading.value = reading.value and ADS_Units.convert(reading.value, "bar")
                reading.caption = ADS_Units.isMetric() and ((loader or self.brandedDashboard) and "bar" or "bars") or "psi"
            elseif not matrix and running and id == "engine" then
                preparePedalReading(self, spec, reading)
            end
            if reading.maxText ~= nil then
                width = (reading.layout.fractionWidth or width) - self:getDashboardMaxReserve(reading.layout, reading.maxText)
            end
            local text = reading.value == nil and "-"
                or (reading.caption ~= nil or self.framedDigital) and decimals == 0 and string.format("%.0f", reading.value)
                or (reading.harvest or id == "hydraulicFlow" or id == "oilPressure" or sprayer and id == "transmission")
                    and formatDashboardNumber(reading.value, decimals)
                or g_i18n:formatNumber(reading.value, decimals)
            -- Check after rounding so a reading settling to zero never flashes a bare 0.
            -- Retain whole degrees even when the unit appears only in the caption.
            if text == "0" and (reading.unit == "" or id == "engine") then text = formatDashboardNumber(0, 1) end
            if self.brandedDashboard then
                local unit = id == "engine" and "%" or reading.unit ~= "" and reading.unit
                    or not reading.combined and reading.caption
                if self.fendtDashboard and not reading.indicator.brandStack and not reading.combined then
                    reading.text, reading.fendtUnit = text, unit
                else
                    reading.text = text .. (reading.combined and reading.maxText or unit and " " .. unit or "")
                    reading.fendtUnit = nil
                end
            elseif unitsInCaptions and (reading.unit == tempSign or reading.unit == "V") then
                reading.unit = ""
            end
            if not self.brandedDashboard then reading.text = text .. reading.unit end
            if not self.brandedDashboard and self.stackedReadings and not matrix then
                reading.digits = text
            elseif not self.brandedDashboard then
                local size = self.indicatorValueTextSize
                if self.centeredReadings and not matrix then
                    size = reading.maxText and self.centeredFractionSize or self.centeredValueSize
                end
                reading.textSize = matrix and size or getDashboardTextSize(reading.layout,
                    reading.text, size, width, "textGeometry")
                if not matrix and isMotorOff and reading.unit ~= "" then
                    -- Only the powered preview needs a separate, brighter unit.
                    reading.digits = text
                end
            end
        end
    end
    for _, valueText in ipairs(valueTexts) do
        local indicator = valueText.indicator
        if valueText.text and self.brandedDashboard then
            ADS_Hud.BRANDED.drawReading(self, valueText, posX, posY, valueText.alpha or readingAlpha)
        elseif valueText.text and self.stackedReadings and not matrix then
            road.drawStackedValue(self, valueText, posX + indicator.textOffsetX, posY + indicator.textOffsetY,
                isMotorOff, valueText.alpha or readingAlpha)
        elseif valueText.text ~= nil then
            if valueText.digits then
                local geometry = indicator.textGeometry
                if geometry.unitSize ~= valueText.textSize then
                    geometry.unitSize = valueText.textSize
                    geometry.unitOffset = getTextWidth(valueText.textSize, valueText.digits)
                end
                valueText.unitOffset = geometry.unitOffset
            end
            if not matrix then self:drawDashboardRing(indicator, posX, posY, valueText.progress, valueText.fillColor) end
            if valueText.demand ~= nil and valueText.progress ~= nil then
                self:drawDashboardDemand(indicator, posX, posY, valueText, self.dashboardStartupProgress)
            end
            if valueText.maxText ~= nil then
                self:drawDashboardFraction(valueText.layout, posX, posY, valueText.textSize, valueText)
            else
                local layout = valueText.layout
                local x, y = posX + layout.textOffsetX, posY + layout.textOffsetY
                if self.centeredReadings and not matrix then
                    setTextAlignment(RenderText.ALIGN_CENTER)
                    road.drawReading(self, valueText.name, valueText.text, x, y, valueText.textSize,
                        valueText.color, valueText.alpha or readingAlpha, RenderText.ALIGN_CENTER)
                    setTextAlignment(RenderText.ALIGN_LEFT)
                elseif not (matrix and self:drawMatrixText(valueText.text, x, y - valueText.textSize * 0.5,
                    valueText.textSize, valueText.color, valueAlignment, valueText.alpha or readingAlpha,
                    layout.textWidth, indicator.name)) then
                    road.drawReading(self, valueText.name, valueText.digits or valueText.text, x, y,
                        valueText.textSize, valueText.color, valueText.alpha or readingAlpha, valueAlignment)
                end
                if valueText.digits ~= nil then
                    setTextColor(1, 1, 1, 1)
                    renderText(x + valueText.unitOffset, y, valueText.textSize, valueText.unit)
                end
            end
        end
    end
    if not self.brandedDashboard then self:drawDashboardCaptions(posX, posY, tempSign, valueTexts) end

    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(false)
end

-- =====================================================================================
--                           SPEEDOMETER EXTENSION
-- =====================================================================================

-- The vanilla panel is widened to the left for ADS vehicles: a darker band
-- with a thin arc along its edge, drawn under the vanilla gauge disc. The arc
-- follows the live speedBg anchor and the player's HUD scale.

local function getIsSpeedMeterExtended(vehicle)
    return vehicle ~= nil
        and vehicle.spec_AdvancedDamageSystem ~= nil
        and not vehicle:getIsADSExcluded()
end

-- The light band is optional (ADS_Config.HUD) and only shown for vehicles that
-- have lights.
function ADS_Hud.getHasLightArc(vehicle)
    return getIsSpeedMeterExtended(vehicle)
        and vehicle.spec_lights ~= nil
        and ADS_Config.getLightSymbolIndex(vehicle.spec_AdvancedDamageSystem) ~= 0
end

local function getSpeedMeterExtensionRect(speedMeter)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local speedBg = speedMeter.speedBg
    local centerX = speedBg.x + speedMeter.speedGaugeCenterOffsetX
    local centerY = speedBg.y + speedMeter.speedGaugeCenterOffsetY
    local width, height = speedMeter:scalePixelValuesToScreenVector(extension.outerRadius, extension.halfHeight * 2)

    return centerX - width, centerY - height * 0.5, width, height
end

-- Left screen edge of the visible speedometer panel, extension included.
function ADS_Hud.getSpeedMeterLeftEdge(speedMeter)
    if speedMeter == nil or speedMeter.speedBg == nil then
        return nil
    end

    if getIsSpeedMeterExtended(speedMeter.vehicle) then
        local x = getSpeedMeterExtensionRect(speedMeter)
        if ADS_Hud.getHasLightArc(speedMeter.vehicle) then
            x = x - speedMeter:scalePixelToScreenWidth(ADS_Hud.LIGHT_SYMBOLS.shift)
        end
        return math.min(x, speedMeter.speedBg.x)
    end

    return speedMeter.speedBg.x
end

-- Public for compatibility modules (scripts/compat): mods anchored to the
-- vanilla panel may need to move out of the extension.
ADS_Hud.getIsSpeedMeterExtended = getIsSpeedMeterExtended

-- The saved setting represents full and partial alpha-blended passes.
-- Round the former 99% endpoint to solid, allowing for XML float precision.
function ADS_Hud.getBoostedAlpha(alpha, boost)
    local fullPasses = math.floor(boost)
    local fraction = boost - fullPasses
    local transparency = (1 - alpha) ^ (fullPasses + 1)
    if fraction > 0.001 then
        transparency = transparency * (1 - alpha * fraction)
    end
    if alpha == ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4] and transparency <= 0.010001 then return 1 end
    return 1 - transparency
end

-- Renders the layer once, boosted; returns the render result.
local function renderWithOpacityBoost(overlay, renderFunction, ...)
    local config = ADS_Config.HUD
    local boost = config and config.BACKGROUND_OPACITY_BOOST or 0
    local alpha = overlay.a
    if boost <= 0 or alpha == nil or alpha <= 0 or alpha >= 1 then
        return renderFunction(overlay, ...)
    end

    local target = alpha == ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4] and ADS_Hud.getDashboardAlpha()
        or ADS_Hud.getBoostedAlpha(alpha, boost)
    overlay:setColor(nil, nil, nil, target)
    local result = renderFunction(overlay, ...)
    overlay:setColor(nil, nil, nil, alpha)
    return result
end

-- The atlas uses the common extension silhouette. Relief, grain and
-- fasteners are part of the fill so opacity never stacks across layers.
local function getAnalogPanel(hud, vehicle, count, extraGauge)
    local year = ADS_Config.getDashboardYear(vehicle.spec_AdvancedDamageSystem, vehicle)
    local config = ADS_Config.HUD
    if count == 5 then
        local sector = year < config.ANALOG_LAMP_FIRST_YEAR
        local key = sector and "loaderSectorPanel" or "loaderLampPanel"
        local panel = hud[key]
        if not panel then
            local texture = sector and loaderDial.sectorTexture or loaderDial.lampTexture
            panel = Overlay.new(hud.modDirectory .. texture, 0, 0, 0, 0)
            panel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
            hud[key] = panel
        end
        -- The two lamp-era plates share a pressure dial but have different mouldings.
        local column = year >= config.TRANSMISSION_GAUGE_FIRST_YEAR and 1 or 0
        if panel.adsColumn ~= column then
            panel:setUVs(GuiUtils.getUVs({column * 384, 0, 384, 512}, loaderDial.atlas))
            panel.adsColumn = column
        end
        return panel
    end
    local column
    if year < config.SECTOR_GAUGE_FIRST_YEAR then
        column = 0
    elseif year < config.TRANSMISSION_GAUGE_FIRST_YEAR then
        column = year < config.ANALOG_LAMP_FIRST_YEAR and 1 or 2
    else
        column = count == 4 and 3 or 4
    end
    local key = extraGauge and "loaderAnalogPanel" or "analogPanel"
    local panel = hud[key]
    if not panel then
        local texture = extraGauge and "loaderAnalogPanel.dds" or "analogPanels.dds"
        panel = Overlay.new(hud.modDirectory .. "images/textures/ui/" .. texture, 0, 0, 0, 0)
        panel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
        hud[key] = panel
    end
    if panel.adsColumn ~= column then
        if extraGauge then
            -- Four 512-square tiles, each with the same 384-pixel panel footprint.
            panel:setUVs(GuiUtils.getUVs({column % 2 * 512, math.floor(column / 2) * 512, 384, 512}, {1024, 1024}))
        else
            panel:setUVs(GuiUtils.getUVs({column * 384, 0, 384, 512}, {2048, 512}))
        end
        panel.adsColumn = column
    end
    return panel
end

-- Both atlases use three columns of 320 x 512 tiles. Match the sockets to
-- the same sensor count as the instruments, including optional hydraulics.
local colorPanelTile = {[4] = 3, [5] = 2, [6] = 4}
local function getDigitalPanel(hud, vehicle, matrix, rows, extraGauge)
    local key, tile = "digitalPanel", 5
    if not matrix then
        local inverse = hasInverseLcd(vehicle)
        if extraGauge == "sprayLcd" and not hasNumericLcd(vehicle) then
            if not hud.sprayLcdPanel then
                hud.sprayLcdPanel = Overlay.new(hud.modDirectory .. sprayTexture, 0, 0, 0, 0)
                hud.sprayLcdPanel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
            end
            local panel = hud.sprayLcdPanel
            if panel.adsTile ~= rows then
                panel:setUVs(GuiUtils.getUVs({rows == 5 and 0 or 320, 0, 320, 512}, {1024, 512}))
                panel.adsTile = rows
            end
            return panel
        end
        -- Loaders and sprayers share six recessed amber windows until the colour LCD.
        local colorLcd = inverse and hasColorLcd(vehicle)
        if rows == 5 and extraGauge == "hydraulicTemperature" and not hasNumericLcd(vehicle) then
            key = hasLcdDisplay(vehicle) and "loaderLcdPanel" or "loaderBarsPanel"
        elseif colorLcd and rows == 7 then
            key = "loaderColorPanel"
        elseif not colorLcd and rows == 6 then
            key = inverse and "loaderInversePanel" or "loaderNumericPanel"
        elseif rows == 3 and hasNumericLcd(vehicle) then
            key = colorLcd and "carColorPanel" or inverse and "carInversePanel" or "carNumericPanel"
        end
        if key ~= "digitalPanel" then
            if not hud[key] then
                local panel = Overlay.new(hud.modDirectory .. "images/textures/ui/" .. key .. ".dds", 0, 0, 0, 0)
                local atlas = key == "loaderLcdPanel" and loaderDial.atlas or {512, 512}
                panel:setUVs(GuiUtils.getUVs({0, 0, 320, 512}, atlas))
                panel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
                hud[key] = panel
            end
            return hud[key]
        end
        if inverse then
            tile = colorLcd and colorPanelTile[rows] or 5 - rows
        else
            -- The second row omits the extra temperature window.
            key = "earlyDigitalPanel"
            local column = hasNumericLcd(vehicle) and 2 or hasLcdDisplay(vehicle) and 1 or 0
            tile = column + (rows == (column == 2 and 5 or 4) and 0 or 3)
        end
    end
    local panel = hud[key]
    if not panel then
        local texture = key == "digitalPanel" and "digitalPanels.dds" or "earlyDigitalPanels.dds"
        panel = Overlay.new(hud.modDirectory .. "images/textures/ui/" .. texture, 0, 0, 0, 0)
        panel:setColor(1, 1, 1, ADS_Hud.SPEEDMETER_EXTENSION.panelColor[4])
        hud[key] = panel
    end
    if panel.adsTile ~= tile then
        panel:setUVs(GuiUtils.getUVs({tile % 3 * 320, math.floor(tile / 3) * 512, 320, 512}, {1024, 1024}))
        panel.adsTile = tile
    end
    return panel
end

local function fuelColumnHeight(meter)
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    if not meter.barMaxScaleWidth then return meter:scalePixelToScreenHeight(layout.fallbackBarHeight) end
    local rotationScale = meter:scalePixelToScreenHeight(1) / meter:scalePixelToScreenWidth(1)
    return meter.barMaxScaleWidth * rotationScale + 2 * meter:scalePixelToScreenHeight(layout.barEndSize)
end

function ADS_Hud:drawSpeedMeterExtension(speedMeter)
    speedMeter.adsModernStatus, speedMeter.adsRightHeaderBottom = nil, nil
    if not getIsSpeedMeterExtended(speedMeter.vehicle) then return end
    local classic = ADS_Config.usesClassicDashboard(speedMeter.vehicle)
    local matrix = not classic and ADS_Config.usesMatrixDashboard(speedMeter.vehicle)
    local digital = not classic and ADS_Config.usesFramedDigitalDashboard(speedMeter.vehicle)
    local band = not classic and road.gauges(self, speedMeter.vehicle, matrix, digital)
    local style = ADS_Hud.BRANDED
    local brandedDashboard = style.isSelected(speedMeter.vehicle, "dashboard")

    local x, y, width, height = getSpeedMeterExtensionRect(speedMeter)
    -- Early strips draw their own housing with the lenses.
    local lightStyle = ADS_Hud.getHasLightArc(speedMeter.vehicle) and getLightStyle(speedMeter.vehicle)
    local hasLightArc = lightStyle and not getVintageLightKey(lightStyle)
    local brandedLights = hasLightArc and style.isSelected(speedMeter.vehicle, "lights")
    if brandedLights then
        local lights = ADS_Hud.LIGHT_SYMBOLS
        local lightX = x - speedMeter:scalePixelToScreenWidth(lights.shift)
        local profile = ADS_Hud.BRANDED.getProfile(speedMeter.vehicle, "lights")
        style.drawBacking(self, profile and profile.lightsKey or "johnDeereLightsPanel", style.lightUV, lightX, y,
            self.lightExtensionPanelWidth, self.lightExtensionPanelHeight, profile)
        local lightBand = road.lights(self, speedMeter.vehicle, lightStyle)
        local px, py = speedMeter:scalePixelValuesToScreenVector(1, 1)
        local centerX, centerY = x + width, y + height * 0.5
        if profile then
            style.drawLogo(profile, self, centerX, centerY, px, py)
        else
            style.drawShield(self, centerX, centerY, px, py)
            for _, cell in ipairs(lightBand and lightBand.brandedLayout or style.lights.full) do
                style.drawRule(speedMeter, centerX + (cell.ruleX - 13) * px, centerY + cell.ruleY * py, 26, true)
            end
        end
    elseif hasLightArc then
        local lightPanel, lights = self.lightExtensionPanel, ADS_Hud.LIGHT_SYMBOLS
        if lightPanel.trimStyle ~= lightStyle then
            local styles = ADS_Config.DASHBOARD_INDEX
            local uv = lightStyle == styles.matrix and lights.matrixPanelUVs
                or lightStyle == styles.framed and lights.framedPanelUVs or lights.panelUVs
            lightPanel:setUVs(GuiUtils.getUVs(uv, lights.textureSize))
            lightPanel.trimStyle = lightStyle
        end
        lightPanel:setPosition(x - speedMeter:scalePixelToScreenWidth(lights.shift), y)
        lightPanel:setDimension(self.lightExtensionPanelWidth, self.lightExtensionPanelHeight)
        renderWithOpacityBoost(lightPanel, Overlay.render)
    end
    local panel = self.speedMeterExtensionPanel
    local rows, hasTransmission, extraGauge
    if classic then rows, hasTransmission, extraGauge = classicGaugeCount(self, speedMeter.vehicle) end
    if brandedDashboard then
        local profile = ADS_Hud.BRANDED.getProfile(speedMeter.vehicle, "dashboard")
        style.drawBacking(self, profile and profile.panelKey or "johnDeereInstrumentPanel", style.panelUV,
            x, y, width, height, profile)
    elseif band and (matrix or digital) then
        panel = band.panel
    elseif classic and not hasSegmentDisplay(speedMeter.vehicle) then
        panel = getAnalogPanel(self, speedMeter.vehicle, rows, extraGauge)
    elseif classic or matrix then
        panel = getDigitalPanel(self, speedMeter.vehicle, matrix, rows, extraGauge)
    elseif digital then
        panel = getFramedCluster(self, false).panel
    elseif not ADS_Hud.getIsDashboardUnpowered(speedMeter.vehicle.spec_AdvancedDamageSystem) then
        -- Capture the live DEF offset before the native draw restores it.
        speedMeter.adsModernStatus = prepareModernStatus(self, speedMeter)
    end
    if style.isSelected(speedMeter.vehicle, "speedMeter") then
        speedMeter.adsRightHeaderBottom = road.rightHeaderBottom(self, speedMeter, classic, matrix, digital, brandedDashboard, hasTransmission)
    end
    if not brandedDashboard then
        panel:setPosition(x, y)
        panel:setDimension(width, height)
        renderWithOpacityBoost(panel, Overlay.render)
        -- The segmented arc is drawn per cell by drawDashboard, in lamp colours.
        if not band and panel == self.speedMeterExtensionPanel and self.dashboardSegments == nil then
            local line = self.speedMeterExtensionLine
            line:setPosition(x, y)
            line:setDimension(width, height)
            line:render()
        end

        -- The relief plates already include their own dividers or recessed sockets.
        local drawOuterRules = panel == self.speedMeterExtensionPanel
        if band then
            self:drawDashboardSeparators(speedMeter, nil, #band.order, not drawOuterRules)
        elseif drawOuterRules then
            self:drawDashboardSeparators(speedMeter)
        end
    end
    if hasLightArc and not brandedLights then
        local lights = road.lights(self, speedMeter.vehicle, lightStyle)
        self:drawDashboardSeparators(speedMeter, ADS_Hud.LIGHT_SYMBOLS.shift, lights and #lights.order,
            lightStyle ~= ADS_Config.DASHBOARD_INDEX.modern)
    end
end

-- A baked lit edge and soft cast shadow fade out towards the gradient.
-- One reusable quad per rule avoids subdividing the fade every frame.
function ADS_Hud:drawDashboardSeparators(speedMeter, lightShift, rows, innerOnly)
    local arc = ADS_Hud.DASHBOARD_ARC
    local speedBg = speedMeter.speedBg
    local centerX = speedBg.x + speedMeter.speedGaugeCenterOffsetX
    local centerY = speedBg.y + speedMeter.speedGaugeCenterOffsetY
    local _, height = speedMeter:scalePixelValuesToScreenVector(0, arc.separatorHeight)
    local _, below = speedMeter:scalePixelValuesToScreenVector(0, arc.separatorBelow)

    local count = rows or #arc.order
    local inset = innerOnly and 1 or 0
    for lineIndex = inset, count - inset do
        local lineY = getDashboardSeparatorY(lineIndex, rows)
        local leftX, rightX = getDashboardSeparatorDrawBounds(lineY, rows)
        if lightShift ~= nil then
            -- Light band: from its own arc to the instrument arc's outer edge.
            leftX = leftX - lightShift
            rightX = -math.sqrt(math.max(ADS_Hud.SPEEDMETER_EXTENSION.outerRadius ^ 2 - lineY ^ 2, 0)) - arc.separatorInset
        end

        if rightX > leftX then
            local screenLeft, screenY = speedMeter:scalePixelValuesToScreenVector(leftX, lineY)
            local screenWidth = speedMeter:scalePixelToScreenWidth(rightX - leftX)
            local snappedY = math.floor((centerY + screenY) * g_screenHeight + 0.5) / g_screenHeight
            self.dashboardSeparator:setPosition(centerX + screenLeft, snappedY - below)
            self.dashboardSeparator:setDimension(screenWidth, height)
            ADS_Hud.renderDashboardLayer(self.dashboardSeparator, true)
        end
    end
end

-- Baked radial shading gives the transparent face and dial surround depth.
-- Render once, after the background/opacity passes, before the vanilla scale.
function ADS_Hud:drawSpeedMeterDepth(speedMeter)
    if not getIsSpeedMeterExtended(speedMeter.vehicle) then return end
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local style = ADS_Hud.BRANDED
    local brandedDashboard = style.isSelected(speedMeter.vehicle, "dashboard")
    local brandedDial = style.isSelected(speedMeter.vehicle, "speedMeter")
    if brandedDashboard and brandedDial then return end
    local x, y, width, height = getSpeedMeterExtensionRect(speedMeter)
    local rightWidth = speedMeter:scalePixelToScreenWidth(extension.depthRight)
    local depth = self.speedMeterDepth
    local region = brandedDashboard and "right" or brandedDial and "left" or "full"
    if depth.adsRegion ~= region then
        local split = 512 * extension.outerRadius / (extension.outerRadius + extension.depthRight)
        local start = brandedDashboard and split or 0
        local span = brandedDial and split or 512 - start
        depth:setUVs(GuiUtils.getUVs({start, 0, span, 512}, {512, 512}))
        depth.adsRegion = region
    end
    depth:setPosition(brandedDashboard and x + width or x, y)
    depth:setDimension(brandedDashboard and rightWidth or brandedDial and width or width + rightWidth, height)
    ADS_Hud.renderDashboardLayer(depth, true)
end

-- ==========================================================
--                  VEHICLE SETUP PREVIEW
-- ==========================================================

-- This private HUD also supplies the small subset of SpeedMeterDisplay geometry
-- used by the instruments. Its scale follows the menu, independent of HUD scale.
function ADS_Hud.newSetupPreview()
    local hud = setmetatable({setupPreview = true}, {__index = ADS_Hud})
    hud:initializeInstruments()
    hud.indicatorSoundConfig = nil
    hud.speedBg = {getPosition = function(bg) return bg.x, bg.y end}
    function hud:scalePixelToScreenWidth(value) return value * self.pixelWidth end
    function hud:scalePixelToScreenHeight(value) return value * self.pixelHeight end
    function hud:scalePixelValuesToScreenVector(x, y) return x * self.pixelWidth, y * self.pixelHeight end
    return hud
end

function ADS_Hud:setSetupPreview(source, year, known, dashboard, speedMeter, lights)
    -- Preserve fitted equipment but keep console overrides, faults and power
    -- state out of the sample. Inherited methods read the preview's own spec.
    local spec = {}
    for key, value in pairs(source.spec_AdvancedDamageSystem) do spec[key] = value end
    -- Lazy transmission and equipment lookups may fill profile caches.
    if spec.vehicleProfile then
        local profile = spec.vehicleProfile
        spec.vehicleProfile = setmetatable({year = year, isYearKnown = known,
            featureValues = setmetatable({}, {__index = profile.featureValues}),
            featureSources = setmetatable({}, {__index = profile.featureSources})}, {__index = profile})
    end
    spec.hudPreview, spec.year, spec.isYearKnown = nil, year, known
    ADS_Config.setModelHudStyles(spec, dashboard, speedMeter, lights)
    spec.activeIndicators, spec.activeBreakdowns = {}, {}
    spec.isCranking, spec.instrumentsOff, spec.systemVoltageV = false, false, 14.1
    spec.engineTemperature, spec.transmissionTemperature, spec.dynamicMotorLoad = 87, 72, 0.48
    spec.engineOilPressureSampled, spec.engineOilPressureBar = true, 3.5
    spec.fuelReadings = AdvancedDamageSystem.getIsElectricVehicle(source) and {}
        or {current = 12.8, average = 14.1, currentKmPerLiter = 2.2, averageKmPerLiter = 1.9, perHectare = 5.8}
    if spec.hydraulicReadings then
        spec.hydraulicReadings = {flow = 320, pressure = 105, demand = 320}
        spec.hydraulicOilTemperature = 54
    end
    local vehicle = setmetatable({spec_AdvancedDamageSystem = spec}, {__index = source})
    function vehicle:getMotorState() return MotorState.ON end
    function vehicle:getIsADSExcluded() return false end
    if source.spec_lights then
        local lowBeam = 2 ^ Lights.LIGHT_TYPE_DEFAULT
        vehicle.spec_lights = setmetatable({lightsTypesMask = lowBeam, maxLightStateMask = lowBeam,
            beaconLightsActive = true, turnLightState = Lights.TURNLIGHT_LEFT}, {__index = source.spec_lights})
    end
    self.vehicle, self.turnLightPhaseOn = vehicle, true
    self.previewLayoutDirty = true
end

function ADS_Hud:drawSetupPreview(x, y, height)
    local pixelHeight = height / 232
    local pixelWidth = pixelHeight * g_screenHeight / g_screenWidth
    if self.previewLayoutDirty or self.pixelHeight ~= pixelHeight or self.pixelWidth ~= pixelWidth then
        self.pixelWidth, self.pixelHeight = pixelWidth, pixelHeight
        self.speedBg.width, self.speedBg.height = 232 * pixelWidth, height
        self.speedGaugeCenterOffsetX, self.speedGaugeCenterOffsetY = 117 * pixelWidth, height * 0.5
        self:storeScaledValues()
        self.previewLayoutDirty = false
    end
    local left = ADS_Hud.SPEEDMETER_EXTENSION.outerRadius
    if ADS_Hud.getHasLightArc(self.vehicle) then left = left + ADS_Hud.LIGHT_SYMBOLS.shift end
    local cx = x + (left - 215) * 0.5 * pixelWidth
    self.speedBg.x, self.speedBg.y = cx - self.speedGaugeCenterOffsetX, y - self.speedGaugeCenterOffsetY
    ADS_SpeedMeter.drawPreview(self, self, cx, y)
    self:drawDashboard()
end

function ADS_Hud:deleteSetupPreview()
    self:releaseDashboardInstruments()
    self:releasePreheatLamp()
    for _, group in ipairs({self.indicators, self.hydraulicIndicators}) do
        for _, indicator in pairs(group) do indicator.icon:delete() end
    end
    for _, key in ipairs({"speedMeterExtensionPanel", "speedMeterDepth", "dashboardStatusPanel",
            "dashboardStatusBorder", "dashboardStatusGlow", "dashboardStatusHalo", "dashboardSeparator",
            "speedMeterExtensionLine", "emptySlotDot", "fanReversalIcon"}) do
        self[key]:delete()
    end
end

-- ==========================================================
--                    SPEEDOMETER HOOKS
-- ==========================================================

-- Vanilla renders speedBg right after positioning it, so the extension is
-- drawn from that call to land under the gauge and everything on top of it.
-- Draws a vanilla background layer, plus the opacity boost pass for ADS vehicles.
local function renderVanillaBgLayer(overlay, ...)
    local originalRender = overlay.adsOriginalRender or Overlay.render
    local speedMeter = overlay.adsSpeedMeter
    if speedMeter ~= nil and getIsSpeedMeterExtended(speedMeter.vehicle) then
        local useStockMask = overlay.a == 1 and (ADS_Config.HUD.BACKGROUND_OPACITY_BOOST or 0) > 0
        if ADS_SpeedMeter and ADS_Main and ADS_Main.hud and overlay ~= speedMeter.extraBackgroundImage
            and (speedMeter.adsVintageDial or useStockMask) then
            return ADS_SpeedMeter.drawBackground(speedMeter, overlay, originalRender, ...)
        end
        return renderWithOpacityBoost(overlay, originalRender, ...)
    end
    return originalRender(overlay, ...)
end

local function renderSpeedBgWithExtension(overlay, ...)
    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    local meter = overlay.adsSpeedMeter
    if hud ~= nil and meter ~= nil then
        hud:drawSpeedMeterExtension(meter)
    end

    local result = renderVanillaBgLayer(overlay, ...)
    if hud ~= nil and meter ~= nil then
        hud:drawSpeedMeterDepth(meter)
    end
    -- Vanilla has laid out the full panel, and the fuel glass cutout above
    -- already uses the inset section offset with the original right edge.
    -- Shorten only the two layers that vanilla is about to draw next.
    if meter and meter.adsFuelInset and meter.speedBgScale and meter.speedBgRight then
        local strip, cap = meter.speedBgScale, meter.speedBgRight
        strip:setDimension(strip.width - meter.adsFuelInset, strip.height)
        cap:setPosition(strip.x + strip.width, cap.y)
        meter.adsFuelInset = nil
    end
    return result
end

local function hookBgLayer(speedMeter, overlay, renderFunction)
    if overlay ~= nil and overlay.render ~= renderFunction then
        overlay.adsSpeedMeter = speedMeter
        overlay.adsOriginalRender = overlay.render
        overlay.render = renderFunction
    end
end

-- Keep the native shift animation and the overlay state expected by other mods.
local function renderStockGear(overlay, ...)
    local originalRender = overlay.adsOriginalRender
    if not getIsSpeedMeterExtended(overlay.adsSpeedMeter.vehicle) then return originalRender(overlay, ...) end
    local alpha = overlay.a
    overlay:setColor(nil, nil, nil, alpha * ADS_Hud.getDashboardAlpha(true))
    local ok, result = pcall(originalRender, overlay, ...)
    overlay:setColor(nil, nil, nil, alpha)
    if not ok then error(result) end
    return result
end

local function installSpeedMeterExtension(speedMeter)
    hookBgLayer(speedMeter, speedMeter.gearBg, renderStockGear)
    hookBgLayer(speedMeter, speedMeter.speedBg, renderSpeedBgWithExtension)
    hookBgLayer(speedMeter, speedMeter.speedBgScale, renderVanillaBgLayer)
    hookBgLayer(speedMeter, speedMeter.speedBgRight, renderVanillaBgLayer)
    -- DEF Mod Pack resets this panel's color on every draw. Hook its render
    -- instead so it receives the same boost, regardless of mod load order.
    hookBgLayer(speedMeter, speedMeter.extraBackgroundImage, renderVanillaBgLayer)
end

-- =====================================================================================
--                             DAMAGE BAR CONTROL
-- =====================================================================================

local function getReadingsGeometry(hud, speedMeter, rows, height, rowCount, matrix)
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local width = speedMeter:scalePixelToScreenWidth(layout.width)
    local labelSize = speedMeter:scalePixelToScreenHeight(layout.labelSize)
    local valueSize = speedMeter:scalePixelToScreenHeight(matrix and layout.matrixValueSize or layout.valueSize)
    local unitSize = speedMeter:scalePixelToScreenHeight(layout.unitSize)
    local textGap = speedMeter:scalePixelToScreenHeight(layout.textGap)
    local separatorHeight = math.max(1 / g_screenHeight, speedMeter:scalePixelToScreenHeight(layout.separatorHeight))
    local cached = hud.fuelReadingsGeometry
    local unchanged = cached ~= nil and cached.rows == rows and cached.height == height and cached.width == width
        and cached.labelSize == labelSize and cached.valueSize == valueSize and cached.unitSize == unitSize
        and cached.textGap == textGap and cached.separatorHeight == separatorHeight and cached.rowCount == rowCount
    if unchanged then
        -- Rows are reused between frames, so compare against the texts the
        -- layout was measured with rather than the row tables themselves.
        local texts = cached.texts
        for index = 1, rowCount do
            local row = rows[index]
            local base = (index - 1) * 3
            if texts[base + 1] ~= row.label or texts[base + 2] ~= row.value or texts[base + 3] ~= row.unit then
                unchanged = false
                break
            end
        end
    end
    if unchanged then
        return cached
    end

    local sharedValueSize, sharedValueHeight
    if matrix then
        -- The matrix renderer fits width independently of glyph height.
        setTextBold(true)
        local widest = getTextWidth(valueSize, "888,8")
        for index = 1, rowCount do
            widest = math.max(widest, getTextWidth(valueSize, rows[index].value))
        end
        sharedValueSize = valueSize * math.min(1, width / math.max(widest, 0.000001))
        sharedValueHeight = getTextHeight(valueSize, "8")
    end

    local contentHeight = 0
    for index = 1, rowCount do
        local row = rows[index]
        setTextBold(false)
        row.labelSize = labelSize * math.min(1, width / math.max(getTextWidth(labelSize, row.label), 0.000001))
        row.unitSize = unitSize * math.min(1, width / math.max(getTextWidth(unitSize, row.unit), 0.000001))
        row.labelHeight = getTextHeight(row.labelSize, row.label)
        row.unitHeight = getTextHeight(row.unitSize, row.unit)
        if matrix then
            row.valueSize, row.valueHeight = sharedValueSize, sharedValueHeight
        else
            setTextBold(true)
            row.valueSize = valueSize * math.min(1, width / math.max(getTextWidth(valueSize, row.value), 0.000001))
            row.valueHeight = getTextHeight(row.valueSize, row.value)
        end
        contentHeight = contentHeight + row.labelHeight + row.valueHeight + row.unitHeight + 2 * textGap
    end

    -- Keep both layouts centred on the bar. The two-row matrix display
    -- puts more of the free space at the ends instead of enlarging the digits.
    local freeHeight = height - contentHeight - (rowCount - 1) * separatorHeight
    local margin = freeHeight * (matrix and 0.35 or 0.25)
    local gap = (freeHeight - 2 * margin) / (2 * (rowCount - 1))
    local top = height - margin
    for index = 1, rowCount do
        local row = rows[index]
        row.labelY = top
        row.valueY = row.labelY - row.labelHeight - textGap
        row.unitY = row.valueY - row.valueHeight - textGap
        local bottom = row.unitY - row.unitHeight
        if index < rowCount then
            row.separatorY = bottom - gap - separatorHeight
            top = row.separatorY - gap
        end
    end
    local texts = {}
    for index = 1, rowCount do
        local row = rows[index]
        table.insert(texts, row.label)
        table.insert(texts, row.value)
        table.insert(texts, row.unit)
    end
    cached = {height = height, width = width, labelSize = labelSize, valueSize = valueSize,
        unitSize = unitSize, textGap = textGap, separatorHeight = separatorHeight, rowCount = rowCount,
        rows = rows, texts = texts}
    hud.fuelReadingsGeometry = cached
    return cached
end

local FUEL_VALUE_COLOR = {1, 1, 1, 1}

local function drawReadings(hud, speedMeter, centerX, baseY, height, rows, rowCount, matrix, readingStyle)
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local geometry = getReadingsGeometry(hud, speedMeter, rows, height, rowCount, matrix)

    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    for index = 1, rowCount do
        local row = rows[index]
        setTextBold(false)
        setTextColor(unpack(layout.secondaryColor))
        renderText(centerX, baseY + row.labelY, row.labelSize, row.label)
        renderText(centerX, baseY + row.unitY, row.unitSize, row.unit)
        -- Colour comes from the live sample, not the cached text geometry:
        -- a changed limit can change a warning while the printed value stays.
        local color = row.isWarning and ADS_Hud.COLOR_HINT_WARNING or (matrix and ivoryDay or FUEL_VALUE_COLOR)
        local valueY = baseY + row.valueY
        if not (matrix and hud:drawMatrixText(row.value, centerX, valueY - row.valueHeight,
            row.valueHeight, color, RenderText.ALIGN_CENTER, nil, geometry.width, index)) then
            setTextBold(true)
            setTextColor(unpack(color))
            if not (readingStyle and ADS_SpeedMeter.drawModernReading(hud, index, row.value,
                centerX, valueY, row.valueSize, color, nil, RenderText.ALIGN_CENTER, RenderText.VERTICAL_ALIGN_TOP,
                readingStyle)) then
                renderText(centerX, valueY, row.valueSize, row.value)
            end
        end

        if index < rowCount then
            local width = speedMeter:scalePixelToScreenWidth(layout.separatorWidth)
            drawFilledRect(centerX - width * 0.5, baseY + row.separatorY, width,
                geometry.separatorHeight, layout.separatorColor[1], layout.separatorColor[2], layout.separatorColor[3],
                layout.separatorColor[4] * ADS_Hud.getDashboardAlpha())
        end
    end
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

-- Rows live across frames: labels and units are looked up on unit changes, a value is
-- formatted only when its number changes, so the per-frame draw allocates nothing.
local FUEL_READING_ROWS = {
    {field = "current", distanceField = "currentKmPerLiter", labelKey = "ads_hud_fuel_instant_short"},
    {field = "average", distanceField = "averageKmPerLiter", labelKey = "ads_hud_fuel_average_short"},
    {field = "perHectare", labelKey = "ads_hud_fuel_hectare_short"}
}

local function getFuelReadingRows(hud, readings, rowCount)
    local system, mode = ADS_Units.getSystem(), ADS_Config.HUD.FUEL_MODE
    local byMass = readings ~= nil and readings.byMass == true
    local rows = hud.fuelReadingRows
    if rows == nil or hud.fuelReadingSystem ~= system or hud.fuelReadingMode ~= mode or hud.fuelReadingByMass ~= byMass then
        rows = {}
        for index, definition in ipairs(FUEL_READING_ROWS) do
            local field, labelKey = definition.field, definition.labelKey
            local kind = ADS_Config.HUD_FUEL_MODES[mode]
            if definition.distanceField == nil then
                kind = byMass and "kg/ha" or "l/ha"
                if not ADS_Units.isMetric() then labelKey = "ads_hud_fuel_acre_short" end
            elseif kind == "km/l" then
                field = definition.distanceField
                if byMass then kind = "km/kg" end
            elseif byMass then
                kind = "kg/h"
            end
            rows[index] = {
                field = field,
                factor = ADS_Units.convert(1, kind),
                decimals = kind == "l/ha" and not ADS_Units.isMetric() and 2 or 1,
                label = g_i18n:getText(labelKey),
                unit = ADS_Units.label(kind)
            }
        end
        hud.fuelReadingRows = rows
        hud.fuelReadingSystem = system
        hud.fuelReadingMode = mode
        hud.fuelReadingByMass = byMass
        hud.fuelReadingUnavailableText = g_i18n:getText("ads_hud_fuel_unavailable")
    end

    for index = 1, rowCount or #rows do
        local row = rows[index]
        local number = readings ~= nil and readings[row.field] or nil
        if row.value == nil or number ~= row.number then
            row.number = number
            row.value = number ~= nil and g_i18n:formatNumber(number * row.factor, row.decimals)
                or hud.fuelReadingUnavailableText
        end
    end
    return rows
end

local function drawFuelHousing(hud, meter, slot, centerX, baseY, height)
    if hud.fuelLcd == nil then
        hud.fuelLcd = Overlay.new(hud.modDirectory .. ADS_Hud.DASHBOARD_STATUS.texture, 0, 0, 0, 0)
    end
    local width = meter:scalePixelToScreenWidth(ADS_Hud.FUEL_READINGS_LAYOUT.frameWidth)
    drawInstrumentHousing(hud.fuelLcd, slot, true, centerX - width * 0.5, baseY, width, height)
    return hud.fuelLcd
end

function ADS_Hud.BRANDED.drawFuelReadings(hud, meter, centerX, rows, rowCount)
    local style = ADS_Hud.BRANDED
    local px, py = meter:scalePixelValuesToScreenVector(1, 1)
    local width = 32 * px
    local centerY = meter.adsBrandedCenterY
    hud.brandedFuelText = hud.brandedFuelText or {}
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    for index = 1, rowCount do
        local row = rows[index]
        local y = centerY + ((rowCount + 1) * 0.5 - index) * 44 * py + 4 * py
        local geometry = hud.brandedFuelText[index] or {}
        hud.brandedFuelText[index] = geometry
        setTextBold(true)
        setTextColor(unpack(style.dim))
        local labelSize = getDashboardTextSize(geometry, row.label, 8 * py, width, "label")
        renderText(centerX, y + 8 * py, labelSize, row.label)
        setTextColor(unpack(row.isWarning and ADS_Hud.COLOR_HINT_WARNING or FUEL_VALUE_COLOR))
        local valueSize = getDashboardTextSize(geometry, row.value, 13 * py, width, "value")
        renderText(centerX, y - 4 * py, valueSize, row.value)
        setTextBold(false)
        setTextColor(unpack(style.dim))
        local unitSize = getDashboardTextSize(geometry, row.unit, 8 * py, width, "unit")
        renderText(centerX, y - 15 * py, unitSize, row.unit)
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

function ADS_Hud:drawFuelReadings(speedMeter, centerX, baseY, height)
    local spec = speedMeter.vehicle.spec_AdvancedDamageSystem
    local matrix = ADS_Config.usesMatrixDashboard(speedMeter.vehicle)
    local rowCount = (matrix or roadPanelType(spec)) and 2 or #FUEL_READING_ROWS
    if speedMeter.adsBrandedCenterY then
        if spec ~= nil and ADS_Hud.getIsDashboardUnpowered(spec) then return end
        local rows = getFuelReadingRows(self, spec ~= nil and spec.fuelReadings or nil, rowCount)
        ADS_Hud.BRANDED.drawFuelReadings(self, speedMeter,
            centerX + speedMeter:scalePixelToScreenWidth(3), rows, rowCount)
        return
    end
    centerX = centerX + speedMeter:scalePixelToScreenWidth(ADS_Hud.FUEL_READINGS_LAYOUT.offsetX)
    -- Consumption can render before the side gauges switch to the new vehicle.
    if matrix or ADS_Config.usesFramedDigitalDashboard(speedMeter.vehicle) then
        drawFuelHousing(self, speedMeter, matrix and 4 or 5, centerX, baseY, height)
    end
    if spec ~= nil and ADS_Hud.getIsDashboardUnpowered(spec) then return end
    local rows = getFuelReadingRows(self, spec ~= nil and spec.fuelReadings or nil, rowCount)
    drawReadings(self, speedMeter, centerX, baseY, height, rows, rowCount, matrix,
        not matrix and road.getReadingStyle(speedMeter.vehicle))
end

local CLASSIC_FUEL_COLOR = {0.08, 0.09, 0.05, 1}

local function drawClassicFuelGlyph(icon, centerX, centerY, glyphWidth, glyphHeight, color)
    -- Restore the overlay for warning-lamp anchors and other HUD consumers.
    local x, y = icon:getPosition()
    local width, height = icon.width, icon.height
    local r, g, b, a = icon.r, icon.g, icon.b, icon.a
    icon:setDimension(glyphWidth, glyphHeight)
    icon:setPosition(centerX - glyphWidth * 0.5, centerY - glyphHeight * 0.5)
    icon:setColor(unpack(color))
    icon:adsHeaderOriginalRender()
    icon:setColor(r, g, b, a)
    icon:setDimension(width, height)
    icon:setPosition(x, y)
end

-- Use the same live repair slot as the later trip computers. The 1995 LCD
-- has one reading between the ribs; inverse displays add a second row.
function ADS_Hud:drawClassicFuelReading(meter, backlit, check)
    local spec = meter.vehicle.spec_AdvancedDamageSystem
    local inverse, colorLcd = hasInverseLcd(meter.vehicle), hasColorLcd(meter.vehicle)
    local slot = colorLcd and 3 or inverse and 2 or backlit and 1 or 0
    local cx, bottom, height = meter.adsFuelColumnX, meter.adsFuelColumnY, meter.adsFuelColumnHeight
    local frame = drawFuelHousing(self, meter, slot, cx, bottom, height)
    if ADS_Hud.getIsDashboardUnpowered(spec) then return end

    local color = colorLcd and ADS_Hud.getColorLcdTint(backlit) or inverse and ADS_Hud.getInverseColor(backlit) or CLASSIC_FUEL_COLOR
    local count = inverse and 2 or 1
    local rows = getFuelReadingRows(self, spec.fuelReadings, count)
    if inverse and check and not frame.segmentTestValue then frame.segmentTestValue = g_i18n:formatNumber(88.8, 1) end
    local testValue = inverse and check and frame.segmentTestValue
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local width, size = self:scalePixelValuesToScreenVector(layout.width, 11)
    local unitSize = self:scalePixelToScreenHeight(layout.unitSize)
    local glyphW, glyphH = self:scalePixelValuesToScreenVector(13, 13)
    local center = bottom + height * 0.5
    local spacing = self:scalePixelToScreenHeight(10)
    local lineWidth, lineHeight = self:scalePixelValuesToScreenVector(layout.separatorWidth, inverse and 1.3 or 0.7)
    local lineY = inverse and center or center + height * 3 / 130
    drawFilledRect(cx - lineWidth * 0.5, lineY - lineHeight * 0.5, lineWidth, lineHeight,
        color[1], color[2], color[3], 0.5 * ADS_Hud.getDashboardAlpha())
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(color))
    for index = 1, count do
        local row = rows[index]
        local value = testValue or row.value
        local y = center + height * (inverse and (index == 1 and 25.5 or -25.5) or -6) / 130
        if index == 1 then
            local glyphY = inverse and y + glyphH or center + height * 0.1
            drawClassicFuelGlyph(meter.fuelIcon, cx, glyphY, glyphW, glyphH, color)
        else
            renderText(cx, y + glyphH, spacing, "Ø")
        end
        setTextBold(true)
        renderText(cx, y, getDashboardTextSize(row, value, size, width, "classicValue"), value)
        setTextBold(false)
        renderText(cx, y - spacing, getDashboardTextSize(row, row.unit, unitSize, width, "classicUnit"), row.unit)
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

local function renderRepairIconWithFuelReadings(icon, ...)
    local speedMeter = icon.adsFuelSpeedMeter
    if not speedMeter.adsFuelReadingsActive and not speedMeter.adsDamageSelectionEnabled then
        if getIsSpeedMeterExtended(speedMeter.vehicle) then return end
        return icon.adsFuelOriginalRender(icon, ...)
    end

    local iconX, iconY = icon:getPosition()
    local sectionX = iconX - speedMeter.repairIconOffsetX
    local sectionY = iconY - speedMeter.repairIconOffsetY
    speedMeter.adsFuelDamageX = sectionX + speedMeter.repairBarOffsetX
    speedMeter.adsFuelDamageY = sectionY + speedMeter.repairBarOffsetY
    local analog = speedMeter.adsAnalogHeaders and not speedMeter.adsBrandedCenterY
    if analog then
        speedMeter.adsRepairHeader = not speedMeter.adsFuelReadingsActive
        if speedMeter.adsRepairHeader or not speedMeter.adsFuelHeader or not hasNumericLcd(speedMeter.vehicle) then return end
    end
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local baseY = speedMeter.adsFuelDamageY
    if speedMeter.fuelIcon ~= nil then
        local _, fuelIconY = speedMeter.fuelIcon:getPosition()
        baseY = fuelIconY - speedMeter.fuelIconOffsetY + speedMeter.fuelBarOffsetY
    end
    local height = fuelColumnHeight(speedMeter)
    local centerX = iconX + icon.width * 0.5
    if analog then
        -- Classic screen tint and lamp check are resolved later with the gauges.
        speedMeter.adsFuelColumnX = centerX + speedMeter:scalePixelToScreenWidth(layout.offsetX)
        speedMeter.adsFuelColumnY, speedMeter.adsFuelColumnHeight = baseY, height
    elseif speedMeter.adsFuelReadingsActive then
        ADS_Main.hud:drawFuelReadings(speedMeter, centerX, baseY, height)
    elseif not getIsSpeedMeterExtended(speedMeter.vehicle) then
        return icon.adsFuelOriginalRender(icon, ...)
    end
end

local function positionBarWithFuelReadings(bar, x, y, ...)
    local speedMeter = bar.adsFuelSpeedMeter
    bar.adsBarNeedsPosition = false
    if speedMeter.adsVintageDial then
        local dial = speedMeter.adsVintageDial
        dial.onFuel = dial.fuelX ~= nil and math.abs(x - dial.fuelX) < 0.000001 and math.abs(y - dial.fuelY) < 0.000001
    end
    bar.adsIsFuelDamageBar = speedMeter.adsFuelReadingsActive
        and speedMeter.adsFuelDamageX ~= nil and speedMeter.adsFuelDamageY ~= nil
        and math.abs(x - speedMeter.adsFuelDamageX) < 0.000001
        and math.abs(y - speedMeter.adsFuelDamageY) < 0.000001
    return bar.adsFuelOriginalSetPosition(bar, x, y, ...)
end

local function setBarMiddlePartWithFuelReadings(bar, texture, width, ...)
    bar.adsBarNeedsPosition = true
    local dial = bar.adsFuelSpeedMeter.adsVintageDial
    if dial then dial.barWidth = width end
    return bar.adsFuelOriginalSetMiddlePart(bar, texture, width, ...)
end

local function renderBarWithFuelReadings(bar, ...)
    local speedMeter = bar.adsFuelSpeedMeter
    -- DamageBarSelection changes the fill and renders without setting a
    -- position, unlike vanilla. Return that pass to the captured repair slot
    -- even if a fuel/DEF extension used the shared overlay immediately before.
    if speedMeter.adsDamageSelectionEnabled and bar.adsBarNeedsPosition
            and speedMeter.adsFuelDamageX ~= nil and speedMeter.adsFuelDamageY ~= nil then
        bar:setPosition(speedMeter.adsFuelDamageX, speedMeter.adsFuelDamageY)
    end
    -- Vanilla shares this overlay between all bars. Suppress only positions
    -- captured from the repair icon, preserving fuel/DEF regardless of order.
    if bar.adsFuelSpeedMeter.adsFuelReadingsActive and bar.adsIsFuelDamageBar then
        return
    end
    if speedMeter.adsVintageDial and ADS_SpeedMeter.drawFuelBar(speedMeter) then return end
    return bar.adsFuelOriginalRender(bar, ...)
end

-- Vanilla paints the shared three-part bar black just after the fuel icon.
-- Consume that single pass, leaving level flashes, repair and other mods alone.
local function setFuelBarColor(bar, r, g, b, a, ...)
    if bar.adsFuelBackground then
        bar.adsFuelBackground = nil
        if r == 0 and g == 0 and b == 0 and a then a = a * ADS_Hud.getDashboardAlpha(true) end
    end
    return bar:adsFuelOriginalSetColor(r, g, b, a, ...)
end

local function renderReadingsHeaderIcon(icon, ...)
    local speedMeter = icon.adsHeaderSpeedMeter
    if icon == speedMeter.fuelIcon and speedMeter.bar and not speedMeter.adsVintageDial then
        speedMeter.bar.adsFuelBackground = getIsSpeedMeterExtended(speedMeter.vehicle)
    end
    -- The digital clusters keep their own status and consumption
    -- screens. Both fuel strips follow the live position of the pump.
    if speedMeter.adsAnalogHeaders or speedMeter.adsVintageDial then
        if icon == speedMeter.gearIcon then speedMeter.adsGearHeader = true
        else
            speedMeter.adsFuelHeader = true
            local dial = speedMeter.adsVintageDial
            if dial then
                dial.fuelX = icon.x - speedMeter.fuelIconOffsetX + speedMeter.fuelBarOffsetX
                dial.fuelY = icon.y - speedMeter.fuelIconOffsetY + speedMeter.fuelBarOffsetY
            end
        end
        return
    end
    if getIsSpeedMeterExtended(speedMeter.vehicle) then return end
    return icon.adsHeaderOriginalRender(icon, ...)
end

local function installReadingsHeaderIcon(speedMeter, field)
    local icon = speedMeter[field]
    if icon ~= nil and icon.adsHeaderSpeedMeter == nil then
        -- Keep the native overlays and their live positions intact for DEF and
        -- other HUD extensions; only hide the header images under the status panel.
        icon.adsHeaderSpeedMeter = speedMeter
        icon.adsHeaderOriginalRender = icon.render
        icon.render = renderReadingsHeaderIcon
    end
end

local function installFuelReadings(speedMeter)
    installReadingsHeaderIcon(speedMeter, "gearIcon")
    installReadingsHeaderIcon(speedMeter, "fuelIcon")
    local bar = speedMeter.bar
    if not bar then return end
    if bar.setColor and not bar.adsFuelOriginalSetColor then
        bar.adsFuelOriginalSetColor = bar.setColor
        bar.setColor = setFuelBarColor
    end
    bar.adsFuelBackground = nil
    local icon = speedMeter.repairIcon
    if not icon then return end
    if icon.adsFuelSpeedMeter == nil then
        icon.adsFuelSpeedMeter = speedMeter
        icon.adsFuelOriginalRender = icon.render
        icon.render = renderRepairIconWithFuelReadings
    end
    if bar.adsFuelOriginalRender == nil then
        bar.adsFuelSpeedMeter = speedMeter
        bar.adsFuelOriginalRender = bar.render
        bar.render = renderBarWithFuelReadings
    end
    if bar.adsFuelOriginalSetPosition == nil then
        bar.adsFuelSpeedMeter = speedMeter
        bar.adsFuelOriginalSetPosition = bar.setPosition
        bar.setPosition = positionBarWithFuelReadings
    end
    if bar.setMiddlePart ~= nil and bar.adsFuelOriginalSetMiddlePart == nil then
        bar.adsFuelOriginalSetMiddlePart = bar.setMiddlePart
        bar.setMiddlePart = setBarMiddlePartWithFuelReadings
    end
end

-- DamageBarSelection appends a draw pass after ADS. Selection only changes the
-- column mode when that mod is active; consumption still belongs to the driver.
local function getSelectedDamageVehicle(vehicle)
    local function canShowSelectedDamage(object)
        return object ~= nil and object.getIsSelected ~= nil and object:getIsSelected()
            and object.getDamageShowOnHud ~= nil and object:getDamageShowOnHud()
    end

    if canShowSelectedDamage(vehicle) then
        return vehicle
    end
    -- Native selection is cached by the attacher-joint specialization. Read it
    -- during drawing so input changes take effect immediately without a timer.
    if vehicle.getSelectedImplement ~= nil then
        local selectedImplement = vehicle:getSelectedImplement()
        local object = selectedImplement ~= nil and selectedImplement.object or nil
        if canShowSelectedDamage(object) then
            return object
        end
    end
    for _, object in ipairs(vehicle.rootVehicle.childVehicles) do
        if canShowSelectedDamage(object) then
            return object
        end
    end
    return nil
end

local function finishDamageColumnDraw(speedMeter)
    -- Depending on load order, the other mod's appended pass may run after this
    -- wrapper returns. Keep the mode until the next draw starts in that case.
    if not speedMeter.adsDamageSelectionEnabled then
        speedMeter.adsFuelReadingsActive = false
    end
end

local baseSpeedMeterDraw = SpeedMeterDisplay.draw

local function originalSpeedMeterDisplayDraw(meter, ...)
    if ADS_SpeedMeter and ADS_Main and ADS_Main.hud then
        return ADS_SpeedMeter.drawPanel(meter, baseSpeedMeterDraw, ...)
    end
    return baseSpeedMeterDraw(meter, ...)
end

local function drawCompactSpeedMeter(meter, ...)
    -- Keep the full scale width for vanilla's right-to-left dial placement.
    -- Gear follows the hidden repair slot, so cancel the inset there.
    local inset = meter.repairBarScaleWidth
    local section, gear = meter.sectionOffsetX, meter.gearOffsetX
    local line, icon, text = meter.aiSeperatorOffsetX, meter.aiIconOffsetX, meter.aiTextOffsetX
    meter.adsFuelInset = inset
    meter.sectionOffsetX, meter.gearOffsetX = section - inset, gear + inset
    if line then meter.aiSeperatorOffsetX = line - inset end
    if icon then meter.aiIconOffsetX = icon - inset end
    if text then meter.aiTextOffsetX = text - inset end
    local ok, result = pcall(originalSpeedMeterDisplayDraw, meter, ...)
    meter.adsFuelInset = nil
    meter.sectionOffsetX, meter.gearOffsetX = section, gear
    meter.aiSeperatorOffsetX, meter.aiIconOffsetX, meter.aiTextOffsetX = line, icon, text
    if not ok then error(result) end
    return result
end

SpeedMeterDisplay.draw = function(self, ...)
    -- DEF Mod Pack can wrap this draw in either order. Never reuse a previous
    -- vehicle's gauge if this pass falls back to the native speedometer.
    self.adsDefDial = nil
    installSpeedMeterExtension(self)
    installFuelReadings(self)
    self.adsFuelReadingsActive = false
    self.adsFuelDamageX = nil
    self.adsFuelColumnX = nil
    self.adsFuelDamageY = nil
    self.adsAnalogHeaders, self.adsVintagePanel = false, false
    self.adsDashboardNeedle, self.adsDigitalDial = nil, nil
    self.adsBrandedCenterX, self.adsBrandedCenterY = nil, nil
    self.adsDialUsesStartupClock, self.adsModernStatus = nil, nil
    self.adsGearHeader, self.adsRepairHeader, self.adsFuelHeader = false, false, false
    self.adsDamageSelectionEnabled = g_modIsLoaded ~= nil and g_modIsLoaded.FS25_DamageBarSelection == true

    local vehicle = self.vehicle
    if vehicle == nil or not self.isVehicleDrawSafe or vehicle.rootVehicle == nil then
        return baseSpeedMeterDraw(self, ...)
    end

    self.adsAnalogHeaders = getIsSpeedMeterExtended(vehicle) and ADS_Config.usesClassicDashboard(vehicle)
    local selectedTool = self.adsDamageSelectionEnabled and getSelectedDamageVehicle(vehicle) or nil
    local columnVehicle = self.adsDamageSelectionEnabled and (selectedTool or vehicle) or vehicle
    if getIsSpeedMeterExtended(columnVehicle) and ADS_Main ~= nil and ADS_Main.hud ~= nil then
        self.adsFuelReadingsActive = self.repairIcon ~= nil and self.bar ~= nil
        local result
        if self.adsAnalogHeaders and not ADS_Hud.BRANDED.isSelected(vehicle, "speedMeter")
            and not hasNumericLcd(vehicle) and self.adsFuelReadingsActive
            and self.repairBarScaleWidth and self.sectionOffsetX and self.gearOffsetX
            and vehicle.getDamageAmount and vehicle:getDamageAmount() ~= nil then
            result = drawCompactSpeedMeter(self, ...)
        else
            result = originalSpeedMeterDisplayDraw(self, ...)
        end
        finishDamageColumnDraw(self)
        return result
    end

    local useCustomValue = false
    local customDamageAmount = 0

    if not self.adsDamageSelectionEnabled then
        for _, implement in ipairs(vehicle.rootVehicle.childVehicles) do
            if implement:getIsSelected() and implement.getDamageShowOnHud ~= nil and implement:getDamageShowOnHud() then
                selectedTool = implement
                break
            end
        end
    end

    if selectedTool ~= nil then
        useCustomValue = true
        local isSupportedADSTool = (selectedTool.spec_AdvancedDamageSystem ~= nil
            and (selectedTool.getIsADSExcluded == nil or not selectedTool:getIsADSExcluded()))
            or (ADS_ImplementState ~= nil and ADS_ImplementState.isSupportedImplement ~= nil
                and ADS_ImplementState.isSupportedImplement(selectedTool))
        if isSupportedADSTool and not self.adsDamageSelectionEnabled
            and selectedTool.getLastInspectedCondition ~= nil then
            local condition, isCompleteInspection = selectedTool:getLastInspectedCondition()
            if condition == nil then
                customDamageAmount = 0
            elseif isCompleteInspection then
                condition = math.clamp(condition, 0, 1)
                customDamageAmount = 1 - condition
            else
                condition = math.clamp(condition, 0, 1)
                if condition > 0.8 then
                    customDamageAmount = 0.0
                elseif condition > 0.6 then
                    customDamageAmount = 0.25
                elseif condition > 0.4 then
                    customDamageAmount = 0.5
                elseif condition > 0.2 then
                    customDamageAmount = 0.75
                else
                    customDamageAmount = 1.0
                end
            end
        else
            customDamageAmount = selectedTool:getDamageAmount()
        end
    end

    local originalGetDamageMethods = {}
    if useCustomValue then
        local allVehicles = vehicle.rootVehicle.childVehicles
        
        for _, v in ipairs(allVehicles) do
            originalGetDamageMethods[v] = v.getDamageAmount 
            v.getDamageAmount = function() 
                return customDamageAmount 
            end
        end
    end

    local result = originalSpeedMeterDisplayDraw(self, ...)

    if useCustomValue then
        for vehicleInstance, originalMethod in pairs(originalGetDamageMethods) do
            vehicleInstance.getDamageAmount = originalMethod
        end
    end
    finishDamageColumnDraw(self)
    return result
end

-- =====================================================================================
--                         INPUT HELP
-- =====================================================================================

local function drawCabHoldHint(display, superFunc, posX, posY, helpElement, ...)
    local keys = helpElement ~= nil and helpElement.keys or nil
    if helpElement == nil or helpElement.actionName == nil
        or (helpElement.actionName ~= InputAction.ADS_RADIATOR_FAN_REVERSAL
            and helpElement.actionName ~= InputAction.ADS_GLOW_PLUG_PREHEAT)
        or keys == nil or #keys == 0 then
        return superFunc(display, posX, posY, helpElement, ...)
    end

    -- Let the native key renderer size the HOLD + binding pill. Copy its input
    -- so cached glyphs and other controls never inherit our display-only prefix.
    local holdElement, holdKeys = {}, {}
    for key, value in pairs(helpElement) do holdElement[key] = value end
    for index, key in ipairs(keys) do holdKeys[index] = key end
    holdKeys[1] = utf8ToUpper(g_i18n:getText("input_holdButton")) .. " " .. holdKeys[1]
    holdElement.keys = holdKeys
    return superFunc(display, posX, posY, holdElement, ...)
end

InputHelpDisplay.drawInputHelpElement = Utils.overwrittenFunction(
    InputHelpDisplay.drawInputHelpElement, drawCabHoldHint)

-- =====================================================================================
--                         VEHICLE INFO PANEL
-- =====================================================================================

function ADS_Hud:showInfoVehicle(box)
    local isMotorized = self.spec_AdvancedDamageSystem ~= nil
        and (self.getIsADSExcluded == nil or not self:getIsADSExcluded())
    local isImplement = not isMotorized
        and ADS_ImplementState ~= nil
        and ADS_ImplementState.isSupportedImplement ~= nil
        and ADS_ImplementState.isSupportedImplement(self)
    if not isMotorized and not isImplement then
        return
    end

    local spec = isMotorized and self.spec_AdvancedDamageSystem or self.spec_AdvancedDamageSystemImplement
    box:addLine(g_i18n:getText('ads_ws_label_condition'), ADS_Utils.formatCondition(self:getLastInspectedCondition()))
    if isMotorized then
        box:addLine(g_i18n:getText("ads_ws_label_service_interval"), ADS_Utils.formatServiceInterval(self))
    end
    if spec ~= nil and spec.currentState ~= AdvancedDamageSystem.STATUS.READY and spec.currentState ~= AdvancedDamageSystem.STATUS.BROKEN then
        local workOrder = spec.workOrder
        local finishText = workOrder ~= nil and workOrder.hold ~= nil
            and ADS_Workshop.formatHoldStatus(workOrder.hold)
            or ADS_Utils.formatFinishTime(self:getServiceFinishTime())
        -- Self-service work has no finish clock: it shows the real time left.
        local selfServiceText = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getRemainingWorkText(self) or nil
        local maintenanceStatusText = workOrder ~= nil and workOrder.hold ~= nil
            and finishText
            or selfServiceText
            or string.format(g_i18n:getText("ads_spec_last_maintenance_until_format"), g_i18n:getText(spec.currentState), finishText)
        box:addLine(maintenanceStatusText)
    end
end

Vehicle.showInfo = Utils.appendedFunction(Vehicle.showInfo, ADS_Hud.showInfoVehicle)




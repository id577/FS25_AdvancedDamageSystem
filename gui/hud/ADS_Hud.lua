-- With power but no ignition, show dim temperatures, bus voltage and service
-- hours. Only the digits dim in preview. Without power the inline units dim
-- with the digits, while captions and gauge artwork keep their normal contrast.
-- Missing instruments keep their placeholder dots in every power state.
-- Preheating retains its independent status lamp while the key is off.
-- The engine cell pairs measured load with the driver's pedal setting.
-- The separate adjustment bar remains available even without a load display.
-- Local units apply only to the numbers and captions. Hydraulic rings,
-- warnings and the rolling fuel average keep their native scale.
-- Dispensing guns keep the latch state beside the title and bound controls below the gauges.
-- Tall notifications shift up to keep the close prompt above the HUD margin.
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
    -- Transparent light/shadow only, drawn over the vanilla background but
    -- under its scale. The base panel's opacity setting remains independent.
    depthTexture = "images/textures/ui/dashboardDepth.dds",
    depthRight = 128,
    -- Segmented arc only: each segment takes its cell's lamp colour. A lit
    -- segment also casts a glow into its cell (baked fall-off, cropped per
    -- cell like the segments) and a soft halo behind the cell's icon.
    glowTexture = "images/textures/ui/dashboardGlow.dds",
    glowTextureSize = {256, 512},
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

-- Seven instrument cells follow the existing arc and separators. Icons stay
-- left of their readings; small unit captions sit above the lower separator.
-- Captions share one size; values share one base size (shrinking per cell if wide). Flow and pressure
-- have rings with the same visible diameter as the other instrument icons.
-- Dimensions are vanilla HUD pixels, independent of screen aspect and scale.
ADS_Hud.DASHBOARD_ARC = {
    previewAlpha = 0.70,
    unavailableAlpha = 0.20,
    iconSize = 20,
    iconGlyphSize = 18,
    -- Visible alpha bounds inside each 72 px atlas slice, {x, y, w, h}.
    -- Size and align the artwork, not its uneven transparent margins.
    iconBounds = {
        engine = {0, 11, 72, 50}, coolant = {8, 10, 56, 53},
        transmission = {7, 7, 58, 58}, battery = {7, 14, 58, 39},
        hydraulicTemperature = {8, 3, 56, 67}, hydraulicFlow = {7, 7, 60, 59},
        hydraulicPressure = {7, 7, 59, 59}
    },
    ringIconSize = 9,       -- fits inside the thicker ring stroke
    ringSize = 18,
    -- The flow ring is larger and has no icon: it holds the demanded flow
    -- (l/min) in its centre and a tick at the demand's place on the scale.
    ringSizes = {hydraulicFlow = 22, hydraulicPressure = 22},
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
    captionSize = 7.5,
    captionGap = 1,
    captionRightInset = 2,
    verticalInset = 6,
    captionColor = {1, 1, 1, 0.35},
    -- Instrument captions deliberately stay in English in every game language.
    captionTexts = {
        engine = "load", coolant = "celsius",
        transmission = "celsius", battery = "volts",
        hydraulicTemperature = "celsius", hydraulicFlow = "litres/min",
        hydraulicPressure = "bars"
    },
    cellInset = 3,
    inactiveColor = {1, 1, 1, 0.18},
    order = {"engine", "coolant", "transmission", "battery", "hydraulicTemperature", "hydraulicFlow", "hydraulicPressure"},
    withReading = {engine = true, coolant = true, transmission = true, battery = true,
        hydraulicTemperature = true, hydraulicFlow = true, hydraulicPressure = true},
    withRing = {hydraulicFlow = true, hydraulicPressure = true},
    ringTrackColor = {1, 1, 1, 0.18},
    startupSweepDuration = 3500 / 1.5,
    -- Stronger fill colours for the small hydraulic rings; independent of
    -- warning-lamp colours and the text's existing warning rules.
    ringColors = {
        normal = {0.65, 0.90, 0, 1},
        warning = {1, 0.55, 0, 1},
        critical = {1, 0, 0, 1}
    },
    -- Left cell section of the hydraulic rings: pressure lights only at the
    -- relief pressure, flow when the demand exceeds the pump's maximum flow.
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
    -- Flow and pressure append their nominal maximum as a smaller grey
    -- "/max" after the value, like the service interval readout. The suffix
    -- shrinks first to fit the cell; the cell's value size reserves room
    -- for the smallest suffix, so only a wide reading shrinks within its cell.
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
    height = 28,
    offsetY = 5,
    iconSize = 18,
    padding = 7,
    gap = 6,
    textSize = 11,
    fallbackWidth = 90,
    inactiveColor = {0.45, 0.45, 0.45, 1},
    labels = {fanReversal = "FAN REVERSE", oil = "OIL", brakes = "BRAKES", warning = "GENERAL", service = "SERVICE"},
    priorities = {preheat = 6, fanReversal = 5, oil = 4, brakes = 3, warning = 2, service = 1}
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

-- A second band, a copy of the instrument arc shifted left by `shift` pixels
-- and cut to the part the arc does not cover (baked into the texture by
-- subtracting the shifted arc mask). It uses the same seven-row grid as the
-- instrument arc, one light symbol per row; the symbols are drawn in the strip
-- between both arcs. The textures are white masks tinted per state.
ADS_Hud.LIGHT_SYMBOLS = {
    shift = 48,
    texture = "images/textures/ui/lightExtension.dds",
    textureSize = {512, 512},
    panelUVs = {0, 0, 321, 512},
    iconSize = 22,
    inactiveColor = {0.5, 0.5, 0.5, 1},
    -- The vehicle counts one turn light period in turnLightRepetitionCount; the
    -- symbols are lit for the first turnLightOnMs of each period.
    turnLightPeriodMs = 1000,
    turnLightOnMs = 500,
    order = {
        {
            name = "blink_left",
            color = {0.2, 1, 0.2, 1},
            isActive = function(vehicle, hud)
                return isTurnLightActive(vehicle, hud, Lights.TURNLIGHT_LEFT)
            end
        },
        {
            name = "low",
            color = {0.2, 1, 0.2, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_DEFAULT)
                    and not isLightTypeActive(vehicle, Lights.LIGHT_TYPE_HIGHBEAM)
            end
        },
        {
            name = "high",
            color = {0.05, 0.4, 1, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_HIGHBEAM)
            end
        },
        {
            name = "work_front",
            color = {0.2, 1, 0.2, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_WORK_FRONT)
            end
        },
        {
            name = "work_back",
            color = {0.2, 1, 0.2, 1},
            isActive = function(vehicle)
                return isLightTypeActive(vehicle, Lights.LIGHT_TYPE_WORK_BACK)
            end
        },
        {
            name = "beacon",
            color = {1, 0.55, 0, 1},
            isActive = function(vehicle)
                return vehicle.spec_lights.beaconLightsActive == true
            end
        },
        {
            name = "blink_right",
            color = {0.2, 1, 0.2, 1},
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

-- Three compact readouts replace only the vanilla repair column, centred beside
-- the neighbouring fuel bar with equal, compact gaps around the separators.
-- Sizes are native HUD pixels; fuel and DEF keep their vanilla positions.
ADS_Hud.FUEL_READINGS_LAYOUT = {
    offsetX = 6,
    width = 26,
    labelSize = 7,
    valueSize = 11.5,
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

-- Whether a lamp shows its reading beside it. The engine load can be switched
-- off by the player (ADS_Config.HUD); its icon keeps the same position.
function ADS_Hud.getIndicatorHasReading(indicatorId)
    if ADS_Hud.DASHBOARD_ARC.withReading[indicatorId] ~= true then
        return false
    end

    if indicatorId == "engine" and ADS_Config.HUD ~= nil and ADS_Config.HUD.HIDE_ENGINE_LOAD == true then
        return false
    end

    return true
end

-- A lamp or gauge is fitted to machines built after its introduction year.
-- An unknown production year (no store or catalog year) does not hide it:
-- the profile's fallback year is a placeholder, not evidence.
function ADS_Hud.getIsIndicatorFitted(indicator, spec)
    return spec.isYearKnown == false or indicator.year < spec.year
end

-- Retained for callers of the previous layout. Instrument icons now always
-- stay beside their readings, including while their warning lamp is unlit.
function ADS_Hud.getIndicatorShowsCompactReading(indicatorId, isReadingVisible, isLampLit)
    return false
end

-- One grid owns all eight rules, including the top and bottom boundaries.
local function getDashboardSeparatorY(lineIndex)
    local halfHeight = ADS_Hud.SPEEDMETER_EXTENSION.halfHeight - ADS_Hud.DASHBOARD_ARC.verticalInset
    return halfHeight - lineIndex * halfHeight * 2 / #ADS_Hud.DASHBOARD_ARC.order
end

-- Left end of a rule, short of the arc's inner edge.
local function getDashboardSeparatorLeftX(y)
    return -math.sqrt(math.max(ADS_Hud.SPEEDMETER_EXTENSION.lineRadius ^ 2 - y ^ 2, 0))
        + ADS_Hud.DASHBOARD_ARC.separatorInset
end

local function getDashboardSeparatorBounds(y)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local arc = ADS_Hud.DASHBOARD_ARC
    local bandHeight = (extension.halfHeight - arc.verticalInset) * 2 / #arc.order
    local bodyHeight = math.max(arc.iconGlyphSize, arc.textSize)
    local captionTopOffset = (bandHeight - bodyHeight - arc.captionGap + arc.captionSize) * 0.5
    -- Keep a caption above the rule clear of the gauge as it curves inward.
    -- Apply the same clearance above and below the centre for balanced edges.
    local innerY = math.max(math.abs(y) - captionTopOffset, 0)
    local leftX = getDashboardSeparatorLeftX(y)
    local rightX = -math.sqrt(math.max(extension.gaugeRadius ^ 2 - innerY ^ 2, 0)) - arc.separatorInset
    local adjacentY = math.abs(getDashboardSeparatorY(1))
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

local function getDashboardSeparatorDrawBounds(y)
    local leftX = getDashboardSeparatorDrawLeftX(y)
    local rightX = getDashboardSeparatorDrawRightX(y)
    local adjacentY = math.abs(getDashboardSeparatorY(1))
    if math.abs(y) > adjacentY then
        rightX = math.min(rightX, leftX + getDashboardSeparatorDrawRightX(adjacentY) - getDashboardSeparatorDrawLeftX(adjacentY))
    end
    return leftX, rightX
end

-- Texture rows of one cell's band in the extension-sized masks
-- ({x, y, width, height}, y from the top), cut at its two separators.
local function getDashboardBandUVs(slotIndex, offsetX, textureHeight)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local toRow = textureHeight / (extension.halfHeight * 2)
    local topRow = (extension.halfHeight - getDashboardSeparatorY(slotIndex - 1)) * toRow
    local bottomRow = (extension.halfHeight - getDashboardSeparatorY(slotIndex)) * toRow
    return {offsetX, topRow, 256, bottomRow - topRow}
end

-- Vertical centre of a band, from the top of the framed grid down.
local function getDashboardSlotCenterY(slotIndex)
    return (getDashboardSeparatorY(slotIndex - 1) + getDashboardSeparatorY(slotIndex)) * 0.5
end

-- Centre the placeholder in the visible framed cell, including shortened
-- outer rules, rather than in the wider untrimmed circle-to-circle band.
local function getDashboardCellCenterX(slotIndex)
    local upperLeft, upperRight = getDashboardSeparatorDrawBounds(getDashboardSeparatorY(slotIndex - 1))
    local lowerLeft, lowerRight = getDashboardSeparatorDrawBounds(getDashboardSeparatorY(slotIndex))
    return (upperLeft + upperRight + lowerLeft + lowerRight) * 0.25
end

function ADS_Hud:new()
	local self = ADS_Hud:superClass().new(ADS_Hud_mt)
	self.vehicle = nil

    self.panelBackgroundRounded = self.modDirectory .. "images/textures/ui/panelRounded.dds"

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
    if extension.segmentedLine then
        -- One cropped segment and glow per cell, drawn with the cell's lamp.
        self.dashboardSegments = {}
        for slotIndex = 1, #ADS_Hud.DASHBOARD_ARC.order do
            local segment = Overlay.new(lineTexture, 0, 0, 0, 0)
            segment:setUVs(GuiUtils.getUVs(getDashboardBandUVs(slotIndex, extension.lineUVs[1],
                extension.textureSize[2]), extension.textureSize))
            local glow = Overlay.new(self.modDirectory .. extension.glowTexture, 0, 0, 0, 0)
            glow:setUVs(GuiUtils.getUVs(getDashboardBandUVs(slotIndex, 0, extension.glowTextureSize[2]),
                extension.glowTextureSize))
            self.dashboardSegments[slotIndex] = {segment = segment, glow = glow}
        end
        self.dashboardHalo = Overlay.new(self.modDirectory .. extension.haloTexture, 0, 0, 0, 0)
    end
    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "images/icons/hud/ads_lightSymbols.xml", "ads_LightSymbols")
    local lights = ADS_Hud.LIGHT_SYMBOLS
    self.lightExtensionPanel = Overlay.new(self.modDirectory .. lights.texture, 0, 0, 0, 0)
    self.lightExtensionPanel:setUVs(GuiUtils.getUVs(lights.panelUVs, lights.textureSize))
    self.lightExtensionPanel:setColor(unpack(extension.panelColor))
    self.lightSymbols = {}
    for slotIndex, definition in ipairs(lights.order) do
        local segment = Overlay.new(self.modDirectory .. extension.segmentedTexture, 0, 0, 0, 0)
        segment:setUVs(GuiUtils.getUVs(getDashboardBandUVs(slotIndex, extension.lineUVs[1],
            extension.textureSize[2]), extension.textureSize))
        table.insert(self.lightSymbols, {
            icon = g_overlayManager:createOverlay("ads_LightSymbols." .. definition.name, 0, 0, 0, 0),
            segment = segment,
            color = definition.color,
            isActive = definition.isActive
        })
    end
    -- Vanilla filled circle (the selected gear marker), used as the empty-slot dot.
    self.emptySlotDot = g_overlayManager:createOverlay("gui.gearBg", 0, 0, 0, 0)

    g_overlayManager:addTextureConfigFile(ADS_Hud.modDirectory .. "images/icons/hud/ads_dashboardHud.xml", "ads_DashboardHud")
    g_overlayManager:createOverlay("ads_DashboardHud.reliability", 0, 0, 0, 0)
    g_overlayManager:createOverlay("ads_DashboardHud.maintainability", 0, 0, 0, 0)

    self.indicators = {
        engine = {
            name = 'engine',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.engine", 0, 0, 0, 0),
            year = 1990
        },
        transmission = {
            name = 'transmission',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.transmission", 0, 0, 0, 0),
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
            icon = g_overlayManager:createOverlay("ads_DashboardHud.warning", 0, 0, 0, 0),
            year = 1970
        },
        oil = {
            name = 'oil',
            icon = g_overlayManager:createOverlay("ads_DashboardHud.oil", 0, 0, 0, 0),
            year = 1950
        }
    }

    self.hydraulicIndicators = {}
    for _, name in ipairs({"hydraulicTemperature", "hydraulicFlow", "hydraulicPressure"}) do
        self.hydraulicIndicators[name] = {name = name,
            icon = g_overlayManager:createOverlay("ads_DashboardHud." .. name, 0, 0, 0, 0)}
    end
    self.dashboardRingUVs = {}
    local ring = ADS_Hud.DASHBOARD_RING
    for frame = 0, ring.steps do
        self.dashboardRingUVs[frame] = GuiUtils.getUVs({
            ring.x + frame % ring.columns * ring.tileSize,
            ring.y + math.floor(frame / ring.columns) * ring.tileSize,
            ring.tileSize, ring.tileSize}, ring.textureSize)
    end
    for name in pairs(ADS_Hud.DASHBOARD_ARC.withRing) do
        local indicator = self.indicators[name] or self.hydraulicIndicators[name]
        indicator.ring = Overlay.new(self.modDirectory .. ring.texture, 0, 0, 0, 0)
        indicator.ring:setUVs(self.dashboardRingUVs[0])
        indicator.ringFill = Overlay.new(self.modDirectory .. ring.texture, 0, 0, 0, 0)
    end

    -- Cab cycle lamps share the general warning lamp's slot.
    self.fanReversalIcon = g_overlayManager:createOverlay("ads_DashboardHud.fanReversal", 0, 0, 0, 0)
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
        warning =       { cooldownMs = 1400, sampleName = "warning" },
        oil =           { cooldownMs = 1800, sampleName = "warning" }
    }

    self.indicatorValueTextSize = 0
    self.tsTempText = {
        year = 1950
    }

    self.notificationPanel = {
        x = 0.40,
        y = 0.14,   
        width = 0.20,
        padding = 0.01,
        lineHeight = 0.016,
        titleLineHeight = 0.018,
        titleSpacing = 0.006,
        titleDividerHeight = 0.001,
        dividerSpacing = 0.003,
        bottomDividerSpacing = 2,
        persistentDurationMs = 60000,
        background = self.panelBackgroundRounded,
        dividerBackground = "dataS/menu/base/graph_pixel.dds",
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
    self.throttlePedalLimitCache = nil
    self.throttlePedalLimitEndTime = 0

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
    if self.gunGlyph ~= nil then self.gunGlyph:delete() end
    if self.gunSprites ~= nil then self.gunSprites:delete() end
    self.gunGlyph, self.gunSprites = nil, nil
end

function ADS_Hud:setVehicle(vehicle)
    ADS_DebugPanel.onVehicleChanged(self, vehicle)
    if self.vehicle ~= vehicle then
        self.indicatorRuntime = {}
        self.dashboardStartupVehicle, self.dashboardStartupTime, self.dashboardStartupProgress = nil, nil, nil
        self.dashboardPowerLost, self.dashboardReboot = nil, nil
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

    if elapsed < cooldownMs then
        return false
    end

    if ADS_Audio == nil or not ADS_Audio.play(vehicle, "vehicle." .. sampleName) then
        return false
    end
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
        return
    end

    if not ADS_DebugPanel.getIsCursorActive(self) then
        self:updateNotificationMouseInput()
    end

    self:drawNotificationPanel()
    ADS_DebugPanel.draw(self)
    self:drawCanisterPour()
    self:drawFieldInspectionActivity()
    self:drawHandActivity()
    self:drawHandActionHint()
    if ADS_ServicePointHud ~= nil then ADS_ServicePointHud.draw() end

    if self.vehicle ~= nil then
        self:drawThrottlePedalLimit()
        self:drawDashboard()
    end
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

    local marginPixels = 2.5
    local trackWidth = self:scalePixelToScreenWidth(6.4)
    local trackHeight = self:scalePixelToScreenHeight(160)
    local marginWidth = self:scalePixelToScreenWidth(marginPixels)
    local marginHeight = self:scalePixelToScreenHeight(marginPixels)
    local backgroundWidth = trackWidth + marginWidth * 2
    local backgroundHeight = trackHeight + marginHeight * 2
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
    local backgroundY = speedBgY + (speedBgHeight - backgroundHeight) * 0.5 - self:scalePixelToScreenHeight(10)
    local trackX = backgroundX + marginWidth
    local trackY = backgroundY + marginHeight

    self:drawPanelBackground(self.panelBackgroundRounded, backgroundX, backgroundY, backgroundWidth, backgroundHeight, {0, 0, 0, 0.7})
    drawFilledRect(trackX, trackY, trackWidth, trackHeight, 0, 0, 0, 1)

    local fillHeight = trackHeight * value
    if fillHeight > 0 then
        local activeColor = HUD ~= nil and HUD.COLOR ~= nil and HUD.COLOR.ACTIVE or ADS_Hud.COLOR_GAME_GREEN
        drawFilledRect(trackX, trackY, trackWidth, fillHeight, unpack(activeColor))
    end

    local tickHeight = self:scalePixelToScreenHeight(2)
    for _, fraction in ipairs({0.25, 0.5, 0.75}) do
        local tickY = trackY + trackHeight * fraction - tickHeight * 0.5
        drawFilledRect(trackX, tickY, trackWidth, tickHeight, 0, 0, 0, 0.55)
    end

    local textSize = self:scalePixelToScreenHeight(16)
    local textX = backgroundX + backgroundWidth * 0.5
    local textY = backgroundY + backgroundHeight + self:scalePixelToScreenHeight(7)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(1, 1, 1, 1)
    setTextBold(true)
    renderText(textX, textY, textSize, string.format("%d%%", math.floor(value * 100 + 0.5)))
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(1, 1, 1, 1)
end

-- =====================================================================================
--                  ACTIVITY PANEL (FLUID TRANSFER / FIELD INSPECTION)
-- =====================================================================================

-- Bottom-center activity panel for fluid transfers and pre-shift field
-- inspections. An operation icon and status title sit above the progress track.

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

local GUN_WHITE = {1, 1, 1, 1}
local GUN_BADGE_BG = {0.24, 0.32, 0.015, 0.55}
local function drawGunControl(hud, gun, wheel, centerX, centerY, width)
    local w, h = hud:scalePixelToScreenWidth(23), hud:scalePixelToScreenHeight(23)
    local gap = hud:scalePixelToScreenWidth(5)
    local glyph = not wheel and getGunGlyph(hud, gun.locked, w, h) or nil
    local iconWidth = glyph and glyph:getGlyphWidth() or w
    local label = wheel and gun.wheelText or gun.actionText
    local text, size = fitActivityTitle(hud, label, hud:scalePixelToScreenHeight(12), width - iconWidth - gap)
    local modifier = gun.modifier
    local prefixWidth = modifier and getTextWidth(size, modifier) + gap or 0
    local x = centerX - (prefixWidth + iconWidth + gap + getTextWidth(size, text)) * 0.5
    if modifier then
        renderText(x, centerY, size, modifier)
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
        drawGunSprite(hud, wheel and 3 or gun.locked and 2 or 1, x, y, w, h, GUN_WHITE)
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(1, 1, 1, 1)
    renderText(x + iconWidth + gap, centerY, size, text)
end

--- fillColor (optional): colour of the filled track, game green by default.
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
    details = details or {}
    local progressValue = math.max(tonumber(progress) or 0, 0)
    local textSize = self:scalePixelToScreenHeight(13)
    local percentTextSize = self:scalePixelToScreenHeight(13)
    local smallTextSize = self:scalePixelToScreenHeight(10)
    local iconSizeX = self:scalePixelToScreenWidth(24)
    local iconSizeY = self:scalePixelToScreenHeight(24)
    local trackMinWidth = self:scalePixelToScreenWidth(300)
    local trackMaxWidth = self:scalePixelToScreenWidth(400)
    local trackHeight = self:scalePixelToScreenHeight(details.segments ~= nil and 7 or 5)
    local iconTextGap = self:scalePixelToScreenWidth(8)
    local percentGap = self:scalePixelToScreenWidth(10)
    local rowGap = self:scalePixelToScreenHeight(8)
    local paddingX = self:scalePixelToScreenWidth(14)
    local paddingY = self:scalePixelToScreenHeight(10)
    local hasLegend = details.legend ~= nil and #details.legend > 0
    local labelHeight = (showFluidMarks or hasLegend) and self:scalePixelToScreenHeight(12) or 0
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
    local minMarkPosition, maxMarkPosition = nil, nil
    local getPosition = function(value)
        return math.clamp(value, 0, 1)
    end

    if showFluidMarks and ADS_InspectionDialog ~= nil
        and ADS_InspectionDialog.getDipstickBarPosition ~= nil then
        getPosition = function(value)
            return math.clamp(ADS_InspectionDialog.getDipstickBarPosition(value), 0, 1)
        end
        minMarkPosition = ADS_InspectionDialog.DIPSTICK_MIN_POSITION
        maxMarkPosition = ADS_InspectionDialog.DIPSTICK_MAX_POSITION
    end
    local progressPosition = getPosition(progressValue)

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
    titleText, textSize = fitActivityTitle(self, titleText, textSize, maximumTitleWidth)
    local titleWidth = getTextWidth(textSize, titleText)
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

    self:drawPanelBackground(self.panelBackgroundRounded, backgroundX, backgroundY, backgroundWidth, backgroundHeight, {0, 0, 0, 0.78})

    -- Dedicated activity overlays avoid mutating the dashboard's shared icons.
    local icon = self:getActivityIcon(iconName)
    icon:setPosition(contentX, headerY)
    icon:setDimension(iconSizeX, iconSizeY)
    icon:setColor(1, 1, 1, 1)
    icon:render()

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(1, 1, 1, 1)
    renderText(contentX + iconSizeX + iconTextGap, headerY + iconSizeY * 0.5, textSize, titleText)

    if badgeText ~= nil then
        local x = contentX + iconSizeX + iconTextGap * 2 + titleWidth
        local y = headerY + iconSizeY * 0.5
        local half = self:scalePixelToScreenHeight(8)
        self:drawPanelBackground(self.panelBackgroundRounded, x, y - half, badgeWidth, half * 2, GUN_BADGE_BG)
        drawGunSprite(self, 4, x + self:scalePixelToScreenWidth(5), y - self:scalePixelToScreenHeight(6),
            self:scalePixelToScreenWidth(12), self:scalePixelToScreenHeight(12), ADS_Hud.COLOR_GAME_GREEN)
        setTextBold(true)
        setTextColor(unpack(ADS_Hud.COLOR_GAME_GREEN))
        renderText(x + self:scalePixelToScreenWidth(21), y, badgeSize, badgeText)
        setTextColor(1, 1, 1, 1)
    end
    setTextAlignment(RenderText.ALIGN_RIGHT)
    setTextBold(true)
    renderText(contentX + trackWidth, headerY + iconSizeY * 0.5, percentTextSize, percentText)
    setTextBold(false)

    drawFilledRect(contentX, trackY, trackWidth, trackHeight, 0.16, 0.16, 0.16, 0.9)
    if details.segments ~= nil then
        local amount = 0
        for _, segment in ipairs(details.segments) do
            local fromX = contentX + trackWidth * getPosition(amount)
            amount = amount + math.max(tonumber(segment.amount) or 0, 0)
            local toX = contentX + trackWidth * getPosition(amount)
            if toX > fromX then
                drawFilledRect(fromX, trackY, toX - fromX, trackHeight, unpack(segment.color or ADS_Hud.COLOR_GAME_GREEN))
            end
        end
    else
        local fillWidth = trackWidth * progressPosition
        if fillWidth > 0 then
            drawFilledRect(contentX, trackY, fillWidth, trackHeight, unpack(fillColor or ADS_Hud.COLOR_GAME_GREEN))
        end
    end

    local highlightFrom = tonumber(details.highlightFrom)
    if highlightFrom ~= nil and details.highlightColor ~= nil then
        local fromX = contentX + trackWidth * getPosition(highlightFrom)
        local toX = contentX + trackWidth * progressPosition
        if toX > fromX then
            drawFilledRect(fromX, trackY, toX - fromX, trackHeight, unpack(details.highlightColor))
        end
    end

    if minMarkPosition ~= nil and maxMarkPosition ~= nil then
        local markWidth = self:scalePixelToScreenWidth(1)
        local markHeight = trackHeight + self:scalePixelToScreenHeight(4)
        for _, position in ipairs({minMarkPosition, maxMarkPosition}) do
            local markX = contentX + trackWidth * position - markWidth * 0.5
            drawFilledRect(markX, trackY - (markHeight - trackHeight) * 0.5, markWidth, markHeight, 1, 1, 1, 0.9)
        end

        local markLabelY = labelY + labelHeight * 0.5
        setTextAlignment(RenderText.ALIGN_CENTER)
        renderText(contentX + trackWidth * minMarkPosition, markLabelY, self:scalePixelToScreenHeight(9), "MIN")
        renderText(contentX + trackWidth * maxMarkPosition, markLabelY, self:scalePixelToScreenHeight(9), "MAX")
    elseif hasLegend then
        local chipSize = self:scalePixelToScreenHeight(7)
        local chipWidth = self:scalePixelToScreenWidth(7)
        local chipGap = self:scalePixelToScreenWidth(4)
        local entryGap = self:scalePixelToScreenWidth(12)
        local x = contentX
        -- Three times the gap a centred chip would leave under the track;
        -- the legend moves down inside its own row, nothing else shifts.
        local legendGap = (labelHeight - chipSize) * 0.5 * 3
        local legendY = labelY + labelHeight - legendGap - chipSize * 0.5
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextColor(0.8, 0.8, 0.8, 1)
        for _, entry in ipairs(details.legend) do
            drawFilledRect(x, legendY - chipSize * 0.5, chipWidth, chipSize, unpack(entry.color or ADS_Hud.COLOR_GAME_GREEN))
            x = x + chipWidth + chipGap
            renderText(x, legendY, smallTextSize, entry.text)
            x = x + getTextWidth(smallTextSize, entry.text) + entryGap
        end
        setTextColor(1, 1, 1, 1)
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

        setTextColor(0.8, 0.8, 0.8, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
        renderText(contentX, rowCenterY, sourceLabelSize, sourceLabel)
        setTextAlignment(RenderText.ALIGN_RIGHT)
        renderText(contentX + trackWidth, rowCenterY, smallTextSize, valueText)
        setTextColor(1, 1, 1, 1)

        local barY = rowCenterY - sourceTrackHeight * 0.5
        drawFilledRect(barX, barY, barWidth, sourceTrackHeight, 0.16, 0.16, 0.16, 0.9)
        local sourceFill = barWidth * math.clamp(tonumber(source.fraction) or 0, 0, 1)
        if sourceFill > 0 then
            drawFilledRect(barX, barY, sourceFill, sourceTrackHeight, unpack(source.color or ADS_Hud.COLOR_GAME_GREEN))
        end
    end

    if gun ~= nil then
        setTextAlignment(RenderText.ALIGN_LEFT)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
        setTextColor(0.8, 0.8, 0.8, 1)
        if controls then
            local lineX, lineY = self:scalePixelToScreenWidth(1), self:scalePixelToScreenHeight(1)
            local dividerY = gunY + gunHintHeight - gunGap - lineY
            local centerY = (backgroundY + dividerY) * 0.5
            local halfWidth = trackWidth * 0.5
            drawFilledRect(contentX, dividerY, trackWidth, lineY, 1, 1, 1, 0.24)
            drawFilledRect(contentX + halfWidth, centerY - lineY * 9, lineX, lineY * 18, 1, 1, 1, 0.28)
            local available = halfWidth - self:scalePixelToScreenWidth(10)
            drawGunControl(self, gun, false, contentX + halfWidth * 0.5, centerY, available)
            drawGunControl(self, gun, true, contentX + halfWidth * 1.5, centerY, available)
        elseif gun.modifier then
            drawGunControl(self, gun, true, contentX + trackWidth * 0.5, gunY + gunHintHeight * 0.5, trackWidth)
        end
        local flowY = gunY + gunHintHeight
        if not gun.hideFlow and gun.expansion > 0.75 then
            local flowText = string.format("%d%%  ·  %s", math.floor(gun.percent + 0.5), gun.rateText)
            renderText(contentX, flowY + gunFlowHeight - self:scalePixelToScreenHeight(7), smallTextSize,
                g_i18n:getText("ads_gun_flow"))
            setTextAlignment(RenderText.ALIGN_RIGHT)
            renderText(contentX + trackWidth, flowY + gunFlowHeight - self:scalePixelToScreenHeight(7), smallTextSize, flowText)
            local barY = flowY
            drawFilledRect(contentX, barY, trackWidth, sourceTrackHeight, 0.16, 0.16, 0.16, 0.9)
            drawFilledRect(contentX, barY, trackWidth * math.clamp(gun.percent / gun.maximum, 0, 1), sourceTrackHeight,
                unpack(ADS_Hud.COLOR_GAME_GREEN))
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
-- Waste transfers share the pump panel and keep the native action hint.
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
        and ADS_InspectionDialog.getDipstickBarColor ~= nil and ADS_InspectionDialog.getDipstickBarColor(display.level) or nil
    local details = {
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
    if ADS_Canisters == nil then
        return
    end

    local now = g_time or 0
    local player = g_localPlayer
    local held = player ~= nil and (player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool) or nil
    local percent, rate, locked, showAdjustment
    if ADS_OilBarrels ~= nil and ADS_OilBarrels.getGunFlowHud ~= nil then
        percent, rate, locked, showAdjustment = ADS_OilBarrels.getGunFlowHud(held)
    end
    if percent == nil then self.gunGlyphAction = nil end
    local gunPour
    local display = getDrumFillDisplay(self.canisterPourDisplayCache) or ADS_Canisters.getLocalPourDisplay()
    if display == nil and ADS_OilBarrels ~= nil then
        gunPour = ADS_OilBarrels.getLocalPourDisplay()
        display = gunPour
    end
    if display == nil and ADS_OilDrainCart ~= nil then
        display = ADS_OilDrainCart.getLocalPourDisplay()
    end
    if display ~= nil then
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

-- Available actions use the native bottom context display and its bound
-- input glyph. This panel remains for explanations and restrictions only.
-- Held items refresh their cached texts from onDraw; raycasts stay on their
-- existing update timers. Activities and notifications take precedence.

local HAND_ACTION_HINT_LIFETIME_MS = 250

--- Submit every frame, like the game's attach context. Never replace a
--- higher-priority native interaction (refuelling, unloading, etc.).
function ADS_Hud.showHandActionContext(text, iconPath, inputAction, actionText, keepDuringWastePump)
    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    local missionHud = g_currentMission ~= nil and g_currentMission.hud or nil
    local display = missionHud ~= nil and missionHud.contextActionDisplay or nil
    if hud == nil or display == nil or ContextActionDisplay == nil or text == nil or text == ""
        or inputAction == nil then
        return
    end

    local notification = hud.notificationPanel
    if notification ~= nil and notification.isVisible and notification.text ~= nil
        and (g_time or 0) < (notification.endTime or 0) then
        return
    end
    local pour = hud.canisterPourDisplayCache
    if hud.fieldInspectionActivityProgress ~= nil or hud.handActivity ~= nil
        or (pour ~= nil and not (keepDuringWastePump and WASTE_POUR_SOURCES[pour.sourceKind or ""])) then
        return
    end

    local priority = HUD.CONTEXT_PRIORITY.LOW
    display:setContext(inputAction, ContextActionDisplay.CONTEXT_ICON.ATTACH, text, priority, actionText or text)
    -- Remember only an accepted context. Another native interaction may win
    -- later in this frame; the draw hook checks ownership again.
    if display.contextAction == inputAction and display.text == utf8ToUpper(text)
        and display.contextPriority == priority then
        hud.handActionContext = hud.handActionContext or {}
        local context = hud.handActionContext
        context.inputAction = inputAction
        context.text = display.text
        context.actionText = display.actionText
        context.iconPath = iconPath
    end
end

-- Keep the native layout, controls and priority handling. Swap only the icon
-- during its draw so setContext can still use the game's atlas-backed overlay.
local function drawHandActionContext(display, superFunc, ...)
    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    local context = hud ~= nil and hud.handActionContext or nil
    if context == nil or context.iconPath == nil or display.contextAction ~= context.inputAction
        or display.text ~= context.text or display.actionText ~= context.actionText then
        return superFunc(display, ...)
    end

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

    self:drawPanelBackground(self.panelBackgroundRounded, backgroundX, backgroundY, backgroundWidth, backgroundHeight, {0, 0, 0, 0.78})

    if iconPath ~= nil then
        local icon = self:getModIcon(iconPath)
        icon:setPosition(contentX, contentY)
        icon:setDimension(iconSizeX, iconSizeY)
        icon:setColor(1, 1, 1, 1)
        icon:render()
    end

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    if self.handActionHintColor ~= nil then
        setTextColor(unpack(self.handActionHintColor))
    else
        setTextColor(1, 1, 1, 1)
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
function ADS_Hud.showNotification(text, durationMs, title, playSound)
    if ADS_Main ~= nil and ADS_Main.hud ~= nil and type(ADS_Main.hud.setNotification) == "function" then
        return ADS_Main.hud:setNotification(text, durationMs, title, playSound)
    end
    return false
end

function ADS_Hud.hideNotification()
    if ADS_Main ~= nil and ADS_Main.hud ~= nil then
        ADS_Main.hud:clearNotification()
    end
end

function ADS_Hud:setNotification(text, durationMs, title, playSound)
    local panel = self.notificationPanel
    if panel == nil then return false end
    local normalizedText = tostring(text or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local normalizedTitle = tostring(title or ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    local parsedDurationMs = tonumber(durationMs)

    if normalizedText == "" then
        self:clearNotification()
        return false
    end

    if normalizedTitle == "" then
        normalizedTitle = nil
    else
        normalizedTitle = utf8ToUpper(normalizedTitle)
    end

    panel.title = normalizedTitle
    panel.text = normalizedText
    panel.isPersistent = parsedDurationMs ~= nil and parsedDurationMs <= 0
    panel.endTime = panel.isPersistent
        and (g_time + math.max(panel.persistentDurationMs or 25000, 0))
        or (g_time + math.max(parsedDurationMs or 3000, 0))
    panel.isVisible = true

    if playSound and ADS_Audio ~= nil then
        ADS_Audio.play2D("ui.notification")
    end
    return true
end

function ADS_Hud:clearNotification()
    local panel = self.notificationPanel
    panel.title = nil
    panel.text = nil
    panel.layout = nil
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

    return panel ~= nil and panel.isVisible and panel.isPersistent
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

    for word in tostring(text or ""):gmatch("%S+") do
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

function ADS_Hud:drawNotificationDivider(x, y, width, height, color)
    local snappedX = math.floor(x * g_screenWidth + 0.5) / g_screenWidth
    local snappedY = math.floor(y * g_screenHeight + 0.5) / g_screenHeight
    local snappedWidth = math.max(math.floor(width * g_screenWidth + 0.5) / g_screenWidth, 1 / g_screenWidth)
    local snappedHeight = math.max(math.floor(height * g_screenHeight + 0.5) / g_screenHeight, 1 / g_screenHeight)

    local overlay = Overlay.new(self.notificationPanel.dividerBackground, snappedX, snappedY, snappedWidth, snappedHeight)
    overlay:setColor(unpack(color))
    overlay:render()
end

function ADS_Hud:getNotificationCloseGlyph(glyphWidth, glyphHeight)
    if g_inputDisplayManager == nil or InputGlyphElement == nil or InputAction == nil or InputAction.ADS_CLOSE_NOTIFICATION == nil then
        return nil
    end

    if self.notificationCloseGlyph == nil then
        self.notificationCloseGlyph = InputGlyphElement.new(g_inputDisplayManager, glyphWidth, glyphHeight)
        self.notificationCloseGlyph:setKeyboardGlyphColor(ADS_Hud.COLOR_GAME_GREEN, {0, 0, 0, 0.8})
        self.notificationCloseGlyph:setButtonGlyphColor(ADS_Hud.COLOR_GAME_GREEN)
    elseif self.notificationCloseGlyph.baseWidth ~= glyphWidth or self.notificationCloseGlyph.baseHeight ~= glyphHeight then
        self.notificationCloseGlyph:delete()
        self.notificationCloseGlyph = InputGlyphElement.new(g_inputDisplayManager, glyphWidth, glyphHeight)
        self.notificationCloseGlyph:setKeyboardGlyphColor(ADS_Hud.COLOR_GAME_GREEN, {0, 0, 0, 0.8})
        self.notificationCloseGlyph:setButtonGlyphColor(ADS_Hud.COLOR_GAME_GREEN)
        self.notificationCloseGlyphInputMode = nil
    end

    local inputMode = g_inputBinding ~= nil and g_inputBinding:getInputHelpMode() or nil
    if self.notificationCloseGlyphInputMode ~= inputMode then
        self.notificationCloseGlyph:setAction(InputAction.ADS_CLOSE_NOTIFICATION, nil, nil, true)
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

function ADS_Hud:renderPanelQuad(texturePath, x, y, width, height, color, uvs)
    if texturePath == nil or width <= 0 or height <= 0 then
        return
    end

    local overlay = Overlay.new(texturePath, x, y, width, height)
    if uvs ~= nil then
        overlay:setUVs(GuiUtils.getUVs(uvs, {ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE, ADS_Hud.ROUNDED_PANEL_TEXTURE_SIZE}))
    end

    overlay:setColor(color[1], color[2], color[3], color[4] or 1)
    overlay:render()
end

function ADS_Hud:drawPanelBackground(texturePath, x, y, width, height, color)
    local panelColor = color or {0, 0, 0, 0.7}
    if texturePath == nil then
        return
    end

    local panelX, panelY, panelWidth, panelHeight = self:snapScreenRect(x, y, width, height)
    local cornerWidth = math.min(
        math.floor(self:scalePixelToScreenWidth(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenWidth + 0.5) / g_screenWidth,
        panelWidth * 0.5
    )
    local cornerHeight = math.min(
        math.floor(self:scalePixelToScreenHeight(ADS_Hud.ROUNDED_PANEL_CORNER_SIZE) * g_screenHeight + 0.5) / g_screenHeight,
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

    self:renderPanelQuad(texturePath, leftX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomLeft)
    self:renderPanelQuad(texturePath, centerX, bottomY, centerWidth, cornerHeight, panelColor, uv.bottom)
    self:renderPanelQuad(texturePath, rightX, bottomY, cornerWidth, cornerHeight, panelColor, uv.bottomRight)

    self:renderPanelQuad(texturePath, leftX, centerY, cornerWidth, centerHeight, panelColor, uv.left)
    self:renderPanelQuad(texturePath, centerX, centerY, centerWidth, centerHeight, panelColor, uv.center)
    self:renderPanelQuad(texturePath, rightX, centerY, cornerWidth, centerHeight, panelColor, uv.right)

    self:renderPanelQuad(texturePath, leftX, topY, cornerWidth, cornerHeight, panelColor, uv.topLeft)
    self:renderPanelQuad(texturePath, centerX, topY, centerWidth, cornerHeight, panelColor, uv.top)
    self:renderPanelQuad(texturePath, rightX, topY, cornerWidth, cornerHeight, panelColor, uv.topRight)
end

function ADS_Hud:drawNotificationPanel()
    local panel = self.notificationPanel
    if panel == nil or not panel.isVisible or panel.text == nil then
        return
    end

    if g_time >= panel.endTime then
        self:clearNotification()
        return
    end

    local titleTextSize = self.text.headerSize
    local textSize = self.text.normalSize + 0.003
    local fullTextWidth = panel.width - panel.padding * 2
    -- Cache only the current line breaks. Position, expiry and input hints stay live.
    local scaleX, scaleY = self:scalePixelValuesToScreenVector(1, 1)
    local layout = panel.layout
    if layout == nil or layout.title ~= panel.title or layout.text ~= panel.text
        or layout.width ~= fullTextWidth or layout.titleSize ~= titleTextSize or layout.textSize ~= textSize
        or layout.screenWidth ~= g_screenWidth or layout.screenHeight ~= g_screenHeight
        or layout.scaleX ~= scaleX or layout.scaleY ~= scaleY then
        setTextBold(false)
        layout = {
            title = panel.title, text = panel.text, width = fullTextWidth,
            titleSize = titleTextSize, textSize = textSize,
            screenWidth = g_screenWidth, screenHeight = g_screenHeight,
            scaleX = scaleX, scaleY = scaleY,
            titleLines = panel.title and self:wrapNotificationText(panel.title, fullTextWidth, titleTextSize) or {},
            lines = self:wrapNotificationText(panel.text, fullTextWidth, textSize)
        }
        panel.layout = layout
    end

    local titleLines, lines = layout.titleLines, layout.lines
    local baseHeight = panel.padding * 2 + panel.lineHeight
    local hasTitle = #titleLines > 0
    local titleSpacing = hasTitle and panel.titleSpacing or 0
    local titleDividerHeight = hasTitle and panel.titleDividerHeight or 0
    local titleTextExtraSpacing = hasTitle and self:scalePixelToScreenHeight(10) or 0
    local dividerSpacing = hasTitle and (panel.dividerSpacing + self:scalePixelToScreenHeight(5)) or 0
    local bottomDividerTextSpacing = hasTitle and self:scalePixelToScreenHeight((panel.bottomDividerSpacing or 2) + 2) or 0
    local closeGlyphVisible = panel.isPersistent and hasTitle
    local closeGlyphWidth = closeGlyphVisible and self:scalePixelToScreenWidth(panel.closeGlyphSize or 18) or 0
    local closeGlyphHeight = closeGlyphVisible and self:scalePixelToScreenHeight(panel.closeGlyphSize or 18) or 0
    local topSectionHeight = hasTitle and (panel.padding + (#titleLines * panel.titleLineHeight) + dividerSpacing + titleDividerHeight) or 0
    local bottomSectionHeight = hasTitle and (topSectionHeight + dividerSpacing + bottomDividerTextSpacing) or 0
    local dynamicHeight = hasTitle
        and (panel.padding + (#titleLines * panel.titleLineHeight) + titleSpacing + titleTextExtraSpacing + (#lines * panel.lineHeight) + bottomSectionHeight)
        or (panel.padding * 2 + (#lines * panel.lineHeight))
    local anchorCenterY = panel.y + baseHeight * 0.5
    local panelY = math.max(g_hudAnchorBottom or 0.02, anchorCenterY - dynamicHeight * 0.5)

    self:drawPanelBackground(
        panel.background,
        panel.x,
        panelY,
        panel.width,
        dynamicHeight,
        {0, 0, 0, 0.72}
    )

    local centerX = panel.x + panel.width * 0.5
    local currentY = panelY + dynamicHeight - panel.padding

    if hasTitle then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
        setTextBold(true)
        setTextColor(unpack(ADS_Hud.COLOR_GAME_GREEN))

        for _, line in ipairs(titleLines) do
            renderText(centerX, currentY, titleTextSize, line)
            currentY = currentY - panel.titleLineHeight
        end

        local dividerWidth = panel.width - panel.padding * 2
        local dividerY = currentY - dividerSpacing - titleDividerHeight * 0.5
        self:drawNotificationDivider(panel.x + panel.padding, dividerY, dividerWidth, titleDividerHeight, ADS_Hud.COLOR_GAME_GREEN)

        currentY = currentY - panel.titleSpacing - titleTextExtraSpacing
    end

    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    setTextBold(false)
    setTextColor(1, 1, 1, 1)

    for _, line in ipairs(lines) do
        renderText(centerX, currentY, textSize, line)
        currentY = currentY - panel.lineHeight
    end

    if hasTitle then
        local dividerWidth = panel.width - panel.padding * 2
        local bottomDividerY = currentY - dividerSpacing - bottomDividerTextSpacing - titleDividerHeight * 0.5
        self:drawNotificationDivider(panel.x + panel.padding, bottomDividerY, dividerWidth, titleDividerHeight, ADS_Hud.COLOR_GAME_GREEN)

        if closeGlyphVisible then
            local glyph = self:getNotificationCloseGlyph(closeGlyphWidth, closeGlyphHeight)
            if glyph ~= nil then
                local glyphWidth = glyph:getGlyphWidth()
                local okText = "OK"
                local okTextSize = textSize
                local textSpacing = self:scalePixelToScreenWidth(panel.closeGlyphTextSpacing or 6)
                local okTextWidth = getTextWidth(okTextSize, okText)
                local glyphX = centerX - (glyphWidth + textSpacing + okTextWidth) * 0.5
                local glyphY = panelY + math.max((topSectionHeight - titleDividerHeight - closeGlyphHeight) * 0.5, 0)
                glyph:setPosition(glyphX, glyphY)
                glyph:draw()

                setTextAlignment(RenderText.ALIGN_LEFT)
                setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
                setTextBold(true)
                setTextColor(1, 1, 1, 0.95)
                renderText(glyphX + glyphWidth + textSpacing - self:scalePixelToScreenWidth(4), glyphY + closeGlyphHeight * 0.5 + self:scalePixelToScreenHeight(2), okTextSize, okText)
            end
        end
    end

    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
end

-- =====================================================================================
--                              DASHBOARD
-- =====================================================================================

-- Reversible fan cycle: returns the fan lamp colour while a cycle runs, else
-- nil, and plays the cab signal once per SIGNAL_INTERVAL. Evaluated every
-- frame only while a cycle is shown: the flash has to start with the tone,
-- which a timer step would visibly delay. Outside a cycle it is one lookup.
function ADS_Hud:updateFanReversalLamp(vehicle)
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
        if config.SIGNAL_ENABLED == true and ADS_Audio ~= nil then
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

-- Synchronize the flash and chime on rendered frames. Only chime on READY
-- if the driver saw the heating phase of the cycle. A request on a warm engine
-- gets one steady silent flash. Returns the lamp color and its indication.
function ADS_Hud:updatePreheatLamp(vehicle, isStarting)
    if isStarting or ADS_GlowPlugs == nil or self.preheatIcon == nil or not ADS_GlowPlugs.isActive(vehicle) then
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        if not isStarting and ADS_GlowPlugs ~= nil and self.preheatIcon ~= nil and ADS_GlowPlugs.isNotNeeded(vehicle) then
            return PREHEAT_LAMP.notNeededColor, "preheatNotNeeded"
        end
        return nil
    end

    local indicator = ADS_Config.COMPONENTS.GLOW_PLUGS.INDICATOR
    if ADS_GlowPlugs.isReady(vehicle) then
        local wasHeating = self.preheatSignalStart ~= nil
        self.preheatSignalStart, self.preheatToneIndex = nil, nil
        if wasHeating and indicator.SIGNAL_ENABLED and ADS_Audio ~= nil then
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
        if indicator.SIGNAL_ENABLED and ADS_Audio ~= nil then ADS_Audio.play(vehicle, "vehicle.fanReversalSignal") end
    end

    if elapsed - toneIndex * indicator.SIGNAL_INTERVAL < indicator.FLASH_DURATION then
        return PREHEAT_LAMP.color, "preheat"
    end
    return PREHEAT_LAMP.dimColor, "preheat"
end

function ADS_Hud:storeScaledValues()
    local arc = ADS_Hud.DASHBOARD_ARC

    for slotIndex, indicatorId in ipairs(arc.order) do
        local indicator = self.indicators[indicatorId] or self.hydraulicIndicators[indicatorId]
        local iconSlotSize = arc.iconSize
        local glyphSize = arc.withRing[indicatorId] and arc.ringIconSize or arc.iconGlyphSize
        local bounds = arc.iconBounds[indicatorId]
        local glyphScale = glyphSize / math.max(bounds[3], bounds[4])
        local iconSize = 72 * glyphScale
        local iconWidth, iconHeight = self:scalePixelValuesToScreenVector(iconSize, iconSize)
        local bandBottomY = getDashboardSeparatorY(slotIndex)
        local bandHeight = getDashboardSeparatorY(slotIndex - 1) - bandBottomY
        local ringSize = arc.ringSizes[indicatorId] or arc.ringSize
        -- The vertical layout keeps the standard ring: a larger ring stays left of
        -- the right-aligned caption instead of pushing it onto the lower rule.
        local bodyHeight = math.max(arc.withRing[indicatorId] and arc.ringSize or glyphSize, arc.textSize)
        local contentHeight = bodyHeight + arc.captionGap + arc.captionSize
        local captionBottomY = bandBottomY + (bandHeight - contentHeight) * 0.5
        local iconCenterY = getDashboardSlotCenterY(slotIndex)
        local centerY = iconCenterY + (arc.captionSize + arc.captionGap) * 0.5
        -- Keep the icon's outer corners and the reading's inner corners
        -- clear of the curved edges, using each element's own height.
        local extentY = math.abs(iconCenterY) + iconSlotSize * 0.5
        local innerY = math.max(math.abs(centerY) - arc.textSize * 0.5, 0)
        local extension = ADS_Hud.SPEEDMETER_EXTENSION
        local leftX = -math.sqrt(math.max(extension.lineRadius ^ 2 - extentY ^ 2, 0)) + arc.cellInset
        local rightX = -math.sqrt(math.max(extension.gaugeRadius ^ 2 - innerY ^ 2, 0)) - arc.cellInset
        local iconRightX = leftX + iconSlotSize
        local iconCenterX = iconRightX - arc.iconGlyphSize * 0.5
        -- A ring larger than the icon slot grows to the left (into the round
        -- part of the cell), so the value keeps its place and gap; its glyph
        -- stays centred inside the ring.
        if arc.withRing[indicatorId] then iconCenterX = iconRightX - ringSize * 0.5 end
        local glyphRightX = arc.withRing[indicatorId] and iconCenterX + bounds[3] * glyphScale * 0.5 or iconRightX
        indicator.offsetX, indicator.offsetY = self:scalePixelValuesToScreenVector(
            glyphRightX - (bounds[1] + bounds[3]) * glyphScale,
            iconCenterY - (72 - bounds[2] - bounds[4] * 0.5) * glyphScale)
        indicator.textOffsetX, indicator.textOffsetY = self:scalePixelValuesToScreenVector(
            iconRightX + arc.textGap, centerY)
        indicator.textWidth = self:scalePixelToScreenWidth(rightX - iconRightX - arc.textGap)
        indicator.textGeometry = nil
        local captionTopY = captionBottomY + arc.captionSize
        local outerY = math.max(math.abs(captionBottomY), math.abs(captionTopY))
        local lineLeftX, lineRightX = getDashboardSeparatorBounds(bandBottomY)
        local captionLeftX = math.max(lineLeftX + arc.captionRightInset,
            -math.sqrt(math.max(extension.lineRadius ^ 2 - outerY ^ 2, 0)) + arc.cellInset)
        local captionRightX = lineRightX - arc.captionRightInset
        indicator.captionOffsetX, indicator.captionOffsetY = self:scalePixelValuesToScreenVector(
            captionRightX, captionBottomY)
        indicator.captionWidth = self:scalePixelToScreenWidth(captionRightX - captionLeftX)
        indicator.icon:setDimension(iconWidth, iconHeight)
        if indicator.ring ~= nil then
            local ring = ADS_Hud.DASHBOARD_RING
            local ringBounds = ring.bounds
            local ringScale = ringSize / math.max(ringBounds[3], ringBounds[4])
            local ringOverlaySize = ring.tileSize * ringScale
            local ringX = iconCenterX
            indicator.ringOffsetX, indicator.ringOffsetY = self:scalePixelValuesToScreenVector(
                ringX - (ringBounds[1] + ringBounds[3] * 0.5) * ringScale,
                iconCenterY - (ring.tileSize - ringBounds[2] - ringBounds[4] * 0.5) * ringScale)
            indicator.ring:setDimension(self:scalePixelValuesToScreenVector(ringOverlaySize, ringOverlaySize))
            indicator.ringFill:setDimension(self:scalePixelValuesToScreenVector(ringOverlaySize, ringOverlaySize))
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
            indicator.demandTick = nil
        end
        local haloHalf = ADS_Hud.SPEEDMETER_EXTENSION.haloSize * 0.5
        indicator.haloOffsetX, indicator.haloOffsetY = self:scalePixelValuesToScreenVector(
            iconCenterX - haloHalf, iconCenterY - haloHalf)
        local cell = self.dashboardSegments ~= nil and self.dashboardSegments[slotIndex] or nil
        if cell ~= nil then
            local bandTopY = getDashboardSeparatorY(slotIndex - 1)
            cell.offsetX, cell.offsetY = self:scalePixelValuesToScreenVector(-extension.outerRadius, bandBottomY)
            local width, height = self:scalePixelValuesToScreenVector(extension.outerRadius, bandTopY - bandBottomY)
            cell.segment:setDimension(width, height)
            cell.glow:setDimension(width, height)
        end
        local dotHalf = arc.emptySlotDotSize * 0.5
        indicator.emptyDotOffsetX, indicator.emptyDotOffsetY = self:scalePixelValuesToScreenVector(
            getDashboardCellCenterX(slotIndex) - dotHalf, iconCenterY - dotHalf)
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
    local lightExtension = ADS_Hud.SPEEDMETER_EXTENSION
    self.lightExtensionPanelWidth, self.lightExtensionPanelHeight = self:scalePixelValuesToScreenVector(
        lightExtension.outerRadius + lights.shift, lightExtension.halfHeight * 2)
    for slotIndex, lightSymbol in ipairs(self.lightSymbols) do
        local bandBottomY = getDashboardSeparatorY(slotIndex)
        local iconCenterY = getDashboardSlotCenterY(slotIndex)
        -- Centre the symbol in the strip between both arcs at its own height.
        local leftX = -math.sqrt(math.max(lightExtension.lineRadius ^ 2 - iconCenterY ^ 2, 0)) - lights.shift + arc.cellInset
        local rightX = -math.sqrt(math.max(lightExtension.outerRadius ^ 2 - iconCenterY ^ 2, 0)) - arc.cellInset
        local iconCenterX = (leftX + rightX) * 0.5
        local haloHalf = lightExtension.haloSize * 0.5
        lightSymbol.offsetX, lightSymbol.offsetY = self:scalePixelValuesToScreenVector(
            iconCenterX - lights.iconSize * 0.5, iconCenterY - lights.iconSize * 0.5)
        lightSymbol.haloOffsetX, lightSymbol.haloOffsetY = self:scalePixelValuesToScreenVector(
            iconCenterX - haloHalf, iconCenterY - haloHalf)
        lightSymbol.segmentOffsetX, lightSymbol.segmentOffsetY = self:scalePixelValuesToScreenVector(
            -lightExtension.outerRadius - lights.shift, bandBottomY)
        lightSymbol.icon:setDimension(self:scalePixelValuesToScreenVector(lights.iconSize, lights.iconSize))
        lightSymbol.segment:setDimension(self:scalePixelValuesToScreenVector(
            lightExtension.outerRadius, getDashboardSeparatorY(slotIndex - 1) - bandBottomY))
    end
    self.indicatorValueTextSize = self:scalePixelToScreenHeight(arc.textSize)
    self.indicatorCaptionTextSize = self:scalePixelToScreenHeight(arc.captionSize)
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

function ADS_Hud:drawServiceIntervalReadout(centerX, centerY, elapsedHours, intervalHours, alpha)
    local layout = ADS_Hud.SERVICE_INTERVAL_READOUT
    local elapsedText = string.format("%.1f", elapsedHours)
    local intervalText = " / " .. formatServiceHours(intervalHours) .. " " .. g_i18n:getText("ads_ws_hours_unit")
    local elapsedSize = self:scalePixelToScreenHeight(layout.elapsedTextSize)
    local intervalSize = self:scalePixelToScreenHeight(layout.intervalTextSize)
    local width = self:scalePixelToScreenWidth(layout.width)
    local geometry = self.serviceIntervalReadoutGeometry

    -- Re-measure only when the displayed tenth, interval, language or HUD scale changes.
    if geometry == nil or geometry.elapsedText ~= elapsedText or geometry.intervalText ~= intervalText
        or geometry.elapsedSize ~= elapsedSize or geometry.intervalSize ~= intervalSize or geometry.width ~= width then
        setTextBold(true)
        local elapsedWidth = getTextWidth(elapsedSize, elapsedText)
        setTextBold(false)
        local intervalWidth = getTextWidth(intervalSize, intervalText)
        local fit = math.min(1, width / math.max(elapsedWidth + intervalWidth, 0.000001))
        geometry = {elapsedText = elapsedText, intervalText = intervalText,
            elapsedSize = elapsedSize, intervalSize = intervalSize, width = width,
            fit = fit, elapsedWidth = elapsedWidth * fit, textWidth = (elapsedWidth + intervalWidth) * fit}
        self.serviceIntervalReadoutGeometry = geometry
    end

    local elapsedColor = ADS_Utils.getServiceIntervalColor(elapsedHours, intervalHours)
    local textX = centerX - geometry.textWidth * 0.5
    local textY = centerY + self:scalePixelToScreenHeight(layout.textY)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextBold(true)
    setTextColor(readingColor(elapsedColor, alpha))
    renderText(textX, textY, elapsedSize * geometry.fit, elapsedText)
    setTextBold(false)
    setTextColor(unpack(layout.secondaryColor))
    renderText(textX + geometry.elapsedWidth, textY, intervalSize * geometry.fit, intervalText)

    local barX = centerX - width * 0.5
    local barY = centerY + self:scalePixelToScreenHeight(layout.barY)
    barY = math.floor(barY * g_screenHeight + 0.5) / g_screenHeight
    local barHeight = math.max(self:scalePixelToScreenHeight(layout.barHeight), 1 / g_screenHeight)
    drawFilledRect(barX, barY, width, barHeight, unpack(layout.trackColor))
    local progress = intervalHours > 0 and math.clamp(elapsedHours / intervalHours, 0, 1) or 0
    if progress > 0 then
        local colors = ADS_VehiclePerformance.COLORS
        local fillColor = (elapsedColor == colors.WARNING or elapsedColor == colors.CRITICAL)
            and elapsedColor or ADS_Hud.COLOR_GAME_GREEN
        drawFilledRect(barX, barY, width * progress, barHeight, unpack(fillColor))
    end

    setTextColor(1, 1, 1, 1)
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
    local tick = indicator.demandTick
    if tick == nil or tick.ratio ~= ratio then
        local angle = ratio * 2 * math.pi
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

local function formatDashboardFlow(flow, decimals)
    if decimals == 1 then
        return (string.format("%.1f", flow):gsub("%.", g_i18n.decimalSeparator or "."))
    end
    return g_i18n:formatNumber(flow, decimals)
end

-- During the startup sweep the number follows the ring from 0 to the maximum
-- flow and the tick is hidden, like the rest of the instrument test.
function ADS_Hud:drawDashboardDemand(indicator, posX, posY, reading, sweepProgress)
    local arc = ADS_Hud.DASHBOARD_ARC
    local hasScale = reading.maxValue ~= nil and reading.maxValue > 0
    local demand = reading.demand
    if sweepProgress ~= nil then
        if not hasScale then return end
        demand = math.clamp(sweepProgress, 0, 1) * reading.maxValue
    elseif hasScale and not reading.hideDemandTick then
        self:drawDashboardDemandTick(indicator, posX, posY, demand / reading.maxValue)
    end
    local text = formatDashboardFlow(demand, demand < 10 and demand > 0 and 1 or 0)
    local geometry = indicator.demandGeometry
    if geometry == nil or geometry.text ~= text or geometry.size ~= indicator.demandTextSize then
        setTextBold(true)
        local width = getTextWidth(indicator.demandTextSize, text)
        geometry = {text = text, size = indicator.demandTextSize,
            fittedSize = indicator.demandTextSize * math.min(1, indicator.demandTextWidth / math.max(width, 0.000001))}
        indicator.demandGeometry = geometry
    end
    setTextBold(true)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(readingColor(arc.demandTextColor, reading.alpha))
    renderText(posX + indicator.demandCenterX, posY + indicator.demandCenterY, geometry.fittedSize, text)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function getDashboardTextSize(indicator, text, size, width, cacheKey)
    local geometry = indicator[cacheKey]
    if geometry == nil or geometry.text ~= text or geometry.size ~= size or geometry.width ~= width then
        local fittedSize = size
        if width ~= nil then
            fittedSize = size * math.min(1, width / math.max(getTextWidth(size, text), 0.000001))
        end
        geometry = {text = text, size = size, width = width, fittedSize = fittedSize}
        indicator[cacheKey] = geometry
    end
    return geometry.fittedSize
end

function ADS_Hud:drawDashboardStatus(speedMeter, indicatorId, color)
    local layout = ADS_Hud.DASHBOARD_STATUS
    local leftX, rightX, anchorY, anchorHeight
    -- Native draw positions are current by the time ADS draws its dashboard.
    -- Keep those overlays intact for DEF/AdBlue and other HUD integrations.
    for _, name in ipairs({"gearIcon", "repairIcon", "fuelIcon"}) do
        local icon = speedMeter[name]
        if icon ~= nil and (icon.width or 0) > 0 then
            local x, y = icon:getPosition()
            leftX = leftX ~= nil and math.min(leftX, x) or x
            rightX = rightX ~= nil and math.max(rightX, x + icon.width) or x + icon.width
            if anchorY == nil then anchorY, anchorHeight = y, icon.height end
        end
    end
    if leftX == nil then
        local bgX, bgY = speedMeter.speedBg:getPosition()
        local dx, dy = self:scalePixelValuesToScreenVector(112, 80)
        leftX, anchorY = bgX + speedMeter.speedGaugeCenterOffsetX + dx, bgY + speedMeter.speedGaugeCenterOffsetY + dy
        rightX = leftX + self:scalePixelToScreenWidth(layout.fallbackWidth)
        anchorHeight = self:scalePixelToScreenHeight(layout.height)
    end
    local height = self:scalePixelToScreenHeight(layout.height)
    local y = anchorY + (anchorHeight - height) * 0.5 + self:scalePixelToScreenHeight(layout.offsetY)
    local isLit = color ~= layout.inactiveColor and color ~= ADS_Hud.DASHBOARD_ARC.inactiveColor
    if isLit then
        -- The glow texture has 12 logical pixels of padding around the frame.
        local padX, padY = (rightX - leftX) * 12 / 128, height * 12 / 40
        self.dashboardStatusGlow:setPosition(leftX - padX, y - padY)
        self.dashboardStatusGlow:setDimension(rightX - leftX + padX * 2, height + padY * 2)
        self.dashboardStatusGlow:setColor(color[1], color[2], color[3], (color[4] or 1) * layout.glowAlpha)
        self.dashboardStatusGlow:render()
    end
    self.dashboardStatusPanel:setPosition(leftX, y)
    self.dashboardStatusPanel:setDimension(rightX - leftX, height)
    self.dashboardStatusPanel:setColor(unpack(color))
    self.dashboardStatusPanel:render()

    local icon, label
    local preheatLabelKey = PREHEAT_LAMP.labels[indicatorId]
    if preheatLabelKey ~= nil then
        icon = self.preheatIcon
        self.preheatLabels = self.preheatLabels or {}
        self.preheatLabels[indicatorId] = self.preheatLabels[indicatorId] or g_i18n:getText(preheatLabelKey)
        label = self.preheatLabels[indicatorId]
    else
        icon = indicatorId == "fanReversal" and self.fanReversalIcon or self.indicators[indicatorId].icon
        label = layout.labels[indicatorId]
    end
    local width, iconHeight = self:scalePixelValuesToScreenVector(layout.iconSize, layout.iconSize)
    local padding, gap = self:scalePixelToScreenWidth(layout.padding), self:scalePixelToScreenWidth(layout.gap)
    if isLit then
        local haloWidth, haloHeight = self:scalePixelValuesToScreenVector(ADS_Hud.SPEEDMETER_EXTENSION.haloSize,
            ADS_Hud.SPEEDMETER_EXTENSION.haloSize)
        self.dashboardStatusHalo:setPosition(leftX + padding + (width - haloWidth) * 0.5, y + (height - haloHeight) * 0.5)
        self.dashboardStatusHalo:setDimension(haloWidth, haloHeight)
        self.dashboardStatusHalo:setColor(color[1], color[2], color[3], (color[4] or 1) * ADS_Hud.SPEEDMETER_EXTENSION.haloAlpha)
        self.dashboardStatusHalo:render()
    end
    icon:setVisible(true)
    icon:setDimension(width, iconHeight)
    icon:setPosition(leftX + padding, y + (height - iconHeight) * 0.5)
    icon:setColor(unpack(color))
    icon:render()

    local textX = leftX + padding + width + gap
    self.dashboardStatusTextGeometry = self.dashboardStatusTextGeometry or {}
    setTextBold(true)
    local size = getDashboardTextSize(self.dashboardStatusTextGeometry, label,
        self:scalePixelToScreenHeight(layout.textSize), math.max(rightX - padding - textX, 0.000001), "label")
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextColor(unpack(color))
    renderText(textX, y + height * 0.5, size, label)
    -- Keep the complete contour independent of the backplate and draw it
    -- last, so the lower edge cannot be covered by the panel's contents.
    self.dashboardStatusBorder:setPosition(leftX, y)
    self.dashboardStatusBorder:setDimension(rightX - leftX, height)
    self.dashboardStatusBorder:setColor(unpack(color))
    self.dashboardStatusBorder:render()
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
    reading.pedalColor = (adjusting or override) and ADS_Hud.COLOR_GAME_GREEN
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

-- Align the nominal maximum or pedal setting with the bottom of the bold reading.
function ADS_Hud:drawDashboardFraction(indicator, posX, posY, valueSize, reading)
    local arc = ADS_Hud.DASHBOARD_ARC
    local width = indicator.textWidth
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
        -- The cell's value size already reserves the smallest suffix width.
        local suffixSize = maxSize
        if mainWidth + suffixWidth > width then
            suffixSize = math.max(maxSize * (width - mainWidth) / math.max(suffixWidth, 0.000001), minSize)
        end
        geometry = {text = reading.text, maxText = reading.maxText, valueSize = valueSize, width = width,
            mainSize = valueSize, suffixSize = suffixSize, mainWidth = mainWidth}
        indicator.fractionGeometry = geometry
    end

    local x, y = posX + indicator.textOffsetX, posY + indicator.textOffsetY
    setTextColor(unpack(reading.color))
    renderText(x, y, geometry.mainSize, reading.text)
    setTextBold(false)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(unpack(reading.pedalColor or arc.maxTextColor))
    renderText(x + geometry.mainWidth, y - geometry.mainSize * 0.5, geometry.suffixSize, reading.maxText)
    setTextBold(true)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
end

function ADS_Hud:drawDashboardCaptions(posX, posY, tempSign, readings)
    if self.indicatorCaptionTextSize == nil then return end
    local arc = ADS_Hud.DASHBOARD_ARC
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_RIGHT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_BOTTOM)
    setTextColor(unpack(arc.captionColor))
    for _, reading in ipairs(readings) do
        -- The value pass already resolved sensor availability and preferences.
        -- A printed zero is a reading; only missing text leaves a bare dot.
        if reading.text ~= nil then
            local indicator = reading.indicator
            local text = reading.caption or arc.captionTexts[indicator.name]
            if text == "celsius" and tempSign == "°F" then text = "fahrenheit" end
            renderText(posX + indicator.captionOffsetX, posY + indicator.captionOffsetY,
                self.indicatorCaptionTextSize, text)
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
    local raw = {...}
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
    local steps = {0.1, 1, 0.1}
    for index = 1, select("#", ...) do
        local value, previous = raw[index], state.values[index]
        if value == nil or previous == nil then
            state.values[index] = value
        else
            local smoothed = previous + (value - previous) * alpha
            state.values[index] = math.abs(smoothed - value) < steps[index] * 0.5 and value or smoothed
        end
    end
    return state.values[1], state.values[2], state.values[3]
end

function ADS_Hud:drawDashboardCellAccent(indicatorId, color, posX, posY, accented)
    local slotIndex = ADS_Hud.DASHBOARD_ARC.slotOf[indicatorId]
    local cell = slotIndex ~= nil and self.dashboardSegments ~= nil and self.dashboardSegments[slotIndex] or nil
    if cell == nil then return end
    accented[slotIndex] = true

    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local isLit = color ~= nil and color ~= ADS_Hud.DASHBOARD_ARC.inactiveColor
    local x, y = posX + cell.offsetX, posY + cell.offsetY
    if isLit then
        local alpha = color[4] or 1
        cell.glow:setPosition(x, y)
        cell.glow:setColor(color[1], color[2], color[3], alpha * extension.glowAlpha)
        cell.glow:render()
        local indicator = self.indicators[indicatorId] or self.hydraulicIndicators[indicatorId]
        -- Ring gauges carry no halo; their cell section alone shows the state.
        if indicator.haloOffsetX ~= nil and not ADS_Hud.DASHBOARD_ARC.withRing[indicatorId] then
            self.dashboardHalo:setPosition(posX + indicator.haloOffsetX, posY + indicator.haloOffsetY)
            self.dashboardHalo:setColor(color[1], color[2], color[3], alpha * extension.haloAlpha)
            self.dashboardHalo:render()
        end
    end
    cell.segment:setPosition(x, y)
    cell.segment:setColor(unpack(isLit and color or extension.lineColor))
    cell.segment:render()
end

-- One lit segment of the light band takes the symbol's colour with a soft halo
-- behind it, like a lit instrument lamp; unlit symbols stay grey.
-- Follows the vehicle's own turn light rhythm: each change of its repetition
-- count starts a new period.
function ADS_Hud:updateTurnLightPhase(vehicle)
    local lights = ADS_Hud.LIGHT_SYMBOLS
    local count = vehicle.spec_lights.turnLightRepetitionCount
    local phase = self.turnLightPhase
    if phase == nil or phase.vehicle ~= vehicle then
        phase = {vehicle = vehicle, count = count}
        self.turnLightPhase = phase
    elseif phase.count ~= count then
        phase.count = count
        phase.startTime = g_time
    end
    self.turnLightPhaseOn = phase.startTime == nil or (g_time - phase.startTime) % lights.turnLightPeriodMs < lights.turnLightOnMs
end

function ADS_Hud:drawLightArc(vehicle, posX, posY, dark)
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    self:updateTurnLightPhase(vehicle)
    local inactiveColor = ADS_Hud.LIGHT_SYMBOLS.inactiveColor

    for _, lightSymbol in ipairs(self.lightSymbols) do
        local isLit = not dark and lightSymbol.isActive(vehicle, self)
        local color = lightSymbol.color
        lightSymbol.segment:setPosition(posX + lightSymbol.segmentOffsetX, posY + lightSymbol.segmentOffsetY)
        lightSymbol.segment:setColor(unpack(isLit and color or extension.lineColor))
        lightSymbol.segment:render()
        if isLit and self.dashboardHalo ~= nil then
            self.dashboardHalo:setPosition(posX + lightSymbol.haloOffsetX, posY + lightSymbol.haloOffsetY)
            self.dashboardHalo:setColor(color[1], color[2], color[3], color[4] * extension.haloAlpha)
            self.dashboardHalo:render()
        end
        lightSymbol.icon:setPosition(posX + lightSymbol.offsetX, posY + lightSymbol.offsetY)
        lightSymbol.icon:setColor(unpack(isLit and color or inactiveColor))
        lightSymbol.icon:render()
    end
end

local function drawEmptyGauge(hud, indicator, posX, posY)
    if hud.emptySlotDot == nil or indicator.emptyDotOffsetX == nil then return end
    hud.emptySlotDot:setPosition(posX + indicator.emptyDotOffsetX, posY + indicator.emptyDotOffsetY)
    hud.emptySlotDot:setColor(unpack(ADS_Hud.DASHBOARD_ARC.emptySlotDotColor))
    hud.emptySlotDot:render()
end

function ADS_Hud:drawDashboard()
    if self.vehicle == nil or self.vehicle.spec_AdvancedDamageSystem == nil or self.vehicle:getIsADSExcluded() then
        return
    end

    local vehicle = self.vehicle
    local spec = vehicle.spec_AdvancedDamageSystem
    local colors = ADS_VehiclePerformance.COLORS
    local lostPower = spec.instrumentsOff == true or spec.systemVoltageV == 0
    local motorState = vehicle:getMotorState()
    local isMotorOff = lostPower or (motorState == 1 and not spec.isCranking)
    local arc = ADS_Hud.DASHBOARD_ARC
    local readingAlpha = lostPower and arc.unavailableAlpha or isMotorOff and arc.previewAlpha or 1
    local cranking = motorState == 3 or spec.isCranking == true
    -- A maintained key can stay at IGNITION indefinitely. Keep the completed
    -- check latched until shutdown, and reboot once if the supply returns.
    local isStarting = false
    if self.dashboardPowerLost and not isMotorOff then self.dashboardReboot = true end
    self.dashboardPowerLost = lostPower
    if not isMotorOff and (motorState == 2 or cranking or self.dashboardReboot) then
        local now = g_time or 0
        if self.dashboardStartupVehicle ~= vehicle or self.dashboardStartupTime == nil then
            self.dashboardStartupVehicle, self.dashboardStartupTime = vehicle, now
        end
        local elapsed = now - self.dashboardStartupTime
        local duration = ADS_Hud.DASHBOARD_ARC.startupSweepDuration
        isStarting = elapsed <= math.ceil(duration)
        local t = math.clamp(elapsed / duration, 0, 1)
        self.dashboardStartupProgress = isStarting and t * t * (3 - 2 * t) or nil
        if not isStarting then self.dashboardReboot = nil end
    else
        self.dashboardStartupVehicle, self.dashboardStartupTime, self.dashboardStartupProgress = nil, nil, nil
        self.dashboardReboot = nil
    end
    local activeIndicators = spec.activeIndicators
    local hoursSinceMaintenance = vehicle:getServiceIntervalElapsedHours() or 0
    local maintenanceInterval = vehicle:getServiceInterval() or 0
    local isServiceOverdue = maintenanceInterval > 0 and hoursSinceMaintenance > maintenanceInterval
    local isElectric = AdvancedDamageSystem.getIsElectricVehicle(vehicle)
    -- A plain manual gearbox has no transmission oil lamp or temperature gauge.
    -- Hidden indicators still update their state while the engine is running.
    local transmissionFitted = ADS_Hud.getIsIndicatorFitted(self.indicators.transmission, spec)
    local hasTransmissionTemp = (transmissionFitted or not isMotorOff)
        and ADS_VehicleProfile.getTransmissionType(vehicle) ~= AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL
    local hasTransmissionLamp = transmissionFitted and hasTransmissionTemp

    local function calculateIndicatorTargetColor(hudIndicatorId, mutateActiveState)
        local targetColor = colors.DEFAULT

        if not isMotorOff then
            local activeData = activeIndicators[hudIndicatorId]
            if activeData then
                local isActive = activeData.isActive
                local shouldBeOn = activeData.switchOn(vehicle)
                local shouldBeOff = activeData.switchOff(vehicle)

                if isActive and not shouldBeOff then
                    targetColor = activeData.color
                elseif shouldBeOn and not shouldBeOff then
                    if mutateActiveState then
                        activeData.isActive = true
                    end
                    targetColor = activeData.color
                elseif shouldBeOff and mutateActiveState then
                    activeData.isActive = false
                end
            end

            if hudIndicatorId == self.indicators.warning.name and AdvancedDamageSystem.hasCVTAddon(vehicle)
                and vehicle.spec_CVTaddon ~= nil then
                local spec_CVTaddon = vehicle.spec_CVTaddon

                if targetColor == colors.DEFAULT and (spec_CVTaddon.forDBL_warndamage == 1 or spec_CVTaddon.forDBL_warnheat == 1 or spec_CVTaddon.forDBL_highpressure == 1) then
                    targetColor = colors.WARNING
                end
                if targetColor == colors.WARNING and (spec_CVTaddon.forDBL_critdamage == 1 or spec_CVTaddon.forDBL_critheat == 1) then
                    targetColor = colors.CRITICAL
                end
            end

            if hudIndicatorId == self.indicators.coolant.name then
                if spec.engineTemperature >= 110 then
                    targetColor = colors.CRITICAL
                elseif targetColor == colors.DEFAULT and spec.engineTemperature > 99 then
                    targetColor = colors.WARNING
                elseif targetColor == colors.DEFAULT and spec.engineTemperature < ADS_Config.FACTORS.COLD_ENGINE.TEMPERATURE_THRESHOLD then
                    targetColor = colors.COOL
                end
            elseif hudIndicatorId == self.indicators.transmission.name and hasTransmissionTemp then
                local transTemp = tonumber(spec.transmissionTemperature)
                local warnTemp = ADS_Config.FACTORS.TRANSMISSION_OVERHEAT.TEMPERATURE_THRESHOLD or 95
                if transTemp ~= nil then
                    if transTemp >= 110 then
                        targetColor = colors.CRITICAL
                    elseif targetColor == colors.DEFAULT and transTemp >= warnTemp then
                        targetColor = colors.WARNING
                    end
                end
            end

            if hudIndicatorId == self.indicators.service.name and isServiceOverdue then
                targetColor = colors.WARNING
            end

            -- SERVICE reports actual maintenance needs, not the ignition lamp check.
            if hudIndicatorId ~= self.indicators.service.name and isStarting then
                targetColor = colors.WARNING
            end
        else
            local activeData = activeIndicators[hudIndicatorId]
            if activeData and mutateActiveState and not lostPower then
                activeData.isActive = false
            end
        end

        return targetColor
    end

    -- The engine lamp and its load reading come with an engine control unit and only with it.
    local hasEngineLamp
    if ADS_VehicleProfile.getHasElectronicEngineControl ~= nil then
        hasEngineLamp = ADS_VehicleProfile.getHasElectronicEngineControl(vehicle) == true
    else
        hasEngineLamp = ADS_Hud.getIsIndicatorFitted(self.indicators.engine, spec)
    end

    g_currentMission.hud.speedMeter.speedTextSize = self:scalePixelToScreenHeight(43)
    local speedBgX, speedBgY = g_currentMission.hud.speedMeter.speedBg:getPosition()
    local posX = speedBgX + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetX
    local posY = speedBgY + g_currentMission.hud.speedMeter.speedGaugeCenterOffsetY

    -- Combustion readings drawn this frame. Electric vehicles have none of
    -- these; their hydraulic instruments remain independent. Engine load and
    -- transmission temperature go with their lamps; coolant and battery
    -- readings stay even when the lamp is too new for the vehicle.
    local isReadingVisible = {}
    if not isElectric then
        isReadingVisible.engine = hasEngineLamp and ADS_Hud.getIndicatorHasReading("engine")
        isReadingVisible.coolant = true
        isReadingVisible.battery = true
        isReadingVisible.transmission = hasTransmissionLamp
    end
    local hasServiceInterval = maintenanceInterval > 0 and ADS_Hud.getIsIndicatorFitted(self.indicators.service, spec)
    local fanReversalColor = not isMotorOff and self:updateFanReversalLamp(vehicle) or nil
    local preheatColor, preheatId = self:updatePreheatLamp(vehicle, lostPower or cranking or isStarting)
    local status = ADS_Hud.DASHBOARD_STATUS
    local sharedPriorities = status.priorities
    local sharedId, sharedColor, sharedPriority = "warning", status.inactiveColor, 0
    if preheatColor ~= nil then
        sharedId, sharedColor, sharedPriority = preheatId, preheatColor, sharedPriorities.preheat
    elseif fanReversalColor ~= nil then
        sharedId, sharedColor, sharedPriority = "fanReversal", fanReversalColor, sharedPriorities.fanReversal
    end
    -- Reused per frame: which cells already drew their arc segment.
    local accented = self.dashboardAccented or {}
    self.dashboardAccented = accented
    for slotIndex in pairs(accented) do accented[slotIndex] = nil end

    local hotReadingColors = {}
    for hudIndicatorId, hudIndicatorData in pairs(self.indicators) do
        local icon = hudIndicatorData.icon
        local targetColor = calculateIndicatorTargetColor(hudIndicatorId, true)
        local isIndicatorVisible = ADS_Hud.getIsIndicatorFitted(hudIndicatorData, spec)

        if hudIndicatorId == self.indicators.coolant.name then
            isIndicatorVisible = isIndicatorVisible and not isElectric
        elseif hudIndicatorId == self.indicators.transmission.name then
            isIndicatorVisible = hasTransmissionLamp
        elseif hudIndicatorId == self.indicators.engine.name then
            isIndicatorVisible = hasEngineLamp
        end

        icon:setPosition(posX + hudIndicatorData.offsetX, posY + hudIndicatorData.offsetY)
        icon:setVisible(isIndicatorVisible or isReadingVisible[hudIndicatorId] == true)

        local isAudibleIndicator = hudIndicatorId ~= self.indicators.service.name
            and targetColor ~= colors.DEFAULT
            and targetColor ~= colors.COOL
        local shouldActivateIndicator = isIndicatorVisible and isAudibleIndicator
        local activeData = activeIndicators[hudIndicatorId]
        self:syncIndicatorActivation(hudIndicatorId, shouldActivateIndicator, targetColor,
            activeData and activeData.breakdownSoundSeverity)

        local displayColor = self:applyIndicatorBlink(hudIndicatorId, targetColor)
        if not isStarting and (displayColor == colors.WARNING or displayColor == colors.CRITICAL) then
            hotReadingColors[hudIndicatorId] = displayColor
        end
        local isBlinkOff = displayColor == colors.DEFAULT and targetColor ~= colors.DEFAULT
        if displayColor == colors.DEFAULT then displayColor = ADS_Hud.DASHBOARD_ARC.inactiveColor end

        if sharedPriorities[hudIndicatorId] ~= nil then
            -- Selection is by indication priority, including during a dark
            -- blink phase. Continue evaluating every hidden lamp and sound.
            local priority = sharedPriorities[hudIndicatorId]
            local isActive = targetColor ~= colors.DEFAULT and targetColor ~= colors.COOL
            if isIndicatorVisible and isActive and priority > sharedPriority then
                sharedId, sharedColor, sharedPriority = hudIndicatorId, displayColor, priority
                if isBlinkOff then
                    sharedColor = ADS_Hud.DASHBOARD_ARC.inactiveColor
                end
            end
        else
            if ADS_Hud.DASHBOARD_ARC.slotOf[hudIndicatorId] ~= nil then
                local isIconShown = isIndicatorVisible or isReadingVisible[hudIndicatorId] == true
                self:drawDashboardCellAccent(hudIndicatorId, isIconShown and displayColor or nil, posX, posY, accented)
            end
            icon:setColor(unpack(displayColor))
            icon:render()
        end

        if not isIndicatorVisible and isReadingVisible[hudIndicatorId] ~= true then
            drawEmptyGauge(self, hudIndicatorData, posX, posY)
        end
    end

    if isStarting then sharedId, sharedColor = "warning", colors.WARNING end
    if not isMotorOff or preheatColor ~= nil then
        self:drawDashboardStatus(g_currentMission.hud.speedMeter, sharedId, sharedColor)
    end
    if isMotorOff then self.hydraulicSmoothing = nil end

    if hasServiceInterval then
        local elapsed, interval = ADS_Utils.getServiceIntervalDisplayHours(vehicle)
        self:drawServiceIntervalReadout(posX, posY, lostPower and 0 or elapsed, interval, readingAlpha)
    end

    local engineTemp, transTemp, systemVoltageV = spec.engineTemperature, spec.transmissionTemperature, spec.systemVoltageV
    local motorLoad = isMotorOff and 0 or math.min(spec.dynamicMotorLoad or 0, 1)

    local tempSign = "°C"

    if g_gameSettings:getValue(GameSettings.SETTING.USE_FAHRENHEIT) then
        engineTemp = engineTemp ~= nil and engineTemp * 1.8 + 32 or nil
        transTemp = transTemp ~= nil and transTemp * 1.8 + 32 or nil
        tempSign = "°F"
    end

    local displaySystemVoltageV = ADS_Electrical ~= nil and ADS_Electrical.toDisplayVoltage ~= nil
        and ADS_Electrical.toDisplayVoltage(vehicle, systemVoltageV)
        or systemVoltageV

    local white = {1, 1, 1, 1}
    local batteryVoltageTextColor = white
    if systemVoltageV ~= nil and systemVoltageV < 12 then
        batteryVoltageTextColor = colors.WARNING
    end

    local motorLoadTextColor = white
    if motorLoad > ADS_Config.FACTORS.ENGINE_LOAD.LOAD_THRESHOLD then
        motorLoadTextColor = colors.WARNING
    end

    local valueTexts = {
        { indicator = self.indicators.engine, value = math.max(motorLoad * 100, 0), decimals = 0, unit = "", color = motorLoadTextColor,
            progress = motorLoad },
        { indicator = self.indicators.coolant, value = engineTemp, decimals = 0, unit = tempSign, color = hotReadingColors.coolant or white },
        { indicator = self.indicators.transmission, value = transTemp, decimals = 0, unit = tempSign, color = hotReadingColors.transmission or white },
        { indicator = self.indicators.battery, value = displaySystemVoltageV, decimals = 1, unit = "V", color = batteryVoltageTextColor }
    }

    if isMotorOff and ADS_Hydraulic ~= nil and self.hydraulicIndicators ~= nil then
        -- Use the same per-sensor availability as the running cluster. Only
        -- fitted gauges may receive zero placeholders when power is lost.
        local temperature, flow, pressure = ADS_Hydraulic.getReadings(vehicle)
        if temperature ~= nil then
            if tempSign == "°F" then temperature = temperature * 1.8 + 32 end
            isReadingVisible.hydraulicTemperature = true
            valueTexts[#valueTexts + 1] = {indicator = self.hydraulicIndicators.hydraulicTemperature,
                value = temperature, decimals = 0, unit = tempSign, color = white}
        end
        -- Empty tracks and zero digits keep the instrument faces in place.
        -- Never reuse the last pump pressure or demand after shutdown.
        if flow ~= nil then
            isReadingVisible.hydraulicFlow = true
            valueTexts[#valueTexts + 1] = {indicator = self.hydraulicIndicators.hydraulicFlow,
                name = "hydraulicFlow", value = 0, decimals = 1, unit = "", color = white, progress = 0, demand = 0}
        end
        if pressure ~= nil then
            isReadingVisible.hydraulicPressure = true
            valueTexts[#valueTexts + 1] = {indicator = self.hydraulicIndicators.hydraulicPressure,
                value = 0, decimals = 0, unit = "", color = white, progress = 0}
        end
    elseif ADS_Hydraulic ~= nil and self.hydraulicIndicators ~= nil then
        local temperature, flow, pressure, _, highFlow, highPressure, temperatureState = ADS_Hydraulic.getReadings(vehicle)
        local demand = ADS_Hydraulic.getDemandReading(vehicle)
        flow, pressure, demand = self:smoothHydraulicReadings(vehicle, flow, pressure, demand)
        local readings = spec.hydraulicReadings
        -- Resolve nominal scales only when a new instrument sample arrives,
        -- not every render frame. Use the hydraulic owner's pump resolver.
        if readings ~= nil and (self.dashboardPumpVehicle ~= vehicle or self.dashboardPumpSample ~= readings) then
            self.dashboardPumpVehicle, self.dashboardPumpSample = vehicle, readings
            self.dashboardPump = ADS_Hydraulic.resolvePump(vehicle)
        end
        local pump = readings ~= nil and self.dashboardPump or nil
        if tempSign == "°F" and temperature ~= nil then temperature = temperature * 1.8 + 32 end
        local hydraulicValues = {
            {name = "hydraulicTemperature", value = temperature, decimals = 0, unit = tempSign},
            {name = "hydraulicFlow", value = flow, decimals = 1, unit = "", warning = highFlow, demand = demand,
                maxValue = pump ~= nil and pump.maxFlow > 0 and pump.maxFlow or nil,
                progress = pump ~= nil and pump.maxFlow > 0 and flow ~= nil and flow / pump.maxFlow or nil},
            {name = "hydraulicPressure", value = pressure, decimals = 0, unit = "", warning = highPressure,
                maxValue = pump ~= nil and pump.relief > 0 and pump.relief or nil,
                progress = pump ~= nil and pump.relief > 0 and pressure ~= nil and pressure / pump.relief or nil}
        }
        local flowReading, pressureReading = hydraulicValues[2], hydraulicValues[3]
        -- Flow: green while covered, orange when the demand exceeds the
        -- delivered flow, red with the section when it exceeds the maximum.
        if flowReading.value ~= nil and demand ~= nil then
            if flowReading.maxValue ~= nil and demand > flowReading.maxValue then
                flowReading.fillColor, flowReading.sectionColor = arc.flowColors.overMax, arc.sectionCriticalColor
            elseif flowReading.value < demand * arc.flowShortRatio then
                flowReading.fillColor = arc.flowColors.short
            else
                flowReading.fillColor = arc.flowColors.covered
            end
        end
        -- Pressure: the ring turns orange above the warning ratio by itself;
        -- the section lights only, in red, at the relief pressure.
        if pressureReading.progress ~= nil then
            pressureReading.sectionColor = pressureReading.progress >= 1 and arc.sectionCriticalColor or arc.inactiveColor
        end
        for _, reading in ipairs(hydraulicValues) do
            local indicator = self.hydraulicIndicators[reading.name]
            reading.indicator = indicator
            local activeColor
            if reading.name == "hydraulicTemperature" then
                activeColor = colors[temperatureState]
                reading.color = not isStarting and (activeColor == colors.WARNING or activeColor == colors.CRITICAL)
                    and activeColor or white
            else
                activeColor = reading.warning and ADS_Hud.COLOR_HINT_WARNING or nil
                reading.color = activeColor or white
            end
            valueTexts[#valueTexts + 1] = reading
            isReadingVisible[reading.name] = reading.value ~= nil
            if reading.value ~= nil then
                indicator.icon:setPosition(posX + indicator.offsetX, posY + indicator.offsetY)
                local iconColor = isStarting and colors.WARNING or activeColor or ADS_Hud.DASHBOARD_ARC.inactiveColor
                self:drawDashboardCellAccent(reading.name, not isStarting and reading.sectionColor or iconColor,
                    posX, posY, accented)
                if not ADS_Hud.DASHBOARD_ARC.withoutIcon[reading.name] then
                    indicator.icon:setColor(unpack(iconColor))
                    indicator.icon:render()
                end
            end
        end
    end

    -- Decide after resolving readings so preview and running gauges share the same empty cells.
    for slotIndex, indicatorId in ipairs(ADS_Hud.DASHBOARD_ARC.order) do
        if not accented[slotIndex] then
            self:drawDashboardCellAccent(indicatorId, nil, posX, posY, accented)
            local gauge = self.hydraulicIndicators and self.hydraulicIndicators[indicatorId]
            if gauge ~= nil and not isReadingVisible[indicatorId] then
                drawEmptyGauge(self, gauge, posX, posY)
            elseif gauge ~= nil and isMotorOff and isReadingVisible[indicatorId] and not arc.withoutIcon[indicatorId] then
                gauge.icon:setPosition(posX + gauge.offsetX, posY + gauge.offsetY)
                gauge.icon:setColor(unpack(arc.inactiveColor))
                gauge.icon:render()
            end
        end
    end

    if ADS_Hud.getHasLightArc(vehicle) then
        self:drawLightArc(vehicle, posX, posY, isMotorOff)
    end

    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_MIDDLE)
    setTextBold(true)
    for _, reading in ipairs(valueTexts) do
        if isReadingVisible[reading.indicator.name] == true and reading.value ~= nil then
            local id = reading.indicator.name
            if lostPower or (isMotorOff and (id == "engine" or arc.withRing[id])) then
                reading.value, reading.color, reading.alpha = 0, white, arc.unavailableAlpha
            end
            -- Convert after smoothing, warning and ring calculations. Demand and
            -- maximum must share the same scale during the startup sweep too.
            if arc.withRing[id] and not ADS_Units.isMetric() then
                local isFlow = id == "hydraulicFlow"
                local factor = ADS_Units.convert(1, isFlow and "l/min" or "bar")
                reading.caption = isFlow and "GPM" or "psi"
                reading.value = reading.value * factor
                if reading.maxValue ~= nil then reading.maxValue = reading.maxValue * factor end
                if reading.demand ~= nil then reading.demand = reading.demand * factor end
            end
            local decimals = reading.decimals
            local width = reading.indicator.textWidth
            if reading.maxValue ~= nil then
                -- Four-digit psi readings fit the gauge without a thousands separator.
                reading.maxText = " / " .. (reading.caption ~= nil and string.format("%.0f", reading.maxValue)
                    or g_i18n:formatNumber(reading.maxValue, 0))
                -- The narrow cell cannot hold a tenth beside the maximum;
                -- keep it only for small flows, where it still matters.
                if math.abs(reading.value) >= 10 then decimals = 0 end
            elseif not isMotorOff and reading.indicator == self.indicators.engine then
                preparePedalReading(self, spec, reading)
            end
            if reading.maxText ~= nil then
                width = width - self:getDashboardMaxReserve(reading.indicator, reading.maxText)
            end
            local text = reading.caption ~= nil and decimals == 0 and string.format("%.0f", reading.value)
                or reading.name == "hydraulicFlow" and formatDashboardFlow(reading.value, decimals)
                or g_i18n:formatNumber(reading.value, decimals)
            reading.text = text .. reading.unit
            reading.textSize = getDashboardTextSize(reading.indicator, reading.text,
                self.indicatorValueTextSize, width, "textGeometry")
            if isMotorOff and not lostPower and reading.unit ~= "" then
                -- Only the powered preview needs a separate, brighter unit.
                local geometry = reading.indicator.textGeometry
                geometry.unitOffset = geometry.unitOffset or getTextWidth(reading.textSize, text)
                reading.digits, reading.unitOffset = text, geometry.unitOffset
            end
        end
    end
    for _, valueText in ipairs(valueTexts) do
        local indicator = valueText.indicator
        if valueText.text ~= nil then
            self:drawDashboardRing(indicator, posX, posY, valueText.progress, valueText.fillColor)
            if valueText.demand ~= nil and valueText.progress ~= nil then
                self:drawDashboardDemand(indicator, posX, posY, valueText, self.dashboardStartupProgress)
            end
            if valueText.maxText ~= nil then
                self:drawDashboardFraction(indicator, posX, posY, valueText.textSize, valueText)
            else
                setTextColor(readingColor(valueText.color, valueText.alpha or readingAlpha))
                local x, y = posX + indicator.textOffsetX, posY + indicator.textOffsetY
                renderText(x, y, valueText.textSize, valueText.digits or valueText.text)
                if valueText.digits ~= nil then
                    setTextColor(1, 1, 1, 1)
                    renderText(x + valueText.unitOffset, y, valueText.textSize, valueText.unit)
                end
            end
        end
    end
    self:drawDashboardCaptions(posX, posY, tempSign, valueTexts)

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
    return ADS_Config.HUD.SHOW_LIGHT_SYMBOLS == true
        and getIsSpeedMeterExtended(vehicle)
        and vehicle.spec_lights ~= nil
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

-- The player's background opacity (ADS_Config.HUD): every background layer,
-- vanilla and extension alike, gets the same boost, which keeps the seams
-- between the vanilla texture and the extension hidden. The boost used to be
-- extra render passes (one per whole step plus a partial one); stacking n
-- alpha-blended copies equals one copy with alpha 1 - (1 - a)^n, so a single
-- pass with that alpha gives the same look at a fraction of the draw calls.
local function getBoostedAlpha(alpha, boost)
    local fullPasses = math.floor(boost)
    local fraction = boost - fullPasses
    local transparency = (1 - alpha) ^ (fullPasses + 1)
    if fraction > 0.001 then
        transparency = transparency * (1 - alpha * fraction)
    end
    return 1 - transparency
end

-- Renders the layer once, boosted; returns the render result.
local function renderWithOpacityBoost(overlay, renderFunction, ...)
    local boost = ADS_Config.HUD ~= nil and tonumber(ADS_Config.HUD.BACKGROUND_OPACITY_BOOST) or 0
    local alpha = overlay.a
    if boost <= 0 or alpha == nil or alpha <= 0 or alpha >= 1 then
        return renderFunction(overlay, ...)
    end

    overlay:setColor(nil, nil, nil, getBoostedAlpha(alpha, boost))
    local result = renderFunction(overlay, ...)
    overlay:setColor(nil, nil, nil, alpha)
    return result
end

function ADS_Hud:drawSpeedMeterExtension(speedMeter)
    if not getIsSpeedMeterExtended(speedMeter.vehicle) then
        return
    end

    local x, y, width, height = getSpeedMeterExtensionRect(speedMeter)
    local hasLightArc = ADS_Hud.getHasLightArc(speedMeter.vehicle)
    if hasLightArc then
        local lightPanel = self.lightExtensionPanel
        lightPanel:setPosition(x - speedMeter:scalePixelToScreenWidth(ADS_Hud.LIGHT_SYMBOLS.shift), y)
        lightPanel:setDimension(self.lightExtensionPanelWidth, self.lightExtensionPanelHeight)
        renderWithOpacityBoost(lightPanel, Overlay.render)
    end
    local panel = self.speedMeterExtensionPanel
    panel:setPosition(x, y)
    panel:setDimension(width, height)
    renderWithOpacityBoost(panel, Overlay.render)
    -- The segmented arc is drawn per cell by drawDashboard, in lamp colours.
    if self.dashboardSegments == nil then
        local line = self.speedMeterExtensionLine
        line:setPosition(x, y)
        line:setDimension(width, height)
        line:render()
    end

    self:drawDashboardSeparators(speedMeter)
    if hasLightArc then
        self:drawDashboardSeparators(speedMeter, ADS_Hud.LIGHT_SYMBOLS.shift)
    end
end

-- A baked lit edge and soft cast shadow fade out towards the gradient.
-- One reusable quad per rule avoids subdividing the fade every frame.
function ADS_Hud:drawDashboardSeparators(speedMeter, lightShift)
    local arc = ADS_Hud.DASHBOARD_ARC
    local speedBg = speedMeter.speedBg
    local centerX = speedBg.x + speedMeter.speedGaugeCenterOffsetX
    local centerY = speedBg.y + speedMeter.speedGaugeCenterOffsetY
    local _, height = speedMeter:scalePixelValuesToScreenVector(0, arc.separatorHeight)
    local _, below = speedMeter:scalePixelValuesToScreenVector(0, arc.separatorBelow)

    for lineIndex = 0, #arc.order do
        local lineY = getDashboardSeparatorY(lineIndex)
        local leftX, rightX = getDashboardSeparatorDrawBounds(lineY)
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
            self.dashboardSeparator:render()
        end
    end
end

-- Baked radial shading gives the transparent face and dial surround depth.
-- Render once, after the background/opacity passes, before the vanilla scale.
function ADS_Hud:drawSpeedMeterDepth(speedMeter)
    if not getIsSpeedMeterExtended(speedMeter.vehicle) then
        return
    end
    local extension = ADS_Hud.SPEEDMETER_EXTENSION
    local x, y, width, height = getSpeedMeterExtensionRect(speedMeter)
    local rightWidth = speedMeter:scalePixelToScreenWidth(extension.depthRight)
    self.speedMeterDepth:setPosition(x, y)
    self.speedMeterDepth:setDimension(width + rightWidth, height)
    self.speedMeterDepth:render()
end

-- Vanilla renders speedBg right after positioning it, so the extension is
-- drawn from that call to land under the gauge and everything on top of it.
-- Draws a vanilla background layer, plus the opacity boost pass for ADS vehicles.
local function renderVanillaBgLayer(overlay, ...)
    local originalRender = overlay.adsOriginalRender or Overlay.render
    local speedMeter = overlay.adsSpeedMeter
    if speedMeter ~= nil and getIsSpeedMeterExtended(speedMeter.vehicle) then
        return renderWithOpacityBoost(overlay, originalRender, ...)
    end
    return originalRender(overlay, ...)
end

local function renderSpeedBgWithExtension(overlay, ...)
    local hud = ADS_Main ~= nil and ADS_Main.hud or nil
    if hud ~= nil and overlay.adsSpeedMeter ~= nil then
        hud:drawSpeedMeterExtension(overlay.adsSpeedMeter)
    end

    local result = renderVanillaBgLayer(overlay, ...)
    if hud ~= nil and overlay.adsSpeedMeter ~= nil then
        hud:drawSpeedMeterDepth(overlay.adsSpeedMeter)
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

local function installSpeedMeterExtension(speedMeter)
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

local function getReadingsGeometry(hud, speedMeter, rows, height, cacheKey)
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local width = speedMeter:scalePixelToScreenWidth(layout.width)
    local labelSize = speedMeter:scalePixelToScreenHeight(layout.labelSize)
    local valueSize = speedMeter:scalePixelToScreenHeight(layout.valueSize)
    local unitSize = speedMeter:scalePixelToScreenHeight(layout.unitSize)
    local textGap = speedMeter:scalePixelToScreenHeight(layout.textGap)
    local separatorHeight = math.max(1 / g_screenHeight, speedMeter:scalePixelToScreenHeight(layout.separatorHeight))
    local cached = hud[cacheKey]
    local unchanged = cached ~= nil and cached.rows == rows and cached.height == height and cached.width == width
        and cached.labelSize == labelSize and cached.valueSize == valueSize and cached.unitSize == unitSize
        and cached.textGap == textGap and cached.separatorHeight == separatorHeight
    if unchanged then
        -- Rows are reused between frames, so compare against the texts the
        -- layout was measured with rather than the row tables themselves.
        local texts = cached.texts
        for index, row in ipairs(rows) do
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

    local contentHeight = 0
    for _, row in ipairs(rows) do
        setTextBold(false)
        row.labelSize = labelSize * math.min(1, width / math.max(getTextWidth(labelSize, row.label), 0.000001))
        row.unitSize = unitSize * math.min(1, width / math.max(getTextWidth(unitSize, row.unit), 0.000001))
        row.labelHeight = getTextHeight(row.labelSize, row.label)
        row.unitHeight = getTextHeight(row.unitSize, row.unit)
        setTextBold(true)
        row.valueSize = valueSize * math.min(1, width / math.max(getTextWidth(valueSize, row.value), 0.000001))
        row.valueHeight = getTextHeight(row.valueSize, row.value)
        contentHeight = contentHeight + row.labelHeight + row.valueHeight + row.unitHeight + 2 * textGap
    end

    -- Halve the four gaps of the full-height layout, then share the recovered
    -- space above and below the column to keep its centre aligned with the bar.
    local freeHeight = height - contentHeight - (#rows - 1) * separatorHeight
    local gap = freeHeight / (4 * (#rows - 1))
    local top = height - freeHeight * 0.25
    for index, row in ipairs(rows) do
        row.labelY = top
        row.valueY = row.labelY - row.labelHeight - textGap
        row.unitY = row.valueY - row.valueHeight - textGap
        local bottom = row.unitY - row.unitHeight
        if index < #rows then
            row.separatorY = bottom - gap - separatorHeight
            top = row.separatorY - gap
        end
    end
    local texts = {}
    for _, row in ipairs(rows) do
        table.insert(texts, row.label)
        table.insert(texts, row.value)
        table.insert(texts, row.unit)
    end
    cached = {height = height, width = width, labelSize = labelSize, valueSize = valueSize,
        unitSize = unitSize, textGap = textGap, separatorHeight = separatorHeight, rows = rows, texts = texts}
    hud[cacheKey] = cached
    return cached
end

local function drawReadings(hud, speedMeter, centerX, baseY, height, rows, cacheKey)
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local geometry = getReadingsGeometry(hud, speedMeter, rows, height, cacheKey)

    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextVerticalAlignment(RenderText.VERTICAL_ALIGN_TOP)
    for index, row in ipairs(geometry.rows) do
        setTextBold(false)
        setTextColor(unpack(layout.secondaryColor))
        renderText(centerX, baseY + row.labelY, row.labelSize, row.label)
        renderText(centerX, baseY + row.unitY, row.unitSize, row.unit)
        setTextBold(true)
        -- Colour comes from the live sample, not the cached text geometry:
        -- a changed limit can change a warning while the printed value stays.
        if rows[index].isWarning then
            setTextColor(unpack(ADS_Hud.COLOR_HINT_WARNING))
        else
            setTextColor(1, 1, 1, 1)
        end
        renderText(centerX, baseY + row.valueY, row.valueSize, row.value)

        if row.separatorY ~= nil then
            local width = speedMeter:scalePixelToScreenWidth(layout.separatorWidth)
            drawFilledRect(centerX - width * 0.5, baseY + row.separatorY, width,
                geometry.separatorHeight, unpack(layout.separatorColor))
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

local function getFuelReadingRows(hud, readings)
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

    for _, row in ipairs(rows) do
        local number = readings ~= nil and readings[row.field] or nil
        if row.value == nil or number ~= row.number then
            row.number = number
            row.value = number ~= nil and g_i18n:formatNumber(number * row.factor, row.decimals)
                or hud.fuelReadingUnavailableText
        end
    end
    return rows
end

function ADS_Hud:drawFuelReadings(speedMeter, centerX, baseY, height)
    local spec = speedMeter.vehicle.spec_AdvancedDamageSystem
    local rows = getFuelReadingRows(self, spec ~= nil and spec.fuelReadings or nil)
    centerX = centerX + speedMeter:scalePixelToScreenWidth(ADS_Hud.FUEL_READINGS_LAYOUT.offsetX)
    drawReadings(self, speedMeter, centerX, baseY, height, rows, "fuelReadingsGeometry")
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
    local layout = ADS_Hud.FUEL_READINGS_LAYOUT
    local baseY = speedMeter.adsFuelDamageY
    if speedMeter.fuelIcon ~= nil then
        local _, fuelIconY = speedMeter.fuelIcon:getPosition()
        baseY = fuelIconY - speedMeter.fuelIconOffsetY + speedMeter.fuelBarOffsetY
    end
    local height = speedMeter:scalePixelToScreenHeight(layout.fallbackBarHeight)
    if speedMeter.barMaxScaleWidth ~= nil then
        local rotationScale = speedMeter:scalePixelToScreenHeight(1) / speedMeter:scalePixelToScreenWidth(1)
        height = speedMeter.barMaxScaleWidth * rotationScale + 2 * speedMeter:scalePixelToScreenHeight(layout.barEndSize)
    end
    local centerX = iconX + icon.width * 0.5
    if speedMeter.adsFuelReadingsActive then
        ADS_Main.hud:drawFuelReadings(speedMeter, centerX, baseY, height)
    elseif not getIsSpeedMeterExtended(speedMeter.vehicle) then
        return icon.adsFuelOriginalRender(icon, ...)
    end
end

local function positionBarWithFuelReadings(bar, x, y, ...)
    local speedMeter = bar.adsFuelSpeedMeter
    bar.adsBarNeedsPosition = false
    bar.adsIsFuelDamageBar = speedMeter.adsFuelReadingsActive
        and speedMeter.adsFuelDamageX ~= nil and speedMeter.adsFuelDamageY ~= nil
        and math.abs(x - speedMeter.adsFuelDamageX) < 0.000001
        and math.abs(y - speedMeter.adsFuelDamageY) < 0.000001
    return bar.adsFuelOriginalSetPosition(bar, x, y, ...)
end

local function setBarMiddlePartWithFuelReadings(bar, ...)
    bar.adsBarNeedsPosition = true
    return bar.adsFuelOriginalSetMiddlePart(bar, ...)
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
    return bar.adsFuelOriginalRender(bar, ...)
end

local function renderReadingsHeaderIcon(icon, ...)
    local speedMeter = icon.adsHeaderSpeedMeter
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
    if speedMeter.repairIcon == nil or speedMeter.bar == nil then
        return
    end
    local icon = speedMeter.repairIcon
    if icon.adsFuelSpeedMeter == nil then
        icon.adsFuelSpeedMeter = speedMeter
        icon.adsFuelOriginalRender = icon.render
        icon.render = renderRepairIconWithFuelReadings
    end
    local bar = speedMeter.bar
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

local originalSpeedMeterDisplayDraw = SpeedMeterDisplay.draw

SpeedMeterDisplay.draw = function(self, ...)
    installSpeedMeterExtension(self)
    installFuelReadings(self)
    self.adsFuelReadingsActive = false
    self.adsFuelDamageX = nil
    self.adsFuelDamageY = nil
    self.adsDamageSelectionEnabled = g_modIsLoaded ~= nil and g_modIsLoaded.FS25_DamageBarSelection == true

    local vehicle = self.vehicle
    if vehicle == nil or not self.isVehicleDrawSafe or vehicle.rootVehicle == nil then
        return originalSpeedMeterDisplayDraw(self, ...)
    end

    local selectedTool = self.adsDamageSelectionEnabled and getSelectedDamageVehicle(vehicle) or nil
    local columnVehicle = self.adsDamageSelectionEnabled and (selectedTool or vehicle) or vehicle
    if getIsSpeedMeterExtended(columnVehicle) and ADS_Main ~= nil and ADS_Main.hud ~= nil then
        self.adsFuelReadingsActive = self.repairIcon ~= nil and self.bar ~= nil
        local result = originalSpeedMeterDisplayDraw(self, ...)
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




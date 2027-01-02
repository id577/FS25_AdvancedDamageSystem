-- ==========================================================
--                     SERVICE POINT HUD
-- ==========================================================
-- Service wheels share outlined rounded sectors, animated focus and action captions. Focus motion
-- leaves the input annulus fixed. Condition icons keep their diagnostic colours.
-- While warnings are visible, report the drawn wheels, captions and controls to the HUD for placement.
-- The wrench pages through nearby parts with fixed navigation and one selected-part card.
-- Storage wheels keep the part centred, with an outward-facing brand tag
-- and a matching logo beside the vehicle model in the action caption.
-- Supply tags show size, volume or grease code. A gun's paint swatch
-- sits on the inner edge and follows the selected tool into its caption.
-- Loose supplies share those captions only under the native hands reticle.
-- Nearby dots are visual aids and never claim input from hands or controls.
-- Rounded HUD surfaces share pixel-aligned rows so projected controls stay seamless in motion.
-- Heater wheels separate the selected power and target from the live operating state.
-- Drum captions show the selected container. During pumping the ring tracks the held canister.
-- Busy pump and jack controls can explain their lockout without taking input.
-- Generator and crane markers keep their progress rings during transitions.
-- WO-8 and oil refill markers show the aimed reservoir. Cartridge markers
-- separate the incoming charge, box count and discarded grease.
-- Station holders and switches use the nearest reachable marker under the reticle.
-- Focus enlargement leaves the hit circle fixed, including on tool return.
-- Bay controls draw a progress ring in motion and guide the player to a visible prerequisite.
-- Vehicle and implement icons have a quiet double rim. The outer line turns lime
-- in the wheel hub and gives way to progress during automatic inspection.
-- The world rims share 256 px masks with a prefiltered 128 px level for small badges.
-- The marker and Back share focus during manual inspection.
-- The HUD cone folds idle vehicle, tool and equipment markers into dots, even
-- for a single target. Access previews never extend the range of an action.
-- Open wheels, focused controls and work progress stay legible.
-- Controls visible only from the wrong side show a neutral locator dot.
-- These never have focus, even with the inspection cone disabled.
-- World captions use a shared layout for actions, information, risks, blocked actions
-- and confirmations. A change of object or control restarts the entrance even for
-- identical labels. Marker tint eases independently of input and live readings.
-- Inspection and repair cards share the caption frame. A condition stripe, readings
-- and a separate note preserve the inspection depth and precision supplied by the report.
-- Inspection and top-up share a pointer above the dipstick's MIN–MAX bracket. Component
-- bars outline five segments and stripe only readings unavailable at this depth.
-- Loose items, appliances and equipment holders share a graphite marker. Only lone
-- available targets pulse. Socket banks retain their full input radius and show the
-- focused socket number separately from the action.
-- Zone rims follow the same visibility rules as their icons, with a dashed rim for
-- empty slots. The hub tracks the zone while the active sector tracks its timed step.
-- The battery terminal icon shows their current state. The label names the action.
-- The wrench cancel action targets the order displayed by its marker.
-- During manual component work only the active zone accepts input. Its automatic
-- action and Cancel work stay together below the bolts or repair points. The active
-- marker and gauge share the live limits and progress from the workshop view.
-- Periodic look checks select a vehicle by its body or projected service points and
-- retain it within its body range. Applicable points share that range for display.
-- Captive drain hoses can be taken from a header through its own or its carrier's wheel.
-- A mounted front loader shares the tractor's grease selection and wrench inspection.
-- Its markers, scan progress and readings belong to the actual attachment.
-- Harvester grease markers use the same gun and mechanism icons as the inspection report.
-- Focus and actions use each point's reach, including special exterior access.
-- Draw service markers back to front and clip button text around foreground icons.
-- Component sectors unfold and retract from the hub without changing hit areas.
-- Equipment and station controls share foreground priority and caption clearance.
-- Shutters join the same draw pass. Open wheels own input before world controls.
-- Station hints share world anchors with drawing. Screen positions follow the render camera.
-- Crowded neighbours fold into dots, except moving controls and guided return targets.
-- The FC20 and the service nozzle use the same fuel marker on vehicles.
-- The focused generator key and diesel filler show the generator tank level.
-- Outlet banks show the selected socket number and fit markers between adjacent sockets.
-- One heater marker opens a wheel for power, mode, temperature and a nested
-- timer. The primary action steps forward and a right click steps back.
-- The closing heater wheel releases input before it folds into the marker.
-- The selected unit owns the reticle until the wheel closes.
-- The impact wrench reveals appliance cartons' installation markers. While
-- choosing the spot or fitting the appliance, other service markers are hidden.
-- With the impact wrench equipped, installed appliances offer a dismantle
-- marker that uses the wrench's primary action. Its ring follows the same
-- timed work as the bottom activity bar, even when the reticle moves.
-- The T-20M uses the ADS reset arrow for its minimum and maximum readings.
-- The EM-100 keeps its button markers below the LCD and follows the swinging latch.
-- Only the area under the reticle affects input.
-- Input selects targets each frame. HUD drawing reprojects visible world anchors with the render camera. The case wheel uses the
-- same projected markers and keeps the camera in control during selection.
-- Shift+R toggles all world interaction markers; inspection reuses the player inspection lifecycle.
-- The player input help reads the mode state to offer Show or Hide independently of focus.
-- Inspection height follows the player's eyes in world space, never above them.
-- The vehicle wheel offers automatic/manual inspection, the battery terminals, service dialogs
-- and Vehicle: the hub of the machine with its log, workshop, settings and setup (ADS_VehicleHubDialog).
-- The terminals are also a setting in the hub.
-- Manual fluid points reveal dialog-equivalent condition/level after a timed look.
-- The other manual points (air filter, battery, radiator, air intake, lubrication)
-- behave the same and show the window's condition wording without a scale.
-- Wrench sectors and findings use registry icons for shared drive and fan variants.
-- Manual results and component sectors share a left-aligned result card with an icon,
-- title and status, and optional rows and notes. The battery result shows its badges and
-- replacement hours without a scale.
-- Completed bare-hand checks submit the point for server-side observation.
-- Manual and automatic inspection share one local presentation cache: a completed automatic
-- inspection reveals every manual point and skips points with unchanged readings.
-- A point with a result cannot be looked at again while it still reads the same:
-- only a changed state (wording, dipstick level, badges, hours) opens a new look.
-- The dismantle choice reuses manual-mode navigation with only battery/filter removal points.
-- Every wheel divides the full circle equally by its current option count.
-- Storage wheels send the item behind the displayed sector, even when the
-- slot has already changed since the last menu refresh.
-- Local audio follows open/hover/accepted-action transitions, never draw calls.
-- Accepted inspection choices reverse the wheel; running work keeps its chosen
-- icon, moving it from the sector into the central progress marker.
-- Central inspection reach uses vehicle bounds, keeping the
-- same access around large bodies without extending hands-on service reach.
-- Own self-propelled vehicles also offer the vehicle tool box (ADS_VehicleToolBox):
-- the vehicle wheel folds and the box wheel unfolds in its place, one sector per
-- slot. Cases and toolboxes mark free slots with dashed arcs and show occupancy
-- in the hub. Sale vehicles keep inspection-only access.
-- While anything is held, the targeted vehicle shows a "Stow in Vehicle Toolbox"
-- marker at the inspection anchor. In wrench repair mode the slot opens the cart
-- of parts picked from the component wheels. A notice confirms the pick and the
-- Parts button pulses once it comes into view. With an active work order it becomes
-- a red-bordered "Cancel work" button, and the repaired component's zone shows the
-- component icon and a circular progress ring. In wrench inspection modes the slot
-- becomes an "Auto-inspect" button that scans all remaining points and zones in turn.
-- The impact wrench wheel offers pre-shift inspection, zone inspection depths
-- (ADS_Maintenance, FIELD ZONE INSPECTION), repairs and the self-service window.
-- Pre-shift uses the same points and report with or without the wrench. A zone inspection
-- depth shows the manual points plus one point per inspection zone.
-- Aiming at a zone unfolds a sector per component; a click scans the zone and reveals the
-- components in order, each recorded on the server when finished, so looking away keeps
-- them. Sector states come from the confirmed data through the workshop window's own view
-- (ADS_WorkshopDialog.getComponentStatusView). Zones and the filter points work the wrench.
-- Parts badges leave condition colours intact. A compatible nearby box takes
-- precedence over cart and purchase marks on the sector, zone and component card.
-- A just-read point, a fully scanned zone and each revealed component send out one ring.
-- Confirmed red readings keep a compact exclamation mark outside the cone.
-- The inspection total includes off-screen points and counts a wrench zone only once.
-- A zone read at the chosen depth stays closed until its data goes stale, the engine has
-- been started since (the pre-shift cache rule) or the workshop asks to recheck its system.
-- A blocked point shows the reason in smaller orange text inside its action label.
-- Every ADS hand tool, and any tool that pours through ADS_Canisters.getHeldPourFluid,
-- keeps the native first-person reticle above service overlays.
-- Compatible service points emit one soft wave until aimed. Focus grows into a steady
-- lime marker; diagnostic colours stay visible. Missing parts have a dashed rim.
-- Work progress replaces focus feedback without changing the interaction radius.
-- A graphite track and a light moving tip frame the 120-step progress arc.
-- Unknown findings pulse only at rest and reveal the part after the check.
-- Nearby grease cartridges and boxes show markers; the aimed point carries reload progress.
-- Empty hands can take one item from a loaded pallet or cartridge box via its world pickup point.
-- Mains outlets and the plugs of the mobile charger and the air compressor have pickup markers. The player targets the vehicle body directly
-- to connect a held lead or disconnect it with empty hands.
-- Canisters and the oil dispenser show the inspection point for the fluid they carry,
-- and nearby 200 l drums that still have room (without a mounted LP-200) as pour targets.
-- The grease gun shows the selected machine's lubrication points and uses its own held action.
-- The shop blow gun in hand shows the air outlet of machines with service air; its own click
-- connects there (handleAirGunClick), and the connected machine's outlet opens a two-sector
-- wheel: disconnect and put into the tool box, or only disconnect. Machines with service air
-- add "take the blow gun" to the inspection wheel, which also connects the taken gun.
-- Marker style: olive/lime means "can interact" (lime and slightly larger when aimed); grey and
-- the condition colours belong to manual inspection results only; orange text says why an action
-- is blocked. The vehicle marker is larger and fixed in size with an outer ring that stays lit
-- while its manual mode is open. Actions (stow in vehicle toolbox, back) are labelled pill buttons.

ADS_ServicePointHud = ADS_ServicePointHud or {}
local M = ADS_ServicePointHud
local modDirectory = g_currentModDirectory
local modTypePrefix = (g_currentModName or "") .. "."
local nativeHandsDraw = HandToolHands ~= nil and HandToolHands.onDraw or nil
local MARKER_TEXTURE = "images/textures/ui/servicePointMarker.dds"
local PROGRESS_TEXTURE = "images/textures/ui/servicePointProgress.dds"
local WHEEL_TEXTURE = "images/textures/ui/servicePointWheel.dds"
local MAIN_RING_TEXTURE = "images/textures/ui/servicePointRing.dds"
local MASK_SIZE = 256
local PROGRESS_STEPS, PROGRESS_COLUMNS, PROGRESS_TILE = 120, 16, 128
local PROGRESS_ATLAS_SIZE = {2048, 1024}
-- Linear tints tuned against the composited colors in the game HUD.
local CREAM = {1.0, 0.89, 0.60}
local WARNING_COLOR = {1.0, 0.5, 0.0} -- as ADS_Hud.COLOR_HINT_WARNING
local DETAIL_SIZE, CAPTION_TEXT_WIDTH = 0.013, 0.36
local MARKER_ACCENT_AIMED = {0.61, 0.67, 0.043}
local serviceMarker = {skid = {skidFiller = true, markerDetail = 1}, masks = {}}
local MARKER_BACKGROUND = {0.016, 0.015, 0.011}
local MARKER_BACKGROUND_AIMED = {0.037, 0.041, 0.012}
local PROGRESS_TRACK = {0.061, 0.068, 0.056}
local progressFrames = {}
local wheel = {
    tagEdge = {0.32, 0.34, 0.32},
    arcTexture = "images/textures/ui/servicePointWheelArc.dds", arcAtlasSize = {1024, 256},
    fill = {0.012, 0.015, 0.014}, accent = {0.64, 0.77, 0.074},
    ink = {0.016, 0.019, 0.008}, paper = {0.94, 0.89, 0.72}, shadow = {0, 0, 0}
}
-- Manual inspection: points not yet looked at are grey; looked-at points take the
-- condition colour of their result (the inspection window's colours).
local UNSCANNED_ACCENT = {0.30, 0.30, 0.29}
local UNSCANNED_ACCENT_AIMED = {0.55, 0.55, 0.53}
local UNSCANNED_ICON = {0.62, 0.62, 0.60}
-- The question mark and its two corners share a centre but pulse independently.
local findingIcon = {texture = "images/textures/ui/servicePointFinding.dds", tint = {}}
local FINDING_PREFIX = "finding:"
local FINDING_REFRESH_MS = 500
local FINDING_UNKNOWN_TITLE = "ads_inspection_tip_title_findings"
local COMPONENT_ICON_DIRECTORY = "images/icons/service/components/"
-- Marker and button style; one table, as this chunk is close to Lua's limit of 200 locals.
local STYLE = {
    FOCUS_SCALE = 1.12, -- aimed markers and buttons grow a little
    -- Idle work targets and isolated equipment markers share one soft wave.
    PING_PERIOD_MS = 1650, PING_GROWTH = 0.42, PING_ALPHA = 0.52,
    FINDING_PERIOD_MS = 3200,
    -- Keep input and button anchors independent of the animated vehicle badge.
    MAIN_DIAMETER = 0.046,
    SKID_MARKER_DIAMETER = 0.039,
    MAIN_RING_SCALE = 1.28,
    POINT_DIAMETER = 0.039,
    -- Radial distances in screen heights, independent of the interaction radius.
    CONE_RADIUS = 0.18, DOT_DIAMETER = 11 / 1080, ALERT_DIAMETER = 24 / 1080,
    VEHICLE_SCALE = 1.10,
    -- Wrench inspection zones look like the vehicle marker: a little larger, with the outer ring.
    ZONE_SCALE = 1.30,
    -- A dismantled part: grey ring and a faded icon (an empty slot), not a condition colour.
    EMPTY_SLOT_ICON_ALPHA = 0.40,
    -- Pill buttons; the secondary one ("Back") stays quiet until its marker is aimed.
    PILL_TEXT_SIZE = 0.015,
    PILL_HEIGHT = 0.030,
    PILL_GAP = 0.008,
    ACTION_EDGE = {0.11, 0.12, 0.105},
    ACTION_CORAL = {0.90, 0.23, 0.16},
    ACTION_WARNING = {1, 0.46, 0.38},
    ACTION_GROWTH = 0.065,
    ACTION_RADIUS = 0.24,
    PILL_SECONDARY_TEXT = {0.72, 0.68, 0.55},
    CANCEL_WORK_ICON = "images/icons/workshop/workshop_status_fault.dds",
    AUTO_INSPECT_ICON = "images/icons/service/radial/automaticInspection.dds",
    VIEW_REPORT_ICON = "images/icons/service/radial/workshopOverview.dds",
    INSPECTION_NOTE_TEXT = {0.75, 0.75, 0.73}
}
-- "Back" button under the vehicle marker while manual inspection is open.
local BACK_ICON = "images/icons/workshop/workshop_collapse.dds"
local BACK_ICON_ROTATION = math.pi * 0.5 -- the up arrow turned to point left
local BACK_LABEL = "button_back"
local WHEEL_TILE, WHEEL_COLUMNS = 512, 4
local WHEEL_ATLAS_SIZE = {2048, 4096}
local WHEEL_ICON_DIRECTORY = "images/icons/service/radial/"
local FRONT_LOADER_ICON = "images/icons/vehicles/front_loader.dds"
local ICON_DIRECTORY = "images/icons/service/consumables/"
local GREASE_RELOAD_ICON = ICON_DIRECTORY .. "greaseReload.dds"
local CASE_ATLAS = "images/icons/service/toolCase.dds"
local CASE_TILE = 128
local CASE_ATLAS_SIZE = {512, 256}
local CASE_MARKER_DIAMETER, CASE_WHEEL_DIAMETER, CASE_WHEEL_RADIUS = 0.055, 0.268, 0.092
local CASE_SECTOR_INNER, CASE_SECTOR_OUTER = 55 / MASK_SIZE, 120 / MASK_SIZE
local caseWheel, caseIcons, wheelLayouts = {}, {}, {}
-- Outlet markers share pickup occlusion and the primary hands action.
local pickup = {oilerRefillIcon = ICON_DIRECTORY .. "oilerRefill.dds"}
pickup.jackIcons = {
    ads_tractor_jack_anchor = "images/icons/service/jack/anchor.dds",
    ads_tractor_jack_lower = "images/icons/service/jack/lower.dds",
    ads_tractor_jack_fit_adapter = "images/icons/service/jack/fitAdapter.dds",
    ads_tractor_jack_remove_adapter = "images/icons/service/jack/removeAdapter.dds",
    ads_tractor_jack_pump = "images/icons/service/jack/pump.dds"
}
pickup.equipmentIcons = {
    drainGun = "images/icons/service/portableEquipment/wasteGun.dds",
    airGun = "images/icons/service/portableEquipment/airGun.dds",
    jumperCables = "images/icons/service/portableEquipment/jumperCables.dds",
    oilGun = "images/icons/service/portableEquipment/oilGun.dds"
}

function STYLE.getCaseMarkerDiameter(target)
    return ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isLocker(target)
        and STYLE.SKID_MARKER_DIAMETER or CASE_MARKER_DIAMETER
end

local pendingTransfer
-- Vehicle tool box: the box wheel at the inspection marker, the store marker
-- while something is held and the transfer awaiting the server.
local boxWheel, storeMarker, boxTransfer = {}, {}, nil
local pathIcons = {}
local pointAudio = {}

local function playMenuSound(action)
    if ADS_Audio ~= nil then ADS_Audio.play2D("ui.radial." .. action) end
end

-- A click that does nothing (blocked, unavailable, refused) answers with the "denied" sound.
-- A click on the neutral hub of a wheel is not a choice and stays silent.
function M.playDenied()
    playMenuSound("denied")
end

local function updateMenuHover(state, target, choice)
    if choice ~= nil and (state.soundTarget ~= target or state.soundChoice ~= choice) then
        playMenuSound("hover")
    end
    state.soundTarget, state.soundChoice = target, choice
end

-- Cache geometry and overlays per option count; no per-frame table creation.
local function getWheelLayout(count)
    local layout = wheelLayouts[count]
    if layout == nil then
        assert(count >= 1 and count <= 16, "Radial menu supports 1–16 choices")
        -- Leave room between icons even in a full 16-slot case.
        layout = {step = 2 * math.pi / count, iconScale = math.min(1, 11 / count)}
        for i = 1, count do
            local angle = (i - 1) * layout.step
            layout[i] = {x = -math.sin(angle), y = math.cos(angle), angle = angle}
        end
        wheelLayouts[count] = layout
    end
    return layout
end

local function getWheelChoice(dx, dy, radius, diameter, count)
    if count == 0 or radius < diameter * CASE_SECTOR_INNER or radius > diameter * CASE_SECTOR_OUTER then return nil end
    local layout = getWheelLayout(count)
    local angle = math.atan2(-dx, dy)
    return math.floor((angle / layout.step + 0.5) % count) + 1
end
local points = {
    inspection = {label = "ads_inspection_dialog_title", icon = "images/icons/vehicles/tractor_medium.dds"},
    motorOil = {label = "ads_service_point_drain_oil"},
    coolant = {label = "ads_service_point_drain_coolant", title = "ads_ws_consumable_coolant"},
    transmissionHydraulicOil = {label = "ads_service_point_drain_utto", title = "ads_ws_consumable_transmission_hydraulic_oil"},
    hydraulicOil = {label = "ads_service_point_drain_hydraulic_oil", title = "ads_ws_consumable_hydraulic_oil"},
    gearOil = {label = "ads_service_point_drain_gear_oil", title = "ads_ws_consumable_gear_oil",
        icon = "images/icons/service/consumables/gearOil.dds"},
    hydraulicOilFilter = {title = "ads_ws_consumable_hydraulic_filter", inspectionPoint = true, filter = true},
    -- Manual-inspection points beyond the fluids; labels are the inspection window's own keys.
    -- ADS_ServicePoints.INSPECTION_POINT_KEYS lists the same keys.
    airFilter = {title = "ads_inspection_air_filter", inspectionPoint = true},
    battery = {title = "ads_inspection_section_battery", inspectionPoint = true},
    radiator = {title = "ads_inspection_radiator", inspectionPoint = true,
        icon = "images/icons/service/components/radiator.dds"},
    airIntake = {title = "ads_inspection_air_duct", inspectionPoint = true, icon = ICON_DIRECTORY .. "airFilter.dds"},
    chassisLubrication = {title = "ads_inspection_lubrication_chassis", inspectionPoint = true},
    hitchLubrication = {title = "ads_inspection_lubrication_hitch", inspectionPoint = true},
    ptoLubrication = {title = "ads_inspection_lubrication_pto", inspectionPoint = true},
    loaderLubrication = {title = "ads_inspection_lubrication_loader", inspectionPoint = true},
    workUnitLubrication = {title = "ads_inspection_lubrication_work_unit", inspectionPoint = true},
    harvestDriveLubrication = {title = "ads_lubrication_point_harvest_drive", inspectionPoint = true, harvestGrease = true},
    harvestProcessingLubrication = {title = "ads_lubrication_point_harvest_processing", inspectionPoint = true, harvestGrease = true},
    harvestUnloadingLubrication = {title = "ads_lubrication_point_harvest_unloading", inspectionPoint = true, harvestGrease = true},
    implementJointLubrication = {title = "ads_lubrication_point_implement_joints", inspectionPoint = true},
    implementBearingLubrication = {title = "ads_lubrication_point_implement_bearings", inspectionPoint = true},
    implementChainLubrication = {title = "ads_lubrication_point_seed_chain", inspectionPoint = true,
        icon = ICON_DIRECTORY .. "oilChain.dds"},
    implementFasteners = {title = "ads_fasteners_point_implement", label = "ads_service_point_tighten_fasteners",
        inspectionPoint = true},
    -- The machine's compressed-air outlet for the shop blow gun (ADS_ServicePoints.getAirSupplyOffset).
    airSupply = {title = "ads_air_supply_point", icon = "images/icons/service/radial/airBlower.dds"}
}
for key, point in pairs(points) do point.key = key end
local vehicle, focus, previewPoint, serviceTool, nextLook
local pointKeys, usingRatchet, usingPart, usingGrease, pourFluidKey, inspectionHeadY
-- Vehicle air gun (adsHandTools.isVehicleAirGun): the outlet point connects the gun; on the
-- machine it is connected to, the point opens a wheel to disconnect, or disconnect and store.
-- One local for all of it: this chunk is close to Lua's limit of 200 locals.
-- using: the held tool is one; keys: its point keys; wheel: the outlet wheel state;
-- pending: a gun taken through the inspection wheel connects to that machine once in hand.
local airGun = {keys = {"airSupply"}, aim = {}, serviceAirCache = {}}
local pourPointKeys = {}
local GREASE_POINT_FULL = "ads_grease_gun_point_full"
-- Per-key grease lists and l10n names, built once: labels are drawn every frame.
local greaseKeyLists, greaseNames = {}, {}

function M.isMowerServiceTarget(target)
    return ADS_Mowers ~= nil and ADS_Mowers.getProfile(target) ~= nil
end
local function getGreaseKeys(key)
    local keys = greaseKeyLists[key]
    if keys == nil then keys = {key}; greaseKeyLists[key] = keys end
    return keys
end
local function getGreaseName(key, target)
    if key == "implementJointLubrication" or M.isMowerServiceTarget(target)
        or (ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil) then
        return ADS_Consumables.getLubricationPointsName(getGreaseKeys(key), target) or "implement_joints"
    end
    local name = greaseNames[key]
    if name == nil then
        name = ADS_Consumables.getLubricationPointsName(getGreaseKeys(key)) or "work_unit"
        greaseNames[key] = name
    end
    return name
end
local pointPulseStartedAt
local inspectionWheel = {expanded = false, progress = 0}
M.drainHoseMode = false -- The hose owner while its markers are active.
M.drainHoseKeys = {"inspection", "motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil", "gearOil"}
local manualInspectionVehicle
local dismantleMode = false
local dismantlePointKeys = {"inspection", "airFilter", "battery"}
local fluidInspection

-- Powered vehicles check fluids first. Implements check their grease points and exterior findings.
local manualPointKeys = {"inspection", "motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil",
    "airFilter", "battery", "radiator", "airIntake",
    "chassisLubrication", "hitchLubrication", "ptoLubrication", "loaderLubrication", "workUnitLubrication",
    "harvestDriveLubrication", "harvestProcessingLubrication", "harvestUnloadingLubrication"}

-- Manual mode adds one point per visual finding (ADS_InspectionDialog.getVisualFindings)
-- to the fixed points; the list follows breakdowns as they appear or are repaired.
local currentManualKeys, findingVehicle, nextFindingRefresh = manualPointKeys, nil, 0

-- Manual-point helpers in one local: this chunk is close to Lua's limit of 200 locals.
local manualPoints = {implementKeys = {"implementJointLubrication", "implementBearingLubrication", "implementChainLubrication", "implementFasteners"}}
M.wrenchImplementHandKeys = {"inspection", "implementFasteners"}

-- Impact wrench zone inspection state and helpers, one local for the same reason.
-- tool: the held wrench; level: the chosen depth; scan: the running zone scan;
-- zonePoint/section: the zone whose sectors are open and the aimed sector.
local wrench = {keys = {}, reportAt = 0, PARTS_ICON = WHEEL_ICON_DIRECTORY .. "parts.dds"}

function manualPoints.isPreShiftMode()
    return serviceTool == nil and wrench.level == nil and not wrench.repair and not dismantleMode and not M.drainHoseMode
end

function manualPoints.isFastenerAction(key)
    return key == ADS_ServicePoints.IMPLEMENT_FASTENERS_KEY
        and (usingRatchet or (serviceTool == nil and wrench.tool ~= nil and manualInspectionVehicle == nil
            and not dismantleMode and not M.drainHoseMode))
end

function manualPoints.getOwner(target, key)
    if points[key] ~= nil and points[key].loaderZone then
        local loader = ADS_Maintenance.getWorkshopFrontLoader(target)
        if loader == wrench.loader then return loader end
        return nil
    end
    if points[key] ~= nil and points[key].headerPoint then
        return ADS_Maintenance.getWorkshopHeader(target)
    end
    if key == "implementJointLubrication" and target ~= nil and target.spec_AdvancedDamageSystem ~= nil
        and not M.isMowerServiceTarget(target) then
        return ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil
            and ADS_ImplementState.getAttachedFrontLoader(target) or nil
    end
    return target
end

function manualPoints.addHeaderKey(keys, header, id, attached)
    local key = attached and "header:" .. id or id
    if points[key] == nil then
        local source = points[id]
        points[key] = {key = key,
            headerPoint = true, physicalKey = id,
            title = source.title, inspectionPoint = source.inspectionPoint, icon = M.getPointIconPath(id, header)}
    end
    keys[#keys + 1] = key
end

function manualPoints.addFindings(keys, target, attached)
    for _, finding in ipairs(ADS_InspectionDialog.getVisualFindings(target)) do
        local id = FINDING_PREFIX .. finding.componentId
        local key = attached and "header:" .. id or id
        if points[key] == nil then
            local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
                and ADS_Components.getComponentDefinition(finding.componentId) or nil
            points[key] = {key = key, finding = true, componentId = finding.componentId,
                headerPoint = attached, physicalKey = id,
                icon = M.getFindingIconPath(finding.componentId),
                title = definition ~= nil and definition.name or FINDING_UNKNOWN_TITLE,
                nextProbe = 0, nextBlockCheck = 0}
        end
        keys[#keys + 1] = key
    end
end

function manualPoints.buildKeys(target)
    local keys = {}
    local implement = target ~= nil and target.spec_AdvancedDamageSystemImplement ~= nil
    local mower = M.isMowerServiceTarget(target)
    if implement then
        keys[1] = "inspection"
        for _, key in ipairs(manualPoints.implementKeys) do
            if ADS_ServicePoints.getInspectionPointOffset(target, key, true) ~= nil then
                keys[#keys + 1] = key
            end
        end
    else
        for _, key in ipairs(manualPointKeys) do keys[#keys + 1] = key end
        if mower then
            for _, key in ipairs(manualPoints.implementKeys) do
                if ADS_ServicePoints.getInspectionPointOffset(target, key, true) ~= nil then
                    keys[#keys + 1] = key
                end
            end
        else
            local loader = manualPoints.getOwner(target, "implementJointLubrication")
            if loader ~= nil and loader ~= target
                and ADS_ServicePoints.getInspectionPointOffset(loader, "implementJointLubrication", true) ~= nil then
                keys[#keys + 1] = "implementJointLubrication"
            end
        end
    end
    if mower then
        if ADS_ServicePoints.getInspectionFluidOffset(target, "gearOil", true) ~= nil then
            keys[#keys + 1] = "gearOil"
        end
        if implement and ADS_ServicePoints.getInspectionFluidOffset(target, "hydraulicOil", true) ~= nil then
            keys[#keys + 1] = "hydraulicOil"
        end
        if implement and ADS_ServicePoints.getInspectionPointOffset(target, "hydraulicOilFilter", true) ~= nil then
            keys[#keys + 1] = "hydraulicOilFilter"
        end
    end
    local header = ADS_Maintenance ~= nil and ADS_Maintenance.getWorkshopHeader ~= nil and ADS_Maintenance.getWorkshopHeader(target) or nil
    if header == nil and ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil then header = target end
    if header ~= nil then
        local attached = header ~= target
        for _, id in ipairs(ADS_ServicePoints.HEADER_FLUID_KEYS) do
            if ADS_ServicePoints.getInspectionFluidOffset(header, id, true) ~= nil then
                manualPoints.addHeaderKey(keys, header, id, attached)
            end
        end
        if ADS_ServicePoints.getInspectionPointOffset(header, "hydraulicOilFilter", true) ~= nil then
            manualPoints.addHeaderKey(keys, header, "hydraulicOilFilter", attached)
        end
        if attached then
            for _, id in ipairs(manualPoints.implementKeys) do
                if ADS_ServicePoints.getInspectionPointOffset(header, id, true) ~= nil then
                    manualPoints.addHeaderKey(keys, header, id, true)
                end
            end
            manualPoints.addFindings(keys, header, true)
        end
    end
    manualPoints.addFindings(keys, target, false)
    return keys
end

local function getManualPointKeys(target)
    if wrench.level ~= nil or wrench.repair then return wrench.getKeys(target) end
    local owner = manualPoints.getOwner(target, "implementJointLubrication")
    local attachment = (ADS_Maintenance ~= nil and ADS_Maintenance.getWorkshopHeader ~= nil and ADS_Maintenance.getWorkshopHeader(target))
        or (owner ~= target and owner or nil)
    if target == findingVehicle and attachment == manualPoints.keyAttachment
        and g_time < nextFindingRefresh then return currentManualKeys end
    findingVehicle, nextFindingRefresh = target, g_time + FINDING_REFRESH_MS
    manualPoints.keyAttachment = attachment
    currentManualKeys = manualPoints.buildKeys(target)
    return currentManualKeys
end

-- Whether the machine has this manual point (the same applicability as its marker).
function manualPoints.has(target, key)
    local point = points[key]
    if key == "inspection" or point == nil then return false end
    target = manualPoints.getOwner(target, key)
    if target == nil then return false end
    key = point.physicalKey or key
    if point.finding then return true end
    if point.zone then return ADS_ServicePoints.getInspectionZoneOffset(target, point.zoneId) ~= nil end
    if point.wrenchFilter then return ADS_ServicePoints.getFilterOffset(target, key) ~= nil end
    if point.inspectionPoint then return ADS_ServicePoints.getInspectionPointOffset(target, key) ~= nil end
    return ADS_ServicePoints.getInspectionFluidOffset(target, key) ~= nil
end

-- One reading for a timed look and for the automatic reveal: the inspection window's
-- wording and colours; only fluids carry a dipstick.
function manualPoints.read(target, point, result)
    local owner = manualPoints.getOwner(target, point.key)
    result.inspectionAttachment = owner ~= target and owner or nil
    result.conditionKey, result.conditionColor, result.level, result.barMode, result.details = nil, nil, nil, nil, nil
    if owner == nil then return end
    if point.finding then
        result.conditionKey, result.conditionColor = ADS_InspectionDialog.getFindingCondition(owner, point.componentId)
    else
        local key = point.physicalKey or point.key
        result.conditionKey, result.conditionColor, result.level, result.barMode =
            ADS_InspectionDialog.getInspectionPointCondition(owner, key, point.wrenchFilter == true)
        result.details = ADS_InspectionDialog.getInspectionPointDetails(owner, key)
    end
    if result.inspectionAttachment ~= nil then
        local badge = ADS_Utils.getVehicleNameBadge(owner)
        if badge ~= nil then
            result.details = result.details or {badges = {}}
            table.insert(result.details.badges, 1, badge)
        end
    end
end

function manualPoints.isRed(color)
    local critical = ADS_ConsumableTooltip and ADS_ConsumableTooltip.COLORS and ADS_ConsumableTooltip.COLORS.CRITICAL
    return color ~= nil and critical ~= nil and color[1] == critical[1]
        and color[2] == critical[2] and color[3] == critical[3]
end

function manualPoints.overfilled(point)
    return point.barMode == "dipstick" and point.level ~= nil and point.level > ADS_ServicePoints.DIPSTICK_MAX_LEVEL
end

-- Use the same reading the card shows. An uninspected symptom is not a diagnosis.
function manualPoints.isProblem(point)
    if point.zone then return wrench.level ~= nil and point.zoneProblem end
    return point.inspectedAt ~= nil and point.conditionKey ~= nil
        and (manualPoints.isRed(point.conditionColor) or manualPoints.overfilled(point))
end

-- Equal readings: numbers within a dipstick-invisible margin, tables field by field.
function manualPoints.same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) == "number" then return math.abs(a - b) <= 0.001 end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not manualPoints.same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

-- A point with a result that would read the same now: nothing new to look at.
-- Checked on a click and in the focused point's periodic block check, never per frame.
manualPoints.reading = {}
function manualPoints.isUnchanged(target, point, result)
    result = result or point
    if result == nil or result.conditionKey == nil then return false end
    local now = manualPoints.reading
    manualPoints.read(target, point, now)
    return now.inspectionAttachment == result.inspectionAttachment
        and now.conditionKey == result.conditionKey and now.barMode == result.barMode
        and manualPoints.same(now.level, result.level) and manualPoints.same(now.details, result.details)
end

-- Every manual point that can hold a result: the fixed ones and every finding point made so far.
local function forEachManualPoint(callback)
    for _, key in ipairs(manualPointKeys) do
        if key ~= "inspection" then callback(key, points[key]) end
    end
    for _, key in ipairs(manualPoints.implementKeys) do callback(key, points[key]) end
    for _, key in ipairs(ADS_Consumables.FIELD_FILTER_KEYS or {}) do
        if points[key] ~= nil and points[key].wrenchFilter then callback(key, points[key]) end
    end
    if ADS_ServicePoints.HEADER_FLUID_KEYS ~= nil then callback("gearOil", points.gearOil) end
    if not points.hydraulicOilFilter.wrenchFilter then callback("hydraulicOilFilter", points.hydraulicOilFilter) end
    for key, point in pairs(points) do
        if point.finding or point.headerPoint then callback(key, point) end
    end
end

-- An open wheel can retain focus even after its marker leaves the active list.
function wrench.clearLoader()
    if wrench.loader == nil then return end
    for _, key in ipairs(wrench.keys) do
        local point = points[key]
        if point.loaderZone then
            point.visible, point.withinReach, point.greaseVehicle, point.flashAt = false, false, nil, nil
            if wrench.zonePoint == point then wrench.zonePoint = nil end
            if wrench.scan ~= nil and wrench.scan.point == point then wrench.scan = nil end
            if wrench.reveal ~= nil and wrench.reveal.point == point then wrench.reveal = nil end
        end
    end
    wrench.loader, wrench.autoLoaderBlock = nil, nil
end

-- Keep a separate key even if the carrier has work equipment of its own.
function wrench.addZones(keys, owner, attached)
    for _, zone in ipairs(ADS_Maintenance.getInspectionZones(owner)) do
        local key = (attached and "loaderZone:" or "zone:") .. zone.id
        local point = points[key]
        if point == nil then
            point = {key = key, zone = true, zoneId = zone.id, loaderZone = attached,
                title = zone.definition.label or "ads_inspection_zone_" .. zone.id,
                icon = M.getZoneIconPath(zone), nextProbe = 0, nextBlockCheck = 0, sections = {}}
            points[key] = point
        end
        if (not attached and wrench.keysVehicle ~= owner) or (attached and wrench.loader ~= owner) then
            point.zoneProblem, point.flashAt = nil, nil
        end
        point.components = zone.components
        keys[#keys + 1] = key
    end
end

-- The wrench mode keys: the fixed manual points and one point per zone of the vehicle
-- (visual findings belong to bare hands; the zones show the component faults).
function wrench.getKeys(target)
    local repair = wrench.repair == true
    local loader = not repair and target.spec_AdvancedDamageSystem ~= nil
        and ADS_Maintenance.getWorkshopFrontLoader ~= nil and ADS_Maintenance.getWorkshopFrontLoader(target) or nil
    if target == wrench.keysVehicle and repair == wrench.keysRepair and loader == wrench.loader
        and g_time < (wrench.nextKeys or 0) then
        return wrench.keys
    end
    local keys = {}
    -- Repair mode shows the zones only, with the centre marker ("inspection") as the way back.
    local implement = target.spec_AdvancedDamageSystemImplement ~= nil
    local pointKeys = repair and {"inspection"} or (implement and manualPoints.buildKeys(target) or manualPointKeys)
    for _, key in ipairs(pointKeys) do keys[#keys + 1] = key end
    -- The field filters: the wrench opens them. The point object is shared with the filter
    -- pliers (filter = true), whose mode reads its own fields.
    for _, key in ipairs(not repair and not implement and ADS_Consumables.FIELD_FILTER_KEYS or {}) do
        local point = points[key]
        if point == nil then
            point = {key = key, filter = true, nextProbe = 0, nextBlockCheck = 0}
            points[key] = point
        end
        point.wrenchFilter, point.inspectionPoint = true, true
        point.title = ADS_Consumables.getFieldFilterNameKey(key, target)
        keys[#keys + 1] = key
    end
    -- Detachable booms only expose inspection here. Repairs stay in the workshop.
    if not (repair and implement and ADS_ImplementState.isTractorFrontLoader(target)) then
        wrench.addZones(keys, target, false)
    end
    if loader ~= nil then wrench.addZones(keys, loader, true) end
    if loader ~= wrench.loader then
        wrench.clearLoader()
        wrench.loader, wrench.reportAt = loader, 0
    end
    if target ~= wrench.keysVehicle or repair ~= wrench.keysRepair then wrench.reportAt = 0 end
    wrench.keys, wrench.keysVehicle, wrench.keysRepair, wrench.nextKeys = keys, target, repair,
        g_time + FINDING_REFRESH_MS
    return keys
end

local function clearFluidInspections()
    fluidInspection = nil
    findingVehicle = nil
    if wrench.stopAutoScan ~= nil then wrench.stopAutoScan() end
    wrench.keysVehicle, wrench.scan, wrench.zonePoint, wrench.section = nil, nil, nil, nil
    wrench.partsSnapshot = nil
    wrench.clearLoader()
    forEachManualPoint(function(_, point)
        point.inspectedAt, point.conditionKey, point.conditionColor = nil, nil, nil
        point.level, point.barMode, point.details = nil, nil, nil
        point.inspectionAttachment = nil
        point.flashAt = nil
    end)
end

-- Manual results follow the pre-shift inspection cache rules (ADS_Config.CONSUMABLES):
-- kept per vehicle on this client until PRESHIFT_INSPECTION_CACHE_TIMEOUT of mission
-- time or an engine start; a cached point is shown at once and cannot be looked at
-- again until its state changes. Off when PRESHIFT_INSPECTION_CACHE_ENABLED is off.
local manualCache = setmetatable({}, {__mode = "k"})

function M.invalidateFluidInspection(target, key)
    local entry = target ~= nil and manualCache[target] or nil
    if entry ~= nil and key ~= nil then entry.results[key] = nil end
end

local function getCacheTime()
    if g_currentMission ~= nil and tonumber(g_currentMission.time) ~= nil then
        return math.max(tonumber(g_currentMission.time) or 0, 0)
    end
    return math.max(tonumber(g_time) or 0, 0)
end

local function getManualCache(target, create)
    if target == nil or ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED == false then return nil end
    local entry = manualCache[target]
    local now = getCacheTime()
    if entry ~= nil and ((target.getIsMotorStarted ~= nil and target:getIsMotorStarted())
        or now > entry.validUntil) then
        manualCache[target], entry = nil, nil
    end
    if entry == nil and create then
        entry = {results = {}, validUntil = now}
        manualCache[target] = entry
    end
    return entry
end

-- Wrench zones follow the same engine-start rule as the pre-shift cache: after an
-- engine start, components read before it can be scanned again even while their data
-- is still current. Client-side and per vehicle, like the cache.
wrench.restarted = setmetatable({}, {__mode = "k"})
wrench.restartBaseline = setmetatable({}, {__mode = "k"})

-- Runs on the specialization timer (100 ms), not per frame.
function M.updatePreShiftInspectionCache(target)
    if manualCache[target] ~= nil then
        getManualCache(target, false)
    end
    if target.getIsMotorStarted ~= nil and target:getIsMotorStarted() then
        wrench.restarted[target] = true
    end
end

local function getPointSharedSource(target, key)
    local owner = manualPoints.getOwner(target, key)
    return owner ~= nil and ADS_Maintenance ~= nil and ADS_Maintenance.getRecordedPointSource ~= nil
        and ADS_Maintenance.getRecordedPointSource(owner, points[key].physicalKey or key) or nil
end

local function storeManualResult(target, point)
    local entry = getManualCache(target, true)
    if entry == nil then return end
    entry.results[point.key] = {conditionKey = point.conditionKey, conditionColor = point.conditionColor,
        level = point.level, barMode = point.barMode, details = point.details,
        inspectionAttachment = point.inspectionAttachment,
        sharedSource = getPointSharedSource(target, point.key)}
    entry.validUntil = getCacheTime()
        + math.max(tonumber(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_TIMEOUT) or 0, 0)
end

-- Shows the cached results on the points; drops them once the cache has lapsed.
local function applyManualCache(target)
    -- Cache off: results live until manual mode is left, as before.
    if ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED == false then return end
    local entry = getManualCache(target, false)
    forEachManualPoint(function(key, point)
        if point ~= fluidInspection then
            local result = entry ~= nil and entry.results[key] or nil
            if result ~= nil and (key == "implementJointLubrication" or point.headerPoint) then
                local owner = manualPoints.getOwner(target, key)
                if owner == nil or result.inspectionAttachment ~= (owner ~= target and owner or nil) then
                    entry.results[key], result = nil, nil
                end
            end
            if result ~= nil then
                local source = getPointSharedSource(target, key)
                local previous = result.sharedSource
                if source ~= nil and source.kind == "work"
                    and (previous == nil or previous.time ~= source.time or previous.operatingHours ~= source.operatingHours
                        or previous.entryId ~= source.entryId) then
                    entry.results[key], result = nil, nil
                end
            end
            if result ~= nil then
                point.conditionKey, point.conditionColor = result.conditionKey, result.conditionColor
                point.level, point.barMode, point.details = result.level, result.barMode, result.details
                point.inspectionAttachment = result.inspectionAttachment
                point.inspectedAt = point.inspectedAt or -math.huge
                -- A result revealed a moment ago flashes as if just read; one restored later does not.
                if result.revealedAt ~= nil then
                    if g_time - result.revealedAt < wrench.POINT_FLASH_RECENT_MS then point.flashAt = g_time end
                    result.revealedAt = nil
                end
            elseif point.inspectedAt ~= nil then
                point.inspectedAt, point.conditionKey, point.conditionColor = nil, nil, nil
                point.level, point.barMode, point.details = nil, nil, nil
                point.inspectionAttachment = nil
            end
        end
    end)
end

-- A completed automatic inspection reveals every manual point the machine has.
-- Runs once per completed inspection, never per frame.
function M.revealManualPoints(target)
    if target == nil or target.isDeleted then return end
    local implement = target.spec_AdvancedDamageSystemImplement ~= nil
    if not implement and ADS_PreShiftInspectionEvent ~= nil then ADS_PreShiftInspectionEvent.send(target, "") end

    local entry = getManualCache(target, true)
    if entry == nil and not implement then return end

    local keys = manualPoints.buildKeys(target)
    local inspected = false
    for _, key in ipairs(keys) do
        local point = points[key]
        local cached = entry ~= nil and entry.results[key] or nil
        if manualPoints.has(target, key)
            and (not implement or cached == nil or not manualPoints.isUnchanged(target, point, cached)) then
            inspected = true
            if entry ~= nil then
                local result = {key = key}
                manualPoints.read(target, point, result)
                storeManualResult(target, result)
                entry.results[key].revealedAt = g_time
            end
        end
    end
    if implement and (inspected or #keys == 1) then manualPoints.finishImplementInspection(target) end
    -- An open manual mode on this machine shows the results on its next look.
    if target == manualInspectionVehicle then nextLook = nil end
end

function manualPoints.finishImplementInspection(target)
    if ADS_PreShiftInspectionEvent ~= nil and target.spec_AdvancedDamageSystemImplement ~= nil then
        ADS_PreShiftInspectionEvent.send(target, ADS_PreShiftInspectionEvent.IMPLEMENT_REPORT)
    end
end

function manualPoints.submitObservation(target, key)
    local owner = manualPoints.getOwner(target, key)
    if owner ~= nil and ADS_PreShiftInspectionEvent ~= nil then
        ADS_PreShiftInspectionEvent.send(owner, points[key].physicalKey or key)
    end
end

function manualPoints.hasPending(target, keys, separateLoader)
    local loaderPoint
    for _, key in ipairs(keys) do
        local point = points[key]
        if point ~= nil then
            if point.zone then
                if point.pending ~= false then
                    if not separateLoader or not point.loaderZone then return true end
                    -- Keep a usable marker if the loader has more than one pending zone.
                    if loaderPoint == nil or point.offset ~= nil then loaderPoint = point end
                end
            elseif manualPoints.has(target, key) and not manualPoints.isUnchanged(target, point) then
                return true
            end
        end
    end
    return loaderPoint ~= nil, loaderPoint
end

-- Count points for the timed inspection when the markers are hidden.
function M.getRemainingPreShiftPointCount(target)
    local entry = getManualCache(target, false)
    local count = 0
    for _, key in ipairs(manualPoints.buildKeys(target)) do
        if manualPoints.has(target, key) and (entry == nil or entry.results[key] == nil
            or not manualPoints.isUnchanged(target, points[key], entry.results[key])) then
            count = count + 1
        end
    end
    return count
end

local inspectionOptions = {
    -- Pre-shift inspection: opens manual point inspection (with Auto-inspect and View report).
    {label = "ads_inspection_preshift", icon = WHEEL_ICON_DIRECTORY .. "manualInspection.dds"},
    {label = "ads_vehicle_toolbox", caseTile = 0, action = "toolBox"},
    {label = "ads_inspection_call_mobile_service", icon = WHEEL_ICON_DIRECTORY .. "mobileService.dds", action = "mobileService"},
    {label = "ads_ingame_menu_header_vehicle", icon = "images/icons/service/radial/vehicle.dds", action = "vehicleInfo"},
    {label = "ads_parts_button", icon = wrench.PARTS_ICON, action = "parts"},
    -- The self-service window opens by holding R with the impact wrench, not from this wheel.
    {label = "ads_service_points_dismantle_parts", icon = WHEEL_ICON_DIRECTORY .. "removeAirFilterBattery.dds", action = "dismantle"}
}
local inspectionOptionsWithoutBox = {inspectionOptions[1],
    inspectionOptions[3], inspectionOptions[4], inspectionOptions[5], inspectionOptions[6]}
local inspectionOptionsForSale = {inspectionOptions[1], inspectionOptions[3]}
-- Machines with service air add "take the blow gun" next to the tool box: it takes the shop
-- blow gun out of this machine's tool box and connects it at the air outlet.
airGun.takeOption = {label = "ads_air_gun_take", icon = WHEEL_ICON_DIRECTORY .. "airBlower.dds", action = "takeAirGun"}
airGun.inspectionOptions = {inspectionOptions[1], inspectionOptions[2], airGun.takeOption,
    inspectionOptions[3], inspectionOptions[4], inspectionOptions[5], inspectionOptions[6]}
-- hasServiceAir resolves the catalog; the wheel asks every frame, so keep the answer briefly.
function airGun.hasServiceAir(target)
    if target == nil or ADS_VehicleProfile == nil or ADS_VehicleProfile.hasServiceAir == nil then return false end
    if airGun.serviceAirCache.vehicle ~= target or g_time >= (airGun.serviceAirCache.expiresAt or 0) then
        airGun.serviceAirCache.vehicle, airGun.serviceAirCache.value = target, ADS_VehicleProfile.hasServiceAir(target)
        airGun.serviceAirCache.expiresAt = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS * 5
    end
    return airGun.serviceAirCache.value
end

-- Own self-propelled vehicles add the tool box sector.
local function hasToolBox(target)
    local player = g_localPlayer
    return target ~= nil and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isEligible(target)
        and player ~= nil and player.farmId ~= nil and target:getOwnerFarmId() == player.farmId
        and not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(target))
end

-- The wrench wheel also offers the same pre-shift mode as the bare-hand wheel.
wrench.options = {
    {label = "ads_spec_inspection_visual", icon = "images/icons/inspection/inspection_quick_visual.dds",
        action = "zoneDepth", level = 1},
    {label = "ads_spec_inspection_standard", icon = "images/icons/inspection/inspection_standard.dds",
        action = "zoneDepth", level = 2},
    {label = "ads_spec_inspection_complete", icon = "images/icons/inspection/inspection_full_diagnostics.dds",
        action = "zoneDepth", level = 3},
    {label = "ads_ws_detail_repair", icon = WHEEL_ICON_DIRECTORY .. "zoneRepair.dds", action = "zoneRepair"},
    {label = "ads_wrench_overview", icon = WHEEL_ICON_DIRECTORY .. "workshopOverview.dds", action = "selfService"},
    inspectionOptions[1]
}

-- A component offers self-service work and the shop's qualities for that part.
-- The Parts button under the vehicle marker opens the regular parts order.
wrench.TIER_ICONS = {
    AFTERMARKET = WHEEL_ICON_DIRECTORY .. "partQualityAftermarket.dds",
    OEM = WHEEL_ICON_DIRECTORY .. "partQualityOEM.dds",
    PREMIUM = WHEEL_ICON_DIRECTORY .. "partQualityPremium.dds",
    USED = wrench.PARTS_ICON
}
wrench.BADGE_NEW_COLOR = {0.18, 0.48, 0.22, 1}
wrench.BADGE_USED_COLOR = {0.70, 0.42, 0.08, 1}
wrench.REPAIR_BACK = {label = BACK_LABEL, icon = "images/icons/workshop/vehicle_setup_undo.dds", back = true}
wrench.TIER_TAG_KEYS = {
    PREMIUM = "ads_wrench_tag_premium", OEM = "ads_wrench_tag_oem", AFTERMARKET = "ads_wrench_tag_aftermarket"
}
-- Keep the three bottom controls in place even on a partial last page.
wrench.INSTALL_SLOTS = {{1}, {1, 2}, {1, 2, 8}, {1, 2, 3, 8}, {1, 2, 3, 7, 8}}
wrench.EMPTY_SLOT = {disabled = true}
wrench.REPAIR_OPTIONS = {
    {label = "ads_ws_detail_repair", icon = WHEEL_ICON_DIRECTORY .. "zoneRepair.dds", type = "REPAIR_COMPONENT"},
    {label = "ads_wrench_dismantle", icon = WHEEL_ICON_DIRECTORY .. "removeComponent.dds",
        type = "DISMANTLE_COMPONENT"},
    {label = "ads_wrench_buy_component", icon = WHEEL_ICON_DIRECTORY .. "buyPart.dds", buy = true},
    wrench.REPAIR_BACK
}
wrench.DISMANTLED_OPTIONS = {
    {label = "ads_wrench_install_part", icon = WHEEL_ICON_DIRECTORY .. "installComponent.dds",
        type = "INSTALL_COMPONENT", install = true},
    {label = "ads_wrench_buy_component", icon = WHEEL_ICON_DIRECTORY .. "buyPart.dds", buy = true},
    wrench.REPAIR_BACK
}
-- The options are checked again on this interval while the menu is open (parts nearby, money).
wrench.REPAIR_CHECK_MS = 1000

-- A machine with an installed battery adds its terminals to the wheel.
-- No new locals here: this chunk is at Lua's limit of 200 locals.
M.batteryDisconnectOption = {
    label = "ads_battery_terminals_disconnect",
    icon = WHEEL_ICON_DIRECTORY .. "batteryTerminalsConnect.dds",
    action = "batteryTerminals",
    disconnected = true
}
M.batteryConnectOption = {
    label = "ads_battery_terminals_connect",
    icon = WHEEL_ICON_DIRECTORY .. "batteryTerminalsDisconnect.dds",
    action = "batteryTerminals",
    disconnected = false
}

M.evacuationOption = {label = "ads_ws_evacuation", icon = WHEEL_ICON_DIRECTORY .. "evacuation.dds",
    action = "evacuation"}
M.implementInspectionOptions = {
    inspectionOptions[1],
    M.evacuationOption,
    inspectionOptions[5],
    inspectionOptions[4],
    inspectionOptions[3]
}
M.extraInspectionOptions = {}
function M.getAttachedDrainHoseHeader(target)
    if ADS_Headers ~= nil and ADS_Headers.getAttachedHeader ~= nil then
        return ADS_Headers.getAttachedHeader(target)
    end
end

function M.getDrainHoseTarget(target)
    local owner = M.drainHoseMode
    if owner and not owner.isDeleted and not owner.isDeleting
        and (owner == target or M.getAttachedDrainHoseHeader(target) == owner) then
        return owner
    end
end

function M.getBatteryTerminalOption(target)
    if ADS_Electrical == nil or not ADS_Electrical.hasBatteryTerminals(target) then return nil end
    return ADS_Electrical.areBatteryTerminalsDisconnected(target) and M.batteryConnectOption or M.batteryDisconnectOption
end

function M.getVehicleInspectionOptions(options)
    local implement = vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil
    local hoses = ADS_DrainHose ~= nil and (not implement or M.isMowerServiceTarget(vehicle)
        or (ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil))
        and ADS_DrainHose.hasHoses(vehicle)
    local attached = ADS_DrainHose ~= nil and not implement and M.getAttachedDrainHoseHeader(vehicle) or nil
    local headerHoses = attached ~= nil and ADS_DrainHose.hasHoses(attached)
    local farmId = g_currentMission ~= nil and g_currentMission.getFarmId ~= nil and g_currentMission:getFarmId() or nil
    local evacuation = ADS_Evacuation ~= nil and vehicle ~= nil and not implement and ADS_Evacuation.canOffer(vehicle, farmId)
    local terminals = not implement and M.getBatteryTerminalOption(vehicle) or nil
    local variant = (hoses and 1 or 0) + (evacuation and 2 or 0) + (headerHoses and 4 or 0)
        + (terminals ~= nil and (terminals.disconnected and 8 or 16) or 0)
    if variant == 0 then return options end
    local variants = M.extraInspectionOptions[options]
    if variants == nil then
        variants = {}
        M.extraInspectionOptions[options] = variants
    end
    if variants[variant] == nil then
        local list = {}
        for _, option in ipairs(options) do list[#list + 1] = option end
        if terminals ~= nil then list[#list + 1] = terminals end
        if hoses then
            list[#list + 1] = {label = "ads_drain_hoses", icon = WHEEL_ICON_DIRECTORY .. "oilDrainHose.dds",
                action = "drainHoses"}
        end
        if headerHoses then
            list[#list + 1] = {label = "ads_vs_header_drain_hoses", icon = WHEEL_ICON_DIRECTORY .. "oilDrainHose.dds",
                action = "headerDrainHoses"}
        end
        if evacuation then list[#list + 1] = M.evacuationOption end
        variants[variant] = list
    end
    return variants[variant]
end

local function getInspectionOptions()
    if wrench.tool ~= nil then return wrench.options end
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return inspectionOptionsForSale end
    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return M.getVehicleInspectionOptions(M.implementInspectionOptions)
    end
    if not hasToolBox(vehicle) then return M.getVehicleInspectionOptions(inspectionOptionsWithoutBox) end
    return M.getVehicleInspectionOptions(airGun.hasServiceAir(vehicle) and airGun.inspectionOptions or inspectionOptions)
end

-- Taking the blow gun: it must lie in this machine's tool box, which must be open to the player.
function airGun.getTakeBlockKey(target, player)
    if ADS_VehicleToolBox.findItemSlot(target, ADS_Canisters.isAirGunItem) == nil then
        return "ads_air_gun_not_in_toolbox"
    end
    local block = ADS_VehicleToolBox.getAccessBlock(target, player, 0)
    if block ~= nil then return ADS_VehicleToolBox.getFeedbackTextKey(block) end
    return nil
end
-- Shift+R marker mode: read from this player's HUD preferences on first use, written on every toggle.
local handsEnabled

local function isHandsEnabled()
    if handsEnabled == nil then
        handsEnabled = ADS_Config.HUD ~= nil and ADS_Config.HUD.SHOW_SERVICE_POINTS == true
    end
    return handsEnabled
end
local background, outline, backIcon, mainRing
local probe = {}

local function getSolidMask()
    return CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TERRAIN
        + CollisionFlag.TREE + CollisionFlag.VEHICLE
end

local function getLookObject(player, distance)
    local x, y, z, dx, dy, dz = player:getLookRay()
    if x == nil then return nil end
    local node = RaycastUtil.raycastClosest(x, y, z, dx, dy, dz, distance, getSolidMask())
    while node ~= nil and node ~= 0 do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then return object end
        node = getParent(node)
    end
end

function probe:hit(actor)
    if self.vehicle == nil then
        self.blocked = true
        return false
    end
    local node = actor
    while node ~= nil and node ~= 0 do
        local object = g_currentMission:getNodeObject(node)
        local tractor = self.tractor
        if node == self.vehicle.rootNode or object == self.vehicle
            or (tractor ~= nil and (node == tractor.rootNode or object == tractor)) then
            return true
        end
        if self.vehicle.components ~= nil then
            for _, component in ipairs(self.vehicle.components) do
                if node == component.node then return true end
            end
        end
        node = getParent(node)
    end
    self.blocked = true
    return false
end

local function isOccluded(vehicle, cx, cy, cz, x, y, z, exterior, mask, tractor, onBodyPanel)
    local dx, dy, dz = x - cx, y - cy, z - cz
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.01 then return false end
    probe.vehicle, probe.tractor, probe.blocked = not exterior and vehicle or nil, tractor, false
    -- A panel marker is slightly inset. Stop just before the point so the
    -- supporting panel does not hide it, while tyres and other panels still can.
    local rayLength = onBodyPanel and math.max(0, length - 0.06) or length
    raycastAll(cx, cy, cz, dx / length, dy / length, dz / length, rayLength, "hit", probe, mask or getSolidMask(), false, true)
    probe.vehicle, probe.tractor = nil, nil
    return probe.blocked
end

local pointLook = {service = {}, store = {}, holder = {}, filler = {}, layout = {}}

-- Only an automatic marker on a confirmed panel is hidden by its own machine.
-- A saved position can sit inside the body and must stay visible there.
function pointLook.isHiddenByBody(offset)
    return offset.onBodyPanel == true and not offset.edited
end

function pointLook.project(camera, x, y, z)
    if camera ~= nil then
        local _, _, depth = worldToLocal(camera, x, y, z)
        if depth >= -getNearClip(camera) then return end
    end
    local sx, sy, screenDepth = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1
        and (screenDepth == nil or (screenDepth >= 0 and screenDepth <= 1)) then
        return sx, sy, screenDepth
    end
end

function pointLook.markerAim(target, camera, x, y, z, bestAim, exterior, tractor, onBodyPanel)
    local sx, sy = pointLook.project(camera, x, y, z)
    if sx == nil then return end
    local aim = ((0.5 - sx) * g_screenAspectRatio)^2 + (0.5 - sy)^2
    if aim >= bestAim then return end
    local cx, cy, cz = getWorldTranslation(camera)
    if not isOccluded(target, cx, cy, cz, x, y, z, exterior, nil, tractor, onBodyPanel) then return aim end
end

function pointLook.bodyDistance(target, px, py, pz)
    if target == nil or target.isDeleted or target.isDeleting or target.rootNode == 0 then return math.huge end
    return ADS_Utils.getDistanceToVehicleBounds(target, px, py, pz) or math.huge
end

function pointLook.isNearby(target, px, py, pz, range)
    return pointLook.bodyDistance(target, px, py, pz) <= range
end

-- A body hit wins. Markers can acquire a target through a gap, and a nearby
-- current target remains selected while the player turns toward its points.
function pointLook.select(look, player, camera, canUse, getAim, aimRadius, keepDistance, lookDistance, getGroup)
    local config = ADS_Config.SERVICE_POINTS
    local px, py, pz = getWorldTranslation(player.rootNode)
    local direct = getLookObject(player, lookDistance or config.DISPLAY_DISTANCE)
    if direct ~= nil and not direct.isDeleted and not direct.isDeleting and direct.rootNode ~= nil and direct.rootNode ~= 0
        and (lookDistance == nil or pointLook.isNearby(direct, px, py, pz, config.DISPLAY_DISTANCE))
        and canUse(direct, player) then
        if getGroup ~= nil then direct = getGroup(direct, player) end
        look.target = direct
        return direct
    end

    local current = look.target
    if current ~= nil and getGroup ~= nil then current = getGroup(current, player) end
    if not pointLook.isNearby(current, px, py, pz, keepDistance or config.DISPLAY_DISTANCE)
        or not canUse(current, player) then
        current = nil
    end
    if g_time < (look.nextNearby or 0) then
        look.target = current
        return current
    end
    look.nextNearby = g_time + config.NEARBY_LOOK_INTERVAL_MS
    local best, bestAim = current, aimRadius^2
    if current ~= nil then bestAim = getAim(current, player, camera, bestAim) or bestAim end
    local vehicleSystem = g_currentMission.vehicleSystem
    local nearbyFilter = look.nearbyFilter
    for _, candidate in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if getGroup ~= nil then candidate = getGroup(candidate, player) end
        if candidate ~= current and (nearbyFilter == nil or nearbyFilter(candidate))
            and pointLook.isNearby(candidate, px, py, pz, config.DISPLAY_DISTANCE)
            and canUse(candidate, player) then
            local aim = getAim(candidate, player, camera, bestAim)
            if aim ~= nil then best, bestAim = candidate, aim end
        end
    end
    look.target = best
    return best
end

local function getAnchorPosition(target, offset, isInspection)
    local x, y, z = ADS_ServicePoints.getOffsetPosition(target, offset)
    -- Camera-relative presentation must follow slopes and crouching each frame.
    if isInspection then y = math.min(y, inspectionHeadY) end
    return x, y, z
end

local function canTarget(target, player)
    if M.heldDrainHose ~= nil then
        local spec = ADS_DrainHose.getSpec(M.heldDrainHose)
        return spec ~= nil and target == spec.vehicle and ADS_ServicePoints.canAccess(target, player)
    end
    if serviceTool == nil then
        if ADS_Headers ~= nil and ADS_Headers.getCombine(target) ~= nil then return false end
        if wrench.tool ~= nil and (target ~= manualInspectionVehicle or not manualPoints.isPreShiftMode()) then
            return ADS_ServicePoints.canInspect(target, player)
        end
        return ADS_ServicePoints.canOpenVehicleMenu(target, player)
    end
    if pourFluidKey ~= nil then
        return target ~= nil and (target.spec_AdvancedDamageSystem ~= nil or M.isMowerServiceTarget(target)
            or (ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil))
            and ADS_Workshop.canUseServiceTools(target, player)
    end
    return target ~= nil and (target.spec_AdvancedDamageSystem ~= nil or M.isMowerServiceTarget(target)
        or ((usingGrease or usingRatchet or airGun.using) and target.spec_AdvancedDamageSystemImplement ~= nil)
        or (ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil))
        and ADS_ServicePoints.canAccess(target, player)
end

function pointLook.getGreaseGroup(target, player)
    if ADS_ImplementState == nil or ADS_ImplementState.getAttachedFrontLoader == nil
        or ADS_ImplementState.isTractorFrontLoader == nil or not ADS_ImplementState.isTractorFrontLoader(target)
        or target.getAttacherVehicle == nil then
        return target
    end
    local tractor = target:getAttacherVehicle()
    if tractor ~= nil and ADS_ImplementState.getAttachedFrontLoader(tractor) == target
        and canTarget(tractor, player) and canTarget(target, player) then
        return tractor
    end
    return target
end

local function getPointOffset(target, key, player)
    if M.heldDrainHose ~= nil then
        local spec = ADS_DrainHose.getSpec(M.heldDrainHose)
        if spec ~= nil and target == spec.vehicle and key == spec.key then
            return ADS_DrainHose.getOffset(target, key)
        end
        return nil
    end
    if serviceTool == nil then
        if key == "inspection" then return ADS_ServicePoints.getInspectionOffset(target) end
        if M.drainHoseMode then
            local owner = M.getDrainHoseTarget(target)
            if owner == nil then return nil end
            local marker, reach = ADS_DrainHose.getOffset(owner, key)
            return marker, reach, owner ~= target and owner or nil
        end
        local point = points[key]
        if point.headerPoint then
            local header = manualPoints.getOwner(target, key)
            if header == nil then return nil end
            local marker, reach
            if point.finding then
                marker, reach = ADS_ServicePoints.getFindingOffset(header, point.componentId)
            elseif point.inspectionPoint then
                marker, reach = ADS_ServicePoints.getInspectionPointOffset(header, point.physicalKey, true)
            else
                marker, reach = ADS_ServicePoints.getInspectionFluidOffset(header, point.physicalKey, true)
            end
            return marker, reach, header
        end
        -- Wrench filters are inspection points too, placed where the filter pliers work.
        if points[key].wrenchFilter then
            return ADS_ServicePoints.getFilterInteractionOffset(target, key)
        end
        if points[key].inspectionPoint then
            local owner = manualPoints.getOwner(target, key)
            if owner == nil then return nil end
            local marker, reach = ADS_ServicePoints.getInspectionPointOffset(owner, key, not dismantleMode)
            return marker, reach, owner ~= target and owner or nil
        end
        if points[key].finding then return ADS_ServicePoints.getFindingOffset(target, points[key].componentId) end
        if points[key].zone then
            local owner = manualPoints.getOwner(target, key)
            if owner == nil then return nil end
            local marker, reach = ADS_ServicePoints.getInspectionZoneOffset(owner, points[key].zoneId)
            return marker, reach, owner ~= target and owner or nil
        end
        return ADS_ServicePoints.getInspectionFluidOffset(target, key, true)
    end
    if usingPart then return ADS_Canisters.getInstallPointOffset(target, key, serviceTool) end
    if usingGrease then
        local oiler = adsHandTools.isLeverOiler ~= nil and adsHandTools.isLeverOiler(serviceTool)
        if (key == "implementChainLubrication") ~= oiler then return nil end
        local owner = target
        if key == "implementJointLubrication" and not M.isMowerServiceTarget(target)
            and ADS_ImplementState ~= nil and ADS_ImplementState.getAttachedFrontLoader ~= nil then
            local loader = ADS_ImplementState.getAttachedFrontLoader(target)
            if loader ~= nil and canTarget(loader, player) then owner = loader end
        end
        local marker, reach = ADS_ServicePoints.getLubricationPointOffset(owner, key)
        if marker ~= nil then return marker, reach, owner end
        return nil
    end
    if airGun.using then
        return ADS_ServicePoints.getAirSupplyOffset(target)
    end
    if usingRatchet then
        if key == ADS_ServicePoints.IMPLEMENT_FASTENERS_KEY then
            return ADS_ServicePoints.getImplementFastenersOffset(target)
        end
        if ADS_DrainHose ~= nil and ADS_DrainHose.hasHose(target, key) then return nil end
        return ADS_ServicePoints.getDrainInteractionOffset(target, key)
    end
    if pourFluidKey ~= nil then
        local serviceKey = key
        if ADS_Consumables.getFluidServiceKey ~= nil then serviceKey = ADS_Consumables.getFluidServiceKey(target, key) end
        if serviceKey ~= nil then return ADS_ServicePoints.getInspectionFluidOffset(target, serviceKey) end
        return nil
    end
    local marker, reach = ADS_FieldFilters.getPointOffset(target, key, serviceTool)
    -- Pliers also show a removed filter, as an empty slot; its block key keeps it from being worked.
    if marker == nil and ADS_FieldFilters.isRemovalTool(serviceTool)
        and not ADS_Consumables.isConsumableInstalled(target, key) then
        return ADS_ServicePoints.getFilterInteractionOffset(target, key)
    end
    return marker, reach
end

function wrench.getRepairModeBlock(target)
    if ADS_Maintenance.isServiceTargetRunning(target) then
        return "ads_part_install_engine_running"
    end
end

local function getPointBlockKey(target, player, key)
    if M.heldDrainHose ~= nil then return ADS_DrainHose.getReturnBlockKey(M.heldDrainHose, player) end
    if M.drainHoseMode and key ~= "inspection" then
        local owner = M.getDrainHoseTarget(target)
        if owner == nil then return "ads_service_point_unavailable" end
        return ADS_DrainHose.getTakeBlockKey(owner, player, key)
    end
    if serviceTool == nil then
        if dismantleMode and key ~= "inspection" then
            return ADS_ConsumablePack.getDismantlePointBlockKey(player, target, key)
        end
        if manualPoints.isFastenerAction(key) then
            return ADS_ServicePoints.getFastenersBlockKey(target, player, wrench.tool)
        end
        if not canTarget(target, player) then return "ads_service_point_unavailable" end
        if points[key].headerPoint then
            local owner = manualPoints.getOwner(target, key)
            if owner == nil or not ADS_ServicePoints.canInspect(owner, player) then return "ads_service_point_unavailable" end
        end
        local option = key == "inspection" and getInspectionOptions()[inspectionWheel.choice] or nil
        if option ~= nil and option.disabled then return "ads_own_setting_not_implemented" end
        if option ~= nil and option.action == "takeAirGun" then return airGun.getTakeBlockKey(target, player) end
        if option ~= nil and option.action == "batteryTerminals" then
            return ADS_Electrical.getBatteryTerminalsBlockKey(target, player)
        end
        if option ~= nil and option.action == "zoneDepth" then return wrench.getDepthBlock(target, option.level) end
        if option ~= nil and option.action == "zoneRepair" then return wrench.getRepairModeBlock(target) end
        if option ~= nil and option.action == "headerDrainHoses" then
            local header = M.getAttachedDrainHoseHeader(target)
            if header == nil or not ADS_ServicePoints.canAccess(header, player) then return "ads_service_point_unavailable" end
        end
        if option == inspectionOptions[1] then return wrench.getPreShiftBlock(target, player) end
        -- Opening a container or service dialog does not perform an inspection.
        if option ~= nil and option.action ~= nil then return end
        if (target.getIsMotorStarted ~= nil and target:getIsMotorStarted())
            or (ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil
                and ADS_Maintenance.isServiceTargetRunning(target)) then
            return "ads_field_inspection_engine_must_be_stopped"
        end
        if target.getCurrentStatus ~= nil and target:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
            return "ads_ws_work_status_active"
        end
        if points[key].zone then return wrench.getZoneBlock(target, points[key]) end
        if key ~= "inspection" and target == manualInspectionVehicle and manualPoints.isUnchanged(target, points[key]) then
            return "ads_inspection_point_unchanged"
        end
        return
    end
    -- Access and reach are the targeting rules; the server checks them again.
    if airGun.using then return nil end
    if usingRatchet then
        if key == ADS_ServicePoints.IMPLEMENT_FASTENERS_KEY then
            return ADS_ServicePoints.getFastenersBlockKey(target, player, serviceTool)
        end
        return ADS_ServicePoints.getDrainBlockKey(target, player, key)
    end
    if pourFluidKey ~= nil then return ADS_Canisters.getPourPointBlockKey(serviceTool, target, player) end
    if usingPart then return ADS_Canisters.getInstallPointBlockKey(target, player, key, serviceTool) end
    if usingGrease then
        local owner = points[key].greaseVehicle or target
        if key == "implementChainLubrication" and ADS_ImplementState.isChainDriveActive(owner) then
            return "ads_oiler_stop_drive"
        end
        -- Full of the gun's grease; a full point holding other grease still takes strokes.
        local _, _, tier = adsHandTools.getGunGrease(serviceTool)
        if not ADS_Consumables.canAcceptGrease(owner, getGreaseKeys(key), tier) then
            return GREASE_POINT_FULL
        end
        return
    end
    if points[key].partMissing then return "ads_ws_additional_not_installed" end
    return ADS_FieldFilters.getPointBlockKey(target, player, key, serviceTool)
end

local function getProgress()
    if fluidInspection ~= nil then
        return math.min((g_time - fluidInspection.startedAt) / math.max(fluidInspection.lookDuration or 1, 1), 1)
    end
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isFastenerTightening ~= nil
        and ADS_PlayerWorkshop.isFastenerTightening() then
        return ADS_PlayerWorkshop.getFastenerTightenProgress()
    end
    if serviceTool == nil then return ADS_PlayerInput.getInspectionProgress(vehicle) end
    if usingRatchet then return ADS_PlayerWorkshop.getDrainRatchetProgress() end
    if usingPart then return ADS_Canisters.getInstallProgress(serviceTool) end
    if usingGrease or airGun.using then return nil end
    return ADS_FieldFilters.getProgress()
end

function pointLook.getKeys(target)
    -- A different vehicle starts in the main mode; manual and repair points
    -- belong to the vehicle whose mode is open.
    if serviceTool == nil and M.heldDrainHose == nil and target ~= vehicle then
        return wrench.tool ~= nil and M.wrenchImplementHandKeys or ADS_ServicePoints.HAND_KEYS
    end
    return pointKeys
end

function pointLook.canUseService(target, player)
    if not canTarget(target, player) then return false end
    for _, key in ipairs(pointLook.getKeys(target)) do
        if getPointOffset(target, key, player) ~= nil then return true end
    end
    return false
end

local function getVisibleAnchorAim(target, player, camera, bestAim)
    local match
    for _, key in ipairs(pointLook.getKeys(target)) do
        local offset, _, greaseVehicle = getPointOffset(target, key, player)
        if offset ~= nil then
            local owner = greaseVehicle or target
            local x, y, z = getAnchorPosition(owner, offset, key == "inspection")
            local onPanel = pointLook.isHiddenByBody(offset)
            local aim = pointLook.markerAim(owner, camera, x, y, z, bestAim, onPanel,
                owner ~= target and target or nil, onPanel)
            if aim ~= nil then match, bestAim = aim, aim end
        end
    end
    return match
end

local function findTarget(player, camera, config)
    pointLook.service.target = vehicle
    local keepDistance = serviceTool == nil and vehicle == manualInspectionVehicle and config.MANUAL_KEEP_DISTANCE or nil
    return pointLook.select(pointLook.service, player, camera, pointLook.canUseService, getVisibleAnchorAim,
        config.VEHICLE_AIM_RADIUS, keepDistance, nil, usingGrease and pointLook.getGreaseGroup or nil)
end

local function updateLook(player, held, camera, config, pourKey)
    if serviceTool ~= held or pourFluidKey ~= pourKey then
        M.clear()
        serviceTool = held
        pourFluidKey = pourKey
        usingRatchet = ADS_ServicePoints.isDrainTool(held)
        usingPart = ADS_Canisters ~= nil and ADS_Canisters.isPartHandTool(held)
        usingGrease = adsHandTools ~= nil and adsHandTools.isGreaseGun ~= nil and adsHandTools.isGreaseGun(held)
        airGun.using = adsHandTools ~= nil and adsHandTools.isVehicleAirGun ~= nil and adsHandTools.isVehicleAirGun(held)
    end
    if nextLook ~= nil and g_time < nextLook then return end
    if held == nil then
        pointKeys = M.drainHoseMode and M.drainHoseKeys or dismantleMode and dismantlePointKeys
            or (manualInspectionVehicle ~= nil and getManualPointKeys(manualInspectionVehicle)
            or (wrench.tool ~= nil and M.wrenchImplementHandKeys or ADS_ServicePoints.HAND_KEYS))
    elseif usingRatchet then
        pointKeys = ADS_ServicePoints.RATCHET_KEYS or ADS_ServicePoints.DRAIN_KEYS
    elseif usingPart then
        pointKeys = ADS_Canisters.getPartPointKeys(held)
    elseif usingGrease then
        pointKeys = adsHandTools.isLeverOiler ~= nil and adsHandTools.isLeverOiler(held)
            and getGreaseKeys("implementChainLubrication") or ADS_ServicePoints.LUBRICATION_POINT_KEYS
    elseif airGun.using then
        pointKeys = airGun.keys
    elseif pourFluidKey ~= nil then
        if pourPointKeys[pourFluidKey] == nil then pourPointKeys[pourFluidKey] = {pourFluidKey} end
        pointKeys = pourPointKeys[pourFluidKey]
    else
        local keys = ADS_FieldFilters.getPointKeys(held)
        if keys == nil then
            M.clear()
            return
        end
        pointKeys = keys
        for _, key in ipairs(keys) do
            if points[key] == nil then points[key] = {key = key, filter = true} end
        end
    end
    nextLook = g_time + config.LOOK_INTERVAL_MS
    local target = findTarget(player, camera, config)
    if target ~= vehicle then
        manualInspectionVehicle = nil
        dismantleMode = false
        M.drainHoseMode = false
        wrench.level, wrench.repair, wrench.component = nil, nil, nil
        wrench.pendingRepair, wrench.wasActiveRepair, wrench.cartFeedback = nil, nil, nil
        clearFluidInspections()
        inspectionWheel.expanded, inspectionWheel.progress, inspectionWheel.choice = false, 0, nil
        inspectionWheel.transitionAt = nil
        inspectionWheel.selectedChoice, inspectionWheel.needsRelease = nil, false
        airGun.aim = {}
        if held == nil then
            pointKeys = wrench.tool ~= nil and M.wrenchImplementHandKeys or ADS_ServicePoints.HAND_KEYS
        end
        if M.heldDrainHose ~= nil then
            manualInspectionVehicle, M.drainHoseMode = target, target
            pointKeys = M.drainHoseKeys
        end
        vehicle = target
        focus = nil
        wrench.zonePoint = nil
        pointPulseStartedAt = nil
        for _, point in pairs(points) do point.nextProbe, point.visible, point.coveredAtReticle = 0, false, false end
    end
    if vehicle ~= nil then
        for _, key in ipairs(pointKeys) do
            local point = points[key]
            local offset, reach, greaseVehicle = getPointOffset(vehicle, key, player)
            if point.greaseVehicle ~= greaseVehicle then
                point.nextProbe, point.nextBlockCheck = 0, 0
                if focus == point then focus = nil end
                if fluidInspection == point then fluidInspection = nil end
                if point.inspectionAttachment ~= nil and point.inspectionAttachment ~= greaseVehicle then
                    point.inspectedAt, point.conditionKey, point.conditionColor = nil, nil, nil
                    point.level, point.barMode, point.details, point.inspectionAttachment = nil, nil, nil, nil
                end
            end
            -- A header's hydraulic tank may hold UTTO, so its icon follows the vehicle too.
            if point.harvestGrease or key == "hydraulicOil" then
                point.vehicleIcon = offset and M.getPointIconPath(key, vehicle) or nil
            end
            point.offset, point.drainOffset, point.greaseVehicle = offset, reach, greaseVehicle
            point.partMissing = key ~= "inspection"
                and (dismantleMode or (point.filter == true and ADS_FieldFilters.isRemovalTool(held)))
                and not ADS_Consumables.isConsumableInstalled(vehicle, key)
        end
        if held == nil and not dismantleMode and not M.drainHoseMode and manualInspectionVehicle == vehicle then applyManualCache(vehicle) end
    end
end

function M.clear(clearPickup)
    if clearPickup then M.clearPickupPoints() end
    M.heldDrainHose = nil
    M.drainHoseMode = false
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.stopFastenerTighten ~= nil then
        ADS_PlayerWorkshop.stopFastenerTighten()
    end
    if previewPoint ~= nil then
        if serviceTool ~= nil then
            if usingPart then ADS_Canisters.cancelInstall(serviceTool, true)
            elseif usingGrease then -- the gun's held action never opens a preview
            elseif usingRatchet then ADS_PlayerWorkshop.stopDrainRatchet() else ADS_FieldFilters.stopClient() end
        end
    end
    previewPoint = nil
    vehicle, focus, serviceTool, nextLook = nil, nil, nil, nil
    pointLook.service = {}
    pointKeys, usingRatchet, usingPart, usingGrease, pourFluidKey = nil, nil, nil, nil, nil
    airGun.using = nil
    airGun.aim = {}
    pointPulseStartedAt = nil
    manualInspectionVehicle = nil
    dismantleMode = false
    clearFluidInspections()
    wrench.tool, wrench.level, wrench.repair, wrench.component, wrench.zonePoint = nil, nil, nil, nil, nil
    wrench.appliancePoints, wrench.applianceFocus, wrench.nextApplianceScan, wrench.showAppliances = nil, nil, nil, false
    wrench.applianceBlocks, wrench.appliancePreviews = nil, nil
    wrench.pendingRepair, wrench.wasActiveRepair, wrench.flashVehicle = nil, nil, nil
    wrench.boltPulseStartedAt, wrench.seatStep = nil, nil
    wrench.focusedPill, wrench.pillVehicle, wrench.pillOrderId = nil, nil, nil
    wrench.cartFeedback = nil
    wrench.updateWork()
    inspectionWheel.expanded, inspectionWheel.progress, inspectionWheel.choice = false, 0, nil
    inspectionWheel.transitionAt = nil
    inspectionWheel.selectedChoice, inspectionWheel.needsRelease = nil, false
    boxWheel = {}
    updateMenuHover(pointAudio, nil, nil)
    for _, point in pairs(points) do point.visible, point.coveredAtReticle = false, false end
    storeMarker.coveredAtReticle = false
end

function M.toggleHands()
    handsEnabled = not isHandsEnabled()
    if ADS_Config.HUD ~= nil then
        ADS_Config.HUD.SHOW_SERVICE_POINTS = handsEnabled
        if ADS_Config.saveHudSettings ~= nil then ADS_Config.saveHudSettings() end
    end
    M.clear(true)
    M.clearCase()
    storeMarker = {}
    pointLook.store, pointLook.holder, pointLook.filler = {}, {}, {}
end

function M.getHandsEnabled()
    return isHandsEnabled()
end

function M.isInspectionTarget(target)
    local point = previewPoint or focus
    return serviceTool == nil and vehicle == target and point ~= nil and point.visible
        and ((0.5 - point.x) * g_screenAspectRatio)^2 + (0.5 - point.y)^2
            <= (previewPoint ~= nil and CASE_WHEEL_DIAMETER * 0.55 or ADS_Config.SERVICE_POINTS.AIM_RADIUS)^2
end

function M.clearCase(target)
    if caseWheel.target ~= nil and (target == nil or caseWheel.target == target) then caseWheel = {} end
end

local function getWheelProgress(elapsed)
    return math.max(0, math.min(1, elapsed / ADS_Config.SERVICE_POINTS.MENU_OPEN_MS))
end

-- Give repeatable controls a short press animation without closing the wheel.
function wheel.press(count, index)
    if index ~= nil then getWheelLayout(count)[index].pressedAt = g_time end
end

local function getWheelVisuals(progress)
    -- The original service-point arcs expand from the hub before their icons fade in.
    return 1 - 0.72 * (1 - progress)^3, math.max(0, (progress - 0.20) / 0.80)
end

local function updateInspectionWheelProgress()
    if inspectionWheel.transitionAt == nil then return end
    local progress = getWheelProgress(g_time - inspectionWheel.transitionAt)
    inspectionWheel.progress = inspectionWheel.expanded and progress or 1 - progress
end

local function closeInspectionChoice()
    inspectionWheel.selectedChoice = inspectionWheel.choice
    inspectionWheel.selectionProgress = inspectionWheel.progress
    inspectionWheel.expanded, inspectionWheel.choice, inspectionWheel.needsRelease = false, nil, true
    inspectionWheel.transitionAt = g_time - (1 - inspectionWheel.progress) * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    updateMenuHover(pointAudio, nil, nil)
    focus = nil
end

local function getCaseProgress()
    if caseWheel.transitionAt == nil then return 0 end
    local progress = getWheelProgress(g_time - caseWheel.transitionAt)
    return caseWheel.expanded and progress or 1 - progress
end

local function setCaseExpanded(expanded)
    if expanded == (caseWheel.expanded == true) then return end
    local progress = getCaseProgress()
    caseWheel.expanded = expanded
    caseWheel.transitionAt = g_time - ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * (expanded and progress or 1 - progress)
end

local function updatePendingTransfer(player)
    local pending = pendingTransfer
    if pending == nil then return end
    local complete
    if pending.returning then
        complete = ADS_ToolCase.hasReturnedItem(pending.target, player, pending.item)
    else
        complete = ADS_ToolCase.hasTakenItem(pending.target, player, pending.action, pending.item)
    end
    if complete then
        pendingTransfer = nil
        if ADS_Audio ~= nil then ADS_Audio.play2D(pending.returning and "ui.toolCase.return" or "ui.toolCase.take") end
    elseif g_time >= pending.expiresAt or pending.target.isDeleted then
        pendingTransfer = nil
    end
end

local function getCaseProjection(case, player)
    local marker, gap, previewOnly = ADS_ToolCase.getMarker(case, player)
    local reachable = marker ~= nil
    local locker = ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isLocker(case)
    if marker == nil and locker then
        marker, gap, previewOnly = ADS_VehicleToolBox.getLockerDisplayMarker(case, player, true)
    end
    if marker == nil then return end
    local camera
    if locker then
        camera = g_cameraManager:getActiveCamera()
        if camera == nil or camera == 0 then return end
    end
    local x, y, z = getWorldTranslation(marker)
    local sx, sy = pointLook.project(camera, x, y, z)
    if sx ~= nil then return sx, sy, x, y, z, reachable, marker, gap, previewOnly end
end

local function getCaseAim(sx, sy)
    return (0.5 - sx) * g_screenAspectRatio, 0.5 - sy
end

-- ----------------------------------------------------------
--                 IMPACT WRENCH ZONE INSPECTION
-- ----------------------------------------------------------

-- How long a reveal sound waits for the server's answer before it plays without it.
wrench.REVEAL_WAIT_MS = 600
-- Visual feedback during zone scans: dim known-but-pending sectors at the chosen depth,
-- pulse the actively scanned sector and flash each sector when its check finishes.
wrench.SCAN_PENDING_ALPHA = 0.40
wrench.SCAN_FLASH_MS = 320
-- A just-read point or a fully scanned zone sends out the same ring, a little longer as
-- its marker is larger. A cached result restored later than RECENT does not flash.
wrench.POINT_FLASH_MS = 420
wrench.ALERT_FLASH_MS = 680
wrench.POINT_FLASH_RECENT_MS = 2000
wrench.flashColor = {}

-- Worst-first order (1 = green .. 5 = red) matching the 5-bar resource palette in
-- ADS_WorkshopDialog.METRIC_BAR_COLORS. Critical statuses (fault, defect, replacement,
-- dismantled) stay red (5); preventive repair is orange (4), attention is yellow (3);
-- when resource bars are visible they color the sector directly unless a fault or
-- stress status is more severe.
wrench.SEVERITY = {fault = 5, defect = 5, dismounted = 5, replacement = 5, preventiveRepair = 4,
    attention = 3, normal = 1, noVisibleDefects = 1}
-- The colours of the workshop overview's "Critical" and "Recommended" blocks.
wrench.CRITICAL_COLOR = {0.758, 0.225, 0.197, 1}
-- Ordered parts: blue is outside the condition scale. The badge is an outline while the
-- part waits in the cart and filled once it is bought.
wrench.ORDERED_COLOR = {0.10, 0.42, 0.85, 1}
wrench.REPAIR_CHECK_ICON = "images/textures/ui/repairNodeCheck.dds"
wrench.ORDER_BADGES = {
    cart = {priority = 2, textKey = "ads_wrench_order_cart", color = {0.07, 0.16, 0.34, 1},
        fill = wheel.fill, icon = WHEEL_ICON_DIRECTORY .. "orderCart.dds", accent = {0.28, 0.58, 1}},
    bought = {priority = 1, textKey = "ads_wrench_order_bought", color = {0.05, 0.24, 0.52, 1}, fill = {0.05, 0.24, 0.52}},
    available = {priority = 3, textKey = "ads_wrench_order_available", color = {0.03, 0.28, 0.09, 1},
        fill = MARKER_BACKGROUND, accent = {0.14, 0.85, 0.25, 1}, icon = wrench.REPAIR_CHECK_ICON}
}

--- Why the depth cannot be chosen or scanned here: an l10n key or the workshop's reason text.
function wrench.getDepthBlock(target, level)
    local blockKey, quote = ADS_Maintenance.getInspectionZoneBlock(target, level)
    if blockKey ~= nil then return blockKey end
    if quote ~= nil then
        return ADS_Workshop.formatReason(quote.reason, quote.reasonArgs) or "ads_service_point_unavailable"
    end
end

function wrench.getZoneBlock(target, point)
    -- Repair mode: each job of the component menu carries its own reason.
    if wrench.repair then return nil end
    if wrench.level == nil then return "ads_service_point_unavailable" end
    local owner = manualPoints.getOwner(target, point.key)
    if owner == nil then return "ads_service_point_unavailable" end
    local blockKey = wrench.getDepthBlock(owner, wrench.level)
    if blockKey ~= nil then return blockKey end
    -- Every component already read at this depth and still current: nothing new to scan.
    if wrench.scan == nil and point.pending == false then return "ads_inspection_point_unchanged" end
end

-- Zone and sector states from the confirmed data, on a timer (the report walks the log):
-- every quarter second while a scan reveals components, every second otherwise.
function wrench.refresh(target)
    -- A pending reveal sound polls faster so it follows the server's answer closely.
    wrench.reportAt = g_time + (wrench.reveal ~= nil and 100 or wrench.scan ~= nil and 250 or 1000)
    local restarted = wrench.refreshZones(target, false)
    if wrench.loader ~= nil and not wrench.loader.isDeleted then
        if restarted then wrench.restarted[wrench.loader] = true end
        wrench.refreshZones(wrench.loader, true)
    end
    wrench.playReveal(target)
end

-- Share one scan across zones and the work menu. Fast inspection reveals
-- must not rescan the fleet. Opening/retrying the picker still checks fresh stock.
function wrench.getPartsSnapshot(target, force)
    local snapshot = wrench.partsSnapshot
    if snapshot == nil or snapshot.target ~= target or g_time >= snapshot.nextCheck
        or (force and snapshot.at ~= g_time) then
        local ctx = ADS_Workshop.getContext(AdvancedDamageSystem.WORKSHOP.PLAYER, target)
        local inventory = ADS_PlayerWorkshop.scanParts(target, ctx)
        snapshot = {target = target, at = g_time, nextCheck = g_time + wrench.REPAIR_CHECK_MS,
            inventory = inventory, available = ADS_PlayerWorkshop.getAvailableInstallParts(target, inventory)}
        wrench.partsSnapshot = snapshot
    end
    return snapshot
end

function wrench.refreshZones(target, attached)
    -- Attached loader zones are inspection-only.
    local available
    if not attached and ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getAvailableInstallParts ~= nil then
        local snapshot = wrench.getPartsSnapshot(target)
        available = snapshot.available
        wrench.reportAt = math.min(wrench.reportAt, snapshot.nextCheck)
    end
    local report = ADS_Maintenance.getConfirmedData(target)
    if not attached then wrench.report = report end
    local inspection = report.latestPerformanceInspection
    local needsPerformance = wrench.level ~= nil
        and (inspection == nil or inspection.level < wrench.level or inspection.stale)
    local scope = needsPerformance and ADS_Maintenance.getOpenZoneInspectionScope(target, wrench.level) or {}
    -- After an engine start the coverage seen at that moment no longer counts as done.
    local captureBaseline = wrench.restarted[target] == true
        and not (target.getIsMotorStarted ~= nil and target:getIsMotorStarted())
    if captureBaseline then
        wrench.restarted[target] = nil
        wrench.restartBaseline[target] = {}
    end
    local baseline = wrench.restartBaseline[target]
    local recheckSystems = report.recheckSystems or {}
    for _, key in ipairs(wrench.keys) do
        local point = points[key]
        if point.zone and point.loaderZone == attached then
            local known, doneCount, worstRank, worstColor, pending, allStale = 0, 0, 0, nil, false, true
            local zoneOrder, zoneProblem
            local components = point.components or {}
            for i, definition in ipairs(components) do
                local section = point.sections[i] or {}
                point.sections[i] = section
                local view = ADS_WorkshopDialog.getComponentStatusView(target, report, definition.id)
                local covering = ADS_Maintenance.getConfirmedComponentCoverage(report, definition.id)
                local level = covering ~= nil and (tonumber(covering.level) or 0) or 0
                section.componentId, section.name = definition.id, definition.name
                section.icon = definition.icon or COMPONENT_ICON_DIRECTORY .. definition.id .. ".dds"
                local installed = ADS_Components == nil or ADS_Components.isComponentInstalled == nil
                    or ADS_Components.isComponentInstalled(target, definition.id)
                section.installed = installed
                section.defectRevealed = view.statusId == "defect"
                -- A known defect belongs to the fitted part, even without a local scan.
                section.known = not installed or level > 0 or view.statusId == "fault" or section.defectRevealed
                section.stale = installed and covering ~= nil and covering.freshness ~= nil
                    and covering.freshness.stale == true
                section.description, section.metrics = view.description, view.metrics
                -- Readings the depth that last covered the component does not take are hidden,
                -- whatever older records hold: none at visual, no accumulated load below complete.
                for index, metric in ipairs(view.metrics or {}) do
                    local needed = index == 3 and ADS_Maintenance.INSPECTION_LEVELS.COMPONENTS
                        or ADS_Maintenance.INSPECTION_LEVELS.CONSUMABLES
                    if level < needed then
                        metric.displayValue, metric.value, metric.noData = nil, "", true
                    end
                end
                local rank = not installed and 5 or (wrench.SEVERITY[view.statusId] or 0)
                local color = view.color
                local resourceMetric = view.metrics ~= nil and view.metrics[1] or nil
                if installed and resourceMetric ~= nil and resourceMetric.noData ~= true
                    and resourceMetric.color ~= nil and resourceMetric.barColorIndex ~= nil then
                    local resourceRank = 6 - resourceMetric.barColorIndex
                    local statusFloor = (view.statusId == "fault" or view.statusId == "defect"
                            or view.statusId == "dismounted") and 5
                        or view.statusId == "preventiveRepair" and 4
                        or (view.statusId == "attention" and view.trigger == "stress") and 3
                        or 0
                    if resourceRank >= statusFloor then
                        rank, color = resourceRank, resourceMetric.color
                    else
                        rank, color = statusFloor, view.color
                    end
                elseif not installed or rank >= wrench.SEVERITY.fault then
                    color = wrench.CRITICAL_COLOR
                end
                local red = not installed or rank >= 5
                section.text, section.color = view.text, color
                section.level, section.red = level, red
                local liveState = installed and section.known and ADS_Components ~= nil
                    and ADS_Components.getComponentState ~= nil
                    and ADS_Components.getComponentState(target, definition.id) or nil
                local tierBadge = liveState ~= nil and liveState.partType ~= nil
                    and ADS_Utils ~= nil and ADS_Utils.getTierBadge ~= nil
                    and ADS_Utils.getTierBadge("component", liveState.partType) or nil
                section.badges = tierBadge ~= nil and {tierBadge} or nil
                local orderState = ADS_PartsDialog ~= nil and ADS_PartsDialog.getPartOrderState ~= nil
                    and ADS_PartsDialog.getPartOrderState(target, definition.id) or nil
                if available ~= nil and available[definition.id] then orderState = "available" end
                section.orderState = orderState
                if orderState ~= nil then
                    local badge = wrench.ORDER_BADGES[orderState]
                    section.badges = section.badges or {}
                    table.insert(section.badges, {text = g_i18n:getText(badge.textKey), color = badge.color})
                    if zoneOrder == nil or badge.priority > wrench.ORDER_BADGES[zoneOrder].priority then
                        zoneOrder = orderState
                    end
                end
                local coverKey = covering ~= nil and string.format("%s|%s|%s", tostring(covering.time),
                    tostring(covering.operatingHours), tostring(covering.entryId or covering.order)) or nil
                if captureBaseline then baseline[definition.id] = coverKey end
                -- Only the current scan contributes to a new performance measurement.
                if needsPerformance then
                    section.done = scope[definition.id] == true
                else
                    -- Read before the last engine start, or its system shows a symptom
                    -- the workshop asks to recheck: the zone can be scanned again.
                    local readBeforeStart = baseline ~= nil and coverKey ~= nil and baseline[definition.id] == coverKey
                    local systemDefinition = definition.systemId ~= nil and definition
                        or (ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
                            and ADS_Components.getComponentDefinition(definition.id)) or nil
                    local needsRecheck = systemDefinition ~= nil and recheckSystems[systemDefinition.systemId] == true
                    section.done = wrench.level ~= nil and level >= wrench.level and not section.stale
                        and not readBeforeStart and not needsRecheck
                end
                if section.done then
                    doneCount = doneCount + 1
                else
                    pending = true
                end
                if section.known then
                    known = known + 1
                    if installed and red and (section.defectRevealed or (section.done and not section.stale)) then
                        zoneProblem = true
                    end
                    if not section.stale or section.defectRevealed then allStale = false end
                    if rank > worstRank then worstRank, worstColor = rank, color end
                end
            end
            for i = #point.sections, #components + 1, -1 do point.sections[i] = nil end
            point.knownCount, point.doneCount, point.pending = known, doneCount, pending
            point.allStale = known > 0 and allStale
            point.conditionColor = worstColor
            -- The first fault can arrive before the last sector, including during auto-scan.
            if zoneProblem and not point.zoneProblem and wrench.reveal and wrench.reveal.point == point
                and wrench.reveal.vehicle == vehicle then
                point.flashAt = g_time
            end
            point.zoneProblem = zoneProblem
            point.orderState = zoneOrder
        end
    end
    return captureBaseline
end

-- Plays the sound of the last revealed components once the log carries them (at once in
-- single player; after the server's answer in multiplayer, or when the wait runs out).
function wrench.playReveal(target)
    local reveal = wrench.reveal
    if reveal == nil then return end
    if reveal.vehicle ~= target then
        wrench.reveal = nil
        return
    end
    local arrived, red = true, false
    for _, componentId in ipairs(reveal.components) do
        for _, section in ipairs(reveal.point.sections or {}) do
            if section.componentId == componentId then
                if (section.level or 0) < reveal.level then arrived = false end
                if section.red then red = true end
            end
        end
    end
    if not arrived and g_time < reveal.expiresAt then return end
    wrench.flashVehicle = target
    for _, componentId in ipairs(reveal.components) do
        for _, section in ipairs(reveal.point.sections or {}) do
            if section.componentId == componentId then
                section.flashAt = g_time
            end
        end
    end
    wrench.reveal = nil
    -- A red zone already flashed on discovery. Other zones flash on completion.
    local zoneComponents = reveal.point.components or {}
    local lastComponent = zoneComponents[#zoneComponents]
    for _, componentId in ipairs(reveal.components) do
        if not reveal.point.zoneProblem and lastComponent ~= nil and componentId == lastComponent.id then
            reveal.point.flashAt = g_time
        end
    end
    if arrived and red and ADS_Audio ~= nil and ADS_Audio.play2D("ui.radial.scanError") then return end
    playMenuSound(reveal.sound)
end

-- In repair mode, returns the active (or just-started) component section,
-- progress [0..1] and order for a zone whose component is being repaired/replaced.
function wrench.getActiveRepair(point)
    if not wrench.repair or vehicle == nil or vehicle.isDeleted or manualInspectionVehicle ~= vehicle
        or ADS_PlayerWorkshop == nil or ADS_Maintenance == nil then
        return nil
    end
    local order = ADS_PlayerWorkshop.getRunningSelfServiceOrder(vehicle)
    local procedure = order ~= nil and order.procedures ~= nil and order.procedures[1] or nil
    if procedure ~= nil then
        local types = ADS_Maintenance.PROCEDURE_TYPES
        if procedure.type == types.REPAIR_COMPONENT
            or procedure.type == types.REPLACE_COMPONENT
            or procedure.type == types.DISMANTLE_COMPONENT
            or procedure.type == types.INSTALL_COMPONENT then
            for _, section in ipairs(point.sections or {}) do
                if section.componentId == procedure.targetId then
                    local duration = math.max(tonumber(procedure.duration) or 0, 1)
                    local remaining = math.max(tonumber(procedure.remainingTime) or duration, 0)
                    return section, math.clamp(1 - remaining / duration, 0, 1), order
                end
            end
        end
        return nil
    end
    local pending = wrench.pendingRepair
    if pending ~= nil and pending.vehicle == vehicle and pending.point == point and g_time < pending.expiresAt then
        return pending.section, 0, nil
    end
    return nil
end

function wrench.hasActiveRepair()
    if not wrench.repair or vehicle == nil or vehicle.isDeleted or manualInspectionVehicle ~= vehicle
        or ADS_PlayerWorkshop == nil then
        return false
    end
    if ADS_PlayerWorkshop.getRunningSelfServiceOrder(vehicle) ~= nil then
        return true
    end
    local pending = wrench.pendingRepair
    return pending ~= nil and pending.vehicle == vehicle and g_time < pending.expiresAt
end

-- The open wheel takes priority over other zone markers within its outer edge.
function wrench.updateSections(allowFocus)
    wrench.section = nil
    local pending = wrench.pendingRepair
    if pending ~= nil and (pending.vehicle ~= vehicle or g_time >= pending.expiresAt
        or (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getRunningSelfServiceOrder(vehicle) ~= nil)) then
        wrench.pendingRepair = nil
    end
    local activeRepair = wrench.hasActiveRepair()
    if wrench.wasActiveRepair and not activeRepair then
        wrench.reportAt = 0
    end
    wrench.wasActiveRepair = activeRepair
    if not allowFocus or activeRepair then
        wrench.component, wrench.zonePoint = nil, nil
        if focus ~= nil and focus.zone then focus = nil end
        return
    end
    if wrench.component ~= nil and wrench.updateRepairMenu() then return end
    local openPoint = wrench.zonePoint
    if openPoint ~= nil and openPoint.visible and openPoint.withinReach and openPoint ~= focus then
        local dx, dy = getCaseAim(openPoint.x, openPoint.y)
        if dx * dx + dy * dy <= (CASE_WHEEL_DIAMETER * CASE_SECTOR_OUTER)^2 then
            focus = openPoint
        end
    end

    local point = focus ~= nil and focus.zone and focus or nil
    wrench.zonePoint = point
    if point == nil then return end
    local dx, dy = getCaseAim(point.x, point.y)
    local radius = math.sqrt(dx * dx + dy * dy)
    local count = #point.sections
    if count >= 1 and count <= 16 then
        wrench.section = getWheelChoice(dx, dy, radius, CASE_WHEEL_DIAMETER, count)
    end
end

function wrench.getMenuOptions(menu)
    if menu.buying then return menu.purchaseOptions end
    if menu.installing then return menu.installOptions end
    if menu.section ~= nil and menu.section.installed == false then
        return wrench.DISMANTLED_OPTIONS
    end
    return wrench.REPAIR_OPTIONS
end

wrench.PART_CONDITION_COLORS = {
    EXCELLENT = {0.455, 0.565, 0.115, 1},
    GOOD = {0.620, 0.640, 0.145, 1},
    NORMAL = {0.847, 0.725, 0.178, 1},
    BAD = {0.820, 0.460, 0.140, 1},
    TERRIBLE = {0.758, 0.225, 0.197, 1}
}

function wrench.getPartConditionColor(resource)
    local damage = 1.0 - math.clamp(tonumber(resource) or 1, 0, 1)
    if damage > 0.8 then return wrench.PART_CONDITION_COLORS.TERRIBLE end
    if damage > 0.6 then return wrench.PART_CONDITION_COLORS.BAD end
    if damage > 0.4 then return wrench.PART_CONDITION_COLORS.NORMAL end
    if damage > 0.2 then return wrench.PART_CONDITION_COLORS.GOOD end
    return wrench.PART_CONDITION_COLORS.EXCELLENT
end

function wrench.buildInstallOptions(candidates, installState, sectionIcon, page)
    local options, capacity = {}, #wrench.INSTALL_SLOTS
    local pages = math.max(1, math.ceil(#candidates / capacity))
    page = math.clamp(page or 1, 1, pages)
    local offset = (page - 1) * capacity
    local count = math.min(#candidates - offset, capacity)
    local slots = pages > 1 and wrench.INSTALL_SLOTS[count] or nil
    if slots ~= nil then
        for i = 1, 8 do options[i] = wrench.EMPTY_SLOT end
        options[4] = {label = "ads_wrench_prev_page", icon = BACK_ICON, step = -1, disabled = page == 1}
        options[5] = wrench.REPAIR_BACK
        options[6] = {label = "ads_wrench_next_page", icon = BACK_ICON, step = 1, disabled = page == pages}
    else
        options[count + 1] = wrench.REPAIR_BACK
    end
    for i = 1, count do
        local candidate = candidates[offset + i]
        local resource = math.clamp(tonumber(candidate.resource) or 1, 0, 1)
        local conditionText = ADS_Utils ~= nil and ADS_Utils.formatCondition ~= nil
            and ADS_Utils.formatCondition(resource, false)
            or g_i18n:getText("ads_spec_state_unknown")
        local conditionColor = wrench.getPartConditionColor(resource)
        if candidate.state ~= nil and candidate.state.defectRevealed then
            conditionText = g_i18n:getText("ads_ws_component_status_defect")
            conditionColor = wrench.CRITICAL_COLOR
        end
        local distText = ADS_Units.format(tonumber(candidate.distance) or 0, "m", nil, 1)
        local newText = g_i18n:getText("ads_wrench_part_new")
        local usedText = g_i18n:getText("ads_wrench_part_used")
        local stateBadge = {
            text = candidate.isUsed and usedText or newText,
            color = candidate.isUsed and wrench.BADGE_USED_COLOR or wrench.BADGE_NEW_COLOR
        }
        local tierBadge = ADS_Utils ~= nil and ADS_Utils.getTierBadge ~= nil
            and ADS_Utils.getTierBadge("component", candidate.tier) or nil
        local tagKey = wrench.TIER_TAG_KEYS[candidate.tier]
        local tagText = tagKey and g_i18n:getText(tagKey) or nil
        local badges = {}
        if tierBadge ~= nil and candidate.tier ~= "USED" then
            if candidate.tier == "OEM" or candidate.tier == "AFTERMARKET" then tierBadge.text = tagText end
            badges[#badges + 1] = tierBadge
        end
        badges[#badges + 1] = stateBadge
        options[slots and slots[i] or i] = {
            installOption = true,
            boxId = candidate.boxId,
            tier = candidate.tier,
            partType = AdvancedDamageSystem.PART_TYPES ~= nil
                and AdvancedDamageSystem.PART_TYPES[candidate.tier] or nil,
            isUsed = candidate.isUsed,
            resource = resource,
            stress = candidate.stress,
            distance = candidate.distance,
            distanceText = distText,
            sectorText = candidate.isUsed and usedText or distText,
            tagText = tagText, tagColor = tierBadge and tierBadge.color,
            icon = sectionIcon or wrench.PARTS_ICON,
            color = conditionColor,
            badges = badges,
            realSeconds = installState ~= nil and installState.realSeconds or 0,
            conditionText = conditionText
        }
    end
    return options, page, pages
end

function wrench.showInstallPage(menu, state, page)
    local options, current, total = wrench.buildInstallOptions(state.candidates, state, menu.section.icon, page)
    menu.installing, menu.installOptions, menu.installPage = true, options, current
    menu.pageText = total > 1 and string.format("%d / %d", current, total) or nil
end

function wrench.closeRepairMenu(menu)
    menu.closingAt, menu.choice = g_time, nil
    menu.closeFrom = getWheelProgress(g_time - menu.openedAt)
    wrench.zonePoint = nil
end

-- The component wheel keeps focus while the aim stays on the ring. The jobs are
-- checked when the wheel opens and then on REPAIR_CHECK_MS.
function wrench.updateRepairMenu()
    local menu = wrench.component
    local point = menu.point
    if not point.visible or not point.withinReach or vehicle == nil or vehicle ~= manualInspectionVehicle or not wrench.repair
        or ADS_PlayerWorkshop.isLocalWorking() then
        wrench.component = nil
        return false
    end
    if menu.closingAt ~= nil then
        if getWheelProgress(g_time - menu.closingAt) < menu.closeFrom then return true end
        wrench.component = nil
        return false
    end
    local dx, dy = getCaseAim(point.x, point.y)
    local radius = math.sqrt(dx * dx + dy * dy)
    if radius > CASE_WHEEL_DIAMETER * CASE_SECTOR_OUTER then
        wrench.closeRepairMenu(menu)
        return true
    end
    focus, wrench.zonePoint = point, point
    if menu.installing and menu.section.installed ~= false then
        menu.installing, menu.installOptions, menu.choice = nil, nil, nil
        menu.nextCheck, menu.awaitDraw = 0, true
    end
    if not menu.buying and g_time >= menu.nextCheck then
        local snapshot = wrench.getPartsSnapshot(vehicle, menu.nextCheck == 0)
        menu.nextCheck = snapshot.nextCheck
        local inventory = snapshot.inventory
        local rootOptions = menu.section.installed == false and wrench.DISMANTLED_OPTIONS or wrench.REPAIR_OPTIONS
        menu.states = {}
        for i, option in ipairs(rootOptions) do
            if option.type ~= nil then
                local st = ADS_PlayerWorkshop.getHandWorkOption(vehicle, menu.section.componentId,
                    ADS_Maintenance.PROCEDURE_TYPES[option.type], wrench.report, inventory)
                if option.install then
                    local previous = menu.installState and menu.installState.singleInstallOption
                    if st ~= nil and st.candidates ~= nil and #st.candidates == 1 then
                        st.singleInstallOption = wrench.buildInstallOptions(st.candidates, st, menu.section.icon)[1]
                        if not menu.installing and menu.installState and
                            (not previous or previous.boxId ~= st.singleInstallOption.boxId) then
                            menu.awaitDraw = true
                        end
                    end
                    menu.installState = st
                end
                menu.states[i] = st
            end
        end
        if menu.installing then
            -- A refresh can move a different box under the same sector. Present
            -- the new page before accepting another installation click.
            local state = menu.installState
            if state == nil or state.candidates == nil or #state.candidates == 0 then
                menu.installing, menu.installOptions, menu.choice = nil, nil, nil
                menu.awaitDraw = true
            else
                local previous = menu.installOptions
                wrench.showInstallPage(menu, state, menu.installPage)
                if #previous ~= #menu.installOptions then menu.awaitDraw = true end
                for i, option in ipairs(menu.installOptions) do
                    if not previous[i] or previous[i].boxId ~= option.boxId then
                        menu.awaitDraw = true
                        break
                    end
                end
            end
        end
    end
    local options = wrench.getMenuOptions(menu)
    local choice = getWheelChoice(dx, dy, radius, CASE_WHEEL_DIAMETER, #options)
    menu.choice = choice and options[choice] ~= wrench.EMPTY_SLOT and choice or nil
    return true
end

function wrench.clickRepair(target, point)
    local menu = wrench.component
    if menu == nil then
        local section = wrench.section ~= nil and point.sections[wrench.section] or nil
        if section == nil then return end
        local purchaseOptions = ADS_PartsDialog.getRepairPurchaseOptions(target, section.componentId)
        for _, option in ipairs(purchaseOptions) do
            option.icon = wrench.TIER_ICONS[option.tier] or wrench.PARTS_ICON
            option.priceText = g_i18n:formatMoney(option.price, 0, true, false)
        end
        if #purchaseOptions > 0 then purchaseOptions[#purchaseOptions + 1] = wrench.REPAIR_BACK end
        wrench.component = {point = point, section = section, states = {}, nextCheck = 0, openedAt = g_time,
            purchaseOptions = purchaseOptions}
        wrench.updateRepairMenu()
        playMenuSound("open")
        return
    end
    if menu.closingAt ~= nil or menu.awaitDraw then return end
    local options = wrench.getMenuOptions(menu)
    local option = options[menu.choice]
    if option == nil then return end
    if option.disabled then
        M.playDenied()
        return
    end
    if option.step ~= nil then
        wrench.showInstallPage(menu, menu.installState, menu.installPage + option.step)
        menu.choice, menu.awaitDraw = nil, true
        playMenuSound("select")
        return
    end
    if option.back then
        if menu.buying then
            menu.buying, menu.choice, menu.purchaseWarning = nil, nil, nil
        elseif menu.installing then
            menu.installing, menu.installOptions, menu.choice = nil, nil, nil
        else
            wrench.closeRepairMenu(menu)
        end
        playMenuSound("select")
        return
    end
    if option.buy then
        if #menu.purchaseOptions == 0 then
            M.playDenied()
            return
        end
        menu.buying, menu.choice = true, nil
        playMenuSound("select")
        return
    end
    if option.tier ~= nil and not option.installOption then
        local added, reason, qualityChanged = ADS_PartsDialog.addToRepairCart(target, menu.section.componentId, option.tier)
        if not added then
            menu.purchaseWarning = reason
            M.playDenied()
            return
        end
        local noticeKey = qualityChanged and "ads_wrench_cart_quality_changed" or "ads_wrench_cart_added"
        wrench.cartFeedback = {
            title = g_i18n:getText(menu.section.name) .. "  ·  " .. option.text,
            detail = string.format(g_i18n:getText(noticeKey), g_i18n:getText("ads_parts_button")),
            expiresAt = g_time + ADS_Config.SERVICE_POINTS.REPAIR_CART_NOTICE_MS
        }
        wrench.reportAt = 0 -- mark the component right away
        wrench.component = nil
        if qualityChanged then
            playMenuSound("select")
        elseif ADS_Audio ~= nil then
            ADS_Audio.play2D("ui.toolCase.return")
        end
        return
    end
    if option.installOption then
        local boxState = ADS_PlayerWorkshop.getHandWorkOption(target, menu.section.componentId,
            ADS_Maintenance.PROCEDURE_TYPES.INSTALL_COMPONENT, wrench.report, nil, {
                partBoxId = option.boxId,
                partType = option.partType
            })
        if boxState == nil or not boxState.allowed then
            menu.nextCheck = 0
            M.playDenied()
            return
        end
        local started = ADS_PlayerWorkshop.startHandWork(target, boxState)
        if not started then
            menu.nextCheck = 0
            M.playDenied()
            return
        end
        playMenuSound("select")
        wrench.pendingRepair = {vehicle = target, point = point, section = menu.section, expiresAt = g_time + 2000}
        wrench.component, wrench.zonePoint, wrench.section = nil, nil, nil
        return
    end
    local state = menu.states[menu.choice]
    if state == nil or not state.allowed then
        M.playDenied()
        return
    end
    if option.install and #(state.candidates or {}) >= 2 then
        wrench.showInstallPage(menu, state, 1)
        menu.openedAt, menu.choice, menu.awaitDraw = g_time, nil, true
        playMenuSound("open")
        return
    end
    local started, reason = ADS_PlayerWorkshop.startHandWork(target, state)
    if not started then
        state.allowed, state.reason = false, reason
        M.playDenied()
        return
    end
    playMenuSound("select")
    wrench.pendingRepair = {vehicle = target, point = point, section = menu.section, expiresAt = g_time + 2000}
    wrench.component, wrench.zonePoint, wrench.section = nil, nil, nil
end

-- Manual and automatic scans resume the completed prefix of the same object's zone.
function wrench.planScan(target, point)
    local owner = manualPoints.getOwner(target, point.key)
    if owner == nil or (owner ~= target and wrench.getDepthBlock(owner, wrench.level) ~= nil) then return nil end
    local plan = ADS_Maintenance.getInspectionZoneScan(owner, point.zoneId, wrench.level)
    if plan == nil or #plan.steps == 0 then return nil end
    local done = 0
    while done < #plan.steps do
        local section = point.sections[done + 1]
        if section == nil or section.componentId ~= plan.steps[done + 1].componentId or not section.done then break end
        done = done + 1
    end
    if done >= #plan.steps then return nil end
    local offset = done > 0 and plan.steps[done].finishMs or 0
    return {kind = "zone", owner = owner, point = point, plan = plan, sent = done,
        offset = offset, duration = math.max(plan.duration - offset, 1)}
end

function wrench.startScan(target, point)
    if wrench.level == nil or wrench.scan ~= nil then return false end
    local scan = wrench.planScan(target, point)
    if scan == nil then return false end
    scan.vehicle, scan.level = target, wrench.level
    scan.startedAt, scan.nextBlockCheck = g_time - scan.offset, 0
    wrench.scan = scan
    return true
end

-- Each finished component goes to the server at once; looking away, leaving or a block
-- (an engine start) stops the scan and keeps what was finished.
function wrench.updateScan(player, allowFocus)
    local scan = wrench.scan
    if scan == nil then return end
    if vehicle ~= scan.vehicle or vehicle.isDeleted or focus ~= scan.point or not allowFocus then
        wrench.scan = nil
        return
    end
    if g_time >= scan.nextBlockCheck then
        scan.nextBlockCheck = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
        if getPointBlockKey(vehicle, player, scan.point.key) ~= nil then
            wrench.scan = nil
            return
        end
    end
    local steps = scan.plan.steps
    local elapsed = g_time - scan.startedAt
    local finished = scan.sent
    while finished < #steps and elapsed >= steps[finished + 1].finishMs do finished = finished + 1 end
    if finished > scan.sent then
        if scan.owner ~= manualPoints.getOwner(vehicle, scan.point.key) then
            wrench.scan = nil
            return
        end
        ADS_InspectionZoneEvent.send(scan.owner, scan.point.zoneId, scan.level, finished)
        -- The reveal sound waits for the revealed data (wrench.playReveal): a red status
        -- answers with the error sound instead of the step or the zone-done one.
        -- Components finished before the previous answer arrived join its pending sound.
        local reveal = wrench.reveal
        if reveal == nil or reveal.point ~= scan.point then
            reveal = {vehicle = scan.vehicle, point = scan.point, level = scan.level, components = {}}
            wrench.reveal = reveal
        end
        for i = scan.sent + 1, finished do reveal.components[#reveal.components + 1] = steps[i].componentId end
        reveal.sound = finished >= #steps and "scanDone" or "scanStep"
        reveal.expiresAt = g_time + wrench.REVEAL_WAIT_MS
        scan.sent = finished
        wrench.reportAt = 0
    end
    if finished >= #steps then wrench.scan = nil end
end

-- Both scan modes use cumulative finish times. A resumed scan already includes
-- the completed prefix, in startedAt for manual scans and offset for auto scans.
function wrench.getScanProgress(point)
    local task = wrench.scan
    local elapsed
    if task ~= nil and task.point == point then
        elapsed = g_time - task.startedAt
    else
        local auto = wrench.autoScan
        task = auto ~= nil and auto.tasks[auto.index] or nil
        if task == nil or task.point ~= point then return nil end
        elapsed = g_time - auto.taskStartedAt
        if task.kind ~= "zone" then return math.min(elapsed / math.max(task.duration, 1), 1) end
        elapsed = elapsed + task.offset
    end
    local steps = task.plan.steps
    local progress = math.clamp(elapsed / math.max(task.plan.duration, 1), 0, 1)
    local step = steps[task.sent + 1]
    if step == nil then return progress end
    local start = task.sent > 0 and steps[task.sent].finishMs or 0
    return progress, step.componentId, math.clamp((elapsed - start) / math.max(step.finishMs - start, 1), 0, 1)
end

function wrench.stopAutoScan()
    local auto = wrench.autoScan
    if auto == nil then return end
    wrench.autoScan = nil
    if auto.inspectionSound and auto.vehicle ~= nil and ADS_Audio ~= nil and ADS_Audio.stop ~= nil then
        ADS_Audio.stop(auto.vehicle, "vehicle.inspection")
    end
    if ADS_Hud ~= nil and ADS_Hud.clearHandActivity ~= nil
        and (ADS_PlayerWorkshop == nil or not ADS_PlayerWorkshop.isLocalWorking()) then
        ADS_Hud.clearHandActivity()
    end
end

function wrench.getAutoScanProgress()
    local auto = wrench.autoScan
    if auto == nil then return nil end
    local task = auto.tasks[auto.index]
    local current = task ~= nil and math.min(math.max(g_time - auto.taskStartedAt, 0), task.duration) or 0
    return math.clamp((auto.completedMs + current) / auto.totalMs, 0, 1)
end

-- Sequential auto-inspection tasks for the remaining pre-shift points or
-- the points and zones at the selected wrench inspection depth.
function wrench.buildAutoScanTasks(target)
    local tasks, totalDuration = {}, 0
    local manualMs = wrench.level == nil and ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS
        or ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
    local keys = wrench.level ~= nil and (wrench.keys or {}) or (pointKeys or {})
    for _, key in ipairs(keys) do
        local point = points[key]
        if key ~= "inspection" and point ~= nil and not point.zone and manualPoints.has(target, key)
            and not manualPoints.isUnchanged(target, point) then
            local owner = manualPoints.getOwner(target, key)
            tasks[#tasks + 1] = {kind = "manual", point = point, duration = manualMs, owner = owner}
            totalDuration = totalDuration + manualMs
        end
    end
    if wrench.level ~= nil then
        for _, key in ipairs(keys) do
            local point = points[key]
            if point ~= nil and point.zone and manualPoints.has(target, key) then
                local task = wrench.planScan(target, point)
                if task ~= nil then
                    tasks[#tasks + 1] = task
                    totalDuration = totalDuration + task.duration
                end
            end
        end
    end
    return tasks, totalDuration
end

function wrench.getPreShiftBlock(target, player)
    if player ~= nil and not ADS_ServicePoints.canOpenVehicleMenu(target, player) then
        return "ads_service_point_unavailable"
    end
    if (target.getIsMotorStarted ~= nil and target:getIsMotorStarted())
        or (ADS_Headers ~= nil and ADS_Headers.getProfile(target) ~= nil
            and ADS_Maintenance.isServiceTargetRunning(target)) then
        return "ads_field_inspection_engine_must_be_stopped"
    end
    if target.getCurrentStatus ~= nil and target:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then
        return "ads_ws_work_status_active"
    end
end

function wrench.startAutoScan(target, player, options)
    if target == nil or target.isDeleted or manualInspectionVehicle ~= target or wrench.autoScan ~= nil then
        return false
    end
    local preShift = manualPoints.isPreShiftMode()
    if preShift then
        if wrench.getPreShiftBlock(target, player) ~= nil then return false end
    else
        if wrench.level == nil or wrench.getDepthBlock(target, wrench.level) ~= nil then return false end
        wrench.refresh(target)
    end
    local tasks, totalDuration = wrench.buildAutoScanTasks(target)
    if #tasks == 0 then return false end
    local openReport = options ~= nil and options.openReportOnComplete == true
    local inspectionSound = false
    if preShift and openReport and ADS_Audio ~= nil and ADS_Audio.play ~= nil then
        inspectionSound = ADS_Audio.play(target, "vehicle.inspection") == true
    end
    wrench.scan, fluidInspection = nil, nil
    wrench.autoScan = {
        vehicle = target, level = wrench.level, preShift = preShift,
        header = preShift and ADS_Maintenance ~= nil and ADS_Maintenance.getWorkshopHeader ~= nil
            and ADS_Maintenance.getWorkshopHeader(target) or nil,
        openReportOnComplete = openReport,
        inspectionSound = inspectionSound,
        tasks = tasks, index = 1,
        taskStartedAt = g_time, completedMs = 0, totalMs = math.max(totalDuration, 1), nextCheck = 0
    }
    return true
end

--- Bare-hand R-hold shortcut: opens manual pre-shift inspection and starts Auto-inspect,
--- opening the pre-shift inspection report automatically once all points are revealed
--- (or immediately when every point is already revealed).
function M.startPreShiftAutoInspect(target, player)
    if target == nil or target.isDeleted or player == nil then return false end
    local blockKey = wrench.getPreShiftBlock(target, player)
    if blockKey ~= nil then
        if ADS_Hud ~= nil and ADS_Hud.showToolNotice ~= nil then
            ADS_Hud.showToolNotice(g_i18n:getText(blockKey), 2000)
        end
        M.playDenied()
        return false
    end
    if wrench.autoScan ~= nil and wrench.autoScan.vehicle == target then
        return true
    end
    if vehicle ~= target or manualInspectionVehicle ~= target then
        clearFluidInspections()
    else
        wrench.stopAutoScan()
    end
    vehicle = target
    serviceTool = nil
    manualInspectionVehicle = target
    dismantleMode = false
    M.drainHoseMode = false
    wrench.tool, wrench.level, wrench.repair, wrench.component = nil, nil, nil, nil
    wrench.pendingRepair, wrench.wasActiveRepair, wrench.cartFeedback = nil, nil, nil
    pointKeys, nextLook = getManualPointKeys(target), nil
    applyManualCache(target)
    closeInspectionChoice()
    if wrench.startAutoScan(target, player, {openReportOnComplete = true}) then
        playMenuSound("select")
        return true
    end
    -- A cached inspection has nothing left to scan. An implement with no points
    -- can also finish immediately.
    if ADS_InspectionDialog ~= nil and ADS_InspectionDialog.show ~= nil then
        if #pointKeys == 1 then manualPoints.finishImplementInspection(target) end
        playMenuSound("select")
        ADS_InspectionDialog.show(target)
        return true
    end
    return false
end

function wrench.updateAutoScan(player, allowFocus)
    local auto = wrench.autoScan
    if auto == nil then return end
    if vehicle ~= auto.vehicle or vehicle.isDeleted or manualInspectionVehicle ~= vehicle
        or wrench.level ~= auto.level or (auto.preShift and not manualPoints.isPreShiftMode())
        or not allowFocus then
        wrench.stopAutoScan()
        return
    end
    local task = auto.tasks[auto.index]
    if task == nil then
        wrench.stopAutoScan()
        wrench.reportAt = 0
        return
    end
    if g_time >= auto.nextCheck then
        auto.nextCheck = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
        local blockKey
        if auto.preShift then
            if ADS_Maintenance ~= nil and ADS_Maintenance.getWorkshopHeader ~= nil
                and ADS_Maintenance.getWorkshopHeader(vehicle) ~= auto.header then
                wrench.stopAutoScan()
                return
            end
            blockKey = wrench.getPreShiftBlock(vehicle, player)
        elseif task.point.loaderZone then
            if task.owner ~= manualPoints.getOwner(vehicle, task.point.key) then
                wrench.stopAutoScan()
                return
            end
            blockKey = wrench.getDepthBlock(task.owner, auto.level)
        else
            blockKey = wrench.getDepthBlock(vehicle, auto.level)
        end
        if blockKey ~= nil then
            wrench.stopAutoScan()
            if blockKey == "ads_field_inspection_engine_must_be_stopped" and ADS_Hud ~= nil then
                ADS_Hud.showToolNotice(g_i18n:getText(blockKey), 2000, "stopped")
            end
            return
        end
        if player ~= nil and player.rootNode ~= nil and player.rootNode ~= 0 then
            local maxDist = auto.preShift and ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE
                or (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getWorkZone() or ADS_Config.SERVICE_POINTS.INSPECTION_USE_DISTANCE)
            local px, py, pz = getWorldTranslation(player.rootNode)
            local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
            if distance == nil or distance > maxDist then
                wrench.stopAutoScan()
                return
            end
        end
    end
    if task.kind == "manual" then
        if task.owner ~= manualPoints.getOwner(vehicle, task.point.key) then
            wrench.stopAutoScan()
            return
        end
        if g_time - auto.taskStartedAt >= task.duration then
            local point = task.point
            manualPoints.read(vehicle, point, point)
            point.inspectedAt, point.flashAt = g_time, g_time
            local red = manualPoints.isRed(point.conditionColor)
            if not (red and ADS_Audio ~= nil and ADS_Audio.play2D("ui.radial.scanError")) then
                playMenuSound("result")
            end
            storeManualResult(vehicle, point)
            if auto.preShift then manualPoints.submitObservation(vehicle, point.key) end
            auto.completedMs = auto.completedMs + task.duration
            auto.index = auto.index + 1
            -- Carry frame rounding forward so it does not add time to each pre-shift point.
            auto.taskStartedAt = auto.preShift and auto.taskStartedAt + task.duration or g_time
        end
    else
        local steps = task.plan.steps
        local elapsed = g_time - auto.taskStartedAt + task.offset
        local finished = task.sent
        while finished < #steps and elapsed >= steps[finished + 1].finishMs do finished = finished + 1 end
        if finished > task.sent then
            if task.owner ~= manualPoints.getOwner(vehicle, task.point.key) then
                wrench.stopAutoScan()
                return
            end
            ADS_InspectionZoneEvent.send(task.owner, task.point.zoneId, auto.level, finished)
            local reveal = wrench.reveal
            if reveal == nil or reveal.point ~= task.point then
                reveal = {vehicle = auto.vehicle, point = task.point, level = auto.level, components = {}}
                wrench.reveal = reveal
            end
            for i = task.sent + 1, finished do reveal.components[#reveal.components + 1] = steps[i].componentId end
            local isLastTask = auto.index >= #auto.tasks
            reveal.sound = (finished >= #steps and isLastTask) and "scanDone" or "scanStep"
            reveal.expiresAt = g_time + wrench.REVEAL_WAIT_MS
            task.sent = finished
            wrench.reportAt = 0
        end
        if finished >= #steps then
            auto.completedMs = auto.completedMs + task.duration
            auto.index = auto.index + 1
            auto.taskStartedAt = g_time
        end
    end
    if auto.index > #auto.tasks then
        if auto.preShift then manualPoints.finishImplementInspection(auto.vehicle) end
        local reportVehicle = auto.openReportOnComplete and auto.preShift and auto.vehicle or nil
        wrench.stopAutoScan()
        wrench.reportAt = 0
        if reportVehicle ~= nil and not reportVehicle.isDeleted
            and ADS_InspectionDialog ~= nil and ADS_InspectionDialog.show ~= nil then
            ADS_InspectionDialog.show(reportVehicle)
        end
        return
    end
    if ADS_Hud ~= nil and ADS_Hud.setHandActivity ~= nil then
        ADS_Hud.setHandActivity(g_i18n:getText("ads_wrench_auto_inspect"),
            wrench.getAutoScanProgress() or 0, "workshop_diagnostics.dds")
    end
end

-- Only consult the loader's workshop eligibility when it is the last work left.
-- Poll at the same interval as the zone marker's block check.
function wrench.getAutoLoaderBlock(target, point)
    local cache = wrench.autoLoaderBlock
    if cache == nil or cache.loader ~= wrench.loader or cache.level ~= wrench.level or g_time >= cache.nextCheck then
        local owner = manualPoints.getOwner(target, point.key)
        cache = cache or {}
        cache.loader, cache.level = wrench.loader, wrench.level
        cache.nextCheck = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
        cache.reason = owner == nil and "ads_service_point_unavailable" or wrench.getDepthBlock(owner, wrench.level)
        wrench.autoLoaderBlock = cache
    end
    return cache.reason or (point.offset == nil and "ads_service_point_unavailable" or nil)
end

-- In wrench diagnosis and pre-shift inspection the pill
-- under Back becomes "Auto-inspect" (red "Stop" while running, or "View report"
-- once every point is revealed).
function wrench.getAutoInspectTarget(player)
    if vehicle == nil or vehicle.isDeleted or manualInspectionVehicle ~= vehicle
        or not points.inspection.visible then
        return nil
    end
    local preShift = manualPoints.isPreShiftMode()
    local wrenchInspect = wrench.level ~= nil
    if not preShift and not wrenchInspect then
        return nil
    end
    if wrench.autoScan ~= nil and wrench.autoScan.vehicle == vehicle then
        return vehicle, true, nil, "stop"
    end
    local keys = wrenchInspect and (wrench.keys or {}) or (pointKeys or {})
    local pending, loaderPoint = manualPoints.hasPending(vehicle, keys, wrenchInspect)
    if not pending then
        return vehicle, true, nil, "report"
    end
    local blockKey
    if preShift then
        blockKey = wrench.getPreShiftBlock(vehicle, player)
    else
        blockKey = wrench.getDepthBlock(vehicle, wrench.level)
        if blockKey == nil and loaderPoint ~= nil then
            blockKey = wrench.getAutoLoaderBlock(vehicle, loaderPoint)
        end
    end
    if blockKey ~= nil then
        local text = g_i18n.hasText ~= nil and g_i18n:hasText(blockKey) and g_i18n:getText(blockKey) or blockKey
        return vehicle, false, text, "auto"
    end
    return vehicle, true, nil, "auto"
end

-- The wrench works while it scans a zone, runs auto-inspection, or looks at a filter point.
function wrench.updateWork()
    local inspected = nil
    if wrench.level ~= nil and vehicle ~= nil then
        if wrench.scan ~= nil then
            inspected = wrench.scan.vehicle
        elseif wrench.autoScan ~= nil then
            inspected = wrench.autoScan.vehicle
        elseif fluidInspection ~= nil and not fluidInspection.dismantling
            and ADS_Config.SERVICE_POINTS.WRENCH_WORK_POINTS[fluidInspection.key] == true then
            inspected = vehicle
        end
    end
    if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.localInspectionWork ~= inspected then
        ADS_PlayerWorkshop.setLocalInspectionWork(inspected)
    end
end

function wrench.isMiniGameActive()
    return ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isMiniGameActive ~= nil
        and ADS_PlayerWorkshop.isMiniGameActive()
end

-- Manual work anchors Cancel to the component. Otherwise it replaces the
-- cart under the vehicle marker and requires that marker to be visible.
function wrench.getCancelTarget(order)
    if wrench.tool == nil or wrench.repair ~= true or vehicle == nil or vehicle.isDeleted
        or manualInspectionVehicle ~= vehicle or (order == nil and not points.inspection.visible)
        or ADS_Maintenance == nil or ADS_Workshop == nil then
        return nil
    end
    order = order or (vehicle.getWorkOrder ~= nil and vehicle:getWorkOrder())
        or ADS_Maintenance.getWorkOrder(vehicle)
    if order == nil or order.status ~= ADS_Maintenance.WORK_ORDER_STATUS.RUNNING then
        return nil
    end
    local farmId = g_currentMission ~= nil and g_currentMission:getFarmId() or nil
    if farmId == nil or farmId == FarmManager.SPECTATOR_FARM_ID then
        return nil
    end
    if farmId ~= ADS_Workshop.getServiceFarmId(vehicle, order)
        and not (order.mechanicFarmId == farmId and ADS_Workshop.hasServicePartner(vehicle, farmId)) then
        return nil
    end
    return vehicle, order.id or 0
end

function wrench.cancelWork(target, orderId)
    wrench.pendingRepair = nil
    if ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.cancelWorkOrderNow ~= nil
        and ADS_WorkshopDialog.cancelWorkOrderNow(target, nil, orderId) then
        wrench.reportAt = 0
        playMenuSound("select")
    else
        M.playDenied()
    end
end

-- ==========================================================
--                     VEHICLE TOOL BOX
-- ==========================================================

local function getBoxConfig()
    return ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX
end

local function getBoxProgress()
    if boxWheel.transitionAt == nil then return 0 end
    local progress = getWheelProgress(g_time - boxWheel.transitionAt)
    return boxWheel.expanded and progress or 1 - progress
end

local function setBoxExpanded(expanded)
    if expanded == (boxWheel.expanded == true) then return end
    local progress = getBoxProgress()
    boxWheel.expanded = expanded
    boxWheel.transitionAt = g_time - ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * (expanded and progress or 1 - progress)
end

-- Count the actual menu slots, including legacy tools and only the accessible compartment.
function pointLook.setStorageOptions(state, options)
    state.options = options
    if options == nil or #options == 0 then return end
    local used, count = 0, #options
    for _, option in ipairs(options) do
        if not option.empty then used = used + 1 end
    end
    state.used = used
    state.countText = string.format("%d/%d", used, count)
    state.freeText = string.format(g_i18n:getText("ads_inv_note_free"), count - used)
end

local function refreshBoxOptions(target, player)
    pointLook.setStorageOptions(boxWheel, ADS_VehicleToolBox.getMenuOptions(target, player))
    boxWheel.nextRefresh = g_time + getBoxConfig().MENU_REFRESH_MS
end

-- The inspection wheel folds first; the box wheel then unfolds in its place.
local function openBoxWheel(target, player)
    boxWheel = {vehicle = target, player = player, expanded = true,
        transitionAt = g_time + inspectionWheel.progress * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS}
    refreshBoxOptions(target, player)
end

local function isBoxWheelShown()
    return boxWheel.vehicle ~= nil and boxWheel.vehicle == vehicle and getBoxProgress() > 0
end

local function updateBoxWheel(player, point)
    if boxWheel.vehicle == nil then return end
    if boxWheel.vehicle ~= vehicle or boxWheel.player ~= player or vehicle == nil or vehicle.isDeleted
        or not point.visible or not point.withinReach then
        boxWheel = {}
        return
    end
    local dx, dy = getCaseAim(point.x, point.y)
    local radius = math.sqrt(dx * dx + dy * dy)
    if boxWheel.expanded and radius > CASE_WHEEL_DIAMETER * 0.55 then setBoxExpanded(false) end
    local progress = getBoxProgress()
    if not boxWheel.expanded and progress == 0 then
        boxWheel = {}
        return
    end
    if g_time >= (boxWheel.nextRefresh or 0) then refreshBoxOptions(vehicle, player) end
    boxWheel.choice = nil
    local options = boxWheel.options or {}
    if boxWheel.expanded and progress > 0.20 and #options > 0 then
        local scale = getWheelVisuals(progress)
        boxWheel.choice = getWheelChoice(dx, dy, radius, CASE_WHEEL_DIAMETER * scale, #options)
    end
    -- The hub is a "Back" button to the vehicle's radial menu.
    boxWheel.back = boxWheel.expanded and progress > 0.20 and boxWheel.choice == nil
        and radius <= CASE_WHEEL_DIAMETER * getWheelVisuals(progress) * CASE_SECTOR_INNER
    updateMenuHover(boxWheel, vehicle, boxWheel.back and "back" or boxWheel.choice)
end

local function updateBoxTransfer(player)
    local transfer = boxTransfer
    if transfer == nil then return end
    local free = player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
    if (transfer.returning and free) or (not transfer.returning and not free
        and ADS_VehicleToolBox.getHeldItem(player) == transfer.item) then
        boxTransfer = nil
        -- A taken item must not go straight back in while the crosshair still rests on the marker.
        if not transfer.returning then storeMarker.needsRelease = true end
        if ADS_Audio ~= nil then ADS_Audio.play2D(transfer.returning and "ui.toolCase.return" or "ui.toolCase.take") end
    elseif g_time >= transfer.expiresAt or transfer.vehicle.isDeleted then
        boxTransfer = nil
    end
end

-- The store marker sits where the inspection marker does, at most at eye height.
local function getStoreAnchor(target, player)
    local offset = ADS_ServicePoints.getInspectionOffset(target)
    if offset == nil then return nil end
    local x, y, z = ADS_ServicePoints.getOffsetPosition(target, offset)
    local _, eyeY = player:getLookRay()
    if eyeY ~= nil then y = math.min(y, eyeY) end
    return x, y, z
end

local function projectStoreAnchor(target, player, camera)
    local x, y, z = getStoreAnchor(target, player)
    if x == nil then return end
    local sx, sy = pointLook.project(camera, x, y, z)
    if sx ~= nil then return sx, sy, x, y, z end
end

function pointLook.canStoreInto(candidate, player)
    if not hasToolBox(candidate) then return false end
    local _, text = ADS_VehicleToolBox.getStoreChoice(candidate, player)
    return text ~= nil
end

function pointLook.storeAim(candidate, player, camera, bestAim)
    local x, y, z = getStoreAnchor(candidate, player)
    if x ~= nil then return pointLook.markerAim(candidate, camera, x, y, z, bestAim) end
end

function pointLook.canCancelEvacuation(candidate)
    return ADS_Evacuation.canCancel(candidate, g_currentMission:getFarmId())
end

M.evacuationLook = {}
function M.getCancelEvacuationTarget(player, camera)
    if ADS_Evacuation == nil or not ADS_Evacuation.hasPending() then
        M.evacuationLook.target = nil
        return nil
    end
    local look = M.evacuationLook
    if look.player ~= player then
        -- Use the live order lookup (including the server key on clients).
        -- canCancel still validates the farm and vehicle after the range check.
        look = {player = player, nearbyFilter = ADS_Evacuation.getPending}
        M.evacuationLook = look
    end
    local config = ADS_Config.SERVICE_POINTS
    if g_time >= (look.nextLook or 0) then
        look.nextLook = g_time + config.LOOK_INTERVAL_MS
        pointLook.select(look, player, camera, pointLook.canCancelEvacuation, pointLook.storeAim,
            getBoxConfig().MARKER_AIM_RADIUS, nil, config.DISPLAY_DISTANCE + 2)
    end
    if look.target ~= nil and pointLook.canCancelEvacuation(look.target) then return look.target end
end

local function updateStoreMarker(player)
    updateBoxTransfer(player)
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then
        storeMarker.visible, storeMarker.focused = false, false
        return
    end
    local evacuationTarget = M.getCancelEvacuationTarget(player, camera)
    local cancelTarget, cancelWorkOrderId
    if evacuationTarget == nil then
        cancelTarget, cancelWorkOrderId = wrench.getCancelTarget()
    end
    local cartTarget
    if evacuationTarget == nil and cancelTarget == nil and wrench.repair and wrench.tool == player:getHeldHandTool()
        and vehicle ~= nil and manualInspectionVehicle == vehicle and points.inspection.visible then
        cartTarget = vehicle
    end
    local autoTarget, autoEnabled, autoWarning, autoMode
    if evacuationTarget == nil and cancelTarget == nil and cartTarget == nil then
        autoTarget, autoEnabled, autoWarning, autoMode = wrench.getAutoInspectTarget(player)
    end
    local overrideTarget = evacuationTarget or cancelTarget or cartTarget or autoTarget
    if overrideTarget == nil then
        local _, _, mode = ADS_VehicleToolBox.getHeldItem(player)
        if mode == nil or boxTransfer ~= nil then
            local needsRelease = storeMarker.needsRelease
            storeMarker = {needsRelease = needsRelease}
            pointLook.store = {}
            return
        end
    end
    if storeMarker.player ~= player or (storeMarker.showCart == true) ~= (cartTarget ~= nil) then
        storeMarker = {player = player, needsRelease = storeMarker.needsRelease}
    end
    storeMarker.visible, storeMarker.focused = false, false
    storeMarker.cancelWorkOrderId = cancelWorkOrderId
    -- An open tool case keeps the hand; its return marker comes first.
    if M.getOpenCase(player) ~= nil then return end
    local config = ADS_Config.SERVICE_POINTS
    if evacuationTarget ~= nil then
        if storeMarker.target ~= evacuationTarget or not storeMarker.cancelEvacuation then
            storeMarker.nextProbe = 0
            storeMarker.halfWidth, storeMarker.height = nil, nil
        end
        storeMarker.target = evacuationTarget
        storeMarker.cancelEvacuation, storeMarker.cancelWork, storeMarker.autoInspect = true, false, false
        storeMarker.autoMode, storeMarker.warning = nil, nil
        storeMarker.enabled = true
        storeMarker.text = g_i18n:getText("ads_evacuation_cancel")
    elseif cancelTarget ~= nil then
        if storeMarker.target ~= cancelTarget or not storeMarker.cancelWork then
            storeMarker.nextProbe = 0
            storeMarker.halfWidth, storeMarker.height = nil, nil
        end
        storeMarker.target = cancelTarget
        storeMarker.cancelEvacuation = false
        storeMarker.cancelWork, storeMarker.autoInspect, storeMarker.autoMode = true, false, nil
        storeMarker.enabled = true
        storeMarker.text = g_i18n:getText("ads_ws_cancel_work")
        storeMarker.warning = nil
    elseif cartTarget ~= nil then
        if storeMarker.target ~= cartTarget then
            storeMarker.nextProbe = 0
            storeMarker.halfWidth, storeMarker.height = nil, nil
            storeMarker.target, storeMarker.text = cartTarget, g_i18n:getText("ads_parts_button")
        end
        storeMarker.showCart, storeMarker.enabled = true, true
    elseif autoTarget ~= nil then
        local textKey = autoMode == "stop" and "ads_self_repair_stop_work"
            or (autoMode == "report" and "ads_wrench_view_report" or "ads_wrench_auto_inspect")
        local nextText = g_i18n:getText(textKey)
        if storeMarker.target ~= autoTarget or not storeMarker.autoInspect or storeMarker.text ~= nextText then
            storeMarker.nextProbe = 0
            storeMarker.halfWidth, storeMarker.height = nil, nil
        end
        storeMarker.target = autoTarget
        storeMarker.cancelEvacuation = false
        storeMarker.cancelWork, storeMarker.autoInspect, storeMarker.autoMode = false, true, autoMode
        storeMarker.enabled = autoEnabled == true
        storeMarker.text = nextText
        storeMarker.warning = autoWarning
    else
        if storeMarker.cancelEvacuation or storeMarker.cancelWork or storeMarker.autoInspect then
            storeMarker.cancelEvacuation = false
            storeMarker.cancelWork, storeMarker.autoInspect, storeMarker.autoMode = false, false, nil
            storeMarker.nextLook = 0
            storeMarker.target = nil
            storeMarker.text = nil
            storeMarker.warning = nil
            storeMarker.halfWidth, storeMarker.height = nil, nil
        end
        if pointLook.store.player ~= player then
            -- Leave seller queries and disabled-choice labels to nearby vehicles.
            pointLook.store = {player = player, nearbyFilter = ADS_VehicleToolBox.isEligible}
        end
        if g_time >= (storeMarker.nextLook or 0) then
            storeMarker.nextLook = g_time + config.LOOK_INTERVAL_MS
            local target = pointLook.select(pointLook.store, player, camera, pointLook.canStoreInto, pointLook.storeAim,
                getBoxConfig().MARKER_AIM_RADIUS, nil, config.DISPLAY_DISTANCE + 2)
            if target ~= storeMarker.target then storeMarker.nextProbe = 0 end
            storeMarker.target = target
            if target ~= nil then
                storeMarker.enabled, storeMarker.text, storeMarker.warning = ADS_VehicleToolBox.getStoreChoice(target, player)
            end
        end
    end
    local target = storeMarker.target
    if target == nil or target.isDeleted or storeMarker.text == nil then return end
    local sx, sy, x, y, z = projectStoreAnchor(target, player, camera)
    if sx == nil then return end
    storeMarker.worldX, storeMarker.worldY, storeMarker.worldZ = x, y, z
    storeMarker.drop = 0
    -- With the wrench or manual inspection mode the vehicle marker sits at the same anchor:
    -- the pill goes below it (and below its Back button in manual mode), waiting while the wheel is open.
    if (wrench.tool ~= nil or storeMarker.autoInspect) and target == vehicle and points.inspection.visible then
        if inspectionWheel.progress > 0 then return end
        local drop = STYLE.MAIN_DIAMETER * STYLE.MAIN_RING_SCALE * 0.5 + STYLE.PILL_GAP + STYLE.PILL_HEIGHT * 0.5
        if manualInspectionVehicle == vehicle then drop = drop + STYLE.PILL_HEIGHT * 0.85 + STYLE.PILL_GAP end
        storeMarker.drop = drop
        sy = sy - drop
    end
    if g_time >= (storeMarker.nextProbe or 0) then
        local cx, cy, cz = getWorldTranslation(camera)
        storeMarker.occluded = isOccluded(target, cx, cy, cz, x, y, z)
        storeMarker.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if storeMarker.occluded then return end
    -- The button is a pill: aim at its drawn rectangle (a marker-sized circle before its first draw).
    local dx, dy = getCaseAim(sx, sy)
    local aimed
    if storeMarker.halfWidth ~= nil then
        aimed = math.abs(dx) <= storeMarker.halfWidth * g_screenAspectRatio
            and math.abs(dy) <= storeMarker.height * 0.5
    else
        aimed = dx * dx + dy * dy <= (CASE_MARKER_DIAMETER * 0.5) ^ 2
    end
    if not aimed then storeMarker.needsRelease = false end
    storeMarker.x, storeMarker.y, storeMarker.visible = sx, sy, true
    local px, py, pz = getWorldTranslation(player.rootNode)
    local useDistance = storeMarker.cancelEvacuation and config.DISPLAY_DISTANCE or config.INSPECTION_USE_DISTANCE
    if storeMarker.autoInspect and storeMarker.autoMode == "auto" and wrench.level ~= nil then
        useDistance = ADS_PlayerWorkshop.getWorkZone()
    end
    local distance = pointLook.bodyDistance(target, px, py, pz)
    storeMarker.focused = aimed and not storeMarker.needsRelease and distance <= useDistance
    storeMarker.nearby = distance <= useDistance + config.CONE_PREVIEW_MARGIN
    local hoverKind = storeMarker.cancelEvacuation and "cancelEvacuation" or storeMarker.cancelWork and "cancel"
        or (storeMarker.showCart and "cart") or (storeMarker.autoInspect and (storeMarker.autoMode or "auto") or "store")
    updateMenuHover(storeMarker, target, storeMarker.focused and hoverKind or nil)
end

local function getBoxChoiceText(player)
    if boxTransfer ~= nil then return nil end
    if boxWheel.vehicle ~= nil and boxWheel.player == player then
        if boxWheel.expanded and boxWheel.back then return g_i18n:getText(BACK_LABEL) end
        if not boxWheel.expanded or boxWheel.choice == nil then return nil end
        local option = boxWheel.options ~= nil and boxWheel.options[boxWheel.choice] or nil
        return option ~= nil and option.enabled and option.text or nil
    end
    if storeMarker.visible and not storeMarker.coveredAtReticle and storeMarker.focused and storeMarker.enabled and storeMarker.player == player then
        return storeMarker.text
    end
end

--- A refused take has no hand transfer to wait for. Refresh the matching
--- wheel on its next update, even if its regular refresh timer has not run.
function M.onToolBoxSlotChanged(target)
    if target == nil then return end
    if pendingTransfer ~= nil and pendingTransfer.target == target and not pendingTransfer.returning then
        pendingTransfer = nil
    end
    if boxTransfer ~= nil and boxTransfer.vehicle == target and not boxTransfer.returning then
        boxTransfer = nil
    end
    if airGun.pending ~= nil and airGun.pending.vehicle == target then airGun.pending = nil end
    if caseWheel.target == target then
        caseWheel.options, caseWheel.choice, caseWheel.nextRefresh = nil, nil, nil
    end
    if boxWheel.vehicle == target then
        boxWheel.options, boxWheel.choice, boxWheel.nextRefresh = nil, nil, nil
    end
end

local function selectBoxChoice(player)
    if boxTransfer ~= nil then return end
    local timeout = g_time + getBoxConfig().TRANSFER_TIMEOUT_MS
    if boxWheel.vehicle ~= nil and boxWheel.player == player then
        if boxWheel.expanded and boxWheel.back then
            -- Back: the box folds and the vehicle's radial menu unfolds again under the aim.
            setBoxExpanded(false)
            inspectionWheel.needsRelease = false
            playMenuSound("select")
            return
        end
        if not boxWheel.expanded or boxWheel.choice == nil then return end
        local target, slot = boxWheel.vehicle, boxWheel.choice
        local option = boxWheel.options ~= nil and boxWheel.options[slot] or nil
        if option == nil or not option.enabled or not ADS_VehicleToolBox.request(target, slot, option.item) then
            M.playDenied()
            return
        end
        -- Taking a tool out of the vehicle box: the equip sound instead of the menu select.
        playMenuSound("equip")
        boxTransfer = {vehicle = target, returning = false, item = option.item, expiresAt = timeout}
        setBoxExpanded(false)
        updateBoxTransfer(player)
        return
    end
    if storeMarker.visible and not storeMarker.coveredAtReticle and storeMarker.focused and storeMarker.enabled and storeMarker.player == player then
        local target = storeMarker.target
        if storeMarker.cancelEvacuation then
            storeMarker.focused, storeMarker.needsRelease = false, true
            ADS_EvacuationEvent.send(target)
            playMenuSound("select")
            return
        end
        if storeMarker.cancelWork then
            storeMarker.focused = false
            wrench.cancelWork(target, storeMarker.cancelWorkOrderId)
            return
        end
        if storeMarker.showCart then
            storeMarker.focused, storeMarker.needsRelease = false, true
            local tool = wrench.tool
            if wrench.repair and target == manualInspectionVehicle and tool == player:getHeldHandTool()
                and ADS_PartsDialog.showRepairCart(target) then
                wrench.cartReturn = {player = player, tool = tool, vehicle = target}
                wrench.cartFeedback = nil
                playMenuSound("select")
            else
                M.playDenied()
            end
            return
        end
        if storeMarker.autoInspect then
            storeMarker.focused = false
            if storeMarker.autoMode == "stop" then
                wrench.stopAutoScan()
                playMenuSound("select")
            elseif storeMarker.autoMode == "report" then
                if manualPoints.isPreShiftMode() then
                    if ADS_InspectionDialog ~= nil and ADS_InspectionDialog.show ~= nil then
                        if #getManualPointKeys(target) == 1 then manualPoints.finishImplementInspection(target) end
                        ADS_InspectionDialog.show(target)
                        playMenuSound("select")
                    else
                        M.playDenied()
                    end
                elseif ADS_WorkshopDialog ~= nil and ADS_WorkshopDialog.show ~= nil then
                    ADS_WorkshopDialog.show(target, AdvancedDamageSystem.WORKSHOP.PLAYER)
                    playMenuSound("select")
                else
                    M.playDenied()
                end
            elseif wrench.startAutoScan(target, player) then
                playMenuSound("select")
            else
                M.playDenied()
            end
            return
        end
        if not ADS_VehicleToolBox.request(target, ADS_VehicleToolBox.ACTION_STORE) then
            M.playDenied()
            return
        end
        -- Storing has the tool box's own return sound; no menu select on top.
        boxTransfer = {vehicle = target, returning = true, expiresAt = timeout}
        storeMarker.focused = false
        updateBoxTransfer(player)
    end
end

-- Skip bounds transforms for unrelated vehicles. External tanks can have
-- holders without a locker, and tri-wall pallets have a locker without fluids.
function pointLook.isSkidCandidate(station)
    return (ADS_FieldServiceSkid.isFluidStation ~= nil and ADS_FieldServiceSkid.isFluidStation(station))
        or ADS_VehicleToolBox.isLocker(station)
end

function pointLook.canUseSkid(station, player)
    -- Equipment on other sides stays usable while a truck's locker is closed.
    if ADS_FieldServiceSkid.isFluidStation ~= nil and ADS_FieldServiceSkid.isFluidStation(station)
        and (not ADS_FieldServiceSkid.isStation(station) or ADS_FieldServiceSkid.isDailyServiceStation(station)
            or (ADS_FieldServiceSkid.isServiceBody ~= nil and ADS_FieldServiceSkid.isServiceBody(station))) then
        return ADS_FieldServiceSkid.canUseSupply(station, player)
    end
    return ADS_VehicleToolBox.getLockerDisplayMarker(station, player, true) ~= nil
end

function pointLook.skidAim(station, player, camera, bestAim)
    local best
    local marker = ADS_VehicleToolBox.getLockerDisplayMarker(station, player)
    if marker ~= nil then
        local x, y, z = getWorldTranslation(marker)
        best = pointLook.markerAim(station, camera, x, y, z, bestAim)
        bestAim = best or bestAim
    end
    local mounts = ADS_FieldServiceSkid.getHolderPoints(player, station, true)
    for _, point in ipairs(mounts or {}) do
        local aim = pointLook.markerAim(station, camera, point.x, point.y, point.z, bestAim)
        if aim ~= nil then best, bestAim = aim, aim end
    end
    return best
end

function pointLook.getSkidTarget(player)
    if ADS_FieldServiceSkid == nil or player.rootNode == nil or player.rootNode == 0 then return nil end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return nil end
    local look = pointLook.holder
    if look.player ~= player then
        look = {player = player, nearbyFilter = pointLook.isSkidCandidate}
        pointLook.holder = look
    end
    local config = ADS_Config.SERVICE_POINTS
    if g_time >= (look.nextLook or 0) then
        look.nextLook = g_time + config.LOOK_INTERVAL_MS
        pointLook.select(look, player, camera, pointLook.canUseSkid, pointLook.skidAim, config.VEHICLE_AIM_RADIUS)
    end
    return look.target
end

function pointLook.vehicleWheelActive()
    return inspectionWheel.expanded or wrench.component ~= nil or wrench.zonePoint ~= nil
end

function M.hasExclusiveWheel(player)
    return (pickup.heaterWheel ~= nil and pickup.player == player) or pointLook.vehicleWheelActive()
        or wrench.isMiniGameActive() or (boxWheel.vehicle ~= nil and boxWheel.player == player)
        or M.getOpenCase(player) ~= nil
end

function M.updateCase(player)
    if not isHandsEnabled() then
        if pendingTransfer ~= nil and player ~= nil then updatePendingTransfer(player) end
        return
    end
    if ADS_ToolCase == nil or player == nil or not player.isControlled or player:getIsInVehicle()
        or g_gui:getIsGuiVisible() then
        M.clearCase()
        storeMarker = {}
        pointLook.store, pointLook.holder = {}, {}
        return
    end
    -- This input pass runs before the wrench update. Finish transfers, but
    -- never register a second primary action behind the component controls.
    if wrench.isMiniGameActive() or pickup.heaterWheel or pointLook.vehicleWheelActive() then
        if boxTransfer ~= nil then updateBoxTransfer(player) end
        if pendingTransfer ~= nil then updatePendingTransfer(player) end
        M.clearCase()
        if boxWheel.vehicle ~= nil then boxWheel = {} end
        storeMarker.visible, storeMarker.focused = false, false
        return
    end
    if ADS_VehicleToolBox ~= nil then updateStoreMarker(player) end
    updatePendingTransfer(player)
    local held = player:getHeldHandTool() or (player:getAreHandsHoldingObject() and true or nil)
    local animating = caseWheel.expanded or getCaseProgress() > 0
    local awaiting = pendingTransfer ~= nil and pendingTransfer.target == caseWheel.target
    local returning = held ~= nil and (caseWheel.returnAction ~= nil or caseWheel.options ~= nil)
    local retaining = caseWheel.player == player and (animating or awaiting or returning)
    local skid = pointLook.getSkidTarget(player)
    local target = retaining and caseWheel.target or ADS_ToolCase.getAimedCase(player, true) or skid
    if ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isLocker(target) and target ~= skid then target = skid end
    local sx, sy, x, y, z, reachable, marker, gap, previewOnly = getCaseProjection(target, player)
    if retaining and not animating and sx ~= nil then
        local dx, dy = getCaseAim(sx, sy)
        if dx * dx + dy * dy > (CASE_WHEEL_DIAMETER * 0.55)^2 then
            target = ADS_ToolCase.getAimedCase(player, true) or skid
            sx, sy, x, y, z, reachable, marker, gap, previewOnly = getCaseProjection(target, player)
        end
    end
    if sx == nil then
        M.clearCase()
        return
    end
    if target ~= caseWheel.target or player ~= caseWheel.player then
        M.clearCase()
        caseWheel.target, caseWheel.player = target, player
    end
    if marker ~= caseWheel.marker or caseWheel.previewOnly ~= previewOnly then
        caseWheel.previewOnly, caseWheel.nextRefresh = previewOnly, nil
        caseWheel.marker = marker
        if ADS_FieldServiceSkid ~= nil and ADS_FieldServiceSkid.isDailyServiceStation ~= nil
            and ADS_FieldServiceSkid.isDailyServiceStation(target) then
            caseWheel.options, caseWheel.nextRefresh = nil, nil
            caseWheel.pillHalfWidth, caseWheel.pillHeight = nil, nil
        end
    end
    local wasExpanded = caseWheel.expanded
    caseWheel.worldX, caseWheel.worldY, caseWheel.worldZ = x, y, z
    caseWheel.nearby = reachable or gap == nil or gap <= ADS_Config.SERVICE_POINTS.CONE_PREVIEW_MARGIN
    caseWheel.x, caseWheel.y, caseWheel.choice, caseWheel.returnFocused = sx, sy, nil, false
    local dx, dy = getCaseAim(sx, sy)
    local radius = math.sqrt(dx * dx + dy * dy)
    -- Holding an item the marker is the return button: aim at its drawn pill (see drawCase).
    local aimedAtMarker
    if held ~= nil and caseWheel.pillHalfWidth ~= nil then
        aimedAtMarker = math.abs(dx) <= caseWheel.pillHalfWidth * g_screenAspectRatio
            and math.abs(dy) <= caseWheel.pillHeight * 0.5
    else
        aimedAtMarker = radius <= STYLE.getCaseMarkerDiameter(target) * 0.5
    end
    local canExpand = reachable and held == nil and pendingTransfer == nil
        and (aimedAtMarker or (caseWheel.expanded == true and radius <= CASE_WHEEL_DIAMETER * 0.55))
    setCaseExpanded(canExpand)

    local refresh = caseWheel.nextRefresh == nil or g_time >= caseWheel.nextRefresh or caseWheel.held ~= held
    if refresh then
        local camera = g_cameraManager:getActiveCamera()
        if camera == nil or camera == 0 then
            M.clearCase()
            return
        end
        local cx, cy, cz = getWorldTranslation(camera)
        if isOccluded(target, cx, cy, cz, x, y, z) then
            M.clearCase()
            return
        end
        caseWheel.held = held
        if previewOnly then
            caseWheel.returnAction, caseWheel.returnText = nil, nil
        else
            caseWheel.returnAction, caseWheel.returnText = ADS_ToolCase.getReturnChoice(target, player)
        end
        caseWheel.nextRefresh = g_time + ADS_Config.HAND_TOOLS.TOOL_CASE.MENU_REFRESH_MS
    end
    if canExpand and (refresh or not wasExpanded or caseWheel.options == nil) then
        pointLook.setStorageOptions(caseWheel, ADS_ToolCase.getMenuOptions(target, player))
    end
    local progress = getCaseProgress()
    caseWheel.returnFocused = reachable and progress == 0 and aimedAtMarker
        and caseWheel.returnAction ~= nil and pendingTransfer == nil
    if canExpand and not wasExpanded and caseWheel.options ~= nil and #caseWheel.options > 0 then
        playMenuSound("open")
    end
    if canExpand and progress > 0.20 then
        local scale = getWheelVisuals(progress)
        local diameter = CASE_WHEEL_DIAMETER * scale
        caseWheel.choice = getWheelChoice(dx, dy, radius, diameter, caseWheel.options ~= nil and #caseWheel.options or 0)
    end
    updateMenuHover(caseWheel, target, caseWheel.returnFocused and "return" or caseWheel.choice)
end

function M.getOpenCase(player)
    if (caseWheel.expanded or getCaseProgress() > 0 or caseWheel.returnFocused)
        and caseWheel.player == player and not g_gui:getIsGuiVisible()
        and ADS_ToolCase.getMarker(caseWheel.target, player) ~= nil then
        return caseWheel.target
    end
end

--- Keep the aimed bank while the wheel opens or closes. Daily also uses this
--- while focusing a store action or confirming a pending transfer.
function M.isCaseWheelOpenOn(target, player, includeItemActions)
    if target == nil or caseWheel.target ~= target or caseWheel.player ~= player then return false end
    return caseWheel.expanded == true or getCaseProgress() > 0
        or (includeItemActions == true and (caseWheel.returnFocused == true
            or (pendingTransfer ~= nil and pendingTransfer.target == target)))
end

function M.getCaseChoice(player)
    if wrench.isMiniGameActive() then return nil end
    if M.getOpenCase(player) == nil then
        return ADS_VehicleToolBox ~= nil and getBoxChoiceText(player) or nil
    end
    if caseWheel.returnFocused then return caseWheel.returnText end
    local choice = caseWheel.choice ~= nil and caseWheel.options ~= nil and caseWheel.options[caseWheel.choice]
    if choice and choice.enabled and caseWheel.expanded then return choice.text end
end

--- Bare-hands click on a dimmed sector of the open tool case or vehicle tool box wheel.
--- Such a click has no input action of its own; the hands' primary action asks here.
function M.isDeniedCaseChoice(player)
    if M.getOpenCase(player) ~= nil then
        if caseWheel.returnFocused or not caseWheel.expanded or caseWheel.choice == nil then return false end
        local option = caseWheel.options ~= nil and caseWheel.options[caseWheel.choice] or nil
        return option ~= nil and not option.enabled
    end
    if boxTransfer == nil and boxWheel.vehicle ~= nil and boxWheel.player == player
        and boxWheel.expanded and boxWheel.choice ~= nil then
        local option = boxWheel.options ~= nil and boxWheel.options[boxWheel.choice] or nil
        return option ~= nil and not option.enabled
    end
    return false
end

function M.selectCaseChoice(player)
    if wrench.isMiniGameActive() then return end
    local case = M.getOpenCase(player)
    if case == nil and ADS_VehicleToolBox ~= nil then
        selectBoxChoice(player)
        return
    end
    if case == nil or pendingTransfer ~= nil then return end
    local action, item
    local returning = caseWheel.returnFocused
    if returning then
        local _
        action, _, item = ADS_ToolCase.getReturnChoice(case, player)
    elseif caseWheel.expanded and caseWheel.choice ~= nil and player:getHeldHandTool() == nil then
        local option = caseWheel.options ~= nil and caseWheel.options[caseWheel.choice]
        if option and option.enabled then action, item = caseWheel.choice, option.item end
    end
    if action == nil or not ADS_ToolCase.request(case, action, item) then
        if returning or caseWheel.choice ~= nil then M.playDenied() end
        return
    end
    -- Play the case transfer sound once the item has reached its destination.
    if not returning then playMenuSound("equip") end
    pendingTransfer = {target = case, action = action, returning = returning, item = item,
        expiresAt = g_time + ADS_Config.HAND_TOOLS.TOOL_CASE.MENU_TRANSFER_TIMEOUT_MS}
    setCaseExpanded(false)
    caseWheel.nextRefresh = nil
    updatePendingTransfer(player)
end

-- The centre uses the vehicle bounds. A header can have a separate approach
-- behind its frame. Other points use the same world anchor as the visible icon.
function pointLook.getReachDistance(point, px, py, pz)
    if point.key == "inspection" then
        local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
        if distance ~= nil then return distance end
    end
    local x, y, z = point.worldX, point.worldY, point.worldZ
    local reach = point.drainOffset
    if point.offset.headerReach and reach ~= nil and reach ~= point.offset then
        x, y, z = ADS_ServicePoints.getOffsetPosition(point.greaseVehicle or vehicle, reach)
    end
    return math.sqrt((x - px)^2 + (y - py)^2 + (z - pz)^2)
end

-- Only the display pass supplies a margin. An exterior approach has its own
-- horizontal and vertical limits, even when the icon is deep inside the body.
function pointLook.isWithinReach(point, px, py, pz, margin)
    local config = ADS_Config.SERVICE_POINTS
    local offset, reach = point.offset, point.drainOffset
    local owner = point.greaseVehicle or vehicle
    if offset.onBodyPanel or offset.exteriorSide ~= nil or (M.drainHoseMode and point.key ~= "inspection")
        or (serviceTool ~= nil and pourFluidKey == nil) then
        -- Pouring keeps the shorter distance that the server checks.
        return ADS_ServicePoints.isDrainWithinReach(owner, reach or offset, px, py, pz,
            pourFluidKey ~= nil and config.FLUID_ACCESS.POUR_DISTANCE or nil, margin)
    end
    local distance = point.distance or pointLook.getReachDistance(point, px, py, pz)
    if pourFluidKey ~= nil then return distance <= config.FLUID_ACCESS.POUR_DISTANCE + (margin or 0) end
    local useDistance = point.key == "inspection" and config.INSPECTION_USE_DISTANCE or config.USE_DISTANCE
    if distance <= useDistance + (margin or 0) then return true end
    -- Visual tractor checks can be aimed at the part from a reachable side position.
    return reach ~= nil and reach.exteriorSide ~= nil
        and ADS_ServicePoints.isDrainWithinReach(owner, reach, px, py, pz, nil, margin)
end

local function projectPoint(point, camera, px, py, pz, checkReach)
    local config = ADS_Config.SERVICE_POINTS
    point.visible, point.withinReach = false, false
    local offset = point.offset
    local owner = point.greaseVehicle or vehicle
    if owner == nil or owner.isDeleted or offset == nil then return end
    local x, y, z = getAnchorPosition(owner, offset, point.key == "inspection")
    local sx, sy = pointLook.project(camera, x, y, z)
    if sx == nil then return end

    if g_time >= (point.nextProbe or 0) then
        local cx, cy, cz = getWorldTranslation(camera)
        local onPanel = pointLook.isHiddenByBody(offset)
        point.occluded = isOccluded(owner, cx, cy, cz, x, y, z, onPanel, nil,
            owner ~= vehicle and vehicle or nil, onPanel)
        point.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if point.occluded then return end

    point.worldX, point.worldY, point.worldZ = x, y, z
    point.distance = nil
    point.x, point.y, point.visible = sx, sy, true
    local aimX, aimY = (0.5 - sx) * g_screenAspectRatio, 0.5 - sy
    local aim = aimX^2 + aimY^2
    local aimed = aim <= config.AIM_RADIUS^2
    if aimed or checkReach or point.key == "inspection" or point == wrench.zonePoint then
        point.distance = pointLook.getReachDistance(point, px, py, pz)
        point.withinReach = pointLook.isWithinReach(point, px, py, pz)
        if aimed and point.withinReach then return aim end
    end
end

function M.getPartInstallTarget(handTool)
    if not usingPart or serviceTool ~= handTool or vehicle == nil or vehicle.isDeleted then return nil end
    local point, player = previewPoint or focus, handTool:getCarryingPlayer()
    if point == nil or player == nil or player.rootNode == nil or player.rootNode == 0 then return nil end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return nil end
    if projectPoint(point, camera, getWorldTranslation(player.rootNode)) ~= nil then return vehicle end
end

function pointLook.getFillerPoint(target, gun, includePreviews)
    local supply = ADS_FieldServiceSkid.getGunPoint(gun, target, includePreviews)
    -- A service truck can have both a supply tank and its own engine tank.
    if supply ~= nil and not supply.previewOnly and (supply.aimed or supply.slot ~= 5) then return supply end
    local engine = ADS_FieldServiceSkid.getDieselPoint(gun, target)
    if engine ~= nil and (engine.aimed or (supply and supply.previewOnly)) then return engine end
    return supply or engine
end

function M.getSkidGunPoint(handTool, aimOnly)
    if ADS_FieldServiceSkid == nil or ADS_OilBarrels == nil or not (ADS_OilBarrels.isGun(handTool)
        or ADS_Canisters.isCanisterHandTool ~= nil and ADS_Canisters.isCanisterHandTool(handTool)
            and ADS_Canisters.getHeldContentKey(handTool) ~= nil) then return nil end
    local player = handTool:getCarryingPlayer()
    if player == nil or player.rootNode == nil or player.rootNode == 0 or player:getIsInVehicle()
        or player:getHeldHandTool() ~= handTool then return nil end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return nil end
    local look = pointLook.filler
    if look.tool ~= handTool or look.player ~= player then
        look = {tool = handTool, player = player}
        pointLook.filler = look
    end
    local config = ADS_Config.SERVICE_POINTS
    if g_time >= (look.nextLook or 0) then
        look.nextLook = g_time + config.LOOK_INTERVAL_MS
        pointLook.select(look, player, camera,
            function(target) return pointLook.getFillerPoint(target, handTool) ~= nil end,
            function(target, _, _, bestAim)
                local point = pointLook.getFillerPoint(target, handTool)
                return pointLook.markerAim(target, camera, point.x, point.y, point.z, bestAim)
            end, config.VEHICLE_AIM_RADIUS)
    end
    local target = look.target
    -- A preview must not steal an actual filler or change the cached input target.
    if target == nil and not aimOnly and pointLook.holder.player == player then target = pointLook.holder.target end
    if target == nil then return nil end
    local point = pointLook.getFillerPoint(target, handTool, not aimOnly)
    if point == nil or (aimOnly and not point.aimed) then return nil end
    point.sx, point.sy = pointLook.project(camera, point.x, point.y, point.z)
    if point.sx == nil then return nil end
    M.skidGunProbe = M.skidGunProbe or {}
    local skidGunProbe = M.skidGunProbe
    if skidGunProbe.target ~= target or skidGunProbe.fillType ~= point.fillType or skidGunProbe.slot ~= point.slot
        or g_time >= (skidGunProbe.nextProbe or 0) then
        local cx, cy, cz = getWorldTranslation(camera)
        skidGunProbe.occluded = isOccluded(target, cx, cy, cz, point.x, point.y, point.z)
        skidGunProbe.target, skidGunProbe.fillType, skidGunProbe.slot = target, point.fillType, point.slot
        skidGunProbe.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if not skidGunProbe.occluded then return point end
end

--- Vehicle under the crosshair that takes the held fluid; for a drum the
--- pallet and the drum's place, for a canister or gun at a service station the
--- station and the tank's slot.
function M.getPourTarget(handTool)
    if g_gui == nil or not g_gui:getIsGuiVisible() then
        local point = M.getSkidGunPoint(handTool, true)
        if point ~= nil then return point.station or point.vehicle, point.slot end
        local pallet, drumIndex = M.getDrumPourTarget(handTool)
        if pallet ~= nil then return pallet, drumIndex end
    end
    if pourFluidKey == nil or handTool ~= serviceTool or focus == nil or vehicle == nil or vehicle.isDeleted
        or ADS_Canisters.getHeldPourKey(handTool) ~= pourFluidKey then return nil end
    local player = handTool:getCarryingPlayer()
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 or player == nil or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or g_gui:getIsGuiVisible() then return nil end
    if projectPoint(focus, camera, getWorldTranslation(player.rootNode)) ~= nil then return vehicle end
end

-- ----------------------------------------------------------
--                  VEHICLE AIR GUN WHEEL
-- ----------------------------------------------------------

function airGun.isConnectedHere()
    return airGun.using and vehicle ~= nil and adsHandTools.getAirSupplyVehicle(serviceTool) == vehicle
end

-- After a click on the outlet the point stays unfocused until the aim leaves it, so the
-- next press blows instead of undoing the connection that was just made.
function airGun.updateFocus()
    local point = points.airSupply
    if not airGun.aim.needsRelease then return end
    local dx, dy = getCaseAim(point.x or 0, point.y or 0)
    if not point.visible or math.sqrt(dx * dx + dy * dy) > CASE_WHEEL_DIAMETER * 0.55 then
        airGun.aim.needsRelease = false
    elseif focus == point then
        focus = nil
    end
end

-- A gun taken through the inspection wheel connects to that machine as soon as it is held.
function airGun.updatePending(held)
    local pending = airGun.pending
    if pending == nil then return end
    if g_time > pending.expiresAt or pending.vehicle.isDeleted then
        airGun.pending = nil
    elseif held ~= nil and adsHandTools ~= nil and adsHandTools.isVehicleAirGun(held) then
        airGun.pending = nil
        if adsHandTools.getAirSupplyVehicle(held) == nil then
            -- The outlet may be under the crosshair: it waits until the aim leaves it.
            airGun.aim.needsRelease = true
            adsHandTools.requestAirSupply(held, "airConnect", pending.vehicle)
        end
    end
end

function pointLook.isDrainHoseOwner(candidate)
    return candidate == M.drainHoseMode
end

function M.syncDrainHose(held)
    local spec = ADS_DrainHose ~= nil and ADS_DrainHose.getSpec(held) or nil
    local hose = spec ~= nil and held or nil
    if M.heldDrainHose ~= hose then
        M.clear()
        M.heldDrainHose = hose
        -- Only a hose in hand limits the search. Picking it up still uses the normal markers.
        if hose ~= nil then pointLook.service.nearbyFilter = pointLook.isDrainHoseOwner end
    end
    if hose ~= nil then
        M.drainHoseMode = spec.vehicle
        manualInspectionVehicle = spec.vehicle
    end
    return hose ~= nil
end

-- The tool prompt and the primary click must agree about the return target.
function M.isDrainHoseReturnFocused(tool)
    return tool ~= nil and tool == M.heldDrainHose and focus ~= nil
end

function M.handleDrainHoseClick(tool)
    if not M.isDrainHoseReturnFocused(tool) then return false end
    M.startAction(tool:getCarryingPlayer())
    return true
end

function wrench.projectAppliance(item, node, camera)
    if node == nil or item.isDeleted or item.markedForDeletion then return end
    return pointLook.project(camera, getWorldTranslation(node))
end

function wrench.getApplianceMount(item)
    local generator = ADS_WasteOilGenerator
    if ADS_WasteOilDelivery ~= nil and generator ~= nil and generator.instances[item] ~= nil then
        return ADS_WasteOilDelivery, ADS_WasteOilDelivery.PACK
    end
    return ADS_WallMount, "ads_wallMount_pack"
end

function wrench.findAppliances(nearby, instances, mount, player)
    for item in pairs(instances) do
        local node, reason, preview = mount.getDismantleNode(item, player, true)
        node = node or preview
        if node ~= nil and ADS_WallMount.canSeeControl(item, player, node) then
            nearby[item] = node
            if preview then
                wrench.appliancePreviews = wrench.appliancePreviews or {}
                wrench.appliancePreviews[item] = true
            elseif reason then
                wrench.applianceBlocks = wrench.applianceBlocks or {}
                wrench.applianceBlocks[item] = reason
            end
        end
    end
end

function wrench.updateAppliances(player, camera, config)
    local mount = ADS_WallMount
    if mount == nil or mount.getDismantleNode == nil then return end
    wrench.showAppliances = true
    if mount.getActiveDismantle() then return true end
    if wrench.appliancePoints == nil or g_time >= wrench.nextApplianceScan then
        local nearby = {}
        wrench.appliancePoints, wrench.nextApplianceScan = nearby, g_time + config.NEARBY_LOOK_INTERVAL_MS
        wrench.applianceBlocks, wrench.appliancePreviews = nil, nil
        wrench.findAppliances(nearby, mount.instances, mount, player)
        if ADS_WasteOilDelivery ~= nil and ADS_WasteOilGenerator ~= nil then
            wrench.findAppliances(nearby, ADS_WasteOilGenerator.instances, ADS_WasteOilDelivery, player)
        end
    end
    local bestAim, bestDepth = (CASE_MARKER_DIAMETER * 0.5)^2, math.huge
    for item, node in pairs(wrench.appliancePoints) do
        local x, y, depth = wrench.projectAppliance(item, node, camera)
        if x ~= nil and not (wrench.appliancePreviews and wrench.appliancePreviews[item]) then
            local dx, dy = getCaseAim(x, y)
            local aim = dx * dx + dy * dy
            depth = depth or 1
            if aim < bestAim or (aim == bestAim and depth < bestDepth) then
                wrench.applianceFocus, bestAim, bestDepth = item, aim, depth
            end
        end
    end
    return wrench.applianceFocus ~= nil
end

function M.update(player, held, allowFocus, pourKey)
    airGun.updatePending(held)
    wrench.applianceFocus, wrench.showAppliances = nil, false
    -- The impact wrench works the vehicle marker and the manual points like bare hands,
    -- with its own wheel and zones. Direct tool targeting remains independent of rendering.
    local wrenchTool = held ~= nil and ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isImpactWrench ~= nil
        and ADS_PlayerWorkshop.isImpactWrench(held)
        and held or nil
    -- Do not open invisible wheels or rebuild their state every frame.
    if (held == nil or wrenchTool ~= nil) and not isHandsEnabled() and wrench.autoScan == nil then
        if vehicle ~= nil or serviceTool ~= nil or wrench.tool ~= nil or M.heldDrainHose ~= nil then M.clear() end
        return
    end
    if wrenchTool ~= wrench.tool then
        M.clear()
        wrench.tool = wrenchTool
    end
    if wrenchTool ~= nil then held = nil end
    if M.syncDrainHose(held) then held = nil end
    if not player.isControlled or player:getIsInVehicle()
        or player:getAreHandsHoldingObject() or player.rootNode == nil or player.rootNode == 0 or g_gui:getIsGuiVisible() then
        M.clear()
        return
    end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then
        M.clear()
        return
    end
    local config = ADS_Config.SERVICE_POINTS
    local px, py, pz = getWorldTranslation(player.rootNode)
    if held == nil then
        local _, headY = player:getLookRay()
        if headY == nil then
            M.clear()
            return
        end
        inspectionHeadY = headY
    end
    -- Opening the parts dialog suspends player input and clears the HUD. Resume
    -- repair mode when the player returns to the same vehicle with the wrench.
    local cartReturn = wrench.cartReturn
    if cartReturn ~= nil then
        wrench.cartReturn = nil
        local target = cartReturn.vehicle
        if cartReturn.player == player and cartReturn.tool == wrenchTool and not target.isDeleted
            and canTarget(target, player) and wrench.getRepairModeBlock(target) == nil then
            local distance = ADS_Utils.getDistanceToVehicleBounds(target, px, py, pz)
            if distance ~= nil and distance <= (config.MANUAL_KEEP_DISTANCE or config.DISPLAY_DISTANCE) then
                vehicle, manualInspectionVehicle, wrench.repair = target, target, true
                wrench.component, wrench.reportAt, nextLook = nil, 0, nil
            end
        end
    end
    if previewPoint ~= nil then
        fluidInspection = nil
        updateInspectionWheelProgress()
        local point = previewPoint
        if held ~= serviceTool or not allowFocus or vehicle.isDeleted then
            M.clear()
        elseif getProgress() == nil then
            previewPoint = nil
            inspectionWheel.selectedChoice = nil
        else
            if g_time >= point.nextBlockCheck
                and not (ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.isFastenerTightening ~= nil
                    and ADS_PlayerWorkshop.isFastenerTightening()) then
                if getPointBlockKey(vehicle, player, point.key) ~= nil then
                    M.clear()
                    return
                end
                point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
            end
            local keepDistance = vehicle == manualInspectionVehicle and config.MANUAL_KEEP_DISTANCE or config.DISPLAY_DISTANCE
            if pointLook.isNearby(vehicle, px, py, pz, keepDistance) then
                projectPoint(point, camera, px, py, pz)
            else
                point.visible = false
            end
            return
        end
    end
    local miniGame = wrenchTool ~= nil and ADS_PlayerWorkshop.getMiniGameView ~= nil
        and ADS_PlayerWorkshop.getMiniGameView() or nil
    if miniGame ~= nil then
        allowFocus = false
        local activeVehicle = miniGame.vehicle
        if activeVehicle ~= nil and not activeVehicle.isDeleted
            and (vehicle ~= activeVehicle or manualInspectionVehicle ~= activeVehicle or not wrench.repair) then
            vehicle = activeVehicle
            manualInspectionVehicle = activeVehicle
            wrench.repair = true
            wrench.level = nil
            wrench.component = nil
            dismantleMode = false
            M.drainHoseMode = false
            pointKeys = getManualPointKeys(activeVehicle)
            wrench.reportAt = 0
            nextLook = nil
        end
    end
    -- Neutral storage sectors have no bound choice, but still cover the
    -- vehicle underneath. Do not start a second wheel through a gap.
    if pickup.heaterWheel or M.getOpenCase(player) ~= nil
        or (pickup.getMountFocus(player) ~= nil and not pointLook.vehicleWheelActive()) then
        allowFocus = false
    end
    if wrenchTool ~= nil and allowFocus and not pointLook.vehicleWheelActive()
        and wrench.autoScan == nil and wrench.scan == nil and fluidInspection == nil then
        if wrench.updateAppliances(player, camera, config) then allowFocus = false end
    end
    updateLook(player, held, camera, config, pourKey)
    if pointKeys == nil then return end
    -- Keep the player position paired with this frame's projected anchors.
    pointLook.px, pointLook.py, pointLook.pz = px, py, pz
    local previousFocus = focus
    local previousChoice = inspectionWheel.choice
    focus = nil
    local bestAim = math.huge
    local hideZones = wrench.hasActiveRepair()
    local miniGamePoint
    local activeZone = miniGame ~= nil and miniGame.vehicle == vehicle
        and ADS_Maintenance.getInspectionZoneId(miniGame.componentId) or nil
    for _, key in ipairs(pointKeys) do
        local point = points[key]
        if miniGame ~= nil and (not point.zone or point.zoneId ~= activeZone) then
            point.visible, point.withinReach, point.coveredAtReticle = false, false, false
        else
            local aim = projectPoint(point, camera, px, py, pz, hideZones and point.zone)
            if miniGame ~= nil and point.visible then
                miniGamePoint = point
            elseif aim ~= nil and allowFocus and not point.coveredAtReticle and not (hideZones and point.zone)
                and (aim < bestAim or (aim == bestAim and point.distance < focus.distance)) then
                focus, bestAim = point, aim
            end
        end
    end
    if fluidInspection ~= nil then
        if focus ~= fluidInspection or held ~= nil or not allowFocus then
            fluidInspection = nil
        elseif (fluidInspection.key == "implementJointLubrication" or fluidInspection.headerPoint)
            and manualPoints.getOwner(vehicle, fluidInspection.key) ~= (fluidInspection.greaseVehicle or vehicle) then
            fluidInspection = nil
        elseif getPointBlockKey(vehicle, player, fluidInspection.key) ~= nil then
            fluidInspection = nil
        elseif g_time - fluidInspection.startedAt >= (fluidInspection.lookDuration or config.MANUAL_INSPECTION_MS)
            and fluidInspection.dismantling then
            -- Dismantle hold done: the part comes off; no condition, sound or cache.
            local key = fluidInspection.key
            fluidInspection.dismantling, fluidInspection = false, nil
            if ADS_ConsumablePack.requestDismantleToHand(vehicle, key, true) then
                focus, nextLook = nil, nil
            end
        elseif g_time - fluidInspection.startedAt >= (fluidInspection.lookDuration or config.MANUAL_INSPECTION_MS) then
            manualPoints.read(vehicle, fluidInspection, fluidInspection)
            fluidInspection.inspectedAt, fluidInspection.flashAt = g_time, g_time
            -- A critical (red) reading answers with the error sound, as a red component does.
            local red = manualPoints.isRed(fluidInspection.conditionColor)
            if not (red and ADS_Audio ~= nil and ADS_Audio.play2D("ui.radial.scanError")) then
                playMenuSound("result")
            end
            storeManualResult(vehicle, fluidInspection)
            manualPoints.submitObservation(vehicle, fluidInspection.key)
            fluidInspection = nil
            if vehicle.spec_AdvancedDamageSystemImplement ~= nil
                and not manualPoints.hasPending(vehicle, getManualPointKeys(vehicle)) then
                manualPoints.finishImplementInspection(vehicle)
            end
        end
    end
    if held == nil and manualInspectionVehicle ~= nil and manualInspectionVehicle == vehicle then
        -- Manual inspection open: the centre marker is a plain "back" button, no wheel.
        -- The wheel that chose manual mode still finishes folding.
        updateInspectionWheelProgress()
        inspectionWheel.choice = nil
        if inspectionWheel.progress > 0 then focus = nil end
        local point = points.inspection
        local dx, dy = getCaseAim(point.x or 0, point.y or 0)
        if inspectionWheel.needsRelease and dx * dx + dy * dy > (CASE_WHEEL_DIAMETER * 0.55)^2 then
            inspectionWheel.needsRelease = false
        end
        if focus == point and inspectionWheel.needsRelease then focus = nil end
    elseif held == nil then
        local point = points.inspection
        local dx, dy = getCaseAim(point.x or 0, point.y or 0)
        local radius = math.sqrt(dx * dx + dy * dy)
        if inspectionWheel.progress == 0 and radius > CASE_WHEEL_DIAMETER * 0.55 then
            inspectionWheel.needsRelease = false
        end
        local expand = not inspectionWheel.needsRelease and boxWheel.vehicle == nil
            and allowFocus and point.visible and not point.coveredAtReticle and point.withinReach
            and (radius <= STYLE.MAIN_DIAMETER * STYLE.MAIN_RING_SCALE * 0.5
                or (inspectionWheel.expanded and radius <= CASE_WHEEL_DIAMETER * 0.55))
        if expand ~= inspectionWheel.expanded then
            if expand then playMenuSound("open") end
            inspectionWheel.expanded = expand
            inspectionWheel.transitionAt = g_time - (expand and inspectionWheel.progress or 1 - inspectionWheel.progress)
                * config.MENU_OPEN_MS
        end
        updateInspectionWheelProgress()
        if not inspectionWheel.expanded and inspectionWheel.progress == 0 then inspectionWheel.selectedChoice = nil end
        inspectionWheel.choice = nil
        if expand and inspectionWheel.progress > 0.20 then
            local scale = getWheelVisuals(inspectionWheel.progress)
            local diameter = CASE_WHEEL_DIAMETER * scale
            inspectionWheel.choice = getWheelChoice(dx, dy, radius, diameter, #getInspectionOptions())
        end
        if inspectionWheel.expanded then
            focus = point
        end
        if focus == point and inspectionWheel.needsRelease then focus = nil end
        updateBoxWheel(player, point)
        -- The open tool box owns the click; no point under it may take focus.
        if boxWheel.vehicle ~= nil then focus = nil end
    elseif airGun.using then
        airGun.updateFocus()
    end
    if (wrench.level ~= nil or wrench.repair) and manualInspectionVehicle ~= nil and manualInspectionVehicle == vehicle then
        if g_time >= wrench.reportAt then wrench.refresh(vehicle) end
        wrench.updateSections(allowFocus)
        wrench.updateScan(player, allowFocus)
    end
    wrench.updateAutoScan(player, allowFocus)
    local aimedBolt = wrench.updateDismantleBolts(miniGame, miniGamePoint)
    wrench.updateWork()
    local hoverChoice = focus
    if held == nil and focus == points.inspection then
        hoverChoice = inspectionWheel.choice
    end
    if focus ~= nil and focus.zone then hoverChoice = wrench.section or focus end
    if wrench.component ~= nil then
        hoverChoice = wrench.component.choice ~= nil
            and (wrench.component.buying and "tier" or "job") .. wrench.component.choice or nil
    elseif miniGame ~= nil then
        hoverChoice = M.getMiniGameAction() or (aimedBolt ~= nil and "bolt" .. aimedBolt or nil)
    end
    updateMenuHover(pointAudio, vehicle, hoverChoice)
    if focus == nil then return end
    local point = focus
    if point ~= previousFocus then point.focusAt = g_time end
    if held == nil and point.key == "inspection" and manualInspectionVehicle == vehicle then
        -- Leaving manual inspection is never locked by the engine or the vehicle status.
        point.blockKey = nil
    elseif point ~= previousFocus or (point.key == "inspection" and inspectionWheel.choice ~= previousChoice)
        or g_time >= point.nextBlockCheck then
        point.blockKey = getPointBlockKey(vehicle, player, point.key)
        point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
    end
end

local function getPointLabel(point)
    if serviceTool == nil and point.key == "inspection" and manualInspectionVehicle ~= nil
        and manualInspectionVehicle == vehicle then
        return g_i18n.hasText ~= nil and g_i18n:hasText(BACK_LABEL) and BACK_LABEL
            or (dismantleMode and "ads_service_points_dismantle_parts" or "ads_inspection_manual")
    end
    if serviceTool == nil and point.key == "inspection" then
        local option = getInspectionOptions()[inspectionWheel.choice]
        return option ~= nil and option.label or "ads_inspection_dialog_title"
    end
    if serviceTool == nil then
        if M.heldDrainHose ~= nil then return "ads_drain_hose_return" end
        if M.drainHoseMode then return "ads_drain_hose_take" end
        if dismantleMode then return "ads_inspection_action_remove" end
        if manualPoints.isFastenerAction(point.key) then return point.label end
        if point.zone then return point.title end
        -- Inspection points use the window's own titles, never the drain or filter name variants.
        if point.inspectionPoint then
            if point.harvestGrease then
                return ADS_Consumables.getConsumableNameKey(vehicle, point.key, point.title)
            end
            if point.headerPoint or M.isMowerServiceTarget(vehicle)
                or (ADS_Headers ~= nil and ADS_Headers.getProfile(vehicle) ~= nil) then
                local owner = point.greaseVehicle or vehicle
                local key = point.physicalKey or point.key
                if ADS_ServicePoints.isLubricationPointKey(key) then
                    return ADS_Consumables.getConsumableNameKey(owner, key, "ads_lubrication_point_" .. getGreaseName(key, owner))
                end
                return point.title
            end
            return point.key == "implementJointLubrication" and (point.greaseVehicle ~= nil
                or (ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader(vehicle)))
                and "ads_inspection_lubrication_loader" or point.title
        end
        -- A finding names its component only once it has been looked at.
        if point.finding then return point.conditionKey ~= nil and point.title or FINDING_UNKNOWN_TITLE end
        local defaultKey = point.key == "motorOil" and "ads_ws_consumable_motor_oil" or point.title
        return ADS_Consumables.getConsumableNameKey(vehicle, point.key, defaultKey)
    end
    if usingPart then return "ads_part_install_action" end
    if pourFluidKey ~= nil then return "ads_canister_pour" end
    if usingGrease then
        if point.harvestGrease or M.isMowerServiceTarget(point.greaseVehicle)
            or (ADS_Headers ~= nil and ADS_Headers.getProfile(point.greaseVehicle) ~= nil) then
            return "ads_ws_detail_lubricate"
        end
        return "ads_hint_lubricate_" .. getGreaseName(point.key, point.greaseVehicle)
    end
    if airGun.using then
        if airGun.isConnectedHere() then return "ads_air_gun_disconnect" end
        return "ads_air_gun_connect"
    end
    if point.filter then return ADS_FieldFilters.getActionLabel(serviceTool) end
    if usingRatchet and ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(vehicle, point.key) then
        return "ads_service_point_close_drain"
    end
    if point.key == "transmissionHydraulicOil"
        and ADS_Consumables.getConsumableNameKey(vehicle, point.key, point.title) ~= point.title then
        return "ads_service_point_drain_transmission_oil"
    end
    return point.label
end

function M.getFocus()
    local mount = not pointLook.vehicleWheelActive() and pickup.getMountFocus(g_localPlayer) or nil
    if mount ~= nil then return mount.item, nil, mount.label end
    if wrench.applianceFocus ~= nil and not pointLook.vehicleWheelActive() and g_localPlayer ~= nil and g_localPlayer:getHeldHandTool() == wrench.tool then
        local _, label = wrench.getApplianceMount(wrench.applianceFocus)
        return wrench.applianceFocus, wrench.applianceBlocks and wrench.applianceBlocks[wrench.applianceFocus], label
    end
    if focus ~= nil and not focus.coveredAtReticle and pourFluidKey == nil then
        return vehicle, focus.blockKey, getPointLabel(focus)
    end
end

--- Owner client: the vehicle and lubrication point the held grease gun aims at, or nil;
--- the block key is the HUD's last check (the gun checks the point again on press).
function M.getGreaseTarget(handTool)
    if not usingGrease or handTool == nil or serviceTool ~= handTool or focus == nil
        or vehicle == nil or vehicle.isDeleted then return nil end
    local owner = focus.greaseVehicle
    if owner == nil or owner.isDeleted or owner.isDeleting then return nil end
    if owner ~= vehicle and ADS_ImplementState.getAttachedFrontLoader(vehicle) ~= owner then return nil end
    return owner, focus.key, focus.blockKey
end

--- Owner client, from the vehicle air gun's own click: connect at the aimed outlet, or
--- disconnect from it (the blue store point puts the gun away). True when the click was the outlet's.
function M.handleAirGunClick(player, handTool)
    if not airGun.using or handTool == nil or serviceTool ~= handTool or vehicle == nil or vehicle.isDeleted
        or focus ~= points.airSupply then
        return false
    end
    local target, point = vehicle, focus
    -- No menu click on either: the coupler sound of the gun answers.
    if airGun.isConnectedHere() then
        airGun.aim.needsRelease = true
        adsHandTools.requestAirSupply(handTool, "airDisconnect", target)
        return true
    end
    local blockKey = getPointBlockKey(target, player, point.key)
    if blockKey ~= nil then
        point.blockKey = blockKey
        M.playDenied()
        return true
    end
    airGun.aim.needsRelease = true
    adsHandTools.requestAirSupply(handTool, "airConnect", target)
    return true
end

--- Owner client: the action text of the aimed outlet point for the gun's click, or nil.
function M.getAirGunActionLabel(handTool)
    if not airGun.using or serviceTool ~= handTool or focus ~= points.airSupply or vehicle == nil then return nil end
    return g_i18n:getText(getPointLabel(focus))
end

function M.startAction(player)
    -- These tools own their held actions.
    if usingGrease or airGun.using or pourFluidKey ~= nil then return end
    if usingPart and ADS_Canisters.isInstallInProgress(serviceTool) then
        ADS_Canisters.cancelInstall(serviceTool, true)
        previewPoint = nil
        return
    end
    local held = player:getHeldHandTool()
    local package = not pointLook.vehicleWheelActive() and pickup.getMountFocus(player) or nil
    if package ~= nil then
        M.activateWorldControl(player, package, package.label, held)
        return true
    end
    local appliance = wrench.applianceFocus
    if appliance ~= nil and held == wrench.tool and not pointLook.vehicleWheelActive() then
        local mount = wrench.getApplianceMount(appliance)
        local camera = g_cameraManager:getActiveCamera()
        if camera ~= nil and camera ~= 0 and not g_gui:getIsGuiVisible() then
            local node = mount.getDismantleNode(appliance, player)
            local x, y = wrench.projectAppliance(appliance, node, camera)
            if x ~= nil and ADS_WallMount.canSeeControl(appliance, player, node) then
                local dx, dy = getCaseAim(x, y)
                if dx * dx + dy * dy <= (CASE_MARKER_DIAMETER * 0.5)^2 then
                    return mount.requestDismantle(appliance, player)
                end
            end
        end
        M.playDenied()
        return
    end
    if (wrench.tool ~= nil and held == wrench.tool) or held == M.heldDrainHose then held = nil end
    if previewPoint ~= nil or focus == nil or focus.coveredAtReticle or held ~= serviceTool then return end
    local target, point = vehicle, focus
    if fluidInspection ~= nil then return end
    if serviceTool == nil and point.key == "inspection" and manualInspectionVehicle ~= nil
        and manualInspectionVehicle == target then
        -- Back: the wheel returns; results stay in the manual cache.
        playMenuSound("select")
        manualInspectionVehicle = nil
        dismantleMode = false
        M.drainHoseMode = false
        wrench.level, wrench.repair, wrench.component = nil, nil, nil
        wrench.pendingRepair, wrench.wasActiveRepair, wrench.cartFeedback = nil, nil, nil
        clearFluidInspections()
        pointKeys, nextLook = ADS_ServicePoints.HAND_KEYS, nil
        -- The wheel opens right under the cursor; the back click itself is consumed.
        inspectionWheel.needsRelease = false
        focus = nil
        return
    end
    if point.key == "inspection" and inspectionWheel.expanded and inspectionWheel.choice == nil then return end
    local blockKey = getPointBlockKey(target, player, point.key)
    if blockKey ~= nil then
        point.blockKey = blockKey
        M.playDenied()
        return
    end
    if manualPoints.isFastenerAction(point.key) then
        if ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.startFastenerTighten ~= nil
            and ADS_PlayerWorkshop.startFastenerTighten(target, usingRatchet and serviceTool or wrench.tool) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            M.playDenied()
        end
        return
    end
    if serviceTool == nil and point.key ~= "inspection" then
        if M.drainHoseMode then
            local owner = M.getDrainHoseTarget(target)
            if owner ~= nil then
                ADS_DrainHoseEvent.send(owner, point.key, M.heldDrainHose ~= nil and "return" or "take")
            end
            return
        end
        if dismantleMode then
            -- The ring fills for DISMANTLE_HOLD_MS first; looking away cancels, as a manual look.
            point.dismantling = true
            point.lookDuration = math.max(tonumber(ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS) or 0, 1)
            point.startedAt = g_time
            fluidInspection = point
            playMenuSound("select")
            return
        end
        if vehicle ~= manualInspectionVehicle then return end
        if point.zone then
            if wrench.repair then
                wrench.clickRepair(target, point)
            elseif wrench.startScan(target, point) then
                playMenuSound("select")
            else
                M.playDenied()
            end
            return
        end
        point.dismantling = false
        -- Only a changed point is looked at again: its old result is dropped and the look is full.
        if point.conditionKey ~= nil then M.invalidateFluidInspection(target, point.key) end
        point.lookDuration = wrench.level == nil and ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS
            or ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
        point.startedAt, point.inspectedAt = g_time, nil
        point.conditionKey, point.conditionColor, point.level, point.barMode = nil, nil, nil, nil
        point.details = nil
        fluidInspection = point
        playMenuSound("select")
        return
    end
    if point.key == "inspection" then
        if inspectionWheel.choice == nil then return end
        local options = getInspectionOptions()
        local option = options[inspectionWheel.choice]
        if option == nil then return end
        -- The clamp has its own sound; the wheel stays open and shows the new state.
        if option.action == "batteryTerminals" then
            if ADS_BatteryTerminalsEvent.send(target, option.disconnected) then
                wheel.press(#options, inspectionWheel.choice)
            else
                M.playDenied()
            end
            return
        end
        if option.action ~= nil then
            playMenuSound("select")
            if option.action == "toolBox" then
                openBoxWheel(target, player)
                closeInspectionChoice()
            elseif option.action == "takeAirGun" then
                local slot, item = ADS_VehicleToolBox.findItemSlot(target, ADS_Canisters.isAirGunItem)
                if slot == nil or not ADS_VehicleToolBox.request(target, slot, item) then
                    M.playDenied()
                    return
                end
                airGun.pending = {vehicle = target,
                    expiresAt = g_time + ADS_Config.HAND_TOOLS.VEHICLE_AIR_GUN.TAKE_CONNECT_TIMEOUT_MS}
                closeInspectionChoice()
            elseif option.action == "zoneDepth" or option.action == "zoneRepair" then
                -- The wrench opens manual mode at the chosen depth, with the zone points, or
                -- the repair mode with the zones alone.
                manualInspectionVehicle, wrench.level = target, option.level
                wrench.repair, wrench.component = option.action == "zoneRepair" or nil, nil
                pointKeys, nextLook = getManualPointKeys(target), nil
                applyManualCache(target)
                closeInspectionChoice()
            elseif option.action == "drainHoses" or option.action == "headerDrainHoses" then
                local owner = target
                if option.action == "headerDrainHoses" then owner = M.getAttachedDrainHoseHeader(target) end
                if owner == nil then return end
                manualInspectionVehicle, M.drainHoseMode = target, owner
                dismantleMode = false
                clearFluidInspections()
                pointKeys, nextLook = M.drainHoseKeys, nil
                closeInspectionChoice()
            elseif option.action == "dismantle" then
                manualInspectionVehicle, dismantleMode = target, true
                clearFluidInspections()
                pointKeys, nextLook = dismantlePointKeys, nil
                closeInspectionChoice()
            else
                M.clear()
                if option.action == "mobileService" then
                    ADS_WorkshopDialog.show(target, AdvancedDamageSystem.WORKSHOP.MOBILE, nil, {callOut = true})
                elseif option.action == "parts" then
                    ADS_PartsDialog.show(target)
                elseif option.action == "vehicleInfo" then
                    ADS_VehicleHubDialog.show(target)
                elseif option.action == "evacuation" then
                    ADS_EvacuationDialog.show(target)
                elseif option.action == "selfService" then
                    ADS_WorkshopDialog.show(target, AdvancedDamageSystem.WORKSHOP.PLAYER)
                end
            end
            return
        end
        playMenuSound("select")
        manualInspectionVehicle = target
        pointKeys, nextLook = getManualPointKeys(target), nil
        applyManualCache(target)
        closeInspectionChoice()
        return
    end
    if usingPart then
        ADS_Canisters.requestInstall(serviceTool)
        if ADS_Canisters.isInstallInProgress(serviceTool) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            M.playDenied()
        end
        return
    end
    if point.filter then
        if ADS_FieldFilters.startClient(target, point.key, player, serviceTool) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            M.playDenied()
        end
        return
    end
    -- An open plug is screwed back in with a short turn.
    if ADS_PlayerWorkshop.startDrainRatchet(target, serviceTool, function()
        ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.SPILL_DRAIN)
    end, ADS_FieldDrain ~= nil and ADS_FieldDrain.isActive(target, point.key)
        and ADS_Config.getRatchetCloseDurationMs() or nil) then
        if ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.BEGIN_SPILL_DRAIN) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            ADS_PlayerWorkshop.stopDrainRatchet()
            M.playDenied()
        end
    else
        M.playDenied()
    end
end

-- The inspection window's RoundCorner look in the HUD: a rectangle with rounded ends, built
-- from one rectangle per pixel row of the corners, so nothing overlaps under alpha.
local function getPixelSize()
    local w = tonumber(g_screenWidth) or 1920
    local h = tonumber(g_screenHeight) or 1080
    return 1 / math.max(w, 1), 1 / math.max(h, 1)
end

local function drawRoundedRect(x, y, width, height, radius, r, g, b, alpha, clipWidth)
    if drawFilledRect == nil or width <= 0 or height <= 0 or alpha <= 0 then return end
    local pxW, pxH = getPixelSize()
    -- drawFilledRect can floor the origin independently of the size. Round both
    -- boundaries first and keep origins just inside their pixel despite float error.
    local bottom = math.floor(y / pxH + 0.5)
    local pixels = math.max(1, math.floor((y + height) / pxH + 0.5) - bottom)
    local rows = math.min(math.floor(math.min(radius / pxH, width * 0.5 / pxW) + 0.5), math.floor(pixels / 2))
    bottom = bottom + 0.001
    -- Clip the dipstick fill against the full track so its moving edge stays flat.
    local span = clipWidth or width
    if span <= 0 then return end
    if rows < 1 then
        drawFilledRect(x, bottom * pxH, span, pixels * pxH, r, g, b, alpha)
        return
    end
    local radiusPx = rows
    for i = 0, rows - 1 do
        local dy = radiusPx - i - 0.5
        local inset = (radiusPx - math.sqrt(math.max(radiusPx * radiusPx - dy * dy, 0))) * pxW
        local rowWidth = width - 2 * inset
        if clipWidth then rowWidth = math.min(rowWidth, span - inset) end
        if rowWidth > 0 then
            drawFilledRect(x + inset, (bottom + i) * pxH, rowWidth, pxH, r, g, b, alpha)
            drawFilledRect(x + inset, (bottom + pixels - i - 1) * pxH, rowWidth, pxH, r, g, b, alpha)
        end
    end
    local middle = pixels - 2 * rows
    if middle > 0 then drawFilledRect(x, (bottom + rows) * pxH, span, middle * pxH, r, g, b, alpha) end
end

local function toUpper(text)
    if utf8ToUpper ~= nil then return utf8ToUpper(text) end
    return string.upper(text)
end

local function drawCentered(overlay, x, y, height, color, alpha, ...)
    local width = height / g_screenAspectRatio
    overlay:setPosition(x - width * 0.5, y - height * 0.5)
    overlay:setDimension(width, height)
    overlay:setColor(color[1], color[2], color[3], alpha)
    overlay:render(...)
end

local function createMask(column, row)
    local overlay = Overlay.new(modDirectory .. MARKER_TEXTURE, 0, 0, 0, 0)
    overlay:setUVs(GuiUtils.getUVs({column * MASK_SIZE, (row or 0) * MASK_SIZE, MASK_SIZE, MASK_SIZE},
        {2 * MASK_SIZE, 2 * MASK_SIZE}))
    return overlay
end

-- Only visible sectors animate. Reuse the layout cache and the existing menu time base.
function wheel.focusScale(state, selected)
    if state.aimed ~= selected then
        state.aimed, state.aimedAt = selected, g_time
    end
    if not selected then return 0 end
    return 1 - (1 - getWheelProgress(g_time - state.aimedAt))^3
end

-- Cache only a scalar focus key. Submenus can reuse the same slot and sector count.
-- Reuse rectangles for the lifetime of the warning stack. A closing caption can
-- still occupy space after its point has lost focus.
function wheel.reserve(left, bottom, width, height)
    local bounds = wheel.warningBounds
    bounds.count = bounds.count + 1
    local rect = bounds[bounds.count] or {}
    bounds[bounds.count] = rect
    rect.left, rect.bottom, rect.right, rect.top = left, bottom, left + width, bottom + height
end

local function drawSector(x, y, scale, count, index, focusKey, alpha, blocked, rim, dashed)
    local layout = getWheelLayout(count)
    local sector = layout[index]
    local diameter = CASE_WHEEL_DIAMETER * scale
    if index == 1 and wheel.warningBounds then
        -- The whole texture includes the outer arc, even with no selected sector.
        local width = diameter / g_screenAspectRatio
        wheel.reserve(x - width * 0.5, y - diameter * 0.5, width, diameter)
    end
    if sector.masks == nil then
        sector.masks = {}
        for layer = 0, 1 do
            local tile = (count - 1) * 2 + layer
            local overlay = Overlay.new(modDirectory .. WHEEL_TEXTURE, 0, 0, 0, 0)
            overlay:setUVs(GuiUtils.getUVs({tile % WHEEL_COLUMNS * WHEEL_TILE,
                math.floor(tile / WHEEL_COLUMNS) * WHEEL_TILE, WHEEL_TILE, WHEEL_TILE}, WHEEL_ATLAS_SIZE))
            sector.masks[layer + 1] = overlay
        end
    end
    local masks = sector.masks
    local lift = wheel.focusScale(sector, focusKey)
    if sector.pressedAt ~= nil then
        local t = getWheelProgress(g_time - sector.pressedAt)
        if t >= 1 or not focusKey then
            sector.pressedAt = nil
        else
            lift = lift - 6 * t * (1 - t)
        end
    end
    local active = focusKey and not blocked
    local shift = count > 1 and 0.003 * scale * lift or 0
    x, y = x + sector.x * shift / g_screenAspectRatio, y + sector.y * shift
    local width = diameter / g_screenAspectRatio
    local fill = masks[1]
    fill:setRotation(sector.angle, width * 0.5, diameter * 0.5)
    drawCentered(fill, x, y - 0.0025 * scale, diameter, wheel.shadow, 0.32 * alpha)
    drawCentered(fill, x, y, diameter, active and wheel.accent or wheel.fill, 0.98 * alpha)
    local edge = masks[2]
    edge:setRotation(sector.angle, width * 0.5, diameter * 0.5)
    drawCentered(edge, x, y, diameter, wheel.paper, (active and 0.28 or 0.17) * alpha)
    if focusKey or rim then
        -- A single strip per layout and style, rotated about its own centre.
        local key = dashed and "dashedArc" or "arc"
        if layout[key] == nil then
            local tile = count - 1
            layout[key] = Overlay.new(modDirectory .. wheel.arcTexture, 0, 0, 0, 0)
            layout[key]:setUVs(GuiUtils.getUVs({tile % WHEEL_COLUMNS * 256,
                math.floor(tile / WHEEL_COLUMNS) * 32 + (dashed and 128 or 0), 192, 32}, wheel.arcAtlasSize))
        end
        local arc, color = layout[key], rim or (blocked and STYLE.ACTION_WARNING or wheel.accent)
        local w, h = width * 192 / WHEEL_TILE, diameter * 32 / WHEEL_TILE
        local distance = (WHEEL_TILE - 32) / (2 * WHEEL_TILE)
        arc:setPosition(x + sector.x * width * distance - w * 0.5, y + sector.y * diameter * distance - h * 0.5)
        arc:setDimension(w, h)
        arc:setRotation(sector.angle, w * 0.5, h * 0.5)
        arc:setColor(color[1], color[2], color[3], alpha)
        arc:render()
    end
    local radius = CASE_WHEEL_RADIUS * scale
    return x + sector.x * radius / g_screenAspectRatio, y + sector.y * radius,
        scale * layout.iconScale * (1 + 0.08 * lift), active and wheel.ink or wheel.paper, sector
end

local function getCaseIcon(tile)
    if caseIcons[tile] == nil then
        local overlay = Overlay.new(modDirectory .. CASE_ATLAS, 0, 0, 0, 0)
        overlay:setUVs(GuiUtils.getUVs({tile % 4 * CASE_TILE, math.floor(tile / 4) * CASE_TILE,
            CASE_TILE, CASE_TILE}, CASE_ATLAS_SIZE))
        caseIcons[tile] = overlay
    end
    return caseIcons[tile]
end

local function getPathIcon(path, resolved)
    if pathIcons[path] == nil then
        pathIcons[path] = Overlay.new(resolved and path or modDirectory .. path, 0, 0, 0, 0)
    end
    return pathIcons[path]
end

-- Registered brand textures have a 2:1 canvas and their own colours.
function wheel.drawBrand(path, x, y, height, alpha)
    local icon = getPathIcon(path, true)
    local width = 2 * height / g_screenAspectRatio
    icon:setPosition(x - width * 0.5, y - height * 0.5)
    icon:setDimension(width, height)
    icon:setColor(1, 1, 1, alpha)
    icon:render()
end

-- A light and dark rim keep both black and white paint legible on a focused sector.
function wheel.drawPaint(x, y, diameter, color, alpha)
    drawCentered(background, x, y, diameter * 1.16, wheel.ink, alpha)
    drawCentered(background, x, y, diameter, wheel.paper, alpha)
    drawCentered(background, x, y, diameter * 0.83, color, alpha)
end

-- Store the measurement on the sector or caption, not on short-lived menu
-- options. The same text can stay on screen through many inventory refreshes.
function wheel.drawTextTag(cache, text, color, level, x, y, scale, alpha, active, fixedWidth)
    local aspect = g_screenAspectRatio
    if setTextBold then setTextBold(true) end
    if cache.tagLabel ~= text or cache.tagAspect ~= aspect or cache.tagScreen ~= g_screenHeight then
        cache.tagLabel, cache.tagAspect, cache.tagScreen = text, aspect, g_screenHeight
        cache.tagWidth = getTextWidth(0.0105, text) * aspect
    end
    local width = fixedWidth or math.min(0.033, math.max(0.018, cache.tagWidth + 0.006))
    local font = 0.0105 * scale * math.min(1, (width - 0.004) / math.max(cache.tagWidth, 0.0001))
    local pxW, pxH = getPixelSize()
    local w, h = width * scale / aspect, (level and 0.018 or 0.016) * scale
    local left, bottom = x - w * 0.5, y - h * 0.5
    local edge, fill = active and wheel.paper or wheel.tagEdge, color or wheel.fill
    drawRoundedRect(left, bottom, w, h, 0.003 * scale, edge[1], edge[2], edge[3], alpha)
    drawRoundedRect(left + pxW, bottom + pxH, w - 2 * pxW, h - 2 * pxH,
        0.003 * scale - pxH, fill[1], fill[2], fill[3], alpha)
    if level then
        local inset, height = 0.003 * scale / aspect, math.max(pxH, 0.002 * scale)
        local barY = bottom + 0.002 * scale
        drawFilledRect(left + inset, barY, w - 2 * inset, height, 1, 1, 1, 0.25 * alpha)
        drawFilledRect(left + inset, barY, (w - 2 * inset) * level, height, 1, 1, 1, alpha)
        y = y + 0.0016 * scale
    end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(1, 1, 1, alpha)
    renderText(x, y - font * 0.38, font, text)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    if setTextBold then setTextBold(false) end
end

function M.getPointIconPath(key, target)
    if key == "diesel" then return "images/icons/hud/hud_fuel_level.dds" end
    if key == "inspection" and target ~= nil and target.spec_AdvancedDamageSystemImplement ~= nil then
        if ADS_ImplementState ~= nil and ADS_ImplementState.isTractorFrontLoader(target) then
            return FRONT_LOADER_ICON
        end
        local caps = target.spec_AdvancedDamageSystemImplement.implementCapabilities
        if caps ~= nil and caps.header ~= nil then return "images/icons/vehicles/forage_harvester.dds" end
        if caps ~= nil and caps.seeding ~= nil then return "images/icons/vehicles/seeder.dds" end
        return "images/icons/vehicles/tillagePlow.dds"
    end
    local point = points[key]
    if point and point.harvestGrease then
        local icon = ADS_Consumables.getHarvestLubricationIcon(target, key)
        if icon then return "images/icons/service/" .. icon end
    end
    if key == "hydraulicOil" then
        return ICON_DIRECTORY .. ADS_Consumables.getFluidMaterialKey(target, key) .. ".dds"
    end
    return (point ~= nil and point.icon) or (ICON_DIRECTORY .. key .. ".dds")
end

function M.getZoneIconPath(zone)
    return COMPONENT_ICON_DIRECTORY .. (zone.definition.icon or zone.components[1].id) .. ".dds"
end

function M.getFindingIconPath(componentId)
    local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
        and ADS_Components.getComponentDefinition(componentId) or nil
    local icon = definition and definition.icon or COMPONENT_ICON_DIRECTORY .. componentId .. ".dds"
    if fileExists ~= nil and not fileExists(modDirectory .. icon) then
        return "images/icons/workshop/workshop_status_attention.dds"
    end
    return icon
end

local function getIcon(point)
    if point == points.inspection and vehicle ~= nil and vehicle.spec_AdvancedDamageSystemImplement ~= nil then
        return getPathIcon(M.getPointIconPath("inspection", vehicle))
    end
    if point.vehicleIcon then return getPathIcon(point.vehicleIcon) end
    if point.caseTile ~= nil then return getCaseIcon(point.caseTile) end
    if point.overlay == nil then
        point.overlay = Overlay.new(modDirectory .. (point.icon or (ICON_DIRECTORY .. point.key .. ".dds")), 0, 0, 0, 0)
    end
    return point.overlay
end

local function fitCaptionText(text, size, maxWidth)
    maxWidth = maxWidth or CAPTION_TEXT_WIDTH
    local width = getTextWidth(size, text)
    if width > maxWidth then
        return size * maxWidth / width, maxWidth
    end
    return size, width
end

-- A drain point under the ratchet says where its stream will go: orange when it spills or the
-- drain cart under it is too small, green when the cart takes it all (ADS_FieldDrain.getCatchForecast).
-- A module field, not a local: this chunk is at Lua's 200-local limit.
function M.getDrainForecast(point)
    if not usingRatchet or point.drainOffset == nil or vehicle == nil or ADS_FieldDrain == nil
        or ADS_FieldDrain.getCatchForecast == nil then return nil end
    local status, liters, room = ADS_FieldDrain.getCatchForecast(vehicle, point.key)
    if status == "spill" then return g_i18n:getText("ads_drain_forecast_spill"), nil, "warning" end
    if status == "noRoom" then
        return string.format(g_i18n:getText("ads_drain_forecast_no_room"),
            ADS_Units.volume(room, 0), ADS_Units.volume(liters, 0)), nil, "warning"
    end
    if status == "cart" then
        local ok = ADS_ConsumableTooltip ~= nil and ADS_ConsumableTooltip.COLORS ~= nil
            and ADS_ConsumableTooltip.COLORS.OK or {0.30, 0.78, 0.25}
        return g_i18n:getText("ads_drain_forecast_cart"), ok, "success"
    end
end

local function getPointWarning(point)
    -- An unchanged point already shows its result; the click only answers "denied".
    if point.blockKey == nil or point.blockKey == "ads_inspection_point_unchanged" then return nil end
    -- A refused wrench inspection depth carries the workshop's own reason text.
    if g_i18n.hasText ~= nil and not g_i18n:hasText(point.blockKey) then return point.blockKey end
    local text = g_i18n:getText(point.blockKey)
    if point.blockKey == GREASE_POINT_FULL then
        local key = point.harvestGrease and point.title
            or "ads_lubrication_point_" .. getGreaseName(point.key, point.greaseVehicle)
        return string.format(text, g_i18n:getText(ADS_Consumables.getConsumableNameKey(point.greaseVehicle, point.key, key)))
    end
    return text
end

-- Greedy word wrap; words past the last line join it (then the fit rule shrinks it).
local function wrapText(text, size, maxWidth, maxLines)
    local lines, line = {}, ""
    -- Locale-dependent %s can match 0xA0 inside a UTF-8 character on Windows.
    for word in string.gmatch(text, "[^ \t\r\n]+") do
        local candidate = line == "" and word or line .. " " .. word
        if line ~= "" and #lines < maxLines - 1 and getTextWidth(size, candidate) > maxWidth then
            lines[#lines + 1], line = line, word
        else
            line = candidate
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

-- One cached layout per kind of visible caption. A changing reading reflows
-- without replaying focus. Marker tokens contain no reference to their owner.
local caption = {
    slots = {}, icons = {}, frame = 0,
    brandHeight = 0.020, brandGap = 0.006,
    weakKeys = {__mode = "k"}, tint = {},
    colors = {action = wheel.accent, info = {0.72, 0.75, 0.70}, warning = {1, 0.52, 0.12},
        blocked = STYLE.ACTION_WARNING, success = {0.33, 0.72, 0.20}},
    tiles = {warning = 0, blocked = 1, success = 2, note = 3}
}
caption.markers = setmetatable({}, caption.weakKeys)

-- A scan can rebuild its point tables. Key by the persistent item and its
-- physical control, never by the projected position, icon or translated text.
-- Each visible equipment control also keeps its own cone animation here.
-- Removed items and sockets can expire.
function caption.marker(owner, control, create)
    if owner == nil then return end
    local markers = caption.markers[owner]
    if not markers then
        if not create then return end
        markers = setmetatable({}, caption.weakKeys)
        caption.markers[owner] = markers
    end
    control = control or false
    local state = markers[control]
    if not state and create then
        state = {}
        markers[control] = state
    end
    return state
end

-- Angle and reach choose the endpoint. Reverse partway through a transition
-- without a jump. Never replay a transition from another vehicle or view.
function serviceMarker.animateCone(state, inside, node, active)
    if active then
        state.coneFrame, state.coneNode, state.coneTarget, state.coneAt = caption.frame, node, 1, nil
        return 1
    end
    local target = inside and 1 or 0
    if state.coneFrame ~= caption.frame - 1 or state.coneNode ~= node then
        state.coneTarget, state.coneAt, state.coneNode = target, nil, node
    end
    state.coneFrame = caption.frame
    local phase = state.coneTarget
    if state.coneAt ~= nil then
        local t = getWheelProgress(g_time - state.coneAt)
        phase = phase == 1 and t or 1 - t
        if t >= 1 then state.coneAt = nil end
    end
    if target ~= state.coneTarget then
        state.coneTarget = target
        local elapsed = target == 1 and phase or 1 - phase
        state.coneAt = g_time - elapsed * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    end
    return phase * phase * (3 - 2 * phase)
end

-- Most equipment providers already restrict their candidates to usable range.
-- Stations can offer more distant markers while approaching a compartment.
function serviceMarker.equipmentDetail(state, x, y, active, nearby, node)
    if ADS_Config.HUD.SOFT_FOCUS_CONE == false then return 1 end
    local dx, dy = getCaseAim(x, y)
    local inside = nearby ~= false and dx * dx + dy * dy <= STYLE.CONE_RADIUS ^ 2
    if not state then return (active or inside) and 1 or 0 end
    return serviceMarker.animateCone(state, inside, node, active)
end

function serviceMarker.size(diameter, detail)
    if detail == 1 then return diameter end
    return STYLE.DOT_DIAMETER + (diameter - STYLE.DOT_DIAMETER) * detail
end

-- The new target owns the glyph, arc and action immediately. Only its fill
-- and arc intensity ease in. The old marker keeps a faint, short-lived tint.
function caption.markerTint(state, active, tone, focusAt)
    if not state then return active and tone or wheel.fill, 1 end
    local frame = caption.frame
    if not state.frame or state.frame < frame - 1 then
        state.entered, state.released = nil, nil
    end
    state.frame = frame
    local strength, opacity = 0, 1
    if active then
        state.entered, state.released = state.entered or focusAt or g_time, nil
        local t = (g_time - state.entered) / ADS_Config.SERVICE_POINTS.MARKER_FOCUS_IN_MS
        if t >= 1 then return tone, 1 end
        local remaining = (1 - t)^3
        strength, opacity = 1 - 0.58 * remaining, 1 - 0.5 * remaining
    else
        if state.entered then state.entered, state.released = nil, g_time end
        if not state.released then return wheel.fill, 1 end
        local t = (g_time - state.released) / ADS_Config.SERVICE_POINTS.MARKER_FOCUS_OUT_MS
        if t >= 1 then
            state.released = nil
            return wheel.fill, 1
        end
        strength = 0.07 * (1 - t)^3
    end
    -- Linear overlay colours. The scratch tint is consumed by drawCentered immediately.
    for i = 1, 3 do caption.tint[i] = wheel.fill[i] + (tone[i] - wheel.fill[i]) * strength end
    return caption.tint, opacity
end

function caption.icon(tile)
    if caption.icons[tile] == nil then
        local overlay = Overlay.new(modDirectory .. "images/textures/ui/servicePointStatus.dds", 0, 0, 0, 0)
        overlay:setUVs(GuiUtils.getUVs({tile * 64, 0, 64, 64}, {256, 64}))
        caption.icons[tile] = overlay
    end
    return caption.icons[tile]
end

-- Wrap before shrinking. A long word without spaces still fits within the safe area.
function caption.lines(text, size, limit)
    local width = getTextWidth(size, text)
    if width <= limit then return {text}, size, width end
    -- Balance two lines at word boundaries so translations do not leave a single
    -- word on a line. Only measured when the content or display scale changes.
    local split, resume
    for first, last in text:gmatch("()[ \t\r\n]+()") do
        local left = getTextWidth(size, text:sub(1, first - 1))
        local right = getTextWidth(size, text:sub(last))
        if math.max(left, right) < width then
            width, split, resume = math.max(left, right), first, last
        end
        if left >= right then break end
    end
    local lines = split and {text:sub(1, split - 1), text:sub(resume)} or {text}
    if width > limit then size, width = size * limit / width, limit end
    return lines, size, width
end

function caption.matches(row, title, detail, size, badges, tile)
    if row.title ~= title or row.detail ~= detail or row.size ~= size or row.tile ~= tile
        or row.aspect ~= g_screenAspectRatio or row.screenHeight ~= g_screenHeight
        or row.badgeCount ~= (badges and #badges or 0) then return false end
    for i = 1, row.badgeCount do
        if row.badges[i].source ~= badges[i].text or row.badges[i].color ~= badges[i].color then return false end
    end
    return true
end

function caption.measureFooter(row, text, limit, inset)
    if not text then return end
    local lines, size, width = caption.lines(text, DETAIL_SIZE, limit - inset)
    local height = 0.004 + #lines * size * 1.35
    row.height = row.height + height
    row.width = math.max(row.width, width + inset)
    return {text = text, lines = lines, size = size, height = height, inset = inset}
end

function caption.measure(row, title, detail, size, badges, tile, limit, extra)
    local aspect = g_screenAspectRatio
    local amount, gauge = extra and extra.amount, extra and extra.gauge
    limit = limit or math.min(CAPTION_TEXT_WIDTH, 0.345 / aspect)
    row.title, row.detail, row.size, row.tile = title, detail, size, tile
    row.amount, row.gauge = amount, gauge
    row.detailIcon = extra and extra.detailIcon
    row.brandIcon = extra and extra.brandIcon
    row.greaseCode = amount and extra.tagText
    row.paintColor = extra and extra.paintColor
    row.aspect, row.screenHeight = aspect, g_screenHeight
    if setTextBold then setTextBold(true) end
    row.leading = (row.paintColor or (tile and not detail)) and 0.021 / aspect or 0
    row.lines, row.font, row.textWidth = caption.lines(title, size, limit - row.leading)
    row.textWidth = row.textWidth + row.leading
    row.badgeCount = badges and #badges or 0
    local chipsWidth = 0
    for i = 1, row.badgeCount do
        local badge = badges[i]
        local chip = row.badges[i] or {}
        row.badges[i] = chip
        chip.source, chip.color = badge.text, badge.color
        chip.text = toUpper(badge.text or "")
        chip.width = chip.text ~= "" and getTextWidth(0.010, chip.text) + 0.010 / aspect or 0
        if chip.width > 0 then chipsWidth = chipsWidth + chip.width + 0.004 / aspect end
    end
    if setTextBold then setTextBold(false) end
    chipsWidth = math.max(0, chipsWidth - 0.004 / aspect)
    row.chipScale = chipsWidth > limit and limit / chipsWidth or 1
    row.chipsWidth = chipsWidth * row.chipScale
    row.stacked = chipsWidth > 0 and (#row.lines > 1 or row.textWidth + chipsWidth + 0.008 / aspect > limit)
    row.width = row.textWidth
    if row.stacked then row.width = math.max(row.width, row.chipsWidth)
    elseif chipsWidth > 0 then row.width = row.width + 0.008 / aspect + chipsWidth end
    row.height = 0.034 + (#row.lines - 1) * row.font * 1.22 + (row.stacked and 0.023 or 0)
    if detail then
        local gap = (tile or row.detailIcon) and 0.021 / aspect or 0
        if row.brandIcon then gap = gap + (2 * caption.brandHeight + caption.brandGap) / aspect end
        if row.greaseCode then gap = gap + 0.034 / aspect end
        if amount then
            local width = getTextWidth(DETAIL_SIZE, amount)
            row.amountWidth = math.min(width, limit * 0.50)
            row.amountSize = DETAIL_SIZE * row.amountWidth / math.max(width, 0.00001)
            gap = gap + row.amountWidth + 0.016 / aspect
        end
        row.details, row.small, row.detailWidth = caption.lines(detail, DETAIL_SIZE, limit - gap)
        row.detailWidth = row.detailWidth + gap
        row.width = math.max(row.width, row.detailWidth)
        row.height = row.height + 0.004 + #row.details * row.small * 1.35
    end
    if gauge then row.height = row.height + 0.008 end
    row.summary = caption.measureFooter(row, extra and extra.summary, limit, 0)
    row.caution = caption.measureFooter(row, extra and extra.caution, limit, 0.021 / aspect)
    row.footerHeight = (row.summary and row.summary.height or 0) + (row.caution and row.caution.height or 0)
    row.width = row.width + 0.030 / aspect
end

function caption.drawBadges(row, x, y, alpha, pxW, pxH)
    local scale = row.chipScale
    local h, font = 0.018 * scale, 0.010 * scale
    for i = 1, row.badgeCount do
        local chip = row.badges[i]
        if chip.width > 0 then
            local w, color = chip.width * scale, chip.color or MARKER_BACKGROUND_AIMED
            drawRoundedRect(x, y - h * 0.5, w, h, 0.004, 0.32, 0.34, 0.32, alpha)
            drawRoundedRect(x + pxW, y - h * 0.5 + pxH, w - 2 * pxW, h - 2 * pxH,
                0.003, color[1], color[2], color[3], alpha)
            setTextColor(1, 1, 1, alpha)
            renderText(x + w * 0.5, y - font * 0.36, font, chip.text)
            x = x + w + 0.004 * scale / row.aspect
        end
    end
end

function caption.drawFrame(left, bottom, w, h, alpha, pxW, pxH)
    if wheel.warningBounds and alpha > 0 then wheel.reserve(left, bottom, w, h) end
    local fill, edge = wheel.fill, STYLE.ACTION_EDGE
    drawRoundedRect(left, bottom - 0.002, w, h, 0.007, 0, 0, 0, 0.32 * alpha)
    drawRoundedRect(left, bottom, w, h, 0.007, edge[1], edge[2], edge[3], alpha)
    drawRoundedRect(left + pxW, bottom + pxH, w - 2 * pxW, h - 2 * pxH, 0.006,
        fill[1], fill[2], fill[3], 0.98 * alpha)
end

function caption.drawFooter(line, left, bottom, alpha, warning)
    local tone = warning and caption.colors.warning or caption.colors.info
    local y = bottom + line.height - 0.004 - line.size * 0.675
    if warning then
        drawCentered(caption.icon(caption.tiles.warning), left + line.inset / 3, y, 0.015, tone, alpha)
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(tone[1], tone[2], tone[3], alpha)
    for _, text in ipairs(line.lines) do
        renderText(left + line.inset, y - line.size * 0.40, line.size, text)
        y = y - line.size * 1.35
    end
end

function caption.render(row, alpha, lift)
    local aspect, w, h = row.aspect, row.width, row.height
    local pxW, pxH = getPixelSize()
    local x = math.max(w * 0.5 + 0.01, math.min(0.99 - w * 0.5, row.x))
    local bottom = row.above and row.y - 0.017 or row.y + 0.017 - h
    bottom = math.max(0.01, math.min(0.99 - h, bottom - lift))
    local left = math.floor((x - w * 0.5) / pxW + 0.5) * pxW
    bottom = math.floor(bottom / pxH + 0.5) * pxH
    caption.drawFrame(left, bottom, w, h, alpha, pxW, pxH)
    local accent = row.gauge and row.caution and caption.colors.warning or caption.colors[row.kind]
    local pulse = 0
    if row.alertAt then
        local t = getWheelProgress((g_time - row.alertAt) * 0.5)
        if t < 1 then pulse = math.sin(math.pi * t) else row.alertAt = nil end
    end
    drawRoundedRect(left, bottom + 0.003, (0.0035 + 0.0015 * pulse) / aspect, h - 0.006, 0.00175,
        accent[1], accent[2], accent[3], alpha)
    local y = bottom + h - 0.017
    local titleX = x
    if row.chipsWidth > 0 and not row.stacked then titleX = x - (row.chipsWidth + 0.008 / aspect) * 0.5 end
    if (row.brandIcon or row.greaseCode or (row.gauge and row.amount)) and not row.stacked then
        titleX = left + 0.015 / aspect + row.textWidth * 0.5
    end
    if row.paintColor then
        wheel.drawPaint(left + 0.022 / aspect, y, 0.013, row.paintColor, alpha)
    elseif row.leading > 0 then
        drawCentered(caption.icon(row.tile), titleX - row.textWidth * 0.5 + 0.007 / aspect, y, 0.015, accent, alpha)
    end
    setTextAlignment(RenderText.ALIGN_CENTER)
    if setTextBold then setTextBold(true) end
    setTextColor(wheel.paper[1], wheel.paper[2], wheel.paper[3], alpha)
    for i, line in ipairs(row.lines) do
        if i > 1 then y = y - row.font * 1.22 end
        renderText(titleX + row.leading * 0.5, y - row.font * 0.40, row.font, line)
    end
    if row.chipsWidth > 0 then
        local chipX = titleX + row.textWidth * 0.5 + 0.008 / aspect
        if row.brandIcon then chipX = left + w - 0.015 / aspect - row.chipsWidth end
        if row.stacked then chipX, y = x - row.chipsWidth * 0.5, y - 0.023 end
        caption.drawBadges(row, chipX, y, alpha, pxW, pxH)
    end
    if setTextBold then setTextBold(false) end
    if row.detail then
        local tx = (row.amount or row.brandIcon) and left + 0.015 / aspect or x - row.detailWidth * 0.5
        y = y - 0.004 - row.small * 1.35
        if row.tile or row.detailIcon then
            local icon = row.detailIcon and getPathIcon(row.detailIcon) or caption.icon(row.tile)
            drawCentered(icon, tx + 0.007 / aspect, y, 0.015, accent, alpha)
            tx = tx + 0.021 / aspect
        end
        if row.brandIcon then
            wheel.drawBrand(row.brandIcon, tx + caption.brandHeight / aspect, y, caption.brandHeight, alpha)
            tx = tx + (2 * caption.brandHeight + caption.brandGap) / aspect
        end
        if row.greaseCode then
            wheel.drawTextTag(row, row.greaseCode, row.tagColor, nil, tx + 0.014 / aspect, y, 1, alpha, false, 0.028)
            tx = tx + 0.034 / aspect
        end
        setTextAlignment(RenderText.ALIGN_LEFT)
        if row.amount then
            local tone = (row.greaseCode or row.detailIcon) and wheel.paper or accent
            setTextColor(tone[1], tone[2], tone[3], alpha)
            renderText(left + w - 0.015 / aspect - row.amountWidth, y - row.amountSize * 0.40, row.amountSize, row.amount)
        end
        local detailColor = row.kind == "action" and caption.colors.info or accent
        setTextColor(detailColor[1], detailColor[2], detailColor[3], alpha)
        for _, line in ipairs(row.details) do
            renderText(tx, y - row.small * 0.40, row.small, line)
            y = y - row.small * 1.35
        end
    end
    if row.gauge then
        local start, width = left + 0.015 / aspect, w - 0.030 / aspect
        local height = math.max(2 * pxH, 0.003)
        local trackY = bottom + row.footerHeight + 0.009
        drawFilledRect(start, trackY, width, height, wheel.paper[1], wheel.paper[2], wheel.paper[3], 0.19 * alpha)
        if row.level > 0 then
            drawFilledRect(start, trackY, width * row.level, height, accent[1], accent[2], accent[3], alpha)
        end
    end
    if row.summary then
        caption.drawFooter(row.summary, left + 0.015 / aspect, bottom + 0.006 + row.footerHeight - row.summary.height, alpha)
    end
    if row.caution then caption.drawFooter(row.caution, left + 0.015 / aspect, bottom + 0.006, alpha, true) end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    return bottom + lift
end

-- Check the measured caption, including wrapped reasons and tank readings.
-- Screen Y grows upwards. Prefer the usual lower side unless another control
-- would sit underneath it. When both sides are occupied, clear the closer row.
function caption.markerPosition(row, x, y, points, offset)
    local low = offset and 0.14 or 0.12
    offset = offset or 0.053 * STYLE.FOCUS_SCALE
    local gap = offset - 0.017
    local ringRadius = STYLE.SKID_MARKER_DIAMETER * STYLE.FOCUS_SCALE * 1.26 * 0.5
    local left = math.max(0.01, math.min(0.99 - row.width, x - row.width * 0.5))
    local below, above = 0, 0
    if points then
        for i = 1, points.count or #points do
            local p = points[i]
            if p.screenX ~= nil then
                local dy = p.screenY - y
                local radius = p.radius or (p.previewOnly and STYLE.DOT_DIAMETER * 0.5 or ringRadius)
                local pad = radius / g_screenAspectRatio
                if dy ~= 0 and math.abs(dy) < gap + row.height + radius
                    and p.screenX > left - pad and p.screenX < left + row.width + pad then
                    if dy < 0 then below = math.max(below, radius - dy)
                    else above = math.max(above, radius + dy) end
                end
            end
        end
    end
    local up = (y < low or y - math.max(gap, below + 0.007) - row.height < 0.01
        or (below > 0 and above < below)) and y + math.max(gap, above + 0.007) + row.height <= 0.99
    local edge = up and above or below
    if edge > 0 then offset = math.max(offset, edge + 0.017 + 0.007) end
    return y + (up and offset or -offset), up
end

function caption.draw(slot, key, x, y, title, alpha, size, detail, kind, above, badges, extra, stationPoints, offset)
    local row = caption.slots[slot]
    if not row then
        row = {badges = {}}
        caption.slots[slot] = row
    end
    kind = kind or (detail and "info" or "action")
    local tile = caption.tiles[kind]
    local changed = row.key ~= key or not row.last or row.frame < caption.frame - 1
    row.frame = caption.frame
    if changed then row.start = g_time end
    if changed or row.kind ~= kind then
        row.alertAt = (kind == "warning" or kind == "blocked") and g_time or nil
    end
    if row.amount ~= (extra and extra.amount) or row.gauge ~= (extra and extra.gauge)
        or (row.summary and row.summary.text) ~= (extra and extra.summary)
        or (row.caution and row.caution.text) ~= (extra and extra.caution)
        or row.detailIcon ~= (extra and extra.detailIcon)
        or row.greaseCode ~= (extra and extra.amount and extra.tagText)
        or row.paintColor ~= (extra and extra.paintColor)
        or row.brandIcon ~= (extra and extra.brandIcon) or not caption.matches(row, title, detail, size, badges, tile) then
        caption.measure(row, title, detail, size, badges, tile, nil, extra)
    end
    if offset or slot == "shutter" or slot == "station" then
        y, above = caption.markerPosition(row, x, y, caption.neighbours or stationPoints, offset)
    end
    row.level = extra and extra.level
    row.tagColor = extra and extra.tagColor
    row.key, row.last, row.kind, row.above, row.x, row.y = key, g_time, kind, above, x, y
    local t = 1 - (1 - getWheelProgress(g_time - row.start))^3
    row.alpha = alpha * (0.25 + 0.75 * t)
    caption.current = row
    return caption.render(row, row.alpha, 0.004 * (1 - t))
end

-- Fade the last focused caption only while the world HUD is still active.
-- A new focus or a diagnostic card immediately supersedes the old text.
function caption.finish()
    local row = caption.current
    if row then
        caption.previous = row
    elseif caption.previous then
        row = caption.previous
        local t = getWheelProgress((g_time - row.last) * 1.6)
        if t < 1 then caption.render(row, row.alpha * (1 - t), 0)
        else caption.previous = nil end
    end
    caption.current = nil
end


-- Four padded alpha masks share one cached overlay. Only a fractional segment
-- needs a cropped UV, cached per displayed row until its visible share changes.
local gauge = {
    track = {0.037, 0.044, 0.037}, size = {128, 128}, crops = {},
    fill = {y = 2}, rim = {y = 34}, stripes = {y = 66}, pointer = {y = 98}
}

function gauge.draw(mask, x, y, width, height, color, alpha, index, share)
    local overlay = getPathIcon("images/textures/ui/servicePointMetrics.dds")
    if mask.uv == nil then
        mask.uv = GuiUtils.getUVs({2, mask.y, 124, 28}, gauge.size)
    end
    local uv = mask.uv
    if share and share < 1 then
        local crop = gauge.crops[index]
        if crop == nil or crop.share ~= share then
            crop = {share = share, uv = GuiUtils.getUVs({2, mask.y, 124 * share, 28}, gauge.size)}
            gauge.crops[index] = crop
        end
        uv, width = crop.uv, width * share
    end
    overlay:setUVs(uv)
    overlay:setPosition(x, y)
    overlay:setDimension(width, height)
    overlay:setColor(color[1], color[2], color[3], alpha)
    overlay:render()
end

-- World cards use fixed screen units. The activity panel supplies its own HUD scale.
function M.drawDipstick(left, y, width, level, alpha, consumableKey, trackHeight, color)
    local scale = trackHeight and trackHeight / 0.009 or 1
    local fill = math.clamp(ADS_InspectionDialog.getDipstickBarPosition(level), 0, 1)
    color = color or ADS_InspectionDialog.getDipstickBarColor(level, consumableKey)
    local pxW, pxH = getPixelSize()
    local height = math.max(1, math.floor(0.009 * scale / pxH + 0.5)) * pxH
    y = math.floor(y / pxH + 0.5) * pxH
    local low = left + width * ADS_InspectionDialog.getDipstickMinPosition(consumableKey)
    local high = left + width * ADS_InspectionDialog.DIPSTICK_MAX_POSITION
    local current = left + width * fill
    local edge, track, paper = STYLE.ACTION_EDGE, gauge.track, wheel.paper
    drawRoundedRect(left - pxW, y - pxH, width + 2 * pxW, height + 2 * pxH, height * 0.5 + pxH,
        edge[1], edge[2], edge[3], alpha)
    drawRoundedRect(left, y, width, height, height * 0.5, track[1], track[2], track[3], alpha)
    drawRoundedRect(left, y, width, height, height * 0.5, color[1], color[2], color[3], alpha, width * fill)
    drawFilledRect(low, y, high - low, height, 1, 1, 1, 0.10 * alpha)

    -- The pointer remains visible even when the reading coincides with a limit.
    drawFilledRect(current - 2 * pxW, y - pxH, 4 * pxW, height + 2 * pxH, 0, 0, 0, 0.72 * alpha)
    drawFilledRect(current - pxW, y - pxH, 2 * pxW, height + 2 * pxH, paper[1], paper[2], paper[3], alpha)
    local arrow = 0.009 * scale / g_screenAspectRatio
    gauge.draw(gauge.pointer, current - arrow * 0.5, y + height + 2 * pxH, arrow, 0.005 * scale, paper, alpha)

    local depth = math.max(2, math.floor(0.003 * scale / pxH + 0.5)) * pxH
    local base = y - 2 * pxH - depth
    drawFilledRect(low, base, high - low, pxH, paper[1], paper[2], paper[3], 0.55 * alpha)
    drawFilledRect(low - pxW, base, pxW, depth, paper[1], paper[2], paper[3], 0.75 * alpha)
    drawFilledRect(high, base, pxW, depth, paper[1], paper[2], paper[3], 0.75 * alpha)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextBold(true)
    setTextColor(paper[1], paper[2], paper[3], alpha)
    local labelY = y - 0.018 * scale
    renderText(low, labelY, 0.0098 * scale, "MIN")
    renderText(high, labelY, 0.0098 * scale, "MAX")
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
    return low, labelY
end

local function drawInspectionMetric(left, y, width, height, metric, alpha, index)
    local gap = 0.003 / g_screenAspectRatio
    local segment = (width - 4 * gap) / 5
    local value = metric.displayValue
    for i = 0, 4 do
        local x = left + i * (segment + gap)
        local share = value and math.clamp(value * 5 - i, 0, 1) or 0
        if share < 1 then gauge.draw(gauge.fill, x, y, segment, height, gauge.track, alpha) end
        if value == nil then
            gauge.draw(gauge.stripes, x, y, segment, height, wheel.paper, 0.20 * alpha)
        elseif share > 0 then
            gauge.draw(gauge.fill, x, y, segment, height, metric.color, alpha, index, share)
        end
        gauge.draw(gauge.rim, x, y, segment, height, wheel.paper, 0.20 * alpha)
    end
end

-- Only one focused result is visible. Reuse its measured header and note across frames.
-- A different reading invalidates layout independently of the focus animation.
function caption.measureResult(row, card, innerWidth, headerWidth)
    caption.measure(row, card.title, nil, 0.018, card.badges, nil, headerWidth)
    row.status, row.hours, row.note = card.status, card.hours, card.note
    row.statusLines = wrapText(card.status, 0.014, headerWidth, 4)
    row.hoursBelow = card.hours ~= nil and (#row.statusLines ~= 1
        or getTextWidth(0.014, row.statusLines[1]) + getTextWidth(DETAIL_SIZE, card.hours) + 0.009 / row.aspect > headerWidth)
    row.noteLines = wrapText(card.note or "", DETAIL_SIZE, innerWidth - 0.023 / row.aspect, 4)
    row.titleHeight = #row.lines * 0.022 + (row.stacked and 0.023 or 0)
    row.headerHeight = row.titleHeight + math.max(1, #row.statusLines) * 0.019 + (row.hoursBelow and 0.019 or 0)
end

local function drawInspectionCard(x, top, card, anchorY)
    caption.previous = nil
    local row = caption.result
    if row == nil then
        row = {badges = {}}
        caption.result = row
    end
    if row.key ~= card.key or not row.frame or row.frame < caption.frame - 1 then
        row.start = g_time
    end
    row.key, row.frame = card.key, caption.frame
    local elapsed = g_time - row.start
    local progress = card.consumableKey and math.clamp(elapsed / ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS, 0, 1)
        or getWheelProgress(elapsed)
    local lift = (1 - progress)^3
    local alpha = (1 - 0.7 * lift) * (card.alpha or 1)
    local aspect, pxW, pxH = g_screenAspectRatio, getPixelSize()
    local pad, textSize = 0.013, 0.014
    local width = math.floor(0.358 / aspect / pxW + 0.5) * pxW
    local left = math.clamp(x - width * 0.5, 0.01, 0.99 - width)
    left = math.floor(left / pxW + 0.5) * pxW
    local innerLeft, innerRight = left + 0.018 / aspect, left + width - pad / aspect
    local textX = innerLeft + 0.044 / aspect
    local headerWidth = innerRight - textX
    if not caption.matches(row, card.title, nil, 0.018, card.badges, nil)
        or row.status ~= card.status or row.hours ~= card.hours or row.note ~= card.note then
        caption.measureResult(row, card, innerRight - innerLeft, headerWidth)
    end
    local count = card.metrics and #card.metrics or 0
    local readingsHeight = card.level ~= nil and 0.047 or (count > 0 and 0.010 + count * 0.026 or 0)
    local noteHeight = #row.noteLines > 0 and 0.012 + #row.noteLines * 0.018 or 0
    local height = 2 * pad + row.headerHeight + readingsHeight + noteHeight
    height = math.floor(height / pxH + 0.5) * pxH
    -- Flip the whole card above a low point rather than covering the wheel or its action.
    if top - height < 0.01 then
        local gap = card.consumableKey and 0.036 or CASE_WHEEL_DIAMETER * CASE_SECTOR_OUTER + 0.012
        top = anchorY + gap + height
    end
    top = math.clamp(top - lift * 0.004, height + 0.01, 0.99)
    top = math.floor(top / pxH + 0.5) * pxH
    local bottom, accent = top - height, card.color or UNSCANNED_ICON
    caption.drawFrame(left, bottom, width, height, alpha, pxW, pxH)
    drawRoundedRect(left, bottom + 0.005, 0.004 / aspect, height - 0.010, 0.002,
        accent[1], accent[2], accent[3], alpha)
    local headerTop = top - pad
    drawCentered(card.icon, innerLeft + 0.016 / aspect, headerTop - row.headerHeight * 0.5, 0.032, accent, alpha)

    local function drawCardText(tx, ty, size, text, color, available)
        size = size * math.min(1, available / math.max(getTextWidth(size, text), pxW))
        setTextColor(color[1], color[2], color[3], alpha)
        renderText(tx, ty, size, text)
    end
    local function drawRule(y)
        local edge = STYLE.ACTION_EDGE
        drawFilledRect(innerLeft, y, innerRight - innerLeft, pxH, edge[1], edge[2], edge[3], alpha)
    end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextBold(true)
    setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
    for i, line in ipairs(row.lines) do
        renderText(textX, headerTop - 0.016 - (i - 1) * 0.022, row.font, line)
    end
    if row.chipsWidth > 0 then
        local chipX = row.stacked and textX or innerRight - row.chipsWidth
        local chipY = headerTop - 0.010 - (row.stacked and #row.lines * 0.022 or 0)
        setTextAlignment(RenderText.ALIGN_CENTER)
        caption.drawBadges(row, chipX, chipY, alpha, pxW, pxH)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    setTextBold(false)
    local statusY = headerTop - row.titleHeight - 0.014
    for i, line in ipairs(row.statusLines) do
        drawCardText(textX, statusY - (i - 1) * 0.019, textSize, line, accent, headerWidth)
    end
    if card.hours then
        setTextAlignment(RenderText.ALIGN_RIGHT)
        local hoursY = statusY - (row.hoursBelow and #row.statusLines * 0.019 or 0)
        drawCardText(innerRight, hoursY, DETAIL_SIZE, card.hours, STYLE.INSPECTION_NOTE_TEXT, headerWidth)
        setTextAlignment(RenderText.ALIGN_LEFT)
    end
    local y = headerTop - row.headerHeight
    if readingsHeight > 0 then drawRule(y - 0.005) end
    if card.level ~= nil then
        local barLeft = left + width * 0.27
        y = y - 0.025
        drawCardText(innerLeft, y, textSize, g_i18n:getText("ads_ws_detail_level"), CREAM, barLeft - innerLeft - pad / aspect)
        M.drawDipstick(barLeft, y, innerRight - barLeft, card.level, alpha, card.consumableKey)
    elseif count > 0 then
        local valueWidth = 0
        for _, metric in ipairs(card.metrics) do
            if metric.displayValue ~= nil and metric.value ~= nil and metric.value ~= "" then
                valueWidth = math.max(valueWidth, getTextWidth(textSize, metric.value) + 0.010 / aspect)
            end
        end
        local barLeft = left + width * 0.44
        local barWidth = innerRight - valueWidth - barLeft
        for index, metric in ipairs(card.metrics) do
            y = y - 0.026
            drawCardText(innerLeft, y, textSize, metric.label or "", CREAM, barLeft - innerLeft - pad / aspect)
            drawInspectionMetric(barLeft, y, barWidth, 0.010, metric, alpha, index)
            if metric.displayValue ~= nil and metric.value ~= nil and metric.value ~= "" then
                setTextAlignment(RenderText.ALIGN_RIGHT)
                drawCardText(innerRight, y, textSize, metric.value, metric.color, valueWidth)
                setTextAlignment(RenderText.ALIGN_LEFT)
            end
        end
    end
    if noteHeight > 0 then
        y = headerTop - row.headerHeight - readingsHeight - 0.005
        drawRule(y)
        local color = card.warning and STYLE.ACTION_WARNING or STYLE.INSPECTION_NOTE_TEXT
        local noteX = innerLeft + 0.023 / aspect
        drawCentered(caption.icon(card.warning and caption.tiles.blocked or caption.tiles.note), innerLeft + 0.008 / aspect,
            y - 0.018, 0.016, color, alpha)
        for i, line in ipairs(row.noteLines) do
            drawCardText(noteX, y - 0.005 - i * 0.018, DETAIL_SIZE, line, color, innerRight - noteX)
        end
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawManualInspection(point, label)
    local title = g_i18n:getText(label)
    local top = point.y - 0.036
    local warning = getPointWarning(point)
    if point.conditionKey == nil or point.inspectedAt == nil or g_time <= point.inspectedAt then
        caption.draw("point", point.visual, point.x, top - 0.017, title, 1, 0.017, warning, warning and "blocked")
        return
    end

    local details = point.details
    local level = point.barMode == "dipstick" and point.level or nil
    local status, color = g_i18n:getText(point.conditionKey), point.conditionColor
    if manualPoints.overfilled(point) then
        -- Preserve any quality warning already revealed by the inspection.
        local overfill = g_i18n:getText("ads_ws_detail_dipstick_above_maximum")
        status = point.conditionKey == "ads_inspection_status_serviceable" and overfill or overfill .. " · " .. status
        color = ADS_InspectionDialog.getDipstickBarColor(level, point.key)
    end
    local note = warning
    if note == nil and level ~= nil and point.blockKey == "ads_inspection_point_unchanged" then
        note = g_i18n:getText(point.blockKey)
    end
    drawInspectionCard(point.x, top, {
        key = point.visual, icon = getIcon(point), title = title, status = status,
        color = color, level = level, consumableKey = point.key, note = note, warning = warning ~= nil,
        badges = details ~= nil and details.badges or nil, hours = details ~= nil and details.replacement or nil
    }, point.y)
end

local function getMarkerDiameter(point, selected)
    local diameter = point.key == "inspection" and STYLE.MAIN_DIAMETER or STYLE.POINT_DIAMETER
    return selected and diameter * STYLE.FOCUS_SCALE or diameter
end

-- FS25 can composite text above later overlays. Split only an intersecting
-- caption into visible spans, keeping the original baseline and glyph spacing.
function pointLook.drawTextSpan(x, y, size, text, left, bottom, right, top, first, last)
    for i = first, last do
        local p = pointLook.layout[i]
        if p ~= storeMarker then
            local dy = math.max(bottom - p.drawY, p.drawY - top, 0)
            local radius = p.clipRadius
            if dy < radius then
                local half = math.sqrt(radius * radius - dy * dy) / g_screenAspectRatio
                local l, r = p.drawX - half, p.drawX + half
                if l < right and r > left then
                    if l > left then
                        pointLook.drawTextSpan(x, y, size, text, left, bottom, l, top, i + 1, last)
                    end
                    if r >= right then return end
                    left = r
                end
            end
        end
    end
    setTextClipArea(left, bottom, right, top)
    renderText(x, y, size, text)
end

function pointLook.drawPillText(x, y, size, text, right, bottom, top, pxH)
    local first, last = pointLook.nextMarker, pointLook.lastMarker
    if first ~= nil and setTextClipArea ~= nil then
        for i = first, last do
            local p = pointLook.layout[i]
            if p ~= storeMarker then
                local dx = math.max(x - p.drawX, p.drawX - right, 0) * g_screenAspectRatio
                local dy = math.max(bottom - p.drawY, p.drawY - top, 0)
                if dx * dx + dy * dy < p.clipRadius * p.clipRadius then
                    -- Pixel-aligned bands follow the circle. Bound the number of
                    -- text submissions independently of display resolution.
                    local row = math.floor(bottom / pxH)
                    local limit = math.ceil(top / pxH)
                    local step = math.max(1, math.ceil((limit - row) / 16))
                    while row < limit do
                        local nextRow = math.min(row + step, limit)
                        pointLook.drawTextSpan(x, y, size, text, x, row * pxH, right, nextRow * pxH, i, last)
                        row = nextRow
                    end
                    setTextClipArea(0, 0, 1, 1)
                    return
                end
            end
        end
    end
    renderText(x, y, size, text)
end

function pointLook.pillSize(text, focused, secondary, measuredWidth, actionScale)
    local size, height = STYLE.PILL_TEXT_SIZE, STYLE.PILL_HEIGHT
    if secondary then size, height = size * 0.9, height * 0.85 end
    local scale = actionScale or (focused and STYLE.FOCUS_SCALE or 1)
    size, height = size * scale, height * scale
    local iconSize = height * 0.62
    local iconWidth = iconSize / g_screenAspectRatio
    local pad = height * 0.42 / g_screenAspectRatio
    local width = measuredWidth
    if width == nil then
        if setTextBold then setTextBold(true) end
        width = pad + iconWidth + pad * 0.6 + getTextWidth(size, text) + pad * 1.2
        if setTextBold then setTextBold(false) end
    end
    return width, height, size, pad, iconWidth, iconSize
end

-- Storage and work actions share the same outlined button and measured hit area.
local function drawPill(x, y, icon, text, focused, alpha, secondary, danger, highlight, measuredWidth, actionScale)
    local width, height, size, pad, iconWidth, iconSize = pointLook.pillSize(text, focused, secondary, measuredWidth, actionScale)
    local pxW, pxH = getPixelSize()
    local left, bottom = x - width * 0.5, y - height * 0.5
    if wheel.warningBounds and alpha > 0 then wheel.reserve(left, bottom, width, height) end
    local radius, inset = height * STYLE.ACTION_RADIUS, 1
    local accent = danger and STYLE.ACTION_CORAL or wheel.accent
    local edge = (focused or danger) and accent or STYLE.ACTION_EDGE
    local fill = focused and accent or wheel.fill
    local color = focused and wheel.ink or (danger and STYLE.ACTION_WARNING
        or (secondary and STYLE.PILL_SECONDARY_TEXT or wheel.paper))
    local iconColor = (secondary or danger or focused) and color or wheel.accent
    if highlight and highlight > 0 then
        local spread = 0.004 * highlight
        local spreadX = spread / g_screenAspectRatio
        drawRoundedRect(left - spreadX, bottom - spread, width + 2 * spreadX, height + 2 * spread,
            radius + spread, wheel.accent[1], wheel.accent[2], wheel.accent[3], 0.65 * highlight * alpha)
    end
    drawRoundedRect(left, bottom - 0.002, width, height, radius, 0, 0, 0, 0.32 * alpha)
    if secondary then icon:setRotation(BACK_ICON_ROTATION, iconWidth * 0.5, iconSize * 0.5) end
    local dx, dy = inset * pxW, inset * pxH
    drawRoundedRect(left, bottom, width, height, radius, edge[1], edge[2], edge[3], alpha)
    drawRoundedRect(left + dx, bottom + dy, width - 2 * dx, height - 2 * dy,
        radius - dy, fill[1], fill[2], fill[3], alpha)
    drawCentered(icon, left + pad + iconWidth * 0.5, y, iconSize, iconColor, alpha)
    if setTextBold then setTextBold(true) end
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(color[1], color[2], color[3], alpha)
    pointLook.drawPillText(left + pad + iconWidth + pad * 0.6, y - size * 0.40, size, text,
        left + width - pad * 1.2, bottom, bottom + height, pxH)
    setTextColor(1, 1, 1, 1)
    if setTextBold then setTextBold(false) end
    return width * 0.5, height
end

-- Move only the tag along the spoke. Horizontal tags need more clearance
-- on the sides than at the top and bottom. Keep the artwork upright.
function wheel.drawStorageTag(option, sector, x, y, scale, alpha, active)
    local aspect = g_screenAspectRatio
    if option.paintColor then
        local inset = 0.025 * scale
        wheel.drawPaint(x - sector.x * inset / aspect, y - sector.y * inset, 0.011 * scale, option.paintColor, alpha)
    end
    local offset = (0.019 + 0.002 * sector.x * sector.x) * scale
    x, y = x + sector.x * offset / aspect, y + sector.y * offset
    if option.tagText then
        wheel.drawTextTag(sector, option.tagText, option.tagColor, option.tagLevel, x, y, scale, alpha, active,
            option.amount and 0.028 or nil)
        return
    end
    local pxW, pxH = getPixelSize()
    -- Keep fine lettering on whole pixels and use all but the one-pixel rim.
    local h = math.floor(0.0165 * scale / pxH + 0.5) * pxH
    local w = 2 * h / aspect
    local left = math.floor((x - w * 0.5) / pxW + 0.5) * pxW
    local bottom = math.floor((y - h * 0.5) / pxH + 0.5) * pxH
    local edge, fill = active and wheel.paper or STYLE.ACTION_EDGE, wheel.fill
    drawRoundedRect(left, bottom, w, h, 0.003 * scale, edge[1], edge[2], edge[3], alpha)
    drawRoundedRect(left + pxW, bottom + pxH, w - 2 * pxW, h - 2 * pxH,
        0.003 * scale - pxH, fill[1], fill[2], fill[3], alpha)
    if h > 2 * pxH then wheel.drawBrand(option.brandIcon, left + w * 0.5, bottom + h * 0.5, h - 2 * pxH, alpha) end
end

local function drawStorageSlot(option, slot, x, y, scale, alpha, color)
    if alpha <= 0 then return end
    if option.empty then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextColor(color[1], color[2], color[3], alpha)
        renderText(x, y - 0.008 * scale, 0.018 * scale, tostring(slot))
        setTextColor(1, 1, 1, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
    else
        local icon = option.caseTile ~= nil and getCaseIcon(option.caseTile) or getPathIcon(option.icon)
        drawCentered(icon, x, y, 0.040 * scale, color, alpha)
    end
end

local function drawCase()
    local x, y = pointLook.project(nil, caseWheel.worldX, caseWheel.worldY, caseWheel.worldZ)
    if x == nil then return end
    if caseWheel.previewOnly then return serviceMarker.drawLocator(x, y) end
    local progress = getCaseProgress()
    local waiting = pendingTransfer ~= nil and pendingTransfer.target == caseWheel.target and not pendingTransfer.returning
    if (caseWheel.expanded and progress < 1) or (progress == 0 and not waiting) then
        local returning = progress == 0 and caseWheel.returnAction ~= nil
        local detail = serviceMarker.equipmentDetail(caseWheel, x, y, caseWheel.expanded or caseWheel.returnFocused,
            caseWheel.nearby, caseWheel.marker)
        local alpha = (1 - progress) * detail
        if detail == 0 then
            serviceMarker.drawDisk(x, y, STYLE.DOT_DIAMETER, wheel.fill, wheel.paper, 0)
            return
        end
        if returning then
            -- Returning an item is an action: use the same pill as the vehicle toolbox action.
            if detail < 1 then serviceMarker.drawDisk(x, y, STYLE.DOT_DIAMETER, wheel.fill, wheel.paper, 0, nil, 1 - detail) end
            caseWheel.pillHalfWidth, caseWheel.pillHeight = drawPill(x, y, getCaseIcon(5), caseWheel.returnText,
                caseWheel.returnFocused, alpha, false, false, nil, nil,
                1 + STYLE.ACTION_GROWTH * wheel.focusScale(caseWheel, caseWheel.returnFocused))
        else
            caseWheel.pillHalfWidth, caseWheel.pillHeight = nil, nil
            local diameter = STYLE.getCaseMarkerDiameter(caseWheel.target)
            local iconScale = diameter == STYLE.SKID_MARKER_DIAMETER and 0.59 or 0.68
            if diameter ~= STYLE.SKID_MARKER_DIAMETER then
                local scale, pulse = serviceMarker.softWave(g_time)
                if pulse > 0 then drawCentered(mainRing, x, y, diameter * scale, wheel.accent, pulse * alpha) end
            end
            diameter = serviceMarker.size(diameter, detail)
            local masks = serviceMarker.drawDisk(x, y, diameter, wheel.fill, wheel.paper, detail, nil, 1 - progress)
            drawCentered(masks[1], x, y, diameter, wheel.paper, 0.38 * alpha)
            drawCentered(getCaseIcon(0), x, y, diameter * iconScale, wheel.paper, alpha)
        end
    end
    pointLook.drawStorageWheel(caseWheel, "case", x, y, progress)
end

local function drawBoxWheel(point)
    pointLook.drawStorageWheel(boxWheel, "box", point.x, point.y, getBoxProgress())
end

-- The second line under the wheel: the block reason of the aimed option, or the state it changes.
function M.getInspectionOptionSubLabel(target, option, point)
    local warning = point ~= nil and getPointWarning(point) or nil
    if warning ~= nil or option == nil or option.action ~= "batteryTerminals" then return warning, nil, warning and "blocked" end
    if ADS_Electrical.areBatteryTerminalsDisconnected(target) then
        return g_i18n:getText("ads_battery_terminals_status_disconnected"), WARNING_COLOR, "warning"
    end
    local ok = ADS_ConsumableTooltip ~= nil and ADS_ConsumableTooltip.COLORS ~= nil
        and ADS_ConsumableTooltip.COLORS.OK or {0.30, 0.78, 0.25}
    return g_i18n:getText("ads_battery_terminals_status_connected"), ok, "success"
end

local function drawStoreMarker()
    local x, y = storeMarker.drawX, storeMarker.drawY
    if x == nil then return end
    local focused = storeMarker.focused
    local alpha = storeMarker.enabled and 1 or 0.70
    local danger = storeMarker.cancelEvacuation == true or storeMarker.cancelWork == true or storeMarker.autoMode == "stop"
    -- Back and its companion action share a single dot at the vehicle anchor.
    if not danger then
        local detail = storeMarker.hub and storeMarker.hub.markerDetail
            or serviceMarker.equipmentDetail(storeMarker, x, y, focused, storeMarker.nearby, storeMarker.target.rootNode)
        if not storeMarker.hub and detail < 1 then
            serviceMarker.drawDisk(x, y, STYLE.DOT_DIAMETER, wheel.fill, wheel.paper, 0, nil, 1 - detail)
        end
        if detail == 0 then return end
        alpha = alpha * detail
    end
    local icon = storeMarker.cancelEvacuation and getPathIcon(M.evacuationOption.icon)
        or (danger and getPathIcon(STYLE.CANCEL_WORK_ICON))
        or (storeMarker.showCart and getPathIcon(wrench.PARTS_ICON))
        or (storeMarker.autoInspect and getPathIcon(storeMarker.autoMode == "report"
            and STYLE.VIEW_REPORT_ICON or STYLE.AUTO_INSPECT_ICON) or getCaseIcon(5))
    local highlight
    local feedback = wrench.cartFeedback
    if storeMarker.showCart and wrench.repair and storeMarker.target == vehicle and feedback ~= nil
        and y > STYLE.PILL_HEIGHT * 0.5 and y < 1 - STYLE.PILL_HEIGHT * 0.5 then
        -- Start the single pulse only when the Parts button is actually on screen.
        feedback.pulseStartedAt = feedback.pulseStartedAt or g_time
        local elapsed = g_time - feedback.pulseStartedAt
        local duration = ADS_Config.SERVICE_POINTS.REPAIR_CART_PULSE_MS
        if elapsed < duration then highlight = math.sin(math.pi * elapsed / duration) end
    end
    local halfWidth, height = drawPill(x, y, icon, storeMarker.text, focused and storeMarker.enabled,
        alpha, false, danger, highlight, storeMarker.pillWidth, storeMarker.actionScale)
    -- Aim in updateStoreMarker uses the size drawn last frame.
    storeMarker.halfWidth, storeMarker.height = halfWidth, height
    if focused and storeMarker.warning ~= nil then
        caption.draw("store", caption.marker(storeMarker.target, "store", true), x, y - height * 0.5 - STYLE.PILL_GAP - 0.017,
            storeMarker.warning, 1, 0.015, nil, "blocked")
    end
end

-- The last two tiles after the arc sequence are the shaded track and the tip.
-- Cache by step, not by point: zone and component rings can differ in one frame.
local function getProgressFrame(frame)
    if progressFrames[frame] ~= nil then return progressFrames[frame] end
    local index = frame - 1
    local column, row = index % PROGRESS_COLUMNS, math.floor(index / PROGRESS_COLUMNS)
    local tile = {uv = GuiUtils.getUVs({column * PROGRESS_TILE, row * PROGRESS_TILE, PROGRESS_TILE, PROGRESS_TILE},
        PROGRESS_ATLAS_SIZE)}
    if frame < PROGRESS_STEPS then
        local angle = frame * 2 * math.pi / PROGRESS_STEPS
        tile.x, tile.y = math.sin(angle) * 41 / 96, math.cos(angle) * 41 / 96
    end
    progressFrames[frame] = tile
    return tile
end

local function drawProgressRing(x, y, diameter, progress, color, alpha, static)
    local overlay = getPathIcon(PROGRESS_TEXTURE)
    diameter = diameter * 1.37
    overlay:setUVs(getProgressFrame(PROGRESS_STEPS + 1).uv)
    drawCentered(overlay, x, y, diameter, PROGRESS_TRACK, alpha)
    if progress == false then
        -- Joining during generator startup/shutdown gives us the phase but
        -- no elapsed time. Rotate a short arc and restore the shared atlas.
        overlay:setUVs(getProgressFrame(PROGRESS_STEPS / 4).uv)
        overlay:setRotation(-2 * math.pi * (g_time % 1500) / 1500, diameter * 0.5 / g_screenAspectRatio, diameter * 0.5)
        drawCentered(overlay, x, y, diameter, color, alpha)
        overlay:setRotation(0, 0, 0)
        return
    end
    local frame = math.min(math.floor(progress * PROGRESS_STEPS), PROGRESS_STEPS)
    if frame <= 0 then return end
    local arc = getProgressFrame(frame)
    overlay:setUVs(arc.uv)
    drawCentered(overlay, x, y, diameter, color, alpha)
    -- Occupied slots are a static count. Only unfinished work has a moving tip.
    if not static and frame < PROGRESS_STEPS then
        overlay:setUVs(getProgressFrame(PROGRESS_STEPS + 2).uv)
        drawCentered(overlay, x + arc.x * diameter / g_screenAspectRatio, y + arc.y * diameter,
            diameter * 0.125, wheel.paper, alpha)
    end
end

function pointLook.drawStorageWheel(state, key, x, y, progress)
    local options = state.options
    if progress == 0 or not options or #options == 0 then return end
    local scale, detailAlpha = getWheelVisuals(progress)
    local count = #options
    for i, option in ipairs(options) do
        local aimed = i == state.choice
        local opacity = option.empty and (aimed and 0.80 or 0.53) or (option.enabled and 1 or 0.60)
        local rim = option.empty and (aimed and wheel.paper or STYLE.ACTION_EDGE) or nil
        local sx, sy, iconScale, color, sector = drawSector(x, y, scale, count, i,
            aimed and key, progress * opacity, not option.enabled, rim, option.empty)
        drawStorageSlot(option, i, sx, sy, iconScale, detailAlpha * opacity, color)
        if (option.brandIcon or option.tagText) and detailAlpha > 0 then
            -- On wider sectors the icon grows past the safe radius of the focus arc.
            local tagScale = math.min(iconScale, 0.94 * scale)
            wheel.drawStorageTag(option, sector, sx, sy, tagScale, detailAlpha * opacity, aimed and option.enabled)
        end
    end

    local back = state.back == true
    local tone = state.used == count and caption.colors.warning or wheel.accent
    local diameter = 0.080 * scale * (1 + 0.06 * wheel.focusScale(state, back))
    drawProgressRing(x, y, diameter, state.used / count, tone, progress, true)
    drawCentered(background, x, y, diameter, back and wheel.accent or wheel.fill, 0.98 * progress)
    drawCentered(serviceMarker.getMasks()[1], x, y, diameter, wheel.paper, 0.38 * progress)
    if detailAlpha <= 0 then return end
    local ink = back and wheel.ink or wheel.paper
    local icon, size = key == "box" and getPathIcon(BACK_ICON) or getCaseIcon(0), diameter * 0.37
    if key == "box" then
        icon:setRotation(BACK_ICON_ROTATION, size / g_screenAspectRatio * 0.5, size * 0.5)
    end
    drawCentered(icon, x, y + diameter * 0.14, size, ink, detailAlpha)
    if setTextBold then setTextBold(true) end
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(ink[1], ink[2], ink[3], detailAlpha)
    renderText(x, y - diameter * 0.31, diameter * 0.21, state.countText)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
    if setTextBold then setTextBold(false) end

    local selected = options[state.choice]
    local text = selected and (selected.wheelText or selected.text) or (back and g_i18n:getText(BACK_LABEL)) or state.freeText
    local blocked = selected and not selected.enabled and not selected.empty
    local detail = selected and (selected.modelName or selected.detail)
    local badges = selected and not selected.amount and selected.badges or nil
    caption.draw(key, state.choice, x, y - CASE_WHEEL_RADIUS - 0.062, text,
        detailAlpha * (blocked and 0.75 or 1), 0.016, selected and selected.empty and state.freeText or detail,
        blocked and "blocked" or (detail and "action" or nil), nil, badges, detail and selected)
end

local function drawMainMarker(point, selected, progress, alpha)
    local x, y = point.x, point.y
    local manual = progress == 0 and serviceTool == nil and manualInspectionVehicle ~= nil and manualInspectionVehicle == vehicle
    local scanning = manual and wrench.autoScan ~= nil and wrench.autoScan.vehicle == vehicle
    local aimed = manual and selected
    local t = aimed and getWheelProgress(g_time - (point.focusAt or g_time)) or 0
    local scale = 1 + STYLE.ACTION_GROWTH * (1 - (1 - t)^3)
    local diameter = STYLE.POINT_DIAMETER * STYLE.VEHICLE_SCALE * scale * (0.74 + 0.26 * (1 - progress)^3)
    local detail = point.markerDetail
    diameter = serviceMarker.size(diameter, detail)
    serviceMarker.drawDisk(x, y, diameter, aimed and wheel.accent or wheel.fill, wheel.paper, detail, nil, alpha)
    if detail == 0 then return end
    alpha = alpha * detail
    local masks = serviceMarker.getMasks(true)
    -- Both rim tiles share a centre and padding so the gap shrinks with the hub.
    local rimSize = diameter * 1.20
    drawCentered(masks[5], x, y, rimSize, wheel.paper, 0.53 * alpha)
    drawCentered(getIcon(point), x, y, diameter * 0.59, aimed and wheel.ink or wheel.paper, alpha)
    if scanning then
        -- Match the outer rim without changing the shared progress ring's other uses.
        drawProgressRing(x, y, diameter * 0.86, wrench.getAutoScanProgress() or 0, wheel.accent, alpha)
    else
        local active = aimed or progress > 0
        drawCentered(masks[6], x, y, rimSize, active and wheel.accent or wheel.paper, (active and 0.94 or 0.62) * alpha)
    end
    if manual then
        if backIcon == nil then backIcon = Overlay.new(modDirectory .. BACK_ICON, 0, 0, 0, 0) end
        local ring = STYLE.MAIN_DIAMETER * scale * STYLE.MAIN_RING_SCALE
        local height = STYLE.PILL_HEIGHT * 0.85 * scale
        local backY = y - ring * 0.5 - STYLE.PILL_GAP - height * 0.5
        drawPill(x, backY, backIcon, g_i18n:getText(getPointLabel(point)), selected, alpha, true, false, nil, nil, scale)
    end
end

-- A point read a moment ago sends out one ring in the reading's colour, as a scanned
-- component does in a zone. Drawn only while point.flashAt is set; clears it after.
function wrench.drawPointFlash(point, diameter, color, growth)
    if point.flashAt == nil then return end
    local age = g_time - point.flashAt
    local duration = point.problem and wrench.ALERT_FLASH_MS or wrench.POINT_FLASH_MS
    if age < 0 or age >= duration then
        point.flashAt = nil
        return
    end
    local progress = 1 - age / duration
    if point.problem then
        -- A folding marker must not pull the outgoing wave back toward its centre.
        if point.alertStartedAt ~= point.flashAt then
            point.alertStartedAt, point.alertDiameter = point.flashAt, diameter
        end
        drawCentered(mainRing, point.x, point.y, point.alertDiameter * (1.05 + 1.10 * (1 - progress)),
            STYLE.ACTION_CORAL, 0.95 * progress * progress)
        return
    end
    drawCentered(mainRing, point.x, point.y, diameter * STYLE.MAIN_RING_SCALE * (1 + (growth or 0.55) * (1 - progress)),
        color or CREAM, 0.85 * progress * progress * point.markerDetail)
end

-- Shared service and equipment masks are created on the first visible marker.
function serviceMarker.getMasks(withVehicle)
    local masks = serviceMarker.masks
    -- Shared rim, dashed rim, focus arc and shadow, then two vehicle-only lines.
    if masks[1] == nil then
        for i = 0, 3 do
            local overlay = Overlay.new(modDirectory .. "images/textures/ui/servicePointFocus.dds", 0, 0, 0, 0)
            overlay:setUVs(GuiUtils.getUVs({i % 2 * MASK_SIZE, math.floor(i / 2) * MASK_SIZE,
                MASK_SIZE, MASK_SIZE}, {2 * MASK_SIZE, 2 * MASK_SIZE}))
            masks[#masks + 1] = overlay
        end
    end
    if withVehicle and masks[5] == nil then
        for i = 0, 1 do
            local overlay = Overlay.new(modDirectory .. "images/textures/ui/servicePointVehicle.dds", 0, 0, 0, 0)
            overlay:setUVs(GuiUtils.getUVs({i * MASK_SIZE, 0, MASK_SIZE, MASK_SIZE}, {2 * MASK_SIZE, MASK_SIZE}))
            masks[5 + i] = overlay
        end
    end
    return masks
end

-- Reuse the solid disk for the keyline and core. A reduced outline texture
-- would leave less than a pixel of rim at the peripheral size.
function serviceMarker.drawDisk(x, y, diameter, fill, dotColor, detail, missing, alpha)
    alpha = alpha or 1
    local masks
    if detail > 0 then
        masks = serviceMarker.getMasks()
        drawCentered(masks[4], x, y - diameter * 0.034, diameter * 1.26, wheel.shadow, 0.48 * detail * alpha)
    end
    drawCentered(background, x, y, diameter, fill, 0.98 * alpha)
    if detail < 1 then
        drawCentered(background, x, y, diameter * 0.72, missing and wheel.paper or dotColor, (1 - detail) * alpha)
        if missing then drawCentered(background, x, y, diameter * 0.40, wheel.fill, (1 - detail) * alpha) end
    end
    return masks
end

function serviceMarker.drawBase(point, diameter, fill, dotColor, missing)
    if point.problem and point.markerDetail < 1 then
        -- Cross-fade the exclamation mark into the component at the same anchor.
        local x, y, alpha = point.x, point.y, 1 - point.markerDetail
        local masks = serviceMarker.drawDisk(x, y, diameter, fill, dotColor, 1)
        local paper = wheel.paper
        drawCentered(background, x, y, diameter * 0.90, STYLE.ACTION_CORAL, alpha)
        drawCentered(background, x, y, diameter * 0.73, fill, 1)
        local stroke = diameter * 0.14
        drawRoundedRect(x - stroke * 0.5 / g_screenAspectRatio, y - diameter * 0.04,
            stroke / g_screenAspectRatio, diameter * 0.32, stroke * 0.5, paper[1], paper[2], paper[3], alpha)
        drawCentered(background, x, y - diameter * 0.20, stroke, paper, alpha)
        return masks
    end
    return serviceMarker.drawDisk(point.x, point.y, diameter, fill, dotColor, point.markerDetail, missing)
end

function serviceMarker.draw(point, selected, target, phase, progress)
    local x, y = point.x, point.y
    local missing = point.partMissing
    local reading = not target and point.conditionColor or nil
    if point.problem and manualPoints.overfilled(point) then reading = ADS_ConsumableTooltip.COLORS.CRITICAL end
    local dotColor = reading or (target and wheel.accent or wheel.paper)
    local detail = point.markerDetail
    if detail == 0 then
        serviceMarker.drawBase(point, STYLE.DOT_DIAMETER, wheel.fill, dotColor, missing)
        return
    end
    local working = progress ~= nil
    local aimed = selected and not working and not missing
    -- Unread manual checks share tool focus. Keep a known reading on graphite.
    local active = aimed and reading == nil and not point.blockKey
    local diameter = detail < 1 and point.clipRadius * 2 or getMarkerDiameter(point, false)
    if selected or working then
        local t = working and 1 or getWheelProgress(g_time - (point.focusAt or g_time))
        diameter = diameter * (1 + (STYLE.FOCUS_SCALE - 1) * (1 - (1 - t)^3))
    end

    -- One wave per tool cycle, with a quiet final quarter. No colour cycling under the reticle.
    if target and not selected and not missing and not working and phase ~= nil and phase < 0.75 then
        local fade = 1 - phase / 0.75
        drawCentered(mainRing, x, y, diameter * (1.55 - 0.48 * fade * fade), wheel.accent, 0.68 * fade * fade * detail)
    end
    if not working and not missing then wrench.drawPointFlash(point, diameter, reading, 0.30) end
    local fill, arcAlpha = caption.markerTint(point.visual, active, wheel.accent, point.focusAt)
    if working or missing or reading or point.blockKey then fill = wheel.fill end
    local masks = serviceMarker.drawBase(point, diameter, fill, dotColor, missing)
    if missing then
        drawCentered(masks[2], x, y, diameter, UNSCANNED_ACCENT_AIMED, 0.85 * detail)
    elseif working then
        drawCentered(masks[1], x, y, diameter, wheel.paper, 0.34)
    elseif reading ~= nil then
        drawCentered(outline, x, y, diameter, reading, detail)
    else
        local compatible = target and not active and not (selected and point.blockKey)
        drawCentered(masks[1], x, y, diameter, compatible and wheel.accent or wheel.paper,
            (compatible and 1 or 0.34) * detail)
    end
    if aimed then
        drawCentered(masks[3], x, y, diameter * 1.26, point.blockKey and wheel.paper or wheel.accent, arcAlpha)
    end
    local color = active and wheel.ink or wheel.paper
    if not target and not reading and not working and not missing and not active then color = UNSCANNED_ICON end
    if working then drawProgressRing(x, y, diameter, progress, wheel.accent, 1) end
    return diameter, color
end

function findingIcon.draw(x, y, diameter, color, alpha, idle)
    if findingIcon.mark == nil then
        findingIcon.mark = GuiUtils.getUVs({0, 0, 128, 128}, {256, 128})
        findingIcon.corners = GuiUtils.getUVs({128, 0, 128, 128}, {256, 128})
    end
    local pulse = 0
    if idle then
        -- Keep the marker still. Only the glyph brightens and its corners draw in.
        local phase = (g_time % STYLE.FINDING_PERIOD_MS) / STYLE.FINDING_PERIOD_MS
        if phase > 0.55 then
            pulse = 0.5 - 0.5 * math.cos((phase - 0.55) / 0.45 * 2 * math.pi)
            for i = 1, 3 do findingIcon.tint[i] = color[i] + (wheel.paper[i] - color[i]) * pulse end
            color = findingIcon.tint
        end
        alpha = alpha * (0.88 + 0.12 * pulse)
    end
    local icon = getPathIcon(findingIcon.texture)
    local size = diameter * 0.60
    icon:setUVs(findingIcon.mark)
    drawCentered(icon, x, y, size, color, alpha)
    icon:setUVs(findingIcon.corners)
    drawCentered(icon, x, y, size * (1 - 0.08 * pulse), color, alpha * (0.74 + 0.26 * pulse))
end

local function drawMarker(point, phase, progress, hubAlpha)
    if point.problem and point.markerDetail == 0 then
        wrench.drawPointFlash(point, STYLE.ALERT_DIAMETER, STYLE.ACTION_CORAL)
        serviceMarker.drawBase(point, STYLE.ALERT_DIAMETER, wheel.fill, STYLE.ACTION_CORAL)
        return
    end
    if point.key == "inspection" and inspectionWheel.progress == 0 and isBoxWheelShown() then
        drawBoxWheel(point)
        return
    end
    if point.key == "inspection" and inspectionWheel.progress > 0 then
        local progress = inspectionWheel.progress
        local scale, detailAlpha = getWheelVisuals(progress)
        local options = getInspectionOptions()
        for i, option in ipairs(options) do
            local selected = inspectionWheel.choice == i
            local blocked = option.disabled or (selected and point.blockKey ~= nil)
            local sx, sy, iconScale, color = drawSector(point.x, point.y, scale, #options, i,
                selected and "inspection", progress, blocked)
            if not (previewPoint == point and inspectionWheel.selectedChoice == i) then
                local alpha = option.disabled and detailAlpha * STYLE.EMPTY_SLOT_ICON_ALPHA or detailAlpha
                drawCentered(getIcon(option), sx, sy, 0.042 * iconScale, blocked and UNSCANNED_ICON or color, alpha)
            end
        end
        drawMainMarker(point, false, progress, hubAlpha or 1)
        if inspectionWheel.choice ~= nil or (point == focus and point.blockKey ~= nil) then
            local warning, _, kind = M.getInspectionOptionSubLabel(vehicle, options[inspectionWheel.choice], point)
            caption.draw("inspection", inspectionWheel.choice, point.x, point.y - CASE_WHEEL_RADIUS - 0.062,
                g_i18n:getText(getPointLabel(point)), detailAlpha, 0.016, warning, kind)
        end
        return
    end
    if point.zone then
        wrench.drawZone(point, point == focus)
        return
    end
    local selected = point == focus or (point.skidFiller and point.aimed)
    if point.key == "inspection" then
        drawMainMarker(point, selected, 0, 1)
        return
    end
    local target = serviceTool ~= nil or dismantleMode or M.drainHoseMode or point.skidFiller
        or manualPoints.isFastenerAction(point.key)
    if progress == nil and wrench.autoScan ~= nil then progress = wrench.getScanProgress(point) end
    if not point.skidFiller then
        point.visual = caption.marker(point.greaseVehicle or vehicle, point.key, selected)
    end
    local diameter, iconColor = serviceMarker.draw(point, selected, target, phase, progress)
    if diameter == nil then return end
    local alpha = (point.partMissing and STYLE.EMPTY_SLOT_ICON_ALPHA or 1) * point.markerDetail
    if point.finding and point.conditionKey == nil then
        findingIcon.draw(point.x, point.y, diameter, iconColor, alpha, not selected and progress == nil)
    else
        local icon = point.skidFiller and getPathIcon(point.icon or "images/icons/workshop/workshop_fluid_top_up.dds")
            or getIcon(point)
        drawCentered(icon, point.x, point.y, diameter * 0.59, iconColor, alpha)
    end
    if selected then
        if point.skidFiller then
            caption.draw("filler", point.visual, point.x, point.y - 0.053 * STYLE.FOCUS_SCALE,
                g_i18n:getText(point.title or "ads_ws_detail_top_up"), 1, 0.017,
                g_fillTypeManager:getFillTypeTitleByIndex(point.fillType))
            return
        end
        local label = getPointLabel(point)
        if not target then
            drawManualInspection(point, label)
            return
        end
        local title = g_i18n:getText(label)
        if point.filter then
            local filterName = g_i18n:getText(ADS_Consumables.getFieldFilterNameKey(point.key, vehicle))
            title = title .. " · " .. filterName
        elseif usingGrease and (point.harvestGrease or M.isMowerServiceTarget(point.greaseVehicle)
            or (ADS_Headers ~= nil and ADS_Headers.getProfile(point.greaseVehicle) ~= nil)) then
            local name = ADS_Consumables.getConsumableNameKey(point.greaseVehicle, point.key, point.title)
            title = title .. " · " .. g_i18n:getText(name)
        elseif pourFluidKey ~= nil then
            local key = ADS_Consumables.getFluidServiceKey ~= nil
                and ADS_Consumables.getFluidServiceKey(vehicle, point.key) or point.key
            local fluidName = ADS_Consumables.getConsumableNameKey(vehicle, key,
                point.title or "ads_ws_consumable_motor_oil")
            title = title .. " · " .. g_i18n:getText(fluidName)
        elseif serviceTool == nil and M.drainHoseMode then
            local fluidName = ADS_Consumables.getConsumableNameKey(point.greaseVehicle or vehicle, point.key, point.title or point.label)
            title = title .. " · " .. g_i18n:getText(fluidName)
        elseif serviceTool == nil and dismantleMode then
            title = title .. " · " .. g_i18n:getText(point.title)
        end
        local warning = getPointWarning(point)
        local kind = warning and "blocked"
        if warning == nil then
            local unusedColor
            warning, unusedColor, kind = M.getDrainForecast(point)
        end
        if warning == nil and usingGrease and point.harvestGrease then
            local tier = ADS_Consumables.getRecommendedGreaseType(point.key, point.greaseVehicle)
            if tier ~= nil then
                warning = g_i18n:getText("ads_spec_state_recommended") .. " · " ..
                    g_i18n:getText("ads_grease_type_" .. string.lower(tier))
                kind = "info"
            end
        end
        local badges = usingGrease and point.key == "implementJointLubrication" and ADS_ImplementState ~= nil
            and ADS_ImplementState.isTractorFrontLoader ~= nil
            and ADS_ImplementState.isTractorFrontLoader(point.greaseVehicle)
            and {ADS_Utils.getVehicleNameBadge(point.greaseVehicle)} or nil
        caption.draw("point", point.visual, point.x, point.y - 0.053 * STYLE.FOCUS_SCALE, title, 1, 0.017, warning, kind, nil, badges)
    end
end

local function ensureMarkerOverlays()
    if background == nil then
        background = createMask(0)
        outline = createMask(1)
        mainRing = Overlay.new(modDirectory .. MAIN_RING_TEXTURE, 0, 0, 0, 0)
    end
end

-- Reuse numeric screen bounds only. No reference to a temporary mount or item
-- survives the pass, and only the foreground caption needs a neighbour scan.
caption.bounds = {}
function caption.beginFocus(x, y, radius)
    caption.focusX, caption.focusY = x, y
    caption.focusRadius = radius or STYLE.SKID_MARKER_DIAMETER * STYLE.FOCUS_SCALE * 0.63
    caption.bounds.count, caption.neighbours = 0, caption.bounds
end

function caption.addNeighbour(x, y, radius)
    local points = caption.neighbours
    if not points then return end
    local i = points.count + 1
    local p = points[i]
    if not p then
        p = {}
        points[i] = p
    end
    p.screenX, p.screenY, p.radius = x, y, radius
    points.count = i
end

function serviceMarker.drawLocator(x, y)
    caption.addNeighbour(x, y, STYLE.DOT_DIAMETER * 0.5)
    ensureMarkerOverlays()
    serviceMarker.drawDisk(x, y, STYLE.DOT_DIAMETER, wheel.fill, wheel.paper, 0)
end

--- Draw the HUD's round service badge with the caller's outline color.
function M.drawPointBadge(iconPath, x, y, diameter, accent, ...)
    ensureMarkerOverlays()
    drawCentered(background, x, y, diameter, MARKER_BACKGROUND, 0.98, ...)
    drawCentered(outline, x, y, diameter, accent, 1, ...)
    drawCentered(getPathIcon(iconPath), x, y, diameter * 0.59, CREAM, 1, ...)
end

-- The badge of an ordered part at the upper right edge of a sector icon or a marker.
function wrench.drawOrderBadge(x, y, diameter, orderState, radial, alpha, scale)
    local badge = wrench.ORDER_BADGES[orderState]
    if badge == nil then return end
    alpha = alpha or 1
    -- In dense wheels place the badge along the spoke, clear of the next component.
    if radial then
        local offset = 0.023 * (scale or 1)
        x, y = x + radial.x * offset / g_screenAspectRatio, y + radial.y * offset
    else
        x, y = x + diameter * 0.40 / g_screenAspectRatio, y + diameter * 0.40
    end
    local size = math.min(0.022, diameter * 0.64)
    drawCentered(background, x, y, size * 1.14, wheel.fill, alpha)
    drawCentered(background, x, y, size, badge.fill, alpha)
    drawCentered(outline, x, y, size, badge.accent or wrench.ORDERED_COLOR, alpha)
    drawCentered(getPathIcon(badge.icon or wrench.PARTS_ICON), x, y, size * 0.70, badge.accent or CREAM, alpha)
end

-- Equipment and zone hubs use one ring at a time so progress never hides the condition rim.
function wrench.drawZoneHub(point, diameter, icon, accent, aimed, progress, orderState, missing, paused, pageText)
    local x, y, detail = point.x, point.y, point.markerDetail
    local masks = serviceMarker.drawBase(point, diameter, wheel.fill, accent, missing)
    drawCentered(missing and masks[2] or outline, x, y, diameter, accent, (aimed and 1 or 0.82) * detail)
    if pageText then
        drawCentered(icon, x, y + diameter * 0.13, diameter * 0.40, wheel.paper, detail)
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextBold(true)
        local size = fitCaptionText(pageText, 0.013, diameter * 0.72 / g_screenAspectRatio)
        setTextColor(wheel.paper[1], wheel.paper[2], wheel.paper[3], detail)
        renderText(x, y - diameter * 0.32, size, pageText)
        setTextColor(1, 1, 1, 1)
        setTextBold(false)
        setTextAlignment(RenderText.ALIGN_LEFT)
    else
        drawCentered(icon, x, y, diameter * 0.59, wheel.paper, (missing and STYLE.EMPTY_SLOT_ICON_ALPHA or 1) * detail)
    end
    if progress ~= nil then
        drawProgressRing(x, y, diameter, progress, paused and wheel.paper or wheel.accent, 1)
    elseif aimed then
        drawCentered(masks[3], x, y, diameter * 1.26, wheel.accent, 1)
    end
    wrench.drawOrderBadge(x, y, diameter, orderState)
end

-- Retain only the wheel's visual progress. Selection and hit testing still use the full-size ring.
function wrench.getZoneWheelProgress(point, selected)
    local start = point.zoneWheelAt
    if start == nil or point.zoneWheelFrame < caption.frame - 1 then
        if not selected then
            point.zoneWheelAt = nil
            return 0
        end
        start = point.focusAt or g_time
        point.zoneWheelAt, point.zoneWheelOpen = start, true
    end
    local progress = getWheelProgress(g_time - start)
    if not point.zoneWheelOpen then progress = 1 - progress end
    if selected ~= point.zoneWheelOpen then
        point.zoneWheelOpen = selected
        point.zoneWheelAt = g_time - (selected and progress or 1 - progress) * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    end
    if progress == 0 and not selected then point.zoneWheelAt = nil end
    point.zoneWheelFrame = caption.frame
    return progress
end

-- A zone marker: grey until a component is known, then the colour of its worst status.
-- Aimed, its sectors unfold around it (one per component, in reveal order); the aimed
-- sector names its component and status below, the hub names the zone and its progress.
function wrench.drawZone(point, selected)
    if wrench.component ~= nil and wrench.component.point == point then
        point.zoneWheelAt = nil
        wrench.drawRepairMenu(point, wrench.component)
        return
    end
    local repairSection, repairProgress, repairOrder = wrench.getActiveRepair(point)
    if repairSection ~= nil then
        point.zoneWheelAt = nil
        local mgView = ADS_PlayerWorkshop ~= nil and ADS_PlayerWorkshop.getMiniGameView ~= nil
            and ADS_PlayerWorkshop.getMiniGameView() or nil
        if mgView ~= nil and mgView.vehicle == vehicle and mgView.componentId == repairSection.componentId then
            wrench.drawDismantleBolts(point, repairSection, repairProgress, repairOrder, mgView)
            return
        end
        local working = repairOrder == nil or repairOrder.hold == nil
        local diameter = getMarkerDiameter(point, true) * STYLE.ZONE_SCALE
        wrench.drawZoneHub(point, diameter, getPathIcon(repairSection.icon),
            repairSection.known and (not repairSection.stale or repairSection.defectRevealed)
                and repairSection.color or UNSCANNED_ACCENT, true, repairProgress, nil,
            repairSection.installed == false, not working)
        return
    end
    local inspectionMode = wrench.level ~= nil
    local zoneGreyed = (inspectionMode and point.pending ~= false) or (not inspectionMode and point.allStale == true)
    local accent = not zoneGreyed and point.conditionColor or UNSCANNED_ACCENT_AIMED
    if point.problem and zoneGreyed then accent = wrench.CRITICAL_COLOR end
    if point.markerDetail == 0 then
        point.zoneWheelAt = nil
        serviceMarker.drawBase(point, STYLE.DOT_DIAMETER, wheel.fill, accent)
        return
    end
    local progress, activeComponentId, stepProgress = wrench.getScanProgress(point)
    local sections = point.sections
    local count = #sections
    local wheelProgress = wrench.getZoneWheelProgress(point, selected and count >= 1 and count <= 16)
    if wheelProgress > 0 and count >= 1 and count <= 16 then
        local scale, detailAlpha = getWheelVisuals(wheelProgress)
        local allowFlash = wrench.flashVehicle == vehicle
        for i, section in ipairs(sections) do
            local isScanning = activeComponentId ~= nil and section.componentId == activeComponentId
            local highlighted = selected and (wrench.section == i or isScanning)
            -- Never expose an old reading via the rim while its icon is hidden.
            local missing = section.installed == false
            local visible = section.defectRevealed or (section.known and
                ((inspectionMode and section.done) or (not inspectionMode and not section.stale)))
            local baseColor = not missing and visible and section.color or UNSCANNED_ICON
            local iconAlpha = missing and STYLE.EMPTY_SLOT_ICON_ALPHA or (visible and 1
                or (inspectionMode and section.known and not isScanning and wrench.SCAN_PENDING_ALPHA or 0.85))
            local sx, sy, iconScale = drawSector(point.x, point.y, scale, count, i, highlighted and "zone",
                0.95 * wheelProgress, false, baseColor, missing)
            local size = 0.036 * iconScale
            if highlighted then drawCentered(background, sx, sy, size * 1.32, wheel.fill, detailAlpha) end
            if isScanning then
                drawProgressRing(sx, sy, size * 0.88, stepProgress, wheel.accent, detailAlpha)
                size = size * 0.83
            end
            local drawColor = baseColor
            local flashAge = allowFlash and section.flashAt ~= nil and (g_time - section.flashAt) or nil
            if flashAge ~= nil and flashAge >= 0 and flashAge < wrench.SCAN_FLASH_MS then
                local fade = 1 - flashAge / wrench.SCAN_FLASH_MS
                local ease = fade * fade
                size = size * (1 + 0.16 * ease)
                local blend = 0.75 * ease
                for c = 1, 3 do
                    wrench.flashColor[c] = baseColor[c] + (CREAM[c] - baseColor[c]) * blend
                end
                drawColor = wrench.flashColor
                drawCentered(mainRing, sx, sy, 0.042 * iconScale * (1 + 0.35 * (1 - fade)), baseColor,
                    0.70 * ease * detailAlpha)
            elseif flashAge ~= nil then
                section.flashAt = nil
            end
            drawCentered(getPathIcon(section.icon), sx, sy, size, drawColor, iconAlpha * detailAlpha)
            wrench.drawOrderBadge(sx, sy, 0.036 * iconScale, section.orderState,
                count >= 11 and wheelLayouts[count][i] or nil, detailAlpha, scale)
        end
    end
    local diameter = point.clipRadius * 2
    wrench.drawPointFlash(point, diameter, accent)
    wrench.drawZoneHub(point, diameter, getIcon(point), accent, selected and wrench.section == nil,
        progress, point.orderState)
    if not selected then return end
    local section = wrench.section ~= nil and sections[wrench.section] or nil
    local notice = wrench.getCartNotice()
    if section ~= nil or notice ~= nil then
        -- Repair mode: a plaque under the ring says the component opens its jobs.
        local label = wrench.repair and g_i18n:getText("ads_wrench_choose_work") or nil
        local top = wrench.drawActionPlaque(point, label, false, notice)
        if top ~= nil then wrench.drawSectionPanel(point, top, section) end
        return
    end
    local labelY = point.y - (count >= 1 and CASE_WHEEL_RADIUS + 0.062 or 0.053 * STYLE.FOCUS_SCALE * STYLE.ZONE_SCALE)
    local warning = getPointWarning(point)
    local shownCount = inspectionMode and (point.doneCount or 0) or (point.knownCount or 0)
    local detail = warning or string.format(g_i18n:getText("ads_inspection_zone_progress"),
        shownCount, count)
    caption.draw("zone", caption.marker(vehicle, point.key, true), point.x, labelY, g_i18n:getText(point.title), 1, 0.017, detail,
        warning and "blocked" or (progress and "action" or "info"))
end

function wrench.drawInstallOption(option, sector, x, y, scale, color, alpha, selected)
    -- The upper corners of a horizontal tag sit closest to the rim on diagonal sectors.
    if math.abs(sector.x) > 0.1 and math.abs(sector.y) > 0.1 then
        scale = math.min(scale * 0.94, 0.96)
    end
    if option.tagText then
        local width = option.tier == "AFTERMARKET" and 0.040 or option.tier == "PREMIUM" and 0.034 or 0.029
        wheel.drawTextTag(sector, option.tagText, option.tagColor, nil, x, y + 0.019 * scale,
            scale, alpha, selected, width)
    end
    local iconY = y - 0.0025 * scale
    if selected then drawCentered(background, x, iconY, 0.034 * scale, wheel.fill, alpha) end
    drawCentered(getPathIcon(option.icon), x, iconY, 0.028 * scale, option.color, alpha)
    local size = fitCaptionText(option.sectorText, 0.011 * scale, 0.044 * scale / g_screenAspectRatio)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(color[1], color[2], color[3], alpha)
    renderText(x, y - 0.028 * scale, size, option.sectorText)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

function wrench.getCardCost(menu, seconds, price)
    seconds, price = seconds or 0, price or 0
    local cost = menu.cardCost
    if cost == nil or cost.seconds ~= seconds or cost.price ~= price then
        local text = ADS_PlayerWorkshop.formatRealDuration(seconds)
        if price > 0 then text = text .. "  ·  " .. g_i18n:formatMoney(price, 0, true, false) end
        cost = {seconds = seconds, price = price, text = text}
        menu.cardCost = cost
    end
    return cost.text
end

-- Only the ring scales. Keep the hub and hit targets stable as with the main wheel.
function wrench.drawRepairMenu(point, menu)
    local section = menu.section
    local options = wrench.getMenuOptions(menu)
    local count = #options
    local progress = menu.closingAt and math.max(0, menu.closeFrom - getWheelProgress(g_time - menu.closingAt))
        or getWheelProgress(g_time - menu.openedAt)
    local ringScale, alpha = getWheelVisuals(progress)
    local selectedBlocked
    for i, option in ipairs(options) do
        local state = not menu.buying and not menu.installing and menu.states[i] or nil
        local blocked = option.disabled or (option.type ~= nil and (state == nil or not state.allowed))
            or (option.buy and #menu.purchaseOptions == 0)
        local selected = menu.choice == i
        if selected then selectedBlocked = blocked end
        local x, y, scale, color, sector = drawSector(point.x, point.y, ringScale, count, i,
            selected and option.icon, (option == wrench.EMPTY_SLOT and 0.24 or 0.95) * progress, blocked)
        if option.installOption then
            wrench.drawInstallOption(option, sector, x, y, scale, color, alpha, selected)
        elseif option.tier ~= nil then
            local text = option.priceText
            local iconY = y + 0.009 * scale
            if selected and option.color ~= nil then
                drawCentered(background, x, iconY, 0.047 * scale, wheel.fill, alpha)
            end
            drawCentered(getPathIcon(option.icon), x, iconY, 0.042 * scale, option.color or color, alpha)
            local size = fitCaptionText(text, 0.014 * scale, 0.056 * math.min(1, scale) / g_screenAspectRatio)
            setTextAlignment(RenderText.ALIGN_CENTER)
            setTextColor(color[1], color[2], color[3], alpha)
            renderText(x, y - 0.024 * scale, size, text)
            setTextColor(1, 1, 1, 1)
            setTextAlignment(RenderText.ALIGN_LEFT)
        elseif option.icon then
            local icon, size = getPathIcon(option.icon), (option.step and 0.030 or 0.040) * scale
            if option.step then icon:setRotation(-option.step * BACK_ICON_ROTATION, size / g_screenAspectRatio * 0.5, size * 0.5) end
            drawCentered(icon, x, y, size, blocked and UNSCANNED_ICON or color, option.disabled and alpha * 0.4 or alpha)
            if option.step then icon:setRotation(0, 0, 0) end
        end
    end
    local diameter = getMarkerDiameter(point, true) * STYLE.ZONE_SCALE
    local pageText = menu.installing and menu.pageText
    if pageText then diameter = math.max(diameter, 0.064) end
    local color = section.known and (not section.stale or section.defectRevealed) and section.color or UNSCANNED_ACCENT_AIMED
    wrench.drawZoneHub(point, diameter, getPathIcon(section.icon), color, menu.choice == nil,
        nil, section.orderState, section.installed == false, nil, pageText)
    if menu.closingAt or alpha <= 0 then return end
    menu.awaitDraw = nil

    local option = options[menu.choice]
    local state = option ~= nil and not menu.buying and not menu.installing
        and option.type ~= nil and menu.states[menu.choice] or nil
    local part = option and option.installOption and option or state and state.allowed and state.singleInstallOption
    if part then
        local note = g_i18n:getText("ads_wrench_install_part") .. "  ·  "
            .. wrench.getCardCost(menu, part.realSeconds, state and state.price)
        drawInspectionCard(point.x, point.y - CASE_WHEEL_DIAMETER * CASE_SECTOR_OUTER - 0.012, {
            icon = getPathIcon(section.icon), title = g_i18n:getText(section.name), status = part.conditionText,
            color = part.color, note = note, alpha = alpha, key = section.componentId,
            badges = part.badges, hours = part.distanceText
        }, point.y)
        return
    end
    local label = option ~= nil and (option.text or g_i18n:getText(option.label)) or nil
    if menu.installing then
        wrench.drawActionPlaque(point, label, false, nil, selectedBlocked, selectedBlocked and menu.pageText)
        return
    end
    if option ~= nil and option.buy then
        label = string.format(label, g_i18n:getText(section.name))
    end
    local top = wrench.drawActionPlaque(point, label, true, wrench.getCartNotice(), selectedBlocked)
    if top == nil then return end

    local note, warning = section.description, false
    local status = section.text
    local cardColor = section.installed == false and UNSCANNED_ICON or section.color
    if option ~= nil and option.buy and #menu.purchaseOptions == 0 then
        note, warning = g_i18n:getText("ads_service_point_unavailable"), true
    elseif option ~= nil and option.tier ~= nil and menu.purchaseWarning ~= nil then
        note, warning = menu.purchaseWarning, true
    elseif state ~= nil and not state.allowed then
        note, warning = state.reason or g_i18n:getText("ads_service_point_unavailable"), true
    elseif state ~= nil then
        local details = wrench.getCardCost(menu, state.realSeconds, state.price)
        if option.install and state.candidates ~= nil and #state.candidates >= 2 then
            details = details .. "  ·  " .. string.format(g_i18n:getText("ads_wrench_choose_part"), #state.candidates)
        end
        note = label .. ": " .. details
    end
    if section.stale then status = status .. "  ·  " .. g_i18n:getText("ads_ws_freshness_stale") end
    drawInspectionCard(point.x, top, {
        icon = getPathIcon(section.icon), title = g_i18n:getText(section.name), status = status,
        color = cardColor, metrics = section.metrics, note = note, warning = warning,
        key = section.componentId, badges = section.badges, alpha = alpha
    }, point.y)
end

function wrench.getCartNotice()
    local feedback = wrench.cartFeedback
    if wrench.repair and feedback ~= nil and g_time < feedback.expiresAt then return feedback end
end

wrench.BOLT_ICON = "images/textures/ui/repairHexNut.dds"
wrench.SEAT_ZONE_TEXTURE = "images/textures/ui/seatTargetZone.dds"
wrench.SEAT_RING_TEXTURE = "images/textures/ui/seatMoveRing.dds"
wrench.REPAIR_EYE_ICON = "images/icons/inspection/inspection_quick_visual.dds"
wrench.REPAIR_EXCLAM_ICON = "images/textures/ui/repairNodeExclam.dds"
wrench.BOLT_DIAMETER = 0.030
wrench.BOLT_DIAMETER_AIMED = 0.039
wrench.BOLT_RING_RADIUS = 0.098
wrench.BOLT_HIT_RADIUS = 0.034
wrench.autoPill = {}
wrench.cancelPill = {key = "ads_ws_cancel_work"}

function wrench.getBoltRingRadius(view)
    -- Reserve the full travel of the seating ring so the buttons stay still as it shrinks.
    if view.phase == "seat" then
        local cfg = ADS_PlayerWorkshop.getMiniGameConfig()
        return (tonumber(cfg.SEAT_START_DIAM) or 0.322) * 0.5
    end
    local boltCount = #view.bolts
    if boltCount > 8 then return 0.114 end
    if boltCount > 6 then return 0.106 end
    return wrench.BOLT_RING_RADIUS
end

-- Input and rendering use their own camera projections of the same layout.
function wrench.getMiniGameRows(y, ringRadius, mode)
    -- Leave room for the bottom target's progress ring and the framed gauge.
    local barY = y - ringRadius - 0.050
    local autoY = barY - (mode == "repair" and 0.042 or 0.038)
    return barY, autoY, autoY - STYLE.PILL_HEIGHT - STYLE.PILL_GAP
end

function wrench.drawMiniGameActions(x, autoY, cancelY, mode, order)
    local auto, cancel = wrench.autoPill, wrench.cancelPill
    auto.key = mode == "repair" and "ads_minigame_auto_repair"
        or (mode == "install" and "ads_minigame_auto_install" or "ads_minigame_auto_dismantle")
    local orderId = order.id or 0
    if wrench.pillVehicle ~= vehicle or wrench.pillOrderId ~= orderId then wrench.focusedPill = nil end
    wrench.pillVehicle, wrench.pillOrderId = vehicle, orderId
    auto.halfWidth, auto.height = drawPill(x, autoY, getPathIcon(STYLE.AUTO_INSPECT_ICON),
        g_i18n:getText(auto.key), wrench.focusedPill == auto, 1, false, false, nil, nil,
        wrench.focusedPill == auto and STYLE.FOCUS_SCALE or 1)
    if wrench.getCancelTarget(order) ~= nil then
        cancel.halfWidth, cancel.height = drawPill(x, cancelY, getPathIcon(STYLE.CANCEL_WORK_ICON),
            g_i18n:getText(cancel.key), wrench.focusedPill == cancel, 1, false, true, nil, nil,
            wrench.focusedPill == cancel and STYLE.FOCUS_SCALE or 1)
    else
        cancel.halfWidth = nil
        if wrench.focusedPill == cancel then wrench.focusedPill = nil end
    end
end

function M.getMiniGameAction()
    return wrench.focusedPill ~= nil and wrench.focusedPill.key or nil
end

function M.clickMiniGameAction()
    local pill = wrench.focusedPill
    if pill == nil or vehicle == nil or wrench.pillVehicle ~= vehicle then return false end
    wrench.focusedPill = nil
    if pill == wrench.cancelPill then
        wrench.cancelWork(vehicle, wrench.pillOrderId)
    else
        ADS_PlayerWorkshop.requestAutoDismantle(vehicle, true)
        playMenuSound("select")
    end
    return true
end

function wrench.isPillAimed(pill, x, y)
    if pill.halfWidth == nil then return false end
    local dx, dy = getCaseAim(x, y)
    return math.abs(dx) <= pill.halfWidth * g_screenAspectRatio and math.abs(dy) <= pill.height * 0.5
end

function wrench.updateDismantleBolts(view, activePoint)
    wrench.focusedPill = nil
    if view == nil then
        wrench.pillVehicle = nil
        return
    end
    local reachable = activePoint ~= nil and activePoint.withinReach
    local order = reachable and ADS_PlayerWorkshop.getRunningSelfServiceOrder(vehicle) or nil
    local radius = wrench.getBoltRingRadius(view)
    if reachable and vehicle == wrench.pillVehicle and order ~= nil and wrench.pillOrderId == (order.id or 0) then
        local _, autoY, cancelY = wrench.getMiniGameRows(activePoint.y, radius, view.mode)
        if wrench.isPillAimed(wrench.autoPill, activePoint.x, autoY) then
            wrench.focusedPill = wrench.autoPill
        elseif wrench.isPillAimed(wrench.cancelPill, activePoint.x, cancelY) then
            wrench.focusedPill = wrench.cancelPill
        end
    end
    if not reachable or wrench.focusedPill ~= nil then
        if not reachable then wrench.pillVehicle = nil end
        if ADS_PlayerWorkshop.setMiniGameSeatAimed ~= nil then ADS_PlayerWorkshop.setMiniGameSeatAimed(false) end
        ADS_PlayerWorkshop.setMiniGameAimedBolt(nil)
        return
    end

    if view.phase == "seat" then
        ADS_PlayerWorkshop.setMiniGameAimedBolt(nil)
        if ADS_PlayerWorkshop.setMiniGameSeatAimed ~= nil then
            local dx, dy = getCaseAim(activePoint.x, activePoint.y)
            local seatRadius = getMarkerDiameter(activePoint, true) * STYLE.ZONE_SCALE * 0.65
            ADS_PlayerWorkshop.setMiniGameSeatAimed(math.sqrt(dx * dx + dy * dy) <= seatRadius)
        end
        return
    end
    if ADS_PlayerWorkshop.setMiniGameSeatAimed ~= nil then ADS_PlayerWorkshop.setMiniGameSeatAimed(false) end

    if (view.penaltyMs or 0) > 0 or #view.bolts == 0 then
        ADS_PlayerWorkshop.setMiniGameAimedBolt(nil)
        return
    end

    local layout = getWheelLayout(#view.bolts)
    local bestIdx, bestDist = nil, wrench.BOLT_HIT_RADIUS
    local isRepair = view.mode == "repair"
    for i, bolt in ipairs(view.bolts) do
        local aimable = isRepair and ((not bolt.inspected) or (bolt.faulty == true and bolt.status == "pending"))
            or (not isRepair and bolt.status == "pending" and (view.mode ~= "install" or i == view.nextBoltIndex))
        if aimable then
            local bx = activePoint.x + layout[i].x * radius / g_screenAspectRatio
            local by = activePoint.y + layout[i].y * radius
            local dx, dy = getCaseAim(bx, by)
            local dist = math.sqrt(dx * dx + dy * dy)
            if dist <= bestDist then
                bestDist = dist
                bestIdx = i
            end
        end
    end
    ADS_PlayerWorkshop.setMiniGameAimedBolt(bestIdx)
    return bestIdx
end

function wrench.drawBoltBadge(x, y, text, color, alpha)
    if text == nil or text == "" or alpha <= 0 then return end
    local aspect = g_screenAspectRatio
    local pxW, pxH = getPixelSize()
    setTextBold(true)
    local size, textWidth = fitCaptionText(text, 0.0135)
    local width, height = textWidth + 0.030 / aspect, 0.029
    x = math.clamp(x, width * 0.5 + 0.01, 0.99 - width * 0.5)
    y = math.clamp(y, 0.025, 0.975)
    local left, bottom = x - width * 0.5, y - height * 0.5
    caption.drawFrame(left, bottom, width, height, alpha, pxW, pxH)
    drawRoundedRect(left, bottom + 0.003, 0.0035 / aspect, height - 0.006, 0.00175,
        color[1], color[2], color[3], alpha)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(color[1], color[2], color[3], alpha)
    renderText(x, y - size * 0.38, size, text)
    setTextBold(false)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

-- Keep the tolerance band visible under the needle. Torque fails strictly above
-- the upper limit, whereas adjustment has its own inclusive overload threshold.
function wrench.gaugeColor(value, low, high, red)
    if (red and value >= red) or (not red and value > high) then return STYLE.ACTION_WARNING end
    if value >= low and value <= high then return caption.colors.success end
    return red and caption.colors.warning or wheel.accent
end

function wrench.drawGauge(x, y, value, low, high, red, hold)
    local aspect = g_screenAspectRatio
    local pxW, pxH = getPixelSize()
    local width, height = 0.176 / aspect, 0.010
    local left = x - width * 0.5
    local bottom = y - (hold and 0.001 or 0.005)
    local frameH = hold and 0.038 or 0.030
    local frameX, frameY = left - 0.014 / aspect, y - frameH * 0.5
    local tone = wrench.gaugeColor(value, low, high, red)
    caption.drawFrame(frameX, frameY, 0.204 / aspect, frameH, 1, pxW, pxH)
    drawRoundedRect(frameX, frameY + 0.003, 0.0035 / aspect, frameH - 0.006, 0.00175,
        tone[1], tone[2], tone[3], 1)
    local danger = red or high
    drawRoundedRect(left, bottom, width, height, 0.002, 0.064, 0.072, 0.060, 1)
    drawFilledRect(left + low * width, bottom, (high - low) * width, height, 0.25, 0.54, 0.125, 1)
    drawFilledRect(left + danger * width, bottom, (1 - danger) * width, height, 0.57, 0.13, 0.09, 1)
    for i = 1, 2 do
        local edge = left + (i == 1 and low or high) * width
        drawFilledRect(edge - pxW, bottom - 0.002, 2 * pxW, height + 0.004, 0.72, 0.97, 0.42, 1)
    end
    local needle = left + value * width
    local half = math.max(pxW, 0.0013 / aspect)
    drawFilledRect(needle - half - pxW, bottom - 0.003, 2 * (half + pxW), height + 0.006, 0, 0, 0, 0.52)
    drawFilledRect(needle - half, bottom - 0.003, 2 * half, height + 0.006, CREAM[1], CREAM[2], CREAM[3], 1)
    for i = 1, 3 do
        drawFilledRect(needle - i * half, bottom + height + i * 0.001, 2 * i * half, 0.001, CREAM[1], CREAM[2], CREAM[3], 1)
    end
    if hold then
        drawFilledRect(left, y - 0.012, width, 0.004, 0.08, 0.09, 0.08, 1)
        if hold > 0 then
            local ok = caption.colors.success
            drawFilledRect(left, y - 0.012, width * hold, 0.004, ok[1], ok[2], ok[3], 1)
        end
    end
end

wrench.doneFill = {0.014, 0.037, 0.018}

function wrench.drawWorkTarget(x, y, icon, tone, focused, dim, progress, angle, pingScale, pingAlpha)
    local diameter = focused and wrench.BOLT_DIAMETER_AIMED or wrench.BOLT_DIAMETER
    local alpha = dim and 0.46 or 1
    if not dim and not focused and pingAlpha > 0 then
        drawCentered(mainRing, x, y, diameter * pingScale, tone, pingAlpha)
    end
    drawCentered(background, x, y, diameter, focused and tone or wheel.fill, 0.98 * alpha)
    drawCentered(outline, x, y, diameter, focused and wheel.paper or tone, alpha * 0.75)
    local size = diameter * 0.62
    if angle and icon.setRotation then icon:setRotation(angle, size / g_screenAspectRatio * 0.5, size * 0.5) end
    drawCentered(icon, x, y, size, focused and wheel.ink or tone, alpha)
    if not dim and (focused or progress > 0) then
        drawProgressRing(x, y, diameter, progress, tone, 1)
    end
end

function wrench.drawFinishedTarget(x, y, clean)
    local diameter = wrench.BOLT_DIAMETER * (clean and 0.80 or 0.92)
    local alpha = clean and 0.78 or 1
    drawCentered(background, x, y, diameter, wrench.doneFill, alpha)
    drawCentered(outline, x, y, diameter, caption.colors.success, alpha * 0.78)
    drawCentered(getPathIcon(wrench.REPAIR_CHECK_ICON), x, y, diameter * 0.60, caption.colors.success, alpha)
end

function wrench.drawWorkFeedback(point, radius, view)
    if view.feedbackKey == nil or (view.feedbackAlpha or 0) <= 0 then return end
    -- A single slot above the ring keeps feedback away from adjacent targets.
    if wrench.feedbackKey ~= view.feedbackKey or wrench.feedbackIndex ~= view.feedbackBoltIndex
        or wrench.feedbackFrame ~= caption.frame - 1 or view.feedbackAlpha > wrench.feedbackAlpha then
        wrench.feedbackStart = g_time
    end
    wrench.feedbackKey, wrench.feedbackIndex = view.feedbackKey, view.feedbackBoltIndex
    wrench.feedbackFrame, wrench.feedbackAlpha = caption.frame, view.feedbackAlpha
    local lift = (1 - getWheelProgress(g_time - wrench.feedbackStart))^3
    local tone = view.feedbackKind == "perfect" and caption.colors.success
        or (view.feedbackKind == "bad" and STYLE.ACTION_WARNING or caption.colors.warning)
    wrench.drawBoltBadge(point.x, point.y + radius + 0.051 - 0.004 * lift,
        g_i18n:getText(view.feedbackKey), tone, view.feedbackAlpha * (1 - 0.75 * lift))
end

function serviceMarker.softWave(elapsed)
    local phase = (elapsed % STYLE.PING_PERIOD_MS) / STYLE.PING_PERIOD_MS
    local fade = math.max(0, 1 - phase * 1.5)^2
    return 1.12 + STYLE.PING_GROWTH * (1 - fade), STYLE.PING_ALPHA * fade
end

function wrench.drawDismantleBolts(point, repairSection, repairProgress, repairOrder, view)
    local aspect = g_screenAspectRatio
    local repair, install = view.mode == "repair", view.mode == "install"
    local seating = install and view.phase == "seat"
    local penalty = (view.penaltyMs or 0) > 0
    local diameter = getMarkerDiameter(point, true) * STYLE.ZONE_SCALE
    local radius = wrench.getBoltRingRadius(view)
    local value = math.clamp(view.gauge or 0, 0, 1)
    local low = math.clamp(view.repairZoneMin or 0, 0, 1)
    local high = math.clamp(view.repairZoneMax or low, low, 1)
    local red = math.clamp(view.repairRedThreshold or 0.84, high, 1)
    local target = view.adjustIndex or view.holdingIndex or view.aimedIndex
    local active = target and view.bolts[target]
    local seatActive = seating and view.seatState == "active"
    local seatFocused = seating and view.seatState == "ready" and view.seatAimed
    wrench.boltPulseStartedAt = wrench.boltPulseStartedAt or g_time
    local pingScale, pingAlpha = serviceMarker.softWave(g_time - wrench.boltPulseStartedAt)
    local accent = penalty and STYLE.ACTION_WARNING or wheel.accent
    if seatActive then
        local outer, inner = view.seatOuterDiam or 0.147, view.seatInnerDiam or 0.121
        local moving = view.seatRingDiam or outer
        local zone = getPathIcon(wrench.SEAT_ZONE_TEXTURE)
        local step = math.clamp(math.floor(tonumber(view.seatZoneStep) or 0), 0, 7)
        if wrench.seatStep ~= step then
            zone:setUVs(GuiUtils.getUVs({(step % 4) * 256, math.floor(step / 4) * 256, 256, 256}, {1024, 512}))
            wrench.seatStep = step
        end
        accent = view.seatInZone and caption.colors.success or (moving < inner and STYLE.ACTION_WARNING or CREAM)
        drawCentered(zone, point.x, point.y, outer, caption.colors.success, view.seatInZone and 1 or 0.83)
        drawCentered(getPathIcon(wrench.SEAT_RING_TEXTURE), point.x, point.y, moving, accent, 1)
    elseif seating and not penalty and not seatFocused and pingAlpha > 0 then
        drawCentered(mainRing, point.x, point.y, diameter * pingScale, wheel.accent, pingAlpha)
    end
    drawCentered(background, point.x, point.y, diameter, seatFocused and wheel.accent or wheel.fill, 0.98)
    drawCentered(outline, point.x, point.y, diameter, accent, 0.88)
    drawCentered(getPathIcon(repairSection.icon), point.x, point.y, diameter * 0.60,
        seatFocused and wheel.ink or (repairSection.known and repairSection.color or CREAM), penalty and 0.65 or 1)
    if penalty then
        local duration = math.max(view.penaltyDurationMs or (repair and 2600 or 5000), 1)
        drawProgressRing(point.x, point.y, diameter, math.clamp(view.penaltyMs / duration, 0, 1), accent, 1)
    elseif not seating then
        drawProgressRing(point.x, point.y, diameter, repairProgress, accent, 1)
    end

    if not seating and #view.bolts > 0 then
        local layout = getWheelLayout(#view.bolts)
        local boltIcon = not repair and getPathIcon(wrench.BOLT_ICON)
        for i, bolt in ipairs(view.bolts) do
            local x = point.x + layout[i].x * radius / aspect
            local y = point.y + layout[i].y * radius
            local dim = penalty or (install and i ~= view.nextBoltIndex)
            local focused = not dim and (i == view.aimedIndex or (view.holding and i == view.holdingIndex))
            if repair and not bolt.inspected then
                local inspecting = focused or (bolt.inspecting and not dim)
                wrench.drawWorkTarget(x, y, getPathIcon(wrench.REPAIR_EYE_ICON), inspecting and wheel.accent or wheel.paper,
                    inspecting, dim, bolt.inspectProgress or 0, nil, pingScale, pingAlpha)
            elseif bolt.status == "removed" or (repair and not bolt.faulty) then
                wrench.drawFinishedTarget(x, y, repair and not bolt.faulty)
            elseif repair then
                local adjusting = i == view.adjustIndex and not penalty
                local tone = adjusting and wrench.gaugeColor(value, low, high, red)
                    or (bolt.failed and STYLE.ACTION_WARNING or caption.colors.warning)
                wrench.drawWorkTarget(x, y, getPathIcon(wrench.REPAIR_EXCLAM_ICON), tone, focused or adjusting,
                    dim, bolt.holdProgress or 0, nil, pingScale, pingAlpha)
            else
                local tone = focused and wrench.gaugeColor(value, bolt.greenMin, bolt.greenMax)
                    or (bolt.failed and STYLE.ACTION_WARNING or wheel.paper)
                wrench.drawWorkTarget(x, y, boltIcon, tone, focused, dim, focused and value or 0,
                    bolt.angle or 0, pingScale, pingAlpha)
            end
        end
        if boltIcon and boltIcon.setRotation then boltIcon:setRotation(0, 0, 0) end
    end

    local y, autoY, cancelY = wrench.getMiniGameRows(point.y, radius, view.mode)
    if penalty then
        local key = repair and "ads_minigame_penalty_repair_slip"
            or (install and "ads_minigame_penalty_overtorque" or "ads_minigame_penalty_dropped")
        wrench.drawBoltBadge(point.x, y, string.format(g_i18n:getText(key), view.penaltyMs / 1000), STYLE.ACTION_WARNING, 1)
    elseif seating then
        if seatFocused or seatActive then
            local key = seatActive and "ads_minigame_action_seat_stop" or "ads_minigame_action_seat"
            wrench.drawBoltBadge(point.x, y, g_i18n:getText(key), accent, 1)
        end
    elseif active and repair then
        if target == view.adjustIndex then
            wrench.drawGauge(point.x, y, value, low, high, red, math.clamp(active.holdProgress or 0, 0, 1))
        elseif not active.inspected then
            local key = active.inspecting and "ads_minigame_action_inspect" or "ads_minigame_action_scan"
            wrench.drawBoltBadge(point.x, y, g_i18n:getText(key), wheel.accent, 1)
        end
    elseif active and active.status == "pending" then
        wrench.drawGauge(point.x, y, value, active.greenMin, active.greenMax)
    end
    wrench.drawMiniGameActions(point.x, autoY, cancelY, view.mode, repairOrder)
    wrench.drawWorkFeedback(point, radius, view)
end

-- The notice replaces the condition card. Otherwise reserve keeps the
-- card in place as the aim moves between action sectors.
function wrench.drawActionPlaque(point, label, reserve, notice, blocked, detail)
    local gap = 0.012
    local top = point.y - CASE_WHEEL_DIAMETER * CASE_SECTOR_OUTER - gap
    if notice ~= nil and label == nil then label = g_i18n:getText("ads_wrench_choose_work") end
    if label ~= nil then
        local bottom = caption.draw("job", label, point.x, top - 0.017, label, 1, 0.017, detail, blocked and "blocked" or nil)
        if notice ~= nil then
            caption.draw("notice", notice.expiresAt, point.x, bottom - gap - 0.017, notice.title, 1, 0.017, notice.detail, "success")
            return nil
        end
        return bottom - 0.010
    end
    if reserve then top = top - 0.044 end
    return top
end

function wrench.drawSectionPanel(point, top, section)
    local status = section.text
    if section.stale then status = status .. "  ·  " .. g_i18n:getText("ads_ws_freshness_stale") end
    drawInspectionCard(point.x, top, {
        icon = getPathIcon(section.icon), title = g_i18n:getText(section.name), status = status,
        color = section.installed == false and UNSCANNED_ICON or section.color, metrics = section.metrics, note = section.description,
        key = section.componentId, badges = section.badges
    }, point.y)
end

-- Only the drawing changes with focus. The projected point and its aim radius
-- stay fixed, including for closely spaced sockets and the heater's mains plug.
function pickup.drawMarkerBase(visual, x, y, diameter, aimed, blocked, progress, grouped, highlightBlock, warning, nearby, accent, opacity)
    ensureMarkerOverlays()
    opacity = opacity or 1
    local activeRing = aimed or progress ~= nil
    local folded = false
    if caption.neighbours and not activeRing then
        local dx, dy = (x - caption.focusX) * g_screenAspectRatio, y - caption.focusY
        local clearance = caption.focusRadius + diameter * 0.5
        if dx * dx + dy * dy < clearance * clearance then
            if accent then
                diameter = diameter * 0.55
            else
                folded = true
            end
        end
    end
    -- Keep overlap easing when the cone is off. A distinct animation key
    -- releases peripheral dots immediately when the player toggles the option.
    local detail
    if ADS_Config.HUD.SOFT_FOCUS_CONE == false then
        detail = visual and serviceMarker.animateCone(visual, not folded, "overlap", activeRing) or (folded and 0 or 1)
    else
        detail = serviceMarker.equipmentDetail(visual, x, y, activeRing, not folded and nearby ~= false)
    end
    if not aimed then caption.addNeighbour(x, y, diameter * (progress and 0.685 or 0.5)) end
    diameter = serviceMarker.size(diameter, detail)
    local active = activeRing and not blocked
    local tone = blocked and STYLE.ACTION_WARNING or warning and caption.colors.warning or wheel.accent
    local dot = (blocked or warning or accent) and tone or wheel.paper
    if detail == 0 then
        serviceMarker.drawDisk(x, y, diameter, wheel.fill, dot, 0, nil, opacity)
        return nil, diameter, 0
    end
    if not active and not blocked and not grouped then
        local scale, alpha = serviceMarker.softWave(g_time)
        if alpha > 0 then drawCentered(mainRing, x, y, diameter * scale, tone, alpha * detail * opacity) end
    end
    local alert = aimed and (highlightBlock and blocked or warning)
    local fill, arcAlpha = caption.markerTint(visual, active or alert, tone)
    if progress ~= nil or blocked or warning then
        fill, arcAlpha = (alert or active) and tone or wheel.fill, 1
    end
    local masks = serviceMarker.drawDisk(x, y, diameter, fill, dot, detail, nil, opacity)
    local iconAlpha = detail * opacity
    drawCentered(masks[1], x, y, diameter, blocked and tone or wheel.paper, (blocked and 0.92 or (active and 0.62 or 0.34)) * iconAlpha)
    if progress ~= nil then
        drawProgressRing(x, y, diameter, progress, tone, opacity)
    elseif aimed then
        local pulse = alert and (0.74 + 0.26 * math.cos(g_time * 2 * math.pi / 2400)) or arcAlpha
        drawCentered(masks[3], x, y, diameter * 1.26, tone, pulse * opacity)
    end
    if blocked then
        local bx, by = x + diameter * 0.36 / g_screenAspectRatio, y - diameter * 0.36
        drawCentered(background, bx, by, diameter * 0.42, wheel.fill, iconAlpha)
        drawCentered(caption.icon(caption.tiles.blocked), bx, by, diameter * 0.40, tone, iconAlpha)
    end
    return (active or alert) and wheel.ink or (blocked and tone or wheel.paper), diameter, iconAlpha
end

-- The hint follows the marker's normal visibility and never participates in aiming.
function pickup.drawGuide(x, y, diameter, detail)
    local pulse = 0.5 - 0.5 * math.cos(g_time * 2 * math.pi / 2300)
    drawCentered(outline, x, y, diameter * (1.14 + 0.12 * pulse), wheel.accent, (0.95 - 0.55 * pulse) * detail)
end

function pickup.drawMarker(visual, x, y, icon, title, notice, blocked, progress, diameter, grouped, badges, kind, reading, guided)
    diameter = diameter or CASE_MARKER_DIAMETER
    local aimed = title ~= nil
    local drum = kind == "drum"
    local dim = drum and not aimed and pickup.focus ~= nil and pickup.isDrumPoint(pickup.focus)
    if dim then diameter = diameter * 0.88
    elseif aimed and (drum or not grouped) then diameter = diameter * 1.06 end
    local color, size, detail = pickup.drawMarkerBase(visual, x, y, diameter, aimed, blocked, progress, grouped or dim,
        drum or kind == "jack", nil, kind ~= "ground", guided)
    if detail == 0 then return end
    if icon ~= nil then drawCentered(icon, x, y, size * 0.62, color, (dim and 0.62 or 1) * detail) end
    if guided then pickup.drawGuide(x, y, size, detail) end
    if not aimed then return end

    local offset = diameter * (progress ~= nil and 0.685 or 0.55) + 0.028
    caption.draw("pickup", visual, x, y, title, 1, 0.017, notice,
        blocked and "blocked" or "action", nil, badges, reading, nil, offset)
end

function wrench.drawAppliances()
    local active, progress = ADS_WallMount.getActiveDismantle()
    if active then
        local mount = ADS_WallMount.instances[active]
        local x, y = wrench.projectAppliance(active, mount and mount.node)
        if x ~= nil then
            pickup.drawMarker(caption.marker(active, "mount", true), x, y, getPathIcon(WHEEL_ICON_DIRECTORY .. "removeComponent.dds"),
                g_i18n:getText("ads_wallMount_packing"), nil, false, progress)
        end
        return
    end
    if not wrench.appliancePoints then return end
    local focused = wrench.applianceFocus
    local first = next(wrench.appliancePoints)
    local grouped = first ~= nil and next(wrench.appliancePoints, first) ~= nil
    for item, node in pairs(wrench.appliancePoints) do
        if item ~= focused then
            local x, y = wrench.projectAppliance(item, node)
            if x ~= nil and wrench.appliancePreviews and wrench.appliancePreviews[item] then
                serviceMarker.drawLocator(x, y)
            elseif x ~= nil then
                pickup.drawMarker(caption.marker(item, "mount", true), x, y, getPathIcon(WHEEL_ICON_DIRECTORY .. "removeComponent.dds"),
                    nil, nil, wrench.applianceBlocks ~= nil and wrench.applianceBlocks[item] ~= nil, nil, nil, grouped)
            end
        end
    end
    if focused == nil then return end
    local x, y = wrench.projectAppliance(focused, wrench.appliancePoints[focused])
    if x ~= nil then
        local _, label = wrench.getApplianceMount(focused)
        local reason = wrench.applianceBlocks and wrench.applianceBlocks[focused]
        pickup.drawMarker(caption.marker(focused, "mount", true), x, y, getPathIcon(WHEEL_ICON_DIRECTORY .. "removeComponent.dds"),
            g_i18n:getText(label), reason and g_i18n:getText(reason), reason ~= nil)
    end
end

function pickup.drawGreaseReload(source, icon, title, notice, blocked, progress, grouped, reading)
    if source.isDeleted or source.rootNode == nil or source.rootNode == 0 then return end
    local wx, wy, wz = getWorldTranslation(source.rootNode)
    local x, y, depth = project(wx, wy, wz)
    if x <= 0 or x >= 1 or y <= 0 or y >= 1 or depth < 0 or depth > 1 then return end
    if reading and reading.greaseTier and not reading.tagText then
        ADS_VehicleToolBox.setGreaseTag(reading, reading.greaseTier)
    end
    pickup.drawMarker(caption.marker(source, "reload", true), x, y, getPathIcon(icon), title, notice, blocked, progress,
        nil, grouped, nil, nil, reading)
end

function pickup.itemPoint(item, previous)
    if not ADS_Canisters.canUsePickupPoint(pickup.player, item) then
        if not ADS_Canisters.canShowLoosePickup or not ADS_Canisters.canShowLoosePickup(pickup.player, item) then return end
        return ADS_VehicleToolBox.getGroundMarker(item, previous)
    end
    if previous and previous.kind ~= "ground" then return previous end
    local point
    if ADS_GreaseBox ~= nil and ADS_GreaseBox.hasCartridge(item) then
        point = {icon = WHEEL_ICON_DIRECTORY .. "greaseCartridge.dds"}
    elseif ADS_GreaseBox ~= nil and ADS_GreaseBox.hasBottle(item) then
        point = {icon = "images/icons/service/consumables/chainOil.dds"}
    elseif ADS_ConsumablePack ~= nil and ADS_ConsumablePack.isCanisterPallet(item) then
        point = {icon = "images/icons/workshop/badge_used_fluids.dds"}
    else
        point = ADS_VehicleToolBox.getItemIcon(item)
    end
    point.item = item
    return point
end

function pickup.addOutletPoint(outlet, action, vehicle)
    local preview = not ADS_PowerOutlet.canRequest(outlet, pickup.player, action, vehicle, true)
    if preview and not (ADS_PowerOutlet.canPreviewRequest and ADS_PowerOutlet.canPreviewRequest(outlet, pickup.player, action, vehicle)) then return end
    local point = pickup.previous[outlet]
    if point == nil or point.action ~= action or point.vehicle ~= vehicle then
        point = {item = ADS_PowerOutlet.getSocketOwner(outlet), outlet = outlet, action = action, vehicle = vehicle,
            label = "ads_outlet_" .. action, icon = "images/icons/service/powerPlug.dds",
            diameter = STYLE.SKID_MARKER_DIAMETER}
    end
    point.previewOnly = preview
    pickup.points[outlet] = point
end

-- An appliance's mains plug: at its cup, or in an outlet.
function pickup.addMainsPoint(appliance, action, outlet)
    local preview = not ADS_MainsCord.canRequest(appliance, pickup.player, action, outlet)
    if preview and not (ADS_MainsCord.canPreviewRequest and ADS_MainsCord.canPreviewRequest(appliance, pickup.player, action, outlet)) then return end
    local key = outlet or ADS_MainsCord.getPlugPoint(appliance)
    local point = pickup.previous[key]
    if point == nil or point.appliance ~= appliance or point.action ~= action then
        point = {item = outlet ~= nil and ADS_PowerOutlet.getSocketOwner(outlet) or appliance,
            outlet = outlet, appliance = appliance, action = action,
            label = "ads_mainsCord_" .. action, icon = "images/icons/service/powerPlug.dds",
            diameter = STYLE.SKID_MARKER_DIAMETER}
    end
    point.previewOnly = preview
    pickup.points[key] = point
end

-- Reuse the game's current target, as for the mobile charger. Never add a
-- vehicle to the projected pickup list or let a stale hint select a machine.
function pickup.getLeadTarget(player)
    if ADS_PowerOutlet == nil or next(ADS_PowerOutlet.activeOutlets) == nil or player.targeter == nil then return end
    local node = player.targeter:getClosestTargetedNodeFromType(PlayerInputComponent)
    local vehicle = node ~= nil and node ~= 0 and g_currentMission:getNodeObject(node) or nil
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then return end
    if ADS_MainsCord ~= nil and ADS_MainsCord.getHeld(player) ~= nil then return end
    local held = ADS_PowerOutlet.getHeldOutlet(player)
    if held == vehicle then return end
    if held ~= nil then return vehicle, held, "connect" end
    local outlet = ADS_PowerOutlet.getConnectedOutlet(vehicle)
    if outlet ~= nil then return vehicle, outlet, "disconnect" end
end

function pickup.addControl(key, item, kind, node, icon)
    if pickup.points[key] == nil then
        local previous = pickup.previous[key]
        pickup.points[key] = previous ~= nil and previous.kind == kind and previous or {
            item = item, control = key, kind = kind, node = node, icon = icon, diameter = STYLE.SKID_MARKER_DIAMETER
        }
    end
end

function pickup.addOilStationControl(item, action)
    local label, node, _, icon = ADS_WasteOilGenerator.getControlKey(item, pickup.player, action)
    if not label and ADS_WasteOilGenerator.getControlPreviewNode then
        node = ADS_WasteOilGenerator.getControlPreviewNode(item, pickup.player, action)
    end
    if not node then return end
    pickup.addControl(node, item, "oilStation", node, icon)
    local point = pickup.points[node]
    point.stationAction = action
    -- Follow the moving latch, keeping the open door marker clear of the wand.
    if action == "hatch" then point.lx, point.ly, point.lz = 0.235, -0.105, 0.012 end
end

function pickup.addMeterControl(item, action)
    local _, node, _, icon = ADS_ElectricityMeter.getControlKey(item, pickup.player, action, true)
    if node == nil then return end
    pickup.addControl(node, item, "electricityMeter", node, icon)
    local point = pickup.points[node]
    point.meterAction = action
    return point
end

function pickup.addMeterControls(item)
    if item.isDeleted or item.isDeleting or item.markedForDeletion or item.rootNode == nil or item.rootNode == 0 then return end
    local state = item.adsElectricityMeter
    if not state or not state.x then return end
    -- Include the open latch when filtering by distance from the mounting root.
    local reach = ADS_Config.ROOM_PROBE.HEAT.REACH_M + 0.55
    if (state.x - pickup.px)^2 + (state.y - pickup.py)^2 + (state.z - pickup.pz)^2 > reach^2 then return end
    local door = pickup.addMeterControl(item, "door")
    local menu = pickup.addMeterControl(item, "menu")
    local reset = pickup.addMeterControl(item, "reset")
    if door ~= nil then door.meterMenu, door.meterReset = menu and menu.node, reset and reset.node end
    if menu ~= nil then menu.meterOther = reset and reset.node end
    if reset ~= nil then reset.meterOther = menu and menu.node end
end

function pickup.projectMeterNode(node)
    if node ~= nil then return pointLook.project(nil, getWorldTranslation(node)) end
end

-- Keep each button readable even when its neighbor projects to the same pixel.
function pickup.meterButtonRow(x, y, otherX, otherY, diameter)
    local clearance = diameter * 0.65
    if otherX == nil then return x, x, y - clearance end
    local middle = (x + otherX) * 0.5
    local half = math.max(math.abs(x - otherX) * 0.5, clearance / g_screenAspectRatio)
    return middle - half, middle + half, math.min(y, otherY) - clearance
end

function pickup.meterPosition(point, x, y)
    local diameter = point.diameter
    if point.meterAction ~= "door" then
        local otherX, otherY = pickup.projectMeterNode(point.meterOther)
        local left, right, rowY = pickup.meterButtonRow(x, y, otherX, otherY, diameter)
        local onRight = otherX ~= nil and (x > otherX or (x == otherX and point.meterAction == "menu"))
        return onRight and right or left, rowY
    end

    local menuX, menuY = pickup.projectMeterNode(point.meterMenu)
    local resetX, resetY = pickup.projectMeterNode(point.meterReset)
    if menuX == nil then menuX, menuY, resetX, resetY = resetX, resetY, nil, nil end
    if menuX == nil then return x, y end
    local left, right, rowY = pickup.meterButtonRow(menuX, menuY, resetX, resetY, diameter)
    local clearance = diameter * 1.3
    local margin = clearance / g_screenAspectRatio
    if math.abs(y - rowY) < clearance and x > left - margin and x < right + margin then
        -- The swung latch ordinarily needs no offset. If viewed end-on, keep its marker clear of the row.
        local radius = diameter * 0.5 / g_screenAspectRatio
        local leftEdge, rightEdge = left - margin, right + margin
        if leftEdge > radius and (x <= (left + right) * 0.5 or rightEdge >= 1 - radius) then return leftEdge, y end
        if rightEdge < 1 - radius then return rightEdge, y end
        return x, rowY - clearance
    end
    return x, y
end

-- The switch is the physical anchor for both pages. Menu names are resolved
-- on use because the control event is loaded after this HUD.
pickup.heaterMain = {"POWER", "MODE", "schedule", "TARGET"}
pickup.heaterTimer = {"TIMER", "START", "STOP"}
pickup.heaterModeKeys = {"ads_roomHeater_fan", "ads_roomHeater_half", "ads_roomHeater_full"}
pickup.heaterIcon = "images/icons/service/portableEquipment/roomHeater.dds"
pickup.heaterFan = "images/icons/service/components/coolingFanDrive.dds"
pickup.heaterSwitch = "images/icons/service/portableEquipment/generatorSwitch.dds"
pickup.heaterClock = "images/icons/workshop/workshop_work_time.dds"
pickup.heaterHours = {}
for hour = 0, 23 do pickup.heaterHours[hour] = string.format("%02d:00", hour) end

function pickup.addHeaterControl(item)
    local node, preview = ADS_WallHeaterEvent.getAccessibleNode(item, pickup.player, true)
    node = node or preview
    if node then pickup.addControl(item.adsWallHeater, item, "wallHeater", node, pickup.heaterIcon) end
end

-- Keep the switch clear of the portable cord even when viewed end-on.
function pickup.heaterPosition(point, sx, sy)
    if point.item.adsWallHeater.portable and ADS_MainsCord ~= nil then
        local node = ADS_MainsCord.getPlugPoint(point.item)
        local plug = pickup.points[node]
        if plug ~= nil and plug.appliance == point.item then
            local px, py = pointLook.project(nil, getWorldTranslation(node))
            local gap = (point.diameter + plug.diameter) * 0.6
            if px ~= nil and math.abs(px - sx) * g_screenAspectRatio < gap and math.abs(py - sy) < gap then
                return sx, py + (py < 0.82 and gap or -gap)
            end
        end
    end
    return sx, sy
end

function pickup.getHeaterProgress(point)
    if pickup.heaterClosing == point then
        return 1 - getWheelProgress(g_time - point.foldingAt)
    end
    return getWheelProgress(g_time - point.openedAt)
end

function pickup.isHeaterSettingBlocked(state, name)
    return state.external and name ~= nil and name ~= "MODE"
end

-- Release the radial target immediately. The closing point only owns its drawing.
function pickup.closeHeaterWheel(animate)
    local point = pickup.heaterWheel
    pickup.heaterClosing = nil
    if point ~= nil then
        if animate then
            local progress = pickup.getHeaterProgress(point)
            if progress > 0 then
                point.foldingAt = g_time - (1 - progress) * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
                point.foldingBack = point.back
                pickup.heaterClosing = point
            end
        end
        if pickup.focus == point then pickup.focus = nil end
        point.back, point.choice, point.heaterAction, point.expected = false, nil, nil, nil
        point.reverseAction, point.reverseExpected = nil, nil
        point.label = "ads_roomHeater_controls"
        updateMenuHover(point, nil, nil)
    end
    pickup.heaterWheel = nil
    if not animate and caption.previous == caption.slots.heater then caption.previous = nil end
end

function pickup.aimHeater(point, radius, dx, dy)
    if point.item.adsWallHeater.external then point.page = pickup.heaterMain end
    local page = point.page
    local progress = pickup.getHeaterProgress(point)
    local diameter = CASE_WHEEL_DIAMETER * getWheelVisuals(progress)
    local choice = progress > 0.2 and getWheelChoice(dx, dy, radius, diameter, #page) or nil
    point.back = progress > 0.2 and radius < diameter * CASE_SECTOR_INNER
    point.choice = choice
    point.heaterAction, point.expected = nil, nil
    if point.back then
        point.label = page == pickup.heaterTimer and BACK_LABEL or "ads_vs_button_close"
    elseif choice == nil then
        point.label = page == pickup.heaterTimer and "ads_roomHeater_timer" or "ads_roomHeater_controls"
    elseif pickup.isHeaterSettingBlocked(point.item.adsWallHeater, page[choice]) then
        point.label = "ads_roomHeater_external"
    elseif page[choice] == "schedule" then
        point.label = "ads_roomHeater_timer"
    else
        local event = ADS_WallHeaterEvent
        point.heaterAction = event.ACTION[page[choice]]
        point.label, point.expected = event.getSetting(point.item.adsWallHeater, point.heaterAction)
    end
    updateMenuHover(point, point.item, point.back and "back" or choice)
end

function pickup.selectHeater(point, player, expected, reverse)
    point.reverseAction = nil
    local progress = 0
    if pickup.heaterWheel ~= point then
        if pickup.heaterClosing == point then progress = pickup.getHeaterProgress(point) end
        pickup.heaterClosing = nil
        pickup.heaterWheel = point
        point.page, point.heaterFromMarker = pickup.heaterMain, true
    elseif point.back and point.page == pickup.heaterTimer then
        point.page, point.heaterFromMarker = pickup.heaterMain, false
    elseif point.back then
        pickup.closeHeaterWheel(true)
        playMenuSound("select")
        return
    elseif pickup.isHeaterSettingBlocked(point.item.adsWallHeater, point.page[point.choice]) then
        M.playDenied()
        return
    elseif point.page[point.choice] == "schedule" then
        point.page, point.heaterFromMarker = pickup.heaterTimer, false
    elseif point.heaterAction then
        if expected ~= point.expected or not ADS_WallHeaterEvent.request(point.item, player, point.heaterAction, expected, reverse) then
            M.playDenied()
        else
            wheel.press(#point.page, point.choice)
        end
        return
    else
        return
    end
    point.openedAt = g_time - progress * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    point.choice, point.back, point.soundChoice = nil, false, nil
    playMenuSound("open")
end

-- The bare-hands secondary action belongs to throwing. Listen only for a
-- physical right click on a dial and validate both ends of the click.
function M.onHeaterRightClick(isDown, isUp)
    local wheel = pickup.heaterWheel
    if not wheel or not g_localPlayer then return end
    local point = M.getWorldControlFocus(g_localPlayer, true)
    if point ~= wheel or not ADS_WallHeaterEvent.canStepBack(point.heaterAction) then
        wheel.reverseAction = nil
        return
    end
    if isDown then
        wheel.reverseAction, wheel.reverseExpected = point.heaterAction, point.expected
    elseif isUp then
        local action = wheel.reverseAction
        wheel.reverseAction = nil
        if action == point.heaterAction then
            pickup.selectHeater(point, g_localPlayer, wheel.reverseExpected, true)
        end
    end
end

function pickup.heaterText(x, y, text, size, alpha, color, limit)
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextBold(true)
    local width = getTextWidth(size, text) * g_screenAspectRatio
    limit = limit or size * 3
    if width > limit then size = size * limit / width end
    setTextColor(color[1], color[2], color[3], alpha)
    renderText(x, y - size * 0.39, size, text)
    setTextColor(1, 1, 1, 1)
    setTextBold(false)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

function pickup.drawHeaterSetting(point, name, x, y, scale, alpha, color, blocked)
    local accent = (blocked or color == wheel.ink) and color or MARKER_ACCENT_AIMED
    local state = point.item.adsWallHeater
    local size = 0.036 * scale
    if name == "MODE" and state.mode ~= 1 then
        local unit = size * 0.84 / g_screenAspectRatio
        for i = 1, 4 do
            drawFilledRect(x + ((i - 2.5) * 0.2 - 0.07) * unit, y - size * 0.06,
                unit * 0.14, size * (0.08 + i * 0.10), color[1], color[2], color[3],
                alpha * (i <= (state.mode - 1) * 2 and 1 or 0.26))
        end
        local power = ADS_WallHeater.selectedPower(state)
        if point.lastPower ~= power then
            point.lastPower = power
            point.powerText = string.format("%.3g %s", power, g_i18n:getText("ads_unit_kilowatt"))
        end
        pickup.heaterText(x, y - 0.013 * scale, point.powerText, 0.014 * scale, alpha, color, 0.052 * scale)
    elseif name == "TARGET" then
        local target = ADS_Utils.getDisplayTemperature(state.target)
        if point.lastTarget ~= target then
            point.lastTarget, point.targetText = target, string.format("%d°", target)
        end
        pickup.heaterText(x, y + 0.007 * scale, point.targetText, 0.023 * scale, alpha, color, 0.051 * scale)
        pickup.heaterText(x, y - 0.013 * scale, g_i18n:getText("ads_roomHeater_target"), 0.012 * scale, alpha, color, 0.050 * scale)
    elseif name == "START" or name == "STOP" then
        local start = name == "START"
        pickup.heaterText(x, y + 0.012 * scale, g_i18n:getText(start and "ads_roomHeater_from" or "ads_roomHeater_until"),
            0.012 * scale, alpha, accent)
        pickup.heaterText(x, y - 0.007 * scale, pickup.heaterHours[start and state.startHour or state.stopHour],
            0.019 * scale, alpha, color, 0.052 * scale)
    elseif name == "MODE" then
        drawCentered(getPathIcon(pickup.heaterFan), x, y, size, color, alpha)
    else
        local power = name == "POWER"
        local on = power and state.enabled or (not power and state.timerEnabled)
        local icon = power and pickup.heaterSwitch or pickup.heaterClock
        drawCentered(getPathIcon(icon), x, y + 0.006 * scale, size * 0.8, on and accent or color, alpha)
        pickup.heaterText(x, y - 0.015 * scale, g_i18n:getText(on and "ads_lab_on" or "ads_lab_off"),
            0.012 * scale, alpha, color)
    end
end

-- The switch can be on while the thermostat, schedule or power supply prevents heating.
-- Both the closed marker and the open wheel use the same precedence.
function pickup.heaterStatus(item)
    local state = item.adsWallHeater
    if not state.enabled then return "ads_roomHeater_off", "info" end
    if state.portable and ADS_MainsCord ~= nil and not ADS_MainsCord.getIsPowered(item) then
        return "ads_roomHeater_noPower", "blocked"
    end
    if state.timerEnabled and not ADS_WallHeater.isInSchedule(state) then
        return "ads_roomHeater_waitTimer", "warning"
    end
    if state.mode ~= 1 and state.roomIssue then return state.roomIssue, "blocked" end
    if not state.working then return "ads_roomHeater_idle", "warning" end
    return "ads_roomHeater_on", "action"
end

function pickup.drawHeaterHub(point, x, y, scale, progress, alpha, status, kind, back)
    local state = point.item.adsWallHeater
    local tone = caption.colors[kind]
    local strength = progress
    if kind == "warning" or kind == "blocked" then
        strength = progress * (0.78 + 0.22 * math.cos(g_time * 2 * math.pi / 2800))
    end
    local diameter = CASE_WHEEL_DIAMETER * CASE_SECTOR_INNER * 1.76 * scale
    drawCentered(outline, x, y, diameter, tone, strength)
    local timer = point.page == pickup.heaterTimer
    drawCentered(background, x, y, diameter * 0.91, back and wheel.accent or wheel.fill, progress)
    if alpha <= 0 then return end
    if back or timer then
        local color = back and wheel.ink or wheel.paper
        local icon, size = getPathIcon(BACK_ICON), diameter * 0.29
        icon:setRotation(BACK_ICON_ROTATION, size / g_screenAspectRatio * 0.5, size * 0.5)
        drawCentered(icon, x, y + diameter * 0.10, size, color, alpha)
        pickup.heaterText(x, y - diameter * 0.12, g_i18n:getText(timer and BACK_LABEL or "ads_vs_button_close"),
            diameter * 0.14, alpha, color, diameter * 0.68)
        return
    end
    if point.modelLabel == nil then
        local file = point.item.configFileName or ""
        local model = file:lower():match("[/\\]([mw]%d%d)%.xml$")
        local name = not model and point.item.getName and point.item:getName() or ""
        point.modelLabel = model and ("ADS " .. model:upper()) or name:match("^ADS [MW]%d%d") or false
    end
    local label = point.modelLabel
    local value
    if kind == "blocked" then
        value = "!"
    elseif status == "ads_roomHeater_waitTimer" then
        label, value = g_i18n:getText("ads_roomHeater_from"), pickup.heaterHours[state.startHour]
    elseif status == "ads_roomHeater_idle" then
        value = g_i18n:getText("ads_ws_hold_player_pause")
    elseif not state.enabled then
        value = g_i18n:getText("ads_lab_off")
    elseif state.mode ~= 1 then
        value = g_i18n:getText("ads_room_heating")
    end
    if label then
        pickup.heaterText(x, y + diameter * 0.12, label, diameter * 0.105, alpha, wheel.paper, diameter * 0.70)
    end
    local center = label and y - diameter * 0.084 or y
    if value then
        pickup.heaterText(x, center, value, diameter * 0.165, alpha, tone, diameter * 0.74)
    else
        drawCentered(getPathIcon(pickup.heaterFan), x, center, diameter * 0.28, tone, alpha)
    end
end

function pickup.drawHeaterControl(point, x, y, title, sy)
    local state = point.item.adsWallHeater
    local opened = pickup.heaterWheel == point
    local folding = pickup.heaterClosing == point
    local progress = (opened or folding) and pickup.getHeaterProgress(point) or 0
    if progress < 1 and (not opened or point.heaterFromMarker) then
        local visual = caption.marker(point.item, point.control, true)
        local color, size, detail = pickup.drawMarkerBase(visual, x, y, point.diameter, title ~= nil, false, nil,
            pickup.multiple, nil, nil, nil, state.enabled, 1 - progress)
        if detail > 0 then
            if title == nil and state.enabled then color = wheel.accent end
            drawCentered(getPathIcon(point.icon), x, y, size * 0.62, color, detail)
            if title and not opened and progress == 0 then
                local above = y > sy or y < 0.12
                local status, kind = pickup.heaterStatus(point.item)
                caption.draw("heater", visual, x, y + (above and 0.046 or -0.046), title, 1, 0.017,
                    pickup.getHeaterStatus(point.item, status), kind, above)
            end
        end
    end
    if progress <= 0 then return end
    ensureMarkerOverlays()
    local scale, alpha = getWheelVisuals(progress)
    local page = point.page
    for i, name in ipairs(page) do
        local selected = point.choice == i
        local blocked = pickup.isHeaterSettingBlocked(state, name)
        local sx, sy, iconScale, color = drawSector(x, y, scale, #page, i, selected and name, progress, blocked)
        if alpha > 0 then
            pickup.drawHeaterSetting(point, name, sx, sy, iconScale, alpha, blocked and UNSCANNED_ICON or color, blocked)
        end
    end
    local current, kind = pickup.heaterStatus(point.item)
    pickup.drawHeaterHub(point, x, y, scale, progress, alpha, current, kind, folding and point.foldingBack or point.back)
    if alpha > 0 and title and opened then
        local status
        local name = page[point.choice]
        if pickup.isHeaterSettingBlocked(state, name) then
            local label = name == "POWER" and (state.enabled and "ads_roomHeater_turnOff" or "ads_roomHeater_turnOn")
                or name == "schedule" and "ads_roomHeater_timer" or "ads_roomHeater_changeTarget"
            title, status, kind = g_i18n:getText(label), g_i18n:getText("ads_roomHeater_external"), "blocked"
        elseif page == pickup.heaterTimer or name == "schedule" then
            local range = state.startHour == state.stopHour and g_i18n:getText("ads_roomHeater_allDay")
                or pickup.heaterHours[state.startHour] .. " – " .. pickup.heaterHours[state.stopHour]
            local note = kind == "blocked" and current or not state.timerEnabled and "ads_roomHeater_off"
                or not state.enabled and "ads_roomHeater_turnOn" or current
            status = range .. "  ·  " .. g_i18n:getText(note)
        else
            status = pickup.getHeaterStatus(point.item, current)
        end
        local badges
        if ADS_WallHeaterEvent.canStepBack(point.heaterAction) then
            pickup.heaterStepHint = pickup.heaterStepHint or {{text = g_i18n:getText("ads_roomHeater_steps")}}
            badges = pickup.heaterStepHint
        end
        caption.draw("heater", name, x, y - CASE_WHEEL_RADIUS - 0.062, title, alpha, 0.016, status, kind, false, badges)
    end
end

function pickup.getHeaterStatus(item, status)
    local state = item.adsWallHeater
    local target, unit = ADS_Utils.getDisplayTemperature(state.target)
    return string.format(g_i18n:getText("ads_roomHeater_status"), g_i18n:getText(status),
        g_i18n:getText(pickup.heaterModeKeys[state.mode]), ADS_WallHeater.selectedPower(state), target, unit)
end

-- Artist-supplied icons are optional. Keep the standard ring until installed.
function pickup.pumpIcon(name)
    local path = "images/icons/service/drumPump/" .. name .. ".dds"
    if fileExists ~= nil and fileExists(modDirectory .. path) then return path end
end

-- Free hands: move the drum of this place to or from a trolley, take a light
-- one off. A drum in the hands or standing beside a vacant place goes on it.
function pickup.addDrumControls(item, socket)
    if pickup.heldTool ~= nil and not pickup.heldDrum then return end
    local isPresent = ADS_BarrelPallet.isDrumPresent(item, socket.index)
    if pickup.heldDrum then
        if not isPresent then pickup.addControl(socket.handPoint, item, "drumPut", socket.placeNode) end
    else
        if ADS_OilBarrels.getPointTransfer(item, socket.index) ~= nil then
            pickup.addControl(socket.trolleyPoint, item, "drumTrolley", socket.placeNode)
        end
        if isPresent and ADS_BarrelPallet.canTakeDrum(item, socket.index, pickup.player) then
            pickup.addControl(socket.handPoint, item, "drumTake", socket.placeNode)
        elseif not isPresent and ADS_BarrelPallet.canPlaceDrum(item, socket.index, pickup.player) then
            pickup.addControl(socket.handPoint, item, "drumPut", socket.placeNode)
        end
    end
end

-- Marker heights above the pallet deck and the drum lid [m]. The trolley point
-- sits at the large bung, the hand point at the opposite rim, so both fit.
pickup.DRUM_LID_Y, pickup.DRUM_VACANT_Y, pickup.DRUM_POINT_Z = 0.955, 0.10, 0.20
-- Lid of the drum on the oil trolley, in the trolley's frame, clear of its pump.
-- A trolley with its own drumPointNode uses that node instead.
pickup.TROLLEY_LID_Y, pickup.TROLLEY_LID_Z = 1.12, 0.25

-- Free hands: choose a spot on the ground for the drum of a standing trolley, or
-- take a light one. With a drum in the hands: put it on the empty trolley.
function pickup.addTrolleyControl(item)
    local spec = ADS_OilBarrels ~= nil and (pickup.heldTool == nil or pickup.heldDrum)
        and item[ADS_OilBarrels.DISPENSER_SPEC or ""] or nil
    if spec == nil then return end
    local node = spec.drumPointNode or item.rootNode
    if pickup.heldDrum then
        if ADS_BarrelPallet.canPlaceDrum(item, 1, pickup.player) then pickup.addControl(spec.handPoint, item, "drumPut", node) end
        return
    end
    if ADS_OilBarrels.canChooseGround(item) then pickup.addControl(spec.drum, item, "drumGround", node) end
    if ADS_BarrelPallet.canTakeDrum(item, 1, pickup.player) then pickup.addControl(spec.handPoint, item, "drumTake", node) end
end

-- Points at the lid of the trolley's drum; the ground and the hand point move
-- apart to the sides while both are offered.
function pickup.setTrolleyPointOffset(point, side)
    local hasPoint = point.item[ADS_OilBarrels.DISPENSER_SPEC].drumPointNode ~= nil
    point.lx = side * pickup.DRUM_POINT_Z
    point.ly, point.lz = hasPoint and 0 or pickup.TROLLEY_LID_Y, hasPoint and 0 or pickup.TROLLEY_LID_Z
end

-- "Action: contents" of a drum point, rebuilt only when it changes.
function pickup.setDrumText(point, mode, fillType, liters)
    -- Keep the unrounded reading for the gauge alongside the existing input hint.
    point.drumLiters = liters
    local unitSystem = ADS_Units.getSystem()
    if ADS_Units.isMetric() then liters = math.floor(liters + 0.5) end
    if point.text == nil or point.textMode ~= mode or point.textFillType ~= fillType or point.textLiters ~= liters
        or point.textUnitSystem ~= unitSystem then
        point.textMode, point.textFillType, point.textLiters, point.textUnitSystem = mode, fillType, liters, unitSystem
        point.text = g_i18n:getText(point.label) .. ": " .. ADS_OilBarrels.getDrumText(fillType, liters)
    end
end

-- Label, icon and height offsets of a drum place point; no label: not possible now.
function pickup.updateDrumPoint(point)
    local item, index = point.item, point.control.index
    point.label = nil
    point.lx, point.ly, point.lz = 0, pickup.DRUM_VACANT_Y, 0
    if point.kind == "drumTrolley" then
        if not ADS_BarrelPallet.canReachPlace(item, index, pickup.player) then return end
        local mode, trolley = ADS_OilBarrels.getPointTransfer(item, index)
        if mode == nil then return end
        local isUnload = mode == ADS_OilBarrels.MODE_UNLOAD
        point.mode, point.trolley, point.tool, point.returning = mode, trolley, nil, false
        point.label = isUnload and "ads_barrel_unload_action" or "ads_barrel_load_action"
        point.icon = pickup.pumpIcon(isUnload and "toPallet" or "toTrolley")
        if not isUnload then point.ly, point.lz = pickup.DRUM_LID_Y, pickup.DRUM_POINT_Z end
        pickup.setDrumText(point, mode, ADS_OilBarrels.getTransferContents(item, trolley, mode, index))
    elseif point.kind == "drumGround" then
        if not ADS_OilBarrels.canChooseGround(item) then return end
        local mode = ADS_OilBarrels.MODE_GROUND
        point.label, point.icon = "ads_barrel_ground_action", pickup.pumpIcon("put")
        pickup.setTrolleyPointOffset(point, ADS_BarrelPallet.canTakeDrum(item, 1, pickup.player) and -1 or 0)
        pickup.setDrumText(point, mode, ADS_OilBarrels.getTransferContents(item, item, mode))
    elseif point.kind == "drumTake" then
        if not ADS_BarrelPallet.canTakeDrum(item, index, pickup.player) then return end
        point.label, point.icon = "ads_drum_take", pickup.pumpIcon("take")
        if ADS_OilBarrels.isTrolley(item) then
            pickup.setTrolleyPointOffset(point, 1)
        else
            point.ly, point.lz = pickup.DRUM_LID_Y, -pickup.DRUM_POINT_Z
        end
    else
        point.sourceDrum = ADS_BarrelPallet.canPlaceDrum(item, index, pickup.player)
        if not point.sourceDrum then return end
        point.label, point.icon = "ads_drum_put", pickup.pumpIcon("put")
        point.returning, point.tool = pickup.heldTool ~= nil, pickup.heldTool
        if ADS_OilBarrels.isTrolley(item) then
            pickup.setTrolleyPointOffset(point, 0)
        -- Clear of the trolley's point in the middle of the same vacant place.
        elseif not point.returning and ADS_OilBarrels.getPointTransfer(item, index) ~= nil then
            point.lz = -2 * pickup.DRUM_POINT_Z
        end
    end
end

function pickup:onOverlap(node)
    while node ~= nil and node ~= 0 do
        local item = g_currentMission:getNodeObject(node)
        if item ~= nil then
            local package = item.adsInstallationBox or item.adsHeaterDelivery or item.adsWasteOilDelivery
            if package ~= nil then
                local placement = item.adsInstallationBox and ADS_InstallationBox
                    or item.adsWasteOilDelivery and ADS_WasteOilDelivery or ADS_HeaterDelivery
                if self.mounting and placement ~= nil and self.points[package.node] == nil
                    and placement.getControlKey(item, self.player, item.adsWasteOilDelivery ~= nil)
                    and ADS_Canisters.getHeldByPlayer(item) == nil then
                    local kind = item.adsInstallationBox and "boxMount"
                        or item.adsWasteOilDelivery and "wo8Mount" or "heaterMount"
                    self.addControl(package.node, item, kind, package.node, package.icon or placement.ICON)
                    local point = self.points[package.node]
                    point.placement, point.tool = placement, self.heldTool
                end
                break
            end
            if self.mounting then break end
            local starter = ADS_DieselGenerator ~= nil and ADS_DieselGenerator.getStarter(item) or nil
            if starter ~= nil then
                if self.heldTool == nil then
                    self.addControl(starter, item, "generator", starter, "images/icons/service/portableEquipment/generatorSwitch.dds")
                elseif self.filling and ADS_Canisters.getHeldContentKey(self.heldTool) == "diesel" then
                    local filler = ADS_Canisters.getPourSocket(item, 1)
                    if filler ~= nil then
                        self.addControl(filler, item, "drumFill", filler.node, "images/icons/service/consumables/diesel.dds")
                    end
                end
                break
            end
            local sockets = ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getPumpSockets(item)
            if sockets then
                for index, socket in ipairs(sockets) do
                    self.addDrumControls(item, socket)
                    local hasPump = ADS_BarrelPallet.hasPump(item, index)
                    if self.heldDrum then
                        -- A drum in the hands only goes on a vacant place.
                    elseif self.pouring and not hasPump then
                        self.addControl(socket, item, "drumFill", socket.node)
                    elseif not self.pouringGun and (self.heldTool == nil or self.filling) == hasPump then
                        self.addControl(socket, item, self.filling and "pumpFill" or "drumPump", socket.node)
                    end
                end
                break
            end
            if self.heldDrum then
                self.addTrolleyControl(item)
                break
            end
            if self.heldTool ~= nil then
                -- A standing canister is filled through its neck like a drum.
                local neck = self.pouring and ADS_Canisters.getPourNeck ~= nil
                    and ADS_Canisters.getPourNeck(item) or nil
                if neck ~= nil then self.addControl(neck, item, "drumFill", neck.node) end
                break
            end
            self.addTrolleyControl(item)
            local controls = ADS_TractorJack ~= nil and ADS_TractorJack.getControlPoints(item, self.player)
            if controls then
                for _, control in ipairs(controls) do
                    self.addControl(control, item, "jack", control.node)
                end
                break
            end
            if ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getControlPositions ~= nil then
                local handle, gun = ADS_OilDrainCart.getControlPositions(item)
                if handle ~= nil and handle ~= 0 then self.addControl(handle, item, "drainHandle", handle) end
                if gun ~= nil and gun ~= 0 then self.addControl(gun, item, "drainGun", gun, self.equipmentIcons.drainGun) end
            end
            if adsHandTools ~= nil and adsHandTools.getEquipmentPickupHolder ~= nil then
                local holder, icon = adsHandTools.getEquipmentPickupHolder(item)
                if holder ~= nil then self.addControl(holder, item, "holder", holder.holderNode, self.equipmentIcons[icon]) end
            end
            if self.points[item] == nil then
                local point = self.itemPoint(item, self.previous[item])
                if point then
                    local x, y, z = getWorldTranslation(item.rootNode)
                    if (x - self.px)^2 + (y - self.py)^2 + (z - self.pz)^2 <= self.radius^2 then
                        self.points[item] = point
                    end
                end
            end
            break
        end
        node = getParent(node)
    end
    return true
end

-- Keep the carton centre available for pickup even looking straight down.
function pickup.boxMarkerY(point, y)
    local offset = point.diameter * 1.25
    return y + offset < 1 and y + offset or y - offset
end

function pickup.project(point, camera, recheck)
    local item = point.item
    point.visible = false
    if item.isDeleted or item.markedForDeletion then return end
    local x, y, z
    if point.control ~= nil then
        if point.kind == "pumpFill" then
            local index = point.control.index
            if not ADS_BarrelPallet.hasPump(item, index)
                or not ADS_BarrelPallet.canReachPump(item, index, pickup.player) then return end
            point.tool = pickup.heldTool
            -- A refused refill still owns the click so it cannot start a pour.
            point.fillBlock = ADS_DrumPump.getBlockKey(item, point.control, point.tool)
            point.label = point.fillBlock or "ads_drum_pump_fill"
            if point.icon == nil then point.icon = pickup.pumpIcon("fill") or false end
        elseif point.kind == "drumFill" then
            local index = point.control.index
            if not ADS_Canisters.canReachPourTarget(item, index, pickup.player)
                or item:getFillUnitFillLevel(index) >= item:getFillUnitCapacity(index) then return end
            point.tool = pickup.heldTool
            local fillType = ADS_Canisters.getHeldPourFluid(point.tool)
            point.fillBlock = ADS_Canisters.getDrumPourBlockKey(fillType, item, index, pickup.player)
            point.label = point.fillBlock or ADS_Canisters.getDrumPourTextKey(item, index)
            if point.icon == nil then point.icon = pickup.pumpIcon("fill") or false end
        elseif point.kind == "drumPump" then
            local index = point.control.index
            local mounting = pickup.heldTool ~= nil
            if mounting == ADS_BarrelPallet.hasPump(item, index)
                or not ADS_BarrelPallet.canReachPump(item, index, pickup.player) then return end
            point.returning, point.tool = mounting, pickup.heldTool
            point.blocked = point.control.operatorId ~= nil
            point.label = mounting and "ads_drum_pump_mount" or "ads_drum_pump_remove"
            if point.icon == nil then point.icon = pickup.pumpIcon(mounting and "mount" or "remove") or false end
        elseif point.kind == "drumTrolley" or point.kind == "drumGround"
            or point.kind == "drumTake" or point.kind == "drumPut" then
            pickup.updateDrumPoint(point)
        elseif point.kind == "generator" then
            local action, phase, progress = ADS_DieselGenerator.getControlKey(item, pickup.player)
            point.label, point.motion = action or phase, progress
        elseif point.kind == "oilStation" then
            local label, node, expected, icon, tool = ADS_WasteOilGenerator.getControlKey(item, pickup.player, point.stationAction)
            if not label and not recheck and ADS_WasteOilGenerator.getControlPreviewNode then
                node = ADS_WasteOilGenerator.getControlPreviewNode(item, pickup.player, point.stationAction)
            end
            if node ~= point.node then return end
            point.previewOnly = not label
            point.label, point.expected, point.icon, point.tool = label, expected, icon, tool
            point.returning = point.stationAction == "wand" and expected
        elseif point.kind == "wallHeater" then
            local node, preview = ADS_WallHeaterEvent.getAccessibleNode(item, pickup.player, not recheck)
            if not node and not preview then return end
            point.previewOnly = not node
            point.node, point.label, point.expected = node or preview, node and "ads_roomHeater_controls", nil
        elseif point.kind == "electricityMeter" then
            local label, node, expected, icon = ADS_ElectricityMeter.getControlKey(item, pickup.player, point.meterAction, not recheck)
            if node ~= point.node then return end
            point.previewOnly = not label
            point.label, point.expected, point.icon = label, expected, icon
        elseif point.kind == "wo8Mount" then
            point.label, point.blockKey = point.placement.getControlKey(item, pickup.player, true)
            if point.label and not point.blockKey then point.blockKey = point.placement.getGroundBlock(item) end
            point.blocked = point.blockKey ~= nil
        elseif point.placement ~= nil then
            point.label = point.placement.getControlKey(item, pickup.player)
        elseif point.kind == "thermometerReset" then
            local label, node = ADS_ThermometerResetEvent.getControlKey(item, pickup.player, not recheck)
            if node ~= point.node then return end
            point.label, point.previewOnly = label, not label
        elseif point.kind == "jack" then
            local enabled, disabled, reason = ADS_TractorJack.getActionKey(item, point.control.action)
            point.label, point.blocked, point.blockKey = enabled or disabled, enabled == nil, reason
            point.icon = pickup.jackIcons[point.label]
        elseif point.kind == "holder" then
            local tool, returning = adsHandTools.getEquipmentControlTool(point.control, pickup.player)
            if tool ~= point.tool or returning ~= point.returning then
                point.tool, point.returning = tool, returning
                local activatable = point.control.activatable
                local template = returning and activatable.storeText or activatable.takeText
                point.label = tool ~= nil and string.format(template, tool.typeDesc) or nil
            end
        else
            point.label, point.tool = ADS_OilDrainCart.getControlKey(item, pickup.player, point.kind == "drainGun")
            point.returning = point.tool ~= nil
            if point.kind == "drainHandle" then
                point.icon = point.label == "ads_oil_drain_cart_retract" and "images/icons/service/portableEquipment/foldHandle.dds"
                    or "images/icons/service/portableEquipment/unfoldHandle.dds"
            end
        end
        if point.label == nil and not point.previewOnly then return end
        if point.lx ~= nil then
            x, y, z = localToWorld(point.node, point.lx, point.ly, point.lz)
        elseif point.kind == "drumPump" or point.kind == "pumpFill" or point.kind == "drumFill" then
            x, y, z = localToWorld(point.node, 0, (point.returning or point.kind == "drumFill") and 0.035 or 0.125, 0)
        else
            x, y, z = getWorldTranslation(point.node)
        end
    elseif point.outlet ~= nil then
        local state = point.outlet.adsPowerOutlet
        if state == nil or point.outlet.isDeleted or state.node == nil or state.node == 0 then return end
        if state.mobile and not ADS_PowerOutlet.isSocketExposed(state) then return end
        -- Recheck only the side between full pickup scans. On a side change,
        -- refresh eligibility before a locator can become an action.
        if (state.exterior or state.mobile) and ADS_PowerOutlet.isSocketBackFacing then
            local preview = ADS_PowerOutlet.isSocketBackFacing(state, pickup.player)
            if preview ~= point.previewOnly then
                if recheck then return end
                if not preview then
                    if point.appliance then
                        if not ADS_MainsCord.canRequest(point.appliance, pickup.player, point.action, point.outlet) then return end
                    elseif not ADS_PowerOutlet.canRequest(point.outlet, pickup.player, point.action, point.vehicle, true) then
                        return
                    end
                end
                point.previewOnly = preview
            end
        end
        x, y, z = getWorldTranslation(state.node)
    elseif point.appliance ~= nil then
        local node = not item.isDeleted and ADS_MainsCord.getPlugPoint(item) or nil
        if node == nil or node == 0 then return end
        x, y, z = getWorldTranslation(node)
    else
        if item.rootNode == nil or item.rootNode == 0 or ADS_Canisters.isParked(item) then return end
        x, y, z = getWorldTranslation(item.rootNode)
        local height = item.size ~= nil and item.size.height or 0
        y = y + math.max(0.03, height * 0.5)
    end
    local sx, sy, depth = project(x, y, z)
    if sx <= 0 or sx >= 1 or sy <= 0 or sy >= 1 or depth < 0 or depth > 1 then return end
    if point.placement ~= nil then
        sy = pickup.boxMarkerY(point, sy)
    elseif point.kind == "wallHeater" then
        sx, sy = pickup.heaterPosition(point, sx, sy)
        if sx <= 0 or sx >= 1 or sy <= 0 or sy >= 1 then return end
    elseif point.meterAction ~= nil then
        sx, sy = pickup.meterPosition(point, sx, sy)
        if sx <= 0 or sx >= 1 or sy <= 0 or sy >= 1 then return end
    end
    if recheck or g_time >= (point.nextProbe or 0) then
        local cx, cy, cz = getWorldTranslation(camera)
        point.occluded = isOccluded(item, cx, cy, cz, x, y, z, false, getSolidMask() + CollisionFlag.DYNAMIC_OBJECT)
        point.nextProbe = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
    end
    if point.occluded then return end
    point.worldX, point.worldY, point.worldZ = x, y, z
    point.x, point.y, point.depth, point.visible = sx, sy, depth, true
    local dx, dy = getCaseAim(sx, sy)
    if pickup.heaterWheel == point and not point.previewOnly then
        local radius = math.sqrt(dx * dx + dy * dy)
        if radius > CASE_WHEEL_DIAMETER * 0.55 then return end
        pickup.aimHeater(point, radius, dx, dy)
        return 0
    end
    return dx * dx + dy * dy
end

function pickup.inCircle(point, aim)
    return aim ~= nil and aim <= ((point.diameter or CASE_MARKER_DIAMETER) * 0.5)^2
end

function pickup.isAimed(point, aim)
    return not point.previewOnly and not point.blocked and point.motion == nil and pickup.inCircle(point, aim)
end

function pickup.consider(point, camera)
    local aim = pickup.project(point, camera, false)
    if aim == nil then return end
    -- The first projected point clears the group flag, subsequent ones suppress idle waves.
    pickup.multiple, pickup.visible = pickup.visible, true
    if point.kind == "ground" or point.previewOnly or not pickup.inCircle(point, aim) then return end
    -- An actionable neighbour always wins. The preview is never returned to
    -- the input router, including when a press began before the lockout.
    if point.blocked or point.motion ~= nil then
        if pickup.preview == nil or aim < pickup.previewAim or (aim == pickup.previewAim and point.depth < pickup.preview.depth) then
            pickup.preview, pickup.previewAim = point, aim
        end
    elseif pickup.focus == nil or aim < pickup.aim or (aim == pickup.aim and point.depth < pickup.focus.depth) then
        pickup.focus, pickup.aim = point, aim
    end
end

function M.clearPickupPoints()
    pickup.deferred, pickup.deferredAim = nil, nil
    pickup.preview, pickup.ground = nil, nil
    pickup.closeHeaterWheel(false)
    pickup.heldOutlet, pickup.heldTool, pickup.mounting = nil, nil, nil
    pickup.leadVehicle, pickup.leadOutlet, pickup.leadAction = nil, nil, nil
    pickup.player, pickup.points, pickup.direct, pickup.focus, pickup.nextScan = nil, nil, nil, nil, nil
    pickup.visible = false
end

function pickup.updateReturnPoint(held, camera)
    pickup.focus, pickup.visible = nil, false
    local tether = held.spec_tethered
    local holder = tether ~= nil and tether.attachedHolder or nil
    local item = holder ~= nil and holder.parent or nil
    if item == nil then
        pickup.direct = nil
        return
    end
    local equipmentHolder, icon
    if adsHandTools ~= nil and adsHandTools.getEquipmentPickupHolder ~= nil then
        equipmentHolder, icon = adsHandTools.getEquipmentPickupHolder(item)
    end
    local kind, node
    if item.adsWasteOilGenerator then
        kind, node, icon = "oilStation", item.adsWasteOilGenerator.wandNode, "drainGun"
    elseif holder == equipmentHolder then
        kind, node = "holder", holder.holderNode
    elseif ADS_OilDrainCart ~= nil and ADS_OilDrainCart.getControlPositions ~= nil then
        local _, gunNode = ADS_OilDrainCart.getControlPositions(item)
        kind, node, icon = "drainGun", gunNode, "drainGun"
    end
    if node == nil or node == 0 then
        pickup.direct = nil
        return
    end
    if pickup.direct == nil or pickup.direct.control ~= holder then
        pickup.direct = {item = item, control = holder, kind = kind, node = node,
            icon = pickup.equipmentIcons[icon], diameter = STYLE.SKID_MARKER_DIAMETER}
        if kind == "oilStation" then pickup.direct.stationAction = "wand" end
    end
    pickup.consider(pickup.direct, camera)
end

function pickup.scanNearby(player)
    pickup.px, pickup.py, pickup.pz = getWorldTranslation(player.rootNode)
    pickup.radius = ADS_Config.HAND_TOOLS.GRIP_MARKER_DISTANCE
    overlapSphere(pickup.px, pickup.py, pickup.pz, pickup.radius, "onOverlap", pickup,
        CollisionFlag.DYNAMIC_OBJECT + CollisionFlag.VEHICLE, true, true, true)
end

-- Service targets beside the tool's own return point.
function pickup.updateNearbyHeldPoints(player, camera)
    if pickup.points == nil or g_time >= (pickup.nextScan or 0) then
        pickup.nextScan = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
        pickup.previous, pickup.points = pickup.points or {}, {}
        pickup.scanNearby(player)
        pickup.previous = nil
    end
    for _, point in pairs(pickup.points) do pickup.consider(point, camera) end
end

function M.updatePickupPoints(player, aimed, onlyCart, pressing)
    pickup.preview, pickup.ground = nil, nil
    if not isHandsEnabled() or wrench.isMiniGameActive()
        or ADS_Canisters == nil or ADS_Canisters.canUsePickupPoint == nil or not player.isControlled
        or player:getIsInVehicle() or player:getAreHandsHoldingObject()
        or player.rootNode == nil or player.rootNode == 0 or g_gui:getIsGuiVisible()
        or M.getOpenCase(player) ~= nil or isBoxWheelShown() then
        M.clearPickupPoints()
        return
    end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then
        M.clearPickupPoints()
        return
    end
    local held = player:getHeldHandTool()
    if pickup.player ~= player or pickup.heldTool ~= held then M.clearPickupPoints() end
    pickup.player, pickup.heldTool = player, held
    pickup.mounting = held ~= nil and onlyCart == nil and ADS_PlayerWorkshop ~= nil
        and ADS_PlayerWorkshop.isImpactWrench ~= nil and ADS_PlayerWorkshop.isImpactWrench(held)
        and (ADS_WallMount == nil or ADS_WallMount.packages == nil or next(ADS_WallMount.packages) ~= nil
            or ADS_WasteOilDelivery ~= nil and next(ADS_WasteOilDelivery.packages) ~= nil)
    local grip = held ~= nil and held[ADS_Canisters.HAND_TOOL_SPEC_NAME] or nil
    pickup.filling = grip ~= nil and grip.canPour == true
    pickup.heldDrum = grip ~= nil and ADS_BarrelPallet ~= nil and ADS_BarrelPallet.getHeldDrum(player) ~= nil
    -- Held items used on drum places.
    local pump = pickup.filling or grip ~= nil and grip.isDrumPump or pickup.heldDrum
    pickup.pouring = held ~= nil and ADS_Canisters.getHeldContentKey ~= nil and ADS_Canisters.getHeldContentKey(held) ~= nil
    -- Pouring tools of other mods answer through getHeldPourFluid and know only
    -- vehicles as targets, so drums are offered to the ADS gun alone.
    pickup.pouringGun = pickup.pouring and not pump and ADS_OilBarrels ~= nil and ADS_OilBarrels.isGun(held)
    if held ~= nil and not pump then
        pickup.updateReturnPoint(held, camera)
        if pickup.mounting or pickup.pouringGun then
            pickup.updateNearbyHeldPoints(player, camera)
        else
            pickup.points = nil
        end
        return
    end
    local hasMains = ADS_PowerOutlet ~= nil and ADS_MainsCord ~= nil
    local heldAppliance = hasMains and ADS_MainsCord.getHeld(player) or nil
    local heldOutlet = ADS_PowerOutlet ~= nil and ADS_PowerOutlet.getHeldOutlet(player) or nil
    local heldLead = heldOutlet or heldAppliance
    -- Invisible HUD: physics pickups still drive native grip and pump actions.
    -- Defer wall/electrical registries until primary input needs them. A held
    -- lead, an open dial and the matching release keep live control checks.
    local deferred = not pressing and not held and not heldLead and not onlyCart and not pickup.heaterWheel
        and g_currentMission ~= nil and g_currentMission.hud ~= nil and g_currentMission.hud.isVisible == false
    local rescan = pickup.nextScan == nil or g_time >= pickup.nextScan or pickup.heldOutlet ~= heldLead
        or deferred ~= (pickup.deferred == true)
    pickup.deferred, pickup.deferredAim = deferred, deferred and aimed or nil
    if rescan then
        pickup.heldOutlet = heldLead
        pickup.nextScan = g_time + ADS_Config.SERVICE_POINTS.NEARBY_LOOK_INTERVAL_MS
        pickup.previous, pickup.points = pickup.points or {}, {}
        -- Wall-mounted outlets may have no physics shape.
        if heldOutlet ~= nil then
            pickup.addOutletPoint(heldOutlet, "return")
        elseif heldAppliance ~= nil then
            pickup.addMainsPoint(heldAppliance, "store")
            for outlet in pairs(ADS_PowerOutlet.outlets) do pickup.addMainsPoint(heldAppliance, "plug", outlet) end
        elseif not deferred and not pump and ADS_PowerOutlet ~= nil then
            for outlet in pairs(ADS_PowerOutlet.outlets) do
                local state = outlet.adsPowerOutlet
                if state.appliance ~= nil then
                    pickup.addMainsPoint(state.appliance, "unplug", outlet)
                elseif state.vehicle ~= nil then
                    pickup.addOutletPoint(outlet, "disconnect", state.vehicle)
                elseif state.holder == nil then
                    pickup.addOutletPoint(outlet, "take")
                end
            end
        end
        if not deferred and hasMains and heldLead == nil and not pump then
            for appliance in pairs(ADS_MainsCord.appliances) do
                pickup.addMainsPoint(appliance, ADS_MainsCord.getOutlet(appliance) ~= nil and "unplug" or "take")
            end
        end
        if heldLead == nil then pickup.scanNearby(player) end
        if heldLead == nil and not deferred then
            -- Wall units sit outside the pickup overlap mask. Portable units
            -- use the same controls independently of native carry or push.
            if held == nil and ADS_WallHeaterEvent ~= nil and ADS_WallHeater ~= nil then
                for heater in pairs(ADS_WallHeater.instances) do
                    pickup.addHeaterControl(heater)
                end
            end
            if held == nil and ADS_ThermometerResetEvent ~= nil and ADS_Thermometer ~= nil then
                for thermometer in pairs(ADS_Thermometer.instances) do
                    local _, node = ADS_ThermometerResetEvent.getControlKey(thermometer, player, true)
                    if node ~= nil then
                        pickup.addControl(node, thermometer, "thermometerReset", node,
                            "images/icons/workshop/vehicle_setup_undo.dds")
                    end
                end
            end
            if held == nil and ADS_ElectricityMeter ~= nil and ADS_ElectricityMeterEvent ~= nil then
                for meter in pairs(ADS_ElectricityMeter.instances) do pickup.addMeterControls(meter) end
            end
            if held == nil and ADS_WasteOilGenerator then
                for station, state in pairs(ADS_WasteOilGenerator.instances) do
                    pickup.addOilStationControl(station, "switch")
                    pickup.addOilStationControl(station, "hatch")
                    if state.hatchOpen then pickup.addOilStationControl(station, "wand") end
                end
            end
        end
        pickup.previous = nil
    end
    pickup.focus, pickup.visible = nil, false
    -- Reserve the whole wheel, including the hub and gaps. Looking away,
    -- losing reach or losing the switch on a rescan returns to normal pickup.
    local wheel = pickup.heaterWheel
    if wheel ~= nil then
        local present = onlyCart == nil and pickup.points[wheel.control] == wheel
        if present and pickup.project(wheel, camera, false) and not wheel.previewOnly then
            pickup.focus, pickup.visible = wheel, true
            return
        end
        pickup.closeHeaterWheel(present and wheel.visible and not wheel.previewOnly)
    end
    for _, point in pairs(pickup.points) do
        if onlyCart == nil or point.item == onlyCart then
            pickup.consider(point, camera)
        else
            point.visible = false
        end
    end
    local closing = pickup.heaterClosing
    if closing ~= nil and (pickup.points[closing.control] ~= closing or not closing.visible or closing.previewOnly) then
        pickup.closeHeaterWheel(false)
    elseif closing ~= nil and pickup.getHeaterProgress(closing) <= 0 then
        pickup.heaterClosing = nil
    end
    if onlyCart ~= nil or pump then
        pickup.direct = nil
        pickup.leadVehicle, pickup.leadOutlet, pickup.leadAction = nil, nil, nil
        return
    end
    if heldLead ~= nil or aimed == nil or pickup.points[aimed] ~= nil then
        pickup.direct = nil
    else
        local previous = pickup.direct and pickup.direct.item == aimed and pickup.direct or nil
        if rescan or not previous or previous.kind ~= "ground" then
            pickup.direct = pickup.itemPoint(aimed, previous)
        end
        if pickup.direct then pickup.consider(pickup.direct, camera) end
    end
    -- The camera may hit a corner of the carton far from its projected centre.
    -- Use the same target as firm grip, keeping pallet and equipment input separate.
    local ground = pickup.points[aimed] or pickup.direct
    if not heldLead and ground and ground.kind == "ground" and ground.visible then
        pickup.ground = ground
    end
    local vehicle, outlet, action
    if pickup.focus == nil then vehicle, outlet, action = pickup.getLeadTarget(player) end
    -- The native target mask ignores building walls. Check visibility and
    -- permissions when aim changes, on the nearby scan, and again on click.
    if rescan or pickup.leadVehicle ~= vehicle or pickup.leadOutlet ~= outlet then
        pickup.leadVehicle, pickup.leadOutlet, pickup.leadAction = vehicle, outlet, nil
        if vehicle ~= nil then
            local allowed, warning = ADS_PowerOutlet.canRequest(outlet, player, action, vehicle)
            if (allowed or warning ~= nil) and getLookObject(player, ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE) == vehicle then
                pickup.leadAction = action
            end
        end
    end
end

function M.hasDeferredControls(player)
    return pickup.player == player and pickup.deferred
end

function M.resolveDeferredControls(player)
    if M.hasDeferredControls(player) then M.updatePickupPoints(player, pickup.deferredAim, nil, true) end
end

function M.getPickupFocus(player)
    if pickup.player ~= player or M.hasExclusiveWheel(player) then return end
    if pickup.focus ~= nil then
        if pickup.focus.control == nil then return pickup.focus.item, pickup.focus.label end
        return
    end
    if pickup.leadAction ~= nil then
        return pickup.leadVehicle, pickup.leadAction == "connect" and "ads_outlet_connect" or "ads_outlet_disconnect"
    end
end

function M.getWorldControlFocus(player, recheck)
    local point = pickup.player == player and pickup.focus or nil
    if point ~= pickup.heaterWheel and pointLook.vehicleWheelActive() then return end
    if point == nil or point.previewOnly or point.control == nil or pickup.heldTool ~= player:getHeldHandTool()
        or not isHandsEnabled() or wrench.isMiniGameActive() then return end
    if recheck then
        if g_gui:getIsGuiVisible() or M.getOpenCase(player) ~= nil or isBoxWheelShown()
            or (point.kind == "jack" and ADS_TractorJack.getControlPoints(point.item, player) == nil) then return end
        local camera = g_cameraManager:getActiveCamera()
        if camera == nil or camera == 0 then return end
        local aim = pickup.project(point, camera, true)
        if not pickup.isAimed(point, aim) then return end
    end
    if not point.blocked and point.motion == nil then return point end
end

function pickup.getMountFocus(player)
    local point = pickup.mounting and pickup.player == player and pickup.focus or nil
    if point ~= nil and point.placement ~= nil and point.tool == player:getHeldHandTool() then return point end
end

--- Pallet and place of the drum under the crosshair the held fluid is poured into.
function M.getDrumPourTarget(handTool)
    local point = handTool ~= nil and M.getWorldControlFocus(handTool:getCarryingPlayer()) or nil
    if point ~= nil and point.kind == "drumFill" and point.tool == handTool then return point.item, point.control.index end
end

function M.activateWorldControl(player, pressed, label, tool, returning, expected)
    local point = M.getWorldControlFocus(player, true)
    if point == nil or point.kind == "pumpFill" or point.kind == "drumFill" or point.item ~= pressed.item or point.control ~= pressed.control or point.label ~= label then return end
    if (point.returning == true) ~= (returning == true) then return end
    if point.kind == "drumPump" then
        ADS_BarrelPallet.requestPump(point.item, point.control.index, player, returning)
    elseif point.kind == "drumTrolley" then
        ADS_OilBarrels.requestTransfer(point.item, point.trolley, point.mode, point.control.index)
        pickup.nextScan = nil
    elseif point.kind == "drumGround" then
        ADS_DrumPlacement.start(point.item)
        pickup.nextScan = nil
    elseif point.kind == "drumTake" or point.kind == "drumPut" then
        ADS_BarrelPallet.requestDrum(point.item, point.control.index, player, point.kind == "drumPut")
        pickup.nextScan = nil
    elseif point.kind == "generator" then
        ADS_DieselGenerator.request(point.item, player, label)
    elseif point.kind == "oilStation" then
        if point.stationAction == "wand" then
            if point.tool == tool then ADS_WasteOilRefill.requestWand(point.item, player, returning == true) end
        elseif point.expected == expected then
            ADS_WasteOilGeneratorEvent.request(point.item, player, point.stationAction, expected)
        end
        pickup.nextScan = nil
    elseif point.kind == "wallHeater" then
        pickup.selectHeater(point, player, expected)
    elseif point.kind == "electricityMeter" then
        if point.expected == expected and ADS_ElectricityMeterEvent.request(point.item, player, point.meterAction, expected) then
            pickup.nextScan = nil
        end
    elseif point.placement ~= nil then
        if pickup.mounting and point.tool == tool then point.placement.start(point.item) end
    elseif point.kind == "thermometerReset" then
        ADS_ThermometerResetEvent.request(point.item, player)
    elseif point.kind == "jack" then
        ADS_TractorJack.request(player, point.item, point.control.action)
    elseif point.kind == "holder" then
        adsHandTools.activateEquipmentControl(point.control, player, tool, returning == true)
    else
        ADS_OilDrainCart.activateControlPoint(point.item, player, point.kind == "drainGun", label, tool)
    end
end

function M.takeAtPickupPoint(player)
    if M.hasExclusiveWheel(player) then return false end
    if pickup.player == player and pickup.focus == nil then
        local vehicle, outlet, action = pickup.getLeadTarget(player)
        local matchesFocus = vehicle == pickup.leadVehicle and outlet == pickup.leadOutlet and action == pickup.leadAction
        if vehicle ~= nil and (matchesFocus or (action == "connect" and pickup.leadAction ~= "disconnect")) then
            if getLookObject(player, ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE) == vehicle then
                ADS_PowerOutlet.request(outlet, action, vehicle)
                pickup.nextScan = nil
            end
            return true
        end
        return pickup.leadAction ~= nil
    end
    local item = M.getPickupFocus(player)
    if item == nil then return false end
    local camera = g_cameraManager:getActiveCamera()
    local point = pickup.focus
    if camera ~= nil and camera ~= 0 then
        local aim = pickup.project(point, camera, true)
        if pickup.isAimed(point, aim) then
            if point.appliance ~= nil then
                ADS_MainsCord.request(point.appliance, point.action, point.outlet)
                pickup.nextScan = nil
            elseif point.outlet ~= nil then
                ADS_PowerOutlet.request(point.outlet, point.action, point.vehicle, true)
                pickup.nextScan = nil
            elseif ADS_Canisters.canUsePickupPoint(player, item) then
                ADS_Canisters.requestGrip(player, item)
            end
        end
    end
    return true
end

-- Reuse the projected neighbors from the input pass. Keep the full aim
-- radius: when targets overlap, pickup.consider selects the closest center.
function pickup.socketDiameter(point, sockets, slot)
    local diameter = point.diameter
    for i = slot - 1, slot + 1, 2 do
        local other = pickup.points[sockets[i]]
        if other ~= nil and other.visible then
            local dx, dy = (other.x - point.x) * g_screenAspectRatio, other.y - point.y
            diameter = math.min(diameter, math.sqrt(dx * dx + dy * dy) * 0.9)
        end
    end
    return math.max(0.016, diameter)
end

-- The HUD displays at most one socket number. Rebuild the chip only on a
-- slot/count change; caption.measure copies the text into its own layout.
pickup.socketBadges = {{color = {0.044, 0.060, 0.019}}}

function pickup.isDrumPoint(point)
    local kind = point.kind
    -- Other pour targets (generators, service tanks and cans) also use drumFill.
    return kind == "drumPump" or kind == "pumpFill" or kind == "drumTrolley" or kind == "drumGround"
        or kind == "drumTake" or kind == "drumPut"
        or (kind == "drumFill" and ADS_OilBarrels ~= nil and point.item[ADS_OilBarrels.PALLET_SPEC] ~= nil)
end

-- Only one focused reading is visible. Cache its strings, never the container or socket.
pickup.volume = {}
function pickup.formatVolume(liters, capacity, decimals, trim)
    return string.format(g_i18n:getText("ads_activity_amount_liters"),
        ADS_Units.number(liters, "l", decimals, trim), ADS_Units.number(capacity, "l", 0), ADS_Units.label("l"))
end

function pickup.volumeReading(fillType, liters, capacity, canister)
    if not capacity or capacity <= 0 or not liters then return end
    local row = pickup.volume
    local system = ADS_Units.getSystem()
    if row.liters ~= liters or row.capacity ~= capacity or row.system ~= system or row.canister ~= canister
        or row.fillType ~= fillType then
        row.liters, row.capacity, row.system = liters, capacity, system
        row.canister, row.fillType = canister, fillType
        row.gauge = not canister
        row.level = math.clamp(liters / capacity, 0, 1)
        row.label = canister and g_i18n:getText("ads_canister_title")
            or fillType and g_fillTypeManager:getFillTypeTitleByIndex(fillType) or g_i18n:getText("ads_waste_drum_name")
        local amount = not canister and fillType and ADS_Units.isMetric() and math.max(1, liters) or liters
        row.amount = pickup.formatVolume(amount, capacity, canister and 1 or 0)
    end
    return row
end

function pickup.drumReading(item, index, transfer)
    local fillType, liters, capacity
    if transfer then fillType, liters = transfer.textFillType, transfer.drumLiters end
    if ADS_OilBarrels.isTrolley(item) then
        if not transfer then fillType, liters = ADS_OilBarrels.getTransferContents(item, item, ADS_OilBarrels.MODE_GROUND) end
        capacity = item:getFillUnitCapacity(item[ADS_OilBarrels.DISPENSER_SPEC].fillUnitIndex)
    else
        if not transfer then
            fillType = ADS_BarrelPallet.getDrumFillType(item, index)
            liters = ADS_BarrelPallet.getDrumLiters(item, index)
        end
        capacity = ADS_BarrelPallet.getDrumCapacity(item)
    end
    return pickup.volumeReading(fillType, liters, capacity)
end

pickup.generatorVolume = {gauge = true, detailIcon = "images/icons/service/consumables/diesel.dds"}
function pickup.generatorReading(item)
    local liters, capacity = item:getFillUnitFillLevel(1), item:getFillUnitCapacity(1)
    if liters == nil or capacity == nil or capacity <= 0 then return end
    local row = pickup.generatorVolume
    local system = ADS_Units.getSystem()
    if row.liters ~= liters or row.capacity ~= capacity or row.system ~= system then
        row.liters, row.capacity, row.system = liters, capacity, system
        row.level = math.clamp(liters / capacity, 0, 1)
        row.text = pickup.formatVolume(liters, capacity, 1)
    end
    return row
end

pickup.oilVolume = {gauge = true, detailIcon = "images/icons/inventory/usedOil.dds"}
function pickup.oilStationReading(station)
    local cfg, row = ADS_Config.WASTE_OIL_GENERATOR, pickup.oilVolume
    local liters, system = station.liters, ADS_Units.getSystem()
    local kw = station.running and station.outputKW or nil
    if row.liters ~= liters or row.capacity ~= cfg.CAPACITY_L or row.system ~= system then
        row.liters, row.capacity, row.system = liters, cfg.CAPACITY_L, system
        row.level = math.clamp(liters / row.capacity, 0, 1)
        row.amount = pickup.formatVolume(liters, row.capacity, 1, true)
        row.detail = g_i18n:getText("ads_filltype_used_oil")
        row.caution = liters <= cfg.LOW_L and g_i18n:getText("ads_wo8_low_level") or nil
    end
    if row.kw ~= kw or row.rateSystem ~= system then
        row.kw, row.rateSystem, row.summary = kw, system, nil
        if kw then
            local output = kw > 0 and (g_i18n:formatNumber(kw, 2) .. " " .. g_i18n:getText("ads_unit_kilowatt"))
                or g_i18n:getText("ads_wo8_idle")
            row.summary = output .. " · " .. ADS_Units.format(ADS_FarmGeneration.rate(kw), "l/h", nil, 1)
        end
    end
    return row
end

function pickup.drawDrum(point, x, y, icon, aimed, blocked)
    local title, detail, reading, progress
    if aimed then
        local kind, item, index = point.kind, point.item, point.control.index
        title = g_i18n:getText(point.label)
        local full = point.fillBlock == "ads_drum_pump_full"
        if kind == "pumpFill" and (full or not blocked and point.control.operatorId ~= nil) then
            -- A full can still owns the click. Only the marker changes to a completed ring.
            local grip = point.tool[ADS_Canisters.HAND_TOOL_SPEC_NAME]
            local can = grip and grip.vehicle
            if can and not can.isDeleted then
                reading = pickup.volumeReading(nil, can:getFillUnitFillLevel(1), can:getFillUnitCapacity(1), true)
                progress = reading and reading.level
                if full then blocked = false else title = g_i18n:getText("ads_drum_pump_progress") end
            end
        elseif blocked then
            if kind == "pumpFill" then
                detail, title = title, g_i18n:getText("ads_drum_pump_fill")
            elseif kind == "drumPump" then
                detail = g_i18n:getText("ads_drum_pump_busy")
            end
        else
            if kind == "drumPut" then
                item, index = point.sourceDrum, 1
            elseif kind == "drumTrolley" and point.mode == ADS_OilBarrels.MODE_UNLOAD then
                item = point.trolley
            end
            if item and not item.isDeleted then
                local transfer = kind == "drumGround" or kind == "drumTrolley"
                reading = pickup.drumReading(item, index, transfer and point)
            end
        end
        if reading then detail = reading.label end
    end
    local visual = caption.marker(point.item, point.control, true)
    pickup.drawMarker(visual, x, y, icon, title, detail, blocked, progress, point.diameter, pickup.multiple, nil, "drum", reading)
end

function pickup.screenPosition(point)
    if not point.visible or point.item.isDeleted or point.item.markedForDeletion then return end
    local x, y = pointLook.project(nil, point.worldX, point.worldY, point.worldZ)
    if x == nil then return end
    if point.placement ~= nil then y = pickup.boxMarkerY(point, y) end
    if point.meterAction ~= nil then
        x, y = pickup.meterPosition(point, x, y)
        if x <= 0 or x >= 1 or y <= 0 or y >= 1 then return end
    end
    if point.kind == "wallHeater" then
        local hx, hy = pickup.heaterPosition(point, x, y)
        return hx, hy, y
    end
    return x, y
end

function pickup.draw(point, aimed, x, y, sy)
    if x == nil then x, y, sy = pickup.screenPosition(point) end
    if x == nil then return end
    if point.previewOnly then return serviceMarker.drawLocator(x, y) end
    -- A scan invalidates loose captions, refreshing quantities and paint. Only
    -- format a caption if the native target actually comes into focus.
    if aimed and point.kind == "ground" and not point.caption then
        point.caption = ADS_VehicleToolBox.getGroundCaption(point.item)
    end
    local reading = aimed and point.caption or nil
    local title = aimed and (reading and reading.title or point.text or point.kind == "holder" and point.label
        or point.label ~= nil and g_i18n:getText(point.label)
        or ADS_Canisters.getTakeInHandText(point.item)) or nil
    local detail, badges
    if reading then
        detail, badges = reading.detail, reading.badges
    elseif title ~= nil and point.blockKey ~= nil then
        detail = g_i18n:getText(point.blockKey)
    elseif title ~= nil and point.motion == nil and (point.kind == "generator" or point.label == "ads_canister_fill_generator") then
        reading = pickup.generatorReading(point.item)
        detail = reading and reading.text
    elseif title ~= nil and point.kind == "oilStation" then
        reading = pickup.oilStationReading(point.item.adsWasteOilGenerator)
        detail = reading.detail
    elseif title ~= nil and point.label == "ads_tractor_jack_fit_adapter" then
        title = string.format(title, ADS_Units.format(20, "cm", nil, 0))
    end
    if point.kind == "wallHeater" then
        return pickup.drawHeaterControl(point, x, y, title, sy)
    end
    local diameter = point.diameter
    local state = point.outlet and point.outlet.adsPowerOutlet
    local bank = state and state.bank
    if bank then
        local sockets = bank.adsPowerOutlet.sockets
        diameter = pickup.socketDiameter(point, sockets, state.bankSlot)
        if title ~= nil then
            badges = pickup.socketBadges
            local chip = badges[1]
            if chip.slot ~= state.bankSlot or chip.count ~= #sockets then
                chip.slot, chip.count = state.bankSlot, #sockets
                chip.text = string.format("%d/%d", chip.slot, chip.count)
            end
        end
    end
    local icon = point.caseTile ~= nil and getCaseIcon(point.caseTile) or point.icon and getPathIcon(point.icon) or nil
    -- Refused fills and an empty generator still own their click to explain the refusal.
    local blocked = point.blocked or point.fillBlock or point.label == "ads_generator_empty"
    if pickup.isDrumPoint(point) then
        return pickup.drawDrum(point, x, y, icon, title ~= nil, blocked)
    end
    local visual = caption.marker(point.item, point.outlet or point.control or point.appliance, true)
    local guided = point.outlet and ADS_DailyShutters and ADS_DailyShutters.isReturnTarget(point.outlet)
    pickup.drawMarker(visual, x, y, icon, title, detail, blocked, point.motion, diameter,
        bank ~= nil or pickup.multiple, badges, point.kind, reading, guided)
end

local function getWavePhase(startedAt)
    local period = ADS_Config.SERVICE_POINTS.OUTLINE_PULSE_PERIOD_MS
    if startedAt == nil then
        pointPulseStartedAt = pointPulseStartedAt or g_time
        startedAt = pointPulseStartedAt
    end
    return ((g_time - startedAt) % period) / period
end

function serviceMarker.nearStationPoint(point)
    if not point or point.reachable or ADS_Config.HUD.SOFT_FOCUS_CONE == false then return true end
    local margin = ADS_Config.SERVICE_POINTS.CONE_PREVIEW_MARGIN
    if point.reach ~= nil then return point.distance <= point.reach + margin end
    if point.vehicle and point.offset then
        local px, py, pz = getWorldTranslation(g_localPlayer.rootNode)
        return ADS_ServicePoints.isDrainWithinReach(point.vehicle, point.offset, px, py, pz,
            ADS_Config.FIELD_SERVICE_SKID.DIESEL_FILL_REACH, margin)
    end
    return true
end

function M.drawSkidGunPoint(point)
    if point.previewOnly then return serviceMarker.drawLocator(point.sx, point.sy) end
    ensureMarkerOverlays()
    -- The filler can stay in view when the main HUD has no service target.
    local marker = serviceMarker.skid
    local visual = caption.marker(point.station or point.vehicle, point.slot or "filler", true)
    if point.aimed and (not marker.aimed or marker.visual ~= visual or M.skidFillerPulseStartedAt == nil) then
        marker.focusAt = g_time
    end
    marker.visual = visual
    M.skidFillerPulseStartedAt = M.skidFillerPulseStartedAt or g_time
    marker.x, marker.y, marker.aimed, marker.fillType = point.sx, point.sy, point.aimed, point.fillType
    marker.markerDetail = serviceMarker.equipmentDetail(visual, marker.x, marker.y, point.aimed, serviceMarker.nearStationPoint(point))
    marker.clipRadius = serviceMarker.size(STYLE.POINT_DIAMETER, marker.markerDetail) * 0.5
    marker.icon = (point.vehicle ~= nil or point.slot == 5) and M.getPointIconPath("diesel") or nil
    marker.title = point.vehicle ~= nil and "ads_skid_gun_refuel" or nil
    drawMarker(marker, getWavePhase(M.skidFillerPulseStartedAt))
end

function M.getSkidHolderPoints(player, includePreviews, shareLayout)
    if not isHandsEnabled() or ADS_FieldServiceSkid == nil or (g_gui ~= nil and g_gui:getIsGuiVisible())
        or M.hasExclusiveWheel(player) then return nil end
    local station = pointLook.getSkidTarget(player)
    local look = pointLook.holder
    -- Share the hint's world anchors and input focus, never its screen coordinates.
    -- Both edges of a click bypass and invalidate the cache.
    local frame = shareLayout and g_updateLoopIndex or nil
    if frame and look.frame == frame and look.station == station and look.player == player then
        if look.mounts == nil then return end
        for _, point in ipairs(look.mounts) do
            point.screenX, point.screenY = pointLook.project(nil, point.x, point.y, point.z)
        end
        local selected = look.selected
        if selected and selected.screenX == nil then selected = nil end
        return look.mounts, selected
    end
    local mounts, selected = ADS_FieldServiceSkid.getHolderPoints(player, station, false, includePreviews)
    look.frame, look.station = frame, frame and station
    look.mounts, look.selected = frame and mounts, frame and selected
    return mounts, selected
end

-- Shutters and equipment share the compact badge and focus feedback. The
-- caller may supply a cropped atlas tile or the path to a standalone icon.
function M.getStationMarkerDiameter()
    return STYLE.SKID_MARKER_DIAMETER
end

-- A freshly collected set already has the current camera projection.
function M.selectStationMarker(points)
    local camera = g_cameraManager and g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return end
    local radiusSquared = (STYLE.SKID_MARKER_DIAMETER * 0.5)^2
    local best, bestAim
    for _, point in ipairs(points) do
        local x, y = pointLook.project(camera, point.x, point.y, point.z)
        point.screenX, point.screenY = x, y
        if x ~= nil and point.reachable and not point.previewOnly then
            local dx, dy = getCaseAim(x, y)
            local aim = dx * dx + dy * dy
            if aim <= radiusSquared and (best == nil or aim < bestAim) then
                best, bestAim = point, aim
            end
        end
    end
    if best then best.aimed = true end
    return best
end

-- The native fill unit is authoritative even when the equipment is stowed.
-- Only the visible, selected holder reads it. No vehicle references survive the frame.
pickup.stationVolume = {gauge = true}
function pickup.stationReading(mount)
    local tank = mount.tank
    if tank == nil then return end
    local station = mount.holder.parent
    local capacity = station:getFillUnitCapacity(tank)
    if not capacity or capacity <= 0 then return end
    local liters = station:getFillUnitFillLevel(tank)
    if not liters then return end
    local empty = liters < ADS_OilBarrels.MIN_DISPENSABLE_LITERS
    local warning = mount.waste and liters >= capacity or not mount.waste and empty
    local fillType = liters > 0 and station:getFillUnitFillType(tank) or nil
    local row = pickup.stationVolume
    local system = ADS_Units.getSystem()
    if row.liters ~= liters or row.capacity ~= capacity or row.system ~= system then
        row.liters, row.capacity, row.system = liters, capacity, system
        row.level = math.clamp(liters / capacity, 0, 1)
        row.amount = pickup.formatVolume(liters, capacity, liters > 0 and liters < 0.1 and 2 or 1, true)
    end
    if row.label == nil or row.fillType ~= fillType or row.warning ~= warning
        or row.waste ~= mount.waste or row.diesel ~= mount.diesel then
        row.fillType, row.warning, row.waste, row.diesel = fillType, warning, mount.waste, mount.diesel
        if warning then
            row.label = g_i18n:getText(mount.waste and "ads_skid_waste_tank_full" or "ads_skid_gun_tank_empty")
        elseif not fillType then
            row.label = g_i18n:getText("ads_ingame_menu_inv_detail_empty")
        else
            local info = not mount.waste and not mount.diesel and ADS_Canisters.getFluidInfo(fillType)
            local badge = info and ADS_Utils.getTierBadge("consumable", info.tier)
            row.label = badge and badge.text or g_fillTypeManager:getFillTypeTitleByIndex(fillType)
            if info and info.consumableKey == "hydraulicOil" and badge then
                row.label = g_i18n:getText("ads_vs_value_hvlp") .. " 46 · " .. badge.text
            end
        end
    end
    return row
end

function M.drawStationMarker(x, y, focused, icon, title, grouped, mount, selected, neighbours)
    if mount and mount.previewOnly then return serviceMarker.drawLocator(x, y) end
    local reading = focused and mount and pickup.stationReading(mount) or nil
    local warning = reading and reading.warning
    local progress = mount and mount.motion
    local reason = focused and mount and mount.blockText or nil
    local guided = mount and (mount.guided or (mount.holder and ADS_DailyShutters
        and ADS_DailyShutters.isReturnTarget(mount.holder)))
    local diameter = STYLE.SKID_MARKER_DIAMETER * ((focused or progress ~= nil) and STYLE.FOCUS_SCALE or 1)
    -- Holders and switches rebuild their display records. Shutter points persist.
    local owner = mount and (mount.holder or mount.station or mount)
    local control = mount and mount.station and (mount.craneDeployed ~= nil and "crane" or "light")
    local visual = caption.marker(owner, control, true)
    local color, size, detail = pickup.drawMarkerBase(visual, x, y, diameter, focused, reason ~= nil, progress,
        grouped or guided, true, warning, serviceMarker.nearStationPoint(mount), guided)
    -- Keep the prerequisite recognisable even when the cone leaves only a dot.
    if guided then pickup.drawGuide(x, y, math.max(size, STYLE.DOT_DIAMETER * 1.6), 1) end
    if detail == 0 then return end
    drawCentered(type(icon) == "string" and getPathIcon(icon) or icon, x, y, size * 0.59, color, detail)
    if reading and (warning or mount.take == false) then
        local bx, by = x + diameter * 0.36 / g_screenAspectRatio, y - diameter * 0.36
        local badge = mount.take == false and getPathIcon("images/icons/workshop/vehicle_setup_undo.dds")
            or caption.icon(caption.tiles.warning)
        local tone = warning and caption.colors.warning or wheel.accent
        drawCentered(outline, bx, by, diameter * 0.45, tone, 1)
        drawCentered(background, bx, by, diameter * 0.41, wheel.fill, 1)
        drawCentered(badge, bx, by, diameter * 0.30, tone, 1)
    end
    if (focused or progress ~= nil) and title ~= nil then
        caption.draw(mount and mount.truck and "shutter" or "station", visual, x, y, title, 1, 0.017,
            reason or reading and reading.label, reason and "blocked" or warning and "warning" or "action",
            nil, nil, reading, neighbours)
    end
end

function M.drawStationMarkers(mounts, selected, nearestMotion)
    local ownFocus = selected and not caption.neighbours
    if ownFocus then caption.beginFocus(selected.screenX, selected.screenY) end
    local front = selected or nearestMotion
    local fallback = "images/icons/workshop/workshop_fluid_top_up.dds"
    for _, mount in ipairs(mounts) do
        if mount.screenX ~= nil and mount ~= front then
            local icon = not mount.previewOnly and (mount.icon or fallback) or nil
            local label = not caption.neighbours and mount.title or nil
            M.drawStationMarker(mount.screenX, mount.screenY, false, icon, label, #mounts > 1, mount, selected, mounts)
        end
    end
    if front then
        M.drawStationMarker(front.screenX, front.screenY, front == selected, front.icon or fallback,
            front.title, #mounts > 1, front, selected, mounts)
    end
    if ownFocus then caption.neighbours = nil end
end

function M.drawSkidHolderPoints(player)
    local mounts, selected = M.getSkidHolderPoints(player, true)
    if mounts then M.drawStationMarkers(mounts, selected) end
end

local function drawPreview(point)
    local progress = getProgress()
    if progress == nil or not point.visible then return end

    if point.key ~= "inspection" and not point.zone then
        drawMarker(point, nil, progress)
        return
    end
    local selected = point.key == "inspection" and getInspectionOptions()[inspectionWheel.selectedChoice] or nil
    local markerAlpha = 1
    if selected ~= nil then
        local remaining = inspectionWheel.selectionProgress > 0
            and inspectionWheel.progress / inspectionWheel.selectionProgress or 0
        markerAlpha = 1 - remaining
        -- As the selected action moves to the centre it replaces the vehicle icon.
        if inspectionWheel.progress > 0 then drawMarker(point, nil, nil, remaining) end
        local diameter = getMarkerDiameter(point, true)
        drawCentered(background, point.x, point.y, diameter, wheel.fill, 0.98 * markerAlpha)
        drawCentered(serviceMarker.getMasks()[1], point.x, point.y, diameter, wheel.paper, 0.34 * markerAlpha)
        local count = #getInspectionOptions()
        local layout = getWheelLayout(count)
        local offset = layout[inspectionWheel.selectedChoice]
        local startScale = getWheelVisuals(inspectionWheel.selectionProgress)
        local travel = 1 - (1 - remaining)^3
        local radius = (CASE_WHEEL_RADIUS + (count > 1 and 0.003 or 0)) * startScale * travel
        local size = diameter * 0.59 + (0.042 * layout.iconScale * startScale - diameter * 0.59) * travel
        drawCentered(getIcon(selected), point.x + offset.x * radius / g_screenAspectRatio,
            point.y + offset.y * radius, size, CREAM, 1)
    else
        drawMarker(point)
    end
    if point.key == "inspection" then
        drawProgressRing(point.x, point.y, getMarkerDiameter(point, selected ~= nil or point == focus),
            progress, wheel.accent, markerAlpha)
    else
        drawProgressRing(point.x, point.y, getMarkerDiameter(point, point == focus), progress,
            point == fluidInspection and CREAM or MARKER_ACCENT_AIMED, markerAlpha)
    end
end

local function getVisiblePoints(player, held)
    -- The held wrench works the marker and points as bare hands do.
    if held ~= nil and (held == wrench.tool or held == M.heldDrainHose) then held = nil end
    local case = caseWheel.target
    local showCase = caseWheel.player == player and case ~= nil and not case.isDeleted
        and (ADS_ToolCase.getMarker(case, player) ~= nil
            or (ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.getLockerDisplayMarker(case, player, true) ~= nil))
    local showDrain = vehicle ~= nil and not vehicle.isDeleted and held == serviceTool and pointKeys ~= nil
    local showStore = storeMarker.visible == true and storeMarker.player == player
    return showCase, showDrain, showStore
end

-- Project once with the render camera. The list is local to the visible machine
-- and reused each frame. At equal depth keep the focused marker on top.
function pointLook.queueMarker(p, x, y, depth)
    local queue = pointLook.layout
    p.drawX, p.drawY, p.drawDepth = x, y, depth or 1
    local i = #queue + 1
    while i > 1 do
        local prev = queue[i - 1]
        if prev.drawDepth > p.drawDepth or (prev.drawDepth == p.drawDepth and prev ~= focus) then break end
        queue[i] = prev
        i = i - 1
    end
    queue[i] = p
end

function serviceMarker.coneDetail(point, distanceSq, active)
    -- Check special access geometry only for icons inside the screen cone
    -- whose ordinary hand reach was not already confirmed during input.
    local inside = not active and distanceSq <= STYLE.CONE_RADIUS ^ 2 and (point.withinReach or pointLook.isWithinReach(point,
        pointLook.px, pointLook.py, pointLook.pz, ADS_Config.SERVICE_POINTS.CONE_PREVIEW_MARGIN))
    local owner = point.greaseVehicle or (point.loaderZone and wrench.loader) or vehicle
    return serviceMarker.animateCone(point, inside, owner and owner.rootNode, active)
end

-- A partial overlap away from the crosshair must not disable either action.
-- Round markers and rounded buttons use the same test in screen-height units.
function pointLook.underReticle(p, cone, scanPoint)
    local radius, straight, vertical = nil, 0, 0
    if p == storeMarker then
        -- Measure the animated button once for occlusion, drawing and next-frame input.
        local lift = wheel.focusScale(p, p.enabled and p.focused and p.text)
        p.actionScale = 1 + STYLE.ACTION_GROWTH * lift
        local w, h = pointLook.pillSize(p.text, p.focused, false, nil, p.actionScale)
        p.pillWidth = w
        radius = h * STYLE.ACTION_RADIUS
        straight = math.max(0, w * g_screenAspectRatio * 0.5 - radius)
        vertical = h * 0.5 - radius
    else
        radius = getMarkerDiameter(p, p == focus) * 0.5
        if p.zone then radius = radius * STYLE.ZONE_SCALE end
    end
    local dx = math.max(0, math.abs(p.drawX - 0.5) * g_screenAspectRatio - straight)
    local dy = math.max(0, math.abs(p.drawY - 0.5) - vertical)
    local distanceSq = dx * dx + dy * dy
    if p ~= storeMarker then
        -- Open wheels, repairs, scans and parts-order badges remain legible.
        local active = p == focus or p == previewPoint or p == scanPoint or p.drawDepth < 0 or p.orderState
        p.markerDetail = cone and serviceMarker.coneDetail(p, distanceSq, active) or 1
        local collapsed = p.problem and STYLE.ALERT_DIAMETER or STYLE.DOT_DIAMETER
        p.clipRadius = radius * p.markerDetail + collapsed * 0.5 * (1 - p.markerDetail)
    end
    return distanceSq <= radius * radius
end

function serviceMarker.drawProblemCount(count)
    local aspect, font, height = g_screenAspectRatio, 0.015, 0.036
    local pxW, pxH = getPixelSize()
    local counter = serviceMarker.counter
    if counter == nil then
        counter = {label = g_i18n:getText("ads_inspection_problem_points")}
        serviceMarker.counter = counter
    end
    if setTextBold then setTextBold(true) end
    if counter.count ~= count or counter.aspect ~= aspect or counter.screenHeight ~= g_screenHeight then
        counter.count, counter.aspect, counter.screenHeight = count, aspect, g_screenHeight
        counter.text = tostring(count)
        counter.labelWidth = getTextWidth(font, counter.label)
        counter.valueWidth = math.max(0.012 / aspect, getTextWidth(font, counter.text))
    end
    local left, top = g_hudAnchorLeft or g_safeFrameOffsetX or 0.025, g_hudAnchorTop or (1 - (g_safeFrameOffsetY or 0.035))
    -- Keep the top-left corner free for the native F1 controls when visible.
    local help = g_currentMission.hud and g_currentMission.hud.inputHelp
    if help and help.lineBg and help:getVisible() then
        left = left + math.max(help.lineBg.width, help.comboBg and help.comboBg.width or 0) + 0.010 / aspect
    end
    local width = counter.labelWidth + counter.valueWidth + 0.073 / aspect
    local mid, bottom = top - height * 0.5, top - height
    local divider = left + 0.049 / aspect + counter.labelWidth
    local accent, paper = STYLE.ACTION_CORAL, wheel.paper
    caption.drawFrame(left, bottom, width, height, 1, pxW, pxH)
    drawRoundedRect(left, bottom + 0.003, 0.0035 / aspect, height - 0.006, 0.00175,
        accent[1], accent[2], accent[3], 1)
    drawCentered(caption.icon(caption.tiles.warning), left + 0.021 / aspect, mid, 0.018, accent, 1)
    drawFilledRect(divider, bottom + 0.008, pxW, height - 0.016, paper[1], paper[2], paper[3], 0.32)
    setTextAlignment(RenderText.ALIGN_LEFT)
    setTextColor(paper[1], paper[2], paper[3], 1)
    renderText(left + 0.037 / aspect, mid - font * 0.36, font, counter.label)
    local number = STYLE.ACTION_WARNING
    setTextColor(number[1], number[2], number[3], 1)
    renderText(divider + 0.012 / aspect, mid - font * 0.36, font, counter.text)
    if setTextBold then setTextBold(false) end
    setTextColor(1, 1, 1, 1)
end

local function drawPoints(showCase, showDrain, showStore)
    ensureMarkerOverlays()
    local queue = pointLook.layout
    local problems = 0
    storeMarker.coveredAtReticle = false
    storeMarker.hub = nil
    if showStore then
        local x, y, depth = pointLook.project(nil, storeMarker.worldX, storeMarker.worldY, storeMarker.worldZ)
        if x ~= nil then pointLook.queueMarker(storeMarker, x, y - storeMarker.drop, depth) end
    end
    if showCase then drawCase() end
    if showDrain then
        local boxShown = isBoxWheelShown()
        local activeRepair = wrench.repair and wrench.hasActiveRepair()
        local inspecting = manualInspectionVehicle == vehicle and (manualPoints.isPreShiftMode() or wrench.level ~= nil)
            and not boxShown and not wrench.repair
        for _, key in ipairs(pointKeys) do
            local p = points[key]
            -- Count cached results in the existing pass, before projection and occlusion.
            p.problem = inspecting and p.offset ~= nil and manualPoints.isProblem(p)
            if p.problem then problems = problems + 1 end
            p.coveredAtReticle = false
            if p.visible and (previewPoint == nil or p == previewPoint) and (not boxShown or key == "inspection") then
                local x, y, depth = pointLook.project(nil, p.worldX, p.worldY, p.worldZ)
                if x ~= nil then
                    -- Open menus and ongoing repairs stay usable until they close.
                    local active = (key == "inspection" and (boxShown or inspectionWheel.progress > 0))
                        or (p.zone and ((wrench.component ~= nil and wrench.component.point == p)
                            or (activeRepair and wrench.getActiveRepair(p) ~= nil)))
                    pointLook.queueMarker(p, x, y, active and -1 or depth)
                    if key == "inspection" and showStore and storeMarker.drop > 0 then storeMarker.hub = p end
                end
            end
        end
    end
    local cone = ADS_Config.HUD.SOFT_FOCUS_CONE ~= false
    local auto = wrench.autoScan
    local task = auto and auto.tasks[auto.index]
    local scanPoint = task and task.point or wrench.scan and wrench.scan.point
    local frontDepth
    for i = #queue, 1, -1 do
        local p = queue[i]
        local keepHub = (p == points.inspection and auto ~= nil) or (p == storeMarker.hub and storeMarker.focused)
        if pointLook.underReticle(p, cone and not keepHub, scanPoint) then
            if frontDepth == nil then frontDepth = p.drawDepth end
            p.coveredAtReticle = p.drawDepth > frontDepth
        end
    end

    local phase
    pointLook.lastMarker = #queue
    for i = 1, #queue do
        pointLook.nextMarker = i + 1
        local p = queue[i]
        if p == storeMarker then
            drawStoreMarker()
        else
            local inputX, inputY = p.x, p.y
            p.x, p.y = p.drawX, p.drawY
            if p == previewPoint or (p == focus and p == fluidInspection) then
                drawPreview(p)
            else
                if phase == nil and (serviceTool ~= nil or dismantleMode or M.drainHoseMode
                    or manualPoints.isFastenerAction(p.key)) then
                    phase = getWavePhase()
                end
                drawMarker(p, phase)
            end
            p.x, p.y = inputX, inputY
        end
        queue[i] = nil
    end
    pointLook.nextMarker, pointLook.lastMarker = nil, nil
    if problems > 0 then serviceMarker.drawProblemCount(problems) end
end

local function canDrawCrosshair(player)
    return player.isOwner and player.camera ~= nil and player.camera.isFirstPerson and player.hands ~= nil
end

-- The drum or vacant place R uses while the player pushes the oil trolley. The
-- trolley chooses it by distance (ADS_OilBarrels.findDriverCandidate), without aiming.
function pickup.drawDriverChoice(player)
    local trolley = player.getCurrentVehicle ~= nil and player:getCurrentVehicle() or nil
    if trolley == nil or ADS_OilDispenser == nil then return end
    local pallet, mode, place = ADS_OilDispenser.getDriverChoice(trolley)
    if pallet == nil then return end
    local isUnload = mode == ADS_OilBarrels.MODE_UNLOAD
    local wx, wy, wz = localToWorld(ADS_BarrelPallet.getPumpSockets(pallet)[place].placeNode, 0,
        isUnload and pickup.DRUM_VACANT_Y or pickup.DRUM_LID_Y, 0)
    local x, y, depth = project(wx, wy, wz)
    if x <= 0 or x >= 1 or y <= 0 or y >= 1 or depth < 0 or depth > 1 then return end
    local icon = pickup.pumpIcon(isUnload and "toPallet" or "toTrolley")
    local reading = pickup.drumReading(isUnload and trolley or pallet, place)
    pickup.drawMarker(caption.marker(pallet, place, true), x, y, icon ~= nil and getPathIcon(icon) or nil,
        g_i18n:getText(isUnload and "ads_barrel_unload_action" or "ads_barrel_load_action"),
        reading and reading.label, false, nil, STYLE.SKID_MARKER_DIAMETER, nil, nil, "drum", reading)
end

function M.draw(warningBounds)
    wheel.warningBounds = warningBounds
    pointLook.drawHud()
    wheel.warningBounds = nil
end

function pointLook.drawHud()
    caption.frame = caption.frame + 1
    caption.current = nil
    -- Input may still hold the previous draw's shutter focus when a wheel,
    -- placement mode or GUI suppresses collection for this frame.
    if ADS_DailyShutters and ADS_DailyShutters.clearHudFocus then ADS_DailyShutters.clearHudFocus() end
    local enabled = isHandsEnabled()
    -- ads_inspectionPoints draw on: world gizmos of every point, independent of the mode and of the held tool.
    if enabled and ADS_ServicePoints ~= nil and ADS_ServicePoints.drawDebugPoints ~= nil then ADS_ServicePoints.drawDebugPoints() end
    local player = g_localPlayer
    if player == nil or g_gui:getIsGuiVisible() or player:getIsInVehicle() then
        M.skidFillerPulseStartedAt = nil
        caption.previous = nil
        if enabled and player ~= nil and not g_gui:getIsGuiVisible() then pickup.drawDriverChoice(player) end
        return
    end
    local held = player:getHeldHandTool()
    local showReticle
    if enabled then
        local placing = ADS_PlayerInput ~= nil and ADS_PlayerInput.getActiveWallPlacement ~= nil
            and ADS_PlayerInput.getActiveWallPlacement()
        local installing = ADS_WallMount ~= nil and ADS_WallMount.getActiveInstallation ~= nil
            and ADS_WallMount.getActiveInstallation()
        if not placing and not installing then
            showReticle = pointLook.drawWorldPoints(player, held)
            if wrench.showAppliances and held == wrench.tool and not M.hasExclusiveWheel(player) then wrench.drawAppliances() end
            caption.finish()
        else
            caption.previous = nil
        end
    else
        caption.previous = nil
        M.skidFillerPulseStartedAt = nil
    end

    if not canDrawCrosshair(player) then return end
    if held == nil and showReticle and nativeHandsDraw ~= nil then
        nativeHandsDraw(player.hands)
    elseif held ~= nil and held.typeName ~= nil and (held.typeName:find(modTypePrefix, 1, true) == 1
        or ADS_Canisters.getHeldPourKey ~= nil and ADS_Canisters.getHeldPourKey(held) ~= nil) then
        local spec = player.hands.spec_hands
        if spec ~= nil and spec.crosshair ~= nil then spec.crosshair:render() end
    end
end

M.collectsShutters = true
function pointLook.drawWorldPoints(player, held)
    if pickup.heaterWheel and pickup.player == player and held == nil then
        pickup.draw(pickup.heaterWheel, true)
        return true
    end
    local showCase, showDrain, showStore = getVisiblePoints(player, held)
    if wrench.isMiniGameActive() then
        if showDrain then drawPoints(false, true, false) end
        return showDrain
    end
    if showCase or showDrain or showStore then drawPoints(showCase, showDrain, showStore) end
    if M.hasExclusiveWheel(player) then return showCase or showDrain or showStore end
    local shutters, shutter, moving
    if ADS_DailyShutters and ADS_DailyShutters.collectHudPoints then
        shutters, shutter, moving = ADS_DailyShutters.collectHudPoints(player)
    end
    local mounts, station = M.getSkidHolderPoints(player, true, true)
    if shutter then station = nil end
    local showPickup = pickup.heldTool == held and pickup.player == player and pickup.visible
        and not player:getAreHandsHoldingObject()
    -- Match primary input priority. Project the foreground item only once,
    -- including any visual offset for a meter, heater or placement target.
    local selected, x, y, sy, radius
    if shutter then
        x, y = shutter.screenX, shutter.screenY
    elseif station then
        x, y = station.screenX, station.screenY
    elseif showPickup then
        selected = pickup.focus or (pickup.leadAction == nil and (pickup.preview or pickup.ground) or nil)
        if selected then
            x, y, sy = pickup.screenPosition(selected)
            radius = (selected.diameter or CASE_MARKER_DIAMETER) * 0.67
        end
    end
    if x and (shutter or station or not selected.previewOnly) then
        caption.beginFocus(x, y, radius)
    end
    if shutters and not shutter then M.drawStationMarkers(shutters, nil, not x and moving or nil) end
    if mounts and not station then M.drawStationMarkers(mounts) end
    if showPickup then
        if pickup.points ~= nil then
            for _, point in pairs(pickup.points) do
                if point ~= selected then pickup.draw(point) end
            end
        end
        if pickup.direct ~= nil and pickup.direct ~= selected then pickup.draw(pickup.direct) end
        if selected and x then pickup.draw(selected, true, x, y, sy) end
    end
    if station then M.drawStationMarkers(mounts, station) end
    if shutter then M.drawStationMarkers(shutters, shutter) end
    caption.neighbours = nil
    local skidPoint = held ~= nil and M.getSkidGunPoint(held, false) or nil
    if skidPoint ~= nil then
        M.drawSkidGunPoint(skidPoint)
    else
        M.skidFillerPulseStartedAt = nil
    end

    if held ~= nil and adsHandTools ~= nil then
        local source, title, notice, blocked, progress, nearby, oil, reading = adsHandTools.getGreaseReloadPoint(held)
        local icon = oil and pickup.oilerRefillIcon or GREASE_RELOAD_ICON
        if nearby ~= nil then
            local grouped = source ~= nil or #nearby > 1
            for _, cartridge in ipairs(nearby) do
                pickup.drawGreaseReload(cartridge, icon, nil, nil, nil, nil, grouped)
            end
        end
        if source ~= nil then pickup.drawGreaseReload(source, icon, title, notice, blocked, progress, nil, reading) end
    end

    return showCase or showDrain or showStore or showPickup
end

if nativeHandsDraw ~= nil then
    function HandToolHands:onDraw(...)
        local player = self:getCarryingPlayer()
        local hud = g_currentMission ~= nil and g_currentMission.hud or nil
        if player ~= nil and player == g_localPlayer and isHandsEnabled() and canDrawCrosshair(player)
            and hud ~= nil and hud.isVisible and not g_gui:getIsGuiVisible()
            and not player:getIsInVehicle() and player:getHeldHandTool() == nil then
            local showCase, showDrain, showStore = getVisiblePoints(player, nil)
            -- ADS_Hud draws after this callback. Move the stock reticle there
            -- only when it would otherwise be covered by a service overlay.
            if showCase or showDrain or showStore or (pickup.player == player and pickup.heldTool == nil and pickup.visible
                and not player:getAreHandsHoldingObject()) then return end
        end
        return nativeHandsDraw(self, ...)
    end
end

function M.delete()
    for tile, overlay in pairs(caption.icons) do
        overlay:delete()
        caption.icons[tile] = nil
    end
    caption.slots, caption.current, caption.previous, caption.result = {}, nil, nil, nil
    caption.markers = setmetatable({}, caption.weakKeys)
    serviceMarker.skid.visual = nil
    serviceMarker.counter = nil
    M.evacuationLook = {}
    pointLook.store, pointLook.holder, pointLook.filler = {}, {}, {}
    wrench.cartReturn = nil
    M.clear()
    M.skidFillerPulseStartedAt, M.skidGunProbe = nil, nil
    -- The next mission reads the saved preference again.
    handsEnabled = nil
    M.clearCase()
    pendingTransfer = nil
    boxWheel, storeMarker, boxTransfer = {}, {}, nil
    for path, overlay in pairs(pathIcons) do
        overlay:delete()
        pathIcons[path] = nil
    end
    for count, layout in pairs(wheelLayouts) do
        if layout.arc ~= nil then layout.arc:delete() end
        if layout.dashedArc ~= nil then layout.dashedArc:delete() end
        for _, sector in ipairs(layout) do
            if sector.masks ~= nil then
                for _, overlay in ipairs(sector.masks) do overlay:delete() end
            end
        end
        wheelLayouts[count] = nil
    end
    for tile, overlay in pairs(caseIcons) do
        overlay:delete()
        caseIcons[tile] = nil
    end
    for _, option in ipairs(inspectionOptions) do
        if option.overlay ~= nil then option.overlay:delete(); option.overlay = nil end
    end
    for _, option in ipairs(M.implementInspectionOptions) do
        if option.overlay ~= nil then option.overlay:delete(); option.overlay = nil end
    end
    for _, option in ipairs({M.batteryDisconnectOption, M.batteryConnectOption}) do
        if option.overlay ~= nil then option.overlay:delete(); option.overlay = nil end
    end
    for _, option in ipairs(wrench.options) do
        if option.overlay ~= nil then option.overlay:delete(); option.overlay = nil end
    end
    for _, point in pairs(points) do
        if point.overlay ~= nil then
            point.overlay:delete()
            point.overlay = nil
        end
    end
    for i, mask in ipairs(serviceMarker.masks) do
        mask:delete()
        serviceMarker.masks[i] = nil
    end
    if backIcon ~= nil then backIcon:delete(); backIcon = nil end
    if mainRing ~= nil then mainRing:delete(); mainRing = nil end
    if background ~= nil then background:delete() end
    if outline ~= nil then outline:delete() end
    background, outline = nil, nil
end

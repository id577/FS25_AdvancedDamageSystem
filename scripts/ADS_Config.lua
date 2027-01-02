-- ==========================================================
--                     GLOBAL SETTINGS
-- ==========================================================

ADS_Config = {
    VER = 138,
    DEBUG = false,

    TEST_LAB = {
        TELEMETRY_INTERVAL_MS = 500,
        RESULT_REFRESH_MS = 500 -- Allow the normal vehicle update stream to follow the server reply.
    },

    -- Shared enclosure scanner and server heating. Physics budget is global.
    ROOM_PROBE = {
        RAYS_PER_FRAME = 8,
        ANIMATION_INTERVAL_MS = 200,
        WALL_STEP = 0.75,
        WALL_HEIGHTS = {1, 3},
        JAMB_REACH_M = 0.16, -- Maximum lateral search on either side of a missed wall ray.
        JAMB_DEPTH_M = 0.75, -- Recess between a gate and its frame.
        WALL_CEILING_CLEARANCE = 0.30, -- Keep the upper wall ray below low roofs (m).
        RESTORE_TIMEOUT_MS = 120000, -- Bound the initial wait for a saved room, even with stuck animations.
        RESTORE_MOVE_M = 0.5, -- Ignore small settling movements of parked vehicles after load.
        EDGE_TOLERANCE = 2.5,
        MAX_ROOMS = 8, -- Bound the search through open interior gates per command.
        MAX_DISTANCE = 80,
        VEHICLE_UPDATE_MS = 100,
        VEHICLE_SEARCH_MS = 1000,
        VEHICLES_PER_FRAME = 16,
        OUTSIDE_MARGIN = 10, -- Include engines on the apron and under attached porches.
        THERMOMETER = {
            UPDATE_MS = 200,
            WEATHER_SAMPLE_GAME_MS = 60000, -- Keep outdoor extrema during sleep and time acceleration.
            FRONT_OFFSET_M = 0.25 -- Read the side of the wall the instrument faces.
        },
        -- Mission time. Only the local diagnostic accepts a clock multiplier
        -- and synthetic weather. Live sites share the current forecast.
        HEAT = {
            UPDATE_MS = 200,
            REACH_M = 4,
            FRONT_OFFSET_M = 1, -- Seed the room on the discharge side of a wall mount.
            SYNC_MS = 1000, -- Quantized air and output readings. Switches update immediately.
            FAN_DISTANCE_M = 35,
            FAN_RPM = 420,
            DEFAULT_KW = 30,
            DEFAULT_SPEED = 1,
            OUTSIDE_C = -10,
            TARGET_C = 15,
            TARGET_MIN_C = 5,
            TARGET_MAX_C = 30,
            TARGET_STEP_C = 5,
            HYSTERESIS_C = 1,
            TIMER_START_HOUR = 5,
            TIMER_STOP_HOUR = 8,
            PORTABLE_UPDATE_MS = 250,
            PORTABLE_MOVE_M = 0.25,
            -- Blower-only electrical load by nominal heater size (kW).
            FAN_KW = {[3] = 0.04, [15] = 0.12, [60] = 0.45},
            RETIRE_DELTA_C = 0.1, -- Release an empty site once residual heat dissipates.
            LOSS_PERCENT = 100, -- Exchange with outdoor air, including exterior openings.
            LOSS_TUNING = {min = 50, max = 200, step = 10},
            CAPACITY_KWH_PER_M3_K = 0.00055, -- Effective air and interior thermal mass.
            COOLING_HOURS = 2,
            PASSAGE_KW_PER_M2_K = 0.16,
            EXTERIOR_KW_PER_M2_K = 0.25
        }
    },

    INSTALLATION_BOX = {
        REACH_M = 3.5, -- Target must be within reach of both the player and the carton.
        INSTALL_MS = 2500, -- Start after confirming the preview.
        DISMANTLE_MS = 2500, -- One click runs the impact wrench before repacking.
        WORK_CHECK_MS = 100,
        PACK_SEARCH_RADIUS_M = 5, -- Limit the carton search around both the mount and the operator.
        PACK_SEARCH_STEP_M = 0.5, -- Spacing of fallback positions on the floor.
        PACKAGE_MOVE_M = 0.15, -- Cancel if the carton is moved during installation.
        PLAYER_EYE_HEIGHT_M = 1.55,
        POST_STEP_M = 0.012, -- Maximum height difference under the mounting plate.
        PREVIEW_INTERVAL_MS = 50
    },

    HEATER_DELIVERY = {
        PACKAGE_REACH_M = 3.5,
        PLAYER_REACH_M = 5,
        WALL_REACH_FROM_PACKAGE_M = 6,
        PLAYER_EYE_HEIGHT_M = 1.55,
        PREVIEW_INTERVAL_MS = 50
    },

    SERVICE_POINTS = {
        EDITOR_REQUEST_TIMEOUT_MS = 15000, -- Release the draft if a save or reset reply never arrives.
        LOOK_INTERVAL_MS = 50,
        OCCLUSION_INTERVAL_MS = 100,
        NEARBY_LOOK_INTERVAL_MS = 200,
        DISPLAY_DISTANCE = 3.5, -- m to select a vehicle or stay near its bounds
        MANUAL_KEEP_DISTANCE = 8.0, -- m from the selected vehicle's bounds with an inspection mode open
        USE_DISTANCE = 2.5, -- m from individual service points
        CONE_PREVIEW_MARGIN = 1.0, -- m beyond each point's usable reach, for HUD icons only
        INSPECTION_USE_DISTANCE = 1.5, -- horizontal meters from vehicle bounds
        IMPLEMENT_GREASE = {
            -- Small visual clearance from the named pin or shaft, in metres.
            HINGE_SIDE_OFFSET = 0.065,
            FRONT_LOADER_HINGE_MAX_HALF_WIDTH = 0.60, -- estimated mount half-width for centered boom axes
            BEARING_REAR_OFFSET = 0.04,
            MARKER_HEIGHT_OFFSET = 0.07,
            MAX_HEIGHT_ABOVE_GROUND = 1.35,
            MIN_HINGE_ROTATION = math.rad(10)
        },
        FASTENERS = {
            RATCHET_FULL_DURATION_MS = 8000,
            WRENCH_FULL_DURATION_MS = 4000,
            FULL_LEVEL = 0.99,
            MAX_SPEED_KMH = 1.0,
            MARKER_HEIGHT_OFFSET = 0.12,
            MAX_HEIGHT_ABOVE_GROUND = 1.35
        },
        EXTERIOR_ACCESS = {
            MIN_DEPTH = 1.5, -- resolve points at least this far inside the estimated side
            USE_DISTANCE = 1.5, -- horizontal reach from the local surface
            MARKER_CLEARANCE = 0.12, -- legacy reach anchor only, cancelled when measuring distance
            MIN_HEIGHT = 0.65, MAX_HEIGHT = 1.85, -- marker height above the body bottom
            LOWER_PROBE_HEIGHT = 0.45, -- also leave room beside wheels and tracks at leg height
            PROBE_MARGIN = 0.35, -- start outside the size box
            PROBE_STEPS = {0, -0.45, 0.45} -- adjacent positions along the same service bay
        },
        -- Automatic points against the machine's own collision. The declared vehicle size may be
        -- much larger than the body; a point beyond these tolerances is pulled back onto it.
        BODY_CHECK = {
            SECTION_STEP = 0.25, -- m between measured cross-sections
            HEIGHTS = {0.70, 1.10, 1.50, 1.90, 2.20}, -- m above the body bottom, below a folded auger
            MIN_HALF_WIDTH = 2.5, -- m, start of the probe when the declared size is too narrow
            SIDE_TOLERANCE = 0.25, -- coarse outline only; visible markers end exactly on the surface
            MAX_RECESS = 0.35, -- a deeper gap beside a marker is a recess: use the panel above or below it
            HEIGHT_STEP = 0.10, -- m between the heights searched for that panel
            END_TOLERANCE = 0.60 -- hitches, grilles and lights often have no collision of their own
        },
        HARVEST_LUBRICATION_ACCESS = {
            AUGER_PIVOT_RADIUS = 0.22, -- m from the swing axis to the outer face of the swivel
            HEIGHTS = {1.35, 1.65, 1.90}, -- ground-level hand heights
            LONGITUDINAL_STEPS = {0, -0.50, 0.50, -1.0, 1.0},
            MIN_GREASE_SEPARATION = 0.45,
            PANEL_INSET = 0.01,
            MAX_APPROACH_OVERHANG = 0.40,
            -- Fractions of the chassis length, from its centre, used to search for solid panels.
            SEARCH_POSITIONS = {
                grain = {0.32, 0.02, -0.22}, rice = {0.32, 0.02, -0.22}, forage = {0.32, 0.04, -0.05},
                rootCrop = {0.29, -0.06, -0.26}, vegetable = {0.29, 0, -0.24},
                sugarcane = {0.31, 0.02, -0.24}, vine = {0.26, 0, -0.28}, cotton = {0.32, 0.10, -0.34},
                generic = {0.28, 0, -0.22}
            }
        },
        AIM_RADIUS = 0.047, -- fraction of screen height, corrected for aspect ratio
        OUTLINE_PULSE_PERIOD_MS = 1600,
        MENU_OPEN_MS = 115,
        MARKER_FOCUS_IN_MS = 100,
        MARKER_FOCUS_OUT_MS = 80,
        REPAIR_CART_NOTICE_MS = 4000,
        REPAIR_CART_PULSE_MS = 1000,
        MANUAL_INSPECTION_MS = 1000,
        MANUAL_INSPECTION_EXPAND_MS = 115,
        -- Removing the air filter or battery through its point fills the ring this long first.
        DISMANTLE_HOLD_MS = 1000,
        VEHICLE_AIM_RADIUS = 0.13, -- acquire or retain the vehicle around its projected service points
        -- Body-relative fallback when a vehicle has no inferred service geometry.
        INSPECTION_FLUID_OFFSETS = {
            motorOil = {0.35, 0.35, 0.25}, coolant = {-0.35, 0.35, 0.35},
            transmissionHydraulicOil = {0.35, 0.35, -0.25}, hydraulicOil = {-0.35, 0.35, -0.25}
        },
        FLUID_ACCESS = {
            TARGET_HEIGHT = 1.30, -- above the body bottom
            MAX_HEIGHT = 1.65,
            MAX_LIFT = 0.50,
            BODY_HALF_WIDTH_RATIO = 0.72, -- toward the side of the service bay
            MAX_SIDE_SHIFT = 0.65,
            MAX_LENGTH_SHIFT = 0.40,
            POUR_DISTANCE = 2.1 -- m from the player's feet to the filler
        },
        -- Manual-inspection points beyond the fluids (air filter, battery, radiator, air intake and the
        -- lubrication points). Fractions of the body size, like INSPECTION_FLUID_OFFSETS:
        -- {width, height above the body bottom, length} measured from the body centre.
        -- Starting values; the inferred families (stages 1-5) take over where they have geometry.
        POINT_FALLBACK = {
            airFilter = {0.20, 0.62, 0.28}, battery = {-0.42, 0.22, 0.12},
            radiator = {0, 0.42, 0.46}, airIntake = {-0.15, 0.70, 0.32},
            chassisLubrication = {0.30, 0.30, 0.38}, hitchLubrication = {0.25, 0.35, -0.45},
            loaderLubrication = {0.45, 0.45, 0.20}, workUnitLubrication = {-0.45, 0.40, 0.25}
        },
        POINT_MIN_SEPARATION = 0.30, -- m between any two manual-inspection points, fluids included
        POINT_MAX_HEIGHT_ABOVE_GROUND = 2.2, -- m above the body bottom, so a combine point stays in hand reach
        POINT_BODY_INSET = 0.05, -- m kept inside the body width and length
        -- Blow-out zones for the air compressor (ADS_ServicePoints.getBlowOutZones): where aiming
        -- the blow gun counts as aiming at the radiator or at the air intake. Each zone is one or
        -- more spheres: around the manual-inspection point and, for the radiator, around the
        -- reversible fan's dust outlet(s) too. Radius = vehicle width x WIDTH_RATIO, clamped to
        -- MIN..MAX, plus TOLERANCE, deliberately a little larger than the part.
        BLOW_OUT_ZONES = {
            radiator = {WIDTH_RATIO = 0.25, MIN = 0.45, MAX = 1.10, USE_FAN_PLACEMENTS = true},
            airIntake = {WIDTH_RATIO = 0.12, MIN = 0.35, MAX = 0.70},
            TOLERANCE = 0.25,
            -- Server: a remote blow gun's carrier may stand this far (m) beyond the
            -- HAND_TOOLS.RAYCAST_DISTANCE from the nearest zone (feet vs. aim, latency).
            SERVER_TOLERANCE = 2.0
        },
        -- Onboard air outlet of a machine with compressed air (ADS_ServicePoints.getAirSupplyOffset):
        -- its red trailer supply coupling when the machine has one, otherwise the engine-side
        -- body side beside the radiator point, this high above the body bottom (m).
        AIR_SUPPLY_POINT_HEIGHT = 1.2,
        -- Visual findings (external symptoms of component faults) in manual inspection: a rough
        -- spot per component, {anchor point, lift (m), length shift (m)}. The anchor is one of the
        -- vehicle family's own inspection points or fluid markers, so the layout follows the
        -- vehicle type (tractor hitch, combine feeder house, loader boom, ...). Lifts that would
        -- leave hand reach go down instead; overlapping findings move apart vertically.
        FINDING_ANCHORS = {
            DEFAULT = {"motorOil", 0.50, 0},
            engineWiringHarness = {"motorOil", 0.45, -0.35},
            turbocharger = {"airFilter", 0.30, -0.25},
            coolantPump = {"coolant", 0.30, -0.40},
            coolingFanDrive = {"radiator", 0.30, -0.25},
            radiator = {"radiator", -0.30, 0.10},
            differentialFinalDrive = {"transmissionHydraulicOil", 0.35, 0},
            finalReductionSet = {"transmissionHydraulicOil", 0.35, -0.40},
            brakeMechanisms = {"transmissionHydraulicOil", -0.10, 0.40},
            -- Internal drives keep their prior inspection position without adding a grease point.
            ptoDriveShaft = {"ptoLubrication", 0, 0, fallback = {"hitchLubrication", -0.30, 0}},
            hitchLiftCylinders = {"hitchLubrication", 0.40, 0},
            threePointHitch = {"hitchLubrication", 0, -0.35},
            hydraulicHoses = {"hydraulicOil", 0.40, 0},
            hydraulicValveBlock = {"hydraulicOil", 0.40, 0.40},
            frontDriveAxle = {"chassisLubrication", -0.15, 0.35},
            steeringMechanism = {"chassisLubrication", 0.35, 0},
            trackTensioner = {"chassisLubrication", 0, 0.45},
            workEquipmentHydraulicCylinders = {"loaderLubrication", 0.40, 0},
            workEquipmentPinsBushings = {"loaderLubrication", 0, 0.40},
            forageChoppingUnit = {"workUnitLubrication", 0.40, 0},
            sugarcaneChoppingUnit = {"workUnitLubrication", 0.40, 0},
            rootCropCleaningUnit = {"workUnitLubrication", 0.40, -0.50},
            vineShakingUnit = {"workUnitLubrication", 0.40, 0},
            cottonPickingUnit = {"workUnitLubrication", 0.40, 0},
            unloadingAuger = {"airIntake", 0, -0.60},
            forageDischargeUnit = {"airIntake", 0, 0.60},
            unloadingConveyor = {"hitchLubrication", 0.40, 0}
        },
        -- Manual points whose look with the impact wrench in hand works the wrench (pose and
        -- work sounds), as a zone scan does; the other points are only looked at. The field
        -- filters are shown only with the wrench, which opens them to read their condition.
        WRENCH_WORK_POINTS = {airFilter = true, oilFilter = true, fuelFilter = true,
            transmissionHydraulicOilFilter = true, hydraulicOilFilter = true},
        FINDING_SEPARATION_STEP = 0.12, -- m, vertical search step when a finding overlaps a point
        FINDING_SIDE_STEP = 0.30, -- m, then sideways (in the anchor's frame) if up/down is not enough
        RATCHET = {
            DURATION_MS = 3600,
            -- Screwing an open drain plug back in stops the drain part-way: the
            -- first CLOSE_STROKES strokes of the clip at normal speed
            -- (ADS_Config.getRatchetCloseDurationMs: reach in, strokes, return).
            CLOSE_STROKES = 1,
            RAISE_MS = 160,
            RETURN_MS = 180,
            FINISH_GRACE_MS = 2000,
            SWING_DEGREES = 29,
            REACH_METERS = 0.045,
            LIFT_METERS = 0.022,
            -- Pull start, return start and return end in the edited ratchet clip.
            STROKES_MS = {{0, 440, 1080}, {1080, 1530, 2160}, {2160, 2610, 3240}}
        },
        MAX_DRAIN_SPEED_KMH = 0.5,
        FIELD_FILTER = {
            REMOVE_MS = 4800,
            INSTALL_MS = 5600,
            FINISH_GRACE_MS = 2000,
            PLIER_STROKE_MS = 1570,
            PLIER_STROKES = 3,
            PLIER_SWING_DEGREES = 40,
            FILTER_TURNS = 3,
            INSTALL_REACH_METERS = 0.045,
            -- Install: quick push onto the thread first, then the turns.
            INSTALL_SEAT_MS = 450,
            INSTALL_THREAD_METERS = 0.006,
            START_WARNING_MS = 2500,
            -- A removed filter is put down beside the player: back from the point, to the side, above ground.
            DROP_BACK_METERS = 0.55,
            DROP_SIDE_METERS = 0.35,
            DROP_HEIGHT_METERS = 0.2,
            REMOVED_MESSAGE_MS = 3000,
            REMOVED_NOTICE_TIMEOUT_MS = 6000
        },
        DRAIN_HOSE = {
            LENGTH_METERS = 4,
            CHECK_MS = 200,
            CAP_DURATION_MS = 300,
            OPEN_CAP_OFFSET = {0.028, 0, -0.018},
            OPEN_CAP_ANGLE = 1.57,
            GRIP_FORWARD = 0.575,
            GRIP_DROP = 0.21,
            GRIP_SIDE = 0.122,
            AIM_DISTANCE = 1.5,
            POUR_LIFT_METERS = 0.30,
            AIM_UPDATE_MS = 50,
            AIM_SEND_MS = 100,
            AIM_CHANGE_METERS = 0.005,
            AIM_ORIGIN_RANGE = 2.5,
            AIM_MAX_DISTANCE = 2.5,
            POUR_CLEARANCE_METERS = 0.22,
            EXIT_SPEED = 1.0,
            ARC_TIME = 0.16
        },
        FIELD_DRAIN = {
            UPDATE_MS = 100,
            SYNC_MS = 300,
            SYNC_TIMEOUT_MS = 12300,
            MIN_DURATION_MS = 4500,
            MAX_DURATION_MS = 60000,
            LITERS_PER_SECOND = {motorOil = 1, coolant = 1.6, transmissionHydraulicOil = 2.8, hydraulicOil = 2.4, gearOil = 0.7},
            MAX_MOVEMENT_METERS = 0.15,
            MAX_DROP_METERS = 6,
            STREAM_RADIUS = 0.010,
            -- Persistent stains (ADS_Puddles). Lifetime in GAME hours by the surface
            -- under the stain (time scale and skipped time count): oil (all oils)
            -- soaks in or is washed away slower than coolant, which evaporates.
            -- HARD: concrete, asphalt (objects or painted terrain); DIRT: gravel and
            -- ground off the field; GRASS: meadow, grass field; SOIL: worked field;
            -- HEAP: a heap of material on the terrain.
            PUDDLE_LIFETIME_HOURS = {
                HARD = {OIL = 96, COOLANT = 24},
                DIRT = {OIL = 6, COOLANT = 2},
                GRASS = {OIL = 3, COOLANT = 1},
                SOIL = {OIL = 1, COOLANT = 0.5},
                HEAP = {OIL = 0.5, COOLANT = 0.25}
            },
            -- Share of the lifetime a stain stays as painted before it fades.
            PUDDLE_FADE_HOLD = 0.25,
            -- Setting: lifetime speed-up x0.1..x10; 0 = almost instant (PUDDLE_INSTANT_MS, real time).
            PUDDLE_FADE_SPEED = 1.0,
            PUDDLE_INSTANT_MS = 10000,
            PUDDLE_WASH_DURATION_MS = 6000,
            PUDDLE_WASH_UPDATE_MS = 100,
            PUDDLE_WASH_AIM_TIMEOUT_MS = 350,
            PUDDLE_WASH_MAX_NOZZLE_OFFSET = 2.5,
            PUDDLE_WASH_SURFACE_TOLERANCE = 0.15,
            -- Less fluid than this leaves no persistent stain.
            PUDDLE_MIN_LITERS = 0.02,
            -- A stain of the same fluid closer than this (or half its radius) grows instead.
            PUDDLE_MERGE_METERS = 0.35,
            -- How long a client keeps a finished stream's stain waiting for its server stain.
            PUDDLE_ORPHAN_MS = 5000,
            PUDDLE_LIMIT = 64,
            PUDDLE_MIN_RADIUS = 0.07,
            PUDDLE_MAX_RADIUS = 0.85,
            PUDDLE_RADIUS_PER_ROOT_LITER = 0.10,
            PUDDLE_SURFACE_OFFSET = 0.012,
            -- An overfill spill (fluid run over a filler neck) ends after this pause in the pour.
            SPILL_IDLE_MS = 600
        },
        PARKED_LEAKS = {
            DELAY_MINUTES = 30, -- game time
            RATE_MULTIPLIER = 1,
            MAX_MOVEMENT_METERS = 0.30,
            FALLBACK_HEIGHT_METERS = 0.50,
            MIN_GROWTH_LITERS = 0.001,
            GROWTH_MS = 1500, -- client interpolation between size updates
            -- Rates are liters per game hour. Lines and pressure-fed components
            -- can only lose their residual oil until the pump runs again.
            SOURCES = {
                {failure = "RADIATOR_FAILURE", fluid = "coolant", point = "radiator",
                    startProgress = 0, minRate = 0.08, maxRate = 0.35},
                {failure = "COOLANT_PUMP_FAILURE", fluid = "coolant", point = "coolant",
                    startProgress = 0.25, minRate = 0.05, maxRate = 0.20},
                {failure = "HYDRAULIC_HOSE_FAILURE", point = "hydraulicOil",
                    startProgress = 0.35, minRate = 0.08, maxRate = 0.25, residualLiters = 0.30},
                {failure = "DIFFERENTIAL_FINAL_DRIVE_FAILURE", fluid = "transmissionHydraulicOil", point = "hitchLubrication",
                    startProgress = 0.25, minRate = 0.05, maxRate = 0.18},
                {failure = "FINAL_REDUCTION_SET_FAILURE", fluid = "transmissionHydraulicOil", point = "chassisLubrication",
                    startProgress = 0.25, minRate = 0.05, maxRate = 0.15},
                -- External seepage at joints or rod seals, once visible to an inspection.
                {failure = "HYDRAULIC_VALVE_BLOCK_FAILURE", point = "hydraulicOil",
                    startProgress = 0.25, minRate = 0.05, maxRate = 0.18, residualLiters = 0.20},
                {failure = "WORK_EQUIPMENT_HYDRAULIC_CYLINDERS_FAILURE", point = "loaderLubrication",
                    startProgress = 0.35, minRate = 0.05, maxRate = 0.16, residualLiters = 0.20},
                -- Implement hydraulic lines and cylinder rod seals hold residual oil that
                -- seeps while parked; recharging requires a running carrier tractor.
                {failure = "HEADER_DRIVE_FAILURE", fluid = "gearOil", componentId = "headerDrive",
                    startProgress = 0.15, minRate = 0.006, maxRate = 0.12},
                {failure = "MOWER_DRIVE_FAILURE", fluid = "gearOil", componentId = "mowerDrive",
                    startProgress = 0.15, minRate = 0.006, maxRate = 0.12},
                {failure = "IMPLEMENT_HYDRAULIC_HOSES_FAILURE", fluid = "hydraulicOil",
                    componentId = "implementHydraulicHoses",
                    startProgress = 0.35, minRate = 0.08, maxRate = 0.25, residualLiters = 0.25},
                {failure = "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE", fluid = "hydraulicOil",
                    componentId = "implementHydraulicCylinders",
                    startProgress = 0.35, minRate = 0.05, maxRate = 0.16, residualLiters = 0.20},
                {failure = "SEED_HYDRAULIC_METER_DRIVE_FAILURE", fluid = "hydraulicOil",
                    componentId = "seedHydraulicMeterDrive",
                    startProgress = 0.35, minRate = 0.04, maxRate = 0.14, residualLiters = 0.18},
                {failure = "SEED_HYDRAULIC_FAN_FAILURE", fluid = "hydraulicOil",
                    componentId = "seedHydraulicFan",
                    startProgress = 0.35, minRate = 0.05, maxRate = 0.18, residualLiters = 0.22}
            }
        },
        TRACTOR_GEOMETRY = {
            MIN_WHEELBASE = 0.35,
            ENGINE_REAR_WHEELBASE_RATIO = 0.30,
            ENGINE_FRONT_RADIUS_RATIO = 0.20,
            TRANSMISSION_FRONT_WHEELBASE_RATIO = 0.45,
            BODY_HALF_WIDTH_TRACK_RATIO = 0.45, -- use the inner wheel centres, not dual-wheel width
            BODY_HALF_WIDTH_MAX = 0.75,
            REACH_HEIGHT_RADIUS_RATIO = -0.35,
            OUTLET_HEIGHT_RADIUS_RATIO = 0.08, -- slightly above the axle, inside the estimated housing
            FILTER_HEIGHT_RADIUS_RATIO = 0.35,
            CRAWLER = {
                LONG_TRACK_END_INSET_RATIO = 0.15,
                FALLBACK_LENGTH_RATIO = 0.25,
                ENGINE_FRONT_BODY_INSET = 0.80,
                SUPPORT_HEIGHT_RATIO = 0.30,
                SUPPORT_RADIUS = 0.65, -- chassis placement scale, independent of roller radius
                MIN_INNER_HALF_WIDTH = 0.25,
                DEFAULT_TRACK_WIDTH = 0.75
            },
            COOLANT = {
                INSET_METERS = 0.28, -- behind the grille / cooling geometry centre, not outside it
                REAR_SEARCH_RATIO = 0.30,
                FRONT_SEARCH_RATIO = 0.65,
                BROAD_MESH_RADIUS = 0.60,
                FRONT_EXTENT_RADIUS_RATIO = 0.65,
                MAX_FRONT_EXTENT_METERS = 1.20,
                BODY_FRONT_INSET = 0.35
            },
            -- Region, lateral fraction of body half-width, longitudinal fraction of region length.
            DRAINS = {
                motorOil = {"engine", 0, 0.40},
                coolant = {"engine", 0, 0.88},
                transmissionHydraulicOil = {"transmission", 0, 0.30},
                hydraulicOil = {"transmission", 0.35, 0.78}
            },
            FILTERS = {
                oilFilter = {"engine", 0.70, 0.35},
                fuelFilter = {"engine", -0.70, 0.65},
                transmissionHydraulicOilFilter = {"transmission", -0.70, 0.30},
                hydraulicOilFilter = {"transmission", 0.70, 0.78}
            },
            -- Manual-inspection points: {region, lateral fraction, longitudinal fraction of the region,
            -- height in axle radii above the region's axle}. The region also picks the half-frame of an
            -- articulated tractor. Name hints (battery, air filter, air intake) replace side and length.
            POINTS = {
                airFilter = {"engine", -0.55, 0.65, 1.10}, -- opposite the oil filter
                airIntake = {"engine", -0.85, 0.75, 1.70}, -- top edge of the hood, air-filter side
                radiator = {"engine", 0, 1.00, 1.30}, -- length/height used only without a cooling reference
                battery = {"transmission", 0.95, 0.95, -0.10}, -- cab step, opposite the fuel filter
                -- Lubrication: lateral fraction of the half track (inner wheel centres), not the body.
                chassisLubrication = {"engine", 0.80, 1.00, 0}, -- front axle kingpin
                hitchLubrication = {"transmission", 0, 0, 0.30}, -- rear implement joint; height above rear axle
                loaderLubrication = {"engine", 0.80, 0.50, 0} -- loader bracket mid wheelbase, away from the battery
            },
            POINT_RADIATOR_INSET = 0.10, -- m behind the cooling reference: the grille face, not the hood centre
            POINT_HITCH_SIDE_OFFSET = 0.30, -- m beside the hitch centre, where the lift arm pins are
            POINT_HITCH_FALLBACK_REAR_RADIUS_RATIO = 0.60 -- without a lower-link pivot: behind the rear axle
        },
        HARVESTER_GEOMETRY = {
            DEFAULT_WIDTH = 3.5, DEFAULT_HEIGHT = 4, DEFAULT_LENGTH = 8,
            REAR_SEARCH_LENGTH_RATIO = -0.55, FRONT_SEARCH_LENGTH_RATIO = 0.10,
            ENGINE_LENGTH_RATIO = -0.28,
            SERVICE_SIDE_WIDTH_RATIO = 0.16, -- lower chassis, not the overhanging upper panels
            COOLANT_SIDE_WIDTH_RATIO = 0.18,
            FILTER_SIDE_WIDTH_RATIO = 0.18,
            LOWER_BODY_HALF_WIDTH_MAX = 1.0,
            MIN_POINT_SEPARATION = 0.65,
            BODY_INSET_METERS = 0.25,
            REAR_AXLE_OVERHANG_METERS = 0.35,
            MIN_AXLE_SPAN_METERS = 0.5,
            SERVICE_HEIGHT_RATIO = 0.32, MIN_SERVICE_HEIGHT = 0.9, MAX_SERVICE_HEIGHT = 1.6,
            FILTER_HEIGHT_OFFSET = 0.18,
            FILTER_LONGITUDINAL_OFFSET = 0.35,
            COOLANT_REAR_OFFSET = 0.50,
            TRANSMISSION_AXLE_RATIO = 0.75, -- from rear to front axle, near the traction drive
            HYDRAULIC_AXLE_RATIO = 0.30,
            TRANSMISSION_LENGTH_RATIO = -0.05, -- fallback without usable axle positions
            HYDRAULIC_LENGTH_RATIO = -0.18,
            DRIVE_SIDE_WIDTH_RATIO = 0.16,
            DRIVE_FRONT_SEARCH_LENGTH_RATIO = 0.40,
            MIN_DRIVE_REFERENCE_HEIGHT_RATIO = 0.08,
            REACH_HEIGHT_OFFSET = 0.25,
            -- Manual-inspection points. Heights are capped by SERVICE_POINTS.POINT_MAX_HEIGHT_ABOVE_GROUND.
            POINTS = {
                UPPER_SIDE_WIDTH_RATIO = 0.30, -- engine deck side (intake, radiator, air filter)
                AIR_INTAKE_HEIGHT_RATIO = 0.80, -- rotary screen, high on the engine side
                RADIATOR_BELOW_INTAKE = 0.35, -- m
                AIR_FILTER_HEIGHT_RATIO = 0.55,
                AIR_FILTER_REAR_OFFSET = 0.50, -- m behind the engine reference
                BATTERY_BELOW_SERVICE_HEIGHT = 0.35, -- m under the lower service bank, front edge of the bay
                MIN_BATTERY_HEIGHT = 0.60,
                KINGPIN_TRACK_RATIO = 0.80, -- of the steered axle's half track
                FEEDER_HALF_WIDTH = 0.65, -- m, feeder house pivot beside the feeder
                FEEDER_PIVOT_FRONT_RADIUS_RATIO = 0.50, -- ahead of the front axle, in wheel radii
                FEEDER_PIVOT_HEIGHT_RADIUS_RATIO = 1.00, -- above the front axle, in wheel radii
                FEEDER_FALLBACK_LENGTH_RATIO = 0.40 -- without wheels
            }
        },
        LIGHT_VEHICLE_GEOMETRY = {
            DEFAULT_WIDTH = 1.9, DEFAULT_HEIGHT = 1.8, DEFAULT_LENGTH = 5,
            MIN_WHEELBASE = 0.5,
            ENGINE_REAR_WHEELBASE_RATIO = 0.35,
            ENGINE_AXLE_REAR_RATIO = 0.15,
            FRONT_RADIUS_RATIO = 0.90,
            BODY_FRONT_INSET = 0.20,
            COOLANT_INSET = 0.25,
            MIN_DRAIN_SEPARATION = 0.35,
            FILTER_HALF_TRACK_RATIO = 0.55, FILTER_SIDE_MAX = 0.45,
            OIL_HEIGHT_RADIUS_RATIO = 0.15,
            COOLANT_HEIGHT_RADIUS_RATIO = 0.35,
            FILTER_HEIGHT_RADIUS_RATIO = 0.65,
            FILTER_LONGITUDINAL_OFFSET = 0.15,
            TRANSMISSION_REAR_WHEELBASE_RATIO = 0.65,
            TRANSMISSION_AXLE_REAR_RATIO = 0.35,
            TRANSMISSION_HEIGHT_RADIUS_RATIO = 0.10,
            REACH_HEIGHT_OFFSET = 0.15,
            MIN_REFERENCE_HEIGHT_RATIO = 0.08,
            TRICYCLE_SINGLE_WHEEL_TRACK_RATIO = 0.25,
            TRICYCLE_ENGINE_AXLE_OFFSET = 0.15,
            TRICYCLE_BODY_INSET = 0.10,
            -- Manual-inspection points around the engine bay (rear bay on tricycles).
            POINTS = {
                CORNER_HALF_TRACK_RATIO = 0.80, -- bay corners, of the half track
                BODY_SIDE_INSET = 0.25, -- m inside the body side
                CORNER_INSET = 0.25, -- m from the grille end of the bay
                BATTERY_HEIGHT_RADIUS_RATIO = 1.00, -- above the axle, in wheel radii
                AIR_FILTER_HEIGHT_RADIUS_RATIO = 1.20,
                RADIATOR_HEIGHT_RADIUS_RATIO = 0.90, -- behind the grille
                INTAKE_HEIGHT_RADIUS_RATIO = 1.50,
                INTAKE_SIDE_RATIO = 0.50 -- of the corner offset
            }
        },
        TRUCK_GEOMETRY = {
            DEFAULT_WIDTH = 2.5, DEFAULT_HEIGHT = 3.5, DEFAULT_LENGTH = 8,
            MIN_WHEELBASE = 0.5,
            ENGINE_REAR_METERS = 1.20, ENGINE_FRONT_METERS = 0.80,
            ENGINE_AXLE_REAR_METERS = 0.25,
            BODY_INSET = 0.25, COOLANT_INSET = 0.28,
            MIN_POINT_SEPARATION = 0.50,
            SERVICE_HEIGHT_RADIUS_RATIO = 0.20,
            FILTER_HEIGHT_RADIUS_RATIO = 0.65,
            FILTER_HALF_TRACK_RATIO = 0.65, FILTER_SIDE_MAX = 0.65,
            FILTER_LONGITUDINAL_OFFSET = 0.20,
            TRANSMISSION_AXLE_REAR_METERS = 1.10,
            TRANSMISSION_REAR_METERS = 2.20,
            HYDRAULIC_AXLE_REAR_METERS = 1.90,
            HYDRAULIC_SIDE_HALF_TRACK_RATIO = 0.70,
            REACH_HEIGHT_OFFSET = 0.20,
            MIN_REFERENCE_HEIGHT_RATIO = 0.08,
            -- Manual-inspection points (no radiator / air intake: trucks need no blow-out).
            POINTS = {
                FRAME_TOP_RADIUS_RATIO = 0.40, -- frame edge above the front axle, in wheel radii
                AIR_FILTER_ABOVE_FRAME = 0.60, -- m, behind the cab at the side
                AIR_FILTER_BEHIND_ENGINE = 0.80, -- m behind the engine reference
                KINGPIN_TRACK_RATIO = 0.80, -- of the front axle's half track
                HITCH_SIDE_OFFSET = 0.30, -- m beside the rear coupling
                HITCH_FALLBACK_REAR_RADIUS_RATIO = 0.60 -- without a rear joint: behind the rear axle
            }
        },
        LOADER_GEOMETRY = {
            DEFAULT_WIDTH = 2.2, DEFAULT_HEIGHT = 2.8, DEFAULT_LENGTH = 5,
            BODY_INSET = 0.20,
            HALF_WIDTH_RATIO = 0.22, HALF_WIDTH_MAX = 0.65,
            SERVICE_HEIGHT_RATIO = 0.32, MIN_SERVICE_HEIGHT = 0.55, MAX_SERVICE_HEIGHT = 1.25,
            REAR_AXLE_OVERHANG = 0.55,
            BAY_FRONT_AXLE_OFFSET = 0.90,
            FALLBACK_AXLE_LENGTH_RATIO = -0.20,
            ENGINE_AXLE_REAR_OFFSET = 0.15,
            MIN_POINT_SEPARATION = 0.40,
            FILTER_HEIGHT_OFFSET = 0.18,
            FILTER_LONGITUDINAL_OFFSET = 0.20,
            REACH_HEIGHT_OFFSET = 0.15,
            MIN_REFERENCE_HEIGHT_RATIO = 0.08,
            -- Manual-inspection points, in the engine frame unless noted.
            POINTS = {
                RADIATOR_REAR_INSET = 0.10, -- m ahead of the rear bay limit: the rear grille
                RADIATOR_ABOVE_SERVICE = 0.45, -- m above the drain service height
                HOOD_TOP_HEIGHT_RATIO = 0.62, -- air intake on the rear hood top, of body height
                AIR_FILTER_ABOVE_SERVICE = 0.55,
                BATTERY_REAR_RATIO = 0.50, -- from the rear bay limit towards the engine reference
                BOOM_PIN_TRACK_RATIO = 0.55, -- of the front half track: boom pins beside the front frame
                BOOM_PIN_HEIGHT_RADIUS_RATIO = 1.60, -- above the front axle, in wheel radii
                BOOM_PIN_BEHIND_FRONT_AXLE_RADIUS_RATIO = 1.10,
                SKID_STEER_BOOM_FORWARD = 0.35, -- m ahead of the rear limit: arm pivots high at the rear
                SKID_STEER_BOOM_HEIGHT_RATIO = 0.75,
                JOINT_SIDE_OFFSET = 0.45 -- m beside the articulation pivot axis
            }
        },
        TELEHANDLER_GEOMETRY = {
            DEFAULT_WIDTH = 2.4, DEFAULT_HEIGHT = 2.6, DEFAULT_LENGTH = 5.5,
            MIN_WHEELBASE = 0.50,
            AXLE_INSET = 0.20,
            ENGINE_WHEELBASE_RATIO = 0.45,
            TRANSMISSION_WHEELBASE_RATIO = 0.70,
            HYDRAULIC_WHEELBASE_RATIO = 0.30,
            FALLBACK_REAR_LENGTH_RATIO = -0.25, FALLBACK_FRONT_LENGTH_RATIO = 0.25,
            DEFAULT_ENGINE_SIDE = -1,
            HALF_WIDTH_RATIO = 0.28, HALF_WIDTH_MAX = 0.75,
            BODY_INSET = 0.20,
            SERVICE_HEIGHT_RATIO = 0.30, MIN_SERVICE_HEIGHT = 0.55, MAX_SERVICE_HEIGHT = 1.10,
            MIN_POINT_SEPARATION = 0.45,
            FILTER_HEIGHT_OFFSET = 0.18,
            REACH_HEIGHT_OFFSET = 0.15,
            MIN_REFERENCE_HEIGHT_RATIO = 0.08,
            LAYOUT = "side", EXCLUDE_BOOM = true,
            -- Manual-inspection points (root frame).
            POINTS = {
                RADIATOR_ABOVE_SERVICE = 0.45, -- side grille of the engine bay, above the coolant drain
                HOOD_TOP_HEIGHT_RATIO = 0.60, -- air intake on the engine cover, of body height
                HOOD_TOP_SIDE_RATIO = 0.60, -- of the service half width
                AIR_FILTER_ABOVE_SERVICE = 0.55,
                KINGPIN_TRACK_RATIO = 0.80, -- front axle
                BOOM_HEEL_SIDE = 0.45, -- m from the centre, opposite the engine bay
                BOOM_HEEL_BEHIND_REAR_AXLE = 0.20,
                BOOM_HEEL_HEIGHT_RATIO = 0.75
            }
        },
        MACHINE_GEOMETRY = {
            DEFAULT_WIDTH = 2.8, DEFAULT_HEIGHT = 3.5, DEFAULT_LENGTH = 6,
            HALF_WIDTH_RATIO = 0.22, HALF_WIDTH_MAX = 0.75,
            BODY_INSET = 0.25,
            SERVICE_HEIGHT_RATIO = 0.30, MIN_SERVICE_HEIGHT = 0.55, MAX_SERVICE_HEIGHT = 1.25,
            PLATFORM_SERVICE_HEIGHT = 0.35,
            PLATFORM_REAR_LIMIT = -2.8, PLATFORM_FRONT_LIMIT = 0.60,
            MIN_BAY_LENGTH = 1.8,
            MAX_FRAME_BAY_LENGTH = 4.5,
            FRAME_BAY_LENGTH_RATIO = 0.40,
            TRANSMISSION_POSITION_RATIO = 0.70, HYDRAULIC_POSITION_RATIO = 0.30,
            ENGINE_POSITION_RATIO = 0.35,
            MIN_POINT_SEPARATION = 0.45,
            FILTER_HEIGHT_OFFSET = 0.20, REACH_HEIGHT_OFFSET = 0.15,
            MIN_REFERENCE_HEIGHT_RATIO = 0,
            MAX_SCAN_NODES = 1800,
            LAYOUT = "side", EXCLUDE_BOOM = true,
            -- Manual-inspection points, in the service frame of the drains.
            POINTS = {
                RADIATOR_ABOVE_SERVICE = 0.45, -- m, engine side above the coolant drain
                INTAKE_ABOVE_SERVICE = 0.90, -- m, top of the engine hood
                AIR_FILTER_ABOVE_SERVICE = 0.55,
                KINGPIN_TRACK_RATIO = 0.80, -- of the greased axle's half track
                SLEWING_RING_RADIUS = 0.60, -- m from a platform's turntable centre
                WORK_UNIT_SIDE = 0.50, -- m from the centre, opposite the engine
                WORK_UNIT_ABOVE_SERVICE = 0.60 -- m: boom mount / crane base
            }
        },
        -- Preserve the generic filter placement for non-tractor machines.
        FILTER_FALLBACK = {
            oilFilter = {0.40, 0.37, 0.24},
            fuelFilter = {-0.40, 0.37, 0.16},
            transmissionHydraulicOilFilter = {-0.40, 0.37, -0.15},
            hydraulicOilFilter = {0.40, 0.37, -0.23}
        }
    },

-- ==========================================================
--                           MAIN
-- ==========================================================

    MAIN = {
        UPDATE_DELAY = 250,
        UPDATE_DELAY_TUNING = {min = 100, max = 1000, step = 50},
        -- Zero disables the slow mode; snapshots and effects retain their timers.
        INACTIVE_UPDATE_DELAY = 2000,
        INACTIVE_UPDATE_DELAY_TUNING = {min = 0, max = 10000, step = 1000},
        INACTIVE_AFTER = 30000,
        -- Enter/leave reactivates resting physics: small speed spikes are not activity.
        INACTIVE_SPEED_THRESHOLD = 0.5, -- km/h; engine/work signals still wake immediately.
        META_UPDATE_DELAY = 30000,
        RAIN_FACTOR = 1.1,
        HALL_FACTOR = 1.3,
        SNOW_FACTOR = 1.1
    },

-- ==========================================================
--                          LEASING
-- ==========================================================

    LEASING = {
        WASHING_DEPOSIT_SHARE = 0.30,
        BREAKDOWN_RETURN_SURCHARGE = 0.20,
        CONSUMABLE_RETURN_SURCHARGE = 0.25
    },

-- ==========================================================
--                     SPECIALIZATION
-- ==========================================================

    SPECIALIZATION = {
        PUFF_CULL_DISTANCE = 100, -- metres from the active camera; zero disables distance culling
        PUFF_CULL_HYSTERESIS = 10,
        PUFF_CULL_INTERVAL = 500,
        UPDATE_DELAY = 100,
        ENABLE_WARNING_MESSAGES = true
    },

-- ==========================================================
--                        IMPLEMENT
-- ==========================================================

    IMPLEMENT = {
        MOVING_SPEED_THRESHOLD = 0.5,
        WORK_PROCESSING_WINDOW_MS = 350,
        HYDRAULIC_EVENT_WINDOW_MS = 450,
        DEBUG_DETACHED_RANGE_M = 25,
        DEBUG_DETACHED_MAX_COUNT = 3
    },

-- ==========================================================
--                     VEHICLE STATE
-- ==========================================================

    VEHICLE_STATE = {
        UPDATE_DELAY_ONE = 50,
        UPDATE_DELAY_TWO = 200,
        UPDATE_DELAY_THREE = 500,
        -- Bridge native crop/discharge events between the 200 ms snapshots.
        HARVEST_ACTIVITY_WINDOW_MS = 500,
        HARVEST_THROUGHPUT = {
            WINDOW_MS = 5000,
            MIN_SAMPLE_MS = 750,
            INACTIVITY_MS = 500,
            WARNING_LOSS = 0.05,
            CRITICAL_LOSS = 0.15
        },
        HARVEST_READINGS = {
            AREA_SAMPLE_MS = 1000,
            UNLOADING_SAMPLE_MS = 500,
            WORK_SPEED_WARNING_LOSS = 0.15,
            WORK_SPEED_CRITICAL_LOSS = 0.40,
            UNLOADING_WARNING_LOSS = 0.15,
            UNLOADING_CRITICAL_LOSS = 0.40
        },
        FUEL_READINGS = {
            -- Five minutes of nonzero fuel samples; stopped/zero-usage time is excluded.
            AVERAGE_WINDOW_MS = 300000,
            MIN_WORK_SPEED = 0.5
        },
        -- Clogging sources around the vehicle (500 ms group): DUST (fine particles,
        -- killed by moisture), DEBRIS (chaff, straw, grass, chips; moisture barely
        -- matters) and MUD (wet ground thrown up by the wheels). Index 1.0 is about
        -- ordinary field work; consumed by radiator, air-intake and air-filter clogging.
        --   dust   = (surface dust x speed + work dust) x dryness
        --   debris = work debris x crop x (1 - DEBRIS_WETNESS_INFLUENCE x wetness)
        --   mud    = surface mud x speed x wetness
        CLOGGING_SOURCES = {
            -- Indices ease toward their targets: dust rises quickly, settles slowly.
            RISE_TIME_MS = 4000,
            FALL_TIME_MS = 12000,
            -- Upper cap on target dust / debris / mud (matches the 0..3 debug scale).
            MAX_INDEX = 3.0,
            -- km/h: wheels are sampled and raise dust/mud only above this speed.
            MIN_MOVING_SPEED = 0.5,
            -- km/h at which wheel-raised dust and mud reach x1.
            SPEED_REFERENCE = 20,
            SPEED_FACTOR_MAX = 1.5,
            -- km/h: implements raise dust/debris only while moving.
            WORK_MIN_SPEED = 1.0,
            -- A sprayer/spreader counts as working this long after its last spray.
            SPRAY_ACTIVITY_WINDOW_MS = 1000,
            -- Off-field terrain softness, the native WheelsUtil.getGroundType bands.
            TERRAIN_PAVED_MAX_DEPTH = 0.1,
            TERRAIN_SOFT_MIN_DEPTH = 0.8,
            SURFACES = {
                paved = {DUST = 0.25, MUD = 0.0},
                hardTerrain = {DUST = 0.6, MUD = 1.2},
                softTerrain = {DUST = 0.3, MUD = 1.8},
                grass = {DUST = 0.2, MUD = 0.8},
                fieldCrop = {DUST = 0.4, MUD = 2.0},
                fieldSoil = {DUST = 0.8, MUD = 2.5},
                heap = {DUST = 0.5, MUD = 0.3},
                snow = {DUST = 0.0, MUD = 0.2}
            },
            -- Native FieldGroundType names; unlisted field ground uses the default.
            FIELD_GROUND_TYPES = {
                STUBBLE_TILLAGE = "fieldSoil",
                CULTIVATED = "fieldSoil",
                SEEDBED = "fieldSoil",
                ROLLED_SEEDBED = "fieldSoil",
                PLOWED = "fieldSoil",
                RIDGE = "fieldSoil",
                ROLLER_LINES = "fieldSoil",
                SOWN = "fieldCrop",
                DIRECT_SOWN = "fieldCrop",
                PLANTED = "fieldCrop",
                RIDGE_SOWN = "fieldCrop",
                HARVEST_READY = "fieldCrop",
                HARVEST_READY_OTHER = "fieldCrop",
                GRASS = "grass",
                GRASS_CUT = "grass"
            },
            DEFAULT_FIELD_SURFACE = "fieldCrop",
            -- Dust and debris raised by the work itself; several active
            -- implements give the strongest value of each, not the sum.
            WORK = {
                tillage = {DUST = 1.5, DEBRIS = 0.0},
                rolling = {DUST = 0.8, DEBRIS = 0.0},
                seeding = {DUST = 0.5, DEBRIS = 0.0},
                weeding = {DUST = 0.6, DEBRIS = 0.1},
                spraying = {DUST = 0.1, DEBRIS = 0.0},
                solidFertilizer = {DUST = 1.2, DEBRIS = 0.0},
                lime = {DUST = 2.0, DEBRIS = 0.0},
                manure = {DUST = 0.2, DEBRIS = 0.3},
                mowing = {DUST = 0.2, DEBRIS = 1.5},
                tedding = {DUST = 0.5, DEBRIS = 2.0},
                raking = {DUST = 0.5, DEBRIS = 1.5},
                pickup = {DUST = 0.4, DEBRIS = 1.5},
                mulching = {DUST = 0.6, DEBRIS = 2.5},
                harvest = {DUST = 1.0, DEBRIS = 2.5},
                forestry = {DUST = 0.2, DEBRIS = 1.5}
            },
            -- Implement specialization -> work kind (every match counts).
            -- fieldOnly rules require the implement or tractor to be on a field
            -- so a lowered plow/cultivator on a road does not raise field dust.
            WORK_SPECIALIZATIONS = {
                {spec = "spec_combine", kind = "harvest"},
                {spec = "spec_mulcher", kind = "mulching"},
                {spec = "spec_mower", kind = "mowing"},
                {spec = "spec_tedder", kind = "tedding"},
                {spec = "spec_windrower", kind = "raking"},
                {spec = "spec_baler", kind = "pickup"},
                {spec = "spec_forageWagon", kind = "pickup"},
                {spec = "spec_plow", kind = "tillage", fieldOnly = true},
                {spec = "spec_cultivator", kind = "tillage", fieldOnly = true},
                {spec = "spec_ridgeFormer", kind = "tillage", fieldOnly = true},
                {spec = "spec_stonePicker", kind = "tillage", fieldOnly = true},
                {spec = "spec_roller", kind = "rolling", fieldOnly = true},
                {spec = "spec_sowingMachine", kind = "seeding", fieldOnly = true},
                {spec = "spec_weeder", kind = "weeding", fieldOnly = true},
                {spec = "spec_woodCrusher", kind = "forestry"},
                {spec = "spec_stumpCutter", kind = "forestry"},
                {spec = "spec_woodHarvester", kind = "forestry"}
            },
            -- Sprayer/spreader fill type -> work kind; anything else is "spraying".
            SPRAY_FILL_TYPES = {
                LIME = "lime",
                FERTILIZER = "solidFertilizer",
                MANURE = "manure"
            },
            -- Harvested crop scales the harvest work values.
            CROPS = {
                grain = {DUST = 1.0, DEBRIS = 1.0},
                maize = {DUST = 0.6, DEBRIS = 0.6},
                oilseed = {DUST = 0.8, DEBRIS = 0.8},
                root = {DUST = 1.0, DEBRIS = 0.12},
                forage = {DUST = 0.4, DEBRIS = 0.8},
                cotton = {DUST = 0.8, DEBRIS = 1.2},
                sugarcane = {DUST = 0.6, DEBRIS = 0.8},
                vegetable = {DUST = 0.5, DEBRIS = 0.5},
                orchard = {DUST = 0.3, DEBRIS = 0.4}
            },
            FRUIT_CLASSES = {
                WHEAT = "grain", BARLEY = "grain", OAT = "grain", RYE = "grain",
                SORGHUM = "grain", RICE = "grain", RICELONGGRAIN = "grain", CANOLA = "grain",
                MAIZE = "maize",
                SUNFLOWER = "oilseed", SOYBEAN = "oilseed",
                POTATO = "root", SUGARBEET = "root", CARROT = "root", PARSNIP = "root",
                BEETROOT = "root", REDBEET = "root", ONION = "root",
                GRASS = "forage", MEADOW = "forage", OILSEEDRADISH = "forage", ALFALFA = "forage", CLOVER = "forage",
                COTTON = "cotton",
                SUGARCANE = "sugarcane",
                GREENBEAN = "vegetable", PEA = "vegetable", SPINACH = "vegetable",
                GRAPE = "orchard", OLIVE = "orchard"
            },
            DEFAULT_CROP = "grain",
            WEATHER = {
                -- Dust: (1 - wetness)^exponent.
                DUST_WETNESS_EXPONENT = 2,
                -- Falling rain (above freezing) binds the dust.
                RAIN_MIN_SCALE = 0.1,
                RAIN_DUST_FACTOR = 0.2,
                -- Long dry spells raise dust up to the maximum (native time since rain).
                DROUGHT_FULL_HOURS = 120,
                DROUGHT_MAX_FACTOR = 1.5,
                -- Heat raises dust linearly between the temperatures [C].
                HEAT_START = 25,
                HEAT_FULL = 35,
                HEAT_MAX_FACTOR = 1.2,
                DEBRIS_WETNESS_INFLUENCE = 0.3,
                MUD_WETNESS_EXPONENT = 1.0
            }
        },
        -- Track belt speed in m/s; ignores resting physics jitter.
        CRAWLER_MOVEMENT_SPEED_LIMIT = 0.01,
        -- Confirmed actuator/animation motion between attachment snapshots.
        -- Joint alpha progress counts only together with a lowering/height
        -- command inside EVENT_WINDOW_MS; ground following and damping do not.
        HYDRAULIC_TOOL_MOTION = {
            JOINT_ALPHA_EPSILON = 0.0001,
            ANIMATION_EPSILON = 0.0001,
            EVENT_WINDOW_MS = 1000
        },
        -- Safety net for passive sources not covered above: a single stroke
        -- confirmed continuously for longer than this while the machine drives
        -- is treated as passive until it stops once, and logged once per name.
        -- 0 disables the guard.
        HYDRAULIC_STROKE_GUARD = {
            MAX_CONTINUOUS_STROKE_MS = 30000,
            MIN_SPEED_KMH = 3.0
        },
        RELEASED_THROTTLE_COMPENSATION = {
            ENABLED = true,
            -- Fade the correction out over the first 5% of accelerator travel.
            MAX_PEDAL = 0.05,
            SMOOTHING_TIME_MS = 300.0
        },
        ROOF_RAYCAST_INTERVAL = 5000,
        ROOF_RAYCAST_DISTANCE = 40,
        ROOF_RAYCAST_START_OFFSET = 1,
        ROOF_STATIONARY_SPEED_LIMIT = 0.5
    },

-- ==========================================================
--                 VEHICLE INITIALIZATION
-- ==========================================================

    VEHICLE_INITIALIZATION = {
        -- History is generated once on the server. Actual hours are never
        -- rescaled here; these shares follow the configured component life.
        YOUNG_LIFESPAN_SHARE = 0.02,
        FULL_HISTORY_LIFESPAN_SHARE = 0.15,
        COMPONENT_RANDOM_AMPLITUDE = 0.15,
        SYSTEM_RANDOM_AMPLITUDE = 0.10,
        REPLACEMENT_WEAR_START = 0.35,
        REPLACEMENT_AGE_SHARE = {0.01, 0.25},
        EXPENSIVE_REPLACEMENT_PENALTY = 8,
        MAX_INITIAL_DEFECTS = 1,
        DEFECT_MAX_AGE_SHARE = 0.05,
        DAMAGE_SERVICE_PHASE_WEIGHT = 0.25,
        SERVICE_GROUP_RANDOM_AMPLITUDE = 0.25,
        GROUP_INTERVALS = {engine = 1, transmission = 2, hydraulics = 3, coolant = 3, air = 1, fuel = 2, battery = 6},
        MIN_CONSUMABLE_CONDITION = 0.30,
        MIN_BATTERY_HEALTH = 0.60,
        MIN_FLUID_LEVEL = 0.83,
        FLUID_LOSS_PER_SERVICE = 0.10,
        GREASE_DEPLETION_PER_SERVICE = 0.65,
        CHAIN_OIL_DEPLETION_PER_SERVICE = 0.65,
        GREASE_MIX_CHANCE = 0.15,
        GREASE_PREVIOUS_SHARE = {0.05, 0.25},
        MAX_DEPOSITS = 0.40,
        MAX_EXTERNAL_CLOGGING = 0.30,
        BATTERY_SOC = {0.85, 1.00},
        FAILURE_MIN_LIFESPAN_SHARE = 0.35,
        FAILURE_RESOURCE_MAX = 0.55,
        FAILURE_PROGRESS = {0.10, 0.50},
        MAX_INITIAL_FAILURES = 3,
        -- Developing auxiliary faults only: no seized engine or failed
        -- transmission on a player's first load, and none on mission vehicles.
        FAILURE_COMPONENTS = {"coolingFanDrive", "alternator", "radiator", "threePointHitch", "workEquipmentPinsBushings"},
        PATTERNS = {
            {id = "normal", weight = 70, WEAR = {0.90, 1.10}, SERVICE_PHASE = {0.15, 0.95},
                REPLACEMENT_RATE = 0.45, NEGLECT = 0.10, DEFECT_MULTIPLIER = 0.25, FAILURE_CHANCE = 0.05,
                CONSUMABLE_TIERS = {ORIGINAL = 0.85, LIZARD = 0.10, PREMIUM = 0.05},
                PART_TIERS = {OEM = 0.90, AFTERMARKET = 0.08, PREMIUM = 0.02, USED = 0},
                RECOMMENDED_GREASE_CHANCE = 0.95},
            {id = "careful", weight = 10, WEAR = {0.70, 0.90}, SERVICE_PHASE = {0.05, 0.65},
                REPLACEMENT_RATE = 0.75, NEGLECT = 0.02, DEFECT_MULTIPLIER = 0.10, FAILURE_CHANCE = 0.01,
                CONSUMABLE_TIERS = {ORIGINAL = 0.35, LIZARD = 0, PREMIUM = 0.65},
                PART_TIERS = {OEM = 0.60, AFTERMARKET = 0.02, PREMIUM = 0.38, USED = 0},
                RECOMMENDED_GREASE_CHANCE = 1.00},
            {id = "economical", weight = 10, WEAR = {0.95, 1.20}, SERVICE_PHASE = {0.35, 1.25},
                REPLACEMENT_RATE = 0.50, NEGLECT = 0.25, DEFECT_MULTIPLIER = 1.00, FAILURE_CHANCE = 0.08,
                CONSUMABLE_TIERS = {ORIGINAL = 0.35, LIZARD = 0.65, PREMIUM = 0},
                PART_TIERS = {OEM = 0.25, AFTERMARKET = 0.60, PREMIUM = 0, USED = 0.15},
                RECOMMENDED_GREASE_CHANCE = 0.55},
            {id = "neglected", weight = 10, WEAR = {1.25, 1.65}, SERVICE_PHASE = {0.80, 1.75},
                REPLACEMENT_RATE = 0.25, NEGLECT = 0.85, DEFECT_MULTIPLIER = 1.20, FAILURE_CHANCE = 0.25,
                CONSUMABLE_TIERS = {ORIGINAL = 0.15, LIZARD = 0.85, PREMIUM = 0},
                PART_TIERS = {OEM = 0.10, AFTERMARKET = 0.55, PREMIUM = 0, USED = 0.35},
                RECOMMENDED_GREASE_CHANCE = 0.25}
        }
    },

-- ==========================================================
--                        COMPONENTS
-- ==========================================================

    COMPONENTS = {
        IMPLEMENT_FRAME = {
            NOMINAL_LIFE = 3.0,
            STRESS_MULTIPLIER = 8.0,
            PASSIVE_WEAR = 0.02,
            WEAR_FACTORS = {
                implementTurnInSoil = 0.90,
                implementVibration = 0.06,
                implementWorkOverspeed = 0.15,
                implementJointGreaseDeficit = 0.60,
                implementLooseFasteners = 6.0
            },
            EVENT_WEAR_FACTORS = {
                implementStoneImpact = { resourceLoss = 0.00015, stress = 0.0030 },
                implementEntryShock = { resourceLoss = 0.00010, stress = 0.0012 }
            },
            DEFORMATION_START_PROGRESS = 0.80,
            DEFORMATION_MAX_STRIP = 0.18,
            CRACK_MAX_SPEED_REDUCTION = 0.60,
            -- Preserve the existing crack progression after retuning frame wear.
            CRACK_ACCELERATION_FACTORS = {
                implementTurnInSoil = 4.0,
                implementVibration = 2.6,
                implementWorkOverspeed = 2.0,
                implementHardSurfaceDrag = 2.2,
                implementFrozenSoil = 1.4,
                implementJointGreaseDeficit = 1.2,
                implementLooseFasteners = 6.0
            },
            -- Fast driving tears an existing crack open. The value counts in
            -- hours of ordinary field work per hour at full transport speed.
            CRACK_TRANSPORT_FACTORS = {
                implementTransportSpeed = 20.0
            }
        },
        COLLISION = {
            RESOURCE_BUDGET = 0.45,
            MAX_FAULT_CHANCE = 0.90,
            MAX_FAULT_PROGRESS = 0.60,
            ZONES = {
                FRONT = {frontDriveAxle = 1, steeringMechanism = 1, radiator = 0.5, coolingFanDrive = 0.5},
                REAR = {threePointHitch = 1, hitchLiftCylinders = 0.35, ptoClutch = 0.25},
                SIDE = {brakeMechanisms = 1, steeringMechanism = 1, frontDriveAxle = 0.5,
                    workEquipmentHydraulicCylinders = 0.35}
            }
        },

        -- Garage valuation; the game's dealer-delivery multiplier is applied
        -- by the sale flow, not here. Installed materials retain only a share
        -- of their list price, so replacing a part does not refund its labor.
        APPRAISAL = {
            NEW_VEHICLE_RATIO = 0.80,
            MINIMUM_RATIO = 0.03,
            MAXIMUM_RATIO = 0.95,
            MATERIAL_RECOVERY_RATIO = 0.70,
            -- Fault discounts reward self-service labor. A required OEM
            -- replacement also compensates its unrecovered purchase share.
            REPAIR_LABOR_RATIO = 1.50,
            REPLACEMENT_MATERIAL_RATIO = 0.30,
            PAINT_REPAIR_RATIO = 0.70
        },
        -- Direct component lifetime in operating hours for nominalLife = 1.
        -- DEFAULT_* is the fixed balance reference; VEHICLE_* is the player setting.
        DEFAULT_VEHICLE_LIFESPAN = 100,
        VEHICLE_LIFESPAN = 100,
        PASSIVE_WEAR_ENABLED = true,
        MOWER_SKIPS_ENABLED = true,
        MOWER = {
            -- Width is relative to the affected mowing unit, not the whole machine.
            STRIP_THRESHOLD = 0.25, STRIP_WIDTH_MIN = 0.12, STRIP_WIDTH_MAX = 0.25,
            SKIP_PERIOD_MAX_MS = 18000, SKIP_PERIOD_MIN_MS = 3400,
            SKIP_DURATION_MIN_MS = 850, SKIP_DURATION_MAX_MS = 2400,
            MERGER_CONTINUOUS_THRESHOLD = 0.75,
            FULL_LOAD_LITERS_PER_SQM = 4.37, -- mature grass at nominal width and speed
            -- Joint grease demand with the drive running. Folding is independent.
            JOINT_GREASE_VIBRATION = 0.10, JOINT_GREASE_MOVING = 0.85,
            JOINT_GREASE_LOAD = 0.30, JOINT_GREASE_FOLD = 0.35,
            -- TODO: Revisit the mowing units' share once the frame is priced separately.
            SELF_PROPELLED_PRICE_FACTOR = 0.80,
            SUSPENSION_LIFE = 0.75, CONDITIONER_LIFE = 0.40, MERGER_LIFE = 0.44
        },
        HEADER_SKIPS_ENABLED = true,
        HEADER = {
            DRIVE_LIFE = 0.52, KNIFE_LIFE = 0.22, CORN_LIFE = 0.32,
            DISCS_LIFE = 0.30, BAR_LIFE = 0.36, SAWS_LIFE = 0.29,
            PICKUP_LIFE = 0.31, FEED_LIFE = 0.40,
            PASSIVE_WEAR = 0.025, STRESS_MULTIPLIER = 9.0,
            STRIP_THRESHOLD = 0.25, STRIP_WIDTH_MIN = 0.055, STRIP_WIDTH_MAX = 0.32,
            SKIP_PERIOD_MAX_MS = 18000, SKIP_PERIOD_MIN_MS = 3400,
            SKIP_DURATION_MIN_MS = 850, SKIP_DURATION_MAX_MS = 2400,
            DRIVE_LEAK_MIN_LPS = 0.0002, DRIVE_LEAK_MAX_LPS = 0.0015
        },
        -- Safety clamp for COMPONENT_WEAR_RATE_MODIFIER: 1.0 keeps the factory
        -- wear rate, lower values slow a component down and higher values speed
        -- it up. Several sources multiply before the clamp is applied.
        COMPONENT_WEAR_RATE_FACTOR_MIN = 0.05,
        COMPONENT_WEAR_RATE_FACTOR_MAX = 10.0,
        -- Idle requires a running engine, near-zero speed and load strictly below the threshold.
        ENGINE_IDLE_LOAD_THRESHOLD = 0.30,
        ENGINE_IDLE_SPEED_THRESHOLD = 0.01,
        -- Applies only to stress generated by wear factors, not active failures.
        SYSTEM_STRESS_GLOBAL_MULTIPLIER = 1.0,
        -- Loss per interval at 80% load with warm Original oil, as a fraction
        -- of capacity. The reference keeps wear and faults in the same units.
        MOTOR_OIL_WEAR_EFFECT = {
            START_PROGRESS = 0.0,
            REFERENCE_LOSS = 0.085625,
            -- {part wear, total loss when all three parts have this wear}
            CURVE = {
                {0.00, 0.02}, {0.25, 0.04}, {0.45, 0.08},
                {0.50, 0.11}, {0.60, 0.17}, {0.70, 0.26},
                {0.80, 0.34}, {0.90, 0.40}, {1.00, 0.47}
            },
            -- Relative shares of the increase. A missing turbo adds nothing.
            CYLINDER_PISTON_CRANKTRAIN = 1.70,
            CYLINDER_HEAD_VALVE_TRAIN = 0.80,
            TURBOCHARGER = 0.80
        },
        CYLINDER_PISTON_CRANKTRAIN = {
            EXHAUST_WEAR_EFFECT = {
                START_PROGRESS = 0.60,
                INTENSITY = { min = 0.05, max = 0.45 },
                COLOR = { min = 0.35, max = 0.7 },
                LIFESPAN = { min = 1.0, max = 1.6 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            }
        },
        CYLINDER_HEAD_VALVE_TRAIN = {
            EXHAUST_WEAR_EFFECT = {
                START_PROGRESS = 0.60,
                INTENSITY = { min = 0.05, max = 0.35 },
                COLOR = { min = 0.3, max = 0.6 },
                LIFESPAN = { min = 1.0, max = 1.4 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            }
        },
        INJECTOR_SET = {
            EXHAUST_WEAR_EFFECT = {
                START_PROGRESS = 0.70,
                INTENSITY = { min = 0.05, max = 0.45 },
                COLOR = { min = 0.45, max = 0.75 },
                LIFESPAN = { min = 1.0, max = 1.6 },
                LOAD = { min = 0.75, max = 1.0 },
                PROFILE = 1
            }
        },
        -- FS25 exposes no engine aspiration data, so the turbocharger component is
        -- installed only where a turbo diesel is the norm and the engine is powerful
        -- enough to exclude small and old naturally aspirated machines. A vehicle
        -- XML declaration overrides the rule:
        -- <advancedDamageSystem><turbocharger value="true|false"/></advancedDamageSystem>
        TURBOCHARGER = {
            ENABLED = true,
            -- Safe default: wheeled and reverse-driving tractors only.
            -- Add combineDrivable, teleHandler or selfPropelledSprayer to widen it.
            VEHICLE_TYPES = { tractor = true, tractorReverseDriving = true },
            -- Vehicles below this peak engine power are treated as naturally aspirated.
            MIN_ENGINE_POWER_HP = 90,
            OIL_EXHAUST_WEAR_EFFECT = {
                START_PROGRESS = 0.60,
                INTENSITY = { min = 0.05, max = 0.4 },
                COLOR = { min = 0.3, max = 0.65 },
                LIFESPAN = { min = 1.0, max = 1.5 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            },
            BOOST_EXHAUST_WEAR_EFFECT = {
                START_PROGRESS = 0.70,
                INTENSITY = { min = 0.05, max = 0.5 },
                COLOR = { min = 0.45, max = 0.7 },
                LIFESPAN = { min = 1.0, max = 1.6 },
                LOAD = { min = 0.75, max = 1.0 },
                PROFILE = 1
            }
        },
        -- Only self-propelled machines carrying their own boom. Vanilla also
        -- uses teleHandler for mast forklifts, so shared types require exact
        -- shop categories. Mounting brackets and trailer cranes do not qualify.
        WORK_EQUIPMENT = {
            VEHICLE_TYPES = {
                forestryExcavator = true,
                forestryExcavatorGrapple = true,
                forestryExcavatorHarvester = true,
                forestryExcavatorHarvesterGrapple = true,
                selfPropelledFellerBuncher = true,
                woodHarvester = true,
                forwarder = true,
                tractorForestry = true,
                woodTruck = true
            },
            VEHICLE_TYPE_CATEGORIES = {
                tractor = { "frontLoaderVehicles", "wheelLoaderVehicles", "teleLoaderVehicles" },
                tractorReverseDriving = { "wheelLoaderVehicles" },
                teleHandler = { "frontLoaderVehicles", "teleLoaderVehicles", "skidSteerVehicles" }
            },
            HYDRAULIC_CYLINDERS = {
                NOMINAL_LIFE = 0.80,
                IDLE_WEAR = 0.10,
                PASSIVE_WEAR = 0.03,
                STRESS_MULTIPLIER = 9.60,
                WEAR_FACTORS = {
                    hydraulicLubricationDeficit = 3.0,
                    coldHydraulicOil = 21.0,
                    heavyLift = 1.0,
                    hydraulicShock = 10.0,
                    hydraulicOverheat = 20.0
                },
                DIAGNOSTIC_DIFFICULTY = 0.45,
                REPAIR_HOURS = 2.0,
                REPLACEMENT_HOURS = 1.5,
                PRICE_RATIO = 0.020,
                EQUIPMENT_LEVEL = 1,
                -- LEAKAGE: oil passing the pistons at relief pressure (share of the
                -- boom flow, read by the hydraulic simulation; 1 = the boom cannot lift).
                WEAR_EFFECTS = {
                    LEAKAGE = { START_PROGRESS = 0.60, MIN_VALUE = 0.00, MAX_VALUE = 0.25 },
                    HOLD_DRIFT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = 0.20 },
                    OIL_CONSUMPTION = { START_PROGRESS = 0.60, MIN_VALUE = 1.00, MAX_VALUE = 5.00 }
                },
                FAILURE_EFFECTS = {
                    LEAKAGE = { START_PROGRESS = 0.00, MIN_VALUE = 0.35, MAX_VALUE = 0.85 },
                    OIL_CONSUMPTION = { START_PROGRESS = 0.20, MIN_VALUE = 5.00, MAX_VALUE = 30.00 },
                    HOLD_DRIFT = { START_PROGRESS = 0.25, MIN_VALUE = 0.15, MAX_VALUE = 0.85 },
                    INSPECTION_PROGRESS = 0.25,
                    TERMINAL_PROGRESS = 1.00
                }
            },
            PINS_BUSHINGS = {
                NOMINAL_LIFE = 0.90,
                IDLE_WEAR = 0.05,
                PASSIVE_WEAR = 0.02,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = {
                    loaderLubricationDeficit = 5.0,
                    vibration = 12.0
                },
                DIAGNOSTIC_DIFFICULTY = 0.25,
                REPAIR_HOURS = 2.5,
                REPLACEMENT_HOURS = 2.0,
                PRICE_RATIO = 0.012,
                EQUIPMENT_LEVEL = 2,
                WEAR_EFFECTS = {
                    BACKLASH = { START_PROGRESS = 0.70, MIN_VALUE = 0, MAX_VALUE = 150 }
                },
                FAILURE_EFFECTS = {
                    BACKLASH = { START_PROGRESS = 0.00, MIN_VALUE = 150, MAX_VALUE = 500 },
                    STICKING = { START_PROGRESS = 0.25, MIN_VALUE = 0.10, MAX_VALUE = 1.00 },
                    INSPECTION_PROGRESS = 0.25,
                    TERMINAL_PROGRESS = 1.00
                }
            }
        },
        -- Harvesting units. Engagement is ACTIVE even without crop;
        -- engine-running IDLE is slightly above outdoor, factor-free PASSIVE.
        HARVEST = {
            DRIVE = {
                NOMINAL_LIFE = 0.70, IDLE_WEAR = 0.12, PASSIVE_WEAR = 0.10,
                STRESS_MULTIPLIER = 9.60,
                WEAR_FACTORS = { wetCrop = 0.30, harvestDriveLubricationDeficit = 6.0, vibration = 4.0 },
                PRICE_RATIO = 0.010, REPAIR_HOURS = 1.5, REPLACEMENT_HOURS = 1.0,
                DIAGNOSTIC_DIFFICULTY = 0.25, EQUIPMENT_LEVEL = 1, QUICK_FIX_ALLOWED = true,
                WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.15 },
                FAILURE_EFFECT = { MIN_VALUE = -0.10, MAX_VALUE = -0.50 },
                -- Dedicated drive lamp only. Generic harvest warnings keep their own rules.
                LAMP_PROGRESS = 0.75
            },
            THRESHING = {
                NOMINAL_LIFE = 1.10, IDLE_WEAR = 0.07, PASSIVE_WEAR = 0.05,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = { wetCrop = 0.50, harvestProcessingLubricationDeficit = 8.0, vibration = 6.0 },
                PRICE_RATIO = 0.040, REPAIR_HOURS = 4.0, REPLACEMENT_HOURS = 3.0,
                DIAGNOSTIC_DIFFICULTY = 0.45, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.12 },
                FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.28 },
                MAX_YIELD_LOSS = 0.40,
                -- Also the shared working-unit lamp thresholds on classic harvesters.
                WARNING_PROGRESS = 0.25, CRITICAL_PROGRESS = 0.75
            },
            UNLOADING = {
                NOMINAL_LIFE = 1.00, IDLE_WEAR = 0.07, PASSIVE_WEAR = 0.05,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = { harvestUnloadingLubricationDeficit = 6.0, vibration = 3.0 },
                PRICE_RATIO = 0.015, REPAIR_HOURS = 2.5, REPLACEMENT_HOURS = 2.0,
                DIAGNOSTIC_DIFFICULTY = 0.30, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = true,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                FAILURE_EFFECT = { MIN_VALUE = -0.20, MAX_VALUE = -0.80 },
                INSPECTION_PROGRESS = 0.50
            },
            FORAGE_CHOPPING = {
                NOMINAL_LIFE = 0.80, IDLE_WEAR = 0.10, PASSIVE_WEAR = 0.08,
                STRESS_MULTIPLIER = 11.20,
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 8.0, vibration = 8.0 },
                PRICE_RATIO = 0.035, REPAIR_HOURS = 3.5, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                FAILURE_EFFECT = { MIN_VALUE = -0.15, MAX_VALUE = -0.65 },
                INSPECTION_PROGRESS = 0.35
            },
            FORAGE_DISCHARGE = {
                NOMINAL_LIFE = 1.00, IDLE_WEAR = 0.08, PASSIVE_WEAR = 0.06,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = { harvestUnloadingLubricationDeficit = 6.0, vibration = 5.0 },
                PRICE_RATIO = 0.020, REPAIR_HOURS = 2.5, REPLACEMENT_HOURS = 2.0,
                DIAGNOSTIC_DIFFICULTY = 0.30, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.20 },
                FAILURE_EFFECT = { MIN_VALUE = -0.10, MAX_VALUE = -0.60 },
                INSPECTION_PROGRESS = 0.65
            },
            ROOT_CROP = {
                NOMINAL_LIFE = 0.90, IDLE_WEAR = 0.10, PASSIVE_WEAR = 0.08,
                STRESS_MULTIPLIER = 9.60,
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 8.0, vibration = 7.0 },
                PRICE_RATIO = 0.030, REPAIR_HOURS = 3.0, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.30, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.20 },
                FAILURE_EFFECT = { MIN_VALUE = -0.15, MAX_VALUE = -0.55 },
                YIELD_WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.10 },
                YIELD_FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.20 },
                MAX_YIELD_LOSS = 0.30, INSPECTION_PROGRESS = 0.50
            },
            VEGETABLE = {
                NOMINAL_LIFE = 0.85, IDLE_WEAR = 0.10, PASSIVE_WEAR = 0.08,
                STRESS_MULTIPLIER = 9.60,
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 8.0, vibration = 6.0 },
                PRICE_RATIO = 0.035, REPAIR_HOURS = 3.5, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.20 },
                FAILURE_EFFECT = { MIN_VALUE = -0.15, MAX_VALUE = -0.60 },
                YIELD_WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.10 },
                YIELD_FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.25 },
                MAX_YIELD_LOSS = 0.35
            },
            SUGARCANE = {
                NOMINAL_LIFE = 0.75, IDLE_WEAR = 0.12, PASSIVE_WEAR = 0.10,
                STRESS_MULTIPLIER = 11.20,
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 8.0, vibration = 8.0 },
                PRICE_RATIO = 0.035, REPAIR_HOURS = 3.5, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                FAILURE_EFFECT = { MIN_VALUE = -0.15, MAX_VALUE = -0.65 },
                -- Only a modded finite hopper receives this output loss.
                YIELD_WEAR_EFFECT = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = -0.10 },
                YIELD_FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.20 },
                MAX_YIELD_LOSS = 0.30, INSPECTION_PROGRESS = 0.35
            },
            VINE_SHAKING = {
                NOMINAL_LIFE = 1.00, IDLE_WEAR = 0.10, PASSIVE_WEAR = 0.08,
                STRESS_MULTIPLIER = 11.20,
                -- Grease protects joints and mounts, not the flexible rods themselves.
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 8.0, vibration = 6.0 },
                PRICE_RATIO = 0.030, REPAIR_HOURS = 3.0, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.15 },
                FAILURE_EFFECT = { MIN_VALUE = -0.10, MAX_VALUE = -0.45 },
                YIELD_WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.10 },
                YIELD_FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.25 },
                MAX_YIELD_LOSS = 0.35, INSPECTION_PROGRESS = 0.40,
                STOPPAGE_WARNING_PROGRESS = 1.00
            },
            HOPPER_TIPPER = {
                NOMINAL_LIFE = 1.20, IDLE_WEAR = 0.08, PASSIVE_WEAR = 0.06,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = { harvestUnloadingLubricationDeficit = 6.0, hydraulicLubricationDeficit = 3.0, vibration = 4.0 },
                PRICE_RATIO = 0.020, REPAIR_HOURS = 2.0, REPLACEMENT_HOURS = 1.5,
                DIAGNOSTIC_DIFFICULTY = 0.25, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = true,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                FAILURE_EFFECT = { MIN_VALUE = -0.20, MAX_VALUE = -0.75 }
            },
            COTTON_PICKING = {
                NOMINAL_LIFE = 0.90, IDLE_WEAR = 0.10, PASSIVE_WEAR = 0.08,
                STRESS_MULTIPLIER = 11.20,
                WEAR_FACTORS = { harvestProcessingLubricationDeficit = 10.0, vibration = 6.0 },
                PRICE_RATIO = 0.040, REPAIR_HOURS = 4.0, REPLACEMENT_HOURS = 3.0,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.20 },
                FAILURE_EFFECT = { MIN_VALUE = -0.15, MAX_VALUE = -0.55 },
                YIELD_WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.10 },
                YIELD_FAILURE_EFFECT = { MIN_VALUE = -0.05, MAX_VALUE = -0.25 },
                MAX_YIELD_LOSS = 0.35, INSPECTION_PROGRESS = 0.40
            },
            COTTON_MODULE = {
                NOMINAL_LIFE = 1.10, IDLE_WEAR = 0.09, PASSIVE_WEAR = 0.07,
                STRESS_MULTIPLIER = 9.60,
                WEAR_FACTORS = { harvestUnloadingLubricationDeficit = 8.0, hydraulicLubricationDeficit = 3.0, vibration = 4.0 },
                PRICE_RATIO = 0.030, REPAIR_HOURS = 3.0, REPLACEMENT_HOURS = 2.5,
                DIAGNOSTIC_DIFFICULTY = 0.35, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = false,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.15 },
                FAILURE_EFFECT = { MIN_VALUE = -0.10, MAX_VALUE = -0.40 },
                UNLOADING_WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                UNLOADING_FAILURE_EFFECT = { MIN_VALUE = -0.20, MAX_VALUE = -0.75 },
                FEED_WARNING_PROGRESS = 0.75
            },
            CONVEYOR = {
                NOMINAL_LIFE = 1.00, IDLE_WEAR = 0.09, PASSIVE_WEAR = 0.07,
                STRESS_MULTIPLIER = 8.00,
                WEAR_FACTORS = { harvestUnloadingLubricationDeficit = 6.0, vibration = 5.0 },
                PRICE_RATIO = 0.020, REPAIR_HOURS = 2.5, REPLACEMENT_HOURS = 2.0,
                DIAGNOSTIC_DIFFICULTY = 0.25, EQUIPMENT_LEVEL = 2, QUICK_FIX_ALLOWED = true,
                WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.25 },
                FAILURE_EFFECT = { MIN_VALUE = -0.20, MAX_VALUE = -0.80 },
                -- Direct discharge is limited at crop intake, preserving the native buffer.
                DIRECT_WEAR_EFFECT = { START_PROGRESS = 0.65, MIN_VALUE = 0.00, MAX_VALUE = -0.20 },
                DIRECT_FAILURE_EFFECT = { MIN_VALUE = -0.10, MAX_VALUE = -0.60 },
                INSPECTION_PROGRESS = 0.60
            },
            -- Presentation belongs to active faults: threshing warnings follow fault
            -- progress; visual clues also require routine inspection access.
            TERMINAL_PROGRESS = 1.00
        },
        TRACK_TENSIONER = {
            NOMINAL_LIFE = 1.00,
            IDLE_WEAR = 0.05,
            PASSIVE_WEAR = 0.03,
            STRESS_MULTIPLIER = 8.00,
            WEAR_FACTORS = { vibration = 20.0, wheelSlip = 6.0 },
            DIAGNOSTIC_DIFFICULTY = 0.25,
            REPAIR_HOURS = 2.5,
            REPLACEMENT_HOURS = 2.0,
            PRICE_RATIO = 0.015,
            EQUIPMENT_LEVEL = 2,
            WEAR_EFFECTS = {
                DRAG = { START_PROGRESS = 0.70, MIN_VALUE = 0.00, MAX_VALUE = 0.10 }
            },
            FAILURE_EFFECTS = {
                DRAG = { START_PROGRESS = 0.00, MIN_VALUE = 0.15, MAX_VALUE = 0.65 },
                GRIND_NOISE = { START_PROGRESS = 0.25, MIN_VALUE = 0.20, MAX_VALUE = 1.20 },
                INSPECTION_PROGRESS = 0.25,
                TERMINAL_PROGRESS = 1.00
            }
        },
        -- An active failure escalates from 0% to 100% in
        -- VEHICLE_LIFESPAN / BREAKDOWN_PROGRESSION_DIVISOR operating hours
        -- before reliability and factor multipliers.
        -- With the default 100-hour lifespan this is 5 hours.
        BREAKDOWN_PROGRESSION_DIVISOR = 20,
        RESOURCE_EFFECTIVE_FLOOR = 0.10,
        -- Initialized components start from at least this resource; the base
        -- is raised to the floor before the +/-20% roll, so the spread is
        -- 0.24-0.36. It must stay above COMPONENT_STATUS_REPLACEMENT_RESOURCE
        -- so a vehicle cannot spawn already marked for replacement.
        MIN_INITIAL_RESOURCE = 0.30,
        -- Base wear stays close across tiers; load stress is the main
        -- quality difference. Cheap parts save money on light work,
        -- while Premium trades a higher price for fewer load failures.
        PART_TIERS = {
            USED = {
                -- Low price compensates for unknown remaining life and stress.
                -- Chance that a newly installed part of this tier is defective.
                DEFECT_CHANCE = 0.06,
                PRICE_MULTIPLIER = 0.35,
                WEAR_RATE_MULTIPLIER = 1.00,
                STRESS_MULTIPLIER = 1.30,
                MIN_INITIAL_RESOURCE = 0.50,
                MAX_INITIAL_RESOURCE = 0.90,
                MIN_INITIAL_STRESS = 0.00,
                MAX_INITIAL_STRESS = 0.50,
            },
            AFTERMARKET = {
                -- Chance that a newly installed part of this tier is defective.
                DEFECT_CHANCE = 0.05,
                PRICE_MULTIPLIER = 0.55,
                WEAR_RATE_MULTIPLIER = 1.05,
                STRESS_MULTIPLIER = 2.00,
            },
            OEM = {
                -- Chance that a newly installed part of this tier is defective.
                DEFECT_CHANCE = 0.02,
                PRICE_MULTIPLIER = 1.00,
                WEAR_RATE_MULTIPLIER = 1.00,
                STRESS_MULTIPLIER = 1.00,
            },
            PREMIUM = {
                -- Chance that a newly installed part of this tier is defective.
                DEFECT_CHANCE = 0.005,
                PRICE_MULTIPLIER = 1.60,
                WEAR_RATE_MULTIPLIER = 0.90,
                STRESS_MULTIPLIER = 0.40,
            },
        },
        -- A defective part wears and accumulates stress this many times
        -- faster than a sound part of the same tier; the factors multiply the
        -- part tier factors. Early failure remains visible without making
        -- the installed part nearly unusable at once.
        DEFECT = {
            WEAR_RATE_MULTIPLIER = 4.0,
            STRESS_MULTIPLIER = 4.0
        },
        -- Event-wear reference for the starter. With nominalLife = 0.75 this gives
        -- about 300 ordinary starts at the default 100-hour vehicle lifespan.
        STARTER_CYCLES_AT_DEFAULT_LIFESPAN = 400,
        STARTER_ESTIMATED_CYCLES_PER_OPERATING_HOUR = 3.0,
        STARTER_NOMINAL_LIFE = 0.75,
        STARTER_STRESS_MULTIPLIER = 11.20,
        -- Extra wear above the safe cranking duration. At full intensity,
        -- 11.25 seconds of cranking cost as much resource as one more start.
        STARTER_CRANKING_WEAR_MULTIPLIER = 80.0,
        STRESS_RECOVERY_DELAY_SECONDS = 5.0,
        STRESS_RECOVERY_RATE = 0.0,
        -- One set per diesel engine. Durations and cooling use real seconds.
        GLOW_PLUGS = {
            HOLD_DURATION = 1000, -- Driver input in milliseconds, independent of the heating cycle.
            CYCLES_AT_DEFAULT_LIFESPAN = 200,
            OVERHEAT_STRESS = 0.04,
            INJECTOR_WEAR_START = 0.75,
            INJECTOR_WEAR_MAX_INTENSITY = 0.50,
            INJECTOR_FAILURE_MIN_INTENSITY = 0.15,
            INJECTOR_FAILURE_MAX_INTENSITY = 1.0,
            INJECTOR_MIN_LOAD_INFLUENCE = 0.25,
            INJECTOR_STRESS_MULTIPLIER = 4,
            BREAKDOWN_PROGRESS_PER_CYCLE = 0.02,
            REPLACEMENT_LABOR_HOURS = 0.75,
            REPLACEMENT_PRICE_RATIO = 0.002,
            DIAGNOSTIC_DIFFICULTY = 0.55,
            WEAR_START = 0.70,
            WEAR_LOSS_MAX = 0.45,
            FAILURE_LOSS_MIN = 0.25,
            FAILURE_DURATION_MIN = 0.15,
            FAILURE_DURATION_MAX = 0.50,
            CURRENT_A = 60,
            -- Both starting aids need this share of the cycle's electrical
            -- heating potential for READY. Component faults act separately.
            MIN_READY_SUPPLY = 0.50,
            FULL_HEAT_V = 12.0,
            NO_HEAT_V = 8.5,
            HOLD_SECONDS = 5,
            COOL_SECONDS = 25,
            REPEAT_HEAT_SHARE = 0.50,
            INDICATOR = {
                SIGNAL_ENABLED = true,
                SIGNAL_INTERVAL = 1100, -- Three complete tones in the shortest (3 s) cycle.
                FLASH_DURATION = 540, -- Length of the shared fan reversal tone [ms].
                NOT_NEEDED_DURATION = 1200 -- Single silent flash on a warm engine [ms].
            },
            -- Same +5 to -30 C grid as RUNTIME_STATES.COLD_ENGINE.SECONDS.
            CYCLE_SECONDS = {3, 3, 4, 5, 6, 7, 8, 9},
            -- Fraction of the cold RPM requirement left after one full
            -- heating cycle. Interpolate the fraction directly, not seconds.
            COLD_RPM_REMAINDER = {0, 0, 0, 0, 0.13333333, 0.18181818, 0.175, 0.15277778},
            MECHANICAL_RPM_REMAINDER_SCALE = 2 / 3,
            -- Timed compatibility starts only.
            HEATED_CRANK_SECONDS = {0, 0, 0, 0, 2, 4, 7, 11}
        },
        -- Intake grid heater. READY heat retention and cooling use real seconds.
        INTAKE_HEATER = {
            CYCLES_AT_DEFAULT_LIFESPAN = 300,
            OVERHEAT_STRESS = 0.04,
            BREAKDOWN_PROGRESS_PER_CYCLE = 0.02,
            REPLACEMENT_LABOR_HOURS = 0.75,
            REPLACEMENT_PRICE_RATIO = 0.002,
            DIAGNOSTIC_DIFFICULTY = 0.55,
            WEAR_START = 0.70,
            WEAR_LOSS_MAX = 0.45,
            FAILURE_LOSS_MIN = 0.25,
            FAILURE_DURATION_MIN = 0.15,
            FAILURE_DURATION_MAX = 0.50,
            CURRENT_A = 135,
            -- A fully charged 110 Ah battery at -10 C supplies about 11.22 V
            -- with the grid energized. The separate starter threshold uses OCV.
            FULL_HEAT_V = 11.2,
            NO_HEAT_V = 8.5,
            HOLD_SECONDS = 10,
            COOL_SECONDS = 10,
            REPEAT_HEAT_SHARE = 0.50,
            MAINTAIN_INTERVAL_MS = 2000,
            MAINTAIN_ON_MS = 500,
            -- Same +5 to -30 C grid as RUNTIME_STATES.COLD_ENGINE.SECONDS.
            CYCLE_SECONDS = {5, 5, 6.5, 8, 9.5, 11, 12.5, 14}
        },
        HARD_START = {
            PUMP_WEAR_PROGRESS = 0.85,
            INJECTOR_WEAR_PROGRESS = 0.90,
            SECONDARY_SHARE = 0.25,
            SECONDARY_CAP = 0.50,
            DURATION_VARIATION = 0.50,
            MOTOR_START_DELAY_MS = 500,
            -- Missing mission updates only. Normal cranking has no time limit.
            MISSED_UPDATE_LIMIT_MS = 3000,
            -- Shared by the electrical load and local instruments during native STARTING.
            NATIVE_CRANK_SHARE = 0.30, NATIVE_CRANK_MAX_MS = 1200, NATIVE_CRANK_FALLBACK_MS = 1000,
            PRE_START_VOLTAGE_V = 12.0,
            BATTERY_SECONDS_MIN = 0.5,
            BATTERY_SECONDS_MAX = 6.0,
            -- Minimum average shaft speed at ignition. A cold diesel needs
            -- more compression heat. The cranking speed estimate is electrical.
            MIN_CRANK_RPM = 100, DIESEL_MIN_CRANK_RPM = 120,
            DIESEL_COLD_EXTRA_RPM = 22, DIESEL_FULL_EXTRA_C = -20,
            -- Shaft torque is normalized to a healthy matched engine/starter.
            -- Oil grades model relative cold drag, not a particular SAE rating.
            DRIVE = {
                -- At -20 C a matched starter with fresh original oil should
                -- settle near 165-170 rpm before any cylinder contributes.
                INERTIA_MS = 145, COLD_DRAG = 0.090, DRAG_INTERVAL_C = 17,
                OIL_DRAG = {LIZARD = 1.24, ORIGINAL = 1, PREMIUM = 0.78},
                AGED_OIL_DRAG = 0.20,
                -- Maximum losses at the shaft. Use the larger of wear and
                -- fault progression squared. Full failure prevents engagement.
                WORN_TORQUE_LOSS = 0.17, FAULT_TORQUE_LOSS = 0.40,
                -- Torque envelope between successive compression peaks. A
                -- fraction follows slower variations in trapped charge.
                LOAD_MIN = 0.90, LOAD_MAX = 1.20,
                LOAD_SCATTER = 0.50, LOAD_RESPONSE = 0.30,
                -- Near minimum firing speed, hold part of the existing scatter
                -- for several four-stroke cycles. Set the share to zero to disable.
                SLOW_LOAD_SHARE = 0.60, SLOW_LOAD_CYCLES = 6, SLOW_LOAD_FULL_C = -15,
                SLOW_LOAD_FULL_RPM = 9, SLOW_LOAD_END_RPM = 18,
                SYNC_INTERVAL_MS = 300,
                SYNC_RPM_STEP = 5
            },
            -- Four-stroke shaft model. Impulse is normalized to four cylinders
            -- at the same displacement. The flywheel loses speed between hits.
            COMBUSTION = {
                CYLINDERS = 4, HEAVY_CYLINDERS = 6, STEP_MS = 10,
                CATCH_RPM = 310, IMPULSE_RPM = 46, COAST_MS = 750, MISFIRE_SHARE = 0.60,
                SCATTER_C = 24, CYLINDER_SPREAD_C = 4, HEAT_C = 0.22,
                -- A marginal ignition can burn fuel too late to do full expansion work.
                LATE_BURN_LOSS = 0.64, FULL_WORK_MARGIN_C = 18,
                -- At full cold, isolated burns remain possible while the
                -- sustained compression temperature catches up with shaft speed.
                STABILITY_TURNS = 3, MARGINAL_FIRE_CHANCE = 0.24
            },
            -- Diesel injection commands, sampled per compression. Fault
            -- progress is squared. Timing error is in crankshaft degrees.
            INJECTION_CONTROL = {
                -- Cranking only, at the device on the normalized 12 V bus.
                -- A reset ECU needs uninterrupted power. A valve only has
                -- different magnetic drop-out and pull-in thresholds.
                ECU_CUT_V = 8.8, ECU_RESTART_V = 9.05, ECU_REBOOT_MS = 250,
                ECU_FULL_V = 9.75, ECU_MAX_VOLTAGE_SKIP = 0.90,
                VALVE_CLOSE_V = 8.5, VALVE_OPEN_V = 9.0,
                ECU_SKIP_CHANCE = 0.30, DOSE_SCATTER = 0.55,
                TIMING_ERROR_DEG = 12, TIMING_LOSS_C_PER_DEG = 1.6,
                TIMING_BURN_LOSS = 0.34,
                -- Contact resistance is normalized to the reference starter.
                HARNESS_OHM = 0.0016, CONTACT_LOSS_CHANCE = 0.12,
                MIN_CUT_STROKES = 2, MAX_CUT_STROKES = 6
            },
            -- Once the starter overruns, these matched-engine torque terms
            -- are expressed as angular acceleration in rpm/s.
            RUN_UP = {
                FULL_LOAD = 1300, FRICTION = 270, COMPRESSION_LOSS = 90, OIL_LOSS = 1250,
                IDLE_FALLBACK_RPM = 800, IDLE_SHARE = 0.85,
                -- Maximum extra dose requested after a weak free stroke, before pump limits.
                AUTO_RESERVE = 0.16
            },
            -- Local chamber surface warming per full four-cylinder-equivalent
            -- burn. Small metered doses are more sensitive to cold surfaces.
            AFTER_START = {
                -- Opt in to pedal-assisted run-up and transient combustion at native ON.
                ENABLED = false,
                -- Limit only the transient simulation after native ON. Cranking has no deadline.
                MAX_MS = 10000,
                -- Crossfade only the last miss and the returning idle wave, with no more strokes.
                HANDOFF_MS = 1000,
                WALL_HEAT_C = 0.16, WALL_LOSS_PER_S = 0.035,
                COLD_MISS_SHARE = 0.32, COLD_BURN_LOSS = 0.24,
                STABLE_FIRE_CHANCE = 0.98, STABLE_BURN = 0.98, STABLE_TURNS = 8,
                -- Server-side idle governor. Reserve and pedal authority are
                -- fractions of a full injection. Zero loss scale disables stalling.
                GOVERNOR = {
                    ENABLED = true, LOSS_SCALE = 1, PEDAL_GAIN = 1.15,
                    MECHANICAL_RESERVE = 0.155, ELECTRONIC_RESERVE = 0.205,
                    WARM_RESERVE = 0.21, FULL_CORRECTION_DROP = 0.18,
                    STALL_IDLE_SHARE = 0.42
                },
                -- Missing work slows the free-running shaft most near idle.
                -- The short attack and rebound belong to the gauges and motor sound.
                MISS = {
                    WORK_SCALE = 2.45, MAX_DROP = 0.19, RECOVERY_MS = 140,
                    ATTACK_MS = 46, RETURN_MS = 420, REBOUND = 0.16,
                    PITCH_SHARE = 1.05, MAX_DUCK = 0.44, DUCK_SCALE = 3.6,
                    MIST_DOSE = 0.48, MIST_MS = 105, MIST_SIZE = 0.86, MIST_PUFFS = 3.8
                }
            },
            -- Generic cranking calibrations. Non-rail pressure is the peak of
            -- a pumping stroke. Common rail has a separate accumulator.
            FUEL = {
                COMMON_RAIL_INFERENCE_MIN_YEAR = 2020,
                -- Warm chambers recover part of the mechanical nozzle's mixture loss.
                mechanical = {MIN_BAR = 150, NOMINAL_BAR = 270, RETURN_LOSS = 0.18,
                    WARM_FROM_C = 5, WARM_FULL_C = 80, WARM_SPRAY_RECOVERY = 0.25},
                electronic = {MIN_BAR = 180, NOMINAL_BAR = 320, RETURN_LOSS = 0.23},
                -- Rail faults lose more fuel to return and less to poor atomization alone.
                commonRail = {MIN_BAR = 225, NOMINAL_BAR = 380, RETURN_LOSS = 1.15,
                    FAULT_SPRAY_LOSS = 0.54, EXTRA_RETURN_LOSS = 0.50},
                REFERENCE_RPM = 155, MAX_FLOW = 1.28, RAIL_FILL_S = 0.36, RAIL_BLEED_S = 1.8,
                PUMP_WEAR_LOSS = 0.16, NOZZLE_WEAR_LOSS = 0.14,
                FILTER_FLOW_LOSS = 0.86, FILTER_START_RESTRICTION = 0.35,
                AIR_SOAK_HOURS = 2, PURGE_TURNS = 9, AIR_INGRESS = 0.20,
                AIR_LOCK = 0.46, AIR_PULSE = 0.36,
                SPRAY_LOSS = 0.68, SPRAY_PENALTY_C = 74, MIN_SPRAY = 0.25,
                MIST_BASE = 0.72, MIST_SPRAY_GAIN = 0.85
            },
            -- Representative cylinder during motoring. Tuning values describe a
            -- generic direct-injection diesel, not individual engine specifications.
            COMPRESSION = {
                RATIO = 17.5, INTAKE_BAR = 1.0, WALL_SHARE = 0.60, REFERENCE_RPM = 170,
                BASE_LEAK = 0.025, RING_WEAR_LEAK = 0.105, VALVE_WEAR_LEAK = 0.045,
                RING_FAULT_LEAK = 0.52, VALVE_FAULT_LEAK = 0.42, LOAD_SHARE = 0.31,
                POLYTROPIC_N = 1.36, WALL_LOSS = 0.022,
                MIN_PRESSURE_BAR = 25, IGNITION_C = 451, MECHANICAL_EXTRA_C = 9,
                -- Effective local ignition aid vs. bulk inlet heating per
                -- second of the healthy heater cycle for this temperature.
                GLOW_C_PER_S = 8, INTAKE_C_PER_S = 1.95,
                -- Stored heat is the temperature rise of the next fresh charge.
                HEAT_PER_TURN = 0.64, HEAT_LIMIT_C = 48, HEAT_LOSS_PER_S = 0.012
            },
            -- Pitch follows the weaker of source EMF and prospective starter
            -- supply on the internal 12 V scale. Only the sound is smoothed.
            SOUND = {
                ENABLED = true,
                REST_FULL_V = 12.2, REST_WEAK_V = 11.7,
                LOADED_FULL_V = 10.6, LOADED_WEAK_V = 7.5,
                MAX_DROP = 0.25, RESPONSE_MS = 180, BATTERY_PULSE = 0.043,
                RUN_UP_PUFF_LIFT = 0.14,
                -- Blend the last driven strokes into the native engine.
                RUN_UP = {
                    -- The driven loop lifts slightly as compression unloads.
                    -- Fade it under the short pinion return and rotor coast.
                    OFF_ROAD = {
                        UNLOAD_LIFT = 0.045, RELEASE_MS = 65,
                        -- Native and fallback catches share the peak and fade.
                        -- Only a late GLS needs the separately attenuated bridge.
                        CATCH_LOAD = 0.40,
                        BRIDGE_GAIN = 0.85, BRIDGE_PITCH_FLOOR = 0.52, BRIDGE_SHARE = 0.84,
                        BRIDGE_LEAD_START = 0.50, BRIDGE_LEAD_SHARE = 0.45,
                        BRIDGE_ATTACK_MS = 90, BRIDGE_HOLD_MS = 400, BRIDGE_BLEND_MS = 1800,
                        BRIDGE_WAIT_FADE_MS = 800, BRIDGE_WAIT_GAIN = 0.75,
                        CATCH_STOP_GAIN = 0.94, CATCH_STOP_FADE_MS = 115,
                        PITCH_FLOOR = 0.25, SMOOTH_MS = 95, SETTLE_MS = 190,
                        GAIN_FLOOR = 1.02, IDLE_GAIN = 1.36, LEAD_GAIN = 1, FADE_IN_MS = 180,
                        GAIN_HOLD_MS = 180, GAIN_DECAY_MS = 570,
                        -- After a failed catch only. Time (ms), pitch and gain relative to
                        -- this machine's idle. The second, weaker rise leads into coast-down.
                        STALL_BEAT_HZ = 14.9,
                        STALL_CURVE = {
                            {   0, 0.648, 1.433}, {  95, 0.735, 1.490}, { 150, 0.772, 1.462},
                            { 203, 0.790, 1.416}, { 290, 0.784, 1.326}, { 370, 0.748, 1.182},
                            { 455, 0.688, 1.049}, { 545, 0.660, 1.008}, { 600, 0.664, 1.090},
                            { 660, 0.692, 1.195}, { 730, 0.715, 1.255}, { 785, 0.722, 1.177},
                            { 870, 0.687, 1.050}, { 935, 0.642, 0.959}, {1040, 0.557, 0.744},
                            {1140, 0.483, 0.596}, {1225, 0.424, 0.380}, {1288, 0.371, 0.362},
                            {1390, 0.261, 0.180}, {1450, 0.213, 0.108}, {1520, 0.166, 0.045},
                            {1600, 0.140, 0.000}
                        }
                    },
                    -- Road engines retain the brief flare on a successful start.
                    PITCH_FLOOR = 0.63, GAIN_FLOOR = 0.62, IDLE_GAIN = 1.20, SMOOTH_MS = 55,
                    LEAD_GAIN = 0.72, RELEASE_MS = 145, FADE_IN_MS = 45,
                    -- First interval in dieselRunUpRoll.ogg, measured from the last live puff.
                    ROLL_GAP_MS = 107, ROLL_GAIN = 0.80, ROLL_STOP_MS = 85,
                    CATCH_GAIN = 0.68, CATCH_MS = 370,
                    FLARE_RISE_MS = 135, FLARE_FALL_MS = 590, FLARE_GAIN = 0.32,
                    FLARE_RPM_SHARE = 0.21, FLARE_PITCH = 0.32, ROAD_SHARE = 0.55,
                    -- Below catch speed, let the struggling engine outlast the starter and roll.
                    WEAK_RUN_GAIN = 0.42, WEAK_RUN_DUCK = 0.94, LOW_RPM_PITCH_SHARE = 0.30,
                    WEAK_PITCH_FLOOR = 0.59,
                    STALL_MS = 180, SPINDOWN_MS = 410, STOP_TIMEOUT_MS = 6000,
                    CROSSFADE_MS = 260, HANDOFF_GRACE_MS = 1500
                },
                -- Local audio only. The deficit is measured before vehicle pitch
                -- and fault offsets, so a large engine alone never sounds flat.
                WEAK_BATTERY = {
                    DROP_START = 0.04, DROP_FULL = 0.24,
                    RUN_UP_MS = 270, EXTRA_RUN_UP_MS = 340, INITIAL_DROP = 0.11, EXTRA_DROP = 0.18,
                    FADE_MS = 5650, SPEED_LOSS = 0.132,
                    COMPRESSION = 0.36, EXTRA_COMPRESSION = 0.24, BUILD_MS = 5400,
                    MIN_SPEED = 0.13, MIN_GAIN = 0.37, FULL_GAIN_SPEED = 0.61
                },
                PITCH_SYNC_STEP = 0.005,
                STARTER_DRAG = 0.19, COMPRESSION_LIFT = 0.145,
                -- Off-road pitch offsets affect only the run-up and loop. Road
                -- recordings already include their speed, EQ and catch alignment.
                PROFILES = {
                    MECHANICAL = {PITCH = {S = 0.095, M = 0, L = -0.115},
                        PUFF = 1, ROLL = 1, MIST = 1},
                    ELECTRONIC = {PITCH = {S = 0.16, M = 0.075, L = -0.06},
                        PUFF = 0.35, ROLL = 0.30, LIFT = 0.10, MIST = 0.55},
                    TRUCK = {BANK = "Truck", BEAT_MS = 170, PUFF = 0, ROLL = 0, LIFT = 0.07, MIST = 0.30},
                    CAR = {BANK = "Car", BEAT_MS = 90, PUFF = 0, ROLL = 0, LIFT = 0.05, MIST = 0.20}
                },
                ROAD_RISE_MS = 75, ROAD_FALL_MS = 330,
                ROAD_RUN_UP_MS = 970, ROAD_RUN_UP_SHARE = 0.58,
                -- One compression beat in the recorded cranking loop.
                BEAT_MS = 145, MIN_PROFILE_MS = 450,
                -- Standalone warm preview starts sparsely and closes to one beat.
                WARM_PREVIEW_GAP_BEATS = 6,
                -- Combined faults share one firing sequence. Leave room for
                -- broken bursts after pressure has built, before the catch.
                MIX_PUMP_SHARE = 0.53, MIX_COLD_PUMP_SHARE = 0.62,
                MIX_INJECTOR_PERIOD = 4, MIX_WIRING_CUT_SHARE = 0.65,
                MIX_COMPRESSION_GAIN = 0.76, MIX_COMPRESSION_VARIATION = 0.16,
                VOLUME = 0.92, PITCH_VARIATION = 0.09, PITCH_LIFT = 0.16,
                RISE_MS = 32, FALL_MS = 230
            }
        },
        STARTER_WEAR_HARD_START_PROGRESS = 0.85,
        STARTER_WEAR_CURRENT_DRAW_PROGRESS = 0.75,
        STARTER_WEAR_HARD_START_SECONDS_MIN = 0.5,
        STARTER_WEAR_HARD_START_SECONDS_MAX = 3.0,
        STARTER_WEAR_CURRENT_DRAW_MIN = 0.05,
        STARTER_WEAR_CURRENT_DRAW_MAX = 0.20,
        -- Legacy countdown for other engines. On simulated diesels these
        -- values only identify a difficult start for the effect system.
        STARTER_FAILURE_HARD_START_SECONDS_MIN = 4.0,
        STARTER_FAILURE_HARD_START_SECONDS_MAX = 15.0,
        STARTER_FAILURE_CURRENT_DRAW_MIN = 0.15,
        STARTER_FAILURE_CURRENT_DRAW_MAX = 0.45,
        STARTER_FAILURE_ENGAGEMENT_CHANCE_MIN = 0.10,
        STARTER_FAILURE_ENGAGEMENT_CHANCE_MAX = 0.60,
        -- Prevents automatic-start logic from turning one held request into a
        -- frame-rate-dependent sequence of engagement rolls.
        STARTER_AUTOMATIC_RETRY_INTERVAL_MS = 1000,
        -- Electronic control units do not gradually lose mechanical efficiency.
        -- Their late-life symptoms are intermittent control faults instead.
        ECU_NOMINAL_LIFE = 1.15,
        ECU_STRESS_MULTIPLIER = 12.80,
        ECU_ENGINE_OVERHEAT_WEAR_MULTIPLIER = 65.0,
        ECU_VIBRATION_WEAR_MULTIPLIER = 16.2,
        ECU_WEAR_HESITATION_PROGRESS = 0.70,
        ECU_WEAR_HESITATION_MEAN_MINUTES_MIN = 60.0,
        ECU_WEAR_HESITATION_MEAN_MINUTES_MAX = 30.0,
        ECU_WEAR_HESITATION_DURATION_MS_MIN = 200,
        ECU_WEAR_HESITATION_DURATION_MS_MAX = 350,
        ECU_WEAR_HESITATION_AMPLITUDE_MIN = 0.10,
        ECU_WEAR_HESITATION_AMPLITUDE_MAX = 0.20,
        ECU_WEAR_HESITATION_MOTOR_LOAD_MIN = 0.90,
        ECU_WEAR_HESITATION_MOTOR_LOAD_MAX = 0.85,
        ECU_FAILURE_LIMP_PROGRESS = 0.25,
        ECU_FAILURE_LIMP_MIN = -0.10,
        ECU_FAILURE_LIMP_MAX = -0.40,
        ECU_FAILURE_HESITATION_MEAN_MINUTES_MIN = 30.0,
        ECU_FAILURE_HESITATION_MEAN_MINUTES_MAX = 6.0,
        ECU_FAILURE_HESITATION_DURATION_MS_MIN = 250,
        ECU_FAILURE_HESITATION_DURATION_MS_MAX = 600,
        ECU_FAILURE_HESITATION_AMPLITUDE_MIN = 0.20,
        ECU_FAILURE_HESITATION_AMPLITUDE_MAX = 0.45,
        ECU_FAILURE_HESITATION_MOTOR_LOAD_MIN = 0.85,
        ECU_FAILURE_HESITATION_MOTOR_LOAD_MAX = 0.65,
        ECU_FAILURE_STALL_PROGRESS = 0.75,
        ECU_FAILURE_STALL_MEAN_MINUTES_MIN = 45.0,
        ECU_FAILURE_STALL_MEAN_MINUTES_MAX = 12.0,
        ECU_FAILURE_HARD_START_PROGRESS = 0.50,
        ECU_FAILURE_HARD_START_SECONDS_MIN = 0.5,
        ECU_FAILURE_HARD_START_SECONDS_MAX = 2.0,
        ECU_FAILURE_CRITICAL_INDICATOR_PROGRESS = 0.75
    },

-- ==========================================================
--                         FACTORS
-- ==========================================================

    FACTORS = {
        WORK_UNIT_LUBRICATION_DEFICIT = {
            LEVEL_THRESHOLD = 0.50,
            FULL_EFFECT_LEVEL = 0.00
        },
        MAX_INTENSITY = 1.0,
        EVENT_PEAK_HOLD_MS = 3000,

        IMPLEMENT_STONE_IMPACT = {
            ENABLED = true,
            SMALL_WEIGHT = 0.25,
            MEDIUM_WEIGHT = 0.60,
            LARGE_WEIGHT = 1.00,
            -- Rows are stone sizes, columns are sound variants, both small to large.
            SOUND_VARIANT_WEIGHTS = {
                {75, 20, 5},
                {15, 70, 15},
                {5, 20, 75},
            },
            FULL_EFFECT_SPEED_KMH = 15.0,
            HIT_COOLDOWN_MS = 1000,
            CONTINUOUS_HIT_DISTANCE_M = 5.0,
            -- Split long drill samples at metre boundaries. Bound density reads after stalls.
            SEEDER_SAMPLE_STEP_M = 1.0,
            SEEDER_MAX_SAMPLES = 12,
            -- Equivalent impacts per kilometre of stony ground at full speed.
            -- Openers take the direct load, less reaches the row linkage and bearings.
            SEEDER_IMPACTS_PER_KM = {
                seedOpeners = 2.0,
                seedRowUnits = 1.5,
                implementToolBearings = 1.0,
                DEFAULT = 2.0
            }
        },

        IMPLEMENT_TURN_IN_SOIL = {
            ENABLED = true,
            SOUND_ENABLED = true,
            SOUND_MIN_INTENSITY = 0.20,
            SAFE_CURVATURE_DEG_PER_M = 1.6,
            FULL_EFFECT_CURVATURE_DEG_PER_M = 6.0,
            OFFSET_ASYMMETRY_THRESHOLD_M = 0.35,
            WITH_FURROW_MULTIPLIER = 0.80,
            AGAINST_FURROW_MULTIPLIER = 1.25,
            MIN_SPEED_SCALE = 0.70,
            FULL_SPEED_KMH = 12.0,
            DEPTH_MULTIPLIERS = {
                subsoiler = 1.25,
                plow = 1.15,
                deep = 1.00,
                shallow = 0.75,
                none = 1.00
            }
        },

        IMPLEMENT_REVERSE_WORK_FULL_SPEED_KMH = 15.0,

        IMPLEMENT_ENTRY_SHOCK = {
            ENABLED = true,
            -- Applied to resource loss and stress on drill openers, row units and tool bearings.
            SEEDER_WEAR_MULTIPLIER = 0.50,
            SAFE_SPEED_RATIO = 0.50,
            FULL_EFFECT_SPEED_RATIO = 1.00,
            DEFAULT_REFERENCE_SPEED_KMH = 12.0,
            REENTRY_COOLDOWN_MS = 1500
        },

        IMPLEMENT_WORK_OVERSPEED = {
            ENABLED = true,
            SPEED_RATIO_THRESHOLD = 1.05,
            FULL_EFFECT_SPEED_RATIO = 1.50
        },

        IMPLEMENT_WET_SOIL = {
            ENABLED = true,
            WETNESS_THRESHOLD = 0.20,
            FULL_EFFECT_WETNESS = 1.00,
            SEED_METER_MULTIPLIER = 0.5,
            SEED_MECHANICAL_DRIVE_MULTIPLIER = 0.9,
            SEED_DISTRIBUTION_MULTIPLIER = 1.0
        },

        IMPLEMENT_FROZEN_SOIL = {
            ENABLED = true,
            TEMP_THRESHOLD = 0.0,
            FULL_EFFECT_TEMP = -6.0
        },

        IMPLEMENT_HARD_SURFACE_DRAG = {
            ENABLED = true,
            SOUND_ENABLED = true,
            SOUND_MIN_INTENSITY = 0.04,
            MIN_SPEED_KMH = 1.0,
            FULL_EFFECT_SPEED_KMH = 10.0
        },

        IMPLEMENT_VIBRATION = {
            ENABLED = true
        },

        -- Driving with a carried implement: harmless up to the threshold.
        IMPLEMENT_TRANSPORT_SPEED = {
            ENABLED = true,
            SPEED_THRESHOLD_KMH = 15.0,
            FULL_EFFECT_SPEED_KMH = 50.0
        },

        IMPLEMENT_JOINT_GREASE_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0
        },

        IMPLEMENT_BEARING_GREASE_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0
        },

        IMPLEMENT_CHAIN_GREASE_DEFICIT = {
            ENABLED = true,
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0,
            WEAR_MULTIPLIER = 4.0
        },

        IMPLEMENT_LOOSE_FASTENERS = {
            TIGHTNESS_THRESHOLD = 0.50,
            FULL_EFFECT_LEVEL = 0.0
        },

        ENGINE_LUBRICATION_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            MIN_RUNNING_LOAD = 0.15
        },

        ENGINE_LOAD = {
            LOAD_THRESHOLD = 0.85,
            FULL_EFFECT_LOAD = 1.05
        },

        LUGGING = {
            RPM_THRESHOLD = 0.6,
            MOTOR_LOAD_THRESHOLD = 0.80
        },

        AIR_RESTRICTION = {
            AIR_SUPPLY_THRESHOLD = 0.5
        },

        COLD_ENGINE = {
            RPM_THRESHOLD = 0.5,
            WARNING_RPM_THRESHOLD = 0.75,
            TEMPERATURE_THRESHOLD = 50,
            FULL_EFFECT_TEMPERATURE = 0
        },

        ENGINE_OVERHEAT = {
            TEMPERATURE_THRESHOLD = 95,
            FULL_EFFECT_TEMPERATURE = 120,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0,
            MINIMUM_LOAD_INFLUENCE = 0.25,
            WARNING_TEMPERATURE_OFFSET = 5
        },

        TRANSMISSION_LUBRICATION_STRESS = {
            LUBRICATION_THRESHOLD = 0.5,
            MINIMUM_OPERATING_INFLUENCE = 0.15,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0,
            RPM_THRESHOLD = 0.4,
            FULL_EFFECT_RPM = 1.0,
            RPM_MAXIMUM_INFLUENCE = 0.6
        },

        FINAL_DRIVE_LUBRICATION_STRESS = {
            LUBRICATION_THRESHOLD = 0.5,
            MINIMUM_OPERATING_INFLUENCE = 0.15,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0,
            SPEED_THRESHOLD = 1.0,
            FULL_EFFECT_SPEED = 40.0,
            SPEED_MAXIMUM_INFLUENCE = 0.5
        },

        HYDRAULIC_LUBRICATION_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5
        },

        PULL_OVERLOAD = {
            LOAD_THRESHOLD = 0.85,
            NOMINAL_LOAD = 1.0,
            FULL_EFFECT_LOAD = 1.15,
            SPEED_THRESHOLD = 0.5,
            -- Timer targets are seconds; rates are timer seconds gained or lost per real second.
            TARGET_SECONDS_AT_THRESHOLD = 30,
            TARGET_SECONDS_AT_NOMINAL_LOAD = 60,
            TARGET_SECONDS_AT_FULL_EFFECT_LOAD = 90,
            ACCUMULATION_RATE = 1.0,
            RECOVERY_RATE = 1.0
        },

        HEAVY_TRAILER = {
            MINIMUM_ATTACHED_MASS_TONNES = 0.1,
            SPEED_THRESHOLD = 0.5,
            TRACTOR_HP_PER_TONNE_THRESHOLD = 10.0,
            TRACTOR_HP_PER_TONNE_FULL_EFFECT = 5.0,
            TRUCK_HP_PER_TONNE_THRESHOLD = 6.0,
            TRUCK_HP_PER_TONNE_FULL_EFFECT = 3.0,
            MOTOR_LOAD_THRESHOLD = 0.7,
            MOTOR_LOAD_FULL_EFFECT = 1.0
        },

        WHEEL_SLIP = {
            HIGHEST_SLIP_WHEEL_COUNT = 2,
            SIGNAL_DEADZONE = 0.01,
            CRAWLER_SPEED_TOLERANCE = 0.1, -- m/s; absorbs contact/rotation noise
            CRAWLER_MIN_REFERENCE_SPEED = 0.1, -- m/s; stable ratio near standstill
            CRAWLER_SMOOTHING_TIME = 400, -- ms
            SLIP_THRESHOLD = 0.05,
            FULL_EFFECT_SLIP = 1.0,
            MAXIMUM_SPEED = 20.0,
            MOTOR_LOAD_THRESHOLD = 0.5,
            GROUND_FRICTION_EXPONENT = 2.0
        },

        COLD_TRANSMISSION = {
            TEMPERATURE_THRESHOLD = 45,
            FULL_EFFECT_TEMPERATURE = 0,
            RPM_THRESHOLD = 0.5,
            FULL_EFFECT_RPM = 1.0
        },

        TRANSMISSION_OVERHEAT = {
            TEMPERATURE_THRESHOLD = 95,
            FULL_EFFECT_TEMPERATURE = 120,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0,
            RPM_THRESHOLD = 0.5,
            FULL_EFFECT_RPM = 1.0,
            RPM_MAXIMUM_INFLUENCE = 0.5,
            MINIMUM_OPERATING_INFLUENCE = 0.25
        },

        -- Hydraulic oil heat: oil temperature from TEMPERATURE_THRESHOLD up to full at
        -- FULL_EFFECT_TEMPERATURE (quadratic) x the working pressure share, at least
        -- MINIMUM_LOAD_INFLUENCE. SHARED: transmission/hydraulic oil of a shared
        -- circuit; SEPARATE: the own hydraulic oil (ISO VG46: ~10 cSt at 80 C, the
        -- pumps' continuous minimum; ~100 C is the NBR seal limit).
        HYDRAULIC_OVERHEAT = {
            SHARED = { TEMPERATURE_THRESHOLD = 95, FULL_EFFECT_TEMPERATURE = 120 },
            SEPARATE = { TEMPERATURE_THRESHOLD = 80, FULL_EFFECT_TEMPERATURE = 100 },
            -- Instrument red zone. Wear still reaches full thermal effect at
            -- the circuit's FULL_EFFECT_TEMPERATURE.
            INDICATOR_CRITICAL_TEMPERATURE = 100,
            MINIMUM_LOAD_INFLUENCE = 0.25
        },

        -- Pump cavitation: suction loss from air (low level) and the clogged suction
        -- filter, from LOSS_THRESHOLD up to full at FULL_EFFECT_LOSS, x the share of
        -- the pump displacement in use. Cold oil is not part of it.
        HYDRAULIC_CAVITATION = {
            LOSS_THRESHOLD = 0.05,
            FULL_EFFECT_LOSS = 0.4
        },

        -- Pump running dry: below OIL.AERATION.EMPTY_LEVEL the pump has neither
        -- lubrication nor cooling from the oil it should pump. Severity grows
        -- quadratically from 0 at EMPTY_LEVEL to 1 at DRY_LEVEL, times the shaft
        -- speed (rpm ratio, never below MIN_RPM_INFLUENCE while the engine runs).
        HYDRAULIC_DRY_RUN = {
            MIN_RPM_INFLUENCE = 0.3
        },

        -- Hydraulic shock: smoothed chassis vibration (same signal as VIBRATION,
        -- speed included) x the share of lifting capacity a raised hitch or boom
        -- holds, from LOAD_THRESHOLD up to full at FULL_EFFECT_LOAD.
        HYDRAULIC_SHOCK = {
            SIGNAL_THRESHOLD = 0.08,
            FULL_EFFECT_SIGNAL = 0.36,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0
        },

        -- Hydraulic pressure (factor id kept as heavyLift): work pressure / relief
        -- from the simulation, full at the relief. The mass ratio is the estimate
        -- for machines without the simulation.
        HEAVY_LIFT = {
            PRESSURE_THRESHOLD = 0.85,
            FULL_EFFECT_PRESSURE = 1.0,
            MASS_RATIO_THRESHOLD = 0.6,
            FULL_EFFECT_MASS_RATIO = 1.2
        },

        -- Cold hydraulic oil: oil viscosity (x reference) from VISCOSITY_THRESHOLD
        -- (about 25 C) up to full at FULL_EFFECT_VISCOSITY (about -5 C), quadratic,
        -- x the working pressure share. The temperature and mass values are the
        -- estimate for machines without the simulation.
        COLD_HYDRAULIC_OIL = {
            VISCOSITY_THRESHOLD = 3.0,
            FULL_EFFECT_VISCOSITY = 12.0,
            TEMPERATURE_THRESHOLD = 30,
            FULL_EFFECT_TEMPERATURE = 0,
            MINIMUM_MASS_INFLUENCE = 0.5,
            FULL_EFFECT_MASS_RATIO = 1.0
        },

        LOADER_LUBRICATION_DEFICIT = {
            LEVEL_THRESHOLD = 0.5,
            FULL_EFFECT_LEVEL = 0.0
        },

        PTO_LOAD = {
            TUTORIAL_THRESHOLD = 0.2,
            -- Consumer demand is relative to fixed engine power, not motorLoad.
            LOAD_THRESHOLD = 0.75,
            FULL_EFFECT_LOAD = 1.00
        },

        PTO_ENGAGEMENT_SHOCK = {
            ENABLED = true,
            RPM_THRESHOLD = 0.60,
            FULL_EFFECT_RPM = 1.00,
            -- Absolute fractions per engagement at full intensity; event stress
            -- has its own balance and does not use hourly component multipliers.
            CLUTCH_RESOURCE_LOSS = 0.0020,
            CLUTCH_STRESS = 0.0200,
            SHAFT_RESOURCE_LOSS = 0.0008,
            SHAFT_STRESS = 0.0080
        },

        PTO_SHARP_ANGLE = {
            ANGLE_THRESHOLD_DEGREES = 30.0,
            FULL_EFFECT_ANGLE_DEGREES = 50.0,
            LOAD_THRESHOLD = 0.3,
            FULL_EFFECT_LOAD = 1.0,
            RPM_THRESHOLD = 0.5,
            FULL_EFFECT_RPM = 1.0,
            RPM_MAXIMUM_INFLUENCE = 0.5,
            MINIMUM_OPERATING_INFLUENCE = 0.25
        },

        PTO_GREASE_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0
        },

        HITCH_GREASE_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0
        },

        -- ADS_Factors reads optional fan speed thresholds here and supplies both defaults.
        COOLING_DEMAND = {},

        COOLANT_QUALITY_DEFICIT = {
            QUALITY_THRESHOLD = 0.5,
            FULL_EFFECT_QUALITY = 0.0
        },

        COOLANT_LEVEL_DEFICIT = {
            LEVEL_THRESHOLD = 0.8,
            FULL_EFFECT_LEVEL = 0.0
        },

        COLD_COOLANT_LOAD = {
            TEMPERATURE_THRESHOLD = 50,
            FULL_EFFECT_TEMPERATURE = 0,
            RPM_THRESHOLD = 0.5,
            FULL_EFFECT_RPM = 1.0
        },

        ALTERNATOR_LOAD = {
            IDLE_OUTPUT_RATIO_THRESHOLD = 0.75,
            RATED_OUTPUT_RATIO_THRESHOLD = 0.90,
            IDLE_RPM_RATIO = 0.30,
            RATED_RPM_RATIO = 0.70,
            RATED_LOAD_SCALE = 0.50,
            FULL_EFFECT_OUTPUT_RATIO = 1.0
        },

        WEATHER_EXPOSURE = {
            RAIN_INTENSITY = 1.0,
            SNOW_INTENSITY = 0.75,
            HAIL_INTENSITY = 1.0
        },

        CRANKING = {
            SAFE_DURATION_SECONDS = 5.0,
            FULL_EFFECT_EXCESS_DURATION_SECONDS = 5.0,
            TIMER_MAXIMUM_SECONDS = 15.0,
            ACCUMULATION_RATE = 1.0,
            RECOVERY_RATE = 1.0 / 30.0
        },

        ELECTRICAL_VIBRATION = {
            SIGNAL_THRESHOLD = 0.08,
            FULL_EFFECT_SIGNAL = 0.36
        },

        VIBRATION = {
            SIGNAL_THRESHOLD = 0.08,
            FULL_EFFECT_SIGNAL = 0.36,
            FIELD_MULTIPLIER = 2.0,
            MINIMUM_SPEED = 0.003,
            FULL_EFFECT_SPEED = 50.0,
            SUSPENSION_DELTA_CAP = 3.0,
            SMOOTHING_TIME_MS = 300.0
        },

        STEERING_LOAD = {
            SPEED_THRESHOLD = 4.0,
            SPEED_FULL_EFFECT = 0.0,
            RATE_DEADZONE = 0.02,
            RATE_FULL_EFFECT = 0.60,
            GROUND_FRICTION_FULL_EFFECT = 1.0
        },

        STEERING_AXLE_GREASE_DEFICIT = {
            LUBRICATION_THRESHOLD = 0.5,
            FULL_EFFECT_LUBRICATION_LEVEL = 0.0
        },

        BRAKE_LOAD = {
            TRACTOR_HP_PER_TONNE_THRESHOLD = 10.0,
            TRACTOR_HP_PER_TONNE_FULL_EFFECT = 5.0,
            TRUCK_HP_PER_TONNE_THRESHOLD = 6.0,
            TRUCK_HP_PER_TONNE_FULL_EFFECT = 3.0,
            MINIMUM_TRAILER_MASS_TONNES = 0.1,
            SPEED_THRESHOLD = 2.0,
            SPEED_FULL_EFFECT = 40.0,
            PEDAL_THRESHOLD = 0.15,
            PEDAL_FULL_EFFECT = 1.0
        },

        FUEL_FILTER_RESTRICTION = {
            CLOGGING_THRESHOLD = 0.50,
            TUTORIAL_WARNING_CLOGGING_THRESHOLD = 0.65,
            FULL_EFFECT_CLOGGING = 1.0,
            FULL_EFFECT_FUEL_USAGE_RATIO = 1.0,
            MINIMUM_FUEL_USAGE_INFLUENCE = 0.25
        },

        LOW_FUEL_STARVATION = {
            FUEL_LEVEL_THRESHOLD = 0.20,
            FULL_EFFECT_FUEL_LEVEL = 0.0,
            LOAD_THRESHOLD = 0.30,
            FULL_EFFECT_LOAD = 1.0,
            MINIMUM_LOAD_INFLUENCE = 0.25
        },

        COLD_FUEL = {
            PUMP_WEAR_MULTIPLIER = 4.0,
            INJECTOR_WEAR_MULTIPLIER = 3.0,
            TEMPERATURE_THRESHOLD = 0.0,
            FULL_EFFECT_TEMPERATURE = -15.0,
            ENGINE_HEAT_TRANSFER = 0.25,
            LOAD_THRESHOLD = 0.30,
            FULL_EFFECT_LOAD = 1.0,
            MINIMUM_LOAD_INFLUENCE = 0.25
        },

        HIGH_FUEL_DEMAND = {
            USAGE_RATIO_THRESHOLD = 0.8,
            FULL_EFFECT_USAGE_RATIO = 1.0,
            SMOOTHING_TIME_SECONDS = 2.0
        }
    },

-- ==========================================================
--                    VEHICLE PROFILE
-- ==========================================================

    VEHICLE_PROFILE = {
        RELIABILITY_YEAR_FACTOR = 0.01,
        RELIABILITY_YEAR_FACTOR_THRESHOLD = 2000,
        BRANDS = {
            FENDT = {1.25, 0.80},
            JOHNDEERE = {1.25, 0.85},
            VOLVO = {1.25, 0.90},
            KOMATSU = {1.25, 0.95},
            PONSSE = {1.20, 0.90},
            ROTTNE = {1.20, 0.90},
            CATERPILLAR = {1.25, 0.80},
            KENWORTH = {1.20, 0.90},
            PETERBILT = {1.20, 0.90},
            SCHLUETER = {1.20, 0.95},
            CLAAS = {1.15, 0.95},
            ROPA = {1.15, 0.85},
            HOLMER = {1.15, 0.85},
            MACK = {1.15, 1.00},
            KRONE = {1.10, 1.00},
            KUBOTA = {1.15, 1.10},
            MAN = {1.10, 0.95},
            ADS_IVECO_DAILY = {1.10, 0.95}, -- Daily 70S18HA8 WX, F1C and Hi-Matic 4x4
            CHALLENGER = {1.10, 0.90},
            AGCO = {1.10, 0.90},
            MERCEDES = {1.10, 0.90},
            MERCEDESBENZ = {1.10, 0.90},
            MERCEDESBENZTRUCKS = {1.10, 0.90},
            KRAMER = {1.10, 0.95},
            VALTRA = {1.10, 1.05},
            LINDNER = {1.05, 1.00},
            GMC = {1.05, 1.05},
            CASEIH = {1.00, 1.00},
            NEWHOLLAND = {1.00, 1.00},
            SDF = {1.00, 1.00},
            MASSEYFERGUSON = {1.00, 1.05},
            JCB = {1.00, 0.90},
            DEUTZFAHR = {1.00, 1.00},
            STEYR = {1.00, 0.95},
            VERSATILE = {1.00, 1.15},
            INTERNATIONAL = {1.00, 1.15},
            FORD = {1.00, 1.10},
            RENAULT = {1.00, 1.05},
            INTERNATIONALHARVESTER = {1.00, 1.15},
            LANDROVER = {0.90, 0.90},
            NEXAT = {0.95, 0.65},
            ZETOR = {0.85, 1.35},
            FIAT = {0.90, 1.20},
            LANDINI = {0.90, 1.15},
            SAME = {0.90, 1.15},
            MCCORMICK = {0.90, 1.10},
            ARMATRAC = {0.85, 1.20},
            MAHINDRA = {0.85, 1.25},
            STARA = {0.85, 1.15},
            PTZKIROWEC = {0.85, 1.30},
            MTZ = {0.80, 1.50},
            SKODA = {0.85, 1.20},
            GAZ = {0.80, 1.40},
            MAZ = {0.80, 1.35},
            BUEHRER = {0.80, 1.30},
            LTZ = {0.75, 1.55},
            PORSCHEDIESEL = {0.70, 1.30},
            OLIVER = {0.85, 1.25},
            ALLISCHALMERS = {0.85, 1.25},

            -- Base-game attachable equipment, keyed by the brand in the vehicle shop XML.
            -- Pairs are {reliability, maintainability}. Estimates use wear and overload
            -- protection, access to service points, replaceable parts and parts support.
            -- Use 1.00 when the available evidence gives no basis for an adjustment.
            ABI = {1.00, 1.00},
            AGRISEM = {1.05, 1.10}, -- Combiplow shear-bolt protection and replaceable points
            AGROMASZ = {1.00, 1.10},
            ALBUTT = {1.00, 1.00},
            ALPEGO = {1.05, 1.05},
            AMAZONE = {1.10, 1.10}, -- Cenio overload protection and C-Mix share system
            AMITYTECH = {1.00, 1.00},
            ANDERSONGROUP = {1.00, 1.05},
            ANNABURGER = {1.00, 1.00},
            ARCUSIN = {1.00, 1.00},
            BEDNAR = {1.10, 1.05}, -- Swifterdisc sealed disc bearings and parts diagrams
            BERGMANN = {1.00, 1.05},
            BERTHOUD = {1.00, 1.05},
            BOMECH = {1.00, 1.05},
            BRANDT = {1.00, 1.00},
            BRANTNER = {1.00, 1.00},
            BREDAL = {1.00, 1.00},
            CAPELLO = {1.05, 1.05},
            CONVEYALL = {1.00, 1.00},
            DALBO = {1.10, 1.05}, -- MaxiRoll replaceable rings and documented ring warranty
            DAMCON = {1.00, 1.00},
            DEMCO = {1.00, 1.00},
            DEWULF = {1.00, 1.00},
            EINBOECK = {1.05, 1.10},
            ELHO = {1.00, 1.00},
            ELMERSMFG = {1.00, 1.00},
            FARESIN = {1.00, 1.00},
            FARMAX = {1.00, 1.00},
            FARMET = {1.05, 1.05},
            FARMTECH = {1.00, 1.00},
            FLIEGL = {1.00, 1.10},
            FUHRMANN = {1.00, 1.00},
            GERINGHOFF = {1.05, 1.05},
            GESSNER = {1.00, 1.00},
            GOEWEIL = {1.10, 1.00}, -- G-1 F125 reinforced rollers and combined baling/wrapping assemblies
            GORENC = {1.00, 1.00},
            GREATPLAINS = {1.00, 1.10},
            GRIMME = {1.05, 1.00},
            HARDI = {1.00, 1.05},
            HAUER = {1.05, 1.05},
            HAWE = {1.00, 1.00},
            HEIZOMAT = {1.00, 1.00},
            HOLARAS = {1.00, 1.00},
            HORSCH = {1.15, 1.05}, -- Tiger MT TerraGrip overload protection and interchangeable points
            JMMANUFACTURING = {1.00, 1.00},
            KAWECO = {1.00, 1.00},
            KEMPER = {1.00, 1.05},
            KINGSTON = {1.00, 1.00},
            KINZE = {1.00, 1.05},
            KNOCHE = {1.00, 1.05},
            KOCKERLING = {1.00, 1.05},
            KOLLER = {1.00, 1.00},
            KOTTE = {1.00, 1.00},
            KRAMPE = {1.00, 1.05},
            KROEGER = {1.00, 1.00},
            KRONETRAILER = {1.00, 1.00},
            KUHN = {1.10, 1.10}, -- GMD heat-treated discs, FAST-FIT knives and MyKUHN parts diagrams
            KVERNELAND = {1.15, 1.10}, -- Heat-treated plough steel and Quick-Fit shares
            LACOTEC = {1.00, 1.00},
            LEMKEN = {1.15, 1.10}, -- Koralin overload protection and Juwel replaceable plough bodies
            LODEKING = {1.00, 1.00},
            MACDON = {1.10, 1.05},
            MAGSI = {1.00, 1.00},
            MCCORMACK = {1.00, 1.00},
            MZURI = {1.00, 1.00},
            NARDI = {1.00, 1.00},
            NOVAG = {1.00, 0.95}, -- T-ForcePlus integrated pneumatic, hydraulic and control systems
            OXBO = {1.00, 1.00},
            PALADIN = {1.00, 1.00},
            PFANZELT = {1.00, 1.00},
            PITTSTRAILERS = {1.00, 1.00},
            POETTINGER = {1.10, 1.10}, -- TERRADISC protected bearings and online spare parts catalogue
            PRINOTH = {1.00, 1.00},
            PROVITIS = {1.00, 1.00},
            QUICKE = {1.00, 1.05},
            REITER = {1.00, 1.00},
            RIEDLER = {1.00, 1.00},
            RISUTEC = {1.00, 1.00},
            RUDOLPH = {1.00, 1.00},
            SALEK = {1.00, 1.05},
            SAMASZ = {1.05, 1.10},
            SAMSONAGRO = {1.00, 1.00},
            SCHUITEMAKER = {1.00, 1.05},
            SCHWARZMUELLER = {1.00, 1.00},
            SILOKING = {1.00, 1.00},
            SIP = {1.00, 1.00},
            SOLA = {1.00, 1.00},
            STEMA = {1.00, 1.00},
            STREUMASTER = {1.00, 1.00},
            SUMMERSMFG = {1.05, 1.10},
            TAJFUN = {1.00, 1.00},
            TENWINKEL = {1.00, 1.00},
            THUNDERCREEK = {1.00, 1.00},
            TMCCANCELA = {1.00, 1.00},
            TREFFLER = {1.05, 1.05},
            TT = {1.00, 1.00},
            UNIA = {1.00, 1.05},
            VAEDERSTAD = {1.15, 1.10}, -- Carrier disc breakage warranty and QuickChange points
            VERMEER = {1.05, 1.10}, -- TM1410 Quick-Clip blades and Quick-Change shear rings
            WALKABOUT = {1.00, 1.00},
            WESTTECH = {1.00, 1.00},
            WIFO = {1.00, 1.00},
            WILSON = {1.00, 1.00},
            ZUNHAMMER = {1.00, 1.05},

            -- Attachable equipment in the installed official packs. Brand keys follow
            -- GIANTS' equipment lists and the corresponding game brand assets.
            AGRISPREAD = {1.00, 1.00},
            BRESSELUNDLADE = {1.00, 1.00},
            BUNNING = {1.05, 1.00},
            DAMMANN = {1.00, 1.00},
            EVERSAGRO = {1.00, 1.00},
            GEA = {1.00, 1.00},
            MONOSEM = {1.00, 1.05},
            SALFORD = {1.05, 1.05},
            SCHOUTEN = {1.00, 1.00},
            SKYAGRICULTURE = {1.00, 1.00},
            TROUTRIVER = {1.00, 1.00},
            VREDO = {1.00, 1.05},

            LIZARD = {1.00, 1.00},
            GIANTS = {1.00, 1.00},
            NONE = {1.00, 1.00}
        },

        -- Size grade (S/M/L) of the air filter and the battery. Both are sold as
        -- fixed-size parts, so a vehicle accepts only its own grade. Resolution
        -- order: vehicle XML override, store category, vehicle type, tractor
        -- engine power (mod categories only), DEFAULT_GRADE.
        CONSUMABLE_GRADES = {
            GRADES = {"S", "M", "L"},
            DEFAULT_GRADE = "S",

            -- Store category names are compared case-insensitively.
            STORE_CATEGORIES = {
                tractorsS = "S",
                tractorsM = "M",
                tractorsL = "L",

                cars = "S",
                frontLoaderVehicles = "S",
                skidSteerVehicles = "S",
                forklifts = "S",
                belts = "S",
                miscDrivables = "S",

                teleLoaderVehicles = "M",
                forestryHarvesters = "M",
                forestryForwarders = "M",
                forestryMisc = "M",
                sprayers = "M",
                mowers = "M",
                balersRound = "M",
                forageMixers = "M",
                woodChippers = "M",
                ricePlanters = "M",
                riceHarvesters = "M",
                grapeHarvesters = "M",
                oliveHarvesters = "M",
                vegetableHarvesters = "M",
                greenBeanHarvesters = "M",
                peaHarvesters = "M",
                spinachHarvesters = "M",

                trucks = "L",
                harvesters = "L",
                forageHarvesters = "L",
                beetHarvesters = "L",
                potatoHarvesting = "L",
                cottonHarvesters = "L",
                sugarcaneHarvesters = "L",
                beetLoading = "L",
                slurryTanks = "L",
                wheelLoaderVehicles = "L",
                forestryExcavators = "L"
            },

            -- Used when no store category matched (mod categories).
            VEHICLE_TYPES = {
                truck = "L",
                combineDrivable = "L",
                combineCutter = "L",
                combineCutterFruitPreparer = "L",
                cottonHarvester = "L",
                car = "S",
                carFillable = "S",
                motorbike = "S"
            },

            -- Tractors in a mod category are graded by peak engine power (hp):
            -- below M_MIN_HP is S, below L_MIN_HP is M, the rest is L.
            TRACTOR_TYPES = {
                tractor = true,
                tractorReverseDriving = true,
                tractorForestry = true
            },
            TRACTOR_M_MIN_HP = 140,
            TRACTOR_L_MIN_HP = 320
        }
    },

-- ==========================================================
--                       BREAKDOWNS
-- ==========================================================

    BREAKDOWNS = {
        -- Quantizes post-curve severity only; activation thresholds still use raw progress.
        EFFECT_SEVERITY_STEP = 0.05,
        BREAKDOWN_PROGRESS_SYNC_STEP = 0.0025,
        -- Breakdown progression scales with 100% / component condition, capped here.
        BREAKDOWN_CONDITION_RATE_MULTIPLIER_MAX = 5.0,
        CONCURRENT_BREAKDOWN_LIMIT_PER_VEHICLE = 15,
        -- Smoke of a failure starts at 0.15 and stays above its own wear smoke.
        -- All smoke sources blend by intensity with the base exhaust; the
        -- amount follows the strongest one (see EXHAUST_SMOKE).
        CYLINDER_PISTON_CRANKTRAIN_FAILURE = {
            EXHAUST = {
                INTENSITY = { min = 0.15, max = 0.75 },
                COLOR = { min = 0.6, max = 1.0 },
                LIFESPAN = { min = 1.4, max = 2.0 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            }
        },
        CYLINDER_HEAD_VALVE_TRAIN_FAILURE = {
            EXHAUST = {
                INTENSITY = { min = 0.15, max = 0.6 },
                COLOR = { min = 0.5, max = 0.9 },
                LIFESPAN = { min = 1.2, max = 2.0 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            }
        },
        TURBOCHARGER_FAILURE = {
            EXHAUST = {
                INTENSITY = { min = 0.15, max = 0.75 },
                COLOR = { min = 0.6, max = 1.0 },
                LIFESPAN = { min = 1.4, max = 2.0 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 2
            }
        },
        INJECTOR_SET_FAILURE = {
            EXHAUST = {
                INTENSITY = { min = 0.15, max = 0.7 },
                COLOR = { min = 0.5, max = 0.95 },
                LIFESPAN = { min = 1.2, max = 2.0 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 3
            }
        }
    },

-- ==========================================================
--                  VEHICLE PERFORMANCE
-- ==========================================================

    VEHICLE_PERFORMANCE = {
        -- Rebuild cached motor properties only after a meaningful scale change.
        MOTOR_SCALE_STEP = 0.01,
        TURBO_WHISTLE_VOLUME_SCALE = 0.5,
        -- Protective body treatment: the resolved effect value reduces the
        -- paint wear rate by this fraction, so value 1.0 means paint degrades
        -- ten times slower (multiplier 0.1).
        PAINT_WEAR_REDUCTION = 0.9,

        IMPLEMENT_EFFECTS = {
            MIN_SPEED_LIMIT_FACTOR = 0.20,
            WORK_AREA_SKIP = {
                DEFAULT_MODE = 0,
                DEFAULT_POS = 0.5,
                DEFAULT_PERIOD_MS = 1400,
                DEFAULT_DURATION_MS = 450,
                MIN_SEGMENT_FRACTION = 0.02,
                FULL_SKIP_THRESHOLD = 0.99,
                COMBINED_STRIP_SCALE = 0.50,
                COMBINED_STRIP_MIN = 0.05,
                COMBINED_STRIP_MAX = 0.85
            },
            SIDE_PULL = {
                DEFAULT_MAX_RATIO = 0.45,
                MIN_SPEED_KMH = 0.5,
                SPEED_RAMP_KMH = 5.0,
                FALLBACK_FORCE_PER_TON_KN = 6.0,
                FALLBACK_MIN_FORCE_KN = 10.0
            }
        },

        -- Independent exhaust puffs: presentation and engine response share
        -- one production effect. Lifespan is seconds; size/rate are multipliers.
        EXHAUST_SMOKE = {
            ENABLED = true,
            FILENAME = "effects/exhaust/exhaustSmoke.i3d",
            LIFESPAN = 3.5,
            SIZE = 1.2,
            RATE = 1.0,
            -- Normal diesel exhaust replaces native smoke when no wear,
            -- warm-up or debug source is active. Keep its complete preset
            -- independent of the legacy user settings above. A dark share
            -- keeps it soot-grey rather than steam-like; LOAD darkens new
            -- puffs with throttle and a sharp pedal rise.
            BASELINE = {
                INTENSITY = 0.18,
                COLOR = 0.4,
                LIFESPAN = 1.0,
                PROFILE = 1,
                LOAD = 0.75
            },
            -- Load darkening at birth moves the mixed color toward COLOR by
            -- load * (throttle and pedal-rise impulse weighted by these shares).
            LOAD_COLOR_THROTTLE_SHARE = 0.6,
            LOAD_COLOR_BURST_SHARE = 0.4,
            -- Source weight = intensity ^ exponent when blending colors,
            -- lifespans and load darkening of all active smoke sources.
            COLOR_MIX_EXPONENT = 2,
            -- Lifespan of an explicit console preset that omits it.
            PRESET_LIFESPAN = 1.0,
            -- Normal smoke color. Effect color 0..1 blends from it to the
            -- profile's full color (dark: maximally black).
            STOCK_COLOR = { 0.56, 0.55, 0.53 },
            TUNING = {
                LIFESPAN = { min = 1.0, max = 6.0, step = 0.1 },
                SIZE = { min = 0.5, max = 2.0, step = 0.1 },
                RATE = { min = 0.5, max = 2.0, step = 0.1 }
            },
            -- Pool and emission budgets are calibrated to this lifetime at 100% rate.
            POOL_REFERENCE_LIFESPAN = 3.5,
            MAX_LIFESPAN = 8.0,
            MAX_SIZE = 3.0,
            MAX_RATE = 3.0,
            THROTTLE_EMISSION = 2.0,
            THROTTLE_EMISSION_EXPONENT = 1.25,
            BURST_EMISSION = 1.10,
            THROTTLE_DEADZONE = 0.05,
            BURST_RISE_PER_SECOND = 2.0,
            BURST_DECAY_MS = 650,
            EMISSION_RISE_MS = 100,
            EMISSION_FALL_MS = 300,
            -- The starter release sets the onset. Only the exhaust tail is local.
            STARTUP_BURST_HOLD_MS = 400,
            STARTUP_BURST_FADE_MS = 600,
            -- Tint only newly emitted exhaust during the successful catch.
            -- A clean, quick start barely darkens the exhaust. Longer cranks
            -- approach a bounded peak. Above 1 only density and size grow.
            STARTUP_SOOT = {
                MECHANICAL = 1.0, ELECTRONIC = 0.42,
                -- Road diesels without a filter. Electronic cars have no
                -- clean-start puff until cranking exceeds BOOST_START_MS.
                MECHANICAL_TRUCK = 0.65, ELECTRONIC_TRUCK = 0.12, ELECTRONIC_CAR = 0.045,
                QUICK = 0.18, LONG = 1.85, BUILD_MS = 9500, BUILD_EXPONENT = 1.55,
                MIN_JET_SHARE = 0.32,
                INJECTOR_GAIN = 0.45, RESTRICTION_GAIN = 0.55,
                OPACITY_GAIN = 1.10, SIZE_GAIN = 0.22,
                -- Blend to a denser, slightly larger unfiltered jet after sustained
                -- cranking. Keep the original gains for ordinary starts.
                BOOST_START_MS = 3000, BOOST_FULL_MS = 20000,
                LONG_OPACITY_GAIN = 2.10, LONG_SIZE_GAIN = 0.30,
                -- Accent in coldStartCatch.ogg, in unpitched clip time.
                CATCH_AT_MS = 1491
            },
            -- Visual fuel delivery only. The existing hard-start wear threshold
            -- leads into the same quadratic progression as a pump breakdown.
            CRANK_FUEL = {
                WORN_PUMP_SHARE = 0.80,
                PREVIEW_PUMP_SHARE = 0.62,
                NO_COMPRESSION_RATE_GAIN = 1.8
            },
            -- White fuel mist before native STARTING. Each firing adds a
            -- leading puff and a short pressure pulse across the active pipes.
            COLD_CRANK = {
                ENABLED = true,
                RATE = 5,
                FROST_RATE = 9,
                FULL_EFFECT_C = -25,
                SIZE = 0.85,
                LIFESPAN_MS = 1600,
                EXIT_SPEED_MPS = 1.35,
                FIRING_SPEED_GAIN_MPS = 4.0,
                FIRING_EXTRA_PUFFS = 4.5,
                FIRING_DURATION_MS = 110,
                -- Attack time in the unpitched coldStartCatch.ogg (ms) and
                -- relative jet strength. Follow its accents and fading tail.
                CATCH_STROKES = {
                    {15, 0.95}, {145, 0.80}, {272, 0.93}, {392, 0.93},
                    {499, 0.75}, {606, 0.95}, {706, 0.88}, {802, 0.70},
                    {901, 0.75}, {991, 0.72}, {1076, 0.61}, {1164, 0.65},
                    {1246, 0.57}, {1332, 0.46}, {1411, 0.50}, {1491, 0.45},
                    {1572, 0.32}, {1646, 0.36}, {1728, 0.31}, {1796, 0.24},
                    {1871, 0.25}, {1945, 0.23}, {2014, 0.19}, {2081, 0.23}
                }
            },
            -- A prolonged fueled crank leaves a thin haze even between strokes.
            -- The firing schedule adds faster, denser jets on top of it.
            WARM_CRANK = {
                ENABLED = true,
                HAZE_DELAY_MS = 1200, HAZE_RISE_MS = 900,
                HAZE_RATE = 3.5, HAZE_OPACITY_SCALE = 0.55,
                CATCH_HAZE_GAIN = 0.45,
                SIZE = 0.68, LIFESPAN_MS = 1050,
                EXIT_SPEED_MPS = 1.15, FIRING_SPEED_GAIN_MPS = 3.2,
                FIRING_EXTRA_PUFFS = 3.5, FIRING_DURATION_MS = 95,
                HOT_C = 80, COOL_DENSITY_GAIN = 0.35, COOL_WHITE_GAIN = 0.15,
                WHITE_SHARE = 0.42,
                INJECTOR_DENSITY = 1.25, INJECTOR_WHITE_GAIN = -0.13,
                COMPRESSION_DENSITY = 1.60, COMPRESSION_WHITE_GAIN = 0.34,
                MAX_DENSITY = 2.2
            },
            PULSE_HZ_PER_RPM = 0.008,
            PULSE_MIN_HZ = 5,
            PULSE_MAX_HZ = 24,
            POOL_LIMIT = 640,
            MAX_NEW_SLOTS_PER_FRAME = 6,
            MAX_BIRTHS_PER_FRAME = 12,
            MAX_SPAWN_RATE = 192,
            MAX_EMISSION_GAP_MS = 250,
            MAX_SOURCE_STEP_M = 12,
            MAX_SOURCE_SPEED_MPS = 60,
            -- Bound changes of the pose-derived velocity on clients without
            -- authoritative body physics; single-frame pose jumps are not wind.
            MAX_MOTION_ACCEL_MPS2 = 12,
            IDLE_RATE = 22,
            DEMAND_RATE = 72,
            IDLE_PULSE_DEPTH = 0.12,
            DEMAND_PULSE_DEPTH = 0.35,
            BIRTH_TIME_ITERATIONS = 9,
            EXIT_SPEED_MPS = 2.7,
            THROTTLE_SPEED_GAIN = 1.2,
            -- Hold the launch direction before drag takes over. Birth-time
            -- variation lets stronger puffs overtake slower, rolling ones.
            JET_HOLD_SECONDS = 0.011667,
            THROTTLE_JET_HOLD_SECONDS = 0.06,
            JET_SPEED_VARIATION = 0.22,
            -- Small per-puff cone around the actual outlet direction.
            JET_SPREAD_DEGREES = 3,
            JET_DECAY_SECONDS = 0.14,
            JET_DECAY_VARIATION = 0.45,
            MOTION_DECAY_SECONDS = 1.8,
            THROTTLE_MOTION_DECAY_GAIN = 0.30,
            RISE_SPEED_MPS = 0.65,
            RISE_DELAY_SECONDS = 0.6,
            DRIFT_SPEED_MPS = 0.10,
            DRIFT_DELAY_SECONDS = 0.8,
            -- Independent smooth eddies develop behind the straight jet.
            CURL_RADIUS_M = 0.06,
            THROTTLE_CURL_RADIUS_M = 0.26,
            CURL_DELAY_SECONDS = 0.04,
            CURL_RAMP_SECONDS = 0.45,
            CURL_FREQUENCY_HZ = 0.65,
            CURL_FREQUENCY_VARIATION = 0.30,
            CURL_VERTICAL_SHARE = 0.45,
            START_SIZE_M = 0.18,
            THROTTLE_SIZE_GAIN = 0.55,
            GROWTH_MPS = 0.46,
            GROWTH_VARIATION = 0.18,
            OUTLET_OFFSET_M = 0.025,
            COLOR = { 0.025, 0.025, 0.028 },
            -- Stable numeric IDs travel in the debug effect's metadata. Dark
            -- uses COLOR above, preserving existing manual RGB adjustments.
            PROFILES = {
                { NAME = "dark" },
                { NAME = "blue", COLOR = { 0.24, 0.29, 0.38 } },
                { NAME = "white", COLOR = { 0.85, 0.85, 0.85 } }
            },
            -- Birth opacity of every puff, independent of effect intensity.
            -- Darkness comes from color, the amount of smoke from intensity.
            OPACITY = 0.05,
            -- Effect intensity -> {intensity, puff rate, puff size}
            -- multipliers, linearly interpolated. Intensity 0 emits nothing.
            INTENSITY_AMOUNT_CURVE = {
                { 0, 0.25, 0.8 },
                { 0.5, 1.0, 1.15 },
                { 1, 2.0, 1.5 }
            },
            THROTTLE_OPACITY_GAIN = 1.0,
            FADE_IN_MS = 45,
            FADE_OUT_SHARE = 0.45,
            ALPHA_EPSILON = 0.002,
            RENDERER_LIFESPAN_MS = 10000
        },

        -- Engine performance scale bounds. Failures pull the multiplier down,
        -- performance firmware raises it, and the final scale is always taken
        -- from the factory torque curve, never written into it.
        ENGINE_TORQUE_MODIFIER_MAX = 0.25,
        MOTOR_SCALE_MIN = 0.2,
        MOTOR_SCALE_MAX = 1.25,

        -- Engine firmware presets used by the ENGINE_POWER_FIRMWARE and
        -- ENGINE_ECONOMY_FIRMWARE states. Torque and fuel values are relative
        -- scale changes, MAX_HEAT_MODIFIER is added to the engine heat ceiling
        -- and WEAR_RATE_MODIFIER multiplies the wear rate of the combustion
        -- engine components only.
        ENGINE_FIRMWARE = {
            POWER = {
                TORQUE_MODIFIER = 0.10,
                FUEL_CONSUMPTION_MODIFIER = 0.10,
                MAX_HEAT_MODIFIER = 0.05,
                WEAR_RATE_MODIFIER = 1.15
            },
            ECONOMY = {
                TORQUE_MODIFIER = -0.05,
                FUEL_CONSUMPTION_MODIFIER = -0.15,
                WEAR_RATE_MODIFIER = 0.90
            }
        },

        -- Generic effective-ratio tuning. The effect value is the signed ratio
        -- change at full effect (0.12 = +12 %, -0.08 = -8 %), speed is the
        -- km/h threshold where it starts to act, above selects whether it acts
        -- above (1) or below (0) the threshold, span is the km/h transition to
        -- the full value and maxSpeed/maxSpeedLimit optionally lift the
        -- electronic forward limit. These keys are the defaults for missing
        -- optional parameters and the safety clamp of the final multiplier.
        TRANSMISSION_RATIO_DEFAULT_SPEED = 20,
        TRANSMISSION_RATIO_DEFAULT_SPAN = 10,
        TRANSMISSION_RATIO_MAX_SPEED_INCREASE_LIMIT = 5,
        TRANSMISSION_RATIO_FACTOR_MIN = 0.50,
        TRANSMISSION_RATIO_FACTOR_MAX = 2.00
    },

-- ==========================================================
--                      RUNTIME STATES
-- ==========================================================

    RUNTIME_STATES = {
        -- A state activates above ACTIVATION_THRESHOLD and only releases below
        -- DEACTIVATION_THRESHOLD, so noisy telemetry cannot flip it every tick.
        ACTIVATION_THRESHOLD = 0.01,
        DEACTIVATION_THRESHOLD = 0.001,
        SMOOTHING_RATES = {
            INSUFFICIENT_AIR_SUPPLY = 0.5,
            INSUFFICIENT_FUEL_SUPPLY = 0.5,
            OVERHEAT_PROTECTION = 0.3,
            LOW_ENGINE_LUBRICATION = 0.3,
            LOW_HYDRAULIC_LUBRICATION = 0.3,
            LOW_SEPARATE_HYDRAULIC_LUBRICATION = 0.3,
            MOTOR_OIL_OVERFILL = 0.3,
            TRANSMISSION_OIL_OVERFILL = 0.3,
            SHARED_OIL_OVERFILL = 0.3
        },
        COLD_ENGINE = {
            -- Shared temperature grid, +5 through -30 C. Only timed
            -- compatibility starts use SECONDS and the duration multiplier.
            DIESEL_THRESHOLD_C = 5,
            STEP_C = 5,
            SECONDS = {0, 1, 4, 9, 15, 22, 40, 72},
            MECHANICAL_DIESEL_MULTIPLIER = 1.5,
            DURATION_VARIATION = 0.20,
            -- Retain cylinder heat on shutdown and interrupted cranks. Only
            -- interrupted cranks also retain soot. Both decay in mission time.
            RETRY_RETAINED_SHARE = 0.80,
            RETRY_HALF_LIFE_SECONDS = 60,
            -- Firing timing also drives cold exhaust. ENABLED controls only
            -- the audio layer, independently of the smoke settings.
            FIRING_SOUND = {
                ENABLED = true,
                VOLUME = 0.92,
                PITCH_VARIATION = 0.11,
                STARTER_PITCH_LIFT = 0.18,
                RISE_MS = 35,
                FALL_MS = 280,
                -- Share of the full crank, including retained progress on retries.
                -- Early firings are single strokes until this window ends.
                FIRST_MIN_SHARE = 0.30,
                FIRST_MAX_SHARE = 0.48,
                EARLY_GAP_MS = 3700,
                LATE_GAP_MS = 660,
                BURST_SPACING_MS = 145,
                FINAL_MS = 2100,
                -- Close the last gaps before the recorded firing roll takes
                -- over. Its gain is relative to the individual firing cues.
                CATCH_RUN_MS = 750,
                CATCH_VOLUME = 1,
                MIN_CRANK_MS = 650
            },
            WEAR_START = 0.60,
            MAX_WEAR_INCREASE = 0.80,
            -- Preserve the previous cold penalty on other/unknown fuel types.
            OTHER_THRESHOLD_C = -10,
            OTHER_SECONDS_PER_DEGREE = 0.5,
            OTHER_PROGRESS_SPAN_C = 20
        },
        -- General warm-up state, independent of the cold start state.
        -- Engine coldness runs from 1 at/below FULL_EFFECT_TEMPERATURE to 0 at
        -- the end temperature, including while parked. Cold air makes the
        -- white exhaust (unburnt fuel and condensing water) denser and longer:
        -- it scales the progress from WARM_AIR_SHARE at AIR_WARM_TEMPERATURE
        -- up to 1 at AIR_COLD_TEMPERATURE and moves the end from
        -- END_TEMPERATURE up to FROST_END_TEMPERATURE.
        ENGINE_WARMUP = {
            FULL_EFFECT_TEMPERATURE = 0,
            END_TEMPERATURE = 50,
            FROST_END_TEMPERATURE = 70,
            AIR_WARM_TEMPERATURE = 20,
            AIR_COLD_TEMPERATURE = -15,
            WARM_AIR_SHARE = 0.45,
            DEFAULT_AIR_TEMPERATURE = 15,
            EXHAUST = {
                INTENSITY = { min = 0.05, max = 0.6 },
                COLOR = { min = 0.35, max = 0.9 },
                LIFESPAN = { min = 1.0, max = 2.0 },
                LOAD = { min = 0, max = 0 },
                PROFILE = 3
            }
        },
        INSUFFICIENT_AIR_SUPPLY = {
            EXHAUST = {
                INTENSITY = { min = 0.05, max = 0.85 },
                COLOR = { min = 0.5, max = 0.85 },
                LIFESPAN = { min = 1.2, max = 2.0 },
                LOAD = { min = 0.6, max = 1.0 },
                PROFILE = 1
            }
        },
        OVERHEAT_PROTECTION = {
            ACTIVATION_TEMPERATURE = 105,
            DEACTIVATION_TEMPERATURE = 100,
            TEMPERATURE_SPAN = 25,
            ENGINE_STOP_PROGRESS = 0.75,
            HOLD_PROGRESS = 0.05
        },
        LOW_ENGINE_LUBRICATION = {
            -- Engine lubrication state below this value starts the state.
            LUBRICATION_THRESHOLD = 0.5
        },
        -- Motor oil above MAX: from START_LEVEL to the overfill ceiling every
        -- effect grows quadratically to the value below (at the ceiling).
        MOTOR_OIL_OVERFILL = {
            START_LEVEL = 1.05,
            -- Extra oil burn (+1000%): from the ceiling the excess burns off to
            -- ~1.10 in about 2-3 engine hours of work at the default wear speed.
            OIL_CONSUMPTION = 10.0,
            -- Foamed oil: engine lubrication 1.0 -> 0.65 (the oil lamp stays off,
            -- engine parts wear faster through the lubrication factor).
            LUBRICATION_LOSS = -0.35,
            TORQUE = -0.05,
            FUEL_CONSUMPTION = 0.06,
            -- Blue-grey smoke of burning oil, denser under load.
            EXHAUST = {
                INTENSITY = { min = 0.02, max = 0.55 },
                COLOR = { min = 0.6, max = 0.9 },
                LIFESPAN = { min = 1.4, max = 2.4 },
                LOAD = { min = 0.2, max = 0.5 },
                PROFILE = 2
            }
        },
        -- Transmission (UTTO) oil above MAX: the gears whip the excess into foam.
        -- From START_LEVEL to the overfill ceiling every effect grows
        -- quadratically to the value below (at the ceiling).
        TRANSMISSION_OIL_OVERFILL = {
            START_LEVEL = 1.05,
            -- Excess pushed out through the breather and seals, level per wear
            -- interval at the ceiling (ADS_Consumables): from the ceiling to ~1.15
            -- in about an engine hour, to ~1.10 in about three (default wear).
            EXPULSION_RATE = 1.0,
            -- Foamed oil: transmission lubrication 1.0 -> 0.7 (above the 0.5 of
            -- LOW_HYDRAULIC_LUBRICATION, parts wear faster through the lubrication factor).
            LUBRICATION_LOSS = 0.3,
            -- Share of the transmission's bad-lubrication extra heat
            -- (THERMAL.TRANSMISSION.*_BAD_LUBRICATION_EXTRA_HEAT).
            HEAT_SHARE = 0.5,
            TORQUE = -0.03,
            FUEL_CONSUMPTION = 0.03
        },
        -- Shared circuit: the UTTO feeds the transmission and the work hydraulics,
        -- so an overfill brings both sets of effects. Transmission part as
        -- TRANSMISSION_OIL_OVERFILL (heat, power, fuel, expulsion), hydraulic part
        -- as CONSUMABLES.HVLP_OIL_OVERFILL (aerated oil: slower hydraulics, heat;
        -- extra expulsion with hydraulic work). One oil, one lubrication level:
        -- it loses the larger of the two LUBRICATION_LOSS values.
        SHARED_OIL_OVERFILL = {
            START_LEVEL = 1.05
        },
        LOW_HYDRAULIC_LUBRICATION = {
            -- Transmission/hydraulic lubrication state below this value starts the state.
            LUBRICATION_THRESHOLD = 0.5
        },
        LOW_SEPARATE_HYDRAULIC_LUBRICATION = {
            -- Separate hydraulic oil lubrication state below this value starts the state.
            LUBRICATION_THRESHOLD = 0.5
        }
    },

-- ==========================================================
--                        AI WORKER
-- ==========================================================

    AI_WORKER = {
        ENABLED = true,
        CONTRACT_VEHICLE_PROTECTION = false,
        PID = {
            MIN_SPEED = 3.0,
            MAX_REDUCTION = 16.0,
            TARGET_STRESS = 0.30,
            DEADBAND = 0.03,
            LOAD_START = 0.8,
            LOAD_FULL = 0.95,
            ENGINE_TEMP_START = 92.0,
            ENGINE_TEMP_FULL = 99.0,
            TRANS_TEMP_START = 92.0,
            TRANS_TEMP_FULL = 99.0,
            WEIGHT_LOAD = 0.50,
            WEIGHT_ENGINE_TEMP = 0.25,
            WEIGHT_TRANS_TEMP = 0.25,
            FILTER_TAU = 0.7,
            KP = 4.5,
            KI = 0.8,
            KD = 0.45,
            MAX_INTEGRAL = 3.0,
            REDUCTION_RATE_DOWN = 8.0,
            RECOVERY_RATE_UP = 2.5,
            APPLY_INTERVAL_MS = 180,
            MIN_APPLY_DELTA = 0.2,
            EMERGENCY_ENGINE_TEMP = 105.0,
            EMERGENCY_TRANS_TEMP = 105.0
        },
        -- Optional self-service by the hired worker (vanilla helper,
        -- Courseplay, AutoDrive): at the start of a shift and whenever a
        -- value crosses its threshold during work the worker greases the
        -- points with the recommended grease (paid at the cartridge price per
        -- gram), blows out the removable air-filter clogging and the radiator
        -- with the air intakes (by the reversible fan when installed).
        -- Contract vehicles are serviced free of charge.
        SELF_SERVICE = {
            ENABLED = true,
            -- A lubrication point below this level is greased to full.
            LUBRICATION_LEVEL = 0.80,
            -- Removable air-filter clogging (above the permanent part) above
            -- this share is blown out.
            AIR_FILTER_CLOGGING = 0.30,
            -- Radiator or air-intake clogging above this is blown out.
            RADIATOR_CLOGGING = 0.30
        },
        -- Optional refusal of a poorly maintained vehicle: the worker does
        -- not start, or stops during work, when a consumable violates the
        -- operating thresholds of warranty and leasing
        -- (MAINTENANCE.CONDITION_MONITOR via ADS_Consumables.getMaintenanceCondition).
        -- Contract vehicles are never refused.
        REFUSAL = {
            ENABLED = true
        },
        -- Simulation ms between self-service and refusal checks during
        -- work, accumulated in the distributed vehicle cycle (adsUpdate).
        SHIFT_CHECK_INTERVAL_MS = 5000
    },

-- ==========================================================
--                      CONSUMABLES
-- ==========================================================

    HEADER_SERVICE = {
        -- Operating hours at standard load and the default global wear speed.
        GREASE_INTERVAL_HOURS = 2.5,
        GREASE_ROTATION = 0.45,
        GREASE_SPEED = 0.20,
        GREASE_LOAD = 0.80,
        -- PICK UP 300 / N3003: 4.37 L/m² of grass raked from 9.7 m at 15 km/h ≈ 177 L/s.
        -- Reference for the grease curve, not a limit on harvested volume.
        PICKUP_FULL_LOAD_LPS = 180,
        OIL_DEFICIT_THRESHOLD = 0.70,
        GEAR_OIL_INTERVAL_HOURS = 22,
        HYDRAULIC_OIL_INTERVAL_HOURS = 30,
        HYDRAULIC_FILTER_INTERVAL_HOURS = 25,
        HYDRAULIC_OIL_FILTER_BYPASS_WEAR = 0.35,
        GEAR_OIL_QUALITY_MULTIPLIERS = {LIZARD = 1.10, ORIGINAL = 1, PREMIUM = 0.85},
        HYDRAULIC_LEAK_LOSS_PER_RATE = 0.00015 -- Litres per second per hydraulic leak rate point.
    },

    CONSUMABLES = {
        -- Workshop top-up is available only below this fluid level.
        FLUID_TOP_UP_MAX_LEVEL = 0.90,

        -- 1.0 is the MAX mark. A manual refill (canister, oil gun) can overfill
        -- oils and coolant up to this level; whatever is poured beyond it spills.
        FLUID_OVERFILL_MAX_LEVEL = 1.25,

        -- A completed workshop fluid service settles in this band instead of
        -- exactly 1.0, so a serviced unit never reports a perfect level.
        -- Top-ups are still billed up to the nominal full level.
        FLUID_SERVICE_LEVEL_MIN = 0.96,
        FLUID_SERVICE_LEVEL_MAX = 0.99,

        -- A manual refill after a full drain counts as a completed fluid change
        -- once the level reaches this threshold (matching the normal level band).
        MANUAL_FLUID_REPLACEMENT_MIN_LEVEL = 0.85,

        -- Starting fluid levels before loading saved values or generating an ownership history.
        INITIAL_CONDITION = {
            FLUID_LEVEL_MIN = 0.87,
            FLUID_LEVEL_MAX = 0.97
        },

        -- Burn rises linearly to the reference load, then quadratically
        -- through full load. Only the load contribution to burn is capped.
        MOTOR_OIL_BURN_RATE = 0.08,
        MOTOR_OIL_BURN_NO_LOAD_MULTIPLIER = 0.40,
        MOTOR_OIL_BURN_REFERENCE_LOAD = 0.60,
        MOTOR_OIL_BURN_MAX_LOAD = 1.15,
        -- Tuned so that Lizard oil reaches the bad-quality threshold after
        -- about 5 hours of light work (Original ~5.4 h, Premium ~6 h) with a
        -- working oil filter, which holds back all contamination.
        MOTOR_OIL_QUALITY_DEGRADATION_RATE = 0.46,
        -- Contamination generated per interval: it loads the oil filter and
        -- reaches the oil only past the filter (bypass, missing filter).
        MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE = 0.52,
        MOTOR_OIL_OVERLOAD_FACTOR = 0.5,
        MOTOR_OIL_OVERHEAT_FACTOR = 1.0,
        MOTOR_OIL_OVERLOAD_THRESHOLD = 0.85,
        MOTOR_OIL_OVERLOAD_REFERENCE = 1.05, -- Unit strength of the overload curve, not a cap.
        MOTOR_OIL_OVERHEAT_THRESHOLD = 95,
        MOTOR_OIL_BAD_LUBRICATION_THRESHOLD = 0.5,
        DIPSTICK_MIN_LEVEL = 0.80,
        DIPSTICK_NEAR_MIN_LEVEL = 0.85,
        MOTOR_OIL_LOW_LEVEL_THRESHOLD = 0.75,
        MOTOR_OIL_NEAR_MIN_LEVEL = 0.80,
        MOTOR_OIL_LEVEL_WARNING = 0.69,
        MOTOR_OIL_LEVEL_CRITICAL = 0.35,
        MOTOR_OIL_BAD_QUALITY_THRESHOLD = 0.5,

        -- Pressure at the minimum for current RPM gives 50% lubrication.
        -- The pickup curve is independent of the service mark on the dipstick.
        MOTOR_OIL_PRESSURE = {
            FULL_PROTECTION_RATIO = 1.4,
            STARTUP_IDLE_RATIO = 0.90,
            STARTUP_LIMIT_MS = 2000,
            CRITICAL_RATIO = 0.50,
            KNOCK_RATIO = 0.60,
            SEIZURE_RATE_PER_MINUTE = 0.27,
            SEIZURE_EXPONENT = 2.5,
            SEIZURE_BASE_LOAD_SHARE = 0.25,
            MAX_LOAD = 1.15,
            WARM_IDLE_BAR = 1.5,
            WARM_RATED_BAR = 3.5,
            MIN_IDLE_BAR = 1.0,
            MIN_RATED_BAR = 2.5,
            RELIEF_BAR = 6.0,
            COLD_C = 0,
            WARM_C = 90,
            HOT_C = 120,
            COLD_MULTIPLIER = 3.4,
            HOT_MULTIPLIER = 0.65,
            FULL_PICKUP_LEVEL = 0.80,
            -- Failure starts at the delivery loss of a fully worn pump.
            PUMP_INITIAL_LOSS = 0.20,
            PUMP_PARTIAL_LOSS = 0.75,
            PUMP_COLLAPSE_START = 0.80,
        },

        -- Motor oil tiers. QUALITY_DEGRADATION_MULTIPLIER is the ageing of the
        -- oil in light work; STRESS_SENSITIVITY scales how much engine load and
        -- heat above the thresholds accelerate ageing and burn-off. Cheap oil
        -- is close to Original in light work and breaks down under heavy work,
        -- Premium hardly reacts to it.
        -- ENGINE_STRESS_FACTORS scale the listed wear factors of every component
        -- lubricated by the engine oil (ADS_Components, components that wear
        -- from engineLubricationDeficit): the oil film protects the engine
        -- under load, heat, lugging and cold starts.
        MOTOR_OIL_TIERS = {
            LIZARD = {
                -- Blend from Original's load response to Lizard's own at full load.
                -- Lizard's temperature penalty applies throughout.
                MATCH_ORIGINAL_BURN_THROUGH_LOAD = 0.80,
                QUALITY_DEGRADATION_MULTIPLIER = 1.05,
                STRESS_SENSITIVITY = 2.5,
                BURN_RATE_MULTIPLIER = 1.15,
                OVERHEAT_THRESHOLD = 90,
                ENGINE_STRESS_FACTORS = {
                    engineLoad = 1.5,
                    engineOverheat = 1.5,
                    lugging = 1.5,
                    coldEngine = 1.3
                }
            },
            ORIGINAL = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.00,
                STRESS_SENSITIVITY = 1.0,
                BURN_RATE_MULTIPLIER = 1.00,
                OVERHEAT_THRESHOLD = 95,
                ENGINE_STRESS_FACTORS = {
                    engineLoad = 1.0,
                    engineOverheat = 1.0,
                    lugging = 1.0,
                    coldEngine = 1.0
                }
            },
            PREMIUM = {
                QUALITY_DEGRADATION_MULTIPLIER = 0.90,
                STRESS_SENSITIVITY = 0.4,
                BURN_RATE_MULTIPLIER = 0.85,
                OVERHEAT_THRESHOLD = 105,
                ENGINE_STRESS_FACTORS = {
                    engineLoad = 0.7,
                    engineOverheat = 0.7,
                    lugging = 0.7,
                    coldEngine = 0.7
                }
            }
        },
        -- Aged oil protects worse: the tier engine stress factors grow linearly
        -- by up to MAXIMUM_INCREASE while the oil quality falls from
        -- FRESH_QUALITY to WORN_QUALITY (below it the lubrication deficit of
        -- the bad oil takes over).
        MOTOR_OIL_ENGINE_STRESS_AGING = {
            FRESH_QUALITY = 1.0,
            WORN_QUALITY = 0.5,
            MAXIMUM_INCREASE = 0.5
        },

        -- Oil filter capacity per tier: each filter reaches ~47% clogging in
        -- one 5 h interval of the work it is rated for (Lizard light work,
        -- Original medium work, Premium heavy work).
        OIL_FILTER_TIERS = {
            LIZARD = {
                CLOGGING_RATE_MULTIPLIER = 0.90,
                BYPASS_FULL_OPEN_CLOGGING = 0.75
            },
            ORIGINAL = {
                CLOGGING_RATE_MULTIPLIER = 0.63,
                BYPASS_FULL_OPEN_CLOGGING = 0.75
            },
            PREMIUM = {
                CLOGGING_RATE_MULTIPLIER = 0.36,
                BYPASS_FULL_OPEN_CLOGGING = 1.0
            }
        },
        -- Below BYPASS_CLOGGING the filter holds back all contamination; above
        -- it the bypass valve opens progressively and is fully open at the
        -- tier's BYPASS_FULL_OPEN_CLOGGING: Lizard and Original at 75%, the
        -- better Premium valve only at full clogging.
        OIL_FILTER_BYPASS_CLOGGING = 0.5,
        -- Combustion soot scales the contamination with the fuel burned:
        -- (BASE + fuel usage ratio) / (BASE + REFERENCE_USAGE_RATIO), 1.0 at
        -- the reference usage of light work.
        MOTOR_OIL_FUEL_CONTAMINATION = {
            BASE = 0.25,
            REFERENCE_USAGE_RATIO = 0.35
        },

        ENGINE_DEPOSITS = {
            MAXIMUM_LEVEL = 1.0,
            FULL_ACCUMULATION_SECONDS = 30 * 60,
            ACCUMULATION_RATE = 1.0,
            IDLE_SPEED_THRESHOLD = 0.5,
            IDLE_LOAD_THRESHOLD = 0.3,
            PASSIVE_RECOVERY_RATE = 3.0,
            BURN_OFF_LOAD_THRESHOLD = 0.6,
            BURN_OFF_RECOVERY_RATE = 10.0,
            MOTOR_OIL_CONTAMINATION_QUALITY_DEGRADATION_MAXIMUM_INCREASE = 1.0,
            TUTORIAL_DEPOSIT_WARNING_SECONDS = 120
        },

        MISSING_AIR_FILTER = {
            ENGINE_DEPOSIT_RATE_MULTIPLIER = 10.0,
            MOTOR_OIL_CONTAMINATION_RATE_MULTIPLIER = 10.0
        },

        -- Clogging per maintenance interval at weighted external source = 1.0
        -- and internal airflow multiplier = 1.0.
        -- The air filter is renewed in the basic service (every interval).
        AIR_FILTER_CLOGGING_RATE = 0.70,
        -- Permanent clogging retains the base rate; removable clogging grows
        -- this many times faster. Effective clogging cannot fall below permanent.
        AIR_FILTER_REMOVABLE_CLOGGING_MULTIPLIER = 2.0,
        -- Fraction of current clogging removed per second from a loose filter.
        AIR_FILTER_CLEANING_SPEED = 0.05,
        -- Installing a filter at or above this clogging keeps replacement history.
        AIR_FILTER_USED_CLOGGING_THRESHOLD = 0.01,
        -- Tier multipliers for air-filter clogging speed.
        AIR_FILTER_TIERS = {
            LIZARD = {
                CLOGGING_RATE_MULTIPLIER = 1.00
            },
            ORIGINAL = {
                CLOGGING_RATE_MULTIPLIER = 0.70
            },
            PREMIUM = {
                CLOGGING_RATE_MULTIPLIER = 0.50
            }
        },
        AIR_INTAKE_CLOGGING_RATE = 1.14,
        RADIATOR_CLOGGING_RATE = 1.26,
        -- Source weights (dust / debris / mud) and internal airflow curves per component.
        -- Effective external source = (dust * DUST + debris * DEBRIS + mud * MUD) ^ SOURCE_EXPONENT;
        -- internal multiplier is clamped to 0..1.
        CLOGGING_COMPONENTS = {
            -- Sublinear response compresses extreme-vs-road spread while keeping 0->0 and 1->1.
            SOURCE_EXPONENT = 0.50,
            -- Sublinear oil-interval scaling for radiator & air intake: keeps 5 h unchanged
            -- while slowing down gently toward realistic ~15 h shift intervals at 500 h oil life.
            EXTERNAL_INTERVAL_EXPONENT = 0.40,
            -- Engine air consumption: rpmRatio * (LOAD_BASE + (1 - LOAD_BASE) * motorLoad).
            ENGINE_AIRFLOW_LOAD_BASE = 0.4,
            -- Air intake internal multiplier: ENGINE_SHARE * engineAirflow + RAM_SHARE * ramAir.
            AIR_INTAKE_ENGINE_SHARE = 0.8,
            AIR_INTAKE_RAM_SHARE = 0.2,
            -- Negative effects threshold (50% clogging).
            EFFECT_THRESHOLD = 0.5,
            RADIATOR = {DUST = 0.25, DEBRIS = 0.50, MUD = 0.25},
            AIR_INTAKE = {DUST = 0.35, DEBRIS = 0.60, MUD = 0.05},
            AIR_FILTER = {DUST = 0.90, DEBRIS = 0.10, MUD = 0.00}
        },

        HYDRAULIC_OIL_BURN_RATE = 0.01,
        -- Tuned so that Lizard oil reaches the bad-quality threshold after
        -- about 20 hours (four intervals, the full service) of light work
        -- with a working filter.
        HYDRAULIC_OIL_QUALITY_DEGRADATION_RATE = 0.119,
        HYDRAULIC_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE = 0.22,
        HYDRAULIC_OIL_OVERLOAD_FACTOR = 0.5,
        HYDRAULIC_OIL_OVERHEAT_FACTOR = 1.0,
        HYDRAULIC_OIL_OVERLOAD_THRESHOLD = 0.85,
        HYDRAULIC_OIL_OVERHEAT_THRESHOLD = 95,
        HYDRAULIC_OIL_BAD_LUBRICATION_THRESHOLD = 0.5,
        HYDRAULIC_OIL_LOW_LEVEL_THRESHOLD = 0.8,
        HYDRAULIC_OIL_BAD_QUALITY_THRESHOLD = 0.5,

        -- Transmission/hydraulic oil tiers, built like MOTOR_OIL_TIERS: light
        -- work ageing, STRESS_SENSITIVITY to load and heat above the tier
        -- thresholds (the oil cooler holds the oil at 70-80 C in normal work),
        -- and COMPONENT_STRESS_FACTORS for every component lubricated by this
        -- oil (ADS_Components: transmission, final drive, hydraulics).
        HYDRAULIC_OIL_TIERS = {
            LIZARD = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.05,
                STRESS_SENSITIVITY = 2.5,
                BURN_RATE_MULTIPLIER = 1.20,
                OVERHEAT_THRESHOLD = 80,
                OVERLOAD_THRESHOLD = 0.80,
                COMPONENT_STRESS_FACTORS = {
                    pullOverload = 1.5,
                    heavyTrailer = 1.5,
                    lugging = 1.5,
                    transmissionOverheat = 1.5,
                    hydraulicOverheat = 1.5,
                    heavyLift = 1.5,
                    coldTransmission = 1.3,
                    coldHydraulicOil = 1.3
                }
            },
            ORIGINAL = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.00,
                STRESS_SENSITIVITY = 1.0,
                BURN_RATE_MULTIPLIER = 1.00,
                OVERHEAT_THRESHOLD = 85,
                OVERLOAD_THRESHOLD = 0.85,
                COMPONENT_STRESS_FACTORS = {
                    pullOverload = 1.0,
                    heavyTrailer = 1.0,
                    lugging = 1.0,
                    transmissionOverheat = 1.0,
                    hydraulicOverheat = 1.0,
                    heavyLift = 1.0,
                    coldTransmission = 1.0,
                    coldHydraulicOil = 1.0
                }
            },
            PREMIUM = {
                QUALITY_DEGRADATION_MULTIPLIER = 0.90,
                STRESS_SENSITIVITY = 0.4,
                BURN_RATE_MULTIPLIER = 0.85,
                OVERHEAT_THRESHOLD = 90,
                OVERLOAD_THRESHOLD = 0.90,
                COMPONENT_STRESS_FACTORS = {
                    pullOverload = 0.7,
                    heavyTrailer = 0.7,
                    lugging = 0.7,
                    transmissionOverheat = 0.7,
                    hydraulicOverheat = 0.7,
                    heavyLift = 0.7,
                    coldTransmission = 0.7,
                    coldHydraulicOil = 0.7
                }
            }
        },
        -- Aged transmission/hydraulic oil protects worse, as
        -- MOTOR_OIL_ENGINE_STRESS_AGING.
        HYDRAULIC_OIL_STRESS_AGING = {
            FRESH_QUALITY = 1.0,
            WORN_QUALITY = 0.5,
            MAXIMUM_INCREASE = 0.5
        },

        -- Transmission/hydraulic filter capacity per tier: each filter reaches
        -- ~47% clogging in one 10 h seasonal interval of the work it is rated
        -- for (Lizard light work, Original medium work, Premium heavy work).
        HYDRAULIC_OIL_FILTER_TIERS = {
            LIZARD = {
                CLOGGING_RATE_MULTIPLIER = 1.07,
                BYPASS_FULL_OPEN_CLOGGING = 0.75
            },
            ORIGINAL = {
                CLOGGING_RATE_MULTIPLIER = 0.75,
                BYPASS_FULL_OPEN_CLOGGING = 0.75
            },
            PREMIUM = {
                CLOGGING_RATE_MULTIPLIER = 0.41,
                BYPASS_FULL_OPEN_CLOGGING = 1.0
            }
        },
        -- Bypass valve of the transmission/hydraulic filter, as
        -- OIL_FILTER_BYPASS_CLOGGING.
        HYDRAULIC_OIL_FILTER_BYPASS_CLOGGING = 0.5,
        -- Wear particles scale with the transmitted power (fuel usage ratio),
        -- as MOTOR_OIL_FUEL_CONTAMINATION; the PTO gears share this oil.
        HYDRAULIC_OIL_POWER_CONTAMINATION = {
            BASE = 0.25,
            REFERENCE_USAGE_RATIO = 0.35
        },

        -- Hydraulic oil (HVLP 46) of separate work hydraulics (consumable
        -- hydraulicOil, ADS_Hydraulic.hasSeparateCircuit). The transmission
        -- keeps its UTTO (transmissionHydraulicOil); the two never mix. HVLP
        -- has no friction duty and ages slower than UTTO: the base ageing is
        -- 0.6 of the UTTO rates. Load is the hydraulic working pressure share
        -- (relief = 1), heat the separate oil node temperature.
        HVLP_OIL_BURN_RATE = 0.008,
        -- Separate hydraulic oil above MAX: the tank lacks the air space for the
        -- oil returning from the cylinders and for its expansion. From START_LEVEL
        -- to the overfill ceiling every effect grows quadratically to the value
        -- below (at the ceiling).
        HVLP_OIL_OVERFILL = {
            START_LEVEL = 1.05,
            -- Excess thrown out through the breather and cap, level per wear
            -- interval at the ceiling and full work pressure (ADS_Consumables):
            -- to ~1.10 in about 30 min at full pressure, 1 h at half; little when idle.
            EXPULSION_RATE = 6.0,
            -- Hydraulic lubrication 1.0 -> 0.8 (pump and valves wear faster).
            LUBRICATION_LOSS = 0.2,
            -- Aerated oil (ADS_Hydraulic): pump fill share lost (slower functions
            -- when the pump is the limit) and the aeration share that turns
            -- pump work into heat (OIL.AERATION.HEAT_FACTOR).
            FILL_LOSS = 0.15,
            AERATION = 0.3
        },
        HVLP_OIL_QUALITY_DEGRADATION_RATE = 0.071,
        HVLP_OIL_CONTAMINATION_QUALITY_DEGRADATION_RATE = 0.13,
        HVLP_OIL_OVERLOAD_FACTOR = 0.5,
        HVLP_OIL_OVERHEAT_FACTOR = 1.0,
        HVLP_OIL_BAD_LUBRICATION_THRESHOLD = 0.5,
        HVLP_OIL_LOW_LEVEL_THRESHOLD = 0.8,
        HVLP_OIL_BAD_QUALITY_THRESHOLD = 0.5,
        -- Tiers as HYDRAULIC_OIL_TIERS. COLD_VISCOSITY_MULTIPLIER scales the oil
        -- viscosity in the hydraulic simulation and the warm-up: Lizard is a
        -- plain HLP (thick when cold), Premium a high viscosity index HVLP.
        -- OVERLOAD_THRESHOLD is a working pressure share. The component
        -- factors apply to the components this oil lubricates (pump, valves,
        -- cylinders).
        HVLP_OIL_TIERS = {
            LIZARD = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.10,
                STRESS_SENSITIVITY = 2.5,
                BURN_RATE_MULTIPLIER = 1.20,
                OVERHEAT_THRESHOLD = 70,
                OVERLOAD_THRESHOLD = 0.80,
                COLD_VISCOSITY_MULTIPLIER = 1.25,
                COMPONENT_STRESS_FACTORS = {
                    hydraulicOverheat = 1.5,
                    heavyLift = 1.5,
                    coldHydraulicOil = 1.3
                }
            },
            ORIGINAL = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.00,
                STRESS_SENSITIVITY = 1.0,
                BURN_RATE_MULTIPLIER = 1.00,
                OVERHEAT_THRESHOLD = 75,
                OVERLOAD_THRESHOLD = 0.85,
                COLD_VISCOSITY_MULTIPLIER = 1.0,
                COMPONENT_STRESS_FACTORS = {
                    hydraulicOverheat = 1.0,
                    heavyLift = 1.0,
                    coldHydraulicOil = 1.0
                }
            },
            PREMIUM = {
                QUALITY_DEGRADATION_MULTIPLIER = 0.85,
                STRESS_SENSITIVITY = 0.4,
                BURN_RATE_MULTIPLIER = 0.85,
                OVERHEAT_THRESHOLD = 80,
                OVERLOAD_THRESHOLD = 0.90,
                COLD_VISCOSITY_MULTIPLIER = 0.8,
                COMPONENT_STRESS_FACTORS = {
                    hydraulicOverheat = 0.7,
                    heavyLift = 0.7,
                    coldHydraulicOil = 0.7
                }
            }
        },
        HVLP_OIL_STRESS_AGING = {
            FRESH_QUALITY = 1.0,
            WORN_QUALITY = 0.5,
            MAXIMUM_INCREASE = 0.5
        },
        -- The hydraulic filter uses the HYDRAULIC_OIL_FILTER_TIERS capacities.
        HVLP_OIL_FILTER_BYPASS_CLOGGING = 0.5,
        -- Wear particles scale with the working pressure share, as
        -- HYDRAULIC_OIL_POWER_CONTAMINATION with the fuel usage.
        HVLP_OIL_PRESSURE_CONTAMINATION = {
            BASE = 0.25,
            REFERENCE_PRESSURE_RATIO = 0.35
        },

        -- Clogging per interval at the reference fuel usage of light work. The
        -- dirt comes with the fuel pumped through the filter: the rate scales
        -- with (BASE + fuel usage ratio) / (BASE + REFERENCE_USAGE_RATIO), as
        -- the oil filter soot. Above FACTORS.FUEL_FILTER_RESTRICTION
        -- CLOGGING_THRESHOLD the filter restricts the fuel supply.
        FUEL_FILTER_CLOGGING_RATE = 0.235,
        FUEL_FILTER_FUEL_CONTAMINATION = {
            BASE = 0.25,
            REFERENCE_USAGE_RATIO = 0.35
        },
        -- Fuel filter capacity per tier: each filter reaches ~47% clogging in
        -- one 10 h seasonal interval of the work it is rated for (Lizard light
        -- work, Original medium work, Premium heavy work).
        FUEL_FILTER_TIERS = {
            LIZARD = {
                CLOGGING_RATE_MULTIPLIER = 1.00
            },
            ORIGINAL = {
                CLOGGING_RATE_MULTIPLIER = 0.71
            },
            PREMIUM = {
                CLOGGING_RATE_MULTIPLIER = 0.50
            }
        },

        BATTERY_ACTIVE_DEGRADATION_RATE = 0.08333,
        BATTERY_PASSIVE_DEGRADATION_RATE = 0.005,
        BATTERY_OVERHEAT_THRESHOLD = 35,
        BATTERY_OVERHEAT_MAX_TEMP = 60,
        BATTERY_OVERHEAT_FACTOR = 1.5,
        BATTERY_VIBRATION_FACTOR = 0.2,
        BATTERY_DEEP_DISCHARGE_THRESHOLD = 0.2,
        BATTERY_DEEP_DISCHARGE_FACTOR = 2.0,

        BATTERY_DEFAULT_TIER = "ORIGINAL",
        -- Battery tiers: the base ageing differs little, so a cheap battery
        -- pays off on a vehicle that works on the road in mild weather. The
        -- sensitivity to deep discharge, vibration and heat (the share of the
        -- base strength of each factor that the tier takes) separates the
        -- tiers under heavy work: rough fields, forestry and hot summers.
        -- Capacity and internal resistance give the winter cranking axis.
        BATTERY_TIERS = {
            LIZARD = {
                CAPACITY_MULTIPLIER = 0.85,
                DEGRADATION_RATE_MULTIPLIER = 1.05,
                DEEP_DISCHARGE_FACTOR = 2.0,
                VIBRATION_FACTOR = 2.0,
                OVERHEAT_FACTOR = 2.0,
                INTERNAL_RESISTANCE_MULTIPLIER = 1.15
            },
            ORIGINAL = {
                CAPACITY_MULTIPLIER = 1.00,
                DEGRADATION_RATE_MULTIPLIER = 1.00,
                DEEP_DISCHARGE_FACTOR = 1.0,
                VIBRATION_FACTOR = 1.0,
                OVERHEAT_FACTOR = 1.0,
                INTERNAL_RESISTANCE_MULTIPLIER = 1.00
            },
            PREMIUM = {
                CAPACITY_MULTIPLIER = 1.20,
                DEGRADATION_RATE_MULTIPLIER = 0.90,
                DEEP_DISCHARGE_FACTOR = 0.4,
                VIBRATION_FACTOR = 0.4,
                OVERHEAT_FACTOR = 0.4,
                INTERNAL_RESISTANCE_MULTIPLIER = 0.80
            }
        },

        COOLANT_LOSS_RATE = 0.00,
        -- Coolant above MAX does no harm: the MAX mark is set for a cold engine,
        -- the warming coolant expands and the cap's valve vents the excess, so the
        -- level settles back at MAX. Venting starts at VENT_START_TEMPERATURE, is
        -- full from VENT_FULL_TEMPERATURE; the excess then halves every
        -- SETTLE_SECONDS * ln 2 of running (about 3.5 min, gone in ~15 min).
        COOLANT_OVERFILL = {
            VENT_START_TEMPERATURE = 60,
            VENT_FULL_TEMPERATURE = 85,
            SETTLE_SECONDS = 300
        },
        -- Tuned so that Lizard coolant reaches the bad-quality threshold after
        -- about 20 hours (four intervals, the full service) of light work.
        COOLANT_QUALITY_DEGRADATION_RATE = 0.119,
        COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD = 105,
        COOLANT_BOIL_OVERHEAT_FACTOR_THRESHOLD_MAX = 125,
        COOLANT_BOIL_OVERHEAT_FACTOR = 10.0,

        -- Coolant tiers, built like the oil tiers: light work ageing and
        -- STRESS_SENSITIVITY to engine temperatures above OVERHEAT_THRESHOLD
        -- (the thermostat holds 90 C). The tier also sets the boiling point
        -- and the cooling efficiency, so it changes the engine temperature
        -- itself: in heavy, hot work Lizard runs ~4 C hotter and Premium
        -- ~3 C cooler than Original.
        COOLANT_TIERS = {
            LIZARD = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.05,
                STRESS_SENSITIVITY = 2.5,
                OVERHEAT_THRESHOLD = 90,
                BOIL_OVERHEAT_THRESHOLD = 100,
                COOLING_EFFICIENCY_MULTIPLIER = 0.92
            },
            ORIGINAL = {
                QUALITY_DEGRADATION_MULTIPLIER = 1.00,
                STRESS_SENSITIVITY = 1.0,
                OVERHEAT_THRESHOLD = 95,
                BOIL_OVERHEAT_THRESHOLD = 105,
                COOLING_EFFICIENCY_MULTIPLIER = 1.00
            },
            PREMIUM = {
                QUALITY_DEGRADATION_MULTIPLIER = 0.90,
                STRESS_SENSITIVITY = 0.4,
                OVERHEAT_THRESHOLD = 100,
                BOIL_OVERHEAT_THRESHOLD = 110,
                COOLING_EFFICIENCY_MULTIPLIER = 1.06
            }
        },

        -- Fraction lost per in-game month with the engine off. Rain only washes
        -- out open points and the added loss is scaled by grease water resistance.
        PARKED_LUBRICATION = {
            UNDER_ROOF = 0.04,
            OUTSIDE = 0.12,
            RAIN_MULTIPLIER = 3.0
        },

        -- Independent harvester groups. Grams at 8 t, in drive / processing /
        -- discharge order. Hours to half full at the reference load with the
        -- recommended grease. Intermittent outlets count engaged hours only.
        HARVEST_GREASE = {
            GRAMS = {
                grain = {60, 90, 30}, rice = {60, 90, 30}, forage = {60, 80, 40},
                rootCrop = {50, 90, 40}, vegetable = {50, 90, 40}, sugarcane = {60, 80, 40},
                vine = {50, 70, 30}, cotton = {50, 90, 40}, generic = {60, 0, 40}
            },
            -- Bearing loads still act on rotating surfaces. Universal grease
            -- suits mixed joints and bearings, MoS2 suits sliding surfaces.
            LOAD_SHARE = {PREMIUM = 0.08, LIZARD = 0.50, ORIGINAL = 0.92},
            REFERENCE_LOAD = 0.80, WET_CROP = 0.12, OPEN_RAIN = 0.30,
            MIN_WASHOUT_PER_INTERVAL = 0.02,
            -- Fraction of a full point per end-to-end stroke, not per tick.
            PIPE_STROKE = 0.001, SPOUT_STROKE = 0.0004,
            TIP_UP = 0.0035, TIP_LOADED = 0.005, TIP_DOWN = 0.0025, TIP_MOVING_HOURS = 75,
            MODULE_MAX_RATE = 1.15,
            GROUPS = {
                harvestDrive = {tier="PREMIUM", hours=2.7, rotation=0.60, crop=0.35, movement=0.05},
                threshingSeparationUnit = {tier="PREMIUM", hours=2.7, rotation=0.35, crop=0.60, movement=0.05, wet=true},
                forageChoppingUnit = {tier="PREMIUM", hours=2.3, rotation=0.45, crop=0.50, movement=0.05, wet=true},
                rootCropCleaningUnit = {tier="LIZARD", hours=2.6, rotation=0.25, crop=0.65, movement=0.10, wet=true, open=true},
                vegetableHarvestingUnit = {tier="LIZARD", hours=2.6, rotation=0.30, crop=0.60, movement=0.10, wet=true, open=true},
                sugarcaneChoppingUnit = {tier="PREMIUM", hours=2.5, rotation=0.40, crop=0.55, movement=0.05, wet=true},
                vineShakingUnit = {tier="ORIGINAL", hours=2.6, rotation=0.45, crop=0.45, movement=0.10, open=true},
                cottonPickingUnit = {tier="PREMIUM", hours=2.6, rotation=0.45, crop=0.50, movement=0.05, open=true},
                forageDischargeUnit = {tier="PREMIUM", hours=2.8, rotation=0.60, crop=0.35, movement=0.05},
                unloadingAuger = {tier="LIZARD", hours=1.6, rotation=0.45, crop=0.55, movement=0},
                unloadingConveyor = {tier="LIZARD", hours=2.8, hopperHours=1.1, rotation=0.45, crop=0.55, movement=0, open=true},
                hopperUnloadingMechanism = {tier="ORIGINAL", open=true},
                cottonModuleHandlingUnit = {tier="ORIGINAL", hours=3.8, rotation=0.45, crop=0.50, movement=0.05}
            }
        },

        -- Work-unit grease (threshing drive, chains, cutter bars, harvester
        -- head): loss per interval at WORK_UNIT_LUBRICATION mode x weather
        -- multiplier 1.0. Moderate combine use (10% standing, 15% driving,
        -- 15% unit running without work, 60% harvesting at ~70% engine load)
        -- averages x1.0 and reaches the 50% threshold in about 2.5 h.
        HARVEST_LUBRICATION_REDUCE_RATE = 1.0,
        WORK_UNIT_LUBRICATION = {
            -- Speed [km/h] above which the vehicle counts as driving.
            MOVING_SPEED = 0.5,
            -- Engine running, the unit switched off (standing or driving).
            IDLE = 0.2,
            -- The unit running without work (headland, unloading, standing):
            -- bearings and chains at full speed without load.
            RUNNING = 0.8,
            -- Work (harvesting crop flow; field work with the working part
            -- lowered; a tree in the harvester head): from WORK_LIGHT up to
            -- WORK_HEAVY as the engine load grows from LIGHT_ENGINE_LOAD to
            -- HEAVY_ENGINE_LOAD (on a combine the threshing drive takes most
            -- of the power, so the load follows the crop flow).
            WORK_LIGHT = 1.2,
            WORK_HEAVY = 1.6,
            LIGHT_ENGINE_LOAD = 0.5,
            HEAVY_ENGINE_LOAD = 0.9,
            -- Rain while working: wet crop sticks and washes the grease out.
            RAIN = 1.3
        },
        -- Chassis grease (kingpins, front axle): loss per interval at
        -- CHASSIS_LUBRICATION mode x weather multiplier 1.0. Moderate use
        -- (15% standing with the engine running, 35% road, 50% field, dry)
        -- averages x1.03 and reaches the 50% threshold in about 2.5 h, half
        -- the basic interval, so one top-up with the grease gun in between.
        CHASSIS_LUBRICATION_REDUCE_RATE = 1.0,
        CHASSIS_LUBRICATION = {
            -- Speed [km/h] above which the vehicle counts as driving.
            MOVING_SPEED = 0.5,
            -- Engine running, standing: the kingpins hardly move.
            IDLE = 0.2,
            -- Driving: the road is smooth with little steering; the field
            -- brings dirt, bumps and headland turns (steering is averaged in
            -- here, its wear goes to the components through steeringLoad).
            ROAD = 0.7,
            FIELD = 1.5,
            -- Rain while driving: spray on the road, mud washout in the field.
            RAIN_ROAD = 1.2,
            RAIN_FIELD = 1.5
        },
        -- Loader grease (boom / crane pins and bushings): loss per interval
        -- at LOADER_LUBRICATION mode x weather multiplier 1.0. Moderate use
        -- (20% standing, 20% driving between jobs, 60% loader work, half of
        -- it with heavy loads) averages x1.0 and reaches the 50% threshold in
        -- about 2.5 h.
        LOADER_LUBRICATION_REDUCE_RATE = 1.0,
        LOADER_LUBRICATION = {
            -- Speed [km/h] above which the vehicle counts as driving.
            MOVING_SPEED = 0.5,
            -- Loader work lasts this long [s] after the last boom movement,
            -- so a whole scoop-drive-dump cycle counts as work.
            WORK_HOLD_SECONDS = 30,
            -- Engine running, no loader work: standing / driving with the
            -- tool weight swaying on the pins.
            IDLE = 0.2,
            DRIVING = 0.4,
            -- Loader work: from WORK_LIGHT up to WORK_HEAVY as the mass on
            -- the boom (tools + load) grows from LIGHT_LOAD_RATIO to
            -- HEAVY_LOAD_RATIO of the machine's own mass. Rated loads of real
            -- loaders are about 30-40% of their own mass.
            WORK_LIGHT = 1.2,
            WORK_HEAVY = 1.8,
            LIGHT_LOAD_RATIO = 0.10,
            HEAVY_LOAD_RATIO = 0.35,
            -- Rain with the engine running.
            RAIN = 1.3
        },
        -- Rear linkage only. With heavy-duty grease a lowered implement
        -- reaches half in 3.5 h at the default five-hour service interval.
        HITCH_LUBRICATION_REDUCE_RATE = 1.0,
        HITCH_LUBRICATION = {
            MOVING_SPEED = 0.5, -- km/h
            LIFTED = 1.05,
            LOWERED = 1.2,
            MOVING = 3.0,
            RAIN = 1.3
        },
        -- One shaft service on the carrier covers both external PTO outputs.
        -- At half rated power and a shallow angle, bearing grease lasts
        -- about 2.8 h to half. Use the existing sharp-angle thresholds.
        PTO_LUBRICATION = {
            ROTATING = 1.35,
            LOAD_BONUS = 0.30,
            ANGLE_BONUS = 0.55
        },
        -- Implement frame-joint grease (folding hinges, plow turnover): loss per
        -- interval in work/transport/hydraulic modes (CONSUMABLES.IMPLEMENT_JOINT_LUBRICATION).
        IMPLEMENT_JOINT_LUBRICATION_REDUCE_RATE = 1.0,
        IMPLEMENT_JOINT_LUBRICATION = {
            SEEDER_WORK_MULTIPLIER = 0.90,
            ROAD = 0.3,
            FIELD_TRANSPORT = 0.7,
            WORK_LIGHT = 0.8,
            WORK_HEAVY = 1.3,
            LIGHT_POWER_MULTIPLIER = 0.3,
            HEAVY_POWER_MULTIPLIER = 0.9,
            TURN_LOAD_MAX = 0.4,
            MOVING = 3.5,
            RAIN_TRANSPORT = 1.25,
            WET_WORK_BONUS = 0.45,
            RAIN_WETNESS_FLOOR = 0.7
        },
        -- Implement working-bearing grease (disc hubs, rollers, rear packers):
        -- loss per interval driven by soil contact, speed ratio, turning and moisture.
        IMPLEMENT_BEARING_LUBRICATION_REDUCE_RATE = 1.0,
        IMPLEMENT_BEARING_LUBRICATION = {
            TRANSPORT = 0.05,
            HARD_SURFACE = 2.5,
            HARD_SURFACE_SPEED_SHARE = 0.5,
            WORK_LIGHT = 0.8,
            WORK_HEAVY = 1.6,
            LIGHT_SPEED_RATIO = 0.5,
            HEAVY_SPEED_RATIO = 1.25,
            TURN_LOAD_MAX = 0.5,
            WET_SOIL_BONUS = 0.50,
            RAIN_WETNESS_FLOOR = 0.7,
            -- Integrated ground preparation on standalone drills and planters.
            SEEDER_PROFILE_MULTIPLIERS = {
                discHarrow = 0.95,
                roller = 0.90
            },
            PROFILE_MULTIPLIERS = {
                discHarrow = 1.15,
                roller = 1.00,
                cultivator = 0.85,
                subsoiler = 0.85,
                plow = 0.85
            }
        },
        -- One oil for exposed chains. Effective rates preserve the former
        -- recommended service intervals without depending on cartridge grades.
        IMPLEMENT_CHAIN_LUBRICATION = {
            CAPACITY_ML = 40, REFERENCE_MASS_TONS = 8, MIN_SIZE = 0.6, MAX_SIZE = 2.0,
            -- Loss per wear interval at rated metering speed.
            SEEDER_RATE = 0.48, SEEDER_RAIN_MULTIPLIER = 1.27,
            HEADER_INTERVAL_HOURS = 2.5,
            ROTATION = 0.45, SPEED = 0.12, LOAD = 0.48, TRANSPORT = 0.025,
            FEED_CHAIN_FLOW_SHARE = 0.50, REFERENCE_LOAD = 0.80,
            -- Monthly storage loss. Rain also washes exposed running headers.
            UNDER_ROOF = 0.04, OUTSIDE = 0.12, RAIN_MULTIPLIER = 2.8
        },
        SEEDER_BEARING_LUBRICATION_MULTIPLIER = 0.85,
        -- Implement bolted fasteners: loss per interval from active soil work
        -- and transport vibration (~5 h active work to 50%), zero when parked.
        IMPLEMENT_FASTENERS_REDUCE_RATE = 0.50,
        IMPLEMENT_FASTENERS = {
            WORK_LIGHT = 0.85,
            WORK_HEAVY = 1.30,
            LIGHT_POWER_MULTIPLIER = 0.3,
            HEAVY_POWER_MULTIPLIER = 0.9,
            TURN_LOAD_MAX = 0.60,
            FROZEN_SOIL_BONUS = 0.50,
            OVERSPEED_BONUS = 0.50,
            HARD_SURFACE_BONUS = 2.50,
            TRANSPORT_BASE = 0.05,
            VIBRATION_BONUS = 1.20,
            LOW_TIGHTNESS_THRESHOLD = 0.50,
            LOW_TIGHTNESS_MULTIPLIER = 1.35
        },

        -- Grease types in the cartridge slots: LIZARD universal lithium EP2,
        -- ORIGINAL heavy-duty lithium complex with MoS2 (water resistant),
        -- PREMIUM bearing grease (polyurea, high temperature). Each scales a
        -- channel of the point modes: LOAD the load part (pins, kingpins,
        -- links under weight and shock), SPEED the speed part (bearings,
        -- PTO joints turning fast), WATER the rain part of the
        -- weather multiplier. Parked, idling and road modes are the same for
        -- every grease. The right grease gives a point 40-60% longer life,
        -- a wrong special grease is worse than the universal one.
        GREASE_TYPES = {
            LIZARD = { LOAD = 1.0, SPEED = 1.0, WATER = 1.0 },
            ORIGINAL = { LOAD = 0.6, SPEED = 1.6, WATER = 0.4 },
            PREMIUM = { LOAD = 1.5, SPEED = 0.6, WATER = 0.9 }
        },
        -- Grease the factory fills and the workshop uses by default.
        GREASE_RECOMMENDED_TYPES = {
            chassisLubrication = "ORIGINAL",
            hitchLubrication = "ORIGINAL",
            ptoLubrication = "PREMIUM",
            loaderLubrication = "ORIGINAL",
            workUnitLubrication = "PREMIUM",
            implementJointLubrication = "ORIGINAL",
            implementBearingLubrication = "PREMIUM"
        },
        -- Fresh grease pumped into a full point pushes the old out evenly: a
        -- stroke of x of the point's volume replaces x * EFFICIENCY of the
        -- point with fresh grease until no old grease is left (0.5: two point
        -- volumes push all of it out, every stroke moves the share alike).
        GREASE_PURGE_EFFICIENCY = 0.5,
        -- Grams that fill an empty point on a machine of the reference own
        -- mass; scaled by sqrt(mass / reference) within the factor limits.
        -- The work unit of a harvesting machine has many more grease nipples.
        GREASE_POINT_GRAMS = {
            chassisLubrication = 40,
            hitchLubrication = 20,
            ptoLubrication = 10,
            loaderLubrication = 50,
            workUnitLubrication = 60,
            implementJointLubrication = 35,
            implementBearingLubrication = 50
        },
        GREASE_REFERENCE_MASS_TONS = 8,
        GREASE_SIZE_FACTOR_MIN = 0.6,
        GREASE_SIZE_FACTOR_MAX = 2.0,
        GREASE_HARVEST_WORK_UNIT_MULTIPLIER = 3,

        CLOGGING_SPEED = 1.0,
        -- Shared active loss multiplier for grease and chain oil.
        LUBRICATION_DRYING_SPEED = 1.0,
        CLEANING_SPEED = 0.05,
        -- Simulation milliseconds; cooldown is measured from cycle start.
        -- Global availability does not install the reversible fan on any
        -- vehicle: the workshop upgrade (REVERSIBLE_COOLING_FAN) owns it.
        -- The driver can start a cycle by holding the input for HOLD_DURATION.
        -- Automatic intervals are counted in real minutes with the engine running.
        RADIATOR_FAN_REVERSAL = {
            ENABLED = true,
            DURATION = 9500, -- 1.5 s blade adjustment followed by the existing 8 s fan cycle.
            COOLDOWN = 0,
            HOLD_DURATION = 1000,
            AUTO_INTERVAL_STEP_MINUTES = 5,
            AUTO_INTERVAL_MAX_MINUTES = 60,
            RESIDUAL_CLOGGING = 0.20, -- Shared radiator / exterior air-intake floor at full efficiency.
            MAX_RESIDUAL_CLOGGING = 0.50, -- Floor approached as available fan speed drops to zero.
            REMOVAL_SHARE = 0.80, -- Fraction above the floor removed from each channel per cycle.
            BLOWOUT = {
                START_DELAY = -500, -- Signed offset from the end of the fan's audible spin-up [ms].
                BURST_DURATION = 1000,
                BURST_SHARE = 0.65
            },
            AUDIO = {
                ENABLED = true,
                PREPARATION_DURATION = 1500,
                START_DURATION = 1500,
                END_DURATION = 1500,
                ACCELERATION_DURATION = 500,
                -- Continuous cooling fan sound on the same loop: rotation from the
                -- thermal fan (clutch x drive x rpm). A full fan at maximum rpm
                -- reaches PITCH_MAX and VOLUME_SCALE, like the reversal.
                NORMAL_ENABLED = true,
                NORMAL_VOLUME_EXPONENT = 1.0,
                NORMAL_SMOOTHING_TIME = 800,
                PITCH_MIN = 0.65,
                PITCH_MAX = 1.15,
                VOLUME_SCALE = 1.0 -- Keep the fan audible over the engine at full speed.
            },
            -- Cab lamp and signal of a running cycle (ADS_Hud): the fan icon takes
            -- the general warning lamp's slot and flashes with every signal tone.
            INDICATOR = {
                ENABLED = true,
                COLOR = {0.10, 0.85, 0.80, 1}, -- Aqua: apart from amber/red faults and the blue cold-engine lamp.
                DIM_ALPHA = 0.30, -- Lamp brightness between tones, relative to COLOR.
                SIGNAL_ENABLED = true,
                SIGNAL_INTERVAL = 1500, -- Tone repeat period [ms].
                FLASH_DURATION = 540 -- Length of the tone in sounds/engine/fanReversalSignal.ogg [ms].
            },
            DUST = {
                ENABLED = true,
                SYNC_INTERVAL = 500,
                FILENAME = "effects/exhaust/exhaustSmoke.i3d",
                EMITTER_SCALE = {0.70, 0.50, 1},
                COLOR = {0.45, 0.36, 0.25, 0.14}, -- Muted dry soil; independent sprites use linear RGB + opacity.
                AUTO = {
                    MAX_SCAN_NODES = 1800,
                    MIN_MATCH_SCORE = 60,
                    MIN_REFERENCE_HEIGHT_RATIO = 0.30, -- Reject low chassis / hitch references.
                    SURFACE_CLEARANCE = 0.15,
                    DEFAULT_WIDTH = 2.8,
                    DEFAULT_HEIGHT = 3.2,
                    DEFAULT_LENGTH = 6.0,
                    -- Fractions of vehicle width/height/length, in component space.
                    front = {offset = {0, 0.58, 0.42}, direction = {0, 0.03, 1}},
                    rear = {offset = {0, 0.58, -0.42}, direction = {0, 0.03, -1}},
                    side = {offset = {-0.48, 0.72, -0.22}, direction = {-1, 0.03, 0}}
                },
                LIFESPAN = 1600,
                REFERENCE_REMOVAL_PER_SECOND = 0.42,
                SPAWN_RATE = 128, -- Fixed total rate shared between outlets; cleaning demand controls opacity.
                POOL_LIMIT = 256,
                MAX_NEW_SLOTS_PER_FRAME = 16,
                MAX_BIRTHS_PER_FRAME = 18,
                MAX_EMISSION_GAP_MS = 250,
                MAX_SOURCE_STEP_M = 12,
                MAX_SOURCE_SPEED_MPS = 60,
                MAX_MOTION_ACCEL_MPS2 = 12,
                MAX_LIFESPAN = 2,
                RENDERER_LIFESPAN_MS = 10000,
                ALPHA_EPSILON = 0.002,
                -- The first puff fades back to the normal settings over BURST_DURATION.
                INITIAL_DENSITY_MULTIPLIER = 2.0,
                INITIAL_SPEED_MULTIPLIER = 2.0,
                -- Each puff captures the outlet, vehicle momentum and weather wind
                -- at birth. Strong drag quickly hands motion over to that wind.
                OUTLET_OFFSET_M = 0.03,
                EXIT_SPEED_MPS = 2.3,
                SIDE_DEFLECTION_START_KPH = 10,
                SIDE_DEFLECTION_FULL_KPH = 40,
                SIDE_DEFLECTION_ANGLE_DEGREES = 75,
                SIDE_DEFLECTION_EXTRA_SPEED_MPS = 6,
                SIDE_DEFLECTION_WIDTH_RATIO = 0.38, -- Move births toward the hood edges at speed.
                JET_SPEED_VARIATION = 0.25,
                JET_SPREAD_DEGREES = 15,
                JET_HOLD_SECONDS = 0.02,
                JET_DECAY_SECONDS = 0.085,
                MOTION_DECAY_SECONDS = 0.08,
                WIND_RESPONSE_SECONDS = 0.08,
                WIND_COUPLING = 0.8,
                MAX_WIND_SPEED_MPS = 30,
                AIRFLOW_DRAG_GAIN = 0.10,
                AIRFLOW_GROWTH_GAIN = 0.04,
                AIRFLOW_FADE_GAIN = 0.03,
                START_SIZE_M = 0.60,
                GROWTH_MPS = 1.50,
                SETTLING_SPEED_MPS = -0.04,
                CURL_RADIUS_M = 0.14,
                AIRFLOW_CURL_GAIN = 0.012,
                CURL_RAMP_SECONDS = 0.12,
                CURL_FREQUENCY_HZ = 0.9,
                FADE_IN_MS = 30,
                FADE_OUT_SHARE = 0.20,
                -- Optional location hints; meshes are never particle emitters.
                -- Strings select a cooling reference and infer its exterior outlet.
                -- Exact overrides: {node="0>...", offset={x,y,z}, direction={x,y,z}, scale={x,y,z}}.
                EMITTERS = {
                    ["basegame:data/vehicles/fendt/vario700/vario700.xml"] = {"0>0|10|3"},
                    ["basegame:data/vehicles/fendt/katana/katana.xml"] = {"0>0|12|12"},
                    ["basegame:data/vehicles/johnDeere/seriesX9/seriesX9.xml"] = {"0>0|5|7"},
                    ["basegame:data/vehicles/johnDeere/series9RX830/series9RX830.xml"] = {"0>0|8|3"},
                    ["basegame:data/vehicles/johnDeere/series6R/series6RLarge.xml"] = {"0>0|10|5"},
                    ["basegame:data/vehicles/johnDeere/series6R/series6RExtraLarge.xml"] = {"0>0|9|5"},
                    ["basegame:data/vehicles/caseIH/vestrum130/vestrum130.xml"] = {"0>0|9|1"},
                    ["basegame:data/vehicles/jcb/wheelLoader435S/wheelLoader435S.xml"] = {"0>0|9|2"},
                    ["basegame:data/vehicles/jcb/series547/series547.xml"] = {"0>0|14|6"}
                }
            }
        },
        PRESHIFT_INSPECTION_POINT_MS = 1000,
        PRESHIFT_INSPECTION_POINT_OPTIONS_MS = {100, 500, 1000, 1500, 2000, 3000, 4000, 5000},

        -- Unchanged inspection results can be reused until the timeout or an engine start.
        PRESHIFT_INSPECTION_CACHE_ENABLED = true,
        PRESHIFT_INSPECTION_CACHE_TIMEOUT = 15 * 60 * 1000
    },

-- ==========================================================
--                       MAINTENANCE
-- ==========================================================

    MAINTENANCE = {
        -- Real time between network updates that carry only work progress.
        PROGRESS_SYNC_INTERVAL_MS = 5000,
        PLAYER_PROGRESS_SYNC_INTERVAL_MS = 1000, -- the player's own work, shown on the HUD
        -- Base wear interval in operating hours: consumable and wear rates are
        -- expressed per this interval, and new vehicles inherit it as their
        -- default service interval. The player setting is
        -- CONSUMABLES_WEAR_MULTIPLIER, so the effective interval is
        -- DEFAULT_INTERVAL / CONSUMABLES_WEAR_MULTIPLIER hours (5 h == 1.0).
        DEFAULT_INTERVAL = 5,
        CONSUMABLES_WEAR_MULTIPLIER = 1.0,
        SERVICE_EXPIRED_THRESHOLD = 0.5,
        SERVICE_INTERVAL_WARNING_FRACTION = 0.9, -- Elapsed fraction at which the service counter turns amber.

        -- Operating hours after the last confirmed check before stored
        -- inspection data is marked as possibly outdated. Exceeding the
        -- threshold only adds a warning mark; it never hides or clears
        -- confirmed results and never blocks workshop operations.
        INSPECTION_RECHECK_OPERATING_HOURS = 0.1,

        -- Service plan of the fleet menu: when it asks for an inspection
        -- (share of the service interval since the last one) and warns about
        -- the end of the factory warranty (game months or operating hours).
        SERVICE_PLAN = {
            INSPECTION_AGE_FRACTION = 0.5,
            VISIT_WINDOW_FRACTION = 0.5, -- Consumables due within this share of the interval join one visit.
            WARRANTY_MONTHS = 1,
            WARRANTY_HOURS = 2
        },

        WORKSHOP = {
            EQUIPMENT_TOOLTIP_DELAY = 500, -- ms of hovering over one equipment icon.
            HEADER_STATUS_UPDATE_DELAY = 1000, -- ms between vehicle-header status checks.
            DEALER_ALWAYS_AVAILABLE = false,
            -- The mobile workshop runs around the clock (at a night rate). The
            -- own workshop follows the hours of its staff (OWN_WORKSHOP
            -- below); the flag only forces it around the clock. Their 24/7
            -- toggles are commented out in ADS_SettingsPage,
            -- ADS_SettingsSyncEvent and CONFIG_PERSISTENCE_FIELDS below, to
            -- be restored with the planned mechanics settings. The schedule
            -- itself is resolved through the ADS_Workshop API.
            MOBILE_ALWAYS_AVAILABLE = true,
            OWN_ALWAYS_AVAILABLE = false,
            -- The player works whenever they like.
            PLAYER_ALWAYS_AVAILABLE = true,
            -- Dealer working hours; only the dealer workshop follows them.
            OPEN_HOUR = 8,
            CLOSE_HOUR = 19,

            -- Workshop type definitions registered by ADS_Workshop: shared
            -- type ids, presentation, schedule source, equipment level,
            -- features and the base pricing/timing parameters per type.
            -- Equipment levels gate the work requirements of the procedure
            -- types (mobile workshops cannot run the complete inspection or
            -- component work that needs defectoscopy equipment).
            TYPES = {
                DEALER = {
                    id = "ads_spec_workshop_dealer",
                    order = 1,
                    titleKey = "ads_spec_workshop_dealer",
                    icon = "workshop_type_dealer.dds",
                    color = {0.482, 0.726, 0.098, 1},
                    schedule = {alwaysAvailableSetting = "DEALER_ALWAYS_AVAILABLE"},
                    equipmentLevel = 3,
                    -- Tools of the place (TOOLS below): the dealer has all.
                    kit = "all",
                    -- warrantyService: warranty claims are settled free of
                    -- charge here (scripts/core/workshop/ADS_DealerWorkshop.lua).
                    -- seasonalQueue: new orders wait in the seasonal queue
                    -- (scripts/core/workshop/ADS_DealerWorkshop.lua).
                    -- additionalWorks: the tuning and body works tab.
                    features = {vehicleCleaning = true, warrantyService = true, seasonalQueue = true,
                        additionalWorks = true},
                    pricing = {
                        priceMultiplier = 1.0,
                        laborRatePerHour = 120,
                        materialPriceMultiplier = 1.0,
                        partPriceMultiplier = 1.0,
                        laborPriceMultiplier = 1.0
                    },
                    timing = {
                        durationMultiplier = 1.0
                    },
                    maintainabilityLimits = {},
                    serviceLimits = {}
                },
                MOBILE = {
                    id = "ads_spec_workshop_mobile",
                    order = 2,
                    titleKey = "ads_spec_workshop_mobile",
                    icon = "workshop_type_mobile.dds",
                    color = {0.350, 0.620, 0.850, 1},
                    schedule = {alwaysAvailableSetting = "MOBILE_ALWAYS_AVAILABLE"},
                    -- Workshop tools (level 2) but no diagnostics bench: the
                    -- complete inspection stays at the dealer and the own
                    -- workshop. What the mobile workshop can repair or replace
                    -- is decided by the vehicle maintainability through
                    -- its tool kit (component work) and serviceLimits below
                    -- (fluid work).
                    equipmentLevel = 2,
                    -- The service van: hand tools, a jack, the loader crane
                    -- on its chassis, a scanner and a welder. No workshop
                    -- crane, machining or test bench.
                    kit = {"hand", "jack", "lightCrane", "scanner", "welding"},
                    -- fieldService: call-out fee and the
                    -- off-hours labor rate; quickFix: the quick fix of a
                    -- component fault (scripts/core/workshop/ADS_MobileWorkshop.lua).
                    features = {fieldService = true, quickFix = true},
                    -- Labor costs 20% more than at the dealer, parts and
                    -- materials cost the same. Inspections and additional
                    -- works bill labor only, so their price multiplier is the
                    -- labor markup as well.
                    pricing = {
                        priceMultiplier = 1.2,
                        laborRatePerHour = 144,
                        materialPriceMultiplier = 1.0,
                        partPriceMultiplier = 1.0,
                        laborPriceMultiplier = 1.2
                    },
                    timing = {
                        durationMultiplier = 1.0
                    },
                    -- Parts fitted in the field turn out defective more often.
                    quality = {
                        installDefectMultiplier = 1.5
                    },
                    maintainabilityLimits = {},
                    -- Minimum vehicle maintainability per service class and
                    -- operation (false: never). Maintainability tiers: low
                    -- below 1.0, average from 1.0, high from 1.1, workhorse
                    -- from 1.2. Classes without an entry are always served:
                    -- basic service, top-ups, lubrication and the visual and
                    -- standard inspection. The additional works need the
                    -- "additionalWorks" feature the mobile workshop lacks.
                    serviceLimits = {
                        coolant = {replace = 1.0},
                        driveline = {replace = 1.1}
                    }
                },
                OWN = {
                    id = "ads_spec_workshop_own",
                    order = 3,
                    titleKey = "ads_spec_workshop_own",
                    icon = "workshop_type_owned.dds",
                    color = {1.000, 0.727, 0.028, 1},
                    -- The dealer hours (F2: the reception no longer moves
                    -- them; overtime is a future mechanic).
                    schedule = {alwaysAvailableSetting = "OWN_ALWAYS_AVAILABLE"},
                    -- The equipment level stays at the top: the own workshop
                    -- gates its work by its staff and equipment instead
                    -- (workshopUpgrades, scripts/core/workshop/ADS_OwnWorkshop.lua).
                    equipmentLevel = 3,
                    -- Hand tools, a jack and a scanner; the bought equipment adds its
                    -- tools (OWN_WORKSHOP.EQUIPMENT.*.TOOLS).
                    kit = {"hand", "jack", "scanner"},
                    -- workshopUpgrades: the farm's staff works here;
                    -- workshopBuilding: the bought equipment and the bays.
                    features = {vehicleCleaning = true, additionalWorks = true, freeLabor = true,
                        workshopUpgrades = true, workshopBuilding = true},
                    -- The farm does the work itself: labor is free, parts,
                    -- materials and shop supplies are paid. An inspection is
                    -- labor only and therefore free; an additional work keeps
                    -- the previous own workshop price for its materials and
                    -- licences.
                    pricing = {
                        priceMultiplier = {default = 0.8, inspection = 0},
                        laborRatePerHour = 0,
                        materialPriceMultiplier = 1.0,
                        partPriceMultiplier = 1.0,
                        laborPriceMultiplier = 0
                    },
                    timing = {
                        durationMultiplier = 1.0
                    },
                    maintainabilityLimits = {},
                    serviceLimits = {}
                },
                -- The farm's own mobile workshop: a vanilla mobile workshop
                -- the farm owns (or one the farm marks with this type). It
                -- works like the own workshop (the farm's staff, or the
                -- player in person; no labor, no call-out fee, no off-hours
                -- surcharge) but without bays and with the tools of the
                -- mobile van instead of the bought equipment: its kit and its
                -- service limits are copied from MOBILE below, so the two
                -- vans never drift apart. Each staff member is in one place
                -- at a time (ADS_OwnWorkshop crew). No complete inspection
                -- (level 2) and no additional works.
                OWN_MOBILE = {
                    id = "ads_spec_workshop_own_mobile",
                    order = 6,
                    titleKey = "ads_spec_workshop_own_mobile",
                    icon = "workshop_type_mobile.dds",
                    color = {1.000, 0.727, 0.028, 1},
                    schedule = {alwaysAvailableSetting = "OWN_ALWAYS_AVAILABLE"},
                    equipmentLevel = 2,
                    features = {freeLabor = true, workshopUpgrades = true},
                    pricing = {
                        priceMultiplier = {default = 0.8, inspection = 0},
                        laborRatePerHour = 0,
                        materialPriceMultiplier = 1.0,
                        partPriceMultiplier = 1.0,
                        laborPriceMultiplier = 0
                    },
                    timing = {
                        durationMultiplier = 1.0
                    },
                    maintainabilityLimits = {}
                },
                -- Self-service: the player does the work in person
                -- (scripts/core/workshop/ADS_PlayerWorkshop.lua). No labor
                -- and no shop supplies are billed; a component comes from a
                -- parts box bought in the parts menu, so its part price is
                -- zero here. Fluids and consumables are paid as materials.
                -- Field kit only (level 1); the time runs in real seconds
                -- (PLAYER_WORKSHOP.SECONDS_PER_NORM_HOUR). Of the
                -- consumables the player changes only the boxed filters
                -- (the fluids, the grease, the battery and the air filter
                -- have their own physical items); no service packages; the
                -- present parts constrain quality; missing parts form a wishlist. Work
                -- orders are not accepted yet (submittable = false): the
                -- window shows the quotes while the self-service stages are
                -- built.
                PLAYER = {
                    id = "ads_spec_workshop_player",
                    order = 5,
                    titleKey = "ads_spec_workshop_player",
                    icon = "workshop_repair.dds",
                    color = {0.820, 0.420, 0.180, 1},
                    schedule = {alwaysAvailableSetting = "PLAYER_ALWAYS_AVAILABLE"},
                    equipmentLevel = 1,
                    -- The tool box with the wrench, a jack and a scanner; inside
                    -- the own workshop its equipment adds its tools.
                    kit = {"hand", "jack", "scanner"},
                    submittable = true,
                    -- No consumable work in the window: fluids, filters, battery and
                    -- grease are serviced by hand at the vehicle's points.
                    consumables = {},
                    servicePackages = false,
                    qualityChoice = false,
                    qualitySource = "nearbyParts",
                    features = {selfService = true},
                    pricing = {
                        priceMultiplier = {default = 1.0, inspection = 0},
                        laborRatePerHour = 0,
                        -- Nothing is charged for the work itself: the boxed part is paid when
                        -- bought, and the box disappears when its procedure finishes.
                        materialPriceMultiplier = 0,
                        partPriceMultiplier = 0,
                        laborPriceMultiplier = 0,
                        suppliesPriceMultiplier = 0
                    },
                }
            },

            -- Tools of the component work (F1, claude/part-service-requirements.md).
            -- A component lists per operation what the work physically needs
            -- (ADS_Components workshop.requires); a workshop type has a kit
            -- (TYPES.*.kit), the own workshop adds the tools of its bought
            -- equipment. Hand tools are everywhere. "scanner?" in a
            -- requirement is dropped for simple vehicles (maintainability from
            -- SIMPLE_MAINTAINABILITY: mechanical injection, no electronics);
            -- complexRequires adds tools below COMPLEX_MAINTAINABILITY
            -- (calibration after a transmission part change).
            TOOLS = {
                IDS = {"hand", "jack", "lift", "lightCrane", "heavyCrane", "scanner", "bench", "machining", "welding"},
                SIMPLE_MAINTAINABILITY = 1.2,
                COMPLEX_MAINTAINABILITY = 1.0
            },

            -- Equipment level a workshop needs for an inspection level: the
            -- complete diagnostics measures component stress and therefore
            -- needs the diagnostics bench (level 3), the lower levels do not.
            -- Levels: 1 field kit, 2 workshop tools, 3 diagnostics bench.
            INSPECTION_EQUIPMENT_LEVELS = {
                [1] = 1, BREAKDOWNS = 1,
                [2] = 1, CONSUMABLES = 1,
                [3] = 3, COMPONENTS = 3
            },

            -- Workshop maintenance presets. The interval shown in the UI is
            -- ADS_Config.getConsumablesWearIntervalHours() times
            -- intervalMultiplier, which marks the slot of the package in the
            -- recommended four-interval cycle: Basic -> Seasonal -> Basic ->
            -- Full. Every later package in that cycle is a superset of the
            -- ones before it.
            -- Consumable action IDs follow this format:
            -- consumable_<CONSUMABLE_CATALOG id>_<replace|top_up|lubricate>.
            -- Actions of consumables a vehicle does not have (loader grease,
            -- the HVLP oil and filter of a shared circuit) are dropped by the
            -- work order validation.
            -- Add, remove or reorder IDs here to change a package contents.
            SERVICE_PACKAGES = {
                {
                    id = "basic",
                    intervalMultiplier = 1,
                    titleKey = "ads_ws_package_basic",
                    title = "Basic service",
                    descriptionKey = "ads_ws_package_basic_description",
                    description = "Oil + filters / Lubrication",
                    icon = "workshop_basic_service.dds",
                    actionIds = {
                        "consumable_motorOil_replace",
                        "consumable_oilFilter_replace",
                        "consumable_airFilter_replace",
                        "consumable_workUnitLubrication_lubricate",
                        "consumable_harvestDriveLubrication_lubricate",
                        "consumable_harvestProcessingLubrication_lubricate",
                        "consumable_harvestUnloadingLubrication_lubricate",
                        "consumable_chassisLubrication_lubricate",
                        "consumable_loaderLubrication_lubricate",
                        "consumable_hitchLubrication_lubricate",
                        "consumable_ptoLubrication_lubricate"
                    }
                },
                {
                    id = "seasonal",
                    intervalMultiplier = 2,
                    titleKey = "ads_ws_package_seasonal",
                    title = "Seasonal service",
                    descriptionKey = "ads_ws_package_seasonal_description",
                    description = "Basic + fuel and hydraulic filters",
                    icon = "workshop_seasonal_service.dds",
                    actionIds = {
                        "consumable_motorOil_replace",
                        "consumable_oilFilter_replace",
                        "consumable_airFilter_replace",
                        "consumable_workUnitLubrication_lubricate",
                        "consumable_harvestDriveLubrication_lubricate",
                        "consumable_harvestProcessingLubrication_lubricate",
                        "consumable_harvestUnloadingLubrication_lubricate",
                        "consumable_chassisLubrication_lubricate",
                        "consumable_loaderLubrication_lubricate",
                        "consumable_hitchLubrication_lubricate",
                        "consumable_ptoLubrication_lubricate",
                        "consumable_fuelFilter_replace",
                        "consumable_transmissionHydraulicOilFilter_replace",
                        "consumable_hydraulicOilFilter_replace"
                    }
                },
                {
                    id = "full",
                    intervalMultiplier = 4,
                    titleKey = "ads_ws_package_full",
                    title = "Full service",
                    descriptionKey = "ads_ws_package_full_description",
                    description = "All fluids / All filters / Lubrication",
                    icon = "workshop_full_service.dds",
                    actionIds = {
                        "consumable_motorOil_replace",
                        "consumable_transmissionHydraulicOil_replace",
                        "consumable_hydraulicOil_replace",
                        "consumable_coolant_replace",
                        "consumable_oilFilter_replace",
                        "consumable_transmissionHydraulicOilFilter_replace",
                        "consumable_hydraulicOilFilter_replace",
                        "consumable_airFilter_replace",
                        "consumable_fuelFilter_replace",
                        "consumable_workUnitLubrication_lubricate",
                        "consumable_harvestDriveLubrication_lubricate",
                        "consumable_harvestProcessingLubrication_lubricate",
                        "consumable_harvestUnloadingLubrication_lubricate",
                        "consumable_chassisLubrication_lubricate",
                        "consumable_loaderLubrication_lubricate",
                        "consumable_hitchLubrication_lubricate",
                        "consumable_ptoLubrication_lubricate"
                    }
                }
            }
        },
        PARK_VEHICLE = true,
        INSTANT_INSPECTION = false,

        -- Paid workshop labor and fixed services only; material prices and
        -- appraisal references stay at their base values. Keep the setting
        -- key for existing savegames and the settings network schema.
        GLOBAL_SERVICE_PRICE_MULTIPLIER = 1.0,
        GLOBAL_SERVICE_TIME_MULTIPLIER = 1.0,

        -- Component workshop pricing.
        -- Labor costs 20% of the component base price per normative hour.
        COMPONENT_MIN_REPAIR_RESOURCE = 0.40,
        -- Poor repair (F2b): the breakdown is removed, but a random share of
        -- the component stress stays. The chance is per component class
        -- (complex: needs tools beyond hand tools and a jack) and is scaled
        -- by the defect multiplier of the executor (staff level, mobile van).
        BAD_REPAIR = {
            SIMPLE_CHANCE = 0.04,
            COMPLEX_CHANCE = 0.06,
            REMAINING_STRESS_MIN = 0.50,
            REMAINING_STRESS_MAX = 0.90
        },
        COMPONENT_LABOR_PRICE_RATIO_PER_HOUR = 0.20,
        COMPONENT_STATUS_REPLACEMENT_RESOURCE = 0.20,
        COMPONENT_STATUS_ATTENTION_RESOURCE = 0.40,
        COMPONENT_STATUS_PREVENTIVE_STRESS_RATIO = 0.80,
        COMPONENT_STATUS_ATTENTION_STRESS_RATIO = 0.60,

        -- Early-response multiplier for component repairs (REPAIR_COMPONENT
        -- only, never replacements). A repair is cheaper the earlier the
        -- player reacts to a breakdown and more expensive once it is
        -- terminal: piecewise linear through (0, 1-DISCOUNT_AT_ZERO),
        -- (NEUTRAL_PROGRESS, 1), (1, 1+SURCHARGE_AT_FULL), clamped to
        -- [MIN_MULTIPLIER, MAX_MULTIPLIER]. Zero discount disables the bonus.
        -- Warranty (scripts/core/workshop/ADS_DealerWorkshop.lua). Two kinds of coverage:
        -- the factory warranty of a new vehicle and the warranty on a part the
        -- dealer installed. Each lasts DURATION_MONTHS game months or a share
        -- of the lifespan in operating hours, whichever ends first: the vehicle
        -- lifespan for the factory warranty and the component lifespan
        -- (lifespan x nominal life) for a part. Any failure of a covered
        -- component within the coverage is repaired free of charge at the
        -- dealer, and a defect revealed by the complete inspection entitles to
        -- a free replacement. A claim can be declined only for substantial
        -- direct maintenance stress recorded before that component failed.
        -- Factory defects take priority; other coverage remains in force.
        WARRANTY = {
            ENABLED = true,
            DURATION_MONTHS = 12,
            LIFESPAN_SHARE = 0.2,
            -- A repair at the dealer is covered against a repeated failure
            -- of the component for the shorter of these terms (scaled per
            -- tier of the part in place like an installed part).
            REPAIR_DURATION_MONTHS = 6,
            REPAIR_LIFESPAN_SHARE = 0.1,
            -- Coverage length multiplier per installed part tier; a tier
            -- missing here or set to 0 gets no warranty on the work.
            PART_TIER_COVERAGE = {
                OEM = 1.0,
                AFTERMARKET = 0.5,
                PREMIUM = 1.5,
                USED = 0.0
            }
        },

        -- Shared actual-condition rules for leasing and warranty. Counters
        -- count system activity, not game time or replacement dates.
        CONDITION_MONITOR = {
            -- Both limits must be reached since installation or a proper repair.
            -- Only actual factor contributions with an unsuitable related
            -- consumable count. Heat, normal loads and battery are excluded.
            MIN_MAINTENANCE_STRESS = 0.10,
            MIN_MAINTENANCE_STRESS_SHARE = 0.25,
            -- Only time running with a real warning counts. Normal running
            -- closes an episode; switching the engine off pauses it.
            OPERATION_WARNINGS = {
                lowEngineOilPressure = {
                    ENABLED = true,
                    GRACE_MS = 10000,
                    FULL_MS = 30000,
                    RECOVERY_MS = 10000,
                    CRITICAL_MS = 30000,
                    SOURCE_COMPONENT = "engineOilPump",
                    CRITICAL_COMPONENT = "cylinderPistonCranktrain",
                    CRITICAL_FAILURE = "ENGINE_SEIZURE"
                }
            },
            -- The engine oil filter affects oil ageing, never the film directly.
            -- It still has its own service requirement and violation timer.
            STRESS_FACTORS = {
                gearOil = {"gearOilLubricationDeficit"},
                implementChainLubrication = {"implementChainGreaseDeficit"},
                motorOil = {"engineLubricationDeficit"},
                transmissionHydraulicOil = {"transmissionLubricationStress",
                    "finalDriveLubricationStress", "hydraulicLubricationDeficit", "hydraulicCavitation",
                    "hydraulicDryRun"},
                transmissionHydraulicOilFilter = {"transmissionLubricationStress",
                    "finalDriveLubricationStress", "hydraulicLubricationDeficit", "hydraulicCavitation"},
                -- Separate work hydraulics: their factors move from the UTTO to
                -- this oil (ADS_Consumables.getMaintenanceFactorIds).
                hydraulicOil = {"hydraulicLubricationDeficit", "hydraulicCavitation", "hydraulicDryRun",
                    "mowerMergerHydraulicLubricationDeficit",
                    "headerDriveHydraulicLubricationDeficit", "headerCylinderHydraulicLubricationDeficit"},
                hydraulicOilFilter = {"hydraulicLubricationDeficit", "hydraulicCavitation"},
                airFilter = {"airRestriction"},
                fuelFilter = {"fuelFilterRestriction"},
                workUnitLubrication = {"workUnitLubricationDeficit"},
                harvestDriveLubrication = {"harvestDriveLubricationDeficit"},
                harvestProcessingLubrication = {"harvestProcessingLubricationDeficit"},
                harvestUnloadingLubrication = {"harvestUnloadingLubricationDeficit"},
                chassisLubrication = {"steeringAxleGreaseDeficit"},
                loaderLubrication = {"loaderLubricationDeficit"},
                hitchLubrication = {"hitchGreaseDeficit"},
                ptoLubrication = {"ptoGreaseDeficit"},
                implementJointLubrication = {"implementJointGreaseDeficit"},
                implementBearingLubrication = {"implementBearingGreaseDeficit"},
                implementFasteners = {"implementLooseFasteners"}
            },
            -- Operating tolerance is measured from the return requirements,
            -- except for engine oil level, where it starts at the dipstick MIN.
            -- Battery condition is excluded from warranty and leasing checks.
            MIN_FLUID_LEVEL = 0.80,
            MIN_CONDITION = 0.50,
            OPERATING_THRESHOLD_TOLERANCE = 0.10,
            -- Existing component wear factors define which parts depend on
            -- each consumable; overlapping dependencies are charged once.
            COMPONENT_FACTORS = {
                gearOil = {"gearOilLubricationDeficit"},
                implementChainLubrication = {"implementChainGreaseDeficit"},
                motorOil = {"engineLubricationDeficit"},
                transmissionHydraulicOil = {"transmissionLubricationStress",
                    "finalDriveLubricationStress", "hydraulicLubricationDeficit", "hydraulicCavitation",
                    "hydraulicDryRun"},
                transmissionHydraulicOilFilter = {"transmissionLubricationStress",
                    "finalDriveLubricationStress", "hydraulicLubricationDeficit", "hydraulicCavitation"},
                -- Separate work hydraulics: their factors move from the UTTO to
                -- this oil (ADS_Consumables.getMaintenanceFactorIds).
                hydraulicOil = {"hydraulicLubricationDeficit", "hydraulicCavitation", "hydraulicDryRun"},
                hydraulicOilFilter = {"hydraulicLubricationDeficit", "hydraulicCavitation"},
                airFilter = {"airRestriction"},
                fuelFilter = {"fuelFilterRestriction"},
                coolant = {"coolantLevelDeficit", "coolantQualityDeficit", "engineOverheat"},
                chassisLubrication = {"steeringAxleGreaseDeficit"},
                hitchLubrication = {"hitchGreaseDeficit"},
                ptoLubrication = {"ptoGreaseDeficit"},
                loaderLubrication = {"loaderLubricationDeficit"},
                workUnitLubrication = {"workUnitLubricationDeficit"},
                harvestDriveLubrication = {"harvestDriveLubricationDeficit"},
                harvestProcessingLubrication = {"harvestProcessingLubricationDeficit"},
                harvestUnloadingLubrication = {"harvestUnloadingLubricationDeficit"},
                implementJointLubrication = {"implementJointGreaseDeficit"},
                implementBearingLubrication = {"implementBearingGreaseDeficit"},
                implementFasteners = {"implementLooseFasteners"}
            }
        },

        -- Seasonal dealer queue (scripts/core/workshop/ADS_DealerWorkshop.lua). A new
        -- order waits before its work starts: WORK_HOURS for an order with
        -- repair or service work, INSPECTION_HOURS for an inspection only.
        -- The values are game hours per period of the year (1 = March, 12 =
        -- February): long queues in the sowing and harvest seasons, almost
        -- none in winter. Every game day moves them by up to
        -- +/-DAILY_VARIATION. When an inspection with follow-up work finds
        -- work to do, the order waits the rest of the work queue before that
        -- work starts. Express service skips the queue for a surcharge of
        -- EXPRESS_LABOR_SURCHARGE on the labor price.
        -- Durations, ranges and badge thresholds use BASE_DAYS_PER_PERIOD:
        -- shorter months scale them by daysPerPeriod / BASE_DAYS_PER_PERIOD;
        -- longer months do not increase the queue. Assigned holds stay fixed.
        DEALER_QUEUE = {
            ENABLED = true,
            BASE_DAYS_PER_PERIOD = 3,
            WORK_HOURS = {4, 8, 6, 3, 8, 12, 10, 6, 2, 0.33, 0.33, 1},
            INSPECTION_HOURS = {0.25, 0.42, 0.33, 0.17, 0.42, 0.5, 0.5, 0.33, 0.08, 0, 0, 0.08},
            DAILY_VARIATION = 0.3,
            -- The day variation never leaves these ranges (game hours).
            WORK_HOURS_RANGE = {0.33, 12},
            INSPECTION_HOURS_RANGE = {0, 0.5},
            EXPRESS_LABOR_SURCHARGE = 0.3,
            -- Badge levels of the work queue: below SHORT_HOURS the queue
            -- reads as short, from LONG_HOURS on as long.
            SHORT_HOURS = 2,
            LONG_HOURS = 6
        },

        -- Mobile workshop (scripts/core/workshop/ADS_MobileWorkshop.lua), for a
        -- workshop type with the "fieldService" and "quickFix" features:
        --   - an order pays the non-refundable CALL_OUT_FEE unless the
        --     mechanic is still on site: a
        --     mobile work finished on the vehicle the same game day and the
        --     vehicle ran at most ON_SITE_OPERATING_HOURS since;
        --   - outside the dealer working hours the labor price rises by
        --     OFF_HOURS_LABOR_SURCHARGE;
        --   - every order waits for ARRIVAL_MINUTES after it starts (the
        --     off-hours range at night) while the mechanic drives out; an
        --     on-site mechanic skips the wait. The value moves inside the
        --     range once per game hour, the same on the server and clients;
        --   - the quick fix pulls every active fault of a component back by
        --     PROGRESS_REDUCTION of breakdown progress, once per fault, for
        --     PRICE_SHARE of the repair price at the mobile rate and
        --     LABOR_HOURS / maintainability of work. It is never available
        --     for a terminal fault or a component with quickFixAllowed =
        --     false (ADS_Components definitions).
        MOBILE_WORKSHOP = {
            ENABLED = true,
            CALL_OUT_FEE = 150,
            ON_SITE_OPERATING_HOURS = 0.1,
            OFF_HOURS_LABOR_SURCHARGE = 0.2,
            ARRIVAL_MINUTES = {30, 60},
            OFF_HOURS_ARRIVAL_MINUTES = {60, 90},
            QUICK_FIX = {
                PROGRESS_REDUCTION = 0.25,
                PRICE_SHARE = 0.25,
                LABOR_HOURS = 0.5
            }
        },

        -- Local transport: dispatch/loading fee and loaded road distance.
        -- The store class sets a minimum; mass (kg) and width (m) raise it
        -- for unusually large machines or vehicles in custom store categories.
        EVACUATION = {
            INSTANT = false,
            DELAY_HOURS = 1,
            ROAD_FACTOR = 1.25,
            ROUND = 5,
            CATEGORY_CLASS = {
                TRACTORSS = 2, TRACTORSM = 2, TRACTORSL = 3, TRUCKS = 3,
                FRONTLOADERVEHICLES = 2, TELELOADERVEHICLES = 2, WHEELLOADERVEHICLES = 3,
                FORESTRYHARVESTERS = 3, FORESTRYFORWARDERS = 3,
                HARVESTERS = 4, FORAGEHARVESTERS = 4, POTATOHARVESTING = 4,
                BEETHARVESTING = 4
            },
            RATES = {
                {CALLOUT = 150, PER_KM = 3, MIN_MASS = 0, MIN_WIDTH = 0},
                {CALLOUT = 325, PER_KM = 4.5, MIN_MASS = 3500, MIN_WIDTH = 2.6},
                {CALLOUT = 575, PER_KM = 5.5, MIN_MASS = 9000, MIN_WIDTH = 3.2},
                {CALLOUT = 850, PER_KM = 7, MIN_MASS = 18000, MIN_WIDTH = 4}
            }
        },

        -- Self-service (scripts/core/workshop/ADS_PlayerWorkshop.lua): real
        -- seconds one norm hour of work takes the player (settings menu);
        -- the work zone around the vehicle body where the player with the
        -- impact wrench opens the window, and how far from the body its
        -- tool box may stand (metres). Window preparation takes real ms;
        -- physical parts are scanned on a timer, within the location radius.
        PLAYER_WORKSHOP = {
            SECONDS_PER_NORM_HOUR = 60,
            WORK_ZONE = 3,
            OPEN_DURATION = 1000, -- ms after the hold starts the preparation
            ORDER_SYNC_TIMEOUT_MS = 10000, -- wait for the work order after the server starts the session
            PARTS_RADIUS_FIELD = 10,
            PARTS_RADIUS_WORKSHOP = 30,
            PARTS_SCAN_INTERVAL = 1000,
            DISMANTLE_TIME_SHARE = 0.45,
            INSTALL_TIME_SHARE = 0.55,
            DISMANTLED_DROP_BACK_METERS = 0.85,
            DISMANTLED_DROP_SIDE_METERS = 0.55,
            DISMANTLED_DROP_HEIGHT_METERS = 0.15,
            -- Optional in-world bolts mini-game for manual component dismantling
            -- (auto-dismantle pill lets work finish passively on the timer).
            MINIGAME = {
                ENABLED = true,
                MIN_BOLTS = 6,
                MAX_BOLTS = 12,
                MIN_HIT_INTERVAL_MS = 200,
                UNBOLT_FILL_MS = 1270,
                UNBOLT_DECAY_MS = 280,
                GREEN_ZONE_MIN = 0.65,
                GREEN_ZONE_MAX = 0.85,
                GREEN_ZONE_MIN_SCALE = 1 / 3,
                SEAT_RING_DURATION_MS = 2500,
                SEAT_START_DIAM = 0.322,
                SEAT_END_DIAM = 0.064,
                SEAT_TARGET_INNER_DIAM = 0.121,
                SEAT_TARGET_OUTER_DIAM = 0.147,
                SEAT_MISS_GROWTH = 1.20,
                SEAT_MAX_MISS_STEPS = 7,
                INSTALL_GREEN_START_CENTER = 0.62,
                INSTALL_GREEN_END_CENTER = 0.86,
                DROP_PENALTY_MS = 5000,
                REPAIR_TOTAL_NODES = 6,
                REPAIR_MIN_FAULTS = 2,
                REPAIR_MAX_FAULTS = 4,
                REPAIR_INSPECT_MS = 380,
                REPAIR_HOLD_TARGET_MS = 1800,
                REPAIR_HOLD_DECAY_RATE = 0.25,
                REPAIR_RISE_SPEED = 0.88,
                REPAIR_FALL_SPEED = 0.62,
                REPAIR_ZONE_WIDTH = 0.25,
                REPAIR_ZONE_FINAL_WIDTH = 0.10,
                REPAIR_ZONE_DRIFT_AMP = 0.07,
                REPAIR_ZONE_DRIFT_HZ = 0.42,
                REPAIR_RED_THRESHOLD = 0.84,
                REPAIR_RED_LIMIT_MS = 0,
                REPAIR_OVERHEAT_MS = 2600
            },
            -- Inspection by zones with the impact wrench (ADS_Maintenance,
            -- FIELD ZONE INSPECTION). A component belongs to the zone of its
            -- assembly; a zone's components list moves single components
            -- (the alternator shares the belt drive with the coolant pump
            -- and the fan, the starter sits on the engine). All zones at one
            -- depth take one inspection of that depth; a zone takes the share
            -- of its components' diagnostic difficulty, at least MIN_SCAN_MS.
            -- icon: the component icon the zone point shows. anchors place the
            -- zone point beside the first existing service point of the list: {point key, lift m, shift along m}, as
            -- SERVICE_POINTS.FINDING_ANCHORS (ADS_ServicePoints).
            INSPECTION_ZONES = {
                MIN_SCAN_MS = 1000,
                -- Typical small/medium tractor count when a loader has no carrier to time against.
                FRONT_LOADER_REFERENCE_COMPONENTS = 26,
                DEFAULT_DIAGNOSTIC_DIFFICULTY = 0.5,
                LIST = {
                    {id = "engine", icon = "cylinderPistonCranktrain",
                        assemblies = {"engineCore", "engineAirAndLubrication", "coldStart", "fuelInjection", "engineElectronics"},
                        components = {"starterMotor"},
                        anchors = {{"motorOil", 0.45, 0.25}}},
                    {id = "engineFront", icon = "radiator",
                        assemblies = {"coolingCircuit"},
                        components = {"alternator"},
                        anchors = {{"radiator", 0.35, 0}, {"coolant", 0.40, 0}}},
                    {id = "transmission", icon = "powershiftGearSet",
                        assemblies = {"tractionCoupling", "gearbox"},
                        components = {"mainHydraulicPump"},
                        anchors = {{"transmissionHydraulicOil", 0.45, 0.20}}},
                    {id = "rearAxle", icon = "differentialFinalDrive",
                        assemblies = {"finalDrive", "ptoDrive", "rearHitch", "braking"},
                        components = {"hydraulicValveBlock", "hydraulicHoses"},
                        anchors = {{"hitchLubrication", 0.40, 0}, {"transmissionHydraulicOil", 0.45, -0.50}}},
                    {id = "frontAxle", icon = "frontDriveAxle",
                        assemblies = {"frontAxle", "steering"},
                        anchors = {{"chassisLubrication", 0.35, 0}, {"motorOil", -0.30, 0.60}}},
                    {id = "workEquipment", icon = "workEquipmentHydraulicCylinders",
                        assemblies = {"workEquipment"},
                        anchors = {{"loaderLubrication", 0.40, 0}, {"workUnitLubrication", 0.40, 0},
                            {"hydraulicOil", 0.40, 0}}},
                    {id = "tracks", icon = "trackTensioner",
                        assemblies = {"trackRunningGear"},
                        anchors = {{"chassisLubrication", 0, 0.50}, {"transmissionHydraulicOil", -0.30, 0}}},
                    {id = "harvest", icon = "threshingSeparationUnit",
                        assemblies = {"harvestDriveAssembly", "harvestProcessing", "harvestUnloading"},
                        anchors = {{"workUnitLubrication", 0.40, 0}, {"airIntake", -0.40, 0},
                            {"motorOil", 0.50, -0.80}}},
                    {id = "implementWorkingTools", icon = "harrowDiscs", label = "ads_component_assembly_implement_working_tools",
                        assemblies = {"implementWorkingTools"},
                        anchors = {{"implementBearingLubrication", 0.25, 0}, {"inspection", 0.45, -0.65}}},
                    {id = "mowerMechanisms", icon = "mowerBar", label = "ads_component_assembly_mower_mechanisms",
                        assemblies = {"mowerMechanisms"},
                        anchors = {{"implementBearingLubrication", 0.25, 0}, {"workUnitLubrication", 0.25, 0},
                            {"inspection", 0.45, -0.65}}},
                    {id = "headerMechanisms", icon = "harvestDrive", label = "ads_component_assembly_header_mechanisms",
                        assemblies = {"headerMechanisms"},
                        anchors = {{"implementBearingLubrication", 0.25, 0}, {"inspection", 0.45, -0.65}}},
                    {id = "seedOpeners", icon = "seedOpeners", label = "ads_component_seed_openers",
                        components = {"seedOpeners"},
                        anchors = {{"seedOpeners", 0, 0}}},
                    {id = "seedRowUnits", icon = "seedRowUnits", label = "ads_component_seed_row_units",
                        components = {"seedRowUnits"},
                        anchors = {{"seedRowUnits", 0, 0}}},
                    {id = "seedMeter", icon = "seedMeter", label = "ads_component_seed_meter",
                        components = {"seedMeter"},
                        anchors = {{"seedMeter", 0, 0}}},
                    {id = "seedMeterDrive", icon = "harvestDrive", label = "ads_component_seed_meter_drive",
                        components = {"seedMechanicalMeterDrive", "seedElectricMeterDrive", "seedHydraulicMeterDrive"},
                        anchors = {{"seedMeterDrive", 0, 0}}},
                    {id = "seedFan", icon = "coolingFanDrive", label = "ads_component_seed_fan",
                        components = {"seedMechanicalFan", "seedHydraulicFan"},
                        anchors = {{"seedFan", 0, 0}}},
                    {id = "seedDistribution", icon = "seedDistribution", label = "ads_component_seed_distribution",
                        components = {"seedDistribution"},
                        anchors = {{"seedDistribution", 0, 0}}},
                    {id = "implementHydraulics", icon = "implementHydraulicCylinders", label = "ads_component_assembly_implement_hydraulics",
                        assemblies = {"implementHydraulics"},
                        anchors = {{"implementJointLubrication", 0.30, 0}, {"inspection", 0.40, 0.40}}},
                    {id = "implementChassis", icon = "implementFrame", label = "ads_component_assembly_implement_chassis",
                        assemblies = {"implementChassis"},
                        anchors = {{"implementJointLubrication", 0.25, 0.25}, {"inspection", 0.15, 0}}}
                }
            }
        },

        -- Own workshop upgrades (scripts/core/workshop/ADS_OwnWorkshop.lua). Without
        -- staff and equipment the own workshop is a garage: the farmer works
        -- slowly and by day, one vehicle at a time, and can do the basic work
        -- only. Staff (one per profession, level 1-3) and equipment unlock
        -- work, speed it up and raise its quality. Staff costs a monthly
        -- salary at every change of the month; firing pays SEVERANCE_MONTHS of
        -- salary. Every plan item takes its time: hiring HIRE_HOURS, a
        -- training level TRAINING_HOURS, the installation of equipment
        -- INSTALL_HOURS; items run in parallel, a training waits for its hire
        -- or the previous training. Sold equipment returns
        -- EQUIPMENT_SELL_REFUND of its price.
        -- Tables indexed by level hold the values for level 0 (no one hired)
        -- to level 3 in this order.
        OWN_WORKSHOP = {
            MANAGEMENT_ENABLED = true, -- Off: full staff/equipment without changing the farm's purchases.
            CONTRACTOR_STAFF_ENABLED = true, -- Loaded Contractor manages staff; ADS staff and training stay paused.
            -- Management UI refresh, including on-foot building access.
            MANAGEMENT_UPDATE_DELAY = 1000,
            -- Adjustable costs and plan durations; 0 disables the cost or wait.
            SALARY_MULTIPLIER = 1.0, -- Salaries and training; rounded to tens.
            EQUIPMENT_PRICE_MULTIPLIER = 1.0,
            UPGRADE_TIME_MULTIPLIER = 1.0,
            ENABLED = true,
            HIRE_HOURS = 24,
            TRAINING_HOURS = 48,
            INSTALL_HOURS = 24,
            EQUIPMENT_SELL_REFUND = 0.5,
            SEVERANCE_MONTHS = 1,
            -- Staff (F2, claude/own-workshop-staff-spec.md). Level tables:
            -- index 1 = nobody hired, then levels 1..3. DURATION: work time
            -- of the trade against the dealer norm; INSTALL_DEFECT: defect
            -- chance of an installed part; REPAIR_RESTORE: {min, max} share of
            -- resource a repair restores (uniform random), false: none.
            STAFF = {
                -- Opens all work except the repair of electronics; mechanical
                -- work and the replacement of electrical parts.
                mechanic = {
                    order = 1,
                    SALARY = {600, 1000, 1600},
                    TRAINING_COST = {3000, 6000},
                    DURATION = {2.0, 2.0, 1.0, 0.5},
                    INSTALL_DEFECT_MULTIPLIER = {2.0, 2.0, 1.0, 0.0},
                    REPAIR_RESTORE = {false, false, {0.01, 0.10}, {0.05, 0.20}}
                },
                -- Opens the complete inspection, tuning and the repair of
                -- electronics; inspections and electronics repair.
                diagnostician = {
                    order = 2,
                    SALARY = {800, 1300, 2000},
                    TRAINING_COST = {4000, 8000},
                    DURATION = {2.0, 2.0, 1.0, 0.5},
                    INSTALL_DEFECT_MULTIPLIER = {2.0, 2.0, 1.0, 0.0},
                    REPAIR_RESTORE = {false, false, {0.01, 0.10}, {0.05, 0.20}}
                },
                -- Opens parallel work (bays); every work of the workshop is
                -- faster. Taking vehicles of bots and other players: TODO.
                receptionist = {
                    order = 3,
                    SALARY = {300, 500, 800},
                    TRAINING_COST = {2500, 5000},
                    BAYS = {1, 2, 3, 4},
                    DURATION = {1.0, 0.9, 0.8, 0.7}
                },
                -- Buys missing parts from the catalog; hired only with the
                -- parts storage (REQUIRES_EQUIPMENT).
                storekeeper = {
                    order = 4,
                    SALARY = {300, 500, 800},
                    TRAINING_COST = {2000, 4000},
                    REQUIRES_EQUIPMENT = "partsStorage",
                    PART_DISCOUNT = {0.0, 0.0, 0.05, 0.10},
                    -- Bonus over the ordinary residual sale value (level 0..3).
                    PART_SALE_BONUS = {0.0, 0.0, 0.05, 0.10}
                },
                -- Body works, repaint, protective treatment. REPAINT_PRICE:
                -- share of the dealer repaint price (F3).
                bodyworker = {
                    order = 5,
                    SALARY = {500, 900, 1400},
                    TRAINING_COST = {3000, 6000},
                    DURATION = {2.0, 2.0, 1.0, 0.5},
                    REPAINT_PRICE = {1.0, 1.0, 0.5, 0.2}
                }
            },
            EQUIPMENT = {
                -- TOOLS: what the equipment adds to the workshop kit
                -- (WORKSHOP.TOOLS); ICON overrides the own_equipment_<id> icon.
                lift = {order = 1, PRICE = 15000, TOOLS = {"lift"}},
                crane = {order = 2, PRICE = 20000, TOOLS = {"lightCrane", "heavyCrane"}},
                machiningShop = {order = 3, PRICE = 18000, TOOLS = {"machining"}},
                weldingStation = {order = 4, PRICE = 5000, TOOLS = {"welding"}},
                diagnosticBench = {order = 5, PRICE = 25000, TOOLS = {"scanner", "bench"}},
                partsStorage = {order = 6, PRICE = 12000},
                paintBooth = {order = 7, PRICE = 30000}
            }
        },

        EARLY_RESPONSE = {
            DISCOUNT_AT_ZERO = 0.20,
            SURCHARGE_AT_FULL = 0.20,
            NEUTRAL_PROGRESS = 0.50,
            MIN_MULTIPLIER = 0.80,
            MAX_MULTIPLIER = 1.20
        },

        -- Shared workshop condition bands for filters, batteries and
        -- lubrication points.
        CONSUMABLE_STATUS_CRITICAL_CONDITION = 0.50,
        CONSUMABLE_STATUS_NORMAL_CONDITION = 0.65,

        -- Consumable workshop pricing constants. Calculation code lives in
        -- scripts/core/ADS_Maintenance.lua; no prices are duplicated in UI.
        CONSUMABLE_PRICING = {
            DEFAULT_QUALITY = "ORIGINAL",
            REFERENCE_VEHICLE_PRICE = 100000,

            -- Used by vehicle-price-scaled filters. Fluids use explicit prices
            -- per litre, graded consumables explicit prices per grade and tier.
            QUALITY_MULTIPLIERS = {
                LIZARD = 0.75,
                ORIGINAL = 1.0,
                PREMIUM = 1.25
            },

            SHOP_SUPPLIES = {
                MATERIAL_RATE = 0.10,
                MINIMUM_PER_ORDER = 40
            },

            -- Workshop fluid prices; a 10 l shop canister costs exactly 10 litres
            -- of these (the canister is the retail reference price).
            FLUIDS = {
                gearOil = {
                    SERVICE_CLASS = "driveline",
                    PRICE_PER_LITER = {LIZARD = 5.5, ORIGINAL = 9, PREMIUM = 13},
                    LABOR_HOURS = {TOP_UP = 0.35, REPLACE = 0.65}
                },
                motorOil = {
                    SERVICE_CLASS = "basic",
                    PRICE_PER_LITER = {LIZARD = 4.5, ORIGINAL = 7.5, PREMIUM = 10.5},
                    LABOR_HOURS = {TOP_UP = 0.40, REPLACE = 0.40}
                },
                transmissionHydraulicOil = {
                    SERVICE_CLASS = "driveline",
                    PRICE_PER_LITER = {LIZARD = 5.0, ORIGINAL = 8.5, PREMIUM = 12.0},
                    LABOR_HOURS = {TOP_UP = 1.20, REPLACE = 1.20}
                },
                -- HVLP 46 of separate work hydraulics: cheaper than UTTO, an
                -- open tank with a sight glass is quicker to serve.
                hydraulicOil = {
                    SERVICE_CLASS = "driveline",
                    PRICE_PER_LITER = {LIZARD = 4.4, ORIGINAL = 7.4, PREMIUM = 10.4},
                    LABOR_HOURS = {TOP_UP = 0.60, REPLACE = 1.00}
                },
                coolant = {
                    SERVICE_CLASS = "coolant",
                    PRICE_PER_LITER = {LIZARD = 3.9, ORIGINAL = 6.5, PREMIUM = 9.0},
                    LABOR_HOURS = {TOP_UP = 0.80, REPLACE = 0.80}
                }
            },

            -- Shop rounding of fluid containers. 200 l drums on pallets are
            -- sold wholesale: litres x workshop price x BULK_PRICE_MULTIPLIER,
            -- rounded per drum to DRUM_PRICE_STEP.
            FLUID_CONTAINERS = {
                CANISTER_PRICE_STEP = 5,
                DRUM_BULK_PRICE_MULTIPLIER = 0.85,
                DRUM_PRICE_STEP = 50
            },

            -- One 400 g grease cartridge per grease type (CONSUMABLES.GREASE_TYPES).
            GREASE_CARTRIDGES = {
                LIZARD = 8,
                ORIGINAL = 14,
                PREMIUM = 20
            },
            -- Grease in one cartridge [g]: the workshop price per gram of grease.
            GREASE_CARTRIDGE_GRAMS = 400,
            -- Boxes of 5 and 10 cartridges: count x cartridge price x multiplier.
            GREASE_BOX_PRICE_MULTIPLIER = 0.9,

            -- Chain-oil retail prices by bottle count; each bottle holds 500 ml.
            CHAIN_OIL_BOTTLE_ML = 500,
            CHAIN_OIL_BOTTLES = { [1] = 8, [5] = 36, [10] = 72 },

            FILTERS = {
                oilFilter = {
                    SERVICE_CLASS = "basic",
                    BASE_PRICE = 70,
                    -- Filter tier spread (all filters, air filter prices alike):
                    -- cheap aftermarket x0.45, premium media x1.6 as in reality.
                    -- Changed every service, Premium is an overpay that heavy
                    -- work needs; a player who skips changes in light work saves
                    -- money but still pays more than with Lizard.
                    QUALITY_MULTIPLIERS = {LIZARD = 0.45, ORIGINAL = 1.0, PREMIUM = 1.6},
                    VEHICLE_PRICE_EXPONENT = 0.25,
                    SCALE_MIN = 0.75,
                    SCALE_MAX = 1.60,
                    LABOR_HOURS = 0.20
                },
                fuelFilter = {
                    SERVICE_CLASS = "basic",
                    BASE_PRICE = 90,
                    -- Filter tier spread, see oilFilter.
                    QUALITY_MULTIPLIERS = {LIZARD = 0.45, ORIGINAL = 1.0, PREMIUM = 1.6},
                    VEHICLE_PRICE_EXPONENT = 0.25,
                    SCALE_MIN = 0.75,
                    SCALE_MAX = 1.60,
                    LABOR_HOURS = 0.35
                },
                transmissionHydraulicOilFilter = {
                    SERVICE_CLASS = "driveline",
                    BASE_PRICE = 180,
                    -- Filter tier spread, see oilFilter.
                    QUALITY_MULTIPLIERS = {LIZARD = 0.45, ORIGINAL = 1.0, PREMIUM = 1.6},
                    VEHICLE_PRICE_EXPONENT = 0.40,
                    SCALE_MIN = 0.70,
                    SCALE_MAX = 2.00,
                    LABOR_HOURS = 0.50
                },
                -- Return-line filter on the hydraulic tank.
                hydraulicOilFilter = {
                    SERVICE_CLASS = "driveline",
                    BASE_PRICE = 150,
                    -- Filter tier spread, see oilFilter.
                    QUALITY_MULTIPLIERS = {LIZARD = 0.45, ORIGINAL = 1.0, PREMIUM = 1.6},
                    VEHICLE_PRICE_EXPONENT = 0.40,
                    SCALE_MIN = 0.70,
                    SCALE_MAX = 2.00,
                    LABOR_HOURS = 0.40
                }
            },

            -- Consumables sold as fixed-size parts (VEHICLE_PROFILE.CONSUMABLE_GRADES).
            -- The price depends only on the size grade and quality tier, never on
            -- the vehicle price: the workshop bills exactly what the shop part
            -- costs. Labor grows with the part size.
            GRADED_CONSUMABLES = {
                airFilter = {
                    SERVICE_CLASS = "basic",
                    PRICES = {
                        S = {LIZARD = 23, ORIGINAL = 50, PREMIUM = 80},
                        M = {LIZARD = 41, ORIGINAL = 90, PREMIUM = 144},
                        L = {LIZARD = 72, ORIGINAL = 160, PREMIUM = 256}
                    },
                    LABOR_HOURS = {S = 0.20, M = 0.25, L = 0.35}
                },
                battery = {
                    SERVICE_CLASS = "basic",
                    PRICES = {
                        S = {LIZARD = 115, ORIGINAL = 190, PREMIUM = 305},
                        M = {LIZARD = 150, ORIGINAL = 250, PREMIUM = 400},
                        L = {LIZARD = 235, ORIGINAL = 390, PREMIUM = 625}
                    },
                    LABOR_HOURS = {S = 0.40, M = 0.50, L = 0.70}
                }
            },

            -- Grease service per lubrication point: labour hours, and the
            -- grease the point takes (ADS_Consumables.getLubricationPointGrams)
            -- at the cartridge price per gram of the chosen quality
            -- (GREASE_CARTRIDGES / GREASE_CARTRIDGE_GRAMS). MATERIAL_PRICE is
            -- the Original fallback without a vehicle. Excluded from the
            -- minimum workshop-supplies charge.
            LUBRICATION = {
                implementJointLubrication = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 2,
                    LABOR_HOURS = 0.20
                },
                implementChainLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 2, LABOR_HOURS = 0.20},
                implementBearingLubrication = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 2,
                    LABOR_HOURS = 0.20
                },
                hitchLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 1, LABOR_HOURS = 0.06},
                ptoLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 1, LABOR_HOURS = 0.04},
                chassisLubrication = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 2,
                    LABOR_HOURS = 0.20
                },
                loaderLubrication = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 3,
                    LABOR_HOURS = 0.25
                },
                harvestDriveLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 2, LABOR_HOURS = 0.15},
                harvestProcessingLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 2, LABOR_HOURS = 0.15},
                harvestUnloadingLubrication = {SERVICE_CLASS = "basic", MATERIAL_PRICE = 2, LABOR_HOURS = 0.10},
                workUnitLubrication = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 5,
                    LABOR_HOURS = 0.40
                }
            },
            FASTENERS = {
                implementFasteners = {
                    SERVICE_CLASS = "basic",
                    MATERIAL_PRICE = 0,
                    LABOR_HOURS = 0.25
                }
            }
        },

        INSPECTION_TIME = 1 * 3600000,
        INSPECTION_TIME_MULTIPLIERS = {
            [1] = 1.0,  STANDARD = 1.0,
            [2] = 0.1,  VISUAL   = 0.1,
            [3] = 4.0,  COMPLETE = 4.0,
        },
        MAINTENANCE_TIME = 6 * 3600000,
        REPAIR_TIME = 4 * 3600000,
        REPAIR_TIME_MULTIPLIERS = {
            [1] = 1.0, MEDIUM = 1.0,
            [2] = 2.0, HIGH = 2.0,
        },
        -- Legacy string and numeric keys are populated from PART_TIERS below.
        PARTS_PRICE_MULTIPLIERS = {},
        INSPECTION_PRICE_MULTIPLIERS = {
            [1] = 1.0, STANDARD = 1.0,
            [2] = 0.1, VISUAL   = 0.1,
            [3] = 4.0, COMPLETE = 4.0,
        },
        INSPECTION_PRICE_LIMITS = {
            [1] = {min = 20,  max = 400},  STANDARD = {min = 20,  max = 400},
            [2] = {min = 8,   max = 100},  VISUAL   = {min = 8,   max = 100},
            [3] = {min = 100, max = 1600}, COMPLETE = {min = 100, max = 1600},
        },
        -- Implements are simpler to inspect than motorized vehicles: scales
        -- their inspection price and its upper limit, the lower limit stays.
        IMPLEMENT_INSPECTION_PRICE_MULTIPLIER = 0.5,

        -- Additional works are priced as a share of the configured new
        -- vehicle price and clamped to an absolute range, so a repaint or a
        -- firmware change stays sensible on both cheap and expensive machines.
        -- baseHours is the workshop time before the global time multiplier.
        -- Works sharing an exclusiveGroup are mutually exclusive: only one of
        -- them can be installed on a vehicle and only one can enter an order.
        -- A work with a stateId installs that condition state when completed;
        -- the factory choice has no state of its own and removes the states
        -- of its alternatives. requiredMod accepts a mod ID or a list of alternative IDs
        -- and gates installation. requiredModTitle supplies the workshop label.
        -- requiredApplicability names an ADS_Components applicability the
        -- vehicle must have (engine firmware needs an electronic engine
        -- control unit). A factory choice stays orderable while one of its
        -- alternatives is installed, so a legacy install can be rolled back.
        -- Unavailable works are never hidden: the card names the reason.
        -- A work with repaintsVehicle resets the paint
        -- wear. A work with repaintPrice is a full repaint priced like a real
        -- one (F3): BASE + NEW_PRICE_RATIO of the new vehicle price, clamped
        -- to MIN..MAX and rounded to ROUND, whatever the paint wear; the own
        -- workshop scales it by its bodyworker (STAFF.bodyworker.REPAINT_PRICE).
        ADDITIONAL_WORKS = {
            {
                id = "bodyProtectiveTreatment",
                section = "body",
                icon = "workshop_body_protective_treatment.dds",
                nameKey = "ads_ws_additional_body_protective_treatment_name",
                name = "Protective body treatment",
                descriptionKey = "ads_ws_additional_body_protective_treatment_description",
                description = "Wax and polymer protection for paint and metal.\nSignificantly slows paint wear.",
                priceRatio = 0.006,
                minPrice = 300,
                maxPrice = 4000,
                baseHours = 2.0,
                stateId = "BODY_PROTECTIVE_TREATMENT"
            },
            {
                id = "fullRepaint",
                section = "body",
                icon = "workshop_full_repaint.dds",
                nameKey = "ads_ws_additional_full_repaint_name",
                name = "Full repaint",
                descriptionKey = "ads_ws_additional_full_repaint_description",
                description = "Complete body repaint with surface preparation",
                repaintPrice = {BASE = 4000, NEW_PRICE_RATIO = 0.03, MIN = 5000, MAX = 40000, ROUND = 1000},
                repaintsVehicle = true,
                baseHours = 8.0
            },
            {
                id = "engineFactoryFirmware",
                section = "engine",
                icon = "workshop_engine_factory_firmware.dds",
                nameKey = "ads_ws_additional_engine_factory_firmware_name",
                name = "Engine: Factory firmware",
                descriptionKey = "ads_ws_additional_engine_factory_firmware_description",
                description = "Stock manufacturer calibration.\nOriginal torque, fuel consumption and engine wear.",
                priceRatio = 0.005,
                minPrice = 300,
                maxPrice = 2500,
                baseHours = 1.5,
                exclusiveGroup = "engineFirmware",
                requiredApplicability = "electronicEngineControl"
            },
            {
                id = "engineChipTuning",
                section = "engine",
                icon = "workshop_engine_chip_tuning.dds",
                nameKey = "ads_ws_additional_engine_chip_tuning_name",
                name = "Engine: Power firmware",
                descriptionKey = "ads_ws_additional_engine_chip_tuning_description",
                description = "Maximum engine output at the cost of fuel and wear.\nTorque +10%\nFuel consumption +10%\nEngine wear +15%\nRuns hotter.",
                priceRatio = 0.018,
                minPrice = 1000,
                maxPrice = 9000,
                baseHours = 3.5,
                exclusiveGroup = "engineFirmware",
                requiredApplicability = "electronicEngineControl",
                stateId = "ENGINE_POWER_FIRMWARE"
            },
            {
                id = "engineEconomyFirmware",
                section = "engine",
                icon = "workshop_engine_economy_firmware.dds",
                nameKey = "ads_ws_additional_engine_economy_firmware_name",
                name = "Engine: Economy firmware",
                descriptionKey = "ads_ws_additional_engine_economy_firmware_description",
                description = "Smooth calibration for lower running costs.\nTorque -5%\nFuel consumption -15%\nEngine wear -10%.",
                priceRatio = 0.010,
                minPrice = 600,
                maxPrice = 5000,
                baseHours = 2.0,
                exclusiveGroup = "engineFirmware",
                requiredApplicability = "electronicEngineControl",
                stateId = "ENGINE_ECONOMY_FIRMWARE"
            },
            {
                id = "transmissionFactoryReset",
                section = "transmission",
                icon = "workshop_transmission_factory_tuning.dds",
                nameKey = "ads_ws_additional_transmission_factory_reset_name",
                name = "Transmission: Factory settings",
                descriptionKey = "ads_ws_additional_transmission_factory_reset_description",
                description = "Stock manufacturer shift strategy.\nOriginal low-speed traction and top speed.",
                priceRatio = 0.005,
                minPrice = 300,
                maxPrice = 2500,
                baseHours = 1.5,
                exclusiveGroup = "transmissionTuning"
            },
            {
                id = "transmissionFieldTuning",
                section = "transmission",
                icon = "workshop_transmission_field_tuning.dds",
                nameKey = "ads_ws_additional_transmission_field_tuning_name",
                name = "Transmission: Field settings",
                descriptionKey = "ads_ws_additional_transmission_field_tuning_description",
                description = "Setup for fieldwork and heavy pulling at low speed.\nLow-speed pulling power +12%\nTop speed -4%.",
                priceRatio = 0.008,
                minPrice = 500,
                maxPrice = 4000,
                baseHours = 2.5,
                exclusiveGroup = "transmissionTuning",
                stateId = "FIELD_TRANSMISSION_TUNING"
            },
            {
                id = "transmissionTransportTuning",
                section = "transmission",
                icon = "workshop_transmission_transport_tuning.dds",
                nameKey = "ads_ws_additional_transmission_transport_tuning_name",
                name = "Transmission: Transport settings",
                descriptionKey = "ads_ws_additional_transmission_transport_tuning_description",
                description = "Setup for road transport and hauling.\nEffective gearing -8% above 20 km/h\nTop speed +8% (capped at +5 km/h).",
                priceRatio = 0.008,
                minPrice = 500,
                maxPrice = 4000,
                baseHours = 2.0,
                exclusiveGroup = "transmissionTuning",
                stateId = "TRANSPORT_TRANSMISSION_TUNING"
            },
            {
                -- Replaces the stock fan drive with a new reversible one: the
                -- quote is the stock part price times partPriceMultiplier plus
                -- the replacement labor times laborMultiplier, the work resets
                -- the replaced component, and the same multiplier keeps pricing
                -- later replacements of that component while it is installed.
                -- The single-member group shows the installed upgrade as active.
                id = "reversibleCoolingFan",
                section = "upgrades",
                icon = "workshop_cleanfix.dds",
                nameKey = "ads_ws_additional_reversible_cooling_fan_name",
                name = "Reversible cooling fan",
                descriptionKey = "ads_ws_additional_reversible_cooling_fan_description",
                description = "Replaces the cooling fan drive with a new reversible one.\nHold the radiator blow-out key in the cab to clear dust from the radiator and air intakes.",
                replacesComponent = "coolingFanDrive",
                partPriceMultiplier = 2.5,
                laborMultiplier = 1.5,
                exclusiveGroup = "reversibleCoolingFan",
                stateId = "REVERSIBLE_COOLING_FAN",
                remove = {id = "standardCoolingFan", text = "standard_fan", replacesComponent = "coolingFanDrive"}
            },
            {
                -- Compressed-air outlet for the shop blow gun on machines without one from the
                -- factory. The state is only an installation mark; the gun is bought separately.
                id = "serviceAirKit",
                section = "upgrades",
                -- Placeholder until a dedicated icon is drawn.
                icon = "workshop_performance_cooling.dds",
                nameKey = "ads_ws_additional_service_air_kit_name",
                name = "Service air kit",
                descriptionKey = "ads_ws_additional_service_air_kit_description",
                description = "Onboard compressed air with a reservoir and a quick coupling.\nConnect the blow gun to clean the radiator and air intakes on site.",
                priceRatio = 0.008,
                minPrice = 1200,
                maxPrice = 4000,
                baseHours = 4.0,
                exclusiveGroup = "serviceAirKit",
                stateId = "SERVICE_AIR_KIT",
                remove = {id = "removeServiceAirKit", text = "remove_air_kit",
                    priceRatio = 0.0015, minPrice = 200, maxPrice = 600, baseHours = 1.5},
                disabledState = "SERVICE_AIR_OUTLET_DISABLED",
                disable = {id = "disableServiceAirOutlet", text = "disable_air_outlet",
                    priceRatio = 0.0005, minPrice = 50, maxPrice = 150, baseHours = 0.5},
                enable = {id = "enableServiceAirOutlet", text = "enable_air_outlet",
                    priceRatio = 0.0005, minPrice = 50, maxPrice = 150, baseHours = 0.5}
            },
            {
                id = "engineBlockHeater",
                section = "upgrades",
                icon = "workshop_engine_block_heater.dds",
                nameKey = "ads_ws_additional_engine_block_heater_name",
                name = "Engine block heater",
                descriptionKey = "ads_ws_additional_engine_block_heater_description",
                description = "Take the plug from an outlet and connect it to the parked vehicle.\nThe heater warms the diesel engine while the outlet supplies power.",
                priceRatio = 0.004,
                minPrice = 500,
                maxPrice = 1500,
                baseHours = 2.0,
                exclusiveGroup = "engineBlockHeater",
                stateId = "ENGINE_BLOCK_HEATER",
                remove = {id = "removeEngineBlockHeater", text = "remove_block_heater",
                    priceRatio = 0.001, minPrice = 100, maxPrice = 350, baseHours = 1.0}
            },
            {
                -- Aftermarket hydraulic throttle-up kit for machines without factory
                -- auto-throttle: raises engine RPM in stepped mode under hydraulic load.
                id = "hydraulicAutoThrottle",
                section = "upgrades",
                icon = "workshop_hydraulic_auto_throttle.dds",
                nameKey = "ads_ws_additional_hydraulic_auto_throttle_name",
                name = "Hydraulic auto-throttle",
                descriptionKey = "ads_ws_additional_hydraulic_auto_throttle_description",
                description = "Automatically raises engine RPM under hydraulic load while working at idle.\nStepped RPM boost on demand, limited while the oil is cold.\nOn manual gearboxes, works only when stationary or with the clutch pressed.",
                priceRatio = 0.007,
                minPrice = 1000,
                maxPrice = 3500,
                baseHours = 3.0,
                exclusiveGroup = "hydraulicAutoThrottle",
                stateId = "HYDRAULIC_AUTO_THROTTLE",
                disabledState = "HYDRAULIC_AUTO_THROTTLE_DISABLED",
                disable = {id = "disableHydraulicAutoThrottle", text = "disable_auto_throttle",
                    priceRatio = 0.0005, minPrice = 50, maxPrice = 150, baseHours = 0.5},
                enable = {id = "enableHydraulicAutoThrottle", text = "enable_auto_throttle",
                    priceRatio = 0.0005, minPrice = 50, maxPrice = 150, baseHours = 0.5}
            },
            {
                id = "antiTheftSystem",
                section = "upgrades",
                icon = "workshop_anti_theft.dds",
                nameKey = "ads_ws_additional_anti_theft_system_name",
                name = "Anti-theft system",
                descriptionKey = "ads_ws_additional_anti_theft_system_description",
                description = "",
                requiredMod = {"FS25_TheContractor", "FS25_DM_RealisticFarmFinance"},
                requiredModTitle = "The Contractor / Realistic Farm Administration",
                priceRatio = 0.006,
                minPrice = 800,
                maxPrice = 1500,
                baseHours = 2.0,
                exclusiveGroup = "antiTheftSystem",
                stateId = "ANTI_THEFT_SYSTEM",
                remove = {id = "removeAntiTheftSystem", text = "remove_anti_theft",
                    priceRatio = 0.001, minPrice = 100, maxPrice = 350, baseHours = 1.0}
            }
        },
    },

-- ==========================================================
--                     REPAIR CONTRACTS
-- ==========================================================

    -- Vehicles other mods bring for repair (scripts/core/workshop/ADS_RepairContracts.lua).
    REPAIR_CONTRACTS = {
        -- Server pass that tells the listeners about status changes (ms).
        SCAN_INTERVAL = 2000,
        -- Operating hours of a contract vehicle: a share of the component
        -- lifespan (COMPONENTS.VEHICLE_LIFESPAN) before the ADS history runs.
        OPERATING_HOURS_SHARE = {0.20, 0.60},
        -- Workshop type that prices each kind of contract.
        REFERENCE_WORKSHOPS = {breakdown = "MOBILE", repair = "DEALER", maintenance = "DEALER"},
        -- The estimate is rounded to this step.
        PRICE_ROUNDING = 10,
        -- A component may lose this much resource (and the battery this much
        -- health) by use before the vehicle counts as stripped.
        TAMPER_TOLERANCE = 0.05,
        -- A fitted filter may clog this much by use (an air filter in dust
        -- clogs far faster than a component wears) before a swap for a more
        -- clogged one counts as tampering.
        FILTER_TAMPER_TOLERANCE = 0.15,
        -- Field call-out: the fault is at its critical stage (the critical
        -- indicator; CRITICAL_PROGRESS without one), and with NO_START_CHANCE
        -- past the point where the engine no longer runs.
        BREAKDOWN = {
            CRITICAL_PROGRESS = 0.75,
            NO_START_CHANCE = 0.35,
            PROGRESS_MARGIN = 0.01
        },
        -- Workshop repair: faults per severity {min, max}; progress from
        -- MIN_PROGRESS up to DRIVABLE_MARGIN below the first effect that
        -- stops the engine or the wheels.
        REPAIR = {
            FAULTS_BY_SEVERITY = {{1, 1}, {1, 2}, {2, 3}},
            MIN_PROGRESS = 0.15,
            MIN_PROGRESS_SPAN = 0.10,
            DRIVABLE_MARGIN = 0.05
        },
        -- Service: consumables worn per severity (the battery only at 3) and
        -- the ranges they are worn to.
        MAINTENANCE = {
            WORN_BY_SEVERITY = {2, 4, 6},
            FLUID_QUALITY = {0.35, 0.60},
            FLUID_LEVEL = {0.70, 0.82},
            FILTER_CLOGGING = {0.40, 0.75},
            AIR_FILTER_PERMANENT_SHARE = 0.6,
            LUBRICATION_LEVEL = {0.10, 0.50},
            FASTENERS_LEVEL = {0.10, 0.45},
            BATTERY_HEALTH = {0.55, 0.75}
        },
        -- A serviced consumable: fluid level and quality, grease level, fasteners,
        -- and the condition of filters and the battery must exceed these.
        SERVICED = {
            FLUID_LEVEL = 0.85,
            FLUID_QUALITY = 0.95,
            LUBRICATION_LEVEL = 0.85,
            FASTENERS_LEVEL = 0.85,
            CONDITION = 0.95
        }
    },

-- ==========================================================
--                        HYDRAULICS
-- ==========================================================

    HYDRAULICS = {
        -- Lowest hydraulic performance multiplier; 0.01 is a virtual stop that
        -- still keeps the attacher move-time division safe.
        MIN_SPEED_PERFORMANCE = 0.01,
        WORK_EQUIPMENT_BACKLASH = {
            -- Console effect value is reversal dead time in milliseconds.
            MAX_DELAY_MS = 1000,
            -- A fresh command after resting starts without a reversal delay.
            IDLE_RESET_MS = 3000
        },
        WORK_EQUIPMENT_STICKING = {
            -- Strength 1: mean active command time between intermittent jams.
            MEAN_INTERVAL_MS = 2000,
            MIN_DURATION_MS = 200,
            MAX_DURATION_MS = 500,
            -- Always give control back before another jam can be sampled.
            RECOVERY_MS = 1000
        },
        -- High-pressure hoses and quick couplers of the machine (component
        -- hydraulicHoses). Rubber ages with time even when parked (PASSIVE_WEAR);
        -- pressure peaks, shocks, chafing, hot and frozen oil crack it. Wear makes
        -- the fittings weep; the failure is a growing leak and finally a burst that
        -- sprays the oil of the work hydraulics out while the pump runs
        -- (BURST_LOSS_PER_SECOND of the tank per second, nothing with the engine off).
        HOSES = {
            IDLE_WEAR = 0.15,
            PASSIVE_WEAR = 0.12,
            NOMINAL_LIFE = 0.65,
            STRESS_MULTIPLIER = 10.0,
            WEAR_FACTORS = {
                heavyLift = 1.20,
                hydraulicShock = 6.00,
                vibration = 8.00,
                hydraulicOverheat = 30.00,
                coldHydraulicOil = 25.00,
                weatherExposure = 3.00
            },
            WEAR_LEAK = {START_PROGRESS = 0.55, MIN_VALUE = 0.50, MAX_VALUE = 3.00},
            FAILURE_LEAK = {MIN_VALUE = 3.00, MAX_VALUE = 25.00},
            -- Flow lost through a cracked hose at relief pressure (share of a work
            -- function's flow, read by the hydraulic simulation); a burst loses all.
            FAILURE_FLOW_LOSS = {START_PROGRESS = 0.35, MIN_VALUE = 0.05, MAX_VALUE = 0.30},
            BURST_LOSS_PER_SECOND = 0.014,
            REPAIR_HOURS = 1.0,
            REPLACEMENT_HOURS = 3.0,
            PRICE_RATIO = 0.008,
            DIAGNOSTIC_DIFFICULTY = 0.25
        },
        -- Main pump wear and failure, read by the hydraulic simulation:
        -- WEAR_LEAKAGE is the extra internal leakage at relief pressure of a worn
        -- pump (from START_PROGRESS of wear, quadratic); a failure adds
        -- FAILURE_LEAKAGE at relief pressure and FAILURE_DELIVERY_LOSS at any
        -- pressure. Without the simulation they slow the hydraulics instead
        -- (LEGACY_SPEED_SCALE x leakage + delivery loss).
        PUMP = {
            WEAR_LEAKAGE = { START_PROGRESS = 0.60, MAX_VALUE = 0.30 },
            FAILURE_LEAKAGE = { MIN_VALUE = 0.40, MAX_VALUE = 0.95 },
            FAILURE_DELIVERY_LOSS = { MIN_VALUE = 0.10, MAX_VALUE = 0.40 },
            LEGACY_SPEED_SCALE = 0.5
        },
        -- Valve block wear and failure, read by the hydraulic simulation:
        -- WEAR_LEAKAGE / FAILURE_LEAKAGE are the spool leakage at relief pressure
        -- (share of a function's flow); WEAR_HOLD_DRIFT lets a raised load creep
        -- down; FAILURE_RELIEF_LOSS is the relief pressure a worn relief valve
        -- loses (the lifting capacity falls the same).
        VALVE_BLOCK = {
            WEAR_LEAKAGE = { START_PROGRESS = 0.60, MAX_VALUE = 0.20 },
            WEAR_HOLD_DRIFT = { START_PROGRESS = 0.80, MAX_VALUE = 0.10 },
            FAILURE_LEAKAGE = { MIN_VALUE = 0.30, MAX_VALUE = 0.80 },
            FAILURE_RELIEF_LOSS = { MIN_VALUE = 0.05, MAX_VALUE = 0.30 },
            FAILURE_HOLD_DRIFT_START_PROGRESS = 0.25
        },
        -- Hitch lift cylinders, read by the hydraulic simulation for the machine's
        -- own hitches: oil passing the piston at relief pressure (share of the
        -- lifting flow, 1 = no lift) and the hold drift of worn seals.
        HITCH_CYLINDERS = {
            WEAR_LEAKAGE = { START_PROGRESS = 0.60, MAX_VALUE = 0.25 },
            WEAR_HOLD_DRIFT = { START_PROGRESS = 0.70, MAX_VALUE = 0.20 },
            FAILURE_LEAKAGE = { MIN_VALUE = 0.35, MAX_VALUE = 0.85 }
        },
        HITCH_HOLD_DRIFT = {
            SELF_WEIGHT_RATIO = 0.05,
            HEALTHY_HOLD_LOAD_RATIO = 0.35,
            MAX_SPEED_RATIO = 0.15
        },
        -- Share of an implement's mass that its hitch carries while its own wheels
        -- touch the ground (ADS_VehicleState.getHitchLoadShare). Without wheel
        -- contact the hitch carries everything.
        HITCH_LOAD_SHARE = {
            -- Used without geometry data or with an implausible result.
            FALLBACK = 0.5,
            -- Shortest usable distance between the coupling and the wheels, metres.
            MIN_LEVER = 0.5,
            -- Raw results outside this range are treated as implausible.
            PLAUSIBLE_RANGE = {-0.25, 1.25},
            -- A plausible result is kept within these limits. A balanced implement
            -- still loads the hitch a little.
            LIMITS = {0.05, 1.0}
        },
        -- Local boom effects use authored controls, not every Cylindered tool:
        -- supports, blades, cab adjustment and hitch nodes have other roles.
        WORK_EQUIPMENT_CONTROL_ICONS = {
            CRANE_ARM1_ROTATE_X = true,
            CRANE_ARM1_ROTATE_Y = true,
            CRANE_ARM2_ROTATE_X = true,
            CRANE_ARM2_TRANSLATE = true,
            CRANE_ARM2_ROTATE_TOOL = true,
            CRANE_EC_TRANSLATE_Y = true,
            CRANE_EC_TRANSLATE_Z = true,
            GRABBER_ROTATE_Y = true,
            GRABBER_OPEN_CLOSE = true
        },
        WORK_EQUIPMENT_CONTROL_GROUPS = {
            ["$l10n_controlGroup_crane"] = true
        },
        -- The 1270G reuses a grabber icon for transport cab adjustment.
        WORK_EQUIPMENT_EXCLUDED_TOOL_NODES = { cabinFold = true },
        WORK_EQUIPMENT_HOLD_DRIFT = {
            -- Test balance: weight only, normalized by the machine's own mass.
            BOOM_SELF_WEIGHT_RATIO = 0.05,
            HEALTHY_HOLD_LOAD_RATIO = 0.35,
            MAX_SPEED_RATIO = 0.15,
            -- Stop before physics penetration can turn passive creep into a jack.
            GROUND_STOP_CLEARANCE = 0.02,
            GROUND_RAYCAST_OFFSET = 0.5,
            -- Geometric query accuracy, independent of the holding-load balance.
            GROUND_QUERY_TOLERANCE = 0.002,
            GROUND_QUERY_MAX_ITERATIONS = 12,
            GROUND_CONTROL_ICONS = {
                CRANE_ARM2_ROTATE_TOOL = true,
                GRABBER_ROTATE_Y = true,
                GRABBER_OPEN_CLOSE = true
            },
            -- Only vertical lifting joints creep. Swing, head tilt, grab opening
            -- and extension remain outside this initial hold-loss model.
            LIFT_CONTROL_ICONS = {
                CRANE_ARM1_ROTATE_X = true,
                CRANE_ARM2_ROTATE_X = true,
                CRANE_EC_TRANSLATE_Y = true
            }
        },
        -- Pump/consumer simulation (ADS_Hydraulic). Diagnostic only for now:
        -- nothing here feeds wear, heat or effects yet.
        SIMULATION = {
            ENABLED = true,
            -- HUD colour only: load-sensing delivery / nominal pump flow, and
            -- current outlet pressure / relief setting. Strictly above this share.
            -- Ring fills use the same share for all pumps; full-scale rings are red.
            READINGS_WARNING_RATIO = 0.85,
            -- Fallback pump when neither the catalog nor the vehicle XML declares one.
            LOAD_SENSING_MIN_HP = 120,
            FLOW_BASE_LPM = 25,
            FLOW_PER_HP_LPM = 0.55,
            -- A wheel loader's pump is sized for its boom (at least this per hp).
            WHEEL_LOADER_FLOW_PER_HP_LPM = 1.6,
            FLOW_MIN_LPM = 30,
            FLOW_MAX_LPM = 260,
            RELIEF_PRESSURE_BAR = { gear = 190, loadSensing = 200 },
            MAX_RPM_RATIO = 1.1,
            -- Catalog only. Estimate the ADS stall threshold from a working load
            -- plus the reference tool. A skid steer's stability-based rating has
            -- more headroom than a full-height test. These are gameplay margins,
            -- never manufacturer permissions to exceed a rated load.
            LOADER_LIFT_MARGIN = { SKID_STEER = 1.30, WHEEL_LOADER = 1.15, PAYLOAD = 1.10, FULL_HEIGHT = 1.10 },
            -- Fallback lifting capacity as a share of the carrying object's own mass.
            -- BOOM_BY_COUPLING: the own boom by its tool coupling (ADS_Hydraulic.getBoomCoupling);
            -- BOOM for every other boom (excavator, crane, forwarder).
            LIFT_CAPACITY_PER_MASS = { REAR = 0.9, FRONT = 0.45, BOOM = 0.4, IMPLEMENT = 3.0,
                BOOM_BY_COUPLING = { wheelLoader = 0.65, telehandler = 0.5, skidSteer = 0.55 } },
            -- An estimated lift capacity is raised to the tool's load x this when the
            -- joint was built for that tool (ADS_Hydraulic.isDesignedTool: dedicated
            -- coupling, self-propelled machine, implement from the same mod).
            DESIGNED_TOOL_MARGIN = 1.25,
            -- A boom's own tool counts full of material this dense (kg per litre).
            DESIGNED_TOOL_DENSITY = 1.8,
            STANDBY_PRESSURE_BAR = 25,
            LOAD_SENSING_MARGIN_BAR = 20,
            OPEN_CENTER_CIRCULATION_BAR = 8,
            -- Hose/valve loss at full pump flow and reference viscosity.
            LINE_LOSS_BAR_AT_MAX_FLOW = 6,
            -- Pressure drop over the open spool of an open-centre valve (a load-sensing
            -- valve has it inside LOAD_SENSING_MARGIN_BAR).
            VALVE_PRESSURE_DROP_BAR = 12,
            -- Hydrostatic steering (orbitrol): the metering unit sends a fixed volume per
            -- steering wheel turn, so the flow follows how fast the driver steers and the
            -- pressure follows how hard the wheels turn.
            STEERING = {
                -- Steering axis travel per second (-1..1 is lock to lock) of fast steering.
                FULL_RATE = 1.0,
                RATE_DEADZONE = 0.02,
                -- Flow at FULL_RATE from the machine mass (or hydraulics.steeringFlowLpm).
                FLOW_BASE_LPM = 6,
                FLOW_PER_TONNE_LPM = 2.4,
                FLOW_MIN_LPM = 10,
                FLOW_MAX_LPM = 45,
                -- Steered axle (ADS_Hydraulic.getSteeredAxle: from the wheels, front or
                -- rear): own mass x its share (centre of mass between the axles, within
                -- STEERED_AXLE_SHARE_LIMITS; FRONT_AXLE_SHARE without wheel data), front
                -- loads (hitch, loader, boom) x FRONT_LOAD_LEVER, raised rear loads x
                -- REAR_LOAD_LEVER, each with the opposite sign on a rear steered axle;
                -- never below MIN_FRONT_AXLE_SHARE of the own share. Rated axle load is
                -- own mass x FRONT_AXLE_RATED_SHARE; turning it at standstill takes
                -- RATED_PRESSURE_BAR, with room under the relief for a heavier axle.
                FRONT_AXLE_SHARE = 0.45,
                STEERED_AXLE_SHARE_LIMITS = {0.15, 0.85},
                FRONT_AXLE_RATED_SHARE = 0.85,
                FRONT_LOAD_LEVER = 1.2,
                REAR_LOAD_LEVER = 0.35,
                MIN_FRONT_AXLE_SHARE = 0.5,
                RATED_PRESSURE_BAR = 140,
                -- Turning at standstill scrubs the tyres: moving pressure is the standstill
                -- one / STANDSTILL_FACTOR from FULL_SPEED_KPH on.
                STANDSTILL_FACTOR = 2.5,
                FULL_SPEED_KPH = 12,
                ARTICULATED_FACTOR = 1.3,
                -- Steering relief valve; a harder steering load spills over it.
                RELIEF_BAR = 175,
                -- Lowest steering speed (share of FULL_RATE): the driver pumps the metering
                -- unit by hand when flow is short or the engine is off; against the relief
                -- the wheels barely move.
                MANUAL_RATE_RATIO = 0.20,
                STALL_RATE_RATIO = 0.10,
                -- No power steering (hydraulics.powerSteering = false): the driver turns
                -- the wheels through the steering box alone. No oil, no engine needed;
                -- effort is the steering pressure / RATED_PRESSURE_BAR (same axle load,
                -- standstill and articulation rules). Up to MECHANICAL_FREE_EFFORT the
                -- wheels follow at full speed, above it as much slower as the effort is
                -- higher, never below MECHANICAL_MIN_RATE_RATIO.
                MECHANICAL_FREE_EFFORT = 0.30,
                MECHANICAL_MIN_RATE_RATIO = 0.25,
                -- Without data: no power steering on machines built before
                -- POWER_STEERING_FROM_YEAR, nor below LOW_POWER_MAX_HP before
                -- LOW_POWER_STEERING_FROM_YEAR (small tractors kept manual steering
                -- longer). An unknown year counts as a modern machine.
                POWER_STEERING_FROM_YEAR = 1965,
                LOW_POWER_STEERING_FROM_YEAR = 1975,
                LOW_POWER_MAX_HP = 70
            },
            -- Pressure of loads that are not weighed, as a share of the relief pressure.
            FUNCTION_PRESSURE_RATIO = { fold = 0.5, plowRotation = 0.7, neutral = 0.45, motor = 0.55 },
            -- Total working demand is declared per drill when known. Otherwise
            -- estimate only the drives supplied by the tractor hydraulics.
            SEEDER_MOTOR = { FAN_LPM = 30, METER_LPM = 10 },
            -- Reel motor of a turned-on grain header without motorFlowLpm data
            -- (ADS_Hydraulic.getReelMotorFlow): a cutter for any of CROPS has a reel,
            -- flow BASE_LPM + PER_METER_LPM x work width (DEFAULT_WIDTH_M without one).
            REEL_MOTOR = { BASE_LPM = 8, PER_METER_LPM = 2.5, DEFAULT_WIDTH_M = 6,
                CROPS = {"WHEAT", "BARLEY", "OAT", "RYE", "TRITICALE", "SPELT", "CANOLA", "SOYBEAN", "RICE"} },
            -- Pump-side pressure while a load lowers under its own weight.
            LOWERING_PRESSURE_BAR = 15,
            -- Share of the stroke flow the pump supplies while lowering: a single-acting
            -- hitch drops under its weight (oil returns to the tank), a double-acting
            -- boom still needs oil on the rod side. The returning oil still heats at the valve.
            LOWERING_FLOW_SHARE = { LIFT = 0.10, CYLINDERS = 0.50 },
            -- Animated hydraulic functions of implements (ADS_Hydraulic.getHydraulicAnimations).
            ANIMATED = {
                -- Tipping body / hook-lift unloading: pressure share of the relief from
                -- empty to fully loaded, cylinder volume per tonne of total mass.
                TIPPING = { EMPTY_PRESSURE_RATIO = 0.30, FULL_PRESSURE_RATIO = 0.85, LITERS_PER_TONNE = 0.6 },
                -- Small animations: pressure share of the relief, cylinder volume per tonne
                -- of the implement's own mass.
                AUXILIARY = {
                    cover = { PRESSURE_RATIO = 0.35, LITERS_PER_TONNE = 0.05 },
                    door = { PRESSURE_RATIO = 0.40, LITERS_PER_TONNE = 0.05 },
                    marker = { PRESSURE_RATIO = 0.30, LITERS_PER_TONNE = 0.03 },
                    pickup = { PRESSURE_RATIO = 0.35, LITERS_PER_TONNE = 0.05 },
                    pipe = { PRESSURE_RATIO = 0.45, LITERS_PER_TONNE = 0.15 },
                    baleLoader = { PRESSURE_RATIO = 0.50, LITERS_PER_TONNE = 0.20 },
                    liftAxle = { PRESSURE_RATIO = 0.50, LITERS_PER_TONNE = 0.05 }
                }
            },
            -- An own boom (loader, telehandler, crane) is run at most of the nominal pump flow.
            BOOM_DEMAND_SHARE = 0.8,
            -- One arm tool at full lever (boom, telescope, tilt) takes this share of the
            -- arm's flow; tools moving together add up to all of it.
            TOOL_FLOW_SHARE = 0.7,
            -- Tool rotation (rad), translation (m) or animation time per update that counts as moving.
            TOOL_MOTION_EPSILON = 0.0005,
            -- Stroke flow estimates: cylinder volume / stroke time.
            HITCH_CYLINDER_LITERS_PER_TONNE = 0.35,
            IMPLEMENT_CYLINDER_LITERS_PER_TONNE = 0.6,
            DEFAULT_STROKE_SECONDS = 4.0,
            -- Native hitch moveTime is short (0.5 s default); real full strokes take 2-4 s.
            MIN_STROKE_SECONDS = 2.0,
            STROKE_FLOW_MIN_LPM = 5,
            STROKE_FLOW_MAX_LPM = 120,
            -- Viscosity relative to the reference temperature: exp(-slope * (T - Tref)).
            OIL = {
                REFERENCE_TEMPERATURE = 50,
                VISCOSITY_SLOPE = 0.045,
                MIN_VISCOSITY_RATIO = 0.25,
                MAX_VISCOSITY_RATIO = 12,
                -- Thick oil fills the pump chambers incompletely: full fill up to
                -- FULL_FILL_VISCOSITY_RATIO (about 25 C), MIN_FILL at MIN_FILL_VISCOSITY_RATIO
                -- (about -5 C), both at rated rpm; the loss scales with the rpm ratio.
                -- Below WARNING_FILL a starved function in use raises the cold oil warning.
                COLD = {
                    FULL_FILL_VISCOSITY_RATIO = 3.0,
                    MIN_FILL_VISCOSITY_RATIO = 12.0,
                    MIN_FILL = 0.45,
                    WARNING_FILL = 0.85
                },
                -- Oil of the work hydraulics (consumables). Below START_LEVEL the
                -- pump draws air: fill falls to MIN_FILL at EMPTY_LEVEL and the foaming oil
                -- adds HEAT_FACTOR of pump duty as heat at full aeration.
                -- Below EMPTY_LEVEL the suction pickup lies mostly dry: the fill falls on
                -- to 0 at DRY_LEVEL, where the pump delivers nothing and runs dry.
                AERATION = { START_LEVEL = 0.80, EMPTY_LEVEL = 0.30, DRY_LEVEL = 0.10, MIN_FILL = 0.35,
                    HEAT_FACTOR = 0.5 },
                -- Suction filter clogged above START_CLOGGING starves the pump, by up to
                -- MAX_FILL_LOSS at full clogging, rated rpm and reference viscosity.
                FILTER = { START_CLOGGING = 0.5, MAX_FILL_LOSS = 0.4 },
                -- Aged oil below START_QUALITY leaks more inside the pump, up to MAX_LEAKAGE_FACTOR.
                QUALITY = { START_QUALITY = 0.6, MAX_LEAKAGE_FACTOR = 2.5 },
                -- Cold oil and the suction filter together never fill less than this
                -- (thick oil and the filter bypass still pass oil). Missing oil is not
                -- floored: the air fill multiplies the result and reaches 0 when dry.
                MIN_TOTAL_FILL = 0.25
            },
            -- Internal leakage at relief pressure and reference viscosity; pump wear adds to it.
            -- Leakage heat is taken on the displaced flow; a load-sensing pump at low
            -- delivery or cut-off still displaces MIN_DISPLACEMENT_SHARE of its flow.
            -- Pump wear and failure add their leakage (HYDRAULICS.PUMP) to BASE_LEAKAGE.
            VOLUMETRIC = { BASE_LEAKAGE = 0.05, MIN_EFFICIENCY = 0.02, MIN_DISPLACEMENT_SHARE = 0.25 },
            -- Working load of the workshop readings (ADS_Hydraulic.estimateWorkPerformance),
            -- a share of the relief pressure. Below what the worst relief loss leaves
            -- (VALVE_BLOCK.FAILURE_RELIEF_LOSS): the pressure reading shows that loss.
            REPORT_LOAD_PRESSURE_RATIO = 0.6,
            -- Boom tool height change per update that counts as lifting or lowering.
            BOOM_HEIGHT_EPSILON_M = 0.002,
            -- Overload protection: after SECONDS against the relief valve the control
            -- cancels the command; the function stays blocked until the command changes.
            -- LOWER_HITCH drops a hitch whose raise was cancelled; the warning stays
            -- WARNING_SECONDS after the latch is gone.
            PROTECTION = { ENABLED = true, SECONDS = 5, LOWER_HITCH = true, WARNING_SECONDS = 5 },
            -- Joint types that carry a loader arm (no hitch lift: the arm's cylinders lift).
            ARM_JOINT_TYPES = { "attachableFrontloader", "frontloader", "telehandler", "wheelLoader", "skidSteer" },
            -- Overload loop (relief valve / pump at cut-off): starts at START_VOLUME and
            -- reaches full volume and PITCH_RISE higher pitch after RISE_SECONDS in the stall.
            SOUND = { START_VOLUME = 0.7, PITCH_RISE = 0.06, RISE_SECONDS = 5,
                -- Starving pump (low oil, dry pickup, clogged suction filter), every client.
                -- Audible from START_LOSS of the pump fill, full at FULL_LOSS (about 30 % oil).
                -- Volume x (IDLE_VOLUME .. 1 with the rpm ratio); drawn air wavers the
                -- volume by up to WAVER_DEPTH (two slow sines), a dry pump not at all.
                -- Pitch offset RPM_PITCH x (rpm ratio - 1) + DRY_PITCH x dryness.
                -- OVERLOAD_DUCK while the overload sound plays; below MIN_VOLUME it stops.
                STARVATION = { START_LOSS = 0.05, FULL_LOSS = 0.65, IDLE_VOLUME = 0.5,
                    WAVER_DEPTH = 0.45, WAVER_HZ_A = 1.3, WAVER_HZ_B = 0.47,
                    RPM_PITCH = 0.2, DRY_PITCH = 0.12, OVERLOAD_DUCK = 0.3, MIN_VOLUME = 0.03 } },
            -- Pump flow limits the speed of the actuators: ratio = delivered / demanded flow.
            FLOW_SPEED = {
                -- A starved stroke still creeps instead of freezing; a load above the
                -- relief pressure does not move (ratio 0).
                MIN_RATIO = 0.10,
                -- Motor implements (seeder fans): no slowdown above FULL_RATIO, the
                -- maximum working speed falls linearly to MIN_SPEED_FACTOR at STOP_RATIO.
                MOTOR_FULL_RATIO = 0.80,
                MOTOR_STOP_RATIO = 0.50,
                MOTOR_MIN_SPEED_FACTOR = 0.20,
                -- Ratios are synchronized to clients in steps of 1 / STEPS.
                STEPS = 20
            },
            -- Automatic engine RPM boost under hydraulic work demand (ADS_Hydraulic).
            -- "proportional" scales RPM to meet total active demand; "stepped" lifts
            -- to a fixed working shelf when stationary or decoupled from gears.
            AUTO_THROTTLE = {
                ENABLED = true,
                -- Flow headroom multiplier over active demand in proportional mode.
                FLOW_MARGIN = 1.10,
                -- Maximum boost target as a fraction of the pump's rated RPM.
                MAX_RPM_RATIO = 0.85,
                -- Minimum active work flow (l/min) that triggers proportional boost.
                MIN_WORK_DEMAND_LPM = 6.0,
                -- Fixed RPM shelf (fraction of rated RPM) and threshold in stepped mode.
                STEPPED_RPM_RATIO = 0.68,
                STEPPED_MIN_DEMAND_LPM = 8.0,
                -- Maximum ground speed (km/h) where stepped mode may boost in gear on manual/manual_powershift.
                STATIONARY_MAX_KMH = 1.5,
                -- Cold thick oil limits the boost ceiling to avoid pump cavitation.
                COLD_MAX_RPM_RATIO = 0.50,
                -- Hold time (seconds) after demand stops before ramping back to idle.
                HOLD_SECONDS = 2.0,
                RAMP_UP_RPM_PER_SEC = 1400,
                RAMP_DOWN_RPM_PER_SEC = 800
            }
        }
    },

-- ==========================================================
--                    PORTABLE GENERATOR
-- ==========================================================

    -- DG7500. A running diesel burns fuel even with both sockets empty.
    -- Interpolate between idle and continuous rated output in game hours.
    DIESEL_GENERATOR = {
        FUEL_INTERVAL_MS = 250,
        START_MS = 3300, -- overlaps the last 250 ms of the starter recording
        STOP_MS = 6780,
        RATED_KW = 7,
        -- Allow brief starter peaks. Zero disables the overload trip.
        OVERLOAD_DELAY_MS = 2000,
        IDLE_L_PER_HOUR = 0.50,
        RATED_L_PER_HOUR = 2.25,
        EMPTY_WARNING_DISTANCE_M = 15,
        -- Additive pitch offsets and relative gain on the existing running loop.
        SOUND = {
            RESPONSE_MS = 65,
            GOVERNOR_MS = 310,
            PITCH_DROP = 0.050,
            DIP = 0.092,
            REBOUND = 0.035,
            VOLUME_GAIN = 0.46
        },
        EXHAUST = {
            -- The first firing follows the starter whine in the DG7500 clip.
            FIRE_DELAY_MS = 850,
            BURST_FADE_MS = 820,
            BURST_DEMAND = 1.0,
            RATED_DEMAND = 0.72,
            -- Fixed-speed single cylinder, one firing every two revolutions.
            PULSE_HZ = 25,
            SIZE = 0.46,
            RATE = 0.30,
            LIFESPAN_MS = 1200,
            POOL_LIMIT = 72,
            COLOR = { 0.36, 0.35, 0.33 }
        }
    },

-- ==========================================================
--                         THERMAL
-- ==========================================================

    -- External mains heater. The warm-up rate is net of heat lost while parked.
    ENGINE_BLOCK_HEATER = {
        ENABLED = true,
        TARGET_C = 40,
        DEGREES_PER_GAME_MINUTE = 1,
        HEATING_KW = 1.5,
        -- Average thermostat duty at the set point, e.g. 300 W at 0 C ambient.
        HOLD_W_PER_DEGREE = 7.5,
        CABLE_LENGTH_M = 20,
        REACH_M = 2.5,
        RESTORE_RETRIES = 20, -- Allow five seconds for saved vehicles and equipment at the default interval.
        CHECK_INTERVAL_MS = 250
    },

    THERMAL = {

        TEMPERATURE_CHANGE_SPEED = 1.4,
        FUEL_TAU_S = 7200, -- Running fuel tank, real seconds.
        -- Game hours per e-fold of the temperature difference after shutdown.
        PARKED_TAU_H = {
            ENGINE = 3.2, TRANSMISSION = 1.6, HYDRAULIC = 1.2,
            SHARED_OIL = 2.5, BATTERY = 5, FUEL = 1.85
        },
        -- Size corrections saturate at half and twice the reference volume.
        PARKED_INERTIA = {
            ENGINE_FLUIDS_L = 50, -- Nominal motor oil plus coolant.
            TRANSMISSION_L = 45, HYDRAULIC_L = 60, SHARED_OIL_L = 80,
            ENGINE_LIMIT = 0.10, OIL_LIMIT = 0.15,
            -- FUEL above is the half-full tank. Retain a floor for the tank itself.
            FUEL_SLOPE_H = 1.4, FUEL_MIN_H = 1.30
        },

        -- Speed bonus of the transmission cooler only; the engine radiator
        -- receives vehicle speed as ram air (THERMAL.FAN).
        SPEED_COOLING_MIN_SPEED = 15,
        SPEED_COOLING_MAX_SPEED = 50,
        SPEED_COOLING_MAX_EFFECT = 0.3,

        CONVECTION_FACTOR = 0.0005,
        DELTATEMP_FACTOR_DEGREE = 1.25,

        MAX_DIRT_INFLUENCE = 0.50,
        -- Mild cooling loss up to 50% clogging (DIRT_KNEE_SHARE of max), steep above 50%.
        DIRT_KNEE_THRESHOLD = 0.50,
        DIRT_KNEE_SHARE = 0.10,
        DIRT_HIGH_EXPONENT = 1.5,
        COOLANT_BAD_QUALITY_THRESHOLD = 0.5,
        COOLANT_LOW_LEVEL_THRESHOLD = 0.8,

        TAU = 5000,

        PARKED_SPEED = 1.0, -- Natural exchange only, independent of powered heating.
        WARMING_BOOST_POWER = 2.0,

        ENGINE = {
            MAX_HEAT = 1.05,
            MIN_HEAT = 0.4,
            LOAD_FACTOR_MIN = 0.1,
            LOAD_FACTOR_MAX = 1.0,
            WARMING_BOOST_THRESHOLD = 50,
            BAD_LUBRICATION_EXTRA_HEAT = 1.0,
            BAD_COOLANT_QUALITY_MAX_COOLING_REDUCTION = 0.15,
            LOW_COOLANT_LEVEL_MAX_COOLING_REDUCTION = 1.0,
            THERMOSTAT_MIN_TEMP = 80,
            RADIATOR_MIN_COOLING = 0.0005,
            RADIATOR_MAX_COOLING = 0.005,

            PID_TARGET_TEMP = 90,
            PID_KP_MAX = 0.4,
            PID_KP_MIN = 0.1,
            PID_KI = 0.02,
            PID_KD = 1.8,
            PID_MAX_INTEGRAL = 200,

            THERMOSTAT_TYPE_YEAR_DIVIDER = 2000,
            MECHANIC_THERMOSTAT_MIN_YEAR = 1950,
            ELECTRONIC_THERMOSTAT_MAX_YEAR = 2025,

            MECHANIC_THERMOSTAT_MIN_WAX_SPEED = 0.025,
            MECHANIC_THERMOSTAT_MAX_STICTION = 0.1,

            ELECTRONIC_THERMOSTAT_MIN_WAX_SPEED = 0.05,
            ELECTRONIC_THERMOSTAT_MAX_WAX_SPEED = 0.10,
            ELECTRONIC_THERMOSTAT_MIN_STICTION = 0.01,
            ELECTRONIC_THERMOSTAT_MAX_STICTION = 0.05
        },

        -- Engine cooling fan airflow through the radiator. The idea of a
        -- controlled viscous fan with ram air taking over from the fan was
        -- proposed by Etrigo. A fully engaged fan at rated speed reproduces
        -- the former fixed radiator coefficient, so the cooling ceiling is
        -- unchanged; the fan only decides how much of it is available.
        FAN = {
            -- Radiator effectiveness with no forced airflow, and the curve from
            -- airflow to heat transfer (air-side transfer grows slower than flow).
            RADIATOR_BASE_FACTOR = 0.4,
            AIRFLOW_EXPONENT = 0.7,
            -- Vehicle speed at which ram air alone matches the full fan. Fan and
            -- ram pressures add, so the flows combine as a root sum of squares.
            RAM_AIR_FULL_SPEED = 100,
            -- Ceiling of the combined airflow. 1.0 keeps the former maximum;
            -- above 1.0 ram air adds to a fully engaged fan at speed.
            MAX_AIRFLOW = 1.25,
            -- 0: fan speed independent of the engine (hydraulic drive);
            -- 1: fan speed proportional to engine rpm (belt drive). Kept low so
            -- full load at reduced rpm (CVT economy modes) stays below overheat.
            RPM_INFLUENCE = 0.25,
            -- Year heuristic when the catalog declares no cooling.fanDrive:
            -- direct drive before this year, a bimetallic (thermostatic)
            -- viscous clutch until THERMOSTAT_TYPE_YEAR_DIVIDER, electronic after.
            THERMOSTATIC_MIN_YEAR = 1985,
            -- A viscous clutch never fully disengages; the fluid drags the fan.
            MIN_ENGAGEMENT = 0.12,

            -- Bimetallic clutch: proportional engagement between the offsets
            -- from the engine thermostat target, slowed by the coil sensing
            -- air behind the radiator.
            THERMOSTATIC_START_OFFSET = -2,
            THERMOSTATIC_FULL_OFFSET = 4,
            THERMOSTATIC_ENGAGE_RATE = 0.04,
            THERMOSTATIC_DISENGAGE_RATE = 0.02,

            -- Electronic clutch: PI(D) controller cascaded above the thermostat.
            -- The offset keeps the fan from fighting the thermostat while still
            -- reaching full engagement below the overheat threshold.
            TARGET_TEMP_OFFSET = 2,
            KP = 0.15,
            KI = 0.005,
            KD = 0.5,
            MAX_INTEGRAL = 200,
            -- Fluid fills the working chamber faster than it is pumped out.
            ENGAGE_RATE = 0.08,
            DISENGAGE_RATE = 0.03
        },

        TRANSMISSION = {
            CVT_MAX_HEAT = 1.05,
            CVT_MIN_HEAT = 0.20,
            MANUAL_MAX_HEAT = 0.75,
            MANUAL_MIN_HEAT = 0.05,
            POWERSHIFT_MAX_HEAT = 0.85,
            POWERSHIFT_MIN_HEAT = 0.10,

            -- Cold values include the default x2 warm-up setting. Fade the
            -- cold increment with oil temperature and use working heat as
            -- drivetrain load or travel speed rises.
            IDLE_HEAT = {
                COLD_TEMPERATURE = 35,
                WARM_TEMPERATURE = 55,
                IDLE_LOAD = 0.05,
                WORK_LOAD = 0.30,
                WORK_SPEED_KPH = 8,
                PROFILES = {
                    manual = {cold = 0.13, warm = 0.085},
                    manual_powershift = {cold = 0.18, warm = 0.115},
                    powershift = {cold = 0.22, warm = 0.15},
                    automatic = {cold = 0.23, warm = 0.15},
                    variable = {cold = 0.27, warm = 0.18},
                    skidSteer = {cold = 0.24, warm = 0.16},
                    unknown = {cold = 0.15, warm = 0.09}
                }
            },

            MANUAL_BAD_LUBRICATION_EXTRA_HEAT = 0.20,
            MANUAL_POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT = 0.5,
            AUTOMATIC_BAD_LUBRICATION_EXTRA_HEAT = 0.70,
            POWERSHIFT_BAD_LUBRICATION_EXTRA_HEAT = 0.80,
            CVT_BAD_LUBRICATION_EXTRA_HEAT = 1.0,

            LOAD_FACTOR_MAX = 1.1,
            WARMING_BOOST_THRESHOLD = 45,
            SLIP_FACTOR = 1.0,
            WHEEL_SLIP_FACTOR = 1.0,
            ACCELERATION_FACTOR = 1.0,
            ACCELERATION_HEAT_MULTIPLIER = 5.0,
            ACCELERATION_FACTOR_MAX = 2.0,
            FAILURE_CLUTCH_SLIP_HEAT_MULTIPLIER = 2.0,
            CVT_SLIP_FACTOR = 2.0,
            CVT_SLIP_LOCK_RATIO_THRESHOLD = 0.02,
            CVT_SLIP_MAX_SPEED_RATIO = 0.8,
            WHEEL_SLIP_THRESHOLD = 0.05,
            WHEEL_SLIP_INTENSITY_DIVISOR = 2.0,
            WHEEL_SLIP_FACTOR_MAX = 1.4,

            RADIATOR_MAX_COOLING = 0.005,
            OIL_COOLER_OPEN_TEMP = 65,
            OIL_COOLER_FULL_OPEN_TEMP = 80,
            OIL_COOLER_MIN_FLOW = 0.08,
            OIL_COOLER_OPEN_SPEED = 0.024,
            OIL_COOLER_CLOSE_SPEED = 0.012
        },

        -- One unit is the clean, fully open cooler's capacity at its full-open
        -- temperature, rated airflow and reference ambient. No machine size factor.
        HYDRAULIC = {
            REFERENCE_AMBIENT = 20,
            PUMP_IDLE = 0.05,
            PUMP_FULL = 0.30,
            LEAKAGE_HEAT = 1.0,
            SPILL_HEAT = 1.0,
            OVERLOAD_SPILL_HEAT = 1.2,
            LOWERING_HEAT = 0.60,
            -- Reserve part of the common cooler's capacity for the gearbox.
            SHARED_COOLER_SHARE = 0.70,
            BAD_LUBRICATION_EXTRA_HEAT = 0.35
        },

        -- Tank litres change response time only. Airflow, dirt, bypass and
        -- oil condition change cooling; the adjoining engine warms a cold tank.
        HYDRAULIC_OIL = {
            MASS_REFERENCE_LITERS = 100,
            MASS_MIN = 0.6,
            MASS_MAX = 2.5,
            COLD_PUMP_EXTRA = 0.08,
            COLD_VISCOSITY_START = 1.5,
            COLD_VISCOSITY_FULL = 6.0,
            ENGINE_COUPLING = 0.0003,
            CONVECTION_SHARE = 0.10,
            OIL_COOLER_OPEN_TEMP = 55,
            OIL_COOLER_FULL_OPEN_TEMP = 70,
            OIL_COOLER_MIN_FLOW = 0.08,
            OIL_COOLER_OPEN_SPEED = 0.024,
            OIL_COOLER_CLOSE_SPEED = 0.012
        }
    },

-- ==========================================================
--                     CONSUMABLE PACK
-- ==========================================================

    CONSUMABLE_PACK = {
        -- Visual only: filter clogging drives dirt on boxes, bare elements and hand proxies.
        AIR_FILTER_VISUALS = {
            ENABLED = true,
            DIRT_SCALE = 0.85,
            DIRT_EXPONENT = 1.3,
            LABEL_DIRT_SCALE = 0.55,
            DIRT_COLOR = {0.20, 0.14, 0.08}
        },
        -- Battery health drives case dirt and terminal oxidation independently of charge.
        BATTERY_VISUALS = {
            ENABLED = true,
            DIRT_SCALE = 0.70,
            DIRT_EXPONENT = 1.3,
            LABEL_DIRT_SCALE = 0.50,
            DIRT_COLOR = {0.20, 0.14, 0.08},
            OXIDATION_SCALE = 0.75
        }
    },

-- ==========================================================
--                     SPARE PARTS BOX
-- ==========================================================

    -- Preview dimensions are independent of part pricing or repair rules.
    -- S/M/L dimensions match baked I3D colliders and their hidden vehicle XMLs;
    -- changing dimensions requires re-exporting those assets (dynamic roots
    -- cannot be scaled by the FS25 engine). Mass remains configurable.
    SPARE_PARTS_BOX = {
        -- Visual only: lost part resource drives cardboard and paper dirt.
        VISUALS = {
            ENABLED = true,
            DIRT_SCALE = 0.85,
            DIRT_EXPONENT = 1.3,
            LABEL_DIRT_SCALE = 0.55,
            DIRT_COLOR = {0.20, 0.14, 0.08}
        },
        MIN_DIMENSION = 0.08,
        MAX_DIMENSION = 2.0,
        MIN_MASS_KG = 0.1,
        MAX_MASS_KG = 200,
        -- Size profiles of both the preview samples and the real parts boxes.
        -- Mass is physical, not the real weight: lighter PhysX bodies wobble
        -- and get launched. The component mass in each baked XML is a floor
        -- that also covers boxes saved with the former 2 / 8 kg.
        PREVIEW_SIZES = {
            S = {width = 0.25, height = 0.20, length = 0.18, mass = 12},
            M = {width = 0.45, height = 0.35, length = 0.30, mass = 15},
            L = {width = 0.80, height = 0.60, length = 0.50, mass = 20}
        },
        -- Pose of a box in a firm grip (objects/sparePartsBox/partsBoxHand.xml), per size.
        -- The box hangs with its top at the hand; OFFSET moves it in the proxy's space [m],
        -- ROTATION turns it [deg]. Tune in game: the box must clear the leg and the camera.
        HAND_POSE = {
            S = {OFFSET = {0, 0, 0.05}, ROTATION = {0, 90, 0}},
            M = {OFFSET = {0, 0, 0.12}, ROTATION = {0, 90, 0}},
            L = {OFFSET = {0, 0, 0.22}, ROTATION = {0, 90, 0}}
        },
        -- Box size of a real part per component; components without an
        -- entry use DEFAULT_SIZE.
        DEFAULT_SIZE = "M",
        COMPONENT_SIZES = {
            cylinderPistonCranktrain = "L",
            cylinderHeadValveTrain = "L",
            radiator = "L",
            torqueConverter = "L",
            cvtVariator = "L",
            manualGearSet = "L",
            powershiftGearSet = "L",
            automaticGearSet = "L",
            differentialFinalDrive = "L",
            finalReductionSet = "L",
            ptoDriveShaft = "L",
            workEquipmentHydraulicCylinders = "L",
            hitchLiftCylinders = "L",
            threePointHitch = "L",
            frontDriveAxle = "L",
            trackTensioner = "L",
            injectorSet = "S",
            thermostat = "S",
            engineControlUnit = "S",
            workEquipmentPinsBushings = "S",
            oilFilter = "S",
            fuelFilter = "S",
            transmissionHydraulicOilFilter = "M",
            hydraulicOilFilter = "M",
            hydraulicHoses = "M",
            implementFrame = "L",
            implementRunningGear = "L",
            rollerDrums = "L",
            implementHydraulicCylinders = "L",
            plowShares = "M",
            subsoilerShanks = "M",
            harrowDiscs = "M",
            cultivatorTines = "M",
            implementHydraulicHoses = "M",
            implementToolBearings = "S"
        },
        -- Consumables sold boxed like parts (the inspection replaces the
        -- other ones in place), in parts menu order, with their item name.
        CONSUMABLE_PARTS = {
            {id = "oilFilter", nameKey = "ads_ws_consumable_oil_filter"},
            {id = "fuelFilter", nameKey = "ads_ws_consumable_fuel_filter"},
            {id = "transmissionHydraulicOilFilter", nameKey = "ads_ws_consumable_transmission_hydraulic_filter"},
            {id = "hydraulicOilFilter", nameKey = "ads_ws_consumable_hydraulic_filter"}
        },
        -- Fixed-size parts sold in the vehicle's size grade, delivered as
        -- their own shop item (ADS_ConsumablePack) instead of a parts box;
        -- listed first in the parts menu.
        GRADED_PARTS = {
            {id = "battery", nameKey = "ads_ws_consumable_battery"},
            {id = "airFilter", nameKey = "ads_ws_consumable_air_filter"}
        },
        -- Tier of a consumable quality (boxed and graded parts): Original is
        -- the OEM part, Lizard the aftermarket one. There are no used consumables.
        CONSUMABLE_PART_QUALITIES = {OEM = "ORIGINAL", AFTERMARKET = "LIZARD", PREMIUM = "PREMIUM"},
        -- Residual value: new list price * ratio * resource^exponent.
        -- A half-life part returns 10% of new price; at 20% only 0.64%.
        SELL_PRICE_RATIO = 0.8,
        SELL_RESOURCE_EXPONENT = 3,
        -- Allow a full parts pallet in the cart. Loose pickup still needs
        -- one shop spawn location per part.
        MAX_ORDER_UNITS = 24,
        MAX_LOOSE_PICKUP_UNITS = 20
    },

-- ==========================================================
--                      TRACTOR JACK
-- ==========================================================

    TRACTOR_JACK = {
        AIM_DISTANCE = 2.4,
        USE_DISTANCE = 2.8,
        AIM_INTERVAL_MS = 100,
        PUMP_STROKES = 8,
        PUMP_MS = 440,
        LOWER_MS = 700
    },

    FIELD_SERVICE_SKID = {
        DAILY_GLASS_RECOVERY = {BASE = 0.25, RAIN = 0.35}, -- fraction of ambient wetness restored per second
        WORKSHOP_RADIUS = 20, -- m to the vehicle bounds with the crane deployed
        CRANE_REACH = 3.0, -- from the player's feet to the switch on a loaded pickup
        CRANE_DURATION_MS = 3000,
        DAILY_CRANE_DURATION_MS = 4500, -- includes the automatic outrigger sequence
        DAILY_SUPPORT_CHECK_MS = 500, -- server, only while the Daily crane is fully deployed
        HOSE_DIAMETER_MULTIPLIER = 1.15,
        ROLLER_HOSE_DIAMETER_SCALE = 0.65, -- 13 mm through the 14 mm gap between the guide rollers
        ROLLER_HOSE_START_LEAD = 0.27, -- clear the front lip of the drip pan before bending
        LOCKER_REACH = 2.2,
        LOCKER_MAX_SPEED_KMH = 0.5,
        -- Skid to vehicle for its charger leads (m), with chargerJumperCablesSkid.xml's tether.
        CHARGER_MAX_CONNECTION_DISTANCE = 12.0,
        FILL_REACH = 2.4,
        FILL_AIM_RADIUS = 0.15,
        HOLDER_EQUIP_TIMEOUT_MS = 2000,
        POUR_INTERVAL_MS = 100,
        DIESEL_FILL_REACH = 2.6,
        DIESEL_FILL_AIM_RADIUS = 0.22,
        DIESEL_POUR_LITERS_PER_SECOND = 4.0,
        BARREL_REACH = 3.5,
        BARREL_SCAN_MS = 250,
        -- Max distance from the driven vehicle to a skid filled at a fuel station.
        FUEL_STATION_REACH = 12,
        -- Locker slots, one storage reached from both sides (capped by ADS_VehicleToolBox.MAX_SLOTS).
        STORAGE_SLOTS = 12,
        LOCKER_LARGE_CANISTER_LITERS = 30, -- skid, Daily and SU-400 body
        TRUCK_STORAGE_SLOTS = 24, -- two independently accessed banks of 12 on the Daily
        REFILL_MARKUP = 0.08, -- convenience charge on workshop fluid purchases
        -- Service cart: tools in its drawer, and one storage for parts,
        -- filters, batteries and canisters; the drawer slides out this far
        -- [m] in this time [ms].
        CART_TOOL_SLOTS = 8,
        CART_STORAGE_SLOTS = 8,
        CART_DRAWER_TRAVEL = 0.46,
        -- Stored items shown on the shelves, scaled down from their real size.
        CART_DISPLAY_SCALE = 0.9,
        CART_DRAWER_MOVE_MS = 600,
        -- Mass [t] the cart's wheels gain while its storage holds anything
        -- (100 kg empty, 250 kg loaded); a loaded cart can't be lifted.
        CART_LOADED_EXTRA_MASS = 0.15,
    },

    -- Tri-wall parts pallet (ADS_TriWallPallet): a separate compartment on each side.
    TRIWALL_PALLET = {
        -- Items dropped on the lid are stored automatically (admin setting,
        -- all players).
        AUTO_LOAD_ENABLED = true,
        SLOTS_PER_SIDE = 12, -- capped by ADS_VehicleToolBox.MAX_SLOTS (one wheel)
        LOCKER_REACH = 2.2,
        LOCKER_MAX_SPEED_KMH = 0.5,
        -- A compatible item let go of in the loading trigger on top is stored
        -- once it has stayed there, out of anyone's hands, for this long.
        LOAD_TRIGGER_DELAY_MS = 600,
        LOAD_SCAN_INTERVAL_MS = 250,
        -- Only items within this distance (m, per axis) of the zone are
        -- checked every LOAD_SCAN_INTERVAL_MS. One pass over all vehicles
        -- finds them again every LOAD_NEAR_REFRESH_MS, when the pallet has
        -- moved LOAD_NEAR_MOVE_M, or when a vehicle is added or removed.
        LOAD_NEAR_RADIUS = 10,
        LOAD_NEAR_REFRESH_MS = 1000,
        LOAD_NEAR_MOVE_M = 1,
        -- Loading zone around the triWallLoadTrigger node (its local axes, m):
        -- the root of an item lying on the lid sits just below the node.
        LOAD_ZONE_HALF_SIZE = 0.35,
        LOAD_ZONE_MIN_Y = -0.3,
        LOAD_ZONE_MAX_Y = 0.35,
        -- Work orders on a vehicle within this distance (m, from the pallet to
        -- the vehicle body) use the parts and materials in the compartments:
        -- a part is taken out and put down beside the vehicle when it is used.
        SUPPLY_RADIUS = 15,
        -- Optional packing at any destination, charged per pallet (24 parts).
        -- Such a pallet sells for this amount too.
        PACKAGED_FEE = 10,
    },

    OIL_DRAIN_CART = {
        USE_DISTANCE = 2.6,
        GUN_EQUIP_TIMEOUT_MS = 2000,
        INPUT_HOLD_MS = 600,
        PUMP_AIM_DISTANCE = 2.5,
        PUMP_PLAYER_DISTANCE = 3.5,
        PUMP_STEP_MS = 100,
        PUMP_AIM_INTERVAL_MS = 150,
        PUMP_REQUEST_TIMEOUT_MS = 750,
        PUMP_LITERS_PER_SECOND = 2.5,
        -- Pouring the portable drain pan from a firm grip into a waste drum (same transfer).
        PAN_POUR_LITERS_PER_SECOND = 1.5,
        STEP_MS = 25,
        FOLD_MS = 750,
        TRAVEL_MS = 1100,
        MAX_START_SPEED_KMH = 0.15,
        REPOSITION_DISTANCE = 0.12,
        REPOSITION_ANGLE_DEGREES = 10
    },

-- ==========================================================
--                       HAND TOOLS
-- ==========================================================

    HAND_TOOLS = {
        BATTERY_TESTER = {
            AIM_DISTANCE = 2.2,
            MAX_CABLE_DISTANCE = 2.8,
            UPDATE_MS = 250
        },
        RAYCAST_DISTANCE = 2.0,
        AIR_GUN = {
            MOTOR_RUN_ON_MS = 4500, -- reservoir refill after taking the gun or using air
            FILTER_DUST_SCALE = 0.28, -- size and emission rate relative to fan dust
            FILTER_DUST_SURFACE_OFFSET = 0.035, -- keep the cloud just outside the filter (m)
            -- Radiator / air intake blow-out dust (fan dust puffs): size and rate relative to fan
            -- dust; puffs leave the hit point sideways across the air jet (SIDE) with a little
            -- rebound back along it (BACK).
            BLOW_OUT_DUST_SCALE = 0.40,
            BLOW_OUT_DUST_SIDE = 1.0,
            BLOW_OUT_DUST_BACK = 0.35,
            COIL_START_LEAD = 0.14, -- flexible tail from the cart outlet (m)
            CASE_GUIDE = {halfWidth = 0.44, depth = 0.44, top = 1.25}, -- AC-100 guard and handle, cart space (m)
            COIL_END_LEAD = 0.11, -- flexible tail from the pistol (m)
            COIL_COLOR = {0.012, 0.018, 0.024}, -- black TPE on the AC-100 cart
            HOSE_DIAMETER_SCALE = 0.48, -- 9.6 mm hose from the 20 mm mesh
            HOSE_START_LEAD_LENGTH = 0.045, -- straight section at the compressor fitting (m)
            HOSE_END_LEAD_LENGTH = 0.035, -- straight section at the gun fitting (m)
            RETURN_UNHELD_MS = 300
        },

        -- Self-service wrench pose (client visuals only): move toward the
        -- work, then recoil/vibrate only during the impact wrench accents.
        -- Distances are metres, angles degrees and transitions real ms.
        IMPACT_WRENCH_ANIMATION = {
            -- Relative selection weight; other repair accents have weight 1.
            SOUND_SELECTION_WEIGHT = 2,
            -- Sound XML template names, independent of variant order.
            SOUND_TEMPLATES = {
                repair1 = true, repair2 = true, repair7 = true, repair8 = true, repair9 = true,
                repair21 = true, repair22 = true, repair23 = true, repair24 = true, repair25 = true
            },
            RAISE_DURATION_MS = 300,
            RETURN_DURATION_MS = 350,
            WORK_TILT_DEGREES = -10,
            WORK_YAW_DEGREES = 15,
            LIFT_METERS = 0.035,
            REACH_METERS = 0.045,
            -- Wrench model parts: trigger travel into the grip, how fast it
            -- is pulled/released, and the visible socket speed (kept low so
            -- the hex does not strobe at frame rate).
            TRIGGER_TRAVEL_METERS = 0.006,
            TRIGGER_DURATION_MS = 90,
            SOCKET_TURNS_PER_SECOND = 2.5,
            VIBRATION_FREQUENCY_HZ = 14,
            VIBRATION_DEGREES = 0.48,
            RECOIL_METERS = 0.002
        },

        -- Grease gun: greases the lubrication point under the crosshair (the
        -- manual-inspection points, ADS_ServicePoints.LUBRICATION_POINT_KEYS),
        -- within SERVICE_POINTS.USE_DISTANCE of it. The server adds this slack
        -- (m), since client and server build their point caches separately.
        GREASE_POINT_SERVER_TOLERANCE = 1.0,
        -- Grams of grease pumped by one stroke of the gun into a small point.
        -- How much a stroke raises a point follows the point size
        -- (CONSUMABLES.GREASE_POINT_GRAMS): big machines take more strokes,
        -- bounded by GREASE_STROKE_SCALING.
        GREASE_STROKE_GRAMS = 8,
        -- Big points take bigger strokes so they do not take minutes: up to
        -- REFERENCE_GRAMS a point takes GREASE_STROKE_GRAMS strokes as before;
        -- above it the strokes to fill an empty point grow as
        -- (grams / REFERENCE_GRAMS) ^ EXPONENT from the reference count, never
        -- above MAX_STROKES (one stroke a second: about 3 s for a small
        -- tractor, 15 s for the work unit of a big combine). The grease used
        -- is the same, only each stroke carries more of it.
        GREASE_STROKE_SCALING = {
            REFERENCE_GRAMS = 24,
            EXPONENT = 0.6,
            MAX_STROKES = 15
        },
        GREASE_USE = {
            CONNECT_MS = 1500,
            STROKE_INTERVAL_MS = 1000,
            DISCONNECT_MS = 600,
            VALIDATE_MS = 200,
            -- Owner: the hose stays on while the aimed point is briefly lost
            -- (a flickering occlusion check); longer means looking away.
            TARGET_GRACE_MS = 300
        },
        -- Pitch forward: the barrel rests about 30 degrees above the camera's
        -- horizon. Blend over connection/disconnection, keep it between doses.
        -- Forward reach (m) is first-person only, preserving the remote grip.
        GREASE_USE_ANIMATION = {
            PITCH_DEGREES = -49.5,
            FORWARD_METERS = 0.10
        },
        -- One visual pump cycle per confirmed stroke: press/return in ms,
        -- grip tilt in degrees and camera-only forward movement in metres.
        -- Bound the queue so fast clicks or a batched stream cannot leave
        -- the gun pumping long after the player finishes.
        GREASE_STROKE_ANIMATION = {
            PRESS_DURATION_MS = 180,
            RETURN_DURATION_MS = 220,
            -- Whole gun: a light push of the wrist with each squeeze.
            TILT_DEGREES = 1.5,
            FORWARD_METERS = 0.008,
            -- Lever mechanism: the lever closes toward the barrel about its
            -- pin on the link, the link swings a little on the head and the
            -- plunger is driven into the head.
            LEVER_DEGREES = 10,
            LINK_DEGREES = 2,
            PLUNGER_STROKE_METERS = 0.0058,
            MAX_QUEUED_STROKES = 2
        },
        -- Field Service 620: open the case to access its shared storage.
        -- Latches release first, the lid opens, then the shallow drawer slides.
        TOOL_CASE = {
            SLOTS = 8,
            OPEN_DEGREES = 105,
            LATCH_DEGREES = 70,
            LATCH_SHARE = 0.24,
            DRAWER_START = 0.68,
            DRAWER_TRAVEL = 0.195,
            LOWER_DRAWER_TRAVEL = 0.32,
            USE_DISTANCE = 2.4,
            MENU_REFRESH_MS = 100,
            MENU_TRANSFER_TIMEOUT_MS = 2000,
            OPEN_MS = 1500,
            CLOSE_MS = 650
        },
        -- Tool box of every self-propelled vehicle (ADS_VehicleToolBox): third
        -- sector of the bare-hand inspection wheel. One item per slot; slots by
        -- the vehicle's consumable size grade (battery, else air filter).
        VEHICLE_TOOL_BOX = {
            SLOTS_BY_GRADE = { S = 4, M = 6, L = 8 },
            DEFAULT_SLOTS = 4,
            MAX_SPEED_KMH = 1.0, -- the vehicle must stand still
            SERVER_DISTANCE_TOLERANCE = 1.0, -- m added to INSPECTION_USE_DISTANCE on the server (latency)
            RELEASED_ITEM_REACH = 3.0, -- m: a client's just-released bare-hand item the server still accepts
            MARKER_AIM_RADIUS = 0.13, -- fraction of screen height: keep the vehicle around its marker
            MENU_REFRESH_MS = 100,
            TRANSFER_TIMEOUT_MS = 2000,
            FALLBACK_SYNC_MS = 2000, -- stored items follow their vehicle (hidden) at this interval
            FALLBACK_MOVE_DISTANCE = 5, -- m the vehicle must move before they are repositioned
            RESOLVE_TIMEOUT_MS = 60000 -- give up on saved items that never appear after loading
        },
        -- Pose of a single grease cartridge in a firm grip (objects/greaseCartridge/greaseCartridgeHand.xml):
        -- the tube's centre sits OFFSET [m] from the hand, turned by ROTATION [deg].
        -- Portable drain pan in a firm grip (ADS_DrainPanHandTool): the held pan hangs from its
        -- right handle with the spout forward, then lifts towards the crosshair before tilting.
        DRAIN_PAN = {
            OFFSET = {-0.31, -0.12, 0},   -- pan origin from the grip (m)
            ROTATION = {0, 90, 0},        -- turns the spout (-X of the pan) to the front
            TILT_DEGREES = 40,            -- positive tips the spout down
            LIFT_OFFSET = {0.30, 0.46, 0}, -- move the spout nearer the aim line before tilting
            LIFT_PHASE = 0.45,              -- fraction of the pose used for lifting
            POUR_POSE_DURATION_MS = 1300,
            RETURN_DURATION_MS = 1000,
            STREAM_START_PROGRESS = 0.90,
            STREAM_RADIUS = 0.020,
            FLUID_REFRESH_MS = 200        -- copy the pan's fill animation to the held model
        },
        -- Oil trolley: while it is pushed, R uses the drum or place nearest to it.
        DRUM_TROLLEY = {
            SWITCH_MARGIN = 0.15, -- m another drum must be nearer before the choice changes
            -- Setting the drum on the ground (ADS_DrumPlacement): how far its middle may be
            -- from the trolley [m], how far the player may walk from the trolley meanwhile,
            -- the room of the drum and of the trolley (half width, half length), and the
            -- trolley's speed [km/h] up to which the action is offered.
            GROUND_RANGE = 2.0,
            GROUND_PLAYER_RANGE = 4.0,
            DRUM_HALF_EXTENTS = {0.31, 0.46, 0.31, isRound = true},
            TROLLEY_HALF_SIZE = {0.42, 0.52},
            GROUND_MAX_SPEED = 0.5
        },
        -- A 200 l drum moved by hand (objects/oilBarrel/drumHand.xml), held at the rim of the
        -- lid. OFFSET moves its bottom centre in the proxy's space [m], ROTATION turns it
        -- [deg]; both are visual only.
        DRUM_HAND = {
            EMPTY_MASS_KG = 20, -- same as the component mass in looseDrum.xml
            -- Drum and fluid together: about 45 l of oil or 38 l of coolant. Heavier drums
            -- need the trolley, on a pallet as well as on the ground.
            MAX_MASS_KG = 60,
            -- A drum standing this close to a vacant place [m] is offered to it without taking it first.
            NEARBY_PLACE_RANGE = 2.0,
            OFFSET = {0, -0.84, 0.26},
            ROTATION = {0, 90, 0}
        },
        GREASE_CARTRIDGE_HAND = {
            OFFSET = {0, -0.05, 0},
            ROTATION = {0, 0, 0}
        },
        -- Both models start at their bottom centre. The oiler grip sits on
        -- the rear handle, with its spout pointing forward in hand.
        CHAIN_OIL_BOTTLE_HAND = {
            OFFSET = {0, -0.08, 0},
            -- Like the larger cans, the neck leads along grip +Z.
            ROTATION = {0, 90, 0}
        },
        LEVER_OILER_HAND = {
            STROKE_ML = 4,
            LEVER_DEGREES = 14,
            WORK_PITCH_DEGREES = 24,
            WORK_FORWARD_METERS = 0.035,
            OFFSET = {0, -0.076, 0.086},
            ROTATION = {0, -90, 0}
        },
        -- Shop blow gun on a machine's own compressed air (ADS_HandTools, vehicle air gun). It is
        -- connected at the machine's air outlet point; the hose runs from under the body like
        -- the jumper leads. Air flows only while the engine runs.
        VEHICLE_AIR_GUN = {
            MAX_DISTANCE = 8.0, -- m from the vehicle body; farther away the hose comes off
            RANGE_CHECK_MS = 500,
            CONNECT_SERVER_TOLERANCE = 1.0, -- m added to SERVICE_POINTS.USE_DISTANCE from the body on the server
            MOTOR_RUN_ON_MS = 4500, -- muffled reservoir refill after using air
            TAKE_CONNECT_TIMEOUT_MS = 3000 -- a gun taken through the inspection wheel connects within this time
        },
        -- Jumper cable clamps: the upper jaws open by OPEN_DEGREES while the
        -- owner aims at a vehicle (OPEN_SPEED: full strokes per second).
        JUMPER_CLAMPS = {
            OPEN_DEGREES = 22,
            OPEN_SPEED = 6
        },
        -- Mains cord of the workshop appliances (ADS_MainsCord):
        -- length (m, printed on every label) and the interval of its connection
        -- checks and of recharging the charger's battery.
        MAINS_CORD = {
            CABLE_LENGTH_M = 8,
            CHECK_INTERVAL_MS = 250,
            -- AC-100, FD-200 and OD-65 motor ratings on the mains labels.
            COMPRESSOR_KW = 1.50,
            DISPENSER_KW = 0.55,
            DRAIN_PUMP_KW = 0.37
        },
        -- Mobile charger display and leads (presentation only, ADS_MobileCharger).
        -- The display alternates current / charge every ALTERNATE_MS; the SOC bar
        -- runs a segment every BAR_STEP_MS while charging. Leads: adaptive curves
        -- from the cable glands to the clamps (CLAMP_OFFSET in the clamp node).
        -- CABLE_START_LEAD_LENGTH holds a straight exit outside the case (m);
        -- CABLE_END_LEAD_LENGTH a straight exit out of the clamp sleeve along
        -- CLAMP_EXIT_DIRECTION (clamp body space) before the cable bends down;
        -- While connected they end just below the centre of the underbody,
        -- spread by CLIP_SPREAD (m). Ordinary jumper leads share these clamp,
        -- cable and underbody settings. Probe up from CLIP_PROBE_BELOW below the
        -- size box; leave CLIP_CLEARANCE below the hit. Missing collisions
        -- use FALLBACK_CLIP_HEIGHT above the size box's bottom (all in m).
        MOBILE_CHARGER = {
            BLINK_MS = 1000,
            ALTERNATE_MS = 2500,
            BAR_STEP_MS = 450,
            REFRESH_MS = 500,
            CABLE_START_LEAD_LENGTH = 0.06,
            CASE_GUIDE = {halfWidth = 0.40, depth = 0.44, top = 1.02}, -- MC-60 wheels and cover, cart space (m)
            CABLE_END_LEAD_LENGTH = 0.05,
            -- the power lamp blinks from this charge of the built-in battery
            LOW_CHARGE = 0.2,
            -- free clamps that are carried but not held (another hand tool
            -- selected) return to the charger's pocket after this time (ms)
            RETURN_UNHELD_MS = 300,
            -- connected clamps released from the target go into the player's
            -- hands; the owner gets this long to equip them (ms). At the
            -- charger itself (holder action, within STORE_REACH m) they stay stored.
            HANDOVER_GRACE_MS = 2000,
            STORE_REACH = 3.0,
            CLAMP_EXIT_DIRECTION = { 0.04523, -0.99898, 0 },
            CABLE_DIAMETER_SCALE = 1.3,
            COLOR_POS = { 0.45, 0.03, 0.025 },
            COLOR_NEG = { 0.03, 0.03, 0.03 },
            CLAMP_OFFSET = { 0, 0, 0 },
            CLIP_SPREAD = 0.06,
            CLIP_PROBE_BELOW = 0.5,
            CLIP_CLEARANCE = 0.025,
            FALLBACK_CLIP_HEIGHT = 0.3
        },
        -- Hand grease gun hose: a chain of capsule segments along one cubic
        -- curve from the outlet to the coupler. START_DIR and the arms are the
        -- model's rest curve (gun model units, before the 1.5 node scale).
        -- Small hand displacements impart proportionally weak motion to a
        -- critically damped relative offset, rather than accumulating the
        -- hand's full world-space lag against a hard stop. A held-use session
        -- attaches it once to hoseTarget and keeps it there between strokes.
        GREASE_HOSE = {
            START_DIR = { -1, 0, 0 },
            START_ARM = 0.045,
            END_ARM = 0.075,
            REST_AXIS = { 0, -1, 0 },
            RESPONSE_RATE = 2.5,
            MOTION_GAIN = 0.12,
            TELEPORT_DISTANCE = 0.5,
            GRAVITY = 0.015,
            -- Maximum inertial displacement about the gravity-sagged rest (m).
            MAX_SWING = 0.035,
            -- Bend forward in the outlet's model frame, then guide onto the
            -- fitting. This first move must not follow the target's side.
            CONNECT_BEND_DEGREES = 60,
            CONNECT_FORWARD_DIR = { -1, 0, 0 },
            -- Fold, straighten at the base, then reach (fractions of connect).
            CONNECT_FOLD_SHARE = 0.5,
            CONNECT_STRAIGHTEN_SHARE = 0.7,
            CONNECT_BASE_ARM = 0.018,
            CONNECT_BEND_ARM = 0.025,
            REACH = 0.85
        },
        -- Reloading the gun with a cartridge: duration (ms) and how far the
        -- cartridge may be from the player's eyes (m).
        GREASE_RELOAD_DURATION_MS = 4000,
        -- Presentation only; offsets use the gun's local model frame.
        GREASE_RELOAD_ANIMATION = {
            TILT_DEGREES = -12,
            ROLL_DEGREES = -10,
            LEVER_OPEN_DEGREES = 30,
            LIFT_METERS = 0.12,
            FORWARD_METERS = 0.18,
            -- Leave the lever's plane before bringing the long cartridge in.
            CYLINDER_OFFSET = { 0.105, -0.12, 0.05 },
            ROD_PULL_METERS = 0.16,
            UNSCREW_DEGREES = -180,
            CARTRIDGE_APPROACH_METERS = 0.10,
            CARTRIDGE_CLEARANCE_METERS = 0.205
        },
        GREASE_CARTRIDGE_REACH = 2.5,
        GREASE_CARTRIDGE_MARKER_DISTANCE = 1.5,
        JUMPER_CABLES_MAX_CONNECTION_DISTANCE = 12.0,
        -- Mobile charger leads: charger to vehicle (m); the field service skid's
        -- longer leads use FIELD_SERVICE_SKID.CHARGER_MAX_CONNECTION_DISTANCE.
        -- Keep in line with the <tethered range> of the leads' hand tool XML.
        MOBILE_CHARGER_MAX_CONNECTION_DISTANCE = 8.0,

        -- Firm canister grip: server-side reach checks and where a released
        -- canister is placed relative to the player's view. The item is set
        -- down on the surface below the release point (searched downwards up
        -- to SURFACE_SEARCH m, placed SURFACE_GAP m above it) and kept
        -- WALL_CLEARANCE m away from an obstacle in front, but no closer to
        -- the player than MIN_FORWARD m.
        CANISTER_GRIP_MAX_DISTANCE = 3.0,
        GRIP_MARKER_DISTANCE = 1.5,
        DRUM_PUMP = {
            APPROACH_MS = 480, -- Move the open neck under the outlet before dispensing.
            RETURN_MS = 380,
            OUTLET_GAP = 0.055, -- m from outlet to lip
            STREAM_DEPTH = 0.07, -- m the liquid falls on below the lip
            APPROACH_DIP = 0.09, -- m of clearance for the handle during insertion
            CYCLE_MS = 1582, -- One complete lever sound.
            LITERS_PER_CYCLE = 2,
            TRANSFER_INTERVAL_MS = 100
        },
        -- Pouring into a drum goes through its large bung (ADS_DrumBung, visual only).
        DRUM_BUNG = {
            OPEN_MS = 350,          -- plug out or back in
            HOLD_MS = 120,          -- stays open this long after a tool last asked for it
            CLOSE_PROGRESS = 0.5,   -- the plug returns once the tool is this far back (0..1)
            RIM_HEIGHT = 0.004,     -- m of the open neck above the pump socket
            PLUG_START = 0.004,     -- m the plug sits higher when the neck appears
            PLUG_OFFSET = {0.09, -0.003, 0}, -- m: the removed plug lies on the lid beside the neck
            APPROACH_LIFT = 0.12,   -- m a tool rises on its way over the edge of the drum
            GUN_APPROACH_MS = 450,
            -- Final pose per tool, see ADS_DrumBung.blendPose. The gun and the waste wand
            -- reach into the neck, the canister and the drain pan pour from above it.
            -- SIDE turns the tool to the player's right [deg]: 0 comes from the player's
            -- side and hides the opening, 90 comes straight from the right.
            CANISTER = {SPOUT_PITCH = -50, HEIGHT = 0.05, SIDE = 65},
            GUN = {SPOUT_PITCH = -65, HEIGHT = -0.045, SIDE = 50},
            PAN = {PIVOT_PITCH = -40, HEIGHT = 0.09, SIDE = 65},
            HOSE = {SPOUT_PITCH = -35, SIDE = 60}, -- a vehicle's drain hose (ADS_DrainHose)
            -- The same poses over the neck of a standing canister: higher and less deep,
            -- because its handle rises next to the neck.
            NECK = {
                CANISTER = {SPOUT_PITCH = -50, HEIGHT = 0.10, SIDE = 65},
                GUN = {SPOUT_PITCH = -65, HEIGHT = -0.02, SIDE = 50}
            },
            -- Keep the nozzle nearly level at the station's rear panel.
            FILLER = {
                CANISTER = {SPOUT_PITCH = -50, HEIGHT = 0.08, SIDE = 35},
                GUN = {SPOUT_PITCH = -15, HEIGHT = -0.02, SIDE = 0}
            },
            STREAM_DEPTH = 0.07     -- m the liquid falls on below the rim, so that its end is out of sight
        },
        CANISTER_RELEASE_MAX_DISTANCE = 2.5,
        CANISTER_RELEASE_FORWARD_OFFSET = 0.7,
        CANISTER_RELEASE_DROP_HEIGHT = 0.3,
        CANISTER_RELEASE_MIN_FORWARD = 0.15,
        CANISTER_RELEASE_WALL_CLEARANCE = 0.05,
        CANISTER_RELEASE_SURFACE_SEARCH = 3.0,
        CANISTER_RELEASE_SURFACE_GAP = 0.02,

        -- Fall-through rescue (server) for the loose ratchet and filter pliers.
        -- These thin tools can tunnel through terrain after a throw even with CCD.
        -- Each check reads one position and one terrain height per object;
        -- the object list is rebuilt from the vehicle list at a slower rate.
        -- An object deeper than GROUND_RESCUE_DEPTH below the terrain (deeper
        -- than a service pit) is dropped again GROUND_RESCUE_LIFT above its last
        -- place on the surface (not deeper than GROUND_RESCUE_SAFE_DEPTH) or
        -- above the terrain where it is. The generous lift keeps it from
        -- appearing inside the ground it fell through.
        GROUND_RESCUE_CHECK_MS = 1000,
        GROUND_RESCUE_SCAN_MS = 5000,
        GROUND_RESCUE_DEPTH = 2.0,
        GROUND_RESCUE_SAFE_DEPTH = 0.05,
        GROUND_RESCUE_LIFT = 1.0,

        -- Manual refill from a held canister: pour rate per fluid (l/s), how
        -- far the crosshair reaches a vehicle, and the server-side
        -- player-to-vehicle limit.
        CANISTER_POUR_LITERS_PER_SECOND = {
            diesel = 2.0,
            gearOil = 0.8,
            motorOil = 0.8,
            transmissionHydraulicOil = 1.6,
            hydraulicOil = 1.6,
            coolant = 1.6,
            usedOil = 0.8,
            usedFluids = 1.6
        },
        CANISTER_POUR_MAX_VEHICLE_DISTANCE = 6.0,

        -- Visual pour pose: tilt around the grip (local X, degrees), with
        -- smooth transitions into and out of the server-confirmed pour (ms).
        CANISTER_POUR_ANIMATION = {
            TILT_DEGREES = 105,
            TILT_DURATION_MS = 650,
            RETURN_DURATION_MS = 450
        },

        -- Liquid stream of a pouring canister or oil gun (clients only,
        -- visual). It leaves the spout along its direction (horizontally for
        -- a tool with LEVEL_EXIT) at the tool's EXIT_SPEED and bends down in a
        -- ballistic arc, drawn with equal turns at every joint (at most
        -- ARC_MAX_TIME s of flight), then drops vertically to the first
        -- surface below, probed every RAYCAST_INTERVAL_MS and limited to
        -- MIN_LENGTH..MAX_LENGTH (m). It runs on INTO_SURFACE m behind that
        -- surface, so that no gap shows at a filler. It reaches down and drains away at
        -- FALL_SPEED (m/s), narrows by TAPER over its first TAPER_LENGTH (m)
        -- and pulses by WOBBLE at WOBBLE_HZ. Radius per fluid: below.
        POUR_STREAM = {
            FILENAME = "effects/canister/pourStream.i3d",
            MIN_LENGTH = 0.05,
            MAX_LENGTH = 1.6,
            INTO_SURFACE = 0.04,
            FALL_SPEED = 3.5,
            RAYCAST_INTERVAL_MS = 100,
            WOBBLE = 0.12,
            WOBBLE_HZ = 7,
            ARC_MAX_TIME = 0.4,
            GRAVITY = 9.81,
            TAPER = 0.3,
            TAPER_LENGTH = 0.6
        },

        -- Held canister: the cap comes off once the tilt passes
        -- CAP_OFF_PROGRESS (share of the pour pose, 0..1) and is back on when
        -- the canister is upright again; liquid flows while the server reports
        -- a pour and the tilt has passed STREAM_START_PROGRESS. Outflow speed
        -- (m/s), level outflow (LEVEL_EXIT: the arc does not follow the
        -- camera pitch of the held pose) and stream radius per fluid at the
        -- spout (m).
        CANISTER_POUR_EFFECT = {
            CAP_OFF_PROGRESS = 0.15,
            STREAM_START_PROGRESS = 0.8,
            EXIT_SPEED = 0.4,
            LEVEL_EXIT = true,
            STREAM_RADIUS = {
                diesel = 0.012,
                motorOil = 0.009,
                transmissionHydraulicOil = 0.012,
                hydraulicOil = 0.012,
                gearOil = 0.008,
                coolant = 0.012
            }
        },

        -- Installing a carried part (battery, air filter) takes this long (ms).
        PART_INSTALL_DURATION_MS = 6000,

        -- Dispensing gun of the oil dispenser trolley: pump rate per fluid
        -- (l/s). Reach and vehicle distance follow the canister values above.
        OIL_GUN_FLOW_STEPS = {10, 15, 20, 25, 35, 50, 65, 80, 100, 125}, -- % of nominal, up to 15 network steps
        OIL_GUN_FLOW_DISPLAY_MS = 2000,
        OIL_GUN_REQUEST_TIMEOUT_MS = 5000,
        OIL_GUN_POUR_LITERS_PER_SECOND = {
            gearOil = 1.5,
            motorOil = 1.5,
            transmissionHydraulicOil = 2.5,
            hydraulicOil = 2.5,
            coolant = 2.5
        },
        -- Switching away from a tethered oil gun/hose leaves it carried but not
        -- held; return it to its holder after this delay (ms).
        OIL_GUN_RETURN_UNHELD_MS = 300,
        -- Client pour pose: lower the nozzle around the grip (degrees),
        -- lift/reach in first person (metres), with a subtle pump pulse.
        OIL_GUN_POUR_ANIMATION = {
            RAISE_DURATION_MS = 300,
            RETURN_DURATION_MS = 350,
            WORK_TILT_DEGREES = 8,
            WORK_YAW_DEGREES = 10,
            LIFT_METERS = 0.025,
            REACH_METERS = 0.04,
            WASTE_SUCTION_REACH_METERS = 0.40,
            PULSE_FREQUENCY_HZ = 4,
            PULSE_METERS = 0.001
        },
        -- Oil gun stream (see POUR_STREAM): liquid leaves the nozzle while the
        -- server reports a pour and the pour pose has passed
        -- STREAM_START_PROGRESS (0..1); outflow speed (m/s) and radius per
        -- fluid at the nozzle (m), slightly inside the 7 mm nozzle tip.
        OIL_GUN_POUR_EFFECT = {
            STREAM_START_PROGRESS = 0.6,
            EXIT_SPEED = 1.0,
            STREAM_RADIUS = {
                motorOil = 0.0045,
                transmissionHydraulicOil = 0.0045,
                hydraulicOil = 0.0045,
                gearOil = 0.0045,
                coolant = 0.0045,
                diesel = 0.0045
            }
        },
        -- Client-only delivery hose; automatically pays out and retracts.
        -- Its visible length does not change the vanilla tether's reach.
        -- Litre meters: drum litres on the oil dispenser's pump box, poured litres on the gun LCD.
        -- The trolley display stays lit AWAKE_MS after the gun or the drum
        -- level last changed; LOW lights below LOW_LITERS in the drum. The gun
        -- trigger turns up to TRIGGER_DEGREES about its pin in TRIGGER_MS while
        -- pouring (flip the sign if it moves away from the grip). In first person
        -- the gun is turned about its grip by HOLD_PITCH (negative: nozzle up), HOLD_YAW
        -- and HOLD_ROLL so the LCD on its cover faces the camera, and moved by
        -- HOLD_DROP_METERS down / HOLD_BACK_METERS towards the camera (gun axes).
        OIL_METER = {
            AWAKE_MS = 30000,
            LOW_LITERS = 20,
            TRIGGER_DEGREES = 12,
            TRIGGER_MS = 120,
            HOLD_PITCH_DEGREES = -28,
            HOLD_YAW_DEGREES = 0,
            HOLD_ROLL_DEGREES = 0,
            HOLD_DROP_METERS = 0.07,
            HOLD_BACK_METERS = 0
        },
        OIL_GUN_HOSE = {
            ENABLED = true, -- delivery hose of the oil dispenser (pump outlet -> gun), like the drain cart and compressor
            -- The dispenser has no stowed hose mesh: while the gun sits in its boot the
            -- same hose links the pump outlet to the gun. false = hose only while held.
            SHOW_DOCKED = true,
            DIAMETER_SCALE = 1.0,
            COLOR = { 1, 1, 1 } -- vanilla atlas already contains black rubber
        }
    },

-- ==========================================================
--                          CABLES
-- ==========================================================

    -- Visual cables and hoses bent by the vehicle shader (scripts/items/ADS_Cables.lua).
    CABLES = {
        FILENAME = "objects/cables/cables.i3d",
        MESH_FILES = { hose = "$data/shared/connectionHoses/hoses.i3d" },
        MESH_NODES = { rope = "cableStraight", coil = "cableCoil", hose = "_20mm_1m" },
        -- Half thickness of each mesh at diameterScale 1 (m), for floor contact.
        MESH_RADIUS = { rope = 0.005, coil = 0.027, hose = 0.010 },
        DEFAULT_LENGTH = 3.0,
        DEFAULT_COLOR = { 0.05, 0.05, 0.05 },
        -- Rope: one mesh per segment; shorter segments bend more smoothly.
        SEGMENT_LENGTH = 0.3,
        GRAVITY = 9.81,
        DAMPING = 0.98,
        ITERATIONS = 12,
        MAX_STEP = 0.033,               -- s, longest simulated step per frame
        FLOOR_PROBE_INTERVAL = 200,     -- ms between floor raycasts of a cable
        FLOOR_PROBE_UP = 0.15,          -- m above a point where the floor ray starts
        FLOOR_PROBE_DOWN = 3.0,
        FLOOR_FRICTION = 0.5,           -- share of horizontal speed lost per frame on the floor
        AXIS_TILT = 0.004,              -- keeps the curve tangent off the mesh axis (shader singularity)
        -- Charger leads: only draw enough cable to sag to the floor. The
        -- curve has no spring/Verlet state, so taking or connecting the clamps
        -- cannot inject velocity into a pile of excess cable.
        ADAPTIVE_ROPE = {
            BEND_LENGTH = 0.06,
            FLOOR_CLEARANCE = 0.015,
            FLOOR_RESPONSE_MS = 180,
            FALLBACK_DROP = 0.8
        },
        -- Coil: sag of a pulled coil as a share of the distance between the ends.
        COIL_TAUT_SAG = 0.055,
        COIL_REST_LENGTH = 1.05, -- m of relaxed spring axis before extension
        -- Automatic take-up: straight strain reliefs at the fittings, smooth
        -- bends and a shallow hanging arc instead of excess rope on the ground.
        RETRACTABLE_HOSE = {
            LEAD_LENGTH = 0.12,
            BEND_LENGTH = 0.25,
            TURN_CLEARANCE = 0.18,
            SAG_RATIO = 0.06,
            MAX_SAG = 0.18,
            FLOOR_CLEARANCE = 0.12,
            SAG_RESPONSE_MS = 150
        }
    },

-- ==========================================================
--                   USED EQUIPMENT YARDS
-- ==========================================================

    UEY_PRICING = {
        DEAL_CHANCE = 0.04,
        DEAL_MIN_PRICE_RATIO = 0.80,
        DEAL_MAX_PRICE_RATIO = 0.95,
        DEAL_MAX_BARTER_DISCOUNT = 0.03,
        OVERPRICED_CHANCE = 0.02,
        OVERPRICED_MIN_PRICE_RATIO = 1.05,
        OVERPRICED_MAX_PRICE_RATIO = 1.20,
        OVERPRICED_MAX_BARTER_DISCOUNT = 0.05
    },

-- ==========================================================
--                       USED FLUIDS
-- ==========================================================

    -- Drained fluids go into waste drums (scripts/items/ADS_UsedFluids.lua).
    -- Distances are metres from the outline of the drained vehicle.
    USED_FLUIDS = {
        -- Automatic collection when draining through the menu or servicing.
        ENABLED = true,
        -- Legacy save/network field: manual mode hides the inspection shortcuts
        -- and keeps purchased waste drums at handover.
        MANUAL_DRAIN_ENABLED = true,
        -- Maximum hand-carried mass of waste and consumable pallets, including cargo.
        MAX_CARRY_MASS_KG = 100,
        -- A pallet of the vehicle's farm this close takes the fluid first
        -- (the fullest one first).
        SEARCH_DISTANCE = 6.0,
        -- A new pallet is placed on the nearest free spot this close; with no
        -- free spot the drain dialog asks first; draining anyway loses it.
        SPAWN_DISTANCE = 5.0,
        -- Gap between the candidate spawn rings around the vehicle.
        SPAWN_STEP = 1.0,
        -- Must match the capacity of objects/oilBarrel/usedOil.xml and
        -- usedCoolant.xml
        -- (2 drums x 200 l); used for pallets still loading.
        PALLET_CAPACITY_LITERS = 400,
        -- Half footprint of the pallet checked for obstacles (x, y, z; y unused).
        PALLET_HALF_EXTENTS = {0.7, 0.5, 0.5},
        -- Disposal prices in money per litre: positive is paid to the farm
        -- (used oil is re-refined), negative is charged (used fluids disposal).
        PRICES = {
            -- Drums delivered into the trigger of a dealer workshop.
            DELIVERY = {oil = 0.10, coolant = -0.30},
            -- Collection uses dealer prices with lower income and higher
            -- expenses by this fraction, for parts and fluids alike.
            -- There is no separate call-out fee.
            PICKUP_PRICE_PENALTY = 0.5,
            -- The own workshop storekeeper (levels 1..3) disposes of the fluid
            -- drained by the workshop's own service, without drums.
            STOREKEEPER = {
                oil = {0.10, 0.14, 0.18},
                coolant = {-0.30, -0.15, 0.0}
            }
        },
        -- A pallet counts as delivered when the dealer trigger reports it or
        -- it stands this close (metres) to the trigger node.
        DEALER_ZONE_RADIUS = 12.0,
        -- Outside dealer zones, collect eligible parts and waste drums this
        -- close to the item where the handover dialog was opened (metres).
        PICKUP_RADIUS = 12.0
    },

-- ==========================================================
--                       ELECTRICAL
-- ==========================================================

    ELECTRICAL = {
        MAX_EXTERNAL_LOAD_A = 1000, -- Combined add-on demand per vehicle, leaving room for native loads.
        -- Reference battery (grade M). Crank current, internal resistance and
        -- thermal capacity below are given for it and scale with the capacity
        -- of the installed grade, so every grade sags, drains and heats the
        -- same relative amount per start.
        BATTERY_NOMINAL_CAPACITY = 150,
        BATTERY_GRADE_CAPACITY_AH = {
            S = 110,
            M = 150,
            L = 225
        },
        DISPLAY_VOLTAGE_MULTIPLIER_BY_GRADE = {
            L = 2
        },
        BATTERY_USABLE_CAPACITY_FACTOR = 0.3,
        AMBIENT_DEFAULT_C = 15,
        BATTERY_THERMAL_TAU_S = 600,
        BATTERY_THERMAL_CAPACITY_J_PER_K = 20000, -- Joule heating at nominal Ah, scaled by battery size.
        ENGINE_BAY_COUPLING = 0.30,
        RINT_REF_OHM = 0.005,
        BATTERY_HEALTH_RINT_MAX_MULT = 3.0,
        OCV_EMPTY_V = 11.7,
        OCV_FULL_V = 12.7,
        BATTERY_CRANK_CURRENT_A = 250,
        BATTERY_SUPPORT_FADE_SOC = 0.05, -- Near empty, available current falls with the square root of charge.
        -- Available current at equal voltage drop during a starter pulse.
        -- Pairs are SOC and fraction of full cranking conductance. These
        -- affect the starting prediction only, never the Ah or bus balance.
        CRANK_SUPPORT = {
            {0, 0}, {0.03, 0.335}, {0.05, 0.425}, {0.10, 0.495},
            {0.15, 0.57}, {0.20, 0.67}, {0.30, 0.86}, {0.50, 1}
        },
        -- Approximate starter back EMF at the nominal compression load.
        -- Voltages use the internal 12 V scale also on 24 V machines.
        CRANK_SPEED = {RATED_RPM = 225, RATED_V = 10.95, LOSS_V = 4.9},
        JUMPER_CABLE_RESISTANCE_OHM = 0.010,
        BATTERY_CHARGE_RISE_PER_20A_V = 0.18,
        BATTERY_CHARGE_RISE_MAX_V = 1.6,
        BATTERY_CHARGE_TARGET_MAX_V = 14.4,
        BATTERY_CHARGE_IR_SCALE = 0.0,
        BATTERY_TERMINAL_MIN_V = 8.5,
        BATTERY_TERMINAL_MAX_V = 14.8,
        CHARGE_ACCEPT_TEMP_MIN_C = -15,
        CHARGE_ACCEPT_TEMP_MAX_C = 25,
        CHARGE_ACCEPT_DEEP_SOC = 0.20,
        CHARGE_ACCEPT_NORMAL_SOC = 0.40,
        CHARGE_TAPER_SOC_START = 0.80,
        CHARGE_TAPER_SOC_END = 0.98,
        CHARGE_ACCEPT_DEEP_K = 1.0,
        CHARGE_ACCEPT_NORMAL_K = 0.25,
        CHARGE_ACCEPT_FLOAT_K = 0.05,
        BATTERY_HEALTH_ACCEPTANCE_MIN = 0.35,
        EXTERNAL_POWER_MAX_CABLE_CURRENT_A = 400,
        -- The mobile charger is a 12 V external source. It can support the
        -- starter, but it must never behave as the vehicle alternator.
        MOBILE_CHARGER_SOURCE_VOLTAGE_V = 12.6,
        MOBILE_CHARGER_MAX_OUTPUT_A = 60,
        MOBILE_CHARGER_CRANK_CURRENT_A = 350,
        MOBILE_CHARGER_CHARGE_CURRENT_A = 40,
        -- BS 140 has no reserve battery. The starter rating is only available while cranking.
        BS140_CHARGE_CURRENT_A = 20,
        BS140_CRANK_CURRENT_A = 120,
        -- Off bypasses mains requirements and freezes the MC-60 and optional FD-200 and OD-65 batteries.
        EQUIPMENT_NEEDS_POWER = true,
        -- Compact OD-65 AGM kit. At 15 A and 15 L/min the usable 9.6 Ah
        -- pumps 576 L. The accelerated transfer animation does not alter range.
        DRAIN_CART_BATTERY = {
            CAPACITY_AH = 12,
            VOLTAGE_V = 12,
            RESERVE_SOC = 0.20,
            RESTART_PERCENT = 2,
            FULL_RELEASE_PERCENT = 99,
            LOW_PERCENT = 25,
            MEDIUM_PERCENT = 60,
            CHARGE_HOURS = 4,
            CHARGE_EFFICIENCY = 0.80,
            NOMINAL_LPM = 15,
            INPUT_W = 180
        },
        -- FD-200 DC, based on the Viscotroll 120/1 (6 l/min, 12 V, 30 A maximum).
        -- Usable window includes the under-load cutoff. The charger figures are
        -- cycle averages including absorption and losses from the socket to storage.
        DISPENSER_BATTERY = {
            CAPACITY_AH = 44,
            VOLTAGE_V = 12,
            RESERVE_SOC = 0.20,
            RESTART_PERCENT = 2, -- usable capacity needed only after reaching reserve
            FULL_RELEASE_PERCENT = 99, -- steady FULL lamp during brief top-ups
            LOW_PERCENT = 25, -- LED thresholds within the usable window
            MEDIUM_PERCENT = 60,
            CHARGE_HOURS = 15,
            CHARGE_EFFICIENCY = 0.80,
            NOMINAL_LPM = 4.8, -- 125% preset reaches 6 l/min
            MAX_CURRENT_A = 30,
            MOTOR_EFFICIENCY = 0.75,
            -- Gameplay approximation: throttling reduces motor input less than
            -- delivery. This is not a measured bypass-valve current curve.
            FIXED_INPUT_W = 60, -- estimated running losses even at restricted flow
            -- Estimated nominal shaft demand including gear train and viscous drag.
            SHAFT_W = {
                gearOil = 198,
                motorOil = 180,
                transmissionHydraulicOil = 162,
                hydraulicOil = 144,
                coolant = 117
            }
        },
        -- Built-in 12 V battery (Ah, about 30 kg of AGM cells at 100 Ah).
        -- In an outlet the output runs off the mains and
        -- this current recharges the battery in mission time (empty to full in
        -- 100 / 30 = 3.3 h). Reference: portable 12 V jump and charge carts.
        MOBILE_CHARGER_BATTERY_AH = 100,
        MOBILE_CHARGER_MAINS_CURRENT_A = 30,
        MOBILE_CHARGER_MAINS_EFFICIENCY = 0.80,
        -- The charger display shows FULL from this state of charge.
        MOBILE_CHARGER_FULL_SOC = 0.99,
        -- Maximum SOC gain per integration step, independent of time scale.
        MOBILE_CHARGER_MAX_SOC_STEP = 0.001,
        -- Real-time interval of charging a loose battery part from the mobile charger (ms).
        LOOSE_BATTERY_CHARGE_INTERVAL_MS = 1000,
        -- Reference alternator output for the reference battery capacity. The
        -- electrical owner scales it by battery size and rounds the result.
        ALT_MAX_OUTPUT = 100,
        ALT_OUTPUT_ROUNDING_STEP_A = 5,
        ALT_IDLE_FACTOR = 0.30,
        ALT_RPM_CURVE = {
            {0.00, 0.30},
            {0.25, 0.55},
            {0.50, 0.80},
            {0.75, 0.95},
            {1.00, 1.00}
        },
        ALTERNATOR_REGULATED_VOLTAGE = 14.1,
        ALTERNATOR_MIN_REGULATED_VOLTAGE = 13.6,
        SYSTEM_VOLTAGE_TAU_MS = 250,
        BATTERY_VOLTAGE_TAU_MS = 300,
        ALT_DEFICIT_SAG_PER_AMP = 0.045,
        ALT_HEALTH_REGULATION_THRESHOLD = 0.15,
        ALT_LOW_HEALTH_DEFICIT_MULT = 1.8,
        ALT_BATTERY_SUPPORT_GAIN = 0.45,
        ALT_SURPLUS_CHARGE_HEADROOM_V = 0.3,
        MAX_SYSTEM_VOLTAGE = 14.4,
        MIN_SYSTEM_VOLTAGE = 9.0,
        -- Ordinary consumer currents for the reference 150 Ah vehicle.
        -- The 18 A reference includes the fitted ECU, instruments and terminal.
        -- The remaining 13.3 A includes the running vehicle's standby circuits.
        RUNNING_BASE_CURRENT_A = 13.3,
        ECU_CURRENT_A = 2,
        INSTRUMENT_CURRENT_A = 1.2,
        TERMINAL_CURRENT_A = 1.5,
        -- These switched circuits use the replicated bus (12 V equivalent).
        INSTRUMENT_POWER = {failV = 9, recoverV = 11},
        TERMINAL_POWER = {failV = 10, recoverV = 11.5},
        LIGHTS_CURRENT_PER_LEVEL_A = 20 / 3, -- per independently switched group
        BEACON_CURRENT_A = 3,
        TURN_SIDE_CURRENT_A = 3.5,
        TURN_DUTY = 0.5, -- average over the native flashing cycle
        BRAKE_LIGHT_CURRENT_A = 3.5,
        REVERSE_LIGHT_CURRENT_A = 3,
        REVERSE_ALARM_CURRENT_A = 0.5,
        DAYTIME_LIGHT_CURRENT_A = 1,
        WIPER_MIN_SPEED_FACTOR = 0.5,
        INTERIOR_LIGHT_CURRENT_A = 0.5,
        HORN_CURRENT_A = 7,
        WIPERS_CURRENT_A = 4,
        DEAD_CHARGE_THRESHOLD = 0.001,
        CAB_FAN_CURRENT_A = 12,
        WINTER_HEATER_CURRENT_A = 20,
        PULSE_BASE_CURRENT_A = 2,
        PULSE_PEAK_CURRENT_A = 20,
        IDLE_CURRENT_A = 0.3, -- ignition-on base load with the engine stopped
        STORAGE_DISCHARGE_FACTOR = 1,
        STORAGE_BASE_MA = 5,
        STORAGE_ECU_MA = 10,
        STORAGE_TERMINAL_MA = 10,
        STORAGE_HOURS_PER_MONTH = 720,
        STORAGE_WEAR_MULTIPLIER = 2.5,
        LOOSE_BATTERY_STORAGE_UPDATE_INTERVAL_MS = 5000,
        STORAGE_WEATHER_INTERVAL_MS = 250,
        -- Monthly self-discharge fraction by ambient air temperature in Celsius.
        STORAGE_SELF_DISCHARGE = {
            {-20, 0.005}, {-10, 0.01}, {0, 0.015}, {10, 0.02}, {20, 0.03}, {30, 0.05}, {40, 0.08}
        },
        -- Let the bus recover after starting before judging running consumers.
        START_GATE_MS = 5000,
        -- Voltages use the internal 12 V reference, including 24 V vehicles.
        -- degradeV starts the penalty, failV gives full severity, recoverV
        -- clears it with hysteresis. Circuit resistance scales with battery size.
        -- load selects an existing current budget; shared base/pulse circuits
        -- observe that budget without adding the same current a second time.
        CONSUMERS = {
            LIGHTS = {
                load = "lights", circuitOhm = 0.01,
                degradeV = 11.5, failV = 9.0, recoverV = 12.0
            },
            CAB = {
                load = "cab", circuitOhm = 0.015,
                degradeV = 11.5, failV = 9.5, recoverV = 12.0
            },
            ECU = {
                load = "base", circuitOhm = 0.01,
                degradeV = 11.0, failV = 8.5, recoverV = 11.5
            },
            FUEL_SOLENOID = {
                load = "base", circuitOhm = 0.01,
                degradeV = 8.0, failV = 5.0, recoverV = 9.0
            },
            TCU = {
                load = "base", circuitOhm = 0.01,
                degradeV = 11.5, failV = 9.0, recoverV = 12.0
            },
            VALVES = {
                load = "pulse", circuitOhm = 0.02,
                degradeV = 10.5, failV = 7.0, recoverV = 11.0
            },
            -- Judged on the voltage under the crank load, not the resting bus:
            -- 10-11 V is a healthy crank and 9.6 V the classic load-test limit,
            -- so a sound battery clears the state and a worn one starts slowly.
            STARTER = {
                load = "starter", circuitOhm = 0.002, prospective = "crank",
                degradeV = 9.6, failV = 7.5, recoverV = 10.0
            }
        }
    },

-- ==========================================================
--                    GRID ELECTRICITY
-- ==========================================================

    WASTE_OIL_GENERATOR = {
        CAPACITY_L = 400, LOW_L = 20, MAX_KW = 8, PUMP_KW = 0.55,
        IDLE_LPH = 0.4, KNEE_KW = 2, KNEE_LPH = 1.8, FULL_LPH = 3.6,
        REFILL_REACH = 2.2, REFILL_AIM_RADIUS = 0.16,
        HATCH_MS = 450, VISUAL_DISTANCE_M = 45,
        DELIVERY = { REACH_M = 3.0, PLACEMENT_REACH_M = 4.0, PACKAGE_RADIUS_M = 2.7,
            MAX_FLOOR_DELTA_M = 0.10, PREVIEW_INTERVAL_MS = 100 }
    },

    ELECTRICITY = {
        DISPLAY_UPDATE_MS = 1000,
        METER = { DISPLAY_DISTANCE_M = 8, LATCH_MS = 160, DOOR_MS = 450, BUTTON_MS = 170 },
        ENABLED = true,
        DUAL_RATE = true,
        -- Game currency per kWh, using the in-game time of consumption.
        DAY_PRICE = 0.20,
        NIGHT_PRICE = 0.10,
        DAY_START_HOUR = 7,
        NIGHT_START_HOUR = 21,
        PRICE_TUNING = { min = 0, max = 2, step = 0.01 }
    },

-- ==========================================================
--                         TUTORIAL
-- ==========================================================

    -- Wear presets change only lifespan and consumables. The separate
    -- frequency selector uses the normal component stress multiplier.
    WELCOME = {
        RUNTIME_GRACE_MINUTES = 5, -- cumulative real engine or implement use since the first handover
        ADMIN_CHECK_INTERVAL = 1000, -- ms, only while a dedicated server awaits confirmation
        DEFAULT_PRESET_INDEX = 2, -- Standard for the first-run draft, independent of other saves.
        PRESETS = {
            { vehicleLifespan = 200, consumablesWearMultiplier = 0.5 },
            { vehicleLifespan = 100, consumablesWearMultiplier = 1.0 },
            { vehicleLifespan = 50,  consumablesWearMultiplier = 2.0 }
        },
        STRESS_MULTIPLIERS = {0.1, 0.5, 1.0, 2.0}
    },

    TUTORIAL = {
        MODE = true,
        INITIAL_MESSAGE_DELAY = 30000,
        UPDATE_DELAY = 1000,
        BY_THE_WAY_INTERVAL = 15 * 60 * 1000,
        MESSAGES = {
            WELCOME = false,
            RAD_OR_INTAKE_CLOGGED = false,
            NEEDS_LUBRICATION = false,
            NEEDS_REPAIR = false,
            MAINTENANCE_VIOLATION = false,
            LEASED_VEHICLE = false,
            IDLE_AND_DOWNTIME = false,
            SERVICE_INTERVAL = false,
            SELF_SERVICE = false,
            SERVICE_POINT_EDITOR = false,
            CONSUMABLES_WEAR = false,
            GREASE_SELECTION = false,
            PART_TIERS = false,
            CONSUMABLE_TIERS = false,
            RELIABILITY_AND_MAINTAINABILITY = false,
            WARRANTY = false,
            HOT_WEATHER = false,
            WET_WEATHER = false,
            MOTOR_OIL_LEVEL = false,
            MOTOR_OIL_QUALITY = false,
            TRANSMISSION_HYDRAULIC_OIL_LEVEL = false,
            TRANSMISSION_HYDRAULIC_OIL_QUALITY = false,
            HYDRAULIC_OIL_LEVEL = false,
            HYDRAULIC_OIL_QUALITY = false,
            SEPARATE_HYDRAULIC_OIL = false,
            COLD_HYDRAULIC_OIL = false,
            HYDRAULIC_OIL_OVERHEAT = false,
            COOLANT_LEVEL = false,
            COOLANT_QUALITY = false,
            LOW_FUEL = false,
            FUEL_FILTER_RESTRICTION = false,
            IDLE_DEPOSIT = false,
            SERVICE_POINTS_HIDDEN = false,
            THROTTLE_CONTROL = false,
            ENGINE_OVERHEAT = false,
            CVT_OVERHEAT = false,
            HEAVY_TRAILER = false,
            CHASSIS_VIBRATION = false,
            STEERING = false,
            CRANKING = false,
            BATTERY_LOW = false,
            ALTERNATOR_LOAD = false,
            HARD_START = false,
            CRITICAL_FAILURE = false,
            HEAVY_LIFT = false,
            COLD_ENGINE = false,
            PTO_SHARP_ANGLE = false,
            PTO_LOAD = false,
            PTO_ENGAGEMENT_SHOCK = false,
            WHEEL_SLIP = false,
            ENGINE_OVERLOAD = false,
            LUGGING = false,
            IMPLEMENT_TURN_IN_SOIL = false,
            IMPLEMENT_ENTRY_SHOCK = false,
            IMPLEMENT_HARD_SURFACE_DRAG = false,
            IMPLEMENT_STONE_IMPACT = false,
            IMPLEMENT_WORK_OVERSPEED = false,
            IMPLEMENT_WET_SOIL = false,
            IMPLEMENT_FROZEN_SOIL = false,
            IMPLEMENT_VIBRATION = false,
            IMPLEMENT_TRANSPORT_SPEED = false,
            IMPLEMENT_NEEDS_LUBRICATION = false,
            IMPLEMENT_LOOSE_FASTENERS = false,
            SEEDER_COMPONENTS = false,
            HEADER_COMPONENTS = false,
            MOWER_COMPONENTS = false,
            COLD_START = false,
            EQUIPMENT_POWER = false,
            WASTE_OIL_GENERATOR = false,
            DISPENSER_BATTERY = false,
            DRAIN_CART_BATTERY = false,
            EQUIPMENT_MOUNTING = false,
            DRUMS_AND_CANISTERS = false,
            TOOL_STORAGE = false,
            MOBILE_WORKSHOP = false
        }
    },

-- ==========================================================
--                     INVENTORY MENU
-- ==========================================================

    INVENTORY_MENU = {
        -- Minimum share of purchase price paid when selling tools/equipment remotely from the menu.
        TOOL_SELL_MIN_RATIO = 0.50,
        -- Discount factor applied to current vehicle:getSellPrice() when selling tools/equipment remotely.
        TOOL_SELL_DISCOUNT_FACTOR = 0.70
    }
}

-- The working-unit lamp follows the fitted processor. Delivery, module
-- handling and unloading faults have separate symptoms. Cotton pickers
-- can develop either of two failures in the same picking unit.
ADS_Config.HARVEST_PROCESSING_FAULTS = {
    threshingSeparation = {"HARVEST_PROCESSING_SYSTEM_WEAR"},
    forageChopping = {"FORAGE_CHOPPING_UNIT_FAILURE"},
    rootCropCleaning = {"ROOT_CROP_CLEANING_UNIT_FAILURE"},
    vegetableHarvesting = {"VEGETABLE_HARVESTING_UNIT_FAILURE"},
    sugarcaneChopping = {"SUGARCANE_CHOPPING_UNIT_FAILURE"},
    vineShaking = {"VINE_SHAKING_UNIT_FAILURE"},
    cottonPicking = {"COTTON_PICKING_UNIT_FAILURE", "COTTON_PICKING_INTERNAL_FAILURE"}
}
ADS_Config.HARVEST_PROCESSING_BY_FAULT = {}
for processing, ids in pairs(ADS_Config.HARVEST_PROCESSING_FAULTS) do
    for _, id in ipairs(ids) do ADS_Config.HARVEST_PROCESSING_BY_FAULT[id] = processing end
end

-- Reverse actions share the original card, but retain distinct target ids
-- in pending orders and history even after the vehicle's equipment changes.
ADS_Config.MAINTENANCE.UPGRADE_ACTIONS = {}
for _, work in ipairs(ADS_Config.MAINTENANCE.ADDITIONAL_WORKS) do
    for _, operation in ipairs({"remove", "disable", "enable"}) do
        local action = work[operation]
        if action ~= nil then
            action.baseId, action.operation = work.id, operation
            action.icon, action.section, action.exclusiveGroup = work.icon, work.section, work.exclusiveGroup
            action.nameKey = "ads_ws_additional_" .. action.text .. "_name"
            action.descriptionKey = "ads_ws_additional_" .. action.text .. "_description"
            ADS_Config.MAINTENANCE.UPGRADE_ACTIONS[action.id] = action
        end
    end
end

-- Keep legacy maintenance pricing and component replacement quotes on the
-- same balance values. The numeric order is part of the existing public API.
do
    local prices = ADS_Config.MAINTENANCE.PARTS_PRICE_MULTIPLIERS
    for index, tierKey in ipairs({"OEM", "USED", "AFTERMARKET", "PREMIUM"}) do
        local multiplier = ADS_Config.COMPONENTS.PART_TIERS[tierKey].PRICE_MULTIPLIER
        prices[index] = multiplier
        prices[tierKey] = multiplier
    end
end

-- The own mobile workshop carries the same van as the hired mobile
-- workshop: its tools and its maintainability limits for fluid work.
do
    local types = ADS_Config.MAINTENANCE.WORKSHOP.TYPES
    types.OWN_MOBILE.kit = types.MOBILE.kit
    types.OWN_MOBILE.serviceLimits = types.MOBILE.serviceLimits
end

-- ==========================================================
--                     RUNTIME STATE
-- ==========================================================

function ADS_Config.resetTutorialMessages()
    for messageId, _ in pairs(ADS_Config.TUTORIAL.MESSAGES) do
        if messageId ~= "WELCOME" then
            ADS_Config.TUTORIAL.MESSAGES[messageId] = false
        end
    end
    ADS_Config.saveTutorialSettings()
end

ADS_Config.savegameFile = "advancedDamageSystem.xml"
ADS_Config.sharedSettingsDirectory = "modSettings/FS25_AdvancedDamageSystem/"

-- Personal presentation preferences live in the player's own profile
-- (hudSettings.xml next to the shared settings).
-- Indices are stored in the local HUD profile.
ADS_Config.HUD_UNIT_SYSTEMS = {"ads_units_metric", "ads_units_us", "ads_units_imperial"}
ADS_Config.HUD_FUEL_MODES = {"l/h", "km/l"}

-- Invert the opacity of the stock 58% fill plus whole and partial passes.
function ADS_Config.getHudOpacityBoost(opacity)
    -- Keep the original finite XML value for the solid (100%) menu step.
    local transparency = 1 - math.min(opacity, 0.99)
    local base = 1 - 0.58
    local passes = math.max(math.floor(math.log(transparency) / math.log(base)) - 1, 0)
    local fraction = (1 - transparency / base ^ (1 + passes)) / 0.58
    return passes + math.min(math.max(fraction, 0), 1)
end

local DEFAULT_HUD_OPACITY_BOOST = ADS_Config.getHudOpacityBoost(0.90)

ADS_Config.HUD = {
    DASHBOARD = 1, -- Automatic by model year. Manual choices are local to the player.
    BRANDED_DASHBOARDS = true,
    CUSTOM_SPEED_METER = true,
    SPEED_METER_STYLE = 1,
    SHOW_ODOMETER = true,
    ROTATE_DASHBOARD_ARCS = true, -- Visual trial. Set false before loading to restore the original 2011+ arcs.
    CLASSIC_LAST_YEAR = 2010,
    MATRIX_FIRST_YEAR = 2011,
    MATRIX_LAST_YEAR = 2015,
    DIGITAL_LAST_YEAR = 2020,
    COLOR_LCD_FIRST_YEAR = 2006,
    INVERSE_LCD_FIRST_YEAR = 2000,
    NUMERIC_LCD_FIRST_YEAR = 1995,
    LCD_FIRST_YEAR = 1990,
    TRANSMISSION_GAUGE_FIRST_YEAR = 1980,
    SEGMENT_DISPLAY_FIRST_YEAR = 1985,
    SEGMENT_CHECK_MS = 850,
    SECTOR_GAUGE_FIRST_YEAR = 1960,
    SPRAY_GAUGE_FIRST_YEAR = 1950,
    ANALOG_LAMP_FIRST_YEAR = 1971,
    -- Warning only. The engine's air restriction effects have their own onset.
    AIR_RESTRICTION_LAMP_MIN_CLOGGING = 0.55,
    AIR_RESTRICTION_LAMP_LOAD_RANGE = 0.40,
    ANALOG_NEEDLE_TAU_MS = 180,
    -- Local HUD presentation only. Zero intensity disables the starter animation.
    STARTER_HUD = {
        INTENSITY = 1, RECOVERY_MS = 260, TACH_TAU_MS = 48, VOLT_TAU_MS = 65,
        RPM = 225, PULSE_RPM = 38, PULSE_V = 0.32, GAUGE_DIP = 0.055,
        NORMAL_DIM = 0.21, WEAK_DIM = 0.72, PULSE_DIM = 0.045, EXTRA_LAMP_DIP = 0.16,
        SEGMENT_GAIN = 0.78, LCD_GAIN = 0.5, TFT_GAIN = 0.25, MODERN_GAIN = 0.12
    },
    SPRAY_LINE_NOMINAL_BAR = 3, -- Regulated pressure at the nozzles while applying liquid.
    SPRAY_FLOW_SCALE_LPM = 600, -- Full scale of the LCD strip and flow ring. The digits can read higher.
    SPRAY_LINE_ACTIVE_MS = 100, -- Native Sprayer window between work-area samples.
    OIL_CRITICAL_BLINK_MS = 600,
    THRESHING_BLINK_MS = 500,
    HOUR_DRUM_CARRY_FRACTION = 0.2, -- Higher drums engage over the last fifth of the 9-to-0 step.
    CRUISE_DRUM_ROLL_MS = 180,
    -- Shared extra background passes for the instruments, speedometer and
    -- lights. Whole steps repeat the layers, and the fraction adds a partial pass.
    BACKGROUND_OPACITY_BOOST = DEFAULT_HUD_OPACITY_BOOST,
    NOTIFICATION_FADE_IN_MS = 180,
    NOTIFICATION_FADE_OUT_MS = 140,
    NOTIFICATION_RETURN_MS = 180,
    WARNING_DEFAULT_MS = 2500, -- Centre warnings without a duration from their source.
    SIDE_NOTICE_MS = 5000, -- Starts when a slot opens, including the entrance and exit.
    GUN_SUPPLY_LOW_FRACTION = 0.10, -- Amber reserve on dispensing tools only.
    THROTTLE_LOW_PERCENT = 20,
    THROTTLE_HIGHLIGHT_MS = 2000,
    THROTTLE_WARNING_DURATION_MS = 4000,
    THROTTLE_WARNING_COOLDOWN_MS = 10000,
    UNIT_SYSTEM = 1,
    FUEL_MODE = 1,
    -- Light symbol band (turn signals, beams, work lights, beacon) left of the
    -- instrument arc.
    SHOW_LIGHT_SYMBOLS = true,
    LIGHT_SYMBOL_STYLE = 1,
    -- Legacy profile field retained for compatibility. The inline dashboard
    -- always keeps the icon beside its reading; this preference is unused.
    READINGS_REPLACE_UNLIT_LAMPS = false,
    -- Service-point markers on vehicles (Shift+R): enabled initially; keep this player's last choice across sessions.
    SHOW_SERVICE_POINTS = true,
    SOFT_FOCUS_CONE = true, -- Fold idle world interaction markers outside the focus cone into dots.
    -- Driver warnings are personal. Farm fault notices keep the shared switch.
    OPERATION_WARNINGS = true,
    FAULT_WARNINGS = true,
    RESTRICTION_WARNINGS = true,
    -- The vehicle setup window explained once that it is a correction, not a game mechanic.
    VEHICLE_SETUP_WARNING_SEEN = false,
    -- Fleet Management without the machine card and the work plan: the table takes their place.
    HIDE_FLEET_DETAILS = false,
    -- The same for the inventory: without the item card and the summary.
    HIDE_INVENTORY_DETAILS = false
}
-- Keep indices stable in the local profile. A representative model year
-- drives only the presentation, including its matching warning sounds.
ADS_Config.HUD_DASHBOARDS = {
    {id = "auto"},
    {id = "ivory", year = ADS_Config.HUD.SECTOR_GAUGE_FIRST_YEAR - 1},
    {id = "sector", year = ADS_Config.HUD.SECTOR_GAUGE_FIRST_YEAR},
    {id = "lamps", year = ADS_Config.HUD.ANALOG_LAMP_FIRST_YEAR},
    {id = "four", year = ADS_Config.HUD.TRANSMISSION_GAUGE_FIRST_YEAR},
    {id = "bars", year = ADS_Config.HUD.SEGMENT_DISPLAY_FIRST_YEAR},
    {id = "lcd", year = ADS_Config.HUD.LCD_FIRST_YEAR},
    {id = "numeric", year = ADS_Config.HUD.NUMERIC_LCD_FIRST_YEAR},
    {id = "amber", year = ADS_Config.HUD.INVERSE_LCD_FIRST_YEAR},
    {id = "color", year = ADS_Config.HUD.COLOR_LCD_FIRST_YEAR},
    {id = "matrix", year = ADS_Config.HUD.MATRIX_FIRST_YEAR},
    {id = "framed", year = ADS_Config.HUD.MATRIX_LAST_YEAR + 1},
    {id = "modern", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1},
    {id = "johnDeere", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "JOHNDEERE"},
    {id = "fendt", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "FENDT"},
    {id = "claas", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "CLAAS"},
    {id = "caseIH", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "CASEIH"},
    {id = "newHolland", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "NEWHOLLAND"},
    {id = "masseyFerguson", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "MASSEYFERGUSON"},
    {id = "valtra", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "VALTRA"},
    {id = "deutzFahr", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "DEUTZFAHR"},
    {id = "kubota", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "KUBOTA"},
    {id = "jcb", year = ADS_Config.HUD.DIGITAL_LAST_YEAR + 1, brand = "JCB"}
}

-- Model profiles store stable names. "hud" leaves selection to each local
-- player, while "auto" explicitly follows this model's production year.
ADS_Config.MODEL_DASHBOARDS = {"hud"}
ADS_Config.DASHBOARD_INDEX = {}
local hudBrands = {}
for index, panel in ipairs(ADS_Config.HUD_DASHBOARDS) do
    ADS_Config.MODEL_DASHBOARDS[index + 1] = panel.id
    ADS_Config.DASHBOARD_INDEX[panel.id] = index
    panel.label = "ads_dash_" .. panel.id
    if panel.brand ~= nil then
        hudBrands[panel.brand] = true
    end
    if index == 1 or panel.brand ~= nil then
        panel.suffix = ""
    elseif index == 2 then
        panel.suffix = " <=" .. panel.year
    elseif panel.id == "modern" then
        panel.suffix = " " .. panel.year .. "+"
    else
        local last = ADS_Config.HUD_DASHBOARDS[index + 1].year - 1
        panel.suffix = string.format(" %02d–%02d", panel.year % 100, last % 100)
    end
end

-- Keep the existing enable flags for old profiles. Each style list begins
-- with automatic selection. The 1971-84 light plates share one saved choice.
ADS_Config.HUD_LIGHT_STYLES = {}
ADS_Config.MODEL_SPEED_METERS = {"hud", "vanilla"}
ADS_Config.MODEL_LIGHT_SYMBOLS = {"hud", "off"}
for index, panel in ipairs(ADS_Config.HUD_DASHBOARDS) do
    table.insert(ADS_Config.MODEL_SPEED_METERS, panel.id)
    if panel.id ~= "four" then
        table.insert(ADS_Config.HUD_LIGHT_STYLES, index)
        table.insert(ADS_Config.MODEL_LIGHT_SYMBOLS, panel.id)
    end
end

-- Vehicle Setup prepends inheritance to the same choices as the local HUD.
-- Both menus use the same style identifiers, labels and period boundaries.
function ADS_Config.getHudStyleLabel(path, id)
    if id == "hud" then return "ads_vs_dashboard_hud", "" end
    if id == "vanilla" then return "ads_hudSpeedMeter_vanilla", "" end
    if id == "off" then return "ads_hudShowLightSymbols_off", "" end
    local panel = ADS_Config.HUD_DASHBOARDS[ADS_Config.DASHBOARD_INDEX[id]]
    if id == "auto" or panel.brand ~= nil or path == "dashboard" then return panel.label, panel.suffix end
    if path == "speedMeter" then return "ads_hudSpeedStyle_" .. id, panel.suffix end
    local suffix = id == "lamps" and " 71–84" or panel.suffix
    return "ads_hudLightStyle_" .. (id == "bars" and "rocker" or id), suffix
end

ADS_Config.HUD_DEFAULTS = {}
for key, value in pairs(ADS_Config.HUD) do
    ADS_Config.HUD_DEFAULTS[key] = value
end
ADS_Config.hudSettingsFile = "hudSettings.xml"
-- Tutorial preferences and learned messages belong to this local profile,
-- shared across maps. Savegame tutorial fields are read only for migration.
ADS_Config.tutorialSettingsFile = "tutorialSettings.xml"
ADS_Config.TUTORIAL.MODE_DEFAULT = ADS_Config.TUTORIAL.MODE
ADS_Config.TUTORIAL.MESSAGE_DEFAULTS = {}
for messageId, defaultValue in pairs(ADS_Config.TUTORIAL.MESSAGES) do
    ADS_Config.TUTORIAL.MESSAGE_DEFAULTS[messageId] = defaultValue
end

-- ==========================================================
--                         HELPERS
-- ==========================================================

local function traceSettingsOperation(operation, detail)
    if not ADS_Config.DEBUG then
        return
    end
    print(string.format("[ADS_CFG] %s: %s", operation, tostring(detail)))
end

-- Consumable and wear rates are normalized to the effective wear interval
-- MAINTENANCE.DEFAULT_INTERVAL / MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER hours
-- (5 h == 1.0 == 100%), which is also the default service interval of new
-- vehicles. The multiplier bounds keep that interval inside the legacy
-- MAINTENANCE_INTERVAL range of 1..1000 hours.
local function getConsumablesWearMultiplier(proposedMultiplier)
    local multiplier = tonumber(proposedMultiplier) or tonumber(ADS_Config.MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER) or 1
    return math.min(math.max(multiplier, 0.005), 5)
end

-- A welcome preview must not modify the live wear rate.
function ADS_Config.getConsumablesWearIntervalHours(proposedMultiplier)
    return (tonumber(ADS_Config.MAINTENANCE.DEFAULT_INTERVAL) or 5) / getConsumablesWearMultiplier(proposedMultiplier)
end

function ADS_Config.getDipstickLevelThresholds(consumableKey)
    local c = ADS_Config.CONSUMABLES
    if consumableKey == "motorOil" then
        return c.MOTOR_OIL_LOW_LEVEL_THRESHOLD, c.MOTOR_OIL_NEAR_MIN_LEVEL
    end
    return c.DIPSTICK_MIN_LEVEL, c.DIPSTICK_NEAR_MIN_LEVEL
end

-- The dipstick margin applies only during operation. Lease returns keep
-- the common fluid requirement, even when the oil is above MIN.
function ADS_Config.getMotorOilOperatingMinimum()
    local monitor = ADS_Config.MAINTENANCE.CONDITION_MONITOR
    local tolerance = math.clamp(tonumber(monitor.OPERATING_THRESHOLD_TOLERANCE) or 0.10, 0, 1)
    return math.max(ADS_Config.CONSUMABLES.MOTOR_OIL_LOW_LEVEL_THRESHOLD - tolerance, 0.001)
end

-- Console previews take precedence only while controlling this vehicle.
-- Leave the model profile, production year and saved HUD choices intact.
function ADS_Config.setModelHudStyles(spec, dashboard, speedMeter, lightSymbols)
    -- Profile refresh and Vehicle Setup previews may change the configured brand.
    spec.hudBrandName = nil
    spec.dashboardIndex = ADS_Config.DASHBOARD_INDEX[dashboard]
    spec.speedMeterIndex = speedMeter == "vanilla" and 0 or ADS_Config.DASHBOARD_INDEX[speedMeter]
    spec.lightSymbolIndex = lightSymbols == "off" and 0 or ADS_Config.DASHBOARD_INDEX[lightSymbols]
end

function ADS_Config.getDashboardIndex(spec)
    return (spec.hudPreview and spec.hudPreview.era) or spec.dashboardIndex or ADS_Config.HUD.DASHBOARD
end

-- nil inherits the player's live choice, 0 explicitly requests stock/off,
-- and positive values are dashboard style indices (1 follows model year).
function ADS_Config.getSpeedMeterIndex(spec)
    if spec.hudPreview then return spec.hudPreview.speedMeter end
    if spec.speedMeterIndex ~= nil then return spec.speedMeterIndex end
    return ADS_Config.HUD.CUSTOM_SPEED_METER and ADS_Config.HUD.SPEED_METER_STYLE or 0
end

function ADS_Config.getLightSymbolIndex(spec)
    if spec.hudPreview and spec.hudPreview.era then return spec.hudPreview.era end
    if spec.lightSymbolIndex ~= nil then return spec.lightSymbolIndex end
    return ADS_Config.HUD.SHOW_LIGHT_SYMBOLS and ADS_Config.HUD_LIGHT_STYLES[ADS_Config.HUD.LIGHT_SYMBOL_STYLE] or 0
end

-- The brand variants cover the three eras beginning with the matrix dashboard.
-- Vehicle:getBrand scans configurations, so resolve it once per HUD profile.
local function getAutomaticHudBrand(vehicle)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if not ADS_Config.HUD.BRANDED_DASHBOARDS or not spec or not spec.isYearKnown
        or not spec.year or spec.year < ADS_Config.HUD.MATRIX_FIRST_YEAR then
        return false
    end
    if spec.hudBrandName == nil then
        local brand = vehicle.brand
        if vehicle.getBrand and g_brandManager then
            -- A mod may omit the selected configuration from its store item.
            local ok, index = pcall(vehicle.getBrand, vehicle)
            if ok then brand = g_brandManager:getBrandByIndex(index) or brand end
        end
        local name = brand and brand.name
        spec.hudBrandName = hudBrands[name] and name or false
    end
    return spec.hudBrandName
end

-- Each part applies automatic and explicit styles independently.
function ADS_Config.getHudBrand(vehicle, part)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if not spec then return false end
    local index
    if part == "speedMeter" then
        index = ADS_Config.getSpeedMeterIndex(spec)
    elseif part == "lights" then
        index = ADS_Config.getLightSymbolIndex(spec)
    else
        index = ADS_Config.getDashboardIndex(spec)
    end
    if index == ADS_Config.DASHBOARD_INDEX.auto then return getAutomaticHudBrand(vehicle) end
    local panel = ADS_Config.HUD_DASHBOARDS[index]
    return panel ~= nil and panel.brand or false
end

function ADS_Config.getIsJohnDeereHud(vehicle, part)
    return ADS_Config.getHudBrand(vehicle, part) == "JOHNDEERE"
end

function ADS_Config.getIsFendtHud(vehicle, part)
    return ADS_Config.getHudBrand(vehicle, part) == "FENDT"
end

function ADS_Config.getIsClaasHud(vehicle, part)
    return ADS_Config.getHudBrand(vehicle, part) == "CLAAS"
end

function ADS_Config.getIsBrandedHud(vehicle, part)
    return ADS_Config.getHudBrand(vehicle, part) ~= false
end

function ADS_Config.getDashboardYear(spec, vehicle)
    local index = ADS_Config.getDashboardIndex(spec)
    if index == ADS_Config.DASHBOARD_INDEX.auto and ADS_Config.getIsBrandedHud(vehicle, "dashboard") then
        index = ADS_Config.DASHBOARD_INDEX.modern
    end
    return ADS_Config.HUD_DASHBOARDS[index].year or spec.year
end

-- Resolve the layout era for the selected part. The brand artwork uses the
-- modern geometry for manual choices and automatic matches alike.
function ADS_Config.resolveHudStyle(vehicle, index)
    local panels = ADS_Config.HUD_DASHBOARDS
    local styles = ADS_Config.DASHBOARD_INDEX
    if index ~= styles.auto then
        local panel = panels[index]
        return panel ~= nil and panel.brand ~= nil and styles.modern or index
    end
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if not spec or not spec.isYearKnown or not spec.year or AdvancedDamageSystem.getIsElectricVehicle(vehicle) then
        return styles.modern
    end
    if getAutomaticHudBrand(vehicle) then
        return styles.modern
    end
    for i = styles.modern, 3, -1 do
        if spec.year >= panels[i].year then return i end
    end
    return 2
end

-- Automatic selection keeps the modern fallback for unknown years and EVs.
-- Manual selection also applies to them, without altering the vehicle profile.
local function dashboardInRange(vehicle, first, last)
    local spec = vehicle and vehicle.spec_AdvancedDamageSystem
    if spec == nil then return false end
    local year = ADS_Config.getDashboardYear(spec, vehicle)
    if year == nil or year < first or year > last then return false end
    return ADS_Config.getDashboardIndex(spec) ~= 1 or (spec.isYearKnown == true and not AdvancedDamageSystem.getIsElectricVehicle(vehicle))
end

function ADS_Config.usesClassicDashboard(vehicle)
    return dashboardInRange(vehicle, 1, ADS_Config.HUD.CLASSIC_LAST_YEAR)
end

function ADS_Config.usesMatrixDashboard(vehicle)
    return dashboardInRange(vehicle, ADS_Config.HUD.MATRIX_FIRST_YEAR, ADS_Config.HUD.MATRIX_LAST_YEAR)
end

function ADS_Config.usesFramedDigitalDashboard(vehicle)
    return dashboardInRange(vehicle, ADS_Config.HUD.MATRIX_LAST_YEAR + 1, ADS_Config.HUD.DIGITAL_LAST_YEAR)
end

function ADS_Config.isSimplifiedServiceEnabled()
    return ADS_Config.USED_FLUIDS.MANUAL_DRAIN_ENABLED == false
end

-- ==========================================================
--                  PERSISTENCE SCHEMA
-- ==========================================================

-- Effect parameters of one automatic smoke source: amount, color share,
-- lifespan and load darkening, each interpolated by the source's progress.
--- Time of the short ratchet turn that screws an open drain plug back in.
function ADS_Config.getRatchetCloseDurationMs()
    local config = ADS_Config.SERVICE_POINTS.RATCHET
    local stroke = config.STROKES_MS[math.max(math.min(config.CLOSE_STROKES or 1, #config.STROKES_MS), 1)]
    return config.RAISE_MS + stroke[3] + config.RETURN_MS
end

function ADS_Config.getExhaustSmokeParameters(entry)
    return {value = entry.INTENSITY, color = entry.COLOR, lifespan = entry.LIFESPAN, load = entry.LOAD}
end

function ADS_Config.normalizeExhaustSmokeSetting(key, value)
    local config = ADS_Config.VEHICLE_PERFORMANCE.EXHAUST_SMOKE
    local definition = config.TUNING[key]
    local default = ADS_Config.getDefaultSettingValue("VEHICLE_PERFORMANCE.EXHAUST_SMOKE." .. key)
    local stepsPerUnit = 1 / definition.step
    value = tonumber(value) or default
    if value ~= value then value = default end
    return math.floor(math.clamp(value, definition.min, definition.max)
        * stepsPerUnit + 0.5) / stepsPerUnit
end

local function normalizeSteppedValue(value, definition, path)
    local default = ADS_Config.getDefaultSettingValue(path)
    value = tonumber(value) or default
    if value ~= value or value == math.huge or value == -math.huge then value = default end
    return definition.min + math.floor((math.clamp(value, definition.min, definition.max)
        - definition.min) / definition.step + 0.5) * definition.step
end

function ADS_Config.normalizeSimulationUpdateDelay(key, value)
    return normalizeSteppedValue(value, ADS_Config.MAIN[key .. "_TUNING"], "MAIN." .. key)
end

function ADS_Config.normalizeRoomHeatLoss(value)
    return normalizeSteppedValue(value, ADS_Config.ROOM_PROBE.HEAT.LOSS_TUNING, "ROOM_PROBE.HEAT.LOSS_PERCENT")
end

function ADS_Config.normalizeParkedSpeed(value)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        return ADS_Config.getDefaultSettingValue("THERMAL.PARKED_SPEED")
    end
    return math.floor(math.clamp(value, 0.5, 2) * 10 + 0.5) / 10
end

function ADS_Config.normalizeStorageDischargeFactor(value)
    value = tonumber(value)
    if value == nil or value ~= value or value == math.huge or value == -math.huge then
        return ADS_Config.getDefaultSettingValue("ELECTRICAL.STORAGE_DISCHARGE_FACTOR")
    end
    return math.floor(math.clamp(value, 0, 2) * 2 + 0.5) / 2
end

function ADS_Config.normalizeElectricityPrice(key, value)
    local range = ADS_Config.ELECTRICITY.PRICE_TUNING
    value = tonumber(value)
    if value == nil or value ~= value or value == math.huge or value == -math.huge then
        return ADS_Config.getDefaultSettingValue("ELECTRICITY." .. key)
    end
    local stepsPerUnit = 1 / range.step
    return math.floor(math.clamp(value, range.min, range.max) * stepsPerUnit + 0.5) / stepsPerUnit
end

local CONFIG_PERSISTENCE_FIELDS = {
    { xmlKey = "VER", valueType = "float", getValue = function() return ADS_Config.VER end },
    { xmlKey = "MAIN_UPDATE_DELAY", valueType = "float", configPath = "MAIN.UPDATE_DELAY",
        normalize = function(value) return ADS_Config.normalizeSimulationUpdateDelay("UPDATE_DELAY", value) end },
    { xmlKey = "INACTIVE_UPDATE_DELAY", valueType = "float", configPath = "MAIN.INACTIVE_UPDATE_DELAY",
        normalize = function(value) return ADS_Config.normalizeSimulationUpdateDelay("INACTIVE_UPDATE_DELAY", value) end },
    { xmlKey = "MAINTENANCE_INTERVAL", valueType = "float",
        configPath = "MAINTENANCE.CONSUMABLES_WEAR_MULTIPLIER",
        -- The on-disk format stays the legacy interval hours (5 == 100% wear),
        -- so savegames and shared settings of older versions load unchanged.
        normalize = function(value)
            return (tonumber(ADS_Config.MAINTENANCE.DEFAULT_INTERVAL) or 5)
                / math.max(tonumber(value) or 5, 0.0001)
        end,
        getValue = ADS_Config.getConsumablesWearIntervalHours },
    { xmlKey = "VEHICLE_LIFESPAN", valueType = "float", configPath = "COMPONENTS.VEHICLE_LIFESPAN" },
    { xmlKey = "HEADER_SKIPS_ENABLED", valueType = "bool", configPath = "COMPONENTS.HEADER_SKIPS_ENABLED" },
    { xmlKey = "MOWER_SKIPS_ENABLED", valueType = "bool", configPath = "COMPONENTS.MOWER_SKIPS_ENABLED" },
    { xmlKey = "PASSIVE_WEAR_ENABLED", valueType = "bool", configPath = "COMPONENTS.PASSIVE_WEAR_ENABLED" },
    { xmlKey = "SYSTEM_STRESS_GLOBAL_MULTIPLIER", valueType = "float", configPath = "COMPONENTS.SYSTEM_STRESS_GLOBAL_MULTIPLIER" },
    { xmlKey = "ENABLE_WARNING_MESSAGES", valueType = "bool", configPath = "SPECIALIZATION.ENABLE_WARNING_MESSAGES" },
    { xmlKey = "EXHAUST_SMOKE_ENABLED", valueType = "bool", configPath = "VEHICLE_PERFORMANCE.EXHAUST_SMOKE.ENABLED" },
    { xmlKey = "EXHAUST_SMOKE_LIFESPAN", valueType = "float", configPath = "VEHICLE_PERFORMANCE.EXHAUST_SMOKE.LIFESPAN", normalize = function(value) return ADS_Config.normalizeExhaustSmokeSetting("LIFESPAN", value) end },
    { xmlKey = "EXHAUST_SMOKE_SIZE", valueType = "float", configPath = "VEHICLE_PERFORMANCE.EXHAUST_SMOKE.SIZE", normalize = function(value) return ADS_Config.normalizeExhaustSmokeSetting("SIZE", value) end },
    { xmlKey = "EXHAUST_SMOKE_RATE", valueType = "float", configPath = "VEHICLE_PERFORMANCE.EXHAUST_SMOKE.RATE", normalize = function(value) return ADS_Config.normalizeExhaustSmokeSetting("RATE", value) end },
    { xmlKey = "USED_FLUIDS_ENABLED", valueType = "bool", configPath = "USED_FLUIDS.ENABLED" },
    { xmlKey = "MANUAL_DRAIN_ENABLED", valueType = "bool", configPath = "USED_FLUIDS.MANUAL_DRAIN_ENABLED" },
    { xmlKey = "TRIWALL_AUTO_LOAD_ENABLED", valueType = "bool", configPath = "TRIWALL_PALLET.AUTO_LOAD_ENABLED" },
    { xmlKey = "AI_OVERLOAD_CONTROL", valueType = "bool", configPath = "AI_WORKER.ENABLED" },
    { xmlKey = "CONTRACT_VEHICLE_PROTECTION", valueType = "bool", configPath = "AI_WORKER.CONTRACT_VEHICLE_PROTECTION" },
    { xmlKey = "AI_WORKER_TARGET_STRESS", valueType = "float", configPath = "AI_WORKER.PID.TARGET_STRESS" },
    { xmlKey = "AI_WORKER_MIN_SPEED", valueType = "float", configPath = "AI_WORKER.PID.MIN_SPEED" },
    { xmlKey = "AI_WORKER_SELF_SERVICE", valueType = "bool", configPath = "AI_WORKER.SELF_SERVICE.ENABLED" },
    { xmlKey = "AI_WORKER_REFUSAL", valueType = "bool", configPath = "AI_WORKER.REFUSAL.ENABLED" },
    { xmlKey = "INSTANT_INSPECTION", valueType = "bool", configPath = "MAINTENANCE.INSTANT_INSPECTION" },
    { xmlKey = "PARK_VEHICLE", valueType = "bool", configPath = "MAINTENANCE.PARK_VEHICLE" },
    { xmlKey = "PRICE_MULTIPLIER", valueType = "float", configPath = "MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER" },
    { xmlKey = "TIME_MULTIPLIER", valueType = "float", configPath = "MAINTENANCE.GLOBAL_SERVICE_TIME_MULTIPLIER" },
    { xmlKey = "OWN_WORKSHOP_MANAGEMENT_ENABLED", valueType = "bool", configPath = "MAINTENANCE.OWN_WORKSHOP.MANAGEMENT_ENABLED" },
    { xmlKey = "OWN_WORKSHOP_CONTRACTOR_STAFF_ENABLED", valueType = "bool", configPath = "MAINTENANCE.OWN_WORKSHOP.CONTRACTOR_STAFF_ENABLED" },
    { xmlKey = "OWN_WORKSHOP_SALARY_MULTIPLIER", valueType = "float", configPath = "MAINTENANCE.OWN_WORKSHOP.SALARY_MULTIPLIER", normalize = function(value) return math.clamp(value, 0, 3) end },
    { xmlKey = "OWN_WORKSHOP_EQUIPMENT_PRICE_MULTIPLIER", valueType = "float", configPath = "MAINTENANCE.OWN_WORKSHOP.EQUIPMENT_PRICE_MULTIPLIER", normalize = function(value) return math.clamp(value, 0, 3) end },
    { xmlKey = "OWN_WORKSHOP_UPGRADE_TIME_MULTIPLIER", valueType = "float", configPath = "MAINTENANCE.OWN_WORKSHOP.UPGRADE_TIME_MULTIPLIER", normalize = function(value) return math.clamp(value, 0, 3) end },
    { xmlKey = "SELF_REPAIR_SECONDS_PER_NORM_HOUR", valueType = "float", configPath = "MAINTENANCE.PLAYER_WORKSHOP.SECONDS_PER_NORM_HOUR" },
    { xmlKey = "DEALER_ALWAYS_AVAILABLE", valueType = "bool", configPath = "MAINTENANCE.WORKSHOP.DEALER_ALWAYS_AVAILABLE", aliases = { "ALWAYS_AVAILABLE" } },
    { xmlKey = "INSTANT_EVACUATION", valueType = "bool", configPath = "MAINTENANCE.EVACUATION.INSTANT" },
    -- TODO(workshop-differentiation): restore together with the commented-out
    -- ADS_SettingsPage rows once mobile and owned workshops stop being 24/7;
    -- the always-available flags are read through ADS_Workshop schedules.
    -- { xmlKey = "MOBILE_ALWAYS_AVAILABLE", valueType = "bool", configPath = "MAINTENANCE.WORKSHOP.MOBILE_ALWAYS_AVAILABLE" },
    -- { xmlKey = "OWN_ALWAYS_AVAILABLE", valueType = "bool", configPath = "MAINTENANCE.WORKSHOP.OWN_ALWAYS_AVAILABLE" },
    { xmlKey = "OPEN_HOUR", valueType = "float", configPath = "MAINTENANCE.WORKSHOP.OPEN_HOUR" },
    { xmlKey = "CLOSE_HOUR", valueType = "float", configPath = "MAINTENANCE.WORKSHOP.CLOSE_HOUR" },
    { xmlKey = "ENGINE_MAX_HEAT", valueType = "float", configPath = "THERMAL.ENGINE.MAX_HEAT" },
    { xmlKey = "TRANS_CVT_MAX_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.CVT_MAX_HEAT", aliases = { "TRANS_MAX_HEAT" } },
    { xmlKey = "TRANS_CVT_MIN_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.CVT_MIN_HEAT", aliases = { "TRANS_MIN_HEAT" } },
    { xmlKey = "TRANS_MANUAL_MAX_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.MANUAL_MAX_HEAT" },
    { xmlKey = "TRANS_MANUAL_MIN_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.MANUAL_MIN_HEAT" },
    { xmlKey = "TRANS_PS_MAX_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.POWERSHIFT_MAX_HEAT" },
    { xmlKey = "TRANS_PS_MIN_HEAT", valueType = "float", configPath = "THERMAL.TRANSMISSION.POWERSHIFT_MIN_HEAT" },
    { xmlKey = "TEMPERATURE_CHANGE_SPEED", valueType = "float", configPath = "THERMAL.TEMPERATURE_CHANGE_SPEED", normalize = function(value) return math.clamp(value, 0.5, 2.0) end },
    { xmlKey = "MAX_DIRT_INFLUENCE", valueType = "float", configPath = "THERMAL.MAX_DIRT_INFLUENCE" },
    { xmlKey = "WARMING_BOOST_POWER", valueType = "float", configPath = "THERMAL.WARMING_BOOST_POWER" },
    -- The old cooling divisor (default 12) has no equivalent on the game clock.
    { xmlKey = "PARKED_THERMAL_SPEED", valueType = "float", configPath = "THERMAL.PARKED_SPEED",
        normalize = ADS_Config.normalizeParkedSpeed },
    { xmlKey = "ROOM_HEAT_LOSS_PERCENT", valueType = "float", configPath = "ROOM_PROBE.HEAT.LOSS_PERCENT",
        normalize = ADS_Config.normalizeRoomHeatLoss },
    { xmlKey = "BATTERY_USABLE_CAPACITY_FACTOR", valueType = "float", configPath = "ELECTRICAL.BATTERY_USABLE_CAPACITY_FACTOR" },
    { xmlKey = "MOBILE_CHARGER_BATTERY_AH", valueType = "float", configPath = "ELECTRICAL.MOBILE_CHARGER_BATTERY_AH",
        normalize = function(value) return math.clamp(value, 50, 200) end },
    { xmlKey = "EQUIPMENT_NEEDS_POWER", valueType = "bool", configPath = "ELECTRICAL.EQUIPMENT_NEEDS_POWER" },
    { xmlKey = "ALT_MAX_OUTPUT", valueType = "float", configPath = "ELECTRICAL.ALT_MAX_OUTPUT" },
    { xmlKey = "STORAGE_DISCHARGE_FACTOR", valueType = "float", configPath = "ELECTRICAL.STORAGE_DISCHARGE_FACTOR",
        normalize = ADS_Config.normalizeStorageDischargeFactor },
    { xmlKey = "ELECTRICITY_ENABLED", valueType = "bool", configPath = "ELECTRICITY.ENABLED" },
    { xmlKey = "ELECTRICITY_DUAL_RATE", valueType = "bool", configPath = "ELECTRICITY.DUAL_RATE" },
    { xmlKey = "ELECTRICITY_DAY_PRICE", valueType = "float", configPath = "ELECTRICITY.DAY_PRICE",
        normalize = function(value) return ADS_Config.normalizeElectricityPrice("DAY_PRICE", value) end },
    { xmlKey = "ELECTRICITY_NIGHT_PRICE", valueType = "float", configPath = "ELECTRICITY.NIGHT_PRICE",
        normalize = function(value) return ADS_Config.normalizeElectricityPrice("NIGHT_PRICE", value) end },
    { xmlKey = "CLOGGING_SPEED", valueType = "float", configPath = "CONSUMABLES.CLOGGING_SPEED" },
    { xmlKey = "LUBRICATION_DRYING_SPEED", valueType = "float", configPath = "CONSUMABLES.LUBRICATION_DRYING_SPEED" },
    { xmlKey = "PUDDLE_FADE_SPEED", valueType = "float", configPath = "SERVICE_POINTS.FIELD_DRAIN.PUDDLE_FADE_SPEED",
        normalize = function(value) return math.clamp(value, 0, 10) end },
    -- The old total-duration setting has no per-point equivalent.
    { xmlKey = "PRESHIFT_INSPECTION_POINT_MS", valueType = "float", configPath = "CONSUMABLES.PRESHIFT_INSPECTION_POINT_MS" },
    { xmlKey = "PRESHIFT_INSPECTION_CACHE", valueType = "bool", configPath = "CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED" },
    { xmlKey = "RAYCAST_DISTANCE", valueType = "float", configPath = "HAND_TOOLS.RAYCAST_DISTANCE", aliases = { "JUMPER_CABLES_RAYCAST_DISTANCE" } },
    { xmlKey = "JUMPER_CABLES_MAX_CONNECTION_DISTANCE", valueType = "float", configPath = "HAND_TOOLS.JUMPER_CABLES_MAX_CONNECTION_DISTANCE" },
    { xmlKey = "DEBUG_MODE", valueType = "bool", configPath = "DEBUG" }
}

local function getConfigPathValue(configPath)
    local value = ADS_Config
    for pathPart in string.gmatch(configPath, "[^.]+") do
        value = value[pathPart]
    end
    return value
end

-- Capture shipped settings before savegame/shared settings can replace them.
-- Keep the snapshot private so a settings session cannot change the defaults.
local SETTINGS_DEFAULTS = {}
for _, field in ipairs(CONFIG_PERSISTENCE_FIELDS) do
    if field.configPath ~= nil then
        SETTINGS_DEFAULTS[field.configPath] = getConfigPathValue(field.configPath)
    end
end
SETTINGS_DEFAULTS["TUTORIAL.MODE"] = ADS_Config.TUTORIAL.MODE_DEFAULT

function ADS_Config.getDefaultSettingValue(configPath)
    return SETTINGS_DEFAULTS[configPath]
end

local function setConfigPathValue(configPath, value)
    local parent = ADS_Config
    local finalPathPart
    for pathPart in string.gmatch(configPath, "[^.]+") do
        if finalPathPart ~= nil then
            parent = parent[finalPathPart]
        end
        finalPathPart = pathPart
    end
    parent[finalPathPart] = value
end

local function getXMLValue(xmlFile, xmlPath, valueType)
    if valueType == "bool" then
        return getXMLBool(xmlFile, xmlPath)
    end
    return getXMLFloat(xmlFile, xmlPath)
end

local function setXMLValue(xmlFile, xmlPath, valueType, value)
    if valueType == "bool" then
        setXMLBool(xmlFile, xmlPath, value)
    else
        setXMLFloat(xmlFile, xmlPath, value)
    end
end

local function loadPersistentConfigField(xmlFile, root, field)
    local value = getXMLValue(xmlFile, root .. "." .. field.xmlKey, field.valueType)
    if value == nil and field.aliases ~= nil then
        for _, alias in ipairs(field.aliases) do
            value = getXMLValue(xmlFile, root .. "." .. alias, field.valueType)
            if value ~= nil then
                break
            end
        end
    end

    if value ~= nil and field.configPath ~= nil then
        if field.normalize ~= nil then
            value = field.normalize(value)
        end
        setConfigPathValue(field.configPath, value)
    end

    return value
end

-- ==========================================================
--                    CHANGE NOTIFICATION
-- ==========================================================

--- Single notification point for changed config values. Every apply path
--- ends here: ADS_SettingsPage and ADS_SettingsSyncEvent through
--- ADS_SettingsSyncEvent.applyConfigValues, and the savegame load below.
--- Dependent caches and open screens update after settings are applied.
function ADS_Config.notifyConfigValuesChanged()
    if ADS_MobileCharger and ADS_MobileCharger.onConfigChanged then ADS_MobileCharger.onConfigChanged() end
    if ADS_OilDispenser and ADS_OilDispenser.onConfigChanged then ADS_OilDispenser.onConfigChanged() end
    if ADS_OilDrainCart and ADS_OilDrainCart.onConfigChanged then ADS_OilDrainCart.onConfigChanged() end
    if ADS_RoomProbe and ADS_RoomProbe.onConfigChanged then ADS_RoomProbe.onConfigChanged() end
    if ADS_ExhaustPuffs ~= nil and ADS_ExhaustPuffs.onConfigChanged ~= nil then
        ADS_ExhaustPuffs.onConfigChanged()
    end
    if ADS_OwnWorkshop ~= nil and ADS_OwnWorkshop.onConfigChanged ~= nil then
        ADS_OwnWorkshop.onConfigChanged()
    end
    if ADS_Workshop ~= nil and ADS_Workshop.invalidateContexts ~= nil then
        ADS_Workshop.invalidateContexts()
    end
    if ADS_InspectionDialog ~= nil and ADS_InspectionDialog.onServiceModeChanged ~= nil then
        ADS_InspectionDialog.onServiceModeChanged()
    end
    if ADS_TriWallPallet ~= nil and ADS_TriWallPallet.onConfigChanged ~= nil then
        ADS_TriWallPallet.onConfigChanged()
    end
end

-- ==========================================================
--                    SAVEGAME WRITING
-- ==========================================================

local CONFIG_XML_ROOT = "advancedDamageSystem"

local function getSavegameSettingsFilePath()
    local missionInfo = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    if missionInfo == nil then
        return nil
    end

    local directory = missionInfo.savegameDirectory
    if directory == nil then
        local savegameIndex = tonumber(missionInfo.savegameIndex)
        if savegameIndex == nil then
            return nil
        end
        directory = string.format("%ssavegame%d", getUserProfileAppPath(), savegameIndex)
    end
    return directory .. "/" .. ADS_Config.savegameFile
end

-- A shared profile supplies defaults for another map. Only the settings
-- document inside this save (even an unreadable one) identifies a prior run.
function ADS_Config.isFirstSetup()
    if g_currentMission ~= nil and g_currentMission.adsSetupWasPending then return true end
    local path = getSavegameSettingsFilePath()
    if path == nil then return nil end -- loadMap can precede missionInfo.
    return not fileExists(path)
end

local function canSaveSettings()
    return g_currentMission ~= nil and g_currentMission:getIsServer()
end

local function writeSettingsDocument(fileName, storageExposure, pendingSetup, replayPending)
    traceSettingsOperation("write", fileName)
    local document = createXMLFile(CONFIG_XML_ROOT, fileName, CONFIG_XML_ROOT)
    if document == nil or document == 0 then
        traceSettingsOperation("write failed", fileName)
        return false
    end

    for _, field in ipairs(CONFIG_PERSISTENCE_FIELDS) do
        local value
        if field.getValue ~= nil then
            value = field.getValue()
        else
            value = getConfigPathValue(field.configPath)
        end
        setXMLValue(document, CONFIG_XML_ROOT .. "." .. field.xmlKey, field.valueType, value)
    end

    -- This belongs to one save, never to the profile shared between maps.
    if pendingSetup then
        setXMLBool(document, CONFIG_XML_ROOT .. ".initialSetupPending", true)
        if replayPending then setXMLBool(document, CONFIG_XML_ROOT .. ".initialSetupReplayRequired", true) end
    end
    if storageExposure ~= nil then
        setXMLFloat(document, CONFIG_XML_ROOT .. ".batteryStorageExposure", storageExposure)
    end

    saveXMLFile(document)
    delete(document)
    return true
end

function ADS_Config.getSharedSettingsFilePath()
    return getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory .. ADS_Config.savegameFile
end

function ADS_Config.saveSharedSettingsToXMLFile()
    if not canSaveSettings() then
        return false
    end

    createFolder(getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory)
    return writeSettingsDocument(ADS_Config.getSharedSettingsFilePath())
end

function ADS_Config.saveToXMLFile(savingWorld)
    ADS_Config.saveTutorialSettings()
    if not canSaveSettings() then
        return false
    end

    local savegamePath = getSavegameSettingsFilePath()
    if savegamePath == nil then
        traceSettingsOperation("write skipped", "mission information unavailable")
        return false
    end

    -- Apply rebuilds the settings file without saving any of the batteries.
    -- Its clock must stay paired with the snapshots from the last world save.
    local exposure = g_currentMission.adsSavedStorageExposure
    if savingWorld == true and ADS_Electrical ~= nil and ADS_Electrical.getStorageExposure ~= nil then
        exposure = ADS_Electrical.getStorageExposure() or exposure
    end
    -- Settings edits write this file immediately, before the next world
    -- save writes the fleet and native auto-start option. Keep the old
    -- world's setup pending until those changes have been saved together.
    local setup = g_currentMission.adsInitialSetup
    local pending = (setup ~= nil and setup.dedicated)
        or (savingWorld ~= true and g_currentMission.adsSetupAwaitingSave)
    local savegameWritten = writeSettingsDocument(savegamePath, exposure, pending, g_currentMission.adsSetupReplayRequired)
    if savegameWritten and savingWorld == true then
        g_currentMission.adsSavedStorageExposure = exposure
        g_currentMission.adsSetupAwaitingSave = nil
        if not pending then g_currentMission.adsSetupReplayRequired = nil end
    end
    -- Always attempt the shared write, even if the savegame file cannot be created.
    local sharedWritten = ADS_Config.saveSharedSettingsToXMLFile()
    return savegameWritten and sharedWritten
end

-- ==========================================================
--              PRESENTATION PREFERENCES (LOCAL PLAYER)
-- ==========================================================

local HUD_PERSISTENCE_FIELDS = {
    { xmlKey = "dashboard", valueType = "float", key = "DASHBOARD", validValues = ADS_Config.HUD_DASHBOARDS },
    { xmlKey = "brandedDashboards", valueType = "bool", key = "BRANDED_DASHBOARDS" },
    { xmlKey = "customSpeedMeter", valueType = "bool", key = "CUSTOM_SPEED_METER" },
    { xmlKey = "showOdometer", valueType = "bool", key = "SHOW_ODOMETER" },
    { xmlKey = "speedMeterStyle", valueType = "float", key = "SPEED_METER_STYLE", validValues = ADS_Config.HUD_DASHBOARDS },
    { xmlKey = "backgroundOpacityBoost", valueType = "float", key = "BACKGROUND_OPACITY_BOOST",
        aliases = {"speedMeterOpacityBoost"} },
    { xmlKey = "unitSystem", valueType = "float", key = "UNIT_SYSTEM", validValues = ADS_Config.HUD_UNIT_SYSTEMS },
    { xmlKey = "fuelMode", valueType = "float", key = "FUEL_MODE", validValues = ADS_Config.HUD_FUEL_MODES },
    { xmlKey = "showLightSymbols", valueType = "bool", key = "SHOW_LIGHT_SYMBOLS" },
    { xmlKey = "lightSymbolStyle", valueType = "float", key = "LIGHT_SYMBOL_STYLE", validValues = ADS_Config.HUD_LIGHT_STYLES },
    { xmlKey = "readingsReplaceUnlitLamps", valueType = "bool", key = "READINGS_REPLACE_UNLIT_LAMPS" },
    { xmlKey = "showServicePoints", valueType = "bool", key = "SHOW_SERVICE_POINTS" },
    { xmlKey = "softFocusCone", valueType = "bool", key = "SOFT_FOCUS_CONE" },
    { xmlKey = "operationWarnings", valueType = "bool", key = "OPERATION_WARNINGS" },
    { xmlKey = "faultWarnings", valueType = "bool", key = "FAULT_WARNINGS" },
    { xmlKey = "restrictionWarnings", valueType = "bool", key = "RESTRICTION_WARNINGS" },
    { xmlKey = "vehicleSetupWarningSeen", valueType = "bool", key = "VEHICLE_SETUP_WARNING_SEEN" },
    { xmlKey = "hideFleetDetails", valueType = "bool", key = "HIDE_FLEET_DETAILS" },
    { xmlKey = "hideInventoryDetails", valueType = "bool", key = "HIDE_INVENTORY_DETAILS" }
}

function ADS_Config.getHudSettingsFilePath()
    return getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory .. ADS_Config.hudSettingsFile
end

function ADS_Config.saveHudSettings()
    createFolder(getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory)

    local xmlFile = createXMLFile("adsHudSettings", ADS_Config.getHudSettingsFilePath(), "adsHudSettings")
    if xmlFile == nil or xmlFile == 0 then
        traceSettingsOperation("HUD write failed", ADS_Config.getHudSettingsFilePath())
        return false
    end

    for _, field in ipairs(HUD_PERSISTENCE_FIELDS) do
        setXMLValue(xmlFile, "adsHudSettings." .. field.xmlKey, field.valueType, ADS_Config.HUD[field.key])
    end

    saveXMLFile(xmlFile)
    delete(xmlFile)
    return true
end

-- Seed an old single-player opt-out once. A server setting must never
-- become a joining player's preference, even on their first visit.
local function importLegacyWarningPreference()
    local info = g_currentMission and g_currentMission.missionDynamicInfo
    if info and info.isMultiplayer == false then
        -- Persist enabled defaults too, so a later farm-only change cannot be imported.
        local enabled = not ADS_Config._loaded or ADS_Config.SPECIALIZATION.ENABLE_WARNING_MESSAGES ~= false
        ADS_Config.HUD.OPERATION_WARNINGS = enabled
        ADS_Config.HUD.FAULT_WARNINGS = enabled
        ADS_Config.HUD.RESTRICTION_WARNINGS = enabled
        ADS_Config.saveHudSettings()
    end
end

function ADS_Config.loadHudSettings()
    for key, value in pairs(ADS_Config.HUD_DEFAULTS) do
        ADS_Config.HUD[key] = value
    end

    local fileName = ADS_Config.getHudSettingsFilePath()
    if not fileExists(fileName) then
        importLegacyWarningPreference()
        return
    end

    local xmlFile = loadXMLFile("adsHudSettings", fileName)
    if xmlFile == nil or xmlFile == 0 then
        return
    end

    -- Old profiles had one combined choice: l/h, UK mpg, US mpg or km/100 l.
    local legacy = getXMLValue(xmlFile, "adsHudSettings.fuelUnit", "float")
    if legacy == 2 or legacy == 3 or legacy == 4 then
        ADS_Config.HUD.UNIT_SYSTEM = legacy == 2 and 3 or legacy == 3 and 2 or 1
        ADS_Config.HUD.FUEL_MODE = 2
    end

    local hasWarningPreference = false
    for _, field in ipairs(HUD_PERSISTENCE_FIELDS) do
        local value = loadPersistentConfigField(xmlFile, "adsHudSettings", field)
        if value ~= nil and (field.validValues == nil or field.validValues[value] ~= nil) then
            ADS_Config.HUD[field.key] = value
            if field.key == "OPERATION_WARNINGS" or field.key == "FAULT_WARNINGS" or field.key == "RESTRICTION_WARNINGS" then
                hasWarningPreference = true
            end
        end
    end

    delete(xmlFile)
    if not hasWarningPreference then importLegacyWarningPreference() end
end

-- ==========================================================
--                  TUTORIAL PREFERENCES (LOCAL PLAYER)
-- ==========================================================

local TUTORIAL_XML_ROOT = "adsTutorialSettings"
local TUTORIAL_SETTINGS_VERSION = 1
local tutorialMessageIds = {}
local tutorialSettingsSnapshot
local tutorialSettingsErrorLogged = false
for messageId in pairs(ADS_Config.TUTORIAL.MESSAGE_DEFAULTS) do
    table.insert(tutorialMessageIds, messageId)
end
table.sort(tutorialMessageIds)

local function canAccessTutorialSettings()
    return g_currentMission ~= nil and g_currentMission.getIsClient ~= nil
        and g_currentMission:getIsClient()
end

local function logTutorialSettingsError(operation, detail)
    if tutorialSettingsErrorLogged then return end
    tutorialSettingsErrorLogged = true
    local message = string.format("[ADS_CFG] Tutorial settings %s failed: %s", operation, tostring(detail))
    if Logging ~= nil and Logging.warning ~= nil then
        Logging.warning("%s", message)
    else
        print(message)
    end
end

local function getTutorialSettingsSnapshot()
    local values = {ADS_Config.TUTORIAL.MODE == true and "1" or "0"}
    for _, messageId in ipairs(tutorialMessageIds) do
        values[#values + 1] = ADS_Config.TUTORIAL.MESSAGES[messageId] == true and "1" or "0"
    end
    return table.concat(values)
end

local function applyTutorialSettings(settings)
    local mode
    if settings ~= nil then mode = settings.mode end
    if type(mode) ~= "boolean" then mode = ADS_Config.TUTORIAL.MODE_DEFAULT end
    ADS_Config.TUTORIAL.MODE = mode
    for _, messageId in ipairs(tutorialMessageIds) do
        local shown
        if settings ~= nil then shown = settings.messages[messageId] end
        if type(shown) ~= "boolean" then
            shown = ADS_Config.TUTORIAL.MESSAGE_DEFAULTS[messageId] == true
        end
        ADS_Config.TUTORIAL.MESSAGES[messageId] = shown
    end
end

local function readTutorialSettingsDocument(fileName, legacy)
    local document
    local ok, settings = pcall(function()
        local root = legacy and CONFIG_XML_ROOT or TUTORIAL_XML_ROOT
        document = loadXMLFile(root, fileName)
        if document == nil or document == 0 then return nil end
        local version = getXMLFloat(document, root .. (legacy and ".VER" or ".version"))
        if version == nil or (not legacy and version ~= TUTORIAL_SETTINGS_VERSION) then return nil end
        local result = {mode = getXMLBool(document, root .. (legacy and ".TUTORIAL_MODE" or ".mode")), messages = {}}
        local prefix = root .. (legacy and ".tutorialMessages." or ".messages.")
        for _, messageId in ipairs(tutorialMessageIds) do
            result.messages[messageId] = getXMLBool(document, prefix .. messageId)
        end
        -- Either former hint counts as learned. An explicit reset takes precedence.
        if result.messages.EQUIPMENT_MOUNTING == nil then
            result.messages.EQUIPMENT_MOUNTING = getXMLBool(document, prefix .. "EQUIPMENT_INSTALLATION") == true
                or getXMLBool(document, prefix .. "EQUIPMENT_DISMANTLING") == true
        end
        return result
    end)
    if document ~= nil and document ~= 0 then pcall(delete, document) end
    if not ok or settings == nil then
        logTutorialSettingsError("read", ok and fileName or settings)
        return nil
    end
    return settings
end

function ADS_Config.getTutorialSettingsFilePath()
    return getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory .. ADS_Config.tutorialSettingsFile
end

function ADS_Config.saveTutorialSettings()
    -- Never write provisional defaults before this client's profile was loaded.
    if not canAccessTutorialSettings() or not ADS_Config._tutorialSettingsLoaded then return false end
    local snapshot = getTutorialSettingsSnapshot()
    if snapshot == tutorialSettingsSnapshot then return true end
    local document
    local ok, saved = pcall(function()
        local fileName = ADS_Config.getTutorialSettingsFilePath()
        createFolder(getUserProfileAppPath() .. ADS_Config.sharedSettingsDirectory)
        document = createXMLFile(TUTORIAL_XML_ROOT, fileName, TUTORIAL_XML_ROOT)
        if document == nil or document == 0 then return false end
        setXMLFloat(document, TUTORIAL_XML_ROOT .. ".version", TUTORIAL_SETTINGS_VERSION)
        setXMLBool(document, TUTORIAL_XML_ROOT .. ".mode", ADS_Config.TUTORIAL.MODE == true)
        for _, messageId in ipairs(tutorialMessageIds) do
            setXMLBool(document, TUTORIAL_XML_ROOT .. ".messages." .. messageId,
                ADS_Config.TUTORIAL.MESSAGES[messageId] == true)
        end
        return saveXMLFile(document) ~= false and fileExists(fileName)
    end)
    if document ~= nil and document ~= 0 then pcall(delete, document) end
    if not ok or not saved then
        logTutorialSettingsError("write", ok and "file unavailable" or saved)
        return false
    end
    tutorialSettingsSnapshot = snapshot
    return true
end

function ADS_Config.loadTutorialSettings()
    if not canAccessTutorialSettings() then return false end
    if ADS_Config._tutorialSettingsLoaded then return true end
    local ok, ready, settings, needsWrite = pcall(function()
        local fileName = ADS_Config.getTutorialSettingsFilePath()
        if fileExists(fileName) then
            -- An invalid local file uses defaults; it must not import another map's history.
            return true, readTutorialSettingsDocument(fileName, false)
        end
        local dynamicInfo = g_currentMission.missionDynamicInfo
        if dynamicInfo == nil or type(dynamicInfo.isMultiplayer) ~= "boolean" then return false end
        if not dynamicInfo.isMultiplayer then
            local savegamePath = getSavegameSettingsFilePath()
            -- loadMap can precede mission information. Retry at mission start.
            if savegamePath == nil then return false end
            if fileExists(savegamePath) then
                return true, readTutorialSettingsDocument(savegamePath, true), true
            end
        end
        return true, nil
    end)
    if ok and not ready then return false end
    if not ok then logTutorialSettingsError("read", ready) end
    applyTutorialSettings(ok and settings or nil)
    ADS_Config._tutorialSettingsLoaded = true
    tutorialSettingsSnapshot = ok and settings ~= nil and not needsWrite and getTutorialSettingsSnapshot() or nil
    if tutorialSettingsSnapshot == nil then ADS_Config.saveTutorialSettings() end
    return true
end

function ADS_Config.setTutorialMode(enabled)
    ADS_Config.TUTORIAL.MODE = enabled == true
    return ADS_Config.saveTutorialSettings()
end

function ADS_Config.unloadTutorialSettings()
    ADS_Config.saveTutorialSettings()
    ADS_Config._tutorialSettingsLoaded = nil
    tutorialSettingsSnapshot = nil
    tutorialSettingsErrorLogged = false
end

-- ==========================================================
--                    SAVEGAME READING
-- ==========================================================

local function selectSettingsDocument(savegamePath)
    if fileExists(savegamePath) then
        return savegamePath
    end
    local sharedPath = ADS_Config.getSharedSettingsFilePath()
    if fileExists(sharedPath) then
        return sharedPath
    end
    return nil
end

local function migrateLegacyMaxDirtInfluence(value)
    local v = tonumber(value) or 0
    if v <= 0.0001 then
        return 0.0
    end
    if v <= 0.2001 then
        return math.min(math.floor((v * 2.5) * 10 + 0.5) / 10, 0.50)
    end
    return math.min(math.floor((v + 0.30) * 10 + 0.5) / 10, 0.80)
end

local function readSettingsDocument(fileName, isSavegame)
    traceSettingsOperation("read", fileName)
    local document = loadXMLFile(CONFIG_XML_ROOT, fileName)
    if document == nil or document == 0 then
        traceSettingsOperation("read failed", fileName)
        return false
    end

    -- VER marks an ADS settings document; different version numbers remain valid.
    local version = CONFIG_PERSISTENCE_FIELDS[1]
    local savedVersion = getXMLValue(document, CONFIG_XML_ROOT .. "." .. version.xmlKey, version.valueType)
    if savedVersion == nil then
        delete(document)
        traceSettingsOperation("read rejected", "missing version in " .. fileName)
        return false
    end

    for index = 2, #CONFIG_PERSISTENCE_FIELDS do
        loadPersistentConfigField(document, CONFIG_XML_ROOT, CONFIG_PERSISTENCE_FIELDS[index])
    end

    if isSavegame and canSaveSettings() then
        g_currentMission.adsSetupWasPending = getXMLBool(document, CONFIG_XML_ROOT .. ".initialSetupPending") == true
        g_currentMission.adsSetupReplayRequired = g_currentMission.adsSetupWasPending
            and getXMLBool(document, CONFIG_XML_ROOT .. ".initialSetupReplayRequired") == true
    end
    if isSavegame and canSaveSettings() and ADS_Electrical ~= nil and ADS_Electrical.setStorageExposure ~= nil then
        local exposure = getXMLFloat(document, CONFIG_XML_ROOT .. ".batteryStorageExposure") or 0
        g_currentMission.adsSavedStorageExposure = exposure
        ADS_Electrical.setStorageExposure(exposure)
    end

    -- One-shot migration for VER < 138: map old 0..50% (default 20%) radiator
    -- dirt influence onto the new 0..80% (default 50%) knee-curve scale.
    if savedVersion < 138 then
        local savedDirtInfluence = getXMLValue(document, CONFIG_XML_ROOT .. ".MAX_DIRT_INFLUENCE", "float")
        if savedDirtInfluence ~= nil then
            ADS_Config.THERMAL.MAX_DIRT_INFLUENCE = migrateLegacyMaxDirtInfluence(savedDirtInfluence)
        end
    end

    delete(document)
    return true
end

function ADS_Config.loadFromXMLFile()
    if ADS_Config._loaded then
        traceSettingsOperation("read skipped", "settings already loaded")
        return
    end

    local savegamePath = getSavegameSettingsFilePath()
    if savegamePath == nil then
        traceSettingsOperation("read skipped", "mission information unavailable")
        return
    end

    -- Select once: an existing but invalid savegame must not load shared settings.
    local fileName = selectSettingsDocument(savegamePath)
    if fileName == nil then
        traceSettingsOperation("read skipped", "no settings document")
        return
    end
    if not readSettingsDocument(fileName, fileName == savegamePath) then
        return
    end

    ADS_Config._loaded = true
    ADS_Config.notifyConfigValuesChanged()
    traceSettingsOperation("read complete", fileName)
end

-- ==========================================================
--             CATALOG: DETACHABLE HARVEST HEADERS
-- ==========================================================

-- Construction and pairings follow the base-game vehicle files and the
-- manufacturer's data below. Hydraulic flows and unlisted service capacities
-- are simulation estimates. A hose connection by itself establishes no motor.
local vehicles = ADS_VehicleCatalog.vehicles

-- One grouped grease point at a working shaft support. Fixed positions are
-- root-local estimates from the stock I3D drive ends, auger and disc hubs.
-- A mapping identifies the shaft pivot on a moving reel or flex section.
local function register(profile, cylinders, lines, reelOrMotorFlow, strokeFlow, bearing, references, ...)
    local servicePoints = type(bearing) == "string" and {implementBearingLubricationNode = bearing}
        or {implementBearingLubricationMarker = bearing}
    local hydraulics = {
        hasHydraulicCylinders = cylinders, hasHydraulicLines = lines,
        motorFlowLpm = reelOrMotorFlow, strokeFlowLpm = strokeFlow
    }
    for i = 1, select("#", ...) do
        local path = select(i, ...)
        vehicles["basegame:data/vehicles/" .. path:lower() .. ".xml"] = {
            features = {header = profile, hydraulics = hydraulics, servicePoints = servicePoints},
            references = references
        }
    end
end

local game = "FS25 vehicle XML: construction, attachments and optional equipment"
local macDon = "https://www.macdon.com/stories/flexdraper-setup-maintenance"
local fd2Fluids = "https://dz7yasdqa53ew.cloudfront.net/pdf/FD2_FM200_QC_215680_A.pdf#page=1"
local convio = "https://www.claas.com/en-ca/agricultural-machinery/combine-harvesters/convio"
local jdHydraulic = "https://shop.deere.com/product/AXE90320%3A-Side-Belt-Hydraulic-Pump/p/AXE90320"
local orbis = "https://www.claas.com/en-ca/agricultural-machinery/forage-harvesters/orbis"
local claasPickup = "https://www.claas.com/en-ie/agricultural-machinery/forage-harvesters/pickup"
local geringhoff = "https://www.geringhoff.com/landing-page/geringhoff-heads"
local northStar = "https://agrotechnik.com.ua/catalog/geringhoff/NorthStarOpManual.pdf"
local xDisc = "https://media.kubota.io/uploads/X_Disc.pdf"

-- Continuous demand on the narrower auger platforms is the reel only.
register({kind = "auger", hasHydraulicDrive = true, hasJoints = true, gearOilLiters = 2},
    true, true, 16, 20, {3.20, 0.55, -0.33}, {game}, "claas/vario620/vario620")
register({kind = "auger", hasHydraulicDrive = true, hasJoints = true, flex = true},
    true, true, 18, 18, {3.94, 0.54, -0.63}, {game},
    "caseIH/terraFlex3020/terraFlex3020", "newHolland/superFlex25/superFlex25")
register({kind = "auger", hasHydraulicDrive = true, hasJoints = true, flex = true},
    true, true, 20, 20, {2.70, 0.43, -0.86}, {game},
    "caseIH/terraFlex3050_28/terraFlex3050_28", "newHolland/varifeed28/varifeed28")
register({kind = "auger", hasHydraulicDrive = true, hasJoints = true, hasChains = true, chainDrive = true},
    true, true, 18, 18, "outerReel", {game},
    "masseyFerguson/freeFlow25FT/freeFlow25FT", "fendt/freeFlow25FT/freeFlow25FT")
register({kind = "auger", hasHydraulicDrive = true, hasJoints = true, hasChains = true, chainDrive = true},
    true, true, 15, 16, {-3.14, 0.50, -0.88}, {game}, "masseyFerguson/mf8570Header/mf8570Header")

register({kind = "draper", hasHydraulicDrive = true, hasJoints = true, flex = true, beltMonitor = true},
    true, true, 38, 22, "reel", {game, convio}, "claas/convioFlex1080/convioFlex1080")
register({kind = "draper", hasHydraulicDrive = true, hasJoints = true, flex = true, beltMonitor = true},
    true, true, 44, 24, "reel", {game, convio}, "claas/convioFlex1380/convioFlex1380")
register({kind = "draper", hasHydraulicDrive = true, hasJoints = true, flex = true},
    true, true, 24, 22, {5.54, 0.92, -0.75}, {game}, "johnDeere/headerRD35F/headerRD35F")
-- The hinged Deere's mechanically driven side-belt pump is excluded from
-- combine demand. The combine still supplies reel and suspension circuits.
register({kind = "draper", hasHydraulicDrive = true, hasJoints = true, flex = true},
    true, true, 26, 22, {3.85, 0.98, -0.62}, {game, jdHydraulic}, "johnDeere/headerHD45X/headerHD45X")
register({kind = "draper", hasHydraulicDrive = true, hasJoints = true, flex = true},
    true, true, 26, 22, {2.31, 0.69, -1.43}, {game, jdHydraulic}, "johnDeere/headerHD50F/headerHD50F")
-- FD2 reel drive and cylinders get oil from the combine. The knife and draper
-- motors have their own pump, 95 l trans-hydraulic oil reservoir and replaceable filter.
-- The grouped hose fault represents the draper lines. The cylinder fault
-- represents the reel adjustment branch supplied by the combine.
register({kind = "draper", hasHydraulicDrive = true, hasOwnHydraulicDrive = true, hasJoints = true,
    hydraulicLinesUseOwnCircuit = true,
    flex = true, gearOilLiters = 6, hydraulicOilLiters = 95, hydraulicOilType = "utto", hasHydraulicFilter = true},
    true, true, 27, 24, "drumLeftRot", {game, macDon, fd2Fluids}, "macDon/fd250/fd250", "caseIH/fd250/fd250",
    "newHolland/fd250/fd250", "newHolland/fd250/fd250GoldEdition")

-- Folding corn heads use the fixed drive support on the centre section.
-- Rigid heads use the outer roller bearing.
register({kind = "corn", rows = 8, gearOilLiters = 16, highCut = true},
    true, true, nil, 20, {1.55, 0.50, -1.14}, {game}, "capello/diamant8/diamant8")
register({kind = "corn", rows = 8, gearOilLiters = 12, highCut = true},
    false, false, nil, nil, {3.04, 1.30, -0.50}, {game}, "caseIH/header4408/header4408", "newHolland/cr980_830/cr980_830")
register({kind = "corn", rows = 18, gearOilLiters = 25, highCut = true},
    false, false, nil, nil, {5.04, 1.13, -0.62}, {game},
    "caseIH/header4418N/header4418N", "newHolland/cr980_1830/cr980_1830")
register({kind = "corn", rows = 16, gearOilLiters = 24, highCut = true},
    true, true, nil, 24, {2.96, 0.83, -1.31}, {game}, "johnDeere/headerC16F/headerC16F")
register({kind = "corn", rows = 12, gearOilLiters = 26, hasChains = true, chainDrive = true, highCut = true},
    true, true, nil, 24, {2.10, 0.61, -1.19}, {game, geringhoff, northStar}, "geringhoff/northStar1230FB/northStar1230FB")
register({kind = "corn", rows = 18, gearOilLiters = 38, hasChains = true, chainDrive = true, highCut = true},
    false, false, nil, nil, {6.82, 1.16, -0.01}, {game, geringhoff, northStar}, "geringhoff/northStar1830/northStar1830")

register({kind = "sorghum", rows = 16, gearOilLiters = 12, highCut = true},
    false, false, nil, nil, {5.94, 0.46, 0.14}, {game, geringhoff}, "geringhoff/miloStar1630/miloStar1630")
register({kind = "sunflower", gearOilLiters = 6, highCut = true},
    false, false, nil, nil, {5.90, 0.54, -0.88}, {game, geringhoff}, "geringhoff/sunLite40/sunLite40")

-- Drum/disc heads are mechanically driven. Hydraulic hoses on a folding
-- model carry intermittent flow to adjustment cylinders.
register({kind = "rotary", gearOilLiters = 24},
    true, true, nil, 22, {0.78, 0.55, -0.68}, {game, orbis}, "claas/orbis900/orbis900")
register({kind = "rotary", gearOilLiters = 15},
    true, true, nil, 20, {1.18, 0.39, -0.71}, {game},
    "kemper/plus345/plus345", "kemper/plus345/plus345_johnDeere", "kemper/plus345/plus345_newHolland")
register({kind = "rotary", gearOilLiters = 18},
    true, true, nil, 20, {0.77, 1.09, -0.30}, {game},
    "kemper/plus360/plus360", "kemper/plus360/plus360_johnDeere", "kemper/plus360/plus360_newHolland")
register({kind = "rotary", gearOilLiters = 22},
    true, true, nil, 22, {0.77, 0.68, -0.44}, {game},
    "kemper/plus375/plus375", "kemper/plus375/plus375_johnDeere", "kemper/plus375/plus375_newHolland")
register({kind = "rotary", gearOilLiters = 26},
    true, true, nil, 24, {1.20, 0.55, -0.19}, {game},
    "kemper/plus390/plus390", "kemper/plus390/plus390_johnDeere", "kemper/plus390/plus390_newHolland")
register({kind = "rotary", gearOilLiters = 24},
    true, true, nil, 24, {0.80, 0.88, -0.11}, {game}, "krone/collect900_3/collect900_3")

-- The CLAAS pickup's optional independently driven reel is supported by
-- compatible JAGUARs. The in-game configuration exposes a single drive;
-- automatic chain lubrication has no manual service.
register({kind = "pickup", gearOilLiters = 3},
    true, true, nil, 16, {1.46, 1.02, -0.04}, {game, claasPickup}, "claas/pickUp300/pickUp300")
register({kind = "pickup", hasChains = true, chainDrive = true, gearOilLiters = 3},
    true, true, nil, 16, {1.44, 0.82, -0.18}, {game}, "kemper/n3003/n3003", "johnDeere/header639/header639")
register({kind = "pickup", gearOilLiters = 3},
    true, true, nil, 16, {1.43, 0.93, -0.10}, {game}, "krone/easyFlow300S/easyFlow300S")
register({kind = "disc", gearOilLiters = 7},
    true, true, nil, 16, {2.45, 0.55, 0.42}, {game}, "claas/directDisc500/directDisc500")
register({kind = "disc", gearOilLiters = 8, hasChains = true, chainDrive = true},
    false, false, nil, nil, {2.93, 0.40, 0.18}, {game, xDisc}, "krone/xDisc620/xDisc620")
register({kind = "poplar", gearOilLiters = 4},
    false, false, nil, nil, {1.15, 0.42, -1.09}, {game}, "newHolland/fb130/fb130")

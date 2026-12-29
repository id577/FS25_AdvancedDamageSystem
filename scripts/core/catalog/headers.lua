-- ==========================================================
--       CATALOG: DETACHABLE HARVEST HEADERS AND CARTS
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

-- ==========================================================
--         MODHUB HEADERS AND CARTS WITH MODEL YEARS ONLY
-- ==========================================================

-- A matching year does not imply the same drive, service points or oil capacity.
-- Group only XMLs from the same pack with a shared source and model year.
local function registerYear(year, modId, evidence, ...)
    local entry = {
        features = {year = year},
        references = {
            "ModHub " .. modId .. ": https://www.farming-simulator.com/mod.php?mod_id=" .. modId .. "&title=fs2025",
            "Year: " .. evidence
        }
    }
    for i = 1, select("#", ...) do
        vehicles[select(i, ...)] = entry
    end
end

local airFlex = {
    features = {year = 2026},
    variants = {
        {configurations = {design = 2}, features = {year = 2025}},
        {configurations = {design = 3}, features = {year = 2024}},
        {configurations = {design = 4}, features = {year = 2023}},
        {configurations = {design = 5}, features = {year = 2022}},
        {configurations = {design = 6}, features = {year = 2021}},
        {configurations = {design = 7}, features = {year = 2020}},
        {configurations = {design = 8}, features = {year = 2019}}
    },
    references = {
        "ModHub 377704: https://www.farming-simulator.com/mod.php?mod_id=377704&title=fs2025",
        "Year: The XML lists model years from 2026 to 2019 in descending design order."
    }
}
vehicles["FS25_AirFlex_Series:AF225.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF230.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF236.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF240.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF245.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF250.xml"] = airFlex
vehicles["FS25_AirFlex_Series:AF260.xml"] = airFlex

registerYear(2019, 377704,
    "The dedicated two-part AirFLEX cart uses the first model year offered by the compatible 200 Series heads.",
    "FS25_AirFlex_Series:cart.xml",
    "FS25_AirFlex_Series:cart_back.xml",
    "FS25_AirFlex_Series:cart_front.xml")

registerYear(1976, 347324,
    "The Gigant heads and carts use the Z061 series year given by the author in z061.xml.",
    "FS25_BizonGigant:BizonTrailer5.xml",
    "FS25_BizonGigant:BizonTrailer6.xml",
    "FS25_BizonGigant:Heder5m.xml",
    "FS25_BizonGigant:Heder6m.xml",
    "FS25_BizonGigant:HederPickUp.xml")

registerYear(1979, 376312,
    "Representative year of a documented Z056 with a 4.2 m header cart. https://sprzedajemy.pl/bizon-z056-super-wozek-w-calosci-lub-na-czesci-sobotka-kolonia-4-e30984-nr68240718",
    "FS25_BizonHeaderTrailers:wozek.xml")

registerYear(1976, 364388,
    "Original Z056 header follows the 1976 Bizon Super production series. https://www.modr.mazowsze.pl/images/archiwum_wies_mazowiecka/2018/Wies_Mazowiecka_10_2018.pdf#page=20",
    "FS25_BizonZ056:xml/z056Header.xml")

registerYear(1976, 366781,
    "Original Z056 header follows the 1976 Bizon Super production series. https://www.modr.mazowsze.pl/images/archiwum_wies_mazowiecka/2018/Wies_Mazowiecka_10_2018.pdf#page=20",
    "FS25_Bizon_z056:z056Header.xml")

registerYear(2017, 376436,
    "Matching model in Vehicle Years 1.0.0.6: base_data_vehicles_claas_vario620_vario620.xml (cart dated by its head).",
    "FS25_CLAAS_EVION_Pack:VARIO_620_Trailer/VARIO_620_Trailer.xml")

registerYear(2017, 376436,
    "Same 6 m CORIO 875 FC as Vehicle Years 1.0.0.6 data/FS25_claas_corio875FC_data_corio875FC.xml",
    "FS25_CLAAS_EVION_Pack:corio875FC/corio875FC.xml")

registerYear(2017, 376436,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_vario620_vario620.xml",
    "FS25_CLAAS_EVION_Pack:vario620.xml")

registerYear(2019, 368149,
    "Profi dates sales of this generation of ORBIS 750 to 2019 https://www.profi.co.uk/test-centre/claas-orbis-750-header-whole-crop-silage-not-just-big/",
    "FS25_CLAAS_Orbis_750:orbis750.xml")

registerYear(2016, 367737,
    "Representative year from the 2016 Capello brochure listing Spartan 610 https://www.korbanek.pl/sites/default/files/wysiwyg/prospekty/Capello/capello-bro-spartan-en-2016_web.pdf#page=3",
    "FS25_Capello_Spartan_610:spartan610.xml")

local terraFlex3020 = {
    features = {year = 2011},
    variants = {
        {configurations = {design = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 355997: https://www.farming-simulator.com/mod.php?mod_id=355997&title=fs2025",
        "Year: The 3020 design selector lists 2011-2020 and 2021-2026. Each range uses its first model year."
    }
}
vehicles["FS25_CaseIH_3020:terraFlex3020_20.xml"] = terraFlex3020
vehicles["FS25_CaseIH_3020:terraFlex3020_25.xml"] = terraFlex3020
vehicles["FS25_CaseIH_3020:terraFlex3020_30.xml"] = terraFlex3020
vehicles["FS25_CaseIH_3020:terraFlex3020_35.xml"] = terraFlex3020

vehicles["FS25_CaseIH_4400F:4408F.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {design = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 362701: https://www.farming-simulator.com/mod.php?mod_id=362701&title=fs2025",
        "Year: The design selector starts at 2014-2020. Later choices start at 2021. The stripe selector is independent."
    }
}

vehicles["FS25_CaseIH_4400F:4412F.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {design = 2}, features = {year = 2021}},
        {configurations = {design = 3}, features = {year = 2021}}
    },
    references = {
        "ModHub 362701: https://www.farming-simulator.com/mod.php?mod_id=362701&title=fs2025",
        "Year: The design selector starts at 2014-2020. Later choices start at 2021. The stripe selector is independent."
    }
}

registerYear(2014, 362701,
    "CNH MY2014 launch includes 12-row 980CF: https://media.cnh.com/north-america/new-holland-agriculture/new-holland-introduces-new-corn-heads-and-cornrower-attachment-for-model-year-2014/s/8c674fed-393e-4465-a550-7b580f3e421a",
    "FS25_CaseIH_4400F:980CF12.xml")

registerYear(2015, 362701,
    "CNH parts catalog starts the 980CF-830 in Feb 2015: https://www.messicks.com/catalogs/new-holland/980cf-830-corn-header-02-15-07-17/05-service-maintenance/05-100-04-07-05-100-04-07-maintenance-parts-auger-drive-tech-type-980cf-830",
    "FS25_CaseIH_4400F:980CF8.xml")

registerYear(2006, 355344,
    "Profi reports testing CONSPEED 12-75 C in May 2006: https://www.profi.de/dl/1/b/6/e/a/e/139590822_e5559b5bab.pdf#page=7",
    "FS25_ClaasConSpeed:conspeed1275.xml")

registerYear(2001, 355344,
    "Mod folds like the 6-75 FC. Earliest documented matching model year: https://www.tractorhouse.li/auflistungen/zum-verkauf/claas/erntevorsaetze-erntemaschinen/1115",
    "FS25_ClaasConSpeed:conspeed675.xml")

registerYear(2001, 355344,
    "Mod folds like the 8-75 FC. Profi reports testing it in Sep 2001: https://www.profi.de/dl/1/b/6/e/a/e/139590822_e5559b5bab.pdf#page=7",
    "FS25_ClaasConSpeed:conspeed875.xml")

registerYear(2001, 355344,
    "The dedicated transport frame follows the original CONSPEED 8-75 FC generation. https://www.profi.de/dl/1/b/6/e/a/e/139590822_e5559b5bab.pdf#page=7",
    "FS25_ClaasConSpeed:speedtrailer.xml")

registerYear(2012, 355344,
    "Documented build year of a SUNSPEED 12-75. https://agroline.com/-/sale/sunflower-headers/Claas/SUNSPEED-12-75--25040817065437273000",
    "FS25_ClaasConSpeed:sunspeed1275.xml")

registerYear(2015, 355344,
    "CLAAS added the eight-row SUNSPEED 8-75 in 2015. https://maquinac.com/2016/01/claas-renueva-exportaciones-de-cabezales-desde-argentina/",
    "FS25_ClaasConSpeed:sunspeed875.xml")

registerYear(2011, 355345,
    "Representative year for the first Lexion 600/700 generation with the older VARIO heads and matching trailers. https://www.koneviesti.fi/en/konedata/puimurit/claas/claas-lexion-620-670-2010",
    "FS25_ClaasLexion600700:trailerA.xml",
    "FS25_ClaasLexion600700:trailerB.xml",
    "FS25_ClaasLexion600700:v1050.xml",
    "FS25_ClaasLexion600700:v660.xml",
    "FS25_ClaasLexion600700:v750.xml",
    "FS25_ClaasLexion600700:v900.xml")

registerYear(2015, 373750,
    "Compact VARIO 680 generation introduced in 2015, also used for the 680/770 cart. https://press.lectura.de/de/article/praezision-und-innovation-im-kompakten-format/22466",
    "FS25_ClaasLexion600700gen2:trailerA.xml",
    "FS25_ClaasLexion600700gen2:v680.xml")

registerYear(2015, 373750,
    "VARIO 930 shown at SIMA 2015. The shared cart uses its smallest compatible head. https://umatec-ju.ch/actualites/news/sima-2015---medaille-d-or-et-mention-speciale-pour-claas/502546",
    "FS25_ClaasLexion600700gen2:trailerB.xml",
    "FS25_ClaasLexion600700gen2:v930.xml")

registerYear(2017, 373750,
    "Updated VARIO 1080 and 1230 for the 2017 season. https://lectura.press/en/article/claas-vario-1230-and-1080-cutterbars-with-enhanced-features/31758",
    "FS25_ClaasLexion600700gen2:v1080.xml",
    "FS25_ClaasLexion600700gen2:v1230.xml")

registerYear(2015, 373750,
    "VARIO 770 shown at SIMA 2015. https://umatec-ju.ch/actualites/news/sima-2015---medaille-d-or-et-mention-speciale-pour-claas/502546",
    "FS25_ClaasLexion600700gen2:v770.xml")

registerYear(2015, 379125,
    "VARIO 930 shown at SIMA 2015. The shared cart uses its smallest compatible head. https://umatec-ju.ch/actualites/news/sima-2015---medaille-d-or-et-mention-speciale-pour-claas/502546",
    "FS25_ClaasLexion700US:trailerus.xml",
    "FS25_ClaasLexion700US:v930.xml")

registerYear(2017, 379125,
    "Updated VARIO 1080 and 1230 for the 2017 season. https://lectura.press/en/article/claas-vario-1230-and-1080-cutterbars-with-enhanced-features/31758",
    "FS25_ClaasLexion700US:v1080.xml",
    "FS25_ClaasLexion700US:v1230.xml")

registerYear(2019, 327465,
    "Profi dates sales of this generation of ORBIS 750 to 2019 https://www.profi.co.uk/test-centre/claas-orbis-750-header-whole-crop-silage-not-just-big/",
    "FS25_ClaasPack:orbis_750/orbis750.xml")

registerYear(2017, 327465,
    "Vehicle Years 1.0.0.6 data/FS25_ClaasPack_orbis900_orbis900.xml",
    "FS25_ClaasPack:orbis_900/orbis900.xml")

registerYear(2017, 367559,
    "Same 6 m CORIO 875 FC as Vehicle Years 1.0.0.6 data/FS25_claas_corio875FC_data_corio875FC.xml",
    "FS25_ClaasTucano550_580:corio875FC.xml")

registerYear(2015, 367559,
    "VARIO 770 head generation shown at SIMA 2015, also used for its cart. https://umatec-ju.ch/actualites/news/sima-2015---medaille-d-or-et-mention-speciale-pour-claas/502546",
    "FS25_ClaasTucano550_580:vario770.xml",
    "FS25_ClaasTucano550_580:vario770Trailer.xml")

registerYear(2021, 371795,
    "Documented production year of a six-row Colombo C600 peanut inverter. https://www.auctionvalues.com/listings/colombo-farm-equipment-auction-results-in-hoover-alabama/?Category=464&City=HOOVER&ListingType=Auction+Results&Manufacturer=COLOMBO&ScopeCategoryIDs=464&State=ALABAMA",
    "FS25_ColomboC600:C600.xml")

registerYear(2017, 371984,
    "The dedicated peanut pickup follows the Avanti C410 platform launched in South America in 2017. https://www.deere.com/international/en/stories/power-connect/propelling-into-new-markets/",
    "FS25_Colombo_AvantiC410:plataformaAmendoim.xml")

registerYear(2010, 358818,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_newHolland_fb130_fb130.xml",
    "FS25_FB130Universal:fb130.xml")

registerYear(2017, 358775,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_comfortSupportWheel_comfortSupportWheel.xml",
    "FS25_FendtForageHeaders:comfortSupportWheel/comfortSupportWheel.xml")

registerYear(2020, 358775,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_n3003_n3003.xml",
    "FS25_FendtForageHeaders:n3003/n3003.xml")

registerYear(2019, 358775,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus360_plus360.xml",
    "FS25_FendtForageHeaders:plus360/plus360.xml")

registerYear(2019, 358775,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus375_plus375.xml",
    "FS25_FendtForageHeaders:plus375/plus375.xml")

registerYear(2019, 358775,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus390_plus390.xml",
    "FS25_FendtForageHeaders:plus390/plus390.xml")

registerYear(2022, 367263,
    "Representative year from Fimaks product brochure distributed by O&J Tractors by May 2022 https://www.onjtractors.com/wp-content/uploads/2022/05/product-range.pdf#page=12",
    "FS25_FimaksBigDrum3000:bigdrum3000.xml")

registerYear(2014, 345989,
    "Representative year from the Fimaks video showing the exact Double Chop 1500 in August 2014 https://www.youtube.com/watch?v=YLlVg4as-dk",
    "FS25_FimaksDC1500:DC1500.xml")

registerYear(1985, 375271,
    "Representative year of a documented Serigstad FS 134 https://www.finn.no/mobility/item/476451979",
    "FS25_ForageHarvesterPack:xml/fs134.xml")

registerYear(2007, 375271,
    "Representative year from the 2007 Serigstad declaration covering both compatible draw frames, including HMV for the Vossakasso https://serigstad.no/uploads/h8K6nPAS/01-Instruksjonsbok_FS134__MK1340_20170201_LowQ.pdf#page=2",
    "FS25_ForageHarvesterPack:xml/fs134Frame.xml")

registerYear(1990, 375271,
    "Representative year of a documented Serigstad MK 1340 https://www.finn.no/mobility/item/479808290",
    "FS25_ForageHarvesterPack:xml/mk1340.xml")

registerYear(1978, 364509,
    "The 6.7 m grain head and matching transport cart follow the E 516 production series in the DDR register. https://www.ddr-landmaschinen.de/fahrzeugseiten/geraeteliste89.htm",
    "FS25_Fortschritt_E516:E516_Trailer.xml",
    "FS25_Fortschritt_E516:E536.xml")

registerYear(1984, 364509,
    "NA-670 sunflower adapters listed with E 516 machines in a 1984 Hungarian newspaper. https://epa.oszk.hu/05500/05561/08416/pdf/EPA05561_hajdu_bihari_naplo_1984_083.pdf#page=6",
    "FS25_Fortschritt_E516:Na670.xml")

registerYear(1981, 364509,
    "Period article documents the exact Hungarian-built FKA-602 on E516 by April 1981: https://440ejournals.uni-hohenheim.de/index.php/agrartechnik/article/download/1517/1287/0#page=2",
    "FS25_Fortschritt_E516:fka602.xml")

registerYear(2008, 350956,
    "Geringhoff North Star operating instructions edition 0408 documents six-row folding heads: https://agrotechnik.com.ua/catalog/geringhoff/NorthStarOpManual.pdf#page=16 and the PN 630F is the 30-inch version: https://www.generalimp.com/userdocs/documents/geringhoffnorthstar.pdf#page=4",
    "FS25_Geringhoff_Northstar:northStar630F.xml")

registerYear(2008, 350956,
    "Earliest documented build found for the exact NorthStar NS830F folding model: https://www.auctionvalues.com/listings/geringhoff-ns830f-equipment-auction-results-in-mansfield-ohio/?City=MANSFIELD&ListingType=Auction+Results&Manufacturer=GERINGHOFF&Model=NS830F&State=OHIO",
    "FS25_Geringhoff_Northstar:northStar830F.xml")

registerYear(2016, 372393,
    "Shop model year, confirmed by Deere launch: https://www.machinefinder.com/ww/en-US/articles/john-deere-reveals-2016-agriculture-turf-and-farm-products-2770",
    "FS25_JD_612FC:612FC.xml")

registerYear(2020, 372393,
    "Shop model year, confirmed by factory delivery in March 2020: https://thefarmerslife.com/a-corn-head-that-folds/",
    "FS25_JD_612FC:712FC.xml")

registerYear(2019, 374342,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus390_plus390_johnDeere.xml",
    "FS25_JD_9000Series:plus390.xml")

registerYear(2019, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_johnDeere_header639_header639.xml",
    "FS25_JohnDeere_KemperPack:639_Premium/639_Premium.xml")

registerYear(2017, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_comfortSupportWheel_comfortSupportWheel.xml",
    "FS25_JohnDeere_KemperPack:comfortSupportWheel/comfortSupportWheel.xml")

registerYear(2019, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus345_plus345_johnDeere.xml",
    "FS25_JohnDeere_KemperPack:plus345/plus345.xml")

registerYear(2019, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus360_plus360_johnDeere.xml",
    "FS25_JohnDeere_KemperPack:plus360/plus360.xml")

registerYear(2019, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus375_plus375_johnDeere.xml",
    "FS25_JohnDeere_KemperPack:plus375/plus375.xml")

registerYear(2019, 348879,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus390_plus390_johnDeere.xml",
    "FS25_JohnDeere_KemperPack:plus390/plus390.xml")

registerYear(2021, 374142,
    "Same John Deere C16F as Vehicle Years 1.0.0.6 data/base_data_vehicles_johnDeere_headerC16F_headerC16F.xml",
    "FS25_JohnDeere_S7_Pack:C16/headerC16F.xml")

registerYear(2019, 374142,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_johnDeere_headerHD45X_headerHD45X.xml",
    "FS25_JohnDeere_S7_Pack:HD45/headerHD45X.xml")

registerYear(2022, 374142,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_johnDeere_headerHD50F_headerHD50F.xml",
    "FS25_JohnDeere_S7_Pack:HD50/headerHD50F.xml")

registerYear(2022, 374142,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_johnDeere_headerRD35F_headerRD35F.xml",
    "FS25_JohnDeere_S7_Pack:headerRD35F.xml")

registerYear(2017, 379807,
    "Franco Fabril Evolution line marketed at Expoagro 2017, with these five 52.5 cm configurations and matched transport carts: https://www.expoagro.com.ar/wp-content/uploads/Guia-expo-2017.pdf#page=86 and https://maquinac.com/productos/cabezal-maicero-franco-fabril-evolution/",
    "FS25_LizardEvolutionPack_MFS:LizardEvolution14.xml",
    "FS25_LizardEvolutionPack_MFS:LizardEvolution16.xml",
    "FS25_LizardEvolutionPack_MFS:LizardEvolution18.xml",
    "FS25_LizardEvolutionPack_MFS:LizardEvolution20.xml",
    "FS25_LizardEvolutionPack_MFS:LizardEvolution22.xml",
    "FS25_LizardEvolutionPack_MFS:Trailer14.xml",
    "FS25_LizardEvolutionPack_MFS:Trailer16.xml",
    "FS25_LizardEvolutionPack_MFS:Trailer18.xml",
    "FS25_LizardEvolutionPack_MFS:Trailer20.xml",
    "FS25_LizardEvolutionPack_MFS:Trailer22.xml")

registerYear(2003, 363413,
    "MacDon lists the 974 Flex-Draper for 2003-2006. https://m2d2.macdon.com/uploads/images/M2D2-Landing-Page/Documents/MacDon-2023-Parts_Guide_EN_v20230913.pdf#page=56",
    "FS25_MacDon974:794_30ft.xml",
    "FS25_MacDon974:794_36ft.xml")

registerYear(2024, 357791,
    "Earliest documented exact 16R30FC folding/chopping model: https://www.marketbook.qc.ca/referencement/en-vente/230175771/2024-maya-america-16r30fc-cueilleur-accessoire-moissonneuse-moissonneuses",
    "FS25_Maya_Cornquest_16R30FC:xml/Maya_Cornquest.xml")

registerYear(2020, 344578,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_n3003_n3003.xml",
    "FS25_NH_FR:n3003.xml")

registerYear(2013, 344578,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus390_plus390_newHolland.xml",
    "FS25_NH_FR:plus390.xml")

registerYear(1990, 368962,
    "CNH parts catalog starts the New Holland 345W pickup in January 1990 https://www.mycnhstore.com/es/es/newhollandag/equipo-de-forraje/cabezales/eubc40hea002pick-up/cn/EU_B_C_40_HEA_002_PICK-UP",
    "FS25_NH_FX:345W.xml")

registerYear(2000, 368962,
    "CNH DC510 direct-cut header parts catalog starts May 2000 https://www.mycnhstore.com/au/en/newhollandag/eu/forage-equipment/self-propelled-forage-harvester/eubc74sel552fxseries/self-propelled-forage-harvester/general/cn/9A07AD4F-E6BE-E111-9FCE-005056875BD6_00_GENERAL",
    "FS25_NH_FX:dc510.xml")

registerYear(2000, 368962,
    "Original RI450 corn header serial range starts in September 2000 https://www.messicks.com/parts/new-holland/89840045",
    "FS25_NH_FX:ri450.xml")

registerYear(1981, 353998,
    "New Holland 824 parts catalog starts July 1981 https://www.messicks.com/catalogs/new-holland/824-nh-row-crop-unit-07-81-12-13",
    "FS25_NewHolland900ChopperPack:NewHolland824CornHead.xml")

registerYear(1977, 353998,
    "New Holland 890A auger base catalog starts July 1977 https://www.messicks.com/parts/new-holland/579357",
    "FS25_NewHolland900ChopperPack:NewHolland890AHayHead.xml")

registerYear(1988, 306118,
    "Matching model in Vehicle Years 1.0.0.6 data/FS25_NewHollandTX32_tx32Header_tx32Header.xml",
    "FS25_NewHollandTX32:tx32Header/tx32Header_4_5m.xml")

registerYear(1988, 306118,
    "Matching model in Vehicle Years 1.0.0.6 data/FS25_NewHollandTX32_tx32Trailer_tx32Trailer.xml",
    "FS25_NewHollandTX32:tx32Trailer/tx32Trailer_4_5m.xml")

registerYear(2013, 360819,
    "New Holland 740CF Super Flex service manual 47627581, October 2013. https://www.manualslib.com/manual/3391404/New-Holland-Super-Flex-740cf.html",
    "FS25_NewHolland_740CF:740CF_20.xml",
    "FS25_NewHolland_740CF:740CF_25.xml",
    "FS25_NewHolland_740CF:740CF_30.xml",
    "FS25_NewHolland_740CF:740CF_35.xml")

registerYear(2014, 368844,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_newHolland_superFlex25_superFlex25.xml",
    "FS25_NewhollandNewHeaders:terraFlex3020.xml")

registerYear(2009, 368844,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_newHolland_varifeed28_varifeed28.xml",
    "FS25_NewhollandNewHeaders:terraFlex3050_28.xml")

registerYear(1985, 375270,
    "Representative year of a documented Serigstad FS 134 https://www.finn.no/mobility/item/476451979",
    "FS25_NorwegianForageHarvesterPack:xml/fs134.xml")

registerYear(2007, 375270,
    "Representative year from the 2007 Serigstad declaration covering both compatible draw frames, including HMV for the Vossakasso https://serigstad.no/uploads/h8K6nPAS/01-Instruksjonsbok_FS134__MK1340_20170201_LowQ.pdf#page=2",
    "FS25_NorwegianForageHarvesterPack:xml/fs134Frame.xml")

registerYear(1990, 375270,
    "Representative year of a documented Serigstad MK 1340 https://www.finn.no/mobility/item/479808290",
    "FS25_NorwegianForageHarvesterPack:xml/mk1340.xml")

registerYear(2017, 310795,
    "Same 6 m CORIO 875 FC as Vehicle Years 1.0.0.6 data/FS25_claas_corio875FC_data_corio875FC.xml",
    "FS25_Pack_Claas_Evion410_450:corio875FC.xml")

registerYear(2017, 338243,
    "Same 6 m CORIO 875 FC as Vehicle Years 1.0.0.6 data/FS25_claas_corio875FC_data_corio875FC.xml",
    "FS25_Pack_Claas_Evion_410_450_Montana:corio875FC.xml")

registerYear(1984, 374446,
    "Representative year from a contemporary Slovenian newspaper advertising an exact SIP SK 80 as factory new https://arhiv.gorenjskiglas.si/digitar/15908610_1984_71_L.pdf#page=14",
    "FS25_Sip_SK80:Sip.xml")

registerYear(2000, 356175,
    "Earliest documented build of the SLC 205 located. a 2000 unit with a later row-spacing conversion: https://www.trucadao.com.br/plataforma/slc/pr/milho--7/99556",
    "FS25_SlcJohnDeere1175:slc205.xml")

registerYear(2002, 356175,
    "SLC 316 and 319 platforms are listed together in the 2002 INA application catalogue. https://novaeverest.com.br/site/wp-content/uploads/2020/01/catalogo-ina.pdf#page=81",
    "FS25_SlcJohnDeere1175:slc316.xml",
    "FS25_SlcJohnDeere1175:slc319.xml")

registerYear(2025, 360789,
    "Stara Bravissima launched at Expointer 2025: https://wmmaquinas.stara.com.br/acontece-na-regiao/noticias/wm-maquinas-leva-inovacao-e-tecnologia-ao-wintershow-2025",
    "FS25_Stara_Bravissima:StaraBravissima.xml")

registerYear(2019, 338705,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_convioFlex1380_convioFlex1380.xml",
    "FS25_Titan_Harvesterpack:xml/convioFlex1380.xml")

registerYear(2022, 338705,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_macDon_fd250_fd250.xml",
    "FS25_Titan_Harvesterpack:xml/fd250.xml")

registerYear(2019, 338705,
    "Same NorthStar 1230 FB as Vehicle Years 1.0.0.6 data/base_data_vehicles_geringhoff_northStar1230FB_northStar1230FB.xml",
    "FS25_Titan_Harvesterpack:xml/northStar1230FB.xml")

registerYear(2019, 338705,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_plus390_plus390.xml",
    "FS25_Titan_Harvesterpack:xml/plus390.xml")

registerYear(2011, 346500,
    "Representative year for the 20 ft header sold as 420F, from the April 2011 BC4500 brochure. https://pdfcoffee.com/valtra-bc4500-pdf-free.html",
    "FS25_ValtraBc4500:valtra520F.xml")

registerYear(1992, 373932,
    "Matching model in Vehicle Years 1.0.0.6 data/FS25_caseIHAxialFlowSeries_caseIH1030_caseIH1030Cutter.xml",
    "FS25_caseIH1660:caseIH1030Cutter.xml")

registerYear(2019, 364916,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_convioFlex1380_convioFlex1380.xml",
    "FS25_claasConvioFlex1380:convioFlex1380.xml")

registerYear(2017, 329608,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_convioFlex1080_convioFlex1080.xml",
    "FS25_claasConvioFlexPack:convioFlex1080.xml")

registerYear(2019, 329608,
    "Matching model in Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_convioFlex1380_convioFlex1380.xml",
    "FS25_claasConvioFlexPack:convioFlex1380.xml")

registerYear(2017, 377705,
    "Representative year for the Demco head transport family shown in May 2017. https://www.youtube.com/watch?v=d0j9Yimfe2c",
    "FS25_header_transport_trailer:big.xml",
    "FS25_header_transport_trailer:medium.xml",
    "FS25_header_transport_trailer:small.xml")

registerYear(2012, 356704,
    "Representative year for the 614R, 616R and 618R and their shared cart, from the dated Deere brochure. https://www.yumpu.com/en/document/view/4458893/john-deere-combines/18",
    "FS25_johnDeere600r:Trailer.xml",
    "FS25_johnDeere600r:header614R.xml",
    "FS25_johnDeere600r:header616R.xml",
    "FS25_johnDeere600r:header618R.xml")

registerYear(2016, 375006,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_directDisc500_directDisc500.xml",
    "FS25_multiForagePack:xml/directDisc500Evo.xml",
    "FS25_multiForagePack:xml/directDisc500Evo2.xml")

registerYear(2016, 375006,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_directDisc500Trailer_directDisc500Trailer.xml",
    "FS25_multiForagePack:xml/directDisc500TrailerEvo.xml")

registerYear(2010, 375006,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_newHolland_fb130_fb130.xml",
    "FS25_multiForagePack:xml/fb130sugarCane.xml")

registerYear(2020, 375006,
    "Vehicle Years 1.0.0.6 data/base_data_vehicles_kemper_n3003_n3003.xml",
    "FS25_multiForagePack:xml/n3003Evo.xml")

registerYear(2014, 352459,
    "Matching model in Vehicle Years 1.0.0.6 data/FS25_newHollandCR_vehicles_newHolland_superflexDraper45ft_superflexDraper45ft.xml",
    "FS25_newHollandCR_The_Collector_Edition:vehicles/caseIH/draper3162/superflexDraper45ft.xml")

registerYear(2013, 352459,
    "New Holland 980CR 18-30 shop variant matches Vehicle Years 1.0.0.6 data/base_data_vehicles_newHolland_cr980_1830_cr980_1830.xml",
    "FS25_newHollandCR_The_Collector_Edition:vehicles/caseIH/header4418N/header4418N.xml")

registerYear(2009, 352459,
    "Matching model in Vehicle Years 1.0.0.6 data/FS25_newHollandCR_vehicles_newHolland_varifeed41_varifeed41.xml",
    "FS25_newHollandCR_The_Collector_Edition:vehicles/caseIH/terraFlex3050_41/varifeed41.xml")

registerYear(2020, 377299,
    "Renamed Lizard header directly uses the base Case IH 4418 N model. Vehicle Years 1.0.0.6 data/base_data_vehicles_caseIH_header4418N_header4418N.xml",
    "FS25_valtraBC8800:CornHead.xml")

registerYear(2022, 377299,
    "Valtra 700FD launched in 2022, as documented in the August 2022 brochure. https://www.valtra.com.br/content/dam/public/valtra/pt-br/produtos/plataformas/drapper-700fd/WEB_folheto_draper7000_A4.pdf#page=2",
    "FS25_valtraBC8800:draper700.xml")

registerYear(2014, 377299,
    "The 30 ft Draper uses the BC8800 launch range of 25-40 ft platforms shown at Agrishow 2014. https://revistacultivar.com.br/noticias/especial-agrishow-valtra-amplia-familia-de-colheitadeiras-axiais-",
    "FS25_valtraBC8800:valtra600fd.xml")

registerYear(2015, 347743,
    "The six-row conversion retains the Diamant 8 root and 108 mapping IDs. Donor year from Vehicle Years 1.0.0.6 data/base_data_vehicles_capello_diamant8_diamant8.xml",
    "FS25_MultiBrand_CornHeader:CornCutter.xml")

registerYear(2011, 322428,
    "SwathDropper 760 retains the 25 ft FreeFlow root and visual nodes and 51 shared mapping IDs. Donor year from Vehicle Years 1.0.0.6 data/base_data_vehicles_masseyFerguson_freeFlow25FT_freeFlow25FT.xml",
    "FS25_tractorSwathing:xml/swathDropper760.xml")

registerYear(2019, 322428,
    "SwathDropper 1380 retains the 13.8 m CONVIO FLEX frame and 94 mapping IDs. Donor year from Vehicle Years 1.0.0.6 data/base_data_vehicles_claas_convioFlex1380_convioFlex1380.xml",
    "FS25_tractorSwathing:xml/swathDropper1380.xml")

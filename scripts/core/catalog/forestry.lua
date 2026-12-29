-- ==========================================================
--                CATALOG: FORESTRY (forestry)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Forestry harvesters, forwarders, skidder, feller buncher, excavators, material handler and similar machines
-- (plus one grape/olive harvester). boomLiftCapacityKg is the lift at the end of the crane or boom.
-- Entries marked "Claude estimate" are not manufacturer data.
local vehicles = ADS_VehicleCatalog.vehicles

-- Komatsu 951: work flow 528 l/min at 1600 rpm, 280 bar. Gross crane moment 275 kNm is not net payload; effective 2000
-- kg capacity is estimated with allowance for boom mass.
vehicles["basegame:data/vehicles/komatsu/harvester951/harvester951.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 528, reliefPressureBar = 280, boomLiftCapacityKg = 2000,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Komatsu 951, AGCO 74 LFTN-D5: https://komles.sk/maszyny/harvestery/komatsu-951",
        "Cold start: AGCO Power Stage V manual covering 74 LFTN-D5, intake air heater: https://www.scribd.com/document/966958656/855-emm-stage5",
        "Komatsu 951 manufacturer brochure: LS pumps, 528 l/min at 1600 rpm, 280 bar; common hydrostat/work return filtration: https://sumitec.ru/upload/iblock/890/8906fc93d3e34eb451d498263984456f.pdf",
        "Review estimate: 2000 kg effective boom-end load including the head, below gross 275 kNm/(9.81*10.3 m)=2722 kg ceiling; steering from work supply, common work/hydrostatic reservoir",
        "Komatsu 951 specifications: 214 kW Stage V AGCO Power diesel and articulated steering; no service-air outlet documented: https://www.komatsuforest.com/forest-machines/our-wheeled-harvesters/951",
    }
}

-- John Deere 1270G: 190+180 cc/rev LS pumps, 280 bar. Effective 560 l/min at 1600 rpm assumes 95% volumetric
-- efficiency; 1500 kg crane-end load allows for boom mass below the gross-moment limit.
vehicles["basegame:data/vehicles/johnDeere/harvester1270G/harvester1270G.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 560, reliefPressureBar = 280, boomLiftCapacityKg = 1500,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "John Deere 1270G/1470G technical data: 190+180 cc/rev, 28 MPa, CH7 gross lift moment 197 kNm: https://buchhammer-handel.com/image/data/Catalog/%D0%A5%D0%B0%D1%80%D0%B2%D0%B5%D1%81%D1%82%D0%B5%D1%80%D1%8B/John%20Deere%201270G%208W%20-%202023%20-%200h/Technical%20Data%20John%20Deere%201270G%20%2B%201470G%20-eng.pdf",
        "Review estimate: 0.370*1600*0.95=562 l/min rounded to retained 560; 1500 kg effective load including head at a representative 10 m reach, not a manufacturer load chart; circuit flags",
        "Deere G-series technical data: common-rail diesel and proportional frame steering; no service-air outlet documented: https://www.deere.com/assets/pdfs/common/products/wheeled-harvesters/wheeled-harvesters-g-series-dkhvrft4.pdf",
    }
}

-- Rottne F20D: LS work pump 270 l/min at 1500 rpm, 220 bar, oil entirely separate from transmission. RK160 crane gross
-- moment is 156 kNm, not 260.
vehicles["basegame:data/vehicles/rottne/f20D/f20D.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 270, reliefPressureBar = 220, boomLiftCapacityKg = 1200,
            ratedRpm = 1500,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Rottne F20D manufacturer sheet: 270 l/min at 1500 rpm, 3-22 MPa, work hydraulics separate from transmission, crane 156 kNm: https://dominga.lt/uploads/misko-technika/2020II/rottne-f20d-67-353-114426.pdf",
        "Review estimate: effective boom payload 1200 kg at representative 8.5 m reach, allowing for boom/grapple mass; steering shares work circuit",
        "Rottne F20D specification: Stage V Deere PowerTech PSS and hydraulic frame steering. The FS25 compressor sound is a brake template, with no service-air outlet documented: https://dominga.lt/uploads/misko-technika/2020II/rottne-f20d-67-353-114426.pdf",
    }
}

-- Ponsse Bison Active Frame: two geared-up 80 cc/rev work pumps, published 344 l/min at 1600 engine rpm; retain 350.
-- K90+/K100+ gross moment 140/160 kNm does not establish 2600 kg net payload.
vehicles["basegame:data/vehicles/ponsse/bison/bison.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 350, reliefPressureBar = 280, boomLiftCapacityKg = 1600,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Daimler OM936 cold-start injection strategy without preglow: https://carsite.co.za/the-new-medium-duty-engines-from-mercedes-benz",
        "Ponsse Bison Active Frame brochure: two 80 cc/rev working pumps, K90+/K100+ crane: https://ponsse.jp/wp-content/uploads/2024/10/bison_catalog_eng.pdf",
        "Ponsse Bison sales folder pp. 38/51: pump PTO ratios 1.28/1.41; work flow 344 l/min at 1600 engine rpm, crane gross moment 140/160 kNm: https://interexport.si/wp-content/uploads/2024/09/5Bison_AF_Sales_Folder.pdf",
        "Review estimate: retained 350 l/min differs from published 344 by less than 10%; 280 bar, 1600 kg effective payload at intermediate working reach and circuit flags; no net load chart found",
        "Ponsse Bison Active Frame brochure: Mercedes-Benz OM936 LA and articulated frame. The FS25 compressor sound is a brake template, with no service-air outlet documented: https://ponsse.jp/wp-content/uploads/2024/10/bison_catalog_eng.pdf",
    }
}

-- John Deere 843L-II: 90 cc/rev variable axial piston main pump; estimated 160 l/min at 1800 rpm. Steering is budgeted
-- from the work supply, not inferred to have a dedicated pump.
vehicles["basegame:data/vehicles/johnDeere/fellerBuncher843L/fellerBuncher843L.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 160, reliefPressureBar = 280, boomLiftCapacityKg = 3500,
            ratedRpm = 1800,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deere 843L-II engine cold-start system, glow plugs: https://www.deere.com/assets/pdfs/common/products/sync/MWFB843LIIU-843L-II-wheeled-feller-buncher.pdf#page=6",
        "John Deere 843L-II specification, 90 cc/rev variable main pump: https://www.deere.com/assets/pdfs/common/products/sync/MWFB843LIIU-843L-II-wheeled-feller-buncher.pdf",
        "Review estimate: main circuit 160 l/min at 1800 rpm (90 cc/rev gives 162 theoretical); LS control approximation, 280 bar, 3500 kg, work-fed steering and separate transmission oil; dedicated saw loop not aggregated",
        "Deere 843L-II specifications: PowerTech PSS 6.8 L common-rail diesel and hydraulic steering; no service-air outlet documented: https://www.deere.com/assets/pdfs/common/products/wheeled-feller-bunchers/mwfb843liiu-843L-ii-wheeled-feller-buncher.pdf",
    }
}

-- John Deere 848L-II: retained 145 l/min estimate is referenced to 1800 rpm, not game maximum rpm. Steering is budgeted
-- from the shared work supply.
vehicles["basegame:data/vehicles/johnDeere/series848L/series848L.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 145, reliefPressureBar = 240, boomLiftCapacityKg = 3000,
            ratedRpm = 1800,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Deere 848L-II engine cold-start system, automatic ether: https://www.deere.com/assets/pdfs/common/products/skidders/msk848liiu-848l-ii-skidder.pdf#page=6",
        "John Deere 848L-II manufacturer specification, 85 cc/rev variable axial piston main pump: https://www.deere.com/assets/pdfs/common/products/skidders/msk848liiu-848l-ii-skidder.pdf",
        "Review estimate: 0.085*1800*0.95=145 l/min at 1800 rpm, 240 bar, grapple-arm 3000 kg; work-fed steering, separate transmission oil",
        "Deere 848L-II specifications: common-rail PowerTech PSS and fully hydraulic frame steering; no service-air outlet documented: https://www.deere.com/assets/pdfs/common/products/skidders/msk848liiu-848l-ii-skidder.pdf",
    }
}

-- Volvo EC250DL: retained effective 450 l/min is close to published 2x240 l/min; 350 bar models the range between
-- normal and boost relief. Shared work/travel hydraulic reservoir.
vehicles["basegame:data/vehicles/volvo/ec250DL/ec250DL.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 450, reliefPressureBar = 350, boomLiftCapacityKg = 8000,
            ratedRpm = 1800,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Volvo EC250D inlet manifold heating element 20498227: https://www.olssonparts.com/com/en/spare-parts/engine/intake-and-exhaust/intake-components/inlet-manifold/58307/?productNumber=58307",
        "Volvo EC250D/EC300D brochure: two variable piston pumps, EC250D 2x240 l/min, implement relief 33.3/36.3 MPa: https://www.volvoce.com/-/media/volvoce/global/products/excavators/crawler-excavators/brochures/brochure_ec250d_ec300d_t3_en_30_20035491_c.pdf?v=dko1Pw",
        "Review approximation: loadSensing represents the variable-pump system; retained flow/relief differ from brochure by less than 10%; estimated ratedRpm 1800 at nominal engine operating point, boom capacity varies with radius and forestry conversion",
        "Volvo EC250D/EC300D brochure documents a compressor and an air nozzle for cleaning. ADS represents the equipped trim: https://www.volvoce.com/-/media/volvoce/global/products/excavators/crawler-excavators/brochures/brochure_ec250d-ec300d_web-for-china.pdf?v=5ptRPw",
        "Volvo EC250D/EC300D service program confirms the optional compressor has an air tank: https://fr.scribd.com/document/944864674/EC300D-Service-Program",
        "Volvo D-series product manual documents engine ECU control. ADS represents powered differential track steering as powerSteering: https://pdfcoffee.com/productmanual-ec250dtoec480d-en-il-30-20026740-a-pdf-free.html",
    }
}

-- Volvo EC380DL: retained effective 620 l/min is close to published 2x300 l/min; 350 bar approximates 353 bar
-- power-boost relief. Shared work/travel hydraulic reservoir.
vehicles["basegame:data/vehicles/volvo/ec380DL/ec380DL.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 620, reliefPressureBar = 350, boomLiftCapacityKg = 12000,
            ratedRpm = 1700,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Volvo EC380DL wiring SCH03, intake air preheater HE2501: https://es.scribd.com/document/874011977/Diagrama-de-Conexiones-SCH03",
        "Volvo EC380D/EC480D brochure: two variable piston pumps, EC380D 2x300 l/min, implement relief 32.4/35.3 MPa: https://www.volvoce.com/-/media/volvoce/global/products/excavators/crawler-excavators/brochures/brochure_ec380d_ec480d_en_30_20030338-e.pdf",
        "Review approximation: loadSensing represents the variable-pump system; retained flow/relief differ from brochure by less than 10%; estimated ratedRpm 1700 at nominal engine operating point, boom capacity varies with radius and forestry conversion",
        "Volvo EC380DL service manual identifies an E-ECU and separate hydraulic track motors. ADS represents powered differential track steering as powerSteering: https://servicemanualdownload.com/wp-content/uploads/2019/09/SM-Volvo-EC380D-L-EC380DL-Excavator.pdf",
        "Volvo EC380D parts catalog lists the compressed-air system under exhaust aftertreatment. No outlet for a cleaning hose was confirmed: https://www.scribd.com/document/583023001/Volvo-Excavator-Parts-Catalog-EC380D",
    }
}

-- Impex Hannibal T50: 340 hp tracked harvester.
vehicles["basegame:data/vehicles/impex/hannibalT50/hannibalT50.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Cold start: Cummins QSB6.7 engine manual, intake air heater: https://www.reedpumps.com/manuals/CumminsQSB4.5andQSB6.7Manual.pdf#page=37",
        "Cold start: Cummins application engineering bulletin AEB15.44, QSB grid heaters ship with the engine: https://manualplace.com/lib/cummins-diagramas-electricos-de-motores-sample.pdf#page=3",
        "Impex Hannibal T50 brochure: 340 hp Cummins QSB6.7 and tracked undercarriage; no service-air outlet documented: https://impex-forstmaschinen.de/media/attachments/2022/11/16/impex-hannibal-t50.pdf",
        "Cummins QSB6.7 engine family: electronic control and high-pressure common rail: https://www.cummins.com/en-eu/engines/products/cpak-qsb67-tier-iii",
        "ADS represents powered differential track steering as powerSteering",
    }
}

-- Sennebogen 835 G Hybrid: LS/LUDV work hydraulics 740 l/min, up to 350 bar; estimated flow reference is the 1800 rpm
-- standard engine operating point.
vehicles["basegame:data/vehicles/sennebogen/series835G/series835G.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 740, reliefPressureBar = 350, boomLiftCapacityKg = 10000,
            ratedRpm = 1800,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {engine = {electronicControl = false}}},
    },
    references = {
        "Sennebogen 835 G Hybrid brochure: 740 l/min, up to 350 bar: https://rockbird.eu/wp-content/uploads/Datenblatt_Sennebogen_835G-de.pdf",
        "Review estimate: 1800 rpm flow reference, 10000 kg boom load at intermediate reach (not maximum outreach), work-fed steering and shared hydraulic travel reservoir; real pumps are power limited",
        "Sennebogen 835 G brochure: Stage V Cummins B6.7 or 160 kW electric drive, with hydraulic steering on the wheeled chassis; no service-air outlet documented: https://www.sennebogen.com/fileadmin/8_Downloads/8_1_Umschlagmaschinen/835_G-Serie/835_G_EN.pdf",
    }
}

-- Volvo L200H High Lift: lift pump relief 200 bar, second work/steering pump 280 bar. Model uses boom-circuit pressure
-- and estimated combined effective flow 340 l/min.
vehicles["basegame:data/vehicles/volvo/l200H/l200H.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 340, reliefPressureBar = 200, boomLiftCapacityKg = 10500,
            ratedRpm = 1900,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Volvo L200H High Lift, induction air preheating: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/l200hhl/brochure_l200h_hl_stagev_en_21_20060627_d.pdf?v=BlFnPw#page=20",
        "Volvo L200H High Lift brochure: two LS work pumps, steering priority from pump 2; pump 1 20 MPa, pump 2 28 MPa: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/l200hhl/brochure_l200h_hl_t4f_en_22_20060628_d.pdf?v=DVFnPw",
        "Review estimate: total effective work flow 340 l/min at 1900 rpm, payload 10500 kg; separate transmission oil. One pressure value cannot represent both pump circuits",
        "Volvo L200H High Lift Stage V lists a factory cleaner kit with air blow gun. ADS represents the equipped trim, consistent with the H-series service-air system: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/l200hhl/brochure_l200h_hl_stagev_en_21_20060627_d.pdf?v=BlFnPw",
    }
}

-- Prinoth Leitwolf Agripower (435 hp): retain estimated work hydraulics 180 l/min, 250 bar. Published 140 cc/rev drive
-- pumps belong to track propulsion and are excluded.
vehicles["basegame:data/vehicles/prinoth/leitwolf/leitwolf.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 180, reliefPressureBar = 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Prinoth Leitwolf Agripower data sheet: Stage V diesel, closed-loop hydrostatic drive and 140 cc/rev drive pumps; no service-air outlet documented: https://bradleysmachinery.co.uk/wp-content/uploads/2023/06/bradleys-prinoth-uk-dealer-leitwolf-agripower-data-sheet-pdf-2023.pdf",
        "Review estimate: work-pump flow/type/pressure and oil separation; differential track steering does not draw steering-cylinder flow"
    }
}

-- Gregoire GL 8.6/8.4 (190/156 hp in FS25): estimated aggregate variable work supply 200 l/min, 220 bar for picking,
-- conveyors, fans and positioning; excludes propulsion.
vehicles["basegame:data/vehicles/gregoire/gl86/gl86.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 200, reliefPressureBar = 220,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Gregoire GL 8.4 and 8.6 engine specifications: https://www.gregoire.fr/en-au/products/wine/download/384_7b86f70e3ff64b202c6b0fc3d44e20ec#page=9",
        "Cold start: Deutz TCD 4.1 L4, intake heating flange W 22-05-01: https://www.scribd.com/document/981126764/DEUTZ-4-1-Workshop-Manual",
        "Cold start: Deutz TCD 6.1 L6 workshop manual, intake heating flange: https://www.scribd.com/document/816814628/FENDT-700-VarioSCR-WSM-DEUTZ-TCD-6-1-L6",
        "Poclain GL7/GL8 case study confirms distinct hydrostatic traction and work modules, not pump flow: https://poclain.com/fr/actualites/success-story-les-vendangeuses-gregoire-gl7-gl8",
        "Review estimate: variable work supply represented by loadSensing, 200 l/min at 220 bar (73 kW at relief), working-drive budget about 140 l/min leaving 60 for transients; steering/work share, common work/travel hydraulic oil; precise flow source not found",
        "Gregoire GL 8.4/8.6 data sheet: Stage V DEUTZ engines with SCR and powered steering; no service-air outlet documented: https://www.gregoire.fr/en-au/products/wine/download/384_7b86f70e3ff64b202c6b0fc3d44e20ec",
    }
}

-- Pfanzelt PM Trac III 2380/2385: standard LS operating pump 140 l/min at 210 bar; optional additional 120 l/min pump
-- is excluded. Crane capacity remains estimated.
vehicles["basegame:data/vehicles/pfanzelt/pmTraclll/pmTraclll.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, boomLiftCapacityKg = 1200,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    variants = {
        -- The crane and shield setup omits the external hose connections.
        {configurations = {attacherJoint = 1}, features = {equipment = {hasAirCompressor = false}}},
    },
    references = {
        "Cold start: Pfanzelt Pm Trac III 2380/2385 Deutz 6.1 L6: https://www.pfanzelt.com/fileadmin/redaktion/Prospekt_und_Preisliste/Englisch/Produktprogramm_2018/180830_pmtrac_daten_eng.pdf#page=1",
        "Cold start: Deutz TCD 6.1 L6 workshop manual, intake heating flange: https://www.scribd.com/document/816814628/FENDT-700-VarioSCR-WSM-DEUTZ-TCD-6-1-L6",
        "Pfanzelt-hosted PM-TRAC III 2380 4F report: standard LS pump 140 l/min at 210 bar, optional extra 120 l/min: https://www.pfanzelt.com/en/pfanzelt-in-the-press/forestrycom-pfanzelt-pm-trac-iii-2380-4f-the-all-purpose-tractor-with-extra-everything/",
        "Review estimate: crane-class load 1200 kg, separateSteeringPump and sharedTransmissionCircuit",
        "Both FS25 Pm Trac III engines use SCR and the modeled front steering linkage; the red trailer air supply is fitted in hitch configurations 2 through 4",
    }
}

-- ==========================================================
--            MODHUB HARVESTERS AND FORWARDERS
-- ==========================================================

vehicles["FS25_timberproTF840B:tf840b.xml"] = {
    features = {year = 2008},
    references = {
        "TimberPro TF840-B on ModHub: https://www.farming-simulator.com/mod.php?mod_id=357212&title=fs2025",
        "TimberPro B-series parts manual lists the TF840-B model in May 2008: https://shop.timberpro.com/PublicStore/images/pdfs/PartsBookFiles800B/UP.pdf#page=83",
    }
}

vehicles["FS25_lizardTF840B:tf840b.xml"] = {
    features = {year = 2008},
    references = {
        "Lizard TF840-B is the unbranded console version of the TimberPro mod: https://www.farming-simulator.com/mod.php?mod_id=357310&title=fs2025",
        "TimberPro B-series parts manual lists the TF840-B model in May 2008: https://shop.timberpro.com/PublicStore/images/pdfs/PartsBookFiles800B/UP.pdf#page=83",
    }
}

vehicles["FS25_komatsu911:harvester911.xml"] = {
    features = {year = 2011},
    references = {
        "Komatsu 911 on ModHub, named 911.5 (2011) by the vehicle XML: https://www.farming-simulator.com/mod.php?mod_id=364849&title=fs2025",
        "Komatsu announced the 911.5 harvester in 2011: https://www.oemoffhighway.com/engineering-manufacturing/press-release/10633071/komatsu-introduces-its-9115-harvester",
    }
}

vehicles["FS25_Impex_Hannibal_T50_MY18:hannibalT50_MY18.xml"] = {
    features = {year = 2018},
    references = {
        "Impex Hannibal T50, model year 2018 explicitly specified by the author: https://www.farming-simulator.com/mod.php?mod_id=365594&title=fs2025",
        "Impex Hannibal T50 displayed at Interforst 2018: https://www.sennebogen.com/en/news/news-press/sennebogen-presents-timber-harvesting-solutions-at-interforst-in-munich-from-18-to-22-july",
    }
}

vehicles["FS25_JD_1210G:1210G.xml"] = {
    features = {year = 2016},
    references = {
        "John Deere 1210G on ModHub: https://www.farming-simulator.com/mod.php?mod_id=373260&title=fs2025",
        "John Deere announced the 1210G in November 2016: https://lectura.press/en/article/more-power-and-torque-with-john-deere-s-g-series-mid-size-forwarders/34539",
    }
}

vehicles["FS25_l632H:l632H.xml"] = {
    features = {year = 2020},
    references = {
        "Lizard 632H skidder on ModHub: https://www.farming-simulator.com/mod.php?mod_id=362070&title=fs2025",
        "Tigercat released the 632H skidder in August 2020: https://tigercat.com/tigercat-releases-highly-anticipated-h-series-skidders/",
    }
}

-- ==========================================================
--                     MODHUB MODEL YEARS
-- ==========================================================

vehicles["FS25_JCB_8030_Excavator:JCB_8030.xml"] = {
    features = {year = 2006},
    references = {
        "ModHub 351873: https://www.farming-simulator.com/mod.php?mod_id=351873&title=fs2025",
        "Year: ModHub specifies 2006-2020 for this 8030 ZTS."
    }
}

vehicles["FS25_LiebherrLH110:liebherrLH110.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 377317: https://www.farming-simulator.com/mod.php?mod_id=377317&title=fs2025",
        "Year: The LH 110 C port handler debuted at Bauma 2016. The mod uses a gantry undercarriage. https://www.liebherr.com/en-nz/n/new-liebherr-port-material-handler-for-powerful-work-cycles-the-lh-110-c-high-rise-port-23570-5852433"
    }
}

vehicles["FS25_LiebherrR924Compact:liebherrR924Compact.xml"] = {
    features = {year = 2008},
    references = {
        "ModHub 368564: https://www.farming-simulator.com/mod.php?mod_id=368564&title=fs2025",
        "Year: The R 924 Compact was produced from 2008 to 2013. https://www.lectura-specs.com/en/model/construction-machinery/crawler-excavators-liebherr/r-924-compact-1031501"
    }
}

vehicles["FS25_LiebherrR924Compact:liebherrR924Mobile.xml"] = {
    features = {year = 2008},
    references = {
        "ModHub 368564: https://www.farming-simulator.com/mod.php?mod_id=368564&title=fs2025",
        "Year: The mod adapts the R 924 Compact to wheels. Use the original tracked model generation. https://www.lectura-specs.com/en/model/construction-machinery/crawler-excavators-liebherr/r-924-compact-1031501"
    }
}

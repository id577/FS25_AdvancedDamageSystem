-- ==========================================================
--                CATALOG: TRUCKS (trucks)                
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Road trucks: an installed trailer wet kit is assumed for the simulation; chassis type alone does not specify it.
-- Pump figures remain estimates unless a particular installation is documented. PTO drive does not imply shared oil.
-- ratedRpm defaults to game motor maximum; this approximates an unknown PTO ratio or independent electric pump.
local vehicles = ADS_VehicleCatalog.vehicles

-- Mack Anthem: assumed trailer wet kit 80 l/min, 200 bar. PTO availability establishes compatibility, not a
-- factory-fitted pump of this flow.
vehicles["basegame:data/vehicles/mack/anthem/anthem.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        components = {glowPlugSet = false},
        engine = {electronicControl = true, injectionType = "commonRail"},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Mack Anthem, GEN2 chassis wiring (12 V): https://www.macktrucks.com/media/files/body-builder/wiring-diagrams/mack-gen2-23086355-04-1.pdf#page=2",
        "Cold start: Mack MP7/MP8 engine diagram, optional intake air heater, item 19: https://www.macktrucks.com/media/files/body-builder/2024/mack-section-2-final.pdf#page=5",
        "Mack MP7/MP8 engine brochure, common-rail fuel system: https://www.macktrucks.com/media/files/brochures/powertrain/mp7-and-mp8-engines.pdf#page=2",
        "Mack Trucks, January 2022: Anthem mDRIVE accepts optional dual PTO, no fixed pump flow: https://www.macktrucks.com/mack-news/2022/mack-mdrive-automated-manual-transmission-now-available-with-left-and-right-dual-pto-option",
        "Review estimate: installed gear-pump wet kit 80 l/min at game motor maximum rpm, 200 bar, steering separate and separate work reservoir; PTO ratio and pump fitment unverified",
        "Mack MP7/MP8 body-builder manual identifies the ECM, power steering pump and air compressor; FS25 models the red trailer supply: https://bahamas.macktrucks.com/media/files/parts-and-service/support/body-builders/manuals/maint-1616139-mack-section-2pdfapproved.pdf",
    }
}

-- Mack Super-Liner 6x4 (500 hp, 1979): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/mack/superliner1979/superliner1979.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "North American RW, 1979 Mack engine: Bosch AL9922LL alternator fitment: https://dieselusa.com/productinfo/bosch_long_haul_alternator_starter_catalog.pdf#page=33",
        "12 V charging system by Bosch AL9922LL cross-reference, independent of starter wiring: https://www.delcoremy.com/getmedia/7cb488ff-ced9-4cfc-b3c3-13fc098eba9d/China_Deco-Remy-products-overview.pdf.aspx#page=187",
        "Claude estimate: all values (older PTO pump, analog Mack Anthem)",
        "The 1979 Super-Liner configuration predates Mack V-MAC electronic engine control (introduced in 1990): https://www.macktrucks.co.nz/about-mack/mack-history/1990-1999/",
        "Mack front axle and steering service manual documents hydraulic assist and the E9 steering pump; FS25 models the red trailer supply: https://www.scribd.com/document/687231387/101-reparacion",
    }
}

-- Volvo FH16 (600 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/fh16/fh16.xml"] = {
    features = {
        electrical = {nominalVoltage = 24},
        engine = {electronicControl = true, injectionType = "commonRail"},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Volvo FH16 D17, 24 V battery bank and alternator: https://stpi.it.volvo.com/STPIFiles/Volvo/ModelRange/fh62tt6a_che_gerch.pdf#page=3",
        "Volvo D17 fuel system, common-rail injection: https://stpi.it.volvo.com/STPIFiles/Volvo/FactSheet/D17A780_Ger_01_337235137.pdf#page=1",
        "Claude estimate: all values (Volvo FH PTO hydraulics, class estimate)",
        "Volvo FH16 D17 specifications cover the 600, 700 and 780 hp diesels with SCR and hydraulic steering assist. FS25 models the red trailer supply: https://www.volvotrucks.com/en-en/trucks/models/volvo-fh16-aero.html",
    }
}

-- Volvo FH Electric: estimated hydraulic power pack 60 l/min, 200 bar with its own oil tank. The truck still has a
-- transmission; electrical propulsion does not imply no gearbox.
vehicles["basegame:data/vehicles/volvo/fhElectric/fhElectric.xml"] = {
    features = {
        electrical = {nominalVoltage = 24},
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "Volvo FH Electric, 24 V auxiliary circuits separate from the 600 V traction system: https://www.volvotrucks.co.za/content/dam/volvo-trucks/markets/global/classic/our-values/safety/emergency-information/FH-Electric-and-FM-Electric-English.pdf#page=3",
        "Volvo Trucks, February 2023: electric, electro-mechanical and transmission-mounted PTO options, no universal pump flow: https://www.volvotrucks.com/en-en/news-stories/stories/2023/feb/purpose-built-electric-trucks-for-demanding-jobs.html",
        "Review estimate: gear-type hydraulic power pack 60 l/min, 200 bar, steering separate, work oil separate from transmission; represented at game motor maximum rpm, electric pump speed actually controlled independently",
        "Volvo FH Electric specification documents electric traction and Volvo Dynamic Steering, which uses hydraulic assist: https://stpi.it.volvo.com/STPIFiles/Volvo/ModelRange/fh62rte_che_gerch.pdf",
        "FS25 FH Electric enables the electric motors from the FH16 parent XML and retains its red trailer supply coupling",
    }
}

-- International CV Series (350 hp): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/international/cvSeries/cvSeries.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "International CV515, Denso SC6 12 V alternator and 12 V starter: https://mccmeetingspublic.blob.core.usgovcloudapi.net/nbutx-meet-1ff920bc5bb840e29115d61f5f448ddb/ITEM-Attachment-001-60a8c001203b4154aa76badf8b7ad48c.pdf#page=3",
        "Cold start: International CV 6.6 L, option 12GAG automatic glow plugs: https://rosenbaueramerica.com/wp-content/uploads/2022/08/ROSENBAUER-14590-01-INTL-CV-4X4-2-DOOR-CAB-84-IN.-CA-CHASSIS-SPECS-2-16-22.pdf#page=2",
        "Claude estimate: all values (medium truck PTO pump)",
        "International CV Series: 350 hp 6.6 L diesel and Bosch S2 8014 Plus hydraulic steering gear; FS25 models no trailer air supply: https://www.international.com/products/trucks/series/cv",
    }
}

-- Volvo VNX 300 (500 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/vnx300/vnx300.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        }
    },
    references = {
        "North American VNX day cab, 500 hp D13 generation, 12 V 165 A alternator: https://volvolacst-jean.com/en/camionsneufs/volvo-vnx-2021-day-cab/",
        "Cold start: Volvo D13 engine diagram, optional intake air heater, item 19: https://www.volvotrucks.us/media/vtna/files/shared/body-builder/manuals/2025/pc04-volvo-section-2-approved.pdf#page=6",
        "Claude estimate: all values (analog Volvo FH16)",
        "Volvo VNX specifications list the D13 diesel and Volvo Dynamic Steering with hydraulic assist; FS25 models the red trailer supply: https://www.volvotrucks.us/trucks/all-new-vnx/",
    }
}

-- Lizard Multi-Purpose Truck (170 hp): PTO gear pump 50 l/min, 190 bar.
vehicles["basegame:data/vehicles/lizard/multiPurposeTruck/multiPurposeTruck.xml"] = {
    features = {
        electrical = {nominalVoltage = 24},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "stepped"
        },
        -- Cargo on the bed covers the default marker at the vehicle centre: put it by the cab.
        servicePoints = {inspectionMarker = {0, 1.125, 2.15}}
    },
    references = {
        "Estimate for the fictional Dragon using the same Isuzu N75.150 analogue, 24 V alternator and starter: https://isuzu-ireland.com/wp-content/uploads/2024/07/E_VI_N75_150_E.pdf#page=2",
        "Claude estimate: all values (PTO pump of a light truck)",
        "The fictional 170 hp Dragon is modeled here with electronic diesel control and hydraulic steering by analogy with the Isuzu N75.150; FS25 models no trailer air supply: https://isuzu-ireland.com/wp-content/uploads/2024/07/E_VI_N75_150_E.pdf",
    }
}

-- Mack Black Anthem: the game XML inherits the Anthem engines, steering and trailer air supply.
vehicles["basegame:data/vehicles/mack/anthem/anthemBlack.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        components = {glowPlugSet = false},
        engine = {electronicControl = true, injectionType = "commonRail"},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "stepped"},
    },
    references = {
        "Same 12 V GEN2 chassis as the parent Anthem: https://www.macktrucks.com/media/files/body-builder/wiring-diagrams/mack-gen2-23086355-04-1.pdf#page=2",
        "Cold start: Mack MP7/MP8 engine diagram, optional intake air heater, item 19: https://www.macktrucks.com/media/files/body-builder/2024/mack-section-2-final.pdf#page=5",
        "FS25 parentFile: data/vehicles/mack/anthem/anthem.xml"
    }
}

-- International Transtar II Eagle: period mechanical 400 hp diesel and hydraulic steering.
vehicles["basegame:data/vehicles/international/transtarII/transtarIIEagle.xml"] = {
    features = {
        electrical = {nominalVoltage = 12},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Transtar with 1975-79 Cummins NTC: Bosch AL9922LL alternator fitment: https://dieselusa.com/productinfo/bosch_long_haul_alternator_starter_catalog.pdf#page=23",
        "12 V charging system by Bosch AL9922LL cross-reference, independent of starter wiring: https://www.delcoremy.com/getmedia/7cb488ff-ced9-4cfc-b3c3-13fc098eba9d/China_Deco-Remy-products-overview.pdf.aspx#page=187",
        "International Harvester Transtar II CO/COF-4070B specifications: https://www.wisconsinhistory.org/record/multi/W01B3M3",
        "Period 400 hp Cummins PT diesel used as the engine analogue: the NTC-400 manual documents a mechanical flyweight governor: https://www.scribd.com/doc/70010897/Cummins-NTC-400-Svc-Repair-Vol-1",
        "ADS represents a power-steering-equipped 4070B. FS25 models the red trailer supply",
    }
}

-- Riedler FH16 RUL-HKR: forestry body on the Volvo FH16 chassis.
vehicles["basegame:data/vehicles/riedler/timberFrameFH16/timberFrameFH16.xml"] = {
    features = {
        electrical = {nominalVoltage = 24},
        engine = {electronicControl = true, injectionType = "commonRail"},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "stepped"},
    },
    references = {
        "Riedler uses the Volvo FH16 chassis electrical system, 24 V on the D17 rigid: https://stpi.it.volvo.com/STPIFiles/Volvo/ModelRange/fh64r6a_che_gerch.pdf#page=3",
        "Volvo FH16 D17 specifications match the 600, 700 and 780 hp engine choices in FS25: https://www.volvotrucks.com/en-en/trucks/models/volvo-fh16-aero.html",
        "Volvo D17 fuel system, common-rail injection: https://stpi.it.volvo.com/STPIFiles/Volvo/FactSheet/D17A780_Ger_01_337235137.pdf#page=1",
        "FS25 Riedler FH16 has a red trailer air supply coupling",
    }
}

-- International WorkStar in the modular body pack.
vehicles["FS25_Workstar_Pack:xml/workstar.xml"] = {
    features = {year = 2020},
    references = {
        "Year: the author specifies a 2020 WorkStar on ModHub: https://www.farming-simulator.com/mod.php?mod_id=355330&title=fs2025"
    }
}

-- ==========================================================
--                    MODHUB MODEL YEARS
-- ==========================================================

vehicles["FS25_volvoFH16Trucks:vehicles/trucks/volvoFH16_1.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo FH16 Trucks Pack): https://www.farming-simulator.com/mod.php?mod_id=378386&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_volvoFH16Trucks:vehicles/trucks/volvoFH16_2.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo FH16 Trucks Pack): https://www.farming-simulator.com/mod.php?mod_id=378386&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_TatraPhoenixITRunnerPack:xml/TatraITRunner8x8V1.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub (Tatra ITRunner Pack): https://www.farming-simulator.com/mod.php?mod_id=378087&title=fs2025",
        "The early Phoenix cab in the ModHub preview matches the 2011 Phoenix generation: https://www.aerodynamic.cz/en/projects.php",
    }
}

vehicles["FS25_TatraPhoenixITRunnerPack:xml/TatraITRunner8x8V2.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub (Tatra ITRunner Pack): https://www.farming-simulator.com/mod.php?mod_id=378087&title=fs2025",
        "The early Phoenix cab in the ModHub preview matches the 2011 Phoenix generation: https://www.aerodynamic.cz/en/projects.php",
    }
}

vehicles["FS25_VolvoFH16Poultry:FH16Poultry.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (VOLVO FH16 CHICKEN TRANSPORTER): https://www.farming-simulator.com/mod.php?mod_id=373523&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_MAN_TGS_TG3_SemiTrucks:TGS_TG3_SemiTrucks.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub (MAN TGS TG3 Semi Trucks): https://www.farming-simulator.com/mod.php?mod_id=350181&title=fs2025",
        "MAN introduced this generation of TGS and TGX in 2020: https://press.mantruckandbus.com/corporate/en/man-truck--bus-introduces-new-truck-generation/",
    }
}

vehicles["FS25_ManTgs18500JT:tgs18500.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub (Man TGS 18.500): https://www.farming-simulator.com/mod.php?mod_id=377918&title=fs2025",
        "Vehicle Years assigns 2019 to the matching MAN TGS 18.500 4x4 (FS25_MAN_TGS18500:tgs18500.xml).",
    }
}

vehicles["FS25_MANTGSITRunner_26500:xml/ITR_TGS26500.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub (MAN TGS 26.500 ITrunner): https://www.farming-simulator.com/mod.php?mod_id=373790&title=fs2025",
        "MAN's model year 2017 Euro 6 range lists the 500 hp D26 for this generation of TGS: https://press.mantruckandbus.com/spain/man-en-la-iaa-de-2016-mas-eficiencia-mas-economia-mayor-conexion/",
    }
}

vehicles["FS25_MAN_TGS_TG3_Trucks:TGS_TG3_Trucks.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub (MAN TGS TG3 Trucks): https://www.farming-simulator.com/mod.php?mod_id=350173&title=fs2025",
        "MAN introduced this generation of TGS and TGX in 2020: https://press.mantruckandbus.com/corporate/en/man-truck--bus-introduces-new-truck-generation/",
    }
}

vehicles["FS25_VolvoFH16Tandem:FH16VAN.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (VOLVO FH16 TANDEM AUTOLOAD): https://www.farming-simulator.com/mod.php?mod_id=360984&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_VolvoFH16Custom:FH16Custom.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (VOLVO FH16 MULTICUSTOM): https://www.farming-simulator.com/mod.php?mod_id=348813&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_Lizard_55111:Lizard_55111.xml"] = {
    features = {year = 1988},
    references = {
        "ModHub (Lizard 55111): https://www.farming-simulator.com/mod.php?mod_id=372312&title=fs2025",
        "KamAZ 55111 series production began in 1988: https://www.avtoall.ru/catalog/kamaz-8/gruzoviki_i_pricepy-33/kamaz_5511-59/",
    }
}

vehicles["FS25_Mercedes_Logistic_Vehicle:Logistic_Vehicle.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub (Mercedes Benz Trucks Logistic Vehicle): https://www.farming-simulator.com/mod.php?mod_id=345921&title=fs2025",
        "Farming Simulator Wiki identifies the vehicle's Mercedes-Benz Atego chassis: https://farmingsimulator.wiki.gg/wiki/Mercedes-Benz",
        "The modeled cab is the second-generation Atego; Daimler dates this generation to 2013: https://www.daimlertruck.com/en/newsroom/pressrelease/25th-anniversary-of-the-mercedes-benz-atego-a-truck-as-versatile-as-the-transport-tasks-in-distribution-haulage-52536028",
    }
}

vehicles["FS25_Skoda706:Liaz.xml"] = {
    features = {year = 1969},
    references = {
        "ModHub (Škoda 706MT Pack): https://www.farming-simulator.com/mod.php?mod_id=375572&title=fs2025",
        "The mod lists the later 210 hp 706 MT engine, introduced in 1969: https://www.presse.brekina.de/modellprogramm/lastkraftwagen/skoda-liaz-706",
    }
}

vehicles["FS25_Mercedes_Unimog_TLF_3000:Unimog_RW.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub (Mercedes Benz Trucks Unimog 5023 TLF3000/RW): https://www.farming-simulator.com/mod.php?mod_id=337028&title=fs2025",
        "Unimog U 5023 chassis entered production in July 2014: https://glan-nahe-hunsrueck.unimog-club-gaggenau.de/sp/unimog-2014-bis-heute/",
    }
}

vehicles["FS25_TGX26640Bergmann:xml/TGX26640Spreader.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub (MAN TGX 26.640 TSW 6240W Spreader): https://www.farming-simulator.com/mod.php?mod_id=373704&title=fs2025",
        "MAN introduced the 580 and 640 hp D38 engines for model year 2017: https://press.mantruckandbus.com/spain/man-en-la-iaa-de-2016-mas-eficiencia-mas-economia-mayor-conexion/",
    }
}

vehicles["FS25_TatraPhoenix4x4:xml/TATRA4x4Agro.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub (Tatra Phoenix Agro 4x4): https://www.farming-simulator.com/mod.php?mod_id=368619&title=fs2025",
        "The early Phoenix cab in the ModHub preview matches the 2011 Phoenix generation: https://www.aerodynamic.cz/en/projects.php",
    }
}

vehicles["FS25_MAN18500Kipper:tgs18500Kipper_newchassi.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub (MAN TGS 18.500 Kipper): https://www.farming-simulator.com/mod.php?mod_id=342831&title=fs2025",
        "Vehicle Years assigns 2019 to the same MAN TGS 18.500 Kipper in this pack (FS25_MAN18500Kipper:tgs18500Kipper.xml).",
    }
}

vehicles["FS25_VNX_300:vnx300.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub (Volvo VNX 300): https://www.farming-simulator.com/mod.php?mod_id=375589&title=fs2025",
        "Volvo Trucks introduced the modeled VNX 300 day cab in 2018: https://www.volvogroup.com/en/news-and-media/news/2018/mar/volvo-trucks-new-vnx-series.html",
    }
}

vehicles["FS25_tatraPhoenix_RHD:phoenix.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub (Tatra Phoenix RHD 6x6 Agro-Truck): https://www.farming-simulator.com/mod.php?mod_id=334531&title=fs2025",
        "The early Phoenix cab in the ModHub preview matches the 2011 Phoenix generation: https://www.aerodynamic.cz/en/projects.php",
    }
}

vehicles["FS25_ManTGSTrucks:xml/TGSBale.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub (MAN TGS Fliegl Bale Platform): https://www.farming-simulator.com/mod.php?mod_id=365658&title=fs2025",
        "The ModHub XMLs list TGS 18.500 engines with the earlier TGS cab; Vehicle Years dates that modeled TGS 18 Series to 2019 (FS25_ManTgs18Series:manTgs.xml).",
    }
}

vehicles["FS25_ManTGSTrucks:xml/TGSSemi.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub (MAN TGS Fliegl Bale Platform): https://www.farming-simulator.com/mod.php?mod_id=365658&title=fs2025",
        "The ModHub XMLs list TGS 18.500 engines with the earlier TGS cab; Vehicle Years dates that modeled TGS 18 Series to 2019 (FS25_ManTgs18Series:manTgs.xml).",
    }
}

vehicles["FS25_ManTGX_26_580:tgx26580.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub (Man TGX 26.580): https://www.farming-simulator.com/mod.php?mod_id=349091&title=fs2025",
        "MAN introduced the 580 and 640 hp D38 engines for model year 2017: https://press.mantruckandbus.com/spain/man-en-la-iaa-de-2016-mas-eficiencia-mas-economia-mayor-conexion/",
    }
}

vehicles["FS25_Volvo_Riedler_Pack:xml/timberFrameRiedlerFH16_EPS_Short.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo Riedler Pack): https://www.farming-simulator.com/mod.php?mod_id=340083&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_Volvo_Riedler_Pack:xml/timberFrameRiedlerFH16_EPS_Long.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo Riedler Pack): https://www.farming-simulator.com/mod.php?mod_id=340083&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_MAN18500FlatbedAutoload:tgs18500Flatbed.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub (MAN TGS 18.500 Flatbed Autoload): https://www.farming-simulator.com/mod.php?mod_id=363657&title=fs2025",
        "Vehicle Years assigns 2019 to the matching MAN TGS 18.500 4x4 (FS25_MAN_TGS18500:tgs18500.xml).",
    }
}

vehicles["FS25_Volvo_FH_ZCrane_Pack:fh16ForestryZCrane1.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo FH 16 Forestry Z-Crane Semi Pack): https://www.farming-simulator.com/mod.php?mod_id=358907&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_Volvo_FH_ZCrane_Pack:fh16ForestryZCrane2.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo FH 16 Forestry Z-Crane Semi Pack): https://www.farming-simulator.com/mod.php?mod_id=358907&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_Volvo_FH_ZCrane_Pack:fh16ForestryZCrane3.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub (Volvo FH 16 Forestry Z-Crane Semi Pack): https://www.farming-simulator.com/mod.php?mod_id=358907&title=fs2025",
        "Volvo Trucks introduced the D17 with the listed 600, 700 and 780 hp engine ratings in 2024: https://www.volvotrucks.com/en-en/news-stories/stories/2024/jan/new-trucks-and-features-from-latest-launch.html",
    }
}

vehicles["FS25_LizardAccelo:Accelo.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub (Lizard Accelo 2013): https://www.farming-simulator.com/mod.php?mod_id=362454&title=fs2025",
        "ModHub identifies the modeled Accelo as the 2013 version in the title.",
    }
}

vehicles["FS25_Lizard_FLD120:fld120.xml"] = {
    features = {year = 1987},
    references = {
        "ModHub (Mercedes-Benz Trucks Pack): https://www.farming-simulator.com/mod.php?mod_id=368424&title=fs2025",
        "Freightliner introduced the FLD 120 in 1987; ModHub XML identifies it as the FLD120: https://www.freightliner.com/why-freightliner/a-tradition-of-innovation/background-a-tradition-of-innovation/",
    }
}

vehicles["FS25_Lizard_6443:lizard_6443.xml"] = {
    features = {year = 1992},
    references = {
        "ModHub (Lizard 6443): https://www.farming-simulator.com/mod.php?mod_id=359247&title=fs2025",
        "KrAZ 6443 first series production, 1992, with the modeled YaMZ-238DE2 listed: https://www.drom.ru/catalog/lcv/kraz/6443/g_1992_13356/",
    }
}

vehicles["FS25_KrA3_6443:kraz_6443.xml"] = {
    features = {year = 1992},
    references = {
        "ModHub (Kraz 6443): https://www.farming-simulator.com/mod.php?mod_id=352785&title=fs2025",
        "KrAZ 6443 first series production, 1992, with the modeled YaMZ-238DE2 listed: https://www.drom.ru/catalog/lcv/kraz/6443/g_1992_13356/",
    }
}

vehicles["FS25_lizardM35:lizardM35.xml"] = {
    features = {year = 1950},
    references = {
        "ModHub (M35): https://www.farming-simulator.com/mod.php?mod_id=365357&title=fs2025",
        "Initial production of the M35 2.5-ton truck, 1950: https://www.nsndepot.com/library/m35",
    }
}

vehicles["FS25_Mack_Magnum:Mack_Magnum.xml"] = {
    features = {year = 1999},
    references = {
        "ModHub (Mack Magnum): https://www.farming-simulator.com/mod.php?mod_id=365659&title=fs2025",
        "Australian Mack Magnum, first produced in 1999: https://historicvehicles.com.au/historic-truck-brands/mack/",
    }
}

vehicles["FS25_vnx300Skatebed:vnx300Stakebed.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub (Volvo VNX 300 Stakebed): https://www.farming-simulator.com/mod.php?mod_id=365201&title=fs2025",
        "Volvo Trucks introduced the modeled VNX 300 day cab in 2018: https://www.volvogroup.com/en/news-and-media/news/2018/mar/volvo-trucks-new-vnx-series.html",
    }
}

vehicles["FS25_SCANIA_T11X:T112.xml"] = {
    features = {year = 1981},
    references = {
        "ModHub (Scania T11X): https://www.farming-simulator.com/mod.php?mod_id=354882&title=fs2025",
        "Scania Brazil records the T cab in the 1981 Series 2 launch, the Series 3 from 1991 and the Topline cab from October 1993: https://www.scania.com/br/pt/home/newsroom/news/2024/news-article-template-simple9.html",
    }
}

vehicles["FS25_SCANIA_T11X:T113.xml"] = {
    features = {year = 1991},
    references = {
        "ModHub (Scania T11X): https://www.farming-simulator.com/mod.php?mod_id=354882&title=fs2025",
        "Scania Brazil records the T cab in the 1981 Series 2 launch, the Series 3 from 1991 and the Topline cab from October 1993: https://www.scania.com/br/pt/home/newsroom/news/2024/news-article-template-simple9.html",
    }
}

vehicles["FS25_SCANIA_T11X:T113Top.xml"] = {
    features = {year = 1993},
    references = {
        "ModHub (Scania T11X): https://www.farming-simulator.com/mod.php?mod_id=354882&title=fs2025",
        "Scania Brazil records the T cab in the 1981 Series 2 launch, the Series 3 from 1991 and the Topline cab from October 1993: https://www.scania.com/br/pt/home/newsroom/news/2024/news-article-template-simple9.html",
    }
}

vehicles["FS25_TGX26Curtainsider:TGX26Curtainsider.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub (MAN TGX 26.640 Curtainsider): https://www.farming-simulator.com/mod.php?mod_id=360592&title=fs2025",
        "MAN introduced the 580 and 640 hp D38 engines for model year 2017: https://press.mantruckandbus.com/spain/man-en-la-iaa-de-2016-mas-eficiencia-mas-economia-mayor-conexion/",
    }
}

vehicles["FS25_Edison_BDE:xml/bde.xml"] = {
    features = {year = 2026},
    references = {
        "ModHub (Edison BDE Mechanical): https://www.farming-simulator.com/mod.php?mod_id=360509&title=fs2025",
        "The first mechanical BDE prototype was presented by Edison Motors in 2026: https://www.youtube.com/watch?v=w_lBn09dPQI",
    }
}

vehicles["FS25_VOLVO_NL_EDC:NL12EDC.xml"] = {
    features = {year = 1996, engine = {injectionType = "electronic"}},
    references = {
        "ModHub (Volvo NL12EDC): https://www.farming-simulator.com/mod.php?mod_id=336197&title=fs2025",
        "Volvo introduced the Brazilian EDC truck range in 1996: https://www.volvogroup.com/content/dam/volvo-group/markets/brazil/imprensa---revista-eu-rodo/revista-eu-rodo/revistas/Edi%C3%A7%C3%A3o%2080.pdf#page=18",
        "Volvo history: NL12EDC uses an electronically regulated injection pump: https://www.volvogroup.com/br/news-and-media/news/2012/aug/news-129381.html",
        "Bosch inline-pump catalog lists the TD123E engine's EDC pump 0 402 896 009: https://pt.scribd.com/document/340690447/93735240-Bosch-Catalogo-Bombas-Em-Linha-2009-2010",
    }
}

vehicles["FS25_Lizard_113Frontal:113Frontal.xml"] = {
    features = {year = 1991},
    references = {
        "ModHub (Lizard 113 Frontal): https://www.farming-simulator.com/mod.php?mod_id=352347&title=fs2025",
        "The modeled forward-control R 113 belongs to Scania Brazil Series 3, introduced in 1991: https://www.scania.com/br/pt/home/newsroom/news/2024/news-article-template-simple9.html",
    }
}

vehicles["FS25_Fiat682:fiat682.xml"] = {
    features = {year = 1960},
    references = {
        "ModHub (Fiat 682 T2): https://www.farming-simulator.com/mod.php?mod_id=358932&title=fs2025",
        "ModHub explicitly dates its Fiat 682 road tractor to 1960.",
    }
}

vehicles["FS25_Fiat190_48_TurboStar:fiat_TurboStar190.xml"] = {
    features = {year = 1989},
    references = {
        "ModHub (Fiat 190-48): https://www.farming-simulator.com/mod.php?mod_id=356205&title=fs2025",
        "The exact 190.48 engine model arrived in 1989: https://archive.commercialmotor.com/article/5th-december-1991/31/w-it-e-first-tested-the-w-it-e-first-tested-the-19",
    }
}

vehicles["FS25_Iveco190_48_TurboStar:ivecoTurboStar190.xml"] = {
    features = {year = 1989},
    references = {
        "ModHub (Iveco 190-48): https://www.farming-simulator.com/mod.php?mod_id=356204&title=fs2025",
        "The exact 190.48 engine model arrived in 1989: https://archive.commercialmotor.com/article/5th-december-1991/31/w-it-e-first-tested-the-w-it-e-first-tested-the-19",
    }
}

vehicles["FS25_Superliner_Field_Truck:superliner1979.xml"] = {
    features = {year = 1979},
    references = {
        "ModHub (Mack SuperLiner 6x4 Field Truck): https://www.farming-simulator.com/mod.php?mod_id=348008&title=fs2025",
        "ModHub uses superliner1979.xml, identifying the modeled 1979 variant of the Super-Liner introduced in 1977: https://ttabvue.uspto.gov/ttabvue/ttabvue-91264810-OPP-33.pdf#page=18",
    }
}

vehicles["FS25_volvoF16Tipper:f16.xml"] = {
    features = {year = 1987},
    variants = {
        {configurations = {motor = 2}, features = {year = 1990}},
        {configurations = {motor = 3}, features = {year = 1992}},
    },
    references = {
        "ModHub (Volvo F16 Globetrotter Tipper): https://www.farming-simulator.com/mod.php?mod_id=354003&title=fs2025",
        "Volvo dates the F16 launch to 1987: https://www.volvotrucks.de/de-de/about-us/history/1980s.html",
        "Textar dates the F16/485 and F16/500 engine versions to 1990 and 1992: https://www.shoho.com.tw/images/pdf/15.pdf#page=362",
    }
}

vehicles["FS25_MAN_19_403:Man19_403.xml"] = {
    features = {year = 1994},
    references = {
        "ModHub (Livestock Transporter MAN 19.403): https://www.farming-simulator.com/mod.php?mod_id=352999&title=fs2025",
        "Behr equipment catalog lists MAN F2000 19.403 production from January 1994: https://www.tdparts.ru/f/behr.pdf#page=135",
    }
}

vehicles["FS25_Lizard_362:lizard_362.xml"] = {
    features = {year = 1981},
    references = {
        "ModHub (Lizard 362): https://www.farming-simulator.com/mod.php?mod_id=349865&title=fs2025",
        "The modeled cab-over and XML name identify the Peterbilt 362, introduced in 1981: https://repair.diesellaptops.com/peterbilt-truck-models-explained/",
    }
}

vehicles["FS25_MB_Actros25Series:25Series.xml"] = {
    features = {year = 2019},
    variants = {
        {configurations = {motor = 3}, features = {year = 2024}},
    },
    references = {
        "ModHub (Mercedes-Benz Actros 25 Series South-America): https://www.farming-simulator.com/mod.php?mod_id=348010&title=fs2025",
        "Mercedes-Benz dates the Brazilian Novo Actros generation to 2019: https://www.mercedes-benz-trucks.com.br/imprensa/releases/mercedes-benz-anuncia-lancamentos-e-novidades-do-portfolio-2025-de-caminhoes-pecas-e-servicos-551",
        "Mercedes-Benz started sales of the Actros 2553 6x2 in Brazil in 2024: https://www.mercedes-benz-trucks.com.br/imprensa/releases/mercedes-benz-traz-novidades-ao-portfolio-de-caminhoes-2024-com-renovacao-da-linha-atego-e-novos-modelos-vocacionais-482",
    }
}

vehicles["FS25_vnx300BoxTruck:vnx300.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub (Volvo VNX 300 Box Truck): https://www.farming-simulator.com/mod.php?mod_id=347870&title=fs2025",
        "Volvo Trucks introduced the modeled VNX 300 day cab in 2018: https://www.volvogroup.com/en/news-and-media/news/2018/mar/volvo-trucks-new-vnx-series.html",
    }
}

vehicles["FS25_unitracPack:unitrac122LDrive/unitrac122LDrive.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub (Lindner Unitrac Pack): https://www.farming-simulator.com/mod.php?mod_id=369228&title=fs2025",
        "Vehicle Years assigns 2023 to the original Lindner Unitrac 122 LDrive (FS25_lindnerUnitrac122LDrive:unitrac122LDrive/unitrac122LDrive.xml).",
    }
}

vehicles["FS25_DragonWB:xml/truck.xml"] = {
    features = {year = 1980},
    references = {
        "ModHub (Lizard Dragon WB): https://www.farming-simulator.com/mod.php?mod_id=378821&title=fs2025",
        "Vehicle Years 1.0.0.6 assigns 1980 to the matching 170 hp Lizard Dragon chassis (base_data_vehicles_lizard_multiPurposeTruck_multiPurposeTruck.xml).",
    }
}

vehicles["FS25_Dragon_MultiLift:xml/Dragon_MultiLift.xml"] = {
    features = {year = 1980},
    references = {
        "ModHub (Dragon MultiLift): https://www.farming-simulator.com/mod.php?mod_id=375655&title=fs2025",
        "Vehicle Years 1.0.0.6 assigns 1980 to the matching 170 hp Lizard Dragon chassis (base_data_vehicles_lizard_multiPurposeTruck_multiPurposeTruck.xml).",
    }
}

vehicles["FS25_theFarmersBrew:xml/FarmersBrew_Truck.xml"] = {
    features = {year = 1980},
    references = {
        "ModHub (The Farmers Brew): https://www.farming-simulator.com/mod.php?mod_id=351708&title=fs2025",
        "Vehicle Years 1.0.0.6 assigns 1980 to the matching 170 hp Lizard Dragon chassis (base_data_vehicles_lizard_multiPurposeTruck_multiPurposeTruck.xml).",
    }
}

vehicles["FS25_dragonBoxTruck:dragonTanker.xml"] = {
    features = {year = 2025},
    references = {
        "ModHub (Lizard Dragon Pack): https://www.farming-simulator.com/mod.php?mod_id=338365&title=fs2025",
        "Vehicle Years 1.0.0.6 dates the box version in this same Dragon pack to 2025 (FS25_dragonBoxTruck:dragonBoxTruck.xml). The tanker shares its chassis and engine options.",
    }
}

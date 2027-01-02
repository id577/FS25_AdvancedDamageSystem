-- ==========================================================
--CATALOG: SELF-PROPELLED (selfPropelled)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Self-propelled sprayers, harvesters, mowers, feed mixers, road and utility equipment.
-- Published specifications are cited where available; all other values remain explicit estimates.
-- Work-pump capacity excludes traction. Spray-liquid flow must not be mistaken for hydraulic oil flow.
local vehicles = ADS_VehicleCatalog.vehicles

-- The workshop blower is independent of the chassis. This truck has no
-- pneumatic brake supply. The seven dispensing/return tanks are cargo.
vehicles["FS25_AdvancedDamageSystem:objects/ivecoDaily/daily.xml"] = {
    features = {
        year = 2024, -- also available without Vehicle Years
        engine = {fuelType = "diesel", turbocharger = true, electronicControl = true,
            dieselParticulateFilter = true, injectionType = "commonRail", cylinders = 4},
        transmission = {type = "automatic"},
        cooling = {fanDrive = "electronic"},
        equipment = {hasFrontDrivenAxle = true, hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
        -- F1C sump plus filter and heat exchanger. ZF total fill, not a partial oil change.
        fluidCapacities = {motorOilLiters = 7.7, transmissionHydraulicOilLiters = 9.5}
    },
    references = {
        "Daily 4x4, July 2024, 180 hp, Hi-Matic and F1C common-rail injection: https://www.iveco.com/au/-/media/IVECOdotcom/Australia/Products/Daily/July-24/Daily-4x4-Spec-Sheet---Web-Version.pdf?rev=1add957e98ed4b84b89376713d864d92#page=2",
        "IVECO Daily 4x4 F1C Euro VI 180 hp: https://www.iveco.com/slovakia/collections/catalogues/Documents/nove-daily/New_Daily_4x4_IVECO_SK.pdf",
        "70 S 18HA8 WX chassis, F1C with DPF (176 PS Euro VIe), EDC, fan, brakes and ZF 8HP70L: https://tgp.iveco.de/tgp-23/fahrzeuge-light-tgp/70S18HWX.pdf#page=4",
        "Daily owner manual pp. 637-640, F1C and 8HP 70L family volumes: https://www.scribd.com/document/1043598069/Instrukcja-naprawy-i-obslugi-Iveco-EN"
    }
}

-- Agrifac Condor Endurance II sprayer (400 hp): boom lift/fold circuit, 110 l/min, 210 bar.
vehicles["basegame:data/vehicles/agrifac/condorEndurance2/condorEndurance2.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Claude estimate: all values (boom fold and height circuit, analog Patriot 4450)",
        "Agrifac Condor Endurance II operator manual: Cummins L9 common rail; FS25 models steering cylinders, with no service-air outlet confirmed: https://www.manualslib.com/manual/2523429/Agrifac-Endurance.html",
    }
}

-- Case IH Patriot 4450: estimated 100 l/min, 210 bar auxiliary work circuit. Steering, boom and axle adjustment share a
-- variable pump; liquid-product pump has its own gear-pump drive.
vehicles["basegame:data/vehicles/caseIH/patriot50/patriot50.xml"] = {
    features = {
        year = 2021,
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 100, reliefPressureBar = 210,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Year: Patriot 50 Series announced in 2021 for 2022 availability. https://media.cnh.com/north-america/case-ih/case-ih-introduces-patriot-50-series-sprayers/s/f8770107-b7b7-423e-a7da-91ca88b381fb",
        "Case IH Patriot 4450 operator manual, hydraulic pumps section: variable auxiliary pump supplies steering/boom/axles; separate gear pump drives liquid-product motor: https://www.scribd.com/document/1069527741/Patriot-4450-ingle-s",
        "Review estimate: loadSensing approximates pressure-compensated variable pump, 100 l/min and 210 bar; work pump excludes separate liquid-product and traction pumps; transmission oil separation unverified",
        "Case IH documents an SCR diesel and hydraulic steering. The parts catalog lists an air compressor and the manual describes boom air purge; no service outlet for a blow gun confirmed: https://www.messicks.com/parts/new-holland/504308489",
    }
}

-- Agrio DINO II self-propelled sprayer.
vehicles["basegame:data/vehicles/agrio/dinoII/dinoII.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Agrio DINO: 285 hp Stage V FPT diesel; FS25 models hydraulic steering: https://www.agriohungary.com/permetezogepek/dino",
        "Agrio DINO parts index lists onboard pneumatics; a service-air outlet was not confirmed: https://www.agrio.cz/dily",
    }
}

-- Agrifac LightTraxx: estimated aggregate work supply 400 l/min at 1600 rpm, 250 bar for beet lifting, cleaning and
-- conveying; excludes propulsion.
vehicles["basegame:data/vehicles/agrifac/lightOptitraxx/lightOptitraxx.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 400, reliefPressureBar = 250, frontLiftCapacityKg = 3500,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Review estimate: equivalent work hydraulics 400 l/min at 1600 rpm, 250 bar, 3500 kg header lift and circuit flags; scaled below larger Tiger/Holmer work systems, budget 260 l/min at 180 bar (78 kW) plus 140 l/min reserve; exact source not found",
        "HOLMER exxact LightTraxx brochure: 469 hp engine and electronic operating controls; no service-air system documented: https://www.holmer-maschinenbau.eu/fileadmin/user_upload/HOLMER_Welt/Downloadcenter/LightTraxx/1711_LightTraxx_EN_lores_1_.pdf",
        "FS25 models a diesel engine with DEF and hydraulic steering on the LightTraxx and OptiTraxx under this identity; no compressed-air supply coupling is declared."
    }
}

-- Krone BiG X 1180 forage harvester (1156 hp): 220 l/min, 210 bar.
vehicles["basegame:data/vehicles/krone/bigX1180/bigX1180.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 210, frontLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "FS25 lift capacity: Kemper 390 Plus (4000 kg) in the shop combinations, with a 25% reserve rounded up to 100 kg.",
        "Work pump and circuit estimates retained by analogy with the CLAAS JAGUAR 990 TERRA TRAC.",
        "KRONE BiG X 1180 specification: Liebherr V12 common rail: https://www.krone-agriculture.com/en/products/forage-harvesters/big-x-680-780-880-1180",
        "KRONE BiG X 1180 operating instructions, sections 20.3 and 23.1: cleaning gun, hose connections and air reservoir: https://manualzz.com/doc/62480070/krone-big-x-1180-operating-instructions"
    }
}

-- Krone BiG M 450: retain estimated 140 l/min, 210 bar for suspension, folding and height/pressure control. Cutting
-- units are mechanically driven, so mower engine power does not imply huge oil flow.
vehicles["basegame:data/vehicles/krone/bigM450/bigM450.xml"] = {
    features = {
        -- Estimated combined service fill for the three mowing units.
        mower = {kind = "disc", hasConditioner = true, hasMerger = true, gearOilLiters = 18},
        servicePoints = {hydraulicOilHose = true, implementJointLubricationNode = "frontArmMower",
            implementBearingLubricationNode = "frontArmPtoRef"},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "KRONE BiG M 450 CV operator manual, hydraulic oil tank: stored drain hose opens the tank valve when connected. https://manualzz.com/doc/81518268/krone-ba-big-m-450-cv--bm105-14--operating-instructions",
        "KRONE BiG M 450 brochure: mower units driven through belts and driveshafts, hydraulic height/ground-pressure control: https://www.kroneamerica.com/siteart/pdf/BiG_M_450_US_web.pdf",
        "KRONE BiG M 450 product data: 449 hp Stage V Liebherr diesel: https://www.krone-agriculture.com/en/products/mower-conditioner/big-m-450",
        "KRONE operating instructions: hydraulic steering cylinder; air-conditioning and SCR compressors are documented, but no service-air outlet was found: https://manualzz.com/doc/62479286/krone-big-m-450-cr--bm105-17--operating-instructions",
        "Review estimate: work circuit 140 l/min, 210 bar, lift 3500 kg and circuit flags; no numerical pump specification found"
    }
}

-- Kuhn SPW Intense self-propelled mixer.
vehicles["basegame:data/vehicles/kuhn/spwIntense/spwIntense.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Kuhn SPW INTENSE product information: 250 hp Volvo diesel with SCR and multiple steering modes; no service-air outlet documented: https://www.kuhn.com.pl/sites/default/files/media-files/A72819EN_SPW_ProductInformation.pdf",
    }
}

-- Faresin Leader PF 2.26 Plus self-propelled mixer.
vehicles["basegame:data/vehicles/faresin/pf226/pf226.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Faresin Leader PF Plus brochure: 205 hp FPT diesel and steerable axles; no service-air outlet documented: https://fs.hubspotusercontent00.net/hubfs/4411355/Verkkosivut/Faresin/EN%20Faresin%20Mixer%20Wagon%202021.pdf",
        "Faresin mixer workshop manual: steering commands actuate hydraulic valves: https://www.scribd.com/document/1058327719/FARESIN-WORKSHOP-MANUAL-MIXER-WAGON",
    }
}

-- Oxbo AT5105 self-propelled applicator.
vehicles["basegame:data/vehicles/oxbo/at5105/at5105.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {powerSteering = true, autoThrottle = "proportional"},
    },
    references = {
        "Oxbo AT5105 technical specifications: Scania DC13 diesel, hydraulic steering, compressor, approximately 40 L air reservoir and air hose coupling: https://oxbo.com/wp-content/uploads/2023/09/AT5105_23_EN_US_LETTER.pdf",
    }
}

-- ==========================================================
--              MODHUB SELF-PROPELLED FIELD MACHINES
-- ==========================================================

-- Only missing model years are supplied. Engine tuning and product tanks
-- do not change the year of the underlying machine.
vehicles["FS25_CaseIH_Patriot_4350:patriot50.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 344442: https://www.farming-simulator.com/mod.php?mod_id=344442&title=fs2025",
        "Year: Patriot 50 Series introduction: https://media.cnh.com/north-america/case-ih/case-ih-introduces-patriot-50-series-sprayers/s/f8770107-b7b7-423e-a7da-91ca88b381fb"
    }
}

vehicles["FS25_CaseIH_Patriot_4450:patriot50.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 347824: https://www.farming-simulator.com/mod.php?mod_id=347824&title=fs2025",
        "Year: Patriot 50 Series introduction. The tuned version uses the same chassis: https://media.cnh.com/north-america/case-ih/case-ih-introduces-patriot-50-series-sprayers/s/f8770107-b7b7-423e-a7da-91ca88b381fb"
    }
}

vehicles["FS25_CaseIH_Patriot_4450:patriot50Unreal.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 347824: https://www.farming-simulator.com/mod.php?mod_id=347824&title=fs2025",
        "Year: Patriot 50 Series introduction. The tuned version uses the same chassis: https://media.cnh.com/north-america/case-ih/case-ih-introduces-patriot-50-series-sprayers/s/f8770107-b7b7-423e-a7da-91ca88b381fb"
    }
}

vehicles["FS25_Jacto_Uniport_4530:Jacto_Uniport_4530.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 345970: https://www.farming-simulator.com/mod.php?mod_id=345970&title=fs2025",
        "Year: Uniport 4530 launch: https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_JactoUniport2530:Jacto_Uniport_2530.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 357365: https://www.farming-simulator.com/mod.php?mod_id=357365&title=fs2025",
        "Year: Uniport 2530 launch: https://jacto.com/brasil/company/linha-do-tempo"
    }
}

vehicles["FS25_amazonePantera:amazonePantera4502.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 370779: https://www.farming-simulator.com/mod.php?mod_id=370779&title=fs2025",
        "Year: Pantera 4502 introduction: https://amazone.net/en/company/company-history/chronik/2013/"
    }
}

vehicles["FS25_newHollandSP400F:SP400F.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 370658: https://www.farming-simulator.com/mod.php?mod_id=370658&title=fs2025",
        "Year: CNH Q2 2014 report, Guardian SP400F introduction: https://www.cnh.com/-/media/CNHi/cnhicorporate/media/press_releases/2014/july/1-CNHI_Press_Release_Q2_2014.pdf#page=13"
    }
}

vehicles["FS25_JohnDeere_4830_Sprayer:4830_Sprayer.xml"] = {
    features = {year = 2008},
    references = {
        "ModHub 376644: https://www.farming-simulator.com/mod.php?mod_id=376644&title=fs2025",
        "Year: Deere identifies MY2008 as the first 4830 model year: https://www.deere.com.au/assets/pdfs/common/stellarsupport/18-2_Gen4_Compatibility_English.pdf#page=3"
    }
}

vehicles["FS25_ValtraR530:R530.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 360879: https://www.farming-simulator.com/mod.php?mod_id=360879&title=fs2025",
        "Year: R 530 presentation at Agrishow: https://revistacultivar.com.br/noticias/valtra-lanca-pulverizadores-serie-r-na-agrishow"
    }
}

vehicles["FS25_MF9030_valtraBS2225H:mf9030.xml"] = {
    features = {year = 2011},
    variants = {
        {configurations = {design = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 365850: https://www.farming-simulator.com/mod.php?mod_id=365850&title=fs2025",
        "Year: MF 9030 sales launch at Agrishow: https://revistacultivar.com.br/noticias/test-drive-mf-9030-primeiro-pulverizador-autopropelido-produzido-no-brasil-pela-massey-ferguson",
        "Year: design 2 selects the Valtra BS2225H on both liquid and dry versions: https://www.valtra.com.br/espaco-valtra/imprensa/noticias/novo-pulverizador-da-valtra-para-pequenas-e-medias-propriedades-e-eficiente-e-economico.html"
    }
}

vehicles["FS25_MF9030_valtraBS2225H:mf9030_sprayer.xml"] = {
    features = {year = 2011},
    variants = {
        {configurations = {design = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 365850: https://www.farming-simulator.com/mod.php?mod_id=365850&title=fs2025",
        "Year: MF 9030 sales launch at Agrishow: https://revistacultivar.com.br/noticias/test-drive-mf-9030-primeiro-pulverizador-autopropelido-produzido-no-brasil-pela-massey-ferguson",
        "Year: design 2 selects the Valtra BS2225H on both liquid and dry versions: https://www.valtra.com.br/espaco-valtra/imprensa/noticias/novo-pulverizador-da-valtra-para-pequenas-e-medias-propriedades-e-eficiente-e-economico.html"
    }
}

vehicles["FS25_Jacto_NPK_8030:Jacto_8030_NPK.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 343650: https://www.farming-simulator.com/mod.php?mod_id=343650&title=fs2025",
        "Year: Uniport 8030 NPK launch at Show Rural Coopavel: https://jacto.com/brasil/press/news/jacto-releases-fertilizer-spreader-that-increases-daily-productivity"
    }
}

vehicles["FS25_Jacto_NPK_5030:Jacto_NPK_5030.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 349735: https://www.farming-simulator.com/mod.php?mod_id=349735&title=fs2025",
        "Year: Uniport 5030 NPK launch at Agrishow: https://revistacultivar.com.br/noticias/especial-agrishow-jacto-lanca-adubadora-uniport-5030-npk-durante-agrishow-2017"
    }
}

vehicles["FS25_Stara_Hercules9_0:StaraHercules.xml"] = {
    features = {year = 2026},
    references = {
        "ModHub 363617: https://www.farming-simulator.com/mod.php?mod_id=363617&title=fs2025",
        "Year: Hercules 9.0 launch at Agrishow: https://revistacultivar.com.br/noticias/stara-apresenta-hercules-9-0-na-agrishow"
    }
}

vehicles["FS25_Stara_Hercules_6_0:StaraHercules6.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 372814: https://www.farming-simulator.com/mod.php?mod_id=372814&title=fs2025",
        "Year: Hercules 6.0 launch at Expodireto: https://www.stara.com.br/noticias/feiras-e-eventos/hercules-6-0-o-maior-distribuidor-autopropelido-produzido-no-brasil-e-apresentado-na-expodireto-2016"
    }
}

vehicles["FS25_AT5104_LNMS:at5104LNMS.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 359627: https://www.farming-simulator.com/mod.php?mod_id=359627&title=fs2025",
        "Year: Oxbo dates the four-wheel AT5104 to 2022: https://www.oxbo.com/at5106-at-agritechnica/"
    }
}

vehicles["FS25_holmerTVPack:holmer/terraVariant585/terraVariant585.xml"] = {
    features = {year = 2017},
    variants = {
        {configurations = {motor = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 384618: https://www.farming-simulator.com/mod.php?mod_id=384618&title=fs2025",
        "Year: Terra Variant 585 introduction: https://www.holmer-maschinenbau.com/en/products/terra-variant/product-history",
        "Year: HOLMER first presented the 650 online in 2021: https://www.holmer-maschinenbau.com/fileadmin/Presse/Terra_Variant/2023-10-20_Press_release_Terra_Variant_650.pdf#page=1"
    }
}

vehicles["FS25_holmerTVPack:holmer/terraVariant435/terraVariant435.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 384618: https://www.farming-simulator.com/mod.php?mod_id=384618&title=fs2025",
        "Year: Terra Variant 435 presented at Agritechnica: https://www.holmer-maschinenbau.com/fileadmin/Presse/Terra_Variant_435/HOLMER_Terra_Variant_435_Press_Release.pdf#page=1"
    }
}

vehicles["FS25_JohnDeere56:johnDeere56.xml"] = {
    features = {year = 1970},
    references = {
        "ModHub 350434: https://www.farming-simulator.com/mod.php?mod_id=350434&title=fs2025",
        "Year: John Deere 56 riding mower production began in 1970: https://www.tractordata.com/lawn-tractors/001/9/1/1912-john-deere-56.html"
    }
}

vehicles["FS25_KroneBigM450:bigM450.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 365621: https://www.farming-simulator.com/mod.php?mod_id=365621&title=fs2025",
        "Year: same machine as base_data_vehicles_krone_bigM450_bigM450.xml and four other BiG M 450 entries in Vehicle Years 1.0.0.6. Use their 2019 model year.",
        "KRONE presented this generation in 2017: https://www.krone-agriculture.com/en/products/mower-conditioner/big-m-450"
    }
}

vehicles["FS25_largeCowShed:xml/pf226.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 342114: https://www.farming-simulator.com/mod.php?mod_id=342114&title=fs2025",
        "Year: the barn pack adds capacity options to the Faresin Leader PF 2.26 Plus. Vehicle Years 1.0.0.6 dates base_data_vehicles_faresin_pf226_pf226.xml to 2018."
    }
}

vehicles["FS25_vermeerZR5:zr5.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 373583: https://www.farming-simulator.com/mod.php?mod_id=373583&title=fs2025",
        "Year: ZR5 debut, matching the base-game ZR5 in Vehicle Years: https://www.vermeer.com/na/news/vermeer-introduces-worlds-first-self-propelled-ro"
    }
}

-- ==========================================================
--                  ROAD AND UTILITY VEHICLES
-- ==========================================================

vehicles["FS25_MapsSupplementaryPackage:vehicles/skoda/kodiaq.xml"] = {
    features = {year = 2018},
    variants = {
        {configurations = {motor = 2}, features = {year = 2021}}
    },
    references = {
        "ModHub 326908: https://www.farming-simulator.com/mod.php?mod_id=326908&title=fs2025",
        "Year: this pack uses petrol engines. The 190 PS 2.0 TSI appeared in 2018: https://www.skoda-storyboard.com/en/kodiaq_laurin_klement_geneva_4/",
        "Year: the petrol Kodiaq RS followed in 2021: https://www.skoda-storyboard.com/en/press-kits/the-new-skoda-kodiaq-press-kit/skoda-kodiaq-rs-successful-athlete-with-further-improved-performance/"
    }
}

vehicles["FS25_MapsSupplementaryPackage:vehicles/lizard/pickup2017.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 326908: https://www.farming-simulator.com/mod.php?mod_id=326908&title=fs2025",
        "Year: Pickup 2017 G uses the base-game pickup2017.i3d and retains the model year in its store and motor names."
    }
}

-- Kubota RTV-X1140: retain estimated dump-bed pump 20 l/min, 150 bar. Long cargo-bed capacity is 1102 lb (500 kg); the
-- short four-seat bed has a lower limit.
vehicles["basegame:data/vehicles/kubota/rtvx1140/rtvx1140.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 150, boomLiftCapacityKg = 500,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Kubota RTV-X1140 WSM 9Y111-09960, nozzle holder and glow plug in the cylinder head: https://www.kubotabooks.com/AutoIndex/index.php?dir=Utility+Vehicles%2F&file=RTV-X1140+Workshop+Manual.pdf#page=135",
        "Kubota RTV-X1140 manufacturer brochure: long/short bed 1102/661 lb (500/300 kg), hydraulic bed lift standard: https://www.kubotausa.com/docs/default-source/brochure-sheets/construction-full-product-line-2024.pdf?sfvrsn=92feb8f7_4",
        "Review estimate: pump 20 l/min, 150 bar and circuit flags; 500 kg uses the two-seat long-bed configuration",
        "Kubota RTV-X1140 workshop manual 9Y111-09960: mechanical flyweight governor and hydrostatic power steering: https://www.kubotabooks.com/AutoIndex/index.php?dir=Utility+Vehicles%2F&file=RTV-X1140+Workshop+Manual.pdf",
    }
}

-- Kubota RTV-XG850 Sidekick: optional electro-hydraulic dump power pack represented by 12 l/min at 130 bar; actual
-- cargo rating 454 kg. Electric power steering is outside this circuit.
vehicles["basegame:data/vehicles/kubota/rtvxG850/rtvxG850.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = false,
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 130, boomLiftCapacityKg = 454,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "Kubota Sidekick specification: cargo load 454 kg, manual dump standard, optional electric-hydraulic power lift: https://www.kubotausa.com/docs/default-source/spec-sheets/kubota-sidekick-rtv-xg850-specs.pdf",
        "Review estimate: optional power pack 12 l/min, 130 bar represented by gear; 130 bar is plausible for a small dump cylinder, not an agricultural 200 bar outlet; engine-rpm dependence is an ADS approximation, circuit flags",
        "Cold start: the Sidekick has a petrol engine despite the FS25 diesel consumer: https://www.kubotausa.com/docs/default-source/spec-sheets/kubota-sidekick-rtv-xg850-specs.pdf#page=1",
        "Kubota RTV-XG850 operator manual: electronic fuel injection and electric power steering: https://media.kubota.io/uploads/RTV-XG850-Utility-Vehicle-Manual.pdf",
    }
}

-- Skoda Enyaq Coupe RS iV: electric traction and electromechanical steering.
vehicles["basegame:data/vehicles/skoda/enyaq/enyaq.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Skoda Enyaq Coupe RS iV technical data: https://cdn.skoda-storyboard.com/2023/01/Technical_data_Enyaq_Coupe_RS_iV_12fc180a.pdf",
    }
}

-- Skoda Fabia IV: both TSI engines use electronic injection; steering assist is electromechanical.
vehicles["basegame:data/vehicles/skoda/fabia/fabia.xml"] = {
    features = {
        year = 2021,
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Year: Fourth-generation Fabia premiered in 2021. https://www.skoda-storyboard.com/en/press-kits/skoda-fabia-press-kit/the-new-skoda-fabia-larger-safer-and-more-efficient/",
        "Skoda Fabia IV TSI engine lineup: https://www.skoda-storyboard.com/en/press-kits/the-new-skoda-fabia-media-launch-press-kit/engines-wide-range-of-power-outputs-and-lower-fuel-consumption/",
        "Skoda Fabia MQB-A0 chassis diagram: https://cdn.skoda-storyboard.com/2021/08/SKODA_FABIA_MQB_A0_platform.pdf",
    }
}

-- Skoda Kodiaq: standard and 239 PS RS variants both use electromechanical steering.
vehicles["basegame:data/vehicles/skoda/kodiaq/kodiaq.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    variants = {
        {configurations = {motor = 2}, features = {components = {glowPlugSet = true}}},
    },
    references = {
        "Cold start: Kodiaq RS 239 PS BiTDI CUAA glow plug fitment. The 190 PS rating alone does not distinguish TDI from TSI: https://www.autodoc.co.uk/car-parts/glow-plug-10252/skoda/kodiaq/kodiaq-ns7/134287-2-0-rs-bi-tdi-4x4",
        "Skoda first-generation Kodiaq technical data: https://cdn.skoda-storyboard.com/2018/02/TD-KODIAQ_en.pdf",
        "Skoda Kodiaq RS 176 kW TDI technical data: https://cdn.skoda-storyboard.com/2020/03/TD-KODIAQ-RS-diesel-en.pdf",
    }
}

-- Piaggio Ape 50: carbureted two-stroke and direct steering.
vehicles["basegame:data/vehicles/piaggio/ape50/ape50.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Piaggio Ape 50 factory service manual: carburetor, electronic ignition and mechanical steering: https://scootergrisen.org/scooterhjemmeside/download/piaggio_ape_servicemanual.pdf",
    }
}

-- Lizard Pickup 2017: fictional truck. Use a comparable 2017 mid-size pickup for the engine and steering.
vehicles["basegame:data/vehicles/lizard/pickup2017/pickup2017.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Review analogue: 2017 Chevrolet Colorado V6, 308 hp, direct injection and electric power steering: https://media.gm.com/dld/content/dam/Media/images/GMI/Releases/2016/0913-colorado/Colorado-Fact-Sheets.pdf",
    }
}

-- International Series 200: carbureted V8; ADS represents the power-steering-equipped trim.
vehicles["basegame:data/vehicles/international/series200/series200.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "International 1975 pickup brochure: Comanche V8 with electronic ignition and carburetion: https://www.auto-brochures.com/makes/International/International_US%20Pickup_1975.pdf",
        "Series 200 hydraulic power-steering pump fitment: https://www.napaonline.com/en/auto-parts/international/200_-_pickup/1975",
    }
}

-- Aprilia RX 125: engine ECU and direct handlebar steering.
vehicles["basegame:data/vehicles/aprilia/rx125/rx125.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Aprilia RX 125 Euro 5 technical data: Magneti Marelli MIUG4 ECU: https://wlassets.aprilia.com/wlassets/aprilia/master/tech_spec/E5/sx-rx-125-eu5/original/sx-rx-125-eu5.pdf",
    }
}

-- Antonio Carraro Tigrecar 3200 GST: compact transporter with a mechanical diesel.
vehicles["basegame:data/vehicles/antonioCarraro/tigrecar3200/tigrecar3200.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Antonio Carraro Tigrecar 3200 technical data: Yanmar indirect-injection diesel: https://eski2.antoniocarraro.com.tr/frontend/files/AC-TractorPeople-Groundcare.pdf",
        "FS25 models a front steering cylinder and no air supply coupling",
    }
}

-- ==========================================================
--                HAND TOOLS AND RAIL VEHICLES
-- ==========================================================

vehicles["basegame:data/vehicles/brielmaier/motorMower29EFI/motorMower29EFI.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "none"},
    },
    references = {
        "Brielmaier 29 EFI brochure: fuel-injected Kohler twin and hydraulically driven wheel hubs; the handlebar control steers by varying wheel drive: https://brielmaier.com/Downloads_Brielmaier/Prospekte/Brielmaier_Brosch%C3%BCre_DE_2022_web.pdf",
    }
}

vehicles["basegame:data/vehicles/kaercher/hds9184M/hds9184M.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    },
    references = {
        "Kaercher HDS 9/18-4 M data sheet: the three-phase electric motor drives a water pump and a separate burner heats the water: https://s1.kaercher-media.com/documents/datasheets/machines/en_AE/1.077-810.0_PI_en_AE.pdf",
    }
}

-- FS25 rail vehicles follow the track and define no combustion fuel system or service-air connector.
vehicles["basegame:data/vehicles/train/locomotiveAS/locomotiveAS.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}

vehicles["basegame:data/vehicles/train/locomotiveEU/locomotiveEU.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}

vehicles["basegame:data/vehicles/train/locomotiveUS/forestryLocomotive.xml"] = {
    features = {
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = false, autoThrottle = "none"},
    }
}

-- ==========================================================
--              MODHUB CARS AND UTILITY VEHICLES
-- ==========================================================

-- Use the author-specified year where available, otherwise the year of
-- the represented generation. Custom engines do not date the chassis.

vehicles["FS25_1986_lizardCustomFlatbedPickup:pickup1986.xml"] = {
    features = {year = 1986},
    references = {
        "ModHub 378125 specifies model year 1986: https://www.farming-simulator.com/mod.php?mod_id=378125&title=fs2025",
    }
}

vehicles["FS25_Arnarok_2022:Arnarok_2022.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 378701 specifies model year 2022: https://www.farming-simulator.com/mod.php?mod_id=378701&title=fs2025",
    }
}

vehicles["FS25_C15:L15.xml"] = {
    features = {year = 1984},
    references = {
        "ModHub 372794: https://www.farming-simulator.com/mod.php?mod_id=372794&title=fs2025",
        "Year: Citroen introduced the C15 range in 1984. https://www.media.stellantis.com/em-en/citroen/press/citroen-berlingo-30-years-of-supporting-active-life-and-a-special-edition-to-mark-the-occasion",
    }
}

vehicles["FS25_CanAm_MaverickX3:xml/maverick_X3.xml"] = {
    features = {year = 2017},
    variants = {
        {configurations = {motor = 3}, features = {year = 2018}},
        {configurations = {motor = 6}, features = {year = 2018}},
    },
    references = {
        "ModHub 351326: https://www.farming-simulator.com/mod.php?mod_id=351326&title=fs2025",
        "Year: Original two-seat Maverick X3 introduced for 2017. https://ir.brp.com/news-releases/news-release-details/brp-sets-standard-performance-side-side-vehicles-new-flagship/",
        "Year: The X rc option was added for 2018. Both transmissions use the same model year. https://can-am.brp.com/content/dam/canam-offroad/Global/MY2018/Documents/Specs/English/Maverick%20X3/2018_Maverick_X3_X_rc_Turbo_R%20_EN.pdf#page=1",
    }
}

vehicles["FS25_CanAm_MaverickX3:xml/maverick_X3_FourDoors.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 351326: https://www.farming-simulator.com/mod.php?mod_id=351326&title=fs2025",
        "Year: Four-seat Maverick X3 MAX introduced for 2017. https://investors.brp.com/news-releases/news-release-details/brp-revolutionizes-multi-passenger-performance-market-2017",
    }
}

vehicles["FS25_Cooper_S:xml/Cooper.xml"] = {
    features = {year = 1964},
    references = {
        "ModHub 375362: https://www.farming-simulator.com/mod.php?mod_id=375362&title=fs2025",
        "Year: The XML specifies the 1275 cc A-series Cooper S introduced in 1964. https://www.press.bmwgroup.com/ireland/article/attachment/T0330396EN/477002#page=1",
    }
}

vehicles["FS25_defender:defender.xml"] = {
    features = {year = 1990},
    references = {
        "ModHub 368467: https://www.farming-simulator.com/mod.php?mod_id=368467&title=fs2025",
        "Year: The Defender name appeared in 1990 on the 90/110 range represented here. https://www.landrover.com/defender-world/heritage/the-defender-story.html",
    }
}

vehicles["FS25_defender_crossplay:protector.xml"] = {
    features = {year = 1990},
    references = {
        "ModHub 368468: https://www.farming-simulator.com/mod.php?mod_id=368468&title=fs2025",
        "Year: Protector is the crossplay counterpart of ModHub 368467, the original Defender 90/110. https://www.landrover.com/defender-world/heritage/the-defender-story.html",
    }
}

vehicles["FS25_F100_Pickup_1956:xml/F100_1956.xml"] = {
    features = {year = 1956},
    references = {
        "ModHub 361135 specifies model year 1956: https://www.farming-simulator.com/mod.php?mod_id=361135&title=fs2025",
    }
}

vehicles["FS25_FordRanger2017:ranger2017.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 350608 specifies model year 2017: https://www.farming-simulator.com/mod.php?mod_id=350608&title=fs2025",
    }
}

vehicles["FS25_johnDeere_XUV865M:xuv865M.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 367090: https://www.farming-simulator.com/mod.php?mod_id=367090&title=fs2025",
        "Year: Both XUV865M and XUV835M were introduced for model year 2018. https://crossimplement.com/news/article/2017/08/2018-full-size-gator-crossover-utility-vehicles-xuv835m-xuv865m",
    }
}

vehicles["FS25_JW_4x4:xml/JW_4x4.xml"] = {
    features = {year = 1941},
    references = {
        "ModHub 352973: https://www.farming-simulator.com/mod.php?mod_id=352973&title=fs2025",
        "Year: The military body and 60 hp stock engine match the Willys MB introduced in 1941. https://www.jeep.com/history/1940s.html",
    }
}

vehicles["FS25_L15_crossplay:L15.xml"] = {
    features = {year = 1984},
    references = {
        "ModHub 372798: https://www.farming-simulator.com/mod.php?mod_id=372798&title=fs2025",
        "Year: The L15 is the crossplay counterpart of ModHub 372794, based on the 1984 Citroen C15. https://www.media.stellantis.com/em-en/citroen/press/citroen-berlingo-30-years-of-supporting-active-life-and-a-special-edition-to-mark-the-occasion",
    }
}

vehicles["FS25_L200_2015:L200_2015.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 377393 specifies model year 2015: https://www.farming-simulator.com/mod.php?mod_id=377393&title=fs2025",
    }
}

vehicles["FS25_Lizard_Conguito_P50:xml/Conguito.xml"] = {
    features = {year = 1962},
    references = {
        "ModHub 365813: https://www.farming-simulator.com/mod.php?mod_id=365813&title=fs2025",
        "Year: The single-seat, three-wheel P50 body follows the original Peel P50 introduced in 1962. https://www.britishmotormuseum.co.uk/online-collections/details-page?row_id=214724204365",
    }
}

vehicles["FS25_Lizard_F100:f100.xml"] = {
    features = {year = 1973},
    references = {
        "ModHub 358449: https://www.farming-simulator.com/mod.php?mod_id=358449&title=fs2025",
        "Year: First year of the 1970s F-100 Ranger generation represented on ModHub. https://carsd.bonhams.com/auction/31959/lot/57/1973-ford-f100-ranger-xlt-chassis-no-f10yr062362/",
    }
}

vehicles["FS25_Lizard_F150:f150.xml"] = {
    features = {year = 1987},
    references = {
        "ModHub 359342: https://www.farming-simulator.com/mod.php?mod_id=359342&title=fs2025",
        "Year: Flat grille and flush headlights match the 1987 F-Series redesign shown on ModHub. https://www.caranddriver.com/features/g23897696/ford-f-series-pickup-truck-history/?slide=12",
    }
}

vehicles["FS25_Lizard_G1500:xml/Vandura.xml"] = {
    features = {year = 1985},
    references = {
        "ModHub 370743: https://www.farming-simulator.com/mod.php?mod_id=370743&title=fs2025",
        "Year: Vandura.xml specifies the 4.3 L V6 introduced for 1985. https://xr793.com/wp-content/uploads/2021/11/1985-GMC-Truck.pdf#page=7",
    }
}

vehicles["FS25_lizard_rumblerVan_pack_crossplay:vehicles/lizard/rumblerVan/rumblerVan.xml"] = {
    features = {year = 2005},
    references = {
        "ModHub 328220: https://www.farming-simulator.com/mod.php?mod_id=328220&title=fs2025",
        "Year: Vehicle Years 1.0.0.6 assigns 2005 to all twelve wheelbase and roof variants in this same Rumbler Van pack.",
    }
}

vehicles["FS25_LizardF1000_1998:f1000_98.xml"] = {
    features = {year = 1998},
    references = {
        "ModHub 359623 specifies model year 1998: https://www.farming-simulator.com/mod.php?mod_id=359623&title=fs2025",
    }
}

vehicles["FS25_LizardF100:F100.xml"] = {
    features = {year = 1975},
    references = {
        "ModHub 363418 specifies model year 1975: https://www.farming-simulator.com/mod.php?mod_id=363418&title=fs2025",
    }
}

vehicles["FS25_LizardHillux2013:hillux2013.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 367401 specifies model year 2013: https://www.farming-simulator.com/mod.php?mod_id=367401&title=fs2025",
    }
}

vehicles["FS25_LizardVairogsVintagePickup1938:vehicles/vairog/vairog.xml"] = {
    features = {year = 1938},
    references = {
        "ModHub 369954 specifies model year 1938: https://www.farming-simulator.com/mod.php?mod_id=369954&title=fs2025",
    }
}

vehicles["FS25_MAN_TGE_Van:TGE_L2H2.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 371748 specifies model year 2018: https://www.farming-simulator.com/mod.php?mod_id=371748&title=fs2025",
    }
}

vehicles["FS25_MAN_TGE_Van:TGE_L2H2_ELW.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 371748 specifies model year 2018: https://www.farming-simulator.com/mod.php?mod_id=371748&title=fs2025",
    }
}

vehicles["FS25_MAN_TGE_Van:TGE_L2H2_MTW.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 371748 specifies model year 2018: https://www.farming-simulator.com/mod.php?mod_id=371748&title=fs2025",
    }
}

vehicles["FS25_Mitsubishi_L200_2015:L200_2015.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 377405 specifies model year 2015: https://www.farming-simulator.com/mod.php?mod_id=377405&title=fs2025",
    }
}

vehicles["FS25_Ranger2017:ranger2017.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 346114 specifies model year 2017: https://www.farming-simulator.com/mod.php?mod_id=346114&title=fs2025",
    }
}

vehicles["FS25_Rangler_Unlimited_4x4:xml/Rangler_Unlimited.xml"] = {
    features = {year = 2007},
    references = {
        "ModHub 362407: https://www.farming-simulator.com/mod.php?mod_id=362407&title=fs2025",
        "Year: Four-door Wrangler Unlimited JK chassis introduced for 2007. The Hellcat conversion is aftermarket. https://www.jeep.com/history/2000s.html",
    }
}

vehicles["FS25_series200_service:series200.xml"] = {
    features = {year = 1974},
    references = {
        "ModHub 368805: https://www.farming-simulator.com/mod.php?mod_id=368805&title=fs2025",
        "Year: same International Series 200 chassis as Vehicle Years 1.0.0.6, base_data_vehicles_international_series200_series200.xml.",
    }
}

vehicles["FS25_skodaFabia2027:fabia.xml"] = {
    features = {year = 2027},
    references = {
        "ModHub 377243 specifies model year 2027: https://www.farming-simulator.com/mod.php?mod_id=377243&title=fs2025",
    }
}

vehicles["FS25_tigrecar3200:xml/tigrecar3200.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 365173: https://www.farming-simulator.com/mod.php?mod_id=365173&title=fs2025",
        "Year: same 19 hp Tigrecar 3200 GST as Vehicle Years 1.0.0.6, base_data_vehicles_antonioCarraro_tigrecar3200_tigrecar3200.xml.",
    }
}

vehicles["FS25_ToyotaHilux2013:hilux2013.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 367419 specifies model year 2013: https://www.farming-simulator.com/mod.php?mod_id=367419&title=fs2025",
    }
}

vehicles["FS25_Volkswagen_Amarok_2022:Amarok_2022.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 378702 specifies model year 2022: https://www.farming-simulator.com/mod.php?mod_id=378702&title=fs2025",
    }
}

-- NEXAT carries its working module inside the C-shaped frame, so the size-based
-- points end up in the empty module bay. Keep them on the outer wall of the main
-- beam (x = 1.745), which no module, wheel leg or swivelling cab covers.
-- The radiator point is on the rear cooler housing, behind the module bay.
vehicles["pdlc_nexatPack:vehicles/nexat/widespanVehicle/widespanVehicle.xml"] = {
    features = {
        servicePoints = {
            inspectionMarker = {1.79, 1.70, 5.30},
            batteryMarker = {1.79, 1.72, 0.70},
            motorOilFill = {1.79, 1.90, -3.60},
            motorOilDrain = {1.66, 1.50, -3.60}, motorOilMarker = {1.66, 1.50, -3.60},
            coolantFill = {1.79, 1.90, -2.60},
            coolantDrain = {1.66, 1.50, -2.60}, coolantMarker = {1.66, 1.50, -2.60},
            transmissionHydraulicOilFill = {1.79, 1.90, 2.40},
            transmissionHydraulicOilDrain = {1.66, 1.50, 2.40}, transmissionHydraulicOilMarker = {1.66, 1.50, 2.40},
            hydraulicOilFill = {1.79, 1.90, 3.60},
            hydraulicOilDrain = {1.66, 1.50, 3.60}, hydraulicOilMarker = {1.66, 1.50, 3.60},
            airFilterMarker = {1.62, 1.99, -6.48},
            airIntakeMarker = {1.79, 2.07, -4.97},
            radiatorMarker = {0.40, 1.98, -7.78},
            hitchLubricationMarker = {1.66, 1.50, -5.30},
            chassisLubricationMarker = {1.66, 1.50, 5.90}
        }
    },
    references = {
        "Claude estimate: point positions measured from in-game screenshots of NEXAT Pack 1.3.1.0 (outer beam wall, air filter housing, rear cooler); filters are in xml/servicePoints.xml"
    }
}

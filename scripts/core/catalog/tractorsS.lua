-- ==========================================================
--               CATALOG: SMALL TRACTORS (tractorsS)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Year-only entries supplement Vehicle Years 1.0.0.6 by exact store XML.
-- Use the represented generation's year unless the selected configuration dates it more precisely.
local vehicles = ADS_VehicleCatalog.vehicles

-- Landini Rex 4 (70-102 hp). Standard tandem pump: 50 l/min for the lift and
-- valves, a separate 28 l/min steering pump. The brochure states no pressure.
vehicles["basegame:data/vehicles/landini/seriesREX4/seriesREX4.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 50,
            ratedRpm = 2200, rearLiftCapacityKg = 2700,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: REX4 GT Deutz 2.9 L4: https://www.landini-tractors.com.au/Landini/Brochures/Rex4.pdf",
        "Cold start: Deutz 2.9 L4 workshop manual W 63-02-01, cylinder glow plugs: https://www.scribd.com/document/931503143/ZW65-6-ZW75-6-ZW95-6-DEUTZ-TD2-9",
        "Landini Rex 4 V brochure 2017 (agromaquinaria.es)",
        "Claude estimate: sharedTransmissionCircuit"
    }
}

-- Antonio Carraro Mach 4R (98 hp): 160 bar, rear lift 2400 kg. The brochure offers up to 51 l/min.
-- The retained 55 l/min is a class estimate, within 10% of that option; standard pump flow is unverified.
vehicles["basegame:data/vehicles/antonioCarraro/mach4R/mach4R.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            reliefPressureBar = 160,
            pumpType = "gear", pumpFlowLpm = 55, rearLiftCapacityKg = 2400,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"Antonio Carraro Mach 4 R 98 hp technical data: https://exportpagescdn.net/v2/pdfs/product/14d797db-331a-11eb-8cb1-0cc47a40e97c/four-crawler-tractor-mach-4r-by-antonio-carraro-spa.pdf", "Claude estimate: pumpType, pumpFlowLpm, separateSteeringPump, sharedTransmissionCircuit"}
}

-- Antonio Carraro Tony TTR 10900: standard gear pump 44.4 l/min at 2400 rpm (52.6 optional), 160 bar.
-- The same Aggregat 2 pump supplies the lift, remotes and steering; rear lift remains a 2400 kg analogy.
vehicles["basegame:data/vehicles/antonioCarraro/tony10900TTR/tony10900TTR.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            reliefPressureBar = 160, ratedRpm = 2400,
            pumpType = "gear", pumpFlowLpm = 44.4, rearLiftCapacityKg = 2400,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"Antonio Carraro Tony TTR 10900 operator manual 00-0220, January 2020, pp. 282-283: https://de.scribd.com/document/689770087/BAL-TTR-Tony", "Claude estimate: rearLiftCapacityKg, sharedTransmissionCircuit"}
}

-- Case IH Farmall C (90-117 hp): open-centre implement pump 82 l/min (optional, the only figure published),
-- rear lift 4700 kg at the ball ends.
vehicles["basegame:data/vehicles/caseIH/farmall120C/farmall120C.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 82, rearLiftCapacityKg = 4700,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"Farmall C brochure (storyblok), Farmall 100C/120C table", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Vestrum 100-130: PFC 110 l/min, 200 bar, rear lift 5600 kg.
-- The listed Vestrum 130 CVX has a separate 36 l/min steering pump; steering evidence is dealer specification.
vehicles["basegame:data/vehicles/caseIH/vestrum130/vestrum130.xml"] = {
    features = {
        year = 2019,
        engine = {electronicControl = true, injectionType = "commonRail"},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 5600,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Case IH Vestrum 100-130 CVXDrive launch at SIMA 2019, FPT 4.5 L common-rail injection: https://media.cnh.com/emea/case-ih/new-case-ih-vestrum-cvxdrive-combines-big-tractor-features--with-premium-specifications-and-compact-/s/2d3c0d70-334c-4b51-a44a-01ea15cc99b9",
        "Case IH Vestrum brochure, hydraulic specifications: https://jhfitzpatrick.ie/wp-content/uploads/2019/07/Vestrum_cvxdrive.pdf",
        "Vestrum 130 CVX dealer specification (36 l/min steering pump, common gearbox/hydraulic oil): https://www.intractor.com/ads/open-field-tractors-up-to-130-hp/case-ih-vestrum-130-cvx-new.htm"
    }
}

-- Claas Arion 410-470: base open-centre system 60 l/min, 195 bar. Optional systems deliver 100, 110 or 150 l/min.
-- The base 410/420 rear lift is 4500 kg; larger-model and LS lift options are not represented by this shared entry.
vehicles["basegame:data/vehicles/claas/arion400/arion400.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 195, rearLiftCapacityKg = 4500,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"CLAAS Arion 400 brochure (base 60 l/min, optional 100/110/150): https://www.claas.com/caas/claas/media/67316/data/32160d34c40a75a7a5fbf6620b221834", "Konedata: Claas Arion 410-470 (2021), 410/420 rear lift 4500 kg", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Deutz-Fahr 6C RVshift (6115C-6135C): standard gear pump 90 l/min (LS 120 optional),
-- rear lift 5000 kg (7000 optional), front 3000 kg, independent steering pump. Common oil is a model estimate.
vehicles["basegame:data/vehicles/deutzFahr/series6C/series6C.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, rearLiftCapacityKg = 5000, frontLiftCapacityKg = 3000,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Stage V RVshift 6115 C to 6135 C use the TCD 3.6 L4: https://www.deutz-fahr.com/media/article_308.9003.3.4-0_Serie_6_C_EN.pdf#page=2",
        "Cold start: Deutz TCD 3.6 L4 workshop manual, cylinder head glow plugs and connecting rail: https://www.scribd.com/document/745282773/Deutz-TD3-6-L4-TCD3-6-L4-Engine-Service-Manual-PRIME-A-280-paginas",
        "Deutz-Fahr Series 6C brochure, hydraulics and linkage: https://www.deutz-fahr.com/media/308.8905.3.4-1_Serie_6_C_EN.pdf",
        "Deutz-Fahr Series 6C RVshift technical data: https://www.deutz-fahr.com/media/308.8919.3.4-0_Serie_6C_FARMotion_LRC_EN_JB7RHyK.pdf",
        "Review estimate: sharedTransmissionCircuit true for the conventional RVshift tractor; dedicated clean-oil reservoir not established"
    }
}

-- Fendt 200 V Vario: dual gear pump 75 l/min, rear lift 2828 kg, front 2426 kg.
-- Transmission and working hydraulics have separate oil supplies.
vehicles["basegame:data/vehicles/fendt/vario200/vario200.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 75, rearLiftCapacityKg = 2828, frontLiftCapacityKg = 2426,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "none"
        }
    },
    references = {
        "DPF: https://www.fendt.com/int/geneva-assets/widget/14290/661847-fendt200vfpvariogen3-2001-pl796-en-web.pdf#page=6",
        "Fendt 200 V/F/P Vario technical data (lift values converted from daN)", "Fendt 200 V/F/P separate transmission/hydraulic oil: https://www.fendt.com/us/products/tractors/fendt-200-vfp-vario", "Claude estimate: separateSteeringPump"}
}

-- Fendt 300 Vario Gen4: LS pump 110 l/min (Profi; Power also offers tandem gear pumps),
-- rear lift 6078 kg, front 3192 kg. Transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/fendt/vario300/vario300.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, rearLiftCapacityKg = 6078, frontLiftCapacityKg = 3192,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www.fendt.com/int/geneva-assets/widget/14290/619370-fendt300vario-2002-pl796-en-web.pdf#page=9",
        "Fendt 300 Vario Gen4 technical data (lift values converted from daN)", "Fendt 300 Vario Gen4 brochure, pp. 20-21 (separate oil supplies): https://grapak.hr/storage/_sites/grapakkorpo/app/media/document/425-fendt_300_vario_katalog_hr.pdf", "Claude estimate: separateSteeringPump"}
}

-- Fendt 500 Vario: LS pump 75 l/min (Power), 110 (Profi), 158 optional; 110 is retained.
-- Rear lift 7890 kg; transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/fendt/vario500/vario500.xml"] = {
    features = {
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 7890,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "DPF: https://www.fendt.com/es/geneva-assets/article/125671/702098-fendt500vario-2101-es-v2.pdf#page=7",
        "Konedata: Fendt 512-516 Vario (2021), hydraulic flow, pressure and rear lift", "Fendt 500 Vario brochure, pp. 20-21 (separate oil supplies): https://device.report/m/b67aa42c830c65eaf1cac54ffdea36204c2689eae9f34a914409ca7ec9b5b3a7", "Claude estimate: separateSteeringPump"}
}

-- Iseki TJW1233 (123 hp): published rear lift 53940 N (5500 kgf).
-- The 66 l/min open-centre pump remains a TJW105 analogy, not a published TJW1233 specification.
vehicles["basegame:data/vehicles/iseki/seriesTJW/seriesTJW.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 66, rearLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Iseki TJW1233 TCD 4.1 L4: https://tym-new.euwest01.umbraco.io/media/alblnk4i/tjw1233-product-brochure.pdf#page=4",
        "Cold start: Deutz TCD 4.1 L4, intake heating flange W 22-05-01: https://www.scribd.com/document/981126764/DEUTZ-4-1-Workshop-Manual",
        "Iseki TJW3 brochure, TJW1233 specifications: https://products.iseki.co.jp/cms/upload/pdf/catalog/TJW3_2022.4.pdf",
        "Claude estimate: pumpType, pumpFlowLpm (TractorData TJW105 analogy), separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- John Deere 3650: closed-centre constant-pressure variable-displacement piston pump, not open-centre gear.
-- ADS has no constant-pressure type: loadSensing is a variable-pump approximation, not the real control system.
-- The retained 84 l/min is the larger pump option; 190 bar and 5690 kg lift are retained regional figures.
-- Steering is estimated as priority-fed from the main high-pressure circuit, rather than a dedicated steering pump.
vehicles["basegame:data/vehicles/johnDeere/series3650/series3650.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 84, reliefPressureBar = 190, rearLiftCapacityKg = 5690,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Deere 3650 ether starting aid tube R79818: https://shop.deere.com/us/product/R79818%3A-Ether-Starting-Aid-Tube/p/R79818",
        "John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation",
        "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)",
        "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found",
        "Claude estimate: sharedTransmissionCircuit",
        "John Deere TM4443, fuel and steering systems: https://jdservicemanual.com/pdf/JOHN%20DEERE%203050%203350%203650%20TRACTOR%20Service%20Manual.pdf"
    }
}

-- John Deere 6M (110-155 hp): pressure and flow compensated (load sensing) 80 l/min, 114 l/min optional;
-- rear hitch 6000 kg (6125M, optional) and front hitch 4000 kg. Pressure is not published.
vehicles["basegame:data/vehicles/johnDeere/series6M/series6M.xml"] = {
    features = {
        year = 2025,
        engine = {electronicControl = true, dieselParticulateFilter = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 114, rearLiftCapacityKg = 6000, frontLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "DPF: https://cdn.asp.events/CLIENT_Briefing_1C55814B_5056_B739_544022F19077A8D2/sites/croptec-2023/media/libraries/exhibitor-brochures/40877-6M.pdf#page=29",
        "Year: Deere lists the new compact 6M series as MY2025. https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_6Ms_excluding6M_115_01Jul2024.pdf#page=1",
        "deere.com 6M brochure (4p-tractor-6m-eng)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Lindner Lintrac 130 (136 hp): Bosch variable-displacement pump 88 l/min (100 optional), rear lift 4900 kg.
vehicles["basegame:data/vehicles/lindner/lintrac130/lintrac130.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 88, rearLiftCapacityKg = 4900,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Lintrac 130 Perkins Syncro 904J-E36TA: https://www.perkins.com/en_GB/products/sectors/agriculture/case-studies/lindner-lintrac-130.html",
        "Cold start: Perkins M0092609, one glow plug per cylinder: https://www.manualslib.com/manual/2073629/Perkins-904j-E36ta.html",
        "top agrar: Lindner praesentierte stufenlosen Lintrac 130",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Massey Ferguson 5700 S (95-130 hp): standard gear pump 58 l/min (100 with a second pump, 110 with load
-- sensing), 200 bar, lift 5200 kg.
vehicles["basegame:data/vehicles/masseyFerguson/series5700S/series5700S.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 58, reliefPressureBar = 200, rearLiftCapacityKg = 5200,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"Konedata: Massey Ferguson 5709 S-5713 S", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- New Holland TK4 Methane Power (75 hp): 36 l/min implement pump is a diesel TK4.80V analogy.
-- Rear lift 3535 kg is also the published diesel TK4.80V value, used as a closer chassis analogy.
-- The methane prototype hydraulic specification has not been independently confirmed.
vehicles["basegame:data/vehicles/newHolland/tk4/tk4.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 36, rearLiftCapacityKg = 3535,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"New Holland diesel TK4.80V: 36 l/min implement pump, separate steering pump, lift 3535 kg: https://agriculture.newholland.com/en/asiapacific/products/agricultural-tractors/tk4", "Review estimate: diesel TK4.80V hydraulics applied to Methane Power prototype; not manufacturer-confirmed for methane", "Claude estimate: sharedTransmissionCircuit", "New Holland biomethane TK prototype derived from TK crawler: https://agriculture.newholland.com/en-us/nar/our-vision/special-projects", "Engine ECU inferred from the dedicated methane engine; hydraulic steering clutch assist inferred from the production TK4"}
}

-- Rigitrac SKH 60: LS axial-piston pump 60 l/min at 1900 rpm, 200 bar; separate steering pump 25 l/min.
-- Front and rear lift use the published continuous 2000 kg ratings; peak lift is not specified.
vehicles["basegame:data/vehicles/rigitrac/skh60/skh60.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            ratedRpm = 1900, frontLiftCapacityKg = 2000,
            pumpType = "loadSensing", pumpFlowLpm = 60, rearLiftCapacityKg = 2000,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Rigitrac SKH 60 Deutz 2.9 L4: https://cdn.website-editor.net/444c2795c30646deb0b3d14b8bbc0b04/files/uploaded/2021_Rigitrac_60_Datenblatt.pdf#page=1",
        "Cold start: Deutz 2.9 L4 workshop manual W 63-02-01, cylinder glow plugs: https://www.scribd.com/document/931503143/ZW65-6-ZW75-6-ZW95-6-DEUTZ-TD2-9",
        "Rigitrac SKH 60 technical data (60 l/min at 1900 rpm, steering 25 l/min, continuous lift 2000/2000 kg): https://www.rigitrac.com/produkte/rigitrac-skh-60/rt-skh-60-technische-informationen/",
        "Claude estimate: sharedTransmissionCircuit"
    }
}

-- Same Virtus 135 RVshift: standard gear pump 90 l/min (LS 120 optional), 200 bar,
-- rear lift 5000 kg (7000 optional). The game inherits Deutz-Fahr 6C; common oil is estimated for both.
vehicles["basegame:data/vehicles/same/virtus135RVShift/virtus135RVShift.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 200, rearLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {"Konedata: Same Virtus 115-135 (2022)", "FS25 same/virtus135RVShift/virtus135RVShift.xml: parentFile deutzFahr/series6C/series6C.xml", "Claude estimate: separateSteeringPump", "Review estimate: sharedTransmissionCircuit true, matching the Deutz-Fahr 6C RVshift analog; reservoir separation unverified"}
}

-- Zetor Crystal 16045 (150 hp, vintage model): lift pump 31 l/min at 1870 rpm and 15.7 MPa (157 bar),
-- rear lift 4000 kg at lower-link ends. The separate PTO-speed micropump is not added to implement flow.
vehicles["basegame:data/vehicles/zetor/crystal16045/crystal16045.xml"] = {
    features = {
        year = 1978,
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            ratedRpm = 1870,
            pumpType = "gear", pumpFlowLpm = 31, reliefPressureBar = 157, rearLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Year: Zetor 16045 Crystal production began in 1978. https://www.tractordata.com/farm-tractors/001/7/3/1733-zetor-16045.html",
        "Cold start: Zetor 16045 operator manual, winter starting with START PILOT or JIKOV injector: https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "OECD test 665 (1979), injection pump and power steering: https://pruefberichte.dlg.org/filestorage/ZETOR-16045_Nr665_1979-engl.pdf"
    }
}

-- Zetor Forterra HSX 120-140: gear pump 70 l/min, retained 190 bar; maximum rear lift 85 kN
-- (about 8670 kgf). Lift force is not the same as permissible transported implement mass.
vehicles["basegame:data/vehicles/zetor/forterraHSX140/forterraHSX140.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190, rearLiftCapacityKg = 8670,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Zetor Forterra HSX, one glow plug per cylinder: https://www.brunosfarmandlawn.com/wp-content/uploads/2022/07/Brochure_Zetor_Forterra-Forterra-HSX.pdf#page=5",
        "Zetor Forterra brochure, pp. 2/14: HSX maximum lift 85 kN, converted with g=9.80665: https://www.zetor.co.uk/data/files/traktor-forterra-en.pdf",
        "Konedata: Forterra HSX/HD (flow, retained pressure)",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Zetor Forterra HSX operator manual (02/2018), electronic engine speed governor on 120/130/140: https://www.manualslib.com/manual/1592351/Zetor-Forterra-Hsx-Series.html"
    }
}

-- Zetor Proxima HS (76-117 hp): 50 l/min (60 in Finland), 190 bar, lift 3970 kg.
vehicles["basegame:data/vehicles/zetor/proximaHS120/proximaHS120.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 190, rearLiftCapacityKg = 3970,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "none"
        }
    },
    references = {
        "Cold start: Zetor Proxima HS glow plug 78006013, HS 80/90 and HS 90-120: https://sklep.kunert.com.pl/pl/p/-Swieca-zarowa-ZETOR-FORTERRA-PROXIMA-MAJOR-80/16183 and https://shop.markomt.sk/en/glow-plug-brisk-78006013/",
        "Konedata: Zetor Proxima HS 80-120",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Zetor Proxima HS operator manual (06/2017), electronic engine speed governor on Stage IV HS 100-120: https://manualzz.com/doc/35483188/zetor-proxima-hs-series-operator-s-manual",
        "FS25 models DEF for every motor option; electronic engine regulation is inferred for the game HS 80/90 from that shared SCR configuration"
    }
}

-- Claas Arion 550 (145-165 hp, shop category tractorsS): load sensing, 110 l/min standard (150 optional),
-- 200 bar, rear hitch 5100 kg at 610 mm.
vehicles["basegame:data/vehicles/claas/arion550/arion550.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            rearLiftCapacityKg = 5100,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {"tractordata.com: Claas Arion 550", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- ==========================================================
--                    MODHUB MEDIUM TRACTOR SECTION
-- ==========================================================

-- Verified ZIP/XML identities from the ModHub medium-tractor listing.
-- Packs are filed by each vehicle XML shop category. Unknown fields retain
-- ADS fallback. Explicitly marked estimates use generation/architecture peers;
-- engine tuning alone does not imply a different hydraulic pump.

-- Fendt 500 Vario: Profi standard 110 l/min, 200 bar; 158 l/min is optional. Separate work oil.
vehicles["FS25_Fendt500VarioGen3:vario500.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 317547 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317547&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf",
        "Equipment assumption: Profi 110 l/min where the XML does not expose Power/Profi hydraulic selection. Power baseline would be 75 l/min."
    }
}

-- Fendt 500 Vario: Profi standard 110 l/min, 200 bar; 158 l/min is optional. Separate work oil.
vehicles["FS25_FendtVarioEvolution:xml/vario500_DS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf",
        "Equipment assumption: Profi 110 l/min where the XML does not expose Power/Profi hydraulic selection. Power baseline would be 75 l/min."
    }
}

-- Fendt 500 Vario: Profi standard 110 l/min, 200 bar; 158 l/min is optional. Separate work oil.
vehicles["FS25_FendtVarioEvolution:xml/vario500_2_DS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 310148 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310148&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf",
        "Equipment assumption: Profi 110 l/min where the XML does not expose Power/Profi hydraulic selection. Power baseline would be 75 l/min."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4040.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4040_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4040B.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 40 Series: constant-pressure closed centre; ADS loadSensing is the available variable-pump
-- approximation.
vehicles["FS25_John_Deere_40_Series:JD_4040_2WDB.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 76, reliefPressureBar = 152
        }
    },
    references = {
        "ModHub 334178 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334178&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/4640",
        "https://ihsg.acepumps.com/johnDeere/4840",
        "Model estimate: effective 76 l/min from ACE maximum tractor supply 20 US gpm, 152 bar from 2200 psi. Smaller 4040/4240/4440 use this same conservative family approximation; exact pump options unconfirmed."
    }
}

-- John Deere 6010: pressure/flow compensated variable hydraulics, including sub-120 hp models; no switch to
-- gear at the horsepower threshold.
vehicles["FS25_JohnDeere6010:johndeere60104cyl.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 60, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 329269 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329269&title=fs2025",
        "https://qualityservicemanual.com/sites/default/files/PC4962%20-%20John%20Deere%206000%2C%206010%2C%206020%20Series%20Tractors%20Maintenance%20Parts%20Catalog%20%28p2-p13%29.pdf",
        "Estimate: 60 l/min standard variable-pump package, 200 bar; the 96 l/min option is not inferred from tuning. Parts catalogue identifies alternative 25/41 cc pumps but does not establish the fitted option."
    }
}

-- John Deere 6030 Comfort/Standard: fixed-flow 65/80 l/min pressure-compensated hydraulics, not the Premium
-- variable PFC pump.
vehicles["FS25_JohnDeere6030comfort:johndeere6030comfort4cyl.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 325097 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=325097&title=fs2025",
        "https://www.jt-liftutleie.no/getfile.php/45/johndeerebrosjyre.pdf",
        "https://ihsg.acepumps.com/johnDeere/6930",
        "Model approximation: factory constant-flow pump with PC valving represented by ADS gear; 6830/6930 standard 80 l/min, smaller standard package 65 l/min. Optional PFC not inferred from horsepower."
    }
}

-- John Deere 6030/7030 Premium: factory pressure-and-flow compensated 110 l/min, 200 bar, including 100 hp
-- models.
vehicles["FS25_JohnDeere6030premium4cyl:johndeere6030Premium4cyl.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 327999 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327999&title=fs2025",
        "https://www.jt-liftutleie.no/getfile.php/45/johndeerebrosjyre.pdf",
        "https://jcsaramago.com/media/catalogs/jd_serie_30_gama_completa.pdf"
    }
}

-- Deutz-Fahr 6C RVshift: standard 90 l/min gear hydraulics, not an automatic LS pump above 120 hp.
vehicles["FS25_DeutzFahrPack:series6C.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 5000, sharedTransmissionCircuit = true, pumpFlowLpm = 90,
            separateSteeringPump = true, pumpType = "gear", frontLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 335594 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335594&title=fs2025",
        "Deutz-Fahr Series 6C brochure, hydraulics and linkage: https://www.deutz-fahr.com/media/308.8905.3.4-1_Serie_6_C_EN.pdf",
        "Deutz-Fahr Series 6C RVshift technical data: https://www.deutz-fahr.com/media/308.8919.3.4-0_Serie_6C_FARMotion_LRC_EN_JB7RHyK.pdf",
        "Review estimate: sharedTransmissionCircuit true for the conventional RVshift tractor; dedicated clean-oil reservoir not established"
    }
}

-- Same Virtus RVshift: standard 90 l/min gear pump (LS 120 optional).
vehicles["FS25_sameFortisVirtus:Virtus.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = true, pumpFlowLpm = 90,
            separateSteeringPump = true, pumpType = "gear", rearLiftCapacityKg = 5000
        }
    },
    references = {
        "ModHub 329609 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329609&title=fs2025",
        "Konedata: Same Virtus 115-135 (2022)",
        "FS25 same/virtus135RVShift/virtus135RVShift.xml: parentFile deutzFahr/series6C/series6C.xml",
        "Claude estimate: separateSteeringPump",
        "Review estimate: sharedTransmissionCircuit true, matching the Deutz-Fahr 6C RVshift analog; reservoir separation unverified"
    }
}

-- International 2+2 3x88/6x88: PFC, effective 68 l/min supply at 183 bar; later Super 70 uses a larger pump.
vehicles["FS25_International_2Plus2Series:IH_EYM_3x88.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 68, reliefPressureBar = 183
        }
    },
    references = {
        "ModHub 335746 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335746&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/3388",
        "https://ihsg.acepumps.com/internationalHarvester/6388",
        "https://ihsg.acepumps.com/internationalHarvester/7488",
        "Model estimate: effective 68/98 l/min from ACE 18/26 US gpm, 183 bar from 2650 psi; nominal displacement flow is not independently confirmed."
    }
}

-- International 2+2 3x88/6x88: PFC, effective 68 l/min supply at 183 bar; later Super 70 uses a larger pump.
vehicles["FS25_International_2Plus2Series:IH_EYM_6x88.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 68, reliefPressureBar = 183
        }
    },
    references = {
        "ModHub 335746 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335746&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/3388",
        "https://ihsg.acepumps.com/internationalHarvester/6388",
        "https://ihsg.acepumps.com/internationalHarvester/7488",
        "Model estimate: effective 68/98 l/min from ACE 18/26 US gpm, 183 bar from 2650 psi; nominal displacement flow is not independently confirmed."
    }
}

-- New Holland TM120-155: standard CCLS effective supply about 106 l/min at 190 bar.
vehicles["FS25_NewHollandTM_series:tm_series.xml"] = {
    features = {
        year = 2002,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 106, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 351137 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351137&title=fs2025",
        "Year: TM120-155 generation introduced in 2002. https://www.tractordata.com/farm-tractors/tractor-brands/newholland/newholland-tractors-year-sorted.html",
        "https://ihsg.acepumps.com/newHolland/tm155",
        "Model estimate: 106 l/min from ACE tractor maximum 28 US gpm, 190 bar from 2750 psi."
    }
}

-- New Holland T6.140/T6.160 Auto Command: standard 125 l/min CCLS; this is the original four-cylinder Auto
-- Command generation.
vehicles["FS25_NewHollandT6000:newHollandT6.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 331469 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=331469&title=fs2025",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c"
    }
}

-- International/Case IH 1255/1455 XL: 1980s mechanical tractor; keep the fixed-pump class even above 120 hp.
vehicles["FS25_CaseIH1455XL2ndGen:xml/caseIH1455.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 308068 v1.0.0.4; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308068&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear 50 l/min, 180 bar for this 125-145 hp mechanical family, below the contemporary Fendt combined tandem 72 l/min. Exact year-specific 1255/1455 pump output unconfirmed."
    }
}

-- International/Case IH 1255/1455 XL: 1980s mechanical tractor; keep the fixed-pump class even above 120 hp.
vehicles["FS25_International1455XL:xml/caseIH1455.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 307961 v1.0.0.4; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=307961&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear 50 l/min, 180 bar for this 125-145 hp mechanical family, below the contemporary Fendt combined tandem 72 l/min. Exact year-specific 1255/1455 pump output unconfirmed."
    }
}

-- Valtra G Active/Versu: standard 110 l/min LS even on G105. G powershift shares transmission oil; CVT has a
-- separate supply.
vehicles["FS25_ValtraPackage:vehicles/gSeries/gSeries.xml"] = {
    features = {
        year = 2020,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, ratedRpm = 2200, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "Year: Original G Series powershift launch in 2020. https://www.valtra.com/news-and-events/News/Valtra-g-series-g125-cvt-active-model-wins-tractor-of-the-Year-2026-utility-category.html",
        "https://www.valtra.nl/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra-g5-series-brochure-en-screen.pdf"
    }
}

-- Valtra G Active/Versu: standard 110 l/min LS even on G105. G powershift shares transmission oil; CVT has a
-- separate supply.
vehicles["FS25_ValtraPackage:vehicles/gSeries/g2B5Series.xml"] = {
    features = {
        year = 2025,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, ratedRpm = 2200, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "Year: G Series CVT unveiled at Agritechnica 2025. https://www.valtra.com/news-and-events/News/Valtra-g-series-g125-cvt-active-model-wins-tractor-of-the-Year-2026-utility-category.html",
        "https://www.valtra.nl/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra-g5-series-brochure-en-screen.pdf"
    }
}

-- Valtra N5 Active/Versu/Direct: standard 115 l/min LS (160/200 optional), separate transmission and
-- hydraulic oils.
vehicles["FS25_ValtraPackage:vehicles/nSeries/nSeries.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 115, ratedRpm = 2200, sharedTransmissionCircuit = false
        }
    },
    variants = {
        {configurations = {beaconLight = 2}, features = {year = 2025}},
    },
    references = {
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "Year: Fifth-generation N Series unveiled in 2021. https://www.valtra.com/int/en/stories/news/valtra-n-series-tractor-wins-red-dot-design-award-2022.html",
        "Year: nSeries.xml uses beaconLight for its MY21/MY25 model year selector.",
        "https://www.valtra.co.uk/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-n5-series-tractor-brochure-en-screen-2021.pdf"
    }
}

-- Fendt 207-211 V Vario in the forest pack: retain the narrow-tractor hydraulic family; tuning does not
-- increase the gear pump.
vehicles["FS25_varioForestEdition:xml/vario200.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 2828, sharedTransmissionCircuit = false, pumpFlowLpm = 75,
            separateSteeringPump = true, pumpType = "gear", frontLiftCapacityKg = 2426
        }
    },
    references = {
        "ModHub 317744 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317744&title=fs2025",
        "Fendt 200 V/F/P Vario technical data (lift values converted from daN)",
        "Fendt 200 V/F/P separate transmission/hydraulic oil: https://www.fendt.com/us/products/tractors/fendt-200-vfp-vario",
        "Claude estimate: separateSteeringPump"
    }
}

-- Fiat-Allis AD9 1980s agricultural dozer: fixed-pump working circuit, not a load-sensing upgrade at 120 hp.
-- Crawler steered by steering clutches and brakes: no hydrostatic steering, no steering oil from the work pump.
vehicles["FS25_FiatAllisAD9:fiatAllisAD9.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 180,
            powerSteering = false
        }
    },
    references = {
        "ModHub 316440 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=316440&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: gear 60 l/min, 180 bar by contemporary 100-160 hp mechanical machinery. Exact AD9 factory pump data and oil separation unconfirmed; unspecified circuit/lift fields retain ADS fallback.",
        "Steering: crawler dozer with clutch-and-brake steering (kingmods.net/en/fs25/mods/66267); powerSteering = false describes the absence of hydrostatic wheel steering."
    }
}

-- ==========================================================
--                     MODHUB SMALL TRACTOR SECTION
-- ==========================================================

-- Verified ZIP/XML identities from the ModHub small-tractor listing.
-- Packs follow each XML shop category. Unknown fields retain ADS fallback.
-- Explicit estimates distinguish effective flow, model analogies and retrofits
-- from confirmed specifications; tuning alone does not change pump hardware.

-- Valtra N5 Active/Versu/Direct: standard 115 l/min LS, separate work oil; 160/200 l/min is an equipment
-- option.
vehicles["FS25_valtraNSeries:nSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 115, ratedRpm = 2200, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 314104 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314104&title=fs2025",
        "https://www.valtra.co.uk/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-n5-series-tractor-brochure-en-screen-2021.pdf"
    }
}

-- Valtra N5 Active/Versu/Direct: standard 115 l/min LS, separate work oil; 160/200 l/min is an equipment
-- option.
vehicles["FS25_valtraNSeriesJT:nSeries.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 115, ratedRpm = 2200, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 375666 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=375666&title=fs2025",
        "Year: Fifth-generation N Series unveiled in 2021. https://www.valtra.com/int/en/stories/news/valtra-n-series-tractor-wins-red-dot-design-award-2022.html",
        "https://www.valtra.co.uk/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-n5-series-tractor-brochure-en-screen-2021.pdf"
    }
}

-- Valtra N5 Active/Versu/Direct: standard 115 l/min LS, separate work oil; 160/200 l/min is an equipment
-- option.
vehicles["FS25_valtra_N_Series:nSeries.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 115, ratedRpm = 2200, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 351767 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351767&title=fs2025",
        "Year: Fifth-generation N Series unveiled in 2021. https://www.valtra.com/int/en/stories/news/valtra-n-series-tractor-wins-red-dot-design-award-2022.html",
        "https://www.valtra.co.uk/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-n5-series-tractor-brochure-en-screen-2021.pdf"
    }
}

-- European Valtra A5: 65 l/min on A75-A95, combined 98 l/min on A105-A135, open centre and common
-- transmission oil.
vehicles["FS25_ValtraA5:ValtraA5.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 98, ratedRpm = 2200, rearLiftCapacityKg = 5200,
            sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 373097 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=373097&title=fs2025",
        "Year: Fifth-generation A Series launch in 2021. https://brandhub.agcocorp.com/content/valtra/en/news-and-events/valtra-introduces-5th-generation-a-series.html",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Equipment assumption: A135 heavy-frame package for the single 135 hp A5 motor supplied by this mod; lift values are published kg despite the brochure table heading saying kN."
    }
}

-- Valtra G Active/Versu: standard 110 l/min LS, including 110 hp G105; shared transmission oil.
vehicles["FS25_Valtra_G_Series:xml/gSeries.xml"] = {
    features = {
        hydraulics = {
            ratedRpm = 2200, sharedTransmissionCircuit = true, pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 337132 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337132&title=fs2025",
        "ModHub 362847 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362847&title=fs2025",
        "https://www.valtra.nl/content/dam/Brands/Valtra/en/Products/Brochures/2025/Valtra-g5-series-brochure-en-screen.pdf"
    }
}

-- Fendt 500 Vario SCR/S4/Gen3: Profi 110 l/min, 200 bar, separate work oil. Optional 158 l/min is not
-- implied by power.
vehicles["FS25_vario500_Communal:vario500.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false, pumpType = "loadSensing",
            pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 376873 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=376873&title=fs2025",
        "Year: FendtONE 500 Vario generation introduced in 2021 (oneDisplays.xml). https://www.fendt.com/uk/fendtone-fendt-500-900-1000-vario-2021",
        "ModHub 317547 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317547&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf",
        "Equipment assumption: Profi 110 l/min where the XML does not expose Power/Profi hydraulic selection. Power baseline would be 75 l/min."
    }
}

-- Fendt 500 Vario: XML equipment selector distinguishes Power LS 75 l/min from Profi/ProfiPlus LS 110 l/min;
-- 158 l/min option is not inferred.
vehicles["FS25_Fendt500VarioSeries:i3d/vario500.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false
        }
    },
    variants = {
        {configurations = {design4 = 1}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 2}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 5}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design4 = 6}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design4 = 7}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design4 = 8}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 322593 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322593&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf"
    }
}

-- Fendt 500 Vario: XML equipment selector distinguishes Power LS 75 l/min from Profi/ProfiPlus LS 110 l/min;
-- 158 l/min option is not inferred.
vehicles["FS25_Fendt500VarioSeries:i3d/vario500S4.xml"] = {
    features = {
        year = 2016,
        equipment = {hasFrontDrivenAxle = true},
        fluidCapacities = {
            motorOilLiters = 10, coolantLiters = 31,
            transmissionHydraulicOilLiters = 28, hydraulicOilLiters = 69
        },
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false,
            frontLiftCapacityKg = 3500, rearLiftCapacityKg = 7900
        }
    },
    variants = {
        {configurations = {design4 = 1}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 2}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design4 = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 322593 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322593&title=fs2025",
        "Fendt 500 Vario (2016): 4WD, front/rear lifts 3420/7780 daN rounded to 100 kgf: https://www.kcequipment.com.au/wp-content/uploads/Fendt-500-Vario-2016-Brochure.pdf#page=34",
        "Fendt 500 Vario Stufe S4 service fills, pp. 13-14: https://www.agcopartsandservice.com/content/dam/multisite/multi-brand/parts/eme/multi-country/documents/apands-com-de/Fendt_Lubricants_Guide_DE_2020-21.pdf#page=13",
        "DLG 514 Vario S4: 69 L hydraulic reservoir, 55 L available to implements: https://pruefberichte.dlg.org/filestorage/Fendt-514-Vario-S4_Powermix_de.pdf#page=2"
    }
}

-- Fendt 500 Vario: XML equipment selector distinguishes Power LS 75 l/min from Profi/ProfiPlus LS 110 l/min;
-- 158 l/min option is not inferred.
vehicles["FS25_Fendt500VarioSeries:i3d/vario500SCR.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false
        }
    },
    variants = {
        {configurations = {design4 = 1}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 2}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 75
        }}},
        {configurations = {design4 = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design4 = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 322593 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322593&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/article/125539/699832-fendt500vario-2101-en.pdf"
    }
}

-- Fendt 300 Vario: verified equipment selector distinguishes Power fixed-flow 84 l/min from Profi/ProfiPlus
-- LS 110 l/min. Separate work oil.
vehicles["FS25_Fendt300VarioGen4:vario300.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 6078, sharedTransmissionCircuit = false, separateSteeringPump = false,
            frontLiftCapacityKg = 3192, reliefPressureBar = 200
        }
    },
    variants = {
        {configurations = {design = 1}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }}},
        {configurations = {design = 2}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }}},
        {configurations = {design = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design = 5}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design = 6}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 316549 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=316549&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/widget/14294/185174-fendt300vario-1901-en.pdf",
        "https://grapak.hr/storage/_sites/grapakkorpo/app/media/document/425-fendt_300_vario_katalog_hr.pdf",
        "Missing equipment selection retains ADS pump fallback; no implicit Power/Profi selection."
    }
}

-- Fendt 300 Vario: verified equipment selector distinguishes Power fixed-flow 84 l/min from Profi/ProfiPlus
-- LS 110 l/min. Separate work oil.
vehicles["FS25_Fendt300VarioSeries:i3d/vario300.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 6078, sharedTransmissionCircuit = false, separateSteeringPump = false,
            frontLiftCapacityKg = 3192, reliefPressureBar = 200
        }
    },
    variants = {
        {configurations = {design2 = 1}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }}},
        {configurations = {design2 = 2}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }}},
        {configurations = {design2 = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design2 = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design2 = 5}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design2 = 6}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 324842 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324842&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/widget/14294/185174-fendt300vario-1901-en.pdf",
        "https://grapak.hr/storage/_sites/grapakkorpo/app/media/document/425-fendt_300_vario_katalog_hr.pdf",
        "Missing equipment selection retains ADS pump fallback; no implicit Power/Profi selection."
    }
}

-- Fendt 300 Vario: verified equipment selector distinguishes Power fixed-flow 84 l/min from Profi/ProfiPlus
-- LS 110 l/min. Separate work oil.
vehicles["FS25_Fendt300VarioSeries:i3d/vario300S4.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, sharedTransmissionCircuit = false
        }
    },
    variants = {
        {configurations = {design2 = 1}, features = {hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }}},
        {configurations = {design2 = 2}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
        {configurations = {design2 = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }}},
    },
    references = {
        "ModHub 324842 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324842&title=fs2025",
        "https://www.fendt.com/au/geneva-assets/widget/14294/185174-fendt300vario-1901-en.pdf",
        "https://grapak.hr/storage/_sites/grapakkorpo/app/media/document/425-fendt_300_vario_katalog_hr.pdf",
        "Missing equipment selection retains ADS pump fallback; no implicit Power/Profi selection."
    }
}

-- Fendt 207-211 V Vario narrow tractor: original hydraulic family retained, including tuning options.
vehicles["FS25_Fendt200_palatina:xml/vario200.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            rearLiftCapacityKg = 2828, sharedTransmissionCircuit = false, pumpFlowLpm = 75,
            separateSteeringPump = true, pumpType = "gear", frontLiftCapacityKg = 2426
        }
    },
    references = {
        "ModHub 362935 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=362935&title=fs2025",
        "Year: 200 V Vario with FendtONE (oneDisplays.xml), Gen3 MY2021. https://www.landtechnikmagazin.de/traktoren/fendt-lanciert-generation-200-vario-standard-spezialtraktoren-8866",
        "Fendt 200 V/F/P Vario technical data (lift values converted from daN)",
        "Fendt 200 V/F/P separate transmission/hydraulic oil: https://www.fendt.com/us/products/tractors/fendt-200-vfp-vario",
        "Claude estimate: separateSteeringPump"
    }
}

-- Antonio Carraro Tony TTR 10900: original implement pump; 98 hp does not imply the generic 79 l/min supply.
vehicles["FS25_ACTonyTTR10900_ISGM:tony10900TTR.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 160, sharedTransmissionCircuit = true, pumpFlowLpm = 44.4,
            separateSteeringPump = false, rearLiftCapacityKg = 2400, ratedRpm = 2400, pumpType = "gear"
        }
    },
    references = {
        "ModHub 337868 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337868&title=fs2025",
        "Antonio Carraro Tony TTR 10900 operator manual 00-0220, January 2020, pp. 282-283: https://de.scribd.com/document/689770087/BAL-TTR-Tony",
        "Claude estimate: rearLiftCapacityKg, sharedTransmissionCircuit"
    }
}

-- Lindner Lintrac 130: variable pump 88 l/min, not optional 100; separate working oil.
vehicles["FS25_Lintrac_130:lintrac130.xml"] = {
    features = {
        year = 2019,
        hydraulics = {
            rearLiftCapacityKg = 4900, sharedTransmissionCircuit = false, pumpFlowLpm = 88,
            separateSteeringPump = false, pumpType = "loadSensing"
        }
    },
    references = {
        "ModHub 369004 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=369004&title=fs2025",
        "Year: Lintrac 130 production from 2019. https://www.lectura-specs.com/en/model/agricultural-machinery/4wd-tractors-lindner/lintrac-130-11741056",
        "top agrar: Lindner praesentierte stufenlosen Lintrac 130",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- CLAAS ARION 400: base 60 l/min open centre, not optional 100/110/150; power boost does not install LS.
vehicles["FS25_Claas_Arion_400:arion400.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            reliefPressureBar = 195, sharedTransmissionCircuit = true, pumpFlowLpm = 60,
            separateSteeringPump = true, pumpType = "gear", rearLiftCapacityKg = 4500
        }
    },
    references = {
        "ModHub 369877 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=369877&title=fs2025",
        "Year: ARION 470 joined the updated 400 range in 2021. https://www.claas.com/caas/v1/media/1126670/data/585b360452476d97f30f627aa4308dee#page=1",
        "CLAAS Arion 400 brochure (base 60 l/min, optional 100/110/150): https://www.claas.com/caas/claas/media/67316/data/32160d34c40a75a7a5fbf6620b221834",
        "Konedata: Claas Arion 410-470 (2021), 410/420 rear lift 4500 kg",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"
    }
}

-- Case IH Farmall C: retained 82 l/min high-flow gear package, independent steering. This is an equipment
-- assumption, not a boost-dependent pump.
vehicles["FS25_CaseIH_Farmall_C_Series:farmall120C.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 4700, sharedTransmissionCircuit = true, pumpFlowLpm = 82,
            separateSteeringPump = true, pumpType = "gear"
        }
    },
    references = {
        "ModHub 324070 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324070&title=fs2025",
        "Farmall C brochure (storyblok), Farmall 100C/120C table",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Equipment assumption: retained high-flow gear option of the existing Farmall C catalog; exact fitted package is not encoded in this mod."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_Zetor_Crystal_16045:xml/crystal16045.xml"] = {
    features = {
        year = 1978,
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 355076 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=355076&title=fs2025",
        "Year: Zetor 16045 Crystal production began in 1978. https://www.tractordata.com/farm-tractors/001/7/3/1733-zetor-16045.html",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_Zetor_crystal16045:crystal_16045.xml"] = {
    features = {
        year = 1978,
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 358214 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=358214&title=fs2025",
        "Year: Zetor 16045 Crystal production began in 1978. https://www.tractordata.com/farm-tractors/001/7/3/1733-zetor-16045.html",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal12011.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal12045.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal16045.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal12111.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal12145.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor Crystal 16045: vintage lift pump 31 l/min at 1870 rpm, 157 bar, 4000 kg lift; not modern Crystal HD.
vehicles["FS25_zetor6:xml/crystal16145.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 157, sharedTransmissionCircuit = true, pumpFlowLpm = 31,
            separateSteeringPump = true, rearLiftCapacityKg = 4000, ratedRpm = 1870, pumpType = "gear"
        }
    },
    references = {
        "ModHub 308507 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308507&title=fs2025",
        "Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Family analogy: 12011/12045/12111/12145/16145 use the original 10011-16045 manual hydraulic envelope; precise lift by build is unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/385.xml"] = {
    features = {
        year = 1969,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: C-385 production began in July 1969. https://profitechnika.pl/articles/raporty/ursus-historia-ciezkiej-serii-ciagnikow-2342372",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/385A.xml"] = {
    features = {
        year = 1975,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Four-wheel-drive C-385A production began in 1975. https://profitechnika.pl/articles/raporty/ursus-historia-ciezkiej-serii-ciagnikow-2342372",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/902.xml"] = {
    features = {
        year = 1981,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 902/904 and 1002/1004 production from 1981. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/904.xml"] = {
    features = {
        year = 1981,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 902/904 and 1002/1004 production from 1981. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/1002.xml"] = {
    features = {
        year = 1981,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 902/904 and 1002/1004 production from 1981. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/1004.xml"] = {
    features = {
        year = 1981,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 902/904 and 1002/1004 production from 1981. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/912.xml"] = {
    features = {
        year = 1985,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 912 production from 1985. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/914.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 914 and 1014 production from 1984. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/1012.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 1012 production from 1984. https://www.xn--meb.pisz.pl/Ursus_1012",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_ursus4:xml/1014.xml"] = {
    features = {
        year = 1984,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 354144 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354144&title=fs2025",
        "Year: Ursus 914 and 1014 production from 1984. https://www.tractordata.com/farm-tractors/tractor-brands/ursus/ursus-tractors-series.html",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal8011.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal8045.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal10011.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal10045.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal8111.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal8145.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal10111.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor 8011-10145 / Ursus C385-1014: conventional shared-transmission gear circuit. Higher-power variants
-- retain the same pump.
vehicles["FS25_zetor4:xml/crystal10145.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 31, ratedRpm = 1870, reliefPressureBar = 157,
            rearLiftCapacityKg = 3000, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 328871 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328871&title=fs2025",
        "https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG",
        "Estimate: 31 l/min at 1870 rpm and 157 bar by related original Zetor 10011-16045 hydraulics; rear lift 3000 kg for the 76-96 hp four-cylinder chassis. Exact smaller Zetor/Ursus build ratings unconfirmed."
    }
}

-- Zetor Major CL80: manufacturer working pump 50 l/min; pressure and lift retained as estimates where
-- unverified.
vehicles["FS25_Zetor_Major_CL80:xml/majorCL80.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50
        }
    },
    references = {
        "ModHub 335763 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335763&title=fs2025",
        "https://www.zetor.co.uk/zetor-major-technical-parameters",
        "Architecture interpretation: conventional fixed-flow Major system represented by ADS gear."
    }
}

-- Massey Ferguson 5S: Essential standard open-centre 58 l/min, 200 bar, 6000 kg rear lift; independent 32
-- l/min services pump is not added.
vehicles["FS25_masseyFerguson5S:series5S.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 58, reliefPressureBar = 200, rearLiftCapacityKg = 6000,
            frontLiftCapacityKg = 3000, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 351657 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351657&title=fs2025",
        "Year: MF 5S.105-145 range introduced in 2021. https://www.masseyferguson.com/en_us/discover-mf/news/news/5s-press-release.html",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en_gb/assets/product-brochures/tractors/mf-5s/A-A-17244_MF_5_S_Bro_2025_V7_UB.pdf",
        "Equipment assumption: baseline Essential package, unless the mod explicitly selects Exclusive/LS; optional 100/110 l/min is not inferred from engine power."
    }
}

-- Massey Ferguson 5S: Essential standard open-centre 58 l/min, 200 bar, 6000 kg rear lift; independent 32
-- l/min services pump is not added.
vehicles["FS25_Massey_Ferguson_Series_5S:xml/series5S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 58, reliefPressureBar = 200, rearLiftCapacityKg = 6000,
            frontLiftCapacityKg = 3000, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 336479 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336479&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en_gb/assets/product-brochures/tractors/mf-5s/A-A-17244_MF_5_S_Bro_2025_V7_UB.pdf",
        "Equipment assumption: baseline Essential package, unless the mod explicitly selects Exclusive/LS; optional 100/110 l/min is not inferred from engine power."
    }
}

-- MF 6S Dyna-VT: standard CCLS 110 l/min, 200 bar; 190 l/min is optional.
vehicles["FS25_masseyFergusonSeries6S:series6S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 316543 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=316543&title=fs2025",
        "https://www.masseyferguson.com/en_ie/product/tractors/mf-6s.html",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-6s/A-A-17302_MF_6S_Broch_Eng_V23_UB.pdf"
    }
}

-- Kubota M7-132/152/172 KVT: CCLS 110 l/min; unreal engine tuning does not install a different pump.
vehicles["FS25_kubotaSeries:kubotaM7.xml"] = {
    features = {
        year = 2018,
        hydraulics = {
            reliefPressureBar = 200, rearLiftCapacityKg = 9400, pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 351661 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351661&title=fs2025",
        "Year: M7-132 and the M7-2 generation from 2018. https://www.tractordata.com/farm-tractors/010/1/0/10107-kubota-m7-132.html",
        "ModHub 367117 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=367117&title=fs2025",
        "https://www.kubotausa.com/docs/default-source/spec-sheets/m7-gen-2-spec-page.pdf",
        "https://data.powerequipmentdata.com/assets/EQASSID_117_Kubota_M7-2_Operating_Manual.pdf"
    }
}

-- Kubota M7-132/152/172 KVT: CCLS 110 l/min; unreal engine tuning does not install a different pump.
vehicles["FS25_kubotaSeriesM7:seriesM7.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, rearLiftCapacityKg = 9400, pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 314101 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314101&title=fs2025",
        "ModHub 367117 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=367117&title=fs2025",
        "https://www.kubotausa.com/docs/default-source/spec-sheets/m7-gen-2-spec-page.pdf",
        "https://data.powerequipmentdata.com/assets/EQASSID_117_Kubota_M7-2_Operating_Manual.pdf"
    }
}

-- John Deere 6R 110-150: standard PFC 114 l/min, including sub-120 hp models; larger pump is an option.
vehicles["FS25_JohnDeere6R_SmallSeries:series6RSmall.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114
        }
    },
    references = {
        "ModHub 344316 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=344316&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/jd1448-6r-brochure-2021.pdf"
    }
}

-- John Deere small-frame 6M: standard PFC 80 l/min (114 optional); lower engine power does not change it to
-- gear.
vehicles["FS25_JohnDeere6M:series6M.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 80
        }
    },
    references = {
        "ModHub 309945 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309945&title=fs2025",
        "https://www.deere.com/assets/pdfs/common/products/tractors/4p-tractor-6m-eng.pdf",
        "Equipment estimate: 80 l/min standard small-frame 6M PFC package; exact fitted option unconfirmed."
    }
}

-- John Deere 6M 95-125 (2024/2025): standard PFC 114 l/min; no optional high-flow pump inferred.
vehicles["FS25_JohnDeere_6MSeries:series6M.xml"] = {
    features = {
        year = 2025,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114
        }
    },
    references = {
        "ModHub 364079 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364079&title=fs2025",
        "Year: Deere lists the new compact 6M series as MY2025. https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_6Ms_excluding6M_115_01Jul2024.pdf#page=1",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6m-series-overview/"
    }
}

-- John Deere 6M 95-125 (2024/2025): standard PFC 114 l/min; no optional high-flow pump inferred.
vehicles["FS25_JohnDeereSeries6M2025:series6M.xml"] = {
    features = {
        year = 2025,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114
        }
    },
    references = {
        "ModHub 364845 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364845&title=fs2025",
        "Year: Deere lists the new compact 6M series as MY2025. https://www.deere.com/assets/pdfs/region-4/industries/government-and-military-sales/contracts/price-pages/agricultural/Tractors_6Ms_excluding6M_115_01Jul2024.pdf#page=1",
        "https://www.deere.ca/en/tractors/utility-tractors/6-family-utility-tractors/6m-series-overview/"
    }
}

-- John Deere 5090M/5100M/5115M Stage IIIB: open centre, 70 l/min working pump plus independent 24 l/min
-- steering, 200 bar.
vehicles["FS25_johnDeereSeries5M:series5M.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 200, ratedRpm = 2200,
            separateSteeringPump = true
        }
    },
    references = {
        "ModHub 331019 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=331019&title=fs2025",
        "https://www.rdoequipment.com.au/wp-content/uploads/2023/05/John-Deere-5100M-Tractor-Brochure.pdf"
    }
}

-- John Deere 5090M/5100M/5115M Stage IIIB: open centre, 70 l/min working pump plus independent 24 l/min
-- steering, 200 bar.
vehicles["FS25_JohnDeere_5Mseries:series5M.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 200, ratedRpm = 2200,
            separateSteeringPump = true
        }
    },
    references = {
        "ModHub 310006 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310006&title=fs2025",
        "https://www.rdoequipment.com.au/wp-content/uploads/2023/05/John-Deere-5100M-Tractor-Brochure.pdf"
    }
}

-- John Deere 5080R-5100R: first 5R generation fixed-flow PC system, not the later 113 l/min variable pump.
vehicles["FS25_johnDeere5R:series5R.xml"] = {
    features = {
        year = 2009,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 56, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 366459 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366459&title=fs2025",
        "Year: First 5R generation, 5080R from 2009. https://www.tractordata.com/farm-tractors/006/5/9/6599-john-deere-5080r.html",
        "https://www.slideshare.net/slideshow/john-deere5000usermanual/251087305",
        "Model estimate: 56 l/min standard fixed-flow package, 200 bar; optional 65 l/min not inferred from engine choice."
    }
}

-- John Deere 6000 four-cylinder: variable-pump architecture, conservative 60 l/min standard family package;
-- tuning does not replace the pump.
vehicles["FS25_JohnDeere6000series:johndeere60004cyl.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, pumpType = "loadSensing", pumpFlowLpm = 60
        }
    },
    references = {
        "ModHub 343589 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343589&title=fs2025",
        "ModHub 329269 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329269&title=fs2025",
        "https://qualityservicemanual.com/sites/default/files/PC4962%20-%20John%20Deere%206000%2C%206010%2C%206020%20Series%20Tractors%20Maintenance%20Parts%20Catalog%20%28p2-p13%29.pdf",
        "Estimate: 60 l/min standard variable-pump package, 200 bar; the 96 l/min option is not inferred from tuning. Parts catalogue identifies alternative 25/41 cc pumps but does not establish the fitted option."
    }
}

-- John Deere 6000 four-cylinder: variable-pump architecture, conservative 60 l/min standard family package;
-- tuning does not replace the pump.
vehicles["FS25_JohnDeere_6300:johnDeere6300.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 200, pumpType = "loadSensing", pumpFlowLpm = 60
        }
    },
    references = {
        "ModHub 318973 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318973&title=fs2025",
        "ModHub 329269 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329269&title=fs2025",
        "https://qualityservicemanual.com/sites/default/files/PC4962%20-%20John%20Deere%206000%2C%206010%2C%206020%20Series%20Tractors%20Maintenance%20Parts%20Catalog%20%28p2-p13%29.pdf",
        "Estimate: 60 l/min standard variable-pump package, 200 bar; the 96 l/min option is not inferred from tuning. Parts catalogue identifies alternative 25/41 cc pumps but does not establish the fitted option."
    }
}

-- John Deere 2x40/2x50/3x40/3x50: constant-pressure variable pump, represented by ADS loadSensing; not an
-- open-centre gear pump.
vehicles["FS25_JohnDeere3X50Series:series3X50.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 190, sharedTransmissionCircuit = true, pumpFlowLpm = 84,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 5690
        }
    },
    references = {
        "ModHub 343799 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343799&title=fs2025",
        "John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation",
        "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)",
        "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found",
        "Claude estimate: sharedTransmissionCircuit",
        "Model analogy: retained 84 l/min larger-pump envelope for the mixed European 2040-3650 pack; exact small-model pump choice unconfirmed. Constant-pressure control is not true LS."
    }
}

-- John Deere 2x40/2x50/3x40/3x50: constant-pressure variable pump, represented by ADS loadSensing; not an
-- open-centre gear pump.
vehicles["FS25_JohnDeere3X50Series:series3X50_2WD.xml"] = {
    features = {
        year = 1980,
        hydraulics = {
            reliefPressureBar = 190, sharedTransmissionCircuit = true, pumpFlowLpm = 84,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 5690
        }
    },
    variants = {
        {configurations = {motor = 7}, features = {year = 1984}},
        {configurations = {motor = 8}, features = {year = 1984}},
        {configurations = {motor = 9}, features = {year = 1984}},
        {configurations = {motor = 10}, features = {year = 1984}},
        {configurations = {motor = 11}, features = {year = 1986}},
        {configurations = {motor = 12}, features = {year = 1986}},
        {configurations = {motor = 13}, features = {year = 1986}},
        {configurations = {motor = 14}, features = {year = 1986}},
        {configurations = {motor = 15}, features = {year = 1986}},
        {configurations = {motor = 16}, features = {year = 1986}},
        {configurations = {motor = 17}, features = {year = 1986}},
        {configurations = {motor = 18}, features = {year = 1986}},
        {configurations = {motor = 19}, features = {year = 1986}},
        {configurations = {motor = 20}, features = {year = 1986}},
        {configurations = {motor = 21}, features = {year = 1986}},
        {configurations = {motor = 22}, features = {year = 1986}},
        {configurations = {motor = 23}, features = {year = 1986}},
        {configurations = {motor = 24}, features = {year = 1986}},
    },
    references = {
        "ModHub 343799 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343799&title=fs2025",
        "Year: European 3040 and 3140 first sold in 1980. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-1640-3140-1979-81",
        "Year: 3340 from 1980. https://www.tractordata.com/farm-tractors/006/8/8/6885-john-deere-3340.html",
        "Year: 3640 joined the range in 1984. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-3040-3640-sg2-1981-87",
        "Year: 3050-3650 generation introduced in 1986. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-3050-3650",
        "John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation",
        "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)",
        "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found",
        "Claude estimate: sharedTransmissionCircuit",
        "Model analogy: retained 84 l/min larger-pump envelope for the mixed European 2040-3650 pack; exact small-model pump choice unconfirmed. Constant-pressure control is not true LS."
    }
}

-- John Deere 2x40/2x50/3x40/3x50: constant-pressure variable pump, represented by ADS loadSensing; not an
-- open-centre gear pump.
vehicles["FS25_johnDeere2X50series:series2X50.xml"] = {
    features = {
        year = 1980,
        hydraulics = {
            reliefPressureBar = 190, sharedTransmissionCircuit = true, pumpFlowLpm = 84,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 5690
        }
    },
    variants = {
        {configurations = {motor = 4}, features = {year = 1986}},
        {configurations = {motor = 5}, features = {year = 1986}},
        {configurations = {motor = 6}, features = {year = 1986}},
        {configurations = {motor = 7}, features = {year = 1986}},
    },
    references = {
        "ModHub 366656 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366656&title=fs2025",
        "Year: European 2040 and 2140 first sold in 1980. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-1640-3140-1979-81",
        "Year: 2250 and 2850 introduced in 1986. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-2250-2850",
        "John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation",
        "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)",
        "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found",
        "Claude estimate: sharedTransmissionCircuit",
        "Model analogy: retained 84 l/min larger-pump envelope for the mixed European 2040-3650 pack; exact small-model pump choice unconfirmed. Constant-pressure control is not true LS."
    }
}

-- John Deere 2x40/2x50/3x40/3x50: constant-pressure variable pump, represented by ADS loadSensing; not an
-- open-centre gear pump.
vehicles["FS25_johnDeere2X50series:series2X50_2WD.xml"] = {
    features = {
        year = 1980,
        hydraulics = {
            reliefPressureBar = 190, sharedTransmissionCircuit = true, pumpFlowLpm = 84,
            separateSteeringPump = false, pumpType = "loadSensing", rearLiftCapacityKg = 5690
        }
    },
    variants = {
        {configurations = {motor = 4}, features = {year = 1986}},
        {configurations = {motor = 5}, features = {year = 1986}},
        {configurations = {motor = 6}, features = {year = 1986}},
        {configurations = {motor = 7}, features = {year = 1986}},
    },
    references = {
        "ModHub 366656 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366656&title=fs2025",
        "Year: European 2040 and 2140 first sold in 1980. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-1640-3140-1979-81",
        "Year: 2250 and 2850 introduced in 1986. https://www.koneviesti.fi/en/konedata/traktorit/john-deere/john-deere-2250-2850",
        "John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation",
        "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)",
        "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html",
        "Review model approximation: constant-pressure variable pump represented by loadSensing",
        "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found",
        "Claude estimate: sharedTransmissionCircuit",
        "Model analogy: retained 84 l/min larger-pump envelope for the mixed European 2040-3650 pack; exact small-model pump choice unconfirmed. Constant-pressure control is not true LS."
    }
}

-- Case IH Maxxum CVX / Steyr Profi CVT: 125 l/min PFC family pump, not an engine-horsepower estimate.
vehicles["FS25_CaseIH_Maxxum_Series:xml/maxxum145CVX.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 336820 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336820&title=fs2025",
        "https://media.cnh.com/EMEA/case-ih/maxxum-cvx-efficient-power---versatile-and-cost-efficient-with-continuously-variable-cvx-transmissio/s/7976c542-d246-40ac-836c-c39d96e4b16a",
        "Model analogy: 125 l/min CVX/Profi CVT standard package; exact later 145 model/region pump option not independently confirmed."
    }
}

-- Case IH Maxxum CVX / Steyr Profi CVT: 125 l/min PFC family pump, not an engine-horsepower estimate.
vehicles["FS25_profiCVT:profiCVT.xml"] = {
    features = {
        year = 2016,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 368617 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368617&title=fs2025",
        "Year: STEYR 4115 Profi CVT generation introduced in 2016. https://media.cnh.com/EMEA/steyr/st-latest-news/efficiency-and-versatility-in-a-fresh-new-design/s/726fd9ec-48ca-4457-822e-1974699212cf",
        "https://media.cnh.com/EMEA/case-ih/maxxum-cvx-efficient-power---versatile-and-cost-efficient-with-continuously-variable-cvx-transmissio/s/7976c542-d246-40ac-836c-c39d96e4b16a",
        "Model analogy: 125 l/min CVX/Profi CVT standard package; exact later 145 model/region pump option not independently confirmed."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_nhT6:t6.xml"] = {
    features = {
        year = 2016,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 364823 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364823&title=fs2025",
        "Year: Tier 4B T6 range including the T6.125 from 2016. https://www.deloonwerker.be/trekkers-en-mechanisatie/new-holland/nieuwe-new-holland-t6-tier-4b/",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_NH_T6_Series:t6.xml"] = {
    features = {
        year = 2016,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 368369 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368369&title=fs2025",
        "Year: Tier 4B T6 range including the T6.125 from 2016. https://www.deloonwerker.be/trekkers-en-mechanisatie/new-holland/nieuwe-new-holland-t6-tier-4b/",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_NH_T6_Series:t6p.xml"] = {
    features = {
        year = 2016,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 368369 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368369&title=fs2025",
        "Year: Tier 4B T6 range including the T6.125 from 2016. https://www.deloonwerker.be/trekkers-en-mechanisatie/new-holland/nieuwe-new-holland-t6-tier-4b/",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_nhT6_2WD:t6.xml"] = {
    features = {
        year = 2016,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 371162 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=371162&title=fs2025",
        "Year: Tier 4B T6 range including the T6.125 from 2016. https://www.deloonwerker.be/trekkers-en-mechanisatie/new-holland/nieuwe-new-holland-t6-tier-4b/",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_New_Holland_T6_Series:xml/T6_Series.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    references = {
        "ModHub 337463 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337463&title=fs2025",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- New Holland T6 Auto Command: original standard 125 l/min CCLS; not a generic gear pump below 120 hp.
vehicles["FS25_newHollandT6:t6.xml"] = {
    features = {
        year = 2026,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 125
        }
    },
    variants = {
        {configurations = {design = 1}, features = {year = 2021}},
    },
    references = {
        "ModHub 366621 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=366621&title=fs2025",
        "Year: t6.xml model year selector uses design 1 for 2021 and design 2 (default) for 2026.",
        "https://media.cnh.com/emea/new-holland/new-holland-launches-t6-auto-command---enhanced-efficiency-and-productivity-in-a-compact-format/s/d98b7b4d-eec3-4f1c-bc07-482c73bcd06c",
        "Equipment assumption: Auto Command family package where the mod represents a CVT; Electro Command base gear packages are not inferred to be CVT hydraulics."
    }
}

-- CLAAS ARION 600: standard 110 l/min LS family, 150 optional; engine boost does not select the optional
-- pump.
vehicles["FS25_claasArion600:arion600.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 315398 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=315398&title=fs2025",
        "https://www.claas.com/en-gb/agricultural-machinery/tractors/arion-600-500",
        "Model estimate: 110 l/min standard modern ARION 600 package; exact regional flow option unconfirmed."
    }
}

-- CLAAS ARION 600: standard 110 l/min LS family, 150 optional; engine boost does not select the optional
-- pump.
vehicles["FS25_ClaasArion_600:arion600.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110
        }
    },
    references = {
        "ModHub 320309 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320309&title=fs2025",
        "https://www.claas.com/en-gb/agricultural-machinery/tractors/arion-600-500",
        "Model estimate: 110 l/min standard modern ARION 600 package; exact regional flow option unconfirmed."
    }
}

-- Deutz-Fahr 6C RVshift: standard gear 90 l/min; TTV selects its standard LS 120 l/min package.
vehicles["FS25_FD_SDF_6C:xml/tractor/6115C_6135C.xml"] = {
    features = {
        hydraulics = {
            rearLiftCapacityKg = 5000, sharedTransmissionCircuit = true, pumpFlowLpm = 90,
            separateSteeringPump = true, pumpType = "gear", frontLiftCapacityKg = 3000
        }
    },
    variants = {
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
        {configurations = {motor = 7}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
        {configurations = {motor = 8}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
        {configurations = {motor = 11}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
        {configurations = {motor = 12}, features = {hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 120
        }}},
    },
    references = {
        "ModHub 315308 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=315308&title=fs2025",
        "Deutz-Fahr Series 6C brochure, hydraulics and linkage: https://www.deutz-fahr.com/media/308.8905.3.4-1_Serie_6_C_EN.pdf",
        "Deutz-Fahr Series 6C RVshift technical data: https://www.deutz-fahr.com/media/308.8919.3.4-0_Serie_6C_FARMotion_LRC_EN_JB7RHyK.pdf",
        "Review estimate: sharedTransmissionCircuit true for the conventional RVshift tractor; dedicated clean-oil reservoir not established",
        "https://www.deutz-fahr.com/de-de/traktoren/serie-6c"
    }
}

-- Fendt Xylon 524: DLG pressure/flow regulated hydraulics, measured maximum 111.8 l/min and 204 bar;
-- separate work oil.
vehicles["FS25_Fendt_Xylon:vehicles/fendt/xylon/xylon.xml"] = {
    features = {
        year = 1995,
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 112, reliefPressureBar = 204, ratedRpm = 2300,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 374037 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=374037&title=fs2025",
        "Year: Fendt introduced the original Xylon 520/522/524 series in 1995. https://www.tractorbook.de/traktoren/fendt/xylon-520-522-524-technische-daten/",
        "https://pruefberichte.dlg.org/filestorage/fendt-xylon524.pdf",
        "Model estimate: 112 l/min effective supply rounded from the measured 524; applied to 520/522 siblings without assuming exact build pump options."
    }
}

-- Fendt Xylon 524: DLG pressure/flow regulated hydraulics, measured maximum 111.8 l/min and 204 bar;
-- separate work oil.
vehicles["FS25_fendtFarmConPack:vehicles/fendt/xylon/xylon.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 112, reliefPressureBar = 204, ratedRpm = 2300,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 308470 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308470&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/fendt-xylon524.pdf",
        "Model estimate: 112 l/min effective supply rounded from the measured 524; applied to 520/522 siblings without assuming exact build pump options."
    }
}

-- Fendt Favorit 500 C: pressure/flow regulated variable-pump family, independent of the 120 hp heuristic
-- threshold.
vehicles["FS25_favorit500:favorit500.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 341466 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341466&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/fendt-xylon524.pdf",
        "Model estimate: 110 l/min, 200 bar and separate work oil by the closely related Xylon/Favorit 500C generation; exact 511C/515C hydraulic package unconfirmed."
    }
}

-- Fendt Favorit 500 C: pressure/flow regulated variable-pump family, independent of the 120 hp heuristic
-- threshold.
vehicles["FS25_Fendt_Favorit_500:xml/Favorit_500.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 324910 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324910&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/fendt-xylon524.pdf",
        "Model estimate: 110 l/min, 200 bar and separate work oil by the closely related Xylon/Favorit 500C generation; exact 511C/515C hydraulic package unconfirmed."
    }
}

-- Rigitrac SKH150: LS 108 l/min at 2000 rpm, separate 43 l/min steering/brake pump, 200 bar; 5500/3500 kg
-- continuous rear/front lift.
vehicles["FS25_rigitracSKH150:skh150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 108, ratedRpm = 2000, reliefPressureBar = 200,
            separateSteeringPump = true, rearLiftCapacityKg = 5500, frontLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 308710 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308710&title=fs2025",
        "https://www.hissink-oeken.nl/downloads/rigitrac-75-2-150-doppelseitig.pdf",
        "https://www.haenni-agrocentre.ch/wp-content/uploads/2018/11/Rigitrac_75_95_150-NEU-FRANZ%C3%96SISCH.pdf"
    }
}

-- T-25 / Lizard rebrand: original small working pump, not the generic 41-42 l/min utility-tractor estimate.
vehicles["FS25_t25_wladymirec:t25.xml"] = {
    features = {
        year = 1973,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 14, ratedRpm = 1800, reliefPressureBar = 140,
            rearLiftCapacityKg = 600, sharedTransmissionCircuit = false, powerSteering = false
        }
    },
    references = {
        "ModHub 359315 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=359315&title=fs2025",
        "Year: Vladimir T-25A cab generation entered production in 1973. https://www.trackmuseum.ru/news/index.php?ELEMENT_ID=1494",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "14 l/min at pump speed 1565 rpm and maximum high-clearance hitch 600 kg from the 1972 T-25 technical book. Model estimate: engine operating point 1800 rpm, relief 140 bar; fixed-flow NSH-10 represented by gear. Separate work-oil circuit.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- T-25 / Lizard rebrand: original small working pump, not the generic 41-42 l/min utility-tractor estimate.
vehicles["FS25_lizard_t25:t25.xml"] = {
    features = {
        year = 1973,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 14, ratedRpm = 1800, reliefPressureBar = 140,
            rearLiftCapacityKg = 600, sharedTransmissionCircuit = false, powerSteering = false
        }
    },
    references = {
        "ModHub 355752 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=355752&title=fs2025",
        "Year: Lizard counterpart of the Vladimir T-25A cab generation introduced in 1973. https://www.trackmuseum.ru/news/index.php?ELEMENT_ID=1494",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "14 l/min at pump speed 1565 rpm and maximum high-clearance hitch 600 kg from the 1972 T-25 technical book. Model estimate: engine operating point 1800 rpm, relief 140 bar; fixed-flow NSH-10 represented by gear. Separate work-oil circuit.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Ursus C355/C360: small 1960s-1980s fixed-flow working circuit; turbo/gearbox edits do not enlarge pump or
-- hitch.
vehicles["FS25_C355_C360:C360.xml"] = {
    features = {
        year = 1971,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 120, rearLiftCapacityKg = 1200,
            sharedTransmissionCircuit = true, powerSteering = false
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 1975}},
        {configurations = {motor = 3}, features = {year = 1976}},
    },
    references = {
        "ModHub 371344 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=371344&title=fs2025",
        "Year: The default C-355 entered series production in 1971. https://mbc.cyfrowemazowsze.pl/Content/74944/PDF/00079499_Domzalski-Jerzy_Dzieje-Ursusa-w-zarysie_-a.pdf#page=144",
        "Year: motor 2 is the 1975 C-355M, motor 3 the 1976 C-360. https://www.tractorbook.de/traktoren/ursus/",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 20 l/min, 120 bar and 1200 kg lift for this 45-52 hp conventional utility chassis, between the smaller T25 14 l/min/600 kg system and larger MF fixed-piston systems. Exact original Ursus factory ratings not verified.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Ursus C355/C360: small 1960s-1980s fixed-flow working circuit; turbo/gearbox edits do not enlarge pump or
-- hitch.
vehicles["FS25_Ursus_C355_C360:Ursus.xml"] = {
    features = {
        year = 1971,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 120, rearLiftCapacityKg = 1200,
            sharedTransmissionCircuit = true, powerSteering = false
        }
    },
    variants = {
        {configurations = {motor = 2}, features = {year = 1975}},
        {configurations = {motor = 3}, features = {year = 1976}},
    },
    references = {
        "ModHub 365905 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=365905&title=fs2025",
        "Year: The default C-355 entered series production in 1971. https://mbc.cyfrowemazowsze.pl/Content/74944/PDF/00079499_Domzalski-Jerzy_Dzieje-Ursusa-w-zarysie_-a.pdf#page=144",
        "Year: motor 2 is the 1975 C-355M, motor 3 the 1976 C-360. https://www.tractorbook.de/traktoren/ursus/",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 20 l/min, 120 bar and 1200 kg lift for this 45-52 hp conventional utility chassis, between the smaller T25 14 l/min/600 kg system and larger MF fixed-piston systems. Exact original Ursus factory ratings not verified.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Ursus C355/C360: small 1960s-1980s fixed-flow working circuit; turbo/gearbox edits do not enlarge pump or
-- hitch.
vehicles["FS25_C360:c360.xml"] = {
    features = {
        year = 1976,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 120, rearLiftCapacityKg = 1200,
            sharedTransmissionCircuit = true, powerSteering = false
        }
    },
    references = {
        "ModHub 367182 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=367182&title=fs2025",
        "Year: The first series-production Ursus C-360 dates to 1976. https://muzeum-szreniawa.pl/wp-content/uploads/2022/06/Folder-audioprzewodnikWLASCIWY.pdf#page=47",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 20 l/min, 120 bar and 1200 kg lift for this 45-52 hp conventional utility chassis, between the smaller T25 14 l/min/600 kg system and larger MF fixed-piston systems. Exact original Ursus factory ratings not verified.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Zetor 3011: 1960s 35 hp utility tractor; fixed-flow pump, modest hitch and shared transmission oil.
vehicles["FS25_zetor3011:zetor.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 157, rearLiftCapacityKg = 1200,
            sharedTransmissionCircuit = true, powerSteering = false
        }
    },
    references = {
        "ModHub 308377 v1.0.2.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308377&title=fs2025",
        "https://manualzz.com/doc/72884320/zetor-ur-i-2011-4011-operator-s-manual",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 20 l/min, 157 bar (160 kgf/cm2 envelope), 1200 kg lift. Exact original pump output/lift unconfirmed; a modern replacement pump maximum is not treated as factory working flow.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- MF 165/175/178/185/188: original Ferguson fixed-displacement piston lift pump. ADS gear approximates
-- constant delivery, not actual pump construction.
vehicles["FS25_MasseyFerguson100:MF105.xml"] = {
    features = {
        year = 1964,
        hydraulics = {
            pumpType = "gear", rearLiftCapacityKg = 1800, sharedTransmissionCircuit = true
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 7}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 8}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 9}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 10}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 11}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 12}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 13}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 14}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 15}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 16}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 17}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 18}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
    },
    references = {
        "ModHub 364062 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364062&title=fs2025",
        "Year: The default MF 165 debuted in the original 100 Series in 1964. https://www.koneviesti.fi/en/konedata/traktorit/massey-ferguson/massey-ferguson-165-168",
        "Year: motor groups follow the 165/175, 168, 178, 185 and 188 models, including tuned versions. https://www.tractordata.com/farm-tractors/tractor-brands/massey-ferguson/massey-ferguson-tractors.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Factory main lift pump 14.1 l/min at 2000 engine rpm and Mark III 3000 psi (207 bar), confirmed for 165/185/188. Auxiliary pump 28.6 l/min is not added. Model estimates: 175/178 earlier-build 20 l/min, 175 bar; common rear lift 1800 kg. Exact build options unconfirmed."
    }
}

-- MF 165/175/178/185/188: original Ferguson fixed-displacement piston lift pump. ADS gear approximates
-- constant delivery, not actual pump construction.
vehicles["FS25_MasseyFerguson100:MF105_4WD.xml"] = {
    features = {
        year = 1964,
        hydraulics = {
            pumpType = "gear", rearLiftCapacityKg = 1800, sharedTransmissionCircuit = true
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 5}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 6}, features = {hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 7}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 8}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 9}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 10}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 11}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 12}, features = {year = 1968, hydraulics = {
            pumpFlowLpm = 20, reliefPressureBar = 175
        }}},
        {configurations = {motor = 13}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 14}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 15}, features = {year = 1971, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 16}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 17}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
        {configurations = {motor = 18}, features = {year = 1972, hydraulics = {
            pumpFlowLpm = 14.1, reliefPressureBar = 207, ratedRpm = 2000
        }}},
    },
    references = {
        "ModHub 364062 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=364062&title=fs2025",
        "Year: MF 165 base chassis debuted in 1964 and an optional 4WD conversion could be fitted to existing tractors. https://www.koneviesti.fi/en/konedata/traktorit/massey-ferguson/massey-ferguson-165-168 and https://queenslandtractorspares.com.au/wp-content/uploads/2022/03/Selene-4wd-logo.pdf#page=6",
        "Year: motor groups follow the 165/175, 168, 178, 185 and 188 models, including tuned versions. https://www.tractordata.com/farm-tractors/tractor-brands/massey-ferguson/massey-ferguson-tractors.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Factory main lift pump 14.1 l/min at 2000 engine rpm and Mark III 3000 psi (207 bar), confirmed for 165/185/188. Auxiliary pump 28.6 l/min is not added. Model estimates: 175/178 earlier-build 20 l/min, 175 bar; common rear lift 1800 kg. Exact build options unconfirmed."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_VolvoBm_Pack:T500.xml"] = {
    features = {
        year = 1975,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 356807 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=356807&title=fs2025",
        "Year: Volvo BM T 500 series production began in 1975. https://www.otmv.nl/wp-content/uploads/2020/04/Volvo-en-Volvo-BM-tractoren.pdf#page=32",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_VolvoBm_Pack:T500i.xml"] = {
    features = {
        year = 1976,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 356807 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=356807&title=fs2025",
        "Year: Volvo BM T 500 I industrial variant entered production in 1976. https://www.otmv.nl/wp-content/uploads/2020/04/Volvo-en-Volvo-BM-tractoren.pdf#page=32",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_VolvoBm_Pack:2250.xml"] = {
    features = {
        year = 1978,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 356807 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=356807&title=fs2025",
        "Year: Volvo BM 2200 and 2250 arrived with the 1978 2200-series renewal. https://www.koneviesti.fi/en/konedata/traktorit/volvo-bm/volvo-bm-2200-2254",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_VolvoBm_Pack:2254.xml"] = {
    features = {
        year = 1979,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 356807 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=356807&title=fs2025",
        "Year: Volvo BM 2254 four-wheel-drive model began production in 1979. https://www.tractordata.com/farm-tractors/tractor-brands/volvo/volvo-tractors-series.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_Valmet_685:valmet.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 343783 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343783&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_huerlimann_H488:huerlimannH488.xml"] = {
    features = {
        year = 1989,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 346911 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=346911&title=fs2025",
        "Year: The H 488 matches the 90 hp H-488T Prestige generation introduced in 1989. https://www.tractorbook.de/traktoren/h%C3%BCrlimann/h%C3%BCrlimann-traktoren-ab-bj-1975-bis-2000/technische-daten/",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_MF600Series:series600_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 306774 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306774&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_MF600Series:series600_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 306774 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306774&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_Landini0550Series:landini6550_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 309041 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309041&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_Landini0550Series:landini6550_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 309041 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309041&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_DeutzFahrSeriesDX3:seriesDX3_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 309040 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309040&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_DeutzFahrSeriesDX3:seriesDX3_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 309040 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=309040&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_NewHolland_SerieL:xml/L.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 327794 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327794&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_NH_TLSeries2014:NewHollandTL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 313614 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313614&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_Fiat_480:fiat480.xml"] = {
    features = {
        year = 1973,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 359093 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=359093&title=fs2025",
        "Year: Fiat 480 entered production in 1973. https://tractordata.com/farm-tractors/001/9/7/1976-fiat-480.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_FiatX70Series:xml/FiatX70series2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 319539 v1.0.5.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319539&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_FiatX70Series:xml/FiatX70series4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 319539 v1.0.5.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319539&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1980s 60-100 hp mechanical utility tractor: fixed-flow working pump; engine tuning alone does not
-- replace hydraulics.
vehicles["FS25_Same_LamborghiniPack:explorer.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 314473 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314473&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 35 l/min, 180 bar, 2500 kg rear lift as an intermediate mechanical utility-class envelope; exact model/year hydraulic specification unconfirmed. Fixed piston/gear pumps both use ADS gear behavior."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_valmet110X:110X_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 342676 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=342676&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_valmet110X:110X_2WD_J81.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 342676 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=342676&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_valmet110X:110X_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 342676 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=342676&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_valmet110X:110X_4WD_J81.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 342676 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=342676&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_VolvoBmValmet2105:Valmet2105.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 341009 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341009&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_VolvoBmValmet2105:VolvoBMValmet2105.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 341009 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341009&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Valmet_6400:series6400.xml"] = {
    features = {
        year = 1991,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 348762 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348762&title=fs2025",
        "Year: Valmet 6400 and 6600 were among the original Mezzo models introduced in 1991. https://www.koneviesti.fi/konedata/traktorit/valmet-valtra/valmetvaltra-mezzo-6000-6400",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_steyr_series8150:series8150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 334568 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334568&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Steyr_Series_8150:xml/series8150.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 330735 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=330735&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_IH955:ih955.xml"] = {
    features = {
        engine = {injectionType = "mechanical", cylinders = 6},
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 335142 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335142&title=fs2025",
        "DLG IH 955 A test: D-310 with a hydraulically governed Bosch distributor injection pump: https://pruefberichte.dlg.org/filestorage/Harvester_IH-955_Nr587_1978.pdf#page=4",
        "Both diesel variants have six cylinders: https://www.tractordata.com/farm-tractors/002/3/0/2305-international-harvester-955-engine.html",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_IHC_C_Family:xml/C_Familie_81_85.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 341905 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341905&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_FiatAgri_F140_DT:xml/FiatAgri_F140.xml"] = {
    features = {
        year = 1993,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 354300 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354300&title=fs2025",
        "Year: The F140 joined the second Fiatagri Winner series in 1993. https://www.eilbote-online.com/landmaschine/fiatagri-f140-6071",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Fiatagri_110_90:Fiat110_90.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 318721 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318721&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Fiat_1300DT:xml/Fiat_1300DT.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 320218 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320218&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Fiat1300DT_Plus:fiat1300dt.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 315991 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=315991&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Fiat1300dt_Super:fiat1300dt.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 327270 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327270&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Fiat1300dt_Super:fiat1000dt.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 327270 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327270&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_volvoBM2650:bm2650.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 321124 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=321124&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_deutzAgroStar661:deutzAgroStar661.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 329762 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329762&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Same_LamborghiniPack:laser.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 314473 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314473&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_Landini1X000_MF10X0_Series:xml/Landini10000.xml"] = {
    features = {
        year = 1987,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 368449 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368449&title=fs2025",
        "Year: The 103 hp Landini 10000 matches the 10000 S Mk II that began in 1987. https://www.koneviesti.fi/en/konedata/traktorit/landini/landini-10000-14500-1978-95",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_Landini1X000_MF10X0_Series:xml/Landini13000.xml"] = {
    features = {
        year = 1990,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 368449 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368449&title=fs2025",
        "Year: The mod specifies 130 hp for its standard Landini 13000, matching the later 127 hp Mk II introduced in 1990. https://www.koneviesti.fi/en/konedata/traktorit/landini/landini-10000-14500-1978-95",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_Landini1X000_MF10X0_Series:xml/MasseyFerguson1014.xml"] = {
    features = {
        year = 1978,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 368449 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368449&title=fs2025",
        "Year: Massey Ferguson 1014 production began in 1978. https://www.tractordata.com/farm-tractors/004/1/3/4139-massey-ferguson-1014.html",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_Landini1X000_MF10X0_Series:xml/MasseyFerguson1024.xml"] = {
    features = {
        year = 1978,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 368449 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=368449&title=fs2025",
        "Year: Massey Ferguson 1024 production began in 1978. https://www.tractordata.com/farm-tractors/004/1/4/4140-massey-ferguson-1024.html",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Landini9880.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Landini8880.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Landini7880.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Massey1007.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Massey397.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Landini 7880-13000 / MF 387-1024 rebadges: original conventional fixed-flow hydraulic class; Pumped labels
-- describe engines, not pump replacements.
vehicles["FS25_LandiniX880_MF3X7_Series:xml/Massey387.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 329145 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=329145&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min, 180 bar, 3500 kg rear lift for the 70-130 hp conventional chassis. 150 hp engine tuning retains the same hardware; exact individual build ratings unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_FordSerieSA:xml/6610_4x2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 323703 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323703&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_FordSerieSA:xml/6610_4x4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 323703 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323703&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_FordSerieSA:xml/7810_4x4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 323703 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323703&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_FordSerieSA:xml/6600_4x2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 323703 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323703&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_Lizard10SerieSA:xml/6610_4x2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 337323 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337323&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_Lizard10SerieSA:xml/6610_4x4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 337323 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337323&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_Lizard10SerieSA:xml/7810_4x4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 337323 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337323&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Ford 6600/6610/7810 and Lizard rebrands: standard open-centre mechanical hydraulics, not modern LS after a
-- turbo upgrade.
vehicles["FS25_Lizard10SerieSA:xml/6600_4x2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 337323 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=337323&title=fs2025",
        "https://www.jensales.com/content/ppp/ford-6610-tractor-operators-manual.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 45 l/min working flow, 180 bar, 3500 kg rear lift for the original 80-110 hp Ford chassis. Optional combined/dual pump package not inferred; exact factory output unconfirmed."
    }
}

-- Zetor 6245/7245/7745: original UR I fixed-flow working system; Turbo retains original hydraulics.
vehicles["FS25_Zetor_62_7745:zetor.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 30, reliefPressureBar = 160, rearLiftCapacityKg = 2400
        }
    },
    references = {
        "ModHub 325628 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=325628&title=fs2025",
        "https://www.zetorspareparts.com/catalogs-and-manuals/",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 30 l/min, 160 bar, 2400 kg lift for this 60-80 hp mechanical family; exact original pump and year-specific lift unconfirmed."
    }
}

-- MF 4700/5700 global mechanical family: baseline fixed-flow working pump, unaffected by chip tuning.
vehicles["FS25_MF_4700_5700_Series:xml/mf4700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336861 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336861&title=fs2025",
        "https://www.masseyferguson.com/en/product/tractors/mf-4700.html",
        "Estimate: 65 l/min, 200 bar for the 80-110 hp Global series working circuit. Exact regional package unconfirmed; maximum total pump/steering flows are not added."
    }
}

-- MF 4700/5700 global mechanical family: baseline fixed-flow working pump, unaffected by chip tuning.
vehicles["FS25_MF_4700_5700_Series:xml/mf5700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 336861 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336861&title=fs2025",
        "https://www.masseyferguson.com/en/product/tractors/mf-4700.html",
        "Estimate: 65 l/min, 200 bar for the 80-110 hp Global series working circuit. Exact regional package unconfirmed; maximum total pump/steering flows are not added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_ValtraA3F:ValtraA3F.xml"] = {
    features = {
        year = 2019,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 370414 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=370414&title=fs2025",
        "Year: The Valtra A3F orchard range launched in 2019, with its cab version debuting at Agrishow. https://revistacultivar.com.br/noticias/especial-agrishow-lancamentos-da-valtra-na-agrishow-privilegiam-tecnologia-e-alto-desempenho",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_ValtraBM135:ValtraBm.xml"] = {
    features = {
        year = 2022,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 348929 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348929&title=fs2025",
        "Year: Valtra debuted the fourth-generation BM135 at Agrishow 2022. https://eaemaq.com.br/noticias-do-mercado/valtra-lanca-tecnologias-em-tratores-e-pulverizadores-na-agrishow-2022/",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_ValtraASerieSA:a144.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 312776 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312776&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_ValtraASerieSA:a134.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 312776 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312776&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_mahindra6000_8000Series:mahindra6060.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 312937 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=312937&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_Mahindra_86_110_P:xml/mahindraCabine.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 336864 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336864&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Brazilian Valtra A/BM / Mahindra conventional 65-145 hp utility tractors: fixed-flow working hydraulic
-- class retained across engine tuning.
vehicles["FS25_Mahindra_86_110_P:xml/mahindraCapota.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 336864 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336864&title=fs2025",
        "https://www.valtra.com/content/dam/Brands/Valtra/en/Products/Brochures/2021/Valtra-a5-series-tractor-brochure-en-2021.pdf",
        "Estimate: 50 l/min, 180 bar for regional conventional utility hydraulic packages, not the European A5 98 l/min package. Exact model-specific pump/relief unconfirmed; no steering or charge flows added."
    }
}

-- Mercedes-Benz MB-trac 700-1100: 1970s-1980s fixed-flow work circuit, separate work oil. Turbo tuning does
-- not create LS hydraulics.
vehicles["FS25_mercedesBenzMBtracSeries:trac440_700.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 321299 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=321299&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 40 l/min, 180 bar by contemporary 70-110 hp European mechanical tractors; separate working oil by MB-trac architecture. Exact series/year hydraulic options unconfirmed."
    }
}

-- Mercedes-Benz MB-trac 700-1100: 1970s-1980s fixed-flow work circuit, separate work oil. Turbo tuning does
-- not create LS hydraulics.
vehicles["FS25_mercedesBenzMBtracSeries:trac440.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 321299 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=321299&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 40 l/min, 180 bar by contemporary 70-110 hp European mechanical tractors; separate working oil by MB-trac architecture. Exact series/year hydraulic options unconfirmed."
    }
}

-- Mercedes-Benz MB-trac 700-1100: 1970s-1980s fixed-flow work circuit, separate work oil. Turbo tuning does
-- not create LS hydraulics.
vehicles["FS25_mercedesBenzMBtracSeries:trac441.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 321299 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=321299&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 40 l/min, 180 bar by contemporary 70-110 hp European mechanical tractors; separate working oil by MB-trac architecture. Exact series/year hydraulic options unconfirmed."
    }
}

-- Older Fiat/NH agricultural crawlers: fixed working pump rather than LS from tuning; hitch size follows the
-- original chassis.
vehicles["FS25_Fiat70c:Fiat70c.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 331300 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=331300&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 40 l/min, 180 bar, 3000 kg rear lift for 70-90 hp mechanical crawler chassis. Precise original specifications unconfirmed."
    }
}

-- Older Fiat/NH agricultural crawlers: fixed working pump rather than LS from tuning; hitch size follows the
-- original chassis.
vehicles["FS25_newHolland85_series:newHolland85.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 346486 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=346486&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 40 l/min, 180 bar, 3000 kg rear lift for 70-90 hp mechanical crawler chassis. Precise original specifications unconfirmed."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_JICaseCC:CC.xml"] = {
    features = {
        year = 1929,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 358883 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=358883&title=fs2025",
        "Year: J.I. Case CC row-crop tractor production began in 1929. https://www.tractordata.com/farm-tractors/001/8/0/1800-ji-case-cc.html",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_mcCormickW4:EYM_McCormickW4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 313055 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313055&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_IH_Farmall_H:IH_EYM_FarmallH.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 313187 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313187&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_JohnDeereA:JD_EYM_A.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 313079 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313079&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_JohnDeereAOS:JD_EYM_AOS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 318680 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318680&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_JohnDeereModelA:JD_EYM_ModelA.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 318681 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318681&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_JohnDeereAO_And_AR:JD_EYM_AO.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 335992 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335992&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- 1930s-1950s small tractor with game-added implement hydraulics: modest fixed-flow retrofit model, not a
-- claimed original factory hydraulic option.
vehicles["FS25_InternationalIH_70:internationalIH70.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 10, reliefPressureBar = 100, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 336193 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336193&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Retrofit estimate: 10 l/min, 100 bar, 600 kg rear lift for the game-added hydraulic functions of a 20-35 hp historic tractor; original hydraulic equipment was not confirmed. No factory specification is implied.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Farmall M / Super M: historic fixed-flow hydraulic functions represented with a conservative period-system
-- envelope.
vehicles["FS25_Farmall_M:IH_EYM_FarmallM.xml"] = {
    features = {
        year = 1939,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 25, reliefPressureBar = 100, rearLiftCapacityKg = 1200,
            powerSteering = false
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {year = 1941}},
        {configurations = {motor = 3}, features = {year = 1952}},
        {configurations = {motor = 4}, features = {year = 1954}},
        {configurations = {motor = 5}, features = {year = 1954}},
        {configurations = {motor = 6}, features = {year = 1952}},
    },
    references = {
        "ModHub 363686 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363686&title=fs2025",
        "Year: The Farmall M chassis entered production in 1939. https://www.tractordata.com/farm-tractors/000/2/9/291-farmall-m.html",
        "Year: Super M series from 1952, torque amplifier versions from 1954. https://tractordata.com/farm-tractors/000/2/9/295-farmall-super-m.html",
        "Year: diesel MD production began in 1941. https://www.tractordata.com/farm-tractors/001/1/1/1113-farmall-md.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 25 l/min, 100 bar and 1200 kg rear lift for original/game-added Farmall M-family hydraulics. Not a claim that the original factory machine had this three-point hitch; exact Lift-All versus live-pump configuration unconfirmed.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Farmall M / Super M: historic fixed-flow hydraulic functions represented with a conservative period-system
-- envelope.
vehicles["FS25_Farmall_M:IH_EYM_FarmallMV.xml"] = {
    features = {
        year = 1942,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 25, reliefPressureBar = 100, rearLiftCapacityKg = 1200,
            powerSteering = false
        }
    },
    variants = {
        {configurations = {motor = 3}, features = {year = 1954}},
        {configurations = {motor = 4}, features = {year = 1954}},
        {configurations = {motor = 5}, features = {year = 1952}},
        {configurations = {motor = 6}, features = {year = 1952}},
    },
    references = {
        "ModHub 363686 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363686&title=fs2025",
        "Year: International Harvester authorized regular production of the high-clearance Farmall MV in 1942. https://bundybearsshed.com.au/wp-content/uploads/2023/05/FARMAll-Serial-Numbers.pdf#page=22",
        "Year: Super M series from 1952, torque amplifier versions from 1954. https://tractordata.com/farm-tractors/000/2/9/295-farmall-super-m.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 25 l/min, 100 bar and 1200 kg rear lift for original/game-added Farmall M-family hydraulics. Not a claim that the original factory machine had this three-point hitch; exact Lift-All versus live-pump configuration unconfirmed.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- John Deere 110/112/330/445 garden tractors: small implement lift circuit, not a full-size agricultural
-- hitch inferred from XML mass.
vehicles["FS25_JohnDeere110_112_RoundFender:johnDeere110_120_roundFender.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 8, reliefPressureBar = 70, rearLiftCapacityKg = 200,
            powerSteering = false
        }
    },
    references = {
        "ModHub 306794 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=306794&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 8 l/min, 70 bar and 200 kg lift for garden-tractor working functions; hydrostatic propulsion flow is excluded. The 110/112 mechanical lift is represented only insofar as the mod exposes hydraulic gameplay. Exact model pump/lift specifications unconfirmed.",
        "Steering: 110/112 and 330 mechanical steering; the 445 retains power-steering fallback."
    }
}

-- John Deere 110/112/330/445 garden tractors: small implement lift circuit, not a full-size agricultural
-- hitch inferred from XML mass.
vehicles["FS25_JohnDeere_330_LawnTractor:johnDeere330LawnTractor.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 8, reliefPressureBar = 70, rearLiftCapacityKg = 200,
            powerSteering = false
        }
    },
    references = {
        "ModHub 323372 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323372&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 8 l/min, 70 bar and 200 kg lift for garden-tractor working functions; hydrostatic propulsion flow is excluded. The 110/112 mechanical lift is represented only insofar as the mod exposes hydraulic gameplay. Exact model pump/lift specifications unconfirmed.",
        "Steering: 110/112 and 330 mechanical steering; the 445 retains power-steering fallback."
    }
}

-- John Deere 110/112/330/445 garden tractors: small implement lift circuit, not a full-size agricultural
-- hitch inferred from XML mass.
vehicles["FS25_JohnDeere445:johnDeere445.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 8, reliefPressureBar = 70, rearLiftCapacityKg = 200
        }
    },
    references = {
        "ModHub 319724 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=319724&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 8 l/min, 70 bar and 200 kg lift for garden-tractor working functions; hydrostatic propulsion flow is excluded. The 110/112 mechanical lift is represented only insofar as the mod exposes hydraulic gameplay. Exact model pump/lift specifications unconfirmed.",
        "Steering: 110/112 and 330 mechanical steering; the 445 retains power-steering fallback."
    }
}

-- Zetor 25K / Porsche Junior 108 / Fortschritt RS09: low-power historic utility lift, not generic modern
-- tractor hydraulics.
vehicles["FS25_ClassicTractorsPack:z25k.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 120, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 308871 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308871&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 12 l/min, 120 bar, 600 kg rear lift for period 14-25 hp equipment and game-added lift functions. Exact original model specifications unconfirmed.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Zetor 25K / Porsche Junior 108 / Fortschritt RS09: low-power historic utility lift, not generic modern
-- tractor hydraulics.
vehicles["FS25_ClassicTractorsPack:junior108.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 120, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 308871 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308871&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 12 l/min, 120 bar, 600 kg rear lift for period 14-25 hp equipment and game-added lift functions. Exact original model specifications unconfirmed.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Zetor 25K / Porsche Junior 108 / Fortschritt RS09: low-power historic utility lift, not generic modern
-- tractor hydraulics.
vehicles["FS25_Fortschritt_RS09:xml/rs09.xml"] = {
    features = {
        year = 1957,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 120, rearLiftCapacityKg = 600,
            powerSteering = false
        }
    },
    references = {
        "ModHub 354716 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354716&title=fs2025",
        "Year: The first RS 09 implement-carrier generation appeared in 1957. https://www.tractorbook.de/traktoren/fortschritt/",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Estimate: 12 l/min, 120 bar, 600 kg rear lift for period 14-25 hp equipment and game-added lift functions. Exact original model specifications unconfirmed.",
        "Steering model: baseline mechanical steering, no power-steering retrofit established. A hydraulic working lift does not imply hydraulic steering."
    }
}

-- Fendt Farmer 307-309 Ci: conventional fixed-flow pump, separate hydraulic reservoir. Do not substitute
-- modern 300 Vario LS.
vehicles["FS25_FendtFarmer300Ci:data/farmer300.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40.5, reliefPressureBar = 200, ratedRpm = 2300,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 323208 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323208&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt_Farmer-309-C_Nr2-1823.pdf",
        "Model analogy: DLG 309 C measured maximum 40.5 l/min and 200 bar at rated 2300 rpm, separate 33-litre hydraulic reservoir. Applied to later 307-309 Ci siblings; precise Ci build pump unconfirmed."
    }
}

-- John Deere 3020/4020 family: constant-pressure closed-centre variable piston pump. ADS loadSensing
-- approximates the variable pump, not its control law.
vehicles["FS25_JohnDeere4020:JD_EYM_4020.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 53, reliefPressureBar = 138
        }
    },
    references = {
        "ModHub 318678 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318678&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/3020",
        "https://ihsg.acepumps.com/johnDeere/4020",
        "Model estimate: 53 l/min effective supply from ACE tractor maximum 14 US gpm and 138 bar from 2000 psi. Applied to related 3010/4000/4010/4320; exact option and nominal displacement flow unconfirmed."
    }
}

-- John Deere 3020/4020 family: constant-pressure closed-centre variable piston pump. ADS loadSensing
-- approximates the variable pump, not its control law.
vehicles["FS25_JohnDeere3020:JD_EYM_3020.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 53, reliefPressureBar = 138
        }
    },
    references = {
        "ModHub 318679 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318679&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/3020",
        "https://ihsg.acepumps.com/johnDeere/4020",
        "Model estimate: 53 l/min effective supply from ACE tractor maximum 14 US gpm and 138 bar from 2000 psi. Applied to related 3010/4000/4010/4320; exact option and nominal displacement flow unconfirmed."
    }
}

-- John Deere 3020/4020 family: constant-pressure closed-centre variable piston pump. ADS loadSensing
-- approximates the variable pump, not its control law.
vehicles["FS25_JohnDeere4320:JD_EYM_4320.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 53, reliefPressureBar = 138
        }
    },
    references = {
        "ModHub 335150 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=335150&title=fs2025",
        "https://ihsg.acepumps.com/johnDeere/3020",
        "https://ihsg.acepumps.com/johnDeere/4020",
        "Model estimate: 53 l/min effective supply from ACE tractor maximum 14 US gpm and 138 bar from 2000 psi. Applied to related 3010/4000/4010/4320; exact option and nominal displacement flow unconfirmed."
    }
}

-- John Deere 710/1630: historical European utility chassis; fixed engine tuning does not imply modern high-
-- flow hydraulics.
vehicles["FS25_JohnDeere710:xml/series710.xml"] = {
    features = {
        year = 1966,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 2000
        }
    },
    references = {
        "ModHub 365090 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=365090&title=fs2025",
        "Year: The Mannheim-built John Deere 710 was released in 1966 following the range presentation in 1965. https://www.tractordata.com/farm-tractors/001/8/0/1805-john-deere-710.html",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://www.jensales.com/content/ppp/john-deere-1630-tractor-service-manual.pdf",
        "Estimate: 40 l/min, 180 bar, 2000 kg rear lift for 50-70 hp period utility hardware. Exact pump design/control and build ratings unconfirmed; ADS gear is a provisional fixed-flow approximation, not a verified physical pump type."
    }
}

-- John Deere 710/1630: historical European utility chassis; fixed engine tuning does not imply modern high-
-- flow hydraulics.
vehicles["FS25_johnDeereSeries710:series710.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 2000
        }
    },
    references = {
        "ModHub 307758 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=307758&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://www.jensales.com/content/ppp/john-deere-1630-tractor-service-manual.pdf",
        "Estimate: 40 l/min, 180 bar, 2000 kg rear lift for 50-70 hp period utility hardware. Exact pump design/control and build ratings unconfirmed; ADS gear is a provisional fixed-flow approximation, not a verified physical pump type."
    }
}

-- John Deere 710/1630: historical European utility chassis; fixed engine tuning does not imply modern high-
-- flow hydraulics.
vehicles["FS25_johnDeereSeries710_Df:series710.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 2000
        }
    },
    references = {
        "ModHub 313582 v1.0.1.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313582&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "https://www.jensales.com/content/ppp/john-deere-1630-tractor-service-manual.pdf",
        "Estimate: 40 l/min, 180 bar, 2000 kg rear lift for 50-70 hp period utility hardware. Exact pump design/control and build ratings unconfirmed; ADS gear is a provisional fixed-flow approximation, not a verified physical pump type."
    }
}

-- John Deere 1630: factory closed-centre hydraulic system; ADS loadSensing is a variable-pump approximation,
-- not the original constant-pressure control law.
vehicles["FS25_JD1630FL:JD1630FL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 40, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 320028 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320028&title=fs2025",
        "https://www.jensales.com/content/ppp/john-deere-tractor-service-manual-jd-s-tm4286.pdf",
        "Estimate: 40 l/min effective standard hydraulic budget and 180 bar; exact pump displacement option unconfirmed."
    }
}

-- International 5088/5288/5488: PFC variable pump, even where 5088 power is close to the heuristic
-- threshold.
vehicles["FS25_IH5x88:IH_EYM_5x88.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 98, reliefPressureBar = 183
        }
    },
    references = {
        "ModHub 339107 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=339107&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/5088",
        "https://ihsg.acepumps.com/internationalHarvester/5488",
        "Model estimate: effective working supply 98 l/min from ACE 26 US gpm, relief 183 bar from 2650 psi; nominal displacement flow unconfirmed."
    }
}

-- International 1066/1206: period open-centre working circuit; engine repower does not create a variable
-- pump.
vehicles["FS25_farmall1066:farmall1066.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 49, reliefPressureBar = 138
        }
    },
    references = {
        "ModHub 330057 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=330057&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/1066",
        "Model estimate: 49 l/min effective supply from ACE 13 US gpm, 138 bar from 2000 psi; same hydraulic envelope used for earlier 1206 chassis, exact 1206 build unconfirmed."
    }
}

-- International 1066/1206: period open-centre working circuit; engine repower does not create a variable
-- pump.
vehicles["FS25_Farmall_EYM1206:Farmall_EYM1206.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 49, reliefPressureBar = 138
        }
    },
    references = {
        "ModHub 313081 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313081&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/1066",
        "Model estimate: 49 l/min effective supply from ACE 13 US gpm, 138 bar from 2000 psi; same hydraulic envelope used for earlier 1206 chassis, exact 1206 build unconfirmed."
    }
}

-- Case 970/1070 Agri King: open-centre working hydraulics, independent of repowered engines.
vehicles["FS25_JICase970_1070:Case_EYM_970.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 61
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {hydraulics = {
            reliefPressureBar = 131
        }}},
        {configurations = {motor = 2}, features = {hydraulics = {
            reliefPressureBar = 145
        }}},
        {configurations = {motor = 3}, features = {hydraulics = {
            reliefPressureBar = 131
        }}},
        {configurations = {motor = 4}, features = {hydraulics = {
            reliefPressureBar = 145
        }}},
    },
    references = {
        "ModHub 318677 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318677&title=fs2025",
        "https://ihsg.acepumps.com/case/970",
        "https://ihsg.acepumps.com/case/1070",
        "Model estimate: effective 61 l/min from ACE maximum 16 US gpm; relief 131 bar (970) / 145 bar (1070) converted from 1900/2100 psi. Nominal displacement flow unconfirmed."
    }
}

-- International 423: small 1960s fixed-flow utility hydraulic class.
vehicles["FS25_IH_mcCormick423:international_423.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 25, reliefPressureBar = 160, rearLiftCapacityKg = 1500
        }
    },
    references = {
        "ModHub 318247 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=318247&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 25 l/min, 160 bar, 1500 kg rear lift for a 45 hp period utility tractor; exact 423 factory specifications unconfirmed."
    }
}

-- Case IH Farmall regional powershift utility tractor: conventional working hydraulics, not an automatic LS
-- upgrade above 120 hp.
vehicles["FS25_CaseFarmall:CaseFarmall.xml"] = {
    features = {
        year = 2021,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 341721 v1.2.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341721&title=fs2025",
        "Year: Revised Brazilian Farmall 110A 4.5 L and 130A 6.7 L were listed in the 2021 market yearbook. https://pt.scribd.com/document/558301433/Anuario-de-tratores-2021-2022",
        "https://www.caseih.com/en-us/unitedstates/products/tractors/farmall-series",
        "Estimate: 80 l/min, 190 bar for the 120-140 hp conventional Farmall family. Exact regional model and fitted hydraulic package unconfirmed."
    }
}

-- Case IH Farmall regional powershift utility tractor: conventional working hydraulics, not an automatic LS
-- upgrade above 120 hp.
vehicles["FS25_CaseIH_FarmallMax140:CaseIH_Farmall.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 328940 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=328940&title=fs2025",
        "https://www.caseih.com/en-us/unitedstates/products/tractors/farmall-series",
        "Estimate: 80 l/min, 190 bar for the 120-140 hp conventional Farmall family. Exact regional model and fitted hydraulic package unconfirmed."
    }
}

-- Steyr Plus 4080-4120: 82 l/min open-centre package; independent of the 120 hp threshold.
vehicles["FS25_Steyr_Plus_Series:Steyr_Plus.xml"] = {
    features = {
        year = 2023,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 82
        }
    },
    references = {
        "ModHub 351284 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=351284&title=fs2025",
        "Year: STEYR launched the new Plus 4080-4120 generation at Agritechnica 2023. https://media.cnh.com/emea/steyr/st-latest-news/steyr--at-agritechnica--the-most-powerful-model-ever--a-radical-drivetrain-design---and-a-legend-ret/s/e3521330-9a65-44b5-aa15-2fe5713f5116",
        "https://assets.cnhindustrial.com/steyr/assets/Agriculture/Products/Tractors/Plus/Brochures/23s0018bfo_steyr_plus_p8_lowres.pdf",
        "Equipment assumption: published 82 l/min package; some regions/builds offer a lower-flow 64 l/min baseline, which is not separately selectable in this XML."
    }
}

-- New Holland T4.75-95: conventional open-centre utility working package.
vehicles["FS25_New_Holland_T4Series:newHollandT4Series.xml"] = {
    features = {
        year = 2012,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 64
        }
    },
    references = {
        "ModHub 348141 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=348141&title=fs2025",
        "Year: The New Holland T4.75/T4.85/T4.95 generation was presented at the end of 2012. https://www.koneviesti.fi/en/konedata/traktorit/new-holland/new-holland-t4-75-t4-115",
        "https://agriculture.newholland.com/en-gb/europe/products/agricultural-tractors/t4",
        "Estimate: 64 l/min working pump for the 75-95 hp T4 utility family; exact build pressure/lift and optional high-flow package unconfirmed."
    }
}

-- New Holland T6.110/130 PowerShift in this mod: preserve the conventional Electro Command class, not Auto
-- Command hydraulics.
vehicles["FS25_NewHolland_T6110_665TL:newHolland_T6.xml"] = {
    features = {
        year = 2014,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 190
        }
    },
    references = {
        "ModHub 354436 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=354436&title=fs2025",
        "Year: The Brazilian T6.110/T6.130 generation launched at Agrishow 2014. https://www.agriworld-revista.com/agriworld/wp-content/uploads/2016/06/AW17.pdf#page=39",
        "https://assets.cnhindustrial.com/nhag/eu/en-uk/assets/pdf/agricultural-tractors/T6_130008_INB_3.pdf",
        "Equipment estimate: standard open-centre 80 l/min, 190 bar package; optional CCLS is not established by the mod XML."
    }
}

-- New Holland T5.100/120 PowerShift: baseline open-centre Electro Command class.
vehicles["FS25_NewHollandT5:t5.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 84
        }
    },
    references = {
        "ModHub 336957 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336957&title=fs2025",
        "https://www.ag.brownandhurley.com.au/new-holland/tractors/t5-electro-command/",
        "Equipment estimate: 84 l/min conventional working pump; later CCLS/Auto Command or optional high-flow packages are not inferred from engine power."
    }
}

-- ISEKI TJV985: separate dual gear pumps, 60.3 l/min implements and 31.8 steering at 2200 rpm; 2237 kg rear
-- lift at 610 mm.
vehicles["FS25_Iseki_TJV_985:xml/TJV_985.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60.3, ratedRpm = 2200, separateSteeringPump = true,
            rearLiftCapacityKg = 2237, sharedTransmissionCircuit = true
        }
    },
    references = {
        "ModHub 336002 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=336002&title=fs2025",
        "https://tym-new.euwest01.umbraco.io/media/agkf2232/tjv985_imports_tractor_brochure_lite_version_12062023.pdf"
    }
}

-- Rigitrac SKE50 Electric: 54 l/min LS axial piston pump, rear/front lift 1800/1600 kg. Traction motor power
-- does not identify pump type.
vehicles["FS25_Rigitrac_SKE_50_Electric:xml/ske50.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 54, rearLiftCapacityKg = 1800, frontLiftCapacityKg = 1600,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 334883 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334883&title=fs2025",
        "https://res.cloudinary.com/hs1eurqmk/image/upload/v1569841953/ci97hgtfmmgwwek28zm1.pdf",
        "Circuit estimate: dedicated hydraulic work-oil system, no common mechanical transmission reservoir. Pump electric-drive speed control is not separately modeled by the existing ADS engine-rpm approximation."
    }
}

-- Aebi TT281: working hydraulics 40 l/min at 2600 rpm, 200 bar; propulsion hydrostat flow is not added.
vehicles["FS25_Aebi_TT281:xml/TT_281.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, ratedRpm = 2600, reliefPressureBar = 200
        }
    },
    references = {
        "ModHub 316696 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=316696&title=fs2025",
        "https://telemet.com/wp-content/uploads/2016/11/AL_TT281_en.pdf",
        "Model approximation: fixed-flow valve circuit represented by ADS gear; actual pump control design not established."
    }
}

-- MF 3700 AL: separate pumps for remotes (65 l/min), linkage (30) and services (30), all at 2300 rpm; rear
-- lift 3000 kg.
vehicles["FS25_Massey_Ferguson_Series_3700_AL:xml/series3700AL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 65, ratedRpm = 2300, separateSteeringPump = true,
            rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 334112 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=334112&title=fs2025",
        "https://www.masseyferguson.com/content/dam/public/masseyfergusonglobal/markets/en/assets/product-brochures/tractors/mf-3700-al/A-A-17023_MF_3700_AL_Brochure_English_V13_UB.pdf",
        "Model approximation: ADS has one shared working budget; use remote pump 65 l/min with independent services/steering, rather than fictitious unrestricted 125 l/min. Dedicated linkage pump cannot be represented independently."
    }
}

-- ArmaTrac 1104 Lux: factory 60 l/min at 2400 rpm, 190 bar, 5000 kg rear lift.
vehicles["FS25_ArmaTrac_1104:xml/Series_1104.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, ratedRpm = 2400, reliefPressureBar = 190,
            rearLiftCapacityKg = 5000
        }
    },
    references = {
        "ModHub 320619 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=320619&title=fs2025",
        "https://armatrac.com/shared/files/1104_k.pdf",
        "Architecture interpretation: conventional fixed-flow hydraulic package represented by ADS gear."
    }
}

-- Huerlimann XM T4i mechanical PowerShift: base 60 l/min hydraulic package and independent steering;
-- 60ECO/90 l/min are alternatives.
vehicles["FS25_xmT4i:huerlimannXM4Ti.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, separateSteeringPump = true
        }
    },
    references = {
        "ModHub 321823 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=321823&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Model approximation: single-pump fixed-flow base system represented by ADS gear; no optional ECO/90 l/min package inferred from motor selection."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFOF:SDFOFS.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 314840 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314840&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFOF:SDFOFM.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 314840 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314840&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFOF:SDFOFL.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 314840 v1.1.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=314840&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFV:SDFVCab.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 317027 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317027&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFV:SDFVNoCab.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 317027 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317027&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFV_crossplay:SDFVCab.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 317028 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317028&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- SDF Silver/R4/XT/Agrotrac and vineyard Golden/Agile/XN/AgroCompact: conventional mechanical generation,
-- not modern LS from tuned power.
vehicles["FS25_SDFV_crossplay:SDFVNoCab.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 180, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 317028 v1.0.0.1; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=317028&title=fs2025",
        "https://www.huerlimann-tractors.com/en-eu/tractors/30-xm-t4i",
        "Estimate: 50 l/min working pump and 180 bar by comparable SDF mechanical fixed-flow circuits; smaller vineyard chassis rear lift 2500 kg. Exact older build pump packages unconfirmed."
    }
}

-- UTB/Fiat Universal 650: original 65 hp mechanical hydraulic hardware remains through fictional 200-250 hp
-- engine choices.
vehicles["FS25_UTB_Universal_650:xml/Universal_650_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 175, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 322170 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322170&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 35 l/min, 175 bar and 2500 kg rear lift for original 65-90 hp conventional utility chassis; exact original factory pump rating unconfirmed."
    }
}

-- UTB/Fiat Universal 650: original 65 hp mechanical hydraulic hardware remains through fictional 200-250 hp
-- engine choices.
vehicles["FS25_UTB_Universal_650:xml/Universal_650_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 175, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 322170 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322170&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 35 l/min, 175 bar and 2500 kg rear lift for original 65-90 hp conventional utility chassis; exact original factory pump rating unconfirmed."
    }
}

-- UTB/Fiat Universal 650: original 65 hp mechanical hydraulic hardware remains through fictional 200-250 hp
-- engine choices.
vehicles["FS25_FIAT_Universal_650:xml/Universal_650_2WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 175, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 322198 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322198&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 35 l/min, 175 bar and 2500 kg rear lift for original 65-90 hp conventional utility chassis; exact original factory pump rating unconfirmed."
    }
}

-- UTB/Fiat Universal 650: original 65 hp mechanical hydraulic hardware remains through fictional 200-250 hp
-- engine choices.
vehicles["FS25_FIAT_Universal_650:xml/Universal_650_4WD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 35, reliefPressureBar = 175, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 322198 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=322198&title=fs2025",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 35 l/min, 175 bar and 2500 kg rear lift for original 65-90 hp conventional utility chassis; exact original factory pump rating unconfirmed."
    }
}

-- DT-75 SMD crawler: period fixed-displacement hydraulic circuit, not LS from a replacement engine.
vehicles["FS25_DT75_IC:dt75_SMD_PD.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 140, rearLiftCapacityKg = 2000,
            sharedTransmissionCircuit = false, powerSteering = false
        }
    },
    references = {
        "ModHub 324236 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324236&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 60 l/min, 140 bar, 2000 kg rear lift for period heavy crawler working hydraulics. XML operating mass is not a valid 90%-mass hitch rating. Exact NSH pump/regulator build unconfirmed.",
        "Steering: period crawler clutch/brake steering, no hydrostatic wheel-steering consumer."
    }
}

-- DT-75 SMD crawler: period fixed-displacement hydraulic circuit, not LS from a replacement engine.
vehicles["FS25_DT75_IC:dt75_SMD_starter.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 140, rearLiftCapacityKg = 2000,
            sharedTransmissionCircuit = false, powerSteering = false
        }
    },
    references = {
        "ModHub 324236 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=324236&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 60 l/min, 140 bar, 2000 kg rear lift for period heavy crawler working hydraulics. XML operating mass is not a valid 90%-mass hitch rating. Exact NSH pump/regulator build unconfirmed.",
        "Steering: period crawler clutch/brake steering, no hydrostatic wheel-steering consumer."
    }
}

-- Fortschritt ZT300/303: period fixed-flow working circuit, not a scaled modern tractor pump.
vehicles["FS25_Fortschritt_ZT300_Pack:xml/ZT300.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 160, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 330353 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=330353&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 50 l/min, 160 bar and 3000 kg rear lift for the 90-100 hp ZT mechanical family; exact factory specifications unconfirmed."
    }
}

-- Fortschritt ZT300/303: period fixed-flow working circuit, not a scaled modern tractor pump.
vehicles["FS25_Fortschritt_ZT300_Pack:xml/ZT_303.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 160, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 330353 v1.5.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=330353&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "Estimate: 50 l/min, 160 bar and 3000 kg rear lift for the 90-100 hp ZT mechanical family; exact factory specifications unconfirmed."
    }
}

-- Renault 751/781 and Lizard equivalents: period 75-78 hp conventional mechanical hydraulics.
vehicles["FS25_PackRenault_7X14s:renault7X1s.xml"] = {
    features = {
        year = 1979,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 363194 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363194&title=fs2025",
        "Year: Renault began producing the default two-wheel-drive 751 S in April 1979. https://www.atr-agri.com/cata_ta.php?atrnum=0160",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 40 l/min, 180 bar and 3000 kg rear lift by contemporary 75-80 hp mechanical utility tractors; exact Renault build specifications unconfirmed."
    }
}

-- Renault 751/781 and Lizard equivalents: period 75-78 hp conventional mechanical hydraulics.
vehicles["FS25_PackRenault_7X14s:renault7X14s.xml"] = {
    features = {
        year = 1979,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 363194 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363194&title=fs2025",
        "Year: Renault began producing the default four-wheel-drive 751-4 S in April 1979. https://www.atr-agri.com/cata_ta.php?atrnum=0159",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 40 l/min, 180 bar and 3000 kg rear lift by contemporary 75-80 hp mechanical utility tractors; exact Renault build specifications unconfirmed."
    }
}

-- Renault 751/781 and Lizard equivalents: period 75-78 hp conventional mechanical hydraulics.
vehicles["FS25_PackLizard_7X14s_crossplay:Lizard7X1s.xml"] = {
    features = {
        year = 1979,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 363210 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363210&title=fs2025",
        "Year: Lizard counterpart of the two-wheel-drive Renault 751 S introduced in April 1979. https://www.atr-agri.com/cata_ta.php?atrnum=0160",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 40 l/min, 180 bar and 3000 kg rear lift by contemporary 75-80 hp mechanical utility tractors; exact Renault build specifications unconfirmed."
    }
}

-- Renault 751/781 and Lizard equivalents: period 75-78 hp conventional mechanical hydraulics.
vehicles["FS25_PackLizard_7X14s_crossplay:Lizard7X14s.xml"] = {
    features = {
        year = 1979,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 40, reliefPressureBar = 180, rearLiftCapacityKg = 3000
        }
    },
    references = {
        "ModHub 363210 v2.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=363210&title=fs2025",
        "Year: Lizard counterpart of the four-wheel-drive Renault 751-4 S introduced in April 1979. https://www.atr-agri.com/cata_ta.php?atrnum=0159",
        "https://castlebellingham.ie/wp-content/uploads/2025/12/Searchable-MF-165-168-185-188-Workshop-manual.pdf",
        "Estimate: 40 l/min, 180 bar and 3000 kg rear lift by contemporary 75-80 hp mechanical utility tractors; exact Renault build specifications unconfirmed."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_Buehrer6105:series6105.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 313575 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=313575&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- 1970s-1990s 100-170 hp conventional mechanical tractor: fixed working pump; power tuning must not convert
-- it to modern high-flow LS.
vehicles["FS25_buehrer6105DF:series6105.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 55, reliefPressureBar = 180
        }
    },
    references = {
        "ModHub 310648 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310648&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt-Favorit-615-LSA_Nr985_1985.pdf",
        "https://unearthag.com/wp-content/uploads/2024/08/VALTRA_8050_8150_8400_8450_8550_8750.pdf",
        "Estimate: 55 l/min and 180 bar for this mechanical 100-170 hp era, below the contemporary Fendt 72 and Valmet 73 l/min combined working systems. Exact model pump unconfirmed; other fields retain fallback."
    }
}

-- Lizard Kastrnka homemade RS09-powered tractor: a modest fixed-flow retrofit envelope, not a pump sized to
-- tuned engine power.
vehicles["FS25_LizardKastrnka:Kastrnka.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 140, rearLiftCapacityKg = 1000
        }
    },
    references = {
        "ModHub 310798 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=310798&title=fs2025",
        "https://beltrakt.ru/images/documents/knigi/gerasimov%20a.d.%20i%20dr.%20traktor%20t-25%20%28ustrojstvo%20i%20ekspluataciya%29%20%281972%29.pdf",
        "Retrofit estimate: 20 l/min, 140 bar and 1000 kg rear lift for the homemade utility chassis. No production-machine factory specification exists."
    }
}

-- Lizard 4100 one-cylinder utility: retain the author-declared 2500 kg lift rather than estimating from XML
-- component mass.
vehicles["FS25_lizard4100:4100.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 25, reliefPressureBar = 160, rearLiftCapacityKg = 2500
        }
    },
    references = {
        "ModHub 323694 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=323694&title=fs2025",
        "https://www.farming-simulator.com/mod.php?mod_id=323694&title=fs2025",
        "Estimate: 25 l/min, 160 bar fixed-flow working circuit for this old 45 hp utility chassis. Lift 2500 kg is mod-author data, not independently verified manufacturer data."
    }
}

-- New Holland TK90M/TK100M/TK110M field crawler: conventional working circuit; hydrostatic steering flow is
-- not implement flow.
vehicles["FS25_newHolland_TK4_series:TK4Series_RubberTrack.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 311103 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=311103&title=fs2025",
        "https://agriculture.newholland.com/en/asiapacific/products/agricultural-tractors/tk4",
        "Estimate: 45 l/min, 180 bar and 3500 kg rear lift for the wider 85-107 hp field crawler, compared with smaller diesel TK4.80V 36 l/min/3535 kg; exact regional model specification unconfirmed."
    }
}

-- New Holland TK90M/TK100M/TK110M field crawler: conventional working circuit; hydrostatic steering flow is
-- not implement flow.
vehicles["FS25_newHolland_TK4_series:TK4Series_IronTrack.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, rearLiftCapacityKg = 3500
        }
    },
    references = {
        "ModHub 311103 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=311103&title=fs2025",
        "https://agriculture.newholland.com/en/asiapacific/products/agricultural-tractors/tk4",
        "Estimate: 45 l/min, 180 bar and 3500 kg rear lift for the wider 85-107 hp field crawler, compared with smaller diesel TK4.80V 36 l/min/3535 kg; exact regional model specification unconfirmed."
    }
}

-- International TX-178 historic prototype: period working hydraulics, not modern LS inferred solely from 120
-- hp.
vehicles["FS25_IHTX_178:IH_EYM_TX_178.i3d.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 140
        }
    },
    references = {
        "ModHub 341187 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=341187&title=fs2025",
        "https://ihsg.acepumps.com/internationalHarvester/1066",
        "Estimate: gear 50 l/min and 140 bar by contemporary International fixed-flow field tractors; prototype hydraulic specification not found."
    }
}

-- Carraro Compact VLB75: compact vineyard tractor with 1800 kg electronic rear lift and 50+30 l/min dual
-- hydraulic pumps.
vehicles["FS25_carraroCompactVLB75:compact75.xml"] = {
    features = {
        year = 2018,
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, separateSteeringPump = true, rearLiftCapacityKg = 1800
        }
    },
    references = {
        "ModHub 347875 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=347875&title=fs2025",
        "Year: The Compact VLB version of Carraro's new Stage V Compact range debuted at EIMA 2018. https://www.trattoriweb.com/carraro-agritalia-lancia-la-nuova-gamma-compact/",
        "https://agricortes.com/wp-content/uploads/2023/05/Carraro-Compact-ES.pdf",
        "Model approximation: 50 l/min working budget, 30 l/min secondary/services circuit kept separate as independent steering; not fictitious unrestricted 80 l/min implement flow. Exact oil routing unconfirmed."
    }
}

-- Fendt 380 GTA: original fixed-flow equipment-carrier generation with separate work oil; not modern Vario
-- LS.
vehicles["FS25_fendtFarmConPack:vehicles/fendt/gta380/gta380.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 45, reliefPressureBar = 180, sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 308470 v1.0.0.3; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=308470&title=fs2025",
        "https://pruefberichte.dlg.org/filestorage/Fendt_Farmer-309-C_Nr2-1823.pdf",
        "Estimate: gear 45 l/min, 180 bar and separate working reservoir by comparable 1980s-1990s Fendt mechanical equipment carriers/utility tractors; exact GTA380 factory pump data unconfirmed."
    }
}

-- New Holland TS90-115: mod uses a 24-speed PowerShift/dual-command-style transmission; retain the fixed-
-- flow hydraulic class through turbo options.
vehicles["FS25_NH_TSSeries:TS_Series.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 66
        }
    },
    references = {
        "ModHub 343904 v1.0.0.0; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=343904&title=fs2025",
        "https://www.ebooklibonline.com/onlinepages/SM-New%20Holland%20TS90%2C%20TS100%2C%20TS110%20Tractor.pdf",
        "Equipment estimate: 66 l/min gear working budget for the conventional 24-speed family, not the optional ElectroShift/CCLS package. Exact regional pump and transmission mapping unconfirmed; no LS upgrade follows TS115 Turbo engine power."
    }
}

-- Lindner Geotrac 134 ep: Bosch-Rexroth LS variable pump, maximum 121 l/min working flow at 200 bar; rear
-- lift 6600 kp (kgf).
vehicles["FS25_lindnerGeotrac134EP:geotrac134EP.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 121, reliefPressureBar = 200, rearLiftCapacityKg = 6600,
            sharedTransmissionCircuit = false
        }
    },
    references = {
        "ModHub 327420 v1.0.0.2; modDesc storeItem XML verified: https://www.farming-simulator.com/mod.php?mod_id=327420&title=fs2025",
        "https://pimcore.lindner-traktoren.at/PDFs/Prospekte/alt/Prospekt_Geotrac_124-134_ep_A4.pdf"
    }
}

-- ==========================================================
--              MODHUB TRACTORS WITH MODEL YEARS ONLY
-- ==========================================================

vehicles["FS25_Universal_445DTC:utb_445dtc.xml"] = {
    features = {year = 1981},
    references = {
        "Year: The author explicitly modeled the Slovenian 1981 Universal 445-DTC version. https://www.farming-simulator.com/mod.php?mod_id=384209&title=fs2025"
    }
}

vehicles["FS25_Lizard5000:xml/Ford5000_4x4.xml"] = {
    features = {year = 1964},
    references = {
        "ModHub 377736: https://www.farming-simulator.com/mod.php?mod_id=377736&title=fs2025",
        "Year: The Ford 5000 platform and its Roadless four-wheel-drive counterpart both appeared in 1964. https://www.koneviesti.fi/en/konedata/traktorit/ford/roadless-ploughmaster-65-90"
    }
}

vehicles["FS25_Lizard5000:xml/Ford5000_2x4.xml"] = {
    features = {year = 1964},
    references = {
        "ModHub 377736: https://www.farming-simulator.com/mod.php?mod_id=377736&title=fs2025",
        "Year: Lizard counterpart of the Ford 5000 introduced with the Basildon 6X range in 1964. https://media.cnh.com/emea/new-holland/nha-latest-news/basildon-new-holland-plant-commemorates-six-decades-of-production-with-special-edition-tractor/s/0e508f95-a1cf-4f0c-a7ac-50f7fd64bf47"
    }
}

vehicles["FS25_Ford5000:xml/Ford5000_4x4.xml"] = {
    features = {year = 1964},
    references = {
        "ModHub 377733: https://www.farming-simulator.com/mod.php?mod_id=377733&title=fs2025",
        "Year: The Ford 5000 platform and its Roadless four-wheel-drive counterpart both appeared in 1964. https://www.koneviesti.fi/en/konedata/traktorit/ford/roadless-ploughmaster-65-90"
    }
}

vehicles["FS25_Ford5000:xml/Ford5000_2x4.xml"] = {
    features = {year = 1964},
    references = {
        "ModHub 377733: https://www.farming-simulator.com/mod.php?mod_id=377733&title=fs2025",
        "Year: Ford introduced the 5000 with the Basildon 6X range in 1964. https://media.cnh.com/emea/new-holland/nha-latest-news/basildon-new-holland-plant-commemorates-six-decades-of-production-with-special-edition-tractor/s/0e508f95-a1cf-4f0c-a7ac-50f7fd64bf47"
    }
}

vehicles["FS25_steyrProfiCVT_JT:profiCVT.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 380087: https://www.farming-simulator.com/mod.php?mod_id=380087&title=fs2025",
        "Year: STEYR presented the Stage IV Profi CVT generation spanning 4115 to 4145 in June 2016. https://media.cnh.com/EMEA/steyr/st-latest-news/efficiency-and-versatility-in-a-fresh-new-design/s/726fd9ec-48ca-4457-822e-1974699212cf"
    }
}

vehicles["FS25_NewHollandT6000_2WD:newHollandT6.xml"] = {
    features = {year = 2012},
    references = {
        "ModHub 378748: https://www.farming-simulator.com/mod.php?mod_id=378748&title=fs2025",
        "Year: The default T6.140 entered production with the first T6 generation in 2012. https://www.tractordata.com/farm-tractors/007/6/2/7626-new-holland-t6140-engine.html"
    }
}

vehicles["FS25_Fortschritt_RS01_Pionier:Xml/RS01_Pionier.xml"] = {
    features = {year = 1949},
    references = {
        "ModHub 376861: https://www.farming-simulator.com/mod.php?mod_id=376861&title=fs2025",
        "Year: RS 01/40 Pionier production began in Zwickau in 1949. https://www.koneviesti.fi/en/konedata/traktorit/fortschritt-ja-muut-ddr-traktorit/rs-01"
    }
}

vehicles["FS25_Fortschritt_RS01_Pionier:Xml/RS01_TypHarz.xml"] = {
    features = {year = 1957},
    references = {
        "ModHub 376861: https://www.farming-simulator.com/mod.php?mod_id=376861&title=fs2025",
        "Year: The improved RS 01/40 II Typ Harz entered production in 1957. https://www.ifa-museum-nordhausen.de/index-c.php?ID=131"
    }
}

vehicles["FS25_ValtraASeries:aSeries.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 376345: https://www.farming-simulator.com/mod.php?mod_id=376345&title=fs2025",
        "Year: Valtra introduced the fifth-generation A Series with A105 and A115 HiTech 4 in 2021. https://brandhub.agcocorp.com/content/valtra/en/news-and-events/valtra-introduces-5th-generation-a-series.html"
    }
}

vehicles["FS25_fendt_300variogen4:data/fendt300VarioGen4.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 374529: https://www.farming-simulator.com/mod.php?mod_id=374529&title=fs2025",
        "Year: The fourth-generation Fendt 311 Vario became available when Fendt expanded the FendtONE 300 lineup in 2020. https://www.fendt.com/za/new-generation-for-all-models-of-the-fendt-300-vario-series"
    }
}

vehicles["FS25_Fendt200VarioGen3:vario200.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 374649: https://www.farming-simulator.com/mod.php?mod_id=374649&title=fs2025",
        "Year: The third-generation Fendt 200 Vario entered production in January 2021. https://www.fendt.com/za/12-fendt-200-vario"
    }
}

vehicles["FS25_johnDeere5MSeries:series5M.xml"] = {
    features = {year = 2008},
    references = {
        "ModHub 376143: https://www.farming-simulator.com/mod.php?mod_id=376143&title=fs2025",
        "Year: The original John Deere 5M generation including the 5085M, 5095M and 5105M debuted in 2008. https://www.tractordata.com/farm-tractors/tractor-brands/johndeere/johndeere-tractors-year-sorted.html"
    }
}

vehicles["FS25_Steyr_ProfiCVT:profiCVT.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 374868: https://www.farming-simulator.com/mod.php?mod_id=374868&title=fs2025",
        "Year: The default four-cylinder 4115 belongs to the Stage IV Profi CVT generation introduced in 2016. https://media.cnh.com/EMEA/steyr/st-latest-news/efficiency-and-versatility-in-a-fresh-new-design/s/726fd9ec-48ca-4457-822e-1974699212cf"
    }
}

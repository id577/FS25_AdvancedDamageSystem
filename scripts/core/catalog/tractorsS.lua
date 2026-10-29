-- ==========================================================
--               CATALOG: SMALL TRACTORS (tractorsS)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
local vehicles = ADS_VehicleCatalog.vehicles

-- Landini Rex 4 (70-102 hp). Standard tandem pump: 50 l/min for the lift and
-- valves, a separate 28 l/min steering pump. The brochure states no pressure.
vehicles["basegame:data/vehicles/landini/seriesREX4/seriesREX4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50,
            ratedRpm = 2200, rearLiftCapacityKg = 2700,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Landini Rex 4 V brochure 2017 (agromaquinaria.es)", "Claude estimate: sharedTransmissionCircuit"}
}

-- Antonio Carraro Mach 4R (98 hp): 160 bar, rear lift 2400 kg. The brochure offers up to 51 l/min.
-- The retained 55 l/min is a class estimate, within 10% of that option; standard pump flow is unverified.
vehicles["basegame:data/vehicles/antonioCarraro/mach4R/mach4R.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 160,
            pumpType = "gear", pumpFlowLpm = 55, rearLiftCapacityKg = 2400,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Antonio Carraro Mach 4 R 98 hp technical data: https://exportpagescdn.net/v2/pdfs/product/14d797db-331a-11eb-8cb1-0cc47a40e97c/four-crawler-tractor-mach-4r-by-antonio-carraro-spa.pdf", "Claude estimate: pumpType, pumpFlowLpm, separateSteeringPump, sharedTransmissionCircuit"}
}

-- Antonio Carraro Tony TTR 10900: standard gear pump 44.4 l/min at 2400 rpm (52.6 optional), 160 bar.
-- The same Aggregat 2 pump supplies the lift, remotes and steering; rear lift remains a 2400 kg analogy.
vehicles["basegame:data/vehicles/antonioCarraro/tony10900TTR/tony10900TTR.xml"] = {
    features = {
        hydraulics = {
            reliefPressureBar = 160, ratedRpm = 2400,
            pumpType = "gear", pumpFlowLpm = 44.4, rearLiftCapacityKg = 2400,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"Antonio Carraro Tony TTR 10900 operator manual 00-0220, January 2020, pp. 282-283: https://de.scribd.com/document/689770087/BAL-TTR-Tony", "Claude estimate: rearLiftCapacityKg, sharedTransmissionCircuit"}
}

-- Case IH Farmall C (90-117 hp): open-centre implement pump 82 l/min (optional, the only figure published),
-- rear lift 4700 kg at the ball ends.
vehicles["basegame:data/vehicles/caseIH/farmall120C/farmall120C.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 82, rearLiftCapacityKg = 4700,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Farmall C brochure (storyblok), Farmall 100C/120C table", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Case IH Vestrum 100-130: PFC 110 l/min, 200 bar, rear lift 5600 kg.
-- The listed Vestrum 130 CVX has a separate 36 l/min steering pump; steering evidence is dealer specification.
vehicles["basegame:data/vehicles/caseIH/vestrum130/vestrum130.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 5600,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Case IH Vestrum brochure, hydraulic specifications: https://jhfitzpatrick.ie/wp-content/uploads/2019/07/Vestrum_cvxdrive.pdf", "Vestrum 130 CVX dealer specification (36 l/min steering pump, common gearbox/hydraulic oil): https://www.intractor.com/ads/open-field-tractors-up-to-130-hp/case-ih-vestrum-130-cvx-new.htm"}
}

-- Claas Arion 410-470: base open-centre system 60 l/min, 195 bar. Optional systems deliver 100, 110 or 150 l/min.
-- The base 410/420 rear lift is 4500 kg; larger-model and LS lift options are not represented by this shared entry.
vehicles["basegame:data/vehicles/claas/arion400/arion400.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 195, rearLiftCapacityKg = 4500,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"CLAAS Arion 400 brochure (base 60 l/min, optional 100/110/150): https://www.claas.com/caas/claas/media/67316/data/32160d34c40a75a7a5fbf6620b221834", "Konedata: Claas Arion 410-470 (2021), 410/420 rear lift 4500 kg", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Deutz-Fahr 6C RVshift (6115C-6135C): standard gear pump 90 l/min (LS 120 optional),
-- rear lift 5000 kg (7000 optional), front 3000 kg, independent steering pump. Common oil is a model estimate.
vehicles["basegame:data/vehicles/deutzFahr/series6C/series6C.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 90, rearLiftCapacityKg = 5000, frontLiftCapacityKg = 3000,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Deutz-Fahr Series 6C brochure, hydraulics and linkage: https://www.deutz-fahr.com/media/308.8905.3.4-1_Serie_6_C_EN.pdf", "Deutz-Fahr Series 6C RVshift technical data: https://www.deutz-fahr.com/media/308.8919.3.4-0_Serie_6C_FARMotion_LRC_EN_JB7RHyK.pdf", "Review estimate: sharedTransmissionCircuit true for the conventional RVshift tractor; dedicated clean-oil reservoir not established"}
}

-- Fendt 200 V Vario: dual gear pump 75 l/min, rear lift 2828 kg, front 2426 kg.
-- Transmission and working hydraulics have separate oil supplies.
vehicles["basegame:data/vehicles/fendt/vario200/vario200.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 75, rearLiftCapacityKg = 2828, frontLiftCapacityKg = 2426,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Fendt 200 V/F/P Vario technical data (lift values converted from daN)", "Fendt 200 V/F/P separate transmission/hydraulic oil: https://www.fendt.com/us/products/tractors/fendt-200-vfp-vario", "Claude estimate: separateSteeringPump"}
}

-- Fendt 300 Vario Gen4: LS pump 110 l/min (Profi; Power also offers tandem gear pumps),
-- rear lift 6078 kg, front 3192 kg. Transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/fendt/vario300/vario300.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, rearLiftCapacityKg = 6078, frontLiftCapacityKg = 3192,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Fendt 300 Vario Gen4 technical data (lift values converted from daN)", "Fendt 300 Vario Gen4 brochure, pp. 20-21 (separate oil supplies): https://grapak.hr/storage/_sites/grapakkorpo/app/media/document/425-fendt_300_vario_katalog_hr.pdf", "Claude estimate: separateSteeringPump"}
}

-- Fendt 500 Vario: LS pump 75 l/min (Power), 110 (Profi), 158 optional; 110 is retained.
-- Rear lift 7890 kg; transmission and hydraulic oil supplies are separate.
vehicles["basegame:data/vehicles/fendt/vario500/vario500.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200, rearLiftCapacityKg = 7890,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Konedata: Fendt 512-516 Vario (2021), hydraulic flow, pressure and rear lift", "Fendt 500 Vario brochure, pp. 20-21 (separate oil supplies): https://device.report/m/b67aa42c830c65eaf1cac54ffdea36204c2689eae9f34a914409ca7ec9b5b3a7", "Claude estimate: separateSteeringPump"}
}

-- Iseki TJW1233 (123 hp): published rear lift 53940 N (5500 kgf).
-- The 66 l/min open-centre pump remains a TJW105 analogy, not a published TJW1233 specification.
vehicles["basegame:data/vehicles/iseki/seriesTJW/seriesTJW.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 66, rearLiftCapacityKg = 5500,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Iseki TJW3 brochure, TJW1233 specifications: https://products.iseki.co.jp/cms/upload/pdf/catalog/TJW3_2022.4.pdf", "Claude estimate: pumpType, pumpFlowLpm (TractorData TJW105 analogy), separateSteeringPump, sharedTransmissionCircuit"}
}

-- John Deere 3650: closed-centre constant-pressure variable-displacement piston pump, not open-centre gear.
-- ADS has no constant-pressure type: loadSensing is a variable-pump approximation, not the real control system.
-- The retained 84 l/min is the larger pump option; 190 bar and 5690 kg lift are retained regional figures.
-- Steering is estimated as priority-fed from the main high-pressure circuit, rather than a dedicated steering pump.
vehicles["basegame:data/vehicles/johnDeere/series3650/series3650.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 84, reliefPressureBar = 190, rearLiftCapacityKg = 5690,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"John Deere TM4443 (December 1988), hydraulic specifications: https://www.powershow.com/view0/9bfb74-ZTNlN/JOHN_DEERE_3650_TRACTOR_Service_Repair_Manual_Instant_Download_tm4443_powerpoint_ppt_presentation", "Konedata: John Deere 3050-3650 (84 l/min, 190 bar, 5690 kg)", "TractorData (different pump/lift specification): https://www.tractordata.com/farm-tractors/005/0/0/5000-john-deere-3650.html", "Review model approximation: constant-pressure variable pump represented by loadSensing", "Review estimate: separateSteeringPump false, priority steering from main supply; precise circuit diagram not found", "Claude estimate: sharedTransmissionCircuit"}
}

-- John Deere 6M (110-155 hp): pressure and flow compensated (load sensing) 80 l/min, 114 l/min optional;
-- rear hitch 6000 kg (6125M, optional) and front hitch 4000 kg. Pressure is not published.
vehicles["basegame:data/vehicles/johnDeere/series6M/series6M.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 114, rearLiftCapacityKg = 6000, frontLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"deere.com 6M brochure (4p-tractor-6m-eng)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Lindner Lintrac 130 (136 hp): Bosch variable-displacement pump 88 l/min (100 optional), rear lift 4900 kg.
vehicles["basegame:data/vehicles/lindner/lintrac130/lintrac130.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 88, rearLiftCapacityKg = 4900,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"top agrar: Lindner praesentierte stufenlosen Lintrac 130", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Massey Ferguson 5700 S (95-130 hp): standard gear pump 58 l/min (100 with a second pump, 110 with load
-- sensing), 200 bar, lift 5200 kg.
vehicles["basegame:data/vehicles/masseyFerguson/series5700S/series5700S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 58, reliefPressureBar = 200, rearLiftCapacityKg = 5200,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Konedata: Massey Ferguson 5709 S-5713 S", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- New Holland TK4 Methane Power (75 hp): 36 l/min implement pump is a diesel TK4.80V analogy.
-- Rear lift 3535 kg is also the published diesel TK4.80V value, used as a closer chassis analogy.
-- The methane prototype hydraulic specification has not been independently confirmed.
vehicles["basegame:data/vehicles/newHolland/tk4/tk4.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 36, rearLiftCapacityKg = 3535,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"New Holland diesel TK4.80V: 36 l/min implement pump, separate steering pump, lift 3535 kg: https://agriculture.newholland.com/en/asiapacific/products/agricultural-tractors/tk4", "Review estimate: diesel TK4.80V hydraulics applied to Methane Power prototype; not manufacturer-confirmed for methane", "Claude estimate: sharedTransmissionCircuit"}
}

-- Rigitrac SKH 60: LS axial-piston pump 60 l/min at 1900 rpm, 200 bar; separate steering pump 25 l/min.
-- Front and rear lift use the published continuous 2000 kg ratings; peak lift is not specified.
vehicles["basegame:data/vehicles/rigitrac/skh60/skh60.xml"] = {
    features = {
        hydraulics = {
            ratedRpm = 1900, frontLiftCapacityKg = 2000,
            pumpType = "loadSensing", pumpFlowLpm = 60, rearLiftCapacityKg = 2000,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Rigitrac SKH 60 technical data (60 l/min at 1900 rpm, steering 25 l/min, continuous lift 2000/2000 kg): https://www.rigitrac.com/produkte/rigitrac-skh-60/rt-skh-60-technische-informationen/", "Claude estimate: sharedTransmissionCircuit"}
}

-- Same Virtus 135 RVshift: standard gear pump 90 l/min (LS 120 optional), 200 bar,
-- rear lift 5000 kg (7000 optional). The game inherits Deutz-Fahr 6C; common oil is estimated for both.
vehicles["basegame:data/vehicles/same/virtus135RVShift/virtus135RVShift.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 200, rearLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Konedata: Same Virtus 115-135 (2022)", "FS25 same/virtus135RVShift/virtus135RVShift.xml: parentFile deutzFahr/series6C/series6C.xml", "Claude estimate: separateSteeringPump", "Review estimate: sharedTransmissionCircuit true, matching the Deutz-Fahr 6C RVshift analog; reservoir separation unverified"}
}

-- Zetor Crystal 16045 (150 hp, vintage model): lift pump 31 l/min at 1870 rpm and 15.7 MPa (157 bar),
-- rear lift 4000 kg at lower-link ends. The separate PTO-speed micropump is not added to implement flow.
vehicles["basegame:data/vehicles/zetor/crystal16045/crystal16045.xml"] = {
    features = {
        hydraulics = {
            ratedRpm = 1870,
            pumpType = "gear", pumpFlowLpm = 31, reliefPressureBar = 157, rearLiftCapacityKg = 4000,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Zetor 10011/10045/16045 operator manual, section VII (31 l/min at 1870 rpm, 15.7 MPa, 4000 kgf): https://www.scribd.com/document/893977207/Zetor-Tractor-10011-16045-Operation-and-Maintenance-Manual-ENG", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Zetor Forterra HSX 120-140: gear pump 70 l/min, retained 190 bar; maximum rear lift 85 kN
-- (about 8670 kgf). Lift force is not the same as permissible transported implement mass.
vehicles["basegame:data/vehicles/zetor/forterraHSX140/forterraHSX140.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190, rearLiftCapacityKg = 8670,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Zetor Forterra brochure, pp. 2/14: HSX maximum lift 85 kN, converted with g=9.80665: https://www.zetor.co.uk/data/files/traktor-forterra-en.pdf", "Konedata: Forterra HSX/HD (flow, retained pressure)", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Zetor Proxima HS (76-117 hp): 50 l/min (60 in Finland), 190 bar, lift 3970 kg.
vehicles["basegame:data/vehicles/zetor/proximaHS120/proximaHS120.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 190, rearLiftCapacityKg = 3970,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Konedata: Zetor Proxima HS 80-120", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Claas Arion 550 (145-165 hp, shop category tractorsS): load sensing, 110 l/min standard (150 optional),
-- 200 bar, rear hitch 5100 kg at 610 mm.
vehicles["basegame:data/vehicles/claas/arion550/arion550.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 200,
            rearLiftCapacityKg = 5100,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"tractordata.com: Claas Arion 550", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

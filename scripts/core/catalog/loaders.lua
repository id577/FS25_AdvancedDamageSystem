-- ==========================================================
--                 CATALOG: LOADERS (loaders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Telehandlers, wheel loaders, skid steers, forklifts and front loaders with their own boom.
-- boomLiftCapacityKg is the modeled total at relief (attachment + contents).
-- Published hydraulic lift forces are used directly. For working loads, apply
-- the class margin to the payload only, then add a fixed reference implement.
-- Telehandlers use the 250 kg FS25 Magsi or Albutt pallet fork as a proxy.
-- Mast forklifts have integral forks, already excluded with the chassis.
-- One threshold represents the stroke; reach and load center are not simulated.
local vehicles = ADS_VehicleCatalog.vehicles
local margin = ADS_Config.HYDRAULICS.SIMULATION.LOADER_LIFT_MARGIN

-- JCB 541-70 AGRI PRO: retained 140 l/min and 4100 kg; the cited 541-70 family brochure gives 260 bar, close to the
-- retained 250 bar model relief.
vehicles["basegame:data/vehicles/jcb/series547/series547.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 250,
            boomLiftCapacityKg = 4100 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "JCB 541-70 maximum lift 4100 kg: https://www.jcb.com/en-GB/explore/knowledge/faqs/telehandlers/how-much-can-a-telehandler-lift/",
        "JCB agricultural Loadall brochure, 541-70: variable pump 140 l/min, 260 bar: https://www.bellequipment.com/forestryag/en-ZA/Media/Default/Products/JCB_Agriculture/AG_Telehandler/541-70-Agri-Loadalls-Brochure.pdf",
        "Review estimate: 250 bar retained (difference from brochure below 10%); separateSteeringPump and sharedTransmissionCircuit",
        "JCB Agri Loadall brochure: 145 hp EcoMAX with SCR and hydrostatic power steering. FS25 models brake air storage but has no supply coupling: https://jcbcea.com.au/wp-content/uploads/2017/04/Agri-Telehandlers-Telescopic-Handlers.pdf",
    }
}

-- Kramer: FS XML path is KT557 but its store name is KT577. The model decal reads KT557. Flow
-- 187 l/min, 260 bar and 5500 kg maximum payload.
vehicles["basegame:data/vehicles/kramer/kt557/kt557.xml"] = {
    features = {
        year = 2018,
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 187, reliefPressureBar = 260,
            boomLiftCapacityKg = 5500 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Year: KT557 from 2018, matching the KT557 marking on the base-game decal. https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/kt557-11738693",
        "Cold start: Kramer KT557 TCD 4.1 L4: https://www.aca-group.at/files/download/produkte/kramer/kra-KT557.pdf#page=2",
        "Cold start: Deutz TCD 4.1 L4, intake heating flange W 22-05-01: https://www.scribd.com/document/981126764/DEUTZ-4-1-Workshop-Manual",
        "Kramer KT557 manufacturer technical sheet, 115 kW, LS axial piston, 187 l/min, 260 bar, maximum payload 5500 kg: https://www.cornthwaitegroup.com/app/cornthwaites/files-module/local/documents/kra-KT557-en%20-1-.pdf",
        "Review estimate: KT557 specifications follow kt557Decal_diffuse.dds despite the KT577 store name. Both circuit flags remain estimates",
        "Kramer KT557 technical data: 115 kW Deutz and powered steering. The FS25 KT577 uses SCR and has a red trailer supply coupling: https://www.kramer-online.com/uk/products/telehandlers/telehandlers-for-agriculture/kt557/technical-data/tab",
    }
}

-- Manitou MLT 841-145 PS+: variable-displacement pump 200 l/min, capacity 4100 kg. Retain 260 bar model relief, close
-- to the published 270 bar.
vehicles["basegame:data/vehicles/manitou/mlt841/mlt841.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 200, reliefPressureBar = 260,
            boomLiftCapacityKg = 4100 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Manitou MLT 841-145 PS+ Yanmar 4TN107FHT: https://www.manitou.com/fr-BE/nos-machines/chariots-telescopiques/mlt-841-145-ps-plus",
        "Cold start: Yanmar 4TN107 workshop manual, cylinder head glow plugs: https://paulforrer.scanner.popscan.ch/downloads/5926/55398/TN-Serie_%284TN107%29_ServiceManual_EN.pdf#page=165",
        "Manitou MLT 841-145 PS+: variable pump, 200 l/min at 270 bar: https://www.manitou.com/fr-BE/nos-machines/chariots-telescopiques/mlt-841-145-ps-plus",
        "Review estimate: retained 260 bar model relief (difference below 10%); separateSteeringPump and sharedTransmissionCircuit",
        "Manitou MLT 841-145 PS+: Stage V Yanmar with powered steering. Pneumatic trailer brakes are optional; FS25 does not model the air supply coupling: https://www.manitou.com/sites/default/files/2023-12/brochure_document_agriculture-telehandler_mlt_newagxl_700724_b_manitou_en_us.pdf",
    }
}

-- Merlo MF44.9CS-170 CVTronic: LS/flow-sharing 150 l/min at 210 bar, rear linkage 7000 kg. maximum
-- boom payload 4400 kg.
vehicles["basegame:data/vehicles/merlo/multifarmer449/multifarmer449.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210,
            boomLiftCapacityKg = 4400 * margin.PAYLOAD + 250,
            rearLiftCapacityKg = 7000,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Merlo MF44.9: 150 l/min, 210 bar: https://www.merlo.de/teleskoplader/multifarmer/mf-44-9/",
        "Merlo specification, rear linkage 7000 kg: https://storage.googleapis.com/merlo-storage/38af6c2f-6fdd-479f-a37b-a99a115cc5af",
        "Merlo MF44.9 maximum payload 4400 kg: https://www.merlo.com/ltu/en/p/telehandlers/telescopic-tractors/mf44-9/",
        "Review estimate: circuit flags",
        "Merlo MF44.9CS-170 CVTronic: Stage V FPT NEF with SCR and selectable steering modes; FS25 models no air supply coupling: https://www.merlo.de/teleskoplader/multifarmer/mf-44-9/",
    }
}

-- Schaeffer 9660 T-2: base 177 hp model has LS 196 l/min (230 on 204 hp version), 220 bar, hydraulic lifting force 5300
-- kg; usable payload depends on geometry.
vehicles["basegame:data/vehicles/schaeffer/loader9660T/loader9660T.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 196, reliefPressureBar = 220, boomLiftCapacityKg = 5300,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Schaeffer 9660 T-2: 196/230 l/min by engine, 220 bar, lift 5300 kg: https://www.schaeffer.de/produkte/21/teleradlader-9660-t-2/",
        "Review estimate: steering priority from work supply; shared hydraulic reservoir for work and hydrostatic travel",
        "Schaeffer 9660 T-2 data: Stage V DEUTZ diesels and hydraulic articulation steering. FS25 models the red trailer air supply for both engine options: https://www.schaeffer.de/en/products/21/telescopic-wheel-loader-9660-t-2",
    }
}

-- Sennebogen 340 G: load-sensing axial piston work pump 170 l/min, 300 bar; auxiliary outlet 100 l/min is not the main
-- pump capacity.
vehicles["basegame:data/vehicles/sennebogen/g340/g340.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 300,
            boomLiftCapacityKg = 4000 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Cummins F3.8 Stage V CM2350 operator manual, section 1-6, intake air heater: https://de.scribd.com/document/649061569/Cummins-F3-8-CM2350-F128C-BAWA-5487235-de-2020-02-pdf",
        "Sennebogen 340 G brochure, work pump 170 l/min, 300 bar, maximum load 4000 kg: https://www.sennebogen.com/fileadmin/8_Downloads/8_2_Teleskoplader/340_G/340_G_EN.pdf",
        "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source",
        "FS25 340 G has a diesel engine with SCR, powered all-wheel steering and a red trailer air supply coupling",
    }
}

-- Fendt Cargo T740 inherits Sennebogen 340 G in the game XML; use the same work-pump data.
vehicles["basegame:data/vehicles/fendt/cargoT740/cargoT740.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 300,
            boomLiftCapacityKg = 4000 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Cummins F3.8 Stage V CM2350 operator manual, section 1-6, intake air heater: https://de.scribd.com/document/649061569/Cummins-F3-8-CM2350-F128C-BAWA-5487235-de-2020-02-pdf",
        "Sennebogen 340 G brochure, work pump 170 l/min, 300 bar, maximum load 4000 kg: https://www.sennebogen.com/fileadmin/8_Downloads/8_2_Teleskoplader/340_G/340_G_EN.pdf",
        "FS25 parentFile: data/vehicles/fendt/cargoT740/cargoT740.xml -> data/vehicles/sennebogen/g340/g340.xml",
        "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source",
        "FS25 Cargo T740 inherits the 340 G diesel with SCR, powered steering and red trailer air supply coupling",
    }
}

-- Manitou M50-4, 75 hp torque-converter version: retain estimated main-pump 80 l/min and 210 bar. The maker's 14 US gpm
-- attachment outlet is not total lift/steering pump flow.
vehicles["basegame:data/vehicles/manitou/m504/m504.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 210,
            boomLiftCapacityKg = 5000 * margin.PAYLOAD,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Perkins 854F-E34T operator manual SEBU8726, one glow plug per cylinder: https://manualzz.com/doc/8520264/perkins-854e-e34ta--854f-e34t-industrial-engine-operation...",
        "Manitou M50-4, 75 hp, 5000 kg; attachment outlet 14 US gpm at 3336 psi (about 53 l/min, 230 bar): https://www.manitou.com/en-US/our-machines/mast-forklifts/m-50-4-1",
        "Review estimate: total work pump 80 l/min and model relief 210 bar; source gives only auxiliary outlet, both circuit flags unverified",
        "Manitou Stage IIIB operator manual lists the hydraulic steering circuit and Perkins 854F-E34T; no service-air outlet documented: https://www.scribd.com/document/490470786/M26-30-40-50-2-4-H-647122EN",
        "Perkins 854F-E34T Stage IIIB specification lists the ECM and common-rail fuel system: https://emc.perkins.com/pubdirect.ashx?media_string_id=SS-10368282-1000000643-",
    }
}

-- JCB 435S: 2.4 m3 quickhitch shovel (1136 kg) and 4571 kg payload.
vehicles["basegame:data/vehicles/jcb/wheelLoader435S/wheelLoader435S.xml"] = {
    features = {
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 264, reliefPressureBar = 220,
            boomLiftCapacityKg = 4571 * margin.WHEEL_LOADER + 1136,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "JCB 435S Stage V brochure matching the 252 hp game model, twin variable pumps 264 l/min: https://jcbcea.com.au/wp-content/uploads/2024/04/435S-Stage-5-27.7.22.pdf",
        "Review estimate: steering draws priority from the aggregated twin-pump supply; 220 bar relief and separate transmission oil",
        "JCB 435S Stage V specification: Cummins B6.7 diesel and hydraulic steering; no service-air outlet documented: https://jcbcea.com.au/wp-content/uploads/2024/04/435S-Stage-5-27.7.22.pdf",
    }
}

-- Volvo L120H: 50% of 11950 kg full-turn tipping load with a 3.6 m3
-- quick-coupled bucket, plus FS25 l120HShovel tare. Same tool on the electric.
-- Steering shares pump 2 with priority; the fan/brake pump is excluded.
local l120LiftKg = 5975 * margin.WHEEL_LOADER + 1000
vehicles["basegame:data/vehicles/volvo/l120H/l120H.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 256, reliefPressureBar = 270,
            boomLiftCapacityKg = l120LiftKg,
            ratedRpm = 1900,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    variants = {
        {configurations = {motor = 1}, features = {components = {intakeAirHeater = true}}},
    },
    references = {
        "Cold start: Volvo L120H, induction air preheating on diesel models: https://www.ceylanotomotiv.com/db/katalog/3706_ukatalog_0h_stagev_en_21_20057313_i.pdf#page=21",
        "Volvo L110H/L120H Stage V brochure: pump 1 and pump 2 each 128 l/min at 1900 rpm; pump 2 also supplies steering: https://www.ceylanotomotiv.com/db/katalog/3706_ukatalog_0h_stagev_en_21_20057313_i.pdf",
        "Review approximation: combined work flow 128+128=256 l/min; retained conservative 270 bar relief (pump 1 published 290), transmission oil separate",
        "Volvo H-series options catalog: the WL71010 service-air kit is listed for L150H and larger models; no supply coupling in the FS25 L120H: https://www.swecon.se/siteassets/documents/wlo_utrustningskatalog_h-serien_en_21_2020-03.pdf",
    }
}

-- Volvo L180H: model aggregates work-capable pumps 217+202=419 l/min at 1900 rpm. Steering takes priority from pump 2;
-- fan/brake pump is excluded. Estimate payload at 50% of the 18900 kg full-turn
-- tipping load, plus the FS25 l180HShovel tare.
vehicles["basegame:data/vehicles/volvo/l180H/l180H.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = true},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 419, reliefPressureBar = 290,
            boomLiftCapacityKg = 9450 * margin.WHEEL_LOADER + 1300,
            ratedRpm = 1900,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Volvo L180H, induction air preheating: https://balavto.si/wp-content/uploads/2022/12/Volvo-L180H-Katalog.pdf#page=23",
        "Volvo L150H/L180H/L220H brochure: L180H pump 1 217 l/min at 290 bar, pump 2 202 l/min, both at 1900 rpm; steering has priority: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/343779-volvo-l150h-l220h-product-brochure-final-1.pdf?v=YRQuPw",
        "Review approximation: total 419 l/min at the lower work relief 290 bar; hydraulic and transmission oil separate",
        "Volvo L180H, full-turn tipping load: https://www.volvoce.com/global/en/products-and-services/past-products/wheel-loaders/volvo-h-series/l180h/",
        "Volvo H-series options catalog: the L180H WL71010 cleaner kit provides a charged air reservoir, G 1/4 quick coupling and hose. ADS represents the equipped trim: https://www.swecon.se/siteassets/documents/wlo_utrustningskatalog_h-serien_en_21_2020-03.pdf",
        "Volvo Stage V L180H High-Lift brochure also lists the cleaner kit with blow gun: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/brochure_l180h_hl_stagev_en_21_20057315_c.pdf?v=JLViPw",
    }
}

-- Volvo L120H Electric Conversion: separate shop profile using the electric motor in the parent game XML.
vehicles["basegame:data/vehicles/volvo/l120H/l120HElectric.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {powerSteering = true, autoThrottle = "proportional", boomLiftCapacityKg = l120LiftKg},
    },
    references = {
        "Volvo L120H Electric Conversion product guide: electric traction and hydrostatic articulation steering; no service-air outlet documented: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/l120h-electric-conversion/product_guide_l120h_electric_conversion_stagev_en_21_20062279_a.pdf?v=fkNqPw",
    }
}

-- Kubota SVL97-2: 35% ROC with a 2032 mm HD bucket. Approximate
-- that attachment at 350 kg. Retain the existing work-pump model.
vehicles["basegame:data/vehicles/kubota/svl972/svl972.xml"] = {
    features = {
        components = {glowPlugSet = false, intakeAirHeater = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 230,
            boomLiftCapacityKg = 1451 * margin.SKID_STEER + 350,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Kubota SVL97-2 workshop manual RY911-29121, intake air heater, item 19: https://www.scribd.com/document/831361867/Kubota-Skid-RY911-29121",
        "Kubota SVL97-2 brochure: standard/high flow 87.6/152 l/min, 3553 psi (245 bar), ROC at 35% tipping load 1451 kg: https://www.kubotausa.com/docs/default-source/brochure-sheets/8969d-01-us_svl97-2.pdf?sfvrsn=8cf65457_3",
        "Kubota operator manual, 1451 kg ROC with 2032 mm HD bucket: https://media.kubota.io/uploads/SVL97-2-Track-Loader-Operators-Manual.pdf#page=33",
        "Review estimate: 350 kg reference bucket, standard auxiliary flow as effective work-pump capacity and both circuit flags",
        "Kubota SVL97-2 operator manual identifies the engine ECU; no service-air outlet documented: https://www.manualslib.com/manual/3040633/Kubota-Svl97-2.html",
        "Kubota describes hydraulic pilot controls and hydraulic travel; ADS represents powered differential track steering as powerSteering: https://kubota.ca/products/SVL972",
    }
}

-- New Holland L318: standard gear-pump flow 72 l/min, 210 bar; optional high flow 109 l/min is not the base
-- specification. ROC is payload with the 72 inch extended low-profile bucket.
vehicles["basegame:data/vehicles/newHolland/l318/l318.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 72, reliefPressureBar = 210,
            boomLiftCapacityKg = 818 * margin.SKID_STEER + 230,
            separateSteeringPump = false, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: New Holland L318 glow plug SBA185366190: https://www.newhollandrochester.com/shop/sba185366190/",
        "New Holland 300 Series manufacturer brochure, L318 gear pump 72 l/min, 210 bar (225 bar lift circuit): https://construction.newholland.com/lar/en/Gallery/Documents/Skid%20Steer%20Loaders/ING%20-%20Folheto%20SSL%20300%20-%20Atualizar.PDF",
        "818 kg ROC. Estimated 230 kg tool from the 228.96 kg package weight of CNH 86590381: https://www.mycnhstore.com/gb/en/newhollandag/cn/bucket/p/86590381",
        "Review estimate: shared work/travel hydraulic reservoir; skid steering uses the travel circuit",
        "New Holland parts listing cross-references engine ECU SBA185186181 to the L318: https://www.newhollandrochester.com/shop/sba185186181/",
        "FS25 uses brake compressor sounds, with no service-air outlet identified",
    }
}

-- Jungheinrich EFG S50: capacity 4990 kg; lift pump ~50 l/min at 200 bar (Claude estimate from 20 kW lift motor).
vehicles["basegame:data/vehicles/jungheinrich/efgS50S/efgS50S.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 200,
            boomLiftCapacityKg = 4990 * margin.PAYLOAD,
            separateSteeringPump = true, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "AllMachines: Jungheinrich EFG S50",
        "Claude estimate: pump flow, pressure",
        "Claude estimate: separateSteeringPump, sharedTransmissionCircuit",
        "Jungheinrich EFG 535k-S50 operator manual: electric traction and standard hydraulic rear steering, with electric steering optional; no service-air outlet documented: https://manualzz.com/doc/64128377/jungheinrich-efg-550-operating-manual",
    }
}

-- Kubota R640 cab: bucket ROC with the FS25 Albutt shovel (320 kg).
-- The 1205 kg fork rating refers to a different tool and load center.
vehicles["basegame:data/vehicles/kubota/r640/r640.xml"] = {
    features = {
        components = {glowPlugSet = true},
        engine = {electronicControl = true},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 67, reliefPressureBar = 205,
            boomLiftCapacityKg = 1545 * margin.WHEEL_LOADER + 320,
            separateSteeringPump = true, sharedTransmissionCircuit = true,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Cold start: Kubota R640 parts group 540000, injector and glow plug, item 210: https://store.germanbliss.com/kubota-9337451-engine-540000-injector-and-glow-plug-r640-parts",
        "Kubota R640 cab, 1545 kg bucket operating capacity: https://www.kubotausa.com/docs/default-source/brochure-sheets/r540_r640_brochure.pdf#page=6",
        "Kubota R540/R640 specification: R640 auxiliary 67.2 l/min, 20.5 MPa; fork operating load 1160/1205 kg by canopy/cab: https://www.kubotausa.com/docs/default-source/spec-sheets/r540-r640-spec-sheet.pdf?sfvrsn=c05d1bf6_2",
        "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source",
        "Kubota R540/R640 operator manual identifies the engine ECU; FS25 models the hydraulic articulation cylinder. No service-air outlet documented: https://www.manualslib.com/manual/4640859/Kubota-R640.html",
    }
}

-- Merlo eWorker EW25.5-90: LS/flow-sharing work circuit, 210 bar, maximum payload 2500 kg. Retain 45 l/min model flow
-- near the published 42 l/min.
vehicles["basegame:data/vehicles/merlo/ew25/ew25.xml"] = {
    features = {
        year = 2021,
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "loadSensing", pumpFlowLpm = 45, reliefPressureBar = 210,
            boomLiftCapacityKg = 2500 * margin.PAYLOAD + 250,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Year: Merlo eWorker series launch in October 2021. https://www.youtube.com/watch?v=CY4_9_EkTe0",
        "Merlo eWorker manufacturer sheet: LS+FS, 42 l/min at 210 bar, maximum payload 2500 kg (1500 kg at full height): https://www.filtermech.com/userfiles/files/datasheet-2358.pdf",
        "Review estimate: retained 45 l/min (difference below 10%), steering shares work supply; electric traction has no shared hydraulic transmission reservoir",
        "Merlo eWorker EW25.5-90: electric traction and steerable rear axle; hydraulic assist inferred from the work hydraulic circuit and modeled rear steering linkage. No service-air outlet documented: https://www.merlo.de/teleskoplader/eworker/",
    }
}

-- Schaeffer 23e: gear work pump 42 l/min, 180 bar, hydraulic lift 1700 kg. This is hydraulic lifting force, not the
-- safe articulated fork payload (528 kg on level ground).
vehicles["basegame:data/vehicles/schaeffer/loader23E/loader23E.xml"] = {
    features = {
        components = {glowPlugSet = false},
        engine = {electronicControl = false},
        equipment = {hasAirCompressor = false},
        hydraulics = {
            powerSteering = true,
            pumpType = "gear", pumpFlowLpm = 42, reliefPressureBar = 180, boomLiftCapacityKg = 1700,
            separateSteeringPump = false, sharedTransmissionCircuit = false,
            autoThrottle = "proportional"
        }
    },
    references = {
        "Schaeffer 23e datasheet: separate 21 kW electric drive and 9.7 kW work motor; 42 l/min, 180 bar, lifting capacity 1700 kg: https://www.schaeffer.de/wp-content/uploads/23e_2402_EN.pdf",
        "Review estimate: steering shares the work pump; electric mechanical traction does not share a hydraulic oil circuit",
        "Schaeffer 23e standard equipment: electric drive and fully hydraulic articulated steering; no service-air outlet documented: https://www.schaeffer.de/en/products/8/electric-loader-23e",
    }
}

-- ==========================================================
--                     MODHUB MODEL YEARS
-- ==========================================================

vehicles["FS25_Fortschritt_ST961:ST961.xml"] = {
    features = {year = 1961},
    references = {
        "ModHub 372553: https://www.farming-simulator.com/mod.php?mod_id=372553&title=fs2025",
        "Year: An ST 961 owner reports a 1961 build with RS 09 running gear. Exact introduction year is unconfirmed. https://fortschritt-landma.forumieren.de/t431-stapler-ddr-st-961"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/efgS50S.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Camera pack matches the FS25 EFG S50 S, dated 2015 in Vehicle Years data/base_data_vehicles_jungheinrich_efgS50S_efgS50S.xml. Jungheinrich's earlier S-Line premiere dates to 2013. https://www.jungheinrich.com/newsroom/pressemitteilungen/neue-5-tonnen-stapler-von-jungheinrich-4682"
    }
}

vehicles["FS25_FimaksLTSeriePack:LT60.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 340225: https://www.farming-simulator.com/mod.php?mod_id=340225&title=fs2025",
        "Year: Fimaks 2018 catalog documents both LT50 and LT60. Their exact introduction years are unconfirmed. https://fimaks.com/wp-content/uploads/2018/04/ENG-K.pdf#page=61"
    }
}

vehicles["FS25_ITS_MerloEworker_Pro:ew25.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 384336: https://www.farming-simulator.com/mod.php?mod_id=384336&title=fs2025",
        "Year: Merlo launched the eWorker on 6 October 2021. https://www.youtube.com/watch?v=CY4_9_EkTe0 The launch included the 25.5-90. https://www.farmcontractormagazine.com/farm-machinery/telehandlers/all-electric-telehandler-launched-by-merlo.html"
    }
}

vehicles["FS25_KL30_8T:t308.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 347084: https://www.farming-simulator.com/mod.php?mod_id=347084&title=fs2025",
        "Year: Schweizer Landtechnik covered the KL30.8T introduction in November 2014. https://www.e-periodica.ch/cntmng?pid=sln-003%3A2014%3A76%3A%3A919#page=3"
    }
}

vehicles["FS25_KRAMER_KL30:t308.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 374034: https://www.farming-simulator.com/mod.php?mod_id=374034&title=fs2025",
        "Year: Schweizer Landtechnik covered the KL30.8T introduction in November 2014. https://www.e-periodica.ch/cntmng?pid=sln-003%3A2014%3A76%3A%3A919#page=3"
    }
}

vehicles["FS25_Kramer_T308:xml/t308.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 350160: https://www.farming-simulator.com/mod.php?mod_id=350160&title=fs2025",
        "Year: Schweizer Landtechnik covered the KL30.8T introduction in November 2014. https://www.e-periodica.ch/cntmng?pid=sln-003%3A2014%3A76%3A%3A919#page=3"
    }
}

vehicles["FS25_Lizard_ZL501:vehicles/zl501/ZL501.xml"] = {
    features = {year = 1981},
    references = {
        "ModHub 358370: https://www.farming-simulator.com/mod.php?mod_id=358370&title=fs2025",
        "Year: ModHub gives 1981–1988 for this Lizard-branded counterpart of the Zettelmeyer ZL501."
    }
}

vehicles["FS25_LoaderCamera_pack:xml/r640.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: R640 matches Vehicle Years data/base_data_vehicles_kubota_r640_r640.xml. Kubota launched this model in March 2021. https://www.agriculture.com/machinery/construction-equipment/kubota-updates-r540-and-r640-wheel-loaders"
    }
}

vehicles["FS25_schaeffer2033:loader2630/loader2630.xml"] = {
    features = {year = 2002},
    references = {
        "ModHub 373788: https://www.farming-simulator.com/mod.php?mod_id=373788&title=fs2025",
        "Year: A serial-numbered Schäffer 2033 is documented as a 2002 build. Exact introduction year is unconfirmed. https://retrade.eu/auction/57916"
    }
}

vehicles["FS25_Schaeffer222:xml/loader222.xml"] = {
    features = {year = 1995},
    references = {
        "ModHub 371080: https://www.farming-simulator.com/mod.php?mod_id=371080&title=fs2025",
        "Year: Ravenol lists the Schäffer 222 with Kubota D1005 and Deutz engines from 1995. https://www.ravenol-shop.de/oelfinder/bau-bergbau-und-materialumschlagsmaschinen/schaeffer/radlader"
    }
}

vehicles["FS25_Schaeffer_Tools:xml/loader23E.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 359436: https://www.farming-simulator.com/mod.php?mod_id=359436&title=fs2025",
        "Year: Schäffer introduced the 23e in November 2017. https://www.schaeffer.de/schaeffer-23e-weltweit-erster-hoflader-mit-lithium-ionen-akku/"
    }
}

vehicles["FS25_Weidemann1140:loader1140/loader1140.xml"] = {
    features = {year = 2014},
    variants = {
        {configurations = {motor = 2}, features = {year = 2018}},
        {configurations = {motor = 3}, features = {year = 2012}},
        {configurations = {motor = 4}, features = {year = 2012}}
    },
    references = {
        "ModHub 348642: https://www.farming-simulator.com/mod.php?mod_id=348642&title=fs2025",
        "Year: The first configuration is Schäffer 2034, introduced in 2014. https://www.maszynydlafarmera.pl/schaffer-2034-nowo-w-klasie-adowarek-2t/ The 2630 was unveiled in 2018. https://www.schaeffer.de/en/new-compact-loader-2630-efficiency-agility-and-driving-comfort-as-standard/ The Weidemann 1140 generation dates to 2012. Both power options retain its model year. https://specs.lectura.de/de/type/landmaschinen/hoflader-weidemann/1140-1159975"
    }
}

vehicles["FS25_Zettelmeyer_ZL501:vehicles/zl501/ZL501.xml"] = {
    features = {year = 1981},
    references = {
        "ModHub 358368: https://www.farming-simulator.com/mod.php?mod_id=358368&title=fs2025",
        "Year: ModHub identifies the represented ZL501 production run as 1981–1988."
    }
}

vehicles["FS25_LiebherrSC350T:liebherrSC350T.xml"] = {
    features = {year = 2012},
    references = {
        "ModHub 371274: https://www.farming-simulator.com/mod.php?mod_id=371274&title=fs2025",
        "Year: Liebherr delivered SC350T straddle carriers to Liverpool in 2012. https://vertikal.net/en/news/story/14985/liebherr-straddle-carriers-for-liverpool"
    }
}

vehicles["FS25_jcb260:jcb260.xml"] = {
    features = {year = 2010},
    references = {
        "ModHub 352264: https://www.farming-simulator.com/mod.php?mod_id=352264&title=fs2025",
        "Year: JCB launched the wheeled 260 in November 2010. The pack's wheel configuration and store name identify the 260. https://www.constructionequipment.com/earthmoving/skid-steer-loaders/product/10717602/jcb-americas-jcb-next-generation-skid-steer-compact-track-loaders"
    }
}

vehicles["FS25_L218:l218.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 360591: https://www.farming-simulator.com/mod.php?mod_id=360591&title=fs2025",
        "Year: The L218 debuted with New Holland's new 200 Series in 2011. https://www.supplypost.com/news/2011/3"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/svl972.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: SVL97-2 matches Vehicle Years data/base_data_vehicles_kubota_svl972_svl972.xml. Kubota launched this model in February 2021. https://www.rermag.com/earthmoving/article/21154719/kubota-tractor-corp-kubota-introduces-new-compact-track-loader-svl97-2"
    }
}

vehicles["FS25_CLAAS_Scorpion_7055:scorpion7055/scorpion7055.xml"] = {
    features = {year = 2013},
    references = {
        "ModHub 360433: https://www.farming-simulator.com/mod.php?mod_id=360433&title=fs2025",
        "Year: The 156 hp CLAAS Scorpion 7055 became available in October 2013. https://www.landtechnikmagazin.de/hof-stalltechnik/mehr-leistung-den-claas-scorpion-teleskopladern-4205"
    }
}

vehicles["FS25_JCB_536_95:jcb536.xml"] = {
    features = {year = 2019},
    variants = {
        {configurations = {motor = 2}, features = {year = 2021}},
        {configurations = {motor = 3}, features = {year = 2021}}
    },
    references = {
        "ModHub 374125: https://www.farming-simulator.com/mod.php?mod_id=374125&title=fs2025",
        "Year: JCB launched the 536-95 Series III in 2019. LECTURA dates the later AGRI Xtra and AGRI Pro options from 2021. https://www.scot-jcb.com/news-and-events/2019/november/first-time-agriscot-outing-for-latest-jcb-loadall-telehandlers/ https://www.lectura-specs.com/en/model/agricultural-machinery/yard-loader-jcb/536-95-agri-xtra-11768537 https://www.lectura-specs.com/en/model/agricultural-machinery/yard-loader-jcb/536-95-agri-pro-11768538"
    }
}

vehicles["FS25_Kramer_5507_KT557:xml/5507.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 356544: https://www.farming-simulator.com/mod.php?mod_id=356544&title=fs2025",
        "Year: LECTURA starts production of the 115 kW Kramer 5507 in 2015, following its 2014 introduction. https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/5507-1164814 https://www.agg-net.com/news/kramer-launch-three-new-telehandlers"
    }
}

vehicles["FS25_Kramer_5507_KT557:xml/kt557.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 356544: https://www.farming-simulator.com/mod.php?mod_id=356544&title=fs2025",
        "Year: LECTURA dates the Kramer KT557 to the 2018 model year. https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/kt557-11738693"
    }
}

vehicles["FS25_Kramer_KT577:xml/kt457.xml"] = {
    features = {year = 2020},
    references = {
        "ModHub 375499: https://www.farming-simulator.com/mod.php?mod_id=375499&title=fs2025",
        "Year: The 136 hp KT457 and its 4507 construction counterpart appeared in the 2020 Stage V lineup. https://www.topagrar.com/technik/news/kramer-teleskoplader-stellt-neue-modellpalette-mit-abgasstufe-v-vor-12067321.html https://www.kramer-online.com/world/discover-kramer/news/news-detail/new-telehandlers-for-the-construction-industry-with-new-features"
    }
}

vehicles["FS25_Kramer_KT577:xml/kt557.xml"] = {
    features = {year = 2018},
    variants = {
        {configurations = {motor = 3}, features = {year = 2015}}
    },
    references = {
        "ModHub 375499: https://www.farming-simulator.com/mod.php?mod_id=375499&title=fs2025",
        "Year: LECTURA dates the agricultural KT557 from 2018 and the 115 kW construction 5507 from 2015. https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/kt557-11738693 https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/5507-1164814"
    }
}

vehicles["FS25_Kramer_KT_557:kt557/kt557.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 359145: https://www.farming-simulator.com/mod.php?mod_id=359145&title=fs2025",
        "Year: LECTURA dates the Kramer KT557 to the 2018 model year. https://www.lectura-specs.com/en/model/forklifts/telehandlers-kramer/kt557-11738693"
    }
}

vehicles["FS25_liebherr_T3310:t3310.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 371699: https://www.farming-simulator.com/mod.php?mod_id=371699&title=fs2025",
        "Year: Liebherr unveiled the T 33-10 in 2017 and LECTURA dates the model from that year. The mod uses a powertrain labeled Scorpion 1033. https://www.liebherr.com/shared/media/corporate/news/news-2017/10/24/liebherr-press-information-new-telescopic-handler-series-20171024.pdf#page=4 https://specs.lectura.de/de/type/gabelstapler/teleskopen-starr-liebherr/t-33-10-11688651"
    }
}

vehicles["FS25_liebherrTL436:liebherrTL432_7.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 373077: https://www.farming-simulator.com/mod.php?mod_id=373077&title=fs2025",
        "Year: Liebherr unveiled the TL 436-7 in October 2014, including a 122 hp engine option. https://www.liebherr.com/shared/media/corporate/news/news-2014/10/28/liebherr-pressefahrt-text/liebherr-press-information-telescopic-handler-7m-20141022.pdf#page=1"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/cargoT740.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the base-game Fendt Cargo T740 in Vehicle Years (data/base_data_vehicles_fendt_cargoT740_cargoT740.xml). Fendt introduced the T740 in 2022. https://www.fendt.com/int/fendt-cargo-t740-lift-it-up"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/g340.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the base-game Sennebogen 340 G in Vehicle Years (data/base_data_vehicles_sennebogen_g340_g340.xml). Sennebogen presented the 340 G in 2022. https://www.sennebogen.com/news/news-presse/die-naechste-generation-4-t-teleskoplader-sennebogen-340-g-einzigartig-in-seiner-klasse"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/loader9660T.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the base-game Schaeffer 9660 T-2 in Vehicle Years (data/base_data_vehicles_schaeffer_loader9660T_loader9660T.xml). LECTURA dates the 9660 T-2 from 2021. https://www.lectura-specs.com/en/model/construction-machinery/wheel-loaders-schaffer/9660-t-2-11760794"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/mlt841.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the base-game Manitou MLT 841-145 PS+ in Vehicle Years (data/base_data_vehicles_manitou_mlt841_mlt841.xml). Manitou listed this replacement for the MLT 840 in February 2021. https://www.myvendorlink.com/external/vfile?d=vrf&ft=o&i=5202&s=123166&sv=0&v=65713#page=1"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/multifarmer449.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the base-game Merlo MF 44.9 CS-170 CVTronic in Vehicle Years (data/base_data_vehicles_merlo_multifarmer449_multifarmer449.xml). The 170 hp Stage V flagship appears in the 2022 Service Dealer report. https://www.servicedealer.co.uk/images/2022/SD_Jan-Feb-2022.pdf#page=20"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/scorpion1033.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Matches the GIANTS CLAAS SCORPION 1033 covered by Vehicle Years (data/FS25_claasScorpion1033_scorpion1033.xml), with the same 142 hp and 40 km/h. https://www.farming-simulator.com/mod.php?mod_id=316535"
    }
}

vehicles["FS25_Manitou_mlt840:mlt840.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 360751: https://www.farming-simulator.com/mod.php?mod_id=360751&title=fs2025",
        "Year: LECTURA dates the 145 PS Stage IV John Deere variants of the Manitou MLT 840 from 2017. https://valuation.lectura.de/en/category-list/category/971512/type/11680513/page/775"
    }
}

vehicles["FS25_Manitou_MLT_737:MLT635.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 365957: https://www.farming-simulator.com/mod.php?mod_id=365957&title=fs2025",
        "Year: Manitou introduced the NewAg MLT 635-130 PS+ in 2016. https://www.agropolska.pl/technika-rolnicza/manitou-wprowadza-pierwsze-ladowarki-teleskopowe-grupy-newag/"
    }
}

vehicles["FS25_Manitou_MLT_737:MLT737.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 365957: https://www.farming-simulator.com/mod.php?mod_id=365957&title=fs2025",
        "Year: Manitou introduced the NewAg MLT 737-130 PS+ in 2016. https://www.agropolska.pl/technika-rolnicza/manitou-wprowadza-pierwsze-ladowarki-teleskopowe-grupy-newag/"
    }
}

vehicles["FS25_MF9407S:MF9407S.xml"] = {
    features = {year = 2011},
    references = {
        "ModHub 346560: https://www.farming-simulator.com/mod.php?mod_id=346560&title=fs2025",
        "Year: Massey Ferguson presented its new 9407 S to the public at SIMA in 2011. https://www.landtechnikmagazin.de/hof-stalltechnik/mf-9000-teleskopladerserie-massey-ferguson-2560"
    }
}

vehicles["FS25_Schaeffer9660T2Vl:xml/loader9660T.xml"] = {
    features = {year = 2021},
    references = {
        "ModHub 375546: https://www.farming-simulator.com/mod.php?mod_id=375546&title=fs2025",
        "Year: LECTURA dates the Schaeffer 9660 T-2 from 2021. The manufacturer's 177 and 204 hp versions share the same model designation. https://www.lectura-specs.com/en/model/construction-machinery/wheel-loaders-schaffer/9660-t-2-11760794 https://www.schaeffer.de/produkte/21/teleradlader-9660-t-2"
    }
}

vehicles["FS25_XI_merloMultifarmer449:multifarmer449.xml"] = {
    features = {year = 2022},
    references = {
        "ModHub 366676: https://www.farming-simulator.com/mod.php?mod_id=366676&title=fs2025",
        "Year: The mod represents the 170 hp Stage V Merlo MF 44.9 CS-170 CVTronic documented in the 2022 Service Dealer report. https://www.servicedealer.co.uk/images/2022/SD_Jan-Feb-2022.pdf#page=20"
    }
}

vehicles["FS25_JCB435s:wheelLoader435S.xml"] = {
    features = {year = 2016},
    variants = {
        {configurations = {motor = 2}, features = {year = 2019}}
    },
    references = {
        "ModHub 352733: https://www.farming-simulator.com/mod.php?mod_id=352733&title=fs2025",
        "Year: JCB introduced the redesigned 435S Stage IV in 2016 and the 252 hp Stage V in 2019. https://www.farmersjournal.ie/machinery/farm-machinery/jcb-s-new-435s-gains-30hp-and-new-axles-848090"
    }
}

vehicles["FS25_JCB_419S:jcb419s.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 348605: https://www.farming-simulator.com/mod.php?mod_id=348605&title=fs2025",
        "Year: the 195 hp JCB 419S Stage V was announced in December 2019, ahead of LAMMA 2020. https://www.farmandplant.ie/blog/ag-equipment-news/2019/12/jcb-announces-lamma-2020-lineup-telehandlers-wheel-loaders-a-record-breaking-tractor-and-more-on-tap"
    }
}

vehicles["FS25_JCB_435S:wheelLoader435S.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 350762: https://www.farming-simulator.com/mod.php?mod_id=350762&title=fs2025",
        "Year: the 252 hp JCB 435S Stage V debuted at Agritechnica 2019. https://www.farmersjournal.ie/machinery/farm-machinery/jcb-s-new-435s-gains-30hp-and-new-axles-848090"
    }
}

vehicles["FS25_Liebherr_622A:622Crawler.xml"] = {
    features = {year = 1998},
    references = {
        "ModHub 369792: https://www.farming-simulator.com/mod.php?mod_id=369792&title=fs2025",
        "Year: LECTURA dates the Liebherr LR 622 crawler loader to 1998-2003. https://www.lectura-specs.com/en/model/construction-machinery/crawler-loaders-liebherr/lr-622-987012"
    }
}

vehicles["FS25_LiebherrL580:liebherrL580.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 359589: https://www.farming-simulator.com/mod.php?mod_id=359589&title=fs2025",
        "Year: the 317 hp specification matches the Liebherr L 580 XPower, which reached the market in 2016. https://www.liebherr.com/en-gb/p/241928-4206784 https://www.liebherr.com/en-us/n/liebherr-presents-its-latest-construction-machinery-in-sweden-at-the-2016-svenska-maskinm%C3%A4ssan-exhibition-23822-3782185"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/l120H.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: the camera-equipped copy matches the base-game L120H diesel in Vehicle Years (data/base_data_vehicles_volvo_l120H_l120H.xml). Volvo dealer documents the 276 hp Stage V L120H in 2019. https://www.smt.network/gb/content/uploads/2019/11/The-Voice-Magazine-No37-RS-for-Website.pdf#page=17"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/l120HElectric.xml"] = {
    features = {year = 2023},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Volvo CE introduced the L120H Electric Conversion commercially in 2023. https://www.volvoce.com/global/en/news-and-events/news-and-stories/2023/volvo-ce-expands-mid-size-electric-offering-with-l120h-electric-conversion/"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/l180H.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: Volvo CE dates L180H production from 2014. https://www.volvoce.com/global/en/products-and-services/past-products/wheel-loaders/volvo-h-series/l180h/"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/series547.xml"] = {
    features = {year = 2016},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: JCB unveiled the 541-70 Agri Pro with DualTech VT in 2016. https://www.kite.hu/mezogazdasagi-hirek-aktualitasok/gyors-es-eros-a-legujabb-jcb/90"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/torion1914.xml"] = {
    features = {year = 2017},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: CLAAS introduced the TORION 1914 at Agritechnica in 2017. https://www.mynewsdesk.com/se/swedish-agro/pressreleases/claas-presents-the-new-torion-2267557"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/torion956Sinus.xml"] = {
    features = {year = 2018},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: CLAAS first presented the 106 hp TORION 956 SINUS in July 2018. https://www.sercolandtechnik.ch/files/TORION_SINUS_DE.pdf"
    }
}

vehicles["FS25_LoaderCamera_pack:xml/wheelLoader435S.xml"] = {
    features = {year = 2019},
    references = {
        "ModHub 340444: https://www.farming-simulator.com/mod.php?mod_id=340444&title=fs2025",
        "Year: the 252 hp JCB 435S Stage V debuted at Agritechnica 2019. https://www.farmersjournal.ie/machinery/farm-machinery/jcb-s-new-435s-gains-30hp-and-new-axles-848090"
    }
}

vehicles["FS25_Volvo_Cranes:xml/VolvoCranes.xml"] = {
    features = {year = 2014},
    references = {
        "ModHub 376293: https://www.farming-simulator.com/mod.php?mod_id=376293&title=fs2025",
        "Year: LECTURA dates the corresponding Volvo-engined Konecranes SMV 4531 TC5 to 2014-2019. https://www.lectura-specs.com/en/model/forklifts/reach-stacker-konecranes/smv-4531-tc-5-1160713"
    }
}

vehicles["FS25_volvoL90:vehicles/volvo/l90/l90.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 369672: https://www.farming-simulator.com/mod.php?mod_id=369672&title=fs2025",
        "Year: Volvo launched the 184 hp L90H in 2015. https://www.equipmentworld.com/construction-equipment/article/14962796/volvo-ce-launches-l60h-l70h-and-l90h-wheel-loaders-with-better-fuel-economy-photos-video"
    }
}

vehicles["FS25_volvoL90:vehicles/volvo/l90Electric/l90Electric.xml"] = {
    features = {year = 2024},
    references = {
        "ModHub 369672: https://www.farming-simulator.com/mod.php?mod_id=369672&title=fs2025",
        "Year: Volvo CE revealed the L90 Electric in 2024 and scheduled its limited introduction from late 2024. https://www.volvoce.com/global/en/news-and-events/news-and-stories/2024/volvo-ce-unveils-ambitious-new-product-line-up-at-volvo-days-2024/"
    }
}

vehicles["FS25_volvoL90Hagriculture:vehicles/volvo/l90/l90.xml"] = {
    features = {year = 2015},
    references = {
        "ModHub 373550: https://www.farming-simulator.com/mod.php?mod_id=373550&title=fs2025",
        "Year: the Agri package uses the Volvo L90H chassis. The 184 hp L90H launched in 2015. https://www.equipmentworld.com/construction-equipment/article/14962796/volvo-ce-launches-l60h-l70h-and-l90h-wheel-loaders-with-better-fuel-economy-photos-video"
    }
}

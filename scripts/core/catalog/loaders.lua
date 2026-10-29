-- ==========================================================
--                 CATALOG: LOADERS (loaders)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Telehandlers, wheel loaders, skid steers, forklifts and front loaders with their own boom.
-- boomLiftCapacityKg is the payload at the main boom; entries marked "Claude estimate" are not manufacturer data.
local vehicles = ADS_VehicleCatalog.vehicles

-- JCB 541-70 AGRI PRO: retained 140 l/min and 4100 kg; the cited 541-70 family brochure gives 260 bar, close to the
-- retained 250 bar model relief.
vehicles["basegame:data/vehicles/jcb/series547/series547.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 250, boomLiftCapacityKg = 4100,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"JCB agricultural Loadall brochure, 541-70: variable pump 140 l/min, 260 bar: https://www.bellequipment.com/forestryag/en-ZA/Media/Default/Products/JCB_Agriculture/AG_Telehandler/541-70-Agri-Loadalls-Brochure.pdf", "Review estimate: 250 bar retained (difference from brochure below 10%); separateSteeringPump and sharedTransmissionCircuit"}
}

-- Kramer: FS XML path is KT557 but its store name is KT577. Use the 156 hp KT557 brochure as an explicit analog; flow
-- 187 l/min, 260 bar. Retain conservative 5000 kg payload.
vehicles["basegame:data/vehicles/kramer/kt557/kt557.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 187, reliefPressureBar = 260, boomLiftCapacityKg = 5000,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Kramer KT557 manufacturer technical sheet, 115 kW, LS axial piston, 187 l/min, 260 bar, maximum payload 5500 kg: https://www.cornthwaitegroup.com/app/cornthwaites/files-module/local/documents/kra-KT557-en%20-1-.pdf", "Review estimate: KT557 hydraulic specification used for the game-labelled KT577; identity unconfirmed, retained 5000 kg payload and both circuit flags"}
}

-- Manitou MLT 841-145 PS+: variable-displacement pump 200 l/min, capacity 4100 kg. Retain 260 bar model relief, close
-- to the published 270 bar.
vehicles["basegame:data/vehicles/manitou/mlt841/mlt841.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 200, reliefPressureBar = 260, boomLiftCapacityKg = 4100,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Manitou MLT 841-145 PS+: variable pump, 200 l/min at 270 bar: https://www.manitou.com/fr-BE/nos-machines/chariots-telescopiques/mlt-841-145-ps-plus", "Review estimate: retained 260 bar model relief (difference below 10%); separateSteeringPump and sharedTransmissionCircuit"}
}

-- Merlo MF44.9CS-170 CVTronic: LS/flow-sharing 150 l/min at 210 bar, rear linkage 7000 kg. Retain conservative 4000 kg
-- boom payload (published maximum 4400 kg).
vehicles["basegame:data/vehicles/merlo/multifarmer449/multifarmer449.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 150, reliefPressureBar = 210, boomLiftCapacityKg = 4000,
            rearLiftCapacityKg = 7000,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Merlo MF44.9: 150 l/min, 210 bar: https://www.merlo.de/teleskoplader/multifarmer/mf-44-9/", "Merlo specification, rear linkage 7000 kg: https://storage.googleapis.com/merlo-storage/38af6c2f-6fdd-479f-a37b-a99a115cc5af", "Review estimate: retained 4000 kg boom payload and circuit flags"}
}

-- Schaeffer 9660 T-2: base 177 hp model has LS 196 l/min (230 on 204 hp version), 220 bar, hydraulic lifting force 5300
-- kg; usable payload depends on geometry.
vehicles["basegame:data/vehicles/schaeffer/loader9660T/loader9660T.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 196, reliefPressureBar = 220, boomLiftCapacityKg = 5300,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"Schaeffer 9660 T-2: 196/230 l/min by engine, 220 bar, lift 5300 kg: https://www.schaeffer.de/produkte/21/teleradlader-9660-t-2/", "Review estimate: steering priority from work supply; shared hydraulic reservoir for work and hydrostatic travel"}
}

-- Sennebogen 340 G: load-sensing axial piston work pump 170 l/min, 300 bar; auxiliary outlet 100 l/min is not the main
-- pump capacity.
vehicles["basegame:data/vehicles/sennebogen/g340/g340.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 300, boomLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Sennebogen 340 G brochure, work pump 170 l/min, 300 bar, maximum load 4000 kg: https://www.sennebogen.com/fileadmin/8_Downloads/8_2_Teleskoplader/340_G/340_G_EN.pdf", "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source"}
}

-- Fendt Cargo T740 inherits Sennebogen 340 G in the game XML; use the same work-pump data.
vehicles["basegame:data/vehicles/fendt/cargoT740/cargoT740.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 170, reliefPressureBar = 300, boomLiftCapacityKg = 4000,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Sennebogen 340 G brochure, work pump 170 l/min, 300 bar, maximum load 4000 kg: https://www.sennebogen.com/fileadmin/8_Downloads/8_2_Teleskoplader/340_G/340_G_EN.pdf", "FS25 parentFile: data/vehicles/fendt/cargoT740/cargoT740.xml -> data/vehicles/sennebogen/g340/g340.xml", "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source"}
}

-- Manitou M50-4, 75 hp torque-converter version: retain estimated main-pump 80 l/min and 210 bar. The maker's 14 US gpm
-- attachment outlet is not total lift/steering pump flow.
vehicles["basegame:data/vehicles/manitou/m504/m504.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 210, boomLiftCapacityKg = 5000,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Manitou M50-4, 75 hp, 5000 kg; attachment outlet 14 US gpm at 3336 psi (about 53 l/min, 230 bar): https://www.manitou.com/en-US/our-machines/mast-forklifts/m-50-4-1", "Review estimate: total work pump 80 l/min and model relief 210 bar; source gives only auxiliary outlet, both circuit flags unverified"}
}

-- JCB 435S Stage V (252 hp in FS25): twin variable-displacement pumps total 264 l/min; retained 220 bar relief and 4650
-- kg payload are model estimates.
vehicles["basegame:data/vehicles/jcb/wheelLoader435S/wheelLoader435S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 264, reliefPressureBar = 220, boomLiftCapacityKg = 4650,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"JCB 435S Stage V brochure matching the 252 hp game model, twin variable pumps 264 l/min: https://jcbcea.com.au/wp-content/uploads/2024/04/435S-Stage-5-27.7.22.pdf", "Review estimate: steering draws priority from the aggregated twin-pump supply; 220 bar relief, 4650 kg payload and separate transmission oil"}
}

-- Volvo L120H: model aggregates the two 128 l/min work-capable pumps at 1900 rpm. Steering shares pump 2 with priority;
-- fan/brake pump is excluded.
vehicles["basegame:data/vehicles/volvo/l120H/l120H.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 256, reliefPressureBar = 270, boomLiftCapacityKg = 6500,
            ratedRpm = 1900,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Volvo L110H/L120H Stage V brochure: pump 1 and pump 2 each 128 l/min at 1900 rpm; pump 2 also supplies steering: https://www.ceylanotomotiv.com/db/katalog/3706_ukatalog_0h_stagev_en_21_20057313_i.pdf", "Review approximation: combined work flow 128+128=256 l/min; retained conservative 270 bar relief (pump 1 published 290), estimated payload 6500 kg; transmission oil separate"}
}

-- Volvo L180H: model aggregates work-capable pumps 217+202=419 l/min at 1900 rpm. Steering takes priority from pump 2;
-- fan/brake pump is excluded.
vehicles["basegame:data/vehicles/volvo/l180H/l180H.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 419, reliefPressureBar = 290, boomLiftCapacityKg = 10000,
            ratedRpm = 1900,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Volvo L150H/L180H/L220H brochure: L180H pump 1 217 l/min at 290 bar, pump 2 202 l/min, both at 1900 rpm; steering has priority: https://www.volvoce.com/-/media/volvoce/global/products/wheel-loaders/wheel-loaders/brochures/343779-volvo-l150h-l220h-product-brochure-final-1.pdf?v=YRQuPw", "Review approximation: total 419 l/min at the lower work relief 290 bar; payload 10000 kg estimated, hydraulic and transmission oil separate"}
}

-- Kubota SVL97-2: retained 90 l/min, 230 bar and 1590 kg model values are within 10% of brochure standard flow 87.6
-- l/min, 245 bar and ROC 1451 kg. Optional high flow is 152 l/min.
vehicles["basegame:data/vehicles/kubota/svl972/svl972.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 230, boomLiftCapacityKg = 1590,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"Kubota SVL97-2 brochure: standard/high flow 87.6/152 l/min, 3553 psi (245 bar), ROC at 35% tipping load 1451 kg: https://www.kubotausa.com/docs/default-source/brochure-sheets/8969d-01-us_svl97-2.pdf?sfvrsn=8cf65457_3", "Review estimate: retained nearby model values; standard auxiliary flow used as effective work-pump capacity, both circuit flags"}
}

-- New Holland L318: standard gear-pump flow 72 l/min, 210 bar; optional high flow 109 l/min is not the base
-- specification.
vehicles["basegame:data/vehicles/newHolland/l318/l318.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 72, reliefPressureBar = 210, boomLiftCapacityKg = 820,
            separateSteeringPump = false, sharedTransmissionCircuit = true
        }
    },
    references = {"New Holland 300 Series manufacturer brochure, L318 gear pump 72 l/min, 210 bar (225 bar lift circuit): https://construction.newholland.com/lar/en/Gallery/Documents/Skid%20Steer%20Loaders/ING%20-%20Folheto%20SSL%20300%20-%20Atualizar.PDF", "Review estimate: retained ROC 820 kg and shared work/travel hydraulic reservoir; skid steering uses the travel circuit"}
}

-- Jungheinrich EFG S50: capacity 4990 kg; lift pump ~50 l/min at 200 bar (Claude estimate from 20 kW lift motor).
vehicles["basegame:data/vehicles/jungheinrich/efgS50S/efgS50S.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 200, boomLiftCapacityKg = 4990,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"AllMachines: Jungheinrich EFG S50", "Claude estimate: pump flow, pressure", "Claude estimate: separateSteeringPump, sharedTransmissionCircuit"}
}

-- Kubota R640: retain 67 l/min and 205 bar; use published fork capacity 1205 kg for the cab version rather than an
-- unsupported 1545 kg ROC.
vehicles["basegame:data/vehicles/kubota/r640/r640.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 67, reliefPressureBar = 205, boomLiftCapacityKg = 1205,
            separateSteeringPump = true, sharedTransmissionCircuit = true
        }
    },
    references = {"Kubota R540/R640 specification: R640 auxiliary 67.2 l/min, 20.5 MPa; fork operating load 1160/1205 kg by canopy/cab: https://www.kubotausa.com/docs/default-source/spec-sheets/r540-r640-spec-sheet.pdf?sfvrsn=c05d1bf6_2", "Review estimate: separateSteeringPump and sharedTransmissionCircuit unless explicitly established by the cited source"}
}

-- Merlo eWorker EW25.5-90: LS/flow-sharing work circuit, 210 bar, maximum payload 2500 kg. Retain 45 l/min model flow
-- near the published 42 l/min.
vehicles["basegame:data/vehicles/merlo/ew25/ew25.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 45, reliefPressureBar = 210, boomLiftCapacityKg = 2500,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Merlo eWorker manufacturer sheet: LS+FS, 42 l/min at 210 bar, maximum payload 2500 kg (1500 kg at full height): https://www.filtermech.com/userfiles/files/datasheet-2358.pdf", "Review estimate: retained 45 l/min (difference below 10%), steering shares work supply; electric traction has no shared hydraulic transmission reservoir"}
}

-- Schaeffer 23e: gear work pump 42 l/min, 180 bar, hydraulic lift 1700 kg. This is hydraulic lifting force, not the
-- safe articulated fork payload (528 kg on level ground).
vehicles["basegame:data/vehicles/schaeffer/loader23E/loader23E.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 42, reliefPressureBar = 180, boomLiftCapacityKg = 1700,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Schaeffer 23e datasheet: separate 21 kW electric drive and 9.7 kW work motor; 42 l/min, 180 bar, lifting capacity 1700 kg: https://www.schaeffer.de/wp-content/uploads/23e_2402_EN.pdf", "Review estimate: steering shares the work pump; electric mechanical traction does not share a hydraulic oil circuit"}
}

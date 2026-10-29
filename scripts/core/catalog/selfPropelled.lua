-- ==========================================================
--CATALOG: SELF-PROPELLED (selfPropelled)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Self-propelled sprayers, beet harvester, forage harvester, mower and utility vehicles not covered by other files.
-- Published specifications are cited where available; all other values remain explicit estimates.
-- Work-pump capacity excludes traction. Spray-liquid flow must not be mistaken for hydraulic oil flow.
local vehicles = ADS_VehicleCatalog.vehicles

-- Agrifac Condor Endurance II sprayer (400 hp): boom lift/fold circuit, 110 l/min, 210 bar.
vehicles["basegame:data/vehicles/agrifac/condorEndurance2/condorEndurance2.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 110, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (boom fold and height circuit, analog Patriot 4450)"}
}

-- Case IH Patriot 4450: estimated 100 l/min, 210 bar auxiliary work circuit. Steering, boom and axle adjustment share a
-- variable pump; liquid-product pump has its own gear-pump drive.
vehicles["basegame:data/vehicles/caseIH/patriot50/patriot50.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 100, reliefPressureBar = 210,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Case IH Patriot 4450 operator manual, hydraulic pumps section: variable auxiliary pump supplies steering/boom/axles; separate gear pump drives liquid-product motor: https://www.scribd.com/document/1069527741/Patriot-4450-ingle-s", "Review estimate: loadSensing approximates pressure-compensated variable pump, 100 l/min and 210 bar; work pump excludes separate liquid-product and traction pumps; transmission oil separation unverified"}
}

-- Agrifac LightTraxx: estimated aggregate work supply 400 l/min at 1600 rpm, 250 bar for beet lifting, cleaning and
-- conveying; excludes propulsion.
vehicles["basegame:data/vehicles/agrifac/lightOptitraxx/lightOptitraxx.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 400, reliefPressureBar = 250, frontLiftCapacityKg = 3500,
            ratedRpm = 1600,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Review estimate: equivalent work hydraulics 400 l/min at 1600 rpm, 250 bar, 3500 kg header lift and circuit flags; scaled below larger Tiger/Holmer work systems, budget 260 l/min at 180 bar (78 kW) plus 140 l/min reserve; exact source not found"}
}

-- Krone BiG X 1180 forage harvester (1156 hp): 220 l/min, 210 bar, header lift 4500 kg.
vehicles["basegame:data/vehicles/krone/bigX1180/bigX1180.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 220, reliefPressureBar = 210, frontLiftCapacityKg = 4500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (analog Claas Jaguar 990 TT)"}
}

-- Krone BiG M 450: retain estimated 140 l/min, 210 bar for suspension, folding and height/pressure control. Cutting
-- units are mechanically driven, so mower engine power does not imply huge oil flow.
vehicles["basegame:data/vehicles/krone/bigM450/bigM450.xml"] = {
    features = {
        hydraulics = {
            pumpType = "loadSensing", pumpFlowLpm = 140, reliefPressureBar = 210, frontLiftCapacityKg = 3500,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"KRONE BiG M 450 brochure: mower units driven through belts and driveshafts, hydraulic height/ground-pressure control: https://www.kroneamerica.com/siteart/pdf/BiG_M_450_US_web.pdf", "Review estimate: work circuit 140 l/min, 210 bar, lift 3500 kg and circuit flags; no numerical pump specification found"}
}

-- Kubota RTV-X1140: retain estimated dump-bed pump 20 l/min, 150 bar. Long cargo-bed capacity is 1102 lb (500 kg); the
-- short four-seat bed has a lower limit.
vehicles["basegame:data/vehicles/kubota/rtvx1140/rtvx1140.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 20, reliefPressureBar = 150, boomLiftCapacityKg = 500,
            separateSteeringPump = false, sharedTransmissionCircuit = false
        }
    },
    references = {"Kubota RTV-X1140 manufacturer brochure: long/short bed 1102/661 lb (500/300 kg), hydraulic bed lift standard: https://www.kubotausa.com/docs/default-source/brochure-sheets/construction-full-product-line-2024.pdf?sfvrsn=92feb8f7_4", "Review estimate: pump 20 l/min, 150 bar and circuit flags; 500 kg uses the two-seat long-bed configuration"}
}

-- Kubota RTV-XG850 Sidekick: optional electro-hydraulic dump power pack represented by 12 l/min at 130 bar; actual
-- cargo rating 454 kg. Electric power steering is outside this circuit.
vehicles["basegame:data/vehicles/kubota/rtvxG850/rtvxG850.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 12, reliefPressureBar = 130, boomLiftCapacityKg = 454,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Kubota Sidekick specification: cargo load 454 kg, manual dump standard, optional electric-hydraulic power lift: https://www.kubotausa.com/docs/default-source/spec-sheets/kubota-sidekick-rtv-xg850-specs.pdf", "Review estimate: optional power pack 12 l/min, 130 bar represented by gear; 130 bar is plausible for a small dump cylinder, not an agricultural 200 bar outlet; engine-rpm dependence is an ADS approximation, circuit flags"}
}

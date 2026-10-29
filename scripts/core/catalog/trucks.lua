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
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 80, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Mack Trucks, January 2022: Anthem mDRIVE accepts optional dual PTO, no fixed pump flow: https://www.macktrucks.com/mack-news/2022/mack-mdrive-automated-manual-transmission-now-available-with-left-and-right-dual-pto-option", "Review estimate: installed gear-pump wet kit 80 l/min at game motor maximum rpm, 200 bar, steering separate and separate work reservoir; PTO ratio and pump fitment unverified"}
}

-- Mack Super-Liner 6x4 (500 hp, 1979): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/mack/superliner1979/superliner1979.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (older PTO pump, analog Mack Anthem)"}
}

-- Volvo FH16 (600 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/fh16/fh16.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (Volvo FH PTO hydraulics, class estimate)"}
}

-- Volvo FH Electric: estimated hydraulic power pack 60 l/min, 200 bar with its own oil tank. The truck still has a
-- transmission; electrical propulsion does not imply no gearbox.
vehicles["basegame:data/vehicles/volvo/fhElectric/fhElectric.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 60, reliefPressureBar = 200,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Volvo Trucks, February 2023: electric, electro-mechanical and transmission-mounted PTO options, no universal pump flow: https://www.volvotrucks.com/en-en/news-stories/stories/2023/feb/purpose-built-electric-trucks-for-demanding-jobs.html", "Review estimate: gear-type hydraulic power pack 60 l/min, 200 bar, steering separate, work oil separate from transmission; represented at game motor maximum rpm, electric pump speed actually controlled independently"}
}

-- International CV Series (350 hp): PTO gear pump 70 l/min, 190 bar.
vehicles["basegame:data/vehicles/international/cvSeries/cvSeries.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 70, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (medium truck PTO pump)"}
}

-- Volvo VNX 300 (500 hp): PTO gear pump 90 l/min, 210 bar.
vehicles["basegame:data/vehicles/volvo/vnx300/vnx300.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 90, reliefPressureBar = 210,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (analog Volvo FH16)"}
}

-- Lizard Multi-Purpose Truck (170 hp): PTO gear pump 50 l/min, 190 bar.
vehicles["basegame:data/vehicles/lizard/multiPurposeTruck/multiPurposeTruck.xml"] = {
    features = {
        hydraulics = {
            pumpType = "gear", pumpFlowLpm = 50, reliefPressureBar = 190,
            separateSteeringPump = true, sharedTransmissionCircuit = false
        }
    },
    references = {"Claude estimate: all values (PTO pump of a light truck)"}
}

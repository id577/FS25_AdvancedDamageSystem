-- ==========================================================
--             CATALOG: FORESTRY TOOLS (forestryTools)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Wood chippers, tractor winches and timber crane trailers: motorFlowLpm is the chipper infeed drive that runs
-- while the machine is turned on, strokeFlowLpm the crane, slewing and bunk cylinders, liftCapacityKg the
-- crane lift at full reach. Manufacturers publish no flows, so every value is a Claude estimate by machine class.
local vehicles = ADS_VehicleCatalog.vehicles

-- Jenz HEM 922 DQ Cobra Hybrid chipper: infeed rollers + knuckle crane.
vehicles["basegame:data/vehicles/jenz/cobraHybrid/cobraHybrid.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 90, motorPressureBar = 200, strokeFlowLpm = 60}
    },
    references = {"Claude estimate: machine class"}
}

-- Heizomat HM 10-500 KF PTO chipper: infeed + crane.
vehicles["basegame:data/vehicles/heizomat/hm10500KF/hm10500KF.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Tajfun EGV 65 AHK SG mounted winch: slewing and rope-guide cylinders.
vehicles["basegame:data/vehicles/tajfun/egv65AHK_SG/egv65AHK_SG.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Pfanzelt DW P 186 double winch.
vehicles["basegame:data/vehicles/pfanzelt/dwp186/dwp186.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Pfanzelt Felix forwarder trailer: crane + bunks.
vehicles["basegame:data/vehicles/pfanzelt/felix/felix.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50, liftCapacityKg = 800}
    },
    references = {"Claude estimate: machine class"}
}

-- Pfanzelt P13 4272 timber crane trailer: crane + bunks.
vehicles["basegame:data/vehicles/pfanzelt/rwgP13/rwgP13.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 50, liftCapacityKg = 800}
    },
    references = {"Claude estimate: machine class"}
}

-- Kesla 144ND timber crane trailer: crane + bunks.
vehicles["basegame:data/vehicles/kesla/nd144/nd144.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 45, liftCapacityKg = 700}
    },
    references = {"Claude estimate: machine class"}
}

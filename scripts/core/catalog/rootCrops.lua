-- ==========================================================
--             CATALOG: ROOT CROPS (rootCrops)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Trailed potato and beet harvesters, potato and vegetable planters and belt conveyors: motorFlowLpm is the
-- elevator, topper, belt or fan drive that runs while the machine is turned on, strokeFlowLpm the lift, fold
-- and axle cylinders. Manufacturers publish no flows, so every value is a Claude estimate by machine class.
local vehicles = ADS_VehicleCatalog.vehicles

-- Grimme Evo 290 trailed potato harvester: elevator/cleaning drives, lift and steering.
vehicles["basegame:data/vehicles/grimme/evo290/evo290.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa Keiler 2 RK22 trailed potato harvester.
vehicles["basegame:data/vehicles/ropa/keiler2/keiler2.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 50}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa RR-XL 9x45 beet topper/lifter header: topper and share drives.
vehicles["basegame:data/vehicles/ropa/rrXL9/rrXL9.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: machine class"}
}

-- Ropa RR-XL transport frame/trailer: lift and axle.
vehicles["basegame:data/vehicles/ropa/rrXLTrailer/rrXLTrailer.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GL 420 potato planter 4-row: belt drive, fold/lift.
vehicles["basegame:data/vehicles/grimme/gl420/gl420.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 20, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GL 860 potato planter 8-row: belt drive, fold/lift.
vehicles["basegame:data/vehicles/grimme/gl860/gl860.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 45}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme Prios 440 potato planter 4-row (cup type).
vehicles["basegame:data/vehicles/grimme/prios440/prios440.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 20, strokeFlowLpm = 35}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GF 400 vegetable/bed planter 4-row.
vehicles["basegame:data/vehicles/grimme/gf400/gf400.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 25, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme GF 800 vegetable/bed planter 8-row.
vehicles["basegame:data/vehicles/grimme/gf800/gf800.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 35, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme Matrix 1800 pneumatic planter: fan and drives.
vehicles["basegame:data/vehicles/grimme/matrix1800/matrix1800.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 40}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme RH 2460 belt/loading conveyor.
vehicles["basegame:data/vehicles/grimme/rh2460/rh2460.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme SL 8022 belt/loading conveyor.
vehicles["basegame:data/vehicles/grimme/sl8022/sl8022.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Grimme TC 816 belt/transfer conveyor.
vehicles["basegame:data/vehicles/grimme/tc816/tc816.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- Lizard S710 belt conveyor.
vehicles["basegame:data/vehicles/lizard/s710/s710.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: machine class"}
}

-- ==========================================================
--             CATALOG: LOADER TOOLS (loaderTools)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Front-loader, wheel-loader and skid-steer tools: strokeFlowLpm is the flow of the tilt, clamp and grab
-- cylinders the loader supplies, motorFlowLpm the drive of the powered tools (silage cutter, stump grinder).
-- Manufacturers publish no flows, so every value is a Claude estimate by tool type.
local vehicles = ADS_VehicleCatalog.vehicles

-- Albutt F155 A front loader tool.
vehicles["basegame:data/vehicles/albutt/f155A/f155A.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt Bale King grab.
vehicles["basegame:data/vehicles/albutt/frontloaderBaleKing/frontloaderBaleKing.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt bale spike.
vehicles["basegame:data/vehicles/albutt/frontloaderBaleSpike/frontloaderBaleSpike.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt log fork (grapple).
vehicles["basegame:data/vehicles/albutt/frontloaderLogFork/frontloaderLogFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt manure fork.
vehicles["basegame:data/vehicles/albutt/frontloaderManureFork/frontloaderManureFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt manure grab fork.
vehicles["basegame:data/vehicles/albutt/frontloaderManureGrab/frontloaderManureGrab.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt pallet fork.
vehicles["basegame:data/vehicles/albutt/frontloaderPalletFork/frontloaderPalletFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt round bale fork with clamp.
vehicles["basegame:data/vehicles/albutt/frontloaderRoundBaleFork/frontloaderRoundBaleFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt shovel (tilt only).
vehicles["basegame:data/vehicles/albutt/frontloaderShovel/frontloaderShovel.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt silage cutter: shear/knife drive and clamp.
vehicles["basegame:data/vehicles/albutt/frontloaderSilageCutter/frontloaderSilageCutter.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt square bale grab.
vehicles["basegame:data/vehicles/albutt/frontloaderSquareBaleGrab/frontloaderSquareBaleGrab.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt SitePro wheel loader log fork.
vehicles["basegame:data/vehicles/albutt/wheelLoaderLogFork/wheelLoaderLogFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: tool type"}
}

-- Albutt wheel loader silage fork (grab).
vehicles["basegame:data/vehicles/albutt/wheelLoaderSilageFork/wheelLoaderSilageFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin bale hugger grab.
vehicles["basegame:data/vehicles/paladin/baleHugger/baleHugger.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin bale spear.
vehicles["basegame:data/vehicles/paladin/baleSpear/baleSpear.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin high dump bucket: tilt + dump.
vehicles["basegame:data/vehicles/paladin/highDumpBucket/highDumpBucket.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin manure fork.
vehicles["basegame:data/vehicles/paladin/manureFork/manureFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin pallet fork.
vehicles["basegame:data/vehicles/paladin/palletFork/palletFork.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin SFB 750 skid-steer tool: tilt + drive.
vehicles["basegame:data/vehicles/paladin/sfb750/sfb750.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin skid-steer stump grinder: cutter wheel drive (high flow).
vehicles["basegame:data/vehicles/paladin/stumpGrinder/stumpGrinder.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 60, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Paladin utility grapple.
vehicles["basegame:data/vehicles/paladin/utilityGrapple/utilityGrapple.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: tool type"}
}

-- Göweil BTGQU bale grab.
vehicles["basegame:data/vehicles/goeweil/btgqu/btgqu.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Göweil RBG round bale grab.
vehicles["basegame:data/vehicles/goeweil/rbg/rbg.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25}
    },
    references = {"Claude estimate: tool type"}
}

-- Fliegl Ruby 2000 shovel.
vehicles["basegame:data/vehicles/fliegl/ruby/ruby.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 15}
    },
    references = {"Claude estimate: tool type"}
}

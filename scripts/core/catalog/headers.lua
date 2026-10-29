-- ==========================================================
--             CATALOG: HEADERS (headers)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- Grain and corn headers: motorFlowLpm is the reel, draper-belt and row-unit drive that runs while the header
-- is turned on, strokeFlowLpm the fold, reel-lift and tilt cylinders. Manufacturers publish no flows, so every
-- value is a Claude estimate from working width: cutter and draper headers 25 + 3 l/min per metre of
-- width, corn headers 20 + 2 l/min per metre (row units are mostly mechanical); fold and tilt 20 + 0.8 l/min
-- per metre. Clone entries (Case IH/New Holland FD250, SuperFlex, Varifeed, Fendt FreeFlow) repeat the original.
local vehicles = ADS_VehicleCatalog.vehicles

-- Claas Convio Flex 1080 flex cutterbar header.
vehicles["basegame:data/vehicles/claas/convioFlex1080/convioFlex1080.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Claas Convio Flex 1380 flex cutterbar header.
vehicles["basegame:data/vehicles/claas/convioFlex1380/convioFlex1380.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 65, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- John Deere RD35F rigid draper header.
vehicles["basegame:data/vehicles/johnDeere/headerRD35F/headerRD35F.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- John Deere HD45X flex draper header.
vehicles["basegame:data/vehicles/johnDeere/headerHD45X/headerHD45X.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 65, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- John Deere HD50F flex draper header.
vehicles["basegame:data/vehicles/johnDeere/headerHD50F/headerHD50F.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- MacDon FD250 FlexDraper header.
vehicles["basegame:data/vehicles/macDon/fd250/fd250.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Case IH FD250 FlexDraper header (MacDon clone).
vehicles["basegame:data/vehicles/caseIH/fd250/fd250.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- New Holland FD250 FlexDraper header (MacDon clone).
vehicles["basegame:data/vehicles/newHolland/fd250/fd250.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 70, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Case IH 3020 TerraFlex 25 ft header.
vehicles["basegame:data/vehicles/caseIH/terraFlex3020/terraFlex3020.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Case IH 3050 TerraFlex 28 ft header.
vehicles["basegame:data/vehicles/caseIH/terraFlex3050_28/terraFlex3050_28.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- New Holland SuperFlex 25 ft header (TerraFlex clone).
vehicles["basegame:data/vehicles/newHolland/superFlex25/superFlex25.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- New Holland Varifeed 28 ft header (TerraFlex clone).
vehicles["basegame:data/vehicles/newHolland/varifeed28/varifeed28.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Massey Ferguson FreeFlow 25 ft header.
vehicles["basegame:data/vehicles/masseyFerguson/freeFlow25FT/freeFlow25FT.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Fendt FreeFlow 25 ft header (MF clone).
vehicles["basegame:data/vehicles/fendt/freeFlow25FT/freeFlow25FT.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- John Deere C16F folding corn header.
vehicles["basegame:data/vehicles/johnDeere/headerC16F/headerC16F.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Case IH 4408 corn header.
vehicles["basegame:data/vehicles/caseIH/header4408/header4408.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 30, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Case IH 4418 N folding corn header.
vehicles["basegame:data/vehicles/caseIH/header4418N/header4418N.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Geringhoff NorthStar 1230 FB corn header.
vehicles["basegame:data/vehicles/geringhoff/northStar1230FB/northStar1230FB.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 25}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Geringhoff NorthStar 1830 folding corn header.
vehicles["basegame:data/vehicles/geringhoff/northStar1830/northStar1830.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Geringhoff MiloStar 1630 sorghum/special header.
vehicles["basegame:data/vehicles/geringhoff/miloStar1630/miloStar1630.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Geringhoff SunLite 40 sunflower header.
vehicles["basegame:data/vehicles/geringhoff/sunLite40/sunLite40.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 30}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Forage harvester headers: row-unit/pickup drive 30 + 3 l/min per metre of width (mostly mechanical, so a small share), lift and fold 20 l/min.

-- Kemper 3003 forage header.
vehicles["basegame:data/vehicles/kemper/n3003/n3003.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- John Deere 639 Premium forage header (Kemper 3003 clone).
vehicles["basegame:data/vehicles/johnDeere/header639/header639.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Kemper 345 Plus forage header.
vehicles["basegame:data/vehicles/kemper/plus345/plus345.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 45, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Kemper 360 Plus forage header.
vehicles["basegame:data/vehicles/kemper/plus360/plus360.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Kemper 375 Plus forage header.
vehicles["basegame:data/vehicles/kemper/plus375/plus375.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 50, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Kemper 390 Plus forage header.
vehicles["basegame:data/vehicles/kemper/plus390/plus390.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 55, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- Claas Pick Up 300 forage pickup.
vehicles["basegame:data/vehicles/claas/pickUp300/pickUp300.xml"] = {
    features = {
        hydraulics = {motorFlowLpm = 40, strokeFlowLpm = 20}
    },
    references = {"Claude estimate: motorFlowLpm, strokeFlowLpm (working width)"}
}

-- ==========================================================
--             CATALOG: PLOWS AND SUBSOILERS (plows)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm estimates turnover, width, fold and transport-axle cylinder demand by furrow count and frame
-- size. Manufacturer flow sources were not found for these models; retain the existing estimates.
-- Traction-control accumulator pressure does not imply continuous hydraulic motor flow.
local vehicles = ADS_VehicleCatalog.vehicles

-- Lemken Juwel 6 M V mounted reversible plow: turnover + working-width + packer lift.
vehicles["basegame:data/vehicles/lemken/juwel6/juwel6.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Agromasz POV 5 XL mounted reversible plow: turnover.
vehicles["basegame:data/vehicles/agromasz/pov5xl/pov5xl.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 35}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Pöttinger Servo T 6000 P semi-mounted reversible plow: turnover, width, transport lock.
vehicles["basegame:data/vehicles/poettinger/servoT6000Plus/servoT6000Plus.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 60},
        servicePoints = {implementJointLubricationNode = "armRotateFrontPartJoint"}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Lemken Titan 18 semi-mounted plow, wide frame: turnover, width, transport axle.
vehicles["basegame:data/vehicles/lemken/titan18/titan18.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 65},
        servicePoints = {implementJointLubricationNode = "mainArm"}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Kverneland PW 100-12 semi-mounted plow, 12 furrows: turnover, width, transport.
vehicles["basegame:data/vehicles/kverneland/pw10012/pw10012.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 75},
        servicePoints = {implementJointLubricationNode = "componentJointArm"}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Agrisem Combiplow Gold subsoiler: rigid frame with an articulated rear hitch.
vehicles["basegame:data/vehicles/agrisem/combiplow/combiplow.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30},
        servicePoints = {implementJointLubricationNode = "attacherJointBackArmBottom"}
    },
    references = {
        "Claude estimate: strokeFlowLpm (furrow count and frame size)",
        "AGRISEM Combiplow Gold rear hitch and GIANTS XML/I3D lower arm pivot"
    }
}

-- Agrisem Disc-O-Vigne V vineyard tool: lateral shift + lift.
vehicles["basegame:data/vehicles/agrisem/discOVigne/discOVigne.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Farmax Rapide 450 trailed spader: wing fold + axle.
vehicles["basegame:data/vehicles/farmax/rapidTrailed/rapidTrailed.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 30}
    },
    references = {"Claude estimate: strokeFlowLpm (furrow count and frame size)"}
}

-- Pöttinger SERVO 25 mounted reversible plow: hydraulic turnover.
vehicles["basegame:data/vehicles/poettinger/servo25/servo25.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20}
    },
    references = {"GIANTS vehicle XML: rotatePlow turnover cylinder"}
}

-- Alpego K-Dyno 5-200 rigid subsoiler: hydraulic rear roller frame pivots on rollerFrame.
vehicles["basegame:data/vehicles/alpego/kDyno200/kDyno200.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 20},
        servicePoints = {implementJointLubricationNode = "rollerFrame"}
    },
    references = {"GIANTS vehicle XML/I3D: rollerFrame rear roller linkage and hydraulic depth adjustment"}
}

-- Alpego K-Force 400 rigid subsoiler: hydraulic rear roller frame pivots on rollerPart02.
vehicles["basegame:data/vehicles/alpego/kForce400/kForce400.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 25},
        servicePoints = {implementJointLubricationNode = "rollerPart02"}
    },
    references = {"GIANTS vehicle XML/I3D: rollerPart02 rear roller linkage and hydraulic depth adjustment"}
}

-- Alpego K-Extreme 11-500 folding subsoiler: folding wings + dual rear roller hydraulics.
vehicles["basegame:data/vehicles/alpego/kExtreme500/kExtreme500.xml"] = {
    features = {
        hydraulics = {strokeFlowLpm = 40}
    },
    references = {"GIANTS vehicle XML: 5 m folding frame and hydraulic rear rollers"}
}

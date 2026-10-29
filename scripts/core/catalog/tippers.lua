-- ==========================================================
--                CATALOG: TIPPERS (tippers)
-- ==========================================================

-- Data entries only; the format is documented in ADS_VehicleCatalog.lua.
-- strokeFlowLpm represents tipping/push-wall cylinders; liftCapacityKg stores payload, not gross vehicle mass.
-- Technical off-road payload, road limits and configured tare differ. Push-off payload is not a vertical lift rating.
-- The simulation does not read a tipper circuit yet; these values are data for future use. Flow estimates remain
-- where only oil volume is published; litres per stroke must not be read as litres per minute.
local vehicles = ADS_VehicleCatalog.vehicles

-- Krampe Big Body 750 S: retain 22000 kg technical off-road payload; road-legal payload is lower. Tipping oil volume
-- is 44 l, not 44 l/min; 50 l/min remains a cycle-rate estimate by analogy with BigBody 750.
vehicles["basegame:data/vehicles/krampe/bigBodyS750/bigBodyS750.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 22000, strokeFlowLpm = 50}
    },
    references = {"Krampe BigBody 750 family: technical payload approx. 22 t, road payload approx. 17 t, tipping volume 44 l (https://www.krampe.de/de/produkt/bigbody-750)", "Review estimate: strokeFlowLpm 50 retained; family data applied to native S variant"}
}

-- Krampe HP20: manufacturer technical off-road payload approx. 25 t, tipping lift approx. 26 t; 22 t is road gross
-- mass. Oil volume 35 l is not a flow rating; 45 l/min remains estimated.
vehicles["basegame:data/vehicles/krampe/hp20/hp20.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 25000, strokeFlowLpm = 45}
    },
    references = {"Krampe HP20 technical data: internal-use payload approx. 25 t, tipping force approx. 26 t, oil requirement 35 l (https://www.krampe.de/de/produkt/hp-20)", "Claude estimate: strokeFlowLpm"}
}

-- Krampe RamBody AS 750+ push-off trailer, not a tipping body: push-wall/tailgate cylinders estimated at 50 l/min.
-- Capacity 22 t remains an unverified effective payload estimate, not a vertical lift rating.
vehicles["basegame:data/vehicles/krampe/ramBodyAS750/ramBodyAS750.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 22000, strokeFlowLpm = 50}
    },
    references = {"FS25 ramBodyAS750.xml: push-wall unloading animation", "Claude estimate: effective payload 22000 kg and strokeFlowLpm 50; exact technical payload source not found"}
}

-- Krampe SKS 30/1050 semi-trailer tipper: ~60 l/min, payload ~30 t (from the model number).
vehicles["basegame:data/vehicles/krampe/sks30_150/sks30_150.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 30000, strokeFlowLpm = 60}
    },
    references = {"Claude estimate: all values (payload from model number)"}
}

-- Brantner DD 24073/2 XXL: 24000 kg gross minus 7200 kg tare gives 16800 kg reference payload. Cylinder flow 50 l/min
-- remains estimated; tare changes with equipment.
vehicles["basegame:data/vehicles/brantner/dd24073/dd24073.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 16800, strokeFlowLpm = 50}
    },
    references = {"Brantner Power-Flex technical table: DD 24073/2 XXL gross 24000 kg, tare 7200 kg; derived payload 16800 kg (https://www.hb-brantner.at/images/downloads/Brantner_Folder_PowerFlex_FINAL_small.pdf)", "Claude estimate: strokeFlowLpm"}
}

-- Brantner TR 34090/2 PT+ Power-Tube rear tipper, not a PP+ push-off model. Native gross limit 34 t includes about 11
-- t estimated complete tare; model payload rounded to 23 t. Cylinder flow 55 l/min remains estimated.
vehicles["basegame:data/vehicles/brantner/tr34090/tr34090.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 23000, strokeFlowLpm = 55}
    },
    references = {"FS25 tr34090.xml: maxMass 34000 kg, component mass 9830 kg before six wheels; native tipping body, not Power-Push PP+", "Review estimate: liftCapacityKg 23000 from gross 34000 minus approx. 11000 kg complete tare; no exact PT+ manufacturer tare found; strokeFlowLpm 55 retained"}
}

-- Brantner Z 18051/2 XXL: 18000 kg gross minus 4500 kg tare gives 13500 kg reference payload. Cylinder flow 45 l/min
-- remains estimated; tare changes with equipment.
vehicles["basegame:data/vehicles/brantner/z18051/z18051.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 13500, strokeFlowLpm = 45}
    },
    references = {"Brantner Power-Flex technical table: Z 18051/2 XXL gross 18000 kg, tare 4500 kg; derived payload 13500 kg (https://www.hb-brantner.at/images/downloads/Brantner_Folder_PowerFlex_FINAL_small.pdf)", "Claude estimate: strokeFlowLpm"}
}

-- Fliegl ASW 271 push-off trailer: top agrar reports up to 23 t maize payload for internal off-road use; road payload
-- of its equipped test trailer was only 15.8 t. Use the reported off-road load, consistent with the Krampe technical
-- ratings; cylinder flow 50 l/min remains estimated.
vehicles["basegame:data/vehicles/fliegl/asw271/asw271.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 23000, strokeFlowLpm = 50}
    },
    references = {"top agrar original ASW 271 test: up to 23 t grain maize for internal use; 24 t road gross minus 8.2 t test tare gives 15.8 t road payload (https://www.topagrar.com/technik/aus-dem-heft/top-agrar-test-schieber-mit-gewicht-9674904.html)", "Review selection: reported off-road payload 23000 kg, not a certified vertical lift rating; strokeFlowLpm 50 remains estimated"}
}

-- Annaburger AW 22.17 interchangeable tipping body: native body gross limit 20000 kg minus 3800 kg body mass gives
-- 16200 kg. Use a rounded 16000 kg model payload; chassis/real equipment limits remain unverified.
vehicles["basegame:data/vehicles/annaburger/aw2217/aw2217.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 16000, strokeFlowLpm = 50}
    },
    references = {"FS25 aw2217.xml: components maxMass 20000 kg, component mass 3800 kg; derived model payload approx. 16000 kg", "Review estimate: liftCapacityKg 16000 (native body envelope, not manufacturer certificate); strokeFlowLpm 50 retained"}
}

-- Salek ANS-1900: 1900 kg gross minus 450 kg tare gives 1450 kg payload in the matching manual generation. Cylinder
-- flow 30 l/min remains an unverified peak estimate.
vehicles["basegame:data/vehicles/salek/ans1900/ans1900.xml"] = {
    features = {
        hydraulics = {liftCapacityKg = 1450, strokeFlowLpm = 30}
    },
    references = {"Agroservis / Salek ANS trailer manual, 2019: ANS-1900 gross 1900 kg, tare 450 kg, payload 1450 kg (https://agroservispv.cz/media/tools/files/n%C3%A1vod_ANS_1300-1900-2800-3500_-_r.v2019.pdf)", "Claude estimate: strokeFlowLpm; newer ANS-1900 variants have different tare"}
}

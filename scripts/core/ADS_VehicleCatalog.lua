ADS_VehicleCatalog = ADS_VehicleCatalog or {}

local M = ADS_VehicleCatalog

-- ==========================================================
--                    VEHICLE CATALOG
-- ==========================================================

-- Construction declarations only. Resolution, validation and fallback rules
-- belong to ADS_VehicleProfile. Real machines are entered in the data files of
-- scripts/core/catalog/, one per vanilla shop category (tractorsS, plows, ...);
-- each file only adds entries to M.vehicles and is loaded right after this one.
-- Keys are installation-independent, case-insensitive XML identities:
--   basegame:data/vehicles/<brand>/<model>/<model>.xml
--   FS25_<mod>:vehicles/<model>.xml  (path relative to that mod's root)
--
-- Each entry has features, optional variants and optional references (sources).
-- A variant has configurations = {motor = 2, ...} and its own features.
-- Configuration indices are the game's selected, one-based indices. Only
-- supplied selectors must match; absent selections are NOT assumed to be 1.
-- More specific matching variants override less specific ones per field.
-- Conflicting values at equal specificity are ignored for that field, with a
-- warning; the next less specific declaration or the ordinary fallback wins.
-- Missing fields mean unknown. false and "none" are explicit declarations.
--
-- Supported features (all optional; no new gameplay systems):
--   year = number; reliability = number; maintainability = number
--   engine = {turbocharger = bool, electronicControl = bool,
--       fuelType = "diesel" | "petrol" | "methane" | "electric" | "unknown"}
--   engine.fuelType overrides native fuel consumers for exhaust smoke only.
--   Without a declaration, native DIESEL is used as a provisional diesel hint;
--   some petrol vehicles also use DIESEL in the game. "unknown" disables smoke.
--   transmission = {type = "manual" | "manual_powershift" | "powershift"
--       | "automatic" | "variable" | "unknown"}
--   cooling = {thermostatType = "mechanical" | "electronic",
--       fanDrive = "direct" | "thermostatic" | "electronic"}
--   fluidCapacities = {motorOilLiters = number,
--       transmissionHydraulicOilLiters = number, coolantLiters = number}
--   consumableGrades = {airFilter = "S" | "M" | "L", battery = "S" | "M" | "L"}
--   equipment = {hasThreePointHitch = bool, hasWorkEquipment = bool,
--       hasFrontDrivenAxle = bool}
--   capabilities = {requiresBlowOut = bool, hydraulicsEnabled = bool,
--       workProcessEnabled = bool, ptoSharpAngleWearEnabled = bool,
--       workUnitLubricationEnabled = bool, frontAxleSteeringLubricationEnabled = bool,
--       loaderEquipmentLubricationEnabled = bool, hitchLubricationEnabled = bool}
--   harvest = {id = "grain" | "rice" | "forage" | "rootCrop" | "vegetable"
--       | "sugarcane" | "vine" | "cotton" | "generic",
--       unloading = "auger" | "blower" | "conveyor" | "tipper" | "module"
--       | "none" | "unknown", isSpindlePicker = bool,
--       hasCottonFeedMonitor = bool, hasStoppageMonitor = bool,
--       inspectionAccess = {<existing component id> = bool}}
--   components = {<existing component id> = bool}
--   hydraulics (ADS_Hydraulic; machines and implements alike):
--       machine: pumpType = "gear" | "loadSensing", pumpFlowLpm, reliefPressureBar,
--           ratedRpm, separateSteeringPump = bool, rearLiftCapacityKg,
--           frontLiftCapacityKg, boomLiftCapacityKg (own boom/loader arm)
--       implement: strokeFlowLpm (its own folding/turnover/cylinders; on a
--           machine it is the flow of its own boom),
--           liftCapacityKg (front loader/crane arm), motorFlowLpm and
--           motorPressureBar (hydraulic motors running while turned on)
--       Values are manufacturer data: litres per minute, bar, kg at the hitch.
--
-- Hardware and disabled mod systems still constrain declarations. Component
-- false suppresses a part; true retains it only in a compatible system/assembly
-- and with satisfied construction rules. Prefer construction fields (e.g.
-- transmission.type) to enumerating the components of an entire assembly.
-- Fluid capacities are positive service-fill litres, not current fluid levels.
-- References are documentation only and never affect gameplay.

M.vehicles = M.vehicles or {}

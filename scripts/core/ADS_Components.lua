ADS_Components = ADS_Components or {}

local M = ADS_Components

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

M.NODE_TYPES = {
    SYSTEM = "system",
    ASSEMBLY = "assembly",
    COMPONENT = "component"
}

M.OPERATIONS = {
    REPAIR = "repair",
    REPLACE = "replace"
}

M.APPLICABILITY = {
    ALWAYS = "always",
    COMBUSTION_ENGINE = "combustionEngine",
    TURBOCHARGED_ENGINE = "turbochargedEngine",
    ELECTRONIC_ENGINE_CONTROL = "electronicEngineControl",
    MANUAL_TRANSMISSION = "manualTransmission",
    POWERSHIFT_TRANSMISSION = "powershiftTransmission",
    AUTOMATIC_TRANSMISSION = "automaticTransmission",
    CVT_TRANSMISSION = "cvtTransmission",
    TRANSMISSION_HYDRAULIC_CONTROL = "transmissionHydraulicControl",
    PTO = "pto",
    HYDRAULICS = "hydraulics",
    THREE_POINT_HITCH = "threePointHitch",
    BRAKES = "brakes",
    STEERING = "steering",
    FRONT_DRIVEN_AXLE = "frontDrivenAxle"
}

M.COMPLEXITY = {
    LOW = 0.25,
    MEDIUM = 0.50,
    HIGH = 0.75,
    SPECIALIST = 1.00
}

local REPAIR = { M.OPERATIONS.REPAIR }
local REPLACE = { M.OPERATIONS.REPLACE }
local REPAIR_OR_REPLACE = { M.OPERATIONS.REPAIR, M.OPERATIONS.REPLACE }

-- ==========================================================
--                          HELPERS
-- ==========================================================

local function component(data)
    data.type = M.NODE_TYPES.COMPONENT
    data.applicability = data.applicability or M.APPLICABILITY.ALWAYS
    data.stressRecoveryRate = tonumber(data.stressRecoveryRate) or 0
    data.stressRecoveryDelay = tonumber(data.stressRecoveryDelay) or 0
    data.failureModes = data.failureModes or {}
    data.secondaryDamage = data.secondaryDamage or {}
    data.allowedOperations = data.allowedOperations or REPAIR_OR_REPLACE
    data.usedPartAllowed = data.usedPartAllowed == true
    data.wearFactors = data.wearFactors or {}
    return data
end

local function assembly(id, name, applicability, components)
    return {
        type = M.NODE_TYPES.ASSEMBLY,
        id = id,
        name = name,
        applicability = applicability or M.APPLICABILITY.ALWAYS,
        components = components or {}
    }
end

local function system(id, name, applicability, assemblies)
    return {
        type = M.NODE_TYPES.SYSTEM,
        id = id,
        name = name,
        applicability = applicability or M.APPLICABILITY.ALWAYS,
        assemblies = assemblies or {}
    }
end

local function getApplicabilityOverride(vehicle, ruleId)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    local overrides = spec ~= nil and spec.componentApplicabilityOverrides or nil
    local value = type(overrides) == "table" and overrides[ruleId] or nil
    return type(value) == "boolean" and value or nil
end

local function getCapabilities(vehicle)
    local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    return spec ~= nil and spec.adsVehicleCapabilities or {}
end

local function getTransmissionType(vehicle)
    if vehicle ~= nil and vehicle.getTransmissionType ~= nil then
        return vehicle:getTransmissionType()
    end
    if AdvancedDamageSystem.getTransmissionType ~= nil then
        return AdvancedDamageSystem.getTransmissionType(vehicle)
    end
    return AdvancedDamageSystem.TRANSMISSION_TYPES.UNKNOWN
end

local function hasPto(vehicle)
    local ptoSpec = vehicle ~= nil and vehicle.spec_powerTakeOffs or nil
    if ptoSpec ~= nil then
        return (ptoSpec.outputPowerTakeOffs ~= nil and #ptoSpec.outputPowerTakeOffs > 0)
            or (ptoSpec.inputPowerTakeOffs ~= nil and #ptoSpec.inputPowerTakeOffs > 0)
            or (ptoSpec.localPowerTakeOffs ~= nil and #ptoSpec.localPowerTakeOffs > 0)
    end
    return false
end

local function hasWheels(vehicle)
    return AdvancedDamageSystem.getHasWheels ~= nil
        and AdvancedDamageSystem.getHasWheels(vehicle)
end

M.APPLICABILITY_RULES = {
    [M.APPLICABILITY.ALWAYS] = function()
        return true
    end,
    [M.APPLICABILITY.COMBUSTION_ENGINE] = function(vehicle)
        return getCapabilities(vehicle).isElectricVehicle ~= true
            and vehicle ~= nil and vehicle.getMotor ~= nil and vehicle:getMotor() ~= nil
    end,
    [M.APPLICABILITY.TURBOCHARGED_ENGINE] = function(vehicle)
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.TURBOCHARGED_ENGINE)
        if override ~= nil then
            return override
        end
        return getCapabilities(vehicle).hasTurbocharger == true
    end,
    [M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL] = function(vehicle)
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL)
        if override ~= nil then
            return override
        end
        local spec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
        return (tonumber(spec ~= nil and spec.year) or 2000) >= 1995
    end,
    [M.APPLICABILITY.MANUAL_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL
    end,
    [M.APPLICABILITY.POWERSHIFT_TRANSMISSION] = function(vehicle)
        local transmissionType = getTransmissionType(vehicle)
        return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
    end,
    [M.APPLICABILITY.AUTOMATIC_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
    end,
    [M.APPLICABILITY.CVT_TRANSMISSION] = function(vehicle)
        return getTransmissionType(vehicle) == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
    end,
    [M.APPLICABILITY.TRANSMISSION_HYDRAULIC_CONTROL] = function(vehicle)
        local transmissionType = getTransmissionType(vehicle)
        return transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.MANUAL_POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.POWERSHIFT
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.AUTOMATIC
            or transmissionType == AdvancedDamageSystem.TRANSMISSION_TYPES.VARIABLE
    end,
    [M.APPLICABILITY.PTO] = hasPto,
    [M.APPLICABILITY.HYDRAULICS] = function(vehicle)
        return AdvancedDamageSystem.getVehicleCapability ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "hydraulicsEnabled") == true
    end,
    [M.APPLICABILITY.THREE_POINT_HITCH] = function(vehicle)
        local capabilities = getCapabilities(vehicle)
        local attacherJoints = vehicle ~= nil and vehicle.spec_attacherJoints or nil
        return capabilities.hitchLubricationEnabled == true
            or (attacherJoints ~= nil and type(attacherJoints.attacherJoints) == "table"
                and next(attacherJoints.attacherJoints) ~= nil)
    end,
    [M.APPLICABILITY.BRAKES] = function(vehicle)
        return hasWheels(vehicle) and vehicle ~= nil and vehicle.getMotor ~= nil
    end,
    [M.APPLICABILITY.STEERING] = function(vehicle)
        return hasWheels(vehicle)
    end,
    [M.APPLICABILITY.FRONT_DRIVEN_AXLE] = function(vehicle)
        local override = getApplicabilityOverride(vehicle, M.APPLICABILITY.FRONT_DRIVEN_AXLE)
        if override ~= nil then
            return override
        end
        local capabilities = getCapabilities(vehicle)
        if type(capabilities.hasFrontDrivenAxle) == "boolean" then
            return capabilities.hasFrontDrivenAxle
        end
        local vehicleType = tostring(capabilities.resolvedVehicleType or "")
        return hasWheels(vehicle) and (
            vehicleType == "tractor"
            or vehicleType == "tractorReverseDriving"
            or vehicleType == "tractorForestry"
        )
    end
}

-- ==========================================================
--                     COMPONENT REGISTRY
-- ==========================================================

M.REGISTRY = {
    system("engine", "ads_spec_system_engine", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("engineCore", "ads_component_assembly_engine_core", nil, {
            component({
                id = "cylinderPistonCranktrain",
                name = "ads_component_cylinder_piston_cranktrain",
                nominalLife = 1.20,
                wearFactors = {
                    engineLubricationDeficit = 1.00,
                    engineLoad = 0.70,
                    lugging = 0.85,
                    coldEngine = 0.45,
                    engineOverheat = 0.75
                },
                efficiencyDropStart = 0.30,
                minimumEfficiency = 0.55,
                failureModes = { "ENGINE_JAM" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.105,
                laborHours = 3.00,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.70,
                mobileRepairAllowed = false
            }),
            component({
                id = "cylinderHeadValveTrain",
                name = "ads_component_cylinder_head_valve_train",
                nominalLife = 1.15,
                wearFactors = {
                    engineLubricationDeficit = 0.85,
                    engineLoad = 0.45,
                    coldEngine = 0.40,
                    engineOverheat = 1.00
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.60,
                failureModes = { "VALVE_TRAIN_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.065,
                laborHours = 2.25,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            })
        }),
        assembly("engineAirAndLubrication", "ads_component_assembly_engine_air_lubrication", nil, {
            component({
                id = "turbocharger",
                name = "ads_component_turbocharger",
                applicability = M.APPLICABILITY.TURBOCHARGED_ENGINE,
                nominalLife = 0.90,
                wearFactors = {
                    engineLubricationDeficit = 1.00,
                    engineLoad = 0.75,
                    airRestriction = 0.55,
                    coldEngine = 0.35,
                    engineOverheat = 0.80
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.45,
                failureModes = { "TURBOCHARGER_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.032,
                laborHours = 1.00,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.45,
                mobileRepairAllowed = true
            }),
            component({
                id = "engineOilPump",
                name = "ads_component_engine_oil_pump",
                nominalLife = 1.05,
                wearFactors = {
                    engineLubricationDeficit = 0.85,
                    engineLoad = 0.45,
                    coldEngine = 0.50,
                    engineOverheat = 0.35
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.50,
                failureModes = { "OIL_PUMP_MALFUNCTION" },
                allowedOperations = REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.018,
                laborHours = 1.35,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.70,
                mobileRepairAllowed = false
            })
        }),
        assembly("fuelInjection", "ads_component_assembly_fuel_injection", nil, {
            component({
                id = "highPressureFuelPump",
                name = "ads_component_high_pressure_fuel_pump",
                nominalLife = 0.95,
                wearFactors = {
                    lowFuelStarvation = 0.80,
                    coldFuel = 0.40,
                    highFuelDemand = 0.85,
                    fuelFilterRestriction = 1.00
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.50,
                failureModes = { "FUEL_PUMP_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.028,
                laborHours = 0.90,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.70,
                mobileRepairAllowed = false
            }),
            component({
                id = "injectorSet",
                name = "ads_component_injector_set",
                nominalLife = 0.85,
                wearFactors = {
                    lowFuelStarvation = 0.25,
                    coldFuel = 0.35,
                    idleDeposit = 0.80,
                    highFuelDemand = 0.60,
                    fuelFilterRestriction = 1.00
                },
                efficiencyDropStart = 0.50,
                minimumEfficiency = 0.55,
                failureModes = { "FUEL_INJECTOR_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.024,
                laborHours = 0.75,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            })
        })
    }),

    system("cooling", "ads_spec_system_cooling", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("coolingCircuit", "ads_component_assembly_cooling_circuit", nil, {
            component({
                id = "radiator",
                name = "ads_component_radiator",
                nominalLife = 0.80,
                wearFactors = {
                    coolingDemand = 0.55,
                    coolantQualityDeficit = 0.80,
                    coldShock = 0.35,
                    vibration = 0.45,
                    weatherExposure = 0.30
                },
                efficiencyDropStart = 0.55,
                minimumEfficiency = 0.45,
                failureModes = { "COOLANT_LEAK" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.020,
                laborHours = 0.65,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.30,
                mobileRepairAllowed = true
            }),
            component({
                id = "coolantPump",
                name = "ads_component_coolant_pump",
                nominalLife = 0.85,
                wearFactors = {
                    coolingDemand = 0.75,
                    coolantQualityDeficit = 1.00,
                    coldShock = 0.30,
                    vibration = 0.20
                },
                efficiencyDropStart = 0.40,
                minimumEfficiency = 0.45,
                failureModes = {},
                allowedOperations = REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.010,
                laborHours = 0.65,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.50,
                mobileRepairAllowed = true
            }),
            component({
                id = "thermostat",
                name = "ads_component_thermostat",
                nominalLife = 0.75,
                wearFactors = {
                    coolingDemand = 0.35,
                    coolantQualityDeficit = 0.80,
                    coldShock = 0.60
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.50,
                failureModes = { "THERMOSTAT_MALFUNCTION" },
                allowedOperations = REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.003,
                laborHours = 0.30,
                repairComplexity = M.COMPLEXITY.LOW,
                diagnosticDifficulty = 0.55,
                mobileRepairAllowed = true
            }),
            component({
                id = "coolingFanDrive",
                name = "ads_component_cooling_fan_drive",
                nominalLife = 0.80,
                wearFactors = {
                    coolingDemand = 1.00,
                    engineOverheat = 0.35,
                    vibration = 0.45
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.40,
                failureModes = { "FAN_CLUTCH_FAILURE" },
                allowedOperations = REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.009,
                laborHours = 0.45,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.45,
                mobileRepairAllowed = true
            })
        })
    }),

    system("electrical", "ads_spec_system_electrical", M.APPLICABILITY.ALWAYS, {
        assembly("powerGenerationAndStarting", "ads_component_assembly_power_starting", nil, {
            component({
                id = "alternator",
                name = "ads_component_alternator",
                applicability = M.APPLICABILITY.COMBUSTION_ENGINE,
                nominalLife = 0.80,
                wearFactors = {
                    electricalLoad = 0.90,
                    engineOverheat = 0.35,
                    vibration = 0.55,
                    weatherExposure = 0.25
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.45,
                failureModes = { "ALTERNATOR_REGULATOR_FAILURE" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.009,
                laborHours = 0.35,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.40,
                mobileRepairAllowed = true
            }),
            component({
                id = "starterMotor",
                name = "ads_component_starter_motor",
                applicability = M.APPLICABILITY.COMBUSTION_ENGINE,
                nominalLife = 0.75,
                wearFactors = {
                    cranking = 1.00,
                    coldEngine = 0.30,
                    vibration = 0.25,
                    weatherExposure = 0.20
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.55,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.007,
                laborHours = 0.40,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.35,
                mobileRepairAllowed = true
            })
        }),
        assembly("engineElectronics", "ads_component_assembly_engine_electronics", M.APPLICABILITY.COMBUSTION_ENGINE, {
            component({
                id = "engineControlUnit",
                name = "ads_component_engine_control_unit",
                applicability = M.APPLICABILITY.ELECTRONIC_ENGINE_CONTROL,
                nominalLife = 0.95,
                wearFactors = {
                    electricalLoad = 0.30,
                    engineOverheat = 0.65,
                    vibration = 0.45,
                    weatherExposure = 0.80
                },
                efficiencyDropStart = 0.20,
                minimumEfficiency = 0.70,
                failureModes = { "ECU_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.015,
                laborHours = 0.55,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.85,
                mobileRepairAllowed = false
            }),
            component({
                id = "engineWiringHarness",
                name = "ads_component_engine_wiring_harness",
                nominalLife = 0.90,
                wearFactors = {
                    engineOverheat = 0.55,
                    vibration = 0.70,
                    weatherExposure = 1.00
                },
                efficiencyDropStart = 0.40,
                minimumEfficiency = 0.60,
                failureModes = { "CORRODED_WIRING" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.012,
                laborHours = 0.85,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.90,
                mobileRepairAllowed = true
            })
        })
    }),

    system("transmission", "ads_spec_system_transmission", M.APPLICABILITY.COMBUSTION_ENGINE, {
        assembly("tractionCoupling", "ads_component_assembly_traction_coupling", nil, {
            component({
                id = "dryClutchPack",
                name = "ads_component_dry_clutch_pack",
                applicability = M.APPLICABILITY.MANUAL_TRANSMISSION,
                nominalLife = 0.70,
                wearFactors = {
                    pullOverload = 0.75,
                    heavyTrailer = 0.65,
                    wheelSlip = 0.45,
                    lugging = 1.00,
                    transmissionOverheat = 0.30
                },
                efficiencyDropStart = 0.55,
                minimumEfficiency = 0.35,
                failureModes = { "MANUAL_TRANSMISSION_CLUTCH_WEAR" },
                allowedOperations = REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.018,
                laborHours = 1.75,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.25,
                mobileRepairAllowed = false
            }),
            component({
                id = "powershiftClutchPack",
                name = "ads_component_powershift_clutch_pack",
                applicability = M.APPLICABILITY.POWERSHIFT_TRANSMISSION,
                nominalLife = 0.85,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.85,
                    heavyTrailer = 0.60,
                    lugging = 0.55,
                    coldTransmission = 0.45,
                    transmissionOverheat = 0.90
                },
                efficiencyDropStart = 0.50,
                minimumEfficiency = 0.40,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.045,
                laborHours = 2.00,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.70,
                mobileRepairAllowed = false
            }),
            component({
                id = "torqueConverter",
                name = "ads_component_torque_converter",
                applicability = M.APPLICABILITY.AUTOMATIC_TRANSMISSION,
                nominalLife = 0.90,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 0.75,
                    pullOverload = 0.80,
                    heavyTrailer = 0.65,
                    coldTransmission = 0.35,
                    transmissionOverheat = 1.00
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.45,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.040,
                laborHours = 1.80,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            }),
            component({
                id = "cvtVariator",
                name = "ads_component_cvt_variator",
                applicability = M.APPLICABILITY.CVT_TRANSMISSION,
                nominalLife = 0.90,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.90,
                    heavyTrailer = 0.65,
                    lugging = 0.40,
                    coldTransmission = 0.50,
                    transmissionOverheat = 1.00
                },
                efficiencyDropStart = 0.50,
                minimumEfficiency = 0.40,
                failureModes = { "CVT_CHAIN_WEAR" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.075,
                laborHours = 2.40,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.75,
                mobileRepairAllowed = false
            })
        }),
        assembly("gearbox", "ads_component_assembly_gearbox", nil, {
            component({
                id = "manualGearSet",
                name = "ads_component_manual_gear_set",
                applicability = M.APPLICABILITY.MANUAL_TRANSMISSION,
                nominalLife = 1.00,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.70,
                    heavyTrailer = 0.55,
                    lugging = 0.80,
                    coldTransmission = 0.35,
                    transmissionOverheat = 0.50
                },
                efficiencyDropStart = 0.30,
                minimumEfficiency = 0.65,
                failureModes = { "MANUAL_TRANSMISSION_SYNCHRONIZER_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.070,
                laborHours = 2.60,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            }),
            component({
                id = "powershiftGearSet",
                name = "ads_component_powershift_gear_set",
                applicability = M.APPLICABILITY.POWERSHIFT_TRANSMISSION,
                nominalLife = 1.00,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.75,
                    heavyTrailer = 0.60,
                    lugging = 0.60,
                    coldTransmission = 0.45,
                    transmissionOverheat = 0.70
                },
                efficiencyDropStart = 0.30,
                minimumEfficiency = 0.65,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.090,
                laborHours = 2.80,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.75,
                mobileRepairAllowed = false
            }),
            component({
                id = "automaticGearSet",
                name = "ads_component_automatic_gear_set",
                applicability = M.APPLICABILITY.AUTOMATIC_TRANSMISSION,
                nominalLife = 0.95,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.65,
                    heavyTrailer = 0.55,
                    coldTransmission = 0.45,
                    transmissionOverheat = 0.90
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.60,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.085,
                laborHours = 2.70,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.75,
                mobileRepairAllowed = false
            }),
            component({
                id = "transmissionHydraulicControl",
                name = "ads_component_transmission_hydraulic_control",
                applicability = M.APPLICABILITY.TRANSMISSION_HYDRAULIC_CONTROL,
                nominalLife = 0.80,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    pullOverload = 0.45,
                    coldTransmission = 0.60,
                    transmissionOverheat = 1.00
                },
                efficiencyDropStart = 0.50,
                minimumEfficiency = 0.45,
                failureModes = {
                    "POWERSHIFT_HYDRAULIC_PUMP_MALFUNCTION",
                    "CVT_HYDRAULIC_CONTROL_VALVE_MALFUNCTION"
                },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.038,
                laborHours = 1.50,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.85,
                mobileRepairAllowed = false
            })
        }),
        assembly("finalDrive", "ads_component_assembly_final_drive", nil, {
            component({
                id = "differentialFinalDrive",
                name = "ads_component_differential_final_drive",
                nominalLife = 1.00,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 0.65,
                    pullOverload = 0.85,
                    heavyTrailer = 0.70,
                    wheelSlip = 1.00,
                    lugging = 0.55,
                    vibration = 0.30
                },
                efficiencyDropStart = 0.25,
                minimumEfficiency = 0.70,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.060,
                laborHours = 2.20,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.70,
                mobileRepairAllowed = false
            }),
            component({
                id = "finalReductionSet",
                name = "ads_component_final_reduction_set",
                nominalLife = 0.95,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 0.50,
                    pullOverload = 0.80,
                    heavyTrailer = 0.60,
                    wheelSlip = 1.00,
                    vibration = 0.45
                },
                efficiencyDropStart = 0.25,
                minimumEfficiency = 0.70,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.045,
                laborHours = 1.80,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            })
        }),
        assembly("ptoDrive", "ads_component_assembly_pto_drive", M.APPLICABILITY.PTO, {
            component({
                id = "ptoClutch",
                name = "ads_component_pto_clutch",
                nominalLife = 0.75,
                wearFactors = {
                    engineLoad = 0.35,
                    pullOverload = 0.30,
                    hydraulicOperating = 0.30,
                    ptoSharpAngle = 0.70,
                    vibration = 0.35
                },
                efficiencyDropStart = 0.55,
                minimumEfficiency = 0.35,
                failureModes = { "PTO_CLUTCH_SLIP" },
                allowedOperations = REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.020,
                laborHours = 1.35,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.35,
                mobileRepairAllowed = false
            }),
            component({
                id = "ptoDriveShaft",
                name = "ads_component_pto_drive_shaft",
                nominalLife = 0.75,
                wearFactors = {
                    engineLoad = 0.35,
                    ptoSharpAngle = 1.00,
                    vibration = 0.70,
                    hydraulicGreaseDeficit = 0.75
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.65,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.012,
                laborHours = 0.65,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.35,
                mobileRepairAllowed = true
            })
        })
    }),

    system("hydraulics", "ads_spec_system_hydraulics", M.APPLICABILITY.HYDRAULICS, {
        assembly("hydraulicPower", "ads_component_assembly_hydraulic_power", nil, {
            component({
                id = "mainHydraulicPump",
                name = "ads_component_main_hydraulic_pump",
                nominalLife = 0.85,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 0.85,
                    hydraulicOperating = 1.00,
                    coldHydraulicOil = 0.80,
                    heavyLift = 0.65
                },
                efficiencyDropStart = 0.50,
                minimumEfficiency = 0.40,
                failureModes = { "HYDRAULIC_PUMP_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.025,
                laborHours = 0.85,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.60,
                mobileRepairAllowed = true
            }),
            component({
                id = "hydraulicValveBlock",
                name = "ads_component_hydraulic_valve_block",
                nominalLife = 0.90,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 1.00,
                    hydraulicOperating = 0.70,
                    coldHydraulicOil = 0.65,
                    heavyLift = 0.40
                },
                efficiencyDropStart = 0.45,
                minimumEfficiency = 0.50,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.020,
                laborHours = 0.85,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.85,
                mobileRepairAllowed = false
            })
        }),
        assembly("rearHitch", "ads_component_assembly_rear_hitch", M.APPLICABILITY.THREE_POINT_HITCH, {
            component({
                id = "hitchLiftCylinders",
                name = "ads_component_hitch_lift_cylinders",
                nominalLife = 0.75,
                wearFactors = {
                    transmissionHydraulicLubricationDeficit = 0.35,
                    hydraulicOperating = 0.70,
                    coldHydraulicOil = 0.35,
                    heavyLift = 1.00,
                    vibration = 0.30
                },
                efficiencyDropStart = 0.55,
                minimumEfficiency = 0.35,
                failureModes = { "HYDRAULIC_CYLINDER_INTERNAL_LEAK" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.015,
                laborHours = 0.75,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.45,
                mobileRepairAllowed = true
            }),
            component({
                id = "threePointHitch",
                name = "ads_component_three_point_hitch",
                nominalLife = 0.80,
                wearFactors = {
                    heavyLift = 0.90,
                    vibration = 0.65,
                    hydraulicGreaseDeficit = 1.00
                },
                efficiencyDropStart = 0.35,
                minimumEfficiency = 0.65,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.020,
                laborHours = 0.75,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.25,
                mobileRepairAllowed = true
            })
        })
    }),

    system("chassis", "ads_spec_system_chassis", M.APPLICABILITY.ALWAYS, {
        assembly("braking", "ads_component_assembly_braking", M.APPLICABILITY.BRAKES, {
            component({
                id = "brakeMechanisms",
                name = "ads_component_brake_mechanisms",
                nominalLife = 0.65,
                wearFactors = {
                    brakeLoad = 1.00,
                    heavyTrailer = 0.50,
                    vibration = 0.20
                },
                efficiencyDropStart = 0.60,
                minimumEfficiency = 0.30,
                failureModes = { "BRAKE_MALFUNCTION" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = false,
                priceRatio = 0.016,
                laborHours = 0.80,
                repairComplexity = M.COMPLEXITY.MEDIUM,
                diagnosticDifficulty = 0.20,
                mobileRepairAllowed = true
            })
        }),
        assembly("steering", "ads_component_assembly_steering", M.APPLICABILITY.STEERING, {
            component({
                id = "steeringMechanism",
                name = "ads_component_steering_mechanism",
                nominalLife = 0.85,
                wearFactors = {
                    steeringLoad = 1.00,
                    vibration = 0.60,
                    chassisLubricationDeficit = 0.85
                },
                efficiencyDropStart = 0.40,
                minimumEfficiency = 0.55,
                failureModes = { "STEERING_LINKAGE_WEAR" },
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.020,
                laborHours = 0.90,
                repairComplexity = M.COMPLEXITY.HIGH,
                diagnosticDifficulty = 0.50,
                mobileRepairAllowed = true
            })
        }),
        assembly("frontAxle", "ads_component_assembly_front_axle", M.APPLICABILITY.FRONT_DRIVEN_AXLE, {
            component({
                id = "frontDriveAxle",
                name = "ads_component_front_drive_axle",
                nominalLife = 0.95,
                wearFactors = {
                    pullOverload = 0.75,
                    heavyTrailer = 0.40,
                    wheelSlip = 1.00,
                    vibration = 0.75,
                    steeringLoad = 0.60,
                    chassisLubricationDeficit = 0.55
                },
                efficiencyDropStart = 0.30,
                minimumEfficiency = 0.65,
                failureModes = {},
                allowedOperations = REPAIR_OR_REPLACE,
                usedPartAllowed = true,
                priceRatio = 0.070,
                laborHours = 2.20,
                repairComplexity = M.COMPLEXITY.SPECIALIST,
                diagnosticDifficulty = 0.65,
                mobileRepairAllowed = false
            })
        })
    })
}

-- ==========================================================
--                           INDEXES
-- ==========================================================

M.SYSTEMS_BY_ID = {}
M.ASSEMBLIES_BY_ID = {}
M.COMPONENTS_BY_ID = {}
M.ORDERED_COMPONENTS = {}

local function indexRegistry()
    for systemIndex, systemDefinition in ipairs(M.REGISTRY) do
        systemDefinition.order = systemIndex
        M.SYSTEMS_BY_ID[systemDefinition.id] = systemDefinition

        for assemblyIndex, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
            assemblyDefinition.order = assemblyIndex
            assemblyDefinition.systemId = systemDefinition.id
            M.ASSEMBLIES_BY_ID[assemblyDefinition.id] = assemblyDefinition

            for componentIndex, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                componentDefinition.order = componentIndex
                componentDefinition.systemId = systemDefinition.id
                componentDefinition.assemblyId = assemblyDefinition.id
                M.COMPONENTS_BY_ID[componentDefinition.id] = componentDefinition
                table.insert(M.ORDERED_COMPONENTS, componentDefinition)
            end
        end
    end
end

indexRegistry()

-- ==========================================================
--                           GETTERS
-- ==========================================================

function M.getSystemDefinition(systemId)
    return M.SYSTEMS_BY_ID[systemId]
end

function M.getAssemblyDefinition(assemblyId)
    return M.ASSEMBLIES_BY_ID[assemblyId]
end

function M.getComponentDefinition(componentId)
    return M.COMPONENTS_BY_ID[componentId]
end

function M.getOrderedComponents()
    return M.ORDERED_COMPONENTS
end

function M.isApplicable(vehicle, applicability)
    if applicability == nil then
        return true
    end
    if type(applicability) == "function" then
        return applicability(vehicle) == true
    end
    if type(applicability) == "table" then
        for _, ruleId in ipairs(applicability) do
            if not M.isApplicable(vehicle, ruleId) then
                return false
            end
        end
        return true
    end

    local rule = M.APPLICABILITY_RULES[applicability]
    return rule ~= nil and rule(vehicle) == true
end

function M.getApplicableComponents(vehicle)
    local result = {}
    for _, systemDefinition in ipairs(M.REGISTRY) do
        if M.isApplicable(vehicle, systemDefinition.applicability) then
            for _, assemblyDefinition in ipairs(systemDefinition.assemblies or {}) do
                if M.isApplicable(vehicle, assemblyDefinition.applicability) then
                    for _, componentDefinition in ipairs(assemblyDefinition.components or {}) do
                        if M.isApplicable(vehicle, componentDefinition.applicability) then
                            table.insert(result, componentDefinition)
                        end
                    end
                end
            end
        end
    end
    return result
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.installCompatibilityAliases()
    AdvancedDamageSystem.COMPONENT_REGISTRY = M.REGISTRY
    AdvancedDamageSystem.COMPONENTS = M.COMPONENTS_BY_ID
    AdvancedDamageSystem.getApplicableComponents = M.getApplicableComponents
end

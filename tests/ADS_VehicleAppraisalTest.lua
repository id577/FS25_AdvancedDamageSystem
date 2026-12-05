-- Economic invariants against the real pricing and component owners.
local assertions = 0
local function check(value, message)
    assertions = assertions + 1
    assert(value, message)
end
local function near(actual, expected, message)
    check(math.abs(actual - expected) < 0.00001, message .. ": " .. tostring(actual) .. " ~= " .. tostring(expected))
end
math.clamp = function(value, minimum, maximum) return math.min(math.max(value, minimum), maximum) end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    TRANSMISSION_TYPES = {MANUAL = "manual", MANUAL_POWERSHIFT = "manualPowershift", POWERSHIFT = "powershift",
        AUTOMATIC = "automatic", VARIABLE = "variable"},
    INSPECTION_TYPES = {VISUAL = {}, STANDARD = {}, COMPLETE = {}},
    getHasWheels = function() return true end,
    getHasCrawlerTracks = function() return false end,
    getVehicleCapability = function(vehicle, key) return vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities[key] == true end,
    isFiniteNumber = function(value)
        return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
    end
}
AdvancedDamageSystem.sanitizeNumber = function(value, fallback, minimum, maximum)
    value = tonumber(value)
    if not AdvancedDamageSystem.isFiniteNumber(value) then value = fallback end
    if minimum ~= nil then value = math.max(value, minimum) end
    if maximum ~= nil then value = math.min(value, maximum) end
    return value
end
log_dbg = function() end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Maintenance.lua")
ADS_VehicleProfile = {
    getTransmissionType = function(vehicle) return vehicle.transmission or "manual" end,
    getFluidCapacity = function(_, key) return ({motorOil = 30, transmissionHydraulicOil = 100, coolant = 20})[key] or 0 end,
    getConsumableGrade = function() return "M" end,
    getOwnMassTons = function() return 10 end
}
ADS_VehiclePerformance = {
    ConditionRegistry = {}, CONDITION_KINDS = {COMPONENT = "component"},
    resolveEffect = function() return nil end,
    invalidateResolvedEffects = function() end,
    raiseDirty = function() return false end
}
ADS_Warranty = {isDefectRevealed = function(vehicle, id) return vehicle.revealed[id] == true end}
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/ADS_UsedVehicles.lua")
g_storeManager = {getItemByXMLFilename = function() return {price = 100000} end}
StoreItemUtil = {getDefaultPrice = function(_, configurations) return 100000 + (configurations.extraPrice or 0) end}

local function makeVehicle(resource)
    local vehicle = {
        configFileName = "appraisalTest", configurations = {}, paint = 0, revealed = {},
        operatingTime = 10 * 3600000, age = 5, damage = 0,
        spec_motorized = {}, spec_powerTakeOffs = {outputPowerTakeOffs = {1}},
        spec_AdvancedDamageSystem = {maintainability = 1, activeBreakdowns = {}, year = 2000,
            adsVehicleCapabilities = {hasTurbocharger = true, hasThreePointHitch = true, hasFrontDrivenAxle = true,
                hydraulicsEnabled = true, frontAxleSteeringLubricationEnabled = true, hitchLubricationEnabled = true}}
    }
    vehicle.getIsADSExcluded = function(self) return self.excluded == true end
    vehicle.getMotor = function() return {} end
    vehicle.getOperatingTime = function(self) return self.operatingTime end
    vehicle.getWearTotalAmount = function(self) return self.paint end
    vehicle.getPrice = function() return 100000 end
    vehicle.getDamageAmount = function(self) return self.damage end
    vehicle.getActiveBreakdowns = function(self) return self.spec_AdvancedDamageSystem.activeBreakdowns end
    vehicle.getRepairPrice = function(self) return self.damage * 10000 end
    vehicle.setDamageAmount = function(self, value) self.damage = value end
    vehicle.removeBreakdown = function(self, ...)
        local ids = {...}
        if #ids == 0 then self.spec_AdvancedDamageSystem.activeBreakdowns = {}
        else
            for _, id in ipairs(ids) do self.spec_AdvancedDamageSystem.activeBreakdowns[id] = nil end
        end
    end
    vehicle.reconcileEffectLifecycle = function() end
    vehicle.isServer = true
    ADS_Components.initializeState(vehicle)
    ADS_Components.initializeFromOperatingHours(vehicle, 0)
    ADS_Consumables.initializeState(vehicle)
    for _, state in pairs(vehicle.spec_AdvancedDamageSystem.components) do state.resource = resource or 1 end
    for _, state in pairs(vehicle.spec_AdvancedDamageSystem.consumables) do
        if state.quality ~= nil then state.level = 1 end
    end
    ADS_Components.recalculateSystemResources(vehicle)
    return vehicle
end
local function value(vehicle) return ADS_Components.getSellPrice(vehicle) end
local function fault(vehicle, id, componentId, progress)
    ADS_VehiclePerformance.ConditionRegistry[id] = {kind = "component", componentId = componentId}
    vehicle.spec_AdvancedDamageSystem.activeBreakdowns[id] = {componentId = componentId, breakdownProgress = progress}
end

-- Workshop difficulty changes payments only, including on vehicles with
-- repair labor, missing material and paint deductions in their appraisal.
do
    local sample = makeVehicle(0.6)
    sample.paint = 0.5
    sample.spec_AdvancedDamageSystem.consumables.motorOil.quality = 0.4
    fault(sample, "WORK_PRICE_APPRAISAL", "starterMotor", 0.3)
    local baseline = ADS_Components.getVehicleAppraisal(sample)
    local savedMultiplier = ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER
    for _, multiplier in ipairs({0.1, 2, 3}) do
        ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = multiplier
        local appraisal = ADS_Components.getVehicleAppraisal(sample)
        for key, expected in pairs(baseline) do
            near(appraisal[key], expected, "work price setting preserves appraisal " .. key)
        end
    end
    ADS_Config.MAINTENANCE.GLOBAL_SERVICE_PRICE_MULTIPLIER = savedMultiplier
end

local fresh = makeVehicle()
near(value(fresh), 80000, "healthy factory materials anchor the garage price")
near(ADS_Components.getSellPrice({getIsADSExcluded = function() return true end}, function() return 123 end),
    123, "vehicles without ADS preserve the preceding sale function")
fresh.excluded = true
near(ADS_Components.getSellPrice(fresh, function() return 456 end), 456, "excluded vehicles preserve the sale chain")
fresh.excluded = false
fresh.configurations.extraPrice = 20000
near(value(fresh), 96000, "new vehicle options are included in the anchor")

local vehicle = makeVehicle()
local previous = value(vehicle)
for _, resource in ipairs({0.99, 0.9, 0.8, 0.6, 0.4}) do
    for _, state in pairs(vehicle.spec_AdvancedDamageSystem.components) do state.resource = resource end
    local current = value(vehicle)
    check(current < previous, "wear lowers price immediately and monotonically")
    previous = current
end
vehicle.age, vehicle.operatingTime = 10000, 999999999
near(value(vehicle), previous, "age and hours add no independent depreciation")

vehicle = makeVehicle(0.5)
local state = vehicle.spec_AdvancedDamageSystem.components.coolingFanDrive
state.resource = 0
local before = value(vehicle)
state.partType = AdvancedDamageSystem.PART_TYPES.PREMIUM
near(value(vehicle), before, "dead premium parts cannot increase other parts' value")
near(ADS_Components.getPartsAppraisalMultiplier(vehicle), 1, "compatibility appraisal also ignores dead premium parts")
state.resource = 1
check(value(vehicle) > before, "a usable premium replacement has residual value")
local premium = value(vehicle)
state.partType = AdvancedDamageSystem.PART_TYPES.AFTERMARKET
check(value(vehicle) < premium, "cheap replacements are valued at their own price")

-- A new replacement must not recover more than its undiscounted material
-- purchase, including a representative dealer-delivery bonus.
for _, tier in ipairs({"OEM", "AFTERMARKET", "PREMIUM"}) do
    vehicle = makeVehicle(0.5)
    state = vehicle.spec_AdvancedDamageSystem.components.starterMotor
    state.resource = 0.1
    before = value(vehicle)
    state.partType = AdvancedDamageSystem.PART_TYPES[tier]
    state.resource = 1
    local materialCost = ADS_Maintenance.getPartPrice(vehicle, "starterMotor", state.partType)
    check((value(vehicle) - before) * 1.2 < materialCost,
        tier .. " starter sale gain does not refund a replacement's material cost")
end

-- A used purchase has OEM residual value at its actual remaining resource;
-- the purchase discount must not be charged again in the vehicle appraisal.
do
    local used, oem = makeVehicle(0.5), makeVehicle(0.5)
    for _, case in ipairs({{vehicle = used, tier = "USED"}, {vehicle = oem, tier = "OEM"}}) do
        check(ADS_Components.replaceComponent(case.vehicle, "starterMotor",
            AdvancedDamageSystem.PART_TYPES[case.tier],
            {partState = {resource = 0.7, stress = 0.25}, defectMultiplier = 0}),
            case.tier .. " replacement succeeds")
    end
    check(used.spec_AdvancedDamageSystem.components.starterMotor.partType == AdvancedDamageSystem.PART_TYPES.OEM,
        "used replacement is displayed as OEM")
    near(value(used), value(oem), "used replacement has the same appraisal as OEM at equal condition")
    near(ADS_Components.getPartsAppraisalMultiplier(used), ADS_Components.getPartsAppraisalMultiplier(oem),
        "compatibility appraisal also treats used replacements as OEM")
end

vehicle = makeVehicle(0.5)
before = value(vehicle)
fault(vehicle, "FIRST_STARTER_FAILURE", "starterMotor", 0.3)
local broken = value(vehicle)
check(broken < before, "repairable failure has a recovery labor deduction")
near(before - broken, ADS_Maintenance.getComponentLaborPrice(vehicle, "starterMotor", "repair", nil, 0.3) * 1.5,
    "repairable failure rewards normative labor without a part purchase penalty")
near(ADS_Components.getVehicleAppraisal(vehicle).replacementMaterialPenalty, 0, "repairable part needs no purchase allowance")
fault(vehicle, "SECOND_STARTER_FAILURE", "starterMotor", 0.3)
near(value(vehicle), broken, "two failures of one component are one recovery")
vehicle.spec_AdvancedDamageSystem.activeBreakdowns.FIRST_STARTER_FAILURE.breakdownProgress = 1
check(value(vehicle) < broken, "terminal failure discards remaining component value")
vehicle.spec_AdvancedDamageSystem.activeBreakdowns = {}
near(value(vehicle), before, "removing the failure restores its valuation without changing resource")
ADS_VehiclePerformance.ConditionRegistry.BODY_PROTECTIVE_TREATMENT = {kind = "upgrade"}
vehicle.spec_AdvancedDamageSystem.activeBreakdowns.BODY_PROTECTIVE_TREATMENT = {breakdownProgress = 1}
near(value(vehicle), before, "beneficial workshop upgrades are not failures")
state = vehicle.spec_AdvancedDamageSystem.components.starterMotor
state.defect = true
near(value(vehicle), before, "hidden factory defect cannot be inferred from price")
vehicle.revealed.starterMotor = true
check(value(vehicle) < before, "inspection-revealed defect needs replacement")
state.defect = false
near(value(vehicle), before, "old discovery cannot penalize a sound replacement")
vehicle.spec_AdvancedDamageSystem.activeBreakdowns = {
    FIRST_STARTER_FAILURE = {breakdownProgress = 0.7}
}
local legacy = value(vehicle)
vehicle.spec_AdvancedDamageSystem.activeBreakdowns.FIRST_STARTER_FAILURE.componentId = "starterMotor"
near(value(vehicle), legacy, "registry ownership prices legacy failures without mutating their links")

-- Restoration trade: replacing the terminal starter and alternator earns
-- the player's work while healthy upgrades still recover only residual value.
vehicle = makeVehicle(0.5)
local healthyPrice = value(vehicle)
local healthyAppraisal = ADS_Components.getVehicleAppraisal(vehicle)
near(healthyAppraisal.componentValue, healthyAppraisal.componentReferenceValue * 0.5,
    "half-worn OEM parts retain half of the reference value")
fault(vehicle, "STARTER_MOTOR_FAILURE", "starterMotor", 1)
fault(vehicle, "ALTERNATOR_FAILURE", "alternator", 1)
local purchase = ADS_Components.getVehicleAppraisal(vehicle)
near(healthyPrice - purchase.price, 1520, "terminal faults remove residual material and both recovery deductions")
near(purchase.recoveryLabor, 480, "both normative installation jobs valued at 150 percent")
near(purchase.replacementMaterialPenalty, 480, "both required OEM purchases discounted by 30 percent")
local starterCost = ADS_Maintenance.getPartPrice(vehicle, "starterMotor", AdvancedDamageSystem.PART_TYPES.OEM)
local alternatorCost = ADS_Maintenance.getPartPrice(vehicle, "alternator", AdvancedDamageSystem.PART_TYPES.OEM)
near(starterCost, 700, "starter retail price stays unchanged")
near(alternatorCost, 900, "alternator retail price stays unchanged")
check(ADS_Components.replaceComponent(vehicle, "starterMotor", AdvancedDamageSystem.PART_TYPES.OEM, {defectMultiplier = 0}),
    "player installs healthy OEM starter")
check(vehicle.spec_AdvancedDamageSystem.activeBreakdowns.ALTERNATOR_FAILURE ~= nil, "first replacement preserves the second fault")
check(ADS_Components.replaceComponent(vehicle, "alternator", AdvancedDamageSystem.PART_TYPES.OEM, {defectMultiplier = 0}),
    "player installs healthy OEM alternator")
local restored = ADS_Components.getVehicleAppraisal(vehicle)
near(restored.price - healthyPrice, 560, "new starter and alternator recover their additional residual value")
near(restored.price - purchase.price - starterCost - alternatorCost, 480, "self-service resale pays the player's work")
near(restored.recoveryLabor + restored.replacementMaterialPenalty, 0, "successful restoration removes both penalties")
local normativeWork = ADS_Maintenance.getComponentLaborPrice(vehicle, "starterMotor", "replacement")
    + ADS_Maintenance.getComponentLaborPrice(vehicle, "alternator", "replacement")
near(normativeWork, 320, "actual normative workshop labor stays unchanged")
near(restored.price - purchase.price - starterCost - alternatorCost - normativeWork, 160,
    "paid installation earns less than the player's own work")

-- Different labor norms and prices retain the same restoration incentive.
for _, id in ipairs({"starterMotor", "mainHydraulicPump", "cylinderHeadValveTrain", "manualGearSet"}) do
    vehicle = makeVehicle(0.5)
    before = value(vehicle)
    local definition = ADS_Components.getComponentDefinition(id)
    local mode = definition.failureModes[1]
    fault(vehicle, mode, id, 0.3)
    local damaged = ADS_Components.getVehicleAppraisal(vehicle)
    local repairLabor = ADS_Maintenance.getComponentLaborPrice(vehicle, id, "repair", nil, 0.3)
    near(damaged.replacementMaterialPenalty, 0, id .. " repair does not discount an unnecessary OEM purchase")
    near(before - damaged.price, repairLabor * 1.5, id .. " repairable fault rewards actual labor norm")
    check(ADS_Components.repairComponent(vehicle, id), id .. " successful self-service repair")
    near(value(vehicle), before, id .. " repair restores valuation")
    near(vehicle.spec_AdvancedDamageSystem.components[id].resource, 0.5, id .. " repair does not invent resource")

    fault(vehicle, mode, id, 1)
    local terminal = ADS_Components.getVehicleAppraisal(vehicle)
    local partPrice = ADS_Maintenance.getPartPrice(vehicle, id, AdvancedDamageSystem.PART_TYPES.OEM)
    local installLabor = ADS_Maintenance.getComponentLaborPrice(vehicle, id, "replacement")
    near(terminal.replacementMaterialPenalty, partPrice * 0.3, id .. " terminal OEM allowance")
    vehicle.spec_AdvancedDamageSystem.components[id].partType = AdvancedDamageSystem.PART_TYPES.PREMIUM
    near(value(vehicle), terminal.price, id .. " discarded tier cannot inflate the OEM allowance")
    check(ADS_Components.replaceComponent(vehicle, id, AdvancedDamageSystem.PART_TYPES.OEM, {defectMultiplier = 0}),
        id .. " terminal self-service replacement")
    near(value(vehicle) - terminal.price - partPrice, installLabor * 1.5, id .. " restoration earnings follow installation norm")
end

vehicle = makeVehicle(0.5)
vehicle.spec_AdvancedDamageSystem.components.starterMotor.defect = true
vehicle.revealed.starterMotor = true
local discovered = ADS_Components.getVehicleAppraisal(vehicle)
near(discovered.replacementMaterialPenalty, 210, "revealed factory defect needs an OEM purchase")
fault(vehicle, "STARTER_MOTOR_FAILURE", "starterMotor", 1)
near(value(vehicle), discovered.price, "revealed defect and terminal fault share one restoration discount")
fault(vehicle, "SECOND_STARTER_FAILURE", "starterMotor", 1)
near(value(vehicle), discovered.price, "multiple terminal faults share one OEM purchase discount")

vehicle = makeVehicle(0.5)
before = value(vehicle)
local consumables = vehicle.spec_AdvancedDamageSystem.consumables
consumables.battery.installed = false
check(value(vehicle) < before, "missing battery has no residual value")
consumables.battery.installed = true
consumables.airFilter.clogging = 0.7
check(value(vehicle) < before, "dirty filter loses residual value")
consumables.airFilter.clogging = 0
consumables.motorOil.quality = 0.3
check(value(vehicle) < before, "old oil loses residual value")
consumables.motorOil.quality = 1
consumables.motorOil.level = 0.2
check(value(vehicle) < before, "missing oil volume reduces value")
consumables.motorOil.level = 1
vehicle.spec_AdvancedDamageSystem.adsVehicleCapabilities.hitchLubricationEnabled = false
local noHitch = value(vehicle)
consumables.hitchLubrication.level = 0
near(value(vehicle), noHitch, "inapplicable lubrication does not affect valuation")

vehicle = makeVehicle(0.5)
before = value(vehicle)
local resourceBefore = vehicle.spec_AdvancedDamageSystem.components.starterMotor.resource
vehicle.paint = 1
near(before - value(vehicle), ADS_Maintenance.getPaintRestorationPrice(vehicle) * 0.7,
    "paint deduction follows the actual ADS repaint reference")
near(vehicle.spec_AdvancedDamageSystem.components.starterMotor.resource, resourceBefore, "paint never changes resource")
vehicle.paint = 0
near(value(vehicle), before, "repaint restores only the cosmetic deduction")
local components = vehicle.spec_AdvancedDamageSystem.components
local condition = vehicle.spec_AdvancedDamageSystem.conditionLevel
local componentVersion = vehicle.spec_AdvancedDamageSystem.componentStateVersion
vehicle.isServer = false
near(value(vehicle), before, "client and server use the same synchronized valuation inputs")
check(vehicle.spec_AdvancedDamageSystem.components == components, "appraisal never replaces component state")
near(vehicle.spec_AdvancedDamageSystem.conditionLevel, condition, "appraisal leaves the condition cache untouched")
near(vehicle.spec_AdvancedDamageSystem.componentStateVersion, componentVersion, "appraisal needs no new state version")
local faultedZero = makeVehicle(0)
for _, definition in ipairs(ADS_Components.getApplicableComponents(faultedZero)) do
    if definition.failureModes[1] ~= nil then fault(faultedZero, definition.failureModes[1], definition.id, 1) end
end
faultedZero.paint = 1
near(value(faultedZero), 3000, "combined terminal damage retains the configured salvage floor")

-- A large reference catalog can shrink the material budget, but never make
-- a marginal replacement worth more than its list material price.
vehicle = makeVehicle(0.5)
vehicle.spec_AdvancedDamageSystem.maintainability = 0.5
before = value(vehicle)
vehicle.spec_AdvancedDamageSystem.components.starterMotor.resource = 1
check(value(vehicle) - before < ADS_Maintenance.getPartPrice(vehicle, "starterMotor", AdvancedDamageSystem.PART_TYPES.OEM),
    "oversized material budget scales down only")
for _, component in pairs(vehicle.spec_AdvancedDamageSystem.components) do
    component.resource, component.partType = 1, AdvancedDamageSystem.PART_TYPES.PREMIUM
end
near(value(vehicle), 95000, "premium upgrades respect the configured upper sale bound")

-- Inverse pricing must use the final consumables and paint, and not reroll
-- minimum resources after searching for the target.
for _, target in ipairs({50000, 60000, 75000}) do
    vehicle = makeVehicle()
    vehicle.paint = 0.4
    vehicle.spec_AdvancedDamageSystem.consumables.motorOil.quality = 0.4
    math.randomseed(42)
    check(ADS_Components.initializeFromSellPrice(vehicle, target, 0.2), "inverse generation succeeds")
    near(value(vehicle), target, "inverse appraisal matches reachable sale target")
end
vehicle = makeVehicle()
ADS_Components.initializeFromSellPrice(vehicle, 1, 0.2)
check(value(vehicle) > 1, "unreachable targets cannot bypass safe spawn floors")
for _, component in pairs(vehicle.spec_AdvancedDamageSystem.components) do
    check(component.resource >= 0.24, "safe floor survives low-price generation")
end

Vehicle = {calculateSellPrice = function(_, _, _, price, repair, repaint) return price * 0.65 - repair - repaint end}
Wearable = {calculateRepaintPrice = function(_, wear) return wear * 1000 end}
vehicle = makeVehicle()
vehicle.damage, vehicle.paint = 0.4, 0.3
vehicle.spec_AdvancedDamageSystem.components.starterMotor.defect = true
vehicle.revealed.starterMotor = true
local nativePrice = 65000 - 4000 - 300
check(ADS_UsedVehicles.initializeVehicleFromHistory(vehicle, {pattern = "normal", seed = 42}), "ordinary first-load integration succeeds")
near(vehicle.damage, 0, "native damage is cleared after capturing its price")
check(vehicle.spec_AdvancedDamageSystem.consumables.motorOil.quality < 1, "native damage initializes materials before inverse pricing")
check(value(vehicle) > nativePrice, "young physical state is no longer depressed to fit vanilla resale deductions")
check(vehicle.spec_AdvancedDamageSystem.components.starterMotor.defect == false,
    "previous revealed defect does not bias newly generated healthy parts")

print("Vehicle appraisal: " .. assertions .. " assertions passed")

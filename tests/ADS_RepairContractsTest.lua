-- Repair contracts of other mods: generation, field service levels, quotes,
-- status, tampering, listeners and the warranty of a contract vehicle.
-- Run with a Lua 5.1+ host: dofile("tests/ADS_RepairContractsTest.lua")
local function equal(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", message, tostring(expected), tostring(actual)))
    end
end

math.clamp = function(value, minimum, maximum)
    return math.min(math.max(value, minimum), maximum)
end
AdvancedDamageSystem = {
    STATUS = {READY = "ready", INSPECTION = "inspection", MAINTENANCE = "maintenance", REPAIR = "repair", BROKEN = "broken"},
    INSPECTION_TYPES = {VISUAL = "visual", STANDARD = "standard", COMPLETE = "complete"},
    getVehicleCapability = function() return false end,
    sanitizeNumber = function(value, fallback, minimum, maximum)
        value = tonumber(value) or fallback or 0
        if minimum ~= nil then value = math.max(value, minimum) end
        if maximum ~= nil then value = math.min(value, maximum) end
        return value
    end
}
FarmManager = {SPECTATOR_FARM_ID = 0}
VehiclePropertyState = {OWNED = 1, LEASED = 3, MISSION = 4}
MathUtil = {round = function(n) return math.floor(n + 0.5) end}
Logging = {error = function(...) error(string.format(...)) end}
g_currentMission = {
    environment = {dayTime = 12 * 3600000, currentDay = 5, currentPeriod = 3, currentYear = 2027},
    getIsServer = function() return true end,
    addMoneyChange = function() error("a contract must never charge money") end
}
local scanners = {}
addModEventListener = function(listener) scanners[#scanners + 1] = listener end
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_VehiclePerformance.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/workshop/ADS_WorkshopState.lua")
dofile("scripts/core/ADS_Maintenance.lua")
dofile("scripts/core/ADS_Components.lua")
dofile("scripts/core/workshop/ADS_DealerWorkshop.lua")
dofile("scripts/core/workshop/ADS_MobileWorkshop.lua")
ADS_Components.getConfiguredVehiclePrice = function(v) return v:getPrice() end
ADS_Consumables.isConsumableApplicable = function(v, key)
    local spec = v.spec_AdvancedDamageSystem or v.spec_AdvancedDamageSystemImplement
    return spec ~= nil and spec.consumables[key] ~= nil
end
ADS_VehicleProfile = {getFluidCapacity = function() return 10 end}
local reinitialized = {}
ADS_VehicleState = {
    setTrackedOperatingTime = function(vehicle, operatingTime) vehicle.operatingTime = operatingTime end,
    raiseDirty = function() end
}
ADS_UsedVehicles = {
    isVehicleForSale = function() return false end,
    reinitializeVehicle = function(vehicle, options)
        options.hoursAtHistory = vehicle.operatingTime / 3600000
        reinitialized[#reinitialized + 1] = options
        if vehicle.busy then return false, nil, "BUSY" end
        return true
    end
}
dofile("scripts/core/workshop/ADS_RepairContracts.lua")

local RC, VP = ADS_RepairContracts, ADS_VehiclePerformance
local scanner = scanners[#scanners]
local serial = 0
local function makeVehicle(componentIds, consumables)
    serial = serial + 1
    local vehicle = {
        uniqueId = "contract" .. serial, isServer = true, propertyState = VehiclePropertyState.MISSION, age = 0,
        spec_AdvancedDamageSystem = {maintainability = 1, components = {}, adsDirtyFlag_breakdowns = 8,
            consumables = consumables or {}},
        getActiveBreakdowns = VP.getActiveBreakdowns,
        hasBreakdown = VP.hasBreakdown,
        addBreakdown = VP.addBreakdown,
        removeBreakdown = VP.removeBreakdown,
        getIsADSExcluded = function(self) return self.excluded == true end,
        raiseDirtyFlags = function() end,
        reconcileEffectLifecycle = function() end,
        getPrice = function() return 100000 end,
        operatingTime = 5 * 3600000,
        getOperatingTime = function(self) return self.operatingTime end,
        getOwnerFarmId = function() return 1 end
    }
    VP.initializeState(vehicle)
    -- The baseline the history writes: a known initial state.
    vehicle.spec_AdvancedDamageSystem.maintenanceLog = {{
        type = AdvancedDamageSystem.STATUS.INSPECTION, optionOne = "standard", isVisible = false,
        isCompleted = true, date = {day = 1, month = 3, year = 1},
        conditionData = {operatingHours = 5, condition = 0.7, service = 0.6,
            components = {brakeMechanisms = {resource = 0.5, stress = 0}},
            consumables = {motorOil = {level = 0.9, quality = 0.8}}, activeBreakdowns = {}}
    }}
    for _, componentId in ipairs(componentIds) do
        vehicle.spec_AdvancedDamageSystem.components[componentId] = {resource = 0.8, stress = 0,
            partType = AdvancedDamageSystem.PART_TYPES.OEM}
    end
    return vehicle
end
ADS_Components.getApplicableComponents = function(vehicle)
    local spec = vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
    local result = {}
    for componentId in pairs(spec ~= nil and spec.components or {}) do
        result[#result + 1] = ADS_Components.getComponentDefinition(componentId)
    end
    table.sort(result, function(a, b) return a.id < b.id end)
    return result
end
local function faultIds(vehicle)
    local ids = {}
    for _, fault in ipairs(RC.getContract(vehicle).faults or {}) do ids[#ids + 1] = fault.breakdownId end
    return table.concat(ids, ",")
end

-- ----------------------------------------------------------
--                    FIELD SERVICE LEVELS
-- ----------------------------------------------------------

local probe = makeVehicle({"brakeMechanisms", "threePointHitch", "cylinderPistonCranktrain", "starterMotor"})
equal(RC.getFieldService(probe, "brakeMechanisms", false), "player", "brakes need only a jack")
equal(RC.getFieldService(probe, "threePointHitch", false), "mobile", "the hitch needs the van's welder or crane")
equal(RC.getFieldService(probe, "cylinderPistonCranktrain", false), nil, "the crankshaft is workshop work")
equal(RC.getFieldService(probe, "starterMotor", true), "player", "a dead starter is swapped by hand")
local thresholds = RC.getFaultThresholds(probe, "STARTER_MOTOR_FAILURE")
equal(thresholds.noStart, 1, "a starter failure stops the engine when terminal")
thresholds = RC.getFaultThresholds(probe, "FINAL_REDUCTION_SET_FAILURE")
equal(thresholds.stop, 0.75, "the final drive locks the wheels from its seizure stage")

-- ----------------------------------------------------------
--                    BREAKDOWN CONTRACTS
-- ----------------------------------------------------------

local fieldParts = {"brakeMechanisms", "threePointHitch", "ptoClutch", "cylinderPistonCranktrain", "starterMotor",
    "engineWiringHarness"}
local vehicle = makeVehicle(fieldParts)
local ok, contractId = RC.prepareVehicle(vehicle, {kind = "breakdown", fieldService = "player", seed = 77, ref = "tc_1"})
equal(ok, true, "a field call-out is prepared")
equal(contractId, "rc77", "the contract id follows the seed")
equal(reinitialized[#reinitialized].seed, 77, "the history repeats the seed")
equal(reinitialized[#reinitialized].allowFailures, false, "the history adds no own failures")
local lifespan = ADS_Config.COMPONENTS.VEHICLE_LIFESPAN
local hours = reinitialized[#reinitialized].hoursAtHistory
assert(hours >= lifespan * 0.2 and hours <= lifespan * 0.6, "the history runs for 20-60 % of the lifespan")
equal(RC.getQuote(vehicle).operatingHours, hours, "the quote names the operating hours")
local exact = makeVehicle(fieldParts)
RC.prepareVehicle(exact, {kind = "repair", operatingHours = 42})
equal(exact.operatingTime, 42 * 3600000, "explicit operating hours")
equal(select(2, RC.prepareVehicle(makeVehicle(fieldParts), {kind = "repair", operatingHours = -1})),
    "invalidOperatingHours", "negative hours are refused")
local busyHours = makeVehicle(fieldParts)
busyHours.busy = true
RC.prepareVehicle(busyHours, {kind = "repair", operatingHours = 42})
equal(busyHours.operatingTime, 5 * 3600000, "a refused vehicle keeps its hours")
local contract = RC.getContract(vehicle)
equal(contract.fieldService, "player", "requested field service level")
equal(#contract.faults, 1, "one fault for a normal call-out")
local fault = contract.faults[1]
equal(RC.getFieldService(vehicle, fault.componentId, fault.progress >= 1), "player", "the player can fix it alone")
local breakdown = vehicle:getActiveBreakdowns()[fault.breakdownId]
equal(breakdown.isVisible, false, "faults are hidden until an inspection")
local faultThresholds = RC.getFaultThresholds(vehicle, fault.breakdownId)
assert(breakdown.breakdownProgress >= math.min(faultThresholds.critical, faultThresholds.noStart or 1),
    "the fault is at its critical stage")
equal(RC.isContractVehicle(vehicle), true, "contract is stored")
equal(RC.prepareVehicle(vehicle, {kind = "repair"}), false, "one contract per vehicle")

-- Another farm's vehicle: nothing is known before the first inspection.
local baseline = ADS_Maintenance.getBaselineLogEntry(vehicle)
equal(baseline.unknownHistory, true, "the baseline is marked unknown")
equal(baseline.conditionData.operatingHours, 5, "the log anchor stays")
equal(next(baseline.conditionData.components), nil, "no component readings")
equal(baseline.conditionData.condition, nil, "no condition reading")
local confirmed = ADS_Maintenance.getConfirmedData(vehicle)
equal(confirmed.hasInspection, false, "no known inspection")
equal(next(confirmed.items.components), nil, "no component statuses")
equal(next(confirmed.items.consumables), nil, "no consumable statuses")
equal(ADS_Maintenance.getLastInspectionDate(vehicle), nil, "no inspection date (shown as never)")
local copy = ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(baseline))
equal(copy.unknownHistory, true, "the flag travels to clients")
equal(ADS_Utils.deserializeMaintenanceLogEntry(ADS_Utils.serializeMaintenanceLogEntry(
    {type = "inspection", conditionData = {}})).unknownHistory, false, "ordinary entries stay known")

local again = makeVehicle(fieldParts)
RC.prepareVehicle(again, {kind = "breakdown", fieldService = "player", seed = 77})
equal(faultIds(again), faultIds(vehicle), "the same seed gives the same fault")
equal(again:getActiveBreakdowns()[fault.breakdownId].breakdownProgress, breakdown.breakdownProgress,
    "the same seed gives the same progress")

for seed = 1, 25 do
    local mobileVehicle = makeVehicle(fieldParts)
    equal(RC.prepareVehicle(mobileVehicle, {kind = "breakdown", fieldService = "mobile", seed = seed}), true,
        "a mobile call-out is prepared")
    local mobileFault = RC.getContract(mobileVehicle).faults[1]
    equal(RC.getFieldService(mobileVehicle, mobileFault.componentId, mobileFault.progress >= 1), "mobile",
        "a mobile call-out needs the van")
    local playerVehicle = makeVehicle(fieldParts)
    RC.prepareVehicle(playerVehicle, {kind = "breakdown", fieldService = "player", seed = seed, severity = 3})
    for _, playerFault in ipairs(RC.getContract(playerVehicle).faults) do
        equal(RC.getFieldService(playerVehicle, playerFault.componentId, playerFault.progress >= 1), "player",
            "every fault of a player call-out is player work")
        assert(playerFault.componentId ~= "cylinderPistonCranktrain", "never workshop work in the field")
    end
end

-- Some call-outs do not start; the no-start fault then blocks the engine.
local noStartSeen = false
for seed = 100, 160 do
    local candidate = makeVehicle({"starterMotor", "engineWiringHarness"})
    if RC.prepareVehicle(candidate, {kind = "breakdown", fieldService = "player", seed = seed}) then
        local planned = RC.getContract(candidate).faults[1]
        if planned.noStart then
            noStartSeen = true
            equal(RC.isOperational(candidate), false, "a no-start fault stops the vehicle")
        end
    end
end
equal(noStartSeen, true, "the engine sometimes does not start")

equal(RC.prepareVehicle(makeVehicle({"cylinderPistonCranktrain"}), {kind = "breakdown", fieldService = "player"}),
    false, "no field fault on a vehicle with workshop work only")

-- ----------------------------------------------------------
--                      REPAIR CONTRACTS
-- ----------------------------------------------------------

for seed = 1, 20 do
    local repairVehicle = makeVehicle(fieldParts)
    equal(RC.prepareVehicle(repairVehicle, {kind = "repair", severity = 3, seed = seed}), true, "repair prepared")
    local faults = RC.getContract(repairVehicle).faults
    assert(#faults >= 2 and #faults <= 3, "severity 3 brings two or three faults")
    for _, repairFault in ipairs(faults) do
        local marks = RC.getFaultThresholds(repairVehicle, repairFault.breakdownId)
        assert(repairFault.progress < math.min(marks.noStart or 1, marks.stop or 1), "the vehicle stays drivable")
    end
    equal(RC.isOperational(repairVehicle), true, "a workshop contract vehicle drives to the workshop")
end
local capped = makeVehicle(fieldParts)
RC.prepareVehicle(capped, {kind = "repair", severity = 3, maxFaults = 1, seed = 5})
equal(#RC.getContract(capped).faults, 1, "maxFaults caps the count")

-- ----------------------------------------------------------
--                     QUOTE AND WARRANTY
-- ----------------------------------------------------------

local quote = RC.getQuote(vehicle)
equal(quote.workshopType, "MOBILE", "a call-out is priced at the mobile workshop")
equal(quote.items[1].id, "inspection", "hidden faults are found by an inspection first")
equal(quote.items[2].id, fault.id, "the fault is priced")
assert(quote.marketPrice > quote.items[2].price, "the call-out fee is part of the estimate")
equal(quote.price % 10, 0, "the estimate is rounded")
equal(quote.ref, "tc_1", "the other mod's reference")
quote.items[1].price = -1
assert(RC.getQuote(vehicle).items[1].price >= 0, "quotes are copies")
local repairQuote = RC.getQuote(capped)

-- Tools per item and the smallest set: brakes are repaired with a jack, the
-- alternator is repaired on a lathe but swapped by hand.
local function toolText(tools) return table.concat(tools, ",") end
local tooled = makeVehicle({"brakeMechanisms", "alternator"})
equal(RC.prepareVehicle(tooled, {kind = "repair", severity = 3, seed = 3}), true, "two-fault repair prepared")
local tooledQuote = RC.getQuote(tooled)
equal(#tooledQuote.items, 3, "inspection and two faults")
equal(toolText(tooledQuote.items[1].tools), "", "the inspection needs hand tools only")
for _, item in ipairs(tooledQuote.items) do
    if item.componentId == "alternator" then
        equal(toolText(item.tools), "machining", "the priced alternator repair needs a lathe")
        equal(#item.toolOptions, 2, "repair or replacement")
        equal(toolText(item.minTools), "", "a replacement needs hand tools only")
    elseif item.componentId == "brakeMechanisms" then
        equal(toolText(item.tools), "jack", "brakes need a jack")
        equal(toolText(item.minTools), "jack", "no lighter way for the brakes")
    end
end
equal(toolText(tooledQuote.toolList), "jack,machining", "tools of the priced work")
equal(toolText(tooledQuote.minTools), "jack", "the smallest set clears both faults")
equal(tooledQuote.serviceLevel, "player", "the player can do it all")

-- The farm's own tools: a tool box, an own mobile workshop, the building
-- with its bought equipment. Each job fits one place.
local farmToolBox, farmSites, farmEquipment = false, {}, {}
ADS_PlayerWorkshop = {isToolBox = function(object) return object.isToolBox == true end}
ADS_OwnWorkshop = {
    getRecord = function() return {} end,
    getEquipmentTools = function() return farmEquipment end
}
ADS_Workshop.getSites = function()
    local sites = {}
    for _, siteType in ipairs(farmSites) do
        sites[#sites + 1] = {owner = {getOwnerFarmId = function() return 1 end}, point = {siteType = siteType}}
    end
    return sites
end
ADS_Workshop.getSiteType = function(owner, point) return point.siteType end
g_currentMission.vehicles = {{isToolBox = true, getOwnerFarmId = function() return farmToolBox and 1 or 2 end}}
equal(#RC.getFarmTools(1).places, 0, "a farm without a tool box or workshop has no place")
local check = RC.checkFarmTools(tooled)
equal(check.canDo, false, "nothing to work with")
equal(toolText(check.missing), "jack", "a jack is all the farm lacks")
equal(check.plan.canDo, false, "the plan subcontracts what the farm cannot do")
local subcontracted = 0
for _, item in ipairs(tooledQuote.items) do
    if item.kind == "fault" then subcontracted = subcontracted + item.price end
end
assert(math.abs(check.plan.subcontractCost - subcontracted) < 0.01, "faults at the reference workshop's price")
farmToolBox = true
local farm = RC.getFarmTools(1)
equal(farm.places[1].id, "player", "the tool box is the player's place")
equal(toolText(farm.tools), "jack,scanner", "the tool box tools")
check = RC.checkFarmTools(tooled, 1)
equal(check.canDo, true, "the tool box clears brakes and a swapped alternator")
for _, item in ipairs(check.items) do
    if item.id == "ALTERNATOR_FAILURE" then
        equal(item.operation, "replacement", "the alternator is swapped by hand")
        equal(item.place, "player", "by the player")
        -- Every option is judged: the repair needs a lathe the farm lacks.
        local repairOption, replaceOption = item.options[1], item.options[2]
        equal(repairOption.operation, "repair", "the repair option is listed")
        equal(repairOption.canDo, false, "no lathe, no repair")
        equal(toolText(repairOption.missing), "machining", "the repair still needs a lathe")
        equal(replaceOption.canDo, true, "the replacement is doable")
    end
end
-- Costs per option (A2): a repair is labor only, a replacement adds the part.
for _, item in ipairs(tooledQuote.items) do
    if item.componentId == "alternator" then
        equal(item.toolOptions[1].partsCost, 0, "a repair needs no part")
        assert(item.toolOptions[2].partsCost > 0, "a replacement costs the part")
        assert(item.toolOptions[1].laborHours > 0 and item.toolOptions[2].laborHours > 0, "labor per option")
    end
end
-- The farm's cheapest plan (A3): no subcontracting, the alternator part paid.
equal(check.plan.canDo, true, "the farm can do it all")
equal(check.plan.subcontractCost, 0, "nothing subcontracted")
assert(check.plan.partsCost > 0, "the swapped alternator is paid")
assert(check.plan.laborHours > 0, "the plan has labor hours")
local hitchVehicle = makeVehicle({"threePointHitch"})
RC.prepareVehicle(hitchVehicle, {kind = "repair", seed = 8})
equal(RC.checkFarmTools(hitchVehicle, 1).canDo, false, "the hitch needs more than a tool box")
farmSites = {AdvancedDamageSystem.WORKSHOP.OWN_MOBILE}
equal(RC.checkFarmTools(hitchVehicle, 1).canDo, true, "an own mobile workshop welds the hitch")
farmSites = {AdvancedDamageSystem.WORKSHOP.OWN}
farmEquipment = {lift = true}
farm = RC.getFarmTools(1)
equal(toolText(farm.places[2].tools), "jack,lift,scanner", "the building adds its bought equipment")

local heavy = makeVehicle({"cylinderPistonCranktrain"})
RC.prepareVehicle(heavy, {kind = "repair", seed = 4})
equal(RC.getQuote(heavy).serviceLevel, "workshop", "a crankshaft needs a workshop")
equal(toolText(RC.getQuote(heavy).minTools), "heavyCrane", "a replacement avoids the lathe")
equal(repairQuote.workshopType, "DEALER", "a workshop repair is priced at the dealer")
assert(repairQuote.laborHours > 0 and repairQuote.marketPrice > 0, "labor and price are estimated")
equal(ADS_Warranty.getRecord(capped).initialized, true, "the warranty record is settled")
equal(ADS_Warranty.getRecord(capped).factory, nil, "a contract vehicle has no factory warranty")
ADS_Warranty.refresh(capped)
equal(ADS_Warranty.getRecord(capped).factory, nil, "the warranty scan does not restore it")

-- ----------------------------------------------------------
--                    STATUS AND TAMPERING
-- ----------------------------------------------------------

local status = RC.getStatus(vehicle)
equal(status.state, "open", "a fresh contract is open")
equal(status.items[1].done, false, "the fault is not fixed yet")
local events = {}
RC.registerListener("test", function(v, s) events[#events + 1] = v.uniqueId .. ":" .. s.state end)
ADS_Main = {vehicles = {[vehicle.uniqueId] = vehicle}}
RC.processServer()
equal(#events, 0, "the first pass only records the status")
vehicle:removeBreakdown(fault.breakdownId)
equal(RC.getStatus(vehicle).state, "done", "the contract is done once the fault is gone")
scanner:update(ADS_Config.REPAIR_CONTRACTS.SCAN_INTERVAL)
equal(events[1], vehicle.uniqueId .. ":done", "listeners hear the status change")

local stripped = vehicle.spec_AdvancedDamageSystem.components.cylinderPistonCranktrain
local accepted = stripped.resource
stripped.resource = accepted - ADS_Config.REPAIR_CONTRACTS.TAMPER_TOLERANCE * 0.5
equal(RC.checkTampering(vehicle), false, "ordinary wear is tolerated")
stripped.resource = 0.1
local tampered, findings = RC.checkTampering(vehicle)
equal(tampered, true, "a swapped worn part is noticed")
equal(findings[1].id, "cylinderPistonCranktrain", "the stripped component is named")
equal(RC.getStatus(vehicle).state, "tampered", "tampering wins over done")
stripped.resource = accepted

-- Self-service swaps a part in two steps: the dismantled part takes the
-- breakdown with it, but the fault is fixed only once a new part is in.
local swapped = makeVehicle(fieldParts)
RC.prepareVehicle(swapped, {kind = "breakdown", fieldService = "player", seed = 77})
local swappedFault = RC.getContract(swapped).faults[1]
equal(ADS_Components.dismantleComponent(swapped, swappedFault.componentId), true, "the faulty part is dismantled")
equal(swapped:hasBreakdown(swappedFault.breakdownId), false, "the breakdown left with the part")
equal(RC.getStatus(swapped).items[1].done, false, "a dismantled component is not fixed")
equal(RC.getStatus(swapped).state, "tampered", "the missing part is still noticed")
equal(ADS_Components.replaceComponent(swapped, swappedFault.componentId, "OEM"), true, "a new part is installed")
equal(RC.getStatus(swapped).items[1].done, true, "the fault is fixed once a part is installed")
equal(RC.getStatus(swapped).state, "done", "the contract is done with the new part")

-- What was fitted: a used part reads as OEM once installed, so the contract keeps it.
equal(#RC.getFittedParts(vehicle), 0, "nothing fitted yet")
equal(ADS_Components.replaceComponent(vehicle, "cylinderPistonCranktrain", "USED"), true, "a used part fitted")
local fitted = RC.getFittedParts(vehicle)
equal(#fitted, 1, "the fitted part is listed")
equal(fitted[1].kind, "component", "a component part")
equal(fitted[1].id, "cylinderPistonCranktrain", "the component is named")
equal(fitted[1].partType, "USED", "the used tier is kept")
equal(fitted[1].used, true, "a used part is used")
equal(ADS_Components.replaceComponent(vehicle, "cylinderPistonCranktrain", "OEM"), true, "a new part fitted")
fitted = RC.getFittedParts(vehicle)
equal(#fitted, 1, "the last part fitted replaces the entry")
equal(fitted[1].partType, "OEM", "a new OEM part")
equal(fitted[1].used, false, "a new part is not used")
equal(ADS_Components.replaceComponent(vehicle, "cylinderPistonCranktrain", "OEM",
    {partState = {resource = 0.9, stress = 0.1, isUsed = true}}), true, "a part from another vehicle fitted")
equal(RC.getFittedParts(vehicle)[1].used, true, "a part taken out of a vehicle is used")
equal(ADS_Components.replaceComponent(probe, "starterMotor", "USED"), true, "a part fitted outside a contract")
equal(RC.getFittedParts(probe), nil, "no contract, no record")
stripped.resource = accepted
equal(RC.release(vehicle), true, "release clears the contract")
equal(RC.getStatus(vehicle), nil, "no status without a contract")

-- ----------------------------------------------------------
--                    MAINTENANCE CONTRACTS
-- ----------------------------------------------------------

local function freshConsumables()
    return {
        motorOil = {level = 0.95, quality = 0.97},
        transmissionHydraulicOil = {level = 0.95, quality = 0.97},
        coolant = {level = 0.95, quality = 0.97},
        oilFilter = {clogging = 0.01, installed = true},
        airFilter = {clogging = 0.01, permanentClogging = 0.0, installed = true},
        fuelFilter = {clogging = 0.01, installed = true},
        chassisLubrication = {level = 0.98},
        battery = {health = 0.99, installed = true, tier = "ORIGINAL"}
    }
end
local service = makeVehicle({"brakeMechanisms"}, freshConsumables())
equal(RC.prepareVehicle(service, {kind = "maintenance", severity = 2, seed = 9}), true, "service prepared")
contract = RC.getContract(service)
equal(#contract.consumables, 4, "severity 2 wears four consumables")
equal(contract.faults, nil, "a service has no faults")
equal(next(service:getActiveBreakdowns()), nil, "no breakdowns on a service vehicle")
for _, item in ipairs(contract.consumables) do
    assert(item.id ~= "battery", "the battery is worn only at severity 3")
end
equal(RC.getStatus(service).state, "open", "worn consumables are open")
equal(RC.checkFarmTools(service, 2).canDo, true, "a service needs hand tools only")
local P = ADS_Maintenance.PROCEDURE_TYPES
for _, item in ipairs(contract.consumables) do
    local state = service.spec_AdvancedDamageSystem.consumables[item.consumableId]
    if item.procedure == P.REPLACE_FLUID then
        state.quality, state.level = 1, 0.95
    elseif item.procedure == P.TOP_UP_FLUID then
        state.level = 0.95
    elseif item.procedure == P.LUBRICATE then
        state.level = 1
    else
        state.clogging, state.permanentClogging, state.health = 0, 0, 1
    end
end
equal(RC.getStatus(service).state, "done", "a serviced vehicle is done")

do
    local oldKey, drive, processing, unloading = "workUnitLubrication", "harvestDriveLubrication",
        "harvestProcessingLubrication", "harvestUnloadingLubrication"
    local consumables = freshConsumables()
    consumables[oldKey] = {level = 1}
    local harvester = makeVehicle({"brakeMechanisms"}, consumables)
    equal(RC.prepareVehicle(harvester, {kind = "maintenance", seed = 12,
        targets = {{consumable = oldKey}}}), true, "legacy harvester maintenance is accepted")
    equal(RC.getStatus(harvester).state, "open", "the legacy target needs grease")

    local originalApplicable = ADS_Consumables.isConsumableApplicable
    ADS_Consumables.isConsumableApplicable = function(target, key)
        return (target ~= harvester or key ~= oldKey) and originalApplicable(target, key)
    end
    harvester.spec_AdvancedDamageSystem.adsVehicleCapabilities = {
        workUnitLubricationEnabled = true, harvestProfile = {id = "grain"}
    }
    consumables[drive], consumables[processing] = {level = 1}, {level = 0.3}
    equal(RC.getStatus(harvester).state, "open", "a dry successor still requires service")
    consumables[processing].level = 1
    equal(RC.getStatus(harvester).state, "done", "the applicable successors fulfill the legacy contract")
    equal(RC.getQuote(harvester).items[1].consumableId, oldKey, "the old contract keeps its original quote")

    equal(RC.release(harvester), true, "release the migrated contract")
    local ok, reason = RC.prepareVehicle(harvester, {kind = "maintenance", seed = 13,
        targets = {{consumable = unloading}}})
    equal(ok, false, "the contract cannot target a missing unloader")
    equal(reason, "targetNotApplicable", "the new unloader is a known consumable")
    equal(RC.prepareVehicle(harvester, {kind = "maintenance", seed = 14,
        targets = {{consumable = drive}}}), true, "the drive can be targeted independently")
    equal(RC.getQuote(harvester).items[1].procedure, P.LUBRICATE, "the repair contract quotes lubrication")
    equal(consumables[processing].level, 1, "the contract leaves the neighboring group at its prior level")
    ADS_Consumables.isConsumableApplicable = originalApplicable
end

local oil = service.spec_AdvancedDamageSystem.consumables.motorOil
oil.level = 0.84
equal(RC.isConsumableServiced(service, "motorOil"), false, "fluid level must exceed 85 %")
oil.level, oil.quality = 0.9, 0.95
equal(RC.isConsumableServiced(service, "motorOil"), false, "fluid quality must exceed 95 %")
local battery = service.spec_AdvancedDamageSystem.consumables.battery
battery.installed = false
equal(RC.checkTampering(service), true, "a removed battery is noticed")
battery.installed = true
equal(RC.checkTampering(service), false, "a serviced vehicle is not tampered")
local oilFilter = service.spec_AdvancedDamageSystem.consumables.oilFilter
oilFilter.installed = false
tampered, findings = RC.checkTampering(service)
equal(tampered, true, "a removed field filter is noticed")
equal(findings[1].kind, "dismantled", "a missing filter is dismantled")
equal(findings[1].id, "oilFilter", "the missing filter is named")
oilFilter.installed = true

-- A clean filter swapped for a clogged one: compare with the accepted condition.
local filterTolerance = ADS_Config.REPAIR_CONTRACTS.FILTER_TAMPER_TOLERANCE
local swapId, swapAccepted
for _, id in ipairs({"oilFilter", "fuelFilter", "airFilter"}) do
    local accepted = RC.getContract(service).baseline.filters[id]
    if accepted ~= nil and accepted > filterTolerance + 0.1 and (swapAccepted == nil or accepted > swapAccepted) then
        swapId, swapAccepted = id, accepted
    end
end
assert(swapId ~= nil, "a filter arrived clean enough to swap")
local swapped = service.spec_AdvancedDamageSystem.consumables[swapId]
local savedClogging, savedPermanent = swapped.clogging, swapped.permanentClogging
swapped.clogging = 1 - swapAccepted + filterTolerance * 0.5
swapped.permanentClogging = swapped.permanentClogging ~= nil and 0 or nil
equal(RC.checkTampering(service), false, "a filter clogging by use is tolerated")
swapped.clogging = 1 - swapAccepted + filterTolerance + 0.1
tampered, findings = RC.checkTampering(service)
equal(tampered, true, "a clogged filter swapped in is noticed")
equal(findings[1].kind, "filter", "the swap is a filter finding")
equal(findings[1].id, swapId, "the swapped filter is named")
equal(findings[1].accepted, swapAccepted, "the finding carries the accepted condition")
-- A contract saved before filter conditions were recorded checks only what it holds.
local savedFilters = RC.getContract(service).baseline.filters
RC.getContract(service).baseline.filters = nil
equal(RC.checkTampering(service), false, "an old baseline has no filter conditions")
RC.getContract(service).baseline.filters = savedFilters
swapped.clogging, swapped.permanentClogging = savedClogging, savedPermanent
equal(RC.checkTampering(service), false, "the original filter is accepted again")

-- A cheaper battery fitted: listed with the tier it arrived with.
equal(#RC.getFittedParts(service), 0, "no tier changed yet")
battery.tier = "LIZARD"
fitted = RC.getFittedParts(service)
equal(#fitted, 1, "the changed tier is listed")
equal(fitted[1].kind, "consumable", "a consumable part")
equal(fitted[1].id, "battery", "the battery is named")
equal(fitted[1].tier, "LIZARD", "the tier fitted")
equal(fitted[1].acceptedTier, "ORIGINAL", "the tier it arrived with")
battery.tier = "ORIGINAL"
equal(RC.getQuote(service).workshopType, "DEALER", "a service is priced at the dealer")
equal(RC.getQuote(service).items[1].kind, "consumable", "a service quote lists consumables only")

-- ----------------------------------------------------------
--                   APPROVAL OF THE WORK (A1)
-- ----------------------------------------------------------

local P2 = ADS_Maintenance.PROCEDURE_TYPES
local locked = makeVehicle({"brakeMechanisms", "alternator"}, freshConsumables())
RC.prepareVehicle(locked, {kind = "repair", severity = 2, seed = 21})
equal(RC.getStage(locked), "inspection", "a new contract waits for the customer")
equal(RC.getStatus(locked).stage, "inspection", "the status names the stage")
equal(RC.isWorkLocked(locked), true, "work is locked")
local lockedFault = RC.getContract(locked).faults[1]
local refused = ADS_Maintenance.quoteProcedure(locked, {type = P2.REPAIR_COMPONENT,
    targetId = lockedFault.componentId}, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(refused.reason, "contractNotAuthorized", "no repair before the approval")
equal(refused.blockedByWorkshop, true, "shown as a workshop refusal")
locked.spec_AdvancedDamageSystem.consumables.motorOil.level = 1
local fullTopUp = ADS_Maintenance.quoteProcedure(locked, {type = P2.TOP_UP_FLUID,
    targetId = "motorOil"}, AdvancedDamageSystem.WORKSHOP.DEALER)
equal(fullTopUp.reason, "contractNotAuthorized", "the approval outranks the procedure's own refusal")
equal(fullTopUp.blockedByWorkshop, true, "and is shown as a workshop refusal")
local inspection = ADS_Maintenance.quoteProcedure(locked, {type = P2.INSPECTION,
    inspectionLevel = ADS_Maintenance.INSPECTION_LEVELS.BREAKDOWNS}, AdvancedDamageSystem.WORKSHOP.DEALER)
assert(inspection.reason ~= "contractNotAuthorized", "the inspection stays possible")
local lockedOil = locked.spec_AdvancedDamageSystem.consumables.motorOil
local oilLevel = lockedOil.level
equal(ADS_Consumables.addFluidVolume(locked, "motorOil", 1), 0, "no top-up by hand")
equal(lockedOil.level, oilLevel, "the oil level is untouched")
equal(ADS_Consumables.drainFluid(locked, "motorOil", 1), false, "no draining")
equal(ADS_Consumables.getPartInstallBlockReason(locked, "battery", {health = 1}),
    ADS_Consumables.PART_BLOCK_REASONS.CONTRACT_LOCKED, "no part swap")
equal(ADS_Consumables.addGrease(locked, {"chassisLubrication"}, 10), 0, "no greasing")
equal(RC.authorize(locked), true, "the customer approves")
equal(RC.getStage(locked), "authorized", "the work is approved")
equal(RC.isWorkLocked(locked), false, "work is open")
local allowed = ADS_Maintenance.quoteProcedure(locked, {type = P2.REPAIR_COMPONENT,
    targetId = lockedFault.componentId}, AdvancedDamageSystem.WORKSHOP.DEALER)
assert(allowed.reason ~= "contractNotAuthorized", "the repair is no longer refused for the approval")
ADS_WorkshopState.update(RC.STATE_MODULE, locked.uniqueId, function(data) data.stage = nil end)
equal(RC.getStage(locked), "authorized", "an older contract without a stage counts as approved")
g_currentMission.getIsServer = function() return false end
equal(select(2, RC.authorize(locked)), "notServer", "authorize is server only")
g_currentMission.getIsServer = function() return true end

-- ----------------------------------------------------------
--                          REFUSALS
-- ----------------------------------------------------------

equal(select(2, RC.prepareVehicle(makeVehicle(fieldParts), {kind = "tuning"})), "invalidKind", "unknown kind")
equal(select(2, RC.prepareVehicle(makeVehicle(fieldParts), {kind = "breakdown", fieldService = "dealer"})),
    "invalidFieldService", "unknown field service")
local busy = makeVehicle(fieldParts)
busy.busy = true
equal(select(2, RC.prepareVehicle(busy, {kind = "repair"})), "vehicleBusy", "a vehicle in service is refused")
local excluded = makeVehicle(fieldParts)
excluded.excluded = true
equal(select(2, RC.prepareVehicle(excluded, {kind = "repair"})), "adsExcluded", "excluded vehicle")
g_currentMission.getIsServer = function() return false end
equal(select(2, RC.prepareVehicle(makeVehicle(fieldParts), {kind = "repair"})), "notServer", "server only")

print("ADS_RepairContracts: generation, field service, quotes, status, tampering and listeners passed")

-- ----------------------------------------------------------
--                    SUPPORTED IMPLEMENTS
-- ----------------------------------------------------------

g_currentMission.getIsServer = function() return true end

equal(RC.getInfo().implements, true, "getInfo advertises implement support")
equal(RC.getInfo().version, 1, "API version remains 1")

local supportedImplements = {}
local origImplementState = ADS_ImplementState
ADS_ImplementState = {
    isSupportedImplement = function(vehicle)
        return vehicle ~= nil and supportedImplements[vehicle] == true
    end,
    isSupportedImplementProfile = function(cap)
        return type(cap) == "table" and cap.tillageProfile ~= nil and cap.tillageProfile ~= "none"
    end
}

local function makeImplement(componentIds, consumableKeys, options)
    local vehicle = makeVehicle(componentIds)
    vehicle.spec_AdvancedDamageSystemImplement = vehicle.spec_AdvancedDamageSystem
    vehicle.spec_AdvancedDamageSystem = nil
    vehicle.setOperatingTime = function(self, ms)
        self.operatingTime = ms
    end
    vehicle.getOperatingTime = function(self)
        return self.operatingTime
    end
    if consumableKeys ~= nil then
        local cons = {}
        for _, key in ipairs(consumableKeys) do
            cons[key] = {level = 1.0}
        end
        vehicle.spec_AdvancedDamageSystemImplement.consumables = cons
    end
    if options == nil or options.supported ~= false then
        supportedImplements[vehicle] = true
        vehicle.spec_AdvancedDamageSystemImplement.implementCapabilities = (options and options.capabilities) or {
            tillageProfile = (options and options.tillageProfile) or "plow",
            hasHydraulicCylinders = true,
            hasHydraulicLines = true,
            hasJointLubrication = true,
            hasRotatingSoilBearings = options and options.hasRotatingSoilBearings == true
        }
    end
    return vehicle
end

local origGetKind = ADS_Consumables.getConsumableKind
ADS_Consumables.getConsumableKind = function(key)
    if key == "implementFasteners" then
        return "fasteners"
    elseif key == "implementJointLubrication" or key == "implementBearingLubrication" then
        return "lubrication"
    end
    return origGetKind(key)
end

local unsupportedImpl = makeImplement({"plowShares"}, {"implementFasteners"}, {supported = false})
equal(RC.isSupportedVehicle(unsupportedImpl), false, "unsupported implement is reported unsupported")
equal(select(2, RC.prepareVehicle(unsupportedImpl, {kind = "repair"})), "invalidVehicle",
    "unsupported implement is refused")

local plow = makeImplement(
    {"plowShares", "implementHydraulicHoses", "implementHydraulicCylinders", "implementFrame"},
    {"implementJointLubrication", "implementFasteners"}
)
equal(RC.isSupportedVehicle(plow), true, "supported implement is reported supported")
equal(RC.getFieldService(plow, "plowShares", true), "player", "plow shares are hand-replaceable")
equal(RC.getFieldService(plow, "implementFrame", false), "mobile", "implement frame repair needs welding (mobile)")
equal(RC.getFieldService(plow, "implementFrame", true), nil, "terminal implement frame requires workshop")

local okImplBreakdown, implBreakdownId = RC.prepareVehicle(plow, {
    kind = "breakdown",
    fieldService = "player",
    seed = 201,
    ref = "tc_impl_1"
})
equal(okImplBreakdown, true, "implement breakdown contract is prepared")
equal(implBreakdownId, "rc201", "implement contract id follows seed")
assert(plow.operatingTime ~= 5 * 3600000 and plow.operatingTime > 0, "implement operating hours are updated")
local implFault = RC.getContract(plow).faults[1]
equal(RC.getFieldService(plow, implFault.componentId, implFault.progress >= 1), "player",
    "player implement call-out picks player-fixable fault")
local implQuote = RC.getQuote(plow)
equal(implQuote.workshopType, "MOBILE", "implement call-out quotes at mobile workshop")
equal(RC.getStatus(plow).state, "open", "implement contract starts open")
plow:removeBreakdown(implFault.breakdownId)
equal(RC.getStatus(plow).state, "done", "implement contract completes once fault is fixed")

-- Implement tampering uses spec_AdvancedDamageSystemImplement.components when spec_AdvancedDamageSystem is absent.
local implFrameState = plow.spec_AdvancedDamageSystemImplement.components.implementFrame
implFrameState.resource = implFrameState.resource - 0.30
local implTampered, implFindings = RC.checkTampering(plow)
equal(implTampered, true, "component tampering detected on implement")
equal(implFindings[1].kind, "component", "implement tampering reports component kind")
equal(implFindings[1].id, "implementFrame", "implement tampering identifies implementFrame")

-- Repair contract across discHarrow components.
local discHarrow = makeImplement(
    {"harrowDiscs", "implementToolBearings", "implementHydraulicCylinders", "implementHydraulicHoses", "implementFrame"},
    {"implementJointLubrication", "implementBearingLubrication", "implementFasteners"},
    {tillageProfile = "discHarrow", hasRotatingSoilBearings = true}
)
local okImplRepair = RC.prepareVehicle(discHarrow, {kind = "repair", severity = 3, seed = 202})
equal(okImplRepair, true, "implement repair contract is prepared")
equal(RC.isOperational(discHarrow), true, "implement repair stays operational")
equal(RC.getQuote(discHarrow).workshopType, "DEALER", "implement repair quotes at dealer")
assert(#RC.getContract(discHarrow).faults >= 1, "implement repair produces faults")

-- Maintenance contract with fasteners target + completion.
local implMaint = makeImplement(
    {"cultivatorTines", "implementFrame"},
    {"implementJointLubrication", "implementBearingLubrication", "implementFasteners"}
)
local okImplMaint = RC.prepareVehicle(implMaint, {
    kind = "maintenance",
    severity = 2,
    seed = 203,
    targets = {{consumable = "implementFasteners"}}
})
equal(okImplMaint, true, "implement maintenance with fasteners target is prepared")
local maintContract = RC.getContract(implMaint)
equal(#maintContract.consumables, 1, "only targeted fasteners consumable is listed")
equal(maintContract.consumables[1].procedure, ADS_Maintenance.PROCEDURE_TYPES.TIGHTEN_FASTENERS,
    "fasteners maintenance selects TIGHTEN_FASTENERS procedure")
equal(RC.isConsumableServiced(implMaint, "implementFasteners"), false, "loosened fasteners fail serviced check")
assert(implMaint.spec_AdvancedDamageSystemImplement.consumables.implementFasteners.level <= 0.45,
    "fasteners worn into configured maintenance band")
local maintQuote = RC.getQuote(implMaint)
equal(maintQuote.items[1].nameKey, "ads_fasteners_point_implement", "quote item uses implement fasteners l10n key")
implMaint.spec_AdvancedDamageSystemImplement.consumables.implementFasteners.level = 0.90
equal(RC.isConsumableServiced(implMaint, "implementFasteners"), true, "tightened fasteners meet serviced check")
equal(RC.getStatus(implMaint).state, "done", "implement maintenance finishes after tightening")

-- Random maintenance (no explicit targets) wears implement consumables cleanly.
local implRandomMaint = makeImplement(
    {"subsoilerShanks", "implementFrame"},
    {"implementJointLubrication", "implementFasteners"}
)
equal(RC.prepareVehicle(implRandomMaint, {kind = "maintenance", severity = 3, seed = 204}), true,
    "random implement maintenance is prepared")
assert(#RC.getContract(implRandomMaint).consumables >= 1, "random implement maintenance selects implement consumables")

ADS_Consumables.getConsumableKind = origGetKind
ADS_ImplementState = origImplementState

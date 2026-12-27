-- Parked leaks use the workshop clock, stain registry and vehicle-save hooks
-- with mock ground and a controllable mission calendar.
AdvancedDamageSystem = {}
dofile("scripts/ADS_Config.lua")
dofile("scripts/core/workshop/ADS_Workshop.lua")
dofile("scripts/core/ADS_Puddles.lua")
dofile("scripts/core/ADS_ParkedLeaks.lua")

local leaks, puddles = ADS_ParkedLeaks, ADS_Puddles
local hours = 12
g_currentMission = {environment = {currentDay = 0, dayTime = hours * 3600000}}
g_terrainNode = 100

local function near(actual, expected, message)
    assert(math.abs(actual - expected) < 0.000001, message .. ": " .. actual .. " ~= " .. expected)
end

local function makeVehicle()
    return {isServer = true, rootNode = {x = 0, y = 0, z = 0}, speed = 0,
        failures = {}, spec_AdvancedDamageSystem = {}, oilKey = "transmissionHydraulicOil",
        fluids = {coolant = 4, transmissionHydraulicOil = 12, hydraulicOil = 8},
        getIsMotorStarted = function(self) return self.started == true end,
        getLastSpeed = function(self) return self.speed end,
        isUnderService = function(self) return self.servicing == true end}
end

ADS_UsedVehicles = {isVehicleForSale = function(vehicle) return vehicle.forSale == true end}
ADS_VehiclePerformance = {getActiveBreakdowns = function(vehicle) return vehicle.failures end}
ADS_Consumables = {
    getHydraulicOilKey = function(vehicle) return vehicle.oilKey end,
    getFluidRoomLiters = function(vehicle, fluid) return 20 - vehicle.fluids[fluid], 20, vehicle.fluids[fluid] / 20 end,
    setFluidLevel = function(vehicle, fluid, level) vehicle.fluids[fluid] = level * 20; return true end
}
function getWorldTranslation(root) return root.x, root.y, root.z end
ADS_ServicePoints = {
    getPointOffset = function(_, point) return {point == "radiator" and 1 or -1, 1, 0} end,
    getOffsetPosition = function(vehicle, offset) return vehicle.rootNode.x + offset[1], offset[2], offset[3] end
}
ADS_FieldDrain = {
    getStainPlacement = function(x, _, z) return x, 0, z, 0, 1, 0, 200 end,
    getStainRadius = function(liters) return 0.07 + math.sqrt(liters) * 0.1 end
}

local function advance(vehicle, elapsed)
    hours = hours + elapsed
    g_currentMission.environment.currentDay = math.floor(hours / 24)
    g_currentMission.environment.dayTime = (hours % 24) * 3600000
    leaks.updateServer(vehicle)
end

local radiator, hose = "RADIATOR_FAILURE", "HYDRAULIC_HOSE_FAILURE"
local vehicle = makeVehicle()
vehicle.failures[radiator] = {breakdownProgress = 1}
vehicle.started = true
advance(vehicle, 2)
assert(#puddles.getServerPuddles() == 0, "the parked mechanic is inactive with the engine running")
vehicle.started = false
advance(vehicle, 0)
advance(vehicle, 0.25)
near(vehicle.fluids.coolant, 4, "the first part of parking accumulates drops before any stain appears")

local values = {}
local xml = {
    setValue = function(_, key, ...) values[key] = {...} end,
    getValue = function(_, key, default)
        if values[key] == nil then return default end
        return unpack(values[key])
    end
}
leaks.saveState(vehicle, xml, "vehicle")

-- Reload just before midnight. Keep the saved parking duration and
-- count one more second even if the calendar day is renumbered.
local env = g_currentMission.environment
for _, days in ipairs({{3, 4}, {3, 7}, {24, 13}}) do
    local parked = makeVehicle()
    parked.failures = vehicle.failures
    leaks.loadState(parked, xml, "vehicle")
    env.currentDay, env.currentMonotonicDay, env.dayTime = days[1], days[1], 86399000
    leaks.updateServer(parked)
    env.currentDay, env.currentMonotonicDay, env.dayTime = days[2], days[1] + 1, 0
    leaks.updateServer(parked)
    local source = parked.spec_AdvancedDamageSystem.parkedLeaks.sources[radiator]
    near(source.parkedHours * 3600, 901, "one second after fifteen saved minutes")
    near(parked.fluids.coolant, 4, "no early coolant loss")
    assert(#puddles.getServerPuddles() == 0, "parking delay is still in effect")
end
env.currentMonotonicDay = nil

local restored = makeVehicle()
restored.failures = vehicle.failures
leaks.loadState(restored, xml, "vehicle")
advance(restored, 4)
near(restored.fluids.coolant, 4, "the first visit after loading establishes its own clock")
advance(restored, 0.25)
local stain = assert(puddles.getServerPuddles()[1], "resumed parking reaches the thirty-minute delay")
near(stain.liters, 0.175, "the saved drops and new loss produce one stain")
near(restored.fluids.coolant, 4 - stain.liters, "the puddle volume matches the coolant debit")
assert(stain.key == "coolant" and stain.x == 1, "the stain forms below the radiator reference")
advance(restored, 0.25)
assert(#puddles.getServerPuddles() == 1, "successive drops grow the existing puddle")
near(stain.liters, 0.2625, "growth follows elapsed game time")

-- Washing or fading removes the old ID. Subsequent drips find the same spot
-- through geometry and form a new stain without losing the parking timer.
puddles.reset()
advance(restored, 0.25)
assert(#puddles.getServerPuddles() == 1 and puddles.getServerPuddles()[1].x == stain.x)
restored.rootNode.x = 3
advance(restored, 0)
advance(restored, 0.49)
assert(#puddles.getServerPuddles() == 1, "moving without the engine on also restarts the timer")
advance(restored, 0.02)
assert(#puddles.getServerPuddles() == 2, "the old stain stays where it was parked")
restored.failures[radiator] = nil
local coolant = restored.fluids.coolant
advance(restored, 2)
near(restored.fluids.coolant, coolant, "repair stops the parked loss")
restored.failures.HITCH_LIFT_CYLINDERS_FAILURE = {breakdownProgress = 1}
advance(restored, 2)
assert(restored.spec_AdvancedDamageSystem.parkedLeaks == nil, "internal cylinder leakage has no puddle")

puddles.reset()
vehicle = makeVehicle()
vehicle.oilKey = "hydraulicOil"
vehicle.failures[hose] = {breakdownProgress = 1}
advance(vehicle, 0)
advance(vehicle, 8)
stain = assert(puddles.getServerPuddles()[1], "sleep reaches the delayed leak")
near(stain.liters, 0.30, "the hose can only drain its residual volume while stopped")
near(vehicle.fluids.hydraulicOil, 7.70, "a separate circuit loses its own oil")
near(vehicle.fluids.transmissionHydraulicOil, 12, "the other circuit is untouched")
vehicle.rootNode.x = 5
advance(vehicle, 0)
advance(vehicle, 8)
near(vehicle.fluids.hydraulicOil, 7.70, "towing does not recharge a drained pressure line")
values = {}
leaks.saveState(vehicle, xml, "vehicle")
vehicle.spec_AdvancedDamageSystem.parkedLeaks = nil
leaks.loadState(vehicle, xml, "vehicle")
advance(vehicle, 0)
advance(vehicle, 8)
near(vehicle.fluids.hydraulicOil, 7.70, "the residual budget also survives a reload")
vehicle.started = true
advance(vehicle, 0)
vehicle.started = false
vehicle.oilKey = "transmissionHydraulicOil"
advance(vehicle, 0)
advance(vehicle, 2)
near(vehicle.fluids.transmissionHydraulicOil, 11.70, "a new pump run permits more loss from the relevant circuit")

vehicle = makeVehicle()
vehicle.fluids.coolant = 0.03
vehicle.failures[radiator] = {breakdownProgress = 1}
advance(vehicle, 0)
advance(vehicle, 2)
near(vehicle.fluids.coolant, 0, "a nearly empty system cannot spill more than it holds")

-- ==========================================================
--            IMPLEMENT HYDRAULIC PARKED LEAKS
-- ==========================================================

puddles.reset()
ADS_ServicePoints.getFindingOffset = function(_, componentId)
    if componentId == "implementHydraulicHoses" then return {-0.4, 0.7, 1.5} end
    if componentId == "implementHydraulicCylinders" then return {0.5, 0.8, -0.5} end
    return nil
end

local carrier = {started = false, getIsMotorStarted = function(self) return self.started == true end}
local supportedMap = {}
ADS_ImplementState = {
    isSupportedImplement = function(v) return supportedMap[v] == true end
}
local function makeImplement(supported)
    local impl = {
        isServer = true,
        rootNode = {x = 10, y = 0, z = 20},
        speed = 0,
        failures = {},
        rootVehicle = nil,
        spec_AdvancedDamageSystemImplement = {
            hitchContext = {}
        },
        getLastSpeed = function(self) return self.speed end,
        isUnderService = function(self) return self.servicing == true end,
        getRootVehicle = function(self) return self.rootVehicle or self end
    }
    supportedMap[impl] = supported
    return impl
end

local impl = makeImplement(true)
impl.failures.IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {breakdownProgress = 1}
advance(impl, 0)
advance(impl, 8)
local implStain = assert(puddles.getServerPuddles()[1], "parked implement with burst hose drops a hydraulicOil puddle")
assert(implStain.key == "hydraulicOil", "implement parked leak drops hydraulicOil")
near(implStain.x, 9.6, "implement parked stain uses finding offset")
near(implStain.liters, 0.25, "implement hose leak is capped at residualLiters = 0.25")

-- Towing the detached implement must not refill residual hydraulic line pressure.
impl.rootNode.x = 15
advance(impl, 0)
advance(impl, 8)
assert(#puddles.getServerPuddles() == 1, "towing detached implement does not create extra puddles once drained")
near(implStain.liters, 0.25, "towing detached implement does not recharge residual oil")

-- Save / load retains releasedLiters cap on implement.
values = {}
leaks.saveState(impl, xml, "impl")
impl.spec_AdvancedDamageSystemImplement.parkedLeaks = nil
leaks.loadState(impl, xml, "impl")
advance(impl, 0)
advance(impl, 8)
assert(#puddles.getServerPuddles() == 1, "reloaded implement remembers depleted residual oil budget")

-- Attaching to running carrier tractor clears parkedLeaks and recharges residual oil for next park.
impl.rootVehicle = carrier
impl.spec_AdvancedDamageSystemImplement.hitchContext.rootVehicle = carrier
carrier.started = true
advance(impl, 0)
assert(impl.spec_AdvancedDamageSystemImplement.parkedLeaks == nil, "running carrier tractor clears parked implement state")
carrier.started = false
impl.rootVehicle = impl
impl.spec_AdvancedDamageSystemImplement.hitchContext.rootVehicle = impl
impl.rootNode.x = 18
advance(impl, 0)
advance(impl, 8)
assert(#puddles.getServerPuddles() == 2, "next parking after tractor run forms a fresh puddle from recharged lines")
near(puddles.getServerPuddles()[2].liters, 0.25, "fresh puddle uses full 0.25 L residual budget")

-- Cylinder leak threshold (< 0.35 silent, >= 0.35 seeps up to 0.20 L)
puddles.reset()
local cylImpl = makeImplement(true)
cylImpl.failures.IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE = {breakdownProgress = 0.20}
advance(cylImpl, 0)
advance(cylImpl, 4)
assert(#puddles.getServerPuddles() == 0 and cylImpl.spec_AdvancedDamageSystemImplement.parkedLeaks == nil,
    "early cylinder failure below 0.35 does not seep on parking")
cylImpl.failures.IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE.breakdownProgress = 1.0
advance(cylImpl, 0)
advance(cylImpl, 8)
local cylStain = assert(puddles.getServerPuddles()[1], "severe cylinder seal failure leaks hydraulicOil while parked")
near(cylStain.x, 10.5, "cylinder stain uses cylinder finding offset")
near(cylStain.liters, 0.20, "cylinder leak is capped at residualLiters = 0.20")

-- Unsupported implement stays isolated even with failures table entries
puddles.reset()
local trailer = makeImplement(false)
trailer.failures.IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {breakdownProgress = 1.0}
advance(trailer, 0)
advance(trailer, 8)
assert(#puddles.getServerPuddles() == 0 and trailer.spec_AdvancedDamageSystemImplement.parkedLeaks == nil,
    "unsupported implement never forms parked leak puddles")



-- Own hydraulic supply and the gearbox can keep dripping past the shared
-- branch residual limit, and debit only their matching on-header tanks.
puddles.reset()
local header = makeImplement(true)
header.fluids = {gearOil = 4, hydraulicOil = 10}
header.failures.HEADER_DRIVE_FAILURE = {breakdownProgress = 1}
header.failures.IMPLEMENT_HYDRAULIC_HOSES_FAILURE = {breakdownProgress = 1}
ADS_Consumables.isConsumableApplicable = function(v, key) return v.fluids[key] ~= nil end
ADS_Consumables.headerUsesOwnHydraulicCircuit = function(v, component)
    return v == header and component == "implementHydraulicHoses"
end
local fluidSyncs = 0
ADS_Consumables.markImplementDirty = function() fluidSyncs = fluidSyncs + 1 end
advance(header, 0)
advance(header, 2)
near(header.fluids.gearOil, 3.76, "parked gearbox debit")
near(header.fluids.hydraulicOil, 9.5, "own reservoir is not capped to oil trapped in the disconnected hose")
assert(fluidSyncs == 2, "each parked fluid debit is queued for replication")
local totals = {}
for _, entry in ipairs(puddles.getServerPuddles()) do totals[entry.key] = entry.liters end
near(totals.gearOil, 0.24, "gear oil stain matches lost volume")
near(totals.hydraulicOil, 0.50, "hydraulic stain matches lost volume")
print("ADS_ParkedLeaksTest: PASS")

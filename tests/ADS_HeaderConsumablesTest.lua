-- Header resources are owned and serviced per implement. The fake clock and
-- typed stream isolate volume accounting and save/join lifecycle from FS25.
math.clamp = math.clamp or function(v, low, high) return math.max(low, math.min(high, v)) end
ADS_ImplementState = {isTractorFrontLoader = function() return false end}
AdvancedDamageSystem = {
    hasCVTTransmission = function() return false end,
    getIsElectricVehicle = function() return false end,
    getVehicleCapability = function() return false end
}
ADS_Components = {hasComponentSystem = function() return true end}
ADS_Headers = {getCombine = function(header) return header.combine end}
ADS_Hydraulic = {hasSeparateCircuit = function(vehicle) return vehicle.separate == true end,
    getWorkPressureRatio = function() return 0 end}
ADS_VehiclePerformance = {resolveEffect = function(vehicle, id) return vehicle.effects and vehicle.effects[id] end}

dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")

local M = ADS_Consumables
local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-8, tostring(actual) .. " ~= " .. tostring(expected))
end
local function header(profile)
    local vehicle = {isServer = true, effects = {}, dirty = 0, spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {header = profile}, adsDirtyFlag_consumables = 1, realOperatingTime = 7200000,
        operatingState = {headerDriveActive = false, headerHarvestLoad = 0, headerHydraulicMotion = 0}
    }}
    function vehicle:raiseDirtyFlags() self.dirty = self.dirty + 1 end
    M.initializeImplementState(vehicle)
    M.initializeImplementSyncState(vehicle)
    return vehicle, vehicle.spec_AdvancedDamageSystemImplement
end
local equipped = {gearOilLiters = 8, hydraulicOilLiters = 100, hasHydraulicFilter = true,
    hydraulicOilType = "utto", hasOwnHydraulicDrive = true, hydraulicLinesUseOwnCircuit = true,
    hasChains = true, hasJoints = true}
local vehicle, spec = header(equipped)
local gear, hydraulic, filter = spec.consumables.gearOil, spec.consumables.hydraulicOil, spec.consumables.hydraulicOilFilter
local plain = header({})
assert(M.isConsumableApplicable(plain, "implementBearingLubrication"))
assert(M.isConsumableApplicable(plain, "implementFasteners"))
for _, key in ipairs({"implementChainLubrication", "implementJointLubrication", "gearOil", "hydraulicOil", "hydraulicOilFilter"}) do
    assert(not M.isConsumableApplicable(plain, key), "plain header does not have " .. key)
    assert(M.isConsumableApplicable(vehicle, key), "equipped header has " .. key)
end
assert(M.getFluidServiceKey(vehicle, "transmissionHydraulicOil") == "hydraulicOil")
assert(M.getFluidServiceKey(vehicle, "hydraulicOil") == nil, "the UTTO tank rejects HVLP")
assert(M.getFluidMaterialKey(vehicle, "hydraulicOil") == "transmissionHydraulicOil")
assert(M.getFluidServiceKey(plain, "transmissionHydraulicOil") == nil, "a shared circuit has no header filler")
near(select(2, M.getFluidRoomLiters(vehicle, "gearOil")), 8)

ADS_TestLabDialog = {t = function(key) return key end}
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_TestLabTools.lua")
local lab = ADS_TestLabTools
local rows = {}
for _, row in ipairs(lab.rows(vehicle, "consumables")) do rows[row.id] = row end
assert(rows.gearOil and rows.hydraulicOil and rows.hydraulicOilFilter, "header fluids exposed in Test Lab")
assert(rows.transmissionHydraulicOil == nil, "no duplicate UTTO tank")
local function preview(key, state)
    return lab.previewConsumable(vehicle, key, state, lab.consumablePreviewContext(vehicle, key), true)
end
near(preview("gearOil", gear).reading, 1)
near(preview("hydraulicOil", {quality = 0.35, level = 1}).impacts.headerOilDeficit, 0.5)
near(preview("hydraulicOil", {quality = 1, level = 0.1}).impacts.headerOilDeficit, 0)

local operating = spec.operatingState
M.updateHeaderFluids(vehicle, 1000)
near(gear.quality, 1)
near(hydraulic.level, 1)
assert(vehicle.dirty == 0, "stationary healthy header sends no fluid deltas")

operating.headerDriveActive, operating.headerHarvestLoad = true, 0.5
vehicle.effects.IMPLEMENT_GEAR_OIL_LEAK_RATE = {value = 0.001}
vehicle.effects.IMPLEMENT_HYDRAULIC_LEAK_RATE = {value = 10, contributions = {
    {value = 4, source = {breakdownId = "IMPLEMENT_HYDRAULIC_HOSES_FAILURE"}},
    {value = 6, source = {breakdownId = "IMPLEMENT_HYDRAULIC_CYLINDERS_FAILURE"}}
}}
M.updateHeaderFluids(vehicle, 10000)
local service = ADS_Config.HEADER_SERVICE
near(gear.level, 1 - 0.01 / 8)
near(hydraulic.level, 1 - 4 * service.HYDRAULIC_LEAK_LOSS_PER_RATE * 0.85 * 10 / 100)
assert(gear.quality < 1 and hydraulic.quality < 1 and filter.clogging > 0)

-- The combine sees the shared cylinder leak even when its own oil is HVLP,
-- and ignores the header-fed line leak. Mounting on a trailer cannot debit it.
local function combine(separate)
    local host = {isServer = true, separate = separate, spec_AdvancedDamageSystem = {},
        getIsMotorStarted = function() return true end}
    M.initializeState(host)
    host.spec_AdvancedDamageSystem.dynamicMotorLoad = 0.5
    host.spec_AdvancedDamageSystem.transmissionTemperature = 70
    return host
end
for _, separate in ipairs({false, true}) do
    local host = combine(separate)
    local key = M.getHydraulicOilKey(host)
    local oil = M.getConsumableState(host, key)
    local update = separate and M.updateHydraulicConsumables or M.updateTransmissionHydraulicConsumables
    host.getAttachedImplements = function() return {{object = vehicle}} end
    vehicle.combine = nil
    oil.level = 1
    update(host, 1000)
    local unattached = oil.level
    vehicle.combine = host
    oil.level = 1
    update(host, 1000)
    assert(oil.level < unattached, "shared leak debits the correct combine reservoir")
    near(spec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE.rate, 6)
    assert(spec.effectRuntime.IMPLEMENT_HYDRAULIC_LEAK_RATE.circuit == key)
end
vehicle.combine = nil

-- A complete drain remains pending through a halfway refill, save and join.
assert(M.drainFluid(vehicle, "gearOil", nil, false))
assert(gear.manualReplacementPending)
assert(M.addFluidVolume(vehicle, "gearOil", 4, "PREMIUM") == 4)
assert(gear.manualReplacementPending and gear.tier == "PREMIUM")
assert(M.setConsumableInstalled(vehicle, "hydraulicOilFilter", false))
local values = {}
local xml = {setValue = function(_, k, v) values[k] = v end,
    getValue = function(_, k, default) if values[k] ~= nil then return values[k] end return default end}
M.saveImplementState(vehicle, xml, "test")
local restored, restoredSpec = header(equipped)
M.loadImplementState(restored, xml, "test")
near(restoredSpec.consumables.gearOil.level, 0.5)
assert(restoredSpec.consumables.gearOil.manualReplacementPending)
assert(not restoredSpec.consumables.hydraulicOilFilter.installed)
near(restoredSpec.consumables.hydraulicOil.level, hydraulic.level)

local entries, pos = {}, 0
for _, typename in ipairs({"Bool", "Float32", "UInt8"}) do
    _G["streamWrite" .. typename] = function(_, value)
        entries[#entries + 1] = {typename, value}
        return value
    end
    _G["streamRead" .. typename] = function()
        pos = pos + 1
        assert(entries[pos][1] == typename)
        return entries[pos][2]
    end
end
M.writeImplementStream(restored, 1)
local client, clientSpec = header(equipped)
client.isServer = false
M.readImplementStream(client, 1)
assert(pos == #entries)
assert(clientSpec.consumables.gearOil.tier == "PREMIUM")
assert(clientSpec.consumables.gearOil.manualReplacementPending)
assert(clientSpec.consumables.hydraulicOilFilter.installed == false)
assert(M.addFluidVolume(restored, "gearOil", 3, "LIZARD") == 3)
local replaced = restoredSpec.consumables.gearOil
assert(not replaced.manualReplacementPending and replaced.tier == "LIZARD")
near(replaced.lastReplacementOperatingHours, 2)

-- The first point reaching the service band determines the interruption.
local function minutesUntilService(load)
    equipped.flex = true
    local machine, machineSpec = header(equipped)
    local state = machineSpec.operatingState
    state.headerDriveActive, state.headerHarvestLoad, state.isMoving = true, load, load > 0
    for minute = 1, 360 do
        M.updateImplementLubricationPoints(machine, 60000, {})
        for _, key in ipairs(M.IMPLEMENT_LUBRICATION_KEYS) do
            if machineSpec.consumables[key].level <= 0.5 then return minute end
        end
    end
    return math.huge
end
for _, load in ipairs({0.50, 0.70, 0.85, 1}) do
    local minutes = minutesUntilService(load)
    assert(minutes >= 120 and minutes <= 180, "grease service interval in minutes: " .. tostring(minutes))
end
assert(minutesUntilService(0) > 180, "idle drive lasts longer than active harvesting")

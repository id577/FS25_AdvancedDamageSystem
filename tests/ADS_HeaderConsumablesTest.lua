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
    local vehicle = {isServer = true, effects = {}, dirty = 0, operatingTime = 0, spec_AdvancedDamageSystemImplement = {
        implementCapabilities = {header = profile}, adsDirtyFlag_consumables = 1,
        operatingState = {headerDriveActive = false, headerHarvestLoad = 0, headerHydraulicMotion = 0}
    }}
    function vehicle:getOperatingTime() return self.operatingTime end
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
local headerKeys = {"gearOil", "hydraulicOil", "hydraulicOilFilter"}
for _, key in ipairs(headerKeys) do
    assert(spec.consumables[key].lastReplacementOperatingHours == 0, key .. " starts at factory zero")
end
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
assert(M.getConsumableIcon(vehicle, "hydraulicOil") == "consumables/transmissionHydraulicOil.dds",
    "a UTTO header tank shows the UTTO icon")
assert(M.getConsumableIcon(nil, "hydraulicOil") == "consumables/hydraulicOil.dds")
assert(M.getConsumableIcon(vehicle, "implementChainLubrication") == "consumables/oilChain.dds",
    "header chains show the same oiler and chain as the service point")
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
for _, key in ipairs(headerKeys) do
    assert(values["test.consumables." .. key .. "#replacementHours"] == 0)
    values["test.consumables." .. key .. "#replacementHours"] = nil
end
local restored, restoredSpec = header(equipped)
M.loadImplementState(restored, xml, "test")
for _, key in ipairs(headerKeys) do
    assert(restoredSpec.consumables[key].lastReplacementOperatingHours == 0, key .. " legacy factory zero")
end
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
for _, key in ipairs(headerKeys) do
    assert(clientSpec.consumables[key].lastReplacementOperatingHours == 0, key .. " join factory zero")
end

-- A small level change alone must reach the client when it changes gameplay.
do
    dofile("scripts/core/ADS_ServicePoints.lua")
    local writeFloat = streamWriteFloat32
    streamWriteFloat32 = function(id, value) return writeFloat(id, ADS_Utils.toFloat32(value)) end
    local server, state = header(equipped)
    local flag = state.adsDirtyFlag_consumables
    bitAND = function(mask, bit) return mask == bit and bit or 0 end
    function server:raiseDirtyFlags(mask)
        assert(mask == flag)
        self.dirty = self.dirty + 1
    end
    local function checkClient(key, level)
        local received = clientSpec.consumables[key].level
        local fasteners = key == M.IMPLEMENT_FASTENERS_KEY
        local inspect = fasteners and ADS_ServicePoints.getFastenersCondition or ADS_ServicePoints.getLubricationCondition
        local full = fasteners and ADS_Config.SERVICE_POINTS.FASTENERS.FULL_LEVEL or M.LUBRICATION_LEVEL_FULL
        local maintenance = ADS_Config.MAINTENANCE
        assert(math.abs(received - level) < 1e-7)
        assert(inspect(received) == inspect(level))
        for _, threshold in ipairs({maintenance.CONSUMABLE_STATUS_NORMAL_CONDITION,
            maintenance.CONSUMABLE_STATUS_CRITICAL_CONDITION, maintenance.CONDITION_MONITOR.MIN_CONDITION,
            ADS_Config.AI_WORKER.SELF_SERVICE.LUBRICATION_LEVEL, full, 1}) do
            assert((received < threshold) == (level < threshold), key .. " threshold " .. threshold)
        end
        local serverViolation = M.getMaintenanceCondition(server, key, true).severity > 0
        assert((M.getMaintenanceCondition(client, key, true).severity > 0) == serverViolation)
        assert((received == 0) == (level == 0))
        assert((received > 0.85) == (level > 0.85))
    end
    local function transition(key, from, to, expected)
        local point = state.consumables[key]
        point.level = from
        M.initializeImplementSyncState(server)
        M.writeImplementStream(server, 1)
        M.readImplementStream(client, 1)
        checkClient(key, from)
        local count = server.dirty
        point.level = to
        assert(M.markDirty(server) == expected, key .. ": " .. from .. " -> " .. to)
        assert(not M.markImplementDirty(server), "unchanged level sent twice")
        assert(server.dirty == count + (expected and 1 or 0))
        M.writeImplementUpdateStream(server, 1, expected and flag or 0)
        M.readImplementUpdateStream(client, 1)
        assert(pos == #entries and point.level == to)
        checkClient(key, expected and to or from)
    end
    local function bothWays(key, a, b, expected)
        transition(key, a, b, expected)
        transition(key, b, a, expected)
    end
    local keys = {unpack(M.IMPLEMENT_LUBRICATION_KEYS)}
    keys[#keys + 1] = M.IMPLEMENT_FASTENERS_KEY
    local delta = 1e-9
    for _, key in ipairs(keys) do
        local full = key == M.IMPLEMENT_FASTENERS_KEY and 0.99 or 0.999
        bothWays(key, 0.502, 0.499, true)
        -- The refusal check ignores floating-point noise just below its limit.
        bothWays(key, 0.4 - 1e-10, 0.4, false)
        bothWays(key, 0.4 - 1e-10, 0.4 - delta, true)
        for _, limit in ipairs({0.4, 0.5, 0.65, 0.8, full, 1}) do
            bothWays(key, limit - delta, limit, true)
            if limit < 1 then
                bothWays(key, limit, limit + delta, limit == 0.5 or limit == 0.65)
            end
        end
        bothWays(key, 0, 0.0001, true)
        bothWays(key, 0.6501, 0.6502, false)
        bothWays(key, 0.85, 0.85 + delta, false)
        ADS_RepairContracts = {isContractVehicle = function(v) return v == server end}
        bothWays(key, 0.85, 0.85 + delta, true)
        ADS_RepairContracts = nil
    end
    local cfg = ADS_Config.SERVICE_POINTS.FASTENERS
    cfg.FULL_LEVEL = 0.97
    bothWays(M.IMPLEMENT_FASTENERS_KEY, 0.97 - delta, 0.97, true)
    bothWays(M.IMPLEMENT_FASTENERS_KEY, 0.9899, 0.99, false)
    cfg.FULL_LEVEL = 0.99
    local bands = ADS_Config.MAINTENANCE
    bands.CONSUMABLE_STATUS_NORMAL_CONDITION = 0.68
    bothWays("implementJointLubrication", 0.68, 0.68 + delta, true)
    bothWays("implementJointLubrication", 0.65, 0.65 + delta, false)
    bands.CONSUMABLE_STATUS_NORMAL_CONDITION = 0.65
    -- Both header tanks use the workshop's strict top-up limit, including on join.
    for _, key in ipairs({"gearOil", "hydraulicOil"}) do
        local oil = state.consumables[key]
        local limit = ADS_Config.CONSUMABLES.FLUID_TOP_UP_MAX_LEVEL
        for _, from in ipairs({limit, limit - delta}) do
            oil.level = from
            M.initializeImplementSyncState(server)
            M.writeImplementStream(server, 1)
            M.readImplementStream(client, 1)
            assert((clientSpec.consumables[key].level == limit) == (from == limit), key .. " exact limit")
            assert(M.canTopUpFluid(client, key) == (from < limit), key .. " join")
            oil.level = from == limit and limit - delta or limit
            assert(M.markDirty(server) and not M.markDirty(server))
            M.writeImplementUpdateStream(server, 1, flag)
            M.readImplementUpdateStream(client, 1)
            assert(pos == #entries and M.canTopUpFluid(client, key) == (oil.level < limit), key .. " update")
        end
    end
    streamWriteFloat32 = writeFloat
    local bearing = state.consumables.implementBearingLubrication
    bearing.level = 0.75
    M.initializeImplementSyncState(server)
    for i = 1, 6 do
        bearing.level = bearing.level - 0.0009
        assert(M.markImplementDirty(server) == (i == 6), "accumulate from last replicated level")
    end
    for i = 1, 300 do assert(not M.markImplementDirty(server)) end
    assert(not M.markImplementDirty(client) and client.dirty == 0)
end

restored.operatingTime = 7200000
assert(M.addFluidVolume(restored, "gearOil", 3, "LIZARD") == 3)
local replaced = restoredSpec.consumables.gearOil
assert(not replaced.manualReplacementPending and replaced.tier == "LIZARD")
near(replaced.lastReplacementOperatingHours, 2)
for _, key in ipairs({"hydraulicOil", "hydraulicOilFilter"}) do
    assert(M.replaceConsumable(restored, key, "ORIGINAL"))
    near(restoredSpec.consumables[key].lastReplacementOperatingHours, 2)
end
M.writeImplementUpdateStream(restored, 1, 1)
M.readImplementUpdateStream(client, 1)
assert(pos == #entries)
M.saveImplementState(restored, xml, "test")
M.loadImplementState(vehicle, xml, "test")
for _, key in ipairs(headerKeys) do
    near(clientSpec.consumables[key].lastReplacementOperatingHours, 2)
    near(spec.consumables[key].lastReplacementOperatingHours, 2)
end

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

-- Identical headers apart from the chain's job. Measure the chain point
-- directly so the bearing service interval cannot hide a change.
do
    local oldWeather = WeatherType
    WeatherType = {SUN = 1, RAIN = 2, SNOW = 3}
    local chainKey = "implementChainLubrication"
    local bearingKey = "implementBearingLubrication"
    local driveProfile = {hasChains = true, chainDrive = true}
    local function measureLoss(tool, load, options, stopped, moving)
        local data = tool.spec_AdvancedDamageSystemImplement
        local state = data.operatingState
        local chain, bearing = data.consumables[chainKey], data.consumables[bearingKey]
        local chainLevel, bearingLevel = chain.level, bearing.level
        state.headerDriveActive, state.isMoving, state.headerHarvestLoad = not stopped, moving ~= false, load
        M.updateImplementLubricationPoints(tool, 3600000, options)
        return chainLevel - chain.level, bearingLevel - bearing.level
    end
    local function loss(driveChain, load, options, stopped, moving)
        local tool = header({hasChains = true, chainDrive = driveChain})
        return measureLoss(tool, load, options, stopped, moving)
    end
    local rain = {weather = WeatherType.RAIN}
    local reference, dryLoss = 0.8, 0.1958
    for _, load in ipairs({0, 0.25, 0.5, reference, 1}) do
        local drive, bearing = loss(true, load)
        local feed, otherBearing = loss(false, load)
        near(drive, 0.119 + 0.096 * load)
        near(bearing, drive)
        near(otherBearing, bearing)
        if load < reference then assert(feed > 0 and feed < drive)
        elseif load > reference then assert(feed > drive)
        else near(feed, drive) end
        near(loss(false, load, rain), feed * 2.8)
    end
    for _, driveChain in ipairs({true, false}) do
        near(loss(driveChain, 1, nil, true, false), 0)
        near(loss(driveChain, 1, nil, true, true), 0.005)
        near(loss(driveChain, 0, {inactive = true, parkedMonths = 1, isUnderRoof = true}), 0.04)
    end

    -- Old grades must have no effect before the first refill, including in rain.
    local prefix = "legacy.consumables." .. chainKey
    values[prefix .. "#level"], values[prefix .. "#replacementHours"] = 0.75, 12.5
    for _, shares in ipairs({{1, 0, 0}, {0, 1, 0}, {0.2, 0.3, 0.5}}) do
        values[prefix .. "#greaseLizard"] = shares[1]
        values[prefix .. "#greaseOriginal"] = shares[2]
        values[prefix .. "#greasePremium"] = shares[3]
        for _, options in ipairs({{}, rain}) do
            local tool = header(driveProfile)
            M.loadImplementState(tool, xml, "legacy")
            local chain = M.getConsumableState(tool, chainKey)
            near(chain.level, 0.75)
            near(chain.lastReplacementOperatingHours, 12.5)
            near(measureLoss(tool, reference, options), options == rain and dryLoss * 2.8 or dryLoss)
        end
    end

    local refilled = header(driveProfile)
    local oldProfile = ADS_VehicleProfile
    ADS_VehicleProfile = {getGreaseMassTons = function(tool) return tool.massTons end}
    for _, sample in ipairs({{1, 24}, {8, 40}, {18, 60}, {50, 80}}) do
        refilled.massTons = sample[1]
        near(M.getChainOilCapacityMl(refilled), sample[2])
    end
    ADS_VehicleProfile = oldProfile
    refilled.operatingTime = 20 * 3600000
    M.loadImplementState(refilled, xml, "legacy")
    local chain = M.getConsumableState(refilled, chainKey)
    local expectedLevel = chain.level + 1 / M.getChainOilCapacityMl(refilled)
    g_currentMission = {adsInitialSetup = {vehicles = {[refilled] = {implementRuntimeMs = 100}}}}
    assert(M.addGrease(refilled, {chainKey}, 1, "LIZARD") == 0)
    assert(g_currentMission.adsInitialSetup.vehicles[refilled], "rejected service does not count")
    near(M.addChainOil(refilled, 1), 1)
    assert(not g_currentMission.adsInitialSetup.vehicles[refilled], "chain oil service blocks replay")
    g_currentMission = nil
    near(chain.level, expectedLevel)
    near(chain.lastReplacementOperatingHours, 12.5)
    near(measureLoss(refilled, reference, {}), dryLoss)
    expectedLevel = expectedLevel - dryLoss
    M.saveImplementState(refilled, xml, "refilled")
    local reloaded = header(driveProfile)
    M.loadImplementState(reloaded, xml, "refilled")
    local joined = header(driveProfile)
    joined.isServer = false
    local writeFloat = streamWriteFloat32
    streamWriteFloat32 = function(id, value) return writeFloat(id, ADS_Utils.toFloat32(value)) end
    M.writeImplementStream(reloaded, 1)
    streamWriteFloat32 = writeFloat
    M.readImplementStream(joined, 1)
    assert(pos == #entries)
    for _, tool in ipairs({reloaded, joined}) do
        local state = M.getConsumableState(tool, chainKey)
        assert(math.abs(state.level - expectedLevel) < 1e-7)
        near(state.lastReplacementOperatingHours, 12.5)
    end

    -- An old workshop choice and a used machine's poor grease cannot change
    -- the chain rate. The same choice still affects a grease point.
    local used = header(driveProfile)
    assert(M.initializeFromHistory(used, {
        operatingHours = 40, servicePhase = 0.5, maturity = 1,
        pattern = {RECOMMENDED_GREASE_CHANCE = 0},
        random = function() return 1 end
    }))
    assert(M.getGreaseTier(used, bearingKey) == "LIZARD")
    local usedChain = M.getConsumableState(used, chainKey)
    near(usedChain.level, 0.675)
    near(usedChain.lastReplacementOperatingHours, 37.5)
    assert(usedChain.tier == nil and usedChain.greaseShares == nil)
    near(measureLoss(used, reference, {}), dryLoss)
    for _, grade in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
        assert(M.lubricatePoint(used, chainKey, grade))
        near(measureLoss(used, reference, {}), dryLoss)
    end

    local greaseTypes = ADS_Config.CONSUMABLES.GREASE_TYPES
    local premium = greaseTypes.PREMIUM
    greaseTypes.PREMIUM = {LOAD = 3, SPEED = 2, WATER = 0.1}
    local modifiedChain, modifiedBearing = loss(true, reference, rain)
    greaseTypes.PREMIUM = premium
    near(modifiedChain, dryLoss * 2.8)
    assert(modifiedBearing > dryLoss, "bearing lubrication still responds to grease factors")
    WeatherType = oldWeather
end

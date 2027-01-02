-- Service remains on the mower in both vehicle specializations. Exercise the
-- same state mutation, persistence and replication used by the game.
math.clamp = function(value, low, high) return math.max(low, math.min(high, value)) end
ADS_ImplementState = {isTractorFrontLoader = function() return false end}
AdvancedDamageSystem = {
    hasCVTTransmission = function() return false end,
    getIsElectricVehicle = function() return false end,
    getVehicleCapability = function(vehicle, key)
        local spec = vehicle.spec_AdvancedDamageSystem
        return spec and spec.adsVehicleCapabilities and spec.adsVehicleCapabilities[key] or false
    end
}
ADS_Components = {hasComponentSystem = function() return true end}
ADS_Hydraulic = {hasSeparateCircuit = function() return false end, getWorkPressureRatio = function() return 0 end}
ADS_VehiclePerformance = {resolveEffect = function(vehicle, id) return vehicle.effects and vehicle.effects[id] end}
dofile("scripts/ADS_Config.lua")
dofile("scripts/ADS_Utils.lua")
dofile("scripts/core/ADS_Consumables.lua")
dofile("scripts/core/ADS_Mowers.lua")
ADS_Mowers.getActivity = function(vehicle)
    return vehicle.driveActive == true, vehicle.load or 0, vehicle.mergerActive == true, vehicle.mergerLoad or 0
end
dofile("scripts/core/ADS_Factors.lua")
dofile("scripts/core/ADS_ServicePoints.lua")
local C, P = ADS_Consumables, ADS_ServicePoints
local vehicleProfile = {kind = "disc", hasConditioner = true, hasJoints = true, gearOilLiters = 8, hasChains = true}
local intervals = ADS_Config.HEADER_SERVICE

local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-7, tostring(actual) .. " ~= " .. tostring(expected))
end

local function mower(powered, profile)
    local spec = {adsDirtyFlag_consumables = 1, operatingState = {isMoving = false}}
    local vehicle = {
        spec_mower = {}, isServer = true, rootNode = 1, effects = {}, dirty = 0,
        getOperatingTime = function() return 3600000 * 7 end,
        getLastSpeed = function() return 0 end,
        raiseDirtyFlags = function(self) self.dirty = self.dirty + 1 end
    }
    if powered then
        vehicle.spec_AdvancedDamageSystem = spec
        spec.adsVehicleCapabilities = {mower = profile, workUnitLubricationEnabled = profile ~= nil}
        C.initializeState(vehicle)
        C.initializeSyncState(vehicle)
    else
        vehicle.spec_AdvancedDamageSystemImplement = spec
        spec.implementCapabilities = {mower = profile}
        C.initializeImplementState(vehicle)
        C.initializeImplementSyncState(vehicle)
    end
    return vehicle, spec
end

-- Compare actual service intervals across all three entry points. One hour
-- stays above zero even with the least suitable grease at full throughput.
local function cuttingLoss(kind, grade, load, merger)
    local powered = kind == "powered"
    local bearing = powered and "workUnitLubrication" or "implementBearingLubrication"
    local vehicle, spec
    if kind == "header" then
        spec = {implementCapabilities = {header = {hasJoints = true}}, adsDirtyFlag_consumables = 1,
            operatingState = {headerDriveActive = true, headerHarvestLoad = load, headerHydraulicMotion = 0}}
        vehicle = {isServer = true, spec_AdvancedDamageSystemImplement = spec, raiseDirtyFlags = function() end}
        C.initializeImplementState(vehicle)
        C.initializeImplementSyncState(vehicle)
    else
        vehicle, spec = mower(powered, vehicleProfile)
        vehicle.driveActive, vehicle.load, vehicle.mergerActive = true, load, merger
    end
    spec.operatingState.isMoving = true
    assert(C.lubricatePoint(vehicle, bearing, grade))
    assert(C.lubricatePoint(vehicle, "implementJointLubrication", grade))
    local update = powered and C.updateLubricationPoints or C.updateImplementLubricationPoints
    update(vehicle, 3600000)
    return 1 - spec.consumables[bearing].level, 1 - spec.consumables.implementJointLubrication.level
end

for _, load in ipairs({0, 0.5, 1}) do
    local rate = 0.5 / intervals.GREASE_INTERVAL_HOURS
    for _, grade in ipairs({"LIZARD", "ORIGINAL", "PREMIUM"}) do
        local factors = ADS_Config.CONSUMABLES.GREASE_TYPES[grade]
        local headerLoss = cuttingLoss("header", grade, load)
        near(headerLoss, rate * (intervals.GREASE_ROTATION + 0.025
            + (intervals.GREASE_SPEED + intervals.GREASE_LOAD * load) * factors.SPEED))
        for _, kind in ipairs({"mounted", "powered"}) do
            local bearing, joint = cuttingLoss(kind, grade, load)
            near(bearing, headerLoss)
            near(joint, rate * (0.12 + (0.85 + 0.30 * load) * factors.LOAD))
            near(cuttingLoss(kind, grade, load, true), headerLoss + rate * 0.1)
        end
    end
end

-- A stop can leave the last crop sample in the processing window. Only
-- vibration and actual folding should still consume joint grease.
for _, powered in ipairs({false, true}) do
    local vehicle, spec = mower(powered, vehicleProfile)
    local joint = spec.consumables.implementJointLubrication
    local update = powered and C.updateLubricationPoints or C.updateImplementLubricationPoints
    local speed = 0
    vehicle.getLastSpeed = function() return speed end
    local function hourlyLoss(moving, load)
        speed = moving and 12 or 0
        spec.operatingState.isMoving = not powered and moving
        vehicle.load = load
        local before = joint.level
        update(vehicle, 3600000)
        return before - joint.level
    end
    vehicle.driveActive = true
    for _, load in ipairs({0.5, 0.75, 1}) do
        local hours = 0.5 / hourlyLoss(true, load)
        assert(hours >= 3 and hours <= 3.5, "factory joint grease interval: " .. hours)
    end
    near(hourlyLoss(false, 1), 0.012)
    near(hourlyLoss(false, 0), 0.012)
    if powered then
        vehicle.spec_foldable = {foldMoveDirection = -1}
    else
        spec.operatingState.hasHydraulicMotion = true
    end
    near(hourlyLoss(false, 0), 0.012 + 0.042)
    vehicle.driveActive = false
    near(hourlyLoss(false, 0), 0.042)
end

-- Switching off must clear both cached channels, even after a loaded pass.
for _, powered in ipairs({false, true}) do
    local vehicle, spec = mower(powered, vehicleProfile)
    local bearing = spec.consumables[powered and "workUnitLubrication" or "implementBearingLubrication"]
    local joint = spec.consumables.implementJointLubrication
    local update = powered and C.updateLubricationPoints or C.updateImplementLubricationPoints
    vehicle.driveActive, vehicle.load, spec.operatingState.isMoving = true, 1, true
    update(vehicle, 60000)
    local beforeBearing, beforeJoint = bearing.level, joint.level
    vehicle.driveActive = false
    update(vehicle, 3600000)
    near(beforeBearing - bearing.level, 0.025 * 0.5 / intervals.GREASE_INTERVAL_HOURS)
    near(beforeJoint - joint.level, 0.12 * 0.5 / intervals.GREASE_INTERVAL_HOURS)
end

local xmlValues = {}
local xml = {
    setValue = function(_, key, value) xmlValues[key] = value end,
    getValue = function(_, key, default)
        if xmlValues[key] ~= nil then return xmlValues[key] end
        return default
    end
}
local entries, position = {}, 0
for _, kind in ipairs({"Bool", "Float32", "UInt8"}) do
    _G["streamWrite" .. kind] = function(_, value)
        if kind == "Float32" then value = ADS_Utils.toFloat32(value) end
        entries[#entries + 1] = {kind, value}
        return value
    end
    _G["streamRead" .. kind] = function()
        position = position + 1
        assert(entries[position][1] == kind)
        return entries[position][2]
    end
end

for _, powered in ipairs({false, true}) do
    local vehicle, spec = mower(powered, vehicleProfile)
    local oil = C.getConsumableState(vehicle, "gearOil")
    local bearing = powered and "workUnitLubrication" or "implementBearingLubrication"
    assert(C.getFluidCapacity(vehicle, "gearOil") == 8 and oil.lastReplacementOperatingHours == 0)
    assert(C.getFluidServiceKey(vehicle, "gearOil") == "gearOil")
    for _, key in ipairs({bearing, "implementJointLubrication", "implementChainLubrication", "implementFasteners"}) do
        assert(C.isConsumableApplicable(vehicle, key), key)
    end
    if not powered then
        assert(not C.isConsumableApplicable(vehicle, "hydraulicOil"), "mower has no separate hydraulic reservoir")
    end

    local function step(dt, options)
        if powered then
            C.updateLubricationPoints(vehicle, dt, options)
            C.markDirty(vehicle)
        else
            C.updateImplementLubricationPoints(vehicle, dt, options)
            C.updateMowerDriveOil(vehicle, dt, options)
            C.updateImplementFasteners(vehicle, dt, options)
        end
    end

    step(1000)
    near(oil.quality, 1)
    near(oil.level, 1)
    near(spec.consumables[bearing].level, 1)
    near(spec.consumables.implementFasteners.level, 1)

    vehicle.driveActive, vehicle.load = true, 0.5
    local dt = intervals.GREASE_INTERVAL_HOURS * 3600000
    step(dt)
    local expectedLoss = intervals.GREASE_INTERVAL_HOURS * 0.85 / intervals.GEAR_OIL_INTERVAL_HOURS
    near(oil.quality, 1 - expectedLoss)
    near(oil.level, 1)
    -- Stationary with a residual crop sample. The drive still turns at speed.
    near(spec.consumables[bearing].level, 0.595)
    near(spec.consumables.implementJointLubrication.level, 0.97)
    assert(spec.consumables.implementChainLubrication.level < 1)
    assert(spec.consumables.implementFasteners.level < 1)

    local transmission = spec.consumables.transmissionHydraulicOil
    local transmissionLevel = transmission and transmission.level
    vehicle.effects.IMPLEMENT_GEAR_OIL_LEAK_RATE = {value = 0.01}
    step(10000)
    near(oil.level, 1 - 0.1 / 8)
    if transmission ~= nil then near(transmission.level, transmissionLevel) end
    local level = oil.level
    C.updateMowerDriveOil(vehicle, 10000, {inactive = true})
    near(oil.level, level)

    spec.factorFrame = {values = {gearOilLubricationDeficit = 0.6, workUnitLubricationDeficit = 0.5}}
    oil.level, oil.quality = 0.1, 1
    assert(C.getMaintenanceStressFactors(vehicle).gearOilLubricationDeficit == nil)
    oil.quality = 0.25
    local eligible = C.getMaintenanceStressFactors(vehicle).gearOilLubricationDeficit
    assert(eligible ~= nil, "aged oil still has service-related wear when the drive leaks")
    if powered then
        spec.consumables.workUnitLubrication.level = 0.2
        assert(C.getMaintenanceStressFactors(vehicle).workUnitLubricationDeficit == true)
    end

    vehicle.driveActive = false
    assert(C.tightenFasteners(vehicle))
    assert(spec.consumables.implementFasteners.lastReplacementOperatingHours == 7)
    assert(C.lubricatePoint(vehicle, "implementJointLubrication", "PREMIUM"))
    near(C.getGreaseShares(vehicle, {"implementJointLubrication"}).PREMIUM, 1)
    assert(C.drainFluid(vehicle, "gearOil", nil, false))
    assert(C.addFluidVolume(vehicle, "gearOil", 4, "LIZARD") == 4 and oil.manualReplacementPending)

    xmlValues = {}
    local restored = mower(powered, vehicleProfile)
    if powered then
        C.saveState(vehicle, xml, "v")
        C.loadState(restored, xml, "v")
    else
        C.saveImplementState(vehicle, xml, "v")
        C.loadImplementState(restored, xml, "v")
    end
    assert(xmlValues["v.consumables.gearOil#manualReplacementPending"])
    local restoredOil = C.getConsumableState(restored, "gearOil")
    near(restoredOil.level, 0.5)
    assert(restoredOil.manualReplacementPending and restoredOil.tier == "LIZARD")
    assert(C.getConsumableState(restored, "implementFasteners").lastReplacementOperatingHours == 7)

    entries, position = {}, 0
    local joining = mower(powered, vehicleProfile)
    joining.isServer = false
    if powered then C.writeStream(restored, 1); C.readStream(joining, 1)
    else C.writeImplementStream(restored, 1); C.readImplementStream(joining, 1) end
    assert(position == #entries)
    local joinedOil = C.getConsumableState(joining, "gearOil")
    near(joinedOil.level, 0.5)
    assert(joinedOil.manualReplacementPending and joinedOil.tier == "LIZARD")
    assert(C.getConsumableState(joining, "implementFasteners").lastReplacementOperatingHours == 7)
    assert(C.addFluidVolume(restored, "gearOil", 4, "LIZARD") == 4)
    assert(restoredOil.lastReplacementOperatingHours == 7 and not restoredOil.manualReplacementPending)

    vehicle.i3dMappings = {
        adsGearOilFill = {nodeId = 4}, adsGearOilDrain = {nodeId = 5},
        adsGreaseFrameJoints = {nodeId = 6}, adsGreaseToolBearings = {nodeId = 7},
        adsFasteners = {nodeId = 8}, adsImplementChainLubricationGrease = {nodeId = 9}
    }
    assert(P.getInspectionFluidOffset(vehicle, "gearOil", true).node == 4)
    assert(P.getDrainInteractionOffset(vehicle, "gearOil").node == 5)
    assert(P.getLubricationPointOffset(vehicle, "implementJointLubrication").node == 6)
    assert(P.getLubricationPointOffset(vehicle, bearing).node == 7)
    assert(P.getImplementFastenersOffset(vehicle).node == 8)
    assert(P.getLubricationPointOffset(vehicle, "implementChainLubrication").node == 9)
end

local simple = mower(false, {kind = "sickle"})
assert(C.isConsumableApplicable(simple, "implementBearingLubrication"))
for _, key in ipairs({"gearOil", "implementJointLubrication", "implementChainLubrication"}) do
    assert(not C.isConsumableApplicable(simple, key))
end
assert(P.getFluidAccessOffset(simple, "gearOil") == nil)
assert(P.getDrainInteractionOffset(simple, "gearOil") == nil)

-- Only running the conveyor ages its own HVLP. Tractor hydraulic faults stay
-- on the supply side even though the same mower has a second circuit.
local kddProfile = {kind = "disc", hasConditioner = true, hasMerger = true,
    gearOilLiters = 12, hasOwnHydraulicDrive = true, hydraulicOilLiters = 33,
    hydraulicOilType = "hvlp", hasHydraulicFilter = true}
local kdd, kddSpec = mower(false, kddProfile)
local hvlp = C.getConsumableState(kdd, "hydraulicOil")
local filter = C.getConsumableState(kdd, "hydraulicOilFilter")
assert(hvlp.lastReplacementOperatingHours == 0 and filter.lastReplacementOperatingHours == 0)
local oilKey, filterKey = C.getHydraulicOilKey(kdd)
assert(oilKey == "hydraulicOil" and filterKey == "hydraulicOilFilter")
assert(C.getFluidCapacity(kdd, oilKey) == 33)
assert(C.getFluidServiceKey(kdd, "transmissionHydraulicOil") == nil)
assert(C.getFluidServiceKey(kdd, "hydraulicOil") == "hydraulicOil")
kdd.driveActive, kdd.load = true, 0.5
kdd.effects.IMPLEMENT_HYDRAULIC_LEAK_RATE = {value = 10}
C.updateMowerDriveOil(kdd, 3600000)
near(hvlp.quality, 1)
near(hvlp.level, 1)
near(filter.clogging, 0)
kdd.mergerActive = true
C.updateMowerDriveOil(kdd, 3600000)
assert(hvlp.quality < 1 and filter.clogging > 0)
near(hvlp.level, 1)
do
    local idleLoss, idleClogging = 1 - hvlp.quality, filter.clogging
    local loaded, loadedSpec = mower(false, kddProfile)
    loaded.driveActive, loaded.load, loaded.mergerActive, loaded.mergerLoad = true, 0.5, true, 1
    C.updateMowerDriveOil(loaded, 3600000)
    local oils = loadedSpec.consumables
    near(1 - oils.hydraulicOil.quality, idleLoss * 1.25 / 0.45)
    near(oils.hydraulicOilFilter.clogging, idleClogging * 1.25 / 0.45)
    near(1 - kddSpec.consumables.gearOil.quality, 2 * (1 - oils.gearOil.quality))
end
kddSpec.factorFrame = {values = {mowerMergerHydraulicLubricationDeficit = 0.5}}
hvlp.level = 0.1
assert(C.getMaintenanceStressFactors(kdd).mowerMergerHydraulicLubricationDeficit == nil)
hvlp.quality = 0.2
assert(C.getMaintenanceStressFactors(kdd).mowerMergerHydraulicLubricationDeficit == true)
assert(C.setConsumableInstalled(kdd, filterKey, false))
assert(C.drainFluid(kdd, oilKey, nil, false))
assert(C.addFluidVolume(kdd, oilKey, 16.5, "PREMIUM") == 16.5)
xmlValues = {}
C.saveImplementState(kdd, xml, "kdd")
local restoredKdd = mower(false, kddProfile)
C.loadImplementState(restoredKdd, xml, "kdd")
local restoredHydraulic = C.getConsumableState(restoredKdd, oilKey)
near(restoredHydraulic.level, 0.5)
assert(restoredHydraulic.manualReplacementPending and restoredHydraulic.tier == "PREMIUM")
entries, position = {}, 0
local kddClient = mower(false, kddProfile)
C.writeImplementStream(restoredKdd, 1)
C.readImplementStream(kddClient, 1)
assert(position == #entries)
near(C.getConsumableState(kddClient, oilKey).level, 0.5)
assert(not C.getConsumableState(kddClient, filterKey).installed)
kdd.i3dMappings = {
    adsHydraulicOilFill = {nodeId = 10}, adsHydraulicOilDrain = {nodeId = 11}, adsHydraulicOilFilterBody = {nodeId = 12}
}
assert(P.getInspectionFluidOffset(kdd, oilKey, true).node == 10)
assert(P.getDrainInteractionOffset(kdd, oilKey).node == 11)
assert(P.getInspectionPointOffset(kdd, filterKey, true).node == 12)

-- A level change below the general tolerance still crosses the cutoff.
bitAND = function(mask, bit) return mask == bit and bit or 0 end
local dryLimit = ADS_Config.HYDRAULICS.SIMULATION.OIL.AERATION.DRY_LEVEL
hvlp.level = dryLimit + 0.000002
C.initializeImplementSyncState(kdd)
hvlp.level = dryLimit
assert(C.markImplementDirty(kdd))
entries, position = {}, 0
C.writeImplementUpdateStream(kdd, 1, kddSpec.adsDirtyFlag_consumables)
C.readImplementUpdateStream(kddClient, 1)
assert(position == #entries)
assert(ADS_Mowers.isMergerOilDry(C.getConsumableState(kddClient, oilKey).level))
hvlp.level = dryLimit + 0.000002
assert(C.markImplementDirty(kdd))
entries, position = {}, 0
C.writeImplementUpdateStream(kdd, 1, kddSpec.adsDirtyFlag_consumables)
C.readImplementUpdateStream(kddClient, 1)
assert(position == #entries)
assert(not ADS_Mowers.isMergerOilDry(C.getConsumableState(kddClient, oilKey).level))

-- BiG M 450 front arm and PTO offsets in the vehicle root frame, read from
-- the stock model. Verify the catalog markers use the moving front assembly.
local bigM = mower(true, vehicleProfile)
bigM.size = {width = 3.35, length = 8.6, height = 4.4}
bigM.i3dMappings = {frontArmMower = {nodeId = 20}, frontArmPtoRef = {nodeId = 21}}
ADS_VehicleProfile = {
    getObjectCatalogValue = function(_, path)
        if path == "servicePoints.implementJointLubricationNode" then return "frontArmMower" end
        if path == "servicePoints.implementBearingLubricationNode" then return "frontArmPtoRef" end
    end
}
local rootPositions = {[1] = {0, 0, 0}, [20] = {0, 0.6605, 2.792}, [21] = {0.0002, 1.0043, 3.229}}
localToLocal = function(from, to, x, y, z)
    local first, second = rootPositions[from], rootPositions[to]
    return x + first[1] - second[1], y + first[2] - second[2], z + first[3] - second[3]
end
localToWorld = function(from, x, y, z) return localToLocal(from, 1, x, y, z) end
local fill = P.getInspectionFluidOffset(bigM, "gearOil", true)
local drain = P.getDrainInteractionOffset(bigM, "gearOil")
local joints = P.getLubricationPointOffset(bigM, "implementJointLubrication")
assert(fill.node == 21 and drain.node == 21 and joints.node == 20)
assert(P.isDrainWithinReach(bigM, drain, 0, 0.9, 4.4))
assert(P.isLubricationPointWithinReach(bigM, "implementJointLubrication", 0, 0.9, 4.4))
assert(P.getLubricationPointOffset(bigM, "workUnitLubrication").node == 21)
assert(P.getImplementFastenersOffset(bigM).node == 21)

-- A model edit updates slots before the next simulated mowing pass.
local edited, editedSpec = mower(true, {kind = "disc", gearOilLiters = 0})
assert(C.getConsumableState(edited, "gearOil") == nil)
editedSpec.adsVehicleCapabilities.mower.gearOilLiters = 12
editedSpec.adsVehicleCapabilities.mower.hasJoints = true
assert(C.reconcileMowerService(edited))
assert(C.isConsumableApplicable(edited, "gearOil") and C.isConsumableApplicable(edited, "implementJointLubrication"))
assert(not C.reconcileMowerService(edited))
editedSpec.adsVehicleCapabilities.mower.gearOilLiters = 0
assert(C.reconcileMowerService(edited))
assert(editedSpec.consumables.gearOil == nil)
kddProfile.hasHydraulicFilter = false
C.normalizeImplementState(kdd)
assert(kddSpec.consumables.hydraulicOilFilter == nil)
assert(C.getConsumableState(kdd, filterKey) == nil)
assert(C.isConsumableApplicable(kdd, oilKey))

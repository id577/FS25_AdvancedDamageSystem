-- Offline tests of mowing geometry, area and crop accounting, work-mode
-- routing, throughput, and local mower interlocks.

math.clamp = function(value, min, max) return math.min(math.max(value, min), max) end
g_currentMission = {time = 100, getFruitPixelsToSqm = function() return 0.25 end}
MathUtil = {areaToHa = function(pixels, pixelToSqm) return pixels * pixelToSqm / 10000 end}
WorkAreaType = {MOWER = 1, AUXILIARY = 2}
Mower = {CLIENT_DM_UPDATE_RADIUS = 150}
g_i18n = {getText = function(_, key) return key end}
ADS_ImplementState = {getSimulationTime = function() return g_currentMission.time end}
ADS_Components = {getComponentDefinition = function(id) return {name = id} end}
ADS_VehiclePerformance = {resolveEffect = function(vehicle, id)
    local value = vehicle.effects[id]
    if value ~= nil then return {value = value} end
end}
ADS_Consumables = {getHydraulicOilKey = function(vehicle)
    assert(ADS_Mowers.getProfile(vehicle).hasOwnHydraulicDrive)
    return "hydraulicOil", "hydraulicOilFilter"
end}

local function xyz(x, y, z) return {x, y, z} end
function getWorldTranslation(node) return unpack(node) end
function setWorldTranslation(node, x, y, z) node[1], node[2], node[3] = x, y, z end
function localToLocal(node) return unpack(node) end
function createTransformGroup() return {} end
function link(parent, node) node.parent = parent end

dofile("scripts/ADS_Config.lua")
dofile("scripts/core/ADS_Mowers.lua")
local cfg = ADS_Config.COMPONENTS.MOWER

local function near(actual, expected)
    assert(math.abs(actual - expected) < 0.001, tostring(actual) .. " ~= " .. tostring(expected))
end

local function workArea(index, x1, x2, drop)
    return {
        index = index, type = WorkAreaType.MOWER, dropAreaIndex = drop, dropWindrow = true,
        start = xyz(x1, 0, 0), width = xyz(x2, 0.2, 0), height = xyz(x1, 0.1, 0.5),
        pickedUpLiters = 0, lastPickupLiters = 0, workWidth = math.abs(x2 - x1)
    }
end

local function mode(indices, name)
    local entries = {}
    for i, index in ipairs(indices) do
        entries[i] = {workAreaIndex = i, dropAreaIndex = index}
    end
    return {workAreas = entries, name = name}
end

local function makeMower(bigM, isServer)
    local workAreas = {workArea(1, -5, -1, bigM and 4 or 3)}
    if bigM then
        workAreas[2] = workArea(2, -1, 1, 5)
        workAreas[3] = workArea(3, 1, 5, 6)
    else
        workAreas[2] = workArea(2, 1, 5, 4)
    end
    local areas = {}
    for i, area in ipairs(workAreas) do areas[i] = area end
    for i = #workAreas + 1, bigM and 7 or 6 do
        areas[i] = {index = i, type = WorkAreaType.AUXILIARY, litersToDrop = 0}
    end

    local spec = {components = {}, isExcludedByPlayer = false}
    local profile = {kind = "disc", hasMerger = true, width = bigM and 10 or 8}
    local vehicle = {
        attachedTo = {turnedOn = true}, effects = {}, operatingTime = 0, turnedOn = true, rootNode = {}, calls = {},
        isServer = isServer, currentUpdateDistance = 0,
        getIsTurnedOn = function(self) return self.turnedOn end,
        getRawSpeedLimit = function() return 18 end,
        setIsTurnedOn = function(self, on) self.turnedOn = on end,
        spec_mower = {workAreas = workAreas, stoneLastState = 0},
        spec_workArea = {workAreas = areas},
        spec_workMode = {state = 1, workModes = bigM
            and {mode({4, 5, 6}, "$l10n_action_workMode_broad"), mode({7, 5, 7}), mode({7, 5, 6}), mode({4, 5, 7})}
            or {mode({3, 4}, "$l10n_action_workMode_broad"), mode({5, 6}), mode({5, 4}), mode({3, 6})}}
    }
    if bigM then
        spec.adsVehicleCapabilities = {mower = profile}
        vehicle.spec_AdvancedDamageSystem = spec
    else
        spec.implementCapabilities = {mower = profile}
        vehicle.spec_AdvancedDamageSystemImplement = spec
    end
    return vehicle, spec, profile
end

local function getNativeDrop(vehicle, area)
    return vehicle.spec_workArea.workAreas[area.dropAreaIndex]
end

local function nativeProcess(vehicle, area, dt, argument)
    assert(argument == "original argument")
    local x, _, z = getWorldTranslation(area.start)
    local widthX, _, widthZ = getWorldTranslation(area.width)
    local heightX, _, heightZ = getWorldTranslation(area.height)
    local size = math.abs((widthX - x) * (heightZ - z) - (widthZ - z) * (heightX - x))
    table.insert(vehicle.calls, {x, widthX, getWorldTranslation(area.height)})
    local pixels = size / g_currentMission:getFruitPixelsToSqm()
    local changedPixels = pixels * (vehicle.coverage or 1)
    local params = vehicle.spec_mower.workAreaParameters
    params.lastUsedAreasSum = params.lastUsedAreasSum + 1
    if changedPixels == 0 then return 0, 0 end

    params.lastUsedAreas = params.lastUsedAreas + (vehicle.mixedCrop and 2 or 1)
    params.lastStatsArea = params.lastStatsArea + pixels
    params.lastChangedArea = params.lastChangedArea + changedPixels
    local mass = changedPixels * g_currentMission:getFruitPixelsToSqm() * cfg.FULL_LOAD_LITERS_PER_SQM
    area.lastPickupLiters = mass * (vehicle.yield or 1)
    area.pickedUpLiters = area.lastPickupLiters
    local drop = ADS_Mowers.getDropArea(vehicle, getNativeDrop, area)
    drop.litersToDrop = drop.litersToDrop + area.pickedUpLiters
    return changedPixels, pixels
end

local function startWork(vehicle, time)
    vehicle.calls = {}
    vehicle.spec_mower.workAreaParameters = {
        lastUsedAreas = 0, lastUsedAreasSum = 0, lastChangedArea = 0, lastStatsArea = 0
    }
    g_currentMission.time = time
    for _, area in ipairs(vehicle.spec_mower.workAreas) do area.pickedUpLiters = 0 end
    for _, area in ipairs(vehicle.spec_workArea.workAreas) do area.litersToDrop = 0 end
end

local function process(vehicle, index)
    return ADS_Mowers.processArea(vehicle, nativeProcess, vehicle.spec_mower.workAreas[index], 100, "original argument")
end

local function setMode(vehicle, index)
    vehicle.spec_workMode.state = index
    for _, route in ipairs(vehicle.spec_workMode.workModes[index].workAreas) do
        vehicle.spec_workArea.workAreas[route.workAreaIndex].dropAreaIndex = route.dropAreaIndex
    end
end

-- The two surviving portions of one disc section retain their native depth,
-- combined yield, grass effect signal, and work area counters.
local mower, spec, profile = makeMower(false, true)
local left = mower.spec_mower.workAreas[1]
local originalStart = left.start
local leftFullArea = 4 * 0.5 / g_currentMission:getFruitPixelsToSqm()
mower.effects.MOWER_CUT_FAILURE = 0.24
startWork(mower, 100)
local changed, total = process(mower, 1)
near(changed, leftFullArea * (1 - cfg.STRIP_WIDTH_MIN))
near(total, changed)
near(mower.calls[1][1], -5)
near(mower.calls[1][2], -3 - 2 * cfg.STRIP_WIDTH_MIN)
near(mower.calls[2][1], -3 + 2 * cfg.STRIP_WIDTH_MIN)
near(mower.calls[2][2], -1)
near(mower.calls[2][3], mower.calls[2][1])
near(mower.calls[2][5], 0.5)
assert(left.start == originalStart and left.dropAreaIndex == 3)
local params = mower.spec_mower.workAreaParameters
assert(params.lastUsedAreasSum == 1 and params.lastUsedAreas == 1)
near(params.lastStatsArea, total)
near(params.lastChangedArea, changed)
near(left.pickedUpLiters, changed * 0.25 * cfg.FULL_LOAD_LITERS_PER_SQM)
near(mower.spec_workArea.workAreas[3].litersToDrop, left.pickedUpLiters)
near(process(mower, 2), leftFullArea)
assert(#mower.calls == 3)

mower.operatingTime = 8000
startWork(mower, 200)
near(process(mower, 1), leftFullArea)
mower.effects.MOWER_CUT_FAILURE = cfg.STRIP_THRESHOLD
startWork(mower, 300)
near(process(mower, 1), leftFullArea * (1 - cfg.STRIP_WIDTH_MIN))
local cutOk = pcall(ADS_Mowers.processArea, mower, function(_, area)
    assert(area.start ~= originalStart)
    error("native processing failure")
end, left, 100)
assert(not cutOk and left.start == originalStart)

mower.effects.IMPLEMENT_WORK_AREA_SKIP = 0.20
mower.effects.MOWER_CUT_FAILURE = nil
startWork(mower, 400)
near(process(mower, 1), leftFullArea * 0.8)
near(mower.calls[1][1], -4.2)
near(mower.calls[1][2], -1)
near(process(mower, 2), leftFullArea)

-- The same operating clock determines the cut on a nearby client. It cannot
-- command a server turn-off, and the native distance gate remains in place.
local client = makeMower(false, false)
client.effects.MOWER_CUT_FAILURE = 0.24
startWork(client, 9900)
near(process(client, 1), leftFullArea * (1 - cfg.STRIP_WIDTH_MIN))
assert(client.spec_mower.adsMowerState.sampleTime == nil)
client.currentUpdateDistance = 151
startWork(client, 10000)
local distantNativeCalls = 0
near(ADS_Mowers.processArea(client, function(_, area)
    assert(area == client.spec_mower.workAreas[1] and area.start[1] == -5)
    distantNativeCalls = distantNativeCalls + 1
    return 0, 0
end, client.spec_mower.workAreas[1], 100), 0)
assert(distantNativeCalls == 1)

-- Both stock layouts reroute only the left conveyor in a mode using it.
for _, isBigM in ipairs({false, true}) do
    local vehicle = makeMower(isBigM, true)
    local leftWing = vehicle.spec_mower.workAreas[1]
    local rightWing = vehicle.spec_mower.workAreas[isBigM and 3 or 2]
    local areas = vehicle.spec_workArea.workAreas
    local broadLeft = isBigM and 4 or 3
    local swathLeft = isBigM and 7 or 5
    local swathRight = isBigM and 7 or 6
    vehicle.effects.MOWER_MERGER_FAILURE = 0.5

    setMode(vehicle, 2)
    startWork(vehicle, 10100)
    process(vehicle, leftWing.index)
    process(vehicle, rightWing.index)
    assert(leftWing.dropAreaIndex == swathLeft and rightWing.dropAreaIndex == swathRight)
    near(areas[broadLeft].litersToDrop, leftWing.pickedUpLiters)
    near(areas[swathRight].litersToDrop, rightWing.pickedUpLiters)
    assert(ADS_Mowers.getDropArea(vehicle, getNativeDrop, leftWing) == areas[broadLeft])
    local dropOk = pcall(ADS_Mowers.getDropArea, vehicle, function(_, area)
        assert(area.dropAreaIndex == broadLeft)
        error("native drop lookup failure")
    end, leftWing)
    assert(not dropOk and leftWing.dropAreaIndex == swathLeft)
    local _, _, merger = ADS_Mowers.getActivity(vehicle)
    assert(merger)

    vehicle.operatingTime = 8000
    startWork(vehicle, 10200)
    process(vehicle, leftWing.index)
    near(areas[swathLeft].litersToDrop, leftWing.pickedUpLiters)
    near(areas[broadLeft].litersToDrop, 0)

    vehicle.effects.MOWER_MERGER_FAILURE = cfg.MERGER_CONTINUOUS_THRESHOLD
    vehicle.effects.MOWER_CUT_FAILURE = 1
    ADS_Config.COMPONENTS.MOWER_SKIPS_ENABLED = false
    startWork(vehicle, 10300)
    near(process(vehicle, leftWing.index), leftFullArea)
    near(areas[broadLeft].litersToDrop, leftWing.pickedUpLiters)
    ADS_Config.COMPONENTS.MOWER_SKIPS_ENABLED = true
    vehicle.effects.MOWER_CUT_FAILURE = nil

    setMode(vehicle, 4)
    startWork(vehicle, 10400)
    process(vehicle, leftWing.index)
    process(vehicle, rightWing.index)
    near(areas[broadLeft].litersToDrop, leftWing.pickedUpLiters)
    near(areas[swathRight].litersToDrop, rightWing.pickedUpLiters)

    setMode(vehicle, 1)
    startWork(vehicle, 10500)
    process(vehicle, leftWing.index)
    near(areas[broadLeft].litersToDrop, leftWing.pickedUpLiters)
    local _, _, wideMerger = ADS_Mowers.getActivity(vehicle)
    assert(not wideMerger)
end

-- Empty/dry conveyor oil and a missing fitted filter leave the mower working
-- while all merging wings bypass their conveyors. Both network roles apply
-- their local fluid snapshot to the same selected work mode.
local dryLevel = ADS_Config.HYDRAULICS.SIMULATION.OIL.AERATION.DRY_LEVEL
assert(ADS_Mowers.isMergerOilDry(dryLevel) and ADS_Mowers.isMergerOilDry(dryLevel + 0.00000001))
assert(not ADS_Mowers.isMergerOilDry(dryLevel + 0.00001))
for _, isServer in ipairs({true, false}) do
    local vehicle, mowerSpec, mowerProfile = makeMower(false, isServer)
    mowerProfile.hasOwnHydraulicDrive, mowerProfile.hasHydraulicFilter = true, true
    local oil = {level = 0}
    local filter = {installed = true}
    mowerSpec.consumables = {hydraulicOil = oil, hydraulicOilFilter = filter}
    local areas = vehicle.spec_workArea.workAreas

    local function runMode(time, expectedLeft, expectedRight, expectMerger)
        local state = vehicle.spec_workMode.state
        local nativeLeft, nativeRight = areas[1].dropAreaIndex, areas[2].dropAreaIndex
        startWork(vehicle, time)
        near(process(vehicle, 1), leftFullArea)
        near(process(vehicle, 2), leftFullArea)
        assert(ADS_Mowers.getDropArea(vehicle, getNativeDrop, areas[1]) == areas[expectedLeft])
        assert(ADS_Mowers.getDropArea(vehicle, getNativeDrop, areas[2]) == areas[expectedRight])
        assert(vehicle.spec_workMode.state == state)
        assert(areas[1].dropAreaIndex == nativeLeft and areas[2].dropAreaIndex == nativeRight)
        near(areas[expectedLeft].litersToDrop, areas[1].pickedUpLiters)
        near(areas[expectedRight].litersToDrop, areas[2].pickedUpLiters)
        local running, _, merging, mergerLoad = ADS_Mowers.getActivity(vehicle)
        assert(running and merging == expectMerger)
        assert((mergerLoad > 0) == (isServer and expectMerger))
    end

    for modeIndex = 1, 4 do
        setMode(vehicle, modeIndex)
        runMode(11000 + modeIndex, 3, 4, false)
    end
    setMode(vehicle, 2)
    oil.level = dryLevel + 0.00000001
    runMode(11200, 3, 4, false)
    oil.level = dryLevel + 0.001
    runMode(11300, 5, 6, true)
    filter.installed = false
    runMode(11400, 3, 4, false)
    mowerProfile.hasHydraulicFilter = false
    runMode(11450, 5, 6, true)
    mowerProfile.hasHydraulicFilter = true
    filter.installed = true
    runMode(11500, 5, 6, true)
    mowerSpec.components.mowerMerger = {installed = false}
    runMode(11600, 3, 4, false)
    mowerSpec.components.mowerMerger.installed = true
    runMode(11700, 5, 6, true)
    mowerProfile.hasOwnHydraulicDrive = false
    oil.level, filter.installed = 0, false
    runMode(11750, 5, 6, true)
end

local noConveyors, noConveyorsSpec = makeMower(true, true)
noConveyorsSpec.components.mowerMerger = {installed = false}
setMode(noConveyors, 2)
startWork(noConveyors, 11775)
for i = 1, 3 do process(noConveyors, i) end
local decksWithoutConveyors = noConveyors.spec_workArea.workAreas
for i = 1, 3 do
    assert(ADS_Mowers.getDropArea(noConveyors, getNativeDrop, decksWithoutConveyors[i]) == decksWithoutConveyors[i + 3])
end
near(decksWithoutConveyors[7].litersToDrop, 0)
local driveWithoutConveyors, _, mergingWithoutConveyors = ADS_Mowers.getActivity(noConveyors)
assert(driveWithoutConveyors and not mergingWithoutConveyors)

-- The native broad mode can appear later in an XML configuration. Unknown or
-- ambiguous mode names leave the selected work area routing intact.
local reordered = makeMower(false, true)
local modes = reordered.spec_workMode.workModes
modes[1], modes[3] = modes[3], modes[1]
local getText = g_i18n.getText
g_i18n.getText = function(_, key)
    if key == "action_workMode_broad" then return "Breitablage" end
    return key
end
modes[3].name = "Breitablage"
reordered.effects.MOWER_MERGER_FAILURE = 1
setMode(reordered, 2)
startWork(reordered, 11800)
process(reordered, 1)
process(reordered, 2)
local reorderedAreas = reordered.spec_workArea.workAreas
assert(ADS_Mowers.getDropArea(reordered, getNativeDrop, reorderedAreas[1]) == reorderedAreas[3])
assert(ADS_Mowers.getDropArea(reordered, getNativeDrop, reorderedAreas[2]) == reorderedAreas[6])

reordered.spec_workMode.workModes = {mode({3, 4}, "Custom"), mode({5, 6}, "Custom 2")}
setMode(reordered, 2)
startWork(reordered, 11900)
process(reordered, 1)
assert(ADS_Mowers.getDropArea(reordered, getNativeDrop, reorderedAreas[1]) == reorderedAreas[5])
reordered.spec_workMode.workModes = {mode({3, 4}, "Breitablage"), mode({5, 6}, "Breitablage")}
setMode(reordered, 2)
startWork(reordered, 12000)
process(reordered, 1)
assert(ADS_Mowers.getDropArea(reordered, getNativeDrop, reorderedAreas[1]) == reorderedAreas[5])
g_i18n.getText = getText

-- Rated flow includes all installed sections. Partial coverage, light grass
-- and a missing active wing reduce load. Mixed converters use actual cut area.
local function sampleLoad(areas, density, coverage, mixed, vehicle)
    vehicle = vehicle or makeMower(false, true)
    vehicle.yield, vehicle.coverage, vehicle.mixedCrop = density, coverage, mixed
    for i = 1, 25 do
        startWork(vehicle, 20000 + i * 100)
        for area = 1, areas do process(vehicle, area) end
    end
    local drive, load = ADS_Mowers.getActivity(vehicle)
    assert(drive and load <= 1)
    g_currentMission.time = g_currentMission.time + ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS + 1
    local idleDrive, idleLoad = ADS_Mowers.getActivity(vehicle)
    assert(idleDrive and idleLoad == 0)
    return load
end

near(sampleLoad(2, 1, 1), 1)
near(sampleLoad(1, 1, 1), 0.5)
near(sampleLoad(2, 0.5, 1), 0.5)
near(sampleLoad(2, 1, 0.5), 0.5)
near(sampleLoad(2, 0.1, 1, true), 1)

local function setAreaWidth(area, sx, wx, nativeWidth)
    area.start[1], area.width[1], area.height[1] = sx, wx, sx
    area.workWidth = nativeWidth
end

-- The combination's listed width includes a second implement. An absent
-- native width is recovered from the intact wing nodes before clipping.
local kdd, _, kddProfile = makeMower(false, true)
kddProfile.width = 9.4
local kddAreas = kdd.spec_mower.workAreas
setAreaWidth(kddAreas[1], 4.7, 1, 3.7)
setAreaWidth(kddAreas[2], -1, -4.7, 3.7)
near(sampleLoad(2, 1, 1, false, kdd), 1)
local gmd, _, gmdProfile = makeMower(false, true)
gmdProfile.width = 8.3
local gmdAreas = gmd.spec_mower.workAreas
setAreaWidth(gmdAreas[1], 4.3, 1.063868, -1)
setAreaWidth(gmdAreas[2], -1.063868, -4.3, nil)
gmd.effects.MOWER_CUT_FAILURE = cfg.STRIP_THRESHOLD
near(sampleLoad(2, 1, 1, false, gmd), 1 - cfg.STRIP_WIDTH_MIN / 2)

local bigM, _, bigMProfile = makeMower(true, true)
bigMProfile.width = 9.95
local decks = bigM.spec_mower.workAreas
setAreaWidth(decks[1], 1.453406, 5, 3.546594)
setAreaWidth(decks[2], -1.653781, 1.654, 3.307781)
setAreaWidth(decks[3], -1.453, -5, 3.547)
near(sampleLoad(1, 1, 1, false, bigM), 3.546594 / 9.95)

-- A common conveyor drive is rated for both wings. A centre deck dropping
-- directly into the swath never puts material through either conveyor.
for _, powered in ipairs({false, true}) do
    local v = makeMower(powered, true)
    local time = 30000
    local function run(workMode, leftCoverage, rightCoverage, frames)
        setMode(v, workMode)
        for _ = 1, frames or 30 do
            time = time + 100
            startWork(v, time)
            for index, section in ipairs(v.spec_mower.workAreas) do
                v.coverage = index == 1 and leftCoverage or (powered and index == 2 and 1 or rightCoverage)
                process(v, section.index)
            end
        end
        local drive, load, merging, mergerLoad = ADS_Mowers.getActivity(v)
        assert(drive and merging == (workMode ~= 1))
        return mergerLoad, load
    end
    local empty, cutting = run(3, 0, 1)
    near(empty, 0)
    near(cutting, powered and 0.6 or 0.5)
    near(run(3, 1, 1), 0.5)
    near(run(4, 1, 0, 1), 0) -- changing sides cannot transfer load
    near(run(2, 1, 1), 1)
    near(run(2, 0.5, 0.5), 0.5)
    v.yield = 0.5
    near(run(2, 1, 1), 0.5)
    v.yield = 1
    v.effects.MOWER_MERGER_FAILURE = 1
    near(run(2, 1, 1), 0.5)
    near(run(2, 1, 0, 4), 0) -- cutting continues after the last belt sample expires
    v.effects.MOWER_MERGER_FAILURE = nil
    v.effects.MOWER_CUT_FAILURE = cfg.STRIP_THRESHOLD
    near(run(2, 1, 1), 1 - cfg.STRIP_WIDTH_MIN / 2)
    near(run(1, 1, 1, 1), 0)
    near(run(2, 0, 0, 1), 0)
    near(run(4, 1, 1), 0.5)
    ADS_Mowers.resetActivity(v)
    near(select(4, ADS_Mowers.getActivity(v)), 0)
    local wings = v.spec_mower.workAreas
    setAreaWidth(wings[1], -4, -1, 3)
    setAreaWidth(wings[#wings], 1, 6, 5)
    v.spec_workArea.workAreas = {unpack(v.spec_workArea.workAreas)}
    v.effects.MOWER_CUT_FAILURE = nil
    near(run(3, 1, 1), 3 / 8)
    near(run(4, 1, 1), 5 / 8)
end

-- An uninstalled cutter or fitted conditioner prevents field work. Turning
-- off a blocked mower leaves the carrier and attached machines available.
profile.kind = "sickle"
spec.components.mowerKnife = {installed = false}
startWork(mower, 25000)
local message, id = ADS_Mowers.getBlockWarning(mower)
assert(message == "ads_mower_missing_component" and id == "mowerKnife")
assert(ADS_Mowers.getWorkingWarning(mower, false, true) == "ads_mower_missing_component")
assert(ADS_Mowers.getWorkingWarning(mower, true, false) == nil)
near(process(mower, 1), 0)
assert(#mower.calls == 0)
ADS_Mowers.stopBlockedWork(mower)
assert(not mower.turnedOn and mower.attachedTo.turnedOn)
spec.components.mowerKnife.installed = true
profile.hasConditioner = true
spec.components.mowerConditioner = {installed = false}
assert(ADS_Mowers.isBlocked(mower))
spec.isExcludedByPlayer = true
assert(ADS_Mowers.getProfile(mower) == nil and not ADS_Mowers.isBlocked(mower))
near(process(mower, 1), leftFullArea)

client.effects.MOWER_STOP = 1
ADS_Mowers.stopBlockedWork(client)
assert(client.turnedOn and ADS_Mowers.isBlocked(client))
assert(ADS_Mowers.getWorkingWarning(client, true, false) == "ads_mower_work_blocked")
assert(ADS_Mowers.getWorkingWarning(client, false, true) == nil)
local selfPropelled, selfSpec = makeMower(true, true)
assert(ADS_Mowers.getProfile(selfPropelled) == selfSpec.adsVehicleCapabilities.mower)
selfPropelled.effects.MOWER_STOP = 1
ADS_Mowers.stopBlockedWork(selfPropelled)
assert(not selfPropelled.turnedOn)
selfSpec.adsVehicleCapabilities.isADSExcluded = true
assert(ADS_Mowers.getProfile(selfPropelled) == nil and not ADS_Mowers.isBlocked(selfPropelled))

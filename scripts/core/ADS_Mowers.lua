-- ADS_Mowers
-- A fault leaves crop standing in one physical section or redirects a
-- conveyor to its native broad drop area. Losing the shared conveyor drive
-- redirects both wings. FS25 cuts, converts and drops the crop, records the
-- area and synchronizes the resulting mower effects.
-- Server throughput is sampled against the intact machine's rated capacity.

ADS_Mowers = ADS_Mowers or {}
local M = ADS_Mowers

local function getAdsSpec(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.isDeleting then return nil end
    return vehicle.spec_AdvancedDamageSystem or vehicle.spec_AdvancedDamageSystemImplement
end

function M.getProfile(vehicle)
    local spec = getAdsSpec(vehicle)
    if spec == nil or spec.isExcludedByPlayer then return nil end
    local caps = spec.adsVehicleCapabilities or spec.implementCapabilities
    if caps == nil or caps.isADSExcluded then return nil end
    return caps.mower
end

local function missing(components, id)
    local component = components and components[id]
    return component ~= nil and component.installed == false
end

local function getEffectValue(vehicle, id)
    local performance = ADS_VehiclePerformance
    local effect = performance ~= nil and performance.resolveEffect(vehicle, id)
    return effect and effect.value or 0
end

local function isBlocked(vehicle, profile)
    local components = getAdsSpec(vehicle).components
    return missing(components, "mowerDrive")
        or missing(components, profile.workComponentId or (profile.kind == "sickle" and "mowerKnife" or "mowerBar"))
        or (profile.hasConditioner and missing(components, "mowerConditioner"))
        or missing(components, "implementFrame") or missing(components, "mowerSuspension")
        or getEffectValue(vehicle, "MOWER_STOP") > 0
end

function M.isBlocked(vehicle)
    local profile = M.getProfile(vehicle)
    return profile ~= nil and isBlocked(vehicle, profile) or false
end

function M.getBlockWarning(vehicle)
    if M.isBlocked(vehicle) then return g_i18n:getText("ads_mower_work_blocked") end
end

-- Keep the recent work command across a native shutdown packet. Only the
-- existing local operator warning cycle requests this text.
function M.getWorkingWarning(vehicle)
    if M.getProfile(vehicle) == nil then return nil end
    local spec = getAdsSpec(vehicle)
    local now = g_currentMission.time
    if vehicle.getIsTurnedOn and vehicle:getIsTurnedOn() then spec.mowerLastCommandTime = now end
    if spec.mowerLastCommandTime and now - spec.mowerLastCommandTime < 1000 then
        return M.getBlockWarning(vehicle)
    end
end

function M.stopBlockedWork(vehicle)
    if vehicle.isServer and vehicle.setIsTurnedOn ~= nil and vehicle.getIsTurnedOn ~= nil
        and vehicle:getIsTurnedOn() and M.isBlocked(vehicle) then
        getAdsSpec(vehicle).mowerLastCommandTime = g_currentMission.time
        vehicle:setIsTurnedOn(false)
    end
end

-- Runtime state is local to the native specialization. Proxies are linked to
-- the vehicle root and are deleted with it, including on a remote client.
local function getState(mower)
    local state = mower.adsMowerState
    if state == nil then
        state = {}
        mower.adsMowerState = state
    end
    return state
end

local function getTime()
    return ADS_ImplementState.getSimulationTime()
end

local function isInterruption(progress, time, cfg)
    -- The same stage and streamed operating clock are available on clients.
    local stage = math.floor(progress * 20 + 0.000001) / 20
    local period = cfg.SKIP_PERIOD_MAX_MS + stage * (cfg.SKIP_PERIOD_MIN_MS - cfg.SKIP_PERIOD_MAX_MS)
    local duration = cfg.SKIP_DURATION_MIN_MS + stage * (cfg.SKIP_DURATION_MAX_MS - cfg.SKIP_DURATION_MIN_MS)
    return time % period < duration
end

-- ==========================================================
--                     CONVEYOR ROUTING
-- ==========================================================

local function findBroadMode(modes)
    local key = "action_workMode_broad"
    local rawName = "$l10n_" .. key
    local broadName = g_i18n:getText(key)
    local index
    for i, mode in ipairs(modes) do
        if mode.name == rawName or mode.name == key or (broadName ~= nil and mode.name == broadName) then
            if index ~= nil then return nil end
            index = i
        end
    end
    return index
end

-- WorkMode can give each wing a different route in the same mode, or share a
-- swath area between wings. Identify the stock broad mode by its label and
-- keep the affected section by work area index. An unknown layout keeps its
-- native routing.
local function getMergerRoutes(vehicle, state)
    local workMode = vehicle.spec_workMode
    local modes = workMode and workMode.workModes
    if modes == nil then return nil end
    if state.mergerModes == modes then return state.mergerRoutes[workMode.state] end

    state.mergerModes, state.mergerRoutes = modes, {}
    local broadModeIndex = findBroadMode(modes)
    if broadModeIndex == nil then return nil end

    local broadDropIndices = {}
    local areas = vehicle.spec_workArea.workAreas
    for _, broad in ipairs(modes[broadModeIndex].workAreas or {}) do
        local area = areas[broad.workAreaIndex]
        local drop = areas[broad.dropAreaIndex]
        if area ~= nil and area.type == WorkAreaType.MOWER and drop ~= nil and drop.type == WorkAreaType.AUXILIARY then
            broadDropIndices[broad.workAreaIndex] = broad.dropAreaIndex
        end
    end
    local damagedAreaIndex = math.huge
    for modeIndex, mode in ipairs(modes) do
        if modeIndex ~= broadModeIndex then
            local routes = {}
            for _, modeRoute in ipairs(mode.workAreas or {}) do
                local index = modeRoute.workAreaIndex
                local broadIndex = broadDropIndices[index]
                local swath = areas[modeRoute.dropAreaIndex]
                if broadIndex ~= nil and modeRoute.dropAreaIndex ~= broadIndex
                    and swath ~= nil and swath.type == WorkAreaType.AUXILIARY then
                    routes[index] = {original = modeRoute.dropAreaIndex, broad = broadIndex}
                    damagedAreaIndex = math.min(damagedAreaIndex, index)
                end
            end
            if next(routes) ~= nil then state.mergerRoutes[modeIndex] = routes end
        end
    end
    state.damagedConveyorAreaIndex = damagedAreaIndex
    return state.mergerRoutes[workMode.state]
end

function M.isMergerOilDry(level)
    local dryLevel = ADS_Config.HYDRAULICS.SIMULATION.OIL.AERATION.DRY_LEVEL
    -- Fluid levels are serialized as Float32. Keep the threshold inclusive
    -- after a round trip, including an exact fill to the configured value.
    return level ~= nil and level <= dryLevel + 0.000001
end

local function isMergerPowered(vehicle, profile)
    local spec = getAdsSpec(vehicle)
    if missing(spec.components, "mowerMerger") then return false end
    if profile.hasOwnHydraulicDrive ~= true or spec.consumables == nil then return true end
    local oilKey, filterKey = ADS_Consumables.getHydraulicOilKey(vehicle)
    if oilKey ~= "hydraulicOil" then return true end
    local oil = spec.consumables[oilKey]
    local filter = profile.hasHydraulicFilter and spec.consumables[filterKey] or nil
    return (oil == nil or not M.isMergerOilDry(oil.level)) and (filter == nil or filter.installed ~= false)
end

local function updateDropRoute(vehicle, profile, area, state, cfg)
    local routes = getMergerRoutes(vehicle, state)
    local route = routes and routes[area.index]
    if route == nil then return end
    route.time = nil
    if not area.dropWindrow or area.dropAreaIndex ~= route.original then return end

    if not isMergerPowered(vehicle, profile) then
        route.time = getTime()
    elseif area.index == state.damagedConveyorAreaIndex then
        local progress = getEffectValue(vehicle, "MOWER_MERGER_FAILURE")
        if progress > 0 then
            local time = getTime()
            if progress >= cfg.MERGER_CONTINUOUS_THRESHOLD or isInterruption(progress, vehicle.operatingTime or time, cfg) then
                route.time = time
            end
        end
    end
end

function M.getDropArea(vehicle, superFunc, area, ...)
    local state = vehicle.spec_mower.adsMowerState
    local workMode = vehicle.spec_workMode
    local routes = state and workMode and state.mergerModes == workMode.workModes
        and state.mergerRoutes and state.mergerRoutes[workMode.state]
    local route = routes and routes[area.index]
    if route == nil or route.time == nil or area.dropAreaIndex ~= route.original
        or route.time ~= getTime() or M.getProfile(vehicle) == nil then
        return superFunc(vehicle, area, ...)
    end

    -- The native end-of-work callback resolves this same route for particles.
    -- Keep the player's work mode and the area mapping intact between calls.
    local original = area.dropAreaIndex
    area.dropAreaIndex = route.broad
    local ok, drop = pcall(superFunc, vehicle, area, ...)
    area.dropAreaIndex = original
    if not ok then error(drop, 0) end
    return drop
end

-- ==========================================================
--                     THROUGHPUT AND LOAD
-- ==========================================================

local function getSectionWidth(area)
    local width = area.workWidth or 0
    if width > 0 then return width end
    if area.start == nil or area.start == 0 or area.width == nil or area.width == 0 then return 0 end
    local sx, _, sz = getWorldTranslation(area.start)
    local wx, _, wz = getWorldTranslation(area.width)
    return math.sqrt((wx - sx) ^ 2 + (wz - sz) ^ 2)
end

local function updateRatedWidth(vehicle, profile, state)
    local areas = vehicle.spec_mower.workAreas
    if state.widthProfile == profile and state.widthAreas == areas and state.ratedWidth > 0 then return end

    local storeWidth = profile.width or 0
    local width = storeWidth
    -- Integrated machines quote the effective swath with overlapping decks.
    -- A butterfly implement can quote a combination with a separate front deck.
    if vehicle.spec_AdvancedDamageSystem == nil or storeWidth <= 0 then
        local ownWidth = 0
        for _, area in ipairs(areas) do ownWidth = ownWidth + getSectionWidth(area) end
        if ownWidth > 0 then width = ownWidth end
    end
    state.widthProfile, state.widthAreas, state.ratedWidth = profile, areas, width
end

local function recordLoad(vehicle, state, dt, equivalentArea)
    if equivalentArea <= 0 or dt <= 0 then return end
    local time = getTime()
    if state.sampleTime ~= time then
        local width = state.ratedWidth
        local speed = vehicle:getRawSpeedLimit()
        if width <= 0 or speed == nil or speed <= 0 or speed == math.huge then return end

        local window = ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS
        local elapsed = state.sampleTime and time - state.sampleTime or 0
        local previous = elapsed > 0 and elapsed <= window and state.load or 0
        state.load = previous * math.exp(-math.max(elapsed, dt) / window)
        state.loadPerSqm = (1 - math.exp(-dt / window)) / (width * speed * dt / 3600)
        state.sampleTime = time
    end
    -- All working sections in this update contribute area to the same sample.
    state.load = state.load + equivalentArea * state.loadPerSqm
end

-- Keep the linked proxy nodes and immutable work mode mapping. A new
-- hitch must not inherit the previous carrier's cut sample or warning.
function M.resetActivity(vehicle)
    local spec = getAdsSpec(vehicle)
    if spec then
        spec.mowerLastCommandTime, spec.mowerDriveActive, spec.mowerLoad, spec.mowerMergerActive = nil, false, 0, false
    end
    local state = vehicle.spec_mower.adsMowerState
    if state then
        state.sampleTime, state.load = nil, 0
        for _, routes in pairs(state.mergerRoutes or {}) do
            for _, route in pairs(routes) do route.time = nil end
        end
    end
end

function M.getActivity(vehicle)
    local profile = M.getProfile(vehicle)
    if profile == nil or vehicle.spec_mower == nil or vehicle.getIsTurnedOn == nil or not vehicle:getIsTurnedOn()
        or isBlocked(vehicle, profile) then return false, 0, false end

    -- A stale native turn-on bit after detachment must not age the tools.
    if vehicle.spec_AdvancedDamageSystemImplement and vehicle.getAttacherVehicle and not vehicle:getAttacherVehicle() then
        return false, 0, false
    end
    local state = getState(vehicle.spec_mower)
    local load = 0
    if state.sampleTime ~= nil then
        local age = getTime() - state.sampleTime
        local window = ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS
        if age >= 0 and age <= window then
            load = math.min(state.load * math.exp(-age / window), 1)
        end
    end

    local mergerActive = profile.hasMerger == true and getMergerRoutes(vehicle, state) ~= nil
        and isMergerPowered(vehicle, profile)
    return true, load, mergerActive
end

-- ==========================================================
--                       CUTTER GEOMETRY
-- ==========================================================

local function getCutWindow(vehicle, state, area, cfg)
    local first, last = 0, 1
    local edge = math.clamp(getEffectValue(vehicle, "IMPLEMENT_WORK_AREA_SKIP"), 0, 1)
    if edge > 0 then
        if state.outsideArea ~= area then
            local startX = localToLocal(area.start, vehicle.rootNode, 0, 0, 0)
            local widthX = localToLocal(area.width, vehicle.rootNode, 0, 0, 0)
            state.outsideArea = area
            state.outsideAtStart = math.abs(startX) > math.abs(widthX) + 0.05
        end
        if state.outsideAtStart then first = edge else last = 1 - edge end
    end

    local progress = math.clamp(getEffectValue(vehicle, "MOWER_CUT_FAILURE"), 0, 1)
    if progress <= 0 or (progress < cfg.STRIP_THRESHOLD
        and not isInterruption(progress, vehicle.operatingTime or getTime(), cfg)) then
        return first, last, last, last
    end
    local extent = math.max(progress - cfg.STRIP_THRESHOLD, 0) / (1 - cfg.STRIP_THRESHOLD)
    local width = cfg.STRIP_WIDTH_MIN + extent * (cfg.STRIP_WIDTH_MAX - cfg.STRIP_WIDTH_MIN)
    local left = math.clamp(0.5 - width * 0.5, first, last)
    local right = math.clamp(0.5 + width * 0.5, first, last)
    return first, left, right, last
end

local function getProxyNodes(vehicle, state)
    if state.proxyNodes ~= nil then return state.proxyNodes end
    if createTransformGroup == nil or setWorldTranslation == nil or vehicle.rootNode == nil then return nil end
    local nodes = {}
    for i, name in ipairs({"ads_mower_start", "ads_mower_width", "ads_mower_height"}) do
        local node = createTransformGroup(name)
        if node == nil or node == 0 then
            for _, created in ipairs(nodes) do delete(created) end
            return nil
        end
        link(vehicle.rootNode, node)
        nodes[i] = node
    end
    state.proxyNodes = nodes
    return nodes
end

local function callNative(vehicle, superFunc, area, dt, cfg, ...)
    if not vehicle.isServer then return superFunc(vehicle, area, dt, ...) end

    local params = vehicle.spec_mower.workAreaParameters
    local before = params.lastUsedAreas
    local changed, total = superFunc(vehicle, area, dt, ...)
    if changed <= 0 then return changed, total, 0 end

    -- FS25 sets pickedUpLiters before dispatch, so fill capacity, windrow
    -- buffering and turned hay do not alter the measured grass throughput.
    -- On a mixed-fruit area FS25 keeps only the last converter's volume.
    local liters = area.pickedUpLiters
    local equivalentArea
    if liters ~= nil and liters > 0 and params.lastUsedAreas == before + 1 then
        -- 4.37 L/m² is nominal mature grass at normal yield.
        equivalentArea = liters / cfg.FULL_LOAD_LITERS_PER_SQM
    else
        equivalentArea = MathUtil.areaToHa(changed, g_currentMission:getFruitPixelsToSqm()) * 10000
    end
    return changed, total, equivalentArea
end

local function cutSegment(vehicle, superFunc, area, dt, cfg, nodes, first, last, ...)
    local startNode, widthNode, heightNode = area.start, area.width, area.height
    local x, y, z = getWorldTranslation(startNode)
    local wx, wy, wz = getWorldTranslation(widthNode)
    local hx, hy, hz = getWorldTranslation(heightNode)
    local dx, dy, dz = wx - x, wy - y, wz - z
    setWorldTranslation(nodes[1], x + dx * first, y + dy * first, z + dz * first)
    setWorldTranslation(nodes[2], x + dx * last, y + dy * last, z + dz * last)
    setWorldTranslation(nodes[3], hx + dx * first, hy + dy * first, hz + dz * first)
    area.start, area.width, area.height = nodes[1], nodes[2], nodes[3]
    local ok, changed, total, loadArea = pcall(callNative, vehicle, superFunc, area, dt, cfg, ...)
    area.start, area.width, area.height = startNode, widthNode, heightNode
    if not ok then error(changed, 0) end
    return changed, total, loadArea
end

local function cut(vehicle, superFunc, area, dt, cfg, state, first, left, right, last, ...)
    if first == 0 and last == 1 and left == right then return callNative(vehicle, superFunc, area, dt, cfg, ...) end
    if left <= first and last <= right then return 0, 0, 0 end
    local nodes = getProxyNodes(vehicle, state)
    if nodes == nil then return callNative(vehicle, superFunc, area, dt, cfg, ...) end
    if left <= first then return cutSegment(vehicle, superFunc, area, dt, cfg, nodes, right, last, ...) end
    if last <= right then return cutSegment(vehicle, superFunc, area, dt, cfg, nodes, first, left, ...) end

    local mower = vehicle.spec_mower
    local params = mower.workAreaParameters
    local usedBefore, sumBefore = params.lastUsedAreas, params.lastUsedAreasSum
    local changedA, totalA, loadAreaA = cutSegment(vehicle, superFunc, area, dt, cfg, nodes, first, left, ...)
    local usedA, stoneA = params.lastUsedAreas, mower.stoneLastState
    local pickupA = changedA > 0 and area.pickedUpLiters or 0

    local changedB, totalB, loadAreaB = cutSegment(vehicle, superFunc, area, dt, cfg, nodes, right, last, ...)
    if changedA + changedB > 0 then
        area.pickedUpLiters = pickupA + (changedB > 0 and area.pickedUpLiters or 0)
        area.lastPickupLiters = area.pickedUpLiters
    end

    -- The native load percentage counts used work areas. Its denominator
    -- and contact count must still represent one physical mower section.
    params.lastUsedAreas = usedBefore + math.max(usedA - usedBefore, params.lastUsedAreas - usedA)
    params.lastUsedAreasSum = sumBefore + 1
    mower.stoneLastState = math.max(stoneA, mower.stoneLastState)
    return changedA + changedB, totalA + totalB, (loadAreaA or 0) + (loadAreaB or 0)
end

function M.processArea(vehicle, superFunc, area, dt, ...)
    local profile = M.getProfile(vehicle)
    local mower = vehicle.spec_mower
    if profile == nil or mower == nil or (not vehicle.isServer and Mower ~= nil and Mower.CLIENT_DM_UPDATE_RADIUS ~= nil
        and vehicle.currentUpdateDistance > Mower.CLIENT_DM_UPDATE_RADIUS) then
        return superFunc(vehicle, area, dt, ...)
    end
    if isBlocked(vehicle, profile) then return 0, 0 end

    local state = getState(mower)
    local cfg = ADS_Config.COMPONENTS.MOWER
    if vehicle.isServer then updateRatedWidth(vehicle, profile, state) end
    if profile.hasMerger then updateDropRoute(vehicle, profile, area, state, cfg) end

    local changed, total, loadArea
    -- FS25 orders native sections by XML index on both server and clients.
    if ADS_Config.COMPONENTS.MOWER_SKIPS_ENABLED ~= false and mower.workAreas[1] == area then
        local first, left, right, last = getCutWindow(vehicle, state, area, cfg)
        changed, total, loadArea = cut(vehicle, superFunc, area, dt, cfg, state, first, left, right, last, ...)
    else
        changed, total, loadArea = callNative(vehicle, superFunc, area, dt, cfg, ...)
    end
    if vehicle.isServer then recordLoad(vehicle, state, dt, loadArea) end
    return changed, total
end

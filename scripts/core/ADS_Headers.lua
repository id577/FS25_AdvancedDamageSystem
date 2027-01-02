-- ADS_Headers
-- Native cutter/harvester association, harvesting interlocks and recoverable
-- misses outside the combine's wheel tracks where possible. Only the native
-- cutter mutates the field and credits harvested mass.
-- Field work and multiplayer change detection share the same skip pattern.
-- A mounted harvester receives the crop and controls the cutter. Its tractor
-- supplies power, hydraulics, speed limits and shared service.
-- Hose damage and removal affect cylinder controls only on a shared circuit.
-- Server-side windrow flow drives grease use on both machines. Native
-- cutter coverage and the successful-work timestamp retain their other uses.

ADS_Headers = ADS_Headers or {}
local M = ADS_Headers

function M.getProfile(header)
    local spec = header ~= nil and header.spec_AdvancedDamageSystemImplement
    if not spec or spec.isExcludedByPlayer or header.isDeleted then return nil end
    return spec.implementCapabilities and spec.implementCapabilities.header
end

local function isMountedHarvester(vehicle)
    return vehicle ~= nil and vehicle.spec_combine ~= nil and vehicle.spec_motorized == nil
        and vehicle.spec_attachable ~= nil and vehicle.getAttacherVehicle ~= nil
end

-- Remember both couplings for pending field work, even on an unpowered LH II.
function M.getServiceMount(header)
    if M.getProfile(header) == nil then return nil end
    local mount = header.getAttacherVehicle ~= nil and header:getAttacherVehicle() or header
    if isMountedHarvester(mount) then return {receiver = mount, tractor = mount:getAttacherVehicle()} end
    return mount
end

function M.isServiceMountCurrent(header, original)
    if M.getProfile(header) == nil then return false end
    local mount = header.getAttacherVehicle ~= nil and header:getAttacherVehicle() or header
    if isMountedHarvester(mount) then
        return original.receiver == mount and original.tractor == mount:getAttacherVehicle()
            and not mount.spec_attachable.detachingInProgress and not mount.isDeleted
    end
    return original == mount
end

-- The first result is the powered ADS vehicle. The second is the native
-- Combine used by Cutter. Never infer a working hitch from getRootVehicle.
function M.getCombine(header)
    if M.getProfile(header) == nil or header.getAttacherVehicle == nil then return nil end
    local receiver = header:getAttacherVehicle()
    if receiver == nil or receiver.spec_combine == nil or receiver.isDeleted then return nil end
    local cutters = receiver.spec_combine.attachedCutters
    if cutters ~= nil and cutters[header] == nil then return nil end
    local host = receiver
    if isMountedHarvester(receiver) then
        -- Unsupported implements report getIsADSExcluded() even when the
        -- player has not excluded them. Require positive cutter registration.
        local spec = receiver.spec_AdvancedDamageSystemImplement
        if cutters == nil or spec == nil or spec.isExcludedByPlayer then return nil end
        host = receiver:getAttacherVehicle()
        if host == nil or host.isDeleted or host.spec_motorized == nil or host.spec_AdvancedDamageSystem == nil then
            return nil
        end
    end
    if host.getIsADSExcluded ~= nil and host:getIsADSExcluded() then return nil end
    return host, receiver
end

local function findHeader(receiver, host)
    local cutters = receiver.spec_combine.attachedCutters
    if cutters == nil then return nil end
    for cutter in pairs(cutters) do
        if cutter ~= receiver then
            -- An unhitched harvester can still carry a header under repair.
            if host == nil and M.getProfile(cutter) ~= nil and cutter.getAttacherVehicle ~= nil
                and cutter:getAttacherVehicle() == receiver then return cutter end
            local carrier, target = M.getCombine(cutter)
            if carrier == host and target == receiver then return cutter, receiver end
        end
    end
    return nil
end

function M.getMountedCutter(implement)
    if isMountedHarvester(implement) then return findHeader(implement, nil) end
end

-- Speed is queried every frame. Skip ordinary tractors after the first
-- lookup until a harvester attaches. Never cache a vehicle or eligibility.
function M.onImplementAttached(implement, host)
    if isMountedHarvester(implement) and host ~= nil and host.spec_AdvancedDamageSystem ~= nil then
        host.spec_AdvancedDamageSystem.noMountedHarvester = nil
    end
end

function M.getAttachedHeader(host)
    if host == nil then return nil end
    if host.spec_combine ~= nil then return findHeader(host, host) end
    local spec = host.spec_AdvancedDamageSystem
    if spec == nil or host.spec_motorized == nil or spec.noMountedHarvester then return nil end
    local implements = host.spec_attacherJoints and host.spec_attacherJoints.attachedImplements
    if implements == nil then return nil end
    local found = false
    for _, implement in ipairs(implements) do
        if isMountedHarvester(implement.object) then
            found = true
            local header = findHeader(implement.object, host)
            if header ~= nil then return header, implement.object end
        end
    end
    spec.noMountedHarvester = not found
    return nil
end

local function missing(components, id)
    return components ~= nil and components[id] ~= nil and components[id].installed == false
end

function M.hasSeparateCylinderCircuit(header)
    local profile = M.getProfile(header)
    return profile ~= nil and profile.hydraulicCylindersUseOwnCircuit ~= profile.hydraulicLinesUseOwnCircuit
end

-- Only the lines powering a continuous drive can stop harvesting outright.
-- On a mixed head a failed draper line leaves reel adjustment available.
function M.hasPoweredLines(profile)
    if profile.hydraulicLinesUseOwnCircuit then return profile.hasOwnHydraulicDrive == true end
    return profile.hasHydraulicDrive == true
end

local function getHydraulicDriveFailureModifier(header)
    local vp = ADS_VehiclePerformance
    if vp.resolveEffect(header, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER") == nil then return 0 end
    return vp.resolveEffectForComponent(header, "IMPLEMENT_HYDRAULIC_SPEED_MODIFIER", "implementHydraulicHoses")
end

function M.getDriveModifier(header, profile)
    if not M.hasPoweredLines(profile) then return 0 end
    if missing(header.spec_AdvancedDamageSystemImplement.components, "implementHydraulicHoses") then return -1 end
    return getHydraulicDriveFailureModifier(header)
end

local function isBlocked(header, profile, faultsEnabled, restrictionsEnabled)
    local components = header.spec_AdvancedDamageSystemImplement.components
    if restrictionsEnabled and (missing(components, "headerDrive") or missing(components, "headerFeed")
        or missing(components, profile.workComponentId) or missing(components, "implementFrame")) then
        return true
    end
    local stop = faultsEnabled and ADS_VehiclePerformance.resolveEffect(header, "HEADER_STOP")
    if stop and stop.value > 0 then return true end
    if not M.hasPoweredLines(profile) then return false end
    if missing(components, "implementHydraulicHoses") then return restrictionsEnabled end
    return faultsEnabled and getHydraulicDriveFailureModifier(header) <= -1
end

function M.isBlocked(header, profile)
    return profile ~= nil and isBlocked(header, profile, true, true)
end

local function hasBeltMonitor(combine, profile)
    if combine == nil or not profile.beltMonitor then return false end
    local path = (combine.configFileName or ""):lower():gsub("\\", "/")
    return (path:match("data/vehicles/claas/lexion6900/lexion6900%.xml$")
        or path:match("data/vehicles/claas/lexion8900/lexion8900%.xml$")) ~= nil
end

function M.getBlockWarning(header, faultsEnabled, restrictionsEnabled)
    local profile = M.getProfile(header)
    faultsEnabled = faultsEnabled ~= false
    if profile == nil or not isBlocked(header, profile, faultsEnabled, restrictionsEnabled ~= false) then return nil end
    local combine = M.getCombine(header)
    if faultsEnabled and hasBeltMonitor(combine, profile) then
        local failures = header.spec_AdvancedDamageSystemImplement.activeBreakdowns
        local feed = failures and failures.HEADER_FEED_FAILURE
        if feed ~= nil and feed.breakdownProgress >= 1 then
            return g_i18n:getText("ads_header_belt_stopped")
        end
    end
    return g_i18n:getText("ads_header_work_blocked")
end

-- Remember a recent command locally so the warning survives the server's
-- turn-off event arriving in the same update as the terminal fault.
function M.getWorkingWarning(header, combine, faultsEnabled, restrictionsEnabled)
    local host, receiver = M.getCombine(header)
    if host == nil or host ~= combine then return nil end
    local spec = header.spec_AdvancedDamageSystemImplement
    local time = g_currentMission.time
    if receiver.getIsTurnedOn ~= nil and receiver:getIsTurnedOn() then
        spec.headerLastCommandTime = time
    end
    if spec.headerLastCommandTime ~= nil and time - spec.headerLastCommandTime < 1000 then
        return M.getBlockWarning(header, faultsEnabled, restrictionsEnabled)
    end
end

local function stopMechanism(vehicle)
    if vehicle.getIsTurnedOn ~= nil and vehicle:getIsTurnedOn() and vehicle.setIsTurnedOn ~= nil then
        vehicle:setIsTurnedOn(false)
    end
end

-- Called on the server's existing implement timer. A road delivery must remain
-- possible even when the working mechanism is seized.
function M.stopBlockedWork(header)
    local profile = M.getProfile(header)
    if not M.isBlocked(header, profile) then return end
    local host, receiver = M.getCombine(header)
    if host == nil then return end
    stopMechanism(receiver)
    stopMechanism(header)
end

function M.isHarvestJob(header)
    local host, receiver = M.getCombine(header)
    if host == nil then return false end
    local ad = host.ad and host.ad.stateModule
    if ad and ad.isActive ~= nil and ad:isActive() then return false end
    return (host.getIsFieldWorkActive ~= nil and host:getIsFieldWorkActive())
        or (host.getIsCpFieldWorkActive ~= nil and host:getIsCpFieldWorkActive())
        or (host.getIsAIActive ~= nil and host:getIsAIActive()
            and receiver.getIsTurnedOn ~= nil and receiver:getIsTurnedOn())
end

-- Project the same tyre footprints FS25 uses for foliage destruction onto
-- the cutter's start-to-width axis, including duals and the rear axle.
local function addTrack(tracks, root, start, span, node, width)
    if node == nil or node == 0 or width == nil or width <= 0 then return end
    local x = localToLocal(node, root, 0, 0, 0)
    local center = (x - start) / span
    local radius = width * 0.5 / math.abs(span)
    if center + radius > 0 and center - radius < 1 then
        tracks[#tracks + 1] = {first = math.max(0, center - radius), last = math.min(1, center + radius)}
    end
end

local function trackOrder(a, b)
    return a.first < b.first
end

local function findStripCenter(combine, area, rows)
    local root = combine.rootNode
    local wheels = combine.spec_wheels and combine.spec_wheels.wheels
    if root == nil or root == 0 or wheels == nil or localToLocal == nil then return 0.5 end
    local start = localToLocal(area.start, root, 0, 0, 0)
    local span = localToLocal(area.width, root, 0, 0, 0) - start
    if math.abs(span) < 0.001 then return 0.5 end

    local tracks = {}
    for _, wheel in ipairs(wheels) do
        local nodes = wheel.destruction and wheel.destruction.destructionNodes
        if nodes ~= nil and #nodes > 0 then
            for _, footprint in ipairs(nodes) do
                addTrack(tracks, root, start, span, footprint.node, footprint.width)
            end
        elseif wheel.physics ~= nil then
            addTrack(tracks, root, start, span, wheel.driveNode, wheel.physics.width)
        end
    end
    table.sort(tracks, trackOrder)
    -- Place the fault in the widest clear lane so it can grow in place.
    -- Prefer complete rows on corn heads, then the widest physical gap.
    local first, bestWidth, bestRows, center = 0, 0, 0, 0.5
    for i = 1, #tracks + 1 do
        local track = tracks[i]
        local last = track and track.first or 1
        if last > first then
            local a, b = first, last
            local count = 0
            if rows ~= nil then
                local from, to = math.ceil(first * rows), math.floor(last * rows)
                if to > from then
                    count, a, b = to - from, from / rows, to / rows
                end
            end
            if count > bestRows or (count == bestRows and last - first > bestWidth + 0.0001) then
                bestWidth, bestRows, center = last - first, count, (a + b) * 0.5
            end
        end
        if track ~= nil then first = math.max(first, track.last) end
    end
    return center
end

-- Cache only on the first actual miss per work area. Steering and suspension
-- movement must not move a broken knife along the bar during a pass.
local function getStripCenter(spec, combine, area, rows)
    if spec == nil then return 0.5 end
    local centers = spec.headerStripCenters
    if centers == nil or centers.root ~= combine.rootNode then
        centers = {root = combine.rootNode}
        spec.headerStripCenters = centers
    end
    if centers[area.start] == nil then
        centers[area.start] = findStripCenter(combine, area, rows)
    end
    return centers[area.start]
end

-- A nil period means a continuous strip. A nil width means a full-width
-- interruption. Only the period and whole row count change in discrete steps.
function M.getSkipPattern(profile, progress)
    local cfg = ADS_Config.COMPONENTS.HEADER
    local intermittent = profile.kind == "pickup" or profile.kind == "poplar"
    local period
    if intermittent or progress < cfg.STRIP_THRESHOLD then
        -- Hold frequency steady between severity steps. Tiny changes to the
        -- divisor would otherwise scramble the phase on high-hour machines.
        local stage = math.floor(progress * 20) / 20
        period = cfg.SKIP_PERIOD_MAX_MS + stage * (cfg.SKIP_PERIOD_MIN_MS - cfg.SKIP_PERIOD_MAX_MS)
        if intermittent then return period end
    end
    local t = math.max(0, progress - cfg.STRIP_THRESHOLD) / (1 - cfg.STRIP_THRESHOLD)
    if profile.kind == "corn" then
        local rows = math.max(1, profile.rows or 8)
        local count = math.min(rows, 1 + math.floor(t * math.max(1, rows * 0.4)))
        return period, count / rows, rows, count
    end
    return period, cfg.STRIP_WIDTH_MIN + t * (cfg.STRIP_WIDTH_MAX - cfg.STRIP_WIDTH_MIN)
end

function M.getSkipDuration(progress)
    local cfg = ADS_Config.COMPONENTS.HEADER
    return cfg.SKIP_DURATION_MIN_MS + progress * (cfg.SKIP_DURATION_MAX_MS - cfg.SKIP_DURATION_MIN_MS)
end

-- Return the uncut interval and the last usable fraction after frame deformation.
function M.getCutWindow(profile, edge, progress, time, spec, combine, area)
    local last = math.clamp(1 - edge, 0, 1)
    if progress == nil then return last, last, last end
    local period, width, rows, count = M.getSkipPattern(profile, progress)
    if period ~= nil then
        if time % period >= M.getSkipDuration(progress) then return last, last, last end
        if width == nil then return 0, last, last end
    end
    local center = getStripCenter(spec, combine, area, rows)
    local left
    if rows ~= nil then
        left = math.clamp(math.floor(center * rows - count * 0.5 + 0.5), 0, rows - count) / rows
    else
        left = math.clamp(center - width * 0.5, 0, 1 - width)
    end
    return math.min(left, last), math.min(left + width, last), last
end

--- Harvesting performance implied by a recorded effect snapshot of a header, for
--- the workshop readings. Ratios are 1 when sound. The losses are shares of a
--- tank lost over one service interval while the header keeps running.
function M.estimatePerformance(profile, activeEffects)
    local function getEffect(effectId)
        local effect = activeEffects ~= nil and activeEffects[effectId] or nil
        if type(effect) ~= "table" or tonumber(effect.value) == nil then return nil end
        return effect.value, type(effect.metadata) == "table" and effect.metadata or {}
    end
    local hydraulicSpeed, hydraulics = getEffect("IMPLEMENT_HYDRAULIC_SPEED_MODIFIER")
    local drive = hydraulics ~= nil and hydraulics.driveValue or 0
    local isStopped = (getEffect("HEADER_STOP") or 0) > 0 or drive <= -1
    local speedLoss = math.min(getEffect("IMPLEMENT_WORK_SPEED_LIMIT_MODIFIER") or 0, drive)

    local edge, damage = 0, nil
    if ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED ~= false then
        edge = math.clamp(getEffect("IMPLEMENT_WORK_AREA_SKIP") or 0, 0, 1)
        damage = getEffect("HEADER_WORK_FAILURE")
    end
    local cut = {workedShare = 1 - edge, hasStrip = edge > 0, hasGaps = false}
    if isStopped then
        cut = {workedShare = 0, hasStrip = false, hasGaps = false}
    elseif damage ~= nil then
        local period, width = M.getSkipPattern(profile, damage)
        local missed = math.min(width or 1, cut.workedShare)
        if period ~= nil then
            missed = missed * math.min(M.getSkipDuration(damage) / period, 1)
            cut.hasGaps = true
        else
            cut.hasStrip = true
        end
        cut.workedShare = cut.workedShare - missed
    end

    local seconds = ADS_Config.getConsumablesWearIntervalHours() * 3600
    local leakRate, leak = getEffect("IMPLEMENT_HYDRAULIC_LEAK_RATE")
    local ownRate = leak ~= nil and leak.ownRate or 0
    local hydraulicLoss = math.max((leakRate or 0) - ownRate, 0) * ADS_Config.CONSUMABLES.HYDRAULIC_OIL_BURN_RATE
    if ownRate > 0 and profile.hydraulicOilLiters ~= nil then
        hydraulicLoss = math.max(hydraulicLoss, ownRate * ADS_Config.HEADER_SERVICE.HYDRAULIC_LEAK_LOSS_PER_RATE
            * seconds / profile.hydraulicOilLiters)
    end
    local gearLoss = 0
    if profile.gearOilLiters ~= nil then
        gearLoss = (getEffect("IMPLEMENT_GEAR_OIL_LEAK_RATE") or 0) * seconds / profile.gearOilLiters
    end
    return {
        isStopped = isStopped,
        speedRatio = isStopped and 0 or math.clamp(1 + speedLoss, 0, 1),
        yieldRatio = 1 - math.clamp(getEffect("HEADER_YIELD_LOSS") or 0, 0, 1),
        cut = cut,
        hydraulicRatio = 1 + math.clamp(hydraulics ~= nil and hydraulics.cylinderValue or hydraulicSpeed or 0, -1, 0),
        hydraulicLoss = math.min(hydraulicLoss, 1),
        gearLoss = math.min(gearLoss, 1)
    }
end

-- Some corn heads paint residue through a separate work area looked up by
-- index inside Cutter. Clip it to the same rows for the native call only.
local function cutSegment(header, superFunc, area, dt, first, last, ...)
    local proxy = AdvancedDamageSystemImplement.headerSegment(header, area, first, last)
    if proxy == nil then return nil end
    local index = area.chopperAreaIndex
    local areas = header.spec_workArea and header.spec_workArea.workAreas
    local chopper = areas and areas[index]
    if chopper == nil then return superFunc(header, proxy, dt, ...) end
    local clipped = AdvancedDamageSystemImplement.headerSegment(header, chopper, first, last, true)
    if clipped == nil then return nil end
    areas[index] = clipped
    local ok, amount, total = pcall(superFunc, header, proxy, dt, ...)
    areas[index] = chopper
    if not ok then error(amount, 0) end
    return amount, total
end

local function cut(header, superFunc, area, dt, left, right, last, ...)
    if last <= 0 or (left <= 0 and right >= last) then return 0, 0 end
    if last == 1 and left == right then return superFunc(header, area, dt, ...) end
    local a, total = cutSegment(header, superFunc, area, dt, left > 0 and 0 or right, left > 0 and left or last, ...)
    if a == nil then return superFunc(header, area, dt, ...) end
    if left <= 0 or right >= last then return a, total end
    -- FS25 converts the entire accumulated area with one fruit type. Never
    -- let the second half select a different crop on a field boundary.
    local params = header.spec_cutter.workAreaParameters
    local fruits = params.fruitTypeIndicesToUse
    if params.lastFruitType ~= nil and fruits ~= nil and #fruits > 1 then
        local spec = header.spec_AdvancedDamageSystemImplement
        spec.headerSegmentFruits = spec.headerSegmentFruits or {}
        spec.headerSegmentFruits[1] = params.lastFruitType
        params.fruitTypeIndicesToUse = spec.headerSegmentFruits
    end
    local ok, b, other = pcall(cutSegment, header, superFunc, area, dt, right, last, ...)
    params.fruitTypeIndicesToUse = fruits
    if not ok then error(b, 0) end
    if b == nil then return a, total end
    -- Cutter returns cumulative lastArea, but totalArea is local to each call.
    return params.lastArea or (a + b), total + other
end

-- Windrow cutterLoad only indicates contact at a given speed. Smooth the
-- native litres over simulated time instead. Decay gaps lazily so an empty
-- pass needs no updates and neither consumer drains the other's sample.
local function recordPickupFlow(spec, now, dt, before, after)
    if after <= before or dt == nil or dt <= 0 then
        -- Area-only mod cutters still have a usable native load.
        spec.headerPickupFlow = nil
        return
    end
    local elapsed = spec.headerLastHarvestTime and now - spec.headerLastHarvestTime
    local window = ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS
    local previous = spec.headerPickupFlow or 0
    -- Detach, exclusion and load clear the work timestamp, invalidating
    -- the previous flow even when the next pass starts immediately.
    if elapsed == nil or elapsed < 0 or elapsed - dt > window then
        previous = 0
    elseif elapsed > dt then
        previous = previous * math.exp(-(elapsed - dt) / window)
    end
    local weight = 1 - math.exp(-dt / window)
    -- Multiple areas in one tick contribute volume but share elapsed time.
    if elapsed ~= 0 or before == 0 then previous = previous * (1 - weight) end
    spec.headerPickupFlow = previous + weight * (after - before) * 1000 / dt
end

function M.getPickupGreaseLoad(header)
    local profile = M.getProfile(header)
    if profile == nil or profile.kind ~= "pickup" then return nil end
    local spec = header.spec_AdvancedDamageSystemImplement
    if spec.headerLastHarvestTime == nil then return 0 end
    if spec.headerPickupFlow == nil then return nil end
    local age = g_currentMission.time - spec.headerLastHarvestTime
    local window = ADS_Config.IMPLEMENT.WORK_PROCESSING_WINDOW_MS
    if age < 0 or age > window then return 0 end
    local flow = spec.headerPickupFlow
    if age > 0 then flow = flow * math.exp(-age / window) end
    return math.min(flow / ADS_Config.HEADER_SERVICE.PICKUP_FULL_LOAD_LPS, 1)
end

function M.processArea(header, superFunc, area, dt, ...)
    local profile = M.getProfile(header)
    local combine = profile and M.getCombine(header)
    if combine == nil then return superFunc(header, area, dt, ...) end
    if M.isBlocked(header, profile) then return 0, 0 end
    local spec = header.spec_AdvancedDamageSystemImplement
    local params = header.spec_cutter.workAreaParameters
    local before = params.lastArea or 0
    local liters = params.lastLiters or 0
    local left, right, last = 1, 1, 1
    if ADS_Config.COMPONENTS.HEADER_SKIPS_ENABLED ~= false then
        local frame = ADS_VehiclePerformance.resolveEffect(header, "IMPLEMENT_WORK_AREA_SKIP")
        local damage = ADS_VehiclePerformance.resolveEffect(header, "HEADER_WORK_FAILURE")
        if frame ~= nil or damage ~= nil then
            left, right, last = M.getCutWindow(profile, frame and frame.value or 0,
                damage and damage.value, header.operatingTime or g_currentMission.time, spec, combine, area)
        end
    end
    local a, total = cut(header, superFunc, area, dt, left, right, last, ...)
    if header.isServer and ((params.lastArea or 0) > before or (params.lastLiters or 0) > liters) then
        if profile.kind == "pickup" then
            recordPickupFlow(spec, g_currentMission.time, dt, liters, params.lastLiters or 0)
        end
        spec.headerLastHarvestTime = g_currentMission.time
        spec.headerLastHarvestLoad = math.clamp(header.getCutterLoad ~= nil and header:getCutterLoad() or 1, 0, 1)
    end
    return a, total
end

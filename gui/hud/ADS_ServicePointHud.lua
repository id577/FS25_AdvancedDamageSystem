-- ==========================================================
--                     SERVICE POINT HUD
-- ==========================================================
-- Periodic look checks select one vehicle by its body or projected service points.
-- Projection and aim follow the camera each frame. The case wheel uses the
-- same projected markers and keeps the camera in control during selection.
-- A held modifier plus R toggles bare-hand points; inspection reuses the player inspection lifecycle.
-- The player input help reads the mode state to offer Show or Hide independently of focus.
-- Inspection height follows the player's eyes in world space, never above them.
-- The vehicle wheel offers automatic/manual inspection and the existing service dialogs.
-- Manual fluid points reveal dialog-equivalent condition/level after a timed look.
-- The other manual points (air filter, battery, radiator, air intake, lubrication)
-- behave the same and show the window's condition wording without a scale.
-- The dismantle choice reuses manual-mode navigation with only battery/filter removal points.
-- Every wheel divides the full circle equally by its current option count.
-- Local audio follows open/hover/accepted-action transitions, never draw calls.
-- Accepted inspection choices reverse the wheel; running work keeps its chosen
-- icon, moving it from the sector into the central progress marker.
-- Central inspection reach/display distances use vehicle bounds, keeping the
-- same access around large bodies without extending hands-on service reach.
-- Own self-propelled vehicles also offer the vehicle tool box (ADS_VehicleToolBox):
-- the vehicle wheel folds and the box wheel unfolds in its place, one sector per
-- slot; empty slots stay visible but dimmed. Sale vehicles keep inspection-only access.
-- While anything is held, the targeted vehicle shows a "put into the vehicle"
-- marker at the inspection anchor.
-- A blocked point shows the reason in smaller orange text inside its action label.
-- Every ADS hand tool keeps the native first-person reticle above service overlays.
-- While holding a service item, its vehicle point outlines pulse, including the aimed point.
-- Nearby grease cartridges and boxes show markers; the aimed point carries reload progress.
-- Canisters and the oil dispenser show the inspection point for the fluid they carry.
-- The grease gun in hand shows the lubrication points (the manual-inspection ones). The
-- gun's own held action greases the aimed point (getGreaseTarget); the HUD only aims.

ADS_ServicePointHud = ADS_ServicePointHud or {}
local M = ADS_ServicePointHud
local modDirectory = g_currentModDirectory
local modTypePrefix = (g_currentModName or "") .. "."
local nativeHandsDraw = HandToolHands ~= nil and HandToolHands.onDraw or nil
local MARKER_TEXTURE = "images/textures/ui/servicePointMarker.dds"
local PROGRESS_TEXTURE = "images/textures/ui/servicePointProgress.dds"
local WHEEL_TEXTURE = "images/textures/ui/servicePointWheel.dds"
local MASK_SIZE = 256
local PROGRESS_STEPS, PROGRESS_COLUMNS, PROGRESS_TILE = 48, 10, 96
local PROGRESS_ATLAS_SIZE = {1024, 512}
-- Linear tints tuned against the composited colors in the game HUD.
local CREAM = {1.0, 0.89, 0.60}
local WARNING_COLOR = {1.0, 0.5, 0.0} -- as ADS_Hud.COLOR_HINT_WARNING
local DETAIL_SIZE, CAPTION_TEXT_WIDTH = 0.013, 0.36
local MARKER_ACCENT = {0.35, 0.40, 0.028}
local MARKER_ACCENT_AIMED = {0.61, 0.67, 0.043}
local MISSING_PART_ACCENT = {0.72, 0.035, 0.025}
local MISSING_PART_ACCENT_AIMED = {1.0, 0.08, 0.05}
local MARKER_PULSE_PEAK = {1.0, 0.97, 0.50}
local pulsingAccent = {}
local MARKER_BACKGROUND = {0.016, 0.015, 0.011}
local MARKER_BACKGROUND_AIMED = {0.037, 0.041, 0.012}
local PROGRESS_TRACK = {0.095, 0.090, 0.072}
local SECTOR_FILL = {0.023, 0.021, 0.017}
local SECTOR_FILL_AIMED = {0.076, 0.084, 0.013}
local SECTOR_EDGE = {0.24, 0.23, 0.18}
-- Manual inspection: points not yet looked at are grey; looked-at points take the
-- condition colour of their result (the inspection window's colours).
local UNSCANNED_ACCENT = {0.30, 0.30, 0.29}
local UNSCANNED_ACCENT_AIMED = {0.55, 0.55, 0.53}
local UNSCANNED_ICON = {0.62, 0.62, 0.60}
-- Visual findings: a grey "?" until looked at, then the component's icon and the finding text.
local FINDING_PREFIX = "finding:"
local FINDING_REFRESH_MS = 500
local FINDING_UNKNOWN_TITLE = "ads_inspection_tip_title_findings"
local COMPONENT_ICON_DIRECTORY = "images/icons/service/components/"
local CONDITION_FILL, CONDITION_FILL_AIMED = 0.22, 0.32 -- share of the condition colour in the marker fill
-- Shared by the "Back" and vehicle storage markers.
local BLUE_ACCENT = {0.13, 0.33, 0.52}
local BLUE_ACCENT_AIMED = {0.24, 0.52, 0.80}
-- "Back" marker that replaces the inspection wheel while manual inspection is open.
local BACK_ICON = "images/icons/workshop/workshop_collapse.dds"
local BACK_ICON_ROTATION = math.pi * 0.5 -- the up arrow turned to point left
local BACK_LABEL = "button_back"
local WHEEL_TILE, WHEEL_COLUMNS = 512, 4
local WHEEL_ATLAS_SIZE = {2048, 4096}
local WHEEL_ICON_DIRECTORY = "images/icons/service/radial/"
local ICON_DIRECTORY = "images/icons/service/consumables/"
local GREASE_RELOAD_ICON = ICON_DIRECTORY .. "greaseReload.dds"
local CASE_ATLAS = "images/icons/service/toolCase.dds"
local CASE_TILE = 128
local CASE_ATLAS_SIZE = {512, 256}
local CASE_MARKER_DIAMETER, CASE_WHEEL_DIAMETER, CASE_WHEEL_RADIUS = 0.055, 0.268, 0.092
local CASE_SECTOR_INNER, CASE_SECTOR_OUTER = 55 / MASK_SIZE, 120 / MASK_SIZE
local caseWheel, caseIcons, wheelLayouts = {}, {}, {}
local pendingTransfer
-- Vehicle tool box: the box wheel at the inspection marker, the store marker
-- while something is held and the transfer awaiting the server.
local boxWheel, storeMarker, boxTransfer = {}, {}, nil
local pathIcons = {}
local pointAudio = {}

local function playMenuSound(action)
    if ADS_Audio ~= nil then ADS_Audio.play2D("ui.radial." .. action) end
end

-- A click that does nothing (blocked, unavailable, refused) answers with the "denied" sound.
-- A click on the neutral hub of a wheel is not a choice and stays silent.
function M.playDenied()
    playMenuSound("denied")
end

local function updateMenuHover(state, target, choice)
    if choice ~= nil and (state.soundTarget ~= target or state.soundChoice ~= choice) then
        playMenuSound("hover")
    end
    state.soundTarget, state.soundChoice = target, choice
end

-- Cache geometry and overlays per option count; no per-frame table creation.
local function getWheelLayout(count)
    local layout = wheelLayouts[count]
    if layout == nil then
        assert(count >= 1 and count <= 16, "Radial menu supports 1–16 choices")
        layout = {step = 2 * math.pi / count}
        for i = 1, count do
            local angle = (i - 1) * layout.step
            layout[i] = {x = -math.sin(angle), y = math.cos(angle), angle = angle}
        end
        wheelLayouts[count] = layout
    end
    return layout
end

local function getWheelChoice(dx, dy, radius, diameter, count)
    if count == 0 or radius < diameter * CASE_SECTOR_INNER or radius > diameter * CASE_SECTOR_OUTER then return nil end
    local layout = getWheelLayout(count)
    local angle = math.atan2(-dx, dy)
    return math.floor((angle / layout.step + 0.5) % count) + 1
end
local points = {
    inspection = {label = "ads_inspection_dialog_title", icon = "images/icons/vehicles/tractor_medium.dds"},
    motorOil = {label = "ads_service_point_drain_oil"},
    coolant = {label = "ads_service_point_drain_coolant", title = "ads_ws_consumable_coolant"},
    transmissionHydraulicOil = {label = "ads_service_point_drain_utto", title = "ads_ws_consumable_transmission_hydraulic_oil"},
    hydraulicOil = {label = "ads_service_point_drain_hydraulic_oil", title = "ads_ws_consumable_hydraulic_oil"},
    -- Manual-inspection points beyond the fluids; labels are the inspection window's own keys.
    -- ADS_ServicePoints.INSPECTION_POINT_KEYS lists the same keys.
    airFilter = {title = "ads_inspection_air_filter", inspectionPoint = true},
    battery = {title = "ads_inspection_section_battery", inspectionPoint = true},
    radiator = {title = "ads_inspection_radiator", inspectionPoint = true,
        icon = "images/icons/service/components/radiator.dds"},
    airIntake = {title = "ads_inspection_air_duct", inspectionPoint = true, icon = ICON_DIRECTORY .. "airFilter.dds"},
    chassisLubrication = {title = "ads_inspection_lubrication_chassis", inspectionPoint = true},
    hitchLubrication = {title = "ads_inspection_lubrication_hitch", inspectionPoint = true},
    loaderLubrication = {title = "ads_inspection_lubrication_loader", inspectionPoint = true},
    workUnitLubrication = {title = "ads_inspection_lubrication_work_unit", inspectionPoint = true}
}
for key, point in pairs(points) do point.key = key end
local vehicle, focus, previewPoint, serviceTool, nextLook, nextNearbyLook
local pointKeys, usingRatchet, usingPart, usingGrease, pourFluidKey, inspectionHeadY
local pourPointKeys = {}
local GREASE_POINT_FULL = "ads_grease_gun_point_full"
-- Per-key grease lists and l10n names, built once: labels are drawn every frame.
local greaseKeyLists, greaseNames = {}, {}
local function getGreaseKeys(key)
    local keys = greaseKeyLists[key]
    if keys == nil then keys = {key}; greaseKeyLists[key] = keys end
    return keys
end
local function getGreaseName(key)
    local name = greaseNames[key]
    if name == nil then
        name = ADS_Consumables.getLubricationPointsName(getGreaseKeys(key)) or "work_unit"
        greaseNames[key] = name
    end
    return name
end
local pointPulseStartedAt
local inspectionWheel = {expanded = false, progress = 0}
local manualInspectionVehicle
local dismantleMode = false
local dismantlePointKeys = {"inspection", "airFilter", "battery"}
local fluidInspection

-- Fluids first, then the other inspection points (ADS_ServicePoints.INSPECTION_POINT_KEYS order).
local manualPointKeys = {"inspection", "motorOil", "coolant", "transmissionHydraulicOil", "hydraulicOil",
    "airFilter", "battery", "radiator", "airIntake",
    "chassisLubrication", "hitchLubrication", "loaderLubrication", "workUnitLubrication"}

-- Manual mode adds one point per visual finding (ADS_InspectionDialog.getVisualFindings)
-- to the fixed points; the list follows breakdowns as they appear or are repaired.
local currentManualKeys, findingVehicle, nextFindingRefresh = manualPointKeys, nil, 0

local function getManualPointKeys(target)
    if target == findingVehicle and g_time < nextFindingRefresh then return currentManualKeys end
    findingVehicle, nextFindingRefresh = target, g_time + FINDING_REFRESH_MS
    local keys = {}
    for _, key in ipairs(manualPointKeys) do keys[#keys + 1] = key end
    for _, finding in ipairs(ADS_InspectionDialog.getVisualFindings(target)) do
        local key = FINDING_PREFIX .. finding.componentId
        if points[key] == nil then
            local definition = ADS_Components ~= nil and ADS_Components.getComponentDefinition ~= nil
                and ADS_Components.getComponentDefinition(finding.componentId) or nil
            local icon = COMPONENT_ICON_DIRECTORY .. finding.componentId .. ".dds"
            if fileExists ~= nil and not fileExists(modDirectory .. icon) then
                icon = "images/icons/workshop/workshop_status_attention.dds"
            end
            points[key] = {key = key, finding = true, componentId = finding.componentId, icon = icon,
                title = definition ~= nil and definition.name or FINDING_UNKNOWN_TITLE,
                nextProbe = 0, nextBlockCheck = 0}
        end
        keys[#keys + 1] = key
    end
    currentManualKeys = keys
    return keys
end

-- Every manual point that can hold a result: the fixed ones and every finding point made so far.
local function forEachManualPoint(callback)
    for _, key in ipairs(manualPointKeys) do
        if key ~= "inspection" then callback(key, points[key]) end
    end
    for key, point in pairs(points) do
        if point.finding then callback(key, point) end
    end
end

local function clearFluidInspections()
    fluidInspection = nil
    findingVehicle = nil
    forEachManualPoint(function(_, point)
        point.inspectedAt, point.conditionKey, point.conditionColor = nil, nil, nil
        point.level, point.barMode, point.details = nil, nil, nil
    end)
end

-- Manual results follow the pre-shift inspection cache rules (ADS_Config.CONSUMABLES):
-- kept per vehicle on this client until PRESHIFT_INSPECTION_CACHE_TIMEOUT of mission
-- time or an engine start; a cached point is shown at once and re-looks take the
-- cached share of the look time. Off when PRESHIFT_INSPECTION_CACHE_ENABLED is off.
local manualCache = setmetatable({}, {__mode = "k"})

function M.invalidateFluidInspection(target, key)
    local entry = target ~= nil and manualCache[target] or nil
    if entry ~= nil and key ~= nil then entry.results[key] = nil end
end

local function getCacheTime()
    if g_currentMission ~= nil and tonumber(g_currentMission.time) ~= nil then
        return math.max(tonumber(g_currentMission.time) or 0, 0)
    end
    return math.max(tonumber(g_time) or 0, 0)
end

local function getManualCache(target, create)
    if target == nil or ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED == false then return nil end
    local entry = manualCache[target]
    if entry ~= nil and ((target.getIsMotorStarted ~= nil and target:getIsMotorStarted())
        or getCacheTime() > entry.validUntil) then
        manualCache[target], entry = nil, nil
    end
    if entry == nil and create then
        entry = {results = {}, validUntil = 0}
        manualCache[target] = entry
    end
    return entry
end

local function storeManualResult(target, point)
    local entry = getManualCache(target, true)
    if entry == nil then return end
    entry.results[point.key] = {conditionKey = point.conditionKey, conditionColor = point.conditionColor,
        level = point.level, barMode = point.barMode, details = point.details}
    entry.validUntil = getCacheTime()
        + math.max(tonumber(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_TIMEOUT) or 0, 0)
end

-- Shows the cached results on the points; drops them once the cache has lapsed.
local function applyManualCache(target)
    -- Cache off: results live until manual mode is left, as before.
    if ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_ENABLED == false then return end
    local entry = getManualCache(target, false)
    forEachManualPoint(function(key, point)
        if point ~= fluidInspection then
            local result = entry ~= nil and entry.results[key] or nil
            if result ~= nil then
                point.conditionKey, point.conditionColor = result.conditionKey, result.conditionColor
                point.level, point.barMode, point.details = result.level, result.barMode, result.details
                point.inspectedAt = point.inspectedAt or -math.huge
            elseif point.inspectedAt ~= nil then
                point.inspectedAt, point.conditionKey, point.conditionColor = nil, nil, nil
                point.level, point.barMode, point.details = nil, nil, nil
            end
        end
    end)
end

local function getManualLookDuration(target, key)
    local duration = ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_MS
    local entry = getManualCache(target, false)
    if entry ~= nil and entry.results[key] ~= nil then
        local full = tonumber(ADS_Config.CONSUMABLES.VISUAL_INSPECTION_DURATION) or 0
        local cached = tonumber(ADS_Config.CONSUMABLES.PRESHIFT_INSPECTION_CACHE_DURATION) or 0
        if full > 0 then duration = duration * math.max(0, math.min(cached / full, 1)) end
    end
    return duration
end
local inspectionOptions = {
    -- Automatic: the full timed check with its report; manual: the player looks at each point.
    {label = "ads_inspection_automatic", icon = WHEEL_ICON_DIRECTORY .. "automaticInspection.dds"},
    {label = "ads_inspection_manual", icon = "images/icons/inspection/inspection_quick_visual.dds"},
    {label = "ads_vehicle_toolbox", caseTile = 0, action = "toolBox"},
    {label = "ads_inspection_call_mobile_service", icon = WHEEL_ICON_DIRECTORY .. "mobileService.dds", action = "mobileService"},
    {label = "ads_service_interval_button", icon = "images/icons/workshop/workshop_service_interval_monochrome.dds", action = "serviceInterval"},
    {label = "ads_parts_button", icon = WHEEL_ICON_DIRECTORY .. "parts.dds", action = "parts"},
    {label = "ads_spec_workshop_player", icon = WHEEL_ICON_DIRECTORY .. "selfService.dds", action = "selfService"},
    {label = "ads_service_points_dismantle_parts", icon = WHEEL_ICON_DIRECTORY .. "removeAirFilterBattery.dds", action = "dismantle"}
}
local inspectionOptionsWithoutBox = {inspectionOptions[1], inspectionOptions[2],
    inspectionOptions[4], inspectionOptions[5], inspectionOptions[6], inspectionOptions[7], inspectionOptions[8]}
local inspectionOptionsForSale = {inspectionOptions[1], inspectionOptions[2], inspectionOptions[4], inspectionOptions[7]}

-- Own self-propelled vehicles add the tool box sector.
local function hasToolBox(target)
    local player = g_localPlayer
    return target ~= nil and ADS_VehicleToolBox ~= nil and ADS_VehicleToolBox.isEligible(target)
        and player ~= nil and player.farmId ~= nil and target:getOwnerFarmId() == player.farmId
        and not (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(target))
end

local function getInspectionOptions()
    if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then return inspectionOptionsForSale end
    return hasToolBox(vehicle) and inspectionOptions or inspectionOptionsWithoutBox
end
-- Shift+R marker mode: read from this player's HUD preferences on first use, written on every toggle.
local handsEnabled

local function isHandsEnabled()
    if handsEnabled == nil then
        handsEnabled = ADS_Config.HUD ~= nil and ADS_Config.HUD.SHOW_SERVICE_POINTS == true
    end
    return handsEnabled
end
local background, outline, caption, progressTrack, progressFill, progressFrame, backIcon
local probe = {}

local function getSolidMask()
    return CollisionFlag.STATIC_OBJECT + CollisionFlag.BUILDING + CollisionFlag.TERRAIN
        + CollisionFlag.TREE + CollisionFlag.VEHICLE
end

local function getLookObject(player, distance)
    local x, y, z, dx, dy, dz = player:getLookRay()
    if x == nil then return nil end
    local node = RaycastUtil.raycastClosest(x, y, z, dx, dy, dz, distance, getSolidMask())
    while node ~= nil and node ~= 0 do
        local object = g_currentMission:getNodeObject(node)
        if object ~= nil then return object end
        node = getParent(node)
    end
end

function probe:hit(actor)
    local node = actor
    while node ~= nil and node ~= 0 do
        if node == self.vehicle.rootNode or g_currentMission:getNodeObject(node) == self.vehicle then
            return true
        end
        if self.vehicle.components ~= nil then
            for _, component in ipairs(self.vehicle.components) do
                if node == component.node then return true end
            end
        end
        node = getParent(node)
    end
    self.blocked = true
    return false
end

local function isOccluded(vehicle, cx, cy, cz, x, y, z)
    local dx, dy, dz = x - cx, y - cy, z - cz
    local length = math.sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.01 then return false end
    probe.vehicle, probe.blocked = vehicle, false
    raycastAll(cx, cy, cz, dx / length, dy / length, dz / length, length, "hit", probe, getSolidMask(), false, true)
    probe.vehicle = nil
    return probe.blocked
end

local function getDisplayDistance(target)
    local config = ADS_Config.SERVICE_POINTS
    if serviceTool == nil and target ~= nil and target == manualInspectionVehicle then
        return config.MANUAL_DISPLAY_DISTANCE or config.DISPLAY_DISTANCE
    end
    return config.DISPLAY_DISTANCE
end

local function projectAnchor(target, offset, camera, px, py, pz, isInspection)
    local x, y, z = ADS_ServicePoints.getOffsetPosition(target, offset)
    -- Camera-relative presentation must follow slopes and crouching each frame.
    if isInspection then y = math.min(y, inspectionHeadY) end
    -- The central inspection marker may be several meters inside a large body.
    -- Measure horizontally from the body: head-height presentation must not consume reach.
    local horizontalDistance = isInspection and ADS_Utils.getDistanceToVehicleBounds(target, px, py, pz) or nil
    local distance = horizontalDistance
        or math.sqrt((x - px)^2 + (y - py)^2 + (z - pz)^2)
    if distance > getDisplayDistance(target) then return end

    local _, _, depth = worldToLocal(camera, x, y, z)
    if depth >= -getNearClip(camera) then return end
    local sx, sy = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1 then return sx, sy, distance, x, y, z end
end

local function canTarget(target, player)
    if serviceTool == nil then return ADS_ServicePoints.canInspect(target, player) end
    if pourFluidKey ~= nil then
        return target ~= nil and target.spec_AdvancedDamageSystem ~= nil
            and ADS_Workshop.canUseServiceTools(target, player)
    end
    return target ~= nil and target.spec_AdvancedDamageSystem ~= nil and ADS_ServicePoints.canAccess(target, player)
end

local function getPointOffset(target, key)
    if serviceTool == nil then
        if key == "inspection" then return ADS_ServicePoints.getInspectionOffset(target) end
        if points[key].inspectionPoint then return ADS_ServicePoints.getInspectionPointOffset(target, key) end
        if points[key].finding then return ADS_ServicePoints.getFindingOffset(target, points[key].componentId) end
        return ADS_ServicePoints.getInspectionFluidOffset(target, key)
    end
    if usingPart then return ADS_Canisters.getInstallPointOffset(target, key, serviceTool) end
    if usingGrease then return ADS_ServicePoints.getLubricationPointOffset(target, key) end
    if usingRatchet then return ADS_ServicePoints.getMarkerOffset(target, key) end
    if pourFluidKey ~= nil then return ADS_ServicePoints.getFluidAccessOffset(target, key) end
    return ADS_FieldFilters.getPointOffset(target, key, serviceTool)
end

local function getPointBlockKey(target, player, key)
    if serviceTool == nil then
        if dismantleMode and key ~= "inspection" then
            return ADS_ConsumablePack.getDismantlePointBlockKey(player, target, key)
        end
        if not ADS_ServicePoints.canInspect(target, player) then return "ads_service_point_unavailable" end
        local option = key == "inspection" and getInspectionOptions()[inspectionWheel.choice] or nil
        -- Opening a container or service dialog does not perform an inspection.
        if option ~= nil and option.action ~= nil then return end
        if target.getIsMotorStarted ~= nil and target:getIsMotorStarted() then
            return "ads_field_inspection_engine_must_be_stopped"
        end
        if target:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then return "ads_ws_work_status_active" end
        return
    end
    if usingRatchet then return ADS_ServicePoints.getDrainBlockKey(target, player, key) end
    if pourFluidKey ~= nil then return ADS_Canisters.getPourPointBlockKey(serviceTool, target, player) end
    if usingPart then return ADS_Canisters.getInstallPointBlockKey(target, player, key, serviceTool) end
    if usingGrease then
        -- Full of the gun's grease; a full point holding other grease still takes strokes.
        local _, _, tier = adsHandTools.getGunGrease(serviceTool)
        if not ADS_Consumables.canAcceptGrease(target, getGreaseKeys(key), tier) then return GREASE_POINT_FULL end
        return
    end
    return ADS_FieldFilters.getPointBlockKey(target, player, key, serviceTool)
end

local function getProgress()
    if fluidInspection ~= nil then
        return math.min((g_time - fluidInspection.startedAt) / math.max(fluidInspection.lookDuration or 1, 1), 1)
    end
    if serviceTool == nil then return ADS_PlayerInput.getInspectionProgress(vehicle) end
    if usingRatchet then return ADS_PlayerWorkshop.getDrainRatchetProgress() end
    if usingPart then return ADS_Canisters.getInstallProgress(serviceTool) end
    if usingGrease then return nil end
    return ADS_FieldFilters.getProgress()
end

local function getVisibleAnchorAim(target, player, camera, px, py, pz, bestAim)
    if not canTarget(target, player) then return nil end
    local match
    for _, key in ipairs(pointKeys) do
        local offset = getPointOffset(target, key)
        if offset ~= nil then
            local sx, sy, _, x, y, z = projectAnchor(target, offset, camera, px, py, pz, key == "inspection")
            if sx ~= nil then
                local aim = ((0.5 - sx) * g_screenAspectRatio)^2 + (0.5 - sy)^2
                if aim < bestAim then
                    local cx, cy, cz = getWorldTranslation(camera)
                    if not isOccluded(target, cx, cy, cz, x, y, z) then
                        match, bestAim = aim, aim
                    end
                end
            end
        end
    end
    return match
end

local function findTarget(player, camera, config, px, py, pz)
    local direct = getLookObject(player, config.DISPLAY_DISTANCE)
    -- Manual inspection holds its vehicle while the player stays near the body, wherever
    -- they look; only looking straight at another inspectable vehicle switches.
    if serviceTool == nil and vehicle ~= nil and vehicle == manualInspectionVehicle and not vehicle.isDeleted
        and canTarget(vehicle, player) and (direct == nil or direct == vehicle or not canTarget(direct, player)) then
        local distance = ADS_Utils.getDistanceToVehicleBounds(vehicle, px, py, pz)
        if distance ~= nil and distance <= (config.MANUAL_KEEP_DISTANCE or config.DISPLAY_DISTANCE) then return vehicle end
    end
    if canTarget(direct, player) then
        for _, key in ipairs(pointKeys) do
            if getPointOffset(direct, key) ~= nil then return direct end
        end
    end

    -- The front hitch, ground, or empty space can be under the cursor even
    -- when it is visibly over a service marker. Keep the current vehicle in
    -- that case; scan the nearby fleet only when acquiring a fallback target.
    local bestAim = config.VEHICLE_AIM_RADIUS^2
    if getVisibleAnchorAim(vehicle, player, camera, px, py, pz, bestAim) ~= nil then return vehicle end
    if nextNearbyLook ~= nil and g_time < nextNearbyLook then return nil end
    nextNearbyLook = g_time + config.NEARBY_LOOK_INTERVAL_MS

    local best
    local vehicleSystem = g_currentMission.vehicleSystem
    for _, candidate in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if candidate ~= vehicle and candidate.spec_AdvancedDamageSystem ~= nil and not candidate.isDeleted then
            local distance = ADS_Utils.getDistanceToVehicleBounds(candidate, px, py, pz)
            if distance ~= nil and distance <= config.DISPLAY_DISTANCE then
                local aim = getVisibleAnchorAim(candidate, player, camera, px, py, pz, bestAim)
                if aim ~= nil then best, bestAim = candidate, aim end
            end
        end
    end
    return best
end

local function updateLook(player, held, camera, px, py, pz, config, pourKey)
    if serviceTool ~= held or pourFluidKey ~= pourKey then
        M.clear()
        serviceTool = held
        pourFluidKey = pourKey
        usingRatchet = ADS_ServicePoints.isDrainTool(held)
        usingPart = ADS_Canisters ~= nil and ADS_Canisters.isPartHandTool(held)
        usingGrease = adsHandTools ~= nil and adsHandTools.isGreaseGun ~= nil and adsHandTools.isGreaseGun(held)
    end
    if nextLook ~= nil and g_time < nextLook then return end
    if held == nil then
        pointKeys = dismantleMode and dismantlePointKeys
            or (manualInspectionVehicle ~= nil and getManualPointKeys(manualInspectionVehicle) or ADS_ServicePoints.HAND_KEYS)
    elseif usingRatchet then
        pointKeys = ADS_ServicePoints.DRAIN_KEYS
    elseif usingPart then
        pointKeys = ADS_Canisters.getPartPointKeys(held)
    elseif usingGrease then
        pointKeys = ADS_ServicePoints.LUBRICATION_POINT_KEYS
    elseif pourFluidKey ~= nil then
        if pourPointKeys[pourFluidKey] == nil then pourPointKeys[pourFluidKey] = {pourFluidKey} end
        pointKeys = pourPointKeys[pourFluidKey]
    else
        local keys = ADS_FieldFilters.getPointKeys(held)
        if keys == nil then
            M.clear()
            return
        end
        pointKeys = keys
        for _, key in ipairs(keys) do
            if points[key] == nil then points[key] = {key = key, filter = true} end
        end
    end
    nextLook = g_time + config.LOOK_INTERVAL_MS
    local target = findTarget(player, camera, config, px, py, pz)
    if target ~= vehicle then
        manualInspectionVehicle = nil
        dismantleMode = false
        clearFluidInspections()
        inspectionWheel.expanded, inspectionWheel.progress, inspectionWheel.choice = false, 0, nil
        inspectionWheel.transitionAt = nil
        inspectionWheel.selectedChoice, inspectionWheel.needsRelease = nil, false
        if held == nil then pointKeys = ADS_ServicePoints.HAND_KEYS end
        vehicle = target
        focus = nil
        pointPulseStartedAt = nil
        for _, point in pairs(points) do point.nextProbe = 0 end
    end
    if vehicle ~= nil then
        for _, key in ipairs(pointKeys) do
            points[key].offset, points[key].drainOffset = getPointOffset(vehicle, key)
            points[key].partMissing = dismantleMode and key ~= "inspection"
                and not ADS_Consumables.isConsumableInstalled(vehicle, key)
        end
        if held == nil and not dismantleMode and manualInspectionVehicle == vehicle then applyManualCache(vehicle) end
    end
end

function M.clear()
    if previewPoint ~= nil then
        if serviceTool ~= nil then
            if usingPart then ADS_Canisters.cancelInstall(serviceTool, true)
            elseif usingGrease then -- the gun's held action never opens a preview
            elseif usingRatchet then ADS_PlayerWorkshop.stopDrainRatchet() else ADS_FieldFilters.stopClient() end
        end
    end
    previewPoint = nil
    vehicle, focus, serviceTool, nextLook, nextNearbyLook = nil, nil, nil, nil, nil
    pointKeys, usingRatchet, usingPart, usingGrease, pourFluidKey = nil, nil, nil, nil, nil
    pointPulseStartedAt = nil
    manualInspectionVehicle = nil
    dismantleMode = false
    clearFluidInspections()
    inspectionWheel.expanded, inspectionWheel.progress, inspectionWheel.choice = false, 0, nil
    inspectionWheel.transitionAt = nil
    inspectionWheel.selectedChoice, inspectionWheel.needsRelease = nil, false
    boxWheel = {}
    updateMenuHover(pointAudio, nil, nil)
    for _, point in pairs(points) do point.visible = false end
end

function M.toggleHands()
    handsEnabled = not isHandsEnabled()
    if ADS_Config.HUD ~= nil then
        ADS_Config.HUD.SHOW_SERVICE_POINTS = handsEnabled
        if ADS_Config.saveHudSettings ~= nil then ADS_Config.saveHudSettings() end
    end
    M.clear()
end

function M.getHandsEnabled()
    return isHandsEnabled()
end

function M.isInspectionTarget(target)
    local point = previewPoint or focus
    return serviceTool == nil and vehicle == target and point ~= nil and point.visible
        and ((0.5 - point.x) * g_screenAspectRatio)^2 + (0.5 - point.y)^2
            <= (previewPoint ~= nil and CASE_WHEEL_DIAMETER * 0.55 or ADS_Config.SERVICE_POINTS.AIM_RADIUS)^2
end

function M.clearCase()
    if caseWheel.target ~= nil then caseWheel = {} end
end

local function getWheelProgress(elapsed)
    return math.max(0, math.min(1, elapsed / ADS_Config.SERVICE_POINTS.MENU_OPEN_MS))
end

local function getWheelVisuals(progress)
    -- The original service-point arcs expand from the hub before their icons fade in.
    return 1 - 0.72 * (1 - progress)^3, math.max(0, (progress - 0.20) / 0.80)
end

local function updateInspectionWheelProgress()
    if inspectionWheel.transitionAt == nil then return end
    local progress = getWheelProgress(g_time - inspectionWheel.transitionAt)
    inspectionWheel.progress = inspectionWheel.expanded and progress or 1 - progress
end

local function closeInspectionChoice()
    inspectionWheel.selectedChoice = inspectionWheel.choice
    inspectionWheel.selectionProgress = inspectionWheel.progress
    inspectionWheel.expanded, inspectionWheel.choice, inspectionWheel.needsRelease = false, nil, true
    inspectionWheel.transitionAt = g_time - (1 - inspectionWheel.progress) * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS
    updateMenuHover(pointAudio, nil, nil)
    focus = nil
end

local function getCaseProgress()
    if caseWheel.transitionAt == nil then return 0 end
    local progress = getWheelProgress(g_time - caseWheel.transitionAt)
    return caseWheel.expanded and progress or 1 - progress
end

local function setCaseExpanded(expanded)
    if expanded == (caseWheel.expanded == true) then return end
    local progress = getCaseProgress()
    caseWheel.expanded = expanded
    caseWheel.transitionAt = g_time - ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * (expanded and progress or 1 - progress)
end

local function updatePendingTransfer(player)
    local pending = pendingTransfer
    if pending == nil then return end
    local complete
    if pending.returning then
        complete = ADS_ToolCase.hasReturnedItem(pending.target, player, pending.item)
    else
        complete = ADS_ToolCase.hasTakenItem(pending.target, player, pending.action)
    end
    if complete then
        pendingTransfer = nil
        if ADS_Audio ~= nil then ADS_Audio.play2D(pending.returning and "ui.toolCase.return" or "ui.toolCase.take") end
    elseif g_time >= pending.expiresAt or pending.target.isDeleted then
        pendingTransfer = nil
    end
end

local function getCaseProjection(case, player)
    local marker = ADS_ToolCase.getMarker(case, player)
    if marker == nil then return end
    local x, y, z = getWorldTranslation(marker)
    local sx, sy, depth = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1 and depth >= 0 and depth <= 1 then
        return sx, sy, x, y, z
    end
end

local function getCaseAim(sx, sy)
    return (0.5 - sx) * g_screenAspectRatio, 0.5 - sy
end

-- ==========================================================
--                     VEHICLE TOOL BOX
-- ==========================================================

local function getBoxConfig()
    return ADS_Config.HAND_TOOLS.VEHICLE_TOOL_BOX
end

local function getBoxProgress()
    if boxWheel.transitionAt == nil then return 0 end
    local progress = getWheelProgress(g_time - boxWheel.transitionAt)
    return boxWheel.expanded and progress or 1 - progress
end

local function setBoxExpanded(expanded)
    if expanded == (boxWheel.expanded == true) then return end
    local progress = getBoxProgress()
    boxWheel.expanded = expanded
    boxWheel.transitionAt = g_time - ADS_Config.SERVICE_POINTS.MENU_OPEN_MS * (expanded and progress or 1 - progress)
end

local function refreshBoxOptions(target, player)
    boxWheel.options = ADS_VehicleToolBox.getMenuOptions(target, player)
    local used, count = ADS_VehicleToolBox.getUsedCount(target)
    boxWheel.title = string.format(g_i18n:getText("ads_vehicle_toolbox_title"), used, count)
    boxWheel.nextRefresh = g_time + getBoxConfig().MENU_REFRESH_MS
end

-- The inspection wheel folds first; the box wheel then unfolds in its place.
local function openBoxWheel(target, player)
    boxWheel = {vehicle = target, player = player, expanded = true,
        transitionAt = g_time + inspectionWheel.progress * ADS_Config.SERVICE_POINTS.MENU_OPEN_MS}
    refreshBoxOptions(target, player)
end

local function isBoxWheelShown()
    return boxWheel.vehicle ~= nil and boxWheel.vehicle == vehicle and getBoxProgress() > 0
end

local function updateBoxWheel(player, point)
    if boxWheel.vehicle == nil then return end
    if boxWheel.vehicle ~= vehicle or boxWheel.player ~= player or vehicle == nil or vehicle.isDeleted
        or not point.visible then
        boxWheel = {}
        return
    end
    local dx, dy = getCaseAim(point.x, point.y)
    local radius = math.sqrt(dx * dx + dy * dy)
    if boxWheel.expanded and radius > CASE_WHEEL_DIAMETER * 0.55 then setBoxExpanded(false) end
    local progress = getBoxProgress()
    if not boxWheel.expanded and progress == 0 then
        boxWheel = {}
        return
    end
    if g_time >= (boxWheel.nextRefresh or 0) then refreshBoxOptions(vehicle, player) end
    boxWheel.choice = nil
    local options = boxWheel.options or {}
    if boxWheel.expanded and progress > 0.20 and #options > 0 then
        local scale = getWheelVisuals(progress)
        boxWheel.choice = getWheelChoice(dx, dy, radius, CASE_WHEEL_DIAMETER * scale, #options)
    end
    updateMenuHover(boxWheel, vehicle, boxWheel.choice)
end

local function updateBoxTransfer(player)
    local transfer = boxTransfer
    if transfer == nil then return end
    local free = player:getHeldHandTool() == nil and not player:getAreHandsHoldingObject()
    if (transfer.returning and free) or (not transfer.returning and not free) then
        boxTransfer = nil
        -- A taken item must not go straight back in while the crosshair still rests on the marker.
        if not transfer.returning then storeMarker.needsRelease = true end
        if ADS_Audio ~= nil then ADS_Audio.play2D(transfer.returning and "ui.toolCase.return" or "ui.toolCase.take") end
    elseif g_time >= transfer.expiresAt or transfer.vehicle.isDeleted then
        boxTransfer = nil
    end
end

-- The store marker sits where the inspection marker does, at most at eye height.
local function getStoreAnchor(target, player)
    local offset = ADS_ServicePoints.getInspectionOffset(target)
    if offset == nil then return nil end
    local x, y, z = ADS_ServicePoints.getOffsetPosition(target, offset)
    local _, eyeY = player:getLookRay()
    if eyeY ~= nil then y = math.min(y, eyeY) end
    return x, y, z
end

local function projectStoreAnchor(target, player, camera)
    local x, y, z = getStoreAnchor(target, player)
    if x == nil then return nil end
    local _, _, depth = worldToLocal(camera, x, y, z)
    if depth >= -getNearClip(camera) then return nil end
    local sx, sy = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1 then return sx, sy, x, y, z end
end

local function canStoreInto(candidate, player, px, py, pz)
    if not hasToolBox(candidate) then return false end
    local distance = ADS_Utils.getDistanceToVehicleBounds(candidate, px, py, pz)
    return distance ~= nil and distance <= ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE
end

local function findStoreTarget(player, camera)
    local px, py, pz = getWorldTranslation(player.rootNode)
    local direct = getLookObject(player, ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE + 2)
    if direct ~= nil and canStoreInto(direct, player, px, py, pz) then return direct end
    local best, bestAim = nil, getBoxConfig().MARKER_AIM_RADIUS ^ 2
    local vehicleSystem = g_currentMission.vehicleSystem
    for _, candidate in pairs(vehicleSystem ~= nil and vehicleSystem.vehicles or {}) do
        if candidate.spec_motorized ~= nil and not candidate.isDeleted and canStoreInto(candidate, player, px, py, pz) then
            local sx, sy = projectStoreAnchor(candidate, player, camera)
            if sx ~= nil then
                local aim = ((0.5 - sx) * g_screenAspectRatio) ^ 2 + (0.5 - sy) ^ 2
                if aim < bestAim then best, bestAim = candidate, aim end
            end
        end
    end
    return best
end

local function updateStoreMarker(player)
    updateBoxTransfer(player)
    local _, _, mode = ADS_VehicleToolBox.getHeldItem(player)
    if mode == nil or boxTransfer ~= nil then
        local needsRelease = storeMarker.needsRelease
        storeMarker = {needsRelease = needsRelease}
        return
    end
    if storeMarker.player ~= player then storeMarker = {player = player, needsRelease = storeMarker.needsRelease} end
    storeMarker.visible, storeMarker.focused = false, false
    -- An open tool case keeps the hand; its return marker comes first.
    if M.getOpenCase(player) ~= nil then return end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return end
    local config = ADS_Config.SERVICE_POINTS
    if g_time >= (storeMarker.nextLook or 0) then
        storeMarker.nextLook = g_time + config.NEARBY_LOOK_INTERVAL_MS
        local target = findStoreTarget(player, camera)
        if target ~= storeMarker.target then storeMarker.nextProbe = 0 end
        storeMarker.target = target
        if target ~= nil then
            storeMarker.enabled, storeMarker.text, storeMarker.warning = ADS_VehicleToolBox.getStoreChoice(target, player)
        end
    end
    local target = storeMarker.target
    if target == nil or target.isDeleted or storeMarker.text == nil then return end
    local sx, sy, x, y, z = projectStoreAnchor(target, player, camera)
    if sx == nil then return end
    if g_time >= (storeMarker.nextProbe or 0) then
        local cx, cy, cz = getWorldTranslation(camera)
        storeMarker.occluded = isOccluded(target, cx, cy, cz, x, y, z)
        storeMarker.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if storeMarker.occluded then return end
    local dx, dy = getCaseAim(sx, sy)
    local aimed = dx * dx + dy * dy <= (CASE_MARKER_DIAMETER * 0.5) ^ 2
    if not aimed then storeMarker.needsRelease = false end
    storeMarker.x, storeMarker.y, storeMarker.visible = sx, sy, true
    storeMarker.focused = aimed and not storeMarker.needsRelease
    updateMenuHover(storeMarker, target, storeMarker.focused and "store" or nil)
end

local function getBoxChoiceText(player)
    if boxTransfer ~= nil then return nil end
    if boxWheel.vehicle ~= nil and boxWheel.player == player then
        if not boxWheel.expanded or boxWheel.choice == nil then return nil end
        local option = boxWheel.options ~= nil and boxWheel.options[boxWheel.choice] or nil
        return option ~= nil and option.enabled and option.text or nil
    end
    if storeMarker.visible and storeMarker.focused and storeMarker.enabled and storeMarker.player == player then
        return storeMarker.text
    end
end

local function selectBoxChoice(player)
    if boxTransfer ~= nil then return end
    local timeout = g_time + getBoxConfig().TRANSFER_TIMEOUT_MS
    if boxWheel.vehicle ~= nil and boxWheel.player == player then
        if not boxWheel.expanded or boxWheel.choice == nil then return end
        local target, slot = boxWheel.vehicle, boxWheel.choice
        local option = ADS_VehicleToolBox.getMenuOptions(target, player)[slot]
        if option == nil or not option.enabled or not ADS_VehicleToolBox.request(target, slot) then
            M.playDenied()
            return
        end
        -- Taking a tool out of the vehicle box: the equip sound instead of the menu select.
        playMenuSound("equip")
        boxTransfer = {vehicle = target, returning = false, expiresAt = timeout}
        setBoxExpanded(false)
        updateBoxTransfer(player)
        return
    end
    if storeMarker.visible and storeMarker.focused and storeMarker.enabled and storeMarker.player == player then
        local target = storeMarker.target
        if not ADS_VehicleToolBox.request(target, ADS_VehicleToolBox.ACTION_STORE) then
            M.playDenied()
            return
        end
        -- Storing has the tool box's own return sound; no menu select on top.
        boxTransfer = {vehicle = target, returning = true, expiresAt = timeout}
        storeMarker.focused = false
        updateBoxTransfer(player)
    end
end

function M.updateCase(player)
    if ADS_ToolCase == nil or player == nil or not player.isControlled or player:getIsInVehicle()
        or g_gui:getIsGuiVisible() then
        M.clearCase()
        storeMarker = {}
        return
    end
    if ADS_VehicleToolBox ~= nil then updateStoreMarker(player) end
    updatePendingTransfer(player)
    local held = player:getHeldHandTool() or (player:getAreHandsHoldingObject() and true or nil)
    local animating = caseWheel.expanded or getCaseProgress() > 0
    local awaiting = pendingTransfer ~= nil and pendingTransfer.target == caseWheel.target
    local returning = held ~= nil and (caseWheel.returnAction ~= nil or caseWheel.options ~= nil)
    local retaining = caseWheel.player == player and (animating or awaiting or returning)
    local target = retaining and caseWheel.target or ADS_ToolCase.getAimedCase(player)
    local sx, sy, x, y, z = getCaseProjection(target, player)
    if retaining and not animating and sx ~= nil then
        local dx, dy = getCaseAim(sx, sy)
        if dx * dx + dy * dy > (CASE_WHEEL_DIAMETER * 0.55)^2 then
            target = ADS_ToolCase.getAimedCase(player)
            sx, sy, x, y, z = getCaseProjection(target, player)
        end
    end
    if sx == nil then
        M.clearCase()
        return
    end
    if target ~= caseWheel.target or player ~= caseWheel.player then
        M.clearCase()
        caseWheel.target, caseWheel.player = target, player
    end
    local wasExpanded = caseWheel.expanded
    caseWheel.x, caseWheel.y, caseWheel.choice, caseWheel.returnFocused = sx, sy, nil, false
    local dx, dy = getCaseAim(sx, sy)
    local radius = math.sqrt(dx * dx + dy * dy)
    local aimedAtMarker = radius <= CASE_MARKER_DIAMETER * 0.5
    local canExpand = held == nil and pendingTransfer == nil
        and (aimedAtMarker or (caseWheel.expanded == true and radius <= CASE_WHEEL_DIAMETER * 0.55))
    setCaseExpanded(canExpand)

    if caseWheel.nextRefresh == nil or g_time >= caseWheel.nextRefresh or caseWheel.held ~= held then
        local camera = g_cameraManager:getActiveCamera()
        if camera == nil or camera == 0 then
            M.clearCase()
            return
        end
        local cx, cy, cz = getWorldTranslation(camera)
        if isOccluded(target, cx, cy, cz, x, y, z) then
            M.clearCase()
            return
        end
        caseWheel.held = held
        caseWheel.returnAction, caseWheel.returnText = ADS_ToolCase.getReturnChoice(target, player)
        if canExpand then caseWheel.options = ADS_ToolCase.getMenuOptions(target, player) end
        caseWheel.nextRefresh = g_time + ADS_Config.HAND_TOOLS.TOOL_CASE.MENU_REFRESH_MS
    end
    if canExpand and caseWheel.options == nil then
        caseWheel.options = ADS_ToolCase.getMenuOptions(target, player)
    end
    local progress = getCaseProgress()
    caseWheel.returnFocused = progress == 0 and aimedAtMarker and caseWheel.returnAction ~= nil and pendingTransfer == nil
    if canExpand and not wasExpanded and caseWheel.options ~= nil and #caseWheel.options > 0 then
        playMenuSound("open")
    end
    if canExpand and progress > 0.20 then
        local scale = getWheelVisuals(progress)
        local diameter = CASE_WHEEL_DIAMETER * scale
        caseWheel.choice = getWheelChoice(dx, dy, radius, diameter, caseWheel.options ~= nil and #caseWheel.options or 0)
    end
    updateMenuHover(caseWheel, target, caseWheel.returnFocused and "return" or caseWheel.choice)
end

function M.getOpenCase(player)
    if (caseWheel.expanded or getCaseProgress() > 0 or caseWheel.returnFocused)
        and caseWheel.player == player and not g_gui:getIsGuiVisible()
        and ADS_ToolCase.getMarker(caseWheel.target, player) ~= nil then
        return caseWheel.target
    end
end

function M.getCaseChoice(player)
    if M.getOpenCase(player) == nil then
        return ADS_VehicleToolBox ~= nil and getBoxChoiceText(player) or nil
    end
    if caseWheel.returnFocused then return caseWheel.returnText end
    local choice = caseWheel.choice ~= nil and caseWheel.options ~= nil and caseWheel.options[caseWheel.choice]
    if choice and choice.enabled and caseWheel.expanded then return choice.text end
end

--- Bare-hands click on a dimmed sector of the open tool case or vehicle tool box wheel.
--- Such a click has no input action of its own; the hands' primary action asks here.
function M.isDeniedCaseChoice(player)
    if M.getOpenCase(player) ~= nil then
        if caseWheel.returnFocused or not caseWheel.expanded or caseWheel.choice == nil then return false end
        local option = caseWheel.options ~= nil and caseWheel.options[caseWheel.choice] or nil
        return option ~= nil and not option.enabled
    end
    if boxTransfer == nil and boxWheel.vehicle ~= nil and boxWheel.player == player
        and boxWheel.expanded and boxWheel.choice ~= nil then
        local option = boxWheel.options ~= nil and boxWheel.options[boxWheel.choice] or nil
        return option ~= nil and not option.enabled
    end
    return false
end

function M.selectCaseChoice(player)
    local case = M.getOpenCase(player)
    if case == nil and ADS_VehicleToolBox ~= nil then
        selectBoxChoice(player)
        return
    end
    if case == nil or pendingTransfer ~= nil then return end
    local action, item
    local returning = caseWheel.returnFocused
    if returning then
        local _
        action, _, item = ADS_ToolCase.getReturnChoice(case, player)
    elseif caseWheel.expanded and caseWheel.choice ~= nil and player:getHeldHandTool() == nil then
        local options = ADS_ToolCase.getMenuOptions(case, player)
        local option = options ~= nil and options[caseWheel.choice]
        if option and option.enabled then action = caseWheel.choice end
    end
    if action == nil or not ADS_ToolCase.request(case, action) then
        if returning or caseWheel.choice ~= nil then M.playDenied() end
        return
    end
    -- Play the case transfer sound once the item has reached its destination.
    if not returning then playMenuSound("equip") end
    pendingTransfer = {target = case, action = action, returning = returning, item = item,
        expiresAt = g_time + ADS_Config.HAND_TOOLS.TOOL_CASE.MENU_TRANSFER_TIMEOUT_MS}
    setCaseExpanded(false)
    caseWheel.nextRefresh = nil
    updatePendingTransfer(player)
end

local function projectPoint(point, camera, px, py, pz)
    local config = ADS_Config.SERVICE_POINTS
    point.visible = false
    local offset = point.offset
    if vehicle == nil or vehicle.isDeleted or offset == nil then return end
    local sx, sy, distance, x, y, z = projectAnchor(vehicle, offset, camera, px, py, pz, point.key == "inspection")
    if sx == nil then return end

    local aimX, aimY = (0.5 - sx) * g_screenAspectRatio, 0.5 - sy
    local aim = aimX^2 + aimY^2
    if g_time >= point.nextProbe then
        local cx, cy, cz = getWorldTranslation(camera)
        point.occluded = isOccluded(vehicle, cx, cy, cz, x, y, z)
        point.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if point.occluded then return end

    local fade = math.max(0, 1 - distance / getDisplayDistance(vehicle))
    point.x, point.y, point.diameter, point.fade = sx, sy, 0.025 + 0.014 * fade, fade
    point.visible = true
    point.distance = distance
    if aim > config.AIM_RADIUS^2 then return end
    if pourFluidKey ~= nil then
        if distance <= config.FLUID_ACCESS.POUR_DISTANCE then return aim end
    elseif serviceTool == nil then
        if distance <= (point.key == "inspection" and config.INSPECTION_USE_DISTANCE or config.USE_DISTANCE) then return aim end
    elseif ADS_ServicePoints.isDrainWithinReach(vehicle, point.drainOffset, px, py, pz) then return aim end
end

function M.getPartInstallTarget(handTool)
    if not usingPart or serviceTool ~= handTool or vehicle == nil or vehicle.isDeleted then return nil end
    local point, player = previewPoint or focus, handTool:getCarryingPlayer()
    if point == nil or player == nil or player.rootNode == nil or player.rootNode == 0 then return nil end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then return nil end
    if projectPoint(point, camera, getWorldTranslation(player.rootNode)) ~= nil then return vehicle end
end

function M.getPourTarget(handTool)
    if pourFluidKey == nil or handTool ~= serviceTool or focus == nil or vehicle == nil or vehicle.isDeleted
        or ADS_Canisters.getHeldPourKey(handTool) ~= pourFluidKey then return nil end
    local player = handTool:getCarryingPlayer()
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 or player == nil or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or g_gui:getIsGuiVisible() then return nil end
    if projectPoint(focus, camera, getWorldTranslation(player.rootNode)) ~= nil then return vehicle end
end

function M.update(player, held, allowFocus, pourKey)
    if (held == nil and not isHandsEnabled()) or not player.isControlled or player:getIsInVehicle()
        or player:getAreHandsHoldingObject() or player.rootNode == nil or player.rootNode == 0 or g_gui:getIsGuiVisible() then
        M.clear()
        return
    end
    local camera = g_cameraManager:getActiveCamera()
    if camera == nil or camera == 0 then
        M.clear()
        return
    end
    local config = ADS_Config.SERVICE_POINTS
    local px, py, pz = getWorldTranslation(player.rootNode)
    if held == nil then
        local _, headY = player:getLookRay()
        if headY == nil then
            M.clear()
            return
        end
        inspectionHeadY = headY
    end
    if previewPoint ~= nil then
        fluidInspection = nil
        updateInspectionWheelProgress()
        local point = previewPoint
        if held ~= serviceTool or not allowFocus or vehicle.isDeleted then
            M.clear()
        elseif getProgress() == nil then
            previewPoint = nil
            inspectionWheel.selectedChoice = nil
        else
            if g_time >= point.nextBlockCheck then
                if getPointBlockKey(vehicle, player, point.key) ~= nil then
                    M.clear()
                    return
                end
                point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
            end
            projectPoint(point, camera, px, py, pz)
            return
        end
    end
    updateLook(player, held, camera, px, py, pz, config, pourKey)
    if pointKeys == nil then return end
    local previousFocus = focus
    local previousChoice = inspectionWheel.choice
    focus = nil
    local bestAim = math.huge
    for _, key in ipairs(pointKeys) do
        local point = points[key]
        local aim = projectPoint(point, camera, px, py, pz)
        if aim ~= nil and allowFocus and (aim < bestAim or (aim == bestAim and point.distance < focus.distance)) then
            focus, bestAim = point, aim
        end
    end
    if fluidInspection ~= nil then
        if focus ~= fluidInspection or held ~= nil or not allowFocus then
            fluidInspection = nil
        elseif getPointBlockKey(vehicle, player, fluidInspection.key) ~= nil then
            fluidInspection = nil
        elseif g_time - fluidInspection.startedAt >= (fluidInspection.lookDuration or config.MANUAL_INSPECTION_MS)
            and fluidInspection.dismantling then
            -- Dismantle hold done: the part comes off; no condition, sound or cache.
            local key = fluidInspection.key
            fluidInspection.dismantling, fluidInspection = false, nil
            if ADS_ConsumablePack.requestDismantleToHand(vehicle, key, true) then
                focus, nextLook = nil, nil
            end
        elseif g_time - fluidInspection.startedAt >= (fluidInspection.lookDuration or config.MANUAL_INSPECTION_MS) then
            -- Same wording and colours as the inspection window; only fluids carry a dipstick.
            if fluidInspection.finding then
                fluidInspection.conditionKey, fluidInspection.conditionColor =
                    ADS_InspectionDialog.getFindingCondition(vehicle, fluidInspection.componentId)
                fluidInspection.level, fluidInspection.barMode = nil, nil
            else
                fluidInspection.conditionKey, fluidInspection.conditionColor, fluidInspection.level,
                    fluidInspection.barMode = ADS_InspectionDialog.getInspectionPointCondition(vehicle, fluidInspection.key)
                -- Grade badges and hours since replacement, as in the inspection window.
                fluidInspection.details = ADS_InspectionDialog.getInspectionPointDetails(vehicle, fluidInspection.key)
            end
            fluidInspection.inspectedAt = g_time
            if not fluidInspection.wasKnown then playMenuSound("result") end
            storeManualResult(vehicle, fluidInspection)
            fluidInspection = nil
        end
    end
    if held == nil and manualInspectionVehicle ~= nil and manualInspectionVehicle == vehicle then
        -- Manual inspection open: the centre marker is a plain "back" button, no wheel.
        -- The wheel that chose manual mode still finishes folding.
        updateInspectionWheelProgress()
        inspectionWheel.choice = nil
        if inspectionWheel.progress > 0 then focus = nil end
        local point = points.inspection
        local dx, dy = getCaseAim(point.x or 0, point.y or 0)
        if inspectionWheel.needsRelease and dx * dx + dy * dy > (CASE_WHEEL_DIAMETER * 0.55)^2 then
            inspectionWheel.needsRelease = false
        end
        if focus == point and inspectionWheel.needsRelease then focus = nil end
    elseif held == nil then
        local point = points.inspection
        local dx, dy = getCaseAim(point.x or 0, point.y or 0)
        local radius = math.sqrt(dx * dx + dy * dy)
        if inspectionWheel.progress == 0 and radius > CASE_WHEEL_DIAMETER * 0.55 then
            inspectionWheel.needsRelease = false
        end
        local expand = not inspectionWheel.needsRelease and boxWheel.vehicle == nil
            and allowFocus and point.visible and point.distance <= config.INSPECTION_USE_DISTANCE
            and (radius <= point.diameter * 0.5
                or (inspectionWheel.expanded and radius <= CASE_WHEEL_DIAMETER * 0.55))
        if expand ~= inspectionWheel.expanded then
            if expand then playMenuSound("open") end
            inspectionWheel.expanded = expand
            inspectionWheel.transitionAt = g_time - (expand and inspectionWheel.progress or 1 - inspectionWheel.progress)
                * config.MENU_OPEN_MS
        end
        updateInspectionWheelProgress()
        if not inspectionWheel.expanded and inspectionWheel.progress == 0 then inspectionWheel.selectedChoice = nil end
        inspectionWheel.choice = nil
        if expand and inspectionWheel.progress > 0.20 then
            local scale = getWheelVisuals(inspectionWheel.progress)
            local diameter = CASE_WHEEL_DIAMETER * scale
            inspectionWheel.choice = getWheelChoice(dx, dy, radius, diameter, #getInspectionOptions())
        end
        if inspectionWheel.expanded then
            focus = point
        end
        if focus == point and inspectionWheel.needsRelease then focus = nil end
        updateBoxWheel(player, point)
        -- The open tool box owns the click; no point under it may take focus.
        if boxWheel.vehicle ~= nil then focus = nil end
    end
    local hoverChoice = focus
    if held == nil and focus == points.inspection then hoverChoice = inspectionWheel.choice end
    updateMenuHover(pointAudio, vehicle, hoverChoice)
    if focus == nil then return end
    local point = focus
    if held == nil and point.key == "inspection" and manualInspectionVehicle == vehicle then
        -- Leaving manual inspection is never locked by the engine or the vehicle status.
        point.blockKey = nil
    elseif point ~= previousFocus or (point.key == "inspection" and inspectionWheel.choice ~= previousChoice)
        or g_time >= point.nextBlockCheck then
        point.blockKey = getPointBlockKey(vehicle, player, point.key)
        point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
    end
end

local function getPointLabel(point)
    if serviceTool == nil and point.key == "inspection" and manualInspectionVehicle ~= nil
        and manualInspectionVehicle == vehicle then
        return g_i18n.hasText ~= nil and g_i18n:hasText(BACK_LABEL) and BACK_LABEL
            or (dismantleMode and "ads_service_points_dismantle_parts" or "ads_inspection_manual")
    end
    if serviceTool == nil and point.key == "inspection" then
        local option = getInspectionOptions()[inspectionWheel.choice]
        return option ~= nil and option.label or "ads_inspection_dialog_title"
    end
    if serviceTool == nil then
        if dismantleMode then return "ads_inspection_action_remove" end
        -- Inspection points use the window's own titles, never the drain or filter name variants.
        if point.inspectionPoint then return point.title end
        -- A finding names its component only once it has been looked at.
        if point.finding then return point.conditionKey ~= nil and point.title or FINDING_UNKNOWN_TITLE end
        local defaultKey = point.key == "motorOil" and "ads_ws_consumable_motor_oil" or point.title
        return ADS_Consumables.getConsumableNameKey(vehicle, point.key, defaultKey)
    end
    if usingPart then return "ads_part_install_action" end
    if pourFluidKey ~= nil then return "ads_canister_pour" end
    if usingGrease then
        return "ads_hint_lubricate_" .. getGreaseName(point.key)
    end
    if point.filter then return ADS_FieldFilters.getActionLabel(serviceTool) end
    if point.key == "transmissionHydraulicOil"
        and ADS_Consumables.getConsumableNameKey(vehicle, point.key, point.title) ~= point.title then
        return "ads_service_point_drain_transmission_oil"
    end
    return point.label
end

function M.getFocus()
    if focus ~= nil and pourFluidKey == nil then
        return vehicle, focus.blockKey, getPointLabel(focus)
    end
end

--- Owner client: the vehicle and lubrication point the held grease gun aims at, or nil;
--- the block key is the HUD's last check (the gun checks the point again on press).
function M.getGreaseTarget(handTool)
    if not usingGrease or handTool == nil or serviceTool ~= handTool or focus == nil
        or vehicle == nil or vehicle.isDeleted then return nil end
    return vehicle, focus.key, focus.blockKey
end

function M.startAction(player)
    -- These tools own their held actions.
    if usingGrease or pourFluidKey ~= nil then return end
    if usingPart and ADS_Canisters.isInstallInProgress(serviceTool) then
        ADS_Canisters.cancelInstall(serviceTool, true)
        previewPoint = nil
        return
    end
    if previewPoint ~= nil or focus == nil or player:getHeldHandTool() ~= serviceTool then return end
    local target, point = vehicle, focus
    if fluidInspection ~= nil then return end
    if serviceTool == nil and point.key == "inspection" and manualInspectionVehicle ~= nil
        and manualInspectionVehicle == target then
        -- Back: the wheel returns; results stay in the manual cache.
        playMenuSound("select")
        manualInspectionVehicle = nil
        dismantleMode = false
        clearFluidInspections()
        pointKeys, nextLook = ADS_ServicePoints.HAND_KEYS, nil
        -- The wheel opens right under the cursor; the back click itself is consumed.
        inspectionWheel.needsRelease = false
        focus = nil
        return
    end
    local blockKey = getPointBlockKey(target, player, point.key)
    if blockKey ~= nil then
        point.blockKey = blockKey
        M.playDenied()
        return
    end
    if serviceTool == nil and point.key ~= "inspection" then
        if dismantleMode then
            -- The ring fills for DISMANTLE_HOLD_MS first; looking away cancels, as a manual look.
            point.dismantling = true
            point.lookDuration = math.max(tonumber(ADS_Config.SERVICE_POINTS.DISMANTLE_HOLD_MS) or 0, 1)
            point.startedAt = g_time
            fluidInspection = point
            playMenuSound("select")
            return
        end
        if vehicle ~= manualInspectionVehicle then return end
        point.dismantling = false
        point.lookDuration = getManualLookDuration(target, point.key)
        -- The result sound marks only the first reveal, not re-looks at a known point.
        point.wasKnown = point.conditionKey ~= nil
        point.startedAt, point.inspectedAt = g_time, nil
        point.conditionKey, point.conditionColor, point.level, point.barMode = nil, nil, nil, nil
        point.details = nil
        fluidInspection = point
        playMenuSound("select")
        return
    end
    if point.key == "inspection" then
        if inspectionWheel.choice == nil then return end
        local option = getInspectionOptions()[inspectionWheel.choice]
        if option.action ~= nil then
            playMenuSound("select")
            if option.action == "toolBox" then
                openBoxWheel(target, player)
                closeInspectionChoice()
            elseif option.action == "dismantle" then
                manualInspectionVehicle, dismantleMode = target, true
                clearFluidInspections()
                pointKeys, nextLook = dismantlePointKeys, nil
                closeInspectionChoice()
            else
                M.clear()
                if option.action == "mobileService" then
                    ADS_WorkshopDialog.show(target, AdvancedDamageSystem.WORKSHOP.MOBILE, nil, {callOut = true})
                elseif option.action == "serviceInterval" then
                    ADS_ServiceIntervalDialog.show(target)
                elseif option.action == "parts" then
                    ADS_PartsDialog.show(target)
                elseif option.action == "selfService" then
                    ADS_WorkshopDialog.show(target, AdvancedDamageSystem.WORKSHOP.PLAYER)
                end
            end
            return
        end
        if inspectionWheel.choice == 2 then
            playMenuSound("select")
            manualInspectionVehicle = target
            pointKeys, nextLook = getManualPointKeys(target), nil
            applyManualCache(target)
            closeInspectionChoice()
            return
        end
        if ADS_PlayerInput.startInspection(target) then
            playMenuSound("select")
            closeInspectionChoice()
            previewPoint = point
        else
            M.playDenied()
        end
        return
    end
    if usingPart then
        ADS_Canisters.requestInstall(serviceTool)
        if ADS_Canisters.isInstallInProgress(serviceTool) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            M.playDenied()
        end
        return
    end
    if point.filter then
        if ADS_FieldFilters.startClient(target, point.key, player, serviceTool) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            M.playDenied()
        end
        return
    end
    if ADS_PlayerWorkshop.startDrainRatchet(target, serviceTool, function()
        ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.SPILL_DRAIN)
    end) then
        if ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.BEGIN_SPILL_DRAIN) then
            playMenuSound("select")
            previewPoint, focus = point, nil
        else
            ADS_PlayerWorkshop.stopDrainRatchet()
            M.playDenied()
        end
    else
        M.playDenied()
    end
end

-- The inspection window's RoundCorner look in the HUD: a rectangle with rounded ends, built
-- from one rectangle per pixel row of the corners, so nothing overlaps under alpha.
local function getPixelSize()
    local w = tonumber(g_screenWidth) or 1920
    local h = tonumber(g_screenHeight) or 1080
    return 1 / math.max(w, 1), 1 / math.max(h, 1)
end

local function drawRoundedRect(x, y, width, height, radius, r, g, b, alpha)
    if width <= 0 or height <= 0 or alpha <= 0 then return end
    local pxW, pxH = getPixelSize()
    local rows = math.floor(math.min(radius, height * 0.5, width * 0.5 / pxW * pxH) / pxH + 0.5)
    if rows < 1 then
        drawFilledRect(x, y, width, height, r, g, b, alpha)
        return
    end
    local radiusPx = rows
    for i = 0, rows - 1 do
        local dy = radiusPx - i - 0.5
        local inset = (radiusPx - math.sqrt(math.max(radiusPx * radiusPx - dy * dy, 0))) * pxW
        local rowWidth = width - 2 * inset
        if rowWidth > 0 then
            drawFilledRect(x + inset, y + i * pxH, rowWidth, pxH, r, g, b, alpha)
            drawFilledRect(x + inset, y + height - (i + 1) * pxH, rowWidth, pxH, r, g, b, alpha)
        end
    end
    local middle = height - 2 * rows * pxH
    if middle > 0 then drawFilledRect(x, y + rows * pxH, width, middle, r, g, b, alpha) end
end

local function toUpper(text)
    if utf8ToUpper ~= nil then return utf8ToUpper(text) end
    return string.upper(text)
end

-- Inspection window colours for the level scale (preset_adsInspectionText / limit marks).
local SCALE_LEVEL_MARK = {0.8513, 0.8513, 0.8513}
local SCALE_LIMIT_MARK = {0.62, 0.62, 0.62}

local function drawCentered(overlay, x, y, height, color, alpha)
    local width = height / g_screenAspectRatio
    overlay:setPosition(x - width * 0.5, y - height * 0.5)
    overlay:setDimension(width, height)
    overlay:setColor(color[1], color[2], color[3], alpha)
    overlay:render()
end

local function createMask(column, row)
    local overlay = Overlay.new(modDirectory .. MARKER_TEXTURE, 0, 0, 0, 0)
    overlay:setUVs(GuiUtils.getUVs({column * MASK_SIZE, (row or 0) * MASK_SIZE, MASK_SIZE, MASK_SIZE},
        {2 * MASK_SIZE, 2 * MASK_SIZE}))
    return overlay
end

local function drawSector(x, y, diameter, count, index, selected, alpha)
    local sector = getWheelLayout(count)[index]
    if sector.masks == nil then
        sector.masks = {}
        for layer = 0, 1 do
            local tile = (count - 1) * 2 + layer
            local overlay = Overlay.new(modDirectory .. WHEEL_TEXTURE, 0, 0, 0, 0)
            overlay:setUVs(GuiUtils.getUVs({tile % WHEEL_COLUMNS * WHEEL_TILE,
                math.floor(tile / WHEEL_COLUMNS) * WHEEL_TILE, WHEEL_TILE, WHEEL_TILE}, WHEEL_ATLAS_SIZE))
            sector.masks[layer + 1] = overlay
        end
    end
    local masks = sector.masks
    local width = diameter / g_screenAspectRatio
    for _, overlay in ipairs(masks) do overlay:setRotation(sector.angle, width * 0.5, diameter * 0.5) end
    drawCentered(masks[1], x, y, diameter, selected and SECTOR_FILL_AIMED or SECTOR_FILL, alpha)
    drawCentered(masks[2], x, y, diameter, selected and MARKER_ACCENT_AIMED or SECTOR_EDGE, alpha)
end

local function drawHub(x, y, progress)
    drawCentered(background, x, y, 0.021, MARKER_BACKGROUND, 0.97 * progress)
    drawCentered(outline, x, y, 0.021, CREAM, progress)
    drawCentered(background, x, y, 0.0039, CREAM, progress)
end

local function getCaseIcon(tile)
    if caseIcons[tile] == nil then
        local overlay = Overlay.new(modDirectory .. CASE_ATLAS, 0, 0, 0, 0)
        overlay:setUVs(GuiUtils.getUVs({tile % 4 * CASE_TILE, math.floor(tile / 4) * CASE_TILE,
            CASE_TILE, CASE_TILE}, CASE_ATLAS_SIZE))
        caseIcons[tile] = overlay
    end
    return caseIcons[tile]
end

local function getPathIcon(path)
    if pathIcons[path] == nil then
        pathIcons[path] = Overlay.new(modDirectory .. path, 0, 0, 0, 0)
    end
    return pathIcons[path]
end

local function getIcon(point)
    if point.caseTile ~= nil then return getCaseIcon(point.caseTile) end
    if point.overlay == nil then
        point.overlay = Overlay.new(modDirectory .. (point.icon or (ICON_DIRECTORY .. point.key .. ".dds")), 0, 0, 0, 0)
    end
    return point.overlay
end

local function fitCaptionText(text, size)
    local width = getTextWidth(size, text)
    if width > CAPTION_TEXT_WIDTH then
        return size * CAPTION_TEXT_WIDTH / width, CAPTION_TEXT_WIDTH
    end
    return size, width
end

local function getPointWarning(point)
    if point.blockKey == nil then return nil end
    local text = g_i18n:getText(point.blockKey)
    if point.blockKey == GREASE_POINT_FULL then
        return string.format(text, g_i18n:getText("ads_lubrication_point_" .. getGreaseName(point.key)))
    end
    return text
end

-- Keep the action and its detail in one plaque, growing away from the marker.
local function drawLabel(x, y, label, alpha, size, subLabel, subColor, aboveMarker)
    local textWidth
    size, textWidth = fitCaptionText(label, size)
    local subHeight = 0
    local subSize
    if subLabel ~= nil then
        local subWidth
        subSize, subWidth = fitCaptionText(subLabel, math.min(DETAIL_SIZE, size * 0.82))
        textWidth = math.max(textWidth, subWidth)
        subHeight = subSize * 1.35
        if aboveMarker then y = y + subHeight end
    end
    local height = 0.034 + subHeight
    local top = y + 0.017
    local width = textWidth + 0.044 / g_screenAspectRatio
    caption:setPosition(x - width * 0.5, top - height)
    caption:setDimension(width, height)
    caption:setColor(1, 1, 1, alpha)
    caption:render()
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
    renderText(x, y - size * 0.40, size, label)
    if subLabel ~= nil then
        local color = subColor or WARNING_COLOR
        setTextColor(color[1], color[2], color[3], alpha)
        renderText(x, y - subHeight - subSize * 0.40, subSize, subLabel)
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

-- Greedy word wrap; words past the last line join it (then the fit rule shrinks it).
local function wrapText(text, size, maxWidth, maxLines)
    local lines, line = {}, ""
    for word in string.gmatch(text, "%S+") do
        local candidate = line == "" and word or line .. " " .. word
        if line ~= "" and #lines < maxLines - 1 and getTextWidth(size, candidate) > maxWidth then
            lines[#lines + 1], line = line, word
        else
            line = candidate
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    return lines
end

local function drawFluidInspection(point, label)
    local size, x = 0.017, point.x
    local title = g_i18n:getText(label)
    local fitSize, titleWidth = fitCaptionText(title, size)
    local condition = point.conditionKey ~= nil and g_i18n:getText(point.conditionKey) or nil
    local progress = point.inspectedAt ~= nil
        and math.min((g_time - point.inspectedAt) / ADS_Config.SERVICE_POINTS.MANUAL_INSPECTION_EXPAND_MS, 1) or 0
    local expanded = 1 - (1 - progress)^3
    -- Long wording (visual findings) wraps onto up to four lines instead of shrinking.
    local conditionSize = point.finding and 0.0135 or 0.015
    local lines = condition ~= nil and wrapText(condition, conditionSize, 0.27, 4) or {}
    local lineStep = conditionSize * 1.35
    local linesWidth = 0
    for _, line in ipairs(lines) do linesWidth = math.max(linesWidth, getTextWidth(conditionSize, line)) end
    -- Badges after the name and hours after a one-line condition, as in the inspection window.
    local details = condition ~= nil and point.details or nil
    local chips, chipsWidth = {}, 0
    -- Window chip: bold upper-case white text on a rounded tier colour.
    local chipSize, chipPad, chipGap = 0.0095, 0.0042, 0.005
    if details ~= nil then
        setTextBold(true)
        for _, badge in ipairs(details.badges or {}) do
            if badge ~= nil and badge.text ~= nil and badge.text ~= "" then
                local text = toUpper(badge.text)
                local w = math.max(getTextWidth(chipSize, text) + 2 * chipPad, 0.0166 / g_screenAspectRatio)
                chips[#chips + 1] = {text = text, color = badge.color, width = w}
                chipsWidth = chipsWidth + chipGap + w
            end
        end
        setTextBold(false)
        if #chips > 0 then chipsWidth = chipsWidth + 0.002 end
    end
    local hours = details ~= nil and #lines == 1 and details.replacement or nil
    local separator = "  ·  "
    local hoursWidth = hours ~= nil and getTextWidth(conditionSize, separator .. hours) or 0
    if hours ~= nil then linesWidth = linesWidth + hoursWidth end
    local detailsWidth = condition ~= nil and math.max(titleWidth + chipsWidth, linesWidth, 0.15) or titleWidth
    -- The open plaque keeps extra side room so the details clear the slanted ends.
    local contentWidth = titleWidth + (math.min(detailsWidth, CAPTION_TEXT_WIDTH) - titleWidth) * expanded
        + (0.044 + 0.050 * expanded) / g_screenAspectRatio
    local width = contentWidth
    local warning = getPointWarning(point)
    local warningSize, warningHeight
    if warning ~= nil then
        local warningWidth
        warningSize, warningWidth = fitCaptionText(warning, math.min(DETAIL_SIZE, fitSize * 0.82))
        width = math.max(width, warningWidth + 0.044 / g_screenAspectRatio)
        warningHeight = warningSize * 1.35
    end
    local top = point.y - 0.036
    -- Only fluids show the dipstick scale; other points are the condition wording alone.
    -- Rows sit on one step: title, condition, then the scale (bar with MIN/MAX). With the
    -- scale the plaque is symmetric, so the condition row is its exact vertical centre.
    local hasBar = point.barMode == "dipstick"
    local rowStep, edge = 0.030, 0.026
    local extraLines = math.max(#lines - 1, 0)
    local height = 0.034 + ((hasBar and 2 * (edge + rowStep) or 2 * edge + rowStep + extraLines * lineStep)
        - 0.034) * expanded + (warningHeight or 0)
    local bottom = top - height
    caption:setPosition(x - width * 0.5, bottom)
    caption:setDimension(width, height)
    caption:setColor(1, 1, 1, 1)
    caption:render()
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(CREAM[1], CREAM[2], CREAM[3], 1)
    -- Row centres; text baselines sit 0.40 of the size below them (as drawLabel).
    local titleCenter = top - 0.017 - (edge - 0.017) * expanded
    -- The scale bar sits above its row centre (MIN/MAX hang below), so with the scale the
    -- name row drops by the same amount: the three rows then read evenly spaced.
    local nameCenter = titleCenter - (hasBar and 0.0062 or 0) * expanded
    -- Name and badges are centred as one group; the badges fade in as the plaque opens.
    local fittedTitle = getTextWidth(fitSize, title)
    local titleLeft = x - (fittedTitle + chipsWidth * expanded) * 0.5
    renderText(titleLeft + fittedTitle * 0.5, nameCenter - fitSize * 0.40, fitSize, title)
    if #chips > 0 and expanded > 0 then
        local chipX, chipHeight = titleLeft + fittedTitle + 0.002, 0.0166
        setTextBold(true)
        for _, chip in ipairs(chips) do
            chipX = chipX + chipGap
            local color = chip.color or MARKER_BACKGROUND_AIMED
            drawRoundedRect(chipX, nameCenter - chipHeight * 0.5, chip.width, chipHeight, chipHeight * 0.3,
                color[1], color[2], color[3], expanded)
            setTextColor(1, 1, 1, expanded)
            renderText(chipX + chip.width * 0.5, nameCenter - chipSize * 0.36, chipSize, chip.text)
            chipX = chipX + chip.width
        end
        setTextBold(false)
        setTextColor(CREAM[1], CREAM[2], CREAM[3], 1)
    end
    if condition ~= nil and expanded > 0 then
        local color = point.conditionColor
        setTextColor(color[1], color[2], color[3], expanded)
        local conditionCenter = titleCenter - rowStep * expanded
        if hours ~= nil then
            -- "Condition  ·  120.5 h": the condition in its colour, the hours in cream.
            local conditionWidth = getTextWidth(conditionSize, lines[1])
            local left = x - (conditionWidth + hoursWidth) * 0.5
            local baseline = conditionCenter - conditionSize * 0.40
            setTextAlignment(RenderText.ALIGN_LEFT)
            renderText(left, baseline, conditionSize, lines[1])
            setTextColor(CREAM[1], CREAM[2], CREAM[3], expanded)
            renderText(left + conditionWidth, baseline, conditionSize, separator .. hours)
            setTextAlignment(RenderText.ALIGN_CENTER)
        else
            for i, line in ipairs(lines) do
                local lineSize = conditionSize * math.min(1, 0.36 / math.max(getTextWidth(conditionSize, line), 0.001))
                renderText(x, conditionCenter - (i - 1) * lineStep * expanded - lineSize * 0.40, lineSize, line)
            end
        end
        if hasBar then
            -- Scale row: the bar above its MIN/MAX marks, centred as one block; narrower than
            -- the plaque so it stays clear of the slanted ends.
            local scaleCenter = conditionCenter - rowStep * expanded
            local barWidth = contentWidth * 0.78
            -- As the window's level row: rounded track and fill, a light mark at the level and
            -- grey MIN/MAX marks, each 2 px wide and standing 2 px past the track on both sides.
            local barHeight = 0.0085 * expanded
            local left, barY = x - barWidth * 0.5, scaleCenter + 0.010 * expanded - barHeight
            local markBaseline = scaleCenter - 0.0075 * expanded - 0.009 * 0.40
            local fill = math.max(math.min(ADS_InspectionDialog.getDipstickBarPosition(point.level), 1), 0)
            local barColor = ADS_InspectionDialog.getDipstickBarColor(point.level)
            local pxW, pxH = getPixelSize()
            local radius = barHeight * 0.5
            drawRoundedRect(left, barY, barWidth, barHeight, radius,
                PROGRESS_TRACK[1], PROGRESS_TRACK[2], PROGRESS_TRACK[3], expanded)
            drawRoundedRect(left, barY, barWidth * fill, barHeight, radius,
                barColor[1], barColor[2], barColor[3], expanded)
            local markWidth, markOver = 2 * pxW, 2 * pxH
            local function drawMark(position, color)
                drawFilledRect(left + barWidth * position - markWidth * 0.5, barY - markOver * expanded,
                    markWidth, barHeight + 2 * markOver * expanded, color[1], color[2], color[3], expanded)
            end
            setTextColor(SCALE_LIMIT_MARK[1], SCALE_LIMIT_MARK[2], SCALE_LIMIT_MARK[3], expanded)
            for i = 1, 2 do
                local mark = i == 1 and ADS_InspectionDialog.DIPSTICK_MIN_POSITION or ADS_InspectionDialog.DIPSTICK_MAX_POSITION
                drawMark(mark, SCALE_LIMIT_MARK)
                renderText(left + barWidth * mark, markBaseline, 0.009, i == 1 and "MIN" or "MAX")
            end
            drawMark(fill, SCALE_LEVEL_MARK)
        end
    end
    if warning ~= nil then
        setTextColor(WARNING_COLOR[1], WARNING_COLOR[2], WARNING_COLOR[3], 1)
        renderText(x, bottom + 0.017 - warningSize * 0.40, warningSize, warning)
    end
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawStorageSlot(option, slot, x, y, scale, alpha)
    if alpha <= 0 then return end
    if option.empty then
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
        renderText(x, y - 0.008 * scale, 0.018 * scale, tostring(slot))
        setTextColor(1, 1, 1, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
    else
        local icon = option.caseTile ~= nil and getCaseIcon(option.caseTile) or getPathIcon(option.icon)
        drawCentered(icon, x, y, 0.040 * scale, CREAM, alpha)
    end
end

local function drawCase()
    local x, y = caseWheel.x, caseWheel.y
    local progress = getCaseProgress()
    local waiting = pendingTransfer ~= nil and pendingTransfer.target == caseWheel.target and not pendingTransfer.returning
    if (caseWheel.expanded and progress < 1) or (progress == 0 and not waiting) then
        local returning = progress == 0 and caseWheel.returnAction ~= nil
        local alpha = 1 - progress
        drawCentered(background, x, y, CASE_MARKER_DIAMETER, MARKER_BACKGROUND_AIMED, 0.98 * alpha)
        drawCentered(outline, x, y, CASE_MARKER_DIAMETER,
            caseWheel.returnFocused and MARKER_ACCENT_AIMED or MARKER_ACCENT, alpha)
        drawCentered(getCaseIcon(returning and 5 or 0), x, y, CASE_MARKER_DIAMETER * 0.68, CREAM, alpha)
        if caseWheel.returnFocused then drawLabel(x, y - 0.052, caseWheel.returnText, 1, 0.016) end
    end
    if progress == 0 or caseWheel.options == nil or #caseWheel.options == 0 then return end

    local scale, detailAlpha = getWheelVisuals(progress)
    local count = #caseWheel.options
    local layout = getWheelLayout(count)
    for i, option in ipairs(caseWheel.options) do
        local offset = layout[i]
        local sx = x + offset.x * CASE_WHEEL_RADIUS * scale / g_screenAspectRatio
        local sy = y + offset.y * CASE_WHEEL_RADIUS * scale
        local selected = i == caseWheel.choice
        local opacity = option.enabled and 1 or (option.empty and 0.38 or 0.60)
        drawSector(x, y, CASE_WHEEL_DIAMETER * scale, count, i, selected and option.enabled, progress * opacity)
        drawStorageSlot(option, i, sx, sy, scale, detailAlpha * opacity)
    end
    drawHub(x, y, progress)
    local selected = caseWheel.choice ~= nil and caseWheel.options[caseWheel.choice] or nil
    if selected ~= nil and detailAlpha > 0 then
        drawLabel(x, y - CASE_WHEEL_RADIUS - 0.054, selected.text, detailAlpha * (selected.enabled and 1 or 0.75), 0.016)
    end
end

-- One sector per slot; empty slots stay visible, dimmed, with their number.
local function drawBoxWheel(point)
    local options = boxWheel.options or {}
    local count = #options
    if count == 0 then return end
    local x, y = point.x, point.y
    local progress = getBoxProgress()
    local scale, detailAlpha = getWheelVisuals(progress)
    local layout = getWheelLayout(count)
    for i, option in ipairs(options) do
        local offset = layout[i]
        local sx = x + offset.x * CASE_WHEEL_RADIUS * scale / g_screenAspectRatio
        local sy = y + offset.y * CASE_WHEEL_RADIUS * scale
        local opacity = option.empty and 0.38 or (option.enabled and 1 or 0.60)
        drawSector(x, y, CASE_WHEEL_DIAMETER * scale, count, i, i == boxWheel.choice, progress * opacity)
        drawStorageSlot(option, i, sx, sy, scale, detailAlpha * opacity)
    end
    drawHub(x, y, progress)
    if detailAlpha > 0 then
        local selected = boxWheel.choice ~= nil and options[boxWheel.choice] or nil
        local text = selected ~= nil and selected.text or boxWheel.title
        if text ~= nil then
            drawLabel(x, y - CASE_WHEEL_RADIUS - 0.054, text,
                detailAlpha * ((selected == nil or selected.enabled) and 1 or 0.75), 0.016)
        end
    end
end

local function drawStoreMarker()
    local x, y = storeMarker.x, storeMarker.y
    local focused = storeMarker.focused
    local alpha = storeMarker.enabled and 1 or 0.70
    drawCentered(background, x, y, CASE_MARKER_DIAMETER, focused and MARKER_BACKGROUND_AIMED or MARKER_BACKGROUND,
        0.98 * alpha)
    drawCentered(outline, x, y, CASE_MARKER_DIAMETER, focused and BLUE_ACCENT_AIMED or BLUE_ACCENT, alpha)
    drawCentered(getCaseIcon(5), x, y, CASE_MARKER_DIAMETER * 0.68, CREAM, alpha)
    if focused then drawLabel(x, y - 0.052, storeMarker.text, 1, 0.016, storeMarker.warning) end
end

local function drawMarker(point, pulse)
    if point.key == "inspection" and inspectionWheel.progress == 0 and isBoxWheelShown() then
        drawBoxWheel(point)
        return
    end
    if point.key == "inspection" and inspectionWheel.progress > 0 then
        local progress = inspectionWheel.progress
        local scale, detailAlpha = getWheelVisuals(progress)
        local count = #getInspectionOptions()
        local layout = getWheelLayout(count)
        for i, option in ipairs(getInspectionOptions()) do
            local offset = layout[i]
            drawSector(point.x, point.y, CASE_WHEEL_DIAMETER * scale, count, i,
                inspectionWheel.choice == i, progress)
            if not (previewPoint == point and inspectionWheel.selectedChoice == i) then
            drawCentered(getIcon(option), point.x + offset.x * CASE_WHEEL_RADIUS * scale / g_screenAspectRatio,
                point.y + offset.y * CASE_WHEEL_RADIUS * scale, 0.044 * scale, CREAM, detailAlpha)
            end
        end
        drawHub(point.x, point.y, progress)
        if inspectionWheel.choice ~= nil or (point == focus and point.blockKey ~= nil) then
            drawLabel(point.x, point.y - CASE_WHEEL_RADIUS - 0.054, g_i18n:getText(getPointLabel(point)),
                detailAlpha, 0.016, getPointWarning(point))
        end
        return
    end
    local selected = point == focus
    local accent = selected and MARKER_ACCENT_AIMED or MARKER_ACCENT
    local fill = selected and MARKER_BACKGROUND_AIMED or MARKER_BACKGROUND
    local alpha = selected and 1 or 0.90 + 0.08 * point.fade
    local iconColor, icon = CREAM, getIcon(point)
    if serviceTool == nil and point.key == "inspection" and manualInspectionVehicle ~= nil
        and manualInspectionVehicle == vehicle then
        accent = selected and BLUE_ACCENT_AIMED or BLUE_ACCENT
        if backIcon == nil then backIcon = Overlay.new(modDirectory .. BACK_ICON, 0, 0, 0, 0) end
        local size = point.diameter * 0.52
        backIcon:setRotation(BACK_ICON_ROTATION, size / g_screenAspectRatio * 0.5, size * 0.5)
        drawCentered(background, point.x, point.y, point.diameter, fill, 0.98)
        drawCentered(outline, point.x, point.y, point.diameter, accent, alpha)
        drawCentered(backIcon, point.x, point.y, size, CREAM, alpha)
        if selected then drawLabel(point.x, point.y - 0.053, g_i18n:getText(getPointLabel(point)), 1, 0.017) end
        return
    elseif serviceTool == nil and not dismantleMode and point.key ~= "inspection" then
        if point.conditionColor ~= nil then
            local color, tone = point.conditionColor, selected and 1 or 0.72
            accent = {color[1] * tone, color[2] * tone, color[3] * tone}
            -- A dim wash of the same colour behind the icon, so a result reads at a glance.
            local wash = selected and CONDITION_FILL_AIMED or CONDITION_FILL
            fill = {color[1] * wash, color[2] * wash, color[3] * wash}
        else
            accent, iconColor = selected and UNSCANNED_ACCENT_AIMED or UNSCANNED_ACCENT, UNSCANNED_ICON
        end
    end
    if point.partMissing then
        accent = selected and MISSING_PART_ACCENT_AIMED or MISSING_PART_ACCENT
    end
    if pulse ~= nil then
        local blend = selected and pulse or 0.78 * pulse
        for i = 1, 3 do pulsingAccent[i] = accent[i] + (MARKER_PULSE_PEAK[i] - accent[i]) * blend end
        accent = pulsingAccent
    end
    drawCentered(background, point.x, point.y, point.diameter, fill, 0.98)
    drawCentered(outline, point.x, point.y, point.diameter, accent, alpha)
    if point.finding and point.conditionKey == nil then
        local glyph = point.diameter * 0.62
        setTextAlignment(RenderText.ALIGN_CENTER)
        setTextBold(true)
        setTextColor(iconColor[1], iconColor[2], iconColor[3], alpha)
        renderText(point.x, point.y - glyph * 0.36, glyph, "?")
        setTextBold(false)
        setTextColor(1, 1, 1, 1)
        setTextAlignment(RenderText.ALIGN_LEFT)
    else
        drawCentered(icon, point.x, point.y, point.diameter * 0.59, iconColor, alpha)
    end
    if selected then
        local label = getPointLabel(point)
        if serviceTool == nil and not dismantleMode and point.key ~= "inspection" then
            drawFluidInspection(point, label)
            return
        end
        local title = g_i18n:getText(label)
        if point.filter then
            local filterName = g_i18n:getText(ADS_Consumables.getFieldFilterNameKey(point.key, vehicle))
            title = title .. " · " .. filterName
        elseif pourFluidKey ~= nil then
            local fluidName = ADS_Consumables.getConsumableNameKey(vehicle, point.key,
                point.title or "ads_ws_consumable_motor_oil")
            title = title .. " · " .. g_i18n:getText(fluidName)
        elseif serviceTool == nil and dismantleMode then
            title = title .. " · " .. g_i18n:getText(point.title)
        end
        drawLabel(point.x, point.y - 0.053, title, 1, 0.017, getPointWarning(point))
    end
end

local function setProgressFrame(overlay, frame)
    local index = frame - 1
    local column, row = index % PROGRESS_COLUMNS, math.floor(index / PROGRESS_COLUMNS)
    overlay:setUVs(GuiUtils.getUVs({column * PROGRESS_TILE, row * PROGRESS_TILE, PROGRESS_TILE, PROGRESS_TILE},
        PROGRESS_ATLAS_SIZE))
end

local function drawProgressRing(x, y, diameter, progress, color, alpha)
    if progressTrack == nil then
        progressTrack = Overlay.new(modDirectory .. PROGRESS_TEXTURE, 0, 0, 0, 0)
        progressFill = Overlay.new(modDirectory .. PROGRESS_TEXTURE, 0, 0, 0, 0)
        setProgressFrame(progressTrack, PROGRESS_STEPS)
    end
    diameter = diameter * 1.37
    drawCentered(progressTrack, x, y, diameter, PROGRESS_TRACK, 0.90 * alpha)
    local frame = math.floor(progress * PROGRESS_STEPS)
    if frame > 0 then
        if progressFrame ~= frame then
            setProgressFrame(progressFill, frame)
            progressFrame = frame
        end
        drawCentered(progressFill, x, y, diameter, color, alpha)
    end
end

local function ensureMarkerOverlays()
    if background == nil then
        background = createMask(0)
        outline = createMask(1)
        caption = createMask(0, 1)
    end
end

local function drawGreaseReloadPoint(source, title, notice, blocked, progress)
    if source.isDeleted or source.rootNode == nil or source.rootNode == 0 then return end
    local wx, wy, wz = getWorldTranslation(source.rootNode)
    local x, y, depth = project(wx, wy, wz)
    if x <= 0 or x >= 1 or y <= 0 or y >= 1 or depth < 0 or depth > 1 then return end

    ensureMarkerOverlays()
    local diameter = CASE_MARKER_DIAMETER
    local aimed = title ~= nil
    local accent = aimed and MARKER_ACCENT_AIMED or MARKER_ACCENT
    if blocked then accent = UNSCANNED_ACCENT_AIMED end
    drawCentered(background, x, y, diameter, aimed and MARKER_BACKGROUND_AIMED or MARKER_BACKGROUND, 0.98)
    drawCentered(outline, x, y, diameter, accent, 1)
    drawCentered(getPathIcon(GREASE_RELOAD_ICON), x, y, diameter * 0.68, blocked and UNSCANNED_ICON or CREAM, 1)
    if progress ~= nil then drawProgressRing(x, y, diameter, progress, accent, 1) end
    if not aimed then return end

    local direction = y < 0.12 and 1 or -1
    drawLabel(x, y + direction * 0.053, title, 1, 0.017, notice, not blocked and CREAM or nil, direction > 0)
end

local function drawPreview(point)
    local progress = getProgress()
    if progress == nil or not point.visible then return end

    local selected = point.key == "inspection" and getInspectionOptions()[inspectionWheel.selectedChoice] or nil
    local markerAlpha = 1
    if selected ~= nil then
        local remaining = inspectionWheel.selectionProgress > 0
            and inspectionWheel.progress / inspectionWheel.selectionProgress or 0
        markerAlpha = 1 - remaining
        if inspectionWheel.progress > 0 then drawMarker(point) end
        drawCentered(background, point.x, point.y, point.diameter, MARKER_BACKGROUND_AIMED, 0.98 * markerAlpha)
        drawCentered(outline, point.x, point.y, point.diameter, MARKER_ACCENT_AIMED, markerAlpha)
        local offset = getWheelLayout(#getInspectionOptions())[inspectionWheel.selectedChoice]
        local startScale = getWheelVisuals(inspectionWheel.selectionProgress)
        local travel = 1 - (1 - remaining)^3
        local radius = CASE_WHEEL_RADIUS * startScale * travel
        local size = point.diameter * 0.59 + (0.044 * startScale - point.diameter * 0.59) * travel
        drawCentered(getIcon(selected), point.x + offset.x * radius / g_screenAspectRatio,
            point.y + offset.y * radius, size, CREAM, 1)
    else
        drawMarker(point)
    end
    -- A manual look uses neutral fill while the condition is unknown.
    drawProgressRing(point.x, point.y, point.diameter, progress,
        point == fluidInspection and CREAM or MARKER_ACCENT_AIMED, markerAlpha)
end

local function getVisiblePoints(player, held)
    local showCase = caseWheel.player == player and ADS_ToolCase.getMarker(caseWheel.target, player) ~= nil
    local showDrain = vehicle ~= nil and not vehicle.isDeleted and held == serviceTool and pointKeys ~= nil
    local showStore = storeMarker.visible == true and storeMarker.player == player
    return showCase, showDrain, showStore
end

local function getOutlinePulse()
    local period = ADS_Config.SERVICE_POINTS.OUTLINE_PULSE_PERIOD_MS
    if pointPulseStartedAt == nil then pointPulseStartedAt = g_time end
    local phase = ((g_time - pointPulseStartedAt) % period) / period
    return (1 + math.cos(phase * 2 * math.pi)) * 0.5
end

local function drawPoints(showCase, showDrain, showStore)
    ensureMarkerOverlays()
    if showStore then drawStoreMarker() end
    if showCase then drawCase() end
    if not showDrain then return end
    if previewPoint ~= nil then
        drawPreview(previewPoint)
        return
    end
    -- The open tool box covers the other manual points.
    local boxShown = isBoxWheelShown()
    local pulse
    for _, key in ipairs(pointKeys) do
        local point = points[key]
        if point.visible and point ~= focus and (not boxShown or key == "inspection") then
            if serviceTool ~= nil and pulse == nil then pulse = getOutlinePulse() end
            drawMarker(point, pulse)
        end
    end
    if focus ~= nil and focus == fluidInspection then
        drawPreview(focus)
    elseif focus ~= nil then
        if serviceTool ~= nil and pulse == nil then pulse = getOutlinePulse() end
        drawMarker(focus, pulse)
    end
end

local function canDrawCrosshair(player)
    return player.isOwner and player.camera ~= nil and player.camera.isFirstPerson and player.hands ~= nil
end

function M.draw()
    -- ads_inspectionPoints draw on: world gizmos of every point, independent of the mode and of the held tool.
    if ADS_ServicePoints ~= nil and ADS_ServicePoints.drawDebugPoints ~= nil then ADS_ServicePoints.drawDebugPoints() end
    local player = g_localPlayer
    if player == nil or g_gui:getIsGuiVisible() or player:getIsInVehicle() then return end
    local held = player:getHeldHandTool()
    local showCase, showDrain, showStore = getVisiblePoints(player, held)
    if showCase or showDrain or showStore then drawPoints(showCase, showDrain, showStore) end

    if held ~= nil and adsHandTools ~= nil then
        local source, title, notice, blocked, progress, nearby = adsHandTools.getGreaseReloadPoint(held)
        if nearby ~= nil then
            for _, cartridge in ipairs(nearby) do drawGreaseReloadPoint(cartridge) end
        end
        if source ~= nil then drawGreaseReloadPoint(source, title, notice, blocked, progress) end
    end

    if not canDrawCrosshair(player) then return end
    if held == nil and (showCase or showDrain or showStore) and nativeHandsDraw ~= nil then
        nativeHandsDraw(player.hands)
    elseif held ~= nil and held.typeName ~= nil and held.typeName:find(modTypePrefix, 1, true) == 1 then
        local spec = player.hands.spec_hands
        if spec ~= nil and spec.crosshair ~= nil then spec.crosshair:render() end
    end
end

if nativeHandsDraw ~= nil then
    function HandToolHands:onDraw(...)
        local player = self:getCarryingPlayer()
        local hud = g_currentMission ~= nil and g_currentMission.hud or nil
        if player ~= nil and player == g_localPlayer and canDrawCrosshair(player)
            and hud ~= nil and hud.isVisible and not g_gui:getIsGuiVisible()
            and not player:getIsInVehicle() and player:getHeldHandTool() == nil then
            local showCase, showDrain, showStore = getVisiblePoints(player, nil)
            -- ADS_Hud draws after this callback. Move the stock reticle there
            -- only when it would otherwise be covered by a service overlay.
            if showCase or showDrain or showStore then return end
        end
        return nativeHandsDraw(self, ...)
    end
end

function M.delete()
    M.clear()
    -- The next mission reads the saved preference again.
    handsEnabled = nil
    M.clearCase()
    pendingTransfer = nil
    boxWheel, storeMarker, boxTransfer = {}, {}, nil
    for path, overlay in pairs(pathIcons) do
        overlay:delete()
        pathIcons[path] = nil
    end
    for count, layout in pairs(wheelLayouts) do
        for _, sector in ipairs(layout) do
            if sector.masks ~= nil then
                for _, overlay in ipairs(sector.masks) do overlay:delete() end
            end
        end
        wheelLayouts[count] = nil
    end
    for tile, overlay in pairs(caseIcons) do
        overlay:delete()
        caseIcons[tile] = nil
    end
    for _, option in ipairs(inspectionOptions) do
        if option.overlay ~= nil then option.overlay:delete(); option.overlay = nil end
    end
    for _, point in pairs(points) do
        if point.overlay ~= nil then
            point.overlay:delete()
            point.overlay = nil
        end
    end
    if background ~= nil then background:delete() end
    if outline ~= nil then outline:delete() end
    if caption ~= nil then caption:delete() end
    if progressTrack ~= nil then progressTrack:delete() end
    if progressFill ~= nil then progressFill:delete() end
    background, outline, caption = nil, nil, nil
    progressTrack, progressFill, progressFrame = nil, nil, nil
end

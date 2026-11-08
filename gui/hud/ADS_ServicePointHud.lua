-- ==========================================================
--                     SERVICE POINT HUD
-- ==========================================================
-- Periodic look checks select one vehicle by its body or projected service points.
-- Projection and aim follow the camera each frame. A click on a selected
-- point plays a local wrench preview.

ADS_ServicePointHud = ADS_ServicePointHud or {}
local M = ADS_ServicePointHud
local modDirectory = g_currentModDirectory
local MARKER_TEXTURE = "images/textures/ui/servicePointMarker.dds"
local PROGRESS_TEXTURE = "images/textures/ui/servicePointProgress.dds"
local MASK_SIZE = 256
local PROGRESS_STEPS, PROGRESS_COLUMNS, PROGRESS_TILE = 48, 10, 96
local PROGRESS_ATLAS_SIZE = {1024, 512}
-- Linear tints tuned against the composited colors in the game HUD.
local CREAM = {1.0, 0.89, 0.60}
local MARKER_ACCENT = {0.35, 0.40, 0.028}
local MARKER_ACCENT_AIMED = {0.61, 0.67, 0.043}
local MARKER_BACKGROUND = {0.016, 0.015, 0.011}
local MARKER_BACKGROUND_AIMED = {0.037, 0.041, 0.012}
local PROGRESS_TRACK = {0.095, 0.090, 0.072}
local ICON_DIRECTORY = "images/icons/service/consumables/"
local points = {
    motorOil = {label = "ads_service_point_drain_oil"},
    coolant = {label = "ads_service_point_drain_coolant", title = "ads_ws_consumable_coolant"},
    transmissionHydraulicOil = {label = "ads_service_point_drain_utto", title = "ads_ws_consumable_transmission_hydraulic_oil"},
    hydraulicOil = {label = "ads_service_point_drain_hydraulic_oil", title = "ads_ws_consumable_hydraulic_oil"}
}
for key, point in pairs(points) do point.key = key end
local vehicle, focus, previewPoint, wrench, nextLook, nextNearbyLook
local background, outline, caption, progressTrack, progressFill, progressFrame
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

local function projectAnchor(target, offset, camera, px, py, pz)
    local x, y, z = localToWorld(target.rootNode, offset[1], offset[2], offset[3])
    local distance = math.sqrt((x - px)^2 + (y - py)^2 + (z - pz)^2)
    if distance > ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE then return end

    local _, _, depth = worldToLocal(camera, x, y, z)
    if depth >= -getNearClip(camera) then return end
    local sx, sy = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1 then return sx, sy, distance, x, y, z end
end

local function canTarget(target, player)
    return target ~= nil and target.spec_AdvancedDamageSystem ~= nil and ADS_ServicePoints.canAccess(target, player)
end

local function getVisibleAnchorAim(target, player, camera, px, py, pz, bestAim)
    if not canTarget(target, player) then return nil end
    local match
    for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        local offset = ADS_ServicePoints.getMarkerOffset(target, key)
        if offset ~= nil then
            local sx, sy, _, x, y, z = projectAnchor(target, offset, camera, px, py, pz)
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
    if canTarget(direct, player) then
        for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
            if ADS_ServicePoints.getDrainOffset(direct, key) ~= nil then return direct end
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

local function updateLook(player, held, camera, px, py, pz, config)
    if wrench ~= held then M.clear() end
    wrench = held
    if nextLook ~= nil and g_time < nextLook then return end

    nextLook = g_time + config.LOOK_INTERVAL_MS
    local target = findTarget(player, camera, config, px, py, pz)
    if target ~= vehicle then
        vehicle = target
        focus = nil
        for _, point in pairs(points) do point.nextProbe = 0 end
    end
    if vehicle ~= nil then
        for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
            points[key].offset, points[key].drainOffset = ADS_ServicePoints.getMarkerOffset(vehicle, key)
        end
    end
end

function M.clear()
    if previewPoint ~= nil then ADS_PlayerWorkshop.stopPointWrenchPreview() end
    previewPoint = nil
    vehicle, focus, wrench, nextLook, nextNearbyLook = nil, nil, nil, nil, nil
    for _, point in pairs(points) do point.visible = false end
end

local function projectPoint(point, camera, px, py, pz)
    local config = ADS_Config.SERVICE_POINTS
    point.visible = false
    local offset = point.offset
    if vehicle == nil or vehicle.isDeleted or offset == nil then return end
    local sx, sy, distance, x, y, z = projectAnchor(vehicle, offset, camera, px, py, pz)
    if sx == nil then return end

    local aimX, aimY = (0.5 - sx) * g_screenAspectRatio, 0.5 - sy
    local aim = aimX^2 + aimY^2
    if g_time >= point.nextProbe then
        local cx, cy, cz = getWorldTranslation(camera)
        point.occluded = isOccluded(vehicle, cx, cy, cz, x, y, z)
        point.nextProbe = g_time + config.OCCLUSION_INTERVAL_MS
    end
    if point.occluded then return end

    local fade = 1 - distance / config.DISPLAY_DISTANCE
    point.x, point.y, point.diameter, point.fade = sx, sy, 0.025 + 0.014 * fade, fade
    point.visible = true
    point.distance = distance
    if aim <= config.AIM_RADIUS^2 and ADS_ServicePoints.isDrainWithinReach(vehicle, point.drainOffset, px, py, pz) then
        return aim
    end
end

function M.update(player, held, allowFocus)
    if held == nil or player.rootNode == nil or player.rootNode == 0 or g_gui:getIsGuiVisible() then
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
    if previewPoint ~= nil then
        local point = previewPoint
        if held ~= wrench or not allowFocus or vehicle.isDeleted then
            M.clear()
        elseif ADS_PlayerWorkshop.getPointWrenchProgress() == nil then
            previewPoint = nil
        else
            if g_time >= point.nextBlockCheck then
                if ADS_ServicePoints.getDrainBlockKey(vehicle, player, point.key) ~= nil then
                    M.clear()
                    return
                end
                point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
            end
            projectPoint(point, camera, px, py, pz)
            return
        end
    end
    updateLook(player, held, camera, px, py, pz, config)
    local previousFocus = focus
    focus = nil
    local bestAim = math.huge
    for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        local point = points[key]
        local aim = projectPoint(point, camera, px, py, pz)
        if aim ~= nil and allowFocus and (aim < bestAim or (aim == bestAim and point.distance < focus.distance)) then
            focus, bestAim = point, aim
        end
    end
    if focus == nil then return end
    local point = focus
    if point ~= previousFocus or g_time >= point.nextBlockCheck then
        point.blockKey = ADS_ServicePoints.getDrainBlockKey(vehicle, player, point.key)
        point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
    end
end

local function getDrainLabel(point)
    if point.key == "transmissionHydraulicOil"
        and ADS_Consumables.getConsumableNameKey(vehicle, point.key, point.title) ~= point.title then
        return "ads_service_point_drain_transmission_oil"
    end
    return point.label
end

function M.getFocus()
    if focus ~= nil then return vehicle, focus.blockKey, getDrainLabel(focus) end
end

function M.startAction(player)
    if previewPoint ~= nil or focus == nil then return end
    local target, point = vehicle, focus
    local blockKey = ADS_ServicePoints.getDrainBlockKey(target, player, point.key)
    if blockKey ~= nil then
        point.blockKey = blockKey
        return
    end
    if ADS_PlayerWorkshop.startPointWrenchPreview(target, wrench, function()
        ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.SPILL_DRAIN)
    end) then
        previewPoint, focus = point, nil
    end
end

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

local function getIcon(point)
    if point.overlay == nil then
        point.overlay = Overlay.new(modDirectory .. ICON_DIRECTORY .. point.key .. ".dds", 0, 0, 0, 0)
    end
    return point.overlay
end

local function drawCaption(point, key, y, alpha, size)
    local label = g_i18n:getText(key)
    local textWidth = getTextWidth(size, label)
    if textWidth > 0.36 then
        size = size * 0.36 / textWidth
        textWidth = 0.36
    end
    local height = 0.034
    local width = textWidth + 0.044 / g_screenAspectRatio
    caption:setPosition(point.x - width * 0.5, y - height * 0.5)
    caption:setDimension(width, height)
    caption:setColor(1, 1, 1, alpha)
    caption:render()
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
    renderText(point.x, y - size * 0.40, size, label)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawMarker(point)
    local selected = point == focus
    local accent = selected and MARKER_ACCENT_AIMED or MARKER_ACCENT
    local fill = selected and MARKER_BACKGROUND_AIMED or MARKER_BACKGROUND
    local alpha = selected and 1 or 0.90 + 0.08 * point.fade
    drawCentered(background, point.x, point.y, point.diameter, fill, 0.98)
    drawCentered(outline, point.x, point.y, point.diameter, accent, alpha)
    drawCentered(getIcon(point), point.x, point.y, point.diameter * 0.59, CREAM, alpha)
    if selected then
        drawCaption(point, getDrainLabel(point), point.y - 0.053, 1, 0.017)
        if point.blockKey ~= nil then
            drawCaption(point, point.blockKey, point.y - 0.092, 1, 0.014)
        end
    end
end

local function setProgressFrame(overlay, frame)
    local index = frame - 1
    local column, row = index % PROGRESS_COLUMNS, math.floor(index / PROGRESS_COLUMNS)
    overlay:setUVs(GuiUtils.getUVs({column * PROGRESS_TILE, row * PROGRESS_TILE, PROGRESS_TILE, PROGRESS_TILE},
        PROGRESS_ATLAS_SIZE))
end

local function drawPreview(point)
    local progress = ADS_PlayerWorkshop.getPointWrenchProgress()
    if progress == nil or not point.visible then return end

    drawMarker(point)
    if progressTrack == nil then
        progressTrack = Overlay.new(modDirectory .. PROGRESS_TEXTURE, 0, 0, 0, 0)
        progressFill = Overlay.new(modDirectory .. PROGRESS_TEXTURE, 0, 0, 0, 0)
        setProgressFrame(progressTrack, PROGRESS_STEPS)
    end
    local diameter = point.diameter * 1.37
    drawCentered(progressTrack, point.x, point.y, diameter, PROGRESS_TRACK, 0.90)
    local frame = math.floor(progress * PROGRESS_STEPS)
    if frame > 0 then
        if progressFrame ~= frame then
            setProgressFrame(progressFill, frame)
            progressFrame = frame
        end
        drawCentered(progressFill, point.x, point.y, diameter, MARKER_ACCENT_AIMED, 1)
    end
end

function M.draw()
    if vehicle == nil or vehicle.isDeleted or g_gui:getIsGuiVisible()
        or g_localPlayer == nil or g_localPlayer:getIsInVehicle()
        or g_localPlayer:getHeldHandTool() ~= wrench then return end
    if background == nil then
        background = createMask(0)
        outline = createMask(1)
        caption = createMask(0, 1)
    end
    if previewPoint ~= nil then
        drawPreview(previewPoint)
        return
    end
    for _, key in ipairs(ADS_ServicePoints.DRAIN_KEYS) do
        local point = points[key]
        if point.visible and point ~= focus then drawMarker(point) end
    end
    if focus ~= nil then drawMarker(focus) end
end

function M.delete()
    M.clear()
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

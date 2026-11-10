-- ==========================================================
--                     SERVICE POINT HUD
-- ==========================================================
-- Periodic look checks select one vehicle by its body or projected service points.
-- Projection and aim follow the camera each frame. The case wheel uses the
-- same projected markers and keeps the camera in control during selection.
-- A held modifier plus R toggles bare-hand points; inspection reuses the player inspection lifecycle.
-- The player input help reads the mode state to offer Show or Hide independently of focus.

ADS_ServicePointHud = ADS_ServicePointHud or {}
local M = ADS_ServicePointHud
local modDirectory = g_currentModDirectory
local modTypePrefix = (g_currentModName or "") .. "."
local CASE_TOOL_TYPES = {
    [modTypePrefix .. "adsImpactWrench"] = true,
    [modTypePrefix .. "adsRatchet"] = true,
    [modTypePrefix .. "adsFilterPliers"] = true,
    [modTypePrefix .. "adsGreaseGunHand"] = true
}
local nativeHandsDraw = HandToolHands ~= nil and HandToolHands.onDraw or nil
local MARKER_TEXTURE = "images/textures/ui/servicePointMarker.dds"
local PROGRESS_TEXTURE = "images/textures/ui/servicePointProgress.dds"
local WHEEL_TEXTURE = "images/textures/ui/servicePointWheel.dds"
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
local SECTOR_FILL = {0.023, 0.021, 0.017}
local SECTOR_FILL_AIMED = {0.076, 0.084, 0.013}
local SECTOR_EDGE = {0.24, 0.23, 0.18}
local WHEEL_TILE, WHEEL_COLUMNS = 512, 4
local WHEEL_ATLAS_SIZE = {2048, 2048}
local ICON_DIRECTORY = "images/icons/service/consumables/"
local CASE_ATLAS = "images/icons/service/toolCase.dds"
local CASE_TILE = 128
local CASE_ATLAS_SIZE = {512, 256}
local CASE_MARKER_DIAMETER, CASE_WHEEL_DIAMETER, CASE_WHEEL_RADIUS = 0.055, 0.268, 0.092
local CASE_SECTOR_INNER, CASE_SECTOR_OUTER = 55 / MASK_SIZE, 120 / MASK_SIZE
local CASE_SECTOR_COS = math.cos(math.rad(27))
local CASE_ANGLES = {90, 150, 30, -30, -90, -150}
local CASE_ICONS = {1, 2, 3, 4, 4, 4}
local caseWheel, caseOffsets, caseIcons, wheelMasks = {}, {}, {}, {}
local pendingTransfer
for i, angle in ipairs(CASE_ANGLES) do
    local radians = math.rad(angle)
    caseOffsets[i] = {x = math.cos(radians), y = math.sin(radians)}
end
local points = {
    inspection = {label = "ads_inspection_dialog_title", icon = "images/icons/workshop/workshop_log_inspection.dds"},
    motorOil = {label = "ads_service_point_drain_oil"},
    coolant = {label = "ads_service_point_drain_coolant", title = "ads_ws_consumable_coolant"},
    transmissionHydraulicOil = {label = "ads_service_point_drain_utto", title = "ads_ws_consumable_transmission_hydraulic_oil"},
    hydraulicOil = {label = "ads_service_point_drain_hydraulic_oil", title = "ads_ws_consumable_hydraulic_oil"}
}
for key, point in pairs(points) do point.key = key end
local vehicle, focus, previewPoint, serviceTool, nextLook, nextNearbyLook
local pointKeys, usingRatchet
local handsEnabled = false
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
    local x, y, z = ADS_ServicePoints.getOffsetPosition(target, offset)
    local distance = math.sqrt((x - px)^2 + (y - py)^2 + (z - pz)^2)
    if distance > ADS_Config.SERVICE_POINTS.DISPLAY_DISTANCE then return end

    local _, _, depth = worldToLocal(camera, x, y, z)
    if depth >= -getNearClip(camera) then return end
    local sx, sy = project(x, y, z)
    if sx > 0 and sx < 1 and sy > 0 and sy < 1 then return sx, sy, distance, x, y, z end
end

local function canTarget(target, player)
    if serviceTool == nil then return ADS_ServicePoints.canInspect(target, player) end
    return target ~= nil and target.spec_AdvancedDamageSystem ~= nil and ADS_ServicePoints.canAccess(target, player)
end

local function getPointOffset(target, key)
    if serviceTool == nil then return ADS_ServicePoints.getInspectionOffset(target) end
    if usingRatchet then return ADS_ServicePoints.getMarkerOffset(target, key) end
    return ADS_FieldFilters.getPointOffset(target, key, serviceTool)
end

local function getPointBlockKey(target, player, key)
    if serviceTool == nil then
        if not ADS_ServicePoints.canInspect(target, player) then return "ads_service_point_unavailable" end
        if target.getIsMotorStarted ~= nil and target:getIsMotorStarted() then
            return "ads_field_inspection_engine_must_be_stopped"
        end
        if target:getCurrentStatus() ~= AdvancedDamageSystem.STATUS.READY then return "ads_ws_work_status_active" end
        return
    end
    if usingRatchet then return ADS_ServicePoints.getDrainBlockKey(target, player, key) end
    return ADS_FieldFilters.getPointBlockKey(target, player, key, serviceTool)
end

local function getProgress()
    if serviceTool == nil then return ADS_PlayerInput.getInspectionProgress(vehicle) end
    if usingRatchet then return ADS_PlayerWorkshop.getDrainRatchetProgress() end
    return ADS_FieldFilters.getProgress()
end

local function getVisibleAnchorAim(target, player, camera, px, py, pz, bestAim)
    if not canTarget(target, player) then return nil end
    local match
    for _, key in ipairs(pointKeys) do
        local offset = getPointOffset(target, key)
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

local function updateLook(player, held, camera, px, py, pz, config)
    if serviceTool ~= held then
        M.clear()
        serviceTool = held
        usingRatchet = ADS_ServicePoints.isDrainTool(held)
    end
    if nextLook ~= nil and g_time < nextLook then return end
    if held == nil then
        pointKeys = ADS_ServicePoints.HAND_KEYS
    elseif usingRatchet then
        pointKeys = ADS_ServicePoints.DRAIN_KEYS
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
        vehicle = target
        focus = nil
        for _, point in pairs(points) do point.nextProbe = 0 end
    end
    if vehicle ~= nil then
        for _, key in ipairs(pointKeys) do
            points[key].offset, points[key].drainOffset = getPointOffset(vehicle, key)
        end
    end
end

function M.clear()
    if previewPoint ~= nil then
        if serviceTool ~= nil then
            if usingRatchet then ADS_PlayerWorkshop.stopDrainRatchet() else ADS_FieldFilters.stopClient() end
        end
    end
    previewPoint = nil
    vehicle, focus, serviceTool, nextLook, nextNearbyLook = nil, nil, nil, nil, nil
    pointKeys, usingRatchet = nil, nil
    for _, point in pairs(points) do point.visible = false end
end

function M.toggleHands()
    handsEnabled = not handsEnabled
    M.clear()
end

function M.getHandsEnabled()
    return handsEnabled
end

function M.isInspectionTarget(target)
    local point = previewPoint or focus
    return serviceTool == nil and vehicle == target and point ~= nil and point.visible
        and ((0.5 - point.x) * g_screenAspectRatio)^2 + (0.5 - point.y)^2 <= ADS_Config.SERVICE_POINTS.AIM_RADIUS^2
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
        complete = ADS_ToolCase.hasReturnedTool(pending.target, player, pending.action, pending.greaseSlot)
    else
        complete = ADS_ToolCase.hasTakenTool(pending.target, player, pending.action)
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

function M.updateCase(player)
    if ADS_ToolCase == nil or player == nil or not player.isControlled or player:getIsInVehicle()
        or g_gui:getIsGuiVisible() then
        M.clearCase()
        return
    end
    updatePendingTransfer(player)
    local held = player:getHeldHandTool()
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
    if not canExpand or progress <= 0.20 then return end
    local scale = getWheelVisuals(progress)
    local diameter = CASE_WHEEL_DIAMETER * scale
    if radius < diameter * CASE_SECTOR_INNER or radius > diameter * CASE_SECTOR_OUTER then return end
    for i, offset in ipairs(caseOffsets) do
        if dx * offset.x + dy * offset.y >= radius * CASE_SECTOR_COS then
            caseWheel.choice = i
            break
        end
    end
end

function M.getOpenCase(player)
    if (caseWheel.expanded or getCaseProgress() > 0 or caseWheel.returnFocused)
        and caseWheel.player == player and not g_gui:getIsGuiVisible()
        and ADS_ToolCase.getMarker(caseWheel.target, player) ~= nil then
        return caseWheel.target
    end
end

function M.getCaseChoice(player)
    if M.getOpenCase(player) == nil then return nil end
    if caseWheel.returnFocused then return caseWheel.returnText end
    local choice = caseWheel.choice ~= nil and caseWheel.options ~= nil and caseWheel.options[caseWheel.choice]
    if choice and choice.enabled and caseWheel.expanded then return choice.text end
end

function M.selectCaseChoice(player)
    local case = M.getOpenCase(player)
    if case == nil or pendingTransfer ~= nil then return end
    local action, greaseSlot
    local returning = caseWheel.returnFocused
    if returning then
        local _
        action, _, greaseSlot = ADS_ToolCase.getReturnChoice(case, player)
    elseif caseWheel.expanded and caseWheel.choice ~= nil and player:getHeldHandTool() == nil then
        local options = ADS_ToolCase.getMenuOptions(case, player)
        local option = options ~= nil and options[caseWheel.choice]
        if option and option.enabled then action = caseWheel.choice end
    end
    if action == nil or not ADS_ToolCase.request(case, action) then return end
    pendingTransfer = {target = case, action = action, returning = returning, greaseSlot = greaseSlot,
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
    if (held == nil and not handsEnabled) or not player.isControlled or player:getIsInVehicle()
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
    if previewPoint ~= nil then
        local point = previewPoint
        if held ~= serviceTool or not allowFocus or vehicle.isDeleted then
            M.clear()
        elseif getProgress() == nil then
            previewPoint = nil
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
    updateLook(player, held, camera, px, py, pz, config)
    if pointKeys == nil then return end
    local previousFocus = focus
    focus = nil
    local bestAim = math.huge
    for _, key in ipairs(pointKeys) do
        local point = points[key]
        local aim = projectPoint(point, camera, px, py, pz)
        if aim ~= nil and allowFocus and (aim < bestAim or (aim == bestAim and point.distance < focus.distance)) then
            focus, bestAim = point, aim
        end
    end
    if focus == nil then return end
    local point = focus
    if point ~= previousFocus or g_time >= point.nextBlockCheck then
        point.blockKey = getPointBlockKey(vehicle, player, point.key)
        point.nextBlockCheck = g_time + config.OCCLUSION_INTERVAL_MS
    end
end

local function getPointLabel(point)
    if point.filter then return ADS_FieldFilters.getActionLabel(serviceTool) end
    if point.key == "transmissionHydraulicOil"
        and ADS_Consumables.getConsumableNameKey(vehicle, point.key, point.title) ~= point.title then
        return "ads_service_point_drain_transmission_oil"
    end
    return point.label
end

function M.getFocus()
    if focus ~= nil then return vehicle, focus.blockKey, getPointLabel(focus) end
end

function M.startAction(player)
    if previewPoint ~= nil or focus == nil or player:getHeldHandTool() ~= serviceTool then return end
    local target, point = vehicle, focus
    local blockKey = getPointBlockKey(target, player, point.key)
    if blockKey ~= nil then
        point.blockKey = blockKey
        return
    end
    if point.key == "inspection" then
        if ADS_PlayerInput.startInspection(target) then previewPoint, focus = point, nil end
        return
    end
    if point.filter then
        if ADS_FieldFilters.startClient(target, point.key, player, serviceTool) then previewPoint, focus = point, nil end
        return
    end
    if ADS_PlayerWorkshop.startDrainRatchet(target, serviceTool, function()
        ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.SPILL_DRAIN)
    end) then
        if ADS_ConsumableActionRequestEvent.send(target, point.key, ADS_ConsumableActionRequestEvent.BEGIN_SPILL_DRAIN) then
            previewPoint, focus = point, nil
        else
            ADS_PlayerWorkshop.stopDrainRatchet()
        end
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

local function drawSector(x, y, diameter, slot, selected, alpha)
    if wheelMasks[slot] == nil then
        local masks = {}
        for layer = 0, 1 do
            local tile = slot * 2 + layer
            local overlay = Overlay.new(modDirectory .. WHEEL_TEXTURE, 0, 0, 0, 0)
            overlay:setUVs(GuiUtils.getUVs({tile % WHEEL_COLUMNS * WHEEL_TILE,
                math.floor(tile / WHEEL_COLUMNS) * WHEEL_TILE, WHEEL_TILE, WHEEL_TILE}, WHEEL_ATLAS_SIZE))
            masks[layer + 1] = overlay
        end
        wheelMasks[slot] = masks
    end
    local masks = wheelMasks[slot]
    drawCentered(masks[1], x, y, diameter, selected and SECTOR_FILL_AIMED or SECTOR_FILL, alpha)
    drawCentered(masks[2], x, y, diameter, selected and MARKER_ACCENT_AIMED or SECTOR_EDGE, alpha)
end

local function drawHub(x, y, progress)
    drawCentered(background, x, y, 0.021, MARKER_BACKGROUND, 0.97 * progress)
    drawCentered(outline, x, y, 0.021, CREAM, progress)
    drawCentered(background, x, y, 0.0039, CREAM, progress)
end

local function getIcon(point)
    if point.overlay == nil then
        point.overlay = Overlay.new(modDirectory .. (point.icon or (ICON_DIRECTORY .. point.key .. ".dds")), 0, 0, 0, 0)
    end
    return point.overlay
end

local function drawLabel(x, y, label, alpha, size)
    local textWidth = getTextWidth(size, label)
    if textWidth > 0.36 then
        size = size * 0.36 / textWidth
        textWidth = 0.36
    end
    local height = 0.034
    local width = textWidth + 0.044 / g_screenAspectRatio
    caption:setPosition(x - width * 0.5, y - height * 0.5)
    caption:setDimension(width, height)
    caption:setColor(1, 1, 1, alpha)
    caption:render()
    setTextAlignment(RenderText.ALIGN_CENTER)
    setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
    renderText(x, y - size * 0.40, size, label)
    setTextColor(1, 1, 1, 1)
    setTextAlignment(RenderText.ALIGN_LEFT)
end

local function drawCaption(point, key, y, alpha, size)
    drawLabel(point.x, y, g_i18n:getText(key), alpha, size)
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
    if progress == 0 or caseWheel.options == nil then return end

    local scale, detailAlpha = getWheelVisuals(progress)
    for i, option in ipairs(caseWheel.options) do
        local offset = caseOffsets[i]
        local sx = x + offset.x * CASE_WHEEL_RADIUS * scale / g_screenAspectRatio
        local sy = y + offset.y * CASE_WHEEL_RADIUS * scale
        local selected = i == caseWheel.choice
        local opacity = option.enabled and 1 or (option.empty and 0.38 or 0.60)
        drawSector(x, y, CASE_WHEEL_DIAMETER * scale, i, selected and option.enabled, progress * opacity)
        local alpha = detailAlpha * opacity
        if alpha > 0 then drawCentered(getCaseIcon(CASE_ICONS[i]), sx, sy, 0.044 * scale, CREAM, alpha) end
        if i > 3 and alpha > 0 then
            setTextAlignment(RenderText.ALIGN_CENTER)
            setTextColor(CREAM[1], CREAM[2], CREAM[3], alpha)
            renderText(sx + 0.018 * scale / g_screenAspectRatio, sy - 0.022 * scale, 0.012 * scale, tostring(i - 3))
            setTextColor(1, 1, 1, 1)
            setTextAlignment(RenderText.ALIGN_LEFT)
        end
    end
    drawHub(x, y, progress)
    local selected = caseWheel.choice ~= nil and caseWheel.options[caseWheel.choice] or nil
    if selected ~= nil and detailAlpha > 0 then
        drawLabel(x, y - CASE_WHEEL_RADIUS - 0.054, selected.text, detailAlpha * (selected.enabled and 1 or 0.75), 0.016)
    end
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
        local label = getPointLabel(point)
        if point.filter then
            local filterName = g_i18n:getText(ADS_Consumables.getFieldFilterNameKey(point.key, vehicle))
            drawLabel(point.x, point.y - 0.053, g_i18n:getText(label) .. " · " .. filterName, 1, 0.017)
        else
            drawCaption(point, label, point.y - 0.053, 1, 0.017)
        end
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
    local progress = getProgress()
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

local function getVisiblePoints(player, held)
    local showCase = caseWheel.player == player and ADS_ToolCase.getMarker(caseWheel.target, player) ~= nil
    local showDrain = vehicle ~= nil and not vehicle.isDeleted and held == serviceTool and pointKeys ~= nil
    return showCase, showDrain
end

local function drawPoints(showCase, showDrain)
    if background == nil then
        background = createMask(0)
        outline = createMask(1)
        caption = createMask(0, 1)
    end
    if showCase then drawCase() end
    if not showDrain then return end
    if previewPoint ~= nil then
        drawPreview(previewPoint)
        return
    end
    for _, key in ipairs(pointKeys) do
        local point = points[key]
        if point.visible and point ~= focus then drawMarker(point) end
    end
    if focus ~= nil then drawMarker(focus) end
end

local function canDrawCrosshair(player)
    return player.isOwner and player.camera ~= nil and player.camera.isFirstPerson and player.hands ~= nil
end

function M.draw()
    local player = g_localPlayer
    if player == nil or g_gui:getIsGuiVisible() or player:getIsInVehicle() then return end
    local held = player:getHeldHandTool()
    local showCase, showDrain = getVisiblePoints(player, held)
    if showCase or showDrain then drawPoints(showCase, showDrain) end

    if not canDrawCrosshair(player) then return end
    if held == nil and (showCase or showDrain) and nativeHandsDraw ~= nil then
        nativeHandsDraw(player.hands)
    elseif held ~= nil and (CASE_TOOL_TYPES[held.typeName] or (ADS_FieldFilters ~= nil and ADS_FieldFilters.isServiceTool(held))) then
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
            local showCase, showDrain = getVisiblePoints(player, nil)
            -- ADS_Hud draws after this callback. Move the stock reticle there
            -- only when it would otherwise be covered by a service overlay.
            if showCase or showDrain then return end
        end
        return nativeHandsDraw(self, ...)
    end
end

function M.delete()
    M.clear()
    handsEnabled = false
    M.clearCase()
    pendingTransfer = nil
    for row, masks in pairs(wheelMasks) do
        for _, overlay in ipairs(masks) do overlay:delete() end
        wheelMasks[row] = nil
    end
    for tile, overlay in pairs(caseIcons) do
        overlay:delete()
        caseIcons[tile] = nil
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

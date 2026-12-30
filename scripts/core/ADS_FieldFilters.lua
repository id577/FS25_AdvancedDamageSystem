-- ==========================================================
--                      FIELD FILTER SERVICE
-- ==========================================================
-- The server times work at the service points. Pliers leave the removed loose
-- filter beside the player; the inspection shortcut hands it to the player.
-- Installation uses the loose-part hand proxy. A service partner can take
-- away the filter they removed.
-- Timed header work is exclusive per slot and tied to the initial mount
-- through the asynchronous spawn of the removed part.

ADS_FieldFilters = ADS_FieldFilters or {}
local M = ADS_FieldFilters
local PLIERS_TYPE = (g_currentModName or "") .. ".adsFilterPliers"
local REMOVE_SOUND = "player.servicePoint.filterUnscrew"
local INSTALL_SOUND = "player.servicePoint.filterScrewIn"
local tierToPart = {ORIGINAL = "OEM", LIZARD = "AFTERMARKET", PREMIUM = "PREMIUM"}
local tierToConsumable = {OEM = "ORIGINAL", AFTERMARKET = "LIZARD", PREMIUM = "PREMIUM"}
local installPointKeys = {}
local pending, removing = {}, {}
local animation, nextServerCheck, removalNotice

local function config()
    return ADS_Config.SERVICE_POINTS.FIELD_FILTER
end

local function isPliers(tool)
    return tool ~= nil and not tool.isDeleted and tool.typeName == PLIERS_TYPE
end

function M.isServiceTool(tool)
    return isPliers(tool) or ADS_Canisters.isFieldFilterHandTool(tool)
end

function M.getPointKeys(tool)
    if isPliers(tool) then return ADS_Consumables.FIELD_FILTER_KEYS end
    local _, state = ADS_Canisters.getHeldFieldFilter(tool)
    if state == nil then return nil end
    local key = state.componentId
    if installPointKeys[key] == nil then installPointKeys[key] = {key} end
    return installPointKeys[key]
end

-- The pliers remove filters; the HUD shows removed filters to them as empty slots.
function M.isRemovalTool(tool)
    return isPliers(tool)
end

function M.getActionLabel(tool)
    return isPliers(tool) and "ads_field_filter_remove" or "ads_field_filter_install"
end

function M.getInstallState(state)
    local isUsed = state.isUsed == true or state.tier == "USED"
    return {
        targetId = state.componentId,
        quality = tierToConsumable[state.tier] or "ORIGINAL",
        clogging = isUsed and 1 - state.resource or 0,
        isUsed = isUsed
    }
end

-- A held filter always shows its own slot, on any vehicle and fitted or not. The block key
-- explains a filter for another model or a slot that still needs the pliers.
function M.getPointOffset(vehicle, key, tool)
    local offset, reach = ADS_ServicePoints.getFilterInteractionOffset(vehicle, key)
    if offset == nil then return nil end
    if isPliers(tool) then
        if ADS_Consumables.isConsumableInstalled(vehicle, key) then return offset, reach end
        return nil
    end
    local _, state = ADS_Canisters.getHeldFieldFilter(tool)
    if state ~= nil and state.componentId == key then return offset, reach end
end

local function fitsVehicle(vehicle, tool)
    local _, state = ADS_Canisters.getHeldFieldFilter(tool)
    return state ~= nil and state.vehicleModel ~= ""
        and state.vehicleModel == ADS_SparePartsBox.getVehicleModelKey(vehicle)
end

-- The pliers are a physical tool in a firm grip (ADS_Canisters proxy). They
-- stay in the hands after a removal; the old filter is put down beside the player.
local function isPliersInHand(tool)
    local spec = tool ~= nil and not tool.isDeleted and tool[ADS_Canisters.HAND_TOOL_SPEC_NAME] or nil
    return spec ~= nil and not spec.isReleased and not spec.releaseRequested
end

function M.getPointBlockKey(vehicle, player, key, tool)
    if player == nil or player.isDeleted or player.rootNode == nil or player.rootNode == 0
        or player:getIsInVehicle() or vehicle == nil or not ADS_ServicePoints.canAccess(vehicle, player)
        or tool == nil or player:getHeldHandTool() ~= tool then return "ads_service_point_unavailable" end

    local _, offset = M.getPointOffset(vehicle, key, tool)
    if offset == nil or not ADS_ServicePoints.isDrainWithinReach(vehicle, offset, getWorldTranslation(player.rootNode)) then
        return "ads_service_point_unavailable"
    end
    if not isPliers(tool) then
        if not fitsVehicle(vehicle, tool) then return "ads_field_filter_wrong_vehicle" end
        if ADS_Consumables.isConsumableInstalled(vehicle, key) then return "ads_field_filter_remove_first" end
    end
    local vehicleBlock = ADS_ServicePoints.getDrainVehicleBlockKey(vehicle, key)
    if vehicleBlock ~= nil then return vehicleBlock end

    local reason
    if isPliers(tool) then
        if not isPliersInHand(tool) or not ADS_Canisters.canTakeIntoHands(player, tool) then
            return "ads_service_point_unavailable"
        end
        reason = ADS_Consumables.getPartRemoveBlockReason(vehicle, key, player)
    else
        local _, state = ADS_Canisters.getHeldFieldFilter(tool)
        reason = ADS_Consumables.getPartInstallBlockReason(vehicle, key, M.getInstallState(state), player)
    end
    if reason ~= nil then return ADS_Consumables.getPartBlockTextKey(reason) end
end

-- ==========================================================
--                         SERVER WORK
-- ==========================================================

-- Beside the player, on the side away from the filter point, so the loose
-- filter neither lands inside the vehicle nor inside the player's capsule.
local function getDropPosition(vehicle, key, player)
    local cfg = config()
    local px, py, pz = getWorldTranslation(player.rootNode)
    local dx, dz = 0, 1
    local offset = ADS_ServicePoints.getFilterOffset(vehicle, key)
    if offset ~= nil then
        local fx, _, fz = ADS_ServicePoints.getOffsetPosition(vehicle, offset)
        local length = math.sqrt((px - fx)^2 + (pz - fz)^2)
        if length > 0.01 then dx, dz = (px - fx) / length, (pz - fz) / length end
    end
    -- Back from the point and to the player's side: dz, -dx is perpendicular.
    local back, side = cfg.DROP_BACK_METERS, cfg.DROP_SIDE_METERS
    local x, z = px + dx * back + dz * side, pz + dz * back - dx * side
    local y = py + cfg.DROP_HEIGHT_METERS
    if g_terrainNode ~= nil then
        y = math.max(y, getTerrainHeightAtWorldPos(g_terrainNode, x, 0, z) + cfg.DROP_HEIGHT_METERS)
    end
    return x, y, z
end

local function hasSameMount(work)
    return work.serviceMount == nil or ADS_ServicePoints.isWorkingUnitServiceMountCurrent(work.vehicle, work.serviceMount)
end

local function removeFilter(work, player)
    local vehicle, key, tool = work.vehicle, work.key, work.tool
    if not vehicle.isServer or removing[vehicle] ~= nil then return false end
    local state = ADS_Consumables.extractPartState(vehicle, key)
    if state == nil then return false end

    local x, y, z = getDropPosition(vehicle, key, player)
    local farmId = ADS_Consumables.getRemovedPartFarmId(vehicle, player)
    removing[vehicle] = work
    local started = ADS_SparePartsBox.spawnBox(vehicle, key, tierToPart[state.quality] or "OEM", {
        position = {x, y, z},
        farmId = farmId,
        isUsed = true,
        partState = {resource = 1 - state.clogging, stress = 0},
        callback = function(filter)
            if removing[vehicle] ~= work then
                if filter ~= nil then filter:delete() end
                return
            end
            removing[vehicle] = nil
            -- The player's farm or the grant may have changed during loading.
            if filter ~= nil and (not hasSameMount(work)
                or ADS_Consumables.getRemovedPartFarmId(vehicle, player) ~= farmId) then
                filter:delete()
                filter = nil
            end
            if tool == nil then
                if player.isDeleted then
                    if filter ~= nil then filter:delete() end
                    return
                end
                local feedback = filter == nil and ADS_Canisters.FEEDBACK.PART_UNAVAILABLE
                    or ADS_ConsumablePack.getDismantleBlockFeedback(player, vehicle, key)
                if feedback ~= nil then
                    if filter ~= nil then filter:delete() end
                    ADS_Canisters.sendFeedback(player, work.connection, feedback)
                    return
                end
            elseif filter == nil or M.getPointBlockKey(vehicle, player, key, tool) ~= nil then
                if filter ~= nil then filter:delete() end
                return
            end
            if ADS_Consumables.removePartToState(vehicle, key, player) == nil then
                filter:delete()
                return
            end

            ADS_ConsumableActionEvent.broadcastRemoval(vehicle, key)
            ADS_ConsumableActionEvent.refreshDialogs(vehicle)
            if tool == nil then
                ADS_Canisters.gripServer(player, filter, work.connection)
            end
        end
    })
    if not started then removing[vehicle] = nil end
    return started
end

-- ADS_ConsumablePack validates the inspection request before loading the loose filter.
function M.removeToHandsServer(vehicle, key, player, connection)
    return removeFilter({vehicle = vehicle, key = key, connection = connection,
        serviceMount = ADS_ServicePoints.getWorkingUnitServiceMount ~= nil and ADS_ServicePoints.getWorkingUnitServiceMount(vehicle) or nil}, player)
end

local function finishWork(player, work)
    pending[player] = nil
    if isPliers(work.tool) then return removeFilter(work, player) end
    return ADS_Canisters.installFieldFilterServer(player, work.tool, work.vehicle, work.key, work.connection)
end

function M.isActive(vehicle)
    if removing[vehicle] ~= nil then return true end
    for _, work in pairs(pending) do
        if work.vehicle == vehicle then return true end
    end
    return false
end

function M.requestServer(vehicle, key, player, begin, connection)
    if vehicle == nil or not vehicle.isServer or player == nil then return false end
    local tool = player:getHeldHandTool()
    if M.getPointBlockKey(vehicle, player, key, tool) ~= nil then return false end

    if begin then
        if removing[vehicle] ~= nil then return false end
        local mount = ADS_ServicePoints.getWorkingUnitServiceMount ~= nil and ADS_ServicePoints.getWorkingUnitServiceMount(vehicle) or nil
        if mount ~= nil then
            for other, work in pairs(pending) do
                if other ~= player and work.vehicle == vehicle and work.key == key
                    and g_time <= work.expiresAt then return false end
            end
        end
        local duration = isPliers(tool) and config().REMOVE_MS or config().INSTALL_MS
        pending[player] = {
            vehicle = vehicle, key = key, tool = tool, connection = connection, serviceMount = mount,
            readyAt = g_time + duration, expiresAt = g_time + duration + config().FINISH_GRACE_MS
        }
        return true
    end

    local work = pending[player]
    if work == nil or work.vehicle ~= vehicle or work.key ~= key or work.tool ~= tool
        or g_time > work.expiresAt then return false end
    if not hasSameMount(work) then
        pending[player] = nil
        return false
    end
    if g_time >= work.readyAt then return finishWork(player, work) end
    work.finished = true
    return true
end

function M.updateServer()
    if next(pending) == nil or (nextServerCheck ~= nil and g_time < nextServerCheck) then return end
    nextServerCheck = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
    for player, work in pairs(pending) do
        if g_time > work.expiresAt or not hasSameMount(work)
            or M.getPointBlockKey(work.vehicle, player, work.key, work.tool) ~= nil then
            pending[player] = nil
        elseif work.finished and g_time >= work.readyAt then
            finishWork(player, work)
        end
    end
end

-- ==========================================================
--                       LOCAL ANIMATION
-- ==========================================================

function M.startClient(vehicle, key, player, tool)
    if animation ~= nil or M.getPointBlockKey(vehicle, player, key, tool) ~= nil then return false end
    local removingFilter = isPliers(tool)
    local mapping = removingFilter and "filterPivot" or "filterGrip"
    local pivot = tool.i3dMappings ~= nil and tool.i3dMappings[mapping] ~= nil
        and I3DUtil.indexToObject(tool.components, mapping, tool.i3dMappings) or nil
    if pivot == nil or pivot == 0 then return false end

    local request = ADS_ConsumableActionRequestEvent
    if not request.send(vehicle, key, request.BEGIN_FILTER) then return false end
    local rx, ry, rz = getRotation(pivot)
    local sound = removingFilter and REMOVE_SOUND or INSTALL_SOUND
    animation = {
        vehicle = vehicle, key = key, player = player, tool = tool, pivot = pivot,
        rx = rx, ry = ry, rz = rz, startAt = g_time, elapsed = 0, removing = removingFilter,
        duration = removingFilter and config().REMOVE_MS or config().INSTALL_MS,
        sound = sound, playing = ADS_Audio.play2D(sound), checkAt = g_time
    }
    if not removingFilter then
        animation.x, animation.y, animation.z = getTranslation(pivot)
        -- The model is yawed relative to the view. Advance along the view axis,
        -- away from the player (+Z of the hand node points to the crosshair).
        animation.forwardX, animation.forwardY, animation.forwardZ = localDirectionToLocal(
            tool.firstPersonNode or tool.rootNode, getParent(pivot), 0, 0, 1)
    end
    return true
end

function M.getProgress()
    if animation ~= nil then return animation.elapsed / animation.duration end
end

function M.stopClient()
    local work = animation
    if work == nil then return end
    animation = nil
    if work.playing then ADS_Audio.stop(nil, work.sound) end
    if not work.tool.isDeleted then
        setRotation(work.pivot, work.rx, work.ry, work.rz)
        if not work.removing then setTranslation(work.pivot, work.x, work.y, work.z) end
    end
end

-- After the finish request the remover waits for the slot to empty (server
-- confirmation, also for a host) and is then told where the filter went.
-- Checked on the occlusion interval, only while a removal is unconfirmed.
local function updateRemovalNotice()
    local notice = removalNotice
    if notice == nil or g_time < notice.checkAt then return end
    notice.checkAt = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
    if notice.vehicle.isDeleted or g_time > notice.expiresAt then
        removalNotice = nil
    elseif not ADS_Consumables.isConsumableInstalled(notice.vehicle, notice.key) then
        removalNotice = nil
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_field_filter_removed_nearby"), config().REMOVED_MESSAGE_MS)
    end
end

function M.updateClient()
    updateRemovalNotice()
    local work = animation
    if work == nil then return end
    if work.player.isDeleted or work.player:getHeldHandTool() ~= work.tool or work.tool.isDeleted
        or work.vehicle.isDeleted or g_gui:getIsGuiVisible() then
        M.stopClient()
        return
    end
    if g_time >= work.checkAt then
        work.checkAt = g_time + ADS_Config.SERVICE_POINTS.OCCLUSION_INTERVAL_MS
        if M.getPointBlockKey(work.vehicle, work.player, work.key, work.tool) ~= nil then
            M.stopClient()
            return
        end
    end

    local wallTime = g_time - work.startAt
    local clipTime = work.playing and ADS_Audio.getPlaybackElapsed(nil, work.sound) or nil
    work.elapsed = math.min(work.duration, math.max(work.elapsed, clipTime or wallTime))
    if wallTime >= work.duration and work.elapsed >= work.duration then
        M.stopClient()
        local request = ADS_ConsumableActionRequestEvent
        if request.send(work.vehicle, work.key, request.FINISH_FILTER) and work.removing then
            removalNotice = {vehicle = work.vehicle, key = work.key, checkAt = g_time,
                expiresAt = g_time + config().REMOVED_NOTICE_TIMEOUT_MS}
        end
        return
    end

    local cfg = config()
    local angle
    if work.removing then
        local stroke = work.elapsed / cfg.PLIER_STROKE_MS
        local phase = stroke - math.floor(stroke)
        if stroke >= cfg.PLIER_STROKES then phase = 0 end
        local swing = phase < 0.46 and phase / 0.46 or (1 - phase) / 0.54
        angle = math.rad(cfg.PLIER_SWING_DEGREES) * swing * swing * (3 - 2 * swing)
    else
        -- First a quick push onto the thread (ease-out), then screwing clockwise
        -- as seen by the player, with a small thread advance.
        local seatMs = math.min(cfg.INSTALL_SEAT_MS, work.duration * 0.5)
        local seat = math.min(1, work.elapsed / seatMs)
        local turn = math.max(0, (work.elapsed - seatMs) / (work.duration - seatMs))
        seat = 1 - (1 - seat) * (1 - seat)
        local reach = cfg.INSTALL_REACH_METERS * seat + cfg.INSTALL_THREAD_METERS * turn
        angle = 2 * math.pi * cfg.FILTER_TURNS * turn
        setTranslation(work.pivot, work.x + reach * work.forwardX, work.y + reach * work.forwardY,
            work.z + reach * work.forwardZ)
    end
    setRotation(work.pivot, work.rx, work.ry + angle, work.rz)
end

function M.reset()
    M.stopClient()
    pending, removing = {}, {}
    nextServerCheck, removalNotice = nil, nil
end

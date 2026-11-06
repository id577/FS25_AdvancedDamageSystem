adsHandTools = adsHandTools or {}

local M = adsHandTools

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

local MOD_NAME = g_currentModName
local SPEC_NAME = "spec_" .. MOD_NAME .. ".adsHandTools"
local LEGACY_GREASE_GUN_FILENAME = string.lower(g_currentModDirectory .. "objects/greaseGun/greaseGun.xml"):gsub("\\", "/")

-- The air blower uses the remote carrier's requested target on the server.
-- Only a current local raycast supplies the dust hit distance; otherwise
-- the emitter stays at the nozzle.
-- Loose air filters share the blower's aiming, sound and dust path; only
-- the server removes their current clogging, retaining the permanent floor.
-- Call the part's registered methods: its vehicle specialization class may
-- live in a different script environment from this hand-tool specialization.

-- The physical grease gun proxy animates its single-piece body around the
-- grip for server-confirmed strokes. The local pose/short stroke queue is
-- visual only; it does not affect grease use or saved/networked state.
-- Successful strokes confirm each serviced point through the maintenance
-- history, so workshop recommendations follow the achieved lubrication.

-- Refresh interval of the bottom hint line; every refresh costs a raycast.
local ACTION_HINT_REFRESH_MS = 200

-- Icons of the bottom hint line, relative to the mod directory.
local HINT_ICONS = {
    greaseGun = "images/icons/workshop/workshop_lubrication.dds",
    airBlower = "images/icons/workshop/workshop_performance_cooling.dds",
    jumperCables = "images/icons/workshop/workshop_performance_battery_charge.dds"
}

-- ==========================================================
--                          HELPERS
-- ==========================================================

-- ----------------------------------------------------------
--                          GENERAL
-- ----------------------------------------------------------

-- A repair contract vehicle before the customer's approval: no blowing out
-- or greasing yet (ADS_RepairContracts).
local function isContractWorkLocked(vehicle)
    return ADS_RepairContracts ~= nil and ADS_RepairContracts.isWorkLocked(vehicle)
end

local function getRaycastDistance()
    local fieldCare = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    return (fieldCare ~= nil and fieldCare.RAYCAST_DISTANCE) or 1.5
end

local function log_dbg(...)
    if ADS_Config ~= nil and ADS_Config.DEBUG then
        local args = {...}
        for i = 1, #args do
            args[i] = tostring(args[i])
        end
        print("[ADS_HAND_TOOLS] " .. table.concat(args, " "))
    end
end

local function ensureSpec(object)
    local spec = object[SPEC_NAME]
    if spec == nil then
        spec = {}
        object[SPEC_NAME] = spec
    end

    return spec
end

local function getToolKind(handTool)
    local configFileName = string.lower(handTool ~= nil and handTool.configFileName or "")

    if string.find(configFileName, "airblower", 1, true) then
        return "airBlower"
    end

    if string.find(configFileName, "greasegun", 1, true) then
        return "greaseGun"
    end

    if string.find(configFileName, "jumpercables", 1, true) then
        return "jumperCables"
    end

    return "unknown"
end

local function getIsMobileChargerCables(handTool)
    local configFileName = string.lower(handTool ~= nil and handTool.configFileName or "")
    return string.find(configFileName, "mobilecharger/chargerjumpercables", 1, true) ~= nil
        or string.find(configFileName, "mobilecharger\\chargerjumpercables", 1, true) ~= nil
end

local function resolveMappedNode(object, mappingKey)
    if object == nil or object.components == nil or object.i3dMappings == nil then
        return nil
    end

    -- Shared specializations probe optional nodes; skip ids this tool's XML
    -- does not map so I3DUtil does not log "Index not found".
    if object.i3dMappings[mappingKey] == nil then
        return nil
    end

    return I3DUtil.indexToObject(object.components, mappingKey, object.i3dMappings)
end

-- ----------------------------------------------------------
--                         TOOL BOX
-- ----------------------------------------------------------

-- The case's native design configuration owns both textures. The tethered
-- wrench is a separate object, so apply its material after either load order
-- and after shop configuration changes; no extra saved or streamed state.
-- Storage can delete a temporary box inside its loading callback. Its holder
-- must finish without registering itself again after that callback returns.
local TOOL_BOX_FILENAME = string.lower(g_currentModDirectory .. "objects/toolBox/toolBox.xml"):gsub("\\", "/")
local TOOL_BOX_MATERIAL_SLOT = "adsToolBox_mat"
local WRENCH_MATERIAL_SLOT = "adsImpactWrench_mat"

local function isToolBox(vehicle)
    local filename = vehicle ~= nil and vehicle.configFileName or nil
    return type(filename) == "string" and string.lower(filename):gsub("\\", "/") == TOOL_BOX_FILENAME
end

--- Calls fn for node and every shape below it (the case and the wrench are
--- built from several moving parts that share one material).
local function forEachShape(node, fn)
    if node == nil or node == 0 then
        return
    end
    if getHasClassId(node, ClassIds.SHAPE) then
        fn(node)
    end
    for i = 0, getNumOfChildren(node) - 1 do
        forEachShape(getChildAt(node, i), fn)
    end
end

local function prepareToolBoxMaterialSlots(vehicle, configItem)
    if not isToolBox(vehicle) or configItem.configName ~= "design" then
        return
    end

    forEachShape(resolveMappedNode(vehicle, "toolBox_vis"), function(node)
        setMaterialSlotName(node, 0, TOOL_BOX_MATERIAL_SLOT)
    end)
end

local function applyToolBoxWrenchMaterial(vehicle, handTool)
    if not isToolBox(vehicle) or handTool == nil then
        return
    end

    local node = resolveMappedNode(handTool, "wrench_vis")
    if node == nil then
        return
    end

    local designId = vehicle.configurations ~= nil and vehicle.configurations.design or 1
    local configKey = string.format("vehicle.designConfigurations.designConfiguration(%d)", (designId or 1) - 1)
    vehicle.xmlFile:iterate(configKey .. ".material", function(_, materialKey)
        if vehicle.xmlFile:getValue(materialKey .. "#materialSlotName") == WRENCH_MATERIAL_SLOT then
            local material = VehicleMaterial.new(vehicle.baseDirectory)
            material:loadFromXML(vehicle.xmlFile, materialKey, vehicle.customEnvironment)
            -- Trigger and socket are child shapes of the body with the same material.
            forEachShape(node, function(shape)
                material:applyToMaterial(shape, 0)
            end)
        end
    end)
end

local function updateToolBoxWrenchMaterials(vehicle, configItem)
    if not isToolBox(vehicle) or configItem.configName ~= "design" then
        return
    end

    local spec = vehicle.spec_handToolHolders
    for _, holder in ipairs(spec ~= nil and spec.handToolHolders or {}) do
        applyToolBoxWrenchMaterial(vehicle, holder.spawnedHandTool)
    end
end

local function onToolBoxWrenchLoaded(holder, handTool)
    applyToolBoxWrenchMaterial(holder.parent, handTool)
end

local function onToolBoxHolderFinishedLoading(holder, superFunc, ...)
    local vehicle = holder.parent
    if not isToolBox(vehicle) then
        return superFunc(holder, ...)
    end

    -- Mirror the stock completion order, but recheck ownership after the
    -- callback: HandToolHolder.delete clears parent when storage disposes
    -- of its visual box during this call. Registering it again leaks both
    -- the holder and an interaction referencing the deleted scene node.
    holder.callback(holder.callbackTarget, holder, holder.callbackArgs)
    if holder.parent ~= vehicle or vehicle.isDeleted then
        return
    end

    g_currentMission.handToolSystem:addHandToolHolder(holder)
    if holder.activationTrigger == nil then
        g_currentMission.activatableObjectsSystem:addActivatable(holder.activatable)
    end
end

function M.installToolBoxColorHooks()
    VehicleConfigurationDataMaterial.onLoadFinished = Utils.prependedFunction(
        VehicleConfigurationDataMaterial.onLoadFinished, prepareToolBoxMaterialSlots)
    VehicleConfigurationDataMaterial.onLoadFinished = Utils.appendedFunction(
        VehicleConfigurationDataMaterial.onLoadFinished, updateToolBoxWrenchMaterials)
    HandToolHolder.onSpawnedHandToolLoaded = Utils.appendedFunction(
        HandToolHolder.onSpawnedHandToolLoaded, onToolBoxWrenchLoaded)
    HandToolHolder.onFinishedLoading = Utils.overwrittenFunction(
        HandToolHolder.onFinishedLoading, onToolBoxHolderFinishedLoading)
    HandToolHolderActivatable.run = Utils.overwrittenFunction(HandToolHolderActivatable.run, function(activatable, superFunc)
        return ADS_ToolCase.runHolderAction(activatable, superFunc)
    end)

    -- Wake the case interaction and charger display after holder changes.
    local function onHolderChanged(holder)
        if ADS_ToolCase ~= nil then
            ADS_ToolCase.onHolderChanged(holder)
        end
        if ADS_MobileCharger ~= nil then
            ADS_MobileCharger.onHolderChanged(holder)
        end
    end
    -- Overwrite, not append: pickup/drop return values are used by callers.
    local function notifyAfter(holder, superFunc, ...)
        local result = superFunc(holder, ...)
        onHolderChanged(holder)
        return result
    end
    for _, name in ipairs({ "setPlayerInRange", "onDropHandTool" }) do
        HandToolHolder[name] = Utils.overwrittenFunction(HandToolHolder[name], notifyAfter)
    end
    HandToolHolder.onPickupHandTool = Utils.overwrittenFunction(HandToolHolder.onPickupHandTool,
        function(holder, superFunc, handTool, ...)
            local result = superFunc(holder, handTool, ...)
            if result == true then M.onHandToolStored(holder, handTool) end
            onHolderChanged(holder)
            return result
        end)
end

-- ----------------------------------------------------------
--                          RAYCAST
-- ----------------------------------------------------------

local function getRaycastVehicle(handTool, maxDistance)
    local spec = ensureSpec(handTool)
    spec.raycastVehicle = nil
    spec.raycastVehicleDistance = math.huge
    spec.raycastHitX = nil
    spec.raycastHitY = nil
    spec.raycastHitZ = nil
    spec.raycastHitNX = nil
    spec.raycastHitNY = nil
    spec.raycastHitNZ = nil

    if spec.raycastNode == nil or spec.raycastNode == 0 then
        log_dbg("Raycast aborted: raycastNode is missing")
        return nil
    end

    local x, y, z = getWorldTranslation(spec.raycastNode)
    local dx, dy, dz = localDirectionToWorld(spec.raycastNode, 0, 0, -1)

    raycastAll(x, y, z, dx, dy, dz, maxDistance or getRaycastDistance(), "handToolRaycastCallback", handTool, nil, false, true)

    return spec.raycastVehicle
end

-- ----------------------------------------------------------
--                       INPUT DISPLAY
-- ----------------------------------------------------------

local function setActionText(handTool, text)
    local spec = ensureSpec(handTool)
    if spec.activateActionEventId ~= nil then
        g_inputBinding:setActionEventText(spec.activateActionEventId, text)
    end
end

local function getDefaultActionText(handTool)
    local toolKind = getToolKind(handTool)

    if toolKind == "airBlower" then
        return g_i18n:getText("ads_air_blower_action")
    elseif toolKind == "greaseGun" then
        return g_i18n:getText("ads_grease_gun_action")
    elseif toolKind == "jumperCables" then
        if g_i18n ~= nil and g_i18n.hasText ~= nil and g_i18n:hasText("ads_jumper_cables_action") then
            return g_i18n:getText("ads_jumper_cables_action")
        end

        return "Connect jumper cables"
    end

    return ""
end

-- ----------------------------------------------------------
--                     AUDIO AND VISUALS
-- ----------------------------------------------------------

local function setToolSoundState(handTool, shouldPlay)
    local spec = ensureSpec(handTool)
    if spec == nil or spec.samples == nil then
        return
    end

    local sample = nil
    if spec.toolKind == "airBlower" then
        sample = spec.samples.airBlower
    end

    if sample == nil then
        return
    end

    if shouldPlay and not spec.toolSoundPlaying then
        if ADS_Audio ~= nil then ADS_Audio.play(handTool, "tool.airBlower") end
        spec.toolSoundPlaying = true
    elseif not shouldPlay and spec.toolSoundPlaying then
        if ADS_Audio ~= nil then ADS_Audio.stop(handTool, "tool.airBlower") end
        spec.toolSoundPlaying = false
    end
end

local function setAirResistanceSoundState(handTool, shouldPlay)
    local spec = ensureSpec(handTool)
    if spec == nil or spec.samples == nil then
        return
    end

    local sample = nil
    if spec.toolKind == "airBlower" then
        sample = spec.samples.airBlowerAirResistance
    end

    if sample == nil then
        return
    end

    if shouldPlay and not spec.airResistanceSoundPlaying then
        if ADS_Audio ~= nil then ADS_Audio.play(handTool, "tool.airBlower.airResistance") end
        spec.airResistanceSoundPlaying = true
    elseif not shouldPlay and spec.airResistanceSoundPlaying then
        if ADS_Audio ~= nil then ADS_Audio.stop(handTool, "tool.airBlower.airResistance") end
        spec.airResistanceSoundPlaying = false
    end
end

local function resetDustEmitterPosition(handTool)
    local spec = ensureSpec(handTool)
    if spec.dustEmitterRootNode ~= nil and spec.dustEmitterRootNode ~= 0 then
        setTranslation(
            spec.dustEmitterRootNode,
            spec.dustEmitterBaseX or 0,
            spec.dustEmitterBaseY or 0,
            spec.dustEmitterBaseZ or 0
        )
    end
end

local function setDustEmitterDistance(handTool, distance)
    local spec = ensureSpec(handTool)
    if spec.dustEmitterRootNode == nil or spec.dustEmitterRootNode == 0 then
        return
    end

    local numericDistance = tonumber(distance)
    if numericDistance == nil or numericDistance ~= numericDistance
        or numericDistance == math.huge or numericDistance == -math.huge then
        resetDustEmitterPosition(handTool)
        return
    end

    local clampedDistance = math.max(numericDistance, 0.1)

    setTranslation(
        spec.dustEmitterRootNode,
        spec.dustEmitterBaseX or 0,
        spec.dustEmitterBaseY or 0,
        -clampedDistance
    )
end

-- ----------------------------------------------------------
--                       JUMPER CABLES
-- ----------------------------------------------------------

local function updateJumperCablesVisibility(handTool)
    local spec = ensureSpec(handTool)
    if spec.toolKind ~= "jumperCables" then
        return
    end

    local tethered = handTool.spec_tethered
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    local isStored = spec.isMobileChargerCables and holder ~= nil and holder:getHandTool() == handTool
    local isChargerConnected = spec.isMobileChargerCables and spec.connectedVehicleA ~= nil and not isStored

    if spec.leftPairNode ~= nil and spec.leftPairNode ~= 0 then
        setVisibility(spec.leftPairNode, isStored or (not isChargerConnected and spec.connectedVehicleA == nil))
    end

    if spec.rightPairNode ~= nil and spec.rightPairNode ~= 0 then
        setVisibility(spec.rightPairNode, isStored or (not isChargerConnected and spec.connectedVehicleB == nil))
    end
end

local function getMobileChargerSource(handTool)
    local tethered = handTool ~= nil and handTool.spec_tethered or nil
    local holder = tethered ~= nil and tethered.attachedHolder or nil
    return holder ~= nil and holder.parent or nil
end

local function getObjectRootNode(object)
    if object == nil then
        return nil
    end
    if object.rootNode ~= nil then
        return object.rootNode
    end
    return object.components ~= nil and object.components[1] ~= nil and object.components[1].node or nil
end

local function getObjectDistance(objectA, objectB)
    local nodeA = getObjectRootNode(objectA)
    local nodeB = getObjectRootNode(objectB)
    if nodeA == nil or nodeB == nil or not entityExists(nodeA) or not entityExists(nodeB) then
        return math.huge
    end

    local ax, ay, az = getWorldTranslation(nodeA)
    local bx, by, bz = getWorldTranslation(nodeB)
    return MathUtil.vector3Length(bx - ax, by - ay, bz - az)
end

local function getMobileChargerMaxDistance()
    return ((ADS_Config or {}).HAND_TOOLS or {}).MOBILE_CHARGER_MAX_CONNECTION_DISTANCE or 5.0
end

local function isMobileChargerInRange(source, vehicle)
    return getObjectDistance(source, vehicle) <= getMobileChargerMaxDistance()
end

local function isMobileChargerConnectionValid(handTool, vehicle)
    local source = getMobileChargerSource(handTool)
    if source == nil or source.isDeleted == true or vehicle == nil or vehicle.isDeleted == true
        or ADS_Electrical == nil or not ADS_Electrical.isValidMobileChargerTarget(vehicle) then
        return false
    end

    local connection = vehicle.spec_AdvancedDamageSystem.externalPowerConnection
    if not ADS_Electrical.isMobileChargerConnection(connection, source) then
        return false
    end

    local vehicleSpeed = math.abs(tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0)
    local sourceSpeed = math.abs(tonumber(source.getLastSpeed ~= nil and source:getLastSpeed() or 0) or 0)
    return isMobileChargerInRange(source, vehicle) and vehicleSpeed <= 1 and sourceSpeed <= 1
end

local function normalizeConnectedVehicle(vehicle)
    if vehicle == nil then
        return nil
    end

    if vehicle.getRootVehicle ~= nil then
        return vehicle:getRootVehicle()
    end

    return vehicle
end

local function areVehiclesExternallyConnected(vehicleA, vehicleB)
    vehicleA = normalizeConnectedVehicle(vehicleA)
    vehicleB = normalizeConnectedVehicle(vehicleB)

    if vehicleA == nil or vehicleB == nil or vehicleA == vehicleB then
        return false
    end

    local specA = vehicleA.spec_AdvancedDamageSystem
    local specB = vehicleB.spec_AdvancedDamageSystem
    if specA == nil or specB == nil then
        return false
    end

    local connectionA = specA.externalPowerConnection
    if type(connectionA) == "table" and connectionA.object ~= nil then
        connectionA = connectionA.object
    end

    local connectionB = specB.externalPowerConnection
    if type(connectionB) == "table" and connectionB.object ~= nil then
        connectionB = connectionB.object
    end

    return connectionA == vehicleB and connectionB == vehicleA
end

-- ----------------------------------------------------------
--                     ACTION HINT LINE
-- ----------------------------------------------------------

-- Native bottom context: what the primary action will do to the target.
-- Explanations such as discarded grease remain in ADS_Hud.setHandActionHint.
-- Reuse the callback/server rules to show only applicable actions.

local function getVehicleName(vehicle)
    return vehicle.getFullName ~= nil and vehicle:getFullName() or ""
end

local function formatHint(textKey, vehicle)
    return string.format(g_i18n:getText(textKey), getVehicleName(vehicle))
end

-- The grease gun names the point it reaches on the side under the crosshair.
local function getGreaseGunHint(handTool, spec, vehicle)
    local _, _, gunTier = M.getGunGrease(handTool)
    local _, _, keys, reason = ADS_Consumables.findLubricationTarget(
        vehicle, spec.raycastHitX, spec.raycastHitY, spec.raycastHitZ, gunTier)
    local pointName = reason == nil and ADS_Consumables.getLubricationPointsName(keys) or nil
    if pointName == nil then
        return nil
    end
    return g_i18n:getText("ads_hint_lubricate_" .. pointName)
end

local function getAirBlowerTargetState(vehicle)
    local filter = vehicle ~= nil and vehicle.getAirFilterCleaningState ~= nil
        and vehicle:getAirFilterCleaningState() or nil
    if filter ~= nil then
        local dust = math.max((tonumber(filter.clogging) or 0) - (tonumber(filter.permanentClogging) or 0), 0)
        return true, dust <= 0, dust, true
    end
    local vehicleSpec = vehicle ~= nil and vehicle.spec_AdvancedDamageSystem or nil
    if vehicleSpec == nil then return false, false, 0, false end
    local dust = (tonumber(vehicleSpec.radiatorClogging) or 0) + (tonumber(vehicleSpec.airIntakeClogging) or 0)
    return AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut"), dust <= 0, dust, false
end

local function canReachAirFilter(handTool, vehicle)
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    local mission = g_currentMission
    local settings = ADS_Config.HAND_TOOLS
    local maxDistance = tonumber(settings.CANISTER_GRIP_MAX_DISTANCE) or 3
    -- Vehicle.getDistanceToNode is an interaction hook: loose pallet-based
    -- parts inherit its infinite default. Measure their physical position.
    return player ~= nil and player.isDeleted ~= true and player.rootNode ~= nil
        and getObjectDistance(player, vehicle) <= maxDistance
        and (mission == nil or mission.accessHandler == nil or mission.accessHandler.canPlayerAccess == nil
            or mission.accessHandler:canPlayerAccess(vehicle, player))
end

local function getAirBlowerHint(vehicle)
    local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)
    local actionText = isFilter and g_i18n:getText("ads_air_filter_clean_action") or nil
    if needsBlowOut and not isAlreadyClean then
        if isFilter then return actionText, actionText end
        return formatHint("ads_hint_blow_out", vehicle)
    end
    return nil, actionText
end

local function getAirBlowerCleanText(isFilter)
    return g_i18n:getText(isFilter and "ads_air_filter_already_clean" or "ads_air_blower_already_clean")
end

local function getJumperCablesHint(handTool, spec, vehicle)
    if vehicle == spec.connectedVehicleA or vehicle == spec.connectedVehicleB then
        return formatHint("ads_hint_jumper_disconnect", vehicle)
    end

    if spec.isMobileChargerCables then
        if spec.connectedVehicleA == nil
            and ADS_Electrical ~= nil
            and ADS_Electrical.isValidMobileChargerTarget(vehicle) then
            local source = getMobileChargerSource(handTool)
            if source == nil then return nil end
            if not isMobileChargerInRange(source, normalizeConnectedVehicle(vehicle)) then
                return nil, string.format(g_i18n:getText("ads_charger_cables_too_far"), getMobileChargerMaxDistance())
            end
            return formatHint("ads_hint_jumper_connect", vehicle)
        end
        return nil
    end

    local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
    if firstVehicle == nil then
        return formatHint("ads_hint_jumper_connect", vehicle)
    end

    if spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        return nil
    end

    if ADS_Electrical ~= nil and ADS_Electrical.isValidPowerPair(firstVehicle, vehicle) then
        return formatHint("ads_hint_jumper_connect", vehicle)
    end
    return nil
end

local getReloadHint

local function getActionHintText(handTool)
    local spec = ensureSpec(handTool)
    if spec.toolKind == "greaseGun" then
        local reloadHint, noticeText = getReloadHint(handTool)
        if reloadHint ~= nil or noticeText ~= nil then
            return reloadHint, noticeText, g_i18n:getText("ads_ws_detail_replace")
        end
    end

    local vehicle = getRaycastVehicle(handTool, getRaycastDistance())
    if spec.toolKind == "airBlower" then
        local hint, actionText = getAirBlowerHint(vehicle)
        setActionText(handTool, actionText or spec.activateText)
        return hint, nil, actionText
    end
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return nil
    end

    if spec.toolKind == "greaseGun" then
        return getGreaseGunHint(handTool, spec, vehicle)
    elseif spec.toolKind == "jumperCables" then
        return getJumperCablesHint(handTool, spec, vehicle)
    end
    return nil
end

--- Owner client, while the tool is held: throttled hint refresh. Keeps the
--- update running, since an idle tool is otherwise not updated.
local function updateActionHint(handTool, dt)
    local spec = ensureSpec(handTool)
    spec.actionHintTimer = math.max((spec.actionHintTimer or 0) - (dt or 0), 0)
    if spec.actionHintTimer <= 0 then
        spec.actionHintTimer = ACTION_HINT_REFRESH_MS
        spec.actionHintText, spec.actionNoticeText, spec.actionContextText = getActionHintText(handTool)
        spec.actionHintIcon = HINT_ICONS[spec.toolKind]
    end

    handTool:raiseActive()
end

-- ==========================================================
--                    STATE INITIALIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                      STATE DEFAULTS
-- ----------------------------------------------------------

local function initializeToolState(handTool, spec)
    spec.toolKind = getToolKind(handTool)
    spec.isMobileChargerCables = getIsMobileChargerCables(handTool)
    spec.activateText = getDefaultActionText(handTool)
    spec.isActive = false
    spec.activatePressed = false
    spec.raycastVehicle = nil
    spec.raycastVehicleDistance = math.huge
    spec.raycastHitX = nil
    spec.raycastHitY = nil
    spec.raycastHitZ = nil
    spec.raycastHitNX = nil
    spec.raycastHitNY = nil
    spec.raycastHitNZ = nil
    spec.raycastNode = resolveMappedNode(handTool, "raycastNode")
    spec.leftPairNode = nil
    spec.rightPairNode = nil
    spec.dustEmitterNode = nil
    spec.dustEmitterRootNode = nil
    spec.dustEmitterBaseX = nil
    spec.dustEmitterBaseY = nil
    spec.dustEmitterBaseZ = nil
    spec.dustParticleSystem = nil
    spec.lastAirBlowerHintKey = nil
    spec.serverUseActive = false
    spec.serverTargetVehicle = nil
    spec.lastSentNetworkState = nil
    spec.lastSentUseTargetVehicle = nil
    spec.toolSoundPlaying = false
    spec.airResistanceSoundPlaying = false
    spec.actionHintTimer = 0
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionContextText = nil
    spec.actionHintIcon = nil
    spec.samples = spec.samples or {}

    -- Grease gun, server-owned and streamed: a counter of pump strokes and
    -- the level of the greased point(s) after the last one.
    spec.greaseStrokeCount = 0
    spec.greaseLevel = 0
    -- Grease in the physical gun as streamed to clients, and a counter of
    -- reloads from cartridges.
    spec.gunGrams = 0
    spec.gunTierIndex = 0
    spec.gunGreaseKnown = false
    spec.greaseReloadCount = 0

    -- Grease gun, owner client: the point of the last click and how long its
    -- activity bar stays up.
    spec.greasePointName = nil
    spec.greaseDisplayUntil = 0
    spec.greaseAnimation = nil
    spec.greaseHose = nil
end

-- ----------------------------------------------------------
--                    GREASE GUN ANIMATION
-- ----------------------------------------------------------

local function captureAnimatedPart(handTool, mappingKey)
    local node = resolveMappedNode(handTool, mappingKey)
    if node == nil or node == 0 then
        return nil
    end
    local rx, ry, rz = getRotation(node)
    local x, y, z = getTranslation(node)
    return { node = node, rx = rx, ry = ry, rz = rz, x = x, y = y, z = z }
end

local function initializeGreaseGunAnimation(handTool, spec)
    if not handTool.isClient or spec.toolKind ~= "greaseGun" then
        return
    end
    local pump = captureAnimatedPart(handTool, "pumpPivot")
    if pump == nil then
        return
    end

    local config = ADS_Config.HAND_TOOLS.GREASE_STROKE_ANIMATION
    spec.greaseAnimation = {
        node = pump.node, rx = pump.rx, ry = pump.ry, rz = pump.rz,
        x = pump.x, y = pump.y, z = pump.z,
        -- Lever gun mechanism (model frame: the plunger slides along -X, the
        -- lever and link swing about local Z; negative angles close the lever
        -- toward the barrel). Older models without these nodes keep the tilt.
        lever = captureAnimatedPart(handTool, "leverPivot"),
        link = captureAnimatedPart(handTool, "linkPivot"),
        plunger = captureAnimatedPart(handTool, "plungerNode"),
        pumping = false, elapsed = 0, queuedStrokes = 0,
        pressDuration = math.max(config.PRESS_DURATION_MS, 1),
        returnDuration = math.max(config.RETURN_DURATION_MS, 1),
        tiltAngle = math.rad(config.TILT_DEGREES),
        forward = config.FORWARD_METERS,
        leverAngle = math.rad(config.LEVER_DEGREES or 0),
        linkAngle = math.rad(config.LINK_DEGREES or 0),
        plungerStroke = config.PLUNGER_STROKE_METERS or 0,
        maxQueuedStrokes = math.max(math.floor(config.MAX_QUEUED_STROKES), 0)
    }
end

local function poseAnimatedPart(part, angleZ, offsetX)
    if part ~= nil then
        setRotation(part.node, part.rx, part.ry, part.rz + (angleZ or 0))
        setTranslation(part.node, part.x + (offsetX or 0), part.y, part.z)
    end
end

local function setGreaseGunPose(animation, pressure, forward)
    setRotation(animation.node, animation.rx + animation.tiltAngle * pressure, animation.ry, animation.rz)
    setTranslation(animation.node, animation.x, animation.y, animation.z - forward)
    poseAnimatedPart(animation.lever, -animation.leverAngle * pressure)
    poseAnimatedPart(animation.link, -animation.linkAngle * pressure)
    poseAnimatedPart(animation.plunger, 0, -animation.plungerStroke * pressure)
end

local function resetGreaseGunAnimation(handTool)
    local animation = ensureSpec(handTool).greaseAnimation
    if animation == nil or not animation.pumping then
        return
    end

    animation.pumping = false
    animation.elapsed = 0
    animation.queuedStrokes = 0
    setGreaseGunPose(animation, 0, 0)
end

local function startGreaseGunAnimation(handTool, strokeCount)
    local animation = ensureSpec(handTool).greaseAnimation
    if animation == nil or not handTool:getIsHeld() then
        return
    end

    local count = strokeCount or 1
    if not animation.pumping then
        animation.pumping = true
        animation.elapsed = 0
        count = count - 1
    end
    animation.queuedStrokes = math.min(animation.queuedStrokes + count, animation.maxQueuedStrokes)
    handTool:raiseActive()
end

local function updateGreaseGunAnimation(handTool, dt)
    local animation = ensureSpec(handTool).greaseAnimation
    if animation == nil or not animation.pumping then
        return
    end
    if not handTool:getIsHeld() then
        resetGreaseGunAnimation(handTool)
        return
    end

    -- Only visual transforms run each frame. Carry the full elapsed time
    -- across the bounded queue, including long frames that finish a stroke.
    local duration = animation.pressDuration + animation.returnDuration
    animation.elapsed = animation.elapsed + math.max(dt or 0, 0)
    while animation.elapsed >= duration do
        if animation.queuedStrokes == 0 then
            resetGreaseGunAnimation(handTool)
            return
        end
        animation.elapsed = animation.elapsed - duration
        animation.queuedStrokes = animation.queuedStrokes - 1
    end

    local progress, pressure
    if animation.elapsed < animation.pressDuration then
        progress = animation.elapsed / animation.pressDuration
        pressure = progress * progress * (3 - 2 * progress)
    else
        progress = (animation.elapsed - animation.pressDuration) / animation.returnDuration
        pressure = 1 - progress * progress * (3 - 2 * progress)
    end
    local player = handTool:getCarryingPlayer()
    local firstPerson = player ~= nil and player == g_localPlayer
        and player.camera ~= nil and player.camera.isFirstPerson
    -- This model faces local -Z in its camera pose. In third person the
    -- pivot stays on the character's hand instead of sliding out of the grip.
    local forward = firstPerson and animation.forward * pressure or 0
    setGreaseGunPose(animation, pressure, forward)
    handTool:raiseActive()
end

-- ----------------------------------------------------------
--                     GREASE GUN HOSE
-- ----------------------------------------------------------

-- The held gun's hose is a chain of capsule segments placed along one cubic
-- curve from the outlet (first segment's rest position) to the coupler. The
-- coupler end is a damped spring in world space, so the hose lags behind and
-- swings as the player moves. While a pump stroke plays, the end blends onto
-- hoseTarget (an invisible node in front of the gun) as if pushed onto a
-- nipple. The item on the ground keeps its static hose mesh.

local function hoseNormalize(x, y, z)
    local length = math.sqrt(x * x + y * y + z * z)
    if length < 1e-9 then
        return 0, 0, 1, 0
    end
    return x / length, y / length, z / length, length
end

local function hoseCurvePoint(curve, t)
    local u = 1 - t
    local b0, b1, b2, b3 = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
    return b0 * curve[1] + b1 * curve[4] + b2 * curve[7] + b3 * curve[10],
        b0 * curve[2] + b1 * curve[5] + b2 * curve[8] + b3 * curve[11],
        b0 * curve[3] + b1 * curve[6] + b2 * curve[9] + b3 * curve[12]
end

local function buildHoseCurve(hose, ex, ey, ez, ax, ay, az)
    local config = ADS_Config.HAND_TOOLS.GREASE_HOSE
    local p0, dir = hose.start, config.START_DIR
    local curve = hose.curve
    curve[1], curve[2], curve[3] = p0[1], p0[2], p0[3]
    curve[4] = p0[1] + dir[1] * config.START_ARM
    curve[5] = p0[2] + dir[2] * config.START_ARM
    curve[6] = p0[3] + dir[3] * config.START_ARM
    curve[7], curve[8], curve[9] = ex - ax * config.END_ARM, ey - ay * config.END_ARM, ez - az * config.END_ARM
    curve[10], curve[11], curve[12] = ex, ey, ez
    return curve
end

local function getHoseUp(x, y, z)
    -- The model's hose lies in the body's XY plane, so local Z is its normal.
    if math.abs(z) > 0.95 then
        return 1, 0, 0
    end
    return 0, 0, 1
end

local function placeGreaseHose(hose, ex, ey, ez, ax, ay, az)
    local curve = buildHoseCurve(hose, ex, ey, ez, ax, ay, az)
    local px, py, pz = curve[1], curve[2], curve[3]
    for i, segment in ipairs(hose.segments) do
        local qx, qy, qz = hoseCurvePoint(curve, hose.params[i])
        local dx, dy, dz, length = hoseNormalize(qx - px, qy - py, qz - pz)
        setTranslation(segment, px, py, pz)
        if length > 0 then
            local ux, uy, uz = getHoseUp(dx, dy, dz)
            setDirection(segment, dx, dy, dz, ux, uy, uz)
            setScale(segment, 1, 1, length / hose.segmentLength)
        end
        px, py, pz = qx, qy, qz
    end
    local ux, uy, uz = getHoseUp(ax, ay, az)
    setTranslation(hose.coupler, ex, ey, ez)
    setDirection(hose.coupler, ax, ay, az, ux, uy, uz)
end

local function initializeGreaseGunHose(handTool, spec)
    if not handTool.isClient or spec.toolKind ~= "greaseGun" then
        return
    end
    local root = resolveMappedNode(handTool, "hose")
    local coupler = resolveMappedNode(handTool, "hoseCoupler")
    if root == nil or root == 0 or coupler == nil or coupler == 0 then
        return
    end

    local segments = {}
    for i = 0, getNumOfChildren(root) - 1 do
        local child = getChildAt(root, i)
        if child ~= coupler then
            segments[#segments + 1] = child
        end
    end
    if #segments == 0 then
        return
    end

    local config = ADS_Config.HAND_TOOLS.GREASE_HOSE
    local sx, sy, sz = getTranslation(segments[1])
    local rx, ry, rz = getTranslation(coupler)
    local axis = config.REST_AXIS
    local hose = {
        root = root, coupler = coupler, segments = segments,
        target = resolveMappedNode(handTool, "hoseTarget"),
        start = { sx, sy, sz }, rest = { rx, ry, rz },
        curve = {}, params = {}, attach = 0, state = nil
    }

    -- Segments follow equal arc lengths of the rest curve; the same curve
    -- parameters are reused while the curve bends, and each segment scales
    -- its length to the chord.
    local curve = buildHoseCurve(hose, rx, ry, rz, axis[1], axis[2], axis[3])
    local samples, lengths = 64, { 0 }
    local px, py, pz = curve[1], curve[2], curve[3]
    for i = 1, samples do
        local qx, qy, qz = hoseCurvePoint(curve, i / samples)
        local _, _, _, length = hoseNormalize(qx - px, qy - py, qz - pz)
        lengths[i + 1] = lengths[i] + length
        px, py, pz = qx, qy, qz
    end
    local total = lengths[samples + 1]
    local index = 1
    for i = 1, #segments do
        local wanted = total * i / #segments
        while index < samples and lengths[index + 1] < wanted do
            index = index + 1
        end
        local span = math.max(lengths[index + 1] - lengths[index], 1e-9)
        hose.params[i] = (index - 1 + (wanted - lengths[index]) / span) / samples
    end
    hose.params[#segments] = 1
    hose.length = total
    hose.segmentLength = total / #segments

    spec.greaseHose = hose
    placeGreaseHose(hose, rx, ry, rz, axis[1], axis[2], axis[3])
end

local function updateGreaseGunHose(handTool, spec, dt)
    local hose = spec.greaseHose
    if hose == nil then
        return
    end
    local config = ADS_Config.HAND_TOOLS.GREASE_HOSE
    local axis = config.REST_AXIS
    if not handTool:getIsHeld() then
        if hose.state ~= nil then
            hose.state = nil
            hose.attach = 0
            placeGreaseHose(hose, hose.rest[1], hose.rest[2], hose.rest[3], axis[1], axis[2], axis[3])
        end
        return
    end

    -- Presentation only, every frame while held: a spring step and a dozen
    -- node transforms. Long frames are capped so the spring stays stable.
    local step = math.min(math.max(dt or 0, 0), 50) / 1000
    local root, rest = hose.root, hose.rest
    local wx, wy, wz = localToWorld(root, rest[1], rest[2], rest[3])
    local state = hose.state
    if state == nil then
        state = { x = wx, y = wy, z = wz, vx = 0, vy = 0, vz = 0 }
        hose.state = state
    end
    state.vx = state.vx + (config.SPRING * (wx - state.x) - config.DAMPING * state.vx) * step
    state.vy = state.vy + (config.SPRING * (wy - state.y) - config.DAMPING * state.vy - config.GRAVITY) * step
    state.vz = state.vz + (config.SPRING * (wz - state.z) - config.DAMPING * state.vz) * step
    state.x, state.y, state.z = state.x + state.vx * step, state.y + state.vy * step, state.z + state.vz * step
    local ox, oy, oz, swing = hoseNormalize(state.x - wx, state.y - wy, state.z - wz)
    if swing > config.MAX_SWING then
        state.x, state.y, state.z = wx + ox * config.MAX_SWING, wy + oy * config.MAX_SWING, wz + oz * config.MAX_SWING
        local outward = state.vx * ox + state.vy * oy + state.vz * oz
        if outward > 0 then
            state.vx, state.vy, state.vz = state.vx - ox * outward, state.vy - oy * outward, state.vz - oz * outward
        end
    end

    -- The end point and coupler axis in the hose's (gun model) frame. The
    -- coupler tilts with the swing so the hose does not kink at the ferrule.
    local ex, ey, ez = worldToLocal(root, state.x, state.y, state.z)
    local ax, ay, az = hoseNormalize(axis[1] + (ex - rest[1]) * config.AXIS_FOLLOW,
        axis[2] + (ey - rest[2]) * config.AXIS_FOLLOW, axis[3] + (ez - rest[3]) * config.AXIS_FOLLOW)

    local animation = spec.greaseAnimation
    local attaching = animation ~= nil and animation.pumping and hose.target ~= nil and hose.target ~= 0
    local duration = attaching and config.ATTACH_MS or config.RELEASE_MS
    hose.attach = math.min(math.max(hose.attach + (attaching and 1 or -1) * (dt or 0) / math.max(duration, 1), 0), 1)
    if hose.attach > 0 and hose.target ~= nil and hose.target ~= 0 then
        local w = hose.attach * hose.attach * (3 - 2 * hose.attach)
        local tx, ty, tz = worldToLocal(root, getWorldTranslation(hose.target))
        local start = hose.start
        local dx, dy, dz, distance = hoseNormalize(tx - start[1], ty - start[2], tz - start[3])
        local reach = hose.length * config.REACH
        if distance > reach then
            tx, ty, tz = start[1] + dx * reach, start[2] + dy * reach, start[3] + dz * reach
        end
        local rdx, rdy, rdz = localDirectionToWorld(hose.target, 0, 0, -1)
        local px, py, pz = hoseNormalize(worldDirectionToLocal(root, rdx, rdy, rdz))
        ex, ey, ez = ex + (tx - ex) * w, ey + (ty - ey) * w, ez + (tz - ez) * w
        ax, ay, az = hoseNormalize(ax + (px - ax) * w, ay + (py - ay) * w, az + (pz - az) * w)
    end

    placeGreaseHose(hose, ex, ey, ez, ax, ay, az)
    handTool:raiseActive()
end

-- ----------------------------------------------------------
--                     CLIENT RESOURCES
-- ----------------------------------------------------------

local function loadToolSamples(handTool, spec)
    if not handTool.isClient then
        return
    end

    if ADS_Audio ~= nil and ADS_Audio.loadToolSamples ~= nil then
        handTool.adsAudioToolKind = spec.toolKind
        local loadedSamples = ADS_Audio.loadToolSamples(handTool)
        if loadedSamples ~= nil then
            spec.samples = loadedSamples
        end
    end
end

local function initializeAirBlowerResources(handTool, spec)
    if spec.toolKind ~= "airBlower" then
        return
    end

    spec.dustEmitterNode = resolveMappedNode(handTool, "dustEmitterNode")
    if spec.dustEmitterNode == nil or spec.dustEmitterNode == 0 then
        return
    end

    local emitterParent = getParent(spec.dustEmitterNode)
    if emitterParent ~= nil and emitterParent ~= 0 then
        spec.dustEmitterRootNode = emitterParent
    else
        spec.dustEmitterRootNode = spec.dustEmitterNode
    end

    if spec.dustEmitterRootNode ~= nil and spec.dustEmitterRootNode ~= 0 then
        spec.dustEmitterBaseX, spec.dustEmitterBaseY, spec.dustEmitterBaseZ = getTranslation(spec.dustEmitterRootNode)
    end

    local sourceParticleSystem = g_particleSystemManager:getParticleSystem("wheel_dust")
    if sourceParticleSystem == nil then
        return
    end

    spec.dustParticleSystem = ParticleUtil.copyParticleSystem(nil, nil, sourceParticleSystem, spec.dustEmitterNode)
    if spec.dustParticleSystem ~= nil then
        ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
    end
end

--- Moving upper jaws of the clamps (nodes named "clampJaw" under the pairs).
local function collectClampJaws(node, list)
    if node == nil or node == 0 then
        return
    end
    if getName(node) == "clampJaw" then
        list[#list + 1] = node
    end
    for i = 0, getNumOfChildren(node) - 1 do
        collectClampJaws(getChildAt(node, i), list)
    end
end

local function initializeJumperCablesResources(handTool, spec)
    if spec.toolKind ~= "jumperCables" then
        return
    end

    spec.leftPairNode = resolveMappedNode(handTool, "leftPair")
    spec.rightPairNode = resolveMappedNode(handTool, "rightPair")
    spec.connectedVehicleA = nil
    spec.connectedVehicleB = nil
    spec.clampJaws = {}
    collectClampJaws(spec.leftPairNode, spec.clampJaws)
    collectClampJaws(spec.rightPairNode, spec.clampJaws)
    spec.clampJawOpen = 0
    spec.clampJawShown = nil
    updateJumperCablesVisibility(handTool)
end

--- The clamps open while the owner aims them at a vehicle that can take
--- them, and snap shut otherwise (presentation only, local owner).
local function updateClampJaws(handTool, dt)
    local spec = ensureSpec(handTool)
    if spec.clampJaws == nil or #spec.clampJaws == 0 then
        return
    end
    local cfg = ADS_Config.HAND_TOOLS.JUMPER_CLAMPS or {}
    local target = (spec.isActive and spec.raycastVehicle ~= nil) and 1 or 0
    local step = (cfg.OPEN_SPEED or 6) * dt / 1000
    if spec.clampJawOpen < target then
        spec.clampJawOpen = math.min(target, spec.clampJawOpen + step)
    elseif spec.clampJawOpen > target then
        spec.clampJawOpen = math.max(target, spec.clampJawOpen - step * 1.6)
    end
    if spec.clampJawShown == spec.clampJawOpen then
        return
    end
    spec.clampJawShown = spec.clampJawOpen
    local w = spec.clampJawOpen
    local angle = -math.rad(cfg.OPEN_DEGREES or 22) * w * w * (3 - 2 * w)
    for _, node in ipairs(spec.clampJaws) do
        setRotation(node, 0, 0, angle)
    end
end

-- ----------------------------------------------------------
--                    LIFECYCLE CALLBACKS
-- ----------------------------------------------------------

function M:onLoad(savegame)
    local spec = ensureSpec(self)
    spec.dirtyFlag = self:getNextDirtyFlag()
end

function M:onPostLoad(savegame)
    local spec = ensureSpec(self)

    initializeToolState(self, spec)
    loadToolSamples(self, spec)
    initializeGreaseGunAnimation(self, spec)
    initializeGreaseGunHose(self, spec)
    initializeAirBlowerResources(self, spec)
    initializeJumperCablesResources(self, spec)

    -- Keep the old type loadable so savegames resolve it without errors, then
    -- remove it through normal server deletion after loading/holder callbacks.
    -- Reuse the deferred tool deletion queue; deleting inside load corrupts
    -- the game's registration and inventory loops.
    local filename = string.lower(self.configFileName or ""):gsub("\\", "/")
    if self.isServer and filename == LEGACY_GREASE_GUN_FILENAME then
        self.canBeSaved = false
        ADS_Canisters.deleteProxyDeferred(self)
    end
end

-- ==========================================================
--                  NETWORK SYNCHRONIZATION
-- ==========================================================

-- ----------------------------------------------------------
--                      EVENT TRANSPORT
-- ----------------------------------------------------------

local function sendHandToolStateToServer(handTool, state, force, targetVehicle)
    if handTool.isServer or g_client == nil then
        return
    end

    local spec = ensureSpec(handTool)
    if state == "use" then
        if not force and spec.lastSentUseTargetVehicle == targetVehicle then
            return
        end

        ADS_HandToolSyncEvent.send(handTool, state, targetVehicle)
        spec.lastSentUseTargetVehicle = targetVehicle
        return
    end

    if not force and spec.lastSentNetworkState == state then
        return
    end

    ADS_HandToolSyncEvent.send(handTool, state, targetVehicle)

    if state == "stop" then
        spec.lastSentUseTargetVehicle = nil
    end

    spec.lastSentNetworkState = state
end

local function broadcastJumperCablesState(handTool, state, targetVehicle)
    local spec = ensureSpec(handTool)

    if g_server ~= nil then
        ADS_JumperCablesEvent.broadcastState(handTool, state, targetVehicle, spec.connectedVehicleA, spec.connectedVehicleB)
    end

    if handTool.isClient then
        handTool:applyJumperCablesState(state, targetVehicle, spec.connectedVehicleA, spec.connectedVehicleB)
    end
end

--- Native holder transfers already validate storage and run on the server.
--- Returning the charger's own tool ends its electrical connection; clients
--- restore the stored clamp meshes while awaiting the authoritative state.
function M.onHandToolStored(holder, handTool)
    local spec = handTool ~= nil and handTool[SPEC_NAME] or nil
    if spec == nil or not spec.isMobileChargerCables
        or handTool.spec_tethered == nil or handTool.spec_tethered.attachedHolder ~= holder
        or holder:getHandTool() ~= handTool then
        return
    end
    if handTool.isServer and (spec.connectedVehicleA ~= nil or spec.connectedVehicleB ~= nil) then
        if spec.connectedVehicleA ~= nil then
            ADS_Electrical.clearMobileChargerConnection(spec.connectedVehicleA, holder.parent)
        end
        spec.connectedVehicleA, spec.connectedVehicleB = nil, nil
        broadcastJumperCablesState(handTool, "jumperStored", nil)
    end
    updateJumperCablesVisibility(handTool)
end

-- ----------------------------------------------------------
--                         AIR BLOWER
-- ----------------------------------------------------------

function M:setAirBlowerActiveServer(isActive, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    if spec.toolKind ~= "airBlower" then
        return false
    end

    if connection ~= nil then
        local player = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil and g_currentMission.connectionsToPlayer[connection] or nil
        if player == nil or self.getCarryingPlayer == nil or self:getCarryingPlayer() ~= player then
            return false
        end
    end

    spec.serverUseActive = isActive == true
    if not spec.serverUseActive then
        spec.serverTargetVehicle = nil
    end

    return true
end

function M:setAirBlowerTargetServer(targetVehicle, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    if spec.toolKind ~= "airBlower" then
        return false
    end

    if connection ~= nil then
        local player = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil and g_currentMission.connectionsToPlayer[connection] or nil
        if player == nil or self.getCarryingPlayer == nil or self:getCarryingPlayer() ~= player then
            return false
        end
    end

    spec.serverUseActive = true

    -- A part keeps its identity even when attached to a vehicle or carrier.
    local vehicle = targetVehicle
    if vehicle == nil or vehicle.getAirFilterCleaningState == nil then
        vehicle = normalizeConnectedVehicle(vehicle)
    end
    if (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or isContractWorkLocked(vehicle) then
        spec.serverTargetVehicle = nil
        return false
    end
    local needsBlowOut, _, _, isFilter = getAirBlowerTargetState(vehicle)
    if vehicle == nil or (vehicle.spec_AdvancedDamageSystem == nil and not isFilter)
        or (isFilter and (not needsBlowOut or not canReachAirFilter(self, vehicle))) then
        spec.serverTargetVehicle = nil
        return false
    end

    spec.serverTargetVehicle = vehicle
    return true
end

-- ----------------------------------------------------------
--                         GREASE GUN
-- ----------------------------------------------------------

-- One click is one pump stroke: the server pumps GREASE_STROKE_GRAMS from the
-- gun into the point(s) on the requested side of the vehicle and streams the
-- new level. Rules come from ADS_Consumables (findLubricationTarget,
-- addGrease). The physical gun (greaseGunItem.xml) holds its grease as a
-- fill unit in grams, one grease fill type per quality tier; it is bought
-- empty and loaded from a cartridge (greaseCartridge.xml) or from a box of
-- cartridges (greaseCartridgeBox.xml / greaseCartridgeBox5.xml, any vehicle
-- with the ADS_GreaseBox specialization). The retired inventory-only hand
-- tool is removed on load and cannot supply grease without a physical item.

local GREASE_FILL_UNIT = 1
local GREASE_CARTRIDGE_XML = "objects/greasecartridge/greasecartridge.xml"
local GREASE_TIER_INDEX = { LIZARD = 1, ORIGINAL = 2, PREMIUM = 3 }
local GREASE_TIER_BY_INDEX = { "LIZARD", "ORIGINAL", "PREMIUM" }
local GREASE_ACTIVITY_ICON = "workshop_lubrication.dds"

local function getGreaseSetting(name, default)
    local handTools = ADS_Config ~= nil and ADS_Config.HAND_TOOLS or nil
    return handTools ~= nil and tonumber(handTools[name]) or default
end

local function getPlayerWorldPosition(player)
    if player == nil then
        return nil
    end
    if player.getPosition ~= nil then
        local x, y, z = player:getPosition()
        if x ~= nil then
            return x, y, z
        end
    end
    if player.rootNode ~= nil and player.rootNode ~= 0 then
        return getWorldTranslation(player.rootNode)
    end
    return nil
end

local function isGreaseVehicleInReach(vehicle, player)
    return vehicle ~= nil and not vehicle.isDeleted and player ~= nil and player.rootNode ~= nil
        and vehicle.getDistanceToNode ~= nil
        and vehicle:getDistanceToNode(player.rootNode) <= getGreaseSetting("GREASE_MAX_VEHICLE_DISTANCE", 6.0)
end

--- Server: the player behind a request, or nil when it does not carry the tool.
local function getRequestingPlayer(handTool, connection)
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    if connection ~= nil then
        local connectionPlayer = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil
            and g_currentMission.connectionsToPlayer[connection] or nil
        if connectionPlayer == nil or connectionPlayer ~= player then
            return nil
        end
    end
    return player
end

-- ----------------------------------------------------------
--                    GREASE IN THE GUN
-- ----------------------------------------------------------

--- The physical gun behind a firm-grip proxy, or nil if it is unavailable.
local function getGunItem(handTool)
    if handTool.getCanisterVehicle == nil then
        return nil
    end
    local item = handTool:getCanisterVehicle()
    if item == nil or item.isDeleted or item.getFillUnitFillLevel == nil then
        return nil
    end
    return item
end

local function getItemGrease(item)
    local grams = item:getFillUnitFillLevel(GREASE_FILL_UNIT) or 0
    local capacity = item:getFillUnitCapacity(GREASE_FILL_UNIT) or 0
    local fillTypeIndex = item:getFillUnitFillType(GREASE_FILL_UNIT)
    local tier = ADS_Consumables.getGreaseTierByFillType(fillTypeIndex)
    if tier == nil then
        grams = 0
    end
    return grams, capacity, tier, fillTypeIndex
end

--- Grease in the gun: grams, capacity, tier, fill type, isLimited. Without a
--- physical item there is no grease. Clients prefer the values the tool
--- streams, the parked item may lag behind.
function M.getGunGrease(handTool)
    local spec = ensureSpec(handTool)
    local item = getGunItem(handTool)
    if item == nil then
        return 0, 0, nil, nil, true
    end

    local grams, capacity, tier, fillTypeIndex = getItemGrease(item)
    if not handTool.isServer and spec.gunGreaseKnown then
        grams = spec.gunGrams or 0
        tier = GREASE_TIER_BY_INDEX[spec.gunTierIndex or 0]
        if tier == nil then
            grams = 0
        end
    end
    return grams, capacity, tier, fillTypeIndex, true
end

local function refreshGunStreamState(handTool)
    local spec = ensureSpec(handTool)
    local item = getGunItem(handTool)
    if item == nil then
        return
    end
    local grams, _, tier = getItemGrease(item)
    spec.gunGrams = grams
    spec.gunTierIndex = GREASE_TIER_INDEX[tier or ""] or 0
    spec.gunGreaseKnown = true
    handTool:raiseDirtyFlags(spec.dirtyFlag)
end

-- ----------------------------------------------------------
--                       CARTRIDGES
-- ----------------------------------------------------------

local function endsWith(text, suffix)
    return string.sub(text, -#suffix) == suffix
end

--- A grease cartridge or a box of cartridges of this mod lying in the world
--- (not held by anyone).
function M.isGreaseCartridge(vehicle)
    if vehicle == nil or vehicle.isDeleted or vehicle.customEnvironment ~= MOD_NAME
        or vehicle.configFileName == nil or vehicle.getFillUnitFillLevel == nil then
        return false
    end
    local isBox = ADS_GreaseBox ~= nil and ADS_GreaseBox.getGramsPerCartridge ~= nil
        and ADS_GreaseBox.getGramsPerCartridge(vehicle) ~= nil
    local fileName = string.lower(string.gsub(vehicle.configFileName, "\\", "/"))
    if not isBox and not endsWith(fileName, GREASE_CARTRIDGE_XML) then
        return false
    end
    return ADS_Canisters == nil or not ADS_Canisters.isParked(vehicle)
end

--- Grease one reload takes from a cartridge source: a whole single cartridge,
--- or one cartridge of a box.
local function getCartridgeUnitGrams(source, grams)
    local perCartridge = ADS_GreaseBox ~= nil and ADS_GreaseBox.getGramsPerCartridge ~= nil
        and ADS_GreaseBox.getGramsPerCartridge(source) or nil
    if perCartridge == nil then
        return grams
    end
    return math.min(grams, perCartridge)
end

--- Cartridges left in a box, or nil for a single cartridge.
local function getBoxCartridgeCount(source)
    if ADS_GreaseBox == nil or ADS_GreaseBox.getGramsPerCartridge == nil
        or ADS_GreaseBox.getGramsPerCartridge(source) == nil then
        return nil
    end
    return ADS_GreaseBox.getCartridgeCount(source)
end

local cartridgeRaycast = { object = nil, distance = math.huge }

function cartridgeRaycast:onRaycast(hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    local mission = g_currentMission
    local object = mission.nodeToObject[hitActorId] or mission:getNodeObject(hitActorId)
    if object == nil and hitShapeId ~= nil and hitShapeId ~= 0 then
        local parentId = hitShapeId
        while parentId ~= 0 do
            object = mission.nodeToObject[parentId] or mission:getNodeObject(parentId)
            if object ~= nil then
                break
            end
            parentId = getParent(parentId)
        end
    end

    -- Hits do not come sorted by distance: keep the nearest cartridge.
    if M.isGreaseCartridge(object) and distance < self.distance then
        self.object = object
        self.distance = distance
    end
    return true
end

--- Client: the cartridge under the crosshair within reach, or nil.
local function findCartridgeTarget(handTool)
    local player = handTool.getCarryingPlayer ~= nil and handTool:getCarryingPlayer() or nil
    if player == nil or player.targeter == nil or getGunItem(handTool) == nil then
        return nil
    end

    local x, y, z, dx, dy, dz = player.targeter:getLastLookRay()
    if x == nil then
        return nil
    end

    cartridgeRaycast.object = nil
    cartridgeRaycast.distance = math.huge
    raycastAll(x, y, z, dx, dy, dz, getGreaseSetting("GREASE_CARTRIDGE_REACH", 2.5), "onRaycast", cartridgeRaycast, nil, false, true)
    return cartridgeRaycast.object
end

local function getCartridgeTier(cartridge)
    local _, _, tier = getItemGrease(cartridge)
    return tier
end

--- The gun is already full of the cartridge's grease: a reload would only
--- throw grease away.
local function isGunFullOf(handTool, cartridge)
    local grams, capacity, tier = M.getGunGrease(handTool)
    return tier ~= nil and capacity > 0 and grams >= capacity - 0.5 and tier == getCartridgeTier(cartridge)
end

-- Grease type name of a cartridge slot (ads_grease_type_lizard, ...).
local function getTierName(tier)
    return g_i18n:getText("ads_grease_type_" .. string.lower(tier or "original"))
end

local onGreaseStroke
local onGreaseReload

--- Server: reloads the gun from a cartridge. The grease left in the gun goes
--- out with the old tube; the cartridge is used up.
function M:reloadGreaseServer(cartridge, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    local player = getRequestingPlayer(self, connection)
    local item = getGunItem(self)
    if spec.toolKind ~= "greaseGun" or player == nil or item == nil or not M.isGreaseCartridge(cartridge) then
        return false
    end

    local px, py, pz = getPlayerWorldPosition(player)
    local cx, cy, cz = getWorldTranslation(cartridge.rootNode)
    local reach = getGreaseSetting("GREASE_CARTRIDGE_REACH", 2.5) + 1.5
    if px == nil or MathUtil.vector3Length(cx - px, cy - py, cz - pz) > reach then
        return false
    end

    local mission = g_currentMission
    if mission ~= nil and mission.accessHandler ~= nil and mission.accessHandler.canPlayerAccess ~= nil
        and not mission.accessHandler:canPlayerAccess(cartridge, player) then
        return false
    end

    local cartridgeGrams, _, cartridgeTier, cartridgeFillType = getItemGrease(cartridge)
    if cartridgeTier == nil or cartridgeGrams <= 0 or isGunFullOf(self, cartridge) then
        return false
    end

    local farmId = item:getOwnerFarmId()
    local gunGrams, capacity, _, gunFillType = getItemGrease(item)
    if gunGrams > 0 then
        item:addFillUnitFillLevel(farmId, GREASE_FILL_UNIT, -gunGrams, gunFillType, ToolType.UNDEFINED, nil)
    end

    -- A single cartridge is used up whole, a box gives one cartridge.
    local takenGrams = getCartridgeUnitGrams(cartridge, cartridgeGrams)
    item:addFillUnitFillLevel(farmId, GREASE_FILL_UNIT, math.min(takenGrams, capacity), cartridgeFillType,
        ToolType.UNDEFINED, nil)
    if cartridgeGrams - takenGrams <= 0.5 then
        cartridge:delete()
    else
        cartridge:addFillUnitFillLevel(cartridge:getOwnerFarmId(), GREASE_FILL_UNIT, -takenGrams, cartridgeFillType,
            ToolType.UNDEFINED, nil)
    end

    spec.greaseReloadCount = ((spec.greaseReloadCount or 0) + 1) % 256
    refreshGunStreamState(self)
    if self.isClient then
        onGreaseReload(self)
    end
    return true
end

-- ----------------------------------------------------------
--                      SERVER: STROKE
-- ----------------------------------------------------------

--- Server: one pump stroke into the given side of the vehicle.
function M:applyGreaseServer(targetVehicle, side, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    local player = getRequestingPlayer(self, connection)
    if spec.toolKind ~= "greaseGun" or player == nil then
        return false
    end

    local vehicle = targetVehicle
    if vehicle == nil or vehicle.isDeleted or vehicle.spec_AdvancedDamageSystem == nil then
        return false
    end

    if (ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle))
        or isContractWorkLocked(vehicle) then
        return false
    end

    local mission = g_currentMission
    if mission ~= nil and mission.accessHandler ~= nil and mission.accessHandler.canPlayerAccess ~= nil
        and not mission.accessHandler:canPlayerAccess(vehicle, player) then
        return false
    end

    local px, py, pz = getPlayerWorldPosition(player)
    if not isGreaseVehicleInReach(vehicle, player) or px == nil
        or not ADS_Consumables.isPositionNearLubricationSide(vehicle, side, px, py, pz) then
        return false
    end

    -- The points are taken from the side, never from the client.
    local keys = ADS_Consumables.getLubricationKeysForSide(vehicle, side)
    local gunGrams, _, tier, fillTypeIndex, isLimited = M.getGunGrease(self)
    if tier == nil or gunGrams <= 0 then
        return false
    end
    if #keys == 0 or not ADS_Consumables.canAcceptGrease(vehicle, keys, tier) then
        return false
    end

    local strokeGrams = math.min(math.max(getGreaseSetting("GREASE_STROKE_GRAMS", 8), 0), gunGrams)
    local usedGrams, level = ADS_Consumables.addGrease(vehicle, keys, strokeGrams, tier)
    if usedGrams <= 0 then
        return false
    end

    if isLimited then
        local item = getGunItem(self)
        item:addFillUnitFillLevel(item:getOwnerFarmId(), GREASE_FILL_UNIT, -usedGrams, fillTypeIndex,
            ToolType.UNDEFINED, nil)
        refreshGunStreamState(self)
    end

    spec.greaseLevel = level
    spec.greaseStrokeCount = ((spec.greaseStrokeCount or 0) + 1) % 256
    for _, key in ipairs(keys) do
        ADS_Maintenance.recordManualService(vehicle,
            ADS_Maintenance.PROCEDURE_TYPES.LUBRICATE, key, tier, 0)
    end
    ADS_Consumables.raiseDirty(vehicle)
    self:raiseDirtyFlags(spec.dirtyFlag)

    -- The host has no stream to read: it reacts to its own stroke here.
    if self.isClient then
        onGreaseStroke(self)
    end
    return true
end

-- ----------------------------------------------------------
--                   GREASE GUN: CLIENT SIDE
-- ----------------------------------------------------------

-- The owner's bar stays up this long after a stroke (the HUD keeps it a
-- little longer on its own).
local GREASE_DISPLAY_MS = 100
-- How often a running reload checks that the cartridge is still in view.
local RELOAD_TARGET_CHECK_MS = 200

local function isLocalOwner(handTool)
    return g_localPlayer ~= nil and handTool.getCarryingPlayer ~= nil
        and handTool:getCarryingPlayer() == g_localPlayer
end

local function showWarning(text)
    if text ~= nil and g_currentMission ~= nil then
        g_currentMission:showBlinkingWarning(text, 2200)
    end
end

local function showGreaseBlockReason(reason, vehicle, keys)
    local reasons = ADS_Consumables.GREASE_BLOCK_REASONS
    if reason == reasons.FOR_SALE then
        showWarning(g_i18n:getText("ads_ws_error_vehicleForSale"))
    elseif reason == reasons.CONTRACT_LOCKED then
        showWarning(ADS_RepairContracts.getWorkLockText())
    elseif reason == reasons.NO_VEHICLE then
        showWarning(g_i18n:getText("ads_grease_gun_no_vehicle"))
    elseif reason == reasons.NOT_REQUIRED then
        showWarning(string.format(g_i18n:getText("ads_grease_gun_lubrication_not_require"), getVehicleName(vehicle)))
    elseif reason == reasons.NO_POINT then
        showWarning(g_i18n:getText("ads_grease_gun_no_point"))
    elseif reason == reasons.ALREADY_FULL then
        local pointName = ADS_Consumables.getLubricationPointsName(keys)
        showWarning(string.format(g_i18n:getText("ads_grease_gun_point_full"),
            g_i18n:getText("ads_lubrication_point_" .. (pointName or "work_unit"))))
    end
end

--- Every client, once per stroke the server confirmed: the pump sound, and
--- for the owner the activity bar and the message when the point is full.
onGreaseStroke = function(handTool, strokeCount)
    local spec = ensureSpec(handTool)
    startGreaseGunAnimation(handTool, strokeCount)
    if ADS_Audio ~= nil and spec.samples ~= nil and spec.samples.greaseGun ~= nil then
        ADS_Audio.play(handTool, "tool.greaseGun")
    end

    if not isLocalOwner(handTool) or spec.greasePointName == nil then
        return
    end

    spec.greaseDisplayUntil = (g_time or 0) + GREASE_DISPLAY_MS
    -- Done once the point is full of the gun's grease (a full point with
    -- other grease keeps taking strokes that push the old grease out).
    local _, _, gunTier = M.getGunGrease(handTool)
    local vehicle = spec.greaseTargetVehicle
    local isDone = (spec.greaseLevel or 0) >= ADS_Consumables.LUBRICATION_LEVEL_FULL
    if isDone and vehicle ~= nil and not vehicle.isDeleted and spec.greaseKeys ~= nil then
        isDone = not ADS_Consumables.canAcceptGrease(vehicle, spec.greaseKeys, gunTier)
    end
    if isDone then
        showWarning(string.format(g_i18n:getText("ads_grease_gun_point_done"),
            g_i18n:getText("ads_lubrication_point_" .. spec.greasePointName)))
    end
end

--- Owner client, once per reload the server confirmed.
onGreaseReload = function(handTool)
    if not isLocalOwner(handTool) then
        return
    end
    local grams, _, tier = M.getGunGrease(handTool)
    showWarning(string.format(g_i18n:getText("ads_grease_gun_reloaded"), getTierName(tier), math.floor(grams + 0.5)))
end

-- The reload takes time like a part install: the local player keeps the
-- cartridge in view while the bottom activity panel fills, then the request
-- goes out. The server checks the finished request.
local activeReload = nil

local function clearReload()
    activeReload = nil
    if ADS_Hud ~= nil and ADS_Hud.clearHandActivity ~= nil then
        ADS_Hud.clearHandActivity()
    end
end

local function cancelReload(handTool, showMessage)
    if activeReload == nil or (handTool ~= nil and activeReload.handTool ~= handTool) then
        return
    end
    clearReload()
    if ADS_Audio ~= nil and handTool ~= nil then
        ADS_Audio.stop(handTool, "tool.greaseGun.reload")
    end
    if showMessage then
        showWarning(g_i18n:getText("ads_grease_gun_reload_cancelled"))
    end
end

local function startReload(handTool, cartridge)
    activeReload = {
        handTool = handTool,
        cartridge = cartridge,
        title = string.format(g_i18n:getText("ads_grease_gun_reload_in_progress"), getTierName(getCartridgeTier(cartridge))),
        elapsed = 0,
        duration = math.max(getGreaseSetting("GREASE_RELOAD_DURATION_MS", 4000), 0),
        checkTimer = RELOAD_TARGET_CHECK_MS
    }
    -- 4 s cartridge change, the same length as GREASE_RELOAD_DURATION_MS
    if ADS_Audio ~= nil then
        ADS_Audio.play(handTool, "tool.greaseGun.reload")
    end
    handTool:raiseActive()
end

local function updateReloadClient(handTool, dt)
    local reload = activeReload
    if reload == nil or reload.handTool ~= handTool then
        return
    end

    if handTool.isDeleted or not handTool:getIsHeld() or reload.cartridge.isDeleted then
        cancelReload(handTool, true)
        return
    end

    reload.checkTimer = reload.checkTimer - dt
    if reload.checkTimer <= 0 then
        reload.checkTimer = RELOAD_TARGET_CHECK_MS
        if findCartridgeTarget(handTool) ~= reload.cartridge then
            cancelReload(handTool, true)
            return
        end
    end

    reload.elapsed = reload.elapsed + dt
    local progress = reload.duration > 0 and math.min(reload.elapsed / reload.duration, 1) or 1
    if ADS_Hud ~= nil and ADS_Hud.setHandActivity ~= nil then
        ADS_Hud.setHandActivity(reload.title, progress, GREASE_ACTIVITY_ICON)
    end

    if progress < 1 then
        handTool:raiseActive()
        return
    end

    local cartridge = reload.cartridge
    clearReload()
    if handTool.isServer then
        handTool:reloadGreaseServer(cartridge, nil)
    else
        ADS_HandToolSyncEvent.send(handTool, "reload", cartridge)
    end
end

--- Owner client, on click: reloads from a cartridge under the crosshair, or
--- asks the server for one stroke into the point under the crosshair.
local function requestGreaseStroke(handTool)
    local spec = ensureSpec(handTool)

    -- A click during a reload stops it.
    if activeReload ~= nil and activeReload.handTool == handTool then
        cancelReload(handTool, true)
        return
    end

    local cartridge = findCartridgeTarget(handTool)
    if cartridge ~= nil then
        if isGunFullOf(handTool, cartridge) then
            showWarning(g_i18n:getText("ads_grease_gun_full"))
        else
            startReload(handTool, cartridge)
        end
        return
    end

    local grams, _, tier = M.getGunGrease(handTool)
    local vehicle = getRaycastVehicle(handTool, getRaycastDistance())
    local target, side, keys, reason = ADS_Consumables.findLubricationTarget(
        vehicle, spec.raycastHitX, spec.raycastHitY, spec.raycastHitZ, tier)
    if reason ~= nil then
        showGreaseBlockReason(reason, target, keys)
        return
    end

    if tier == nil or grams <= 0 then
        showWarning(g_i18n:getText("ads_grease_gun_empty"))
        return
    end

    spec.greasePointName = ADS_Consumables.getLubricationPointsName(keys)
    spec.greaseTargetVehicle = target
    spec.greaseKeys = keys
    -- The HUD draws this stroke's grease from here to the new level.
    spec.greaseLevelBeforeStroke = ADS_Consumables.getLubricationLevel(target, keys)
    if handTool.isServer then
        handTool:applyGreaseServer(target, side, nil)
    else
        ADS_HandToolSyncEvent.send(handTool, "grease:" .. tostring(side), target)
    end
end

--- Owner client: bottom hint for a cartridge under the crosshair, or nil.
getReloadHint = function(handTool)
    local cartridge = findCartridgeTarget(handTool)
    if cartridge == nil then
        return nil
    end

    if isGunFullOf(handTool, cartridge) then
        return nil, g_i18n:getText("ads_grease_gun_full")
    end

    local text = string.format(g_i18n:getText("ads_hint_grease_reload"), getTierName(getCartridgeTier(cartridge)))
    local notices = {}
    local boxCount = getBoxCartridgeCount(cartridge)
    if boxCount ~= nil then
        notices[#notices + 1] = string.format(g_i18n:getText("ads_hint_grease_reload_box"), boxCount)
    end
    local grams, _, tier = M.getGunGrease(handTool)
    if tier ~= nil and grams > 0 then
        notices[#notices + 1] = string.format(g_i18n:getText("ads_hint_grease_reload_discard"), math.floor(grams + 0.5))
    end
    return text, #notices > 0 and table.concat(notices, " ") or nil
end

--- Owner client: line above the hand with the grease left in the gun.
local function drawGunGreaseLine(handTool)
    if getGunItem(handTool) == nil or g_currentMission == nil or g_currentMission.addExtraPrintText == nil then
        return
    end

    local grams, capacity, tier = M.getGunGrease(handTool)
    if tier == nil or grams <= 0 then
        g_currentMission:addExtraPrintText(g_i18n:getText("ads_grease_gun_empty"))
        return
    end
    g_currentMission:addExtraPrintText(string.format(g_i18n:getText("ads_grease_gun_hud_level"),
        math.floor(grams + 0.5), math.floor(capacity + 0.5), getTierName(tier)))
end

--- Client HUD data for the local player's last stroke, or nil: the points'
--- grams, the share of every grease type in them, the level before the
--- stroke and the grease left in the gun. The level is the one the server
--- streamed with the stroke; the shares follow the vehicle's consumables.
function M.getLocalGreaseDisplay()
    local player = g_localPlayer
    if player == nil then
        return nil
    end

    local handTool = player.getHeldHandTool ~= nil and player:getHeldHandTool() or player.currentHandTool
    local spec = handTool ~= nil and handTool[SPEC_NAME] or nil
    if spec == nil or spec.toolKind ~= "greaseGun" or spec.greasePointName == nil
        or (g_time or 0) >= (spec.greaseDisplayUntil or 0) then
        return nil
    end

    local level = spec.greaseLevel or 0
    local vehicle = spec.greaseTargetVehicle
    local pointGrams, shares = 0, nil
    if vehicle ~= nil and not vehicle.isDeleted and spec.greaseKeys ~= nil then
        for _, key in ipairs(spec.greaseKeys) do
            pointGrams = pointGrams + ADS_Consumables.getLubricationPointGrams(vehicle, key)
        end
        shares = ADS_Consumables.getGreaseShares(vehicle, spec.greaseKeys)
    end

    local levelBefore = spec.greaseLevelBeforeStroke
    if levelBefore ~= nil and levelBefore >= level then
        levelBefore = nil
    end

    local gunGrams, gunCapacity, gunTier = M.getGunGrease(handTool)
    return {
        title = g_i18n:getText("ads_grease_activity_" .. spec.greasePointName),
        level = level,
        levelBefore = levelBefore,
        pointGrams = pointGrams,
        shares = shares,
        gunTier = gunTier,
        gunGrams = gunGrams,
        gunCapacity = gunCapacity
    }
end

-- ----------------------------------------------------------
--                       JUMPER CABLES
-- ----------------------------------------------------------

function M:handleJumperCablesActionServer(state, targetVehicle, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    if spec.toolKind ~= "jumperCables" then
        return false
    end

    local player = self.getCarryingPlayer ~= nil and self:getCarryingPlayer() or nil
    if connection ~= nil then
        local connectionPlayer = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil
            and g_currentMission.connectionsToPlayer[connection] or nil
        if connectionPlayer == nil or player ~= connectionPlayer then
            return false
        end
        player = connectionPlayer
    end

    local resultState = "jumperInvalid"
    local vehicle = targetVehicle

    if state ~= "jumperInteract" then
        return false
    end

    -- Disconnecting is always allowed; connecting must not change the
    -- seller's battery or use it as a power source for another vehicle.
    local normalizedTarget = normalizeConnectedVehicle(vehicle)
    local isDisconnect = normalizedTarget ~= nil
        and (normalizedTarget == spec.connectedVehicleA or normalizedTarget == spec.connectedVehicleB)
    if not isDisconnect and ADS_UsedVehicles ~= nil
        and (ADS_UsedVehicles.isVehicleForSale(normalizedTarget)
            or ADS_UsedVehicles.isVehicleForSale(spec.connectedVehicleA)
            or ADS_UsedVehicles.isVehicleForSale(spec.connectedVehicleB)) then
        broadcastJumperCablesState(self, "vehicleForSale", vehicle)
        return false
    end

    if spec.isMobileChargerCables then
        vehicle = normalizeConnectedVehicle(vehicle)
        local source = getMobileChargerSource(self)
        local mission = g_currentMission
        -- Large vehicles can be close to the raycast while their root node
        -- sits several metres behind the surface the player is facing.
        local maxPlayerDistance = math.max(getRaycastDistance() + 1.0, 6.0)
        local canAccess = vehicle ~= nil and (mission == nil or mission.accessHandler == nil
            or mission.accessHandler.canPlayerAccess == nil
            or mission.accessHandler:canPlayerAccess(vehicle, player))
        local isInReach = vehicle ~= nil and player ~= nil and player.rootNode ~= nil
            and vehicle.getDistanceToNode ~= nil
            and vehicle:getDistanceToNode(player.rootNode) <= maxPlayerDistance

        if not canAccess or not isInReach then
            resultState = "jumperInvalid"
        elseif vehicle == spec.connectedVehicleA then
            ADS_Electrical.clearMobileChargerConnection(vehicle, source)
            spec.connectedVehicleA = nil
            resultState = "jumperDisconnected"
        elseif spec.connectedVehicleA ~= nil then
            resultState = "jumperInvalid"
        elseif source == nil or not ADS_Electrical.isValidMobileChargerTarget(vehicle) then
            resultState = "jumperInvalid"
        else
            if not isMobileChargerInRange(source, vehicle) then
                resultState = "chargerTooFar"
            elseif ADS_Electrical.establishMobileChargerConnection(vehicle, source) then
                spec.connectedVehicleA = vehicle
                self:raiseActive()
                resultState = "jumperConnected"
            else
                resultState = "jumperInvalid"
            end
        end

        broadcastJumperCablesState(self, resultState, vehicle)
        return resultState == "jumperConnected" or resultState == "jumperDisconnected"
    end

    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        resultState = "jumperInvalid"

    elseif vehicle == spec.connectedVehicleA or vehicle == spec.connectedVehicleB then
        if spec.connectedVehicleA ~= nil and spec.connectedVehicleA.clearExternalPowerConnection ~= nil then
            spec.connectedVehicleA:clearExternalPowerConnection(spec.connectedVehicleB)
        elseif spec.connectedVehicleB ~= nil and spec.connectedVehicleB.clearExternalPowerConnection ~= nil then
            spec.connectedVehicleB:clearExternalPowerConnection(spec.connectedVehicleA)
        end

        if vehicle == spec.connectedVehicleA then
            spec.connectedVehicleA = nil
        else
            spec.connectedVehicleB = nil
        end

        resultState = "jumperDisconnected"

    elseif spec.connectedVehicleA == nil and spec.connectedVehicleB == nil then
        spec.connectedVehicleA = vehicle
        resultState = "jumperSelected"

    elseif spec.connectedVehicleA == nil or spec.connectedVehicleB == nil then
        local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
        local isValid, reason = ADS_Electrical.isValidPowerPair(firstVehicle, vehicle)

        if not isValid then
            if reason == "TOO_FAR" then
                resultState = "jumperTooFar"
            else
                resultState = "jumperInvalid"
            end
        else
            if spec.connectedVehicleB == nil then
                spec.connectedVehicleB = vehicle
            else
                spec.connectedVehicleA = vehicle
            end

            if firstVehicle:establishExternalPowerConnection(vehicle) then
                resultState = "jumperConnected"
            else
                if spec.connectedVehicleA == vehicle then
                    spec.connectedVehicleA = nil
                elseif spec.connectedVehicleB == vehicle then
                    spec.connectedVehicleB = nil
                end

                resultState = "jumperInvalid"
            end
        end
    else
        resultState = "jumperFull"
    end

    broadcastJumperCablesState(self, resultState, vehicle)
    return resultState == "jumperSelected" or resultState == "jumperConnected" or resultState == "jumperDisconnected"
end

function M:applyJumperCablesState(state, targetVehicle, connectedVehicleA, connectedVehicleB)
    local spec = ensureSpec(self)
    spec.connectedVehicleA = connectedVehicleA
    spec.connectedVehicleB = connectedVehicleB
    updateJumperCablesVisibility(self)

    if not self.isClient or g_localPlayer == nil or self.getCarryingPlayer == nil or self:getCarryingPlayer() ~= g_localPlayer then
        return
    end

    local targetName = targetVehicle ~= nil and targetVehicle.getFullName ~= nil and targetVehicle:getFullName() or nil
    local firstVehicle = spec.connectedVehicleA or spec.connectedVehicleB
    local firstVehicleName = firstVehicle ~= nil and firstVehicle.getFullName ~= nil and firstVehicle:getFullName() or nil

    if state == "jumperSelected" and targetName ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_connected"), targetName), 2200)
        if spec.samples ~= nil and spec.samples.jumperCablesConnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.connect") end
        end
    elseif state == "jumperConnected" and targetName ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_connected"), targetName), 2200)
        if spec.samples ~= nil and spec.samples.jumperCablesConnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.connect") end
        end
        if spec.samples ~= nil and spec.samples.jumperCablesSparks ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.sparks") end
        end
    elseif state == "jumperDisconnected" and targetName ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_disconnected"), targetName), 2200)
        if spec.samples ~= nil and spec.samples.jumperCablesDisconnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.disconnect") end
        end
    elseif state == "jumperAutoDisconnected" then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_jumper_cables_auto_disconnected"), 2200)
        if spec.samples ~= nil and spec.samples.jumperCablesDisconnect ~= nil then
            if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.jumperCables.disconnect") end
        end
    elseif state == "jumperTooFar" and targetName ~= nil and firstVehicleName ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_is_too_far"), targetName, firstVehicleName), 2200)
    elseif state == "jumperFull" and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_both_already_connected"), spec.connectedVehicleA:getFullName(), spec.connectedVehicleB:getFullName()), 2200)
    elseif state == "vehicleForSale" then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_ws_error_vehicleForSale"), 2200)
    elseif state == "chargerTooFar" then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_charger_cables_too_far"),
            getMobileChargerMaxDistance()), 2200)
    elseif state == "jumperInvalid" then
        g_currentMission:showBlinkingWarning(g_i18n:getText("ads_jumper_cables_impossible_to_connect"), 2200)
    end
end

-- ==========================================================
--                       INPUT HANDLING
-- ==========================================================

-- ----------------------------------------------------------
--                       HELD LIFECYCLE
-- ----------------------------------------------------------

function M:onHeldStart()
    if g_localPlayer == nil or self:getCarryingPlayer() ~= g_localPlayer then
        return
    end

    local spec = ensureSpec(self)
    spec.isActive = true
    spec.activatePressed = false
    spec.serverUseActive = false
    spec.serverTargetVehicle = nil
    spec.lastAirBlowerHintKey = nil
    spec.lastSentNetworkState = nil
    spec.lastSentUseTargetVehicle = nil
    spec.actionHintTimer = 0
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionContextText = nil
    self:raiseActive()

    if spec.toolKind == 'jumperCables' and self.isClient and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_both_already_connected"), spec.connectedVehicleA:getFullName(), spec.connectedVehicleB:getFullName()), 2200)
    end

    log_dbg("Hand tool equipped:", getToolKind(self))
end

function M:onHeldEnd()
    local spec = ensureSpec(self)
    resetGreaseGunAnimation(self)

    if not self.isServer and spec.toolKind == "airBlower" and spec.lastSentNetworkState == "start" then
        sendHandToolStateToServer(self, "stop", true)
    end

    if spec.toolKind == "greaseGun" then
        cancelReload(self, spec.isActive)
    end

    spec.isActive = false
    spec.activatePressed = false
    spec.serverUseActive = false
    spec.serverTargetVehicle = nil
    spec.lastAirBlowerHintKey = nil
    spec.lastSentUseTargetVehicle = nil
    spec.actionHintText = nil
    spec.actionNoticeText = nil
    spec.actionContextText = nil
    setActionText(self, spec.activateText)
    setToolSoundState(self, false)
    setAirResistanceSoundState(self, false)
    resetDustEmitterPosition(self)

    log_dbg("Hand tool unequipped:", getToolKind(self))
end

-- ----------------------------------------------------------
--                       ACTION EVENTS
-- ----------------------------------------------------------

function M:onRegisterActionEvents()
    local spec = ensureSpec(self)
    if not self:getIsActiveForInput(true) then
        return
    end

    if spec.activateText == nil or spec.activateText == "" then
        return
    end

    local _, eventId = self:addActionEvent(
        InputAction.ACTIVATE_HANDTOOL,
        self,
        M.onActionCallback,
        true,
        true,
        false,
        true,
        nil
    )

    spec.activateActionEventId = eventId

    if eventId ~= nil then
        g_inputBinding:setActionEventTextPriority(eventId, GS_PRIO_VERY_HIGH)
        g_inputBinding:setActionEventText(eventId, spec.activateText)
        g_inputBinding:setActionEventActive(eventId, true)
    end
end

function M:onActionCallback(actionName, inputValue)
    local spec = ensureSpec(self)
    local isPressed = inputValue > 0

    if not spec.isActive then
        return
    end

    spec.activatePressed = isPressed

    -- The grease gun: one click, one pump stroke.
    if spec.toolKind == "greaseGun" then
        if isPressed then
            requestGreaseStroke(self)
        end
        return
    end

    if not isPressed then
        if spec.toolKind == "airBlower" then
            if self.isServer then
                spec.serverUseActive = false
                spec.serverTargetVehicle = nil
            else
                sendHandToolStateToServer(self, "stop")
            end
        end

        spec.lastAirBlowerHintKey = nil
        setActionText(self, spec.activateText)
        setToolSoundState(self, false)
        setAirResistanceSoundState(self, false)
        resetDustEmitterPosition(self)
        return
    end

    if spec.toolKind == "airBlower" then
        if self.isServer then
            spec.serverUseActive = true
        else
            sendHandToolStateToServer(self, "start")
        end
    end

    local vehicle = getRaycastVehicle(self, getRaycastDistance())

    if vehicle ~= nil and spec.toolKind == "jumperCables" then
        local vehicleSpec = vehicle.spec_AdvancedDamageSystem
        if vehicleSpec ~= nil then
            if self.isServer then
                self:handleJumperCablesActionServer("jumperInteract", vehicle)
            else
                ADS_JumperCablesEvent.sendRequest(self, "jumperInteract", vehicle)
            end
        else
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_jumper_cables_impossible_to_connect"), 2200)
        end
    end

    if vehicle ~= nil and spec.toolKind == "airBlower" then
        local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)

        if ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle) then
            if self.isClient then
                g_currentMission:showBlinkingWarning(g_i18n:getText("ads_ws_error_vehicleForSale"), 2200)
            end
        elseif isContractWorkLocked(vehicle) then
            if self.isClient then
                g_currentMission:showBlinkingWarning(ADS_RepairContracts.getWorkLockText(), 2200)
            end
        elseif not needsBlowOut and self.isClient then
            g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_air_blower_cleaning_not_require"), vehicle:getFullName()), 2200)
        elseif isAlreadyClean and self.isClient then
            g_currentMission:showBlinkingWarning(string.format(getAirBlowerCleanText(isFilter), vehicle:getFullName()), 2200)
        end
    end

    if vehicle == nil then
        if spec.toolKind == "airBlower" and self.isClient then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_air_blower_no_vehicle"), 2200)
        end
    end
end

-- ==========================================================
--                     RAYCAST CALLBACKS
-- ==========================================================

function M:handToolRaycastCallback(hitActorId, x, y, z, distance, nx, ny, nz, subShapeIndex, hitShapeId)
    local spec = ensureSpec(self)
    local vehicle = g_currentMission.nodeToObject[hitActorId] or g_currentMission:getNodeObject(hitActorId)

    if vehicle == nil and hitShapeId ~= nil and hitShapeId ~= 0 then
        local parentId = hitShapeId
        while parentId ~= 0 do
            vehicle = g_currentMission.nodeToObject[parentId] or g_currentMission:getNodeObject(parentId)
            if vehicle ~= nil then
                break
            end
            parentId = getParent(parentId)
        end
    end

    local isFilter = spec.toolKind == "airBlower" and vehicle ~= nil
        and vehicle.getAirFilterCleaningState ~= nil and vehicle:getAirFilterCleaningState() ~= nil
    if vehicle ~= nil and (vehicle.spec_AdvancedDamageSystem ~= nil or isFilter)
        and distance < (spec.raycastVehicleDistance or math.huge) then
        spec.raycastVehicle = vehicle
        spec.raycastVehicleDistance = distance
        spec.raycastHitX = x
        spec.raycastHitY = y
        spec.raycastHitZ = z
        spec.raycastHitNX = nx
        spec.raycastHitNY = ny
        spec.raycastHitNZ = nz
    end
end

-- ==========================================================
--                     UPDATE PROCESSING
-- ==========================================================

function M:onUpdate(dt)
    local spec = ensureSpec(self)
    local isUsing = spec.activatePressed or (self.isServer and spec.serverUseActive)
    local isOperational = spec.isActive or (self.isServer and spec.serverUseActive)

    if self.isServer and spec.isMobileChargerCables and spec.connectedVehicleA ~= nil then
        -- Keep cleanup active for a remote carrier or a holder transfer,
        -- even when the tool is no longer active for this local player.
        self:raiseActive()
    end

    if spec.toolKind == "jumperCables"
        and spec.isMobileChargerCables
        and self.isServer
        and spec.connectedVehicleA ~= nil
        and not isMobileChargerConnectionValid(self, spec.connectedVehicleA) then

        ADS_Electrical.clearMobileChargerConnection(spec.connectedVehicleA, getMobileChargerSource(self))
        spec.connectedVehicleA = nil
        updateJumperCablesVisibility(self)
        broadcastJumperCablesState(self, "jumperAutoDisconnected", nil)
    end

    if spec.toolKind == "jumperCables"
        and self.isServer
        and not spec.isMobileChargerCables
        and spec.connectedVehicleA ~= nil
        and spec.connectedVehicleB ~= nil
        and not areVehiclesExternallyConnected(spec.connectedVehicleA, spec.connectedVehicleB) then

        spec.connectedVehicleA = nil
        spec.connectedVehicleB = nil
        updateJumperCablesVisibility(self)
        broadcastJumperCablesState(self, "jumperAutoDisconnected", nil)
    end

    -- spec.isActive is only set for the local owner (onHeldStart).
    if spec.isActive and self.isClient then
        updateActionHint(self, dt)
    end

    if spec.toolKind == "jumperCables" and self.isClient then
        updateClampJaws(self, dt)
    end

    -- The rest of the update belongs to the air blower.
    if spec.toolKind == "greaseGun" then
        updateGreaseGunAnimation(self, dt)
        if self.isClient then
            updateGreaseGunHose(self, spec, dt)
        end
        if spec.isActive then
            updateReloadClient(self, dt)
        end
        return
    end

    if not isOperational then
        spec.lastAirBlowerHintKey = nil
        setToolSoundState(self, false)
        setAirResistanceSoundState(self, false)
        if spec.dustParticleSystem ~= nil then
            ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
        end
        resetDustEmitterPosition(self)
        return
    end

    if not isUsing then
        spec.lastAirBlowerHintKey = nil
        setToolSoundState(self, false)
        setAirResistanceSoundState(self, false)
        if spec.dustParticleSystem ~= nil then
            ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
        end
        resetDustEmitterPosition(self)
        return
    end

    setToolSoundState(self, spec.toolKind == "airBlower")

    local vehicle = nil
    local targetDistance = nil
    -- isClient also holds on a listen server; its remote tool pose is not
    -- the carrier's aiming pose. Use the target accepted from that carrier.
    if spec.toolKind == "airBlower" and self.isServer
        and (not self.isClient or not isLocalOwner(self)) then
        vehicle = spec.serverTargetVehicle
        if vehicle == nil or vehicle.getAirFilterCleaningState == nil then
            vehicle = normalizeConnectedVehicle(vehicle)
        end
    else
        vehicle = getRaycastVehicle(self, getRaycastDistance())
        targetDistance = spec.raycastVehicleDistance
    end

    if vehicle == nil then
        if spec.toolKind == "airBlower" and not self.isServer then
            sendHandToolStateToServer(self, "use", false, nil)
        end

        spec.lastAirBlowerHintKey = nil
        setActionText(self, spec.activateText)
        setAirResistanceSoundState(self, false)
        if spec.dustParticleSystem ~= nil then
            ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
        end
        resetDustEmitterPosition(self)
        return
    end

    if spec.toolKind == "airBlower" then
        local needsBlowOut, isAlreadyClean, _, isFilter = getAirBlowerTargetState(vehicle)
        if self.isServer and isFilter and not canReachAirFilter(self, vehicle) then
            spec.serverTargetVehicle = nil
            needsBlowOut = false
        end
        local vehicleId = tostring(vehicle.uniqueId or vehicle.id or vehicle.rootNode or vehicle:getFullName())
        local hintKey = nil

        local forSale = ADS_UsedVehicles ~= nil and ADS_UsedVehicles.isVehicleForSale(vehicle)
        if forSale then
            hintKey = vehicleId .. ":for_sale"
            if spec.lastAirBlowerHintKey ~= hintKey and self.isClient then
                g_currentMission:showBlinkingWarning(g_i18n:getText("ads_ws_error_vehicleForSale"), 2200)
            end
        elseif isContractWorkLocked(vehicle) then
            hintKey = vehicleId .. ":contract_locked"
            if spec.lastAirBlowerHintKey ~= hintKey and self.isClient then
                g_currentMission:showBlinkingWarning(ADS_RepairContracts.getWorkLockText(), 2200)
            end
        elseif not needsBlowOut then
            hintKey = vehicleId .. ":not_require"
            if spec.lastAirBlowerHintKey ~= hintKey then
                if self.isClient then
                    g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_air_blower_cleaning_not_require"), vehicle:getFullName()), 2200)
                end
            end
        elseif isAlreadyClean then
            hintKey = vehicleId .. ":already_clean"
            if spec.lastAirBlowerHintKey ~= hintKey then
                if self.isClient then
                    g_currentMission:showBlinkingWarning(string.format(getAirBlowerCleanText(isFilter), vehicle:getFullName()), 2200)
                end
            end
        end

        spec.lastAirBlowerHintKey = hintKey
        setActionText(self, isFilter and g_i18n:getText("ads_air_filter_clean_action") or spec.activateText)
        setAirResistanceSoundState(self, true)

        if not self.isServer then
            local targetVehicle = not forSale and needsBlowOut and not isAlreadyClean and vehicle or nil
            sendHandToolStateToServer(self, "use", false, targetVehicle)
        end

        if self.isServer and needsBlowOut and not forSale then
            if isFilter then
                vehicle:cleanAirFilterServer(dt)
            else
                vehicle:cleanRadiatorAndAirIntake(dt)
            end
        end

        if self.isClient then
            local _, _, cleaningDust = getAirBlowerTargetState(vehicle)
            local hasCleaningDust = not forSale and needsBlowOut and cleaningDust > 0
            local dustScale = math.max(cleaningDust / 20, 0.01)
            local dustLifespan = math.clamp(cleaningDust * 1200, 600, 1200)

            if spec.dustParticleSystem ~= nil and hasCleaningDust then
                setDustEmitterDistance(self, targetDistance)
                ParticleUtil.setEmitCountScale(spec.dustParticleSystem, dustScale)
                ParticleUtil.setParticleLifespan(spec.dustParticleSystem, dustLifespan)
                ParticleUtil.setEmittingState(spec.dustParticleSystem, true)
            elseif spec.dustParticleSystem ~= nil then
                ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
                resetDustEmitterPosition(self)
            end
        end
    else
        setAirResistanceSoundState(self, false)
        if spec.dustParticleSystem ~= nil then
            ParticleUtil.setEmittingState(spec.dustParticleSystem, false)
        end
        resetDustEmitterPosition(self)
        return
    end
end

-- ==========================================================
--                     GREASE GUN STREAMS
-- ==========================================================

-- Server -> clients: the stroke counter and the level after the last
-- stroke. A new count is one stroke: everyone hears it, the owner shows it.

function M:onWriteUpdateStream(streamId, connection, dirtyMask)
    if connection:getIsServer() then
        return
    end

    local spec = ensureSpec(self)
    if streamWriteBool(streamId, spec.dirtyFlag ~= nil and bit32.btest(dirtyMask, spec.dirtyFlag)) then
        streamWriteUIntN(streamId, spec.greaseStrokeCount or 0, 8)
        streamWriteFloat32(streamId, spec.greaseLevel or 0)
        streamWriteUIntN(streamId, spec.greaseReloadCount or 0, 8)
        if streamWriteBool(streamId, spec.gunGreaseKnown == true) then
            streamWriteFloat32(streamId, spec.gunGrams or 0)
            streamWriteUIntN(streamId, spec.gunTierIndex or 0, 2)
        end
    end
end

function M:onReadUpdateStream(streamId, timestamp, connection)
    if not connection:getIsServer() then
        return
    end

    if streamReadBool(streamId) then
        local spec = ensureSpec(self)
        local strokeCount = streamReadUIntN(streamId, 8)
        spec.greaseLevel = streamReadFloat32(streamId)
        local reloadCount = streamReadUIntN(streamId, 8)
        if streamReadBool(streamId) then
            spec.gunGrams = streamReadFloat32(streamId)
            spec.gunTierIndex = streamReadUIntN(streamId, 2)
            spec.gunGreaseKnown = true
        end
        if strokeCount ~= spec.greaseStrokeCount then
            local strokeDelta = (strokeCount - (spec.greaseStrokeCount or 0)) % 256
            spec.greaseStrokeCount = strokeCount
            onGreaseStroke(self, strokeDelta)
        end
        if reloadCount ~= spec.greaseReloadCount then
            spec.greaseReloadCount = reloadCount
            onGreaseReload(self)
        end
    end
end

-- ==========================================================
--                            DRAW
-- ==========================================================

function M:onDraw()
    local spec = ensureSpec(self)
    if not spec.isActive or g_localPlayer == nil or self:getCarryingPlayer() ~= g_localPlayer then
        return
    end

    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionNoticeText, spec.actionHintIcon)
    end
    if ADS_Hud ~= nil and ADS_Hud.showHandActionContext ~= nil then
        ADS_Hud.showHandActionContext(spec.actionHintText, spec.actionHintIcon, InputAction.ACTIVATE_HANDTOOL,
            spec.actionContextText or spec.activateText)
    end

    if spec.toolKind == "greaseGun" then
        drawGunGreaseLine(self)
    end
end

-- ==========================================================
--                          CLEANUP
-- ==========================================================

function M:onDelete()
    local spec = ensureSpec(self)
    resetGreaseGunAnimation(self)

    if self.isServer and spec.isMobileChargerCables and spec.connectedVehicleA ~= nil then
        ADS_Electrical.clearMobileChargerConnection(spec.connectedVehicleA, getMobileChargerSource(self))
        spec.connectedVehicleA = nil
    end

    setToolSoundState(self, false)
    setAirResistanceSoundState(self, false)

    if ADS_Audio ~= nil and ADS_Audio.releaseToolSamples ~= nil then
        ADS_Audio.releaseToolSamples(self)
        spec.samples = nil
    end

    if spec.dustParticleSystem ~= nil then
        ParticleUtil.deleteParticleSystem(spec.dustParticleSystem)
        spec.dustParticleSystem = nil
    end
end

-- ==========================================================
--                        REGISTRATION
-- ==========================================================

function M.prerequisitesPresent(specializations)
    return true
end

function M.registerFunctions(handTool)
    SpecializationUtil.registerFunction(handTool, "handToolRaycastCallback", M.handToolRaycastCallback)
    SpecializationUtil.registerFunction(handTool, "setAirBlowerActiveServer", M.setAirBlowerActiveServer)
    SpecializationUtil.registerFunction(handTool, "setAirBlowerTargetServer", M.setAirBlowerTargetServer)
    SpecializationUtil.registerFunction(handTool, "applyGreaseServer", M.applyGreaseServer)
    SpecializationUtil.registerFunction(handTool, "reloadGreaseServer", M.reloadGreaseServer)
    SpecializationUtil.registerFunction(handTool, "handleJumperCablesActionServer", M.handleJumperCablesActionServer)
    SpecializationUtil.registerFunction(handTool, "applyJumperCablesState", M.applyJumperCablesState)
end

function M.registerEventListeners(handTool)
    SpecializationUtil.registerEventListener(handTool, "onLoad", M)
    SpecializationUtil.registerEventListener(handTool, "onPostLoad", M)
    SpecializationUtil.registerEventListener(handTool, "onDelete", M)
    SpecializationUtil.registerEventListener(handTool, "onUpdate", M)
    SpecializationUtil.registerEventListener(handTool, "onDraw", M)
    SpecializationUtil.registerEventListener(handTool, "onHeldStart", M)
    SpecializationUtil.registerEventListener(handTool, "onHeldEnd", M)
    SpecializationUtil.registerEventListener(handTool, "onRegisterActionEvents", M)
    SpecializationUtil.registerEventListener(handTool, "onWriteUpdateStream", M)
    SpecializationUtil.registerEventListener(handTool, "onReadUpdateStream", M)
end

adsHandTools = adsHandTools or {}

local M = adsHandTools

-- ==========================================================
--                         CONSTANTS
-- ==========================================================

local SPEC_NAME = "spec_" .. g_currentModName .. ".adsHandTools"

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

    local clampedDistance = math.max(tonumber(distance) or 0, 0.1)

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

    local isChargerConnected = spec.isMobileChargerCables and spec.connectedVehicleA ~= nil

    if spec.leftPairNode ~= nil and spec.leftPairNode ~= 0 then
        setVisibility(spec.leftPairNode, not isChargerConnected and spec.connectedVehicleA == nil)
    end

    if spec.rightPairNode ~= nil and spec.rightPairNode ~= 0 then
        setVisibility(spec.rightPairNode, not isChargerConnected and spec.connectedVehicleB == nil)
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

    local maxDistance = ((ADS_Config or {}).HAND_TOOLS or {}).MOBILE_CHARGER_MAX_CONNECTION_DISTANCE or 5.0
    local vehicleSpeed = math.abs(tonumber(vehicle.getLastSpeed ~= nil and vehicle:getLastSpeed() or 0) or 0)
    local sourceSpeed = math.abs(tonumber(source.getLastSpeed ~= nil and source:getLastSpeed() or 0) or 0)
    return getObjectDistance(source, vehicle) <= maxDistance and vehicleSpeed <= 1 and sourceSpeed <= 1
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

-- Bottom hint line (ADS_Hud.setHandActionHint): what the primary action will
-- do to the vehicle in front of the tool. Same conditions as onActionCallback
-- and the server handlers, so the line only shows when the action applies.

local function getVehicleName(vehicle)
    return vehicle.getFullName ~= nil and vehicle:getFullName() or ""
end

local function formatHint(textKey, vehicle)
    return string.format(g_i18n:getText(textKey), getVehicleName(vehicle))
end

local function getGreaseGunHint(vehicle)
    if AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication")
        and ADS_Consumables.getIsVehicleNeedLubrication(vehicle) then
        return formatHint("ads_hint_lubricate", vehicle)
    end
    return nil
end

local function getAirBlowerHint(vehicle)
    local vehicleSpec = vehicle.spec_AdvancedDamageSystem
    local isAlreadyClean = (tonumber(vehicleSpec.radiatorClogging) or 0) <= 0
        and (tonumber(vehicleSpec.airIntakeClogging) or 0) <= 0

    if AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut") and not isAlreadyClean then
        return formatHint("ads_hint_blow_out", vehicle)
    end
    return nil
end

local function getJumperCablesHint(spec, vehicle)
    if vehicle == spec.connectedVehicleA or vehicle == spec.connectedVehicleB then
        return formatHint("ads_hint_jumper_disconnect", vehicle)
    end

    if spec.isMobileChargerCables then
        if spec.connectedVehicleA == nil
            and ADS_Electrical ~= nil
            and ADS_Electrical.isValidMobileChargerTarget(vehicle) then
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

local function getActionHintText(handTool)
    local spec = ensureSpec(handTool)
    local vehicle = getRaycastVehicle(handTool, getRaycastDistance())
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        return nil
    end

    if spec.toolKind == "greaseGun" then
        return getGreaseGunHint(vehicle)
    elseif spec.toolKind == "airBlower" then
        return getAirBlowerHint(vehicle)
    elseif spec.toolKind == "jumperCables" then
        return getJumperCablesHint(spec, vehicle)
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
        spec.actionHintText = getActionHintText(handTool)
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
    spec.actionHintIcon = nil
    spec.samples = spec.samples or {}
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

local function initializeJumperCablesResources(handTool, spec)
    if spec.toolKind ~= "jumperCables" then
        return
    end

    spec.leftPairNode = resolveMappedNode(handTool, "leftPair")
    spec.rightPairNode = resolveMappedNode(handTool, "rightPair")
    spec.connectedVehicleA = nil
    spec.connectedVehicleB = nil
    updateJumperCablesVisibility(handTool)
end

-- ----------------------------------------------------------
--                    LIFECYCLE CALLBACKS
-- ----------------------------------------------------------

function M:onLoad(savegame)
    ensureSpec(self)
end

function M:onPostLoad(savegame)
    local spec = ensureSpec(self)

    initializeToolState(self, spec)
    loadToolSamples(self, spec)
    initializeAirBlowerResources(self, spec)
    initializeJumperCablesResources(self, spec)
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

    local vehicle = normalizeConnectedVehicle(targetVehicle)
    if vehicle == nil or vehicle.spec_AdvancedDamageSystem == nil then
        spec.serverTargetVehicle = nil
        return false
    end

    spec.serverTargetVehicle = vehicle
    return true
end

-- ----------------------------------------------------------
--                         GREASE GUN
-- ----------------------------------------------------------

function M:tryUseGreaseGunServer(targetVehicle, connection)
    if not self.isServer then
        return false
    end

    local spec = ensureSpec(self)
    if spec.toolKind ~= "greaseGun" then
        return false
    end

    if connection ~= nil then
        local player = g_currentMission ~= nil and g_currentMission.connectionsToPlayer ~= nil and g_currentMission.connectionsToPlayer[connection] or nil
        if player == nil or self.getCarryingPlayer == nil or self:getCarryingPlayer() ~= player then
            return false
        end
    end

    local vehicle = normalizeConnectedVehicle(targetVehicle)
    if vehicle == nil then
        vehicle = getRaycastVehicle(self, getRaycastDistance())
    end

    if vehicle == nil then
        return false
    end

    local vehicleSpec = vehicle.spec_AdvancedDamageSystem
    if vehicleSpec == nil
        or not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication") then
        return false
    end

    if not ADS_Consumables.getIsVehicleNeedLubrication(vehicle) then
        return false
    end

    vehicle:lubricateVehicle()
    return true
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
            local maxDistance = ((ADS_Config or {}).HAND_TOOLS or {}).MOBILE_CHARGER_MAX_CONNECTION_DISTANCE or 5.0
            if getObjectDistance(source, vehicle) > maxDistance then
                resultState = "jumperInvalid"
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
    self:raiseActive()

    if spec.toolKind == 'jumperCables' and self.isClient and spec.connectedVehicleA ~= nil and spec.connectedVehicleB ~= nil then
        g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_jumper_cables_both_already_connected"), spec.connectedVehicleA:getFullName(), spec.connectedVehicleB:getFullName()), 2200)
    end

    log_dbg("Hand tool equipped:", getToolKind(self))
end

function M:onHeldEnd()
    local spec = ensureSpec(self)

    if not self.isServer and spec.toolKind == "airBlower" and spec.lastSentNetworkState == "start" then
        sendHandToolStateToServer(self, "stop", true)
    end

    spec.isActive = false
    spec.activatePressed = false
    spec.serverUseActive = false
    spec.serverTargetVehicle = nil
    spec.lastAirBlowerHintKey = nil
    spec.lastSentUseTargetVehicle = nil
    spec.actionHintText = nil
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

    if vehicle ~= nil and spec.toolKind == "greaseGun" then
        local vehicleSpec = vehicle.spec_AdvancedDamageSystem
        if vehicleSpec ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication")
            and ADS_Consumables.getIsVehicleNeedLubrication(vehicle) then
            if self.isServer then
                self:tryUseGreaseGunServer(vehicle)
            else
                sendHandToolStateToServer(self, "use", true, vehicle)
            end

            if self.isClient and spec.samples ~= nil and spec.samples.greaseGun ~= nil then
                if ADS_Audio ~= nil then ADS_Audio.play(self, "tool.greaseGun") end
            end
        elseif vehicleSpec ~= nil
            and not AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresLubrication") then
            if self.isClient then
                g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_grease_gun_lubrication_not_require"), vehicle:getFullName()), 2200)
            end
        else
            if self.isClient then
                g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_grease_gun_already_lubricated"), vehicle:getFullName()), 2200)
            end
        end
    end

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
        local vehicleSpec = vehicle.spec_AdvancedDamageSystem
        local needsBlowOut = vehicleSpec ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut")
        local isAlreadyClean = vehicleSpec ~= nil
            and (tonumber(vehicleSpec.radiatorClogging) or 0) <= 0
            and (tonumber(vehicleSpec.airIntakeClogging) or 0) <= 0

        if not needsBlowOut and self.isClient then
            g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_air_blower_cleaning_not_require"), vehicle:getFullName()), 2200)
        elseif isAlreadyClean and self.isClient then
            g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_air_blower_already_clean"), vehicle:getFullName()), 2200)
        end
    end

    if vehicle == nil then
        if spec.toolKind == "airBlower" and self.isClient then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_air_blower_no_vehicle"), 2200)
        elseif spec.toolKind == "greaseGun" and self.isClient then
            g_currentMission:showBlinkingWarning(g_i18n:getText("ads_grease_gun_no_vehicle"), 2200)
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

    if vehicle ~= nil and vehicle.spec_AdvancedDamageSystem ~= nil and distance < (spec.raycastVehicleDistance or math.huge) then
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
        -- A tethered tool may be returned to its holder while charging. Keep
        -- its server update alive so distance, deletion and movement still
        -- tear down the connection without requiring the tool to be held.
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
    if spec.toolKind == "airBlower" and self.isServer and not self.isClient then
        vehicle = normalizeConnectedVehicle(spec.serverTargetVehicle)
    else
        vehicle = getRaycastVehicle(self, getRaycastDistance())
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
        local vehicleSpec = vehicle.spec_AdvancedDamageSystem
        local needsBlowOut = vehicleSpec ~= nil
            and AdvancedDamageSystem.getVehicleCapability(vehicle, "requiresBlowOut")
        local isAlreadyClean = vehicleSpec ~= nil
            and (tonumber(vehicleSpec.radiatorClogging) or 0) <= 0
            and (tonumber(vehicleSpec.airIntakeClogging) or 0) <= 0
        local vehicleId = tostring(vehicle.uniqueId or vehicle.id or vehicle.rootNode or vehicle:getFullName())
        local hintKey = nil

        if not needsBlowOut then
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
                    g_currentMission:showBlinkingWarning(string.format(g_i18n:getText("ads_air_blower_already_clean"), vehicle:getFullName()), 2200)
                end
            end
        end

        spec.lastAirBlowerHintKey = hintKey
        setAirResistanceSoundState(self, true)

        if not self.isServer then
            local targetVehicle = needsBlowOut and not isAlreadyClean and vehicle or nil
            sendHandToolStateToServer(self, "use", false, targetVehicle)
        end

        if self.isServer and needsBlowOut then
            vehicle:cleanRadiatorAndAirIntake(dt)
        end

        if self.isClient then
            local currentAirIntakeClogging = tonumber(vehicleSpec ~= nil and vehicleSpec.airIntakeClogging or 0) or 0
            local currentRadiatorClogging = tonumber(vehicleSpec ~= nil and vehicleSpec.radiatorClogging or 0) or 0
            local hasCleaningDust = currentAirIntakeClogging > 0 or currentRadiatorClogging > 0
            local dustScale = math.max((currentAirIntakeClogging + currentRadiatorClogging) / 20, 0.01)
            local dustLifespan = math.clamp((currentAirIntakeClogging + currentRadiatorClogging) * 1200, 600, 1200)

            if spec.dustParticleSystem ~= nil and hasCleaningDust then
                setDustEmitterDistance(self, spec.raycastVehicleDistance)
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
--                            DRAW
-- ==========================================================

function M:onDraw()
    local spec = ensureSpec(self)
    if not spec.isActive or g_localPlayer == nil or self:getCarryingPlayer() ~= g_localPlayer then
        return
    end

    if ADS_Hud ~= nil and ADS_Hud.setHandActionHint ~= nil then
        ADS_Hud.setHandActionHint(spec.actionHintText, spec.actionHintIcon)
    end
end

-- ==========================================================
--                          CLEANUP
-- ==========================================================

function M:onDelete()
    local spec = ensureSpec(self)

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
    SpecializationUtil.registerFunction(handTool, "tryUseGreaseGunServer", M.tryUseGreaseGunServer)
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
end
